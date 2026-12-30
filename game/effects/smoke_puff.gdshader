shader_type spatial;
// JUG-120 (D314): bocanada de polvo o humo (cartel que mira a la cámara, en un MultiMesh). Borde
// irregular con ruido, más clara arriba (luz del cielo) y fundida donde toca el suelo o una pared.
// COLOR: color de la bocanada. INSTANCE_CUSTOM: r alfa, g giro (rad), b semilla, a densidad del núcleo.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;

#include "res://game/effects/smoke_haze.gdshaderinc"
global uniform vec3 day_ambient;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float soft_distance = 0.8;
// JUG-316: luz del cielo y del sol a esta hora (DayCycle; 1 = de día).
global uniform vec3 day_light;
// JUG-122: luz del sol (mundo) sobre la bocanada como si fuera una esfera: lado claro y lado en sombra.
uniform vec3 light_direction = vec3(0.35, 1.0, 0.25);
uniform float shadow_level = 0.42;
uniform float lit_level = 1.18;

varying float alpha;
varying float seed;
varying float core;
varying vec3 tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	alpha = INSTANCE_CUSTOM.r;
	seed = INSTANCE_CUSTOM.b;
	core = INSTANCE_CUSTOM.a;
	tint = COLOR.rgb;
	float angle = INSTANCE_CUSTOM.g;
	float scale = length(MODEL_MATRIX[0].xyz);
	vec2 v = VERTEX.xy * scale;
	v = vec2(v.x * cos(angle) - v.y * sin(angle), v.x * sin(angle) + v.y * cos(angle));
	vec4 center = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	// Cartel: en el espacio de la vista, sin girar con el objeto.
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = center.xyz + vec3(v, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	FOG = smoke_haze(VERTEX, day_ambient);
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float n = fbm(UV * 3.0 + vec2(seed * 17.0, seed * 31.0));
	// El ruido mueve el borde, pero nunca llega al del cartel (se vería el cuadrado).
	float edge = (1.0 - smoothstep(0.35 + 0.35 * n, 1.0, r + (n - 0.5) * 0.35)) * (1.0 - smoothstep(0.75, 0.98, r));
	if (edge <= 0.0) {
		discard;
	}
	float density = edge * mix(0.55, 1.0, n) * mix(1.0, 1.0 + core, 1.0 - r);
	// Normal de una esfera vista de frente (la V de la imagen va hacia abajo), movida por el ruido para que
	// la luz marque los bultos de la nube.
	float nx = fbm(UV * 3.0 + vec2(seed * 17.0 + 0.05, seed * 31.0)) - n;
	float ny = fbm(UV * 3.0 + vec2(seed * 17.0, seed * 31.0 + 0.05)) - n;
	vec3 sphere = vec3(c.x, -c.y, sqrt(max(1.0 - min(r * r, 1.0), 0.0)));
	vec3 normal_view = normalize(sphere + vec3(-nx, ny, 0.0) * 6.0);
	vec3 light_view = normalize((VIEW_MATRIX * vec4(normalize(light_direction), 0.0)).xyz);
	float lambert = clamp(dot(normal_view, light_view) * 0.6 + 0.4, 0.0, 1.0);
	vec3 color = tint * day_light * mix(shadow_level, lit_level, lambert) * mix(1.0, 0.85, n * core);
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	float soft = clamp((VERTEX.z - view.z) / soft_distance, 0.0, 1.0);
	ALBEDO = color;
	ALPHA = clamp(density * alpha * soft, 0.0, 1.0);
}

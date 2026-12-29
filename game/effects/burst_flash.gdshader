shader_type spatial;
// JUG-313 (D627; cuadro 1 de dibujos/explosion-25mm-30mm-HE.png): fogonazo de una explosión, como un flash. Mancha
// blanca quemada de borde irregular, con un resplandor ancho alrededor, que dura unos cuadros. Lo usan los impactos HE
// (HeBurstFx, un MultiMesh) y la artillería (ExplosionEffect, un cuadrado suelto con `now` y los mismos datos).
// Datos: origen = centro; INSTANCE_CUSTOM = (instante, semilla, ancho en m, duración en s); COLOR = (alto respecto del
// ancho, negativo sobre el suelo, calidez 0–1, brillo, resplandor).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform float now = 0.0;
// Cuánto se acerca a la cámara (en anchos), para que el suelo no lo corte por la mitad.
uniform float pull = 0.6;
// Un cuadrado suelto (sin MultiMesh): sus datos van aquí.
uniform bool solo = false;
uniform vec4 solo_data = vec4(0.0);
uniform vec4 solo_look = vec4(1.0);

// Donde se mete en el suelo o en una pared se funde en vez de cortarse en línea.
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
// (En anchos: con la cámara baja, un metro de profundidad son pocos píxeles.)
uniform float soft = 0.5;

varying float v_t;
varying float v_seed;
varying float v_width;
varying vec4 v_look;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec4 data = solo ? solo_data : INSTANCE_CUSTOM;
	float age = now - data.x;
	v_t = clamp(age / max(data.w, 0.001), 0.0, 1.0);
	v_seed = data.y;
	v_width = data.z;
	v_look = solo ? solo_look : COLOR;
	// El cuadrado mide el triple de la mancha: el resplandor.
	float size = (age < 0.0 || age > data.w) ? 0.0 : data.z * 3.0;
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	center += normalize(-center) * min(pull * data.z, length(center) * 0.4);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 3.0;
	// En el suelo (alto negativo) es una cúpula: hacia abajo termina enseguida y el terreno no la corta con una línea.
	if (v_look.r < 0.0 && p.y > 0.0) {
		p.y *= 1.8;
	}
	p.y /= max(abs(v_look.r), 0.2);
	float r = length(p);
	vec2 dir = p / max(r, 0.0001);
	float s = v_seed;
	// Borde: lóbulos grandes y puntas desparejas.
	float lobes = vnoise(dir * 1.6 + vec2(s * 0.37, s * 0.71));
	float ang = atan(dir.y, dir.x);
	float tips = pow(vnoise(vec2(abs(ang) * 5.0 + s * 3.1, s)), 3.0);
	float edge = 0.5 + 0.45 * lobes + 0.45 * tips;
	// Se abre en el primer cuarto y se encoge al apagarse.
	edge *= mix(0.75, 1.0, smoothstep(0.0, 0.25, v_t)) * mix(1.0, 0.55, smoothstep(0.35, 1.0, v_t));
	float body = 1.0 - smoothstep(edge * 0.55, edge, r);
	float inner = vnoise(p * 2.6 + vec2(s, v_t * 2.0));
	float power = 1.0 - smoothstep(0.3, 1.0, v_t);
	// Lo último que queda son manchas naranjas, no un disco que se transparenta.
	body *= mix(1.0, smoothstep(0.35, 0.75, inner), smoothstep(0.35, 0.9, v_t));
	float heat = clamp((1.0 - r / edge) * 1.6 + 0.35 - v_t * 0.9 + (inner - 0.5) * 0.3, 0.0, 1.0);
	vec3 rim = mix(vec3(1.0, 0.68, 0.34), vec3(1.0, 0.4, 0.08), v_look.g);
	vec3 hot = mix(rim, vec3(1.0, 0.93, 0.78), smoothstep(0.15, 0.6, heat));
	float glow = exp(-r * r * 0.9) * 0.5 + exp(-r * 1.4) * 0.22;
	// JUG-317: se pierde desde cerca (cuadrático): de noche el corte de 2,2 a 3 se veía como un disco.
	float out_r = clamp(length((UV * 2.0 - 1.0) * 3.0) / 3.0, 0.0, 1.0);
	glow *= (1.0 - out_r * out_r) * (1.0 - out_r * out_r) * (1.0 - out_r);
	vec3 color = hot * body * (1.6 + 2.6 * heat) + rim * glow * v_look.a;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	float room = VERTEX.z - behind.z / behind.w;
	ALBEDO = color * v_look.b * power * max(night_gain, 1.0) * smoothstep(0.0, soft * v_width, room);
	ALPHA = 1.0;
}

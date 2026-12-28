shader_type spatial;
// JUG-224: destello del impacto de un proyectil explosivo chico (25 mm HEI-T; dibujos/explosion-25mm.png):
// núcleo blanco amarillo muy brillante y rayos finos en todas direcciones que se apagan en unos cuadros. Un
// cuadrado que mira a la cámara por destello (ShellImpactEffect, un MultiMesh). Datos de cada instancia: origen =
// centro; INSTANCE_CUSTOM = (instante del destello, semilla, diámetro en m, duración en s).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform float now = 0.0;
// Cuánto se acerca a la cámara (m), para que el suelo no corte la mitad de abajo.
uniform float pull = 3.0;
uniform vec3 hot_color = vec3(1.0, 0.97, 0.85);
uniform vec3 mid_color = vec3(1.0, 0.78, 0.36);
uniform vec3 ray_color = vec3(1.0, 0.62, 0.22);

varying float v_t;
varying float v_seed;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	vec4 data = INSTANCE_CUSTOM;
	float age = now - data.x;
	float life = max(data.w, 0.001);
	v_t = clamp(age / life, 0.0, 1.0);
	v_seed = data.y;
	float size = (age < 0.0 || age > life) ? 0.0 : data.z * mix(0.85, 1.2, v_t);
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	center += normalize(-center) * min(pull, length(center) * 0.5);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float fade = 1.0 - v_t;
	// Núcleo: blanco muy concentrado y halo amarillo.
	float core = exp(-r * r * 22.0) * 1.6 + exp(-r * r * 6.0) * 0.55;
	// Rayos: 18 con ángulo, largo y grosor al azar (por destello); más finos hacia la punta.
	float rays = 0.0;
	for (int i = 0; i < 18; i++) {
		float fi = float(i);
		float a = (fi + hash(v_seed + fi * 7.3) * 0.8) / 18.0 * 6.28318;
		float len = 0.45 + 0.55 * hash(v_seed * 1.7 + fi * 3.1);
		float d = abs(mod(ang - a + 3.14159, 6.28318) - 3.14159) * r;
		float w = (0.012 + 0.02 * hash(v_seed + fi * 11.0)) * (1.0 - 0.7 * r / len);
		rays += exp(-(d * d) / (w * w)) * (1.0 - smoothstep(len * 0.4, len, r)) * smoothstep(0.03, 0.12, r);
	}
	float a = core * pow(fade, 1.5) + rays * 0.9 * fade * fade;
	a *= 1.0 - smoothstep(0.9, 1.0, r);
	vec3 color = mix(ray_color, mid_color, clamp(core, 0.0, 1.0));
	color = mix(color, hot_color, clamp(core * 0.8 - 0.2, 0.0, 1.0));
	// blend_add suma ALBEDO × ALPHA.
	ALBEDO = color * 4.0 * max(night_gain, 1.0);
	ALPHA = clamp(a, 0.0, 1.0);
}

shader_type spatial;
// JUG-315 (D629): en la cámara nocturna, cada pedazo de fósforo es un punto blanco con un disco de brillo que titila, como
// las chispas (night_spark de streak.gdshader). El disco mide lo mismo en pantalla de cerca y de lejos. De día no se dibuja.
// Datos: escala de la instancia = tamaño 0–1.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float night_gain;
// Radio del disco, en altos de ventana.
uniform float ring = 0.017;
uniform float pull = 0.25;

varying float v_blink;

float rand(float x) {
	return fract(sin(x * 12.9898) * 43758.5453);
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	float id = rand(float(INSTANCE_ID) + 1.0);
	float k = TIME * mix(8.0, 19.0, id) + id * 41.0;
	v_blink = 0.45 + 0.65 * mix(rand(floor(k) + id * 17.0), rand(floor(k) + 1.0 + id * 17.0), smoothstep(0.0, 1.0, fract(k)));
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	center += normalize(-center) * min(pull, length(center) * 0.2);
	float radius = night_gain > 0.0 ? 2.0 * max(-center.z, 0.01) / abs(PROJECTION_MATRIX[1][1]) * ring * size * mix(0.65, 1.1, id) : 0.0;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = center + vec3(VERTEX.xy * 2.0 * radius, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float dot_ = 1.0 - smoothstep(0.2, 0.34, d);
	float disc = (1.0 - smoothstep(0.86, 1.0, d)) * (0.1 + 0.06 * smoothstep(0.55, 0.9, d) + 0.25 * exp(-d * d * 7.0));
	ALBEDO = vec3(1.0, 0.9, 0.7) * night_gain * v_blink * max(dot_, disc);
	ALPHA = 1.0;
}

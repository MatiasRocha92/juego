shader_type spatial;
// JUG-299: lo caliente en la cámara térmica. Pinta la malla de magenta puro con la intensidad del calor: en el campo no
// hay nada de ese color, así la pantalla (gunner_screen.gdshader) lo separa del resto y lo pasa a gris claro.
render_mode unshaded, cull_back;

uniform float heat = 0.8;
// Lo que baja la exposición de la cámara térmica (ThermalVision.EXPOSURE).
uniform float gain = 1.0;

// JUG-300: punto caliente de esta malla (el motor): centro en la malla y radio; cuánto suma.
instance uniform vec4 hot_point = vec4(0.0);
instance uniform float hot_gain = 0.0;

varying vec3 v_up;
varying vec3 v_at;

void vertex() {
	v_at = VERTEX;
	v_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// De frente se ve más caliente que de canto, y lo de abajo un poco menos: da la forma.
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float level = heat * mix(0.66, 1.0, facing) * mix(0.84, 1.0, normalize(v_up).y * 0.5 + 0.5);
	level += hot_gain * (1.0 - smoothstep(hot_point.w * 0.15, max(hot_point.w, 0.001), distance(v_at, hot_point.xyz)));
	ALBEDO = vec3(1.0, 0.0, 1.0) * pow(clamp(level, 0.0, 1.0), 2.2) * gain;
}

shader_type spatial;
// JUG-315 (D629): lo que arde del fósforo blanco (WhitePhosphorusVisual): trazos, estelas, llamitas y fogonazo. De día es
// igual que antes (sin luz propia de escena, suma brillo); con la cámara nocturna del artillero brilla `night_gain` veces más.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float night_gain;
uniform vec4 glow_color : source_color = vec4(1.0);
// Color por instancia (estela que se apaga).
uniform bool tinted = false;
// Llamita: cuadrado que mira a la cámara girando solo sobre la vertical, con el degradado de `flame_tex`.
uniform bool flame = false;
uniform sampler2D flame_tex : source_color, repeat_disable;
// En la nocturna los trazos se ven más gruesos (el tubo desparrama la luz).
uniform float night_wide = 1.0;

void vertex() {
	if (flame) {
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
		vec3 front = normalize(cross(side, up));
		float size = length(MODEL_MATRIX[1].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * size, 0.0), vec4(up * size, 0.0), vec4(front * size, 0.0), MODEL_MATRIX[3]);
	} else if (night_gain > 0.0) {
		VERTEX.xz *= night_wide;
	}
}

void fragment() {
	vec4 tex = flame ? texture(flame_tex, UV) : vec4(1.0);
	ALBEDO = glow_color.rgb * (tinted ? COLOR.rgb : vec3(1.0)) * tex.rgb * max(night_gain * (flame ? 0.3 : 0.8), 1.0);
	ALPHA = glow_color.a * tex.a;
}

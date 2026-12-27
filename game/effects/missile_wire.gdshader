shader_type spatial;
// JUG-286: cables del TOW: cinta fina abierta hacia la cámara (NORMAL trae la dirección del cable, UV.x el lado).
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_mix;

uniform float fade = 1.0;
uniform float half_width_m = 0.003;
// JUG-287: pasados los `thin_from_m` metros, más fino y gris.
uniform float thin_from_m = 20.0;
uniform float thin_width_m = 0.001;
varying float v_cover;
varying float v_thin;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 across = normalize(cross(along, -at) + vec3(1e-5));
	float pixel = max(-at.z, 0.05) / (PROJECTION_MATRIX[1][1] * -1.0) / (VIEWPORT_SIZE.y * 0.5);
	v_thin = smoothstep(thin_from_m - 1.5, thin_from_m + 1.5, UV.y);
	float real_width = mix(half_width_m, thin_width_m, v_thin);
	float width = max(real_width, abs(pixel) * mix(0.6, 0.42, v_thin));
	v_cover = clamp(real_width / width, mix(0.28, 0.6, v_thin), 1.0);
	POSITION = PROJECTION_MATRIX * vec4(at + across * UV.x * width, 1.0);
}

void fragment() {
	ALBEDO = mix(vec3(0.82, 0.82, 0.78), vec3(0.3, 0.31, 0.32), v_thin);
	ALPHA = v_cover * fade;
}

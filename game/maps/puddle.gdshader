shader_type spatial;
// JUG-273 (D534): charco de barro en el fondo de un cráter. Una lámina plana al nivel del agua; la orilla sale de
// comparar con el suelo que ya está dibujado: agua finita = se transparenta (sin borde recto), honda = turbia.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 water_color : source_color = vec3(0.2, 0.16, 0.12);
uniform vec3 shallow_color : source_color = vec3(0.25, 0.205, 0.155);
uniform float murky_m = 0.16;

varying vec3 v_world;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float ripple(vec2 p) {
	return noise(p * 3.0 + vec2(TIME * 0.35, TIME * 0.2)) + 0.5 * noise(p * 7.0 - vec2(TIME * 0.4, -TIME * 0.3));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec3 ground = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	float deep = max(v_world.y - ground.y, 0.0);
	// Orilla irregular.
	vec2 q = v_world.xz;
	deep = max(deep - noise(q * 1.7) * 0.1 - noise(q * 4.3 + 7.0) * 0.06 - noise(q * 13.0) * 0.02, 0.0);
	float murk = smoothstep(0.0, murky_m, deep);
	ALBEDO = mix(shallow_color, water_color, murk);
	ALPHA = smoothstep(0.0, 0.035, deep) * mix(0.6, 0.96, murk);
	float e = 0.06;
	vec2 slope = vec2(ripple(v_world.xz + vec2(e, 0.0)) - ripple(v_world.xz - vec2(e, 0.0)),
		ripple(v_world.xz + vec2(0.0, e)) - ripple(v_world.xz - vec2(0.0, e))) / (2.0 * e) * 0.01;
	NORMAL = normalize((VIEW_MATRIX * vec4(-slope.x, 1.0, -slope.y, 0.0)).xyz);
	ROUGHNESS = 0.06;
	SPECULAR = 0.5;
}

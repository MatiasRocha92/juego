shader_type spatial;
// JUG-131 (D325): sombra de la nube de humo sobre el mundo, con degradé. Reemplaza la sombra por planos de
// JUG-129/130 (las sombras del motor solo tapan o no tapan: salían puntitos o manchas sin grados).
// Una caja más grande que el volumen se dibuja por detrás de todo lo transparente y multiplica el color de
// lo que ya está dibujado (suelo, casas, soldados): desde cada punto se mira hacia el sol; si el rayo
// entra en el volumen, la luz que pasa es la que la simulación ya calculó en ese punto de entrada (la
// columna entera de humo hacia el sol, `light`.r). Humo espeso: sombra fuerte; polvo fino: casi nada.
// Las caras que no miran al sol ya están en sombra y no se oscurecen más.
render_mode unshaded, blend_mul, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler3D light : filter_linear, repeat_disable;
uniform vec3 volume_size = vec3(48.0, 28.0, 48.0);
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.5);
// Cuánto oscurece la sombra entera (la parte de la luz que viene directa del sol).
uniform float max_darkness = 0.62;
// Transmitancia desde la que empieza a haber sombra (el polvo fino no da sombra) y donde es entera.
uniform float shadow_from = 0.45;
uniform float shadow_full = 0.08;
uniform float edge_fade_m = 3.0;
// JUG-326: se va con la nube.
uniform float fade = 1.0;

varying vec3 volume_origin;

void vertex() {
	volume_origin = MODEL_MATRIX[3].xyz;
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec3 local = world - volume_origin;
	vec3 half_size = volume_size * 0.5;
	vec3 sun = normalize(sun_direction);
	// Del punto hacia el sol: dónde entra en la caja del volumen (o el punto mismo si ya está dentro).
	vec3 inv = 1.0 / sun;
	vec3 t0 = (-half_size - local) * inv;
	vec3 t1 = (half_size - local) * inv;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float t_near = max(max(max(tmin.x, tmin.y), tmin.z), 0.0);
	float t_far = min(min(tmax.x, tmax.y), tmax.z);
	float shade = 1.0;
	if (t_far > t_near && depth > 0.0) {
		vec3 entry = local + sun * (t_near + 0.3);
		float transmittance = texture(light, entry / volume_size + 0.5).r;
		vec3 to_edge = half_size - abs(entry);
		float edge = smoothstep(0.0, edge_fade_m, min(to_edge.x, to_edge.z));
		float amount = smoothstep(shadow_from, shadow_full, transmittance) * edge * fade;
		// Cara que mira al sol (normal de la profundidad): solo esas reciben luz directa que quitar.
		vec3 normal = normalize(cross(dFdx(world), dFdy(world)));
		if (dot(normal, CAMERA_POSITION_WORLD - world) < 0.0) {
			normal = -normal;
		}
		float facing = smoothstep(0.0, 0.25, dot(normal, sun));
		shade = 1.0 - max_darkness * amount * facing;
	}
	ALBEDO = vec3(shade);
}

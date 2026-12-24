shader_type spatial;
// JUG-227: capa de quemado sobre las mallas de un vehículo (GeometryInstance3D.material_overlay), sin tocar su
// material atlas: un solo material compartido y la cantidad por instancia (`burnt`, 0–1). Como en los cascos
// quemados reales: la pintura se ennegrece de hollín y, donde más calor hubo, se quema y deja el acero al
// descubierto, que se oxida (marrón rojizo) con manchas de ceniza gris clara; algunas zonas quedan casi con la
// pintura (el quemado avanza a manchas: con poca cantidad solo hay manchas negras).
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_disabled;

uniform sampler3D noise_tex : filter_linear, repeat_enable;
// Colores lineales (ALBEDO): hollín sRGB ~0,07, óxido sRGB ~(0,3, 0,17, 0,1), ceniza sRGB ~0,45.
uniform vec3 soot_color = vec3(0.006, 0.0055, 0.005);
// JUG-236: óxido y ceniza más oscuros (con la luz del fuego el casco se veía gris claro).
uniform vec3 rust_color = vec3(0.03, 0.012, 0.006);
uniform vec3 ash_color = vec3(0.045, 0.043, 0.04);
instance uniform float burnt = 0.0;

varying vec3 v_local;

float n3(vec3 p) {
	return texture(noise_tex, p * 0.125).r;
}

void vertex() {
	v_local = VERTEX;
}

// Ruido suave de varios tamaños (el de la textura solo es en bloques).
float fbm(vec3 p) {
	return n3(p) * 0.5 + n3(p * 2.03 + 17.0) * 0.3 + n3(p * 4.1 + 31.0) * 0.2;
}

void fragment() {
	vec3 p = v_local;
	float amount = clamp(burnt, 0.0, 1.0);
	// Dónde llegó el fuego (manchas grandes) y detalle (escamas, ampollas).
	float big = fbm(p * 0.7);
	float fine = fbm(p * 6.0 + 13.0);
	// Cuánto cubre el hollín: con poca cantidad, manchas; con 1, todo.
	// JUG-236: cubre todo desde 0,6 (antes desde 1: a los 20 s se veía la pintura entre manchas).
	float cover = smoothstep(0.62 - amount * 1.1, 0.82 - amount * 1.1, big);
	// Donde más calor hubo: la pintura se quemó y el acero se oxidó (marrón), con ceniza gris a manchas chicas.
	float heat = smoothstep(0.45, 0.85, amount * (big + 0.25));
	float rust = heat * smoothstep(0.5, 0.8, fbm(p * 1.6 + 5.0)) * 0.85;
	float ash = heat * smoothstep(0.75, 0.88, fine) * 0.35;
	vec3 color = mix(soot_color, rust_color, rust);
	color = mix(color, ash_color, ash);
	color *= mix(0.8, 1.2, fine) * mix(1.0, 0.75, amount);
	ALBEDO = color;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	// JUG-236: más opaco (0,75 → 0,85 con poca cantidad): debajo se veía la pintura clara.
	ALPHA = clamp(cover * mix(0.85, 1.0, amount), 0.0, 1.0);
}

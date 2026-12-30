shader_type fog;
// JUG-335 (D649): bruma baja que deja ver la luz en el aire. Más espesa cerca del suelo, con bancos que corre el viento.
uniform float density = 0.01;
uniform vec3 tint : source_color = vec3(1.0);
uniform float ground = 0.0;
uniform float height = 14.0;
uniform float patchy = 0.5;
uniform vec3 drift = vec3(0.0);
// 1: polvo dentro de una casa, parejo y desvanecido hacia las paredes.
uniform float indoor = 0.0;
uniform sampler3D noise_tex : filter_linear, repeat_enable;

void fog() {
	float up = max(WORLD_POSITION.y - ground, 0.0);
	float low = exp(-up / height);
	ALBEDO = tint;
	if (indoor > 0.5) {
		DENSITY = density * smoothstep(0.0, -0.35, SDF);
	} else {
		float banks = texture(noise_tex, (WORLD_POSITION + drift) * vec3(0.012, 0.03, 0.012)).r;
		DENSITY = density * low * mix(1.0, smoothstep(0.25, 0.75, banks) * 2.0, patchy);
	}
}

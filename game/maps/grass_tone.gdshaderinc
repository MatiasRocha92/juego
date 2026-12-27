// JUG-285 (D547): tono del pasto en cada lugar, igual para las briznas (grass.gdshader) y el suelo que asoma entre ellas
// (terrain_layers.gdshader).
float tone_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p)) + ivec2(32768)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n ^= n >> 16u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n & 0x00ffffffu) / 16777216.0;
}

float tone_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(tone_hash(i), tone_hash(i + vec2(1.0, 0.0)), u.x),
		mix(tone_hash(i + vec2(0.0, 1.0)), tone_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Color de la hoja a media altura (lineal): verde fresco, verde oliva y zonas algo secas, en manchas de 5 a 40 m.
vec3 grass_tone(vec2 p) {
	vec2 q = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
	float wide = tone_noise(q * 0.028) * 0.65 + tone_noise(p * 0.11 + 31.0) * 0.35;
	float dry = smoothstep(0.52, 0.85, tone_noise(q * 0.045 + 57.0) * 0.7 + tone_noise(q * 0.21 + 11.0) * 0.3);
	vec3 tone = mix(vec3(0.068, 0.104, 0.026), vec3(0.116, 0.146, 0.04), smoothstep(0.25, 0.75, wide));
	return mix(tone, vec3(0.2, 0.18, 0.068), dry * 0.55);
}

shader_type spatial;
// JUG-273 (D534): barro salpicado sobre el suelo o una pared: una mancha irregular con gotas sueltas, distinta por
// semilla (INSTANCE_CUSTOM.r), con el borde levantado y algo de brillo de barro mojado.
// JUG-274: mojada.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley;

varying float v_seed;
varying vec3 v_color;

void vertex() {
	v_seed = INSTANCE_CUSTOM.r * 61.7;
	v_color = COLOR.rgb;
	// Un poco hacia la cámara (en el espacio del modelo): no se entierra en el suelo.
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float dist = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	VERTEX = mix(VERTEX, eye, min(0.05 + dist * 0.002, 0.2) / max(dist, 0.3));
}

float hash(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n = i.x + i.y * 57.0;
	return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y);
}

// Espesor de la mancha (0 a 1) en p (-1 a 1): cuerpo irregular, borde comido y gotas sueltas.
float thickness(vec2 p) {
	vec2 q = p + v_seed;
	float r = length(p) + (noise(q * 2.3) - 0.5) * 0.75 + (noise(q * 6.1) - 0.5) * 0.32;
	float t = 1.0 - smoothstep(0.22, 0.56, r);
	for (int k = 0; k < 8; k++) {
		float s = v_seed + float(k) * 3.7;
		float angle = hash(s) * TAU;
		vec2 c = vec2(cos(angle), sin(angle)) * mix(0.42, 0.9, hash(s + 1.0));
		float size = mix(0.025, 0.09, hash(s + 2.0) * hash(s + 2.0));
		t = max(t, 0.8 - 0.8 * smoothstep(size * 0.4, size, distance(p, c)));
	}
	return t * (1.0 - smoothstep(0.88, 1.0, max(abs(p.x), abs(p.y))));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = thickness(p);
	if (t < 0.02) {
		discard;
	}
	float e = 0.03;
	vec2 slope = vec2(thickness(p + vec2(e, 0.0)) - thickness(p - vec2(e, 0.0)), thickness(p + vec2(0.0, e)) - thickness(p - vec2(0.0, e)));
	NORMAL = normalize(NORMAL - (TANGENT * slope.x + BINORMAL * slope.y) * 0.55);
	// Lo grueso, oscuro y brillante (mojado); el borde fino, más claro.
	float thick = smoothstep(0.15, 0.7, t);
	ALBEDO = v_color * mix(1.05, 0.6, thick) * (0.85 + 0.3 * noise(p * 11.0 + v_seed));
	ROUGHNESS = mix(0.5, 0.14, thick) + 0.12 * noise(p * 7.0 - v_seed);
	SPECULAR = 0.5;
	ALPHA = smoothstep(0.02, 0.5, t) * 0.92;
}

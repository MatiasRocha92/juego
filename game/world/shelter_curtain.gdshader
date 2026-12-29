shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// JUG-320 (D634): manta o lona que cierra un refugio: tejido, dos franjas gastadas, barro abajo y pliegues marcados.

uniform vec3 color : source_color = vec3(0.4, 0.38, 0.28);
uniform vec3 mud : source_color = vec3(0.3, 0.24, 0.18);
uniform float seed = 0.0;
// JUG-321: 1, lona vieja: sin franjas, remendada y deshilachada abajo.
uniform float rag = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = UV * vec2(1.2, 1.9);
	if (rag > 0.5 && UV.y > 0.985 - 0.085 * noise(vec2(uv.x * 7.0 + seed, 3.0)) - 0.05 * noise(vec2(uv.x * 41.0, seed))) {
		discard;
	}
	float weave = 0.5 + 0.25 * sin(uv.x * 1100.0) + 0.25 * sin(uv.y * 1100.0);
	float near = 1.0 - clamp(length(fwidth(uv)) / 0.004, 0.0, 1.0);
	vec3 base = color * mix(1.0, mix(0.8, 1.15, weave), near);
	base *= mix(0.78, 1.12, noise(uv * vec2(9.0, 2.2) + seed)) * mix(0.9, 1.08, noise(uv * 31.0 + seed));
	// Franjas de manta.
	float stripe = smoothstep(0.012, 0.004, abs(abs(uv.y - 1.62) - 0.035));
	base = mix(base, color * 1.7, stripe * 0.45 * (1.0 - rag));
	base *= mix(1.0, mix(0.6, 1.1, smoothstep(0.35, 0.6, noise(uv * vec2(3.1, 2.7) + seed * 1.7))), rag);
	float low = smoothstep(1.25, 1.95, uv.y + 0.35 * noise(uv * 6.0 + seed * 3.0));
	base = mix(base, mud * mix(0.7, 1.1, noise(uv * 40.0)), low * 0.75);
	ALBEDO = base;
	ROUGHNESS = 0.96;
	SPECULAR = 0.15;
	BACKLIGHT = color * 0.12;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

shader_type spatial;
render_mode diffuse_burley;

// JUG-320 (D634): madera y arpillera de las obras de campaña (FieldWorks), sin fotos: veta a lo largo de la pieza, nudos, grietas,
// corteza a medias en los troncos, anillos en las testas y tejido en los sacos. COLOR = tono de la pieza; alfa: 0 tabla, 0,5 saco,
// 1 tronco. La cuenta va en metros de la pieza: vale para cualquier tamaño.

uniform vec3 dirt : source_color = vec3(0.24, 0.19, 0.15);

varying vec3 local_pos;
varying vec3 local_normal;
varying flat float seed;
varying flat vec3 size;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_pos = VERTEX * size;
	local_normal = NORMAL;
	seed = fract(sin(dot(MODEL_MATRIX[3].xyz, vec3(12.9898, 78.233, 37.719))) * 4375.85);
}

void fragment() {
	vec3 tone = pow(COLOR.rgb, vec3(2.2));
	float far = clamp(length(fwidth(local_pos)) / 0.02, 0.0, 1.0);
	vec3 base = tone;
	float rough = 0.9;
	if (COLOR.a > 0.75) {
		// Tronco.
		float around = atan(local_pos.z, local_pos.y) * size.y * 0.5;
		if (abs(local_normal.x) > 0.7) {
			float r = length(local_pos.yz) / (size.y * 0.5);
			float ring = 0.5 + 0.5 * sin(r * 34.0 + noise(local_pos.yz * 30.0 + seed * 50.0) * 3.0);
			base = tone * mix(1.05, 1.5, ring) * mix(vec3(1.15, 1.02, 0.82), vec3(0.9), smoothstep(0.75, 1.0, r));
			base *= 1.0 - 0.5 * smoothstep(0.55, 0.62, noise(vec2(atan(local_pos.z, local_pos.y) * 2.0 + seed * 9.0, 0.0))) * smoothstep(0.2, 0.9, r);
		} else {
			float bark = smoothstep(0.42, 0.6, noise(vec2(local_pos.x * 2.2 + seed * 40.0, around * 7.0)) * 0.7 + noise(vec2(local_pos.x * 9.0, around * 26.0 + seed * 9.0)) * 0.3);
			float groove = noise(vec2(local_pos.x * 5.0 + seed * 11.0, around * 60.0));
			vec3 bare = tone * mix(0.85, 1.3, noise(vec2(local_pos.x * 2.0 + seed * 7.0, around * 90.0)));
			vec3 skin = tone * vec3(0.56, 0.47, 0.42) * mix(0.55, 1.25, groove);
			base = mix(bare, skin, bark);
		}
	} else if (COLOR.a > 0.25) {
		// Saco: tejido y arrugas.
		vec2 uv = local_pos.xz + local_pos.y;
		float weave = 0.5 + 0.25 * sin(uv.x * 900.0) + 0.25 * sin(uv.y * 900.0);
		float fold = noise(vec2(local_pos.x * 14.0 + seed * 30.0, local_pos.z * 9.0 + local_pos.y * 9.0));
		base = tone * mix(mix(0.8, 1.15, weave), 1.0, far) * mix(0.72, 1.15, fold);
		base = mix(base, dirt * dirt * 1.6, smoothstep(0.45, 0.9, noise(local_pos.xz * 5.0 + seed * 20.0)) * 0.55);
		rough = 0.97;
	} else {
		// Tabla.
		float across = abs(local_normal.z) > 0.6 ? local_pos.y : local_pos.z + 0.3;
		float along = local_pos.x + seed * 37.0;
		if (abs(local_normal.x) > 0.7) {
			base = tone * mix(0.7, 1.1, noise(local_pos.yz * vec2(60.0, 200.0)));
		} else {
			float wander = noise(vec2(along * 1.3, seed * 17.0)) * 0.05;
			float grain = noise(vec2(along * 2.5, (across + wander) * 130.0 + seed * 90.0));
			float wide = noise(vec2(along * 0.9, (across + wander) * 28.0 + seed * 31.0));
			base = tone * mix(0.72, 1.22, mix(grain, 0.5, far * 0.6)) * mix(0.8, 1.15, wide);
			// Nudos: uno cada tanto.
			vec2 cell = vec2(floor(along * 1.6), seed);
			vec2 knot = vec2((fract(along * 1.6) - 0.5) / 1.6, across - (hash(cell) - 0.5) * size.y * 0.7);
			float d = length(knot * vec2(1.0, 1.4));
			base *= 1.0 - 0.6 * (1.0 - smoothstep(0.008, 0.02, d)) * step(0.45, hash(cell + 3.1));
			// Rajas en las puntas.
			float tip = smoothstep(0.22, 0.0, size.x * 0.5 - abs(local_pos.x));
			base *= 1.0 - 0.7 * tip * smoothstep(0.72, 0.78, noise(vec2(along * 0.7, across * 45.0 + seed * 13.0)));
		}
	}
	// Barro salpicado, en manchas.
	vec3 mud = pow(dirt, vec3(1.0));
	float splash = smoothstep(0.52, 0.8, noise(vec2(local_pos.x * 3.0 + seed * 23.0, (local_pos.y + local_pos.z) * 5.0 + seed * 5.0)) * 0.7
			+ noise(vec2(local_pos.x * 17.0, (local_pos.y - local_pos.z) * 21.0 + seed * 71.0)) * 0.3);
	ALBEDO = mix(base, mud, splash * 0.55);
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}

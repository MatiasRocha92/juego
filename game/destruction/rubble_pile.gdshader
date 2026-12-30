shader_type spatial;
// JUG-333: montículo de escombro. Ladrillos partidos, tablas o terrones dibujados sobre polvo y argamasa, vistos desde arriba.
// CUSTOM0: altura anterior, espesor anterior, espesor nuevo y un número al azar. El borde fino se deshace en montoncitos.

instance uniform vec4 tint : source_color = vec4(0.5, 0.3, 0.22, 1.0);
instance uniform vec4 tint_b : source_color = vec4(0.4, 0.3, 0.2, 1.0);
instance uniform float share_b = 0.0;
instance uniform float piece_kind = 1.0;
instance uniform float grow = 1.0;
// JUG-334: 1 en el cráter del piso de una casa: tierra con pocos trozos.
instance uniform float earth = 0.0;
// Plantas ocultas, igual que en debris.gdshader.
const int MAX_CUTAWAYS = 8;
uniform int cut_count = 0;
uniform vec4 cut_centers[MAX_CUTAWAYS];
uniform vec4 cut_halves[MAX_CUTAWAYS];
uniform vec3 dust : source_color = vec3(0.60, 0.565, 0.51);

varying vec3 spot;
varying float thick;

vec3 hash3(vec2 c) {
	vec3 p = fract(vec3(c.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash3(i).x, hash3(i + vec2(1.0, 0.0)).x, f.x), mix(hash3(i + vec2(0.0, 1.0)).x, hash3(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

bool is_cut(vec3 at) {
	for (int k = 0; k < cut_count; k++) {
		vec3 d = at - cut_centers[k].xyz;
		vec2 axis = vec2(cut_centers[k].w, cut_halves[k].w);
		vec3 local = vec3(dot(d.xz, axis), d.y, dot(d.xz, vec2(-axis.y, axis.x)));
		if (all(lessThan(abs(local), cut_halves[k].xyz))) {
			return true;
		}
	}
	return false;
}

// La pieza de más arriba que tapa `p`: altura (0: ninguna), inclinación y tono.
vec4 pieces(vec2 p, float cell, vec2 half_size, float amount) {
	vec4 best = vec4(0.0);
	vec2 base = floor(p / cell);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec3 r = hash3(c + 7.0);
			if (r.z > amount) {
				continue;
			}
			vec3 q = hash3(c * 1.7 + 41.0);
			float a = q.x * 6.2832;
			vec2 d = p - (c + 0.15 + 0.7 * r.xy) * cell;
			d = vec2(dot(d, vec2(cos(a), sin(a))), dot(d, vec2(-sin(a), cos(a))));
			vec2 size = half_size * vec2(0.45 + 0.6 * q.y, 0.75 + 0.35 * q.z);
			vec2 inside = size - abs(d) - 0.007 * value_noise(p * 45.0);
			float edge = min(inside.x, inside.y);
			float height = 0.35 + 0.65 * fract(r.x * 7.3 + q.y * 3.1);
			if (edge > 0.0 && height > best.x) {
				best = vec4(height, (q.yz - 0.5) * 0.9, edge);
			}
		}
	}
	return best;
}

void vertex() {
	VERTEX.y = mix(CUSTOM0.x, VERTEX.y, grow);
	thick = mix(CUSTOM0.y, CUSTOM0.z, grow);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (cut_count > 0 && is_cut(spot)) {
		discard;
	}
	vec2 p = spot.xz + vec2(spot.y * 0.6, spot.y * 0.35);
	float grain = value_noise(p * 9.0) * 0.55 + value_noise(p * 27.0) * 0.3 + value_noise(p * 80.0) * 0.15;
	if (earth < 0.5 && thick < 0.012 + 0.11 * grain * grain) {
		discard;
	}
	int kind = int(piece_kind + 0.5);
	vec2 size = kind == 1 ? vec2(0.125, 0.06) : kind == 2 ? vec2(0.34, 0.05) : kind == 0 ? vec2(0.10, 0.085) : vec2(0.17, 0.12);
	float full = smoothstep(0.02, 0.16, thick);
	vec4 big = pieces(p, size.x * 1.25, size, mix(0.25 + 0.55 * full, 0.07, earth));
	vec4 small = pieces(p + 13.7, size.x * 0.52, size * vec2(0.42, 0.6), mix(0.9, 0.12, earth));
	// De lejos los trozos miden menos que un píxel: se funden en su color medio.
	float blur = smoothstep(0.02, 0.09, length(fwidth(p)));
	vec3 powder = mix(dust, tint.rgb, 0.35) * (0.5 + 0.5 * grain);
	if (earth > 0.5) {
		// Tierra removida, con vetas más claras y el centro quemado.
		float lumps = value_noise(p * 2.3) * 0.5 + value_noise(p * 6.0 + 9.0) * 0.5;
		powder = mix(vec3(0.05, 0.033, 0.02), vec3(0.2, 0.132, 0.08), clamp(lumps * 0.7 + grain * 0.45 - 0.1, 0.0, 1.0));
	}
	vec3 color = powder;
	vec2 lean = vec2(0.0);
	vec4 top = big.x > 0.0 ? big : small;
	if (top.x > 0.0) {
		float tone = 0.62 + 0.6 * fract(top.x * 17.0 + top.y * 5.0);
		vec3 piece = mix(tint.rgb, tint_b.rgb, step(1.0 - share_b, fract(top.y * 23.0 + top.x * 3.0))) * tone;
		// Uno de cada cinco es de revoque o argamasa.
		piece = mix(piece, dust * (0.8 + 0.4 * tone), step(0.8, fract(top.x * 31.0 + top.z * 9.0)));
		piece = mix(piece, powder, 0.1 + 0.35 * smoothstep(0.55, 0.8, value_noise(p * 22.0 + 5.0)));
		color = piece * (0.72 + 0.28 * smoothstep(0.0, 0.012, top.w));
		lean = top.yz;
	} else {
		// Hueco entre trozos.
		color *= mix(0.66, 1.0, earth);
	}
	vec3 mean = mix(powder, tint.rgb * 0.85, mix(0.5, 0.05, earth));
	ALBEDO = mix(color, mean, blur);
	vec2 bump = mix(lean, vec2(0.0), blur) + (vec2(value_noise(p * 40.0), value_noise(p * 40.0 + 91.0)) - 0.5) * 0.35 * (1.0 - blur);
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(bump.x, 0.0, bump.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	ROUGHNESS = 0.96;
	SPECULAR = 0.2;
	AO = mix(0.75, 1.0, top.x);
}

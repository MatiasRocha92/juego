// JUG-276 (D538): viento y onda expansiva para todo lo que crece (copas, ramas y pasto).
// `blasts` lo escribe VegetationBlast: x, z del centro, edad (s de simulación) y alcance (m: hasta ahí, empujón pleno).
const int MAX_BLASTS = 6;
uniform int blast_count = 0;
uniform vec4 blasts[MAX_BLASTS];

// Empujón horizontal en p: llega a la velocidad del sonido, vuelve hacia atrás y se amortigua.
vec2 blast_push(vec2 p) {
	vec2 total = vec2(0.0);
	for (int i = 0; i < blast_count; i++) {
		vec2 d = p - blasts[i].xy;
		float far = length(d);
		float t = blasts[i].z - far / 340.0;
		if (t <= 0.0) {
			continue;
		}
		float force = min(1.0, pow(blasts[i].w / max(far, 1.0), 1.5));
		float swing = smoothstep(0.0, 0.06, t) * exp(-t * 1.5) * cos(t * 5.2);
		total += d / max(far, 0.5) * force * swing;
	}
	return total;
}

// Cuánto tiembla el follaje en p por ondas recientes (0–1).
float blast_shake(vec2 p) {
	float total = 0.0;
	for (int i = 0; i < blast_count; i++) {
		float far = distance(p, blasts[i].xy);
		float t = blasts[i].z - far / 340.0;
		if (t > 0.0) {
			total += min(1.0, pow(blasts[i].w * 1.6 / max(far, 1.0), 1.5)) * exp(-t * 0.9);
		}
	}
	return min(total, 1.0);
}

// Ráfagas que cruzan el mapa (0–1).
float gust(vec2 p) {
	float a = sin(dot(p, vec2(0.055, 0.031)) - TIME * 0.75);
	float b = sin(dot(p, vec2(-0.021, 0.083)) - TIME * 0.47 + 1.7);
	return clamp(0.5 + 0.35 * a + 0.3 * b, 0.0, 1.0);
}

// Corrimiento de un punto del árbol en el mundo. up: alto relativo (0 pie, 1 punta); tall: alto del árbol (m).
vec3 tree_sway(vec2 root, float up, float tall) {
	vec2 push = blast_push(root);
	float breeze = 0.35 + 0.65 * gust(root);
	vec2 lean = vec2(0.8, 0.45) * breeze * (0.6 + 0.4 * sin(TIME * 1.1 + root.x * 0.7 + root.y * 0.4)) * 0.012;
	lean += push * 0.15;
	vec2 shift = lean * tall * up * up;
	return vec3(shift.x, -dot(shift, shift) / max(tall, 1.0) * 0.5, shift.y);
}

shader_type spatial;
// JUG-224: fogonazo de boca (MuzzleEffect). Mallas planas cruzadas: el cono de adelante y los lóbulos de la cruz
// (UV.x a lo ancho, UV.y desde la boca hacia la punta); con `radial` es el núcleo, un cuadrado que mira a la
// cámara. Suma luz (blend_add) y no escribe profundidad: dura uno o dos cuadros.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform float intensity = 1.0;
uniform float seed = 0.0;
uniform bool radial = false;
// JUG-247: bocanada de fuego (cuadrado que mira a la cámara con ruido fractal): la bola de fuego de la boca y los
// chorros de llama del freno de boca.
uniform bool puff = false;
// JUG-245: rayos de estrella del núcleo (cantidad; ángulos sorteados con la semilla).
uniform int rays = 4;
varying float v_branch;
uniform vec3 hot_color = vec3(1.0, 0.95, 0.78);
// JUG-246: llama más naranja y con cuerpo (era casi toda blanca amarilla y fina).
uniform vec3 mid_color = vec3(1.0, 0.5, 0.12);
uniform vec3 tip_color = vec3(0.9, 0.22, 0.03);

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i + seed * 13.1), hash(i + 1.0 + seed * 13.1), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	v_branch = COLOR.r;
	if (radial || puff) {
		// Cuadrado que mira a la cámara, centrado en el origen del nodo, un poco hacia la cámara.
		vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float size = length(MODEL_MATRIX[0].xyz);
		center += normalize(-center) * (radial ? 0.25 : 0.1);
		MODELVIEW_MATRIX = mat4(1.0);
		VERTEX = center + vec3(VERTEX.xy * size, 0.0);
		MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	}
}

// Hash sin senos de números grandes (con sin() de argumentos grandes la GPU daba bloques cuadrados).
float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031 + fract(seed * 0.0137));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float w = 0.55;
	for (int k = 0; k < 4; k++) {
		v += vnoise(p) * w;
		p = p * 2.03 + vec2(1.7, 9.2);
		w *= 0.5;
	}
	return v;
}

void fragment() {
	vec3 color;
	float a;
	if (puff) {
		// JUG-247: lengua de fuego: borde roto por ruido fractal, núcleo amarillo, borde naranja rojizo.
		vec2 p = UV * 2.0 - 1.0;
		float n = fbm(p * 2.6 + vec2(3.1, 1.7));
		float r = length(p) + (n - 0.5) * 0.85;
		a = 1.0 - smoothstep(0.35, 0.95, r);
		float heat = clamp((1.0 - r) * 1.3 * (0.55 + 0.7 * n), 0.0, 1.0);
		color = mix(tip_color, mid_color, smoothstep(0.15, 0.6, heat));
		color = mix(color, hot_color, smoothstep(0.75, 1.0, heat));
		a *= (0.6 + 0.5 * n) * 0.55;
	} else if (radial) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		// Núcleo blanco, halo amarillo y unas puntas cortas irregulares.
		float spikes = pow(max(noise(ang * 3.0 + 10.0) , 0.0), 3.0) * 0.6;
		a = exp(-r * r * 9.0) + 0.35 * exp(-r * r * 3.0) * (0.7 + spikes);
		// JUG-245: destello: rayos finos de largo y ángulo al azar en cada tiro.
		for (int k = 0; k < 6; k++) {
			if (k >= rays) break;
			float ra = hash(float(k) * 7.3 + seed) * 6.28318;
			float rl = mix(0.45, 1.0, hash(float(k) * 3.1 + seed * 1.7));
			vec2 d = vec2(cos(ra), sin(ra));
			float along = dot(p, d);
			float across = abs(p.x * d.y - p.y * d.x);
			float ray = (1.0 - smoothstep(0.0, 0.035 + 0.02 * (1.0 - abs(along)), across)) * (1.0 - smoothstep(0.0, rl, abs(along)));
			a += ray * 0.9;
		}
		a *= 1.0 - smoothstep(0.85, 1.0, r);
		color = mix(mid_color, hot_color, clamp(exp(-r * r * 6.0) * 1.4, 0.0, 1.0));
	} else {
		// JUG-245: cada rama con su largo en este tiro (0,45–1,15 del largo de la malla).
		float len_k = mix(0.45, 1.15, hash(floor(v_branch * 10.0 + 0.5) * 5.7 + seed * 2.3));
		float v = UV.y / len_k;
		if (v > 1.0) discard;
		float u = abs(UV.x * 2.0 - 1.0);
		// Llama: ancha cerca de la boca y en punta, con el borde roto por un ruido a lo largo.
		float width = pow(1.0 - v, 0.7) * (0.55 + 0.45 * sin(3.14159 * min(v * 1.8, 1.0)));
		width *= 0.75 + 0.5 * noise(v * 7.0);
		a = 1.0 - smoothstep(width * 0.45, width, u);
		a *= pow(1.0 - v, 0.9) * (0.8 + 0.5 * noise(v * 11.0 + 3.0));
		float heat = clamp((1.0 - v) * (1.0 - u / max(width, 0.01)), 0.0, 1.0);
		color = mix(tip_color, mid_color, smoothstep(0.05, 0.45, heat));
		color = mix(color, hot_color, smoothstep(0.5, 0.9, heat));
	}
	// blend_add suma ALBEDO × ALPHA.
	// JUG-246: la llama algo menos (3 → 2,2): de cerca saturaba a blanco y no se veía naranja.
	// JUG-247: las bocanadas se suman entre ellas: menos brillo cada una para que el conjunto quede naranja y no blanco.
	ALBEDO = color * (radial ? 3.0 : puff ? 1.5 : 2.2) * max(night_gain, 1.0);
	ALPHA = clamp(a * intensity, 0.0, 1.0);
}

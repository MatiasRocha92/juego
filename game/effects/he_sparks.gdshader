shader_type spatial;
// JUG-313 (D627; dibujos/explosion-25mm-30mm-HE.png): chispas de un proyectil HE de 25 o 30 mm. Cada instancia es un
// estallido entero: una malla de HeBurstFx.SPARKS cuadrados, siempre la misma cantidad. La dirección, la rapidez, la
// vida y el vuelo de cada chispa salen aquí de su número (UV2.x) y la semilla del estallido; la CPU solo sube una
// instancia. Salen como rayitas, el aire las frena y quedan como puntos blancos que se apagan de golpe.
// Datos de la instancia (HeBurstFx.play): MODEL_MATRIX[0] = eje de salida; [1] = (instante, semilla, suelo respecto del
// origen); [2] = costado (tangente, hacia donde se cargan las formas de lado); [3] = punto. COLOR = (forma, aplastado
// contra la superficie, rapidez, vida). INSTANCE_CUSTOM = (grosor, calidez, rebote, frenado).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
// Radio del disco de brillo, en altos de la ventana, y parte de las chispas que lo llevan.
uniform float night_ring = 0.015;
uniform float night_ring_share = 0.34;
uniform float now = 0.0;
uniform float gravity = 9.8;
// Segundos de «exposición»: el largo de la rayita es la velocidad por esto.
uniform float exposure = 0.012;
// Ancho mínimo en píxeles, para que de lejos no parpadeen.
uniform float min_pixels = 2.4;
uniform vec3 white_color = vec3(1.0, 0.95, 0.82);
uniform vec3 warm_color = vec3(1.0, 0.72, 0.36);
uniform vec3 dying_color = vec3(1.0, 0.42, 0.1);
uniform float gain = 3.2;

varying vec3 v_color;
varying float v_alpha;
varying float v_long;
varying float v_ring;
varying vec2 v_at;
varying vec2 v_size;

uvec4 pcg(uvec4 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
	v ^= v >> 16u;
	v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
	return v;
}

vec4 rnd(uint id, uint seed, uint salt) {
	return vec4(pcg(uvec4(id, seed, salt, id ^ (salt * 7919u))) >> 8u) / 16777216.0;
}

// Dirección en el marco del estallido (y = eje de salida, x = costado) y parte de la rapidez máxima.
vec4 launch(int pattern, vec4 a, vec4 b, uint seed) {
	float yaw = a.x * TAU;
	float tilt;
	// Más chispas cerca de la cáscara y unas cuantas lentas que llenan el medio.
	float speed = a.z < 0.32 ? mix(0.12, 0.6, a.w) : mix(0.55, 1.0, sqrt(a.w));
	if (pattern == 1) {
		// Corona: un anillo abierto y poco en el medio.
		tilt = mix(0.75, 1.15, a.y);
		speed = a.z < 0.2 ? speed * 0.6 : mix(0.75, 1.0, a.w);
	} else if (pattern == 2) {
		// Doble: dos abanicos, uno a cada lado.
		yaw = (a.x < 0.5 ? 0.0 : PI) + (b.x + b.y - 1.0) * 0.95;
		tilt = mix(0.35, 1.4, sqrt(a.y));
	} else if (pattern == 3) {
		// Hacia un lado: casi todo sale para donde seguía el proyectil.
		yaw = a.z < 0.85 ? (b.x + b.y - 1.0) * 1.25 : yaw;
		tilt = mix(0.3, 1.35, a.y);
		speed *= a.z < 0.85 ? 1.15 : 0.6;
	} else if (pattern == 4) {
		// Chorros: varios ramos apretados.
		uint jets = 5u + seed % 4u;
		uint k = uint(b.z * float(jets));
		vec4 j = rnd(k, seed, 91u);
		yaw = (float(k) + j.x * 0.7) / float(jets) * TAU + (b.x + b.y - 1.0) * 0.3;
		tilt = mix(0.25, 1.35, j.y) + (a.y - 0.5) * 0.28;
		speed *= mix(0.6, 1.15, j.z);
	} else if (pattern == 5) {
		// Media bola pareja.
		tilt = acos(1.0 - a.y);
	} else if (pattern == 6) {
		// Surtidor: alto y angosto, con una falda baja.
		tilt = a.z < 0.68 ? 0.5 * sqrt(a.y) : mix(1.05, 1.4, a.y);
		speed = a.z < 0.68 ? mix(0.35, 1.2, a.w) : mix(0.3, 0.75, a.w);
	} else {
		// Abanico: lo de la foto, más ancho que alto.
		tilt = mix(0.1, 1.42, sqrt(a.y));
	}
	return vec4(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw), speed);
}

// Titileo de una chispa en la cámara nocturna: ruido suave propio, con algún destello.
float twinkle(float id, float t) {
	float rate = mix(9.0, 21.0, fract(id * 0.7548));
	float k = t * rate + id * 3.71;
	float i = floor(k);
	float a = fract(sin((i + id * 17.3) * 12.9898) * 43758.5453);
	float b = fract(sin((i + 1.0 + id * 17.3) * 12.9898) * 43758.5453);
	float n = mix(a, b, smoothstep(0.0, 1.0, k - i));
	return 0.3 + 0.75 * n + 0.8 * smoothstep(0.82, 1.0, n);
}

// Punto blanco con su disco de brillo (el halo de un tubo de imagen: mide lo mismo de cerca y de lejos).
// `at`: metros desde la cabeza (x al costado, y hacia adelante); `len`, `width`: la rayita; `ring`: radio del disco.
// Devuelve (cuánto es núcleo, transparencia).
vec2 night_spark(vec2 at, float len, float width, float ring) {
	float r = length(vec2(at.x, at.y - clamp(at.y, -len, 0.0))) / max(width * 0.5, 0.0001);
	float body = 1.0 - smoothstep(0.55, 1.1, r);
	float d = length(at) / max(ring, 0.0001);
	float disc = ring > 0.0 ? (1.0 - smoothstep(0.86, 1.0, d)) * (0.34 + 0.2 * smoothstep(0.55, 0.9, d) + 0.5 * exp(-d * d * 9.0)) : 0.0;
	return vec2(body, max(body, disc));
}

vec3 fly(vec3 v, float t, float k) {
	vec3 g = vec3(0.0, -gravity / k, 0.0);
	return g * t + (v - g) * (1.0 - exp(-k * t)) / k;
}

void vertex() {
	vec3 axis = MODEL_MATRIX[0].xyz;
	vec3 info = MODEL_MATRIX[1].xyz;
	vec3 side = MODEL_MATRIX[2].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float age = now - info.x;
	uint seed = floatBitsToUint(info.y);
	uint id = uint(UV2.x + 0.5);
	vec4 a = rnd(id, seed, 1u);
	vec4 b = rnd(id, seed, 2u);
	vec4 c = rnd(id, seed, 3u);
	float life = mix(0.28, 1.0, c.x * sqrt(c.x)) * COLOR.a;
	// Unas pocas pesadas llegan más lejos y duran más.
	bool heavy = c.y > 0.94;
	life *= heavy ? 1.5 : 1.0;
	float drag = INSTANCE_CUSTOM.w * (heavy ? 0.55 : mix(0.8, 1.35, c.z));
	vec4 l = launch(int(COLOR.r + 0.5), a, b, seed);
	l.y *= 1.0 - COLOR.g;
	vec3 local = normalize(l.xyz + vec3(0.0, 0.03, 0.0));
	vec3 dir = side * local.x + axis * local.y + cross(side, axis) * local.z;
	vec3 v0 = dir * l.w * COLOR.b;
	float t = clamp(age, 0.0, life);
	vec3 p = fly(v0, t, drag);
	float e = exp(-drag * t);
	vec3 g = vec3(0.0, -gravity / drag, 0.0);
	vec3 vel = g + (v0 - g) * e;
	vec3 start = vec3(0.0);
	float floor_y = info.z + 0.02;
	if (p.y < floor_y) {
		// Tocó el suelo: el instante por mitades, un rebote y después queda quieta.
		float lo = 0.0;
		float hi = t;
		for (int i = 0; i < 9; i++) {
			float mid = (lo + hi) * 0.5;
			if (fly(v0, mid, drag).y < floor_y) { hi = mid; } else { lo = mid; }
		}
		vec3 vh = g + (v0 - g) * exp(-drag * lo);
		start = fly(v0, lo, drag);
		start.y = floor_y;
		vec3 vb = vec3(vh.x * 0.55, abs(vh.y) * INSTANCE_CUSTOM.z, vh.z * 0.55);
		float dt = t - lo;
		p = start + fly(vb, dt, drag);
		vel = g + (vb - g) * exp(-drag * dt);
		if (p.y < floor_y) {
			p.y = floor_y;
			vel = vec3(0.0);
		}
	}
	// Brilla parejo y se apaga de golpe al final; algunas dan un último destello.
	float s = clamp(age / life, 0.0, 1.0);
	float fade = 1.0 - smoothstep(0.72, 1.0, s);
	float pop = c.w > 0.8 ? 1.0 + 1.6 * smoothstep(0.62, 0.7, s) * (1.0 - smoothstep(0.7, 0.8, s)) : 1.0;
	float warm = clamp(INSTANCE_CUSTOM.y + (b.w - 0.5) * 0.35, 0.0, 1.0);
	vec3 tint = mix(white_color, warm_color, warm);
	v_color = mix(tint, dying_color, smoothstep(0.7, 1.0, s) * 0.8) * gain * pop;
	v_alpha = fade;
	float width = INSTANCE_CUSTOM.x * mix(0.7, 1.35, b.z) * (heavy ? 1.35 : 1.0) * mix(0.55, 1.0, fade) * sqrt(pop);
	if (age < 0.0 || age >= life) {
		width = 0.0;
	}
	vec3 center = (VIEW_MATRIX * vec4(origin + p, 1.0)).xyz;
	if (width > 0.0) {
		float pixel = 2.0 * max(-center.z, 0.01) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		width = max(width, pixel * min_pixels * mix(0.8, 1.25, b.z));
	}
	vec3 v = (VIEW_MATRIX * vec4(vel, 0.0)).xyz;
	vec2 along = length(v.xy) > 0.0001 ? normalize(v.xy) : vec2(0.0, 1.0);
	vec2 across = vec2(-along.y, along.x);
	// La rayita no pasa del punto de donde salió.
	float flown = length((VIEW_MATRIX * vec4(p - start, 0.0)).xy);
	float len = width > 0.0 ? min(length(v.xy) * exposure, flown) : 0.0;
	v_long = width > 0.0 ? len / width : 0.0;
	v_ring = 0.0;
	float margin = width * 0.5;
	if (night_gain > 0.0 && width > 0.0) {
		// El tubo ve también las brasas: brillan casi hasta el final, titilando.
		float blink = twinkle(float(id) + fract(info.y) * 50.0, now);
		v_color = white_color * gain * night_gain * blink * (1.0 - 0.6 * smoothstep(0.8, 1.0, s));
		v_alpha = 1.0 - smoothstep(0.9, 1.0, s);
		// (Con Vulkan ese término es negativo.)
		float high = 2.0 * max(-center.z, 0.01) / abs(PROJECTION_MATRIX[1][1]);
		if (c.w < night_ring_share || heavy) {
			v_ring = high * night_ring * mix(0.6, 1.0, a.z) * mix(0.8, 1.05, clamp(blink, 0.0, 1.0)) * smoothstep(0.02, 0.09, age);
		}
		width = max(width * 0.7, high * 0.0026);
		margin = max(width, v_ring);
	}
	v_size = vec2(width, len);
	// El cuadrado: ancho 1 grosor; largo, la rayita más medio grosor en cada punta.
	v_at = vec2(VERTEX.x * 2.0 * margin, (VERTEX.y - 1.0) * len + (VERTEX.y - 0.5) * 2.0 * margin);
	vec2 offset = across * v_at.x + along * v_at.y;
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = center + vec3(offset, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// Distancia a la rayita (una cápsula): punto redondo cuando está casi quieta.
	float y = UV.y * (v_long + 1.0) - 0.5;
	float r = length(vec2(UV.x - 0.5, y - clamp(y, 0.0, v_long))) * 2.0;
	float tail = mix(0.3, 1.0, v_long > 0.01 ? clamp(y / v_long, 0.0, 1.0) : 1.0);
	// Núcleo blanco y un borde cálido que se funde.
	float body = 1.0 - smoothstep(0.2, 0.62, r);
	float halo = 1.0 - smoothstep(0.3, 1.0, r);
	ALBEDO = mix(v_color * vec3(1.0, 0.62, 0.28) * 0.75, v_color, body);
	ALPHA = v_alpha * tail * max(body, halo * halo * 0.6);
	if (night_gain > 0.0) {
		vec2 spark = night_spark(v_at, v_size.y, v_size.x, v_ring);
		ALBEDO = v_color * mix(0.2, 1.0, spark.x);
		ALPHA = v_alpha * spark.y;
	}
}

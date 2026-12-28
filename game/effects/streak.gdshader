shader_type spatial;
// JUG-122 (D314): trocito de tierra lanzado, estirado en la dirección en que se mueve (como en una foto con
// movimiento). COLOR: color y alfa.
// JUG-135 (D329): la posición y la velocidad se calculan aquí con la fórmula exacta del vuelo (gravedad y
// frenado) desde el punto de salida (EjectaStreaks sube solo los cambios). Datos de cada instancia:
// - origen: punto de salida del tramo actual; INSTANCE_CUSTOM.xyz: velocidad de salida; .w: grosor (m);
// - MODEL_MATRIX[0].xyz: (instante de salida, vida, segundos al rojo);
// - MODEL_MATRIX[1].xyz: (instante del tramo, parado 0/1, instante del choque o -1);
// - MODEL_MATRIX[2].xyz: punto del choque.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

global uniform vec3 day_light;

// Segundos de «exposición»: el largo del trazo es la velocidad por esto.
uniform float exposure = 0.03;
// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform float night_ring = 0.013;
uniform float now = 0.0;
uniform float drag = 0.25;
uniform float gravity = 9.8;
uniform vec3 hot_color = vec3(1.0, 0.66, 0.3);
uniform vec3 warm_color = vec3(1.0, 0.36, 0.06);
uniform vec3 cool_color = vec3(0.35, 0.04, 0.01);
// JUG-229: ancho mínimo en píxeles (0: sin mínimo). De lejos un trazo de 2 cm queda en menos de un píxel y
// parpadea: se ensancha hasta este mínimo y se transparenta en proporción (√) para no ganar brillo.
uniform float min_pixels = 0.0;
// JUG-240: cuánto del brillo conserva al ensancharse (0: se transparenta en proporción, como siempre; 1: conserva todo,
// como una cámara que satura: las chispas de los impactos se ven de lejos como en el video).
uniform float far_keep = 0.0;
// JUG-243: cuánto se aviva el color al rojo vivo (2,5 de siempre; los pedazos encendidos, menos: si no el naranja se
// satura a amarillo pálido casi blanco).
uniform float heat_gain = 2.5;
// JUG-231: chispas: la cola se afina hacia atrás (0: sin afinar) y no pasa del punto de salida del tramo.
uniform float taper = 0.0;

varying vec4 tint;
// Chispa encendida vista de noche: grosor, largo, radio del disco (m) y si lo es.
varying vec4 v_night;
varying vec2 v_at;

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

void vertex() {
	vec3 spawn_life_heat = MODEL_MATRIX[0].xyz;
	vec3 base_rest_hit = MODEL_MATRIX[1].xyz;
	vec3 hit_point = MODEL_MATRIX[2].xyz;
	vec3 p0 = MODEL_MATRIX[3].xyz;
	vec3 v0 = INSTANCE_CUSTOM.xyz;
	float width = INSTANCE_CUSTOM.w;
	float age = now - spawn_life_heat.x;
	float life = spawn_life_heat.y;
	float heat = spawn_life_heat.z;
	bool resting = base_rest_hit.y > 0.5;
	float hit_time = base_rest_hit.z;
	vec3 pos = p0;
	vec3 velocity = vec3(0.0);
	if (!resting) {
		if (hit_time >= 0.0 && now >= hit_time) {
			pos = hit_point;
		} else {
			float dt = max(now - base_rest_hit.x, 0.0);
			vec3 g = vec3(0.0, -gravity / drag, 0.0);
			float e = exp(-drag * dt);
			pos = p0 + g * dt + (v0 - g) * (1.0 - e) / drag;
			velocity = g + (v0 - g) * e;
		}
	}
	// Color: se apaga con la edad, deprisa si está parado; las esquirlas brillan al rojo y se enfrían.
	float t = clamp(age / max(life, 0.001), 0.0, 1.0);
	// JUG-316: la tierra y las piedras se ven con la luz de la hora; lo que está al rojo brilla solo.
	vec4 color = vec4(COLOR.rgb * day_light, COLOR.a);
	float fade = (1.0 - t) * (resting ? 0.35 : 1.0);
	if (heat > 0.0) {
		float hot = clamp(1.0 - age / heat, 0.0, 1.0);
		vec3 ember = mix(mix(hot_color, warm_color, 1.0 - hot), cool_color, clamp(1.0 - hot * 2.0, 0.0, 1.0));
		color.rgb = mix(color.rgb, ember * (1.0 + heat_gain * hot * hot), clamp(hot * 3.0, 0.0, 1.0));
		color.a = max(color.a, hot);
		fade = max(fade, hot);
	}
	color.a *= fade;
	tint = color;
	// Fuera de su vida: sin superficie.
	if (age < 0.0 || age >= life) {
		width = 0.0;
	}
	vec3 center = (VIEW_MATRIX * vec4(pos, 1.0)).xyz;
	if (min_pixels > 0.0 && width > 0.0) {
		float pixel = 2.0 * max(-center.z, 0.01) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float wide = max(width, pixel * min_pixels);
		tint.a *= mix(sqrt(width / wide), 1.0, far_keep);
		width = wide;
	}
	vec3 v = (VIEW_MATRIX * vec4(velocity, 0.0)).xyz;
	vec2 along = length(v.xy) > 0.0001 ? normalize(v.xy) : vec2(0.0, 1.0);
	vec2 side = vec2(-along.y, along.x);
	float len = width > 0.0 ? max(length(v.xy) * exposure, width) : 0.0;
	float thick = width;
	if (taper > 0.0 && width > 0.0) {
		vec3 start = (VIEW_MATRIX * vec4(p0, 1.0)).xyz;
		len = min(len, max(length(center.xy - start.xy), width));
		thick = width * mix(1.0 - taper, 1.0, VERTEX.y);
	}
	// QuadMesh de 1 × 1 con y de 0 a 1: la cabeza (y = 1) en la partícula y la cola detrás.
	vec2 offset = side * VERTEX.x * thick + along * (VERTEX.y - 1.0) * len;
	v_night = vec4(0.0);
	v_at = vec2(0.0);
	float ember = heat > 0.0 ? clamp(1.0 - age / heat, 0.0, 1.0) : 0.0;
	if (night_gain > 0.0 && width > 0.0 && ember > 0.0) {
		float id = fract(dot(v0, vec3(0.317, 0.731, 0.193)) + spawn_life_heat.x * 7.3);
		float blink = twinkle(id * 97.0, now);
		tint = vec4(hot_color * 2.0 * night_gain * blink * smoothstep(0.0, 0.25, ember), 1.0);
		float ring = id < 0.3 ? 2.0 * max(-center.z, 0.01) / abs(PROJECTION_MATRIX[1][1]) * night_ring * mix(0.6, 1.0, id / 0.3) : 0.0;
		v_night = vec4(width, len, ring, 1.0);
		float margin = max(width, ring);
		v_at = vec2(VERTEX.x * 2.0 * margin, (VERTEX.y - 1.0) * len + (VERTEX.y - 0.5) * 2.0 * margin);
		offset = side * v_at.x + along * v_at.y;
	}
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = center + vec3(offset, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	// Más denso en el centro del trazo y en la cabeza.
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float head = mix(0.35, 1.0, 1.0 - UV.y);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * smoothstep(0.0, 0.6, across) * head;
	if (v_night.w > 0.5) {
		vec2 spark = night_spark(v_at, v_night.y, v_night.x, v_night.z);
		ALBEDO = tint.rgb * mix(0.2, 1.0, spark.x);
		ALPHA = spark.y;
	}
}

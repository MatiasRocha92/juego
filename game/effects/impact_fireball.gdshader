shader_type spatial;
// JUG-231: destello de un impacto contra blindaje con forma y color (en lugar del disco blanco con rayos de estrella):
// una bola breve de 2–6 cuadros con borde lobulado que se abre, turbulencia adentro, núcleo blanco y borde que se
// enfría. Dos familias por instancia (`warmth`):
// - 0 = choque de un perforante (APDS, AP): chispazo blanco azulado compacto, casi sin fuego;
// - 1 = carga explosiva o incendiaria (HEI, API, HEAT): núcleo blanco, amarillo, borde naranja y rojo oscuro, con
//   lóbulos más marcados.
// Referencias reales (docs/tareas/JUG-231.md): el destello dura menos de un cuadro de video con un pico y una cola;
// en el HEI la bola naranja es lo que domina, en el perforante el destello es blanco y chico y lo que se ve son las
// chispas.
// Cuadrado que mira a la cámara (ArmorImpactFx / ShellImpactEffect, un MultiMesh). Datos de cada instancia:
// origen = centro; INSTANCE_CUSTOM = (instante, semilla, diámetro en m, duración en s); COLOR.r = warmth (0–1),
// COLOR.g = brillo (1 normal). Sin colores en el MultiMesh, COLOR es blanco: bola explosiva de brillo 1.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform float now = 0.0;
// Cuánto se acerca a la cámara (m, más la mitad del tamaño), para que la chapa no corte la bola.
uniform float pull = 0.6;

varying float v_t;
varying float v_seed;
varying float v_warm;
varying float v_gain;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.03 + 7.1) * 0.3 + vnoise(p * 4.11 + 3.7) * 0.15;
}

void vertex() {
	vec4 data = INSTANCE_CUSTOM;
	float age = now - data.x;
	float life = max(data.w, 0.001);
	v_t = clamp(age / life, 0.0, 1.0);
	v_seed = data.y;
	v_warm = COLOR.r;
	v_gain = COLOR.g;
	// Se abre deprisa al principio (raíz del tiempo).
	float size = (age < 0.0 || age > life) ? 0.0 : data.z * (0.5 + 0.5 * sqrt(v_t));
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	center += normalize(-center) * min(pull + data.z * 0.5, length(center) * 0.5);
	MODELVIEW_MATRIX = mat4(1.0);
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
}

// Rampa de temperatura (0 frío, 1 blanco).
vec3 ramp(float k, float warm) {
	// JUG-233: naranja más saturado; el blanco solo en lo más caliente del núcleo.
	// JUG-239: con la luz del campo de batalla (tonemap fílmico, exposición 1,4 y glow desde 1,3) el núcleo blanco se
	// quemaba a blanco puro: el núcleo es amarillo (rojo > verde >> azul) y el borde naranja, como en el video real;
	// el perforante, amarillo pálido (no blanco azulado: en el video todos los impactos tiñen de amarillo).
	vec3 hot_fire = mix(mix(vec3(0.5, 0.06, 0.0), vec3(1.0, 0.36, 0.03), smoothstep(0.0, 0.35, k)),
		mix(vec3(1.0, 0.6, 0.12), vec3(1.0, 0.8, 0.34), smoothstep(0.8, 1.0, k)), smoothstep(0.35, 0.72, k));
	vec3 kinetic = mix(mix(vec3(0.7, 0.5, 0.3), vec3(1.0, 0.78, 0.45), smoothstep(0.0, 0.45, k)),
		vec3(1.0, 0.88, 0.62), smoothstep(0.45, 0.9, k));
	return mix(kinetic, hot_fire, warm);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 dir = p / max(r, 0.0001);
	float s = v_seed;
	// Borde lobulado (ruido sobre la dirección: continuo alrededor), más marcado en la bola explosiva.
	float lobes = fbm(dir * 1.7 + vec2(s * 0.37, s * 0.73) + vec2(0.0, v_t * 1.3));
	float amp = mix(0.14, 0.34, v_warm);
	float edge = clamp(0.62 + (lobes - 0.5) * 2.0 * amp, 0.25, 0.98);
	// JUG-240: la bola explosiva tiene púas (las chispas y la metralla que salen dibujan rayos en el borde, como en el
	// video): ruido angular fino que estira el borde en puntas desparejas.
	float ang = atan(dir.y, dir.x);
	float spikes = pow(vnoise(vec2(ang * 7.0 + s * 3.1, s)), 3.0) * 0.55 + pow(vnoise(vec2(ang * 19.0 - s, s * 2.0)), 4.0) * 0.4;
	edge = min(edge + spikes * v_warm * (0.6 + 0.4 * v_t), 0.99);
	// Turbulencia adentro (se mueve un poco mientras vive).
	float tur = fbm(p * 3.2 + vec2(s, s * 1.7) + v_t * vec2(0.8, 1.6));
	// JUG-240: borde más nítido y cuerpo más lleno (era una mancha suave que de lejos se perdía).
	float body = smoothstep(edge, edge * mix(0.5, 0.72, v_warm), r);
	float density = body * (0.7 + 0.3 * tur);
	// Temperatura: alta en el centro y al principio; baja hacia el borde y con la edad.
	float k = clamp((1.0 - r / edge) * mix(1.35, 1.02, v_warm) * (1.0 - v_t * 0.8) + (tur - 0.5) * 0.45, 0.0, 1.0);
	// Pico del destello (primer cuadro) y cola.
	// JUG-240: el explosivo se mantiene lleno el primer tercio y después se apaga.
	float fade = pow(1.0 - v_t, mix(2.2, 1.2, v_warm));
	fade = mix(fade, 1.0 - smoothstep(0.3, 1.0, v_t), v_warm);
	// JUG-239: menos multiplicador en el núcleo (antes 1,2 + 3k²): con el glow el amarillo pasaba a blanco.
	vec3 color = ramp(k, v_warm) * (1.1 + 1.7 * k * k);
	ALBEDO = color * v_gain * max(night_gain, 1.0);
	ALPHA = clamp(density * fade * mix(1.0, 1.35, v_warm), 0.0, 1.0);
}

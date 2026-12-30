// JUG-276 (D538): hojas que arranca la onda (LeafFall). Todo el vuelo se calcula acá con los datos de cada hoja:
// base[0] = velocidad inicial; base[1] = (momento en que sale, segundos hasta el suelo, alto del suelo);
// base[2] = (tamaño, azar, clase: 0 hoja ancha, 1 hoja compuesta, 2 agujas). Origen: de dónde sale.
shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, diffuse_burley;

uniform float now = 0.0;
uniform float rest_seconds = 12.0;
uniform float fade_seconds = 4.0;
uniform float drag = 2.2;
uniform float sink = 1.3;

varying float v_kind;
varying float v_seed;

mat3 turn(vec3 a) {
	vec3 s = sin(a);
	vec3 c = cos(a);
	return mat3(vec3(c.y, 0.0, -s.y), vec3(0.0, 1.0, 0.0), vec3(s.y, 0.0, c.y))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c.x, s.x), vec3(0.0, -s.x, c.x))
		* mat3(vec3(c.z, s.z, 0.0), vec3(-s.z, c.z, 0.0), vec3(0.0, 0.0, 1.0));
}

void vertex() {
	vec3 speed = MODEL_MATRIX[0].xyz;
	vec3 times = MODEL_MATRIX[1].xyz;
	vec3 look = MODEL_MATRIX[2].xyz;
	float age = now - times.x;
	float t = clamp(age, 0.0, times.y);
	float left = clamp((times.y - t) * 1.5, 0.0, 1.0);
	float seed = look.y * 6.283;
	float glide = (1.0 - exp(-drag * t)) / drag;
	vec3 at = MODEL_MATRIX[3].xyz + speed * glide;
	// Cae planeando: baja despacio y va y viene.
	at.y -= sink * max(t - glide, 0.0);
	at.xz += vec2(sin(t * 2.7 + seed * 3.0), cos(t * 2.1 + seed * 5.0)) * 0.35 * min(t, 1.0) * left;
	at.y = max(at.y, times.z);
	if (t >= times.y) {
		at.y = times.z;
	}
	float fade = 1.0 - smoothstep(rest_seconds, rest_seconds + fade_seconds, age - times.y);
	vec3 spin = vec3(sin(t * 3.1 + seed) * 1.3 + t * 2.0 * fract(seed), seed + t * 1.4, cos(t * 2.3 + seed * 2.0) * 1.2) * left;
	spin.y = seed + t * 1.4;
	mat3 m = turn(spin + vec3(0.12 * sin(seed * 9.0), 0.0, 0.12 * cos(seed * 7.0)));
	float size = look.x * fade * step(0.0, age);
	VERTEX = (VIEW_MATRIX * vec4(at + m * (VERTEX * size), 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(m * NORMAL, 0.0)).xyz);
	v_kind = look.z;
	v_seed = look.y;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float inside;
	float vein = 0.0;
	if (v_kind < 0.5) {
		// Ovalada con punta.
		float wide = 0.62 * sqrt(max(1.0 - p.y * p.y, 0.0)) * (1.0 - 0.35 * p.y);
		inside = wide - abs(p.x);
		vein = smoothstep(0.06, 0.0, abs(p.x)) + 0.5 * smoothstep(0.12, 0.0, abs(fract(p.y * 3.0 + abs(p.x) * 1.5) - 0.5));
	} else if (v_kind < 1.5) {
		// Compuesta: hojitas a los dos lados del nervio.
		float row = fract(p.y * 5.0) - 0.5;
		float wide = 0.6 * sqrt(max(1.0 - p.y * p.y * 0.9, 0.0));
		inside = max(min(wide - abs(p.x), 0.36 - abs(row)), 0.05 - abs(p.x));
	} else {
		// Dos o tres agujas.
		inside = 0.05 - min(min(abs(p.x - p.y * 0.12), abs(p.x + p.y * 0.25 + 0.05)), abs(p.x - p.y * 0.4));
	}
	if (inside < 0.0) {
		discard;
	}
	vec3 color = COLOR.rgb * (0.8 + 0.4 * v_seed);
	ALBEDO = mix(color, color * 1.35, clamp(vein, 0.0, 1.0) * 0.5);
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
	BACKLIGHT = color * 0.5;
}

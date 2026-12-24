// WB-4 (JUG-098, D287): briznas de pasto de MapGrass. Color de vértice de la base a la punta,
// teñido por el color de cada mata; el alfa del color de vértice es la altura relativa y mueve
// la punta con un viento suave.
// JUG-267 (D527): pasto pisado.
// - Aplastado que queda: canal B de GroundMarks (orugas, explosiones), tumbado hacia el canal G (hacia adelante tras
//   la oruga, hacia afuera tras la explosión), más oscuro y pajizo.
// - Doblado que se recupera: `trail` (x, z, radio, fuerza) de los soldados y su estela (GrassTrample); se dobla hacia
//   afuera del punto y se levanta solo cuando la fuerza baja.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float wind_strength = 0.06;
uniform float wind_speed = 1.3;

uniform bool has_marks = false;
uniform sampler2DArray marks_tiles : filter_nearest, repeat_disable;
uniform sampler2D marks_index : filter_nearest, repeat_disable;
uniform vec4 marks_rect = vec4(0.0, 0.0, 32.0, 0.0);
const int MAX_TRAIL = 48;
uniform int trail_count = 0;
uniform vec4 trail[MAX_TRAIL];

varying float v_crush;

vec4 marks_at(vec2 p) {
	if (!has_marks) {
		return vec4(0.0);
	}
	vec2 local = (p - marks_rect.xy) / marks_rect.z;
	ivec2 tile = ivec2(floor(local));
	if (tile.x < 0 || tile.y < 0 || float(tile.x) >= marks_rect.w || float(tile.y) >= marks_rect.w) {
		return vec4(0.0);
	}
	float layer = texelFetch(marks_index, tile, 0).r;
	if (layer < 0.5) {
		return vec4(0.0);
	}
	ivec2 px = clamp(ivec2(fract(local) * 256.0), ivec2(0), ivec2(255));
	return texelFetch(marks_tiles, ivec3(px, int(layer - 1.0)), 0);
}

float clump_hash(vec2 p) {
	return fract(sin(dot(floor(p * 64.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * wind_speed + world.x * 0.35 + world.z * 0.22) * wind_strength * COLOR.a;
	world.x += sway;
	world.z += sway * 0.5;
	// Hacia dónde y cuánto se tumba la mata.
	vec2 lean = vec2(0.0);
	vec4 m = marks_at(base.xz);
	if (m.b > 0.01) {
		float angle = m.g * 2.0 * PI + (clump_hash(base.xz) - 0.5) * 0.9;
		lean += vec2(cos(angle), sin(angle)) * m.b;
	}
	for (int i = 0; i < trail_count; i++) {
		vec2 d = base.xz - trail[i].xy;
		float dist = length(d);
		if (dist < trail[i].z) {
			float k = (1.0 - dist / trail[i].z) * trail[i].w;
			lean += (dist > 0.001 ? d / dist : vec2(1.0, 0.0)) * min(k * 1.6, 1.0);
		}
	}
	float flat_amount = min(length(lean), 1.0);
	v_crush = m.b;
	// JUG-270: en un sendero (pasado muchas veces) el pasto queda gastado: más bajo.
	world.y = base.y + (world.y - base.y) * (1.0 - 0.55 * m.b * smoothstep(0.05, 0.2, m.r));
	if (flat_amount > 0.001) {
		vec2 dir = normalize(lean);
		float h = world.y - base.y;
		// Gira la brizna alrededor de su base: baja y se corre hacia `dir`.
		float tilt = flat_amount * 1.35;
		world.y = base.y + h * cos(tilt);
		world.xz += dir * h * sin(tilt);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	// COLOR llega multiplicado por el color de la instancia (use_colors).
	vec3 albedo = COLOR.rgb;
	// Aplastado: más oscuro y pajizo (las briznas dobladas y sucias de tierra).
	float lum = dot(albedo, vec3(0.3, 0.55, 0.15));
	albedo = mix(albedo, vec3(lum * 1.25, lum * 1.05, lum * 0.6) * 0.75, v_crush * 0.7);
	ALBEDO = albedo;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.15, 0.2, 0.05);
}

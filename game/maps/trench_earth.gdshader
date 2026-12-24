shader_type spatial;
render_mode cull_disabled;

// JUG-177 (D396): tierra de las trincheras. Paredes y parapeto con la tierra de la biblioteca (proyección en el
// mundo, sin UV); el fondo con el barro procedural del juego («Barro», proc_mud: sus manchas mojadas) y charcos
// de agua quieta. El alfa del color de cada vértice dice cuánta agua hay: 0 seco, ~0,6 barro mojado, 1 charco
// (TrenchShape._profile). El color del vértice tiñe como antes.

uniform bool has_earth = false;
uniform sampler2D earth_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_earth_rough = false;
uniform sampler2D earth_rough : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float earth_tile_m = 2.0;
uniform vec3 earth_color : source_color = vec3(0.42, 0.33, 0.24);

uniform bool has_mud = false;
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_mud_normal = false;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool has_mud_rough = false;
uniform float water_amount : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D mud_rough : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform float mud_tile_m = 3.0;

uniform vec3 water_tint : source_color = vec3(0.075, 0.06, 0.04);

// JUG-179 (D404): tierra removida de los cráteres (MapTerrain: la misma textura de barro de la biblioteca, a este
// tamaño, sin el tinte del vértice).
uniform float soil_tile_m = 6.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying float soil;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// UV.x: cuánto de tierra removida (lo que levantó una explosión; TrenchShape).
	soil = UV.x;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 triplanar(sampler2D tex, vec3 p, vec3 w, float tile) {
	return texture(tex, p.zy / tile).rgb * w.x + texture(tex, p.xz / tile).rgb * w.y + texture(tex, p.xy / tile).rgb * w.z;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	float flat_ground = smoothstep(0.55, 0.9, abs(n.y));

	vec3 earth = has_earth ? triplanar(earth_albedo, world_pos, w, earth_tile_m) : earth_color;
	float earth_r = has_earth_rough ? triplanar(earth_rough, world_pos, w, earth_tile_m).r : 0.95;

	float wet = COLOR.a;
	// Borde del barro y de los charcos con ruido (sin la forma de los triángulos).
	float jitter = value_noise(world_pos.xz * 3.1) - 0.5;
	// JUG-179: el barro oscuro, solo en el fondo (lo plano), no en las paredes.
	float mud_amount = smoothstep(0.08, 0.55, wet + jitter * 0.12) * smoothstep(0.7, 0.9, n.y);
	vec3 mud = has_mud ? triplanar(mud_albedo, world_pos, w, mud_tile_m) : earth * 0.7;
	// Las manchas mojadas del barro brillan algo, sin espejar el cielo (eso es de los charcos).
	// JUG-178: más mate (en la sombra, las manchas brillaban como agua).
	float mud_r = max(has_mud_rough ? triplanar(mud_rough, world_pos, w, mud_tile_m).r : 0.6, 0.58);

	vec3 base = mix(earth, mud, mud_amount) * COLOR.rgb;
	float rough = mix(earth_r, mud_r, mud_amount);
	// JUG-179 (D404): tierra removida como la de los cráteres (dos lecturas mezcladas por manchas y grano oscuro),
	// para que lo que levantó la explosión se funda con su cráter.
	float removed = clamp(soil + (jitter * 0.25) * step(0.02, soil), 0.0, 1.0);
	if (removed > 0.001) {
		vec3 soil_color = earth * 0.8;
		float soil_r = earth_r;
		if (has_earth) {
			vec2 suv = world_pos.xz / soil_tile_m;
			vec2 suv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_pos.xz / (soil_tile_m * 2.3) + 0.37;
			float mix_spots = smoothstep(0.35, 0.65, value_noise(world_pos.xz * 0.15 + 3.0));
			float grain = value_noise(world_pos.xz * 7.0) * 0.45 + value_noise(world_pos.xz * 2.2 + 17.0) * 0.35
				+ value_noise(world_pos.xz * 0.7 + 41.0) * 0.2;
			soil_color = mix(texture(earth_albedo, suv).rgb, texture(earth_albedo, suv2).rgb, mix_spots) * mix(0.95, 0.65, grain);
			soil_r = has_earth_rough ? texture(earth_rough, suv).r : 1.0;
		}
		base = mix(base, soil_color, removed);
		rough = mix(rough, soil_r, removed);
		mud_amount *= 1.0 - removed;
	}

	// JUG-178: el agua del vértice dice dónde puede haber charco (0,6 barro, 1 charco); la forma del borde la da
	// ruido por píxel en dos escalas, así no sigue los triángulos (antes se veían sus facetas desde arriba).
	float floor_gate = smoothstep(0.5, 0.6, wet);
	float region = clamp((wet - 0.6) / 0.4, 0.0, 1.0);
	float edge_noise = value_noise(world_pos.xz * 0.7) * 0.65 + value_noise(world_pos.xz * 2.3) * 0.25 + value_noise(world_pos.xz * 6.1) * 0.1;
	// water_amount (JUG-178, D402): 0 seco, 0,5 lo de siempre, 1 inundado (para la lluvia, cuando la haya).
	float field = (edge_noise + region * 0.22 - 0.17 + (water_amount - 0.5) * 0.6) * floor_gate * (1.0 - removed);
	float puddle = smoothstep(0.5, 0.55, field) * flat_ground;
	// Orilla oscura y mojada alrededor del charco.
	float shore = smoothstep(0.36, 0.5, field) * flat_ground * (1.0 - puddle);

	// Agua turbia de barro: oscura, marrón, refleja el cielo de costado (no un espejo azul).
	ALBEDO = mix(base * mix(1.0, 0.65, shore), base * 0.3 + water_tint, puddle);
	ROUGHNESS = mix(mix(rough, 0.42, shore), 0.2, puddle);
	SPECULAR = mix(mix(0.5, 0.35, mud_amount), 0.5, puddle);
	if (has_mud_normal) {
		vec3 mud_n = texture(mud_normal, world_pos.xz / mud_tile_m).rgb;
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), mud_n, mud_amount * flat_ground * (1.0 - puddle));
	}
	// El agua queda plana aunque el barro de abajo tenga terrones: sin facetas en el reflejo.
	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up_view, puddle));
}

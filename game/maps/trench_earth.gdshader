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

// JUG-319 (D633): trincheras del campo (TrenchService.trench_material). Capas de tierra según la hondura bajo el suelo de antes
// (UV.y, m; negativa: tierra amontonada): arriba la oscura con raíces, abajo la arcilla (JUG-321: la misma en los dos tipos); a pala, cortes de pala; con excavadora,
// paredes alisadas por la cuchara. UV2: orilla del montón que se deshace en terrones (0 firme) y distancia a lo largo (m).
uniform bool layered = false;
uniform bool machine = false;
uniform float topsoil_m = 0.34;
uniform vec3 topsoil : source_color = vec3(0.265, 0.205, 0.158);
uniform vec3 clay_color : source_color = vec3(0.47, 0.335, 0.25);
// JUG-321 (D635): la de los montones: oscura, mezclada y todavía húmeda.
uniform vec3 heap_soil : source_color = vec3(0.31, 0.232, 0.168);

uniform vec3 water_tint : source_color = vec3(0.075, 0.06, 0.04);

// JUG-179 (D404): tierra removida de los cráteres (MapTerrain: la misma textura de barro de la biblioteca, a este
// tamaño, sin el tinte del vértice).
uniform float soil_tile_m = 6.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying float soil;
varying float under;
varying vec2 edge_along;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// UV.x: cuánto de tierra removida (lo que levantó una explosión; TrenchShape).
	soil = UV.x;
	under = UV.y;
	edge_along = UV2;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Terrones: distancia al borde entre celdas (0 en la grieta) y número de la celda.
vec2 clods(vec2 p) {
	vec2 cell = floor(p);
	float best = 8.0;
	float second = 8.0;
	float id = 0.0;
	for (int z = -1; z <= 1; z++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = cell + vec2(float(x), float(z));
			vec2 d = at + vec2(fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453), fract(sin(dot(at, vec2(269.5, 183.3))) * 43758.5453)) - p;
			float far = dot(d, d);
			if (far < best) {
				second = best;
				best = far;
				id = fract(sin(dot(at, vec2(419.2, 371.9))) * 43758.5453);
			} else if (far < second) {
				second = far;
			}
		}
	}
	return vec2(sqrt(second) - sqrt(best), id);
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

// Relieve por altura `h` (m) sin tangentes: con las derivadas en pantalla.
vec3 bumped(vec3 normal, vec3 position, float h) {
	vec3 px = dFdx(position);
	vec3 py = dFdy(position);
	vec3 r1 = cross(py, normal);
	vec3 r2 = cross(normal, px);
	float det = dot(px, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * normal - grad);
}

void fragment() {
	if (layered && edge_along.x > 0.001) {
		float crumbs = value_noise(world_pos.xz * 7.0) * 0.6 + value_noise(world_pos.xz * 19.0) * 0.4;
		if (crumbs < edge_along.x * 1.05 - 0.05) {
			discard;
		}
	}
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
	float relief = 0.0;
	if (layered) {
		float wall = 1.0 - smoothstep(0.55, 0.85, n.y);
		float s = edge_along.y;
		vec3 mean = has_earth ? textureLod(earth_albedo, vec2(0.5), 10.0).rgb : vec3(0.3);
		float grain = has_earth ? dot(earth, vec3(0.333)) / max(dot(mean, vec3(0.333)), 0.02) : 1.0;
		float patches = value_noise(world_pos.xz * 1.7 + world_pos.y * 2.3);
		float fine = value_noise(vec2(s * 9.0, under * 11.0 + world_pos.x * 3.0));
		vec3 clay = clay_color * mix(0.86, 1.12, patches);
		// JUG-321 (D635): el paso de una tierra a la otra no es una raya: su hondura cambia de tramo en tramo (en partes casi no
		// hay tierra oscura, en otras baja medio metro), se funde más o menos según el lugar, y manchas sueltas de cada una entran en
		// la otra. Todo con ruido del mundo a escalas que no son múltiplos: no se repite.
		vec2 across = vec2(world_pos.x * 0.83 + world_pos.z * 0.56, world_pos.z * 0.83 - world_pos.x * 0.56);
		float slow = value_noise(across * 0.31 + 21.0);
		float middle = value_noise(across * 0.97 + 5.0);
		float quick = value_noise(across * 3.7 + vec2(under * 1.9, 0.0));
		float limit = topsoil_m * (0.12 + 1.15 * slow + 0.75 * middle) + (quick - 0.5) * 0.2 + (fine - 0.5) * 0.1;
		float fade = mix(0.1, 0.46, value_noise(across * 0.53 + 63.0));
		float blot = value_noise(vec2(across.x * 2.3 + 9.0, across.y * 2.3 + under * 3.1)) * 0.65 + value_noise(vec2(across.x * 6.1, across.y * 6.1 + under * 7.3)) * 0.35;
		float dark = 1.0 - smoothstep(limit - fade, limit + fade, under + (blot - 0.5) * (0.22 + fade * 0.9));
		dark *= mix(0.72, 1.0, blot);
		// Amontonada: revuelta y oscura, con vetas de arcilla.
		float heap = smoothstep(0.0, 0.05, -under);
		float veins = value_noise(world_pos.xz * 0.83 + 9.0) * 0.5 + value_noise(world_pos.xz * 2.9 + 31.0) * 0.32 + value_noise(world_pos.xz * 8.3) * 0.18;
		// El hombro que pisan, más claro y parejo.
		float trodden = machine ? (1.0 - wall) * (1.0 - smoothstep(0.03, 0.08, abs(under))) : 0.0;
		dark *= 1.0 - 0.3 * trodden;
		vec3 ground = mix(clay, topsoil, dark);
		vec3 piled = mix(mix(topsoil, heap_soil, smoothstep(0.25, 0.6, veins)), clay * 0.8, 0.5 * smoothstep(0.6, 0.8, veins));
		ground = mix(ground, piled, max(heap, trodden * 0.6));
		ground *= mix(0.55, 1.4, clamp(grain * 0.5, 0.0, 1.0)) * mix(vec3(1.0), COLOR.rgb / 0.75, 0.35);
		// Humedad: más oscura hacia abajo.
		float damp = clamp(under / 1.2, 0.0, 1.0);
		ground *= mix(1.0, 0.72, clamp(damp + (slow - 0.5) * 0.5 + (blot - 0.5) * 0.45, 0.0, 1.0) * smoothstep(0.0, 0.25, damp));
		relief = (grain - 1.0) * 0.006 + (fine - 0.5) * 0.012 * wall;
		// El montón es tierra partida en terrones de dos tamaños.
		float broken = heap * (1.0 - 0.75 * trodden);
		if (broken > 0.01) {
			vec2 warp = world_pos.xz + 0.05 * vec2(value_noise(world_pos.xz * 9.0), value_noise(world_pos.zx * 9.0));
			vec2 big = clods(warp * 5.5);
			vec2 small = clods(warp * 15.0 + 7.0);
			float lump = smoothstep(0.0, 0.35, big.x) * (0.3 + 0.7 * big.y);
			float crumb = smoothstep(0.0, 0.4, small.x) * (0.3 + 0.7 * small.y);
			relief += (lump * 0.045 + crumb * 0.016) * broken;
			ground *= mix(1.0, (0.62 + 0.4 * smoothstep(0.0, 0.25, big.x)) * (0.75 + 0.28 * smoothstep(0.0, 0.3, small.x)) * mix(0.85, 1.15, big.y), broken);
		}
		if (wall > 0.01) {
			if (machine) {
				// Marcas de los dientes de la cuchara: estrías a lo alto, a manchones, y arrastre liso.
				float teeth = abs(fract(s * 7.5 + 0.12 * value_noise(vec2(s * 3.0, under * 2.0))) - 0.5) * 2.0;
				float scraped = smoothstep(0.35, 0.7, value_noise(vec2(s * 0.9 + 11.0, under * 1.4)));
				relief -= (1.0 - smoothstep(0.0, 0.35, teeth)) * 0.014 * scraped * wall;
				ground *= 1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.3, teeth)) * scraped * wall;
				rough = mix(rough, 0.78, scraped * wall * 0.7);
			} else {
				// Cortes de pala: tajos de un palmo, cada uno con su inclinación.
				vec2 cell = vec2((s + 0.07 * value_noise(vec2(s * 5.0, under * 4.0))) / 0.23, (under + 0.05 * value_noise(vec2(s * 7.0, 2.0))) / 0.36);
				cell.x += 0.5 * floor(cell.y + 0.3 * hash(vec2(floor(cell.x), 5.0)));
				vec2 id = floor(cell);
				vec2 f = fract(cell);
				float tilt = hash(id) - 0.5;
				float cut_edge = 1.0 - smoothstep(0.0, 0.09, min(f.x, 1.0 - f.x));
				float hard = smoothstep(0.45, 0.85, hash(id + 7.0));
				relief += (tilt * f.x * 0.055 + hash(id + 3.0) * 0.02 - cut_edge * 0.012) * wall * hard;
				ground *= 1.0 - 0.22 * cut_edge * wall * hard;
				ground *= mix(1.0, 0.88 + 0.24 * hash(id + 1.0), wall * 0.8);
			}
			// Raicillas en la tierra de arriba.
			float roots = smoothstep(0.93, 0.98, value_noise(vec2(s * 34.0 + 4.0 * fine, under * 7.0)));
			ground = mix(ground, vec3(0.2, 0.14, 0.09), roots * dark * wall * 0.7);
		}
		float mud_here = mud_amount * smoothstep(0.3, 0.7, damp);
		vec3 floor_mud = has_mud ? mix(mud * 0.8, mud * clay * 2.6, 0.55) : ground * 0.6;
		base = mix(ground, floor_mud, mud_here * 0.75);
		rough = mix(max(rough, 0.86), max(mud_r, 0.78), mud_here);
		relief *= 1.0 - mud_here * 0.6;
		// El fondo recibe menos cielo.
		AO = mix(1.0, 0.45, damp * (0.6 + 0.4 * wall));
		AO_LIGHT_AFFECT = 0.25;
	}
	// JUG-179 (D404): tierra removida como la de los cráteres (dos lecturas mezcladas por manchas y grano oscuro),
	// para que lo que levantó la explosión se funda con su cráter.
	float removed = clamp(soil + (jitter * 0.25) * step(0.02, soil), 0.0, 1.0);
	if (removed > 0.001) {
		vec3 soil_color = earth * 0.8;
		if (layered) {
			// La misma tierra que se ve en la pared, revuelta.
			removed *= 0.8;
		}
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
		if (layered) {
			// JUG-321: la que cayó al fondo es la de los montones, con algo de arcilla (la del cráter la dejaba gris y clara).
			float lumps = value_noise(world_pos.xz * 7.0) * 0.5 + value_noise(world_pos.xz * 2.2 + 17.0) * 0.3 + value_noise(world_pos.xz * 0.7 + 41.0) * 0.2;
			soil_color = mix(heap_soil, clay_color * 0.8, smoothstep(0.35, 0.8, lumps)) * mix(0.7, 1.15, value_noise(world_pos.xz * 23.0));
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
	if (layered) {
		edge_noise = 0.42 + 0.36 * (edge_noise - 0.5) + region * 0.35;
	}
	float field = (edge_noise + region * 0.22 - 0.17 + (water_amount - 0.5) * 0.6) * floor_gate * (1.0 - removed);
	float puddle = smoothstep(0.5, 0.55, field) * flat_ground;
	// Orilla oscura y mojada alrededor del charco.
	float shore = smoothstep(0.36, 0.5, field) * flat_ground * (1.0 - puddle);

	// Agua turbia de barro: oscura, marrón, refleja el cielo de costado (no un espejo azul).
	ALBEDO = mix(base * mix(1.0, 0.65, shore), base * 0.3 + water_tint, puddle);
	ROUGHNESS = mix(mix(rough, layered ? 0.68 : 0.42, shore), 0.2, puddle);
	SPECULAR = mix(mix(0.5, 0.35, mud_amount), 0.5, puddle);
	if (layered) {
		// Agua de barro, opaca: refleja el cielo pero se ve la tierra que lleva.
		ALBEDO = mix(ALBEDO, clay_color * 0.55, puddle * 0.8);
		ROUGHNESS = mix(ROUGHNESS, 0.12, puddle);
	}
	if (has_mud_normal && !layered) {
		vec3 mud_n = texture(mud_normal, world_pos.xz / mud_tile_m).rgb;
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), mud_n, mud_amount * flat_ground * (1.0 - puddle));
	}
	// El agua queda plana aunque el barro de abajo tenga terrones: sin facetas en el reflejo.
	vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up_view, puddle));
	if (layered) {
		float close = 1.0 - smoothstep(14.0, 40.0, length(VERTEX));
		if (close > 0.0) {
			NORMAL = bumped(NORMAL, VERTEX, relief * close * (1.0 - puddle));
		}
	}
}

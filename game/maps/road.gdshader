// JUG-145/146 (WB-6, D339/D340): dibujo de un camino (RoadBuilder). UV en metros: x a lo ancho,
// y a lo largo. COLOR: r = 1 arriba / 0 pared o bisel; g = altura en la pared (0 arriba, 1 abajo);
// b = posición a lo ancho (0 a 1).
// - Asfalto: textura procedural del asfalto gastado (dos lecturas mezcladas por manchas, sin patrón),
//   bordes más gastados y línea central discontinua desteñida (si el camino es ancho). Paredes: la
//   carpeta negra arriba y la base de ripio abajo.
// - Tierra: textura del camino de tierra, dos huellas de rueda más oscuras y lisas, pasto en el medio,
//   y el borde deshilachado (alpha scissor) para que se funda con el suelo.
// - Daños (`damage`: x, z, radio, semilla; semilla + 100 = marca sin hueco): grietas en placas y radiales
//   alrededor del hueco; las marcas (granadas) tienen grietas más cortas y su propio hollín.
// - Cruces (`junctions`: x, z, radio): la línea central se corta cerca.
// - JUG-148: banquina (`is_shoulder`): la textura elegida (ripio por defecto) que se mezcla con el pasto
//   hacia afuera (COLOR.b: 0 en el borde del asfalto, 1 afuera) y se deshilacha (alpha scissor). El
//   borde del asfalto se ve gastado y oscuro. `regular`: adoquines y losas sin la lectura girada.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

const int MAX_DAMAGE = 32;
const int MAX_JUNCTIONS = 8;

uniform bool is_dirt = false;
uniform bool is_shoulder = false;
uniform bool regular = false;
// JUG-162: parche de una unión (RoadJoins): UV en metros del mundo, sin huellas ni línea central.
uniform bool apron = false;
uniform sampler2D grass_albedo : source_color, filter_nearest_mipmap, repeat_enable;
uniform float grass_tile_m = 4.0;
uniform float width_m = 6.0;
uniform float tile_m = 4.0;
uniform sampler2D surface_albedo : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D surface_rough : hint_roughness_r, filter_nearest_mipmap, repeat_enable;
uniform int damage_count = 0;
uniform vec4 damage[MAX_DAMAGE];
uniform int junction_count = 0;
uniform vec4 junctions[MAX_JUNCTIONS];
// Máscara de cráteres del terreno (R = quemado, G = tierra removida): hollín y tierra sobre el camino.
uniform bool has_scorch = false;
uniform sampler2D scorch_map : filter_linear, repeat_disable;
uniform vec4 scorch_rect = vec4(0.0, 0.0, 1.0, 1.0);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
	return vec2(hash(p), hash(p + vec2(37.1, 17.3)));
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Distancia al borde de la celda de Voronoi más cercana (grietas entre placas).
float voronoi_edge(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash2(i + g) * 0.85 + 0.075;
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}

void fragment() {
	vec2 uv = UV;
	vec2 p = world_position.xz;
	vec2 dx = dFdx(uv) / tile_m;
	vec2 dy = dFdy(uv) / tile_m;
	// Dos lecturas (la segunda girada y más grande) mezcladas por manchas.
	float m = regular ? 0.0 : smoothstep(0.42, 0.58, noise(p * 0.22 + 3.1));
	mat2 r2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 uv1 = uv / tile_m;
	vec2 uv2 = r2 * uv / (tile_m * 1.93) + 0.37;
	vec3 albedo = mix(textureGrad(surface_albedo, uv1, dx, dy).rgb, textureGrad(surface_albedo, uv2, r2 * dx / 1.93, r2 * dy / 1.93).rgb, m);
	vec3 normal = mix(textureGrad(surface_normal, uv1, dx, dy).rgb, textureGrad(surface_normal, uv2, r2 * dx / 1.93, r2 * dy / 1.93).rgb, m);
	float rough = mix(textureGrad(surface_rough, uv1, dx, dy).r, textureGrad(surface_rough, uv2, r2 * dx / 1.93, r2 * dy / 1.93).r, m);
	float across = COLOR.b;
	float from_edge = min(across, 1.0 - across) * width_m;
	float big = noise(p * 0.03) * 0.6 + noise(p * 0.11 + 9.0) * 0.4;
	vec2 gdx = dFdx(p) / grass_tile_m;
	vec2 gdy = dFdy(p) / grass_tile_m;
	vec3 grass = textureGrad(grass_albedo, p / grass_tile_m, gdx, gdy).rgb;
	if (is_shoulder) {
		// Ripio junto al asfalto; hacia afuera, pasto en manchas; el borde de afuera, deshilachado.
		float t = COLOR.b;
		float g = smoothstep(0.45, 0.95, t + (noise(p * 1.1) - 0.5) * 0.6 + (noise(p * 4.3) - 0.5) * 0.3);
		albedo = mix(albedo * 0.92, grass, g);
		rough = mix(rough, 0.9, g);
		normal = mix(normal, vec3(0.5, 0.5, 1.0), g);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		float fray = (1.0 - t) * 2.2 + (noise(p * 2.0) - 0.5) * 0.9 + (noise(p * 7.0) - 0.5) * 0.4;
		ALPHA = fray > 0.3 ? 1.0 : 0.0;
	} else if (is_dirt) {
		// Huellas de rueda: dos franjas a 0,8 m del centro, más oscuras y lisas, que ondulan un poco.
		float wander = (noise(vec2(uv.y * 0.08, 1.7)) - 0.5) * 0.5;
		float off = abs(uv.x - width_m * 0.5 + wander);
		float track = apron ? 0.0 : 1.0 - smoothstep(0.15, 0.38, abs(off - 0.8));
		track *= 0.65 + 0.35 * noise(vec2(uv.x * 3.0, uv.y * 0.9));
		albedo = mix(albedo, albedo * vec3(0.66, 0.65, 0.64), track * 0.75);
		rough = mix(rough, 0.75, track);
		// Pasto ralo en el medio y en los bordes (manchas finas, no manchones).
		float middle = apron ? 0.0 : 1.0 - smoothstep(0.15, 0.4, off);
		float tufts = smoothstep(0.55, 0.8, noise(p * 3.1 + 5.0) * 0.6 + noise(p * 9.0) * 0.4);
		float grassy = max(middle, 1.0 - smoothstep(0.15, 0.7, from_edge)) * tufts;
		albedo = mix(albedo, vec3(0.24, 0.30, 0.13), grassy * 0.6);
		// Borde deshilachado.
		ALPHA = 1.0;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		float fray = from_edge / max(width_m * 0.18, 0.4) + (noise(p * 2.3) - 0.5) * 0.9 + (noise(p * 7.0) - 0.5) * 0.35;
		ALPHA = smoothstep(0.15, 0.4, fray) > 0.5 ? 1.0 : 0.0;
	} else {
		// Bordes más gastados y claros; línea central discontinua desteñida en caminos anchos.
		float worn = 1.0 - smoothstep(0.0, 0.7, from_edge);
		albedo = mix(albedo, albedo * vec3(1.25, 1.22, 1.15), worn * 0.5 * noise(p * 1.3));
		// El borde mismo, desgranado: más oscuro y áspero en una franja que cambia de ancho.
		float crumble = 1.0 - smoothstep(0.0, 0.22, from_edge + (noise(p * 5.0) - 0.5) * 0.18 + (noise(p * 17.0) - 0.5) * 0.08);
		albedo *= 1.0 - crumble * 0.3;
		rough = mix(rough, 1.0, crumble);
		if (width_m >= 5.0 && !regular && !apron) {
			float line = 1.0 - smoothstep(0.05, 0.08, abs(uv.x - width_m * 0.5));
			float dash = step(fract(uv.y / 12.0), 0.3);
			float fade = smoothstep(0.35, 0.75, noise(p * 0.9 + 21.0)) * smoothstep(0.3, 0.6, noise(p * 6.0));
			for (int k = 0; k < junction_count; k++) {
				fade *= smoothstep(junctions[k].z, junctions[k].z + 0.6, distance(p, junctions[k].xy));
			}
			albedo = mix(albedo, vec3(0.62, 0.61, 0.56), line * dash * fade * 0.7);
		}
	}
	albedo *= mix(0.85, 1.1, big);
	// Grietas alrededor de los impactos: placas (Voronoi) y radiales.
	float crack = 0.0;
	float soot = 0.0;
	for (int k = 0; k < damage_count; k++) {
		vec2 c = damage[k].xy;
		float r = damage[k].z;
		bool scar = damage[k].w >= 100.0;
		float seed = mod(damage[k].w, 100.0);
		vec2 off = p - c;
		float d = length(off);
		float reach = r * (scar ? 1.7 : 2.1);
		if (d > reach) {
			continue;
		}
		float angle = atan(off.y, off.x);
		if (scar) {
			// Marca de granada: mancha de hollín en estrella, astillado fino y grietas radiales cortas.
			float star = 0.7 + 0.6 * noise(vec2(angle * 2.5 + seed, seed));
			soot = max(soot, (1.0 - smoothstep(r * 0.3 * star, r * 1.4 * star, d)) * (0.8 + 0.2 * noise(p * 14.0)));
			float rays = 1.0 - smoothstep(0.0, 0.035, abs(fract(angle * 3.0 + noise(vec2(d * 2.0, seed)) * 0.5 + seed) - 0.5) * d * 1.6);
			float pits = smoothstep(0.66, 0.74, noise(p * 22.0 + seed)) * (1.0 - smoothstep(r * 0.5, r * 1.6, d));
			crack = max(crack, max(rays * (1.0 - smoothstep(r * 0.5, reach, d)), pits));
			continue;
		}
		float fade = 1.0 - smoothstep(r * 0.9, reach, d);
		float plates = 1.0 - smoothstep(0.0, 0.045, voronoi_edge(p * 0.9 + seed));
		float rays = 1.0 - smoothstep(0.0, 0.05, abs(fract(angle * 2.0 + noise(vec2(d * 0.8, seed)) * 0.6 + seed) - 0.5) * d * 1.4);
		crack = max(crack, max(plates * fade, rays * fade * (1.0 - smoothstep(r, reach, d))));
	}
	if (COLOR.r < 0.5) {
		// Pared del corte o bisel: carpeta negra arriba, base de ripio abajo.
		float h = COLOR.g;
		vec3 base = mix(vec3(0.33, 0.31, 0.28), vec3(0.24, 0.21, 0.17), noise(p * 9.0 + h * 5.0));
		albedo = is_dirt ? albedo * 0.7 : mix(albedo * 0.55, base, smoothstep(0.35, 0.55, h + (noise(p * 6.0) - 0.5) * 0.2));
		rough = 0.95;
	}
	albedo = mix(albedo, vec3(0.03, 0.03, 0.03), crack * (is_shoulder ? 0.25 : (is_dirt ? 0.4 : 0.9)));
	albedo = mix(albedo, vec3(0.01, 0.009, 0.008), soot * 0.95);
	rough = mix(rough, 1.0, soot);
	if (has_scorch) {
		vec2 mask = texture(scorch_map, (p - scorch_rect.xy) / scorch_rect.zw).rg;
		// Tierra lanzada en manchas encima y hollín.
		float soil = mask.g * smoothstep(0.55, 0.8, noise(p * 2.7 + 11.0) * 0.6 + noise(p * 8.0) * 0.25 + mask.g * 0.3);
		albedo = mix(albedo, vec3(0.16, 0.12, 0.08), soil * 0.75);
		albedo = mix(albedo, vec3(0.015, 0.013, 0.012), mask.r * 0.85);
		rough = mix(rough, 1.0, max(soil, mask.r));
	}
	ALBEDO = albedo;
	NORMAL_MAP = normal;
	ROUGHNESS = mix(rough, 1.0, crack);
}

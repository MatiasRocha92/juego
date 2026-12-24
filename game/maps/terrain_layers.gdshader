// WB-4 (JUG-097, D286): suelo del terreno con hasta cuatro texturas (MapTerrain). El peso de cada
// una en cada vértice viene en COLOR (r, g, b, a = capas 0..3; suman 1). Proyección desde arriba
// en el espacio del mundo (x, z), con una repetición cada tile_m metros.
// Sin capas (`layered` falso), el color de vértice es el color del suelo (en sRGB).
// JUG-102 (D291): no se dibuja dentro de las plantas de los edificios (`cut_rect`: centro x, z y
// medio tamaño; `cut_dir`: coseno y seno del giro), para que el terreno no asome dentro de la casa
// aunque se haya subido contra sus paredes. Cada trozo lleva solo los recortes que le tocan.
// JUG-105 (D295): máscara de cráteres de todo el mapa (`scorch_map`, R = quemado, G = tierra
// removida; `scorch_rect` = esquina x, z y tamaño en metros). Las manchas se suman en la máscara
// (máximo por píxel), así que las vecinas se funden en una sola zona sin encimarse.
// JUG-144 (D338): más barato y sin patrón a la vista.
// - Solo se leen los dos suelos con más peso en cada punto; al peso de cada uno se le resta el del
//   tercero, así el cambio de pareja no deja corte.
// - Las lecturas van con textureGrad (derivadas calculadas antes de las ramas) y filtro al píxel más
//   cercano con mipmaps: de cerca se ve apenas pixelado, de lejos no parpadea.
// - Cada suelo tiene su tamaño (`layer_tile`) y su giro (`layer_angle`). Por manchas se mezcla una
//   segunda lectura girada y 1,93 veces más grande (solo donde la mancha lo pide).
// - Variación grande (decenas de metros) de brillo y de tono seco/húmedo.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// JUG-178 (D399): 64 (con 16, los cruces de trincheras y sus tiras pasaban de largo: el terreno se veía encima).
const int MAX_CUTS = 64;

uniform bool layered = true;
uniform sampler2D albedo0 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D albedo1 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D albedo2 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D albedo3 : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal0 : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal1 : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal2 : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D normal3 : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D rough0 : hint_roughness_r, filter_nearest_mipmap, repeat_enable;
uniform sampler2D rough1 : hint_roughness_r, filter_nearest_mipmap, repeat_enable;
uniform sampler2D rough2 : hint_roughness_r, filter_nearest_mipmap, repeat_enable;
uniform sampler2D rough3 : hint_roughness_r, filter_nearest_mipmap, repeat_enable;
uniform float tile_m = 3.0;
uniform vec4 layer_tile = vec4(3.0);
uniform vec4 layer_angle = vec4(0.0);
// 1: mezcla la lectura girada por manchas; 0: dibujo regular (juntas, surcos), una sola lectura.
uniform vec4 layer_breakup = vec4(1.0);
// JUG-265 (el usuario: «el terreno se ve liso, plano, sin textura: no parece tierra»): microrrelieve dibujado en los
// suelos blandos. Un relieve de alturas (ondulación de ~1,6 m, grumos y terrones de ~0,45 m, grano de ~0,1 m) que solo
// cambia la luz (normal) y oscurece los huecos; la colisión no cambia. `layer_relief`: cuánto en cada suelo (0 en el
// asfalto, el hormigón y las paredes). `relief_scale` lo escala todo (0 lo apaga, para comparar).
uniform vec4 layer_relief = vec4(1.0);
uniform float plain_relief = 0.8;
uniform float relief_scale = 1.0;
uniform float relief_undulation_m = 0.08;
// Alto de los terrones (0,05 m: tal cual la textura).
uniform float relief_clod_m = 0.05;
uniform sampler2D relief_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// Como tools/generate_relief.gd.
const float RELIEF_TILE_M = 4.0;
const float RELIEF_HEIGHT_MIN = -0.03;
const float RELIEF_HEIGHT_MAX = 0.07;
const float RELIEF_SLOPE_MAX = 1.0;
uniform float relief_cavity = 0.45;
// JUG-266 (D526): huellas (GroundMarks): una capa por cuadro de marks_rect.z metros; marks_index dice la capa de cada
// cuadro (0: ninguna). R huella apisonada, G dirección (0–1 = 0–360°), B pasto aplastado, A tierra removida.
uniform bool has_marks = false;
uniform sampler2DArray marks_tiles : filter_linear, repeat_disable;
uniform sampler2D marks_index : filter_nearest, repeat_disable;
uniform vec4 marks_rect = vec4(0.0, 0.0, 32.0, 0.0);
// Paso de los tacos de la oruga (m).
uniform float track_pitch_m = 0.152;
// JUG-268: hondo aparente de la pared del surco (m por unidad de huella): inclina la normal en el borde.
uniform float rut_wall_m = 0.1;
uniform int cut_count = 0;
uniform vec4 cut_rect[MAX_CUTS];
uniform vec2 cut_dir[MAX_CUTS];
uniform bool has_scorch = false;
uniform sampler2D scorch_map : filter_linear, repeat_disable;
uniform vec4 scorch_rect = vec4(0.0, 0.0, 1.0, 1.0);
// JUG-118: textura de barro para la tierra removida de los cráteres (MapTerrain._apply_soil).
uniform bool has_mud = false;
uniform bool has_mud_normal = false;
uniform sampler2D mud_albedo : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D mud_rough : hint_roughness_r, filter_nearest_mipmap, repeat_enable;
uniform float mud_tile_m = 6.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float scorch_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Ruido de valor suave (interpolado), para que la tierra no se vea en cuadros.
float scorch_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(scorch_hash(i), scorch_hash(i + vec2(1.0, 0.0)), u.x),
		mix(scorch_hash(i + vec2(0.0, 1.0)), scorch_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// JUG-144: una lectura del suelo `k` (color, normal, rugosidad) con derivadas dadas.
void read_layer(int k, vec2 uv, vec2 dx, vec2 dy, out vec3 albedo, out vec3 normal, out float rough) {
	if (k == 0) {
		albedo = textureGrad(albedo0, uv, dx, dy).rgb; normal = textureGrad(normal0, uv, dx, dy).rgb; rough = textureGrad(rough0, uv, dx, dy).r;
	} else if (k == 1) {
		albedo = textureGrad(albedo1, uv, dx, dy).rgb; normal = textureGrad(normal1, uv, dx, dy).rgb; rough = textureGrad(rough1, uv, dx, dy).r;
	} else if (k == 2) {
		albedo = textureGrad(albedo2, uv, dx, dy).rgb; normal = textureGrad(normal2, uv, dx, dy).rgb; rough = textureGrad(rough2, uv, dx, dy).r;
	} else {
		albedo = textureGrad(albedo3, uv, dx, dy).rgb; normal = textureGrad(normal3, uv, dx, dy).rgb; rough = textureGrad(rough3, uv, dx, dy).r;
	}
}

// JUG-144: el suelo `k` en `p` (x, z del mundo), sin patrón: lectura normal y otra girada y más grande,
// mezcladas por manchas propias de cada suelo.
void ground_layer(int k, vec2 p, vec2 dpx, vec2 dpy, out vec3 albedo, out vec3 normal, out float rough) {
	float a = layer_angle[k];
	mat2 r1 = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	mat2 r2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * r1;
	float t1 = 1.0 / layer_tile[k];
	float t2 = t1 / 1.93;
	float m = smoothstep(0.42, 0.58, scorch_noise(p * (0.9 * t1) + float(k) * 7.3)) * layer_breakup[k];
	albedo = vec3(0.0);
	normal = vec3(0.0);
	rough = 0.0;
	if (m < 0.999) {
		vec3 c; vec3 n; float r;
		read_layer(k, r1 * p * t1, r1 * dpx * t1, r1 * dpy * t1, c, n, r);
		albedo += c * (1.0 - m); normal += n * (1.0 - m); rough += r * (1.0 - m);
	}
	if (m > 0.001) {
		vec3 c; vec3 n; float r;
		read_layer(k, r2 * p * t2 + 0.37, r2 * dpx * t2, r2 * dpy * t2, c, n, r);
		albedo += c * m; normal += n * m; rough += r * m;
	}
}

// JUG-265: azar exacto por celda entera (sin seno: fract(sin(x) * 43758) con x grande da otro valor en la placa
// para el mismo punto de la rejilla visto desde la celda vecina, y el relieve se cortaba en cuadros oscuros).
float relief_hash(vec2 cell, float salt) {
	uvec2 q = uvec2(ivec2(floor(cell)) + ivec2(32768)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y ^ uint(salt * 977.0)) * 1597334673u;
	n ^= n >> 16u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n & 0x00ffffffu) / 16777216.0;
}

// JUG-265: ruido de valores con su pendiente: (valor, d/dx, d/dy), para no evaluar el relieve tres veces.
vec3 relief_noise(vec2 p, float salt) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = relief_hash(i, salt);
	float b = relief_hash(i + vec2(1.0, 0.0), salt);
	float c = relief_hash(i + vec2(0.0, 1.0), salt);
	float d = relief_hash(i + vec2(1.0, 1.0), salt);
	float k = a - b - c + d;
	return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
		du * vec2(b - a + k * u.y, c - a + k * u.x));
}

// JUG-265: alto y pendiente de la textura de terrones y grano (tools/generate_relief.gd) leída con `scale` metros por
// repetición y girada `rot`: (alto m, d/dx, d/dz) en el mundo.
vec3 relief_sample(vec2 p, float scale, mat2 rot) {
	vec2 uv = rot * p / scale;
	vec3 t = texture(relief_map, uv).rgb;
	vec2 slope = (t.gb * 2.0 - 1.0) * RELIEF_SLOPE_MAX * (RELIEF_TILE_M / scale);
	return vec3(mix(RELIEF_HEIGHT_MIN, RELIEF_HEIGHT_MAX, t.r), transpose(rot) * slope);
}

// JUG-265: alto del microrrelieve en `p` (m, sin escalar por el suelo) y su pendiente: (alto, d/dx, d/dz). Ondulación
// calculada (dos ruidos) más terrones y grano de la textura, leída dos veces con otro tamaño y giro y mezclada por
// zonas para que no se note la repetición.
vec3 relief_height(vec2 p) {
	mat2 rot = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
	vec2 q = rot * p;
	vec3 n1 = relief_noise(p * 0.6, 5.0);
	vec3 n2 = relief_noise(q * 1.3, 6.0);
	vec3 und = vec3(n1.x - 0.5 + (n2.x - 0.5) * 0.5, n1.yz * 0.6 + transpose(rot) * n2.yz * 0.65);
	vec3 a = relief_sample(p, RELIEF_TILE_M, mat2(1.0));
	vec3 b = relief_sample(p + 1.7, RELIEF_TILE_M * 0.73, mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)));
	float w = smoothstep(0.35, 0.65, relief_noise(p * 0.21, 9.0).x);
	return und * relief_undulation_m + mix(a, b, w) * (relief_clod_m / 0.05);
}

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// JUG-265: suma el microrrelieve (`amount` del suelo) a la normal (en el espacio de la tangente: x del mundo y +z) y
// oscurece los huecos.
void apply_relief(float amount, vec2 p, vec2 dpx, vec2 dpy, inout vec3 albedo, inout vec3 normal_map) {
	float k = amount * relief_scale;
	if (k < 0.01) {
		return;
	}
	vec3 relief = relief_height(p);
	float h0 = relief.x;
	float hx = relief.y;
	float hz = relief.z;
	vec3 bump = normalize(vec3(-hx * k, -hz * k, 1.0));
	vec3 base = normal_map * 2.0 - 1.0;
	vec3 n = normalize(vec3(base.xy + bump.xy, base.z * bump.z));
	normal_map = n * 0.5 + 0.5;
	// Huecos más oscuros, crestas apenas más claras.
	float depth = clamp(h0 / (relief_undulation_m * 0.6 + relief_clod_m * 0.5), -1.0, 1.0);
	albedo *= 1.0 + relief_cavity * min(k, 1.2) * mix(-1.0, 0.25, depth * 0.5 + 0.5);
}

// JUG-266: valor de la máscara de huellas en `p` (cero sin cuadro).
vec4 sample_marks(vec2 p) {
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
	vec2 uv = clamp(fract(local), vec2(0.5 / 256.0), vec2(1.0 - 0.5 / 256.0));
	vec4 m = texture(marks_tiles, vec3(uv, layer - 1.0));
	// La dirección sin filtrar: entre 359° y 1° el promedio daría 180°.
	m.g = texelFetch(marks_tiles, ivec3(ivec2(uv * 256.0), int(layer - 1.0)), 0).g;
	return m;
}

// JUG-266: suelo apisonado (más oscuro, más liso), tacos marcados de través y tierra removida a los costados.
void apply_marks(vec4 m, vec2 p, inout vec3 albedo, inout vec3 normal_map, inout float rough) {
	if (m.r + m.a < 0.004) {
		return;
	}
	float angle = m.g * 2.0 * PI;
	vec2 dir = vec2(cos(angle), sin(angle));
	float along = dot(p, dir) / track_pitch_m;
	// Lejos los tacos se pierden (si no, parpadean).
	// Lejos los tacos se pierden (si no, parpadean). JUG-270: un sendero de pasos (R hasta 0,24) no tiene tacos.
	float vis = (1.0 - smoothstep(0.25, 0.6, fwidth(along))) * smoothstep(0.26, 0.36, m.r);
	float s = fract(along);
	float bar = smoothstep(0.02, 0.08, s) * (1.0 - smoothstep(0.32, 0.4, s));
	float r = m.r;
	// JUG-270: sendero de pasos (R bajo, sin huella de oruga): tierra pelada, sin verde y algo más clara.
	float worn = smoothstep(0.02, 0.18, r) * (1.0 - smoothstep(0.28, 0.4, r));
	float soil_lum = dot(albedo, vec3(0.3, 0.55, 0.15));
	albedo = mix(albedo, vec3(soil_lum * 1.35, soil_lum * 1.12, soil_lum * 0.78), worn * 0.75);
	// Apisonado: más oscuro y algo menos verde (la tierra aplastada pierde el color de las briznas).
	float lum = dot(albedo, vec3(0.3, 0.55, 0.15));
	albedo = mix(albedo, vec3(lum * 1.15, lum, lum * 0.8), r * 0.5);
	albedo *= 1.0 - r * (0.26 + 0.4 * bar * vis) * (1.0 - worn * 0.7);
	// Lo removido: algo más claro (tierra suelta y seca).
	albedo *= 1.0 + m.a * 0.12;
	rough = mix(rough, rough * 0.85, r);
	vec3 n = normal_map * 2.0 - 1.0;
	// JUG-268: paredes del surco. La malla (1 m) baja suave; el borde fino sale de la máscara: donde la huella pasa de
	// 0 a lleno el suelo baja (más apisonado, más hondo) y la luz lo marca.
	float e = 0.125;
	vec2 grad = vec2(sample_marks(p + vec2(e, 0.0)).r - sample_marks(p - vec2(e, 0.0)).r,
		sample_marks(p + vec2(0.0, e)).r - sample_marks(p - vec2(0.0, e)).r) / (2.0 * e);
	n.xy += grad * rut_wall_m;
	// Escalones de los tacos: la normal se inclina hacia adelante y atrás en sus bordes.
	n.xy += dir * cos(s * 2.0 * PI) * 0.9 * r * vis;
	normal_map = normalize(n) * 0.5 + 0.5;
}

void fragment() {
	for (int i = 0; i < cut_count; i++) {
		vec2 d = world_position.xz - cut_rect[i].xy;
		float lx = d.x * cut_dir[i].x - d.y * cut_dir[i].y;
		float lz = d.x * cut_dir[i].y + d.y * cut_dir[i].x;
		if (abs(lx) < cut_rect[i].z && abs(lz) < cut_rect[i].w) {
			discard;
		}
	}
	if (layered) {
		vec4 w = COLOR;
		// Los dos de más peso (a, b) y el tercero (c).
		int a = 0;
		for (int i = 1; i < 4; i++) { if (w[i] > w[a]) { a = i; } }
		int b = a == 0 ? 1 : 0;
		for (int i = 0; i < 4; i++) { if (i != a && w[i] > w[b]) { b = i; } }
		float third = 0.0;
		for (int i = 0; i < 4; i++) { if (i != a && i != b) { third = max(third, w[i]); } }
		float wa = max(w[a] - third, 0.0);
		float wb = max(w[b] - third, 0.0);
		float total = max(wa + wb, 0.0001);
		wa /= total;
		wb /= total;
		vec2 p = world_position.xz;
		vec2 dpx = dFdx(p);
		vec2 dpy = dFdy(p);
		vec3 albedo; vec3 normal; float rough;
		ground_layer(a, p, dpx, dpy, albedo, normal, rough);
		if (wb > 0.004) {
			vec3 albedo_b; vec3 normal_b; float rough_b;
			ground_layer(b, p, dpx, dpy, albedo_b, normal_b, rough_b);
			albedo = mix(albedo, albedo_b, wb);
			normal = mix(normal, normal_b, wb);
			rough = mix(rough, rough_b, wb);
		}
		// Variación grande: brillo y manchas más secas (amarillentas) o más húmedas (oscuras).
		// Cada octava en otro giro, para que no se vea la rejilla del ruido.
		vec2 q1 = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
		vec2 q2 = mat2(vec2(0.28, -0.96), vec2(0.96, 0.28)) * p;
		float big = scorch_noise(q1 * 0.018) * 0.5 + scorch_noise(q2 * 0.055 + 13.0) * 0.32 + scorch_noise(p * 0.15 + 29.0) * 0.18;
		float dry = smoothstep(0.3, 0.8, scorch_noise(q2 * 0.025 + 71.0) * 0.6 + scorch_noise(q1 * 0.08 + 5.0) * 0.4);
		albedo *= mix(0.7, 1.18, big);
		// Seco: menos verde, hacia el pajizo (en suelos sin verde casi no cambia).
		float lum = dot(albedo, vec3(0.3, 0.55, 0.15));
		albedo = mix(albedo, vec3(lum * 1.3, lum * 1.12, lum * 0.62), dry * 0.55);
		ALBEDO = albedo;
		NORMAL_MAP = normal;
		ROUGHNESS = rough;
		vec4 marks = sample_marks(p);
		// Apisonado: menos terrones; removido a los costados: más.
		float soft = mix(layer_relief[a], layer_relief[b], wb) * (1.0 - 0.8 * marks.r) * (1.0 + 0.8 * marks.a);
		apply_relief(soft, p, dpx, dpy, ALBEDO, NORMAL_MAP);
		apply_marks(marks, p, ALBEDO, NORMAL_MAP, ROUGHNESS);
	} else {
		ALBEDO = srgb_to_linear(COLOR.rgb);
		ROUGHNESS = 1.0;
		NORMAL_MAP = vec3(0.5, 0.5, 1.0);
		vec4 marks = sample_marks(world_position.xz);
		float soft = plain_relief * (1.0 - 0.8 * marks.r) * (1.0 + 0.8 * marks.a);
		apply_relief(soft, world_position.xz, dFdx(world_position.xz), dFdy(world_position.xz), ALBEDO, NORMAL_MAP);
		apply_marks(marks, world_position.xz, ALBEDO, NORMAL_MAP, ROUGHNESS);
	}
	if (has_scorch) {
		vec2 suv = (world_position.xz - scorch_rect.xy) / scorch_rect.zw;
		vec2 mask = texture(scorch_map, suv).rg;
		if (mask.r + mask.g > 0.002) {
			// Tierra removida con grano fino (dos escalas) y anillo quemado encima.
			float grain = scorch_noise(world_position.xz * 7.0) * 0.45
				+ scorch_noise(world_position.xz * 2.2 + 17.0) * 0.35
				+ scorch_noise(world_position.xz * 0.7 + 41.0) * 0.2;
			vec3 soil = mix(vec3(0.075, 0.045, 0.022), vec3(0.03, 0.019, 0.01), grain);
			vec3 burnt = vec3(0.011, 0.009, 0.007);
			float soil_rough = 1.0;
			if (has_mud) {
				// Barro de la biblioteca, algo más oscuro y con manchas para que no se repita a la vista;
				// lo quemado es el mismo barro ennegrecido (se sigue viendo su grano).
				// JUG-142 (D336): textura grande; una segunda lectura girada a 2,3 veces el tamaño, mezclada
				// por manchas, para que no se vea la repetición.
				vec2 muv = world_position.xz / mud_tile_m;
				vec2 muv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_position.xz / (mud_tile_m * 2.3) + 0.37;
				float mud_mix = smoothstep(0.35, 0.65, scorch_noise(world_position.xz * 0.15 + 3.0));
				vec3 mud = mix(texture(mud_albedo, muv).rgb, texture(mud_albedo, muv2).rgb, mud_mix);
				soil = mud * mix(0.95, 0.65, grain);
				burnt = mud * 0.22;
				soil_rough = texture(mud_rough, muv).r;
				if (has_mud_normal) {
					NORMAL_MAP = mix(NORMAL_MAP, texture(mud_normal, muv).rgb, mask.g);
				}
			}
			ALBEDO = mix(ALBEDO, soil, mask.g);
			ALBEDO = mix(ALBEDO, burnt, mask.r * (has_mud ? 0.85 : 1.0));
			ROUGHNESS = mix(ROUGHNESS, soil_rough, max(mask.r, mask.g));
		}
	}
}

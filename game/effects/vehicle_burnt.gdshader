shader_type spatial;
// JUG-227: capa de quemado sobre las mallas de un vehículo (GeometryInstance3D.material_overlay), sin tocar su
// material atlas: un solo material compartido y la cantidad por instancia (`burnt`, 0–1). Como en los cascos
// quemados reales: la pintura se ennegrece de hollín y, donde más calor hubo, se quema y deja el acero al
// descubierto, que se oxida (marrón rojizo) con manchas de ceniza gris clara; algunas zonas quedan casi con la
// pintura (el quemado avanza a manchas: con poca cantidad solo hay manchas negras).
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley;

uniform sampler3D noise_tex : filter_linear, repeat_enable;
// Colores lineales (ALBEDO): hollín sRGB ~0,07, óxido sRGB ~(0,3, 0,17, 0,1), ceniza sRGB ~0,45.
uniform vec3 soot_color = vec3(0.006, 0.0055, 0.005);
// JUG-236: óxido y ceniza más oscuros (con la luz del fuego el casco se veía gris claro).
uniform vec3 rust_color = vec3(0.03, 0.012, 0.006);
uniform vec3 ash_color = vec3(0.045, 0.043, 0.04);
instance uniform float burnt = 0.0;
// JUG-273 (D534): barro pegado, debajo del hollín. x: rodaje, y: casco, z: mojado (0–1; lo pone VehicleMud).
instance uniform vec3 mud = vec3(0.0);
instance uniform vec3 mud_tint = vec3(0.022, 0.015, 0.009);
// Altura del punto sobre el suelo y qué tan atrás está (0 frente, 1 cola): plano sobre VERTEX. w −1: es del rodaje.
instance uniform vec4 mud_up = vec4(0.0);
instance uniform vec4 mud_back = vec4(0.0);

varying vec3 v_local;
varying float v_link;
varying mat3 v_to_view;

float n3(vec3 p) {
	return texture(noise_tex, p * 0.125).r;
}

void vertex() {
	v_local = VERTEX;
	v_link = float(INSTANCE_ID);
	v_to_view = mat3(MODELVIEW_MATRIX);
}

// Ruido suave de varios tamaños (el de la textura solo es en bloques).
float fbm(vec3 p) {
	return n3(p) * 0.5 + n3(p * 2.03 + 17.0) * 0.3 + n3(p * 4.1 + 31.0) * 0.2;
}

// JUG-274 (D535): barro sin patrón. Todo sale de un azar por punto (no de una textura que se repite), con cada tamaño
// girado distinto. Las funciones devuelven valor y pendiente (yzw): el relieve se ilumina bien y el mojado brilla.
float cell_hash(ivec3 c, uint salt) {
	uint n = uint(c.x) * 1597334677u ^ uint(c.y) * 3812015801u ^ uint(c.z) * 2798796415u ^ salt * 1183186591u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	n ^= n >> 16u;
	return float(n & 0xffffffu) / 16777215.0;
}

vec4 smooth_noise(vec3 x) {
	ivec3 i = ivec3(floor(x));
	vec3 f = fract(x);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec3 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = cell_hash(i, 1u);
	float b = cell_hash(i + ivec3(1, 0, 0), 1u);
	float c = cell_hash(i + ivec3(0, 1, 0), 1u);
	float d = cell_hash(i + ivec3(1, 1, 0), 1u);
	float e = cell_hash(i + ivec3(0, 0, 1), 1u);
	float g = cell_hash(i + ivec3(1, 0, 1), 1u);
	float h = cell_hash(i + ivec3(0, 1, 1), 1u);
	float k = cell_hash(i + ivec3(1, 1, 1), 1u);
	float k1 = b - a;
	float k2 = c - a;
	float k3 = e - a;
	float k4 = a - b - c + d;
	float k5 = a - c - e + h;
	float k6 = a - b - e + g;
	float k7 = -a + b + c - d + e - g - h + k;
	return vec4(a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
		du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x,
			k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y));
}

const mat3 TURN = mat3(vec3(0.0, 0.8, 0.6), vec3(-0.8, 0.36, -0.48), vec3(-0.6, -0.48, 0.64));

// Varios tamaños, cada uno girado; `octaves` baja con la distancia.
vec4 rough_noise(vec3 p, float scale, int octaves) {
	mat3 m = TURN * scale;
	float amp = 0.5;
	float sum = 0.0;
	vec4 total = vec4(0.0);
	for (int i = 0; i < octaves; i++) {
		vec4 n = smooth_noise(m * p + float(i) * 19.7);
		total += amp * vec4(n.x, transpose(m) * n.yzw);
		sum += amp;
		amp *= 0.5;
		m = TURN * m * 2.13;
	}
	return total / sum;
}

// Gotas: en cada cubo de 1/`scale` m puede haber una, de tamaño y lugar al azar, chorreada hacia abajo (`up`).
// x: alto (0–1); yzw: pendiente por metro.
vec4 drops(vec3 p, vec3 up, float scale, float density, uint salt) {
	mat3 m = (salt % 2u == 0u ? TURN : TURN * TURN) * scale;
	vec3 q = m * p + float(salt) * 7.3;
	ivec3 cell = ivec3(floor(q));
	if (cell_hash(cell, salt) > density) {
		return vec4(0.0);
	}
	float size = cell_hash(cell, salt + 11u);
	float r = mix(0.09, 0.32, size * size);
	vec3 at = (vec3(cell_hash(cell, salt + 12u), cell_hash(cell, salt + 13u), cell_hash(cell, salt + 14u)) - 0.5) * 2.0 * (0.49 - r * 1.5);
	vec3 d = fract(q) - 0.5 - at;
	vec3 u = normalize(m * up);
	d -= u * dot(d, u) * 0.33;
	float cap = 1.0 - dot(d, d) / (r * r);
	if (cap <= 0.0) {
		return vec4(0.0);
	}
	// Aplastada: plana en el medio y con canto.
	float flat_top = 1.0 - (1.0 - cap) * (1.0 - cap);
	return vec4(flat_top, transpose(m) * d * (-4.0 * (1.0 - cap) / (r * r)));
}

// Barro en p. x: cuánto tapa; y: espesor (0–1); `slope`: pendiente del relieve (en el espacio de la malla).
vec2 mud_layer(vec3 p, float pixel, out vec3 slope) {
	slope = vec3(0.0);
	vec3 up = vec3(0.0, 1.0, 0.0);
	float dirty = mud.x;
	float low = 1.0;
	float high = 0.0;
	int octaves = pixel < 0.006 ? 5 : (pixel < 0.02 ? 4 : 3);
	if (mud_up.w < -0.5 && dot(mud_up.xyz, mud_up.xyz) < 0.001) {
		// Rodaje: parejo, cada eslabón distinto.
		p += v_link * vec3(3.71, 1.93, 5.17);
	} else {
		dirty = mud.y;
		up = normalize(mud_up.xyz);
		float h = dot(mud_up.xyz, p) + mud_up.w;
		float back = clamp(dot(mud_back.xyz, p) + mud_back.w, 0.0, 1.0);
		// Hasta dónde llega la costra (lenguas desparejas) y hasta dónde vuelan las gotas.
		float edge = rough_noise(p, 1.1, 2).x - 0.5;
		float top = mix(0.45, 1.3, dirty) + back * 0.45 * dirty + edge * 1.1;
		low = 1.0 - smoothstep(top - 0.75, top + 0.2, h);
		high = 1.0 - smoothstep(top - 0.1, top + 1.2, h);
	}
	// Costra: el ruido estirado hacia abajo (lo que chorrea).
	vec3 q = p - up * dot(up, p) * 0.55;
	vec4 clump = rough_noise(q, 4.3, octaves);
	// Manchones sueltos más arriba de la costra.
	float amount = dirty * max(low, high * 0.42);
	float from = 0.82 - amount * 0.72;
	float thick = smoothstep(from, from + 0.4, clump.x);
	float cover = smoothstep(0.02, 0.2, thick);
	slope = clump.yzw * cover * 0.045;
	// Gotas y salpicones, de más grandes a más chicos; más tupidos abajo.
	float spray = dirty * max(high, low * 0.7);
	// Contorno desparejo: gotas aplastadas, no bolitas.
	vec3 bent = pixel < 0.02 ? smooth_noise(TURN * p * 62.0).yzw : vec3(0.0);
	vec4 d = drops(p + clump.yzw * 0.003 + bent * 0.007, up, 7.0, spray * 0.5, 2u);
	vec4 best = d;
	float best_size = 0.0022;
	if (pixel < 0.03) {
		d = drops(p + clump.yzw * 0.0016 + bent * 0.0035, up, 17.0, spray * 0.62, 5u);
		if (d.x > best.x) { best = d; best_size = 0.0012; }
	}
	if (pixel < 0.012) {
		d = drops(p + bent * 0.0016, up, 39.0, spray * 0.7, 8u);
		if (d.x > best.x) { best = d; best_size = 0.0006; }
	}
	float drop_cover = smoothstep(0.0, 0.3, best.x);
	if (drop_cover > cover * 0.6) {
		slope += best.yzw * best_size * (1.0 - cover * 0.7);
	}
	thick = max(thick, best.x * 0.7);
	cover = max(cover, drop_cover);
	// Película de agua sucia entre lo grueso: se transparenta.
	float film = dirty * low * (0.25 + 0.45 * clump.x);
	return vec2(max(cover, film) * smoothstep(0.0, 0.05, dirty), thick);
}

void fragment() {
	vec3 p = v_local;
	float amount = clamp(burnt, 0.0, 1.0);
	// Dónde llegó el fuego (manchas grandes) y detalle (escamas, ampollas).
	float big = fbm(p * 0.7);
	float fine = fbm(p * 6.0 + 13.0);
	// Cuánto cubre el hollín: con poca cantidad, manchas; con 1, todo.
	// JUG-236: cubre todo desde 0,6 (antes desde 1: a los 20 s se veía la pintura entre manchas).
	float cover = smoothstep(0.62 - amount * 1.1, 0.82 - amount * 1.1, big);
	// Donde más calor hubo: la pintura se quemó y el acero se oxidó (marrón), con ceniza gris a manchas chicas.
	float heat = smoothstep(0.45, 0.85, amount * (big + 0.25));
	float rust = heat * smoothstep(0.5, 0.8, fbm(p * 1.6 + 5.0)) * 0.85;
	float ash = heat * smoothstep(0.75, 0.88, fine) * 0.35;
	vec3 color = mix(soot_color, rust_color, rust);
	color = mix(color, ash_color, ash);
	color *= mix(0.8, 1.2, fine) * mix(1.0, 0.75, amount);
	METALLIC = 0.0;
	// JUG-236: más opaco (0,75 → 0,85 con poca cantidad): debajo se veía la pintura clara.
	// Sin quemar (la capa puede estar solo por el barro), nada de hollín.
	float soot = clamp(cover * mix(0.85, 1.0, amount), 0.0, 1.0) * step(0.001, amount);
	vec3 slope = vec3(0.0);
	vec2 layer = vec2(0.0);
	if (mud.x + mud.y > 0.001) {
		layer = mud_layer(p, max(length(dFdx(p)), length(dFdy(p))), slope);
	}
	// El barro debajo del hollín.
	float seen = layer.x * 0.98 * (1.0 - soot);
	float total = soot + seen;
	float share = total > 0.0001 ? seen / total : 0.0;
	// Mojado: lo grueso guarda el agua (oscuro y con brillo); lo fino se seca antes (claro y mate).
	float wet = mud.z * smoothstep(-0.25, 0.45, layer.y);
	vec3 dirt_color = mud_tint * mix(1.75, 0.62, wet) * mix(1.12, 0.88, layer.y);
	ALBEDO = mix(color, dirt_color, share);
	ROUGHNESS = mix(1.0, mix(0.92, mud_up.w < -0.5 ? 0.42 : 0.26, wet), share);
	SPECULAR = 0.5 * share;
	vec3 tilt = v_to_view * slope;
	NORMAL = normalize(NORMAL - (tilt - NORMAL * dot(NORMAL, tilt)) * share);
	ALPHA = total;
}

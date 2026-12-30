#[compute]
#version 450

// JUG-123 (D317): fluido de humo y polvo en una rejilla 3D en la GPU (Stam 1999, «Stable Fluids», con
// confinamiento de vorticidad de Fedkiw, Stam y Jensen 2001). Velocidad en m/s; posiciones en celdas.
// Un solo shader con varios modos (push constant) para no multiplicar los conjuntos de uniformes.
// Lo sólido llega de SolidField (celdas de 0,25 m en trozos de 16³) como un búfer de bytes.

layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;

layout(set = 0, binding = 0, rgba16f) uniform image3D vel_a;
layout(set = 0, binding = 1, rgba16f) uniform image3D vel_b;
// r: humo claro (yeso, polvo fino), g: temperatura, b: polvo de tierra (pesado), a: hollín (gris oscuro).
layout(set = 0, binding = 2, rgba16f) uniform image3D sca_a;
layout(set = 0, binding = 3, rgba16f) uniform image3D sca_b;
layout(set = 0, binding = 4, r32f) uniform image3D prs_a;
layout(set = 0, binding = 5, r32f) uniform image3D prs_b;
layout(set = 0, binding = 6, rgba16f) uniform image3D curl_tex;
layout(set = 0, binding = 7, r32f) uniform image3D div_tex;
layout(set = 0, binding = 8, r32f) uniform image3D solid_tex;
layout(set = 0, binding = 9, std430) restrict readonly buffer Chunks {
	uint bytes[];
} chunks;
// JUG-125 (D319): luz precalculada por celda: r, cuánta luz del sol llega (sombra de la nube); g, cuánta
// del cielo. El dibujo la lee una vez por muestra en vez de recorrer la nube hacia el sol en cada píxel.
// JUG-128: b, resplandor del fuego cercano (ilumina por dentro el polvo y el hollín que lo envuelven).
// JUG-317: a, luz de los fuegos de las explosiones que atraviesa el humo hasta la celda (FireGlow).
layout(set = 0, binding = 10, rgba16f) uniform image3D light_tex;
// JUG-128 (D322): todas las inyecciones de un paso en una sola pasada (antes, una pasada por la rejilla
// entera por cada una). Tres vec4 por inyección, con el mismo significado que a, b y c de MODE_INJECT.
layout(set = 0, binding = 11, std430) restrict readonly buffer Injects {
	vec4 rec[];
} injects;
// JUG-136 (D330): color del polvo de tierra, premultiplicado: rgb = color × polvo (el polvo es el canal b
// de los escalares, movido igual). Cada explosión trae el color de su suelo y se mezclan con el fluido.
// JUG-138 (D332): a = humo blanco (granada de humo) × humo claro: qué parte del canal r es blanca.
layout(set = 0, binding = 12, rgba16f) uniform image3D tint_a;
layout(set = 0, binding = 13, rgba16f) uniform image3D tint_b;

layout(push_constant, std430) uniform Params {
	ivec4 dims_mode;   // xyz: celdas; w: modo
	ivec4 parity;      // x: velocidad, y: escalares, z: presión (0: «a» es la actual); w: trozos en x
	vec4 a;            // según el modo
	vec4 b;
	vec4 c;
	vec4 d;            // x: dt, y: tamaño de celda (m), z: trozos en y, w: trozos en z
	vec4 e;            // JUG-326: y: queda fuego. JUG-140: w: botes de humo (en los últimos lugares del búfer de inyecciones)
} pc;

// JUG-261: humo gris que deja cada unidad de hollín que se aclara (la extinción del hollín es 1,8 veces la del humo;
// un poco menos: al aclararse también se ralea).
const float SOOT_TO_SMOKE = 0.6;
// JUG-263: el polvo que toca el suelo se posa en este tiempo (s).
const float DUST_SETTLE_SECONDS = 4.0;
const int MODE_SOLID = 0;
const int MODE_INJECT = 1;
const int MODE_ADVECT_VEL = 2;
const int MODE_CURL = 3;
const int MODE_VORTICITY = 4;
const int MODE_DIVERGENCE = 5;
// JUG-288: media rejilla por pasada.
const int MODE_PRESSURE = 6;
const int MODE_PROJECT = 7;
const int MODE_ADVECT_SCA = 8;
const int MODE_CLEAR = 9;
const int MODE_LIGHT = 10;
const int MODE_INJECT_BATCH = 11;
// JUG-222: cuerpos que se mueven (vehículos, soldados) como obstáculos sólidos móviles. a.x: primer lugar
// del búfer de inyecciones, a.y: cuántos. Cada cuerpo es una cápsula: rec[0] = punta 1 (celdas) y radio
// (celdas), rec[1] = punta 2, rec[2] = velocidad (m/s). Las celdas de adentro quedan marcadas en solid_tex
// con BODY_MARK y con la velocidad del cuerpo: la divergencia, la presión y la proyección las tratan como
// pared que se mueve (el aire se aparta, rodea el cuerpo y deja estela con remolinos), y no tienen humo
// (se abre un túnel que se cierra detrás).
const int MODE_BODY = 12;
const float BODY_MARK = 0.4;
// JUG-223: celda que el cuerpo acaba de ocupar en este paso (todavía con su humo). MODE_BODY_PUSH reparte
// ese humo entre las celdas libres de alrededor (por fuera de la cápsula), así los cuerpos no lo borran.
const float BODY_NEW_MARK = 0.45;
const int MODE_BODY_PUSH = 13;
const float BODY_HOLD_CELLS = 0.75;
const float HAZE_RATE = 0.12;
// JUG-139 (D333): el humo blanco de granada es denso: el viento lo lleva a WHITE_DRIFT de su velocidad
// (SmokeFluid.WHITE_DRIFT, igual), casi no lo mueven las ráfagas (no serpentea), lo fino se deshace
// enseguida (WHITE_THIN_RATE, 1/s: nube compacta, sin neblina alrededor) y tapa más la luz.
// JUG-140 (D334): denso de verdad: pesa (WHITE_WEIGHTLESS más bajo: queda a ras del suelo), el viento lo lleva
// más lejos (WHITE_DRIFT), y desde WHITE_REACH_FADE_M del bote se va deshaciendo hasta WHITE_REACH_M.
// JUG-218: 1: con botes de humo todo el volumen sopla a SmokeFluid.WHITE_DRIFT del viento medio (la pluma
// llega a ~40 m mientras humea el bote); lo blanco va con él.
const float WHITE_DRIFT = 1.0;
const float WHITE_GUST = 0.08;
// JUG-141 (D335): lo fino ya no se borra rápido: el final de la nube queda como humo deshilachado.
const float WHITE_THIN_RATE = 1.1;
// JUG-141: el núcleo espeso sigue al viento con fuerza (1/s extra hacia el viento: una sola dirección, no
// se desparrama por su peso); lo fino del final recibe más ráfagas (WHITE_TAIL_GUST veces más).
const float WHITE_STEER = 1.5;
const float WHITE_TAIL_GUST = 0.6;
const float WHITE_WEIGHTLESS = 0.45;
// JUG-218: la pluma del dibujo (dibujos/humo.png): densa hasta 10 m, se aclara por tramos hasta 40 m y a
// WHITE_REACH_M ya no queda (SmokeFluid.WHITE_REACH_M, igual). Ritmos extra (1/s) que entran en cada tramo.
const float WHITE_REACH_FADE_M = 10.0;
const float WHITE_REACH_M = 44.0;
const float WHITE_RATE_10_20 = 0.0;
const float WHITE_RATE_20_30 = 0.025;
const float WHITE_RATE_30_40 = 0.08;
// JUG-218: humo pesado que sube en cuña: junto al bote no sube (WHITE_RISE_DAMP, WHITE_SINK); viento abajo,
// al diluirse, sube despacio hacia WHITE_RISE_SPEED (m/s; ritmo WHITE_RISE_RATE, 1/s), más arriba que
// abajo (la base sigue en el suelo). Lo más espeso sube menos: si no, donde se juntaba armaba una columna.
const float WHITE_RISE_SPEED = 0.7;
const float WHITE_DIFFUSE = 1.2;
const float WHITE_TOP_M = 9.0;
const float WHITE_RISE_RATE = 1.5;
const float WHITE_LIFT_FROM_M = 3.0;
const float WHITE_LIFT_FULL_M = 20.0;
// JUG-218: la cola es la que más se desvía: ráfagas hasta WHITE_TAIL_GUST_FAR (parte de las del aire libre)
// desde WHITE_TAIL_FROM_M del bote. Plenas frenaban la pluma contra el viento y la apilaban.
const float WHITE_TAIL_GUST_FAR = 0.35;
const float WHITE_TAIL_FROM_M = 12.0;
const float WHITE_TAIL_FULL_M = 32.0;
const float WHITE_RISE_DAMP = 4.0;
const float WHITE_SINK = 0.25;
const float WHITE_VORTICITY = 0.25;
// JUG-220: cerca del bote (hasta WHITE_CURL_NEAR_M, se apaga a WHITE_CURL_FAR_M) el humo blanco sí arma
// remolinos (rulos que se enroscan y se abren, dibujos/humo-de-frente.jpg); la cola queda como estaba.
const float WHITE_VORTICITY_NEAR = 1.4;
// JUG-220: remolinos chicos (2–3 m) junto al bote (m/s²), hasta WHITE_CURL_FAR_M: la columna se enrosca y
// se abre en rulos; y hasta WHITE_COLUMN_M del bote el humo puede subir (columna que sale del bote).
const float WHITE_SWIRL = 1.6;
// JUG-222: estela de cuerpos y de la boca del cañón (v.w): cuánto dura (s), cuánto calma el frenado hacia
// el viento (0–1) y el confinamiento de remolinos que alcanza.
const float WAKE_SECONDS = 2.5;
const float WAKE_CALM = 0.85;
const float WAKE_VORTICITY = 1.6;
const float WHITE_COLUMN_M = 3.5;
const float WHITE_CURL_NEAR_M = 6.0;
const float WHITE_CURL_FAR_M = 15.0;
const float WHITE_EXTINCTION = 2.5;

const ivec3 SIDES[6] = ivec3[6](ivec3(1, 0, 0), ivec3(-1, 0, 0), ivec3(0, 1, 0), ivec3(0, -1, 0), ivec3(0, 0, 1), ivec3(0, 0, -1));

ivec3 dims() { return pc.dims_mode.xyz; }
bool inside(ivec3 p) { return all(greaterThanEqual(p, ivec3(0))) && all(lessThan(p, dims())); }
bool is_solid(ivec3 p) { return inside(p) && imageLoad(solid_tex, p).r > 0.5; }
bool is_body(ivec3 p) {
	if (!inside(p)) return false;
	float m = imageLoad(solid_tex, p).r;
	return m > 0.25 && m < 0.5;
}
bool is_new_body(ivec3 p) {
	if (!inside(p)) return false;
	float m = imageLoad(solid_tex, p).r;
	return m > 0.425 && m < 0.5;
}
// Aire libre (ni sólido ni cuerpo), dentro de la rejilla.
bool is_free(ivec3 p) { return inside(p) && imageLoad(solid_tex, p).r < 0.25; }

vec4 vel_cur(ivec3 p) { return pc.parity.x == 0 ? imageLoad(vel_a, p) : imageLoad(vel_b, p); }
void vel_next(ivec3 p, vec4 v) { if (pc.parity.x == 0) imageStore(vel_b, p, v); else imageStore(vel_a, p, v); }
void vel_here(ivec3 p, vec4 v) { if (pc.parity.x == 0) imageStore(vel_a, p, v); else imageStore(vel_b, p, v); }
vec4 sca_cur(ivec3 p) { return pc.parity.y == 0 ? imageLoad(sca_a, p) : imageLoad(sca_b, p); }
void sca_next(ivec3 p, vec4 v) { if (pc.parity.y == 0) imageStore(sca_b, p, v); else imageStore(sca_a, p, v); }
void sca_here(ivec3 p, vec4 v) { if (pc.parity.y == 0) imageStore(sca_a, p, v); else imageStore(sca_b, p, v); }
vec4 tint_cur(ivec3 p) { return pc.parity.y == 0 ? imageLoad(tint_a, p) : imageLoad(tint_b, p); }
void tint_next(ivec3 p, vec4 v) { if (pc.parity.y == 0) imageStore(tint_b, p, v); else imageStore(tint_a, p, v); }
void tint_here(ivec3 p, vec4 v) { if (pc.parity.y == 0) imageStore(tint_a, p, v); else imageStore(tint_b, p, v); }
// JUG-139: parte blanca (0 a 1) del humo claro de la celda.
float white_of(ivec3 p, float smoke) { return smoke > 1e-4 ? clamp(tint_cur(p).a / smoke, 0.0, 1.0) : 0.0; }
// JUG-218: distancia en planta (m) y altura (m) desde el bote de humo más cercano (los últimos lugares
// del búfer de inyecciones); sin botes, muy lejos.
vec2 nearest_source(vec3 here, float h) {
	int slots = int(pc.e.w);
	if (slots < 1) return vec2(1e9, 0.0);
	int base = injects.rec.length() / 4 - 8;
	float best = 1e9;
	float rise = 0.0;
	for (int k = 0; k < slots; k++) {
		vec3 src = injects.rec[(base + k) * 4].xyz;
		float d = length((here - src).xz) * h;
		if (d < best) {
			best = d;
			rise = (here.y - src.y) * h;
		}
	}
	return vec2(best, rise);
}
float prs_cur(ivec3 p) { return pc.parity.z == 0 ? imageLoad(prs_a, p).r : imageLoad(prs_b, p).r; }
void prs_next(ivec3 p, float v) { if (pc.parity.z == 0) imageStore(prs_b, p, vec4(v)); else imageStore(prs_a, p, vec4(v)); }

// Fuera de la rejilla: aire quieto con viento (velocidad) y nada de humo (escalares).
vec3 wind() { return pc.c.xyz; }
vec4 vel_at(ivec3 p) { return inside(p) ? vel_cur(p) : vec4(wind(), 0.0); }
vec4 sca_at(ivec3 p) { return inside(p) ? sca_cur(p) : vec4(0.0); }
// Al interpolar, una celda sólida vale lo mismo que la celda que se calcula (no 0): si no, el humo junto
// al suelo y las paredes se «chupa» hacia dentro de lo sólido y se pierde (JUG-124).
// JUG-223: al muestrear, una celda de cuerpo vale lo que la propia: entera si el cuerpo está quieto (con 0,9 se
// perdía humo contra la cara de sotavento de un vehículo parado: ~5 % en 40 s) y 0,9 si se mueve (entera, la
// advección cerca del cuerpo copiaba humo: +5–12 %). Medido con tools/probe_smoke_mass.gd.
float body_keep(ivec3 q) { return dot(vel_cur(q).xyz, vel_cur(q).xyz) > 0.0625 ? 0.9 : 1.0; }
vec4 sca_near(ivec3 q, vec4 fallback) { return is_solid(q) ? fallback * 0.9 : (is_body(q) ? fallback * body_keep(q) : sca_at(q)); }
vec4 tint_near(ivec3 q, vec4 fallback) {
	return is_solid(q) ? fallback * 0.9 : (is_body(q) ? fallback * body_keep(q) : (inside(q) ? tint_cur(q) : vec4(0.0)));
}

vec4 sample_vel(vec3 x) {
	x -= 0.5;
	ivec3 i = ivec3(floor(x));
	vec3 f = x - vec3(i);
	vec4 c00 = mix(vel_at(i), vel_at(i + ivec3(1, 0, 0)), f.x);
	vec4 c10 = mix(vel_at(i + ivec3(0, 1, 0)), vel_at(i + ivec3(1, 1, 0)), f.x);
	vec4 c01 = mix(vel_at(i + ivec3(0, 0, 1)), vel_at(i + ivec3(1, 0, 1)), f.x);
	vec4 c11 = mix(vel_at(i + ivec3(0, 1, 1)), vel_at(i + ivec3(1, 1, 1)), f.x);
	return mix(mix(c00, c10, f.y), mix(c01, c11, f.y), f.z);
}

// JUG-218: igual, pero una celda sólida vale lo mismo que la que se calcula (el suelo no frena): para el humo
// blanco, que va pegado al suelo; con el suelo a 0 m/s, lo que subía arrastraba la capa de abajo hacia
// atrás y la pluma se apilaba junto al bote.
vec4 vel_near(ivec3 q, vec4 fb) { return is_solid(q) ? fb : vel_at(q); }
vec4 sample_vel_slip(vec3 x, vec4 fb) {
	x -= 0.5;
	ivec3 i = ivec3(floor(x));
	vec3 f = x - vec3(i);
	vec4 c00 = mix(vel_near(i, fb), vel_near(i + ivec3(1, 0, 0), fb), f.x);
	vec4 c10 = mix(vel_near(i + ivec3(0, 1, 0), fb), vel_near(i + ivec3(1, 1, 0), fb), f.x);
	vec4 c01 = mix(vel_near(i + ivec3(0, 0, 1), fb), vel_near(i + ivec3(1, 0, 1), fb), f.x);
	vec4 c11 = mix(vel_near(i + ivec3(0, 1, 1), fb), vel_near(i + ivec3(1, 1, 1), fb), f.x);
	return mix(mix(c00, c10, f.y), mix(c01, c11, f.y), f.z);
}

vec4 sample_sca(vec3 x, vec4 fb) {
	x -= 0.5;
	ivec3 i = ivec3(floor(x));
	vec3 f = x - vec3(i);
	vec4 c00 = mix(sca_near(i, fb), sca_near(i + ivec3(1, 0, 0), fb), f.x);
	vec4 c10 = mix(sca_near(i + ivec3(0, 1, 0), fb), sca_near(i + ivec3(1, 1, 0), fb), f.x);
	vec4 c01 = mix(sca_near(i + ivec3(0, 0, 1), fb), sca_near(i + ivec3(1, 0, 1), fb), f.x);
	vec4 c11 = mix(sca_near(i + ivec3(0, 1, 1), fb), sca_near(i + ivec3(1, 1, 1), fb), f.x);
	return mix(mix(c00, c10, f.y), mix(c01, c11, f.y), f.z);
}

// JUG-326: calor de una celda, 0 en lo sólido, los cuerpos y fuera de la rejilla.
float heat_at(ivec3 q) { return !inside(q) || is_solid(q) || is_body(q) ? 0.0 : sca_cur(q).g; }

vec4 sample_tint(vec3 x, vec4 fb) {
	x -= 0.5;
	ivec3 i = ivec3(floor(x));
	vec3 f = x - vec3(i);
	vec4 c00 = mix(tint_near(i, fb), tint_near(i + ivec3(1, 0, 0), fb), f.x);
	vec4 c10 = mix(tint_near(i + ivec3(0, 1, 0), fb), tint_near(i + ivec3(1, 1, 0), fb), f.x);
	vec4 c01 = mix(tint_near(i + ivec3(0, 0, 1), fb), tint_near(i + ivec3(1, 0, 1), fb), f.x);
	vec4 c11 = mix(tint_near(i + ivec3(0, 1, 1), fb), tint_near(i + ivec3(1, 1, 1), fb), f.x);
	return mix(mix(c00, c10, f.y), mix(c01, c11, f.y), f.z);
}

// Celda de 0,25 m de SolidField: búfer de trozos de 16³ bytes (x más rápido, luego z, luego y).
bool chunk_solid(ivec3 q) {
	ivec3 nchunks = ivec3(pc.parity.w, int(pc.d.z), int(pc.d.w));
	ivec3 ck = q / 16;
	if (any(lessThan(q, ivec3(0))) || any(greaterThanEqual(ck, nchunks))) {
		return false;
	}
	ivec3 l = q - ck * 16;
	uint chunk_index = uint((ck.z * nchunks.y + ck.y) * nchunks.x + ck.x);
	uint byte_index = chunk_index * 4096u + uint((l.y * 16 + l.z) * 16 + l.x);
	uint word = chunks.bytes[byte_index >> 2u];
	return ((word >> ((byte_index & 3u) * 8u)) & 0xffu) != 0u;
}

// Presión de la vecina: en lo sólido, la propia (sin flujo a través); fuera de la rejilla, 0 (abierto).
float prs_side(ivec3 p, ivec3 o, float center) {
	ivec3 q = p + o;
	if (!inside(q)) return 0.0;
	if (is_solid(q) || is_body(q)) return center;
	return prs_cur(q);
}

// Velocidad de la vecina para la divergencia: en lo sólido, 0.
vec3 vel_side(ivec3 q) {
	if (!inside(q)) return wind();
	if (is_body(q)) return vel_cur(q).xyz;  // JUG-222: pared que se mueve
	if (is_solid(q)) return vec3(0.0);
	return vel_cur(q).xyz;
}

void main() {
	ivec3 p = ivec3(gl_GlobalInvocationID);
	if (!inside(p)) return;
	int mode = pc.dims_mode.w;
	float dt = pc.d.x;
	float h = pc.d.y;

	if (mode == MODE_CLEAR) {
		// JUG-218: a.x = 1: el aire empieza con el viento (volumen de un bote de humo).
		vec4 still = vec4(pc.a.x > 0.5 ? wind() : vec3(0.0), 0.0);
		imageStore(vel_a, p, still);
		imageStore(vel_b, p, still);
		imageStore(sca_a, p, vec4(0.0));
		imageStore(sca_b, p, vec4(0.0));
		imageStore(prs_a, p, vec4(0.0));
		imageStore(prs_b, p, vec4(0.0));
		imageStore(tint_a, p, vec4(0.0));
		imageStore(tint_b, p, vec4(0.0));
		return;
	}

	if (mode == MODE_SOLID) {
		// Celda del fluido de h m: k³ muestras repartidas dentro de ella sobre las celdas de 0,25 m de
		// SolidField (k = h / 0,25 redondeado hacia arriba); sólida si la mitad o más lo son. Con h = 0,5 son
		// justo sus 8 celdas; JUG-136: con h que no es múltiplo de 0,25 (0,375) también sirve.
		int k = int(ceil(h / 0.25 - 0.001));
		int count = 0;
		for (int z = 0; z < k; z++)
			for (int y = 0; y < k; y++)
				for (int x = 0; x < k; x++) {
					vec3 m = (vec3(p) + (vec3(x, y, z) + 0.5) / float(k)) * h;
					if (chunk_solid(ivec3(floor(m / 0.25)))) count++;
				}
		imageStore(solid_tex, p, vec4(count * 2 >= k * k * k ? 1.0 : 0.0));
		return;
	}

	if (mode == MODE_BODY) {
		if (is_solid(p)) return;
		vec3 here = vec3(p) + 0.5;
		bool was_body = is_body(p);
		int first = int(pc.a.x);
		int count = int(pc.a.y);
		for (int i = first; i < first + count; i++) {
			vec4 ra = injects.rec[i * 4];
			vec3 rb = injects.rec[i * 4 + 1].xyz;
			vec3 seg = rb - ra.xyz;
			float t = clamp(dot(here - ra.xyz, seg) / max(dot(seg, seg), 1e-4), 0.0, 1.0);
			// JUG-223: con histéresis: entra a `radio` y sale recién pasado `radio + BODY_HOLD_CELLS`. Si no, las
			// celdas del borde entraban y salían de un paso a otro (movimientos de menos de una celda) y en cada
			// vuelta la advección copiaba el humo amontonado al lado y el empuje lo devolvía: se multiplicaba.
			float reach = ra.w + (was_body ? BODY_HOLD_CELLS : 0.0);
			if (length(here - (ra.xyz + seg * t)) <= reach) {
				// JUG-223: recién ocupada (con humo todavía) o ya era del cuerpo.
				imageStore(solid_tex, p, vec4(was_body ? BODY_MARK : BODY_NEW_MARK));
				// La velocidad del cuerpo, y la estela marcada (v.w) para cuando salga.
				// JUG-223: quieto no deja estela (si no, alrededor de un vehículo parado el humo dejaba de ir con
				// el viento y se arremolinaba sin motivo).
				vec3 body_v = injects.rec[i * 4 + 2].xyz;
				vel_here(p, vec4(body_v, dot(body_v, body_v) > 1e-4 ? 1.0 : 0.0));
				return;
			}
		}
		// Ya no hay cuerpo: vuelve a ser aire y se queda con la velocidad que traía (la estela).
		if (was_body) imageStore(solid_tex, p, vec4(0.0));
		return;
	}

	if (mode == MODE_BODY_PUSH) {
		// JUG-223: cada celda libre junta su parte del humo de las celdas recién ocupadas de al lado (3×3×3): el
		// de cada una se reparte por igual entre sus vecinas libres. Así se conserva (ADVECT_SCA después vacía
		// las celdas del cuerpo).
		if (!is_free(p)) return;
		vec4 add_s = vec4(0.0);
		vec4 add_t = vec4(0.0);
		float top = 0.0;
		bool any = false;
		for (int z = -1; z <= 1; z++)
			for (int y = -1; y <= 1; y++)
				for (int x = -1; x <= 1; x++) {
					ivec3 n = p + ivec3(x, y, z);
					if (!is_new_body(n)) continue;
					vec4 ns = sca_cur(n);
					if (ns.r + ns.a + ns.b < 1e-5) continue;
					top = max(top, ns.r + ns.a + ns.b);
					int free_count = 0;
					for (int k = 0; k < 27; k++) {
						if (is_free(n + ivec3(k % 3 - 1, (k / 3) % 3 - 1, k / 9 - 1))) free_count++;
					}
					float share = 1.0 / float(max(free_count, 1));
					// La temperatura no se suma (es un máximo), solo se lleva.
					add_s += vec4(ns.r, 0.0, ns.b, ns.a) * share;
					add_s.g = max(add_s.g, ns.g);
					add_t += tint_cur(n) * share;
					any = true;
				}
		if (!any) return;
		vec4 s = sca_cur(p);
		// Sin pasar de lo más denso que había alrededor: si no, delante del cuerpo se juntaba todo lo barrido en
		// una capa finísima, y con eso cualquier error de la advección cerca del cuerpo multiplicaba el humo.
		float cap = max(s.r + s.a + s.b, top);
		float total = s.r + s.a + s.b + add_s.r + add_s.a + add_s.b;
		if (total > cap && total > 1e-5) {
			float keep = max(cap - (s.r + s.a + s.b), 0.0) / max(add_s.r + add_s.a + add_s.b, 1e-5);
			add_s.rba *= keep;
			add_t *= keep;
		}
		s.rba += add_s.rba;
		s.g = max(s.g, add_s.g);
		sca_here(p, s);
		tint_here(p, tint_cur(p) + add_t);
		return;
	}

	if (mode == MODE_INJECT) {
		// a.xyz centro (celdas), a.w radio (celdas); b: humo, temperatura, rapidez hacia fuera (m/s), polvo;
		// b.z < 0: velocidad fija c.xyz en vez de hacia fuera (chorros y polvo al ras).
		vec3 center = pc.a.xyz;
		float radius = pc.a.w;
		vec3 off = vec3(p) + 0.5 - center;
		float r = length(off);
		if (r > radius || is_solid(p)) return;
		float w = 1.0 - smoothstep(radius * 0.55, radius, r);
		vec4 s = sca_cur(p);
		s.r += pc.b.x * w;
		s.g = max(s.g, pc.b.y * w);
		s.b += pc.b.w * w;
		s.a += pc.c.w * w;
		sca_here(p, s);
		vec4 v = vel_cur(p);
		vec3 push = pc.b.z > 0.0 ? normalize(off + vec3(0.0, 0.001, 0.0)) * pc.b.z * (r / radius) : vec3(0.0);
		if (pc.b.z < 0.0) push = pc.c.xyz;  // chorro: velocidad dada
		v.xyz = mix(v.xyz, push, w);
		vel_here(p, v);
		return;
	}

	if (mode == MODE_INJECT_BATCH) {
		// a.x: primera inyección, a.y: cuántas. Igual que MODE_INJECT aplicada una tras otra.
		// JUG-136: cuatro vec4 por inyección; el cuarto, el color del polvo.
		if (is_solid(p)) return;
		vec3 here = vec3(p) + 0.5;
		vec4 s = sca_cur(p);
		vec4 v = vel_cur(p);
		vec4 t = tint_cur(p);
		bool touched = false;
		int first = int(pc.a.x);
		int count = int(pc.a.y);
		for (int i = first; i < first + count; i++) {
			vec4 ia = injects.rec[i * 4];
			vec3 off = here - ia.xyz;
			float r = length(off);
			if (r > ia.w) continue;
			vec4 ib = injects.rec[i * 4 + 1];
			vec4 ic = injects.rec[i * 4 + 2];
			// JUG-288: anillos de bocanadas hacia el centro (SmokeFluid._step_returns): la única que puede tocar esta celda.
			if (ib.z < -2.5) {
				float dist = length(off.xz) * h;
				float k = max(floor((dist - 2.5) / ic.z + 0.5), 0.0);
				float rk = 2.5 + k * ic.z;
				float reach = ia.w * h - 0.7;
				if (rk >= reach) continue;
				float blobs = clamp(floor(6.2831853 * rk / 1.6 + 0.5), 8.0, 60.0);
				float gap = 6.2831853 / blobs;
				float turn = fract(ic.y + k * 0.618034) * 6.2831853;
				float yaw = turn + floor((atan(off.z, off.x) - turn) / gap + 0.5) * gap;
				vec3 out_dir = vec3(cos(yaw), 0.0, sin(yaw));
				float far = length(off * h - out_dir * rk);
				if (far > 0.7) continue;
				float speed = ic.x * (1.0 - smoothstep(reach * 0.5, reach, rk));
				float wr = 1.0 - smoothstep(0.7 * 0.55, 0.7, far);
				v.xyz = mix(v.xyz, vec3(0.0, speed * 0.15, 0.0) - out_dir * speed, wr);
				v.w = max(v.w, wr);
				touched = true;
				continue;
			}
			float w = 1.0 - smoothstep(ia.w * 0.55, ia.w, r);
			// JUG-222: empuje sin humo (boca de cañón): marca la estela en v.w (remolinos que duran).
			bool pure_push = ib.x == 0.0 && ib.w == 0.0 && ic.w == 0.0 && ib.y == 0.0;
			s.r += ib.x * w;
			s.g = max(s.g, ib.y * w);
			s.b += ib.w * w;
			vec4 id = injects.rec[i * 4 + 3];
			t.rgb += id.rgb * (ib.w * w);
			t.a += id.a * ib.x * w;
			s.a += ic.w * w;
			vec3 push = ib.z > 0.0 ? normalize(off + vec3(0.0, 0.001, 0.0)) * ib.z * (r / ia.w) : ic.xyz;
			v.xyz = mix(v.xyz, push, w);
			if (pure_push) v.w = max(v.w, w);
			touched = true;
		}
		if (touched) {
			sca_here(p, s);
			vel_here(p, v);
			tint_here(p, t);
		}
		return;
	}

	if (mode == MODE_ADVECT_VEL) {
		// a.x flotación por grado, a.y peso del humo, a.z peso del polvo, a.w frenado hacia el viento (1/s).
		if (is_solid(p)) { vel_next(p, vec4(0.0)); return; }
		vec4 own_v = vel_cur(p);
		if (is_body(p)) { vel_next(p, own_v); return; }
		vec3 v0 = own_v.xyz;
		vec3 back = vec3(p) + 0.5 - v0 * dt / h;
		vec4 s = sca_cur(p);
		vec4 moved = (s.r > 0.002 && white_of(p, s.r) > 0.1) ? sample_vel_slip(back, own_v) : sample_vel(back);
		vec3 v = moved.xyz;
		// JUG-222: estela de un cuerpo o de la boca de un cañón (v.w, 0–1): viaja con el aire y se apaga en
		// unos WAKE_SECONDS; mientras dura, el viento casi no la endereza (el humo queda apartado y arrastrado).
		float wake = clamp(moved.w, 0.0, 1.0) * exp(-dt / WAKE_SECONDS);
		// JUG-139: cuánto pesa lo blanco en la celda (por la cantidad, no solo la proporción). El humo de
		// granada casi no pesa: no corre por el suelo como una mancha que se desparrama, se apila.
		// JUG-141: `white_here` es el núcleo espeso de humo de granada; `tail`, su parte fina del final.
		float white_part = white_of(p, s.r);
		float white_here = white_part * smoothstep(0.06, 0.3, s.r);
		float tail = white_part * (1.0 - smoothstep(0.02, 0.2, s.r)) * step(0.002, s.r);
		v.y += (min(s.g, 1.0) * pc.a.x - (s.r * (1.0 - WHITE_WEIGHTLESS * white_here) + s.a) * pc.a.y - s.b * pc.a.z) * dt;
		// JUG-218: lo blanco sigue al viento solo en planta (si no, su frenado le quitaba la subida en cuña).
		float steer_y = v.y;
		v = mix(v, wind() * mix(1.0, WHITE_DRIFT, white_here), 1.0 - exp(-(pc.a.w + WHITE_STEER * white_here) * (1.0 - WAKE_CALM * wake) * dt));
		v.y = mix(steer_y, wind().y, 1.0 - exp(-pc.a.w * dt));
		// Turbulencia del aire libre (b.x tiempo, b.y fuerza en m/s²): remolinos grandes y lentos que
		// siguen ondulando la nube cuando ya se enfrió; más débil junto al suelo.
		vec3 x = (vec3(p) + 0.5) * h;
		float t = pc.b.x;
		vec3 gust = vec3(sin(x.y * 0.31 + t * 0.53) + sin(x.z * 0.17 - t * 0.29),
			sin(x.x * 0.23 + t * 0.41) * 0.6 + sin(x.z * 0.37 + t * 0.61) * 0.4,
			sin(x.x * 0.29 - t * 0.47) + sin(x.y * 0.19 + t * 0.37));
		// JUG-218: lejos del bote las ráfagas mueven también lo espeso (la cola se desvía y serpentea).
		vec2 src = white_part > 0.0 ? nearest_source(vec3(p) + 0.5, h) : vec2(1e9, 0.0);
		float far = smoothstep(WHITE_TAIL_FROM_M, WHITE_TAIL_FULL_M, src.x);
		v += gust * pc.b.y * mix(1.0, mix(WHITE_GUST, WHITE_TAIL_GUST_FAR, far), white_here) * (1.0 + WHITE_TAIL_GUST * tail) * dt;
		// JUG-140: el humo denso no sube: se frena lo que sube y lo tira apenas hacia el suelo (queda en capa).
		// JUG-218: eso junto al bote; viento abajo, al diluirse, sube despacio en cuña (más arriba que abajo).
		float near = 1.0 - smoothstep(WHITE_CURL_NEAR_M, WHITE_CURL_FAR_M, src.x);
		vec3 swirl = vec3(sin(x.y * 2.1 + t * 1.7) + sin(x.z * 1.7 - t * 1.3),
			sin(x.x * 1.9 + t * 1.5) * 0.6 + sin(x.z * 2.6 - t * 1.2) * 0.4,
			sin(x.x * 2.3 - t * 1.9) + sin(x.y * 1.6 + t * 1.1));
		v += swirl * WHITE_SWIRL * near * white_part * dt;
		float down = smoothstep(WHITE_LIFT_FROM_M, WHITE_LIFT_FULL_M, src.x);
		float column = smoothstep(1.0, WHITE_COLUMN_M, src.x);
		if (v.y > 0.0) v.y *= exp(-WHITE_RISE_DAMP * white_here * (1.0 - 0.85 * down) * column * dt);
		v.y -= WHITE_SINK * white_here * (1.0 - down) * dt;
		float rise_k = white_part * down * (1.0 - smoothstep(28.0, 40.0, src.x)) * (1.0 - 0.6 * smoothstep(0.4, 2.0, s.r));
		float rise_to = WHITE_RISE_SPEED * (0.35 + 0.65 * smoothstep(0.5, 4.0, src.y)) * (1.0 - smoothstep(WHITE_TOP_M - 3.0, WHITE_TOP_M, src.y));
		v.y = mix(v.y, max(v.y, rise_to), 1.0 - exp(-WHITE_RISE_RATE * rise_k * dt));
		vel_next(p, vec4(v, wake));
		return;
	}

	if (mode == MODE_CURL) {
		vec3 l = vel_at(p - ivec3(1, 0, 0)).xyz, r = vel_at(p + ivec3(1, 0, 0)).xyz;
		vec3 dn = vel_at(p - ivec3(0, 1, 0)).xyz, up = vel_at(p + ivec3(0, 1, 0)).xyz;
		vec3 bk = vel_at(p - ivec3(0, 0, 1)).xyz, fw = vel_at(p + ivec3(0, 0, 1)).xyz;
		vec3 w = vec3((up.z - dn.z) - (fw.y - bk.y), (fw.x - bk.x) - (r.z - l.z), (r.y - l.y) - (up.x - dn.x)) / (2.0 * h);
		imageStore(curl_tex, p, vec4(w, length(w)));
		return;
	}

	if (mode == MODE_VORTICITY) {
		// a.x: épsilon del confinamiento (devuelve los remolinos que borra la advección).
		vec4 v = vel_cur(p);
		if (is_solid(p)) { vel_next(p, vec4(0.0)); return; }
		if (is_body(p)) { vel_next(p, v); return; }
		ivec3 lo = max(p - 1, ivec3(0));
		ivec3 hi = min(p + 1, dims() - 1);
		vec3 grad = vec3(
			imageLoad(curl_tex, ivec3(hi.x, p.y, p.z)).w - imageLoad(curl_tex, ivec3(lo.x, p.y, p.z)).w,
			imageLoad(curl_tex, ivec3(p.x, hi.y, p.z)).w - imageLoad(curl_tex, ivec3(p.x, lo.y, p.z)).w,
			imageLoad(curl_tex, ivec3(p.x, p.y, hi.z)).w - imageLoad(curl_tex, ivec3(p.x, p.y, lo.z)).w);
		float gl = length(grad);
		if (gl > 1e-5) {
			vec3 n = grad / gl;
			vec3 w = imageLoad(curl_tex, p).xyz;
			// JUG-140: el humo denso casi no arma remolinos (que lo levantan).
			float sr = sca_cur(p).r;
			float white_here = white_of(p, sr) * smoothstep(0.06, 0.3, sr);
			float reach = pc.e.w > 0.5 ? nearest_source(vec3(p) + 0.5, h).x : 1e9;
			float near = 1.0 - smoothstep(WHITE_CURL_NEAR_M, WHITE_CURL_FAR_M, reach);
			float white_k = mix(WHITE_VORTICITY, WHITE_VORTICITY_NEAR, near);
			// JUG-222: en la estela, más remolinos (el humo arrastrado se enrosca).
			white_k = mix(white_k, max(white_k, WAKE_VORTICITY), clamp(v.w, 0.0, 1.0));
			v.xyz += pc.a.x * mix(1.0, white_k, white_here) * h * cross(n, w) * dt;
		}
		vel_next(p, v);
		return;
	}

	if (mode == MODE_DIVERGENCE) {
		float dv = (vel_side(p + ivec3(1, 0, 0)).x - vel_side(p - ivec3(1, 0, 0)).x
			+ vel_side(p + ivec3(0, 1, 0)).y - vel_side(p - ivec3(0, 1, 0)).y
			+ vel_side(p + ivec3(0, 0, 1)).z - vel_side(p - ivec3(0, 0, 1)).z) / (2.0 * h);
		bool wall = is_solid(p) || is_body(p);
		imageStore(div_tex, p, vec4(wall ? 0.0 : dv));
		// JUG-288: qué vecinas tienen presión (un bit cada una) y cuántas no son pared, para no volver a leer lo
		// sólido en cada pasada de presión. En curl_tex, que ya se usó (los remolinos van antes).
		int open = 0;
		int count = 0;
		if (!wall) {
			for (int k = 0; k < 6; k++) {
				ivec3 q = p + SIDES[k];
				if (!inside(q)) { count++; continue; }
				if (imageLoad(solid_tex, q).r > 0.25) continue;
				open |= 1 << k;
				count++;
			}
		}
		imageStore(curl_tex, p, vec4(float(open), float(count), 0.0, 0.0));
		return;
	}

	if (mode == MODE_PRESSURE) {
		// JUG-288 (D550): rojo y negro con sobrerrelajación (SOR): cada pasada resuelve en el lugar la mitad de las
		// celdas (a.x: color) con sus vecinas del otro color ya al día. Llega al mismo equilibrio que 32 vueltas de
		// Jacobi con cuatro veces menos trabajo. a.y: sobrerrelajación.
		ivec3 q = ivec3(p.x * 2 + ((p.y + p.z + int(pc.a.x)) & 1), p.y, p.z);
		vec4 near = imageLoad(curl_tex, q);
		if (near.y < 0.5) { imageStore(prs_a, q, vec4(0.0)); return; }
		int open = int(near.x + 0.5);
		float sum = 0.0;
		for (int k = 0; k < 6; k++) if ((open & (1 << k)) != 0) sum += imageLoad(prs_a, q + SIDES[k]).r;
		float old = imageLoad(prs_a, q).r;
		imageStore(prs_a, q, vec4(mix(old, (sum - imageLoad(div_tex, q).r * h * h) / near.y, pc.a.y)));
		return;
	}

	if (mode == MODE_PROJECT) {
		if (is_solid(p)) { vel_next(p, vec4(0.0)); return; }
		if (is_body(p)) { vel_next(p, vel_cur(p)); return; }
		float c = prs_cur(p);
		vec3 g = vec3(prs_side(p, ivec3(1, 0, 0), c) - prs_side(p, ivec3(-1, 0, 0), c),
			prs_side(p, ivec3(0, 1, 0), c) - prs_side(p, ivec3(0, -1, 0), c),
			prs_side(p, ivec3(0, 0, 1), c) - prs_side(p, ivec3(0, 0, -1), c)) / (2.0 * h);
		vec4 before = vel_cur(p);
		vec3 v = before.xyz - g;
		// Sin entrar en lo sólido: se anula la componente que va hacia una vecina sólida.
		if (is_solid(p + ivec3(1, 0, 0))) v.x = min(v.x, 0.0);
		if (is_solid(p - ivec3(1, 0, 0))) v.x = max(v.x, 0.0);
		if (is_solid(p + ivec3(0, 1, 0))) v.y = min(v.y, 0.0);
		if (is_solid(p - ivec3(0, 1, 0))) v.y = max(v.y, 0.0);
		if (is_solid(p + ivec3(0, 0, 1))) v.z = min(v.z, 0.0);
		if (is_solid(p - ivec3(0, 0, 1))) v.z = max(v.z, 0.0);
		// JUG-222: contra un cuerpo, no entrar en él más rápido de lo que se mueve.
		if (is_body(p + ivec3(1, 0, 0))) v.x = min(v.x, vel_cur(p + ivec3(1, 0, 0)).x);
		if (is_body(p - ivec3(1, 0, 0))) v.x = max(v.x, vel_cur(p - ivec3(1, 0, 0)).x);
		if (is_body(p + ivec3(0, 1, 0))) v.y = min(v.y, vel_cur(p + ivec3(0, 1, 0)).y);
		if (is_body(p - ivec3(0, 1, 0))) v.y = max(v.y, vel_cur(p - ivec3(0, 1, 0)).y);
		if (is_body(p + ivec3(0, 0, 1))) v.z = min(v.z, vel_cur(p + ivec3(0, 0, 1)).z);
		if (is_body(p - ivec3(0, 0, 1))) v.z = max(v.z, vel_cur(p - ivec3(0, 0, 1)).z);
		vel_next(p, vec4(v, before.w));
		return;
	}

	if (mode == MODE_LIGHT) {
		// a.xyz: dirección hacia el sol; b: extinción del humo claro, hollín y polvo (por m).
		// JUG-131 (D325): toda la columna hacia el sol hasta salir de la rejilla (antes, solo 4,4 m): el humo
		// hace sombra al humo que tiene detrás, y la misma luz sirve para la sombra en el suelo. Muestras
		// cada 1,25 m, la primera desplazada media celda para no contar la propia.
		vec3 here = vec3(p) + 0.5;
		vec3 ext = pc.b.xyz;
		float depth = 0.0;
		const float LIGHT_STEP_M = 1.25;
		for (int k = 0; k < 48; k++) {
			vec3 q = here + pc.a.xyz * ((0.5 + LIGHT_STEP_M * float(k)) / h);
			ivec3 qi = ivec3(floor(q));
			if (!inside(qi)) break;
			vec4 g = sca_cur(qi);
			// JUG-139: el humo blanco tapa más.
			float extra_white = g.r > 0.001 ? tint_cur(qi).a * ext.x * (WHITE_EXTINCTION - 1.0) : 0.0;
			depth += (g.r * ext.x + g.a * ext.y + g.b * ext.z + extra_white) * LIGHT_STEP_M;
			if (depth > 8.0) break;
		}
		// JUG-218: luz del cielo tapada por lo que hay encima (a 1, 2,5, 4,5 y 7 m; el humo blanco tapa más):
		// lo de abajo y de adentro de la nube queda oscuro (autosombreado de las fotos). Antes, solo a 1,6 m.
		float sky_depth = 0.0;
		const float SKY_AT[4] = float[](1.0, 2.5, 4.5, 7.0);
		const float SKY_LEN[4] = float[](1.2, 1.5, 2.0, 2.5);
		for (int k = 0; k < 4; k++) {
			vec3 q = here + vec3(0.0, SKY_AT[k] / h, 0.0);
			ivec3 qi = ivec3(floor(q));
			if (!inside(qi)) break;
			vec4 g = sca_cur(qi);
			float extra_white = g.r > 0.001 ? tint_cur(qi).a * ext.x * (WHITE_EXTINCTION - 1.0) : 0.0;
			sky_depth += (g.r * ext.x + g.a * ext.y + g.b * ext.z + extra_white) * SKY_LEN[k];
		}
		float sky = exp(-sky_depth * 0.7);
		// Resplandor del fuego: el fuego de la celda y de las vecinas a 1 y 2 m (temperatura por encima de 1).
		float glow = max(sca_cur(p).g - 1.0, 0.0);
		const vec3 dirs[6] = vec3[](vec3(1, 0, 0), vec3(-1, 0, 0), vec3(0, 1, 0), vec3(0, -1, 0), vec3(0, 0, 1), vec3(0, 0, -1));
		// JUG-326 (D640): una lectura por vecina (caen en el centro de su celda; interpolar leía ocho y daba lo mismo), y solo
		// si en el volumen queda fuego (e.y). Era casi la mitad de lo que costaba un paso.
		for (int k = 0; k < 6 && pc.e.y > 0.5; k++) {
			glow += max(heat_at(ivec3(floor(here + dirs[k] * (1.0 / h)))) - 1.0, 0.0) * 0.6;
			glow += max(heat_at(ivec3(floor(here + dirs[k] * (2.0 / h)))) - 1.0, 0.0) * 0.3;
		}
		// JUG-317: b.w fuegos, desde el lugar a.w del búfer: rec[0] = punto y alcance (celdas), rec[1] = fuerza y media
		// distancia (m). El humo del medio la tapa menos que al sol (FIRE_THROUGH): dentro de la nube la luz rebota.
		float through = 0.0;
		const float FIRE_THROUGH = 0.07;
		const int FIRE_STEPS = 6;
		for (int k = 0; k < int(pc.b.w); k++) {
			int at = (int(pc.a.w) + k) * 4;
			vec4 fire = injects.rec[at];
			vec4 power = injects.rec[at + 1];
			vec3 away = fire.xyz - here;
			float cells = length(away);
			if (cells >= fire.w) continue;
			float left = 1.0 - (cells / fire.w) * (cells / fire.w);
			float m = cells * h;
			float bright = power.x * left * left / (1.0 + (m * m) / (power.y * power.y));
			if (bright < 0.004) continue;
			float block = 0.0;
			float len = m / float(FIRE_STEPS);
			for (int s = 0; s < FIRE_STEPS; s++) {
				ivec3 qi = ivec3(floor(here + away * ((float(s) + 0.5) / float(FIRE_STEPS))));
				if (!inside(qi)) continue;
				vec4 g = sca_cur(qi);
				block += (g.r * ext.x + g.a * ext.y + g.b * ext.z) * len;
			}
			through += bright * exp(-block * FIRE_THROUGH);
		}
		imageStore(light_tex, p, vec4(exp(-depth * 0.9), sky, glow / 3.0, through));
		return;
	}

	if (mode == MODE_ADVECT_SCA) {
		// a.x enfriamiento (s), a.y vida del humo (s), a.z caída del polvo (m/s), a.w vida del polvo (s).
		if (is_solid(p) || is_body(p)) { sca_next(p, vec4(0.0)); tint_next(p, vec4(0.0)); return; }
		vec3 v = vel_cur(p).xyz;
		vec3 here = vec3(p) + 0.5;
		vec4 own = sca_cur(p);
		vec4 s = sample_sca(here - v * dt / h, own);
		vec3 dust_back = here - (v - vec3(0.0, pc.a.z, 0.0)) * dt / h;
		float dust = sample_sca(dust_back, own).b;
		// JUG-136: el color viaja con el polvo (mismo recorrido); se guarda otra vez escalado al polvo nuevo.
		// JUG-326: el color solo se lee donde hay polvo o humo (casi toda la rejilla es aire).
		vec4 own_t = dust > 1e-4 || s.r > 1e-4 ? tint_cur(p) : vec4(0.0);
		vec3 dust_rgb = dust > 1e-4 ? clamp(sample_tint(dust_back, own_t).rgb / dust, 0.0, 1.0) : vec3(0.0);
		// JUG-138: la parte blanca del humo viaja con el humo (su recorrido, sin caída).
		float white = s.r > 1e-4 ? clamp(sample_tint(here - v * dt / h, own_t).a / s.r, 0.0, 1.0) : 0.0;
		// JUG-218: la pluma de humo blanco se engrosa hacia arriba al alejarse del bote (mezcla turbulenta:
		// difusión vertical que crece de 0 junto al bote a WHITE_DIFFUSE m²/s a WHITE_LIFT_FULL_M): cuña baja
		// cerca del bote y más alta viento abajo; el suelo refleja (no se pierde humo en él).
		vec2 source_here = pc.e.w > 0.5 ? nearest_source(here, h) : vec2(1e9, 0.0);
		float reach_here = source_here.x;
		float white_own = white_of(p, own.r);
		if (white_own > 0.05 && reach_here < WHITE_REACH_M) {
			// Hasta WHITE_TOP_M de alto (la pluma del dibujo no pasa de ~9 m).
			float k = WHITE_DIFFUSE * smoothstep(2.0, WHITE_LIFT_FULL_M, reach_here)
				* (1.0 - smoothstep(WHITE_TOP_M - 3.0, WHITE_TOP_M, source_here.y)) * dt / (h * h);
			ivec3 above = p + ivec3(0, 1, 0);
			ivec3 below = p - ivec3(0, 1, 0);
			// JUG-223: un cuerpo refleja igual que el suelo (si no, el humo se difundía adentro y se borraba).
			float up_r = !inside(above) ? 0.0 : (is_solid(above) || is_body(above) ? own.r : sca_cur(above).r);
			float dn_r = (!inside(below) || is_solid(below) || is_body(below)) ? own.r : sca_cur(below).r;
			float gained = k * (up_r + dn_r - 2.0 * own.r) * white_own;
			s.r = max(s.r + gained, 0.0);
		}
		// El polvo que cae no entra en el suelo: se posa y se apaga deprisa (ya es tierra en el suelo).
		// JUG-263: DUST_SETTLE_SECONDS (antes 1,2 s): la lámina baja de la onda vive en esa capa y se borraba primero por
		// fuera (fina) que por dentro (alta y espesa): la nube parecía encogerse hacia la explosión.
		if (is_solid(p - ivec3(0, 1, 0))) dust = max(dust, s.b) * exp(-dt / DUST_SETTLE_SECONDS);
		// Cerca del borde de la rejilla se diluye más deprisa: así se pierde de a poco en el aire en vez de
		// cortarse contra una pared invisible (el borde es abierto, pero fuera ya no se simula).
		vec3 dims_f = vec3(dims());
		// Solo los lados y el techo: abajo está el suelo.
		vec3 to_edge = min(here, dims_f - here);
		float edge_cells = min(min(to_edge.x, to_edge.z), dims_f.y - here.y);
		float edge_fade = 1.0 - smoothstep(0.0, 10.0, edge_cells);
		float extra = edge_fade * 1.2;
		// JUG-127: b.x ritmo extra para lo grueso (b.y desde, b.z pleno). Lo fino no se toca.
		float thick = s.r + s.a + s.b;
		extra += pc.b.x * smoothstep(pc.b.y, pc.b.z, thick);
		// JUG-133 (D327): la neblina casi invisible (menos de 0,03) se va antes en vez de flotar medio minuto.
		// JUG-218: salvo la cola de la pluma de humo blanco (mechones tenues que «se notan en el aire» hasta 40 m).
		float plume_tail = white * step(reach_here, WHITE_REACH_M) * smoothstep(WHITE_REACH_FADE_M, 24.0, reach_here);
		extra += HAZE_RATE * (1.0 - smoothstep(0.01, 0.03, thick)) * (1.0 - 0.85 * plume_tail);
		// JUG-128: temperatura por encima de 1 = fuego; esa parte se apaga en b.w s (décimas), la de debajo
		// se enfría como siempre.
		s.g = s.g > 1.0 ? 1.0 + (s.g - 1.0) * exp(-dt / max(pc.b.w, 0.01)) : s.g * exp(-dt / pc.a.x);
		// JUG-138: c.w ritmo extra (1/s) del humo blanco de granada, cuando ya no sale humo de ningún bote.
		// JUG-139: lo blanco fino se deshace (bordes netos, sin velo).
		float thin_white = WHITE_THIN_RATE * (1.0 - smoothstep(0.01, 0.1, s.r));
		// JUG-140: alcance desde el bote (en planta): de 15 a 20 m se difumina; más allá se va enseguida.
		if (pc.e.w > 0.5) {
			// Desde el bote más cercano (los últimos REACH_SLOTS lugares de las inyecciones).
			float reach = reach_here;
			// JUG-218: lejos del bote lo fino no se borra (la cola deshilachada «se nota en el aire»); se aclara
			// por tramos y más allá de WHITE_REACH_M se va.
			thin_white *= 1.0 - 0.95 * smoothstep(WHITE_REACH_FADE_M, 24.0, reach);
			thin_white += WHITE_RATE_10_20 * smoothstep(WHITE_REACH_FADE_M, 20.0, reach)
				+ WHITE_RATE_20_30 * smoothstep(18.0, 30.0, reach)
				+ WHITE_RATE_30_40 * smoothstep(28.0, 40.0, reach)
				+ 2.0 * smoothstep(40.0, WHITE_REACH_M, reach);
		}
		// JUG-261: e.x ritmo (1/s) al que el hollín pasa a humo gris (0 en un volumen con humo de vehículo): el hollín
		// de una explosión al diluirse se ve gris. Pasa con la misma opacidad (extinción del hollín / la del humo).
		if (pc.e.x > 0.0) {
			float greyed = s.a * (1.0 - exp(-pc.e.x * dt));
			s.a -= greyed;
			s.r += greyed * SOOT_TO_SMOKE;
		}
		s.r *= exp(-dt / pc.a.y - extra * dt - (pc.c.w + thin_white) * white * dt);
		s.a *= exp(-dt / (pc.a.y * 1.3) - extra * dt);
		s.b = dust * exp(-dt / pc.a.w - extra * dt);
		sca_next(p, max(s, vec4(0.0)));
		tint_next(p, vec4(dust_rgb * max(s.b, 0.0), white * max(s.r, 0.0)));
		return;
	}
}

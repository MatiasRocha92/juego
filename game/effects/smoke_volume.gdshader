shader_type spatial;
// JUG-123 (D317): dibujo del fluido de humo por rayos. La caja del volumen se dibuja por sus caras de
// atrás y sin prueba de profundidad; cada píxel recorre el volumen desde la cámara hasta la pared, el
// suelo o la salida de la caja (lo que esté antes, por el búfer de profundidad). En cada muestra:
// extinción por humo y polvo, luz del sol atenuada por la nube que tiene delante (sombra propia), luz
// del cielo, y brillo de fuego donde el gas está muy caliente. `smoke`: r humo claro, g calor, b polvo de
// tierra, a hollín (JUG-124). El polvo varía entre tierra seca clara y tierra húmeda oscura según la zona.
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_mix, shadows_disabled;

#include "res://game/effects/smoke_haze.gdshaderinc"

uniform sampler3D smoke : filter_linear, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// JUG-125 (D319): ruido de valores precalculado (NoiseTexture3D 64³ que se repite, una celda del retículo
// cada 8 texeles). Reemplaza el ruido calculado a mano en cada muestra: mismo tipo de ruido, una lectura de
// textura en vez de ocho azares e interpolaciones.
uniform sampler3D noise_tex : filter_linear, repeat_enable;
// JUG-326: tres ruidos en un color (SmokeFluid._shared_warp): la deformación en una lectura.
uniform sampler3D warp_tex : filter_linear, repeat_enable;
// JUG-326: 0–1, se desvanece antes de apagarse.
uniform float fade = 1.0;
// JUG-326: cuánto se alarga el paso detrás de lo que ya tapa (casi no se ve y costaba lo mismo).
uniform float behind_stretch = 2.0;
// JUG-125: luz precalculada por la simulación (r sol, g cielo).
uniform sampler3D light : filter_linear, repeat_disable;
// JUG-136 (D330): color del polvo de tierra (rgb premultiplicado por el polvo, canal b del humo): el del
// suelo de cada explosión, mezclado por el fluido. Sin color, el de siempre.
// JUG-138 (D332): a = parte blanca del humo claro (granada de humo) premultiplicada por el humo (canal r).
uniform sampler3D tint : filter_linear, repeat_disable;
// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform vec3 volume_size = vec3(32.0, 24.0, 32.0);
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.5);
uniform vec3 sun_color = vec3(1.0, 0.96, 0.9);
uniform vec3 sky_color = vec3(0.55, 0.62, 0.72);
// JUG-316: luz del cielo a esta hora (DayCycle; 1 = de día).
global uniform vec3 day_ambient;
uniform vec3 smoke_albedo = vec3(0.5, 0.48, 0.45);
// JUG-138: humo de la granada de humo (blanco, muy denso).
// JUG-218: gris beige cálido (dibujos/humo-de-frente.jpg, humo-desplegado.webp; antes 0,8/0,8/0,78), con
// sombra propia más oscura: la luz del cielo dentro y debajo de la nube baja hasta white_ambient_min y se
// tiñe del suelo (white_bounce).
uniform vec3 white_smoke_albedo = vec3(0.5, 0.47, 0.41);
uniform float white_ambient_min = 0.1;
uniform vec3 white_bounce = vec3(0.42, 0.37, 0.3);
// JUG-218: dirección del viento (horizontal, unitaria; la pone SmokeFluid) y cuánto se estira el detalle a lo
// largo de ella en el humo fino de la cola (mechones).
uniform vec3 wind_dir = vec3(0.93, 0.0, 0.36);
uniform float streak_stretch = 0.7;
// JUG-139: más espeso que el humo claro (JUG-220: 1,6, antes 2,5: con 2,5 lo espeso era una superficie
// opaca y lisa); cuándo es macizo (densidad × billow_body; JUG-220: 1,2, antes 4: con 4 casi toda la
// nube contaba como maciza y el ruido solo tocaba una cáscara fina) y cuánto se sombrean los huecos.
uniform float white_extinction = 1.6;
uniform float billow_body = 1.2;
uniform float billow_shade = 1.0;
// JUG-220: el humo blanco espeso ya no se dibuja con esferas (se veía «almohada» y «algodón»): rulos de
// ruido turbulento de cuatro tamaños (de ~1,5 m a ~12 cm) con la forma deformada por otro ruido, que comen
// el borde (deshilachado y transparente) y dejan huecos y sombras adentro. `curl_amount`: cuánto se deforma;
// `curl_erode`: cuánto come el borde; `curl_shade`: sombra de los huecos.
uniform float curl_amount = 1.1;
uniform float curl_erode = 0.6;
uniform float curl_shade = 0.55;
// JUG-220: fósforo blanco (1 en el volumen que lo tiene): P4O10, blanco intenso, velo más transparente y
// fibroso (mechones colgando a lo largo de `fiber_dir`) en vez de rulos pesados.
uniform float phosphorus = 0.0;
uniform vec3 phosphorus_albedo = vec3(0.9, 0.9, 0.89);
uniform vec3 fiber_dir = vec3(0.0, 1.0, 0.0);
// JUG-141: densidad (rejilla gruesa) desde la que empiezan los bultos y desde la que son plenos.
uniform float billow_from = 0.05;
uniform float billow_full = 0.15;
// JUG-244: 0,075 → 0,045: el hollín fino se veía gris claro al sol («el humo claro que queda que sea más negro»).
uniform vec3 soot_albedo = vec3(0.045, 0.043, 0.042);
uniform vec3 dust_dry_albedo = vec3(0.34, 0.28, 0.2);
uniform float dust_gamma = 2.2;
uniform float dust_gain = 1.0;
// JUG-136: zonas húmedas: el color del suelo por este factor.
uniform float dust_wet_factor = 0.41;
uniform float smoke_extinction = 1.0;
uniform float soot_extinction = 1.8;
uniform float dust_extinction = 2.2;
// (Las mismas extinciones están en SmokeFluid para precalcular la luz: cambiar las dos.)
// Metros junto a los lados y el techo de la caja donde se desvanece (sin borde duro).
uniform float edge_fade_m = 3.0;
uniform vec3 fire_color = vec3(1.0, 0.32, 0.03);
uniform float fire_strength = 6.0;
uniform float fire_glow = 7.0;
uniform vec3 fire_hot_color = vec3(1.0, 0.66, 0.24);
// JUG-315: 1 en el volumen con un hongo de fuego: las llamas se rompen en manchas, con hollín negro entre medio, y se
// apagan de a pedazos.
uniform float fire_broken = 0.0;
// JUG-317 (el usuario: «no quiero que el humo iluminado desde dentro se vea blanco»): el humo alumbrado por el fuego va de
// rojo oscuro a naranja y su brillo tiene tope, que baja de noche (de noche se ve más, pero nunca llega a amarillo ni blanco).
uniform vec3 ember_dark = vec3(0.5, 0.05, 0.004);
uniform vec3 ember_bright = vec3(1.0, 0.27, 0.025);
uniform float ember_max = 1.1;
uniform float ember_day = 0.18;
// De noche las llamas del hongo, más naranjas (de día el amarillo del centro se pierde en la luz; de noche resaltaba)
uniform vec3 fire_night_tint = vec3(1.0, 0.66, 0.5);
uniform float detail = 0.32;
uniform int max_steps = 96;
// JUG-328: paso mínimo (m) y cuántas veces más largo es el paso en el aire vacío.
uniform float min_step = 0.18;
uniform float empty_stretch = 2.0;
// JUG-260: el polvo y el hollín de las explosiones también en rulos con sombra propia (antes, lisos: «parece líquido,
// no humo»). Desde qué densidad empiezan y son plenos, cuándo es macizo, cuánto come el borde (más ancho y suave que
// en el humo blanco: borde translúcido que se deshace), cuánto varía la densidad adentro y la sombra de los rulos.
uniform float blast_billow = 1.0;
uniform float blast_from = 0.03;
uniform float blast_full = 0.25;
uniform float blast_body = 0.9;
uniform float blast_erode = 0.55;
uniform float blast_vary = 0.85;
uniform float blast_shade = 0.5;
// Paso del rayo en lo denso de las explosiones (parte del paso normal).
uniform float blast_step = 0.4;
// JUG-260: dispersión hacia adelante (Henyey-Greenstein): mirando hacia el sol el borde fino brilla (forro de
// plata) y de espaldas al sol la nube se ve más maciza. `phase_g`: cuánto hacia adelante; `phase_mix`: cuánto pesa.
uniform float phase_g = 0.45;
uniform float phase_mix = 0.2;
// JUG-133: por debajo de esta densidad, dibujo barato de neblina.
uniform float haze_below = 0.05;

varying vec3 local_camera;
varying vec3 local_vertex;
varying vec3 volume_origin;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// JUG-220: las esferas de coliflor de JUG-139 (billows) se quitaron: el humo blanco espeso son rulos de
// ruido (ver fragment).
float noise_t(vec3 x) {
	return texture(noise_tex, x * 0.125).r;
}

// Densidad (humo, calor, polvo) en un punto local (centro de la caja en el origen), con detalle de ruido
// más fino que la rejilla que se come los bordes: deshilachados en vez de borrosos.
// JUG-218: `streak` (0–1): en el humo blanco fino de la cola el detalle se estira a lo largo del viento
// (mechones en vez de grumos).
vec4 field(vec3 local, float streak) {
	vec3 axis = normalize(mix(wind_dir, fiber_dir, phosphorus));
	vec3 along = axis * dot(local, axis);
	vec3 shaped = local - along * streak_stretch * streak;
	// Deformación con ruido (más fina que la rejilla de 0,5 m): rompe los tubos y discos lisos.
	vec3 q = shaped * 0.55 + vec3(0.0, -TIME * 0.25, 0.0);
	vec3 warp = texture(warp_tex, q * 0.125).rgb - 0.5;
	vec4 s = texture(smoke, (local + warp * 1.6) / volume_size + 0.5);
	float total = s.r + s.b + s.a;
	float n = noise_t(shaped * 1.6 + vec3(0.0, -TIME * 0.4, 0.0)) * 0.6 + noise_t(shaped * 3.7) * 0.4;
	// El ruido come los bordes pero deja jirones del humo ya diluido (no lo borra entero).
	float erode = clamp((n - detail * (1.0 - clamp(total * 1.5, 0.0, 1.0))) * 2.2 + 0.15, 0.0, 1.0);
	vec3 half_size = volume_size * 0.5;
	vec3 to_edge = half_size - abs(local);
	float edge = smoothstep(0.0, edge_fade_m, min(min(to_edge.x, to_edge.z), half_size.y - local.y));
	erode *= edge;
	return vec4(s.r * erode, s.g, s.b * erode, s.a * erode);
}

void vertex() {
	// La caja no gira ni escala (SmokeFluid es top_level con base identidad): local = mundo - origen.
	volume_origin = MODEL_MATRIX[3].xyz;
	local_camera = CAMERA_POSITION_WORLD - volume_origin;
	local_vertex = VERTEX;
}

void fragment() {
	FOG = smoke_haze(VERTEX, day_ambient);
	vec3 ro = local_camera;
	vec3 rd = normalize(local_vertex - ro);
	vec3 half_size = volume_size * 0.5;
	vec3 inv = 1.0 / rd;
	vec3 t0 = (-half_size - ro) * inv;
	vec3 t1 = (half_size - ro) * inv;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float t_near = max(max(max(tmin.x, tmin.y), tmin.z), 0.0);
	float t_far = min(min(tmax.x, tmax.y), tmax.z);
	// Corta en lo que ya está dibujado (paredes, suelo, soldados).
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 scene_world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float scene_t = length(scene_world - volume_origin - ro);
	t_far = min(t_far, scene_t);
	if (t_far <= t_near) {
		discard;
	}
	float step_len = max((t_far - t_near) / float(max_steps), min_step);
	// Inicio desplazado por píxel para no ver capas.
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float t = t_near + step_len * jitter;
	// JUG-260: fase del sol (igual para todo el rayo).
	float cos_sun = dot(rd, normalize(sun_direction));
	float hg = (1.0 - phase_g * phase_g) / pow(1.0 + phase_g * phase_g - 2.0 * phase_g * cos_sun, 1.5);
	float sun_phase = mix(1.0, hg, phase_mix);
	vec3 color = vec3(0.0);
	float transmittance = 1.0;
	// JUG-317: 0 de día, 1 a oscuras.
	float dark = 1.0 - clamp(dot(day_ambient, vec3(0.3, 0.55, 0.15)), 0.0, 1.0);
	vec3 night_fire = mix(vec3(1.0), fire_night_tint, dark);
	for (int i = 0; i < max_steps; i++) {
		if (t >= t_far || transmittance < 0.02) {
			break;
		}
		vec3 p = ro + rd * t;
		// Aire vacío: una lectura de la rejilla gruesa y paso doble (casi todo el recorrido es aire).
		vec4 coarse = texture(smoke, p / volume_size + 0.5);
		float coarse_total = coarse.r + coarse.b + coarse.a;
		if (coarse_total < 0.002) {
			t += step_len * empty_stretch;
			continue;
		}
		// Humo muy fino: paso más largo (la absorción se integra con el largo real del paso, así que el
		// resultado casi no cambia; en lo denso el paso es el normal).
		float this_step = coarse_total < 0.08 ? step_len * 1.6 : step_len;
		// JUG-133 (D327): neblina (lo fino que queda en el aire): la rejilla sola, sin el ruido de detalle ni
		// la deformación (no se distinguen en algo tan tenue), y pasos aún más largos. Era lo que costaba
		// 6–7 ms de GPU por cuadro cuando la neblina llenaba la pantalla.
		bool haze = coarse_total < haze_below && coarse.g < 0.2;
		if (haze) {
			this_step = step_len * 2.5;
		}
		// El color se lee sin la deformación del detalle: se divide por la rejilla gruesa en el mismo punto.
		vec4 tinted = vec4(0.0);
		float white = 0.0;
		if (coarse.r > 0.0005 || coarse.b > 0.0005) {
			tinted = texture(tint, p / volume_size + 0.5);
			white = coarse.r > 0.002 ? clamp(tinted.a / coarse.r, 0.0, 1.0) : 0.0;
		}
		// JUG-218: la cola fina de humo blanco, en mechones; la tenue también con detalle (no neblina lisa).
		float streak = white * max(1.0 - smoothstep(0.04, 0.14, coarse.r), phosphorus * 0.8);
		if (streak > 0.5 && coarse.r > 0.006) {
			haze = false;
		}
		vec4 f = haze ? coarse : field(p, streak);
		// JUG-139 (D333): humo de granada como coliflor (dibujos/explosiones/humo.jpg, tactical_smoke): lo
		// grueso, macizo; hacia el borde solo quedan bultos redondos (ruido de dos tamaños) con el borde
		// nítido. La física es la misma: solo cambia cómo se dibuja la densidad.
		// JUG-141 (D335): los bultos solo en lo espeso; lo fino del final se dibuja como el humo de las
		// explosiones (detalle deshilachado de field()). `billow` reparte entre los dos.
		float billow = white * smoothstep(billow_from, billow_full, coarse.r);
		// JUG-260: rulos del polvo y el hollín de las explosiones (lo que no es humo blanco).
		float blast = (1.0 - white) * blast_billow * smoothstep(blast_from, blast_full, coarse_total);
		float rolled = max(billow, blast);
		// Sombra del bulto (1: de cara al sol); sin bultos, 1.
		float lumps = 1.0;
		if (rolled > 0.02 && !haze) {
			// JUG-220: rulos turbulentos (dibujos/humo-de-frente.jpg) en vez de esferas: la forma la deforma
			// un ruido grande que sube y se enrosca; encima, ruido de cuatro tamaños. Lo grueso queda macizo pero
			// con huecos; hacia el borde el ruido se come el humo (borde roto y transparente, no una superficie).
			float body = clamp(coarse.r * billow_body, 0.0, 1.0);
			vec3 rise = vec3(0.0, -TIME * 0.35, 0.0);
			vec3 q = p * 0.45 + rise * 0.6;
			vec3 warp = texture(warp_tex, q * 0.125).rgb - 0.5;
			vec3 pw = p + warp * curl_amount * 2.2;
			float n1 = noise_t(pw * 0.7 + rise);
			float n2 = noise_t(pw * 1.7 + rise * 1.6 + 3.1);
			// Lejos (pasos largos) los rulos chicos no se resuelven: rayaban la nube. Se quitan por distancia.
			// JUG-260: en las explosiones el corte es más ancho y se ven más los rulos chicos sin resolver (vetas
			// onduladas): se quitan antes.
			// JUG-260: en lo denso de las explosiones, pasos más cortos (lo denso tapa enseguida y el rayo termina antes:
			// cuesta poco) para que se vean los rulos chicos.
			float detail_step = step_len * mix(1.0, blast_step, blast);
			float fine3 = 1.0 - smoothstep(mix(0.3, 0.12, blast), mix(0.7, 0.28, blast), detail_step);
			float fine4 = 1.0 - smoothstep(mix(0.15, 0.06, blast), mix(0.3, 0.14, blast), detail_step);
			float n3 = fine3 > 0.0 ? mix(0.5, noise_t(pw * 3.9 + rise * 2.4 + 7.9), fine3) : 0.5;
			float n4 = fine4 > 0.0 ? mix(0.5, noise_t(pw * 8.3 + rise * 3.5 + 13.3), fine4) : 0.5;
			// Más contraste que la suma tal cual (que se junta cerca de 0,5 y daba una superficie pareja).
			float rolls = (n1 * 0.42 + n2 * 0.3 + n3 * 0.18 + n4 * 0.1 - 0.5) * 1.7 + 0.5;
			// Contorno: en lo fino solo sobreviven las crestas del ruido; en lo grueso casi todo. El corte es
			// angosto (borde de rulo nítido pero irregular); el fósforo, más ancho (velo que se deshilacha).
			float cut = mix(0.2 + curl_erode * 0.9, 0.2, body);
			float width = mix(0.05, 0.16, phosphorus) + step_len * 0.2;
			float keep = smoothstep(cut - width, cut + width, rolls);
			// Detrás del contorno, macizo (si no, se ve a través de todo y queda una niebla lisa); la densidad
			// varía con los rulos (huecos más finos).
			float vary = mix(0.6, 1.3, smoothstep(0.3, 0.75, rolls));
			float solid = max(f.r, mix(0.5, 0.15, phosphorus) * smoothstep(0.1, 0.5, body)) * vary;
			f.r = mix(f.r, solid * keep, billow);
			// JUG-260: explosiones: el borde se deshace en rulos translúcidos (corte ancho) y adentro la densidad
			// sube y baja con los rulos (bultos que se leen por su sombra), sin rellenar: es la misma tierra y hollín.
			if (blast > 0.02) {
				float body_b = clamp(coarse_total * blast_body, 0.0, 1.0);
				float cut_b = mix(0.22 + blast_erode * 0.8, 0.12, body_b);
				float width_b = 0.08 + detail_step * 0.35;
				float keep_b = smoothstep(cut_b - width_b, cut_b + width_b, rolls);
				float vary_b = mix(1.0 - blast_vary, 1.0 + blast_vary, smoothstep(0.25, 0.8, rolls));
				// Solo se corta lo fino de afuera: en lo denso el corte dibujaba las curvas de nivel de la densidad
				// (vetas onduladas); adentro solo varía.
				keep_b = mix(keep_b, 1.0, smoothstep(0.2, 0.55, body_b));
				float k = mix(1.0, keep_b * vary_b, blast);
				f.r *= k;
				f.b *= k;
				f.a *= k;
				keep = mix(keep, keep_b, blast);
			}
			// Luz de cada rulo: si hacia el sol hay menos humo, la cara mira al sol (clara); si hay más, está
			// en la sombra de otro rulo (oscura); 35 cm hacia el sol.
			// JUG-326: solo hace falta en el humo blanco.
			if (billow > 0.0) {
				vec3 ps = pw + normalize(sun_direction) * 0.35;
				// Dos tamaños (el más fino no cambia casi la luz y costaba una lectura más por paso).
				float small_here = n2 * 0.6 + n3 * 0.4;
				float small_sun = noise_t(ps * 1.7 + rise * 1.6 + 3.1) * 0.6
					+ (fine3 > 0.0 ? mix(0.5, noise_t(ps * 3.9 + rise * 2.4 + 7.9), fine3) : 0.5) * 0.4;
				lumps = mix(1.0, clamp(0.55 + (small_here - small_sun) * 5.0 - (1.0 - keep) * 0.2, 0.0, 1.0), billow);
			}
			// JUG-260: en las explosiones, sin comparar con el punto hacia el sol (con el ruido por tramos de la
			// textura salían vetas onduladas): las crestas de los rulos más claras, los huecos más oscuros.
			lumps = mix(lumps, mix(0.32, 1.25, smoothstep(0.3, 0.72, rolls)), blast);
			this_step = detail_step;
		}
		this_step *= 1.0 + behind_stretch * (1.0 - transmittance);
		float flames = 0.0;
		if (fire_broken > 0.0 && f.y > 1.0) {
			vec3 pf = p + vec3(0.0, -TIME * 1.6, 0.0);
			float n = noise_t(pf * 0.55) * 0.5 + noise_t(pf * 1.35 + 4.7) * 0.32 + noise_t(pf * 3.3 + 9.1) * 0.18;
			n = clamp((n - 0.5) * 2.0 + 0.5, 0.0, 1.0);
			float heat = clamp(f.y - 1.0, 0.0, 1.6);
			// Cuanto menos calor queda, menos crestas siguen ardiendo.
			float left = 1.0 - clamp(heat * 0.66, 0.0, 0.7);
			flames = smoothstep(left - 0.12, left + 0.22, n) * clamp(0.45 + heat * 0.6, 0.0, 1.0);
			f.a += (1.0 - flames) * min(heat, 1.0) * fire_broken * 1.4;
		}
		f.rba *= fade;
		float s_smoke = f.r * smoke_extinction * mix(1.0, mix(white_extinction, 1.0, phosphorus), billow);
		float s_soot = f.a * soot_extinction;
		float s_dust = f.b * dust_extinction;
		float sigma = s_smoke + s_soot + s_dust;
		if (sigma > 0.001) {
			// Sombra propia hacia el sol y luz del cielo: precalculadas por celda en la simulación.
			vec4 lit_amount = texture(light, p / volume_size + 0.5);
			float sun_light = lit_amount.r;
			float sky_light = lit_amount.g;
			// Tierra seca o húmeda según la zona (ruido grande y quieto: cada chorro trae su tierra).
			float wet = haze || f.b <= 0.0 ? 0.5 : smoothstep(0.25, 0.75, noise_t(p * 0.18 + 5.0));
			vec3 dust_dry = dust_dry_albedo;
			if (coarse.b > 0.002) {
				dust_dry = clamp(tinted.rgb / coarse.b, 0.0, 1.0);
			}
			// JUG-139: sombra entre los bultos (los huecos del ruido, más oscuros) para que se lean redondos.
			// JUG-218: más marcada (0,38–1,05; antes 0,5–1): la coliflor de las fotos.
			vec3 white_albedo = mix(white_smoke_albedo, phosphorus_albedo, phosphorus);
			vec3 smoke_color = mix(smoke_albedo, white_albedo, white);
			// JUG-220: la cara de cada rulo que no mira al sol no recibe sol (antes solo se oscurecía el color:
			// todo quedaba igual de claro con el sol de frente) y la luz del cielo entra menos en los huecos.
			float roll = billow_shade * mix(1.0, 0.3, phosphorus) * white + blast_shade * blast;
			float sun_k = mix(1.0, clamp(lumps * 1.6 - 0.15, 0.2, 1.3), roll);
			float sky_k = mix(1.0, mix(1.0 - curl_shade, 1.05, lumps), roll);
			// JUG-263: los colores del polvo son de pantalla (sRGB, como las texturas del suelo); la luz se suma en lineal.
			// Usados tal cual el polvo salía casi blanco al sol.
			vec3 dust_albedo = pow(dust_dry, vec3(dust_gamma)) * dust_gain * mix(1.0, dust_wet_factor, wet);
			vec3 albedo = (smoke_color * s_smoke * mix(1.0, 0.45, fire_broken * s_soot / sigma) + soot_albedo * mix(1.0, 0.45, fire_broken) * s_soot + dust_albedo * s_dust) / sigma;
			// JUG-218: el humo blanco tapado por encima queda oscuro y cálido (luz del suelo), no gris azulado.
			vec3 ambient = mix(sky_color * (0.35 + 0.45 * sky_light),
				mix(white_bounce, sky_color, sky_light) * (mix(white_ambient_min, 0.55, phosphorus) + 0.7 * sky_light), white * s_smoke / sigma);
			vec3 lit = albedo * (sun_color * sun_light * 1.15 * sun_k * sun_phase + ambient * day_ambient * sky_k);
			// JUG-128: el fuego de dentro ilumina el polvo y el hollín que lo envuelven (naranja).
			float glow = clamp(lit_amount.b, 0.0, 1.5);
			vec3 glow_rgb = mix(fire_color, fire_hot_color, smoothstep(0.6, 1.4, glow)) * night_fire;
			lit += glow_rgb * glow * fire_glow * max(night_gain * 0.6, 1.0) * (0.3 + 0.7 * albedo.r / 0.5);
			// JUG-317: la luz del fuego que atraviesa la nube, con el relieve de los rulos.
			if (lit_amount.a > 0.002) {
				float ember = 1.0 - exp(-lit_amount.a * mix(0.6, 1.4, clamp(albedo.r * 3.0, 0.0, 1.0)) * mix(1.0, lumps, 0.75));
				lit += mix(ember_dark, ember_bright, ember) * ember * ember_max * mix(ember_day, 1.0, dark) * max(night_gain * 0.6, 1.0);
			}
			float absorb = 1.0 - exp(-sigma * this_step);
			color += transmittance * absorb * lit;
			transmittance *= 1.0 - absorb;
		}
		// JUG-128 (D322): fuego dentro de la explosión (temperatura por encima de 1). Brilla por sí mismo y
		// se ve a través del polvo que tiene delante (lo atenúa la transmitancia), roto en bolsones por un
		// ruido: el corazón amarillo claro, los bordes naranja y rojo oscuro.
		if (f.y > 1.0) {
			if (fire_broken > 0.0) {
				vec3 broken_rgb = mix(vec3(0.5, 0.05, 0.005), fire_color, smoothstep(0.05, 0.5, flames));
				broken_rgb = mix(broken_rgb, fire_hot_color, smoothstep(0.6, 1.0, flames));
				color += transmittance * broken_rgb * night_fire * flames * flames * fire_strength * max(night_gain, 1.0) * this_step;
				t += this_step;
				continue;
			}
			float n_fire = noise_t(p * 1.1 + vec3(0.0, -TIME * 2.0, 0.0));
			float fire = clamp((f.y - 1.0) * (0.55 + 0.9 * n_fire), 0.0, 1.0);
			vec3 fire_rgb = mix(vec3(0.55, 0.07, 0.01), fire_color, smoothstep(0.0, 0.45, fire));
			fire_rgb = mix(fire_rgb, fire_hot_color, smoothstep(0.6, 1.0, fire));
			// La raíz de la transmitancia: el fuego se adivina a través del polvo fino que tiene delante.
			color += sqrt(transmittance) * fire_rgb * fire * fire * fire_strength * max(night_gain, 1.0) * this_step;
		}
		t += this_step;
	}
	float alpha = 1.0 - transmittance;
	if (alpha < 0.003) {
		discard;
	}
	ALBEDO = color / alpha;
	ALPHA = alpha;
}

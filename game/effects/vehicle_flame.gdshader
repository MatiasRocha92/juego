shader_type spatial;
// JUG-227: llamas de un vehículo dañado, dibujadas por rayos dentro de una caja (no son carteles): cada
// instancia de un MultiMesh (VehicleDamageEffects) es una caja de 1 × 1 × 1 m escalada al tamaño de la llama
// (y hacia arriba). Cada píxel recorre la caja desde la cámara hasta su salida o hasta lo opaco que ya está
// dibujado (búfer de profundidad) y suma la luz propia de un campo de llama hecho con ruido 3D que sube:
// lenguas turbulentas que se separan arriba, corazón amarillo blanco, bordes naranja y rojo oscuro, y algo de
// hollín oscuro en las puntas. Tres formas (INSTANCE_CUSTOM.x):
// - 0 incendio: base ancha que se angosta y se rompe en lenguas (fuego de motor, de combustible, de goma);
//   INSTANCE_CUSTOM.w = cuánto la dobla el aire (JUG-236);
// - 1 chorro: deflagración de munición, chorro vertical tipo soplete, angosto abajo y que se abre arriba,
//   muy rápido; INSTANCE_CUSTOM.w = alto visible (0–1) que late;
// - 2 bola de fuego: esfera turbulenta que se abre; INSTANCE_CUSTOM.w = edad 0–1 (de blanco amarillo a rojo
//   y a hollín negro).
// INSTANCE_CUSTOM.y: intensidad (brillo), .z: semilla.
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled, fog_disabled;

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform int max_steps = 26;
uniform float brightness = 5.0;
uniform vec3 deep_color = vec3(0.45, 0.04, 0.0);
uniform vec3 orange_color = vec3(1.0, 0.3, 0.03);
uniform vec3 yellow_color = vec3(1.0, 0.68, 0.22);
uniform vec3 white_color = vec3(1.0, 0.93, 0.75);
uniform vec3 soot_color = vec3(0.035, 0.03, 0.028);

varying vec3 v_cam_local;
varying vec3 v_vertex_local;
varying vec3 v_scale;
varying flat vec4 v_data;
varying flat mat4 v_world_to_local;

float n3(vec3 p) {
	return texture(noise_tex, p * 0.125).r;
}

// Ruido turbulento que sube (tres tamaños).
float fbm_rise(vec3 m, float speed, float seed) {
	vec3 up = vec3(0.0, TIME * speed, 0.0);
	float a = n3(m * 0.9 - up * 0.55 + seed);
	float b = n3(m * 2.1 - up * 1.1 + seed * 1.7 + 11.0);
	float c = n3(m * 4.6 - up * 2.2 + seed * 2.3 + 23.0);
	return a * 0.5 + b * 0.32 + c * 0.18;
}

// JUG-234: ruido de cuatro octavas con desplazamiento de dominio (domain warping) que sube: el detalle chico sube más
// rápido que el grande (como en una llama real, donde los remolinos chicos son más veloces) y todo se tuerce con un
// campo de ruido grande y lento. `m` en metros (escala ya aplicada), `rise` en m/s.
float flame_noise(vec3 m, float rise, float seed) {
	float t = TIME * rise;
	vec3 warp = vec3(n3(m * 0.45 + vec3(seed, -t * 0.35, 3.1)), 0.0, n3(m * 0.45 + vec3(7.7, -t * 0.35, seed))) - vec3(0.5, 0.0, 0.5);
	vec3 p = m + warp * 1.6;
	float a = n3(p * 0.8 - vec3(0.0, t * 0.8, 0.0) + seed);
	float b = n3(p * 1.7 - vec3(0.0, t * 1.5, 0.0) + seed * 1.7 + 11.0);
	float c = n3(p * 3.5 - vec3(0.0, t * 2.6, 0.0) + seed * 2.3 + 23.0);
	float d = n3(p * 7.2 - vec3(0.0, t * 4.0, 0.0) + seed * 3.1 + 37.0);
	return a * 0.47 + b * 0.27 + c * 0.17 + d * 0.09;
}

// JUG-234: colores de la bola de fuego, más saturados que los de la llama (el mapeo de tonos los aclara: con los de la
// llama salía crema): rojo oscuro, naranja, amarillo naranja y un núcleo apenas más claro.
vec3 fireball_color(float t) {
	// Valores lineales: en pantalla (sRGB) un verde de 0,5 ya es amarillo pálido; para naranja saturado hace falta
	// verde ≈ 0,2 y casi nada de azul (con 0,52/0,08 salía caqui).
	vec3 c = mix(vec3(0.6, 0.03, 0.0), vec3(1.0, 0.17, 0.006), smoothstep(0.0, 0.45, t));
	c = mix(c, vec3(1.0, 0.4, 0.025), smoothstep(0.45, 0.85, t));
	return mix(c, vec3(1.0, 0.62, 0.1), smoothstep(0.9, 1.0, t));
}

// Color de un cuerpo caliente (0: rojo oscuro, 1: blanco amarillo).
vec3 heat_color(float t) {
	vec3 c = mix(deep_color, orange_color, smoothstep(0.0, 0.4, t));
	c = mix(c, yellow_color, smoothstep(0.4, 0.75, t));
	return mix(c, white_color, smoothstep(0.78, 1.0, t));
}

// Llama en un punto local q (caja de −0,5 a 0,5) con m = q en metros: x = cuánta llama (opacidad), y =
// temperatura 0–1, z = hollín.
vec3 flame(vec3 q, vec3 m) {
	float kind = v_data.x;
	float seed = v_data.z;
	float y01 = q.y + 0.5;
	if (kind < 0.5) {
		// JUG-234: incendio (antes un cono con ruido de tres octavas que se veía como un cartel): base ancha y
		// caliente, cuerpo que se tuerce (desplazamiento de dominio), lenguas que se separan arriba y se cortan en la
		// punta en jirones, de blanco amarillo abajo a naranja, rojo oscuro y hollín en las puntas.
		float n = flame_noise(m * 1.25, 2.6, seed);
		// Lenguas: el ruido grande corre de lado más cuanto más arriba (el cuerpo se cimbrea).
		vec2 sway = vec2(n3(m * 0.5 + vec3(0.0, -TIME * 1.1, seed)) - 0.5, n3(m * 0.5 + vec3(seed, -TIME * 1.1, 7.0)) - 0.5);
		// JUG-236: doblada por el aire (INSTANCE_CUSTOM.w, 0–1) hacia +x de la caja, que viene alargada (1 + bend) de ese
		// lado: la base queda sobre la abertura (u = −bend) y el eje se va corriendo con la altura (curva, como la llama
		// que el viento acuesta), sin salir de la caja.
		float bend = clamp(v_data.w, 0.0, 0.95);
		vec2 xz = q.xz * 2.0;
		xz.x = xz.x * (1.0 + bend) + bend - 2.0 * bend * pow(y01, 1.4);
		xz += sway * 0.6 * y01 * y01;
		float r = length(xz);
		// Perfil de lágrima: ancho abajo, se angosta; la turbulencia crece con la altura (arriba se rompe en lenguas).
		float width = 0.92 * pow(1.0 - y01, 0.55) + 0.05;
		float turb = (n - 0.5) * (0.55 + 1.5 * y01);
		float d = width - r + turb;
		// Jirones: arriba, lo que queda entre lenguas se corta (resta de ruido fino que sube rápido).
		float shred = smoothstep(0.35, 1.0, y01) * (n3(m * 3.0 - vec3(0.0, TIME * 5.0, 0.0) + seed * 5.0) - 0.35) * 0.9;
		d -= max(shred, 0.0);
		// Borde neto (lenguas definidas, no un velo) y opaca donde arde.
		float body = smoothstep(0.0, 0.08, d) * smoothstep(0.0, 0.07, y01) * (1.0 - smoothstep(0.82, 1.0, y01));
		// JUG-236: fundido junto a las caras de la caja (una lengua que llega al borde no se corta en línea recta).
		vec2 edge = abs(q.xz) * 2.0;
		body *= 1.0 - smoothstep(0.82, 0.98, max(edge.x, edge.y));
		// Temperatura: más en el corazón y abajo; se enfría hacia los bordes y arriba (rojo oscuro en las puntas).
		float temp = clamp(d * 2.2 + 0.5 - y01 * 0.85 + (n - 0.5) * 0.4, 0.0, 1.0);
		float soot = body * smoothstep(0.55, 0.95, y01) * (1.0 - smoothstep(0.1, 0.35, temp)) * 0.7;
		return vec3(body * mix(0.6, 1.0, smoothstep(0.05, 0.3, temp)), temp, soot);
	} else if (kind < 1.5) {
		// Chorro tipo soplete: angosto abajo, se abre arriba, sube muy rápido; el alto visible late.
		float height = clamp(v_data.w, 0.0, 1.0);
		float n = flame_noise(m * 1.1, 9.0, seed);
		vec2 xz = q.xz * 2.0;
		float r = length(xz);
		float width = mix(0.38, 0.9, pow(y01, 0.7));
		float d = width - r + (n - 0.5) * (0.6 + 0.9 * y01);
		float top = 1.0 - smoothstep(height - 0.3, height, y01 + (n - 0.5) * 0.5);
		float body = smoothstep(0.0, 0.18, d) * top * smoothstep(0.0, 0.03, y01);
		float temp = clamp(d * 1.25 + 0.35 - y01 * 0.6 + (n - 0.5) * 0.6, 0.0, 1.0);
		float soot = body * smoothstep(height * 0.5, height, y01) * (1.0 - temp) * 0.8;
		return vec3(body, temp, soot);
	}
	// Bola de fuego (JUG-232): coliflor de bolsas grandes que se enrollan (el ruido va en coordenadas de la caja, no
	// en metros: unas cuatro bolsas de lado a lado sea cual sea el tamaño; en metros, una bola de 20 m salía a
	// pegotes chicos), corazón amarillo blanco al principio, bordes naranja; al enfriarse el fuego se mete adentro
	// y el hollín negro la envuelve desde afuera.
	float age = clamp(v_data.w, 0.0, 1.0);
	vec3 p = q * 4.2 + vec3(seed * 0.37, seed * 0.11, seed * 0.23);
	vec3 roll = vec3(0.0, -TIME * (0.5 + 1.2 * (1.0 - age)), 0.0);
	float b1 = n3(p * 0.85 + roll);
	float b2 = n3(p * 1.9 + roll * 1.6 + 17.0);
	float b3 = n3(p * 4.1 + roll * 2.4 + 31.0);
	// Bolsas: el ruido grande con borde marcado (billow) y detalle encima.
	float billow = 1.0 - abs(b1 * 2.0 - 1.0);
	float field = billow * 0.55 + b2 * 0.3 + b3 * 0.15;
	float r = length(q * 2.0);
	// Radio medio 0,72 de la media caja ± 0,3: nunca toca las caras (si no, la caja corta la bola en líneas rectas).
	float d = 0.72 - r + (field - 0.5) * 0.6;
	vec3 aq = abs(q);
	float inside = 1.0 - smoothstep(0.4, 0.49, max(max(aq.x, aq.y), aq.z));
	float body = smoothstep(0.0, 0.1, d) * inside;
	float cool = smoothstep(0.15, 1.1, age);
	float depth = d / 0.72;
	float temp = clamp(depth * 1.8 + 0.75 - cool * 0.9 + (b2 - 0.5) * 0.5, 0.0, 1.0);
	// JUG-234 (dibujos/explosiones/explosion-vehiculo-*): bola naranja-amarilla saturada con núcleo brillante,
	// bolsones de hollín negro desde temprano (entre las bolsas y en la capa de afuera), un casquete oscuro arriba al
	// subir y bordes negros; lo enfriado es hollín, no humo gris claro (el humo gris lo pone el fluido).
	// Lo que todavía arde (fuego) y lo que ya se enfrió: hollín negro opaco. Así a 1 s queda una masa negra con vetas y
	// bolsones de fuego adentro (no una bola marrón pareja: naranja oscuro con poca luz se veía marrón).
	// Fuego y hollín separados con bordes netos (si se mezclan en el mismo punto, naranja + negro = marrón o dorado).
	float fire = smoothstep(0.38, 0.48, temp);
	// Con la edad no se oscurece todo a la vez (eso mezclaba naranja y negro en cada punto: marrón): se corre el umbral
	// y cada punto es fuego o hollín; los bolsones aparecen y crecen, el borde se ennegrece de afuera hacia adentro.
	float pockets = smoothstep(0.56, 0.62, b1 + (0.45 - depth) * 0.6 + (b3 - 0.5) * 0.3 - 0.35 * (1.0 - smoothstep(0.06, 0.45, age)));
	// Borde negro fino y tarde (cada bolsa tiene el suyo: temprano y grueso, el racimo se veía como pétalos con contorno).
	float rim = 1.0 - smoothstep(0.05, 0.1, depth + (b3 - 0.5) * 0.1 + 0.3 * (1.0 - smoothstep(0.3, 0.75, age)));
	float cap = smoothstep(0.1, 0.16, q.y + (b2 - 0.5) * 0.3 - 0.5 * (1.0 - smoothstep(0.25, 0.7, age)));
	float dark = max(max(pockets, rim), max(cap, 1.0 - fire));
	float soot = body * dark * 1.8;
	// Opaca: cada punto de la bola es fuego (del rojo oscuro al amarillo, según la temperatura) u hollín; con fuego
	// a medias se veía el cielo a través (naranja sobre gris azulado: caqui).
	// Al final la caja se va (intensidad → 0) y queda la nube del fluido, que sigue sola.
	float fade = clamp(v_data.y / 1.2, 0.0, 1.0);
	return vec3(body * (1.0 - dark) * fade, temp, soot * fade);
}

void vertex() {
	v_world_to_local = inverse(MODEL_MATRIX);
	v_cam_local = (v_world_to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_vertex_local = VERTEX;
	v_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_data = INSTANCE_CUSTOM;
	// Intensidad 0: la caja no se dibuja.
	if (INSTANCE_CUSTOM.y <= 0.001) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	// Rayo en coordenadas locales con el parámetro t en metros del mundo.
	vec3 cam_world = CAMERA_POSITION_WORLD;
	vec3 vertex_world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rd_world = normalize(vertex_world - cam_world);
	vec3 ro = v_cam_local;
	vec3 rd = (v_world_to_local * vec4(rd_world, 0.0)).xyz;
	vec3 inv = 1.0 / rd;
	vec3 t0 = (vec3(-0.5) - ro) * inv;
	vec3 t1 = (vec3(0.5) - ro) * inv;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float t_near = max(max(max(tmin.x, tmin.y), tmin.z), 0.0);
	float t_far = min(min(tmax.x, tmax.y), tmax.z);
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 scene_world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	t_far = min(t_far, length(scene_world - cam_world));
	if (t_far <= t_near) {
		discard;
	}
	float step_len = (t_far - t_near) / float(max_steps);
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float t = t_near + step_len * jitter;
	float intensity = v_data.y;
	vec3 color = vec3(0.0);
	float transmittance = 1.0;
	// JUG-232: la bola de fuego con más pasos (es grande y se ve de cerca; con 26 salía granulada).
	// JUG-236: el incendio también con más pasos (ahora son pocas cajas chicas, en las aberturas: el grano se notaba).
	int steps = v_data.x > 1.5 ? max_steps + 14 : (v_data.x < 0.5 ? max_steps + 10 : max_steps);
	step_len = (t_far - t_near) / float(steps);
	t = t_near + step_len * jitter;
	for (int i = 0; i < steps; i++) {
		if (t >= t_far || transmittance < 0.03) {
			break;
		}
		vec3 q = ro + rd * t;
		vec3 f = flame(q, q * v_scale);
		if (f.x > 0.002 || f.z > 0.002) {
			// JUG-234: en la bola de fuego la temperatura ya incluye la edad (no se multiplica por la intensidad: con 1,5
			// casi toda la bola pasaba de 1 y salía amarilla pareja).
			float temp = v_data.x > 1.5 ? f.y : f.y * clamp(intensity, 0.0, 1.5);
			// Luz propia: más cuanto más caliente (el corazón casi blanco).
			// JUG-232: la bola de fuego más baja (0,6 → 0,22): con 0,6 salía blanca pareja; así el corazón es amarillo
			// blanco y los bordes naranja.
			float kind_bright = v_data.x > 1.5 ? 0.22 : 1.0;
			vec3 emit = heat_color(temp) * (0.2 + 2.0 * temp * temp) * brightness * kind_bright * min(intensity, 1.2);
			if (v_data.x > 1.5) {
				// JUG-234: bola de fuego saturada: el núcleo llega a amarillo (no a blanco crema) y lo tibio es naranja y
				// rojo oscuro; luminancia acotada para que no se queme a blanco y conserve el tono.
				emit = fireball_color(temp) * mix(1.15, 1.5, temp * temp);
			} else {
				// JUG-234: tope suave de la luminancia conservando el tono (antes cada canal se quemaba a blanco: llamas
				// blancas planas de cartel); el corazón queda amarillo blanco y los bordes naranja.
				float peak = max(max(emit.r, emit.g), max(emit.b, 0.0001));
				emit *= 1.7 * (1.0 - exp(-peak / 1.7)) / peak;
			}
			float sigma_flame = f.x * (v_data.x > 1.5 ? 3.0 : 1.4) * (1.0 - clamp(f.z, 0.0, 1.0) * 0.5);
			// JUG-238: un chorro chico (los sopletes del anillo, 0,2–0,8 m de ancho) es más denso por metro: con la misma
			// densidad que uno de 2 m apenas se veía (el rayo lo cruza en 30 cm). Los grandes no cambian.
			if (v_data.x > 0.5 && v_data.x < 1.5) {
				sigma_flame *= clamp(1.4 / max(min(v_scale.x, v_scale.z), 0.05), 1.0, 7.0);
			}
			float sigma_soot = f.z * (v_data.x > 1.5 ? 4.0 : 2.5);
			float sigma = sigma_flame + sigma_soot;
			float absorb = 1.0 - exp(-sigma * step_len);
			// JUG-234: el hollín de la bola de fuego es negro pardo (bolsones y casquete oscuros de las fotos).
			vec3 soot_rgb = v_data.x > 1.5 ? vec3(0.05, 0.04, 0.035) : soot_color;
			vec3 lit = (emit * sigma_flame + soot_rgb * sigma_soot) / max(sigma, 0.0001);
			color += transmittance * absorb * lit;
			transmittance *= 1.0 - absorb;
		}
		t += step_len;
	}
	float alpha = 1.0 - transmittance;
	if (alpha < 0.004) {
		discard;
	}
	ALBEDO = color * max(night_gain * 0.9, 1.0);
	ALPHA = alpha;
}

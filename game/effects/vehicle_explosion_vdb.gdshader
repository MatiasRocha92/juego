shader_type spatial;
// JUG-238: bola de fuego de la explosión de un vehículo con datos de una simulación real (VDB de EmberGen, JangaFX,
// CC0; ver assets/vfx/explosions/ground_explosion_origen.cfg), dibujada por rayos dentro de una caja de 1 × 1 × 1 m
// escalada al tamaño de la explosión (la base de la caja en el suelo). La textura 3D trae los cuadros apilados en
// profundidad (`frames` cuadros de `layers` capas cada uno; R = densidad de humo, G = llamas, guardados con raíz
// cuadrada). Entre dos cuadros se interpola. Encima, ruido fino que corre las muestras (la simulación es de 64³ y
// sola se ve en bloques) y le da detalle a la densidad. Llamas: de rojo oscuro a amarillo según cuánto arden; humo:
// hollín casi negro, teñido de naranja donde tiene llamas cerca (el fuego lo ilumina desde adentro).
// Parámetros por instancia: cuadro (con fracción), fundido final, semilla del ruido y brillo de las llamas.
// JUG-240: textura de 112³ (antes 64³), más pasos (con saltos largos en el vacío), sombra propia del humo hacia el sol
// (tres lecturas: los rulos de cara al sol quedan grises y los de atrás negros, ya no un manchón plano), luz del cielo
// según la altura, y el punto de partida de cada rayo cambia en cada cuadro (sin las rayas fijas de antes).
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled, fog_disabled;

uniform sampler3D vdb_tex : filter_linear, repeat_disable;
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
uniform float frames = 32.0;
uniform float layers = 64.0;
// JUG-244: 112 → 168 pasos (menos grano).
uniform int max_steps = 168;
uniform vec3 sun_direction = vec3(0.3, 0.8, 0.5);
uniform vec3 sun_color = vec3(1.0, 0.96, 0.9);
uniform vec3 sky_color = vec3(0.32, 0.36, 0.42);
global uniform vec3 day_ambient;
// Fracción de la luz que devuelve el humo (hollín: poca).
// JUG-245: 0,2 → 0,06: al explotar el humo de la bola se veía gris claro al sol; el usuario lo quiere negro.
uniform float smoke_albedo = 0.06;
// Extinción por metro con densidad 1 (humo) y con llamas 1 (el fuego también tapa algo).
// JUG-244: más opaca (5,4 → 6,8; llamas 1,2 → 1,7): se veía el vehículo a través de la bola.
uniform float smoke_sigma = 6.8;
uniform float flame_sigma = 1.7;
// JUG-244: 2,6 → 3,3 (más brillante, como las fotos).
uniform float flame_emission = 3.3;
// JUG-242: escala de las llamas de cada simulación (sus datos vienen con otra escala).
uniform float flame_scale = 1.0;
uniform vec3 soot_color = vec3(0.016, 0.014, 0.013);
uniform vec3 smoke_lit_color = vec3(0.11, 0.105, 0.1);

instance uniform float frame_pos = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
instance uniform float fire_gain = 1.0;

varying vec3 v_cam_local;
varying vec3 v_scale;
varying mat4 v_world_to_local;
varying vec3 v_sun_local;

float n3(vec3 p) {
	return texture(noise_tex, p * 0.125).r;
}

// Colores lineales del fuego (como fireball_color de vehicle_flame.gdshader): rojo oscuro, naranja, amarillo naranja
// y un núcleo apenas más claro.
vec3 fire_color(float t) {
	vec3 c = mix(vec3(0.5, 0.025, 0.0), vec3(1.0, 0.16, 0.005), smoothstep(0.0, 0.35, t));
	c = mix(c, vec3(1.0, 0.38, 0.03), smoothstep(0.35, 0.7, t));
	c = mix(c, vec3(1.0, 0.66, 0.2), smoothstep(0.75, 1.0, t));
	// JUG-244: lo que arde más fuerte, amarillo blanco (el núcleo de las fotos).
	return mix(c, vec3(1.0, 0.86, 0.55), smoothstep(1.0, 1.4, t));
}

vec2 sample_frame(vec3 p01, float f) {
	float layer = clamp(p01.y * layers, 0.5, layers - 0.5);
	return texture(vdb_tex, vec3(p01.x, p01.z, (f * layers + layer) / (frames * layers))).rg;
}

// Densidad y llamas (0–1) en p01 (0–1 en la caja), interpolando entre los dos cuadros que rodean frame_pos.
vec2 vdb(vec3 p01) {
	float f0 = floor(frame_pos);
	float f1 = min(f0 + 1.0, frames - 1.0);
	vec2 s = mix(sample_frame(p01, f0), sample_frame(p01, f1), frame_pos - f0);
	return s * s * vec2(1.0, flame_scale);
}

void vertex() {
	v_world_to_local = inverse(MODEL_MATRIX);
	v_cam_local = (v_world_to_local * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_sun_local = normalize((v_world_to_local * vec4(normalize(sun_direction), 0.0)).xyz);
}

// Cuánta luz del sol llega a p01 (0–1): humo entre el punto y el sol, en tres tramos que se alargan.
float sun_transmit(vec3 p01, float box_m) {
	float od = 0.0;
	float d = 0.0;
	float seg = 0.025;
	for (int k = 0; k < 3; k++) {
		d += seg;
		vec3 q = p01 + v_sun_local * d;
		if (any(lessThan(q, vec3(0.0))) || any(greaterThan(q, vec3(1.0)))) {
			break;
		}
		vec2 s = vdb(q);
		od += (s.x * smoke_sigma + s.y * flame_sigma) * seg * box_m;
		seg *= 2.2;
	}
	return exp(-od * 1.4);
}

void fragment() {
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
	// Paso de unos 2/3 de vóxel de la simulación (o lo que alcance con max_steps); en el vacío, saltos de 3 pasos.
	float box_m = v_scale.x;
	float step_len = max((t_far - t_near) / float(max_steps), 0.45 / 112.0);
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy + vec2(TIME * 61.0, TIME * 37.0), vec2(0.06711056, 0.00583715))));
	float t = t_near + step_len * jitter;
	vec3 color = vec3(0.0);
	float transmittance = 1.0;
	float time = TIME * 0.6;
	for (int i = 0; i < max_steps; i++) {
		if (t >= t_far || transmittance < 0.015) {
			break;
		}
		vec3 q = ro + rd * t;
		vec3 p_coarse = q + 0.5;
		vec2 s0 = vdb(p_coarse);
		if (s0.x < 0.0008 && s0.y < 0.0008) {
			t += step_len * 3.0;
			continue;
		}
		vec3 m = q * v_scale;
		// Detalle: el ruido corre la muestra menos de un vóxel (rompe la cuadrícula) y modula la densidad.
		vec3 warp = vec3(n3(m * 0.5 + vec3(seed, time, 0.0)), n3(m * 0.5 + vec3(0.0, seed, time)),
			n3(m * 0.5 + vec3(time, 0.0, seed))) - 0.5;
		vec3 p01 = p_coarse + warp * 0.014;
		vec2 s = vdb(p01);
		float detail = mix(0.7, 1.25, n3(m * 2.2 + vec3(0.0, -time * 2.0, seed)));
		float dens = s.x * detail * fade;
		float fl = s.y * mix(0.85, 1.15, detail - 0.35) * fade;
		if (dens > 0.002 || fl > 0.002) {
			// JUG-244: 1,55 → 1,85: más partes al rojo vivo y el núcleo llega a amarillo blanco.
			float temp = clamp(fl * 1.85, 0.0, 1.4);
			// Solo lo que arde bien brilla fuerte: donde hay humo y pocas llamas queda hollín oscuro (los bolsones negros
			// de las fotos); con todo brillando parejo la bola era un bollo naranja.
			float burn = smoothstep(0.3, 0.78, temp);
			vec3 emit = fire_color(temp) * flame_emission * fire_gain * max(night_gain, 1.0) * (0.15 + 1.85 * min(temp, 1.0) * min(temp, 1.0)
				+ 1.5 * max(temp - 1.0, 0.0)) * burn;
			float sigma_f = fl * flame_sigma * 4.0;
			float sigma_s = dens * smoke_sigma;
			float sigma = sigma_f + sigma_s;
			// El humo: hollín que devuelve poca luz; sol con sombra propia y cielo más arriba. Donde hay llamas cerca,
			// teñido de naranja (lo ilumina el fuego desde adentro).
			float sun = sigma_s > 0.02 ? sun_transmit(p01, box_m) : 1.0;
			float glow = clamp(vdb(p01 - vec3(0.0, 0.04, 0.0)).y * 3.0, 0.0, 1.0) * fade;
			vec3 ambient = sky_color * day_ambient * mix(0.35, 1.0, smoothstep(0.0, 0.7, p01.y));
			vec3 smoke = soot_color + smoke_albedo * (sun_color * sun * 0.55 + ambient) * mix(0.25, 1.0, smoothstep(0.05, 0.6, p01.y))
				+ fire_color(0.4) * glow * 0.6 * fire_gain * max(night_gain, 1.0);
			vec3 lit = (emit * sigma_f + smoke * sigma_s) / max(sigma, 0.0001);
			float absorb = 1.0 - exp(-sigma * step_len);
			color += transmittance * absorb * lit;
			transmittance *= 1.0 - absorb;
		}
		t += step_len;
	}
	float alpha = 1.0 - transmittance;
	if (alpha < 0.004) {
		discard;
	}
	ALBEDO = color;
	ALPHA = alpha;
}

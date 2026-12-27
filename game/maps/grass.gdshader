// WB-4 (JUG-098, D287): pasto de MapGrass y de las banquinas.
// JUG-285 (D547): briznas de geometría (tools/make_grass_mesh.gd dice qué lleva cada vértice), sin foto. El ancho se abre
// acá, casi de cara a la cámara y nunca más fino que un píxel; de lejos se dibujan menos briznas, más anchas.
// JUG-267 (D527): pasto pisado.
// - Aplastado que queda: canal B de GroundMarks (orugas, explosiones), tumbado hacia el canal G (hacia adelante tras
//   la oruga, hacia afuera tras la explosión), más oscuro y pajizo.
// - Doblado que se recupera: `trail` (x, z, radio, fuerza) de los soldados y su estela (GrassTrample); se dobla hacia
//   afuera del punto y se levanta solo cuando la fuerza baja.
// Color de la instancia: r = brillo de la mata, b = 1 pasto alto, 0 césped corto.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, skip_vertex_transform;

#include "res://game/maps/vegetation_wind.gdshaderinc"
#include "res://game/maps/grass_tone.gdshaderinc"

uniform float wind_strength = 0.05;
uniform float wind_speed = 1.3;
// Desde dónde ralea y dónde termina (m): pasto alto y césped corto.
uniform vec4 fade_m = vec4(95.0, 138.0, 45.0, 75.0);

uniform bool has_marks = false;
uniform sampler2DArray marks_tiles : filter_nearest, repeat_disable;
uniform sampler2D marks_index : filter_nearest, repeat_disable;
uniform vec4 marks_rect = vec4(0.0, 0.0, 32.0, 0.0);
const int MAX_TRAIL = 48;
uniform int trail_count = 0;
uniform vec4 trail[MAX_TRAIL];
// Tierra removida y quemada de los cráteres (CraterService): ahí no queda césped.
uniform bool has_scorch = false;
uniform sampler2D scorch_map : filter_linear, repeat_disable;
uniform vec4 scorch_rect = vec4(0.0, 0.0, 1.0, 1.0);

const float WIDTH_MAX = 0.02;

varying vec3 v_albedo;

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

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xyz;
	bool tall_grass = COLOR.b > 0.5;
	float up = COLOR.a;
	float kind = CUSTOM0.y * 2.0;
	float far = distance(root, CAMERA_POSITION_WORLD);
	float keep = clamp(15.0 / max(far, 1.0), 0.2, 1.0);
	float shown = keep * (1.0 - smoothstep(tall_grass ? fade_m.x : fade_m.z, tall_grass ? fade_m.y : fade_m.w, far));
	float open = clamp((shown - UV.y) / 0.06 + 0.5, 0.0, 1.0);
	if (!tall_grass && kind > 1.5) {
		open = 0.0;
	}
	vec4 m = vec4(0.0);
	if (open > 0.0) {
		if (has_scorch) {
			vec2 burnt = textureLod(scorch_map, (root.xz - scorch_rect.xy) / scorch_rect.zw, 0.0).rg;
			open *= tall_grass ? 1.0 : 1.0 - smoothstep(0.15, 0.4, burnt.r + burnt.g);
		}
		m = marks_at(root.xz);
	}
	if (open <= 0.0) {
		VERTEX = (VIEW_MATRIX * vec4(root, 1.0)).xyz;
		NORMAL = vec3(0.0, 0.0, 1.0);
		v_albedo = vec3(0.0);
	} else {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 along = normalize(mat3(MODEL_MATRIX) * NORMAL);
		float rise = world.y - root.y;
		vec2 off = world.xz - root.xz;
		// Viento: la punta, más; cada brizna con su tiempo.
		float breeze = gust(root.xz);
		float sway = (sin(TIME * (wind_speed + CUSTOM0.x) + root.x * 0.6 + root.z * 0.4 + CUSTOM0.x * 5.0) * (0.25 + 0.6 * breeze) + breeze * 1.2) * wind_strength * up * up;
		off += vec2(0.87, 0.48) * sway * (tall_grass ? 1.0 : 0.35);
		// Hacia dónde y cuánto se tumba.
		vec2 lean = vec2(0.0);
		if (m.b > 0.01) {
			float angle = m.g * 2.0 * PI + (CUSTOM0.x - 0.5) * 1.2;
			lean += vec2(cos(angle), sin(angle)) * m.b;
		}
		for (int i = 0; i < trail_count; i++) {
			vec2 d = root.xz - trail[i].xy;
			float dist = length(d);
			if (dist < trail[i].z) {
				float k = (1.0 - dist / trail[i].z) * trail[i].w;
				lean += (dist > 0.001 ? d / dist : vec2(1.0, 0.0)) * min(k * 1.6, 1.0);
			}
		}
		// La onda expansiva lo tumba y lo devuelve.
		lean += blast_push(root.xz, 0.0) * 1.1;
		float flat_amount = min(length(lean), 1.0);
		// JUG-270: en un sendero (pasado muchas veces) el pasto queda gastado: más bajo.
		rise *= 1.0 - 0.55 * m.b * smoothstep(0.05, 0.2, m.r);
		if (flat_amount > 0.001) {
			vec2 dir = normalize(lean);
			float tilt = flat_amount * 1.35;
			off = off * (1.0 - 0.6 * flat_amount) + dir * rise * sin(tilt);
			rise *= cos(tilt);
			along = normalize(mix(along, vec3(dir.x, 0.15, dir.y), flat_amount));
		}
		world = root + vec3(off.x, rise, off.y);
		// Ancho: entre el lado propio de la brizna y el que mira a la cámara.
		vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
		float yaw = CUSTOM0.z * 2.0 * PI;
		vec3 side = normalize(mat3(MODEL_MATRIX) * vec3(-sin(yaw), 0.0, cos(yaw)));
		vec3 facing = cross(along, eye);
		facing = length(facing) > 0.05 ? normalize(facing) : side;
		facing *= dot(facing, side) < 0.0 ? -1.0 : 1.0;
		vec3 wide = normalize(mix(side, facing, 0.7));
		float pixel = far * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float half_width = max(CUSTOM0.w * WIDTH_MAX * (tall_grass ? 1.0 : 0.75) / sqrt(keep), pixel * 0.6);
		world += wide * UV.x * half_width * open;
		VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
		// Luz: sobre todo la del suelo, con algo de la cara de cada brizna (de lejos, solo la del suelo).
		vec3 face = normalize(cross(wide, along));
		face *= dot(face, eye) < 0.0 ? -1.0 : 1.0;
		float near = 1.0 - smoothstep(20.0, 70.0, far);
		vec3 ground_up = normalize(cross(MODEL_MATRIX[2].xyz, MODEL_MATRIX[0].xyz));
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(ground_up + face * 0.55 * near), 0.0)).xyz);
		// Color: el del lugar, con diferencias por mata y por brizna; pie oscuro y punta clara y algo amarilla.
		vec3 tone = grass_tone(root.xz);
		tone *= 0.8 + 0.5 * mix(0.5, CUSTOM0.x, 0.35 + 0.65 * near);
		tone = mix(tone, tone * vec3(1.45, 1.12, 0.8), up * up * 0.7);
		if (kind > 0.5) {
			vec3 straw = vec3(0.34, 0.27, 0.115) * (0.75 + 0.4 * CUSTOM0.x);
			tone = mix(tone, straw, (kind > 1.5 ? smoothstep(0.2, 0.7, up) * 0.85 : 0.6) * mix(0.45, 1.0, near));
		}
		tone *= COLOR.r * mix(tall_grass ? 0.42 : 0.6, 1.15, smoothstep(0.0, 0.75, up));
		// Aplastado: más oscuro y pajizo (las briznas dobladas y sucias de tierra).
		float lum = dot(tone, vec3(0.3, 0.55, 0.15));
		v_albedo = mix(tone, vec3(lum * 1.25, lum * 1.05, lum * 0.6) * 0.75, m.b * 0.7);
	}
}

void fragment() {
	ALBEDO = v_albedo;
	// Las dos caras con la misma luz (Godot da vuelta la normal de la cara de atrás).
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = v_albedo * 0.6;
}

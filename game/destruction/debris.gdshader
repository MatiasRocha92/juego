shader_type spatial;
render_mode cull_disabled;
// JUG-307: cascotes y escombros con el material de lo que se rompió. Una caja por instancia (MultiMesh), con las esquinas
// y los cantos comidos, y el dibujo de las texturas de la casa a su tamaño real: el tamaño sale de la transformación.
// COLOR: color de la cara de fuera (sRGB) y semilla en el alfa. INSTANCE_CUSTOM: clase + 10 × caras con ese color
// (0 ninguna, 1 las dos anchas, 2 una sola) y color de dentro (sRGB). Clases: DebrisLook.Kind.

uniform sampler2D brick_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D lump_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D slate_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D slate_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D thatch_detail : filter_linear_mipmap, repeat_enable;
// JUG-310: plantas ocultas (centro y coseno del giro; medio tamaño y componente z del eje x): lo de adentro no se dibuja.
const int MAX_CUTAWAYS = 8;
uniform int cut_count = 0;
uniform vec4 cut_centers[MAX_CUTAWAYS];
uniform vec4 cut_halves[MAX_CUTAWAYS];
uniform vec3 mortar : source_color = vec3(0.58, 0.56, 0.52);

const int LUMP = 0;
const int BRICK = 1;
const int WOOD = 2;
const int SLATE = 3;
const int METAL = 4;
const int THATCH = 5;

varying vec3 point;
varying flat vec3 face;
varying flat vec3 extent;
varying flat vec4 skin;
varying flat vec4 inside;

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float hash1(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash3(vec3(i, 1.0)).x, hash3(vec3(i + vec2(1.0, 0.0), 1.0)).x, f.x),
		mix(hash3(vec3(i + vec2(0.0, 1.0), 1.0)).x, hash3(vec3(i + vec2(1.0, 1.0), 1.0)).x, f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// ¿Un ladrillo suelto (entero o partido) y no un pedazo de pared?
bool is_single(vec3 size) {
	return size.x < 0.27 && size.y < 0.08 && size.z < 0.14;
}

bool is_cut(vec3 at) {
	for (int k = 0; k < cut_count; k++) {
		vec3 d = at - cut_centers[k].xyz;
		vec2 axis = vec2(cut_centers[k].w, cut_halves[k].w);
		vec3 local = vec3(dot(d.xz, axis), d.y, dot(d.xz, vec2(-axis.y, axis.x)));
		if (all(lessThan(abs(local), cut_halves[k].xyz))) {
			return true;
		}
	}
	return false;
}

void vertex() {
	vec3 size = max(vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)), vec3(0.0001));
	int kind = int(INSTANCE_CUSTOM.x + 0.5) % 10;
	vec3 side = VERTEX * 2.0;
	vec3 edge = step(vec3(0.99), abs(side));
	vec3 h = hash3(side * 17.3 + vec3(COLOR.a * 913.7) + 41.0);
	vec3 cut;
	if (kind == BRICK && is_single(size)) {
		cut = h * vec3(0.006, 0.005, 0.007);
		if (size.x < 0.2 && side.x > 0.0) {
			cut.x = h.x * min(0.05, size.x * 0.45);
		}
	} else if (kind == WOOD || kind == THATCH) {
		vec3 longest = step(vec3(max(size.x, max(size.y, size.z)) - 0.0001), size);
		cut = h * mix(min(size * 0.06, vec3(0.012)), min(size * 0.22, vec3(0.14)), longest);
	} else if (kind == SLATE || kind == METAL) {
		vec3 thin = step(size, vec3(min(size.x, min(size.y, size.z)) + 0.0001));
		cut = h * min(size * 0.3, vec3(0.14)) * (1.0 - thin);
	} else if (kind == BRICK) {
		cut = h * h * min(size * 0.2, vec3(0.13)) * step(vec3(0.3), size) + h * 0.01;
	} else {
		cut = h * min(size * 0.3, vec3(0.13));
	}
	point = VERTEX * size - sign(side) * edge * cut;
	VERTEX = point / size;
	face = NORMAL;
	extent = size;
	skin = vec4(to_linear(COLOR.rgb), COLOR.a);
	inside = vec4(INSTANCE_CUSTOM.x, to_linear(INSTANCE_CUSTOM.yzw));
	if (cut_count > 0 && is_cut(MODEL_MATRIX[3].xyz)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	int code = int(inside.x + 0.5);
	int kind = code % 10;
	int painted = code / 10;
	float seed = skin.a * 977.0;
	vec3 n = face;
	vec3 flat_normal = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	flat_normal *= dot(flat_normal, VIEW) < 0.0 ? -1.0 : 1.0;
	float thinnest = min(extent.x, min(extent.y, extent.z));
	bool wide = dot(abs(n), extent) < thinnest + 0.0001;
	bool outer = painted == 1 && wide || painted == 2 && wide && dot(n, vec3(1.0)) > 0.0;
	vec3 along = abs(n.y) > 0.99 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 up = cross(n, along);
	vec2 uv = vec2(dot(point, along), -dot(point, up));
	vec2 span = vec2(dot(extent, abs(along)), dot(extent, abs(up)));
	vec3 base = outer ? skin.rgb : inside.yzw;
	vec3 surface;
	vec3 bump = vec3(0.5, 0.5, 1.0);
	if (kind == BRICK && !outer) {
		vec2 at;
		vec3 detail;
		if (is_single(extent)) {
			// Uno de los ladrillos de la textura de la pared (8 por hilada, 26 hiladas), con sus manchas y su tono.
			float row = floor(hash1(seed + 3.0) * 26.0);
			float column = floor(hash1(seed + 7.0) * 8.0);
			at = vec2((column + 0.5 - 0.5 * mod(row, 2.0) + uv.x / 0.3) / 8.0, (row + 0.5 + uv.y / span.y * 0.8) / 26.0);
			detail = texture(brick_detail, at).rgb;
			// Argamasa pegada.
			float patch = value_noise(uv * 26.0 + seed) * 0.6 + value_noise(uv * 90.0 + seed) * 0.4;
			float stuck = smoothstep(0.5, 0.78, patch) * step(0.5, hash1(seed + 13.0)) * (abs(n.x) > 0.5 ? 0.0 : 0.55);
			detail.g = 1.0 - stuck;
		} else {
			at = uv / 2.0 + floor(vec2(hash1(seed), hash1(seed + 5.0)) * vec2(8.0, 13.0)) / vec2(8.0, 13.0);
			detail = texture(brick_detail, at).rgb;
		}
		bump = texture(brick_normal, at).rgb;
		surface = mix(mortar, base, detail.g) * pow(detail.r / 0.8, 2.2);
	} else if (kind == WOOD) {
		// Vetas a lo largo del lado mayor.
		bool turned = span.y > span.x;
		vec2 grain = turned ? uv.yx : uv;
		float across = turned ? span.x : span.y;
		float board = floor(hash1(seed) * 16.0);
		vec2 at = across < 0.16 ? vec2(grain.x / 2.0 + hash1(seed + 2.0), (board + 0.5 + grain.y / across * 0.8) / 16.0) : grain / 2.0;
		vec3 detail = texture(wood_detail, at).rgb;
		surface = mix(inside.yzw, base, detail.g) * pow(detail.r / 0.8, 2.2);
		if (max(span.x, span.y) < 0.14) {
			surface *= 0.8;
		}
	} else if (kind == SLATE) {
		vec2 at = uv / 2.1 + hash1(seed);
		surface = base * pow(texture(slate_detail, at).r / 0.8, 2.2);
		bump = texture(slate_normal, at).rgb;
	} else if (kind == METAL) {
		vec3 detail = texture(metal_detail, uv / 2.2 + hash1(seed)).rgb;
		surface = mix(vec3(0.07, 0.035, 0.02), base, detail.g) * pow(detail.r / 0.8, 2.2);
	} else if (kind == THATCH) {
		surface = base * pow(texture(thatch_detail, uv.yx / 2.0 + hash1(seed)).r / 0.8, 2.2);
	} else {
		surface = base * pow(texture(lump_detail, uv / 1.4 + hash1(seed)).r / 0.8, 2.2);
		surface *= 0.86 + 0.24 * hash1(seed + 11.0);
	}
	bump.xy = bump.xy * 2.0 - 1.0;
	bump.z = sqrt(max(0.0, 1.0 - dot(bump.xy, bump.xy)));
	mat3 frame = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	NORMAL = normalize(normalize(frame * along) * bump.x + normalize(frame * up) * bump.y + flat_normal * bump.z);
	ALBEDO = surface;
	ROUGHNESS = kind == METAL ? 0.7 : 0.94;
	SPECULAR = 0.3;
}

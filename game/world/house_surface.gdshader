shader_type spatial;
// JUG-306: superficie de un edificio (revoque, ladrillo, tablas, pizarra ondulada, chapa, paja…).
// La textura se proyecta según la cara, en el marco de la casa: a lo largo de la pared y hacia arriba, o a lo
// largo del alero y pendiente arriba en un faldón. Vale con cualquier giro y no necesita UV, así que las piezas
// rotas y las mallas fundidas (HouseFarProxy) salen iguales. Con `loose`, en el marco del trozo (escombros).
// detail: R brillo (0,8 = igual), G parte con el color de la casa (lo demás, `under`), B rugosidad.

uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D inner_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D inner_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.8);
uniform vec3 under : source_color = vec3(0.5);
uniform vec3 inner : source_color = vec3(0.86, 0.84, 0.78);
uniform vec3 dirt : source_color = vec3(0.26, 0.23, 0.18);
uniform float tile = 2.0;
uniform float inner_tile = 3.0;
uniform float metal = 0.0;
// Cuánto se ha comido el sol el color (0 = nuevo).
uniform float faded = 0.22;
// Suciedad y humedad junto al suelo de fuera (0 = nada), y su altura en el marco de la casa.
uniform float grime = 0.0;
uniform float ground_y = 0.0;
uniform bool loose = false;
// La segunda parte es del dibujo (la junta del ladrillo), no desgaste.
uniform bool regular = false;
uniform mat4 to_house = mat4(1.0);
// Plantas (x0, z0, x1, z1) cuyo lado de dentro lleva el enlucido interior.
uniform vec4 inside_a = vec4(0.0);
uniform vec4 inside_b = vec4(0.0);

varying vec3 house_point;
varying vec3 house_normal;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

bool within(vec2 p, vec4 area) {
	return p.x > area.x && p.x < area.z && p.y > area.y && p.y < area.w;
}

void vertex() {
	if (loose) {
		house_point = VERTEX;
		house_normal = NORMAL;
	} else {
		house_point = (to_house * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		house_normal = mat3(to_house) * (MODEL_NORMAL_MATRIX * NORMAL);
	}
}

void fragment() {
	vec3 n = normalize(house_normal);
	vec3 along = abs(n.y) > 0.99 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 up = cross(n, along);
	vec2 flat_uv = vec2(dot(house_point, along), -dot(house_point, up));
	vec2 probe = house_point.xz + n.xz * 0.16;
	bool indoors = !loose && abs(n.y) < 0.5 && (within(probe, inside_a) || within(probe, inside_b));
	vec3 detail;
	vec3 bump;
	vec3 base = color;
	vec3 below = under;
	vec2 dx = dFdx(flat_uv);
	vec2 dy = dFdy(flat_uv);
	if (indoors) {
		detail = textureGrad(inner_detail, flat_uv / inner_tile, dx / inner_tile, dy / inner_tile).rgb;
		bump = textureGrad(inner_normal, flat_uv / inner_tile, dx / inner_tile, dy / inner_tile).rgb;
		base = inner;
		below = inner;
	} else {
		detail = textureGrad(detail_map, flat_uv / tile, dx / tile, dy / tile).rgb;
		bump = textureGrad(normal_map, flat_uv / tile, dx / tile, dy / tile).rgb;
	}
	// Lo caído (revoque, pintura, óxido, musgo) va por zonas: unas paredes sanas y otras gastadas, sin repetirse.
	float worn = loose ? 1.0 : smoothstep(0.42, 0.72, noise(flat_uv * 0.32 + n.xz * 13.0 + 5.0) * 0.7 + noise(flat_uv * 1.1 + 2.0) * 0.3);
	float keep = regular ? detail.g : mix(1.0, detail.g, worn);
	vec3 aged = mix(base, vec3(dot(base, vec3(0.3, 0.59, 0.11)) * 0.92 + 0.02), indoors ? 0.0 : faded);
	vec3 surface = mix(below, aged, keep) * pow(mix(0.8, detail.r, regular ? 1.0 : 0.45 + 0.55 * max(worn, detail.g)) / 0.8, 2.2);
	// Manchas grandes: la pared no se ve igual en toda su altura.
	if (!loose) {
		surface *= 0.88 + 0.2 * noise(flat_uv * 0.55 + n.xz * 7.0);
		if (grime > 0.0 && !indoors) {
			surface *= 0.94 + 0.1 * noise(flat_uv * vec2(4.5, 0.22));
		}
	}
	if (grime > 0.0 && !loose && !indoors) {
		float height = house_point.y - ground_y;
		float rough = noise(flat_uv * vec2(1.6, 0.7)) * 0.6 + noise(flat_uv * 6.0) * 0.4;
		float amount = grime * smoothstep(1.15, 0.0, height + rough * 0.75);
		surface = mix(surface, surface * dirt * 2.6, clamp(amount, 0.0, 0.85));
	}
	bump.xy = bump.xy * 2.0 - 1.0;
	bump.z = sqrt(max(0.0, 1.0 - dot(bump.xy, bump.xy)));
	vec3 bent = normalize(along * bump.x + up * bump.y + n * bump.z);
	mat3 frame = loose ? mat3(MODEL_MATRIX) : transpose(mat3(to_house));
	NORMAL = normalize(mat3(VIEW_MATRIX) * (frame * bent));
	ALBEDO = surface;
	ROUGHNESS = max(detail.b, 0.62);
	METALLIC = metal * detail.g;
	SPECULAR = 0.35;
}

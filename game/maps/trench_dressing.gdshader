shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// JUG-319 (D633): terrones, pasto y ramitas de las trincheras (TrenchDressing). COLOR = color de la pieza × tono del vértice;
// alfa del vértice: 1 tierra (lleva la textura de la tierra), 0 planta.

uniform bool has_earth = false;
uniform sampler2D earth_albedo : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	if (COLOR.a > 0.5 && has_earth) {
		vec3 n = abs(world_normal);
		vec2 uv = n.y > n.x && n.y > n.z ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
		// El tono lo pone la pieza; la textura, el grano.
		float mean = dot(textureLod(earth_albedo, vec2(0.5), 10.0).rgb, vec3(0.333));
		base *= mix(0.45, 1.5, clamp(dot(texture(earth_albedo, uv / 0.7).rgb, vec3(0.333)) / max(mean, 0.02) * 0.5, 0.0, 1.0));
	}
	ALBEDO = base;
	ROUGHNESS = 0.97;
	SPECULAR = 0.2;
	// Las hojas se iluminan igual por los dos lados.
	if (!FRONT_FACING && COLOR.a < 0.5) {
		NORMAL = -NORMAL;
	}
}

shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://game/units/soldiers_v2/soldier_surface.gdshaderinc"

void fragment() {
	// Los mechones son tiras de dos caras con la normal de la piel: se iluminan igual de los dos lados.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 base = texture(albedo_map, UV).rgb;
	ALBEDO = base;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}

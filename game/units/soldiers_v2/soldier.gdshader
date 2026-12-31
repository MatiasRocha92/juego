shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://game/units/soldiers_v2/soldier_surface.gdshaderinc"

void fragment() {
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 base = texture(albedo_map, UV).rgb;
	ALBEDO = mix(base, base * tape_color.rgb * 1.3, step(0.5, COLOR.r));
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}

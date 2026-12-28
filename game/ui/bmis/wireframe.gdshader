// JUG-301: líneas y cajas del vehículo en el HUD: luz propia, se ven a través del modelo y lo de atrás más apagado.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

instance uniform vec4 tint : source_color = vec4(1.0);
uniform float near_depth = 10.0;
uniform float far_depth = 20.0;

void fragment() {
	float depth = clamp((-VERTEX.z - near_depth) / max(far_depth - near_depth, 0.01), 0.0, 1.0);
	ALBEDO = tint.rgb * mix(1.0, 0.3, depth);
	ALPHA = tint.a;
}

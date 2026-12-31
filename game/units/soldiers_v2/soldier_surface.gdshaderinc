// Soldado nuevo (JUG-348): atlas de color, relieve y ORM. COLOR: r = cinta (la pinta el juego), g y b = proyectiles que se pueden ocultar.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 tape_color : source_color = vec4(0.12, 0.37, 0.77, 1.0);
instance uniform vec2 hidden_rounds = vec2(0.0);

void vertex() {
	if (dot(COLOR.gb, hidden_rounds) > 0.5) {
		VERTEX = vec3(0.0);
	}
}

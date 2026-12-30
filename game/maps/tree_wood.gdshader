// JUG-276 y JUG-277: tronco y ramas de los árboles (tools/tree_grow.py). Se mueve igual que el follaje.
// Color de vértice: r = sombra propia, g = corteza vieja anaranjada (pino, arriba), b = madera viva (astillas del quiebre),
// a = hueso.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://game/maps/vegetation_wind.gdshaderinc"
#include "res://game/maps/tree_instance.gdshaderinc"

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_depth = 1.6;
uniform vec3 bark_tint : source_color = vec3(1.0);
uniform float bark_brightness = 1.0;
uniform float model_height = 8.0;
uniform vec3 old_bark : source_color = vec3(0.62, 0.36, 0.19);

varying float v_low;

void vertex() {
	float size2 = dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	vec3 push = (1.0 - loose) * tree_sway(MODEL_MATRIX[3].xz, clamp(VERTEX.y / model_height, 0.0, 1.1), model_height * sqrt(size2));
	v_low = VERTEX.y;
	VERTEX += (vec4(push, 0.0) * MODEL_MATRIX).xyz / size2;
	if (bone_hidden(COLOR.a)) {
		// JUG-331: sin lugar, la placa descarta el triángulo entero. Con el origen, los pocos que unen dos huesos (árbol ancho)
		// se estiraban como palos rectos hasta el pie.
		VERTEX = vec3(uintBitsToFloat(0x7fc00000u));
	}
}

void fragment() {
	vec3 color = texture(bark, UV).rgb * bark_tint * bark_brightness * bark_tone;
	// Menos anaranjada, con más contraste entre grietas y placas, y manchas grandes para que no se note la repetición.
	float grey = dot(color, vec3(0.33));
	color = mix(color, vec3(1.08, 0.98, 0.86) * grey, 0.45);
	color *= clamp(0.55 + grey * 3.2, 0.5, 1.5) * (1.0 + 0.16 * sin(v_low * 1.7 + UV.x * 1.9) + 0.1 * sin(v_low * 4.3 - UV.x * 3.1));
	grey = dot(color, vec3(0.33));
	color = mix(color, old_bark * (0.45 + grey * 2.4), COLOR.g * 0.85);
	// Musgo y humedad al pie.
	float damp = smoothstep(0.9, 0.0, v_low + (grey - 0.15) * 2.0) * (1.0 - COLOR.b);
	color = mix(color, vec3(0.07, 0.085, 0.03) + color * 0.35, damp * 0.45);
	// Madera viva: clara, con vetas a lo largo.
	float grain = 0.82 + 0.18 * sin(UV.x * 90.0 + sin(UV.y * 9.0) * 2.0);
	color = mix(color, vec3(0.50, 0.34, 0.19) * grain, COLOR.b);
	ALBEDO = color * COLOR.r;
	NORMAL_MAP = texture(bark_normal, UV).xyz;
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - COLOR.b);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}

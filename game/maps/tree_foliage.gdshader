// JUG-275 y JUG-276: follaje de los árboles (TreeModels): cada ramita real del modelo, en dos láminas cruzadas.
// Color de vértice: r = luz que le llega (menos hacia adentro), g = cuánto la mueve el viento, b = azar de la ramita, a = hueso.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_prepass_alpha;

#include "res://game/maps/vegetation_wind.gdshaderinc"
#include "res://game/maps/tree_instance.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;
uniform float relief_strength = 0.7;
uniform vec3 tint : source_color = vec3(1.0);
uniform float brightness = 1.0;
uniform float saturation = 0.85;
uniform float wind = 0.07;
uniform float model_height = 8.0;

varying vec3 v_normal;
varying float v_tone;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float size2 = dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	float shake = blast_shake(root.xz);
	// Temblor de cada ramita, más fuerte en las ráfagas y al pasar la onda.
	float phase = COLOR.b * 40.0 + world.x * 0.7 + world.z * 0.5;
	float quick = sin(TIME * (2.4 + 9.0 * step(0.02, shake)) + phase);
	float slow = sin(TIME * 1.3 + phase * 0.6);
	float force = wind * (0.4 + 0.9 * gust(root.xz)) + shake * 0.22;
	vec3 push = vec3(slow + quick * 0.5, quick * 0.6, slow * 0.6 - quick * 0.5) * force * COLOR.g;
	push *= 1.0 - loose;
	push += (1.0 - loose) * tree_sway(root.xz, clamp(VERTEX.y / model_height, 0.0, 1.1), model_height * sqrt(size2));
	VERTEX += (vec4(push, 0.0) * MODEL_MATRIX).xyz / size2;
	if (COLOR.b < leaf_loss || bone_hidden(COLOR.a)) {
		VERTEX = vec3(0.0);
	}
	v_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Dentro de la copa, zonas apenas más amarillas o más oscuras.
	v_tone = sin(VERTEX.x * 1.3 + leaf_tone.r * 40.0) * sin(VERTEX.y * 1.1 + leaf_tone.b * 40.0) * 0.5;
}

void fragment() {
	vec4 leaf = texture(atlas, UV);
	// De lejos el promedio de la textura adelgaza las hojas: se compensa para que la copa no se ralee.
	float level = max(textureQueryLod(atlas, UV).x, 0.0);
	ALPHA = leaf.a * (1.0 + level * 0.14);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	// De lejos la sombra entre las hojas se promedia: se marca más para que la copa no quede como una lámina lisa.
	leaf.rgb *= mix(1.0, clamp(dot(leaf.rgb, vec3(3.6)), 0.55, 1.35), 0.6);
	vec3 color = leaf.rgb * tint * leaf_tone * brightness * (1.0 + v_tone * 0.2 + (COLOR.b - 0.5) * 0.3);
	color.r *= 1.0 + v_tone * 0.3 + (COLOR.b - 0.5) * 0.2;
	color = mix(vec3(dot(color, vec3(0.3, 0.55, 0.15))), color, saturation);
	ALBEDO = color * COLOR.r;
	// La normal de la copa (igual de los dos lados) más la de cada hoja, horneada. Los ejes de la lámina salen de las
	// derivadas de la posición y de la UV.
	vec2 bump = (texture(relief, UV).xy * 2.0 - 1.0) * relief_strength;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	float side = sign(ux.x * uy.y - uy.x * ux.y);
	vec3 along = normalize((px * uy.y - py * ux.y) * side + 1e-9);
	vec3 upward = -normalize((py * ux.x - px * uy.x) * side + 1e-9);
	NORMAL = normalize(v_normal + along * bump.x + upward * bump.y);
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	// La luz que atraviesa la hoja.
	BACKLIGHT = color * vec3(1.0, 1.05, 0.45) * COLOR.r;
}

shader_type spatial;
// JUG-232: onda de choque de la explosión de un vehículo. Una esfera (VehicleDamageEffects la agranda ~4 cuadros a
// la velocidad del sonido) que no se ve como superficie: en el borde (donde la cáscara se ve de canto) desvía lo que
// hay detrás (refracción del aire comprimido, como en los videos de drones: un anillo que «tiembla» y se aleja) y
// deja un velo blanco muy tenue en los primeros cuadros (nube de condensación de la sobrepresión, breve).
// strength: 0–1 (se apaga al alejarse), condensation: 0–1.
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

global uniform vec3 day_light;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.0;
uniform float condensation = 0.0;
// Desvío máximo en la pantalla (fracción del ancho).
uniform float max_offset = 0.012;

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	// Cáscara: fuerte de canto, nada de frente.
	float rim = 1.0 - facing;
	float ring = smoothstep(0.35, 0.85, rim) * (1.0 - smoothstep(0.97, 1.0, rim));
	vec2 n2 = normalize(NORMAL.xy + vec2(0.0001));
	vec2 offset = n2 * ring * strength * max_offset;
	vec3 behind = textureLod(screen_texture, SCREEN_UV - offset, 0.0).rgb;
	// Velo de condensación: blanco grisáceo, más en el borde.
	float veil = condensation * ring * 0.12;
	ALBEDO = mix(behind, vec3(0.92, 0.93, 0.95) * day_light, veil);
	ALPHA = clamp(max(ring * strength, veil), 0.0, 1.0);
}

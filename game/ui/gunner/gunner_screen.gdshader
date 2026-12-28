shader_type canvas_item;
// JUG-299: la pantalla del monitor del artillero. Toma lo que dibujó la cámara y lo muestra como cámara de día, térmica
// (gris; lo caliente, blanco o negro) o nocturna (verde), con el grano y las líneas de una pantalla.
// JUG-300: además falla con cada tiro y se ondula al girar (SightEffects pone los valores), y la térmica realza los bordes.

uniform sampler2D view_tex : hint_screen_texture, filter_linear;
uniform int mode = 1; // 0 día, 1 térmica, 2 noche
uniform bool black_hot = false;
// Grano que aumenta con el aumento digital.
uniform float grain = 0.03;
uniform float seed = 0.0;
uniform float signal_loss : hint_range(0.0, 1.0) = 0.0;
// Parte de la ventana que ocupa la pantalla en reposo (origen y tamaño, 0–1): la imagen se mueve junto con el monitor.
uniform vec4 view_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float flash = 0.0;
uniform float dark = 0.0;
uniform float wash = 0.0;
uniform float roll = 0.0;
uniform float snow = 0.0;
// Fracción del ancho.
uniform float jitter = 0.0;
uniform vec2 smear = vec2(0.0);
// JUG-314: cámara nocturna. Ganancia del tubo (1 en reposo) y encandilamientos: x, y (0–1), fuerza, semilla
// (−1: un fuego, con halo que tiembla).
uniform float tube_gain = 1.0;
uniform vec4 flares[8];
uniform vec3 tube_color = vec3(0.14, 1.0, 0.34);

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Ruido suave en una dirección: franjas a lo ancho de la pantalla.
float bands(float y, float t) {
	float i = floor(y);
	float f = fract(y);
	return mix(hash(vec2(i, t)), hash(vec2(i + 1.0, t)), f * f * (3.0 - 2.0 * f)) - 0.5;
}

vec3 look(vec2 at) {
	return texture(view_tex, view_rect.xy + clamp(at, 0.0, 1.0) * view_rect.zw).rgb;
}

float thermal(vec3 c) {
	float hot = max(min(c.r, c.b) - c.g, 0.0);
	float luma = dot(c, vec3(0.3, 0.55, 0.15));
	// El campo queda en grises; el fuego y los fogonazos se van a blanco.
	float ground = 0.05 + 0.60 * smoothstep(0.0, 0.70, luma);
	float fire = smoothstep(0.90, 1.0, max(c.r, c.g)) * step(c.b, c.r + 0.02);
	float body = hot * 1.12;
	return clamp(mix(ground, 1.0, max(fire * 0.8, 0.0)) * (1.0 - smoothstep(0.02, 0.25, hot)) + body, 0.0, 1.0);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE / view_rect.zw;
	vec2 at = UV;
	at.y = fract(at.y + roll);
	float tick = floor(seed * 24.0);
	// Cada línea se corre un poco: los bordes verticales se ondulan.
	at.x += jitter * (sin(at.y * 74.0 + seed * 21.0) * 0.55 + bands(at.y * 46.0, tick) * 1.1);
	vec3 color = look(at);
	vec2 cell = floor(UV / px / 1.5);
	float noise = hash(cell + seed * 61.7) - 0.5;
	float streak = bands(at.y * 11.0 + seed * 0.7, 3.0);
	float moving = clamp(length(smear) / 0.012, 0.0, 1.0);
	vec2 along = max(abs(smear), px * vec2(1.3, 0.0)) * vec2(1.0, sign(smear.x * smear.y + 0.0001));
	vec2 across = vec2(0.0, px.y * 1.3);
	if (mode == 1) {
		// Apenas borroso, como un sensor de menos resolución; al girar, la imagen se arrastra.
		float t = thermal(color) * 0.4;
		t += (thermal(look(at + along)) + thermal(look(at - along)) + thermal(look(at + across)) + thermal(look(at - across))) * 0.15;
		// Realce de bordes: cada cosa se separa de lo que tiene alrededor.
		vec2 wide = px * 7.0;
		float around = (thermal(look(at + wide)) + thermal(look(at - wide)) + thermal(look(at + wide * vec2(1.0, -1.0)))
			+ thermal(look(at + wide * vec2(-1.0, 1.0))) + thermal(look(at + vec2(wide.x * 1.6, 0.0))) + thermal(look(at - vec2(wide.x * 1.6, 0.0)))) / 6.0;
		t += (t - around) * 0.55 * (1.0 - wash * 0.8) * (1.0 - moving * 0.6);
		t = clamp(t, 0.0, 1.0);
		t = black_hot ? 0.92 - t * 0.9 : t;
		// Después del tiro vuelve lavada.
		t = mix(t, 0.50 + (t - 0.42) * 0.30, wash * 0.85);
		t += streak * (0.018 + 0.05 * moving + 0.06 * wash);
		t += (hash(vec2(cell.x, 5.0)) - 0.5) * 0.010;
		color = vec3(t + noise * grain * (1.6 + wash)) * vec3(0.97, 1.0, 0.98);
	} else if (mode == 2) {
		color = color * 0.6 + (look(at + along) + look(at - along)) * 0.2;
		float luma = dot(color, vec3(0.45, 0.5, 0.05));
		// Lo que arde satura el tubo aunque sea naranja.
		luma = max(luma, smoothstep(0.86, 1.0, color.r) * color.r);
		luma = mix(luma, 0.45 + (luma - 0.4) * 0.35, wash * 0.7);
		float aspect = px.y / px.x;
		float haze = 0.0;
		float lit = 0.0;
		float dim = 0.0;
		for (int i = 0; i < 8; i++) {
			float power = flares[i].z;
			if (power <= 0.002) {
				continue;
			}
			vec2 from = (UV - flares[i].xy) * vec2(aspect, 1.0);
			float r = length(from);
			if (flares[i].w < 0.0) {
				haze += min(power * 1.7, 0.48) * exp(-r * 3.6 / (0.12 + power)) + 0.10 * power * exp(-r * r * 3.0);
				lit += 1.1 * power * exp(-length(from * vec2(0.7, 2.0)) * 2.6);
				continue;
			}
			// Resplandor ancho sobre toda la imagen, corona cerca y luz sobre el terreno (más a lo ancho que a lo alto).
			// JUG-315: el centro brilla más y lejos de él la imagen se oscurece (el tubo se cierra por ese brillo).
			haze += power * (0.16 * exp(-r * r * 5.0) + 1.5 * exp(-r * 8.0 / (0.35 + power)));
			lit += power * exp(-length(from * vec2(0.8, 2.6)) * 3.2);
			dim = max(dim, min(power * 1.6, 1.0) * smoothstep(0.10 + 0.22 * power, 0.42 + 0.3 * power, r));
			// Reflejo entre las lentes: una mancha redonda debajo, espejada.
			vec2 ghost = vec2(0.47, 0.73) - (flares[i].xy - 0.5) * 0.6;
			float g = length((UV - ghost) * vec2(aspect, 1.0)) / (0.045 + 0.02 * power);
			haze += power * 0.4 * (1.0 - smoothstep(0.55, 1.35, g)) * (0.7 + 0.5 * exp(-g * g * 3.0));
		}
		luma = luma * (1.0 + 2.6 * lit) * (1.0 - 0.8 * dim * (1.0 - smoothstep(0.8, 1.0, luma))) + haze;
		// El grano crece cuando el tubo se cierra: queda menos imagen.
		float glow = luma + noise * grain * mix(3.4, 2.2, tube_gain) + streak * 0.05 * moving;
		color = tube_color * min(glow, 1.0) + (vec3(1.0) - tube_color) * smoothstep(0.62, 1.05, glow);
		// Borde redondo del tubo: oscurece las esquinas.
		float rim = length((UV - 0.5) * vec2(aspect, 1.0));
		color *= mix(1.0, 0.22, smoothstep(0.60, 0.82, rim));
	} else {
		color = color * 0.6 + (look(at + along) + look(at - along)) * 0.2;
		color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, 0.88) + noise * grain * 0.6;
	}
	vec3 burn = mode == 2 ? vec3(0.75, 1.0, 0.78) : vec3(0.97, 0.97, 0.92);
	color = mix(color, burn * mix(0.95, 0.75, UV.y), clamp(flash, 0.0, 1.0));
	color *= 1.0 - dark * 0.96;
	// Franja de nieve en la costura del salto y otra más fina.
	float seam = fract(1.0 - roll);
	float band = max(1.0 - smoothstep(0.045, 0.06, abs(UV.y - seam)), 1.0 - smoothstep(0.02, 0.03, abs(UV.y - fract(seam + 0.42))));
	color = mix(color, vec3(step(0.55, hash(floor(cell * vec2(0.5, 1.0)) + seed * 83.0)) * 0.6), band * snow);
	float line = 0.965 + 0.035 * sin(UV.y / px.y * 3.14159);
	vec2 edge = UV * (1.0 - UV);
	float vignette = mix(0.72, 1.0, smoothstep(0.0, 0.10, edge.x * edge.y * 4.0));
	color *= line * vignette;
	color = mix(color, vec3(hash(cell + seed * 97.0) * 0.55), signal_loss);
	COLOR = vec4(color, 1.0);
}

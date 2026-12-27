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
		float luma = pow(dot(color, vec3(0.45, 0.5, 0.05)), 0.8);
		luma = mix(luma, 0.45 + (luma - 0.4) * 0.35, wash * 0.7);
		float glow = luma * 0.95 + noise * grain * 4.0 + streak * 0.05 * moving;
		color = vec3(0.16, 1.0, 0.30) * glow + vec3(0.6, 0.35, 0.6) * smoothstep(0.75, 1.1, glow);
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

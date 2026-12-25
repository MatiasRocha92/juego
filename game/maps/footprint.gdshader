shader_type spatial;
// JUG-271 (D531): pisada de bota en barro o tierra blanda. Multiplica lo que ya está dibujado: vale sobre cualquier suelo.
// El hueco se calcula acá (suela, taco y dibujo) y se sombrea con el sol real: el borde que mira al sol se aclara y el
// otro se oscurece, así se lee hundido. Lejos se apaga (FADE) y la malla se esconde.
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

// Hacia el sol en xz, dividido por su altura (lo pone Footprints).
uniform vec2 sun_slope = vec2(0.6, 0.3);
uniform float fade_from = 28.0;
uniform float fade_to = 45.0;
// Hondo de la pisada en el barro (m) y cuánto oscurece el fondo (mojado y apisonado).
uniform float depth_m = 0.034;
uniform float dark : hint_range(0.0, 1.0) = 0.5;

// Medidas del rectángulo en metros (ancho, largo): las mismas que Footprints.SIZE.
const vec2 SIZE_M = vec2(0.22, 0.42);

varying vec2 v_m;
varying vec2 v_axis_x;
varying vec2 v_axis_z;
varying float v_strength;
varying float v_foot;
varying float v_seed;
varying float v_fade;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 view = VIEW_MATRIX * vec4(world, 1.0);
	float dist = length(view.xyz);
	v_fade = 1.0 - smoothstep(fade_from, fade_to, dist);
	// Un poco hacia la cámara: no se entierra en la malla del suelo y en pantalla queda en el mismo lugar.
	view.xyz *= 1.0 - min(0.035 + dist * 0.002, 0.12) / max(dist, 0.2);
	VERTEX = v_fade > 0.0 ? view.xyz : vec3(0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	v_m = (UV - 0.5) * SIZE_M;
	v_axis_x = normalize(MODEL_MATRIX[0].xz);
	v_axis_z = normalize(MODEL_MATRIX[2].xz);
	v_strength = INSTANCE_CUSTOM.r;
	v_foot = INSTANCE_CUSTOM.g;
	v_seed = INSTANCE_CUSTOM.b;
}

// Distancia a una elipse, aproximada, en metros (negativa adentro).
float ellipse(vec2 p, vec2 c, vec2 r) {
	vec2 q = (p - c) / r;
	return (length(q) - 1.0) * min(r.x, r.y);
}

float smooth_min(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// Altura del suelo en el punto p de la pisada (0 = suelo, −1 = fondo, + = barro que se levanta al borde).
// La punta mira a −y. `lugs`: cuánto dibujo de la suela queda.
float print_height(vec2 p, float lugs) {
	// Borde irregular: el barro no copia la suela perfecta.
	p.x += 0.004 * sin(p.y * 70.0 + v_seed * 40.0);
	p.y += 0.004 * sin(p.x * 90.0 + v_seed * 90.0);
	p.x *= v_foot;
	float ball = ellipse(p, vec2(0.004, -0.065), vec2(0.052, 0.088));
	float heel = ellipse(p, vec2(-0.003, 0.098), vec2(0.037, 0.046));
	float arch = ellipse(p, vec2(0.008, 0.03), vec2(0.028, 0.07));
	float d = smooth_min(smooth_min(ball, heel, 0.01), arch + 0.004, 0.02);
	float inside = 1.0 - smoothstep(-0.012, 0.004, d);
	// Dibujo: barras de través en la planta y el taco; el puente queda liso.
	float bars = smoothstep(0.2, 0.55, abs(fract(p.y / 0.026 + abs(p.x) * 6.0) - 0.5) * 2.0);
	float tread = inside * bars * smoothstep(-0.006, -0.016, min(ball, heel));
	float rim = exp(-pow((d - 0.013) / 0.010, 2.0));
	return -inside + tread * 0.35 * lugs + rim * 0.38;
}

void fragment() {
	float pixel = max(length(dFdx(v_m)), length(dFdy(v_m)));
	// El dibujo de la suela se pierde antes que la forma (si no, parpadea).
	float lugs = 1.0 - smoothstep(0.004, 0.010, pixel);
	float e = clamp(pixel, 0.002, 0.012);
	float h = print_height(v_m, lugs);
	vec2 slope = vec2(print_height(v_m + vec2(e, 0.0), lugs) - h, print_height(v_m + vec2(0.0, e), lugs) - h) / e * depth_m;
	vec2 world_slope = slope.x * v_axis_x + slope.y * v_axis_z;
	float light = clamp(1.0 - dot(world_slope, sun_slope) * 0.75, 0.45, 1.45);
	// De media distancia el relieve ya no se distingue: el fondo oscurece un poco más para que la fila se siga leyendo.
	float ground = 1.0 - mix(dark, min(dark * 1.4, 0.75), smoothstep(0.006, 0.018, pixel)) * clamp(-h, 0.0, 1.0);
	// En el borde del rectángulo no cambia nada.
	vec2 edge = smoothstep(vec2(0.0), vec2(0.015), SIZE_M * 0.5 - abs(v_m));
	ALBEDO = vec3(mix(1.0, light * ground, v_strength * v_fade * edge.x * edge.y));
}

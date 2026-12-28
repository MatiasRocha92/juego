shader_type spatial;
// JUG-229: destello del impacto de un proyectil contra el metal, «como el flash de una foto pero del color de la
// explosión» (dibujos/impactos-en-blindado.png, abajo a la izquierda): dura 1–3 cuadros y aclara toda la pantalla
// con un velo del color de la explosión, más fuerte alrededor del impacto (halo grande en pantalla). Es un solo
// cuadrado que cubre la pantalla (VehicleDamageEffects lo enciende solo los cuadros del destello). La luz del
// entorno la pone una OmniLight3D breve aparte.
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// JUG-314: con la cámara nocturna del artillero (NightVision), cuántas veces más brilla lo que arde; 0: apagada.
global uniform float night_gain;
// Punto del destello (mundo), fuerza de este cuadro (0: apagado) y radio del halo (m).
uniform vec3 flash_pos = vec3(0.0);
uniform float strength = 0.0;
uniform float radius_m = 4.0;
uniform vec3 flash_color = vec3(1.0, 0.62, 0.25);
uniform vec3 core_color = vec3(1.0, 0.93, 0.78);
// Velo parejo de toda la pantalla por unidad de fuerza.
uniform float veil = 0.05;
// JUG-231: brillo del núcleo blanco del halo (los impactos de bala lo bajan: la forma la da la bola de destello).
uniform float core_gain = 1.6;

varying vec2 v_ndc;
varying flat vec3 v_center;

void vertex() {
	// QuadMesh de 1 × 1: cubre la pantalla.
	v_ndc = VERTEX.xy * 2.0;
	POSITION = vec4(v_ndc, 0.0, 1.0);
	vec4 view = VIEW_MATRIX * vec4(flash_pos, 1.0);
	if (view.z < -0.05) {
		vec4 clip = PROJECTION_MATRIX * view;
		// x, y del centro en pantalla; z: radio del halo en unidades de pantalla (alto).
		v_center = vec3(clip.xy / clip.w, radius_m * PROJECTION_MATRIX[1][1] / -view.z);
	} else {
		// Detrás de la cámara: solo el velo.
		v_center = vec3(0.0, 0.0, -1.0);
	}
}

void fragment() {
	float aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
	float halo = 0.0;
	float core = 0.0;
	if (v_center.z > 0.0) {
		vec2 d = (v_ndc - v_center.xy) * vec2(aspect, 1.0);
		float q = dot(d, d) / (v_center.z * v_center.z);
		halo = exp(-q * 0.6) * 0.7 + exp(-q * 0.08) * 0.18;
		core = exp(-q * 5.0);
	}
	vec3 color = flash_color * (veil + halo) + core_color * core * core_gain;
	ALBEDO = color * strength * max(night_gain * 0.5, 1.0);
	ALPHA = 1.0;
}

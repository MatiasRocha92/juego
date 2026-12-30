class_name TacticalCamera
extends Node3D

## Cámara táctica con perspectiva (D195, estilo RTS de escuadras). El nodo es el pivote sobre el
## suelo; la cámara hija lo mira desde `distance` metros. Al acercar baja la inclinación para ver
## a los soldados más de frente. WASD desplaza, Q/E rota y la rueda cambia el zoom.
##
## JUG-323 (como en Company of Heroes): con la rueda apretada, arrastrar gira la vista a los lados y la inclina
## arriba y abajo. La inclinación elegida se suma a la del zoom (`tilt_degrees`) y queda. Dos toques a la rueda
## sin arrastrar vuelven a la vista normal.

const PAN_SPEED: float = 25.0
## Distancia con la que el desplazamiento va a PAN_SPEED; más lejos, más rápido.
const REFERENCE_DISTANCE: float = 34.0
const ROTATE_SPEED_DEG: float = 90.0
const ZOOM_STEP: float = 1.15
const FOV_DEG: float = 40.0
const MIN_DISTANCE: float = 12.0
const MAX_DISTANCE: float = 75.0
## Con 1600×900 un soldado de pie mide ≈ 65 px en el centro de la pantalla.
const DEFAULT_DISTANCE: float = 34.0
## Inclinación hacia abajo en el zoom más cercano y en el más lejano.
const NEAR_PITCH_DEG: float = 42.0
const FAR_PITCH_DEG: float = 60.0
## JUG-324: alejamiento máximo en la partida (`max_distance`); más allá de MAX_DISTANCE la rueda va con FAR_ZOOM_STEP.
const BATTLE_MAX_DISTANCE: float = 250.0
## Hasta dónde se puede inclinar a mano. En 0° mira horizontal, como una persona parada; en negativo, hacia arriba.
const MIN_PITCH_DEG: float = -15.0
const MAX_PITCH_DEG: float = 88.0
## Grados por píxel arrastrado (de los de la interfaz, no de la pantalla).
const DRAG_YAW_DEG: float = 0.3
const DRAG_PITCH_DEG: float = 0.2
## Arrastre, en píxeles, desde el que apretar la rueda deja de ser un toque.
const TAP_SLACK_PX: float = 4.0
const DOUBLE_TAP_MSEC: int = 400
## La cámara nunca queda a menos de esto sobre el terreno que tiene debajo: la altura de los ojos de una persona.
const GROUND_CLEARANCE: float = 1.7
## Alcance de las sombras: SHADOW_BASE_M de cerca y, al alejarse, lo que haga falta para que lleguen al centro.
const SHADOW_BASE_M: float = 100.0
const SHADOW_PER_DISTANCE: float = 1.6
const SHADOW_MAX_M: float = 500.0
## Vista de las herramientas de captura antiguas (ortográfica a 45°).
const ORTHOGRAPHIC_PITCH_DEG: float = 45.0

## JUG-184: alejamiento máximo (el creador de mapas lo sube en los mapas grandes; la partida usa BATTLE_MAX_DISTANCE).
var max_distance: float = MAX_DISTANCE
## JUG-185: más allá de MAX_DISTANCE la cámara se va poniendo cenital hasta esta
## inclinación en `max_distance`, y cada paso de la rueda aleja o acerca FAR_ZOOM_STEP.
var overview_pitch_deg: float = FAR_PITCH_DEG
const FAR_ZOOM_STEP: float = 1.25

## JUG-297: fracción del alto de la pantalla que sube el pivote respecto del centro (la consola del HUD tapa la
## parte de abajo). 0: en el centro.
var view_bias: float = 0.0:
	set(value):
		view_bias = value
		if is_node_ready():
			_place_camera()

## Límite del pivote: medio lado del área jugable, en metros.
@export var bounds_half_extent: float = 32.0

@onready var camera: Camera3D = $Camera

## JUG-120: sacudidas pendientes ([fuerza (m), segundos hasta que llegue]) y la que está en curso.
const SHAKE_SECONDS: float = 0.7
var _pending_shakes: Array[Vector2] = []
## JUG-299: falso mientras otra vista usa WASD, Q, E y la rueda.
var input_enabled: bool = true:
	set(value):
		input_enabled = value
		if not value:
			_end_drag()
		_update_shadows()
## Grados que el jugador sumó a la inclinación del zoom.
var tilt_degrees: float = 0.0:
	set(value):
		tilt_degrees = value
		if is_node_ready():
			_place_camera()
## (Vector3) -> float: alto del terreno en un punto (sin valor: suelo plano en y = 0).
var ground_height: Callable
var _dragging: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _drag_travel: float = 0.0
var _last_tap_msec: int = -DOUBLE_TAP_MSEC
## El sol cuyas sombras se alargan al alejarse (null: no se tocan).
var sun: DirectionalLight3D
## Lo que se subió la cámara para no quedar dentro de una loma.
var _lift: float = 0.0
var _shake: float = 0.0
var _shake_age: float = 0.0
var _shake_offset := Vector3.ZERO

## Distancia de la cámara al pivote, en metros.
var distance: float = DEFAULT_DISTANCE:
	set(value):
		distance = value
		if is_node_ready():
			_place_camera()


func _ready() -> void:
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = FOV_DEG
	_place_camera()


func _process(delta: float) -> void:
	if input_enabled:
		_read_keys(delta)
	_update_lift()
	_update_shake(delta)


func _notification(what: int) -> void:
	# En pausa, sin foco o al salir no llega el aviso de que se soltó la rueda.
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		_end_drag()


func _read_keys(delta: float) -> void:
	var direction := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		direction.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		direction.y += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		direction.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		direction.x += 1.0
	pan(direction, delta)

	if Input.is_physical_key_pressed(KEY_Q):
		rotate_yaw(ROTATE_SPEED_DEG * delta)
	if Input.is_physical_key_pressed(KEY_E):
		rotate_yaw(-ROTATE_SPEED_DEG * delta)


## JUG-120: sacude la cámara `strength` m (la onda de una explosión) dentro de `delay` s.
func add_shake(strength: float, delay: float = 0.0) -> void:
	_pending_shakes.append(Vector2(strength, delay))


func shake_strength() -> float:
	return _shake * maxf(1.0 - _shake_age / SHAKE_SECONDS, 0.0)


func _update_shake(delta: float) -> void:
	var i := 0
	while i < _pending_shakes.size():
		_pending_shakes[i].y -= delta
		if _pending_shakes[i].y <= 0.0:
			# Se suma a lo que quede de la anterior, sin pasar de 1,5 m.
			_shake = minf(shake_strength() + _pending_shakes[i].x, 1.5)
			_shake_age = 0.0
			_pending_shakes.remove_at(i)
		else:
			i += 1
	camera.position -= _shake_offset
	_shake_offset = Vector3.ZERO
	var amount := shake_strength()
	if amount <= 0.001:
		return
	_shake_age += delta
	# Temblor rápido que se apaga (no ruido: dos senos desfasados).
	var phase := _shake_age * 38.0
	_shake_offset = Vector3(sin(phase * 1.13), sin(phase * 1.71 + 1.3), 0.0) * amount
	camera.position += _shake_offset


## Con la rueda apretada, el movimiento del ratón es de la cámara esté donde esté el puntero.
func _input(event: InputEvent) -> void:
	if not _dragging:
		return
	if event is InputEventMouseMotion:
		drag((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
		var tapped := _drag_travel < TAP_SLACK_PX
		_end_drag()
		if tapped:
			_tap()
		get_viewport().set_input_as_handled()


func is_dragging() -> bool:
	return _dragging


## Gira e inclina según `motion` (px): a los lados, la vista gira; hacia arriba, mira más de frente; hacia abajo,
## más desde arriba.
func drag(motion: Vector2) -> void:
	_drag_travel += motion.length()
	rotate_yaw(-motion.x * DRAG_YAW_DEG)
	# El tope se aplica a lo que se ve: al volver, responde enseguida.
	var wanted := clampf(pitch_degrees() + motion.y * DRAG_PITCH_DEG, MIN_PITCH_DEG, MAX_PITCH_DEG)
	tilt_degrees = wanted - _zoom_pitch_degrees()


## La inclinación del zoom y el norte arriba.
func reset_view() -> void:
	tilt_degrees = 0.0
	rotation.y = 0.0


func _begin_drag(at: Vector2) -> void:
	_dragging = true
	_drag_start = at
	_drag_travel = 0.0
	# Con el puntero capturado se puede girar sin topar con el borde de la pantalla.
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if get_viewport() != null:
			get_viewport().warp_mouse(_drag_start)


func _tap() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_tap_msec < DOUBLE_TAP_MSEC:
		reset_view()
		_last_tap_msec = -DOUBLE_TAP_MSEC
	else:
		_last_tap_msec = now


func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(-1)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_begin_drag(event.position)


## Desplaza el pivote en el plano del suelo, relativo a la orientación actual.
func pan(direction: Vector2, delta: float) -> void:
	if direction == Vector2.ZERO:
		return
	var world_direction := Vector3(direction.x, 0.0, direction.y).normalized().rotated(Vector3.UP, rotation.y)
	position += world_direction * PAN_SPEED * (distance / REFERENCE_DISTANCE) * delta
	position.x = clampf(position.x, -bounds_half_extent, bounds_half_extent)
	position.z = clampf(position.z, -bounds_half_extent, bounds_half_extent)


## Pone el pivote sobre `point` (el minimapa, D122), dentro de los límites.
func center_on(point: Vector3) -> void:
	position.x = clampf(point.x, -bounds_half_extent, bounds_half_extent)
	position.z = clampf(point.z, -bounds_half_extent, bounds_half_extent)


func rotate_yaw(degrees: float) -> void:
	rotation.y = wrapf(rotation.y + deg_to_rad(degrees), -PI, PI)


## Pasos positivos acercan y negativos alejan.
func zoom(steps: int) -> void:
	var step := FAR_ZOOM_STEP if distance > MAX_DISTANCE or (steps < 0 and distance >= MAX_DISTANCE) else ZOOM_STEP
	distance = clampf(distance * pow(step, -steps), MIN_DISTANCE, maxf(max_distance, MIN_DISTANCE))


## Inclinación hacia abajo: la del zoom más la que puso el jugador.
func pitch_degrees() -> float:
	if tilt_degrees == 0.0:
		return _zoom_pitch_degrees()
	return clampf(_zoom_pitch_degrees() + tilt_degrees, MIN_PITCH_DEG, MAX_PITCH_DEG)


## Inclinación para la distancia actual (más lejos, más cenital).
func _zoom_pitch_degrees() -> float:
	if distance > MAX_DISTANCE and max_distance > MAX_DISTANCE:
		var far := clampf((distance - MAX_DISTANCE) / (max_distance - MAX_DISTANCE), 0.0, 1.0)
		return lerpf(FAR_PITCH_DEG, overview_pitch_deg, far)
	var t := clampf(inverse_lerp(MIN_DISTANCE, MAX_DISTANCE, distance), 0.0, 1.0)
	return lerpf(NEAR_PITCH_DEG, FAR_PITCH_DEG, t)


## JUG-185: distancia a la que un rectángulo de `width` × `depth` m centrado en el pivote entra entero en la
## pantalla mirando casi desde arriba (con la proporción actual de la ventana).
func fit_distance(width: float, depth: float) -> float:
	var half_v := tan(deg_to_rad(FOV_DEG) * 0.5)
	var aspect := 16.0 / 9.0
	var viewport := get_viewport()
	if viewport != null:
		var view_size := viewport.get_visible_rect().size
		if view_size.y > 0.0:
			aspect = view_size.x / view_size.y
	return maxf(depth / (2.0 * half_v), width / (2.0 * half_v * aspect))


## Hasta dónde conviene que lleguen las sombras del sol a la distancia actual.
func shadow_reach() -> float:
	return clampf(distance * SHADOW_PER_DISTANCE, SHADOW_BASE_M, SHADOW_MAX_M)


## Encuadre de capturas y pruebas: alto visible, en metros, a la altura del pivote.
func frame_height(meters: float) -> void:
	distance = meters / (2.0 * tan(deg_to_rad(FOV_DEG) * 0.5))


## Herramientas de captura con encuadres ortográficos (antes de D195): proyección ortográfica de
## `size` metros, a 45°, conservando la distancia de la cámara al pivote.
func use_orthographic(size: float) -> void:
	var length := camera.position.length()
	var pitch := deg_to_rad(ORTHOGRAPHIC_PITCH_DEG)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.v_offset = 0.0
	camera.size = size
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * length
	camera.rotation = Vector3(-pitch, 0.0, 0.0)


func _place_camera() -> void:
	var pitch := deg_to_rad(pitch_degrees())
	_shake_offset = Vector3.ZERO
	_lift = 0.0
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * distance
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		camera.v_offset = -2.0 * distance * tan(deg_to_rad(camera.fov) * 0.5) * view_bias
	_update_lift()
	_update_shadows()


## Con otra vista puesta (el artillero), las sombras vuelven al alcance de cerca, que es el más nítido.
func _update_shadows() -> void:
	if sun != null:
		sun.directional_shadow_max_distance = shadow_reach() if input_enabled else SHADOW_BASE_M


## Sube la cámara, sin cambiar hacia dónde mira, si una loma la taparía.
func _update_lift() -> void:
	if not is_inside_tree():
		return
	# `v_offset` corre el ojo a lo largo del eje vertical de la imagen.
	var eye := camera.global_position + camera.global_basis.y * camera.v_offset
	var ground: float = ground_height.call(eye) if ground_height.is_valid() else 0.0
	var floor_y := ground + GROUND_CLEARANCE
	var lift := maxf(floor_y - (eye.y - _lift), 0.0)
	camera.position.y += lift - _lift
	_lift = lift

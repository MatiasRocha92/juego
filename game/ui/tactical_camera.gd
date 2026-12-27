class_name TacticalCamera
extends Node3D

## Cámara táctica con perspectiva (D195, estilo RTS de escuadras). El nodo es el pivote sobre el
## suelo; la cámara hija lo mira desde `distance` metros. Al acercar baja la inclinación para ver
## a los soldados más de frente. WASD desplaza, Q/E rota y la rueda cambia el zoom.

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
## Vista de las herramientas de captura antiguas (ortográfica a 45°).
const ORTHOGRAPHIC_PITCH_DEG: float = 45.0

## JUG-184: alejamiento máximo (el creador de mapas lo sube en los mapas grandes; la partida usa MAX_DISTANCE).
var max_distance: float = MAX_DISTANCE
## JUG-185: más allá de MAX_DISTANCE (solo en el creador) la cámara se va poniendo cenital hasta esta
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
var input_enabled: bool = true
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
	_update_shake(delta)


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


func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(-1)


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


## Inclinación hacia abajo para la distancia actual (más lejos, más cenital).
func pitch_degrees() -> float:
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
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * distance
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		camera.v_offset = -2.0 * distance * tan(deg_to_rad(camera.fov) * 0.5) * view_bias

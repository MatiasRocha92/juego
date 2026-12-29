class_name ShelterCurtain
extends SoftBody3D

## JUG-320 (D634): la cortina que hace de puerta de un refugio: una tela de verdad (cuerpo blando de Jolt) clavada por arriba.
## - Quien pasa la aparta con el cuerpo (choca con los soldados; ellos no se frenan con ella).
## - Cada explosión la empuja según la carga y la distancia: k = ∛kg, z = distancia / k. Lejos apenas se mece; cerca se levanta;
##   muy cerca se le sueltan clavos (queda colgando de una punta) o se arranca entera y cae al suelo.
## - Con la cámara cerca la mueve un poco el viento. Lejos de la cámara y quieta, no se calcula (`SLEEP_DISTANCE`).
## - Si queda montada sobre quien pasó (JUG-321), al segundo resbala: un momento no choca con nadie y vuelve a colgar.
## - Mientras cuelga entera tapa la vista (`blocks`), no las balas.

enum State { HUNG, HALF, FALLEN }

const COLUMNS: int = 14
## Pliegues: la tela sobra un poco a lo ancho (m hacia adelante y atrás).
const PLEAT: float = 0.028
const ROWS: int = 12
const MASS: float = 1.6
const UNITS_MASK: int = 2
const WORLD_MASK: int = 1
## Velocidad (m/s) que da a la tela una onda a z = 1, y la mayor.
const PUSH: float = 26.0
const MAX_SPEED: float = 13.0
## Más lejos que esto (en z) no la mueve.
const REACH: float = 26.0
## Con algo macizo en medio llega esta parte (la onda dobla la esquina).
const SHADOWED: float = 0.45
## z por debajo del que se le suelta la mitad de los clavos, y todos.
const HALF_AT: float = 1.9
const FALL_AT: float = 1.15
const SLEEP_DISTANCE: float = 75.0
const AWAKE_SECONDS: float = 8.0
const WIND_EVERY: int = 7
## Montada: su borde de abajo, este trozo del alto más arriba de lo que debe, durante tanto tiempo.
const CAUGHT_LIFT: float = 0.3
const CAUGHT_SECONDS: float = 1.0
const CAUGHT_EVERY: int = 10
const SHADER: Shader = preload("res://game/world/shelter_curtain.gdshader")
const CLOTHS: Array[Color] = [Color(0.5, 0.48, 0.33), Color(0.56, 0.47, 0.35), Color(0.46, 0.47, 0.42), Color(0.6, 0.53, 0.4)]
const RAGS: Array[Color] = [Color(0.3, 0.33, 0.27), Color(0.27, 0.31, 0.35), Color(0.37, 0.32, 0.26)]

var state: State = State.HUNG
## Dónde cuelga: centro de la tela, x a lo ancho, z a través (un cuerpo blando pone su nodo en el origen al entrar en la escena).
var frame := Transform3D.IDENTITY
## Para pruebas y medidas: cuántas veces la movió una explosión.
var blasts: int = 0
var _size := Vector2.ONE
var _points: int = 0
var _pinned: PackedInt32Array = PackedInt32Array()
var _awake: float = AWAKE_SECONDS
var _rng := RandomNumberGenerator.new()
var _wind := 0.0
var _caught: float = 0.0
## Suelta de los soldados hasta que cuelgue otra vez y no haya nadie en la puerta.
var _slipping: bool = false


## `size`: ancho y alto (m). El nodo va en el medio de la tela, que mira hacia +z.
## `rag`: una lona vieja, sin franjas y con el borde de abajo deshilachado (refugio precario).
func setup(size: Vector2, seed: int, rag: bool = false) -> void:
	_size = size
	_rng.seed = seed
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = size
	plane.subdivide_width = COLUMNS - 1
	plane.subdivide_depth = ROWS - 1
	var arrays := plane.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var column := roundi((points[i].x / size.x + 0.5) * COLUMNS)
		points[i].z = PLEAT * sin(column * 1.9 + seed) * lerpf(1.0, 1.4, 0.5 - points[i].y / size.y)
	arrays[Mesh.ARRAY_VERTEX] = points
	var cloth := ArrayMesh.new()
	cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"color", RAGS[seed % RAGS.size()] if rag else CLOTHS[seed % CLOTHS.size()])
	material.set_shader_parameter(&"rag", 1.0 if rag else 0.0)
	material.set_shader_parameter(&"seed", float(seed % 97))
	cloth.surface_set_material(0, material)
	mesh = cloth
	collision_layer = 0
	collision_mask = UNITS_MASK
	simulation_precision = 5
	total_mass = MASS
	linear_stiffness = 0.75
	damping_coefficient = 0.9
	_points = points.size()
	for i in _points:
		if points[i].y > size.y * 0.5 - 0.01:
			_pinned.append(i)
	for i in _pinned:
		set_point_pinned(i, true)


## Onda de una carga de `charge_kg` en `origin`. `covered`: hay algo macizo en medio.
func blast(origin: Vector3, charge_kg: float, covered: bool = false) -> void:
	if charge_kg <= 0.0 or not is_inside_tree():
		return
	var k := pow(charge_kg, 1.0 / 3.0)
	var z := maxf(frame.origin.distance_to(origin), 0.3) / k
	if z > REACH:
		return
	var share := SHADOWED if covered else 1.0
	_wake()
	blasts += 1
	if not covered or z < FALL_AT * 0.6:
		if z < FALL_AT:
			drop()
		elif z < HALF_AT and state == State.HUNG:
			tear_half(origin)
	var speed := minf(PUSH / pow(maxf(z, 1.0), 1.25), MAX_SPEED) * share
	var mass := MASS / _points
	for i in _points:
		if is_point_pinned(i):
			continue
		var p := get_point_transform(i)
		var away := p - origin
		var far := maxf(away.length(), 0.2)
		# De costado la onda igual la infla: la mitad va de través a la tela.
		var normal := frame.basis.z * signf((p - origin).dot(frame.basis.z) + 0.0001)
		var push := (away / far * 0.65 + normal * 0.5 + Vector3.UP * 0.12) * speed * _rng.randf_range(0.8, 1.2)
		apply_impulse(i, push * mass)


## Se le sueltan los clavos del lado de la explosión: queda colgando de la otra punta.
func tear_half(origin: Vector3) -> void:
	if state != State.HUNG:
		return
	state = State.HALF
	var right := (origin - frame.origin).dot(frame.basis.x) > 0.0
	for i in _pinned:
		var local := (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
		if (local.x > -_size.x * 0.3) if right else (local.x < _size.x * 0.3):
			set_point_pinned(i, false)
	_slipping = false
	collision_mask = UNITS_MASK | WORLD_MASK
	_wake()


## Se arranca entera y cae.
func drop() -> void:
	if state == State.FALLEN:
		return
	state = State.FALLEN
	for i in _pinned:
		if is_point_pinned(i):
			set_point_pinned(i, false)
	collision_mask = UNITS_MASK | WORLD_MASK
	_wake()


## ¿Tapa la línea de vista de `from` a `to`?
func blocks(from: Vector3, to: Vector3) -> bool:
	if state != State.HUNG or not is_inside_tree():
		return false
	var inverse := frame.affine_inverse()
	var a := inverse * from
	var b := inverse * to
	if a.z * b.z >= 0.0:
		return false
	var at := a.lerp(b, a.z / (a.z - b.z))
	return absf(at.x) < _size.x * 0.5 and absf(at.y) < _size.y * 0.5


## Punto `i` de la tela (pruebas); el 0 está abajo.
func point_count() -> int:
	return _points


func is_awake() -> bool:
	return process_mode != Node.PROCESS_MODE_DISABLED and _awake > 0.0


func _wake() -> void:
	_awake = AWAKE_SECONDS


func _physics_process(delta: float) -> void:
	_awake -= delta
	if state == State.HUNG and Engine.get_physics_frames() % CAUGHT_EVERY == 0:
		_free_if_caught(delta * CAUGHT_EVERY)
	if state != State.HUNG or Engine.get_physics_frames() % WIND_EVERY != 0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(frame.origin) > SLEEP_DISTANCE:
		return
	# Viento: una ráfaga lenta que cambia, más fuerte abajo.
	_wind = lerpf(_wind, _rng.randf_range(-1.0, 1.0), 0.12)
	var push := frame.basis.z * _wind * 0.35 * MASS / _points
	for i in mini(_points, (COLUMNS + 1) * 6):
		if not is_point_pinned(i):
			apply_impulse(i, push)


func _free_if_caught(elapsed: float) -> void:
	var low := 0.0
	for i in COLUMNS + 1:
		low += frame.affine_inverse().basis.y.dot(get_point_transform(i) - frame.origin) / (COLUMNS + 1)
	var lifted := low > _size.y * (CAUGHT_LIFT - 0.5)
	if _slipping:
		if not lifted and not _someone_in_door():
			_slipping = false
			collision_mask = UNITS_MASK
		return
	_caught = _caught + elapsed if lifted else 0.0
	if _caught >= CAUGHT_SECONDS:
		_caught = 0.0
		_slipping = true
		collision_mask = 0


func _someone_in_door() -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(_size.x, _size.y * 0.9, 0.12)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = UNITS_MASK
	query.transform = frame
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

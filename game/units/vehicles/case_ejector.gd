class_name CaseEjector
extends Node3D

## Vainas servidas (JUG-214, D452). Grupo reciclable de cuerpos RigidBody3D (tope MAX_ACTIVE): cada
## vaina sale con velocidad y giro, cae, rebota en el casco y en el suelo y, cuando queda quieta,
## deja de tener física y pasa a un MultiMesh del suelo (tope MAX_GROUND; se borran las más viejas).
## Si se pide una vaina con todas las activas en uso, la más vieja se pasa al suelo donde está.
## Las que quedan quietas sobre un vehículo viajan con él y vuelven a tener física si arranca.
## Las vainas son latón de 0,25 kg: chocan con el mundo y con los vehículos, no entre ellas.

## Capa de los restos chicos (la de los eslabones sueltos) y con qué chocan.
const CASE_LAYER: int = LooseTrack.LINK_LAYER
## JUG-216: también la forma fina de la torreta (TrackedVehicle.TURRET_LAYER).
const CASE_MASK: int = LooseTrack.LINK_MASK | TrackedVehicle.TURRET_LAYER
const MAX_ACTIVE: int = 40
const MAX_GROUND: int = 300
## Quieta: más lenta que esto durante SETTLE_SECONDS (o más de MAX_FLIGHT_SECONDS en el aire).
const SETTLE_LINEAR: float = 0.08
const SETTLE_ANGULAR: float = 0.6
const SETTLE_SECONDS: float = 0.4
const MAX_FLIGHT_SECONDS: float = 6.0
const BRASS: Color = Color(0.78, 0.6, 0.26)
## Amortiguación del giro en vuelo y al rodar lento (más lenta que ROLLING_SPEED, m/s).
const FLIGHT_DAMP: float = 0.5
const ROLLING_DAMP: float = 6.0
const ROLLING_SPEED: float = 1.0
## Vainas quietas sobre un vehículo: viajan con él (MultiMesh) mientras el rozamiento las sostiene.
## Vuelven a tener física si el vehículo da un tirón (aceleración mayor que RIDER_WAKE_ACCEL, m/s²,
## p. ej. un bache o un frenazo: el latón sobre acero desliza con ~0,5 g), gira rápido (rad/s) o se
## inclina más que RIDER_WAKE_TILT (grados). Tope MAX_RIDERS.
const VEHICLE_LAYER: int = 1 << 7
const RIDER_WAKE_ACCEL: float = 4.0
const RIDER_WAKE_SPIN: float = 0.8
const RIDER_WAKE_TILT: float = 25.0
const MAX_RIDERS: int = 60

## Vainas expulsadas, pasadas al suelo y borradas por el tope (pruebas y medidas).
var ejected_count: int = 0
var settled_count: int = 0
var last_physics_usec: int = 0

var _free: Array[RigidBody3D] = []
var _active: Array[RigidBody3D] = []
var _active_age := PackedFloat32Array()
var _active_still := PackedFloat32Array()
var _ground: Array[Transform3D] = []
var _ground_mm: MultiMeshInstance3D
var _mesh: Mesh
var _shape: CylinderShape3D
var _mass: float = 0.25
var _dirty: bool = false
## JUG-216: el cuerpo sobre el que está cada una (el vehículo o la forma de su torreta, que gira).
var _rider_carriers: Array[Node3D] = []
var _rider_local: Array[Transform3D] = []
var _rider_mm: MultiMeshInstance3D
## Velocidad de cada vehículo con vainas encima en el paso anterior (para su aceleración).
var _carrier_velocity: Dictionary = {}
## JUG-216: orientación de cada cuerpo con vainas en el paso anterior (cuánto gira, también la torreta).
var _carrier_basis: Dictionary = {}
var _ray := PhysicsRayQueryParameters3D.new()


## Prepara el grupo para vainas de `definition` (llamar una vez, ya en el árbol).
func setup(definition: VehicleWeaponDefinition, model_path: String = "") -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_mass = definition.case_mass_kg
	_mesh = _load_mesh(definition, model_path)
	_shape = CylinderShape3D.new()
	_shape.radius = definition.case_diameter * 0.5
	_shape.height = definition.case_length
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _mesh
	mm.instance_count = MAX_GROUND
	mm.visible_instance_count = 0
	_ground_mm = MultiMeshInstance3D.new()
	_ground_mm.name = "GroundCases"
	_ground_mm.multimesh = mm
	add_child(_ground_mm)
	var riders := MultiMesh.new()
	riders.transform_format = MultiMesh.TRANSFORM_3D
	riders.mesh = _mesh
	riders.instance_count = MAX_RIDERS
	riders.visible_instance_count = 0
	_rider_mm = MultiMeshInstance3D.new()
	_rider_mm.name = "RidingCases"
	_rider_mm.multimesh = riders
	add_child(_rider_mm)
	_ray.collision_mask = VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER
	for i in MAX_ACTIVE:
		var body := RigidBody3D.new()
		body.name = "Case%02d" % i
		body.mass = _mass
		body.collision_layer = CASE_LAYER
		body.collision_mask = CASE_MASK
		body.continuous_cd = true
		body.angular_damp = FLIGHT_DAMP
		var material := PhysicsMaterial.new()
		material.bounce = 0.35
		material.friction = 0.6
		body.physics_material_override = material
		var collider := CollisionShape3D.new()
		collider.shape = _shape
		# El cilindro de Godot va a lo largo de Y; la vaina, a lo largo de Z (como el caño).
		collider.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		body.add_child(collider)
		var visual := MeshInstance3D.new()
		visual.mesh = _mesh
		body.add_child(visual)
		_park(body)
		add_child(body)
		_free.append(body)


func active_count() -> int:
	return _active.size()


## JUG-216: vainas con física ahora (pruebas).
func active_bodies() -> Array[RigidBody3D]:
	return _active


## JUG-216: transformaciones (mundo) de las vainas quietas encima de vehículos, y el cuerpo de cada una.
func rider_transforms() -> Array[Transform3D]:
	var list: Array[Transform3D] = []
	for r in _rider_carriers.size():
		list.append(_rider_carriers[r].global_transform * _rider_local[r])
	return list


func rider_carriers() -> Array[Node3D]:
	return _rider_carriers


func ground_count() -> int:
	return _ground.size()


## Vainas quietas encima de un vehículo (viajan con él).
func rider_count() -> int:
	return _rider_carriers.size()


## Transformaciones (mundo) de las vainas en el suelo.
func ground_transforms() -> Array[Transform3D]:
	return _ground


## Expulsa una vaina con la boca de expulsión en `transform` (mundo; la vaina a lo largo de su Z),
## velocidad `velocity` y giro `spin` (rad/s). Devuelve el cuerpo.
func eject(transform: Transform3D, velocity: Vector3, spin: Vector3) -> RigidBody3D:
	if _free.is_empty():
		_settle(0)
	var body: RigidBody3D = _free.pop_back()
	body.process_mode = Node.PROCESS_MODE_INHERIT
	body.freeze = false
	body.visible = true
	body.global_transform = transform
	body.linear_velocity = velocity
	body.angular_velocity = spin
	body.sleeping = false
	_active.append(body)
	_active_age.append(0.0)
	_active_still.append(0.0)
	ejected_count += 1
	return body


func _physics_process(delta: float) -> void:
	# Reloj detenido (Engine.time_scale = 0): nada que integrar (y sin dividir por cero).
	if delta <= 0.0:
		return
	var t0 := Time.get_ticks_usec()
	var i := 0
	while i < _active.size():
		var body := _active[i]
		_active_age[i] += delta
		# Rodando lento (ya en el casco o el suelo): Jolt no tiene resistencia a la rodadura y un
		# cilindro rodaría para siempre; la vaina de cuello angosto rueda en curva y se frena pronto.
		body.angular_damp = ROLLING_DAMP if _active_age[i] > 0.2 and body.linear_velocity.length() < ROLLING_SPEED else FLIGHT_DAMP
		var still := body.sleeping or (body.linear_velocity.length() < SETTLE_LINEAR and body.angular_velocity.length() < SETTLE_ANGULAR)
		_active_still[i] = _active_still[i] + delta if still else 0.0
		if _active_still[i] >= SETTLE_SECONDS or _active_age[i] >= MAX_FLIGHT_SECONDS:
			_settle(i)
			continue
		i += 1
	if _dirty:
		_write_ground()
	_step_riders(delta)
	last_physics_usec = Time.get_ticks_usec() - t0


## La vaina activa `i` deja de tener física y queda dibujada en el suelo donde está.
func _settle(i: int) -> void:
	var body := _active[i]
	var carrier := _carrier_below(body)
	if carrier != null:
		# JUG-216: con el tope lleno se borra la más vieja de encima (en la lista del suelo quedaría
		# flotando en cuanto el vehículo se mueva).
		if _rider_carriers.size() >= MAX_RIDERS:
			_rider_carriers.remove_at(0)
			_rider_local.remove_at(0)
		_rider_carriers.append(carrier)
		_rider_local.append(carrier.global_transform.affine_inverse() * body.global_transform)
	else:
		_ground.append(body.global_transform)
		while _ground.size() > MAX_GROUND:
			_ground.remove_at(0)
		_dirty = true
	_active.remove_at(i)
	_active_age.remove_at(i)
	_active_still.remove_at(i)
	_park(body)
	_free.append(body)
	settled_count += 1


## El vehículo (o la forma de su torreta) sobre el que quedó apoyada la vaina (rayo corto hacia abajo), o null.
func _carrier_below(body: RigidBody3D) -> Node3D:
	if not body.is_inside_tree():
		return null
	_ray.from = body.global_position + Vector3.UP * 0.02
	_ray.to = body.global_position - Vector3.UP * 0.12
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return null
	var collider := hit.get("collider") as Node3D
	return collider if _vehicle_of(collider) != null else null


## JUG-216: el vehículo de un cuerpo con vainas: él mismo o el dueño de la forma de la torreta.
static func _vehicle_of(carrier: Node3D) -> RigidBody3D:
	if carrier is RigidBody3D:
		return carrier
	if carrier != null and carrier.has_meta("vehicle"):
		return carrier.get_meta("vehicle") as RigidBody3D
	return null


## Las vainas encima de un vehículo viajan con él (o con su torreta); si arranca, gira o se inclina,
## vuelven a tener física.
func _step_riders(delta: float) -> void:
	if _rider_carriers.is_empty():
		_carrier_velocity.clear()
		_carrier_basis.clear()
		if _rider_mm.multimesh.visible_instance_count != 0:
			_rider_mm.multimesh.visible_instance_count = 0
		return
	# JUG-292: un vehículo que ya no existe se lleva sus vainas (antes de mirarlo: no se puede consultar liberado).
	for r in range(_rider_carriers.size() - 1, -1, -1):
		if not is_instance_valid(_rider_carriers[r]):
			_rider_carriers.remove_at(r)
			_rider_local.remove_at(r)
	var jolted: Dictionary = {}
	for carrier: Node3D in _rider_carriers:
		if jolted.has(carrier) or not is_instance_valid(carrier):
			continue
		var vehicle := _vehicle_of(carrier)
		if vehicle == null or not is_instance_valid(vehicle):
			jolted[carrier] = true
			continue
		var previous: Vector3 = _carrier_velocity.get(vehicle, vehicle.linear_velocity)
		var accel := (vehicle.linear_velocity - previous) / delta
		var basis := carrier.global_transform.basis.orthonormalized()
		var last_basis: Basis = _carrier_basis.get(carrier, basis)
		var spin := (last_basis.inverse() * basis).get_rotation_quaternion().get_angle() / delta
		var tilt := rad_to_deg(basis.y.angle_to(Vector3.UP))
		jolted[carrier] = accel.length() > RIDER_WAKE_ACCEL or spin > RIDER_WAKE_SPIN or tilt > RIDER_WAKE_TILT
		_carrier_basis[carrier] = basis
	for carrier: Node3D in _rider_carriers:
		var vehicle := _vehicle_of(carrier)
		if vehicle != null and is_instance_valid(vehicle):
			_carrier_velocity[vehicle] = vehicle.linear_velocity
	var k := _rider_carriers.size() - 1
	while k >= 0:
		var carrier := _rider_carriers[k]
		if not is_instance_valid(carrier) or not carrier.is_inside_tree():
			_rider_carriers.remove_at(k)
			_rider_local.remove_at(k)
		elif jolted.get(carrier, false):
			var world := carrier.global_transform * _rider_local[k]
			var vehicle := _vehicle_of(carrier)
			var velocity := Vector3.ZERO
			var spin := Vector3.ZERO
			if vehicle != null and is_instance_valid(vehicle):
				velocity = vehicle.linear_velocity + vehicle.angular_velocity.cross(world.origin - vehicle.global_transform * vehicle.center_of_mass)
				spin = vehicle.angular_velocity
			_rider_carriers.remove_at(k)
			_rider_local.remove_at(k)
			eject(world, velocity, spin)
		k -= 1
	var mm := _rider_mm.multimesh
	for r in _rider_carriers.size():
		mm.set_instance_transform(r, _rider_carriers[r].global_transform * _rider_local[r])
	mm.visible_instance_count = _rider_carriers.size()


## Cuerpo libre: congelado, invisible y sin procesar (no pesa en la física).
func _park(body: RigidBody3D) -> void:
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true
	body.visible = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	if body.is_inside_tree():
		body.global_position = Vector3(0.0, -1000.0, 0.0)
	else:
		body.position = Vector3(0.0, -1000.0, 0.0)


func _write_ground() -> void:
	_dirty = false
	var mm := _ground_mm.multimesh
	for i in _ground.size():
		mm.set_instance_transform(i, _ground[i])
	mm.visible_instance_count = _ground.size()


## Malla de la vaina: la del rig (`model_path`), la de la ficha o un cilindro de latón provisional.
static func _load_mesh(definition: VehicleWeaponDefinition, model_path: String) -> Mesh:
	var path := model_path if not model_path.is_empty() else definition.case_model_path
	if not path.is_empty() and ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		if scene != null:
			var node := scene.instantiate()
			var found := node.find_children("*", "MeshInstance3D", true, false)
			if node is MeshInstance3D:
				found.insert(0, node)
			var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
			node.free()
			if mesh != null:
				return mesh
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = definition.case_diameter * 0.42
	cylinder.bottom_radius = definition.case_diameter * 0.5
	cylinder.height = definition.case_length
	cylinder.radial_segments = 8
	cylinder.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = BRASS
	material.metallic = 0.85
	material.roughness = 0.35
	cylinder.material = material
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A lo largo de Z: el cuello (más angosto) hacia −Z.
	tool.append_from(cylinder, 0, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh

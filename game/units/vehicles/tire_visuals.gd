class_name TireVisuals
extends RefCounted

## JUG-293 (D562): dibuja las ruedas según VehicleTires. Cambia la malla de la goma (aplastada, rasgada), mezcla la forma que
## toca el suelo con el giro de la rueda, esconde la goma o la rueda perdidas y suelta las piezas con física (TireDebris).
## Solo lee el estado; los nodos son los del modelo («Tire_*» dentro de cada rueda), así el barro y lo quemado siguen valiendo.

const HUB_COLOR: Color = Color(0.09, 0.09, 0.085)
## Masa de la goma, la rueda entera y un pedazo (kg).
const CARCASS_MASS: float = 90.0
const WHEEL_MASS: float = 230.0
const SHRED_MASS: float = 6.0

var vehicle: TrackedVehicle
var _wheels: Array[MeshInstance3D] = []
var _tires: Array[MeshInstance3D] = []
var _whole: Array[Mesh] = []
var _rims: Array[Mesh] = []
var _hubs: Array[MeshInstance3D] = []
## JUG-294: llanta doblada por la explosión (null: derecha) y si al salir se parte en dos.
var _bent: Array[Mesh] = []
var _split: Array[bool] = []
var _shown := PackedInt32Array()
var _last := PackedInt32Array()
var _shapes: TireMeshes
var _rng := RandomNumberGenerator.new()


func _init(owner: TrackedVehicle) -> void:
	vehicle = owner
	_rng.seed = hash(owner.entity_id)
	var nodes := owner.wheel_nodes()
	for i in owner.road_wheels.size():
		var wheel := owner.road_wheels[i]
		var node := nodes[i]
		var tire := node.find_child(wheel.tire_node, true, false) as MeshInstance3D if not wheel.tire_node.is_empty() else null
		_wheels.append(node as MeshInstance3D)
		_tires.append(tire)
		_whole.append(tire.mesh if tire != null else null)
		_rims.append((node as MeshInstance3D).mesh if node is MeshInstance3D else null)
		_hubs.append(null)
		_bent.append(null)
		_split.append(false)
		_shown.append(-1)
		_last.append(-1)
		if _shapes == null and tire != null:
			_shapes = TireMeshes.of(owner.definition.resource_path + owner.definition.vehicle_id, tire.mesh, wheel.rim_radius)
	vehicle.tires.stage_changed.connect(_on_stage)
	vehicle.tires.shred.connect(func(i: int) -> void: _drop_shred(i))


## JUG-318: mallas que las ruedas pueden llegar a usar (desinflada, reventada y llantas dobladas), ya armadas: quien
## prepara el vehículo las lee antes del combate y no en el impacto (hasta 7 ms cada una).
func spare_meshes() -> Array[Mesh]:
	var list: Array[Mesh] = []
	if _shapes != null:
		list.append(_shapes.flat)
		list.append(_shapes.burst)
	for rim in _rims:
		if rim == null:
			continue
		for variant in TireMeshes.WARPS:
			var bent := TireMeshes.warped(rim, variant)
			if not list.has(bent):
				list.append(bent)
	return list


## Llamar en cada cuadro, con las ruedas ya giradas.
func update() -> void:
	if _shapes == null:
		return
	for i in _tires.size():
		var damaged := vehicle.tires.is_damaged(i) or vehicle.tires.tires[i].drop > 0.0
		if damaged:
			_dress(i)
		elif _shown[i] != -1:
			_restore(i)


func _dress(i: int) -> void:
	var tire := _tires[i]
	if tire == null:
		return
	var t := vehicle.tires.tires[i]
	if _shown[i] != t.stage:
		_shown[i] = t.stage
		_last[i] = -1
		tire.visible = t.stage < VehicleTires.Stage.RIM
		tire.mesh = _shapes.burst if t.stage == VehicleTires.Stage.BURST else _shapes.flat
		if _wheels[i] != null:
			_wheels[i].mesh = null if t.stage == VehicleTires.Stage.LOST else _rim(i)
		_show_hub(i, t.stage == VehicleTires.Stage.LOST)
	if t.stage >= VehicleTires.Stage.RIM:
		return
	# Cuánto se aplasta: lo que bajó la rueda; la goma rota, si toca el suelo.
	var side := vehicle.road_wheels[i].radius - vehicle.road_wheels[i].rim_radius
	var amount := clampf(t.drop / maxf(side - VehicleTires.FLAT_CUSHION, 0.01), 0.0, 1.0)
	if t.stage == VehicleTires.Stage.BURST:
		amount = 1.0 if vehicle.state.wheel_contact[i] else 0.35
	var down := tire.global_transform.basis.orthonormalized().inverse() * -vehicle.global_transform.basis.y
	var blend := TireMeshes.sector_blend(down)
	if _last[i] >= 0 and _last[i] != int(blend.x):
		tire.set_blend_shape_value(_last[i], 0.0)
		tire.set_blend_shape_value((_last[i] + 1) % TireMeshes.SECTORS, 0.0)
	_last[i] = int(blend.x)
	tire.set_blend_shape_value(int(blend.x), amount * (1.0 - blend.z))
	tire.set_blend_shape_value(int(blend.y), amount * blend.z)


## JUG-294: dobla la llanta de la rueda `i` (`variant` de TireMeshes.warped). `split`: si se arranca, sale partida.
func bend(i: int, variant: int, split: bool = false) -> void:
	if _rims[i] == null:
		return
	_bent[i] = TireMeshes.warped(_rims[i], variant)
	_split[i] = split
	_shown[i] = -2


func unbend() -> void:
	for i in _bent.size():
		_bent[i] = null
		_split[i] = false
		_shown[i] = -2


func is_bent(i: int) -> bool:
	return _bent[i] != null


func _rim(i: int) -> Mesh:
	return _bent[i] if _bent[i] != null else _rims[i]


func _restore(i: int) -> void:
	_shown[i] = -1
	if _tires[i] != null:
		_tires[i].mesh = _whole[i]
		_tires[i].visible = true
	if _wheels[i] != null:
		_wheels[i].mesh = _rims[i]
	_show_hub(i, false)


## La maza que queda cuando la rueda se arranca.
func _show_hub(i: int, on: bool) -> void:
	if _hubs[i] == null:
		if not on:
			return
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.13
		mesh.bottom_radius = 0.17
		mesh.height = 0.2
		mesh.radial_segments = 12
		var material := StandardMaterial3D.new()
		material.albedo_color = HUB_COLOR
		material.roughness = 0.7
		material.metallic = 0.5
		mesh.material = material
		var hub := MeshInstance3D.new()
		hub.name = "Hub"
		hub.mesh = mesh
		var out := signf(vehicle.road_wheels[i].center.x)
		hub.transform = Transform3D(Basis(Vector3.BACK, -PI * 0.5 * out), Vector3(-0.1 * out, 0.0, 0.0))
		vehicle.wheel_nodes()[i].add_child(hub)
		_hubs[i] = hub
	_hubs[i].visible = on


func _on_stage(i: int, stage: int, previous: int, impulse: Vector3) -> void:
	if _shapes == null or _tires[i] == null or stage < previous or not vehicle.is_inside_tree():
		return
	var out := vehicle.global_transform.basis.x * signf(vehicle.road_wheels[i].center.x)
	var speed := _point_velocity(i)
	match stage:
		VehicleTires.Stage.BURST:
			for k in 2:
				_drop_shred(i, impulse + out * _rng.randf_range(1.5, 3.5) + Vector3.UP * _rng.randf_range(1.0, 3.0))
		VehicleTires.Stage.RIM:
			# La goma rota se sale entera, hacia afuera.
			var piece: Array = [[_shapes.burst, Transform3D.IDENTITY]]
			_throw(piece, _tires[i].global_transform, _shapes.radius * 0.8, _shapes.width * 0.9, CARCASS_MASS,
				speed * 0.8 + impulse + out * 1.2 + Vector3.UP * 0.6, vehicle.global_transform.basis.x * -vehicle.forward_speed() / _shapes.radius)
		VehicleTires.Stage.LOST:
			var at := vehicle.wheel_nodes()[i].global_transform
			if _split[i] and _rim(i) != null:
				# JUG-294: la llanta sale partida y la goma, por su lado.
				var debris := TireDebris.of(vehicle)
				if debris != null:
					debris.throw_halves(_rim(i), at, WHEEL_MASS * 0.25, speed + impulse + Vector3.UP, out * 6.0, vehicle, _rng)
				if previous < VehicleTires.Stage.RIM:
					var carcass: Array = [[_shapes.burst, Transform3D.IDENTITY]]
					_throw(carcass, _tires[i].global_transform, _shapes.radius * 0.8, _shapes.width * 0.9, CARCASS_MASS,
						speed + impulse * 0.7 + out + Vector3.UP * 2.0, out * _rng.randf_range(-3.0, 3.0))
				return
			var parts: Array = [[_rim(i), Transform3D.IDENTITY]]
			if previous < VehicleTires.Stage.RIM:
				parts.append([_shapes.burst if previous == VehicleTires.Stage.BURST else _whole[i], _tires[i].transform])
			var radius := vehicle.road_wheels[i].rim_radius if previous == VehicleTires.Stage.RIM else _shapes.radius * 0.97
			_throw(parts, at, radius, _shapes.width, WHEEL_MASS,
				speed + impulse + out * 2.0 + Vector3.UP * 1.5, vehicle.global_transform.basis.x * -vehicle.forward_speed() / _shapes.radius + out * _rng.randf_range(-1.0, 1.0))


func _drop_shred(i: int, push: Vector3 = Vector3.INF) -> void:
	if _shapes == null or _tires[i] == null or not vehicle.is_inside_tree():
		return
	var mesh := _shapes.shreds[_rng.randi() % _shapes.shreds.size()]
	if mesh.get_surface_count() == 0:
		return
	var at := vehicle.global_transform * vehicle.road_wheel_center(i)
	var out := vehicle.global_transform.basis.x * signf(vehicle.road_wheels[i].center.x)
	var back := vehicle.global_transform.basis.z * signf(vehicle.forward_speed())
	if not push.is_finite():
		push = back * 2.0 + out * _rng.randf_range(0.5, 1.6) + Vector3.UP * _rng.randf_range(1.0, 2.5)
	var basis := vehicle.global_transform.basis.orthonormalized() * Basis(Vector3.RIGHT, _rng.randf_range(-PI, PI))
	var debris := TireDebris.of(vehicle)
	if debris == null:
		return
	var parts: Array = [[mesh, Transform3D.IDENTITY]]
	debris.throw_box(parts, Transform3D(basis, at + back * _shapes.radius * 0.7 + out * 0.1), mesh.get_aabb(), SHRED_MASS,
		_point_velocity(i) * 0.6 + push, Vector3(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-4.0, 4.0), _rng.randf_range(-9.0, 9.0)), vehicle)


func _throw(parts: Array, at: Transform3D, radius: float, width: float, mass: float, velocity: Vector3, spin: Vector3) -> void:
	var debris := TireDebris.of(vehicle)
	if debris != null:
		debris.throw_wheel(parts, at, radius, width, mass, velocity, spin, vehicle)


func _point_velocity(i: int) -> Vector3:
	var at := vehicle.global_transform * vehicle.road_wheel_center(i)
	return vehicle.linear_velocity + vehicle.angular_velocity.cross(at - vehicle.global_transform * vehicle.rig.center_of_mass)

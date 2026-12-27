class_name TireDebris
extends Node3D

## JUG-293 (D562): gomas, ruedas y pedazos de goma sueltos. Cuerpos físicos que caen, ruedan y rebotan en el mundo y en los
## vehículos; al quedar quietos (o a los MAX_SECONDS) se congelan donde están, sin costo. Tope MAX_PIECES: se borra el más viejo.

const NODE_NAME: StringName = &"TireDebris"
const MAX_PIECES: int = 40
const MAX_SECONDS: float = 14.0
const SETTLE_LINEAR: float = 0.1
const SETTLE_ANGULAR: float = 0.3
const SETTLE_SECONDS: float = 0.5
## Sale de adentro del guardabarros: durante este tiempo no choca con su vehículo (s).
const FREE_SECONDS: float = 0.7
## Si algo se cae del mundo, se borra al bajar esto (m).
const LOST_DEPTH: float = 60.0


class Piece:
	var body: RigidBody3D
	var age: float = 0.0
	var still: float = 0.0
	var owner_vehicle: TrackedVehicle
	var free_left: float = FREE_SECONDS
	var from_y: float = 0.0
	var from_id: int = 0
	var settled: bool = false


var pieces: Array[Piece] = []


## El del mundo donde anda `vehicle` (lo crea la primera vez), o null.
static func of(vehicle: TrackedVehicle) -> TireDebris:
	var parent := vehicle.debris_parent if vehicle.debris_parent != null else vehicle.get_parent() as Node3D
	if parent == null or not parent.is_inside_tree():
		return null
	var found := parent.get_node_or_null(NodePath(NODE_NAME)) as TireDebris
	if found == null:
		found = TireDebris.new()
		found.name = NODE_NAME
		parent.add_child(found)
		found.top_level = true
		found.global_transform = Transform3D.IDENTITY
	return found


## Rueda o goma: cilindro con el eje en X. `parts`: [[malla, transformación local]].
func throw_wheel(parts: Array, at: Transform3D, radius: float, width: float, mass: float, velocity: Vector3, spin: Vector3,
		vehicle: TrackedVehicle) -> RigidBody3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = width
	return _throw(parts, at, shape, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), mass, velocity, spin, vehicle)


## JUG-294: `mesh` (rueda o llanta) partida en dos mitades que salen separándose. `mass`: de cada una.
func throw_halves(mesh: Mesh, at: Transform3D, mass: float, velocity: Vector3, spin: Vector3, vehicle: TrackedVehicle,
		rng: RandomNumberGenerator) -> void:
	var apart := at.basis.y.normalized()
	var side := 1.0
	for half in TireMeshes.halves(mesh):
		if half.get_surface_count() > 0:
			var box := half.get_aabb()
			var shape := BoxShape3D.new()
			shape.size = (box.size * 0.9).max(Vector3.ONE * 0.05)
			_throw([[half, Transform3D.IDENTITY]], at, shape, Transform3D(Basis.IDENTITY, box.get_center()), mass,
				velocity * rng.randf_range(0.7, 1.15) + apart * side * 2.5, spin * side + apart * rng.randf_range(-4.0, 4.0), vehicle)
		side = -side


## Borra las piezas que soltó `vehicle` (laboratorio: reparar todo).
func clear_of(vehicle: TrackedVehicle) -> void:
	for k in range(pieces.size() - 1, -1, -1):
		if pieces[k].from_id == vehicle.get_instance_id():
			if is_instance_valid(pieces[k].body):
				pieces[k].body.queue_free()
			pieces.remove_at(k)


func throw_box(parts: Array, at: Transform3D, box: AABB, mass: float, velocity: Vector3, spin: Vector3, vehicle: TrackedVehicle) -> RigidBody3D:
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.06)
	var body := _throw(parts, at, shape, Transform3D(Basis.IDENTITY, box.get_center()), mass, velocity, spin, vehicle)
	# Un pedazo de goma no traba a un vehículo: choca solo con el mundo (apretado bajo una rueda atravesaba el suelo).
	body.collision_mask = LooseTrack.LINK_MASK & 1
	return body


func _throw(parts: Array, at: Transform3D, shape: Shape3D, shape_at: Transform3D, mass: float, velocity: Vector3, spin: Vector3,
		vehicle: TrackedVehicle) -> RigidBody3D:
	while pieces.size() >= MAX_PIECES:
		if is_instance_valid(pieces[0].body):
			pieces[0].body.queue_free()
		pieces.remove_at(0)
	var body := RigidBody3D.new()
	body.mass = mass
	body.collision_layer = LooseTrack.LINK_LAYER
	body.collision_mask = LooseTrack.LINK_MASK
	body.continuous_cd = true
	body.angular_damp = 0.6
	body.linear_damp = 0.05
	var material := PhysicsMaterial.new()
	material.bounce = 0.35
	material.friction = 0.9
	body.physics_material_override = material
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = shape_at
	body.add_child(collider)
	# JUG-294: lo que sale de un vehículo quemado, quemado.
	var fx := vehicle.damage_model.effects as VehicleDamageEffects if vehicle.damage_model != null else null
	var burnt := maxf(vehicle.damage_model.burnt, 0.75) if fx != null and vehicle.damage_model.exploded else 0.0
	for part: Array in parts:
		var visual := MeshInstance3D.new()
		visual.mesh = part[0]
		visual.transform = part[1]
		if burnt > 0.0:
			visual.material_overlay = fx.burnt_material()
			visual.set_instance_shader_parameter("burnt", burnt)
		body.add_child(visual)
	body.add_collision_exception_with(vehicle)
	if vehicle.wheel_body != null:
		body.add_collision_exception_with(vehicle.wheel_body)
	add_child(body)
	body.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	body.linear_velocity = velocity
	body.angular_velocity = spin
	var piece := Piece.new()
	piece.body = body
	piece.owner_vehicle = vehicle
	piece.from_y = at.origin.y
	piece.from_id = vehicle.get_instance_id()
	pieces.append(piece)
	return body


func moving_count() -> int:
	return pieces.reduce(func(n: int, p: Piece) -> int: return n + (0 if p.settled else 1), 0)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	for k in range(pieces.size() - 1, -1, -1):
		var p := pieces[k]
		if p.settled:
			continue
		if p.body.global_position.y < p.from_y - LOST_DEPTH:
			p.body.queue_free()
			pieces.remove_at(k)
			continue
		p.age += delta
		if p.free_left > 0.0:
			p.free_left -= delta
			if p.free_left <= 0.0 and is_instance_valid(p.owner_vehicle):
				p.body.remove_collision_exception_with(p.owner_vehicle)
		var quiet := p.body.sleeping or p.body.linear_velocity.length() < SETTLE_LINEAR and p.body.angular_velocity.length() < SETTLE_ANGULAR
		p.still = p.still + delta if quiet else 0.0
		if p.still >= SETTLE_SECONDS or p.age >= MAX_SECONDS:
			p.settled = true
			p.body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			p.body.freeze = true
			p.body.collision_layer = 0
			p.body.collision_mask = 0

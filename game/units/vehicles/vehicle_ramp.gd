class_name VehicleRamp
extends Node

## JUG-225: rampa trasera hidráulica de un vehículo (hijo de TrackedVehicle). Es dueña de su estado:
## cerrada, bajando, abierta o subiendo, y del ángulo (rad, rotation.x del nodo de la rampa respecto del
## casco, como en el rig). Comandos explícitos: open, close, toggle (a mitad de camino invierte). Avanza
## en el paso de física del vehículo a velocidad constante (la ficha da los segundos de bajar y de subir).
## Al bajar, rayos desde las puntas de la rampa (rig) buscan el suelo entre un paso y el siguiente: si lo
## tocan, se detiene ahí (suelo más alto que el llano); si no, sigue hasta el ángulo máximo del rig
## (suelo más bajo). Su forma de choque (una caja) va en un cuerpo cinemático aparte que sigue el ángulo
## (como la torreta: capa 10, la pisan las vainas y más adelante los soldados); cerrada, además, una caja
## en el cuerpo del vehículo tapa el hueco para los demás vehículos, los proyectiles y los rayos. Lo que
## se ve (girar el nodo, mostrar el interior) lo hace TrackedVehicle con `angle`.

signal state_changed(new_state: int)
## La punta tocó el suelo (o un objeto) al bajar, en `point` (mundo).
signal touched_ground(point: Vector3)

enum State { CLOSED, LOWERING, OPEN, RAISING }

const STATE_NAMES: PackedStringArray = ["cerrada", "bajando", "abierta", "subiendo"]
## Lo que frena la rampa al bajar: mundo, obstáculos y otros vehículos (no el propio).
const CONTACT_MASK: int = TrackedVehicle.VEHICLE_MASK
## La caja cerrada en el cuerpo del vehículo se achica esto por lado (no roza la chapa del casco).
const CLOSED_BOX_INSET: float = 0.02

var vehicle: TrackedVehicle
var definition: VehicleDefinition
var rig: VehicleRig
var state: State = State.CLOSED
## Ángulo actual (rad).
var angle: float = 0.0
## Al quedar abierta: si se apoyó en algo y dónde (mundo).
var ground_contact: bool = false
var contact_point: Vector3 = Vector3.INF
## Detiene el movimiento sin cambiar el estado (capturas).
var freeze: bool = false
## Cuerpo cinemático con la caja de la rampa y la caja que tapa el hueco con la rampa cerrada.
var body: AnimatableBody3D
var closed_collider: CollisionShape3D
var _ray := PhysicsRayQueryParameters3D.new()
var _probe := PackedVector3Array()


func setup(owner_vehicle: TrackedVehicle) -> void:
	vehicle = owner_vehicle
	definition = owner_vehicle.definition
	rig = owner_vehicle.rig
	angle = rig.ramp_closed_angle
	_probe = rig.ramp_tips.duplicate()
	# Además de las puntas, el medio de la cara de afuera (un borde o un objeto bajo la rampa).
	if not rig.ramp_box.size.is_zero_approx():
		var outer_z := rig.ramp_box.end.z
		_probe.append(Vector3(rig.ramp_box.get_center().x, rig.ramp_box.get_center().y, outer_z))
	var shape := BoxShape3D.new()
	shape.size = rig.ramp_box.size
	body = AnimatableBody3D.new()
	body.name = "RampBody"
	body.top_level = true
	body.sync_to_physics = false
	body.collision_layer = TrackedVehicle.TURRET_LAYER
	body.collision_mask = 0
	body.set_meta("vehicle", owner_vehicle)
	var collider := CollisionShape3D.new()
	collider.name = "RampBox"
	collider.shape = shape
	collider.position = rig.ramp_box.get_center()
	body.add_child(collider)
	add_child(body)
	owner_vehicle.add_collision_exception_with(body)
	var closed_shape := BoxShape3D.new()
	closed_shape.size = (rig.ramp_box.size - Vector3(CLOSED_BOX_INSET, CLOSED_BOX_INSET, 0.0) * 2.0).max(Vector3.ONE * 0.02)
	closed_collider = CollisionShape3D.new()
	closed_collider.name = "RampClosed"
	closed_collider.shape = closed_shape
	closed_collider.transform = Transform3D(Basis(Vector3.RIGHT, rig.ramp_closed_angle), rig.ramp_pivot) \
		* Transform3D(Basis.IDENTITY, rig.ramp_box.get_center())
	owner_vehicle.add_child(closed_collider)
	_ray.collision_mask = CONTACT_MASK
	_ray.hit_back_faces = false


# --- Comandos -------------------------------------------------------------------------------

## Bajar. false si ya está abierta o bajando.
func open() -> bool:
	if state == State.OPEN or state == State.LOWERING:
		return false
	_set_state(State.LOWERING)
	return true


## Subir. false si ya está cerrada o subiendo.
func close() -> bool:
	if state == State.CLOSED or state == State.RAISING:
		return false
	_set_state(State.RAISING)
	return true


## Baja si está cerrada o subiendo; si no, sube. Devuelve true si ahora baja.
func toggle() -> bool:
	if state == State.CLOSED or state == State.RAISING:
		open()
		return true
	close()
	return false


# --- Consultas ------------------------------------------------------------------------------

func is_closed() -> bool:
	return state == State.CLOSED


func is_open() -> bool:
	return state == State.OPEN


func is_moving() -> bool:
	return state == State.LOWERING or state == State.RAISING


func state_name() -> String:
	return STATE_NAMES[state]


func angle_deg() -> float:
	return rad_to_deg(angle)


func closed_angle_deg() -> float:
	return rad_to_deg(rig.ramp_closed_angle)


func open_angle_deg() -> float:
	return rad_to_deg(rig.ramp_open_angle)


func lower_seconds() -> float:
	return definition.ramp_lower_seconds


func raise_seconds() -> float:
	return definition.ramp_raise_seconds


## 0 cerrada … 1 en el ángulo de apoyo en llano (puede pasar de 1 si el suelo está más bajo).
func progress() -> float:
	return (angle - rig.ramp_closed_angle) / maxf(rig.ramp_open_angle - rig.ramp_closed_angle, 0.001)


## Sistema de la rampa (mundo) con el ángulo `at` (el actual si es NAN).
func frame(at: float = NAN) -> Transform3D:
	return vehicle.global_transform * Transform3D(Basis(Vector3.RIGHT, angle if is_nan(at) else at), rig.ramp_pivot)


## Punta del medio (mundo).
func tip_world() -> Vector3:
	var tips := rig.ramp_tips
	return frame() * (tips[tips.size() / 2] if not tips.is_empty() else Vector3.ZERO)


## JUG-291: por dónde se sale (sistema del vehículo): origen al pie y +Z hacia afuera. La rampa trasera, una sola.
func exit_frames() -> Array[Transform3D]:
	return [Transform3D(Basis.IDENTITY, rig.exit_point)]


# --- Paso -----------------------------------------------------------------------------------

func physics_step(delta: float) -> void:
	if not freeze and delta > 0.0:
		match state:
			State.LOWERING:
				_lower(delta)
			State.RAISING:
				var speed := (rig.ramp_open_angle - rig.ramp_closed_angle) / maxf(definition.ramp_raise_seconds, 0.05)
				angle = maxf(angle - speed * delta, rig.ramp_closed_angle)
				if angle <= rig.ramp_closed_angle:
					angle = rig.ramp_closed_angle
					_set_state(State.CLOSED)
	place_body(delta)


## La caja de la rampa va adonde quedará el casco al terminar este paso (como la de la torreta).
func place_body(delta: float) -> void:
	if body == null or not body.is_inside_tree():
		return
	body.global_transform = vehicle.predicted_transform(delta) * Transform3D(Basis(Vector3.RIGHT, angle), rig.ramp_pivot)


func _lower(delta: float) -> void:
	var speed := (rig.ramp_open_angle - rig.ramp_closed_angle) / maxf(definition.ramp_lower_seconds, 0.05)
	var next := minf(angle + speed * delta, rig.ramp_max_open_angle)
	var space := vehicle.get_world_3d().direct_space_state
	if _ray.exclude.is_empty():
		var own: Array[RID] = [vehicle.get_rid(), body.get_rid()]
		if vehicle.turret_body != null:
			own.append(vehicle.turret_body.get_rid())
		_ray.exclude = own
	var now := frame(angle)
	var then := frame(next)
	var best := 2.0
	var best_point := Vector3.INF
	for local in _probe:
		var from := now * local
		var to := then * local
		var step := to - from
		if step.length_squared() < 1e-10:
			continue
		# Un centímetro más allá: que no quede apenas encima del suelo.
		_ray.from = from
		_ray.to = to + step.normalized() * 0.01
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var fraction := clampf((hit["position"] - from).length() / step.length(), 0.0, 1.0)
		if fraction < best:
			best = fraction
			best_point = hit["position"]
	if best <= 1.0:
		angle = lerpf(angle, next, best)
		ground_contact = true
		contact_point = best_point
		_set_state(State.OPEN)
		touched_ground.emit(best_point)
		return
	angle = next
	if angle >= rig.ramp_max_open_angle:
		ground_contact = false
		contact_point = Vector3.INF
		_set_state(State.OPEN)


func _set_state(new_state: State) -> void:
	if new_state == state:
		return
	var was_closed := state == State.CLOSED
	state = new_state
	if new_state == State.LOWERING or new_state == State.RAISING:
		ground_contact = false
		contact_point = Vector3.INF
	# La caja que tapa el hueco solo con la rampa cerrada (cambiar una forma del cuerpo lo reconstruye
	# en Jolt: pasa una vez al empezar a bajar y otra al terminar de subir).
	if closed_collider != null:
		if was_closed:
			closed_collider.set_deferred("disabled", true)
		elif new_state == State.CLOSED:
			closed_collider.set_deferred("disabled", false)
	state_changed.emit(new_state)

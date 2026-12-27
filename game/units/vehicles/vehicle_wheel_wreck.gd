class_name VehicleWheelWreck
extends RefCounted

## JUG-294 (D563): qué le pasa a cada rueda cuando el vehículo explota. Lo crea `TrackedVehicle.wreck_wheels()` (lo llama
## VehicleDamageModel al explotar) y vale para ruedas y para orugas:
## - arrancada: sale despedida con física, entera y doblada o partida en dos (las más cercanas a la explosión, primero);
## - doblada: la llanta se tuerce y el brazo de la suspensión cede: la rueda queda volcada y ese rincón baja;
## - con neumáticos: revientan casi todos con la explosión; los que aguantan estallan después, por el calor.
## Reparte el trabajo: a lo sumo PER_STEP ruedas por paso físico, tapado por la bola de fuego.

enum Fate { BENT, TORN, LATE }

const PER_STEP: int = 1
## Partes de las ruedas que se arrancan y tope por lado (el casco no queda sin apoyo de un solo lado).
const TORN_SHARE := Vector2(0.25, 0.4)
const TORN_PER_SIDE: int = 2
## De las arrancadas, cuántas se parten en dos.
const SPLIT_CHANCE: float = 0.4
## Neumáticos que aguantan la explosión y estallan después (cantidad y segundos).
const LATE_COUNT := Vector2i(1, 2)
const LATE_SECONDS := Vector2(3.0, 16.0)
## Cuánto se vuelca (grados), se tuerce hacia un costado (grados) y cede el brazo (m).
const CAMBER_DEG := Vector2(9.0, 27.0)
const TOE_DEG := Vector2(4.0, 18.0)
const ARM_DROP := Vector2(0.03, 0.12)
## Con qué velocidad sale lo arrancado, hacia afuera y hacia arriba (m/s).
const OUT_SPEED := Vector2(5.0, 11.0)
const UP_SPEED := Vector2(3.0, 7.0)
const QUIET_SECONDS: float = 0.6
const ARM_SPEED: float = 1.2
const ROAD_WHEEL_MASS: float = 110.0


class Wheel:
	var fate: int = Fate.BENT
	var at: float = 0.0
	var done: bool = false
	var torn: bool = false
	var split: bool = false
	var camber: float = 0.0
	var toe: float = 0.0
	var arm: float = 0.0
	## Lo que cedió hasta ahora (0 a 1).
	var given: float = 0.0
	var node: int = -1
	var whole: Mesh


var vehicle: TrackedVehicle
var wheels: Array[Wheel] = []
var age: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init(owner: TrackedVehicle, local_center: Vector3, seed_value: int) -> void:
	vehicle = owner
	_rng.seed = seed_value
	for w in owner.rig.wheels.size():
		if owner.rig.wheels[w].kind == VehicleRig.Kind.ROAD:
			var wheel := Wheel.new()
			wheel.node = w
			wheels.append(wheel)
	_choose(local_center)


## Reparte los destinos: cuanto más cerca de la explosión, más probable que se arranque.
func _choose(center: Vector3) -> void:
	var order: Array = []
	for i in wheels.size():
		order.append([vehicle.road_wheels[i].center.distance_to(center) * _rng.randf_range(0.6, 1.4), i])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var torn_left := maxi(1, roundi(wheels.size() * _rng.randf_range(TORN_SHARE.x, TORN_SHARE.y)))
	var late_left := _rng.randi_range(LATE_COUNT.x, LATE_COUNT.y) if vehicle.tires != null else 0
	var per_side := [0, 0]
	for entry: Array in order:
		var i: int = entry[1]
		var wheel := wheels[i]
		var side := vehicle.road_track[i]
		wheel.at = _rng.randf_range(0.0, 0.2)
		if torn_left > 0 and per_side[side] < TORN_PER_SIDE:
			torn_left -= 1
			per_side[side] += 1
			wheel.fate = Fate.TORN
			wheel.split = _rng.randf() < SPLIT_CHANCE
	# Las más lejanas son las que aguantan un rato.
	for k in range(order.size() - 1, -1, -1):
		var i: int = order[k][1]
		var wheel := wheels[i]
		if late_left > 0 and wheel.fate == Fate.BENT and vehicle.tires.stage(i) == VehicleTires.Stage.OK:
			late_left -= 1
			wheel.fate = Fate.LATE
			wheel.at = _rng.randf_range(LATE_SECONDS.x, LATE_SECONDS.y)
		if wheel.fate == Fate.BENT:
			var out := signf(vehicle.road_wheels[i].center.x)
			wheel.camber = deg_to_rad(_rng.randf_range(CAMBER_DEG.x, CAMBER_DEG.y)) * (out if _rng.randf() < 0.7 else -out)
			wheel.toe = deg_to_rad(_rng.randf_range(TOE_DEG.x, TOE_DEG.y)) * (1.0 if _rng.randf() < 0.5 else -1.0)
			wheel.arm = _rng.randf_range(ARM_DROP.x, ARM_DROP.y)


# --- Consultas -----------------------------------------------------------------------------

func count(fate: int) -> int:
	var n := 0
	for w in wheels:
		n += 1 if w.fate == fate else 0
	return n


## Ya le pasó lo suyo a todas.
func is_done() -> bool:
	for w in wheels:
		if not w.done:
			return false
	return true


## La explosión tapa el ruido de los neumáticos que revientan con ella.
func is_quiet() -> bool:
	return age < QUIET_SECONDS


## Compresión de la suspensión de la rueda `i`: 0 si no está; menos si cedió su brazo.
func compress(i: int, raw: float) -> float:
	var w := wheels[i]
	if w.torn:
		return 0.0
	return raw - w.arm * w.given


## Cuánto sube la rueda `i` dentro del casco porque cedió el brazo (m).
func lift(i: int) -> float:
	return wheels[i].arm * wheels[i].given if vehicle.state.wheel_contact[i] else 0.0


## Giro que tuerce la rueda `i` (sistema del vehículo).
func tilt(i: int) -> Basis:
	var w := wheels[i]
	return Basis(Vector3.BACK, w.camber * w.given) * Basis(Vector3.UP, w.toe * w.given)


# --- Paso ----------------------------------------------------------------------------------

func step(delta: float) -> void:
	age += delta
	var left := PER_STEP
	for i in wheels.size():
		var w := wheels[i]
		if not w.done:
			if age >= w.at and left > 0:
				left -= 1
				w.done = true
				_break(i, w)
		elif w.given < 1.0 and w.fate == Fate.BENT:
			w.given = minf(1.0, w.given + delta * ARM_SPEED / 0.12)


func _break(i: int, w: Wheel) -> void:
	var out := vehicle.global_transform.basis.x * signf(vehicle.road_wheels[i].center.x)
	var along := vehicle.global_transform.basis.z * _rng.randf_range(-3.0, 3.0)
	var tires := vehicle.tires
	if w.fate == Fate.LATE:
		if tires.stage(i) < VehicleTires.Stage.BURST:
			tires.set_stage(i, VehicleTires.Stage.BURST, out * 2.0 + Vector3.UP * 2.0)
		return
	var push := out * _rng.randf_range(OUT_SPEED.x, OUT_SPEED.y) + Vector3.UP * _rng.randf_range(UP_SPEED.x, UP_SPEED.y) + along
	if tires != null:
		if vehicle.tire_visuals != null:
			vehicle.tire_visuals.bend(i, _rng.randi_range(0, TireMeshes.WARPS - 1), w.split)
		if w.fate == Fate.TORN:
			w.torn = true
			if tires.stage(i) < VehicleTires.Stage.BURST:
				tires.set_stage(i, VehicleTires.Stage.BURST, push * 0.5)
			tires.set_stage(i, VehicleTires.Stage.LOST, push)
		else:
			tires.set_stage(i, VehicleTires.Stage.BURST if _rng.randf() < 0.55 else VehicleTires.Stage.RIM, push * 0.6)
		return
	# Rueda de oruga: maciza, sin aire.
	var node := vehicle.wheel_nodes()[w.node] as MeshInstance3D
	if node != null and node.mesh != null:
		w.whole = node.mesh
		node.mesh = TireMeshes.warped(w.whole, _rng.randi_range(0, TireMeshes.WARPS - 1))
	if w.fate != Fate.TORN:
		return
	w.torn = true
	# Sin una de sus ruedas la cinta no aguanta.
	var track := vehicle.road_track[i]
	if not vehicle.is_track_broken(track):
		vehicle.damage_track(track, INF, vehicle.global_transform * vehicle.road_wheel_center(i), vehicle.global_transform * Vector3(0.0, 0.6, 0.0))
	if node == null or node.mesh == null:
		return
	var debris := TireDebris.of(vehicle)
	if debris != null:
		var velocity := vehicle.linear_velocity + push
		var spin := vehicle.global_transform.basis.x * _rng.randf_range(-12.0, 12.0) + along
		if w.split:
			debris.throw_halves(node.mesh, node.global_transform, ROAD_WHEEL_MASS * 0.5, velocity, spin, vehicle, _rng)
		else:
			var box := node.mesh.get_aabb()
			debris.throw_wheel([[node.mesh, Transform3D.IDENTITY]], node.global_transform, vehicle.road_wheels[i].radius * 0.95, box.size.x * 0.8,
				ROAD_WHEEL_MASS, velocity, spin, vehicle)
	node.mesh = null


## Vuelve a poner lo que cambió (laboratorio). Los neumáticos los repone VehicleTires.
func clear() -> void:
	for w in wheels:
		var node := vehicle.wheel_nodes()[w.node] as MeshInstance3D if w.node < vehicle.wheel_nodes().size() else null
		if w.whole != null and node != null:
			node.mesh = w.whole
	if vehicle.tire_visuals != null:
		vehicle.tire_visuals.unbend()
	if vehicle.is_inside_tree():
		var debris := TireDebris.of(vehicle)
		if debris != null:
			debris.clear_of(vehicle)

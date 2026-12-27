class_name VehicleGunner
extends Node

## JUG-215: artillero de un TrackedVehicle. Orden explícita `fire_at(point)`: la torreta y el cañón
## van al punto (estabilizados), y cuando el caño apunta a menos de AIM_TOLERANCE_DEG dispara según la
## cadencia elegida en el arma: un tiro (tiro a tiro) o una ráfaga corta de BURST_SHOTS. Después
## mantiene la puntería HOLD_SECONDS y vuelve la torreta al frente. Si en AIM_TIMEOUT no logra apuntar
## (punto fuera de los límites del cañón), abandona y avisa. `cancel()` suelta el gatillo y vuelve al
## frente. Sin orden no toca la torreta. Corre antes que el vehículo en cada paso.

signal fire_mission_finished(point: Vector3, shots: int)
signal fire_mission_failed(point: Vector3, reason: String)

enum Status { IDLE, AIMING, FIRING, HOLDING }

const STATUS_NAMES: PackedStringArray = ["sin blanco", "apuntando", "disparando", "manteniendo"]
const AIM_TOLERANCE_DEG: float = 1.0
const AIM_TIMEOUT: float = 6.0
const BURST_SHOTS: int = 3
const HOLD_SECONDS: float = 2.0
## Tiempo máximo con el gatillo apretado (s): si el arma no dispara, se abandona.
const FIRE_TIMEOUT: float = 3.0

var vehicle: TrackedVehicle
var status: Status = Status.IDLE
var target_point := Vector3.ZERO
## Disparos pedidos y hechos en la misión actual.
var shots_wanted: int = 0
var shots_done: int = 0
var _timer: float = 0.0
var _shots_at_start: int = 0


static func attach(target: TrackedVehicle) -> VehicleGunner:
	var gunner := VehicleGunner.new()
	gunner.name = "Gunner"
	gunner.vehicle = target
	target.add_child(gunner)
	return gunner


func _ready() -> void:
	process_physics_priority = -1


## Apunta a `point` y dispara: un tiro o una ráfaga corta según la cadencia (`shots` > 0 lo fija).
func fire_at(point: Vector3, shots: int = 0) -> void:
	if vehicle == null or vehicle.gun == null:
		fire_mission_failed.emit(point, "sin arma")
		return
	if vehicle.missile_launcher != null and vehicle.missile_launcher.is_busy():
		if vehicle.missile_launcher.state != VehicleMissileLauncher.State.AIMING:
			fire_mission_failed.emit(point, "está con el misil")
			return
	# JUG-290: la última orden manda: el cañón suelta el blanco que seguía el TOW.
	if vehicle.missile_launcher != null:
		vehicle.missile_launcher.release_target()
	vehicle.set_trigger(false)
	target_point = point
	var gun := vehicle.active_gun()
	if gun.is_empty():
		fire_mission_failed.emit(point, "sin munición")
		return
	var single := gun.definition.interval_ticks(gun.fire_mode) == 0
	shots_wanted = shots if shots > 0 else (1 if single else gun.definition.burst_for(gun.fire_mode, BURST_SHOTS))
	shots_done = 0
	status = Status.AIMING
	_timer = 0.0
	vehicle.aim_at(point)


## JUG-286: un misil contra `target` (o el punto). Deja la misión del cañón. false si el lanzador se niega.
func fire_missile(point: Vector3, target: TrackedVehicle = null) -> bool:
	if vehicle == null or vehicle.missile_launcher == null:
		return false
	if not vehicle.missile_launcher.refusal_for(point, target).is_empty():
		return vehicle.missile_launcher.engage(point, target)
	vehicle.set_trigger(false)
	status = Status.IDLE
	return vehicle.missile_launcher.engage(point, target)


## JUG-290: la torreta sigue a `target` sin tirar. Deja la misión del cañón.
func follow(target: TrackedVehicle) -> void:
	if vehicle == null or vehicle.missile_launcher == null or vehicle.missile_launcher.is_busy():
		return
	vehicle.set_trigger(false)
	status = Status.IDLE
	vehicle.missile_launcher.follow(target)


## Suelta el gatillo y vuelve la torreta al frente.
func cancel() -> void:
	if vehicle == null:
		return
	vehicle.set_trigger(false)
	if vehicle.missile_launcher != null and vehicle.missile_launcher.is_busy():
		vehicle.missile_launcher.stow()
	if vehicle.missile_launcher != null:
		vehicle.missile_launcher.release_target()
	_return_front()


## JUG-299: el jugador toma la mira: deja la misión y la torreta queda donde está.
func hand_over() -> void:
	vehicle.set_trigger(false)
	status = Status.IDLE
	vehicle.clear_aim()
	if vehicle.missile_launcher != null:
		vehicle.missile_launcher.release_target()


func status_name() -> String:
	return STATUS_NAMES[status]


## Ángulo (grados) entre el caño y la línea del muñón al punto.
func aim_error_degrees() -> float:
	return vehicle.active_gun().aim_error_degrees(target_point)


func _physics_process(delta: float) -> void:
	if vehicle == null or delta <= 0.0 or status == Status.IDLE:
		return
	_timer += delta
	match status:
		Status.AIMING:
			if aim_error_degrees() <= AIM_TOLERANCE_DEG:
				status = Status.FIRING
				_timer = 0.0
				_shots_at_start = vehicle.active_gun().shots_fired
				vehicle.set_trigger(true)
			elif _timer > AIM_TIMEOUT:
				var point := target_point
				_return_front()
				fire_mission_failed.emit(point, "no puede apuntar (fuera de los límites del cañón)")
		Status.FIRING:
			shots_done = vehicle.active_gun().shots_fired - _shots_at_start
			# JUG-291: cambiando la cinta espera y sigue con lo que falta.
			if vehicle.active_gun().is_reloading():
				_timer = 0.0
			if shots_done >= shots_wanted or _timer > FIRE_TIMEOUT:
				vehicle.set_trigger(false)
				status = Status.HOLDING
				_timer = 0.0
				fire_mission_finished.emit(target_point, shots_done)
		Status.HOLDING:
			if _timer > HOLD_SECONDS:
				_return_front()


func _return_front() -> void:
	status = Status.IDLE
	vehicle.aim_angles(0.0, 0.0)

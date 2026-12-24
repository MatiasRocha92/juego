class_name SoldierRecovery
extends RefCounted

## Recuperación tras el tratamiento (D111, D112): se levanta, camina hasta su fusil, que
## sigue donde cayó, se coloca junto a él y lo recoge. Es estado de simulación: mientras
## dura, la orden del soldado espera (`Locomotion.held`) y no dispara. Lo avanza `Soldier`
## en cada paso físico; el sitio donde pararse lo da su presentación (`pickup_stance`), que
## es dueña del fusil.
## D118: nunca gira de golpe ni camina de lado. Lejos del sitio, gira dando pasos en el lugar
## (`stepping`) hasta mirar a menos de WALK_ALIGNED_DEGREES de él y solo entonces camina,
## corrigiendo el rumbo mientras avanza. Cerca, se acerca con pasos cortos a SHUFFLE_SPEED
## mientras se orienta como debe quedar, y al final termina de girar con pasos en el lugar.

enum Phase { NONE, GETTING_UP, FETCHING, PICKING_UP }

## Duración de `get_up` (40 cuadros a 24 por segundo) y de `pickup`.
const GET_UP_SECONDS: float = 40.0 / 24.0
## D114: 46 cuadros; arrodillado se lleva el fusil al hombro antes de levantarse.
const PICKUP_SECONDS: float = 46.0 / 24.0
## Paso tranquilo hasta el fusil (m/s).
const FETCH_SPEED: float = 1.2
## D118: pasos cortos para colocarse junto al fusil (m/s).
const SHUFFLE_SPEED: float = 0.5
const ARRIVE_DISTANCE: float = 0.05
## Más cerca que esto ya no se encara al fusil: da pasos cortos mientras se orienta.
const SIDESTEP_DISTANCE: float = 0.5
const TURN_DEGREES_PER_SECOND: float = 180.0
## D118: camina solo si su frente está a menos de esto del sitio; si no, primero gira.
const WALK_ALIGNED_DEGREES: float = 45.0
const ALIGNED_DEGREES: float = 3.0
## Si no llega (algo le tapa el paso), lo recoge desde donde esté.
const FETCH_TIMEOUT_SECONDS: float = 6.0

var phase: Phase = Phase.NONE
## Donde se para y hacia dónde mira para recoger el fusil (FETCHING).
var target: Vector3 = Vector3.INF
var target_yaw: float = 0.0
## D118: gira o se coloca con pasos cortos (para la presentación: `turn_step_empty`).
var stepping: bool = false
var _phase_end_tick: int = 0
var _fetch_deadline_tick: int = 0


func start(tick: int) -> void:
	phase = Phase.GETTING_UP
	_phase_end_tick = tick + _ticks(GET_UP_SECONDS)


func cancel() -> void:
	phase = Phase.NONE
	target = Vector3.INF
	stepping = false


func is_active() -> bool:
	return phase != Phase.NONE


func step(body: Soldier, tick: int, delta: float) -> void:
	match phase:
		Phase.GETTING_UP:
			if tick >= _phase_end_tick:
				_start_fetch(body, tick)
		Phase.FETCHING:
			_fetch(body, tick, delta)
		Phase.PICKING_UP:
			if tick >= _phase_end_tick:
				phase = Phase.NONE


## Sin fusil en el suelo (sin modelo, o ya en la mano), termina aquí.
func _start_fetch(body: Soldier, tick: int) -> void:
	var visual := body.visual()
	var stance: Dictionary = visual.pickup_stance() if visual != null and visual.is_inside_tree() else {}
	if stance.is_empty():
		cancel()
		return
	var point: Vector3 = stance["position"]
	target = Vector3(point.x, body.global_position.y, point.z)
	target_yaw = stance["yaw"]
	phase = Phase.FETCHING
	_fetch_deadline_tick = tick + _ticks(FETCH_TIMEOUT_SECONDS)


## Camina hasta el sitio sin atravesar nada (`move_and_slide`), se orienta y empieza a recogerlo.
func _fetch(body: Soldier, tick: int, delta: float) -> void:
	var late := tick >= _fetch_deadline_tick
	var offset := GroundMath.flat(target - body.global_position)
	var distance := offset.length()
	if distance > ARRIVE_DISTANCE and not late:
		var speed := SHUFFLE_SPEED
		if distance > SIDESTEP_DISTANCE:
			var yaw := GroundMath.yaw_toward(offset)
			_turn_to(body, yaw, delta)
			if absf(wrapf(yaw - body.rotation.y, -PI, PI)) > deg_to_rad(WALK_ALIGNED_DEGREES):
				stepping = true
				return
			speed = FETCH_SPEED
			stepping = false
		else:
			_turn_to(body, target_yaw, delta)
			stepping = true
		body.velocity = offset / distance * minf(speed, distance / delta)
		body.move_and_slide()
		body.velocity = Vector3.ZERO
		return
	stepping = true
	if not _turn_to(body, target_yaw, delta) and not late:
		return
	stepping = false
	phase = Phase.PICKING_UP
	_phase_end_tick = tick + _ticks(PICKUP_SECONDS)


## Gira hacia `yaw` a velocidad limitada; true si ya está orientado.
func _turn_to(body: Soldier, yaw: float, delta: float) -> bool:
	var difference := wrapf(yaw - body.rotation.y, -PI, PI)
	var step := deg_to_rad(TURN_DEGREES_PER_SECOND) * delta
	body.rotation.y += clampf(difference, -step, step)
	return absf(difference) <= deg_to_rad(ALIGNED_DEGREES)


static func _ticks(seconds: float) -> int:
	return ceili(seconds * SimulationClock.TICKS_PER_SECOND)

class_name FireReaction
extends Node

## JUG-082 (D269): reacción al fuego recibido. A quien le pasa un disparo cerca o le da
## (SuppressionService.pressured) y no ve a ningún enemigo, se gira hacia donde oyó los tiros: su
## último contacto en ThreatMemory si es de hace nada (la zona oída de HearingService, con su error
## de rumbo y distancia; nunca la posición del tirador). Así puede verlo (PerceptionService) y
## responder (AutonomousFire); antes seguía mirando a otro lado mientras lo abatían.
## Solo parado y sin orden propia en curso (al moverse, MovingFire; con una orden, la cumple), sin
## estar disparando ni recuperándose. Gira a TURN_DEGREES_PER_SECOND y se mantiene mirando hasta
## REACT_SECONDS; mientras, RoomClearing y AutonomousCover no lo giran (`Soldier.is_alerted`). Si
## empieza a disparar, lo gira FireControl y la alerta termina.

## La zona oída tiene que ser de como mucho estos ticks antes (la del mismo disparo).
const HEARD_WINDOW_TICKS: int = 30
const REACT_SECONDS: float = 1.5
const TURN_DEGREES_PER_SECOND: float = 540.0
## Si ya mira a menos de esto de la zona, no se gira.
const FACING_TOLERANCE_DEGREES: float = 20.0

## Apagado en las pruebas que necesitan que nadie se gire por su cuenta.
var enabled: bool = true
## Veces que alguien se giró hacia unos disparos (pruebas y medidas).
var reacted_count: int = 0
var _clock: SimulationClock
## entity_id -> Soldier: recibieron presión en este tick (se decide en el siguiente paso, ya escrita
## la zona oída).
var _pending: Dictionary = {}
## entity_id -> Soldier: girándose.
var _alerted: Dictionary = {}


func setup(suppression: SuppressionService, clock: SimulationClock) -> void:
	_clock = clock
	suppression.pressured.connect(_on_pressured)


func _on_pressured(soldier: Soldier) -> void:
	if enabled:
		_pending[soldier.entity_id] = soldier


func _physics_process(delta: float) -> void:
	if _clock == null:
		return
	for soldier: Soldier in _pending.values():
		if is_instance_valid(soldier):
			_try_react(soldier)
	_pending.clear()
	for entity_id: String in _alerted.keys():
		var soldier := _alerted[entity_id] as Soldier
		if not is_instance_valid(soldier) or not soldier.is_alerted() or not _may_turn(soldier):
			if is_instance_valid(soldier):
				soldier.alert_until_tick = -1
			_alerted.erase(entity_id)
			continue
		soldier.rotation.y = rotate_toward(soldier.rotation.y, GroundMath.yaw_toward(soldier.alert_direction),
			deg_to_rad(TURN_DEGREES_PER_SECOND) * delta)


func _try_react(soldier: Soldier) -> void:
	if not _may_turn(soldier) or not soldier.memory.visible_records().is_empty():
		return
	var memory := soldier.memory
	if memory.last_contact_tick < 0 or _clock.tick - memory.last_contact_tick > HEARD_WINDOW_TICKS:
		return
	var direction := GroundMath.flat(memory.last_contact_position - soldier.global_position)
	if direction.length() < 0.5:
		return
	direction = direction.normalized()
	if not soldier.is_alerted() and rad_to_deg(soldier.get_facing().angle_to(direction)) <= FACING_TOLERANCE_DEGREES:
		return
	if not soldier.is_alerted():
		reacted_count += 1
	soldier.alert_direction = direction
	soldier.alert_until_tick = _clock.tick + roundi(REACT_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_alerted[soldier.entity_id] = soldier


func _may_turn(soldier: Soldier) -> bool:
	return soldier.is_capable() and not soldier.is_recovering() and not soldier.locomotion.is_moving \
		and not soldier.has_active_order() and not soldier.fire_control.is_busy() and not soldier.lean.is_active() \
		and not soldier.posture.stays_down()

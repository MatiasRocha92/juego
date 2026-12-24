class_name BlindFire
extends Node

## JUG-083 (D270): disparar a través de una pared fina al oír a alguien detrás. Tras cada barrido, un
## soldado parado, sin orden, sin ver a ningún enemigo y que puede disparar por su cuenta, que tiene
## una zona oída (pasos, disparos; HearingService) de hace como mucho FRESH_TICKS a menos de
## MAX_DISTANCE, tira una ráfaga de BURST_SECONDS a esa zona si entre él y ella hay justo una pared
## fina (LineOfFire.is_penetrable) y nada más (ni compañeros cerca de la línea, también detrás:
## FireControl.through_wall_count). SUPPRESS propio con THROUGH_WALL_PARAMETER.
## Apunta a la zona oída, con su error: nunca a la posición del enemigo (no es un aimbot; puede fallar
## y fallará a menudo). Como mucho una ráfaga cada COOLDOWN_SECONDS. Con alto el fuego, no.
## Sin pared (al descubierto) no dispara a lo que oye: eso no es esta conducta.

const FRESH_TICKS: int = 45
const MAX_DISTANCE: float = 10.0
const BURST_SECONDS: float = 1.0
const COOLDOWN_SECONDS: float = 4.0
const RETRY_TICKS: int = 30
const FIRE_TEXT: String = "[FUEGO] %s dispara a través de la pared hacia lo que oye (a %.0f m)"

## Apagado en las pruebas que necesitan que nadie dispare por su cuenta.
var enabled: bool = true
## Ráfagas tiradas (pruebas y medidas).
var fired_count: int = 0
var _dispatcher: CommandDispatcher
var _clock: SimulationClock
## entity_id -> tick desde el que puede volver a intentarlo.
var _next_tick: Dictionary = {}


func setup(dispatcher: CommandDispatcher, perception: PerceptionService, clock: SimulationClock) -> void:
	_dispatcher = dispatcher
	_clock = clock
	perception.scanned.connect(_on_scanned)


func _on_scanned(observer: Soldier) -> void:
	if not enabled or not observer.is_capable() or observer.is_recovering() or observer.locomotion.is_moving \
			or observer.has_active_order() or observer.fire_control.is_busy() or observer.lean.is_active() \
			or observer.posture.stays_down() or observer.fire_stance == Soldier.FireStance.HOLD_FIRE \
			or _dispatcher.has_player_order(observer.entity_id) or not observer.memory.visible_records().is_empty():
		return
	var id := observer.entity_id
	if _clock.tick < int(_next_tick.get(id, 0)):
		return
	var best: ThreatRecord = null
	for record in observer.memory.records():
		if record.source != "sound" or _clock.tick - record.observed_tick > FRESH_TICKS \
				or GroundMath.reach_distance(observer.global_position, record.last_position) > MAX_DISTANCE:
			continue
		if best == null or record.observed_tick > best.observed_tick:
			best = record
	if best == null:
		return
	if observer.fire_control.through_wall_count(best.last_position) != 1:
		_next_tick[id] = _clock.tick + RETRY_TICKS
		return
	var command := _dispatcher.create_command(Command.Kind.SUPPRESS, Command.AUTONOMOUS_ISSUER_ID, observer.faction_id,
		[id] as Array[String], best.last_position)
	command.parameters = {Command.SECONDS_PARAMETER: BURST_SECONDS, Command.THROUGH_WALL_PARAMETER: true}
	var result := _dispatcher.submit(command)
	if result.accepted_actor_ids.is_empty():
		_next_tick[id] = _clock.tick + RETRY_TICKS
		return
	fired_count += 1
	_next_tick[id] = _clock.tick + roundi(COOLDOWN_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_dispatcher.notify(FIRE_TEXT % [id, GroundMath.flat_distance(observer.global_position, best.last_position)])

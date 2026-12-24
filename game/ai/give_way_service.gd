class_name GiveWayService
extends Node

## JUG-084 (D271): los soldados sin orden dejan pasar a los que tienen una. Cuando uno que anda con
## una orden se encuentra a un compañero quieto en su camino y no puede rodearlo, le pide paso
## (`Locomotion.give_way`): si cabe a un lado, se arrima solo (D259). Si no cabe (escalera de una
## plaza, pasillo estrecho), Locomotion avisa (`way_blocked`) y este servicio le da una orden
## autónoma de retirarse hacia donde va el otro hasta salir de su línea (`Locomotion.back_off_point`).
## Solo a quien no tiene orden propia (ni del jugador ni en curso), y como mucho una cada
## COOLDOWN_SECONDS. La orden autónoma no borra el puesto que vigila (`Soldier.watch_point`).
## Después vuelve a donde estaba: quieto RETURN_DELAY_SECONDS y sin nadie a menos de CLEAR_RADIUS de
## su sitio, otra orden autónoma de vuelta (si entretanto no recibió otra orden).

const COOLDOWN_SECONDS: float = 3.0
const YIELD_TEXT: String = "[PASO] %s se aparta para dejar pasar"
const RETURN_DELAY_SECONDS: float = 1.0
const CLEAR_RADIUS: float = 1.2
## Si en este tiempo no puede volver, se queda donde está.
const RETURN_TIMEOUT_SECONDS: float = 20.0

## Apagado en las pruebas que necesitan que nadie se mueva por su cuenta.
var enabled: bool = true
## Veces que alguien se retiró para dejar paso (pruebas y medidas).
var yielded_count: int = 0
var _dispatcher: CommandDispatcher
var _clock: SimulationClock
## entity_id -> tick desde el que puede volver a retirarse.
var _next_tick: Dictionary = {}
## entity_id -> {soldier, origin, since (tick de la retirada), idle (tick desde que está quieto)}.
var _returns: Dictionary = {}
var _registry: EntityRegistry


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, clock: SimulationClock) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock


func register(soldier: Soldier) -> void:
	soldier.locomotion.way_blocked.connect(_on_way_blocked.bind(soldier))
	soldier.tree_exiting.connect(func() -> void:
		_next_tick.erase(soldier.entity_id)
		_returns.erase(soldier.entity_id))


func _on_way_blocked(from: Vector3, ahead: Vector3, requester_id: String, soldier: Soldier) -> void:
	# Quien vuelve a su sitio tras apartarse no hace apartarse a otro: espera y reintenta (si no, dos
	# que vuelven se apartaban el uno al otro sin fin, SC-01).
	var requester := _registry.get_entity(requester_id) as Soldier if not requester_id.is_empty() else null
	if requester != null and requester.giving_way:
		return
	if not enabled or _clock == null or not is_instance_valid(soldier) or not soldier.is_capable() \
			or soldier.has_active_order() or _dispatcher.has_player_order(soldier.entity_id) \
			or _clock.tick < int(_next_tick.get(soldier.entity_id, 0)):
		return
	var origin := soldier.global_position
	var point := soldier.locomotion.back_off_point(origin, from, ahead)
	if not point.is_finite():
		return
	var command := _dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, soldier.faction_id,
		[soldier.entity_id] as Array[String], point)
	command.parameters = {Command.PRECISE_PARAMETER: true}
	var result := _dispatcher.submit(command)
	if result.accepted_actor_ids.is_empty():
		return
	yielded_count += 1
	# Vuelve al sitio de antes de la primera retirada.
	if not _returns.has(soldier.entity_id):
		_returns[soldier.entity_id] = {"soldier": soldier, "origin": origin, "since": _clock.tick, "idle": -1}
	soldier.giving_way = true
	_next_tick[soldier.entity_id] = _clock.tick + roundi(COOLDOWN_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_dispatcher.notify(YIELD_TEXT % soldier.entity_id)


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	for entity_id: String in _returns.keys():
		var entry: Dictionary = _returns[entity_id]
		var soldier := entry["soldier"] as Soldier
		if not is_instance_valid(soldier) or not soldier.is_capable() or _dispatcher.has_player_order(entity_id) \
				or _clock.tick - int(entry["since"]) > roundi(RETURN_TIMEOUT_SECONDS * SimulationClock.TICKS_PER_SECOND):
			_end(entity_id, soldier)
			continue
		if soldier.has_active_order():
			entry["idle"] = -1
			continue
		if int(entry["idle"]) < 0:
			entry["idle"] = _clock.tick
		var origin: Vector3 = entry["origin"]
		if GroundMath.reach_distance(soldier.global_position, origin) < 0.3:
			_end(entity_id, soldier)
			continue
		if _clock.tick - int(entry["idle"]) < roundi(RETURN_DELAY_SECONDS * SimulationClock.TICKS_PER_SECOND) or _occupied(origin, soldier):
			continue
		var command := _dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, soldier.faction_id,
			[entity_id] as Array[String], origin)
		command.parameters = {Command.PRECISE_PARAMETER: true}
		# Sigue apuntado hasta llegar: si la vuelta se bloquea, lo reintenta (hasta RETURN_TIMEOUT_SECONDS).
		_dispatcher.submit(command)
		entry["idle"] = -1


## Ya no se aparta: vuelve (o se rinde). La orden de vuelta va a su puesto: CoverService la sigue.
func _end(entity_id: String, soldier: Soldier) -> void:
	_returns.erase(entity_id)
	if is_instance_valid(soldier):
		soldier.giving_way = false


func _occupied(point: Vector3, except: Soldier) -> bool:
	for other in _registry.soldiers():
		if other != except and other.is_capable() and GroundMath.reach_distance(other.global_position, point) < CLEAR_RADIUS:
			return true
	return false

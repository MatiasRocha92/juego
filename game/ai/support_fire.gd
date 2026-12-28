class_name SupportFire
extends Node

## JUG-302: APOYO. Los elegidos cubren con fuego a los compañeros que avanzan: mientras alguno de su bando se mueve
## cerca (ALLY_RANGE), suprimen lo que ellos mismos recuerdan del enemigo (o lo que vio otro del grupo de apoyo), en
## tandas de BURST_SECONDS, cada uno empezando por una amenaza distinta. Con todos quietos dejan de suprimir y tiran
## como siempre. No se mueven. Termina con otra orden del jugador (menos la postura de fuego) o apretando otra vez.
## Con «No disparar» puesto, no tiran.

signal changed

const CHECK_SECONDS: float = 1.0
const BURST_SECONDS: float = 4.0
const ALLY_RANGE: float = 80.0
const MAX_THREATS: int = 4
const TEXT_START: String = "[APOYO] %d soldado(s) cubren con fuego a los que avanzan"
const TEXT_STOP: String = "[APOYO] %d soldado(s) dejan de cubrir"

var _dispatcher: CommandDispatcher
var _clock: SimulationClock
var _units_root: Node
## entity_id → Soldier.
var _supporting: Dictionary = {}


func setup(dispatcher: CommandDispatcher, clock: SimulationClock, units_root: Node) -> void:
	_dispatcher = dispatcher
	_clock = clock
	_units_root = units_root
	dispatcher.command_resolved.connect(_on_command_resolved)


func is_supporting(entity_id: String) -> bool:
	return _supporting.has(entity_id)


func start(units: Array[Soldier]) -> int:
	var count := 0
	for unit in units:
		if unit.is_capable() and not unit.surrendered and not unit.is_aboard() and not _supporting.has(unit.entity_id):
			_supporting[unit.entity_id] = unit
			count += 1
	if count > 0:
		_dispatcher.notify(TEXT_START % count)
		changed.emit()
	return count


func stop(units: Array[Soldier]) -> void:
	var count := 0
	for unit in units:
		if _supporting.erase(unit.entity_id):
			count += 1
			if unit.fire_control.is_suppressing:
				unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	if count > 0:
		_dispatcher.notify(TEXT_STOP % count)
		changed.emit()


func _physics_process(_delta: float) -> void:
	if _supporting.is_empty() or _clock.tick % roundi(CHECK_SECONDS * SimulationClock.TICKS_PER_SECOND) != 0:
		return
	for entity_id: String in _supporting.keys():
		var unit: Variant = _supporting[entity_id]
		if not is_instance_valid(unit) or not (unit as Soldier).is_capable() or (unit as Soldier).surrendered or (unit as Soldier).is_aboard():
			_supporting.erase(entity_id)
			changed.emit()
	var shared: Array[Vector3] = []
	for unit: Soldier in _supporting.values():
		for record in unit.memory.strongest(MAX_THREATS):
			shared.append(record.last_position)
	if shared.is_empty():
		return
	var index := 0
	for unit: Soldier in _supporting.values():
		index += 1
		if unit.locomotion.is_moving or unit.fire_control.is_suppressing or unit.weapon.is_out_of_ammo() \
				or unit.fire_stance == Soldier.FireStance.HOLD_FIRE or _dispatcher.has_player_order(unit.entity_id) \
				or not _someone_advances(unit):
			continue
		_suppress(unit, shared, index)


func _someone_advances(unit: Soldier) -> bool:
	for node in _units_root.get_children():
		var ally := node as Soldier
		if ally != null and ally.faction_id == unit.faction_id and not _supporting.has(ally.entity_id) and ally.is_capable() \
				and ally.locomotion.is_moving and GroundMath.flat_distance(ally.global_position, unit.global_position) <= ALLY_RANGE:
			return true
	return false


func _suppress(unit: Soldier, shared: Array[Vector3], index: int) -> void:
	var points: Array[Vector3] = []
	for record in unit.memory.strongest(MAX_THREATS):
		points.append(record.last_position)
	if points.is_empty():
		points = shared
	for k in points.size():
		var point := points[(index + k) % points.size()]
		if not unit.fire_control.suppress_blocker(point).is_empty():
			continue
		var command := _dispatcher.create_command(Command.Kind.SUPPRESS, Command.SQUAD_ISSUER_ID, unit.faction_id,
			[unit.entity_id] as Array[String], point)
		command.parameters = {Command.SECONDS_PARAMETER: BURST_SECONDS}
		_dispatcher.submit(command)
		return


func _on_command_resolved(result: CommandResult) -> void:
	if result.issuer_id == Command.SQUAD_ISSUER_ID or result.issuer_id == Command.AUTONOMOUS_ISSUER_ID \
			or result.kind == Command.Kind.keys()[Command.Kind.SET_FIRE_STANCE]:
		return
	var before := _supporting.size()
	for entity_id in result.accepted_actor_ids:
		_supporting.erase(entity_id)
	if _supporting.size() != before:
		changed.emit()

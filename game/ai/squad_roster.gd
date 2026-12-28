class_name SquadRoster
extends Node

## Escuadrones de la batalla (D121). Uno por batalla (`Lab.squads`, creado en código) y único
## escritor de quién pertenece a qué escuadrón y de su política de rescate.
## - Al aparecer, cada soldado entra en el primer escuadrón de su bando con sitio (menos de
##   SQUAD_SIZE vivos) o abre uno nuevo (`assign`).
## - Al morir sale del suyo; un escuadrón sin miembros se disuelve. Abatidos y estabilizados
##   siguen siendo miembros.
## - `merge` une un escuadrón a otro si entre los dos no pasan de SQUAD_SIZE capaces.
## Lo leen CasualtyCare (política de rescate), SelectionController, SquadPanel y Hud.

signal squads_changed

const SQUAD_SIZE: int = 6
const ID_FORMAT: String = "%s-ESC-%d"

## Política de los escuadrones nuevos (los laboratorios y pruebas pueden cambiarla).
var default_rescue_policy: Squad.RescuePolicy = Squad.RescuePolicy.PRUDENT
var _registry: EntityRegistry
var _squads: Array[Squad] = []
## entity_id → Squad.
var _squad_of: Dictionary = {}
## faction_id → último número usado.
var _serial: Dictionary = {}


func setup(registry: EntityRegistry) -> void:
	_registry = registry


## Pone a `soldier` en el primer escuadrón de su bando con sitio, o en uno nuevo.
func assign(soldier: Soldier) -> Squad:
	if _squad_of.has(soldier.entity_id):
		return _squad_of[soldier.entity_id]
	var squad: Squad = null
	for candidate in squads_of(soldier.faction_id):
		if candidate.member_ids.size() < SQUAD_SIZE:
			squad = candidate
			break
	if squad == null:
		squad = _create(soldier.faction_id)
	_add(squad, soldier)
	squads_changed.emit()
	return squad


func squad_of(entity_id: String) -> Squad:
	return _squad_of.get(entity_id)


func get_squad(squad_id: String) -> Squad:
	for squad in _squads:
		if squad.squad_id == squad_id:
			return squad
	return null


## Escuadrones del bando, por número.
func squads_of(faction_id: String) -> Array[Squad]:
	var found: Array[Squad] = []
	for squad in _squads:
		if squad.faction_id == faction_id:
			found.append(squad)
	return found


func all_squads() -> Array[Squad]:
	return _squads.duplicate()


## Miembros del escuadrón (vivos), en su orden.
func members(squad: Squad) -> Array[Soldier]:
	var found: Array[Soldier] = []
	for entity_id in squad.member_ids:
		var soldier := _registry.get_entity(entity_id) as Soldier
		if soldier != null:
			found.append(soldier)
	return found


func capable_members(squad: Squad) -> Array[Soldier]:
	var found: Array[Soldier] = []
	for soldier in members(squad):
		if soldier.is_capable():
			found.append(soldier)
	return found


## El primer capaz, o null.
func leader_of(squad: Squad) -> Soldier:
	var capable := capable_members(squad)
	return capable[0] if not capable.is_empty() else null


## Miembros fuera de combate (abatidos, críticos o estabilizados).
func casualty_count(squad: Squad) -> int:
	return members(squad).size() - capable_members(squad).size()


## Si `a` y `b` son del mismo escuadrón.
func same_squad(a: Soldier, b: Soldier) -> bool:
	var squad := squad_of(a.entity_id)
	return squad != null and squad == squad_of(b.entity_id)


## Política de rescate para un herido: la de su escuadrón (IMMEDIATE si no tiene).
func rescue_policy_for(entity_id: String) -> Squad.RescuePolicy:
	var squad := squad_of(entity_id)
	return squad.rescue_policy if squad != null else Squad.RescuePolicy.IMMEDIATE


func set_rescue_policy(squad_id: String, policy: Squad.RescuePolicy) -> void:
	var squad := get_squad(squad_id)
	if squad == null or squad.rescue_policy == policy:
		return
	squad.rescue_policy = policy
	squads_changed.emit()


## Avance directo o táctico (D126).
func set_tactical_advance(squad_id: String, tactical: bool) -> void:
	var squad := get_squad(squad_id)
	if squad == null or squad.tactical_advance == tactical:
		return
	squad.tactical_advance = tactical
	squads_changed.emit()


## Entrar despejando las habitaciones (D224).
func set_clear_rooms(squad_id: String, clear: bool) -> void:
	var squad := get_squad(squad_id)
	if squad == null or squad.clear_rooms == clear:
		return
	squad.clear_rooms = clear
	squads_changed.emit()


## JUG-061 (D245): qué hace el apoyo exterior en una entrada (Squad.SUPPORT_*).
func set_entry_support(squad_id: String, mode: String) -> void:
	var squad := get_squad(squad_id)
	if squad == null or squad.entry_support == mode or not Squad.SUPPORT_MODES.has(mode):
		return
	squad.entry_support = mode
	squads_changed.emit()


## Saltos sucesivos o alternos (D129).
func set_bound_mode(squad_id: String, mode: Squad.BoundMode) -> void:
	var squad := get_squad(squad_id)
	if squad == null or squad.bound_mode == mode:
		return
	squad.bound_mode = mode
	squads_changed.emit()


## JUG-302: el paso del clic simple (Squad.MARCHES).
func set_march(squad_id: String, march: String) -> void:
	var squad := get_squad(squad_id)
	if squad == null or squad.march == march or not Squad.MARCHES.has(march):
		return
	squad.march = march
	squads_changed.emit()


## Todos los escuadrones (de un bando, o de todos con "") pasan a `policy`.
func set_rescue_policy_all(policy: Squad.RescuePolicy, faction_id: String = "") -> void:
	default_rescue_policy = policy
	for squad in _squads:
		if faction_id.is_empty() or squad.faction_id == faction_id:
			squad.rescue_policy = policy
	squads_changed.emit()


## Por qué no se puede unir `from_id` a `into_id`, o "".
func merge_blocker(from_id: String, into_id: String) -> String:
	var from := get_squad(from_id)
	var into := get_squad(into_id)
	if from == null or into == null:
		return "escuadrón desconocido"
	if from == into:
		return "es el mismo escuadrón"
	if from.faction_id != into.faction_id:
		return "son de bandos distintos"
	var capable := capable_members(from).size() + capable_members(into).size()
	if capable > SQUAD_SIZE:
		return "juntos serían %d capaces (máximo %d)" % [capable, SQUAD_SIZE]
	return ""


## Une `from_id` a `into_id`: sus miembros (también los caídos) pasan detrás de los de
## `into_id` y `from_id` se disuelve. Devuelve "" o el motivo del rechazo.
func merge(from_id: String, into_id: String) -> String:
	var blocker := merge_blocker(from_id, into_id)
	if not blocker.is_empty():
		return blocker
	var from := get_squad(from_id)
	var into := get_squad(into_id)
	for entity_id in from.member_ids:
		into.member_ids.append(entity_id)
		_squad_of[entity_id] = into
	from.member_ids.clear()
	_squads.erase(from)
	squads_changed.emit()
	return ""


## JUG-258: pasa a `soldier` a `squad` (null: uno nuevo de su bando), fuera del que tuviera. La tripulación de un
## vehículo es su propia escuadra (no se mezcla con la infantería). Devuelve la escuadra.
func move_to_squad(soldier: Soldier, squad: Squad = null) -> Squad:
	remove(soldier.entity_id)
	if squad == null:
		squad = _create(soldier.faction_id)
	_add(squad, soldier)
	squads_changed.emit()
	return squad


## Lo llama el laboratorio al morir un soldado.
func remove(entity_id: String) -> void:
	var squad: Squad = _squad_of.get(entity_id)
	if squad == null:
		return
	_squad_of.erase(entity_id)
	squad.member_ids.erase(entity_id)
	if squad.member_ids.is_empty():
		_squads.erase(squad)
	squads_changed.emit()


func _create(faction_id: String) -> Squad:
	var squad := Squad.new()
	var number: int = _serial.get(faction_id, 0) + 1
	_serial[faction_id] = number
	squad.squad_id = ID_FORMAT % [faction_id, number]
	squad.faction_id = faction_id
	squad.number = number
	squad.rescue_policy = default_rescue_policy
	_squads.append(squad)
	return squad


func _add(squad: Squad, soldier: Soldier) -> void:
	squad.member_ids.append(soldier.entity_id)
	_squad_of[soldier.entity_id] = squad

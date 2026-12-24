class_name EnemyCommander
extends Node

## F6-8 (D279, M4-F): mando de un bando controlado por la IA (doc 03 §6): defender un objetivo →
## observar la presión → asignar la reserva → contraatacar una oportunidad conocida → retirarse si
## pierde capacidad. Da órdenes con el mismo sistema que el jugador (CommandDispatcher, emisor
## ISSUER_ID: cuentan como órdenes «forzadas», que la conducta autónoma no pisa).
## Objetivo genérico: cualquier Building (generado o puesto por un mapa o un addon); nada depende del
## generador de casas.
## **Fotografía de inteligencia propia:** solo lo que sus soldados han visto u oído, y como un
## parte por radio: cada amenaza de sus memorias llega al mando REPORT_DELAY_SECONDS después de
## observarla, y se olvida a los INTEL_SECONDS. Nunca consulta dónde están de verdad los enemigos.
## Decide cada DECISION_SECONDS por utilidad (UtilityDecision, como F6-1, visible en `decision`):
## - mantener: HOLD_SCORE;
## - reforzar (reserva a defender el objetivo): presión / PRESSURE_FULL, si queda reserva;
## - contraatacar (la reserva, flanqueando, hacia los enemigos conocidos): ventaja / COUNTER_ODDS
##   (fuerza propia capaz / enemigos conocidos cerca del objetivo), si queda reserva y el parte es
##   reciente (FRESH_SECONDS);
## - retirarse (todos al punto de repliegue, corriendo y flanqueando): sube al perder capacidad,
##   1,1 al bajar de RETREAT_FRACTION de la fuerza inicial (gana a todo lo demás).
## Presión = enemigos conocidos a menos de PRESSURE_RADIUS del objetivo + 2 × bajas propias en los
## últimos CASUALTY_SECONDS. Cada acción, una vez (la reserva solo se compromete una vez).

signal decided(decision: UtilityDecision)

const ISSUER_ID: String = "mando"
const REPORT_DELAY_SECONDS: float = 2.0
const INTEL_SECONDS: float = 60.0
const DECISION_SECONDS: float = 2.0
const FRESH_SECONDS: float = 15.0
const PRESSURE_RADIUS: float = 30.0
const CASUALTY_SECONDS: float = 30.0
const PRESSURE_FULL: float = 4.0
const COUNTER_ODDS: float = 3.0
const RETREAT_FRACTION: float = 0.35
const HOLD_SCORE: float = 0.3
## Una acción tiene que valer al menos esto para hacerse (si no, se mantiene).
const ACT_THRESHOLD: float = 0.6
const TEXT: String = "[MANDO %s] %s"

var enabled: bool = false
var faction_id: String = ""
var objective: Building
var fallback: Vector3 = Vector3.INF
## Última decisión (para el HUD, la depuración y las pruebas).
var decision: UtilityDecision
## key -> {position, tick (observado), entity_id}.
var intel: Dictionary = {}
var defenders: Array[String] = []
var reserve: Array[String] = []
var initial_strength: int = 0
var reserve_committed: String = ""
var retreated: bool = false
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _clock: SimulationClock
## Ticks de las bajas propias.
var _casualties: Array[int] = []


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, clock: SimulationClock) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_clock = clock


## Toma el mando de `soldiers` (de un bando) para defender `building`. Los que están dentro lo
## defienden; los de fuera son la reserva (si todos están dentro, el último tercio). `retreat_to`:
## punto de repliegue (INF: sin retirada).
func defend_building(building: Building, soldiers: Array[Soldier], retreat_to: Vector3 = Vector3.INF) -> void:
	objective = building
	fallback = retreat_to
	defenders.clear()
	reserve.clear()
	intel.clear()
	_casualties.clear()
	reserve_committed = ""
	retreated = false
	for soldier in soldiers:
		if not soldier.is_capable():
			continue
		faction_id = soldier.faction_id
		if building.contains(soldier.global_position):
			defenders.append(soldier.entity_id)
		else:
			reserve.append(soldier.entity_id)
		if not soldier.went_down.is_connected(_on_went_down):
			soldier.went_down.connect(_on_went_down)
	if reserve.is_empty() and defenders.size() >= 3:
		for i in floori(defenders.size() / 3.0):
			reserve.append(defenders.pop_back())
	initial_strength = defenders.size() + reserve.size()
	enabled = true
	_order_defend(defenders)
	_say("defiende %s con %d; reserva %d" % [_place(), defenders.size(), reserve.size()])


func _on_went_down(_entity_id: String, _killer_id: String) -> void:
	if _clock != null:
		_casualties.append(_clock.tick)


func _physics_process(_delta: float) -> void:
	if not enabled or _clock == null or objective == null:
		return
	if _clock.tick % SimulationClock.TICKS_PER_SECOND == 0:
		_gather_reports()
	if _clock.tick % roundi(DECISION_SECONDS * SimulationClock.TICKS_PER_SECOND) == 0:
		_decide()


## Partes de sus soldados: lo que observaron hace al menos REPORT_DELAY_SECONDS.
func _gather_reports() -> void:
	var delay := roundi(REPORT_DELAY_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for soldier in _own(true):
		for record in soldier.memory.records():
			if _clock.tick - record.observed_tick < delay:
				continue
			var key := record.entity_id if not record.entity_id.is_empty() else "%s|%s" % [soldier.entity_id, record.key]
			var known: Dictionary = intel.get(key, {})
			if known.is_empty() or int(known["tick"]) < record.observed_tick:
				intel[key] = {"position": record.last_position, "tick": record.observed_tick, "entity_id": record.entity_id}
	var limit := roundi(INTEL_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for key: String in intel.keys():
		var known: Dictionary = intel[key]
		if _clock.tick - int(known["tick"]) > limit:
			intel.erase(key)
			continue
		# Un enemigo identificado que sus soldados vieron caer ya no está en sus memorias: si ninguno
		# lo recuerda, el parte se queda hasta caducar (no se consulta el registro).


## Enemigos conocidos (no zonas repetidas del mismo) a menos de PRESSURE_RADIUS del objetivo.
func known_near_objective(fresh_only: bool = false) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var fresh := roundi(FRESH_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for known: Dictionary in intel.values():
		if fresh_only and _clock.tick - int(known["tick"]) > fresh:
			continue
		var position: Vector3 = known["position"]
		if GroundMath.flat_distance(position, objective.global_position) <= PRESSURE_RADIUS:
			points.append(position)
	return points


func pressure() -> float:
	var recent := 0
	for tick in _casualties:
		recent += 1 if _clock.tick - tick <= roundi(CASUALTY_SECONDS * SimulationClock.TICKS_PER_SECOND) else 0
	return known_near_objective().size() + 2.0 * recent


func _decide() -> void:
	# Replegados, ya no se compromete a nadie más (reforzar deshacía la retirada).
	if retreated:
		return
	var own := _own(true)
	var strength := own.size()
	var free_reserve := _capable(reserve) if reserve_committed.is_empty() else ([] as Array[Soldier])
	var near := known_near_objective(true)
	var current := pressure()
	var made := UtilityDecision.new()
	made.kind = "mando"
	made.tick = _clock.tick
	made.margin = ACT_THRESHOLD
	made.add("mantener", HOLD_SCORE, {"base": HOLD_SCORE})
	var reinforce := clampf(current / PRESSURE_FULL, 0.0, 1.0) if not free_reserve.is_empty() else 0.0
	made.add("reforzar", reinforce, {"presión": current, "reserva": free_reserve.size()})
	var odds := float(strength) / maxf(near.size(), 1.0)
	var counter := clampf(odds / COUNTER_ODDS, 0.0, 1.0) * (1.0 if not near.is_empty() and not free_reserve.is_empty() else 0.0)
	made.add("contraatacar", counter, {"ventaja": odds, "enemigos": near.size()})
	var capability := float(strength) / maxf(initial_strength, 1.0)
	var retreat := 0.0
	if fallback.is_finite() and not retreated and initial_strength > 0:
		retreat = clampf((1.0 - capability) / (1.0 - RETREAT_FRACTION), 0.0, 1.0)
		# Bajo el umbral manda sobre todo lo demás (también sobre reforzar, que las bajas disparan).
		retreat = 1.1 if capability <= RETREAT_FRACTION else retreat * 0.9
	made.add("retirarse", retreat, {"capacidad": capability})
	var best := made.best_index()
	made.chosen = best if best > 0 and made.options[best].score >= ACT_THRESHOLD else 0
	match made.chosen:
		1:
			made.reason = "presión %.0f sobre %s: la reserva refuerza" % [current, _place()]
			reserve_committed = "reforzar"
			defenders.append_array(_ids(free_reserve))
			_order_defend(_ids(free_reserve))
		2:
			made.reason = "ventaja %.1f contra %d conocidos: la reserva contraataca flanqueando" % [odds, near.size()]
			reserve_committed = "contraatacar"
			_order_counter(free_reserve, _centroid(near))
		3:
			made.reason = "capacidad %d %%: todos se repliegan" % roundi(capability * 100.0)
			retreated = true
			_order_retreat(own)
		_:
			made.reason = "sin motivo para cambiar (presión %.0f, capacidad %d %%)" % [current, roundi(capability * 100.0)]
	var changed := decision == null or decision.chosen != made.chosen or made.chosen != 0
	decision = made
	if made.chosen != 0:
		_say(made.reason)
	if changed:
		decided.emit(made)


func _order_defend(ids: Array[String]) -> void:
	if ids.is_empty():
		return
	var command := _dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, ISSUER_ID, faction_id, ids,
		CommandInput.entry_target(objective, objective.global_position))
	command.parameters = {Command.DEFEND_PARAMETER: true}
	_dispatcher.submit(command)


func _order_counter(units: Array[Soldier], target: Vector3) -> void:
	if units.is_empty():
		return
	for unit in units:
		unit.fire_stance = Soldier.FireStance.FIRE_AT_WILL
	var command := _dispatcher.create_command(Command.Kind.MOVE, ISSUER_ID, faction_id, _ids(units), target)
	command.parameters = {Command.FLANK_PARAMETER: true, Command.GAIT_PARAMETER: Command.GAIT_TACTICAL}
	_dispatcher.submit(command)


func _order_retreat(units: Array[Soldier]) -> void:
	if units.is_empty():
		return
	var command := _dispatcher.create_command(Command.Kind.MOVE, ISSUER_ID, faction_id, _ids(units), fallback)
	command.parameters = {Command.FLANK_PARAMETER: true, Command.SPRINT_PARAMETER: true}
	_dispatcher.submit(command)


func _own(capable_only: bool) -> Array[Soldier]:
	var units: Array[Soldier] = []
	for entity_id in defenders + reserve:
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null and not units.has(unit) and (not capable_only or (unit.is_capable() and not unit.surrendered)):
			units.append(unit)
	return units


func _capable(ids: Array[String]) -> Array[Soldier]:
	var units: Array[Soldier] = []
	for entity_id in ids:
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null and unit.is_capable() and not unit.surrendered:
			units.append(unit)
	return units


static func _ids(units: Array[Soldier]) -> Array[String]:
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	return ids


static func _centroid(points: Array[Vector3]) -> Vector3:
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / maxf(points.size(), 1)


func _place() -> String:
	return objective.name if objective != null else "?"


func _say(text: String) -> void:
	if _dispatcher != null:
		_dispatcher.notify(TEXT % [faction_id, text])

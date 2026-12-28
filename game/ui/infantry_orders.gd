class_name InfantryOrders
extends RefCounted

## JUG-302: lo que hacen las teclas de infantería del HUD y sus atajos. Manda por `CommandInput`, `SquadRoster`,
## `SupportFire` y `TargetPicker`: no toca soldados. Vale para lo elegido en ese momento.

const NO_SELECTION: String = "elige soldados"
const HEAL_TRIES: int = 4
const RETREAT_TEXT: String = "[ORDEN] Repliegue: nadie recuerda un enemigo del que replegarse"
const RETREAT_NOWHERE: String = "[ORDEN] Repliegue: no hay cerca un sitio más seguro que este"

var _lab: Lab


func _init(lab: Lab) -> void:
	_lab = lab
	lab.selection.selection_changed.connect(func(_ids: Array[String]) -> void: lab.target_picker.cancel_for_selection())


func units() -> Array[Soldier]:
	return _lab.selection.selected_units().filter(func(s: Soldier) -> bool: return is_instance_valid(s) and s.is_capable())


func squads() -> Array[Squad]:
	var found: Array[Squad] = []
	for unit in units():
		var squad := _lab.squads.squad_of(unit.entity_id)
		if squad != null and not found.has(squad):
			found.append(squad)
	return found


func needs_units() -> String:
	return NO_SELECTION if units().is_empty() else ""


# --- Marcha ---------------------------------------------------------------------------------------

## El paso de los escuadrones elegidos; "?" si no es el mismo.
func march() -> String:
	var found := squads()
	if found.is_empty():
		return Squad.MARCH_NORMAL
	return found[0].march if found.all(func(s: Squad) -> bool: return s.march == found[0].march) else "?"


func set_march(which: String) -> void:
	for squad in squads():
		_lab.squads.set_march(squad.squad_id, which)


# --- Granadas -------------------------------------------------------------------------------------

func carried(which: String) -> int:
	var kind := GrenadeOrders.kind_of(which)
	var total := 0
	for unit in units():
		total += GrenadeOrders.carried(unit, kind)
	return total


func grenade_refusal(which: String) -> String:
	if units().is_empty():
		return NO_SELECTION
	return "" if carried(which) > 0 else "no les quedan"


func arm_grenade(which: String) -> void:
	if _toggle_off(which) or not grenade_refusal(which).is_empty():
		return
	var kind := GrenadeOrders.kind_of(which)
	var request := TargetPicker.Request.new()
	request.id = which
	request.title = "GRANADA DE HUMO" if which == GrenadeOrders.SMOKE else "GRANADA"
	request.radius = SmokeService.OUTDOOR_SIZE.x * 0.5 if which == GrenadeOrders.SMOKE \
		else _lab.grenades.definition_for(_lab.controlled_faction_id).lethal_radius
	request.refusal = func(hit: Dictionary) -> String: return _throw_refusal(hit["position"], kind)
	if which == GrenadeOrders.FRAG:
		request.warning = func(hit: Dictionary) -> String: return friends_near(hit["position"], request.radius)
	request.action = func(hit: Dictionary, _at: Vector2) -> void: _lab.command_input.issue_throw(hit["position"], which)
	_lab.target_picker.arm(request)


## "" si alguno puede; si no, el motivo del que está más cerca.
func _throw_refusal(point: Vector3, kind: GrenadeService.Kind) -> String:
	var nearest := INF
	var why := NO_SELECTION
	for unit in units():
		var blocker := _lab.grenade_orders.blocker(unit, point, kind)
		if blocker.is_empty():
			return ""
		var distance := GroundMath.flat_distance(unit.global_position, point)
		if GrenadeOrders.carried(unit, kind) <= 0:
			distance += 1000.0
		if distance < nearest:
			nearest = distance
			why = blocker
	return why


## Aviso con los compañeros dentro del círculo ("" sin nadie). No impide la orden.
func friends_near(point: Vector3, radius: float) -> String:
	var count := 0
	for unit in _lab.faction_units():
		if not unit.is_dead() and not unit.is_aboard() and GroundMath.flat_distance(unit.global_position, point) <= radius:
			count += 1
	return "" if count == 0 else "¡%s dentro!" % ("un compañero" if count == 1 else "%d compañeros" % count)


# --- Casas ----------------------------------------------------------------------------------------

## `mode`: Command.CLEAR_* o BuildingMenu.DEFEND_MODE.
func arm_building(mode: String, title: String) -> void:
	if _toggle_off("cqb_" + mode) or units().is_empty():
		return
	var request := TargetPicker.Request.new()
	request.id = "cqb_" + mode
	request.title = title
	request.refusal = func(hit: Dictionary) -> String:
		return "" if SelectionController.building_at_hit(_lab.selection.buildings, hit) != null else "señala una casa"
	request.action = func(hit: Dictionary, _at: Vector2) -> void:
		var building := SelectionController.building_at_hit(_lab.selection.buildings, hit)
		if mode == BuildingMenu.DEFEND_MODE:
			_lab.command_input.issue_building_defense(building, hit["position"])
		else:
			_lab.command_input.issue_building_entry(mode, building, hit["position"])
	_lab.target_picker.arm(request)


func building_refusal() -> String:
	if units().is_empty():
		return NO_SELECTION
	return "" if not _lab.selection.buildings.is_empty() else "no hay casas en este mapa"


func entry_support() -> String:
	var found := squads()
	return Squad.SUPPORT_SUPPRESS if found.is_empty() else found[0].entry_support


func cycle_entry_support() -> void:
	var next := Squad.SUPPORT_MODES[(Squad.SUPPORT_MODES.find(entry_support()) + 1) % Squad.SUPPORT_MODES.size()]
	for squad in squads():
		_lab.squads.set_entry_support(squad.squad_id, next)


func clears_rooms() -> bool:
	var found := squads()
	return not found.is_empty() and found.all(func(s: Squad) -> bool: return s.clear_rooms)


func toggle_clear_rooms() -> void:
	var next := not clears_rooms()
	for squad in squads():
		_lab.squads.set_clear_rooms(squad.squad_id, next)


# --- Heridos --------------------------------------------------------------------------------------

## Compañeros que necesitan ayuda, del más cercano a lo elegido al más lejano.
func casualties() -> Array[Soldier]:
	var team := units()
	var found: Array[Soldier] = []
	if team.is_empty():
		return found
	for unit in _lab.faction_units():
		if not unit.is_aboard() and (unit.health.state in CommandInput.AID_STATES or unit.health.needs_aid()):
			found.append(unit)
	var center := team[0].global_position
	found.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		# Primero el crítico: se muere sin RCP.
		var urgent_a := CasualtyCare.kind_for(a) == CasualtyCare.Kind.CPR
		var urgent_b := CasualtyCare.kind_for(b) == CasualtyCare.Kind.CPR
		if urgent_a != urgent_b:
			return urgent_a
		return center.distance_squared_to(a.global_position) < center.distance_squared_to(b.global_position))
	return found


func heal_refusal() -> String:
	if units().is_empty():
		return NO_SELECTION
	return "" if not casualties().is_empty() else "no hay heridos que atender"


func heal_nearest() -> void:
	var found := casualties()
	for i in mini(HEAL_TRIES, found.size()):
		if _lab.command_input.issue_aid(found[i]):
			return


func rescue_policy() -> Squad.RescuePolicy:
	var found := squads()
	return Squad.RescuePolicy.PRUDENT if found.is_empty() else found[0].rescue_policy


func toggle_rescue() -> void:
	var next := Squad.RescuePolicy.PRUDENT if rescue_policy() == Squad.RescuePolicy.MANUAL else Squad.RescuePolicy.MANUAL
	for squad in squads():
		_lab.squads.set_rescue_policy(squad.squad_id, next)


# --- Fuego y movimiento ---------------------------------------------------------------------------

func arm_suppress() -> void:
	if _toggle_off("suppress") or units().is_empty():
		return
	var request := TargetPicker.Request.new()
	request.id = "suppress"
	request.title = "SUPRESIÓN"
	request.radius = 2.0
	request.action = func(_hit: Dictionary, at: Vector2) -> void: _lab.command_input.issue_suppress_at(at)
	_lab.target_picker.arm(request)


func is_supporting() -> bool:
	var team := units()
	return not team.is_empty() and team.all(func(s: Soldier) -> bool: return _lab.support_fire.is_supporting(s.entity_id))


func toggle_support() -> void:
	if is_supporting():
		_lab.support_fire.stop(units())
	else:
		_lab.support_fire.start(units())


## Toman posiciones a cubierto donde están (cada escuadrón alrededor de su jefe).
func take_cover() -> void:
	_lab.command_input.issue_cover_here(units())


## Corren al sitio cercano con menos peligro según lo que ellos recuerdan del enemigo.
func retreat() -> void:
	var team := units()
	if team.is_empty():
		return
	var threats: Array[ThreatRecord] = []
	var seen: Dictionary = {}
	for unit in team:
		for record in unit.memory.strongest(ThreatMap.MAX_THREATS):
			var key := record.entity_id if not record.entity_id.is_empty() else record.key
			if not seen.has(key):
				seen[key] = true
				threats.append(record)
	if threats.is_empty():
		_lab.dispatcher.notify(RETREAT_TEXT)
		return
	var spot := _lab.break_response.retreat_spot(team[0], threats, team[0].get_world_3d().direct_space_state, true)
	if not spot.is_finite():
		_lab.dispatcher.notify(RETREAT_NOWHERE)
		return
	_lab.command_input.issue_run_to(spot)


# --- Escuadrones ----------------------------------------------------------------------------------

func is_tactical() -> bool:
	var found := squads()
	return not found.is_empty() and found.all(func(s: Squad) -> bool: return s.tactical_advance)


func toggle_tactical() -> void:
	var next := not is_tactical()
	for squad in squads():
		_lab.squads.set_tactical_advance(squad.squad_id, next)


func bound_mode() -> Squad.BoundMode:
	var found := squads()
	return Squad.BoundMode.SUCCESSIVE if found.is_empty() else found[0].bound_mode


func toggle_bounds() -> void:
	var next := Squad.BoundMode.ALTERNATE if bound_mode() == Squad.BoundMode.SUCCESSIVE else Squad.BoundMode.SUCCESSIVE
	for squad in squads():
		_lab.squads.set_bound_mode(squad.squad_id, next)


func merge_refusal() -> String:
	var found := squads()
	if found.size() < 2:
		return "elige soldados de dos escuadrones"
	return _lab.squads.merge_blocker(found[1].squad_id, found[0].squad_id)


## Los demás escuadrones elegidos se unen al primero, mientras entren.
func merge() -> void:
	var found := squads()
	for i in range(1, found.size()):
		_lab.squad_panel.request_merge(found[i].squad_id, found[0].squad_id)


func select_whole_squads() -> void:
	var found := squads()
	for i in found.size():
		_lab.selection.select_squad(found[i], i > 0)


## Apretar otra vez la misma tecla la suelta.
func _toggle_off(id: String) -> bool:
	if not _lab.target_picker.is_armed(id):
		return false
	_lab.target_picker.cancel()
	return true

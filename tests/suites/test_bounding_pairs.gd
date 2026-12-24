extends TestSuite

## RTS-032 (M4-N, D129, doc 14): saltos por binomios. En el campo de pruebas (6 azules, sin
## rojos) se mira el reparto en parejas, el líder, la cohesión de la pareja y el apoyo mutuo;
## en el laboratorio de filas (4 soldados, B en alto el fuego) los saltos sucesivos y alternos,
## la espera sin quien cubra y una baja a mitad de avance. Las reglas de separación y de línea
## de fuego se prueban sobre el planificador.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LAB_BOUNDS_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_bounds.tscn")
const FATAL_DAMAGE: float = 10000.0
const ADVANCE_TARGET: Vector3 = Vector3(0, 0, 8)
const ADVANCE_TIMEOUT_FRAMES: int = 60 * 150
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 20

var _h: LabHarness
var _lab: Lab
var _advance_id: String = ""
## Un registro por salto: {bound, element, movers: [id], posts: {id: Vector3}, covering: [Vector3]}.
var _bounds: Array[Dictionary] = []
var _messages: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	_lab = await _h.open()
	await _clear_field()
	await _check_pairs_in_field()
	await _h.close_lab()
	await _h.dispose()

	_h = LabHarness.new(tree, LAB_BOUNDS_SCENE)
	for check_step: Callable in [_check_successive, _check_alternate, _check_no_cover_wait, _check_casualty]:
		await _open_bounds()
		await check_step.call()
		await _h.close_lab()
	await _h.dispose()

	_check_spread_rule()
	_check_lane_rule()


# --- Preparación -------------------------------------------------------------------------------

## Campo de pruebas sin rojos y sin nada recordado (como CF).
func _clear_field() -> void:
	for unit in _lab.units:
		if unit.faction_id == LabField.HOSTILE_FACTION_ID:
			_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal",
				FATAL_DAMAGE, _lab.clock.tick))
	await _h.wait_physics(2)
	for unit in _blues():
		for record in unit.memory.records():
			unit.memory.forget(record.key)
		unit.memory.clear_contact()
	_watch()


## Laboratorio de filas (como test_lab_bounds): B en alto el fuego, A sin fuego autónomo.
func _open_bounds() -> void:
	_lab = await _h.open()
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.disabled_factions.append(LabBounds.HOSTILE_FACTION_ID)
	var command := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "test", LabBounds.HOSTILE_FACTION_ID,
		_h.ids_of(_lab.hostile_units))
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)
	await _wait_until(func() -> bool: return _lab.units.all(
		func(unit: Soldier) -> bool: return _lab.cover.is_in_cover(unit)), ARRIVE_TIMEOUT_FRAMES)
	_watch()


func _watch() -> void:
	_advance_id = ""
	_bounds.clear()
	_messages.clear()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	_lab.dispatcher.command_resolved.connect(_on_command_resolved)


## Cada TAKE_COVER del avance que no es del reagrupamiento es de un salto; se apunta quién
## sale, a qué sitio y dónde están los que cubren en ese momento. Un salto nuevo empieza con
## otro binomio o con alguien que ya salió en el anterior: en fila (D139) los TAKE_COVER salen
## uno tras otro, después de que `bound_count` ya ha contado el salto.
func _on_command_resolved(result: CommandResult) -> void:
	if _advance_id.is_empty() or result.issuer_id != Command.SQUAD_ISSUER_ID or result.kind != "TAKE_COVER" \
			or result.accepted_actor_ids.is_empty():
		return
	var actor_id: String = result.accepted_actor_ids[0]
	if _lab.bounds.describe(actor_id).contains("primera cobertura"):
		return
	var element := _element_of(actor_id)
	if _bounds.is_empty() or _bounds.back()["element"] != element \
			or (_bounds.back()["movers"] as Array).has(actor_id):
		var covering: Array[Vector3] = []
		for entity_id in _lab.bounds.covering_ids():
			var held := _lab.cover.held_by(entity_id)
			covering.append(held.position if held != null else _unit(entity_id).global_position)
		_bounds.append({"element": element, "movers": [], "posts": {},
			"covering": covering})
	var record: Dictionary = _bounds.back()
	(record["movers"] as Array).append(actor_id)
	(record["posts"] as Dictionary)[actor_id] = _lab.cover.get_candidate(result.target_entity_id).position


func _submit_advance(ids: Array[String], destination: Vector3) -> CommandResult:
	var command := _h.command(Command.Kind.ADVANCE_BY_BOUNDS, ids, destination)
	var result := _lab.dispatcher.submit(command)
	if not result.accepted_actor_ids.is_empty():
		_advance_id = command.command_id
	return result


func _wait_advance(ids: Array[String]) -> void:
	for frame in ADVANCE_TIMEOUT_FRAMES:
		if ids.all(func(entity_id: String) -> bool: return not _lab.bounds.is_advancing(entity_id)):
			return
		await tree.physics_frame


# --- BB-01, BB-02 y BB-06: parejas, líder y apoyo en el campo de pruebas -----------------------

func _check_pairs_in_field() -> void:
	var blues := _blues()
	var squad := _lab.squads.squad_of(blues[0].entity_id)
	var leader := _lab.squads.leader_of(squad)
	# El líder, al extremo izquierdo del avance: su pareja sería la primera si no se le protegiera.
	var elements := BoundingAdvance._split(blues, ADVANCE_TARGET)
	var leftmost := _unit(elements[0][0])
	if leftmost != leader:
		var swap := leader.global_position
		leader.global_position = leftmost.global_position
		leftmost.global_position = swap
		await _h.wait_physics(2)
	var result := _submit_advance(_h.ids_of(blues), ADVANCE_TARGET)
	check(result.accepted_actor_ids.size() == blues.size(), "BB-01: el avance se acepta (%s)" % [result.reason_by_actor])
	var groups := _lab.bounds.elements_of(_advance_id)
	var sizes: Array[int] = []
	for group: Array in groups:
		sizes.append(group.size())
	check(sizes == ([2, 2, 2] as Array[int]) and (groups[0] as Array).has(leader.entity_id),
		"BB-01: 6 soldados, 3 binomios de vecinos de izquierda a derecha %s; el líder %s en el izquierdo" % [
			groups, leader.entity_id])
	await _wait_advance(_h.ids_of(blues))
	var whole := true
	var together := true
	var worst_pair := 0.0
	var supported := true
	var worst_support := 0.0
	var closest_other := INF
	for record in _bounds:
		var group: Array = groups[record["element"]]
		var movers: Array = record["movers"]
		whole = whole and movers.size() == group.size() and movers.all(func(id: String) -> bool: return group.has(id))
		var posts: Array = (record["posts"] as Dictionary).values()
		if posts.size() == 2:
			var apart := GroundMath.flat_distance(posts[0], posts[1])
			worst_pair = maxf(worst_pair, apart)
			together = together and apart <= SquadController.PAIR_DISTANCE + 0.01
		for post: Vector3 in posts:
			var nearest := INF
			for point: Vector3 in record["covering"]:
				nearest = minf(nearest, GroundMath.flat_distance(post, point))
				closest_other = minf(closest_other, GroundMath.flat_distance(post, point))
			if not (record["covering"] as Array).is_empty():
				worst_support = maxf(worst_support, nearest)
				supported = supported and nearest <= BoundingAdvance.MAX_SUPPORT_DISTANCE + 0.01
	check(_bounds.size() >= 3 and whole,
		"BB-01: en cada uno de los %d saltos salen los dos de un binomio, y solo ellos" % _bounds.size())
	check(together, "BB-01: los de una pareja acaban a ≤ %.0f m (peor: %.1f m)" % [SquadController.PAIR_DISTANCE, worst_pair])
	var opening: Array = _bounds[0]["movers"] if not _bounds.is_empty() else []
	check(not opening.is_empty() and not opening.has(leader.entity_id),
		"BB-02: el binomio del líder no abre el avance (abre %s)" % [opening])
	check(supported, "BB-06: cada sitio de salto a ≤ %.0f m de alguien que cubre (peor: %.1f m; más cerca de otra pareja: %.1f m)" % [
		BoundingAdvance.MAX_SUPPORT_DISTANCE, worst_support, closest_other])


# --- BB-04: sucesivos, nadie pasa a la vanguardia ------------------------------------------------

func _check_successive() -> void:
	var ids := _h.ids_of(_lab.player_units)
	_submit_advance(ids, LabBounds.OBJECTIVE)
	await _wait_advance(ids)
	var rows := _row_trace()
	check(rows["passed"] == 0 and rows["trace"].size() >= 4,
		"BB-04: sucesivos: nadie acaba por delante de la vanguardia (%d veces; filas por salto %s)" % [
			rows["passed"], rows["trace"]])


# --- BB-03: alternos, la pareja que salta adelanta a la que cubre --------------------------------

func _check_alternate() -> void:
	var ids := _h.ids_of(_lab.player_units)
	var squad := _lab.squads.squad_of(ids[0])
	_lab.squads.set_bound_mode(squad.squad_id, Squad.BoundMode.ALTERNATE)
	_lab.squad_panel.toggle_bound_mode(squad.squad_id)
	_lab.squad_panel.toggle_bound_mode(squad.squad_id)
	check(squad.bound_mode == Squad.BoundMode.ALTERNATE, "BB-03: el botón del panel alterna sucesivos ↔ alternos")
	_submit_advance(ids, LabBounds.OBJECTIVE)
	await _wait_advance(ids)
	var rows := _row_trace()
	check(rows["leaps"] >= 1 and _messages.any(func(text: String) -> bool: return text.contains("4 llegaron")),
		"BB-03: alternos: %d saltos acaban por delante de quien cubría, y llegan los 4 (filas por salto %s)" % [
			rows["leaps"], rows["trace"]])


## Fila de cada salto y de los que cubrían: cuántas veces quien sube pasa a la vanguardia y
## cuántas adelanta a todos los que cubrían.
func _row_trace() -> Dictionary:
	var trace: Array = []
	var passed := 0
	var leaps := 0
	var vanguard_row := 0
	for i in _bounds.size():
		var record := _bounds[i]
		var row := 0
		for post: Vector3 in (record["posts"] as Dictionary).values():
			row = maxi(row, LabBounds.row_of(post))
		var covering_row := 0
		for point: Vector3 in record["covering"]:
			covering_row = maxi(covering_row, LabBounds.row_of(point))
		trace.append(row)
		if i == 0:
			vanguard_row = row
		elif record["element"] == _bounds[0]["element"]:
			vanguard_row = row
		elif row > vanguard_row:
			passed += 1
		leaps += 1 if i > 0 and row > covering_row else 0
	return {"trace": trace, "passed": passed, "leaps": leaps}


# --- BB-05: sin nadie en condiciones de cubrir, no se sale ----------------------------------------

func _check_no_cover_wait() -> void:
	var ids := _h.ids_of(_lab.player_units)
	var west: Array[Soldier] = [_unit("A-SOL-01"), _unit("A-SOL-02")]
	for unit in west:
		_lab.suppression.add_pressure(unit, 1.0)
	_submit_advance(ids, LabBounds.OBJECTIVE)
	var held_text := ""
	for frame in 60 * 4:
		if frame % 10 == 0:
			for unit in west:
				_lab.suppression.add_pressure(unit, 1.0)
		await tree.physics_frame
		if held_text.is_empty() and _lab.bounds.describe("A-SOL-03").contains("amaine"):
			held_text = _lab.bounds.describe("A-SOL-03")
	check(_lab.bounds.bound_count == 0 and not held_text.is_empty(),
		"BB-05: los que cubrirían están suprimidos: el binomio no sale (%d saltos en 4 s; «%s»)" % [
			_lab.bounds.bound_count, held_text])
	for frame in 60 * 15:
		if _lab.bounds.bound_count > 0:
			break
		await tree.physics_frame
	check(_lab.bounds.bound_count == 1, "BB-05: cuando quien cubre se recupera, sale (%d)" % _lab.bounds.bound_count)


# --- BB-09: una baja en una pareja; su compañero sigue ---------------------------------------------

func _check_casualty() -> void:
	var ids := _h.ids_of(_lab.player_units)
	_submit_advance(ids, LabBounds.OBJECTIVE)
	await _wait_until(func() -> bool: return _lab.bounds.bound_count >= 2, 60 * 30)
	var victim := _unit("A-SOL-04")
	_lab.damage.apply(_lab.damage.new_event("test", victim.entity_id, victim.get_center(), "test", FATAL_DAMAGE,
		_lab.clock.tick))
	check(_lab.bounds.is_advancing("A-SOL-03"), "BB-09: cae A-SOL-04; su compañero sigue en el avance")
	await _wait_advance(ids)
	check(_messages.any(func(text: String) -> bool: return text.contains("3 llegaron, 1 abatidas (A-SOL-04)")),
		"BB-09: el avance no se bloquea: «3 llegaron, 1 abatidas»")


# --- BB-07 y BB-08: reglas del planificador ----------------------------------------------------------

func _check_spread_rule() -> void:
	var line: Array[CoverCandidate] = []
	# Sitios 12 y 13 juntos y lejos; el 30, lejos pero solo.
	for x: float in [0.0, 1.0, 2.0, 12.0, 13.0, 30.0]:
		var candidate := CoverCandidate.new()
		candidate.candidate_id = "T-%d" % int(x)
		candidate.position = Vector3(x, 0, 0)
		line.append(candidate)
	var rules := SquadController.BoundRules.new()
	rules.spread_from = [Vector3(-1, 0, 0)] as Array[Vector3]
	var apart := SquadController._spread(line, 2, rules)
	var crowded := SquadController._spread(line, 3, rules)
	check(apart.size() == 3 and apart.all(func(c: CoverCandidate) -> bool: return c.position.x >= 12.0) and crowded.size() == 6,
		"BB-07: la pareja prefiere sitios a ≥ %.0f m de las otras; si no caben, se acerca (%d / %d sitios)" % [
			SquadController.PAIR_SPACING, apart.size(), crowded.size()])


func _check_lane_rule() -> void:
	var shooter: Array[Vector3] = [Vector3.ZERO]
	var front := Vector3(0, 0, 1)
	var in_front := PackedVector3Array([Vector3(-5, 0, 3), Vector3(5, 0, 3)])
	var behind := PackedVector3Array([Vector3(-5, 0, -3), Vector3(5, 0, -3)])
	check(SquadController.lane_crossings(in_front, shooter, front) == 1
			and SquadController.lane_crossings(behind, shooter, front) == 0,
		"BB-08: una ruta por delante de quien cubre cruza su línea de fuego; por detrás, no")


# --- Ayudas ----------------------------------------------------------------------------------------

func _blues() -> Array[Soldier]:
	var blues: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == Lab.FACTION_ID and unit.is_capable():
			blues.append(unit)
	return blues


func _element_of(entity_id: String) -> int:
	var elements := _lab.bounds.elements_of(_advance_id)
	for index in elements.size():
		if (elements[index] as Array).has(entity_id):
			return index
	return -1


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame

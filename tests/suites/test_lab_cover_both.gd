extends TestSuite

## RTS-003: cobertura en los dos bandos (criterios M3-16 y M3-17). B tiene su propia línea
## de coberturas al norte (CV-11 a CV-20) y la misma IA que A.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
## Las coberturas de A están al sur del centro de la arena (z = 10) y las de B, al norte.
const ARENA_CENTER_Z: float = 10.0
const TAKE_COVER_TIMEOUT_FRAMES: int = 60 * 25
const DUEL_FRAMES: int = 60 * 30
const MIN_PROTECTION: float = 0.5

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	_lab = await _h.open()
	await _check_both_take_cover()
	await _h.close_lab()

	_lab = await _h.open()
	await _check_lab_orders_come_first()
	await _h.close_lab()

	_lab = await _h.open()
	await _check_duel()
	await _h.close_lab()
	await _h.dispose()


# --- M3-16: cada bando se cubre en su propia línea ----------------------------------------

## Flujo normal del laboratorio, sin fuego para que nadie caiga ni mantenga un intercambio:
## B ocupa su línea por orden del laboratorio (y su IA decide si cambia de puesto) y A se
## cubre por su cuenta. Que B también se cubre solo lo comprueba el duelo.
## También es la regresión de D066: antes de recalcular la ruta al salirse de ella, en la
## mitad de las ejecuciones A-SOL-03 quedaba atrapado tras la pared alta y no llegaba.
func _check_both_take_cover() -> void:
	_lab.autonomous_fire.enabled = false
	# B llega por orden del laboratorio; su primera decisión llega con el barrido siguiente.
	await _wait_until(func() -> bool: return _everyone_in_cover() and _hostiles_decided(), TAKE_COVER_TIMEOUT_FRAMES)
	var report: Array[String] = []
	for unit in _lab.units:
		var held := _lab.cover.held_by(unit.entity_id)
		var state := "a cubierto" if _lab.cover.is_in_cover(unit) else _lab.peek.describe(unit.entity_id)
		report.append("%s:%s %s %s" % [unit.entity_id, held.candidate_id if held != null else "-", state,
			unit.global_position.snapped(Vector3.ONE * 0.1)])
	check(_everyone_in_cover(), "los 7 soldados acaban a cubierto, cada uno en un puesto de su bando %s" % [report])
	var protected := true
	var decisions: Array[String] = []
	for unit in _lab.hostile_units:
		var decision: CoverEvaluation = _lab.autonomous_cover.last_decision.get(unit.entity_id)
		protected = protected and decision != null and decision.protection >= MIN_PROTECTION
		decisions.append("%s: %s" % [unit.entity_id, decision.describe() if decision != null else "sin decisión"])
	check(protected, "los puestos de B lo protegen de lo que recuerda (protección ≥ %.1f) %s" % [MIN_PROTECTION, decisions])
	var holders: Dictionary = {}
	for unit in _lab.units:
		var held := _lab.cover.held_by(unit.entity_id)
		if held != null:
			holders[held.candidate_id] = holders.get(held.candidate_id, 0) + 1
	check(holders.values().all(func(count: int) -> bool: return count == 1), "ningún puesto tiene dos dueños")
	var card := Hud.describe(_lab.hostile_units[0], _lab.cover, _lab.autonomous_cover, _lab.peek)
	check(card.contains("a cubierto en CV-1") or card.contains("a cubierto en CV-20") or card.contains("asoma"),
		"la ficha de un soldado de B muestra su cobertura")


func _hostiles_decided() -> bool:
	for unit in _lab.hostile_units:
		if not _lab.autonomous_cover.last_decision.has(unit.entity_id):
			return false
	return true


func _everyone_in_cover() -> bool:
	for unit in _lab.units:
		var held := _lab.cover.held_by(unit.entity_id)
		if held == null or not _on_own_side(unit, held):
			return false
		if not _lab.cover.is_in_cover(unit) and not _lab.peek.is_peeking(unit.entity_id):
			return false
	return true


# --- Orden del laboratorio antes que las pruebas ------------------------------------------

## Regresión: el avance de B salía después de `ready_for_commands`, y una prueba o
## herramienta que colocaba a B y lo paraba lo veía alejarse por una orden que no era suya.
func _check_lab_orders_come_first() -> void:
	_lab.autonomous_cover.enabled = false
	_lab.autonomous_fire.enabled = false
	var threat := _lab.hostile_units[2]
	threat.global_position = LabCover.HOSTILE_LINE[2]
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, [threat.entity_id] as Array[String], Vector3.ZERO, "",
		LabCover.HOSTILE_FACTION_ID))
	await _h.wait_physics(60)
	check(GroundMath.flat_distance(threat.global_position, LabCover.HOSTILE_LINE[2]) < 0.1 and not threat.locomotion.is_moving,
		"un soldado de B colocado y detenido tras abrir el laboratorio se queda donde se le puso")


# --- M3-17: duelo de cobertura contra cobertura -------------------------------------------

## Como el modo «ambos 3c3» de tools/measure_cover_exchange.gd: B en su línea al
## descubierto, tres contra tres, los dos bandos disparando y con supresión.
func _check_duel() -> void:
	var removed := _lab.player_units[3]
	_lab.damage.apply(_lab.damage.new_event("test", removed.entity_id, removed.get_center(), "test",
		removed.health.max_health, _lab.clock.tick))
	var hostile_ids: Array[String] = []
	for i in _lab.hostile_units.size():
		_lab.hostile_units[i].global_position = LabCover.HOSTILE_LINE[i]
		hostile_ids.append(_lab.hostile_units[i].entity_id)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, hostile_ids, Vector3.ZERO, "", LabCover.HOSTILE_FACTION_ID))
	## Soldados de B que, sin orden de nadie, deciden cubrirse en un puesto de su línea.
	var hostile_self_cover: Dictionary = {}
	_lab.dispatcher.command_resolved.connect(func(result: CommandResult) -> void:
		if result.issuer_id != Command.AUTONOMOUS_ISSUER_ID or result.kind != "TAKE_COVER":
			return
		for actor_id in result.accepted_actor_ids:
			var unit := _lab.registry.get_entity(actor_id) as Soldier
			var candidate := _lab.cover.get_candidate(result.target_entity_id)
			if unit.faction_id == LabCover.HOSTILE_FACTION_ID and candidate != null and _on_own_side(unit, candidate):
				hostile_self_cover[actor_id] = result.target_entity_id)
	## Quién llegó a estar asomado (fase AIMING) en algún momento, por bando.
	var peekers_by_faction: Dictionary = {}
	var shots_by_faction: Dictionary = {}
	for unit in _lab.units:
		var faction := unit.faction_id
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
			shots_by_faction[faction] = shots_by_faction.get(faction, 0) + 1)
	var pressured_factions: Dictionary = {}
	var wrong_side: Array[String] = []
	for frame in DUEL_FRAMES:
		await tree.physics_frame
		for unit in _lab.units:
			var held := _lab.cover.held_by(unit.entity_id)
			var entry := "%s:%s" % [unit.entity_id, held.candidate_id] if held != null else ""
			if held != null and not _on_own_side(unit, held) and not wrong_side.has(entry):
				wrong_side.append(entry)
			if unit.suppression.value > 0.0:
				pressured_factions[unit.faction_id] = true
			if _lab.peek.phase_of(unit.entity_id) == PeekController.Phase.AIMING:
				var peekers: Dictionary = peekers_by_faction.get_or_add(unit.faction_id, {})
				peekers[unit.entity_id] = true
	check(hostile_self_cover.size() == _lab.hostile_units.size(),
		"los 3 de B, al descubierto y sin orden, deciden cubrirse en su propia línea %s" % [hostile_self_cover])
	check(wrong_side.is_empty(), "nadie reserva un puesto de la línea enemiga %s" % [wrong_side])
	check(peekers_by_faction.has("A") and peekers_by_faction.has("B"),
		"los dos bandos se asoman desde la pared alta o el pilar %s" % [peekers_by_faction])
	check(shots_by_faction.get("A", 0) > 0 and shots_by_faction.get("B", 0) > 0,
		"los dos bandos disparan desde su cobertura %s" % [shots_by_faction])
	check(pressured_factions.has("A") and pressured_factions.has("B"),
		"los disparos de cada bando presionan al otro (supresión > 0) %s" % [pressured_factions.keys()])


# --- Utilidades -------------------------------------------------------------------------

func _on_own_side(unit: Soldier, candidate: CoverCandidate) -> bool:
	var north := candidate.position.z > ARENA_CENTER_Z
	return north == (unit.faction_id == LabCover.HOSTILE_FACTION_ID)


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame

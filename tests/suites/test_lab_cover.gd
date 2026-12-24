extends TestSuite

## RTS-003 etapa 1: coberturas de autor, reservas y cobertura autónoma en el laboratorio de
## cobertura. Criterios M3-1 a M3-7 de la tarjeta.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const ADVANCE_TIMEOUT_FRAMES: int = 60 * 20
const SETTLE_FRAMES: int = 60 * 4
const STABILITY_FRAMES: int = 60 * 20
const MEMORY_FRAMES: int = 60 * 4
const FLANK_TIMEOUT_FRAMES: int = 60 * 25
const BATTLE_FRAMES: int = 60 * 60
const PASSIVE_FRAMES: int = 60 * 20
const THREAT_ID: String = "B-SOL-03"
## El puesto que ocupa B-SOL-03 al empezar, a 47 m de donde aparece A.
const THREAT_HOME: Vector3 = LabCover.HOSTILE_POSTS[2]
const HIDDEN_FLANK: Vector3 = Vector3(30, 0, -30)
const FLANK_POSITION: Vector3 = Vector3(30, 0, -15)
const MAX_RAYS_PER_DECISION: int = 600

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []
## Órdenes TAKE_COVER autónomas aceptadas, por soldado.
var _cover_orders: Dictionary = {}
## IDs de los TAKE_COVER autónomos; los del laboratorio (avance de B) sí van al registro.
var _auto_cover_command_ids: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	await _open_lab(false)
	await _check_reservations()
	await _check_release()
	await _h.close_lab()

	await _open_lab(false)
	_lab.autonomous_cover.enabled = true
	# De pie todo el rato: estas pruebas (M3-4 a M3-8) miden la cobertura de RTS-003 con todos
	# vigilando a B; agachados tras las paredes medias dejarían de verla y la olvidarían. Las
	# posturas tienen su propia suite (test_lab_posture).
	_lab.postures.enabled = false
	# Una sola amenaza: las otras dos caen antes del primer barrido y nadie las llega a ver.
	_kill("B-SOL-01")
	_kill("B-SOL-02")
	await _check_takes_cover()
	await _check_stability()
	await _check_memory_not_truth()
	await _check_flank()
	await _h.close_lab()

	await _check_comparison()
	await _h.dispose()


func _open_lab(cover_ai: bool) -> void:
	_lab = await _h.open()
	# F6-5/F6-6 (D277, D278): sin moral. Esta suite mide otra conducta bajo fuego y bajas a propósito
	# extremas (supresión larga, compañeros caídos al lado), que quebrarían y harían retirarse al medido.
	_lab.morale.enabled = false
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = cover_ai
	# B es la amenaza que A mide, quieta donde la pone la prueba; su cobertura la prueba
	# test_lab_cover_both.
	_lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	_messages.clear()
	_cover_orders.clear()
	_auto_cover_command_ids.clear()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	# La vuelta de un asomo también es un TAKE_COVER autónomo, pero no es cambiar de idea.
	_lab.dispatcher.command_resolved.connect(func(result: CommandResult) -> void:
		if result.issuer_id != Command.AUTONOMOUS_ISSUER_ID or result.kind != "TAKE_COVER":
			return
		_auto_cover_command_ids.append(result.command_id)
		for actor_id in result.accepted_actor_ids:
			if not _lab.peek.is_peeking(actor_id):
				_cover_orders[actor_id] = _cover_orders.get(actor_id, 0) + 1)


# --- M3-1: una reserva, un dueño ----------------------------------------------------------

func _check_reservations() -> void:
	var cover := _lab.cover
	check(cover.candidates().size() == 20, "el laboratorio registra sus 20 coberturas de autor, 10 por bando (%d)" % cover.candidates().size())
	var low_west := _candidate_at(Vector3(-6, 0, -16.9))
	var first := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ["A-SOL-01"] as Array[String],
		Vector3.ZERO, low_west.candidate_id))
	check(first.accepted_actor_ids == ["A-SOL-01"] and cover.holder_of(low_west.candidate_id) == "A-SOL-01",
		"A-SOL-01 reserva %s y va hacia ella" % low_west.candidate_id)
	var second := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ["A-SOL-02"] as Array[String],
		Vector3.ZERO, low_west.candidate_id))
	check(second.accepted_actor_ids.is_empty()
		and second.reason_by_actor.get("A-SOL-02", "") == "cobertura ocupada por A-SOL-01",
		"A-SOL-02 no puede reservar la misma: «%s»" % second.reason_by_actor.get("A-SOL-02", ""))
	check(not _unit("A-SOL-02").has_active_order(), "y el rechazo no lo mueve")
	var both := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ["A-SOL-03", "A-SOL-04"] as Array[String],
		Vector3.ZERO, _candidate_at(Vector3(6, 0, -16.9)).candidate_id))
	check(both.accepted_actor_ids == ["A-SOL-03"]
		and both.reason_by_actor.get("A-SOL-04", "") == "la cobertura es para una sola unidad",
		"con dos unidades, solo la primera toma el puesto (%s)" % [both.reason_by_actor])
	var unknown := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ["A-SOL-04"] as Array[String],
		Vector3.ZERO, "CV-99"))
	check(unknown.reason_by_actor.get("A-SOL-04", "") == "cobertura desconocida", "una cobertura inexistente se rechaza")

	await _wait_until(func() -> bool: return not _unit("A-SOL-01").locomotion.is_moving, 60 * 6)
	check(cover.is_in_cover(_unit("A-SOL-01")), "A-SOL-01 llega y queda a cubierto en su reserva")
	check(Hud.activity(_unit("A-SOL-01"), cover) == "a cubierto en %s" % low_west.candidate_id,
		"el HUD dice dónde está a cubierto («%s»)" % Hud.activity(_unit("A-SOL-01"), cover))

	await _h.wait_physics(CoverService.MAINTENANCE_INTERVAL_TICKS * 3)
	check(cover.holder_of(low_west.candidate_id) == "A-SOL-01", "quedarse en el punto renueva la reserva")
	cover.bump_revision(low_west.candidate_id)
	check(cover.holder_of(low_west.candidate_id).is_empty(), "si cambia la revisión del candidato, la reserva deja de valer")
	cover.reserve(low_west.candidate_id, "A-SOL-01")


# --- M3-2: muerte, cancelación y abandono liberan --------------------------------------

func _check_release() -> void:
	var cover := _lab.cover
	var low_west := _candidate_at(Vector3(-6, 0, -16.9))
	var far_point := _candidate_at(Vector3(-10, 0, -16.9))
	var en_route := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ["A-SOL-02"] as Array[String],
		Vector3.ZERO, far_point.candidate_id))
	check(en_route.accepted_actor_ids == ["A-SOL-02"], "A-SOL-02 sale hacia %s" % far_point.candidate_id)
	await _h.wait_physics(30)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ["A-SOL-02"] as Array[String]))
	await _h.wait_physics(2)
	check(cover.holder_of(far_point.candidate_id).is_empty(), "un STOP en ruta libera la reserva enseguida")

	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ["A-SOL-01"] as Array[String], Vector3(-20, 0, -28)))
	# Se libera al alejarse LEAVE_DISTANCE; con inercia (D169) tarda algo más en salir.
	for frame in 90:
		if cover.holder_of(low_west.candidate_id).is_empty():
			break
		await tree.physics_frame
	check(cover.holder_of(low_west.candidate_id).is_empty(), "irse con otra orden libera la reserva")

	var east := _candidate_at(Vector3(6, 0, -16.9))
	await _wait_until(func() -> bool: return cover.is_in_cover(_unit("A-SOL-03")), 60 * 6)
	check(cover.holder_of(east.candidate_id) == "A-SOL-03", "A-SOL-03 está en %s" % east.candidate_id)
	_kill("A-SOL-03")
	check(cover.holder_of(east.candidate_id).is_empty(), "su muerte libera la reserva en el acto")
	var taken := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ["A-SOL-04"] as Array[String],
		Vector3.ZERO, east.candidate_id))
	check(taken.accepted_actor_ids == ["A-SOL-04"], "y otro soldado puede tomarla")


# --- M3-3: un soldado expuesto busca la mejor cobertura ---------------------------------

func _check_takes_cover() -> void:
	# B-SOL-03 avanza desde 66 m; A lo ve llegar y se cubre antes de que se pare.
	await _wait_until(func() -> bool: return not _unit(THREAT_ID).locomotion.is_moving, ADVANCE_TIMEOUT_FRAMES)
	check(GroundMath.flat_distance(_unit(THREAT_ID).global_position, THREAT_HOME) < 1.0,
		"B-SOL-03 llega a su puesto, a 47 m de donde apareció A")
	await _h.wait_physics(SETTLE_FRAMES)
	var cover := _lab.cover
	var in_cover: Array[Soldier] = []
	var holders: Dictionary = {}
	for unit in _lab.player_units:
		var decision: CoverEvaluation = _lab.autonomous_cover.last_decision.get(unit.entity_id)
		print("  %s: %s" % [unit.entity_id, decision.describe() if decision != null else "sin decisión"])
		if _at_post(unit):
			in_cover.append(unit)
			holders[cover.held_by(unit.entity_id).candidate_id] = unit.entity_id
	check(in_cover.size() == 4, "los cuatro soldados de A, expuestos a B-SOL-03, se ponen a cubierto (%d)" % in_cover.size())
	check(holders.size() == in_cover.size(), "cada uno en una cobertura distinta %s" % [holders])
	var all_protected := true
	var can_fire := 0
	for unit in in_cover:
		var decision: CoverEvaluation = _lab.autonomous_cover.last_decision[unit.entity_id]
		all_protected = all_protected and decision.protection >= 0.5
		can_fire += 1 if decision.opportunity > 0.0 else 0
	check(all_protected, "todas las elegidas protegen al menos la mitad del cuerpo según los rayos")
	# Desde la pared baja se dispara por encima; desde la alta, asomándose (etapa 2).
	check(can_fire == in_cover.size(), "todos pueden disparar desde su puesto o asomándose (%d)" % can_fire)
	var card := Hud.describe(in_cover[0], cover, _lab.autonomous_cover) if not in_cover.is_empty() else ""
	check(card.contains("cobertura: CV-") and card.contains("prot "), "el HUD muestra la decisión con sus términos")
	var logged := 0
	for text in _messages:
		for command_id in _auto_cover_command_ids:
			logged += 1 if text.contains(command_id + " ") else 0
	check(logged == 0, "las órdenes de cobertura autónomas no van al registro del jugador (%d)" % logged)
	print("  rayos por decisión: pico %d" % _lab.autonomous_cover.peak_rays_per_decision)
	check(_lab.autonomous_cover.peak_rays_per_decision <= MAX_RAYS_PER_DECISION,
		"una decisión cuesta como mucho %d rayos (pico %d)" % [MAX_RAYS_PER_DECISION, _lab.autonomous_cover.peak_rays_per_decision])


# --- M3-6: sin cambios de idea con la amenaza quieta ------------------------------------

func _check_stability() -> void:
	var before := _held_snapshot()
	var orders_before: Dictionary = _cover_orders.duplicate()
	await _h.wait_physics(STABILITY_FRAMES)
	check(_held_snapshot() == before, "en 20 s con la amenaza quieta nadie cambia de cobertura %s" % [_held_snapshot()])
	check(_cover_orders == orders_before, "ni emite órdenes de cobertura nuevas %s → %s" % [orders_before, _cover_orders])


# --- M3-5: se decide con lo recordado, no con la posición real --------------------------

## Sin asomos durante la prueba: quien anda hacia o desde su punto de asomo mira hacia
## donde camina y puede ver de verdad al enemigo (percepción correcta, otra prueba). Tras
## el último asomo se esperan dos barridos para que todos vuelvan a mirar a su amenaza. Sin
## búsqueda de contacto (D099): sin asomos, a los 8 s sin ver a nadie avanzaría hacia lo
## recordado y, al andar, vería de verdad al enemigo (desde D134 la vuelta del canto es más
## temprana y eso ya cae dentro de la prueba).
func _check_memory_not_truth() -> void:
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	await _wait_until(func() -> bool: return not _anyone_peeking(), 60 * 6)
	await _h.wait_physics(PerceptionService.SCAN_INTERVAL_TICKS * 2 + 1)
	var before := _held_snapshot()
	var orders_before: Dictionary = _cover_orders.duplicate()
	var threat := _unit(THREAT_ID)
	threat.global_position = HIDDEN_FLANK
	await _h.wait_physics(MEMORY_FRAMES)
	var anyone_sees := false
	var memory_frozen := true
	var remembered: Dictionary = {}
	for unit in _lab.player_units:
		var record := unit.memory.get_record(THREAT_ID)
		anyone_sees = anyone_sees or (record != null and record.is_visible)
		memory_frozen = memory_frozen and (record == null or GroundMath.flat_distance(record.last_position, THREAT_HOME) < 1.0)
		remembered[unit.entity_id] = record.last_position if record != null else null
	check(not anyone_sees, "B-SOL-03 pasa a la espalda de A sin que nadie lo vea")
	check(memory_frozen, "la memoria sigue con su última posición vista, al norte %s" % [remembered])
	check(_held_snapshot() == before and _cover_orders == orders_before,
		"y nadie cambia de cobertura aunque desde la posición real los flanquearía")
	threat.global_position = THREAT_HOME
	_lab.peek.enabled = true
	_lab.contact_search.enabled = true
	await _h.wait_physics(PerceptionService.SCAN_INTERVAL_TICKS * 3)


# --- M3-4: el flanqueo cambia la elección, por razones visibles -------------------------

func _check_flank() -> void:
	var cover := _lab.cover
	var before := _held_snapshot()
	var protection_before: Dictionary = {}
	for entity_id: String in before:
		var decision: CoverEvaluation = _lab.autonomous_cover.last_decision.get(entity_id)
		protection_before[entity_id] = decision.protection if decision != null else 0.0
	var walk := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [THREAT_ID] as Array[String],
		FLANK_POSITION, "", LabCover.HOSTILE_FACTION_ID))
	check(walk.accepted_actor_ids == [THREAT_ID], "B-SOL-03 rodea la línea por el este, a la vista")
	await _wait_until(func() -> bool: return not _unit(THREAT_ID).locomotion.is_moving, FLANK_TIMEOUT_FRAMES)
	await _h.wait_physics(SETTLE_FRAMES)
	var after := _held_snapshot()
	var evaluator := CoverEvaluator.new(_lab.get_world_3d().direct_space_state,
		_lab.navigation_region.get_navigation_map(), Lab.COVER_WEIGHTS)
	var threshold := Lab.COVER_WEIGHTS.protected_threshold
	var movers: Array[String] = []
	var lands_protected := true
	# Movidos porque desde el flanco su cobertura protege menos que antes y la nueva, más.
	var flanked_out := 0
	for entity_id: String in before:
		if before[entity_id] == after.get(entity_id, "") or before[entity_id].is_empty():
			continue
		movers.append(entity_id)
		var record := _unit(entity_id).memory.get_record(THREAT_ID)
		var threats: Array[ThreatRecord] = []
		if record != null:
			threats.append(record)
		var old_protection := evaluator.protection_at(cover.get_candidate(before[entity_id]).position, threats)
		var decision: CoverEvaluation = _lab.autonomous_cover.last_decision[entity_id]
		print("  %s: %s (protegía %.2f, ahora %.2f) → %s" % [entity_id, before[entity_id],
			protection_before[entity_id], old_protection, decision.describe()])
		lands_protected = lands_protected and decision.protection >= threshold
		var dropped: bool = record != null and old_protection < protection_before[entity_id]
		flanked_out += 1 if dropped and decision.protection > old_protection else 0
	check(not movers.is_empty(), "al ser flanqueados, algunos soldados cambian de cobertura %s" % [movers])
	check(flanked_out > 0, "al menos uno se va porque su cobertura protege menos desde donde recuerda al enemigo, a otra que protege más (%d)" % flanked_out)
	check(lands_protected, "y todos los que cambian acaban en una cobertura que sí protege")
	# Quien sigue expuesto no tiene al alcance de su ancla ningún puesto libre que proteja
	# desde donde recuerda al enemigo (limitación conocida: no busca más lejos).
	var exposed := PackedStringArray()
	var stuck := PackedStringArray()
	for unit in _lab.player_units:
		var decision: CoverEvaluation = _lab.autonomous_cover.last_decision.get(unit.entity_id)
		if decision == null or decision.protection >= threshold:
			continue
		exposed.append("%s: %s" % [unit.entity_id, decision.describe()])
		var threats: Array[ThreatRecord] = []
		threats.assign(unit.memory.records())
		for candidate in cover.candidates():
			if not cover.is_available(candidate, unit.entity_id) or candidate == cover.held_by(unit.entity_id):
				continue
			var reachable := GroundMath.flat_distance(candidate.position, _lab.autonomous_cover.anchor_of(unit.entity_id)) \
				<= Lab.COVER_WEIGHTS.search_radius
			if reachable and evaluator.protection_at(candidate.position, threats) >= threshold:
				stuck.append("%s podría ir a %s" % [unit.entity_id, candidate.candidate_id])
	if not exposed.is_empty():
		print("  tras el flanqueo siguen expuestos, sin puesto protegido al alcance: %s" % [exposed])
	check(stuck.is_empty(), "tras el flanqueo nadie queda expuesto teniendo al alcance un puesto libre que lo proteja %s" % [stuck])


# --- M3-7: la misma escena con y sin cobertura ------------------------------------------

## Con A sin disparar se mide lo que aporta la cobertura. Con los dos bandos disparando a
## 40 m se registra el resultado sin exigirlo: sin supresión, quedarse disparando gana a
## correr hacia la cobertura (ver limitaciones en la tarjeta).
func _check_comparison() -> void:
	var with_cover := await _battle(true, true)
	var without_cover := await _battle(false, true)
	print("  A sin disparar, con cobertura: %s" % [with_cover])
	print("  A sin disparar, sin cobertura: %s" % [without_cover])
	check(with_cover["damage_per_second"] < without_cover["damage_per_second"] * 0.5,
		"con la IA de cobertura, A recibe daño a menos de la mitad de ritmo (%.0f/s frente a %.0f/s)" % [
			with_cover["damage_per_second"], without_cover["damage_per_second"]])
	check(with_cover["a_deaths"] <= without_cover["a_deaths"],
		"y no pierde más soldados (%d frente a %d)" % [with_cover["a_deaths"], without_cover["a_deaths"]])
	print("  combate, con cobertura: %s" % [await _battle(true, false)])
	print("  combate, sin cobertura: %s" % [await _battle(false, false)])


## B empieza ya en su línea, a 40 m, y los dos bandos se ven desde el primer barrido.
func _battle(cover_ai: bool, passive_a: bool) -> Dictionary:
	await _open_lab(cover_ai)
	_lab.autonomous_fire.enabled = true
	var hostile_ids: Array[String] = []
	for i in _lab.hostile_units.size():
		_lab.hostile_units[i].global_position = LabCover.HOSTILE_LINE[i]
		hostile_ids.append(_lab.hostile_units[i].entity_id)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, hostile_ids, Vector3.ZERO, "", LabCover.HOSTILE_FACTION_ID))
	if passive_a:
		for unit in _lab.player_units:
			unit.weapon.rounds_in_magazine = 0
			unit.weapon.reserve_rounds = 0
	var max_frames := PASSIVE_FRAMES if passive_a else BATTLE_FRAMES
	var frames := 0
	while frames < max_frames and _alive("A") > 0 and _alive("B") > 0:
		await tree.physics_frame
		frames += 1
	var damage := 0.0
	for unit in _lab.player_units:
		damage += unit.health.max_health - unit.health.current
	var result := {"seconds": snappedf(frames / 60.0, 0.1), "a_damage": damage,
		"damage_per_second": snappedf(damage / maxf(frames / 60.0, 0.1), 0.1),
		"a_deaths": 4 - _alive("A"), "b_deaths": 3 - _alive("B")}
	await _h.close_lab()
	return result


# --- Utilidades -------------------------------------------------------------------------

func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _alive(faction_id: String) -> int:
	var alive := 0
	for unit in _lab.units:
		if unit.faction_id == faction_id and unit.is_capable():
			alive += 1
	return alive


func _kill(entity_id: String) -> void:
	var unit := _unit(entity_id)
	var event := _lab.damage.new_event("test", entity_id, unit.get_center(), "test_fatal", unit.health.max_health, _lab.clock.tick)
	_lab.damage.apply(event)


func _candidate_at(position: Vector3) -> CoverCandidate:
	for candidate in _lab.cover.candidates_near(position, 1.0, position):
		if GroundMath.flat_distance(candidate.position, position) < 0.1:
			return candidate
	return null


func _anyone_peeking() -> bool:
	for unit in _lab.player_units:
		if _lab.peek.is_peeking(unit.entity_id):
			return true
	return false


## En su cobertura reservada, o asomándose desde ella.
func _at_post(unit: Soldier) -> bool:
	return _lab.cover.is_in_cover(unit) or (_lab.cover.held_by(unit.entity_id) != null and _lab.peek.is_peeking(unit.entity_id))


## Cobertura que ocupa cada soldado vivo de A: entity_id -> candidate_id ("" si ninguna).
func _held_snapshot() -> Dictionary:
	var snapshot: Dictionary = {}
	for unit in _lab.player_units:
		if unit.is_capable():
			var held := _lab.cover.held_by(unit.entity_id)
			snapshot[unit.entity_id] = held.candidate_id if held != null else ""
	return snapshot


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame

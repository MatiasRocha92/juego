extends TestSuite

## RTS-003 etapa 2: supresión, asomo y postura de fuego en el laboratorio de cobertura.
## Criterios M3-9 a M3-13 de la tarjeta. Cada caso abre un laboratorio nuevo con el fuego
## y la cobertura autónomos apagados y enciende lo que necesita.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const THREAT_ID: String = "B-SOL-03"
const THREAT_HOME: Vector3 = Vector3(10, 0, 30)
## Lejos (58 m) para que A tarde en acertar: hay tiempo de ver qué decide mientras dispara.
const FAR_THREAT_HOME: Vector3 = Vector3(10, 0, 47)
const TALL_WEST: Vector3 = Vector3(-1, 0, -16.9)
const TALL_WEST_PEEK: Vector3 = Vector3(-3.0, 0, -16.9)
const PILLAR_NORTH_PEEK: Vector3 = Vector3(11.1, 0, -17.0)
const EPSILON: float = 0.001

var _h: LabHarness
var _lab: Lab
var _shots: Dictionary = {}
var _level_changes: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	await _open_lab()
	_check_peek_points()
	await _check_pressure()
	await _check_decay()
	await _close()

	await _open_lab()
	await _check_level_hysteresis()
	_check_spread()
	await _close()

	await _open_lab()
	await _check_hold_exchange()
	await _close()

	await _open_lab()
	await _check_peek()
	await _close()

	await _open_lab()
	await _check_peek_interrupted()
	await _close()

	await _open_lab()
	await _check_hold_fire()
	await _close()
	await _h.dispose()


func _open_lab() -> void:
	_lab = await _h.open()
	# F6-5/F6-6 (D277, D278): sin moral. Esta suite mide otra conducta bajo fuego y bajas a propósito
	# extremas (supresión larga, compañeros caídos al lado), que quebrarían y harían retirarse al medido.
	_lab.morale.enabled = false
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	# B es el tirador o el blanco que la prueba coloca: no se mueve por su cuenta.
	_lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	_shots.clear()
	_level_changes.clear()
	for unit in _lab.units:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
			_shots[unit.entity_id] = _shots.get(unit.entity_id, 0) + 1)
	_lab.suppression.level_changed.connect(func(soldier: Soldier, level: SuppressionState.Level) -> void:
		_level_changes.append("%s:%s" % [soldier.entity_id, SuppressionState.Level.keys()[level]]))


func _close() -> void:
	await _h.close_lab()


# --- M3-9: los disparos que pasan cerca suprimen, sin herir ------------------------------

func _check_peek_points() -> void:
	var tall := _candidate_at(TALL_WEST)
	var pillar := _candidate_at(Vector3(11.1, 0, -18.3))
	check(tall.peek_positions.size() == 1 and GroundMath.flat_distance(tall.peek_positions[0], TALL_WEST_PEEK) < 0.05,
		"la pared alta oeste se asoma por su extremo, en %s" % [tall.peek_positions])
	check(pillar.peek_positions.size() == 1 and GroundMath.flat_distance(pillar.peek_positions[0], PILLAR_NORTH_PEEK) < 0.05,
		"el pilar se asoma por el norte, en %s" % [pillar.peek_positions])


func _check_pressure() -> void:
	var target := _unit("A-SOL-01")
	var shooter := _unit("B-SOL-01")
	var chest := target.get_aim_point()
	var service := _lab.suppression
	service.report_shot(shooter, chest + Vector3(1, 0, 40), chest + Vector3(1, 0, -10))
	var expected := SuppressionService.SHOT_PRESSURE * 0.5
	check(absf(target.suppression.value - expected) < EPSILON,
		"un disparo enemigo que pasa a 1 m del pecho suma %.3f de supresión (%.3f)" % [expected, target.suppression.value])
	check(target.health.current == target.health.max_health, "y no le quita salud")
	var before := target.suppression.value
	service.report_shot(shooter, chest + Vector3(3, 0, 40), chest + Vector3(3, 0, -10))
	check(target.suppression.value == before, "uno que pasa a 3 m no cuenta")
	service.report_shot(_unit("A-SOL-02"), chest + Vector3(0.5, 0, 40), chest + Vector3(0.5, 0, -10))
	check(target.suppression.value == before, "ni uno del propio bando")
	service.report_shot(shooter, chest + Vector3(0, 0, 40), chest + Vector3(0, 0, 10))
	check(target.suppression.value == before, "ni uno que acaba antes de llegar a su altura")

	# Disparo real: B-SOL-01 a 10 m apunta a 0,8 m del costado de A-SOL-01.
	var near_target := _unit("A-SOL-03")
	# Cancela el TAKE_COVER inicial: colocar el tirador no cancela su ruta.
	shooter.locomotion.stop()
	shooter.global_position = near_target.global_position + Vector3(0, 0, 10)
	await _h.wait_physics(2)
	var aside := near_target.get_aim_point() + Vector3(0.8, 0, 0)
	shooter.face(aside - shooter.global_position)
	shooter.weapon.hold_aim(_lab.clock.tick + 120)
	await _h.wait_physics(30)
	var shots_before: int = _shots.get(shooter.entity_id, 0)
	shooter.fire_control.fire_shot(aside)
	check(int(_shots.get(shooter.entity_id, 0)) == shots_before + 1, "el tirador encara y emite el disparo real de prueba")
	check(near_target.suppression.value > 0.0 and near_target.health.current == near_target.health.max_health,
		"un disparo real que le pasa rozando lo suprime (%.3f) sin herirlo" % near_target.suppression.value)


func _check_decay() -> void:
	var target := _unit("A-SOL-04")
	_lab.suppression.add_pressure(target, 0.5)
	await _h.wait_physics(int(SuppressionService.DECAY_DELAY_SECONDS * 60) - 10)
	check(target.suppression.value == 0.5, "durante el primer segundo sin disparos la supresión se mantiene")
	await _h.wait_physics(70)
	check(target.suppression.value < 0.5 and target.suppression.value > 0.0,
		"después decae poco a poco (%.2f)" % target.suppression.value)
	await _h.wait_physics(int(0.5 / SuppressionService.DECAY_PER_SECOND * 60) + 10)
	check(target.suppression.value == 0.0 and target.suppression.level == SuppressionState.Level.NONE,
		"y llega a 0 sin disparos (%.2f)" % target.suppression.value)


# --- M3-10: los niveles no parpadean -----------------------------------------------------

func _check_level_hysteresis() -> void:
	var target := _unit("A-SOL-02")
	var service := _lab.suppression
	service.add_pressure(target, SuppressionService.SUPPRESSED_ENTER + 0.01)
	check(target.suppression.level == SuppressionState.Level.SUPPRESSED, "al pasar de %.2f queda suprimido" % SuppressionService.SUPPRESSED_ENTER)
	await _wait_until(func() -> bool: return target.suppression.value < 0.25, 60 * 3)
	check(target.suppression.level == SuppressionState.Level.SUPPRESSED,
		"al bajar a %.2f, por debajo de la entrada pero por encima de la salida, sigue suprimido" % target.suppression.value)
	service.add_pressure(target, 0.05)
	await _wait_until(func() -> bool: return target.suppression.value < SuppressionService.SUPPRESSED_EXIT, 60 * 4)
	check(target.suppression.level == SuppressionState.Level.NONE, "por debajo de %.2f deja de estarlo" % SuppressionService.SUPPRESSED_EXIT)
	service.add_pressure(target, 0.85)
	check(target.suppression.is_pinned(), "con 0,85 queda inmovilizado")
	await _wait_until(func() -> bool: return target.suppression.value < 0.6, 60 * 3)
	check(target.suppression.is_pinned(), "a %.2f sigue inmovilizado" % target.suppression.value)
	await _wait_until(func() -> bool: return target.suppression.value < SuppressionService.PINNED_EXIT, 60 * 3)
	check(target.suppression.level == SuppressionState.Level.SUPPRESSED, "por debajo de %.2f pasa a suprimido" % SuppressionService.PINNED_EXIT)
	var expected: Array[String] = ["A-SOL-02:SUPPRESSED", "A-SOL-02:NONE", "A-SOL-02:PINNED", "A-SOL-02:SUPPRESSED"]
	check(_level_changes == expected, "cuatro cambios de nivel, sin parpadeos %s" % [_level_changes])
	var card := Hud.describe(target, _lab.cover, _lab.autonomous_cover, _lab.peek)
	check(card.contains("supresión ") and card.contains("(suprimido)"), "el HUD muestra la supresión y su nivel")


# --- M3-11: efectos de la supresión ------------------------------------------------------

func _check_spread() -> void:
	var calm := _unit("A-SOL-01")
	var base := calm.weapon.definition.spread_degrees
	check(calm.suppression.value == 0.0 and calm.fire_control.spread_degrees() == base, "sin supresión dispersa lo del arma (%.1f°)" % base)
	_lab.suppression.add_pressure(calm, 1.0)
	check(absf(calm.fire_control.spread_degrees() - base * 3.0) < EPSILON,
		"inmovilizado dispersa el triple (%.1f°)" % calm.fire_control.spread_degrees())
	check(AutonomousFire.may_fire_on_own(calm), "pero puede seguir devolviendo el fuego (D057)")


## Al descubierto y disparando, no deja el intercambio hasta que lo suprimen (D058).
func _check_hold_exchange() -> void:
	_lab.autonomous_fire.enabled = true
	_kill("B-SOL-01")
	_kill("B-SOL-02")
	_place_threat(FAR_THREAT_HOME)
	await _set_stance(["B-SOL-03"], Soldier.FireStance.HOLD_FIRE, "B")
	await _set_stance(["A-SOL-01", "A-SOL-02", "A-SOL-03"], Soldier.FireStance.HOLD_FIRE)
	var shooter := _unit("A-SOL-04")
	await _wait_until(func() -> bool: return shooter.fire_control.is_attacking, 60 * 2)
	check(shooter.fire_control.is_attacking, "A-SOL-04 abre fuego desde el descubierto")
	# La cobertura autónoma se enciende con el intercambio ya empezado.
	_lab.autonomous_cover.enabled = true
	await _h.wait_physics(60 * 2)
	var held := _lab.cover.held_by(shooter.entity_id)
	check(held == null and not shooter.locomotion.is_moving, "sin supresión se queda disparando: no corre hacia la cobertura")
	_lab.suppression.add_pressure(shooter, 0.5)
	await _wait_until(func() -> bool: return _lab.cover.held_by(shooter.entity_id) != null, 60 * 2)
	held = _lab.cover.held_by(shooter.entity_id)
	check(held != null and shooter.locomotion.is_moving, "suprimido, deja de disparar y va a cubrirse (%s)" % [held.candidate_id if held else "-"])
	var others_covered := 0
	for entity_id in ["A-SOL-01", "A-SOL-02", "A-SOL-03"]:
		others_covered += 1 if _lab.cover.held_by(entity_id) != null else 0
	check(others_covered == 3, "los que no disparan se cubren desde el principio (%d)" % others_covered)


# --- M3-12: asomarse desde la pared alta ------------------------------------------------

func _check_peek() -> void:
	var soldier: Soldier = await _prepare_peek_scene()
	var tall := _candidate_at(TALL_WEST)
	await _set_stance([soldier.entity_id], Soldier.FireStance.HOLD_FIRE)
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, [soldier.entity_id] as Array[String], Vector3.ZERO, tall.candidate_id))
	await _wait_until(func() -> bool: return _lab.cover.is_in_cover(soldier), 60 * 6)
	check(_lab.cover.is_in_cover(soldier), "A-SOL-02 llega a la pared alta (%s)" % tall.candidate_id)
	await _h.wait_physics(60 * 2)
	check(_lab.peek.started_count == 0, "con alto el fuego no se asoma")
	var decision: CoverEvaluation = _lab.autonomous_cover.last_decision.get(soldier.entity_id)
	check(decision != null and decision.opportunity_from_peek and decision.opportunity > 0.0,
		"la decisión cuenta el tiro asomándose: %s" % [decision.describe() if decision else "sin decisión"])

	await _set_stance([soldier.entity_id], Soldier.FireStance.FIRE_AT_WILL)
	var reservation_kept := true
	var fired_from_peek := false
	var returned := false
	var shots_before: int = _shots.get(soldier.entity_id, 0)
	for frame in 60 * 10:
		await tree.physics_frame
		reservation_kept = reservation_kept and _lab.cover.holder_of(tall.candidate_id) == soldier.entity_id
		var at_peek := GroundMath.flat_distance(soldier.global_position, TALL_WEST_PEEK) < 0.6
		if at_peek and _shots.get(soldier.entity_id, 0) > shots_before:
			fired_from_peek = true
		if fired_from_peek and not _lab.peek.is_peeking(soldier.entity_id) and _lab.cover.is_in_cover(soldier):
			returned = true
			break
	check(_lab.peek.started_count >= 1, "con fuego a discreción se asoma (%d)" % _lab.peek.started_count)
	check(fired_from_peek, "dispara desde el extremo de la pared (%d disparos)" % (_shots.get(soldier.entity_id, 0) - shots_before))
	check(returned, "y vuelve a su punto")
	check(reservation_kept, "sin perder la reserva en ningún momento")

	# Inmovilizado no vuelve a asomarse.
	var started := _lab.peek.started_count
	for i in 8:
		_lab.suppression.add_pressure(soldier, 1.0)
		await _h.wait_physics(30)
	check(_lab.peek.started_count == started and _lab.cover.is_in_cover(soldier),
		"inmovilizado se queda tras la pared y no se asoma (%d asomos nuevos)" % (_lab.peek.started_count - started))


func _check_peek_interrupted() -> void:
	var soldier: Soldier = await _prepare_peek_scene()
	var tall := _candidate_at(TALL_WEST)
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, [soldier.entity_id] as Array[String], Vector3.ZERO, tall.candidate_id))
	await _wait_until(func() -> bool: return _lab.peek.describe(soldier.entity_id).begins_with("asomado"), 60 * 8)
	check(_lab.peek.describe(soldier.entity_id).begins_with("asomado"), "A-SOL-02 se asoma («%s»)" % _lab.peek.describe(soldier.entity_id))
	check(Hud.describe(soldier, _lab.cover, _lab.autonomous_cover, _lab.peek).contains("asomado (%s)" % tall.candidate_id),
		"el HUD dice desde dónde se asoma")
	_lab.suppression.add_pressure(soldier, 1.0)
	await _h.wait_physics(2)
	check(_lab.peek.describe(soldier.entity_id).begins_with("volviendo"), "al quedar inmovilizado vuelve en el acto")
	await _wait_until(func() -> bool: return not _lab.peek.is_peeking(soldier.entity_id), 60 * 4)
	check(_lab.cover.is_in_cover(soldier), "y queda tras la pared")

	# Una orden del jugador corta el asomo.
	await _wait_until(func() -> bool: return soldier.suppression.level == SuppressionState.Level.NONE, 60 * 6)
	await _wait_until(func() -> bool: return _lab.peek.describe(soldier.entity_id).begins_with("asomado"), 60 * 8)
	check(_lab.peek.is_peeking(soldier.entity_id), "cuando se le pasa la supresión vuelve a asomarse")
	var destination := Vector3(-4, 0, -24)
	var order := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [soldier.entity_id] as Array[String], destination))
	check(order.accepted_actor_ids == [soldier.entity_id] and not _lab.peek.is_peeking(soldier.entity_id),
		"una orden del jugador corta el asomo en el acto")
	await _wait_until(func() -> bool: return not soldier.locomotion.is_moving, 60 * 6)
	check(GroundMath.flat_distance(soldier.global_position, destination) < 1.0, "y el soldado va adonde se le mandó, no a la pared")


## B-SOL-03 quieto y en alto el fuego a 42 m; los demás, abatidos (nadie más compite por
## la pared alta). Se espera a que A-SOL-02 vea a B-SOL-03 antes de mandarlo a ella: de
## camino le da la espalda, y la fase de su barrido es un sorteo (D065).
func _prepare_peek_scene() -> Soldier:
	_lab.autonomous_cover.enabled = true
	_lab.autonomous_fire.enabled = true
	for entity_id in ["B-SOL-01", "B-SOL-02", "A-SOL-01", "A-SOL-03", "A-SOL-04"]:
		_kill(entity_id)
	_place_threat(THREAT_HOME)
	_submit_stance(["B-SOL-03"], Soldier.FireStance.HOLD_FIRE, "B")
	var soldier := _unit("A-SOL-02")
	await _wait_until(func() -> bool: return soldier.memory.has(THREAT_ID), PerceptionService.SCAN_INTERVAL_TICKS * 3)
	return soldier


# --- M3-13: alto el fuego ----------------------------------------------------------------

func _check_hold_fire() -> void:
	_lab.autonomous_fire.enabled = true
	_kill("B-SOL-01")
	_kill("B-SOL-02")
	_place_threat(FAR_THREAT_HOME)
	_submit_stance(["B-SOL-03"], Soldier.FireStance.HOLD_FIRE, "B")
	var unknown := _h.command(Command.Kind.SET_FIRE_STANCE, ["A-SOL-01"] as Array[String])
	check(_lab.dispatcher.submit(unknown).reason_by_actor.get("A-SOL-01", "") == "postura de fuego desconocida",
		"una postura sin valor se rechaza")
	var all_a: Array[String] = ["A-SOL-01", "A-SOL-02", "A-SOL-03", "A-SOL-04"]
	await _set_stance(all_a, Soldier.FireStance.HOLD_FIRE)
	await _h.wait_physics(60 * 2)
	var shots := 0
	for entity_id in all_a:
		shots += _shots.get(entity_id, 0)
	check(shots == 0, "con alto el fuego nadie de A dispara por su cuenta aunque vea a B-SOL-03 (%d)" % shots)
	check(Hud.describe(_unit("A-SOL-01")).contains("alto el fuego"), "el HUD muestra la postura")

	var attack := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ["A-SOL-01"] as Array[String],
		Vector3.ZERO, THREAT_ID))
	# D119: antes del primer disparo se lleva el fusil al hombro (RAISE_SECONDS).
	await _h.wait_physics(30 + int(FireControl.RAISE_SECONDS * 60) + 30)
	check(attack.accepted_actor_ids == ["A-SOL-01"] and _shots.get("A-SOL-01", 0) > 0,
		"un ataque ordenado por el jugador sí se cumple (%d disparos)" % _shots.get("A-SOL-01", 0))
	await _set_stance(["A-SOL-01"], Soldier.FireStance.HOLD_FIRE)
	check(_unit("A-SOL-01").fire_control.is_attacking, "y repetir alto el fuego no cancela ese ataque")
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ["A-SOL-01"] as Array[String]))

	await _set_stance(["A-SOL-02"], Soldier.FireStance.FIRE_AT_WILL)
	var free := _unit("A-SOL-02")
	await _wait_until(func() -> bool: return free.fire_control.is_attacking, 60)
	check(free.fire_control.is_attacking, "con fuego a discreción vuelve a disparar solo")
	await _set_stance(["A-SOL-02"], Soldier.FireStance.HOLD_FIRE)
	check(not free.fire_control.is_attacking, "alto el fuego corta el fuego que se dio a sí mismo")
	var after: int = _shots.get("A-SOL-02", 0)
	await _h.wait_physics(60)
	check(_shots.get("A-SOL-02", 0) == after, "y no vuelve a disparar")

	# Tecla H sobre la selección.
	var unit := _unit("A-SOL-03")
	_h.click(_h.screen_of(unit.get_center()))
	await _h.wait_physics(2)
	_h.key(KEY_H)
	await _h.wait_physics(2)
	check(unit.fire_stance == Soldier.FireStance.FIRE_AT_WILL, "H con toda la selección en alto el fuego pasa a fuego a discreción")
	_h.key(KEY_H)
	await _h.wait_physics(2)
	check(unit.fire_stance == Soldier.FireStance.HOLD_FIRE, "y H otra vez vuelve a alto el fuego")


# --- Utilidades -------------------------------------------------------------------------

func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _kill(entity_id: String) -> void:
	var unit := _unit(entity_id)
	var event := _lab.damage.new_event("test", entity_id, unit.get_center(), "test_fatal", unit.health.max_health, _lab.clock.tick)
	_lab.damage.apply(event)


## B-SOL-03 pasa a `position`, quieto (su MOVE de avance queda cancelado).
func _place_threat(position: Vector3) -> void:
	var threat := _unit(THREAT_ID)
	threat.global_position = position
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, [THREAT_ID] as Array[String], Vector3.ZERO, "",
		LabCover.HOSTILE_FACTION_ID))


func _submit_stance(actor_ids: Array, stance: Soldier.FireStance, faction_id: String = Lab.FACTION_ID) -> CommandResult:
	var ids: Array[String] = []
	ids.assign(actor_ids)
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ids, Vector3.ZERO, "", faction_id)
	command.parameters = {Command.STANCE_PARAMETER: stance}
	return _lab.dispatcher.submit(command)


func _set_stance(actor_ids: Array, stance: Soldier.FireStance, faction_id: String = Lab.FACTION_ID) -> void:
	_submit_stance(actor_ids, stance, faction_id)
	await _h.wait_physics(1)


func _candidate_at(position: Vector3) -> CoverCandidate:
	for candidate in _lab.cover.candidates_near(position, 1.0, position):
		if GroundMath.flat_distance(candidate.position, position) < 0.1:
			return candidate
	return null


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame

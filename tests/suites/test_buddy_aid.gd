extends TestSuite

## JUG-055 (D239): un compañero cura al herido que sigue en pie (BUD-01 a BUD-09). Campo de pruebas
## sin fuego ni cobertura autónomos y sin vista (como test_self_aid); las heridas se aplican a mano.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Ir hasta él y curarlo (6 s), con margen.
const AID_TIMEOUT_TICKS: int = 25 * TICKS
## La pierna: tenderse, de costado, la venda (SelfAid) y después la curación.
const LEG_TIMEOUT_TICKS: int = 45 * TICKS

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	await _open()
	await _check_arm_autonomous()
	await _h.close_lab()

	await _open()
	await _check_leg_after_self_aid()
	await _h.close_lab()

	await _open()
	await _check_body_wound_stays()
	await _h.close_lab()

	await _open()
	await _check_player_order()
	await _h.close_lab()

	await _open()
	await _check_interrupted()
	await _h.close_lab()

	await _open()
	await _check_waits_when_exposed()
	await _h.close_lab()

	await _open()
	await _check_manual_policy()
	await _h.close_lab()

	await _open()
	await _check_patient_down()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.perception.process_mode = Node.PROCESS_MODE_DISABLED
	for unit in _lab.units:
		for record in unit.memory.records():
			unit.memory.forget(record.entity_id)
	await _h.wait_physics(10)


# --- BUD-01: brazo; va solo el compañero más cercano y lo cura ----------------------------------

func _check_arm_autonomous() -> void:
	var patient := _unit("A-SOL-02")
	_hit(patient, "arm_right")
	check(patient.health.has_open_arm_wound() and is_equal_approx(patient.health.aim_factor(), HealthComponent.ARM_SPREAD_FACTOR),
		"BUD-01: con el brazo abierto dispara peor (×%.1f)" % patient.health.aim_factor())
	var expected := _nearest_free(patient)
	var helper_id := ""
	var action_ticks := 0
	var knelt := false
	var treating := false
	var rings: Array[int] = []
	var bandage := patient.visual().bandage_visual()
	for frame in AID_TIMEOUT_TICKS:
		await tree.physics_frame
		if helper_id.is_empty():
			helper_id = _lab.buddy_aid.helper_of(patient.entity_id)
		if not helper_id.is_empty() and _lab.buddy_aid.seconds_left(helper_id) >= 0.0:
			action_ticks += 1
			var helper := _unit(helper_id)
			knelt = knelt or (helper.posture.stance == Posture.Stance.CROUCHED and patient.posture.stance == Posture.Stance.CROUCHED)
			treating = treating or helper.care_activity == Soldier.CareActivity.TREAT
			var shown := bandage.rings_shown("arm_right")
			if rings.is_empty() or rings.back() != shown:
				rings.append(shown)
		if _lab.buddy_aid.finished_count > 0:
			break
	check(helper_id == expected, "BUD-01: va el compañero libre más cercano (%s; esperado %s)" % [helper_id, expected])
	var expected_ticks := roundi(BuddyAid.AID_SECONDS * TICKS)
	check(absi(action_ticks - expected_ticks) <= 2, "BUD-01: ya a su lado, la curación tarda %.0f s (%d ticks)" % [BuddyAid.AID_SECONDS, action_ticks])
	check(knelt and treating, "BUD-01: los dos se agachan y quien cura trabaja con las manos (TREAT)")
	var grows: bool = not rings.is_empty() and rings.back() == BandageVisual.TURNS
	for i in range(1, rings.size()):
		grows = grows and rings[i] > rings[i - 1]
	check(grows, "BUD-10: la venda del brazo aparece vuelta a vuelta (%s)" % [rings])
	check(patient.health.wounds.get("arm_right", -1) == HealthComponent.Wound.DRESSED
			and is_equal_approx(patient.health.aim_factor(), 1.0) and is_equal_approx(patient.health.reload_factor(), 1.0)
			and patient.health.state == HealthComponent.State.OPERATIONAL and is_equal_approx(patient.health.speed_factor(), 1.0),
		"BUD-01: curado: dispara y recarga como sano y vuelve a operativo (estado %s, ×%.2f)" % [
			HealthComponent.State.keys()[patient.health.state], patient.health.speed_factor()])
	await _h.wait_physics(10)
	var helper := _unit(helper_id)
	check(not patient.is_tending() and not helper.is_tending() and helper.care_activity == Soldier.CareActivity.NONE
			and not _lab.buddy_aid.is_involved(helper_id) and not _lab.buddy_aid.is_involved(patient.entity_id)
			and _lab.buddy_aid.interrupted_count == 0,
		"BUD-01: al terminar los dos quedan libres")
	check(bandage.rings_shown("arm_right") == BandageVisual.TURNS, "BUD-10: curado, la venda queda en el brazo")


# --- BUD-02: la pierna que se vendó solo, la termina de curar un compañero -----------------------

func _check_leg_after_self_aid() -> void:
	var patient := _unit("A-SOL-02")
	_hit(patient, "leg_right")
	var bandaged_first := false
	var slow := 0.0
	for frame in LEG_TIMEOUT_TICKS:
		await tree.physics_frame
		if not bandaged_first and patient.health.wounds.get("leg_right", -1) == HealthComponent.Wound.BANDAGED:
			bandaged_first = true
			slow = patient.health.speed_factor()
		if _lab.buddy_aid.finished_count > 0:
			break
	check(bandaged_first and _lab.self_aid.finished_count == 1 and is_equal_approx(slow, HealthComponent.WOUNDED_SPEED_FACTOR),
		"BUD-02: primero se venda él la pierna (anda ×%.2f)" % slow)
	check(_lab.buddy_aid.finished_count == 1 and patient.health.wounds.get("leg_right", -1) == HealthComponent.Wound.DRESSED
			and is_equal_approx(patient.health.speed_factor(), 1.0) and patient.health.state == HealthComponent.State.OPERATIONAL,
		"BUD-02: después un compañero lo cura y vuelve a andar como sano (×%.2f)" % patient.health.speed_factor())
	check(patient.visual().bandage_visual().rings_shown("leg_right") == BandageVisual.TURNS,
		"BUD-02: la venda sigue en la pierna")


# --- BUD-03: herido también en el tronco: le cura el brazo pero sigue herido ---------------------

func _check_body_wound_stays() -> void:
	var patient := _unit("A-SOL-02")
	_hit(patient, "body", 30.0)
	_hit(patient, "arm_left")
	for frame in AID_TIMEOUT_TICKS:
		await tree.physics_frame
		if _lab.buddy_aid.finished_count > 0:
			break
	check(patient.health.wounds.get("arm_left", -1) == HealthComponent.Wound.DRESSED
			and patient.health.state == HealthComponent.State.WOUNDED_MOBILE
			and is_equal_approx(patient.health.speed_factor(), HealthComponent.WOUNDED_SPEED_FACTOR)
			and is_equal_approx(patient.health.aim_factor(), 1.0),
		"BUD-03: con una herida en el tronco, el brazo queda curado pero sigue herido (×%.2f)" % patient.health.speed_factor())


# --- BUD-04: por orden del jugador va uno solo, el que llega antes -------------------------------

func _check_player_order() -> void:
	_lab.buddy_aid.enabled = false
	var patient := _unit("A-SOL-02")
	var healthy := _unit("A-SOL-05")
	var ids: Array[String] = ["A-SOL-03", "A-SOL-04"]
	var refused := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, healthy.global_position, healthy.entity_id))
	check(refused.accepted_actor_ids.is_empty() and refused.rejected_actor_ids.size() == 2
			and str(refused.reason_by_actor.get("A-SOL-03", "")) == "no tiene heridas que curar",
		"BUD-09: a un soldado sano no se le puede curar («%s»)" % refused.reason_by_actor.get("A-SOL-03", ""))
	_hit(patient, "arm_right")
	await _h.wait_physics(5)
	check(_lab.buddy_aid.helper_of(patient.entity_id).is_empty(), "BUD-04: sin la IA, nadie va solo")
	var near := _closest_of(patient, ids)
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, patient.global_position, patient.entity_id))
	var other: String = ids[0] if near == ids[1] else ids[1]
	check(result.accepted_actor_ids == [near] and str(result.reason_by_actor.get(other, "")) == BuddyAid.SINGLE_HELPER % near,
		"BUD-04: va %s, el más cercano; %s: «%s»" % [near, other, result.reason_by_actor.get(other, "")])
	for frame in AID_TIMEOUT_TICKS:
		await tree.physics_frame
		if _lab.buddy_aid.finished_count > 0:
			break
	await _h.wait_physics(2)
	check(_lab.buddy_aid.finished_count == 1 and patient.health.wounds.get("arm_right", -1) == HealthComponent.Wound.DRESSED
			and _lab.dispatcher.current_order(near).is_empty() and not _lab.dispatcher.has_player_order(near),
		"BUD-04: lo cura y la orden se cierra")


# --- BUD-05: una orden para el herido interrumpe la curación -------------------------------------

func _check_interrupted() -> void:
	var patient := _unit("A-SOL-02")
	_hit(patient, "arm_right")
	var helper_id := ""
	for frame in AID_TIMEOUT_TICKS:
		await tree.physics_frame
		helper_id = _lab.buddy_aid.helper_of(patient.entity_id)
		if not helper_id.is_empty() and _lab.buddy_aid.seconds_left(helper_id) >= 0.0:
			break
	await _h.wait_physics(TICKS)
	var ids: Array[String] = [patient.entity_id]
	var stance := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID, patient.faction_id, ids)
	stance.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(stance)
	await _h.wait_physics(2)
	check(_lab.buddy_aid.is_involved(patient.entity_id), "BUD-05: cambiar la postura de fuego no la interrumpe")
	_lab.buddy_aid.enabled = false
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, patient.global_position + Vector3(4, 0, 0)))
	await _h.wait_physics(2)
	var helper := _unit(helper_id)
	check(not helper_id.is_empty() and not _lab.buddy_aid.is_involved(helper_id) and not _lab.buddy_aid.is_involved(patient.entity_id)
			and patient.health.has_open_arm_wound() and not helper.is_tending() and _lab.buddy_aid.interrupted_count == 1
			and patient.aid_progress == 0.0,
		"BUD-05: una orden de moverse al herido la interrumpe y el brazo sigue abierto")
	await _h.wait_physics(5)
	check(patient.visual().bandage_visual().rings_shown("arm_right") == 0, "BUD-10: interrumpida, no queda venda a medias")


# --- BUD-06: herido suprimido y al descubierto, nadie va ----------------------------------------

func _check_waits_when_exposed() -> void:
	var patient := _unit("A-SOL-02")
	_hit(patient, "arm_right")
	var started := false
	for frame in 3 * TICKS:
		_lab.suppression.add_pressure(patient, 0.05)
		await tree.physics_frame
		started = started or not _lab.buddy_aid.helper_of(patient.entity_id).is_empty()
	var reason := _lab.buddy_aid.patient_blocker(patient, true)
	check(not started and not _lab.cover.is_in_cover(patient) and reason == "el herido está suprimido y sin cobertura",
		"BUD-06: suprimido y al descubierto, nadie va a curarlo («%s»)" % reason)
	var calm := false
	for frame in 15 * TICKS:
		await tree.physics_frame
		if not _lab.buddy_aid.helper_of(patient.entity_id).is_empty():
			calm = not patient.suppression.is_suppressed()
			break
	check(calm, "BUD-06: cuando deja de estar suprimido, va alguien")
	# Mientras va, lo vuelven a suprimir al descubierto: se deja (decidida por ellos).
	var going := _lab.buddy_aid.helper_of(patient.entity_id)
	var was_approaching := not going.is_empty() and _lab.buddy_aid.seconds_left(going) < 0.0
	_lab.buddy_aid.enabled = false
	for frame in 10:
		_lab.suppression.add_pressure(patient, 0.2)
		await tree.physics_frame
	check(was_approaching and not _lab.buddy_aid.is_involved(patient.entity_id) and not _lab.buddy_aid.is_involved(going)
			and _lab.buddy_aid.interrupted_count == 1 and patient.health.has_open_arm_wound(),
		"BUD-11: si mientras va el herido queda suprimido al descubierto, la curación se deja")


# --- BUD-07: rescate MANUAL, nadie va solo -------------------------------------------------------

func _check_manual_policy() -> void:
	var patient := _unit("A-SOL-02")
	_lab.squads.set_rescue_policy_all(Squad.RescuePolicy.MANUAL, patient.faction_id)
	_hit(patient, "arm_right")
	await _h.wait_physics(3 * TICKS)
	check(_lab.buddy_aid.helper_of(patient.entity_id).is_empty() and _lab.buddy_aid.started_count == 0,
		"BUD-07: con el rescate en manual nadie va solo a curarlo")


# --- BUD-08: el herido cae mientras lo curan -----------------------------------------------------

func _check_patient_down() -> void:
	var patient := _unit("A-SOL-02")
	_hit(patient, "arm_right")
	var helper_id := ""
	for frame in AID_TIMEOUT_TICKS:
		await tree.physics_frame
		helper_id = _lab.buddy_aid.helper_of(patient.entity_id)
		if not helper_id.is_empty() and _lab.buddy_aid.seconds_left(helper_id) >= 0.0:
			break
	_hit(patient, "body", 100.0)
	await _h.wait_physics(2)
	var helper := _unit(helper_id)
	check(not patient.is_capable() and not _lab.buddy_aid.is_involved(helper_id) and helper.aid_patient_id.is_empty()
			and helper.aid_activity == Soldier.CareActivity.NONE and _lab.buddy_aid.interrupted_count == 1,
		"BUD-08: si el herido cae, la curación se acaba y quien curaba queda libre")


# --- Ayudas --------------------------------------------------------------------------------------

## El compañero libre más cercano por la ruta, como lo elige BuddyAid (de su escuadrón primero).
func _nearest_free(patient: Soldier) -> String:
	var best := ""
	var best_length := INF
	for own in [true, false]:
		for unit in _lab.units:
			if _lab.squads.same_squad(unit, patient) != own or not _lab.buddy_aid.helper_blocker(unit, patient, true).is_empty():
				continue
			var length := _lab.buddy_aid.path_length(unit, patient)
			if length < best_length or (length == best_length and unit.entity_id < best):
				best = unit.entity_id
				best_length = length
		if not best.is_empty():
			return best
	return best


func _closest_of(patient: Soldier, ids: Array[String]) -> String:
	var best := ""
	var best_length := INF
	for id in ids:
		var length := _lab.buddy_aid.path_length(_unit(id), patient)
		if length < best_length or (length == best_length and id < best):
			best = id
			best_length = length
	return best


func _hit(unit: Soldier, zone: String, amount: float = 34.0) -> void:
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), "bullet", amount, _lab.clock.tick)
	event.hit_zone = zone
	_lab.damage.apply(event)


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier

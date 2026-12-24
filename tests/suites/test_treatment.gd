extends TestSuite

## RTS-011 (M4-C): tratamiento del abatido, botiquín, reserva única, cobertura a 50 m y
## respuesta propia revisada (MED-06 a MED-09, MED-13 a MED-15, RES-01 a RES-04, D102).
## Campo de pruebas sin fuego autónomo; la respuesta propia solo se enciende (con la IA de
## cobertura y los rojos muertos) en RES-01 a RES-04.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const TREAT_TICKS: int = 240
## Herido al descubierto frente a una amenaza al norte; CV-221 lo taparía a 5 m (sonda).
const OPEN_VICTIM: Vector3 = Vector3(0, 0, -19)
const NORTH_THREAT: Vector3 = Vector3(0, 0, 19)

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	await _open(false)
	_check_radius()
	_check_unusable_cover()
	_check_in_place()
	_check_drag_too_slow()
	await _h.close_lab()

	await _open(false)
	await _check_treatment()
	await _check_supplies()
	await _h.close_lab()

	await _open(false)
	await _check_single_claim()
	await _check_strictly_before()
	await _check_worsens_during_treatment()
	await _h.close_lab()

	await _open(false)
	await _check_stabilized_treatment()
	await _h.close_lab()

	await _open(true)
	await _check_autonomous_treatment()
	await _h.close_lab()

	await _open(true)
	await _check_chain_limit()
	await _h.close_lab()

	await _open(true)
	await _check_rescuer_stands()
	await _h.close_lab()
	await _h.dispose()


func _open(responder: bool) -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = responder
	_lab.contact_search.enabled = false
	_messages.clear()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	if responder:
		for unit in _lab.hostile_units:
			_hit(unit, 100.0, "body", "test_fatal")


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _hit(unit: Soldier, amount: float, zone: String = "body", damage_type: String = "bullet") -> void:
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), damage_type, amount, _lab.clock.tick)
	event.hit_zone = zone
	_lab.damage.apply(event)


## D138: el herido se atiende en el sitio solo si ya está bien cubierto: se le pone tendido en
## el puesto de cobertura más cercano antes de herirlo, y al rescatista al lado, a lo largo de la
## cara (también tapado).
func _beside(rescuer: Soldier, victim: Soldier) -> void:
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(victim.global_position, 30.0, victim.global_position):
		if post == null or GroundMath.flat_distance(candidate.position, victim.global_position) \
				< GroundMath.flat_distance(post.position, victim.global_position):
			post = candidate
	if post != null:
		victim.global_position = post.position
	var along := Vector3.UP.cross(GroundMath.flat(post.normal).normalized()) if post != null else Vector3.RIGHT
	rescuer.global_position = victim.global_position + along * 1.0


## D138: el rescatista puede arrastrarlo antes a cubierto (si sabe de una amenaza de la que el
## puesto no lo tapa del todo): espera a que empiece el tratamiento, como mucho `max_ticks`.
func _until_treating(victim: Soldier, max_ticks: int = 20 * TICKS) -> void:
	for i in max_ticks:
		if victim.health.is_treatment_active():
			return
		await tree.physics_frame


func _aid(kind: Command.Kind, rescuer: Soldier, victim: Soldier) -> CommandResult:
	var ids: Array[String] = [rescuer.entity_id]
	return _lab.dispatcher.submit(_h.command(kind, ids, victim.global_position, victim.entity_id, rescuer.faction_id))


func _stop(unit: Soldier) -> void:
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ids, Vector3.ZERO, "", unit.faction_id))


func _wait_until(tick: int) -> void:
	while _lab.clock.tick < tick:
		await tree.physics_frame


func _threats(position: Vector3) -> Array[ThreatRecord]:
	var threat := ThreatRecord.new()
	threat.last_position = position
	var threats: Array[ThreatRecord] = [threat]
	return threats


func _plan(candidates: Array[CoverCandidate], victim: Vector3, threats: Array[ThreatRecord], seconds: float) -> RescuePlanner.Plan:
	return RescuePlanner.plan(_lab.get_world_3d().direct_space_state, _lab.navigation_region.get_navigation_map(),
		_lab.pair_map, candidates, _lab.cover, victim, threats, seconds, "test")


func _candidate(candidate_id: String, position: Vector3) -> CoverCandidate:
	var candidate := CoverCandidate.new()
	candidate.candidate_id = candidate_id
	candidate.position = position
	return candidate


# --- MED-06: radio de 50 m inclusive ----------------------------------------------------------

func _check_radius() -> void:
	var candidates: Array[CoverCandidate] = [
		_candidate("R-49.9", OPEN_VICTIM + Vector3(49.9, 0, 0)),
		_candidate("R-50.0", OPEN_VICTIM + Vector3(-50.0, 0, 0)),
		_candidate("R-50.1", OPEN_VICTIM + Vector3(0, 0, -50.1)),
	]
	var plan := _plan(candidates, OPEN_VICTIM, _threats(NORTH_THREAT), 26.0)
	check(plan.rejections.get("R-49.9", "") != RescuePlanner.OUT_OF_RADIUS and plan.rejections.get("R-50.0", "") != RescuePlanner.OUT_OF_RADIUS,
		"MED-06: a 49,9 y 50 m entran en la búsqueda (%s / %s)" % [plan.rejections.get("R-49.9", ""), plan.rejections.get("R-50.0", "")])
	check(plan.rejections.get("R-50.1", "") == RescuePlanner.OUT_OF_RADIUS, "MED-06: a 50,1 m queda fuera («%s»)" % plan.rejections.get("R-50.1", ""))


# --- MED-07: inaccesible o en otra planta ------------------------------------------------------

func _check_unusable_cover() -> void:
	var candidates: Array[CoverCandidate] = [
		_candidate("DENTRO-PARED", Vector3(0, 0, -25)),
		_candidate("PLANTA-ALTA", OPEN_VICTIM + Vector3(4, 3, 0)),
	]
	var plan := _plan(candidates, OPEN_VICTIM, _threats(NORTH_THREAT), 26.0)
	check(plan.rejections.get("DENTRO-PARED", "") == RescuePlanner.UNREACHABLE, "MED-07: dentro de la pared alta: «%s»" % plan.rejections.get("DENTRO-PARED", ""))
	check(plan.rejections.get("PLANTA-ALTA", "") == RescuePlanner.OTHER_FLOOR, "MED-07: 3 m más alta: «%s»" % plan.rejections.get("PLANTA-ALTA", ""))
	check(plan.in_place and plan.reason == "sin cobertura útil a 50 m", "MED-07: sin otra, en el sitio con motivo («%s»)" % plan.describe())


# --- MED-08: sin amenazas, ya protegido, sin coberturas; y la elección --------------------------

func _check_in_place() -> void:
	var all := _lab.cover.candidates_near(OPEN_VICTIM, RescuePlanner.RADIUS, OPEN_VICTIM)
	var none: Array[ThreatRecord] = []
	var plan := _plan(all, OPEN_VICTIM, none, 26.0)
	# D138: sin amenazas conocidas también se lleva a cubierto, de un enemigo supuesto delante de cada cobertura.
	check(not plan.in_place and plan.assumed and plan.protection >= RescuePlanner.WELL_COVERED,
		"MED-08: sin amenazas conocidas, a una cobertura que lo tapa del todo: %s" % plan.describe())
	var post := _lab.cover.get_candidate(plan.candidate_id)
	plan = _plan(all, post.position, none, 26.0)
	check(plan.in_place and plan.reason.begins_with("ya está bien cubierto tras"),
		"MED-08: sin amenazas, ya tendido tras una cobertura, en el sitio («%s»)" % plan.reason)
	plan = _plan(all, Vector3(-15, 0, -19), _threats(Vector3(15, 0, 19)), 26.0)
	check(plan.in_place and plan.reason.begins_with("ya está bien cubierto"), "MED-08: ya tapado del todo, en el sitio («%s»)" % plan.reason)
	var empty: Array[CoverCandidate] = []
	plan = _plan(empty, OPEN_VICTIM, _threats(NORTH_THREAT), 26.0)
	check(plan.in_place and plan.reason == "sin coberturas a 50 m", "MED-08: sin coberturas, en el sitio («%s»)" % plan.reason)
	plan = _plan(all, OPEN_VICTIM, _threats(NORTH_THREAT), 26.0)
	# D109: al descubierto se lo lleva siempre a una cobertura que lo tapa, aunque la ruta quede vista.
	check(not plan.in_place and plan.protection >= RescuePlanner.PROTECTED and plan.protection_here < RescuePlanner.PROTECTED
			and GroundMath.flat_distance(plan.destination, OPEN_VICTIM) <= RescuePlanner.RADIUS,
		"MED-08: al descubierto, elige una cobertura que lo tapa: %s" % plan.describe())


# --- MED-13: el arrastre agotaría el sangrado ---------------------------------------------------

func _check_drag_too_slow() -> void:
	var plan := _plan(_lab.cover.candidates_near(OPEN_VICTIM, RescuePlanner.RADIUS, OPEN_VICTIM), OPEN_VICTIM, _threats(NORTH_THREAT), 10.0)
	check(plan.in_place and plan.reason == RescuePlanner.TOO_SLOW, "MED-13: con 10 s, trata en el sitio («%s»)" % plan.describe())


# --- Tratamiento completo ----------------------------------------------------------------------

func _check_treatment() -> void:
	var rescuer := _unit("A-SOL-01")
	var victim := _unit("A-SOL-02")
	_beside(rescuer, victim)
	_hit(victim, 100.0)
	var crit := _aid(Command.Kind.CPR, rescuer, victim)
	check(crit.reason_by_actor.get(rescuer.entity_id, "") == "no está en estado crítico", "TRT-01: al abatido no se le hace RCP")
	var result := _aid(Command.Kind.TREAT, rescuer, victim)
	check(result.accepted_actor_ids == [rescuer.entity_id], "TRT-01: TREAT aceptado (%s)" % [result.reason_by_actor])
	await _h.wait_physics(2)
	var end := victim.health.treatment_end_tick
	check(victim.health.is_treatment_active() and victim.health.describe().begins_with("abatido, en tratamiento")
			and _lab.care.describe(rescuer.entity_id).begins_with("tratando a A-SOL-02"),
		"TRT-01: en tratamiento («%s» / «%s»)" % [victim.health.describe(), _lab.care.describe(rescuer.entity_id)])
	check(rescuer.supplies.available() == 0 and rescuer.supplies.charges == 1, "TRT-01: la carga está reservada, no gastada")
	var stabilized_tick := -1
	while stabilized_tick < 0 and _lab.clock.tick < end + 10:
		await tree.physics_frame
		if victim.health.state == HealthComponent.State.WOUNDED_MOBILE:
			stabilized_tick = _lab.clock.tick
	check(stabilized_tick == end and victim.is_capable() and victim.health.seconds_left() < 0.0
			and victim.health.current == HealthComponent.RECOVERED_HEALTH and victim.collision_layer != 0,
		"REC-01: se levanta herido en %d (fin %d), sin plazo, con %.0f de salud y colisión" % [stabilized_tick, end, victim.health.current])
	var ids: Array[String] = [victim.entity_id]
	var walk := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, victim.global_position + Vector3(4, 0, 0)))
	await _h.wait_physics(20)
	check(walk.accepted_actor_ids == ids and victim.locomotion.is_moving
			and GroundMath.flat(victim.velocity).length() <= Locomotion.MOVE_SPEED * HealthComponent.WOUNDED_SPEED_FACTOR + 0.05,
		"REC-01: acepta MOVE y anda más lento (%.2f m/s)" % GroundMath.flat(victim.velocity).length())
	_stop(victim)
	check(rescuer.supplies.charges == 0 and rescuer.supplies.consumed.size() == 1 and victim.supplies.charges == 1,
		"TRT-01: gasta una carga del rescatista (%s); la del herido, intacta" % [rescuer.supplies.consumed])
	check(_messages.has("[CMD] %s TREAT terminado: 1 terminaron" % result.command_id)
			and _messages.any(func(text: String) -> bool: return text.begins_with("[MED] A-SOL-02 tratado por A-SOL-01: se levanta herido (botiquín de A-SOL-01")),
		"TRT-01: registro de la orden y de que se levanta")
	check(_messages.any(func(text: String) -> bool: return text.begins_with("[MED] A-SOL-01 empieza a tratar a A-SOL-02") and text.contains("destino: en el sitio")),
		"TRT-01: el registro dice dónde se trata")


# --- MED-14: sin botiquín; cancelar y repetir --------------------------------------------------

func _check_supplies() -> void:
	var rescuer := _unit("A-SOL-03")
	var victim := _unit("A-SOL-04")
	_beside(rescuer, victim)
	_hit(victim, 100.0)
	rescuer.supplies.charges = 0
	victim.supplies.charges = 0
	var none := _aid(Command.Kind.TREAT, rescuer, victim)
	check(none.reason_by_actor.get(rescuer.entity_id, "") == CasualtyCare.NO_SUPPLIES, "MED-14: sin botiquín se rechaza («%s»)" % none.reason_by_actor.get(rescuer.entity_id, ""))
	victim.supplies.charges = 1
	_aid(Command.Kind.TREAT, rescuer, victim)
	await _until_treating(victim)
	check(victim.health.is_treatment_active() and victim.supplies.available() == 0, "MED-14: usa el botiquín del herido")
	_stop(rescuer)
	check(victim.health.state == HealthComponent.State.DOWNED and not victim.health.is_treatment_active()
			and victim.health.current == 0.0 and victim.supplies.available() == 1 and victim.supplies.consumed.is_empty(),
		"MED-14: cancelado, no cura nada y la carga vuelve")
	var again := _aid(Command.Kind.TREAT, rescuer, victim)
	check(again.accepted_actor_ids == [rescuer.entity_id], "MED-14: se puede repetir (%s)" % [again.reason_by_actor])
	await _until_treating(victim)
	await _h.wait_physics(TREAT_TICKS + 5)
	check(victim.health.state == HealthComponent.State.WOUNDED_MOBILE and victim.supplies.consumed.size() == 1 and victim.supplies.charges == 0
			and rescuer.supplies.consumed.is_empty(),
		"MED-14: al repetir, se levanta con una sola carga gastada (%s)" % [victim.supplies.consumed])


# --- MED-09: dos ayudantes a la vez ------------------------------------------------------------

func _check_single_claim() -> void:
	var victim := _unit("A-SOL-02")
	var first := _unit("A-SOL-01")
	var second := _unit("A-SOL-03")
	_beside(first, victim)
	second.global_position = victim.global_position + Vector3(-1.0, 0.0, 0.0)
	_hit(victim, 100.0)
	var a := _aid(Command.Kind.TREAT, first, victim)
	var b := _aid(Command.Kind.TREAT, second, victim)
	check(a.accepted_actor_ids == [first.entity_id] and b.reason_by_actor.get(second.entity_id, "") == "ya lo atiende A-SOL-01",
		"MED-09: una sola reserva; el segundo, «%s»" % b.reason_by_actor.get(second.entity_id, ""))
	var ids: Array[String] = [second.entity_id, first.entity_id]
	var both := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, victim.global_position, victim.entity_id))
	check(both.accepted_actor_ids == [first.entity_id] and both.reason_by_actor.get(second.entity_id, "") == "ya lo atiende A-SOL-01",
		"MED-09: con los dos en la misma orden, va uno («%s»)" % both.reason_by_actor.get(second.entity_id, ""))
	await _h.wait_physics(TREAT_TICKS + 10)
	var consumed := 0
	for unit in _lab.units:
		consumed += unit.supplies.consumed.size()
	check(victim.health.state == HealthComponent.State.WOUNDED_MOBILE and consumed == 1, "MED-09: un solo consumo (%d)" % consumed)


# --- MED-15: estrictamente antes del sangrado ---------------------------------------------------

func _check_strictly_before() -> void:
	var victim := _unit("B-SOL-01")
	var other := _unit("B-SOL-02")
	_hit(victim, 100.0)
	_hit(other, 100.0)
	var deadline := victim.health.bleed_deadline_tick
	_lab.clock.process_mode = Node.PROCESS_MODE_DISABLED
	_lab.clock.tick = deadline - TREAT_TICKS
	var exact := victim.health.start_treatment("test")
	_lab.clock.tick = deadline - TREAT_TICKS - 1
	var early := other.health.start_treatment("test")
	check(exact == "no da tiempo a tratarlo antes de que se desangre" and early.is_empty(),
		"MED-15: acabaría justo en el sangrado: «%s»; un tick antes, empieza" % exact)
	_lab.clock.tick = deadline - 1
	check(other.health.complete_treatment() and other.health.state == HealthComponent.State.WOUNDED_MOBILE,
		"MED-15: acaba en sangrado − 1 y se levanta")
	_lab.clock.tick = deadline
	await _h.wait_physics(2)
	check(victim.is_dead() and victim.health.death_cause == "se desangró", "MED-15: el que no empezó se desangra en el límite")
	_lab.clock.process_mode = Node.PROCESS_MODE_INHERIT


## Un daño nuevo durante el tratamiento lo pasa a crítico: el tratamiento se pierde sin gastar
## la carga y el mismo rescatista pasa a la RCP.
func _check_worsens_during_treatment() -> void:
	var rescuer := _unit("B-SOL-04")
	var victim := _unit("B-SOL-03")
	_beside(rescuer, victim)
	_hit(victim, 100.0)
	_aid(Command.Kind.TREAT, rescuer, victim)
	await _until_treating(victim)
	check(victim.health.is_treatment_active(), "MED-15: en tratamiento")
	_hit(victim, 10.0)
	check(victim.health.state == HealthComponent.State.CRITICAL and not victim.health.is_treatment_active()
			and rescuer.supplies.available() == 1 and rescuer.supplies.consumed.is_empty(),
		"MED-15: daño durante el tratamiento: crítico, tratamiento perdido, carga liberada")
	check(_lab.care.rescuer_of(victim.entity_id) == rescuer.entity_id, "MED-15: el mismo rescatista sigue con él")
	await _h.wait_physics(5)
	check(victim.health.is_cpr_active() and victim.health.cpr_rescuer_id == rescuer.entity_id, "MED-15: y pasa a la RCP")
	await _h.wait_physics(HealthComponent.CPR_SECONDS * TICKS + 5)
	check(victim.health.state == HealthComponent.State.STABILIZED and rescuer.supplies.consumed.is_empty(),
		"MED-15: la RCP lo estabiliza sin gastar botiquín")
	# REC-02 (D104): con botiquín, la misma orden sigue con el tratamiento y lo levanta.
	check(_lab.care.rescuer_of(victim.entity_id) == rescuer.entity_id
			and _messages.has("[MED] B-SOL-03 estabilizado por B-SOL-04 (RCP); sigue con el tratamiento"),
		"REC-02: tras la RCP, el mismo rescatista sigue con el tratamiento")
	await _until_treating(victim)
	await _h.wait_physics(TREAT_TICKS + 10)
	check(victim.health.state == HealthComponent.State.WOUNDED_MOBILE and rescuer.supplies.consumed.size() == 1
			and _lab.care.rescuer_of(victim.entity_id).is_empty(),
		"REC-02: y se levanta herido con una carga gastada («%s»)" % victim.health.describe())


## REC-03 y REC-04 (D104): reanimado sin botiquines, queda estabilizado en el suelo; otro con
## botiquín lo trata y se levanta. Un disparo durante ese tratamiento lo deja abatido otra vez,
## sin gastar la carga, y el mismo rescatista empieza de nuevo.
func _check_stabilized_treatment() -> void:
	var rescuer := _unit("A-SOL-03")
	var victim := _unit("A-SOL-04")
	_beside(rescuer, victim)
	rescuer.supplies.charges = 0
	victim.supplies.charges = 0
	# JUG-053 (D237): la bala en la cabeza mata; para dejarlo crítico, 30 de daño de más en el cuerpo
	# (`critical_overkill`, la otra regla del crítico). Lo que se mide después no cambia.
	_hit(victim, 130.0, "body")
	_aid(Command.Kind.CPR, rescuer, victim)
	# D113: antes de empezar va de rodillas junto al pecho (menos de 1 s).
	await _h.wait_physics(roundi((HealthComponent.CPR_SECONDS + 1.0) * TICKS))
	check(victim.health.state == HealthComponent.State.STABILIZED and not victim.is_capable()
			and _lab.care.rescuer_of(victim.entity_id).is_empty() and victim.collision_layer == 0,
		"REC-03: sin botiquines queda estabilizado en el suelo («%s»)" % victim.health.describe())
	var medic := _unit("A-SOL-01")
	medic.supplies.charges = 1
	medic.global_position = victim.global_position + Vector3(-1.0, 0.0, 0.0)
	await _h.wait_physics(2)
	var result := _aid(Command.Kind.TREAT, medic, victim)
	check(result.accepted_actor_ids == [medic.entity_id], "REC-03: TREAT al estabilizado aceptado (%s)" % [result.reason_by_actor])
	await _until_treating(victim)
	check(victim.health.is_treatment_active() and victim.health.describe().begins_with("estabilizado, en tratamiento"),
		"REC-03: en tratamiento («%s»)" % victim.health.describe())
	_hit(victim, 10.0)
	check(victim.health.state == HealthComponent.State.DOWNED and not victim.health.is_treatment_active()
			and medic.supplies.available() == 1 and medic.supplies.consumed.is_empty(),
		"REC-04: un disparo lo deja abatido otra vez; tratamiento perdido y carga libre («%s»)" % victim.health.describe())
	await _until_treating(victim)
	await _h.wait_physics(TREAT_TICKS + 20)
	check(victim.health.state == HealthComponent.State.WOUNDED_MOBILE and medic.supplies.consumed.size() == 1,
		"REC-04: el mismo rescatista empieza de nuevo y lo levanta («%s»)" % victim.health.describe())


# --- RES-01 a RES-03: respuesta propia al abatido ------------------------------------------------

func _check_autonomous_treatment() -> void:
	var victim := _unit("A-SOL-02")
	var near := _unit("A-SOL-01")
	_hit(victim, 100.0)
	check(_lab.care.knows_of(near, victim), "RES-01: el compañero a 4 m sabe de la caída")
	check(_lab.care.knows_casualty_near(near), "RES-03: y no avanzará hacia el contacto mientras siga sin estabilizar")
	await _h.wait_physics(3)
	check(_lab.care.rescuer_of(victim.entity_id) == near.entity_id, "RES-01: va el más rápido, A-SOL-01 («%s»)" % _lab.care.rescuer_of(victim.entity_id))
	# D138: primero lo lleva a cubierto.
	await _until_treating(victim, 25 * TICKS)
	await _h.wait_physics(TREAT_TICKS + 10)
	check(victim.health.state == HealthComponent.State.WOUNDED_MOBILE, "RES-01: lo trata y se levanta («%s»)" % victim.health.describe())
	check(not _lab.care.knows_casualty_near(near), "RES-03: tratado, ya no lo retiene")
	# Suprimido (sin inmovilizar) también va: la supresión en combate es lo normal. D121: es la
	# política IMMEDIATE; en prudente (la de por defecto) el suprimido no va (test_squads RP-02).
	_lab.squads.set_rescue_policy_all(Squad.RescuePolicy.IMMEDIATE)
	var other := _unit("A-SOL-04")
	var helper := _unit("A-SOL-03")
	helper.suppression.value = 0.5
	helper.suppression.level = SuppressionState.Level.SUPPRESSED
	_hit(other, 100.0)
	await _h.wait_physics(2)
	check(_lab.care.rescuer_of(other.entity_id) == helper.entity_id, "RES-02: suprimido sin inmovilizar, va igual («%s»)" % _lab.care.rescuer_of(other.entity_id))


# --- RES-04: sin cadenas de rescatistas -------------------------------------------------------------

func _check_chain_limit() -> void:
	var victim := _unit("A-SOL-02")
	_hit(victim, 100.0)
	await _h.wait_physics(3)
	var first := _lab.care.rescuer_of(victim.entity_id)
	check(not first.is_empty(), "RES-04: va un primer rescatista (%s)" % first)
	_hit(_unit(first), 100.0)
	await _h.wait_physics(5)
	check(_lab.care.rescuer_of(victim.entity_id).is_empty(), "RES-04: tras caer el primero, el siguiente espera")
	await _h.wait_physics(int(CasualtyCare.RETRY_SECONDS * TICKS) + 5)
	var second := _lab.care.rescuer_of(victim.entity_id)
	check(not second.is_empty() and second != first, "RES-04: a los 3 s va otro (%s)" % second)
	_hit(_unit(second), 100.0)
	await _h.wait_physics(int(CasualtyCare.RETRY_SECONDS * TICKS) + 30)
	check(_lab.care.rescuer_of(victim.entity_id).is_empty()
			and _messages.has("[MED] se abandona el rescate de A-SOL-02: 2 rescatistas abatidos"),
		"RES-04: con dos rescatistas abatidos se abandona, con motivo")


# --- RES-05: el rescatista agachado se levanta al echar a correr --------------------------------

## CasualtyCare corre después de los soldados: si mandaba correr a uno agachado, quedaba un tick
## moviéndose agachado (lo encontraron las pruebas de 10 minutos). Se mira al empezar cada tick.
func _check_rescuer_stands() -> void:
	_lab.postures.enabled = false
	for unit in _lab.player_units:
		unit.posture.request(Posture.Stance.CROUCHED)
	await _h.wait_physics(30)
	var helper := _unit("A-SOL-01")
	check(helper.posture.is_crouched(), "RES-05: el compañero está agachado")
	_hit(_unit("A-SOL-02"), 100.0)
	var crouched_moving: Array[String] = []
	for i in 3 * TICKS:
		await tree.physics_frame
		for unit in _lab.player_units:
			if unit.is_capable() and unit.locomotion.is_moving and not unit.locomotion.held and unit.posture.is_crouched():
				crouched_moving.append("%s@%d" % [unit.entity_id, _lab.clock.tick])
	check(not _lab.care.rescuer_of("A-SOL-02").is_empty(), "RES-05: va un rescatista (%s)" % _lab.care.rescuer_of("A-SOL-02"))
	check(crouched_moving.is_empty(), "RES-05: nadie se mueve agachado %s" % [crouched_moving])

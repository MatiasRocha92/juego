extends TestSuite

## RTS-010 (M4-B): RCP con ventana de inicio (5 s en RTS-010; 20 s desde D109) y cancelación (MED-03 a MED-05, MED-15,
## CPR-01 a CPR-03, D101). Campo de pruebas sin fuego autónomo; la respuesta propia solo se
## enciende (con la IA de cobertura) en CPR-02 y CPR-03. Los daños se aplican a mano.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const CPR_TICKS: int = int(HealthComponent.CPR_SECONDS * 60.0)
## ART6-03: preparación del tendido boca abajo (frente del pecho por debajo de PRONE_FRONT), con
## el cuerpo quieto (por debajo de SETTLE_SPEED durante SETTLE_STILL_FRAMES, como mucho SETTLE_FRAMES).
const PRONE_ATTEMPTS: int = 3
const PRONE_FRONT: float = -0.7
const SETTLE_FRAMES: int = 240
const SETTLE_STILL_FRAMES: int = 10
const SETTLE_SPEED: float = 0.05

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []
## entity_id → ticks en que pasó a STABILIZED.
var _stabilized_ticks: Dictionary = {}


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	await _open(false)
	await _check_start_window()
	await _h.close_lab()

	await _open(false)
	await _check_finishes_after_deadline()
	await _h.close_lab()

	await _open(false)
	await _check_cancel_before_deadline()
	await _check_cancel_after_deadline()
	await _h.close_lab()

	await _open(false)
	await _check_rescuer_down()
	await _check_damage_during_cpr()
	await _h.close_lab()

	await _open(false)
	await _check_player_rejections()
	await _h.close_lab()

	await _open(false)
	await _check_hands_on_chest()
	await _h.close_lab()

	await _open(false)
	await _check_rolls_prone()
	await _h.close_lab()

	await _open(true)
	await _check_autonomous_response()
	await _check_nobody_in_time()
	await _h.close_lab()
	await _h.dispose()


## `responder`: con la IA de cobertura encendida (y con ella la respuesta propia) y los
## rojos muertos, para que nadie tenga amenazas.
func _open(responder: bool) -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = responder
	# Habían visto a los rojos antes de matarlos: sin esto, avanzarían hacia el contacto.
	_lab.contact_search.enabled = false
	_messages.clear()
	_stabilized_ticks.clear()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))
	# Sin botiquines: la RCP termina en el estabilizado, sin el tratamiento que la seguiría (D104;
	# eso lo prueba test_treatment).
	for unit in _lab.units:
		unit.supplies.charges = 0
	for unit in _lab.units:
		unit.health.state_changed.connect(func(state: HealthComponent.State) -> void:
			if state == HealthComponent.State.STABILIZED:
				(_stabilized_ticks.get_or_add(unit.entity_id, []) as Array).append(_lab.clock.tick))
	if responder:
		for unit in _lab.hostile_units:
			_hit(unit, 100.0, "body", "test_fatal")


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _hit(unit: Soldier, amount: float, zone: String = "body", damage_type: String = "bullet") -> void:
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), damage_type, amount, _lab.clock.tick)
	event.hit_zone = zone
	_lab.damage.apply(event)


## Con el perfil de prueba de 5 s (D109: el de bala da 20 s); las distancias de estas pruebas
## están pensadas para esa ventana.
func _critical(unit: Soldier) -> int:
	_hit(unit, 100.0, "head", "test_short_critical")
	return unit.health.critical_deadline_tick


## Pone a `rescuer` de rodillas junto al pecho de `victim` (D113): empieza sin moverse.
func _beside(rescuer: Soldier, victim: Soldier) -> void:
	var across := victim.get_facing().cross(Vector3.UP).normalized()
	rescuer.global_position = CasualtyCare.chest_point(victim) + across * CasualtyCare.CPR_HAND_REACH


func _cpr(rescuer: Soldier, victim: Soldier) -> CommandResult:
	var ids: Array[String] = [rescuer.entity_id]
	return _lab.dispatcher.submit(_h.command(Command.Kind.CPR, ids, victim.global_position, victim.entity_id, rescuer.faction_id))


func _stop(unit: Soldier) -> void:
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ids, Vector3.ZERO, "", unit.faction_id))


## Espera hasta que el reloj marque `tick` (el código siguiente corre antes que los nodos
## de ese tick: lo que se ordene ahora se aplica en `tick + 1`).
func _wait_until(tick: int) -> void:
	while _lab.clock.tick < tick:
		await tree.physics_frame


# --- MED-03: inicio a límite − 1, exacto y + 1 -------------------------------------------------

func _check_start_window() -> void:
	var early := _unit("A-SOL-01")
	var exact := _unit("A-SOL-02")
	var late := _unit("A-SOL-03")
	var deadline := _critical(early)
	_critical(exact)
	_critical(late)
	check(exact.health.critical_deadline_tick == deadline and late.health.critical_deadline_tick == deadline,
		"MED-03: los tres críticos comparten el límite %d" % deadline)
	# Reloj parado y puesto a mano: los tres intentos, en el mismo frame y sin que venza nada.
	_lab.clock.process_mode = Node.PROCESS_MODE_DISABLED
	_lab.clock.tick = deadline - 1
	var early_result := early.health.start_cpr("test")
	_lab.clock.tick = deadline
	var exact_result := exact.health.start_cpr("test")
	_lab.clock.tick = deadline + 1
	var late_result := late.health.start_cpr("test")
	check(early_result.is_empty() and early.health.is_cpr_active() and early.health.cpr_end_tick == deadline - 1 + CPR_TICKS,
		"MED-03: en límite − 1 la RCP empieza y acaba en %d" % early.health.cpr_end_tick)
	check(exact_result == HealthComponent.TOO_LATE and late_result == HealthComponent.TOO_LATE,
		"MED-03: en el límite y en + 1, «%s» / «%s»" % [exact_result, late_result])
	check(not exact.health.is_cpr_active() and not late.health.is_cpr_active() and exact.health.cpr_attempt_used == false,
		"MED-03: un inicio rechazado no gasta el intento")
	await _h.wait_physics(2)
	check(exact.is_dead() and late.is_dead() and not early.is_dead(),
		"MED-03: los dos tardíos mueren; el que empezó a tiempo sigue en RCP (%s)" % early.health.describe())
	check(early.health.describe().begins_with("crítico, en RCP"), "MED-03: ficha «%s»" % early.health.describe())
	early.health.cancel_cpr("prueba")
	check(early.is_dead() and early.health.death_cause.contains("RCP interrumpida"),
		"MED-03: cancelada tras el límite, muere en el acto («%s»)" % early.health.death_cause)
	_lab.clock.process_mode = Node.PROCESS_MODE_INHERIT


# --- MED-04: empieza válida a 10 ticks del límite y acaba después ------------------------------

func _check_finishes_after_deadline() -> void:
	var rescuer := _unit("A-SOL-01")
	var victim := _unit("A-SOL-02")
	_beside(rescuer, victim)
	var deadline := _critical(victim)
	await _wait_until(deadline - 11)
	var result := _cpr(rescuer, victim)
	check(result.accepted_actor_ids == [rescuer.entity_id], "MED-04: CPR aceptada a 11 ticks del límite (%s)" % [result.reason_by_actor])
	await _h.wait_physics(2)
	var started := victim.health.cpr_started_tick
	check(started >= 0 and started < deadline and victim.health.cpr_end_tick == started + CPR_TICKS,
		"MED-04: empieza en %d, antes del límite %d, y acaba en %d" % [started, deadline, victim.health.cpr_end_tick])
	check(_lab.care.is_caring(rescuer.entity_id) and rescuer.has_active_order() and _lab.dispatcher.has_player_order(rescuer.entity_id),
		"MED-04: el rescatista cuenta como ocupado con una orden")
	check(Hud.describe(rescuer, null, null, null, null, null, null, null, _lab.care).contains("haciendo RCP a A-SOL-02"),
		"MED-04: ficha del rescatista «%s»" % _lab.care.describe(rescuer.entity_id))
	await _h.wait_physics(int(Posture.TRANSITION_SECONDS * TICKS) + 2)
	check(rescuer.posture.is_crouched() and not rescuer.locomotion.is_moving, "MED-04: el rescatista hace la RCP agachado y quieto")
	await _wait_until(deadline + 1)
	check(victim.health.state == HealthComponent.State.CRITICAL, "MED-04: pasado el límite sigue crítico, en RCP")
	await _wait_until(started + CPR_TICKS + 30)
	var ticks: Array = _stabilized_ticks.get(victim.entity_id, [])
	check(ticks == [started + CPR_TICKS], "MED-04: se estabiliza una sola vez, en %s (esperado %d)" % [ticks, started + CPR_TICKS])
	check(victim.health.state == HealthComponent.State.STABILIZED and victim.health.seconds_left() < 0.0 and not victim.is_capable(),
		"MED-04: estabilizado, sin plazo y fuera de combate («%s»)" % victim.health.describe())
	check(not _lab.care.is_caring(rescuer.entity_id) and _lab.care.rescuer_of(victim.entity_id).is_empty() and not rescuer.has_active_order(),
		"MED-04: la reserva se libera y el rescatista queda libre")
	check(_messages.has("[CMD] %s CPR terminado: 1 terminaron" % result.command_id) and _messages.has("[MED] A-SOL-02 estabilizado por A-SOL-01 (RCP)"),
		"MED-04: registro de la orden y de la estabilización")
	var marker := victim.find_child("HealthMarker", true, false) as MeshInstance3D
	check(marker != null and marker.visible, "MED-04: indicador del estabilizado")
	check(_lab.care.stabilized_count == 1 and _lab.care.cpr_started_count == 1, "MED-04: una RCP, un estabilizado")


# --- MED-05a: cancelada antes del límite -------------------------------------------------------

func _check_cancel_before_deadline() -> void:
	var rescuer := _unit("A-SOL-01")
	var victim := _unit("A-SOL-02")
	_beside(rescuer, victim)
	var deadline := _critical(victim)
	var result := _cpr(rescuer, victim)
	await _h.wait_physics(60)
	check(victim.health.is_cpr_active(), "MED-05a: RCP en curso")
	_stop(rescuer)
	check(not victim.health.is_cpr_active() and victim.health.state == HealthComponent.State.CRITICAL and victim.health.cpr_attempt_used,
		"MED-05a: STOP antes del límite: sigue crítico, intento gastado")
	check(_lab.care.rescuer_of(victim.entity_id).is_empty() and not rescuer.has_active_order(),
		"MED-05a: la reserva se libera")
	check(_messages.has("[CMD] %s CPR terminado: 1 canceladas (A-SOL-01)" % result.command_id),
		"MED-05a: la orden se cierra cancelada")
	var again := _cpr(rescuer, victim)
	check(again.reason_by_actor.get(rescuer.entity_id, "") == "ya se intentó la RCP en este episodio",
		"MED-05a: un segundo intento se rechaza («%s»)" % again.reason_by_actor.get(rescuer.entity_id, ""))
	var dead_tick := -1
	while dead_tick < 0 and _lab.clock.tick < deadline + 10:
		await tree.physics_frame
		if victim.is_dead():
			dead_tick = _lab.clock.tick
	check(dead_tick == deadline and not _stabilized_ticks.has(victim.entity_id),
		"MED-05a: muere en el límite original (%d, límite %d) sin estabilizarse" % [dead_tick, deadline])


# --- MED-05b: cancelada después del límite -----------------------------------------------------

func _check_cancel_after_deadline() -> void:
	var rescuer := _unit("A-SOL-03")
	var victim := _unit("A-SOL-04")
	_beside(rescuer, victim)
	var deadline := _critical(victim)
	await _wait_until(deadline - 11)
	_cpr(rescuer, victim)
	await _wait_until(deadline + 30)
	check(victim.health.is_cpr_active(), "MED-05b: 30 ticks pasado el límite sigue en RCP")
	var stop_tick := _lab.clock.tick
	_stop(rescuer)
	check(victim.is_dead() and _lab.clock.tick == stop_tick and victim.health.death_cause.contains("RCP interrumpida"),
		"MED-05b: STOP tras el límite: muere en el mismo tick («%s»)" % victim.health.death_cause)
	await _h.wait_physics(CPR_TICKS)
	check(victim.is_dead() and not _stabilized_ticks.has(victim.entity_id), "MED-05b: nunca se estabiliza ni revive")


# --- MED-05c: rescatista abatido durante la RCP ------------------------------------------------

func _check_rescuer_down() -> void:
	var rescuer := _unit("A-SOL-01")
	var victim := _unit("A-SOL-02")
	_beside(rescuer, victim)
	var deadline := _critical(victim)
	var result := _cpr(rescuer, victim)
	await _h.wait_physics(30)
	check(victim.health.is_cpr_active(), "MED-05c: RCP en curso")
	_hit(rescuer, 100.0)
	check(not victim.health.is_cpr_active() and victim.health.state == HealthComponent.State.CRITICAL,
		"MED-05c: rescatista abatido antes del límite: la RCP se cancela y sigue crítico")
	check(not _lab.care.is_caring(rescuer.entity_id) and _lab.care.rescuer_of(victim.entity_id).is_empty() and not rescuer.has_active_order(),
		"MED-05c: se libera la reserva y el abatido no queda con orden")
	check(_messages.has("[CMD] %s CPR terminado: 1 abatidas (A-SOL-01)" % result.command_id)
			and _messages.has("[MED] RCP de A-SOL-01 a A-SOL-02 interrumpida: rescatista abatido"),
		"MED-05c: registro de la interrupción")
	await _wait_until(deadline + 1)
	check(victim.is_dead() and victim.health.death_cause == "no fue reanimado", "MED-05c: muere en el límite original")
	# Después del límite: muere en el acto.
	var rescuer_2 := _unit("A-SOL-03")
	var victim_2 := _unit("A-SOL-04")
	_beside(rescuer_2, victim_2)
	var deadline_2 := _critical(victim_2)
	await _wait_until(deadline_2 - 11)
	_cpr(rescuer_2, victim_2)
	await _wait_until(deadline_2 + 20)
	_hit(rescuer_2, 100.0)
	check(victim_2.is_dead() and victim_2.health.death_cause.contains("rescatista abatido"),
		"MED-05c: rescatista abatido tras el límite: muere en el acto («%s»)" % victim_2.health.death_cause)


# --- MED-15: daño durante la RCP ----------------------------------------------------------------

func _check_damage_during_cpr() -> void:
	var rescuer := _unit("B-SOL-02")
	var victim := _unit("B-SOL-01")
	_beside(rescuer, victim)
	var deadline := _critical(victim)
	_cpr(rescuer, victim)
	await _h.wait_physics(30)
	var started := victim.health.cpr_started_tick
	var episode := victim.health.episode_id
	_hit(victim, 10.0)
	check(victim.health.is_cpr_active() and victim.health.cpr_started_tick == started and victim.health.episode_id == episode
			and victim.health.critical_deadline_tick == deadline,
		"MED-15: daño no fatal durante la RCP: sigue, sin reiniciar plazo ni episodio")
	await _wait_until(started + CPR_TICKS + 2)
	check(victim.health.state == HealthComponent.State.STABILIZED, "MED-15: y estabiliza")
	var rescuer_2 := _unit("B-SOL-04")
	var victim_2 := _unit("B-SOL-03")
	_beside(rescuer_2, victim_2)
	_critical(victim_2)
	_cpr(rescuer_2, victim_2)
	await _h.wait_physics(30)
	_hit(victim_2, 10.0, "body", "test_fatal")
	check(victim_2.is_dead() and not victim_2.health.is_cpr_active() and not _lab.care.is_caring(rescuer_2.entity_id),
		"MED-15: daño fatal durante la RCP: muerto y la RCP se cancela")
	await _h.wait_physics(CPR_TICKS)
	check(victim_2.is_dead() and not _stabilized_ticks.has(victim_2.entity_id), "MED-15: nunca se estabiliza")
	# Un daño nuevo sobre el estabilizado abre otro episodio, con su intento.
	# JUG-053 (D237): la bala en la cabeza mata; para dejarlo crítico, 30 de daño de más en el cuerpo
	# (`critical_overkill`, la otra regla del crítico). Lo que se mide después no cambia.
	_hit(victim, 130.0, "body")
	check(victim.health.state == HealthComponent.State.CRITICAL and victim.health.episode_id != episode
			and not victim.health.cpr_attempt_used,
		"MED-15: estabilizado + daño: episodio nuevo %s con intento libre" % victim.health.episode_id)


# --- CPR-01: rechazos de la orden del jugador --------------------------------------------------

func _check_player_rejections() -> void:
	var victim := _unit("A-SOL-01")
	var near := _unit("A-SOL-02")
	var middle := _unit("A-SOL-03")
	var far := _unit("A-SOL-04")
	var healthy := _cpr(near, middle)
	check(healthy.reason_by_actor.get(near.entity_id, "") == "no está en estado crítico",
		"CPR-01: a un compañero sano se rechaza («%s»)" % healthy.reason_by_actor.get(near.entity_id, ""))
	_critical(victim)
	var enemy := _cpr(_unit("B-SOL-01"), victim)
	check(enemy.reason_by_actor.get("B-SOL-01", "") == "el herido es de otro bando", "CPR-01: un enemigo no lo reanima")
	var too_far := _cpr(far, victim)
	check(too_far.reason_by_actor.get(far.entity_id, "").begins_with("no llega a tiempo"),
		"CPR-01: a 30 m: «%s»" % too_far.reason_by_actor.get(far.entity_id, ""))
	var ids: Array[String] = [middle.entity_id, near.entity_id]
	var both := _lab.dispatcher.submit(_h.command(Command.Kind.CPR, ids, victim.global_position, victim.entity_id))
	check(both.accepted_actor_ids == [near.entity_id] and both.reason_by_actor.get(middle.entity_id, "") == CasualtyCare.SINGLE_RESCUER % near.entity_id,
		"CPR-01: con dos seleccionados va uno («%s»)" % both.reason_by_actor.get(middle.entity_id, ""))
	var taken := _cpr(middle, victim)
	check(taken.reason_by_actor.get(middle.entity_id, "") == "ya lo atiende A-SOL-02", "CPR-01: «%s»" % taken.reason_by_actor.get(middle.entity_id, ""))
	await _h.wait_physics(5)
	check(near.locomotion.is_moving and near.locomotion.is_sprinting() and _lab.care.describe(near.entity_id) == "corriendo a reanimar a A-SOL-01",
		"CPR-01: el aceptado corre hacia él")
	# Una orden del jugador mientras corre lo saca de la RCP y libera la reserva.
	var move_ids: Array[String] = [near.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, move_ids, near.global_position + Vector3(0, 0, 6)))
	check(not _lab.care.is_caring(near.entity_id) and _lab.care.rescuer_of(victim.entity_id).is_empty()
			and _messages.has("[CMD] %s CPR terminado: 1 reemplazadas por otra orden (A-SOL-02)" % both.command_id),
		"CPR-01: otra orden en camino lo reemplaza y libera la reserva")
	check(not victim.health.cpr_attempt_used, "CPR-01: sin haber empezado, el intento sigue libre")
	# Camino del jugador: seleccionar y clic derecho sobre el cuerpo del crítico. A 24 m (D113:
	# la carrera incluye ir hasta el lado del pecho; desde los 26 m del inicio ya no llega).
	middle.global_position = victim.global_position + GroundMath.flat(middle.global_position - victim.global_position).normalized() * 24.0
	var midpoint := (middle.global_position + victim.global_position) * 0.5
	_lab.tactical_camera.position = Vector3(midpoint.x, 0, midpoint.z)
	_lab.tactical_camera.frame_height(50.0)
	await _h.wait_physics(1)
	_lab.selection.select_at(_h.screen_of(middle.get_center()), false)
	check(_lab.selection.selected_ids() == [middle.entity_id], "CPR-01: se selecciona A-SOL-03")
	_h.click(_h.screen_of(victim.global_position), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	# La última orden CPR (después puede ir el fuego de cobertura propio, D104).
	var last: CommandResult = null
	for entry: CommandResult in _lab.dispatcher.history:
		if entry.kind == "CPR":
			last = entry
	check(last.kind == "CPR" and last.accepted_actor_ids == [middle.entity_id] and last.target_entity_id == victim.entity_id,
		"CPR-01: clic derecho sobre el compañero crítico emite CPR aceptada (%s %s)" % [last.kind, last.reason_by_actor])
	await _wait_until(victim.health.critical_deadline_tick + 1)
	check(victim.health.state == HealthComponent.State.CRITICAL and victim.health.is_cpr_active()
			or victim.health.state == HealthComponent.State.STABILIZED,
		"CPR-01: el de 24 m llega a tiempo y empieza («%s»)" % victim.health.describe())
	_lab.selection.clear_selection()


# --- ART6-02: la RCP, sobre el pecho (D113) ---------------------------------------------------

## Llega desde los pies del herido: se arrodilla a un lado del pecho, de cara a él, y las manos
## de la animación quedan sobre el pecho del cuerpo tendido tal como se ve.
func _check_hands_on_chest() -> void:
	var rescuer := _unit("A-SOL-01")
	var victim := _unit("A-SOL-02")
	_critical(victim)
	rescuer.global_position = victim.global_position - victim.get_facing() * 3.0 + Vector3(0.4, 0.0, 0.0)
	await _h.wait_physics(40)
	var result := _cpr(rescuer, victim)
	check(result.accepted_actor_ids == [rescuer.entity_id], "ART6-02: CPR aceptada (%s)" % [result.reason_by_actor])
	for i in 300:
		if victim.health.is_cpr_active():
			break
		await tree.physics_frame
	# Se agacha, se cuelga el fusil a la espalda (D114) y la animación de RCP entra del todo.
	var rescuer_player := rescuer.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	# JUG-050: cayó con ragdoll; al empezar la RCP, el rescatista lo acomoda (con `treat`).
	# JUG-051 (D235): lo acomoda con el cuerpo físico (enderezarlo, darlo vuelta y la pose al
	# final), así que tarda más: se espera hasta 6 s (antes, 3 s) a que empiecen las compresiones.
	# Lo que se mide después no cambia.
	var had_ragdoll := victim.visual().ragdoll() != null
	var saw_arranging := false
	var waited := 0
	for i in 6 * TICKS:
		saw_arranging = saw_arranging or victim.visual().is_arranging()
		if rescuer_player.current_animation == "cpr":
			break
		await tree.physics_frame
		waited += 1
	check(had_ragdoll and saw_arranging, "ART6-02: el tendido con ragdoll se acomoda al empezar la RCP (ragdoll %s, acomodo %s, %.1f s hasta las compresiones)" % [
		had_ragdoll, saw_arranging, float(waited) / TICKS])
	await _h.wait_physics(20)
	var chest_side := (rescuer.global_position - CasualtyCare.chest_point(victim))
	var across := victim.get_facing().cross(Vector3.UP).normalized()
	check(victim.health.is_cpr_active() and absf(chest_side.dot(victim.get_facing())) < 0.1
			and absf(GroundMath.flat_distance(rescuer.global_position, CasualtyCare.chest_point(victim)) - CasualtyCare.CPR_HAND_REACH) < 0.1,
		"ART6-02: de rodillas a un lado del pecho (%.2f m a lo largo del cuerpo, %.2f m al lado)" % [
			chest_side.dot(victim.get_facing()), absf(chest_side.dot(across))])
	var to_chest := GroundMath.flat(CasualtyCare.chest_point(victim) - rescuer.global_position).normalized()
	check(rescuer.get_facing().dot(to_chest) > 0.98, "ART6-02: de cara al pecho (%.2f)" % rescuer.get_facing().dot(to_chest))
	# JUG-050 (D234): las manos, en la pose ya modificada (el IK de los brazos; Godot solo la deja
	# leer al emitir `skeleton_updated`), sobre la mitad inferior del esternón del tendido, ya sin
	# ragdoll (acomodado boca arriba). Antes se medía contra `handle_point` (entre el pecho y el
	# cuello, el agarre del arrastre), solo el centro de las dos manos, con 0,15 m en planta y de
	# 0,05 a 0,4 m por encima del hueso; ahora, cada mano contra la superficie del pecho donde se
	# comprime: 0,08 m en planta y de 0 a 0,12 m.
	var victim_skeleton := victim.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var chest_bone := victim_skeleton.find_bone("Chest")
	var chest_front := victim_skeleton.global_basis * (victim_skeleton.get_bone_global_pose(chest_bone).basis
		* victim_skeleton.get_bone_global_rest(chest_bone).basis.inverse() * Vector3.BACK)
	check(victim.visual().ragdoll() == null and not victim.visual().is_arranging() and chest_front.normalized().y > 0.9,
		"ART6-02: el tendido, acomodado boca arriba (sin ragdoll) para la RCP (frente del pecho %.2f hacia arriba)" % chest_front.normalized().y)
	var rescuer_skeleton := rescuer.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	# Cada mano por separado (el centro de las dos podía caer en el pecho con una a cada lado), y
	# las del tendido, en el suelo junto al cuerpo (la pose tendida las lleva levantadas).
	var hands_seen: Array[Vector3] = []
	var victim_hands: Array[Vector3] = []
	var on_pose := func() -> void:
		hands_seen.append(_bone_point(rescuer_skeleton, "Hand.L"))
		hands_seen.append(_bone_point(rescuer_skeleton, "Hand.R"))
	var on_victim_pose := func() -> void:
		victim_hands.append(_bone_point(victim_skeleton, "Hand.L"))
		victim_hands.append(_bone_point(victim_skeleton, "Hand.R"))
	rescuer_skeleton.skeleton_updated.connect(on_pose)
	victim_skeleton.skeleton_updated.connect(on_victim_pose)
	var worst_flat := 0.0
	var lowest := INF
	var highest := -INF
	var victim_highest := -INF
	for i in 30:
		hands_seen.clear()
		victim_hands.clear()
		await tree.process_frame
		var chest := victim.visual().cpr_point()
		for hands in hands_seen:
			worst_flat = maxf(worst_flat, GroundMath.flat_distance(hands, chest))
			lowest = minf(lowest, hands.y - chest.y)
			highest = maxf(highest, hands.y - chest.y)
		for hand in victim_hands:
			victim_highest = maxf(victim_highest, hand.y - victim.global_position.y)
	rescuer_skeleton.skeleton_updated.disconnect(on_pose)
	victim_skeleton.skeleton_updated.disconnect(on_victim_pose)
	check(is_finite(victim_highest) and victim_highest < 0.2,
		"ART6-02: las manos del tendido, en el suelo junto al cuerpo (%.2f m de alto como mucho)" % victim_highest)
	var player := rescuer.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	check(player.current_animation == "cpr", "ART6-02: con la animación de RCP («%s»)" % player.current_animation)
	check(is_finite(lowest) and worst_flat < 0.08 and lowest > 0.0 and highest < 0.12,
		"ART6-02: cada mano sobre el esternón del tendido (a %.2f m en planta; de %.2f a %.2f m por encima)" % [
			worst_flat, lowest, highest])
	_stop(rescuer)
	# Sin RCP (detenida; igual al terminar), el cuerpo vuelve a quedar suelto desde la pose.
	await _h.wait_physics(5)
	check(not victim.health.is_cpr_active() and victim.visual().ragdoll() != null,
		"ART6-02: terminada la RCP, el tendido vuelve al ragdoll")


## JUG-051 (D235), pedido del usuario: «que el cuerpo no se acomode solo, sino que el rescatista lo
## acomode». El tendido queda boca abajo; el rescatista lo da vuelta con el cuerpo físico:
## - el acomodo espera a que tenga las manos libres (`treat`, ya colgado el fusil);
## - pasa por el giro (ROLL) y el pecho llega a boca arriba con el ragdoll del todo (influencia 1:
##   lo gira la física, no un fundido de la pose);
## - mientras lo gira, cada mano del rescatista (pose ya modificada) está donde lo agarra;
## - después, las compresiones, sobre el pecho como en ART6-02.
func _check_rolls_prone() -> void:
	var rescuer := _unit("A-SOL-01")
	var victim := _unit("A-SOL-02")
	_critical(victim)
	await _h.wait_physics(60)
	var visual := victim.visual()
	# Preparación: quieto y boca abajo. Medido justo a los 40 cuadros, el cuerpo a veces aún rodaba
	# hacia el costado (de −0,72 a −0,50) y ART6-03 fallaba según la caída: se espera a que se
	# asiente y, si no quedó boca abajo, se gira y se espera otra vez.
	for attempt in PRONE_ATTEMPTS:
		if visual.ragdoll() == null:
			break
		await _settle(visual.ragdoll())
		if _chest_front(visual.ragdoll()).y <= PRONE_FRONT:
			break
		_flip_over(visual.ragdoll())
	if visual.ragdoll() != null:
		await _settle(visual.ragdoll())
	var start_front := _chest_front(visual.ragdoll()).y if visual.ragdoll() != null else 1.0
	check(start_front < -0.5, "ART6-03: el tendido, boca abajo y quieto (frente del pecho %.2f hacia arriba)" % start_front)
	_beside(rescuer, victim)
	var result := _cpr(rescuer, victim)
	check(result.accepted_actor_ids == [rescuer.entity_id], "ART6-03: CPR aceptada (%s)" % [result.reason_by_actor])
	var rescuer_skeleton := rescuer.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var hands: Array[Vector3] = []
	var on_pose := func() -> void:
		hands.clear()
		hands.append(_bone_point(rescuer_skeleton, "Hand.L"))
		hands.append(_bone_point(rescuer_skeleton, "Hand.R"))
	rescuer_skeleton.skeleton_updated.connect(on_pose)
	var early := false
	var steps := {}
	var physical_turn := false
	var near_frames := 0
	var grip_frames := 0
	var largest_jump := 0.0
	var last_hands: Array[Vector3] = []
	var player := rescuer.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	for i in 6 * TICKS:
		await tree.process_frame
		var step := visual.arrange_step()
		steps[step] = true
		early = early or (not step.is_empty() and rescuer.visual().active_animation() != "treat")
		var body := visual.ragdoll()
		if body != null and body.get_influence() >= 1.0 and _chest_front(body).y >= SoldierVisual.ROLL_DONE_DOT:
			physical_turn = true
		var reach := rescuer.visual().cpr_reach()
		var grips := visual.arrange_grips(rescuer.get_facing().cross(Vector3.UP).normalized())
		if step == "roll" and grips.size() == 2 and hands.size() == 2 and reach != null and reach.influence >= 1.0:
			grip_frames += 1
			var near := true
			for side in 2:
				near = near and hands[side].distance_to(grips[side] + Vector3.UP * SoldierVisual.WRISTS_ABOVE_CHEST) < 0.1
				if last_hands.size() == 2:
					largest_jump = maxf(largest_jump, hands[side].distance_to(last_hands[side]))
			near_frames += 1 if near else 0
			last_hands = hands.duplicate()
		if player.current_animation == "cpr" and step.is_empty():
			break
	rescuer_skeleton.skeleton_updated.disconnect(on_pose)
	check(not early, "ART6-03: el acomodo empieza con el rescatista ya de rodillas y las manos libres")
	check(steps.has("roll") and physical_turn,
		"ART6-03: lo da vuelta con el cuerpo físico (pasos %s; boca arriba con el ragdoll del todo: %s)" % [steps.keys(), physical_turn])
	# Cuando cambia el agarre (al empezar y al pasar de costado), la mano tarda unos cuadros en
	# llegar: no se exige en todos, pero sí que no salte.
	check(grip_frames > 20 and near_frames >= grip_frames * 0.9 and largest_jump < 0.05,
		"ART6-03: mientras lo da vuelta, las manos del rescatista donde lo agarra (a < 0,10 m en %d de %d cuadros; salto mayor %.3f m por cuadro)" % [
			near_frames, grip_frames, largest_jump])
	await _h.wait_physics(20)
	var chest := visual.cpr_point()
	# Las lambdas copian las variables locales: las manos se recogen en un arreglo.
	var compressing: Array[Vector3] = []
	var on_cpr := func() -> void:
		compressing.append(_bone_point(rescuer_skeleton, "Hand.L"))
		compressing.append(_bone_point(rescuer_skeleton, "Hand.R"))
	rescuer_skeleton.skeleton_updated.connect(on_cpr)
	await tree.process_frame
	await tree.process_frame
	rescuer_skeleton.skeleton_updated.disconnect(on_cpr)
	var worst_flat := 0.0
	for hand in compressing:
		worst_flat = maxf(worst_flat, GroundMath.flat_distance(hand, chest))
	check(victim.health.is_cpr_active() and player.current_animation == "cpr" and not compressing.is_empty() and worst_flat < 0.08,
		"ART6-03: después, las compresiones sobre el esternón (cada mano a %.2f m en planta)" % worst_flat)


## El frente (+Z del modelo) del pecho del ragdoll, en el mundo.
func _chest_front(body: SoldierRagdoll) -> Vector3:
	return (body.chest.global_basis * (body.chest.body_offset.basis.inverse() * Vector3.BACK)).normalized()


## Gira todos los cuerpos del ragdoll sobre el eje largo (de la cadera al pecho), por la cadera, lo
## justo para que el frente del pecho mire al suelo. Antes, siempre 180°: caído de costado (frente
## del pecho +0,42) quedaba de costado al otro lado (−0,42) y ART6-03 fallaba según la caída.
## Espera (como mucho SETTLE_FRAMES) a que el pecho y la cadera estén quietos SETTLE_STILL_FRAMES
## seguidos.
func _settle(body: SoldierRagdoll) -> void:
	var still := 0
	for i in SETTLE_FRAMES:
		await _h.wait_physics(1)
		var moving := body.chest.linear_velocity.length() + body.hips.linear_velocity.length() 			+ body.chest.angular_velocity.length() * 0.2
		still = still + 1 if moving < SETTLE_SPEED else 0
		if still >= SETTLE_STILL_FRAMES:
			return


func _flip_over(body: SoldierRagdoll) -> void:
	var pivot := body.hips.global_position
	var axis := GroundMath.flat(body.chest.global_position - pivot).normalized()
	var front := _chest_front(body)
	var front_across := (front - axis * front.dot(axis)).normalized()
	var down_across := (Vector3.DOWN - axis * Vector3.DOWN.dot(axis)).normalized()
	var angle := front_across.signed_angle_to(down_across, axis)
	var turn := Basis(axis, angle)
	for child in body.simulator.get_children():
		var bone := child as PhysicalBone3D
		if bone == null:
			continue
		var placed := bone.global_transform
		placed.origin = pivot + turn * (placed.origin - pivot) + Vector3.UP * 0.05
		placed.basis = turn * placed.basis
		bone.global_transform = placed
		bone.linear_velocity = Vector3.ZERO
		bone.angular_velocity = Vector3.ZERO


func _bone_point(skeleton: Skeleton3D, bone: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


# --- CPR-02: respuesta propia ------------------------------------------------------------------

func _check_autonomous_response() -> void:
	var victim := _unit("A-SOL-02")
	var deadline := _critical(victim)
	await _h.wait_physics(3)
	var rescuer_id := _lab.care.rescuer_of(victim.entity_id)
	var last: CommandResult = _lab.dispatcher.history.back()
	check(rescuer_id == "A-SOL-01" and last.kind == "CPR" and last.issuer_id == Command.AUTONOMOUS_ISSUER_ID,
		"CPR-02: va el más rápido, A-SOL-01 a 4 m, con una orden propia («%s»)" % rescuer_id)
	check(not _messages.any(func(text: String) -> bool: return text.begins_with("[CMD] %s" % last.command_id)),
		"CPR-02: la orden propia no va al registro")
	while not victim.health.is_cpr_active() and _lab.clock.tick < deadline:
		await tree.physics_frame
	var started := victim.health.cpr_started_tick
	check(started >= 0 and started < deadline, "CPR-02: empieza en %d, antes del límite %d" % [started, deadline])
	await _wait_until(deadline + CPR_TICKS)
	check(victim.health.state == HealthComponent.State.STABILIZED and _stabilized_ticks.get(victim.entity_id, []).size() == 1,
		"CPR-02: lo estabiliza («%s»)" % victim.health.describe())
	check(_messages.any(func(text: String) -> bool: return text.begins_with("[MED] A-SOL-01 empieza RCP a A-SOL-02")),
		"CPR-02: registro del inicio")
	check(_lab.care.cpr_started_count == 1 and victim.health.cpr_started_tick == -1, "CPR-02: una sola RCP; sus datos se limpian al terminar")


# --- CPR-03: nadie llega a tiempo --------------------------------------------------------------

func _check_nobody_in_time() -> void:
	var victim := _unit("A-SOL-04")
	_hit(_unit("A-SOL-03"), 100.0)
	# D121: el campo tiene 6 por bando; los otros dos también están ocupados con órdenes.
	for entity_id in ["A-SOL-01", "A-SOL-05", "A-SOL-06"]:
		var ids: Array[String] = [entity_id]
		_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, _unit(entity_id).global_position + Vector3(0, 0, -8)))
	var deadline := _critical(victim)
	await _h.wait_physics(3)
	check(_lab.care.rescuer_of(victim.entity_id).is_empty(), "CPR-03: nadie va")
	var lines := _messages.filter(func(text: String) -> bool: return text.begins_with("[MED] por ahora nadie puede ir a reanimar a A-SOL-04"))
	check(lines.size() == 1 and lines[0].contains("3 con órdenes"), "CPR-03: el motivo, una vez: %s" % [lines])
	await _wait_until(deadline + 1)
	lines = _messages.filter(func(text: String) -> bool: return text.begins_with("[MED] por ahora nadie puede ir a reanimar a A-SOL-04"))
	check(victim.is_dead() and lines.size() == 1, "CPR-03: muere en el límite; el motivo no se repite")

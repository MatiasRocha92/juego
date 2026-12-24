extends TestSuite

## RTS-007, etapa 3: supresión moderada y extrema, turnos de asomo y asomo cuyo puesto
## desaparece (SIG-03a a SIG-03d, D095). Laboratorio de posturas, tras la pared alta del
## centro. El rojo, en alto el fuego, y sin fuego autónomo: nadie cae y los asomos siguen.

## Cobertura continua (D125): radio en que se generan los sitios de cobertura para elegir uno.
const NEAR_RADIUS: float = 30.0
const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 10
const EXTREME_FRAMES: int = 60 * 6
const MODERATE_FRAMES: int = 60 * 30
const TURNS_FRAMES: int = 60 * 30
## Si a los 30 s aún no hubo 4 asomos, se sigue mirando hasta aquí: con inercia (D169) el que
## vuelve rodea al que sale y cada turno tarda más.
const TURNS_MAX_FRAMES: int = 60 * 45
const OUT_TIMEOUT_FRAMES: int = 60 * 15
const MODERATE_PRESSURE: float = 0.5
## Un barrido y la transición de postura de margen sobre los tiempos del contrato.
const MARGIN_TICKS: int = PerceptionService.SCAN_INTERVAL_TICKS + 2

var _h: LabHarness
var _lab: Lab
var _first: Soldier
var _second: Soldier
var _enemy: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_extreme()
	await _h.close_lab()

	await _open()
	await _check_moderate()
	await _h.close_lab()

	await _open()
	await _check_turns()
	await _h.close_lab()

	await _open()
	await _check_post_removed()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.hearing.enabled = false
	_first = _lab.registry.get_entity("A-SOL-01") as Soldier
	_second = _lab.registry.get_entity("A-SOL-02") as Soldier
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier
	var ids: Array[String] = [_enemy.entity_id]
	var hold := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "test", _enemy.faction_id, ids)
	hold.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(hold)


## Lleva a `unit` al puesto libre más cercano a `near` tras la pared alta y espera a que llegue.
func _hold_high_post(unit: Soldier, near: Vector3) -> CoverCandidate:
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(near, NEAR_RADIUS, near):
		if not _lab.cover.is_available(candidate, unit.entity_id):
			continue
		if post == null or candidate.position.distance_to(near) < post.position.distance_to(near):
			post = candidate
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post.candidate_id))
	for frame in ARRIVE_TIMEOUT_FRAMES:
		await tree.physics_frame
		if frame > 2 and not unit.locomotion.is_moving:
			break
	unit.face(_enemy.global_position - unit.global_position)
	return post


func _pressure(unit: Soldier, target: float) -> void:
	if unit.suppression.value < target:
		_lab.suppression.add_pressure(unit, target - unit.suppression.value)


# --- SIG-03a: extrema -------------------------------------------------------------------------

func _check_extreme() -> void:
	var post := await _hold_high_post(_first, Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z))
	check(_lab.postures.cover_height(post, _first.get_world_3d().direct_space_state) == PostureController.CoverHeight.HIGH,
		"SIG-03a: el puesto es de pared alta")
	# Recuerda al rojo (lo vio desde su puesto inicial) y queda inmovilizado.
	_first.memory.observe(_enemy.entity_id, _enemy.global_position, _lab.clock.tick)
	var peeks := _lab.peek.started_count
	var observed := _lab.postures.observe_count
	var stood := false
	for frame in EXTREME_FRAMES:
		_pressure(_first, 1.0)
		await tree.physics_frame
		if frame > 60:
			stood = stood or not _first.posture.is_crouched()
	check(_first.suppression.is_pinned(), "SIG-03a: inmovilizado")
	check(_lab.peek.started_count == peeks and _lab.postures.observe_count == observed and not stood,
		"SIG-03a: en %d s, ni asomos (%d) ni observar (%d), siempre agachado" % [EXTREME_FRAMES / 60,
			_lab.peek.started_count - peeks, _lab.postures.observe_count - observed])
	check(_lab.signals.emitted_count > 0, "SIG-03a: inmovilizado, sí señala (%d)" % _lab.signals.emitted_count)


# --- SIG-03b: moderada ------------------------------------------------------------------------

func _check_moderate() -> void:
	await _hold_high_post(_first, Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z))
	var starts: Array[int] = []
	var ends: Array[int] = []
	var aiming_ticks: Array[int] = []
	var phase := -1
	var aiming_since := -1
	for frame in MODERATE_FRAMES:
		_pressure(_first, MODERATE_PRESSURE)
		# Bajo fuego oye los disparos: una zona oída cerca del rojo lo mantiene alerta (D091).
		if frame % 30 == 0:
			_first.memory.hear(_enemy.global_position + Vector3(3, 0, 0), 10.0, _lab.clock.tick)
		await tree.physics_frame
		var now := _lab.peek.phase_of(_first.entity_id)
		if now != phase:
			if phase == -1:
				starts.append(_lab.clock.tick)
			if now == PeekController.Phase.AIMING:
				aiming_since = _lab.clock.tick
			if phase == PeekController.Phase.AIMING:
				aiming_ticks.append(_lab.clock.tick - aiming_since)
			if now == -1:
				ends.append(_lab.clock.tick)
			phase = now
	check(_first.suppression.is_suppressed() and not _first.suppression.is_pinned(), "SIG-03b: suprimido sin inmovilizar")
	check(starts.size() >= 3, "SIG-03b: se asoma a observar (%d asomos en %d s)" % [starts.size(), MODERATE_FRAMES / 60])
	var longest := 0
	for ticks in aiming_ticks:
		longest = maxi(longest, ticks)
	check(not aiming_ticks.is_empty() and longest <= roundi(PeekController.SUPPRESSED_PEEK_SECONDS * 60) + 2,
		"SIG-03b: asomado como mucho %.2f s" % (longest / 60.0))
	var gaps: Array[float] = []
	for i in range(1, starts.size()):
		if i - 1 < ends.size():
			gaps.append((starts[i] - ends[i - 1]) / 60.0)
	var shortest := 999.0
	var widest := 0.0
	for gap in gaps:
		shortest = minf(shortest, gap)
		widest = maxf(widest, gap)
	check(not gaps.is_empty() and shortest >= PeekController.SUPPRESSED_COOLDOWN_MIN_SECONDS - 0.05,
		"SIG-03b: entre asomos, al menos 3 s (mínimo %.2f s)" % shortest)
	check(widest - shortest > 0.3, "SIG-03b: los intervalos varían (de %.2f a %.2f s)" % [shortest, widest])


# --- SIG-03c: turnos --------------------------------------------------------------------------

func _check_turns() -> void:
	# Preparar ambos puestos sin iniciar observaciones durante el traslado.
	_lab.postures.enabled = false
	var center := Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z)
	await _hold_high_post(_first, center)
	await _hold_high_post(_second, center)
	# D131: al ir a la pared barren con el arma y pueden ver al rojo de paso, y empezar a
	# asomarse antes que el otro. Los turnos se prueban como antes: los dos a cubierto y sin
	# nada visto, con la misma presión a la vez.
	for unit: Soldier in [_first, _second]:
		for record in unit.memory.records():
			unit.memory.forget(record.key)
	for frame in ARRIVE_TIMEOUT_FRAMES:
		if _lab.peek.phase_of(_first.entity_id) == -1 and _lab.peek.phase_of(_second.entity_id) == -1:
			break
		await tree.physics_frame
	check(GroundMath.flat_distance(_first.global_position, _second.global_position) < PeekController.TURN_RADIUS,
		"SIG-03c: los dos tras la pared alta, a %.1f m" % GroundMath.flat_distance(_first.global_position, _second.global_position))
	var both := 0
	var peeks := _lab.peek.started_count
	# Dos enfriamientos aleatorios pueden alternarse sin competir nunca. Provocar
	# la competencia mediante la API pública, con ambos enfriamientos vencidos.
	_lab.postures.enabled = false
	await _h.wait_physics(int(PeekController.SUPPRESSED_COOLDOWN_MAX_SECONDS * 60) + 2)
	_pressure(_first, MODERATE_PRESSURE)
	_pressure(_second, MODERATE_PRESSURE)
	var first_request := _lab.peek.try_observe(_first, _lab.cover.held_by(_first.entity_id))
	var second_request := _lab.peek.try_observe(_second, _lab.cover.held_by(_second.entity_id))
	check(first_request and not second_request and _lab.peek.turn_waits > 0,
		"SIG-03c: solicitudes simultáneas conceden un turno y hacen esperar (primero %s, segundo %s, esperas %d)" % [first_request, second_request, _lab.peek.turn_waits])
	_lab.postures.enabled = true
	for frame in TURNS_MAX_FRAMES:
		if frame >= TURNS_FRAMES and _lab.peek.started_count - peeks >= 4:
			break
		# Los turnos son bajo supresión; la zona oída los mantiene alerta, como en SIG-03b.
		_pressure(_first, MODERATE_PRESSURE)
		_pressure(_second, MODERATE_PRESSURE)
		if frame % 30 == 0:
			_first.memory.hear(_enemy.global_position + Vector3(3, 0, 0), 10.0, _lab.clock.tick)
			_second.memory.hear(_enemy.global_position + Vector3(3, 0, 0), 10.0, _lab.clock.tick)
		await tree.physics_frame
		var first_out := _lab.peek.phase_of(_first.entity_id) in [PeekController.Phase.OUT, PeekController.Phase.AIMING]
		var second_out := _lab.peek.phase_of(_second.entity_id) in [PeekController.Phase.OUT, PeekController.Phase.AIMING]
		both += 1 if first_out and second_out else 0
	check(_lab.peek.started_count - peeks >= 4, "SIG-03c: se asoman (%d asomos)" % (_lab.peek.started_count - peeks))
	check(both == 0, "SIG-03c: nunca los dos asomados a la vez (%d ticks)" % both)
	check(_lab.peek.turn_waits > 0, "SIG-03c: alguno esperó su turno (%d esperas)" % _lab.peek.turn_waits)
	# Sin supresión no hay turnos: con un compañero asomado, el otro puede asomarse.
	var waits := _lab.peek.turn_waits
	await _h.wait_physics(60 * 8)
	# D125: cuál sale primero depende de sus sitios; con uno asomado, el otro tiene que poder salir.
	var both_out := false
	for frame in 60 * 10:
		for pair: Array in [[_first, _second], [_second, _first]]:
			var out: Soldier = pair[0]
			var other: Soldier = pair[1]
			if not both_out and _lab.peek.is_peeking(out.entity_id) and not _lab.peek.is_peeking(other.entity_id):
				both_out = _lab.peek.try_observe(other, _lab.cover.held_by(other.entity_id))
		if both_out:
			break
		await tree.physics_frame
	check(not _second.suppression.is_suppressed() and both_out and _lab.peek.is_peeking(_first.entity_id)
			and _lab.peek.is_peeking(_second.entity_id) and _lab.peek.turn_waits == waits,
		"SIG-03c: sin supresión, los dos pueden asomarse a la vez")


# --- SIG-03d: el puesto desaparece durante el asomo -------------------------------------------

func _check_post_removed() -> void:
	var post := await _hold_high_post(_first, Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z))
	for frame in OUT_TIMEOUT_FRAMES:
		if _lab.peek.phase_of(_first.entity_id) == PeekController.Phase.OUT and _first.locomotion.is_moving:
			break
		await tree.physics_frame
	check(_lab.peek.phase_of(_first.entity_id) == PeekController.Phase.OUT, "SIG-03d: sale a asomarse")
	check(_lab.cover.remove(post.candidate_id), "SIG-03d: se quita su puesto (%s)" % post.candidate_id)
	await _h.wait_physics(3)
	check(not _lab.peek.is_peeking(_first.entity_id) and _lab.peek.cancelled_count == 1,
		"SIG-03d: el asomo se cancela")
	check(_lab.cover.held_by(_first.entity_id) == null and _lab.cover.get_candidate(post.candidate_id) == null,
		"SIG-03d: sin reserva y sin el puesto")
	check(not _first.locomotion.is_moving, "SIG-03d: deja de ir al punto de asomo")
	var ids: Array[String] = [_first.entity_id]
	var retake := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post.candidate_id))
	check(retake.accepted_actor_ids.is_empty(), "SIG-03d: el puesto quitado ya no se puede reservar")

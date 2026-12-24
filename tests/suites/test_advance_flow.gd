extends TestSuite

## RTS-033 (D130, D131) y RTS-034 (D132, D133): avanzar sin trabarse, barriendo con el arma,
## sin apuntar a un compañero y corriendo con doble clic.
## - AF-01: en el campo de pruebas (6 azules, sin rojos), avances por binomios sucesivos y
##   alternos a dos destinos: nadie acaba bloqueado y nadie pasa más de MAX_STALL_FRAMES
##   seguidos casi parado junto a un compañero.
## - AF-02: el rodeo (D130): con un compañero quieto en medio del camino, quien anda lo rodea
##   y llega.
## - SW-01: caminando con una orden de moverse, la mirada barre a los dos lados (más de
##   MIN_SWEEP a cada uno) y el cuerpo sigue la marcha.
## - SW-02: al pararse, la mirada vuelve al frente.
## - SW-03: la barrida es real: un enemigo fuera del campo de visión del cuerpo, pero dentro
##   del de la mirada desviada, se ve; con la barrida quieta, no.
## - SW-04: la presentación gira el pecho (y el fusil que va en él) lo que dice la barrida.
## - RUN-01/02 (D133): un clic derecho, al paso; doble clic derecho en el suelo, MOVE
##   corriendo, con la animación de carrera y sin barrer.
## - MD-01/02 (D132, D211): trotando con un compañero a menos de 4 m por delante, la mirada
##   nunca sobre su cuerpo, sin guardia alta ni frenar; adelantándolo, sigue en traslado bajo.
##   Quieto detrás de un compañero, guardia alta: MD-03 (test_lean).

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const FATAL_DAMAGE: float = 10000.0
const TARGETS: Array[Vector3] = [Vector3(0, 0, 8), Vector3(12, 0, 12)]
const ADVANCE_TIMEOUT_FRAMES: int = 60 * 120
## Casi parado: más lento que esto con un compañero a menos de JAM_DISTANCE.
const JAM_SPEED: float = 0.5
const JAM_DISTANCE: float = 1.3
const MAX_STALL_FRAMES: int = 150
const WALK_FROM: Vector3 = Vector3(14, 0, -22)
const WALK_TO: Vector3 = Vector3(14, 0, 8)
## D137: casi toda la barrida sin sector (ScanSweep.AMPLITUDE, unos 29°).
const MIN_SWEEP: float = ScanSweep.AMPLITUDE * 0.85
const SETTLE_FRAMES: int = 60
const TWIST_YAW: float = 0.6
const TWIST_TOLERANCE: float = 0.12
## Campo abierto del laboratorio de posturas, lejos de coberturas.
const RUN_TO: Vector3 = Vector3(14, 0, -8)
const LEAD_GAP: float = 2.5

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	for mode: Squad.BoundMode in [Squad.BoundMode.SUCCESSIVE, Squad.BoundMode.ALTERNATE]:
		for target in TARGETS:
			_lab = await _h.open()
			await _clear_field()
			await _check_pair_advance(mode, target)
			await _h.close_lab()
	await _h.dispose()

	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	for check_step: Callable in [_check_detour, _check_sweep_walking, _check_run_on_double_click, _check_sweep_sight,
			_check_twist, _check_muzzle_discipline]:
		_lab = await _h.open()
		_quiet_lab()
		await check_step.call()
		await _h.close_lab()
	await _h.dispose()


# --- Preparación -------------------------------------------------------------------------------

func _clear_field() -> void:
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	for unit in _lab.units:
		if unit.faction_id == LabField.HOSTILE_FACTION_ID:
			_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal",
				FATAL_DAMAGE, _lab.clock.tick))
	await _h.wait_physics(2)


## Laboratorio de posturas sin nadie que actúe por su cuenta; el rojo, en alto el fuego.
func _quiet_lab() -> void:
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_lab.care.enabled = false
	var hostile: Array[String] = _h.ids_of(_lab.hostile_units)
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, hostile, Vector3.ZERO, "", LabField.HOSTILE_FACTION_ID)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


func _capable_blues() -> Array[Soldier]:
	var blues: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == Lab.FACTION_ID and unit.is_capable():
			blues.append(unit)
	return blues


func _move(unit: Soldier, to: Vector3, gait: String = "") -> void:
	var command := _h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], to)
	if not gait.is_empty():
		command.parameters = {Command.GAIT_PARAMETER: gait}
	_lab.dispatcher.submit(command)


# --- AF-01: binomios sin atascos ---------------------------------------------------------------

func _check_pair_advance(mode: Squad.BoundMode, target: Vector3) -> void:
	var blues := _capable_blues()
	var squad := _lab.squads.squad_of(blues[0].entity_id)
	_lab.squads.set_bound_mode(squad.squad_id, mode)
	var blocked: Array[String] = []
	for unit in blues:
		unit.locomotion.move_finished.connect(func(outcome: OrderOutcome.Kind) -> void:
			if outcome == OrderOutcome.Kind.BLOCKED:
				blocked.append("%s en %s" % [unit.entity_id, unit.global_position]))
	_lab.dispatcher.submit(_h.command(Command.Kind.ADVANCE_BY_BOUNDS, _h.ids_of(blues), target))
	var stall: Dictionary = {}
	var worst := 0
	var worst_id := ""
	var frames := 0
	while frames < ADVANCE_TIMEOUT_FRAMES and blues.any(func(u: Soldier) -> bool: return _lab.bounds.is_advancing(u.entity_id)):
		await tree.physics_frame
		frames += 1
		for unit in blues:
			var jammed := unit.locomotion.is_moving and not unit.locomotion.held \
				and GroundMath.flat(unit.velocity).length() < JAM_SPEED \
				and blues.any(func(other: Soldier) -> bool: return other != unit \
					and GroundMath.flat_distance(other.global_position, unit.global_position) < JAM_DISTANCE)
			stall[unit.entity_id] = stall.get(unit.entity_id, 0) + 1 if jammed else 0
			if stall[unit.entity_id] > worst:
				worst = stall[unit.entity_id]
				worst_id = unit.entity_id
	var label := "%s a %s" % [Squad.BOUND_MODE_TEXT[mode], target]
	check(frames < ADVANCE_TIMEOUT_FRAMES, "AF-01: avance %s: termina (%.1f s, %d saltos)" % [label, frames / 60.0,
		_lab.bounds.bound_count])
	check(blocked.is_empty(), "AF-01: avance %s: nadie acaba bloqueado (%s)" % [label, blocked])
	check(worst <= MAX_STALL_FRAMES, "AF-01: avance %s: nadie pasa más de %.1f s trabado junto a un compañero (peor: %s, %.1f s)" % [
		label, MAX_STALL_FRAMES / 60.0, worst_id, worst / 60.0])


# --- AF-02: rodeo de un compañero quieto ------------------------------------------------------

func _check_detour() -> void:
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM, Vector3.BACK)
	# Quieto justo en la línea de la marcha, a 4 m.
	var blocker := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM + Vector3(0.1, 0, 4), Vector3.BACK)
	await _h.wait_physics(2)
	var outcome := {"kind": -1}
	walker.locomotion.move_finished.connect(func(kind: OrderOutcome.Kind) -> void: outcome["kind"] = kind)
	var to := WALK_FROM + Vector3(0, 0, 9)
	_move(walker, to)
	for frame in 60 * 10:
		await tree.physics_frame
		if outcome["kind"] != -1:
			break
	check(outcome["kind"] == OrderOutcome.Kind.ARRIVED and GroundMath.flat_distance(walker.global_position, to) <= 0.5,
		"AF-02: rodea al compañero quieto y llega (resultado %s, a %.2f m)" % [outcome["kind"],
			GroundMath.flat_distance(walker.global_position, to)])
	check(GroundMath.flat_distance(blocker.global_position, WALK_FROM + Vector3(0.1, 0, 4)) < 0.3,
		"AF-02: el compañero quieto sigue en su sitio")
	await _check_detour_only_ahead()


## AF-03 (JUG-033, D215): el rodeo solo es para quien tapa el paso. Con un compañero quieto al
## lado y algo por detrás, frenar no lo manda a rodearlo; con uno delante en su línea, sí.
func _check_detour_only_ahead() -> void:
	var from := WALK_FROM + Vector3(4, 0, 0)
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, from, Vector3.BACK)
	var beside := _lab.spawn_soldier(Lab.FACTION_ID, from + Vector3(1.0, 0, -0.3), Vector3.BACK)
	await _h.wait_physics(2)
	_move(walker, from + Vector3(0, 0, 9))
	await _h.wait_physics(10)
	var locomotion := walker.locomotion
	var detours := locomotion._detours_left
	locomotion._try_detour()
	check(locomotion._detours_left == detours and GroundMath.flat_distance(beside.global_position, walker.global_position) < 1.3,
		"AF-03: no rodea al compañero quieto que tiene al lado (%d rodeos gastados)" % (detours - locomotion._detours_left))
	var ahead := _lab.spawn_soldier(Lab.FACTION_ID, walker.global_position + Vector3(0.1, 0, 1.0), Vector3.BACK)
	await _h.wait_physics(1)
	locomotion._try_detour()
	check(locomotion._detours_left == detours - 1,
		"AF-03: sí rodea al que tiene delante, en su línea (%d rodeos gastados)" % (detours - locomotion._detours_left))
	locomotion.stop()
	ahead.queue_free()


# --- SW-01/02: barrida al caminar y al correr --------------------------------------------------

func _check_sweep_walking() -> void:
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM, Vector3.BACK)
	await _h.wait_physics(2)
	_move(walker, WALK_TO)
	var left := 0.0
	var right := 0.0
	var body_off := 0.0
	var look_matches := true
	for frame in 60 * 7:
		await tree.physics_frame
		if not walker.locomotion.is_moving:
			break
		left = maxf(left, walker.scan.yaw)
		right = minf(right, walker.scan.yaw)
		var travel := walker.locomotion.travel_direction()
		if travel.length() > 0.5 and GroundMath.flat(walker.velocity).length() > 1.0:
			body_off = maxf(body_off, walker.get_facing().angle_to(travel))
		var expected := walker.get_facing().rotated(Vector3.UP, walker.scan.yaw)
		look_matches = look_matches and walker.get_look_direction().angle_to(expected) < 0.01
	check(left >= MIN_SWEEP and right <= -MIN_SWEEP,
		"SW-01: caminando, la mirada barre a los dos lados (izquierda %.0f°, derecha %.0f°)" % [rad_to_deg(left), rad_to_deg(right)])
	check(body_off < deg_to_rad(15.0), "SW-01: el cuerpo sigue la marcha (desvío máximo %.0f°)" % rad_to_deg(body_off))
	check(look_matches, "SW-01: la mirada es el frente del cuerpo girado por la barrida")
	walker.stop()
	await _h.wait_physics(SETTLE_FRAMES)
	check(is_zero_approx(walker.scan.yaw) and not walker.scan.is_sweeping(),
		"SW-02: al pararse, la mirada vuelve al frente (%.2f rad)" % walker.scan.yaw)


## D133: doble clic derecho en el suelo con él seleccionado: MOVE corriendo, con la carrera
## en guardia baja y sin barrer.
func _check_run_on_double_click() -> void:
	var runner := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM, Vector3.BACK)
	await _h.wait_physics(2)
	_lab.selection.select_at(_h.screen_of(runner.global_position + Vector3.UP), false)
	var point := _h.screen_of(RUN_TO)
	_h.click(point, false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	var walking := runner.locomotion.is_moving and not runner.locomotion.is_sprinting()
	_double_right_click(point)
	await _h.wait_physics(2)
	var last: CommandResult = _lab.dispatcher.history.back()
	check(walking and last.kind == "MOVE" and last.accepted_actor_ids == ([runner.entity_id] as Array[String])
		and runner.locomotion.is_sprinting(),
		"RUN-01: un clic derecho, al paso; el doble clic, MOVE corriendo (%s, corre: %s)" % [last.kind,
			runner.locomotion.is_sprinting()])
	var visual := runner.get_node("SoldierVisual") as SoldierVisual
	var widest := 0.0
	var running_frames := 0
	var frames := 0
	for frame in 60 * 5:
		await tree.physics_frame
		if not runner.locomotion.is_moving:
			break
		widest = maxf(widest, absf(runner.scan.yaw))
		# D170: arrancando y frenando (por debajo de RUN_CLIP_SPEED) va con `walk_low`, que
		# mide GAIT-03; a velocidad de esprint, carrera.
		if visual.measured_speed() < SoldierVisual.RUN_CLIP_SPEED:
			continue
		frames += 1
		# JUG-035 (D218): al frenar para llegar, el clip de frenada.
		running_frames += 1 if visual._active == SoldierVisual.SPRINT_ANIMATION \
				or (visual._active in SoldierVisual.BRAKE_ANIMATIONS.values() and visual.body_lean().acceleration().dot(runner.get_facing()) < 0.0) else 0
	check(widest <= 0.01, "RUN-02: corriendo no barre (máximo %.1f°)" % rad_to_deg(widest))
	check(frames > 60 and running_frames >= frames - 15,
		"RUN-02: a velocidad de esprint, con la animación de esprint (%d de %d cuadros)" % [running_frames, frames])
	check(GroundMath.flat_distance(runner.global_position, RUN_TO) <= 1.0,
		"RUN-01: llega corriendo (a %.2f m)" % GroundMath.flat_distance(runner.global_position, RUN_TO))


func _double_right_click(position: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.double_click = pressed
		event.position = position
		event.global_position = position
		_lab.get_viewport().push_input(event)


# --- MD-01/02: disciplina de cañón -------------------------------------------------------------

## Dos que trotan en fila hacia el norte, el de delante a LEAD_GAP. D211: el de atrás sigue en
## guardia baja y a su paso, y su mirada nunca pasa por el cuerpo del de delante; al adelantarlo,
## sigue en traslado bajo.
func _check_muzzle_discipline() -> void:
	var leader := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM + Vector3(0.3, 0, LEAD_GAP), Vector3.BACK)
	var follower := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM, Vector3.BACK)
	await _h.wait_physics(2)
	_move(leader, WALK_FROM + Vector3(0.3, 0, LEAD_GAP + 12))
	_move(follower, WALK_FROM + Vector3(0, 0, 12))
	var visual := follower.get_node("SoldierVisual") as SoldierVisual
	var frames := 0
	var masked := 0
	var high := 0
	var slow := 0
	var at_back := 0
	var closest := INF
	# La ventana empieza a contar cuando el de atrás echa a andar: con inercia (D169) tarda
	# un momento en arrancar y el fusil sube después.
	var started := -1
	for frame in 60 * 3:
		await tree.physics_frame
		if not follower.locomotion.is_moving or not leader.locomotion.is_moving:
			break
		if started < 0 and follower.velocity.length() > 0.1:
			started = frame
		if started < 0 or frame - started < 45:
			continue
		frames += 1
		masked += 1 if follower.scan.masked else 0
		high += 1 if visual._active == SoldierVisual.WALK_HIGH_ANIMATION \
			or follower.weapon.carry_target() == WeaponComponent.Carry.HIGH else 0
		slow += 1 if GroundMath.flat(follower.velocity).length() < Locomotion.MOVE_SPEED - 0.1 else 0
		var offset := GroundMath.flat(leader.global_position - follower.global_position)
		var body := atan2(ScanSweep.BODY_HALF_WIDTH, offset.length())
		var off_body := follower.get_look_direction().angle_to(offset)
		closest = minf(closest, off_body)
		at_back += 1 if off_body < body else 0
	check(frames > 60 and masked == frames and high == 0 and slow == 0,
		"MD-01: trotando con un compañero a %.1f m delante (%d de %d cuadros), ni guardia alta (%d) ni frena (%d)" % [
			LEAD_GAP, masked, frames, high, slow])
	check(at_back == 0, "MD-01: nunca apunta a su espalda (%d cuadros; lo más cerca, %.0f° de su centro)" % [at_back,
		rad_to_deg(closest)])
	# El de delante se para y el de atrás lo adelanta por un lado: al quedar atrás, libre.
	leader.stop()
	_move(follower, WALK_FROM + Vector3(-3, 0, LEAD_GAP + 26))
	var freed := false
	for frame in 60 * 6:
		await tree.physics_frame
		var passed := follower.global_position.z > leader.global_position.z \
			and GroundMath.flat_distance(leader.global_position, follower.global_position) > ScanSweep.MUZZLE_CLEAR_DISTANCE
		if passed and follower.locomotion.remaining_path_length() > ScanSweep.MIN_PATH_LEFT:
			await _h.wait_physics(ScanSweep.MASK_CHECK_FRAMES + 20)
			freed = not follower.scan.masked and visual._active != SoldierVisual.WALK_HIGH_ANIMATION
			break
	check(freed and follower.weapon.carry_target() == WeaponComponent.Carry.LOW,
		"MD-02: sin nadie delante, recupera traslado bajo (enmascarado: %s, animación %s)" % [follower.scan.masked,
		visual._active])


# --- SW-03: la barrida cambia lo que ve --------------------------------------------------------

## Camina 10 m hacia el norte con el rojo a su izquierda, de 76° a más de 90° de la marcha:
## fuera de los 70° del cuerpo, dentro cuando la mirada se desvía hacia ese lado (los
## últimos MIN_PATH_LEFT no barre).
func _check_sweep_sight() -> void:
	var seen_with := await _walk_past_enemy(true)
	await _h.close_lab()
	_lab = await _h.open()
	_quiet_lab()
	var seen_without := await _walk_past_enemy(false)
	check(seen_with and not seen_without,
		"SW-03: con la barrida ve al enemigo del flanco (%s); sin ella, no (%s)" % [seen_with, seen_without])


func _walk_past_enemy(sweeping: bool) -> bool:
	var enemy := _lab.hostile_units[0]
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM, Vector3.BACK)
	# A la izquierda de quien va al norte (+Z) está +X.
	enemy.global_position = WALK_FROM + Vector3(25, 0, 6)
	await _h.wait_physics(2)
	for record in walker.memory.records():
		walker.memory.forget(record.key)
	if not sweeping:
		walker.scan.set_physics_process(false)
	var to := WALK_FROM + Vector3(0, 0, 10)
	_move(walker, to)
	var outside := true
	for frame in 60 * 4:
		await tree.physics_frame
		var offset := GroundMath.flat(enemy.global_position - walker.global_position)
		outside = outside and rad_to_deg(walker.get_facing().angle_to(offset)) > PerceptionService.FIELD_OF_VIEW_DEGREES * 0.5 \
			or not walker.locomotion.is_moving
		var record := walker.memory.get_record(enemy.entity_id)
		if record != null and record.is_visible:
			check(outside, "SW-03: el enemigo estaba fuera del campo de visión del cuerpo")
			return true
		if not walker.locomotion.is_moving:
			break
	return false


# --- SW-04: el pecho gira con la barrida -------------------------------------------------------

func _check_twist() -> void:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, WALK_FROM, Vector3.BACK)
	unit.scan.set_physics_process(false)
	await _h.wait_physics(30)
	var straight := _chest_forward(unit)
	unit.scan.yaw = TWIST_YAW
	await _h.wait_physics(3)
	var turned := _chest_forward(unit)
	unit.scan.yaw = 0.0
	await _h.wait_physics(3)
	var back := _chest_forward(unit)
	var signed := straight.signed_angle_to(turned, Vector3.UP)
	check(absf(signed - TWIST_YAW) <= TWIST_TOLERANCE and back.angle_to(straight) <= TWIST_TOLERANCE,
		"SW-04: el pecho gira lo que la barrida, hacia su lado (%.2f rad de %.2f; al volver, %.2f)" % [signed, TWIST_YAW,
			back.angle_to(straight)])


## El fusil va en el pecho (BoneAttachment3D, que sigue la pose ya modificada): su eje largo
## en el plano.
func _chest_forward(unit: Soldier) -> Vector3:
	var visual := unit.get_node("SoldierVisual") as SoldierVisual
	var basis := visual._weapon_mount.global_basis
	var axis := GroundMath.flat(basis.z)
	if axis.length() < 0.3:
		axis = GroundMath.flat(basis.x)
	return axis.normalized()

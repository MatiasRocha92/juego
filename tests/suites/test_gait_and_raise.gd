extends TestSuite

## ART-009 (D118, D119): pasos que no patinan y fusil que se sube de verdad.
## - GR-01: caminando y corriendo, el ciclo de pasos va a la velocidad real (escala × zancada
##   = velocidad medida) y el pie apoyado apenas se mueve sobre el suelo.
## - GR-02: el que va por su fusil gira dando pasos en el sitio (sin girar de golpe ni
##   desplazarse mientras no mira hacia el sitio) y luego camina.
## - GR-03: al descubierto, quieto en guardia baja; al atacar sube el fusil (`raise_low`) y no
##   dispara antes de RAISE_SECONDS; al terminar sigue al hombro LOWER_DELAY_SECONDS y lo baja.
## - GR-04: a cubierto, guardia alta de pie y de rodillas; asomado (hold_aim), al hombro.
## Laboratorio de posturas: el rojo B-SOL-01 al descubierto en (0, 0, 20).

## Cobertura continua (D125): radio en que se generan los sitios de cobertura para elegir uno.
const NEAR_RADIUS: float = 30.0
const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const RAISE_TICKS: int = int(FireControl.RAISE_SECONDS * SimulationClock.TICKS_PER_SECOND)
const LOWER_TICKS: int = int(FireControl.LOWER_DELAY_SECONDS * SimulationClock.TICKS_PER_SECOND)
const TOUGH_HEALTH: float = 100000.0
const SOUTH: Vector3 = Vector3(14, 0, -22)
const NORTH: Vector3 = Vector3(14, 0, 8)
const OPEN_GROUND: Vector3 = Vector3(14, 0, -5)
## Un pie está apoyado si está a menos de esto de la altura más baja que alcanzan los pies.
const CONTACT_HEIGHT: float = 0.015

var _h: LabHarness
var _lab: Lab
var _enemy: Soldier


func _init() -> void:
	# Miden la animación cuadro a cuadro (D194).
	full_rate_animation = true


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_stride(false)
	await _h.close_lab()

	await _open()
	await _check_stride(true)
	await _h.close_lab()

	await _open()
	await _check_fetch_turns_in_steps()
	await _h.close_lab()

	await _open()
	await _check_raise_in_open()
	await _h.close_lab()

	await _open()
	await _check_high_ready_in_cover()
	await _h.close_lab()

	await _open()
	await _check_grab_upside_down()
	await _h.close_lab()

	await _open()
	await _check_rise_from_knee_to_move()
	await _h.close_lab()

	await _open()
	await _check_walk_raise()
	await _h.close_lab()

	await _open()
	await _check_prone_raise()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_lab.care.enabled = false
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier
	_enemy.health.max_health = TOUGH_HEALTH
	_enemy.health.current = TOUGH_HEALTH
	var hostile: Array[String] = [_enemy.entity_id]
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, hostile, Vector3.ZERO, "", LabField.HOSTILE_FACTION_ID)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


func _spawn(at: Vector3, facing: Vector3) -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, at, facing)
	await _h.wait_physics(30)
	return unit


func _player_of(unit: Soldier) -> AnimationPlayer:
	return unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer


func _animation_of(unit: Soldier) -> String:
	var player := _player_of(unit)
	return String(player.current_animation) if player != null else ""


func _feet(unit: Soldier) -> Array[Vector3]:
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var feet: Array[Vector3] = []
	for bone_name in ["Foot.L", "Foot.R"]:
		feet.append(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin)
	return feet


# --- GR-01: el ciclo va a la velocidad real y el pie apoyado no patina -----------------------------

func _check_stride(sprint: bool) -> void:
	var label := "GR-01b (esprintando)" if sprint else "GR-01 (trotando)"
	var walker := await _spawn(SOUTH, Vector3.BACK)
	walker.move_to(NORTH, Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED if sprint else Locomotion.MOVE_SPEED)
	# D177: carrera por velocidad real; D208: esprintando, `sprint` (mismas piernas que `run`).
	var expected: String = "sprint" if sprint else "run"
	# En marcha estable.
	await _h.wait_physics(TICKS)
	var samples: Array = []
	var scale_error := 0.0
	var wrong_animation := 0
	var player := _player_of(walker)
	for i in 90:
		await tree.process_frame
		var animation := _animation_of(walker)
		if animation != expected:
			wrong_animation += 1
			continue
		var stride: float = SoldierVisual.STRIDE_SPEEDS[StringName(expected)]
		var shown := player.speed_scale * stride
		scale_error = maxf(scale_error, absf(shown - walker.visual().measured_speed()) / walker.visual().measured_speed())
		samples.append(_feet(walker))
	var speed := walker.visual().measured_speed()
	check(wrong_animation == 0 and walker.locomotion.is_moving, "%s: se ve «%s» todo el tramo (%d fotogramas con otra)" % [label, expected, wrong_animation])
	var nominal := Locomotion.SPRINT_SPEED if sprint else Locomotion.MOVE_SPEED
	check(absf(speed - nominal) <= 0.3, "%s: velocidad medida %.2f m/s (nominal %.1f)" % [label, speed, nominal])
	check(scale_error <= 0.05, "%s: escala × zancada = velocidad real (error máximo %.1f %%)" % [label, scale_error * 100.0])
	# Pie apoyado: el más bajo, si está a ras del suelo en dos fotogramas seguidos.
	var floor_y := INF
	for feet: Array in samples:
		floor_y = minf(floor_y, minf(feet[0].y, feet[1].y))
	var slip := 0.0
	var planted_frames := 0
	for i in range(1, samples.size()):
		var before: Array = samples[i - 1]
		var now: Array = samples[i]
		for foot in 2:
			if before[foot].y < floor_y + CONTACT_HEIGHT and now[foot].y < floor_y + CONTACT_HEIGHT:
				slip += GroundMath.flat(now[foot] - before[foot]).length()
				planted_frames += 1
	var slip_speed := slip / maxf(planted_frames, 1) * 60.0
	check(planted_frames >= 20 and slip_speed <= 0.15 * nominal,
		"%s: el pie apoyado se desliza %.2f m/s (%d fotogramas apoyado; antes de D118, 2,6 m/s caminando)" % [label, slip_speed, planted_frames])


# --- GR-02: gira dando pasos antes de caminar hacia el fusil ---------------------------------------

func _check_fetch_turns_in_steps() -> void:
	var unit := await _spawn(OPEN_GROUND, Vector3.FORWARD)
	var recovery := unit.recovery
	recovery.target = unit.global_position + Vector3(0.3, 0, 3.0)
	recovery.target_yaw = 0.0
	recovery.phase = SoldierRecovery.Phase.FETCHING
	recovery._fetch_deadline_tick = _lab.clock.tick + int(SoldierRecovery.FETCH_TIMEOUT_SECONDS * TICKS)
	var max_turn := 0.0
	var moved_while_turned := 0.0
	var turn_step_frames := 0
	var walk_frames := 0
	var previous_yaw := unit.rotation.y
	var previous_position := unit.global_position
	var picking := false
	for i in 7 * TICKS:
		await tree.physics_frame
		if recovery.phase == SoldierRecovery.Phase.PICKING_UP:
			picking = true
			break
		max_turn = maxf(max_turn, rad_to_deg(absf(wrapf(unit.rotation.y - previous_yaw, -PI, PI))))
		var toward := GroundMath.flat(recovery.target - unit.global_position)
		var away := rad_to_deg(unit.get_facing().angle_to(toward.normalized())) if toward.length() > SoldierRecovery.SIDESTEP_DISTANCE else 0.0
		if away > SoldierRecovery.WALK_ALIGNED_DEGREES + 3.0:
			moved_while_turned = maxf(moved_while_turned, GroundMath.flat(unit.global_position - previous_position).length())
		match _animation_of(unit):
			"turn_step_empty":
				turn_step_frames += 1
			"walk_empty":
				walk_frames += 1
		previous_yaw = unit.rotation.y
		previous_position = unit.global_position
	var step_limit := SoldierRecovery.TURN_DEGREES_PER_SECOND / TICKS + 0.01
	check(max_turn <= step_limit, "GR-02: nunca gira de golpe (máximo %.2f° por tick; tope %.2f°)" % [max_turn, step_limit])
	check(moved_while_turned <= 0.001, "GR-02: mientras no mira hacia el sitio, gira sin desplazarse (%.3f m por tick)" % moved_while_turned)
	check(turn_step_frames >= 20 and walk_frames >= 20,
		"GR-02: se ve girar dando pasos (%d) y después caminar (%d)" % [turn_step_frames, walk_frames])
	check(picking and GroundMath.flat(recovery.target - unit.global_position).length() <= 0.1,
		"GR-02: llega al sitio y empieza a recogerlo")


# --- GR-03: al descubierto, sube el fusil antes del primer disparo y luego lo baja ----------------

func _check_raise_in_open() -> void:
	var shooter := await _spawn(OPEN_GROUND, _enemy.global_position - OPEN_GROUND)
	await _h.wait_physics(LOWER_TICKS + 30)
	check(shooter.visual().carry() == SoldierVisual.Carry.LOW and _animation_of(shooter) == "idle",
		"GR-03: quieto al descubierto, guardia baja («%s»)" % _animation_of(shooter))
	var ids: Array[String] = [shooter.entity_id]
	var started := _lab.clock.tick
	var first_shot := [-1]
	shooter.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		if first_shot[0] < 0:
			first_shot[0] = _lab.clock.tick)
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ids, Vector3.ZERO, _enemy.entity_id))
	check(result.accepted_actor_ids == ids, "GR-03: ataque aceptado (%s)" % [result.reason_by_actor])
	var saw_raise := false
	for i in 2 * TICKS:
		await tree.physics_frame
		saw_raise = saw_raise or _animation_of(shooter) == "raise_low"
		if first_shot[0] >= 0:
			break
	check(shooter.fire_control.raise_count == 1 and saw_raise, "GR-03: sube el fusil con «raise_low»")
	check(first_shot[0] - started >= RAISE_TICKS,
		"GR-03: primer disparo a los %d ticks (no antes de %d)" % [first_shot[0] - started, RAISE_TICKS])
	# Entre disparos, al hombro: `aim` o `fire` (al acabar `fire` hay un fotograma sin nada).
	var lowered_pose := ""
	for i in 30:
		await tree.physics_frame
		if not _animation_of(shooter) in ["aim", "fire", ""]:
			lowered_pose = _animation_of(shooter)
	check(lowered_pose.is_empty() and shooter.visual().carry() == SoldierVisual.Carry.AIM,
		"GR-03: entre disparos apunta al hombro (%s)" % (lowered_pose if not lowered_pose.is_empty() else "aim / fire"))
	# Alto: sigue al hombro un momento y después lo baja con la misma animación al revés.
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ids))
	await _h.wait_physics(LOWER_TICKS - 10)
	check(shooter.fire_control.is_shouldered() and shooter.visual().carry() == SoldierVisual.Carry.AIM,
		"GR-03: tras parar sigue al hombro %.1f s" % FireControl.LOWER_DELAY_SECONDS)
	var lowered := false
	for i in TICKS:
		await tree.physics_frame
		var player := _player_of(shooter)
		lowered = lowered or (_animation_of(shooter) == "raise_low" and player.get_playing_speed() < 0.0)
	check(lowered and _animation_of(shooter) == "idle" and shooter.visual().carry() == SoldierVisual.Carry.LOW,
		"GR-03: lo baja («raise_low» al revés) y queda en guardia baja («%s»)" % _animation_of(shooter))
	# Sin haberlo bajado aún, atacar de nuevo no lo sube otra vez.
	result = _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ids, Vector3.ZERO, _enemy.entity_id))
	await _h.wait_physics(RAISE_TICKS + 5)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ids))
	await _h.wait_physics(LOWER_TICKS / 2)
	result = _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ids, Vector3.ZERO, _enemy.entity_id))
	await _h.wait_physics(2)
	check(shooter.fire_control.raise_count == 2 and not shooter.fire_control.is_raising(),
		"GR-03: con el fusil aún al hombro, el segundo ataque no espera (%d subidas)" % shooter.fire_control.raise_count)


# --- GR-04: a cubierto, guardia alta; asomado, al hombro -------------------------------------------

func _check_high_ready_in_cover() -> void:
	var unit := _lab.registry.get_entity("A-SOL-01") as Soldier
	var ids: Array[String] = [unit.entity_id]
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(unit.global_position, NEAR_RADIUS, unit.global_position):
		if _lab.cover.is_available(candidate, unit.entity_id) and (post == null
				or candidate.position.distance_to(unit.global_position) < post.position.distance_to(unit.global_position)):
			post = candidate
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post.candidate_id))
	for i in 10 * TICKS:
		await tree.physics_frame
		if _lab.cover.is_in_cover(unit):
			break
	await _h.wait_physics(LOWER_TICKS + 40)
	check(_lab.cover.is_in_cover(unit) and unit.visual().carry() == SoldierVisual.Carry.HIGH and _animation_of(unit) == "idle_high",
		"GR-04: de pie en su puesto, guardia alta («%s»)" % _animation_of(unit))
	unit.posture.request(Posture.Stance.CROUCHED)
	await _h.wait_physics(TICKS + 40)
	check(unit.posture.is_crouched() and _animation_of(unit) == "crouch_idle_high" and not unit.weapon.is_aim_ready(),
		"GR-04: de rodillas, el puesto deja espacio a guardia alta sin conceder encare («%s»)" % _animation_of(unit))
	# Hold no equivale a asomarse físicamente: encarar hacia el lado libre.
	# El asomo real de ambos lados se prueba en Lean e INT.
	unit.face(-unit.get_facing())
	unit.fire_control.hold_aim(_lab.clock.tick + 2 * TICKS)
	var saw_raise := false
	for i in TICKS:
		await tree.physics_frame
		saw_raise = saw_raise or _animation_of(unit) == "crouch_raise_high"
	check(saw_raise and _animation_of(unit) == "crouch_aim" and unit.visual().carry() == SoldierVisual.Carry.AIM,
		"GR-04: hacia espacio libre paga encare desde guardia alta y apunta («%s»)" % _animation_of(unit))


# --- GR-05: un fusil caído del otro lado gira hacia la mano sin saltos ----------------------------

func _check_grab_upside_down() -> void:
	var unit := await _spawn(OPEN_GROUND, Vector3.BACK)
	var visual := unit.visual()
	var prop := visual.weapon_prop()
	var mount: Node3D = visual._weapon_mount
	prop.set_down(unit.global_position + Vector3(0.6, 0, 0.6), Vector3.BACK)
	for i in 3 * TICKS:
		await tree.physics_frame
		if prop.is_resting():
			break
	# Caído de otra manera: a 170° de como lo pondrá la mano (el peor caso).
	var in_hand := mount.global_transform.orthonormalized()
	prop.global_transform = Transform3D(in_hand.basis * Basis(Vector3.UP, deg_to_rad(170.0)), prop.global_position)
	prop.grab(mount, SoldierVisual.PICKUP_LIFT_SECONDS)
	var previous := mount.global_transform.orthonormalized().affine_inverse() * prop.global_transform
	var max_turn := 0.0
	var frames := 0
	while not prop.is_held() and frames < 3 * TICKS:
		await tree.process_frame
		frames += 1
		var local := mount.global_transform.orthonormalized().affine_inverse() * prop.global_transform
		max_turn = maxf(max_turn, rad_to_deg(previous.basis.get_rotation_quaternion().angle_to(local.basis.get_rotation_quaternion())))
		previous = local
	var limit := WeaponProp.MAX_GRAB_DEGREES_PER_SECOND / 60.0 + 0.5
	check(prop.is_held() and max_turn <= limit,
		"GR-05: el fusil del otro lado llega a la mano girando %.1f° por fotograma como mucho (tope %.1f°; %d fotogramas)" % [max_turn, limit, frames])


# --- GR-06: de rodillas, para moverse primero se levanta sin desplazarse ---------------------------

func _check_rise_from_knee_to_move() -> void:
	var unit := await _spawn(OPEN_GROUND, Vector3.BACK)
	unit.posture.request(Posture.Stance.CROUCHED)
	await _h.wait_physics(TICKS)
	var start := unit.global_position
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, OPEN_GROUND + Vector3(0, 0, 6)))
	var rise_ticks := roundi(Posture.TRANSITION_SECONDS * TICKS)
	var moved_while_rising := 0.0
	var rising_ticks := 0
	for i in rise_ticks + 30:
		await tree.physics_frame
		if unit.posture.is_rising_to_move():
			rising_ticks += 1
			moved_while_rising = maxf(moved_while_rising, GroundMath.flat_distance(unit.global_position, start))
	check(rising_ticks >= rise_ticks - 2 and moved_while_rising <= 0.01,
		"GR-06: se levanta %d ticks sin desplazarse (%.3f m)" % [rising_ticks, moved_while_rising])
	await _h.wait_physics(30)
	check(unit.locomotion.is_moving and not unit.posture.is_crouched() and GroundMath.flat_distance(unit.global_position, start) > 0.5,
		"GR-06: y después camina")


# --- GR-07: echa a andar desde la guardia subiendo el fusil caminando -------------------------------

func _check_walk_raise() -> void:
	var walker := await _spawn(SOUTH, Vector3.BACK)
	await _h.wait_physics(LOWER_TICKS + 10)
	var raises := walker.fire_control.raise_count
	walker.move_to(NORTH)
	# D177: el traslado ya no encara solo; solicitud explícita, como la de asomo.
	walker.fire_control.hold_aim(_lab.clock.tick + 2 * TICKS)
	var saw_walk_raise := false
	var raising_ticks := 0
	var walk_after := false
	var moved := 0.0
	var start := walker.global_position
	for i in TICKS:
		await tree.physics_frame
		var animation := _animation_of(walker)
		if animation == "walk_raise_low":
			saw_walk_raise = true
			moved = GroundMath.flat_distance(walker.global_position, start)
		elif saw_walk_raise and animation == "walk":
			walk_after = true
		raising_ticks += 1 if walker.fire_control.is_raising() else 0
	check(walker.fire_control.raise_count == raises + 1 and raising_ticks >= RAISE_TICKS - 2,
		"GR-07: al echar a andar sube el fusil (%d ticks subiéndolo)" % raising_ticks)
	check(saw_walk_raise and walk_after and moved > 0.2,
		"GR-07: lo sube caminando («walk_raise_low», %.2f m) y sigue con «walk»" % moved)


# --- GR-08: tendido, sube el fusil con recorrido ------------------------------------------------------

func _check_prone_raise() -> void:
	var unit := await _spawn(OPEN_GROUND, Vector3.BACK)
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(roundi(Posture.PRONE_TRANSITION_SECONDS * TICKS) + 40)
	check(unit.posture.is_prone() and _animation_of(unit) == "prone_idle", "GR-08: tendido en guardia baja («%s»)" % _animation_of(unit))
	unit.fire_control.hold_aim(_lab.clock.tick + 2 * TICKS)
	var saw_raise := false
	for i in TICKS:
		await tree.physics_frame
		saw_raise = saw_raise or _animation_of(unit) == "prone_raise"
	check(saw_raise and _animation_of(unit) == "prone_aim", "GR-08: sube el fusil («prone_raise») y apunta («%s»)" % _animation_of(unit))
	await _h.wait_physics(TICKS / 2)
	var lowered := false
	for i in TICKS:
		await tree.physics_frame
		lowered = lowered or (_animation_of(unit) == "prone_raise" and _player_of(unit).get_playing_speed() < 0.0)
	check(lowered and _animation_of(unit) == "prone_idle", "GR-08: y lo baja al revés («%s»)" % _animation_of(unit))

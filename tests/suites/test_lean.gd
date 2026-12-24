extends TestSuite

## RTS-035 / D134: asomarse inclinado por el canto de una cobertura. Laboratorio de posturas:
## la pared alta (2,5 m) va de x = -2 a x = 2, con su cara del lado azul en z = -10,3. Un azul
## nuevo detrás, a 0,6 m de la cara, mirando hacia +Z (su derecha es -X): el canto oeste le
## queda a la derecha y el este a la izquierda. El rojo B-SOL-01, duro y en alto el fuego, más
## allá del canto.
## D134 también: disciplina de cañón quieto y al disparar, y el doble clic que corre al pulsar.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const SWAP_TICKS: int = roundi(Lean.SWAP_SECONDS * SimulationClock.TICKS_PER_SECOND)
const LEAN_TICKS: int = roundi(Lean.LEAN_SECONDS * SimulationClock.TICKS_PER_SECOND)
const TOUGH_HEALTH: float = 100000.0
const POST_Z: float = LabPosture.POST_Z
const EAST_EDGE: float = 2.0
const WEST_EDGE: float = -2.0
const WALL_FACE_Z: float = LabPosture.WALL_Z - LabPosture.WALL_DEPTH * 0.5
## Más allá del canto este, casi de frente: sin inclinarse no se ve.
const EAST_ENEMY: Vector3 = Vector3(3, 0, 10)
const WEST_ENEMY: Vector3 = Vector3(-3, 0, 10)
const OPEN_GROUND: Vector3 = Vector3(14, 0, -5)

var _h: LabHarness
var _lab: Lab
var _enemy: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_left_lean_with_swap()
	await _h.close_lab()

	await _open()
	await _check_crouched_right_lean()
	await _h.close_lab()

	await _open()
	await _check_no_room()
	await _h.close_lab()

	await _open()
	await _check_peek_leans_at_corner()
	await _h.close_lab()

	await _open()
	await _check_muzzle_discipline_standing()
	await _h.close_lab()

	await _open()
	await _check_run_on_press()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_h.overview_camera()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_lab.care.enabled = false
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier
	_tough(_enemy)
	_hold_fire([_enemy.entity_id], LabField.HOSTILE_FACTION_ID)
	_hold_fire(["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)


func _tough(unit: Soldier) -> void:
	unit.health.max_health = TOUGH_HEALTH
	unit.health.current = TOUGH_HEALTH


func _hold_fire(ids: Array[String], faction_id: String) -> void:
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ids, Vector3.ZERO, "", faction_id)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


func _soldier_at(position: Vector3, facing: Vector3 = Vector3.BACK) -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, position, facing)
	_tough(unit)
	await _h.wait_physics(10)
	return unit


func _place_enemy(position: Vector3) -> void:
	_enemy.global_position = position
	_enemy.face(Vector3.FORWARD)
	await _h.wait_physics(2)


func _active(unit: Soldier) -> String:
	return unit.visual().active_animation()


## Rayo desde los ojos del rojo a `point`: lo primero que toca.
func _ray_from_enemy(point: Vector3) -> Dictionary:
	var exclude: Array[RID] = [_enemy.get_rid()]
	return LineOfFire.cast(_enemy.get_world_3d().direct_space_state, _enemy.get_eye_point(), point, exclude)


func _legs_capsule(unit: Soldier) -> CapsuleShape3D:
	return (unit.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D


# --- LN-01: por la izquierda, de pie: cambio de hombro, inclinación, tiro, vuelta -------------

func _check_left_lean_with_swap() -> void:
	await _place_enemy(EAST_ENEMY)
	var spot := Vector3(EAST_EDGE + CoverVolume.PEEK_BEYOND - Lean.OFFSETS[Posture.Stance.STANDING][&"eye"].x, 0, POST_Z)
	var unit := await _soldier_at(spot)
	check(unit.fire_control.line_blocker(_enemy) == LineOfFire.Blocker.WORLD,
		"LN-01: derecho tras el canto no tiene línea al rojo")
	check(unit.get_facing().cross(Vector3.UP).dot(Vector3.RIGHT) < 0.0, "LN-01: el canto este le queda a la izquierda")
	check(unit.lean.start(-1), "LN-01: empieza a inclinarse a la izquierda")
	var swap_seen := false
	var swap_ticks := 0
	var lean_ticks := 0
	var fired_during_transition := false
	for i in SWAP_TICKS + LEAN_TICKS + 10:
		await tree.physics_frame
		match unit.lean.phase:
			Lean.Phase.SWAP_OUT:
				swap_ticks += 1
				swap_seen = swap_seen or _active(unit) == "swap_out:swap_left"
			Lean.Phase.LEAN_OUT:
				lean_ticks += 1
	check(absi(swap_ticks - SWAP_TICKS) <= 1 and absi(lean_ticks - LEAN_TICKS) <= 1,
		"LN-01: pasa el fusil al hombro izquierdo (%d ticks, esperado %d) y después se inclina (%d, esperado %d)"
		% [swap_ticks, SWAP_TICKS, lean_ticks, LEAN_TICKS])
	check(swap_seen, "LN-01: se ve «swap_left»")
	check(unit.lean.is_leaned() and unit.lean.on_left_shoulder() and _active(unit) == "lean_left_aim",
		"LN-01: inclinado a la izquierda, con «lean_left_aim» (%s)" % _active(unit))
	var eye_shift := (unit.get_eye_point() - unit.global_position).x
	var muzzle_shift := (unit.get_muzzle_point() - unit.global_position).x
	var standing: Dictionary = Lean.OFFSETS[Posture.Stance.STANDING]
	check(is_equal_approx(eye_shift, standing[&"eye"].x) and is_equal_approx(muzzle_shift, standing[&"muzzle"].x),
		"LN-01: los ojos se desplazan %.2f m y la boca %.2f m hacia el canto (%.2f, %.2f)"
		% [standing[&"eye"].x, standing[&"muzzle"].x, eye_shift, muzzle_shift])
	check(unit.get_eye_point().x > EAST_EDGE + 0.1, "LN-01: los ojos quedan más allá del canto (x = %.2f)" % unit.get_eye_point().x)
	var visual_muzzle := unit.visual_muzzle_point()
	check(visual_muzzle.is_finite() and absf((visual_muzzle - unit.global_position).x - muzzle_shift) < 0.12,
		"LN-01: la boca del fusil que se ve va donde la de la simulación (%.2f m a un lado; simulación %.2f)"
		% [(visual_muzzle - unit.global_position).x, muzzle_shift])
	check(unit.fire_control.line_blocker(_enemy) == LineOfFire.Blocker.NONE, "LN-01: inclinado, línea al rojo")
	# Cuerpo físico: piernas estrechas detrás del canto y el tronco inclinado.
	check(unit.torso_collision() != null and is_equal_approx(_legs_capsule(unit).radius, Lean.LEGS_RADIUS),
		"LN-01: el tronco tiene su cápsula y las piernas la suya, más estrecha")
	var head_hit := _ray_from_enemy(unit.get_head_point())
	check(not head_hit.is_empty() and head_hit["collider"] == unit
		and FireControl.hit_zone_of(unit, head_hit["position"]) == "head",
		"LN-01: desde el rojo, la cabeza asomada recibe la bala (zona %s)"
		% (FireControl.hit_zone_of(unit, head_hit["position"]) if not head_hit.is_empty() else "-"))
	# D147: con los modelos importados (ART-010) el pecho se desplaza 0,09 m y los ojos 0,25: con
	# los ojos 0,15 m más allá del canto, el pecho queda a 1 cm de él y un tirador en diagonal ya
	# lo ve. Lo que sigue tapado son las piernas.
	var legs_hit := _ray_from_enemy(unit.global_position + Vector3.UP * 0.6)
	check(not legs_hit.is_empty() and not (legs_hit["collider"] is Soldier),
		"LN-01: las piernas siguen detrás de la pared")
	check(is_equal_approx(unit.fire_control.spread_degrees(),
		unit.weapon.definition.spread_degrees * Lean.SPREAD_FACTOR), "LN-01: inclinado dispersa un 15 % más")

	# Dispara inclinado.
	var shots: Array[Vector3] = []
	var blind: Array[int] = [0]
	# Cada disparo sale con línea desde la boca que tiene al disparar (ya girado hacia el blanco).
	unit.shot_fired.connect(func(from: Vector3, _to: Vector3) -> void:
		shots.append(from)
		blind[0] += 1 if unit.fire_control.line_blocker(_enemy) == LineOfFire.Blocker.WORLD else 0)
	var fire_seen := false
	var ids: Array[String] = [unit.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ids, _enemy.global_position, _enemy.entity_id))
	check(result.accepted_actor_ids == ids, "LN-01: orden de atacar aceptada inclinado (%s)" % [result.rejected_actor_ids])
	for i in TICKS * 2:
		await tree.physics_frame
		fire_seen = fire_seen or _active(unit) == "lean_left_fire"
	check(not shots.is_empty() and absf((shots[0] - unit.global_position).x - muzzle_shift) < 0.01,
		"LN-01: dispara desde la boca inclinada (%d disparos)" % shots.size())
	check(fire_seen, "LN-01: se ve «lean_left_fire»")
	check(blind[0] == 0, "LN-01: ningún disparo inclinado sale con la línea tapada (%d)" % blind[0])
	unit.stop()

	# Vuelve: endereza y devuelve el fusil al hombro derecho.
	unit.lean.stop()
	var back_seen := false
	var swap_back_seen := false
	for i in SWAP_TICKS + LEAN_TICKS + 5:
		await tree.physics_frame
		back_seen = back_seen or _active(unit) == "lean_in:lean_left"
		swap_back_seen = swap_back_seen or _active(unit) == "swap_back:swap_left"
		fired_during_transition = fired_during_transition or (unit.lean.is_transitioning() and unit.fire_control.is_busy())
	check(not unit.lean.is_active() and back_seen and swap_back_seen,
		"LN-01: endereza («lean_left» al revés) y devuelve el fusil («swap_left» al revés)")
	check(unit.torso_collision() == null and is_equal_approx(_legs_capsule(unit).radius, Soldier.BODY_RADIUS)
		and is_equal_approx(_legs_capsule(unit).height, Soldier.BODY_HEIGHT),
		"LN-01: derecho, la cápsula entera otra vez")
	check(is_equal_approx((unit.get_eye_point() - unit.global_position).x, 0.0), "LN-01: los ojos, otra vez sobre los pies")


# --- LN-02: por la derecha, de rodillas, y disparando así -------------------------------------

func _check_crouched_right_lean() -> void:
	await _place_enemy(WEST_ENEMY)
	var reach: float = Lean.OFFSETS[Posture.Stance.CROUCHED][&"eye"].x
	var unit := await _soldier_at(Vector3(WEST_EDGE - CoverVolume.PEEK_BEYOND + reach, 0, POST_Z))
	unit.posture.request(Posture.Stance.CROUCHED)
	await _h.wait_physics(TICKS)
	check(unit.posture.is_crouched() and unit.lean.start(1), "LN-02: de rodillas empieza a inclinarse a la derecha")
	check(unit.lean.phase == Lean.Phase.LEAN_OUT, "LN-02: por la derecha no cambia de hombro")
	unit.posture.request(Posture.Stance.STANDING)
	await _h.wait_physics(LEAN_TICKS + 5)
	check(unit.lean.is_leaned() and unit.posture.is_crouched() and _active(unit) == "crouch_lean_right_aim",
		"LN-02: inclinado de rodillas, «crouch_lean_right_aim»; la postura no cambia mientras (%s)" % _active(unit))
	var eye_shift := (unit.global_position - unit.get_eye_point()).x
	check(is_equal_approx(eye_shift, reach) and unit.get_eye_point().x < WEST_EDGE,
		"LN-02: los ojos, %.2f m hacia el canto, más allá de él" % eye_shift)
	var torso := unit.lean.torso_segment()
	check(is_equal_approx(torso[0].y, Lean.HIPS_HEIGHTS[Posture.Stance.CROUCHED]
			+ Lean.OFFSETS[Posture.Stance.CROUCHED][&"hips"].y)
		and torso[1].x > 0.0, "LN-02: el tronco sale de la cadera de rodillas y se inclina a su derecha")
	check(unit.fire_control.line_blocker(_enemy) == LineOfFire.Blocker.NONE, "LN-02: línea al rojo")
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ids, _enemy.global_position, _enemy.entity_id))
	var fire_seen := false
	for i in TICKS * 2:
		await tree.physics_frame
		fire_seen = fire_seen or _active(unit) == "crouch_lean_right_fire"
	check(fire_seen and unit.fire_control.is_attacking, "LN-02: dispara de rodillas inclinado («crouch_lean_right_fire»)")
	# Moverse: primero vuelve, después se levanta y anda.
	var start := unit.global_position
	var move := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, OPEN_GROUND))
	check(move.accepted_actor_ids == ids, "LN-02: orden de moverse aceptada")
	var moved_while_leaning := false
	var crouched_moving := 0
	for i in TICKS * 2:
		await tree.physics_frame
		if unit.lean.is_active():
			moved_while_leaning = moved_while_leaning or GroundMath.flat_distance(unit.global_position, start) > 0.02
		# El mismo invariante que las pruebas largas: con la marcha suelta, nunca de rodillas.
		if unit.locomotion.is_moving and not unit.locomotion.held and unit.posture.is_crouched():
			crouched_moving += 1
	check(crouched_moving == 0, "LN-02: al enderezarse no da ningún paso de rodillas (%d cuadros)" % crouched_moving)
	check(not moved_while_leaning and not unit.lean.is_active() and unit.locomotion.is_moving
		and GroundMath.flat_distance(unit.global_position, start) > 0.3,
		"LN-02: no anda inclinado; endereza, se levanta y se va")


# --- LN-03: sin sitio para el tronco no se inclina ---------------------------------------------

func _check_no_room() -> void:
	# Mirando a +X, con la cara de la pared a 0,45 m a su derecha.
	var unit := await _soldier_at(Vector3(0, 0, WALL_FACE_Z - 0.45), Vector3.RIGHT)
	check(not unit.lean.can_lean(1) and not unit.lean.start(1), "LN-03: hacia la pared no se inclina (no cabe el tronco)")
	check(unit.lean.can_lean(-1), "LN-03: hacia el otro lado, sí")
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(roundi(Posture.PRONE_TRANSITION_SECONDS * TICKS) + 5)
	check(not unit.lean.can_lean(-1), "LN-03: tendido no se inclina")


# --- LN-04: el asomo autónomo se inclina desde detrás del canto --------------------------------

func _check_peek_leans_at_corner() -> void:
	await _place_enemy(WEST_ENEMY)
	var unit := await _soldier_at(Vector3(-1.0, 0, POST_Z - 1.0))
	var post := _post_near(Vector3(-1.4, 0, POST_Z))
	check(post != null and not post.peek_positions.is_empty(), "LN-04: hay un puesto con asomo junto al canto oeste")
	if post == null:
		return
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post.candidate_id))
	await _wait_until(func() -> bool: return _lab.cover.is_in_cover(unit), TICKS * 6)
	_lab.peek.enabled = true
	check(_lab.peek.try_observe(unit, post), "LN-04: empieza a asomarse a mirar")
	var max_x := -INF
	var eye_min_x := INF
	var leaned := false
	var saw_enemy := false
	for i in TICKS * 8:
		await tree.physics_frame
		max_x = maxf(max_x, -unit.global_position.x)
		if unit.lean.is_leaned():
			leaned = true
			eye_min_x = minf(eye_min_x, unit.get_eye_point().x)
			saw_enemy = saw_enemy or unit.memory.records().any(func(record: ThreatRecord) -> bool:
				return record.entity_id == _enemy.entity_id and record.is_visible)
		if leaned and not _lab.peek.is_peeking(unit.entity_id):
			break
	# JUG-039: el primer asomo a observar es de solo la cabeza; si ve al rojo, sigue el completo.
	check(leaned and unit.lean.leaned_count in [1, 2], "LN-04: se inclina por el canto (%d veces)" % unit.lean.leaned_count)
	check(max_x < -WEST_EDGE - 0.05, "LN-04: los pies nunca pasan del canto (x mínima %.2f)" % -max_x)
	check(eye_min_x < WEST_EDGE, "LN-04: inclinado, los ojos asoman (x = %.2f)" % eye_min_x)
	check(saw_enemy, "LN-04: inclinado ve al rojo")
	check(not _lab.peek.is_peeking(unit.entity_id) and not unit.lean.is_active() and _lab.cover.is_in_cover(unit),
		"LN-04: vuelve derecho a su puesto")
	# Suprimido (sin inmovilizar), de rodillas.
	await _h.wait_physics(roundi(PeekController.COOLDOWN_SECONDS * TICKS) + 5)
	_lab.suppression.add_pressure(unit, 0.5)
	check(unit.suppression.is_suppressed() and not unit.suppression.is_pinned(), "LN-04: suprimido, sin inmovilizar")
	check(_lab.peek.try_observe(unit, post), "LN-04: suprimido también se asoma")
	var crouched_lean := false
	for i in TICKS * 4:
		await tree.physics_frame
		crouched_lean = crouched_lean or (unit.lean.is_leaned() and unit.lean.stance == Posture.Stance.CROUCHED)
	check(crouched_lean, "LN-04: suprimido, se asoma de rodillas")


func _post_near(point: Vector3) -> CoverCandidate:
	var best: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(point, 1.0):
		if best == null or GroundMath.flat_distance(candidate.position, point) < GroundMath.flat_distance(best.position, point):
			best = candidate
	return best


func _wait_until(condition: Callable, max_frames: int) -> void:
	for i in max_frames:
		if condition.call():
			return
		await tree.physics_frame


# --- MD-03, MD-04: disciplina de cañón quieto y al disparar ------------------------------------

func _check_muzzle_discipline_standing() -> void:
	await _place_enemy(OPEN_GROUND + Vector3(0, 0, 20))
	var back := await _soldier_at(OPEN_GROUND)
	var front := await _soldier_at(OPEN_GROUND + Vector3(0, 0, 2.0))
	await _h.wait_physics(20)
	check(back.scan.masked and back.scan.mask_ally == front, "MD-03: quieto, con un compañero 2 m delante, guardia alta")
	check(not back.fire_control.is_shouldered() and back.visual().carry() == SoldierVisual.Carry.HIGH,
		"MD-03: el fusil no está al hombro y se ve en guardia alta")
	var bearing := back.get_facing().signed_angle_to(front.global_position - back.global_position, Vector3.UP)
	check(absf(back.scan.yaw - bearing) > atan2(ScanSweep.BODY_HALF_WIDTH, 2.0),
		"MD-03: la mirada, por el costado del compañero (%.0f°)" % rad_to_deg(back.scan.yaw))
	# El de delante, a 0,3 m de la línea al rojo: no se le dispara.
	front.global_position = back.global_position.lerp(_enemy.global_position, 0.15) + Vector3(0.3, 0, 0)
	await _h.wait_physics(2)
	check(back.fire_control.attack_blocker(_enemy) == "otra unidad en la línea de tiro",
		"MD-04: un compañero a 0,3 m de la línea, no dispara («%s»)" % back.fire_control.attack_blocker(_enemy))
	front.global_position = back.global_position + Vector3(2.0, 0, 0)
	await _h.wait_physics(10)
	check(back.fire_control.attack_blocker(_enemy).is_empty() and not back.scan.masked,
		"MD-04: apartado, la línea queda libre y el fusil vuelve al hombro")


# --- RUN-03: el doble clic corre al pulsar, por la misma ruta -----------------------------------

func _check_run_on_press() -> void:
	var unit := await _soldier_at(OPEN_GROUND)
	_lab.selection.select_at(_h.screen_of(unit.global_position + Vector3.UP), false)
	await _h.wait_physics(2)
	var screen := _h.screen_of(OPEN_GROUND + Vector3(0, 0, 14))
	_h.click(screen, false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(10)
	check(unit.locomotion.is_moving and not unit.locomotion.is_sprinting(), "RUN-03: el clic, al paso")
	var path_target := unit.agent.target_position
	_right_button(screen, true, true)
	await _h.wait_physics(2)
	check(unit.locomotion.is_sprinting(), "RUN-03: al pulsar el segundo clic ya corre (sin soltar)")
	check(GroundMath.flat_distance(unit.agent.target_position, path_target) < 0.01,
		"RUN-03: sigue la misma ruta (no la vuelve a empezar)")
	_right_button(screen, false, false)
	await _h.wait_physics(5)
	check(unit.locomotion.is_sprinting(), "RUN-03: al soltar sigue corriendo")


func _right_button(position: Vector2, pressed: bool, double_click: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.double_click = double_click
	event.position = position
	event.global_position = position
	_lab.get_viewport().push_input(event)

extends TestSuite

## RTS-017 (D116): fuego en marcha. Quien avanza con una orden de moverse y ve a un enemigo
## por delante le dispara caminando (paso WALK_FIRE_SPEED, animación `walk_aim`, cuerpo hacia
## el blanco) sin dejar la orden; al perderlo vuelve a trotar. Con alto el fuego, o con el
## enemigo detrás, no dispara en marcha.
## Laboratorio de posturas: el rojo B-SOL-01 al descubierto en (0, 0, 20); un azul nuevo
## avanza por el este (x = 14), fuera de las paredes. Nadie más dispara (alto el fuego).

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const TOUGH_HEALTH: float = 100000.0
const SOUTH: Vector3 = Vector3(14, 0, -22)
const NORTH: Vector3 = Vector3(14, 0, 8)
## Margen sobre el tope de paso (la evitación y el redondeo).
const SPEED_SLACK: float = 0.05

var _h: LabHarness
var _lab: Lab
var _enemy: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_walk_fire_then_trot()
	await _h.close_lab()

	await _open()
	await _check_hold_fire()
	await _h.close_lab()

	await _open()
	await _check_target_behind()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = true
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier
	_enemy.health.max_health = TOUGH_HEALTH
	_enemy.health.current = TOUGH_HEALTH
	_hold_fire(["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)
	_hold_fire([_enemy.entity_id], LabField.HOSTILE_FACTION_ID)


func _hold_fire(ids: Array[String], faction_id: String) -> void:
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ids, Vector3.ZERO, "", faction_id)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	var result := _lab.dispatcher.submit(command)
	check(result.accepted_actor_ids.size() == ids.size(), "alto el fuego para %s (%s)" % [ids, result.reason_by_actor])


func _walker(from: Vector3, facing: Vector3) -> Soldier:
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, from, facing)
	await _h.wait_physics(30)
	return walker


func _move(walker: Soldier, to: Vector3) -> CommandResult:
	var ids: Array[String] = [walker.entity_id]
	return _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, to))


func _animation_of(unit: Soldier) -> StringName:
	var player := unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	return player.current_animation if player != null else &""


# --- MF-01: dispara caminando, sigue la orden y, sin blanco, vuelve a trotar ----------------------

func _check_walk_fire_then_trot() -> void:
	var walker := await _walker(SOUTH, Vector3.BACK)
	var outcome := [-1]
	var result := _move(walker, NORTH)
	# Después de la orden: el ataque que el fuego autónomo le dio quieto termina SUPERSEDED.
	walker.order_finished.connect(func(_id: String, kind: OrderOutcome.Kind) -> void: outcome[0] = kind)
	check(result.accepted_actor_ids == [walker.entity_id], "MF-01: orden de moverse aceptada (%s)" % [result.reason_by_actor])
	var moving_shots := [0]
	var firing_ticks := 0
	var max_firing_speed := 0.0
	var facing_error := 0.0
	var walk_aim_frames := 0
	walker.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		if walker.locomotion.is_moving:
			moving_shots[0] += 1)
	for i in 6 * TICKS:
		await tree.physics_frame
		if walker.fire_control.is_firing_on_move():
			firing_ticks += 1
			max_firing_speed = maxf(max_firing_speed, GroundMath.flat(walker.velocity).length())
			var toward := GroundMath.flat(_enemy.global_position - walker.global_position).normalized()
			if firing_ticks > 10:
				facing_error = maxf(facing_error, rad_to_deg(walker.get_facing().angle_to(toward)))
				walk_aim_frames += 1 if _animation_of(walker) == SoldierVisual.WALK_AIM_ANIMATION else 0
		if moving_shots[0] >= 8:
			break
	check(moving_shots[0] >= 8 and walker.locomotion.is_moving and _lab.moving_fire.engage_count >= 1,
		"MF-01: dispara %d veces sin pararse (%d ticks en marcha disparando)" % [moving_shots[0], firing_ticks])
	check(max_firing_speed <= FireControl.WALK_FIRE_SPEED + SPEED_SLACK,
		"MF-01: mientras dispara camina a %.2f m/s como mucho (tope %.1f)" % [max_firing_speed, FireControl.WALK_FIRE_SPEED])
	check(facing_error <= 5.0, "MF-01: el cuerpo mira al blanco mientras camina (desvío máximo %.1f°)" % facing_error)
	check(walk_aim_frames > 0 and walk_aim_frames >= firing_ticks - 10 - 20,
		"MF-01: se ve «walk_aim» (%d de %d fotogramas)" % [walk_aim_frames, firing_ticks - 10])
	check(walker.fire_control.is_busy() == false and _lab.dispatcher.order_kind(walker.entity_id) == "MOVE",
		"MF-01: no es una orden de fuego: sigue la de moverse")
	# Sin blanco (cae), deja de disparar y vuelve al trote.
	_enemy.health.max_health = 100.0
	_enemy.health.current = 100.0
	_lab.wound_soldier(_enemy, Lab.Casualty.DOWNED)
	var top_speed := 0.0
	# D177: retención + bajada física antes de volver a acelerar al trote.
	for i in TICKS + roundi(WeaponComponent.CARRY_SECONDS * TICKS) + 30:
		await tree.physics_frame
		top_speed = maxf(top_speed, GroundMath.flat(walker.velocity).length())
	check(not walker.fire_control.is_firing_on_move() and walker.locomotion.pace_limit == INF \
			and not walker.locomotion.heading.is_finite(),
		"MF-01: sin blanco deja de disparar en marcha")
	check(top_speed >= Locomotion.MOVE_SPEED - 0.2 and walker.locomotion.is_moving,
		"MF-01: y sigue trotando (%.2f m/s)" % top_speed)
	for i in 20 * TICKS:
		if outcome[0] >= 0:
			break
		await tree.physics_frame
	check(outcome[0] == OrderOutcome.Kind.ARRIVED, "MF-01: llega al destino (%s)" % [outcome[0]])


# --- MF-02: con alto el fuego no dispara en marcha --------------------------------------------

func _check_hold_fire() -> void:
	var walker := await _walker(SOUTH, Vector3.BACK)
	_hold_fire([walker.entity_id], Lab.FACTION_ID)
	_move(walker, NORTH)
	var shots := [0]
	walker.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[0] += 1)
	await _h.wait_physics(4 * TICKS)
	check(shots[0] == 0 and not walker.fire_control.is_firing_on_move() and walker.locomotion.is_moving,
		"MF-02: con alto el fuego camina sin disparar (%d disparos)" % shots[0])


# --- MF-03: al enemigo de detrás no se le dispara caminando ----------------------------------

func _check_target_behind() -> void:
	var walker := await _walker(NORTH, Vector3.FORWARD)
	_move(walker, SOUTH)
	var shots := [0]
	walker.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[0] += 1)
	var arc_ok := true
	for i in 4 * TICKS:
		await tree.physics_frame
		if walker.fire_control.is_firing_on_move():
			arc_ok = false
	check(shots[0] == 0 and arc_ok and walker.locomotion.is_moving,
		"MF-03: con el enemigo detrás sigue su marcha sin disparar (%d disparos)" % shots[0])

extends TestSuite

## JUG-005 (D171): parada con inercia. Laboratorio de posturas, en el campo abierto del este
## (x = 14), con todos los servicios autónomos apagados:
## - STOP-01: al paso, STOP frena en unos pasos sin pasar de DECELERATION;
## - STOP-02: esprintando, frena más largo y con pasos (`walk_low` reproduciéndose);
## - STOP-03: frenando no entra en el espacio personal de un compañero;
## - STOP-04: una orden de moverse durante la frenada sigue desde la velocidad que lleva;
## - STOP-05: si cae frenando, se para en el acto;
## - STOP-06: frenando no se agacha (la postura espera a que pare);
## - STOP-07: ATTACK en marcha frena, encarado, y dispara;
## - STOP-08: sin inercia, la parada es inmediata como antes.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const OPEN_GROUND: Vector3 = Vector3(14, 0, -12)
const RUN_IN: float = 25.0
const MAX_FRAMES: int = 60 * 6
## Margen sobre DECELERATION por paso (la evitación y el paso físico redondean).
const DECELERATION_TOLERANCE: float = 1.05

var _h: LabHarness
var _lab: Lab


func run() -> void:
	var original_inertia := Locomotion.inertia_enabled
	Locomotion.inertia_enabled = true
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_run_stop()
	await _check_sprint_stop()
	await _check_reorder()
	await _check_posture_waits()
	await _h.close_lab()
	await _open()
	await _check_down_while_braking()
	await _h.close_lab()
	await _open()
	await _check_no_inertia()
	await _h.close_lab()

	await _open()
	await _check_personal_space()
	await _h.close_lab()

	await _open()
	await _check_attack_on_the_move()
	await _h.close_lab()
	await _open()
	await _check_wall_and_pause()
	await _h.close_lab()
	await _open()
	await _check_superseded_callback()
	await _h.close_lab()
	await _h.dispose()
	Locomotion.inertia_enabled = original_inertia


func _open() -> void:
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.postures, _lab.autonomous_cover, _lab.peek,
			_lab.contact_search, _lab.care]:
		service.set("enabled", false)


func _soldier_at(position: Vector3, faction: String = Lab.FACTION_ID) -> Soldier:
	var unit := _lab.spawn_soldier(faction, position, Vector3.BACK)
	await _h.wait_physics(10)
	return unit


func _move(unit: Soldier, to: Vector3, parameters: Dictionary = {}) -> CommandResult:
	var command := _h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], to)
	command.parameters = parameters
	return _lab.dispatcher.submit(command)


func _speed(unit: Soldier) -> float:
	return GroundMath.flat(unit.velocity).length()


## Lo pone en marcha hacia +z y espera a que vaya a `speed` (o el tope de cuadros).
func _get_going(unit: Soldier, speed: float, parameters: Dictionary = {}) -> void:
	_move(unit, unit.global_position + Vector3(0, 0, RUN_IN), parameters)
	var frames := 0
	while _speed(unit) < speed - 0.05 and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
	# Unos cuadros a velocidad de crucero.
	await _h.wait_physics(10)


func _stop(unit: Soldier) -> CommandResult:
	return _lab.dispatcher.submit(_h.command(Command.Kind.STOP, [unit.entity_id] as Array[String]))


## Frena hasta parar y devuelve {distance, seconds, worst_deceleration, low_frames, low_playing, frames}.
func _measure_braking(unit: Soldier) -> Dictionary:
	var from := unit.global_position
	var player := unit.visual().find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var last := _speed(unit)
	var worst := 0.0
	var frames := 0
	var low := 0
	var playing := 0
	var slow_run := 0
	var fast_walk := 0
	var delta := 1.0 / Engine.physics_ticks_per_second
	while unit.locomotion.is_braking() and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
		var now := _speed(unit)
		worst = maxf(worst, (last - now) / delta)
		last = now
		if unit.locomotion.is_braking():
			# JUG-035 (D218): desde la carrera, los pasos de la frenada son el clip de frenada.
			var stepping := StringName(unit.visual().active_animation())
			low += 1 if stepping == SoldierVisual.WALK_LOW_ANIMATION or stepping in SoldierVisual.BRAKE_ANIMATIONS.values() else 0
			playing += 1 if player.is_playing() and player.current_animation == unit.visual().active_animation() else 0
			if frames > 2:
				var measured := unit.visual().measured_speed()
				slow_run += 1 if StringName(unit.visual().active_animation()) in SoldierVisual.RUN_CLIPS and measured < SoldierVisual.RUN_CLIP_EXIT_SPEED - 0.05 else 0
				fast_walk += 1 if unit.visual().active_animation() == "walk_low" and measured > SoldierVisual.RUN_CLIP_SPEED + 0.05 else 0
	return {"distance": GroundMath.flat_distance(from, unit.global_position), "seconds": frames * delta,
		"worst_deceleration": worst, "low_frames": low, "low_playing": playing, "frames": frames,
		"slow_run": slow_run, "fast_walk": fast_walk}


# --- STOP-01 -------------------------------------------------------------------------------------

func _check_run_stop() -> void:
	var unit := await _soldier_at(OPEN_GROUND + Vector3(-3, 0, 0))
	await _get_going(unit, Locomotion.MOVE_SPEED)
	var speed := _speed(unit)
	var result := _stop(unit)
	check(result.accepted_actor_ids == [unit.entity_id] and not unit.locomotion.is_moving,
		"STOP-01: la orden de alto se cumple al momento")
	check(unit.locomotion.is_braking() and _speed(unit) > speed * 0.9,
		"STOP-01: no se clava (frenando a %.2f m/s, iba a %.2f)" % [_speed(unit), speed])
	var braking := await _measure_braking(unit)
	check(braking["distance"] >= 0.4 and braking["distance"] <= 0.9,
		"STOP-01: frena en %.2f m desde %.2f m/s (0,4–0,9)" % [braking["distance"], speed])
	check(braking["seconds"] <= 0.6, "STOP-01: parado en %.2f s (≤ 0,6)" % braking["seconds"])
	check(braking["worst_deceleration"] <= Locomotion.DECELERATION * DECELERATION_TOLERANCE,
		"STOP-01: deceleración máxima %.1f m/s² (≤ %.1f)" % [braking["worst_deceleration"], Locomotion.DECELERATION])
	# La presentación va un cuadro por detrás de la física al empezar.
	check(braking["low_playing"] >= braking["frames"] - 2 and braking["low_frames"] > 0,
		"STOP-01: da pasos mientras frena (%d de %d cuadros con ciclo reproduciéndose)" % [braking["low_playing"],
			braking["frames"] - 1])
	check(_speed(unit) == 0.0 and not unit.locomotion.is_braking(), "STOP-01: al final, quieto")


# --- STOP-02 -------------------------------------------------------------------------------------

func _check_sprint_stop() -> void:
	var unit := await _soldier_at(OPEN_GROUND + Vector3(0, 0, 0))
	await _get_going(unit, Locomotion.SPRINT_SPEED, {Command.SPRINT_PARAMETER: true})
	var speed := _speed(unit)
	_stop(unit)
	var braking := await _measure_braking(unit)
	check(braking["distance"] >= 1.2 and braking["distance"] <= 2.4,
		"STOP-02: esprintando frena en %.2f m desde %.2f m/s (1,2–2,4)" % [braking["distance"], speed])
	check(braking["low_playing"] >= braking["frames"] - 2,
		"STOP-02: con pasos mientras frena (%d de %d cuadros)" % [braking["low_playing"], braking["frames"]])
	check(braking["slow_run"] == 0 and braking["fast_walk"] == 0,
		"STOP-02: los clips respetan la velocidad (carrera lenta %d, paso demasiado rápido %d)" % [braking["slow_run"], braking["fast_walk"]])


# --- STOP-03 -------------------------------------------------------------------------------------

func _check_personal_space() -> void:
	var mate := await _soldier_at(OPEN_GROUND + Vector3(0, 0, 9))
	var unit := await _soldier_at(OPEN_GROUND)
	_move(unit, OPEN_GROUND + Vector3(0, 0, 20), {Command.SPRINT_PARAMETER: true})
	var frames := 0
	while GroundMath.flat_distance(unit.global_position, mate.global_position) > 1.6 and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
	var speed := _speed(unit)
	_stop(unit)
	var closest := INF
	frames = 0
	while (unit.locomotion.is_braking() or frames < 10) and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
		closest = minf(closest, GroundMath.flat_distance(unit.global_position, mate.global_position))
	check(speed > 2.0, "STOP-03: iba deprisa hacia el compañero (%.2f m/s)" % speed)
	check(closest >= Locomotion.PERSONAL_SPACE - 0.02,
		"STOP-03: frenando no se le echa encima (%.2f m, espacio %.2f)" % [closest, Locomotion.PERSONAL_SPACE])


# --- STOP-04 -------------------------------------------------------------------------------------

func _check_reorder() -> void:
	var unit := await _soldier_at(OPEN_GROUND + Vector3(3, 0, 0))
	await _get_going(unit, Locomotion.MOVE_SPEED)
	_stop(unit)
	await _h.wait_physics(5)
	var braking_speed := _speed(unit)
	var was_braking := unit.locomotion.is_braking()
	_move(unit, unit.global_position + Vector3(0, 0, 10))
	await tree.physics_frame
	check(was_braking and unit.locomotion.is_moving and not unit.locomotion.is_braking(),
		"STOP-04: la orden nueva toma el relevo de la frenada")
	check(_speed(unit) >= braking_speed - Locomotion.DECELERATION / 60.0 - 0.01,
		"STOP-04: sigue desde la velocidad que llevaba (%.2f → %.2f m/s)" % [braking_speed, _speed(unit)])
	_stop(unit)
	await _measure_braking(unit)


# --- STOP-05 -------------------------------------------------------------------------------------

func _check_down_while_braking() -> void:
	var unit := await _soldier_at(OPEN_GROUND)
	await _get_going(unit, Locomotion.SPRINT_SPEED, {Command.SPRINT_PARAMETER: true})
	_stop(unit)
	await _h.wait_physics(3)
	var was_braking := unit.locomotion.is_braking()
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", 100.0, _lab.clock.tick)
	event.hit_zone = "body"
	_lab.damage.apply(event)
	var at := unit.global_position
	await _h.wait_physics(5)
	check(was_braking and not unit.is_capable(), "STOP-05: cae frenando")
	check(not unit.locomotion.is_braking() and GroundMath.flat_distance(at, unit.global_position) < 0.01,
		"STOP-05: al caer se para en el acto (%.2f m)" % GroundMath.flat_distance(at, unit.global_position))


# --- STOP-06 -------------------------------------------------------------------------------------

func _check_posture_waits() -> void:
	var unit := await _soldier_at(OPEN_GROUND + Vector3(-6, 0, 0))
	await _get_going(unit, Locomotion.SPRINT_SPEED, {Command.SPRINT_PARAMETER: true})
	_stop(unit)
	await tree.physics_frame
	unit.posture.request(Posture.Stance.CROUCHED)
	check(unit.locomotion.is_braking() and unit.posture.target_stance == Posture.Stance.STANDING,
		"STOP-06: frenando no se agacha")
	check(not unit.lean.can_lean(1) and not unit.lean.can_lean(-1), "STOP-06: frenando no se inclina")
	await _measure_braking(unit)
	unit.posture.request(Posture.Stance.CROUCHED)
	check(unit.posture.target_stance == Posture.Stance.CROUCHED, "STOP-06: ya parado, sí se agacha")
	unit.posture.request(Posture.Stance.STANDING)
	await _h.wait_physics(60)


# --- STOP-07 -------------------------------------------------------------------------------------

func _check_attack_on_the_move() -> void:
	var enemy := await _soldier_at(OPEN_GROUND + Vector3(-10, 0, 28), "B")
	var unit := await _soldier_at(OPEN_GROUND)
	await _get_going(unit, Locomotion.MOVE_SPEED)
	var shots: Array[int] = [0]
	var moving_shots: Array[int] = [0]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		shots[0] += 1
		moving_shots[0] += 1 if unit.locomotion.is_braking() else 0)
	var initial_yaw := unit.rotation.y
	var from := unit.global_position
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, [unit.entity_id] as Array[String],
		enemy.global_position, enemy.entity_id))
	check(result.accepted_actor_ids == [unit.entity_id], "STOP-07: orden de atacar aceptada en marcha (%s)" % [result.rejected_actor_ids])
	check(unit.locomotion.is_braking(), "STOP-07: frena en vez de clavarse")
	var aim := 0
	var yaw_change := 0.0
	var frames := 0
	while unit.locomotion.is_braking() and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
		var clip := StringName(unit.visual().active_animation())
		# JUG-035 (D218): o frenando con el fusil al hombro.
		aim += 1 if clip == SoldierVisual.WALK_AIM_ANIMATION or clip == SoldierVisual.BRAKE_ANIMATIONS[true] else 0
		if unit.locomotion.is_braking():
			yaw_change = maxf(yaw_change, absf(angle_difference(initial_yaw, unit.rotation.y)))
	var distance := GroundMath.flat_distance(from, unit.global_position)
	check(distance >= 0.4 and distance <= 0.9, "STOP-07: frena en %.2f m" % distance)
	check(frames > 5 and aim > 0, "STOP-07: prepara el arma al bajar de velocidad («walk_aim» o «brake_aim» %d de %d cuadros)" % [aim, frames])
	check(yaw_change < 0.01 and moving_shots[0] == 0, "STOP-07: frena sin girar ni disparar antes de estar estable")
	frames = 0
	while shots[0] == 0 and frames < 60 * 4:
		await tree.physics_frame
		frames += 1
	check(shots[0] > 0, "STOP-07: dispara")
	unit.stop()
	# La supresión también espera la frenada y conserva su plazo original.
	await _get_going(unit, Locomotion.MOVE_SPEED)
	var suppression := _h.command(Command.Kind.SUPPRESS, [unit.entity_id] as Array[String], unit.global_position + Vector3(8, 0, 5))
	var accepted := _lab.dispatcher.submit(suppression)
	check(accepted.accepted_actor_ids == [unit.entity_id] and unit.locomotion.is_braking(), "STOP-07b: supresión aceptada mientras frena")
	var deadline := unit.fire_control.suppress_until_tick
	var prior_shots := shots[0]
	await _measure_braking(unit)
	await _h.wait_physics(60)
	check(moving_shots[0] == 0 and shots[0] > prior_shots and unit.fire_control.suppress_until_tick == deadline,
		"STOP-07b: suprime después de frenar sin extender el plazo")
	unit.stop()


# --- STOP-08 -------------------------------------------------------------------------------------

func _check_no_inertia() -> void:
	var unit := await _soldier_at(OPEN_GROUND)
	var before := Locomotion.inertia_enabled
	Locomotion.inertia_enabled = false
	await _get_going(unit, Locomotion.MOVE_SPEED)
	_stop(unit)
	check(not unit.locomotion.is_braking() and _speed(unit) == 0.0, "STOP-08: sin inercia, parada inmediata")
	Locomotion.inertia_enabled = before


func _check_wall_and_pause() -> void:
	var unit := await _soldier_at(Vector3(0, 0, -17))
	# La pared alta existente empieza en z=-10,3. Arrancar hacia ella y frenar tarde.
	unit.locomotion.move_to(Vector3(0, 0, -8), Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	await _h.wait_physics(42)
	_stop(unit)
	check(unit.locomotion.is_braking(), "STOP-10: inicia frenada frente a pared")
	var at := unit.global_position
	var speed := _speed(unit)
	tree.paused = true
	for frame in 8:
		await tree.process_frame
	check(unit.global_position.is_equal_approx(at) and is_equal_approx(_speed(unit), speed), "STOP-10: pausa conserva posición y velocidad de frenada")
	tree.paused = false
	await _measure_braking(unit)
	check(unit.global_position.z < -10.3 and not unit.locomotion.is_braking(), "STOP-10: termina ante la pared sin atravesarla")


func _check_superseded_callback() -> void:
	var unit := await _soldier_at(OPEN_GROUND)
	await _get_going(unit, Locomotion.MOVE_SPEED)
	# Un oyente que cancela por incapacidad no puede ser deshecho al volver de _finish.
	unit.locomotion.move_finished.connect(func(_outcome: OrderOutcome.Kind) -> void:
		unit.locomotion.stop(OrderOutcome.Kind.ACTOR_DOWN), CONNECT_ONE_SHOT)
	_stop(unit)
	check(not unit.locomotion.is_braking() and _speed(unit) == 0.0, "STOP-11: cancelación desde move_finished no resucita la frenada")

extends TestSuite

## JUG-034 (F2-6): el cuerpo se inclina con la aceleración real (BodyLean). Un azul trota por el
## carril este del laboratorio de posturas (x = 14), sin enemigos que disparen ni a la vista.
## - BL-01: al arrancar, hacia delante.
## - BL-02: al frenar para llegar (D169), hacia atrás.
## - BL-03: al torcer a la derecha, hacia dentro (la derecha).
## - BL-04: parado, vuelve a cero y el modificador se apaga. Trotando apuntando, el pecho no se
##   inclina: el fusil sigue sobre la línea de tiro.
## - BL-05 (JUG-035): trotando en guardia baja, al llegar se ve el clip de frenada (`brake`) mientras
##   frena, siempre hacia delante, lo termina ya parado y después queda en reposo.
## - BL-06 (JUG-035): trotando apuntando, la frenada es `brake_aim` y el fusil sigue al hombro.
## - BL-07 (JUG-035): el punto de la frenada (`brake_fraction`) baja con la velocidad, de 0 a 1.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const FROM: Vector3 = Vector3(14, 0, -22)
const TO: Vector3 = Vector3(14, 0, -10)
## Mirando hacia +z, la derecha es -x.
const TURN_TO: Vector3 = Vector3(9, 0, -14)
## Grados de inclinación que cuentan como inclinarse (y como «en cero» al revés).
const CLEAR_DEGREES: float = 3.0
const ZERO_DEGREES: float = 0.05
## Lo más que se inclina el pecho apuntando (grados): lo que se mueve el pecho en el ciclo de paso.
const AIM_CHEST_DEGREES: float = 1.0

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	# La cámara del laboratorio está lejos: sin esto no se inclina por tamaño en pantalla.
	var lod := SoldierVisual.animation_lod_enabled
	SoldierVisual.animation_lod_enabled = false
	for check_step: Callable in [_check_start_and_stop, _check_turn, _check_aiming_chest,
			_check_brake.bind("", "BL-05"), _check_brake.bind(Command.GAIT_TACTICAL, "BL-06")]:
		await _open()
		await check_step.call()
		await _h.close_lab()
	SoldierVisual.animation_lod_enabled = lod
	_check_brake_fraction()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false


func _move(unit: Soldier, to: Vector3, gait: String = "") -> void:
	var command := _h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], to)
	if not gait.is_empty():
		command.parameters[Command.GAIT_PARAMETER] = gait
	_lab.dispatcher.submit(command)


func _walker() -> Soldier:
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, FROM, Vector3.BACK)
	await _h.wait_physics(30)
	return walker


func _check_start_and_stop() -> void:
	var walker: Soldier = await _walker()
	var lean := walker.visual().body_lean()
	_move(walker, TO)
	var forward := 0.0
	var backward := 0.0
	var arrived := false
	walker.locomotion.move_finished.connect(func(_kind: OrderOutcome.Kind) -> void: arrived = true)
	var braking_frames := 0
	var backward_while_braking := 0.0
	for frame in 8 * TICKS:
		await tree.process_frame
		var pitch := lean.tilt_degrees().x
		forward = maxf(forward, pitch)
		backward = minf(backward, pitch)
		if lean.acceleration().dot(walker.get_facing()) < -2.0:
			braking_frames += 1
			backward_while_braking = minf(backward_while_braking, pitch)
		if arrived and not walker.locomotion.is_braking() and frame > TICKS:
			break
	check(forward >= CLEAR_DEGREES and forward <= BodyLean.MAX_PITCH_DEGREES + 0.01,
		"BL-01: al arrancar se inclina hacia delante (%.1f°, tope %.0f°)" % [forward, BodyLean.MAX_PITCH_DEGREES])
	check(braking_frames > 0 and backward_while_braking <= -CLEAR_DEGREES,
		"BL-02: al frenar para llegar se inclina hacia atrás (%.1f°, %d cuadros frenando)" % [backward_while_braking, braking_frames])
	var settled := INF
	for frame in 2 * TICKS:
		await tree.process_frame
		settled = absf(lean.tilt_degrees().x) + absf(lean.tilt_degrees().y)
		if not lean.active:
			break
	check(settled <= ZERO_DEGREES and not lean.active,
		"BL-04: parado, vuelve a cero y se apaga (%.2f°, activo: %s)" % [settled, lean.active])


func _check_turn() -> void:
	var walker: Soldier = await _walker()
	var lean := walker.visual().body_lean()
	_move(walker, TO)
	await _h.wait_physics(TICKS + TICKS / 2)
	_move(walker, TURN_TO)
	var roll := 0.0
	var agreeing := 0
	var leaning := 0
	for frame in TICKS:
		await tree.process_frame
		var tilt := lean.tilt_degrees()
		roll = maxf(roll, tilt.y)
		if tilt.length() >= CLEAR_DEGREES:
			leaning += 1
			var facing := walker.get_facing()
			var toward := facing * tilt.x + facing.cross(Vector3.UP).normalized() * tilt.y
			agreeing += 1 if toward.dot(lean.acceleration()) > 0.0 else 0
	check(roll >= CLEAR_DEGREES and roll <= BodyLean.MAX_ROLL_DEGREES + 0.01,
		"BL-03: al torcer a la derecha se inclina hacia dentro (%.1f°, tope %.0f°)" % [roll, BodyLean.MAX_ROLL_DEGREES])
	check(leaning > 0 and agreeing == leaning,
		"BL-03: siempre hacia donde acelera (%d de %d cuadros inclinado)" % [agreeing, leaning])
	walker.locomotion.stop()


## Trotando apuntando, la inclinación de la columna no llega al pecho: se compara la inclinación
## del pecho respecto a la cadera con BodyLean y, en la misma arrancada repetida, sin él.
func _check_aiming_chest() -> void:
	var with_lean: Dictionary = await _aimed_start(true)
	await _h.close_lab()
	await _open()
	var without: Dictionary = await _aimed_start(false)
	check(with_lean["lean"] >= CLEAR_DEGREES,
		"BL-04: trotando apuntando la columna se inclina (%.1f°)" % with_lean["lean"])
	# Solo los cuadros con el fusil ya al hombro (mientras lo sube, el pecho sí se inclina).
	var worst := 0.0
	var frames := 0
	for i in mini(with_lean["chest"].size(), without["chest"].size()):
		if float(with_lean["aim"][i]) < 0.99:
			continue
		frames += 1
		worst = maxf(worst, absf(float(with_lean["chest"][i]) - float(without["chest"][i])))
	check(frames > 0 and worst <= AIM_CHEST_DEGREES,
		"BL-04: apuntando, el pecho no se inclina (diferencia máxima %.2f° en %d cuadros)" % [worst, frames])


## Arrancada trotando apuntando: la inclinación hacia delante del pecho (grados, respecto a la
## vertical, en el frente del cuerpo) y el reparto de BodyLean en cada cuadro de los primeros
## 0,8 s, y la mayor inclinación de BodyLean.
func _aimed_start(lean_enabled: bool) -> Dictionary:
	BodyLean.enabled = lean_enabled
	var walker: Soldier = await _walker()
	var skeleton := walker.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var chest := skeleton.find_bone(BodyLean.CHEST_BONE)
	var result := {"chest": [], "aim": [], "lean": 0.0}
	var on_pose := func() -> void:
		var up := (skeleton.global_basis * skeleton.get_bone_global_pose(chest).basis).y.normalized()
		result["chest"].append(rad_to_deg(asin(clampf(up.dot(walker.get_facing()), -1.0, 1.0))))
		result["aim"].append(walker.visual().body_lean().aim_share())
		result["lean"] = maxf(result["lean"], walker.visual().body_lean().tilt_degrees().x)
	skeleton.skeleton_updated.connect(on_pose)
	_move(walker, TO, Command.GAIT_TACTICAL)
	await _h.wait_physics(roundi(0.8 * TICKS))
	skeleton.skeleton_updated.disconnect(on_pose)
	walker.locomotion.stop()
	BodyLean.enabled = true
	return result


## JUG-035: trota hasta TO y frena para llegar. Cuenta los cuadros con el clip de frenada (en
## marcha y ya parado), si su tiempo retrocede alguna vez y en qué clip queda; apuntando, si el
## fusil deja el hombro durante la frenada.
func _check_brake(gait: String, id: String) -> void:
	var walker: Soldier = await _walker()
	var visual := walker.visual()
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var aiming := gait == Command.GAIT_TACTICAL
	var clip: String = SoldierVisual.BRAKE_ANIMATIONS[aiming]
	_move(walker, TO, gait)
	var moving_frames := 0
	var stopped_frames := 0
	var backwards := 0
	var lowered := 0
	var last := -1.0
	var entry_speed := 0.0
	for frame in 8 * TICKS:
		await tree.process_frame
		if visual.active_animation() == clip:
			var at := player.current_animation_position if player.current_animation == clip else last
			if last < 0.0:
				entry_speed = GroundMath.flat(walker.velocity).length()
			elif at < last - 0.0001:
				backwards += 1
			last = at
			if walker.locomotion.is_moving or walker.locomotion.is_braking():
				moving_frames += 1
			else:
				stopped_frames += 1
			if aiming and visual.carry() != SoldierVisual.Carry.AIM:
				lowered += 1
		elif last >= 0.0 and not walker.locomotion.is_moving:
			break
	await _h.wait_physics(10)
	var after := visual.active_animation()
	check(moving_frames > 0 and stopped_frames > 0 and backwards == 0,
		"%s: frenando se ve `%s` desde %.2f m/s (%d cuadros en marcha, %d ya parado, %d hacia atrás)" % [id, clip,
			entry_speed, moving_frames, stopped_frames, backwards])
	check(after != clip and after != "run" and after != SoldierVisual.TROT_AIM_ANIMATION,
		"%s: después queda en reposo (`%s`)" % [id, after])
	if aiming:
		check(lowered == 0, "%s: apuntando, el fusil sigue al hombro al frenar (%d cuadros sin)" % [id, lowered])


func _check_brake_fraction() -> void:
	var previous := -1.0
	var monotonic := true
	for i in 46:
		var fraction := SoldierVisual.brake_fraction(4.5 - i * 0.1)
		monotonic = monotonic and fraction >= previous
		previous = fraction
	check(monotonic and SoldierVisual.brake_fraction(5.0) == 0.0 and SoldierVisual.brake_fraction(0.0) == 1.0,
		"BL-07: el punto de la frenada crece al bajar la velocidad, de 0 a 1")

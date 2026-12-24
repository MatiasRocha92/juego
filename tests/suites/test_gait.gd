extends TestSuite

## JUG-004 (D170) y JUG-030 (D211): modos de marcha. Laboratorio de posturas, en el campo
## abierto del este (x = 14), con todos los servicios autónomos apagados:
## - GAIT-01: el trote va a MOVE_SPEED con `run` (low ready);
## - GAIT-02: el trote apuntando va a TACTICAL_SPEED con `trot_aim` (encarado);
## - GAIT-03: esprintando, `sprint` solo a velocidad de esprint real; arrancando y frenando, `walk_low`;
## - GAIT-04: Mayús + clic derecho y Mayús + doble clic trotan apuntando por la misma ruta;
## - GAIT-05: trotando apuntando con un compañero delante, ni frena ni pasa a guardia alta (D211);
## - GAIT-06: cada ciclo de pasos de STRIDE_SPEEDS está en bucle (glTF los trae sin él);
## - GAIT-07: en grupo, el trote apuntando respeta su paso al reagruparse.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const OPEN_GROUND: Vector3 = Vector3(14, 0, -12)
const DISTANCE: float = 15.0
const SPEED_TOLERANCE: float = 0.05
const MAX_FRAMES: int = 60 * 20

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_gait("", Locomotion.MOVE_SPEED, &"run", "GAIT-01: trote", -3.0)
	await _check_gait(Command.GAIT_TACTICAL, Locomotion.TACTICAL_SPEED, SoldierVisual.TROT_AIM_ANIMATION,
		"GAIT-02: trote apuntando", 0.0)
	await _check_sprint_clip()
	await _check_cycles_loop()
	await _h.close_lab()

	await _open()
	await _check_input()
	await _h.close_lab()

	await _open()
	await _check_tactical_behind_mate()
	await _h.close_lab()
	await _open()
	await _check_slow_group(Command.GAIT_TACTICAL)
	await _h.close_lab()
	await _h.dispose()


func _check_slow_group(mode: String) -> void:
	var leader := await _soldier_at(Vector3(13, 0, -7))
	var follower := await _soldier_at(Vector3(13, 0, -19))
	var command := _h.command(Command.Kind.MOVE, [leader.entity_id, follower.entity_id] as Array[String], Vector3(13, 0, 21))
	command.parameters[Command.GAIT_PARAMETER] = mode
	var result := _lab.dispatcher.submit(command)
	check(result.accepted_actor_ids.size() == 2, "GAIT-07: grupo %s aceptado" % mode)
	var top := 0.0
	var sprints := 0
	var sectors := 0
	for frame in 60 * 8:
		await tree.physics_frame
		for unit: Soldier in [leader, follower]:
			top = maxf(top, GroundMath.flat(unit.velocity).length())
			sprints += 1 if unit.locomotion.catch_up or unit.locomotion.is_sprinting() else 0
			sectors += 1 if _lab.march.sector_of(unit.entity_id) >= 0 else 0
	var limit := Locomotion.TACTICAL_SPEED
	check(top <= limit + SPEED_TOLERANCE and sprints == 0, "GAIT-07: %s respeta el paso al reagruparse (%.2f m/s, %d esprints)" % [mode, top, sprints])
	check(sectors > 60, "GAIT-07: conserva sectores de vigilancia en grupo")


func _open() -> void:
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.postures, _lab.autonomous_cover, _lab.peek,
			_lab.contact_search, _lab.care]:
		service.set("enabled", false)


func _soldier_at(position: Vector3) -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, position, Vector3.BACK)
	await _h.wait_physics(10)
	return unit


func _move(unit: Soldier, to: Vector3, parameters: Dictionary) -> CommandResult:
	var command := _h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], to)
	command.parameters = parameters
	return _lab.dispatcher.submit(command)


func _active(unit: Soldier) -> String:
	return unit.visual().active_animation()


# --- GAIT-01 y GAIT-02 ---------------------------------------------------------------------------

func _check_gait(gait: String, speed: float, clip: StringName, label: String, lane: float) -> void:
	var start := OPEN_GROUND + Vector3(lane, 0, 0)
	var unit := await _soldier_at(start)
	var result := _move(unit, start + Vector3(0, 0, DISTANCE), {Command.GAIT_PARAMETER: gait} if gait != "" else {})
	check(result.accepted_actor_ids == [unit.entity_id], "%s: orden aceptada" % label)
	var top := 0.0
	var cruising := 0
	var on_clip := 0
	var stalled := 0
	var frames := 0
	var others := {}
	var player := unit.visual().find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	while unit.locomotion.is_moving and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
		var current := GroundMath.flat(unit.velocity).length()
		top = maxf(top, current)
		# Ya en marcha y lejos de la llegada: el clip del modo. Con un compañero por delante
		# lo mide GAIT-05. Los clips de trote entran por la velocidad que mide la presentación
		# (suavizada, D170), desde RUN_CLIP_SPEED (el trote apuntando, desde TROT_AIM_CLIP_SPEED).
		var measured := unit.visual().measured_speed()
		var entry := SoldierVisual.TROT_AIM_CLIP_SPEED if clip == SoldierVisual.TROT_AIM_ANIMATION \
			else SoldierVisual.RUN_CLIP_SPEED if clip in SoldierVisual.RUN_CLIPS else 0.0
		if current > speed * 0.9 and measured >= entry and unit.locomotion.remaining_path_length() > 1.5 \
				and not unit.scan.masked:
			cruising += 1
			on_clip += 1 if StringName(_active(unit)) == clip else 0
			if StringName(_active(unit)) != clip:
				others["%s %.2f/%.2f" % [_active(unit), current, unit.visual().measured_speed()]] = true
			# Las piernas siguen en marcha: el ciclo se repite, no se queda en su último cuadro.
			stalled += 0 if player.is_playing() and player.current_animation == _active(unit) else 1
	check(absf(top - speed) <= SPEED_TOLERANCE, "%s: va a %.2f m/s (pedido %.2f)" % [label, top, speed])
	check(cruising > 60 and on_clip == cruising, "%s: con «%s» en marcha (%d de %d cuadros; otros: %s)" % [label, clip, on_clip,
		cruising, ", ".join(others.keys())])
	check(stalled == 0, "%s: las piernas no se paran en marcha (%d cuadros sin el ciclo reproduciéndose)" % [label, stalled])
	check(not unit.locomotion.is_moving and GroundMath.flat_distance(unit.global_position, start + Vector3(0, 0, DISTANCE)) < 0.5,
		"%s: llega" % label)
	check(unit.locomotion.gait == Locomotion.Gait.RUN, "%s: al llegar, el modo vuelve al de siempre" % label)


# --- GAIT-06: todo ciclo de pasos se repite ------------------------------------------------------

func _check_cycles_loop() -> void:
	var unit := await _soldier_at(OPEN_GROUND + Vector3(-6, 0, 0))
	var player := unit.visual().find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var not_looped := PackedStringArray()
	for clip: StringName in SoldierVisual.STRIDE_SPEEDS:
		if clip in SoldierVisual.WALK_RAISE_ANIMATIONS.values():
			continue  # D119: se reproducen una vez y siguen en `walk`.
		if not player.has_animation(clip) or player.get_animation(clip).loop_mode != Animation.LOOP_LINEAR:
			not_looped.append(clip)
	check(not_looped.is_empty(), "GAIT-06: todos los ciclos de pasos se repiten (sin bucle: %s)" % ", ".join(not_looped))


# --- GAIT-03 -------------------------------------------------------------------------------------

func _check_sprint_clip() -> void:
	var unit := await _soldier_at(OPEN_GROUND + Vector3(3, 0, 0))
	_move(unit, OPEN_GROUND + Vector3(3, 0, DISTANCE + 5), {Command.SPRINT_PARAMETER: true})
	var slow_run := 0
	var low_seen := 0
	var run_seen := 0
	var frames := 0
	while unit.locomotion.is_moving and frames < MAX_FRAMES:
		await tree.physics_frame
		frames += 1
		var measured := unit.visual().measured_speed()
		match StringName(_active(unit)):
			SoldierVisual.SPRINT_ANIMATION:
				run_seen += 1
				slow_run += 1 if measured < SoldierVisual.RUN_CLIP_EXIT_SPEED - 0.05 else 0
			SoldierVisual.WALK_LOW_ANIMATION:
				low_seen += 1
	check(run_seen > 60, "GAIT-03: esprintando, «sprint» (%d cuadros)" % run_seen)
	check(slow_run == 0, "GAIT-03: ningún cuadro de «sprint» por debajo de %.1f m/s (%d)" % [SoldierVisual.RUN_CLIP_EXIT_SPEED, slow_run])
	check(low_seen > 0, "GAIT-03: al arrancar y al frenar, «walk_low» (%d cuadros)" % low_seen)


# --- GAIT-04 -------------------------------------------------------------------------------------

func _check_input() -> void:
	var unit := await _soldier_at(OPEN_GROUND)
	_lab.selection.select_at(_h.screen_of(unit.global_position + Vector3.UP), false)
	await _h.wait_physics(2)
	var screen := _h.screen_of(OPEN_GROUND + Vector3(0, 0, 14))
	_right_button(screen, true, false, true)
	_right_button(screen, false, false, true)
	await _h.wait_physics(10)
	check(unit.locomotion.is_moving and unit.locomotion.gait == Locomotion.Gait.TACTICAL,
		"GAIT-04: Mayús + clic derecho, trote apuntando (modo %s)" % Locomotion.Gait.keys()[unit.locomotion.gait])
	var path_target := unit.agent.target_position
	_right_button(screen, true, true, true)
	await _h.wait_physics(2)
	check(unit.locomotion.gait == Locomotion.Gait.TACTICAL and not unit.locomotion.is_sprinting(),
		"GAIT-04: Mayús + doble clic, también trote apuntando (modo %s)" % Locomotion.Gait.keys()[unit.locomotion.gait])
	check(GroundMath.flat_distance(unit.agent.target_position, path_target) < 0.01,
		"GAIT-04: sigue la misma ruta (no la vuelve a empezar)")
	_right_button(screen, false, false, true)
	await _h.wait_physics(5)
	check(unit.locomotion.gait == Locomotion.Gait.TACTICAL, "GAIT-04: al soltar sigue en táctico")
	# Sin Mayús, el doble clic sigue siendo correr (D133).
	_right_button(screen, true, false, false)
	_right_button(screen, false, false, false)
	await _h.wait_physics(2)
	_right_button(screen, true, true, false)
	await _h.wait_physics(2)
	check(unit.locomotion.is_sprinting(), "GAIT-04: sin Mayús, el doble clic corre")
	_right_button(screen, false, false, false)


func _right_button(position: Vector2, pressed: bool, double_click: bool, shift: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.double_click = double_click
	event.shift_pressed = shift
	event.position = position
	event.global_position = position
	_lab.get_viewport().push_input(event)


# --- GAIT-05 -------------------------------------------------------------------------------------

func _check_tactical_behind_mate() -> void:
	var leader := await _soldier_at(OPEN_GROUND + Vector3(0.3, 0, 2.5))
	var follower := await _soldier_at(OPEN_GROUND)
	_move(leader, OPEN_GROUND + Vector3(0.3, 0, 2.5 + DISTANCE), {Command.GAIT_PARAMETER: Command.GAIT_TACTICAL})
	_move(follower, OPEN_GROUND + Vector3(0, 0, DISTANCE), {Command.GAIT_PARAMETER: Command.GAIT_TACTICAL})
	var frames := 0
	var masked := 0
	var trotting := 0
	var slow := 0
	var high := 0
	while follower.locomotion.is_moving and leader.locomotion.is_moving and frames < 60 * 6:
		await tree.physics_frame
		frames += 1
		if frames < 60 or not follower.scan.masked:
			continue
		masked += 1
		trotting += 1 if StringName(_active(follower)) == SoldierVisual.TROT_AIM_ANIMATION else 0
		slow += 1 if GroundMath.flat(follower.velocity).length() < Locomotion.TACTICAL_SPEED - 0.1 else 0
		high += 1 if follower.weapon.carry_state() == WeaponComponent.Carry.HIGH \
			or StringName(_active(follower)) == SoldierVisual.WALK_HIGH_ANIMATION else 0
	check(masked > 60 and trotting >= masked - 15 and slow <= 15 and high == 0,
		"GAIT-05: trotando apuntando con un compañero delante, sigue en «trot_aim» (%d de %d cuadros), sin frenar (%d lentos) ni guardia alta (%d)" % [trotting, masked, slow, high])

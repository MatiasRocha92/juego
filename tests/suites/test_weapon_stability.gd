extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const START := Vector3(14, 0, -22)
var _h: LabHarness
var _lab: Lab

func run() -> void:
	_h = LabHarness.new(tree, LAB)
	await _open()
	await _check_walk_stop()
	await _h.close_lab()
	await _open()
	await _check_gaits_and_pause()
	await _h.close_lab()
	await _h.dispose()

func _open() -> void:
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek,
			_lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)

func _check_walk_stop() -> void:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(10)
	var base := unit.fire_control.spread_degrees()
	unit.move_to(START + Vector3(0, 0, 30), Locomotion.ARRIVE_DISTANCE, Locomotion.TACTICAL_SPEED)
	await _h.wait_physics(75)
	var speed := GroundMath.flat(unit.velocity).length()
	var walking := unit.fire_control.spread_degrees()
	check(speed > 1.2 and not unit.fire_control.is_firing_on_move() and walking > base * 1.5,
		"SW-01: trote apuntando real %.2f m/s sin blanco amplía dispersión %.2f → %.2f" % [speed, base, walking])
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, [unit.entity_id] as Array[String]))
	# Desde el trote apuntando (D211) la frenada con inercia dura más que desde el andar de antes:
	# se mide en cuanto está quieto.
	var braking := 0
	while GroundMath.flat(unit.velocity).length() >= 0.01 and braking < 60:
		await tree.physics_frame
		braking += 1
	await _h.wait_physics(2)
	var stopped := unit.fire_control.spread_degrees()
	check(GroundMath.flat(unit.velocity).length() < 0.01 and stopped > base * 1.1 and stopped < walking,
		"SW-02: quieto conserva balanceo residual y ya recupera (%.2f → %.2f)" % [walking, stopped])
	check(Hud.describe(unit).contains("asentando puntería"), "SW-02: HUD explica recuperación en reposo")
	await _h.wait_physics(60)
	check(is_equal_approx(unit.fire_control.spread_degrees(), base), "SW-02: finalmente recupera precisión base")

func _check_gaits_and_pause() -> void:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(10)
	var base := unit.fire_control.spread_degrees()
	var destination := START + Vector3(0, 0, 40)
	var values: Array[float] = []
	# D211: sin andar; una orden más lenta (1,4), el trote apuntando y el trote.
	for speed: float in [1.4, Locomotion.TACTICAL_SPEED, Locomotion.MOVE_SPEED]:
		unit.move_to(destination, Locomotion.ARRIVE_DISTANCE, speed)
		await _h.wait_physics(65)
		values.append(unit.fire_control.spread_degrees())
		check(absf(GroundMath.flat(unit.velocity).length() - speed) < 0.05,
			"SW-01: ruta libre alcanza %.2f m/s" % speed)
	check(values[0] < values[1] and values[1] < values[2],
		"SW-01: 1,4 m/s %.2f° < trote apuntando %.2f° < trote %.2f°" % values)
	unit.visual().set_process(false)
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, [unit.entity_id] as Array[String]))
	await _h.wait_physics(26)
	var residual := unit.weapon.motion_spread_factor()
	var at_tick := _lab.clock.tick
	tree.paused = true
	for frame in 35:
		await tree.process_frame
	check(_lab.clock.tick == at_tick and is_equal_approx(unit.weapon.motion_spread_factor(), residual),
		"SW-03: pausa congela balanceo sin depender de Visual")
	tree.paused = false
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, [unit.entity_id] as Array[String]))
	check(is_equal_approx(unit.weapon.motion_spread_factor(), residual), "SW-03: repetir STOP no borra recuperación")
	await _h.wait_physics(15)
	var recovering := unit.weapon.motion_spread_factor()
	check(recovering > 1.0 and recovering < residual, "SW-03: reloj reanuda recuperación progresiva")
	# La memoria real se combina con otras causas, no las sustituye.
	unit.suppression.value = 1.0
	check(is_equal_approx(unit.fire_control.spread_degrees(), base * recovering * 3.0),
		"SW-04: supresión multiplica el balanceo residual")
	unit.suppression.value = 0.0
	await _h.wait_physics(90)
	check(is_equal_approx(unit.weapon.motion_spread_factor(), 1.0), "SW-03: termina recuperación sin procesar Visual")
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(100)
	check(is_equal_approx(unit.fire_control.spread_degrees(), base * Posture.SPREAD_FACTORS[Posture.Stance.PRONE]),
		"SW-04: tendido asentado mantiene su ventaja de precisión")
	# Control de composición: asignar fuego en marcha no añade el antiguo multiplicador fijo.
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	unit.fire_control.fire_on_move(enemy)
	check(is_equal_approx(unit.fire_control.spread_degrees(), base * Posture.SPREAD_FACTORS[Posture.Stance.PRONE]),
		"SW-04: intención de fuego en marcha sin desplazamiento no penaliza por sí sola")
	unit.fire_control.stop_fire_on_move()

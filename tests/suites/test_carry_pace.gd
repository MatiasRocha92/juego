extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const START := Vector3(14, 0, -22)
var _h: LabHarness
var _lab: Lab

func run() -> void:
	_h = LabHarness.new(tree, LAB)
	for test: Callable in [_check_encare, _check_sprint_and_pause, _check_mask, _check_moving_shots,
			_check_reserved_cover]:
		await _open()
		await test.call()
		await _h.close_lab()
	await _h.dispose()

func _open() -> void:
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek,
			_lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)

func _unit() -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(10)
	return unit

func _check_encare() -> void:
	var unit := await _unit()
	unit.move_to(START + Vector3(0, 0, 45))
	await _h.wait_physics(65)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.LOW and absf(_speed(unit) - 3.5) < 0.05,
		"CP-01: traslado RUN a %.2f m/s en guardia baja" % _speed(unit))
	unit.fire_control.hold_aim(_lab.clock.tick + 180)
	var before := _speed(unit)
	await _h.wait_physics(2)
	check(_speed(unit) < before and _speed(unit) >= before - 0.4 and not unit.weapon.is_aim_ready(),
		"CP-01: encarar inicia frenada con inercia, sin recortar velocidad")
	var unsafe_ready := 0
	var aim_cap := unit.weapon.definition.aim_carry_speed + 0.05
	for tick in 58:
		await tree.physics_frame
		unsafe_ready += 1 if unit.weapon.is_aim_ready() and _speed(unit) > aim_cap else 0
	check(unit.weapon.is_aim_ready() and _speed(unit) <= aim_cap and unit.locomotion.is_moving,
		"CP-01: encarar conserva destino y baja a %.2f m/s (D211: trote apuntando)" % _speed(unit))
	check(unsafe_ready == 0, "CP-04: ningún tick preparado con exceso de velocidad")
	# D211: el trote apuntando conserva el encare a TACTICAL_SPEED.
	unit.move_to(START + Vector3(0, 0, 45), Locomotion.ARRIVE_DISTANCE, Locomotion.TACTICAL_SPEED)
	await _h.wait_physics(45)
	check(unit.weapon.is_aim_ready() and absf(_speed(unit) - Locomotion.TACTICAL_SPEED) < 0.05,
		"CP-03: trote apuntando conserva encare y paso de %.1f m/s (%.2f)" % [Locomotion.TACTICAL_SPEED, _speed(unit)])
	# La orden admite menos que el arma; no acelera un paso lento hasta el tope.
	unit.move_to(START + Vector3(0, 0, 45), Locomotion.ARRIVE_DISTANCE, 1.4)
	await _h.wait_physics(45)
	check(absf(_speed(unit) - 1.4) < 0.05, "CP-03: una orden más lenta que el tope conserva 1,4 m/s")

func _check_sprint_and_pause() -> void:
	var unit := await _unit()
	unit.fire_control.hold_aim(_lab.clock.tick + 300)
	await _h.wait_physics(30)
	unit.move_to(START + Vector3(0, 0, 45), Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	check(unit.weapon.is_lowering() and unit.weapon.movement_speed_limit() <= unit.weapon.definition.aim_carry_speed,
		"CP-02: sprint paga bajada y conserva tope menor durante transición")
	await _h.wait_physics(10)
	var tick := _lab.clock.tick
	var speed := _speed(unit)
	tree.paused = true
	for frame in 35:
		await tree.process_frame
	check(_lab.clock.tick == tick and unit.weapon.is_lowering() and is_equal_approx(speed, _speed(unit)),
		"CP-04: pausa congela bajada y cuerpo")
	tree.paused = false
	unit.locomotion.catch_up = true
	await _h.wait_physics(7)
	check(_speed(unit) <= unit.weapon.definition.aim_carry_speed + 0.05 and unit.weapon.is_lowering(),
		"CP-02: catch_up no salta el coste de bajar")
	await _h.wait_physics(60)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.LOW and absf(_speed(unit) - 6.0) < 0.05,
		"CP-02: baja completa permite acelerar a 6 m/s")
	unit.stop()
	await _h.wait_physics(50)
	check(not unit.locomotion.is_moving and not unit.locomotion.is_braking() and _speed(unit) < 0.01,
		"CP-04: STOP conserva frenada y termina sin estado residual de marcha")
	# Entrada de atención existente: no simula un trabajo médico completo.
	unit.care_victim_id = "A-SOL-01"
	unit.care_activity = Soldier.CareActivity.CPR
	await _h.wait_physics(3)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.SLUNG and not unit.weapon.is_aim_ready()
		and is_equal_approx(unit.weapon.movement_speed_limit(), unit.weapon.definition.slung_carry_speed),
		"CP-04: colgada refleja disponibilidad y su tope, sin encare residual")

func _check_mask() -> void:
	var unit := await _unit()
	var leader := _lab.spawn_soldier(Lab.FACTION_ID, START + Vector3(0, 0, 3), Vector3.BACK)
	await _h.wait_physics(5)
	leader.move_to(START + Vector3(0, 0, 45))
	unit.move_to(START + Vector3(0, 0, 45))
	await _h.wait_physics(65)
	# D211: en marcha, un compañero delante no sube la guardia ni frena.
	check(unit.scan.masked and unit.weapon.carry_state() == WeaponComponent.Carry.LOW and _speed(unit) > 3.3,
		"CP-03: compañero real delante, en marcha sigue en guardia baja y a %.2f m/s" % _speed(unit))
	leader.move_to(leader.global_position + Vector3(8, 0, 0))
	await _h.wait_physics(150)
	check(not unit.scan.masked and unit.weapon.carry_state() == WeaponComponent.Carry.LOW and _speed(unit) > 3.3,
		"CP-03: compañero despeja; baja el arma y recupera traslado sin nueva orden (tapado: %s, arma: %s, %.2f m/s)" % [
			unit.scan.masked, WeaponComponent.Carry.keys()[unit.weapon.carry_state()], _speed(unit)])

func _check_moving_shots() -> void:
	var unit := await _unit()
	# Aislar FireControl: asignación explícita de blanco conocido en fixture, sin afirmar percepción.
	_lab.perception.set_physics_process(false)
	unit.move_to(START + Vector3(0, 0, 45))
	await _h.wait_physics(65)
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.global_position = START + Vector3(0, 0, 40)
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	var shots := [0]
	var unsafe := [0]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		shots[0] += 1
		unsafe[0] += 1 if _speed(unit) > 1.65 or not unit.weapon.is_aim_ready() else 0)
	unit.fire_control.fire_on_move(enemy)
	await _h.wait_physics(90)
	check(shots[0] > 0 and unsafe[0] == 0 and unit.locomotion.is_moving,
		"CP-04: desde 3,5 m/s dispara %d veces solo tras encarar/frenar; conserva marcha" % shots[0])
	unit.fire_control.stop_fire_on_move()
	await _h.wait_physics(110)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.LOW and _speed(unit) > 3.3,
		"CP-04: terminar fuego y retención libera tope, vuelve al traslado")

func _check_reserved_cover() -> void:
	var unit := await _unit()
	# Aislar reserva/ocupación de la máscara; CP-03 cubre al compañero real por separado.
	unit.scan.set_physics_process(false)
	unit.scan.masked = false
	var anchor := _lab.registry.get_entity("A-SOL-01") as Soldier
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(anchor.global_position, 6.0, anchor.global_position):
		if _lab.cover.is_available(candidate, unit.entity_id):
			post = candidate
			break
	if post == null:
		check(false, "CP-03: laboratorio debe ofrecer un puesto de cobertura distante")
		return
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, [unit.entity_id] as Array[String],
		Vector3.ZERO, post.candidate_id))
	await _h.wait_physics(45)
	check(result.accepted_actor_ids.size() == 1 and _lab.cover.held_by(unit.entity_id) == post
		and not _lab.cover.is_in_cover(unit) and unit.weapon.carry_state() == WeaponComponent.Carry.LOW
		and _speed(unit) > 3.3,
		"CP-03: reservar cobertura distante no concede HIGH ni reduce traslado (%.2f m/s)" % _speed(unit))
	for tick in 900:
		await tree.physics_frame
		if _lab.cover.is_in_cover(unit):
			break
	await _h.wait_physics(60)
	check(_lab.cover.is_in_cover(unit) and unit.weapon.carry_state() == WeaponComponent.Carry.HIGH,
		"CP-03: llegar físicamente al puesto sí concede guardia alta")

func _speed(unit: Soldier) -> float:
	return GroundMath.flat(unit.velocity).length()

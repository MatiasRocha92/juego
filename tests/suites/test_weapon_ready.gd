extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const START := Vector3(14, 0, -12)
var _h: LabHarness
var _lab: Lab

func run() -> void:
	_h = LabHarness.new(tree, LAB)
	for test: Callable in [_check_walk_attack, _check_cover_and_pause, _check_availability, _check_sprint,
			_check_ground_transition]:
		await _open()
		await test.call()
		await _h.close_lab()
	await _h.dispose()

func _open() -> void:
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek,
			_lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)

func _check_walk_attack() -> void:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(5)
	unit.move_to(START + Vector3(0, 0, 25))
	await _h.wait_physics(75)
	check(unit.visual().carry() == SoldierVisual.Carry.LOW and not unit.fire_control.is_shouldered(),
		"WR-01: trotando con arma baja no está lógicamente encarada")
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.global_position = unit.global_position + Vector3(0, 0, 15)
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	var first := [-1]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		if first[0] < 0:
			first[0] = _lab.clock.tick)
	var started := _lab.clock.tick
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, [unit.entity_id] as Array[String],
		enemy.global_position, enemy.entity_id))
	await _h.wait_physics(120)
	check(result.accepted_actor_ids.size() == 1 and first[0] >= started + 25,
		"WR-01: ataque desde arma baja espera encare (primer disparo a %d ticks)" % (first[0] - started))
	check(unit.weapon.is_aim_ready() and unit.weapon.carry_state() == WeaponComponent.Carry.AIM,
		"WR-01: el disparo depende del estado encarado real")

func _check_cover_and_pause() -> void:
	var unit := _lab.registry.get_entity("A-SOL-01") as Soldier
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(unit.global_position, 6.0, unit.global_position):
		if _lab.cover.is_available(candidate, unit.entity_id) and (post == null
				or candidate.position.distance_to(unit.global_position) < post.position.distance_to(unit.global_position)):
			post = candidate
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, [unit.entity_id] as Array[String],
		Vector3.ZERO, post.candidate_id))
	for tick in 600:
		await tree.physics_frame
		if _lab.cover.is_in_cover(unit):
			break
	await _h.wait_physics(100)
	check(result.accepted_actor_ids.size() == 1 and unit.weapon.carry_state() == WeaponComponent.Carry.HIGH
		and unit.weapon.carry_target() == WeaponComponent.Carry.HIGH, "WR-02: cobertura da guardia alta en simulación")
	# Sin procesar presentación: guardia y tiempos siguen siendo de la simulación.
	unit.visual().set_process(false)
	unit.fire_control.hold_aim(_lab.clock.tick + 180)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.HIGH and unit.weapon.carry_target() == WeaponComponent.Carry.AIM
		and unit.weapon.is_raising() and not unit.weapon.is_aim_ready(), "WR-02: destino encarado no concede preparación inmediata")
	await _h.wait_physics(8)
	var paused_at := _lab.clock.tick
	tree.paused = true
	for frame in 35:
		await tree.process_frame
	check(_lab.clock.tick == paused_at and unit.weapon.is_raising() and not unit.weapon.is_aim_ready(),
		"WR-03: pausa congela el encare")
	tree.paused = false
	unit.fire_control.hold_aim(_lab.clock.tick + 180)
	await _h.wait_physics(20)
	check(unit.weapon.is_aim_ready() and unit.weapon.carry_state() == WeaponComponent.Carry.AIM,
		"WR-03: se prepara sin procesar Visual; hold repetido no reinicia el plazo")
	unit.fire_control.lower_aim()
	check(unit.weapon.is_lowering() and not unit.weapon.is_aim_ready(), "WR-02: bajar impide disparar durante transición")
	await _h.wait_physics(27)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.HIGH and not unit.weapon.is_lowering(),
		"WR-02: termina de bajar a guardia alta")
	unit.visual().set_process(true)

func _check_availability() -> void:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(5)
	unit.fire_control.hold_aim(_lab.clock.tick + 180)
	await _h.wait_physics(27)
	check(unit.weapon.is_aim_ready(), "WR-04: arma preparada antes de cambiar disponibilidad")
	# Entradas del estado de atención que Soldier ya consume; sin aplicar salud/inventario ficticios.
	unit.care_victim_id = "A-SOL-01"
	unit.care_activity = Soldier.CareActivity.CPR
	await _h.wait_physics(3)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.SLUNG and not unit.weapon.is_aim_ready(),
		"WR-04: arma colgada no preparada y sin temporizador de encare")
	unit.care_activity = Soldier.CareActivity.NONE
	unit.care_victim_id = ""
	await _h.wait_physics(2)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.UNAVAILABLE and unit.is_readying_weapon(),
		"WR-04: empuñar conserva indisponibilidad real")
	await _h.wait_physics(90)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.LOW and not unit.weapon.is_aim_ready(),
		"WR-04: ya empuñada, queda en guardia sin encare gratuito")
	_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", 10000.0, _lab.clock.tick))
	check(unit.weapon.carry_state() == WeaponComponent.Carry.UNAVAILABLE and not unit.weapon.is_raising()
		and not unit.weapon.is_aim_ready(), "WR-04: incapacidad limpia guardia/preparación en el acto")

func _check_sprint() -> void:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(5)
	unit.fire_control.hold_aim(_lab.clock.tick + 180)
	await _h.wait_physics(27)
	unit.move_to(START + Vector3(0, 0, 25), Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	check(unit.weapon.carry_target() == WeaponComponent.Carry.LOW and not unit.weapon.is_aim_ready(),
		"WR-04: esprintar baja el arma antes de aceptar otra orden")
	await _h.wait_physics(30)
	check(unit.weapon.carry_state() == WeaponComponent.Carry.LOW and not unit.fire_control.is_shouldered(),
		"WR-04: el esprint no retiene encare de la acción anterior")

func _check_ground_transition() -> void:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(5)
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.global_position = START + Vector3(0, 0, 15)
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	unit.attack(enemy)
	await _h.wait_physics(40)
	var shots := [0]
	var first_after := [-1]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		shots[0] += 1
		if first_after[0] < 0:
			first_after[0] = _lab.clock.tick)
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(10)
	check(unit.weapon.carry_target() == WeaponComponent.Carry.LOW and not unit.weapon.is_aim_ready(),
		"WR-04: transición al suelo baja el arma aunque siga la orden de ataque")
	while unit.posture.is_transitioning():
		await tree.physics_frame
	var ended := _lab.clock.tick
	check(shots[0] == 0, "WR-04: ni un disparo durante el cambio al suelo")
	await _h.wait_physics(35)
	check(first_after[0] >= ended + 24 and unit.weapon.is_aim_ready(),
		"WR-04: tendido, vuelve a encarar antes de disparar (a %d ticks)" % (first_after[0] - ended))

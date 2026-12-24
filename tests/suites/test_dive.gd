extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const START := Vector3(14, 0, -12)
## Paso de quien va despacio (por debajo de RUN_CLIP_EXIT_SPEED): frena y se tiende sin lanzarse.
const SLOW_PACE: float = 1.4
var _h: LabHarness
var _lab: Lab

func run() -> void:
	var prior_inertia := Locomotion.inertia_enabled
	Locomotion.inertia_enabled = true
	_h = LabHarness.new(tree, LAB)
	for speed: float in [Locomotion.MOVE_SPEED, Locomotion.SPRINT_SPEED]:
		await _open()
		await _check_motion(speed)
		await _h.close_lab()
	for test: Callable in [_check_rejections, _check_wall, _check_companion, _check_pause_move,
			_check_fire, _check_down, _check_input]:
		await _open()
		await test.call()
		await _h.close_lab()
	await _h.dispose()
	Locomotion.inertia_enabled = prior_inertia

func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(20261026)
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek,
			_lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)

func _unit() -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(5)
	return unit

func _going(unit: Soldier, speed: float = Locomotion.SPRINT_SPEED) -> void:
	unit.move_to(START + Vector3(0, 0, 30), Locomotion.ARRIVE_DISTANCE, speed)
	for tick in 180:
		if GroundMath.flat(unit.velocity).length() >= speed - 0.05:
			break
		await tree.physics_frame
	await _h.wait_physics(5)

func _dive(unit: Soldier) -> CommandResult:
	return _lab.dispatcher.submit(_h.command(Command.Kind.DIVE, [unit.entity_id] as Array[String]))

func _check_motion(speed: float) -> void:
	var unit := await _unit()
	await _going(unit, speed)
	var start := unit.global_position
	var velocity := unit.velocity
	var result := _dive(unit)
	check(result.accepted_actor_ids == [unit.entity_id] and unit.posture.is_diving()
		and unit.velocity.is_equal_approx(velocity) and not unit.locomotion.is_moving,
		"DIVE-01: acepta a %.1f m/s, cancela ruta y conserva velocidad" % speed)
	var frames := 0
	var playing := 0
	while unit.posture.is_diving() and frames < 90:
		await tree.physics_frame
		frames += 1
		var player := unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
		playing += 1 if player.current_animation == SoldierVisual.PRONE_DIVE_ANIMATION else 0
	check(absi(frames - 36) <= 2 and unit.posture.is_prone(), "DIVE-01: llega al suelo en %d ticks (36)" % frames)
	var distance := GroundMath.flat_distance(start, unit.global_position)
	var low := 0.4 if speed == Locomotion.MOVE_SPEED else 1.2
	var high := 0.9 if speed == Locomotion.MOVE_SPEED else 2.4
	check(distance >= low and distance <= high and unit.velocity.length() < 0.01,
		"DIVE-01: desplazamiento físico %.2f m, acaba parado" % distance)
	check(playing >= frames - 3, "DIVE-01: se ve el lanzamiento (`prone_dive`) durante el descenso (%d/%d)" % [playing, frames])
	var capsule := (unit.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	check(is_equal_approx(capsule.height, 0.7) and Hud.activity(unit) != "tirándose al suelo",
		"DIVE-01: cápsula tendida y HUD terminan con el estado real")
	check(absf(unit.posture.dive_spread_factor() - 2.0) < 0.04, "DIVE-04: llega con dispersión ×2")
	await _h.wait_physics(30)
	check(absf(unit.posture.dive_spread_factor() - 1.5) < 0.04, "DIVE-04: recupera precisión progresivamente")
	await _h.wait_physics(32)
	check(is_equal_approx(unit.posture.dive_spread_factor(), 1.0), "DIVE-04: recuperado tras un segundo")

## JUG-029 (D210): DIVE es «al suelo»: quieto se tiende; andando frena y se tiende al pararse;
## agachado o de otro bando, se rechaza.
func _check_rejections() -> void:
	var unit := await _unit()
	var result := _dive(unit)
	check(result.accepted_actor_ids == [unit.entity_id] and not unit.posture.is_diving()
		and unit.posture.target_stance == Posture.Stance.PRONE and unit.posture.is_prone_committed(),
		"DIVE-02: quieto, se tiende sin lanzarse")
	await _h.wait_physics(80)
	check(unit.posture.is_prone(), "DIVE-02: quieto, acaba tendido")
	unit.move_to(START + Vector3(0, 0, 30), Locomotion.ARRIVE_DISTANCE, SLOW_PACE)
	await _h.wait_physics(80)
	await _going(unit, SLOW_PACE)
	var start := unit.global_position
	result = _dive(unit)
	check(result.accepted_actor_ids == [unit.entity_id] and not unit.locomotion.is_moving
		and not unit.posture.is_diving() and unit.posture.is_prone_pending(),
		"DIVE-02: andando, deja la marcha y frena antes de tenderse")
	var ticks := 0
	var lying_from := Vector3.INF
	var drift := 0.0
	while not unit.posture.is_prone() and ticks < 150:
		await tree.physics_frame
		ticks += 1
		if unit.posture.is_transitioning():
			if not lying_from.is_finite():
				lying_from = unit.global_position
			drift = maxf(drift, GroundMath.flat_distance(lying_from, unit.global_position))
	var braked := GroundMath.flat_distance(start, unit.global_position)
	check(unit.posture.is_prone() and unit.posture.is_prone_committed() and braked < 1.0 and drift < 0.02,
		"DIVE-02: andando, frena y después se tiende sin deslizarse (%d ticks, %.2f m, deriva %.3f)" % [ticks, braked, drift])
	unit.move_to(START + Vector3(0, 0, -6), Locomotion.ARRIVE_DISTANCE, SLOW_PACE)
	await _h.wait_physics(120)
	unit.locomotion.stop()
	unit.posture.request(Posture.Stance.CROUCHED)
	await _h.wait_physics(26)
	result = _dive(unit)
	check(result.accepted_actor_ids.is_empty() and unit.posture.is_crouched(), "DIVE-02: agachado no se lanza")
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	result = _lab.dispatcher.submit(_h.command(Command.Kind.DIVE, [enemy.entity_id] as Array[String]))
	check(result.accepted_actor_ids.is_empty(), "DIVE-02: no se ordena al otro bando")

func _check_wall() -> void:
	var unit := await _unit()
	await _going(unit)
	# Se coloca un cuerpo ya en carrera a 0,65 m de la pared: sin colisión la cruzaría.
	unit.global_position = Vector3(0, 0, -11.3)
	var result := _dive(unit)
	var farthest := unit.global_position.z
	for tick in 40:
		await tree.physics_frame
		farthest = maxf(farthest, unit.global_position.z)
	check(result.accepted_actor_ids.size() == 1 and farthest < -10.6 and unit.posture.is_prone(),
		"DIVE-03: frena contra pared sin atravesarla (z máx %.2f)" % farthest)

func _check_companion() -> void:
	var unit := await _unit()
	await _going(unit)
	var mate := _lab.spawn_soldier(Lab.FACTION_ID, unit.global_position + Vector3(0, 0, 1.3), Vector3.BACK)
	_dive(unit)
	var nearest := 10.0
	for tick in 40:
		await tree.physics_frame
		nearest = minf(nearest, GroundMath.flat_distance(unit.global_position, mate.global_position))
	check(nearest >= Locomotion.PERSONAL_SPACE - 0.02 and unit.posture.is_prone(),
		"DIVE-03: respeta al compañero (mín %.2f m)" % nearest)

func _check_pause_move() -> void:
	var unit := await _unit()
	await _going(unit)
	_dive(unit)
	await _h.wait_physics(10)
	var repeated := _dive(unit)
	check(repeated.accepted_actor_ids.is_empty(), "DIVE-05: repetir no reinicia la caída")
	var position := unit.global_position
	var velocity := unit.velocity
	tree.paused = true
	for frame in 15:
		await tree.process_frame
	check(unit.posture.is_diving() and unit.global_position == position and unit.velocity == velocity,
		"DIVE-05: pausa conserva acción, posición y velocidad")
	tree.paused = false
	unit.stop()
	check(unit.posture.is_diving(), "DIVE-05: STOP no suspende el cuerpo a media caída")
	unit.move_to(unit.global_position + Vector3(0, 0, 12))
	check(not unit.posture.is_diving() and unit.posture.is_rising_to_move(), "DIVE-05: MOVE inicia retorno antes de salir")
	var start := unit.global_position
	var ticks := 0
	var drift := 0.0
	while unit.posture.is_transitioning() and ticks < 60:
		await tree.physics_frame
		if unit.posture.is_transitioning():
			drift = maxf(drift, GroundMath.flat_distance(start, unit.global_position))
		ticks += 1
	check(absi(ticks - 20) <= 3 and drift < 0.02 and not unit.posture.is_prone_committed(),
		"DIVE-05: retorno normal desde clip acelerado (%d ticks, deriva %.3f)" % [ticks, drift])

func _check_fire() -> void:
	var unit := await _unit()
	await _going(unit)
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.global_position = unit.global_position + Vector3(0, 0, 18)
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	var shots := [0]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[0] += 1)
	_dive(unit)
	unit.attack(enemy)
	while unit.posture.is_diving():
		await tree.physics_frame
	check(shots[0] == 0 and unit.fire_control.is_attacking, "DIVE-04: ataque espera a terminar el descenso")
	var spread := unit.fire_control.spread_degrees()
	# D176: la recuperación propia del descenso se combina con el balanceo que deja correr.
	var expected := unit.weapon.definition.spread_degrees * Posture.SPREAD_FACTORS[Posture.Stance.PRONE] * 2.0 \
		* unit.weapon.motion_spread_factor()
	check(absf(spread - expected) < 0.05, "DIVE-04: FireControl usa la inestabilidad real")
	_lab.postures.enabled = true
	await _h.wait_physics(90)
	check(shots[0] > 0 and unit.posture.is_prone() and unit.posture.is_prone_committed(),
		"DIVE-06: dispara tendido y la postura autónoma no lo levanta")
	unit.move_to(unit.global_position + Vector3(0, 0, -8))
	check(not unit.posture.is_prone_committed(), "DIVE-06: nueva marcha libera compromiso tendido")

func _check_down() -> void:
	var unit := await _unit()
	await _going(unit)
	_dive(unit)
	await _h.wait_physics(8)
	_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", 10000.0, _lab.clock.tick))
	await _h.wait_physics(3)
	check(not unit.is_capable() and not unit.posture.is_diving() and unit.velocity.is_zero_approx()
		and is_equal_approx(unit.posture.dive_spread_factor(), 1.0), "DIVE-05: incapacidad cancela descenso, movimiento y recuperación")
	check(_dive(unit).accepted_actor_ids.is_empty(), "DIVE-02: incapaz no acepta DIVE")

func _check_input() -> void:
	var unit := await _unit()
	_lab.selection.select_at(_h.screen_of(unit.global_position + Vector3.UP), false)
	await _going(unit)
	_h.key(KEY_Z)
	await _h.wait_physics(2)
	var result: CommandResult = _lab.dispatcher.history.back()
	check(result.kind == "DIVE" and result.accepted_actor_ids == [unit.entity_id] and unit.posture.is_diving(),
		"DIVE-06: Z en viewport emite y ejecuta la orden")

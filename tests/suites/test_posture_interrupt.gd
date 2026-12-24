extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const START := Vector3(14, 0, -12)

var _h: LabHarness
var _lab: Lab

func run() -> void:
	_h = LabHarness.new(tree, LAB)
	for stance: Posture.Stance in [Posture.Stance.CROUCHED, Posture.Stance.PRONE]:
		await _open()
		await _check_move_interrupt(stance)
		await _h.close_lab()
	await _open()
	await _check_return_and_pause()
	await _h.close_lab()
	await _open()
	await _check_fire_and_down()
	await _h.close_lab()
	await _open()
	await _check_all_returns()
	await _h.close_lab()
	await _h.dispose()

func _open() -> void:
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures,
			_lab.peek, _lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)

func _unit() -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START, Vector3.BACK)
	await _h.wait_physics(5)
	return unit

func _check_move_interrupt(stance: Posture.Stance) -> void:
	var unit := await _unit()
	unit.posture.request(stance)
	var halfway := roundi(Posture.transition_seconds(Posture.Stance.STANDING, stance) * 60.0 / 2.0)
	await _h.wait_physics(halfway)
	var position := unit.global_position
	var player := unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip_position := player.current_animation_position
	var command := _h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], START + Vector3(0, 0, 12))
	var speed := Locomotion.MOVE_SPEED if stance == Posture.Stance.CROUCHED else Locomotion.SPRINT_SPEED
	command.parameters[Command.SPRINT_PARAMETER] = speed == Locomotion.SPRINT_SPEED
	var result := _lab.dispatcher.submit(command)
	check(result.accepted_actor_ids.size() == 1 and unit.posture.is_transitioning(),
		"PST-01/02: MOVE a mitad de %s conserva coste de incorporación" % Posture.STANCE_TEXT[stance])
	var held_ticks := 0
	var drift := 0.0
	var playing := false
	for tick in halfway + 5:
		await tree.physics_frame
		if tick == 0:
			check(absf(player.current_animation_position - clip_position) < 0.08,
				"PST-02: el clip invierte desde la pose alcanzada, sin saltar al extremo")
		if unit.posture.is_transitioning():
			held_ticks += 1
			drift = maxf(drift, GroundMath.flat_distance(position, unit.global_position))
			playing = playing or player.is_playing()
			# Repetir MOVE no permite escapar del retorno ni reiniciar su plazo.
			unit.move_to(START + Vector3(0, 0, 12), Locomotion.ARRIVE_DISTANCE, speed)
	check(absi(held_ticks - halfway) <= 2 and drift < 0.02,
		"PST-01/02: se incorpora %d ticks sin deslizarse %.3f m (esperado %d)" % [held_ticks, drift, halfway])
	check(playing and not unit.posture.is_transitioning() and unit.locomotion.is_moving,
		"PST-03: animación activa, MOVE repetido no reinicia el retorno y luego camina")
	await _h.wait_physics(20)
	check(GroundMath.flat_distance(position, unit.global_position) > 0.3,
		"PST-01/02: de pie, continúa hacia el destino")

func _check_return_and_pause() -> void:
	var unit := await _unit()
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(30)
	unit.posture.request(Posture.Stance.STANDING)
	check(unit.posture.is_transitioning(), "PST-03: volver a postura original tampoco cancela gratis")
	tree.paused = true
	for tick in 40:
		await tree.process_frame
	check(unit.posture.is_transitioning(), "PST-04: pausa conserva retorno pendiente")
	tree.paused = false
	await _h.wait_physics(32)
	check(not unit.posture.is_transitioning() and unit.posture.stance == Posture.Stance.STANDING,
		"PST-04: reanuda y termina el retorno")

func _check_fire_and_down() -> void:
	var unit := await _unit()
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	var shots := [0]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[0] += 1)
	unit.attack(enemy)
	await _h.wait_physics(90)
	check(shots[0] > 0, "PST-05: arma encarada y disparando antes de cambiar postura")
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(30)
	unit.posture.request(Posture.Stance.STANDING)
	var before: int = shots[0]
	var early_shots := 0
	for tick in 32:
		var returning := unit.posture.is_transitioning()
		var previous: int = shots[0]
		await tree.physics_frame
		if returning and unit.posture.is_transitioning():
			early_shots += shots[0] - previous
	check(early_shots == 0 and not unit.posture.is_transitioning(),
		"PST-05: no dispara durante el retorno aunque ya tenía el arma lista")
	await _h.wait_physics(60)
	check(shots[0] > before, "PST-05: terminado el retorno vuelve a disparar")
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(30)
	unit.move_to(START + Vector3(0, 0, 12))
	_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", 10000.0, _lab.clock.tick))
	await _h.wait_physics(10)
	check(not unit.is_capable() and not unit.locomotion.is_moving and unit.velocity.is_zero_approx(),
		"PST-04: caer durante la incorporación cancela la marcha pendiente")

func _check_all_returns() -> void:
	var unit := await _unit()
	for source: Posture.Stance in Posture.Stance.values():
		for destination: Posture.Stance in Posture.Stance.values():
			if source == destination:
				continue
			unit.posture.request(source)
			await _h.wait_physics(75)
			unit.posture.request(destination)
			var halfway := roundi(Posture.transition_seconds(source, destination) * 30.0)
			await _h.wait_physics(halfway)
			unit.posture.request(source)
			var elapsed := 0
			while unit.posture.is_transitioning() and elapsed < halfway + 4:
				await tree.physics_frame
				elapsed += 1
			check(absi(elapsed - halfway) <= 2 and unit.posture.stance == source and not unit.posture.is_transitioning(),
				"PST-03: %s → %s → origen retorna en %d ticks (esperado %d)" % [
					Posture.STANCE_TEXT[source], Posture.STANCE_TEXT[destination], elapsed, halfway])

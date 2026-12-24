extends TestSuite

const FIELD: PackedScene = preload("res://content/maps/labs/lab_field.tscn")

func run() -> void:
	var h := LabHarness.new(tree, FIELD)
	var lab := await h.open()
	check(lab.autonomous_fire.enabled and lab.postures.enabled and lab.peek.enabled,
		"PC-01: se integra en campo con IA activa por defecto")
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek, lab.contact_search, lab.care, lab.help_calls]:
		service.set("enabled", false)
	for actor: Soldier in lab.units:
		actor.stop()
	for faction in ["A", "B"]:
		var unit := lab.spawn_soldier(faction, Vector3(0, 0, -26.1), Vector3.BACK)
		await h.wait_physics(4)
		unit.posture.request(Posture.Stance.PRONE)
		check(unit.posture.is_transitioning() and unit.posture.transition_clip() == &"prone_transition_compressed",
			"PC-02 %s: junto a pared elige recorrido recogido sin atravesarla" % faction)
		await h.wait_physics(76)
		check(unit.posture.is_prone() and unit.weapon.barrel_blocked and not unit.weapon.is_aim_ready(),
			"PC-03 %s: tendido no recibe encare gratis contra pared" % faction)
		check(unit.visual().active_animation() == "prone_idle_compressed" and unit.weapon.has_pose_room(&"prone_idle_compressed", 0, 1),
			"PC-04 %s: pose recogida tendida real y fusil fuera del sólido" % faction)
		var ammunition := unit.weapon.rounds_in_magazine
		unit.fire_control.fire_shot(unit.get_muzzle_point() + unit.get_facing() * 20)
		check(unit.weapon.rounds_in_magazine == ammunition, "PC-05 %s: obstrucción no gasta/emite disparo" % faction)
		unit.face(Vector3.FORWARD)
		unit.weapon.hold_aim(lab.clock.tick + 600)
		await h.wait_physics(5)
		check(not unit.weapon.is_aim_ready(), "PC-06 %s: despejar exige encare completo" % faction)
		await h.wait_physics(30)
		check(unit.weapon.is_aim_ready(), "PC-07 %s: despejado recupera tiro" % faction)
		unit.weapon.rounds_in_magazine = 0
		unit.weapon.start_reload()
		await h.wait_physics(30)
		unit.posture.request(Posture.Stance.CROUCHED)
		var t := unit.posture.pose_progress()
		tree.paused = true
		for i in 8: await tree.process_frame
		check(unit.posture.pose_progress() == t and unit.weapon.rounds_in_magazine == 0,
			"PC-08 %s: pausa congela apoyo y munición" % faction)
		tree.paused = false
		await h.wait_physics(76)
		check(unit.posture.is_crouched() and unit.weapon.rounds_in_magazine == 0,
			"PC-09 %s: del suelo termina en rodilla sin acabar recarga interrumpida" % faction)
		unit.weapon.cancel_reload()
		unit.global_position = Vector3(10, 0, -40)
		unit.posture.request(Posture.Stance.PRONE)
		await h.wait_physics(76)
		var roof := _roof(lab, unit.global_position)
		await h.wait_physics(3)
		unit.posture.request(Posture.Stance.STANDING)
		check(unit.posture.is_prone() and not unit.posture.is_transitioning() and not unit.posture.blocked_reason.is_empty(),
			"PC-10 %s: techo rechaza incorporación conservando cápsula/apoyo" % faction)
		var initial := unit.global_position
		var outcome := {"value": -1}
		unit.locomotion.move_finished.connect(func(value: OrderOutcome.Kind) -> void: outcome["value"] = value)
		unit.move_to(initial + Vector3(0,0,5))
		await h.wait_physics(60)
		check(GroundMath.flat_distance(unit.global_position, initial) < .01 and unit.locomotion.is_moving,
			"PC-11 %s: marcha espera incorporación sin deslizarse tendido" % faction)
		tree.paused = true
		var tick := lab.clock.tick
		for i in 12: await tree.process_frame
		check(lab.clock.tick == tick, "PC-12 %s: pausa no vence timeout" % faction)
		tree.paused = false
		await h.wait_physics(130)
		check(not unit.locomotion.is_moving and outcome["value"] == OrderOutcome.Kind.BLOCKED,
			"PC-13 %s: sin espacio termina marcha con fallo recuperable" % faction)
		roof.queue_free()
		await h.wait_physics(3)
		unit.move_to(initial + Vector3(0,0,5))
		await h.wait_physics(130)
		check(unit.posture.stance == Posture.Stance.STANDING and GroundMath.flat_distance(unit.global_position, initial) > .3,
			"PC-14 %s: al despejar una nueva orden se incorpora y continúa" % faction)
		unit.locomotion.stop()
		unit.global_position = initial
		unit.posture.request(Posture.Stance.PRONE)
		await h.wait_physics(76)
		roof = _roof(lab, initial)
		await h.wait_physics(3)
		unit.move_to(initial + Vector3(0,0,5))
		await h.wait_physics(30)
		roof.queue_free()
		await h.wait_physics(140)
		check(unit.posture.stance == Posture.Stance.STANDING and GroundMath.flat_distance(initial, unit.global_position) > .3,
			"PC-15 %s: despejar antes del timeout recupera la misma marcha pendiente" % faction)
		unit.locomotion.stop()
		unit.global_position = initial
		unit.posture.request(Posture.Stance.PRONE)
		await h.wait_physics(76)
		roof = _roof(lab, initial)
		await h.wait_physics(3)
		unit.move_to(initial + Vector3(0,0,5))
		await h.wait_physics(10)
		lab.damage.apply(lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", 10000, lab.clock.tick))
		await h.wait_physics(3)
		check(unit.is_dead() and not unit.locomotion.is_moving and not unit.posture.is_transitioning(),
			"PC-16 %s: muerte cancela incorporación/marcha pendiente" % faction)
		roof.queue_free()
		await h.wait_physics(3)
		unit.global_position = Vector3(20 if faction == "A" else 24, 0, -40)
	var shooter := lab.spawn_soldier("A", Vector3(-14,0,-26.1), Vector3.BACK)
	var target := lab.spawn_soldier("B", Vector3(-14,0,-20), Vector3.FORWARD)
	target.health.invulnerable = true
	var shots := [0]
	shooter.shot_fired.connect(func(_a: Vector3, _b: Vector3) -> void: shots[0] += 1)
	shooter.attack(target)
	await h.wait_physics(70)
	check(shots[0] > 0, "PC-17: combate real encarado antes de cambiar apoyo")
	shooter.posture.request(Posture.Stance.CROUCHED)
	var before: int = shots[0]
	await h.wait_physics(10)
	check(shooter.weapon.carry_target() == WeaponComponent.Carry.COMPRESSED and shots[0] == before,
		"PC-18: ataque en curso no mantiene encare ficticio durante transición recogida")
	await h.wait_physics(20)
	shooter.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	shooter.face(Vector3.FORWARD)
	target.global_position = Vector3(-14,0,-40)
	shooter.attack(target)
	shooter.posture.request(Posture.Stance.STANDING)
	await h.wait_physics(25)
	check(not shooter.weapon.is_aim_ready() and shots[0] == before,
		"PC-19: al terminar apoyo recogido aún paga nuevo encare antes de disparar")
	await h.wait_physics(50)
	check(shots[0] > before, "PC-20: con apoyo y encare terminados vuelve a disparar")
	await h.close_lab()
	await h.dispose()


func _roof(lab: Lab, position: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, .2, 4)
	collision.shape = shape
	body.add_child(collision)
	lab.add_child(body)
	body.global_position = position + Vector3(0,1.1,0)
	return body

extends TestSuite

const SCENES: Array[PackedScene] = [preload("res://content/maps/labs/lab_field.tscn"),
	preload("res://content/maps/labs/lab_posture.tscn"), preload("res://content/maps/labs/lab_medical.tscn"),
	preload("res://content/maps/labs/lab_weapon_space.tscn")]

func run() -> void:
	for scene in SCENES:
		var h := LabHarness.new(tree, scene)
		var lab := await h.open()
		check(lab.units.all(func(u: Soldier) -> bool: return u.weapon.clearance_enabled),
			"INT-01: reglas de arma comunes al aparecer en %s" % scene.resource_path.get_file())
		var added := lab.spawn_soldier("A", Vector3(12, 0, 12), Vector3.FORWARD)
		check(added != null and added.weapon.clearance_enabled and not added.health.invulnerable,
			"INT-02: añadido normal conserva reglas y salud normal en %s" % scene.resource_path.get_file())
		if scene == SCENES[0]:
			check(lab.autonomous_fire.enabled and lab.autonomous_cover.enabled and lab.postures.enabled \
				and lab.peek.enabled and lab.contact_search.enabled and lab.care.enabled,
				"INT-03: campo principal mantiene todas las IA, combate y rescate activos")
		await h.close_lab()
		await h.dispose()
	await _combinations()


func _combinations() -> void:
	var h := LabHarness.new(tree, SCENES[0])
	var lab := await h.open()
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek,
		lab.contact_search, lab.care, lab.help_calls]:
		service.set("enabled", false)
	for actor: Soldier in lab.units:
		actor.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
		actor.fire_control.stop_fire_on_move()
		actor.locomotion.stop()
	var unit := lab.player_units[0] as Soldier
	var profile := RifleEnvelope.parts("A", &"aim")
	var shared_shape: BoxShape3D = profile["shapes"][0]
	var shared_size := shared_shape.size
	unit.weapon.sample_barrel(Vector3.ZERO, .1)
	(lab.player_units[1] as Soldier).weapon.sample_barrel(Vector3.ZERO, .9)
	check(shared_shape.size == shared_size,
		"INT-16: anticipación distinta por soldado no muta las formas compartidas")
	await _place(h, lab, unit, Vector3(-14, 0, -26.1))
	check(not unit.weapon.sample_barrel() and unit.weapon.is_aim_ready(),
		"INT-04: de pie dispara sobre pared de 1,3 m sin falso bloqueo por cargador")
	var rounds := unit.weapon.rounds_in_magazine
	unit.fire_control.fire_shot(unit.get_muzzle_point() + Vector3.BACK * 15)
	check(unit.weapon.rounds_in_magazine == rounds - 1, "INT-05: tiro sobre cobertura usa munición real")
	unit.posture.request(Posture.Stance.CROUCHED)
	await h.wait_physics(35)
	check(unit.posture.is_crouched() and not unit.weapon.is_aim_ready() and unit.weapon.sample_barrel(),
		"INT-06: agachado tras la misma pared no obtiene encare a través del sólido")
	unit.posture.request(Posture.Stance.STANDING)
	await h.wait_physics(30)
	for side in [-1, 1]:
		await _place(h, lab, unit, Vector3(-float(side) * 2.88, 0, -26.1))
		check(unit.lean.start(side), "INT-07: inicia asomo %d con control real del cuerpo" % side)
		for tick in 110:
			unit.weapon.hold_aim(lab.clock.tick + 120)
			await h.wait_physics(1)
		check(unit.lean.is_leaned() and unit.weapon.is_aim_ready(),
			"INT-08: asomo %d despeja el fusil y paga encare" % side)
		unit.weapon.rounds_in_magazine = 0
		unit.weapon.start_reload()
		await h.wait_physics(5)
		check(unit.lean.is_transitioning() and not unit.weapon.is_reloading() and unit.weapon.is_waiting_to_reload(),
			"INT-09: recargar %d pide volver del asomo, sin progreso ni apoyo ficticio" % side)
		unit.weapon.cancel_reload()
		unit.lean.stop()
		await h.wait_physics(80)
	await _place(h, lab, unit, Vector3(0, 0, -26.1))
	var before_turn := unit.rotation.y
	unit.weapon.rounds_in_magazine = 0
	unit.weapon.start_reload()
	await h.wait_physics(20)
	check(absf(angle_difference(before_turn, unit.rotation.y)) > .1 and unit.weapon.rounds_in_magazine == 0,
		"INT-14: busca orientación libre para recargar con giro gradual, sin balas anticipadas")
	await h.wait_physics(30)
	var before_raw := unit.weapon.rounds_in_magazine
	unit.fire_control.fire_shot(unit.get_muzzle_point() + unit.get_facing() * 20)
	check(unit.weapon.is_reloading() and unit.weapon.rounds_in_magazine == before_raw,
		"INT-17: llamada directa tampoco dispara durante recarga activa")
	await h.wait_physics(140)
	check(unit.weapon.rounds_in_magazine == unit.weapon.definition.magazine_size,
		"INT-15: junto al muro gira y termina una recarga real sin abandonar su posición")
	await _place(h, lab, unit, Vector3(0, 0, -26.1))
	# Corral físico temporal de prueba. Sin navegación mientras existe; se retira
	# antes de volver a moverse, no es destrucción/nav dinámica del producto.
	var room: Array[StaticBody3D] = []
	for offset: Vector3 in [Vector3(.5, 1.25, 0), Vector3(-.5, 1.25, 0), Vector3(0, 1.25, .5), Vector3(0, 1.25, -.5)]:
		var wall := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(.1, 2.5, 2) if offset.x != 0 else Vector3(2, 2.5, .1)
		collision.shape = shape
		wall.add_child(collision)
		lab.add_child(wall)
		wall.global_position = unit.global_position + offset
		room.append(wall)
	await h.wait_physics(3)
	unit.weapon.rounds_in_magazine = 0
	unit.weapon.start_reload()
	await h.wait_physics(180)
	check(unit.weapon.is_waiting_to_reload() and not unit.weapon.is_reloading() \
		and unit.weapon.reload_progress() == 0 and unit.weapon.rounds_in_magazine == 0,
		"INT-10: pared alta impide completar recarga invisible o conceder balas")
	var tick := lab.clock.tick
	tree.paused = true
	for frame in 12:
		await tree.process_frame
	check(lab.clock.tick == tick and unit.weapon.rounds_in_magazine == 0,
		"INT-11: pausa conserva reloj y recarga pendiente")
	tree.paused = false
	for wall in room:
		wall.queue_free()
	await h.wait_physics(3)
	unit.move_to(Vector3(0, 0, -31), .1, 1.4)
	await h.wait_physics(300)
	check(unit.weapon.rounds_in_magazine == unit.weapon.definition.magazine_size and not unit.weapon.is_waiting_to_reload(),
		"INT-12: despejar con movimiento real permite recarga completa")
	unit.locomotion.stop()
	unit.weapon.rounds_in_magazine = 0
	unit.weapon.start_reload()
	await h.wait_physics(60)
	unit.posture.request(Posture.Stance.CROUCHED)
	await h.wait_physics(2)
	check(unit.weapon.is_waiting_to_reload() and unit.weapon.reload_progress() == 0 and unit.weapon.rounds_in_magazine == 0,
		"INT-18: cambiar apoyo interrumpe recarga sin conservar progreso ni conceder munición")
	await h.wait_physics(45)
	check(unit.weapon.rounds_in_magazine == 0 and unit.weapon.reload_progress() < .4,
		"INT-19: con nuevo apoyo estable paga una recarga nueva completa")
	await h.wait_physics(160)
	check(unit.weapon.rounds_in_magazine == unit.weapon.definition.magazine_size,
		"INT-20: recarga reiniciada termina y entrega munición una sola vez")
	unit.posture.request(Posture.Stance.STANDING)
	await h.wait_physics(45)
	await _place(h, lab, unit, Vector3(0, 0, -26.1))
	unit.weapon.rounds_in_magazine = 0
	unit.weapon.start_reload()
	var event := lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", 10000, lab.clock.tick)
	lab.damage.apply(event)
	check(unit.is_dead() and not unit.weapon.is_waiting_to_reload() and not unit.weapon.is_reloading(),
		"INT-13: muerte cancela recarga y espera sin reservas retenidas")
	await h.close_lab()
	await h.dispose()


func _place(h: LabHarness, lab: Lab, unit: Soldier, at: Vector3) -> void:
	unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	unit.locomotion.stop()
	unit.lean.cancel_now()
	unit.weapon.cancel_reload()
	unit.velocity = Vector3.ZERO
	unit.global_position = at
	unit.face(Vector3.BACK)
	unit.weapon.hold_aim(lab.clock.tick + 600)
	await h.wait_physics(45)

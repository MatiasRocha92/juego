extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_weapon_space.tscn")

func run() -> void:
	var h := LabHarness.new(tree, LAB)
	var lab := await h.open()
	lab.autonomous_fire.enabled = false
	var unit := lab.player_units[0] as Soldier
	unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	unit.locomotion.stop(OrderOutcome.Kind.CANCELLED)
	await h.wait_physics(3)
	var weapon := unit.weapon
	check(weapon.clearance_enabled and unit.health.invulnerable, "WS-01: laboratorio habilita volumen y soldados iniciales de prueba")
	weapon.refresh_readiness()
	check(weapon.sample_barrel() and weapon.carry_target() == WeaponComponent.Carry.COMPRESSED,
		"WS-02: pared a 0,65 m recoge el arma")
	check(not weapon.is_aim_ready() and weapon.movement_speed_limit() <= weapon.definition.compressed_carry_speed,
		"WS-03: recogida bloquea preparación y limita velocidad sin cortar inercia")
	var rounds := weapon.rounds_in_magazine
	var shots: Array[int] = [0]
	unit.fire_control.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[0] += 1)
	unit.fire_control.fire_shot(unit.get_muzzle_point() + unit.get_facing() * 20)
	check(weapon.rounds_in_magazine == rounds and shots[0] == 0, "WS-04: llamada directa bloqueada no gasta ni emite disparo")
	await h.wait_physics(30)
	check(weapon.carry_state() == WeaponComponent.Carry.COMPRESSED, "WS-05: transición recogida termina por reloj")
	# Alcance del clip que se muestrea recogido (`aim`), no la envolvente estática: esta une
	# `raise_compressed`, que llega más lejos desde que el fusil va al hombro (JUG-030).
	var reach := 0.0
	for box: AABB in weapon.clearance_boxes():
		reach = maxf(reach, -box.position.z)
	unit.global_position.z = -8.15 - reach - 0.05
	weapon.refresh_readiness()
	check(not weapon.sample_barrel() and weapon.barrel_blocked and weapon.carry_target() == WeaponComponent.Carry.COMPRESSED,
		"WS-14: histéresis mantiene recogida 5 cm después de la envolvente medida")
	unit.global_position.z = -8.8
	var saved_tick := lab.clock.tick
	lab.clock.set_physics_process(false)
	await h.wait_physics(10)
	check(lab.clock.tick == saved_tick and not weapon.is_aim_ready(), "WS-06: pausa conserva reloj/guardia")
	lab.clock.set_physics_process(true)
	# Giro lejos de la pared: cabe, pero sigue siendo necesario subir el arma.
	unit.rotation.y += PI
	weapon.hold_aim(lab.clock.tick + 180)
	weapon.refresh_readiness()
	check(not weapon.sample_barrel() and weapon.carry_target() == WeaponComponent.Carry.AIM and not weapon.is_aim_ready(),
		"WS-07: girar despeja y empieza encare, sin disparo inmediato")
	await h.wait_physics(30)
	check(weapon.is_aim_ready(), "WS-08: disponible solo tras coste de encare")
	rounds = weapon.rounds_in_magazine
	unit.fire_control.fire_shot(unit.get_muzzle_point() + unit.get_facing() * 15)
	check(weapon.rounds_in_magazine == rounds - 1 and shots[0] == 1, "WS-09: espacio libre y encare permiten un disparo")
	# Un canto fuera de la línea central aún invade el radio del arma.
	unit.global_position = Vector3(12, 0, -14)
	unit.face(Vector3.BACK)
	var corner := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.01, 0.2, 0.01)
	collision.shape = shape
	corner.add_child(collision)
	lab.add_child(corner)
	var box := weapon.barrel_bounds()
	corner.global_position = unit.global_transform * (box.get_center() + Vector3(box.size.x * 0.4, 0, 0))
	await h.wait_physics(2)
	var origin := unit.global_transform * Vector3(box.get_center().x, box.get_center().y, 0)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.BACK * reach, 1)
	check(unit.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() and weapon.sample_barrel(),
		"WS-15: volumen detecta canto fino que no corta el rayo central")
	corner.queue_free()
	# Moverlo para solapar el origen con el sólido: cast_motion solo no lo detectaría.
	unit.global_position = Vector3(-1, 0, -8)
	weapon.refresh_readiness()
	check(weapon.sample_barrel() and not weapon.is_aim_ready(), "WS-10: origen dentro del sólido no permite disparar")
	unit.global_position = Vector3(-1, 0, -8.8)
	unit.face(Vector3.BACK)
	weapon.refresh_readiness()
	var wall := lab.navigation_region.find_child("DoorLeft", true, false) as Node3D
	check(wall != null, "WS-11: existe obstáculo físico del escenario")
	if wall != null:
		wall.queue_free()
		await h.wait_physics(3)
	weapon.refresh_readiness()
	check(not weapon.barrel_blocked, "WS-12: quitar sólido despeja sin cache geométrico obsoleto")
	unit.weapon_slung = true
	weapon.refresh_readiness()
	check(weapon.carry_state() == WeaponComponent.Carry.SLUNG and not weapon.is_aim_ready(), "WS-13: colgada conserva disponibilidad propia")
	unit.weapon_slung = false
	await h.close_lab()
	await h.dispose()

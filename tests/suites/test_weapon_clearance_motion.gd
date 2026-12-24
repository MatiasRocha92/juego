extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_weapon_space.tscn")
const WALL := AABB(Vector3(-4.5, 0, -8.15), Vector3(4, 2.5, .3))

func run() -> void:
	var h := LabHarness.new(tree, LAB)
	var lab := await h.open()
	lab.autonomous_fire.enabled = false
	var blue := lab.player_units[0] as Soldier
	var red := lab.units[1] as Soldier
	var blue_box := blue.weapon.barrel_bounds()
	var red_box := red.weapon.barrel_bounds()
	check(red_box.position.z < blue_box.position.z - .05,
		"WCM-01: fusil rojo ocupa más alcance que el azul según los modelos")
	for unit: Soldier in [blue, red]:
		await _approach(h, lab, unit)
		await _door(h, lab, unit)
		# Dejar el carril libre para el siguiente bando.
		unit.locomotion.stop()
		unit.global_position = Vector3(15, 0, 12)
	await h.close_lab()
	await h.dispose()


func _prepare(h: LabHarness, lab: Lab, unit: Soldier, at: Vector3, facing: Vector3) -> void:
	unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	unit.locomotion.stop()
	unit.velocity = Vector3.ZERO
	unit.global_position = at
	unit.face(facing)
	unit.weapon.hold_aim(lab.clock.tick + 1500)
	await h.wait_physics(45)


func _approach(h: LabHarness, lab: Lab, unit: Soldier) -> void:
	await _prepare(h, lab, unit, Vector3(-1.2, 0, -11.5), Vector3.BACK)
	unit.locomotion.gait = Locomotion.Gait.TACTICAL
	unit.locomotion.move_to(Vector3(-1.2, 0, -8.55), .1, 1.4)
	var compressed := false
	var clipped := 0
	var max_x := -INF
	var last_speed := 0.0
	var max_gain := 0.0
	for frame in 240:
		await h.wait_physics(1)
		compressed = compressed or unit.weapon.carry_target() == WeaponComponent.Carry.COMPRESSED
		var speed := GroundMath.flat(unit.velocity).length()
		if unit.global_position.z < -10:
			max_gain = maxf(max_gain, (speed - last_speed) * 60)
		last_speed = speed
		var visual := unit.get_node("SoldierVisual") as SoldierVisual
		var prop := visual.weapon_prop()
		for mesh: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			var world_box: AABB = mesh.global_transform * mesh.get_aabb()
			if world_box.intersects(WALL):
				clipped += 1
		max_x = maxf(max_x, unit.global_position.z)
	check(compressed and max_x > -8.8, "WCM-02 %s: acercamiento físico recoge y llega al muro" % unit.faction_id)
	check(clipped == 0, "WCM-03 %s: fusil visible no penetra el muro al acercarse (%d)" % [unit.faction_id, clipped])
	check(max_gain <= Locomotion.ACCELERATION * 1.1,
		"WCM-04 %s: recogida conserva aceleración gradual (%.2f)" % [unit.faction_id, max_gain])
	check(not unit.weapon.is_aim_ready(), "WCM-05 %s: junto al muro no hay encare ni fuego" % unit.faction_id)
	# Orden detrás del soldado: Locomotion gira con su límite, no teletransportar la pose.
	unit.locomotion.move_to(Vector3(-1.2, 0, -11.5), .1, 1.4)
	unit.locomotion.gait = Locomotion.Gait.TACTICAL
	var yaw := unit.rotation.y
	var worst_turn := 0.0
	var exit_tick := -1
	var free_tick := -1
	var turn_clips := 0
	for frame in 240:
		await h.wait_physics(1)
		var visual := unit.get_node("SoldierVisual") as SoldierVisual
		for mesh: MeshInstance3D in visual.weapon_prop().find_children("*", "MeshInstance3D", true, false):
			var world_box: AABB = mesh.global_transform * mesh.get_aabb()
			if world_box.intersects(WALL):
				turn_clips += 1
		worst_turn = maxf(worst_turn, absf(angle_difference(yaw, unit.rotation.y)) * 60 / Locomotion.turn_rate(unit.velocity.length()))
		yaw = unit.rotation.y
		if exit_tick < 0 and unit.weapon.carry_target() == WeaponComponent.Carry.AIM:
			exit_tick = lab.clock.tick
		if free_tick < 0 and unit.weapon.is_aim_ready():
			free_tick = lab.clock.tick
	check(worst_turn <= 1.15, "WCM-06 %s: giro real respeta límite (%.2f)" % [unit.faction_id, worst_turn])
	check(turn_clips == 0, "WCM-10 %s: giro/salida no atraviesan muro (%d)" % [unit.faction_id, turn_clips])
	check(exit_tick >= 0 and free_tick - exit_tick >= 24,
		"WCM-07 %s: despejar girando paga encare (%d ticks)" % [unit.faction_id, free_tick - exit_tick])


func _door(h: LabHarness, lab: Lab, unit: Soldier) -> void:
	await _prepare(h, lab, unit, Vector3(0, 0, -10.5), Vector3.BACK)
	unit.locomotion.gait = Locomotion.Gait.TACTICAL
	unit.locomotion.move_to(Vector3(0, 0, -5.5), .1, 1.4)
	var penetration := false
	for frame in 300:
		await h.wait_physics(1)
		if absf(unit.global_position.z + 8) < .5:
			penetration = penetration or absf(unit.global_position.x) > .16
	check(unit.global_position.z > -6 and not penetration,
		"WCM-08 %s: cruza puerta de 1 m con colisión corporal real (%s lateral=%s)" % [unit.faction_id, unit.global_position, penetration])
	# Frenado forzado conserva recorrido y desaceleración, también con consulta activa.
	unit.locomotion.move_to(Vector3(0, 0, 0), .1, 1.4)
	await h.wait_physics(45)
	var before := GroundMath.flat(unit.velocity).length()
	unit.locomotion.stop(OrderOutcome.Kind.CANCELLED, true)
	await h.wait_physics(1)
	var after := GroundMath.flat(unit.velocity).length()
	check(before > 1 and after > 0 and before - after <= Locomotion.DECELERATION / 60 * 1.1,
		"WCM-09 %s: STOP frena con inercia (%.2f → %.2f)" % [unit.faction_id, before, after])

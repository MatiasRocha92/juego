extends TestSuite

## JUG-291 (D553–D557): BTR-82A. Ruedas (dirección, radio, sin giro en el lugar, suspensión), conductor (llega a los
## costados y atrás), torreta y límites, 2A72 con dos municiones y PKT coaxial, puertas laterales con infantería, blindaje.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const BTR: VehicleDefinition = preload("res://content/definitions/vehicles/btr_82a.tres")
const LOG_PATH: String = "res://logs/jug291/medidas_test_vehicle_btr.txt"
## Zona llana y libre del laboratorio.
const LANE := Vector3(45.0, 0.0, 60.0)

var _log := PackedStringArray()
var _lab: VehicleLab


func run() -> void:
	_test_rig()
	await _test_rest_and_drive()
	await _test_turn()
	await _test_driver()
	await _test_flat_tire()
	await _test_turret_and_guns()
	await _test_kills_soldier()
	await _test_doors()
	await _test_dismount_and_embark()
	await _test_under_fire_door()
	await _test_armor()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_PATH.get_base_dir()))
	var file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_log) + "\n")


func _note(text: String) -> void:
	_log.append(text)
	print("    ", text)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _open(yaw: float = 0.0, at: Vector3 = LANE) -> TrackedVehicle:
	_lab = (load(LAB_SCENE) as PackedScene).instantiate() as VehicleLab
	_lab.manual_control = false
	_lab.with_sound = false
	tree.root.add_child(_lab)
	await _frames(3)
	var v := _lab.spawn_vehicle(at, yaw, "BTR-T", BTR)
	await _frames(90)
	return v


func _close() -> void:
	_lab.queue_free()
	await _frames(3)


func _test_rig() -> void:
	var rig := VehicleRig.build(BTR)
	check(rig.wheeled and rig.wheels.size() == 8, "el rig del BTR es de ruedas con ocho ruedas")
	check(rig.wheels.filter(func(w: VehicleRig.WheelSpec) -> bool: return w.steered).size() == 4, "doblan las cuatro de adelante")
	check(rig.side_doors.size() == 2 and rig.side_doors[0].leaves.size() == 2, "dos puertas laterales de dos hojas")
	check(rig.seats.size() == BTR.passenger_capacity, "siete asientos")
	check(rig.warnings.is_empty(), "sin avisos: %s" % ", ".join(rig.warnings))


func _test_rest_and_drive() -> void:
	var v: TrackedVehicle = await _open()
	var tilt := rad_to_deg(v.global_transform.basis.y.angle_to(Vector3.UP))
	_note("reposo: y %.3f (rig %.3f), inclinación %.2f°, compresión %.3f" % [v.global_position.y, v.rig.ground_offset, tilt, v.state.wheel_compression[0]])
	check(v.state.wheel_contact.count(true) == 8, "las ocho ruedas apoyan")
	check(absf(v.global_position.y - v.rig.ground_offset - _lab.ground_height(LANE.x, LANE.z)) < 0.06 and tilt < 1.5, "queda a su altura y derecho")
	check(v.linear_velocity.length() < 0.05, "quieto no se mueve")
	check(v.belts.is_empty(), "sin orugas")
	# No gira en el lugar.
	var yaw := v.global_rotation.y
	v.set_drive(0.0, 1.0)
	await _frames(120)
	check(absf(angle_difference(yaw, v.global_rotation.y)) < deg_to_rad(1.0), "parado no gira en el lugar")
	check(v.wheeled_gear.wheel_angles[0] > deg_to_rad(10.0), "pero las ruedas de adelante doblan")
	var start := v.global_position
	v.set_drive(1.0, 0.0)
	await _frames(300)
	var speed := v.forward_speed()
	_note("5 s a fondo: %.1f km/h, %.1f m" % [speed * 3.6, v.global_position.distance_to(start)])
	check(speed * 3.6 > 22.0 and speed * 3.6 < BTR.max_speed_field_kmh + 2.0, "acelera como un 8×8 de 15 t")
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	await _frames(180)
	check(absf(v.forward_speed()) < 0.1, "frena y queda quieto")
	await _close()


func _test_turn() -> void:
	for reverse: bool in [false, true]:
		var v: TrackedVehicle = await _open(0.0, Vector3(45.0, 0.0, 20.0))
		v.set_drive(-0.6 if reverse else 0.18, 1.0)
		await _frames(240)
		var yaw := v.yaw_rate()
		var speed := absf(v.forward_speed())
		var radius := speed / maxf(absf(yaw), 0.001)
		_note("giro a fondo %s: %.1f km/h, radio %.1f m" % ["en reversa" if reverse else "adelante", speed * 3.6, radius])
		check(yaw < 0.0, "giro + dobla en sentido horario (%s)" % ("reversa" if reverse else "adelante"))
		check(radius > 10.5 and radius < 16.0, "radio de giro real (~13 m)")
		check(v.global_transform.basis.y.y > 0.99, "sin volcar")
		await _close()


func _test_driver() -> void:
	for goal: Vector3 in [Vector3(0, 0, -40), Vector3(40, 0, -10), Vector3(9, 0, 0), Vector3(-7, 0, 7), Vector3(0, 0, 45), Vector3(0, 0, 15)]:
		var v: TrackedVehicle = await _open(0.0, Vector3(45.0, 0.0, 20.0))
		var driver: VehicleDriver = _lab.drivers[v]
		var target := v.global_position + goal
		driver.move_to(target)
		var steps := 0
		while driver.is_moving() and steps < 60 * 80:
			await _frames(1)
			steps += 1
		var gap := GroundMath.flat(v.global_position - driver.waypoints[0] if not driver.waypoints.is_empty() else v.global_position - target).length()
		_note("orden a %s: %s en %.1f s, a %.1f m, %d tramos" % [goal, driver.status_name(), steps / 60.0, gap, driver.legs])
		check(driver.status == VehicleDriver.Status.ARRIVED and gap < 4.5, "llega a %s sin girar en el lugar (%s, %.1f m)" % [goal, driver.status_name(), gap])
		await _close()


func _test_flat_tire() -> void:
	var v: TrackedVehicle = await _open()
	for i in v.road_wheels.size():
		if v.road_track[i] == 0:
			v.damage_model.damage_wheel(i, 500.0, 0.1)
	await _frames(90)
	check(v.damage_model.broken_wheels(0) == 4, "cuatro neumáticos rotos")
	var roll := rad_to_deg(asin(v.global_transform.basis.x.y))
	_note("cuatro neumáticos izquierdos rotos: rolido %.2f°" % roll)
	check(roll > 1.0, "se inclina hacia los rotos")
	v.set_drive(0.5, 0.0)
	await _frames(180)
	check(v.forward_speed() > 1.0, "sigue andando con los neumáticos rotos")
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	await _frames(120)
	check(v.damage_model.start_track_repair().is_empty(), "puede cambiar las ruedas")
	v.set_brake(false)
	await _frames(int(BTR.track_patch_seconds * 4.0 * 60.0) + 60)
	check(v.damage_model.broken_wheels(0) == 0, "quedan cambiadas")
	await _close()


func _test_turret_and_guns() -> void:
	var v: TrackedVehicle = await _open()
	v.aim_angles(90.0, 80.0)
	await _frames(150)
	check(absf(rad_to_deg(v.state.turret_yaw) - 90.0) < 0.5 and absf(rad_to_deg(v.state.gun_pitch) - 45.0) < 0.5, "la torreta gira y el cañón sube hasta 45°")
	v.aim_angles(0.0, -30.0)
	await _frames(180)
	check(absf(rad_to_deg(v.state.gun_pitch) + 5.0) < 0.5, "y baja hasta −5°")
	var gunner: VehicleGunner = _lab.gunners[v]
	var aim := v.global_position + Vector3(20.0, 0.5, -60.0)
	gunner.fire_at(aim)
	await _frames(180)
	check(v.gun.shots_fired == 4, "ráfaga corta de 4 del 2A72 (%d)" % v.gun.shots_fired)
	check(v.gun.belt_left == 196, "gasta la explosiva")
	gunner.cancel()
	v.cycle_weapon()
	check(not v.use_coax and v.gun.definition.weapon_id == "2a72_30mm_ap" and v.gun.belt_left == 100, "pasa a la perforante, con su propia cuenta")
	gunner.fire_at(aim)
	await _frames(120)
	check(v.gun.belt_left == 96 and v.gun.shots_fired == 8, "la perforante gasta la suya")
	gunner.cancel()
	v.cycle_weapon()
	check(v.use_coax, "y de ahí a la coaxial")
	v.coax.belt_left = 2
	gunner.fire_at(aim)
	await _frames(100)
	check(v.coax.is_reloading(), "con la cinta vacía la cambia")
	await _frames(60 * 10)
	check(v.coax.reload_count == 1 and v.coax.reserve_left == 1500, "cambió la cinta de la coaxial")
	check(v.coax.shots_fired == 10 and v.gun.shots_fired == 8, "la coaxial tira su ráfaga (%d)" % v.coax.shots_fired)
	var shot := v.gun_frame() * v.rig.coax_muzzle
	check(shot.distance_to(v.gun_frame().origin) < 1.2, "la boca de la coaxial está junto al cañón")
	v.cycle_weapon()
	check(not v.use_coax and v.gun.feed == 0 and v.gun.belt_left == 196, "vuelve a la explosiva con lo que le quedaba")
	v.gun.belt_left = 0
	check(v.gun.is_empty(), "sin munición no tira")
	await _close()


func _test_kills_soldier() -> void:
	var v: TrackedVehicle = await _open()
	var target: Soldier = _lab.SOLDIER_SCENE.instantiate()
	target.faction_id = "A"
	target.entity_id = _lab.registry.register(target, "A")
	target.position = v.global_position + Vector3(0.0, 0.2, -50.0)
	_lab._world.add_child(target)
	target.setup_combat(_lab.clock, _lab.damage, 5)
	_lab.explosions.register(target)
	await _frames(30)
	var gunner: VehicleGunner = _lab.gunners[v]
	for k in 6:
		gunner.fire_at(target.get_aim_point())
		await _frames(120)
		if not target.is_capable():
			break
	_note("soldado a 50 m: %d disparos, %d impactos" % [v.gun.shots_fired, _lab.projectiles.soldiers_hit])
	check(not target.is_capable(), "el 30 mm abate a un soldado al que apunta")
	check(v.gun.shots_fired <= 8, "con una o dos ráfagas de la explosiva (%d)" % v.gun.shots_fired)
	var he := v.gun.feeds[0].armor_profile
	var ap := v.gun.feeds[1].armor_profile
	check(ap != null and he != null and ap.penetration_near_mm > he.penetration_near_mm * 5.0, "la perforante atraviesa mucho más que la explosiva")
	await _close()


func _test_doors() -> void:
	var v: TrackedVehicle = await _open()
	var doors := v.ramp as VehicleSideDoors
	check(doors != null, "tiene puertas laterales")
	var upper := v.model_root().find_child("DoorUpper_L", true, false) as Node3D
	var lower := v.model_root().find_child("DoorLower_L", true, false) as Node3D
	var up_rest := upper.transform.basis
	v.open_ramp()
	await _frames(30)
	check(upper.transform.basis.get_rotation_quaternion().angle_to(up_rest.get_rotation_quaternion()) > 0.3, "primero abre la hoja de arriba")
	await _frames(120)
	check(doors.is_open() and doors.is_side_open(-1) and doors.is_side_open(1), "abren las dos")
	var box := (lower as MeshInstance3D).mesh.get_aabb() if lower is MeshInstance3D else AABB()
	if box.size != Vector3.ZERO:
		var tip := -INF
		for i in 8:
			tip = maxf(tip, -(v.global_transform.affine_inverse() * lower.global_transform * box.get_endpoint(i)).x)
		_note("escalón: la hoja de abajo sale hasta %.2f m del eje" % tip)
		check(tip > 1.6, "la hoja de abajo queda de escalón hacia afuera")
	check(v.top_speed() <= BTR.ramp_max_speed_kmh / 3.6 + 0.01, "con las puertas abiertas va al paso")
	v.set_drive(0.5, 0.0)
	await _frames(150)
	check(doors.is_closed(), "al andar se cierran solas")
	v.set_drive(0.0, 0.0)
	doors.set_door_mode(VehicleSideDoors.DoorMode.LEFT)
	v.open_ramp()
	await _frames(130)
	check(doors.is_side_open(-1) and not doors.is_side_open(1), "el jugador elige la izquierda")
	await _close()


func _test_dismount_and_embark() -> void:
	var v: TrackedVehicle = await _open()
	var men := _lab.man_vehicle(v, 10)
	await _frames(5)
	check(men.size() == 10 and v.crew.count() == 10, "tres tripulantes y siete infantes")
	check(v.crew.dismount() == 7, "bajan siete")
	var sides := {-1: 0, 1: 0}
	var seen := {}
	var steps := 0
	while v.crew.is_dismounting() and steps < 60 * 25:
		await _frames(1)
		steps += 1
		for m in v.crew.dismount_group.members:
			var s: Soldier = m["soldier"]
			if not seen.has(s):
				seen[s] = true
				var local := v.global_transform.affine_inverse() * s.global_position
				sides[int(signf(local.x))] += 1
				check(absf(local.x) > 1.7 and absf(local.z) < 1.6, "sale por la puerta del costado (%.1f; %.1f)" % [local.x, local.z])
	_note("desembarco: %.1f s, izquierda %d, derecha %d" % [steps / 60.0, sides[-1], sides[1]])
	check(sides[-1] >= 3 and sides[1] >= 3, "salen por los dos costados")
	await _frames(60 * 8)
	check(v.ramp.is_closed(), "las puertas se cierran después")
	var closest := INF
	for i in 7:
		for k in i:
			closest = minf(closest, men[3 + i].global_position.distance_to(men[3 + k].global_position))
	check(closest > 1.2, "quedan repartidos (%.1f m)" % closest)
	check(v.crew.embark() == 7, "vuelven a subir siete")
	steps = 0
	while v.crew.dismount_group.is_boarding() and steps < 60 * 40:
		await _frames(1)
		steps += 1
	_note("embarco: %.1f s" % (steps / 60.0))
	check(v.crew.count() == 10, "subieron todos (%d)" % v.crew.count())
	await _frames(240)
	check(v.ramp.is_closed(), "y las puertas se cierran")
	check(v.evacuate(), "evacúan")
	await _frames(60 * 14)
	check(v.crew.count() == 0, "salieron todos (%d adentro: %s)" % [v.crew.count(), v.crew.last_outcome])
	await _close()


func _test_under_fire_door() -> void:
	var v: TrackedVehicle = await _open()
	_lab.man_vehicle(v, 10)
	await _frames(5)
	v.crew.dismount_group.report_threat(v.global_position + Vector3(60.0, 0.0, -5.0))
	v.crew.dismount()
	await _frames(110)
	var doors := v.ramp as VehicleSideDoors
	check(doors.is_side_open(-1) and not doors.is_side_open(1), "con el enemigo a la derecha solo abre la izquierda")
	await _frames(60 * 11)
	check(v.crew.count() == 3, "bajaron los siete por ahí (quedan %d)" % v.crew.count())
	await _close()


func _test_armor() -> void:
	var v: TrackedVehicle = await _open()
	var at := v.global_position + Vector3(0.0, 1.55, 0.16)
	var from := at + Vector3(80.0, 0.0, 0.0)
	var rifle := ArmorPenetration.for_weapon("rifle_provisional")
	var heavy := ArmorPenetration.for_weapon("mg_12_7_provisional")
	var resolve := func(profile: ArmorPenetration) -> Dictionary:
		var hit := v.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1 << 7 | 1 << 9))
		return v.damage_model.resolve_ray_hit(hit, Vector3.LEFT, profile, 80.0, "T") if not hit.is_empty() else {}
	var stopped: Dictionary = resolve.call(rifle)
	check(int(stopped.get("outcome", -1)) != VehicleDamageModel.Outcome.PENETRATED, "el fusil no perfora la puerta cerrada (%s)" % stopped.get("region", ""))
	var pierced := 0
	for k in 10:
		pierced += 1 if int((resolve.call(heavy) as Dictionary).get("outcome", -1)) == VehicleDamageModel.Outcome.PENETRATED else 0
	check(pierced >= 5, "el 12,7 perfora el costado (%d de 10)" % pierced)
	(v.ramp as VehicleSideDoors).set_door_mode(VehicleSideDoors.DoorMode.BOTH)
	v.open_ramp()
	await _frames(130)
	var open_hit: Dictionary = resolve.call(rifle)
	check(int(open_hit.get("outcome", -1)) == VehicleDamageModel.Outcome.PENETRATED, "por la puerta abierta entra la bala de fusil (%s)" % open_hit.get("region", ""))
	# Neumático: la bala le pega a la rueda.
	var wheel := v.global_transform * v.road_wheel_center(5)
	var tire := v.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(wheel + Vector3(30.0, 0.0, 0.0), wheel, 1 << 7 | 1 << 9))
	var result := v.damage_model.resolve_ray_hit(tire, Vector3.LEFT, heavy, 30.0, "T")
	check(String(result.get("external", "")).begins_with("wheel_"), "la bala pega en la rueda (%s)" % result.get("external", ""))
	await _close()

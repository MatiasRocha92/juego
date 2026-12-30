extends TestSuite

## JUG-295 (D564–D567): BMP-2M. Oruga propia, torreta y límites, 2A42 con dos municiones y dos cadencias, PKT coaxial,
## lanzagranadas en parábola, misiles sin cable, dos puertas traseras con infantería, blindaje.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const BMP: VehicleDefinition = preload("res://content/definitions/vehicles/bmp_2m.tres")
const LOG_PATH: String = "res://logs/jug295/medidas_test_vehicle_bmp.txt"
const LANE := Vector3(45.0, 0.0, 60.0)

var _log := PackedStringArray()
var _lab: VehicleLab


func run() -> void:
	_test_rig()
	await _test_rest_and_drive()
	await _test_guns()
	await _test_grenades()
	await _test_missile()
	await _test_missile_by_mouse()
	await _test_doors()
	await _test_dismount_and_embark()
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
	var v := _lab.spawn_vehicle(at, yaw, "BMP-T", BMP)
	await _frames(90)
	return v


func _close() -> void:
	_lab.queue_free()
	await _frames(3)


func _test_rig() -> void:
	var rig := VehicleRig.build(BMP)
	check(rig.warnings.is_empty(), "sin avisos: %s" % ", ".join(rig.warnings))
	check(rig.wheels.size() == 22 and not rig.wheeled, "veintidós ruedas y oruga")
	check(rig.side_doors.size() == 2 and rig.side_doors[0].out.z > 0.99, "dos puertas que dan atrás")
	check(rig.seats.size() == BMP.passenger_capacity, "siete asientos")
	check(rig.grenade_pivot.is_finite() and rig.coax_muzzle.is_finite(), "coaxial y lanzagranadas")


func _test_rest_and_drive() -> void:
	var v: TrackedVehicle = await _open()
	var tilt := rad_to_deg(v.global_transform.basis.y.angle_to(Vector3.UP))
	_note("reposo: y %.3f (rig %.3f), inclinación %.2f°, compresión %.3f" % [v.global_position.y, v.rig.ground_offset, tilt, v.state.wheel_compression[0]])
	check(v.state.wheel_contact.count(true) == 12, "las doce ruedas apoyan (%d)" % v.state.wheel_contact.count(true))
	check(absf(v.global_position.y - v.rig.ground_offset - _lab.ground_height(LANE.x, LANE.z)) < 0.06 and tilt < 1.5, "queda a su altura y derecho")
	var lowest := INF
	var links := v.belts[0].link_count
	for i in links:
		lowest = minf(lowest, v.link_global_transform(0, i).origin.y)
	_note("oruga: %d eslabones por lado, el más bajo a %.3f m del suelo, caída %.3f" % [links, lowest - _lab.ground_height(LANE.x, LANE.z), v.belts[0].path.max_sag if "path" in v.belts[0] else -1.0])
	check(links > 75 and links < 100, "cantidad de eslabones real (~85)")
	var yaw := v.global_rotation.y
	v.set_drive(0.0, 1.0)
	await _frames(120)
	check(absf(angle_difference(yaw, v.global_rotation.y)) > deg_to_rad(15.0), "gira en el lugar")
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	await _frames(60)
	v.set_brake(false)
	v.set_drive(1.0, 0.0)
	await _frames(300)
	var speed := v.forward_speed()
	_note("5 s a fondo: %.1f km/h" % (speed * 3.6))
	check(speed * 3.6 > 22.0 and speed * 3.6 < BMP.max_speed_field_kmh + 2.0, "acelera como un vehículo de 14 t")
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	await _frames(180)
	check(absf(v.forward_speed()) < 0.1, "frena y queda quieto")
	await _close()


func _test_guns() -> void:
	var v: TrackedVehicle = await _open()
	v.aim_angles(90.0, 90.0)
	await _frames(180)
	check(absf(rad_to_deg(v.state.turret_yaw) - 90.0) < 0.5 and absf(rad_to_deg(v.state.gun_pitch) - 74.0) < 0.5, "la torreta gira y el cañón sube hasta 74°")
	v.aim_angles(0.0, -30.0)
	await _frames(200)
	check(absf(rad_to_deg(v.state.gun_pitch) + 5.0) < 0.5, "y baja hasta −5°")
	var gunner: VehicleGunner = _lab.gunners[v]
	var aim := v.global_position + Vector3(20.0, 0.5, -60.0)
	gunner.fire_at(aim)
	await _frames(150)
	check(v.gun.shots_fired == 4 and v.gun.belt_left == 336, "ráfaga corta de 4 a cadencia baja (%d)" % v.gun.shots_fired)
	v.gun.set_fire_mode(0)
	var from := v.gun.shots_fired
	var ticks := 0
	gunner.fire_at(aim)
	while v.gun.shots_fired == from and ticks < 200:
		await _frames(1)
		ticks += 1
	ticks = 0
	while v.gun.shots_fired < from + 10 and ticks < 200:
		await _frames(1)
		ticks += 1
	_note("cadencia alta: diez disparos en %.2f s" % (ticks / 60.0))
	check(ticks > 45 and ticks < 62, "a cadencia alta tira 600 por minuto")
	await _frames(200)
	var resting := 0
	for i in _lab.btr_cases.get_child_count():
		var body := _lab.btr_cases.get_child(i) as RigidBody3D
		if body != null and body.visible:
			var local := v.global_transform.affine_inverse() * body.global_position
			resting += 1 if absf(local.x) < 1.7 and absf(local.z) < 3.5 and local.y > 0.4 else 0
	check(resting == 0, "ninguna vaina queda sobre el vehículo (%d)" % resting)
	var order: Array[String] = []
	for k in 4:
		v.cycle_weapon()
		order.append(v.active_gun().definition.weapon_id)
	check(", ".join(order) == "2a42_30mm_ap, pkt_7_62, ag30_30mm, 2a42_30mm_he", "el botón pasa por las cuatro (%s)" % ", ".join(order))
	await _close()


func _test_grenades() -> void:
	for distance: float in [60.0, 160.0]:
		var v: TrackedVehicle = await _open(0.0, Vector3(45.0, 0.0, 90.0))
		v.select_gun(v.grenades)
		var gunner: VehicleGunner = _lab.gunners[v]
		var hits: Array[Vector3] = []
		_lab.projectiles.impacted.connect(func(point: Vector3, _n: Vector3, d: VehicleWeaponDefinition) -> void:
			if d.weapon_id == "ag30_30mm":
				hits.append(point))
		var spot := v.global_position + Vector3(12.0, 0.0, -distance)
		spot.y = _lab.ground_height(spot.x, spot.z)
		gunner.fire_at(spot)
		await _frames(300)
		var mean := Vector3.ZERO
		for p in hits:
			mean += p / hits.size()
		_note("granadas a %.0f m: %d tiros, %d caen, promedio a %.1f m del punto, elevación %.1f°" % [distance, v.grenades.shots_fired, hits.size(),
			GroundMath.flat(mean - spot).length(), rad_to_deg(v.grenades.mount_pitch)])
		check(v.grenades.shots_fired == 5 and hits.size() == 5, "ráfaga de cinco granadas (%d)" % hits.size())
		check(GroundMath.flat(mean - spot).length() < 4.0 + distance * 0.03, "caen alrededor del punto")
		check(v.gun.shots_fired == 0, "el cañón no tira")
		await _close()


func _test_missile() -> void:
	var v: TrackedVehicle = await _open(0.0, Vector3(45.0, 0.0, 90.0))
	var t := v.missile_launcher
	check(t != null and t.ready_count() == 4, "cuatro misiles listos")
	var target := _lab.spawn_vehicle(Vector3(45.0, 0.0, -40.0), 1.2, "BLANCO")
	await _frames(60)
	check(t.refusal_for(v.global_position + Vector3(0.0, 0.0, -30.0)).contains("cerca"), "a menos de 40 m no tira")
	_lab.gunners[v].fire_missile(target.global_position, target)
	var steps := 0
	while t.missile == null and steps < 400:
		await _frames(1)
		steps += 1
	var frame := t.tube_frame(0)
	_note("sale a los %.1f s, tubo en %s" % [steps / 60.0, v.global_transform.affine_inverse() * frame.origin])
	check(t.missile != null and t.ready_count() == 3, "sale uno y quedan tres")
	await _frames(2)
	var cap := v.model_root().find_child("TubeCap_1", true, false) as Node3D
	var other := v.model_root().find_child("TubeCap_2", true, false) as Node3D
	check(cap != null and not cap.visible and other.visible, "el tubo disparado queda sin tapa")
	steps = 0
	while t.missile != null and steps < 600:
		await _frames(1)
		steps += 1
	_note("vuela %.1f s: %s" % [steps / 60.0, t.projectiles.last_result.get("outcome_name", "?")])
	check(int(t.projectiles.last_result.get("outcome", -1)) == VehicleDamageModel.Outcome.PENETRATED, "le pega y lo perfora")
	await _close()


## JUG-296: como lo usa el jugador en el laboratorio: clic en el BMP, M y clic derecho sobre un Bradley de blanco.
func _test_missile_by_mouse() -> void:
	_lab = (load(LAB_SCENE) as PackedScene).instantiate() as VehicleLab
	_lab.with_sound = false
	tree.root.add_child(_lab)
	await _frames(60)
	var v: TrackedVehicle = null
	for each in _lab.vehicles:
		if each.definition == BMP:
			v = each
	_lab.spawn_target_bradley()
	var target := _lab.last_test_vehicle
	await _frames(60)
	var distance := v.global_position.distance_to(target.global_position)
	var t := v.missile_launcher
	var list: Array[TrackedVehicle] = [v]
	_lab.select_vehicles(list)
	_lab.set_process(false)
	var camera := _lab.active_camera()
	camera.look_at_from_position(Vector3(10.0, 70.0, 50.0), Vector3(10.0, 0.0, 0.0))
	# El Bradley del laboratorio está a 20 m: se niega y dice por qué.
	_lab.toggle_missile_aim()
	_lab._resolve({"kind": "missile", "screen": camera.unproject_position(_lab.vehicle.global_position + Vector3.UP)})
	check(_lab._last_order.contains("cerca") and _lab.find_child("OrderNote", true, false) != null, "a 20 m se niega y lo escribe sobre el blanco (%s)" % _lab._last_order)
	for shot in 4:
		target.damage_model.dev_restore()
		_lab.toggle_missile_aim()
		_lab._resolve({"kind": "missile", "screen": camera.unproject_position(target.global_position + Vector3.UP)})
		var steps := 0
		while (t.is_busy() or steps < 30) and steps < 600:
			await _frames(1)
			steps += 1
		_note("clic a %.0f m, misil %d: %s; %s" % [distance, shot + 1, _lab._last_order, t.projectiles.last_result.get("outcome_name", "?")])
		check(t.ready_count() == 3 - shot and int(t.projectiles.last_result.get("outcome", -1)) == VehicleDamageModel.Outcome.PENETRATED, "el misil %d sale y le pega" % (shot + 1))
	await _frames(60 * 20)
	check(t.ready_count() >= 1 and t.reserve <= 3, "vacío, recarga solo de la reserva (%s)" % t.status_text())
	await _close()


func _test_doors() -> void:
	var v: TrackedVehicle = await _open()
	var doors := v.ramp as VehicleSideDoors
	check(doors != null and not doors.are_lateral(), "tiene puertas traseras")
	var left := v.model_root().find_child("Door_L", true, false) as MeshInstance3D
	var right := v.model_root().find_child("Door_R", true, false) as MeshInstance3D
	var interior := v.model_root().find_child("Interior", true, false) as Node3D
	await _frames(2)
	check(not interior.visible, "cerradas, el interior no se dibuja")
	v.open_ramp()
	await _frames(120)
	check(doors.is_open() and interior.visible, "abren las dos")
	for each: MeshInstance3D in [left, right]:
		var center := v.global_transform.affine_inverse() * each.global_transform * each.mesh.get_aabb().get_center()
		_note("%s abierta: centro en %s" % [each.name, center])
		check(center.z > 3.45 and absf(center.x) > 0.95, "la hoja queda hacia atrás y afuera, sin tapar el hueco")
	v.set_drive(0.5, 0.0)
	await _frames(150)
	check(doors.is_closed(), "al andar se cierran solas")
	await _close()


func _test_dismount_and_embark() -> void:
	var v: TrackedVehicle = await _open()
	var men := _lab.man_vehicle(v, 10)
	await _frames(5)
	check(men.size() == 10 and v.crew.count() == 10 and men[0].faction_id == "B", "tres tripulantes y siete infantes del bando rojo")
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
				check(local.z > 3.5 and absf(local.x) < 1.4, "sale por atrás (%.1f; %.1f)" % [local.x, local.z])
	_note("desembarco: %.1f s, izquierda %d, derecha %d" % [steps / 60.0, sides[-1], sides[1]])
	check(sides[-1] >= 3 and sides[1] >= 3, "salen por las dos puertas")
	await _frames(60 * 8)
	check(v.ramp.is_closed(), "las puertas se cierran después")
	check(v.crew.embark() == 7, "vuelven a subir siete")
	steps = 0
	while v.crew.dismount_group.is_boarding() and steps < 60 * 40:
		await _frames(1)
		steps += 1
	_note("embarco: %.1f s" % (steps / 60.0))
	check(v.crew.count() == 10, "subieron todos (%d)" % v.crew.count())
	await _close()


func _test_armor() -> void:
	var v: TrackedVehicle = await _open()
	var rifle := ArmorPenetration.for_weapon("rifle_provisional")
	var heavy := ArmorPenetration.for_weapon("mg_12_7_provisional")
	var resolve := func(profile: ArmorPenetration, offset: Vector3, at: Vector3) -> Dictionary:
		var goal := v.global_transform * at
		var from := goal + offset
		var hit := v.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, goal, 1 << 7 | 1 << 9))
		return v.damage_model.resolve_ray_hit(hit, -offset.normalized(), profile, 80.0, "T") if not hit.is_empty() else {}
	var behind := Vector3(0.0, 0.0, 80.0)
	var door := Vector3(-0.5, 1.05, 2.0)
	var stopped: Dictionary = resolve.call(rifle, behind, door)
	check(String(stopped.get("region", "")) == "hull_door_left" and int(stopped["outcome"]) != VehicleDamageModel.Outcome.PENETRATED, "el fusil no perfora la puerta cerrada (%s)" % stopped.get("region", ""))
	var front: Dictionary = resolve.call(heavy, Vector3(0.0, 0.0, -80.0), Vector3(0.0, 1.9, 0.3))
	check(int(front.get("outcome", -1)) != VehicleDamageModel.Outcome.PENETRATED, "el 12,7 no perfora la torreta de frente (%s)" % front.get("region", ""))
	v.open_ramp()
	await _frames(110)
	var entered: Dictionary = resolve.call(rifle, behind, door)
	check(int(entered.get("outcome", -1)) == VehicleDamageModel.Outcome.PENETRATED, "por la puerta abierta entra la bala de fusil (%s)" % entered.get("region", ""))
	var plates: Array = v.damage_model.layout.external_parts.filter(func(p: VehicleDamageLayout.ExternalPart) -> bool: return p.kind == "plate")
	check(plates.size() == 8, "ocho faldones")
	# JUG-338: rejas en los costados y en cada puerta, y jaula antidrones en la torreta.
	var kit := v.armor_kit
	check(kit != null and kit.pieces.size() == 4, "lleva rejas y jaula antidrones")
	if kit != null:
		var on_doors := v.find_child("Door_L", true, false).is_ancestor_of(kit.linked["OpenDoorL"]) and v.find_child("Door_R", true, false).is_ancestor_of(kit.linked["OpenDoorR"])
		check(on_doors and v.turret_node.is_ancestor_of(kit.linked["OpenCage"]), "cada puerta mueve su reja y la jaula gira con la torreta")
		var cage := (kit.linked["OpenCage"] as MeshInstance3D).mesh
		kit.apply_blast(v.global_transform * Vector3(-2.0, 1.2, 0.0), 1.1)
		kit.flush()
		check(kit.bars_cut > 0 and (kit.linked["OpenCage"] as MeshInstance3D).mesh.get_faces().size() == cage.get_faces().size(), "un cohete al costado corta barras (%d) y no la jaula" % kit.bars_cut)
		kit.restore()
		# JUG-339: el cohete que toca la reja del costado detona ahí y el chorro llega más débil.
		var xf := v.global_transform
		var screen := VehicleArmorKit.screen_hit(xf * Vector3(-6.0, 1.2, 0.0), xf * Vector3(-1.0, 1.2, 0.0), 0.046)
		check(not screen.is_empty() and screen["kit"] == kit, "un cohete de costado toca la reja")
		if not screen.is_empty():
			var ray := PhysicsRayQueryParameters3D.new()
			ray.collision_mask = RocketProjectiles.HIT_MASK
			var rpg := ArmorPenetration.for_weapon("rpg7_pg7vl")
			var through := VehicleArmorKit.jet(v.get_world_3d().direct_space_state, ray, screen, xf.basis * Vector3.RIGHT, rpg, 60.0, "T")
			check(through.has("penetration_mm") and float(through["penetration_mm"]) < rpg.penetration_near_mm * 1.0, "el chorro pierde fuerza (%d de %d mm)" % [int(through.get("penetration_mm", 0)), int(rpg.penetration_near_mm)])
	for p: VehicleDamageLayout.ExternalPart in v.damage_model.layout.external_parts:
		check(int(v.part_visuals.triangle_counts.get(p.id, 0)) > 0, "%s tiene su parte de la malla (%d)" % [p.id, v.part_visuals.triangle_counts.get(p.id, 0)])
	await _close()

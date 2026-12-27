extends TestSuite

## JUG-293 (D562): neumáticos. Pinchar según calibre, compresor, desgaste, etapas por onda, altura y carga de cada rueda, marcha y
## velocidad, piezas que se sueltan, forma aplastada siempre abajo, cambio de a una y vainas lejos del vehículo (D561).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const BTR: VehicleDefinition = preload("res://content/definitions/vehicles/btr_82a.tres")
const LANE := Vector3(45.0, 0.0, 60.0)

var _lab: VehicleLab


func run() -> void:
	_test_meshes()
	await _test_puncture()
	await _test_bullets()
	await _test_blast()
	await _test_stages_drive()
	await _test_order()
	await _test_wear()
	await _test_all_rims()
	await _test_change()
	await _test_cases()


func _note(text: String) -> void:
	print("    ", text)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _open() -> TrackedVehicle:
	_lab = (load(LAB_SCENE) as PackedScene).instantiate() as VehicleLab
	_lab.manual_control = false
	_lab.with_sound = false
	tree.root.add_child(_lab)
	await _frames(3)
	var v := _lab.spawn_vehicle(LANE, 0.0, "BTR-N", BTR)
	await _frames(60)
	return v


func _close() -> void:
	_lab.queue_free()
	await _frames(3)


func _test_meshes() -> void:
	# Los dos sectores que se mezclan son los que rodean al suelo, para cualquier giro.
	var good := true
	for k in 40:
		var down := Vector3.DOWN.rotated(Vector3.RIGHT, k * 0.17)
		var blend := TireMeshes.sector_blend(down)
		var mixed := TireMeshes.sector_direction(int(blend.x)) * (1.0 - blend.z) + TireMeshes.sector_direction(int(blend.y)) * blend.z
		good = good and mixed.normalized().dot(down) > 0.999
	check(good, "la forma aplastada mira siempre al suelo")


func _test_puncture() -> void:
	var v: TrackedVehicle = await _open()
	var tires := v.tires
	check(tires != null and v.tire_visuals != null, "el BTR tiene neumáticos con dibujo propio")
	tires.puncture(0, 5.45)
	await _frames(300)
	check(tires.stage(0) == VehicleTires.Stage.OK and tires.tires[0].pressure > 0.99, "un agujero de 5,45 lo compensa el compresor")
	v.damage_model.dev_restore()
	for k in 6:
		tires.puncture(1, 7.62)
	await _frames(120)
	var half := tires.tires[1].pressure
	check(half < 0.95 and half > 0.6 and tires.stage(1) == VehicleTires.Stage.OK, "seis balas de fusil: pierde aire de a poco (%.2f a los 2 s)" % half)
	await _frames(60 * 9)
	check(tires.stage(1) == VehicleTires.Stage.FLAT, "y termina desinflado")
	check(v.damage_model.broken_wheels(0) == 1, "cuenta como rueda rota")
	var drop := tires.tires[1].drop
	_note("desinflado: baja %.3f m, carga %.0f N (sana %.0f N)" % [drop, v.state.wheel_force[1], v.state.wheel_force[5]])
	check(drop > 0.08 and drop < 0.21 and v.state.wheel_contact[1], "la goma se aplasta y la rueda sigue apoyada")
	check(v.state.wheel_force[1] < v.state.wheel_force[5] * 0.6, "carga menos: las vecinas la ayudan")
	await _close()


func _test_bullets() -> void:
	var v: TrackedVehicle = await _open()
	var space := v.get_world_3d().direct_space_state
	var center := v.global_transform * v.road_wheel_center(5)
	var rifle := ArmorPenetration.by_path("res://content/definitions/vehicles/armor/ammo_rifle_ball.tres")
	var cannon := ArmorPenetration.by_path("res://content/definitions/vehicles/armor/ammo_30_ap.tres")
	var shoot := func(offset: Vector3, profile: ArmorPenetration) -> Dictionary:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(center + offset + Vector3(30.0, 0.0, 0.0), center + offset, 1 << 7 | 1 << 9))
		return v.damage_model.resolve_ray_hit(hit, Vector3.LEFT, profile, 30.0, "PRUEBA") if not hit.is_empty() else {}
	var result: Dictionary = shoot.call(Vector3(0.0, 0.0, 0.0), rifle)
	check(String(result.get("external", "")) == "wheel_5" and v.tires.tires[5].holes == 0, "la bala de fusil en la llanta no pincha")
	shoot.call(Vector3(0.0, -0.45, 0.0), rifle)
	check(v.tires.tires[5].holes == 1, "en la goma, sí")
	shoot.call(Vector3(0.0, -0.45, 0.0), cannon)
	shoot.call(Vector3(0.0, -0.45, 0.0), cannon)
	check(v.tires.stage(5) >= VehicleTires.Stage.BURST, "dos de 30 mm la revientan (%s)" % v.tires.describe(5))
	v.tires.set_stage(5, VehicleTires.Stage.LOST)
	await _frames(5)
	result = shoot.call(Vector3(0.0, -0.45, 0.0), rifle)
	check(String(result.get("external", "")) != "wheel_5", "sin rueda no hay nada que tocar")
	await _close()


func _test_blast() -> void:
	var v: TrackedVehicle = await _open()
	var at := v.global_transform * v.road_wheel_center(0)
	var outside := at + Vector3(-0.75, -0.5, 0.0)
	_lab.blast_damage.apply_blast(outside, 0.12)
	check(v.tires.stage(0) == VehicleTires.Stage.BURST, "una granada pegada revienta la goma, no la arranca (%s)" % v.tires.describe(0))
	check(v.tires.stage(3) == VehicleTires.Stage.OK, "la del otro extremo sigue sana")
	_lab.blast_damage.apply_blast(outside, 7.0)
	await _frames(2)
	check(v.tires.stage(0) == VehicleTires.Stage.LOST, "un 152 al lado arranca la rueda")
	_note("tras el 152: izq. %s · der. %s" % [v.tires.side_text(0), v.tires.side_text(1)])
	var debris := TireDebris.of(v)
	check(debris.pieces.size() >= 2, "salen piezas (%d)" % debris.pieces.size())
	await _frames(60 * 15)
	check(debris.moving_count() == 0, "y quedan quietas")
	var inside := true
	for p in debris.pieces:
		_note("pieza de %.0f kg a %s" % [p.body.mass, p.body.global_position - at])
		inside = inside and p.body.global_position.y > -0.5 and p.body.global_position.distance_to(at) < 60.0
	check(inside, "sobre el suelo y cerca")
	await _close()


func _test_stages_drive() -> void:
	var speeds := PackedFloat32Array()
	var limits := PackedFloat32Array()
	for stage in [VehicleTires.Stage.OK, VehicleTires.Stage.FLAT, VehicleTires.Stage.BURST, VehicleTires.Stage.RIM, VehicleTires.Stage.LOST]:
		var v: TrackedVehicle = await _open()
		for i in [0, 1]:
			v.tires.set_stage(i, stage)
		await _frames(60)
		var roll := rad_to_deg(asin(v.global_transform.basis.x.y))
		var pitch := rad_to_deg(asin(-v.global_transform.basis.z.y))
		var start := v.global_position
		var yaw := v.global_rotation.y
		v.set_drive(1.0, 0.0)
		var shake := 0.0
		for k in 300:
			await _frames(1)
			if k > 120:
				shake = maxf(shake, absf(v.angular_velocity.x) + absf(v.angular_velocity.z))
		var turned := rad_to_deg(angle_difference(yaw, v.global_rotation.y))
		speeds.append(v.forward_speed() * 3.6)
		limits.append(v.top_speed())
		_note("dos izq. de adelante %s: rolido %.2f°, cabeceo %.2f°, %.1f km/h en 5 s, %.1f m, giró %.1f°, sacudida %.2f rad/s" % [VehicleTires.STAGE_TEXT[stage],
			roll, pitch, v.forward_speed() * 3.6, start.distance_to(v.global_position), turned, shake])
		if stage > VehicleTires.Stage.OK:
			check(roll > 0.3 and pitch < -0.2, "se inclina hacia la esquina rota")
			check(turned > 0.5 or stage == VehicleTires.Stage.LOST, "tira hacia la izquierda (%.1f°)" % turned)
			check(v.forward_speed() > 2.0, "sigue andando")
			check(v.global_transform.basis.y.y > 0.98 and shake < 1.2, "sin volcar ni saltar")
		await _close()
	check(limits[0] > limits[1] and limits[1] > limits[2] and limits[2] > limits[3] and limits[3] > limits[4], "cuanto peor, menos velocidad máxima")
	check(speeds[0] > speeds[2] and speeds[2] > speeds[3] and speeds[3] > speeds[4], "y se nota andando")


## Con dos ruedas del mismo lado en llanta y una reventada, el conductor corrige el tirón y llega adonde lo mandan.
func _test_order() -> void:
	var v: TrackedVehicle = await _open()
	v.tires.set_stage(0, VehicleTires.Stage.RIM)
	v.tires.set_stage(1, VehicleTires.Stage.BURST)
	v.tires.set_stage(2, VehicleTires.Stage.RIM)
	var driver: VehicleDriver = _lab.drivers[v]
	var target := v.global_position + Vector3(12.0, 0.0, -45.0)
	var done := [false]
	driver.arrived.connect(func(_p: Vector3) -> void: done[0] = true)
	driver.move_to(target)
	var took := 0
	while not done[0] and took < 60 * 35:
		await _frames(1)
		took += 1
	var miss := Vector2(v.global_position.x - target.x, v.global_position.z - target.z).length()
	check(done[0] and miss < 5.0, "con tres ruedas rotas llega a destino (%.1f s, a %.1f m)" % [took / 60.0, miss])
	await _close()


func _test_wear() -> void:
	var v: TrackedVehicle = await _open()
	for i in 4:
		v.tires.set_stage(i, VehicleTires.Stage.FLAT)
	var seen := {}
	v.tires.stage_changed.connect(func(_i: int, stage: int, _p: int, _v: Vector3) -> void: seen[stage] = true)
	# En vez de medio kilómetro, se gasta casi todo antes.
	for i in 4:
		v.tires.tires[i].rubber = v.tires.rubber_health * 0.08
	v.set_drive(0.6, 0.0)
	await _frames(60 * 7)
	check(seen.has(VehicleTires.Stage.BURST), "andando desinflado, la goma se rompe")
	for i in 4:
		v.tires.tires[i].rubber = minf(v.tires.tires[i].rubber, v.tires.rubber_health * 0.05)
	await _frames(60 * 4)
	check(seen.has(VehicleTires.Stage.RIM), "y después se sale: queda en llanta")
	check(not TireDebris.of(v).pieces.is_empty(), "dejando pedazos en el camino")
	await _close()


func _test_all_rims() -> void:
	var v: TrackedVehicle = await _open()
	for i in 8:
		v.tires.set_stage(i, VehicleTires.Stage.RIM)
	await _frames(120)
	_note("ocho en llanta: casco %.2f m más bajo, apoyan %d" % [v.rig.ground_offset - v.global_position.y, v.state.wheel_contact.count(true)])
	check(v.state.wheel_contact.count(true) == 8 and v.global_position.y < v.rig.ground_offset - 0.25, "sin ninguna goma apoya en las ocho llantas, más bajo")
	v.set_drive(1.0, 0.0)
	await _frames(300)
	check(v.forward_speed() * 3.6 > 5.0 and v.forward_speed() * 3.6 < 21.0, "anda despacio (%.1f km/h)" % (v.forward_speed() * 3.6))
	await _close()
	v = await _open()
	for i in 4:
		v.tires.set_stage(i, VehicleTires.Stage.LOST)
	await _frames(180)
	_note("cuatro izquierdas arrancadas: rolido %.1f°" % rad_to_deg(asin(v.global_transform.basis.x.y)))
	check(v.global_transform.basis.y.y > 0.85 and v.global_position.is_finite() and v.linear_velocity.length() < 0.5, "sin las cuatro de un lado queda echado y quieto")
	check(v.damage_model.start_track_repair().is_empty(), "echado, igual se le pueden cambiar las ruedas")
	var jump := 0.0
	for n in int(BTR.track_patch_seconds * 4.0 * 60.0) + 260:
		await _frames(1)
		jump = maxf(jump, v.linear_velocity.y)
	check(v.global_transform.basis.y.y > 0.999 and v.state.wheel_contact.count(true) == 8, "y se vuelve a parar en las ocho")
	check(jump < 1.0, "sin saltar (%.2f m/s)" % jump)
	await _close()


func _test_change() -> void:
	var v: TrackedVehicle = await _open()
	v.tires.set_stage(0, VehicleTires.Stage.RIM)
	v.tires.set_stage(1, VehicleTires.Stage.LOST)
	await _frames(60)
	check(v.damage_model.start_track_repair().is_empty(), "puede cambiar las ruedas")
	var top := 0.0
	for k in int(BTR.track_patch_seconds * 60.0) + 40:
		await _frames(1)
		top = maxf(top, absf(v.linear_velocity.y))
	check(v.tires.stage(1) == VehicleTires.Stage.OK and v.tires.stage(0) == VehicleTires.Stage.RIM, "primero cambia la peor")
	v.damage_model.cancel_repair("prueba")
	check(v.tires.stage(1) == VehicleTires.Stage.OK, "si se corta, la cambiada queda")
	check(v.damage_model.start_track_repair().is_empty(), "sigue con la otra")
	for k in int(BTR.track_patch_seconds * 60.0) + 150:
		await _frames(1)
		top = maxf(top, absf(v.linear_velocity.y))
	check(v.tires.damaged_count() == 0 and v.damage_model.broken_wheels(0) == 0, "quedan todas sanas")
	check(top < 0.6, "se levanta sin saltar (%.2f m/s)" % top)
	check(absf(v.state.wheel_compression[0] - v.state.wheel_compression[4]) < 0.02, "y vuelve a quedar derecho")
	await _close()


func _test_cases() -> void:
	var v: TrackedVehicle = await _open()
	v.set_trigger(true)
	for k in 200:
		await _frames(1)
		if v.gun.shots_fired >= 12:
			break
	v.set_trigger(false)
	await _frames(60 * 7)
	var cases := _lab.btr_cases
	var far := PackedFloat32Array()
	var points := cases.ground_transforms()
	for t in points:
		var local := v.global_transform.affine_inverse() * t.origin
		far.append(maxf(absf(local.x) - 1.45, 0.0))
	far.sort()
	_note("vainas: %d en el suelo, %d sobre el vehículo; del costado: mín. %.1f, media %.1f, máx. %.1f m" % [points.size(), cases.rider_count(),
		far[0] if not far.is_empty() else 0.0, far[far.size() / 2] if not far.is_empty() else 0.0, far[far.size() - 1] if not far.is_empty() else 0.0])
	check(cases.rider_count() <= 1 and points.size() >= 11, "las vainas no quedan sobre el vehículo")
	check(not far.is_empty() and far[far.size() / 2] > 3.0, "caen a varios metros del costado")
	await _close()

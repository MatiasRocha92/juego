extends TestSuite

## JUG-294 (D563): al explotar el vehículo las ruedas se arrancan (enteras o partidas), se doblan y revientan; el casco baja, las
## piezas quedan quietas en el suelo y reparar de laboratorio deja todo como antes. BTR-82A y Bradley.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const BTR: VehicleDefinition = preload("res://content/definitions/vehicles/btr_82a.tres")
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")

var _lab: VehicleLab


func run() -> void:
	_test_meshes()
	await _test_vehicle(BTR, "BTR")
	await _test_vehicle(BRADLEY, "Bradley")


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _test_meshes() -> void:
	var cylinder := CylinderMesh.new()
	var source := ArrayMesh.new()
	source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cylinder.get_mesh_arrays())
	var bent := TireMeshes.warped(source, 0)
	check(bent != source and bent.get_surface_count() == 1 and bent.get_aabb().size.is_finite() and TireMeshes.warped(source, 0) == bent,
		"la rueda doblada es otra malla y se arma una sola vez")
	var parts := TireMeshes.halves(source)
	var whole := source.surface_get_array_index_len(0)
	check(parts[0].surface_get_array_index_len(0) + parts[1].surface_get_array_index_len(0) == whole, "las dos mitades suman la rueda entera")


func _test_vehicle(definition: VehicleDefinition, title: String) -> void:
	_lab = (load(LAB_SCENE) as PackedScene).instantiate() as VehicleLab
	_lab.manual_control = false
	_lab.with_sound = false
	tree.root.add_child(_lab)
	await _frames(3)
	var v := _lab.spawn_vehicle(Vector3(45.0, 0.0, 60.0), 0.0, "RUINA", definition)
	await _frames(60)
	var before := v.global_position.y
	var nodes := v.wheel_nodes()
	var meshes: Array[Mesh] = []
	for n in nodes:
		meshes.append((n as MeshInstance3D).mesh)
	check(v.wheel_wreck == null, "%s: sin explotar, ruedas sanas" % title)
	var fx := v.damage_model.effects as VehicleDamageEffects
	fx.turret_toss_next = 0
	var turret_at := v.global_transform.affine_inverse() * v.turret_node.global_position
	check(v.damage_model.dev_explode(), "%s: explota" % title)
	var worst := 0.0
	for k in 60:
		await _frames(1)
		worst = maxf(worst, v.last_physics_usec / 1000.0)
	var wreck := v.wheel_wreck
	check(wreck != null, "%s: las ruedas reciben la explosión" % title)
	if wreck == null:
		_lab.queue_free()
		return
	var torn := 0
	var bent := 0
	for i in wreck.wheels.size():
		var w := wreck.wheels[i]
		if w.torn:
			torn += 1
			check(not v.state.wheel_contact[i] and (nodes[w.node] as MeshInstance3D).mesh == null, "%s: la rueda %d ya no está" % [title, i + 1])
		elif w.fate == VehicleWheelWreck.Fate.BENT:
			bent += 1
			check(nodes[w.node].global_transform.basis.x.normalized().dot(v.global_transform.basis.x.normalized()) < 0.995,
				"%s: la rueda %d quedó torcida" % [title, i + 1])
	var late := wreck.count(VehicleWheelWreck.Fate.LATE)
	print("    %s: %d arrancadas, %d dobladas, %d que estallan después; %d piezas; peor paso %.2f ms" % [title, torn, bent, late,
		TireDebris.of(v).pieces.size(), worst])
	check(torn >= 2 and bent >= 2, "%s: arranca y dobla ruedas" % title)
	if v.tires != null:
		check(late >= 1 and v.tires.count(0, VehicleTires.Stage.BURST) + v.tires.count(1, VehicleTires.Stage.BURST) == 8 - late,
			"%s: los demás neumáticos reventaron con la explosión" % title)
	else:
		check(v.is_track_broken(0) or v.is_track_broken(1), "%s: la oruga del lado roto se corta" % title)
	await _frames(60 * 18)
	check(wreck.is_done(), "%s: ya le pasó a todas" % title)
	if v.tires != null:
		check(v.tires.count(0, VehicleTires.Stage.BURST) + v.tires.count(1, VehicleTires.Stage.BURST) == 8, "%s: ninguna goma sana" % title)
	check(v.global_position.y < before - 0.02 and v.global_transform.basis.y.y > 0.85 and v.linear_velocity.length() < 0.2,
		"%s: el casco baja %.2f m y queda quieto" % [title, before - v.global_position.y])
	var turret_now := v.global_transform.affine_inverse() * fx.turret_flight(v).copy.global_position
	check(turret_now.distance_to(turret_at) < 0.75 and turret_now.y - turret_at.y < 0.3,
		"%s: la torreta que saltó baja con el casco (%.2f m sobre su aro)" % [title, turret_now.y - turret_at.y])
	var good := true
	for p in TireDebris.of(v).pieces:
		good = good and p.settled and p.body.global_position.y > -0.6 and p.body.global_position.distance_to(v.global_position) < 60.0
	check(good and not TireDebris.of(v).pieces.is_empty(), "%s: las piezas quedan quietas en el suelo" % title)
	v.damage_model.dev_restore()
	await _frames(90)
	var same := v.wheel_wreck == null and TireDebris.of(v).pieces.is_empty()
	for n in nodes.size():
		same = same and (nodes[n] as MeshInstance3D).mesh == meshes[n]
	print("    %s reparado: igual %s, piezas %d, altura %.3f, inclinación %.4f" % [title, same, TireDebris.of(v).pieces.size(), v.global_position.y - before, v.global_transform.basis.y.y])
	check(same and absf(v.global_position.y - before) < 0.03, "%s: reparar de laboratorio deja las ruedas como antes" % title)
	_lab.queue_free()
	await _frames(3)

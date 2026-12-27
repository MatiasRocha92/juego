extends TestSuite

## JUG-280 (D542): los blindados voltean árboles chicos, no los grandes, en la partida (MapLab con sus conexiones).
## - TP-01: la ruta cruza un monte de árboles chicos que cierra el mapa; el Bradley los voltea y llega.
## - TP-02: lo caído no tapa el paso y queda aplastado; suena el quiebre, la caída y el aplastado.
## - TP-03: un árbol grande lo frena y sigue en pie; la ruta lo rodea.
## - TP-04: un vehículo sin blindaje no voltea ninguno; un blindado quieto al lado, tampoco.
## - TP-06: a mano y derecho, desde varios lugares: ningún árbol chico lo traba (el terreno llenaba la consulta).
## - TP-05: guardar y reabrir deja lo mismo.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
const SMALL: Array[String] = ["tree", "tree_pine", "tree_pine_young"]
const BIG: Array[String] = ["tree_broad", "tree_pine_tall"]
const SAVE_PATH: String = "user://prueba_blindado_arboles.json"


func run() -> void:
	var map := MapData.create(128, "blindado_arboles")
	map.add_spawn("A", Vector3(-20, 0, 40), 180.0, 4)
	# Monte: dos filas de lado a lado; no hay por dónde rodearlo.
	var x := -63.0
	var i := 0
	while x <= 63.0:
		map.add_object(SMALL[i % SMALL.size()], Vector3(x, 0, -4.0 + (i % 2) * 3.5), 37.0 * i)
		x += 2.5
		i += 1
	for k in BIG.size():
		map.add_object(BIG[k], Vector3(20.0 + k * 20.0, 0, 30), 0.0)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var force := lab.vehicle_force
	var bradley := force.vehicles[0]
	var standing := _standing(lab)
	check(standing == i + BIG.size(), "TP: los árboles están en pie (%d)" % standing)

	# TP-04: quieto al lado.
	bradley.place_on_ground(lab.map.on_ground(Vector3(0, 0, 3.6)), 0.0)
	await h.wait_physics(60)
	check(_standing(lab) == standing, "TP-04: quieto al lado no voltea nada")

	# TP-01.
	bradley.place_on_ground(lab.map.on_ground(Vector3(0, 0, 20)), 0.0)
	await h.wait_physics(20)
	var goal := lab.map.on_ground(Vector3(0, 0, -25))
	force.order_move([bradley], goal)
	var lowest := INF
	for step in 1800:
		await tree.physics_frame
		if bradley.global_position.z < 6.0 and bradley.global_position.z > -12.0:
			lowest = minf(lowest, bradley.linear_velocity.length())
		if _flat(bradley.global_position, goal) < 3.5:
			break
	check(_flat(bradley.global_position, goal) < 4.5, "TP-01: cruzó el monte y llegó (a %.1f m; %s)" % [_flat(bradley.global_position, goal), force.drivers[bradley].status_name()])
	var felled := standing - _standing(lab)
	check(felled >= 1 and felled <= 8 and force.tree_pusher.pushed == felled, "TP-01: volteó solo los que tocó (%d)" % felled)
	check(lowest > 0.8, "TP-01: sin clavarse contra ninguno (lo más lento, %.1f m/s)" % lowest)

	# TP-02.
	for step in 900:
		await tree.physics_frame
		if step > 30 and lab.structures.is_settled():
			break
	var blocking := 0
	var pieces := 0
	for branch in lab.find_children("Branch", "MeshInstance3D", true, false):
		var body := branch.get_parent() as PhysicsBody3D
		pieces += 1
		blocking += 1 if body.collision_layer & StructureService.WORLD_LAYER else 0
	check(pieces == felled and blocking == 0, "TP-02: quedan caídos y ninguno tapa el paso (%d, %d tapan)" % [pieces, blocking])
	force.order_move([bradley], lab.map.on_ground(Vector3(0, 0, 18)))
	for step in 1800:
		await tree.physics_frame
		if _flat(bradley.global_position, Vector3(0, 0, 18)) < 3.5:
			break
	check(_flat(bradley.global_position, Vector3(0, 0, 18)) < 4.5, "TP-02: vuelve por encima de lo caído")
	check(force.tree_pusher.flattened >= 1, "TP-02: y lo aplasta (%d)" % force.tree_pusher.flattened)
	var played := lab.tree_sounds.played
	check(played.has(TreeSoundSources.TRUNK) and played.has(TreeSoundSources.FALL) and played.has(TreeSoundSources.CRUSH), "TP-02: suenan quiebre, caída y aplastado (%s)" % played)
	for key: String in [TreeSoundSources.BRANCH, TreeSoundSources.TRUNK, TreeSoundSources.FALL, TreeSoundSources.CRUSH]:
		var definition := lab.player_sound.source_definition(key)
		check(lab.player_sound.sources().get_source(key) != null and definition != null and definition.source_ids.has(key) and definition.variants.size() >= 3,
			"TP-02: %s está en el laboratorio de sonido y tiene grabaciones" % key)

	# TP-06.
	var stuck := 0
	var pushed_before := force.tree_pusher.pushed
	force.order_stop([bradley])
	force.drivers[bradley].set_physics_process(false)
	for lane: float in [-52.0, -33.3, -21.0, 13.0, 27.7, 46.0]:
		bradley.place_on_ground(lab.map.on_ground(Vector3(lane, 0, 11)), 0.0)
		for step in 420:
			bradley.set_drive(1.0, 0.0)
			await tree.physics_frame
			if bradley.global_position.z < -12.0:
				break
		stuck += 1 if bradley.global_position.z > -12.0 else 0
	bradley.set_drive(0.0, 0.0)
	force.drivers[bradley].set_physics_process(true)
	check(stuck == 0 and force.tree_pusher.pushed - pushed_before >= 6, "TP-06: derecho por seis lugares no se traba (%d trabados, %d volteados)" % [stuck, force.tree_pusher.pushed - pushed_before])

	# TP-03.
	for k in BIG.size():
		var foot := Vector3(20.0 + k * 20.0, 0, 30)
		var left := _standing(lab)
		force.order_stop([bradley])
		bradley.place_on_ground(lab.map.on_ground(foot + Vector3(0, 0, 14)), 0.0)
		await h.wait_physics(10)
		force.drivers[bradley].set_physics_process(false)
		for step in 420:
			bradley.set_drive(1.0, 0.0)
			await tree.physics_frame
		bradley.set_drive(0.0, 0.0)
		check(_standing(lab) == left and bradley.global_position.z > foot.z + 2.0, "TP-03: %s frena al Bradley (quedó a %.1f m) y sigue en pie" % [BIG[k], bradley.global_position.z - foot.z])
		force.drivers[bradley].set_physics_process(true)
	check(not force.navigation.segment_free(Vector3(20, 0, 44), Vector3(20, 0, 16)), "TP-03: la ruta no pasa por un árbol grande")

	# TP-04: sin blindaje.
	var soft := BRADLEY.duplicate() as VehicleDefinition
	soft.push_tree_radius = 0.0
	bradley.definition = soft
	force.navigation.invalidate_area(AABB(Vector3(-64, -5, -64), Vector3(128, 20, 128)))
	bradley.place_on_ground(lab.map.on_ground(Vector3(-40, 0, 12)), 0.0)
	await h.wait_physics(10)
	force.drivers[bradley].set_physics_process(false)
	var left_soft := _standing(lab)
	for step in 360:
		bradley.set_drive(1.0, 0.0)
		await tree.physics_frame
	bradley.set_drive(0.0, 0.0)
	check(_standing(lab) == left_soft and bradley.global_position.z > -2.0, "TP-04: sin blindaje no voltea árboles (z %.1f)" % bradley.global_position.z)
	bradley.definition = BRADLEY

	# TP-05.
	for step in 900:
		await tree.physics_frame
		if step > 30 and lab.structures.is_settled():
			break
	var kept := _standing(lab)
	var down := lab.find_children("Branch", "MeshInstance3D", true, false).size()
	MapLab.map_path = SAVE_PATH
	lab.save_field_to_map()
	MapLab.map_path = ""
	await h.close_lab()
	MapLab.pending_map = MapData.load_file(SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	lab = await h.open() as MapLab
	await h.wait_physics(30)
	var blocks := 0
	var back := lab.find_children("Branch", "MeshInstance3D", true, false)
	for branch in back:
		blocks += 1 if (branch.get_parent() as PhysicsBody3D).collision_layer & StructureService.WORLD_LAYER else 0
	check(_standing(lab) == kept and back.size() == down and blocks == 0, "TP-05: al reabrir, %d en pie (%d) y %d caídos (%d), %d tapan" % [_standing(lab), kept, back.size(), down, blocks])
	await h.close_lab()
	h.dispose()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _standing(lab: MapLab) -> int:
	var count := 0
	for node in lab.get_tree().get_nodes_in_group(VegetationBlast.GROUP):
		var body := node.get_parent() as StaticBody3D
		if body != null and lab.is_ancestor_of(body) and node.name == "Tree" and not body.is_queued_for_deletion():
			count += 1
	return count

extends SceneTree

## JUG-275: árboles y pasto en la partida: de cerca, a la altura de un RTS y de lejos, con el costo de placa.
## Uso (con ventana): --resolution 1280x720 --script res://tools/capture_vegetation.gd -- <carpeta> [medir]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const KINDS: Array[String] = ["tree", "tree_broad", "tree_pine_tall", "tree_pine", "tree_pine_young"]
var _out: String
var _camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	if args.has("modelos") or args.has("quiebre"):
		await _models(args.has("quiebre"))
		quit()
		return
	var map := MapLab.explosion_lab_map()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in KINDS.size():
		map.add_object(KINDS[i], Vector3(14 + i * 9, 0, 10), 40.0 * i)
	# Bosque al fondo.
	for i in 260:
		var p := Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-62, -30))
		map.add_object(KINDS[[0, 0, 1, 2, 3, 3, 4, 4][i % 8]], p, rng.randf_range(0, 360), {"scale": rng.randf_range(0.8, 1.2)})
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	_camera = Camera3D.new()
	_camera.fov = 55.0
	lab.add_child(_camera)
	_camera.make_current()
	await _save("fila", Vector3(31, 3.5, 37), Vector3(31, 5, 10))
	await _save("cerca", Vector3(17, 2.0, 19), Vector3(15, 4.6, 10))
	await _save("pino", Vector3(38, 2.2, 18.5), Vector3(38, 4.5, 10))
	await _save("rts", Vector3(20, 26, 40), Vector3(20, 0, 4))
	await _save("bosque", Vector3(0, 30, 12), Vector3(0, 0, -40))
	await _save("pasto", Vector3(8, 1.6, 22), Vector3(12, 0.2, 16))
	if args.has("onda"):
		await _blast(lab)
	if args.has("medir"):
		await _measure(lab)
	quit()


## Todas las variantes sobre un piso liso, y los troncos de cerca (sin la partida: rápido).
func _models(breaking: bool) -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	floor_mesh.mesh = plane
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.17, 0.19, 0.09)
	floor_mesh.material_override = ground
	world.add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = ProceduralSkyMaterial.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	_camera = Camera3D.new()
	_camera.fov = 45.0
	world.add_child(_camera)
	_camera.make_current()
	if breaking:
		await _breaking(world)
		return
	var z := 0.0
	for id in KINDS:
		var step: float = {"tree": 6.5, "tree_broad": 12.0}.get(id, 5.5)
		var count := TreeModels.variants(id)
		for n in count:
			var tree := TreeModels.bare(id, n)
			var rng := RandomNumberGenerator.new()
			rng.seed = n * 31 + 5
			TreeModels.set_tone(tree, TreeModels.tone_of(id, rng), rng.randf_range(0.8, 1.2))
			tree.position = Vector3((n - (count - 1) * 0.5) * step, 0, z)
			world.add_child(tree)
		var tall := TreeModels.height_of(id)
		var wide := count * step
		await _save("filas_" + id, Vector3(0, tall * 0.35, z + maxf(tall, wide * 0.52) * 1.25), Vector3(0, tall * 0.5, z))
		var first := Vector3((-(count - 1) * 0.5) * step, 0, z)
		await _save("tronco_" + id, first + Vector3(1.2, 1.7, 3.6 if id != "tree_broad" else 5.5), first + Vector3(0, 1.5, 0))
		z -= 300.0
		floor_mesh.position.z = z
		sun.position.z = z


## Un tronco partido, ramas grandes caídas y chicas colgando, con la física de la partida.
func _breaking(world: Node3D) -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world, func(_p: Vector3) -> float: return 0.0)
	var leaves := LeafFall.new()
	leaves.ground = func(_p: Vector3) -> float: return 0.0
	world.add_child(leaves)
	var breaker := TreeBreaker.new()
	world.add_child(breaker)
	breaker.setup(service, leaves)
	var map := MapData.create(128, "quiebre")
	var ids: Array[String] = ["tree", "tree_broad", "tree_pine_tall", "tree"]
	for i in ids.size():
		var at := Vector3([-14, 0, 14, 23][i], 0, 0)
		var body := MapObjectBuilder.add(world, map, map.add_object(ids[i], at, 0.0), true) as StaticBody3D
		await physics_frame
		# El primero y el pino, partidos por el tronco; los otros pierden ramas.
		breaker.blast(body, at + [Vector3(1.6, 0.3, 1), Vector3(-5, 0.3, 4), Vector3(1.5, 0.3, 0.5), Vector3(4.5, 0.3, 2)][i], 6.6)
	await _save("quiebre_1", Vector3(4, 5, 27), Vector3(4, 4, 0))
	for i in 420:
		await physics_frame
	print("[VEGETACION] troncos %d, ramas %d, en el aire %d, quietas %d" % [breaker.broken_trunks, breaker.broken_branches, service.active_debris(), service.rubble_count()])
	await _save("quiebre_2", Vector3(4, 5, 27), Vector3(4, 4, 0))
	await _save("tocon", Vector3(-12.6, 1.7, 2.6), Vector3(-14, 0.7, 0))
	await _save("tocon_pino", Vector3(15.5, 1.6, 2.4), Vector3(14, 0.8, 0))
	await _save("colgando", Vector3(1, 3, 11), Vector3(0, 5, 0))
	await _save("manojo", Vector3(-3, 3.5, 6), Vector3(-2, 4.6, 0))
	var broad := world.find_children("Tree", "MeshInstance3D", true, false)[1] as MeshInstance3D
	var loss := VegetationBlast.loss_of(broad)
	VegetationBlast.set_loss(broad, 1.0)
	await _save("manojo_sin_hojas", Vector3(-3, 3.5, 6), Vector3(-2, 4.6, 0))
	VegetationBlast.set_loss(broad, loss)
	await _save("caida", Vector3(-15, 2.2, 7), Vector3(-17, 0.6, 0))


## Un 155 al lado de los árboles, cuadro por cuadro.
func _blast(lab: MapLab) -> void:
	var shell: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_artillery_155.tres")
	_camera.look_at_from_position(Vector3(27, 5, 34), Vector3(27, 4, 8))
	var clock := Time.get_ticks_usec()
	lab.explosions.detonate(shell, lab.map.on_ground(Vector3(17, 0, 9)))
	var again := Time.get_ticks_usec()
	lab.vegetation.add_blast(lab.map.on_ground(Vector3(200, 0, 200)), 6.6)
	print("[VEGETACION] buscar árboles %.2f ms" % ((Time.get_ticks_usec() - again) / 1000.0))
	print("[VEGETACION] por soltar %d" % lab.vegetation.pending())
	print("[VEGETACION] troncos %d, ramas %d, cuerpos %d" % [lab.tree_breaker.broken_trunks, lab.tree_breaker.broken_branches, lab.structures.active_debris()])
	print("[VEGETACION] explosión %.1f ms, hojas %d" % [(Time.get_ticks_usec() - clock) / 1000.0, lab.leaf_fall.dropped])
	var at := 0.0
	for stop: float in [0.3, 0.9, 1.6, 3.0, 9.0]:
		while at < stop:
			await process_frame
			at += root.get_process_delta_time()
		root.get_texture().get_image().save_png("%s/onda_%.2f.png" % [_out, stop])
	await _save("suelo", Vector3(24, 2.2, 21), Vector3(22, 0, 14))


func _measure(lab: MapLab) -> void:
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var trees: Array[Node] = lab.find_children("Tree", "MeshInstance3D", true, false)
	var grass: Array[Node] = lab.find_children("Grass_*", "MultiMeshInstance3D", true, false)
	for view: Array in [["bosque", Vector3(0, 30, 12), Vector3(0, 0, -40)], ["rts", Vector3(20, 26, 40), Vector3(20, 0, 4)], ["pasto", Vector3(8, 1.6, 22), Vector3(12, 0.2, 16)]]:
		_camera.look_at_from_position(view[1], view[2])
		var best := {}
		for turn in 9:
			var mode: String = ["nada", "arboles", "todo"][turn % 3]
			for node in trees:
				(node as Node3D).visible = mode != "nada"
			for node in grass:
				(node as Node3D).visible = mode == "todo"
			for i in 30:
				await process_frame
				if i > 8:
					best[mode] = minf(best.get(mode, INF), RenderingServer.viewport_get_measured_render_time_gpu(rid))
		print("[VEGETACION] %s: sin nada %.2f ms, con árboles %.2f ms, con pasto %.2f ms, triángulos %d" % [view[0], best["nada"], best["arboles"], best["todo"],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


func _save(label: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for i in 25:
		await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, label])

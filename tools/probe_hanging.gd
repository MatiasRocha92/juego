extends SceneTree

## JUG-113: tras bombardear las casas del laboratorio de destrucción, busca paredes «colgadas»: en pie, sin
## suelo y sin nada debajo que las sostenga (ninguna unión sana con una pieza más baja), y dice de qué
## cuelgan (techo, forjado, otra pared de lado) y cuánto pesan. Con [captura] guarda imágenes de la más
## pesada, o de la casa más dañada si no hay ninguna (necesita ventana).
## Uso: Godot --headless --path . --script res://tools/probe_hanging.gd -- [disparos] [semilla] [carpeta de capturas]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shots := int(args[0]) if args.size() > 0 else 16
	seed(int(args[1]) if args.size() > 1 else 7)
	var out_dir := args[2] if args.size() > 2 else ""
	MapLab.pending_map = MapLab.destruction_lab_map()
	MapLab.pending_structures = MapLab.destruction_lab_houses()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	var service := lab.structures
	var kinds: Array[ExplosiveDefinition] = [ARTILLERY, MORTAR_120]
	for shot in shots:
		var structure := service.structures[shot % service.structures.size()]
		var box := AABB()
		for i in structure.graph.element_count():
			box = structure.graph.world_box(i) if i == 0 else box.merge(structure.graph.world_box(i))
		# A la planta baja, por fuera de una fachada: cortan las paredes por debajo.
		var local := Vector3(randf_range(box.position.x, box.end.x), randf_range(0.5, 2.0), box.end.z + 0.5 if randf() < 0.5 else box.position.z - 0.5)
		lab.explosions.detonate(kinds[shot % kinds.size()], structure.global_transform * local)
		for f in 40:
			await physics_frame
	for f in 1800:
		await physics_frame
		if service.is_settled():
			break
	var worst: Array = []
	var total := 0
	for structure in service.structures:
		var graph := structure.graph
		for i in graph.element_count():
			if graph.alive[i] == 0 or graph.grounded[i] == 1 or graph.kinds[i] != StructureGraph.Kind.WALL:
				continue
			var below := false
			var holders: Array[String] = []
			for link in graph.links_of(i):
				if graph.link_broken[link] == 1:
					continue
				var o := graph.other(link, i)
				if graph.alive[o] == 0:
					continue
				if graph.link_axis[link] == 1 and graph.centers[o].y < graph.centers[i].y:
					below = true
					break
				holders.append("%s %s" % [StructureGraph.Kind.keys()[graph.kinds[o]], "encima" if graph.link_axis[link] == 1 else "de lado"])
			if below:
				continue
			total += 1
			var world := structure.global_transform * graph.world_box(i)
			print("[HANG] %s %s: %.0f kg, de %.1f a %.1f m, cuelga de %s" % [structure.structure_id, graph.names[i], graph.masses[i],
				world.position.y, world.end.y, holders])
			worst.append([graph.masses[i], world])
	print("[HANG] paredes colgadas: %d" % total)
	if worst.is_empty():
		# Sin colgadas: la casa más dañada.
		var damaged: DestructibleStructure = null
		for structure in service.structures:
			if damaged == null or float(structure.graph.alive_count()) / structure.graph.element_count() 					< float(damaged.graph.alive_count()) / damaged.graph.element_count():
				damaged = structure
		var box := AABB()
		for i in damaged.graph.element_count():
			box = damaged.graph.world_box(i) if i == 0 else box.merge(damaged.graph.world_box(i))
		worst.append([0.0, damaged.global_transform * box])
	if not out_dir.is_empty():
		worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var camera := Camera3D.new()
		lab.add_child(camera)
		camera.make_current()
		var focus: Vector3 = (worst[0][1] as AABB).get_center()
		for k in 2:
			camera.look_at_from_position(focus + Vector3(-9 + 18 * k, 4, 13), focus)
			for f in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out_dir.path_join("hanging_%d.png" % k))
	quit()

extends SceneTree

## JUG-271: pisadas en el barro. Abre el laboratorio de explosiones, hace cruzar a los soldados el barro (centro −30, 4) con
## la cámara encima y saca fotos sin la interfaz. Uso (con ventana):
##   Godot --resolution 1280x720 --path . --script res://tools/capture_footprints.gd -- <carpeta> [etiqueta]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var label: String = args[1] if args.size() > 1 else "p"
	DirAccess.make_dir_recursive_absolute(out)
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(lab.map.on_ground(Vector3(-30, 0, 4)) + Vector3(0, 9, 12), lab.map.on_ground(Vector3(-30, 0, 4)))
	var ids: Array[String] = []
	for soldier in lab.registry.soldiers():
		if soldier.faction_id == "A" and not soldier.is_aboard():
			soldier.global_position = lab.map.on_ground(Vector3(-39, 0, 2.0 + 1.3 * ids.size()))
			ids.append(soldier.entity_id)
	for i in 30:
		await physics_frame
	for target: Vector3 in [Vector3(-22, 0, 4), Vector3(-30, 0, 5)]:
		lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, "A", ids, lab.map.on_ground(target), ""))
		for i in 480:
			await physics_frame
	var prints := lab.footprints
	print("[PISADAS] %d soldados, %d pisadas, %d por el pie, %.1f µs por cuadro" % [ids.size(), prints.placed, prints.placed_by_feet, float(prints.usec) / 990.0])
	var list := prints.near(Vector3(-30, 0, 4), 7.0)
	var mid := lab.map.on_ground(Vector3(-32, 0, 4))
	if not list.is_empty():
		var at: Vector2 = list[list.size() / 3]["at"]
		mid = lab.map.on_ground(Vector3(at.x, 0, at.y))
	var views := {
		"detalle": [mid + Vector3(0.4, 1.5, 0.9), mid],
		"cerca": [mid + Vector3(-3, 1.7, 2.2), mid + Vector3(0.5, 0, 0)],
		"media": [mid + Vector3(-5, 6, 7), mid + Vector3(2, 0, 0)],
		"tactica": [mid + Vector3(-12, 16, 14), mid + Vector3(2, 0, 0)],
	}
	for view: String in views:
		camera.look_at_from_position(views[view][0], views[view][1])
		for i in 15:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [label, view]))
	quit()

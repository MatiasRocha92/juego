extends SceneTree

## WB-1 (JUG-094): capturas del creador de mapas y de la partida en el mapa creado.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/capture_map_editor.gd -- <carpeta> [tamaño]
## Guarda editor.png (colinas, una hondonada y dos apariciones) y play.png (la partida en ese mapa),
## e imprime cuánto tarda en abrirse la partida (horneado de navegación incluido).

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var size := int(args[1]) if args.size() > 1 else 128
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	editor.new_map(size, "captura_wb1")
	editor.radius = 14.0
	_stroke(editor, MapEditor.Tool.RAISE, [Vector3(-15, 0, -10), Vector3(-5, 0, -14), Vector3(5, 0, -12)], 1.2)
	editor.radius = 8.0
	_stroke(editor, MapEditor.Tool.RAISE, [Vector3(25, 0, 10)], 2.0)
	editor.radius = 10.0
	_stroke(editor, MapEditor.Tool.LOWER, [Vector3(-20, 0, 18), Vector3(-10, 0, 22)], 0.8)
	editor.radius = 12.0
	_stroke(editor, MapEditor.Tool.SMOOTH, [Vector3(-10, 0, -12), Vector3(0, 0, -12)], 1.0)
	# WB-4: un camino de escombros de sur a norte, barro junto a la hondonada y hormigón roto.
	editor.radius = 3.0
	editor.ground_texture = "rubble"
	_stroke(editor, MapEditor.Tool.PAINT_GROUND, [Vector3(2, 0, 40), Vector3(2, 0, 25), Vector3(1, 0, 10), Vector3(-1, 0, -5),
		Vector3(-2, 0, -25), Vector3(-2, 0, -40)], 3.0)
	editor.radius = 9.0
	editor.ground_texture = "brown_mud"
	_stroke(editor, MapEditor.Tool.PAINT_GROUND, [Vector3(-18, 0, 20), Vector3(-12, 0, 22)], 2.0)
	editor.radius = 5.0
	editor.ground_texture = "concrete_debris"
	_stroke(editor, MapEditor.Tool.PAINT_GROUND, [Vector3(14, 0, 2)], 3.0)
	# WB-4: pasto alto al este del camino y junto a los árboles.
	editor.radius = 7.0
	_stroke(editor, MapEditor.Tool.PAINT_GRASS, [Vector3(16, 0, 22), Vector3(24, 0, 12), Vector3(18, 0, -10), Vector3(-16, 0, -6)], 2.0)
	# WB-2: una línea de sacos, un muro bajo y otro alto, cajas, un bloque y árboles.
	editor.place_object(Vector3(-6, 0, 12), "sandbags", 0.0)
	editor.place_object(Vector3(-1.5, 0, 12), "sandbags_short", 0.0)
	editor.place_object(Vector3(4, 0, 11), "low_wall", 15.0)
	editor.place_object(Vector3(12, 0, 4), "concrete_wall", 90.0)
	editor.place_object(Vector3(9, 0, 13), "crate", 20.0)
	editor.place_object(Vector3(10.5, 0, 14.5), "crate", 0.0)
	editor.place_object(Vector3(-14, 0, 6), "concrete_block", 0.0)
	for tree_point: Vector3 in [Vector3(-22, 0, 0), Vector3(-25, 0, 5), Vector3(-19, 0, 8), Vector3(18, 0, -14), Vector3(22, 0, -10)]:
		editor.place_object(tree_point, "tree", 0.0)
	# WB-3: una casa de ladrillo con la fachada este de hormigón y suelo de hormigón.
	editor.house_seed = 7
	editor.wall_texture = "wall_bricks_plaster"
	editor.floor_texture = "concrete_wall_003"
	var house := editor.place_object(Vector3(-2, 0, -14), MapObjectCatalog.HOUSE_ID, 0.0)
	editor.paint_wall(house.object_id, "L0E", "concrete_layers")
	editor.select_object_at(Vector3(4, 0, 11))
	editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
	editor.place_spawn("A", Vector3(0, 0, 20))
	editor.place_spawn("B", Vector3(10, 0, -26))
	editor.camera.center_on(Vector3(0, 0, 0))
	editor.camera.distance = 70.0
	for i in 5:
		await process_frame
	for marker in editor.get_node("SpawnMarkers").get_children():
		var m := marker as Node3D
		print("[CAPTURE] marcador %s en %s, pantalla %s, cámara %s" % [m.name, m.global_position,
			editor.camera.camera.unproject_position(m.global_position), editor.camera.camera.global_position])
	await _save("editor.png")
	editor.save_map("captura_wb1")
	var started := Time.get_ticks_msec()
	MapLab.map_path = MapData.path_for("captura_wb1")
	editor.queue_free()
	var lab: Lab = PLAY_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	print("[CAPTURE] partida lista en %d ms (mapa de %d m)" % [Time.get_ticks_msec() - started, size])
	lab.tactical_camera.center_on(Vector3(0, 0, 20))
	lab.tactical_camera.distance = 45.0
	for i in 30:
		await physics_frame
	await _save("play.png")
	# La casa de cerca, desde el sureste.
	lab.tactical_camera.center_on(Vector3(-2, 0, -14))
	lab.tactical_camera.distance = 22.0
	lab.tactical_camera.rotate_yaw(-35.0)
	for i in 10:
		await physics_frame
	await _save("play_house.png")
	quit()


func _stroke(editor: MapEditor, tool: MapEditor.Tool, points: Array, seconds: float) -> void:
	editor.select_tool(tool)
	editor.begin_paint(points[0])
	# Como el ratón al arrastrar: de un punto al siguiente en pasos de 0,5 m (y 30 pasos en cada uno).
	var steps := 30
	var previous: Vector3 = points[0]
	for point: Vector3 in points:
		var length := previous.distance_to(point)
		for j in ceili(length / 0.5):
			editor.paint(previous.lerp(point, (j + 1) * 0.5 / length), seconds / steps)
		for i in steps:
			editor.paint(point, seconds / steps)
		previous = point
	editor.end_paint()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

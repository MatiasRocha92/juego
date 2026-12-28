extends SceneTree

## JUG-308: bodegas en el creador: puestas en llano y en una ladera, y el fantasma al colocar otra.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_cellar_editor.gd -- <carpeta>
const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	var map := MapData.create(64, "captura_bodega_creador")
	for ix in map.side():
		for iz in map.side():
			var x := ix - 32.0
			map.set_height(ix, iz, clampf(x - 6.0, 0.0, 12.0) * 0.22)
	editor.open_map(map)
	editor.place_object(Vector3(-14, 0, 0), "cellar", 0.0)
	editor.place_object(Vector3(13, 0, 0), "cellar", 0.0)
	editor.place_object(Vector3(13, 0, 14), "cellar", 90.0)
	editor.place_object(Vector3(13, 0, -14), "cellar", -90.0)
	editor.select_tool(MapEditor.Tool.PLACE_OBJECT)
	editor.object_definition_id = "cellar"
	for i in 5:
		await process_frame
	editor.set_process(false)
	editor._update_ghost(Vector3(-6, 0, 0))
	for node in root.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 45.0
	root.add_child(camera)
	for shot: Array in [["creador", Vector3(-10, 5, -13), Vector3(-10, 0.5, 0)], ["de_lado", Vector3(9, 6, -11), Vector3(13, 1.5, 1)],
			["mira_abajo", Vector3(2, 6, 9), Vector3(12, 1.8, 14)], ["mira_arriba", Vector3(24, 7, -21), Vector3(14, 1.5, -14)],
			["mira_arriba_atras", Vector3(3, 4.5, -20), Vector3(12, 1.0, -14)]]:
		camera.look_at_from_position(shot[1], shot[2])
		camera.make_current()
		for i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(shot[0] + ".png"))
	quit()

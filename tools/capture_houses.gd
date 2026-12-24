extends SceneTree

## JUG-100 (D288): capturas de las casas rurales ucranianas del creador de mapas.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/capture_houses.gd -- <carpeta> [semilla inicial]
## Pone una calle de cinco casas (semillas seguidas) con las fachadas hacia la calle y guarda:
## - houses_street.png: la calle desde una esquina, a la altura de un tejado;
## - houses_close.png: la segunda casa de cerca;
## - houses_plan.png: la tercera desde arriba, elegida (sin techo: se ve la planta);
## e imprime el trazado de cada casa.

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLOT_WIDTH: float = 24.0
const HOUSES: int = 5

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var first_seed := int(args[1]) if args.size() > 1 else 1
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	editor.new_map(128, "captura_casas")
	var items: Array[MapData.MapObject] = []
	for i in HOUSES:
		editor.house_seed = first_seed + i
		# Calle a lo largo de x en z = 0; las casas al norte con la fachada (−z local) a la calle.
		var item := editor.place_object(Vector3((i - (HOUSES - 1) * 0.5) * PLOT_WIDTH, 0, 9.0), MapObjectCatalog.HOUSE_ID, 0.0)
		items.append(item)
		# Parcela: valla a la calle con un hueco de entrada, y detrás cobertizo, cocina de verano y pozo.
		var x := item.x
		var fence: String = ["fence_boards", "fence_sheet", "fence_boards_green", "fence_brick", "fence_boards"][i % 5]
		for offset in [-10.5, -7.5, -4.5, 1.5, 4.5, 7.5, 10.5]:
			editor.place_object(Vector3(x + offset, 0, 1.2), fence, 0.0)
		editor.place_object(Vector3(x - 6.0, 0, 21.0), "shed", 0.0)
		editor.place_object(Vector3(x + 6.5, 0, 20.0), "summer_kitchen", 90.0)
		editor.place_object(Vector3(x - 8.5, 0, 15.5), "well", 0.0)
		if i % 2 == 0:
			editor.place_object(Vector3(x + 1.0, 0, 24.0), "cellar", 0.0)
		editor.place_object(Vector3(x + 9.5, 0, 4.0), "tree", 0.0)
		print("[CASAS] %s: %s" % [item.object_id, MapObjectBuilder.layout_of(item).describe()])
	editor.select_tool(MapEditor.Tool.SELECT)
	editor.select_object_at(Vector3(0, 0, -40))
	var camera := Camera3D.new()
	camera.fov = 55.0
	editor.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(-62, 14, -16), Vector3(-10, 1, 8))
	await _save("houses_street.png")
	var second := Vector3(items[1].x, 0, items[1].z)
	camera.look_at_from_position(second + Vector3(-9, 4.5, -12), second + Vector3(0, 1.5, 0))
	await _save("houses_close.png")
	camera.look_at_from_position(second + Vector3(10, 3.5, 10), second + Vector3(0, 1.5, 0))
	await _save("houses_back.png")
	editor.select_object_at(Vector3(items[2].x, 0, items[2].z))
	var third := Vector3(items[2].x, 0, items[2].z)
	camera.look_at_from_position(third + Vector3(0, 22, -6), third)
	await _save("houses_plan.png")
	quit()


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

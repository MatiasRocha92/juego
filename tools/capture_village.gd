extends SceneTree

## JUG-101: capturas de un pueblo hecho con el creador de mapas: casas de una y dos plantas,
## dañadas y en ruinas, vallas trazadas en línea, bodegas y anexos.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/capture_village.gd -- <carpeta> [semilla inicial]
## Guarda village_street.png (la calle), village_two_storey.png (casa de dos plantas),
## village_ruined.png y village_ruined_plan.png (en ruinas, de cerca y desde arriba sin techo),
## village_damaged.png, village_cellar.png y village_cellar_inside.png (la bodega abierta: sin la
## caseta ni la tierra de encima). JUG-102: village_terrain.png, la primera casa con un montículo
## contra su pared este y un hoyo junto a la oeste (la casa no se mueve).

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLOT_WIDTH: float = 26.0
## Plantas y estado de cada casa de la calle.
const HOUSES: Array[Dictionary] = [
	{"floors": 1, "damage": ""}, {"floors": 2, "damage": ""}, {"floors": 1, "damage": "damaged"},
	{"floors": 1, "damage": "ruined"}, {"floors": 2, "damage": "ruined"}, {"floors": 2, "damage": "damaged"},
]
const FENCES: Array[String] = ["fence_boards", "fence_sheet", "fence_boards_green", "fence_brick", "fence_boards", "fence_sheet"]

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
	editor.new_map(256, "captura_pueblo")
	var items: Array[MapData.MapObject] = []
	var cellars: Array[MapData.MapObject] = []
	for i in HOUSES.size():
		var x := (i - (HOUSES.size() - 1) * 0.5) * PLOT_WIDTH
		editor.house_seed = first_seed + i
		editor.house_floors = HOUSES[i]["floors"]
		editor.house_damage = HOUSES[i]["damage"]
		var item := editor.place_object(Vector3(x, 0, 10.0), MapObjectCatalog.HOUSE_ID, 0.0)
		items.append(item)
		print("[PUEBLO] %s (%s): %s" % [item.object_id, HOUSES[i]["damage"], MapObjectBuilder.layout_of(item).describe()])
		# Valla a la calle en dos tramos (hueco de entrada) y el lindero de un lado, trazadas en línea.
		editor.fence_definition_id = FENCES[i]
		editor.place_fence_line(Vector3(x - 12.5, 0, 1.5), Vector3(x - 2.0, 0, 1.5))
		editor.place_fence_line(Vector3(x + 1.5, 0, 1.5), Vector3(x + 12.5, 0, 1.5))
		editor.place_fence_line(Vector3(x + 12.8, 0, 1.5), Vector3(x + 12.8, 0, 30.0))
		editor.place_object(Vector3(x - 7.0, 0, 24.0), "shed", 0.0)
		editor.place_object(Vector3(x - 9.5, 0, 18.0), "well", 0.0)
		if i % 2 == 0:
			editor.place_object(Vector3(x + 7.0, 0, 22.0), "summer_kitchen", 90.0)
		else:
			editor.house_seed = first_seed + i
			cellars.append(editor.place_object(Vector3(x + 6.0, 0, 25.0), "cellar", 180.0))
		editor.place_object(Vector3(x + 9.0, 0, 4.5), "tree", 0.0)
	# JUG-102: montículo contra la pared este de la primera casa y hoyo junto a la oeste.
	var first := items[0]
	var half := MapObjectBuilder.footprint_half(first)
	for spec: Array in [[MapEditor.Tool.RAISE, Vector3(first.x + half.x + 1.2, 0, first.z + 1.0)],
			[MapEditor.Tool.LOWER, Vector3(first.x - half.x - 1.8, 0, first.z - 0.5)]]:
		editor.select_tool(spec[0])
		editor.radius = 2.5
		editor.strength = 4.0
		editor.begin_paint(spec[1])
		for k in 8:
			editor.paint(spec[1], 0.1)
		editor.end_paint()
	editor.select_tool(MapEditor.Tool.SELECT)
	editor.select_object_at(Vector3(0, 0, -60))
	var camera := Camera3D.new()
	camera.fov = 55.0
	editor.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(-82, 16, -20), Vector3(-15, 1, 10))
	await _save("village_street.png")
	var two := _center(items[1])
	camera.look_at_from_position(two + Vector3(-12, 5, -13), two + Vector3(0, 2.5, 0))
	await _save("village_two_storey.png")
	var damaged := _center(items[2])
	camera.look_at_from_position(damaged + Vector3(-10, 4.5, -12), damaged + Vector3(0, 1.5, 0))
	await _save("village_damaged.png")
	var ruined := _center(items[4])
	camera.look_at_from_position(ruined + Vector3(-11, 6, -12), ruined + Vector3(0, 2, 0))
	await _save("village_ruined.png")
	var ruined_one := _center(items[3])
	camera.look_at_from_position(ruined_one + Vector3(0, 20, -7), ruined_one)
	await _save("village_ruined_plan.png")
	var terrain_house := _center(first)
	camera.look_at_from_position(terrain_house + Vector3(14, 6, -12), terrain_house + Vector3(0, 0.5, 0))
	await _save("village_terrain.png")
	camera.look_at_from_position(terrain_house + Vector3(-14, 5, -10), terrain_house + Vector3(-3, -0.5, 0))
	await _save("village_terrain_pit.png")
	var cellar := _center(cellars[0])
	camera.look_at_from_position(cellar + Vector3(-6, 4.0, 8.0), cellar + Vector3(0, 0.5, 0))
	await _save("village_cellar.png")
	var cellar_node := editor.get_node("Objects").get_node(NodePath(cellars[0].object_id))
	var cellar_building := MapObjectBuilder.building_of(cellar_node)
	cellar_building.set_roof_hidden(true)
	cellar_building.set_view_level(0)
	camera.look_at_from_position(cellar + Vector3(0, 9, 5), cellar + Vector3(0, -2.5, 0))
	await _save("village_cellar_inside.png")
	quit()


func _center(item: MapData.MapObject) -> Vector3:
	return Vector3(item.x, 0, item.z)


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

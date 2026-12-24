extends SceneTree

## JUG-112 (D303): capturas del campo guardado. En un mapa con dos casas comunes, artillería y mortero
## contra las casas y el suelo; captura; «Guardar el campo en el mapa»; vuelve a cargar el mapa desde el
## archivo y captura desde el mismo sitio (debe verse igual: agujeros, escombros, cascotes, cráteres).
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_saved_field.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const MAP_ID: String = "captura_campo_guardado"

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	var map := MapData.create(128, MAP_ID)
	map.display_name = "Captura del campo guardado"
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(90)
	map.add_spawn("A", Vector3(0, 0, 40), 180.0, 4)
	for spec: Array in [[Vector3(-9, 0, 0), {"seed": 4, "floors": 2}], [Vector3(10, 0, 0), {"seed": 11}]]:
		var house := map.add_object(MapObjectCatalog.HOUSE_ID, spec[0], 0.0, spec[1])
		house.y = MapObjectBuilder.auto_base_height(map, house)
	map.save()
	MapLab.map_path = MapData.path_for(MAP_ID)
	var lab := await _open()
	var camera := _camera(lab)
	for structure in lab.structures.structures:
		var front := _front(structure, 1.3)
		lab.explosions.detonate(ARTILLERY, front + Vector3(-1.0, 0, 0))
		await _wait(30)
		lab.explosions.detonate(MORTAR_82, front + Vector3(1.5, 2.8, 0))
		lab.explosions.detonate(MORTAR_82, front + Vector3(1.5, 2.8, 0))
		await _wait(30)
	lab.explosions.detonate(ARTILLERY, lab.map.on_ground(Vector3(0, 0, 12)))
	await _settle(lab.structures)
	await _save(camera, "field_before_save.png")
	print("[FIELD] ", lab.save_field_to_map())
	var counts := _counts(lab)
	print("[FIELD] antes de guardar: ", counts)
	change_scene_to_packed(PLAY_SCENE)
	lab = await _open()
	camera = _camera(lab)
	await _wait(30)
	await _save(camera, "field_after_load.png")
	print("[FIELD] al cargar: ", _counts(lab), " casas puestas ", lab.restored_houses)
	lab.clear_saved_field()
	DirAccess.remove_absolute(MapData.path_for(MAP_ID))
	MapLab.map_path = ""
	quit()


func _open() -> MapLab:
	if not current_scene is MapLab:
		change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	return current_scene as MapLab


func _camera(lab: MapLab) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(4, 13, 30), Vector3(0, 1.5, 0))
	return camera


func _counts(lab: MapLab) -> String:
	var alive := 0
	for structure in lab.structures.structures:
		alive += structure.graph.alive_count()
	return "piezas en pie %d, escombros %d, cascotes posados %d" % [alive, lab.structures.rubble_count(),
		lab.structures.fragments.capture_resting().size() / 13]


func _front(structure: DestructibleStructure, height: float) -> Vector3:
	var box := AABB()
	for i in structure.graph.element_count():
		box = structure.graph.world_box(i) if i == 0 else box.merge(structure.graph.world_box(i))
	return structure.global_transform * Vector3(box.get_center().x, height, box.end.z + 0.4)


func _settle(service: StructureService) -> void:
	for i in 1500:
		await physics_frame
		if service.is_settled() and i > 60:
			return


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _save(camera: Camera3D, file_name: String) -> void:
	camera.make_current()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

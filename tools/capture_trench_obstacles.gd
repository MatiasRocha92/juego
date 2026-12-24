extends SceneTree

## JUG-179: fotos de una trinchera del creador trazada a través de una casa, un camino, un árbol y un muro (las
## tiras de debajo no se cavan) y del fondo levantado por un obús (tierra removida, como la del cráter).
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_trench_obstacles.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELL: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const BLAST_AT: Vector3 = Vector3(24, 0, 2.2)

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _map() -> MapData:
	var map := MapData.create(128, "captura_trinchera_obstaculos")
	map.add_spawn("A", Vector3(-30, 0, 30), 180.0, 1)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(-18, 0, 0), 0.0, {"seed": 11})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	map.add_object("tree", Vector3(-4, 0, 0), 0.0, {})
	map.add_object("concrete_wall", Vector3(4, 0, 0), 90.0, {})
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(12, -20), Vector2(12, 20)]))
	map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], PackedVector2Array([Vector2(-30, 0), Vector2(32, 0)]))
	return map


func _run() -> void:
	_out_dir = OS.get_cmdline_user_args()[0]
	MapLab.pending_map = _map()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	for i in 60:
		await physics_frame
	lab.trenches.finish_jobs()
	var view := Camera3D.new()
	view.fov = 50.0
	lab.add_child(view)
	view.make_current()
	view.look_at_from_position(Vector3(0, 22, 22), Vector3(0, 0, 0))
	await _save("obstacles_overview.png")
	view.look_at_from_position(Vector3(8, 4, 7), Vector3(12, -0.5, 0))
	await _save("obstacles_road.png")
	lab.explosions.detonate(SHELL, lab.map.on_ground(BLAST_AT) + Vector3.UP * 0.3)
	# El humo de la explosión tapa la vista: se esconde para la foto (no cambia el suelo).
	for i in 240:
		await physics_frame
	lab.explosions.smoke.visible = false
	lab.trenches.finish_jobs()
	for i in 10:
		await physics_frame
	view.look_at_from_position(BLAST_AT + Vector3(-5, 4.5, 5), BLAST_AT + Vector3(0, -1, -1.5))
	await _save("obstacles_blast.png")
	view.look_at_from_position(BLAST_AT + Vector3(0, 9, 0.5), BLAST_AT + Vector3(0, -1, -1.6))
	await _save("obstacles_blast_top.png")
	var trench := lab.author_trenches[0] if not lab.author_trenches.is_empty() else null
	var open := 0
	if trench != null:
		for k in trench.section_count():
			open += 1 if trench.is_section_open(k) else 0
	print("[OBS] trincheras %d; tiras abiertas %d de %d" % [lab.trenches.trenches.size(), open, trench.section_count() if trench != null else 0])
	quit()


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

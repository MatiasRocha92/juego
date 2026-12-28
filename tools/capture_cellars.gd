extends SceneTree

## JUG-308: fotos de bodegas en la partida: de frente, de costado, de atrás y con el techo oculto.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_cellars.gd -- <carpeta> semilla ...
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SPACING: float = 11.0

var _dir: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	var map := MapData.new()
	map.map_id = "captura_bodegas"
	map.size_m = 128
	map.heights = PackedFloat32Array()
	map.heights.resize(map.side() * map.side())
	var seeds := args.slice(1)
	var centers: Array[Vector3] = []
	for k in seeds.size():
		var at := Vector3((k - (seeds.size() - 1) * 0.5) * SPACING, 0, 0)
		var item := map.add_object("cellar", at, 0.0, {"seed": int(seeds[k])})
		item.y = MapObjectBuilder.auto_base_height(map, item)
		var spec := MapObjectBuilder.layout_of(item).cellar
		print("[BODEGA] %s: frente %s, remate %s" % [seeds[k], spec.front, spec.top_style])
		centers.append(at + Vector3(spec.neck.get_center().x, 0, spec.neck.position.y))
	map.spawns = []
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 45.0
	lab.add_child(camera)
	camera.make_current()
	for i in 40:
		await process_frame
	var width := seeds.size() * SPACING
	camera.look_at_from_position(Vector3(width * 0.12, width * 0.24, -width * 0.62), Vector3(0, 0, 0))
	await _save("fila")
	for k in seeds.size():
		var c := centers[k]
		camera.look_at_from_position(c + Vector3(1.8, 1.9, -6.0), c + Vector3(0.3, 0.9, 1.0))
		await _save("s%s_frente" % seeds[k])
		camera.look_at_from_position(c + Vector3(-7.0, 4.2, 3.0), c + Vector3(0.6, 0.4, 2.6))
		await _save("s%s_lado" % seeds[k])
	var building := lab.dispatcher.buildings[0]
	building.set_roof_hidden(true)
	camera.look_at_from_position(centers[0] + Vector3(1.5, 6.0, -3.5), centers[0] + Vector3(0.6, 0.0, 2.0))
	await _save("sin_techo")
	building.set_view_level(0)
	await _save("boveda")
	quit()


func _save(label: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(label + ".png"))

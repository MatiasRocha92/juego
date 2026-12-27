extends SceneTree

## JUG-285: pasto alto y césped corto, de cerca y a la altura de un RTS, con su costo de placa.
##   Godot --path . --script res://tools/capture_grass.gd -- <carpeta absoluta> [mapa.json]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
var _camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_cmdline_user_args().size() > 1:
		await _hard_cases(out)
		quit()
		return
	var map := MapLab.explosion_lab_map()
	# Oeste: solo suelo de pasto (césped corto); este: pasto alto. Un camino de tierra cruza el césped.
	for iz in map.side():
		for ix in map.side():
			if map.vertex_position(ix, iz).x < 8.0:
				map.grass_density[map.index_of(ix, iz)] = 0
	map.add_object("tree", Vector3(18, 0, 6), 0.0)
	map.add_object("tree_broad", Vector3(-8, 0, 2), 0.0)
	var lab := await _open(map)
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for view: Array in [["alto_cerca", Vector3(14, 1.6, 17), Vector3(20, 0.3, 9)], ["corto_cerca", Vector3(-2, 1.6, 16), Vector3(-6, 0, 8)],
			["borde", Vector3(8, 5, 20), Vector3(8, 0, 9)], ["rts", Vector3(8, 24, 34), Vector3(8, 0, 6)], ["rts_lejos", Vector3(8, 50, 50), Vector3(8, 0, 0)]]:
		_camera.look_at_from_position(view[1], view[2])
		for i in 60:
			await process_frame
		var best := INF
		for i in 20:
			await process_frame
			best = minf(best, RenderingServer.viewport_get_measured_render_time_gpu(rid))
		root.get_texture().get_image().save_png("%s/%s.png" % [out, view[0]])
		var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		lab.terrain.grass.visible = false
		var bare := INF
		for i in 20:
			await process_frame
			if i > 4:
				bare = minf(bare, RenderingServer.viewport_get_measured_render_time_gpu(rid))
		lab.terrain.grass.visible = true
		print("[PASTO] %s: %.2f ms (sin pasto %.2f), %d triángulos" % [view[0], best, bare, tris])
	quit()


func _open(map: MapData) -> MapLab:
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
	return lab


## Camino, trinchera y cráteres sobre césped; el pasto alto al máximo; y un mapa sin suelos pintados.
func _hard_cases(out: String) -> void:
	for plain in [false, true]:
		var map := MapData.create(128, "pasto_dificil")
		map.add_spawn("A", Vector3(-50, 0, 50), 180.0, 1)
		if not plain:
			map.ground_layer_index("proc_grass")
			map.grass_density.resize(map.side() * map.side())
			for iz in map.side():
				for ix in map.side():
					map.grass_density[map.index_of(ix, iz)] = 255 if map.vertex_position(ix, iz).x > 14.0 else 0
		var road := MapData.Road.new()
		road.road_id = "camino"
		road.width = 5.0
		road.points = PackedVector2Array([Vector2(-40, -8), Vector2(0, -6), Vector2(40, -10)])
		map.roads.append(road)
		var lab := await _open(map)
		var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(-10, 0, 4)), lab.map.on_ground(Vector3(0, 0, 4))]))
		trench.dig_all()
		lab.trenches.mark_dirty(trench)
		var shell: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_artillery_155.tres")
		lab.explosions.detonate(shell, lab.map.on_ground(Vector3(8, 0, 5)))
		var rid := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		_camera.look_at_from_position(Vector3(2, 11, 19), Vector3(2, 0, 0))
		for i in 900:
			await process_frame
		var best := INF
		for i in 20:
			await process_frame
			best = minf(best, RenderingServer.viewport_get_measured_render_time_gpu(rid))
		root.get_texture().get_image().save_png("%s/%s.png" % [out, "liso" if plain else "pintado"])
		print("[PASTO] %s: %.2f ms" % ["liso" if plain else "pintado", best])

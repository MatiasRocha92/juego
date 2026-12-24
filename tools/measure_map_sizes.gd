extends SceneTree

## JUG-184: mide lo que cuesta un mapa del creador según su tamaño.
## Uso (una medición por proceso, con ventana para medir los cuadros por segundo):
##   Godot --resolution 1600x900 --path . --script res://tools/measure_map_sizes.gd -- <tamaño> [carpeta] [--no-play] [--no-fps]
## Imprime líneas «[MEASURE] clave = valor» y, con carpeta, guarda capturas del creador y de la partida.
## El mapa de prueba tiene relieve en todo el lado (ruido), dos capas de suelo, pasto alto en un cuarto
## del terreno, cuatro casas, algunos árboles y dos apariciones cerca del centro.

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MAP_ID: String = "medida_jug184"
const FPS_FRAMES: int = 120
const BRUSH_STEPS: int = 30

var _out_dir: String = ""
var _size: int = 256
var _no_play: bool = false
var _no_fps: bool = false


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg == "--no-play":
			_no_play = true
		elif arg == "--no-fps":
			_no_fps = true
		elif arg.is_valid_int():
			_size = int(arg)
		else:
			_out_dir = arg
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_report("size_m", _size)
	_report("mem_start_mb", _mem_mb())
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	await process_frame
	# Mapa nuevo (plano), como «Nuevo» en el creador.
	var t0 := Time.get_ticks_usec()
	editor.new_map(_size, MAP_ID)
	_report("editor_new_map_ms", _ms(t0))
	_report("mem_after_new_map_mb", _mem_mb())
	_report("terrain_chunks", editor.terrain.get_child_count())
	# El contenido de prueba, armado en los datos y abierto como al cargar.
	t0 = Time.get_ticks_usec()
	var data := _test_map(editor)
	_report("fill_test_data_ms", _ms(t0))
	t0 = Time.get_ticks_usec()
	editor.open_map(data)
	_report("editor_open_filled_ms", _ms(t0))
	t0 = Time.get_ticks_usec()
	editor.terrain.build(editor.map)
	_report("terrain_build_ms", _ms(t0))
	editor.terrain.set_cutouts(MapObjectBuilder.cutouts(editor.map))
	editor.place_spawn("A", Vector3(0, 0, 30))
	editor.place_spawn("B", Vector3(10, 0, -30))
	editor.house_seed = 7
	for point: Vector3 in [Vector3(-20, 0, -10), Vector3(20, 0, -10), Vector3(-20, 0, 12), Vector3(22, 0, 14)]:
		editor.place_object(point, MapObjectCatalog.HOUSE_ID, 0.0)
	for k in 12:
		editor.place_object(Vector3(-40 + k * 7, 0, 45), "tree", 0.0)
	_report("grass_clumps", editor.terrain.grass.clump_count())
	_report("mem_editor_filled_mb", _mem_mb())
	_report("video_mem_mb", _video_mb())
	# Pinceles: un paso en el centro (radio 8) y otro en una esquina; lo que tarda cada uno.
	_brush(editor, MapEditor.Tool.RAISE, Vector3(5, 0, 5), "brush_raise")
	_brush(editor, MapEditor.Tool.SMOOTH, Vector3(5, 0, 5), "brush_smooth")
	editor.ground_texture = "rubble"
	_brush(editor, MapEditor.Tool.PAINT_GROUND, Vector3(-5, 0, 5), "brush_ground")
	_brush(editor, MapEditor.Tool.PAINT_GRASS, Vector3(-5, 0, -5), "brush_grass")
	var corner := editor.map.half_size() - 12.0
	_brush(editor, MapEditor.Tool.RAISE, Vector3(corner, 0, corner), "brush_raise_corner")
	editor.terrain.flush_collision()
	# Deshacer el último trazo (el historial guarda solo lo tocado).
	t0 = Time.get_ticks_usec()
	editor.undo()
	_report("undo_ms", _ms(t0))
	# Guardar y cargar.
	t0 = Time.get_ticks_usec()
	editor.save_map(MAP_ID)
	_report("save_ms", _ms(t0))
	var path := MapData.path_for(MAP_ID)
	_report("file_mb", snappedf(FileAccess.get_file_as_bytes(path).size() / 1048576.0, 0.01))
	t0 = Time.get_ticks_usec()
	var loaded := MapData.load_file(path)
	_report("load_file_ms", _ms(t0))
	_report("load_ok", loaded != null and loaded.size_m == _size)
	t0 = Time.get_ticks_usec()
	editor.load_map(MAP_ID)
	_report("editor_load_map_ms", _ms(t0))
	editor.select_tool(MapEditor.Tool.RAISE)
	if not _no_fps:
		editor.camera.center_on(Vector3.ZERO)
		editor.camera.distance = TacticalCamera.MAX_DISTANCE
		await _settle()
		await _capture("editor_%d.png" % _size)
		_report("editor_fps_still", await _fps(editor.camera, false))
		_report("editor_fps_moving", await _fps(editor.camera, true))
		editor.camera.distance = TacticalCamera.DEFAULT_DISTANCE
		_report("editor_fps_still_near", await _fps(editor.camera, false))
		editor.camera.distance = editor.camera.max_distance
		_report("editor_far_distance_m", editor.camera.max_distance)
		await _settle()
		await _capture("editor_far_%d.png" % _size)
		_report("editor_fps_still_far", await _fps(editor.camera, false))
		_report("editor_fps_moving_far", await _fps(editor.camera, true))
	_report("mem_editor_peak_mb", _peak_mb())
	if _no_play:
		quit()
		return
	# Probar mapa: como el botón del creador (el mapa en memoria, sin releer el archivo).
	MapLab.pending_map = editor.map
	editor.queue_free()
	await process_frame
	await process_frame
	_report("mem_before_play_mb", _mem_mb())
	t0 = Time.get_ticks_usec()
	var lab: Lab = PLAY_SCENE.instantiate()
	root.add_child(lab)
	# Hasta aquí: armar el mundo y el horneado principal de la navegación (síncrono, en _ready).
	_report("play_build_and_bake_ms", _ms(t0))
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	_report("play_ready_ms", _ms(t0))
	_report("mem_play_mb", _mem_mb())
	_report("video_mem_play_mb", _video_mb())
	var nav_map := lab.navigation_region.get_navigation_map()
	var map_lab := lab as MapLab
	_report("nav_tiles", map_lab.nav_tiles.region_rids().size() if map_lab.nav_tiles != null else 0)
	_report("nav_polygons", map_lab.nav_tiles.polygon_count() if map_lab.nav_tiles != null else lab.navigation_region.navigation_mesh.get_polygon_count())
	_report("nav_vertices", lab.navigation_region.navigation_mesh.get_vertices().size())
	_report("nav_regions", NavigationServer3D.map_get_regions(nav_map).size())
	# Un rehorneado como el de tras un cráter (en un hilo): lo que tarda el hilo principal y el total.
	if map_lab.nav_tiles != null:
		# El resto de las teselas se hornea ya jugando: cuánto tarda y el peor cuadro mientras.
		var worst := 0
		var last := Time.get_ticks_usec()
		while not (map_lab.nav_tiles.is_complete() and map_lab._pair_tiles.is_complete() and not map_lab.is_navigation_baking()):
			await process_frame
			var now := Time.get_ticks_usec()
			worst = maxi(worst, now - last)
			last = now
		_report("nav_background_done_ms", _ms(t0))
		_report("nav_background_worst_frame_ms", snappedf(worst / 1000.0, 0.1))
		_report("nav_polygons_all", map_lab.nav_tiles.polygon_count())
	t0 = Time.get_ticks_usec()
	if map_lab.nav_tiles != null:
		# Como tras un cráter de 3 m junto al centro: solo sus teselas.
		map_lab.nav_tiles.mark_dirty(AABB(Vector3(5, -3, 5), Vector3(6, 6, 6)))
		map_lab.nav_tiles.start()
		_report("rebake_main_thread_ms", _ms(t0))
		while not map_lab.nav_tiles.poll():
			await physics_frame
		_report("rebake_tiles", map_lab.nav_tiles.last_bake_msec)
	else:
		lab.navigation_region.bake_navigation_mesh(true)
		_report("rebake_main_thread_ms", _ms(t0))
		while lab.navigation_region.is_baking():
			await physics_frame
	_report("rebake_total_ms", _ms(t0))
	if not _no_fps:
		var cam: TacticalCamera = lab.tactical_camera
		cam.center_on(Vector3(0, 0, 20))
		cam.distance = TacticalCamera.MAX_DISTANCE
		await _settle()
		await _capture("play_%d.png" % _size)
		_report("play_fps_still", await _fps(cam, false))
		_report("play_fps_moving", await _fps(cam, true))
	_report("mem_peak_mb", _peak_mb())
	quit()


func _test_map(editor: MapEditor) -> MapData:
	var data := MapData.create(_size, MAP_ID)
	var noise := FastNoiseLite.new()
	noise.seed = 184
	noise.frequency = 0.006
	noise.fractal_octaves = 3
	var side := data.side()
	var half := data.half_size()
	for iz in side:
		for ix in side:
			var x := ix - half
			var z := iz - half
			# Llano junto al centro (casas y apariciones), lomas suaves alrededor.
			var flat := clampf((Vector2(x, z).length() - 60.0) / 60.0, 0.0, 1.0)
			data.heights[iz * side + ix] = noise.get_noise_2d(x, z) * 8.0 * flat
	var grass_ids := TextureLibrary.ids("grass")
	var mud_ids := TextureLibrary.ids("mud")
	if not grass_ids.is_empty() and not mud_ids.is_empty():
		data.ground_layer_index(grass_ids[0])
		var second := data.ground_layer_index(mud_ids[0])
		data.grass_density.resize(side * side)
		data.grass_density.fill(0)
		for iz in side:
			for ix in side:
				var n := noise.get_noise_2d(ix * 3.1 + 500.0, iz * 3.1)
				var index := iz * side + ix
				if n > 0.25:
					var w := clampi(int((n - 0.25) * 600.0), 0, 255)
					data.ground_weights[index * 4] = 255 - w
					data.ground_weights[index * 4 + second] = w
				elif n < -0.2:
					data.grass_density[index] = clampi(int((-0.2 - n) * 900.0), 0, 255)
	return data


func _brush(editor: MapEditor, tool: MapEditor.Tool, point: Vector3, key: String) -> void:
	editor.select_tool(tool)
	editor.radius = 8.0
	editor.begin_paint(point)
	var worst := 0.0
	var total := 0.0
	for k in BRUSH_STEPS:
		var t0 := Time.get_ticks_usec()
		editor.paint(point + Vector3(k * 0.3, 0, 0), 1.0 / 60.0)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		worst = maxf(worst, ms)
		total += ms
	var t1 := Time.get_ticks_usec()
	editor.end_paint()
	_report(key + "_step_avg_ms", snappedf(total / BRUSH_STEPS, 0.01))
	_report(key + "_step_max_ms", snappedf(worst, 0.01))
	_report(key + "_end_ms", _ms(t1))


func _fps(cam: TacticalCamera, moving: bool) -> float:
	var start := cam.position
	var times: Array[int] = []
	var last := Time.get_ticks_usec()
	for k in FPS_FRAMES:
		if moving:
			# Barrido a la velocidad de la cámara lejos (≈ 55 m/s) de ida y vuelta.
			var t := float(k) / FPS_FRAMES
			cam.center_on(start + Vector3(sin(t * TAU) * 120.0, 0, cos(t * TAU) * 60.0 - 60.0))
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now - last)
		last = now
	times.sort()
	var sum := 0
	for value in times:
		sum += value
	cam.center_on(start)
	var p95 := times[int(times.size() * 0.95)] / 1000.0
	print("[MEASURE] %s_p95_frame_ms = %.2f" % ["moving" if moving else "still", p95])
	return snappedf(1000000.0 * times.size() / sum, 0.1)


func _settle() -> void:
	for k in 20:
		await process_frame


func _capture(file_name: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[MEASURE] capture = %s (%s)" % [path, error_string(error)])


func _report(key: String, value: Variant) -> void:
	print("[MEASURE] %s = %s" % [key, str(value)])


func _ms(t0: int) -> float:
	return snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1)


func _mem_mb() -> float:
	return snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1)


func _peak_mb() -> float:
	return snappedf(OS.get_static_memory_peak_usage() / 1048576.0, 0.1)


func _video_mb() -> float:
	return snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)

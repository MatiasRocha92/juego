extends SceneTree

## JUG-185: mide la vista de todo el mapa del creador y saca capturas de la imagen de fondo.
## Uso (con ventana, para medir los cuadros por segundo):
##   Godot --resolution 1600x900 --path . --script res://tools/measure_overview.gd -- <tamaño> [carpeta] [--heavy]
## El mapa es el de JUG-184 (relieve, dos suelos, pasto alto en un cuarto, cuatro casas y doce árboles);
## con --heavy se suman 40 casas y 600 árboles repartidos por todo el mapa.
## Imprime «[MEASURE] clave = valor» y, con carpeta, guarda las capturas.

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const MAP_ID: String = "medida_jug185"
const FPS_FRAMES: int = 180
const CALCO_PATH: String = "user://jug185_calco_prueba.png"

var _out_dir: String = ""
var _size: int = 1024
var _heavy: bool = false


func _initialize() -> void:
	_run()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--heavy":
			_heavy = true
		elif arg.is_valid_int():
			_size = int(arg)
		else:
			_out_dir = arg
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	await process_frame
	# Los objetos van en los datos y el mapa se abre una vez (colocar cientos de golpe con place_object
	# rehace todos en cada uno sin dejar pasar un cuadro).
	var data := _test_map()
	editor.house_seed = 7
	for point: Vector3 in [Vector3(-20, 0, -10), Vector3(20, 0, -10), Vector3(-20, 0, 12), Vector3(22, 0, 14)]:
		data.add_object(MapObjectCatalog.HOUSE_ID, point, 0.0, editor.new_house_params())
	for k in 12:
		data.add_object("tree", Vector3(-40 + k * 7, 0, 45), 0.0)
	if _heavy:
		var rng := RandomNumberGenerator.new()
		rng.seed = 185
		var half := data.half_size() - 20.0
		for k in 40:
			editor.house_seed = k + 1
			data.add_object(MapObjectCatalog.HOUSE_ID, Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half)), rng.randf_range(0, 360), editor.new_house_params())
		for k in 600:
			data.add_object("tree", Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half)), rng.randf_range(0, 360))
	editor.open_map(data)
	_report("size_m", _size)
	_report("heavy", _heavy)
	_report("objects", editor.map.objects.size())
	_report("grass_clumps", editor.terrain.grass.clump_count())
	editor.select_tool(MapEditor.Tool.RAISE)
	var cam := editor.camera
	# Lo de antes: el alejamiento máximo de JUG-184 (0,3 m por metro de lado).
	cam.center_on(Vector3.ZERO)
	cam.distance = maxf(TacticalCamera.MAX_DISTANCE, _size * 0.3)
	await _settle()
	_report("old_far_distance_m", cam.distance)
	await _capture("far_old_%d.png" % _size)
	_report("fps_old_far_still", await _fps(cam, false))
	_report("fps_old_far_moving", await _fps(cam, true))
	# Vista de todo el mapa.
	var t0 := Time.get_ticks_usec()
	editor.toggle_overview()
	_report("overview_toggle_ms", snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.01))
	await _settle()
	_report("overview_distance_m", snappedf(cam.distance, 0.1))
	_report("overview_pitch_deg", snappedf(cam.pitch_degrees(), 0.1))
	_report("camera_far_m", snappedf(cam.camera.far, 0.1))
	_report("camera_near_m", snappedf(cam.camera.near, 0.001))
	_report("shadows", editor._sun.shadow_enabled)
	_report("corners_in_free_view", _corners_inside(editor))
	await _capture("overview_%d%s.png" % [_size, "_heavy" if _heavy else ""])
	_report("fps_overview_still", await _fps(cam, false))
	_report("fps_overview_moving", await _fps(cam, true))
	_report("draw_calls_overview", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_report("primitives_overview", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_report("video_mem_mb", snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1))
	# Imagen de fondo: una «foto» hecha por código (campos, caminos, cuadrícula de 100 m y una N arriba).
	_make_calco_image(2048)
	t0 = Time.get_ticks_usec()
	var loaded := editor.load_backdrop(ProjectSettings.globalize_path(CALCO_PATH))
	_report("backdrop_load_ms", snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.1))
	_report("backdrop_loaded", loaded)
	editor.set_backdrop_value("opacity", 0.55)
	await _settle()
	await _capture("calco_overview_%d.png" % _size)
	_report("fps_overview_backdrop", await _fps(cam, false))
	_report("video_mem_backdrop_mb", snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1))
	editor.hud.open_page("backdrop")
	editor.toggle_overview()
	cam.center_on(Vector3(0, 0, 0))
	cam.distance = 90.0
	await _settle()
	await _capture("calco_close_%d.png" % _size)
	editor.set_backdrop_value("opacity", 0.9)
	await _settle()
	await _capture("calco_close_opaque_%d.png" % _size)
	editor.queue_free()
	DirAccess.remove_absolute(CALCO_PATH)
	quit()


## Las cuatro esquinas del mapa caen dentro de la zona libre de paneles.
func _corners_inside(editor: MapEditor) -> bool:
	var free := editor._free_view_rect()
	var half := editor.map.half_size()
	for corner: Vector3 in [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(-half, 0, half), Vector3(half, 0, half)]:
		var at := editor.camera.camera.unproject_position(editor.map.on_ground(corner))
		_report("corner_px", at)
		if not free.has_point(at):
			return false
	return true


func _make_calco_image(px: int) -> void:
	var image := Image.create(px, px, false, Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.004
	# Campos de colores por parcelas.
	var cell := px / 16
	for by in 16:
		for bx in 16:
			var n := noise.get_noise_2d(bx * 40.0, by * 40.0)
			var color := Color(0.55, 0.62, 0.30) if n > 0.1 else (Color(0.72, 0.62, 0.38) if n > -0.15 else Color(0.35, 0.48, 0.25))
			image.fill_rect(Rect2i(bx * cell, by * cell, cell, cell), color)
	# Cuadrícula (cada 1/10 de la imagen) y dos caminos.
	for k in 11:
		var at := mini(k * px / 10, px - 2)
		image.fill_rect(Rect2i(at, 0, 2, px), Color(0.1, 0.1, 0.1))
		image.fill_rect(Rect2i(0, at, px, 2), Color(0.1, 0.1, 0.1))
	for t in px:
		var y := int(px * 0.5 + sin(t * 0.004) * px * 0.15)
		image.fill_rect(Rect2i(t, y - 6, 1, 12), Color(0.85, 0.85, 0.8))
		image.fill_rect(Rect2i(int(px * 0.3 + t * 0.2), t, 8, 1), Color(0.5, 0.4, 0.3))
	# Una N grande arriba (para ver que la imagen no sale espejada ni girada).
	var n0 := Vector2i(px / 2 - 60, 40)
	image.fill_rect(Rect2i(n0.x, n0.y, 24, 160), Color(0.9, 0.1, 0.1))
	image.fill_rect(Rect2i(n0.x + 96, n0.y, 24, 160), Color(0.9, 0.1, 0.1))
	for k in 160:
		image.fill_rect(Rect2i(n0.x + 12 + int(k * 0.6), n0.y + k, 24, 1), Color(0.9, 0.1, 0.1))
	# Una marca azul en la esquina de arriba a la izquierda.
	image.fill_rect(Rect2i(0, 0, 120, 120), Color(0.1, 0.2, 0.9))
	image.save_png(CALCO_PATH)


func _test_map() -> MapData:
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
	data.add_spawn("A", Vector3(0, 0, 30), 0.0)
	data.add_spawn("B", Vector3(10, 0, -30), 180.0)
	return data


func _fps(cam: TacticalCamera, moving: bool) -> float:
	var start := cam.position
	var times: Array[int] = []
	var last := Time.get_ticks_usec()
	for k in FPS_FRAMES:
		if moving:
			var t := float(k) / FPS_FRAMES
			cam.center_on(start + Vector3(sin(t * TAU) * cam.distance * 0.2, 0, cos(t * TAU) * cam.distance * 0.1))
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(now - last)
		last = now
	times.sort()
	var sum := 0
	for value in times:
		sum += value
	cam.center_on(start)
	print("[MEASURE] %s_p95_frame_ms = %.2f" % ["moving" if moving else "still", times[int(times.size() * 0.95)] / 1000.0])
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

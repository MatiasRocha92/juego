extends SceneTree

## JUG-325 (D639): lo que cuesta trazar, terminar, arrastrar y cambiar un camino que cruza el mapa en el creador, con el
## ratón moviéndose. No guarda nada. Uso (con ventana):
##   Godot --path . --resolution 1920x1080 --script res://tools/bench_editor_roads.gd -- [tamaño] [carpeta de capturas]

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
var ed: MapEditor
var out := ""


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(80.0, true, false, true).timeout.connect(quit)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var size := int(args[0]) if args.size() > 0 else 1024
	out = args[1] if args.size() > 1 else ""
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	ed = EDITOR_SCENE.instantiate()
	root.add_child(ed)
	await process_frame
	ed.new_map(size, "medida_caminos")
	ed.select_tool(MapEditor.Tool.ROAD_LINE)
	ed.road_flatten = true
	ed.road_elevation = 1.5
	var points := PackedVector3Array()
	for n in 9:
		var f := lerpf(-0.46, 0.46, n / 8.0) * size
		points.append(Vector3(f, 0, f + (8.0 if n % 2 else -8.0)))
	for n in 8:
		ed.add_road_point(points[n])
	for whole: bool in [false, true]:
		if whole:
			ed.view_whole_map()
		else:
			ed.camera.distance = 60.0
			ed.camera.center_on(points[7])
		await create_timer(1.0).timeout
		await _mouse("trazando%s" % (", todo el mapa" if whole else ""), func(_k: int) -> void: pass)
		await _shot("trazando_%s" % ("todo" if whole else "cerca"))
	ed.add_road_point(points[8])
	ed.camera.distance = 60.0
	ed.camera.center_on(points[4])
	await create_timer(0.5).timeout
	await _once("terminar", ed.finish_road)
	await _shot("terminado")
	var id := ed.map.roads[0].road_id
	ed._begin_road_drag(id, 4)
	await _mouse("arrastrando un nodo", func(k: int) -> void: ed._road_pending_move = points[4] + Vector3(sin(k * 0.2) * 12.0, 0, 14.0))
	await _shot("arrastrando")
	await _once("soltar", ed._end_road_drag)
	await _shot("soltado")
	await _once("cambiar el ancho", func() -> void:
		ed.set_road_width(ed.map.roads[0].width + 1.0)
		ed._flush_earth())
	await _once("deshacer", ed.undo)
	quit()


func _mouse(label: String, each: Callable) -> void:
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	var start := last
	var k := 0
	while Time.get_ticks_usec() - start < 2500000:
		k += 1
		var event := InputEventMouseMotion.new()
		event.position = Vector2(860, 480) + Vector2(cos(k * 0.15) * 160.0, sin(k * 0.11) * 100.0)
		event.global_position = event.position
		Input.parse_input_event(event)
		each.call(k)
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	print("[RATON] %s: mediana %.1f ms, p99 %.1f, peor %.1f (%d cuadros)" % [label, times[times.size() / 2], times[int(times.size() * 0.99)],
		times[-1], times.size()])


func _once(label: String, what: Callable) -> void:
	await process_frame
	var start := Time.get_ticks_usec()
	what.call()
	var call_ms := (Time.get_ticks_usec() - start) / 1000.0
	var worst := 0.0
	var last := Time.get_ticks_usec()
	for f in 60:
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	print("[UNA VEZ] %s: %.0f ms; peor cuadro después %.1f" % [label, call_ms, worst])


func _shot(label: String) -> void:
	if out.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(out)
	# El hilo de la vista previa va unas décimas detrás del ratón.
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(label + ".png"))

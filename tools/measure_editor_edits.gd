extends SceneTree

## JUG-186: mide cuánto cuesta cada edición del creador de mapas según cuántos objetos tiene el mapa.
## Uso (con ventana, para que los cuadros sean reales):
##   Godot --resolution 1600x900 --path . --script res://tools/measure_editor_edits.gd -- [conteos] [--play] [--size 512]
##   conteos: lista separada por comas (por defecto 0,100,500,1000); --play mide también «Probar mapa».
## Para cada conteo arma un mapa con ese número de objetos (uno de cada diez es una casa; el resto árboles,
## muros y sacos repartidos) y mide:
## - abrirlo;
## - cada operación: colocar árbol, colocar casa, valla en línea, camino, mover / girar / copiar / borrar el
##   árbol y la casa, un trazo de terreno, deshacer y rehacer. «ms» es lo que tarda la llamada; «pico» el peor
##   de los 4 cuadros siguientes (lo diferido: trincheras, nodos liberados); «rehechos» los nodos de objetos
##   que se volvieron a crear (los hijos de «Objects» con otro identificador de instancia);
## - el creador quieto: cuadros/s y llamadas de dibujo a la distancia normal y con el mapa entero;
## - con --play: el tiempo hasta que la partida queda armada (MapLab) con ese mapa.
## Imprime «[MEASURE] n=<objetos> <clave> = <valor>».

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: String = "res://content/maps/play/map_play.tscn"
const MAP_ID: String = "medida_jug186"
const FPS_FRAMES: int = 120
const PEAK_FRAMES: int = 4

var _counts: Array[int] = [0, 100, 500, 1000]
var _play: bool = false
var _size: int = 512
var _n: int = 0
var _editor: MapEditor


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var arg := args[i]
		if arg == "--play":
			_play = true
		elif arg == "--size" and i + 1 < args.size():
			_size = int(args[i + 1])
		elif arg.contains(",") or (arg.is_valid_int() and (i == 0 or args[i - 1] != "--size")):
			_counts.clear()
			for part in arg.split(","):
				_counts.append(int(part))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for n in _counts:
		_n = n
		await _measure_count(n)
	DirAccess.remove_absolute(MapData.path_for(MAP_ID))
	quit(0)


func _measure_count(n: int) -> void:
	_editor = EDITOR_SCENE.instantiate()
	root.add_child(_editor)
	await physics_frame
	await process_frame
	var data := _build_map(n)
	var t0 := Time.get_ticks_usec()
	_editor.open_map(data)
	_report("open_ms", _ms(t0))
	_report("objects", _editor.map.objects.size())
	_report("object_nodes", _objects().get_child_count())
	_editor.camera.center_on(Vector3.ZERO)
	_editor.camera.distance = TacticalCamera.DEFAULT_DISTANCE
	await _settle()
	var ed := _editor
	# --- Operaciones ---------------------------------------------------------------------------
	ed.select_tool(MapEditor.Tool.PLACE_OBJECT)
	# Las lambdas copian las variables locales: lo colocado vuelve en un diccionario.
	var got := {}
	await _op("place_tree", func() -> void: got["tree"] = ed.place_object(Vector3(3, 0, 4), "tree", 0.0))
	await _op("place_house", func() -> void: got["house"] = ed.place_object(Vector3(-14, 0, 18), MapObjectCatalog.HOUSE_ID, 0.0))
	await _op("fence_line_20m", func() -> void: ed.place_fence_line(Vector3(10, 0, -12), Vector3(30, 0, -12)))
	ed.select_tool(MapEditor.Tool.ROAD_LINE)
	await _op("road_3pts", func() -> void:
		ed.add_road_point(Vector3(-30, 0, -30))
		ed.add_road_point(Vector3(0, 0, -36))
		ed.add_road_point(Vector3(30, 0, -30))
		ed.finish_road())
	ed.choose_road("")
	ed.select_tool(MapEditor.Tool.SELECT)
	for label: String in ["tree", "house"]:
		var item: MapData.MapObject = got.get(label)
		if item == null:
			continue
		ed.select_ids([item.object_id])
		await _op("select_" + label, func() -> void: ed.select_object_at(Vector3(item.x, 0, item.z)))
		await _op("move_" + label, func() -> void: ed.move_selected(Vector3(item.x + 4, 0, item.z + 2)))
		await _op("rotate_" + label, func() -> void: ed.rotate_selected(30.0))
		await _op("copy_" + label, func() -> void: ed.duplicate_selection())
		ed.select_ids([item.object_id])
		await _op("delete_" + label, func() -> void: ed.delete_selected())
		await _op("undo_delete_" + label, func() -> void: ed.undo())
		await _op("redo_delete_" + label, func() -> void: ed.redo())
		await _op("undo_again_" + label, func() -> void: ed.undo())
	# Grupo de 10 objetos (fotos del mapa en el historial) y dispersión.
	var group: Array = []
	for item in ed.map.objects:
		if item.definition_id == "tree" and group.size() < 10:
			group.append(item.object_id)
	if group.size() == 10:
		ed.select_ids(group)
		await _op("group_move_10", func() -> void: ed.move_selection_by(Vector3(2, 0, 0)))
		await _op("group_delete_10", func() -> void: ed.delete_selection())
		await _op("undo_group_delete_10", func() -> void: ed.undo())
	ed.select_tool(MapEditor.Tool.SCATTER)
	await _op("scatter_stroke", func() -> void:
		ed.begin_paint(Vector3(-40, 0, -40))
		ed.paint(Vector3(-40, 0, -40), 0.5)
		ed.end_paint())
	await _op("undo_scatter", func() -> void: ed.undo())
	ed.select_tool(MapEditor.Tool.RAISE)
	await _op("terrain_stroke", func() -> void:
		ed.begin_paint(Vector3(40, 0, 40))
		ed.paint(Vector3(40, 0, 40), 0.2)
		ed.end_paint())
	await _op("undo_terrain", func() -> void: ed.undo())
	# --- Piezas sueltas (para saber qué pesa en los cuadros siguientes) ------------------------
	_time_piece("hud_refresh_layers", func() -> void: ed.hud.refresh_layers())
	_time_piece("hud_history_list", func() -> void: ed.hud._refresh_history_list())
	_time_piece("hud_selection_changed", func() -> void: ed.hud.on_selection_changed())
	_time_piece("terrain_cutouts", func() -> void: ed._apply_terrain_cutouts())
	_time_piece("rebuild_trenches", func() -> void: ed.roads.rebuild_trenches())
	_time_piece("objects_sync_nothing_changed", func() -> void: ed._refresh_objects())
	_time_piece("layer_visibility", func() -> void: ed._apply_layer_visibility())
	await _settle()
	# --- Quieto --------------------------------------------------------------------------------
	ed.select_tool(MapEditor.Tool.SELECT)
	ed.clear_selection()
	await _settle()
	_report("idle_near_fps", await _fps())
	_report("idle_near_draw_calls", _draw_calls())
	ed.toggle_overview()
	await _settle()
	_report("idle_overview_fps", await _fps())
	_report("idle_overview_draw_calls", _draw_calls())
	ed.toggle_overview()
	# 300 colocaciones seguidas sin dejar pasar un cuadro (como un script o una prueba); después del creador
	# quieto (quedan 100: el historial guarda 200 pasos).
	ed.select_tool(MapEditor.Tool.PLACE_OBJECT)
	await _op("place_300_in_a_row", func() -> void:
		for k in 300:
			ed.place_object(Vector3(-45 + (k % 20) * 2.0, 0, -20 + (k / 20) * 2.0), "sandbags_short", 0.0))
	await _op("undo_300", func() -> void:
		for k in 300:
			ed.undo())
	if _play:
		await _measure_play()
	_editor.queue_free()
	await process_frame
	await process_frame


## Mapa de `_size` m con `n` objetos repartidos: uno de cada diez es casa; los demás, árboles, muros y sacos.
func _build_map(n: int) -> MapData:
	var data := MapData.create(_size, MAP_ID)
	var rng := RandomNumberGenerator.new()
	rng.seed = 186
	var half := data.half_size() - 30.0
	var kinds: Array[String] = ["tree", "tree", "concrete_wall", "sandbags"]
	for k in n:
		var point := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		# El centro queda libre para las operaciones medidas.
		if absf(point.x) < 50.0 and absf(point.z) < 50.0:
			point.x += 100.0 * signf(point.x if point.x != 0.0 else 1.0)
		if k % 10 == 0:
			_editor.house_seed = k + 1
			var house := data.add_object(MapObjectCatalog.HOUSE_ID, point, rng.randf_range(0, 360), _editor.new_house_params())
			house.y = MapObjectBuilder.auto_base_height(data, house)
		else:
			data.add_object(kinds[k % kinds.size()], point, rng.randf_range(0, 360))
	return data


func _op(label: String, action: Callable) -> void:
	var before := _instance_ids()
	var nodes_before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var t0 := Time.get_ticks_usec()
	action.call()
	var call_ms := _ms(t0)
	var peak := 0.0
	for i in PEAK_FRAMES:
		var f0 := Time.get_ticks_usec()
		await process_frame
		peak = maxf(peak, _ms(f0))
	var after := _instance_ids()
	var rebuilt := 0
	for id: int in after:
		if not before.has(id):
			rebuilt += 1
	_report(label, "%.2f ms · pico %.2f ms · rehechos %d · nodos %+d" % [call_ms, peak, rebuilt,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - nodes_before)])


func _time_piece(label: String, action: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	action.call()
	_report("piece_" + label + "_ms", _ms(t0))


func _measure_play() -> void:
	var map := _editor.map
	_editor.save_map(MAP_ID)
	MapLab.map_path = MapData.path_for(MAP_ID)
	MapLab.pending_map = map
	var packed: PackedScene = load(PLAY_SCENE)
	var t0 := Time.get_ticks_usec()
	var play := packed.instantiate()
	root.add_child(play)
	var ready_ms := _ms(t0)
	await process_frame
	var first_ms := _ms(t0)
	var worst := 0.0
	for i in 30:
		var f0 := Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, _ms(f0))
	_report("play_ready_ms", ready_ms)
	_report("play_first_frame_ms", first_ms)
	_report("play_worst_frame_next_30_ms", snappedf(worst, 0.01))
	play.queue_free()
	await process_frame


func _objects() -> Node:
	return _editor.get_node("Objects")


func _instance_ids() -> Dictionary:
	var ids := {}
	for child in _objects().get_children():
		ids[child.get_instance_id()] = true
	return ids


func _settle() -> void:
	for i in 10:
		await process_frame


func _fps() -> float:
	var t0 := Time.get_ticks_usec()
	for i in FPS_FRAMES:
		await process_frame
	return snappedf(FPS_FRAMES / ((Time.get_ticks_usec() - t0) / 1000000.0), 0.1)


func _draw_calls() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


func _ms(t0: int) -> float:
	return snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.01)


func _report(key: String, value: Variant) -> void:
	print("[MEASURE] n=%d %s = %s" % [_n, key, str(value)])

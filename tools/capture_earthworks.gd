extends SceneTree

## JUG-176: también de cerca (cruce, T, dentro de la curva) y el creador de cerca.
## JUG-175 (C-12, D386): fotos de las obras de tierra del creador: en el creador (bandas) y en la partida (ya
## cavadas), con un soldado en el pozo de la ametralladora. Las trincheras van trazadas como caminos.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_earthworks.gd -- <carpeta>

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ZIGZAG_AT: Vector3 = Vector3(0, 0, -6)
const MG_AT: Vector3 = Vector3(-10, 0, 10)
const RIFLE_AT: Vector3 = Vector3(10, 0, 10)

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _map() -> MapData:
	var map := MapData.create(128, "captura_trincheras")
	map.add_spawn("A", MG_AT + Vector3(-1.2, 0, 6), 180.0, 1)
	# Trincheras trazadas con la herramienta de caminos: un zigzag en dos (se unen por la punta), una curva que
	# llega en T y otra que lo cruza en X.
	var lines: Array = [
		[Vector2(-14, -5), Vector2(-5, -8), Vector2(4, -5)],
		[Vector2(4, -5), Vector2(13, -8)],
		[Vector2(-2, 3), Vector2(0, -1), Vector2(-0.5, -6.3)],
		[Vector2(9, -14), Vector2(9.5, 1)],
	]
	for line: Array in lines:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(point)
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points)
	for preset: Array in [["position_mg", MG_AT], ["position_rifle", RIFLE_AT]]:
		for entry: Dictionary in MapEditor.position_entries(preset[0]):
			var at: Vector3 = preset[1]
			map.add_object(entry["definition_id"], at + Vector3(float(entry["dx"]), 0, float(entry["dz"])), float(entry["yaw_degrees"]),
				entry["params"])
	return map


func _run() -> void:
	_out_dir = OS.get_cmdline_user_args()[0]
	# En el creador.
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	editor.open_map(_map())
	for i in 30:
		await physics_frame
	var camera := Camera3D.new()
	camera.fov = 50.0
	editor.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(0, 26, 30), Vector3(0, 0, 2))
	await _save("earthworks_editor.png")
	camera.look_at_from_position(Vector3(-3, 6, 4), Vector3(2, -0.5, -6))
	await _save("earthworks_editor_close.png")
	editor.queue_free()
	await physics_frame
	# En la partida.
	MapLab.pending_map = _map()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	# Hasta que la navegación entra en el pozo (el horneado corre en otro hilo).
	var probe := MG_AT + Vector3(-1.2, 0, 0)
	probe.y = lab.map.height_at(probe) - Trench.DEPTH
	for i in 6000:
		await physics_frame
		var closest := NavigationServer3D.map_get_closest_point(lab.navigation_region.get_navigation_map(), probe)
		if absf(closest.y - probe.y) < 0.4:
			break
	var soldier := lab.player_units[0]
	var spot := MG_AT + Vector3(-1.2, 0, 0)
	spot.y = lab.map.height_at(spot) - Trench.DEPTH
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, soldier.faction_id,
		[soldier.entity_id] as Array[String], spot))
	for i in 60 * 20:
		await physics_frame
		if i > 30 and not soldier.locomotion.is_moving:
			break
	var view := Camera3D.new()
	view.fov = 50.0
	lab.add_child(view)
	view.make_current()
	view.look_at_from_position(Vector3(0, 26, 30), Vector3(0, 0, 2))
	await _save("earthworks_play.png")
	view.look_at_from_position(MG_AT + Vector3(4, 4, -9), MG_AT + Vector3(-1, -0.5, 0))
	await _save("earthworks_mg.png")
	view.look_at_from_position(ZIGZAG_AT + Vector3(-12, 5, -8), ZIGZAG_AT + Vector3(-3, -0.8, 0))
	await _save("earthworks_zigzag.png")
	# JUG-176: de cerca, el cruce (X) y la T, y la curva desde el fondo.
	view.look_at_from_position(Vector3(14, 3.5, -2), Vector3(9.2, -0.8, -6.5))
	await _save("earthworks_cross.png")
	view.look_at_from_position(Vector3(-4, 3.2, 4), Vector3(-0.5, -0.8, -5))
	await _save("earthworks_tee.png")
	# JUG-177: la punta del zigzag y el fondo con barro y charcos.
	view.look_at_from_position(Vector3(16.5, 2.6, -11.5), Vector3(12.5, -0.8, -8))
	await _save("earthworks_end.png")
	view.look_at_from_position(Vector3(-11.5, lab.map.height_at(Vector3(-11.5, 0, -5.8)) - 0.45, -5.8), Vector3(-5, -0.7, -8))
	await _save("earthworks_inside.png")
	print("[EW] trincheras del creador %d; soldado a %.2f m bajo el suelo" % [lab.author_trenches.size(),
		lab.map.height_at(soldier.global_position) - soldier.global_position.y])
	quit()


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

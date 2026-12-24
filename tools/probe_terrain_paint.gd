extends SceneTree

## JUG-103: mide cuánto tarda cada paso del pincel de terreno junto a la pared de una casa en el
## creador de mapas (el usuario vio que el juego se congelaba). Uso:
## Godot --headless --path . --script res://tools/probe_terrain_paint.gd -- [tamaño] [casas]

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var size := int(args[0]) if args.size() > 0 else 128
	var houses := int(args[1]) if args.size() > 1 else 1
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	editor.new_map(size, "probe_paint")
	var first: MapData.MapObject = null
	for i in houses:
		var at := Vector3(-size * 0.35 + (i % 4) * 22.0, 0, -size * 0.35 + (i / 4) * 22.0) if houses > 1 else Vector3.ZERO
		var item := editor.place_object(at, MapObjectCatalog.HOUSE_ID, 0.0)
		if first == null:
			first = item
	await physics_frame
	var tc := Time.get_ticks_usec()
	editor.terrain._update_collision()
	print("[PROBE] colisión con recortes: %.1f ms, %d caras de parche" % [(Time.get_ticks_usec() - tc) / 1000.0, editor.terrain.patch_faces().size() / 3])
	tc = Time.get_ticks_usec()
	await process_frame
	print("[PROBE] un fotograma tras rehacerla: %.1f ms" % ((Time.get_ticks_usec() - tc) / 1000.0))
	tc = Time.get_ticks_usec()
	await process_frame
	print("[PROBE] el siguiente: %.1f ms" % ((Time.get_ticks_usec() - tc) / 1000.0))
	var half := MapObjectBuilder.footprint_half(first)
	var edge := Vector3(first.x + half.x + 0.8, 0, first.z)
	for tool: int in [MapEditor.Tool.RAISE, MapEditor.Tool.LOWER]:
		editor.select_tool(tool)
		editor.radius = 3.0
		editor.strength = 4.0
		var t0 := Time.get_ticks_usec()
		editor.begin_paint(edge)
		var worst := 0
		for k in 20:
			var t := Time.get_ticks_usec()
			editor.paint(edge, 1.0 / 60.0)
			worst = maxi(worst, Time.get_ticks_usec() - t)
			await process_frame
		var t_end := Time.get_ticks_usec()
		editor.end_paint()
		var end_cost := Time.get_ticks_usec() - t_end
		await physics_frame
		print("[PROBE] mapa %d m, %d casas, %s: peor paso %.1f ms, fin del trazo %.1f ms, total %.1f ms" % [size, houses,
			MapEditor.Tool.keys()[tool], worst / 1000.0, end_cost / 1000.0, (Time.get_ticks_usec() - t0) / 1000.0])
	editor.queue_free()
	await process_frame
	quit()

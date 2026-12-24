extends SceneTree

## JUG-104: abre un mapa guardado como lo hace «Probar» del creador (valida y luego la partida) e
## imprime los problemas y cuánto tarda. Uso:
## Godot --path . --script res://tools/probe_play_map.gd -- <id del mapa> [pit]
## Ojo: «Probar» guarda el mapa (sin «pit», igual que estaba; con «pit», como probe_pit, que se borra).

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var map_id := args[0] if args.size() > 0 else "nuevo"
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	var t := Time.get_ticks_msec()
	editor.open_map(MapData.load_file(MapData.path_for(map_id)))
	print("[PROBE] abierto en %d ms; objetos %d" % [Time.get_ticks_msec() - t, editor.map.objects.size()])
	for item in editor.map.objects:
		if MapObjectBuilder.is_building(item):
			print("[PROBE] %s y=%.2f exposición %.2f" % [item.object_id, item.y, MapObjectBuilder.max_exposure(editor.map, item)])
	# Con «pit»: un hoyo hondo junto a la pared este de la primera casa (sin guardar el mapa).
	if args.has("pit"):
		for item in editor.map.objects:
			if MapObjectBuilder.is_building(item):
				var half := MapObjectBuilder.footprint_half(item)
				var at := Vector3(item.x + half.x + 1.2, 0, item.z)
				editor.select_tool(MapEditor.Tool.LOWER)
				editor.radius = 2.5
				editor.strength = 6.0
				editor.begin_paint(at)
				for k in 14:
					editor.paint(at, 0.1)
				editor.end_paint()
				print("[PROBE] hoyo junto a %s: exposición %.2f" % [item.object_id, MapObjectBuilder.max_exposure(editor.map, item)])
				break
		# Nunca sobre el mapa del usuario: «Probar» guarda con el nombre del campo de texto.
		editor.map.map_id = "probe_pit"
		if editor._name_edit != null:
			editor._name_edit.text = "probe_pit"
	print("[PROBE] validar: %s; avisos: %d" % [editor.validate(), editor.warnings().size()])
	t = Time.get_ticks_msec()
	var problems := editor.play()
	print("[PROBE] play() -> %s" % [problems])
	for k in 240:
		await process_frame
	if args.has("pit"):
		DirAccess.remove_absolute(MapData.path_for("probe_pit"))
	print("[PROBE] escena actual: %s tras %d ms" % [current_scene.name if current_scene != null else "(ninguna)", Time.get_ticks_msec() - t])
	quit()

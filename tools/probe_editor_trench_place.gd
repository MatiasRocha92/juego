extends SceneTree

## JUG-188: ¿cuánto se congela el creador al colocar un objeto cuando el mapa tiene trincheras y caminos? (el
## usuario: «cada vez que coloco cualquier objeto se freeza el juego por 1 segundo»). Mapa de 512 m con trincheras
## largas, caminos y objetos; se colocan objetos lejos y cerca de las trincheras y se mide el cuadro más largo
## de los que siguen (la rehechura de trincheras va en diferido).
## Uso: Godot --path . --script res://tools/probe_editor_trench_place.gd [-- --no-trenches]

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _map() -> MapData:
	var map := MapData.create(512, "jug188_trincheras")
	map.add_spawn("A", Vector3(-100, 0, 100), 180.0, 1)
	for n in (0 if OS.get_cmdline_user_args().has("--no-trenches") else 6):
		var z := -150.0 + n * 50.0
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], PackedVector2Array([Vector2(-180, z), Vector2(-60, z + 15), Vector2(60, z - 10), Vector2(180, z)]))
	if not OS.get_cmdline_user_args().has("--no-trenches"):
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], PackedVector2Array([Vector2(0, -180), Vector2(10, 0), Vector2(0, 180)]))
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(-200, -175), Vector2(200, -170)]))
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-120, -200), Vector2(-110, 200)]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 188
	for k in 400:
		map.add_object("tree" if k % 2 == 0 else "sandbags", Vector3(rng.randf_range(-230, 230), 0, rng.randf_range(-230, 230)), rng.randf_range(0, 360), {})
	return map


func _run() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await process_frame
	editor.open_map(_map())
	for i in 60:
		await process_frame
	for spot: Array in [["lejos", Vector3(215, 0, 215)], ["cerca", Vector3(30, 0, -48)], ["lejos2", Vector3(-215, 0, 215)], ["cerca2", Vector3(-30, 0, 2)]]:
		var start := Time.get_ticks_usec()
		editor.place_object(spot[1], "tree", 0.0)
		var call_ms := (Time.get_ticks_usec() - start) / 1000.0
		var worst := 0.0
		for i in 6:
			var t := Time.get_ticks_usec()
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		print("[TRP] colocar árbol %s: llamada %.1f ms, peor cuadro siguiente %.1f ms" % [spot[0], call_ms, worst])
	quit()

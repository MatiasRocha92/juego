extends SceneTree

## JUG-177: costo por cuadro cuando caen bombas sobre las trincheras (el usuario: «el rendimiento cuando cae una
## bomba en la trinchera baja muchísimo»). Mapa de trincheras del creador, espera a que todo esté listo, tira
## cargas sobre las trincheras y mide el cuadro más largo y la suma de los cuadros de más de 20 ms.
## Uso: Godot --path . --script res://tools/profile_trench_blast.gd [-- --sync]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELLS: Array[ExplosiveDefinition] = [
	preload("res://content/definitions/weapons/explosive_mortar_82.tres"),
	preload("res://content/definitions/weapons/explosive_artillery_152.tres"),
]
const TARGETS: Array[Vector3] = [Vector3(40, 0, -40), Vector3(-5, 0, -8), Vector3(9.2, 0, -6), Vector3(0, 0, -1), Vector3(-10, 0, 10)]


func _initialize() -> void:
	_run.call_deferred()


func _map() -> MapData:
	var map := MapData.create(128, "perfil_trincheras")
	map.add_spawn("A", Vector3(-20, 0, 20), 180.0, 1)
	var lines: Array = [
		[Vector2(-14, -5), Vector2(-5, -8), Vector2(4, -5)],
		[Vector2(4, -5), Vector2(13, -8)],
		[Vector2(-2, 3), Vector2(0, -1), Vector2(-0.5, -6.3)],
		[Vector2(9, -14), Vector2(9.5, 1)],
		[Vector2(-30, 20), Vector2(-10, 25), Vector2(10, 18), Vector2(30, 24)],
	]
	for line: Array in lines:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(point)
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points)
	for entry: Dictionary in MapEditor.position_entries("position_mg"):
		map.add_object(entry["definition_id"], Vector3(-10, 0, 10) + Vector3(float(entry["dx"]), 0, float(entry["dz"])),
			float(entry["yaw_degrees"]), entry["params"])
	return map


func _run() -> void:
	if OS.get_cmdline_user_args().has("--sync"):
		TrenchService.async_builds = false
	MapLab.pending_map = _map()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	for i in 240:
		await process_frame
	var idle := await _measure(60)
	print("[BLAST] quieto: máx %.1f ms, media %.1f ms" % [idle.x, idle.y])
	for shell in SHELLS:
		for target in TARGETS:
			var bakes_before := lab.nav_rebakes
			var solid_usec := lab.solids.build_usec
			var solid_chunks := lab.solids.chunks_built
			var t0 := Time.get_ticks_usec()
			lab.explosions.detonate(shell, lab.map.on_ground(target))
			var call_ms := (Time.get_ticks_usec() - t0) / 1000.0
			var after := await _measure(90)
			print("[BLAST] %s en %s: detonate %.1f ms; luego máx %.1f ms, media %.1f ms, %d cuadros > 20 ms" % [
				shell.resource_path.get_file().get_basename(), target, call_ms, after.x, after.y, int(after.z)])
			print("        sólidos %d trozos %.1f ms; horneados %d, último lanzamiento %.1f ms; peor cuadro: %s" % [lab.solids.chunks_built - solid_chunks, (lab.solids.build_usec - solid_usec) / 1000.0, lab.nav_rebakes - bakes_before, lab.last_bake_call_usec / 1000.0, worst_parts])
	quit()


## Durante `frames` cuadros: (máx ms, media ms, cuadros de más de 20 ms).
var worst_parts: String = ""


func _measure(frames: int) -> Vector3:
	var last := Time.get_ticks_usec()
	var worst := 0.0
	var total := 0.0
	var slow := 0
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		if ms > worst:
			worst_parts = "proceso %.1f, física %.1f, navegación %.1f" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0]
		worst = maxf(worst, ms)
		total += ms
		slow += 1 if ms > 20.0 else 0
	return Vector3(worst, total / frames, slow)

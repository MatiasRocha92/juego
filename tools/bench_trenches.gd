extends SceneTree

## JUG-319: costo de las trincheras con ventana: mapa de 192 m con o sin una red de trincheras (unos 330 m), quieto y
## mirando la red de cerca y de lejos; una que se cava; y bombas (82 y 155 mm) sobre ellas.
## Uso: Godot --resolution 1920x1080 --path . --script res://tools/bench_trenches.gd -- [sin] [refugios] [precario]
## JUG-320: con «refugios», toda la red reforzada con tablas y troncos y 10 refugios hechos; y uno que se arma durante la medida.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")

var _lab: MapLab
var _worst: String = ""


func _initialize() -> void:
	_run.call_deferred()


static func network() -> Array:
	var lines: Array = []
	for row in 3:
		var line: Array = []
		for n in 13:
			line.append(Vector2(-48.0 + n * 8.0, -20.0 + row * 18.0 + (3.0 if n % 2 == 0 else -3.0)))
		lines.append(line)
	lines.append([Vector2(-16, -17), Vector2(-13, -8), Vector2(-16, 1)])
	lines.append([Vector2(16, -17), Vector2(19, -8), Vector2(16, 1)])
	lines.append([Vector2(0, 1), Vector2(3, 10), Vector2(0, 19)])
	return lines


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var without := OS.get_cmdline_user_args().has("sin")
	var map := MapData.create(192, "medida_trincheras")
	map.add_spawn("A", Vector3(-20, 0, 60), 180.0, 1)
	if not without:
		for line: Array in network():
			var points := PackedVector2Array()
			for p: Vector2 in line:
				points.append(p)
			map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points).trench_braced = OS.get_cmdline_user_args().has("refugios")
	MapLab.pending_map = map
	var t0 := Time.get_ticks_msec()
	change_scene_to_packed(PLAY_SCENE)
	for i in 2000:
		await process_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	_lab = current_scene as MapLab
	print("[TRI] listo en %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if OS.get_cmdline_user_args().has("refugios"):
		var made := 0
		for n in 40:
			if made < 10 and _lab.shelters.place_built(_lab.shelters.plan_at(Vector3(-45.0 + (n % 13) * 7.6, 0, -22.0 + 18.0 * (n / 13)), _kind())) != null:
				made += 1
		print("[TRI] refugios ", made)
	var camera := Camera3D.new()
	camera.fov = 45.0
	_lab.add_child(camera)
	camera.make_current()
	await create_timer(6.0).timeout
	for view: Array in [["lejos", Vector3(0, 55, 60), Vector3(0, 0, 0)], ["cerca", Vector3(-10, 12, 12), Vector3(-4, 0, 0)]]:
		camera.look_at_from_position(view[1], view[2])
		await create_timer(0.5).timeout
		await _measure("quieto " + str(view[0]), 2.5)
	if OS.get_cmdline_user_args().has("partes"):
		for step: String in ["sin sombras", "sin mallas", "sin cortes"]:
			if step == "sin cortes":
				for chunk: MeshInstance3D in _lab.terrain._chunks.values():
					(chunk.material_override as ShaderMaterial).set_shader_parameter("cut_count", 0)
					(chunk.material_override as ShaderMaterial).set_shader_parameter("has_cut_mask", false)
			for node in _lab.navigation_region.find_children("Mesh*", "MeshInstance3D", true, false):
				if step == "sin sombras":
					(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif step == "sin mallas":
					(node as MeshInstance3D).visible = false
			await create_timer(0.5).timeout
			await _measure(step, 2.5)
		quit()
		return
	if without:
		# Las mismas bombas en el campo liso: lo que cuesta la explosión sola.
		camera.look_at_from_position(Vector3(-10, 30, 32), Vector3(0, 0, 0))
		await _bombs()
		quit()
		return
	if OS.get_cmdline_user_args().has("refugios"):
		camera.look_at_from_position(Vector3(-10, 22, 58), Vector3(0, 0, 34))
		var first := _lab.trenches.add_trench(PackedVector3Array([Vector3(-20, 0, 50), Vector3(20, 0, 50)]))
		first.dig_all()
		_lab.trenches.mark_dirty(first)
		await create_timer(1.5).timeout
		var stub := _lab.shelters.place(_lab.shelters.plan_at(Vector3(0, 0, 47), _kind()))
		stub.dig_all()
		_lab.trenches.mark_dirty(stub)
		_build(stub)
		await _measure("armar un refugio", 6.0)
	# Una nueva: se cava de punta a punta en 4 s.
	camera.look_at_from_position(Vector3(-10, 22, 58), Vector3(0, 0, 34))
	var line := PackedVector3Array()
	for p: Vector2 in [Vector2(-20, 34), Vector2(-8, 38), Vector2(4, 34), Vector2(16, 38)]:
		line.append(_lab.map.on_ground(Vector3(p.x, 0, p.y)))
	var trench := _lab.trenches.add_trench(line)
	_dig(trench)
	await _measure("cavar 38 m", 6.0)
	camera.look_at_from_position(Vector3(-10, 30, 32), Vector3(0, 0, 0))
	var bakes := _lab.nav_rebakes
	await _bombs()
	print("[TRI] horneados %d · lanzar el último %.1f ms" % [_lab.nav_rebakes - bakes, _lab.last_bake_call_usec / 1000.0])
	quit()


func _bombs() -> void:
	for shell: ExplosiveDefinition in [MORTAR_82, ARTILLERY_155]:
		for at: Vector3 in [Vector3(-28, 0, 1), Vector3(12, 0, -3), Vector3(-12, 0, -18)]:
			var start := Time.get_ticks_usec()
			_lab.explosions.detonate(shell, _lab.map.on_ground(at))
			var call_ms := (Time.get_ticks_usec() - start) / 1000.0
			await _measure("%s (llamada %.1f ms)" % [shell.resource_path.get_file().get_basename(), call_ms], 2.5)


func _build(stub: Trench) -> void:
	while not _lab.shelters.build(stub, 1.0 / 300.0):
		await physics_frame


func _dig(trench: Trench) -> void:
	for step in 40:
		for k in trench.section_count():
			_lab.trenches.dig(trench, k, Trench.DEPTH / 40.0)
		await create_timer(0.1).timeout


func _measure(label: String, seconds: float) -> void:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var times := PackedFloat32Array()
	var gpu := 0.0
	var last := Time.get_ticks_usec()
	var until := last + int(seconds * 1e6)
	while last < until:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		last = now
	var sorted := times.duplicate()
	sorted.sort()
	var slow := 0
	for t in times:
		slow += 1 if t > 20.0 else 0
	print("[TRI] %-34s cuadros %4d · mediana %5.1f ms · p99 %5.1f · peor %5.1f · >20 ms: %d · placa %.2f ms · caras %dk · dibujos %d" % [label,
		times.size(), sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.99)], sorted[-1], slow, gpu / times.size(),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## JUG-321: con «precario», los refugios son de ese tipo.
func _kind() -> String:
	return "dugout" if OS.get_cmdline_user_args().has("precario") else "logs"

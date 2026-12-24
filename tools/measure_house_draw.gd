extends SceneTree

## JUG-189: coste de dibujo de casas y objetos en el creador y en la partida.
## Uso (con ventana; sin vsync):
##   Godot --resolution 1600x900 --path . --script res://tools/measure_house_draw.gd -- --mode editor|play
##        [--houses 20] [--props 300] [--size 512] [--out logs/jug189] [--tag nombre] [--frames 240] [--no-shadows] [--no-proxy]
## Mapa plano de `--size` m con las casas en una cuadrícula de 40 m alrededor del centro (semillas 1…N,
## giros fijos) y `--props` objetos variados (un tercio árboles) repartidos fuera de las casas.
## Vistas:
## - creador: «cerca» (34 m sobre la primera casa), «media» (200 m, 60°) y «todo» (Ver todo el mapa);
## - partida: «cerca» (34 m sobre la primera casa) y «lejos» (75 m, el máximo de la partida).
## Por vista: cuadros/s y ms por cuadro (reloj de pared, media de `--frames`), llamadas de dibujo, primitivas,
## objetos dibujados, tiempo de dibujo de CPU y GPU (Viewport medido). Con `--out` guarda una captura por vista.
## Imprime «[DRAW] vista: …».

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const PROP_KINDS: Array[String] = ["tree", "sandbags", "low_wall", "tree", "concrete_block", "crate", "fence_boards",
	"tree", "concrete_wall", "fence_sheet", "dragon_tooth", "czech_hedgehog"]

var _mode: String = "editor"
var _houses: int = 20
var _props: int = 300
var _size: int = 512
var _out: String = ""
var _tag: String = ""
var _frames: int = 240
var _first_house: Vector3 = Vector3.ZERO
var _no_shadows: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _parse() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		var value: String = args[i + 1] if i + 1 < args.size() else ""
		match args[i]:
			"--mode": _mode = value; i += 1
			"--houses": _houses = int(value); i += 1
			"--props": _props = int(value); i += 1
			"--size": _size = int(value); i += 1
			"--out": _out = value; i += 1
			"--tag": _tag = value; i += 1
			"--frames": _frames = int(value); i += 1
			"--no-shadows": _no_shadows = true
			"--no-proxy": HouseFarProxy.disabled = true
		i += 1


func _run() -> void:
	_parse()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var map := _make_map()
	print("[DRAW] modo %s, mapa %d m, casas %d, objetos %d (total %d), etiqueta «%s»" % [_mode, _size, _houses, _props,
		map.objects.size(), _tag])
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	if _mode == "play":
		await _run_play(map)
	else:
		await _run_editor(map)
	quit()


func _make_map() -> MapData:
	var map := MapData.create(_size, "medida_jug189")
	map.add_spawn("A", Vector3(-20, 0, map.half_size() - 20), 180.0, 4)
	map.add_spawn("B", Vector3(20, 0, -map.half_size() + 20), 0.0, 4)
	var columns := maxi(1, ceili(sqrt(float(_houses))))
	var houses: Array[Vector3] = []
	for k in _houses:
		var col := k % columns
		var row := k / columns
		var p := Vector3((col - (columns - 1) * 0.5) * 40.0, 0, (row - (columns - 1) * 0.5) * 40.0)
		houses.append(p)
		map.add_object(MapObjectCatalog.HOUSE_ID, p, float((k * 37) % 90), {"seed": k + 1})
	if not houses.is_empty():
		_first_house = houses[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 189
	var half := map.half_size() - 10.0
	var placed := 0
	var tries := 0
	while placed < _props and tries < _props * 50:
		tries += 1
		var p := Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
		var clear := true
		for h in houses:
			if Vector2(p.x - h.x, p.z - h.z).length() < 12.0:
				clear = false
				break
		if not clear:
			continue
		map.add_object(PROP_KINDS[placed % PROP_KINDS.size()], p, rng.randf_range(0, 180))
		placed += 1
	return map


func _run_editor(map: MapData) -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	await physics_frame
	await process_frame
	var t0 := Time.get_ticks_usec()
	editor.open_map(map)
	print("[DRAW] abrir el mapa: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	_report_nodes(editor)
	var cam: TacticalCamera = editor.camera
	cam.rotation.y = 0.0
	cam.center_on(_first_house)
	cam.distance = TacticalCamera.DEFAULT_DISTANCE
	await _measure("creador_cerca")
	cam.distance = 200.0
	cam.center_on(Vector3.ZERO)
	await _measure("creador_media")
	editor.view_whole_map()
	await _measure("creador_todo")


func _run_play(map: MapData) -> void:
	MapLab.pending_map = map
	var t0 := Time.get_ticks_usec()
	change_scene_to_packed(PLAY_SCENE)
	for i in 3000:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	print("[DRAW] cargar la partida: %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var lab := current_scene as MapLab
	_report_nodes(lab)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 4000:
		await process_frame
	var cam := lab.tactical_camera
	cam.rotation.y = 0.0
	cam.center_on(_first_house)
	cam.distance = TacticalCamera.DEFAULT_DISTANCE
	await _measure("partida_cerca")
	cam.center_on(Vector3.ZERO)
	cam.distance = TacticalCamera.MAX_DISTANCE
	await _measure("partida_lejos")


func _report_nodes(scene: Node) -> void:
	var meshes := scene.find_children("*", "MeshInstance3D", true, false).size()
	var bodies := scene.find_children("*", "StaticBody3D", true, false).size()
	print("[DRAW] nodos: %d MeshInstance3D, %d StaticBody3D" % [meshes, bodies])


func _measure(label: String) -> void:
	if _no_shadows:
		for light in root.find_children("*", "DirectionalLight3D", true, false):
			(light as DirectionalLight3D).shadow_enabled = false
	# Se deja asentar (sombras, sombreadores, rango de vista).
	for i in 60:
		await process_frame
	var vp := root.get_viewport_rid()
	var total_ms := 0.0
	var worst := 0.0
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0.0
	var prims := 0.0
	var objects := 0.0
	var last := Time.get_ticks_usec()
	for i in _frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		total_ms += ms
		worst = maxf(worst, ms)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var n := float(_frames)
	var active := 0
	var proxies := 0
	var rebuilds := 0
	var pending := 0
	for building in root.find_children("*", "Building", true, false):
		var proxy := HouseFarProxy.of(building)
		if proxy == null:
			continue
		proxies += 1
		rebuilds += proxy.rebuilds
		active += 1 if proxy.is_active() else 0
		pending += 1 if proxy._pending else 0
	print("[DRAW] %s: sustitutos %d, activos %d, pendientes %d, rehechos %d" % [label, proxies, active, pending, rebuilds])
	print("[DRAW] %s: %.0f c/s, %.2f ms/cuadro (peor %.1f), llamadas %.0f, primitivas %.0f, objetos %.0f, dibujo CPU %.2f ms, GPU %.2f ms" % [
		label, 1000.0 * n / total_ms, total_ms / n, worst, draws / n, prims / n, objects / n, cpu / n, gpu / n])
	if not _out.is_empty():
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + _out))
		var image := root.get_texture().get_image()
		var file := "%s/%s_%dc%s.png" % [_out, label, _houses, ("_" + _tag) if not _tag.is_empty() else ""]
		image.save_png("res://" + file)
		print("[DRAW] captura %s" % file)

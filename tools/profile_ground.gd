extends SceneTree

## JUG-144: coste y aspecto del suelo. Abre el laboratorio de explosiones (pasto, asfalto, barro y tierra
## pintados), sin pasto alto, sin humo, y mide el GPU del viewport desde tres alturas. Con una carpeta,
## guarda también una captura de cada vista.
## Modos: `plain` (color liso, sin texturas), `downloaded` (las texturas descargadas, como antes) y
## `procedural` (los suelos procedurales equivalentes; por defecto).
## `layers=a,b,c,d`: estas cuatro capas (base, franja, disco oeste, disco junto a la casa) en vez del modo.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/profile_ground.gd -- [modo] [layers=…] [carpeta]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
## Equivalentes procedurales de las cuatro capas del laboratorio (pasto, asfalto, barro, tierra).
const PROCEDURAL: Array[String] = ["proc_grass", "proc_asphalt", "proc_mud", "proc_dirt_road"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var args := OS.get_cmdline_user_args()
	var mode := "procedural"
	var out_dir := ""
	var custom: Array[String] = []
	for a in args:
		if a.begins_with("layers="):
			for id in a.trim_prefix("layers=").split(","):
				custom.append(id)
			continue
		if a in ["plain", "downloaded", "procedural"]:
			mode = a
		elif a.contains("/") or a.contains("\\"):
			out_dir = a
	var map := MapLab.explosion_lab_map(mode != "plain")
	map.grass_density.fill(0)
	if mode == "procedural" and map.ground_layers.size() == PROCEDURAL.size():
		for k in PROCEDURAL.size():
			map.ground_layers[k] = PROCEDURAL[k]
	if custom.size() == 4 and map.ground_layers.size() == 4:
		map.ground_layers = custom
		mode = "_".join(custom).replace("proc_", "")
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	if lab == null:
		print("[PROF] no abrió el laboratorio")
		quit(1)
		return
	for unit in lab.player_units:
		unit.visible = false
	if not out_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(out_dir)
	print("[PROF] suelo %s: capas %s" % [mode, ", ".join(lab.map.ground_layers)])
	var vp := lab.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var cam := Camera3D.new()
	lab.add_child(cam)
	cam.make_current()
	var at := lab.map.on_ground(Vector3(-14, 0, 14))
	var views := {"cerca": [at + Vector3(-3, 2.5, 3), at + Vector3(2, 0, -2)],
		"media": [at + Vector3(-14, 10, 14), at + Vector3(0, 0, 0)],
		"rts": [at + Vector3(-35, 40, 35), at + Vector3(0, 0, 0)],
		"borde": [lab.map.on_ground(Vector3(-30, 0, 18)) + Vector3(0, 6, 8), lab.map.on_ground(Vector3(-30, 0, 4))],
		"camino": [lab.map.on_ground(Vector3(10, 0, 25)) + Vector3(-6, 5, 6), lab.map.on_ground(Vector3(14, 0, 25))]}
	for label: String in views:
		var pair: Array = views[label]
		cam.look_at_from_position(pair[0], pair[1], Vector3.UP)
		for f in 20:
			await process_frame
		var gpu := 0.0
		var cpu := 0.0
		var frames := 120
		for f in frames:
			var t0 := Time.get_ticks_usec()
			await process_frame
			cpu += (Time.get_ticks_usec() - t0) / 1000.0
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		print("[PROF] %s: GPU viewport %.2f ms; cuadro %.2f ms (%.0f fps)" % [label, gpu / frames, cpu / frames, 1000.0 * frames / cpu])
		if not out_dir.is_empty():
			await RenderingServer.frame_post_draw
			lab.get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%s.png" % [mode, label]))
	quit()

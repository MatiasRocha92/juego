extends SceneTree

## JUG-323: la partida con la cámara inclinada a mano, y lo que cuesta cada vista. Uso:
##   Godot --resolution 1920x1080 --path . --script res://tools/capture_camera_tilt.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MapSource := preload("res://tools/capture_bmis_hud.gd")
## [nombre, distancia, inclinación (NAN: la del zoom), centro].
const VIEWS: Array[Array] = [
	["normal", 34.0, NAN, Vector3(-4, 0, 26)],
	["persona", 12.0, 0.0, Vector3(-4, 0, 30)],
	["persona_atras", 34.0, 0.0, Vector3(-4, 0, 26)],
	["hacia_arriba", 12.0, -15.0, Vector3(-6, 0, -14)],
	["bajo", 34.0, 10.0, Vector3(-4, 0, 26)],
	["lejos", 75.0, NAN, Vector3(-4, 0, 26)],
	["muy_lejos", 150.0, NAN, Vector3(-4, 0, 0)],
	["maximo", 250.0, NAN, Vector3(-4, 0, 0)],
	["maximo_bajo", 250.0, 15.0, Vector3(-4, 0, 0)],
]


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(80.0, true, false, true).timeout.connect(func() -> void: quit(1))
	_run()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	MapLab.pending_map = MapSource.build_map()
	var lab: MapLab = PLAY_SCENE.instantiate()
	root.add_child(lab)
	while not lab.is_ready_for_commands:
		await physics_frame
	lab.perception.set_physics_process(false)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var cam := lab.tactical_camera
	for view in VIEWS:
		cam.reset_view()
		cam.center_on(view[3])
		cam.distance = view[1]
		if not is_nan(view[2]):
			cam.drag(Vector2(0, (view[2] - cam.pitch_degrees()) / TacticalCamera.DRAG_PITCH_DEG))
		for i in 90:
			await process_frame
		var gpu := 0.0
		var frames := 200
		var start := Time.get_ticks_usec()
		for i in frames:
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		var frame_ms := (Time.get_ticks_usec() - start) / 1000.0 / frames
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(view[0] + ".png"))
		print("[CAMARA] %s: %.0f m, %.0f°, ojo a %.1f m; cuadro %.2f ms, placa %.2f ms" % [view[0], cam.distance, cam.pitch_degrees(),
			cam.camera.global_position.y, frame_ms, gpu / frames])
	quit()

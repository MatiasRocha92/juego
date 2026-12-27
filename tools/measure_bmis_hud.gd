extends SceneTree

## JUG-297: cuánto cuesta el HUD BMIS por cuadro: tiempo de CPU y GPU del dibujado y de proceso (no el cuadro, que la
## pantalla o el controlador pueden topar) con el HUD puesto y sacado, alternando, en el mapa de `capture_bmis_hud.gd`. Uso (con ventana):
##   Godot --resolution 1920x1080 --disable-vsync --path . --script res://tools/measure_bmis_hud.gd

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const CAPTURE: GDScript = preload("res://tools/capture_bmis_hud.gd")
const ROUNDS: int = 6
const SECONDS: float = 2.5


func _initialize() -> void:
	HudSettings.persistent = false
	create_timer(75.0, true, false, true).timeout.connect(func() -> void: quit(1))
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	MapLab.pending_map = CAPTURE.build_map()
	var lab: MapLab = PLAY_SCENE.instantiate()
	root.add_child(lab)
	while not lab.is_ready_for_commands:
		await physics_frame
	lab.perception.set_physics_process(false)
	lab.tactical_camera.center_on(Vector3(-4, 0, 26))
	lab.selection.select_squad(lab.squads.squad_of(lab.player_units[0].entity_id), false)
	await create_timer(6.0).timeout
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var totals := {true: [[], [], []], false: [[], [], []]}
	for i in ROUNDS * 2:
		var shown := i % 2 == 0
		lab.bmis.visible = shown
		await create_timer(0.4).timeout
		var until := Time.get_ticks_msec() + int(SECONDS * 1000.0)
		while Time.get_ticks_msec() < until:
			await process_frame
			totals[shown][0].append(RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu())
			totals[shown][1].append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			totals[shown][2].append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	for shown: bool in [true, false]:
		var text := PackedStringArray()
		for k in 3:
			var values: Array = totals[shown][k]
			values.sort()
			text.append("%s %.2f ms (p95 %.2f)" % [["dibujado CPU", "GPU", "proceso"][k], values[values.size() / 2], values[int(values.size() * 0.95)]])
		print("[MEDIDA] HUD %s: %s; %d cuadros" % ["puesto" if shown else "sacado", " · ".join(text), totals[shown][0].size()])
	quit()

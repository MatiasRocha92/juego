extends SceneTree
## JUG-348: capturas y medida de los soldados nuevos en Godot.
##   Godot --resolution 1600x900 --path . --script res://tools/capture_soldiers_v2.gd -- <carpeta> [bench]

var _out: String
var _lab: SoldierLab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_lab = (load("res://content/maps/labs/lab_soldiers.tscn") as PackedScene).instantiate()
	root.add_child(_lab)
	await _wait(20)
	if args.has("bench"):
		for count: int in [0, 16, 48, 96]:
			_lab.spawn(count)
			_lab.play(&"run_forward")
			for view: Array in [["cerca", 9.0], ["lejos", 45.0]]:
				_lab.look_from(Vector3(0, 1, -count * 0.12), 0.35, -0.5, view[1])
				await _wait(60)
				var start := Time.get_ticks_usec()
				await _wait(200)
				print("MEDIDA %d soldados, %s: %.2f ms por cuadro, %d dibujos, %d triángulos, memoria de imagen %d MB" % [count, view[0], (Time.get_ticks_usec() - start) / 200000.0,
						Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		quit()
		return
	(_lab.find_children("*", "CanvasLayer", true, false)[0] as CanvasLayer).visible = false
	await _shot("01_fila", &"idle", 0.4, Vector3(0, 0.95, -1.2), 0.0, -0.16, 13.0)
	await _shot("02_apuntar", &"idle_aiming", 0.4, Vector3(-2.2, 1.1, 0), 0.5, -0.1, 5.0)
	await _shot("03_correr", &"run_forward", 0.4, Vector3(2.0, 1.0, 0), 0.6, -0.12, 6.5)
	await _shot("04_cara", &"idle", 0.4, Vector3(-5.25, 1.62, 0), 0.15, -0.03, 1.1)
	await _shot("05_cara", &"idle", 0.4, Vector3(0.75, 1.62, 0), 0.15, -0.03, 1.1)
	await _shot("06_recarga", &"reload", 2.4, Vector3(-3.0, 1.1, 0), 0.5, -0.1, 5.0)
	await _shot("07_tierra", &"prone_idle", 0.4, Vector3(0, 0.4, -1.0), 0.5, -0.4, 10.0)
	await _shot("08_media", &"walk_forward", 0.4, Vector3(0, 0.9, -1.2), 0.3, -0.5, 30.0)
	_lab.look_from(Vector3(0, 1.0, -1), 0, -0.4, 14.0)
	(_lab.find_children("*", "CanvasLayer", true, false)[0] as CanvasLayer).visible = true
	await _wait(5)
	root.get_texture().get_image().save_png(_out.path_join("09_panel.png"))
	quit()


func _shot(name: String, clip: StringName, at: float, target: Vector3, yaw: float, pitch: float, distance: float) -> void:
	_lab.play(clip)
	_lab.look_from(target, yaw, pitch, distance)
	for soldier: SoldierV2 in _lab.soldiers:
		soldier.player.seek(at, true)
	await _wait(8)
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame

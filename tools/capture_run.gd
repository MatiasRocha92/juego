extends SceneTree

## RTS-034 (D132, D133): cuadros de `run` (carrera en guardia baja) y `walk_high` (caminar en
## guardia alta), de lado y de tres cuartos, con ventana. Uso:
##   Godot --path . --resolution 900x600 --script res://tools/capture_run.gd -- <carpeta_destino>
## Guarda <acción>_<vista>_<n>.png, seis cuadros por ciclo.

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const ACTIONS: Array[StringName] = [&"run", &"walk_high"]
const VIEWS: Dictionary = {"lado": Vector3(4.8, 1.6, 0), "tres_cuartos": Vector3(3.4, 2.4, -3.4)}
const FRAMES: int = 6
const SPOT: Vector3 = Vector3(-6, 0, -5)


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab := LAB.instantiate() as LabPosture
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.peek.enabled = false
	lab.hud.visible = false
	lab.cover_debug.visible = false
	var soldier := lab.player_units[0] as Soldier
	soldier.global_position = SPOT
	soldier.face(Vector3.BACK)
	var visual := soldier.get_node("SoldierVisual") as SoldierVisual
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	visual.set_process(false)
	var camera := lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 40.0
	for i in 20:
		await physics_frame
	for action in ACTIONS:
		player.play(action, 0.0)
		player.speed_scale = 0.0
		for view: String in VIEWS:
			camera.global_position = SPOT + VIEWS[view]
			camera.look_at(SPOT + Vector3.UP * 1.0)
			for step in FRAMES:
				player.seek(player.get_animation(action).length * float(step) / FRAMES, true)
				await _save(out_dir.path_join("%s_%s_%d.png" % [action, view, step]))
	quit()


func _save(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path.get_file(), error_string(error)])

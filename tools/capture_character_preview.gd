extends SceneTree

## Two close views of the actual imported character in the posture laboratory.
const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")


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
	lab.player_units[0].global_position = Vector3(-6, 0, -5)
	lab.player_units[0].face(Vector3.BACK)
	lab.tactical_camera.position = Vector3(-6, 0, -5)
	lab.tactical_camera.use_orthographic(4.0)
	for i in 30:
		await physics_frame
	await _save(out_dir.path_join("godot_blue_standing.png"))
	lab.player_units[0].posture.request(Posture.Stance.CROUCHED)
	for i in 35:
		await physics_frame
	await _save(out_dir.path_join("godot_blue_crouched.png"))
	quit()


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

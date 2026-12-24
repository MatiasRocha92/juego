extends SceneTree

## Capturas de las acciones importadas desde la cámara táctica de Godot.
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
	var soldier := lab.player_units[0] as Soldier
	soldier.global_position = Vector3(-6, 0, -5)
	soldier.face(Vector3.BACK)
	lab.tactical_camera.position = Vector3(-6, 0, -4.5)
	lab.tactical_camera.camera.position = Vector3(0, 4.8, 4.8)
	lab.tactical_camera.use_orthographic(3.5)
	var visual := soldier.get_node("SoldierVisual") as SoldierVisual
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	visual.set_process(false)
	for i in 20:
		await physics_frame
	player.play("run", 0.0)
	for step in 6:
		player.seek(player.get_animation("run").length * float(step) / 6.0, true)
		await _save(out_dir.path_join("godot_blue_run_%d.png" % step))
	visual.play_death()
	_report_ragdoll(visual, "start")
	for i in 20:
		await physics_frame
	_report_ragdoll(visual, "mid")
	await _save(out_dir.path_join("godot_blue_fall.png"))
	for i in 45:
		await physics_frame
	_report_ragdoll(visual, "end")
	await _save(out_dir.path_join("godot_blue_death.png"))
	quit()


func _report_ragdoll(visual: SoldierVisual, stage: String) -> void:
	var simulator := visual.find_child("DeathRagdoll", true, false) as PhysicalBoneSimulator3D
	if simulator == null:
		print("[RAGDOLL] ", stage, " missing simulator")
		return
	print("[RAGDOLL] ", stage, " simulating=", simulator.is_simulating_physics())
	for body in simulator.get_children():
		if body is PhysicalBone3D:
			print("[RAGDOLL] ", stage, " ", body.name, " id=", body.get_bone_id(),
				" position=", body.global_position)


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

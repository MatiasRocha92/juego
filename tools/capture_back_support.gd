extends SceneTree

## ART-012: caída real y reposo de ambos bandos, sin ayuda ni rescate que incorporen el torso.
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
	lab.help_calls.enabled = false
	lab.hud.visible = false
	lab.cover_debug.visible = false
	# Solo presentación: play_down evita sangrado y que un rescatista lo incorpore.
	var blue := lab.player_units[0] as Soldier
	var red := lab.enemy_units()[0] as Soldier
	for unit: Soldier in [blue, red]:
		unit.global_position = Vector3(-6, 0, -5)
		unit.face(Vector3.LEFT)
		unit.visual().play_down()
		for i in 120:
			await physics_frame
		lab.tactical_camera.position = Vector3(-6, 0, -5)
		var camera := lab.tactical_camera.camera
		camera.global_position = Vector3(-6, 1.2, -1.2)
		camera.look_at(Vector3(-6, 0.22, -5), Vector3.UP)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 3.2
		await RenderingServer.frame_post_draw
		var path := out_dir.path_join("art012_%s_ground.png" % unit.faction_id)
		var error := root.get_texture().get_image().save_png(path)
		print("[CAPTURE] %s: %s" % [path, error_string(error)])
		unit.global_position = Vector3(-20, 0, 10)
	quit()

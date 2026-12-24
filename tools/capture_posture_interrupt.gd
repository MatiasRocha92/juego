extends SceneTree

## JUG-006: fila rodilla / fila suelo; muestra 0 antes de MOVE, después el retorno y salida.
## Godot --fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_posture_interrupt.gd -- <carpeta>
const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TILE := Vector2i(240, 300)

func _initialize() -> void:
	_run()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var lab := LAB.instantiate() as LabField
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.reseed(20261026)
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek,
			lab.help_calls, lab.contact_search, lab.care]:
		service.set("enabled", false)
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 30.0
	var sheet := Image.create(TILE.x * 8, TILE.y * 2, false, Image.FORMAT_RGB8)
	for row in 2:
		var start := Vector3(-36, 0, -50 + row * 8)
		var soldier := lab.spawn_soldier(Lab.FACTION_ID, start, Vector3.BACK)
		for tick in 15:
			await physics_frame
		soldier.posture.request(Posture.Stance.CROUCHED if row == 0 else Posture.Stance.PRONE)
		for tick in (12 if row == 0 else 36):
			await physics_frame
		for shot in 8:
			camera.global_position = soldier.global_position + Vector3(-5, 1.6, 0)
			camera.look_at(soldier.global_position + Vector3.UP * 0.95)
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			var size := frame.get_size()
			var width := size.y * TILE.x / TILE.y
			var crop := frame.get_region(Rect2i((size.x - width) / 2, 0, width, size.y))
			crop.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(shot * TILE.x, row * TILE.y))
			var player := soldier.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
			print("[POSTURE_CAPTURE] fila %d muestra %d tick %d transicion %s clip %s pos %.3f v %.2f" % [
				row, shot, lab.clock.tick, soldier.posture.is_transitioning(), soldier.visual().active_animation(),
				player.current_animation_position, GroundMath.flat(soldier.velocity).length()])
			if shot == 0:
				soldier.move_to(start + Vector3(0, 0, 12))
			for tick in (3 if row == 0 else 7):
				await physics_frame
	print("[POSTURE_CAPTURE] guardar: %s" % error_string(sheet.save_png(out_dir.path_join("interrupt.png"))))
	quit()

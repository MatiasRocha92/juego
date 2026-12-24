extends SceneTree

## JUG-007: azul/rojo, carrera antes de Z y nueve muestras del descenso/final.
## Godot --fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_dive.gd -- <carpeta>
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
	camera.fov = 35.0
	var sheet := Image.create(TILE.x * 10, TILE.y * 2, false, Image.FORMAT_RGB8)
	for row in 2:
		var start := Vector3(-36, 0, -50 + row * 15)
		var soldier := lab.spawn_soldier("A" if row == 0 else "B", start, Vector3.BACK)
		for tick in 15:
			await physics_frame
		soldier.move_to(start + Vector3(0, 0, 25), Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
		for tick in 90:
			await physics_frame
		for shot in 10:
			camera.global_position = soldier.global_position + Vector3(-6, 1.8, 0)
			camera.look_at(soldier.global_position + Vector3.UP * 0.85)
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			var size := frame.get_size()
			var width := size.y * TILE.x / TILE.y
			var crop := frame.get_region(Rect2i((size.x - width) / 2, 0, width, size.y))
			crop.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(shot * TILE.x, row * TILE.y))
			print("[DIVE_CAPTURE] fila %d muestra %d tick %d v %.2f clip %s acción %s dispersión ×%.2f" % [
				row, shot, lab.clock.tick, GroundMath.flat(soldier.velocity).length(),
				soldier.visual().active_animation(), Hud.activity(soldier), soldier.posture.dive_spread_factor()])
			if shot == 0:
				var command := lab.dispatcher.create_command(Command.Kind.DIVE, CommandInput.ISSUER_ID,
					soldier.faction_id, [soldier.entity_id] as Array[String])
				lab.dispatcher.submit(command)
			for tick in 5:
				await physics_frame
	print("[DIVE_CAPTURE] guardar: %s" % error_string(sheet.save_png(out_dir.path_join("dive.png"))))
	quit()

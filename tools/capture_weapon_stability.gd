extends SceneTree

## D176: marcha → STOP y asentamiento, con velocidad/dispersión reales anotadas.
const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TILE := Vector2i(320, 400)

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
	var annotation := CanvasLayer.new()
	root.add_child(annotation)
	var label := Label.new()
	label.position = Vector2(root.size.x / 2.0 - 180, root.size.y - 180)
	label.size = Vector2(360, 160)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	annotation.add_child(label)
	var camera := lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 30.0
	var sheet := Image.create(TILE.x * 8, TILE.y * 2, false, Image.FORMAT_RGB8)
	for row in 2:
		var start := Vector3(-36, 0, -50 + row * 10)
		var unit := lab.spawn_soldier(Lab.FACTION_ID, start, Vector3.BACK)
		for tick in 15:
			await physics_frame
		var speed := Locomotion.TACTICAL_SPEED if row == 0 else Locomotion.MOVE_SPEED
		unit.move_to(start + Vector3(0, 0, 20), Locomotion.ARRIVE_DISTANCE, speed)
		for tick in 75:
			await physics_frame
		var stopped_at := lab.clock.tick
		for shot in 8:
			camera.global_position = unit.global_position + Vector3(0.6, 1.8, 5.0)
			camera.look_at(unit.global_position + Vector3.UP * 0.95)
			var description := "estable"
			if shot == 0:
				description = "en marcha"
			elif unit.locomotion.is_braking():
				description = "frenando"
			elif Hud.describe(unit).contains("asentando puntería"):
				description = "asentando puntería"
			label.text = "%s · %.2f s\n%.2f m/s · cono %.2f°\n%s" % ["WALK" if row == 0 else "RUN",
				float(lab.clock.tick - stopped_at) / SimulationClock.TICKS_PER_SECOND,
				GroundMath.flat(unit.velocity).length(), unit.fire_control.spread_degrees(), description]
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			var size := frame.get_size()
			var width := size.y * TILE.x / TILE.y
			var crop := frame.get_region(Rect2i((size.x - width) / 2, 0, width, size.y))
			crop.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(shot * TILE.x, row * TILE.y))
			print("[STABILITY_CAPTURE] %s" % label.text.replace("\n", " | "))
			if shot == 0:
				var command := lab.dispatcher.create_command(Command.Kind.STOP, CommandInput.ISSUER_ID,
					unit.faction_id, [unit.entity_id] as Array[String])
				lab.dispatcher.submit(command)
				stopped_at = lab.clock.tick
			for tick in 12:
				await physics_frame
	var saved := sheet.save_png(out_dir.path_join("stability.png"))
	print("[STABILITY_CAPTURE] guardar: %s" % error_string(saved))
	quit(0 if saved == OK else 1)

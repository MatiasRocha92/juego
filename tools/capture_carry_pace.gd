extends SceneTree

## D177: RUN → encare y AIM → sprint; límites/velocidad consultados de simulación.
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
	var start := Vector3(-36, 0, -50)
	var destination := start + Vector3(0, 0, 45)
	var unit := lab.spawn_soldier(Lab.FACTION_ID, start, Vector3.BACK)
	for tick in 15:
		await physics_frame
	unit.move_to(destination)
	for tick in 75:
		await physics_frame
	for row in 2:
		var started_at := lab.clock.tick
		for shot in 8:
			camera.global_position = unit.global_position + Vector3(0.6, 1.8, 5.0)
			camera.look_at(unit.global_position + Vector3.UP * 0.95)
			label.text = "%s · %.2f s\n%.2f m/s · tope %.1f\n%s" % ["encarar" if row == 0 else "esprintar",
				float(lab.clock.tick - started_at) / SimulationClock.TICKS_PER_SECOND,
				GroundMath.flat(unit.velocity).length(), unit.weapon.movement_speed_limit(), unit.weapon.describe_carry()]
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			var size := frame.get_size()
			var width := size.y * TILE.x / TILE.y
			var crop := frame.get_region(Rect2i((size.x - width) / 2, 0, width, size.y))
			crop.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(shot * TILE.x, row * TILE.y))
			print("[CARRY_PACE_CAPTURE] %s | listo %s | clip %s" % [label.text.replace("\n", " | "),
				unit.weapon.is_aim_ready(), unit.visual().active_animation()])
			if shot == 0:
				if row == 0:
					unit.fire_control.hold_aim(lab.clock.tick + 300)
				else:
					unit.move_to(destination, Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
				started_at = lab.clock.tick
			for tick in 10:
				await physics_frame
	var saved := sheet.save_png(out_dir.path_join("carry_pace.png"))
	print("[CARRY_PACE_CAPTURE] guardar: %s" % error_string(saved))
	quit(0 if saved == OK else 1)

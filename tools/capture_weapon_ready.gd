extends SceneTree

## JUG-008: guardia baja/alta → encare, etiquetas del estado real (no del clip).
## Godot --fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_weapon_ready.gd -- <carpeta>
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
	label.position = Vector2(root.size.x / 2.0 - 180, root.size.y - 140)
	label.size = Vector2(360, 120)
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
		var start := Vector3(-36, 0, -50) if row == 0 else Vector3(-14, 0, -29)
		var unit := lab.spawn_soldier(Lab.FACTION_ID, start, Vector3.BACK)
		for tick in 15:
			await physics_frame
		if row == 1:
			var posts := lab.cover.candidates_near(Vector3(-14, 0, -26.1), 2.0, Vector3(-14, 0, -26.1))
			var command := lab.dispatcher.create_command(Command.Kind.TAKE_COVER, CommandInput.ISSUER_ID,
				unit.faction_id, [unit.entity_id] as Array[String], Vector3.ZERO, posts[0].candidate_id)
			lab.dispatcher.submit(command)
			for tick in 600:
				await physics_frame
				if lab.cover.is_in_cover(unit):
					break
			for tick in 100:
				await physics_frame
		var expected := WeaponComponent.Carry.LOW if row == 0 else WeaponComponent.Carry.HIGH
		if unit.weapon.carry_state() != expected:
			push_error("La preparación no produjo la guardia requerida")
			quit(1)
			return
		for shot in 8:
			camera.global_position = unit.global_position + Vector3(-5, 1.6, 0)
			camera.look_at(unit.global_position + Vector3.UP * 0.95)
			label.text = "%s\n%s → %s\nlisto: %s" % [unit.weapon.describe_carry(),
				WeaponComponent.CARRY_TEXT[unit.weapon.carry_state()], WeaponComponent.CARRY_TEXT[unit.weapon.carry_target()],
				"sí" if unit.weapon.is_aim_ready() else "no"]
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			var size := frame.get_size()
			var width := size.y * TILE.x / TILE.y
			var crop := frame.get_region(Rect2i((size.x - width) / 2, 0, width, size.y))
			crop.resize(TILE.x, TILE.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, TILE), Vector2i(shot * TILE.x, row * TILE.y))
			print("[READY_CAPTURE] fila %d muestra %d tick %d estado %s destino %s listo %s clip %s" % [row,
				shot, lab.clock.tick, unit.weapon.carry_state(), unit.weapon.carry_target(), unit.weapon.is_aim_ready(),
				unit.visual().active_animation()])
			if shot == 0:
				unit.fire_control.hold_aim(lab.clock.tick + 120)
			for tick in 4:
				await physics_frame
	print("[READY_CAPTURE] guardar: %s" % error_string(sheet.save_png(out_dir.path_join("ready.png"))))
	quit()

extends SceneTree

const FIELD: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
var _lab: Lab
var _out: String
var _label: Label

func _initialize() -> void:
	_run()

func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	var boot := load("res://game/boot/boot.tscn").instantiate() as Control
	root.add_child(boot)
	await _wait(4)
	await _save("menu")
	boot.queue_free()
	await process_frame
	_lab = FIELD.instantiate() as Lab
	root.add_child(_lab)
	await _lab.ready_for_commands
	_lab.reseed(20261020)
	await _wait(240)
	await _save("field_live")
	# Capturas siguientes controladas, conservando las reglas físicas comunes.
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures,
		_lab.peek, _lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)
	for actor: Soldier in _lab.units:
		actor.stop()
		actor.visible = false
	var unit := _lab.spawn_soldier("A", Vector3(12, 0, -45), Vector3.BACK)
	if unit == null:
		push_error("No se pudo crear el actor de captura controlada")
		quit(1)
		return
	(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	_lab.get_node("FieldToolsLayer").hide()
	_lab.cover_debug.visible = false
	var layer := CanvasLayer.new()
	root.add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20, 20)
	_label.add_theme_font_size_override("font_size", 19)
	_label.add_theme_constant_override("outline_size", 5)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_label)
	await _place(unit, Vector3(-14, 0, -26.1))
	await _focus(unit, "standing_over_cover")
	unit.posture.request(Posture.Stance.CROUCHED)
	await _wait(40)
	await _focus(unit, "crouched_blocked")
	unit.posture.request(Posture.Stance.STANDING)
	await _wait(30)
	for side in [-1, 1]:
		await _place(unit, Vector3(-float(side) * 2.88, 0, -26.1))
		unit.lean.start(side)
		for tick in 110:
			unit.weapon.hold_aim(_lab.clock.tick + 100)
			await physics_frame
		await _focus(unit, "lean_" + str(side))
	await _place(unit, Vector3(0, 0, -26.1))
	unit.weapon.rounds_in_magazine = 0
	unit.weapon.start_reload()
	await _wait(20)
	await _focus(unit, "reload_turn")
	await _wait(65)
	await _focus(unit, "reload_magazine")
	await _wait(110)
	await _focus(unit, "reload_complete")
	quit()

func _place(unit: Soldier, at: Vector3) -> void:
	unit.stop()
	unit.locomotion.stop()
	unit.lean.cancel_now()
	unit.weapon.cancel_reload()
	unit.global_position = at
	unit.velocity = Vector3.ZERO
	unit.face(Vector3.BACK)
	unit.weapon.hold_aim(_lab.clock.tick + 600)
	await _wait(45)

func _focus(unit: Soldier, label: String) -> void:
	var camera := _lab.tactical_camera.camera
	var side := -1.0 if unit.global_position.x < 0 else 1.0
	camera.global_position = unit.global_position + Vector3(side * 3, 2.2, -1.6)
	camera.look_at(unit.global_position + Vector3.UP * .95)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.5
	_label.text = "Campo integrado · captura controlada\n%s · %s\nListo: %s · munición: %d · recarga: %s / espera: %s" % [label,
		unit.visual().active_animation(), unit.weapon.is_aim_ready(), unit.weapon.rounds_in_magazine,
		unit.weapon.is_reloading(), unit.weapon.is_waiting_to_reload()]
	await _save(label)

func _wait(count: int) -> void:
	for frame in count:
		await physics_frame

func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	print("[CAPTURE] ",label," ",_label.text if _label != null else "juego sin aislar", " -> ",
		error_string(root.get_texture().get_image().save_png(_out.path_join(label + ".png"))))

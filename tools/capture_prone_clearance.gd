extends "res://tools/capture_integrated_gameplay.gd"

func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	_lab = FIELD.instantiate() as Lab
	root.add_child(_lab)
	await _lab.ready_for_commands
	_lab.reseed(20261020)
	await _wait(240)
	await _save("field_live")
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek, _lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)
	for actor: Soldier in _lab.units:
		actor.stop()
		actor.visible = false
	(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	_lab.get_node("FieldToolsLayer").hide()
	_lab.cover_debug.visible = false
	_lab.sight_debug.visible = false
	_label = Label.new()
	_label.position = Vector2(20,20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	root.add_child(_label)
	for faction in ["A", "B"]:
		var unit := _lab.spawn_soldier(faction, Vector3(0,0,-26.1), Vector3.BACK)
		await _wait(4)
		unit.posture.request(Posture.Stance.PRONE)
		await _wait(38)
		await _focus(unit, faction + "_lowering")
		await _wait(40)
		await _focus(unit, faction + "_prone_compressed")
		unit.face(Vector3.FORWARD)
		unit.weapon.hold_aim(_lab.clock.tick + 300)
		await _wait(12)
		await _focus(unit, faction + "_raise_prone")
		await _wait(35)
		unit.posture.request(Posture.Stance.CROUCHED)
		await _wait(36)
		await _focus(unit, faction + "_rising_to_knee")
		await _wait(40)
		await _focus(unit, faction + "_knee")
		unit.visible = false
	quit()


func _focus(unit: Soldier, label: String) -> void:
	var camera := _lab.tactical_camera.camera
	camera.global_position = unit.global_position + Vector3(2.8, 1.3, .45)
	camera.look_at(unit.global_position + Vector3(0,.65,.25))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.2
	_label.text = "Campo integrado · captura controlada\n%s · %s\n%s · listo: %s · bloqueo: %s" % [label,
		unit.visual().active_animation(), unit.posture.describe(), unit.weapon.is_aim_ready(), unit.weapon.barrel_blocked]
	await _save(label)

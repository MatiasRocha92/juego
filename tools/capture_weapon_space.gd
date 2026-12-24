extends SceneTree

const LAB: PackedScene = preload("res://content/maps/labs/lab_weapon_space.tscn")
var _lab: Lab
var _out: String

func _initialize() -> void:
	_run()

func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	_lab = LAB.instantiate() as Lab
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.autonomous_fire.enabled = false
	var unit := _lab.player_units[0] as Soldier
	_lab.tactical_camera.center_on(unit.global_position + Vector3.BACK)
	_lab.tactical_camera.use_orthographic(9)
	unit.set_selected(true)
	_lab.hud.set_selected_ids([unit.entity_id])
	for frame in 40:
		await physics_frame
	await _save("blocked")
	unit.rotation.y += PI
	unit.weapon.hold_aim(_lab.clock.tick + 300)
	for frame in 40:
		await physics_frame
	await _save("clear")
	# Herramientas completas de ambos bandos, visibles arriba a la derecha.
	_lab.get_node("FieldToolsLayer/FieldTools").toggle_placing("A", true)
	await _save("tools")
	quit()

func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
	print("[CAPTURE] %s -> %s" % [label, error_string(error)])

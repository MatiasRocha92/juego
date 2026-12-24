extends SceneTree

## RTS-018 y RTS-019 (D121, D122): panel de escuadrones y minimapa en el campo de pruebas
## (6 contra 6). Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_squads.gd -- <carpeta_destino>
## Guarda squads_start.png (escuadrón azul seleccionado con doble clic, al empezar),
## squads_fight.png (a los 20 s de combate) y squads_casualty.png (un azul abatido en manual:
## punto naranja en el minimapa y aviso en el registro; la cámara centrada con el minimapa).

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")

var _out_dir: String
var _lab: Lab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_lab = LAB.instantiate() as Lab
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	var squad := _lab.squads.squads_of(Lab.FACTION_ID)[0]
	_lab.selection.select_squad(squad, false)
	_lab.tactical_camera.center_on(Vector3(0, 0, -19))
	await _wait(10)
	await _shot("squads_start")
	await _wait(20 * 60)
	await _shot("squads_fight")
	_lab.squad_panel.toggle_policy(squad.squad_id)
	var victim: Soldier = null
	for unit in _lab.squads.capable_members(squad):
		victim = unit
	if victim != null:
		_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
		_lab.tactical_camera.center_on(Vector3(30, 0, 40))
		await _wait(30)
		# Como el jugador: clic en el punto naranja del minimapa.
		var minimap := _lab.minimap
		var pixel := minimap.global_position + minimap.world_to_map(victim.global_position)
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = pixel
			event.global_position = pixel
			root.push_input(event)
		await _wait(30)
		await _shot("squads_casualty")
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join("%s.png" % shot_name)
	root.get_texture().get_image().save_png(path)
	var squads := PackedStringArray()
	for squad in _lab.squads.all_squads():
		squads.append("%s %d/%d %s" % [squad.squad_id, _lab.squads.capable_members(squad).size(), squad.member_ids.size(),
			Squad.RESCUE_POLICY_TEXT[squad.rescue_policy]])
	print("[CAPTURE] %s · %s" % [path.get_file(), " · ".join(squads)])

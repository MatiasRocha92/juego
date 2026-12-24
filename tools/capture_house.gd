extends SceneTree

## JUG-036 (F4-1): la casa del laboratorio desde la cámara táctica, con el techo puesto (los dos
## azules fuera) y oculto (los dos dentro, en la habitación este). Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_house.gd -- <carpeta existente>
## Guarda casa_fuera.png, casa_patada.png, casa_tumbada.png (JUG-037), casa_dentro.png, casa_agrupados.png (JUG-038),
## casa_puestos.png, casa_asomo_cabeza.png y casa_asomo_completo.png (JUG-039).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const INSIDE: Array[Vector3] = [Vector3(2.0, 0, -1.0), Vector3(3.2, 0, 0.6)]
const GATHER_POINT: Vector3 = Vector3(-2.5, 0, -1.5)
## JUG-039: punto de la habitación oeste para tomar posiciones en sus aberturas.
const OPENINGS_POINT: Vector3 = Vector3(-2.5, 0, 1.5)


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.tactical_camera.center_on(LabHouse.HOUSE_CENTER + Vector3(0, 0, -2))
	for i in 30:
		await physics_frame
	await _shot(lab, out_dir.path_join("casa_fuera.png"))
	for i in lab.player_units.size():
		var unit := lab.player_units[i]
		var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
			[unit.entity_id] as Array[String], INSIDE[i])
		lab.dispatcher.submit(command)
	# JUG-037: delante de la puerta interior a media patada, y la puerta ya en el suelo.
	var kicked := false
	var fallen_at := -1
	for i in 12 * 60:
		await physics_frame
		if not kicked and lab.door_breaching.is_kicking(lab.player_units[0]):
			kicked = true
			for j in 20:
				await physics_frame
			await _shot(lab, out_dir.path_join("casa_patada.png"))
		if fallen_at < 0 and lab.building.door_state("inner") == Building.DoorState.BROKEN:
			fallen_at = i
		if fallen_at >= 0 and i == fallen_at + 30:
			await _shot(lab, out_dir.path_join("casa_tumbada.png"))
		var settled := true
		for unit in lab.player_units:
			settled = settled and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if settled and i > 60:
			break
	for i in 30:
		await physics_frame
	await _shot(lab, out_dir.path_join("casa_dentro.png"))
	# JUG-038: agruparse (clic derecho) en la habitación oeste, junto a la entrada: apartados del hueco.
	var ids: Array[String] = []
	for unit in lab.player_units:
		ids.append(unit.entity_id)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, GATHER_POINT)
	command.parameters[Command.GATHER_PARAMETER] = true
	lab.dispatcher.submit(command)
	for i in 10 * 60:
		await physics_frame
		var settled := true
		for unit in lab.player_units:
			settled = settled and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if settled and i > 60:
			break
	await _shot(lab, out_dir.path_join("casa_agrupados.png"))
	# JUG-039: Ctrl + clic derecho dentro: a los marcos de la entrada. Más cerca, para ver los asomos.
	command = lab.dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		ids, OPENINGS_POINT)
	lab.dispatcher.submit(command)
	lab.tactical_camera.center_on(lab.building.to_global(lab.building.portal("front").center))
	lab.tactical_camera.zoom(4)
	for i in 10 * 60:
		await physics_frame
		var settled := true
		for unit in lab.player_units:
			settled = settled and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if settled and i > 60:
			break
	await _shot(lab, out_dir.path_join("casa_puestos.png"))
	var head_done := false
	var full_done := false
	for i in 40 * 60:
		await physics_frame
		for unit in lab.player_units:
			if not unit.lean.is_leaned():
				continue
			if unit.lean.is_head_only() and not head_done:
				head_done = true
				await _shot(lab, out_dir.path_join("casa_asomo_cabeza.png"))
			elif not unit.lean.is_head_only() and not full_done:
				full_done = true
				await _shot(lab, out_dir.path_join("casa_asomo_completo.png"))
		if head_done and full_done:
			break
	quit()


func _shot(lab: LabHouse, file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	var rooms: Array[String] = []
	for unit in lab.player_units:
		rooms.append("%s en %s" % [unit.entity_id, lab.building.display_name_of(lab.building.room_at(unit.global_position))])
	print("[CAPTURE] %s: techo oculto %s, %s" % [file.get_file(), lab.building.is_roof_hidden(), ", ".join(rooms)])

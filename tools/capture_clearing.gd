extends SceneTree

## JUG-040 (D224): cuatro azules entran despejando la habitación oeste de la casa del laboratorio.
## Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_clearing.gd -- <carpeta existente>
## Guarda despeje_fila.png (en fila junto a la entrada), despeje_entrada.png (entrando),
## despeje_barrido.png (en sus puntos, mirando sus sectores) y despeje_final.png (despejada).
## JUG-042: con `-- <carpeta> agresiva`, por el menú de la casa (agresiva_menu.png) con la entrada
## agresiva: agresiva_granada.png (la granada en el aire) y agresiva_explosion.png; después las
## mismas de la fila, la entrada y el barrido con el prefijo «agresiva_».

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const EXTRA: Array[Vector3] = [Vector3(-4.5, 0, -9), Vector3(-0.5, 0, -10)]
const TARGET: Vector3 = Vector3(-2.5, 0, 0.5)


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var aggressive := args.size() > 1 and args[1] == "agresiva"
	var prefix := "agresiva_" if aggressive else "despeje_"
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for spawn in EXTRA:
		lab.spawn_soldier(Lab.FACTION_ID, spawn, Vector3.BACK)
	lab.tactical_camera.center_on(lab.building.portal_center("front") + Vector3(0, 0, 0.5))
	lab.tactical_camera.zoom(3)
	for i in 30:
		await physics_frame
	var ids: Array[String] = []
	for unit in lab.player_units:
		ids.append(unit.entity_id)
	if aggressive:
		lab.selection.select_squad(lab.squads.squad_of(ids[0]), false)
		var screen := lab.tactical_camera.camera.unproject_position(TARGET + Vector3.UP * 2.8)
		lab.building_menu.open_at(lab.building, TARGET, screen)
		await _shot(lab, out_dir.path_join("agresiva_menu.png"))
		lab.building_menu.choose(2)
		var blasts := {"count": 0}
		lab.grenades.thrown.connect(func(_id: String, _thrower: String, _target: Vector3) -> void:
			for k in 20:
				await physics_frame
			await _shot(lab, out_dir.path_join("agresiva_granada%d.png" % lab.grenades.thrown_count)))
		lab.grenades.detonated.connect(func(_id: String, _position: Vector3) -> void:
			blasts["count"] += 1
			await process_frame
			await _shot(lab, out_dir.path_join("agresiva_explosion%d.png" % blasts["count"])))
	else:
		lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, TARGET))
	var shots := {"fila": false, "entrada": false, "barrido": false}
	var cleared := false
	lab.clearing.room_cleared.connect(func(_command_id: String, _building: Building, _room_id: String) -> void:
		cleared = true)
	for i in (80 if aggressive else 40) * 60:
		await physics_frame
		var first := lab.player_units[0]
		var describe := lab.clearing.describe(first.entity_id)
		if not shots["fila"] and describe.contains("en fila") and _all_still(lab):
			shots["fila"] = true
			await _shot(lab, out_dir.path_join(prefix + "fila.png"))
		var inside := 0
		for unit in lab.player_units:
			inside += 1 if lab.building.room_at(unit.global_position) == "west" else 0
		if not shots["entrada"] and inside == 2:
			shots["entrada"] = true
			await _shot(lab, out_dir.path_join(prefix + "entrada.png"))
		if not shots["barrido"] and inside == 4 and _all_still(lab):
			shots["barrido"] = true
			await _shot(lab, out_dir.path_join(prefix + "barrido.png"))
		if cleared and not _any_order(lab):
			break
	for i in 30:
		await physics_frame
	await _shot(lab, out_dir.path_join(prefix + "final.png"))
	quit()


func _all_still(lab: LabHouse) -> bool:
	for unit in lab.player_units:
		if unit.locomotion.is_moving or unit.locomotion.is_braking():
			return false
	return true


func _any_order(lab: LabHouse) -> bool:
	for unit in lab.player_units:
		if lab.dispatcher.has_player_order(unit.entity_id):
			return true
	return false


func _shot(lab: LabHouse, file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	var states: Array[String] = []
	for unit in lab.player_units:
		states.append("%s %s (%s)" % [unit.entity_id, lab.building.display_name_of(lab.building.room_at(unit.global_position)),
			lab.clearing.describe(unit.entity_id)])
	print("[CAPTURE] %s: %s" % [file.get_file(), ", ".join(states)])

extends SceneTree

## JUG-059 (F4-3): las ventanas y los muebles de la habitación este de la casa del laboratorio.
## Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_windows.gd -- <carpeta existente>
## Guarda:
## - ventanas_fuera.png: la casa desde el sur, con el techo; se ve la ventana del sur;
## - ventanas_puestos.png: cuatro azules en la habitación este toman posiciones (techo oculto); desde
##   JUG-060 (D244) eligen entre toda la cobertura de la habitación; se ven la mesa y el armario;
## - ventanas_fuego.png: con un rojo fuera, le disparan por la ventana;
## - ventanas_cerca.png: el mismo, desde fuera y de cerca, con una cámara propia;
## - ventanas_jamba.png: uno inclinado junto a una ventana, desde fuera y de cerca.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
const RED_POSITION: Vector3 = Vector3(2.5, 0, -14)


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.clearing.enabled = false
	lab.tactical_camera.center_on(LabHouse.HOUSE_CENTER + Vector3(1.5, 0, -1))
	for i in 30:
		await physics_frame
	await _shot(lab, out_dir.path_join("ventanas_fuera.png"))
	# Los dos azules del laboratorio se quedan fuera; cuatro más, dentro de la habitación este.
	# JUG-060: se apartan antes de crear los nuevos (`player_units` también los incluye, y en JUG-059
	# los nuevos se apartaban con ellos y entraban desde fuera).
	for unit in lab.player_units:
		unit.global_position += Vector3(-12, 0, 0)
	var pair: Array[Soldier] = [lab.spawn_soldier(Lab.FACTION_ID, EAST_ROOM + Vector3(-1, 0, -0.8), Vector3.BACK),
		lab.spawn_soldier(Lab.FACTION_ID, EAST_ROOM + Vector3(1.5, 0, -0.8), Vector3.BACK),
		lab.spawn_soldier(Lab.FACTION_ID, EAST_ROOM + Vector3(-1, 0, 1.2), Vector3.BACK),
		lab.spawn_soldier(Lab.FACTION_ID, EAST_ROOM + Vector3(1.0, 0, 1.2), Vector3.BACK)]
	for unit in pair:
		unit.health.invulnerable = true
	for i in 10:
		await physics_frame
	var ids: Array[String] = []
	for unit in pair:
		ids.append(unit.entity_id)
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, CommandInput.ISSUER_ID,
		Lab.FACTION_ID, ids, EAST_ROOM))
	for i in 8 * 60:
		await physics_frame
	lab.building.set_roof_hidden(true)
	await _shot(lab, out_dir.path_join("ventanas_puestos.png"))
	var red := lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, RED_POSITION, Vector3.FORWARD)
	red.health.invulnerable = true
	lab.autonomous_fire.enabled = true
	var fired := {"done": false}
	for unit in pair:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: fired["done"] = true)
	for i in 20 * 60:
		await physics_frame
		lab.building.set_roof_hidden(true)
		if fired["done"]:
			break
	await _shot(lab, out_dir.path_join("ventanas_fuego.png"))
	var camera := Camera3D.new()
	lab.add_child(camera)
	camera.look_at_from_position(Vector3(4.5, 1.6, -7.0), Vector3(2.5, 1.0, -2.6))
	camera.make_current()
	for i in 3:
		await physics_frame
	await _shot(lab, out_dir.path_join("ventanas_cerca.png"))
	# Uno inclinado del todo en una jamba (no delante del hueco).
	for i in 30 * 60:
		await physics_frame
		lab.building.set_roof_hidden(true)
		for unit in pair:
			if not unit.lean.is_leaned() or unit.lean.is_head_only():
				continue
			for window_id in lab.building.window_ids():
				var window := lab.building.window(window_id)
				var local := lab.building.to_local(unit.global_position) - window.center
				var along := absf(local.dot(window.along()))
				if along <= window.width * 0.5 or along > window.width * 0.5 + 2.2 or absf(local.dot(window.normal)) > 1.4:
					continue
				var outward := lab.building.global_basis * window.outward_from("east")
				var hole := lab.building.to_global(window.center) + Vector3.UP * 1.3
				camera.look_at_from_position(hole + outward * 3.5 + Vector3.UP * 0.3, hole)
				await _shot(lab, out_dir.path_join("ventanas_jamba.png"))
				print("[CAPTURE] %s inclinado en la jamba de %s, %s" % [unit.entity_id, window_id,
					"de rodillas" if unit.posture.stance == Posture.Stance.CROUCHED else "de pie"])
				quit()
				return
	quit()


func _shot(lab: LabHouse, file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s: techo oculto %s" % [file.get_file(), lab.building.is_roof_hidden()])

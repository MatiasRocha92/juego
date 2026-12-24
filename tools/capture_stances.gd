extends SceneTree

## JUG-046 (D230, P-4): los azules en los puestos de la entrada delantera de la casa, vistos desde
## dentro de la habitación oeste (techo oculto), para ver qué postura eligió cada uno tras la
## pared alta. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_stances.gd -- <carpeta existente> [n]
## Guarda posturas_0.png, posturas_1.png y posturas_2.png (a los 5, 15 y 30 s en los puestos).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const EXTRA: Array[Vector3] = [Vector3(-4.5, 0, -9), Vector3(-0.5, 0, -10)]
const ENTRY_POINT: Vector3 = Vector3(-2.5, 0, -1.0)
const OPENINGS_POINT: Vector3 = Vector3(-2.5, 0, 1.5)
const SHOTS_AT: Array[float] = [5.0, 15.0, 30.0]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var count: int = int(args[1]) if args.size() > 1 else 2
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.clearing.enabled = false
	for i in range(2, count):
		lab.spawn_soldier(Lab.FACTION_ID, EXTRA[i - 2], Vector3.BACK)
	for i in 30:
		await physics_frame
	var ids: Array[String] = []
	for unit in lab.player_units:
		ids.append(unit.entity_id)
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		ids, ENTRY_POINT))
	await _settle(lab)
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, CommandInput.ISSUER_ID,
		Lab.FACTION_ID, ids, OPENINGS_POINT))
	await _settle(lab)
	# Desde el fondo de la habitación oeste, a la altura de los ojos, mirando a la entrada.
	var camera := Camera3D.new()
	lab.add_child(camera)
	camera.look_at_from_position(Vector3(-2.5, 1.9, 2.5), Vector3(-2.5, 0.6, -3.0))
	camera.fov = 70.0
	camera.make_current()
	var start := lab.clock.tick
	for i in SHOTS_AT.size():
		while lab.clock.tick - start < roundi(SHOTS_AT[i] * SimulationClock.TICKS_PER_SECOND):
			await physics_frame
		await process_frame
		lab.building.set_roof_hidden(true)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out_dir.path_join("posturas_%d.png" % i))
		var stances: PackedStringArray = []
		for unit in lab.player_units:
			stances.append("%s %s" % [unit.entity_id, Posture.Stance.keys()[unit.posture.stance]])
		print("[CAPTURE] posturas_%d.png: %s" % [i, ", ".join(stances)])
	quit()


func _settle(lab: LabHouse) -> void:
	for i in 15 * 60:
		await physics_frame
		var settled := true
		for unit in lab.player_units:
			settled = settled and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if settled and i > 60:
			return

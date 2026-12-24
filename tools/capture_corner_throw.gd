extends SceneTree

## JUG-062 (D246): el lanzamiento por el canto en LabHouse, con el brazo fuera.
## Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_corner_throw.gd -- <carpeta existente> [door|window]
## - door: entrada agresiva con cuatro azules; la granada de la puerta delantera.
## - window: entrada táctica con seis y «Apoyo: granadas»; la granada por la ventana del sur.
## Guarda, cuando la mano llega al canto (CornerThrow.REACH_SECONDS tras sacarla):
## - <modo>_fuera.png: de cerca, desde fuera, el cuerpo pegado a la pared y el brazo en el hueco;
## - <modo>_dentro.png: desde dentro de la habitación, a la altura de los ojos, mirando al hueco.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]
const TARGET: Vector3 = Vector3(2.5, 0, 0)
const EYE: float = 1.6


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode: String = args[1] if args.size() > 1 else "door"
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	var count := 4 if mode == "door" else 6
	var units: Array[Soldier] = []
	for i in count:
		units.append(lab.spawn_soldier(Lab.FACTION_ID, SPAWNS[i], Vector3.BACK))
	for unit in lab.player_units:
		if not units.has(unit):
			unit.global_position += Vector3(-15, 0, 0)
	var support := Squad.SUPPORT_FRAG if mode == "window" else Squad.SUPPORT_SUPPRESS
	for unit in units:
		unit.health.invulnerable = true
		lab.squads.set_entry_support(lab.squads.squad_of(unit.entity_id).squad_id, support)
	for i in 20:
		await physics_frame
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, TARGET)
	command.parameters = {Command.GATHER_PARAMETER: true,
		Command.CLEAR_PARAMETER: Command.CLEAR_AGGRESSIVE if mode == "door" else Command.CLEAR_TACTICAL}
	lab.dispatcher.submit(command)
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	for i in 50 * 60:
		await physics_frame
		lab.building.set_roof_hidden(true)
		var thrower: Soldier = null
		for unit in units:
			if unit.throw_hand.is_finite() and (mode == "door" or lab.clearing.is_supporting(unit.entity_id)):
				thrower = unit
		if thrower == null:
			continue
		for k in roundi(CornerThrow.REACH_SECONDS * 60.0) - 2:
			await physics_frame
		var hand := thrower.throw_hand if thrower.throw_hand.is_finite() else thrower.global_position + Vector3.UP * 1.3
		var body := thrower.global_position
		# Fuera: de cerca y de frente a la pared (la del sur: fuera es −z), entre el que lanza y el hueco.
		var mid := (body + hand) * 0.5
		camera.look_at_from_position(Vector3(mid.x, 1.5, hand.z - 3.0), Vector3(mid.x, 1.0, hand.z))
		camera.make_current()
		await _shot(out_dir.path_join("%s_fuera.png" % mode))
		# Dentro: a los ojos, desde el centro de la habitación a la que va la granada, mirando al hueco.
		var room_id := lab.building.room_at(hand + Vector3(0, 0, 0.6))
		var center := lab.building.to_global(lab.building.room(room_id).bounds.get_center())
		center.y = EYE
		camera.look_at_from_position(center, Vector3(hand.x, EYE - 0.3, hand.z))
		await _shot(out_dir.path_join("%s_dentro.png" % mode))
		break
	quit()


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s" % file.get_file())

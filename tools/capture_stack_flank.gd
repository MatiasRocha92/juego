extends SceneTree

## JUG-063 (D247): la fila de la puerta delantera de LabHouse vista desde arriba.
## Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_stack_flank.gd -- <carpeta existente> [tactical|aggressive]
## - tactical: seis con «Apoyo: granadas»; guarda fila_costado.png con la fila formada (dos junto a
##   la pared, dos al costado y los del apoyo junto a la ventana del sur).
## - aggressive: cuatro; guarda granada_dentro.png con la granada dentro (miran a la puerta).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode: String = args[1] if args.size() > 1 else "tactical"
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	var count := 6 if mode == "tactical" else 4
	var units: Array[Soldier] = []
	for i in count:
		units.append(lab.spawn_soldier(Lab.FACTION_ID, SPAWNS[i], Vector3.BACK))
	for unit in lab.player_units:
		if not units.has(unit):
			unit.global_position += Vector3(-15, 0, 0)
	for unit in units:
		unit.health.invulnerable = true
		lab.squads.set_entry_support(lab.squads.squad_of(unit.entity_id).squad_id, Squad.SUPPORT_FRAG)
	for i in 10:
		await physics_frame
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, Vector3(2.5, 0, 0))
	command.parameters = {Command.GATHER_PARAMETER: true,
		Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL if mode == "tactical" else Command.CLEAR_AGGRESSIVE}
	lab.dispatcher.submit(command)
	var camera := Camera3D.new()
	camera.fov = 50.0
	lab.add_child(camera)
	camera.look_at_from_position(Vector3(-0.5, 7.5, -9.5), Vector3(-0.5, 0.0, -4.0))
	camera.make_current()
	for frame in 30 * 60:
		await physics_frame
		lab.building.set_roof_hidden(true)
		var all: Array = lab.clearing._clearings.values()
		if all.is_empty():
			continue
		var clearing: RoomClearing.Clearing = all[0]
		if clearing.step_index > 0:
			break
		if mode == "tactical" and clearing.phase == RoomClearing.Phase.STACK \
				and _all_near_slots(lab, clearing):
			await _shot(out_dir.path_join("fila_costado.png"))
			break
		if mode == "aggressive" and clearing.phase == RoomClearing.Phase.GRENADE \
				and clearing.grenade_stage == RoomClearing.GrenadeStage.WAIT and lab.grenades.is_live(clearing.grenade_id):
			for k in 60:
				await physics_frame
			await _shot(out_dir.path_join("granada_dentro.png"))
			break
	quit()


## Todos los de la entrada casi en su sitio de la fila (al completarse se entra en el mismo tick).
func _all_near_slots(lab: LabHouse, clearing: RoomClearing.Clearing) -> bool:
	for unit in lab.clearing._alive(clearing):
		var goal: Vector3 = clearing.stack.get(unit.entity_id, Vector3.INF)
		if not goal.is_finite() or GroundMath.flat_distance(unit.global_position, goal) > 0.7:
			return false
	return true


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s" % file.get_file())

extends SceneTree

## JUG-258: captura en la partida: la infantería sube al Bradley, baja y, con un tiro desde la izquierda, se cubre
## detrás de la pared de la derecha. Uso:
##   Godot --resolution 1920x1080 --path . --script res://tools/capture_skirmish_dismount.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const RIFLE: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_rifle_ball.tres")


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out)
	var map := MapData.create(128, "jug258_captura")
	var spawn := map.add_spawn("A", Vector3(-20, 0, 0), 0.0, 4)
	map.add_spawn("B", Vector3(50, 0, 55), 0.0, 1)
	var facing := spawn.facing()
	var right := facing.cross(Vector3.UP)
	var at := Vector3(-20, 0, 0) - facing * MapLab.VEHICLE_SPAWN_BEHIND
	map.add_object("concrete_wall", at + right * 10.0, 0.0)
	map.add_object("concrete_wall", at + right * 10.0, 90.0)
	MapLab.pending_map = map
	var lab: MapLab = PLAY_SCENE.instantiate()
	root.add_child(lab)
	while not lab.is_ready_for_commands:
		await physics_frame
	var v := lab.vehicle_force.vehicles[0]
	await _physics(60)
	var riders: Array[Soldier] = []
	for unit in lab.player_units:
		riders.append(unit)
	lab.vehicle_force.order_embark(v, riders)
	while v.crew.count() < 3 + riders.size():
		await physics_frame
	await _physics(60 * 2)
	v.crew.dismount()
	while v.crew.is_dismounting():
		await physics_frame
	await _physics(60 * 6)
	lab.tactical_camera.center_on(v.global_position + right * 4.0)
	lab.tactical_camera.use_orthographic(40.0)
	await _shot(lab, out.path_join("partida_abanico.png"))
	var xf := v.global_transform
	v.damage_model.resolve_hit(xf * Vector3(-1.8, 1.0, 0.0), xf.basis * Vector3.RIGHT, xf.basis * Vector3.LEFT, RIFLE, 150.0, "ENEMIGO")
	await _physics(60 * 14)
	await _shot(lab, out.path_join("partida_cubierta.png"))
	quit()


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(lab: Node, path: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])

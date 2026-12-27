extends SceneTree

## JUG-291 y 292: el BTR-82A del Bando B en la partida (laboratorio de explosiones): panel con sus botones, y huellas de
## neumáticos en el barro. Uso (con ventana):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_btr82a_game.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")

var _out: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(_out)
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	print("[BTR] vehículos: ", lab.vehicle_force.vehicles.map(func(v: TrackedVehicle) -> String: return "%s %s" % [v.entity_id, v.global_position]))
	# Ese mapa no tiene salida del Bando B: se pone acá.
	var v := lab.vehicle_force.spawn(MapLab.ENEMY_VEHICLE, lab.map.on_ground(Vector3(-42, 0, 4)), -PI * 0.5, "B-VEH-1", "B")
	lab._man_vehicle(v, "B", 7)
	var driver: VehicleDriver = lab.vehicle_force.drivers[v]
	print("[BTR] adentro: ", v.crew.count())
	lab.set_controlled_faction("B")
	lab.vehicle_force.set_selected([v] as Array[TrackedVehicle])
	v.place_on_ground(lab.map.on_ground(Vector3(-42, 0, 4)), -PI * 0.5)
	for i in 60:
		await physics_frame
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	for i in 260:
		v.set_drive(0.3, 0.0 if i < 130 else 0.8)
		await physics_frame
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	for i in 40:
		await physics_frame
	for i in v.wheel_nodes().size():
		var node := v.wheel_nodes()[i]
		if node != null and i < v.road_wheels.size():
			print("[BTR] rueda %d: fondo %.3f, suelo %.3f, contacto %s" % [i, node.global_position.y - v.road_wheels[i].radius, v.state.wheel_ground[i].y, v.state.wheel_contact[i]])
	await _shot(camera, v, "g1_panel.png", Vector3(-7, 4, 9))
	await _shot(camera, v, "g2_huellas.png", Vector3(3, 7, 15))
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	await _shot(camera, v, "g3_huella_cerca.png", Vector3(1.5, 2.2, 9.5), Vector3(0.3, 0, 5.5))
	print("[BTR] conductor ", driver.status_name())
	quit()


func _shot(camera: Camera3D, v: TrackedVehicle, file: String, from: Vector3, look: Vector3 = Vector3(0, 0.6, 2)) -> void:
	var xf := Transform3D(Basis(Vector3.UP, v.global_rotation.y), v.global_position)
	camera.make_current()
	camera.fov = 50.0
	camera.look_at_from_position(xf * from, xf * look)
	for i in 20:
		await process_frame
		camera.make_current()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(file))

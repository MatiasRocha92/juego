extends SceneTree

## JUG-280: el Bradley cruza un monte de árboles chicos: cuadros del antes, el empujón, la caída y lo que queda aplastado.
##   Godot --path . --script res://tools/capture_vehicle_trees.gd -- <carpeta absoluta>

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var map := MapData.create(128, "captura_blindado")
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(110)
	map.add_spawn("A", Vector3(-50, 0, 50), 180.0, 1)
	var kinds: Array[String] = ["tree", "tree_pine", "tree_pine_young", "tree"]
	map.add_object(kinds[0], Vector3(0.6, 0, 1.0), 40.0)
	map.add_object(kinds[1], Vector3(-0.9, 0, -8.0), 90.0)
	map.add_object(kinds[3], Vector3(6.0, 0, -6.0), 10.0)
	map.add_object("tree_broad", Vector3(11, 0, -8), 20.0)
	MapLab.pending_map = map
	var lab := (load("res://content/maps/play/map_play.tscn") as PackedScene).instantiate() as MapLab
	root.add_child(lab)
	await _steps(30)
	var v := lab.vehicle_force.vehicles[0]
	v.place_on_ground(lab.map.on_ground(Vector3(0, 0, 13)), 0.0)
	var camera := Camera3D.new()
	camera.fov = 55.0
	root.add_child(camera)
	camera.look_at_from_position(Vector3(-15, 6.5, 7), Vector3(0, 1.5, -1))
	camera.make_current()
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	await _steps(60)
	lab.vehicle_force.drivers[v].set_physics_process(false)
	var shots := {1: "a", 200: "b", 215: "c", 230: "d", 250: "e", 275: "f"}
	for step in 331:
		v.set_drive(1.0 if step < 325 else 0.0, 0.0)
		await physics_frame
		camera.make_current()
		if shots.has(step):
			await _shot("%s/%s.png" % [out, shots[step]])
	v.set_brake(true)
	await _steps(200)
	camera.look_at_from_position(Vector3(-7, 4.5, 4), Vector3(0, 0, -4))
	await _steps(10)
	await _shot(out + "/g.png")
	print("[CAPTURA] volteados %d, aplastados %d, posición %s" % [lab.vehicle_force.tree_pusher.pushed, lab.vehicle_force.tree_pusher.flattened, v.global_position])
	quit()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _steps(count: int) -> void:
	for i in count:
		await physics_frame

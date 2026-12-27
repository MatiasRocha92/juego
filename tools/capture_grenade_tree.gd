extends SceneTree

## JUG-281: una M67 (o un 155, con «155») a 2,5 m de un árbol: cuadros antes y después. Mide cuánto cambia la copa entre cuadros.
##   Godot --path . --script res://tools/capture_grenade_tree.gd -- <carpeta absoluta> [155]

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var big := args.has("155")
	var map := MapData.create(128, "captura_granada")
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(110)
	map.add_spawn("A", Vector3(-50, 0, 50), 180.0, 1)
	map.add_object("tree", Vector3(0, 0, 0), 40.0)
	MapLab.pending_map = map
	var lab := (load("res://content/maps/play/map_play.tscn") as PackedScene).instantiate() as MapLab
	root.add_child(lab)
	var camera := Camera3D.new()
	camera.fov = 50.0
	root.add_child(camera)
	camera.look_at_from_position(Vector3(1, 4, 14), Vector3(1, 3.6, 0))
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	for i in 60:
		await process_frame
		camera.make_current()
	var shell := load("res://content/definitions/weapons/explosive_%s.tres" % ("artillery_155" if big else "m67")) as ExplosiveDefinition
	await _shot(args[0] + "/0.png")
	lab.explosions.detonate(shell, lab.map.on_ground(Vector3(9.0 if big else 2.5, 0, 0)))
	print("[GRANADA] hojas %d, copa %.3f, ramas %d, troncos %d" % [lab.vegetation.pending(), VegetationBlast.loss_of(lab.find_children("Tree", "MeshInstance3D", true, false)[0]),
		lab.tree_breaker.broken_branches, lab.tree_breaker.broken_trunks])
	var frame := 0
	for stop: int in [6, 14, 30, 60, 120]:
		while frame < stop:
			await process_frame
			frame += 1
		await _shot("%s/%d.png" % [args[0], stop])
	quit()


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

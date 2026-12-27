extends SceneTree

## JUG-284: hojas que caen sobre una trinchera ya cavada (izquierda) y hojas que estaban en el suelo donde después se cava (derecha).
##   Godot --path . --script res://tools/capture_trench_leaves.gd -- <carpeta absoluta>

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var map := MapData.create(128, "hojas")
	map.add_spawn("A", Vector3(-50, 0, 50), 180.0, 1)
	map.add_object("tree", Vector3(-6, 0, -4.5), 0.0)
	map.add_object("tree", Vector3(6, 0, -4.5), 70.0)
	MapLab.pending_map = map
	var lab := (load("res://content/maps/play/map_play.tscn") as PackedScene).instantiate() as MapLab
	root.add_child(lab)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 50.0
	camera.look_at_from_position(Vector3(0, 7, 9), Vector3(0, -0.5, 0))
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	await _wait(40)
	_dig(lab, -10.0, -1.5)
	await _wait(30)
	for body in lab.find_children("Tree", "MeshInstance3D", true, false):
		var tree := body as MeshInstance3D
		lab.vegetation._drop(tree, tree.global_position + Vector3(0, 1, -5), 6.0, 700, 1)
	await _wait(700)
	camera.make_current()
	await _wait(3)
	root.get_texture().get_image().save_png(out + "/1.png")
	_dig(lab, 1.5, 10.0)
	await _wait(200)
	camera.make_current()
	await _wait(3)
	root.get_texture().get_image().save_png(out + "/2.png")
	quit()


func _dig(lab: MapLab, from: float, to: float) -> void:
	var trench := lab.trenches.add_trench(PackedVector3Array([lab.map.on_ground(Vector3(from, 0, 0)), lab.map.on_ground(Vector3(to, 0, 0))]))
	trench.dig_all()
	lab.trenches.mark_dirty(trench)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

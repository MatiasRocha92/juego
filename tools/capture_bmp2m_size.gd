extends SceneTree

## JUG-296: el BMP-2M junto a soldados de pie, el BTR-82A y el Bradley, de costado y sin perspectiva, para comparar tamaños.
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_bmp2m_size.gd -- <carpeta>


func _initialize() -> void:
	_run()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var lab: VehicleLab = (load("res://content/maps/labs/lab_vehicle.tscn") as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	root.add_child(lab)
	await _wait(5)
	lab.set_process(false)
	var list: Array[TrackedVehicle] = []
	var x := 0.0
	for path: String in ["bmp_2m", "btr_82a", "bradley_m3a3"]:
		list.append(lab.spawn_vehicle(Vector3(60.0, 0.0, 40.0 + x), 0.0, "T-" + path, load("res://content/definitions/vehicles/%s.tres" % path)))
		x += 11.0
	lab.man_vehicle(list[0], 10)
	await _wait(5)
	list[0].crew.dismount()
	await _wait(60 * 9)
	var i := 0
	for m in list[0].crew.dismount_group.members.duplicate():
		var s: Soldier = m["soldier"]
		s.vehicle_group = null
		s.set_physics_process(false)
		s.global_position = Vector3(57.4, lab.ground_height(57.4, 35.7), 35.7 + i * 1.6 if i < 6 else 46.5)
		i += 1
	list[0].crew.dismount_group.members.clear()
	await _wait(5)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.5
	for shot: Array in [["15_tamano_costado.png", Vector3(30.0, 2.4, 42.5), Vector3(60.0, 2.4, 42.5), 7.5], ["16_tamano_todos.png", Vector3(30.0, 6.0, 51.0), Vector3(60.0, 2.0, 51.0), 18.5]]:
		camera.size = shot[3]
		camera.look_at_from_position(shot[1], shot[2])
		camera.make_current()
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(shot[0]))
		print("[CAPTURE] ", shot[0])
	quit()


func _wait(n: int) -> void:
	for i in n:
		await physics_frame

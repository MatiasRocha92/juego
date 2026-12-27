extends SceneTree

## JUG-294: capturas de las ruedas de un vehículo que explota.
## Uso (con ventana): godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_wheel_wreck.gd -- <carpeta> [btr|bradley]

var _cam: Camera3D
var _out: String


func _initialize() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String, from: Vector3, to: Vector3) -> void:
	_cam.look_at_from_position(from, to)
	_cam.make_current()
	await _frames(2)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _run() -> void:
	var kind := OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else "btr"
	var lab := (load("res://content/maps/labs/lab_vehicle.tscn") as PackedScene).instantiate() as VehicleLab
	lab.manual_control = false
	lab.with_sound = false
	root.add_child(lab)
	await _frames(20)
	lab.set_process(false)
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_cam = Camera3D.new()
	_cam.fov = 45.0
	root.add_child(_cam)
	var path := "btr_82a" if kind == "btr" else "bradley_m3a3"
	var v := lab.spawn_vehicle(Vector3(45.0, 0.0, 60.0), 0.0, "RUINA", load("res://content/definitions/vehicles/%s.tres" % path))
	await _frames(60)
	var p := v.global_position
	(v.damage_model.effects as VehicleDamageEffects).turret_toss_next = 0 if kind == "btr" else 1
	v.damage_model.dev_explode()
	for k in 4:
		await _frames(18)
		await _shot("%s_1_vuelo_%d" % [kind, k], p + Vector3(-15.0, 4.0, 6.0), p + Vector3(0.0, 1.5, 0.0))
	await _frames(60 * 22)
	await _shot(kind + "_2_izquierda", p + Vector3(-9.0, 2.2, -2.0), p + Vector3(0.0, 0.5, 0.0))
	await _shot(kind + "_3_derecha", p + Vector3(9.0, 2.2, 2.0), p + Vector3(0.0, 0.5, 0.0))
	await _shot(kind + "_4_cerca", p + Vector3(-4.6, 1.0, -4.6), p + Vector3(-1.0, 0.4, -1.0))
	await _shot(kind + "_5_arriba", p + Vector3(-10.0, 14.0, 12.0), p)
	quit()

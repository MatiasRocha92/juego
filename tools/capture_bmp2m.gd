extends SceneTree

## JUG-295: capturas del BMP-2M en el laboratorio de vehículos. Uso:
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_bmp2m.gd -- <carpeta>

const LAB_SCENE := "res://content/maps/labs/lab_vehicle.tscn"
const BMP: VehicleDefinition = preload("res://content/definitions/vehicles/bmp_2m.tres")

var _out: String
var _camera: Camera3D
var _v: TrackedVehicle


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	var lab: VehicleLab = (load(LAB_SCENE) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	root.add_child(lab)
	await _wait(5)
	lab.set_process(false)
	_v = lab.spawn_vehicle(Vector3(45.0, 0.0, 30.0), 0.0, "BMP-C", BMP)
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.current = true
	await _wait(60)
	if args.has("--wreck"):
		_v.damage_model.dev_explode()
		await _wait(240)
		await _shot("13_destruido.png", Vector3(-7.0, 3.5, -5.0), Vector3(0, 0.8, 0))
		await _shot("14_destruido_atras.png", Vector3(5.0, 3.0, 7.5), Vector3(0, 0.8, 0))
		quit()
		return
	if args.has("--missile"):
		await _missile(lab)
		quit()
		return
	await _shot("01_adelante.png", Vector3(-6.0, 3.0, -6.0), Vector3(0, 1.2, 0))
	await _shot("02_atras.png", Vector3(5.0, 3.2, 7.0), Vector3(0, 1.2, 0))
	await _shot("03_oruga.png", Vector3(-5.2, 1.1, 0.0), Vector3(0, 0.8, 0))
	await _shot("03b_pinon.png", Vector3(-3.4, 1.0, -4.2), Vector3(-1.2, 0.7, -1.9))
	_v.open_ramp()
	await _wait(120)
	await _shot("04_puertas.png", Vector3(2.4, 2.2, 7.2), Vector3(0, 1.0, 2.8))
	await _shot("05_adentro.png", Vector3(0.2, 1.5, 5.2), Vector3(0.0, 1.0, 1.5))
	lab.man_vehicle(_v, 10)
	await _wait(3)
	await _shot("05b_sentados.png", Vector3(0.6, 1.6, 5.4), Vector3(0.0, 1.0, 1.5))
	_v.crew.dismount()
	await _wait(170)
	await _shot("06_bajando.png", Vector3(-6.0, 4.0, 10.0), Vector3(0, 0.8, 3.5))
	await _wait(60 * 8)
	await _shot("07_desplegados.png", Vector3(-10.0, 10.0, 15.0), Vector3(0, 0.5, 2.5))
	_v.set_drive(0.3, 1.0)
	await _wait(150)
	await _shot("08_doblando.png", Vector3(-6.0, 3.0, -7.0), Vector3(0, 0.8, -1.0))
	_v.set_drive(0.0, 0.0)
	_v.set_brake(true)
	_v.aim_angles(40.0, 20.0)
	await _wait(120)
	await _shot("09_torreta.png", Vector3(-3.5, 4.2, 3.5), Vector3(0.0, 2.2, 0.6))
	_v.set_trigger(true)
	for k in 12:
		await _wait(1)
		if _v.gun.shots_fired >= 2:
			break
	await _shot("10_disparo.png", Vector3(-3.0, 3.0, -6.5), Vector3(0.8, 2.2, 0.0), 0)
	_v.set_trigger(false)
	await _wait(60)
	quit()


func _missile(lab: VehicleLab) -> void:
	var far := Vector3(75.0, 0.0, -110.0)
	_v = lab.spawn_vehicle(Vector3(75.0, 0.0, 30.0), 0.0, "BMP-M", BMP)
	lab.gunners[_v].fire_missile(far, null)
	for k in 400:
		await _wait(1)
		if _v.missile_launcher.missile != null:
			break
	await _wait(3)
	await _shot("11_misil.png", Vector3(-6.0, 3.5, 2.0), Vector3(0.0, 2.0, -3.0), 0)
	await _wait(200)
	await _shot("12_tubo_vacio.png", Vector3(-3.0, 3.0, -3.5), Vector3(-0.6, 2.0, 0.6))


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func _shot(file: String, from: Vector3, look: Vector3, settle: int = 3) -> void:
	var xf := Transform3D(Basis(Vector3.UP, _v.global_rotation.y), _v.global_position)
	_camera.make_current()
	_camera.fov = 50.0
	_camera.look_at_from_position(xf * from, xf * look)
	for i in settle:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(file))
	print("[CAPTURE] ", file)

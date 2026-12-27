extends SceneTree

## JUG-291 y 292: capturas del BTR-82A en el laboratorio de vehículos. Uso:
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_btr82a.gd -- <carpeta>

const LAB_SCENE := "res://content/maps/labs/lab_vehicle.tscn"
const BTR: VehicleDefinition = preload("res://content/definitions/vehicles/btr_82a.tres")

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
	_v = lab.spawn_vehicle(Vector3(45.0, 0.0, 30.0), 0.0, "BTR-C", BTR)
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.current = true
	await _wait(60)
	await _shot("01_cerrado_izq.png", Vector3(-7.0, 3.0, -6.0), Vector3(0, 1.1, 0))
	await _shot("02_cerrado_atras.png", Vector3(6.0, 3.2, 7.5), Vector3(0, 1.1, 0))
	_v.open_ramp()
	await _wait(30)
	await _shot("03_puerta_mitad.png", Vector3(-5.5, 2.2, 2.0), Vector3(-1.0, 1.1, 0.2))
	await _wait(100)
	await _shot("04_puerta_abierta.png", Vector3(-5.5, 2.2, 2.0), Vector3(-1.0, 1.1, 0.2))
	await _shot("04b_puerta_cerca.png", Vector3(-3.6, 1.9, -2.6), Vector3(-1.2, 1.5, -0.6))
	await _shot("05_puerta_adentro.png", Vector3(-3.4, 1.7, 0.6), Vector3(0.0, 1.2, 0.2))
	lab.man_vehicle(_v, 10)
	await _wait(3)
	_v.crew.dismount()
	await _wait(150)
	await _shot("06_bajando.png", Vector3(-9.0, 5.0, 6.0), Vector3(0, 0.8, 0.5))
	await _wait(60 * 9)
	await _shot("07_desplegados.png", Vector3(-11.0, 11.0, 13.0), Vector3(0, 0.5, 0.5))
	_v.set_drive(0.3, 1.0)
	await _wait(150)
	await _shot("08_doblando.png", Vector3(-6.0, 3.0, -7.0), Vector3(0, 0.8, -1.0))
	await _shot("08b_ruedas.png", Vector3(-3.0, 0.5, -5.5), Vector3(-0.6, 0.4, -1.4))
	await _wait(240)
	await _shot("09_huellas.png", Vector3(-4.0, 9.0, 14.0), Vector3(0, 0.0, 3.0))
	_v.set_drive(0.0, 0.0)
	_v.set_brake(true)
	_v.aim_angles(60.0, 35.0)
	await _wait(120)
	_v.set_trigger(true)
	for k in 12:
		await _wait(1)
		if _v.gun.shots_fired >= 2:
			break
	await _shot("10_disparo.png", Vector3(-3.0, 3.0, -6.5), Vector3(0.8, 2.2, 0.0), 0)
	_v.set_trigger(false)
	quit()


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

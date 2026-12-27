extends SceneTree

## JUG-293: capturas de las ruedas del BTR-82A en cada etapa y de las vainas.
## Uso (con ventana): godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_btr_tires.gd -- <carpeta>

const BTR: VehicleDefinition = preload("res://content/definitions/vehicles/btr_82a.tres")
const AT := Vector3(45.0, 0.0, 60.0)

var _lab: VehicleLab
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
	_cam.global_position = from
	_cam.look_at(to)
	_cam.make_current()
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _run() -> void:
	_lab = (load("res://content/maps/labs/lab_vehicle.tscn") as PackedScene).instantiate() as VehicleLab
	_lab.manual_control = false
	root.add_child(_lab)
	await _frames(20)
	_lab.set_process(false)
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_cam = Camera3D.new()
	_cam.fov = 45.0
	root.add_child(_cam)
	var v := _lab.spawn_vehicle(AT, 0.0, "BTR-FOTO", BTR)
	await _frames(60)
	# Izquierda, de adelante a atrás: desinflada, reventada, en llanta, arrancada.
	for i in 4:
		v.tires.set_stage(i, i + 1, Vector3(-2.0, 1.0, 0.0) if i == 3 else Vector3.ZERO)
	await _frames(150)
	var p := v.global_position
	await _shot("1_etapas_lado", p + Vector3(-9.0, 1.6, 0.0), p + Vector3(0.0, 0.7, 0.0))
	for i in 4:
		var c := v.global_transform * v.road_wheel_center(i)
		await _shot("2_rueda_%d_%s" % [i + 1, VehicleTires.STAGE_TEXT[i + 1].replace(" ", "_")], c + Vector3(-2.6, 0.35, -0.9), c)
	await _shot("3_frente", p + Vector3(-2.0, 1.2, -10.0), p + Vector3(0.0, 0.9, 0.0))
	v.set_drive(0.5, 0.0)
	await _frames(150)
	p = v.global_position
	await _shot("4_andando", p + Vector3(-8.0, 2.4, 5.0), p + Vector3(0.0, 0.7, 0.0))
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	v.damage_model.dev_restore()
	await _frames(90)
	v.set_brake(false)
	for i in 8:
		v.tires.set_stage(i, VehicleTires.Stage.FLAT)
	await _frames(90)
	p = v.global_position
	await _shot("5_todas_desinfladas", p + Vector3(-9.0, 1.4, -3.0), p + Vector3(0.0, 0.7, 0.0))
	v.damage_model.dev_restore()
	await _frames(60)
	v.set_trigger(true)
	for k in 150:
		await _frames(1)
		if k == 60:
			await _shot("6_vainas_saliendo", v.global_position + Vector3(6.0, 3.0, 9.0), v.global_position + Vector3(3.0, 1.8, 0.0))
	v.set_trigger(false)
	await _frames(240)
	p = v.global_position
	await _shot("7_vainas_suelo", p + Vector3(13.0, 4.5, 6.0), p + Vector3(6.0, 0.0, -2.0))
	quit()

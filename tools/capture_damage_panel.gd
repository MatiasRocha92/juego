extends SceneTree

## JUG-253: capturas del panel de daño del vehículo en el laboratorio. Uso:
##   Godot --resolution 1920x1080 --path . --script res://tools/capture_damage_panel.gd -- <carpeta> <sufijo>
## Guarda panel_sano_<sufijo>, panel_danado_<sufijo> (motor, transmisión, munición, dos ruedas, oruga gastada, fuego y
## artillero herido) y panel_cortada_<sufijo> (oruga cortada, aro destruido).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _suffix: String
var _lab: VehicleLab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_suffix = args[1] if args.size() > 1 else "1920"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	_lab.crew_size = 6
	root.add_child(_lab)
	await process_frame
	var v := _lab.vehicle
	await _physics(90)
	_lab.camera_mode = 0
	_lab._orbit_yaw = 0.7
	_lab._orbit_pitch = 0.45
	_lab._orbit_distance = 16.0
	_lab.selected.append(v)
	await _shot("panel_sano_%s.png" % _suffix)
	var model := v.damage_model
	model.reseed(3)
	model._damage_component_raw("engine", float(model.max_health["engine"]) * 0.6)
	model._damage_component_raw("transmission", float(model.max_health["transmission"]) * 0.6)
	model._damage_component_raw("ammo_stowed", float(model.max_health["ammo_stowed"]) * 0.7)
	var left: Array[int] = []
	for i in v.road_wheels.size():
		if v.road_track[i] == 0:
			left.append(i)
	for i in left.slice(2, 4):
		model._damage_component_raw("wheel_%d" % i, 1.0e6)
	v.damage_track(1, 45.0, v.global_transform * Vector3(1.6, 0.4, 0.0))
	model.dev_start_fire("fuel_upper")
	var gunner := v.crew.occupant("gunner")
	if gunner != null:
		var event := _lab.damage.new_event("CAPTURA", gunner.entity_id, gunner.global_position, "bullet", 35.0, _lab.clock.tick)
		event.hit_zone = "arm_l"
		_lab.damage.apply(event)
	v.aim_angles(35.0, 0.0)
	await _physics(90)
	await _shot("panel_danado_%s.png" % _suffix)
	model.dev_restore()
	await _physics(5)
	v.damage_track(0, 1.0e6, v.global_transform * Vector3(-1.6, 0.4, 0.0))
	model._damage_component_raw("turret_ring", 1.0e6)
	await _physics(30)
	await _shot("panel_cortada_%s.png" % _suffix)
	# JUG-256: de atrás, para ver la inclinación hacia la oruga cortada.
	_lab.selected.clear()
	_lab._orbit_yaw = 0.0
	_lab._orbit_pitch = 0.08
	_lab._orbit_distance = 11.0
	await _physics(60)
	await _shot("cortada_inclinado_%s.png" % _suffix)
	quit()


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])

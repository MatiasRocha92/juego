extends SceneTree

## JUG-225: capturas de la rampa trasera y del compartimento de tropas del Bradley. Uso:
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_bradley_ramp.gd -- <carpeta> [modelo|lab]
## modelo: el glb solo (sirve también para el «antes»), con el nodo Ramp girado a mano si existe.
## lab (por defecto): el Bradley del laboratorio de vehículos con el componente de rampa de verdad:
##   cerrada, a mitad, abierta tocando el suelo (atrás y costado), el interior visto desde atrás con la
##   rampa abierta, desde arriba con el techo oculto (los 8 asientos, con marcas en los puntos del rig),
##   y la rampa apoyada sobre un escalón más alto.

const MODEL := "res://assets/vehicles/blue/bradley_m3a3/bradley_m3a3.glb"
const LAB_SCENE := "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _camera: Camera3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode := String(args[1]) if args.size() > 1 else "lab"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	if mode == "modelo":
		await _model_shots()
	else:
		await _lab_shots()
	quit()


# --- Modelo solo ---------------------------------------------------------------------------

func _model_shots() -> void:
	_build_stage()
	var vehicle: Node3D = (load(MODEL) as PackedScene).instantiate()
	root.add_child(vehicle)
	await process_frame
	var ramp: Node3D = vehicle.find_child("Ramp", true, false)
	print("[CAPTURE] Ramp: ", ramp != null, " rest=", ramp.transform if ramp != null else "")
	await _model_set(vehicle, ramp, "cerrada", 0.0)
	if ramp == null:
		return
	var rig: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/vehicles/blue/bradley_m3a3/rig.json"))
	var data: Dictionary = rig["ramp"]
	var closed := float(data["closed_angle_deg"])
	var open := float(data["open_angle_deg"])
	await _model_set(vehicle, ramp, "mitad", (open - closed) * 0.5)
	await _model_set(vehicle, ramp, "abierta", open - closed)


func _model_set(vehicle: Node3D, ramp: Node3D, label: String, delta_deg: float) -> void:
	var rest: Transform3D = ramp.get_meta("rest", ramp.transform) if ramp != null else Transform3D.IDENTITY
	if ramp != null:
		ramp.set_meta("rest", rest)
		ramp.transform = rest * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(delta_deg)), Vector3.ZERO)
	await _shot("m_%s_atras.png" % label, Vector3(0.6, 1.8, 10.5), Vector3(0, 1.0, 2.6), 40.0)
	await _shot("m_%s_atras_tres_cuartos.png" % label, Vector3(6.5, 3.2, 8.5), Vector3(0, 1.0, 2.0), 45.0)
	await _shot("m_%s_costado.png" % label, Vector3(-9.5, 1.4, 2.4), Vector3(0, 0.9, 2.4), 45.0)
	await _shot("m_%s_cerca.png" % label, Vector3(1.6, 1.4, 6.6), Vector3(0, 1.0, 2.4), 45.0)


# --- Laboratorio ---------------------------------------------------------------------------

func _lab_shots() -> void:
	var lab: Node3D = (load(LAB_SCENE) as PackedScene).instantiate()
	lab.set("manual_control", false)
	lab.set("with_sound", false)
	root.add_child(lab)
	lab.set("camera_locked", true)
	for i in 30:
		await physics_frame
	var v: TrackedVehicle = lab.get("vehicle")
	_camera = lab.get("camera")
	_camera.fov = 45.0
	var ramp := v.ramp
	if ramp == null:
		push_error("el vehículo no tiene rampa")
		return
	var base := v.global_transform
	var at := func(local: Vector3) -> Vector3: return base * local
	print("[CAPTURE] rampa: cerrada %.1f°, abierta %.1f°, estado %s" % [ramp.closed_angle_deg(), ramp.open_angle_deg(), ramp.state_name()])
	await _lab_views(v, at, "1_cerrada")
	ramp.open()
	var half := (ramp.lower_seconds() * 0.5)
	await _wait_seconds(half)
	print("[CAPTURE] a mitad: %.1f° (%s)" % [ramp.angle_deg(), ramp.state_name()])
	ramp.freeze = true
	await _lab_views(v, at, "2_mitad")
	ramp.freeze = false
	await _wait_until(func() -> bool: return ramp.state == VehicleRamp.State.OPEN, 20.0)
	print("[CAPTURE] abierta: %.1f° contacto=%s punta=%s" % [ramp.angle_deg(), ramp.ground_contact, ramp.tip_world()])
	await _lab_views(v, at, "3_abierta")
	# Interior desde atrás, a la altura de un soldado, y de cerca.
	await _shot("4_interior_atras.png", at.call(Vector3(0.0, 1.45, 7.2)), at.call(Vector3(0.0, 1.05, 1.2)), 50.0)
	await _shot("4_interior_atras_cerca.png", at.call(Vector3(0.25, 1.25, 4.4)), at.call(Vector3(0.0, 1.0, 1.0)), 60.0)
	await _shot("4_interior_atras_bajo.png", at.call(Vector3(-0.6, 0.75, 5.2)), at.call(Vector3(0.1, 1.1, 1.0)), 55.0)
	# Desde arriba sin el techo (sin la malla del casco, la torreta ni el techo de adentro) y con los asientos marcados.
	var hull_mesh := v.find_child("Hull", true, false) as MeshInstance3D
	var saved_mesh: Mesh = hull_mesh.mesh
	hull_mesh.mesh = null
	v.turret_node.visible = false
	var ceiling := v.find_child("InteriorCeiling", true, false) as Node3D
	ceiling.visible = false
	var marks: Array[Node3D] = []
	for seat in v.rig.seats:
		marks.append(_marker(v, seat.position, Color(1, 0.2, 0.1)))
		marks.append(_marker(v, seat.position + seat.forward * 0.25, Color(1, 0.9, 0.1), 0.03))
	marks.append(_marker(v, v.rig.exit_point, Color(0.2, 0.6, 1.0), 0.08))
	await _shot("5_arriba_sin_techo.png", at.call(Vector3(0.0, 7.5, 1.6)), at.call(Vector3(0.0, 0.5, 1.6)), 40.0)
	await _shot("5_arriba_sin_techo_tres_cuartos.png", at.call(Vector3(2.8, 4.6, 4.8)), at.call(Vector3(0.0, 0.8, 1.6)), 50.0)
	for m in marks:
		m.queue_free()
	hull_mesh.mesh = saved_mesh
	v.turret_node.visible = true
	ceiling.visible = true
	# Sube y vuelve a cerrar.
	ramp.close()
	await _wait_until(func() -> bool: return ramp.state == VehicleRamp.State.CLOSED, 20.0)
	print("[CAPTURE] cerrada otra vez: %.1f° (%s)" % [ramp.angle_deg(), ramp.state_name()])
	await _shot("6_cerrada_otra_vez.png", at.call(Vector3(0.6, 1.8, 10.5)), at.call(Vector3(0, 1.0, 2.6)), 40.0)
	# Suelo más alto detrás: un escalón de 0,3 m; la rampa se detiene al tocarlo.
	var step: StaticBody3D = lab.call("add_obstacle", base * Vector3(0.0, 0.0, 5.0), Vector3(4.0, 0.3, 3.0), 0.0, "RampStep")
	for i in 3:
		await physics_frame
	ramp.open()
	await _wait_until(func() -> bool: return ramp.state == VehicleRamp.State.OPEN, 20.0)
	print("[CAPTURE] escalón: %.1f° contacto=%s" % [ramp.angle_deg(), ramp.ground_contact])
	await _shot("7_escalon_costado.png", at.call(Vector3(-8.0, 1.2, 3.6)), at.call(Vector3(0, 0.6, 3.6)), 40.0)
	await _shot("7_escalon_atras.png", at.call(Vector3(3.5, 2.2, 9.0)), at.call(Vector3(0, 0.6, 3.4)), 45.0)
	lab.call("remove_obstacle", step)


func _lab_views(v: TrackedVehicle, at: Callable, label: String) -> void:
	await _shot("%s_atras.png" % label, at.call(Vector3(0.6, 1.8, 10.5)), at.call(Vector3(0, 1.0, 2.6)), 40.0)
	await _shot("%s_atras_tres_cuartos.png" % label, at.call(Vector3(6.5, 3.2, 8.5)), at.call(Vector3(0, 1.0, 2.0)), 45.0)
	await _shot("%s_costado.png" % label, at.call(Vector3(-9.0, 1.3, 2.6)), at.call(Vector3(0, 0.8, 2.6)), 40.0)


func _wait_seconds(seconds: float) -> void:
	var frames := int(seconds * Engine.physics_ticks_per_second)
	for i in frames:
		await physics_frame


func _wait_until(condition: Callable, timeout: float) -> void:
	var frames := int(timeout * Engine.physics_ticks_per_second)
	for i in frames:
		if condition.call():
			return
		await physics_frame


func _marker(parent: Node3D, local_pos: Vector3, color: Color, radius: float = 0.06) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	m.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	m.material_override = mat
	parent.add_child(m)
	m.position = local_pos
	return m


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.6, 0.6)
	e.ambient_light_energy = 0.6
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 20, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.4, 0.33)
	ground.material_override = mat
	ground.position.y = -0.002
	root.add_child(ground)
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.current = true


func _shot(file_name: String, from: Vector3, target: Vector3, fov: float = 50.0) -> void:
	_camera.fov = fov
	_camera.global_position = from
	_camera.look_at(target, Vector3.UP if absf(from.x - target.x) + absf(from.z - target.z) > 0.05 else Vector3.FORWARD)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

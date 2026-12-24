extends SceneTree

## JUG-210: capturas del Bradley M3A3 preparado (y del original para comparar). Uso:
##   Godot --resolution 1600x900 --path . --script res://tools/capture_bradley_m3a3.gd -- <carpeta>
## Guarda frente, costado, tres cuartos, torreta a 45°, cañón a -20° y +65°, detalle de ruedas,
## el eslabón suelto y el original en las mismas vistas (orig_*.png).

const PREPARED := "res://assets/vehicles/blue/bradley_m3a3/bradley_m3a3.glb"
const ORIGINAL := "res://assets/vehicles/blue/low_poly_m3a3_bradley.glb"
const LINK := "res://assets/vehicles/blue/bradley_m3a3/track_link.glb"
const SOURCE_SCALE := 1.11023
const PROP_ROOTS: Array[String] = ["bone52_278", "bone61_298", "bone63_296"]

var _out_dir: String
var _camera: Camera3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_build_stage()
	var vehicle: Node3D = (load(PREPARED) as PackedScene).instantiate()
	root.add_child(vehicle)
	await process_frame
	var turret: Node3D = vehicle.find_child("Turret", true, false)
	var gun: Node3D = vehicle.find_child("Gun", true, false)
	print("[CAPTURE] nodos: ", _names(vehicle))
	print("[CAPTURE] AABB preparado: ", _aabb(vehicle, false))
	await _shot("front.png", Vector3(0, 2.2, -10.5), Vector3(0, 1.3, 0))
	await _shot("side_left.png", Vector3(-11, 1.8, 0), Vector3(0, 1.3, 0))
	await _shot("side_right.png", Vector3(11, 1.8, 0), Vector3(0, 1.3, 0))
	await _shot("three_quarter.png", Vector3(-7.5, 4.5, -8), Vector3(0, 1.2, 0))
	await _shot("rear_three_quarter.png", Vector3(7.5, 4.5, 8), Vector3(0, 1.2, 0))
	await _shot("top.png", Vector3(0, 14, 0.01), Vector3(0, 0, 0))
	await _shot("wheels_left_close.png", Vector3(-5, 0.7, -0.5), Vector3(-1.3, 0.55, -0.5), 45.0)
	await _shot("turret_close.png", Vector3(-3.5, 3.6, -4.5), Vector3(0, 2.2, -0.3), 40.0)
	turret.rotation.y = deg_to_rad(45.0)
	await _shot("turret_yaw45.png", Vector3(-7.5, 4.5, -8), Vector3(0, 1.2, 0))
	await _shot("turret_yaw45_close.png", Vector3(-4.0, 3.4, -3.6), Vector3(0, 2.0, 0.4), 40.0)
	turret.rotation.y = deg_to_rad(90.0)
	await _shot("turret_yaw90_close.png", Vector3(-4.0, 3.4, -3.6), Vector3(0, 2.0, 0.4), 40.0)
	turret.rotation.y = deg_to_rad(180.0)
	await _shot("turret_yaw180.png", Vector3(7.5, 4.5, 8), Vector3(0, 1.2, 0))
	turret.rotation.y = 0.0
	gun.rotation.x = deg_to_rad(-20.0)
	await _shot("gun_minus20_side.png", Vector3(-7, 2.2, -1.5), Vector3(0, 1.8, -1.5), 45.0)
	await _shot("gun_minus20_close.png", Vector3(-2.6, 2.4, -2.6), Vector3(0.05, 1.9, -1.8), 45.0)
	gun.rotation.x = deg_to_rad(65.0)
	await _shot("gun_plus65_side.png", Vector3(-7, 2.8, -0.5), Vector3(0, 2.6, -0.5), 45.0)
	await _shot("gun_plus65_three_quarter.png", Vector3(-6, 4.5, -6), Vector3(0, 2.6, 0))
	await _shot("gun_plus65_close.png", Vector3(-2.2, 3.0, -2.6), Vector3(0.05, 2.4, -0.6), 40.0)
	gun.rotation.x = deg_to_rad(-20.0)
	await _shot("gun_minus20_front_close.png", Vector3(1.6, 2.6, -3.6), Vector3(0.05, 2.0, -1.0), 40.0)
	gun.rotation.x = 0.0
	await _ejection_shots(gun)
	var tow: Node3D = vehicle.find_child("TowLauncher", true, false)
	tow.rotation.z = deg_to_rad(-90.0)
	await _shot("tow_raised.png", Vector3(-7.5, 4.5, -8), Vector3(0, 1.8, 0))
	tow.rotation.z = 0.0
	vehicle.queue_free()
	await process_frame
	var original: Node3D = (load(ORIGINAL) as PackedScene).instantiate()
	root.add_child(original)
	_stop_animations(original)
	original.scale = Vector3.ONE * SOURCE_SCALE
	await process_frame
	var box := _aabb(original, true)
	original.position = Vector3(-(box.position.x + box.size.x * 0.5), -box.position.y, -(box.position.z + box.size.z * 0.5))
	await process_frame
	print("[CAPTURE] AABB original (sin misiles sueltos, escalado): ", _aabb(original, true))
	await _shot("orig_front.png", Vector3(0, 2.2, -10.5), Vector3(0, 1.3, 0))
	await _shot("orig_side_left.png", Vector3(-11, 1.8, 0), Vector3(0, 1.3, 0))
	await _shot("orig_three_quarter.png", Vector3(-7.5, 4.5, -8), Vector3(0, 1.2, 0))
	await _shot("orig_rear_three_quarter.png", Vector3(7.5, 4.5, 8), Vector3(0, 1.2, 0))
	await _shot("orig_wheels_left_close.png", Vector3(-5, 0.7, -0.5), Vector3(-1.3, 0.55, -0.5), 45.0)
	await _shot("orig_turret_close.png", Vector3(-3.5, 3.6, -4.5), Vector3(0, 2.2, -0.3), 40.0)
	original.queue_free()
	await process_frame
	var link: Node3D = (load(LINK) as PackedScene).instantiate()
	root.add_child(link)
	for i in 6:
		var copy: Node3D = link.duplicate()
		copy.position = Vector3(0, 0, 0.152 * (i + 1))
		root.add_child(copy)
	await _shot("track_link.png", Vector3(0.7, 0.45, -0.5), Vector3(0, 0, 0.35), 40.0)
	await _shot("track_link_bottom.png", Vector3(0.6, -0.5, -0.4), Vector3(0, 0, 0.35), 40.0)
	quit()


## Marca la boca de expulsión de vainas (rig.json) con una esfera roja, la dirección de salida
## con una fila de esferas amarillas y una vaina suelta en la salida.
func _ejection_shots(gun: Node3D) -> void:
	var rig: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/vehicles/blue/bradley_m3a3/rig.json"))
	var g: Dictionary = rig["gun"]
	var p: Array = g["case_ejection_point"]
	var d: Array = g["case_ejection_dir"]
	var point := Vector3(p[0], p[1], p[2])
	var dir := Vector3(d[0], d[1], d[2])
	var marks: Array[Node3D] = []
	marks.append(_marker(gun, point, 0.018, Color(1, 0.1, 0.1)))
	for i in range(1, 6):
		marks.append(_marker(gun, point + dir * 0.06 * i, 0.008, Color(1, 0.9, 0.1)))
	var case_node: Node3D = (load("res://assets/vehicles/blue/bradley_m3a3/case_25mm.glb") as PackedScene).instantiate()
	gun.add_child(case_node)
	case_node.position = point + dir * 0.45
	case_node.rotation_degrees = Vector3(20, 30, 70)
	marks.append(case_node)
	var barrel: Node3D = gun.find_child("GunBarrel", true, false)
	await _shot("ejection_front_close.png", Vector3(-1.1, 2.6, -2.2), Vector3(0.05, 2.3, -0.75), 30.0)
	await _shot("ejection_side_close.png", Vector3(-1.9, 2.45, -0.8), Vector3(0.05, 2.3, -0.8), 35.0)
	await _shot("barrel_rest_side.png", Vector3(-3.2, 2.35, -1.7), Vector3(0.05, 2.28, -1.7), 45.0)
	barrel.position.z += 0.12
	print("[CAPTURE] retroceso de prueba: ", barrel.get_path(), " z=", barrel.position.z)
	await _shot("barrel_recoil_side.png", Vector3(-3.2, 2.35, -1.7), Vector3(0.05, 2.28, -1.7), 45.0)
	barrel.position.z -= 0.12
	gun.rotation.x = deg_to_rad(30.0)
	await _shot("ejection_elev30_close.png", Vector3(-1.4, 2.8, -2.0), Vector3(0.05, 2.5, -0.7), 35.0)
	gun.rotation.x = 0.0
	for m in marks:
		m.queue_free()
	var loose: Node3D = (load("res://assets/vehicles/blue/bradley_m3a3/case_25mm.glb") as PackedScene).instantiate()
	root.add_child(loose)
	loose.position = Vector3(3.0, 0.3, -4.0)
	loose.rotation_degrees = Vector3(0, 60, 0)
	await _shot("case_25mm_close.png", Vector3(3.25, 0.4, -4.15), Vector3(3.0, 0.3, -4.0), 30.0)
	loose.queue_free()


func _marker(parent: Node3D, local_pos: Vector3, radius: float, color: Color) -> MeshInstance3D:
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
	sun.rotation_degrees = Vector3(-50, -35, 0)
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
	_camera.position = from
	_camera.look_at(target, Vector3.UP if absf(from.x - target.x) + absf(from.z - target.z) > 0.05 else Vector3.FORWARD)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])


func _aabb(node: Node, skip_props: bool) -> AABB:
	var result := AABB()
	var first := true
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if skip_props and _under_prop(mi):
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func _under_prop(node: Node) -> bool:
	var p := node.get_parent()
	while p != null:
		if String(p.name) in PROP_ROOTS:
			return true
		p = p.get_parent()
	return false


func _stop_animations(node: Node) -> void:
	for player: AnimationPlayer in node.find_children("*", "AnimationPlayer", true, false):
		player.stop()


func _names(node: Node) -> String:
	var parts: PackedStringArray = []
	for child: Node in node.find_children("*", "Node3D", true, false):
		parts.append(String(node.get_path_to(child)))
	return ", ".join(parts)

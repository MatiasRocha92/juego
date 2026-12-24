extends SceneTree

## JUG-216: capturas de la colisión del casco y la torreta (piezas convexas sacadas del modelo) y de las
## vainas sobre el casco después de una ráfaga. Uso:
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_vehicle_hull.gd -- <carpeta> [prefijo]
## Guarda <prefijo>01_piezas_lado, 02_piezas_frente, 03_vainas_glacis, 04_vainas_arriba.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _prefix: String = ""
var _lab: VehicleLab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_prefix = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(_out_dir)
	# «antes»: las cajas del rig de JUG-211 (para comparar).
	TrackedVehicle.model_collision = not args.has("--boxes")
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await _physics(2)
	var v := _lab.vehicle
	_lab.camera_locked = true
	await _physics(90)
	var debug := _debug_pieces(v)
	_look(v, Vector3(-7.5, 3.2, -1.0), Vector3(0.0, 1.4, -0.6))
	await _shot("01_piezas_lado.png")
	_look(v, Vector3(-3.5, 3.6, -7.5), Vector3(0.0, 1.5, -1.5))
	await _shot("02_piezas_frente.png")
	debug.queue_free()
	v.aim_angles(0.0, 4.0)
	await _physics(60)
	v.gun.set_fire_mode(2)
	v.set_trigger(true)
	await _physics(60 * 12)
	v.set_trigger(false)
	await _physics(60 * 8)
	print("[CAPTURA] disparos %d, vainas en el suelo %d, sobre el casco %d, con física %d" % [
		v.gun.shots_fired, _lab.cases.ground_count(), _lab.cases.rider_count(), _lab.cases.active_count()])
	_look(v, Vector3(-3.2, 2.6, -5.2), Vector3(-0.4, 1.0, -2.6))
	await _shot("03_vainas_glacis.png")
	_look(v, Vector3(-1.5, 5.5, -3.5), Vector3(0.0, 1.6, -1.0))
	await _shot("04_vainas_arriba.png")
	quit()


## Dibuja las piezas de choque (malla de depuración de cada forma) encima del modelo, semitransparentes.
func _debug_pieces(v: TrackedVehicle) -> Node3D:
	var holder := Node3D.new()
	v.add_child(holder)
	var colors: Array[Color] = [Color(1, 0.2, 0.2, 0.55), Color(0.2, 0.9, 0.2, 0.55), Color(0.2, 0.4, 1, 0.55), Color(1, 0.9, 0.1, 0.55)]
	var n := 0
	for child in v.get_children():
		var collider := child as CollisionShape3D
		if collider == null or collider.disabled:
			continue
		var mi := MeshInstance3D.new()
		if collider.shape is BoxShape3D:
			var box := BoxMesh.new()
			box.size = (collider.shape as BoxShape3D).size
			var box_material := StandardMaterial3D.new()
			box_material.albedo_color = colors[n % colors.size()]
			box_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			box_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			box.material = box_material
			mi.mesh = box
			mi.transform = collider.transform
			holder.add_child(mi)
			n += 1
			continue
		if not collider.shape is ConvexPolygonShape3D:
			continue
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var points := (collider.shape as ConvexPolygonShape3D).points
		var mesh := ArrayMesh.new()
		# Prisma de 8 puntos: cuatro arriba (pares) y cuatro abajo (impares), en el orden de VehicleHullShape.
		var quads := [[0, 2, 6, 4], [1, 5, 7, 3], [0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6]]
		for q: Array in quads:
			tool.add_vertex(points[q[0]])
			tool.add_vertex(points[q[1]])
			tool.add_vertex(points[q[2]])
			tool.add_vertex(points[q[0]])
			tool.add_vertex(points[q[2]])
			tool.add_vertex(points[q[3]])
		tool.generate_normals()
		tool.commit(mesh)
		var material := StandardMaterial3D.new()
		material.albedo_color = colors[n % colors.size()]
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.surface_set_material(0, material)
		mi.mesh = mesh
		mi.transform = collider.transform
		holder.add_child(mi)
		n += 1
	print("[CAPTURA] piezas dibujadas: %d" % n)
	return holder


func _look(v: TrackedVehicle, from_local: Vector3, at_local: Vector3) -> void:
	var xf := v.global_transform
	_lab.camera.global_position = xf * from_local
	_lab.camera.look_at(xf * at_local, Vector3.UP)


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	paused = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(_prefix + file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
	paused = false

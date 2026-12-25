extends SceneTree

## JUG-266: huellas del Bradley. Abre el laboratorio de explosiones, maneja el Bradley (recto, curva, giro en el lugar
## y vuelta por encima de su huella) y saca fotos sin la interfaz. Uso (con ventana):
##   Godot --resolution 1280x720 --path . --script res://tools/capture_tracks.gd -- <carpeta> [etiqueta]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
## (acelerador, giro, segundos).
const PROGRAM: Array = [[0.3, 0.0, 6.0], [0.3, 0.4, 4.0], [0.3, 0.0, 3.0], [0.0, 1.0, 3.0], [0.0, 0.0, 1.0], [0.3, 0.0, 4.0]]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	var label: String = args[1] if args.size() > 1 else "huellas"
	DirAccess.make_dir_recursive_absolute(out)
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var v: TrackedVehicle = lab.vehicle_force.vehicles[0]
	var mud_mode := args.has("barro")
	# JUG-269: `trinchera`: una trinchera cavada atravesada 9 m delante; el Bradley la cruza.
	var trench: Trench = null
	if args.has("trinchera"):
		var fwd := -v.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var across := fwd.cross(Vector3.UP)
		var ahead := v.global_position + fwd * 9.0
		trench = lab.trenches.add_trench(PackedVector3Array([ahead - across * 6.0, ahead + across * 6.0]))
		trench.dig_all()
		lab.trenches.rebuild(trench)
		lab.trenches.finish_jobs()
	if mud_mode:
		# JUG-268: cruza el barro del laboratorio (centro -30, 4) de oeste a este, ida y vuelta marcha atrás.
		v.place_on_ground(lab.map.on_ground(Vector3(-42, 0, 4)), -PI * 0.5)
	for i in 60:
		await physics_frame
	var start := v.global_position
	var route := PackedVector3Array()
	var started := Time.get_ticks_msec()
	var program: Array = [[0.3, 0.0, 7.0], [-0.3, 0.0, 6.0], [0.3, 0.0, 4.0]] if mud_mode else PROGRAM
	if trench != null:
		program = [[0.4, 0.0, 8.0]]
	# JUG-272: `parado`: se queda en medio del barro, tras girar un poco en el lugar.
	if args.has("parado"):
		program = [[0.3, 0.0, 4.2], [0.0, 1.0, 1.2]]
	for step: Array in program:
		var frames := int(float(step[2]) * 60.0)
		for i in frames:
			v.set_drive(float(step[0]), float(step[1]))
			await physics_frame
			if i % 30 == 0:
				route.append(v.global_position)
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	for i in 60:
		await physics_frame
	print("[HUELLAS] recorrido %.1f m en línea recta, %d pisadas (%.2f ms cada una), %d cuadros de máscara, %d ms" % [
		start.distance_to(v.global_position), lab.ground_marks.stamp_count,
		lab.ground_marks.stamp_usec / 1000.0 / maxi(lab.ground_marks.stamp_count, 1), lab.ground_marks.tile_count(), Time.get_ticks_msec() - started])
	if lab.terrain_ruts != null:
		lab.terrain_ruts.flush()
		print("[SURCOS] %d vértices hundidos, %d rehechos de malla (%.1f ms cada uno), hondo en el medio del recorrido %.3f m" % [
			lab.terrain_ruts.sunk_vertices, lab.terrain_ruts.flush_count,
			lab.terrain_ruts.flush_usec / 1000.0 / maxi(lab.terrain_ruts.flush_count, 1), _deepest(lab, route)])
	var probe := ""
	for p in route:
		probe += " (%.0f,%.0f)=%.2f" % [p.x, p.z, lab.ground_marks.value_at(p + v.global_transform.basis.x * 1.4).r]
	print("[HUELLAS] recorrido:", probe)
	var mat := lab.terrain.terrain_material() as ShaderMaterial
	var tiles: Texture2DArray = mat.get_shader_parameter("marks_tiles")
	print("[HUELLAS] has_marks=%s tiles=%s rect=%s chunk0=%s" % [mat.get_shader_parameter("has_marks"), tiles, mat.get_shader_parameter("marks_rect"),
		(lab.terrain.find_children("Chunk_*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override.get_shader_parameter("has_marks")])
	if tiles != null:
		for layer in lab.ground_marks.tile_count():
			var img := RenderingServer.texture_2d_layer_get(tiles.get_rid(), layer)
			var cpu: Image = lab.ground_marks._images[layer]
			var gpu_max := 0.0
			var cpu_max := 0.0
			for y in range(0, 256, 4):
				for x in range(0, 256, 4):
					gpu_max = maxf(gpu_max, img.get_pixel(x, y).r)
					cpu_max = maxf(cpu_max, cpu.get_pixel(x, y).r)
			print("[HUELLAS] capa %d %s: gpu %.2f cpu %.2f" % [layer, lab.ground_marks._keys[layer], gpu_max, cpu_max])
	# JUG-270: `sendero`: 25 pasadas de pasos (como GrassTrample) por una curva cerca de (40, 10).
	var path_center := lab.map.on_ground(Vector3(40, 0, 10))
	if args.has("sendero"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for pass_index in 25:
			for k in 50:
				var t := k * 0.45
				var p := path_center + Vector3(t - 11.0, 0, sin(t * 0.25) * 3.0) + Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
				lab.ground_marks.wear(p, Vector2(1, cos(t * 0.25) * 0.75), lab.ground_marks.softness_at(p))
	if args.has("sendero"):
		var probe_at := path_center + Vector3(0, 0, sin(11.0 * 0.25) * 3.0)
		print("[SENDERO] en el medio %s, cuadros %d" % [lab.ground_marks.value_at(probe_at), lab.ground_marks.tile_count()])
	var shot := lab.map.on_ground(Vector3(30, 0, -30))
	if args.has("reposo"):
		for k in 5:
			lab.explosions.detonate(preload("res://content/definitions/weapons/explosive_artillery_152.tres"),
				lab.map.on_ground(shot + Vector3(k * 1.2, 0, k * 0.7)))
	else:
		lab.explosions.detonate(preload("res://content/definitions/weapons/explosive_mortar_120.tres"), shot)
	for i in 600:
		await physics_frame
	var middle := (start + v.global_position) * 0.5

	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	var a := route[route.size() / 4]
	var b := route[route.size() / 4 + 2]
	var along := (b - a).normalized()
	var views: Dictionary = {
		"arriba": [middle + Vector3(0, 34, 0.01), middle],
		"tactica": [a + Vector3(-14, 18, 14), a],
		"cerca": [b + along * 3.0 + Vector3(0, 1.8, 0) + along.cross(Vector3.UP) * 3.5, b - along * 3.0],
		"detalle": [b + Vector3(0, 4.5, 0.01), b],
		"rasante": [b + along * 7.0 + Vector3(0, 0.6, 0) + along.cross(Vector3.UP) * 0.6, b - along * 4.0],
		"trinchera": [(trench.point_at(trench.length * 0.5) if trench != null else start) + Vector3(-5, 3.5, 5), trench.point_at(trench.length * 0.5) if trench != null else start],
		"sendero": [path_center + Vector3(-12, 5, 9), path_center],
		"sendero_cerca": [path_center + Vector3(-7, 1.7, 2.5), path_center + Vector3(0, 0, 1.0)],
		"onda": [shot + Vector3(-7, 5, 7), shot],
		"giro": [v.global_position + Vector3(-7, 6, 7), v.global_position],
		"oruga": [v.global_position + Vector3(-4.5, 1.3, 4.5), v.global_position + Vector3(0, 0.3, 0)],
		"atras": [v.global_position - v.global_transform.basis.z * -8.0 + Vector3(1.5, 3.2, 0), v.global_position],
	}
	for view: String in views:
		var spec: Array = views[view]
		camera.look_at_from_position(spec[0], spec[1])
		for i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out.path_join("%s_%s.png" % [label, view])
		root.get_texture().get_image().save_png(path)
		print("[CAPTURE] ", path)
	if args.has("perf"):
		# Costo en la placa de la rejilla fina: vista llena de barro, rondas alternadas con y sin, el mínimo de cada una.
		camera.look_at_from_position(lab.map.on_ground(Vector3(-36, 0, 4)) + Vector3(0, 6, 7), lab.map.on_ground(Vector3(-30, 0, 4)))
		var view_rid := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(view_rid, true)
		var best := [INF, INF]
		var texture_args: Array = lab.terrain._fine_textures.duplicate()
		var rect_arg: Vector4 = lab.terrain._fine_rect
		for turn in 16:
			var on := turn % 2
			lab.rut_patches.visible = on == 1
			if on == 1:
				lab.terrain.set_fine(texture_args[0], texture_args[1], texture_args[2], texture_args[3], rect_arg)
			else:
				lab.terrain.set_fine(null, null, null, null, rect_arg)
			for i in 40:
				await process_frame
				if i > 10:
					best[on] = minf(best[on], RenderingServer.viewport_get_measured_render_time_gpu(view_rid))
		print("[COSTO] placa sin relieve %.2f ms, con relieve %.2f ms (%d celdas)" % [best[0], best[1], lab.rut_patches.cell_count()])
	quit()


## Lo más hondo hundido a lo largo del recorrido (en una franja de 3 m a cada lado).
func _deepest(lab: MapLab, route: PackedVector3Array) -> float:
	var best := 0.0
	for p in route:
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				best = maxf(best, lab.terrain_ruts.sunk_at(p + Vector3(dx, 0, dz)))
	return best

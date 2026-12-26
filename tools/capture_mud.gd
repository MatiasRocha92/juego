extends SceneTree

## JUG-273: barro en el vehículo, charcos en los cráteres y explosiones que salpican barro, en el laboratorio de
## explosiones. Uso (con ventana):
## Godot --resolution 1280x720 --path . --script res://tools/capture_mud.gd -- <carpeta> [vehiculo] [explosion]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELL_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const MUD := Vector3(-30, 0, 4)
var _out: String
var _camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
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
	_camera = Camera3D.new()
	_camera.fov = 55.0
	lab.add_child(_camera)
	_camera.make_current()
	if args.has("vehiculo"):
		await _vehicle(lab)
	if args.has("explosion"):
		await _explosion(lab)
	quit()


func _vehicle(lab: MapLab) -> void:
	var v: TrackedVehicle = lab.vehicle_force.vehicles[0]
	v.place_on_ground(lab.map.on_ground(MUD + Vector3(-9, 0, 0)), -PI * 0.5)
	for i in 60:
		await physics_frame
	await _shots(v, "limpio")
	for turn in 3:
		for i in 260:
			v.set_drive(0.35 if turn % 2 == 0 else -0.35, 0.0)
			await physics_frame
		if turn == 0:
			print("[BARRO] una pasada: ", lab.vehicle_force.track_marker.mud.amounts(v))
			await _shots(v, "una_pasada")
	# Lo que falta hasta muy sucio, sin esperar: 150 m más por el barro.
	for i in 30:
		lab.vehicle_force.track_marker.mud.travelled(v, 5.0, 1.0, 5.0, MUD)
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	for i in 30:
		await physics_frame
	print("[BARRO] muy sucio: ", lab.vehicle_force.track_marker.mud.amounts(v))
	await _shots(v, "sucio")
	# Costo en la placa de la capa de barro con el vehículo llenando la vista: rondas alternadas, el mínimo de cada una.
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_camera.look_at_from_position(v.global_position + v.global_transform.basis.x * 4.5 + Vector3.UP * 1.5, v.global_position + Vector3.UP)
	var best := [INF, INF]
	var parts: Array = lab.vehicle_force.track_marker.mud._coats[v].parts
	for turn in 12:
		var on := turn % 2
		for g: GeometryInstance3D in parts:
			g.material_overlay = lab.vehicle_force.damage_effects.burnt_material() if on == 1 else null
		for i in 40:
			await process_frame
			if i > 10:
				best[on] = minf(best[on], RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	print("[BARRO] placa sin capa %.2f ms, con capa %.2f ms" % [best[0], best[1]])
	# Suelo mojado, con la vista llena de barro.
	_camera.look_at_from_position(MUD + Vector3(-5, 4, 3), MUD)
	best = [INF, INF]
	for turn in 12:
		var on := turn % 2
		for node in lab.terrain.find_children("Chunk_*", "MeshInstance3D", true, false):
			((node as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("wet_amount", float(on))
		(lab.rut_patches._node.material_override as ShaderMaterial).set_shader_parameter("wet_amount", float(on))
		for i in 40:
			await process_frame
			if i > 10:
				best[on] = minf(best[on], RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	print("[BARRO] placa suelo seco %.2f ms, mojado %.2f ms" % [best[0], best[1]])


func _shots(v: TrackedVehicle, label: String) -> void:
	var b := v.global_transform.basis
	await _save("v_%s_lado" % label, v.global_position + b.x * 5.5 + b.z * 3.0 + Vector3.UP * 1.8, v.global_position + Vector3.UP * 0.7)
	await _save("v_%s_frente" % label, v.global_position - b.z * 6.5 - b.x * 3.0 + Vector3.UP * 2.6, v.global_position + Vector3.UP * 0.6)
	await _save("v_%s_cerca" % label, v.global_position + b.x * 3.2 + b.z * 1.5 + Vector3.UP * 1.2, v.global_position + b.x * 1.4 + b.z * 0.6 + Vector3.UP * 0.75)
	await _save("v_%s_huella" % label, lab_point(v, -2.0), lab_point(v, 6.0) + Vector3.DOWN * 1.8)


## Detrás del vehículo, a la altura de una persona, a `back` m (para ver la huella).
func lab_point(v: TrackedVehicle, back: float) -> Vector3:
	return MUD + Vector3(back - 3.0, 1.8, 2.5 if back < 0.0 else 0.0)


func _explosion(lab: MapLab) -> void:
	var at := lab.map.on_ground(MUD)
	_camera.look_at_from_position(at + Vector3(13, 5, 13), at + Vector3.UP * 2.0)
	for i in 20:
		await process_frame
	var usec := 0.0
	lab.explosions.detonate(SHELL_155, at)
	var worst := 0.0
	for i in 300:
		var t0 := Time.get_ticks_usec()
		await physics_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		if i in [12, 36, 75, 130]:
			await _snap("e_%03d" % i)
	print("[BARRO] manchas %d, pedazos %d, pegar %.2f ms en total, charcos %d, cuadro más largo %.1f ms" % [lab.mud_splats.splat_count(),
		lab.mud_splats.lump_count(), lab.mud_splats.usec / 1000.0, lab.puddles.count(), worst])
	for p in lab.puddles._puddles:
		p.age = CraterPuddles.FILL_DELAY_S + CraterPuddles.FILL_SECONDS - 0.1
	for i in 30:
		await physics_frame
	if lab.smoke_volumes != null:
		lab.smoke_volumes.clear()
	print("[BARRO] agua %.2f m" % lab.puddles.depth_at(at))
	for p in lab.puddles._puddles:
		var g := lab.map.grid_of(p.center)
		print("[BARRO] nivel %.2f fondo %.2f vértices %s centro %s" % [p.level, p.bottom, p.vertices.keys(), g])
		for dz in range(-3, 4):
			var row := ""
			for dx in range(-3, 4):
				row += " %6.2f" % lab.map.heights[lab.map.index_of(roundi(g.x) + dx, roundi(g.y) + dz)]
			print("[BARRO]", row)
	await _save("c_arriba", at + Vector3(0, 7, 0.05), at)
	await _save("c_cerca", at + Vector3(5, 3.2, 5), at + Vector3.DOWN * 0.5)
	await _save("c_rasante", at + Vector3(-6.0, 1.5, 2), at + Vector3.DOWN * 0.6)
	await _save("c_tactica", at + Vector3(12, 16, 12), at)
	await _save("c_manchas", at + Vector3(9, 1.6, -2), at + Vector3(5, 0, -5))


func _save(label: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for i in 12:
		await process_frame
	await _snap(label)


func _snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))

extends SceneTree

## JUG-120 (D314): capturas de un 155 mm en el laboratorio de explosiones, en campo abierto y dentro de
## la casa, a varios tiempos de la explosión (en cámara lenta para pillar la onda).
## Uso (con ventana): Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_explosion.gd -- <carpeta> [house]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
## Tiempos (s de la explosión) de cada captura.
const MOMENTS: Array[float] = [0.04, 0.12, 0.25, 0.5, 0.8, 1.1, 1.5, 2.0, 2.5, 3.0, 4.0, 10.0, 20.0]

var _out_dir: String = ""


var _weapon: ExplosiveDefinition = ARTILLERY_155


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	var only_house := args.size() > 1 and args[1] == "house"
	# JUG-126: `w=<id>` elige el explosivo (explosive_<id>.tres; 155 por defecto); `plain` lo dibuja sin
	# los ajustes visuales (como antes de JUG-126); `field` no hace la casa.
	for a in args:
		if a.begins_with("w="):
			_weapon = load("res://content/definitions/weapons/explosive_%s.tres" % a.substr(2))
	if args.has("plain"):
		_weapon = _weapon.duplicate()
		_weapon.visual_charge_kg = 0.0
		_weapon.visual_spread = 1.0
	var skip_house := args.has("field")
	# JUG-136: `fine`: rejilla fina del humo (0,375 m).
	if args.has("fine") and lab.explosions.smoke != null:
		lab.explosions.smoke.set_fine_grid(true)
	# Campo abierto: vista del juego y vista baja.
	var field := lab.map.on_ground(Vector3(14, 0, 12))
	# JUG-136: `at=x,z` explota en otro punto del campo (por ejemplo `at=14,25`, el asfalto; `at=-30,4`, el barro).
	for a in args:
		if a.begins_with("at="):
			var xz := a.substr(3).split(",")
			field = lab.map.on_ground(Vector3(float(xz[0]), 0, float(xz[1])))
	lab.tactical_camera.center_on(field)
	if not only_house:
		await _sequence(lab, field, "field_rts", null)
		var low := _camera(lab, field + Vector3(-22, 4, 20), field + Vector3(0, 5, 0))
		await _sequence(lab, field + Vector3(3, 0, -2), "field_low", low)
	if skip_house:
		Engine.time_scale = 1.0
		quit()
		return
	# Dentro de la casa (en la habitación más grande de la planta baja): desde fuera.
	var house: Building = lab.dispatcher.buildings[0]
	var best := ""
	var best_volume := 0.0
	for room_id in house.room_ids():
		var bounds := house.room(room_id).bounds
		if house.room(room_id).level == 0 and bounds.get_volume() > best_volume:
			best_volume = bounds.get_volume()
			best = room_id
	var inside := house.global_transform * house.room(best).bounds.get_center()
	# El suelo de la habitación (la casa está sobre su zócalo, por encima del terreno).
	var hit := lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		inside + Vector3.UP * 1.0, inside + Vector3.DOWN * 3.0, 1))
	if not hit.is_empty():
		inside = hit["position"]
	print("[CAPTURE] casa: habitación %s, explosión en %s" % [best, inside])
	var outside := _camera(lab, inside + Vector3(10, 6, 16), inside + Vector3(0, 1.5, 0))
	await _sequence(lab, inside, "house", outside)
	Engine.time_scale = 1.0
	quit()


## Explota un 155 mm en `point` y guarda una captura en cada MOMENTS (con `camera`, o la del juego).
func _sequence(lab: MapLab, point: Vector3, label: String, camera: Camera3D) -> void:
	lab.gas.clear()
	lab.smoke_volumes.clear()
	if camera != null:
		camera.make_current()
	else:
		lab.tactical_camera.camera.make_current()
	for i in 20:
		await process_frame
	Engine.time_scale = 0.05
	lab.explosions.detonate(_weapon, point)
	var effect := lab.explosions.last_effect
	var start := Time.get_ticks_usec()
	var age := 0.0
	for moment in MOMENTS:
		# Lento al principio (la onda dura medio segundo), normal después.
		Engine.time_scale = 0.05 if moment < 0.6 else 1.0
		while age < moment:
			await process_frame
			age += root.get_process_delta_time()
		Engine.time_scale = 0.0001
		await RenderingServer.frame_post_draw
		var path := _out_dir.path_join("%s_%04dms.png" % [label, roundi(moment * 1000.0)])
		root.get_texture().get_image().save_png(path)
		print("[CAPTURE] %s (%.2f s)" % [path, age])
	Engine.time_scale = 1.0
	# Que se acabe antes de la siguiente.
	for i in 60 * 3:
		await process_frame
		if not is_instance_valid(effect):
			break
	print("[CAPTURE] %s: %.1f s reales" % [label, (Time.get_ticks_usec() - start) / 1e6])


func _camera(lab: MapLab, from: Vector3, at: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 50.0
	lab.add_child(camera)
	camera.look_at_from_position(from, at)
	return camera

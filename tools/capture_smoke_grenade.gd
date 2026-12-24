extends SceneTree

## JUG-138 (D332): capturas de una granada de humo en el laboratorio de explosiones: en campo abierto
## (vista baja y vista del juego) y dentro de la casa, a varios tiempos desde que se enciende.
## Uso (con ventana): Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_smoke_grenade.gd -- <carpeta> [field|house]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
## Segundos desde que se enciende.
const MOMENTS: Array[float] = [0.5, 1.5, 3.0, 6.0, 12.0, 20.0, 29.0, 33.0, 38.0]

var _out_dir: String = ""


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
	var field := lab.map.on_ground(Vector3(14, 0, 12))
	lab.tactical_camera.center_on(field)
	if not args.has("house"):
		var low := _camera(lab, field + Vector3(-16, 3, 14), field + Vector3(2, 2, -2))
		await _sequence(lab, field, "field_low", low)
		await _sequence(lab, field, "field_rts", null)
	if not args.has("field"):
		var house: Building = lab.dispatcher.buildings[0]
		var best := ""
		var best_volume := 0.0
		for room_id in house.room_ids():
			var bounds := house.room(room_id).bounds
			if house.room(room_id).level == 0 and bounds.get_volume() > best_volume:
				best_volume = bounds.get_volume()
				best = room_id
		var inside := house.global_transform * house.room(best).bounds.get_center()
		var hit := lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			inside + Vector3.UP * 1.0, inside + Vector3.DOWN * 3.0, 1))
		if not hit.is_empty():
			inside = hit["position"]
		var outside := _camera(lab, inside + Vector3(10, 6, 16), inside + Vector3(0, 1.5, 0))
		await _sequence(lab, inside, "house", outside)
	quit()


## Enciende una granada de humo en `point` y guarda una captura en cada MOMENTS.
func _sequence(lab: MapLab, point: Vector3, label: String, camera: Camera3D) -> void:
	lab.smoke_volumes.clear()
	if camera != null:
		camera.make_current()
	else:
		lab.tactical_camera.camera.make_current()
	for i in 20:
		await process_frame
	lab.smoke.add_cloud(point)
	var age := 0.0
	for moment in MOMENTS:
		while age < moment:
			await process_frame
			age += root.get_process_delta_time()
		await RenderingServer.frame_post_draw
		var path := _out_dir.path_join("%s_%05dms.png" % [label, roundi(moment * 1000.0)])
		root.get_texture().get_image().save_png(path)
		print("[CAPTURE] %s (%.2f s)" % [path, age])


func _camera(lab: MapLab, from: Vector3, at: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 50.0
	lab.add_child(camera)
	camera.look_at_from_position(from, at)
	return camera

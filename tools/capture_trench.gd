extends SceneTree

## JUG-117 (D309): capturas de una trinchera en el laboratorio de cráteres. Traza una en zigzag que sube
## por la loma, la cava entera, manda a un soldado a su fondo y captura; luego un mortero de 82 mm dentro
## y un proyectil de 155 mm a 2 m de otro tramo, y captura otra vez (tierra caída y paredes cedidas).
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_trench.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const LINE: Array[Vector3] = [Vector3(6, 0, 14), Vector3(13, 0, 7), Vector3(20, 0, 10), Vector3(26, 0, 2)]

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	MapLab.pending_map = MapLab.crater_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	var first := _camera(lab, Vector3(14, 3.2, 13), Vector3(13, -0.5, 7))
	await _save(first, "before_trench.png")
	var line := PackedVector3Array()
	for p in LINE:
		line.append(lab.map.on_ground(p))
	var trench := lab.trenches.add_trench(line)
	trench.dig_all()
	lab.trenches.mark_dirty(trench)
	await _wait(5)
	print("[TRENCH] %s: %.1f m, %d tiras, %d caras" % [trench.trench_id, trench.length, trench.section_count(),
		(lab.trenches.build_faces(trench)["all"] as PackedVector3Array).size() / 3])
	# Que se rehaga la navegación y mandar a un soldado al fondo del segundo tramo.
	await _wait_bake(lab)
	var inside := lab.map.on_ground(trench.point_at(trench.distances[1] + 3.0))
	inside.y -= Trench.DEPTH
	var soldier := lab.player_units[0]
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, soldier.faction_id, [soldier.entity_id] as Array[String], inside)
	var result := lab.dispatcher.submit(order)
	print("[TRENCH] orden: ", result.summary(), " · navmesh más cerca del fondo: ", NavigationServer3D.map_get_closest_point(lab.navigation_region.get_navigation_map(), inside))
	for i in 900:
		await physics_frame
		if not soldier.locomotion.is_moving:
			break
	print("[TRENCH] soldado en %s (objetivo %s, a %.2f m; pies %.2f m bajo el suelo)" % [soldier.global_position, inside,
		soldier.global_position.distance_to(inside), lab.map.height_at(soldier.global_position) - soldier.global_position.y])
	var camera := _camera(lab, Vector3(10, 9, 24), Vector3(16, 0, 7))
	await _save(camera, "trench_dug.png")
	camera.look_at_from_position(Vector3(16, 26, 8.5), Vector3(16, 0, 8), Vector3.FORWARD)
	await _save(camera, "trench_top.png")
	camera.look_at_from_position(Vector3(14, 3.2, 13), Vector3(13, -0.5, 7), Vector3.UP)
	await _save(camera, "trench_close.png")
	# Mortero dentro del primer tramo y 155 mm a 2 m del tercero.
	lab.explosions.detonate(MORTAR_82, lab.map.on_ground(trench.point_at(4.0)) - Vector3.UP * 1.2)
	var third := trench.distances[2] + 3.0
	var beside := trench.point_at(third) + Vector3.UP.cross(trench.direction_at(third)) * 2.0
	lab.explosions.detonate(ARTILLERY_155, lab.map.on_ground(beside))
	await _wait(20)
	var fills := PackedStringArray()
	for k in trench.section_count():
		if trench.fill_left[k] + trench.fill_right[k] > 0.05:
			fills.append("%d:%.2f/%.2f(de %.2f)" % [k, trench.fill_left[k], trench.fill_right[k], trench.dug[k]])
	print("[TRENCH] tierra caída por tira (izq/der): ", ", ".join(fills))
	camera.look_at_from_position(Vector3(10, 9, 24), Vector3(16, 0, 7), Vector3.UP)
	await _save(camera, "trench_after.png")
	camera.look_at_from_position(Vector3(24, 4, 14), Vector3(22, -0.5, 7), Vector3.UP)
	await _save(camera, "trench_after_close.png")
	camera.look_at_from_position(Vector3(16, 26, 8.5), Vector3(16, 0, 8), Vector3.FORWARD)
	await _save(camera, "trench_after_top.png")
	# El cráter del 155 mm de cerca (tierra removida con la textura de barro).
	camera.look_at_from_position(beside + Vector3(5, 5, 6), beside, Vector3.UP)
	await _save(camera, "crater_mud.png")
	quit()


func _wait_bake(lab: MapLab) -> void:
	var before := lab.nav_rebakes
	for i in 900:
		await physics_frame
		if lab.nav_rebakes > before and not lab.navigation_region.is_baking():
			break
	await _wait(10)


func _camera(lab: MapLab, from: Vector3, at: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(from, at)
	return camera


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _save(camera: Camera3D, file_name: String) -> void:
	camera.make_current()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

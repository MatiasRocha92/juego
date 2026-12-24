extends SceneTree

## JUG-119 (D311, D313): capturas de un soldado cavando (los demás de guardia) una trinchera y de su desaparición tras muchas bombas.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_digging.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const LINE: Array[Vector3] = [Vector3(4, 0, 20), Vector3(14, 0, 20), Vector3(18, 0, 14)]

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
	var line := PackedVector3Array()
	for p in LINE:
		line.append(lab.map.on_ground(p))
	var trench := lab.trenches.add_trench(line)
	lab.trenches.mark_dirty(trench)
	await _wait(5)
	var camera := _camera(lab, Vector3(8, 9, 31), Vector3(12, 0, 18))
	await _save(camera, "dig_planned.png")
	var workers: Array[Soldier] = []
	for soldier in lab.player_units:
		workers.append(soldier)
	var job := lab.digging.assign(trench, workers)
	var digger: String = job["digger"]
	print("[DIG] cava %s; de guardia %s; obra de %.1f s" % [digger, job["guards"], TrenchDigging.job_seconds(trench.length)])
	for i in 60 * 30:
		await physics_frame
		if lab.digging.is_digging(digger):
			break
	for i in 90:
		await physics_frame
	print("[DIG] a 1,5 s de cavar: %.0f %% hecho" % (trench.done_fraction() * 100.0))
	await _save(camera, "dig_progress.png")
	camera.look_at_from_position(Vector3(10, 3.5, 25), Vector3(10, -0.5, 20), Vector3.UP)
	await _save(camera, "dig_progress_close.png")
	for i in 60 * 30:
		await physics_frame
		if trench.remaining_sections() == 0:
			break
	await _wait(30)
	print("[DIG] terminada: %s (quedan %d tiras)" % [trench.remaining_sections() == 0, trench.remaining_sections()])
	camera.look_at_from_position(Vector3(8, 9, 31), Vector3(12, 0, 18), Vector3.UP)
	await _save(camera, "dig_done.png")
	# Bombardeo: 155 mm a ambos lados hasta que la trinchera desaparece entre los cráteres.
	for soldier in workers:
		soldier.global_position = lab.map.on_ground(Vector3(-20, 0, 40) + Vector3(workers.find(soldier) * 2.0, 0, 0))
	var rounds := 0
	while lab.trenches.trenches.has(trench) and rounds < 8:
		for s in range(1, int(trench.length), 3):
			var side := 1.0 if (s + rounds) % 2 == 0 else -1.0
			var p := trench.point_at(float(s)) + Vector3.UP.cross(trench.direction_at(float(s))) * side * 2.5
			lab.explosions.detonate(ARTILLERY_155, lab.map.on_ground(p))
			await _wait(4)
		rounds += 1
		await _wait(20)
		if rounds == 1:
			await _save(camera, "dig_bombed_1.png")
	print("[DIG] tras %d pasadas: trinchera %s; tiras desaparecidas %d" % [rounds,
		"quitada" if not lab.trenches.trenches.has(trench) else "sigue", lab.trenches.sections_destroyed])
	await _wait(30)
	await _save(camera, "dig_obliterated.png")
	quit()


## Lo cavado por tira, en etapas (para reproducir un estado).
static func _pattern(trench: Trench) -> String:
	var out := ""
	for k in trench.section_count():
		out += str(roundi(trench.dug[k] / Trench.DIG_STEP))
	return out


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

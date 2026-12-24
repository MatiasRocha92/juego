extends SceneTree

## JUG-011: comparación gráfica de la vista original y optimizada en estados congelados.
const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
var _lab: Lab
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_lab = LAB.instantiate() as Lab
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.process_mode = Node.PROCESS_MODE_DISABLED
	(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	_lab.sight_debug.visible = false
	_lab.tactical_camera.use_orthographic(42.0)
	var author := Node3D.new()
	_lab.add_child(author)
	var point := CoverPoint.new()
	author.add_child(point)
	point.position = Vector3(0, 0, -8)
	_lab.cover.collect(author)
	var candidate := _lab.cover.candidates().back() as CoverCandidate
	var unit := _lab.player_units[0] as Soldier
	await _save("free")
	_lab.cover.release_all(unit.entity_id)
	_lab.cover.reserve(candidate.candidate_id, unit.entity_id)
	unit.set_selected(true)
	await _save("reserved")
	unit.position += Vector3(2, 0, 0)
	candidate.position += Vector3(1, 0, 0)
	candidate.normal = Vector3.RIGHT
	_lab.cover.bump_revision(candidate.candidate_id)
	await _save("changed")
	_lab.cover_debug.visible = false
	await _save("hidden")
	_lab.cover_debug.visible = true
	_lab.cover.remove(candidate.candidate_id)
	await _save("restored")
	quit()


func _save(label: String) -> void:
	_lab.cover_debug.call("_process", 0.0)
	for frame in 3:
		await RenderingServer.frame_post_draw
	var path := _out.path_join(label + ".png")
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
	if error != OK:
		quit(1)

extends "res://tools/benchmark_units.gd"

## JUG-011: desglose instrumentado de presentación; no sustituye el A/B normal.
var _initial_mesh_updates: int = 0


func _on_process_frame() -> void:
	if _measuring and _process_frames == 0 and "mesh_update_count" in _lab.cover_debug:
		_initial_mesh_updates = _lab.cover_debug.get("mesh_update_count")
	super._on_process_frame()


func _insert_marks() -> void:
	super._insert_marks()
	var presentation := _lab.get_node("Presentation")
	_add_view_spans(presentation)
	var layer := presentation.get_node_or_null("HudLayer")
	if layer != null:
		_add_view_spans(layer)


func _add_view_spans(parent: Node) -> void:
	for child: Node in parent.get_children():
		if child is PerfMark:
			continue
		var start := _mark(parent, child.get_index(), "antes_" + child.name)
		var end := _mark(parent, child.get_index() + 1, "despues_" + child.name)
		_spans.append(["vista/" + child.name, start, end])


func _report(wanted: int, seconds: float, rng_seed: int, wall_ms: float, alive_start: int) -> void:
	super._report(wanted, seconds, rng_seed, wall_ms, alive_start)
	print("[VIEWS] candidatos %d, superficies %d, cuadros %d, envíos de cobertura %d" % [
		_lab.cover.candidates().size(), _lab.cover.surfaces().size(), _process_frames,
		_lab.cover_debug.get("mesh_update_count") - _initial_mesh_updates if "mesh_update_count" in _lab.cover_debug else -1])

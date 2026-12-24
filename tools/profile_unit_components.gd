extends "res://tools/benchmark_units.gd"

## Diagnóstico JUG-017. Las marcas añaden coste: no usar como benchmark de aceptación.
func _insert_marks() -> void:
	super._insert_marks()
	for unit: Soldier in _lab.units:
		for child: Node in unit.get_children():
			var start := _mark(unit, child.get_index(), "antes_" + child.name)
			var end := _mark(unit, child.get_index() + 1, "despues_" + child.name)
			_spans.append(["componente/" + child.name, start, end])
	var presentation := _lab.get_node("Presentation")
	for child: Node in presentation.get_children():
		if child is PerfMark:
			continue
		var start := _mark(presentation, child.get_index(), "antes_" + child.name)
		var end := _mark(presentation, child.get_index() + 1, "despues_" + child.name)
		_spans.append(["vista/" + child.name, start, end])


func _report(wanted: int, seconds: float, rng_seed: int, wall_ms: float, alive_start: int) -> void:
	# Totales acumulan componentes homónimos de todas las unidades; emitir una sola fila.
	var seen: Dictionary = {}
	var unique: Array = []
	for span: Array in _spans:
		if not seen.has(span[0]):
			seen[span[0]] = true
			unique.append(span)
	_spans = unique
	print("[PROFILE] Instrumentado: totales por tipo de componente, incluye coste de marcas.")
	super._report(wanted, seconds, rng_seed, wall_ms, alive_start)

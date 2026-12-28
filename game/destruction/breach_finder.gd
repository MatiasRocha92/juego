class_name BreachFinder
extends RefCounted

## F8-4 (JUG-116, D308): huecos por los que cabe una persona en las paredes de un grafo estructural
## (en el marco de la casa, que es el del edificio). Genérico: sirve para cualquier edificio descrito
## con StructureGraph, no solo para las casas generadas.
## - Cada pared (Kind.WALL, sin girar) se mira por columnas a lo largo de ella: una columna está
##   abierta si no queda ninguna celda en pie entre su pie + FOOT_CLEARANCE y PERSON_HEIGHT (o su
##   altura, si es más baja). Una pared caída entera está abierta toda.
## - Los tramos abiertos de las paredes de una misma línea (mismo eje, misma posición y mismo pie) se
##   juntan: un hueco que cruza la junta de dos piezas cuenta entero.
## - Un tramo de MIN_WIDTH o más es una brecha: {center (al pie, en medio del grosor), normal, width,
##   height, level}.

const PERSON_HEIGHT: float = 1.8
const FOOT_CLEARANCE: float = 0.1
const MIN_WIDTH: float = 0.7
## Una pared más baja que esto (un murete) no es un hueco al caer: se pasaba por encima o no se pasaba.
const MIN_WALL_HEIGHT: float = 1.6
## Tolerancia para juntar paredes de la misma línea (m).
const LINE_TOLERANCE: float = 0.05


static func breaches(graph: StructureGraph) -> Array[Dictionary]:
	# Clave de línea -> {thin, plane, floor, normal, level, height, spans: [[a, b], ...]}
	var lines: Dictionary = {}
	for i in graph.element_count():
		if graph.kinds[i] != StructureGraph.Kind.WALL or graph.oriented[i] == 1 or graph.no_breach.has(i):
			continue
		var box := graph.boxes[i]
		if box.size.y < MIN_WALL_HEIGHT:
			continue
		var thin := 0 if box.size.x < box.size.z else 2
		var along := 2 if thin == 0 else 0
		var plane := box.get_center()[thin]
		var key := "%d|%d|%d" % [thin, roundi(plane / LINE_TOLERANCE), roundi(box.position.y / LINE_TOLERANCE)]
		if not lines.has(key):
			var normal := Vector3.ZERO
			normal[thin] = 1.0
			lines[key] = {"thin": thin, "along": along, "plane": plane, "floor": box.position.y, "normal": normal,
				"level": graph.levels[i], "height": minf(box.size.y, PERSON_HEIGHT), "spans": []}
		var line: Dictionary = lines[key]
		line["height"] = minf(line["height"], minf(box.size.y, PERSON_HEIGHT))
		(line["spans"] as Array).append_array(_open_spans(graph, i, along))
	var out: Array[Dictionary] = []
	for key: String in lines:
		var line: Dictionary = lines[key]
		for span: Vector2 in _merge(line["spans"]):
			var width := span.y - span.x
			if width < MIN_WIDTH:
				continue
			var center := Vector3.ZERO
			center[line["along"]] = (span.x + span.y) * 0.5
			center[line["thin"]] = line["plane"]
			center.y = line["floor"]
			out.append({"center": center, "normal": line["normal"], "width": width, "height": line["height"],
				"level": line["level"]})
	return out


## Tramos abiertos de la pared `i` a lo largo de `along` (coordenadas en el marco de la casa).
static func _open_spans(graph: StructureGraph, i: int, along: int) -> Array:
	var box := graph.boxes[i]
	var spans: Array = []
	if graph.alive[i] == 0:
		spans.append(Vector2(box.position[along], box.end[along]))
		return spans
	var bottom := box.position.y + FOOT_CLEARANCE
	var top := box.position.y + minf(box.size.y, PERSON_HEIGHT) - 0.05
	var nu := graph.cell_nu[i]
	var nv := graph.cell_nv[i]
	var start := graph.cell_start[i]
	var columns := nu if graph.cell_u[i] == along else nv
	var step := box.size[along] / columns
	var run_start := -1
	for k in columns + 1:
		var open := false
		if k < columns:
			open = true
			var count := nv if graph.cell_u[i] == along else nu
			for m in count:
				var c := (m * nu + k) if graph.cell_u[i] == along else (k * nu + m)
				if graph.cells[start + c] == 0:
					continue
				var cell := graph.cell_box(i, c)
				if cell.end.y > bottom and cell.position.y < top:
					open = false
					break
		if open and run_start < 0:
			run_start = k
		elif not open and run_start >= 0:
			spans.append(Vector2(box.position[along] + run_start * step, box.position[along] + k * step))
			run_start = -1
	return spans


static func _merge(spans: Array) -> Array[Vector2]:
	var sorted := spans.duplicate()
	sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var out: Array[Vector2] = []
	for span: Vector2 in sorted:
		if not out.is_empty() and span.x <= out[-1].y + LINE_TOLERANCE:
			out[-1] = Vector2(out[-1].x, maxf(out[-1].y, span.y))
		else:
			out.append(span)
	return out

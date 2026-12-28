class_name StructureBuilder
extends RefCounted

## F8-1 (D296, doc 17 §3.1 y §6): grafo estructural de una casa a partir de sus datos (HouseLayout:
## paredes con huecos, plantas, hueco de la escalera), no de una casa concreta. Coordenadas locales
## de la casa, con el suelo de la planta baja en y = 0.
## - Paredes: paños de como mucho PANEL_WIDTH entre huecos; encima de cada hueco un dintel y debajo
##   de cada ventana un antepecho. Las de fachada (`masonry_walls`) son de ladrillo; el resto, tabique.
## - Forjados de las plantas altas: losas de como mucho SLAB_CELL de lado, sin el hueco de la escalera.
## - Tejado: paños planos de madera y teja sobre las paredes de la última planta (geometría provisional:
##   el tejado a dos aguas de la casa real se representa plano).
## Las paredes que se cruzan en esquinas y encuentros en T se recortan para que ninguna caja se
## solape con otra (los trozos que caen son cuerpos rígidos: solapados saldrían disparados).
## JUG-108 (casas del juego): con veranda (`main_rect`), los forjados y el tejado de arriba cubren solo
## el cuerpo de la casa, y la veranda lleva su propio tejado a la altura de sus paredes; una ruina sin
## tejado (`roof_kind` "none") no lleva tejado.
## JUG-109 (D299): tejado a dos o cuatro aguas de verdad, el mismo de la casa (HouseBuilder._pitched_roof):
## - techo de la última planta (losas de madera a la altura del alto de las paredes, «Ceiling»);
## - faldones de teja girados (paños de como mucho PANEL_WIDTH con el contorno exacto del faldón: los de
##   los extremos de un tejado a cuatro aguas son triángulos y trapecios);
## - cabios de madera cada RAFTER_SPACING bajo la teja, apoyados en el techo, y la cumbrera;
## - hastiales (triángulos de ladrillo) en los extremos de un tejado a dos aguas y la chimenea;
## - la veranda, a una agua, con sus cabios apoyados en su pared y en la de la casa;
## - los agujeros del tejado de una casa dañada (`roof_holes`) ya vienen hechos.

## JUG-311: juego del tejado y arco de los muros en SupportCheck.
const ROOF_SLACK: float = 0.6
const ARCH_FACTOR: float = 0.3
const PANEL_WIDTH: float = 1.6
const SLAB_CELL: float = 2.2
const ROOF_THICKNESS: float = 0.3
const BRICK: StructureMaterial = preload("res://content/definitions/structure/brick.tres")
const PARTITION: StructureMaterial = preload("res://content/definitions/structure/partition.tres")
const SLAB: StructureMaterial = preload("res://content/definitions/structure/concrete_slab.tres")
const ROOF: StructureMaterial = preload("res://content/definitions/structure/timber_roof.tres")
const BEAM: StructureMaterial = preload("res://content/definitions/structure/timber_beam.tres")
## Tejado inclinado: grueso de la teja, sección de los cabios y cumbrera, y separación de los cabios.
const COVER_THICKNESS: float = 0.06
const ANNEX_COVER_THICKNESS: float = 0.12
const RAFTER_WIDTH: float = 0.08
const RAFTER_DEPTH: float = 0.16
const RAFTER_SPACING: float = 0.6
const CEILING_THICKNESS: float = 0.3
const OVERLAP_EPSILON: float = 0.005


static func from_layout(layout: HouseGenerator.HouseLayout) -> StructureGraph:
	if layout.cellar != null:
		return CellarStructure.graph_of(layout)
	var graph := StructureGraph.new()
	var walls: Array[Dictionary] = []
	for wall in layout.walls:
		walls.append_array(_wall_pieces(wall, layout))
	_trim_overlaps(walls)
	for piece in walls:
		var box: AABB = piece["box"]
		if box.size.x > 0.05 and box.size.y > 0.05 and box.size.z > 0.05:
			graph.add_element(piece["name"], piece["kind"], piece["level"], box, piece["material"])
	var outer := HouseBuilder.outer_half(layout)
	var area := Rect2(-outer.x, -outer.y, 2.0 * outer.x, 2.0 * outer.y)
	if layout.main_rect.size != Vector2.ZERO:
		area = layout.main_rect.grow(HouseGenerator.WALL_THICKNESS * 0.5)
	for level in range(1, layout.floors):
		var hole := Rect2()
		for stair in layout.stairs:
			if stair.level + 1 == level:
				hole = stair.hole()
		var bottom := level * HouseGenerator.FLOOR_HEIGHT - HouseGenerator.SLAB_THICKNESS
		_add_cells(graph, "Slab%d" % level, StructureGraph.Kind.SLAB, level, area, hole, bottom, HouseGenerator.SLAB_THICKNESS, SLAB)
	var pitched := layout.roof_kind == "hip" or layout.roof_kind == "gable" or layout.roof_kind == "mono"
	if pitched:
		_add_cells(graph, "Ceiling", StructureGraph.Kind.ROOF, layout.floors - 1, area, Rect2(), layout.top_height(),
			CEILING_THICKNESS, ROOF, "RoofSoffit")
		if layout.chimney.is_finite():
			_add_chimney(graph, layout)
	elif layout.roof_kind != "none":
		_add_cells(graph, "Roof", StructureGraph.Kind.ROOF, layout.floors - 1, area, Rect2(), layout.top_height(), ROOF_THICKNESS, ROOF)
		if layout.annex_rect.size != Vector2.ZERO and layout.annex_wall_height > 0.0:
			_add_cells(graph, "AnnexRoof", StructureGraph.Kind.ROOF, 0, _annex_roof_area(layout, area), Rect2(),
				layout.annex_wall_height, ROOF_THICKNESS, ROOF)
	if pitched and (layout.roof_kind == "gable" or layout.roof_kind == "mono"):
		_add_gables(graph, layout)
	# JUG-173 (D378): el ala de la casa en L: techo y hastial del frente.
	if pitched and layout.wing_rect.size != Vector2.ZERO:
		_add_wing(graph, layout)
	graph.connect_touching()
	if pitched:
		_add_pitched_roof(graph, layout)
	# JUG-311 (D625): también en las casas y galpones. El tejado tiene más juego: la teja y los cabios se ayudan entre ellos.
	graph.strict_support = true
	graph.calibrate()
	graph.support.roof_slack = ROOF_SLACK
	graph.support.arch_factor = ARCH_FACTOR
	return graph


## Tejado de la veranda: su planta por fuera de las paredes, sin lo que ya cubre el cuerpo de la casa.
static func _annex_roof_area(layout: HouseGenerator.HouseLayout, main: Rect2) -> Rect2:
	var annex := layout.annex_rect.grow(HouseGenerator.WALL_THICKNESS * 0.5)
	# JUG-172: veranda a lo largo del frente: lo que queda delante del cuerpo de la casa.
	if layout.annex_rect.end.y <= layout.main_rect.position.y + 0.01:
		annex.size.y = main.position.y - annex.position.y
		return annex
	if annex.end.x > main.position.x and annex.position.x < main.position.x:
		annex.size.x = main.position.x - annex.position.x
	elif annex.position.x < main.end.x and annex.end.x > main.end.x:
		annex.size.x = annex.end.x - main.end.x
		annex.position.x = main.end.x
	return annex


static func _wall_pieces(wall: HouseGenerator.Wall, layout: HouseGenerator.HouseLayout) -> Array[Dictionary]:
	var pieces: Array[Dictionary] = []
	var material := BRICK if layout.masonry_walls.has(wall.key) else PARTITION
	var base := wall.level * HouseGenerator.FLOOR_HEIGHT
	var prefix := "L%d%s" % [wall.level, wall.key]
	var start := wall.from
	var index := 0
	var holes := wall.holes.duplicate()
	holes.sort_custom(func(a: HouseGenerator.Hole, b: HouseGenerator.Hole) -> bool: return a.at < b.at)
	for hole: HouseGenerator.Hole in holes:
		var half := hole.width * 0.5
		_split(pieces, prefix, index, wall, start, hole.at - half, 0.0, wall.height, base, material)
		if hole.bottom > 0.0:
			pieces.append(_piece("%sSill%d" % [prefix, index], StructureGraph.Kind.SILL, wall, hole.at - half, hole.at + half,
				0.0, hole.bottom, base, material))
		if hole.top < wall.height:
			pieces.append(_piece("%sLintel%d" % [prefix, index], StructureGraph.Kind.LINTEL, wall, hole.at - half, hole.at + half,
				hole.top, wall.height, base, material))
		start = hole.at + half
		index += 1
	_split(pieces, prefix, index, wall, start, wall.to, 0.0, wall.height, base, material)
	return pieces


## Tramo macizo de pared entre `from` y `to`, en paños iguales de como mucho PANEL_WIDTH.
static func _split(pieces: Array[Dictionary], prefix: String, index: int, wall: HouseGenerator.Wall, from: float, to: float,
		bottom: float, top: float, base: float, material: StructureMaterial) -> void:
	var length := to - from
	if length <= 0.05:
		return
	var count := maxi(1, ceili(length / PANEL_WIDTH - 0.001))
	var step := length / count
	for k in count:
		pieces.append(_piece("%sP%d_%d" % [prefix, index, k], StructureGraph.Kind.WALL, wall, from + k * step,
			from + (k + 1) * step, bottom, top, base, material))


static func _piece(piece_name: String, kind: StructureGraph.Kind, wall: HouseGenerator.Wall, from: float, to: float,
		bottom: float, top: float, base: float, material: StructureMaterial) -> Dictionary:
	var t := HouseGenerator.WALL_THICKNESS
	var box := AABB(Vector3(from, base + bottom, wall.line - t * 0.5), Vector3(to - from, top - bottom, t)) if wall.along_x \
		else AABB(Vector3(wall.line - t * 0.5, base + bottom, from), Vector3(t, top - bottom, to - from))
	return {"name": piece_name, "kind": kind, "level": wall.level, "box": box, "material": material,
		"along_x": wall.along_x}


## Recorta los solapes entre paredes: se acorta la pieza a la que el solape le cae en un extremo de su
## largo (en una esquina, la que va a lo largo de z).
static func _trim_overlaps(pieces: Array[Dictionary]) -> void:
	for i in pieces.size():
		for j in range(i + 1, pieces.size()):
			var a: AABB = pieces[i]["box"]
			var b: AABB = pieces[j]["box"]
			var overlap := a.intersection(b)
			if overlap.size.x <= OVERLAP_EPSILON or overlap.size.y <= OVERLAP_EPSILON or overlap.size.z <= OVERLAP_EPSILON:
				continue
			var i_end := _end_side(pieces[i], overlap)
			var j_end := _end_side(pieces[j], overlap)
			var victim := -1
			if j_end != 0 and (i_end == 0 or not bool(pieces[j]["along_x"])):
				victim = j
			elif i_end != 0:
				victim = i
			if victim < 0:
				continue
			_cut(pieces[victim], overlap, i_end if victim == i else j_end)


## -1 / 1 si el solape toca el principio / el final del largo de la pieza; 0 si cae en medio.
static func _end_side(piece: Dictionary, overlap: AABB) -> int:
	var box: AABB = piece["box"]
	var axis := 0 if bool(piece["along_x"]) else 2
	if overlap.position[axis] <= box.position[axis] + OVERLAP_EPSILON:
		return -1
	if overlap.end[axis] >= box.end[axis] - OVERLAP_EPSILON:
		return 1
	return 0


static func _cut(piece: Dictionary, overlap: AABB, side: int) -> void:
	var box: AABB = piece["box"]
	var axis := 0 if bool(piece["along_x"]) else 2
	if side < 0:
		var new_start := overlap.end[axis]
		box.size[axis] = box.end[axis] - new_start
		box.position[axis] = new_start
	else:
		box.size[axis] = overlap.position[axis] - box.position[axis]
	piece["box"] = box


## Losas de una rejilla que cubre `area` (cortes también en los bordes del hueco), sin las del hueco.
static func _add_cells(graph: StructureGraph, prefix: String, kind: StructureGraph.Kind, level: int, area: Rect2, hole: Rect2,
		bottom: float, thickness: float, material: StructureMaterial, skin: String = "") -> void:
	var xs := _cuts(area.position.x, area.end.x, [hole.position.x, hole.end.x] if hole.size != Vector2.ZERO else [])
	var zs := _cuts(area.position.y, area.end.y, [hole.position.y, hole.end.y] if hole.size != Vector2.ZERO else [])
	for iz in zs.size() - 1:
		for ix in xs.size() - 1:
			var cell := Rect2(xs[ix], zs[iz], xs[ix + 1] - xs[ix], zs[iz + 1] - zs[iz])
			if hole.size != Vector2.ZERO and hole.grow(-0.01).has_point(cell.get_center()):
				continue
			graph.add_element("%s_%d_%d" % [prefix, ix, iz], kind, level,
				AABB(Vector3(cell.position.x, bottom, cell.position.y), Vector3(cell.size.x, thickness, cell.size.y)), material, Transform3D.IDENTITY, PackedVector2Array(), skin)


## Cortes de `from` a `to`: los obligados (`marks`) y los necesarios para tramos de como mucho SLAB_CELL.
static func _cuts(from: float, to: float, marks: Array) -> PackedFloat32Array:
	var fixed: Array[float] = [from, to]
	for mark: float in marks:
		if mark > from + 0.05 and mark < to - 0.05:
			fixed.append(mark)
	fixed.sort()
	var cuts := PackedFloat32Array()
	for k in fixed.size() - 1:
		var length := fixed[k + 1] - fixed[k]
		var count := maxi(1, ceili(length / SLAB_CELL - 0.001))
		for c in count:
			cuts.append(fixed[k] + length * c / count)
	cuts.append(to)
	return cuts


## Chimenea: caja de ladrillo desde el techo hasta por encima de la cumbrera (como la de la casa).
static func _add_chimney(graph: StructureGraph, layout: HouseGenerator.HouseLayout) -> void:
	var g := _roof_geometry(layout)
	var bottom := layout.top_height() + CEILING_THICKNESS
	var top: float = g["top"] + g["rise"] + HouseBuilder.CHIMNEY_ABOVE_RIDGE + 0.25
	var size := HouseBuilder.CHIMNEY_SIZE
	graph.add_element("Chimney", StructureGraph.Kind.ROOF, layout.floors - 1, AABB(Vector3(layout.chimney.x - size.x * 0.5, bottom,
		layout.chimney.y - size.y * 0.5), Vector3(size.x, top - bottom, size.y)), BRICK, Transform3D.IDENTITY, PackedVector2Array(), "Chimney")


## Puntos del tejado de la casa (los mismos que HouseBuilder._pitched_roof).
static func _roof_geometry(layout: HouseGenerator.HouseLayout) -> Dictionary:
	var half_t := HouseGenerator.WALL_THICKNESS * 0.5
	var main := layout.main_rect
	if main.size == Vector2.ZERO:
		main = Rect2(-layout.half_x, -layout.half_z, 2.0 * layout.half_x, 2.0 * layout.half_z)
	var ov := layout.roof_overhang
	var top := layout.top_height()
	var x0 := main.position.x - half_t - ov
	var x1 := main.end.x + half_t + ov
	var z0 := main.position.y - half_t - ov
	var z1 := main.end.y + half_t + ov
	var zc := (z0 + z1) * 0.5
	var rise := (z1 - z0) * 0.5 * tan(deg_to_rad(layout.roof_pitch_degrees))
	# JUG-173 (D374): a una agua (como HouseBuilder._pitched_roof).
	if layout.roof_kind == "mono":
		z0 = main.position.y - half_t
		zc = z0
		rise = (z1 - z0) * tan(deg_to_rad(layout.roof_pitch_degrees))
	var r0 := Vector3(x0, top + rise, zc)
	var r1 := Vector3(x1, top + rise, zc)
	if layout.roof_kind == "hip":
		var inset := minf((z1 - z0) * 0.5, (x1 - x0) * 0.5)
		r0 = Vector3(x0 + inset, top + rise, zc)
		r1 = Vector3(x1 - inset, top + rise, zc)
	return {"main": main, "half_t": half_t, "ov": ov, "top": top, "x0": x0, "x1": x1, "z0": z0, "z1": z1, "zc": zc, "rise": rise,
		"e00": Vector3(x0, top, z0), "e10": Vector3(x1, top, z0), "e11": Vector3(x1, top, z1), "e01": Vector3(x0, top, z1),
		"r0": r0, "r1": r1}


## Hastiales de un tejado a dos aguas: triángulos de ladrillo sobre el techo, en la línea de cada pared
## de los extremos, hasta debajo de la teja.
static func _add_gables(graph: StructureGraph, layout: HouseGenerator.HouseLayout) -> Array[int]:
	var g := _roof_geometry(layout)
	var main: Rect2 = g["main"]
	var t := HouseGenerator.WALL_THICKNESS
	var base := layout.top_height() + CEILING_THICKNESS
	var pitch := deg_to_rad(layout.roof_pitch_degrees)
	var zw0: float = main.position.y - g["half_t"]
	var zw1: float = main.end.y + g["half_t"]
	var zc: float = g["zc"]
	var apex: float = g["top"] + g["rise"] - COVER_THICKNESS / cos(pitch)
	var result: Array[int] = []
	# JUG-173: a una agua: dos hastiales en triángulo rectángulo y el paño del frente hasta la cumbrera.
	if layout.roof_kind == "mono":
		if apex - base < 0.2:
			return result
		var low_edge: float = apex - (zw1 - zw0) * tan(pitch)
		for side in [0, 1]:
			var x: float = main.position.x - float(g["half_t"]) if side == 0 else main.end.x - float(g["half_t"])
			var tri := PackedVector2Array([Vector2(zw0, base), Vector2(zw1, base), Vector2(zw1, maxf(low_edge, base + 0.01)), Vector2(zw0, apex)])
			var tri_box := AABB(Vector3(x, base, zw0), Vector3(t, apex - base, zw1 - zw0))
			result.append(graph.add_element("Gable%d" % side, StructureGraph.Kind.ROOF, layout.floors - 1, tri_box, BRICK,
				Transform3D.IDENTITY, tri, "RoofEnds"))
		var front_box := AABB(Vector3(main.position.x - float(g["half_t"]), base, zw0), Vector3(main.size.x + t, apex - base, t))
		result.append(graph.add_element("GableFront", StructureGraph.Kind.ROOF, layout.floors - 1, front_box, BRICK,
			Transform3D.IDENTITY, PackedVector2Array(), "RoofEnds"))
		return result
	for side in [0, 1]:
		var x: float = main.position.x - float(g["half_t"]) if side == 0 else main.end.x - float(g["half_t"])
		# Altura de la parte de abajo de la teja en cada borde del hastial.
		var edge: float = g["top"] + (zw0 - float(g["z0"])) * tan(pitch) - COVER_THICKNESS / cos(pitch)
		if apex - base < 0.2:
			continue
		var polygon := PackedVector2Array([Vector2(zw0, base), Vector2(zw1, base), Vector2(zw1, maxf(edge, base)), Vector2(zc, apex),
			Vector2(zw0, maxf(edge, base))])
		var box := AABB(Vector3(x, base, zw0), Vector3(t, apex - base, zw1 - zw0))
		result.append(graph.add_element("Gable%d" % side, StructureGraph.Kind.ROOF, layout.floors - 1, box, BRICK, Transform3D.IDENTITY,
			polygon, "RoofEnds"))
	return result


## JUG-173 (D378): techo del ala de la casa en L (hasta la pared del cuerpo) y su hastial del frente (en
## triángulo, en el plano x-y).
static func _add_wing(graph: StructureGraph, layout: HouseGenerator.HouseLayout) -> void:
	var w := HouseBuilder.wing_roof_points(layout)
	var half_t := HouseGenerator.WALL_THICKNESS * 0.5
	var t := HouseGenerator.WALL_THICKNESS
	var wing := layout.wing_rect
	var area := Rect2(wing.position.x - half_t, wing.position.y - half_t, wing.size.x + t, wing.size.y)
	_add_cells(graph, "CeilingW", StructureGraph.Kind.ROOF, layout.floors - 1, area, Rect2(), layout.top_height(),
		CEILING_THICKNESS, ROOF, "WingSoffit")
	var pitch := deg_to_rad(layout.roof_pitch_degrees)
	var base := layout.top_height() + CEILING_THICKNESS
	var xl := wing.position.x - half_t
	var xr := wing.end.x + half_t
	var xc: float = (float(w["x0"]) + float(w["x1"])) * 0.5
	var apex: float = layout.top_height() + float(w["rise"]) - COVER_THICKNESS / cos(pitch)
	var edge: float = layout.top_height() + (xl - float(w["x0"])) * tan(pitch) - COVER_THICKNESS / cos(pitch)
	if apex - base < 0.2:
		return
	var polygon := PackedVector2Array([Vector2(xl, base), Vector2(xr, base), Vector2(xr, maxf(edge, base)), Vector2(xc, apex),
		Vector2(xl, maxf(edge, base))])
	var box := AABB(Vector3(xl, base, wing.position.y - half_t), Vector3(xr - xl, apex - base, t))
	graph.add_element("GableW", StructureGraph.Kind.ROOF, layout.floors - 1, box, BRICK, Transform3D.IDENTITY, polygon, "WingEnds")


## Faldones, cabios y cumbrera del tejado (y la veranda), unidos a mano entre ellos y con lo que los
## sostiene (techo, paredes).
static func _add_pitched_roof(graph: StructureGraph, layout: HouseGenerator.HouseLayout) -> void:
	var g := _roof_geometry(layout)
	var e00: Vector3 = g["e00"]
	var e10: Vector3 = g["e10"]
	var e11: Vector3 = g["e11"]
	var e01: Vector3 = g["e01"]
	var r0: Vector3 = g["r0"]
	var r1: Vector3 = g["r1"]
	var level := layout.floors - 1
	var supports: Array[int] = []
	for i in graph.element_count():
		if graph.oriented[i] == 0 and (graph.names[i].begins_with("Ceiling") or graph.names[i].begins_with("Gable")
				or graph.kinds[i] == StructureGraph.Kind.WALL or graph.kinds[i] == StructureGraph.Kind.LINTEL
				or graph.kinds[i] == StructureGraph.Kind.SLAB):
			supports.append(i)
	# Cumbrera.
	var ridge := -1
	var pitch := deg_to_rad(layout.roof_pitch_degrees)
	var ridge_top := r0.y - COVER_THICKNESS / cos(pitch)
	if r1.x - r0.x > 0.2:
		ridge = graph.add_element("Ridge", StructureGraph.Kind.ROOF, level, AABB(Vector3(r0.x, ridge_top - 0.2, r0.z - 0.06),
			Vector3(r1.x - r0.x, 0.2, 0.12)), BEAM, Transform3D.IDENTITY, PackedVector2Array(), "-")
		for i in supports:
			if graph.names[i].begins_with("Gable") and graph.world_box(i).grow(0.05).intersects(graph.world_box(ridge)):
				graph.join(ridge, i, 1, 0.12 * 0.2)
	var slopes: Array = [["S", [e00, e10, r1, r0]], ["N", [e11, e01, r0, r1]]] if layout.roof_kind != "mono" else [["N", [e11, e01, r0, r1]]]
	if layout.roof_kind == "hip":
		slopes.append(["W", [e01, e00, r0]])
		slopes.append(["E", [e10, e11, r1]])
	var skin := "RoofSlopes"
	for slope: Array in slopes:
		_add_slope(graph, slope[0], slope[1], level, COVER_THICKNESS, skin, supports, ridge)
	# Veranda: una agua, alta contra la casa y baja hacia fuera.
	# JUG-173: faldones del ala de la casa en L.
	var wing := HouseBuilder.wing_roof_points(layout)
	if not wing.is_empty():
		_add_slope(graph, "WW", [wing["a0"], wing["b0"], wing["r1"], wing["r0"]], level, COVER_THICKNESS, "WingSlopes", supports, -1)
		_add_slope(graph, "WE", [wing["b1"], wing["a1"], wing["r0"], wing["r1"]], level, COVER_THICKNESS, "WingSlopes", supports, -1)
	# JUG-172: la veranda puede ir en un extremo o a lo largo del frente (HouseBuilder.annex_roof_points).
	var annex_quad := HouseBuilder.annex_roof_points(layout)
	if not annex_quad.is_empty():
		_add_slope(graph, "V", [annex_quad[1], annex_quad[0], annex_quad[2], annex_quad[3]], 0, ANNEX_COVER_THICKNESS, "AnnexRoof", supports, -1)
	# Agujeros de una casa dañada (HouseDamage): faldón 0 (sur) o 1 (norte), posición en el faldón y radio.
	for hole in layout.roof_holes:
		var quad: Array = [e00, e10, r1, r0] if int(hole.x) % 2 == 0 else [e11, e01, r0, r1]
		var center := HouseBuilder._bilerp(quad, hole.y, hole.z)
		var radius := hole.w * ((quad[1] as Vector3) - (quad[0] as Vector3)).length()
		for i in graph.element_count():
			if graph.kinds[i] == StructureGraph.Kind.ROOF and graph.world_box(i).grow(radius).has_point(center):
				graph.carve(i, center, radius if not graph.names[i].begins_with("Ceiling") else radius * 0.8)


## Un faldón plano (polígono convexo `points`, el primer lado es el alero): paños de teja girados con su
## contorno, cabios debajo y uniones.
static func _add_slope(graph: StructureGraph, slope_name: String, points: Array, level: int, cover: float, skin: String,
		supports: Array[int], ridge: int) -> void:
	var a: Vector3 = points[0]
	var b: Vector3 = points[1]
	var x := (b - a).normalized()
	var centroid := Vector3.ZERO
	for point: Vector3 in points:
		centroid += point
	centroid /= points.size()
	var up_slope := (centroid - a) - x * (centroid - a).dot(x)
	var z := up_slope.normalized()
	var y := z.cross(x)
	if y.y < 0.0:
		x = -x
		y = z.cross(x)
	var frame := Transform3D(Basis(x, y, z), a)
	var polygon := PackedVector2Array()
	for point: Vector3 in points:
		polygon.append(Vector2((point - a).dot(x), (point - a).dot(z)))
	if Geometry2D.is_polygon_clockwise(polygon):
		polygon.reverse()
	var u_min := INF
	var u_max := -INF
	for point in polygon:
		u_min = minf(u_min, point.x)
		u_max = maxf(u_max, point.x)
	# Paños.
	var panels: Array[int] = []
	var count := maxi(1, ceili((u_max - u_min) / PANEL_WIDTH - 0.001))
	var step := (u_max - u_min) / count
	for k in count:
		var strip := PackedVector2Array([Vector2(u_min + k * step, -100.0), Vector2(u_min + (k + 1) * step, -100.0),
			Vector2(u_min + (k + 1) * step, 100.0), Vector2(u_min + k * step, 100.0)])
		var clipped := Geometry2D.intersect_polygons(polygon, strip)
		if clipped.is_empty():
			continue
		var piece: PackedVector2Array = clipped[0]
		var bounds := _bounds_2d(piece)
		if bounds.size.x < 0.1 or bounds.size.y < 0.1:
			continue
		var box := AABB(Vector3(bounds.position.x, -cover, bounds.position.y), Vector3(bounds.size.x, cover, bounds.size.y))
		panels.append(graph.add_element("%s_%s_P%d" % ["Slope", slope_name, k], StructureGraph.Kind.ROOF, level, box, ROOF, frame,
			piece, skin))
	for k in range(1, panels.size()):
		var left := graph.boxes[panels[k - 1]]
		var right := graph.boxes[panels[k]]
		var overlap := minf(left.end.z, right.end.z) - maxf(left.position.z, right.position.z)
		graph.join(panels[k - 1], panels[k], 0, cover * maxf(overlap, 0.0))
	# Cabios.
	var u := u_min + RAFTER_SPACING * 0.5
	var serial := 0
	while u < u_max - RAFTER_WIDTH:
		var strip := PackedVector2Array([Vector2(u - RAFTER_WIDTH * 0.5, -100.0), Vector2(u + RAFTER_WIDTH * 0.5, -100.0),
			Vector2(u + RAFTER_WIDTH * 0.5, 100.0), Vector2(u - RAFTER_WIDTH * 0.5, 100.0)])
		var clipped := Geometry2D.intersect_polygons(polygon, strip)
		u += RAFTER_SPACING
		if clipped.is_empty():
			continue
		var bounds := _bounds_2d(clipped[0])
		if bounds.size.y < 0.4:
			continue
		var box := AABB(Vector3(bounds.position.x, -cover - RAFTER_DEPTH, bounds.position.y),
			Vector3(RAFTER_WIDTH, RAFTER_DEPTH, bounds.size.y))
		var rafter := graph.add_element("Rafter_%s_%d" % [slope_name, serial], StructureGraph.Kind.ROOF, level, box, BEAM, frame,
			PackedVector2Array(), "-")
		serial += 1
		var center_u := bounds.get_center().x
		for panel in panels:
			var pbox := graph.boxes[panel]
			if center_u >= pbox.position.x and center_u <= pbox.end.x:
				var overlap := minf(pbox.end.z, box.end.z) - maxf(pbox.position.z, box.position.z)
				graph.join(rafter, panel, 1, RAFTER_WIDTH * maxf(overlap, 0.0))
		# Apoyos: lo que hay justo debajo del cabio, desde el alero hacia arriba (como mucho tres).
		var found: Array[int] = []
		var v := box.position.z
		while v < box.end.z and found.size() < 3:
			var under := frame * Vector3(center_u, box.position.y, v)
			for i in supports:
				if not found.has(i) and graph.world_box(i).grow(0.12).has_point(under):
					found.append(i)
					graph.join(rafter, i, 1, RAFTER_WIDTH * 0.25)
					break
			v += 0.25
		if ridge >= 0:
			var top := frame * Vector3(center_u, box.position.y + RAFTER_DEPTH * 0.5, box.end.z)
			if graph.world_box(ridge).grow(0.45).has_point(top):
				graph.join(rafter, ridge, 0, RAFTER_WIDTH * RAFTER_DEPTH)


static func _bounds_2d(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect

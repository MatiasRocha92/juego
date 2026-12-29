class_name TrenchChunk
extends RefCounted

## JUG-319 (D633): todo lo que lleva un trozo de TrenchShape.CHUNK m de una trinchera, como datos (sin nodos): se arma en un
## hilo y TrenchService lo pone. Una bomba rehace solo los trozos que toca, no la trinchera entera.
## - "faces", "mesh", "grid": superficie, malla con versiones de lejos y alturas para el humo (TrenchShape).
## - "cuts", "grass": recortes del terreno y franjas sin pasto (cuts_of: salen solo del trazado y de las tiras abiertas).
## - "cover": cajas de cobertura a lo largo de las dos paredes; "links": por dónde se trepa.
## - "dressing": terrones, pasto y ramas (TrenchDressing).

## Lo que un recorte recto puede separarse de una trinchera curva (m): el recorte es más ancho en eso.
const BEND_SLACK: float = 0.12
const COVER_STEP: float = 0.25
const COVER_MAX_TURN: float = 0.45


static func count_of(trench: Trench) -> int:
	return maxi(1, ceili(trench.length / TrenchShape.CHUNK - 0.001))


## Trozo de la distancia `s`.
static func at(trench: Trench, s: float) -> int:
	return clampi(floori(s / TrenchShape.CHUNK), 0, count_of(trench) - 1)


## Arma el trozo `index`. `context`: TrenchShape.prepare de su trinchera.
static func build(context: Dictionary, index: int, material: Material) -> Dictionary:
	var out := TrenchShape.build_prepared(context, index)
	out["mesh"] = TrenchShape.make_mesh(out, material)
	# JUG-320: un refugio no lleva coberturas, sitios para trepar ni terrones: los pone (o no) TrenchShelter.
	if (context["lines"] as Array)[0].trench.roofed:
		var nothing: Array[Dictionary] = []
		out["cover"] = nothing
		out["links"] = nothing.duplicate()
		out["dressing"] = {}
		return out
	out["cover"] = _cover(context, index)
	out["links"] = _links(context, index)
	out["dressing"] = TrenchDressing.build(context, index)
	(out["dressing"] as Dictionary).merge(TrenchRevetment.build(context, index), true)
	return out


## Recortes del terreno y franjas sin pasto del trozo `index` con las tiras de ahora: {"cut": [...], "grass": [...]}.
## Cada recorte sigue la línea mientras no se separe más de BEND_SLACK: uno largo en lo derecho, varios en una curva.
static func cuts_of(trench: Trench, index: int) -> Dictionary:
	var cuts: Array = []
	var grass: Array = []
	var top := trench.half_top()
	var from := index * TrenchShape.CHUNK
	var to := from + TrenchShape.CHUNK
	for run in TrenchShape.runs_of(trench):
		var a := maxf(run.x, from)
		var b := minf(run.y, to)
		if b - a < 0.05:
			continue
		var stops := PackedFloat32Array([a])
		for s in trench.distances:
			if s > a + 0.02 and s < b - 0.02:
				stops.append(s)
		stops.append(b)
		var n := 0
		while n < stops.size() - 1:
			var last := n + 1
			while last + 1 < stops.size() and _bend(trench, stops, n, last + 1) <= BEND_SLACK:
				last += 1
			var p := trench.point_at(stops[n])
			var q := trench.point_at(stops[last])
			var dir := (q - p).normalized()
			if dir.length_squared() < 0.5:
				dir = trench.direction_at(stops[n])
			var length := p.distance_to(q)
			var before := _reach(trench, dir, stops[n] - 0.05, run, top)
			var after := _reach(trench, dir, stops[last] + 0.05, run, top)
			var middle := p + dir * ((length + after - before) * 0.5)
			var yaw := atan2(-dir.z, dir.x)
			var center := Vector2(middle.x, middle.z)
			var along := (length + before + after) * 0.5
			cuts.append({"center": center, "half": Vector2(along, top + TrenchService.CUT_MARGIN + BEND_SLACK), "yaw": yaw, "soft": true})
			grass.append({"center": center, "half": Vector2(along + 0.6, top + Trench.BERM_WIDTH * 0.72), "yaw": yaw, "soft": true})
			n = last
	return {"cut": cuts, "grass": grass}


## Cuánto se separa la línea de la cuerda entre dos paradas (m).
static func _bend(trench: Trench, stops: PackedFloat32Array, from: int, to: int) -> float:
	var a := trench.point_at(stops[from])
	var b := trench.point_at(stops[to])
	var worst := 0.0
	for k in range(from + 1, to):
		var p := trench.point_at(stops[k])
		worst = maxf(worst, p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)))
	return worst


## Cuánto se alarga un recorte por una punta: en la del tramo abierto, CUT_MARGIN; en un codo, hasta la esquina de afuera.
static func _reach(trench: Trench, dir: Vector3, s: float, run: Vector2, top: float) -> float:
	# En una punta con rampa el hueco nace a ras: no hace falta recortar más allá.
	if s <= run.x:
		return TrenchService.CUT_MARGIN if run.x <= 0.0 and trench.ramp_start <= 0.0 else 0.0
	if s >= run.y:
		return TrenchService.CUT_MARGIN if run.y >= trench.length - 0.001 and trench.ramp_end <= 0.0 else 0.0
	var turn := dir.angle_to(trench.direction_at(s))
	return clampf((top + TrenchService.CUT_MARGIN) * tan(minf(turn, 1.6) * 0.5), 0.3, top + TrenchService.CUT_MARGIN)


# --- Coberturas -------------------------------------------------------------------------------------------

## Cajas de tierra detrás de cada pared: {position, basis, size}. No donde la pared se abre a otra trinchera.
static func _cover(context: Dictionary, index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lines: Array[TrenchShape.Line] = context["lines"]
	var own := lines[0]
	var map: MapData = context["map"]
	for run: Vector2 in context["runs"]:
		var a := maxf(run.x, index * TrenchShape.CHUNK)
		var b := minf(run.y, (index + 1) * TrenchShape.CHUNK)
		if b - a < TrenchService.COVER_MIN_LENGTH:
			continue
		for side: float in [1.0, -1.0]:
			var start := -1.0
			var s := a
			while s <= b + 0.001:
				var open := _is_wall(lines, s, side)
				if open and start < 0.0:
					start = s
				var full := start >= 0.0 and (s - start >= TrenchService.COVER_CHUNK - 0.01 or absf(own.dir_at(start).angle_to(own.dir_at(s))) > COVER_MAX_TURN)
				if start >= 0.0 and (not open or full or s + COVER_STEP > b + 0.001):
					_cover_box(out, map, own, start, s if open else s - COVER_STEP, side)
					start = s if open and full else -1.0
				s += COVER_STEP
	return out


static func _is_wall(lines: Array[TrenchShape.Line], s: float, side: float) -> bool:
	var own := lines[0]
	if TrenchShape.depth_on(own, s) < TrenchService.COVER_MIN_HEIGHT * 0.5:
		return false
	var p := own.point_on(s) + own.left_at(s) * side * (own.top - 0.05)
	for n in lines.size():
		var q := TrenchShape.query(lines[n], p)
		if n == 0:
			if float(q[4]) < own.top - 0.2:
				return false
		elif float(q[0]) < lines[n].top - 0.02 and TrenchShape.depth_on(lines[n], float(q[1])) > 0.1:
			return false
	return true


static func _cover_box(out: Array[Dictionary], map: MapData, own: TrenchShape.Line, from: float, to: float, side: float) -> void:
	var half := own.half
	var p := own.point_on(from) + own.left_at(from) * side * half
	var q := own.point_on(to) + own.left_at(to) * side * half
	var length := p.distance_to(q)
	if length < TrenchService.COVER_MIN_LENGTH:
		return
	var along := (q - p) / length
	var normal := Vector2(along.y, -along.x)
	if normal.dot(own.left_at((from + to) * 0.5) * side) < 0.0:
		normal = -normal
	var floor_y := 0.0
	var top_y := 0.0
	for f: float in [0.15, 0.5, 0.85]:
		var s := lerpf(from, to, f)
		var foot := own.point_on(s) + own.left_at(s) * side * half
		var depth := TrenchShape.depth_on(own, s)
		var fill := TrenchShape.fill_on(own, s, side)
		var ground := map.height_at(Vector3(foot.x, 0, foot.y))
		floor_y += minf(ground, ground - depth + fill) / 3.0
		var rim := foot + own.left_at(s) * side * Trench.BATTER
		top_y += (map.height_at(Vector3(rim.x, 0, rim.y)) + own.trench.berm_height() * clampf(depth / own.trench.depth, 0.0, 1.0)) / 3.0
	var height := minf(top_y - floor_y, CoverVolume.FIRE_OVER_HEIGHT)
	if height < TrenchService.COVER_MIN_HEIGHT:
		return
	var middle := (p + q) * 0.5 + normal * TrenchService.COVER_THICKNESS * 0.5
	var out_dir := Vector3(normal.x, 0.0, normal.y)
	out.append({
		"position": Vector3(middle.x, floor_y + height * 0.5, middle.y),
		"basis": Basis(Vector3.UP.cross(out_dir), Vector3.UP, out_dir),
		"size": Vector3(length, height, TrenchService.COVER_THICKNESS),
	})


# --- Por dónde se trepa -----------------------------------------------------------------------------------

## JUG-176 (D391), JUG-319: cada CLIMB_SPACING m de la línea (siempre los mismos puntos: un derrumbe no corre los demás), a los
## dos lados, donde ya es honda y no hay otra trinchera ni una casa afuera: {crossing, normal, start, end, depth, span, rim}.
static func _links(context: Dictionary, index: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lines: Array[TrenchShape.Line] = context["lines"]
	var houses: Array[Dictionary] = context["houses"]
	var map: MapData = context["map"]
	var own := lines[0]
	var foot := own.top + Trench.BERM_WIDTH
	var span := foot - own.half
	for run: Vector2 in context["runs"]:
		var stops := PackedFloat32Array()
		var first := run.x + TrenchService.CLIMB_END_MARGIN
		var last := run.y - TrenchService.CLIMB_END_MARGIN
		var k := ceili((first - TrenchService.CLIMB_SPACING * 0.5) / TrenchService.CLIMB_SPACING)
		while (k + 0.5) * TrenchService.CLIMB_SPACING <= last:
			stops.append((k + 0.5) * TrenchService.CLIMB_SPACING)
			k += 1
		if stops.is_empty():
			stops.append((run.x + run.y) * 0.5)
		for s in stops:
			if s < index * TrenchShape.CHUNK or s >= (index + 1) * TrenchShape.CHUNK:
				continue
			var depth := TrenchShape.depth_on(own, s)
			if depth < TrenchService.CLIMB_MIN_DEPTH:
				continue
			var center := own.point_on(s)
			for side: float in [1.0, -1.0]:
				var flat := own.left_at(s) * side
				var normal := Vector3(flat.x, 0.0, flat.y)
				var crossing := Vector3(center.x, 0.0, center.y) + normal * (own.half + foot) * 0.5
				var end := Vector3(center.x, 0.0, center.y) + normal * (foot + VaultVolume.LINK_REACH)
				if not map.contains(end) or MapTerrain.in_cutout(houses, end, 0.3) or _in_other(lines, Vector2(end.x, end.z)):
					continue
				var start := map.on_ground(crossing - normal * (span * 0.5 + VaultVolume.LINK_REACH))
				start.y -= depth
				out.append({"crossing": map.on_ground(crossing), "normal": normal, "start": start, "end": map.on_ground(end),
					"depth": depth, "span": span, "rim": (own.half + foot) * 0.5 - own.top})
	return out


static func _in_other(lines: Array[TrenchShape.Line], p: Vector2) -> bool:
	for n in range(1, lines.size()):
		var q := TrenchShape.query(lines[n], p)
		# JUG-320: tampoco sobre la loma de un refugio.
		var margin := ShelterKind.of(lines[n].trench).skirt + 0.6 if lines[n].trench.roofed else TrenchService.CUT_MARGIN + 0.3
		if float(q[0]) < lines[n].top + margin and TrenchShape.depth_on(lines[n], float(q[1])) > 0.05:
			return true
	return float(TrenchShape.query(lines[0], p)[4]) < lines[0].top + 0.3

class_name TrenchRevetment
extends RefCounted

## JUG-320 (D634): lo que se ve de una trinchera reforzada: tablas acostadas contra las dos paredes, un puntal de tronco cada
## BAY m que las aprieta contra la tierra y un tronco acostado en el borde de arriba. Todo por instancias, siempre igual para el
## mismo lugar. Lo que aguanta cada pared (Trench.brace_*) dice cómo está: entera, con tablas flojas o arrancadas y, rota, con
## las tablas partidas en el fondo. No chocan: la pared de tierra está justo detrás.

const BAY: float = 1.0
const PLANK_HEIGHT: float = 0.19
const PLANK_THICK: float = 0.034
const POST: float = 0.12
const RAIL: float = 0.15
## Cuánto pasan las tablas del borde de arriba (m).
const LIFT: float = 0.07
const POST_LIFT: float = 0.2
const WOOD: Array[Color] = [Color(0.63, 0.5, 0.36), Color(0.56, 0.45, 0.34), Color(0.5, 0.42, 0.34), Color(0.67, 0.55, 0.4)]
const TIMBER: Array[Color] = [Color(0.52, 0.4, 0.29), Color(0.46, 0.37, 0.29), Color(0.57, 0.45, 0.33)]
const STEP: float = 0.25


static func build(context: Dictionary, index: int) -> Dictionary:
	var out := {TrenchDressing.Item.PLANK: PackedFloat32Array(), TrenchDressing.Item.LOG: PackedFloat32Array()}
	var lines: Array[TrenchShape.Line] = context["lines"]
	var own := lines[0]
	var trench := own.trench
	if trench.ruined:
		_ruin(out, context, index)
		return out
	var any := false
	for value in trench.brace:
		any = any or value >= 1.0
	if not any:
		return out
	var map: MapData = context["map"]
	for side: float in [1.0, -1.0]:
		var walls := trench.brace_left if side > 0.0 else trench.brace_right
		var last_end := -1.0
		for bay in _bays(trench, index):
			var k := clampi(floori((bay.x + 0.01) / Trench.SECTION), 0, trench.section_count() - 1)
			var k2 := clampi(floori((bay.y - 0.01) / Trench.SECTION), 0, trench.section_count() - 1)
			var from := bay.x
			var to := bay.y
			# Si una de las dos tiras no está reforzada, solo la otra.
			if not _planked(trench, k):
				from = minf(to, (k + 1) * Trench.SECTION)
				k = k2
			elif not _planked(trench, k2):
				to = k2 * Trench.SECTION
				k2 = k
			if not _planked(trench, k):
				last_end = -1.0
				continue
			while from < to and not TrenchChunk._is_wall(lines, from + 0.02, side):
				from += STEP
			while to > from and not TrenchChunk._is_wall(lines, to - 0.02, side):
				to -= STEP
			if to - from < 0.24:
				last_end = -1.0
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([own.seed, roundi(bay.x * 4.0), side])
			var look := Trench.brace_look(minf(walls[k], walls[k2]))
			if look == 0:
				_wreck(out, map, lines, from, to, side, rng)
				last_end = -1.0
				continue
			_bay(out, map, own, from, to, side, look, rng, absf(last_end - from) > 0.05)
			last_end = to
	return out


static func _planked(trench: Trench, k: int) -> bool:
	return trench.is_section_open(k) and trench.brace[k] >= 1.0


## Paños del trozo `index`: cada BAY m, cortados también en cada quiebre del trazado.
static func _bays(trench: Trench, index: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var from := index * TrenchShape.CHUNK
	var to := minf(from + TrenchShape.CHUNK, trench.length)
	var stops := PackedFloat32Array()
	var s := from
	while s < to - 0.001:
		stops.append(s)
		s += BAY
	stops.append(to)
	for d in trench.distances:
		if d > from + 0.05 and d < to - 0.05:
			stops.append(d)
	stops.sort()
	for n in range(1, stops.size()):
		if stops[n] - stops[n - 1] > 0.08:
			out.append(Vector2(stops[n - 1], stops[n]))
	return out


## Punto de la pared del lado `side` en `s` (del tramo recto de `middle`), a `h` m del fondo y `off` m hacia adentro. En un
## quiebre se alarga o se acorta hasta donde se cruza con la pared del tramo que sigue.
static func _wall_point(map: MapData, own: TrenchShape.Line, s: float, middle: float, side: float, h: float, off: float) -> Vector3:
	var i := own._segment(middle)
	var depth := maxf(TrenchShape.depth_on(own, s), 0.05)
	var u := own.half + Trench.BATTER * h / own.trench.depth - off
	var dir := own.dirs[i]
	var left := Vector2(dir.y, -dir.x)
	var t := s - own.starts[i]
	if t < 0.02 and i > 0:
		t -= side * u * tan(clampf(own.dirs[i - 1].angle_to(dir), -2.0, 2.0) * 0.5)
	elif t > own.lengths[i] - 0.02 and i < own.a.size() - 1:
		t += side * u * tan(clampf(dir.angle_to(own.dirs[i + 1]), -2.0, 2.0) * 0.5)
	var p := own.a[i] + dir * t + left * side * u
	var center := own.a[i] + dir * (s - own.starts[i])
	return Vector3(p.x, map.height_at(Vector3(center.x, 0, center.y)) - depth + h, p.y)


static func _bay(out: Dictionary, map: MapData, own: TrenchShape.Line, from: float, to: float, side: float, look: int, rng: RandomNumberGenerator, first: bool) -> void:
	var middle := (from + to) * 0.5
	var depth := minf(TrenchShape.depth_on(own, from), TrenchShape.depth_on(own, to))
	if maxf(TrenchShape.depth_on(own, from), TrenchShape.depth_on(own, to)) < 0.35:
		return
	var tall := maxf(depth, 0.3) + LIFT
	var rows := maxi(1, ceili(tall / PLANK_HEIGHT - 0.2))
	var missing: float = [1.0, 0.5, 0.1, 0.0][look]
	var loose: float = [1.0, 0.5, 0.25, 0.05][look]
	for row in rows:
		var dice := rng.randf()
		var tilt := rng.randf_range(-1.0, 1.0)
		var tone := WOOD[rng.randi() % WOOD.size()].darkened(rng.randf() * 0.28 + 0.12 * (1.0 - float(row) / rows))
		var slack := rng.randf()
		var out_by := rng.randf_range(0.0, 0.012)
		if dice < missing:
			continue
		var h := (row + 0.5) * tall / rows
		var a := _wall_point(map, own, from, middle, side, h, PLANK_THICK * 0.5 + 0.012 + out_by)
		var b := _wall_point(map, own, to, middle, side, h, PLANK_THICK * 0.5 + 0.012 + out_by)
		var short := b - a
		if short.length() < 0.1:
			continue
		if slack < loose:
			a.y += tilt * (0.16 if look == 1 else 0.04)
		var up := (_wall_point(map, own, middle, middle, side, h + 0.3, 0.0) - _wall_point(map, own, middle, middle, side, h, 0.0)).normalized()
		_beam(out[TrenchDressing.Item.PLANK], a, b, up, Vector2(tall / rows * rng.randf_range(0.9, 0.985), PLANK_THICK), tone, 0.012)
	# Puntales: uno al final de cada paño y otro donde empieza la fila.
	var stops := [from, to] if first else [to]
	for s: float in stops:
		var tone := TIMBER[rng.randi() % TIMBER.size()].darkened(rng.randf() * 0.25)
		var thick := POST * rng.randf_range(0.85, 1.2)
		var lean := rng.randf_range(-1.0, 1.0) * (0.3 if look == 1 else 0.03)
		var high := TrenchShape.depth_on(own, s) + POST_LIFT * rng.randf_range(0.55, 1.1)
		if look == 1 and rng.randf() < 0.3:
			continue
		# Un poco hacia adentro del paño: en un quiebre no se pisan los de los dos tramos.
		var at := clampf(s, from + thick * 0.6, to - thick * 0.6) if to - from > 0.3 else middle
		var foot := _wall_point(map, own, at, middle, side, -0.08, PLANK_THICK + 0.02 + thick * 0.5)
		var top := _wall_point(map, own, at, middle, side, high, PLANK_THICK + 0.02 + thick * 0.5)
		var dir := own.dir_at(middle)
		top += Vector3(dir.x, 0.0, dir.y) * lean
		_beam(out[TrenchDressing.Item.LOG], foot, top, Vector3(dir.x, 0.0, dir.y), Vector2(thick, thick), tone, 0.0)
	# El tronco del borde.
	var rail := RAIL * rng.randf_range(0.8, 1.15)
	var rail_tone := TIMBER[rng.randi() % TIMBER.size()].darkened(rng.randf() * 0.2)
	if look >= 2 or rng.randf() > 0.45:
		var a := _wall_point(map, own, from, middle, side, TrenchShape.depth_on(own, from), -rail * 0.45)
		var b := _wall_point(map, own, to, middle, side, TrenchShape.depth_on(own, to), -rail * 0.45)
		a.y += rail * 0.42
		b.y += rail * 0.42 + rng.randf_range(-0.02, 0.02)
		_beam(out[TrenchDressing.Item.LOG], a, b, Vector3.UP, Vector2(rail, rail), rail_tone, -0.04)


## Lo que queda de un paño que cedió: tablas partidas sobre la tierra caída y algún puntal volcado.
static func _wreck(out: Dictionary, map: MapData, lines: Array[TrenchShape.Line], from: float, to: float, side: float, rng: RandomNumberGenerator) -> void:
	var own := lines[0]
	var none: Array[Dictionary] = []
	for n in 4:
		var s := lerpf(from, to, rng.randf())
		var u := own.half * rng.randf_range(0.35, 1.05)
		var turn := rng.randf_range(-0.9, 0.9)
		var length := rng.randf_range(0.35, 0.85)
		var rise := rng.randf_range(0.0, 0.35)
		var tone := WOOD[rng.randi() % WOOD.size()].darkened(rng.randf_range(0.2, 0.45))
		var post := rng.randf() < 0.3
		var p := own.point_on(s) + own.left_at(s) * side * u
		var y := map.height_at(Vector3(p.x, 0, p.y)) + float(TrenchShape.surface(lines, none, p)[0]) + 0.03
		var flat := own.dir_at(s).rotated(turn) * length * 0.5
		var a := Vector3(p.x - flat.x, y, p.y - flat.y)
		var b := Vector3(p.x + flat.x, y + rise * length, p.y + flat.y)
		_beam(out[TrenchDressing.Item.LOG if post else TrenchDressing.Item.PLANK], a, b, Vector3.UP.rotated(Vector3(flat.x, 0, flat.y).normalized(), turn * 0.6),
			Vector2(POST, POST) if post else Vector2(PLANK_THICK, PLANK_HEIGHT * 0.95), tone, 0.0)


## Pieza de `a` a `b` (se acorta `gap` m en total) con su alto hacia `up`; `size`: alto y grueso.
## Refugio hundido: rollizos caídos con una punta en el borde y la otra en el fondo, y tablas por todas partes.
static func _ruin(out: Dictionary, context: Dictionary, index: int) -> void:
	var lines: Array[TrenchShape.Line] = context["lines"]
	var map: MapData = context["map"]
	var own := lines[0]
	var none: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([own.seed, 77])
	var front := own.trench.front
	for n in 34:
		var s := rng.randf_range(front + 0.3, own.trench.length + 0.2)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var near := rng.randf_range(-0.5, 0.7)
		var far := rng.randf_range(0.75, 1.25)
		var drift := rng.randf_range(-1.1, 1.1)
		var big := n < 11
		var tone := (TIMBER[rng.randi() % TIMBER.size()] if big else WOOD[rng.randi() % WOOD.size()]).darkened(rng.randf_range(0.1, 0.4))
		var thick := rng.randf_range(0.16, 0.21)
		var length := rng.randf_range(0.4, 1.3)
		if s >= (index + 1) * TrenchShape.CHUNK or s < index * TrenchShape.CHUNK:
			continue
		var left := own.left_at(s)
		var a2 := own.point_on(s) + left * side * own.half * near
		var b2 := own.point_on(s) + left * side * own.half * (far if big else near) + own.dir_at(s) * (drift if big else 0.0)
		if not big:
			b2 = a2 + left.rotated(drift * 2.8) * length
		var a := Vector3(a2.x, map.height_at(Vector3(a2.x, 0, a2.y)) + float(TrenchShape.surface(lines, none, a2)[0]) + 0.06, a2.y)
		var b := Vector3(b2.x, map.height_at(Vector3(b2.x, 0, b2.y)) + float(TrenchShape.surface(lines, none, b2)[0]) + (0.1 if big else 0.05), b2.y)
		if big:
			beam(out[TrenchDressing.Item.LOG], a, b, Vector3.UP, Vector2(thick, thick), tone)
		else:
			beam(out[TrenchDressing.Item.PLANK], a, b, Vector3.UP, Vector2(PLANK_THICK, PLANK_HEIGHT * 0.95), tone)


static func _beam(buffer: PackedFloat32Array, a: Vector3, b: Vector3, up: Vector3, size: Vector2, tone: Color, gap: float) -> void:
	beam(buffer, a, b, up, size, tone, gap)


static func beam(buffer: PackedFloat32Array, a: Vector3, b: Vector3, up: Vector3, size: Vector2, tone: Color, gap: float = 0.0) -> void:
	var x := b - a
	var length := x.length() - gap
	if length < 0.04:
		return
	x = x.normalized()
	var z := x.cross(up).normalized()
	var y := z.cross(x)
	TrenchDressing.put(buffer, Basis(x * length, y * size.x, z * size.y), (a + b) * 0.5, tone)

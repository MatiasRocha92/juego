class_name Earthwork
extends RefCounted
## JUG-162 (D359): movimiento de tierra bajo una línea (camino ahora; vías del tren más adelante).
##
## Cada línea tiene una rasante: la altura de su corona a lo largo. Sale del terreno original suavizado
## (promedio a lo ancho y a lo largo) más la altura de cada nodo (positiva: terraplén; negativa: desmonte),
## y en una punta unida a otra línea, la altura de esa otra en ese punto.
##
## Perfil a lo ancho: corona plana hasta `core` m del eje; después, talud de `slope` m horizontales por
## metro de alto, que sube (desmonte) o baja (terraplén) hasta encontrar el terreno original:
##     nuevo = clamp(original, rasante − e, rasante + e), con e = max(d − core, 0) / slope.
## La misma cuenta da terraplén donde el terreno está más bajo y desmonte donde está más alto. Opcional,
## cuneta en V al pie de la corona donde no hay terraplén.
##
## El terreno original queda guardado en `base` (índice de vértice -> altura antes de toda obra, solo los
## vértices tocados): rehacer la obra de una zona parte siempre del original, así que mover, subir o borrar
## una línea deja el terreno como si la línea siempre hubiera estado así (y deshacer vuelve exacto).
##
## JUG-163: retoques a mano encima de la obra (pincel de terreno, sellos): se guardan en el mismo
## diccionario con la clave `offset_key(índice)` (negativa) como lo que se sumó; al rehacer la obra se
## vuelven a sumar, así que no se pierden. Si la obra se va de ese vértice, el retoque queda en el terreno.
## Tramos de puente (`Line.bridge`): sin tierra debajo; la rasante va recta de estribo a estribo y el talud
## de cada estribo baja en cono.

const SAMPLE_M: float = 1.0
## Suavizado de la rasante (muestras de radio y pasadas): sin escalones de un metro.
const SMOOTH_RADIUS: int = 4
const SMOOTH_PASSES: int = 3
## Suavizado de la altura de los nodos entre uno y otro.
const ELEVATION_RADIUS: int = 3
## Metros desde la punta en los que una línea unida a otra llega a la altura de la otra.
const JOIN_BLEND_M: float = 12.0
## Lo más lejos del eje que puede llegar un talud.
const MAX_REACH: float = 90.0
## Cuneta: centro a DITCH_OFFSET m afuera de la banquina (desde road.width / 2 + shoulder), media
## anchura y hondura; no se cava donde la corona queda más de DITCH_MAX_FILL m por encima del original.
const DITCH_OFFSET: float = 0.9
const DITCH_HALF: float = 1.0
const DITCH_DEPTH: float = 0.3
const DITCH_MAX_FILL: float = 0.3
## Cambios más chicos que esto no se escriben.
const EPSILON: float = 0.0005


class Line:
	extends RefCounted
	var id: String = ""
	var points := PackedVector2Array()
	## Altura de cada nodo sobre (o bajo) el terreno suavizado, en metros.
	var elevations := PackedFloat32Array()
	## Media anchura de la corona plana, de la parte que se promedia para la rasante y del borde de la
	## banquina (centro de la cuneta = ditch_from + DITCH_OFFSET).
	var core: float = 4.0
	var cross: float = 3.0
	var ditch_from: float = 4.0
	var slope: float = 2.0
	var ditch: bool = false
	## Altura obligada en cada punta (NAN: libre): la de la línea a la que se une.
	var end_heights := PackedFloat32Array([NAN, NAN])
	## JUG-163: alturas obligadas en el medio (cruces a nivel con otra línea que manda): (a lo largo, altura).
	var pins := PackedVector2Array()
	## JUG-163: un valor por tramo entre puntos (1: puente).
	var bridge := PackedByteArray()
	# Calculado por `prepare`.
	## 1 en las muestras de un puente (sin tierra).
	var skip := PackedByteArray()
	var samples: RoadPath.Samples
	var grade := PackedFloat32Array()
	var reach: float = 0.0

	func is_ready() -> bool:
		return samples != null and grade.size() == samples.positions.size() and grade.size() >= 2

	## Rasante en el punto de la curva a `along` m del principio.
	func grade_at(along: float) -> float:
		var n := grade.size()
		var f := clampf(along / SAMPLE_M, 0.0, float(n - 1))
		var i := mini(floori(f), n - 2)
		return lerpf(grade[i], grade[i + 1], f - i)

	func bounds() -> Rect2:
		var rect := Rect2(points[0], Vector2.ZERO)
		for p in points:
			rect = rect.expand(p)
		return rect.grow(reach + 2.0)


## JUG-163: clave del retoque a mano del vértice `index` en el diccionario del original.
static func offset_key(index: int) -> int:
	return -index - 1


## Altura del terreno original en (x, z): como MapData.height_at, pero leyendo `base` donde hay obra.
static func base_height(map: MapData, base: Dictionary, p: Vector2) -> float:
	var half := map.size_m * MapData.CELL_M * 0.5
	var gx := (p.x + half) / MapData.CELL_M
	var gz := (p.y + half) / MapData.CELL_M
	var ix := clampi(floori(gx), 0, map.size_m - 1)
	var iz := clampi(floori(gz), 0, map.size_m - 1)
	var fx := clampf(gx - ix, 0.0, 1.0)
	var fz := clampf(gz - iz, 0.0, 1.0)
	var row := map.size_m + 1
	var k := iz * row + ix
	var h00: float = base.get(k, map.heights[k])
	var h10: float = base.get(k + 1, map.heights[k + 1])
	var h01: float = base.get(k + row, map.heights[k + row])
	var h11: float = base.get(k + row + 1, map.heights[k + row + 1])
	if fx + fz <= 1.0:
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


## Calcula la curva, la rasante y hasta dónde llega el talud de `line`.
static func prepare(map: MapData, base: Dictionary, line: Line) -> void:
	line.samples = RoadPath.sample(line.points, SAMPLE_M)
	line.grade = PackedFloat32Array()
	var n := line.samples.positions.size()
	if n < 2:
		return
	# Terreno original promediado a lo ancho.
	var raw := PackedFloat32Array()
	raw.resize(n)
	for i in n:
		var p := line.samples.positions[i]
		var side := Vector2(-line.samples.tangents[i].y, line.samples.tangents[i].x)
		var sum := 0.0
		for f: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			sum += base_height(map, base, p + side * line.cross * f)
		raw[i] = sum / 5.0
	for pass_index in SMOOTH_PASSES:
		raw = _box(raw, SMOOTH_RADIUS)
	# Altura de los nodos: lineal entre uno y otro, apenas suavizada.
	var elevation := PackedFloat32Array()
	elevation.resize(n)
	elevation.fill(0.0)
	var count := mini(line.points.size(), line.elevations.size())
	var along := node_distances(line)
	if count >= 2:
		var k := 0
		for i in n:
			var d := line.samples.distances[i]
			while k < count - 2 and along[k + 1] < d:
				k += 1
			var span := along[k + 1] - along[k]
			var t := clampf((d - along[k]) / span, 0.0, 1.0) if span > 0.0001 else 1.0
			elevation[i] = lerpf(line.elevations[k], line.elevations[k + 1], t)
		var exact_ends := [elevation[0], elevation[n - 1]]
		elevation = _box(_box(elevation, ELEVATION_RADIUS), ELEVATION_RADIUS)
		# Las puntas, a la altura justa de su nodo.
		for i in n:
			var d := line.samples.distances[i]
			var w0 := 1.0 - smoothstep(0.0, ELEVATION_RADIUS * 2.0 * SAMPLE_M, d)
			var w1 := 1.0 - smoothstep(0.0, ELEVATION_RADIUS * 2.0 * SAMPLE_M, line.samples.length() - d)
			elevation[i] = lerpf(lerpf(elevation[i], exact_ends[0], w0), exact_ends[1], w1)
	elif line.elevations.size() >= 1:
		elevation.fill(line.elevations[0])
	line.grade.resize(n)
	for i in n:
		line.grade[i] = raw[i] + elevation[i]
	# Puntas unidas a otra línea: a su altura.
	for end in 2:
		var target := line.end_heights[end]
		if is_nan(target):
			continue
		var delta := target - line.grade[0 if end == 0 else n - 1]
		for i in n:
			var d := line.samples.distances[i] if end == 0 else line.samples.length() - line.samples.distances[i]
			line.grade[i] += delta * (1.0 - smoothstep(0.0, JOIN_BLEND_M, d))
	# JUG-163: cruces a nivel con una línea que manda: a su altura (suave, como las puntas).
	for pin in line.pins:
		var i_pin := clampi(roundi(pin.x / SAMPLE_M), 0, n - 1)
		var delta := pin.y - line.grade[i_pin]
		for i in n:
			line.grade[i] += delta * (1.0 - smoothstep(0.0, JOIN_BLEND_M, absf(line.samples.distances[i] - pin.x)))
	# JUG-163: puentes: rasante recta de estribo a estribo; esas muestras no mueven tierra.
	line.skip = PackedByteArray()
	line.skip.resize(n)
	line.skip.fill(0)
	if line.bridge.size() > 0 and along.size() >= 2:
		var k := 0
		var run_from := -1
		for i in n:
			var d := line.samples.distances[i]
			while k < along.size() - 2 and along[k + 1] < d:
				k += 1
			var on := k < line.bridge.size() and line.bridge[k] != 0 and d > along[k] and d < along[k + 1]
			if on:
				line.skip[i] = 1
				if run_from < 0:
					run_from = maxi(i - 1, 0)
			elif run_from >= 0:
				_straight(line.grade, run_from, i)
				run_from = -1
		if run_from >= 0:
			_straight(line.grade, run_from, n - 1)
	# Hasta dónde llega el talud: el mayor desnivel con el terreno a los costados.
	var worst := 0.0
	for i in range(0, n, 2):
		if line.skip[i] != 0:
			continue
		var p := line.samples.positions[i]
		var side := Vector2(-line.samples.tangents[i].y, line.samples.tangents[i].x)
		for offset: float in [0.0, line.core, line.core + 4.0, line.core + 10.0, line.core + 20.0]:
			for s: float in [-1.0, 1.0]:
				worst = maxf(worst, absf(line.grade[i] - base_height(map, base, p + side * offset * s)))
	line.reach = minf(line.core + line.slope * (worst + 1.0) + (DITCH_OFFSET + DITCH_HALF + line.ditch_from - line.core if line.ditch else 0.0) + 1.0, MAX_REACH)
	line.reach = maxf(line.reach, line.core + 1.0)


## JUG-163: distancia a lo largo de la curva de cada nodo de `line` (ya muestreada).
static func node_distances(line: Line) -> PackedFloat32Array:
	var along := PackedFloat32Array()
	var count := line.points.size()
	for k in count:
		var at := 0.0 if k == 0 else (line.samples.length() if k == count - 1 else RoadPath.nearest(line.samples, line.points[k]).y)
		along.append(maxf(at, along[k - 1] if k > 0 else 0.0))
	return along


## Rasante recta entre las muestras `from` y `to` (un puente).
static func _straight(grade: PackedFloat32Array, from: int, to: int) -> void:
	if to <= from:
		return
	var a := grade[from]
	var b := grade[to]
	for i in range(from + 1, to):
		grade[i] = lerpf(a, b, float(i - from) / (to - from))


## Rehace la obra de todas las `lines` (ya preparadas; en orden: la última manda) en la zona `area` de
## vértices, partiendo del terreno original. Devuelve {"heights": índice -> Vector2(antes, después),
## "base": índice -> Vector2(antes, después) (NAN: sin original guardado), "area": Rect2i cambiada}.
## `spans` (JUG-325): por línea, las muestras (de x a y) que pueden llegar a `area`; vacío: todas.
static func rebuild(map: MapData, base: Dictionary, lines: Array[Line], area: Rect2i, spans: Array[Vector2i] = []) -> Dictionary:
	var result := {"heights": {}, "base": {}, "area": Rect2i()}
	area = area.intersection(Rect2i(0, 0, map.side(), map.side()))
	if area.size.x <= 0 or area.size.y <= 0:
		return result
	var w := area.size.x
	var h := area.size.y
	var cur := PackedFloat32Array()
	var original := PackedFloat32Array()
	cur.resize(w * h)
	original.resize(w * h)
	for z in h:
		for x in w:
			var index := map.index_of(area.position.x + x, area.position.y + z)
			var b: float = base.get(index, map.heights[index])
			original[z * w + x] = b
			cur[z * w + x] = b
	var in_core := PackedByteArray()
	in_core.resize(w * h)
	in_core.fill(0)
	var dip := PackedFloat32Array()
	dip.resize(w * h)
	dip.fill(0.0)
	var dist := PackedFloat32Array()
	var along_grade := PackedFloat32Array()
	dist.resize(w * h)
	along_grade.resize(w * h)
	for n in lines.size():
		var line := lines[n]
		if not line.is_ready():
			continue
		dist.fill(INF)
		_nearest(map, line, area, dist, along_grade, spans[n] if n < spans.size() else Vector2i(0, line.samples.positions.size() - 1))
		var ditch_center := line.ditch_from + DITCH_OFFSET
		for v in w * h:
			var d := dist[v]
			if d > line.reach:
				continue
			var g := along_grade[v]
			var e := maxf(d - line.core, 0.0) / maxf(line.slope, 0.05)
			cur[v] = clampf(cur[v], g - e, g + e)
			if d <= line.core:
				in_core[v] = 1
			elif line.ditch and g - original[v] < DITCH_MAX_FILL:
				var depth := DITCH_DEPTH * clampf(1.0 - absf(d - ditch_center) / DITCH_HALF, 0.0, 1.0)
				dip[v] = maxf(dip[v], depth)
	var heights: Dictionary = result["heights"]
	var base_changes: Dictionary = result["base"]
	var changed := Rect2i()
	for z in h:
		for x in w:
			var v := z * w + x
			var after := cur[v] - (dip[v] if in_core[v] == 0 else 0.0)
			var index := map.index_of(area.position.x + x, area.position.y + z)
			var b := original[v]
			var had := base.has(index)
			var key := offset_key(index)
			var touch: float = base.get(key, 0.0)
			if absf(after - b) > EPSILON:
				if not had:
					base[index] = b
					base_changes[index] = Vector2(NAN, b)
				after += touch
			else:
				# Sin obra: el retoque (si había) pasa a ser parte del terreno.
				after = b + touch
				if had:
					base.erase(index)
					base_changes[index] = Vector2(b, NAN)
				if base.has(key):
					base.erase(key)
					base_changes[key] = Vector2(touch, NAN)
			var before := map.heights[index]
			if absf(after - before) > EPSILON * 0.2:
				map.heights[index] = after
				heights[index] = Vector2(before, after)
				var cell := Rect2i(area.position.x + x, area.position.y + z, 1, 1)
				changed = cell if changed.size == Vector2i.ZERO else changed.merge(cell)
	result["area"] = changed
	return result


## Vértices por lado de las casillas de `rebuild_tiled` (las de los trozos del terreno).
const TILE: int = 32


## JUG-325 (D639): lo mismo que `rebuild`, pero solo en las casillas de TILE vértices que alcanza alguna línea o que ya
## tenían obra. En un camino que cruza un mapa de 1024 m, el rectángulo entero era casi todo campo sin tocar: 1,4 s.
## Suma "areas": Array[Rect2i], la zona cambiada de cada casilla ("area" es la caja de todas).
static func rebuild_tiled(map: MapData, base: Dictionary, lines: Array[Line], area: Rect2i) -> Dictionary:
	var areas: Array[Rect2i] = []
	var result := {"heights": {}, "base": {}, "area": Rect2i(), "areas": areas}
	area = area.intersection(Rect2i(0, 0, map.side(), map.side()))
	if area.size.x <= 0 or area.size.y <= 0:
		return result
	# Casilla -> {número de línea -> (primera, última muestra) que llega}.
	var tiles := {}
	for n in lines.size():
		var line := lines[n]
		if not line.is_ready():
			continue
		# El margen de _nearest y uno más.
		var cells := ceili(line.reach / MapData.CELL_M) + 3
		for i in line.samples.positions.size():
			var p := line.samples.positions[i]
			var g := map.grid_of(Vector3(p.x, 0.0, p.y))
			for tz in range(floori((g.y - cells) / TILE), floori((g.y + cells) / TILE) + 1):
				for tx in range(floori((g.x - cells) / TILE), floori((g.x + cells) / TILE) + 1):
					var key := Vector2i(tx, tz)
					if not tiles.has(key):
						tiles[key] = {}
					var own: Dictionary = tiles[key]
					var span: Vector2i = own.get(n, Vector2i(i, i))
					own[n] = Vector2i(span.x, i)
	var side := map.side()
	for index: int in base:
		var at := index if index >= 0 else offset_key(index)
		var key := Vector2i((at % side) / TILE, (at / side) / TILE)
		if not tiles.has(key):
			tiles[key] = {}
	var heights: Dictionary = result["heights"]
	var base_changes: Dictionary = result["base"]
	var changed := Rect2i()
	for key: Vector2i in tiles:
		var rect := Rect2i(key * TILE, Vector2i(TILE, TILE)).intersection(area)
		if rect.size.x <= 0 or rect.size.y <= 0:
			continue
		var near: Array[Line] = []
		var spans: Array[Vector2i] = []
		var own: Dictionary = tiles[key]
		# En el orden de `lines`: la última manda.
		for n in lines.size():
			if own.has(n):
				near.append(lines[n])
				spans.append(own[n])
		var part := rebuild(map, base, near, rect, spans)
		heights.merge(part["heights"])
		base_changes.merge(part["base"])
		var box: Rect2i = part["area"]
		if box.size != Vector2i.ZERO:
			areas.append(box)
			changed = box if changed.size == Vector2i.ZERO else changed.merge(box)
	result["area"] = changed
	return result


## Distancia de cada vértice de `area` al eje de `line` (si es menor que su alcance) y la rasante ahí.
## JUG-163: cada tramo de muestra recorre solo su franja (las celdas que caen entre las perpendiculares
## de sus dos puntas, más un margen que crece con lo que dobla la curva ahí); las puntas de la línea, todo
## su alrededor. Antes recorría un cuadrado de alcance × alcance por tramo.
static func _nearest(map: MapData, line: Line, area: Rect2i, dist: PackedFloat32Array, grade_out: PackedFloat32Array,
		span: Vector2i) -> void:
	var w := area.size.x
	var positions := line.samples.positions
	var cells := ceili(line.reach / MapData.CELL_M) + 1
	var count := positions.size()
	for i in range(maxi(span.x, 1), mini(span.y + 1, count - 1) + 1):
		var a := positions[i - 1]
		var ab := positions[i] - a
		var len2 := maxf(ab.length_squared(), 0.000001)
		var seg_len := sqrt(len2)
		# Margen a cada punta: lo que se abre la cuña de afuera en la curva (al alcance), y medio metro.
		var turn := 0.0
		if i >= 2:
			turn = maxf(turn, absf(ab.angle_to(positions[i - 1] - positions[i - 2])))
		if i + 1 < count:
			turn = maxf(turn, absf(ab.angle_to(positions[i + 1] - positions[i])))
		var margin := 0.75 + line.reach * minf(turn, 1.5) * 1.2
		var lo := -INF if i == 1 else -margin * seg_len
		var hi := INF if i == count - 1 else len2 + margin * seg_len
		var ga := map.grid_of(Vector3(minf(a.x, a.x + ab.x), 0, minf(a.y, a.y + ab.y)))
		var gb := map.grid_of(Vector3(maxf(a.x, a.x + ab.x), 0, maxf(a.y, a.y + ab.y)))
		var x0 := maxi(floori(ga.x) - cells, area.position.x)
		var x1 := mini(ceili(gb.x) + cells, area.end.x - 1)
		var z0 := maxi(floori(ga.y) - cells, area.position.y)
		var z1 := mini(ceili(gb.y) + cells, area.end.y - 1)
		# JUG-163: tramo de puente: no mueve tierra (los estribos, sí).
		if not line.skip.is_empty() and line.skip[i - 1] != 0 and line.skip[i] != 0:
			continue
		var g0 := line.grade[i - 1]
		var g1 := line.grade[i]
		for iz in range(z0, z1 + 1):
			var pz := iz * MapData.CELL_M - map.half_size()
			var row := (iz - area.position.y) * w - area.position.x
			# Columnas de la franja en esta fila: lo <= (x - a.x)·ab.x + (z - a.y)·ab.y <= hi.
			var rx0 := x0
			var rx1 := x1
			var cz := (pz - a.y) * ab.y
			if absf(ab.x) > 0.000001:
				var xa := a.x + (lo - cz) / ab.x
				var xb := a.x + (hi - cz) / ab.x
				var left := minf(xa, xb)
				var right := maxf(xa, xb)
				if left > -INF:
					rx0 = maxi(rx0, floori((left + map.half_size()) / MapData.CELL_M))
				if right < INF:
					rx1 = mini(rx1, ceili((right + map.half_size()) / MapData.CELL_M))
			elif cz < lo or cz > hi:
				continue
			for ix in range(rx0, rx1 + 1):
				var px := ix * MapData.CELL_M - map.half_size()
				var qx := px - a.x
				var qz := pz - a.y
				var t := clampf((qx * ab.x + qz * ab.y) / len2, 0.0, 1.0)
				var dx := qx - ab.x * t
				var dz := qz - ab.y * t
				var d := sqrt(dx * dx + dz * dz)
				var v := row + ix
				if d < dist[v]:
					dist[v] = d
					grade_out[v] = lerpf(g0, g1, t)


## Vista previa de una línea preparada: bordes de la corona a la altura de la rasante y pie del talud
## sobre el terreno original, cada `every` m. Devuelve {"crown_left", "crown_right", "toe_left",
## "toe_right": PackedVector3Array}.
static func outline(map: MapData, base: Dictionary, line: Line, every: float = 2.0) -> Dictionary:
	var lines := {"crown_left": PackedVector3Array(), "crown_right": PackedVector3Array(),
		"toe_left": PackedVector3Array(), "toe_right": PackedVector3Array()}
	if not line.is_ready():
		return lines
	var n := line.samples.positions.size()
	var stride := maxi(1, roundi(every / SAMPLE_M))
	# Los PackedArray se copian al sacarlos de un diccionario: se llenan sueltos y se guardan al final.
	var crown_left := PackedVector3Array()
	var crown_right := PackedVector3Array()
	var toe_left := PackedVector3Array()
	var toe_right := PackedVector3Array()
	var i := 0
	while true:
		var p := line.samples.positions[i]
		var g := line.grade[i]
		var side := Vector2(-line.samples.tangents[i].y, line.samples.tangents[i].x)
		for s: float in [1.0, -1.0]:
			var edge := p + side * line.core * s
			if s > 0.0:
				crown_left.append(Vector3(edge.x, g, edge.y))
			else:
				crown_right.append(Vector3(edge.x, g, edge.y))
			var toe_at := line.core
			var t := line.core
			# JUG-163: bajo un puente no hay talud: la raya baja derecho al suelo.
			if not line.skip.is_empty() and line.skip[i] != 0:
				t = INF
				var below := Vector3(edge.x, base_height(map, base, edge), edge.y)
				if s > 0.0:
					toe_left.append(below)
				else:
					toe_right.append(below)
				continue
			while t < line.reach:
				var q := p + side * t * s
				if absf(base_height(map, base, q) - g) <= (t - line.core) / maxf(line.slope, 0.05):
					break
				t += 0.5
			toe_at = minf(t, line.reach)
			var toe := p + side * toe_at * s
			var toe_point := Vector3(toe.x, base_height(map, base, toe), toe.y)
			if s > 0.0:
				toe_left.append(toe_point)
			else:
				toe_right.append(toe_point)
		if i == n - 1:
			break
		i = mini(i + stride, n - 1)
	lines["crown_left"] = crown_left
	lines["crown_right"] = crown_right
	lines["toe_left"] = toe_left
	lines["toe_right"] = toe_right
	return lines


static func _box(values: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var n := values.size()
	var sums := PackedFloat64Array([0.0])
	for i in n:
		sums.append(sums[i] + values[i])
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var lo := maxi(0, i - radius)
		var hi := mini(n - 1, i + radius)
		out[i] = (sums[hi + 1] - sums[lo]) / float(hi - lo + 1)
	return out

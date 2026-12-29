class_name TrenchShape
extends RefCounted

## JUG-176 (D387, D388): superficie de tierra de una trinchera cavada a pala, como unión con las demás.
## - Perfil: la altura de cada punto sale de su distancia `d` al eje de cada trinchera cercana (en las puntas,
##   la distancia cuenta también lo que falta hasta la punta: punta cuadrada, como su recorte). Hasta el borde
##   del fondo (ancho/2), el fondo; hasta el borde de arriba, la pared; después, el parapeto de tierra removida
##   hasta su pie. Si alguna trinchera pone allí hueco (fondo o pared), manda el hueco más hondo; si no, el
##   parapeto más alto. Así curvas, codos, T y cruces son una sola superficie: las paredes se abren donde
##   cae el hueco de otra y los parapetos se juntan, sin cortes por tramo.
## - Malla: filas a lo largo del eje cada "row" m de su tipo (en cada codo, un abanico de filas que gira con el eje) y
##   columnas a través (en m desde el eje), en cada tramo de tiras abiertas. Cada vértice es de la trinchera
##   cuyo borde tiene más cerca y del tramo o codo de esa trinchera que tiene más cerca: cada triángulo se
##   recorta a lo que es de su trinchera y de los rasgos de sus filas (_clipped), así las mallas vecinas acaban
##   en la misma línea, sin solaparse ni dejar huecos. Donde no
##   hay hueco ni parapeto el vértice va SEAM_DROP bajo el suelo (lo tapa el terreno) y los triángulos que
##   solo tienen esos se quitan.
## - A pala: con ruido fijo en el mundo (igual en todas las trincheras, sin cortes en las uniones), el borde
##   de arriba entra y sale, la pared tiene bultos y panza, el fondo terrones, y el parapeto cambia de alto,
##   de ancho y de cresta, con terrones encima; los colores van manchados. Acotado para el juego: el fondo
##   solo sube (terrones), el borde solo entra (nunca fuera del recorte del terreno) y el parapeto no pasa de
##   BERM_CAP veces su alto (de pie se sigue tirando por encima; agachado sigue tapando).

## JUG-178 (D401): cuánto entra y sale la pared del final (m) y el radio de sus esquinas con las paredes de los
## lados (m).
const END_WOBBLE: float = 0.14
## JUG-179 (D404): tierra caída (m) desde la que el fondo empieza a verse como tierra removida y con la que ya lo es.
const SOIL_FROM: float = 0.04
const SOIL_FULL: float = 0.18
const END_ROUND: float = 0.6
## Filas a menos de top + esto de una punta: sus columnas de pared buscan la pared del final.
const END_ZONE: float = 1.2
## JUG-177 (D397): filas finas en las puntas y en las uniones (paredes de través).
const DENSE_ROW: float = 0.1
## JUG-177: cuánto entra cada malla en la zona de la trinchera vecina (m).
const OVERLAP: float = 0.15
## Paso del abanico de un codo (rad, unos 12°).
const FAN_STEP: float = 0.21
## Más allá del pie del parapeto (m): la última columna, bajo el suelo.
const OUTER_MARGIN: float = 0.15
## JUG-177: hasta dónde (m) una unión entre trincheras cambia la forma de la otra (curva de la esquina).
const JOIN_REACH: float = 0.6
const SEAM_DROP: float = 0.03
## Pasos para hallar en una arista dónde empieza la otra trinchera.
const CLIP_STEPS: int = 10
## JUG-177 (D394): tierra caída al pie de referencia (m) y tamaño del ruido de las líneas largas (m). Lo demás, en TrenchStyle.
const FOOT_DEBRIS: float = 0.12
const WOBBLE_SCALE: float = 2.6
## JUG-177 (D395): radio de la curva en las uniones (m, ± la variación) y charcos del fondo (tamaño y hondura, m).
const FILLET: float = 1.5
const FILLET_VARIATION: float = 0.35
const PUDDLE_LENGTH: float = 3.2
const PUDDLE_DIP: float = 0.02
## Agua del barro del fondo (alfa del color): el charco es 1.
const WET_MUD: float = 0.6
const FLOOR_BUMP: float = 0.05
const BERM_CAP: float = 1.3
const CLUMP: float = 0.08
const LOOSE_FULL: float = 0.35
const TABLE_STEP: float = 0.25
## Tamaño del ruido (m): el del borde y la pared, el de los terrones y el de las manchas.
const SHAPE_SCALE: float = 1.6
const CLOD_SCALE: float = 0.35
const MOTTLE_SCALE: float = 0.8
const JOINT: int = 100000
## JUG-321: la bajada a un refugio hondo empieza a tanto del eje de la trinchera, del lado de enfrente, y termina a tanto del frente (m).
const SINK_START: float = 0.5
const SINK_CLEAR: float = 0.38

const FLOOR_SHADE: Color = Color(0.6, 0.55, 0.5)
const WET_SHADE: Color = Color(0.5, 0.46, 0.42)
const WALL_SHADE: Color = Color(0.66, 0.6, 0.54)
const WALL_DARK: Color = Color(0.52, 0.47, 0.42)
const BERM_SHADE: Color = Color(0.9, 0.84, 0.76)
const DRY_BERM: Color = Color(0.9, 0.84, 0.76, 0.0)
const LOOSE_SHADE: Color = Color(1.0, 0.94, 0.85)
const CLOD_SHADE: Color = Color(0.72, 0.65, 0.58)

## Hombro limpio de la excavadora: apenas sobre el suelo (m).
const SHOULDER_LIFT: float = 0.02
## [altura sobre el suelo, Kind, tierra suelta, agua, tierra removida, orilla que se deshace] donde no hay nada.
const SMOOTH_TURN: float = 0.5
const SMOOTH_REACH: float = 3.5
const EDGE_SLACK: float = 0.002
## Lo recortado del terreno sin hueco ni montón encima: tierra suelta a ras.
const ON_CUT: Array = [0.0, 0, 0.6, 0.0, 0.0, 0.0, 0.05]
const NOTHING: Array = [0.0, 0, 0.0, 0.0, 0.0, 0.0]
## JUG-319: largo (m) de cada trozo que se arma y se cambia por separado. Múltiplo de los pasos de fila: la fila del borde es
## la misma para los dos trozos.
const CHUNK: float = 6.0

enum Kind { NONE, FLOOR, WALL, BERM }

static var _noise: FastNoiseLite


## Datos de una trinchera para medir distancias y perfiles.
class Line:
	var trench: Trench
	var a: PackedVector2Array = PackedVector2Array()
	var dirs: PackedVector2Array = PackedVector2Array()
	var lengths: PackedFloat32Array = PackedFloat32Array()
	var starts: PackedFloat32Array = PackedFloat32Array()
	var boxes: Array[Rect2] = []
	var bounds: Rect2
	var half: float
	var top: float
	var foot: float
	var depth: PackedFloat32Array = PackedFloat32Array()
	var fill_left: PackedFloat32Array = PackedFloat32Array()
	var fill_right: PackedFloat32Array = PackedFloat32Array()
	var dug: PackedFloat32Array = PackedFloat32Array()
	var cuts: Array[Dictionary] = []
	## JUG-177: desfase del ruido de esta trinchera (su borde no copia el de las demás).
	var seed: float = 0.0
	## JUG-319: medidas de su tipo (TrenchStyle).
	var look: Dictionary = {}
	## JUG-320: 1 donde la pared de ese lado tiene tablas: recta y lisa.
	var brace_left: PackedFloat32Array = PackedFloat32Array()
	var brace_right: PackedFloat32Array = PackedFloat32Array()
	var braced: bool = false

	func _segment(s: float) -> int:
		for i in a.size():
			if s <= starts[i] + lengths[i] + 0.0001:
				return i
		return a.size() - 1

	func point_on(s: float) -> Vector2:
		var i := _segment(s)
		return a[i] + dirs[i] * (s - starts[i])

	func dir_at(s: float) -> Vector2:
		return dirs[_segment(s)]

	func left_at(s: float) -> Vector2:
		var dir := dir_at(s)
		return Vector2(dir.y, -dir.x)


## Caras (triángulos en el mundo, mirando hacia arriba) y un color por vértice de la trinchera `trench`,
## unida con las de `all` (las cavadas). `base_cutouts`: plantas de casas (sin parapeto encima).
static func build(map: MapData, trench: Trench, all: Array[Trench], base_cutouts: Array[Dictionary]) -> Dictionary:
	return build_prepared(prepare(map, trench, all, base_cutouts))


## JUG-176: copia de lo que hace falta para armar la superficie (en el hilo principal): alturas del terreno
## (el arreglo se comparte hasta que alguien lo cambia: quien lo cambia se queda con otra copia), las líneas
## con sus tablas de hondura y tierra caída, y las plantas. `build_prepared` puede correr en otro hilo.
## JUG-188 (D423): `line_cache` (opcional): líneas ya armadas por [id de la trinchera, revisión]; quien la pasa
## las reutiliza entre llamadas mientras la trinchera no cambie (las líneas solo se leen después).
## JUG-319: se puede llamar desde un hilo con copias (`Trench.snapshot`) y un mapa que nadie cambia.
static func prepare(map: MapData, trench: Trench, all: Array[Trench], base_cutouts: Array[Dictionary],
		line_cache: Variant = null) -> Dictionary:
	_noise_at(Vector2.ZERO, 1.0, 0)
	var ground := MapData.new()
	ground.size_m = map.size_m
	ground.heights = map.heights
	var own := _cached_line(trench, line_cache)
	var lines: Array[Line] = [own]
	for other in all:
		if other == trench or not other.is_dug():
			continue
		# Antes de armar su línea, una caja barata con sus puntos.
		if not _rough_bounds(other).intersects(own.bounds):
			continue
		var line := _cached_line(other, line_cache)
		if line.bounds.intersects(own.bounds):
			lines.append(line)
	var houses: Array[Dictionary] = []
	for cut in base_cutouts:
		var center: Vector2 = cut.get("center", Vector2.ZERO)
		var half: Vector2 = cut.get("half", Vector2.ZERO)
		if own.bounds.grow(half.length()).has_point(center):
			houses.append(cut.duplicate())
	return {"map": ground, "lines": lines, "houses": houses, "runs": _runs(trench)}


## JUG-319: con `chunk` >= 0, solo el trozo de CHUNK m que empieza en chunk · CHUNK (las filas son las mismas que armando
## la trinchera entera: los trozos se juntan sin rendija).
static func build_prepared(context: Dictionary, chunk: int = -1) -> Dictionary:
	var faces := PackedVector3Array()
	var colors := PackedColorArray()
	# JUG-179 (D404), JUG-319: por vértice: tierra removida (0–1: donde una explosión levantó el fondo, color de cráter),
	# hondura bajo el suelo de antes (m, las capas de tierra), orilla que se deshace (0–1) y distancia a lo largo (m).
	var extras := PackedVector4Array()
	# Las filas de al lado, del trozo vecino: solo para que las normales del borde sean las mismas en los dos.
	var ghost_faces := PackedVector3Array()
	var ghost_colors := PackedColorArray()
	var ghost_extras := PackedVector4Array()
	var map: MapData = context["map"]
	var lines: Array[Line] = context["lines"]
	var houses: Array[Dictionary] = context["houses"]
	var own := lines[0]
	var columns := _columns(own)
	var dense := _dense_spans(lines, context["runs"])
	var walls := _wall_columns(own)
	for run: Vector2 in context["runs"]:
		if chunk >= 0 and (run.y <= chunk * CHUNK or run.x >= (chunk + 1) * CHUNK):
			continue
		var rows := _rows(own, run.x, run.y, dense)
		# De qué trozo es la franja entre cada fila y la anterior.
		var owners := PackedInt32Array()
		owners.resize(rows.size())
		for n in range(1, rows.size()):
			var middle := clampf((float(rows[n][3]) + float(rows[n - 1][3])) * 0.5, run.x + 0.01, run.y - 0.01)
			owners[n] = floori(middle / CHUNK)
		owners[0] = owners[mini(1, rows.size() - 1)]
		var grid: Array = []
		grid.resize(rows.size())
		for n in rows.size():
			if chunk >= 0:
				var wanted := false
				for k in range(maxi(1, n - 1), mini(rows.size(), n + 3)):
					wanted = wanted or owners[k] == chunk
				if not wanted:
					continue
			var center: Vector2 = rows[n][0]
			var left: Vector2 = rows[n][1]
			var cells: Array = []
			for u in _row_columns(lines, center, left, columns, walls):
				cells.append(_vertex(map, lines, houses, center + left * u))
			grid[n] = cells
		for n in range(1, grid.size()):
			if grid[n - 1] == null or grid[n] == null:
				continue
			var r0: Array = grid[n - 1]
			var r1: Array = grid[n]
			var mine := chunk < 0 or owners[n] == chunk
			var target_faces := faces if mine else ghost_faces
			var target_colors := colors if mine else ghost_colors
			var target_extras := extras if mine else ghost_extras
			# Rasgos de estas dos filas (y el codo entre dos tramos seguidos): lo demás es de otras filas.
			var accepted := _accepted(own, rows[n - 1][2], rows[n][2])
			for c in columns.size() - 1:
				_clipped(target_faces, target_colors, target_extras, map, lines, houses, [r0[c], r0[c + 1], r1[c + 1]], accepted)
				_clipped(target_faces, target_colors, target_extras, map, lines, houses, [r0[c], r1[c + 1], r1[c]], accepted)
			if mine:
				faces = target_faces
				colors = target_colors
				extras = target_extras
			else:
				ghost_faces = target_faces
				ghost_colors = target_colors
				ghost_extras = target_extras
	var count := faces.size()
	var smooth := faces.duplicate()
	smooth.append_array(ghost_faces)
	var normals := vertex_normals(smooth)
	normals.resize(count)
	return {"faces": faces, "colors": colors, "extras": extras, "grid": height_grid(faces), "normals": normals}


## JUG-178 (D402): normales por vértice (se calculan con la malla, en otro hilo en la partida; el hilo principal
## solo arma la ArrayMesh). Cada esquina promedia las caras que comparten ese punto y se inclinan parecido
## (menos de ~45°): el fondo con terrones y las paredes se ven lisos, sin facetas; la arista entre el fondo y
## una pared casi vertical sigue marcada.
static func vertex_normals(faces: PackedVector3Array) -> PackedVector3Array:
	var count := faces.size() - faces.size() % 3
	var face_normals := PackedVector3Array()
	face_normals.resize(count / 3)
	var sums := {}
	for i in range(0, count, 3):
		var cross := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		face_normals[i / 3] = cross.normalized()
		for k in 3:
			var key := Vector3i((faces[i + k] * 500.0).round())
			if not sums.has(key):
				sums[key] = []
			(sums[key] as Array).append(i / 3)
	var normals := PackedVector3Array()
	normals.resize(faces.size())
	for i in range(0, count, 3):
		var own := face_normals[i / 3]
		for k in 3:
			var total := Vector3.ZERO
			for f: int in sums[Vector3i((faces[i + k] * 500.0).round())]:
				var other := face_normals[f]
				if other.dot(own) > 0.7:
					total += other
			normals[i + k] = total.normalized() if total.length_squared() > 1e-8 else own
	return normals


## La malla de tierra de una superficie de `build`/`build_prepared` (null si no tiene caras). JUG-319: con índices (antes,
## cada triángulo llevaba sus tres vértices) y con versiones más simples para de lejos.
static func make_mesh(shape: Dictionary, material: Material) -> ArrayMesh:
	var faces: PackedVector3Array = shape.get("faces", PackedVector3Array())
	if faces.is_empty():
		return null
	var normals: PackedVector3Array = shape.get("normals", PackedVector3Array())
	if normals.size() != faces.size():
		normals = vertex_normals(faces)
	var colors: PackedColorArray = shape.get("colors", PackedColorArray())
	# JUG-179 (D404): la tierra removida va en UV.x; JUG-319: la hondura en UV.y, la orilla y el largo en UV2.
	var extras: PackedVector4Array = shape.get("extras", PackedVector4Array())
	var soils: PackedFloat32Array = shape.get("soil", PackedFloat32Array())
	var known := {}
	var indices := PackedInt32Array()
	indices.resize(faces.size())
	var vertex := PackedVector3Array()
	var normal := PackedVector3Array()
	var color := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in faces.size():
		var key := [Vector3i((faces[i] * 500.0).round()), Vector3i((normals[i] * 60.0).round())]
		var at: int = known.get(key, -1)
		if at < 0:
			at = vertex.size()
			known[key] = at
			vertex.append(faces[i])
			normal.append(normals[i])
			color.append(colors[i] if i < colors.size() else Color.WHITE)
			if i < extras.size():
				uv.append(Vector2(extras[i].x, extras[i].y))
				uv2.append(Vector2(extras[i].z, extras[i].w))
			else:
				uv.append(Vector2(soils[i] if i < soils.size() else 0.0, 0.0))
				uv2.append(Vector2.ZERO)
		indices[i] = at
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertex
	arrays[Mesh.ARRAY_NORMAL] = normal
	arrays[Mesh.ARRAY_COLOR] = color
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material)
	importer.generate_lods(40.0, 0.0, [])
	return importer.get_mesh()


## JUG-177 (D392): alto de la superficie en el centro de cada celda de SolidField (rejilla del mundo) que
## cubre la malla: {"ix": primera columna x, "iz": primera z, "nx", "nz", "heights": PackedFloat32Array (NAN
## sin malla), "top": el mayor (JUG-187)}. La superficie es un campo de alturas (un alto por punto): lo sólido es todo lo que queda
## debajo. Se arma con la malla (en otro hilo en la partida); el humo y la onda la leen por columnas en vez
## de rasterizar miles de triángulos.
static func height_grid(faces: PackedVector3Array) -> Dictionary:
	if faces.is_empty():
		return {}
	var cell := SolidField.CELL
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for v in faces:
		low = Vector2(minf(low.x, v.x), minf(low.y, v.z))
		high = Vector2(maxf(high.x, v.x), maxf(high.y, v.z))
	var ix0 := floori(low.x / cell)
	var iz0 := floori(low.y / cell)
	var nx := floori(high.x / cell) - ix0 + 1
	var nz := floori(high.y / cell) - iz0 + 1
	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	heights.fill(NAN)
	for i in range(0, faces.size() - 2, 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var x0 := maxi(ceili(minf(a.x, minf(b.x, c.x)) / cell - 0.5), ix0)
		var x1 := mini(floori(maxf(a.x, maxf(b.x, c.x)) / cell - 0.5), ix0 + nx - 1)
		var z0 := maxi(ceili(minf(a.z, minf(b.z, c.z)) / cell - 0.5), iz0)
		var z1 := mini(floori(maxf(a.z, maxf(b.z, c.z)) / cell - 0.5), iz0 + nz - 1)
		if x1 < x0 or z1 < z0:
			continue
		var det := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(det) < 1e-9:
			continue
		for iz in range(z0, z1 + 1):
			var pz := (iz + 0.5) * cell
			for ix in range(x0, x1 + 1):
				var px := (ix + 0.5) * cell
				var wa := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / det
				var wb := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / det
				var wc := 1.0 - wa - wb
				if wa < -1e-4 or wb < -1e-4 or wc < -1e-4:
					continue
				var h := wa * a.y + wb * b.y + wc * c.y
				var k := (iz - iz0) * nx + (ix - ix0)
				if is_nan(heights[k]) or h > heights[k]:
					heights[k] = h
	# JUG-187: el alto mayor, para que SolidField descarte rápido los trozos que quedan por encima.
	var top := -INF
	for h in heights:
		if not is_nan(h):
			top = maxf(top, h)
	return {"ix": ix0, "iz": iz0, "nx": nx, "nz": nz, "heights": heights, "top": top}


## Altura del suelo de tierra en `p` (en el plano) según las trincheras `trenches` (cavadas), sin ruido de
## dueño ni costuras: NAN si ninguna pone hueco ni parapeto allí.
static func height_at(map: MapData, trenches: Array[Trench], p: Vector2) -> float:
	var lines: Array[Line] = []
	for trench in trenches:
		if trench.is_dug():
			var line := _line(trench)
			if line.bounds.has_point(p):
				lines.append(line)
	if lines.is_empty():
		return NAN
	var result := _union(lines, [] as Array[Dictionary], p, _queries(lines, p))
	if int(result[1]) == Kind.NONE:
		return NAN
	return map.height_at(Vector3(p.x, 0, p.y)) + float(result[0])


# --- Datos ----------------------------------------------------------------------------------------------

static func _cached_line(trench: Trench, line_cache: Variant) -> Line:
	if not (line_cache is Dictionary):
		return _line(trench)
	var cache: Dictionary = line_cache
	var key := [trench.source_id if trench.source_id != 0 else trench.get_instance_id(), trench.revision, hash(trench.gone)]
	if not cache.has(key):
		cache[key] = _line(trench)
	return cache[key]


static func _rough_bounds(trench: Trench) -> Rect2:
	var box := Rect2(Vector2(trench.points[0].x, trench.points[0].z), Vector2.ZERO)
	for point in trench.points:
		box = box.expand(Vector2(point.x, point.z))
	return box.grow(trench.half_top() + Trench.BERM_WIDTH + OUTER_MARGIN + 0.1)


static func _line(trench: Trench) -> Line:
	var line := Line.new()
	line.trench = trench
	line.look = TrenchStyle.ROOFED if trench.roofed else TrenchStyle.shape(trench.style)
	var planked_left := PackedFloat32Array()
	var planked_right := PackedFloat32Array()
	for k in trench.section_count():
		planked_left.append(1.0 if trench.brace_left[k] > 0.0 else 0.0)
		planked_right.append(1.0 if trench.brace_right[k] > 0.0 else 0.0)
		line.braced = line.braced or trench.brace_left[k] > 0.0 or trench.brace_right[k] > 0.0
	line.half = trench.width * 0.5
	line.top = trench.half_top()
	line.foot = line.top + Trench.BERM_WIDTH
	line.seed = float(absi(trench.trench_id.hash()) % 1000) * 0.731
	var reach := line.foot + OUTER_MARGIN + 0.05
	var box := Rect2()
	for i in trench.segment_count():
		var a := Vector2(trench.points[i].x, trench.points[i].z)
		var b := Vector2(trench.points[i + 1].x, trench.points[i + 1].z)
		var length := a.distance_to(b)
		line.a.append(a)
		line.dirs.append((b - a) / maxf(length, 0.001))
		line.lengths.append(length)
		line.starts.append(trench.distances[i])
		var seg_box := Rect2(a, Vector2.ZERO).expand(b).grow(reach)
		line.boxes.append(seg_box)
		box = seg_box if i == 0 else box.merge(seg_box)
	line.bounds = box
	var count := maxi(2, ceili(trench.length / TABLE_STEP) + 1)
	for n in count:
		var s := minf(n * TABLE_STEP, trench.length)
		line.depth.append(TrenchService.depth_at(trench, s))
		line.fill_left.append(trench.sample(trench.fill_left, s))
		line.fill_right.append(trench.sample(trench.fill_right, s))
		line.dug.append(trench.sample(trench.dug, s))
		if line.braced:
			line.brace_left.append(trench.sample(planked_left, s))
			line.brace_right.append(trench.sample(planked_right, s))
	for index in TrenchChunk.count_of(trench):
		for cut: Dictionary in TrenchChunk.cuts_of(trench, index)["cut"]:
			line.cuts.append(cut)
	return line


## Hondura de la línea en `s`, y tierra caída contra la pared del lado `side`.
static func depth_on(line: Line, s: float) -> float:
	return _table(line.depth, s)


static func fill_on(line: Line, s: float, side: float) -> float:
	return _table(line.fill_left if side > 0.0 else line.fill_right, s)


## JUG-320: cuánto queda de tosca la pared del lado `side` en `s`: 1 tierra a la vista, 0 con tablas.
static func rough_on(line: Line, s: float, side: float) -> float:
	return 1.0 - _table(line.brace_left if side > 0.0 else line.brace_right, s) if line.braced else 1.0


## Medidas de `p` respecto de `line` (ver _query).
static func query(line: Line, p: Vector2) -> Array:
	return _query(line, p)


## Superficie en `p` (x, z): [altura sobre el suelo, Kind, tierra suelta, agua, tierra removida, orilla].
static func surface(lines: Array[Line], houses: Array[Dictionary], p: Vector2) -> Array:
	return _union(lines, houses, p, _queries(lines, p))


static func noise(p: Vector2, scale: float, channel: int) -> float:
	return _noise_at(p, scale, channel)


static func _table(values: PackedFloat32Array, s: float) -> float:
	var x := clampf(s / TABLE_STEP, 0.0, values.size() - 1.0)
	var k := mini(floori(x), values.size() - 2)
	return lerpf(values[k], values[k + 1], x - k)


## Columnas (m desde el eje, izquierda positiva).
static func _columns(line: Line) -> PackedFloat32Array:
	var h := line.half
	var top := line.top
	var batter := top - h
	var side: Array[float] = [h * 0.4, h * 0.65, h * 0.85, h, h + batter * 0.25, h + batter * 0.5, h + batter * 0.75, top,
		top + 0.08, top + 0.17, top + 0.36, top + 0.56, top + 0.8, top + 1.08, top + 1.35, line.foot, line.foot + OUTER_MARGIN]
	var out := PackedFloat32Array()
	for n in range(side.size() - 1, -1, -1):
		out.append(-side[n])
	out.append(0.0)
	for u in side:
		out.append(u)
	return out


## JUG-177 (D394): qué columnas siguen la pared de su lado: índice -> [lado, qué es (0 fondo, 1 pared, 2 tras
## el borde), parte]. Las del fondo van a una fracción del pie de la pared, las de la pared entre el pie y el
## borde de arriba, y dos más pasado el borde. Así la pared (que entra y sale con el ruido) siempre tiene sus
## vértices encima: con columnas fijas, una pared casi vertical que se corre se veía en dientes de sierra.
static func _wall_columns(line: Line) -> Dictionary:
	var parts: Array = [[0, 0.4], [0, 0.65], [0, 0.85], [1, 0.0], [1, 0.25], [1, 0.5], [1, 0.75], [1, 1.0], [2, 0.08], [2, 0.17]]
	var out := {}
	var per_side := 17
	for k in parts.size():
		out[per_side - 1 - k] = [-1.0, parts[k][0], parts[k][1]]
		out[per_side + 1 + k] = [1.0, parts[k][0], parts[k][1]]
	return out


## Columnas de la fila con centro `center`: las fijas, con las de la pared movidas a su pie y su borde (y
## corridas por la curva de una unión con otra trinchera, como en _profile).
static func _row_columns(lines: Array[Line], center: Vector2, left: Vector2, columns: PackedFloat32Array, walls: Dictionary) -> PackedFloat32Array:
	var line := lines[0]
	var out := columns.duplicate()
	var q := _query(line, center)
	var s: float = q[1]
	var depth := _table(line.depth, s)
	var share := clampf(depth / line.trench.depth, 0.0, 1.0)
	var sides := {}
	for side: float in [-1.0, 1.0]:
		var rim := _rim(line, s, side)
		var edge := _edge(line, s, side, share, rim)
		if lines.size() > 1:
			var at := center + left * side * rim
			var shrink := _join_shrink(lines, _queries(lines, at), at)
			shrink = minf(shrink, maxf(0.0, line.top + TrenchService.CUT_MARGIN - 0.06 - rim))
			edge += shrink
			rim += shrink
		sides[side] = [edge, rim]
	# JUG-178 (D401): cerca de las puntas la pared del final (curva) cruza la fila: cada columna va donde la
	# distancia del perfil llega a su valor (bisección), no a ese valor desde el eje (dientes en la esquina).
	var near_end := s < line.top + END_ZONE or line.trench.length - s < line.top + END_ZONE
	for index: int in walls:
		var spec: Array = walls[index]
		var side: float = spec[0]
		var edge: float = sides[side][0]
		var rim: float = sides[side][1]
		var u := 0.0
		match int(spec[1]):
			0:
				u = edge * float(spec[2])
			1:
				u = lerpf(edge, rim, float(spec[2]))
			_:
				u = rim + float(spec[2])
		if near_end:
			u = _u_at_distance(line, center, left * side, u)
		out[index] = u * side
	# Siempre en orden hacia afuera (la curva de una unión corre la pared más allá de las fijas).
	var middle := out.size() / 2
	for i in range(middle + 1, out.size()):
		out[i] = maxf(out[i], out[i - 1] + 0.02)
	for i in range(middle - 1, -1, -1):
		out[i] = minf(out[i], out[i + 1] - 0.02)
	return out


## Cuánto hay que alejarse de `center` en la dirección `toward` para que la distancia del perfil de `line`
## (con la pared del final) llegue a `target`. 0 si ya llega en el centro.
static func _u_at_distance(line: Line, center: Vector2, toward: Vector2, target: float) -> float:
	if float(_query(line, center)[0]) >= target:
		return 0.0
	var low := 0.0
	var high := line.foot + OUTER_MARGIN
	if float(_query(line, center + toward * high)[0]) < target:
		return target
	for i in 14:
		var middle := (low + high) * 0.5
		if float(_query(line, center + toward * middle)[0]) < target:
			low = middle
		else:
			high = middle
	return (low + high) * 0.5


## JUG-177 (D394): borde de arriba en `s` del lado `side` (m desde el eje): entra y sale a lo largo.
static func _rim(line: Line, s: float, side: float) -> float:
	var at := Vector2(s, side * 17.3 + line.seed)
	var rim := line.top + float(line.look["rim"]) * rough_on(line, s, side) * (0.55 * _noise_at(at, WOBBLE_SCALE, 1) + 0.45 * _noise_at(at, SHAPE_SCALE * 0.4, 14))
	return minf(rim, line.top + TrenchService.CUT_MARGIN - 0.08)


## Pie de la pared (borde del fondo) en `s` del lado `side`: entra hacia el fondo, más donde es más honda.
static func _edge(line: Line, s: float, side: float, share: float, rim: float) -> float:
	var at := Vector2(s, side * 17.3 + line.seed)
	var edge := line.half - float(line.look["edge"]) * rough_on(line, s, side) * (0.5 + 0.3 * _noise_at(at, WOBBLE_SCALE, 15) + 0.35 * _noise_at(at, SHAPE_SCALE * 0.45, 18)) * share
	return clampf(edge, line.half * 0.55, rim - 0.1)


## Tramos de tiras abiertas seguidas: (desde, hasta) a lo largo de la línea.
static func runs_of(trench: Trench) -> Array[Vector2]:
	return _runs(trench)


static func _runs(trench: Trench) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var start := -1
	var count := trench.section_count()
	for k in count + 1:
		var open := k < count and trench.is_section_open(k)
		if open and start < 0:
			start = k
		elif not open and start >= 0:
			out.append(Vector2(start * Trench.SECTION, minf(k * Trench.SECTION, trench.length)))
			start = -1
	return out


## Filas de un tramo abierto: [centro, izquierda, rasgo] (rasgo: índice del tramo recto, o JOINT + punto
## en el abanico de un codo). Se alarga más allá de cada punta hasta el pie del parapeto.
static func _rows(line: Line, s_a: float, s_b: float, dense: Array[Vector2] = []) -> Array:
	var rows: Array = []
	var ext := line.foot + OUTER_MARGIN
	var segments := line.a.size()
	var first := _segment_at(line, s_a)
	var last := _segment_at(line, s_b)
	var start_center := line.a[first] + line.dirs[first] * (s_a - line.starts[first])
	for t in _steps_along(-ext, 0.0, s_a, dense, line.look["row"]):
		if t < 0.0:
			rows.append([start_center + line.dirs[first] * t, _left(line.dirs[first]), first, s_a + t])
	for i in range(first, last + 1):
		var from := maxf(s_a, line.starts[i]) - line.starts[i]
		var to := minf(s_b, line.starts[i] + line.lengths[i]) - line.starts[i]
		var steps_here := _steps_along(from, to, line.starts[i], dense, line.look["row"])
		# JUG-319: en un codo suave, una sola fila en la bisectriz (la última de este tramo se quita y la pone el que sigue):
		# las filas no se cruzan por adentro de la curva.
		if i < last and _is_smooth(line, i + 1) and steps_here.size() > 1:
			steps_here.resize(steps_here.size() - 1)
			while steps_here.size() > 1 and to - steps_here[-1] < DENSE_ROW * 0.6:
				steps_here.resize(steps_here.size() - 1)
		if i > first and _is_smooth(line, i):
			rows.append([line.a[i], (_left(line.dirs[i - 1]) + _left(line.dirs[i])).normalized(), JOINT + i, line.starts[i]])
			steps_here.remove_at(0)
			while not steps_here.is_empty() and steps_here[0] < DENSE_ROW * 0.6:
				steps_here.remove_at(0)
		elif i > first:
			# Codo: abanico que gira de la izquierda del tramo anterior a la de este.
			var before := _left(line.dirs[i - 1])
			var after := _left(line.dirs[i])
			var angle := before.angle_to(after)
			var steps := maxi(1, ceili(absf(angle) / FAN_STEP))
			for m in range(1, steps):
				rows.append([line.a[i], before.rotated(angle * m / steps), JOINT + i, line.starts[i]])
		for t in steps_here:
			rows.append([line.a[i] + line.dirs[i] * t, _row_left(line, i, t), i, line.starts[i] + t])
	var end_center := line.a[last] + line.dirs[last] * (s_b - line.starts[last])
	for t in _steps_along(0.0, ext, s_b, dense, line.look["row"]):
		if t > 0.0:
			rows.append([end_center + line.dirs[last] * t, _left(line.dirs[last]), last, s_b + t])
	if segments == 0:
		return []
	return rows


## JUG-177 (D397): pasos de `from` a `to` (m en el tramo que empieza en `offset` a lo largo de la línea): cada
## `row` m, y cada DENSE_ROW m dentro de `dense` (tramos a lo largo), donde hay paredes de través.
## JUG-319: siempre en los mismos puntos de la línea (múltiplos del paso contados desde su principio): al cambiar un tramo, las
## filas de los demás trozos no se corren.
static func _steps_along(from: float, to: float, offset: float, dense: Array[Vector2], row: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([from])
	var t := from
	while t < to - 0.0001:
		var s := offset + t
		var next := (floorf(s / row + 0.001) + 1.0) * row
		for span in dense:
			if s >= span.x - 0.0001 and s < span.y:
				next = minf(next, (floorf(s / DENSE_ROW + 0.001) + 1.0) * DENSE_ROW)
				break
			if s < span.x and next > span.x:
				next = maxf(ceilf(span.x / DENSE_ROW) * DENSE_ROW, s + DENSE_ROW * 0.5)
		t = minf(next - offset, to)
		if to - t < DENSE_ROW * 0.5:
			t = to
		out.append(t)
	return out


## JUG-177 (D397): tramos (a lo largo de la primera línea) con paredes de través, que piden filas finas: las
## puntas de cada tramo abierto (pared del final) y donde llega otra trinchera (sus paredes y la esquina curva
## de la unión). Sin esto, esas paredes caían entre dos filas: lajas inclinadas y astillas.
static func _dense_spans(lines: Array[Line], runs: Array) -> Array[Vector2]:
	var own := lines[0]
	var spans: Array[Vector2] = []
	var end_in := own.top + TrenchService.CUT_MARGIN + 0.25
	# JUG-178: hasta pasado el pie de la pared del final (top − pie, que entra y sale), no solo 0,35 m.
	var end_out := own.top + 0.2
	for run: Vector2 in runs:
		spans.append(Vector2(run.x - end_in, run.x + end_out))
		spans.append(Vector2(run.y - end_out, run.y + end_in))
	if lines.size() > 1:
		var total := own.trench.length
		var step := 0.2
		var inside := false
		var start := 0.0
		var s := -own.top
		while s <= total + own.top:
			var p := _point_on(own, clampf(s, 0.0, total))
			var near := false
			for n in range(1, lines.size()):
				var other := lines[n]
				if not other.bounds.grow(own.top + 1.0).has_point(p):
					continue
				var q := _query(other, p)
				if float(q[0]) < other.top + own.top + FILLET * 0.5:
					near = true
					break
			if near and not inside:
				inside = true
				start = s - 0.3
			elif not near and inside:
				inside = false
				spans.append(Vector2(start, s + 0.3))
			s += step
		if inside:
			spans.append(Vector2(start, s + 0.3))
	spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var merged: Array[Vector2] = []
	for span in spans:
		if not merged.is_empty() and span.x <= merged[-1].y:
			merged[-1] = Vector2(merged[-1].x, maxf(merged[-1].y, span.y))
		else:
			merged.append(span)
	return merged


## JUG-319: hacia dónde va la fila a `t` m del principio del tramo `i`: junto a un codo suave gira de a poco hasta la
## bisectriz, así las filas de una curva se abren como un abanico y no se cruzan por adentro.
static func _row_left(line: Line, i: int, t: float) -> Vector2:
	var left := _left(line.dirs[i])
	var reach := minf(line.lengths[i] * 0.5, 1.2)
	if t < reach and _is_smooth(line, i):
		return (_left(line.dirs[i - 1]) + left).normalized().lerp(left, t / reach).normalized()
	if line.lengths[i] - t < reach and _is_smooth(line, i + 1):
		return (_left(line.dirs[i + 1]) + left).normalized().lerp(left, (line.lengths[i] - t) / reach).normalized()
	return left


## ¿Es suave el codo del punto `i` (menos de SMOOTH_TURN)?
static func _is_smooth(line: Line, i: int) -> bool:
	return i > 0 and i < line.a.size() and absf(line.dirs[i - 1].angle_to(line.dirs[i])) < SMOOTH_TURN


## JUG-319: rasgos (tramos y codos) que puede cubrir la franja entre dos filas: los suyos y, siguiendo la curva por codos
## suaves, los de al lado hasta SMOOTH_REACH m.
static func _accepted(line: Line, f0: int, f1: int) -> Array[int]:
	var out: Array[int] = [f0, f1]
	if f0 != f1 and f0 < JOINT and f1 < JOINT:
		out.append(JOINT + maxi(f0, f1))
	var low := (f0 - JOINT if f0 >= JOINT else f0)
	var high := (f1 - JOINT if f1 >= JOINT else f1)
	if f1 >= JOINT and _is_smooth(line, high):
		high -= 1
	# El tramo entero entre dos codos seguidos (uno corto no tiene filas propias).
	for between in range(low, high + 1):
		out.append(between)
	var far := 0.0
	var k := low
	while k > 0 and _is_smooth(line, k) and far < SMOOTH_REACH:
		out.append(JOINT + k)
		out.append(k - 1)
		k -= 1
		far += line.lengths[k]
	far = 0.0
	k = high + 1
	while k < line.a.size() and _is_smooth(line, k) and far < SMOOTH_REACH:
		out.append(JOINT + k)
		out.append(k)
		far += line.lengths[k]
		k += 1
	return out


static func _point_on(line: Line, s: float) -> Vector2:
	var i := _segment_at(line, s)
	return line.a[i] + line.dirs[i] * (s - line.starts[i])


static func _segment_at(line: Line, s: float) -> int:
	for i in line.a.size():
		if s <= line.starts[i] + line.lengths[i] + 0.0001:
			return i
	return line.a.size() - 1


static func _left(dir: Vector2) -> Vector2:
	return Vector2(dir.y, -dir.x)


# --- Perfil ---------------------------------------------------------------------------------------------

## Distancia efectiva de `p` al eje de `line` y dónde: [d, s, lado (1: izquierda), rasgo, distancia de
## verdad]. d INF si está lejos.
static func _query(line: Line, p: Vector2) -> Array:
	var best := INF
	var best_i := -1
	var best_t := 0.0
	var best_tc := 0.0
	for i in line.a.size():
		if not line.boxes[i].has_point(p):
			continue
		var rel := p - line.a[i]
		var t := rel.dot(line.dirs[i])
		var tc := clampf(t, 0.0, line.lengths[i])
		var distance := p.distance_to(line.a[i] + line.dirs[i] * tc)
		# JUG-319: en el borde justo de un codo (la fila donde empieza o termina un tramo) gana el tramo, no el codo: con
		# tramos cortos se perdían pedazos de la superficie.
		if t >= -EDGE_SLACK and t <= line.lengths[i] + EDGE_SLACK:
			distance -= EDGE_SLACK * 0.1
		if distance < best:
			best = distance
			best_i = i
			best_t = t
			best_tc = tc
	if best_i < 0:
		return [INF, 0.0, 1.0, -1, INF]
	var last := line.a.size() - 1
	var u := (p - line.a[best_i]).dot(_left(line.dirs[best_i]))
	var feature := best_i
	var s_ext := line.starts[best_i] + best_tc
	var lateral := best
	if best_t < 0.0 and best_i == 0:
		s_ext = best_t
		lateral = absf(u)
	elif best_t > line.lengths[best_i] and best_i == last:
		s_ext = line.starts[best_i] + best_t
		lateral = absf(u)
	elif best_t < -EDGE_SLACK:
		feature = JOINT + best_i
	elif best_t > line.lengths[best_i] + EDGE_SLACK:
		feature = JOINT + best_i + 1
	var total := line.trench.length
	# JUG-178 (D401): la pared del final, a pala: entra y sale a lo ancho (END_WOBBLE, sin pasar del recorte)
	# y se junta con las de los lados en una esquina redondeada (máximo suave), no en ángulo recto.
	var wobble := 0.0 if line.trench.roofed else END_WOBBLE
	var to_start := line.top - s_ext + wobble * _noise_at(Vector2(u, line.seed + 3.1), WOBBLE_SCALE * 0.6, 16)
	var to_end := line.top - (total - s_ext) + wobble * _noise_at(Vector2(u, line.seed + 9.7), WOBBLE_SCALE * 0.6, 16)
	var d := _smooth_max(lateral, maxf(to_start, to_end), END_ROUND if wobble > 0.0 else 0.08)
	return [d, clampf(s_ext, 0.0, total), 1.0 if u >= 0.0 else -1.0, feature, best]


## Máximo suave (polinómico): igual al máximo lejos de la esquina, redondeado a menos de `k` m.
static func _smooth_max(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return maxf(a, b) + h * h * k * 0.25


static func _noise_at(p: Vector2, scale: float, channel: int) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.seed = 1176
		_noise.frequency = 1.0
	return _noise.get_noise_2d(p.x / scale + channel * 61.7, p.y / scale - channel * 37.3)


## Perfil de `line` en `p` (medido `q`): [altura sobre el suelo, Kind, tierra suelta 0–1, agua 0–1].
## `shrink` (m): cuánto se agranda el hueco en una unión con otra trinchera (esquina curva, JUG-177).
## `sunk` (m): cuánto más baja el fondo aquí por la entrada de un refugio hondo (JUG-321, _sunk).
## Agua: 0 seco, WET_MUD barro mojado del fondo, 1 charco (va en el alfa del color; ver trench_earth.gdshader).
static func _profile(line: Line, q: Array, p: Vector2, houses: Array[Dictionary], shrink: float = 0.0, sunk: float = 0.0) -> Array:
	var d: float = q[0]
	if d >= line.foot:
		return NOTHING
	var s: float = q[1]
	var depth := _table(line.depth, s)
	if depth <= 0.001:
		return NOTHING
	var look := line.look
	var fl := _table(line.fill_left, s)
	var fr := _table(line.fill_right, s)
	var fill_side := fl if float(q[2]) > 0.0 else fr
	var share := clampf(depth / line.trench.depth, 0.0, 1.0)
	# JUG-177 (D394): a pala, sin líneas rectas: el borde de arriba entra y sale (hasta CUT_MARGIN fuera,
	# dentro del recorte del terreno), el pie de la pared entra hacia el fondo y la pared cambia de panza.
	var side := float(q[2])
	var rim := _rim(line, s, side)
	if shrink > 0.0:
		# JUG-177 (D395): en las uniones el hueco se agranda (esquina redondeada) hasta el borde de arriba
		# inclusive; más allá vuelve de a poco al parapeto. Sin pasar del recorte del terreno.
		shrink = minf(shrink, maxf(0.0, line.top + TrenchService.CUT_MARGIN - 0.06 - rim))
		d -= shrink * (1.0 - smoothstep(rim + shrink, rim + shrink + 0.5, d))
	var edge := _edge(line, s, side, share, rim)
	var along := Vector2(s, side * 17.3 + line.seed)
	# Tierra caída al pie de la pared: el fondo sube junto a ella (sin arista recta entre fondo y pared).
	var rough := rough_on(line, s, side)
	var foot_debris: float = float(look["debris"]) * rough
	var debris := foot_debris * share * (0.25 + 0.75 * (0.5 + 0.5 * _noise_at(along, SHAPE_SCALE * 0.6, 13)))
	if d <= edge:
		var fill := lerpf((fl + fr) * 0.3, fill_side, d / edge)
		var at_foot := debris * smoothstep(edge - float(look["debris_width"]), edge, d)
		var full_bump: float = look["floor_bump"]
		var bump := full_bump * maxf(0.0, _noise_at(p, CLOD_SCALE, 2)) * clampf(depth / 0.3, 0.0, 1.0)
		# Charcos en las partes bajas del fondo, lejos de la tierra caída.
		# JUG-319: alargados, por el medio del fondo.
		var puddle := smoothstep(-0.12, 0.12, _noise_at(Vector2(s, line.seed), PUDDLE_LENGTH, 11) + 0.25 * _noise_at(p, 0.5, 17) + (float(look["puddle"]) - 1.0) * 0.4) \
			* (1.0 - smoothstep(0.35, 0.8, d / edge)) * clampf(depth / 0.6, 0.0, 1.0) \
			* (1.0 - clampf(fill / LOOSE_FULL + at_foot / FOOT_DEBRIS, 0.0, 1.0))
		var height := -depth - sunk + fill + at_foot + bump * (1.0 - puddle) - PUDDLE_DIP * puddle
		var loose := clampf(maxf(fill / LOOSE_FULL, maxf(bump / FLOOR_BUMP * 0.5, at_foot / FOOT_DEBRIS * 0.8)), 0.0, 1.0)
		# JUG-179 (D404): lo que levantó una explosión (tierra caída) es tierra removida, como la del cráter.
		var soil := smoothstep(SOIL_FROM, SOIL_FULL, fill)
		return [minf(0.0, height), Kind.FLOOR, loose, lerpf(WET_MUD, 1.0, puddle) * (1.0 - soil), soil, 0.0]
	# JUG-319: el labio: terrones sueltos a pala, borde redondeado con la excavadora.
	var lip := (float(look["lip"]) - float(look["round"])) * share
	if d < rim:
		var floor_edge := minf(0.0, -depth - sunk + fill_side + debris)
		var t := clampf((d - edge) / maxf(rim - edge, 0.01), 0.0, 1.0)
		var shape := pow(t, 1.0 + float(look["wall_power"]) * rough * _noise_at(along, WOBBLE_SCALE * 0.7, 3))
		var bulge := float(look["wall_bump"]) * rough * _noise_at(p, SHAPE_SCALE * 0.5, 4) * sin(PI * t) * share
		# JUG-179 (D404): la pared, seca (el barro oscuro, solo en el fondo); su parte baja tapada por la tierra
		# caída, tierra removida.
		var soil := smoothstep(SOIL_FROM, SOIL_FULL, fill_side) * (1.0 - smoothstep(0.2, 0.6, shape))
		return [minf(maxf(lip, 0.0), floor_edge * (1.0 - shape) + lip * shape + bulge), Kind.WALL, clampf(fill_side / LOOSE_FULL, 0.0, 1.0), 0.0, soil, 0.0]
	# JUG-320: la tierra de encima de un refugio la pone TrenchShelter.
	if line.trench.roofed:
		return NOTHING
	if not houses.is_empty() and MapTerrain.in_cutout(houses, Vector3(p.x, 0, p.y)):
		return NOTHING
	var dug := maxf(_table(line.dug, s), 0.01)
	# JUG-319: el montón está entero desde que la rampa baja un poco: rodea también la entrada.
	var factor := minf(share * 2.2, 1.0) * (1.0 - clampf(fill_side / dug, 0.0, 1.0))
	var full := line.trench.berm_height()
	# La excavadora echa casi todo del lado izquierdo.
	var spoil := 1.0 if line.trench.style == TrenchStyle.Kind.HAND or side > 0.0 else 0.55
	var shoulder: float = look["shoulder"]
	var height := full * factor * spoil * (1.0 + float(look["berm_vary"]) * _noise_at(p, SHAPE_SCALE, 5))
	var foot := line.top + Trench.BERM_WIDTH * (1.0 - float(look["foot_vary"]) * (0.5 + 0.5 * _noise_at(p, SHAPE_SCALE, 6)))
	var crest := clampf(line.top + float(look["crest"]) * (1.0 + float(look["crest_vary"]) * _noise_at(p, SHAPE_SCALE, 7)), rim + shoulder + 0.05, foot - 0.2)
	if d >= foot:
		return NOTHING
	var rise := smoothstep(rim + shoulder, crest, d) if d < crest else 1.0 - smoothstep(crest, foot, d)
	var clods := float(look["clump"]) * maxf(0.0, _noise_at(p, CLOD_SCALE, 8)) * factor * minf(1.0, rise * 2.0)
	# Junto al borde, un labio de tierra suelta (sin él el terreno asomaba en la arista); con hombro, tierra pisada a ras.
	var base := height * rise
	if d < crest:
		var near := lip if shoulder <= 0.0 else lerpf(lip, SHOULDER_LIFT * share, smoothstep(rim, rim + 0.16, d))
		base = lerpf(near, height, rise)
	var value := minf(base + clods, full * BERM_CAP)
	if value <= 0.004 and d > rim + 0.16:
		return NOTHING
	# JUG-319: la orilla del montón se deshace en terrones sobre el pasto (el sombreador la recorta), nunca sobre el recorte.
	var fade := (1.0 - clampf(value / 0.07, 0.0, 1.0)) * smoothstep(line.top + TrenchService.CUT_MARGIN + TrenchChunk.BEND_SLACK, line.top + TrenchService.CUT_MARGIN + TrenchChunk.BEND_SLACK + 0.15, d)
	return [value, Kind.BERM, clampf(0.4 + 0.6 * rise + clods / CLUMP * 0.3, 0.0, 1.0), 0.0, 0.0, fade]


## Medidas de `p` respecto de cada línea (null si cae fuera de su caja).
static func _queries(lines: Array[Line], p: Vector2) -> Array:
	var out: Array = []
	for line in lines:
		out.append(_query(line, p) if line.bounds.has_point(p) else null)
	return out


## Índice de la línea dueña de `p` (la de borde más cercano entre las que tienen allí hueco cavado o su
## parapeto), o -1. Sin ruido: barato y el mismo en todas las mallas.
static func _owner(lines: Array[Line], queries: Array, favor_first: float = 0.0) -> int:
	var best := -1
	var best_score := INF
	for n in lines.size():
		var q = queries[n]
		if q == null:
			continue
		var line := lines[n]
		var d: float = q[0]
		if d >= line.foot or _table(line.depth, float(q[1])) <= 0.001:
			continue
		var score := d - line.top - (favor_first if n == 0 else 0.0)
		if score < best_score:
			best_score = score
			best = n
	return best


## Unión de los perfiles en `p`: [altura sobre el suelo, Kind, tierra suelta, agua]. Manda el hueco más
## hondo; sin hueco, el parapeto más alto. JUG-177 (D395): donde dos trincheras se juntan (T, cruce), el hueco
## se agranda con una curva (mínimo suave de las distancias a sus bordes, radio que cambia con el ruido):
## esquinas redondeadas y desparejas en vez de aristas rectas. La misma cuenta en todas las mallas.
static func _union(lines: Array[Line], houses: Array[Dictionary], p: Vector2, queries: Array) -> Array:
	var shrink := _join_shrink(lines, queries, p)
	var sunk := _sunk(lines, p)
	var hole := INF
	var hole_kind := Kind.NONE
	var hole_loose := 0.0
	var hole_wet := 0.0
	var hole_soil := 0.0
	var berm := 0.0
	var berm_loose := 0.0
	var berm_fade := 0.0
	for n in lines.size():
		var q = queries[n]
		if q == null or float(q[0]) >= lines[n].foot:
			continue
		var profile := _profile(lines[n], q, p, houses, shrink, sunk)
		var kind: int = profile[1]
		if kind == Kind.NONE:
			continue
		var value: float = profile[0]
		if kind == Kind.BERM:
			if value > berm or berm == 0.0:
				berm = value
				berm_loose = profile[2]
				berm_fade = profile[5]
		elif value < hole:
			hole = value
			hole_kind = kind
			hole_loose = profile[2]
			hole_wet = profile[3]
			hole_soil = profile[4]
	if hole_kind != Kind.NONE:
		return [hole, hole_kind, hole_loose, hole_wet, hole_soil, 0.0]
	if berm != 0.0:
		return [berm, Kind.BERM, berm_loose, 0.0, 0.0, berm_fade]
	return NOTHING


## JUG-321 (D635): cuánto más baja el fondo en `p` (m) por los refugios hondos (Trench.sink): desde el eje de la trinchera hasta la
## puerta es una bajada de tierra pisada, sin cantos a los costados (llega a lo hondo SINK_CLEAR m antes del frente: el que entra
## ya bajó cuando la cabeza llega al techo); adentro, entero.
static func _sunk(lines: Array[Line], p: Vector2) -> float:
	var out := 0.0
	for line in lines:
		if line.trench.sink <= 0.0 or not line.bounds.has_point(p):
			continue
		var rel := p - line.a[0]
		var t := rel.dot(line.dirs[0])
		if t <= -SINK_START:
			continue
		var front := maxf(line.trench.front, 0.1)
		var share := clampf((t + SINK_START) / maxf(front - SINK_CLEAR + SINK_START, 0.3), 0.0, 1.0)
		if t < front:
			share *= 1.0 - smoothstep(0.65, line.half + 0.95, absf(rel.dot(_left(line.dirs[0]))))
		out = maxf(out, line.trench.sink * share * clampf(_table(line.depth, front + 0.5) / line.trench.depth, 0.0, 1.0))
	return out


## JUG-177: cuánto se agranda el hueco en `p` por la unión de las dos trincheras de borde más cercano.
static func _join_shrink(lines: Array[Line], queries: Array, p: Vector2) -> float:
	if lines.size() < 2:
		return 0.0
	var first := INF
	var second := INF
	var rough := 1.0
	for n in lines.size():
		var q = queries[n]
		if q == null:
			continue
		var line := lines[n]
		if float(q[0]) >= line.foot or _table(line.depth, float(q[1])) <= 0.001:
			continue
		var score := float(q[0]) - line.top
		# JUG-320: la boca de un refugio no se redondea: la cierra su frente de tablas.
		if line.trench.roofed and score < FILLET:
			return 0.0
		# JUG-320: ni la esquina con tablas.
		if line.braced and score < FILLET:
			rough = minf(rough, rough_on(line, float(q[1]), float(q[2])))
		if score < first:
			second = first
			first = score
		elif score < second:
			second = score
	if second == INF:
		return 0.0
	var k := FILLET * (1.0 + FILLET_VARIATION * _noise_at(p, WOBBLE_SCALE, 12))
	var h := maxf(k - (second - first), 0.0) / k
	return h * h * k * 0.25 * rough


## Vértice en `p`: [posición, color, de esta trinchera (o de ninguna), con hueco o parapeto, p, rasgo de esta
## trinchera más cercano, tierra removida, hondura bajo el suelo de antes, orilla que se deshace, distancia a lo largo].
static func _vertex(map: MapData, lines: Array[Line], houses: Array[Dictionary], p: Vector2) -> Array:
	var ground := map.height_at(Vector3(p.x, 0, p.y))
	var queries := _queries(lines, p)
	var result := _union(lines, houses, p, queries)
	var kind: int = result[1]
	var feature: int = queries[0][3] if queries[0] != null else -1
	# JUG-177: cada malla entra OVERLAP m en la zona de la vecina (misma superficie y color): las dos se pisan
	# en vez de cortarse en la misma línea, que sobre una pared casi vertical dejaba dientes y rendijas.
	var owner := _owner(lines, queries, OVERLAP)
	var mine := owner <= 0
	if kind == Kind.NONE:
		var inside := false
		for n in lines.size():
			var line := lines[n]
			if queries[n] != null and float(queries[n][4]) < (line.top + TrenchService.CUT_MARGIN + TrenchChunk.BEND_SLACK) * 1.5 \
					and MapTerrain.in_cutout(line.cuts, Vector3(p.x, 0, p.y)):
				inside = true
				break
		result = ON_CUT
		if not inside:
			return [Vector3(p.x, ground - SEAM_DROP, p.y), DRY_BERM, mine, false, p, feature, 0.0, 0.0, 1.0, 0.0]
	return [Vector3(p.x, ground + float(result[0]), p.y), _color(kind, float(result[2]), p, float(result[3])), mine, true, p, feature,
		float(result[4]), -float(result[0]) - (float(result[6]) if result.size() > 6 else 0.0), float(result[5]), float(queries[0][1]) if queries[0] != null else 0.0]


## ¿Queda `p` en las filas de rasgos `accepted` de la primera línea (y no es de otra trinchera)? Sin perfiles.
static func _keeps_at(lines: Array[Line], p: Vector2, accepted: Array[int]) -> bool:
	var queries := _queries(lines, p)
	if _owner(lines, queries, OVERLAP) > 0:
		return false
	return queries[0] != null and accepted.has(int(queries[0][3]))


static func _keeps(vertex: Array, accepted: Array[int]) -> bool:
	return bool(vertex[2]) and accepted.has(int(vertex[5]))


## Triángulo recortado a lo que es de estas filas: de esta trinchera (no de otra) y del tramo o codo de las
## filas. En cada arista entre un vértice que queda y uno que no, se busca el límite (CLIP_STEPS pasos) y se
## corta allí: las mallas vecinas (otra trinchera, o las filas del otro lado de un codo) acaban en la misma
## línea. Sin esto, un triángulo se tendía de través sobre la pared de otra trinchera (aletas en los cruces)
## o las filas de un codo se pisaban (grietas en el fondo).
static func _clipped(faces: PackedVector3Array, colors: PackedColorArray, extras: PackedVector4Array, map: MapData, lines: Array[Line], houses: Array[Dictionary],
		corners: Array, accepted: Array[int]) -> void:
	var kept: Array[bool] = []
	var count := 0
	for vertex: Array in corners:
		kept.append(_keeps(vertex, accepted))
		count += 1 if kept[-1] else 0
	if count == 0:
		return
	if count == 3:
		_triangle(faces, colors, extras, corners[0], corners[1], corners[2])
		return
	var polygon: Array = []
	for n in 3:
		var a: Array = corners[n]
		var b: Array = corners[(n + 1) % 3]
		if kept[n]:
			polygon.append(a)
		if kept[n] != kept[(n + 1) % 3]:
			var inside: Vector2 = a[4] if kept[n] else b[4]
			var outside: Vector2 = b[4] if kept[n] else a[4]
			var lo := 0.0
			var hi := 1.0
			for step in CLIP_STEPS:
				var middle := (lo + hi) * 0.5
				if _keeps_at(lines, inside.lerp(outside, middle), accepted):
					lo = middle
				else:
					hi = middle
			# Apenas pasado el límite: las dos mallas se pisan menos de un milímetro en vez de dejar una rendija.
			var edge := _vertex(map, lines, houses, inside.lerp(outside, hi))
			edge[3] = true
			polygon.append(edge)
	for n in range(1, polygon.size() - 1):
		_triangle(faces, colors, extras, polygon[0], polygon[n], polygon[n + 1])


## Tono por vértice; en el alfa, el agua (0 seco, WET_MUD barro mojado, 1 charco).
static func _color(kind: int, loose: float, p: Vector2, wet: float = 0.0) -> Color:
	var mottle := 0.5 + 0.5 * _noise_at(p, MOTTLE_SCALE, 9)
	var clod := maxf(0.0, _noise_at(p, CLOD_SCALE, 10))
	var tone := BERM_SHADE
	match kind:
		Kind.FLOOR:
			tone = WET_SHADE.lerp(FLOOR_SHADE, mottle).lerp(LOOSE_SHADE, loose * 0.6)
		Kind.WALL:
			tone = WALL_DARK.lerp(WALL_SHADE, mottle).lerp(LOOSE_SHADE, loose * 0.5)
		Kind.BERM:
			tone = BERM_SHADE.lerp(LOOSE_SHADE, loose * mottle).lerp(CLOD_SHADE, clod * 0.7)
	tone.a = clampf(wet, 0.0, 1.0)
	return tone


## Triángulo si tiene algún vértice de esta trinchera (no de otra) y alguno con hueco o parapeto; mirando hacia arriba ((b − a) ×
## (c − a) hacia abajo en Godot, como los parches de MapTerrain: el horneado de navegación solo pisa esas).
static func _triangle(faces: PackedVector3Array, colors: PackedColorArray, extras: PackedVector4Array, a: Array, b: Array, c: Array) -> void:
	if not (bool(a[2]) or bool(b[2]) or bool(c[2])):
		return
	if not (bool(a[3]) or bool(b[3]) or bool(c[3])):
		return
	var pa: Vector3 = a[0]
	var pb: Vector3 = b[0]
	var pc: Vector3 = c[0]
	var cross := (pb - pa).cross(pc - pa)
	if cross.length_squared() < 1e-10:
		return
	var order: Array = [a, c, b] if cross.y > 0.0 else [a, b, c]
	for vertex: Array in order:
		faces.append(vertex[0])
		colors.append(vertex[1])
		extras.append(Vector4(vertex[6], vertex[7], vertex[8], vertex[9]))

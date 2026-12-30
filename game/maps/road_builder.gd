class_name RoadBuilder
extends RefCounted

## JUG-145/146/147 (WB-6, D339/D340/D341): malla y colisión de un camino sobre el terreno.
## - La curva se muestrea cada FINE m. La malla va en tramos de SEGMENT_M m: cada tramo tiene su malla,
##   su colisión y su material (grietas de hasta MAX_DAMAGE impactos por tramo, no por camino).
##   Los tramos sin daños usan una rejilla de CELL m; los que tienen daños, de FINE m (placas y bordes
##   del hueco más finos). En el borde entre un tramo fino y uno grueso, los vértices de más del fino
##   se alinean con los del grueso (sin rendijas).
## - Curvas cerradas: los costados siguen la dirección media de medio ancho de camino, el lado de
##   adentro no pasa del centro de la curva (MAX_CURVE del radio) y una fila nunca retrocede: no se pliega.
## - Asfalto: carpeta ASPHALT_THICKNESS m por encima del suelo, con un bisel en los bordes y en las
##   puntas. Tierra: DIRT_THICKNESS m, sin bisel (el shader deshilacha el borde).
## - Cruces (`others`: caminos con más prioridad): las celdas que quedan enteras debajo del otro camino se
##   sacan, sin pared, y los vértices que quedan debajo se hunden JOIN_SINK para que el otro se vea encima.
## - Daños, Vector4 (x, z, radio, tipo):
##   - KIND_HOLE (cráter): saca las celdas del hueco, con la forma irregular del cráter y borde mellado;
##     en el asfalto, pared de SLAB_DEPTH m en el corte y placas rotas alrededor.
##   - KIND_SCAR (granada, explosión en el aire cerca): no rompe; un bache de SCAR_DEPTH m.
## - JUG-163: tramos de puente (Road.bridges): la carpeta va recta de estribo a estribo (la altura del
##   terreno en el nodo de cada punta), sin banquina ni pasto; `bridge_mesh` arma losa, barandas y pilas.
## COLOR de cada vértice: r = 1 arriba, 0 en paredes y biseles; g = de 0 (arriba) a 1 (abajo) en las
## paredes; b = posición a lo ancho (0 a 1). UV en metros: (a lo ancho, a lo largo).

const FINE: float = 0.25
const CELL: float = 0.5
const SEGMENT_M: float = 24.0
## Plantas guardadas (la curva y la rejilla en planta no cambian con los daños: un cráter no las rehace).
const LAYOUT_CACHE: int = 24
const ASPHALT_THICKNESS: float = 0.08
const DIRT_THICKNESS: float = 0.025
const SLAB_DEPTH: float = 0.16
const BEVEL_OUT: float = 0.14
## Fracción del radio del cráter que se lleva la carpeta.
const HOLE_FACTOR: float = 0.92
const HOLE_JAG: float = 0.22
## Anillo de placas rotas alrededor del hueco (en radios del cráter) y cuánto se mueven.
const PLATE_RING: float = 0.9
const PLATE_LIFT: float = 0.07
## Bache de una explosión que no rompe la carpeta: hondo en el centro, hasta SCAR_CORE radios.
const SCAR_DEPTH: float = 0.025
const SCAR_CORE: float = 0.6
## Cruces: cuánto se hunde el camino de menos prioridad debajo del otro.
const JOIN_SINK_ASPHALT: float = 0.03
const JOIN_SINK_DIRT: float = 0.012
## Cruces: franja a cada lado del borde del otro camino donde este queda apenas encima (tapa el bisel).
const JOIN_COVER: float = 0.35
const JOIN_LIFT: float = 0.004
## El lado de adentro de una curva llega como mucho a esta parte del radio de la curva.
const MAX_CURVE: float = 0.9
## Desde esta curvatura por medio ancho se revisan las celdas dadas vuelta (más abajo no pasa).
const FOLD_RISK: float = 0.3
## JUG-148 (D342): borde del camino irregular (JUG-149: también la tierra): mordidas hacia adentro de hasta EDGE_BITE m que cambian a
## lo largo (dos escalas de ruido). Banquina: ripio y tierra que se mezcla con el pasto, SHOULDER_LIFT m
## sobre el terreno, con un ancho que cambia entre SHOULDER_MIN y SHOULDER_MIN + SHOULDER_SPREAD veces el
## del camino; empieza SHOULDER_UNDER m debajo del bisel.
const EDGE_BITE: float = 0.28
const EDGE_BAND: float = 0.7
const SHOULDER_LIFT: float = 0.012
const SHOULDER_MIN: float = 0.6
const SHOULDER_SPREAD: float = 0.8
const SHOULDER_UNDER: float = 0.06
## JUG-149: relieve de la banquina (lomo de tierra junto al borde y bultos, m), columnas a lo ancho
## (fracción del ancho), matas de pasto y piedras por metro y por lado, y tamaño de las piedras (m).
const SHOULDER_LIP: float = 0.025
const SHOULDER_LUMP: float = 0.03
const SHOULDER_COLUMNS: PackedFloat32Array = [0.0, 0.22, 0.55, 1.0]
const GRASS_PER_M: float = 6.0
const STONES_PER_M: float = 2.0
const STONE_MIN: float = 0.06
const STONE_MAX: float = 0.26
const SCATTER_STRIDE: int = 16
## JUG-163: puentes: canto de la losa debajo de la carpeta, baranda (alto y ancho), pilas (cada cuánto,
## espesor a lo largo, cuánto más angostas que el camino) y altura libre mínima para poner una pila.
const DECK_DEPTH: float = 0.9
const PARAPET_HEIGHT: float = 0.9
const PARAPET_WIDTH: float = 0.3
const PIER_SPACING: float = 14.0
const PIER_THICKNESS: float = 0.9
const PIER_INSET: float = 0.8
const PIER_MIN_GAP: float = 1.2
const BRIDGE_STEP: float = 0.5
const KIND_SCAR: float = 0.0
const KIND_HOLE: float = 1.0

static var _layouts: Dictionary = {}
## JUG-191: `build` también corre en otro hilo (tramos rotos en la partida).
static var _layouts_lock: Mutex = Mutex.new()

class Segment:
	extends RefCounted
	var mesh: ArrayMesh
	var faces := PackedVector3Array()
	var removed_cells: int = 0
	var cells: int = 0
	## Círculo que lo contiene (para elegir los daños y cruces de su material).
	var center := Vector2.ZERO
	var radius: float = 0.0
	var fine: bool = false
	## JUG-148: la malla tiene una segunda superficie, la banquina.
	var has_shoulder: bool = false
	## JUG-149: matas de pasto y piedras sueltas de la banquina, como el búfer de un MultiMesh con colores
	## (SCATTER_STRIDE números por instancia: la transformación 3 × 4 por filas y el color).
	var grass: PackedFloat32Array = PackedFloat32Array()
	var stones: PackedFloat32Array = PackedFloat32Array()
	## Con `defer_scatter`: lo que llena `grass` y `stones` (RoadNetwork lo corre en los cuadros siguientes).
	var scatter_jobs: Array[Callable] = []
	## Número de tramo en el camino (0 = el del primer punto).
	var index: int = 0


class Result:
	extends RefCounted
	var segments: Array[Segment] = []
	## Triángulos de todos los tramos (pruebas).
	var faces := PackedVector3Array()
	var removed_cells: int = 0
	## m² de carpeta que se llevaron los huecos.
	var removed_area: float = 0.0
	var cells: int = 0
	## Celdas plegadas (triángulos de arriba dados vuelta): debería ser 0 siempre.
	var folded: int = 0


## Huellas de los caminos con más prioridad (para los cruces): tramos de 1 m en cubetas de BUCKET m.
class Footprint:
	extends RefCounted
	const BUCKET: float = 4.0
	var _buckets: Dictionary = {}

	func add(road: MapData.Road) -> void:
		var samples := RoadPath.sample(road.points, 1.0)
		var hw := road.width * 0.5
		# JUG-163: lo que pasa por arriba en un puente no corta al de abajo.
		var over := RoadBuilder.bridge_mask(road, samples)
		for n in range(1, samples.positions.size()):
			if not over.is_empty() and over[n - 1] != 0 and over[n] != 0:
				continue
			var a := samples.positions[n - 1]
			var b := samples.positions[n]
			var low := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * (hw + 0.5)
			var high := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * (hw + 0.5)
			for bz in range(floori(low.y / BUCKET), floori(high.y / BUCKET) + 1):
				for bx in range(floori(low.x / BUCKET), floori(high.x / BUCKET) + 1):
					var key := Vector2i(bx, bz)
					if not _buckets.has(key):
						_buckets[key] = []
					(_buckets[key] as Array).append(Vector4(a.x, a.y, b.x, b.y))
					(_buckets[key] as Array).append(hw)

	func is_empty() -> bool:
		return _buckets.is_empty()

	## Cuánto adentro de algún camino queda `p` (m; negativo: afuera).
	func depth(p: Vector2) -> float:
		var list: Variant = _buckets.get(Vector2i(floori(p.x / BUCKET), floori(p.y / BUCKET)))
		if list == null:
			return -INF
		var best := -INF
		var items: Array = list
		for k in range(0, items.size(), 2):
			var s: Vector4 = items[k]
			var a := Vector2(s.x, s.y)
			var ab := Vector2(s.z, s.w) - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
			best = maxf(best, float(items[k + 1]) - p.distance_to(a + ab * t))
		return best


class _Damage:
	extends RefCounted
	var center: Vector2
	var radius: float
	var hole: bool
	var shape: TerrainCrater.Shape
	var plates := FastNoiseLite.new()

	## Radio del hueco más grande que puede tener (para descartar rápido).
	var max_hole: float = 0.0

	func hole_radius(point: Vector2) -> float:
		var offset := point - center
		var angle := offset.angle()
		var jag := shape.noise.get_noise_2d(cos(angle) * 2.5 + 40.0, sin(angle) * 2.5 - 13.0)
		return TerrainCrater.local_radius_at(angle, radius, shape) * HOLE_FACTOR + jag * HOLE_JAG * radius

	## Hasta dónde mueve la malla (para elegir la rejilla fina).
	func reach() -> float:
		return radius * (1.0 + PLATE_RING + HOLE_JAG) + 0.5 if hole else radius * SCAR_CORE + 0.5


## Estado de la construcción de un camino (filas finas de todo el camino).
class _Build:
	extends RefCounted
	var map: MapData
	var road: MapData.Road
	var asphalt: bool
	var thickness: float
	var samples: RoadPath.Samples
	var rows: int
	var across: int
	var flat := PackedVector2Array()
	var heights := PackedFloat32Array()
	var holes: Array[_Damage] = []
	var scars: Array[_Damage] = []
	var others: Footprint
	var sink: float
	## Paso de la rejilla fina (FINE, o el doble en borrador).
	var step: float = FINE
	## JUG-163: altura del tablero en cada fila (NAN: no es puente; vacío: el camino no tiene puentes).
	var deck := PackedFloat32Array()

	func on_bridge(i: int) -> bool:
		return not deck.is_empty() and not is_nan(deck[i])

	func index(i: int, j: int) -> int:
		return i * (across + 1) + j

	## Huecos y marcas cerca del tramo que se está armando.
	var near_holes: Array[_Damage] = []
	var near_scars: Array[_Damage] = []
	## Malla liviana (arrastre, vista previa): sin banquina, que vuelve al soltar.
	var draft: bool = false
	## JUG-149: el pasto y las piedras de la banquina quedan para después (Segment.scatter_jobs).
	var defer_scatter: bool = false

	func height(i: int, j: int) -> float:
		var k := index(i, j)
		if is_nan(heights[k]):
			var q := flat[k]
			var ground := deck[i] if on_bridge(i) else map.height_at(Vector3(q.x, 0.0, q.y))
			var h := ground + thickness
			if asphalt:
				h += RoadBuilder._plate_lift(near_holes, q)
			h -= RoadBuilder._scar_dip(near_scars, q)
			if others != null and not on_bridge(i):
				# Bien adentro del otro camino, hundido debajo; en el borde, apenas encima (tapa su bisel).
				var inside := others.depth(q)
				if inside > JOIN_COVER:
					h -= sink
				elif inside > -JOIN_COVER:
					h += JOIN_LIFT
			heights[k] = h
		return heights[k]

	func point(i: int, j: int) -> Vector3:
		var q := flat[index(i, j)]
		return Vector3(q.x, height(i, j), q.y)

	## 0 entera, 1 hueco de explosión, 2 debajo de otro camino (cruce).
	func cell_state(i0: int, i1: int, j0: int, j1: int) -> int:
		if i0 < 0 or i1 >= rows or j0 < 0 or j1 > across or i0 == i1:
			return 0
		var a := flat[index(i0, j0)]
		var b := flat[index(i0, j1)]
		var c := flat[index(i1, j0)]
		var d := flat[index(i1, j1)]
		var center := (a + b + c + d) * 0.25
		for damage in near_holes:
			var d2 := center.distance_squared_to(damage.center)
			if d2 < damage.max_hole * damage.max_hole and sqrt(d2) < damage.hole_radius(center):
				return 1
		if others != null and not on_bridge(i0) and not on_bridge(i1) and others.depth(a) > 0.02 and others.depth(b) > 0.02 \
				and others.depth(c) > 0.02 and others.depth(d) > 0.02:
			return 2
		return 0


## `only`: arma solo esos tramos (los demás no cambiaron; p. ej. un cráter nuevo). `draft`: rejilla del
## doble de grande (el creador mientras se arrastra un punto; al soltar se arma la buena).
static func build(map: MapData, road: MapData.Road, damages: Array[Vector4] = [], others: Footprint = null,
		only: Array[int] = [], draft: bool = false, defer_scatter: bool = false) -> Result:
	var result := Result.new()
	if road == null or road.width <= 0.1:
		return result
	var b := _Build.new()
	b.map = map
	b.road = road
	b.step = FINE * (2.0 if draft else 1.0)
	b.draft = draft
	b.defer_scatter = defer_scatter
	var key := hash([road.points, road.width, b.step, road.kind, road.road_id])
	_layouts_lock.lock()
	var cached: Array = _layouts.get(key, [])
	_layouts_lock.unlock()
	b.samples = cached[0] if not cached.is_empty() else RoadPath.sample(road.points, b.step)
	b.rows = b.samples.positions.size()
	if b.rows < 2:
		return result
	b.asphalt = road.kind == MapData.Road.KIND_ASPHALT
	b.thickness = ASPHALT_THICKNESS if b.asphalt else DIRT_THICKNESS
	b.sink = JOIN_SINK_ASPHALT if b.asphalt else JOIN_SINK_DIRT
	b.others = others if others != null and not others.is_empty() else null
	b.across = 2 * maxi(2, ceili(road.width / (CELL * (2.0 if draft else 1.0))))
	for d in damages:
		var damage := _Damage.new()
		damage.center = Vector2(d.x, d.y)
		damage.radius = d.z
		damage.hole = d.w >= 0.5
		damage.shape = TerrainCrater.shape_for(Vector3(d.x, 0.0, d.y))
		damage.plates.seed = hash(Vector2i(roundi(d.x * 10.0), roundi(d.y * 10.0)))
		damage.plates.noise_type = FastNoiseLite.TYPE_CELLULAR
		damage.plates.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		damage.plates.frequency = 0.8
		damage.max_hole = damage.radius * ((1.0 + TerrainCrater.IRREGULAR_RADIUS) * HOLE_FACTOR + HOLE_JAG) + 0.05
		if damage.hole:
			b.holes.append(damage)
		else:
			b.scars.append(damage)
	if cached.is_empty():
		_layout(b)
		# JUG-325: los borradores no se guardan: cada movimiento del ratón echaba del guardado a un camino de verdad.
		if not draft:
			_layouts_lock.lock()
			if _layouts.size() >= LAYOUT_CACHE:
				_layouts.erase(_layouts.keys()[0])
			_layouts[key] = [b.samples, b.flat]
			_layouts_lock.unlock()
	else:
		b.flat = cached[1]
	b.heights.resize(b.flat.size())
	b.heights.fill(NAN)
	b.deck = deck_heights(map, road, b.samples)
	var seg_rows := roundi(SEGMENT_M / b.step)
	var r0 := 0
	var number := 0
	while r0 < b.rows - 1:
		var r1 := mini(r0 + seg_rows, b.rows - 1)
		# Un último tramo muy corto se junta con el anterior.
		if b.rows - 1 - r1 < (seg_rows >> 2):
			r1 = b.rows - 1
		if only.is_empty() or only.has(number):
			var segment := _segment(b, r0, r1, result, number)
			if segment != null:
				result.segments.append(segment)
				result.faces.append_array(segment.faces)
		r0 = r1
		number += 1
	return result


## Posiciones en planta de toda la rejilla fina, sin pliegues en las curvas cerradas.
static func _layout(b: _Build) -> void:
	var n := b.rows
	var window := maxi(1, roundi(b.road.width * 0.5 / b.step))
	# Dirección media de ±medio ancho (sumas acumuladas).
	var sums := PackedVector2Array([Vector2.ZERO])
	for i in n:
		sums.append(sums[i] + b.samples.tangents[i])
	var dirs := PackedVector2Array()
	var angles := PackedFloat32Array()
	for i in n:
		var t := sums[mini(i + window, n - 1) + 1] - sums[maxi(i - window, 0)]
		t = t.normalized() if t.length() > 0.0001 else b.samples.tangents[i]
		dirs.append(t)
		angles.append(t.angle())
	# Curvatura de las direcciones (1/m, positiva si dobla a la izquierda) y la mayor de ±medio ancho.
	var curve := PackedFloat32Array()
	for i in n:
		var i0 := maxi(i - 1, 0)
		var i1 := mini(i + 1, n - 1)
		var run := b.samples.distances[i1] - b.samples.distances[i0]
		curve.append(wrapf(angles[i1] - angles[i0], -PI, PI) / run if run > 0.0001 else 0.0)
	var hw := b.road.width * 0.5
	var stride := b.across + 1
	# La mayor curvatura de ±window filas (máximo deslizante por bloques: prefijos y sufijos).
	var size := 2 * window + 1
	var prefix := PackedFloat32Array()
	var suffix := PackedFloat32Array()
	prefix.resize(n)
	suffix.resize(n)
	for i in n:
		prefix[i] = absf(curve[i]) if i % size == 0 else maxf(prefix[i - 1], absf(curve[i]))
	for i in range(n - 1, -1, -1):
		suffix[i] = absf(curve[i]) if i == n - 1 or (i + 1) % size == 0 else maxf(suffix[i + 1], absf(curve[i]))
	var strongest := PackedFloat32Array()
	strongest.resize(n)
	for i in n:
		strongest[i] = maxf(suffix[maxi(i - window, 0)], prefix[mini(i + window, n - 1)])
	b.flat.resize(n * stride)
	for i in n:
		var k := curve[i]
		var limit := MAX_CURVE / strongest[i] if strongest[i] > 0.0001 else INF
		var side := Vector2(-dirs[i].y, dirs[i].x)
		var p := b.samples.positions[i]
		for j in stride:
			var offset := -hw + b.road.width * float(j) / b.across
			# Del lado de adentro, no más allá del centro de la curva.
			if offset * k > 0.0 and absf(offset) > limit:
				offset = signf(offset) * limit
			b.flat[i * stride + j] = p + side * offset
	# JUG-148/149: el borde del camino no es una línea perfecta: mordidas hacia adentro que cambian a lo largo.
	var seed := absi(hash(b.road.road_id)) % 997
	for i in n:
		var along := b.samples.distances[i]
		var side := Vector2(-dirs[i].y, dirs[i].x)
		for edge: int in [0, b.across]:
			var salt := seed + (0 if edge == 0 else 400)
			var bite := _noise1(along * 0.45, salt) * 0.65 + _noise1(along * 1.2, salt + 50) * 0.35
			bite = clampf((bite - 0.25) * 1.5, 0.0, 1.0) * EDGE_BITE
			if bite <= 0.0:
				continue
			# Repartida en una franja de EDGE_BAND m (más ancha que la mordida): las columnas de cerca
			# del borde se corren menos cuanto más adentro están y no se cruzan.
			var inward := side * (1.0 if edge == 0 else -1.0)
			for j in stride:
				var from_edge := b.road.width * float(j if edge == 0 else b.across - j) / b.across
				if from_edge >= EDGE_BAND:
					break
				b.flat[i * stride + (j if edge == 0 else b.across - j)] += inward * bite * (1.0 - from_edge / EDGE_BAND)
	# Ninguna celda dada vuelta: de la columna del centro hacia cada borde, si la celda (fila anterior,
	# columna de adentro) queda al revés, su vértice de afuera se junta con uno de los de adentro. Solo
	# hace falta en las curvas cerradas (medio ancho por curvatura de más de FOLD_RISK).
	var c := b.across >> 1
	for i in range(1, n):
		if maxf(strongest[i], strongest[i - 1]) * hw < FOLD_RISK:
			continue
		for side: int in [1, -1]:
			var j := c + side
			while j >= 0 and j <= b.across:
				var a := b.flat[(i - 1) * stride + j - side]
				var bb := b.flat[i * stride + j - side]
				var d := b.flat[(i - 1) * stride + j]
				var k := i * stride + j
				if not _cell_ok(a, bb, b.flat[k], d, side):
					if _cell_ok(a, bb, bb, d, side):
						b.flat[k] = bb
					elif _cell_ok(a, bb, d, d, side):
						b.flat[k] = d
					else:
						b.flat[k] = a
				j += side


## La celda (a: fila anterior adentro, b: fila actual adentro, c: actual afuera, d: anterior afuera) no
## está dada vuelta (sus dos triángulos giran para el lado que corresponde, o son nulos).
static func _cell_ok(a: Vector2, b: Vector2, c: Vector2, d: Vector2, side: int) -> bool:
	return (b - a).cross(c - a) * side >= -0.000001 and (c - a).cross(d - a) * side >= -0.000001


static func _segment(b: _Build, r0: int, r1: int, result: Result, number: int) -> Segment:
	var segment := Segment.new()
	# Antes de armar: el azar del pasto y las piedras depende del número.
	segment.index = number
	# Círculo que lo contiene.
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for i: int in [r0, (r0 + r1) >> 1, r1]:
		for j: int in [0, b.across]:
			var q := b.flat[b.index(i, j)]
			low = Vector2(minf(low.x, q.x), minf(low.y, q.y))
			high = Vector2(maxf(high.x, q.x), maxf(high.y, q.y))
	segment.center = (low + high) * 0.5
	segment.radius = (high - low).length() * 0.5 + b.road.width
	b.near_holes.clear()
	b.near_scars.clear()
	for damage in b.holes:
		if damage.center.distance_to(segment.center) < segment.radius + damage.reach() + 1.0:
			b.near_holes.append(damage)
	for damage in b.scars:
		if damage.center.distance_to(segment.center) < segment.radius + damage.reach() + 1.0:
			b.near_scars.append(damage)
	segment.fine = not b.near_holes.is_empty() or not b.near_scars.is_empty()
	var s := 1 if segment.fine else 2
	var rows: Array[int] = []
	for i in range(r0, r1, s):
		rows.append(i)
	rows.append(r1)
	var cols: Array[int] = []
	for j in range(0, b.across + 1, s):
		cols.append(j)
	var nr := rows.size()
	var nc := cols.size()
	var top := PackedVector3Array()
	for a in nr:
		for c in nc:
			top.append(b.point(rows[a], cols[c]))
	# Tramo fino junto a uno grueso: los vértices impares del borde, alineados con sus vecinos.
	if segment.fine:
		for a: int in [0, nr - 1]:
			var i := rows[a]
			if i == 0 or i == b.rows - 1:
				continue
			for c in range(1, nc - 1, 2):
				top[a * nc + c] = (top[a * nc + c - 1] + top[a * nc + c + 1]) * 0.5
	# Estado de cada celda (sin huecos ni cruces cerca, todas enteras).
	var states := PackedByteArray()
	states.resize((nr - 1) * (nc - 1))
	var may_cut := not b.near_holes.is_empty() or b.others != null
	if may_cut:
		for a in nr - 1:
			for c in nc - 1:
				var state := b.cell_state(rows[a], rows[a + 1], cols[c], cols[c + 1])
				states[a * (nc - 1) + c] = state
				if state == 1:
					segment.removed_cells += 1
					result.removed_area += (top[a * nc + c].distance_to(top[a * nc + c + 1])) * (top[a * nc + c].distance_to(top[(a + 1) * nc + c]))
	segment.cells = (nr - 1) * (nc - 1)
	result.removed_cells += segment.removed_cells
	result.cells += segment.cells
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.resize(nr * nc)
	normals.resize(nr * nc)
	uvs.resize(nr * nc)
	colors.resize(nr * nc)
	for a in nr:
		var along := b.samples.distances[rows[a]]
		var back_row := maxi(a - 1, 0) * nc
		var front_row := mini(a + 1, nr - 1) * nc
		for c in nc:
			var k := a * nc + c
			var n := (top[front_row + c] - top[back_row + c]).cross(top[a * nc + mini(c + 1, nc - 1)] - top[a * nc + maxi(c - 1, 0)])
			n = n.normalized() if n.length_squared() > 0.000000000001 else Vector3.UP
			if n.y < 0.0:
				n = -n
			var u := float(cols[c]) / b.across
			verts[k] = top[k]
			normals[k] = n
			uvs[k] = Vector2(b.road.width * u, along)
			colors[k] = Color(1.0, 0.0, u, 1.0)
	var cells_c := nc - 1
	for a in nr - 1:
		for c in cells_c:
			if states[a * cells_c + c] != 0:
				continue
			var i0 := a * nc + c
			var i1 := i0 + 1
			var i2 := i0 + nc
			var i3 := i2 + 1
			indices.append_array([i0, i2, i1, i1, i2, i3])
			segment.faces.append_array([top[i0], top[i2], top[i1], top[i1], top[i2], top[i3]])
			# Pliegue: la cara de arriba mira hacia abajo (con este orden, la normal es (p2-p0)×(p1-p0)).
			var fold := (top[i2] - top[i0]).cross(top[i1] - top[i0])
			if fold.y > 0.000001:
				result.folded += 1
	# Paredes de los huecos (solo si hay huecos cerca) y biseles de los bordes y de las puntas.
	var walls := not b.near_holes.is_empty()
	var bevels := b.asphalt
	var wall_depth := SLAB_DEPTH if b.asphalt else b.thickness + 0.05
	for a in nr - 1:
		var first_row := rows[a] == 0
		var last_row := rows[a + 1] == b.rows - 1
		if not walls and not (bevels and (first_row or last_row)):
			# Solo los costados.
			if bevels:
				for c: int in [0, cells_c - 1]:
					if states[a * cells_c + c] == 0:
						var i0 := a * nc + c
						var center := (top[i0] + top[i0 + nc + 1]) * 0.5
						if c == 0:
							_bevel(verts, normals, uvs, colors, indices, segment.faces, top[i0], top[i0 + nc], center, b.thickness)
						if c == cells_c - 1:
							_bevel(verts, normals, uvs, colors, indices, segment.faces, top[i0 + 1], top[i0 + nc + 1], center, b.thickness)
			continue
		var step_r := rows[a + 1] - rows[a]
		for c in cells_c:
			if states[a * cells_c + c] != 0:
				continue
			var i0 := a * nc + c
			var center := (top[i0] + top[i0 + nc + 1]) * 0.5
			var step_c := cols[c + 1] - cols[c]
			# Izquierda, derecha, atrás, adelante: [arriba 0, arriba 1, borde del camino, da, dc]
			for e: Array in [[i0, i0 + nc, c == 0, 0, -1], [i0 + 1, i0 + nc + 1, c == cells_c - 1, 0, 1],
					[i0, i0 + 1, first_row, -1, 0], [i0 + nc, i0 + nc + 1, last_row, 1, 0]]:
				var p0 := top[int(e[0])]
				var p1 := top[int(e[1])]
				if walls and _neighbor(states, b, rows, cols, a, c, int(e[3]), int(e[4]), step_r, step_c) == 1:
					# Corte del hueco: pared vertical (carpeta y base).
					var outward := ((p0 + p1) * 0.5 - center)
					outward.y = 0.0
					outward = outward.normalized()
					_quad(verts, normals, uvs, colors, indices, segment.faces, p0, p1, p1 - Vector3.UP * wall_depth, p0 - Vector3.UP * wall_depth, outward)
				elif bool(e[2]) and bevels:
					_bevel(verts, normals, uvs, colors, indices, segment.faces, p0, p1, center, b.thickness)
	if indices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	segment.mesh = ArrayMesh.new()
	segment.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if b.road.shoulder > 0.05 and not b.draft:
		var shoulder := _shoulder(b, rows, segment)
		if not shoulder.is_empty():
			segment.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shoulder)
			segment.has_shoulder = true
	return segment


## JUG-148/149: banquina de tierra a los dos lados: desde debajo del bisel hasta su ancho, que cambia a lo
## largo. Cinco vértices a lo ancho por fila: lomo de tierra junto al borde y bultos que se achican
## hacia afuera (relieve propio, siempre encima del terreno). Sin colisión (a ras). Se corta en los huecos
## y debajo de los caminos con más prioridad. COLOR.b: 0 en el borde del camino, 1 afuera. También deja
## en el tramo dónde van las matas de pasto y las piedras sueltas (`Segment.grass/stones`).
static func _shoulder(b: _Build, rows: Array[int], segment: Segment) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var seed := absi(hash(b.road.road_id)) % 991
	var c := b.across >> 1
	var nr := rows.size()
	var cols := SHOULDER_COLUMNS.size()
	var column_colors := PackedColorArray()
	for t in SHOULDER_COLUMNS:
		column_colors.append(Color(1.0, 0.0, t, 1.0))
	for edge: int in [0, b.across]:
		var base := verts.size()
		var salt := seed + (0 if edge == 0 else 300)
		# Por fila: hacia afuera y ancho (el pasto y las piedras los interpolan entre filas).
		var row_out := PackedVector2Array()
		var row_reach := PackedFloat32Array()
		for a in nr:
			var i := rows[a]
			var outer := b.flat[b.index(i, edge)]
			var out := _outward(b, i, edge, c)
			var along := b.samples.distances[i]
			var reach := _shoulder_reach(b, along, salt)
			row_out.append(out)
			row_reach.append(reach)
			var lip := _lip(b, along, salt)
			for k in cols:
				var t := SHOULDER_COLUMNS[k]
				var q := outer + out * (reach * t - SHOULDER_UNDER)
				var h := b.map.height_at(Vector3(q.x, 0.0, q.y)) + SHOULDER_LIFT
				if k > 0 and k < cols - 1:
					h += _relief_with(b, lip, t, along, salt)
				verts.append(Vector3(q.x, h, q.y))
				uvs.append(Vector2(reach * t, along))
			colors.append_array(column_colors)
		# Una normal por fila (la del terreno ahí): los bultos son de centímetros y no cambian la luz.
		var mid := cols >> 1
		for a in nr:
			var ahead := base + mini(a + 1, nr - 1) * cols
			var behind := base + maxi(a - 1, 0) * cols
			var row := base + a * cols
			var n := (verts[ahead + mid] - verts[behind + mid]).cross(verts[row + cols - 1] - verts[row])
			n = n.normalized() if n.length_squared() > 0.000000000001 else Vector3.UP
			if n.y < 0.0:
				n = -n
			for k in cols:
				normals.append(n)
		# Godot: cara de frente en sentido horario visto desde arriba (normal de la regla de la mano derecha
		# hacia abajo). El sentido es el mismo en todo el lado.
		var clockwise := (verts[base + cols] - verts[base]).cross(verts[base + 1] - verts[base]).y < 0.0
		var fast := b.near_holes.is_empty() and b.others == null
		for a in nr - 1:
			# JUG-163: en un puente no hay banquina.
			if b.on_bridge(rows[a]) or b.on_bridge(rows[a + 1]):
				continue
			for k in cols - 1:
				var i0 := base + a * cols + k
				var i1 := i0 + cols
				if not fast:
					var center := (verts[i0] + verts[i1 + 1]) * 0.5
					if _cut(b, Vector2(center.x, center.z), 0.0):
						continue
				if clockwise:
					indices.append_array([i0, i1, i0 + 1, i0 + 1, i1, i1 + 1])
				else:
					indices.append_array([i0, i0 + 1, i1, i0 + 1, i1 + 1, i1])
		# Lo que usa, copiado ahora (el armado sigue cambiando la planta y los huecos de cada tramo).
		var outers := PackedVector2Array()
		for i in range(rows[0], rows[nr - 1]):
			outers.append(b.flat[b.index(i, edge)])
		var holes := b.near_holes.duplicate()
		var over := b.others
		if b.defer_scatter:
			var job_rows := rows.duplicate()
			var job_edge := edge
			var job_salt := salt
			segment.scatter_jobs.append(func() -> void: _scatter(b, segment, job_rows, outers, row_out, row_reach, holes, over, job_edge, job_salt))
		else:
			_scatter(b, segment, rows, outers, row_out, row_reach, holes, over, edge, salt)
	if indices.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Relieve de la banquina sobre el terreno en `t` (fracción del ancho) a `along` m: lomo de tierra junto
## al borde y bultos que se achican hacia afuera. En la tierra, a la mitad (su borde está más bajo).
static func _relief(b: _Build, t: float, along: float, salt: int) -> float:
	if t <= 0.0 or t >= 1.0:
		return 0.0
	return _relief_with(b, _lip(b, along, salt), t, along, salt)


## Alto del lomo de tierra a `along` m (cambia a lo largo).
static func _lip(b: _Build, along: float, salt: int) -> float:
	return SHOULDER_LIP * (1.0 if b.asphalt else 0.5) * (0.4 + 0.6 * _noise1(along * 0.8, salt + 17))


static func _relief_with(b: _Build, lip: float, t: float, along: float, salt: int) -> float:
	return lip * clampf(1.0 - absf(t - 0.2) / 0.25, 0.0, 1.0) 		+ SHOULDER_LUMP * (1.0 if b.asphalt else 0.5) * (1.0 - t) * _noise1(along * 2.3 + t * 5.0, salt + 31)


## Hacia afuera del borde `edge` en la muestra `i`.
static func _outward(b: _Build, i: int, edge: int, c: int) -> Vector2:
	var out := b.flat[b.index(i, edge)] - b.flat[b.index(i, c)]
	if out.length_squared() > 0.0001:
		return out.normalized()
	return Vector2(-b.samples.tangents[i].y, b.samples.tangents[i].x) * (1.0 if edge == b.across else -1.0)


## Ancho de la banquina (desde debajo del bisel) a `along` m del principio.
static func _shoulder_reach(b: _Build, along: float, salt: int) -> float:
	return b.road.shoulder * (SHOULDER_MIN + SHOULDER_SPREAD * (_noise1(along * 0.3, salt) * 0.7 + _noise1(along * 1.3, salt + 9) * 0.3)) + SHOULDER_UNDER


## En un hueco del camino o debajo de uno con más prioridad (`margin` m de más alrededor del otro).
static func _cut(b: _Build, p: Vector2, margin: float) -> bool:
	return _cut_with(b.near_holes, b.others, p, margin)


static func _cut_with(holes: Array[_Damage], over: Footprint, p: Vector2, margin: float) -> bool:
	for damage in holes:
		var d2 := p.distance_squared_to(damage.center)
		if d2 < (damage.max_hole + margin) * (damage.max_hole + margin) and sqrt(d2) < damage.hole_radius(p) + margin:
			return true
	return over != null and over.depth(p) > -margin


## JUG-149: matas de pasto (más hacia afuera, algunas pasan el borde de la banquina) y piedras sueltas (más
## cerca del camino) a lo largo de las muestras [i0, i1) del borde `edge`. Por muestra de la curva, no por
## fila de la malla, y con un azar que depende solo del camino, el tramo y el lado: siempre las mismas,
## aunque el tramo pase a la rejilla fina por un cráter. Se sacan números aunque la mata no vaya (la
## serie no cambia con los cortes).
static func _scatter(b: _Build, segment: Segment, rows: Array[int], outers: PackedVector2Array, row_out: PackedVector2Array,
		row_reach: PackedFloat32Array, holes: Array[_Damage], over: Footprint, edge: int, salt: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([b.road.road_id, segment.index, edge])
	var fast := holes.is_empty() and over == null
	var grass_count := GRASS_PER_M * b.step
	var stone_count := STONES_PER_M * b.step
	var grass_whole := floori(grass_count)
	var grass_part := grass_count - floorf(grass_count)
	var stone_whole := floori(stone_count)
	var stone_part := stone_count - floorf(stone_count)
	# Lugar de sobra de una vez (escribir por índice es mucho más barato que agregar de a una).
	var samples := rows[rows.size() - 1] - rows[0]
	var grass := segment.grass
	var stones := segment.stones
	var g := grass.size()
	var st := stones.size()
	grass.resize(g + (grass_whole + 1) * samples * SCATTER_STRIDE)
	stones.resize(st + (stone_whole + 1) * samples * SCATTER_STRIDE)
	for a in rows.size() - 1:
		var span := float(rows[a + 1] - rows[a])
		for i in range(rows[a], rows[a + 1]):
			var f := float(i - rows[a]) / span
			var outer := outers[i - rows[0]]
			var out := row_out[a].lerp(row_out[a + 1], f)
			var reach := lerpf(row_reach[a], row_reach[a + 1], f)
			var tangent := Vector2(out.y, -out.x)
			var bridge_row := b.on_bridge(i)
			# Un sorteo de 32 bits por mata: tres números de 10 bits y uno de 2. El giro sale del lugar.
			var n := grass_whole + (1 if rng.randf() < grass_part else 0)
			for k in n:
				var r := rng.randi()
				var t := lerpf(0.3, 1.15, sqrt(float(r & 1023) / 1023.0))
				var q := outer + out * (reach * t - SHOULDER_UNDER) + tangent * (float((r >> 10) & 1023) / 1023.0 - 0.5) * b.step
				if bridge_row or (not fast and _cut_with(holes, over, q, 0.3)):
					continue
				var size := lerpf(0.45, 0.85, float((r >> 20) & 1023) / 1023.0) * lerpf(0.75, 1.0, t)
				var tall := 0.85 + 0.12 * float((r >> 30) & 3)
				var angle := fposmod(q.x * 7.31 + q.y * 3.17, TAU)
				var cs := cos(angle) * size
				var sn := sin(angle) * size
				# La base queda en el terreno: en el lomo se esconde unos centímetros (no se nota en las briznas).
				var y := b.map.height_at(Vector3(q.x, 0.0, q.y)) + SHOULDER_LIFT
				var shade := 1.0 - 0.25 * fposmod(q.x * 12.9898 + q.y * 78.233, 1.0)
				# Giro en Y y escala, por filas (Basis(Vector3.UP, angle).scaled(...)), y el color.
				grass[g] = cs
				grass[g + 1] = 0.0
				grass[g + 2] = sn
				grass[g + 3] = q.x
				grass[g + 4] = 0.0
				grass[g + 5] = size * tall
				grass[g + 6] = 0.0
				grass[g + 7] = y
				grass[g + 8] = -sn
				grass[g + 9] = 0.0
				grass[g + 10] = cs
				grass[g + 11] = q.y
				grass[g + 12] = shade
				grass[g + 13] = shade
				grass[g + 14] = shade
				grass[g + 15] = 1.0
				g += SCATTER_STRIDE
			n = stone_whole + (1 if rng.randf() < stone_part else 0)
			for k in n:
				var r := rng.randi()
				var t := lerpf(0.08, 0.75, float(r & 1023) / 1023.0)
				var q := outer + out * (reach * t - SHOULDER_UNDER) + tangent * (float((r >> 10) & 1023) / 1023.0 - 0.5) * b.step
				if bridge_row or (not fast and _cut_with(holes, over, q, 0.1)):
					continue
				var size := lerpf(STONE_MIN, STONE_MAX, pow(float((r >> 20) & 1023) / 1023.0, 1.5))
				var tilt := (fposmod(q.x * 5.17 + q.y * 9.03, 1.0) - 0.5) * 0.6
				var m := (Basis(Vector3.UP, fposmod(q.x * 7.31 + q.y * 3.17, TAU)) * Basis(Vector3.RIGHT, tilt)).scaled(Vector3(size, size * 0.6, size * 0.8))
				# Apoyada en el relieve (la malla lo interpola entre columnas: un poco hundida, como en la tierra).
				var y := b.map.height_at(Vector3(q.x, 0.0, q.y)) + SHOULDER_LIFT + _relief(b, t, b.samples.distances[i], salt) * 0.7
				var shade := 1.0 - 0.5 * fposmod(q.x * 12.9898 + q.y * 78.233, 1.0)
				for v: float in [m.x.x, m.y.x, m.z.x, q.x, m.x.y, m.y.y, m.z.y, y, m.x.z, m.y.z, m.z.z, q.y, shade, shade, shade, 1.0]:
					stones[st] = v
					st += 1
	grass.resize(g)
	stones.resize(st)
	segment.grass = grass
	segment.stones = stones


## Ruido de valor en 1D (0 a 1), suave.
static func _noise1(x: float, seed: int) -> float:
	var i := floorf(x)
	var f := x - i
	var u := f * f * (3.0 - 2.0 * f)
	var h0 := fposmod(sin((i + seed * 13.17) * 127.1) * 43758.5453, 1.0)
	var h1 := fposmod(sin((i + 1.0 + seed * 13.17) * 127.1) * 43758.5453, 1.0)
	return lerpf(h0, h1, u)


## Estado de la celda vecina (da, dc) de la celda (a, c); afuera del tramo, la calcula con la rejilla fina.
static func _neighbor(states: PackedByteArray, b: _Build, rows: Array[int], cols: Array[int], a: int, c: int,
		da: int, dc: int, step_r: int, step_c: int) -> int:
	var na := a + da
	var nc := c + dc
	var cells_r := rows.size() - 1
	var cells_c := cols.size() - 1
	if nc < 0 or nc >= cells_c:
		return 0
	if na >= 0 and na < cells_r:
		return states[na * cells_c + nc]
	# Del otro lado del borde del tramo.
	var i0 := rows[a] - step_r if da < 0 else rows[a + 1]
	return b.cell_state(i0, i0 + step_r, cols[c], cols[c] + step_c)


## Placas rotas: alrededor del hueco la carpeta sube o baja por placas (ruido celular), cada vez menos.
static func _plate_lift(holes: Array[_Damage], q: Vector2) -> float:
	var lift := 0.0
	for damage in holes:
		var ring := PLATE_RING * damage.radius
		var far := damage.max_hole + ring
		if q.distance_squared_to(damage.center) > far * far:
			continue
		var hole := damage.hole_radius(q)
		var d := q.distance_to(damage.center) - hole
		if d < -0.5 or d > ring:
			continue
		var fade := 1.0 - clampf(d / ring, 0.0, 1.0)
		lift += damage.plates.get_noise_2d(q.x, q.y) * PLATE_LIFT * fade
	return lift


## Bache de las explosiones que no rompen la carpeta.
static func _scar_dip(scars: Array[_Damage], q: Vector2) -> float:
	var dip := 0.0
	for damage in scars:
		var core := damage.radius * SCAR_CORE
		var d := q.distance_to(damage.center)
		if d < core:
			dip = maxf(dip, SCAR_DEPTH * (1.0 - smoothstep(core * 0.3, core, d)))
	return dip


## Borde del camino (p0, p1) hacia afuera de `center`: bisel hasta el suelo.
static func _bevel(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, colors: PackedColorArray,
		indices: PackedInt32Array, faces: PackedVector3Array, p0: Vector3, p1: Vector3, center: Vector3, thickness: float) -> void:
	var outward := ((p0 + p1) * 0.5 - center)
	outward.y = 0.0
	outward = outward.normalized()
	var drop := Vector3.UP * (thickness + 0.05)
	_quad(verts, normals, uvs, colors, indices, faces, p0, p1, p1 + outward * BEVEL_OUT - drop,
		p0 + outward * BEVEL_OUT - drop, (outward + Vector3.UP * 0.6).normalized())


## Cuadrilátero (p0, p1 arriba; p2, p3 abajo) con color de pared.
static func _quad(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, colors: PackedColorArray,
		indices: PackedInt32Array, faces: PackedVector3Array, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3) -> void:
	var base := verts.size()
	var width := p0.distance_to(p1)
	var height := p0.distance_to(p3)
	for v: Vector3 in [p0, p1, p2, p3]:
		verts.append(v)
		normals.append(normal)
	uvs.append_array([Vector2(0, 0), Vector2(width, 0), Vector2(width, height), Vector2(0, height)])
	colors.append_array([Color(0, 0, 0, 1), Color(0, 0, 0, 1), Color(0, 1, 0, 1), Color(0, 1, 0, 1)])
	indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	faces.append_array([p0, p1, p2, p0, p2, p3])



# --- Puentes (JUG-163) --------------------------------------------------------------------------------

## 1 en cada muestra de `samples` (la curva de `road`) que cae adentro de un tramo de puente (vacío: el
## camino no tiene puentes).
static func bridge_mask(road: MapData.Road, samples: RoadPath.Samples) -> PackedByteArray:
	var mask := PackedByteArray()
	if not road.has_bridge() or samples.positions.size() < 2:
		return mask
	var along := node_distances(road, samples)
	mask.resize(samples.positions.size())
	mask.fill(0)
	var k := 0
	for i in samples.positions.size():
		var d := samples.distances[i]
		while k < along.size() - 2 and along[k + 1] < d:
			k += 1
		if road.is_bridge(k) and d > along[k] and d < along[k + 1]:
			mask[i] = 1
	return mask


## Distancia a lo largo de `samples` de cada nodo de `road`.
static func node_distances(road: MapData.Road, samples: RoadPath.Samples) -> PackedFloat32Array:
	var along := PackedFloat32Array()
	var count := road.points.size()
	for k in count:
		var at := 0.0 if k == 0 else (samples.length() if k == count - 1 else RoadPath.nearest(samples, road.points[k]).y)
		along.append(maxf(at, along[k - 1] if k > 0 else 0.0))
	return along


## Altura del tablero (sin la carpeta) en cada muestra de `samples`: recta entre el terreno del eje en
## las dos puntas de cada tramo de puente seguido; NAN fuera de los puentes. Vacío si no hay puentes.
static func deck_heights(map: MapData, road: MapData.Road, samples: RoadPath.Samples) -> PackedFloat32Array:
	var mask := bridge_mask(road, samples)
	var deck := PackedFloat32Array()
	if mask.is_empty():
		return deck
	var n := mask.size()
	deck.resize(n)
	deck.fill(NAN)
	var i := 0
	while i < n:
		if mask[i] == 0:
			i += 1
			continue
		var from := maxi(i - 1, 0)
		var to := i
		while to < n and mask[to] != 0:
			to += 1
		to = mini(to, n - 1)
		var pa := samples.positions[from]
		var pb := samples.positions[to]
		var ha := map.height_at(Vector3(pa.x, 0.0, pa.y))
		var hb := map.height_at(Vector3(pb.x, 0.0, pb.y))
		var da := samples.distances[from]
		var span := maxf(samples.distances[to] - da, 0.001)
		for m in range(from + 1, to):
			deck[m] = lerpf(ha, hb, (samples.distances[m] - da) / span)
		i = to + 1
	return deck


## Losa (cantos y panza), barandas y pilas de los puentes de `road`. Devuelve [ArrayMesh o null, caras
## para la colisión, número de pilas].
static func bridge_mesh(map: MapData, road: MapData.Road) -> Array:
	if not road.has_bridge() or road.points.size() < 2:
		return [null, PackedVector3Array(), 0]
	var samples := RoadPath.sample(road.points, BRIDGE_STEP)
	var deck := deck_heights(map, road, samples)
	if deck.is_empty():
		return [null, PackedVector3Array(), 0]
	var thickness := ASPHALT_THICKNESS if road.kind == MapData.Road.KIND_ASPHALT else DIRT_THICKNESS
	var hw := road.width * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var piers := 0
	var n := deck.size()
	var i := 0
	while i < n:
		if is_nan(deck[i]):
			i += 1
			continue
		var from := maxi(i - 1, 0)
		var to := i
		while to < n and not is_nan(deck[to]):
			to += 1
		to = mini(to, n - 1)
		# Filas del tramo: en las puntas, la altura del terreno (la del estribo).
		var rows: Array[Dictionary] = []
		for m in range(from, to + 1):
			var p := samples.positions[m]
			var side := Vector2(-samples.tangents[m].y, samples.tangents[m].x)
			var top := (deck[m] if not is_nan(deck[m]) else map.height_at(Vector3(p.x, 0.0, p.y))) + thickness
			rows.append({"p": p, "side": side, "top": top, "along": samples.distances[m]})
		for r in range(1, rows.size()):
			var a: Dictionary = rows[r - 1]
			var b: Dictionary = rows[r]
			for s: float in [-1.0, 1.0]:
				var ea: Vector2 = a["p"] + a["side"] * hw * s
				var eb: Vector2 = b["p"] + b["side"] * hw * s
				var ia: Vector2 = a["p"] + a["side"] * (hw - PARAPET_WIDTH) * s
				var ib: Vector2 = b["p"] + b["side"] * (hw - PARAPET_WIDTH) * s
				var ta: float = a["top"]
				var tb: float = b["top"]
				var out := Vector3(a["side"].x * s, 0.0, a["side"].y * s)
				# Canto de afuera: de la panza a lo alto de la baranda.
				_box_face(st, faces, Vector3(ea.x, ta - DECK_DEPTH, ea.y), Vector3(eb.x, tb - DECK_DEPTH, eb.y),
					Vector3(eb.x, tb + PARAPET_HEIGHT, eb.y), Vector3(ea.x, ta + PARAPET_HEIGHT, ea.y), out)
				# Arriba de la baranda y su cara de adentro.
				_box_face(st, faces, Vector3(ea.x, ta + PARAPET_HEIGHT, ea.y), Vector3(eb.x, tb + PARAPET_HEIGHT, eb.y),
					Vector3(ib.x, tb + PARAPET_HEIGHT, ib.y), Vector3(ia.x, ta + PARAPET_HEIGHT, ia.y), Vector3.UP)
				_box_face(st, faces, Vector3(ia.x, ta + PARAPET_HEIGHT, ia.y), Vector3(ib.x, tb + PARAPET_HEIGHT, ib.y),
					Vector3(ib.x, tb, ib.y), Vector3(ia.x, ta, ia.y), -out)
			# Panza.
			var la: Vector2 = a["p"] - a["side"] * hw
			var lb: Vector2 = b["p"] - b["side"] * hw
			var ra: Vector2 = a["p"] + a["side"] * hw
			var rb: Vector2 = b["p"] + b["side"] * hw
			_box_face(st, faces, Vector3(la.x, float(a["top"]) - DECK_DEPTH, la.y), Vector3(ra.x, float(a["top"]) - DECK_DEPTH, ra.y),
				Vector3(rb.x, float(b["top"]) - DECK_DEPTH, rb.y), Vector3(lb.x, float(b["top"]) - DECK_DEPTH, lb.y), Vector3.DOWN)
		# Pilas: repartidas en el tramo, sin pegarse a los estribos, donde hay altura libre.
		var length: float = float(rows[rows.size() - 1]["along"]) - float(rows[0]["along"])
		var count := floori(length / PIER_SPACING)
		for c in count:
			var at: float = float(rows[0]["along"]) + length * float(c + 1) / float(count + 1)
			var r := clampi(roundi((at - float(rows[0]["along"])) / BRIDGE_STEP), 0, rows.size() - 1)
			var row: Dictionary = rows[r]
			var p: Vector2 = row["p"]
			var side: Vector2 = row["side"]
			var fwd := Vector2(side.y, -side.x)
			var bottom: float = float(row["top"]) - DECK_DEPTH
			var half_w := maxf(hw - PIER_INSET, 0.6)
			var low := INF
			for q: Vector2 in [p + side * half_w, p - side * half_w, p]:
				low = minf(low, map.height_at(Vector3(q.x, 0.0, q.y)))
			if bottom - low < PIER_MIN_GAP:
				continue
			piers += 1
			var foot := low - 0.4
			var corners: Array[Vector2] = [p - side * half_w - fwd * PIER_THICKNESS * 0.5, p + side * half_w - fwd * PIER_THICKNESS * 0.5,
				p + side * half_w + fwd * PIER_THICKNESS * 0.5, p - side * half_w + fwd * PIER_THICKNESS * 0.5]
			for k in 4:
				var q0 := corners[k]
				var q1 := corners[(k + 1) % 4]
				var mid := (q0 + q1) * 0.5 - p
				_box_face(st, faces, Vector3(q0.x, foot, q0.y), Vector3(q1.x, foot, q1.y), Vector3(q1.x, bottom, q1.y),
					Vector3(q0.x, bottom, q0.y), Vector3(mid.x, 0.0, mid.y).normalized())
		i = to + 1
	if faces.is_empty():
		return [null, faces, 0]
	var mesh := st.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.58, 0.57, 0.54)
	material.roughness = 0.95
	mesh.surface_set_material(0, material)
	return [mesh, faces, piers]


## Cara de cuatro esquinas (en cualquier sentido) que mira hacia `out`.
static func _box_face(st: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.0000001:
		normal = (c - a).cross(d - a)
	if normal.length_squared() < 0.0000001:
		return
	normal = normal.normalized()
	# Godot: el frente gira en sentido horario visto desde afuera, o sea la normal de la regla de la mano
	# derecha apunta hacia adentro: con (b - a) × (c - a) mirando afuera, se emite a, c, b.
	var order: Array[Vector3] = [a, c, b, a, d, c]
	if normal.dot(out) < 0.0:
		normal = -normal
		order = [a, b, c, a, c, d]
	for v in order:
		st.set_normal(normal)
		st.set_uv(Vector2(v.x + v.z, v.y))
		st.add_vertex(v)
		faces.append(v)

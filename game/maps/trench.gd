class_name Trench
extends RefCounted

## JUG-117 (D309, doc 12): una trinchera trazada por el jugador. Datos, sin nodos: TrenchService
## construye su geometría (fondo y paredes de tierra) y el recorte del terreno.
## - Trazado: una línea quebrada de tramos rectos (`points`, en el plano; la y no cuenta). Sigue el
##   terreno: la profundidad se mide desde el suelo de cada punto.
## - Tiras de SECTION m a lo largo de la línea; cada una guarda lo cavado (`dug`, m) y la tierra caída
##   contra cada pared (`fill_left`, `fill_right`, m). Lo cavado y el daño son ejes distintos: una tira a
##   medio cavar también se derrumba, y seguir cavando no quita la tierra caída.
## - Los dos extremos bajan en rampa (RAMP m) para entrar y salir: allí no se cava más hondo.
## - Izquierda y derecha, mirando del primer punto al último.
## - JUG-119 (D311): se cava por etapas. El trabajo hecho en cada tira (`progress`, m) crece poco a poco;
##   lo cavado de verdad (`dug`) sube de DIG_STEP en DIG_STEP (cada etapa cambia la geometría una vez, no
##   a cada paso). Una tira que no se empezó (dug 0) no existe todavía en el mundo: solo está planeada.
## - JUG-119: cada explosión cerca desgasta las tiras (`wear`); con WEAR_LIMIT una tira desaparece
##   (`gone`): la trinchera ya no se nota entre los cráteres y allí queda suelo removido. Una tira
##   planeada que se cancela, o que se desgasta así sin haberse empezado, también queda `gone` (sin hueco).

## Ancho del fondo (cabe el radio de navegación de 0,5 m con una franja de paso).
const WIDTH: float = 1.5
## JUG-118 (D310): 1,2 m cavados más el parapeto (BERM_HEIGHT) dan 1,4 m de cobertura: de pie se dispara
## por encima (la boca del fusil va a 1,5 m) asomando la cabeza; agachado (cabeza a 1,2 m) queda tapado.
const DEPTH: float = 1.2
## JUG-176 (D389): ancho del fondo y hondura que puede elegir el autor. Más de DEPTH no: de pie ya no se
## tiraría por encima del parapeto (haría falta un escalón de tiro).
const MIN_WIDTH: float = 1.2
const MAX_WIDTH: float = 2.4
const MIN_DEPTH: float = 0.6
## Talud: cada pared se abre hacia fuera esto entre el fondo y el borde (el recorte del terreno mide
## WIDTH + 2·BATTER).
const BATTER: float = 0.15
## Parapeto con la tierra sacada, a los dos lados: alto en la cresta (a BERM_CREST del borde) y hasta
## BERM_WIDTH del borde, donde vuelve al suelo. Baja con lo que se derrumba de esa pared.
const BERM_HEIGHT: float = 0.2
## JUG-319: la cresta y el hombro limpio cambian con el tipo (TrenchStyle).
const BERM_CREST: float = 0.5
const BERM_WIDTH: float = 1.6
const SECTION: float = 0.5
const RAMP: float = 2.5
## La rampa no baja de esto en su punta (m), para que el extremo se vea cavado.
const RAMP_MIN_DEPTH: float = 0.12
## Lo caído contra una pared no pasa de esta parte de lo cavado (siempre queda algo de zanja).
const MAX_FILL_SHARE: float = 0.9
## Etapas de lo cavado (m).
const DIG_STEP: float = 0.3
## Desgaste con el que una tira desaparece: cada explosión suma la tierra que echa contra su pared más
## cercana dividida por DEPTH (un 155 mm a 2 m suma unos 0,8; un mortero de 82 mm dentro, unos 0,13).
const WEAR_LIMIT: float = 2.0
## JUG-320: hondura mínima para poner tablas; parte de la tierra que se cuela entre las tablas enteras; lo que las desgasta (por
## metro de tierra, respecto de la hondura) y la parte que se viene encima al ceder. Así aguantan dos impactos de 155 mm pegados
## y muchos de mortero, y las tiras reforzadas tardan BRACED_WEAR en desaparecer.
const BRACE_MIN_DEPTH: float = 0.6
const BRACE_LEAK: float = 0.06
const BRACE_STRESS: float = 0.62
const BRACE_FALL: float = 0.7
const BRACED_WEAR: float = 0.3
## Un refugio es más ancho que una trinchera.
const MAX_ROOFED_WIDTH: float = 3.2
const MAX_SINK: float = 0.8

var trench_id: String = ""
var points: PackedVector3Array = PackedVector3Array()
## Distancia a lo largo de la línea en cada punto.
var distances: PackedFloat32Array = PackedFloat32Array()
var length: float = 0.0
var dug: PackedFloat32Array = PackedFloat32Array()
var fill_left: PackedFloat32Array = PackedFloat32Array()
var fill_right: PackedFloat32Array = PackedFloat32Array()
var progress: PackedFloat32Array = PackedFloat32Array()
var wear: PackedFloat32Array = PackedFloat32Array()
## 1: la tira ya no existe (borrada por las explosiones o cancelada sin cavar).
var gone: PackedByteArray = PackedByteArray()
## Sube con cada cambio de geometría (lo cavado o lo caído).
var revision: int = 0
## JUG-175 (C-12, D383): largo de la rampa de cada punta (m). 0: la punta baja recta (pared de tierra), como
## en un pozo de tirador o donde la trinchera se mete en otra. Se fijan al crearla (antes de cavar).
var ramp_start: float = RAMP
var ramp_end: float = RAMP
## JUG-175: la puso el autor del mapa (ya cavada al empezar), no un soldado.
var author: bool = false
## JUG-176 (D389): ancho del fondo y hondura de esta trinchera (el autor las elige; las que cavan los soldados
## llevan WIDTH y DEPTH). Se fijan al crearla.
var width: float = WIDTH
var depth: float = DEPTH
## JUG-319: cómo está cavada (TrenchStyle.Kind). Se fija al crearla.
var style: int = TrenchStyle.Kind.HAND
## JUG-320 (D634): refuerzo de tablas y troncos de cada tira. `brace`: trabajo hecho (0 a 1); con 1 se levantan las dos paredes
## (`brace_left`, `brace_right`: lo que aguantan todavía, 1 enteras, 0 sin tablas o rotas). Mientras aguanta una pared, casi no
## cae tierra de ese lado; lo que le cae encima la desgasta y al ceder se viene abajo.
var brace: PackedFloat32Array = PackedFloat32Array()
var brace_left: PackedFloat32Array = PackedFloat32Array()
var brace_right: PackedFloat32Array = PackedFloat32Array()
## JUG-320: hueco de un refugio (techado): paredes lisas y sin montones, coberturas ni sitios para trepar. `front`: a cuántos
## metros del principio de la línea está su frente.
var roofed: bool = false
var front: float = 0.0
## JUG-321 (D635): cuánto más hondo que `depth` está el piso de un refugio (m); se baja desde el eje de la trinchera de la que sale
## hasta la puerta, y el piso de esa trinchera acompaña (TrenchShape._sunk).
var sink: float = 0.0
## Un refugio que se hundió: un pozo abierto con los rollizos rotos adentro (TrenchRevetment).
var ruined: bool = false
## Lo que TrenchShelters guarda de él: {"progress", "integrity", "curtain"}.
var shelter: Dictionary = {}
## De quién es copia (snapshot), para no volver a armar su línea si no cambió.
var source_id: int = 0
var _centers := PackedVector2Array()
var _box := Rect2()


static func create(id: String, line: PackedVector3Array) -> Trench:
	var trench := Trench.new()
	trench.trench_id = id
	for point in line:
		var flat := Vector3(point.x, 0.0, point.z)
		if trench.points.is_empty() or flat.distance_to(trench.points[-1]) > 0.05:
			trench.points.append(flat)
	trench.distances.append(0.0)
	for i in range(1, trench.points.size()):
		trench.length += trench.points[i].distance_to(trench.points[i - 1])
		trench.distances.append(trench.length)
	var count := maxi(1, ceili(trench.length / SECTION))
	trench.dug.resize(count)
	trench.fill_left.resize(count)
	trench.fill_right.resize(count)
	trench.progress.resize(count)
	trench.wear.resize(count)
	trench.gone.resize(count)
	trench.brace.resize(count)
	trench.brace_left.resize(count)
	trench.brace_right.resize(count)
	return trench


## JUG-319: copia para leer desde otro hilo: el trazado y las tiras de ahora (los arreglos se comparten hasta que alguien los
## cambia).
func snapshot() -> Trench:
	var copy := Trench.new()
	copy.trench_id = trench_id
	copy.points = points
	copy.distances = distances
	copy.length = length
	# Copias de verdad: los arreglos se comparten por referencia y el hilo principal los sigue cambiando.
	copy.dug = dug.duplicate()
	copy.fill_left = fill_left.duplicate()
	copy.fill_right = fill_right.duplicate()
	copy.gone = gone.duplicate()
	copy.brace = brace.duplicate()
	copy.brace_left = brace_left.duplicate()
	copy.brace_right = brace_right.duplicate()
	copy.roofed = roofed
	copy.ruined = ruined
	copy.front = front
	copy.sink = sink
	copy.revision = revision
	copy.ramp_start = ramp_start
	copy.ramp_end = ramp_end
	copy.width = width
	copy.depth = depth
	copy.style = style
	copy.source_id = get_instance_id()
	return copy


## JUG-319: centros de las tiras (x, z) y su caja; el trazado no cambia.
func centers() -> PackedVector2Array:
	if _centers.size() != section_count():
		_centers.resize(section_count())
		for k in section_count():
			var at := point_at(section_distance(k))
			_centers[k] = Vector2(at.x, at.z)
			_box = Rect2(_centers[k], Vector2.ZERO) if k == 0 else _box.expand(_centers[k])
	return _centers


func centers_box() -> Rect2:
	centers()
	return _box


func segment_count() -> int:
	return maxi(0, points.size() - 1)


func section_count() -> int:
	return dug.size()


## Medio ancho en el borde de arriba (el recorte del terreno) de una trinchera de ancho WIDTH.
static func top_half() -> float:
	return WIDTH * 0.5 + BATTER


## JUG-176: medio ancho en el borde de arriba de esta trinchera.
func half_top() -> float:
	return width * 0.5 + BATTER


## JUG-176: alto del parapeto con lo cavado entero (más bajo en las trincheras poco hondas: menos tierra).
func berm_height() -> float:
	return BERM_HEIGHT * clampf(depth / DEPTH, 0.5, 1.0)


## Distancia a lo largo de la línea del centro de la tira `k`.
func section_distance(k: int) -> float:
	return minf((k + 0.5) * SECTION, length)


## Lo más hondo que se cava en la tira `k` (menos en las rampas de los extremos).
func max_depth(k: int) -> float:
	return depth * clampf(ramp_share(section_distance(k)), RAMP_MIN_DEPTH / depth, 1.0)


## Parte de la hondura que permiten las rampas de las puntas a la distancia `s` (1 fuera de ellas; sin
## rampa en una punta, esa punta no limita).
func ramp_share(s: float) -> float:
	var share := 1.0
	if ramp_start > 0.0:
		share = minf(share, s / ramp_start)
	if ramp_end > 0.0:
		share = minf(share, (length - s) / ramp_end)
	return share


## Punto de la línea (en el plano) a la distancia `s`, y su dirección.
func point_at(s: float) -> Vector3:
	var i := _segment_at(s)
	var a := points[i]
	var b := points[i + 1]
	var t := clampf((s - distances[i]) / maxf(distances[i + 1] - distances[i], 0.001), 0.0, 1.0)
	return a.lerp(b, t)


func direction_at(s: float) -> Vector3:
	var i := _segment_at(s)
	return (points[i + 1] - points[i]).normalized()


func _segment_at(s: float) -> int:
	for i in segment_count():
		if s <= distances[i + 1] or i == segment_count() - 1:
			return i
	return 0


## Valor de `values` (por tira) a la distancia `s`, interpolado entre los centros de las tiras.
func sample(values: PackedFloat32Array, s: float) -> float:
	var x := s / SECTION - 0.5
	var k := clampi(floori(x), 0, values.size() - 1)
	var k2 := mini(k + 1, values.size() - 1)
	return lerpf(values[k], values[k2], clampf(x - k, 0.0, 1.0))


## Trabaja `metres` en la tira `k` (hasta su máximo). Lo cavado sube por etapas de DIG_STEP. Devuelve el
## trabajo hecho (no lo que cambió la geometría).
func dig(k: int, metres: float) -> float:
	if gone[k] != 0:
		return 0.0
	var limit := max_depth(k)
	var before := progress[k]
	progress[k] = minf(limit, progress[k] + maxf(metres, 0.0))
	var staged := limit if progress[k] >= limit - 0.0001 else floorf(progress[k] / DIG_STEP + 0.0001) * DIG_STEP
	# dug es de 32 bits: comparar con margen (si no, 3 × 0,3 en doble parece más hondo que el 0,9 guardado).
	if staged > dug[k] + 0.001:
		dug[k] = staged
		revision += 1
	return progress[k] - before


func is_section_done(k: int) -> bool:
	return gone[k] != 0 or progress[k] >= max_depth(k) - 0.0001


## Tiras planeadas o empezadas que quedan por terminar.
func remaining_sections() -> int:
	var count := 0
	for k in section_count():
		if not is_section_done(k):
			count += 1
	return count


## Parte cavada (0 a 1) de lo que queda en pie.
func done_fraction() -> float:
	var total := 0.0
	var done := 0.0
	for k in section_count():
		if gone[k] != 0:
			continue
		total += max_depth(k)
		done += progress[k]
	return done / total if total > 0.0 else 1.0


## ¿Existe la tira `k` en el mundo (empezada y no desaparecida)?
func is_section_open(k: int) -> bool:
	return gone[k] == 0 and dug[k] > 0.0


## ¿Está planeada la tira `k` (sin empezar, sin cancelar)?
func is_section_planned(k: int) -> bool:
	return gone[k] == 0 and dug[k] <= 0.0


## Cava toda la trinchera de una vez (laboratorio).
func dig_all() -> void:
	for k in section_count():
		if gone[k] == 0:
			dug[k] = max_depth(k)
			progress[k] = dug[k]
	revision += 1


## Tierra que cae contra cada pared de la tira `k` (no más de MAX_FILL_SHARE de lo cavado).
func collapse(k: int, left: float, right: float) -> void:
	left = _held(brace_left, k, left)
	right = _held(brace_right, k, right)
	var limit := dug[k] * MAX_FILL_SHARE
	var new_left := minf(limit, fill_left[k] + maxf(left, 0.0))
	var new_right := minf(limit, fill_right[k] + maxf(right, 0.0))
	if new_left != fill_left[k] or new_right != fill_right[k]:
		fill_left[k] = new_left
		fill_right[k] = new_right
		revision += 1


## JUG-320: lo que pasa de `amount` m de tierra por la pared reforzada de la tira `k` (`walls`: brace_left o brace_right).
func _held(walls: PackedFloat32Array, k: int, amount: float) -> float:
	if walls[k] <= 0.0 or amount <= 0.0:
		return amount
	var before := walls[k]
	walls[k] = maxf(0.0, before - amount / depth * BRACE_STRESS)
	if walls[k] < 0.02:
		walls[k] = 0.0
	# Se rehace solo cuando cambia lo que se ve (faltan más tablas).
	if brace_look(before) != brace_look(walls[k]):
		revision += 1
	return amount * (BRACE_LEAK if walls[k] > 0.0 else BRACE_FALL)


## Cómo se ve una pared que aguanta `strength`: 0 rota, 1 con tablas arrancadas, 2 con alguna floja, 3 entera.
static func brace_look(strength: float) -> int:
	return 0 if strength <= 0.0 else (1 if strength < 0.45 else (2 if strength < 0.8 else 3))


## ¿Se le pueden poner tablas a la tira `k`? Terminada de cavar, bastante honda y no en un refugio.
func can_brace(k: int) -> bool:
	return not roofed and not ruined and is_section_open(k) and is_section_done(k) and dug[k] >= BRACE_MIN_DEPTH - 0.001


func is_braced(k: int) -> bool:
	return brace[k] >= 1.0


## ¿Le falta refuerzo (o repararlo) a la tira `k`?
func needs_brace(k: int) -> bool:
	return can_brace(k) and (brace[k] < 1.0 or minf(brace_left[k], brace_right[k]) < 0.8)


func sections_to_brace() -> int:
	var count := 0
	for k in section_count():
		count += 1 if needs_brace(k) else 0
	return count


## Trabaja `share` (de 1) en el refuerzo de la tira `k`; al terminar, saca la tierra caída y levanta las dos paredes. Devuelve
## lo trabajado.
func add_brace(k: int, share: float) -> float:
	if not needs_brace(k):
		return 0.0
	if brace[k] >= 1.0:
		# Repararla: lo que quedaba en pie adelanta trabajo.
		brace[k] = 0.5 * minf(brace_left[k], brace_right[k])
	var before := brace[k]
	brace[k] = minf(1.0, before + maxf(share, 0.0))
	if brace[k] >= 0.9999:
		brace[k] = 1.0
		brace_left[k] = 1.0
		brace_right[k] = 1.0
		fill_left[k] = 0.0
		fill_right[k] = 0.0
		revision += 1
	return brace[k] - before


## Profundidad útil de la tira `k` en el medio (lo cavado menos lo caído).
func open_depth(k: int) -> float:
	return maxf(0.0, dug[k] - (fill_left[k] + fill_right[k]) * 0.5)


## ¿Tiene alguna tira en el mundo?
func is_dug() -> bool:
	for k in section_count():
		if is_section_open(k):
			return true
	return false


## ¿Queda alguna tira (planeada o en el mundo)?
func has_sections() -> bool:
	for value in gone:
		if value == 0:
			return true
	return false


func to_dict() -> Dictionary:
	var line: Array = []
	for point in points:
		line.append([point.x, point.z])
	return {"id": trench_id, "points": line, "dug": Array(dug), "fill_left": Array(fill_left), "fill_right": Array(fill_right),
		"progress": Array(progress), "wear": Array(wear), "gone": Array(gone), "ramp_start": ramp_start, "ramp_end": ramp_end, "author": author,
		"width": width, "depth": depth, "style": style, "brace": Array(brace), "brace_left": Array(brace_left),
		"brace_right": Array(brace_right), "roofed": roofed, "front": front, "sink": sink, "ruined": ruined, "shelter": shelter.duplicate(true)}


static func from_dict(data: Dictionary) -> Trench:
	var line := PackedVector3Array()
	for pair: Array in data.get("points", []):
		line.append(Vector3(float(pair[0]), 0.0, float(pair[1])))
	var trench := create(str(data.get("id", "")), line)
	trench.ramp_start = maxf(0.0, float(data.get("ramp_start", RAMP)))
	trench.ramp_end = maxf(0.0, float(data.get("ramp_end", RAMP)))
	trench.author = bool(data.get("author", false))
	trench.roofed = bool(data.get("roofed", false))
	trench.ruined = bool(data.get("ruined", false))
	trench.front = maxf(0.0, float(data.get("front", 0.0)))
	trench.sink = clampf(float(data.get("sink", 0.0)), 0.0, MAX_SINK)
	var saved_shelter: Variant = data.get("shelter", {})
	trench.shelter = (saved_shelter as Dictionary).duplicate(true) if saved_shelter is Dictionary else {}
	trench.width = clampf(float(data.get("width", WIDTH)), MIN_WIDTH, MAX_ROOFED_WIDTH if trench.roofed or trench.ruined else MAX_WIDTH)
	trench.depth = clampf(float(data.get("depth", DEPTH)), MIN_DEPTH, DEPTH)
	trench.style = clampi(int(data.get("style", TrenchStyle.Kind.HAND)), 0, TrenchStyle.SHAPES.size() - 1)
	for key: String in ["dug", "fill_left", "fill_right", "progress", "wear", "brace", "brace_left", "brace_right"]:
		var listed: Array = data.get(key, [])
		var target: PackedFloat32Array = trench.get(key)
		for k in mini(listed.size(), target.size()):
			target[k] = float(listed[k])
		trench.set(key, target)
	var listed_gone: Array = data.get("gone", [])
	for k in mini(listed_gone.size(), trench.gone.size()):
		trench.gone[k] = int(listed_gone[k])
	# Campos guardados antes de JUG-119: el trabajo hecho es lo cavado.
	if not data.has("progress"):
		trench.progress = trench.dug.duplicate()
	return trench

class_name SupportCheck
extends RefCounted

## JUG-310 / JUG-311 (D624, D625): apoyo celda a celda de un edificio: qué celdas se quedaron sin nada que las sostenga desde
## abajo aunque sigan pegadas de costado. Cada celda guarda cuántos metros se aleja de su sostén; cae si pasa de lo que tenía de
## obra o del vuelo de su clase de pieza (OVERHANG). Lee copias del grafo: `run` se puede llamar en otro hilo.

const OVERHANG: Dictionary = {StructureGraph.Kind.WALL: 0.35, StructureGraph.Kind.LINTEL: 0.35, StructureGraph.Kind.SILL: 0.35,
	StructureGraph.Kind.SLAB: 0.6, StructureGraph.Kind.ROOF: 0.5}
const SLACK: float = 0.1
const REST_GAP: float = StructureGraph.CONTACT_GROW * 1.5
## JUG-312: un cabio se sostiene si tiene apoyo a los dos lados de su centro (con esta holgura) o si lo que sobresale de su
## último apoyo no pasa de NAILED (m). Su punta de arriba apoya en lo que tenía de obra a menos de TOP_REACH, en el otro faldón.
const TIP_MARGIN: float = 0.3
const NAILED: float = 0.7
const TOP_REACH: float = 0.65

## Lo que un tejado puede alejarse de más respecto de como se construyó.
var roof_slack: float = SLACK
## Un muro alto hace arco sobre un boquete: apoyarse en diagonal en la celda de abajo cuenta esta parte de lo que se corre (1: sin arco).
var arch_factor: float = 1.0
var _boxes: Array[AABB]
var _frames: Array[Transform3D]
var _kinds: PackedInt32Array
var _start: PackedInt32Array
var _nu: PackedInt32Array
var _nv: PackedInt32Array
var _u: PackedInt32Array
var _v: PackedInt32Array
var _link_a: PackedInt32Array
var _link_b: PackedInt32Array
var _cells_a: Array[PackedInt32Array]
var _cells_b: Array[PackedInt32Array]
var _shielded := {}
## Celdas en contacto con el suelo, y las del edificio entero.
var _base := PackedInt32Array()
var _intact: PackedByteArray

## Se arman en la primera pasada. Vecinas de cada celda, seguidas desde `_near_start[c]`: la vecina, el enlace (−1: misma
## pieza) y los metros que suma la vecina si se apoya en esta celda.
var _owner := PackedInt32Array()
var _near_start := PackedInt32Array()
## Cabios: faldón de cada uno ({pieza: nombre}), y celdas del otro faldón contra las que apoya cada celda de su punta.
var _rafters := {}
var _tops := {}
var _slopes := PackedStringArray()
var _panel_links := {}
var _spots := PackedVector3Array()
var _near_cell := PackedInt32Array()
var _near_link := PackedInt32Array()
var _near_back := PackedFloat32Array()
## JUG-312: un arco necesita sus dos lados. `_near_back` con el descuento solo para lo que se corre hacia un lado, y hacia el otro:
## una celda de muro tiene que sostenerse con las dos cuentas; si no, una hilera de ladrillos quedaba en el aire como un gancho.
var _near_side: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _built_side: Array[PackedFloat32Array] = []
## Alcance de obra de cada celda.
var built := PackedFloat32Array()
## Hasta dónde puede volar una celda y seguir siendo buen apoyo de lo que tiene encima: su distancia de obra al suelo, contada
## de corrido (sin empezar de cero en cada pieza). Con la de `built`, losa y pared se sostendrían una a la otra.
var _bearing := PackedFloat32Array()


## Copia lo que hace falta de `graph`, recién calibrado (entero).
func _init(graph: StructureGraph) -> void:
	_boxes = graph.boxes.duplicate()
	_frames = graph.frames.duplicate()
	_kinds = graph.kinds.duplicate()
	_start = graph.cell_start.duplicate()
	_nu = graph.cell_nu.duplicate()
	_nv = graph.cell_nv.duplicate()
	_u = graph.cell_u.duplicate()
	_v = graph.cell_v.duplicate()
	_link_a = graph.link_a.duplicate()
	_link_b = graph.link_b.duplicate()
	_cells_a = graph.link_cells_a.duplicate(true)
	_cells_b = graph.link_cells_b.duplicate(true)
	_intact = graph.cells.duplicate()
	for i in _boxes.size():
		var parts := graph.names[i].split("_")
		_slopes.append(parts[1] if parts[0] in ["Rafter", "Slope"] and parts.size() > 1 else parts[0])
		if parts[0] == "Rafter":
			_rafters[i] = _slopes[i]
		# Hastiales y chimeneas van con el tejado, pero son muros.
		if graph.names[i].begins_with("Gable") or graph.names[i].begins_with("Chimney"):
			_kinds[i] = StructureGraph.Kind.WALL
		if graph.grounded[i] == 0:
			continue
		# Sin celdas a ras del suelo apoya en la tierra a otra altura: su hilada de abajo.
		var base := graph.ground_cells[i]
		for c in (base if not base.is_empty() else PackedInt32Array(range(_nu[i]))):
			_base.append(_start[i] + c)


## Celdas sin sostén, por pieza ({pieza: PackedInt32Array}), con las copias de `cells`, `alive` y `link_broken`.
func run(cells: PackedByteArray, alive: PackedByteArray, link_broken: PackedByteArray, shielded: Dictionary) -> Dictionary:
	if _near_start.is_empty():
		_prepare()
	var reach := reach_of(cells, alive, link_broken)
	var sides: Array[PackedFloat32Array] = []
	if arch_factor < 1.0:
		sides = [reach_of(cells, alive, link_broken, 0), reach_of(cells, alive, link_broken, 1)]
	var loose := {}
	for i in _boxes.size():
		if alive[i] == 0 or shielded.has(i):
			continue
		var is_wall := _kinds[i] == StructureGraph.Kind.WALL and not sides.is_empty()
		var list := PackedInt32Array()
		for c in _nu[i] * _nv[i]:
			var at := _start[i] + c
			if cells[at] == 0 or not is_finite(built[at]):
				continue
			if reach[at] > limit_of(at) or is_wall and (sides[0][at] > maxf(OVERHANG[_kinds[i]], _built_side[0][at] + SLACK)
					or sides[1][at] > maxf(OVERHANG[_kinds[i]], _built_side[1][at] + SLACK)):
				list.append(c)
		if not list.is_empty():
			loose[i] = list
	_tip_rafters(cells, alive, link_broken, shielded, loose)
	return loose


## Cabios que se vuelcan: los que perdieron la cumbrera (o la pared) y quedan parados en una punta. Las chapas de encima los
## sujetan si también van clavadas a otro que sí está firme.
func _tip_rafters(cells: PackedByteArray, alive: PackedByteArray, link_broken: PackedByteArray, shielded: Dictionary, loose: Dictionary) -> void:
	var firm := {}
	var doubtful: Array[Array] = []
	for i: int in _rafters:
		if alive[i] == 0 or shielded.has(i):
			continue
		var run := PackedInt32Array()
		var all_firm := true
		for c in _nu[i] * _nv[i] + 1:
			if c < _nu[i] * _nv[i] and cells[_start[i] + c] == 1:
				run.append(c)
				continue
			if not run.is_empty() and not _balanced(i, run, cells, alive, link_broken, {}):
				doubtful.append([i, run])
				all_firm = false
			run = PackedInt32Array()
		if all_firm:
			firm[i] = true
	for entry: Array in doubtful:
		if _balanced(entry[0], entry[1], cells, alive, link_broken, firm):
			continue
		var list: PackedInt32Array = loose.get(entry[0], PackedInt32Array())
		for c: int in entry[1]:
			if not list.has(c):
				list.append(c)
		loose[entry[0]] = list


func _balanced(i: int, run: PackedInt32Array, cells: PackedByteArray, alive: PackedByteArray, link_broken: PackedByteArray, firm: Dictionary) -> bool:
	var axis := _frames[i].basis.z
	var half := _boxes[i].size.z / (_nu[i] * _nv[i]) * 0.5
	var from := _spots[_start[i] + run[0]].dot(axis) - half
	var to := _spots[_start[i] + run[-1]].dot(axis) + half
	var low := INF
	var high := -INF
	for c in run:
		var at := _start[i] + c
		var holds := false
		for k in range(_near_start[at], _near_start[at + 1]):
			var link := _near_link[k]
			var next := _near_cell[k]
			var other := _owner[next]
			if link < 0 or link_broken[link] == 1 or cells[next] == 0 or alive[other] == 0:
				continue
			# Lo que no es techo lo sostiene; una chapa, solo si llega a un cabio firme.
			if _kinds[other] != StructureGraph.Kind.ROOF or (_slopes[other] == _slopes[i] and _deck_holds(other, i, firm, cells, link_broken)):
				holds = true
				break
		if not holds:
			for next: int in _tops.get(at, []):
				if cells[next] == 1 and alive[_owner[next]] == 1:
					holds = true
					break
		if holds:
			var spot := _spots[at].dot(axis)
			low = minf(low, spot - half)
			high = maxf(high, spot + half)
	if high < low:
		return false
	var middle := (from + to) * 0.5
	return (low <= middle + TIP_MARGIN or low - from <= NAILED) and (high >= middle - TIP_MARGIN or to - high <= NAILED)


## Si la chapa `panel` está clavada a otro cabio firme que `rafter`.
func _deck_holds(panel: int, rafter: int, firm: Dictionary, cells: PackedByteArray, link_broken: PackedByteArray) -> bool:
	for link: int in _panel_links.get(panel, []):
		var other := _link_b[link] if _link_a[link] == panel else _link_a[link]
		if other == rafter or not firm.has(other) or link_broken[link] == 1:
			continue
		var mine := _cells_a[link] if _link_a[link] == panel else _cells_b[link]
		for c in mine:
			if cells[_start[panel] + c] == 1:
				return true
	return false


## Celdas del otro faldón o de la cumbrera junto a la punta de arriba de cada cabio, de obra.
func _find_tops() -> void:
	for link in _link_a.size():
		for side in 2:
			var panel := _link_a[link] if side == 0 else _link_b[link]
			if _rafters.has(_link_b[link] if side == 0 else _link_a[link]):
				if not _panel_links.has(panel):
					_panel_links[panel] = PackedInt32Array()
				_panel_links[panel].append(link)
	var roof := PackedInt32Array()
	for i in _boxes.size():
		if _kinds[i] == StructureGraph.Kind.ROOF:
			for c in _nu[i] * _nv[i]:
				if _intact[_start[i] + c] == 1:
					roof.append(_start[i] + c)
	for i: int in _rafters:
		var at := _start[i] + _nu[i] * _nv[i] - 1
		var tip := _spots[at] + _frames[i].basis.z * (_boxes[i].size.z / (_nu[i] * _nv[i]) * 0.5)
		var found := PackedInt32Array()
		for next in roof:
			if _slopes[_owner[next]] != _slopes[i] and _spots[next].distance_squared_to(tip) < TOP_REACH * TOP_REACH:
				found.append(next)
		_tops[at] = found


## Lo más que puede alejarse de su sostén la celda `at` (de todo el grafo).
func limit_of(at: int) -> float:
	var kind := _kinds[_owner[at]]
	return maxf(OVERHANG[kind], built[at] + (roof_slack if kind == StructureGraph.Kind.ROOF else SLACK))


## Alcance de cada celda en pie desde lo que la sostiene (INF: nada). `side`: con el arco de un solo lado (0 o 1).
func reach_of(cells: PackedByteArray, alive: PackedByteArray, link_broken: PackedByteArray, side: int = -1) -> PackedFloat32Array:
	var back := _near_back if side < 0 else _near_side[side]
	var reach := PackedFloat32Array()
	reach.resize(cells.size())
	reach.fill(INF)
	var queue := PackedInt32Array()
	for at in _base:
		if cells[at] == 1 and alive[_owner[at]] == 1:
			reach[at] = 0.0
			queue.append(at)
	var waiting := PackedByteArray()
	waiting.resize(cells.size())
	var head := 0
	var rests := not _bearing.is_empty()
	while head < queue.size():
		var at := queue[head]
		head += 1
		waiting[at] = 0
		var here := reach[at]
		for k in range(_near_start[at], _near_start[at + 1]):
			var next := _near_cell[k]
			var link := _near_link[k]
			if cells[next] == 0 or alive[_owner[next]] == 0 or (link >= 0 and link_broken[link] == 1):
				continue
			# Lo que descansa encima de otra pieza bien sostenida empieza de cero: el vuelo de una losa no es el de su pared.
			var found := here + back[k]
			if rests and link >= 0 and back[k] == 0.0 and here <= _bearing[at]:
				found = 0.0
			if found < reach[next] - 0.001:
				reach[next] = found
				if waiting[next] == 0:
					waiting[next] = 1
					queue.append(next)
	return reach


## Vecindad entre celdas y alcance de obra.
func _prepare() -> void:
	var total := _intact.size()
	var near: Array[PackedInt32Array] = []
	var links: Array[PackedInt32Array] = []
	var backs: Array[PackedFloat32Array] = []
	var lefts: Array[PackedFloat32Array] = []
	var rights: Array[PackedFloat32Array] = []
	lefts.resize(total)
	rights.resize(total)
	var spots := PackedVector3Array()
	var halves := PackedVector3Array()
	near.resize(total)
	links.resize(total)
	backs.resize(total)
	_owner.resize(total)
	for i in _boxes.size():
		for c in _nu[i] * _nv[i]:
			var box: AABB = _frames[i] * _cell_box(i, c)
			_owner[_start[i] + c] = i
			spots.append(box.get_center())
			halves.append(box.size * 0.5)
	var join := func(a: int, b: int, link: int) -> void:
		var kind_a := _kinds[_owner[a]]
		var kind_b := _kinds[_owner[b]]
		# Techo con techo es vuelo aunque uno esté más arriba en la pendiente: solo descansa sobre lo que no es techo.
		var both_roof := kind_a == StructureGraph.Kind.ROOF and kind_b == StructureGraph.Kind.ROOF
		var both_wall := kind_a == StructureGraph.Kind.WALL and kind_b == StructureGraph.Kind.WALL
		for turn in 2:
			var below := a if turn == 0 else b
			var above := b if turn == 0 else a
			near[below].append(above)
			links[below].append(link)
			var cost := spots[a].distance_to(spots[b]) if both_roof else _step(spots[above], halves[above], spots[below], halves[below], arch_factor if both_wall else 1.0)
			backs[below].append(cost)
			var full := cost if not both_wall else _step(spots[above], halves[above], spots[below], halves[below], 1.0)
			var lean := spots[above] - spots[below]
			lefts[below].append(cost if lean.x + lean.z < 0.0 else full)
			rights[below].append(full if lean.x + lean.z < 0.0 else cost)
	for i in _boxes.size():
		var nu := _nu[i]
		var count := nu * _nv[i]
		var is_wall := _kinds[i] == StructureGraph.Kind.WALL
		for c in count:
			var at := _start[i] + c
			if _intact[at] == 0:
				continue
			var steps := PackedInt32Array()
			var last := (c + 1) % nu == 0
			if not last:
				steps.append(at + 1)
			if c + nu < count:
				steps.append(at + nu)
				if is_wall and not last:
					steps.append(at + nu + 1)
				if is_wall and c % nu != 0:
					steps.append(at + nu - 1)
			for next in steps:
				if _intact[next] == 1:
					join.call(at, next, -1)
	for link in _link_a.size():
		for a in _cells_a[link]:
			var from := _start[_link_a[link]] + a
			for b in _cells_b[link]:
				var to := _start[_link_b[link]] + b
				var gap := (spots[from] - spots[to]).abs() - halves[from] - halves[to]
				if maxf(gap.x, maxf(gap.y, gap.z)) <= StructureGraph.CONTACT_GROW:
					join.call(from, to, link)
	_spots = spots
	_near_start.resize(total + 1)
	for c in total:
		_near_start[c] = _near_cell.size()
		_near_cell.append_array(near[c])
		_near_link.append_array(links[c])
		_near_back.append_array(backs[c])
		_near_side[0].append_array(lefts[c])
		_near_side[1].append_array(rights[c])
	_near_start[total] = _near_cell.size()
	var alive := PackedByteArray()
	alive.resize(_boxes.size())
	alive.fill(1)
	var unbroken := PackedByteArray()
	unbroken.resize(_link_a.size())
	var straight := reach_of(_intact, alive, unbroken)
	_bearing.resize(total)
	for c in total:
		_bearing[c] = maxf(OVERHANG[_kinds[_owner[c]]], straight[c] + SLACK)
	built = reach_of(_intact, alive, unbroken)
	_built_side = [reach_of(_intact, alive, unbroken, 0), reach_of(_intact, alive, unbroken, 1)]
	_find_tops()


## Metros que suma la celda en `at` al apoyarse en la de `below`: nada encima; de costado, lo que se corre; colgada, el doble.
static func _step(at: Vector3, half: Vector3, below: Vector3, below_half: Vector3, arch: float) -> float:
	var offset := at - below
	var flat := Vector2(offset.x, offset.z).length()
	if at.y - half.y >= below.y + below_half.y - REST_GAP:
		if absf(offset.x) < half.x + below_half.x - 0.01 and absf(offset.z) < half.z + below_half.z - 0.01:
			return 0.0
		return flat * arch
	if at.y + half.y <= below.y - below_half.y + REST_GAP:
		return flat + absf(offset.y) * 2.0
	return flat


## Como StructureGraph.cell_box, con las copias.
func _cell_box(i: int, c: int) -> AABB:
	var box := _boxes[i]
	var size := box.size
	size[_u[i]] /= _nu[i]
	size[_v[i]] /= _nv[i]
	var position := box.position
	position[_u[i]] += (c % _nu[i]) * size[_u[i]]
	position[_v[i]] += (c / _nu[i]) * size[_v[i]]
	return AABB(position, size)

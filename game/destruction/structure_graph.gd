class_name StructureGraph
extends RefCounted

## F8-1 (D296, doc 17 §3.1): grafo estructural de un edificio. Solo datos (sin nodos), determinista.
## - Elementos: cajas en coordenadas locales del edificio (paños de pared, dinteles, antepechos,
##   losas del forjado, paños del tejado), con material, masa y celdas con daño acumulado.
## - Enlaces: entre elementos que se tocan, con el área de contacto. Un enlace aguanta según cómo
##   trabaja para la carga que pasa por él: el de arriba apoyado en el de abajo (compresión), el de
##   abajo colgado del de arriba (tracción) o de lado (cortante y flexión). Ver StructureMaterial.
## - Apoyo en el suelo: los elementos cuya cara de abajo está a la altura del suelo (y ≈ 0).
## Solucionador (simplificado, al estilo del de Blast): distancia en saltos hasta el suelo por los
## enlaces sanos; cada elemento pasa su peso más lo que recibe hacia el suelo: si está asentado
## (encima de algo un salto más cerca del suelo), a lo que tiene debajo; si no (dintel, losa sobre un
## hueco), a sus vecinos un salto más cerca y a los asentados de al lado, repartido según lo que
## aguanta cada enlace. Los enlaces con más carga de la que
## aguantan se rompen. Los elementos sin camino hasta el suelo forman islas que caen.
## `step()` hace una pasada: el derrumbe en cadena avanza una pasada por paso de física.
## Daño fino (F8-2, JUG-107): cada elemento es una rejilla de celdas de unos CELL_SIZE m en sus dos
## lados grandes. La explosión arranca celdas (distancia escalada a cada celda, daño acumulado por
## celda); la sección que queda (`integrity`) reduce la masa y lo que aguantan sus enlaces. Con menos
## de MIN_INTEGRITY de sección el elemento se rompe entero. Las celdas sueltas (sin unión con el trozo
## mayor del elemento) también se arrancan.

enum Kind { WALL, LINTEL, SILL, SLAB, ROOF }

const GROUND_EPSILON: float = 0.05
## Distancia a la que dos cajas se consideran en contacto.
const TOUCH_EPSILON: float = 0.03
## Área de contacto mínima para unir dos elementos (m²): los roces de esquina no sostienen.
const MIN_CONTACT_AREA: float = 0.01
## Distancia escalada mínima (contacto): evita dividir por cero.
const MIN_SCALED_DISTANCE: float = 0.05
const LINTEL_BEARING: float = 4.0
const AS_BUILT_SAFETY: float = 1.5
const CELL_SIZE: float = 0.25
const MIN_INTEGRITY: float = 0.3
## JUG-111: un trozo suelto de al menos tantas celdas cae entero (con física); uno menor se deshace en
## fragmentos.
const DETACH_MIN_CELLS: int = 4
## JUG-111: holgura con que se buscan las celdas de un elemento que tocan a su vecino (m).
const CONTACT_GROW: float = 0.06
## JUG-113: alrededor de donde cuelga algo demasiado pesado de un techo o un forjado, el trozo de techo que
## se quiebra y cae con ello: las celdas a hasta esta distancia (en celdas) de las que lo tocan.
const TEAR_REACH: int = 2
## JUG-113: una pared sin nada debajo (colgada) pasa poco peso de lado a sus vecinas: la fábrica no trabaja
## como una viga. Lo que aguantan sus uniones de lado se multiplica por esto.
const HANGING_SIDE_FACTOR: float = 0.2

var boxes: Array[AABB] = []
## JUG-109: piezas giradas (faldones y vigas de un tejado inclinado). `frames[i]` lleva la caja local
## del elemento (`boxes[i]`) al marco de la casa; identidad en las de siempre. `centers[i]`: centro en
## el marco de la casa. Las giradas no se unen solas (connect_touching): las une quien las crea (`join`).
var frames: Array[Transform3D] = []
var centers: PackedVector3Array = PackedVector3Array()
var oriented: PackedByteArray = PackedByteArray()
## JUG-109: contorno de la pieza en sus ejes de celdas (u, v), en coordenadas locales (vacío: la caja
## entera). Las celdas de fuera no existen (un faldón triangular de un tejado a cuatro aguas).
var polygons: Array[PackedVector2Array] = []
## JUG-109: aspecto de la pieza en una casa del juego: nombre de la malla del cuerpo de la casa de la
## que copia el material ("" = la primera; "-" = el color de su material estructural).
var skins: PackedStringArray = PackedStringArray()
## Celdas que existen en cada elemento (las de dentro de su contorno).
var cell_total: PackedInt32Array = PackedInt32Array()
var kinds: PackedInt32Array = PackedInt32Array()
var levels: PackedInt32Array = PackedInt32Array()
var materials: Array[StructureMaterial] = []
var masses: PackedFloat32Array = PackedFloat32Array()
## JUG-312: kilos de escombros posados sobre cada pieza ({pieza: kg}).
var loads: Dictionary = {}
var alive: PackedByteArray = PackedByteArray()
var grounded: PackedByteArray = PackedByteArray()
var names: PackedStringArray = PackedStringArray()
## Celdas: las de cada elemento empiezan en `cell_start[i]`, `cell_nu[i] × cell_nv[i]` (fila a fila en v)
## sobre sus ejes `cell_u[i]` y `cell_v[i]` (el tercero es el grosor). 1 = en pie.
var cell_start: PackedInt32Array = PackedInt32Array()
var cell_nu: PackedInt32Array = PackedInt32Array()
var cell_nv: PackedInt32Array = PackedInt32Array()
var cell_u: PackedInt32Array = PackedInt32Array()
var cell_v: PackedInt32Array = PackedInt32Array()
var cells: PackedByteArray = PackedByteArray()
var cell_damage: PackedFloat32Array = PackedFloat32Array()
## Sección que queda (celdas en pie / celdas) y masa del elemento intacto.
var integrity: PackedFloat32Array = PackedFloat32Array()
var full_masses: PackedFloat32Array = PackedFloat32Array()
## Celdas arrancadas por la última explosión, por elemento ({elemento: PackedInt32Array de celdas}).
var last_removed: Dictionary = {}

var link_a: PackedInt32Array = PackedInt32Array()
var link_b: PackedInt32Array = PackedInt32Array()
## Eje del contacto: 1 = vertical (uno encima del otro), 0 / 2 = de lado en x / z.
var link_axis: PackedInt32Array = PackedInt32Array()
var link_area: PackedFloat32Array = PackedFloat32Array()
var link_broken: PackedByteArray = PackedByteArray()
## Carga (kg) que pasó por cada enlace en la última pasada, y lo que aguantaba en ese sentido.
var link_load: PackedFloat32Array = PackedFloat32Array()
var link_capacity: PackedFloat32Array = PackedFloat32Array()
## Lo mínimo que aguanta cada enlace (margen de la casa tal como se construyó; ver calibrate()).
var link_floor: PackedFloat32Array = PackedFloat32Array()
## JUG-113: elemento que cargaba cada enlace al calibrar (el mínimo de `link_floor` solo vale para esa
## dirección: un techo apoyado en una pared no la sostiene igual colgando); -1 sin carga.
var link_floor_child: PackedInt32Array = PackedInt32Array()
## Elemento que carga cada enlace en la última pasada (-1: ninguno).
var link_load_child: PackedInt32Array = PackedInt32Array()
## JUG-113: trozos de techo o forjado quebrados en la última pasada por lo que colgaba de ellos.
var last_torn: int = 0
## JUG-111 (D302): celdas de cada lado que tocan al otro elemento del enlace (vacío: no se pudo saber; el
## enlace no depende de las celdas) y la parte de ellas que sigue en pie (escala lo que aguanta).
var link_cells_a: Array[PackedInt32Array] = []
var link_cells_b: Array[PackedInt32Array] = []
var link_share: PackedFloat32Array = PackedFloat32Array()
## JUG-111: celdas de cada elemento apoyado en el suelo que lo tocan.
var ground_cells: Array[PackedInt32Array] = []
## JUG-111: trozos sueltos grandes de la última explosión: elemento -> Array de PackedInt32Array (celdas
## que caen enteras). Esas celdas ya no están en el elemento.
var last_detached: Dictionary = {}
var _adjacent: Array[PackedInt32Array] = []
## JUG-309 (D623): piezas enterradas que una explosión de afuera de `shield_box` no daña (true: tampoco una de adentro).
var shielded: Dictionary[int, bool] = {}
var shield_box := AABB()
## Paredes por las que no se pasa aunque se rompan: detrás hay tierra o un pozo (BreachFinder).
var no_breach: Dictionary[int, bool] = {}

## JUG-310 (D624): apoyo celda a celda: lo que queda sin nada debajo cae aunque siga pegado de costado. Se pide antes de
## calibrate(), con el edificio entero. JUG-311: lo calcula SupportCheck en otro hilo (StructureService) y las celdas que sobran
## llegan en `pending_drop` ({pieza: celdas}); caen en la siguiente pasada.
var strict_support: bool = false
var support: SupportCheck
var pending_drop: Dictionary = {}

## Resultado de la última pasada, por elemento: distancia al suelo (-1: sin apoyo) y carga total.
var support_distance: PackedInt32Array = PackedInt32Array()
var carried: PackedFloat32Array = PackedFloat32Array()


func element_count() -> int:
	return boxes.size()


func link_count() -> int:
	return link_a.size()


func add_element(element_name: String, kind: Kind, level: int, box: AABB, material: StructureMaterial,
		frame: Transform3D = Transform3D.IDENTITY, polygon: PackedVector2Array = PackedVector2Array(), skin: String = "") -> int:
	boxes.append(box)
	frames.append(frame)
	centers.append(frame * box.get_center())
	oriented.append(0 if frame.is_equal_approx(Transform3D.IDENTITY) else 1)
	polygons.append(polygon)
	skins.append(skin)
	kinds.append(kind)
	levels.append(level)
	materials.append(material)
	masses.append(box.size.x * box.size.y * box.size.z * material.density)
	alive.append(1)
	grounded.append(1 if (frame * box).position.y <= GROUND_EPSILON else 0)
	names.append(element_name)
	_adjacent.append(PackedInt32Array())
	full_masses.append(masses[masses.size() - 1])
	integrity.append(1.0)
	# Rejilla de celdas sobre los dos lados mayores: en una pared, a lo largo y en alto; en una losa, x y z.
	var thin := 0
	for axis in [1, 2]:
		if box.size[axis] < box.size[thin]:
			thin = axis
	var u := 0
	var v := 2
	if thin != 1:
		u = 2 if thin == 0 else 0
		v = 1
	var nu := maxi(1, roundi(box.size[u] / CELL_SIZE))
	var nv := maxi(1, roundi(box.size[v] / CELL_SIZE))
	var first := cells.size()
	cell_start.append(first)
	cell_nu.append(nu)
	cell_nv.append(nv)
	cell_u.append(u)
	cell_v.append(v)
	cells.resize(first + nu * nv)
	cell_damage.resize(first + nu * nv)
	var inside := 0
	var index := boxes.size() - 1
	for c in nu * nv:
		cells[first + c] = 1
		cell_damage[first + c] = 0.0
		if not polygon.is_empty():
			var cell := cell_box(index, c).get_center()
			if not Geometry2D.is_point_in_polygon(Vector2(cell[u], cell[v]), polygon):
				cells[first + c] = 0
		inside += cells[first + c]
	cell_total.append(maxi(inside, 1))
	if not polygon.is_empty():
		full_masses[index] *= float(inside) / float(nu * nv)
		masses[index] = full_masses[index]
	return index


## JUG-109: une dos elementos a mano (piezas giradas): `axis` 1 = uno descansa sobre el otro.
func join(a: int, b: int, axis: int, area: float) -> void:
	if a != b and area >= MIN_CONTACT_AREA * 0.5:
		_add_link(a, b, axis, area)


## JUG-109: daño de antes de la partida (agujeros del tejado de una casa dañada): quita las celdas del
## elemento `i` cuyo centro está a menos de `radius` de `point` (marco de la casa).
func carve(i: int, point: Vector3, radius: float) -> void:
	var start := cell_start[i]
	for c in cell_count(i):
		if cells[start + c] == 1 and (frames[i] * cell_box(i, c).get_center()).distance_to(point) < radius:
			cells[start + c] = 0
	_update_integrity(i)
	if integrity[i] < MIN_INTEGRITY:
		remove(i)


## Caja del elemento en el marco de la casa (la que lo contiene, si está girado).
func world_box(i: int) -> AABB:
	return frames[i] * boxes[i] if oriented[i] == 1 else boxes[i]


func cell_count(i: int) -> int:
	return cell_nu[i] * cell_nv[i]


## Caja local de la celda `c` del elemento `i`.
func cell_box(i: int, c: int) -> AABB:
	var box := boxes[i]
	var nu := cell_nu[i]
	var cu := c % nu
	var cv := c / nu
	var position := box.position
	var size := box.size
	var step_u := box.size[cell_u[i]] / nu
	var step_v := box.size[cell_v[i]] / cell_nv[i]
	position[cell_u[i]] += cu * step_u
	position[cell_v[i]] += cv * step_v
	size[cell_u[i]] = step_u
	size[cell_v[i]] = step_v
	return AABB(position, size)


func cell_alive(i: int, c: int) -> bool:
	return cells[cell_start[i] + c] == 1


## Rectángulos (cajas locales) que cubren las celdas en pie del elemento: tiras de cada fila unidas
## con las filas siguientes si coinciden (para la malla y la colisión).
func cell_rects(i: int) -> Array[AABB]:
	if integrity[i] >= 0.999 and polygons[i].is_empty():
		var whole: Array[AABB] = [boxes[i]]
		return whole
	return _rects(i, cells.slice(cell_start[i], cell_start[i] + cell_count(i)))


## JUG-111: rectángulos que cubren solo las celdas `subset` del elemento `i`.
func cell_rects_of(i: int, subset: PackedInt32Array) -> Array[AABB]:
	var mask := PackedByteArray()
	mask.resize(cell_count(i))
	for c in subset:
		mask[c] = 1
	return _rects(i, mask)


func _rects(i: int, mask: PackedByteArray) -> Array[AABB]:
	var rects: Array[AABB] = []
	var grid := mask
	var nu := cell_nu[i]
	var nv := cell_nv[i]
	var used := PackedByteArray()
	used.resize(nu * nv)
	for cv in nv:
		var cu := 0
		while cu < nu:
			var index := cv * nu + cu
			if grid[index] == 0 or used[index] == 1:
				cu += 1
				continue
			var end_u := cu
			while end_u + 1 < nu and grid[cv * nu + end_u + 1] == 1 and used[cv * nu + end_u + 1] == 0:
				end_u += 1
			var end_v := cv
			while end_v + 1 < nv:
				var full := true
				for k in range(cu, end_u + 1):
					var next := (end_v + 1) * nu + k
					if grid[next] == 0 or used[next] == 1:
						full = false
						break
				if not full:
					break
				end_v += 1
			for rv in range(cv, end_v + 1):
				for ru in range(cu, end_u + 1):
					used[rv * nu + ru] = 1
			rects.append(cell_box(i, cv * nu + cu).merge(cell_box(i, end_v * nu + end_u)))
			cu = end_u + 1
	return rects


## Une los elementos que se tocan (con área de contacto suficiente). Cuadrático en elementos, pero se
## hace una vez al construir (unos 200–800 elementos por casa).
func connect_touching() -> void:
	for i in boxes.size():
		if oriented[i] == 1:
			continue
		var a := boxes[i].grow(TOUCH_EPSILON)
		for j in range(i + 1, boxes.size()):
			if oriented[j] == 1 or not a.intersects(boxes[j]):
				continue
			var contact := _contact(boxes[i], boxes[j])
			if contact.x >= MIN_CONTACT_AREA:
				_add_link(i, j, int(contact.y), contact.x)


## Área de contacto entre dos cajas que se tocan y eje del contacto (el de menor solape).
static func _contact(a: AABB, b: AABB) -> Vector2:
	var overlap := Vector3.ZERO
	for axis in 3:
		overlap[axis] = minf(a.end[axis], b.end[axis]) - maxf(a.position[axis], b.position[axis])
	var axis := 0
	for k in [1, 2]:
		if overlap[k] < overlap[axis]:
			axis = k
	var area := 1.0
	for k in 3:
		if k != axis:
			area *= maxf(overlap[k], 0.0)
	return Vector2(area, axis)


func _add_link(a: int, b: int, axis: int, area: float) -> void:
	var index := link_a.size()
	link_a.append(a)
	link_b.append(b)
	link_axis.append(axis)
	link_area.append(area)
	link_broken.append(0)
	link_load.append(0.0)
	link_capacity.append(0.0)
	link_floor.append(0.0)
	link_floor_child.append(-1)
	link_load_child.append(-1)
	link_cells_a.append(PackedInt32Array())
	link_cells_b.append(PackedInt32Array())
	link_share.append(1.0)
	_adjacent[a].append(index)
	_adjacent[b].append(index)


func other(link: int, element: int) -> int:
	return link_b[link] if link_a[link] == element else link_a[link]


func links_of(element: int) -> PackedInt32Array:
	return _adjacent[element]


## Lo que aguanta el enlace cuando `child` pasa su carga a `parent` por él (kg). De lado, los dinteles
## agarran LINTEL_BEARING veces más (llevan viga empotrada en la pared).
func capacity(link: int, child: int, parent: int) -> float:
	var area := link_area[link] * link_share[link]
	# El dintel se apoya en sus jambas (JUG-113: solo cuando carga el dintel; una pared que cuelga de un
	# dintel no tiene ese apoyo).
	if link_axis[link] != 1 and kinds[child] == Kind.LINTEL:
		area *= LINTEL_BEARING
	var section := minf(integrity[child], integrity[parent])
	var a := materials[child]
	var b := materials[parent]
	var base := 0.0
	if link_axis[link] != 1:
		base = area * minf(a.shear, b.shear)
	elif centers[child].y > centers[parent].y:
		base = area * minf(a.compression, b.compression)
	else:
		base = area * minf(a.tension, b.tension)
	# JUG-113: el mínimo de la casa tal como se construyó vale solo en la dirección en que cargaba, y en
	# proporción a las celdas de contacto que quedan.
	var floor_value := link_floor[link] * link_share[link] if link_floor_child[link] == child else 0.0
	return maxf(base, floor_value) * section


## La casa tal como está se sostiene: cada enlace aguanta al menos AS_BUILT_SAFETY veces la carga que
## lleva en reposo (se construyó con ese margen). Se llama una vez, con la casa intacta.
func calibrate() -> void:
	link_floor.fill(0.0)
	link_floor_child.fill(-1)
	step(false)
	for link in link_a.size():
		link_floor[link] = link_load[link] * AS_BUILT_SAFETY
		link_floor_child[link] = link_load_child[link]
	prepare_contacts()
	if strict_support:
		support = SupportCheck.new(self)


## JUG-111: celdas de contacto de cada enlace y de cada elemento con el suelo (con las celdas que hay
## ahora). Se llama al calibrar.
func prepare_contacts() -> void:
	ground_cells.clear()
	for i in boxes.size():
		var touching := PackedInt32Array()
		if grounded[i] == 1:
			var start := cell_start[i]
			for c in cell_count(i):
				if cells[start + c] == 1 and (frames[i] * cell_box(i, c)).position.y <= GROUND_EPSILON + 0.01:
					touching.append(c)
		ground_cells.append(touching)
	for link in link_a.size():
		link_cells_a[link] = _contact_cells(link_a[link], world_box(link_b[link]))
		link_cells_b[link] = _contact_cells(link_b[link], world_box(link_a[link]))
		link_share[link] = 1.0


## Celdas en pie del elemento `i` que tocan la caja `other` (marco de la casa).
func _contact_cells(i: int, other: AABB) -> PackedInt32Array:
	var result := PackedInt32Array()
	var near := other.grow(CONTACT_GROW)
	if oriented[i] == 1:
		near = frames[i].affine_inverse() * near
	var box := boxes[i]
	var overlap := box.intersection(near)
	if not overlap.has_volume():
		return result
	var u := cell_u[i]
	var v := cell_v[i]
	var nu := cell_nu[i]
	var nv := cell_nv[i]
	var step_u := box.size[u] / nu
	var step_v := box.size[v] / nv
	var u0 := clampi(floori((overlap.position[u] - box.position[u]) / step_u + 0.001), 0, nu - 1)
	var u1 := clampi(ceili((overlap.end[u] - box.position[u]) / step_u - 0.001) - 1, 0, nu - 1)
	var v0 := clampi(floori((overlap.position[v] - box.position[v]) / step_v + 0.001), 0, nv - 1)
	var v1 := clampi(ceili((overlap.end[v] - box.position[v]) / step_v - 0.001) - 1, 0, nv - 1)
	var start := cell_start[i]
	for cv in range(v0, v1 + 1):
		for cu in range(u0, u1 + 1):
			var c := cv * nu + cu
			if cells[start + c] == 1:
				result.append(c)
	return result


## Parte de `list` (celdas del elemento `i`) que sigue en pie; 1 si la lista está vacía.
func _alive_share(i: int, list: PackedInt32Array) -> float:
	if list.is_empty():
		return 1.0
	var start := cell_start[i]
	var standing := 0
	for c in list:
		standing += cells[start + c]
	return float(standing) / list.size()


## JUG-111: tras quitar celdas del elemento `i`, sus enlaces aguantan según lo que queda de las celdas que
## tocan al vecino; sin ninguna, el enlace se rompe. Sin celdas tocando el suelo, deja de estar apoyado
## en él. Devuelve los vecinos de enlaces rotos así.
func _refresh_contacts(i: int) -> PackedInt32Array:
	var neighbours := PackedInt32Array()
	if link_cells_a.size() != link_a.size():
		return neighbours
	for link in _adjacent[i]:
		if link_broken[link] == 1:
			continue
		var share := minf(_alive_share(link_a[link], link_cells_a[link]), _alive_share(link_b[link], link_cells_b[link]))
		if share <= 0.0:
			link_broken[link] = 1
			neighbours.append(other(link, i))
		else:
			link_share[link] = share
	if grounded[i] == 1 and i < ground_cells.size() and not ground_cells[i].is_empty() and _alive_share(i, ground_cells[i]) <= 0.0:
		grounded[i] = 0
	return neighbours

## Quita un elemento (destruido): sus enlaces se rompen.
func remove(element: int) -> void:
	if alive[element] == 0:
		return
	alive[element] = 0
	for link in _adjacent[element]:
		link_broken[link] = 1


## Daño de una explosión de `charge_kg` kilos de TNT en `center` (coordenadas locales), celda a celda:
## distancia escalada Z = R / W^(1/3) al punto más cercano de cada celda; cada celda acumula
## (blast_z / Z)³ y se arranca al llegar a 1. Devuelve los elementos que rompe enteros (sección menor
## que MIN_INTEGRITY); las celdas arrancadas de cada elemento quedan en `last_removed`.
func apply_blast(center: Vector3, charge_kg: float) -> PackedInt32Array:
	var destroyed := PackedInt32Array()
	last_removed = {}
	last_detached = {}
	if charge_kg <= 0.0:
		return destroyed
	var root := pow(charge_kg, 1.0 / 3.0)
	var house_center := center
	var from_outside := not shield_box.has_point(center)
	for i in boxes.size():
		if alive[i] == 0 or (shielded.has(i) and (from_outside or shielded[i])):
			continue
		var material := materials[i]
		var reach := 2.0 * material.blast_z * root
		var box := boxes[i]
		center = frames[i].affine_inverse() * house_center if oriented[i] == 1 else house_center
		if center.clamp(box.position, box.end).distance_to(center) > reach:
			continue
		var removed := PackedInt32Array()
		var start := cell_start[i]
		for c in cell_count(i):
			if cells[start + c] == 0:
				continue
			var cell := cell_box(i, c)
			var distance := center.clamp(cell.position, cell.end).distance_to(center)
			if distance > reach:
				continue
			var scaled := maxf(distance / root, MIN_SCALED_DISTANCE)
			cell_damage[start + c] += pow(material.blast_z / scaled, 3.0)
			if cell_damage[start + c] >= 1.0:
				cells[start + c] = 0
				removed.append(c)
		if removed.is_empty():
			continue
		last_removed[i] = removed
	return _settle_removed()


## JUG-111: quita las celdas `list` del elemento `i` (como una explosión, sin daño a los demás; también
## para volver a poner el daño guardado de un mapa, JUG-112). Devuelve los elementos que rompe enteros;
## `last_removed` y `last_detached` como tras una explosión.
func remove_cells(i: int, list: PackedInt32Array) -> PackedInt32Array:
	last_removed = {}
	last_detached = {}
	var removed := PackedInt32Array()
	var start := cell_start[i]
	for c in list:
		if c >= 0 and c < cell_count(i) and cells[start + c] == 1:
			cells[start + c] = 0
			removed.append(c)
	if alive[i] == 0 or removed.is_empty():
		return PackedInt32Array()
	last_removed[i] = removed
	return _settle_removed()


## Tras quitar las celdas de `last_removed`: uniones, trozos sueltos y elementos rotos.
func _settle_removed() -> PackedInt32Array:
	var destroyed := PackedInt32Array()
	# JUG-111: uniones sin celdas que se toquen se rompen; los trozos que ya no tocan ninguna unión ni el
	# suelo se sueltan (los grandes caen enteros); lo mismo en los vecinos que perdieron una unión.
	var touched := PackedInt32Array(last_removed.keys() + last_detached.keys())
	for i: int in touched.duplicate():
		for n in _refresh_contacts(i):
			if not touched.has(n):
				touched.append(n)
	for pass_index in 2:
		var more := PackedInt32Array()
		for i in touched:
			if alive[i] == 0:
				continue
			var loose := _drop_loose_cells(i)
			if loose.is_empty():
				continue
			for n in _refresh_contacts(i):
				if not touched.has(n) and not more.has(n):
					more.append(n)
		if more.is_empty():
			break
		touched.append_array(more)
	for i in touched:
		if alive[i] == 0:
			continue
		_update_integrity(i)
		if integrity[i] < MIN_INTEGRITY:
			remove(i)
			destroyed.append(i)
	return destroyed


## JUG-111: separa las celdas en trozos unidos. Se quedan los trozos que tocan una unión sana o el suelo
## (si ninguno, el mayor: el elemento entero se queda sin apoyo y cae en la siguiente pasada). Los demás
## se sueltan: los de menos de DETACH_MIN_CELLS se deshacen (van a `last_removed`), los mayores caen
## enteros (`last_detached`). Devuelve todas las celdas soltadas.
func _drop_loose_cells(i: int) -> PackedInt32Array:
	var nu := cell_nu[i]
	var nv := cell_nv[i]
	var start := cell_start[i]
	var label := PackedInt32Array()
	label.resize(nu * nv)
	label.fill(-1)
	var groups: Array[PackedInt32Array] = []
	for c in nu * nv:
		if cells[start + c] == 0 or label[c] >= 0:
			continue
		var group := groups.size()
		var members := PackedInt32Array()
		var stack := PackedInt32Array([c])
		label[c] = group
		while not stack.is_empty():
			var cur := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			members.append(cur)
			var cu := cur % nu
			var cv := cur / nu
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var u2 := cu + d.x
				var v2 := cv + d.y
				if u2 < 0 or v2 < 0 or u2 >= nu or v2 >= nv:
					continue
				var n := v2 * nu + u2
				if cells[start + n] == 1 and label[n] < 0:
					label[n] = group
					stack.append(n)
		groups.append(members)
	var loose := PackedInt32Array()
	if groups.is_empty():
		return loose
	# Trozos anclados: con una celda de contacto de una unión sana o del suelo.
	var anchored := PackedByteArray()
	anchored.resize(groups.size())
	var has_lists := link_cells_a.size() == link_a.size()
	for link in _adjacent[i]:
		if link_broken[link] == 1 or not has_lists:
			continue
		var list := link_cells_a[link] if link_a[link] == i else link_cells_b[link]
		if list.is_empty():
			# Unión sin celdas conocidas: ancla todo el elemento (como antes de JUG-111).
			anchored.fill(1)
			break
		for c in list:
			if cells[start + c] == 1:
				anchored[label[c]] = 1
	if grounded[i] == 1:
		if i < ground_cells.size() and not ground_cells[i].is_empty():
			for c in ground_cells[i]:
				if cells[start + c] == 1:
					anchored[label[c]] = 1
		else:
			anchored.fill(1)
	if not has_lists:
		# Sin listas de contacto (grafo sin calibrar): solo se queda el trozo mayor, como antes.
		anchored.fill(0)
	var any := false
	for g in groups.size():
		any = any or anchored[g] == 1
	if not any:
		var biggest := 0
		for g in groups.size():
			if groups[g].size() > groups[biggest].size():
				biggest = g
		anchored[biggest] = 1
	for g in groups.size():
		if anchored[g] == 1:
			continue
		for c in groups[g]:
			cells[start + c] = 0
		loose.append_array(groups[g])
		if groups[g].size() >= DETACH_MIN_CELLS:
			if not last_detached.has(i):
				last_detached[i] = []
			(last_detached[i] as Array).append(groups[g])
		else:
			if not last_removed.has(i):
				last_removed[i] = PackedInt32Array()
			var removed: PackedInt32Array = last_removed[i]
			removed.append_array(groups[g])
			last_removed[i] = removed
	return loose


func _update_integrity(i: int) -> void:
	var total := cell_count(i)
	var standing := 0
	var start := cell_start[i]
	for c in total:
		standing += cells[start + c]
	integrity[i] = clampf(float(standing) / float(cell_total[i]), 0.0, 1.0)
	masses[i] = full_masses[i] * integrity[i]


## Una pasada del solucionador. Rompe los enlaces sobrecargados (si `breaks`) y devuelve
## {"broken": enlaces rotos en esta pasada, "fallen": elementos sin apoyo (se quitan del grafo)}.
func step(breaks: bool = true) -> Dictionary:
	var count := boxes.size()
	support_distance.resize(count)
	support_distance.fill(-1)
	carried.resize(count)
	link_load.fill(0.0)
	link_capacity.fill(0.0)
	link_load_child.fill(-1)
	last_torn = 0
	# 1. Distancia en saltos hasta el suelo por los enlaces sanos.
	var queue := PackedInt32Array()
	for i in count:
		if alive[i] == 1 and grounded[i] == 1:
			support_distance[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var element := queue[head]
		head += 1
		for link in _adjacent[element]:
			if link_broken[link] == 1:
				continue
			var next := other(link, element)
			if alive[next] == 1 and support_distance[next] < 0:
				support_distance[next] = support_distance[element] + 1
				queue.append(next)
	# 2. Islas sin apoyo: caen.
	var fallen := PackedInt32Array()
	for i in count:
		if alive[i] == 1 and support_distance[i] < 0:
			fallen.append(i)
	for i in fallen:
		remove(i)
	# 3. Asentados: los que descansan encima de un elemento un salto más cerca del suelo (o en el suelo).
	var seated := PackedByteArray()
	seated.resize(count)
	for element in queue:
		var distance := support_distance[element]
		if distance == 0:
			seated[element] = 1
			continue
		for link in _adjacent[element]:
			var below := other(link, element)
			if link_broken[link] == 0 and link_axis[link] == 1 and alive[below] == 1 					and support_distance[below] == distance - 1 and centers[below].y < centers[element].y:
				seated[element] = 1
				break
	# 4. Cargas, de lo más lejano al suelo hacia el suelo; a igual distancia, los no asentados antes.
	#    Cada uno reparte su carga entre sus vecinos un salto más cerca del suelo (debajo, de lado o,
	#    colgado, encima); uno no asentado (dintel, losa sobre un hueco) también con los asentados de su
	#    misma distancia. Según lo que aguanta cada enlace.
	var order := Array(queue)
	order.sort_custom(func(a: int, b: int) -> bool:
		if support_distance[a] != support_distance[b]:
			return support_distance[a] > support_distance[b]
		return seated[a] < seated[b])
	for i in count:
		carried[i] = masses[i] + _extra_load(i) if alive[i] == 1 else 0.0
	var broken := PackedInt32Array()
	for element: int in order:
		var distance := support_distance[element]
		if distance == 0 or alive[element] == 0:
			continue
		var parents := PackedInt32Array()
		var capacities := PackedFloat32Array()
		var total := 0.0
		for link in _adjacent[element]:
			if link_broken[link] == 1:
				continue
			var parent := other(link, element)
			if alive[parent] == 0:
				continue
			var below := support_distance[parent] == distance - 1
			var accepted := false
			accepted = below or (seated[element] == 0 and support_distance[parent] == distance and seated[parent] == 1 					and link_axis[link] != 1)
			if accepted:
				var cap := capacity(link, element, parent)
				if seated[element] == 0 and kinds[element] == Kind.WALL and link_axis[link] != 1:
					cap *= HANGING_SIDE_FACTOR
				parents.append(link)
				capacities.append(cap)
				total += cap
		for k in parents.size():
			var link := parents[k]
			var share := carried[element] * capacities[k] / total
			link_load[link] = share
			link_capacity[link] = capacities[k]
			link_load_child[link] = element
			carried[other(link, element)] += share
	last_removed = {}
	last_detached = {}
	var torn := PackedInt32Array()
	for link in link_a.size():
		if breaks and link_broken[link] == 0 and link_capacity[link] > 0.0 and link_load[link] > link_capacity[link]:
			# JUG-113: algo pesado colgado de un techo o un forjado (pared cortada por debajo): se quiebra el
			# trozo de techo de encima y cae con ello, en vez de soltarse limpio por la unión.
			var child := link_load_child[link]
			var parent := other(link, child) if child >= 0 else -1
			if parent >= 0 and link_axis[link] == 1 and centers[child].y < centers[parent].y \
					and (kinds[parent] == Kind.ROOF or kinds[parent] == Kind.SLAB) and _tear(parent, link):
				if not torn.has(parent):
					torn.append(parent)
				continue
			link_broken[link] = 1
			broken.append(link)
	var destroyed := PackedInt32Array()
	if breaks and torn.is_empty() and not pending_drop.is_empty():
		torn = _drop_pending()
	if not torn.is_empty():
		last_torn = torn.size()
		destroyed = _settle_removed()
		for i in destroyed:
			if not fallen.has(i):
				fallen.append(i)
	return {"broken": broken, "fallen": fallen, "torn": torn}


func add_load(i: int, mass: float) -> void:
	loads[i] = maxf(float(loads.get(i, 0.0)) + mass, 0.0)


## Lo que cargan los escombros por encima de lo que un piso o un techo aguanta de más.
func _extra_load(i: int) -> float:
	if not loads.has(i):
		return 0.0
	var size := world_box(i).size
	return maxf(float(loads[i]) - float(DebrisPhysics.LIVE_LOAD.get(kinds[i], 0.0)) * size.x * size.z, 0.0)


## Celdas y enlaces que quedan: si no cambió, no hace falta mirar el apoyo otra vez.
func support_signature() -> Vector2i:
	return Vector2i(cells.count(1), link_broken.count(1))


## El apoyo, calculado en el momento (pruebas y grafos sueltos). Devuelve si hay algo que tenga que caer.
func check_support() -> bool:
	pending_drop = support.run(cells, alive, link_broken, shielded) if support != null else {}
	return not pending_drop.is_empty()


## Suelta lo que quedó sin sostén (`last_detached`, o `last_removed` los pedazos chicos). Devuelve las piezas tocadas.
func _drop_pending() -> PackedInt32Array:
	var touched := PackedInt32Array()
	var drop := pending_drop
	pending_drop = {}
	for i: int in drop:
		if alive[i] == 0 or shielded.has(i):
			continue
		var start := cell_start[i]
		var loose := {}
		for c: int in drop[i]:
			if cells[start + c] == 1:
				loose[c] = true
		if loose.is_empty():
			continue
		touched.append(i)
		var nu := cell_nu[i]
		while not loose.is_empty():
			var first: int = loose.keys()[0]
			var group := PackedInt32Array()
			var stack: Array[int] = [first]
			loose.erase(first)
			while not stack.is_empty():
				var c: int = stack.pop_back()
				group.append(c)
				cells[start + c] = 0
				for next: int in [c + 1 if (c + 1) % nu != 0 else -1, c - 1 if c % nu != 0 else -1, c + nu, c - nu]:
					if loose.has(next):
						loose.erase(next)
						stack.append(next)
			if group.size() >= DETACH_MIN_CELLS:
				if not last_detached.has(i):
					last_detached[i] = []
				(last_detached[i] as Array).append(group)
			else:
				var removed: PackedInt32Array = last_removed.get(i, PackedInt32Array())
				removed.append_array(group)
				last_removed[i] = removed
	return touched


## JUG-113: quiebra el techo o forjado `parent` alrededor de las celdas con que toca lo que cuelga de él
## por el enlace `link`: esas celdas y las de alrededor (TEAR_REACH) se sueltan como un trozo que cae
## (`last_detached`); el enlace se queda sin contacto y lo que colgaba cae con él. Falso si no hay celdas.
func _tear(parent: int, link: int) -> bool:
	if link_cells_a.size() != link_a.size():
		return false
	var list := link_cells_a[link] if link_a[link] == parent else link_cells_b[link]
	if list.is_empty():
		return false
	var nu := cell_nu[parent]
	var nv := cell_nv[parent]
	var start := cell_start[parent]
	# JUG-113: rotura irregular: desde las celdas de contacto se crece celda a celda; cada celda tiene su
	# propio alcance (TEAR_REACH ± 1, fijo para esa celda: sale igual cada vez). Alrededor, una franja
	# rota a medias (celdas que se deshacen en cascotes) deja el borde mellado.
	var depth := PackedInt32Array()
	depth.resize(nu * nv)
	depth.fill(-1)
	var chunk := PackedInt32Array()
	var frontier := PackedInt32Array()
	for c in list:
		if c >= 0 and c < nu * nv and cells[start + c] == 1 and depth[c] < 0:
			depth[c] = 0
			chunk.append(c)
			frontier.append(c)
	var ragged := PackedInt32Array()
	var head := 0
	while head < frontier.size():
		var cur := frontier[head]
		head += 1
		var cu := cur % nu
		var cv := cur / nu
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var u2 := cu + d.x
			var v2 := cv + d.y
			if u2 < 0 or v2 < 0 or u2 >= nu or v2 >= nv:
				continue
			var n := v2 * nu + u2
			if depth[n] >= 0 or cells[start + n] == 0:
				continue
			depth[n] = depth[cur] + 1
			var reach := TEAR_REACH + absi(hash(parent * 7919 + n)) % 3 - 1
			if depth[n] <= reach:
				chunk.append(n)
				frontier.append(n)
			elif depth[n] == reach + 1 and absi(hash(parent * 104729 + n)) % 2 == 0:
				ragged.append(n)
	if chunk.is_empty():
		return false
	for c in chunk:
		cells[start + c] = 0
	if not ragged.is_empty():
		for c in ragged:
			cells[start + c] = 0
		var removed: PackedInt32Array = last_removed.get(parent, PackedInt32Array())
		removed.append_array(ragged)
		last_removed[parent] = removed
	if not last_detached.has(parent):
		last_detached[parent] = []
	(last_detached[parent] as Array).append(chunk)
	return true


## Lo más cerca que está un enlace de romperse por cada elemento (carga / lo que aguanta, 0..), para
## verlo en colores. Usa la última pasada.
func stress_of(element: int) -> float:
	var worst := 0.0
	for link in _adjacent[element]:
		if link_broken[link] == 0 and link_capacity[link] > 0.0 and other(link, element) != element:
			if link_a[link] == element or link_b[link] == element:
				worst = maxf(worst, link_load[link] / link_capacity[link])
	return worst


func alive_count() -> int:
	var total := 0
	for i in alive:
		total += i
	return total


func total_mass() -> float:
	var total := 0.0
	for i in boxes.size():
		total += masses[i] if alive[i] == 1 else 0.0
	return total

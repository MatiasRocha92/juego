class_name CellarVault
extends RefCounted

## JUG-309 (D623): lo que aguanta la bóveda enterrada de una bodega. Mientras está entera, la tierra la protege: ninguna
## explosión de afuera rompe su losa ni sus paredes, solo suma daño al techo (`damage`, en kilos de TNT). Con el
## equivalente a ROOF_HITS impactos directos de 152 mm el techo se derrumba: la losa y la tierra caen adentro, quien
## estaba abajo queda aplastado y las paredes ya se rompen como las de una casa. Una explosión adentro las rompe siempre.
## También avisa a CellarEarth qué tierra perdió la pared o el techo que la sostenía.

const HEAVY_SHELL: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const ROOF_HITS: float = 8.0
## Hasta dónde llega el daño al techo desde fuera de él (m por raíz cúbica de kilo).
const NEAR_REACH: float = 1.2
## Menos que esto (kg) no le hace nada: granadas y proyectiles de cañón automático.
const MIN_CHARGE: float = 0.3
const CRUSH_DAMAGE: float = 600.0
const SAMPLE_STEP: float = 0.25
const T: float = HouseGenerator.WALL_THICKNESS
const LEVEL: float = HouseGenerator.FLOOR_HEIGHT

## El techo cayó: el edificio ya no es un sitio al que entrar.
signal collapsed(building: Building)

var structure: DestructibleStructure
var building: Building
var earth: CellarEarth
var stair: CellarStair
var damage: float = 0.0
var is_collapsed: bool = false
var _service: StructureService
var _layout: HouseGenerator.HouseLayout
var _spec: CellarSpec
## Losas que caen con el derrumbe.
var _loose := PackedInt32Array()
var _front := PackedInt32Array()
var _sides: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _roof := PackedInt32Array()
## Celdas en pie en la última actualización de la tierra.
var _standing_cells: int = -1
var _broken: bool = false
var _is_falling: bool = false
## Hoja abierta de la puerta (solo dibujo; la cerrada es de HouseProps).
var _open_leaf: Node3D


static func roof_strength() -> float:
	return HEAVY_SHELL.charge_kg * ROOF_HITS


func setup(service: StructureService, house: DestructibleStructure, builder: HouseBuilder) -> void:
	var layout := builder.layout
	_service = service
	structure = house
	building = house.building
	_layout = layout
	_spec = layout.cellar
	earth = building.get_node_or_null("EarthCover") as CellarEarth
	stair = CellarStair.new()
	stair.setup(service, house, builder, earth)
	var graph := structure.graph
	graph.shield_box = _inner_box()
	for i in graph.element_count():
		var name := graph.names[i]
		if name.begins_with("Slab"):
			graph.shielded[i] = true
			var center := graph.boxes[i].get_center()
			if not CellarStructure.stays(layout, Vector2(center.x, center.z)):
				_loose.append(i)
		elif graph.levels[i] == 0:
			graph.shielded[i] = false
			graph.no_breach[i] = true
		elif name.begins_with("NeckRoof"):
			_roof.append(i)
		elif name.begins_with("Neck"):
			_sides[int(name.substr(name.find("_") - 1 if name.contains("_") else name.length() - 1, 1))].append(i)
			graph.no_breach[i] = true
		else:
			_front.append(i)
	_open_leaf = building.get_node_or_null("Entrance/OpenLeaf") as Node3D
	structure.elements_gone.connect(_on_gone)
	structure.blasted.connect(_break_leaf)
	structure.cells_removed.connect(func(i: int, _removed: PackedInt32Array, _point: Vector3, _kg: float) -> void:
		_broken = true
		if graph.levels[i] == 0 and earth != null:
			earth.show_sides())


## Hueco de la bóveda en el marco de la casa.
func _inner_box() -> AABB:
	var inner := _spec.half - Vector2.ONE * T
	return AABB(Vector3(-inner.x, -0.2, -inner.y), Vector3(inner.x * 2.0, LEVEL - HouseGenerator.SLAB_THICKNESS + 0.2, inner.y * 2.0))


## Si `box` (marco de la casa) está a cubierto de una explosión en `point` (mundo).
func shelters(point: Vector3, box: AABB) -> bool:
	return not is_collapsed and box.position.y < LEVEL - 0.5 and not _inner_box().has_point(structure.to_local(point))


## Parte del daño que recibe el techo: 1 encima (o dentro) de la bóveda; menos a un costado.
func share_of(point: Vector3, charge_kg: float) -> float:
	var local := structure.to_local(point)
	if _inner_box().has_point(local):
		return 1.0
	var half := _spec.half
	var beside := CellarSpec._distance(Rect2(_spec.neck.end.x, -half.y, half.x - _spec.neck.end.x, half.y * 2.0), local.x, local.z)
	var behind := CellarSpec._distance(Rect2(-half.x, _spec.end_z, half.x * 2.0, half.y - _spec.end_z), local.x, local.z)
	var above := maxf(local.y - LEVEL - _spec.mound_height - 0.8, 0.0)
	var gap := Vector2(minf(beside, behind), above).length()
	return pow(maxf(1.0 - gap / (NEAR_REACH * pow(charge_kg, 1.0 / 3.0)), 0.0), 2.0)


func hit(point: Vector3, charge_kg: float) -> void:
	if is_collapsed or _is_falling or charge_kg < MIN_CHARGE:
		return
	var share := share_of(point, charge_kg)
	if share <= 0.0:
		return
	damage += charge_kg * share
	if damage >= roof_strength() * 0.999:
		collapse()
	else:
		_shake_dust(charge_kg * share)


## El techo no aguanta más: cae en cuanto está listo el pozo (`step`).
func collapse() -> void:
	if is_collapsed or _is_falling:
		return
	_is_falling = true
	if earth != null:
		earth.collapse()


## Las losas sueltas pierden sus apoyos y el solucionador hace el resto.
func _fall() -> void:
	_is_falling = false
	_open_vault()
	var graph := structure.graph
	for i in _loose:
		for link in graph.links_of(i):
			graph.link_broken[link] = 1
	_service.mark_dirty(structure)
	var box := structure.global_transform * _inner_box()
	_service.crush_inside(structure.global_transform, _inner_box(), CRUSH_DAMAGE)
	var color := StructureBuilder.SLAB.color.lerp(TrenchService.EARTH_COLOR, 0.6)
	for k in 6:
		_service.dust_at(structure.to_global(Vector3((k % 2 - 0.5) * _spec.half.x, LEVEL - 0.4, (k / 2 - 1.0) * _spec.half.y * 0.6)), color, 60)
	_service.disturb(box)
	_broken = true
	collapsed.emit(building)


func _open_vault() -> void:
	is_collapsed = true
	damage = roof_strength()
	structure.finish()
	structure.graph.shielded.clear()
	building.clear_entrances()
	var props := _service.props_of(structure)
	if props != null:
		props.bury(_inner_box())


func _on_gone(elements: PackedInt32Array) -> void:
	_broken = true
	if is_collapsed or _is_falling:
		return
	for i in elements:
		if structure.graph.levels[i] == 0 and earth != null:
			earth.show_sides()
		# Sin las paredes que la sostienen, la losa también se viene abajo.
		if _loose.has(i):
			collapse()
			return


func _break_leaf(point: Vector3, charge_kg: float) -> void:
	if _open_leaf == null:
		return
	var center := _open_leaf.to_global(Vector3(HouseGenerator.DOOR_WIDTH, HouseGenerator.DOOR_HEIGHT, 0.0) * 0.5)
	if center.distance_to(point) > float(HouseProps.RULES["door"]["push_z"]) * pow(charge_kg, 1.0 / 3.0):
		return
	_service.shatter(Transform3D(_open_leaf.global_basis, center), Vector3(HouseGenerator.DOOR_WIDTH, HouseGenerator.DOOR_HEIGHT, 0.06),
		_layout.trim_color, HouseProps.DOOR_DENSITY * 0.5, point)
	structure.forget_decor(_open_leaf)
	_open_leaf = null


## Un paso del servicio.
func step() -> void:
	if _is_falling and (earth == null or earth.has_pit()):
		_fall()
	# JUG-310: también cuando una pieza solo perdió pedazos, no únicamente cuando cae entera.
	if structure.is_busy():
		_broken = true
		return
	var standing := structure.graph.cells.count(1)
	if standing != _standing_cells:
		_standing_cells = standing
		_broken = true
	if not _broken:
		return
	_broken = false
	if earth != null:
		_update_openings()


## Polvo que cae del techo de la bóveda con cada impacto.
func _shake_dust(kilos: float) -> void:
	for k in 2:
		_service.dust_at(structure.to_global(Vector3(_spec.half.x * (0.1 + 0.4 * k), LEVEL - 0.5, _spec.half.y * (0.4 - 0.8 * k))),
			StructureBuilder.SLAB.color, clampi(roundi(kilos * 2.0), 4, 14))


# --- Tierra sin sostén -----------------------------------------------------------------------

func _update_openings() -> void:
	var graph := structure.graph
	var holds := PackedFloat32Array()
	var open_roof: Array[Rect2] = []
	var open_front: Array[Vector2] = []
	for i in _roof:
		if graph.alive[i] == 1 and graph.integrity[i] > 0.999:
			continue
		# JUG-310: celda por celda: la tierra no queda tendida sobre un agujero.
		for k in graph.cell_count(i):
			if graph.alive[i] == 0 or not graph.cell_alive(i, k):
				var cell: AABB = graph.frames[i] * graph.cell_box(i, k)
				open_roof.append(Rect2(cell.position.x, cell.position.z, cell.size.x, cell.size.z).grow(0.02))
	var from := _spec.behind_front()
	for side in 2:
		var x := _spec.neck.position.x if side == 0 else _spec.neck.end.x
		var z := from + SAMPLE_STEP * 0.5
		while z < _spec.end_z:
			var full := _spec.roof_under(z)
			var stands := _standing(_sides[side], z, 2, full)
			var roofed := not CellarEarth.in_holes(open_roof, x + (T + 0.1) * (1.0 if side == 0 else -1.0), z)
			if stands < full - 0.3 or not roofed:
				holds.append_array([x, z, stands, CellarEarth.Side.WEST if side == 0 else CellarEarth.Side.EAST])
			z += SAMPLE_STEP
	if _spec.front:
		var long := _spec.shoulder_length()
		var x := _spec.neck.position.x - long + SAMPLE_STEP * 0.5
		while x < _spec.neck.end.x + long:
			var aside := maxf(maxf(_spec.neck.position.x - x, x - _spec.neck.end.x), 0.0)
			if aside > 0.0:
				var full := _spec.shoulder(aside)
				var stands := _standing(_front, x, 0, full)
				if stands < full - 0.3:
					holds.append_array([x, from, stands, CellarEarth.Side.FRONT])
					if stands < 0.3:
						open_front.append(Vector2(x - SAMPLE_STEP * 0.5 - 0.01, x + SAMPLE_STEP * 0.5 + 0.01))
			x += SAMPLE_STEP
	earth.set_openings(holds, open_roof, open_front)


## Alto que queda en pie desde el suelo en la columna `at` (eje `axis`) de las paredes `list`, hasta `full`.
func _standing(list: PackedInt32Array, at: float, axis: int, full: float) -> float:
	var graph := structure.graph
	var best := 0.0
	for i in list:
		var box := graph.boxes[i]
		if graph.alive[i] == 0 or at < box.position[axis] or at > box.end[axis] or box.position.y > LEVEL + 0.1:
			continue
		var nu := graph.cell_nu[i]
		var nv := graph.cell_nv[i]
		var column := clampi(floori((at - box.position[axis]) / box.size[axis] * nu), 0, nu - 1)
		var high := 0.0
		for row in nv:
			var cell := graph.cell_box(i, row * nu + column)
			if cell.get_center().y - LEVEL > full - 0.12:
				break
			if graph.cells[graph.cell_start[i] + row * nu + column] == 0:
				return high
			high = cell.end.y - LEVEL
		best = maxf(best, minf(high + 0.3, full))
	return best


# --- Guardado --------------------------------------------------------------------------------

func capture() -> Dictionary:
	return {"roof_damage": damage, "collapsed": is_collapsed or _is_falling, "leaf_gone": _open_leaf == null, "craters": earth.capture() if earth != null else [],
		"stair": stair.capture()}


## Tras StructureService.restore_field: las piezas caídas ya están quitadas.
func restore(data: Dictionary) -> void:
	damage = float(data.get("roof_damage", 0.0))
	if bool(data.get("collapsed", false)):
		if earth != null:
			earth.collapse()
			earth.finish()
		_open_vault()
		collapsed.emit(building)
	if bool(data.get("leaf_gone", false)) and _open_leaf != null:
		structure.forget_decor(_open_leaf)
		_open_leaf = null
	stair.restore(data.get("stair", {}))
	if earth == null:
		return
	for i in structure.graph.element_count():
		if structure.graph.levels[i] == 0 and structure.graph.integrity[i] < 0.999:
			earth.show_sides()
			break
	_broken = false
	_update_openings()
	earth.restore(data.get("craters", []))

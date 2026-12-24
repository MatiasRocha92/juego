class_name HouseDamage
extends HouseGenerator

## JUG-101 (D290), JUG-102 (D292): casa dañada o en ruinas por los combates y bombardeos de antes
## de la partida (doc 19 §4). Cambia los datos de una casa ya generada (HouseLayout), siempre igual
## para la misma semilla y el mismo estado; la construye HouseBuilder como cualquier otra. Es un
## estado de partida, no la destrucción en juego (F8, doc 17).
## - Dañada (marcas de batalla, no una ruina): conserva el tejado, con 1 a 3 agujeros de verdad;
##   2 a 5 impactos en las paredes (huecos pequeños que dejan ver y disparar, «breach_shot_N»), a
##   veces una brecha por la que se entra; casi todas las ventanas sin vidrio o sin marco; las
##   puertas cerradas, arrancadas (algunas tiradas en el suelo); hollín sobre algunos huecos.
## - En ruinas: sin tejado (quemado o hundido; la chimenea sigue en pie); las paredes de arriba
##   desmoronadas en escalones (muchas muescas seguidas desde arriba, sin dinteles donde caen más
##   bajo que ellos), algunas más bajas; 2 a 4 brechas a la calle y una por dentro; sin ventanas
##   ni puertas; la mitad de los muebles quemados; montones de escombro dentro y fuera; hollín.
## Las brechas a ras de suelo son portales (OPENING, `breach`) del grafo de la casa, así que la IA
## entra y despeja por ellas; los impactos y las brechas altas son ventanas (se ve y se dispara).
## Los cascotes son muebles (cobertura) contra las paredes, lejos de las puertas y dejando paso.

const DAMAGED: String = "damaged"
const RUINED: String = "ruined"
## JUG-111 (D301): las casas en ruinas ya no se ofrecen (el usuario las da forma en el campo y las guarda
## con el mapa, JUG-112); un mapa viejo con «ruined» carga la casa dañada (MapObjectBuilder.house_damage).
## El código de la ruina queda sin uso desde los mapas.
const STATES: Array[String] = ["", DAMAGED]
const BREACH_WIDTH: Vector2 = Vector2(1.3, 2.2)
const BREACH_ATTEMPTS: int = 24
const HIGH_BREACH_WIDTH: Vector2 = Vector2(0.8, 1.6)
## Impactos en las paredes de una casa dañada: lado del hueco (m).
const SHOT_SIZE: Vector2 = Vector2(0.35, 0.9)
## Pared desmoronada: ancho de cada escalón (m), cuánto cambia de uno a otro y lo que queda en pie.
const CRUMBLE_STEP: Vector2 = Vector2(0.45, 1.1)
const CRUMBLE_JUMP: float = 0.4
## Las esquinas aguantan más: a menos de esto de un extremo, la pared cae menos (m).
const CRUMBLE_CORNER: float = 1.2
const CRUMBLE_KEEP: float = 0.9
## Alto al que quedan algunas paredes de arriba en una ruina (m).
const LOWERED_HEIGHT: Vector2 = Vector2(1.4, 2.2)
## Escombros de fuera: distancia a la fachada (m) y holgura a las puertas y brechas de la calle.
const DEBRIS_REACH: Vector2 = Vector2(0.4, 2.2)
const DEBRIS_PORTAL_CLEARANCE: float = 3.2
const WALL_FOOTPRINT_EPSILON: float = 0.01

var _breaches: int = 0


## Aplica `state` ("" no hace nada) a `layout` (la cambia; que no sea una de la caché).
static func apply(layout: HouseLayout, state: String) -> HouseLayout:
	if layout == null or not STATES.has(state) or state.is_empty():
		return layout
	var damage := HouseDamage.new()
	damage._layout = layout
	damage._rng.seed = layout.house_seed * 7919 + STATES.find(state)  # «dañada» sigue siendo 1: misma casa que antes
	damage._damage(state)
	return layout


func _damage(state: String) -> void:
	var layout := _layout
	var ruined := state == RUINED
	layout.damage = state
	for portal in layout.portals:
		if portal.closed and (ruined or _rng.randf() < 0.6):
			portal.closed = false
			portal.kind = Building.PortalKind.OPENING
			if not ruined and _rng.randf() < 0.6:
				layout.fallen_doors.append(portal.portal_id)
	if ruined:
		_ruin()
	else:
		_battle_marks()
	for wall in layout.walls:
		wall.holes.sort_custom(func(a: Hole, b: Hole) -> bool: return a.at < b.at)
	# Lo que quedó delante de una brecha estorba el paso: se quita.
	var kept_furniture: Array[FurnitureSpec] = []
	for furniture in layout.furniture:
		if _furniture_clear(furniture.center, true):
			kept_furniture.append(furniture)
	layout.furniture = kept_furniture
	if ruined:
		_rubble(true)
	_debris(_rng.randi_range(4, 7) if ruined else _rng.randi_range(1, 2), ruined)
	for window in layout.windows:
		if not _is_exterior_point(window.center, window.normal):
			continue
		var state_value: String = layout.window_states.get(window.window_id, "")
		var chance := 0.6 if ruined else (0.35 if state_value == "empty" or window.window_id.begins_with("breach_shot") else 0.1)
		if _rng.randf() < chance:
			layout.soot.append(window.window_id)
	for portal in layout.portals:
		if portal.breach and _is_exterior_point(portal.center, portal.normal) and _rng.randf() < 0.7:
			layout.soot.append(portal.portal_id)


## Dañada: impactos, una brecha a veces, ventanas rotas y agujeros en el tejado.
func _battle_marks() -> void:
	var layout := _layout
	var facades: Array[Wall] = []
	for level in layout.floors:
		facades.append_array(_walls_where(level, true))
	for i in _rng.randi_range(2, 5):
		_shot_hole(facades)
	if _rng.randf() < 0.35:
		_walkable_breach(_walls_where(0, true))
	for window in layout.windows:
		if window.window_id.begins_with("breach") or not _is_exterior_point(window.center, window.normal):
			continue
		var roll := _rng.randf()
		if roll < 0.45:
			layout.window_states[window.window_id] = "broken"
		elif roll < 0.85:
			layout.window_states[window.window_id] = "empty"
	if layout.roof_kind == "hip" or layout.roof_kind == "gable":
		for i in _rng.randi_range(1, 3):
			for attempt in 6:
				var hole := Vector4(i % 2, _rng.randf_range(0.2, 0.8), _rng.randf_range(0.15, 0.6), _rng.randf_range(0.05, 0.1))
				var clear := true
				for other in layout.roof_holes:
					clear = clear and (other.x != hole.x or Vector2(other.y - hole.y, other.z - hole.z).length() > other.w + hole.w + 0.08)
				if clear:
					layout.roof_holes.append(hole)
					break


## En ruinas: sin tejado, paredes desmoronadas, brechas, sin ventanas ni puertas, muebles quemados.
func _ruin() -> void:
	var layout := _layout
	var top := layout.floors - 1
	# Brechas a ras de suelo: en las fachadas de la planta baja y una por dentro.
	var ground := _walls_where(0, true)
	for i in _rng.randi_range(2, 4):
		_walkable_breach(ground)
	_walkable_breach(_walls_where(0, false))
	var high := _walls_where(top, true)
	for i in _rng.randi_range(1, 3):
		_high_breach(high)
	layout.roof_kind = "none"
	layout.wall_color = layout.wall_color.darkened(0.12)
	for window in layout.windows:
		if not window.window_id.begins_with("breach"):
			layout.window_states[window.window_id] = "empty"
	for wall in layout.walls:
		var exposed := wall.level == top or (wall.level == 0 and wall.height < layout.wall_height(0) - 0.1)
		if not exposed:
			continue
		if _is_exterior(wall) and _rng.randf() < 0.3:
			wall.height = minf(wall.height, snappedf(_rng.randf_range(LOWERED_HEIGHT.x, LOWERED_HEIGHT.y), 0.05))
		_crumble(wall)
	var kept: Array[FurnitureSpec] = []
	for furniture in layout.furniture:
		if furniture.furniture_id == "Stove" or _rng.randf() < 0.5:
			kept.append(furniture)
	layout.furniture = kept


## Paredes de la planta `level` que son fachada (`exterior`) o que separan dos habitaciones.
func _walls_where(level: int, exterior: bool) -> Array[Wall]:
	var found: Array[Wall] = []
	for wall in _layout.walls:
		if wall.level == level and _is_exterior(wall) == exterior:
			found.append(wall)
	return found


## Planta de la casa a la altura de `level`: la planta baja entera; arriba, el cuerpo principal.
func _footprint(level: int) -> Rect2:
	if level > 0 and _layout.main_rect.size != Vector2.ZERO:
		return _layout.main_rect
	return Rect2(-_layout.half_x, -_layout.half_z, 2 * _layout.half_x, 2 * _layout.half_z)


func _is_exterior(wall: Wall) -> bool:
	var rect := _footprint(wall.level)
	if wall.along_x:
		return absf(wall.line - rect.position.y) < WALL_FOOTPRINT_EPSILON or absf(wall.line - rect.end.y) < WALL_FOOTPRINT_EPSILON
	return absf(wall.line - rect.position.x) < WALL_FOOTPRINT_EPSILON or absf(wall.line - rect.end.x) < WALL_FOOTPRINT_EPSILON


func _is_exterior_point(center: Vector3, normal: Vector3) -> bool:
	var rect := _footprint(roundi(center.y / FLOOR_HEIGHT))
	var outside := Vector2(center.x + normal.x * 0.5, center.z + normal.z * 0.5)
	return not rect.has_point(outside)


## Hacia fuera en una fachada; en una pared interior, el sentido +x o +z.
func _outward(wall: Wall) -> Vector3:
	var rect := _footprint(wall.level)
	if wall.along_x:
		var sign_z := signf(wall.line - rect.get_center().y) if _is_exterior(wall) else 1.0
		return Vector3(0, 0, sign_z)
	var sign_x := signf(wall.line - rect.get_center().x) if _is_exterior(wall) else 1.0
	return Vector3(sign_x, 0, 0)


func _point_on(wall: Wall, at: float) -> Vector3:
	var base := wall.level * FLOOR_HEIGHT
	return Vector3(at, base, wall.line) if wall.along_x else Vector3(wall.line, base, at)


## Habitación de la planta `level` que contiene `point` (en planta), o null.
func _room_at(level: int, point: Vector3) -> RoomSpec:
	for room in _layout.rooms:
		if room.level == level and room.rect.has_point(Vector2(point.x, point.z)):
			return room
	return null


## Brecha por la que se pasa: de 0 a DOOR_HEIGHT, en una pared al azar de `walls` con una
## habitación a cada lado (o la calle). Portal OPENING. Si no cabe, prueba otras paredes y, en la
## segunda mitad de los intentos, con el ancho mínimo (antes, con 6 intentos, algunas casas
## dañadas se quedaban sin ninguna brecha).
func _walkable_breach(walls: Array[Wall]) -> void:
	for attempt in BREACH_ATTEMPTS:
		if walls.is_empty():
			return
		var wall: Wall = walls[_rng.randi_range(0, walls.size() - 1)]
		if wall.height < DOOR_HEIGHT + 0.1:
			continue
		var width := snappedf(_rng.randf_range(BREACH_WIDTH.x, BREACH_WIDTH.y), 0.05) if attempt < BREACH_ATTEMPTS / 2 \
			else BREACH_WIDTH.x
		var at := _spot_on(wall, wall.from, wall.to, width)
		if is_nan(at):
			continue
		var center := _point_on(wall, at)
		var normal := _outward(wall)
		var inside := _room_at(wall.level, center - normal * 0.5)
		var beyond := _room_at(wall.level, center + normal * 0.5)
		if inside == null or (beyond == null and not _is_exterior(wall)) or inside == beyond:
			continue
		_hole(wall, at, width, 0.0, DOOR_HEIGHT)
		_add_breach(center, normal)
		return
	_window_breach(walls)


## Sin sitio libre (fachadas llenas de ventanas): el impacto agranda una ventana hasta el suelo.
func _window_breach(walls: Array[Wall]) -> void:
	var options: Array[Array] = []
	for window in _layout.windows:
		for wall in walls:
			var normal := _outward(wall)
			if wall.height < DOOR_HEIGHT + 0.1 or absf(normal.dot(window.normal)) < 0.9:
				continue
			var at := window.center.x if wall.along_x else window.center.z
			var line := window.center.z if wall.along_x else window.center.x
			if absf(line - wall.line) > 0.01 or absf(window.center.y - wall.level * FLOOR_HEIGHT) > 0.01:
				continue
			for hole in wall.holes:
				var inside := _room_at(wall.level, window.center - normal * 0.5)
				if absf(hole.at - at) < 0.01 and hole.bottom > 0.0 and inside != null:
					options.append([window, wall, hole])
	if options.is_empty():
		return
	var chosen: Array = options[_rng.randi_range(0, options.size() - 1)]
	var window: WindowSpec = chosen[0]
	var hole: Hole = chosen[2]
	hole.bottom = 0.0
	hole.top = maxf(hole.top, DOOR_HEIGHT)
	_layout.windows.erase(window)
	_add_breach(window.center, _outward(chosen[1]))


func _add_breach(center: Vector3, normal: Vector3) -> void:
	var portal := PortalSpec.new()
	portal.portal_id = "breach_%d" % _breaches
	_breaches += 1
	portal.kind = Building.PortalKind.OPENING
	portal.breach = true
	portal.center = center
	portal.normal = normal
	_layout.portals.append(portal)


## Impacto de metralla o de cañón en una fachada de una casa dañada: un hueco pequeño (no se
## pasa; es una ventana: se ve y se dispara por él), «breach_shot_N».
func _shot_hole(walls: Array[Wall]) -> void:
	for attempt in 8:
		if walls.is_empty():
			return
		var wall: Wall = walls[_rng.randi_range(0, walls.size() - 1)]
		var width := snappedf(_rng.randf_range(SHOT_SIZE.x, SHOT_SIZE.y), 0.05)
		var tall := snappedf(clampf(width * _rng.randf_range(0.7, 1.3), SHOT_SIZE.x, SHOT_SIZE.y), 0.05)
		var bottom := snappedf(_rng.randf_range(0.3, maxf(0.35, wall.height - tall - 0.35)), 0.05)
		if bottom + tall > wall.height - 0.2:
			continue
		var at := _spot_on(wall, wall.from, wall.to, width)
		if is_nan(at):
			continue
		_hole(wall, at, width, bottom, bottom + tall)
		var window := WindowSpec.new()
		window.window_id = "breach_shot_%d" % _breaches
		_breaches += 1
		window.center = _point_on(wall, at)
		window.normal = _outward(wall)
		window.width = width
		window.sill = bottom
		window.top = bottom + tall
		_layout.windows.append(window)
		return


## Brecha alta (no se pasa): una ventana de forma irregular en una fachada.
func _high_breach(walls: Array[Wall]) -> void:
	for attempt in 6:
		if walls.is_empty():
			return
		var wall: Wall = walls[_rng.randi_range(0, walls.size() - 1)]
		var width := snappedf(_rng.randf_range(HIGH_BREACH_WIDTH.x, HIGH_BREACH_WIDTH.y), 0.05)
		var bottom := snappedf(_rng.randf_range(0.5, 1.1), 0.05)
		var top := minf(wall.height - 0.2, bottom + snappedf(_rng.randf_range(0.7, 1.4), 0.05))
		if top - bottom < 0.5:
			continue
		var at := _spot_on(wall, wall.from, wall.to, width)
		if is_nan(at):
			continue
		_hole(wall, at, width, bottom, top)
		var window := WindowSpec.new()
		window.window_id = "breach_win_%d" % _breaches
		_breaches += 1
		window.center = _point_on(wall, at)
		window.normal = _outward(wall)
		window.width = width
		window.sill = bottom
		window.top = top
		_layout.windows.append(window)
		return


## Pared desmoronada: de un extremo a otro, escalones de CRUMBLE_STEP de ancho cuya caída cambia al
## azar (hasta dejar CRUMBLE_KEEP en pie); cada escalón que cae es un hueco hasta arriba. Donde cae
## por debajo del dintel de una puerta o ventana, el dintel se va (su hueco sube hasta arriba). Los
## escalones se cortan en los huecos que ya hay (se tocan, no se pisan).
func _crumble(wall: Wall) -> void:
	var height := wall.height
	var max_drop := height - (CRUMBLE_KEEP if height < 2.4 else CRUMBLE_KEEP + 0.2)
	if max_drop < 0.3:
		return
	var steps: Array[Vector3] = []
	var drop := _rng.randf_range(0.0, max_drop * 0.6)
	var x := wall.from
	while x < wall.to - 0.05:
		var width := minf(snappedf(_rng.randf_range(CRUMBLE_STEP.x, CRUMBLE_STEP.y), 0.05), wall.to - x)
		drop = clampf(drop + _rng.randf_range(-CRUMBLE_JUMP, CRUMBLE_JUMP), 0.0, max_drop)
		# A veces un trozo cae entero hasta lo que queda en pie.
		if _rng.randf() < 0.1:
			drop = max_drop
		# Junto a las esquinas (donde se traban dos paredes) queda más en pie.
		var middle := x + width * 0.5
		var corner := clampf(minf(middle - wall.from, wall.to - middle) / CRUMBLE_CORNER, 0.35, 1.0)
		steps.append(Vector3(x, minf(x + width, wall.to), snappedf(drop * corner, 0.05)))
		x += width
	var existing := wall.holes.duplicate()
	for hole: Hole in existing:
		var deepest := 0.0
		for step in steps:
			if step.y > hole.at - hole.width * 0.5 - 0.3 and step.x < hole.at + hole.width * 0.5 + 0.3:
				deepest = maxf(deepest, step.z)
		if height - deepest <= hole.top + 0.15:
			hole.top = height
	for step in steps:
		if step.z < 0.1:
			continue
		var pieces: Array[Vector2] = [Vector2(step.x, step.y)]
		for hole: Hole in existing:
			var cut := Vector2(hole.at - hole.width * 0.5, hole.at + hole.width * 0.5)
			var left: Array[Vector2] = []
			for piece in pieces:
				if cut.y <= piece.x or cut.x >= piece.y:
					left.append(piece)
					continue
				if cut.x > piece.x:
					left.append(Vector2(piece.x, cut.x))
				if cut.y < piece.y:
					left.append(Vector2(cut.y, piece.y))
			pieces = left
		for piece in pieces:
			if piece.y - piece.x >= 0.1:
				_hole(wall, (piece.x + piece.y) * 0.5, piece.y - piece.x, height - step.z, height)


## Cascotes dentro: en una esquina de algunas habitaciones (no en recibidores, pasillos ni
## verandas: allí está la escalera o se entra), lejos de las puertas y dejando paso.
func _rubble(ruined: bool) -> void:
	var serial := 0
	for room in _layout.rooms:
		if room.is_hall and room.room_id != "L0_veranda":
			continue
		var pieces := _rng.randi_range(1, 2) if ruined and _rng.randf() < 0.75 else (1 if _rng.randf() < 0.3 else 0)
		for piece in pieces:
			var size := Vector3(snappedf(_rng.randf_range(0.8, 1.5), 0.05), snappedf(_rng.randf_range(0.35, 0.8), 0.05),
				snappedf(_rng.randf_range(0.7, 1.3), 0.05))
			var rect := room.rect
			if rect.size.x - size.x - WALL_THICKNESS < FURNITURE_PASSAGE or rect.size.y - size.z - WALL_THICKNESS < FURNITURE_PASSAGE:
				continue
			var inset := WALL_THICKNESS * 0.5 + FURNITURE_WALL_GAP
			var first := _rng.randi_range(0, 3)
			for attempt in 4:
				var corner := (first + attempt) % 4
				var x := rect.position.x + inset + size.x * 0.5 if corner % 2 == 0 else rect.end.x - inset - size.x * 0.5
				var z := rect.position.y + inset + size.z * 0.5 if corner < 2 else rect.end.y - inset - size.z * 0.5
				var center := Vector3(x, room.level * FLOOR_HEIGHT, z)
				if not _furniture_clear(center, true) or _overlaps_furniture(center, size, room.level) or _near_stairs(center, size):
					continue
				var rubble := FurnitureSpec.new()
				serial += 1
				rubble.furniture_id = "Rubble%02d" % serial
				rubble.level = room.level
				rubble.center = center
				rubble.size = size
				_layout.furniture.append(rubble)
				break


func _near_stairs(center: Vector3, size: Vector3) -> bool:
	var mine := Rect2(center.x - size.x * 0.5, center.z - size.z * 0.5, size.x, size.z).grow(STAIR_CLEAR)
	for stair in _layout.stairs:
		if mine.intersects(stair.hole()):
			return true
	return false


## Escombros fuera, junto a las fachadas de la planta baja, lejos de las puertas y brechas (en una
## casa dañada, pocos y bajos: tejas, cristales y revoque).
func _debris(count: int, ruined: bool = true) -> void:
	var rect := _footprint(0)
	var serial := 0
	for i in count:
		for attempt in 8:
			var size := Vector3(snappedf(_rng.randf_range(0.8, 2.0), 0.05), snappedf(_rng.randf_range(0.3, 0.9), 0.05),
				snappedf(_rng.randf_range(0.6, 1.4), 0.05))
			if not ruined:
				size = Vector3(size.x * 0.7, 0.25, size.z * 0.7)
			var side := _rng.randi_range(0, 3)
			var reach := _rng.randf_range(DEBRIS_REACH.x, DEBRIS_REACH.y)
			var along := _rng.randf()
			var center: Vector3
			match side:
				0: center = Vector3(lerpf(rect.position.x, rect.end.x, along), 0, rect.position.y - WALL_THICKNESS - reach - size.z * 0.5)
				1: center = Vector3(lerpf(rect.position.x, rect.end.x, along), 0, rect.end.y + WALL_THICKNESS + reach + size.z * 0.5)
				2: center = Vector3(rect.position.x - WALL_THICKNESS - reach - size.x * 0.5, 0, lerpf(rect.position.y, rect.end.y, along))
				_: center = Vector3(rect.end.x + WALL_THICKNESS + reach + size.x * 0.5, 0, lerpf(rect.position.y, rect.end.y, along))
			var clear := true
			for portal in _layout.portals:
				if portal.center.y < 0.01 and Vector2(portal.center.x - center.x, portal.center.z - center.z).length() < DEBRIS_PORTAL_CLEARANCE:
					clear = false
			if not clear or _overlaps_furniture(center, size, 0):
				continue
			var debris := FurnitureSpec.new()
			serial += 1
			debris.furniture_id = "Debris%02d" % serial
			debris.level = 0
			debris.center = center
			debris.size = size
			_layout.furniture.append(debris)
			break

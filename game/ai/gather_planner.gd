class_name GatherPlanner
extends RefCounted

## JUG-038 (D221): destinos para agruparse a cubierto sin tomar posiciones (el clic derecho del
## jugador junto a una cobertura o dentro de un edificio). No reserva puestos ni da postura: es
## un MOVE con otros destinos; los soldados quedan libres para la siguiente orden. Ctrl + clic
## derecho sigue siendo tomar posiciones (OCCUPY_COVER_LINE).
## - Junto a una cobertura: en la cara que los tapa de las amenazas conocidas (`threat_front`)
##   o, sin ellas, en la del clic (D126), en los sitios más cercanos al clic, un poco más atrás
##   que un puesto (BACKOFF) y sin pisar los puestos que otros tienen reservados.
## - Dentro de una habitación: en una rejilla del suelo, apartados de la vista de sus portales
##   abiertos (huecos y puertas tumbadas). Un sitio está a la vista si algún punto de fuera de
##   un portal (`_viewpoints`) lo ve por él, y se evita también quedar a menos de PORTAL_CLEARANCE
##   del marco. Primero los que no se ven, cerca del clic.
## Vacío si no hay sitio para todos: el dispatcher usa entonces la formación de siempre.

## Cuánto más atrás de un puesto (m) se queda quien solo se agrupa.
const BACKOFF: float = 0.3
## Distancia mínima entre dos sitios (m), la de dos puestos seguidos.
const SPACING: float = 0.75
## Si no caben en una fila junto a la cara, otra fila detrás (m entre filas), hasta MAX_ROWS.
const ROW_DEPTH: float = 0.8
const MAX_ROWS: int = 3
const COVER_SEARCH_RADIUS: float = 6.0
## Rejilla de la habitación (m) y margen a las paredes (m, desde su línea media).
const ROOM_CELL: float = 0.5
const ROOM_MARGIN: float = 0.6
## Puntos de fuera desde los que se mira por cada portal: a esta distancia y desplazados a lo
## largo del marco (m).
const VIEW_DISTANCE: float = 4.0
const VIEW_SPREAD: float = 2.0
const EYE_HEIGHT: float = 1.6
## Altura del pecho del que se agrupa (m): lo que se ve de él.
const CHEST_HEIGHT: float = 1.2
## Margen a los lados del pecho (m): medio ancho de hombros más la tolerancia con que se llega a
## un sitio de un MOVE. Un sitio justo en el borde de la vista deja asomar el hombro, o el
## soldado se para un poco antes y queda a la vista.
const SHOULDER_HALF_WIDTH: float = 0.2
const SIGHT_MARGIN: float = SHOULDER_HALF_WIDTH + Locomotion.ARRIVE_DISTANCE
const WORLD_MASK: int = 1
const MAX_GROUND_OFFSET: float = 0.3
## Penalización (m) por cada punto de fuera que lo ve.
const EXPOSURE_PENALTY: float = 100.0
## Tampoco junto a un portal abierto (m desde su centro): es el embudo por donde se entra.
const PORTAL_CLEARANCE: float = 1.6
const PORTAL_PENALTY: float = 50.0


## Sitios para `count` soldados, o vacío. `others`: dónde están los demás soldados (no se
## agrupa encima de ellos).
static func plan(map: RID, space: PhysicsDirectSpaceState3D, cover: CoverService, buildings: Array[Building],
		actors: Array[Soldier], point: Vector3, count: int, others: Array[Vector3] = []) -> Array[Vector3]:
	for building in buildings:
		var room_id := building.room_at(point)
		if room_id != Building.OUTSIDE:
			return _in_room(map, space, building, room_id, point, count, others)
	if cover != null:
		return _behind_cover(map, cover, actors, point, count, others)
	return []


static func _behind_cover(map: RID, cover: CoverService, actors: Array[Soldier], point: Vector3,
		count: int, others: Array[Vector3]) -> Array[Vector3]:
	var member_ids := {}
	for unit in actors:
		member_ids[unit.entity_id] = true
	var front := SquadController.threat_front(actors)
	var candidates: Array[CoverCandidate] = []
	for candidate in cover.candidates_near(point, COVER_SEARCH_RADIUS):
		var holder := cover.holder_of(candidate.candidate_id)
		if not holder.is_empty() and not member_ids.has(holder):
			continue
		if front != Vector3.ZERO and not SquadController.faces_front(candidate, front):
			continue
		candidates.append(candidate)
	if candidates.is_empty():
		return []
	candidates.sort_custom(func(a: CoverCandidate, b: CoverCandidate) -> bool:
		return GroundMath.reach_distance(a.position, point) < GroundMath.reach_distance(b.position, point))
	# La cara: la del sitio más cercano al clic (con amenazas, ya solo las que tapan de ellas).
	# Primero su fila, luego las de detrás; si aún faltan, las demás caras, por cercanía.
	var face := candidates[0].surface_id
	var ordered: Array[CoverCandidate] = []
	for candidate in candidates:
		if candidate.surface_id == face:
			ordered.append(candidate)
	var spots: Array[Vector3] = []
	for row in MAX_ROWS:
		_fill_row(map, ordered, row, count, spots, others)
	if spots.size() < count:
		var rest: Array[CoverCandidate] = []
		for candidate in candidates:
			if candidate.surface_id != face:
				rest.append(candidate)
		for row in MAX_ROWS:
			_fill_row(map, rest, row, count, spots, others)
	return spots if spots.size() == count else ([] as Array[Vector3])


static func _fill_row(map: RID, candidates: Array[CoverCandidate], row: int, count: int, spots: Array[Vector3],
		others: Array[Vector3]) -> void:
	for candidate in candidates:
		if spots.size() == count:
			return
		var wanted := candidate.position + GroundMath.flat(candidate.normal).normalized() * (BACKOFF + row * ROW_DEPTH)
		var snapped := NavigationServer3D.map_get_closest_point(map, wanted)
		if GroundMath.reach_distance(snapped, wanted) > MAX_GROUND_OFFSET or _too_close(spots, snapped) \
				or _too_close(others, snapped):
			continue
		spots.append(snapped)


static func _in_room(map: RID, space: PhysicsDirectSpaceState3D, building: Building, room_id: String,
		point: Vector3, count: int, others: Array[Vector3]) -> Array[Vector3]:
	# JUG-320: un sitio con sus puestos dichos (el refugio): en ese orden, los que estén libres.
	if building.room_spots.has(room_id):
		return _on_spots(map, building, building.room_spots[room_id], count, others)
	var bounds := building.room(room_id).bounds
	var viewpoints := _viewpoints(building, room_id)
	var scored: Array[Dictionary] = []
	var x := bounds.position.x + ROOM_MARGIN
	while x <= bounds.end.x - ROOM_MARGIN + 0.001:
		var z := bounds.position.z + ROOM_MARGIN
		while z <= bounds.end.z - ROOM_MARGIN + 0.001:
			# JUG-072 (D257): a la altura del suelo de la habitación, y sólo lo que cae en ella (no en
			# la escalera de debajo ni en la otra planta).
			var cell := building.to_global(Vector3(x, bounds.position.y, z))
			var snapped := NavigationServer3D.map_get_closest_point(map, cell)
			if GroundMath.reach_distance(snapped, cell) <= MAX_GROUND_OFFSET and building.room_at(snapped) == room_id:
				var seen := exposure(space, viewpoints, snapped)
				var cost := GroundMath.reach_distance(snapped, point) + seen * EXPOSURE_PENALTY
				if _near_open_portal(building, room_id, snapped):
					cost += PORTAL_PENALTY
				scored.append({"spot": snapped, "cost": cost})
			z += ROOM_CELL
		x += ROOM_CELL
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cost"] < b["cost"])
	var spots: Array[Vector3] = []
	# JUG-075 (D259): sólo huecos a los que se llega desde el punto (no el de debajo de la escalera,
	# un trozo de navmesh suelto en la misma habitación).
	var anchor := NavigationServer3D.map_get_closest_point(map, point)
	for entry: Dictionary in scored:
		if spots.size() == count:
			break
		if not _too_close(spots, entry["spot"]) and not _too_close(others, entry["spot"]) \
				and FormationPlanner.is_reachable(map, anchor, entry["spot"]):
			spots.append(entry["spot"])
	return spots if spots.size() == count else ([] as Array[Vector3])


const FIXED_SPACING: float = 0.5


static func _on_spots(map: RID, building: Building, places: PackedVector3Array, count: int, others: Array[Vector3]) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for place in places:
		if spots.size() == count:
			break
		var wanted := building.to_global(place)
		var snapped := NavigationServer3D.map_get_closest_point(map, wanted)
		if GroundMath.reach_distance(snapped, wanted) > MAX_GROUND_OFFSET:
			continue
		var free := true
		for other in others:
			free = free and GroundMath.reach_distance(other, snapped) > FIXED_SPACING
		if free:
			spots.append(snapped)
	return spots if spots.size() == count else ([] as Array[Vector3])


## Puntos a la altura de los ojos desde los que se mira la habitación por sus portales abiertos
## (los cerrados son pared): al otro lado de cada uno, de frente y a los dos lados del marco.
static func _viewpoints(building: Building, room_id: String) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for portal_id in building.portals_of(room_id):
		if building.door_state(portal_id) == Building.DoorState.CLOSED:
			continue
		var portal := building.portal(portal_id)
		# Hacia fuera de la habitación: la normal apunta al lado `sides[1]`.
		var outward := portal.normal if portal.sides[0] == room_id else -portal.normal
		for offset in [-VIEW_SPREAD, 0.0, VIEW_SPREAD]:
			var local: Vector3 = portal.center + outward * VIEW_DISTANCE + portal.along() * offset + Vector3.UP * EYE_HEIGHT
			points.append(building.to_global(local))
	# JUG-059 (D243): también se ve por las ventanas al exterior, desde fuera.
	for window_id in building.windows_of(room_id):
		var window := building.window(window_id)
		if not window.sides.has(Building.OUTSIDE):
			continue
		for offset in [-VIEW_SPREAD, 0.0, VIEW_SPREAD]:
			var local: Vector3 = window.center + window.outward_from(room_id) * VIEW_DISTANCE + window.along() * offset \
				+ Vector3.UP * EYE_HEIGHT
			points.append(building.to_global(local))
	return points


static func _near_open_portal(building: Building, room_id: String, spot: Vector3) -> bool:
	for portal_id in building.portals_of(room_id):
		if building.door_state(portal_id) != Building.DoorState.CLOSED \
				and GroundMath.reach_distance(building.portal_center(portal_id), spot) < PORTAL_CLEARANCE:
			return true
	return false


## JUG-039 (D222): abanico de puntos de fuera, a los ojos, desde los que se mira por `portal_id`
## hacia `room_id`: a FAN_DISTANCE del centro del portal, a FAN_ANGLES de su normal. Para los
## puestos junto a una abertura (desde fuera se mira también en oblicuo, no solo de frente).
const FAN_DISTANCE: float = 6.0
const FAN_ANGLES: Array[float] = [0.0, 0.436, -0.436, 0.698, -0.698]


static func portal_fan(building: Building, portal_id: String, room_id: String) -> Array[Vector3]:
	var portal := building.portal(portal_id)
	var outward := portal.normal if portal.sides[0] == room_id else -portal.normal
	var points: Array[Vector3] = []
	for angle in FAN_ANGLES:
		var local := portal.center + outward.rotated(Vector3.UP, angle) * FAN_DISTANCE + Vector3.UP * EYE_HEIGHT
		points.append(building.to_global(local))
	return points


## JUG-059 (D243): el mismo abanico desde fuera de una ventana (al exterior de `room_id`).
static func window_fan(building: Building, window_id: String, room_id: String) -> Array[Vector3]:
	var window := building.window(window_id)
	var outward := window.outward_from(room_id)
	var points: Array[Vector3] = []
	for angle in FAN_ANGLES:
		var local := window.center + outward.rotated(Vector3.UP, angle) * FAN_DISTANCE + Vector3.UP * EYE_HEIGHT
		points.append(building.to_global(local))
	return points


## Cuántos de `viewpoints` ven el pecho de quien está en `spot`, o algo a `margin` a sus lados
## (de través a la línea de vista); solo el mundo tapa. Para un soldado ya parado basta
## SHOULDER_HALF_WIDTH.
static func exposure(space: PhysicsDirectSpaceState3D, viewpoints: Array[Vector3], spot: Vector3,
		margin: float = SIGHT_MARGIN) -> int:
	var seen := 0
	var chest := spot + Vector3.UP * CHEST_HEIGHT
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = WORLD_MASK
	for viewpoint in viewpoints:
		var across := GroundMath.flat(chest - viewpoint).normalized().cross(Vector3.UP) * margin
		ray.from = viewpoint
		for side in 3:
			ray.to = chest + across * (0.0 if side == 0 else (1.0 if side == 1 else -1.0))
			if space.intersect_ray(ray).is_empty():
				seen += 1
				break
	return seen


static func _too_close(spots: Array[Vector3], spot: Vector3) -> bool:
	for other in spots:
		if GroundMath.reach_distance(other, spot) < SPACING:
			return true
	return false

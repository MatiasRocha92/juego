class_name DefensePlanner
extends RefCounted

## JUG-077 (F6-7): qué vigila cada defensor de un edificio y desde qué habitación. Solo datos, de la
## forma de cada edificio (D262: nada pensado para una casa concreta).
## JUG-078 (D265): el usuario: «que se concentren en las entradas principales, escaleras si no hay
## nadie abajo controlando la entrada y si o si las ventanas»; las puertas interiores no se vigilan
## (dentro solo están ellos). Lo que hay que vigilar son «vigías» (Watch):
## - cada puerta o hueco a la calle ("portal:<id>"), desde la habitación de dentro: DOOR_VALUE;
## - las ventanas a la calle de una habitación que dan al mismo lado, juntas ("window:<id>", una
##   clave por ventana): WINDOW_VALUE por ventana (UPPER_WINDOW_FACTOR en plantas altas);
## - cada escalera ("stairs:<id>"), desde la habitación de arriba: STAIRS_VALUE, y solo si en las
##   plantas de debajo no hay ningún defensor (quien está abajo ya controla la entrada).
## Reparto voraz, un defensor cada vez: el vigía de más valor que quede libre (uno ya tomado vale
## REPEAT_FACTOR: refuerzo cuando ya está todo cubierto), menos SECOND_DEFENDER_PENALTY por cada
## defensor que ya tenga esa habitación; como mucho MAX_PER_ROOM por habitación (uno si es pequeña,
## SMALL_ROOM_AREA) y MAX_PER_WATCH por vigía. Empates: el orden de los vigías (el del edificio).
## Quien defiende una habitación también tiene en cuenta los demás vigías de ella (`room_keys`): el
## sitio que vigila la puerta y además una ventana puntúa más (SquadController.ROOM_WATCH_BONUS).
## Dentro de cada habitación, el sitio lo elige SquadController (`plan_room` con `defend`).
## JUG-093 (D281): el usuario: «algunos soldados se quedan en los pasillos quedando al descubierto en
## las puertas [...] se quedan en el embudo fatal. Quiero que cubran desde un lugar más seguro las
## entradas, [...] por sobre todo desde las ventanas hacia afuera». Por eso:
## - una puerta a la calle se cubre, si se puede, desde fuera de su línea: desde una ventana a la calle
##   del mismo lado (OVERWATCH_RANGE, preferida la planta baja), vigilando la llegada por fuera
##   ("approach:<id>", DOOR_APPROACH_VALUE); entonces vigilarla desde dentro vale poco
##   (DOOR_INSIDE_VALUE: solo con defensores de sobra);
## - si ninguna ventana la ve, se vigila desde dentro como antes (DOOR_VALUE), apartado del embudo
##   (SquadController._defensible);
## - las ventanas pesan más que una escalera o una puerta vista desde dentro (WINDOW_GROUP_VALUE la
##   primera de un lado, WINDOW_VALUE cada otra).

const MAX_PER_ROOM: int = 2
## Una habitación de menos de esto (m²) admite un solo defensor.
const SMALL_ROOM_AREA: float = 9.0
const DOOR_VALUE: float = 3.0
const DOOR_APPROACH_VALUE: float = 3.5
const DOOR_INSIDE_VALUE: float = 0.8
const STAIRS_VALUE: float = 2.0
const WINDOW_GROUP_VALUE: float = 2.5
const WINDOW_VALUE: float = 0.5
const UPPER_WINDOW_FACTOR: float = 0.8
## Una ventana cubre la llegada a una puerta del mismo lado a menos de esto (m, en planta).
const OVERWATCH_RANGE: float = 9.0
## Al elegir la ventana: cada planta por encima de la baja cuenta como estos metros más lejos.
const OVERWATCH_LEVEL_PENALTY: float = 4.0
const REPEAT_FACTOR: float = 0.3
const MAX_PER_WATCH: int = 2
const SECOND_DEFENDER_PENALTY: float = 1.0
## Ventanas de una habitación cuya dirección hacia fuera difiere menos que esto (coseno) dan al mismo
## lado.
const SAME_SIDE_DOT: float = 0.7


## Lo que vigila un defensor: su habitación y las claves de las entradas (en el orden de
## SquadController._entry_threats). `stairs_level`: la planta de abajo de la escalera (-1 si no es
## una escalera).
class Watch:
	extends RefCounted
	var room_id: String = ""
	var keys: Array[String] = []
	var value: float = 0.0
	var stairs_level: int = -1


## Un Watch por defensor (como mucho `count`; menos si no caben), en orden de preferencia.
static func plan(building: Building, count: int) -> Array[Watch]:
	var watches := watches_of(building)
	var capacity := _capacities(building)
	var reachable := depths(building)
	var per_room: Dictionary = {}
	var per_watch: Dictionary = {}
	var levels: Dictionary = {}
	var result: Array[Watch] = []
	for i in count:
		var best: Watch = null
		var best_score := -INF
		for index in watches.size():
			var watch := watches[index]
			var taken := int(per_watch.get(index, 0))
			if not reachable.has(watch.room_id) or taken >= MAX_PER_WATCH \
					or int(per_room.get(watch.room_id, 0)) >= int(capacity.get(watch.room_id, 0)):
				continue
			if watch.stairs_level >= 0 and defended_below(levels, watch.stairs_level + 1):
				continue
			var score := watch.value * (1.0 if taken == 0 else REPEAT_FACTOR) \
				- int(per_room.get(watch.room_id, 0)) * SECOND_DEFENDER_PENALTY
			if score > best_score:
				best = watch
				best_score = score
		if best == null:
			break
		var chosen := watches.find(best)
		per_watch[chosen] = int(per_watch.get(chosen, 0)) + 1
		per_room[best.room_id] = int(per_room.get(best.room_id, 0)) + 1
		levels[building.room(best.room_id).level] = true
		result.append(best)
	return result


## Alguna planta por debajo de `level` tiene defensores (`levels`: planta -> true): quien está abajo
## controla la entrada y la escalera no hace falta vigilarla desde arriba.
static func defended_below(levels: Dictionary, level: int) -> bool:
	for defended: int in levels:
		if defended < level:
			return true
	return false


## Todos los vigías del edificio, en el orden de sus habitaciones y portales.
static func watches_of(building: Building) -> Array[Watch]:
	var result: Array[Watch] = []
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS:
			var a := building.room(portal.sides[0])
			var b := building.room(portal.sides[1])
			if a == null or b == null or a.level == b.level:
				continue
			var head := a if a.level > b.level else b
			var stairs := Watch.new()
			stairs.room_id = head.room_id
			stairs.keys.append("stairs:" + portal_id)
			stairs.value = STAIRS_VALUE
			stairs.stairs_level = mini(a.level, b.level)
			result.append(stairs)
		elif portal.sides.has(Building.OUTSIDE):
			var inside := building.other_side(portal_id, Building.OUTSIDE)
			if building.room(inside) == null:
				continue
			var overwatch := overwatch_room(building, portal_id)
			if not overwatch.is_empty():
				var approach := Watch.new()
				approach.room_id = overwatch
				approach.keys.append("approach:" + portal_id)
				approach.value = DOOR_APPROACH_VALUE
				result.append(approach)
			var door := Watch.new()
			door.room_id = inside
			door.keys.append("portal:" + portal_id)
			door.value = DOOR_VALUE if overwatch.is_empty() else DOOR_INSIDE_VALUE
			result.append(door)
	for room_id in building.room_ids():
		var groups: Array[Watch] = []
		var facing: Array[Vector3] = []
		for window_id in building.windows_of(room_id):
			var window := building.window(window_id)
			if not window.sides.has(Building.OUTSIDE):
				continue
			var outward := window.outward_from(room_id)
			var group: Watch = null
			for i in groups.size():
				if facing[i].dot(outward) >= SAME_SIDE_DOT:
					group = groups[i]
			if group == null:
				group = Watch.new()
				group.room_id = room_id
				groups.append(group)
				facing.append(outward)
			group.keys.append("window:" + window_id)
			group.value += (WINDOW_GROUP_VALUE if group.keys.size() == 1 else WINDOW_VALUE) \
				* (1.0 if building.room(room_id).level == 0 else UPPER_WINDOW_FACTOR)
		result.append_array(groups)
	return result


## JUG-093 (D281): la habitación desde cuya ventana a la calle se cubre la llegada a la puerta a la
## calle `portal_id` ("" si ninguna): una ventana del mismo lado (SAME_SIDE_DOT) a menos de
## OVERWATCH_RANGE de la puerta; la más cercana, contando OVERWATCH_LEVEL_PENALTY por planta.
## Puede ser la habitación de la propia puerta, si tiene esa ventana: el defensor va a la ventana,
## no al hueco.
static func overwatch_room(building: Building, portal_id: String) -> String:
	var portal := building.portal(portal_id)
	if portal == null or not portal.sides.has(Building.OUTSIDE):
		return ""
	var inside := building.other_side(portal_id, Building.OUTSIDE)
	var door_out := portal.normal if portal.sides[0] == inside else -portal.normal
	var best := ""
	var best_cost := INF
	for room_id in building.room_ids():
		var room := building.room(room_id)
		for window_id in building.windows_of(room_id):
			var window := building.window(window_id)
			if not window.sides.has(Building.OUTSIDE) or window.outward_from(room_id).dot(door_out) < SAME_SIDE_DOT:
				continue
			var distance := Vector2(window.center.x - portal.center.x, window.center.z - portal.center.z).length()
			if distance > OVERWATCH_RANGE:
				continue
			var cost := distance + room.level * OVERWATCH_LEVEL_PENALTY
			if cost < best_cost:
				best_cost = cost
				best = room_id
	return best


## Las claves de todos los vigías de `room_id` (lo que tiene en cuenta quien la defiende, además del
## suyo), sin la escalera si `skip_stairs`.
static func room_keys(building: Building, room_id: String, skip_stairs: bool) -> Array[String]:
	var keys: Array[String] = []
	for watch in watches_of(building):
		if watch.room_id == room_id and not (skip_stairs and watch.stairs_level >= 0):
			keys.append_array(watch.keys)
	return keys


static func _capacities(building: Building) -> Dictionary:
	var capacity: Dictionary = {}
	for room_id in building.room_ids():
		var size := building.room(room_id).bounds.size
		capacity[room_id] = 1 if size.x * size.z < SMALL_ROOM_AREA else MAX_PER_ROOM
	return capacity


## room_id -> portales que hay que cruzar desde fuera (1: la de la entrada). Las que no se
## alcanzan no están.
static func depths(building: Building) -> Dictionary:
	var depth: Dictionary = {Building.OUTSIDE: 0}
	var frontier: Array[String] = [Building.OUTSIDE]
	while not frontier.is_empty():
		var next: Array[String] = []
		for current in frontier:
			for portal_id in building.portals_of(current):
				var beyond := building.other_side(portal_id, current)
				if not depth.has(beyond):
					depth[beyond] = int(depth[current]) + 1
					next.append(beyond)
		frontier = next
	depth.erase(Building.OUTSIDE)
	return depth

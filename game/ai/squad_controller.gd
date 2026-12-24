class_name SquadController
extends Node

## Tácticas de escuadrón (RTS-003, etapa 3). El escuadrón son las unidades de la orden; no
## hay un objeto de escuadrón persistente. Solo planifica: el dispatcher reserva y mueve.
##
## Ocupar una línea de cobertura: los candidatos a ≤ `search_radius` del punto que estén
## libres o sean de algún miembro se reparten uno por miembro. Cada par miembro-puesto se
## puntúa con CoverEvaluator y la memoria de ese miembro, y se asigna el mejor par global,
## uno a uno. Al puntuar, los puestos ya asignados cuentan como ocupados: cruzar por
## delante de un compañero, o que la ruta de uno ya asignado pase por el puesto, suma
## congestión. Así el de un extremo va al extremo en lugar de cruzar la línea entera.
##
## Salto de un avance (RTS-004): la línea es la primera fila de coberturas que acerca al
## elemento al destino al menos MIN_BOUND_PROGRESS sin pasar de MAX_BOUND_DISTANCE; cerca
## del destino, la línea del destino. El reparto es el mismo.
##
## Frente (D123). Un salto va hacia terreno sin explorar: solo valen los puestos que cubren
## del frente del avance, con la cobertura entre el puesto y la dirección del avance
## (`faces_front`). Con enemigo conocido de otro lado, el avance se pone a cubierto de él y
## sigue con ese frente (`plan_react`, `threat_front`, D126). La línea de cobertura que pide el
## jugador no tiene frente: él elige el lado (D126).
##
## Binomios (D129, doc 14): el salto de una pareja admite reglas (`BoundRules`) que pone
## BoundingAdvance: desde dónde se mide el salto, qué sitios valen (apoyo mutuo, no pasar a la
## vanguardia), separarse de las otras parejas, no separarse entre ellos y no cruzar por delante
## de quien cubre.

const NO_COVER_NEAR: String = "no hay coberturas cerca de ese punto"
const NO_FREE_POST: String = "no queda puesto libre en esa línea"
const NO_ROUTE: String = "no hay ruta hasta ningún puesto de esa línea"
## JUG-077: defender un edificio: no caben más defensores (habitaciones llenas).
const NO_DEFENSE_ROOM: String = "no queda habitación libre que defender en esa casa"
## JUG-077 (F6-7): amenazas probables de un defensor en cada portal de su habitación: en el hueco
## (justo del otro lado) y a esta distancia más allá (m), de frente y a ±PROBABLE_ANGLE.
const DEFEND_DOORWAY_OFFSET: float = 0.3
const DEFEND_ENTRY_DISTANCE: float = 2.0
## JUG-077: un defensor no se pone en el hueco de una puerta (el «embudo fatal»): ni a menos de esto
## (m) del plano del marco a lo ancho del hueco más este margen a cada lado.
const DEFEND_DOORWAY_DEPTH: float = 0.9
const DEFEND_DOORWAY_MARGIN: float = 0.3
## JUG-078 (D265): ni a menos de esto (m) del centro de una puerta a la calle: cerca del marco, quien
## entra con el fusil al hombro dispara antes (HD-03, semilla 1: abatido a 1 m sin verlo venir; a
## 2 m, igual); desde el fondo hay tiempo de verlo cruzar el hueco.
const DEFEND_DOOR_STANDOFF: float = 3.0
## …salvo para vigilar una entrada que solo se ve desde más cerca: hasta esto.
const DEFEND_DOOR_STANDOFF_MIN: float = 1.5
## JUG-093 (D281): embudo fatal de una puerta a la calle: hacia dentro, hasta DEFEND_FUNNEL_DEPTH
## (m), la franja del ancho del hueco más DEFEND_FUNNEL_MARGIN a cada lado, que se abre
## DEFEND_FUNNEL_SPREAD m a cada lado por metro (≈ 15°): desde fuera, quien llega a la puerta ve y
## dispara ahí antes de entrar. Un defensor no se pone ahí; vigila la puerta en oblicuo, desde un
## rincón, o la llegada desde una ventana. Si en la habitación no queda ningún sitio, el embudo se
## estrecha a la franja del hueco (spread 0).
const DEFEND_FUNNEL_DEPTH: float = 12.0
const DEFEND_FUNNEL_MARGIN: float = 0.4
const DEFEND_FUNNEL_SPREAD: float = 0.27
## JUG-093 (D281): la llegada a una puerta a la calle vista desde una ventana ("approach:<id>"):
## puntos de fuera, de frente a esta distancia (m) y en abanico más lejos.
const DEFEND_APPROACH_NEAR: float = 4.0
const DEFEND_APPROACH_FAR: float = 7.0
const DEFEND_APPROACH_ANGLE: float = 0.52
const NO_COVER_AHEAD: String = "no hay coberturas que cubran hacia el destino a distancia de un salto"
const NO_FRONT_COVER: String = "no hay puestos que cubran hacia el destino en esa línea"
## JUG-060 (D244): tomar posiciones en una habitación. Amenazas probables sin amenazas conocidas:
## puntos de fuera de cada abertura, a esta distancia (m) y de frente y a ±este ángulo (rad, 40°).
const PROBABLE_DISTANCE: float = 6.0
const PROBABLE_ANGLE: float = 0.698
## JUG-074: la amenaza probable de una escalera, también este paso más allá de su otro extremo (m).
const STAIRS_THREAT_STEP: float = 1.0
## Cuántas amenazas recordadas del escuadrón se tienen en cuenta.
const MAX_SQUAD_THREATS: int = 6
## Lo que suma vigilar una abertura que aún no vigila nadie (seguridad en 360°). Con 0,4 se prefiere
## cubrir otra abertura a un sitio algo mejor en la misma (una pared alta con asomo vale 1,25).
const ROOM_WATCH_BONUS: float = 0.4
## JUG-078 (D265): defendiendo, cada entrada sin vigilar pesa más que un sitio algo mejor: dos en el
## pasillo vigilaban la misma puerta y la de atrás quedaba sin nadie (HD-05, semilla 7).
const DEFEND_WATCH_BONUS: float = 1.5
## Un puesto cubre del frente si su cobertura queda a ≤ 60° de la dirección del avance.
const FRONT_MIN_DOT: float = 0.5
## Reagrupar antes de un avance (D124): hasta esta distancia del escuadrón…
const MAX_RALLY_DISTANCE: float = 25.0
## …y sin alejarse del destino más que esto.
const MAX_RALLY_RETREAT: float = 3.0
## Ponerse a cubierto ante el enemigo durante un avance (D126): hasta esta distancia.
const MAX_REACT_DISTANCE: float = 15.0
## Un clic a esta distancia o menos de un puesto es sobre esa cobertura (D124).
const COVER_SNAP_RADIUS: float = 2.0
## Sitios de más en una línea por si alguno no tiene ruta (D125).
const LINE_SLACK: int = 2
## Un salto acerca al destino al menos esto (si no, no es avanzar)…
const MIN_BOUND_PROGRESS: float = 5.0
## …y no lleva a un puesto a más de esto del elemento (un salto es corto).
const MAX_BOUND_DISTANCE: float = 20.0
## Profundidad de una fila: puestos cuyo avance difiere menos que esto de la primera.
const BOUND_LINE_DEPTH: float = 3.0
## Separación preferida entre parejas (D129, doc 14 §3)…
const PAIR_SPACING: float = 10.0
## …distancia a partir de la cual los de una pareja se penalizan por separarse…
const PAIR_DISTANCE: float = 4.0
## …y cuánto resta cada metro de más.
const PAIR_PENALTY_PER_METER: float = 0.3
## Una ruta que cruza por delante de quien cubre resta esto por cada uno (D129)…
const LANE_PENALTY: float = 0.5
## …y su línea de fuego llega hasta aquí.
const LANE_LENGTH: float = 30.0
## Se cambian los puestos de dos miembros si así recorren al menos esto menos (D130).
const UNCROSS_MARGIN: float = 0.1


## Reglas del salto de un binomio (D129). Todo es opcional.
class BoundRules:
	## Desde dónde se mide el salto (INF: el centro de quien salta). En saltos alternos, la
	## pareja más adelantada: se salta por delante de ella.
	var origin: Vector3 = Vector3.INF
	## Filtro de sitios (apoyo mutuo, no pasar a la vanguardia).
	var keep: Callable = Callable()
	## Puestos de las otras parejas: se prefieren sitios a ≥ PAIR_SPACING de ellos.
	var spread_from: Array[Vector3] = []
	## Quienes cubren: no se cruza por delante de ellos, hacia `lane_front`.
	var lanes_from: Array[Vector3] = []
	var lane_front: Vector3 = Vector3.ZERO
	## Los de la pareja, juntos.
	var cohesion: bool = false

var _cover: CoverService
var _weights: CoverWeights
var _map: RID
var _soldiers: Array[Soldier] = []
## Rayos del último `plan_room` al medir los sitios (para medir el coste).
var last_room_rays: int = 0


func setup(cover: CoverService, weights: CoverWeights) -> void:
	_cover = cover
	_weights = weights


func set_navigation_map(map: RID) -> void:
	_map = map


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	soldier.tree_exiting.connect(func() -> void: _soldiers.erase(soldier))


## Reparte los puestos libres de la línea más cercana a `center` entre `actors`, que deben
## estar vivos y ser del mismo bando. Determinista: los empates se resuelven por ID.
## Es la orden del jugador (D126): él elige el lado. No se prefiere ningún frente; los sitios
## salen primero de la cara más cercana a `center` (`_nearest_covers`), aunque dé al enemigo.
func plan_cover_line(actors: Array[Soldier], center: Vector3) -> CoverLinePlan:
	return _plan_cover_line(actors, center, Vector3.ZERO, false)


## JUG-039 (D222) y JUG-060 (D244): tomar posiciones dentro de una habitación (Ctrl + clic derecho
## dentro de un edificio). Sin puestos fijos: vale cualquier sitio de cobertura de la habitación
## (junto a los marcos de puertas y ventanas, tras los alféizares y los muebles, en las esquinas) y
## la IA elige el mejor según de dónde viene el enemigo. El usuario: «elimina los puestos, que usen
## toda la cobertura segun de donde estaban viendo los enemigos [...] quiero que se pueda poner
## donde sea que sea mejor».
## - Amenazas: las que recuerda el escuadrón (`_squad_threats`); sin ninguna, las probables:
##   puntos de fuera frente a cada abertura al exterior (`_probable_threats`), de frente y en
##   oblicuo, por donde llegaría.
## - Cada sitio se puntúa como la cobertura autónoma (CoverEvaluator: protección + oportunidad de
##   tiro, también asomándose, − ruta − exposición del recorrido − congestión). Protección y
##   oportunidad se miden una vez por sitio: las amenazas son las mismas para todos.
## - Seguridad en 360°: ROOM_WATCH_BONUS por cada abertura al exterior que el sitio vigila (tiene
##   línea de tiro hacia fuera de ella, desde el sitio o asomándose) y que aún no vigila nadie.
## - Nadie a menos de CoverService.BODY_CLEARANCE de otro.
## - Una ruta que, ya dentro de la habitación, sale de ella no vale (`_leaves_room`): salvaguarda
##   por si un sitio tras un mueble quedara más cerca dando la vuelta por fuera y por otra puerta
##   (en LabHouse no se ha visto).
## Quien no recibe sitio se rechaza (el dispatcher lo agrupa dentro, apartado).
## JUG-077 (F6-7): con `defend`, las amenazas probables son las del defensor (`_entry_threats`):
## por dónde entraría el enemigo en la habitación (cada puerta, hueco o escalera, y las ventanas
## al exterior); el mismo reparto elige esquinas a cubierto del hueco desde las que asomarse a él.
## JUG-078 (D265): con `watch_keys` (claves de `_entry_threats`, en orden de preferencia), solo esas
## entradas: las puertas interiores y lo que ya vigila otro no cuentan.
func plan_room(actors: Array[Soldier], building: Building, room_id: String, defend: bool = false,
		watch_keys: Array[String] = []) -> CoverLinePlan:
	var members := _sorted(actors)
	var member_ids := _ids_of(members)
	var bounds := building.room(room_id).bounds
	var center := building.to_global(bounds.get_center())
	var reach := Vector2(bounds.size.x, bounds.size.z).length() * 0.5 + 1.0
	var line: Array[CoverCandidate] = []
	var nearby := _cover.candidates_near(center, reach)
	for candidate in nearby:
		if building.room_at(candidate.position) == room_id and _is_free_for(candidate, member_ids) \
				and (not defend or _defensible(building, room_id, candidate.position, DEFEND_DOOR_STANDOFF_MIN)):
			line.append(candidate)
	if defend and line.is_empty():
		# JUG-093: todo en el embudo (un pasillo estrecho de frente a la puerta): solo la franja del hueco.
		for candidate in nearby:
			if building.room_at(candidate.position) == room_id and _is_free_for(candidate, member_ids) \
					and _defensible(building, room_id, candidate.position, DEFEND_DOOR_STANDOFF_MIN, 0.0):
				line.append(candidate)
	if line.is_empty():
		return _plan_line(members, member_ids, line, NO_COVER_NEAR)
	var openings := _entry_threats(building, room_id) if defend else _probable_threats(building, room_id)
	if defend and not watch_keys.is_empty():
		var kept: Dictionary = {}
		for key in watch_keys:
			if openings.has(key):
				kept[key] = openings[key]
		if not kept.is_empty():
			openings = kept
	var threats := _squad_threats(members)
	if threats.is_empty():
		for key: String in openings:
			threats.append_array(openings[key])
	var evaluator := CoverEvaluator.new(building.get_world_3d().direct_space_state, _map, _weights)
	var room := RoomScoring.new()
	room.building = building
	room.room_id = room_id
	room.threats = threats
	if defend:
		room.watch_bonus = DEFEND_WATCH_BONUS
	for candidate in line:
		var place := CoverEvaluation.new()
		place.protection = evaluator.protection_at(candidate.position, threats)
		evaluator.set_opportunity(place, candidate.position, candidate.peek_positions, threats)
		room.places[candidate.candidate_id] = place
		var watches: Array[String] = []
		for key: String in openings:
			if _watches(evaluator, candidate, openings[key]):
				watches.append(key)
		room.watches[candidate.candidate_id] = watches
	last_room_rays = evaluator.rays
	# JUG-078 (D265): defendiendo, si algún sitio vigila alguna de sus entradas, solo esos (un
	# defensor que no ve ninguna no defiende nada).
	# Más cerca de una puerta a la calle que DEFEND_DOOR_STANDOFF (hasta DEFEND_DOOR_STANDOFF_MIN),
	# solo si vigila una entrada que no vigila ningún sitio más apartado (en un pasillo largo, la
	# puerta del fondo solo se ve desde cerca de ella: HD-05, semilla 7).
	if defend:
		var far_keys: Dictionary = {}
		var far: Dictionary = {}
		for candidate in line:
			if _defensible(building, room_id, candidate.position):
				far[candidate.candidate_id] = true
				for key: String in room.watches[candidate.candidate_id]:
					far_keys[key] = true
		var kept: Array[CoverCandidate] = []
		for candidate in line:
			var needed := far.has(candidate.candidate_id)
			for key: String in room.watches[candidate.candidate_id]:
				needed = needed or not far_keys.has(key)
			if needed:
				kept.append(candidate)
		line = kept
	# Y mejor si la ven sin asomarse (desde el puesto mismo): asomado y vuelto, tarda en disparar.
	if defend:
		var watching: Array[CoverCandidate] = []
		var direct: Array[CoverCandidate] = []
		for candidate in line:
			var keys: Array = room.watches[candidate.candidate_id]
			if keys.is_empty():
				continue
			watching.append(candidate)
			for key: String in keys:
				if evaluator.opportunity_at(candidate.position, openings[key]) > 0.0:
					direct.append(candidate)
					break
		if direct.size() >= members.size():
			line = direct
		elif not watching.is_empty():
			line = watching
	var plan := _plan_line(members, member_ids, line, NO_COVER_NEAR, null, room)
	if defend:
		_choose_watches(plan, room, openings, watch_keys)
	return plan


## JUG-077 (F6-7): sitio de `room_id` donde puede ponerse un defensor: ni en la escalera ni en el
## hueco de una puerta (JUG-078: ni pegado a una puerta a la calle, DEFEND_DOOR_STANDOFF, ni en la
## salida de una escalera).
static func _defensible(building: Building, room_id: String, point: Vector3,
		standoff: float = DEFEND_DOOR_STANDOFF, funnel_spread: float = DEFEND_FUNNEL_SPREAD) -> bool:
	if RoomClearing._on_stairs(building, point) or RoomClearing.blocks_stairs_exit(building, point, true):
		return false
	var local := building.to_local(point)
	for portal_id in building.portals_of(room_id):
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS:
			continue
		var offset := Vector3(local.x - portal.center.x, 0.0, local.z - portal.center.z)
		if portal.sides.has(Building.OUTSIDE):
			if offset.length() < standoff:
				return false
			# JUG-093 (D281): ni en el embudo fatal.
			var inward := -portal.normal if portal.sides[0] == room_id else portal.normal
			var depth := offset.dot(inward)
			if depth > 0.0 and depth < DEFEND_FUNNEL_DEPTH and absf(offset.dot(portal.along())) \
					< portal.width * 0.5 + DEFEND_FUNNEL_MARGIN + depth * funnel_spread:
				return false
		if absf(offset.dot(portal.normal)) < DEFEND_DOORWAY_DEPTH \
				and absf(offset.dot(portal.along())) < portal.width * 0.5 + DEFEND_DOORWAY_MARGIN:
			return false
	return true


## JUG-077: la entrada que vigila cada puesto del plan (puertas y escaleras antes que ventanas;
## JUG-078: en el orden de `preferred`, si lo hay): cada entrada, por orden, para uno de los que
## pueden vigilarla (el de menos alternativas); los demás, la primera de las suyas; quien no ve
## ninguna, mira hacia la primera. El punto es el primero de sus amenazas (el hueco de la puerta,
## el otro extremo de la escalera).
static func _choose_watches(plan: CoverLinePlan, room: RoomScoring, openings: Dictionary,
		preferred: Array[String] = []) -> void:
	var order: Array[String] = preferred.duplicate()
	if order.is_empty():
		for key: String in openings:
			if not key.begins_with("window:"):
				order.append(key)
		for key: String in openings:
			if key.begins_with("window:"):
				order.append(key)
	var options: Dictionary = {}
	var ids: Array[String] = []
	for entity_id: String in plan.assignments:
		var evaluation: CoverEvaluation = plan.assignments[entity_id]
		var keys: Array[String] = []
		for key: String in order:
			if (room.watches.get(evaluation.candidate_id, []) as Array).has(key):
				keys.append(key)
		options[entity_id] = keys
		ids.append(entity_id)
	ids.sort()
	var chosen: Dictionary = {}
	# JUG-078: primero cada entrada (en orden de preferencia) para uno que pueda vigilarla, el que
	# menos alternativas tenga; así no vigilan dos la misma puerta dejando otra sin nadie.
	for key in order:
		var best := ""
		for entity_id in ids:
			if chosen.has(entity_id) or not (options[entity_id] as Array).has(key):
				continue
			if best.is_empty() or (options[entity_id] as Array).size() < (options[best] as Array).size():
				best = entity_id
		if not best.is_empty():
			chosen[best] = key
	for entity_id in ids:
		var keys: Array = options[entity_id]
		if not chosen.has(entity_id) and not keys.is_empty():
			chosen[entity_id] = keys[0]
		elif not chosen.has(entity_id) and not order.is_empty() and openings.has(order[0]):
			# No vigila ninguna desde su sitio: al menos mira hacia la primera.
			chosen[entity_id] = order[0]
	for entity_id: String in chosen:
		var threats: Array = openings[chosen[entity_id]]
		plan.watch_points[entity_id] = (threats[0] as ThreatRecord).last_position


## JUG-077 (F6-7): defender `building`. JUG-078 (D265): DefensePlanner da lo que vigila cada uno
## (puertas a la calle, ventanas, escalera si abajo no hay nadie) y su habitación; a cada vigía va el
## más cercano de los que quedan. Cada grupo toma sitio en su habitación (`plan_room` con `defend`)
## mirando sus vigías primero y luego los demás de la habitación (`DefensePlanner.room_keys`; la
## escalera solo si la planta de abajo no tiene defensores). Quien no tuvo sitio prueba en las demás
## habitaciones con vigías, de más a menos valor; quien no cabe se rechaza.
func plan_defense(actors: Array[Soldier], building: Building) -> CoverLinePlan:
	var plan := CoverLinePlan.new()
	var watches := DefensePlanner.plan(building, actors.size())
	var remaining := _sorted(actors)
	var groups: Dictionary = {}
	var keys_of: Dictionary = {}
	var order: Array[String] = []
	var levels: Dictionary = {}
	for watch in watches:
		var room := building.room(watch.room_id)
		levels[room.level] = true
		var center := building.to_global(Vector3(room.bounds.get_center().x, room.bounds.position.y, room.bounds.get_center().z))
		var nearest: Soldier = null
		for unit in remaining:
			if nearest == null or GroundMath.reach_distance(unit.global_position, center) \
					< GroundMath.reach_distance(nearest.global_position, center):
				nearest = unit
		remaining.erase(nearest)
		if not groups.has(watch.room_id):
			groups[watch.room_id] = [] as Array[Soldier]
			keys_of[watch.room_id] = [] as Array[String]
			order.append(watch.room_id)
		(groups[watch.room_id] as Array[Soldier]).append(nearest)
		_append_new(keys_of[watch.room_id], watch.keys)
	var left_over: Array[Soldier] = remaining.duplicate()
	for room_id in order:
		var keys: Array[String] = keys_of[room_id]
		_append_new(keys, DefensePlanner.room_keys(building, room_id, DefensePlanner.defended_below(levels, building.room(room_id).level)))
		var part := plan_room(groups[room_id], building, room_id, true, keys)
		_merge_defense(plan, part)
		for unit: Soldier in groups[room_id]:
			if not part.assignments.has(unit.entity_id):
				left_over.append(unit)
	# Quien no tuvo sitio en su habitación (o no cupo), a la habitación con vigías de más valor que
	# aún no tiene defensores, uno a uno.
	for room_id in _rooms_by_watch_value(building):
		if left_over.is_empty():
			break
		if order.has(room_id):
			continue
		order.append(room_id)
		var unit: Soldier = left_over[0]
		var keys := DefensePlanner.room_keys(building, room_id, DefensePlanner.defended_below(levels, building.room(room_id).level))
		var part := plan_room([unit] as Array[Soldier], building, room_id, true, keys)
		if part.assignments.has(unit.entity_id):
			_merge_defense(plan, part)
			left_over.erase(unit)
	for unit in left_over:
		plan.assignments.erase(unit.entity_id)
		plan.rejections[unit.entity_id] = NO_DEFENSE_ROOM
	return plan


static func _append_new(into: Array[String], keys: Array[String]) -> void:
	for key in keys:
		if not into.has(key):
			into.append(key)


## Las habitaciones con algún vigía, de más a menos valor total (empates: el orden del edificio).
static func _rooms_by_watch_value(building: Building) -> Array[String]:
	var value: Dictionary = {}
	var rooms: Array[String] = []
	for watch in DefensePlanner.watches_of(building):
		if not value.has(watch.room_id):
			rooms.append(watch.room_id)
		value[watch.room_id] = float(value.get(watch.room_id, 0.0)) + watch.value
	var ranked := rooms.duplicate()
	ranked.sort_custom(func(a: String, b: String) -> bool:
		return value[a] > value[b] or (value[a] == value[b] and rooms.find(a) < rooms.find(b)))
	return ranked


static func _merge_defense(plan: CoverLinePlan, part: CoverLinePlan) -> void:
	plan.assignments.merge(part.assignments)
	plan.watch_points.merge(part.watch_points)
	plan.candidate_ids.append_array(part.candidate_ids)


## JUG-077 (F6-7): por dónde entraría el enemigo en `room_id`, para quien la defiende. Por cada
## portal: "stairs:<id>" (el otro extremo del tramo) o "portal:<id>" (en el hueco, del otro lado,
## y a DEFEND_ENTRY_DISTANCE más allá en abanico, en el suelo de la habitación); y las ventanas al
## exterior como en `_probable_threats`. Una puerta cerrada también cuenta: se tumba.
static func _entry_threats(building: Building, room_id: String) -> Dictionary:
	var result: Dictionary = {}
	var floor_y := building.room(room_id).bounds.position.y
	for portal_id in building.portals_of(room_id):
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS:
			result["stairs:" + portal_id] = _stairs_threats(building, portal, room_id)
			continue
		var outward := portal.normal if portal.sides[0] == room_id else -portal.normal
		var doorway := Vector3(portal.center.x, floor_y, portal.center.z)
		var threats: Array[ThreatRecord] = []
		var points: Array[Vector3] = [doorway + outward * DEFEND_DOORWAY_OFFSET]
		for angle in [0.0, PROBABLE_ANGLE, -PROBABLE_ANGLE]:
			points.append(doorway + outward.rotated(Vector3.UP, angle) * DEFEND_ENTRY_DISTANCE)
		for point in points:
			var threat := ThreatRecord.new()
			threat.key = "probable"
			threat.last_position = building.to_global(point)
			threats.append(threat)
		result["portal:" + portal_id] = threats
	for window_id in building.windows_of(room_id):
		var window := building.window(window_id)
		if window.sides.has(Building.OUTSIDE):
			result["window:" + window_id] = _fan_threats(building, window.center, window.outward_from(room_id))
	# JUG-093 (D281): la llegada a cada puerta a la calle que se cubre desde una ventana de esta habitación.
	for portal_id in building.portal_ids():
		if DefensePlanner.overwatch_room(building, portal_id) == room_id:
			result["approach:" + portal_id] = _approach_threats(building, portal_id)
	return result


## JUG-093 (D281): por dónde llegaría el enemigo a la puerta a la calle `portal_id`, por fuera: de
## frente a DEFEND_APPROACH_NEAR y en abanico (±DEFEND_APPROACH_ANGLE) a DEFEND_APPROACH_FAR.
static func _approach_threats(building: Building, portal_id: String) -> Array[ThreatRecord]:
	var portal := building.portal(portal_id)
	var inside := building.other_side(portal_id, Building.OUTSIDE)
	var outward := portal.normal if portal.sides[0] == inside else -portal.normal
	var points: Array[Vector3] = [portal.center + outward * DEFEND_APPROACH_NEAR]
	for angle in [0.0, DEFEND_APPROACH_ANGLE, -DEFEND_APPROACH_ANGLE]:
		points.append(portal.center + outward.rotated(Vector3.UP, angle) * DEFEND_APPROACH_FAR)
	var threats: Array[ThreatRecord] = []
	for point in points:
		var threat := ThreatRecord.new()
		threat.key = "probable"
		threat.last_position = building.to_global(Vector3(point.x, 0.0, point.z))
		threats.append(threat)
	return threats


## JUG-060: lo que `plan_room` pasa al reparto.
class RoomScoring:
	var building: Building
	var room_id: String = ""
	## Amenazas con las que se mide la exposición de cada ruta.
	var threats: Array[ThreatRecord] = []
	## candidate_id -> CoverEvaluation con la protección y la oportunidad del sitio.
	var places: Dictionary = {}
	## candidate_id -> [clave de abertura] que vigila.
	var watches: Dictionary = {}
	## Lo que suma vigilar una abertura que aún no vigila nadie (JUG-078: más al defender una casa).
	var watch_bonus: float = ROOM_WATCH_BONUS


## JUG-060: amenazas probables de `room_id`, por abertura al exterior abierta (puertas no
## cerradas y ventanas): "portal:<id>" o "window:<id>" -> [ThreatRecord] en el suelo de fuera, a
## PROBABLE_DISTANCE de su centro, de frente y a ±PROBABLE_ANGLE.
## JUG-074 (D262): y por cada escalera, "stairs:<id>" -> el otro extremo del tramo (quien sube o
## baja por ella).
static func _probable_threats(building: Building, room_id: String) -> Dictionary:
	var result: Dictionary = {}
	for portal_id in building.portals_of(room_id):
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS:
			result["stairs:" + portal_id] = _stairs_threats(building, portal, room_id)
			continue
		if not portal.sides.has(Building.OUTSIDE) or building.door_state(portal_id) == Building.DoorState.CLOSED:
			continue
		var outward := portal.normal if portal.sides[0] == room_id else -portal.normal
		result["portal:" + portal_id] = _fan_threats(building, portal.center, outward)
	for window_id in building.windows_of(room_id):
		var window := building.window(window_id)
		if window.sides.has(Building.OUTSIDE):
			result["window:" + window_id] = _fan_threats(building, window.center, window.outward_from(room_id))
	return result


## JUG-074 (D262): en el suelo de fuera (y local 0, la planta baja), también para las ventanas de
## arriba: antes quedaban en el aire, a la altura de la ventana.
static func _fan_threats(building: Building, center: Vector3, outward: Vector3) -> Array[ThreatRecord]:
	var threats: Array[ThreatRecord] = []
	for angle in [0.0, PROBABLE_ANGLE, -PROBABLE_ANGLE]:
		var threat := ThreatRecord.new()
		threat.key = "probable"
		var point := center + outward.rotated(Vector3.UP, angle) * PROBABLE_DISTANCE
		point.y = 0.0
		threat.last_position = building.to_global(point)
		threats.append(threat)
	return threats


## JUG-074 (D262): el otro extremo de la escalera `portal` visto desde `room_id` (el de arriba
## si la habitación está abajo, y al revés) y un paso más allá, hacia donde se llega.
static func _stairs_threats(building: Building, portal: Building.Portal, room_id: String) -> Array[ThreatRecord]:
	var floor_y := building.room(room_id).bounds.position.y
	var run := Vector3(portal.top.x - portal.center.x, 0.0, portal.top.z - portal.center.z).normalized()
	var at_bottom := absf(floor_y - portal.center.y) <= absf(floor_y - portal.top.y)
	var far_end := portal.top if at_bottom else portal.center
	var beyond := far_end + (run if at_bottom else -run) * STAIRS_THREAT_STEP
	var threats: Array[ThreatRecord] = []
	for point in [far_end, beyond]:
		var threat := ThreatRecord.new()
		threat.key = "probable"
		threat.last_position = building.to_global(point)
		threats.append(threat)
	return threats


## JUG-060: las amenazas que recuerdan los miembros, sin repetir (la confianza más alta de cada
## una), las MAX_SQUAD_THREATS más fiables.
static func _squad_threats(members: Array[Soldier]) -> Array[ThreatRecord]:
	var by_key: Dictionary = {}
	for unit in members:
		for threat in unit.memory.strongest(AutonomousCover.MAX_THREATS):
			var known: ThreatRecord = by_key.get(threat.key)
			if known == null or threat.confidence > known.confidence:
				by_key[threat.key] = threat
	var threats: Array[ThreatRecord] = []
	threats.assign(by_key.values())
	threats.sort_custom(func(a: ThreatRecord, b: ThreatRecord) -> bool:
		return a.confidence > b.confidence or (a.confidence == b.confidence and a.key < b.key))
	return threats.slice(0, MAX_SQUAD_THREATS)


## JUG-060: desde `candidate` (o asomándose) hay línea de tiro hacia alguno de `points`.
static func _watches(evaluator: CoverEvaluator, candidate: CoverCandidate, points: Array[ThreatRecord]) -> bool:
	if evaluator.opportunity_at(candidate.position, points) > 0.0:
		return true
	for peek in candidate.peek_positions:
		if evaluator.opportunity_at(peek, points) > 0.0:
			return true
	return false


## Dirección de las amenazas que recuerdan `actors`, desde su centro (D126): la media por
## confianza. ZERO sin amenazas o si vienen de todos lados.
static func threat_front(actors: Array[Soldier]) -> Vector3:
	if actors.is_empty():
		return Vector3.ZERO
	var centroid := Vector3.ZERO
	for unit in actors:
		centroid += unit.global_position / actors.size()
	var toward := Vector3.ZERO
	var any_threat := false
	for unit in actors:
		for threat in unit.memory.strongest(AutonomousCover.MAX_THREATS):
			any_threat = true
			toward += GroundMath.flat(threat.last_position - centroid).normalized() * threat.confidence
	if not any_threat or toward.length() == 0.0 or not _is_clear_front(actors, toward):
		return Vector3.ZERO
	return toward.normalized()


## Las amenazas vienen de un lado: la media no se anula (mitad de su peso total o más).
static func _is_clear_front(actors: Array[Soldier], toward_threats: Vector3) -> bool:
	var weight := 0.0
	for unit in actors:
		for threat in unit.memory.strongest(AutonomousCover.MAX_THREATS):
			weight += threat.confidence
	return toward_threats.length() >= 0.5 * weight


## El puesto cubre del frente `front` (ZERO: cualquiera): su cobertura queda hacia allí.
static func faces_front(candidate: CoverCandidate, front: Vector3) -> bool:
	return front == Vector3.ZERO or -GroundMath.flat(candidate.normal).normalized().dot(front) >= FRONT_MIN_DOT


## `strict`: sin puestos que cubran del frente, nadie recibe puesto (NO_FRONT_COVER); si no,
## se usan todos.
## `keep` (opcional) descarta sitios: el reagrupamiento no deja ir por detrás (D127).
func _plan_cover_line(actors: Array[Soldier], center: Vector3, front: Vector3, strict: bool,
		keep: Callable = Callable(), rules: BoundRules = null) -> CoverLinePlan:
	var members := _sorted(actors)
	var member_ids := _ids_of(members)
	var line: Array[CoverCandidate] = []
	var frontal: Array[CoverCandidate] = []
	var any_near := false
	for candidate in _cover.candidates_near(center, _weights.search_radius):
		any_near = true
		if _is_free_for(candidate, member_ids) and (not keep.is_valid() or keep.call(candidate)):
			line.append(candidate)
			if faces_front(candidate, front):
				frontal.append(candidate)
	var reason := NO_FREE_POST if any_near else NO_COVER_NEAR
	if strict or not frontal.is_empty():
		if frontal.is_empty() and not line.is_empty():
			reason = NO_FRONT_COVER
		line = frontal
	return _plan_line(members, member_ids, _nearest_covers(line, center, members.size()), reason, rules)


## Con coberturas de superficie (D084), la línea es la cobertura cuyo puesto libre más
## cercano está más cerca de `center`, con todas sus caras; si no caben `needed`, se añade
## la siguiente más cercana, y así. Quien hace clic detrás de una pared quiere esa pared,
## no los pilares de alrededor. Si el puesto más cercano es de autor, la línea sigue siendo
## todo lo libre a ≤ `search_radius` (los laboratorios anteriores no cambian).
## Cobertura continua (D125): de esas coberturas, solo los `needed` + LINE_SLACK sitios más
## cercanos a `center`: el escuadrón se agrupa donde se hizo clic, no a lo largo de toda la pared.
static func _nearest_covers(line: Array[CoverCandidate], center: Vector3, needed: int) -> Array[CoverCandidate]:
	if line.is_empty():
		return line
	var by_distance := line.duplicate()
	by_distance.sort_custom(func(a: CoverCandidate, b: CoverCandidate) -> bool:
		return GroundMath.reach_distance(a.position, center) < GroundMath.reach_distance(b.position, center))
	if (by_distance[0] as CoverCandidate).surface_id.is_empty():
		return line
	var owners: Array[String] = []
	var count := 0
	for candidate: CoverCandidate in by_distance:
		if count >= needed:
			break
		if candidate.surface_id.is_empty() or owners.has(candidate.owner_id):
			continue
		owners.append(candidate.owner_id)
		for other in line:
			count += 1 if other.owner_id == candidate.owner_id else 0
	# D126: primero la cara más cercana a `center` (el lado que eligió el jugador), luego el resto.
	var face := (by_distance[0] as CoverCandidate).surface_id
	var picked: Array[CoverCandidate] = []
	for candidate: CoverCandidate in by_distance:
		if candidate.surface_id == face and picked.size() < needed + LINE_SLACK:
			picked.append(candidate)
	for candidate: CoverCandidate in by_distance:
		if candidate.surface_id != face and owners.has(candidate.owner_id) and picked.size() < needed + LINE_SLACK:
			picked.append(candidate)
	return picked


## Siguiente salto de `actors` (un elemento, vivos y del mismo bando) hacia `destination`.
## Si el elemento ya está a menos de `search_radius` del destino, o la primera fila por
## delante cae en él, es la línea del destino (`plan.is_final`). Solo cuentan los puestos que
## cubren del frente `front` (D123; ZERO: cualquiera). Si el destino está junto a una cobertura
## (`is_near_cover`), la línea del destino es la que eligió el jugador: la cara del clic (D127).
## `rules` (D129): reglas del salto de un binomio; sin ellas, el salto de siempre.
func plan_bound(actors: Array[Soldier], destination: Vector3, front: Vector3 = Vector3.ZERO,
		rules: BoundRules = null) -> CoverLinePlan:
	var members := _sorted(actors)
	var member_ids := _ids_of(members)
	var centroid := Vector3.ZERO
	for unit: Soldier in members:
		centroid += unit.global_position
	centroid /= members.size()
	var origin := rules.origin if rules != null and rules.origin.is_finite() else centroid
	var remaining := GroundMath.reach_distance(origin, destination)
	if GroundMath.reach_distance(centroid, destination) <= _weights.search_radius or remaining <= _weights.search_radius:
		return _final_line(members, destination, front, rules)
	var ahead: Array[CoverCandidate] = []
	var front_progress := INF
	for candidate in _cover.candidates_near(origin, MAX_BOUND_DISTANCE):
		var progress := remaining - GroundMath.reach_distance(candidate.position, destination)
		if progress < MIN_BOUND_PROGRESS or GroundMath.reach_distance(candidate.position, origin) > MAX_BOUND_DISTANCE:
			continue
		if not _is_free_for(candidate, member_ids) or not faces_front(candidate, front):
			continue
		if rules != null and rules.keep.is_valid() and not rules.keep.call(candidate):
			continue
		ahead.append(candidate)
		front_progress = minf(front_progress, progress)
	if ahead.is_empty():
		return _plan_line(members, member_ids, ahead, NO_COVER_AHEAD)
	var line: Array[CoverCandidate] = []
	for candidate in ahead:
		if remaining - GroundMath.reach_distance(candidate.position, destination) <= front_progress + BOUND_LINE_DEPTH:
			line.append(candidate)
	# D129: la pareja no se separa: el grupo de sitios más cercano donde caben juntos, mejor lejos
	# de las otras parejas. Sin ninguno, la fila de siempre.
	if rules != null and rules.cohesion:
		var cluster := _cluster(_spread(ahead, members.size(), rules), members.size(), remaining, destination)
		if not cluster.is_empty():
			line = cluster
	var search_radius := _weights.search_radius
	if line.any(func(candidate: CoverCandidate) -> bool:
			return GroundMath.reach_distance(candidate.position, destination) <= search_radius):
		return _final_line(members, destination, front, rules)
	return _plan_line(members, member_ids, _spread(line, members.size(), rules), NO_COVER_AHEAD, rules)


## Sitios a ≤ PAIR_DISTANCE del primero (el que menos avanza, empates por ID) que tenga `needed`
## sitios así contándose a él (D129). [] si no hay.
static func _cluster(candidates: Array[CoverCandidate], needed: int, remaining: float,
		destination: Vector3) -> Array[CoverCandidate]:
	var by_progress := candidates.duplicate()
	by_progress.sort_custom(func(a: CoverCandidate, b: CoverCandidate) -> bool:
		var progress_a := remaining - GroundMath.reach_distance(a.position, destination)
		var progress_b := remaining - GroundMath.reach_distance(b.position, destination)
		return progress_a < progress_b or (progress_a == progress_b and a.candidate_id < b.candidate_id))
	for seed: CoverCandidate in by_progress:
		var group: Array[CoverCandidate] = []
		for other in candidates:
			if GroundMath.reach_distance(seed.position, other.position) <= PAIR_DISTANCE:
				group.append(other)
		if group.size() >= needed:
			return group
	return [] as Array[CoverCandidate]


## Separación entre parejas (D129): si en la fila caben todos juntos (a ≤ PAIR_DISTANCE de uno
## de ellos) a ≥ PAIR_SPACING de las otras parejas, solo esos sitios; si no, la fila entera (se
## acercan antes que separarse entre ellos).
static func _spread(line: Array[CoverCandidate], needed: int, rules: BoundRules) -> Array[CoverCandidate]:
	if rules == null or rules.spread_from.is_empty():
		return line
	var apart: Array[CoverCandidate] = []
	for candidate in line:
		var far := true
		for point in rules.spread_from:
			far = far and GroundMath.reach_distance(candidate.position, point) >= PAIR_SPACING
		if far:
			apart.append(candidate)
	for candidate in apart:
		var close := 0
		for other in apart:
			close += 1 if GroundMath.reach_distance(candidate.position, other.position) <= PAIR_DISTANCE else 0
		if close >= needed:
			return apart
	return line


## Reagrupar antes del avance (D124): todo el escuadrón, corriendo, a la cobertura más cercana
## a su centro que cubra del frente, a ≤ MAX_RALLY_DISTANCE y sin retroceder más de
## MAX_RALLY_RETREAT respecto al destino; el reparto es el de la línea en ese punto, solo con
## puestos de cara al frente. `plan.is_final` si esa cobertura ya es la del destino.
## `avoid` (D127): sitios ya planeados sin reservar (la vista previa); no se usa ninguno a
## menos de BODY_CLEARANCE de ellos.
func plan_rally(actors: Array[Soldier], destination: Vector3, front: Vector3,
		avoid: Array[Vector3] = []) -> CoverLinePlan:
	var members := _sorted(actors)
	var member_ids := _ids_of(members)
	var centroid := Vector3.ZERO
	for unit: Soldier in members:
		centroid += unit.global_position / members.size()
	var nearest := _nearest_frontal(member_ids, centroid, MAX_RALLY_DISTANCE, front, destination, avoid)
	if nearest == null:
		return _plan_line(members, member_ids, [] as Array[CoverCandidate], NO_COVER_AHEAD)
	# D127: ningún sitio de la línea más atrás que MAX_RALLY_RETREAT respecto al destino.
	var remaining := GroundMath.reach_distance(centroid, destination)
	var plan := _plan_cover_line(members, nearest.position, front, true, func(candidate: CoverCandidate) -> bool:
		return remaining - GroundMath.reach_distance(candidate.position, destination) >= -MAX_RALLY_RETREAT \
			and not _near_any(candidate.position, avoid))
	plan.is_final = GroundMath.reach_distance(nearest.position, destination) <= _weights.search_radius
	return plan


## Ponerse a cubierto del enemigo durante un avance (D126): todos a la cobertura que cubre de
## `front` (la dirección de las amenazas) más cercana al centro de `actors`, a
## ≤ `radius`; el reparto es el de la línea ahí, solo con sitios de cara a `front`.
func plan_react(actors: Array[Soldier], front: Vector3, radius: float = MAX_REACT_DISTANCE) -> CoverLinePlan:
	var members := _sorted(actors)
	var member_ids := _ids_of(members)
	var centroid := Vector3.ZERO
	for unit: Soldier in members:
		centroid += unit.global_position / members.size()
	var nearest := _nearest_frontal(member_ids, centroid, radius, front)
	if nearest == null:
		return _plan_line(members, member_ids, [] as Array[CoverCandidate], NO_FRONT_COVER)
	return _plan_cover_line(members, nearest.position, front, true)


## Sitio libre que cubre de `front` más cercano a `centroid`, a ≤ `radius`; con `destination`,
## sin alejarse de él más de MAX_RALLY_RETREAT. null si no hay.
func _nearest_frontal(member_ids: Dictionary, centroid: Vector3, radius: float, front: Vector3,
		destination: Vector3 = Vector3.INF, avoid: Array[Vector3] = []) -> CoverCandidate:
	var remaining := GroundMath.reach_distance(centroid, destination) if destination.is_finite() else 0.0
	var nearest: CoverCandidate = null
	var nearest_distance := INF
	for candidate in _cover.candidates_near(centroid, radius, centroid):
		var distance := GroundMath.reach_distance(candidate.position, centroid)
		if distance > radius or distance >= nearest_distance or not faces_front(candidate, front) \
				or not _is_free_for(candidate, member_ids) or _near_any(candidate.position, avoid):
			continue
		if destination.is_finite() \
				and remaining - GroundMath.reach_distance(candidate.position, destination) < -MAX_RALLY_RETREAT:
			continue
		nearest = candidate
		nearest_distance = distance
	return nearest


static func _near_any(point: Vector3, others: Array[Vector3]) -> bool:
	for other in others:
		if GroundMath.reach_distance(point, other) < CoverService.BODY_CLEARANCE:
			return true
	return false


## El punto está junto a una cobertura (a ≤ COVER_SNAP_RADIUS de una de sus caras, D125): un clic
## derecho ahí es ocupar esa cobertura, como en Company of Heroes (D124).
func is_near_cover(point: Vector3) -> bool:
	return _cover.is_near_surface(point, COVER_SNAP_RADIUS)


func _final_line(members: Array[Soldier], destination: Vector3, front: Vector3,
		rules: BoundRules = null) -> CoverLinePlan:
	var plan := _plan_cover_line(members, destination, Vector3.ZERO, false, Callable(), rules) \
		if is_near_cover(destination) \
		else _plan_cover_line(members, destination, front, front != Vector3.ZERO, Callable(), rules)
	plan.is_final = true
	return plan


## Sin dueño o de un miembro, y sin el sitio reservado de otro encima (D125).
func _is_free_for(candidate: CoverCandidate, member_ids: Dictionary) -> bool:
	var holder := _cover.holder_of(candidate.candidate_id)
	return (holder.is_empty() or member_ids.has(holder)) and _cover.blocking_holder(candidate, "", member_ids).is_empty()


static func _sorted(actors: Array[Soldier]) -> Array[Soldier]:
	var members := actors.duplicate()
	members.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.entity_id < b.entity_id)
	return members


static func _ids_of(members: Array[Soldier]) -> Dictionary:
	var ids: Dictionary = {}
	for unit in members:
		ids[unit.entity_id] = true
	return ids


## Reparte `line` (puestos libres o de algún miembro) entre `members`, ordenados por ID.
## Sin puestos, todos se rechazan con `empty_reason`.
## JUG-060: con `room`, el reparto de una habitación (`plan_room`).
func _plan_line(members: Array[Soldier], member_ids: Dictionary, line: Array[CoverCandidate],
		empty_reason: String, rules: BoundRules = null, room: RoomScoring = null) -> CoverLinePlan:
	var plan := CoverLinePlan.new()
	for candidate in line:
		plan.candidate_ids.append(candidate.candidate_id)
	if line.is_empty():
		for unit: Soldier in members:
			plan.rejections[unit.entity_id] = empty_reason
		return plan

	var options := _evaluate_options(members, member_ids, line, room)
	var free_members: Array[Soldier] = []
	for unit: Soldier in members:
		if options[unit.entity_id].is_empty():
			plan.rejections[unit.entity_id] = NO_ROUTE
		else:
			free_members.append(unit)
	_assign_greedy(plan, free_members, options, rules, room)
	if rules != null:
		_uncross(plan, free_members, options)
	_keep_held_posts(plan, members, options)
	for unit: Soldier in free_members:
		if not plan.assignments.has(unit.entity_id):
			plan.rejections[unit.entity_id] = NO_FREE_POST
	return plan


## entity_id -> [CoverEvaluation] de los puestos de la línea a los que hay ruta, por ID.
## JUG-060: con `room`, las amenazas son las de la habitación y la protección y la oportunidad de
## cada sitio ya están medidas.
func _evaluate_options(members: Array, member_ids: Dictionary, line: Array[CoverCandidate],
		room: RoomScoring = null) -> Dictionary:
	var faction_id: String = members[0].faction_id
	var others: Array[Soldier] = []
	for soldier in _soldiers:
		if soldier.faction_id == faction_id and soldier.is_capable() and not soldier.is_aboard() and not member_ids.has(soldier.entity_id):
			others.append(soldier)
	# Ocupados: puestos de quien no está en la orden y aliados parados que no se van a mover.
	var occupied: Array[Vector3] = []
	for candidate in _cover.held_spots():
		if not member_ids.has(candidate.reserved_by):
			occupied.append(candidate.position)
	for other in others:
		if not other.locomotion.is_moving:
			occupied.append(other.global_position)

	var evaluator := CoverEvaluator.new(members[0].get_world_3d().direct_space_state, _map, _weights)
	if room != null:
		evaluator.places = room.places
	var options: Dictionary = {}
	for unit: Soldier in members:
		var threats := unit.memory.strongest(AutonomousCover.MAX_THREATS) if room == null else room.threats
		var evaluations: Array[CoverEvaluation] = []
		for candidate in line:
			var destination := NavigationServer3D.map_get_closest_point(_map, candidate.position)
			if GroundMath.reach_distance(destination, candidate.position) > CommandDispatcher.MAX_TARGET_OFFSET:
				continue
			var evaluation := evaluator.evaluate_candidate(unit, candidate, destination, threats, others, occupied)
			if evaluation != null and room != null and _leaves_room(evaluation.route, room):
				continue
			if evaluation != null:
				evaluations.append(evaluation)
		options[unit.entity_id] = evaluations
	return options


## Mejor par miembro-puesto global, uno a uno, con la congestión de los ya asignados.
## JUG-060: con `room`, sin dos a menos de BODY_CLEARANCE y con ROOM_WATCH_BONUS por cada abertura
## que vigila el sitio y no vigila aún ninguno de los ya asignados.
func _assign_greedy(plan: CoverLinePlan, free_members: Array[Soldier], options: Dictionary,
		rules: BoundRules = null, room: RoomScoring = null) -> void:
	var taken: Dictionary = {}
	var watched: Dictionary = {}
	var pending := free_members.duplicate()
	while not pending.is_empty():
		var best: CoverEvaluation = null
		var best_unit: Soldier = null
		var best_score := -INF
		for unit: Soldier in pending:
			for evaluation: CoverEvaluation in options[unit.entity_id]:
				if taken.has(evaluation.candidate_id):
					continue
				var score := _score_with(evaluation, plan) - _rules_penalty(evaluation, plan, rules)
				if room != null:
					if _near_assigned(evaluation, plan):
						continue
					for key: String in room.watches.get(evaluation.candidate_id, []):
						score += 0.0 if watched.has(key) else room.watch_bonus
				if score > best_score:
					best = evaluation
					best_unit = unit
					best_score = score
		if best == null:
			return
		plan.assignments[best_unit.entity_id] = best
		taken[best.candidate_id] = true
		pending.erase(best_unit)
		if room != null:
			for key: String in room.watches.get(best.candidate_id, []):
				watched[key] = true


## JUG-060: la ruta entra en la habitación de `room` y después sale de ella.
static func _leaves_room(route: PackedVector3Array, room: RoomScoring) -> bool:
	var entered := false
	for point in route:
		var inside := room.building.room_at(point) == room.room_id
		if entered and not inside:
			return true
		entered = entered or inside
	return false


static func _near_assigned(evaluation: CoverEvaluation, plan: CoverLinePlan) -> bool:
	for other: CoverEvaluation in plan.assignments.values():
		if GroundMath.reach_distance(other.position, evaluation.position) < CoverService.BODY_CLEARANCE:
			return true
	return false


## Puntuación del par con los puestos ya asignados como ocupados.
func _score_with(evaluation: CoverEvaluation, plan: CoverLinePlan) -> float:
	var assigned_points: Array[Vector3] = []
	var extra := 0
	for other: CoverEvaluation in plan.assignments.values():
		assigned_points.append(other.position)
		extra += CoverEvaluator.route_crossings(other.route, [evaluation.position] as Array[Vector3])
	extra += CoverEvaluator.route_crossings(evaluation.route, assigned_points)
	var congestion := minf(evaluation.congestion + float(extra) / CoverEvaluator.CONGESTION_FULL_COUNT, 1.0)
	return evaluation.total - _weights.congestion * (congestion - evaluation.congestion)


## Sin cruces en el salto de un binomio (D130): si dos miembros llegan antes cambiándose los
## puestos, se cambian. Cruzados, el primero en llegar a la pared se queda en el sitio del otro
## y los dos se encajan frente a frente.
static func _uncross(plan: CoverLinePlan, members: Array[Soldier], options: Dictionary) -> void:
	var changed := true
	while changed:
		changed = false
		for i in members.size():
			for j in range(i + 1, members.size()):
				var a := members[i]
				var b := members[j]
				var post_a: CoverEvaluation = plan.assignments.get(a.entity_id)
				var post_b: CoverEvaluation = plan.assignments.get(b.entity_id)
				if post_a == null or post_b == null:
					continue
				var now := GroundMath.reach_distance(a.global_position, post_a.position) \
					+ GroundMath.reach_distance(b.global_position, post_b.position)
				var swapped := GroundMath.reach_distance(a.global_position, post_b.position) \
					+ GroundMath.reach_distance(b.global_position, post_a.position)
				var a_to_b := _own_option(options, a.entity_id, post_b.candidate_id)
				var b_to_a := _own_option(options, b.entity_id, post_a.candidate_id)
				if swapped < now - UNCROSS_MARGIN and a_to_b != null and b_to_a != null:
					plan.assignments[a.entity_id] = a_to_b
					plan.assignments[b.entity_id] = b_to_a
					changed = true


## Lo que restan las reglas del binomio (D129): separarse de la pareja y cruzar por delante
## de quien cubre.
static func _rules_penalty(evaluation: CoverEvaluation, plan: CoverLinePlan, rules: BoundRules) -> float:
	if rules == null:
		return 0.0
	var penalty := 0.0
	if rules.cohesion and not plan.assignments.is_empty():
		var nearest := INF
		for other: CoverEvaluation in plan.assignments.values():
			nearest = minf(nearest, GroundMath.reach_distance(other.position, evaluation.position))
		penalty += maxf(nearest - PAIR_DISTANCE, 0.0) * PAIR_PENALTY_PER_METER
	if rules.lane_front != Vector3.ZERO:
		penalty += LANE_PENALTY * lane_crossings(evaluation.route, rules.lanes_from, rules.lane_front)
	return penalty


## Cuántas líneas de fuego cruza la ruta: cada una va de quien cubre hacia `front`, LANE_LENGTH
## metros. Pasar por detrás de él no la cruza (D129, doc 14 §3).
static func lane_crossings(route: PackedVector3Array, shooters: Array[Vector3], front: Vector3) -> int:
	var crossings := 0
	var ahead := Vector2(front.x, front.z).normalized() * LANE_LENGTH
	for shooter in shooters:
		var start := Vector2(shooter.x, shooter.z)
		for i in range(1, route.size()):
			if Geometry2D.segment_intersects_segment(Vector2(route[i - 1].x, route[i - 1].z),
					Vector2(route[i].x, route[i].z), start, start + ahead) != null:
				crossings += 1
				break
	return crossings


## Un miembro que ya tiene un puesto de la línea no se queda sin él porque el reparto se lo
## dé a otro: si se queda fuera (más miembros que puestos), lo recupera y el otro queda
## fuera. Sin esto, el otro no podría reservarlo y el dueño lo perdería sin moverse.
func _keep_held_posts(plan: CoverLinePlan, members: Array, options: Dictionary) -> void:
	var changed := true
	while changed:
		changed = false
		for unit: Soldier in members:
			if plan.assignments.has(unit.entity_id):
				continue
			var held := _cover.held_by(unit.entity_id)
			if held == null or not plan.candidate_ids.has(held.candidate_id):
				continue
			for other_id: String in plan.assignments.keys():
				if plan.post_of(other_id) != held.candidate_id:
					continue
				var own := _own_option(options, unit.entity_id, held.candidate_id)
				if own == null:
					break
				plan.assignments.erase(other_id)
				plan.assignments[unit.entity_id] = own
				plan.rejections.erase(unit.entity_id)
				changed = true
				break


static func _own_option(options: Dictionary, entity_id: String, candidate_id: String) -> CoverEvaluation:
	for evaluation: CoverEvaluation in options.get(entity_id, []):
		if evaluation.candidate_id == candidate_id:
			return evaluation
	return null

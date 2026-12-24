class_name BoundingAdvance
extends Node

## Avance por saltos (doc 03 §5, RTS-004 etapa 2): un elemento cubre y el otro avanza.
## El dispatcher valida la orden ADVANCE_BY_BOUNDS y la arranca aquí. El escuadrón se parte
## en dos elementos por su posición lateral respecto al avance (izquierda y derecha, para
## que no se crucen); salta primero el de la izquierda. Cada salto tiene dos fases:
## 1. COVER: el elemento que cubre suprime lo que recuerda (SUPPRESS a la última posición
##    de una amenaza, repartidas entre sus soldados); si alguno empezó, el que salta espera
##    LEAD_SECONDS para que la supresión ya pese. Si nadie recuerda nada, no espera;
## 2. BOUND: el que salta ocupa la siguiente fila de coberturas hacia el destino
##    (SquadController.plan_bound), con un TAKE_COVER por soldado, corriendo (D077): al
##    paso, quien salta queda demasiado tiempo al descubierto. Cuando ninguno de los
##    que salen se mueve ya, cambian los papeles.
## El frente del avance (D123) es la dirección del centro del escuadrón al destino al dar la
## orden: cada salto solo ocupa puestos que cubren de ese lado (el terreno sin explorar).
## Reagrupar (D124): si al dar la orden algún soldado no está a cubierto de cara al frente
## (en medio de la nada), primero todos corren juntos a la cobertura más cercana que cubra
## del frente (SquadController.plan_rally, fase RALLY) y los saltos empiezan desde ahí.
## Termina cuando los dos elementos han llegado a la línea del destino (ARRIVED), o cuando
## ninguno puede saltar más (BLOCKED para quien no llegó). Los pasos son órdenes del
## dispatcher con el emisor `squad`: no van al registro, y mientras dura el avance sus
## soldados cuentan como con orden del jugador (la IA de cobertura no los mueve).
## Una orden del jugador a un soldado lo saca del avance (STOP: CANCELLED; otra:
## SUPERSEDED) y los demás siguen. Si un elemento se queda sin nadie, el otro sigue
## saltando solo, sin quien lo cubra. Con alto el fuego, quien cubre no suprime.
## Binomios (D129, doc 14): con 4 soldados o más, los elementos son parejas de vecinos
## laterales (con un número impar, la última es un trío); con menos, cada soldado es un
## elemento. Salta un elemento cada vez y los demás cubren:
## - sucesivos (por defecto): sale la vanguardia y las demás, una a una, suben hasta ella sin
##   pasarla (SUCCESSIVE_MARGIN);
## - alternos: sale la más retrasada y salta por delante de la más adelantada;
## - el elemento del líder del escuadrón no abre el avance;
## - nadie sale si ninguno de los que cubren está quieto y sin suprimir;
## - cada sitio queda a ≤ MAX_SUPPORT_DISTANCE de alguien que cubre (apoyo mutuo);
## - la pareja prefiere sitios a 10 m de las otras, juntos entre sí, y sin cruzar por delante de
##   quien cubre (SquadController.BoundRules).
## Fila en la pared (D139): si los del elemento que salta están juntos en la misma cara de una
## cobertura, salen uno tras otro, empezando por el que está en el borde por el que pasan (hacia
## sus puestos nuevos). El de detrás se pega (STACK_DISTANCE), le toca el hombro con la mano
## libre (Soldier.tap_shoulder) y al apretón (TAP_GO_SECONDS) sale el de delante; el siguiente
## espera a que este se aleje STACK_CLEAR_DISTANCE y repite, mientras los que quedan cubren.

signal member_finished(command_id: String, entity_id: String, outcome: OrderOutcome.Kind)

enum Phase { START, COVER, BOUND, RALLY, REACT, DIRECT }

const LEAD_SECONDS: float = 1.5
## Un salto que dura más se da por acabado y quien aún camina se para (red de seguridad:
## Locomotion ya avisa de los bloqueos).
const MAX_BOUND_SECONDS: float = 30.0
const MIN_MEMBERS: int = 2
const TOO_FEW: String = "el avance por saltos necesita al menos dos soldados"
const ROLE_TEXT: Dictionary = {true: "salta", false: "cubre"}
## Cada cuánto se mira si el enemigo obliga a ponerse a cubierto (D126).
const CONTACT_CHECK_TICKS: int = 6
## Coberturas que se prueban, una tras otra, al ponerse a cubierto (D126) o al reagrupar (D127)…
const MAX_REACT_PLANS: int = 3
## …y hasta qué distancia del grupo se busca cada una al ponerse a cubierto (D127).
const REACT_RADII: Array[float] = [15.0, 15.0, 25.0]
## En el tramo directo final, llegó si queda a esto o menos del destino o de su hueco de la
## formación (D140: la doble columna llega más atrás).
const DIRECT_ARRIVE_DISTANCE: float = 6.0
const HOLDING_COVER: String = "[CMD] %s: el enemigo cubre el camino al destino; se quedan a cubierto"
## Tras una baja, el siguiente salto espera esto (D127)…
const CASUALTY_PAUSE_SECONDS: float = 8.0
## …y mientras espera se vuelve a mirar cada tanto.
const HOLD_RECHECK_SECONDS: float = 0.5
## Con tantos soldados o más, los elementos son parejas (D129); con menos, uno por soldado.
const MIN_PAIRS_MEMBERS: int = 4
## Un sitio de salto vale si queda a esto o menos de alguien que cubre (D129).
const MAX_SUPPORT_DISTANCE: float = 30.0
## En saltos sucesivos, quien sube hasta la vanguardia no la pasa más que esto (D129).
const SUCCESSIVE_MARGIN: float = 1.0
## D139: fila en la pared. Vecinos a esto o menos a lo largo de la cara están en fila
## (D141: antes 1,6 m; los puestos de un escuadrón en una pared se saltan a veces uno)…
const STACK_MAX_GAP: float = 2.5
## …el de detrás se pega a esta distancia del de delante (la del toque, TOUCH_POINT en
## tools/build_soldiers.py) si está más lejos que esto…
const STACK_DISTANCE: float = 0.8
const STACK_CLOSE_TOLERANCE: float = 0.15
## …toca el hombro (la animación dura TAP_SECONDS; aprieta a TAP_GO_SECONDS y sale el de delante)…
const TAP_SECONDS: float = 1.0
const TAP_GO_SECONDS: float = 0.42
## …y el siguiente espera a que el que salió se aleje esto (o, como mucho, STACK_MAX_WAIT_SECONDS).
const STACK_CLEAR_DISTANCE: float = 2.5
const STACK_MAX_WAIT_SECONDS: float = 3.0
## Para pegarse no se espera más que esto.
const STACK_CLOSE_SECONDS: float = 2.0

enum StackStep { CLOSE, TAP, CLEAR }


## Estado de un avance en curso. `elements` son listas de entity_id, de izquierda a derecha
## (D129: binomios).
class Advance:
	var command_id: String = ""
	var faction_id: String = ""
	var destination: Vector3 = Vector3.ZERO
	## Dirección del avance al empezar (D123), en el plano.
	var front: Vector3 = Vector3.ZERO
	var elements: Array = []
	var moving: int = 0
	var phase: int = 0
	var until_tick: int = 0
	var at_destination: Array[bool] = []
	var stuck: Array[bool] = []
	var mode: Squad.BoundMode = Squad.BoundMode.SUCCESSIVE
	## Elemento que abre el avance y, en sucesivos, va siempre delante (D129).
	var vanguard: int = 0
	var bound_is_final: bool = false
	var bounds: int = 0
	## Empieza reagrupando (D124).
	var rally: bool = false
	## Quien sale en el salto en curso.
	var movers: Array[String] = []
	## Tick de la última baja del escuadrón en este avance (D127).
	var last_casualty_tick: int = -1000000
	## El salto siguiente espera: alguno de los que saldrían está suprimido o hubo una baja (D127).
	var holding: bool = false
	## Sin coberturas por delante, el último tramo va directo al destino (D126).
	var direct: bool = false
	## D139: fila en la pared. Los que faltan por salir, en orden ({"id", "post"}), el paso
	## (StackStep), hasta cuándo dura, quién salió el último y hacia dónde está el borde.
	var stack: Array = []
	var stack_step: int = StackStep.CLOSE
	var stack_until_tick: int = 0
	var stack_last_id: String = ""
	var stack_exit: Vector3 = Vector3.ZERO
	## D141: el escuadrón empezó en fila en una pared: los puestos que ocupaba (vacío si no) y
	## hacia qué borde salen, a lo largo de la cara.
	var wall_posts: Array[Vector3] = []
	var wall_exit: Vector3 = Vector3.ZERO
	## D140: entity_id -> hueco de la formación en el tramo directo.
	var direct_slots: Dictionary = {}

	func element_of(entity_id: String) -> int:
		for index in elements.size():
			if (elements[index] as Array).has(entity_id):
				return index
		return -1

	func reset_flags() -> void:
		at_destination.clear()
		stuck.clear()
		for index in elements.size():
			at_destination.append(false)
			stuck.append(false)

	func all_ids() -> Array:
		var ids: Array = []
		for element: Array in elements:
			ids.append_array(element)
		return ids

	func others(index: int) -> Array:
		var ids: Array = []
		for other in elements.size():
			if other != index:
				ids.append_array(elements[other])
		return ids


## Saltos empezados en total (para pruebas y medidas).
var bound_count: int = 0
## D139: saltos que salieron en fila desde una pared y toques en el hombro.
var stack_count: int = 0
## D141: avances que empezaron con todo el escuadrón en fila en una pared.
var wall_start_count: int = 0
var tap_count: int = 0
## Reagrupamientos empezados (D124).
var rally_count: int = 0
## Veces que un avance se puso a cubierto del enemigo (D126).
var react_count: int = 0
## Tramos directos empezados (D126).
var direct_count: int = 0
## Los saltos van corriendo (D077); las medidas lo apagan para comparar con ir al paso.
var sprint: bool = true
## Esperar bajo fuego antes de saltar (D127); las medidas lo apagan para comparar.
var hold_under_fire: bool = true
## Si está, a quien no encuentra cobertura al ponerse a cubierto se le pide tenderse (D127).
var postures: PostureController
## Si está, da el modo de saltos y el líder de cada escuadrón (D129).
var squads: SquadRoster
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _squad: SquadController
var _cover: CoverService
var _clock: SimulationClock
var _weights: CoverWeights
## command_id -> Advance.
var _advances: Dictionary = {}


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, squad: SquadController,
		cover: CoverService, clock: SimulationClock, weights: CoverWeights) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_squad = squad
	_cover = cover
	_clock = clock
	_weights = weights
	dispatcher.command_resolved.connect(_on_command_resolved)


func watch_unit(soldier: Soldier) -> void:
	soldier.went_down.connect(func(entity_id: String, _killer_id: String) -> void:
		_remove(entity_id, OrderOutcome.Kind.ACTOR_DOWN))


func is_advancing(entity_id: String) -> bool:
	return not advance_of(entity_id).is_empty()


## ID de la orden de avance en la que está `entity_id`, o "".
## El salto en curso del avance de `entity_id` va a la línea del destino (D127: junto a una
## cobertura, del lado donde hizo clic el jugador).
func is_final_bound(entity_id: String) -> bool:
	for advance: Advance in _advances.values():
		if advance.element_of(entity_id) >= 0:
			return advance.bound_is_final
	return false


func advance_of(entity_id: String) -> String:
	for advance: Advance in _advances.values():
		if advance.element_of(entity_id) >= 0:
			return advance.command_id
	return ""


## Soldados de los elementos que cubren en los avances en curso.
func covering_ids() -> Array[String]:
	var ids: Array[String] = []
	for advance: Advance in _advances.values():
		if advance.phase in [Phase.COVER, Phase.BOUND] and not advance.rally:
			ids.append_array(advance.others(advance.moving))
	return ids


## Elementos de un avance (listas de IDs, de izquierda a derecha), o [] si no existe.
func elements_of(command_id: String) -> Array:
	return _advances[command_id].elements if _advances.has(command_id) else []


## «avance por saltos (salto 2): salta», o "" si no avanza.
func describe(entity_id: String) -> String:
	var command_id := advance_of(entity_id)
	if command_id.is_empty():
		return ""
	var advance: Advance = _advances[command_id]
	var element := advance.element_of(entity_id)
	if advance.phase == Phase.REACT:
		return "avance por saltos: se pone a cubierto del enemigo"
	if advance.holding:
		return "avance por saltos: a cubierto, esperan a que amaine el fuego para saltar"
	if advance.phase == Phase.DIRECT:
		return "avance por saltos: sin más coberturas, va directo al destino"
	if advance.rally:
		return "avance por saltos: corre a la primera cobertura"
	var role: String = ROLE_TEXT[element == advance.moving]
	if advance.at_destination[element]:
		role = "en el destino"
	var text := "avance por saltos (salto %d): %s" % [maxi(advance.bounds, 1), role]
	if advance.elements.size() > 1 and (advance.elements[element] as Array).size() > 1:
		text += " · binomio %d" % (element + 1)
	return text


## Comprueba la orden y, si se puede, registra el avance; el primer paso se da en el
## siguiente frame de física. Devuelve entity_id -> motivo de rechazo (vacío: todos
## aceptados). Rechaza a todos o a ninguno: el escuadrón avanza junto.
func start(command: Command, actors: Array[Soldier]) -> Dictionary:
	var rejections: Dictionary = {}
	if actors.size() < MIN_MEMBERS:
		for unit in actors:
			rejections[unit.entity_id] = TOO_FEW
		return rejections
	# D126: sin coberturas hacia el destino no se rechaza; el último tramo va directo (DIRECT).
	var elements := _split(actors, command.target_position)
	for unit in actors:
		_remove(unit.entity_id, OrderOutcome.Kind.SUPERSEDED)
	var advance := Advance.new()
	advance.command_id = command.command_id
	advance.faction_id = command.faction_id
	advance.destination = command.target_position
	advance.front = front_of(actors, command.target_position)
	advance.elements = elements
	advance.reset_flags()
	advance.mode = _mode_of(actors)
	advance.vanguard = _opening_element(elements, _leader_id(actors))
	advance.moving = advance.vanguard
	advance.phase = Phase.START
	advance.rally = needs_rally(actors, advance.front)
	_advances[advance.command_id] = advance
	return rejections


## Primer salto que daría un avance de `actors` a `destination` (lo que `start` comprueba y
## la vista previa muestra, D123): el del elemento que abre (D129) o, si no puede, el de los
## siguientes. Sin puestos para ninguno, el plan del que abre (con sus motivos).
func plan_first_bound(actors: Array[Soldier], destination: Vector3) -> CoverLinePlan:
	var front := front_of(actors, destination)
	if needs_rally(actors, front):
		var rally := _preview_rally(actors, destination, front)
		if not rally.assignments.is_empty():
			return rally
	var preview := Advance.new()
	preview.destination = destination
	preview.front = front
	preview.elements = _split(actors, destination)
	preview.reset_flags()
	preview.mode = _mode_of(actors)
	preview.vanguard = _opening_element(preview.elements, _leader_id(actors))
	var first_plan: CoverLinePlan = null
	for k in preview.elements.size():
		var index := (preview.vanguard + k) % preview.elements.size()
		if _alive(preview.elements[index]).is_empty():
			continue
		var plan := _plan_for(preview, index)
		if not plan.assignments.is_empty():
			return plan
		if first_plan == null:
			first_plan = plan
	return first_plan if first_plan != null else CoverLinePlan.new()


## El reagrupamiento como lo hace `_begin_rally` (D127): hasta MAX_REACT_PLANS coberturas,
## los que no caben en una van a la siguiente. Sin reservar: los sitios ya planeados se evitan.
func _preview_rally(actors: Array[Soldier], destination: Vector3, front: Vector3) -> CoverLinePlan:
	var merged := CoverLinePlan.new()
	var pending: Array[Soldier] = actors.duplicate()
	var planned: Array[Vector3] = []
	for attempt in MAX_REACT_PLANS:
		var plan := _squad.plan_rally(pending, destination, front, planned)
		if attempt == 0:
			merged.is_final = plan.is_final
		var unplaced: Array[Soldier] = []
		for unit: Soldier in pending:
			var post: CoverEvaluation = plan.assignments.get(unit.entity_id)
			if post == null:
				unplaced.append(unit)
				merged.rejections[unit.entity_id] = plan.rejections.get(unit.entity_id, "")
				continue
			merged.assignments[unit.entity_id] = post
			merged.rejections.erase(unit.entity_id)
			merged.candidate_ids.append(post.candidate_id)
			planned.append(_cover.get_candidate(post.candidate_id).position)
		pending = unplaced
		if pending.is_empty() or plan.assignments.is_empty():
			break
	return merged


## Hay que reagrupar (D124): alguno de `actors` no está en su puesto, de cara a `front`.
func needs_rally(actors: Array[Soldier], front: Vector3) -> bool:
	for unit in actors:
		var held := _cover.held_by(unit.entity_id)
		if held == null or not _cover.is_in_cover(unit) or not SquadController.faces_front(held, front):
			return true
	return false


## Frente del avance (D123): del centro de `actors` al destino, en el plano.
static func front_of(actors: Array[Soldier], destination: Vector3) -> Vector3:
	var centroid := Vector3.ZERO
	for unit in actors:
		centroid += unit.global_position
	centroid /= maxi(actors.size(), 1)
	return GroundMath.flat(destination - centroid).normalized()


## Elementos de izquierda a derecha respecto a la dirección del centro del escuadrón al
## destino (empates por ID). D129: con MIN_PAIRS_MEMBERS o más, parejas de vecinos (impar: la
## última es un trío); con menos, uno por soldado.
static func _split(actors: Array[Soldier], destination: Vector3) -> Array:
	var centroid := Vector3.ZERO
	for unit in actors:
		centroid += unit.global_position
	centroid /= actors.size()
	var right := GroundMath.flat(destination - centroid).normalized().cross(Vector3.UP)
	# [desvío lateral, ID]: de izquierda a derecha, empates por ID.
	var keyed: Array = []
	for unit in actors:
		keyed.append([snappedf((unit.global_position - centroid).dot(right), 0.01), unit.entity_id])
	keyed.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var size := 2 if keyed.size() >= MIN_PAIRS_MEMBERS else 1
	var count := floori(keyed.size() / float(size))
	var elements: Array = []
	for index in count:
		elements.append([])
	for i in keyed.size():
		(elements[mini(floori(i / float(size)), count - 1)] as Array).append(keyed[i][1])
	return elements


## Modo de saltos del escuadrón de `actors` (D129); sin escuadrones, sucesivos.
func _mode_of(actors: Array[Soldier]) -> Squad.BoundMode:
	var squad := squads.squad_of(actors[0].entity_id) if squads != null and not actors.is_empty() else null
	return squad.bound_mode if squad != null else Squad.BoundMode.SUCCESSIVE


## Líder del escuadrón de `actors` si está en la orden (D129), o "".
func _leader_id(actors: Array[Soldier]) -> String:
	var squad := squads.squad_of(actors[0].entity_id) if squads != null and not actors.is_empty() else null
	var leader := squads.leader_of(squad) if squad != null else null
	if leader == null or not actors.has(leader):
		return ""
	return leader.entity_id


## El primer elemento, de izquierda a derecha, sin el líder (D129: el líder no abre el avance).
static func _opening_element(elements: Array, leader_id: String) -> int:
	for index in elements.size():
		if not (elements[index] as Array).has(leader_id):
			return index
	return 0


## La vanguardia (D129): la del principio mientras le quede alguien; si no, el elemento más
## adelantado.
func _vanguard(advance: Advance) -> int:
	if not _alive(advance.elements[advance.vanguard]).is_empty():
		return advance.vanguard
	var best := advance.vanguard
	var best_distance := INF
	for index in advance.elements.size():
		var distance := _distance_left(advance, index)
		if distance < best_distance:
			best = index
			best_distance = distance
	advance.vanguard = best
	return best


## Lo que le falta de media al elemento para llegar a la altura del destino, a lo largo del
## frente (INF si no queda nadie).
func _distance_left(advance: Advance, index: int) -> float:
	var units := _alive(advance.elements[index])
	if units.is_empty():
		return INF
	var total := 0.0
	for unit in units:
		total -= _depth(advance, unit.global_position)
	return total / units.size()


## Cuánto ha avanzado `point` a lo largo del frente (D129); 0 a la altura del destino.
static func _depth(advance: Advance, point: Vector3) -> float:
	return GroundMath.flat(point - advance.destination).dot(advance.front)


## Dónde está, para los demás, quien cubre: su puesto si tiene uno; si no, donde está.
func _post_of(unit: Soldier) -> Vector3:
	var held := _cover.held_by(unit.entity_id)
	return held.position if held != null else unit.global_position


## Salto del elemento `index` con las reglas de los binomios (D129).
func _plan_for(advance: Advance, index: int) -> CoverLinePlan:
	var movers := _alive(advance.elements[index])
	var rules := SquadController.BoundRules.new()
	rules.cohesion = movers.size() > 1
	rules.lane_front = advance.front
	for unit in _alive(advance.others(index)):
		var post := _post_of(unit)
		rules.spread_from.append(post)
		rules.lanes_from.append(unit.global_position)
	var support := rules.spread_from.duplicate()
	# Sucesivos: quien no es la vanguardia sube hasta ella sin pasarla (medido a lo largo del
	# frente, no por distancia al destino: un puesto de la misma fila más centrado no la pasa).
	var limit := INF
	var vanguard := _vanguard(advance)
	if advance.mode == Squad.BoundMode.SUCCESSIVE and vanguard != index and not advance.at_destination[vanguard]:
		limit = -INF
		for unit in _alive(advance.elements[vanguard]):
			limit = maxf(limit, _depth(advance, _post_of(unit)))
		limit += SUCCESSIVE_MARGIN
	var start := advance
	# D141: desde la fila de la pared todos salen por el mismo borde: nada más allá del otro.
	# (Un diccionario: la lambda lo ve aunque cambie después.)
	var wall := {"far_end": INF}
	if _at_wall(advance, index):
		for post in advance.wall_posts:
			wall["far_end"] = minf(wall["far_end"], post.dot(advance.wall_exit) - STACK_MAX_GAP)
	rules.keep = func(candidate: CoverCandidate) -> bool:
		if _depth(start, candidate.position) > limit:
			return false
		if wall["far_end"] < INF and candidate.position.dot(start.wall_exit) < wall["far_end"]:
			return false
		if support.is_empty():
			return true
		for point: Vector3 in support:
			if GroundMath.reach_distance(candidate.position, point) <= MAX_SUPPORT_DISTANCE:
				return true
		return false
	if advance.mode == Squad.BoundMode.ALTERNATE:
		# Alternos: por delante del elemento más adelantado; si no se puede, hasta él.
		var own := _distance_left(advance, index)
		var lead := -1
		for other in advance.elements.size():
			if other != index and _distance_left(advance, other) < own - SUCCESSIVE_MARGIN \
					and (lead < 0 or _distance_left(advance, other) < _distance_left(advance, lead)):
				lead = other
		if lead >= 0:
			var centroid := Vector3.ZERO
			var leaders := _alive(advance.elements[lead])
			for unit in leaders:
				centroid += unit.global_position / leaders.size()
			rules.origin = centroid
			var leap := _squad.plan_bound(movers, advance.destination, advance.front, rules)
			if not leap.assignments.is_empty():
				return leap
			rules.origin = Vector3.INF
	var plan := _squad.plan_bound(movers, advance.destination, advance.front, rules)
	if plan.assignments.size() < movers.size() and wall["far_end"] < INF:
		# Sin sitio para todos por ese lado: como si no estuvieran en fila, si así caben más.
		wall["far_end"] = INF
		var open := _squad.plan_bound(movers, advance.destination, advance.front, rules)
		if open.assignments.size() > plan.assignments.size():
			plan = open
	return plan


## D141: todos los del elemento `index` siguen en los puestos de la fila inicial de la pared.
func _at_wall(advance: Advance, index: int) -> bool:
	var units := _alive(advance.elements[index])
	if advance.wall_posts.is_empty() or units.is_empty():
		return false
	for unit in units:
		var held := _cover.held_by(unit.entity_id)
		if held == null or not advance.wall_posts.any(func(post: Vector3) -> bool:
				return GroundMath.reach_distance(post, held.position) < STACK_CLOSE_TOLERANCE):
			return false
	return true


func _physics_process(_delta: float) -> void:
	for command_id: String in _advances.keys():
		if not _advances.has(command_id):
			continue
		var advance: Advance = _advances[command_id]
		# D127: también al empezar, por si el enemigo ya se conoce.
		if (_clock.tick % CONTACT_CHECK_TICKS == 0 or advance.phase == Phase.START) and _check_contact(advance):
			continue
		match advance.phase:
			Phase.START:
				# El frente pudo pasar a ser el del enemigo (`_check_contact`).
				advance.rally = needs_rally(_alive(advance.all_ids()), advance.front)
				if advance.rally:
					_begin_rally(advance)
				else:
					_start_from_wall(advance)
					_begin_cover(advance)
			Phase.RALLY:
				if _bound_done(advance):
					_end_rally(advance)
			Phase.COVER:
				if _clock.tick >= advance.until_tick:
					if _may_bound(advance):
						advance.holding = false
						_begin_bound(advance)
					else:
						advance.holding = true
						advance.until_tick = _clock.tick + int(HOLD_RECHECK_SECONDS * SimulationClock.TICKS_PER_SECOND)
						_keep_suppressing(advance)
			Phase.BOUND:
				if not advance.stack.is_empty():
					_step_stack(advance)
				if _bound_done(advance):
					_end_bound(advance)
			Phase.REACT:
				if _bound_done(advance):
					_end_react(advance)
			Phase.DIRECT:
				if _bound_done(advance):
					_finish(advance)


## Prudencia (D127): no se sale a saltar si alguno de los que saldrían está suprimido o si el
## escuadrón tuvo una baja hace menos de CASUALTY_PAUSE_SECONDS. Mientras tanto siguen a
## cubierto y el otro elemento sigue suprimiendo; el avance sigue cuando amaina el fuego.
func _may_bound(advance: Advance) -> bool:
	if not hold_under_fire:
		return true
	if _clock.tick - advance.last_casualty_tick < int(CASUALTY_PAUSE_SECONDS * SimulationClock.TICKS_PER_SECOND):
		return false
	for unit in _alive(advance.elements[advance.moving]):
		if unit.suppression.is_suppressed():
			return false
	# D129: nadie sale sin alguien que lo cubra de verdad (quieto y sin suprimir).
	var covering := _alive(advance.others(advance.moving))
	return covering.is_empty() or covering.any(func(unit: Soldier) -> bool:
		return not unit.locomotion.is_moving and not unit.suppression.is_suppressed())


## Mientras esperan, quien cubre y ya no suprime vuelve a suprimir (D127).
func _keep_suppressing(advance: Advance) -> void:
	var covering := _alive(advance.others(advance.moving))
	for i in covering.size():
		var unit := covering[i]
		if not unit.fire_control.is_suppressing and not unit.fire_control.is_attacking:
			_suppress_from(unit, i)


## Reacción al enemigo (D126). Con amenazas conocidas que vienen de un lado del que el avance
## no se está cubriendo (a más de 60° de su frente), o en el tramo directo (al descubierto),
## todos se ponen a cubierto de ellas (REACT) y el avance sigue con ese frente: los saltos
## solo usarán sitios que cubran del enemigo. Devuelve si empezó la reacción.
func _check_contact(advance: Advance) -> bool:
	if advance.phase not in [Phase.START, Phase.COVER, Phase.BOUND, Phase.RALLY, Phase.DIRECT]:
		return false
	var units := _alive(advance.all_ids())
	var threat := SquadController.threat_front(units)
	if threat == Vector3.ZERO:
		return false
	if advance.phase != Phase.DIRECT and advance.front.dot(threat) >= SquadController.FRONT_MIN_DOT:
		return false
	advance.front = threat
	# D127: quien ya está a cubierto de cara al enemigo se queda y lo suprime; los demás corren.
	var covering: Array[Soldier] = []
	var exposed: Array[Soldier] = []
	for unit in units:
		var held := _cover.held_by(unit.entity_id)
		if held != null and _cover.is_in_cover(unit) and SquadController.faces_front(held, threat):
			covering.append(unit)
		else:
			exposed.append(unit)
	if exposed.is_empty():
		return false
	_stop_where(advance.elements, func(unit: Soldier) -> bool:
		return unit.fire_control.is_suppressing)
	advance.movers.clear()
	advance.rally = false
	advance.direct = false
	advance.holding = false
	advance.bound_is_final = false
	advance.reset_flags()
	for i in covering.size():
		_suppress_from(covering[i], i)
	var unplaced := _send_to_cover(advance, exposed, func(pending: Array[Soldier], attempt: int) -> CoverLinePlan:
		return _squad.plan_react(pending, threat, REACT_RADII[attempt]))
	# Sin cobertura que los tape: se paran y se tienden (PostureController, D127).
	var stay: Array[String] = []
	for unit: Soldier in unplaced:
		if unit.locomotion.is_moving:
			stay.append(unit.entity_id)
		if postures != null:
			postures.set_low_profile(unit.entity_id)
	if not stay.is_empty():
		_dispatcher.submit(_dispatcher.create_command(Command.Kind.STOP, Command.SQUAD_ISSUER_ID,
			advance.faction_id, stay))
	advance.phase = Phase.REACT
	advance.until_tick = _clock.tick + int(MAX_BOUND_SECONDS * SimulationClock.TICKS_PER_SECOND)
	react_count += 1
	return true


## Manda a `units` a cubrirse, corriendo (TAKE_COVER): con el plan `plan_for.call(pendientes,
## intento)`; los que no caben prueban el plan siguiente (otra cobertura), hasta MAX_REACT_PLANS.
## Quien sale queda en `advance.movers`. Devuelve a los que no tienen sitio.
func _send_to_cover(advance: Advance, units: Array[Soldier], plan_for: Callable) -> Array[Soldier]:
	var pending: Array[Soldier] = units.duplicate()
	for attempt in MAX_REACT_PLANS:
		var plan: CoverLinePlan = plan_for.call(pending, attempt)
		var unplaced: Array[Soldier] = []
		for unit: Soldier in pending:
			var post: CoverEvaluation = plan.assignments.get(unit.entity_id)
			if post == null:
				unplaced.append(unit)
				continue
			var command := _dispatcher.create_command(Command.Kind.TAKE_COVER, Command.SQUAD_ISSUER_ID,
				advance.faction_id, [unit.entity_id] as Array[String], post.position, post.candidate_id)
			command.parameters = {Command.SPRINT_PARAMETER: true}
			if _dispatcher.submit(command).accepted_actor_ids.is_empty():
				unplaced.append(unit)
			else:
				advance.movers.append(unit.entity_id)
		pending = unplaced
		if pending.is_empty() or plan.assignments.is_empty():
			break
	return pending


## A cubierto del enemigo: siguen los saltos hacia el destino, primero la vanguardia, con los
## demás suprimiendo lo que recuerdan.
func _end_react(advance: Advance) -> void:
	_stop_where([advance.movers], func(unit: Soldier) -> bool: return unit.locomotion.is_moving)
	advance.movers.clear()
	advance.moving = _vanguard(advance)
	_begin_cover(advance)


## Último tramo sin coberturas (D126): todos van directo al destino (MOVE, en formación).
func _begin_direct(advance: Advance) -> void:
	var ids: Array[String] = []
	for unit in _alive(advance.all_ids()):
		ids.append(unit.entity_id)
	advance.movers.clear()
	if ids.is_empty():
		_finish(advance)
		return
	var result := _dispatcher.submit(_dispatcher.create_command(Command.Kind.MOVE, Command.SQUAD_ISSUER_ID,
		advance.faction_id, ids, advance.destination))
	advance.movers.assign(result.accepted_actor_ids)
	advance.direct_slots = result.destination_by_actor.duplicate()
	if advance.movers.is_empty():
		_finish(advance)
		return
	advance.direct = true
	advance.phase = Phase.DIRECT
	advance.until_tick = _clock.tick + int(MAX_BOUND_SECONDS * 4.0 * SimulationClock.TICKS_PER_SECOND)
	direct_count += 1


func _begin_cover(advance: Advance) -> void:
	advance.phase = Phase.COVER
	var started := 0
	var covering: Array = advance.others(advance.moving)
	for i in covering.size():
		var unit := _registry.get_entity(covering[i]) as Soldier
		if unit != null and unit.is_capable() and _suppress_from(unit, i):
			started += 1
	var lead := int(LEAD_SECONDS * SimulationClock.TICKS_PER_SECOND) if started > 0 else 0
	advance.until_tick = _clock.tick + lead


## Suprime la última posición de una amenaza recordada a la que llegue su línea; cada
## soldado empieza por una distinta (`index`) para repartir el fuego.
func _suppress_from(unit: Soldier, index: int) -> bool:
	if unit.fire_stance == Soldier.FireStance.HOLD_FIRE or unit.weapon.is_out_of_ammo():
		return false
	var threats := unit.memory.strongest(AutonomousCover.MAX_THREATS)
	for k in threats.size():
		var point := threats[(index + k) % threats.size()].last_position
		if not unit.fire_control.suppress_blocker(point).is_empty():
			continue
		var command := _dispatcher.create_command(Command.Kind.SUPPRESS, Command.SQUAD_ISSUER_ID,
			unit.faction_id, [unit.entity_id] as Array[String], point)
		command.parameters = {Command.SECONDS_PARAMETER: LEAD_SECONDS + MAX_BOUND_SECONDS}
		return not _dispatcher.submit(command).accepted_actor_ids.is_empty()
	return false


func _begin_bound(advance: Advance) -> void:
	var movers := _alive(advance.elements[advance.moving])
	advance.movers.clear()
	advance.stack.clear()
	if not movers.is_empty():
		var at_wall := _at_wall(advance, advance.moving)
		var plan := _plan_for(advance, advance.moving)
		advance.bound_is_final = plan.is_final
		var placed: Array[Soldier] = []
		for unit in movers:
			if plan.assignments.has(unit.entity_id):
				placed.append(unit)
		var order := stack_order(placed, plan.assignments, advance.destination,
			advance.wall_exit if at_wall else Vector3.ZERO)
		if order.size() >= 2:
			# D139: en fila, uno tras otro (`_step_stack`); cuentan como que salen ya.
			for unit in order:
				advance.stack.append({"id": unit.entity_id, "post": plan.assignments[unit.entity_id]})
				advance.movers.append(unit.entity_id)
			advance.stack_exit = advance.wall_exit if at_wall else _stack_exit(order, plan.assignments, advance.destination)
			advance.stack_last_id = ""
			_begin_stack_step(advance)
			stack_count += 1
		else:
			for unit in placed:
				if _send_post(advance, unit, plan.assignments[unit.entity_id]):
					advance.movers.append(unit.entity_id)
	if advance.movers.is_empty():
		advance.stuck[advance.moving] = true
		_next_turn(advance)
		return
	for index in advance.elements.size():
		if index != advance.moving:
			advance.stuck[index] = false
	advance.phase = Phase.BOUND
	advance.until_tick = _clock.tick + int(MAX_BOUND_SECONDS * SimulationClock.TICKS_PER_SECOND)
	advance.bounds += 1
	bound_count += 1


## Manda a `unit` a su puesto del salto (TAKE_COVER corriendo); false si no lo acepta.
func _send_post(advance: Advance, unit: Soldier, post: CoverEvaluation) -> bool:
	var command := _dispatcher.create_command(Command.Kind.TAKE_COVER, Command.SQUAD_ISSUER_ID,
		advance.faction_id, [unit.entity_id] as Array[String], post.position, post.candidate_id)
	command.parameters = {Command.SPRINT_PARAMETER: sprint}
	return not _dispatcher.submit(command).accepted_actor_ids.is_empty()


## D139: el orden de salida si `units` están en fila en la misma cara de una cobertura (el que
## está en el borde hacia donde van, primero); vacío si no lo están.
## D141: `exit`, si no es cero, es el borde ya decidido (la fila del escuadrón).
func stack_order(units: Array[Soldier], posts: Dictionary, destination: Vector3,
		exit: Vector3 = Vector3.ZERO) -> Array[Soldier]:
	var none: Array[Soldier] = []
	if units.size() < 2 or _cover == null:
		return none
	var surface := ""
	var normal := Vector3.ZERO
	for unit in units:
		var held := _cover.held_by(unit.entity_id)
		if held == null or held.surface_id.is_empty() or not _cover.is_in_cover(unit) \
				or unit.locomotion.is_moving or unit.posture.is_prone():
			return none
		if surface.is_empty():
			surface = held.surface_id
			normal = GroundMath.flat(held.normal).normalized()
		elif held.surface_id != surface:
			return none
	if exit.is_zero_approx():
		exit = _stack_exit(units, posts, destination, normal) if not posts.is_empty() \
			else _wall_exit(units, destination, normal)
	var order: Array[Soldier] = units.duplicate()
	order.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var da := a.global_position.dot(exit)
		var db := b.global_position.dot(exit)
		return da > db if not is_equal_approx(da, db) else a.entity_id < b.entity_id)
	for i in range(1, order.size()):
		if absf((order[i - 1].global_position - order[i].global_position).dot(exit)) > STACK_MAX_GAP:
			return none
	return order


## D139: a lo largo de la cara, hacia el borde por el que pasan: hacia donde quedan sus puestos
## nuevos (o, si quedan justo enfrente, el destino).
func _stack_exit(units: Array, posts: Dictionary, destination: Vector3, normal: Vector3 = Vector3.ZERO) -> Vector3:
	if normal.is_zero_approx():
		var held := _cover.held_by((units[0] as Soldier).entity_id)
		normal = GroundMath.flat(held.normal).normalized() if held != null else Vector3.FORWARD
	var along := Vector3.UP.cross(normal).normalized()
	var toward := 0.0
	var center := Vector3.ZERO
	for unit: Soldier in units:
		var post: CoverEvaluation = posts[unit.entity_id]
		toward += (post.position - unit.global_position).dot(along)
		center += unit.global_position
	if absf(toward) < 0.5:
		toward = (destination - center / units.size()).dot(along)
	return along if toward >= 0.0 else -along


## D141: todo el escuadrón, quieto y a cubierto, en fila en la misma cara de una pared: los
## binomios se rehacen en el orden de la fila (el primero, los dos del borde por el que se sale
## hacia el destino) y abre el del borde. Cada salto sale en fila (D139): el primero del binomio
## sube antes al borde y el segundo se pega a él y le toca el hombro. Así salen uno tras otro,
## desde el borde, mientras los demás cubren.
func _start_from_wall(advance: Advance) -> void:
	var units := _alive(advance.all_ids())
	if units.size() != advance.all_ids().size() or units.size() < MIN_MEMBERS:
		return
	var order := stack_order(units, {}, advance.destination)
	if order.size() != units.size():
		return
	_pair_in_order(advance, order)
	# El borde es el que da a los puestos del primer salto: si quedan hacia el otro, la fila
	# empieza por el otro extremo.
	var held := _cover.held_by(order[0].entity_id)
	var along := Vector3.UP.cross(GroundMath.flat(held.normal).normalized()).normalized()
	var first := _alive(advance.elements[0])
	var plan := _plan_for(advance, 0)
	var shift := 0.0
	for unit in first:
		var post: CoverEvaluation = plan.assignments.get(unit.entity_id)
		if post != null:
			shift += (post.position - unit.global_position).dot(along)
	var current := (order[0].global_position - order[order.size() - 1].global_position).dot(along)
	if absf(shift) >= 0.5 and signf(shift) != signf(current):
		order.reverse()
		_pair_in_order(advance, order)
	advance.wall_posts.clear()
	for unit in order:
		advance.wall_posts.append(_cover.held_by(unit.entity_id).position)
	var span := (order[0].global_position - order[order.size() - 1].global_position).dot(along)
	advance.wall_exit = along if span >= 0.0 else -along
	wall_start_count += 1


## D141: binomios de vecinos en el orden de la fila (impar: el último es un trío); abre el
## primero.
func _pair_in_order(advance: Advance, order: Array[Soldier]) -> void:
	var size := 2 if order.size() >= MIN_PAIRS_MEMBERS else 1
	var count := floori(order.size() / float(size))
	var elements: Array = []
	for index in count:
		elements.append([])
	for i in order.size():
		(elements[mini(floori(i / float(size)), count - 1)] as Array).append(order[i].entity_id)
	advance.elements = elements
	advance.reset_flags()
	advance.vanguard = 0
	advance.moving = 0


## D141: el puesto de la fila inicial más allá hacia el borde de salida (`stack_exit`), si
## entre `leader` y él no queda nadie del avance que no salga ahora; si no, INF.
func _free_edge(advance: Advance, leader: Soldier) -> Vector3:
	if advance.wall_posts.is_empty():
		return Vector3.INF
	var edge := advance.wall_posts[0]
	for post in advance.wall_posts:
		if post.dot(advance.stack_exit) > edge.dot(advance.stack_exit):
			edge = post
	var from := leader.global_position.dot(advance.stack_exit)
	var to := edge.dot(advance.stack_exit)
	if to <= from:
		return Vector3.INF
	var leaving: Array = advance.stack.map(func(entry: Dictionary) -> String: return entry["id"])
	for unit in _alive(advance.all_ids()):
		if leaving.has(unit.entity_id) or unit.locomotion.is_moving:
			continue
		var at := unit.global_position.dot(advance.stack_exit)
		if at > from and at < to + STACK_CLOSE_TOLERANCE \
				and GroundMath.reach_distance(unit.global_position, edge) < STACK_MAX_GAP * advance.wall_posts.size():
			return Vector3.INF
	return edge


## D141: a lo largo de la cara (normal `normal`), hacia el borde por el que pasa la ruta de la
## fila al destino: el primer punto de la ruta a más de STACK_CLEAR_DISTANCE de su centro.
func _wall_exit(units: Array, destination: Vector3, normal: Vector3) -> Vector3:
	var along := Vector3.UP.cross(normal).normalized()
	var center := Vector3.ZERO
	for unit: Soldier in units:
		center += unit.global_position / units.size()
	var toward := (destination - center).dot(along)
	var path := NavigationServer3D.map_get_path((units[0] as Soldier).get_world_3d().navigation_map, center,
		destination, true)
	for point in path:
		if GroundMath.reach_distance(point, center) > STACK_CLEAR_DISTANCE:
			toward = (point - center).dot(along)
			break
	return along if toward >= 0.0 else -along


## D139: el siguiente de la fila. Con alguien detrás, primero se pega a él (CLOSE) y le toca el
## hombro (TAP); el último sale sin toque. Antes, el que salió antes se aleja (CLEAR).
func _begin_stack_step(advance: Advance) -> void:
	if not advance.stack_last_id.is_empty():
		advance.stack_step = StackStep.CLEAR
		advance.stack_until_tick = _clock.tick + int(STACK_MAX_WAIT_SECONDS * SimulationClock.TICKS_PER_SECOND)
		return
	_begin_close(advance)


func _begin_close(advance: Advance) -> void:
	var leader := _registry.get_entity(advance.stack[0]["id"]) as Soldier
	var follower := _stack_follower(advance)
	advance.stack_step = StackStep.CLOSE
	advance.stack_until_tick = _clock.tick + int(STACK_CLOSE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	if leader == null:
		return
	var leader_spot := leader.global_position
	# D141: en la fila del escuadrón, el primero del salto sube al borde que dejaron los que
	# salieron antes, y el de detrás con él.
	var edge := _free_edge(advance, leader) if advance.stack_last_id.is_empty() else Vector3.INF
	if edge.is_finite() and GroundMath.reach_distance(leader.global_position, edge) > STACK_CLOSE_TOLERANCE:
		leader_spot = edge
		_step_to(advance, leader, leader_spot)
	if follower == null:
		return
	var spot := leader_spot - advance.stack_exit * STACK_DISTANCE
	if GroundMath.reach_distance(follower.global_position, spot) <= STACK_CLOSE_TOLERANCE:
		return
	# D144: si en ese sitio hay un compañero que se queda (otro binomio entre los dos), no se
	# empuja contra él: el de detrás sale después desde su puesto, sin toque.
	if _spot_taken(advance, spot):
		advance.stack[1]["untapped"] = true
		return
	_step_to(advance, follower, spot)


## D144: un compañero del avance que no sale en este salto ocupa `spot`.
func _spot_taken(advance: Advance, spot: Vector3) -> bool:
	var leaving: Array = advance.stack.map(func(entry: Dictionary) -> String: return entry["id"])
	for unit in _alive(advance.all_ids()):
		if not leaving.has(unit.entity_id) and GroundMath.reach_distance(unit.global_position, spot) < STACK_DISTANCE * 0.75:
			return true
	return false


## Unos pasos a `spot` dentro de la fila (MOVE precisa, al paso).
func _step_to(advance: Advance, unit: Soldier, spot: Vector3) -> void:
	var command := _dispatcher.create_command(Command.Kind.MOVE, Command.SQUAD_ISSUER_ID, advance.faction_id,
		[unit.entity_id] as Array[String], spot)
	command.parameters = {Command.PRECISE_PARAMETER: true}
	_dispatcher.submit(command)


## El de detrás del que sale ahora (vivo y capaz), o null; también null si no pudo pegarse (D144).
func _stack_follower(advance: Advance) -> Soldier:
	if advance.stack.size() < 2:
		return null
	if advance.stack[1].get("untapped", false):
		return null
	var follower := _registry.get_entity(advance.stack[1]["id"]) as Soldier
	return follower if follower != null and follower.is_capable() else null


func _step_stack(advance: Advance) -> void:
	var entry: Dictionary = advance.stack[0]
	var leader := _registry.get_entity(entry["id"]) as Soldier
	if leader == null or not leader.is_capable():
		advance.stack.pop_front()
		if not advance.stack.is_empty():
			_begin_close(advance)
		return
	var follower := _stack_follower(advance)
	match advance.stack_step:
		StackStep.CLEAR:
			var last := _registry.get_entity(advance.stack_last_id) as Soldier
			var gone := last == null or not last.is_capable() \
				or GroundMath.reach_distance(last.global_position, leader.global_position) >= STACK_CLEAR_DISTANCE
			if gone or _clock.tick >= advance.stack_until_tick:
				_begin_close(advance)
		StackStep.CLOSE:
			if (leader.locomotion.is_moving or follower != null and follower.locomotion.is_moving) \
					and _clock.tick < advance.stack_until_tick:
				return
			if follower == null:
				_stack_go(advance, leader)
				return
			leader.face(advance.stack_exit)
			follower.face(leader.global_position - follower.global_position)
			follower.tap_shoulder(leader, TAP_SECONDS)
			tap_count += 1
			advance.stack_step = StackStep.TAP
			advance.stack_until_tick = _clock.tick + int(TAP_GO_SECONDS * SimulationClock.TICKS_PER_SECOND)
		StackStep.TAP:
			if _clock.tick >= advance.stack_until_tick:
				_stack_go(advance, leader)


## Sale el primero de la fila; si quedan, el siguiente empieza su turno.
func _stack_go(advance: Advance, leader: Soldier) -> void:
	var entry: Dictionary = advance.stack.pop_front()
	if not _send_post(advance, leader, entry["post"]):
		advance.movers.erase(leader.entity_id)
	advance.stack_last_id = leader.entity_id
	if not advance.stack.is_empty():
		_begin_stack_step(advance)


## Todos, corriendo, a la cobertura más cercana que cubra del frente (D124). Sin plan, se
## salta el reagrupamiento y empiezan los saltos.
func _begin_rally(advance: Advance) -> void:
	var units := _alive(advance.all_ids())
	advance.movers.clear()
	# D127: si en la primera cobertura no caben todos, los que faltan van a la siguiente.
	_send_to_cover(advance, units, func(pending: Array[Soldier], attempt: int) -> CoverLinePlan:
		var plan := _squad.plan_rally(pending, advance.destination, advance.front) if not pending.is_empty() \
			else CoverLinePlan.new()
		if attempt == 0:
			advance.bound_is_final = plan.is_final
		return plan)
	if advance.movers.is_empty():
		advance.rally = false
		_begin_cover(advance)
		return
	advance.phase = Phase.RALLY
	advance.until_tick = _clock.tick + int(MAX_BOUND_SECONDS * SimulationClock.TICKS_PER_SECOND)
	rally_count += 1


## Llegaron (o se acabó el tiempo): si esa cobertura ya es la del destino, se acaba; si no,
## empiezan los saltos, primero la vanguardia.
func _end_rally(advance: Advance) -> void:
	_stop_where([advance.movers], func(unit: Soldier) -> bool: return unit.locomotion.is_moving)
	advance.rally = false
	advance.movers.clear()
	if advance.bound_is_final:
		for index in advance.elements.size():
			advance.at_destination[index] = true
		_finish(advance)
		return
	advance.moving = _vanguard(advance)
	_begin_cover(advance)


func _bound_done(advance: Advance) -> bool:
	if _clock.tick >= advance.until_tick:
		return true
	if not advance.stack.is_empty():
		return false
	for entity_id in advance.movers:
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null and unit.is_capable() and unit.locomotion.is_moving:
			return false
	return true


func _end_bound(advance: Advance) -> void:
	advance.stack.clear()
	_stop_where([advance.movers], func(unit: Soldier) -> bool: return unit.locomotion.is_moving)
	if advance.bound_is_final:
		advance.at_destination[advance.moving] = true
	_next_turn(advance)


## Siguiente elemento que salta (D129); si ninguno puede, se acaba.
## - Sucesivos: el siguiente, en orden, tras el que acaba de saltar (la vanguardia vuelve a
##   salir cuando los demás la han alcanzado).
## - Alternos: el más retrasado; empates, en el mismo orden.
## Si solo puede el que acaba de saltar, otra vez él.
func _next_turn(advance: Advance) -> void:
	var count := advance.elements.size()
	var next := -1
	var next_distance := -INF
	for k in range(1, count + 1):
		var element := (advance.moving + k) % count
		if _alive(advance.elements[element]).is_empty() or advance.at_destination[element] or advance.stuck[element]:
			continue
		if advance.mode == Squad.BoundMode.SUCCESSIVE:
			next = element
			break
		var distance := snappedf(_distance_left(advance, element), 0.5)
		if distance > next_distance:
			next = element
			next_distance = distance
	if next >= 0:
		advance.moving = next
		_begin_cover(advance)
		return
	# D126: nadie puede saltar más y no han llegado. Sin enemigo conocido, el último tramo va
	# directo; con él, se quedan a cubierto (BLOCKED) en vez de exponerse.
	var pending := false
	for element in count:
		pending = pending or (not _alive(advance.elements[element]).is_empty() and not advance.at_destination[element])
	if pending:
		if SquadController.threat_front(_alive(advance.all_ids())) == Vector3.ZERO:
			_begin_direct(advance)
			return
		_dispatcher.notify(HOLDING_COVER % advance.command_id)
	_finish(advance)


func _finish(advance: Advance) -> void:
	_advances.erase(advance.command_id)
	_stop_where(advance.elements, func(unit: Soldier) -> bool: return unit.fire_control.is_suppressing)
	for element in advance.elements.size():
		for entity_id: String in advance.elements[element]:
			var slot: Vector3 = advance.direct_slots.get(entity_id, Vector3.INF)
			var arrived := _arrived_direct(entity_id, advance.destination, slot) if advance.direct \
				else advance.at_destination[element] and _arrived(entity_id, advance.destination)
			member_finished.emit(advance.command_id, entity_id,
				OrderOutcome.Kind.ARRIVED if arrived else OrderOutcome.Kind.BLOCKED)


## Tras el tramo directo (D126): parado cerca del destino.
func _arrived_direct(entity_id: String, destination: Vector3, slot: Vector3) -> bool:
	var unit := _registry.get_entity(entity_id) as Soldier
	return unit != null and unit.is_capable() and not unit.locomotion.is_moving \
		and (GroundMath.reach_distance(unit.global_position, destination) <= DIRECT_ARRIVE_DISTANCE
			or slot.is_finite() and GroundMath.reach_distance(unit.global_position, slot) <= DIRECT_ARRIVE_DISTANCE)


## Llegó si está en su puesto, en la línea del destino.
func _arrived(entity_id: String, destination: Vector3) -> bool:
	var unit := _registry.get_entity(entity_id) as Soldier
	var held := _cover.held_by(entity_id)
	return unit != null and held != null and _cover.is_in_cover(unit) \
		and GroundMath.reach_distance(held.position, destination) <= _weights.search_radius


## STOP (emisor `squad`) a los soldados vivos de `groups` que cumplan `condition`.
func _stop_where(groups: Array, condition: Callable) -> void:
	var ids: Array[String] = []
	for group: Array in groups:
		for unit in _alive(group):
			if condition.call(unit):
				ids.append(unit.entity_id)
	if ids.is_empty():
		return
	var faction_id := (_registry.get_entity(ids[0]) as Soldier).faction_id
	_dispatcher.submit(_dispatcher.create_command(Command.Kind.STOP, Command.SQUAD_ISSUER_ID, faction_id, ids))


func _alive(ids: Array) -> Array[Soldier]:
	var units: Array[Soldier] = []
	for entity_id: String in ids:
		var unit := _registry.get_entity(entity_id) as Soldier
		if unit != null and unit.is_capable():
			units.append(unit)
	return units


## Saca a `entity_id` de su avance, si está en uno; un avance sin nadie se borra.
func _remove(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	var command_id := advance_of(entity_id)
	if command_id.is_empty():
		return
	var advance: Advance = _advances[command_id]
	if outcome == OrderOutcome.Kind.ACTOR_DOWN:
		advance.last_casualty_tick = _clock.tick
	(advance.elements[advance.element_of(entity_id)] as Array).erase(entity_id)
	advance.movers.erase(entity_id)
	if advance.all_ids().is_empty():
		_advances.erase(command_id)
	member_finished.emit(command_id, entity_id, outcome)


## Una orden del jugador (que no sea de postura) saca del avance a quien la acepta.
func _on_command_resolved(result: CommandResult) -> void:
	if result.issuer_id == Command.AUTONOMOUS_ISSUER_ID or result.issuer_id == Command.SQUAD_ISSUER_ID:
		return
	if result.kind == Command.Kind.keys()[Command.Kind.SET_FIRE_STANCE]:
		return
	var outcome := OrderOutcome.Kind.CANCELLED if result.kind == Command.Kind.keys()[Command.Kind.STOP] \
		else OrderOutcome.Kind.SUPERSEDED
	for actor_id in result.accepted_actor_ids:
		var command_id := advance_of(actor_id)
		if not command_id.is_empty() and command_id != result.command_id:
			_remove(actor_id, outcome)

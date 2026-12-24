class_name TrafficCoordinator
extends Node

## Turnos de salida (D142). Uno por batalla. Cuando varios soldados quietos de un bando reciben
## a la vez una orden de moverse (MOVE de grupo, TAKE_COVER, OCCUPY_COVER_LINE), CommandDispatcher
## los apunta (`enlist`) y esperan (`Locomotion.wait_turn`) hasta que les toca:
## - Se compara la ruta que va a seguir cada uno (`Locomotion.planned_route`) con la de los
##   demás. Si pasa por el sitio de otro, sale antes el otro; si otro pasa por su destino antes
##   de que llegue, espera a que pase; si dos rutas se cruzan casi a la vez, pasa antes el que
##   llega antes al cruce. El que espera sale cuando el otro ha avanzado lo bastante.
## - Con eso se ordenan (de delante hacia atrás si no hay conflicto) y se rompen los ciclos.
## - Si alguno sale de cobertura y la orden no es autónoma, antes de salir se ponen de acuerdo
##   (AGREE_SECONDS) y luego salen de uno en uno cada STAGGER_SECONDS, en ese orden.
## - Nadie espera más de MAX_WAIT_SECONDS.
## Solo retrasa la salida: no cambia rutas ni destinos ni concede conocimiento. Único escritor de
## `Locomotion.wait_turn` (lo borra también Locomotion al terminar o con otro destino).

## Después de los demás servicios: apunta a todos los que recibieron orden en este cuadro.
const PHYSICS_PRIORITY: int = 20
## Dos rutas «pasan por el mismo sitio» a menos de esto.
const CONFLICT_RADIUS: float = 0.9
const SAMPLE_STEP: float = 0.5
## Lo primero de la ruta (salir de su propio sitio) no cuenta como conflicto.
const START_SKIP: float = 0.3
## Lo último de la ruta (asentarse en el destino) tampoco.
const END_SKIP: float = 0.5
## Un sitio cuenta como conflicto si la ruta se le acerca al menos esto más que su principio
## (o su final): dos vecinos de pared que salen hacia atrás no se estorban.
const MIN_APPROACH_GAIN: float = 0.2
## Dos rutas se cruzan «a la vez» si llegan al cruce con menos de esto de diferencia de ruta.
const CROSS_WINDOW: float = 2.0
## Si llega a su destino esto o más después de que el otro lo pase, no espera.
const ARRIVE_MARGIN: float = 2.0
## Cuánto tiene que haber avanzado el otro más allá del sitio en conflicto…
const PASS_MARGIN: float = 1.2
## …descontando esta fracción de lo que el que espera tiene que andar hasta él.
const LEAD_FACTOR: float = 0.5
## Avance mínimo del otro para soltar al que espera.
const MIN_PASS: float = 0.6
const AGREE_SECONDS: float = 0.6
const STAGGER_SECONDS: float = 0.35
const MAX_WAIT_SECONDS: float = 5.0


## Ruta prevista de un soldado y lo que ya ha recorrido de ella.
class Track:
	var route: PackedVector3Array
	## Longitud acumulada hasta cada punto de `route`.
	var arc: PackedFloat32Array
	var progress: float = 0.0
	var _segment: int = 0

	func _init(points: PackedVector3Array) -> void:
		route = points
		arc.resize(points.size())
		for i in range(1, points.size()):
			arc[i] = arc[i - 1] + GroundMath.flat_distance(points[i - 1], points[i])

	func length() -> float:
		return arc[arc.size() - 1] if not arc.is_empty() else 0.0

	func start() -> Vector3:
		return route[0]

	func end() -> Vector3:
		return route[route.size() - 1]

	## Puntos cada `step` metros: [[posición, longitud], …].
	func samples(step: float) -> Array:
		var points: Array = []
		var s := 0.0
		var total := length()
		while s <= total:
			points.append([point_at(s), s])
			s += step
		if route.size() > 0:
			points.append([end(), total])
		return points

	func point_at(s: float) -> Vector3:
		for i in range(1, route.size()):
			if arc[i] >= s:
				var span := arc[i] - arc[i - 1]
				return route[i - 1].lerp(route[i], (s - arc[i - 1]) / span if span > 0.0 else 1.0)
		return end()

	## Proyecta `position` en la ruta, hacia delante desde lo ya recorrido.
	func update(position: Vector3) -> void:
		var best := INF
		var best_s := progress
		for i in range(_segment, mini(_segment + 6, route.size() - 1)):
			var a := GroundMath.flat(route[i])
			var b := GroundMath.flat(route[i + 1])
			var ab := b - a
			var t := clampf((GroundMath.flat(position) - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var distance := GroundMath.flat(position).distance_to(a + ab * t)
			if distance < best:
				best = distance
				best_s = arc[i] + ab.length() * t
				if best_s >= progress:
					_segment = i
		progress = maxf(progress, best_s)


## Un soldado apuntado: su ruta, cuándo puede salir y a quién espera.
class Turn:
	var unit: Soldier
	var from_cover: bool
	## Va a un puesto de cobertura (se para justo en el sitio, no en un hueco de la marcha).
	var to_cover: bool
	var track: Track
	var not_before_tick: int = 0
	var deadline_tick: int = 0
	## Espera a que cada `first` haya recorrido `need` metros de su ruta: [{first: Turn, need}].
	var after: Array[Dictionary] = []


var enabled: bool = true
## Soldados que tuvieron que esperar su turno (pruebas y medidas).
var wait_count: int = 0
var _clock: SimulationClock
## Apuntados en este cuadro (aún sin turno).
var _batch: Array[Dictionary] = []
## Soldier -> Turn de los que esperan.
var _waiting: Dictionary = {}


func setup(clock: SimulationClock) -> void:
	_clock = clock
	process_physics_priority = PHYSICS_PRIORITY


## `unit` acaba de recibir una orden de moverse estando quieto; `from_cover`, si estaba en su
## puesto; `to_cover`, si va a uno.
## puesto. Espera hasta que le toque.
func enlist(unit: Soldier, from_cover: bool, to_cover: bool = false) -> void:
	if not enabled or _clock == null or not unit.locomotion.is_moving:
		return
	unit.locomotion.wait_turn = true
	_batch.append({"unit": unit, "from_cover": from_cover, "to_cover": to_cover})


func is_waiting(entity_id: String) -> bool:
	for unit: Object in _waiting:
		if is_instance_valid(unit) and (unit as Soldier).entity_id == entity_id:
			return true
	return false


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	if not _batch.is_empty():
		var batch := _batch
		_batch = []
		_plan(batch)
	for key: Object in _waiting.keys():
		var turn: Turn = _waiting[key]
		if not is_instance_valid(key):
			_waiting.erase(key)
			continue
		var unit := key as Soldier
		if not unit.is_capable() or not unit.locomotion.is_moving or not unit.locomotion.wait_turn:
			_waiting.erase(unit)
		elif _clock.tick >= turn.deadline_tick or _clock.tick >= turn.not_before_tick and _clear(turn):
			_release(turn)


func _plan(batch: Array[Dictionary]) -> void:
	var by_unit: Dictionary = {}
	for entry in batch:
		var unit: Soldier = entry["unit"]
		if is_instance_valid(unit) and unit.is_capable() and unit.locomotion.is_moving and unit.locomotion.wait_turn:
			by_unit[unit] = entry
	var groups: Dictionary = {}
	for unit: Soldier in by_unit:
		var turn := Turn.new()
		turn.unit = unit
		turn.from_cover = by_unit[unit]["from_cover"]
		turn.to_cover = by_unit[unit]["to_cover"]
		turn.track = Track.new(unit.locomotion.planned_route())
		if not groups.has(unit.faction_id):
			groups[unit.faction_id] = []
		groups[unit.faction_id].append(turn)
	for faction: String in groups:
		_plan_group(groups[faction])


func _plan_group(turns: Array) -> void:
	if turns.size() == 1:
		_release(turns[0])
		return
	var leaving := false
	var starts := Vector3.ZERO
	var ends := Vector3.ZERO
	for turn: Turn in turns:
		leaving = leaving or turn.from_cover
		starts += turn.track.start() / turns.size()
		ends += turn.track.end() / turns.size()
	var forward := GroundMath.flat(ends - starts)
	forward = forward.normalized() if forward.length() > 0.1 else Vector3.ZERO
	# Prioridad sin conflictos: de delante hacia atrás, en el orden de la columna (D145: menos
	# ruta, más adelante; como RouteShaper.assign_slots) y por ID.
	var ahead := func(a: Turn, b: Turn) -> bool:
		var la := a.track.length() - _slot_depth(a, ends, forward)
		var lb := b.track.length() - _slot_depth(b, ends, forward)
		return la < lb if not is_equal_approx(la, lb) else a.unit.entity_id < b.unit.entity_id
	var edges: Array[Dictionary] = []
	for i in turns.size():
		for j in range(i + 1, turns.size()):
			var edge := _conflict(turns[i], turns[j])
			if not edge.is_empty():
				edges.append(edge)
	var rank := _rank(turns, edges, ahead)
	var now := _clock.tick
	var agree := int(AGREE_SECONDS * SimulationClock.TICKS_PER_SECOND) if leaving else 0
	var stagger := int(STAGGER_SECONDS * SimulationClock.TICKS_PER_SECOND) if leaving else 0
	for edge in edges:
		# Un ciclo roto deja aristas contra el orden: no se esperan.
		if rank[edge["first"]] < rank[edge["waiter"]]:
			(edge["waiter"] as Turn).after.append({"first": edge["first"], "need": edge["need"]})
	for turn: Turn in turns:
		turn.not_before_tick = now + agree + rank[turn] * stagger
		turn.deadline_tick = now + agree + int(MAX_WAIT_SECONDS * SimulationClock.TICKS_PER_SECOND)
		if turn.not_before_tick <= now and turn.after.is_empty():
			_release(turn)
		else:
			_waiting[turn.unit] = turn
			wait_count += 1


## Lo adelantado que está el destino de `turn` en el grupo (hacia `forward` desde el centro de
## los destinos): quien va a un hueco más adelantado tiene más ruta pero va delante.
static func _slot_depth(turn: Turn, ends: Vector3, forward: Vector3) -> float:
	return (turn.track.end() - ends).dot(forward)


## Orden de salida: topológico sobre las aristas (el primero antes que el que espera) y, entre
## los libres, `ahead`. Un ciclo se rompe soltando al mejor según `ahead` de los que quedan.
func _rank(turns: Array, edges: Array[Dictionary], ahead: Callable) -> Dictionary:
	var remaining: Array = turns.duplicate()
	var rank: Dictionary = {}
	while not remaining.is_empty():
		var free: Array = remaining.filter(func(turn: Turn) -> bool:
			for edge in edges:
				if edge["waiter"] == turn and remaining.has(edge["first"]):
					return false
			return true)
		if free.is_empty():
			free = remaining
		free.sort_custom(ahead)
		rank[free[0]] = rank.size()
		remaining.erase(free[0])
	return rank


## Primer conflicto entre las rutas de `a` y `b`: {first, waiter, need} o vacío. Si hay varios
## que piden órdenes opuestos, manda el que antes encuentra el que tendría que esperar.
func _conflict(a: Turn, b: Turn) -> Dictionary:
	var samples_a := a.track.samples(SAMPLE_STEP)
	var samples_b := b.track.samples(SAMPLE_STEP)
	var events: Array[Dictionary] = []
	for pair: Array in [[a, b, samples_a], [b, a, samples_b]]:
		var event := _through_start(pair[0], pair[1], pair[2])
		if not event.is_empty():
			events.append(event)
		event = _through_end(pair[1], pair[0], pair[2])
		if not event.is_empty():
			events.append(event)
	var crossing := _crossing(a, b, samples_a, samples_b)
	if not crossing.is_empty():
		events.append(crossing)
	if events.is_empty():
		return {}
	events.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["at"] < y["at"])
	var first: Turn = events[0]["first"]
	var need := 0.0
	for event in events:
		if event["first"] == first:
			need = maxf(need, event["need"])
	return {"first": first, "waiter": events[0]["waiter"], "need": maxf(need, MIN_PASS)}


## La ruta de `mover` pasa por donde está `stander`: sale antes `stander`.
func _through_start(mover: Turn, stander: Turn, samples: Array) -> Dictionary:
	var spot := stander.track.start()
	var hit := _closest(samples, spot, START_SKIP, mover.track.length() - END_SKIP)
	var base := GroundMath.reach_distance(mover.track.start(), spot)
	if hit.is_empty() or hit[0] >= CONFLICT_RADIUS or hit[0] > base - MIN_APPROACH_GAIN:
		return {}
	return {"first": stander, "waiter": mover, "at": hit[1], "need": PASS_MARGIN - LEAD_FACTOR * hit[1]}


## La ruta de `passer` pasa por el destino de `settler` antes de que este llegue: `settler`
## espera a que pase. A un puesto de cobertura, con LEAD_FACTOR (se para justo en el paso del
## otro, junto a la pared). A un hueco de la marcha, lo justo para que, al mismo paso, el otro
## haya pasado cuando llegue: en una columna el de detrás llega siempre después, y esperar a que
## el de delante pase de verdad lo dejaba parado media marcha.
func _through_end(settler: Turn, passer: Turn, samples: Array) -> Dictionary:
	var spot := settler.track.end()
	var hit := _closest(samples, spot, START_SKIP, passer.track.length() - END_SKIP)
	var base := GroundMath.reach_distance(passer.track.end(), spot)
	var arrival := settler.track.length()
	if hit.is_empty() or hit[0] >= CONFLICT_RADIUS or hit[0] > base - MIN_APPROACH_GAIN \
			or arrival >= hit[1] + ARRIVE_MARGIN:
		return {}
	var lead := LEAD_FACTOR if settler.to_cover else 1.0
	return {"first": passer, "waiter": settler, "at": arrival, "need": hit[1] + PASS_MARGIN - lead * arrival}


## Las dos rutas pasan por el mismo sitio casi a la vez: pasa antes el que llega antes.
func _crossing(a: Turn, b: Turn, samples_a: Array, samples_b: Array) -> Dictionary:
	var best: Array = []
	var best_at := INF
	for sa: Array in samples_a:
		var s_a: float = sa[1]
		if s_a < START_SKIP or s_a > a.track.length() - END_SKIP or s_a >= best_at:
			continue
		for sb: Array in samples_b:
			var s_b: float = sb[1]
			if s_b < START_SKIP or s_b > b.track.length() - END_SKIP or absf(s_a - s_b) >= CROSS_WINDOW \
					or minf(s_a, s_b) >= best_at:
				continue
			if GroundMath.reach_distance(sa[0], sb[0]) < CONFLICT_RADIUS:
				best = [s_a, s_b]
				best_at = minf(s_a, s_b)
	if best.is_empty():
		return {}
	var a_first: bool = best[0] < best[1] or is_equal_approx(best[0], best[1]) and a.unit.entity_id < b.unit.entity_id
	var s_first: float = best[0] if a_first else best[1]
	var s_waiter: float = best[1] if a_first else best[0]
	return {"first": a if a_first else b, "waiter": b if a_first else a, "at": s_waiter,
		"need": s_first + PASS_MARGIN - LEAD_FACTOR * s_waiter}


## [distancia, longitud] del punto de `samples` más cercano a `spot` con longitud en
## [from_s, to_s], o vacío.
static func _closest(samples: Array, spot: Vector3, from_s: float, to_s: float) -> Array:
	var best: Array = []
	for sample: Array in samples:
		var s: float = sample[1]
		if s < from_s or s > to_s:
			continue
		var distance := GroundMath.reach_distance(sample[0], spot)
		if best.is_empty() or distance < best[0]:
			best = [distance, s]
	return best


## Todos a los que espera han avanzado lo bastante (o ya no van por esa ruta).
func _clear(turn: Turn) -> bool:
	for entry in turn.after:
		var first: Turn = entry["first"]
		var unit := first.unit
		if not is_instance_valid(unit) or not unit.is_capable() or not unit.locomotion.is_moving \
				or GroundMath.reach_distance(unit.locomotion.target, first.track.end()) > CONFLICT_RADIUS:
			continue
		first.track.update(unit.global_position)
		if first.track.progress < entry["need"]:
			return false
	return true


func _release(turn: Turn) -> void:
	_waiting.erase(turn.unit)
	if is_instance_valid(turn.unit):
		turn.unit.locomotion.wait_turn = false

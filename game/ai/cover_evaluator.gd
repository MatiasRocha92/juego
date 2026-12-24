class_name CoverEvaluator
extends RefCounted

## Mide con rayos contra el escenario lo bien que protege una posición de las amenazas que
## un soldado recuerda (doc 03 §2). Las amenazas son posiciones de su ThreatMemory,
## ponderadas por confianza: nunca la posición real de un enemigo oculto. La protección es
## direccional: los mismos puntos protegen de un lado y no del otro, así que flanquear la
## reduce sin bonificaciones abstractas. Llamar desde el hilo principal.

## Alturas del cuerpo que se comprueban: cadera, pecho y cabeza.
const BODY_SAMPLE_HEIGHTS: Array[float] = [0.5, Soldier.AIM_HEIGHT, Soldier.HEAD_HEIGHT]
## Puntos de la ruta (en fracción del recorrido) cuya exposición se mide.
const ROUTE_SAMPLES: Array[float] = [0.25, 0.5, 0.75]
const CONGESTION_RADIUS: float = 2.0
const CONGESTION_FULL_COUNT: int = 2
const MAX_PATH_END_ERROR: float = 0.5
## Una ruta que pasa a menos de esto de un punto ocupado lo cruza (dos radios de cuerpo y
## algo de margen para la evitación).
const ROUTE_CLEARANCE: float = 0.9
## JUG-019: margen de la caja con la que `route_crossings` descarta puntos lejanos (m).
const CROSSING_BOX_MARGIN: float = 0.01
const WORLD_MASK: int = 1

## Rayos lanzados desde que se creó el evaluador (para medir el coste).
var rays: int = 0
## JUG-060 (D244): candidate_id -> CoverEvaluation con la protección y la oportunidad ya medidas
## (tomar posiciones en una habitación: las mismas amenazas para todos). Vacío: se miden.
var places: Dictionary = {}
var _space: PhysicsDirectSpaceState3D
var _map: RID
var _weights: CoverWeights
## JUG-019: una consulta por evaluador, reutilizada (mismos parámetros que
## `create(from, to, WORLD_MASK)`); solo cambian los extremos.
var _ray_query := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, WORLD_MASK)


func _init(space: PhysicsDirectSpaceState3D, map: RID, weights: CoverWeights) -> void:
	_space = space
	_map = map
	_weights = weights


## Puntuación de quedarse donde está (sin ruta ni congestión). `post` es la cobertura en
## la que está, si está en una: cuenta asomarse desde ella.
func evaluate_here(soldier: Soldier, threats: Array[ThreatRecord], post: CoverCandidate = null) -> CoverEvaluation:
	var evaluation := CoverEvaluation.new()
	evaluation.position = soldier.global_position
	evaluation.protection = protection_at(soldier.global_position, threats)
	var peeks: Array[Vector3] = []
	if post != null:
		peeks = post.peek_positions
	set_opportunity(evaluation, soldier.global_position, peeks, threats)
	evaluation.compute_total(_weights)
	return evaluation


## Puntuación de ir a `destination`, el punto navegable del candidato. Devuelve null si no
## hay ruta hasta él. `occupied` son los puestos reservados por otros y los aliados
## parados: el navmesh no sabe de unidades y, a lo largo de una pared, la ruta a un puesto
## lejano pasa por encima de los de en medio. Cada punto ocupado que cruza la ruta suma
## congestión: se puede pasar por detrás, pero cuesta y puede acabar en bloqueo.
func evaluate_candidate(soldier: Soldier, candidate: CoverCandidate, destination: Vector3,
		threats: Array[ThreatRecord], allies: Array[Soldier], occupied: Array[Vector3] = []) -> CoverEvaluation:
	var path := NavigationServer3D.map_get_path(_map, soldier.global_position, destination, true)
	if path.is_empty() or GroundMath.reach_distance(path[path.size() - 1], destination) > MAX_PATH_END_ERROR:
		return null
	var evaluation := CoverEvaluation.new()
	evaluation.candidate_id = candidate.candidate_id
	evaluation.position = destination
	evaluation.route = path
	# El navmesh queda unos centímetros sobre el suelo; el cuerpo se mide desde el punto
	# de autor, que está en el suelo, o un muro bajo parecería más bajo de lo que es.
	var place: CoverEvaluation = places.get(candidate.candidate_id)
	if place != null:
		evaluation.protection = place.protection
		evaluation.opportunity = place.opportunity
		evaluation.opportunity_from_peek = place.opportunity_from_peek
	else:
		evaluation.protection = protection_at(candidate.position, threats)
		set_opportunity(evaluation, candidate.position, candidate.peek_positions, threats)
	var length := _path_length(path)
	evaluation.route_cost = clampf(length / (2.0 * _weights.search_radius), 0.0, 1.0)
	var ground_offset := Vector3.UP * (destination.y - candidate.position.y)
	evaluation.route_exposure = _route_exposure(path, length, threats, ground_offset)
	evaluation.congestion = _congestion(soldier, destination, allies, route_crossings(path, occupied))
	evaluation.compute_total(_weights)
	return evaluation


## Fracción ponderada de los puntos del cuerpo en `position` que el escenario tapa desde
## los ojos de cada amenaza. 1 = a cubierto de todas; 0 = totalmente expuesto.
func protection_at(position: Vector3, threats: Array[ThreatRecord]) -> float:
	var covered := 0.0
	var weight := 0.0
	for threat in threats:
		var eye := threat.last_position + Vector3.UP * Soldier.EYE_HEIGHT
		var blocked := 0
		for height in BODY_SAMPLE_HEIGHTS:
			if not _clear(eye, position + Vector3.UP * height):
				blocked += 1
		covered += threat.confidence * blocked / BODY_SAMPLE_HEIGHTS.size()
		weight += threat.confidence
	return covered / weight if weight > 0.0 else 0.0


## Fracción ponderada de amenazas a las que se podría disparar desde `position`: con el
## pecho o la cabeza recordados sin escenario de por medio. Mide la línea de tiro, no el
## alcance: una amenaza vista a 60 m que se acerca entrará en alcance, y elegir por el
## alcance del momento llevaría a esconderse donde luego no se puede disparar.
func opportunity_at(position: Vector3, threats: Array[ThreatRecord]) -> float:
	var muzzle := position + Vector3.UP * Soldier.MUZZLE_HEIGHT
	var open := 0.0
	var weight := 0.0
	for threat in threats:
		weight += threat.confidence
		for height in [Soldier.AIM_HEIGHT, Soldier.HEAD_HEIGHT]:
			if _clear(muzzle, threat.last_position + Vector3.UP * height):
				open += threat.confidence
				break
	return open / weight if weight > 0.0 else 0.0


## Oportunidad desde el punto o, si es mejor, asomándose desde el mejor punto de asomo
## (por `peek_opportunity`). Solo se miran los asomos si podrían mejorar el resultado.
func set_opportunity(evaluation: CoverEvaluation, position: Vector3, peeks: Array[Vector3],
		threats: Array[ThreatRecord]) -> void:
	evaluation.opportunity = opportunity_at(position, threats)
	evaluation.opportunity_from_peek = false
	if peeks.is_empty() or evaluation.opportunity >= _weights.peek_opportunity:
		return
	var best := 0.0
	for peek in peeks:
		best = maxf(best, opportunity_at(peek, threats))
	if best * _weights.peek_opportunity > evaluation.opportunity:
		evaluation.opportunity = best * _weights.peek_opportunity
		evaluation.opportunity_from_peek = true


func _route_exposure(path: PackedVector3Array, length: float, threats: Array[ThreatRecord],
		ground_offset: Vector3) -> float:
	if length <= 0.0:
		return 0.0
	# En ruta basta el pecho: un rayo por amenaza y muestra. Lo que cuenta es el tramo
	# expuesto, no la fracción: correr 3 m al descubierto es mejor que quedarse quieto en él.
	var exposed := 0.0
	var weight := 0.0
	for fraction in ROUTE_SAMPLES:
		var chest := _point_along(path, length * fraction) - ground_offset + Vector3.UP * Soldier.AIM_HEIGHT
		for threat in threats:
			weight += threat.confidence
			if _clear(threat.last_position + Vector3.UP * Soldier.EYE_HEIGHT, chest):
				exposed += threat.confidence
	var exposed_fraction := exposed / weight if weight > 0.0 else 0.0
	return exposed_fraction * clampf(length / (2.0 * _weights.search_radius), 0.0, 1.0)


## Puntos ocupados a menos de ROUTE_CLEARANCE de la ruta.
## JUG-019: la ruta aplanada se calcula una vez y se descartan sin recorrer los tramos los
## puntos que quedan fuera de la caja de la ruta ampliada en ROUTE_CLEARANCE más un margen
## (CROSSING_BOX_MARGIN, muy por encima del redondeo): a esos ningún tramo les queda a menos
## de ROUTE_CLEARANCE. El resultado es el mismo que comprobando todos los tramos.
static func route_crossings(path: PackedVector3Array, occupied: Array[Vector3]) -> int:
	var crossings := 0
	if path.size() < 2:
		return crossings
	var flat_path := PackedVector3Array()
	flat_path.resize(path.size())
	var low := GroundMath.flat(path[0])
	var high := low
	for i in path.size():
		var flat := GroundMath.flat(path[i])
		flat_path[i] = flat
		low = low.min(flat)
		high = high.max(flat)
	var reach := ROUTE_CLEARANCE + CROSSING_BOX_MARGIN
	for point in occupied:
		if point.x < low.x - reach or point.x > high.x + reach or point.z < low.z - reach or point.z > high.z + reach:
			continue
		var flat_point := GroundMath.flat(point)
		for i in range(1, flat_path.size()):
			var closest := Geometry3D.get_closest_point_to_segment(flat_point, flat_path[i - 1], flat_path[i])
			if closest.distance_to(flat_point) < ROUTE_CLEARANCE:
				crossings += 1
				break
	return crossings


## Aliados junto al destino más puntos ocupados que cruza la ruta.
func _congestion(soldier: Soldier, position: Vector3, allies: Array[Soldier], crossings: int) -> float:
	var near := crossings
	for ally in allies:
		if ally != soldier and ally.is_capable() and GroundMath.reach_distance(ally.global_position, position) < CONGESTION_RADIUS:
			near += 1
	return minf(float(near) / CONGESTION_FULL_COUNT, 1.0)


func _clear(from: Vector3, to: Vector3) -> bool:
	rays += 1
	_ray_query.from = from
	_ray_query.to = to
	return _space.intersect_ray(_ray_query).is_empty()


static func _path_length(path: PackedVector3Array) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


static func _point_along(path: PackedVector3Array, distance: float) -> Vector3:
	var left := distance
	for i in range(1, path.size()):
		var segment := path[i - 1].distance_to(path[i])
		if left <= segment and segment > 0.0:
			return path[i - 1].lerp(path[i], left / segment)
		left -= segment
	return path[path.size() - 1]

class_name RescuePlanner
extends RefCounted

## Dónde atender a un abatido (D102, D103; doc 09 §«Selección de rescatista y destino»,
## puntos 5–8). Cálculo puro sobre la física y el navmesh, con lo que sabe el rescatista (sus
## amenazas recordadas), nunca con la posición real de los enemigos:
## - D138 (decisión del usuario): siempre se lleva a cubierto antes de tratarlo; solo se trata en
##   el sitio si ya está bien cubierto (WELL_COVERED: tapado del todo de lo que se sabe), si no
##   hay cobertura alcanzable a tiempo o si no la hay a RADIUS m. Sin amenazas conocidas, cada
##   cobertura se mide contra un enemigo supuesto delante de ella (ASSUMED_DISTANCE m en la
##   dirección que cubre) y el herido cuenta como al descubierto;
## - entre las coberturas a RADIUS m o menos en el plano desde el herido (inclusive),
##   descarta las de otra planta, ocupadas, inaccesibles desde el herido, las que no lo
##   protegen más que donde está, aquellas a las que no cabe la pareja (rescatista y herido:
##   ruta por el navmesh de pareja, más ancho) y aquellas a las que arrastrarlo y tratarlo no
##   cabe en el sangrado que queda. Elige la de menor coste: segundos de arrastre × (1 +
##   EXPOSURE_WEIGHT × fracción de la ruta que ven las amenazas conocidas); a igualdad, la
##   que más protege. D109 (decisión del usuario): un herido al descubierto se lleva siempre a
##   cobertura si hay una alcanzable a tiempo; ya no se compara con tratarlo en el sitio
##   (la regla EXPOSED de D104 se quitó).
## - Valen los sitios donde queda bien cubierto; si no hay ninguno, los que lo protegen al
##   menos PROTECTED y MIN_GAIN más que donde está. Primero los bien cubiertos.
## - Sin ninguna, en el sitio, con el motivo. El radio no se amplía.

const RADIUS: float = 50.0
## Los candidatos algo más lejos se anotan como descartados por el radio (depuración, MED-06).
const RADIUS_REPORT_MARGIN: float = 5.0
const FLOOR_TOLERANCE: float = 0.5
## Protección del cuerpo en el suelo a partir de la cual se considera protegido.
const PROTECTED: float = 0.67
## D138: bien cubierto, tapado de todas las amenazas a las dos alturas del cuerpo tendido.
const WELL_COVERED: float = 1.0
## D138: sin amenazas conocidas, el enemigo supuesto de cada cobertura, delante de ella.
const ASSUMED_DISTANCE: float = 30.0
## D138: sin amenazas conocidas, tendido a esto o menos de un puesto que lo tapa del todo de su
## enemigo supuesto, ya está bien cubierto: se le atiende ahí. Es donde lo deja un arrastre a ese
## puesto (DragRelation.DRAG_DISTANCE por detrás, más la holgura) con margen.
const AT_COVER_DISTANCE: float = DragRelation.DRAG_DISTANCE + DragRelation.MAX_SLACK + 0.2
## Ganancia mínima de protección de una cobertura respecto al sitio.
const MIN_GAIN: float = 0.34
## Velocidad de arrastre (la misma con la que arrastra CasualtyCare).
const DRAG_SPEED: float = 1.0
const TIME_MARGIN_SECONDS: float = 2.0
## Coberturas evaluadas como mucho (las más cercanas): limita rutas y rayos.
const MAX_EVALUATED: int = 40
const MAX_THREATS: int = 3
const LYING_SAMPLE_HEIGHTS: Array[float] = [0.25, 0.5]
const MAX_PATH_END_ERROR: float = 0.5
## El navmesh de pareja queda más lejos de las paredes que los puestos (0,6 m): se acepta
## un final de ruta algo más lejos del puesto, y un herido algo apartado de ese navmesh.
const PAIR_END_TOLERANCE: float = 0.6
## Exposición de la ruta: muestras cada EXPOSURE_STEP m, a EXPOSURE_HEIGHT del suelo.
const EXPOSURE_STEP: float = 2.0
const EXPOSURE_HEIGHT: float = 0.5
const EXPOSURE_WEIGHT: float = 2.0
const WORLD_MASK: int = 1

const OUT_OF_RADIUS: String = "a más de 50 m"
const OTHER_FLOOR: String = "en otra planta"
const OCCUPIED: String = "ocupada"
const UNREACHABLE: String = "inaccesible desde el herido"
const PAIR_BLOCKED: String = "la pareja no cabe por la ruta"
const NO_GAIN: String = "no lo protege más que donde está"
const TOO_SLOW: String = "el arrastre agotaría el sangrado"
const NOT_EVALUATED: String = "no evaluada (más lejos que las primeras 40)"
const NOT_BEST: String = "otra cuesta menos (arrastre y exposición)"


class Plan:
	var in_place: bool = true
	var candidate_id: String = ""
	var destination: Vector3 = Vector3.ZERO
	## Final de la ruta de pareja: donde termina el rescatista, que va delante.
	var drag_end: Vector3 = Vector3.ZERO
	## Donde queda el herido, DragRelation.DRAG_DISTANCE m antes del final; la protección es la de aquí.
	var rest_point: Vector3 = Vector3.ZERO
	## Ruta de la pareja, del herido al destino (navmesh de pareja).
	var pair_path: PackedVector3Array = PackedVector3Array()
	var path_length: float = 0.0
	var drag_seconds: float = 0.0
	## Fracción de la ruta que ven las amenazas conocidas.
	var exposure: float = 0.0
	var protection_here: float = 0.0
	var protection: float = 0.0
	## D138: sin amenazas conocidas; cada cobertura se midió contra un enemigo supuesto.
	var assumed: bool = false
	var reason: String = ""
	## candidate_id → motivo del descarte.
	var rejections: Dictionary = {}

	## «en el sitio: sin amenazas conocidas» o «a CV-12 a 14 m (protege 100 %; …)».
	func describe() -> String:
		if in_place:
			return "en el sitio: %s" % reason
		return "a %s a %.0f m (protege %d %%%s, aquí %d %%; arrastre de %.0f s, ruta vista %d %%)" % [candidate_id,
			path_length, roundi(protection * 100.0), " de un enemigo supuesto" if assumed else "",
			roundi(protection_here * 100.0), drag_seconds, roundi(exposure * 100.0)]


## `seconds_left`: sangrado que quedará al llegar el rescatista. `pair_map` puede no ser
## válido (se usa `map`). `cover` puede ser null (sin reservas que respetar).
static func plan(space: PhysicsDirectSpaceState3D, map: RID, pair_map: RID, candidates: Array[CoverCandidate],
		cover: CoverService, victim_position: Vector3, threats: Array[ThreatRecord],
		seconds_left: float, rescuer_id: String) -> Plan:
	var result := Plan.new()
	var known := threats.slice(0, MAX_THREATS)
	result.assumed = known.is_empty()
	if result.assumed:
		for candidate in candidates:
			if GroundMath.reach_distance(candidate.position, victim_position) <= AT_COVER_DISTANCE \
					and absf(candidate.position.y - victim_position.y) <= FLOOR_TOLERANCE \
					and lying_protection(space, victim_position, [assumed_threat(candidate)]) >= WELL_COVERED:
				result.protection_here = 1.0
				result.reason = "ya está bien cubierto tras %s" % candidate.candidate_id
				return result
	else:
		result.protection_here = lying_protection(space, victim_position, known)
		if result.protection_here >= WELL_COVERED:
			result.reason = "ya está bien cubierto (%d %%)" % roundi(result.protection_here * 100.0)
			return result
	var near: Array[CoverCandidate] = []
	for candidate in candidates:
		var distance := GroundMath.reach_distance(candidate.position, victim_position)
		if distance > RADIUS:
			if distance <= RADIUS + RADIUS_REPORT_MARGIN:
				result.rejections[candidate.candidate_id] = OUT_OF_RADIUS
			continue
		near.append(candidate)
	near.sort_custom(func(a: CoverCandidate, b: CoverCandidate) -> bool:
		return GroundMath.reach_distance(a.position, victim_position) < GroundMath.reach_distance(b.position, victim_position))
	var drag_map := pair_map if pair_map.is_valid() else map
	var start := NavigationServer3D.map_get_closest_point(map, victim_position)
	var pair_start := NavigationServer3D.map_get_closest_point(drag_map, victim_position)
	if GroundMath.reach_distance(pair_start, victim_position) > PAIR_END_TOLERANCE:
		pair_start = Vector3.INF
	var too_slow := 0
	var best_cost := INF
	var best_well := false
	for index in near.size():
		var candidate := near[index]
		if index >= MAX_EVALUATED:
			result.rejections[candidate.candidate_id] = NOT_EVALUATED
			continue
		var option := _evaluate(space, map, drag_map, cover, candidate, start, pair_start, victim_position,
			known, seconds_left, rescuer_id, result.protection_here)
		var reason: String = option.get("reason", "")
		if not reason.is_empty():
			result.rejections[candidate.candidate_id] = reason
			too_slow += 1 if reason == TOO_SLOW else 0
			continue
		var cost: float = option["drag"] * (1.0 + EXPOSURE_WEIGHT * option["exposure"])
		var well: bool = option["protection"] >= WELL_COVERED
		# Bien cubierto antes que medio cubierto; entre iguales, el que menos cuesta.
		if well and not best_well or well == best_well and (cost < best_cost
				or cost == best_cost and option["protection"] > result.protection):
			if not result.candidate_id.is_empty():
				result.rejections[result.candidate_id] = NOT_BEST
			best_cost = cost
			best_well = well
			result.candidate_id = candidate.candidate_id
			result.destination = candidate.position
			result.pair_path = option["path"]
			result.drag_end = result.pair_path[result.pair_path.size() - 1]
			result.rest_point = option["rest"]
			result.protection = option["protection"]
			result.path_length = option["length"]
			result.drag_seconds = option["drag"]
			result.exposure = option["exposure"]
		else:
			result.rejections[candidate.candidate_id] = NOT_BEST
	if not result.candidate_id.is_empty():
		result.in_place = false
		return result
	if too_slow > 0:
		result.reason = TOO_SLOW
	elif near.is_empty():
		result.reason = "sin coberturas a 50 m"
	else:
		result.reason = "sin cobertura útil a 50 m"
	return result


## {"reason"} si se descarta; si no, {"path", "length", "drag", "exposure", "protection", "rest"} (protección donde queda el herido).
## `pair_start` es INF si el herido no está sobre el navmesh de pareja.
static func _evaluate(space: PhysicsDirectSpaceState3D, map: RID, drag_map: RID, cover: CoverService,
		candidate: CoverCandidate, start: Vector3, pair_start: Vector3, victim_position: Vector3, threats: Array,
		seconds_left: float, rescuer_id: String, protection_here: float) -> Dictionary:
	if absf(candidate.position.y - victim_position.y) > FLOOR_TOLERANCE:
		return {"reason": OTHER_FLOOR}
	if cover != null and not cover.is_available(candidate, rescuer_id):
		return {"reason": OCCUPIED}
	if not _reaches(NavigationServer3D.map_get_path(map, start, candidate.position, true), candidate.position, MAX_PATH_END_ERROR):
		return {"reason": UNREACHABLE}
	if threats.is_empty():
		threats = [assumed_threat(candidate)]
	var protection := lying_protection(space, candidate.position, threats)
	if not _useful(protection, protection_here):
		return {"reason": NO_GAIN}
	if not pair_start.is_finite():
		return {"reason": PAIR_BLOCKED}
	var path := NavigationServer3D.map_get_path(drag_map, pair_start, candidate.position, true)
	if not _reaches(path, candidate.position, PAIR_END_TOLERANCE):
		return {"reason": PAIR_BLOCKED}
	var rest := point_back(path, DragRelation.DRAG_DISTANCE)
	var rest_far := point_back(path, DragRelation.DRAG_DISTANCE + DragRelation.MAX_SLACK)
	# El navmesh va algo por encima del suelo: el herido yace a la altura del puesto.
	rest.y = candidate.position.y
	rest_far.y = candidate.position.y
	# Con la holgura del arrastre puede quedar hasta MAX_SLACK m más atrás: vale lo peor.
	var rest_protection := minf(lying_protection(space, rest, threats), lying_protection(space, rest_far, threats))
	if not _useful(rest_protection, protection_here):
		return {"reason": NO_GAIN}
	var length := path_length(path)
	var drag := length / DRAG_SPEED
	# D115: antes de arrastrar, se cuelga el fusil y agarra el chaleco.
	var grip := CasualtyCare.GRIP_SECONDS + Soldier.SLING_SECONDS
	if grip + drag + HealthComponent.TREATMENT_SECONDS + TIME_MARGIN_SECONDS >= seconds_left:
		return {"reason": TOO_SLOW}
	var exposure := route_exposure(space, path, threats)
	return {"path": path, "length": length, "drag": drag, "exposure": exposure,
		"protection": rest_protection, "rest": rest}


static func _reaches(path: PackedVector3Array, target: Vector3, tolerance: float) -> bool:
	return not path.is_empty() and GroundMath.reach_distance(path[path.size() - 1], target) <= tolerance \
		and absf(path[path.size() - 1].y - target.y) <= FLOOR_TOLERANCE


## Punto de `path` a `distance` m antes del final, recorriéndola hacia atrás (el principio si es más corta).
static func point_back(path: PackedVector3Array, distance: float) -> Vector3:
	var left := distance
	for i in range(path.size() - 1, 0, -1):
		var segment := path[i].distance_to(path[i - 1])
		if segment >= left and segment > 0.0:
			return path[i].lerp(path[i - 1], left / segment)
		left -= segment
	return path[0] if not path.is_empty() else Vector3.ZERO


static func path_length(path: PackedVector3Array) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## Fracción de muestras de la ruta (cada EXPOSURE_STEP m, más el final) que ve alguna amenaza
## conocida a EXPOSURE_HEIGHT del suelo.
static func route_exposure(space: PhysicsDirectSpaceState3D, path: PackedVector3Array, threats: Array) -> float:
	var samples := sample_path(path, EXPOSURE_STEP)
	if samples.is_empty():
		return 0.0
	var seen := 0
	for sample in samples:
		for threat: ThreatRecord in threats:
			var eye := threat.last_position + Vector3.UP * Soldier.EYE_HEIGHT
			var query := PhysicsRayQueryParameters3D.create(eye, sample + Vector3.UP * EXPOSURE_HEIGHT, WORLD_MASK)
			if space.intersect_ray(query).is_empty():
				seen += 1
				break
	return float(seen) / samples.size()


## Puntos de `path` cada `step` m desde el principio, más el último.
static func sample_path(path: PackedVector3Array, step: float) -> Array[Vector3]:
	var samples: Array[Vector3] = []
	var next := step
	var travelled := 0.0
	for i in range(1, path.size()):
		var segment := path[i] - path[i - 1]
		var length := segment.length()
		while length > 0.0 and next <= travelled + length:
			samples.append(path[i - 1] + segment * ((next - travelled) / length))
			next += step
		travelled += length
	if not path.is_empty():
		samples.append(path[path.size() - 1])
	return samples


## D138: bien cubierto o, si no, protegido y mejor que donde está.
static func _useful(protection: float, protection_here: float) -> bool:
	return protection >= WELL_COVERED or protection >= PROTECTED and protection >= protection_here + MIN_GAIN


## D138: el enemigo supuesto de `candidate` sin amenazas conocidas: delante de la cobertura, a
## ASSUMED_DISTANCE m en la dirección que cubre, con confianza 1.
static func assumed_threat(candidate: CoverCandidate) -> ThreatRecord:
	var threat := ThreatRecord.new()
	threat.key = "supuesta"
	threat.last_position = candidate.position - GroundMath.flat(candidate.normal).normalized() * ASSUMED_DISTANCE
	return threat


## Fracción ponderada (por confianza) de amenazas desde cuyos ojos el escenario tapa un
## cuerpo tendido en `position`. 1 = tapado de todas.
static func lying_protection(space: PhysicsDirectSpaceState3D, position: Vector3, threats: Array) -> float:
	var covered := 0.0
	var weight := 0.0
	for threat: ThreatRecord in threats:
		var eye := threat.last_position + Vector3.UP * Soldier.EYE_HEIGHT
		var blocked := 0
		for height in LYING_SAMPLE_HEIGHTS:
			var query := PhysicsRayQueryParameters3D.create(eye, position + Vector3.UP * height, WORLD_MASK)
			if not space.intersect_ray(query).is_empty():
				blocked += 1
		covered += threat.confidence * blocked / LYING_SAMPLE_HEIGHTS.size()
		weight += threat.confidence
	return covered / weight if weight > 0.0 else 0.0

class_name FlankRouter
extends RefCounted

## F6-3 (D275): rutas de flanqueo. Entre la ruta más corta del navmesh y unos cuantos desvíos (por
## un punto a un lado del camino, a LATERALS veces la distancia, en el punto medio o a un tercio y
## dos tercios), elige la de menor coste:
##   coste = longitud + DANGER_WEIGHT · longitud expuesta,
## donde la longitud expuesta suma cada tramo de SAMPLE m por el peligro conocido en su centro
## (ThreatMap: solo lo que recuerda ese soldado). Un desvío de más de MAX_DETOUR_RATIO veces la
## ruta directa no se considera. Sin amenazas recordadas no hay nada que rodear: ruta directa.
## Solo calcula: no mueve a nadie (CommandDispatcher mete los puntos en la marcha).

const LATERALS: Array[float] = [0.3, -0.3, 0.6, -0.6]
const DANGER_WEIGHT: float = 3.0
const SAMPLE: float = 2.0
const MAX_DETOUR_RATIO: float = 2.2
const MIN_DISTANCE: float = 6.0
## Para que merezca la pena desviarse: el coste debe bajar al menos esto (proporción).
const MIN_GAIN: float = 0.1


## Resultado de un plan: puntos de paso (vacío: ruta directa) y las medidas de las dos rutas.
class Plan:
	extends RefCounted
	var waypoints: Array[Vector3] = []
	var direct_length: float = 0.0
	var direct_exposed: float = 0.0
	var length: float = 0.0
	var exposed: float = 0.0

	func is_detour() -> bool:
		return not waypoints.is_empty()

	func describe() -> String:
		return "expuesto %.0f m → %.0f m, camino %.0f m → %.0f m" % [direct_exposed, exposed, direct_length, length]


static func plan(map: RID, threat_map: ThreatMap, threats: Array[ThreatRecord], space: PhysicsDirectSpaceState3D,
		from: Vector3, to: Vector3) -> Plan:
	var result := Plan.new()
	var direct := NavigationServer3D.map_get_path(map, from, to, true)
	var measured := _measure(direct, threat_map, threats, space)
	result.direct_length = measured[0]
	result.direct_exposed = measured[1]
	result.length = measured[0]
	result.exposed = measured[1]
	var distance := GroundMath.flat_distance(from, to)
	if threats.is_empty() or distance < MIN_DISTANCE or measured[1] <= 0.0:
		return result
	var best_cost: float = (measured[0] + DANGER_WEIGHT * measured[1]) * (1.0 - MIN_GAIN)
	var along := GroundMath.flat(to - from).normalized()
	var side := Vector3(-along.z, 0.0, along.x)
	for lateral in LATERALS:
		for shape in 2:
			var vias: Array[Vector3] = []
			var fractions: Array = [0.5] if shape == 0 else [1.0 / 3.0, 2.0 / 3.0]
			for fraction: float in fractions:
				var wanted := from.lerp(to, fraction) + side * lateral * distance
				vias.append(NavigationServer3D.map_get_closest_point(map, wanted))
			var path := PackedVector3Array()
			var start := from
			for via in vias + [to]:
				var leg := NavigationServer3D.map_get_path(map, start, via, true)
				if leg.is_empty():
					path = PackedVector3Array()
					break
				path.append_array(leg)
				start = via
			if path.is_empty() or GroundMath.flat_distance(path[path.size() - 1], to) > 1.0:
				continue
			var length := _length(path)
			if length > measured[0] * MAX_DETOUR_RATIO:
				continue
			var candidate := _measure(path, threat_map, threats, space)
			var cost: float = candidate[0] + DANGER_WEIGHT * candidate[1]
			if cost < best_cost:
				best_cost = cost
				result.waypoints = vias
				result.length = candidate[0]
				result.exposed = candidate[1]
	return result


## [longitud, longitud expuesta] de una ruta.
static func _measure(path: PackedVector3Array, threat_map: ThreatMap, threats: Array[ThreatRecord],
		space: PhysicsDirectSpaceState3D) -> Array[float]:
	var length := 0.0
	var exposed := 0.0
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var leg := a.distance_to(b)
		length += leg
		var pieces := maxi(1, ceili(leg / SAMPLE))
		for k in pieces:
			var point := a.lerp(b, (k + 0.5) / pieces)
			exposed += leg / pieces * threat_map.danger_from(threats, space, point)
	return [length, exposed]


static func _length(path: PackedVector3Array) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length

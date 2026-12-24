class_name RoadPath
extends RefCounted

## JUG-145 (WB-6, D339): curva de un camino. Pasa por todos los puntos de control (Catmull-Rom
## centrípeta: no hace rulos ni picos aunque los puntos estén a distancias muy distintas) y se
## muestrea a pasos iguales a lo largo. Todo en (x, z) del mundo.

## Muestras de la curva cada `step` m: posiciones, direcciones (unitarias) y distancia recorrida.
class Samples:
	extends RefCounted
	var positions := PackedVector2Array()
	var tangents := PackedVector2Array()
	var distances := PackedFloat32Array()

	func length() -> float:
		return distances[distances.size() - 1] if not distances.is_empty() else 0.0


static func sample(points: PackedVector2Array, step: float = 0.5) -> Samples:
	var result := Samples.new()
	if points.size() < 2:
		return result
	var dense := _dense(points)
	# Reparto a pasos iguales por longitud.
	var travelled := PackedFloat32Array([0.0])
	for k in range(1, dense.size()):
		travelled.append(travelled[k - 1] + dense[k].distance_to(dense[k - 1]))
	var total := travelled[travelled.size() - 1]
	if total < 0.01:
		return result
	var count := maxi(2, ceili(total / step) + 1)
	var seg := 0
	for n in count:
		var d := total * float(n) / float(count - 1)
		while seg < dense.size() - 2 and travelled[seg + 1] < d:
			seg += 1
		var span := maxf(travelled[seg + 1] - travelled[seg], 0.0001)
		var t := clampf((d - travelled[seg]) / span, 0.0, 1.0)
		result.positions.append(dense[seg].lerp(dense[seg + 1], t))
		result.distances.append(d)
	for n in count:
		var a := result.positions[maxi(n - 1, 0)]
		var b := result.positions[mini(n + 1, count - 1)]
		var dir := (b - a)
		result.tangents.append(dir.normalized() if dir.length() > 0.0001 else Vector2.RIGHT)
	return result


## Distancia en planta de `point` (x, z) a la curva, y la distancia a lo largo donde queda más cerca.
static func nearest(samples: Samples, point: Vector2) -> Vector2:
	var best := INF
	var along := 0.0
	for n in range(1, samples.positions.size()):
		var a := samples.positions[n - 1]
		var b := samples.positions[n]
		var ab := b - a
		var t := clampf((point - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
		var d := point.distance_to(a + ab * t)
		if d < best:
			best = d
			along = lerpf(samples.distances[n - 1], samples.distances[n], t)
	return Vector2(best, along)


## Índice del tramo (entre el punto de control k y k + 1) más cercano a `point`.
static func nearest_segment(points: PackedVector2Array, point: Vector2) -> int:
	var best := INF
	var best_k := 0
	for k in range(points.size() - 1):
		var piece := PackedVector2Array()
		for t in 9:
			piece.append(_catmull(points, k, t / 8.0))
		for n in range(1, piece.size()):
			var a := piece[n - 1]
			var ab := piece[n] - a
			var tt := clampf((point - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
			var d := point.distance_to(a + ab * tt)
			if d < best:
				best = d
				best_k = k
	return best_k


static func _dense(points: PackedVector2Array) -> PackedVector2Array:
	var dense := PackedVector2Array()
	for k in range(points.size() - 1):
		var chord := points[k].distance_to(points[k + 1])
		var pieces := maxi(4, ceili(chord / 0.25))
		for n in pieces:
			dense.append(_catmull(points, k, float(n) / pieces))
	dense.append(points[points.size() - 1])
	return dense


## Punto del tramo k (de points[k] a points[k + 1]) en t (0..1). Los extremos se prolongan reflejando.
static func _catmull(points: PackedVector2Array, k: int, t: float) -> Vector2:
	var p1 := points[k]
	var p2 := points[k + 1]
	var p0 := points[k - 1] if k > 0 else p1 * 2.0 - p2
	var p3 := points[k + 2] if k + 2 < points.size() else p2 * 2.0 - p1
	# Centrípeta (alfa 0,5).
	var t0 := 0.0
	var t1 := t0 + pow(maxf(p0.distance_to(p1), 0.0001), 0.5)
	var t2 := t1 + pow(maxf(p1.distance_to(p2), 0.0001), 0.5)
	var t3 := t2 + pow(maxf(p2.distance_to(p3), 0.0001), 0.5)
	var u := lerpf(t1, t2, t)
	var a1 := p0 * ((t1 - u) / (t1 - t0)) + p1 * ((u - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - u) / (t2 - t1)) + p2 * ((u - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - u) / (t3 - t2)) + p3 * ((u - t2) / (t3 - t2))
	var b1 := a1 * ((t2 - u) / (t2 - t0)) + a2 * ((u - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - u) / (t3 - t1)) + a3 * ((u - t1) / (t3 - t1))
	return b1 * ((t2 - u) / (t2 - t1)) + b2 * ((u - t1) / (t2 - t1))

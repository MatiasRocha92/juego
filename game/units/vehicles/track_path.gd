class_name TrackPath
extends RefCounted

## Recorrido cerrado de la cinta de una oruga en el plano lateral del vehículo (JUG-211). Cálculo
## puro (apto para otros hilos). Coordenadas 2D: x = Z del vehículo (atrás positivo), y = altura.
## La cinta envuelve por fuera una lista de círculos en orden de recorrido (piñón → ruedas de rodaje
## → tensora → rodillos de retorno), con tramos rectos tangentes entre ellos. Donde una rueda queda
## por encima de la línea de sus vecinas (cóncavo), la cinta no la abraza: pasa por el cruce de las
## dos tangentes. Los tramos «colgantes» (arriba, sin apoyo) caen como una parábola: lo que sobra de
## largo de cinta (largo fijo menos recorrido tenso) se reparte como caída (≈ 8·d²/(3·s) por tramo).

## Paso máximo al dibujar los arcos (m) y puntos por tramo colgante.
const ARC_STEP: float = 0.04
const SAG_SEGMENTS: int = 8
## La caída de un tramo no pasa de esta fracción de su largo.
const MAX_SAG_RATIO: float = 0.15
## Un giro hacia afuera de hasta este ángulo (rad) es una rueda que queda adentro (cóncavo).
const CONCAVE_LIMIT: float = 0.6

var points: PackedVector2Array = PackedVector2Array()
var cumulative: PackedFloat32Array = PackedFloat32Array()
## Largo del recorrido dibujado (con caída) y del recorrido tenso (sin caída).
var length: float = 0.0
var tight_length: float = 0.0
## Caída del tramo colgante más caído (m).
var max_sag: float = 0.0
## Lo que falta de cinta cuando el recorrido tenso es más largo que ella (m; 0 si sobra).
var stretch: float = 0.0


## `centers`/`radii`: círculos en orden de recorrido (antihorario visto con el frente a la
## izquierda). `hanging[i]`: el tramo que sale del círculo i cuelga. `track_length` > 0: largo fijo de
## la cinta; ≤ 0: se usa la caída nominal `sag_ratio` (para calcular el largo al armar el vehículo).
static func build(centers: PackedVector2Array, radii: PackedFloat32Array, hanging: PackedByteArray,
		track_length: float, sag_ratio: float) -> TrackPath:
	var path := TrackPath.new()
	var n := centers.size()
	if n < 2:
		return path
	var out_points := PackedVector2Array()
	var in_points := PackedVector2Array()
	var directions := PackedVector2Array()
	out_points.resize(n)
	in_points.resize(n)
	directions.resize(n)
	for i in n:
		var j := (i + 1) % n
		var normal := tangent_normal(centers[i], radii[i], centers[j], radii[j])
		out_points[i] = centers[i] + normal * radii[i]
		in_points[j] = centers[j] + normal * radii[j]
		directions[i] = Vector2(-normal.y, normal.x)
	# Arcos (o cruce, si la rueda queda adentro).
	var arcs: Array[PackedVector2Array] = []
	var tight := 0.0
	for i in n:
		var previous := (i - 1 + n) % n
		var a_in := (in_points[i] - centers[i]).angle()
		var a_out := (out_points[i] - centers[i]).angle()
		# Barrido antihorario; casi una vuelta entera es en realidad un giro corto al revés: cóncavo.
		var delta := fposmod(a_out - a_in, TAU)
		var arc := PackedVector2Array()
		if delta < TAU - CONCAVE_LIMIT:
			var steps := maxi(1, ceili(delta * radii[i] / ARC_STEP))
			for k in steps + 1:
				arc.append(centers[i] + Vector2.from_angle(a_in + delta * k / steps) * radii[i])
			tight += delta * radii[i]
		else:
			var cross: Variant = Geometry2D.line_intersects_line(in_points[i], directions[previous], out_points[i], directions[i])
			var kink: Vector2 = cross if cross != null else (in_points[i] + out_points[i]) * 0.5
			arc.append(kink)
			in_points[i] = kink
			out_points[i] = kink
		arcs.append(arc)
	var hanging_total := 0.0
	var spans := PackedFloat32Array()
	spans.resize(n)
	for i in n:
		var j := (i + 1) % n
		spans[i] = out_points[i].distance_to(in_points[j])
		tight += spans[i]
		if i < hanging.size() and hanging[i] != 0:
			hanging_total += spans[i]
	path.tight_length = tight
	var slack := (8.0 * sag_ratio * sag_ratio / 3.0) * hanging_total if track_length <= 0.0 else track_length - tight
	path.stretch = maxf(0.0, -slack)
	var k_sag := 0.0
	if slack > 0.0 and hanging_total > 0.001:
		k_sag = minf(sqrt(3.0 * slack / (8.0 * hanging_total)), MAX_SAG_RATIO)
	for i in n:
		path.points.append_array(arcs[i])
		var j := (i + 1) % n
		if i < hanging.size() and hanging[i] != 0 and k_sag > 0.0:
			var sag := k_sag * spans[i]
			path.max_sag = maxf(path.max_sag, sag)
			for k in range(1, SAG_SEGMENTS):
				var t := float(k) / SAG_SEGMENTS
				path.points.append(out_points[i].lerp(in_points[j], t) + Vector2(0.0, -4.0 * sag * t * (1.0 - t)))
	path.points.append(path.points[0])
	path.cumulative.resize(path.points.size())
	var total := 0.0
	path.cumulative[0] = 0.0
	for i in range(1, path.points.size()):
		total += path.points[i].distance_to(path.points[i - 1])
		path.cumulative[i] = total
	path.length = total
	return path


## Normal (hacia afuera) de la tangente exterior que va del círculo A al B, con la cinta a la derecha
## del sentido de marcha (recorrido antihorario).
static func tangent_normal(center_a: Vector2, radius_a: float, center_b: Vector2, radius_b: float) -> Vector2:
	var offset := center_b - center_a
	var distance := offset.length()
	if distance < 0.0001:
		return Vector2(0.0, -1.0)
	var cosine := clampf((radius_a - radius_b) / distance, -1.0, 1.0)
	return (offset / distance).rotated(-acos(cosine))


## Coloca `count` puntos repartidos por igual a partir de `phase` (m sobre el recorrido). Escribe
## posición y dirección de avance de cada uno (sus arreglos ya deben tener `count` elementos).
func place(phase: float, count: int, positions: PackedVector2Array, tangents: PackedVector2Array) -> void:
	if count <= 0 or length <= 0.0:
		return
	var spacing := length / count
	var start := fposmod(phase, length)
	var segment := _segment_at(start)
	for k in count:
		var s := start + spacing * k
		if s >= length:
			s -= length
			if s < cumulative[segment]:
				segment = 0
		while segment < cumulative.size() - 2 and cumulative[segment + 1] < s:
			segment += 1
		var a := points[segment]
		var b := points[segment + 1]
		var seg_length := cumulative[segment + 1] - cumulative[segment]
		var t := (s - cumulative[segment]) / seg_length if seg_length > 0.0 else 0.0
		positions[k] = a.lerp(b, t)
		tangents[k] = (b - a) / seg_length if seg_length > 0.0 else Vector2.RIGHT


func _segment_at(s: float) -> int:
	var low := 0
	var high := cumulative.size() - 2
	while low < high:
		var middle := (low + high + 1) >> 1
		if cumulative[middle] <= s:
			low = middle
		else:
			high = middle - 1
	return low

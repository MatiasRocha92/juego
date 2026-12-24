class_name WallCount
extends RefCounted

## Cuántas paredes hay entre dos puntos (D269, JUG-082; JUG-197 S-4). Es la regla común del oído de los
## soldados (HearingService) y del sonido del jugador (SoundOcclusion): un rayo de la capa de la vista
## (PerceptionService.VISION_MASK) que cuenta cada cuerpo del mundo que corta, una vez por cuerpo.
## Cada pared cuenta como el doble de distancia: eso lo aplica quien llama.
## Sin estado: cada sistema pasa su propia consulta (nunca comparten nada) y su propio tope.


## Una consulta nueva para `between`, con la máscara de la vista. Cada sistema guarda la suya.
static func make_query() -> PhysicsRayQueryParameters3D:
	return PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, PerceptionService.VISION_MASK)


## Paredes y suelos (cuerpos de la capa de la vista) que corta la línea de `from` a `to`, contando
## como mucho `limit` (con más, quien llama ya decidió qué pasa). `query` la pone quien llama y se
## reutiliza: se cambian su origen, su fin y sus exclusiones.
static func between(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, from: Vector3,
		to: Vector3, limit: int) -> int:
	query.from = from
	query.to = to
	query.exclude = []
	var count := 0
	var excluded: Array[RID] = []
	while count < limit:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		count += 1
		excluded.append(hit["rid"])
		query.exclude = excluded
	return count


## Lo que avanza el rayo después de tocar una pared (m), para seguir del otro lado de su cara.
const CROSSING_STEP_M: float = 0.02


## Consulta para `crossings`: la de la vista, sin chocar desde adentro ni con caras traseras (un rayo
## que empieza dentro de una pared no la vuelve a contar al salir).
static func make_crossing_query() -> PhysicsRayQueryParameters3D:
	var query := make_query()
	query.hit_from_inside = false
	query.hit_back_faces = false
	return query


## JUG-198 (S-4b): la misma regla que `between` (cada pared que corta la línea), pero contando **cada
## pared que se cruza**, aunque varias paredes sean partes de un mismo cuerpo (una casa armada como un
## solo cuerpo con varias formas). El rayo avanza: toca una pared, sigue CROSSING_STEP_M más allá de la
## cara y vuelve a tirar. Para cuerpos de una pared cada uno da lo mismo que `between`. La usa solo el
## sonido del jugador; el oído de los soldados sigue con `between` (FS-07).
## `query` debe venir de `make_crossing_query`.
static func crossings(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, from: Vector3,
		to: Vector3, limit: int) -> int:
	var direction := to - from
	var length := direction.length()
	if length < 0.001:
		return 0
	direction /= length
	query.to = to
	query.exclude = []
	var at := from
	var count := 0
	var tries := 0
	while count < limit and tries < limit * 3 + 2:
		tries += 1
		query.from = at
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		var point: Vector3 = hit["position"]
		# Por las dudas (otro motor de física): una cara de salida no es una pared nueva.
		if (hit["normal"] as Vector3).dot(direction) <= 0.0:
			count += 1
		at = point + direction * CROSSING_STEP_M
		if (to - at).dot(direction) <= 0.0:
			break
	return count

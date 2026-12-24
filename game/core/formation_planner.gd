class_name FormationPlanner
extends RefCounted

## Destinos de un grupo. D140 (doc 14 §4): doble columna orientada hacia la marcha, con
## COLUMNS columnas separadas COLUMN_GAP e INTERVAL entre uno y el de delante; la primera fila
## en el destino y las demás detrás. Si un hueco cae fuera del terreno transitable o no
## conecta con el destino, se usan posiciones de anillos alrededor del destino. Nunca
## devuelve dos huecos a menos de SPACING * 0.9.
##
## SPACING (anillos) deja entre dos unidades quietas un pasillo más ancho que una unidad con
## su radio de evitación (2 m − 2 × 0,4 = 1,2 m > 0,8 m). Con 1,5 m una unidad que llegaba
## tarde quedaba encerrada detrás de las que ya estaban en su sitio.

const SPACING: float = 2.0
## D140: antes, rejilla de 4 columnas a 2 m (iban demasiado juntos).
const COLUMNS: int = 2
const COLUMN_GAP: float = 4.0
const INTERVAL: float = 4.0
const MAX_RINGS: int = 6
const MAX_GROUND_OFFSET: float = 0.3
const MAX_PATH_END_ERROR: float = 0.3


static func plan(map: RID, center: Vector3, forward: Vector3, count: int) -> Array[Vector3]:
	var slots: Array[Vector3] = []
	for candidate in _candidates(center, forward, count):
		if slots.size() == count:
			break
		var snapped := NavigationServer3D.map_get_closest_point(map, candidate)
		if GroundMath.reach_distance(snapped, candidate) > MAX_GROUND_OFFSET:
			continue
		if _too_close(slots, snapped) or not is_reachable(map, center, snapped):
			continue
		slots.append(snapped)
	return slots


## Hay ruta navegable desde `from` que termina en `to`, medido en horizontal en la misma planta
## (JUG-072: `GroundMath.reach_distance`).
## JUG-174 (D381): también por un campo minado o cruzando una alambrada (Locomotion decide luego si lo hace).
static func is_reachable(map: RID, from: Vector3, to: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(map, from, to, true, 1 | VaultLink.NAV_LAYER | MinefieldService.NAV_LAYER)
	return not path.is_empty() and GroundMath.reach_distance(path[path.size() - 1], to) <= MAX_PATH_END_ERROR


static func _candidates(center: Vector3, forward: Vector3, count: int) -> Array[Vector3]:
	var right := forward.cross(Vector3.UP).normalized()
	var result: Array[Vector3] = []
	var columns := mini(count, COLUMNS)
	var rows := ceili(float(count) / columns)
	for row in rows:
		for column in columns:
			# El último, si sobra, en la columna izquierda: no cambia de columna nadie.
			if row * columns + column >= count:
				break
			var lateral := (column - (columns - 1) * 0.5) * COLUMN_GAP
			result.append(center + right * lateral - forward * row * INTERVAL)
	for ring in range(1, MAX_RINGS + 1):
		var points := ring * 8
		for i in points:
			var angle := TAU * i / points
			result.append(center + Vector3(cos(angle), 0.0, sin(angle)) * ring * SPACING)
	return result


static func _too_close(slots: Array[Vector3], point: Vector3) -> bool:
	for slot in slots:
		if GroundMath.reach_distance(slot, point) < SPACING * 0.9:
			return true
	return false

class_name GroundMath
extends RefCounted

## Utilidades sobre el plano del suelo. El navmesh horneado queda unos centímetros por
## encima de los pies, así que las distancias tácticas se miden en horizontal.


## JUG-072 (D257): más desnivel que esto (m) ya es otra planta (una mide 3 m; la rampa del
## laboratorio de heridos sube 1,8 m).
const SAME_FLOOR_HEIGHT: float = 2.0


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## JUG-072: distancia para llegar a un sitio: en horizontal en la misma planta (como
## `flat_distance`); con más desnivel que SAME_FLOOR_HEIGHT, la de verdad. Así un punto justo
## encima o debajo, en otra planta, no cuenta como alcanzado.
static func reach_distance(a: Vector3, b: Vector3) -> float:
	var rise := absf(a.y - b.y)
	var flat := Vector2(a.x - b.x, a.z - b.z).length()
	return flat if rise <= SAME_FLOOR_HEIGHT else sqrt(flat * flat + rise * rise)


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Giro en Y que hace mirar al frente (−Z) de un nodo hacia `direction`.
static func yaw_toward(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)

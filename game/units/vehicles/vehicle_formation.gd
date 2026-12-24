class_name VehicleFormation
extends RefCounted

## JUG-217: formación de vehículos para una orden de movimiento con varios seleccionados. Cada uno va a
## su propio punto, orientado hacia donde se mueve el grupo:
## - LINE (dos vehículos): en línea, centrados en el punto, separados SPACING m;
## - WEDGE (tres o más): cuña con el primero en el punto y los demás a los lados y atrás (SPACING m de
##   lado y WEDGE_DEPTH m hacia atrás por escalón).
## A cada vehículo le toca el lugar del mismo orden de izquierda a derecha (ordenados por su posición
## lateral respecto de la dirección de marcha): así no se cruzan. Datos puros: no mueve nada.

enum Shape { LINE, WEDGE }

const SPACING: float = 20.0
const WEDGE_DEPTH: float = 12.0


static func shape_for(count: int) -> Shape:
	return Shape.LINE if count <= 2 else Shape.WEDGE


## Desplazamientos de cada lugar: x a la derecha y y hacia atrás (m), respecto del punto.
static func offsets(count: int, shape: Shape, spacing: float = SPACING) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in count:
		if shape == Shape.LINE:
			result.append(Vector2((i - (count - 1) * 0.5) * spacing, 0.0))
		else:
			var step := (i + 1) / 2
			var side := -1.0 if i % 2 == 1 else 1.0
			result.append(Vector2(side * step * spacing, step * WEDGE_DEPTH))
	return result


## Lugares en el mundo (sin altura: y = la del punto) para `count` vehículos que van a `point` hacia `heading`.
static func spots(point: Vector3, heading: Vector3, count: int, spacing: float = SPACING) -> PackedVector3Array:
	var forward := GroundMath.flat(heading).normalized()
	if forward.length() < 0.5:
		forward = Vector3.FORWARD
	var right := forward.cross(Vector3.UP).normalized()
	var result := PackedVector3Array()
	for offset in offsets(count, shape_for(count), spacing):
		result.append(point + right * offset.x - forward * offset.y)
	return result


## Qué lugar le toca a cada vehículo (índice en `places` por vehículo): mismo orden de izquierda a
## derecha respecto de `heading`.
static func assign(starts: PackedVector3Array, places: PackedVector3Array, heading: Vector3) -> PackedInt32Array:
	var right := GroundMath.flat(heading).normalized().cross(Vector3.UP)
	var by_start: Array[int] = []
	var by_place: Array[int] = []
	for i in starts.size():
		by_start.append(i)
		by_place.append(i)
	by_start.sort_custom(func(a: int, b: int) -> bool: return starts[a].dot(right) < starts[b].dot(right))
	by_place.sort_custom(func(a: int, b: int) -> bool: return places[a].dot(right) < places[b].dot(right))
	var result := PackedInt32Array()
	result.resize(starts.size())
	for k in by_start.size():
		result[by_start[k]] = by_place[k]
	return result


## Orden de movimiento para `list` (con sus conductores en `drivers`): cada uno a su lugar de la
## formación alrededor de `point`. Con `queue`, como punto de paso (la dirección sale de los últimos
## puntos pedidos). `height` (x, z) -> y pone los lugares sobre el terreno. Devuelve los lugares por vehículo.
static func order_move(list: Array[TrackedVehicle], drivers: Dictionary, point: Vector3, queue: bool,
		height: Callable = Callable()) -> PackedVector3Array:
	var starts := PackedVector3Array()
	var center := Vector3.ZERO
	for v in list:
		var driver: VehicleDriver = drivers[v]
		var from := v.global_position
		if queue and driver.is_moving() and not driver.waypoints.is_empty():
			from = driver.waypoints[driver.waypoints.size() - 1]
		starts.append(from)
		center += from
	var result := PackedVector3Array()
	if list.is_empty():
		return result
	center /= list.size()
	var heading := GroundMath.flat(point - center)
	if heading.length() < 1.0:
		heading = GroundMath.flat(-list[0].global_transform.basis.z)
	var places := spots(point, heading, list.size()) if list.size() > 1 else PackedVector3Array([point])
	var slots := assign(starts, places, heading) if list.size() > 1 else PackedInt32Array([0])
	for i in list.size():
		var spot := places[slots[i]]
		if height.is_valid():
			spot.y = height.call(spot.x, spot.z)
		var driver: VehicleDriver = drivers[list[i]]
		if queue:
			driver.add_waypoint(spot)
		else:
			driver.move_to(spot)
		result.append(spot)
	return result

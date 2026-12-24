class_name CoverVolume
extends Node3D

## Cobertura de superficie (doc 03 §2, etapa B; D080). Va como hijo de un StaticBody3D cuya
## forma es una caja (BoxShape3D, girada como mucho en Y). Cobertura continua (D125): no
## propone puestos fijos; describe cada cara vertical de la caja como una superficie
## (`faces`) y CoverService genera los sitios al momento, en cualquier tramo de la cara y a
## `depths` metros de ella, separados lo que ocupa un cuerpo (`spacing`). No decide si un
## sitio vale: CoverService descarta los que no caen en el navmesh y CoverEvaluator mide la
## protección con rayos, como con cualquier candidato.

## Una cara más estrecha que esto (el canto de una pared de 0,6 m) no da sitios; la de
## unos sacos terreros de 0,8 m de fondo, sí.
const MIN_FACE_WIDTH: float = 0.7
## Espacio común para fusil/cargador al apuntar en diagonal, más tolerancia de llegada.
const DEFAULT_STANDOFF: float = 0.8
## Por encima de esto no se dispara por encima de la caja: hace falta asomarse.
const FIRE_OVER_HEIGHT: float = Soldier.MUZZLE_HEIGHT - 0.1
## Sitios a esta distancia o menos de un extremo de su cara tienen asomo por ese extremo
## (D125: 2 m, para que el centro de una pared alta de 4 m también pueda asomarse).
const PEEK_REACH: float = 2.0
## El punto de asomo queda esto más allá del extremo de la cara. D134: es donde quedan los ojos
## de quien se asoma inclinado desde detrás del canto (PeekController.corner_spot); antes
## (0,8 m) era donde salía del todo. Con 0,15 m los pies y el centro del pecho quedan detrás del
## canto (los ojos se desplazan 0,28 m de pie y 0,25 de rodillas; el pecho, 0,09) y la vista pasa
## el canto de una pared de 0,6 m hacia un blanco a 30 m de frente al centro de una cara de 4 m
## (hacen falta 0,09 m: por eso el sitio del canto se pide con llegada precisa y de más).
const PEEK_BEYOND: float = 0.15

## Separación mínima entre dos sitios ofrecidos a la vez a lo largo de la cara.
@export var spacing: float = 0.8
## Distancias de los sitios a la cara: la primera, agachado contra ella; las demás, detrás.
@export var depths: Array[float] = [DEFAULT_STANDOFF]
## Los sitios no se acercan más que esto a los extremos de la cara.
@export var end_margin: float = 0.4
## F8-4 (JUG-116): caja propia (tamaño; centro y giro, los del nodo) para un cuerpo de varias formas (una
## pared rota, un escombro): las caras salen de ella y los rayos de CoverEvaluator miden lo que tapa de
## verdad. ZERO: la forma de caja del cuerpo.
var box_size: Vector3 = Vector3.ZERO


## Una superficie por cara vertical lo bastante ancha: {surface_id, center (en el suelo, sobre
## la cara), normal (hacia fuera), along, half_width, usable (medio tramo útil, sin los
## márgenes), can_fire_over, spacing, depths}. `owner_name` sirve para el `surface_id`.
func faces(owner_name: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var size := box_size
	var xform := global_transform
	if size == Vector3.ZERO:
		var shape_node := _box_shape_node()
		if shape_node == null:
			push_warning("CoverVolume %s: el cuerpo no tiene una forma de caja" % get_path())
			return result
		size = (shape_node.shape as BoxShape3D).size
		xform = shape_node.global_transform
	var half := size * 0.5
	var ground_y := (xform * Vector3(0, -half.y, 0)).y
	# Caras: normal local y eje a lo largo de la cara; medio ancho de la cara y distancia
	# del centro a la cara.
	var face_specs := [
		[Vector3.FORWARD, Vector3.RIGHT, half.x, half.z],
		[Vector3.BACK, Vector3.RIGHT, half.x, half.z],
		[Vector3.LEFT, Vector3.BACK, half.z, half.x],
		[Vector3.RIGHT, Vector3.BACK, half.z, half.x],
	]
	for face_index in face_specs.size():
		var spec: Array = face_specs[face_index]
		var half_width: float = spec[2]
		if half_width * 2.0 < MIN_FACE_WIDTH:
			continue
		var center := xform * ((spec[0] as Vector3) * float(spec[3]))
		center.y = ground_y
		result.append({
			"surface_id": "%s:%d" % [owner_name, face_index],
			"center": center,
			"normal": GroundMath.flat(xform.basis * (spec[0] as Vector3)).normalized(),
			"along": GroundMath.flat(xform.basis * (spec[1] as Vector3)).normalized(),
			"half_width": half_width,
			"usable": maxf(half_width - end_margin, 0.0),
			"can_fire_over": size.y <= FIRE_OVER_HEIGHT,
			"spacing": spacing,
			"depths": depths.duplicate(),
		})
	return result


## Asomos de un sitio a `offset` de su cara, a `depth` de ella: si la caja no deja disparar por
## encima, más allá del extremo cercano (a ≤ PEEK_REACH).
static func peeks_for(face: Dictionary, offset: float, depth: float) -> Array[Vector3]:
	var peeks: Array[Vector3] = []
	if face["can_fire_over"]:
		return peeks
	var half_width: float = face["half_width"]
	var line_center: Vector3 = face["center"] + face["normal"] * depth
	for side in [-1.0, 1.0]:
		if half_width - offset * side <= PEEK_REACH:
			peeks.append(line_center + face["along"] * side * (half_width + PEEK_BEYOND))
	return peeks


func _box_shape_node() -> CollisionShape3D:
	for child in get_parent().get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null and shape_node.shape is BoxShape3D:
			return shape_node
	return null

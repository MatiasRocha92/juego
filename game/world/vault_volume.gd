class_name VaultVolume
extends Node3D

## JUG-065 (D249): marca saltable un obstáculo. Va como hijo de un StaticBody3D cuya forma es una
## caja (BoxShape3D, girada como mucho en Y), como CoverVolume. Si la caja tiene la altura y el
## fondo de un obstáculo que se salta (VAULT_MIN_HEIGHT–VAULT_MAX_HEIGHT, como mucho
## VAULT_MAX_DEPTH), crea VaultLink cada `spacing` m a lo largo de ella: unen los dos lados por
## encima, en los dos sentidos. Un obstáculo más alto o más grueso no crea ninguno y se rodea.
## La geometría es fija: si un día el obstáculo se destruye, sus enlaces tienen que irse con él.

const VAULT_MIN_HEIGHT: float = 0.4
const VAULT_MAX_HEIGHT: float = 1.2
const VAULT_MAX_DEPTH: float = 1.0
## Cada extremo del enlace queda a esto de su cara: fuera del borde del navmesh (radio del agente,
## 0,4–0,5 m), dentro del radio de conexión de enlaces del mapa (1 m). Es también donde empieza
## el salto (Locomotion.VAULT_TAKEOFF).
const LINK_REACH: float = 0.95
## Quien salta, a lo sumo a esto de las puntas del obstáculo (su centro; el radio del cuerpo es 0,3 m).
const SPAN_MARGIN: float = 0.3
## Lo que cuesta saltar, en metros de ruta: se rodea si rodear sale menos de esto más largo.
const ENTER_COST: float = 2.0

## Separación entre enlaces a lo largo del obstáculo.
@export var spacing: float = 1.0
## JUG-174 (D380): alambrada: más de 0, los enlaces se cruzan despacio en estos segundos (no se salta) y
## valen para cualquier caja; `cost` es lo que cuesta cruzar, en metros de ruta (y lo que tiene que
## ahorrar la ruta para cruzar en vez de rodear).
@export var crossing_seconds: float = 0.0
@export var cost: float = ENTER_COST
## Ningún enlace más cerca que esto de un extremo del obstáculo.
@export var end_margin: float = 0.4

var _links: Array[VaultLink] = []


func _ready() -> void:
	_build_links()


func links() -> Array[VaultLink]:
	return _links


## Si la caja `size` (alto en y) se salta.
static func is_vaultable(size: Vector3) -> bool:
	return size.y >= VAULT_MIN_HEIGHT and size.y <= VAULT_MAX_HEIGHT and minf(size.x, size.z) <= VAULT_MAX_DEPTH


func _build_links() -> void:
	var shape_node := _box_shape_node()
	if shape_node == null:
		push_warning("VaultVolume %s: el cuerpo no tiene una forma de caja" % get_path())
		return
	var box := shape_node.shape as BoxShape3D
	if crossing_seconds <= 0.0 and not is_vaultable(box.size):
		return
	var xform := shape_node.global_transform
	var half := box.size * 0.5
	# Largo a lo largo de x o de z de la caja; el fondo, el otro.
	var along_x := box.size.x >= box.size.z
	var along_local := Vector3.RIGHT if along_x else Vector3.BACK
	var normal_local := Vector3.BACK if along_x else Vector3.RIGHT
	var half_length := half.x if along_x else half.z
	var half_depth := half.z if along_x else half.x
	var usable := maxf(half_length - end_margin, 0.0)
	var count := maxi(1, int(floor(2.0 * usable / spacing)) + 1)
	var step := 0.0 if count == 1 else 2.0 * usable / float(count - 1)
	for i in count:
		var offset := -usable + step * i if count > 1 else 0.0
		var crossing := xform * (along_local * offset + Vector3.DOWN * half.y)
		var normal := GroundMath.flat(xform.basis * normal_local).normalized()
		var link := VaultLink.new()
		link.name = "VaultLink%d" % i
		link.bidirectional = true
		link.enter_cost = cost
		link.crossing_seconds = crossing_seconds
		link.min_saving = cost if crossing_seconds > 0.0 else 0.0
		link.navigation_layers = VaultLink.NAV_LAYER
		link.obstacle_height = box.size.y
		link.obstacle_depth = 2.0 * half_depth
		link.crossing = crossing
		link.normal = normal
		link.span_center = xform * (Vector3.DOWN * half.y)
		link.half_span = maxf(half_length - SPAN_MARGIN, 0.0)
		add_child(link)
		link.global_transform = Transform3D.IDENTITY
		var reach := half_depth + LINK_REACH
		link.start_position = crossing - normal * reach
		link.end_position = crossing + normal * reach
		_links.append(link)


func _box_shape_node() -> CollisionShape3D:
	for child in get_parent().get_children():
		var shape_node := child as CollisionShape3D
		if shape_node != null and shape_node.shape is BoxShape3D:
			return shape_node
	return null

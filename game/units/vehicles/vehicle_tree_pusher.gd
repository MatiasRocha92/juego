class_name VehicleTreePusher
extends Node

## JUG-280 (D542): los blindados voltean los árboles chicos que tocan y aplastan los caídos (VehicleDefinition.push_tree_*). Los
## grandes siguen siendo un obstáculo. Mira un poco más allá del casco, así el árbol cede antes de que choque y lo frene en seco.
## Escribe: la velocidad del vehículo (lo que le cuesta voltearlo); lo demás lo hace TreeBreaker. Paso de física.

const MARGIN: float = 0.25
## Lo que avanza en este tiempo (s) también cuenta.
const AHEAD_S: float = 0.08
const MIN_SPEED: float = 0.25
const MIN_SPIN: float = 0.08
## Parte de la velocidad que pierde con un árbol del radio máximo.
const SPEED_LOSS: float = 0.3
## Cada cuántos pasos busca árboles caídos debajo.
const CRUSH_EVERY: int = 6
## Lo que la caja queda por encima (m) del suelo al buscar árboles en pie, y cuántos golpes pide por consulta.
const CLEAR_OF_GROUND: float = 0.25
const MAX_HITS: int = 48
const CRUSH_MASK: int = StructureService.DEBRIS_LAYER | StructureService.SMALL_RUBBLE_LAYER

var vehicles: Array[TrackedVehicle] = []
var breaker: TreeBreaker
var pushed: int = 0
var flattened: int = 0
var _boxes: Dictionary[TrackedVehicle, AABB] = {}
var _query := PhysicsShapeQueryParameters3D.new()
var _shape := BoxShape3D.new()


func _ready() -> void:
	_query.shape = _shape


func _physics_process(_delta: float) -> void:
	if breaker == null:
		return
	for v in vehicles:
		if not is_instance_valid(v) or v.definition.push_tree_radius <= 0.0:
			continue
		if v.linear_velocity.length() < MIN_SPEED and absf(v.angular_velocity.y) < MIN_SPIN:
			continue
		_push(v)
		if (Engine.get_physics_frames() + v.get_index()) % CRUSH_EVERY == 0:
			_crush(v)


func _push(v: TrackedVehicle) -> void:
	for body in _touching(v, StructureService.WORLD_LAYER, MARGIN, v.linear_velocity * AHEAD_S, CLEAR_OF_GROUND):
		if not body is StaticBody3D or not TreeBreaker.is_pushable(body, v.definition):
			continue
		var arm := body.global_position - v.global_position
		var speed := v.linear_velocity + v.angular_velocity.cross(arm)
		speed.y = 0.0
		if TreeBreaker.tree_of(body) == null:
			# Un pedazo caído que tapaba el paso.
			flattened += 1 if breaker.crush(body as StaticBody3D) else 0
			continue
		# Solo si el casco va hacia él, no si se aleja.
		if speed.dot(Vector3(arm.x, 0.0, arm.z)) <= 0.0:
			continue
		var tree := TreeBreaker.tree_of(body)
		var share := TreeSkeleton.of(tree.mesh).radius[0] * tree.global_basis.get_scale().x / v.definition.push_tree_radius
		if breaker.push_over(body as StaticBody3D, speed) > 0.0:
			pushed += 1
			v.linear_velocity *= 1.0 - SPEED_LOSS * share * share


func _crush(v: TrackedVehicle) -> void:
	for body in _touching(v, CRUSH_MASK, -0.2, Vector3.ZERO, -0.3):
		if body is PhysicsBody3D and not body.has_meta(TreeBreaker.FLAT_META) and TreeBreaker.is_pushable(body, v.definition):
			flattened += 1 if breaker.crush(body as PhysicsBody3D) else 0


## Cuerpos que toca la caja del casco agrandada `grow` m a los costados y corrida `ahead`, desde `low` m del suelo.
func _touching(v: TrackedVehicle, mask: int, grow: float, ahead: Vector3, low: float) -> Array[Node3D]:
	var box := _hull_box(v)
	_shape.size = Vector3(box.size.x + grow * 2.0, box.end.y - low, box.size.z + grow * 2.0)
	var center := box.get_center()
	center.y = (box.end.y + low) * 0.5
	_query.transform = Transform3D(v.global_basis.orthonormalized(), v.global_transform * center + ahead)
	_query.collision_mask = mask
	var skip: Array[RID] = [v.get_rid()]
	var out: Array[Node3D] = []
	# El terreno da un golpe por triángulo y puede llenar la consulta: se repite sin los cuerpos ya vistos.
	for turn in 4:
		_query.exclude = skip
		var hits := v.get_world_3d().direct_space_state.intersect_shape(_query, MAX_HITS)
		for hit in hits:
			var body := hit["collider"] as Node3D
			if body != null and not out.has(body):
				out.append(body)
				skip.append(hit["rid"])
		if hits.size() < MAX_HITS:
			break
	return out


func _hull_box(v: TrackedVehicle) -> AABB:
	if not _boxes.has(v):
		var box: AABB = v.rig.hull_boxes[0]
		for part in v.rig.hull_boxes:
			box = box.merge(part)
		# Las cintas sobresalen del casco.
		var half := maxf(maxf(absf(box.position.x), absf(box.end.x)), v.definition.hull_width * 0.5)
		box = box.merge(AABB(Vector3(-half, box.position.y, box.position.z), Vector3(half * 2.0, box.size.y, box.size.z)))
		_boxes[v] = box
	return _boxes[v]

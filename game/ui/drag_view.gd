class_name DragView
extends Node3D

## Agarre provisional del arrastre (D103, D104, D105): mientras dura una relación de arrastre,
## - una cinta naranja sin sombreado va de las manos del rescatista al pecho del herido tal
##   como se ve tendido (`Soldier.visual_handle_point`; si no hay modelo, el asa lógica), y se
##   dibuja por encima de los cuerpos: desde la cámara cenital el rescatista la tapaba;
## - en el suelo, trazos naranjas marcan lo que le queda de ruta al herido (la ruta de pareja
##   del plan) y un aro el punto donde quedará.
## Solo lee CasualtyCare y el registro; no mueve a nadie. Geometría provisional hasta tener
## animaciones: el traslado real lo hace DragRelation.

const ARM_THICKNESS: float = 0.1
const ARM_COLOR: Color = Color(1.0, 0.55, 0.05)
## Bajo los ojos del rescatista, a la altura del pecho.
const CHEST_DROP: float = 0.5
## Ruta en el suelo: trazos de DASH_LENGTH cada DASH_PERIOD m, de ROUTE_WIDTH de ancho.
const ROUTE_WIDTH: float = 0.14
const DASH_LENGTH: float = 0.35
const DASH_PERIOD: float = 0.6
const ROUTE_HEIGHT: float = 0.06
const ROUTE_COLOR: Color = Color(1.0, 0.55, 0.05, 0.85)
## La ruta de arrastre mide como mucho 50 m: de sobra.
const MAX_DASHES: int = 200
const RING_RADIUS: float = 0.55
const RING_SEGMENTS: int = 24

var _care: CasualtyCare
var _registry: EntityRegistry
## rescuer_id → MeshInstance3D del brazo.
var _arms: Dictionary = {}
var _route: MeshInstance3D
var _route_mesh := ImmediateMesh.new()


func setup(care: CasualtyCare, registry: EntityRegistry) -> void:
	_care = care
	_registry = registry


func _ready() -> void:
	_route = MeshInstance3D.new()
	_route.name = "DragRoutes"
	_route.mesh = _route_mesh
	_route.material_override = _material(ROUTE_COLOR)
	_route.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_route)


func _process(_delta: float) -> void:
	if _care == null:
		return
	var active: Dictionary = {}
	_route_mesh.clear_surfaces()
	var triangles := PackedVector3Array()
	for drag in _care.drags():
		var rescuer := _registry.get_entity(drag.rescuer_id) as Soldier
		var victim := _registry.get_entity(drag.casualty_id) as Soldier
		if rescuer == null or victim == null:
			continue
		active[drag.rescuer_id] = true
		var plan := _care.plan_of(drag.rescuer_id)
		if plan != null and not plan.in_place:
			_add_route(triangles, remaining_route(plan, victim.global_position))
			_add_ring(triangles, plan.rest_point)
		var arm: MeshInstance3D = _arms.get(drag.rescuer_id)
		if arm == null:
			arm = _new_arm()
			_arms[drag.rescuer_id] = arm
		var chest := rescuer.get_eye_point() + Vector3.DOWN * CHEST_DROP
		var handle := victim.visual_handle_point()
		if not handle.is_finite():
			handle = drag.handle_point(rescuer, victim)
		var length := chest.distance_to(handle)
		if length < 0.05:
			arm.visible = false
			continue
		arm.visible = true
		arm.global_position = (chest + handle) * 0.5
		arm.look_at(handle, Vector3.UP if absf((handle - chest).normalized().y) < 0.99 else Vector3.FORWARD)
		arm.scale = Vector3(1.0, 1.0, length)
	for rescuer_id: String in _arms:
		if not active.has(rescuer_id):
			(_arms[rescuer_id] as MeshInstance3D).visible = false
	if not triangles.is_empty():
		_route_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for point in triangles:
			_route_mesh.surface_add_vertex(point)
		_route_mesh.surface_end()


## Lo que queda de la ruta de pareja del plan desde `from` (el herido): `from` y los puntos de
## la ruta más allá del tramo más cercano, hasta el punto de reposo.
static func remaining_route(plan: RescuePlanner.Plan, from: Vector3) -> PackedVector3Array:
	var path := plan.pair_path
	var route := PackedVector3Array([from])
	if path.size() < 2:
		route.append(plan.rest_point)
		return route
	var best_segment := 0
	var best_distance := INF
	for i in range(1, path.size()):
		var closest := Geometry3D.get_closest_point_to_segment(from, path[i - 1], path[i])
		var distance := GroundMath.flat_distance(closest, from)
		if distance < best_distance:
			best_distance = distance
			best_segment = i
	var rest_along := RescuePlanner.path_length(path) - DragRelation.DRAG_DISTANCE
	var travelled := RescuePlanner.path_length(path.slice(0, best_segment))
	for i in range(best_segment, path.size()):
		if travelled + path[i - 1].distance_to(path[i]) >= rest_along:
			break
		travelled += path[i - 1].distance_to(path[i])
		route.append(path[i])
	route.append(plan.rest_point)
	return route


## Trazos a lo largo de la ruta: el k-ésimo va de k × DASH_PERIOD a k × DASH_PERIOD + DASH_LENGTH
## m (contados con enteros: un bucle por distancias acumuladas podía no avanzar por redondeo).
func _add_route(triangles: PackedVector3Array, route: PackedVector3Array) -> void:
	var flat := PackedVector3Array()
	for point in route:
		flat.append(GroundMath.flat(point))
	var total := RescuePlanner.path_length(flat)
	var dashes := mini(ceili(total / DASH_PERIOD), MAX_DASHES)
	for k in dashes:
		var start := k * DASH_PERIOD
		_add_quad(triangles, _point_at(flat, start), _point_at(flat, minf(total, start + DASH_LENGTH)))


## Punto a `distance` m del principio de `path`.
static func _point_at(path: PackedVector3Array, distance: float) -> Vector3:
	var travelled := 0.0
	for i in range(1, path.size()):
		var length := path[i - 1].distance_to(path[i])
		if length > 0.0 and travelled + length >= distance:
			return path[i - 1].lerp(path[i], (distance - travelled) / length)
		travelled += length
	return path[path.size() - 1]


func _add_quad(triangles: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * ROUTE_WIDTH * 0.5
	var lift := Vector3.UP * ROUTE_HEIGHT
	triangles.append_array([a - side + lift, b - side + lift, b + side + lift, a - side + lift, b + side + lift, a + side + lift])


func _add_ring(triangles: PackedVector3Array, center: Vector3) -> void:
	var flat_center := GroundMath.flat(center)
	for i in RING_SEGMENTS:
		var from_angle := TAU * i / RING_SEGMENTS
		var to_angle := TAU * (i + 1) / RING_SEGMENTS
		var a := flat_center + Vector3(cos(from_angle), 0.0, sin(from_angle)) * RING_RADIUS
		var b := flat_center + Vector3(cos(to_angle), 0.0, sin(to_angle)) * RING_RADIUS
		_add_quad(triangles, a, b)


func _new_arm() -> MeshInstance3D:
	var arm := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(ARM_THICKNESS, ARM_THICKNESS, 1.0)
	arm.mesh = box
	arm.material_override = _material(ARM_COLOR)
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arm)
	return arm


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

class_name VehicleOrderView
extends Node3D

## JUG-217: presentación de las órdenes de vehículos (laboratorio y juego principal): anillo de
## selección bajo cada seleccionado y la ruta que sigue su conductor (la de la navegación, pegada al
## terreno), con una cruz en cada punto pedido por el jugador. Solo dibuja: no cambia órdenes.

const ROUTE_COLOR: Color = Color(0.4, 1.0, 0.5)
const SELECTION_COLOR: Color = Color(0.35, 1.0, 0.45)
## Largo de los trozos de la ruta pegada al terreno (m) y altura sobre él.
const ROUTE_PIECE: float = 2.0
const ROUTE_LIFT: float = 0.2

## Anillo por vehículo (se crea al verlo por primera vez).
var rings: Dictionary[TrackedVehicle, MeshInstance3D] = {}
## Altura del terreno (x, z) -> y; sin ella la ruta va recta entre puntos.
var ground_height: Callable

var _route_mesh := ImmediateMesh.new()
var _route_material := StandardMaterial3D.new()


func _ready() -> void:
	_route_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_route_material.albedo_color = ROUTE_COLOR
	_route_material.no_depth_test = true
	var instance := MeshInstance3D.new()
	instance.name = "Routes"
	instance.mesh = _route_mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## Actualiza anillos y rutas: `vehicles` todos, `selected` los seleccionados, `drivers` su conductor.
func update_view(vehicles: Array[TrackedVehicle], selected: Array[TrackedVehicle], drivers: Dictionary) -> void:
	for v in vehicles:
		if not is_instance_valid(v):
			continue
		var ring := ring_of(v)
		ring.visible = selected.has(v)
		if not ring.visible:
			continue
		var xf := v.global_transform
		var heading := atan2(-xf.basis.z.x, -xf.basis.z.z)
		var ground := xf.origin - xf.basis.y * v.rig.ground_offset
		ring.global_transform = Transform3D(Basis(Vector3.UP, heading).scaled(Vector3(0.55, 1.0, 1.0)), ground + Vector3.UP * 0.12)
	_route_mesh.clear_surfaces()
	var points := PackedVector3Array()
	for v in selected:
		var driver: VehicleDriver = drivers.get(v)
		if driver == null or driver.route.is_empty() or not driver.is_moving():
			continue
		var previous := v.global_position
		previous.y = _height(previous)
		for i in driver.route.size():
			var point := driver.route[i]
			_route_segment(points, previous, point)
			if driver.is_goal(i):
				for corner: Vector3 in [Vector3(1.0, 0.0, 1.0), Vector3(1.0, 0.0, -1.0)]:
					points.append(point + corner * 0.9 + Vector3.UP * ROUTE_LIFT)
					points.append(point - corner * 0.9 + Vector3.UP * ROUTE_LIFT)
			previous = point
	if points.is_empty():
		return
	_route_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _route_material)
	for point in points:
		_route_mesh.surface_add_vertex(point)
	_route_mesh.surface_end()


## Anillo de selección de `v` (elipse plana bajo el vehículo), creado si hace falta.
func ring_of(v: TrackedVehicle) -> MeshInstance3D:
	if rings.has(v):
		return rings[v]
	var torus := TorusMesh.new()
	torus.inner_radius = 4.1
	torus.outer_radius = 4.45
	torus.rings = 48
	torus.ring_segments = 6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = SELECTION_COLOR
	material.no_depth_test = true
	var ring := MeshInstance3D.new()
	ring.name = "SelectionRing"
	ring.mesh = torus
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	rings[v] = ring
	return ring


func forget(v: TrackedVehicle) -> void:
	if rings.has(v):
		rings[v].queue_free()
		rings.erase(v)


func _height(point: Vector3) -> float:
	return ground_height.call(point.x, point.z) if ground_height.is_valid() else point.y


## Tramo de ruta pegado al terreno (trozos de ROUTE_PIECE m).
func _route_segment(points: PackedVector3Array, from: Vector3, to: Vector3) -> void:
	var steps := maxi(1, int(GroundMath.flat(to - from).length() / ROUTE_PIECE))
	var last := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		p.y = _height(p)
		points.append(last + Vector3.UP * ROUTE_LIFT)
		points.append(p + Vector3.UP * ROUTE_LIFT)
		last = p

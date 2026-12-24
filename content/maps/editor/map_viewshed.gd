class_name MapViewshed
extends Node3D
## JUG-160 (C-7, D357): línea de visión desde un punto del creador. Para cada casilla alrededor del
## observador dice si un soldado parado ahí (con la postura elegida) sería visto. Usa la misma regla
## que la percepción del juego (PerceptionService): un rayo desde los ojos del observador al pecho o a
## la cabeza del otro, con la máscara de visión; solo el escenario tapa (terreno, casas, objetos). No
## mira hacia dónde apunta el observador: muestra los 360°. No se guarda en el mapa. Hilo principal
## (consultas de física).

signal changed

## Casillas por lado como mucho (el paso crece con el alcance).
const MAX_CELLS_PER_SIDE: int = 200
const MIN_STEP: float = 1.0
const MAX_RANGE: float = 400.0
const OVERLAY_LIFT: float = 0.12
const VISIBLE_COLOR: Color = Color(0.2, 0.85, 0.3, 0.38)
const HIDDEN_COLOR: Color = Color(0.9, 0.15, 0.12, 0.38)
const MARKER_COLOR: Color = Color(1.0, 0.85, 0.2)
## Estado de una casilla.
const OUTSIDE: int = 0
const HIDDEN: int = 1
const SEEN: int = 2

var map: MapData
## Pie del observador (sobre el terreno); INF: ninguno.
var observer: Vector3 = Vector3.INF
var observer_stance: int = Posture.Stance.STANDING
var target_stance: int = Posture.Stance.STANDING
## Alcance (m); por defecto el de la vista de los soldados en el juego.
var range_m: float = PerceptionService.VIEW_RANGE
## Altura extra de los ojos (m): una ventana de un primer piso, una torre.
var extra_height: float = 0.0
var step: float = MIN_STEP
var cells_per_side: int = 0
## Esquina (x, z) del centro de la casilla (0, 0).
var origin := Vector2.ZERO
var cells := PackedByteArray()
var seen_count: int = 0
var hidden_count: int = 0
var _query: PhysicsRayQueryParameters3D
var _overlay: MeshInstance3D
var _marker: MeshInstance3D
var _label: Label3D


func _ready() -> void:
	_overlay = MeshInstance3D.new()
	_overlay.name = "Overlay"
	_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 1
	_overlay.material_override = material
	add_child(_overlay)
	_marker = MeshInstance3D.new()
	_marker.name = "Marker"
	var post := CylinderMesh.new()
	post.top_radius = 0.12
	post.bottom_radius = 0.12
	post.height = 1.0
	_marker.mesh = post
	var marker_material := StandardMaterial3D.new()
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_material.albedo_color = MARKER_COLOR
	marker_material.no_depth_test = true
	_marker.material_override = marker_material
	add_child(_marker)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0008
	_label.font_size = 28
	_label.outline_size = 8
	_label.no_depth_test = true
	add_child(_label)
	_refresh_marker()


func is_active() -> bool:
	return observer.is_finite()


## Pone al observador en `point` (la altura sale del terreno). No calcula: falta `compute`.
func set_observer(point: Vector3) -> void:
	if map == null or not point.is_finite() or not map.contains(point):
		return
	observer = Vector3(point.x, map.height_at(point), point.z)
	_refresh_marker()


func clear() -> void:
	observer = Vector3.INF
	cells = PackedByteArray()
	cells_per_side = 0
	seen_count = 0
	hidden_count = 0
	if _overlay != null:
		_overlay.mesh = null
	_refresh_marker()
	changed.emit()


## Ojos del observador.
func eye_point() -> Vector3:
	return observer + Vector3.UP * (float(Posture.EYE_HEIGHTS[observer_stance]) + extra_height)


## ¿Vería el observador a un soldado (con `target_stance`) parado en `ground` (sobre el terreno)?
## Como PerceptionService._has_sight: pecho o cabeza, con VISION_MASK.
func sees(space: PhysicsDirectSpaceState3D, ground: Vector3) -> bool:
	var eye := eye_point()
	var foot := Vector3(ground.x, map.height_at(ground), ground.z)
	return _clear(space, eye, foot + Vector3.UP * float(Posture.AIM_HEIGHTS[target_stance])) \
		or _clear(space, eye, foot + Vector3.UP * float(Posture.HEAD_HEIGHTS[target_stance]))


func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	if _query == null:
		_query = PhysicsRayQueryParameters3D.create(from, to, PerceptionService.VISION_MASK)
	_query.from = from
	_query.to = to
	return space.intersect_ray(_query).is_empty()


## Calcula todas las casillas dentro del alcance y rehace el dibujo.
func compute(space: PhysicsDirectSpaceState3D) -> void:
	if not is_active() or space == null:
		return
	range_m = clampf(range_m, 5.0, MAX_RANGE)
	step = maxf(MIN_STEP, 2.0 * range_m / MAX_CELLS_PER_SIDE)
	cells_per_side = int(ceil(2.0 * range_m / step)) + 1
	origin = Vector2(observer.x, observer.z) - Vector2.ONE * step * (cells_per_side - 1) * 0.5
	cells = PackedByteArray()
	cells.resize(cells_per_side * cells_per_side)
	seen_count = 0
	hidden_count = 0
	for row in cells_per_side:
		for column in cells_per_side:
			var center := origin + Vector2(column, row) * step
			var point := Vector3(center.x, 0, center.y)
			if center.distance_to(Vector2(observer.x, observer.z)) > range_m or not map.contains(point):
				continue
			var visible := sees(space, point)
			cells[row * cells_per_side + column] = SEEN if visible else HIDDEN
			if visible:
				seen_count += 1
			else:
				hidden_count += 1
	_rebuild_overlay()
	_refresh_marker()
	changed.emit()


## Estado de la casilla bajo `point` (OUTSIDE si no hay cálculo o queda afuera).
func state_at(point: Vector3) -> int:
	if cells_per_side == 0:
		return OUTSIDE
	var column := roundi((point.x - origin.x) / step)
	var row := roundi((point.z - origin.y) / step)
	if column < 0 or row < 0 or column >= cells_per_side or row >= cells_per_side:
		return OUTSIDE
	return cells[row * cells_per_side + column]


## Parte visible (0–1) de las casillas calculadas.
func visible_fraction() -> float:
	var total := seen_count + hidden_count
	return float(seen_count) / total if total > 0 else 0.0


func _rebuild_overlay() -> void:
	if _overlay == null:
		return
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var half := step * 0.5
	for row in cells_per_side:
		for column in cells_per_side:
			var state := cells[row * cells_per_side + column]
			if state == OUTSIDE:
				continue
			var center := origin + Vector2(column, row) * step
			var color := VISIBLE_COLOR if state == SEEN else HIDDEN_COLOR
			var corners: Array[Vector3] = []
			for offset: Vector2 in [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]:
				var p := Vector3(center.x + offset.x, 0, center.y + offset.y)
				p.y = map.height_at(p) + OVERLAY_LIFT
				corners.append(p)
			for index: int in [0, 1, 2, 0, 2, 3]:
				vertices.append(corners[index])
				colors.append(color)
	if vertices.is_empty():
		_overlay.mesh = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_overlay.mesh = mesh


func _refresh_marker() -> void:
	if _marker == null:
		return
	_marker.visible = is_active()
	_label.visible = is_active()
	if not is_active():
		return
	var eye := eye_point()
	var height := eye.y - observer.y
	(_marker.mesh as CylinderMesh).height = height
	_marker.position = observer + Vector3.UP * height * 0.5
	_label.position = eye + Vector3.UP * 0.6
	_label.text = "Ojos a %s" % MapRuler.meters(height)

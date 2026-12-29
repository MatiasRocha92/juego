class_name TrenchPlanner
extends Node3D

## JUG-117 (D309): el jugador traza una trinchera antes de cavarla. Con el trazado activo (`begin`):
## - cada clic izquierdo fija un punto; entre el último punto y el ratón se ve el tramo siguiente con su
##   ancho y su longitud en metros (y el total);
## - clic derecho o Intro acaba (con dos puntos o más) y emite `planned`; Esc o Retroceso con un solo
##   punto lo cancela (Retroceso quita el último punto).
## - Un tramo que cruza una casa o sale del mapa se ve en rojo y no se puede fijar.
## - JUG-319 (D633): Tab cambia cómo se cava (`style`): a mano, o con excavadora (más rápida, lisa y con los quiebres
##   redondeados: así se ve ya al trazarla).
## La previsualización solo se dibuja: no cambia el terreno ni protege a nadie.

signal planned(points: PackedVector3Array)
signal cancelled

const RAY_LENGTH: float = 2000.0
const WORLD_LAYER_MASK: int = 1
const OK_COLOR: Color = Color(0.95, 0.8, 0.3, 0.55)
const BAD_COLOR: Color = Color(0.95, 0.2, 0.15, 0.6)
const LIFT: float = 0.08

var active: bool = false
var points: PackedVector3Array = PackedVector3Array()
## Cómo se cava lo que se traza (TrenchStyle.Kind); se acuerda del último.
var style: int = TrenchStyle.Kind.HAND
var camera: Camera3D
var map: MapData
## Plantas de las casas (MapTerrain.cutouts de antes de las trincheras): ahí no se cava.
var blocked: Array[Dictionary] = []
## JUG-179 (D403): casas, caminos, árboles, muros y vallas (null: solo `blocked`).
var obstacles: TrenchObstacles = null
var _hover: Vector3 = Vector3.INF
var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _label := Label.new()
var _view: MeshInstance3D


func _ready() -> void:
	_view = MeshInstance3D.new()
	_view.mesh = _mesh
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.vertex_color_use_as_albedo = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.no_depth_test = true
	_view.material_override = _material
	add_child(_view)
	var layer := CanvasLayer.new()
	add_child(layer)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.visible = false
	layer.add_child(_label)


func begin() -> void:
	active = true
	points.clear()
	_redraw()


func cancel() -> void:
	active = false
	points.clear()
	_redraw()
	cancelled.emit()


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		_hover = _ground_under((event as InputEventMouseMotion).position)
		_redraw()
		return
	if event is InputEventMouseButton and event.is_pressed():
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_LEFT:
			var point := _ground_under((event as InputEventMouseButton).position)
			if point.is_finite() and (points.is_empty() or valid_segment(points[-1], point)):
				points.append(point)
			get_viewport().set_input_as_handled()
			_redraw()
		elif button == MOUSE_BUTTON_RIGHT:
			_finish()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key := (event as InputEventKey).keycode
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_finish()
			get_viewport().set_input_as_handled()
		elif key == KEY_ESCAPE:
			cancel()
			get_viewport().set_input_as_handled()
		elif key == KEY_TAB:
			style = (style + 1) % TrenchStyle.SHAPES.size()
			_redraw()
			get_viewport().set_input_as_handled()
		elif key == KEY_BACKSPACE:
			if points.size() > 0:
				points.resize(points.size() - 1)
			_redraw()
			get_viewport().set_input_as_handled()


func _finish() -> void:
	if points.size() < 2:
		cancel()
		return
	var line := points.duplicate()
	active = false
	points.clear()
	_redraw()
	planned.emit(line)


## ¿Se puede cavar de `a` a `b`? Dentro del mapa, sin pasar bajo caminos, árboles, muros ni vallas (`obstacles`) y sin cruzar ninguna casa (con el borde de arriba y el
## parapeto: Trench.top_half() + Trench.BERM_WIDTH). Puede cruzar otra trinchera: se abren la una a la otra.
func valid_segment(a: Vector3, b: Vector3) -> bool:
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	if length < 0.5:
		return false
	var steps := maxi(1, ceili(length / 0.5))
	for n in steps + 1:
		var p := a.lerp(b, float(n) / steps)
		if map != null and not map.contains(p):
			return false
		if MapTerrain.in_cutout(blocked, p, Trench.top_half() + Trench.BERM_WIDTH):
			return false
		if obstacles != null and obstacles.blocks(p, Trench.top_half() + TrenchObstacles.CLEARANCE):
			return false
	return true


static func line_length(line: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, line.size()):
		total += Vector2(line[i].x - line[i - 1].x, line[i].z - line[i - 1].z).length()
	return total


func _ground_under(screen: Vector2) -> Vector3:
	if camera == null:
		return Vector3.INF
	var from := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * RAY_LENGTH, WORLD_LAYER_MASK)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF


func _redraw() -> void:
	_mesh.clear_surfaces()
	_label.visible = false
	if not active:
		return
	var line := points.duplicate()
	var next_ok := true
	if _hover.is_finite() and not line.is_empty():
		next_ok = valid_segment(line[-1], _hover)
		line.append(_hover)
	if line.size() >= 2:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		if next_ok:
			var route := TrenchStyle.route(line, style)
			for i in range(1, route.size()):
				_band(route[i - 1], route[i], OK_COLOR)
		else:
			for i in range(1, line.size()):
				_band(line[i - 1], line[i], BAD_COLOR if i == line.size() - 1 else OK_COLOR)
		_mesh.surface_end()
	if _hover.is_finite():
		var text := "Trinchera %s (Tab cambia): clic para fijar un punto · clic derecho o Intro para acabar · Esc cancela" % TrenchStyle.NAMES[style].to_lower()
		if not points.is_empty():
			var segment := Vector2(_hover.x - points[-1].x, _hover.z - points[-1].z).length()
			text = "%s (Tab cambia) · tramo %.1f m · total %.1f m%s" % [TrenchStyle.NAMES[style], segment, line_length(line),
				"" if next_ok else " · no se puede cavar ahí"]
		_label.text = text
		_label.position = camera.unproject_position(_hover) + Vector2(16, 12) if camera != null else Vector2.ZERO
		_label.visible = true


## Banda del ancho de la trinchera sobre el suelo, de `a` a `b`.
func _band(a: Vector3, b: Vector3, color: Color) -> void:
	var dir := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var side := Vector3.UP.cross(dir) * Trench.top_half()
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := maxi(1, ceili(length / 1.0))
	for n in steps:
		var p0 := a.lerp(b, float(n) / steps)
		var p1 := a.lerp(b, float(n + 1) / steps)
		var c := [_on_ground(p0 + side), _on_ground(p0 - side), _on_ground(p1 - side), _on_ground(p1 + side)]
		for index in [0, 1, 2, 0, 2, 3]:
			_mesh.surface_set_color(color)
			_mesh.surface_add_vertex(c[index])


func _on_ground(point: Vector3) -> Vector3:
	var y := map.height_at(point) if map != null else point.y
	return Vector3(point.x, y + LIFT, point.z)

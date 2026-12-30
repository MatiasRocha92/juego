class_name TargetPicker
extends Node3D

## JUG-302, JUG-303: elegir en el campo dónde va lo que se apretó en el HUD (granada, humo, supresión, casa,
## artillería…). Mientras está armado, dibuja en el suelo el círculo de lo que alcanza y dice por qué no se puede;
## un clic (izquierdo o derecho) lo confirma y Esc lo cancela. No conoce las órdenes: quien arma le pasa qué revisar y
## qué hacer. Tiene que recibir la entrada antes que SelectionController y CommandInput (último hijo de Lab).

signal changed

const RAY_LENGTH: float = 2000.0
const WORLD_LAYER_MASK: int = 1
const RING_POINTS: int = 40
const RING_WIDTH: float = 0.16
const REDRAW_DISTANCE: float = 0.25
const GOOD: Color = Color("#F2BD72")
const WARN: Color = Color("#F2553D")


class Request:
	extends RefCounted
	var id: String = ""
	var title: String = ""
	## Radio del círculo (m).
	var radius: float = 0.6
	## (hit: Dictionary) → String: por qué no se puede ahí ("" si se puede).
	var refusal: Callable
	## (hit: Dictionary) → String: aviso que no lo impide (compañeros en la zona).
	var warning: Callable
	## (hit: Dictionary, screen_pos: Vector2) → void.
	var action: Callable
	## Si se cancela al cambiar la selección.
	var for_selection: bool = true


var request: Request
var buildings: Callable
var _camera: Camera3D
var _pending: Variant = null
var _swallow: int = MOUSE_BUTTON_NONE
var _drawn_at: Vector3 = Vector3.INF
var _drawn_color: Color
var _ring := MeshInstance3D.new()
var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _label := Label3D.new()


func setup(camera: Camera3D, building_list: Callable) -> void:
	_camera = camera
	buildings = building_list
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.no_depth_test = true
	_ring.mesh = _mesh
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = true
	_label.pixel_size = 0.00055
	_label.font_size = 28
	_label.outline_size = 9
	_label.render_priority = 5
	add_child(_label)
	visible = false


func arm(wanted: Request) -> void:
	request = wanted
	_pending = null
	_drawn_at = Vector3.INF
	_label.font = BmisTheme.font(true)
	changed.emit()


func cancel() -> void:
	if request == null:
		return
	request = null
	_pending = null
	visible = false
	changed.emit()


func cancel_for_selection() -> void:
	if request != null and request.for_selection:
		cancel()


func is_armed(id: String) -> bool:
	return request != null and request.id == id


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if not button.pressed and button.button_index == _swallow:
			_swallow = MOUSE_BUTTON_NONE
			get_viewport().set_input_as_handled()
		elif request != null and button.pressed and button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_pending = button.position
			_swallow = button.button_index
			get_viewport().set_input_as_handled()
	elif request != null and event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		cancel()
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if request == null or _camera == null or not _camera.is_inside_tree():
		return
	if _pending != null:
		var at: Vector2 = _pending
		_pending = null
		confirm(at)
		return
	var viewport := get_viewport()
	if viewport.gui_get_hovered_control() != null:
		visible = false
		return
	_preview(ray(viewport.get_mouse_position()))


## Confirma en `screen_pos` (las pruebas lo llaman directamente). Devuelve si se hizo.
func confirm(screen_pos: Vector2) -> bool:
	var hit := ray(screen_pos)
	if hit.is_empty() or request == null:
		return false
	var why: String = request.refusal.call(hit) if request.refusal.is_valid() else ""
	if not why.is_empty():
		# Sigue armado: se puede elegir otro lugar.
		OrderMarker.spawn(get_parent(), hit["position"], false, why)
		return false
	var done := request
	cancel()
	done.action.call(hit, screen_pos)
	return true


func ray(screen_pos: Vector2) -> Dictionary:
	var from := _camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(screen_pos) * RAY_LENGTH,
		WORLD_LAYER_MASK, Building.hidden_roof_rids(buildings.call()))
	return _camera.get_world_3d().direct_space_state.intersect_ray(query)


func _preview(hit: Dictionary) -> void:
	visible = not hit.is_empty()
	if hit.is_empty():
		return
	var point: Vector3 = hit["position"]
	var why: String = request.refusal.call(hit) if request.refusal.is_valid() else ""
	var warning: String = request.warning.call(hit) if why.is_empty() and request.warning.is_valid() else ""
	var color := GOOD if why.is_empty() and warning.is_empty() else WARN
	_label.text = request.title if why.is_empty() and warning.is_empty() else "%s\n%s" % [request.title, why + warning]
	_label.modulate = color.lightened(0.25)
	_label.position = point + Vector3.UP * 1.6
	if point.distance_to(_drawn_at) > REDRAW_DISTANCE or color != _drawn_color:
		_draw_ring(point, color)


## Círculo apoyado en el terreno.
func _draw_ring(center: Vector3, color: Color) -> void:
	_drawn_at = center
	_drawn_color = color
	_material.albedo_color = Color(color, 0.85)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	var space := _camera.get_world_3d().direct_space_state
	var width := clampf(request.radius * 0.012, 0.05, RING_WIDTH * 2.0)
	for i in RING_POINTS + 1:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / RING_POINTS)
		var at := center + out * request.radius
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 25.0, at + Vector3.DOWN * 25.0, WORLD_LAYER_MASK)
		var ground := space.intersect_ray(query)
		at.y = (ground["position"] as Vector3).y + 0.08 if not ground.is_empty() else center.y
		_mesh.surface_add_vertex(at)
		_mesh.surface_add_vertex(at + out * width)
	_mesh.surface_end()

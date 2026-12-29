class_name ShelterPlanner
extends Node3D

## JUG-320 (D634): el jugador elige dónde va un refugio. Con el modo activo (`begin`), el refugio se pega a la trinchera más
## cercana al cursor, del lado en que está: se ve su planta (verde si se puede; roja, con el motivo, si no). Clic izquierdo lo
## marca (`planned`); clic derecho o Esc cancela. Solo dibuja: lo cava un soldado después.

signal planned(plan: Dictionary)
signal cancelled

const RAY_LENGTH: float = 2000.0
const OK_COLOR: Color = Color(0.4, 0.9, 0.45, 0.5)
const BAD_COLOR: Color = Color(0.95, 0.2, 0.15, 0.55)
const DOOR_COLOR: Color = Color(1.0, 0.95, 0.6, 0.9)
const LIFT: float = 0.12

var active: bool = false
var camera: Camera3D
var map: MapData
var shelters: TrenchShelters
var plan: Dictionary = {}
## Tipo que se está poniendo (ShelterKind.id).
var kind_id: String = ""
var _mesh := ImmediateMesh.new()
var _label := Label.new()


func _ready() -> void:
	var view := MeshInstance3D.new()
	view.mesh = _mesh
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	view.material_override = material
	add_child(view)
	var layer := CanvasLayer.new()
	add_child(layer)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.visible = false
	layer.add_child(_label)


func begin(wanted: String = "") -> void:
	kind_id = wanted
	active = true
	plan = {}


func cancel() -> void:
	if not active:
		return
	active = false
	_clear()
	cancelled.emit()


func _clear() -> void:
	_mesh.clear_surfaces()
	_label.visible = false


func _physics_process(_delta: float) -> void:
	if active and camera != null and camera.is_inside_tree():
		hover(get_viewport().get_mouse_position())


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.is_pressed():
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_LEFT:
			if bool(plan.get("ok", false)):
				active = false
				_clear()
				planned.emit(plan)
			get_viewport().set_input_as_handled()
		elif button == MOUSE_BUTTON_RIGHT:
			cancel()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		cancel()
		get_viewport().set_input_as_handled()


func hover(screen: Vector2) -> void:
	var from := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * RAY_LENGTH, 1)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	_mesh.clear_surfaces()
	if hit.is_empty():
		plan = {}
		_label.visible = false
		return
	plan = shelters.plan_at(hit["position"], kind_id)
	if plan.has("line"):
		_draw(plan)
	var kind := ShelterKind.by_id(kind_id)
	_label.text = "%s para %d soldados: clic para ponerlo · clic derecho cancela" % [kind.title, kind.capacity] if bool(plan["ok"]) \
		else "%s: %s" % [kind.title, plan["reason"]]
	_label.position = screen + Vector2(18, 14)
	_label.visible = true


func _draw(shown: Dictionary) -> void:
	var line: PackedVector3Array = shown["line"]
	var out := (line[1] - line[0]).normalized()
	var across := Vector3.UP.cross(out)
	var color := OK_COLOR if bool(shown["ok"]) else BAD_COLOR
	var start := line[0] + out * float(shown["front"])
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(start, line[1], across * ShelterKind.by_id(kind_id).half, color)
	_quad(start - out * 0.25, start + out * 0.1, across * TrenchShelter.DOOR * 0.5, DOOR_COLOR)
	_mesh.surface_end()


func _quad(a: Vector3, b: Vector3, side: Vector3, color: Color) -> void:
	var steps := 5
	for n in steps:
		var p := a.lerp(b, float(n) / steps)
		var q := a.lerp(b, float(n + 1) / steps)
		var corners := [_lifted(p - side), _lifted(p + side), _lifted(q + side), _lifted(q - side)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			_mesh.surface_set_color(color)
			_mesh.surface_add_vertex(corners[i])


func _lifted(point: Vector3) -> Vector3:
	return Vector3(point.x, (map.height_at(point) if map != null else point.y) + LIFT, point.z)

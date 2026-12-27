class_name SightDebugView
extends MeshInstance3D

## Depuración de percepción (doc 03: la IA debe ser observable). Para los seleccionados,
## o para todos con F3, dibuja:
## - verde: línea desde los ojos a cada enemigo visible;
## - naranja: línea a la última posición recordada de cada enemigo que ya no ve,
##   más tenue cuanto menor es la confianza, con una cruz en esa posición;
## - violeta: lo mismo hacia una zona oída (D093), que no es la posición del tirador;
## - celeste: lo mismo hacia una zona señalada por un compañero (D094);
## - gris: bordes del campo de visión.
## Solo lee la memoria y la orientación; no consulta la física ni da información nueva.

const SEEN_COLOR: Color = Color(0.3, 1.0, 0.35, 0.9)
const MEMORY_COLOR: Color = Color(1.0, 0.6, 0.15, 0.9)
## Zona oída (D093): sin entidad; la cruz marca la estimación, no al tirador.
const HEARD_COLOR: Color = Color(0.75, 0.45, 1.0, 0.9)
## Zona señalada por un compañero (D094).
const SIGNALED_COLOR: Color = Color(0.3, 0.85, 1.0, 0.9)
const FOV_COLOR: Color = Color(0.85, 0.85, 0.85, 0.5)
const FOV_LINE_LENGTH: float = 8.0
const CROSS_SIZE: float = 0.4
const LINE_HEIGHT: float = 1.1

var show_all: bool = false
## Líneas dibujadas en el último frame, por color (para pruebas).
var seen_lines: int = 0
var memory_lines: int = 0
var line_count: int = 0
var _units: Array[Soldier] = []
var _selection: SelectionController
var _registry: EntityRegistry
var _immediate := ImmediateMesh.new()


func _ready() -> void:
	mesh = _immediate
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func setup(units: Array[Soldier], selection: SelectionController, registry: EntityRegistry) -> void:
	_units.assign(units)
	_selection = selection
	_registry = registry


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_F10 and event.shift_pressed:
		show_all = not show_all
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_immediate.clear_surfaces()
	line_count = 0
	seen_lines = 0
	memory_lines = 0
	var observers := _observers()
	if observers.is_empty():
		return
	_immediate.surface_begin(Mesh.PRIMITIVE_LINES)
	for observer in observers:
		_draw_observer(observer)
	_immediate.surface_end()


func _observers() -> Array[Soldier]:
	var observers: Array[Soldier] = []
	for unit in _units:
		if unit.is_capable() and (show_all or unit.is_selected()):
			observers.append(unit)
	return observers


func _draw_observer(observer: Soldier) -> void:
	var eye := observer.get_eye_point()
	var facing := observer.get_look_direction()
	var half_fov := deg_to_rad(PerceptionService.FIELD_OF_VIEW_DEGREES * 0.5)
	for side in [-1.0, 1.0]:
		_line(eye, eye + facing.rotated(Vector3.UP, half_fov * side) * FOV_LINE_LENGTH, FOV_COLOR)
	for record in observer.memory.records():
		var target := _registry.get_entity(record.entity_id) as Soldier
		if record.is_visible and target != null:
			_line(eye, target.get_aim_point(), SEEN_COLOR)
			seen_lines += 1
		else:
			memory_lines += 1
			var color: Color = {"sound": HEARD_COLOR, "signal": SIGNALED_COLOR}.get(record.source, MEMORY_COLOR)
			color.a *= clampf(record.confidence, 0.15, 1.0)
			var spot := record.last_position + Vector3.UP * LINE_HEIGHT
			_line(eye, spot, color)
			_line(spot + Vector3(-CROSS_SIZE, 0, -CROSS_SIZE), spot + Vector3(CROSS_SIZE, 0, CROSS_SIZE), color)
			_line(spot + Vector3(-CROSS_SIZE, 0, CROSS_SIZE), spot + Vector3(CROSS_SIZE, 0, -CROSS_SIZE), color)


func _line(from: Vector3, to: Vector3, color: Color) -> void:
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(from)
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(to)
	line_count += 1

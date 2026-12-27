class_name CoverDebugView
extends MeshInstance3D

## Depuración de cobertura (doc 03 §2: mostrar las decisiones). F4 la enciende o apaga.
## - Cada candidato: una cruz en el suelo y una flecha hacia el objeto que lo cubre;
##   blanca si está libre, del color del bando que lo reserva si no.
## - Cada soldado seleccionado con una reserva: línea amarilla hasta su cobertura.
## Solo lee CoverService; no consulta la física ni cambia nada.

const FREE_COLOR: Color = Color(0.95, 0.95, 0.95, 0.85)
const ROUTE_COLOR: Color = Color(1.0, 0.85, 0.2, 0.9)
const CROSS_SIZE: float = 0.35
const ARROW_LENGTH: float = 0.7
const HEIGHT: float = 0.05

## Reservas dibujadas en el último frame (para pruebas).
var reserved_count: int = 0
## Envíos de geometría al motor (diagnóstico, no estado táctico).
var mesh_update_count: int = 0
var _cover: CoverService
var _registry: EntityRegistry
var _units: Array[Soldier] = []
var _immediate := ImmediateMesh.new()
## Solo valores visuales copiados: cantidades, filas, candidatos y rutas. Sin referencias
## a diccionarios/candidatos mutables del servicio.
var _published_state: Array = []


func _ready() -> void:
	mesh = _immediate
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func setup(cover: CoverService, registry: EntityRegistry, units: Array[Soldier]) -> void:
	_cover = cover
	_registry = registry
	_units.assign(units)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_F11 and event.shift_pressed:
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var state := _capture_state()
	if state == _published_state:
		return
	_immediate.clear_surfaces()
	if not state.is_empty():
		_draw_state(state)
	_published_state = state
	mesh_update_count += 1


## JUG-019: el estado se copia en arrays empaquetados ([cantidades, filas y tramos de las caras,
## posiciones y normales de los candidatos, colores, extremos de las rutas]): cuesta menos
## construirlo y compararlo a cada cuadro que una lista de valores sueltos.
func _capture_state() -> Array:
	reserved_count = 0
	if _cover == null or not visible or (_cover.candidates().is_empty() and _cover.surfaces().is_empty()):
		return []
	var faces := PackedVector3Array()
	# Cobertura continua (D125): el tramo útil de cada cara, a la distancia de su primera fila.
	for face in _cover.surfaces():
		var row: Vector3 = face["center"] + face["normal"] * float(face["depths"][0]) + Vector3.UP * HEIGHT
		var reach: Vector3 = face["along"] * float(face["usable"])
		faces.append(row)
		faces.append(reach)
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for candidate in _cover.candidates():
		var color := FREE_COLOR
		# JUG-019: sin `reserved_by` no hay titular (`holder_of` daría ""); se evita buscar por ID
		# cada candidato libre.
		var owner_id := _cover.holder_of(candidate.candidate_id) if not candidate.reserved_by.is_empty() else ""
		var holder := _registry.get_entity(owner_id) as Soldier if not owner_id.is_empty() else null
		if holder != null:
			var faction_color: Color = Soldier.FACTION_COLORS.get(holder.faction_id, FREE_COLOR)
			color = faction_color.lightened(0.3)
			reserved_count += 1
		points.append(candidate.position)
		points.append(candidate.normal)
		colors.append(color)
	var routes := PackedVector3Array()
	for unit in _units:
		if not unit.is_capable() or not unit.is_selected():
			continue
		var held := _cover.held_by(unit.entity_id)
		if held != null:
			routes.append(unit.global_position + Vector3.UP * HEIGHT)
			routes.append(held.position + Vector3.UP * HEIGHT)
	return [_cover.surfaces().size(), _cover.candidates().size(), faces, points, colors, routes]


func _draw_state(state: Array) -> void:
	_immediate.surface_begin(Mesh.PRIMITIVE_LINES)
	var faces: PackedVector3Array = state[2]
	for index in range(0, faces.size(), 2):
		var row := faces[index]
		var reach := faces[index + 1]
		_line(row - reach, row + reach, FREE_COLOR)
	var points: PackedVector3Array = state[3]
	var colors: PackedColorArray = state[4]
	for candidate in colors.size():
		var base := points[2 * candidate] + Vector3.UP * HEIGHT
		var normal := points[2 * candidate + 1]
		var color := colors[candidate]
		_line(base + Vector3(-CROSS_SIZE, 0, -CROSS_SIZE), base + Vector3(CROSS_SIZE, 0, CROSS_SIZE), color)
		_line(base + Vector3(-CROSS_SIZE, 0, CROSS_SIZE), base + Vector3(CROSS_SIZE, 0, -CROSS_SIZE), color)
		_line(base, base - normal * ARROW_LENGTH, color)
	var routes: PackedVector3Array = state[5]
	for index in range(0, routes.size(), 2):
		_line(routes[index], routes[index + 1], ROUTE_COLOR)
	_immediate.surface_end()


func _line(from: Vector3, to: Vector3, color: Color) -> void:
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(from)
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(to)

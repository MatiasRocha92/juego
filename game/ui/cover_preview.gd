class_name CoverPreview
extends Node3D

## Vista previa de puestos (D123, D124, D126), como en Company of Heroes: con soldados
## seleccionados, un círculo verde en cada sitio que ocuparía cada uno si hiciera clic derecho
## donde está el cursor, antes de mandarlos. Junto a una cobertura (SquadController.is_near_cover)
## o con Ctrl = línea de cobertura (el mismo plan que OCCUPY_COVER_LINE); en el suelo, si toda
## la selección es de escuadrones con avance táctico (D126), el primer paso del avance
## (BoundingAdvance.plan_first_bound).
## JUG-038 (D221): sin Ctrl, junto a una cobertura o dentro de un edificio, el clic solo agrupa:
## círculos azules donde se agruparían (`CommandDispatcher.gather_spots`).
## Sin puestos, un círculo rojo bajo el cursor. Solo lee: el plan no reserva ni mueve nada.
## Se recalcula al mover el cursor o al cambiar la selección, como mucho cada REPLAN_SECONDS.

enum Mode { NONE, COVER_LINE, BOUNDS, GATHER }

const REPLAN_SECONDS: float = 0.15
## El cursor tiene que moverse esto en el suelo para recalcular.
const REPLAN_DISTANCE: float = 0.4
## Aunque no se mueva nada, se recalcula cada tanto (los soldados sí se mueven).
const REFRESH_SECONDS: float = 0.6
const POST_COLOR: Color = Color(0.35, 1.0, 0.45, 0.85)
const NONE_COLOR: Color = Color(1.0, 0.25, 0.2, 0.7)
const GATHER_COLOR: Color = Color(0.35, 0.7, 1.0, 0.85)
const LIFT: float = 0.06

var _camera: Camera3D
var _selection: SelectionController
var _squad: SquadController
var _bounds: BoundingAdvance
## Si está, dice qué escuadrones tienen avance táctico (D126).
var squads: SquadRoster
## JUG-038: si está, la vista previa de agruparse y los edificios.
var dispatcher: CommandDispatcher
var _rings: Array[MeshInstance3D] = []
var _post_material := _material(POST_COLOR)
var _none_material := _material(NONE_COLOR)
var _gather_material := _material(GATHER_COLOR)
var _mode: Mode = Mode.NONE
var _point: Vector3 = Vector3.INF
var _selected: Array[String] = []
var _wait: float = 0.0
var _age: float = 0.0
## Puestos mostrados (pruebas): entity_id -> posición.
var shown: Dictionary = {}


func setup(camera: Camera3D, selection: SelectionController, squad: SquadController, bounds: BoundingAdvance) -> void:
	name = "CoverPreview"
	_camera = camera
	_selection = selection
	_squad = squad
	_bounds = bounds


## Modo (D126, D127): con Alt (supresión), nada; con Ctrl, línea de cobertura; si la selección
## avanza en modo táctico, el primer paso del avance (también junto a una cobertura: el clic
## avanza hasta ella); si no, junto a una cobertura o dentro de un edificio, agruparse (JUG-038).
static func mode_for(ctrl: bool, alt: bool, near_cover: bool, tactical: bool, inside: bool = false) -> Mode:
	if alt:
		return Mode.NONE
	if ctrl:
		return Mode.COVER_LINE
	if tactical:
		return Mode.BOUNDS
	return Mode.GATHER if near_cover or inside else Mode.NONE


func _physics_process(delta: float) -> void:
	if _camera == null:
		return
	_wait -= delta
	_age += delta
	var units := _selection.selected_units()
	var viewport := get_viewport()
	if units.is_empty() or viewport.gui_get_hovered_control() != null:
		_clear()
		return
	var point := _ground_under(viewport.get_mouse_position())
	if not point.is_finite():
		_clear()
		return
	var ctrl := Input.is_key_pressed(KEY_CTRL)
	var alt := Input.is_key_pressed(KEY_ALT)
	var inside := false
	if dispatcher != null:
		for building in dispatcher.buildings:
			inside = inside or building.contains(point)
	var mode := mode_for(ctrl, alt, not ctrl and _squad.is_near_cover(point), _all_tactical(units), inside)
	if mode == Mode.NONE:
		_clear()
		return
	var ids := _selection.selected_ids()
	var changed := mode != _mode or ids != _selected or GroundMath.flat_distance(point, _point) >= REPLAN_DISTANCE
	if (changed and _wait <= 0.0) or _age >= REFRESH_SECONDS:
		show_plan(mode, units, point)


## Calcula y muestra el plan de `units` para `point` (las pruebas lo llaman directamente).
func show_plan(mode: Mode, units: Array[Soldier], point: Vector3) -> void:
	_mode = mode
	_point = point
	_selected.assign(_ids(units))
	_wait = REPLAN_SECONDS
	_age = 0.0
	var plan: CoverLinePlan = null
	if mode == Mode.COVER_LINE:
		# D222: dentro de una casa, los mismos puestos de las aberturas que dará la orden.
		plan = dispatcher.cover_line_plan(units, point) if dispatcher != null else _squad.plan_cover_line(units, point)
	elif mode == Mode.BOUNDS and units.size() >= BoundingAdvance.MIN_MEMBERS:
		plan = _bounds.plan_first_bound(units, point)
	shown.clear()
	var positions: Array[Vector3] = []
	if mode == Mode.GATHER and dispatcher != null:
		positions = dispatcher.gather_spots(units, point)
	if plan != null:
		for entity_id: String in plan.assignments:
			var post: CoverEvaluation = plan.assignments[entity_id]
			shown[entity_id] = post.position
			positions.append(post.position)
	_draw_rings(positions, point)


## Todos los seleccionados son de escuadrones con avance táctico (D126).
func _all_tactical(units: Array[Soldier]) -> bool:
	if squads == null:
		return false
	for unit in units:
		var squad := squads.squad_of(unit.entity_id)
		if squad == null or not squad.tactical_advance:
			return false
	return true


func _clear() -> void:
	if _mode == Mode.NONE and shown.is_empty():
		return
	_mode = Mode.NONE
	_point = Vector3.INF
	shown.clear()
	for ring in _rings:
		ring.visible = false


func _draw_rings(positions: Array[Vector3], point: Vector3) -> void:
	var count := maxi(positions.size(), 1)
	while _rings.size() < count:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.35
		torus.outer_radius = 0.5
		ring.mesh = torus
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_rings.append(ring)
	for i in _rings.size():
		var ring := _rings[i]
		ring.visible = i < count
		if i >= count:
			continue
		var empty := positions.is_empty()
		ring.material_override = _none_material if empty else (_gather_material if _mode == Mode.GATHER else _post_material)
		ring.global_position = (point if empty else positions[i]) + Vector3.UP * LIFT


func _ground_under(screen_pos: Vector2) -> Vector3:
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * CommandInput.RAY_LENGTH
	var roofs: Array[RID] = Building.hidden_roof_rids(dispatcher.buildings) if dispatcher != null else []
	var query := PhysicsRayQueryParameters3D.create(from, to, CommandInput.WORLD_LAYER_MASK, roofs)
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF


static func _ids(units: Array[Soldier]) -> Array[String]:
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	return ids


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	return material

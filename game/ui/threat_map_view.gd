class_name ThreatMapView
extends MeshInstance3D

## F6-2 (D274): F11 enciende o apaga el mapa de amenaza conocido del soldado seleccionado (el
## primero si hay varios): una rejilla de RADIUS m alrededor de él, de verde (nadie de los que
## recuerda ve ese punto) a rojo (peligro 1). Se recalcula cada REFRESH_SECONDS. Solo lee
## ThreatMap y la memoria del soldado.

const RADIUS: float = 16.0
const SPACING: float = 2.0
const REFRESH_SECONDS: float = 0.5
const HEIGHT: float = 0.08
const SAFE_COLOR: Color = Color(0.2, 0.9, 0.3, 0.25)
const DANGER_COLOR: Color = Color(1.0, 0.15, 0.1, 0.55)

## Para las pruebas: celdas dibujadas y cuántas con peligro > 0,5.
var cell_count: int = 0
var hot_count: int = 0
var _units: Array[Soldier] = []
var _map: ThreatMap
var _immediate := ImmediateMesh.new()
var _since: float = INF


func _ready() -> void:
	mesh = _immediate
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func setup(units: Array[Soldier], map: ThreatMap) -> void:
	_units.assign(units)
	_map = map


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and event.keycode == KEY_F11 and not event.shift_pressed:
		visible = not visible
		_since = INF
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible or _map == null:
		if cell_count > 0:
			_immediate.clear_surfaces()
			cell_count = 0
		return
	_since += delta
	if _since < REFRESH_SECONDS:
		return
	_since = 0.0
	refresh()


func refresh() -> void:
	_immediate.clear_surfaces()
	cell_count = 0
	hot_count = 0
	var unit: Soldier = null
	for candidate in _units:
		if is_instance_valid(candidate) and candidate.is_selected() and candidate.is_capable():
			unit = candidate
			break
	if unit == null:
		return
	var threats := unit.memory.strongest(ThreatMap.MAX_THREATS)
	var space := unit.get_world_3d().direct_space_state
	var steps := floori(RADIUS / SPACING)
	var half := SPACING * 0.45
	_immediate.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in range(-steps, steps + 1):
		for iz in range(-steps, steps + 1):
			var point := unit.global_position + Vector3(ix * SPACING, 0.0, iz * SPACING)
			var value := _map.danger_from(threats, space, point)
			var color := SAFE_COLOR.lerp(DANGER_COLOR, value)
			var y := point.y + HEIGHT
			var a := Vector3(point.x - half, y, point.z - half)
			var b := Vector3(point.x + half, y, point.z - half)
			var c := Vector3(point.x + half, y, point.z + half)
			var d := Vector3(point.x - half, y, point.z + half)
			for vertex: Vector3 in [a, b, c, a, c, d]:
				_immediate.surface_set_color(color)
				_immediate.surface_add_vertex(vertex)
			cell_count += 1
			hot_count += 1 if value > 0.5 else 0
	_immediate.surface_end()

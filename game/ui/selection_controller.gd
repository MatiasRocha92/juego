class_name SelectionController
extends Node

## Selección por clic, por rectángulo de arrastre y aditiva con Shift. Esc deselecciona.
## Doble clic en un soldado: su escuadrón entero (D121, SquadRoster); el panel de escuadrones
## llama a `select_squad`. Un clic sigue eligiendo a un solo soldado.
## Solo decide qué está seleccionado; no emite órdenes.
## JUG-042 (D226): un clic (sin arrastrar) en una casa de `buildings`, sin soldado debajo, no vacía
## la selección: avisa con `building_clicked` (el menú de la casa). Se resuelve en el siguiente
## paso de física, donde la consulta al espacio físico es segura.
## JUG-217: con `vehicles` (VehicleForce), los vehículos del bando del jugador también se seleccionan
## con los mismos gestos: clic sobre el casco, rectángulo (mezcla soldados y vehículos), Mayús para
## añadir o quitar. `selection_changed` sigue llevando solo los soldados (los ids que entiende el
## despachador); los vehículos van en `vehicles_selection_changed`.

signal selection_changed(selected_ids: Array[String])
signal drag_rect_changed(rect: Rect2)
signal building_clicked(building: Building, point: Vector3, screen_pos: Vector2)
signal vehicles_selection_changed(vehicles: Array[TrackedVehicle])

const CLICK_THRESHOLD_PX: float = 6.0
const MIN_PICK_RADIUS_PX: float = 8.0
const RAY_LENGTH: float = 2000.0
const WORLD_LAYER_MASK: int = 1
## El punto del clic se mete esto en la pared tocada antes de ver si es de la casa (m).
const WALL_PROBE: float = 0.3

## JUG-042: casas que se pueden señalar (las del dispatcher).
var buildings: Array[Building] = []
## JUG-217: vehículos seleccionables (null: solo soldados, como antes).
var vehicles: VehicleForce

var _camera: Camera3D
var _units: Array[Soldier] = []
var _selected: Array[Soldier] = []
var _selected_vehicles: Array[TrackedVehicle] = []
var _drag_start: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _squads: SquadRoster
var _pending_building_click: Variant = null
var _pending_additive: bool = false


func setup(camera: Camera3D, units: Array[Soldier], squads: SquadRoster = null) -> void:
	_camera = camera
	_units.assign(units)
	_squads = squads


func selected_units() -> Array[Soldier]:
	return _selected.duplicate()


## JUG-217: vehículos seleccionados.
func selected_vehicles() -> Array[TrackedVehicle]:
	return _selected_vehicles.duplicate()


func selected_ids() -> Array[String]:
	var ids: Array[String] = []
	for unit in _selected:
		ids.append(unit.entity_id)
	return ids


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var button: InputEventMouseButton = event
		if button.pressed and button.double_click:
			# El segundo clic ya seleccionó al soldado al soltar el primero: ahora, su escuadrón.
			_dragging = false
			select_squad_at(button.position, button.shift_pressed)
		elif button.pressed:
			_dragging = true
			_drag_start = button.position
		elif _dragging:
			_dragging = false
			drag_rect_changed.emit(Rect2())
			if button.position.distance_to(_drag_start) < CLICK_THRESHOLD_PX:
				if unit_at(button.position) == null and vehicle_at(button.position) == null and not buildings.is_empty():
					_pending_building_click = button.position
					_pending_additive = button.shift_pressed
				else:
					select_at(button.position, button.shift_pressed)
			else:
				select_in_rect(_rect_to(button.position), button.shift_pressed)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var motion: InputEventMouseMotion = event
		drag_rect_changed.emit(_rect_to(motion.position))
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE \
			and not (_selected.is_empty() and _selected_vehicles.is_empty()):
		# JUG-297: sin nada elegido, Esc sigue de largo y abre el menú (Lab).
		clear_selection()
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	# JUG-258: el que sube a un vehículo sale de la selección.
	for unit in _selected:
		if unit.is_aboard():
			deselect_unit(unit)
			break
	if _pending_building_click == null:
		return
	var screen_pos: Vector2 = _pending_building_click
	_pending_building_click = null
	var hit := {}
	if _camera != null and _camera.is_inside_tree():
		var from := _camera.project_ray_origin(screen_pos)
		var query := PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(screen_pos) * RAY_LENGTH,
			WORLD_LAYER_MASK, Building.hidden_roof_rids(buildings))
		hit = _camera.get_world_3d().direct_space_state.intersect_ray(query)
	var building := building_at_hit(buildings, hit)
	if building != null:
		building_clicked.emit(building, hit["position"], screen_pos)
	else:
		select_at(screen_pos, _pending_additive)


## La casa de `buildings` que toca `hit` (resultado de un rayo: suelo de dentro, techo o pared), o null.
static func building_at_hit(candidates: Array[Building], hit: Dictionary) -> Building:
	if hit.is_empty():
		return null
	var probe: Vector3 = hit["position"] - (hit["normal"] as Vector3) * WALL_PROBE
	for building in candidates:
		if building.contains(hit["position"]) or building.contains(probe) or building.entrance_at(hit["position"]) != Building.OUTSIDE:
			return building
	return null


## Clic: sin Shift reemplaza la selección (vacía si no hay unidad); con Shift alterna la unidad.
## JUG-217: sin soldado debajo, el vehículo bajo el cursor.
func select_at(screen_pos: Vector2, additive: bool) -> void:
	var hit := unit_at(screen_pos)
	var next := _base_for(additive)
	var next_vehicles := _vehicle_base_for(additive)
	if hit != null:
		if additive and next.has(hit):
			next.erase(hit)
		elif not next.has(hit):
			next.append(hit)
	else:
		var vehicle := vehicle_at(screen_pos)
		if vehicle != null:
			if additive and next_vehicles.has(vehicle):
				next_vehicles.erase(vehicle)
			elif not next_vehicles.has(vehicle):
				next_vehicles.append(vehicle)
	_apply(next, next_vehicles)


func select_in_rect(rect: Rect2, additive: bool) -> void:
	var next := _base_for(additive)
	for unit in _units:
		if unit.is_capable() and not unit.is_aboard() and not next.has(unit) and not _camera.is_position_behind(unit.get_center()) \
				and rect.has_point(_camera.unproject_position(unit.get_center())):
			next.append(unit)
	var next_vehicles := _vehicle_base_for(additive)
	if vehicles != null:
		for vehicle in VehicleForce.in_rect(_camera, vehicles.selectable(), rect):
			if not next_vehicles.has(vehicle):
				next_vehicles.append(vehicle)
	_apply(next, next_vehicles)


func clear_selection() -> void:
	var none: Array[TrackedVehicle] = []
	_apply([], none)


## El escuadrón (sus capaces del bando seleccionable) del soldado bajo `screen_pos`; sin escuadrón, solo él.
func select_squad_at(screen_pos: Vector2, additive: bool) -> void:
	var hit := unit_at(screen_pos)
	var squad := _squads.squad_of(hit.entity_id) if hit != null and _squads != null else null
	if squad == null:
		select_at(screen_pos, additive)
		return
	select_squad(squad, additive)


## Selecciona los capaces de `squad` que están entre los seleccionables (con Shift, los añade).
func select_squad(squad: Squad, additive: bool) -> void:
	var next := _base_for(additive)
	for unit in _units:
		if unit.is_capable() and not unit.is_aboard() and squad.has_member(unit.entity_id) and not next.has(unit):
			next.append(unit)
	_apply(next, _vehicle_base_for(additive))


## Unidad bajo el cursor: distancia al segmento pies–cabeza proyectado, con el radio
## del cuerpo en píxeles, para que el área de clic siga al zoom.
func unit_at(screen_pos: Vector2) -> Soldier:
	return pick_unit(_camera, _units, screen_pos)


## JUG-217: vehículo seleccionable bajo el cursor, o null.
func vehicle_at(screen_pos: Vector2) -> TrackedVehicle:
	if vehicles == null or _camera == null:
		return null
	return VehicleForce.pick(_camera, vehicles.selectable(), screen_pos)


## Quita de la selección a una unidad abatida. Sigue en la lista: caída no se puede
## seleccionar (`is_capable`), y al levantarse vuelve a poder (D111).
func deselect_unit(unit: Soldier) -> void:
	if _selected.has(unit):
		var next := _selected.duplicate()
		next.erase(unit)
		_apply(next, _selected_vehicles.duplicate())


## Unidad viva de `candidates` bajo `screen_pos`, o null. La usan selección y órdenes.
static func pick_unit(camera: Camera3D, candidates: Array[Soldier], screen_pos: Vector2) -> Soldier:
	var right := camera.global_transform.basis.x
	var best: Soldier = null
	var best_distance := INF
	for unit in candidates:
		if not unit.is_capable() or unit.is_aboard() or camera.is_position_behind(unit.get_center()):
			continue
		var foot := camera.unproject_position(unit.global_position)
		var head := camera.unproject_position(unit.global_position + Vector3.UP * Soldier.BODY_HEIGHT)
		var radius_px := maxf(
			foot.distance_to(camera.unproject_position(unit.global_position + right * Soldier.BODY_RADIUS)),
			MIN_PICK_RADIUS_PX)
		var distance := screen_pos.distance_to(Geometry2D.get_closest_point_to_segment(screen_pos, foot, head))
		if distance <= radius_px and distance < best_distance:
			best = unit
			best_distance = distance
	return best


func _base_for(additive: bool) -> Array[Soldier]:
	var base: Array[Soldier] = []
	if additive:
		base.assign(_selected)
	return base


func _vehicle_base_for(additive: bool) -> Array[TrackedVehicle]:
	var base: Array[TrackedVehicle] = []
	if additive:
		base.assign(_selected_vehicles)
	return base


func _rect_to(end: Vector2) -> Rect2:
	return Rect2(_drag_start, end - _drag_start).abs()


func _apply(next: Array[Soldier], next_vehicles: Array[TrackedVehicle] = []) -> void:
	next.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.entity_id < b.entity_id)
	for unit in _selected:
		unit.set_selected(false)
	_selected = next
	for unit in _selected:
		unit.set_selected(true)
	var vehicles_changed := next_vehicles != _selected_vehicles
	_selected_vehicles = next_vehicles
	if vehicles != null:
		vehicles.set_selected(_selected_vehicles)
	selection_changed.emit(selected_ids())
	if vehicles_changed:
		vehicles_selection_changed.emit(_selected_vehicles.duplicate())

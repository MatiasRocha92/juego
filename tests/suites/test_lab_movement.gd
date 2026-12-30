extends TestSuite

## RTS-001 etapa 2: arena, cámara, IDs y selección.

const EXPECTED_UNITS: int = 8
## Las filas quedan a ~27 px en pantalla con el zoom por defecto: el margen debe ser menor.
const RECT_MARGIN_PX: float = 10.0

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree)
	var lab := await _h.open()
	_check_entities(lab)
	_check_camera(lab.tactical_camera)
	_check_camera_drag(lab.tactical_camera)
	_check_eye_level(lab)
	await tree.process_frame
	await _check_selection(lab)
	await _check_restart()


func _check_entities(lab: LabMovement) -> void:
	check(lab.units.size() == EXPECTED_UNITS, "hay %d soldados (obtenido %d)" % [EXPECTED_UNITS, lab.units.size()])
	check(lab.registry.count() == EXPECTED_UNITS, "el registro tiene %d entidades" % EXPECTED_UNITS)
	var seen: Dictionary = {}
	var consistent := true
	for unit in lab.units:
		seen[unit.entity_id] = true
		consistent = consistent and unit.faction_id == "A" and unit.definition_id != "" \
			and lab.registry.get_entity(unit.entity_id) == unit and unit.name == unit.entity_id
	check(seen.size() == EXPECTED_UNITS, "los IDs son únicos")
	check(seen.has("A-SOL-01") and seen.has("A-SOL-08"), "los IDs van de A-SOL-01 a A-SOL-08")
	check(consistent, "cada soldado tiene bando, definición, nombre de nodo y entrada de registro coherentes")


func _check_camera(cam: TacticalCamera) -> void:
	check(cam.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "CAM-01: la cámara tiene perspectiva (D195)")
	check(is_equal_approx(cam.distance, TacticalCamera.DEFAULT_DISTANCE), "CAM-01: empieza en la distancia por defecto")
	var pivot := cam.global_position
	var looks_at_pivot := (pivot - cam.camera.global_position).normalized().dot(-cam.camera.global_basis.z) > 0.9999
	check(looks_at_pivot, "CAM-01: la cámara mira al pivote")

	var distance_before := cam.distance
	var pitch_before := cam.pitch_degrees()
	cam.zoom(1)
	check(cam.distance < distance_before and cam.camera.position.length() < distance_before,
		"CAM-02: acercar reduce la distancia")
	check(cam.pitch_degrees() < pitch_before, "CAM-02: al acercar se ve más de frente (%.1f° → %.1f°)" % [
		pitch_before, cam.pitch_degrees()])
	cam.zoom(100)
	check(is_equal_approx(cam.distance, TacticalCamera.MIN_DISTANCE)
			and is_equal_approx(cam.pitch_degrees(), TacticalCamera.NEAR_PITCH_DEG), "CAM-02: el zoom tiene un mínimo")
	cam.zoom(-100)
	check(is_equal_approx(cam.distance, TacticalCamera.MAX_DISTANCE)
			and is_equal_approx(cam.pitch_degrees(), TacticalCamera.FAR_PITCH_DEG), "CAM-02: el zoom tiene un máximo")
	looks_at_pivot = (pivot - cam.camera.global_position).normalized().dot(-cam.camera.global_basis.z) > 0.9999
	check(looks_at_pivot, "CAM-02: con cualquier zoom mira al pivote")
	cam.distance = TacticalCamera.DEFAULT_DISTANCE

	cam.pan(Vector2.RIGHT, 100.0)
	check(is_equal_approx(cam.position.x, cam.bounds_half_extent), "el desplazamiento se limita al borde de la arena")
	cam.position = Vector3.ZERO

	cam.rotate_yaw(90.0)
	check(is_equal_approx(cam.rotation.y, PI / 2.0), "Q/E rotan el pivote")
	cam.pan(Vector2.RIGHT, 0.1)
	check(cam.position.z < 0.0 and absf(cam.position.x) < 0.01, "el desplazamiento sigue la rotación")
	cam.rotate_yaw(-90.0)
	cam.position = Vector3.ZERO


## JUG-323: rueda apretada y arrastrar gira e inclina; la inclinación queda y tiene topes.
func _check_camera_drag(cam: TacticalCamera) -> void:
	var normal := cam.pitch_degrees()
	_move_mouse(Vector2(200, 100))
	check(is_zero_approx(cam.rotation.y) and is_equal_approx(cam.pitch_degrees(), normal), "CAM-03: sin apretar la rueda el ratón no mueve la cámara")
	_wheel_button(true)
	check(cam.is_dragging(), "CAM-03: apretar la rueda empieza el arrastre")
	_move_mouse(Vector2(100, -50))
	check(is_equal_approx(rad_to_deg(cam.rotation.y), -100.0 * TacticalCamera.DRAG_YAW_DEG)
		and is_equal_approx(cam.pitch_degrees(), normal - 50.0 * TacticalCamera.DRAG_PITCH_DEG), "CAM-03: a los lados gira; arriba mira más de frente (%.1f°)" % cam.pitch_degrees())
	check((cam.global_position - cam.camera.global_position).normalized().dot(-cam.camera.global_basis.z) > 0.9999, "CAM-03: sigue mirando al pivote")
	_move_mouse(Vector2(0, -5000))
	check(is_equal_approx(cam.pitch_degrees(), TacticalCamera.MIN_PITCH_DEG), "CAM-03: tope de frente")
	_move_mouse(Vector2(0, 10))
	check(cam.pitch_degrees() > TacticalCamera.MIN_PITCH_DEG + 1.0, "CAM-03: al volver del tope responde enseguida")
	_move_mouse(Vector2(0, 5000))
	check(is_equal_approx(cam.pitch_degrees(), TacticalCamera.MAX_PITCH_DEG), "CAM-03: tope desde arriba")
	_move_mouse(Vector2(0, -300))
	_wheel_button(false)
	var chosen := cam.pitch_degrees()
	_move_mouse(Vector2(50, 50))
	check(not cam.is_dragging() and is_equal_approx(cam.pitch_degrees(), chosen), "CAM-03: al soltar, queda como estaba")
	for i in 2:
		_wheel_button(true)
		_wheel_button(false)
	check(is_equal_approx(cam.pitch_degrees(), normal) and is_zero_approx(cam.rotation.y), "CAM-03: dos toques a la rueda, vista normal")
	_wheel_button(true)
	cam.input_enabled = false
	check(not cam.is_dragging(), "CAM-03: otra vista toma el ratón: se corta el arrastre")
	cam.input_enabled = true
	# Una loma más alta que la cámara: la sube sin cambiar hacia dónde mira.
	var facing := cam.camera.global_basis.z
	cam.ground_height = func(_at: Vector3) -> float: return 60.0
	cam.distance = TacticalCamera.DEFAULT_DISTANCE
	check(is_equal_approx(cam.camera.global_position.y, 60.0 + TacticalCamera.GROUND_CLEARANCE) and cam.camera.global_basis.z.is_equal_approx(facing), "CAM-04: no queda dentro de una loma")
	cam.ground_height = Callable()
	cam.distance = TacticalCamera.DEFAULT_DISTANCE


## JUG-324: horizontal, el ojo queda a la altura de una persona, no se elige a nadie detrás de la cámara y el
## recuadro del mapa sale hacia adelante.
func _check_eye_level(lab: LabMovement) -> void:
	var cam := lab.tactical_camera
	cam.drag(Vector2(0, -cam.pitch_degrees() / TacticalCamera.DRAG_PITCH_DEG))
	var eye := cam.camera.get_camera_transform()
	check(absf(cam.pitch_degrees()) < 0.01 and is_equal_approx(eye.origin.y, TacticalCamera.GROUND_CLEARANCE) and absf(eye.basis.z.y) < 0.001,
		"CAM-05: horizontal a %.2f m del suelo" % eye.origin.y)
	# El ojo en medio de los soldados: unos adelante y otros atrás.
	var middle := Vector3.ZERO
	for unit in lab.units:
		middle += unit.global_position / lab.units.size()
	cam.rotate_yaw(90.0)
	cam.position = Vector3(middle.x - cam.distance, 0, middle.z)
	var behind := lab.units.filter(func(unit: Soldier) -> bool: return cam.camera.is_position_behind(unit.get_center()))
	lab.selection.select_in_rect(Rect2(-1e6, -1e6, 2e6, 2e6), false)
	var picked := lab.selection.selected_units()
	check(behind.size() > 0 and picked.size() == lab.units.size() - behind.size() and picked.all(func(unit: Soldier) -> bool: return unit not in behind),
		"CAM-05: el recuadro no elige a los %d de atrás" % behind.size())
	lab.selection.clear_selection()
	var ahead := -cam.camera.global_basis.z
	check(lab.minimap.view_corners().size() == 4 and Array(lab.minimap.view_corners()).all(func(at: Vector3) -> bool: return at.is_finite() and (at - cam.camera.global_position).dot(ahead) > 0.0),
		"CAM-05: lo que ve la cámara, en el mapa, sale hacia adelante")
	cam.reset_view()
	cam.position = Vector3.ZERO


func _wheel_button(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_MIDDLE
	event.position = Vector2(300, 200)
	event.pressed = down
	_h.viewport.push_input(event)


func _move_mouse(by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = Vector2(300, 200) + by
	event.relative = by
	_h.viewport.push_input(event)


func _check_selection(lab: LabMovement) -> void:
	var first := lab.units[0]
	var second := lab.units[1]
	var empty_spot := _h.screen_of(Vector3(20, 0, 20))

	_h.click(_h.screen_of(first.get_center()))
	check(lab.selection.selected_ids() == [first.entity_id], "clic selecciona una unidad")
	check(first.is_selected() and not second.is_selected(), "el anillo se muestra solo en la seleccionada")

	_h.click(_h.screen_of(second.get_center()), true)
	check(lab.selection.selected_ids().size() == 2, "Shift+clic añade a la selección")
	_h.click(_h.screen_of(second.get_center()), true)
	check(lab.selection.selected_ids() == [first.entity_id], "Shift+clic sobre una seleccionada la quita")

	_h.click(_h.screen_of(second.get_center()))
	check(lab.selection.selected_ids() == [second.entity_id], "clic sin Shift reemplaza la selección")

	_h.click(empty_spot)
	check(lab.selection.selected_ids().is_empty(), "clic en terreno vacío deselecciona")

	var back_row := lab.units.slice(0, 4)
	var front_row := lab.units.slice(4, 8)
	var rect := _rect_around(back_row)
	_h.drag(rect.position, rect.end)
	check(lab.selection.selected_ids() == _h.ids_of(back_row),
		"arrastre selecciona exactamente la primera fila (obtenido %s)" % [lab.selection.selected_ids()])

	rect = _rect_around(front_row)
	_h.drag(rect.position, rect.end)
	check(lab.selection.selected_ids() == _h.ids_of(front_row),
		"arrastre sin Shift reemplaza por la segunda fila (obtenido %s)" % [lab.selection.selected_ids()])

	rect = _rect_around(back_row)
	_h.drag(rect.position, rect.end, true)
	check(lab.selection.selected_ids().size() == 8, "Shift+arrastre añade la primera fila")

	_h.click(empty_spot, true)
	check(lab.selection.selected_ids().size() == 8, "Shift+clic en vacío conserva la selección")

	_h.key(KEY_ESCAPE)
	check(lab.selection.selected_ids().is_empty(), "Esc deselecciona")
	var any_ring := false
	for unit in lab.units:
		any_ring = any_ring or unit.is_selected()
	check(not any_ring, "no quedan anillos visibles tras deseleccionar")
	await tree.process_frame


func _check_restart() -> void:
	var old_lab := _h.lab
	await _h.close_lab()
	check(not is_instance_valid(old_lab), "el laboratorio se libera")

	var again := await _h.open()
	var soldiers := tree.root.find_children("A-SOL-*", "CharacterBody3D", true, false)
	check(soldiers.size() == EXPECTED_UNITS, "reabrir no duplica soldados (obtenido %d)" % soldiers.size())
	check(again.registry.count() == EXPECTED_UNITS and again.units[0].entity_id == "A-SOL-01",
		"la nueva sesión tiene su propio registro")
	await _h.dispose()
	check(not is_instance_valid(again) and tree.root.get_child_count() == 0, "no quedan nodos en el árbol")
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(orphans == 0, "no quedan nodos huérfanos (obtenido %d)" % orphans)


func _rect_around(units: Array[Soldier]) -> Rect2:
	var rect := Rect2(_h.screen_of(units[0].get_center()), Vector2.ZERO)
	for unit in units:
		rect = rect.expand(_h.screen_of(unit.get_center()))
	return rect.grow(RECT_MARGIN_PX)

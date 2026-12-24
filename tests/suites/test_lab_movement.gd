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

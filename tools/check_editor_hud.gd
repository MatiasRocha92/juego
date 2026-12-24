extends SceneTree

## JUG-150 (D344): recorrido de aceptación del HUD del creador y capturas.
## 1. Mapa viejo (`--old <id>`, por defecto captura_wb1): se carga desde el menú Escenario, se pone una
##    aparición con el atajo 5 y un clic, se deshace y rehace con los botones, se guarda como copia y se
##    comparan los datos con el original (solo deben cambiar nombre y apariciones).
## 2. Mapa nuevo (menú Escenario › Nuevo 128): casa con el botón de Edificios y un clic, guardar, volver a
##    cargar y comparar.
## 3. Capturas: vista general, inspector del edificio, capas con el Borrador y una capa bloqueada;
##    JUG-151: capas propias (grupo, capa, copia pegada) con el Cubo.
## 4. Probar → volver: la cámara, la herramienta y la página siguen igual.
## Las copias se borran al final (no quedan en la lista de mapas del usuario).
## Uso: Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- <carpeta> [--old <id>]

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const OLD_COPY: String = "hud_copia_mapa_viejo"
const NEW_COPY: String = "hud_mapa_nuevo"

var out := "logs/jug150"
var old_id := "captura_wb1"
var editor: MapEditor
var report: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--old" and i + 1 < args.size():
			old_id = args[i + 1]
		elif i == 0:
			out = args[i]
	DirAccess.make_dir_recursive_absolute(out)
	var size := root.get_visible_rect().size
	var tag := "%dx%d" % [size.x, size.y]
	report.append("Ventana %s" % tag)
	editor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	# Como al entrar desde el menú: «Probar» cambia de escena y tiene que liberar este editor.
	current_scene = editor
	await _frames(5)
	var hud := editor.hud
	# 1. Mapa viejo desde el menú.
	var original_path := MapData.path_for(old_id)
	var original := MapData.load_file(original_path)
	if original == null:
		report.append("No está el mapa viejo «%s»" % old_id)
	else:
		hud._refresh_load_menu()
		var index := -1
		for i in hud._load_menu.item_count:
			if hud._load_menu.get_item_text(i) == old_id:
				index = i
		hud._load_menu.id_pressed.emit(hud._load_menu.get_item_id(index))
		await _frames(5)
		var loaded := editor.map.map_id == old_id
		var spawns_before := editor.map.spawns.size()
		await _key(KEY_5)
		var by_key := editor.tool == MapEditor.Tool.SPAWN_A
		var free := _free_point()
		await _click(free)
		var placed := editor.map.spawns.size() == spawns_before + 1
		editor._undo_button.pressed.emit()
		var undone := editor.map.spawns.size() == spawns_before
		editor._redo_button.pressed.emit()
		var redone := editor.map.spawns.size() == spawns_before + 1
		editor._name_edit.text = OLD_COPY
		_press_button(hud.get_node("Root/TopBar"), "Guardar")
		var copy := MapData.load_file(MapData.path_for(OLD_COPY))
		var diff := _diff(original.to_dict(), copy.to_dict() if copy != null else {})
		report.append("Mapa viejo «%s» (formato %s): cargado desde el menú %s; atajo 5 %s; clic pone aparición %s; botón Deshacer %s, Rehacer %s; copia guardada %s; claves distintas: %s" % [
			old_id, (JSON.parse_string(FileAccess.get_file_as_string(original_path)) as Dictionary).get("schema_version", "?"), loaded, by_key, placed, undone, redone, copy != null, diff])
		await _frames(10)
		await _shot("%s_overview.png" % tag)
	# 2. Mapa nuevo desde el menú.
	var popup := hud._scenario_menu.get_popup()
	popup.id_pressed.emit(128)
	if hud._confirm.visible:
		hud._confirm.hide()
		hud._confirm_action.call()
	await _frames(5)
	var fresh := editor.map.size_m == 128 and editor.map.objects.is_empty()
	hud.open_page("buildings")
	(hud._building_buttons[MapObjectCatalog.HOUSE_ID] as Button).pressed.emit()
	await _click(_free_point())
	var house_made := editor.map.objects.size() == 1
	editor._name_edit.text = NEW_COPY
	_press_button(hud.get_node("Root/TopBar"), "Guardar")
	var reloaded := MapData.load_file(MapData.path_for(NEW_COPY))
	# Los dos lados pasados por JSON (el archivo escribe 1 como 1.0 y redondea los float).
	var new_diff := _diff(_json(editor.map.to_dict()), _json(reloaded.to_dict())) if reloaded != null else ["no se cargó"]
	report.append("Mapa nuevo: menú Nuevo 128 %s; casa con el botón y un clic %s; guardado y cargado igual %s %s" % [fresh, house_made, new_diff.is_empty(), new_diff])
	# 3. Inspector del edificio.
	if house_made:
		var house := editor.map.objects[0]
		await _key(KEY_9)
		editor.select_object_at(Vector3(house.x, 0, house.z))
		editor.camera.center_on(Vector3(house.x, 0, house.z))
		await _frames(10)
		await _shot("%s_building.png" % tag)
	# Capas con el Borrador: vegetación oculta y Poblado bloqueado.
	hud.open_page("eraser")
	editor.set_layer_hidden("grass", true)
	editor.set_layer_locked("poblado", true)
	await _frames(8)
	await _shot("%s_layers_eraser.png" % tag)
	editor.show_all_layers()
	editor.set_layer_locked("poblado", false)
	# JUG-151: capas propias (grupo, capa de destino, copia) y el cubo.
	var village := editor.add_layer("Pueblo norte", "", true)
	var north := editor.add_layer("Casas del norte", village)
	editor.choose_item_layer(north)
	editor.place_object(Vector3(-25, 0, -20), MapObjectCatalog.HOUSE_ID)
	editor.place_object(Vector3(-25, 0, -5), MapEditor.DEFAULT_OBJECT)
	editor.copy_layer(north)
	editor.paste_layer(north)
	hud.open_page("bucket")
	editor.fill_texture = TextureLibrary.ids("dirt")[0]
	editor.fill_rect(Vector3(-8, 0, -30), Vector3(8, 0, 30))
	hud._select_row(north)
	await _frames(8)
	await _shot("%s_layers_bucket.png" % tag)
	# JUG-152: regla con tres puntos (terminada) en la página Análisis.
	hud.open_page("analysis")
	editor.camera.center_on(Vector3(0, 0, 3))
	editor.camera.distance = 70.0
	for point: Vector3 in [Vector3(-20, 0, 15), Vector3(10, 0, 18), Vector3(18, 0, -12)]:
		editor.ruler.add_point(point)
	editor.ruler.finish()
	await _frames(8)
	await _shot("%s_ruler.png" % tag)
	report.append("Regla: %s" % hud._measure_info.text.replace("
", " | "))
	editor.ruler.clear()
	# JUG-153: caja de selección con el ratón (eventos reales) y grupo elegido.
	editor.choose_item_layer("")
	editor.camera.center_on(Vector3(0, 0, -20))
	editor.camera.distance = 45.0
	for point: Vector3 in [Vector3(-6, 0, -22), Vector3(-2, 0, -18), Vector3(3, 0, -23), Vector3(14, 0, -10)]:
		editor.place_object(point, MapEditor.DEFAULT_OBJECT)
	hud.open_page("select")
	await _frames(4)
	var cam := root.get_camera_3d()
	var corner_a := cam.unproject_position(Vector3(-9, 0, -26))
	var corner_b := cam.unproject_position(Vector3(6, 0, -15))
	await _drag(corner_a, corner_b, "%s_select_box.png" % tag)
	await _frames(4)
	await _shot("%s_group.png" % tag)
	report.append("Caja con el ratón: %d elegidos (esperados 3); %s" % [editor.selection_count(), hud._selection_title.text])
	editor.clear_selection()
	# JUG-154: fila de casas con «Repetir» y rejilla dibujada alrededor del ratón.
	editor.camera.center_on(Vector3(-20, 0, 30))
	editor.camera.distance = 75.0
	editor.set_snap(true, 2.0)
	var row_house := editor.place_object(Vector3(-44, 0, 34), MapObjectCatalog.HOUSE_ID)
	editor.select_ids([row_house.object_id])
	var row := editor.repeat_selection(4, 1, Vector2(16, 0), 0.0, true)
	await _frames(4)
	var middle := root.get_camera_3d().unproject_position(Vector3(-20, 0, 22))
	await _hover(middle, 6)
	await _shot("%s_repeat_grid.png" % tag)
	report.append("Repetir: %d copias de la casa; rejilla %s; ratón %s → %s" % [row.size(), editor._grid_overlay != null and editor._grid_overlay.visible, middle, root.get_mouse_position()])
	editor.set_snap(false)
	editor.clear_selection()
	# JUG-155: plantilla con vista previa y rejilla en los ejes de un objeto girado.
	var farm_house := editor.place_object(Vector3(-34, 0, -4), MapObjectCatalog.HOUSE_ID, 30.0)
	var farm_box := editor.place_object(Vector3(-24, 0, 2), MapEditor.DEFAULT_OBJECT, 30.0)
	editor.select_ids([farm_house.object_id, farm_box.object_id])
	editor.axes_from_selection()
	var template_id := editor.save_selection_as_template("Granja de captura")
	editor.choose_template(template_id)
	editor.set_snap(true, 2.0)
	editor.camera.center_on(Vector3(-10, 0, 0))
	editor.camera.distance = 70.0
	await _frames(4)
	var spot := root.get_camera_3d().unproject_position(Vector3(4, 0, 2))
	await _hover(spot, 8)
	await _shot("%s_template_ghost.png" % tag)
	report.append("Plantilla: «%s» con %d objetos; vista previa %s; ejes %s" % [template_id, MapTemplates.load_template(template_id).get("objects", []).size(),
		editor._template_ghost != null, hud._axes_label.text])
	editor.delete_template(template_id)
	# JUG-156: dispersar árboles arrastrando el pincel (eventos de ratón).
	editor.axes_from_map()
	editor.set_snap(false)
	editor.camera.center_on(Vector3(20, 0, 12))
	editor.camera.distance = 80.0
	editor.select_tool(MapEditor.Tool.SCATTER)
	editor.scatter_ids = ["tree", "crate"] as Array[String]
	editor.scatter_density = 3.0
	editor.radius = 10.0
	await _frames(4)
	var trees_before := editor.map.objects.size()
	var scatter_cam := root.get_camera_3d()
	await _drag(scatter_cam.unproject_position(Vector3(4, 0, 4)), scatter_cam.unproject_position(Vector3(30, 0, 16)), "%s_scatter_drag.png" % tag, 60)
	await _frames(6)
	await _shot("%s_scatter.png" % tag)
	report.append("Dispersar: %d objetos nuevos en un trazo; deshacer «%s»" % [editor.map.objects.size() - trees_before,
		editor.history.entries()[editor.history.done_count() - 1]["text"]])
	# JUG-157: loma y pozo, pintado automático del mapa entero.
	var auto_map := editor.map
	for iz in auto_map.side():
		for ix in auto_map.side():
			var p := auto_map.vertex_position(ix, iz)
			var hill := 9.0 * exp(-Vector2(p.x + 46, p.z + 6).length_squared() / (2.0 * 7.0 * 7.0))
			var pit := -3.0 * exp(-Vector2(p.x + 24, p.z + 20).length_squared() / (2.0 * 5.0 * 5.0))
			auto_map.set_height(ix, iz, auto_map.height_at_index(ix, iz) + hill + pit)
	editor.terrain.refresh(Rect2i(0, 0, auto_map.side(), auto_map.side()))
	editor._refresh_objects()
	editor.select_tool(MapEditor.Tool.AUTO_PAINT)
	# JUG-158: borde irregular en el pasto seco y una regla agregada de pasto alto en la ladera baja.
	editor.auto_rules[0]["rough"] = 1.5
	editor.add_auto_rule()
	var grass_rule := editor.auto_rules.size() - 1
	editor.auto_rules[grass_rule] = {"enabled": true, "texture": "", "mode": MapEditor.AutoMode.HEIGHT_ABOVE, "value": 1.0,
		"blend": 1.0, "rough": 1.0, "grass": 0.7}
	editor.hud.rebuild_auto_rules()
	var auto_changed := editor.auto_paint_map()
	editor.camera.center_on(Vector3(-36, 0, -6))
	editor.camera.distance = 70.0
	await _frames(8)
	await _shot("%s_auto_paint.png" % tag)
	var rules_box: Control = editor.hud._auto_rules_box
	var scroll := rules_box.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(editor.hud._auto_rows[editor.hud._auto_rows.size() - 1]["grass"])
	await _frames(4)
	await _shot("%s_auto_rules.png" % tag)
	# JUG-159: el recoloreo rápido deja en la malla exactamente los pesos del suelo.
	var check_chunk := editor.terrain.chunk_at(Vector3(-36, 0, -6))
	var chunk_colors: PackedColorArray = (check_chunk.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var check_grid := auto_map.grid_of(Vector3(-36, 0, -6))
	var chunk_pos := Vector2i(floori(check_grid.x) / MapTerrain.CHUNK_CELLS, floori(check_grid.y) / MapTerrain.CHUNK_CELLS) * MapTerrain.CHUNK_CELLS
	var mismatches := 0
	var chunk_cells := MapTerrain.CHUNK_CELLS
	for k in chunk_colors.size():
		var ix := chunk_pos.x + k % (chunk_cells + 1)
		var iz := chunk_pos.y + k / (chunk_cells + 1)
		if ix >= auto_map.side() or iz >= auto_map.side():
			continue
		var color := chunk_colors[k]
		var index := auto_map.index_of(ix, iz)
		if absi(roundi(color.r * 255.0) - auto_map.ground_weight(index, 0)) > 1 or absi(roundi(color.b * 255.0) - auto_map.ground_weight(index, 2)) > 1:
			mismatches += 1
	report.append("Recoloreo rápido: %d colores, %d distintos de los pesos (trozo en %s)" % [chunk_colors.size(), mismatches, chunk_pos])
	report.append("Pintado automático: %d vértices, capas %s; deshacer «%s»" % [auto_changed, auto_map.ground_layers,
		editor.history.entries()[editor.history.done_count() - 1]["text"]])
	# JUG-160 (C-7): línea de visión desde un punto entre la loma y las casas (con el ratón).
	editor.select_tool(MapEditor.Tool.VIEWSHED)
	editor.camera.center_on(Vector3(-22, 0, 4))
	editor.camera.distance = 110.0
	await _frames(6)
	var sight_cam := root.get_camera_3d()
	var sight_spot := sight_cam.unproject_position(Vector3(-22, 0, 4))
	await _hover(sight_spot, 3)
	var sight_press := InputEventMouseButton.new()
	sight_press.button_index = MOUSE_BUTTON_LEFT
	sight_press.pressed = true
	sight_press.position = sight_spot
	sight_press.global_position = sight_spot
	root.push_input(sight_press)
	var sight_release := sight_press.duplicate() as InputEventMouseButton
	sight_release.pressed = false
	root.push_input(sight_release)
	await _frames(10)
	await _shot("%s_viewshed.png" % tag)
	report.append("Visión: activa %s, ve %d %% (%d casillas); %s" % [editor.viewshed.is_active(), roundi(editor.viewshed.visible_fraction() * 100.0),
		editor.viewshed.seen_count + editor.viewshed.hidden_count, editor.hud._viewshed_info.text])
	editor.clear_viewshed()
	# JUG-161 (C-8): vista previa de un terraplén girado y una meseta puesta con clic.
	editor.select_tool(MapEditor.Tool.STAMP)
	editor.set_snap(false)
	editor.camera.center_on(Vector3(6, 0, -24))
	editor.camera.distance = 40.0
	editor.camera.rotate_yaw(-35.0)
	editor.stamp_shape = TerrainStamp.Shape.PLATEAU
	editor.stamp_size = Vector2(26, 18)
	editor.stamp_height = 3.0
	editor.stamp_soft = 0.45
	editor.place_yaw = 0.0
	editor.place_stamp(Vector3(-6, 0, -30))
	editor.stamp_shape = TerrainStamp.Shape.EMBANKMENT
	editor.stamp_size = Vector2(5, 44)
	editor.stamp_height = 2.0
	editor.place_yaw = 60.0
	await _frames(4)
	var stamp_cam := root.get_camera_3d()
	var stamp_spot := stamp_cam.unproject_position(Vector3(18, 0, -30))
	await _hover(stamp_spot, 6)
	await _shot("%s_stamp_preview.png" % tag)
	var stamp_press := InputEventMouseButton.new()
	stamp_press.button_index = MOUSE_BUTTON_LEFT
	stamp_press.pressed = true
	stamp_press.position = stamp_spot
	stamp_press.global_position = stamp_spot
	root.push_input(stamp_press)
	var stamp_release := stamp_press.duplicate() as InputEventMouseButton
	stamp_release.pressed = false
	root.push_input(stamp_release)
	await _frames(6)
	await _hover(stamp_cam.unproject_position(Vector3(40, 0, -10)), 3)
	editor.select_tool(MapEditor.Tool.RAISE)
	await _frames(3)
	await _shot("%s_stamp.png" % tag)
	report.append("Sellos: último paso «%s»; alto en la meseta %.2f m, en el terraplén %.2f m" % [
		editor.history.entries()[editor.history.done_count() - 1]["text"], editor.map.height_at(Vector3(-6, 0, -30)), editor.map.height_at(Vector3(18, 0, -30))])
	editor.place_yaw = 0.0
	editor.camera.rotate_yaw(35.0)
	# JUG-162: camino en terraplén trazado con el ratón (vista previa), nodo subido con RePág y unión en T.
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.camera.center_on(Vector3(-22, 0, 44))
	editor.camera.distance = 60.0
	editor.road_elevation = 2.5
	await _frames(4)
	var road_cam := root.get_camera_3d()
	for road_spot: Vector3 in [Vector3(-46, 0, 40), Vector3(-24, 0, 46)]:
		await _click_button(road_cam.unproject_position(road_spot), MOUSE_BUTTON_LEFT)
	await _hover(road_cam.unproject_position(Vector3(-4, 0, 40)), 6)
	await _shot("%s_road_preview.png" % tag)
	await _click_button(road_cam.unproject_position(Vector3(-4, 0, 40)), MOUSE_BUTTON_RIGHT)
	var raised := editor.map.find_road(editor.chosen_road_id)
	# Clic en el nodo del medio y RePág ×2 (+1 m).
	await _click_button(road_cam.unproject_position(editor.map.on_ground(Vector3(-24, 0, 46))), MOUSE_BUTTON_LEFT)
	for k in 2:
		var page := InputEventKey.new()
		page.keycode = KEY_PAGEUP
		page.pressed = true
		root.push_input(page)
		var page_up := page.duplicate() as InputEventKey
		page_up.pressed = false
		root.push_input(page_up)
		await _frames(2)
	await _frames(4)
	# Unión en T: otro camino que empieza sobre el primero.
	editor.road_elevation = 0.0
	for tee_spot: Vector3 in [Vector3(-36, 0, 44.5), Vector3(-40, 0, 62)]:
		await _click_button(road_cam.unproject_position(editor.map.on_ground(tee_spot)), MOUSE_BUTTON_LEFT)
	await _click_button(road_cam.unproject_position(editor.map.on_ground(Vector3(-40, 0, 62))), MOUSE_BUTTON_RIGHT)
	await _frames(6)
	editor.camera.center_on(Vector3(-30, 0, 48))
	editor.camera.distance = 34.0
	await _frames(6)
	await _shot("%s_road_joins.png" % tag)
	report.append("Terraplén: %s nodos %s, corona en el medio %.2f m (original %.2f); uniones %d (parches %d); historial «%s»" % [
		raised.road_id if raised != null else "?", raised.elevations if raised != null else PackedFloat32Array(),
		editor.map.height_at(Vector3(-24, 0, 46)), Earthwork.base_height(editor.map, editor.map.earth_base, Vector2(-24, 46)),
		editor.roads.joins.size(), editor.roads.join_meshes().size(), editor.history.entries()[editor.history.done_count() - 1]["text"]])
	# JUG-164 (C-9): parcela con la tecla J y un clic.
	var key_j := InputEventKey.new()
	key_j.keycode = KEY_J
	key_j.pressed = true
	root.push_input(key_j)
	var key_j_up := key_j.duplicate() as InputEventKey
	key_j_up.pressed = false
	root.push_input(key_j_up)
	await _frames(3)
	editor.place_yaw = 0.0
	editor.camera.center_on(Vector3(30, 0, 8))
	editor.camera.distance = 75.0
	await _frames(6)
	var plot_cam := root.get_camera_3d()
	await _hover(plot_cam.unproject_position(editor.map.on_ground(Vector3(30, 0, 8))), 6)
	await _shot("%s_plot_preview.png" % tag)
	var plot_before := editor.map.objects.size()
	await _click_button(plot_cam.unproject_position(editor.map.on_ground(Vector3(30, 0, 8))), MOUSE_BUTTON_LEFT)
	await _hover(plot_cam.unproject_position(editor.map.on_ground(Vector3(60, 0, 40))), 4)
	await _frames(6)
	await _shot("%s_plot.png" % tag)
	report.append("Parcela: herramienta %s, %d piezas nuevas, historial «%s»" % [MapEditor.TOOL_NAMES[editor.tool],
		editor.map.objects.size() - plot_before, editor.history.entries()[editor.history.done_count() - 1]["text"]])
	# JUG-165: calle con casas arrastrada (a los dos lados, con camino de tierra).
	editor.plot_street = true
	editor.plot_width = 18.0
	editor.plot_depth = 24.0
	editor.camera.center_on(Vector3(-20, 0, -28))
	editor.camera.distance = 115.0
	await _frames(6)
	var street_cam := root.get_camera_3d()
	var street_roads := editor.map.roads.size()
	var street_objects := editor.map.objects.size()
	await _drag(street_cam.unproject_position(editor.map.on_ground(Vector3(-58, 0, -28))),
		street_cam.unproject_position(editor.map.on_ground(Vector3(20, 0, -28))), "%s_street_drag.png" % tag)
	await _hover(street_cam.unproject_position(editor.map.on_ground(Vector3(40, 0, 50))), 4)
	await _frames(6)
	await _shot("%s_street.png" % tag)
	report.append("Calle: caminos +%d, %d piezas nuevas, historial «%s», barra «%s»" % [editor.map.roads.size() - street_roads,
		editor.map.objects.size() - street_objects, editor.history.entries()[editor.history.done_count() - 1]["text"], editor._status.text])
	# Se deshace: el recorrido pone después las apariciones en (−40, −40), que caería en la calle.
	editor.undo()
	report.append("Calle deshecha: caminos %d, piezas %d" % [editor.map.roads.size() - street_roads, editor.map.objects.size() - street_objects])
	editor.plot_street = false
	editor.plot_width = 24.0
	editor.plot_depth = 42.0
	# JUG-166 (C-10): mapa de cobertura con la tecla Y y un clic en la parcela.
	var key_y := InputEventKey.new()
	key_y.keycode = KEY_Y
	key_y.pressed = true
	root.push_input(key_y)
	var key_y_up := key_y.duplicate() as InputEventKey
	key_y_up.pressed = false
	root.push_input(key_y_up)
	await _frames(3)
	editor.camera.center_on(Vector3(30, 0, 8))
	editor.camera.distance = 80.0
	await _frames(6)
	var cover_cam := root.get_camera_3d()
	await _click_button(cover_cam.unproject_position(editor.map.on_ground(Vector3(30, 0, 8))), MOUSE_BUTTON_LEFT)
	await _frames(6)
	await _hover(cover_cam.unproject_position(editor.map.on_ground(Vector3(24, 0, 5))), 4)
	await _shot("%s_cover.png" % tag)
	report.append("Cobertura: herramienta %s, %d casillas, barra «%s», puntero «%s»" % [MapEditor.TOOL_NAMES[editor.tool],
		editor.cover_map.total_cells(), editor._status.text, editor.hud._cover_hover.text if editor.hud._cover_hover != null else ""])
	editor.clear_cover()
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.axes_from_map()
	editor.set_snap(false)
	editor.select_tool(MapEditor.Tool.SELECT)
	editor.clear_selection()
	report.append("Capas propias: %d capas, pegada con %d cosas; cubo en rectángulo" % [editor.map.layers.size(), editor.layer_count(editor.map.layers[editor.map.layers.size() - 1].layer_id)])
	# 4. Probar y volver.
	editor.place_spawn("A", Vector3(-40, 0, -40))
	editor.place_spawn("B", Vector3(40, 0, 40))
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.camera.position = Vector3(12, 0, -9)
	editor.camera.distance = 38.0
	var steps_before_play := editor.history.done_count()
	var problems := editor.play()
	report.append("Probar: problemas %s" % [problems])
	if problems.is_empty():
		await _frames(90)
		var lab := current_scene as MapLab
		report.append("Partida abierta: %s" % (lab != null))
		if lab != null:
			lab.back_to_editor()
			await _frames(30)
			var back := current_scene as MapEditor
			var ok := back != null and back.map.map_id == NEW_COPY and back.tool == MapEditor.Tool.ROAD_LINE \
				and back.camera.position.is_equal_approx(Vector3(12, 0, -9)) and is_equal_approx(back.camera.distance, 38.0) \
				and back.hud.page == "roads"
			report.append("Vuelta al creador: mapa, herramienta, cámara y página iguales %s; historial %d → %d pasos, sin guardar %s" % [ok,
				steps_before_play, back.history.done_count() if back != null else -1, back.is_dirty() if back != null else true])
			if back != null:
				editor = back
				await _frames(60)
				await _shot("%s_back_from_play.png" % tag)
	for id in [OLD_COPY, NEW_COPY]:
		DirAccess.remove_absolute(MapData.path_for(id))
	for line in report:
		print("[HUD] " + line)
	quit()


func _free_point() -> Vector2:
	var size := root.get_visible_rect().size
	return Vector2(lerpf(MapEditorHud.LEFT_W, size.x - MapEditorHud.RIGHT_W, 0.5), size.y * 0.5)


func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event)
	await process_frame


func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion)
	await physics_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)
		await physics_frame


## Deja el puntero en `at` durante `frames` cuadros (el editor lee la posición del puntero; mover el
## puntero del sistema una sola vez no siempre llega a tiempo).
## JUG-162: clic (apretar y soltar) con el botón `button`, con el puntero puesto en `at`.
func _click_button(at: Vector2, button: MouseButton) -> void:
	root.warp_mouse(at)
	await _frames(2)
	var press := InputEventMouseButton.new()
	press.button_index = button
	press.pressed = true
	press.position = at
	press.global_position = at
	root.push_input(press)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release)
	await _frames(3)


func _hover(at: Vector2, frames: int) -> void:
	for i in frames:
		Input.warp_mouse(at)
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		root.push_input(motion)
		await process_frame


## Arrastre con el botón izquierdo de `from` a `to`; captura `shot` antes de soltar.
func _drag(from: Vector2, to: Vector2, shot: String, steps: int = 8) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = from
	motion.global_position = from
	Input.warp_mouse(from)
	root.push_input(motion)
	await physics_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = from
	press.global_position = from
	root.push_input(press)
	await physics_frame
	for k in range(1, steps + 1):
		var step := InputEventMouseMotion.new()
		step.position = from.lerp(to, float(k) / steps)
		step.global_position = step.position
		step.button_mask = MOUSE_BUTTON_MASK_LEFT
		# El pincel lee la posición del puntero (no la del evento): se mueve también.
		Input.warp_mouse(step.position)
		root.push_input(step)
		await physics_frame
	await _frames(3)
	await _shot(shot)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = to
	release.global_position = to
	root.push_input(release)
	await physics_frame


func _press_button(parent: Node, text: String) -> void:
	for node in parent.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			(node as Button).pressed.emit()
			return


## Claves de primer nivel distintas (y cuántas apariciones / objetos hay en cada uno).
func _diff(a: Dictionary, b: Dictionary) -> Array[String]:
	var keys: Array[String] = []
	var seen: Dictionary = {}
	for key: Variant in a.keys() + b.keys():
		var name := str(key)
		if seen.has(name) or a.get(key) == b.get(key):
			continue
		seen[name] = true
		var detail := name
		if a.get(key) is Array and b.get(key) is Array:
			var left: Array = a[key]
			var right: Array = b[key]
			detail = "%s (%d → %d)" % [name, left.size(), right.size()]
			# Qué campos cambian dentro de los elementos (diccionarios), con un ejemplo.
			var fields: Dictionary = {}
			for i in mini(left.size(), right.size()):
				if left[i] is Dictionary and right[i] is Dictionary and left[i] != right[i]:
					for field: Variant in (left[i] as Dictionary).keys() + (right[i] as Dictionary).keys():
						if (left[i] as Dictionary).get(field) != (right[i] as Dictionary).get(field) and not fields.has(field):
							fields[field] = "%s → %s" % [str((left[i] as Dictionary).get(field)).left(60), str((right[i] as Dictionary).get(field)).left(60)]
			if not fields.is_empty():
				detail += " campos %s" % fields
		elif a.get(key) is PackedFloat32Array or a.get(key) is PackedByteArray or a.get(key) is Array:
			detail = "%s (contenido)" % name
		else:
			detail = "%s (%s → %s)" % [name, str(a.get(key)).left(40), str(b.get(key)).left(40)]
		keys.append(detail)
	return keys


func _json(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data)) as Dictionary


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join(file))
	report.append("Captura %s" % file)

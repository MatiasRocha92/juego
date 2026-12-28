extends TestSuite

## JUG-297: HUD BMIS (etapa 1). Se arma solo en la partida, con el ratón sobre la consola sin tocar el campo;
## el mapa del monitor convierte bien píxeles y metros con y sin aumento; el módulo central dice lo que hay
## elegido; las teclas de la matriz mandan por los mismos caminos que el teclado; F1–F5 quedan libres; Esc suelta
## la selección y, sin nada elegido, abre el menú en pausa; la letra se puede cambiar.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")

var _h: LabHarness
var _lab: MapLab
var _hud: BmisHud


func run() -> void:
	var map := MapData.create(128, "bmis_prueba")
	map.display_name = "Prueba"
	map.add_road("dirt", 4.0, PackedVector2Array([Vector2(-60, 20), Vector2(60, 24)]))
	map.add_spawn("A", Vector3(0, 0, 0), 0.0, 3)
	map.add_spawn("B", Vector3(40, 0, -55), 180.0, 1)
	MapLab.pending_map = map
	_h = LabHarness.new(tree, PLAY_SCENE)
	_lab = await _h.open() as MapLab
	_lab.perception.set_physics_process(false)
	_hud = _lab.bmis
	await _frames(3)
	_check_layout()
	_check_top_bar()
	await _check_map()
	await _check_soldiers()
	await _check_vehicle()
	await _check_dock_blocks_clicks()
	await _check_keys_and_menu()
	_check_font()
	await _h.close_lab()
	await _h.dispose()
	check(not tree.paused, "cerrar la partida no deja el juego en pausa")


func _check_layout() -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(LabHarness.VIEWPORT_SIZE))
	check(_hud != null and _hud.is_visible_in_tree(), "la partida arma el HUD BMIS")
	for part: Control in [_hud.monitor, _hud.unit_panel, _hud.matrix]:
		check(screen.grow(1.0).encloses(part.get_global_rect()), "%s entra en la pantalla (%s)" % [part.name, part.get_global_rect()])
	check(not _hud.monitor.get_global_rect().intersects(_hud.unit_panel.get_global_rect())
		and not _hud.unit_panel.get_global_rect().intersects(_hud.matrix.get_global_rect()), "los tres módulos no se pisan")
	check(not _lab.minimap.visible and not _lab.squad_panel.visible and not (_lab.hud.get_node("Panel") as Control).visible,
		"lo del HUD anterior queda escondido")
	check(_hud.monitor.keys["Map"].lit and _hud.monitor.keys["Gunner"].disabled and _hud.monitor.keys["Drone"].disabled,
		"monitor: MAPA encendida; ARTILLERO y DRONE sin señal, apagadas")
	check(not _hud.state.select_source(BmisState.Source.DRONE) and _hud.state.source == BmisState.Source.MAP, "no se puede elegir una señal que no existe")
	check(BmisActionMatrix.PAGES.values().all(func(page: Array) -> bool: return page.size() == 12) and _visible_keys() == 12,
		"cada página de la matriz tiene 12 lugares y se ve una sola")
	var without_icon := PackedStringArray()
	for id in _hud.matrix.keys:
		if _hud.matrix.keys[id].icon == null and not id.ends_with("_back"):
			without_icon.append(id)
	check(without_icon.is_empty(), "todas las teclas tienen icono (%s)" % without_icon)


func _check_top_bar() -> void:
	check(BmisTopBar.clock_text(0) == "09:40:00" and BmisTopBar.clock_text(60 * 61) == "09:41:01", "reloj táctico por ticks de simulación")
	check(is_equal_approx(BmisTopBar.heading_of(0.0), 0.0) and is_equal_approx(BmisTopBar.heading_of(-PI * 0.5), 90.0), "rumbo: 0 al norte, 90 al este")
	var north := BmisTopBar.gps_text(Vector3(0, 0, -1000))
	check(BmisTopBar.gps_text(Vector3.ZERO) == "48°35'24.0\"N 38°00'00.0\"E" and north.begins_with("48°35'56.3\"N"), "coordenadas: 1 km al norte son 32,3″ (%s)" % north)


func _check_map() -> void:
	var map := _hud.monitor.map
	var origin := Vector3(12, 0, -7)
	check(map.map_to_world(map.world_to_map(origin)).distance_to(origin) < 0.01, "mapa entero: píxel y metro van y vuelven")
	check(map.view_rect().encloses(_lab.map_rect()), "con 1x se ve el mapa entero")
	_lab.tactical_camera.center_on(Vector3(30, 0, 30))
	_press(_hud.monitor.keys["Zoom"])
	await _frames(2)
	check(is_equal_approx(_hud.state.map_zoom(), 2.0) and map.view_rect().has_point(Vector2(30, 30)) and map.view_rect().size.y < 70.0,
		"ZOOM: 2x alrededor de la cámara (%s)" % map.view_rect())
	check(map.map_to_world(map.world_to_map(origin)).distance_to(origin) < 0.01, "con aumento: píxel y metro van y vuelven")
	await _click(map.get_global_rect().position + map.world_to_map(Vector3(20, 0, 25)))
	var pivot := _lab.tactical_camera.position
	check(Vector2(pivot.x, pivot.z).distance_to(Vector2(20, 25)) < 0.5, "clic en el mapa: la cámara va ahí (%s)" % pivot)
	_press(_hud.monitor.keys["Back"])
	check(is_equal_approx(_hud.state.map_zoom(), 1.0), "RETORNO: vuelve al mapa entero")
	check(_lab.tactical_camera.camera.unproject_position(pivot).y < LabHarness.VIEWPORT_SIZE.y * 0.42, "el centro de la cámara queda por encima de la consola")


func _check_soldiers() -> void:
	var panel := _hud.unit_panel
	check(panel.readout.members.is_empty() and _hud.matrix.keys["hold_fire"].disabled, "sin selección: módulo vacío y teclas apagadas")
	_lab.selection.select_squad(_lab.squads.squad_of(_lab.player_units[0].entity_id), false)
	await _frames(2)
	check(panel.readout.members.size() == 3 and is_equal_approx(panel.readout.integrity, 1.0) and panel.readout.title.contains("3 SOLDADOS"),
		"escuadrón elegido: %s, %d renglones" % [panel.readout.title, panel.readout.members.size()])
	# JUG-305: del escuadrón se ve un solo nombre, el del líder; con un soldado solo, el suyo.
	var leader := _lab.squads.leader_of(_lab.squads.squad_of(_lab.player_units[0].entity_id))
	var rows := panel.readout.members.map(func(row: Array) -> String: return str(row[0]) + ("" if row[4] else str(row[5])))
	var named := _lab.player_units.any(func(unit: Soldier) -> bool: return rows.any(func(row: String) -> bool: return row.contains(unit.identity.last_name)))
	check(" ".join(panel.readout.name_lines) == leader.identity.full_name() and not named, "en la ficha, solo el nombre del líder: %s %s" % [leader.identity.full_name(), rows])
	var other: Soldier = _lab.player_units.filter(func(unit: Soldier) -> bool: return unit != leader)[0]
	var alone := UnitReadout._of_soldiers([other] as Array[Soldier], _lab.cover, _lab.squads)
	check(" ".join(alone.name_lines) == other.identity.full_name() and alone.name_label == "SOLDADO", "un soldado elegido solo: el suyo (%s)" % other.identity.full_name())
	_press(_hud.matrix.keys["hold_fire"])
	await _frames(2)
	check(_lab.player_units[0].fire_stance == Soldier.FireStance.HOLD_FIRE and _hud.matrix.keys["hold_fire"].lit and not _hud.matrix.keys["fire_at_will"].lit,
		"NO DISPARAR: alto el fuego y tecla encendida")
	_h.key(KEY_H)
	await _frames(20)
	check(_hud.matrix.keys["fire_at_will"].lit and not _hud.matrix.keys["hold_fire"].lit, "la tecla H y la matriz muestran lo mismo")
	check(_hud.matrix.keys.values().all(func(key: BmisKey) -> bool: return not key.tooltip_text.contains(BmisActionMatrix.NOT_YET)), "no queda ninguna tecla sin conectar")


func _check_vehicle() -> void:
	var v := _lab.vehicle_force.vehicles[0]
	_lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])
	await _frames(2)
	var panel := _hud.unit_panel
	check(panel.readout.vehicle == v and panel.wireframe.visible and panel.readout.status == "OPERATIVO", "vehículo elegido: su dibujo y «OPERATIVO»")
	check(is_equal_approx(panel.readout.integrity, 1.0), "sano: integridad 100 %%")
	v.damage_model._damage_component_raw("transmission", 9999.0)
	panel.refresh()
	check(panel.readout.integrity < 0.95 and panel.readout.status != "OPERATIVO", "con la transmisión rota baja (%.0f %%, %s)" % [panel.readout.integrity * 100.0, panel.readout.status])
	var matrix := _hud.matrix
	var keys := matrix.keys
	check(matrix.page == BmisActionMatrix.VEHICLE and _visible_keys() == 12 and not keys["hold_fire"].visible, "con un vehículo, la matriz muestra sus órdenes")
	check(_loose_buttons().is_empty(), "no quedan botones sueltos fuera de la consola (%s)" % [_loose_buttons()])
	check(not keys["missile"].disabled and keys["missile"].label.contains("TOW") and not keys["weapon"].disabled and keys["weapon"].label.contains("EXPLOSIVA"),
		"MISIL TOW lista; ARMA dice la munición puesta (%s)" % keys["weapon"].label.replace("\n", " "))
	keys["weapon"].pressed.emit()
	await _frames(2)
	check(keys["weapon"].label.contains("PERFORANTE"), "ARMA pasa a la siguiente munición")
	check(keys["door"].label.contains("HUMO") and keys["medevac"].disabled and keys["medevac"].tooltip_text.contains("no hay heridos"),
		"sin puertas laterales, humo de motor; EVACUACIÓN MÉDICA apagada: no hay heridos")
	var before := v.smoke_launcher.salvos_fired
	_press(keys["smoke_salvo"])
	await _frames(3)
	check(v.smoke_launcher.salvos_fired == before + 1, "GRANADAS DE HUMO dispara la salva")
	_press(keys["ramp"])
	await _frames(20)
	check(not v.ramp.is_closed() and keys["ramp"].lit and keys["ramp"].label.begins_with("SUBIR"), "RAMPA la baja, queda encendida y pasa a SUBIR")
	_press(keys["ramp"])
	_press(keys["missile"])
	await _frames(12)
	check(_lab.vehicle_force.missile_aiming and keys["missile"].lit and keys["missile"].label.contains("BLANCO"), "MISIL queda encendida y pide marcar el blanco")
	_press(keys["missile"])
	_press(keys["door"])
	await _frames(12)
	check(v.smoke_launcher.engine_smoke_on and keys["door"].lit, "HUMO DE MOTOR prende y se ve encendida")
	_press(keys["door"])
	_press(keys["bail_out"])
	await _frames(12)
	check(v.crew.is_evacuating() and keys["bail_out"].label.contains("CANCELAR"), "ABANDONAR empieza y la tecla pasa a cancelar")
	_press(keys["bail_out"])
	check(not v.crew.is_evacuating(), "y lo cancela")
	# Con puertas y sin evacuación médica (BTR), las teclas que cambian.
	var btr := _lab.vehicle_force.spawn(load("res://content/definitions/vehicles/btr_82a.tres"), Vector3(-40, 0, 40), 0.0, "A-VEH-9", "A")
	_lab.selection._apply([] as Array[Soldier], [btr] as Array[TrackedVehicle])
	await _frames(12)
	check(keys["door"].label.begins_with("PUERTA") and keys["ramp"].label.contains("PUERTAS") and keys["repair"].label.contains("RUEDAS")
		and keys["medevac"].label.contains("HUMO") and keys["missile"].disabled, "BTR: puertas, ruedas, humo de motor y sin misil")
	var gun_label := keys["weapon"].label
	_press(keys["weapon"])
	check(keys["weapon"].label != gun_label, "ARMA pasa a la siguiente (%s → %s)" % [gun_label.replace("\n", " "), keys["weapon"].label.replace("\n", " ")])
	# Mixta: las órdenes de infantería y una tecla para pasar al vehículo.
	_lab.selection._apply([_lab.player_units[0]] as Array[Soldier], [v] as Array[TrackedVehicle])
	await _frames(12)
	check(matrix.page == BmisActionMatrix.INFANTRY and keys["squads"].label.contains("VEH"), "selección mixta: infantería, con paso al vehículo")
	_press(keys["squads"])
	check(matrix.page == BmisActionMatrix.VEHICLE, "la tecla pasa a las órdenes del vehículo")
	_press(keys["vehicle_back"])
	check(matrix.page == BmisActionMatrix.INFANTRY and _lab.selection.selected_vehicles().size() == 1, "< BACK vuelve a la infantería sin soltar nada")
	_lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])
	_press(keys["vehicle_back"])
	await _frames(2)
	check(_lab.selection.selected_vehicles().is_empty() and matrix.page == BmisActionMatrix.INFANTRY, "con solo el vehículo, < BACK lo suelta")
	_press(keys["squads"])
	await _frames(12)
	check(matrix.page == BmisActionMatrix.SQUADS and not keys["squads_list"].disabled, "ESCUADRONES abre su página")
	_press(keys["squads_list"])
	await _frames(2)
	check(_lab.squad_panel.visible and keys["squads_list"].lit, "LISTA abre la lista")
	_press(keys["squads_list"])
	check(not _lab.squad_panel.visible, "y la cierra")
	_press(keys["squads_back"])
	_lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])
	await _frames(2)


func _check_dock_blocks_clicks() -> void:
	# Un clic en la chapa de la consola no llega al campo (soltaría la selección).
	var picked := _lab.selection.selected_vehicles().size()
	await _click(_hud.dock.get_global_rect().end - Vector2(6, 6))
	await _frames(3)
	check(picked == 1 and _lab.selection.selected_vehicles().size() == 1, "un clic en la consola no toca la selección")


func _check_keys_and_menu() -> void:
	var menu := _lab.game_menu
	for key: Key in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5]:
		_h.key(key)
	await _frames(2)
	check(is_instance_valid(_lab) and not _lab.sight_debug.show_all and not _lab.cover_debug.visible and _lab.target_picker.is_armed("support_smoke_screen"),
		"F1–F5 son del comandante: la última deja lista la cortina de humo")
	_h.key(KEY_ESCAPE)
	check(_lab.target_picker.request == null and not _lab.selection.selected_vehicles().is_empty(), "Esc la cancela sin soltar la selección")
	_h.key(KEY_F11, true)
	check(_lab.cover_debug.visible and not _lab.threat_map_view.visible, "Mayús + F11: coberturas, sin tocar la vista de F11")
	_h.key(KEY_F11, true)
	_h.key(KEY_ESCAPE)
	await _frames(2)
	check(_lab.selection.selected_vehicles().is_empty() and not menu.visible, "Esc con algo elegido: lo suelta")
	_h.key(KEY_ESCAPE)
	check(menu.visible and tree.paused, "Esc sin nada elegido: menú y pausa")
	var view := menu.find_child("CoverView", true, false) as CheckButton
	view.button_pressed = true
	check(_lab.cover_debug.visible, "las ayudas se prenden desde el menú")
	view.button_pressed = false
	_h.key(KEY_ESCAPE)
	check(not menu.visible and not tree.paused, "Esc otra vez: sigue el juego")
	_press(_hud.monitor.keys["Menu"])
	check(menu.visible, "MENU del monitor abre el mismo menú")
	menu.close()
	_hud.tools_button.button_pressed = true
	check(HudSettings.shared().show_tools and (_lab.get_node("FieldToolsLayer/FieldTools") as Control).visible, "PRUEBAS muestra el panel de pruebas")
	_hud.tools_button.button_pressed = false
	check(not (_lab.get_node("FieldToolsLayer/FieldTools") as Control).visible, "y lo esconde")


func _check_font() -> void:
	var settings := HudSettings.shared()
	var choices := HudSettings.font_choices()
	check(choices.has("jetbrains_mono") and choices.has(HudSettings.SYSTEM_FONT), "letras disponibles: %s" % [choices.values()])
	var mono := BmisTheme.font()
	check(is_equal_approx(mono.get_string_size("iiii").x, mono.get_string_size("WWWW").x), "JetBrains Mono: todas las letras del mismo ancho")
	check(mono.has_char("Б".unicode_at(0)) and mono.has_char("Ф".unicode_at(0)) and mono.has_char("ñ".unicode_at(0)), "tiene cirílico y eñe")
	settings.set_font(HudSettings.SYSTEM_FONT)
	check(BmisTheme.font() != mono and _hud.theme.default_font == BmisTheme.font(), "cambiar la letra cambia todo el HUD")
	settings.set_font(HudSettings.DEFAULT_FONT)
	check(BmisTheme.font() == mono or BmisTheme.font().get_font_name() == mono.get_font_name(), "y se puede volver")


func _visible_keys() -> int:
	return _hud.matrix.keys.values().filter(func(key: BmisKey) -> bool: return key.visible).size()


## Botones a la vista que no están en la consola ni son los del panel de pruebas o su botón.
func _loose_buttons() -> PackedStringArray:
	var out := PackedStringArray()
	for node in _lab.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not _hud.dock.is_ancestor_of(button) and button != _hud.tools_button \
				and not _hud.commander.is_ancestor_of(button):
			out.append(str(button.get_path()).right(60))
	return out


func _press(key: BaseButton) -> void:
	key.pressed.emit()


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		_h.viewport.push_input(event)
		await tree.process_frame


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

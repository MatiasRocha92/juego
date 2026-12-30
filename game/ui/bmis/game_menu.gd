class_name GameMenu
extends CanvasLayer

## JUG-297: menú de Esc. Pausa el juego mientras está abierto. A la izquierda, seguir, reiniciar y salir; a la
## derecha, las teclas, las vistas de ayuda y la interfaz (tipo de letra, panel de pruebas, datos completos).
## Lo pone `Lab` (partidas y laboratorios de soldados); cada uno agrega sus botones con `add_action`.

const BOOT_PATH: String = "res://game/boot/boot.tscn"
const PANEL_SIZE: Vector2 = Vector2(900, 560)

## Vista de ayuda: [nombre, texto, leer (→ bool), poner (bool)].
var _views: Array[Array] = []
var _root := Control.new()
var _actions := VBoxContainer.new()
var _view_box := VBoxContainer.new()
var _font_option := OptionButton.new()
var _tools_check := CheckButton.new()
var _data_check := CheckButton.new()
var _glitch_check := CheckButton.new()
var _gore_check := CheckButton.new()
var _perf_check := CheckButton.new()
var _size_slider := HSlider.new()
var _size_value := Label.new()
var _font_ids: Array[String] = []
var _was_paused: bool = false


func _init() -> void:
	name = "GameMenu"
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = PANEL_SIZE
	var style := BmisTheme.plate(16)
	style.bg_color = Color(0.07, 0.078, 0.066, 0.97)
	style.border_color = Color(BmisTheme.AMBER_DIM, 0.7)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	panel.add_child(columns)
	_actions.name = "Actions"
	_actions.custom_minimum_size.x = 210
	_actions.add_theme_constant_override("separation", 8)
	columns.add_child(_actions)
	var title := Label.new()
	title.text = "MENÚ"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", BmisTheme.AMBER)
	_actions.add_child(title)
	add_action("Continue", "Continuar (Esc)", close)
	add_action("Restart", "Reiniciar", restart)
	add_action("MainMenu", "Salir al menú principal", func() -> void: leave_to(BOOT_PATH))
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(tabs)
	tabs.add_child(_build_keys())
	tabs.add_child(_build_views())
	tabs.add_child(_build_interface())
	_apply_font()
	HudSettings.shared().changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	if visible and not _was_paused:
		get_tree().paused = false


## Botón nuevo en la columna de la izquierda.
func add_action(id: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 36
	button.pressed.connect(action)
	_actions.add_child(button)
	return button


## Vista de ayuda que se prende y se apaga desde el menú; `read` dice si está puesta.
func add_view(id: String, text: String, read: Callable, write: Callable) -> void:
	var check := CheckButton.new()
	check.name = id
	check.text = text
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(func(on: bool) -> void: write.call(on))
	_view_box.add_child(check)
	_views.append([check, read])


func open() -> void:
	if visible:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	for view in _views:
		(view[0] as CheckButton).set_pressed_no_signal(bool((view[1] as Callable).call()))
	_sync_interface()
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = _was_paused


func restart() -> void:
	close()
	get_tree().reload_current_scene()


func leave_to(scene_path: String) -> void:
	close()
	get_tree().change_scene_to_file(scene_path)


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode == KEY_ESCAPE:
		close()
	# Con el menú abierto las teclas no llegan al juego.
	get_viewport().set_input_as_handled()


func _build_keys() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Teclas"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for section in KeyHelp.SECTIONS:
		var head := Label.new()
		head.text = String(section[0]).to_upper()
		head.add_theme_color_override("font_color", BmisTheme.AMBER)
		box.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		box.add_child(grid)
		for row: Array in section[1]:
			var key := Label.new()
			key.text = row[0]
			key.custom_minimum_size.x = 190
			key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			grid.add_child(key)
			var what := Label.new()
			what.text = row[1]
			what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			what.add_theme_color_override("font_color", BmisTheme.TEXT_DIM)
			grid.add_child(what)
	return scroll


func _build_views() -> Control:
	_view_box.name = "Ayudas"
	var note := Label.new()
	note.text = "Lo que elijas se ve en el campo al cerrar el menú."
	note.add_theme_color_override("font_color", BmisTheme.TEXT_DIM)
	_view_box.add_child(note)
	return _view_box


func _build_interface() -> Control:
	var settings := HudSettings.shared()
	var box := VBoxContainer.new()
	box.name = "Interfaz"
	box.add_theme_constant_override("separation", 10)
	box.add_child(_build_size_row())
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Tipo de letra"
	row.add_child(label)
	_font_option.name = "FontOption"
	_font_option.focus_mode = Control.FOCUS_NONE
	var choices := HudSettings.font_choices()
	for id in choices:
		_font_ids.append(id)
		_font_option.add_item(choices[id])
	_font_option.item_selected.connect(func(index: int) -> void: settings.set_font(_font_ids[index]))
	row.add_child(_font_option)
	box.add_child(row)
	var hint := Label.new()
	hint.text = "Para usar otra letra, copiá su archivo .ttf en la carpeta «fonts» de los datos del juego y volvé a entrar."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", BmisTheme.TEXT_DIM)
	box.add_child(hint)
	var folder := Button.new()
	folder.name = "FontsFolder"
	folder.text = "Abrir la carpeta de letras"
	folder.focus_mode = Control.FOCUS_NONE
	folder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	folder.pressed.connect(func() -> void:
		DirAccess.make_dir_recursive_absolute(HudSettings.USER_FONTS_DIR)
		OS.shell_open(ProjectSettings.globalize_path(HudSettings.USER_FONTS_DIR)))
	box.add_child(folder)
	_setup_check(box, _tools_check, "ToolsCheck", "Panel de pruebas", settings.set_show_tools)
	_setup_check(box, _data_check, "DataCheck", "Datos completos de los elegidos (panel de texto)", settings.set_show_full_data)
	_setup_check(box, _glitch_check, "GlitchCheck", "Destellos y fallas de imagen en la mira al disparar", settings.set_sight_glitches)
	_setup_check(box, _gore_check, "GoreCheck", "Contenido gráfico (F8)", func(on: bool) -> void: GoreSettings.set_enabled(on))
	_setup_check(box, _perf_check, "PerfCheck", "Ventana de rendimiento (tecla a la izquierda del 1)", settings.set_show_performance)
	_sync_interface()
	return box


## JUG-322: barra de 0 a 100 %, de a 20. El cambio se ve al momento detrás del menú.
func _build_size_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = "Tamaño del HUD"
	row.add_child(label)
	_size_slider.name = "SizeSlider"
	_size_slider.min_value = 0
	_size_slider.max_value = 100
	_size_slider.step = HudSettings.SIZE_STEP
	@warning_ignore("integer_division")
	_size_slider.tick_count = 100 / HudSettings.SIZE_STEP + 1
	_size_slider.ticks_on_borders = true
	_size_slider.focus_mode = Control.FOCUS_NONE
	_size_slider.custom_minimum_size = Vector2(240, 24)
	_size_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_size_slider.tooltip_text = "100 %: el tamaño completo. 0 %: el más chico, que tapa menos el campo"
	for part: Array in [["slider", BmisTheme.GREY], ["grabber_area", BmisTheme.AMBER], ["grabber_area_highlight", BmisTheme.AMBER]]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(part[1], 0.6)
		track.set_corner_radius_all(2)
		track.content_margin_top = 2
		track.content_margin_bottom = 2
		_size_slider.add_theme_stylebox_override(part[0], track)
	_size_slider.value_changed.connect(func(value: float) -> void: HudSettings.shared().set_size_percent(roundi(value)))
	row.add_child(_size_slider)
	_size_value.name = "SizeValue"
	row.add_child(_size_value)
	return row


func _setup_check(box: Control, check: CheckButton, id: String, text: String, write: Callable) -> void:
	check.name = id
	check.text = text
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(write)
	box.add_child(check)


func _sync_interface() -> void:
	var settings := HudSettings.shared()
	_font_option.select(_font_ids.find(settings.font_id))
	_size_slider.set_value_no_signal(settings.size_percent)
	_size_value.text = "%d %%" % settings.size_percent
	_tools_check.set_pressed_no_signal(settings.show_tools)
	_data_check.set_pressed_no_signal(settings.show_full_data)
	_glitch_check.set_pressed_no_signal(settings.sight_glitches)
	_gore_check.set_pressed_no_signal(GoreSettings.is_enabled())
	_perf_check.set_pressed_no_signal(settings.show_performance)


func _on_settings_changed() -> void:
	_apply_font()
	_sync_interface()


func _apply_font() -> void:
	_root.theme = BmisTheme.controls()

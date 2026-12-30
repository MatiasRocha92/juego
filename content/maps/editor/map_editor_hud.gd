class_name MapEditorHud
extends CanvasLayer

## JUG-150 (D344): HUD del creador de mapas (maqueta dibujos/maqueta-panel).
## - Barra superior: título, escenario (menú Nuevo / Cargar / Validar / Borrar campo / Salir), nombre,
##   «Guardado / Sin guardar», Deshacer, Rehacer, Guardar, plegar el panel y «Probar mapa».
## - Barra izquierda: páginas de herramientas (Seleccionar, Terreno, Pincel, Borrador, Edificios,
##   Objetos, Caminos, Pruebas); las subherramientas y sus opciones van en el inspector.
## - Panel derecho: Capas (fijo arriba), inspector contextual e Historial plegable.
## - Centro: chip del modo y mensajes; abajo, barra de estado (capa activa, herramienta, tamaño, atajos).
## Solo arma controles y llama a las operaciones públicas de MapEditor; no edita el mapa. Los
## controles que el editor sincroniza (deslizadores, desplegables, casillas) se guardan en sus campos.
## Los paneles paran el ratón solo dentro de su rectángulo; el resto de la pantalla es del mapa.

const TOP_H: float = 46.0
const LEFT_W: float = 84.0
## JUG-183: 340 en vez de 318; con 318 el inspector (con su barra de desplazamiento) pedía más ancho
## en Edificios y Objetos y el panel se salía unos píxeles de la pantalla.
const RIGHT_W: float = 340.0
const STATUS_H: float = 28.0
## Por debajo de este alto de ventana el Historial empieza plegado (JUG-183: 1000 en vez de 820, para
## que a 1080p, área lógica de 900 de alto, el inspector tenga aire; a 1440p, unos 1054, empieza abierto).
const SHORT_WINDOW_H: float = 1000.0
## JUG-183: alto del catálogo de objetos según el alto de la ventana.
const CATALOG_MIN_H: float = 150.0
const CATALOG_MAX_H: float = 330.0
const MESSAGE_SECONDS: float = 9.0
const T = MapEditor.Tool
## JUG-151: alto máximo del árbol de capas (fracción de la ventana).
const LAYER_TREE_SHARE: float = 0.36

## Páginas de la barra izquierda: {id, name, icon, tools, tip}. Separador antes de las marcadas.
const PAGES: Array[Dictionary] = [
	{"id": "select", "name": "Seleccionar", "icon": "select", "tip": "Elegir, mover, girar y borrar objetos (9)"},
	{"id": "terrain", "name": "Terreno", "icon": "terrain", "tip": "Subir, bajar, alisar y aplanar (1–4)", "gap": true},
	{"id": "paint", "name": "Pincel", "icon": "brush", "tip": "Pintar suelo (P), pasto alto (V) y paredes (0)"},
	{"id": "eraser", "name": "Borrador", "icon": "eraser", "tip": "Borrar cosas (X), suelo (N), pasto alto (B) y apariciones (7)"},
	{"id": "bucket", "name": "Cubo", "icon": "bucket", "tip": "Rellenar suelo o pasto alto (F)"},
	{"id": "buildings", "name": "Edificios", "icon": "building", "tip": "Casas y bodegas (8)", "gap": true},
	{"id": "objects", "name": "Objetos", "icon": "objects", "tip": "Objetos, vallas en línea (L) y apariciones (5, 6)"},
	{"id": "roads", "name": "Caminos", "icon": "roads", "tip": "Trazar y editar caminos (C)"},
	{"id": "analysis", "name": "Análisis", "icon": "ruler", "tip": "Regla para medir (M)", "gap": true},
	{"id": "backdrop", "name": "Calco", "icon": "map", "tip": "Imagen de fondo para copiar caminos y zonas de un mapa real (solo en el creador)"},
	{"id": "tests", "name": "Pruebas", "icon": "tests", "tip": "Validar, probar el mapa y el campo guardado", "gap": true},
]

var editor: MapEditor
## Página visible en la barra izquierda y el inspector.
var page: String = "terrain"

var _root: Control
var _right: PanelContainer
var _page_buttons: Dictionary = {}
var _page_sections: Dictionary = {}
## [Button, Tool] de las subherramientas (se marcan con la herramienta actual).
var _tool_buttons: Array = []
## [Control, Callable -> bool]: visibilidad que depende de la herramienta, la página o la selección.
var _rules: Array = []
## [HSlider, Label, formato]: valores al lado de los deslizadores.
var _slider_values: Array = []
var _inspector_title: Label
var _dirty_chip: Label
var _mode_chip: Label
var _message_panel: PanelContainer
var _message: Label
var _message_text: String = ""
var _message_time: float = 0.0
var _status_info: Label
var _status_keys: Label
var _layers_box: VBoxContainer
var _layers_count: Label
var _history_fold: FoldableContainer
var _history_list: ItemList
var _history_dirty: bool = true
var _object_list: ItemList
var _object_ids: Array[String] = []
var _building_buttons: Dictionary = {}
var _selection_title: Label
var _house_title: Label
var _field_info: Label
var _validation_label: Label
var _scenario_menu: MenuButton
var _load_menu: PopupMenu
var _fold_button: Button
var _confirm: ConfirmationDialog
var _confirm_action: Callable
var _shown_active: String = ""
## JUG-151: árbol de capas.
var _selected_row: String = ""
var _layers_scroll: ScrollContainer
var _copy_button: Button
var _paste_button: Button
var _rename_button: Button
var _move_menu: MenuButton
var _isolate_button: Button
var _up_button: Button
var _down_button: Button
var _delete_button: Button
var _target_label: Label
var _auto_button: Button
var _rename_dialog: ConfirmationDialog
var _rename_edit: LineEdit
var _delete_dialog: ConfirmationDialog
var _delete_move_button: Button
var _layer_list: OptionButton
## JUG-173 (D372): variante del modelo del objeto elegido o del próximo (PropStructures).
var _variant_list: OptionButton
var _variant_for: String = ""
## JUG-153: selección múltiple.
var _group_delete: Button
var _paste_objects: Button
var _select_box: Panel
## JUG-154: rejilla y repetir.
var _snap_check: CheckBox
var _snap_list: OptionButton
var _repeat_columns: SpinBox
var _repeat_rows: SpinBox
var _repeat_dx: SpinBox
var _repeat_dz: SpinBox
var _repeat_angle: SpinBox
var _repeat_vary: CheckBox
## JUG-155: lugares ocupados, ejes y plantillas.
var _repeat_skip: CheckBox
var _axes_label: Label
var _template_list: ItemList
var _template_rename: Button
var _template_delete: Button
var _template_dialog: ConfirmationDialog
var _template_name: LineEdit
var _template_mode: String = "save"
## JUG-156: lista de la dispersión.
var _scatter_list: ItemList
## JUG-157: controles de cada regla del pintado automático.
var _auto_rows: Array[Dictionary] = []
var _auto_rules_box: VBoxContainer
## JUG-160: controles de la línea de visión.
var _viewshed_observer: OptionButton
var _viewshed_target: OptionButton
var _viewshed_range: HSlider
var _viewshed_extra: SpinBox
var _viewshed_info: Label
var _cover_legend: Dictionary = {}
var _cover_hover: Label
## JUG-161: controles del sello de relieve.
var _stamp_shape: OptionButton
var _stamp_height_label: Label
var _fill_list: OptionButton
## JUG-152: datos de la regla.
var _measure_info: Label
## JUG-185: página Calco y botón «Ver todo el mapa».
var _overview_button: Button
var _backdrop_info: Label
var _backdrop_box: VBoxContainer
var _backdrop_show: CheckBox
var _backdrop_alpha: HSlider
var _backdrop_yaw: SpinBox
var _backdrop_width: SpinBox
var _backdrop_mark: Button
var _backdrop_measured: Label
var _backdrop_meters: SpinBox
var _backdrop_apply: Button
var _backdrop_dialog: FileDialog


func build(owner_editor: MapEditor) -> void:
	editor = owner_editor
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = EditorTheme.build()
	add_child(_root)
	_build_top_bar()
	_build_left_bar()
	_build_right_panel()
	_build_status_bar()
	_build_overlays()
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Confirmar"
	_confirm.ok_button_text = "Sí"
	_confirm.cancel_button_text = "Cancelar"
	_confirm.confirmed.connect(func() -> void:
		if _confirm_action.is_valid():
			_confirm_action.call())
	_root.add_child(_confirm)
	editor.history.changed.connect(func() -> void:
		_history_dirty = true
		refresh_header())
	get_viewport().size_changed.connect(_fit_to_window)
	_fit_to_window()
	editor._refresh_history_buttons()
	editor._refresh_field_button()
	refresh_layers()


func _process(delta: float) -> void:
	if editor == null:
		return
	if _history_dirty:
		_history_dirty = false
		_refresh_history_list()
		refresh_layers()
	# Los mensajes del editor (_say) se muestran un rato sobre el mapa.
	if _message.text != _message_text:
		_message_text = _message.text
		_message_time = MESSAGE_SECONDS
	_message_time -= delta
	_message_panel.visible = _message_time > 0.0 and not _message_text.is_empty()
	_refresh_status()


# --- Notificaciones del editor ----------------------------------------------------------------------

func on_tool_changed() -> void:
	if editor == null:
		return
	page = page_for_tool(editor.tool)
	_selected_row = ""
	_refresh_page()
	refresh_variant()


func on_selection_changed() -> void:
	_refresh_rules()
	if editor.layer_for_tool() != _shown_active:
		refresh_layers()
	var item := editor.selected_object()
	var count := editor.selection_count()
	if _selection_title != null:
		if count > 1:
			_selection_title.text = "Elegidos: %d objetos" % count
		else:
			_selection_title.text = "Elegido: %s (%s)" % [item.object_id, _definition_name(item.definition_id)] if item != null \
				else "Nada elegido: hacé clic en un objeto o arrastrá una caja."
	if _group_delete != null:
		_group_delete.text = "Borrar los %d elegidos" % count
	if _paste_objects != null:
		_paste_objects.disabled = not editor.has_object_clipboard()
		_paste_objects.text = "Pegar (%d)" % MapEditor.object_clipboard.size() if editor.has_object_clipboard() else "Pegar"
	if _layer_list != null and count > 0:
		_layer_list.clear()
		var layers := {}
		for chosen in editor.selection():
			layers[editor.layer_of_object(chosen)] = true
		if layers.size() > 1:
			_layer_list.add_item("(varias)")
			_layer_list.set_item_metadata(0, "")
			_layer_list.set_item_disabled(0, true)
		for layer in editor.map.layers:
			if layer.kind == MapData.Layer.KIND_ITEMS:
				_layer_list.add_item(layer.name)
				_layer_list.set_item_metadata(_layer_list.item_count - 1, layer.layer_id)
				if layers.size() == 1 and layers.has(layer.layer_id):
					_layer_list.select(_layer_list.item_count - 1)
		if layers.size() > 1:
			_layer_list.select(0)
	refresh_variant()
	var house := editor.selected_house()
	if _house_title != null:
		_house_title.text = "Casa elegida: %s" % house.object_id if house != null else "Próxima casa"


## JUG-173: llena el desplegable de variantes con las del objeto elegido o el próximo.
func refresh_variant() -> void:
	if _variant_list == null:
		return
	var definition_id := editor.variant_target()
	if definition_id.is_empty():
		_variant_for = ""
		return
	if definition_id != _variant_for:
		_variant_for = definition_id
		_variant_list.clear()
		_variant_list.add_item("Según el objeto")
		for name_text: String in PropStructures.VARIANT_NAMES.get(definition_id, []):
			_variant_list.add_item(name_text)
	_variant_list.select(editor.current_variant() + 1)


func on_definition_changed() -> void:
	editor.object_variant = -1
	refresh_variant()
	if _object_list != null:
		_object_list.deselect_all()
		var index := _object_ids.find(editor.object_definition_id)
		if index >= 0:
			_object_list.select(index)
	for id: String in _building_buttons:
		(_building_buttons[id] as Button).set_pressed_no_signal(id == editor.object_definition_id)
	if editor.tool == MapEditor.Tool.PLACE_OBJECT:
		page = page_for_tool(editor.tool)
	_refresh_page()


func on_map_opened() -> void:
	refresh_header()
	refresh_layers()
	_history_dirty = true
	_refresh_field()


func refresh_header() -> void:
	if _dirty_chip == null or editor == null:
		return
	var dirty := editor.is_dirty()
	_dirty_chip.text = "Sin guardar" if dirty else "Guardado"
	EditorTheme.chip(_dirty_chip, EditorTheme.ACCENT if dirty else EditorTheme.TEXT_DIM)


## Vuelve a la página que se veía al ir a probar (si sigue siendo válida para la herramienta).
func restore_page(id: String) -> void:
	if id == "tests" or id == "backdrop" or (not id.is_empty() and id == page_for_tool(editor.tool)):
		page = id
		_refresh_page()


## Página de la barra izquierda que corresponde a la herramienta `which`.
func page_for_tool(which: MapEditor.Tool) -> String:
	match which:
		MapEditor.Tool.SELECT:
			return "select"
		MapEditor.Tool.RAISE, MapEditor.Tool.LOWER, MapEditor.Tool.SMOOTH, MapEditor.Tool.FLATTEN, MapEditor.Tool.STAMP:
			return "terrain"
		MapEditor.Tool.PAINT_GROUND, MapEditor.Tool.PAINT_GRASS, MapEditor.Tool.PAINT_WALL, MapEditor.Tool.AUTO_PAINT:
			return "paint"
		MapEditor.Tool.ERASE_GRASS, MapEditor.Tool.ERASE_SPAWN, MapEditor.Tool.ERASE_ITEMS, MapEditor.Tool.ERASE_GROUND:
			return "eraser"
		MapEditor.Tool.FILL:
			return "bucket"
		MapEditor.Tool.PLACE_OBJECT:
			return "buildings" if _is_building_definition(editor.object_definition_id) else "objects"
		MapEditor.Tool.FENCE_LINE, MapEditor.Tool.SPAWN_A, MapEditor.Tool.SPAWN_B, MapEditor.Tool.PLACE_TEMPLATE, MapEditor.Tool.SCATTER:
			return "objects"
		MapEditor.Tool.ROAD_LINE:
			return "roads"
		MapEditor.Tool.PLOT:
			return "buildings"
		MapEditor.Tool.MEASURE, MapEditor.Tool.VIEWSHED, MapEditor.Tool.COVER:
			return "analysis"
	return "select"


## Abre una página desde la barra izquierda: elige su herramienta (la que ya estaba, si es de ella).
func open_page(id: String) -> void:
	if id == "tests" or id == "backdrop":
		page = id
		_refresh_page()
		return
	if page_for_tool(editor.tool) == id:
		page = id
		_refresh_page()
		return
	match id:
		"select":
			editor.select_tool(MapEditor.Tool.SELECT)
		"terrain":
			editor.select_tool(MapEditor.Tool.RAISE)
		"paint":
			editor.select_tool(MapEditor.Tool.PAINT_GROUND)
		"eraser":
			editor.select_tool(MapEditor.Tool.ERASE_ITEMS)
		"bucket":
			editor.select_tool(MapEditor.Tool.FILL)
		"buildings":
			_pick_tool(MapEditor.Tool.PLACE_OBJECT, true)
		"objects":
			_pick_tool(MapEditor.Tool.PLACE_OBJECT, false)
		"roads":
			editor.select_tool(MapEditor.Tool.ROAD_LINE)
		"analysis":
			editor.select_tool(MapEditor.Tool.MEASURE)


# --- Barra superior ---------------------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "TopBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = TOP_H
	bar.add_theme_stylebox_override("panel", _bar_style(false))
	_root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var logo := EditorIcon.make("diamond", 18)
	logo.color = EditorTheme.ACCENT
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(logo)
	var title := Label.new()
	title.text = "Creador de mapas"
	title.add_theme_font_size_override("font_size", 15)
	row.add_child(title)
	row.add_child(VSeparator.new())
	_scenario_menu = MenuButton.new()
	_scenario_menu.text = "Escenario"
	_scenario_menu.flat = false
	_scenario_menu.tooltip_text = "Nuevo, cargar, validar, borrar el campo guardado, salir"
	row.add_child(_scenario_menu)
	_build_scenario_menu()
	editor._name_edit = LineEdit.new()
	editor._name_edit.name = "NameEdit"
	editor._name_edit.text = editor.map.map_id if editor.map != null else "nuevo"
	editor._name_edit.placeholder_text = "nombre del escenario"
	editor._name_edit.custom_minimum_size = Vector2(170, 0)
	editor._name_edit.tooltip_text = "Nombre del escenario (se aplica al guardar)"
	editor._name_edit.text_submitted.connect(func(_text: String) -> void: editor._name_edit.release_focus())
	row.add_child(editor._name_edit)
	_dirty_chip = Label.new()
	_dirty_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_dirty_chip)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	editor._undo_button = _button("Deshacer", editor.undo, "Deshacer (Ctrl+Z)")
	row.add_child(editor._undo_button)
	editor._redo_button = _button("Rehacer", editor.redo, "Rehacer (Ctrl+Y)")
	row.add_child(editor._redo_button)
	row.add_child(_button("Guardar", func() -> void: editor.save_map(editor._name_edit.text), "Guarda el mapa con el nombre"))
	_overview_button = _button("Ver todo el mapa", func() -> void: editor.toggle_overview(),
		"Aleja la cámara hasta ver el mapa entero desde arriba; otra vez vuelve a donde estabas (tecla Inicio)")
	row.add_child(_overview_button)
	_fold_button = _button("Ocultar panel", toggle_right_panel, "Pliega o despliega el panel de capas e inspector")
	row.add_child(_fold_button)
	var play := _button("Probar mapa", func() -> void: editor.play(), "Valida, guarda y abre la partida")
	EditorTheme.accent_button(play)
	row.add_child(play)
	refresh_header()


func _build_scenario_menu() -> void:
	var popup := _scenario_menu.get_popup()
	for size in MapEditor.SIZES:
		popup.add_item("Nuevo de %d × %d m" % [size, size], size)
	popup.add_separator()
	_load_menu = PopupMenu.new()
	_load_menu.about_to_popup.connect(_refresh_load_menu)
	_load_menu.id_pressed.connect(func(id: int) -> void:
		var map_id := _load_menu.get_item_text(_load_menu.get_item_index(id))
		_unless_dirty("Hay cambios sin guardar. ¿Cargar «%s» igual?" % map_id, func() -> void: editor.load_map(map_id)))
	popup.add_submenu_node_item("Cargar", _load_menu)
	popup.add_separator()
	popup.add_item("Validar el mapa", 1)
	popup.add_item("Borrar el campo guardado…", 2)
	popup.add_separator()
	popup.add_item("Salir al menú", 3)
	popup.about_to_popup.connect(func() -> void:
		popup.set_item_disabled(popup.get_item_index(2), editor.map == null or editor.map.battle.is_empty()))
	popup.id_pressed.connect(func(id: int) -> void:
		if MapEditor.SIZES.has(id):
			_unless_dirty("Hay cambios sin guardar. ¿Empezar un mapa nuevo igual?", func() -> void: editor.new_map(id))
		elif id == 1:
			_show_validation()
		elif id == 2:
			_confirm_clear_field()
		elif id == 3:
			_unless_dirty("Hay cambios sin guardar. ¿Salir igual?", func() -> void:
				editor.get_tree().change_scene_to_file(MapEditor.BOOT_SCENE)))


func _refresh_load_menu() -> void:
	_load_menu.clear()
	var ids := MapData.saved_ids()
	for i in ids.size():
		_load_menu.add_item(ids[i], i)
	if ids.is_empty():
		_load_menu.add_item("(no hay mapas guardados)", 0)
		_load_menu.set_item_disabled(0, true)


func toggle_right_panel() -> void:
	_right.visible = not _right.visible
	_fold_button.text = "Ocultar panel" if _right.visible else "Mostrar panel"
	# JUG-185: cambia la zona libre del mapa y con ella la vista de todo el mapa.
	editor._fit_max_distance()


# --- Barra de herramientas ----------------------------------------------------------------------------

func _build_left_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "ToolBar"
	bar.anchor_bottom = 1.0
	bar.offset_top = TOP_H
	bar.offset_bottom = -STATUS_H
	bar.offset_right = LEFT_W
	bar.add_theme_stylebox_override("panel", _bar_style(true))
	_root.add_child(bar)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar.add_child(scroll)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	for info in PAGES:
		if info.get("gap", false):
			column.add_child(HSeparator.new())
		var button := Button.new()
		button.name = "Page_" + str(info["id"])
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(LEFT_W - 12, 52)
		button.tooltip_text = str(info["tip"])
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := EditorIcon.make(str(info["icon"]), 20)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(icon)
		var label := Label.new()
		label.text = str(info["name"])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 11)
		box.add_child(label)
		button.add_child(box)
		var id := str(info["id"])
		button.pressed.connect(func() -> void: open_page(id))
		column.add_child(button)
		_page_buttons[id] = {"button": button, "icon": icon, "label": label}


# --- Panel derecho -----------------------------------------------------------------------------------

func _build_right_panel() -> void:
	_right = PanelContainer.new()
	_right.name = "RightPanel"
	_right.anchor_left = 1.0
	_right.anchor_right = 1.0
	_right.anchor_bottom = 1.0
	_right.offset_left = -RIGHT_W
	_right.offset_top = TOP_H
	_right.offset_bottom = -STATUS_H
	_right.add_theme_stylebox_override("panel", _side_style())
	_root.add_child(_right)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_right.add_child(column)
	# Capas (JUG-151: guardadas en el mapa; crear, renombrar, agrupar, ordenar, copiar y pegar).
	var header := HBoxContainer.new()
	var icon := EditorIcon.make("layer", 18)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(icon)
	header.add_child(_title("Capas"))
	_layers_count = EditorTheme.dim(Label.new())
	header.add_child(_layers_count)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	header.add_child(_button("+ Capa", func() -> void: _select_row(editor.add_layer("Capa nueva", _selected_row_id())),
		"Capa nueva de cosas (en el grupo elegido)"))
	header.add_child(_button("+ Grupo", func() -> void: _select_row(editor.add_layer("Grupo nuevo", _selected_row_id(), true)),
		"Grupo nuevo (en el grupo elegido)"))
	column.add_child(header)
	_layers_scroll = ScrollContainer.new()
	_layers_scroll.name = "LayerTree"
	_layers_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_layers_scroll)
	_layers_box = VBoxContainer.new()
	_layers_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_layers_box.add_theme_constant_override("separation", 1)
	_layers_scroll.add_child(_layers_box)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	column.add_child(actions)
	var actions_b := HBoxContainer.new()
	actions_b.add_theme_constant_override("separation", 4)
	column.add_child(actions_b)
	_copy_button = _button("Copiar", func() -> void: editor.copy_layer(_selected_row_id()), "Copia lo que tiene la capa (se pega también en otro mapa)")
	actions.add_child(_copy_button)
	_paste_button = _button("Pegar", func() -> void: _select_row(editor.paste_layer(_selected_row_id())),
		"Pega lo copiado como capa nueva, con IDs nuevos")
	actions.add_child(_paste_button)
	_rename_button = _button("Renombrar", _ask_rename, "Cambia el nombre de la capa o el grupo")
	actions.add_child(_rename_button)
	_move_menu = MenuButton.new()
	_move_menu.text = "Mover a…"
	_move_menu.flat = false
	_move_menu.tooltip_text = "Mete la capa o el grupo elegido en otro grupo"
	_move_menu.get_popup().about_to_popup.connect(_fill_move_menu)
	_move_menu.get_popup().id_pressed.connect(func(index: int) -> void:
		var target := str(_move_menu.get_popup().get_item_metadata(_move_menu.get_popup().get_item_index(index)))
		editor.move_layer_to_group(_selected_row_id(), target))
	actions.add_child(_move_menu)
	_isolate_button = _button("Aislar", func() -> void: editor.isolate_layer(_selected_row_id()), "Muestra solo la capa elegida (otra vez: todas)")
	actions_b.add_child(_isolate_button)
	actions_b.add_child(_button("Mostrar todo", editor.show_all_layers, "Muestra todas las capas"))
	_up_button = _icon_button("up", "Subir la capa entre las de su grupo")
	_up_button.flat = false
	_up_button.pressed.connect(func() -> void: editor.shift_layer(_selected_row_id(), -1))
	actions_b.add_child(_up_button)
	_down_button = _icon_button("down", "Bajar la capa entre las de su grupo")
	_down_button.flat = false
	_down_button.pressed.connect(func() -> void: editor.shift_layer(_selected_row_id(), 1))
	actions_b.add_child(_down_button)
	_delete_button = _icon_button("trash", "Borrar la capa o el grupo")
	_delete_button.flat = false
	_delete_button.pressed.connect(_ask_delete_layer)
	actions_b.add_child(_delete_button)
	var target_row := HBoxContainer.new()
	_target_label = _hint("")
	_target_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_row.add_child(_target_label)
	_auto_button = _button("Automático", func() -> void: editor.choose_item_layer(""),
		"Cada cosa nueva va a la capa de su tipo (casas, objetos, caminos, apariciones)")
	target_row.add_child(_auto_button)
	column.add_child(target_row)
	_rename_dialog = ConfirmationDialog.new()
	_rename_dialog.title = "Renombrar"
	_rename_dialog.ok_button_text = "Renombrar"
	_rename_dialog.cancel_button_text = "Cancelar"
	_rename_edit = LineEdit.new()
	_rename_dialog.add_child(_rename_edit)
	_rename_dialog.register_text_enter(_rename_edit)
	_rename_dialog.confirmed.connect(func() -> void: editor.rename_layer(_selected_row_id(), _rename_edit.text))
	_root.add_child(_rename_dialog)
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.title = "Borrar capa"
	_delete_dialog.cancel_button_text = "Cancelar"
	_delete_move_button = _delete_dialog.add_button("Pasar lo que tiene a su capa", true, "move")
	_delete_dialog.confirmed.connect(func() -> void: editor.delete_layer(_selected_row_id(), true))
	_delete_dialog.custom_action.connect(func(action: StringName) -> void:
		if action == &"move":
			editor.delete_layer(_selected_row_id(), false)
			_delete_dialog.hide())
	_root.add_child(_delete_dialog)
	column.add_child(HSeparator.new())
	# Inspector.
	_inspector_title = _title("Inspector")
	column.add_child(_inspector_title)
	var scroll := ScrollContainer.new()
	scroll.name = "Inspector"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var inspector := VBoxContainer.new()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.add_theme_constant_override("separation", 6)
	scroll.add_child(inspector)
	_build_inspector(inspector)
	# Historial.
	_history_fold = FoldableContainer.new()
	_history_fold.title = "Historial"
	column.add_child(_history_fold)
	_history_list = ItemList.new()
	_history_list.allow_search = false
	_history_list.custom_minimum_size = Vector2(0, 110)
	_history_list.tooltip_text = "Clic en una operación: deshace o rehace hasta ahí"
	_history_list.item_clicked.connect(func(index: int, _at: Vector2, _button_index: int) -> void: _jump_history(index))
	_history_fold.add_child(_history_list)


## Árbol de capas (del mapa): grupos y capas con ojo (ver) y candado (bloquear). La fila elegida
## (ámbar) es sobre la que actúan los botones; el ícono ámbar marca la capa donde escribe la
## herramienta. Lo oculto o bloqueado de un grupo se ve atenuado en sus capas.
## JUG-186: cosas por capa (MapEditor.layer_counts), una pasada por refresco del panel.
var _row_counts: Dictionary = {}


func refresh_layers() -> void:
	if _layers_box == null or editor == null or editor.map == null:
		return
	for child in _layers_box.get_children():
		_layers_box.remove_child(child)
		child.queue_free()
	var active := editor.layer_for_tool()
	_shown_active = active
	if editor.map.find_layer(_selected_row) == null:
		_selected_row = ""
	var rows := 0
	var ordered: Array = []
	_row_counts = editor.layer_counts()
	_collect_rows("", 0, ordered)
	for entry in ordered:
		var layer: MapData.Layer = entry[0]
		_layers_box.add_child(_layer_row(layer, int(entry[1]), active))
		rows += 1
	var leaves := editor.map.layers.filter(func(l: MapData.Layer) -> bool: return not l.is_group()).size()
	_layers_count.text = "%d capas" % leaves
	var height := get_viewport().get_visible_rect().size.y if get_viewport() != null else 900.0
	_layers_scroll.custom_minimum_size.y = clampf(rows * 27.0, 54.0, height * LAYER_TREE_SHARE)
	var selected := _selected_row_id()
	var layer := editor.map.find_layer(selected)
	var is_items := layer != null and layer.kind == MapData.Layer.KIND_ITEMS
	_copy_button.disabled = not is_items
	_paste_button.disabled = not editor.has_layer_clipboard()
	_paste_button.tooltip_text = "Pega «%s» como capa nueva, con IDs nuevos" % editor.layer_clipboard.get("name", "") \
		if editor.has_layer_clipboard() else "Primero copiá una capa"
	_rename_button.disabled = layer == null
	_isolate_button.disabled = layer == null or layer.is_group()
	_delete_button.disabled = not editor.can_delete_layer(selected)
	_up_button.disabled = layer == null
	_down_button.disabled = layer == null
	var target := editor.map.find_layer(editor.item_layer_id)
	_scroll_to_row.call_deferred(selected)
	_target_label.text = "Lo nuevo va a: %s" % target.name if target != null else "Lo nuevo va a la capa de su tipo (automático)"
	_auto_button.visible = target != null


func _scroll_to_row(id: String) -> void:
	var row := _layers_box.get_node_or_null(NodePath("Layer_" + id)) as Control
	if row != null and is_instance_valid(row):
		_layers_scroll.ensure_control_visible(row)


func _collect_rows(parent_id: String, depth: int, out: Array) -> void:
	for layer in editor.map.layer_children(parent_id):
		out.append([layer, depth])
		if layer.is_group():
			_collect_rows(layer.layer_id, depth + 1, out)


static func _layer_icon(layer: MapData.Layer) -> String:
	match layer.kind:
		MapData.Layer.KIND_GROUP:
			return "folder"
		MapData.Layer.KIND_TERRAIN:
			return "terrain"
		MapData.Layer.KIND_GROUND:
			return "brush"
		MapData.Layer.KIND_GRASS:
			return "grass"
	match layer.default_for:
		"roads":
			return "road_small"
		"buildings":
			return "building"
		"objects":
			return "box_small"
		"spawns":
			return "flag"
	return "layer"


func _layer_row(layer: MapData.Layer, depth: int, active: String) -> Control:
	var id := layer.layer_id
	var row := HBoxContainer.new()
	row.name = "Layer_" + id
	row.add_theme_constant_override("separation", 2)
	if depth > 0:
		var indent := Control.new()
		indent.custom_minimum_size = Vector2(16 * depth, 0)
		row.add_child(indent)
	var count := int(_row_counts.get(id, 0)) if layer.kind == MapData.Layer.KIND_ITEMS else editor.layer_count(id)
	var chosen := id == _selected_row_id()
	var name_button := Button.new()
	name_button.name = "Name"
	name_button.text = "      " + (layer.name if count < 0 else "%s  ·  %d" % [layer.name, count])
	name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_button.clip_text = true
	name_button.toggle_mode = true
	name_button.button_pressed = chosen
	name_button.flat = not chosen
	name_button.tooltip_text = _row_tip(layer)
	name_button.pressed.connect(func() -> void: _select_row(id, true))
	var icon := EditorIcon.make(_layer_icon(layer), 16)
	icon.position = Vector2(6, 5)
	icon.color = EditorTheme.ACCENT if id == active else EditorTheme.TEXT
	name_button.add_child(icon)
	row.add_child(name_button)
	var visible_now := editor.is_layer_visible(id)
	var eye := _icon_button("eye" if visible_now else "eye_off", "Mostrar / ocultar en el creador (se guarda; la partida no cambia)")
	eye.name = "Eye"
	eye.disabled = not editor.can_hide_layer(id)
	eye.pressed.connect(func() -> void: editor.set_layer_hidden(id, not layer.hidden))
	if not visible_now and not layer.hidden:
		(eye.get_child(0) as EditorIcon).color = EditorTheme.TEXT_DIM
	row.add_child(eye)
	var locked_now := editor.is_layer_locked(id)
	var lock := _icon_button("lock" if locked_now else "unlock", "Bloquear / desbloquear (no se puede editar)")
	lock.name = "Lock"
	lock.pressed.connect(func() -> void: editor.set_layer_locked(id, not layer.locked))
	var lock_icon := lock.get_child(0) as EditorIcon
	lock_icon.color = EditorTheme.ACCENT if layer.locked else (EditorTheme.TEXT_DIM if not locked_now else EditorTheme.TEXT)
	row.add_child(lock)
	return row


func _row_tip(layer: MapData.Layer) -> String:
	if layer.is_group():
		return "Grupo: ocultar o bloquear el grupo vale para todo lo que tiene"
	if layer.is_field():
		return "Capa de campo: clic elige su herramienta"
	var kinds := {"roads": "caminos", "buildings": "casas y bodegas", "objects": "objetos y vallas", "spawns": "apariciones"}
	if not layer.default_for.is_empty():
		return "Capa de %s por defecto: clic hace que lo nuevo vaya acá" % kinds[layer.default_for]
	return "Capa de cosas: clic hace que lo nuevo (objetos, casas, caminos, apariciones) vaya acá"


## Elige una fila. `from_click`: además, una capa de campo elige su herramienta y una de cosas pasa a
## ser el destino de lo nuevo.
func _select_row(id: String, from_click: bool = false) -> void:
	var layer := editor.map.find_layer(id) if not id.is_empty() else null
	if layer == null:
		refresh_layers()
		return
	if from_click:
		match layer.kind:
			MapData.Layer.KIND_TERRAIN:
				open_page("terrain")
			MapData.Layer.KIND_GROUND:
				editor.select_tool(MapEditor.Tool.PAINT_GROUND)
			MapData.Layer.KIND_GRASS:
				editor.select_tool(MapEditor.Tool.PAINT_GRASS)
			MapData.Layer.KIND_ITEMS:
				editor.choose_item_layer(id)
				if editor.tool <= MapEditor.Tool.FLATTEN or editor.tool in [MapEditor.Tool.PAINT_GROUND, MapEditor.Tool.PAINT_GRASS,
						MapEditor.Tool.ERASE_GRASS, MapEditor.Tool.ERASE_GROUND, MapEditor.Tool.FILL]:
					editor.select_tool(MapEditor.Tool.SELECT)
	_selected_row = id
	refresh_layers()


## La fila elegida (o, si no hay, la capa donde escribe la herramienta).
func _selected_row_id() -> String:
	if editor == null or editor.map == null:
		return ""
	if not _selected_row.is_empty() and editor.map.find_layer(_selected_row) != null:
		return _selected_row
	return editor.layer_for_tool()


func _fill_move_menu() -> void:
	var popup := _move_menu.get_popup()
	popup.clear()
	var moving := editor.map.find_layer(_selected_row_id())
	popup.add_item("(arriba de todo)", 0)
	popup.set_item_metadata(0, "")
	var n := 1
	for layer in editor.map.layers:
		if layer.is_group() and moving != null and not editor.map.layer_chain(layer.layer_id).has(moving):
			popup.add_item(layer.name, n)
			popup.set_item_metadata(popup.item_count - 1, layer.layer_id)
			n += 1


func _ask_rename() -> void:
	var layer := editor.map.find_layer(_selected_row_id())
	if layer == null:
		return
	_rename_edit.text = layer.name
	_rename_dialog.popup_centered(Vector2i(320, 100))
	_rename_edit.grab_focus()
	_rename_edit.select_all()


func _ask_delete_layer() -> void:
	var id := _selected_row_id()
	var layer := editor.map.find_layer(id)
	if layer == null or not editor.can_delete_layer(id):
		return
	var move_button := _delete_move_button
	if layer.is_group():
		_delete_dialog.dialog_text = "¿Borrar el grupo «%s»? Lo que tiene pasa al grupo de arriba." % layer.name
		_delete_dialog.ok_button_text = "Borrar el grupo"
	else:
		_delete_dialog.dialog_text = "¿Borrar la capa «%s» (%d cosas)? Se puede deshacer." % [layer.name, editor.layer_count(id)]
		_delete_dialog.ok_button_text = "Borrar con todo"
	if move_button != null:
		move_button.visible = not layer.is_group()
	_delete_dialog.popup_centered(Vector2i(440, 120))


func _refresh_history_list() -> void:
	if _history_list == null:
		return
	_history_list.clear()
	var entries := editor.history.entries()
	if entries.is_empty():
		_history_list.add_item("Todavía no hay cambios.")
		_history_list.set_item_selectable(0, false)
		_history_list.set_item_custom_fg_color(0, EditorTheme.TEXT_DIM)
		return
	for i in entries.size():
		var entry: Dictionary = entries[i]
		_history_list.add_item("%d. %s" % [i + 1, entry["text"]])
		if not bool(entry["done"]):
			_history_list.set_item_custom_fg_color(i, Color(EditorTheme.TEXT_DIM, 0.6))
	var last_done := editor.history.done_count() - 1
	if last_done >= 0:
		_history_list.select(last_done)
		_history_list.ensure_current_is_visible()


## Deshace o rehace hasta dejar hecha la operación `index` (la primera deshecha también vale).
func _jump_history(index: int) -> void:
	if editor.history.entries().is_empty():
		return
	var target := index + 1
	while editor.history.done_count() > target and editor.history.can_undo():
		editor.undo()
	while editor.history.done_count() < target and editor.history.can_redo():
		editor.redo()


# --- Inspector ---------------------------------------------------------------------------------------

func _build_inspector(box: VBoxContainer) -> void:
	# Seleccionar.
	var select := _section(box, "select")
	select.add_child(_hint("Clic en un objeto o una casa para elegirlo; arrastralo para moverlo. R / Mayús+R gira 15°, Supr lo borra. En una casa: la flecha verde sube y baja, el anillo gira."))
	select.add_child(_hint("Varios: arrastrá una caja en un lugar vacío, Mayús+clic suma, Ctrl+clic saca, Ctrl+A todo, Esc ninguno. Ctrl+C / Ctrl+V / Ctrl+D copian, pegan y duplican."))
	# Terreno.
	var terrain := _section(box, "terrain")
	terrain.add_child(_tool_grid([T.RAISE, T.LOWER, T.SMOOTH, T.FLATTEN, T.STAMP]))
	terrain.add_child(_hint("Clic y arrastrar sobre el terreno. «Aplanar» lleva todo a la altura donde empezaste."))
	_build_stamp_section(terrain)
	# Pincel.
	var paint := _section(box, "paint")
	paint.add_child(_tool_grid([T.PAINT_GROUND, T.PAINT_GRASS, T.PAINT_WALL, T.AUTO_PAINT]))
	var ground := VBoxContainer.new()
	paint.add_child(ground)
	_rule(ground, func() -> bool: return editor.tool == T.PAINT_GROUND)
	ground.add_child(_field_label("Textura del suelo"))
	editor._ground_list = _fit(editor._texture_list("(elige una textura)", func(texture_id: String) -> void:
		editor.ground_texture = texture_id
		editor.select_tool(T.PAINT_GROUND), true))
	ground.add_child(editor._ground_list)
	editor._angle_slider = _slider_row(ground, "Giro del suelo elegido", 0.0, 180.0, 0.0, 15.0, editor.set_ground_angle, "%d°")
	editor._layers_label = _hint("")
	ground.add_child(editor._layers_label)
	_build_auto_paint(paint)
	var grass_hint := _hint("Pasto alto: pinta con el pincel. Para quitarlo: Borrador › Borrar pasto (B).")
	paint.add_child(grass_hint)
	_rule(grass_hint, func() -> bool: return editor.tool == T.PAINT_GRASS)
	var wall := VBoxContainer.new()
	paint.add_child(wall)
	_rule(wall, func() -> bool: return editor.tool == T.PAINT_WALL)
	wall.add_child(_field_label("Textura para la pared"))
	editor._paint_list = _fit(editor._texture_list(MapEditor.WALL_DEFAULT_LABEL, func(texture_id: String) -> void:
		editor.paint_texture = texture_id
		editor.select_tool(T.PAINT_WALL)))
	wall.add_child(editor._paint_list)
	wall.add_child(_hint("Clic en una pared de casa. La casa elegida se ve sin techo para pintar por dentro."))
	# Borrador.
	var eraser := _section(box, "eraser")
	eraser.add_child(_tool_grid([T.ERASE_ITEMS, T.ERASE_GROUND, T.ERASE_GRASS, T.ERASE_SPAWN]))
	var filters := VBoxContainer.new()
	eraser.add_child(filters)
	_rule(filters, func() -> bool: return editor.tool == T.ERASE_ITEMS)
	filters.add_child(_field_label("Qué borra (en capas visibles y sin bloquear)"))
	for entry in [["objects", "Objetos y vallas"], ["buildings", "Casas y bodegas"], ["roads", "Puntos de camino (lo parte)"],
			["spawns", "Apariciones"], ["grass", "Pasto alto"]]:
		var check := CheckBox.new()
		check.text = str(entry[1])
		check.button_pressed = bool(editor.erase_filter.get(entry[0], true))
		var key := str(entry[0])
		check.toggled.connect(func(on: bool) -> void: editor.erase_filter[key] = on)
		filters.add_child(check)
	filters.add_child(_hint("Arrastrá el pincel: todo el trazo es un solo deshacer."))
	var ground_erase := _hint("Vuelve el suelo a la textura de base del mapa (la primera de «Suelo»).")
	eraser.add_child(ground_erase)
	_rule(ground_erase, func() -> bool: return editor.tool == T.ERASE_GROUND)
	# Cubo.
	_build_bucket_section(_section(box, "bucket"))
	# Edificios.
	var buildings := _section(box, "buildings")
	buildings.add_child(_field_label("Edificio a colocar (clic en el mapa)"))
	var building_row := HFlowContainer.new()
	buildings.add_child(building_row)
	for id in MapObjectCatalog.ids():
		if _is_building_definition(id):
			var button := Button.new()
			button.text = _definition_name(id)
			button.toggle_mode = true
			button.pressed.connect(func() -> void:
				editor.select_object_definition(id)
				editor.select_tool(T.PLACE_OBJECT))
			building_row.add_child(button)
			_building_buttons[id] = button
	buildings.add_child(_hint("R / Mayús+R gira el que se va a poner. Para editar una casa puesta: Seleccionar (9)."))
	# JUG-164 (C-9): parcela.
	buildings.add_child(HSeparator.new())
	buildings.add_child(_tool_grid([T.PLOT]))
	_build_plot_section(buildings)
	# Objetos.
	var objects := _section(box, "objects")
	objects.add_child(_tool_grid([T.PLACE_OBJECT, T.FENCE_LINE, T.SPAWN_A, T.SPAWN_B]))
	objects.add_child(_field_label("Catálogo"))
	_object_list = ItemList.new()
	_object_list.name = "Catalog"
	_object_list.allow_search = false
	_object_list.custom_minimum_size = Vector2(0, CATALOG_MIN_H)
	for id in MapObjectCatalog.ids():
		if not _is_building_definition(id):
			_object_ids.append(id)
			_object_list.add_item(_definition_name(id))
	_object_list.item_selected.connect(func(index: int) -> void:
		var id: String = _object_ids[index]
		editor.select_object_definition(id)
		if not (editor.tool == T.FENCE_LINE and MapEditor.is_fence(id)):
			editor.select_tool(T.PLACE_OBJECT))
	objects.add_child(_object_list)
	objects.add_child(_hint("Valla en línea: elegí una valla o alambrada y arrastrá de punta a punta. R / Mayús+R gira el objeto a poner (en los pozos y las posiciones preparadas, los sacos van al frente). Las trincheras se trazan en Caminos › Tipo «Trinchera»."))
	# JUG-156 (C-5): pincel de dispersión.
	objects.add_child(HSeparator.new())
	objects.add_child(_title("Dispersar"))
	objects.add_child(_tool_grid([T.SCATTER]))
	var scatter := VBoxContainer.new()
	objects.add_child(scatter)
	_rule(scatter, func() -> bool: return editor.tool == T.SCATTER)
	scatter.add_child(_field_label("Qué dispersa (podés elegir varios)"))
	_scatter_list = ItemList.new()
	_scatter_list.name = "ScatterList"
	_scatter_list.select_mode = ItemList.SELECT_MULTI
	_scatter_list.allow_search = false
	_scatter_list.custom_minimum_size = Vector2(0, 110)
	for id in _object_ids:
		if not MapEditor.is_fence(id) and not MapEditor.is_earthwork(id):
			_scatter_list.add_item(_definition_name(id))
			_scatter_list.set_item_metadata(_scatter_list.item_count - 1, id)
			if editor.scatter_ids.has(id):
				_scatter_list.select(_scatter_list.item_count - 1, false)
	_scatter_list.multi_selected.connect(func(_index: int, _selected: bool) -> void:
		var ids: Array[String] = []
		for index in _scatter_list.get_selected_items():
			ids.append(str(_scatter_list.get_item_metadata(index)))
		editor.scatter_ids = ids)
	scatter.add_child(_scatter_list)
	_slider_row(scatter, "Densidad (cada 100 m²)", 0.2, 20.0, editor.scatter_density, 0.2,
		func(value: float) -> void: editor.scatter_density = value, "%.1f")
	_slider_row(scatter, "Separación mínima", 0.0, 10.0, editor.scatter_spacing, 0.5,
		func(value: float) -> void: editor.scatter_spacing = value, "%.1f m")
	_slider_row(scatter, "Variación de tamaño", 0.0, 50.0, editor.scatter_size_jitter * 100.0, 5.0,
		func(value: float) -> void: editor.scatter_size_jitter = value / 100.0, "± %d %%")
	var random_yaw := CheckBox.new()
	random_yaw.text = "Giro al azar (si no, el giro de «R»)"
	random_yaw.button_pressed = editor.scatter_random_yaw
	random_yaw.toggled.connect(func(on: bool) -> void: editor.scatter_random_yaw = on)
	scatter.add_child(random_yaw)
	scatter.add_child(_hint("Arrastrá el pincel: llena hasta la densidad sin pisar nada ni los caminos. Mayús al empezar el trazo: saca los de la lista. Un trazo es un deshacer."))
	# JUG-155 (C-4): plantillas propias.
	objects.add_child(HSeparator.new())
	objects.add_child(_title("Plantillas"))
	objects.add_child(_tool_grid([T.PLACE_TEMPLATE]))
	_template_list = ItemList.new()
	_template_list.name = "Templates"
	_template_list.allow_search = false
	_template_list.custom_minimum_size = Vector2(0, 110)
	_template_list.item_selected.connect(func(index: int) -> void:
		editor.choose_template(str(_template_list.get_item_metadata(index))))
	objects.add_child(_template_list)
	var template_buttons := HBoxContainer.new()
	_template_rename = _button("Renombrar", func() -> void:
		var id := _chosen_template_id()
		if not id.is_empty():
			_ask_template_name("rename", str(MapTemplates.load_template(id).get("name", ""))), "Cambia el nombre de la plantilla elegida")
	template_buttons.add_child(_template_rename)
	_template_delete = _button("Borrar", func() -> void:
		var id := _chosen_template_id()
		if not id.is_empty():
			_ask("¿Borrar la plantilla «%s»? No se puede deshacer (los mapas que la usaron no cambian)." % MapTemplates.load_template(id).get("name", id),
				func() -> void: editor.delete_template(id)), "Borra la plantilla elegida (en todos los mapas)")
	_template_delete.add_theme_color_override("font_color", EditorTheme.DANGER)
	template_buttons.add_child(_template_delete)
	objects.add_child(template_buttons)
	objects.add_child(_hint("Para hacer una: elegí objetos (Seleccionar) y «Guardar como plantilla…». Elegí una de la lista y hacé clic en el mapa; R gira, G rejilla. Sirven en cualquier mapa."))
	refresh_templates()
	# Caminos.
	_build_road_section(_section(box, "roads"))
	# Análisis (JUG-152: regla).
	_build_analysis_section(_section(box, "analysis"))
	# Calco (JUG-185: imagen de fondo).
	_build_backdrop_section(_section(box, "backdrop"))
	# Pruebas.
	var tests := _section(box, "tests")
	var play := _button("Probar mapa", func() -> void: editor.play(), "Valida, guarda y abre la partida")
	EditorTheme.accent_button(play)
	tests.add_child(play)
	tests.add_child(_button("Validar el mapa", _show_validation, "Revisa apariciones, objetos y desniveles"))
	_validation_label = _hint("")
	tests.add_child(_validation_label)
	tests.add_child(HSeparator.new())
	tests.add_child(_field_label("Campo guardado (desde la prueba)"))
	_field_info = _hint("")
	tests.add_child(_field_info)
	editor._clear_field_button = _button("Borrar el campo guardado…", _confirm_clear_field,
		"Quita los cráteres, las casas rotas y los escombros guardados desde la prueba")
	tests.add_child(editor._clear_field_button)
	# Pincel: radio y fuerza (terreno, suelo y pasto).
	var brush := VBoxContainer.new()
	brush.name = "Brush"
	box.add_child(brush)
	_rule(brush, func() -> bool: return page != "tests" and page != "backdrop" and editor.uses_brush())
	brush.add_child(HSeparator.new())
	editor._radius_slider = _slider_row(brush, "Radio del pincel", 1.0, 30.0, editor.radius, 0.5,
		func(value: float) -> void: editor.radius = value, "%.1f m")
	editor._strength_slider = _slider_row(brush, "Fuerza", 0.1, 6.0, editor.strength, 0.1,
		func(value: float) -> void: editor.strength = value, "%.1f")
	_build_selection_section(box)
	_build_house_section(box)


func _build_road_section(roads: VBoxContainer) -> void:
	roads.add_child(_hint("Clic pone nodos; clic derecho, Enter o doble clic termina. Las puntas se pegan a otros caminos (uniones). Clic en un nodo lo elige y arrastrándolo se mueve; Ctrl+clic en el camino agrega un nodo; Supr quita el nodo elegido. Con «Seleccionar», un clic en un camino lo elige."))
	roads.add_child(_field_label("Tipo"))
	editor._road_kind_list = _fit(OptionButton.new())
	editor._road_kind_list.add_item("Asfalto")
	editor._road_kind_list.add_item("Tierra")
	# JUG-175 (D386): la trinchera se traza como un camino (puntos, curva, uniones); en la partida, ya cavada.
	editor._road_kind_list.add_item("Trinchera")
	editor._road_kind_list.select(maxi(0, MapEditor.ROAD_KIND_ORDER.find(editor.road_kind)))
	editor._road_kind_list.item_selected.connect(func(index: int) -> void:
		editor.set_road_kind(MapEditor.ROAD_KIND_ORDER[index])
		editor.select_tool(T.ROAD_LINE))
	roads.add_child(editor._road_kind_list)
	var trench_box := VBoxContainer.new()
	trench_box.name = "TrenchControls"
	roads.add_child(trench_box)
	_rule(trench_box, func() -> bool: return editor.road_kind == MapData.Road.KIND_TRENCH)
	# JUG-319 (D633): los dos tipos.
	trench_box.add_child(_field_label("Cómo está cavada"))
	editor._trench_style_list = _fit(OptionButton.new())
	for style_name in TrenchStyle.NAMES:
		editor._trench_style_list.add_item(style_name)
	editor._trench_style_list.select(editor.trench_style)
	editor._trench_style_list.item_selected.connect(editor.set_trench_style)
	trench_box.add_child(editor._trench_style_list)
	# JUG-176 (D389): ancho del fondo y hondura de cada trinchera.
	editor._trench_width_slider = _slider_row(trench_box, "Ancho del fondo", Trench.MIN_WIDTH, Trench.MAX_WIDTH, Trench.WIDTH, 0.1,
		editor.set_trench_width, "%.1f m")
	editor._trench_depth_slider = _slider_row(trench_box, "Hondura", Trench.MIN_DEPTH, Trench.DEPTH, editor.trench_depth, 0.1,
		editor.set_trench_depth, "%.1f m")
	editor._trench_braced_check = CheckBox.new()
	editor._trench_braced_check.text = "Reforzada con tablas y troncos"
	editor._trench_braced_check.button_pressed = editor.trench_braced
	editor._trench_braced_check.tooltip_text = "Las paredes aguantan mucho más las explosiones"
	editor._trench_braced_check.toggled.connect(editor.set_trench_braced)
	trench_box.add_child(editor._trench_braced_check)
	trench_box.add_child(_hint("A mano: despareja, con terrones, charcos y tierra a los dos lados. Con excavadora: curva, lisa y con la tierra amontonada más atrás. En el creador se ve como quedará al probar el mapa. Las que se tocan por la punta (mismo tipo, ancho y hondura) forman una sola; la punta que cae sobre otra se abre a ella (T); las que se cruzan se abren las dos. Se sale trepando por los lados o por las rampas de las puntas. Hondura máxima 1,2 m (de pie se tira por encima del parapeto). Se pega solo a otras trincheras. Los refugios están en Objetos: se pegan a la trinchera más cercana."))
	# Lo de la carpeta (ancho, superficie, banquina, terraplén, puente): no vale para la trinchera.
	var paved := VBoxContainer.new()
	paved.name = "PavedRoadControls"
	roads.add_child(paved)
	_rule(paved, func() -> bool: return editor.road_kind != MapData.Road.KIND_TRENCH)
	roads = paved
	editor._road_width_slider = _slider_row(roads, "Ancho", MapEditor.MIN_ROAD_WIDTH, MapEditor.MAX_ROAD_WIDTH, editor.road_width, 0.5,
		editor.set_road_width, "%.1f m")
	roads.add_child(_field_label("Superficie"))
	editor._road_surface_list = _fit(editor._texture_list("(la del tipo)", func(texture_id: String) -> void:
		editor.set_road_surface(texture_id)
		if editor.tool != T.ROAD_LINE:
			editor.select_tool(T.ROAD_LINE), true))
	roads.add_child(editor._road_surface_list)
	editor._road_shoulder_slider = _slider_row(roads, "Banquina a cada lado", 0.0, MapEditor.MAX_ROAD_SHOULDER, editor.road_shoulder, 0.1,
		editor.set_road_shoulder, "%.1f m")
	roads.add_child(_field_label("Textura de la banquina"))
	editor._road_shoulder_list = _fit(editor._texture_list("(tierra)", func(texture_id: String) -> void:
		editor.set_road_shoulder_texture(texture_id)
		if editor.tool != T.ROAD_LINE:
			editor.select_tool(T.ROAD_LINE), true))
	roads.add_child(editor._road_shoulder_list)
	# JUG-162 (D359): terraplén y desmonte.
	roads.add_child(HSeparator.new())
	roads.add_child(_field_label("Terraplén"))
	editor._road_flatten_check = CheckBox.new()
	# JUG-183: el texto largo se parte en renglones en vez de ensanchar el panel (se salía por la derecha).
	editor._road_flatten_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	editor._road_flatten_check.text = "Nivelar el terreno (terraplén o desmonte)"
	editor._road_flatten_check.button_pressed = editor.road_flatten
	editor._road_flatten_check.toggled.connect(editor.set_road_graded)
	roads.add_child(editor._road_flatten_check)
	editor._road_elevation_slider = _slider_row(roads, "Altura (nodo elegido o todo el camino)", -MapData.Road.MAX_ELEVATION,
		MapData.Road.MAX_ELEVATION, editor.road_elevation, 0.25, editor.set_road_elevation, "%+.2f m")
	editor._road_node_label = _hint("")
	roads.add_child(editor._road_node_label)
	editor._road_slope_slider = _slider_row(roads, "Talud (m de ancho por m de alto)", MapData.Road.MIN_BANK_SLOPE,
		MapData.Road.MAX_BANK_SLOPE, editor.road_bank_slope, 0.25, editor.set_road_bank_slope, "1 : %.2f")
	editor._road_berm_slider = _slider_row(roads, "Corona plana de más a cada lado", 0.0, MapData.Road.MAX_BERM, editor.road_berm, 0.25,
		editor.set_road_berm, "%.2f m")
	editor._road_ditch_check = CheckBox.new()
	# JUG-183: el texto largo se parte en renglones en vez de ensanchar el panel (se salía por la derecha).
	editor._road_ditch_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	editor._road_ditch_check.text = "Cunetas a los costados (donde no hay terraplén)"
	editor._road_ditch_check.button_pressed = editor.road_ditch
	editor._road_ditch_check.toggled.connect(editor.set_road_ditch)
	roads.add_child(editor._road_ditch_check)
	# JUG-163: puente.
	editor._road_bridge_check = CheckBox.new()
	# JUG-183: el texto largo se parte en renglones en vez de ensanchar el panel (se salía por la derecha).
	editor._road_bridge_check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	editor._road_bridge_check.text = "Puente (tramo del nodo elegido, o todo el camino)"
	editor._road_bridge_check.tooltip_text = "Sin tierra debajo: losa, barandas y pilas; el tablero va recto de un estribo al otro"
	editor._road_bridge_check.toggled.connect(editor.set_road_bridge)
	roads.add_child(editor._road_bridge_check)
	roads.add_child(_hint("RePág / AvPág suben o bajan 0,5 m el nodo elegido (o todo el camino; con Mayús, 2 m). Altura positiva: terraplén; negativa: desmonte. La vista previa marca la corona (amarillo) y el pie del talud (naranja)."))
	editor._sync_earth_controls()
	roads = paved.get_parent() as VBoxContainer
	roads.add_child(HSeparator.new())
	editor._road_chosen_label = _hint("Camino elegido: ninguno (clic en un punto amarillo)")
	roads.add_child(editor._road_chosen_label)
	var drafting := HFlowContainer.new()
	roads.add_child(drafting)
	_rule(drafting, func() -> bool: return editor.is_drafting_road())
	drafting.add_child(_button("Terminar", func() -> void: editor.finish_road(), "Termina el camino (Enter)"))
	drafting.add_child(_button("Quitar punto", editor.remove_last_road_point, "Quita el último punto (Retroceso)"))
	drafting.add_child(_button("Cancelar", editor.cancel_road, "Descarta el camino a medio trazar (Esc)"))
	var chosen := HFlowContainer.new()
	roads.add_child(chosen)
	_rule(chosen, func() -> bool: return not editor.chosen_road_id.is_empty() and not editor.is_drafting_road())
	chosen.add_child(_button("Soltar", func() -> void: editor.choose_road(""), "Suelta el camino elegido (Esc)"))
	chosen.add_child(_button("Borrar el camino", func() -> void: editor.delete_road(editor.chosen_road_id),
		"Borra el camino elegido (también Supr con el puntero sobre un camino)"))


## Objeto elegido: giro, altura del edificio, asentar, aplanar y borrar.
func _build_selection_section(box: VBoxContainer) -> void:
	var section := VBoxContainer.new()
	section.name = "Selection"
	box.add_child(section)
	_rule(section, func() -> bool: return page in ["select", "buildings", "objects"])
	section.add_child(HSeparator.new())
	# JUG-154: rejilla.
	var snap_row := HBoxContainer.new()
	section.add_child(snap_row)
	_snap_check = CheckBox.new()
	_snap_check.text = "Rejilla (G)"
	_snap_check.tooltip_text = "Ajusta a la rejilla al colocar, mover, pegar y trazar vallas"
	_snap_check.toggled.connect(func(on: bool) -> void: editor.set_snap(on))
	snap_row.add_child(_snap_check)
	_snap_list = OptionButton.new()
	for size_m in MapEditor.SNAP_SIZES:
		_snap_list.add_item((str(size_m) + " m").replace(".", ","))
	_snap_list.select(MapEditor.SNAP_SIZES.find(editor.snap_size))
	_snap_list.item_selected.connect(func(index: int) -> void: editor.set_snap(editor.snap_enabled, MapEditor.SNAP_SIZES[index]))
	snap_row.add_child(_snap_list)
	var axes_row := HBoxContainer.new()
	section.add_child(axes_row)
	_axes_label = _hint("")
	_axes_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	axes_row.add_child(_axes_label)
	axes_row.add_child(_button("Del elegido", func() -> void: editor.axes_from_selection(),
		"Rejilla, alinear y repartir siguen el giro del objeto elegido (con origen en él)"))
	axes_row.add_child(_button("Del mapa", func() -> void: editor.axes_from_map(), "Vuelve a los ejes del mapa"))
	var paste_row := HBoxContainer.new()
	section.add_child(paste_row)
	_rule(paste_row, func() -> bool: return page == "select")
	_paste_objects = _button("Pegar", func() -> void: editor.paste_selection(editor.map.on_ground(editor.camera.position)),
		"Ctrl+V pega donde está el ratón; este botón, en el centro de la vista")
	paste_row.add_child(_paste_objects)
	_selection_title = _field_label("Nada elegido")
	_selection_title.name = "SelectionTitle"
	_selection_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	section.add_child(_selection_title)
	_rule(_selection_title, func() -> bool: return page == "select" or editor.selected_object() != null)
	var details := VBoxContainer.new()
	section.add_child(details)
	_rule(details, func() -> bool: return editor.selected_object() != null and editor.selection_count() <= 1)
	# JUG-173: variante del modelo (muros, vallas de ladrillo, bloques, sacos, cajas, pozos).
	var variant_row := HBoxContainer.new()
	variant_row.name = "VariantRow"
	section.add_child(variant_row)
	_rule(variant_row, func() -> bool: return not editor.variant_target().is_empty())
	variant_row.add_child(_field_label("Variante"))
	_variant_list = _fit(OptionButton.new())
	_variant_list.name = "VariantList"
	_variant_list.tooltip_text = "Modelo del objeto: «según el objeto» la elige su identificador"
	_variant_list.item_selected.connect(func(index: int) -> void: editor.set_object_variant(index - 1))
	variant_row.add_child(_variant_list)
	# JUG-153: varios elegidos.
	var group := VBoxContainer.new()
	group.name = "Group"
	section.add_child(group)
	_rule(group, func() -> bool: return editor.selection_count() > 1)
	var group_yaw := HBoxContainer.new()
	group_yaw.add_child(_field_label("Girar el grupo"))
	group_yaw.add_child(_button("−15°", func() -> void: editor.rotate_selection(-MapEditor.ROTATE_STEP_DEG), "Mayús+R"))
	group_yaw.add_child(_button("+15°", func() -> void: editor.rotate_selection(MapEditor.ROTATE_STEP_DEG), "R"))
	group_yaw.add_child(_button("90°", func() -> void: editor.rotate_selection(90.0), "Gira el grupo un cuarto de vuelta"))
	group.add_child(group_yaw)
	group.add_child(_hint("Arrastrá uno de los elegidos para mover todo el grupo. Gira alrededor del centro."))
	# JUG-154: alinear y repartir (ejes del mapa).
	group.add_child(_field_label("Alinear y repartir (ejes del mapa)"))
	var align := GridContainer.new()
	align.columns = 3
	for entry in [["X mín", "x", "min"], ["X centro", "x", "center"], ["X máx", "x", "max"],
			["Z mín", "z", "min"], ["Z centro", "z", "center"], ["Z máx", "z", "max"]]:
		var axis := str(entry[1])
		var mode := str(entry[2])
		var align_button := _button(str(entry[0]), func() -> void: editor.align_selection(axis, mode),
			"Pone a todos en el mismo %s (el %s de los elegidos)" % [axis.to_upper(), {"min": "menor", "center": "medio", "max": "mayor"}[mode]])
		align_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		align.add_child(align_button)
	for entry in [["Repartir X", "x"], ["Repartir Z", "z"]]:
		var axis := str(entry[1])
		var spread := _button(str(entry[0]), func() -> void: editor.distribute_selection(axis),
			"Misma distancia entre todos en %s (hacen falta 3 o más)" % axis.to_upper())
		spread.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		align.add_child(spread)
	var same_yaw := _button("Igualar giro", func() -> void: editor.match_selection_rotation(), "Todos con el giro del último elegido")
	same_yaw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	align.add_child(same_yaw)
	group.add_child(align)
	_group_delete = _button("Borrar los elegidos", func() -> void: editor.delete_selection(), "Supr")
	_group_delete.add_theme_color_override("font_color", EditorTheme.DANGER)
	group.add_child(_group_delete)
	# JUG-153: capa, copiar, pegar y duplicar (uno o varios).
	var common := VBoxContainer.new()
	section.add_child(common)
	_rule(common, func() -> bool: return editor.selection_count() > 0)
	var clip_row := HBoxContainer.new()
	clip_row.add_child(_button("Copiar", func() -> void: editor.copy_selection(), "Ctrl+C (sirve para pegar en otro mapa)"))
	clip_row.add_child(_button("Duplicar", func() -> void: editor.duplicate_selection(), "Ctrl+D (copia corrida 4 m)"))
	common.add_child(clip_row)
	common.add_child(_button("Guardar como plantilla…", func() -> void: _ask_template_name("save", ""),
		"Guarda lo elegido con un nombre para ponerlo en cualquier mapa (página Objetos › Plantillas)"))
	# JUG-154: repetir en fila o rejilla.
	common.add_child(_field_label("Repetir en fila o rejilla"))
	var repeat_grid := GridContainer.new()
	repeat_grid.columns = 2
	_repeat_columns = _spin(1.0, 50.0, 1.0, "")
	_repeat_columns.value = 3.0
	_repeat_rows = _spin(1.0, 50.0, 1.0, "")
	_repeat_rows.value = 1.0
	_repeat_dx = _spin(0.5, 200.0, 0.5, " m")
	_repeat_dx.value = 6.0
	_repeat_dz = _spin(0.5, 200.0, 0.5, " m")
	_repeat_dz.value = 6.0
	_repeat_angle = _spin(0.0, 359.0, 15.0, "°")
	for pair in [["Columnas", _repeat_columns], ["Filas", _repeat_rows], ["Separación columnas", _repeat_dx],
			["Separación filas", _repeat_dz], ["Giro de la rejilla", _repeat_angle]]:
		repeat_grid.add_child(_field_label(str(pair[0])))
		repeat_grid.add_child(pair[1])
	common.add_child(repeat_grid)
	_repeat_vary = CheckBox.new()
	_repeat_vary.text = "Variar las casas (otra semilla en cada copia)"
	_repeat_vary.button_pressed = true
	common.add_child(_repeat_vary)
	_repeat_skip = CheckBox.new()
	_repeat_skip.text = "Saltear lugares ocupados"
	_repeat_skip.tooltip_text = "No pone una copia donde pisaría un objeto o una casa que ya está"
	_repeat_skip.button_pressed = true
	common.add_child(_repeat_skip)
	var repeat_row := HBoxContainer.new()
	repeat_row.add_child(_button("Repetir", func() -> void:
		editor.repeat_selection(int(_repeat_columns.value), int(_repeat_rows.value), Vector2(_repeat_dx.value, _repeat_dz.value),
			_repeat_angle.value, _repeat_vary.button_pressed, _repeat_skip.button_pressed), "Copias en rejilla; la selección es la primera celda (un deshacer)"))
	repeat_row.add_child(_button("Giro del elegido", func() -> void:
		var primary := editor.selected_object()
		if primary != null:
			_repeat_angle.value = primary.yaw_degrees, "La rejilla sigue el giro del objeto elegido (por ejemplo, una fila de casas a lo largo de su frente)"))
	common.add_child(repeat_row)
	var yaw_row := HBoxContainer.new()
	yaw_row.add_child(_field_label("Giro"))
	editor._yaw_box = _spin(0.0, 359.0, 1.0, "°")
	editor._yaw_box.value_changed.connect(func(value: float) -> void: editor.set_selected_yaw(value))
	yaw_row.add_child(editor._yaw_box)
	yaw_row.add_child(_button("−15°", func() -> void: editor.rotate_selected(-MapEditor.ROTATE_STEP_DEG), "Mayús+R"))
	yaw_row.add_child(_button("+15°", func() -> void: editor.rotate_selected(MapEditor.ROTATE_STEP_DEG), "R"))
	details.add_child(yaw_row)
	var building := VBoxContainer.new()
	details.add_child(building)
	_rule(building, func() -> bool: return editor.selected_building() != null)
	var height_row := HBoxContainer.new()
	height_row.add_child(_field_label("Altura de la base"))
	editor._height_box = _spin(-200.0, 400.0, MapEditor.HEIGHT_SNAP, " m")
	editor._height_box.value_changed.connect(func(value: float) -> void: editor.set_selected_height(value))
	height_row.add_child(editor._height_box)
	building.add_child(height_row)
	building.add_child(_hint("También con los ejes: flecha verde (altura, Mayús: fino) y anillo (giro)."))
	building.add_child(_button("Asentar en el terreno", editor.reseat_selected, "Mueve la casa a la altura del terreno"))
	building.add_child(_hint("Asentar: mueve la casa hasta el terreno de debajo. No cambia el terreno."))
	building.add_child(_button("Aplanar el terreno bajo la casa", func() -> void:
		if not editor.flatten_under_selected():
			editor._say("Elegí una casa (Seleccionar) para aplanar bajo ella."), "Cambia el terreno, no la casa (con deshacer)"))
	building.add_child(_hint("Aplanar: deja a nivel el terreno bajo la casa, a la altura de su entrada. No mueve la casa."))
	var layer_row := HBoxContainer.new()
	layer_row.add_child(_field_label("Capa"))
	_layer_list = _fit(OptionButton.new())
	_layer_list.tooltip_text = "Pasa el objeto a otra capa de cosas (con deshacer)"
	_layer_list.item_selected.connect(func(index: int) -> void: editor.move_selected_to_layer(str(_layer_list.get_item_metadata(index))))
	layer_row.add_child(_layer_list)
	common.add_child(layer_row)
	var delete := _button("Borrar el objeto", func() -> void: editor.delete_selected(), "Supr")
	delete.add_theme_color_override("font_color", EditorTheme.DANGER)
	details.add_child(delete)


## Casa: la elegida o la próxima (semilla, estilo, plantas, estado y texturas). La bodega usa la semilla.
func _build_house_section(box: VBoxContainer) -> void:
	var section := VBoxContainer.new()
	section.name = "House"
	box.add_child(section)
	var placing_house := func() -> bool:
		return page == "buildings" and editor.tool == T.PLACE_OBJECT and editor.selected_house() == null \
			and editor.object_definition_id == MapObjectCatalog.HOUSE_ID
	var placing_cellar := func() -> bool:
		var definition := MapObjectCatalog.get_definition(editor.object_definition_id)
		return page == "buildings" and editor.tool == T.PLACE_OBJECT and definition != null 			and (definition.kind == "cellar" or definition.kind == "outbuilding")
	var house_context := func() -> bool:
		return placing_house.call() or (page in ["select", "buildings"] and editor.selected_house() != null)
	_rule(section, func() -> bool: return house_context.call() or placing_cellar.call())
	section.add_child(HSeparator.new())
	_house_title = _field_label("Próxima casa")
	section.add_child(_house_title)
	var seed_row := HBoxContainer.new()
	seed_row.add_child(_field_label("Semilla"))
	editor._seed_box = _spin(0, MapEditor.MAX_HOUSE_SEED, 1, "")
	editor._seed_box.value = editor.house_seed
	editor._seed_box.value_changed.connect(func(value: float) -> void:
		editor.house_seed = int(value)
		if editor.selected_house() != null:
			editor.set_house_param("seed", editor.house_seed))
	seed_row.add_child(editor._seed_box)
	seed_row.add_child(_button("Al azar", func() -> void: editor._seed_box.value = randi_range(0, MapEditor.MAX_HOUSE_SEED),
		"Otra semilla al azar"))
	section.add_child(seed_row)
	var house_only := VBoxContainer.new()
	section.add_child(house_only)
	_rule(house_only, house_context)
	house_only.add_child(_field_label("Estilo"))
	editor._style_list = _fit(OptionButton.new())
	for style in MapObjectBuilder.HOUSE_STYLES:
		editor._style_list.add_item(MapEditor.HOUSE_STYLE_NAMES.get(style, style))
		editor._style_list.set_item_metadata(editor._style_list.item_count - 1, style)
	MapEditor._select_texture(editor._style_list, editor.house_style)
	editor._style_list.item_selected.connect(func(index: int) -> void:
		editor.house_style = str(editor._style_list.get_item_metadata(index))
		if editor.selected_house() != null:
			editor.set_house_param("style", editor.house_style))
	house_only.add_child(editor._style_list)
	var state_row := HBoxContainer.new()
	var floors_box := VBoxContainer.new()
	floors_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	floors_box.add_child(_field_label("Plantas"))
	editor._floors_list = _fit(OptionButton.new())
	for name_text in MapEditor.HOUSE_FLOOR_NAMES:
		editor._floors_list.add_item(name_text)
	editor._floors_list.select(editor.house_floors - 1)
	editor._floors_list.item_selected.connect(func(index: int) -> void: editor.set_house_floors(index + 1))
	floors_box.add_child(editor._floors_list)
	state_row.add_child(floors_box)
	var damage_box := VBoxContainer.new()
	damage_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	damage_box.add_child(_field_label("Estado"))
	editor._damage_list = _fit(OptionButton.new())
	for damage: String in MapEditor.HOUSE_DAMAGE_NAMES:
		editor._damage_list.add_item(MapEditor.HOUSE_DAMAGE_NAMES[damage])
		editor._damage_list.set_item_metadata(editor._damage_list.item_count - 1, damage)
	MapEditor._select_texture(editor._damage_list, editor.house_damage)
	editor._damage_list.item_selected.connect(func(index: int) -> void:
		editor.set_house_damage(str(editor._damage_list.get_item_metadata(index))))
	damage_box.add_child(editor._damage_list)
	state_row.add_child(damage_box)
	house_only.add_child(state_row)
	# JUG-172 (D369): tipo de casa (solo las de una planta).
	house_only.add_child(_field_label("Tipo (dos plantas: la de siempre o la cuadrada)"))
	editor._type_list = _fit(OptionButton.new())
	for kind: String in MapEditor.HOUSE_TYPE_NAMES:
		editor._type_list.add_item(MapEditor.HOUSE_TYPE_NAMES[kind])
		editor._type_list.set_item_metadata(editor._type_list.item_count - 1, kind)
	MapEditor._select_texture(editor._type_list, editor.house_type)
	editor._type_list.item_selected.connect(func(index: int) -> void:
		editor.set_house_type(str(editor._type_list.get_item_metadata(index))))
	house_only.add_child(editor._type_list)
	house_only.add_child(_field_label("Paredes (todas)"))
	editor._wall_list = _fit(editor._texture_list(MapEditor.NO_TEXTURE_LABEL, func(texture_id: String) -> void:
		editor.set_wall_texture(texture_id)))
	house_only.add_child(editor._wall_list)
	house_only.add_child(_field_label("Suelo de la casa"))
	editor._floor_list = _fit(editor._texture_list(MapEditor.NO_TEXTURE_LABEL, func(texture_id: String) -> void:
		editor.set_floor_texture(texture_id)))
	house_only.add_child(editor._floor_list)
	house_only.add_child(_hint("Una pared sola: Pincel › Pintar pared (0)."))


## JUG-154: la rejilla cambió (tecla G o controles).
func on_snap_changed() -> void:
	if _snap_check != null:
		_snap_check.set_pressed_no_signal(editor.snap_enabled)
		_snap_list.select(MapEditor.SNAP_SIZES.find(editor.snap_size))
	if _axes_label != null:
		_axes_label.text = "Ejes: de un objeto (giro %d°)" % roundi(editor.snap_yaw) if editor.uses_object_axes() else "Ejes: del mapa"


## JUG-155: lista de plantillas (marca la elegida).
func refresh_templates() -> void:
	if _template_list == null:
		return
	_template_list.clear()
	for entry in MapTemplates.list():
		_template_list.add_item("%s  ·  %d" % [entry["name"], entry["count"]])
		_template_list.set_item_metadata(_template_list.item_count - 1, entry["template_id"])
		if entry["template_id"] == editor.template_id_chosen:
			_template_list.select(_template_list.item_count - 1)
	var none := _template_list.item_count == 0
	if none:
		_template_list.add_item("(todavía no hay plantillas)")
		_template_list.set_item_disabled(0, true)
		_template_list.set_item_selectable(0, false)
	_template_rename.disabled = _chosen_template_id().is_empty()
	_template_delete.disabled = _chosen_template_id().is_empty()


func _chosen_template_id() -> String:
	var picked := _template_list.get_selected_items()
	if picked.is_empty():
		return ""
	var value: Variant = _template_list.get_item_metadata(picked[0])
	return str(value) if value != null else ""


## Pide el nombre para guardar la selección como plantilla («save») o renombrar la elegida («rename»).
func _ask_template_name(mode: String, current: String) -> void:
	if _template_dialog == null:
		_template_dialog = ConfirmationDialog.new()
		_template_dialog.cancel_button_text = "Cancelar"
		_template_name = LineEdit.new()
		_template_name.placeholder_text = "Nombre (por ejemplo: Granja con galpón)"
		_template_dialog.add_child(_template_name)
		_template_dialog.register_text_enter(_template_name)
		_template_dialog.confirmed.connect(func() -> void:
			if _template_mode == "save":
				editor.save_selection_as_template(_template_name.text)
			else:
				editor.rename_template(_chosen_template_id(), _template_name.text))
		_root.add_child(_template_dialog)
	_template_mode = mode
	_template_dialog.title = "Guardar como plantilla" if mode == "save" else "Renombrar plantilla"
	_template_dialog.ok_button_text = "Guardar" if mode == "save" else "Renombrar"
	_template_name.text = current
	_template_dialog.popup_centered(Vector2i(360, 100))
	_template_name.grab_focus()
	_template_name.select_all()


## JUG-153: caja de selección en pantalla (Rect2() la oculta).
func show_select_box(rect: Rect2) -> void:
	if _select_box == null:
		_select_box = Panel.new()
		_select_box.name = "SelectBox"
		_select_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(EditorTheme.ACCENT, 0.12)
		style.border_color = EditorTheme.ACCENT
		style.set_border_width_all(1)
		_select_box.add_theme_stylebox_override("panel", style)
		_root.add_child(_select_box)
	_select_box.visible = rect.size.length() >= MapEditor.BOX_MIN_PX
	_select_box.position = rect.position
	_select_box.size = rect.size


## JUG-152 (C-1): regla. Los datos se actualizan con cada punto y con el ratón.
func _build_analysis_section(analysis: VBoxContainer) -> void:
	analysis.add_child(_tool_grid([T.MEASURE, T.VIEWSHED, T.COVER]))
	var measure := VBoxContainer.new()
	analysis.add_child(measure)
	_rule(measure, func() -> bool: return editor.tool == T.MEASURE)
	_measure_info = Label.new()
	_measure_info.name = "MeasureInfo"
	_measure_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	measure.add_child(_measure_info)
	measure.add_child(_button("Borrar la medida", func() -> void: editor.ruler.clear(), "Esc"))
	measure.add_child(_hint("Clic: punto. Doble clic, clic derecho o Enter: terminar. Retroceso: quitar el último punto. La medida no se guarda en el mapa."))
	editor.ruler.changed.connect(refresh_measure)
	refresh_measure()
	_build_viewshed_section(analysis)
	_build_cover_section(analysis)


## JUG-166 (C-10, D363): mapa de cobertura: postura, alcance, leyenda con lo que hay de cada clase.
func _build_cover_section(analysis: VBoxContainer) -> void:
	var cover := VBoxContainer.new()
	cover.name = "CoverMap"
	analysis.add_child(cover)
	_rule(cover, func() -> bool: return editor.tool == T.COVER)
	var stances: Array[String] = ["Parado", "Agachado", "Acostado"]
	var stance_ids: Array[int] = [Posture.Stance.STANDING, Posture.Stance.CROUCHED, Posture.Stance.PRONE]
	cover.add_child(_field_label("El soldado que se cubre"))
	var stance := _fit(OptionButton.new())
	for text in stances:
		stance.add_item(text)
	stance.select(stance_ids.find(editor.cover_map.stance))
	stance.item_selected.connect(func(index: int) -> void:
		editor.cover_map.stance = stance_ids[index]
		editor.request_cover())
	cover.add_child(stance)
	_slider_row(cover, "Alcance", MapCoverMap.MIN_RANGE, MapCoverMap.MAX_RANGE, editor.cover_map.range_m, 5.0,
		func(value: float) -> void:
			editor.cover_map.range_m = value
			editor.request_cover(), "%d m")
	_cover_legend.clear()
	for kind: int in [MapCoverMap.COVERED, MapCoverMap.SIDE, MapCoverMap.CONCEALED, MapCoverMap.OPEN]:
		var row := HBoxContainer.new()
		var swatch := ColorRect.new()
		swatch.color = Color(MapCoverMap.CLASS_COLORS[kind], 1.0)
		swatch.custom_minimum_size = Vector2(14, 14)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		cover.add_child(row)
		_cover_legend[kind] = label
	_cover_hover = Label.new()
	_cover_hover.name = "CoverHover"
	_cover_hover.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cover.add_child(_cover_hover)
	var buttons := HBoxContainer.new()
	buttons.add_child(_button("Recalcular", func() -> void: editor.compute_cover(), "Vuelve a calcular ya"))
	buttons.add_child(_button("Quitar", func() -> void: editor.clear_cover(), "Clic derecho o Esc"))
	cover.add_child(buttons)
	cover.add_child(_hint("Clic en el mapa: calcula alrededor. Para cada casilla, 8 direcciones: la línea del pecho del soldado a un tirador parado a %d m, mirada en sus primeros %d m, como el tiro del juego: lo macizo (terreno, casas, muros, sacos, troncos) protege; las vallas y paredes finas solo tapan (las balas pasan). El pasto alto no cuenta. Cubierto: %d lados o más (trinchera, cráter, interior). Queda hasta «Quitar» y se recalcula al cambiar el mapa; no se guarda." % [roundi(MapCoverMap.THREAT_DISTANCE), roundi(MapCoverMap.REACH), MapCoverMap.COVERED_MIN]))
	editor.cover_map.changed.connect(refresh_cover)
	refresh_cover()


func refresh_cover() -> void:
	if _cover_legend.is_empty():
		return
	var cover: MapCoverMap = editor.cover_map
	for kind: int in _cover_legend:
		var label: Label = _cover_legend[kind]
		label.text = str(MapCoverMap.CLASS_NAMES[kind]) if not cover.is_active() or cover.total_cells() == 0 \
			else "%s: %d %%" % [MapCoverMap.CLASS_NAMES[kind], roundi(cover.fraction(kind) * 100.0)]
	if _cover_hover != null and not cover.is_active():
		_cover_hover.text = "Hacé clic en el mapa para calcular la cobertura alrededor."


## Lo que hay en la casilla bajo el puntero (lo pide el creador en cada paso).
func show_cover_hover(text: String) -> void:
	if _cover_hover != null and editor.cover_map.is_active():
		_cover_hover.text = text if not text.is_empty() else "Pasá el puntero por la zona pintada."


## JUG-161 (C-8, D358): ajustes del sello de relieve.
func _build_stamp_section(terrain: Control) -> void:
	var stamp := VBoxContainer.new()
	stamp.name = "Stamp"
	terrain.add_child(stamp)
	_rule(stamp, func() -> bool: return editor.tool == T.STAMP)
	stamp.add_child(_field_label("Forma"))
	_stamp_shape = _fit(OptionButton.new())
	for name in TerrainStamp.SHAPE_NAMES:
		_stamp_shape.add_item(name)
	_stamp_shape.select(editor.stamp_shape)
	_stamp_shape.item_selected.connect(func(index: int) -> void:
		editor.stamp_shape = index
		_stamp_height_label.text = "Profundidad" if TerrainStamp.sign_of(index) < 0.0 else "Alto")
	stamp.add_child(_stamp_shape)
	_slider_row(stamp, "Ancho", TerrainStamp.MIN_SIZE, TerrainStamp.MAX_SIZE, editor.stamp_size.x, 1.0,
		func(value: float) -> void: editor.stamp_size.x = value, "%d m")
	_slider_row(stamp, "Largo", TerrainStamp.MIN_SIZE, TerrainStamp.MAX_SIZE, editor.stamp_size.y, 1.0,
		func(value: float) -> void: editor.stamp_size.y = value, "%d m")
	var height_slider := _slider_row(stamp, "Alto", 0.25, TerrainStamp.MAX_HEIGHT, editor.stamp_height, 0.25,
		func(value: float) -> void: editor.stamp_height = value, "%.2f m")
	_stamp_height_label = _row_label_of(height_slider)
	_slider_row(stamp, "Talud (borde suave)", 5.0, 100.0, editor.stamp_soft * 100.0, 5.0,
		func(value: float) -> void: editor.stamp_soft = value / 100.0, "%d %%")
	stamp.add_child(_hint("Clic pone el sello (se suma al terreno; un deshacer). R / Mayús+R gira 15°, G ajusta a la rejilla. Meseta, terraplén y zanja tienen la parte de arriba o el fondo plano: el contorno naranja marca dónde empieza el talud. Las casas y objetos siguen al terreno."))


## JUG-164 (C-9, D361): ajustes de la parcela.
func _build_plot_section(parent: Control) -> void:
	var plot := VBoxContainer.new()
	plot.name = "Plot"
	parent.add_child(plot)
	_rule(plot, func() -> bool: return editor.tool == T.PLOT)
	_slider_row(plot, "Ancho (frente a la calle)", MapEditor.PLOT_MIN_WIDTH, MapEditor.PLOT_MAX_WIDTH, editor.plot_width,
		MapEditor.PLOT_PIECE, func(value: float) -> void: editor.plot_width = value, "%d m")
	_slider_row(plot, "Fondo", MapEditor.PLOT_MIN_DEPTH, MapEditor.PLOT_MAX_DEPTH, editor.plot_depth, MapEditor.PLOT_PIECE,
		func(value: float) -> void: editor.plot_depth = value, "%d m")
	_slider_row(plot, "Casa detrás de la valla", MapEditor.PLOT_MIN_SETBACK, MapEditor.PLOT_MAX_SETBACK, editor.plot_setback, 0.5,
		func(value: float) -> void: editor.plot_setback = value, "%.1f m")
	plot.add_child(_field_label("Valla"))
	var fences := _fit(OptionButton.new())
	for id in MapEditor.PLOT_FENCES:
		fences.add_item(_definition_name(id))
	fences.select(maxi(MapEditor.PLOT_FENCES.find(editor.plot_fence), 0))
	fences.item_selected.connect(func(index: int) -> void: editor.plot_fence = MapEditor.PLOT_FENCES[index])
	plot.add_child(fences)
	plot.add_child(_field_label("Portón"))
	var gate := _fit(OptionButton.new())
	for text in MapEditor.GATE_MODE_NAMES:
		gate.add_item(text)
	gate.select(editor.plot_gate_mode)
	gate.item_selected.connect(func(index: int) -> void: editor.plot_gate_mode = index)
	plot.add_child(gate)
	var mirror := CheckBox.new()
	mirror.text = "Espejar (casa a la derecha, portón a la izquierda)"
	mirror.button_pressed = editor.plot_mirror
	mirror.toggled.connect(func(on: bool) -> void: editor.plot_mirror = on)
	plot.add_child(mirror)
	plot.add_child(_field_label("Anexos"))
	for id in MapEditor.PLOT_ANNEXES:
		var check := CheckBox.new()
		check.text = _definition_name(id)
		check.button_pressed = bool(editor.plot_annexes.get(id, false))
		check.toggled.connect(func(on: bool) -> void: editor.plot_annexes[id] = on)
		plot.add_child(check)
	plot.add_child(_field_label("Además"))
	var extras: Array = [["Pintar patio de tierra y huerta arada", "plot_paint"], ["Frutales", "plot_fruit"],
		["Aplanar el patio (en ladera)", "plot_flatten"], ["Quitar árboles y cosas chicas que estorban", "plot_clear"]]
	for pair: Array in extras:
		var check := CheckBox.new()
		var property: String = pair[1]
		check.text = pair[0]
		check.button_pressed = bool(editor.get(property))
		check.toggled.connect(func(on: bool) -> void: editor.set(property, on))
		plot.add_child(check)
	# JUG-165: calle con casas.
	plot.add_child(HSeparator.new())
	var street := CheckBox.new()
	street.name = "PlotStreet"
	street.text = "Calle con casas"
	street.button_pressed = editor.plot_street
	plot.add_child(street)
	var street_box := VBoxContainer.new()
	street_box.visible = editor.plot_street
	plot.add_child(street_box)
	street.toggled.connect(func(on: bool) -> void:
		editor.plot_street = on
		street_box.visible = on)
	var both := CheckBox.new()
	both.text = "Parcelas a los dos lados"
	both.button_pressed = editor.plot_both_sides
	both.toggled.connect(func(on: bool) -> void: editor.plot_both_sides = on)
	street_box.add_child(both)
	var lay := CheckBox.new()
	lay.text = "Trazar un camino de tierra (al arrastrar)"
	lay.button_pressed = editor.plot_street_road
	lay.toggled.connect(func(on: bool) -> void: editor.plot_street_road = on)
	street_box.add_child(lay)
	_slider_row(street_box, "Ancho de la calle (valla a valla)", MapEditor.PLOT_STREET_MIN, MapEditor.PLOT_STREET_MAX, editor.plot_street_width, 1.0,
		func(value: float) -> void: editor.plot_street_width = value, "%d m")
	street_box.add_child(_hint("Arrastrá a lo largo de la calle: parcelas en fila con el frente a la calle, la casa alternando de lado. O hacé clic sobre un camino que ya está: parcelas a lo largo de él (sigue las curvas; donde se pisarían, se saltean). Un solo deshacer."))
	plot.add_child(_hint("Clic pone de una vez la valla con el portón, la casa (estilo, plantas y estado de arriba; semilla según el lugar) con la fachada a la calle, los anexos alineados detrás, frutales, patio y huerta. La calle queda del lado del portón; R / Mayús+R gira 15°. Lo que ya había se respeta: no se pisan casas, muros, vallas ni caminos (la valla deja el hueco); árboles y cajas se quitan si está marcado. Un solo deshacer. Lo que no entra se avisa."))


## La etiqueta del renglón de un deslizador hecho con `_slider_row`.
func _row_label_of(slider: HSlider) -> Label:
	var parent := slider.get_parent()
	var index := parent.get_children().find(slider)
	for k in range(index - 1, -1, -1):
		var row := parent.get_child(k)
		if row is HBoxContainer and row.get_child_count() > 0 and row.get_child(0) is Label:
			return row.get_child(0) as Label
	return Label.new()


## JUG-160 (C-7, D357): ajustes y resumen de la línea de visión.
func _build_viewshed_section(analysis: VBoxContainer) -> void:
	var sight := VBoxContainer.new()
	sight.name = "Viewshed"
	analysis.add_child(sight)
	_rule(sight, func() -> bool: return editor.tool == T.VIEWSHED)
	var stances: Array[String] = ["Parado", "Agachado", "Acostado"]
	var stance_ids: Array[int] = [Posture.Stance.STANDING, Posture.Stance.CROUCHED, Posture.Stance.PRONE]
	sight.add_child(_field_label("El que mira"))
	_viewshed_observer = _fit(OptionButton.new())
	for text in stances:
		_viewshed_observer.add_item(text)
	_viewshed_observer.select(stance_ids.find(editor.viewshed.observer_stance))
	_viewshed_observer.item_selected.connect(func(index: int) -> void:
		editor.viewshed.observer_stance = stance_ids[index]
		editor.viewshed.set_observer(editor.viewshed.observer)
		editor.request_viewshed())
	sight.add_child(_viewshed_observer)
	sight.add_child(_field_label("A quién busca"))
	_viewshed_target = _fit(OptionButton.new())
	for text in stances:
		_viewshed_target.add_item("Un soldado " + text.to_lower())
	_viewshed_target.select(stance_ids.find(editor.viewshed.target_stance))
	_viewshed_target.item_selected.connect(func(index: int) -> void:
		editor.viewshed.target_stance = stance_ids[index]
		editor.request_viewshed())
	sight.add_child(_viewshed_target)
	_viewshed_range = _slider_row(sight, "Alcance", 10.0, MapViewshed.MAX_RANGE, editor.viewshed.range_m, 5.0,
		func(value: float) -> void:
			editor.viewshed.range_m = value
			editor.request_viewshed(), "%d m")
	var extra_row := HBoxContainer.new()
	var extra_label := _field_label("Altura extra de los ojos")
	extra_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extra_row.add_child(extra_label)
	_viewshed_extra = _spin(0.0, 30.0, 0.5, " m")
	_viewshed_extra.tooltip_text = "Por ejemplo 3 m para una ventana de primer piso"
	_viewshed_extra.set_value_no_signal(editor.viewshed.extra_height)
	_viewshed_extra.value_changed.connect(func(value: float) -> void:
		editor.viewshed.extra_height = value
		editor.viewshed.set_observer(editor.viewshed.observer)
		editor.request_viewshed())
	extra_row.add_child(_viewshed_extra)
	sight.add_child(extra_row)
	_viewshed_info = Label.new()
	_viewshed_info.name = "ViewshedInfo"
	_viewshed_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sight.add_child(_viewshed_info)
	var buttons := HBoxContainer.new()
	buttons.add_child(_button("Recalcular", func() -> void: editor.compute_viewshed(), "Vuelve a calcular ya"))
	buttons.add_child(_button("Quitar", func() -> void: editor.clear_viewshed(), "Clic derecho o Esc"))
	sight.add_child(buttons)
	sight.add_child(_hint("Verde: un soldado ahí sería visto; rojo: no. Misma regla que la vista del juego (ojos → pecho o cabeza; tapan terreno, casas y objetos; el pasto no tapa). Los soldados ven hasta %d m; más alcance sirve para planear. Mira los 360°. Queda dibujada hasta «Quitar» y se recalcula al cambiar el mapa; no se guarda." % roundi(PerceptionService.VIEW_RANGE)))
	editor.viewshed.changed.connect(refresh_viewshed)
	refresh_viewshed()


func refresh_viewshed() -> void:
	if _viewshed_info == null:
		return
	var shed: MapViewshed = editor.viewshed
	if not shed.is_active():
		_viewshed_info.text = "Hacé clic en el mapa para poner al que mira."
		return
	_viewshed_info.text = "Ve el %d %% (%d de %d casillas de %s) hasta %s." % [roundi(shed.visible_fraction() * 100.0), shed.seen_count,
		shed.seen_count + shed.hidden_count, MapRuler.meters(shed.step), MapRuler.meters(shed.range_m)]


func refresh_measure() -> void:
	if _measure_info == null:
		return
	_measure_info.text = measure_text(editor.ruler.summary(true))


## Texto de los datos de la regla.
static func measure_text(info: Dictionary) -> String:
	var segments: Array[float] = info["segments"]
	if segments.is_empty():
		return "Hacé clic en el mapa para empezar a medir."
	var lines: Array[String] = []
	lines.append("Largo: %s (sobre el terreno %s)" % [MapRuler.meters(info["horizontal"]), MapRuler.meters(info["surface"])])
	var rise: float = info["rise"]
	lines.append("Desnivel: %s%s · sube %s, baja %s" % ["+" if rise >= 0.0 else "−", MapRuler.meters(absf(rise)),
		MapRuler.meters(info["climb"]), MapRuler.meters(info["descent"])])
	lines.append("Pendiente más fuerte: %d %%" % roundi(info["max_slope"]))
	if segments.size() > 1:
		var parts: Array[String] = []
		for length in segments:
			parts.append(MapRuler.meters(length))
		lines.append("Tramos: " + " + ".join(parts))
	return "\n".join(lines)


## JUG-151: cubo de pintura (suelo o pasto alto; contiguo, todo el mapa o rectángulo).
func _build_bucket_section(bucket: VBoxContainer) -> void:
	bucket.add_child(_field_label("Rellena"))
	var target := _fit(OptionButton.new())
	target.add_item("Suelo (textura)")
	target.add_item("Pasto alto (densidad)")
	target.select(editor.fill_target)
	target.item_selected.connect(func(index: int) -> void:
		editor.fill_target = index
		_refresh_rules()
		refresh_layers())
	bucket.add_child(target)
	bucket.add_child(_field_label("Modo"))
	var mode := _fit(OptionButton.new())
	mode.add_item("Relleno contiguo (desde el clic)")
	mode.add_item("Todo el mapa (lo parecido)")
	mode.add_item("Rectángulo (arrastrar)")
	mode.select(editor.fill_mode)
	mode.item_selected.connect(func(index: int) -> void:
		editor.fill_mode = index as MapEditor.FillMode
		_refresh_rules())
	bucket.add_child(mode)
	var ground := VBoxContainer.new()
	bucket.add_child(ground)
	_rule(ground, func() -> bool: return editor.fill_target == MapEditor.FILL_GROUND)
	ground.add_child(_field_label("Material"))
	_fill_list = _fit(editor._texture_list("(elige una textura)", func(texture_id: String) -> void:
		editor.fill_texture = texture_id, true))
	ground.add_child(_fill_list)
	var grass := VBoxContainer.new()
	bucket.add_child(grass)
	_rule(grass, func() -> bool: return editor.fill_target == MapEditor.FILL_GRASS)
	_slider_row(grass, "Densidad del pasto", 0.0, 100.0, editor.fill_grass * 100.0, 5.0,
		func(value: float) -> void: editor.fill_grass = value / 100.0, "%d %%")
	var tolerance := VBoxContainer.new()
	bucket.add_child(tolerance)
	_rule(tolerance, func() -> bool: return editor.fill_mode != MapEditor.FillMode.RECT)
	_slider_row(tolerance, "Tolerancia", 0.0, 100.0, editor.fill_tolerance * 100.0, 1.0,
		func(value: float) -> void: editor.fill_tolerance = value / 100.0, "%d %%")
	bucket.add_child(_hint("Contiguo: rellena desde el clic lo que se parece al suelo (o al pasto) de ahí, hasta donde cambia más que la tolerancia. Todo el mapa: lo parecido en cualquier lado. Un clic es un deshacer."))


## JUG-157/158 (C-6, D354, D355): reglas del pintado automático (agregar, sacar, reordenar), botón para
## todo el mapa y pincel «Auto».
func _build_auto_paint(paint: Control) -> void:
	var auto := VBoxContainer.new()
	auto.name = "AutoPaint"
	paint.add_child(auto)
	_rule(auto, func() -> bool: return editor.tool == T.AUTO_PAINT)
	auto.add_child(_field_label("Reglas (la de más abajo manda donde se pisan)"))
	_auto_rules_box = VBoxContainer.new()
	auto.add_child(_auto_rules_box)
	rebuild_auto_rules()
	auto.add_child(_button("+ Regla", func() -> void: editor.add_auto_rule(), "Agrega una regla al final (hasta %d)" % MapEditor.MAX_AUTO_RULES))
	var keep := CheckBox.new()
	keep.text = "No tocar lo pintado a mano"
	keep.button_pressed = editor.auto_keep_painted
	keep.toggled.connect(func(on: bool) -> void: editor.auto_keep_painted = on)
	auto.add_child(keep)
	auto.add_child(_button("Aplicar a todo el mapa", func() -> void: editor.auto_paint_map(),
		"Pinta el suelo (y el pasto, si una regla lo pide) de todo el mapa según las reglas (un deshacer)"))
	auto.add_child(_hint("Con el pincel «Auto» las reglas se aplican solo donde arrastrás. Después corregí pintando encima con «Suelo» (P). Hasta 4 texturas por mapa. Irregular: corre el borde al azar (siempre igual en el mismo lugar)."))


## Vuelve a armar los controles de las reglas (al agregar, sacar o mover una).
func rebuild_auto_rules() -> void:
	if _auto_rules_box == null:
		return
	for child in _auto_rules_box.get_children():
		_auto_rules_box.remove_child(child)
		child.queue_free()
	_auto_rows.clear()
	for k in editor.auto_rules.size():
		var rule: Dictionary = editor.auto_rules[k]
		var card := VBoxContainer.new()
		if k > 0:
			card.add_child(HSeparator.new())
		var head := HBoxContainer.new()
		var enabled := CheckBox.new()
		enabled.text = "%d" % (k + 1)
		enabled.button_pressed = bool(rule.get("enabled", false))
		enabled.toggled.connect(func(on: bool) -> void: editor.set_auto_rule(k, "enabled", on))
		head.add_child(enabled)
		var texture := _fit(editor._texture_list("(sin textura)", func(texture_id: String) -> void:
			editor.set_auto_rule(k, "texture", texture_id), true))
		MapEditor._select_texture(texture, str(rule.get("texture", "")))
		head.add_child(texture)
		var up := _icon_button("up", "Subir (manda menos)")
		up.disabled = k == 0
		up.pressed.connect(func() -> void: editor.move_auto_rule(k, -1))
		head.add_child(up)
		var down := _icon_button("down", "Bajar (manda más)")
		down.disabled = k == editor.auto_rules.size() - 1
		down.pressed.connect(func() -> void: editor.move_auto_rule(k, 1))
		head.add_child(down)
		var trash := _icon_button("trash", "Sacar la regla")
		trash.pressed.connect(func() -> void: editor.remove_auto_rule(k))
		head.add_child(trash)
		card.add_child(head)
		var mode := _fit(OptionButton.new())
		for name in MapEditor.AUTO_MODE_NAMES:
			mode.add_item(name)
		mode.select(int(rule.get("mode", 0)))
		card.add_child(mode)
		var when := HBoxContainer.new()
		var value := _spin(-50.0, 200.0, 0.5, "")
		value.set_value_no_signal(float(rule.get("value", 0.0)))
		value.value_changed.connect(func(number: float) -> void: editor.set_auto_rule(k, "value", number))
		value.tooltip_text = "Grados (pendiente) o metros (altura, distancia)"
		when.add_child(value)
		var blend := _spin(0.0, 30.0, 0.5, "")
		blend.prefix = "±"
		blend.set_value_no_signal(float(rule.get("blend", 0.0)))
		blend.value_changed.connect(func(number: float) -> void: editor.set_auto_rule(k, "blend", number))
		blend.tooltip_text = "Suavidad del borde (misma unidad)"
		when.add_child(blend)
		var rough := _spin(0.0, 30.0, 0.5, "")
		rough.prefix = "~"
		rough.set_value_no_signal(float(rule.get("rough", 0.0)))
		rough.value_changed.connect(func(number: float) -> void: editor.set_auto_rule(k, "rough", number))
		rough.tooltip_text = "Borde irregular: cuánto se corre al azar (misma unidad; 0 = recto)"
		when.add_child(rough)
		card.add_child(when)
		var unit := func(index: int) -> void:
			var suffix := "°" if MapEditor.is_slope_mode(index) else " m"
			value.suffix = suffix
			blend.suffix = suffix
			rough.suffix = suffix
		unit.call(mode.selected)
		mode.item_selected.connect(func(index: int) -> void:
			editor.set_auto_rule(k, "mode", index)
			unit.call(index))
		var grass_row := HBoxContainer.new()
		var grass_on := CheckBox.new()
		grass_on.text = "Pasto alto"
		grass_on.tooltip_text = "Donde se cumple la regla, lleva el pasto alto a esta densidad"
		var goal := float(rule.get("grass", -1.0))
		grass_on.button_pressed = goal >= 0.0
		grass_row.add_child(grass_on)
		var grass := _spin(0.0, 100.0, 5.0, " %")
		grass.set_value_no_signal(roundf(maxf(goal, 0.0) * 100.0) if goal >= 0.0 else 60.0)
		grass.editable = goal >= 0.0
		grass.value_changed.connect(func(number: float) -> void:
			if grass_on.button_pressed:
				editor.set_auto_rule(k, "grass", number / 100.0))
		grass_on.toggled.connect(func(on: bool) -> void:
			grass.editable = on
			editor.set_auto_rule(k, "grass", grass.value / 100.0 if on else -1.0))
		grass_row.add_child(grass)
		card.add_child(grass_row)
		_auto_rules_box.add_child(card)
		_auto_rows.append({"enabled": enabled, "texture": texture, "mode": mode, "value": value, "blend": blend,
			"rough": rough, "grass_on": grass_on, "grass": grass, "up": up, "down": down, "trash": trash})


## JUG-151: Tab y Mayús+Tab recorren los controles visibles del HUD en orden fijo: barra superior,
## herramientas y panel derecho (de arriba abajo), y vuelven al principio.
func _input(event: InputEvent) -> void:
	if editor == null or not (event is InputEventKey) or not event.is_pressed():
		return
	# Exacto: Mayús+Tab no cuenta como Tab.
	var forward := event.is_action_pressed("ui_focus_next", false, true)
	var backward := event.is_action_pressed("ui_focus_prev", false, true)
	if not forward and not backward:
		return
	var viewport := get_viewport()
	var focus := viewport.gui_get_focus_owner()
	if focus != null and not _root.is_ancestor_of(focus):
		return
	var order := focus_order()
	if order.is_empty():
		return
	var at := order.find(focus)
	var next := 0 if at < 0 and forward else (order.size() - 1 if at < 0 else posmod(at + (1 if forward else -1), order.size()))
	order[next].grab_focus()
	viewport.set_input_as_handled()


## Controles que reciben el foco con Tab, en orden.
func focus_order() -> Array[Control]:
	var list: Array[Control] = []
	_collect_focus(_root, list)
	return list


func _collect_focus(node: Node, list: Array[Control]) -> void:
	for child in node.get_children():
		if child is Window:
			continue
		if child is Control:
			var control := child as Control
			if not control.is_visible_in_tree():
				continue
			if control.focus_mode == Control.FOCUS_ALL and not (control is BaseButton and (control as BaseButton).disabled) \
					and not (control is SpinBox):
				list.append(control)
		_collect_focus(child, list)


# --- Barra de estado y superposiciones ------------------------------------------------------------------

func _build_status_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "StatusBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -STATUS_H
	var style := _bar_style(false)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	bar.add_theme_stylebox_override("panel", style)
	_root.add_child(bar)
	var row := HBoxContainer.new()
	bar.add_child(row)
	_status_info = Label.new()
	_status_info.add_theme_font_size_override("font_size", 12)
	_status_info.clip_text = true
	_status_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status_info)
	_status_keys = EditorTheme.dim(Label.new())
	_status_keys.add_theme_font_size_override("font_size", 12)
	_status_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_keys.clip_text = true
	_status_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status_keys)


func _build_overlays() -> void:
	_mode_chip = Label.new()
	_mode_chip.name = "ModeChip"
	_mode_chip.position = Vector2(LEFT_W + 12, TOP_H + 10)
	var chip_style := EditorTheme.box(Color(EditorTheme.PANEL, 0.92), EditorTheme.LINE, 1, 6)
	_mode_chip.add_theme_stylebox_override("normal", chip_style)
	_mode_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_mode_chip)
	_message_panel = PanelContainer.new()
	_message_panel.name = "Message"
	_message_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message_panel.anchor_top = 1.0
	_message_panel.anchor_bottom = 1.0
	_message_panel.offset_left = LEFT_W + 12
	_message_panel.offset_bottom = -STATUS_H - 12
	_message_panel.offset_top = -STATUS_H - 12
	_message_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_message_panel.add_theme_stylebox_override("panel", EditorTheme.box(Color(EditorTheme.PANEL, 0.94), EditorTheme.ACCENT, 1, 6))
	_root.add_child(_message_panel)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size = Vector2(460, 0)
	_message_panel.add_child(_message)
	editor._status = _message


func _refresh_status() -> void:
	var layer := editor.layer_for_tool()
	var found := editor.map.find_layer(layer) if editor.map != null else null
	var layer_name := found.name if found != null else ("varias" if editor.tool == T.ERASE_ITEMS else "ninguna")
	if editor.is_layer_locked(layer):
		layer_name += " (bloqueada)"
	var tool_name := MapEditor.TOOL_NAMES[editor.tool]
	var parts: Array[String] = []
	if editor.map != null:
		parts.append("%d × %d m" % [editor.map.size_m, editor.map.size_m])
	parts.append("Capa activa: " + layer_name)
	parts.append("Herramienta: %s (%s)" % [tool_name, MapEditor.TOOL_KEYS[editor.tool]])
	if editor.uses_brush():
		parts.append("Radio %.1f m · Fuerza %.1f" % [editor.radius, editor.strength])
	var info := "  ·  ".join(parts)
	if _status_info.text != info:
		_status_info.text = info
	var keys := _keys_for(editor.tool)
	if page == "backdrop":
		keys = "Arrastrar mueve la imagen · Marcar dos puntos: clic, clic · Esc cancela · Inicio ver todo · Ctrl+Z / Ctrl+Y"
	if _status_keys.text != keys:
		_status_keys.text = keys
	var page_name := ""
	for entry in PAGES:
		if entry["id"] == page:
			page_name = str(entry["name"])
	# Páginas de una sola herramienta (Seleccionar, Caminos): solo el nombre de la página.
	var chip := page_name if page in ["tests", "select", "roads", "bucket", "backdrop"] else "%s  ›  %s" % [page_name, tool_name]
	if _mode_chip.text != chip:
		_mode_chip.text = chip


static func _keys_for(which: MapEditor.Tool) -> String:
	var common := "WASD · Q/E · rueda (apretada: girar) · Inicio ver todo · Ctrl+Z / Ctrl+Y"
	match which:
		MapEditor.Tool.ROAD_LINE:
			return "Enter terminar · Esc cancelar · Retroceso quita punto · Supr borra · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.SELECT:
			return "Caja: arrastrar en vacío · Mayús/Ctrl+clic suma/saca · Ctrl+C/V/D · G rejilla · R girar · Supr borrar · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.AUTO_PAINT:
			return "Arrastrar aplica las reglas donde pasás · «Aplicar a todo el mapa» en el panel · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.SCATTER:
			return "Arrastrar dispersa · Mayús+arrastrar saca · Radio y fuerza en el pincel · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.PLACE_TEMPLATE:
			return "Clic pone la plantilla · R / Mayús+R girar · G rejilla · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.STAMP:
			return "Clic pone el sello · R / Mayús+R girar · G rejilla · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.PLOT:
			return "Clic pone la parcela · Calle con casas: arrastrar o clic en un camino · Esc cancela · R / Mayús+R girar · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.COVER:
			return "Clic calcula la cobertura alrededor · Clic derecho o Esc quita · se recalcula al cambiar el mapa"
		MapEditor.Tool.VIEWSHED:
			return "Clic pone al observador · Clic derecho o Esc quita · se recalcula al cambiar el mapa"
		MapEditor.Tool.MEASURE:
			return "Clic pone punto · Doble clic, clic derecho o Enter termina · Retroceso quita · Esc borra"
		MapEditor.Tool.FILL:
			return "Clic rellena · Rectángulo: arrastrar · Esc suelta · Ctrl+Z / Ctrl+Y"
		MapEditor.Tool.PLACE_OBJECT, MapEditor.Tool.FENCE_LINE:
			return "R / Mayús+R girar · G rejilla · Esc soltar la valla · " + common
	return "1–9, 0, P, V, B, L, C, X, N, F, M, T, K, U, O, H, J, Y herramientas · " + common


# --- Calco: imagen de fondo (JUG-185) -----------------------------------------------------------------

func _build_backdrop_section(section: VBoxContainer) -> void:
	section.add_child(_hint("Poné debajo del mapa una imagen (foto aérea, plano o captura de un mapa real) para copiar caminos, casas y zonas. Solo se ve acá, en el creador: nunca en la partida."))
	var load := _button("Cargar imagen…", _open_backdrop_dialog, "Elegí un archivo PNG, JPG o WEBP de tu computadora. Se guarda una copia junto al mapa.")
	EditorTheme.accent_button(load)
	section.add_child(load)
	_backdrop_info = _hint("")
	section.add_child(_backdrop_info)
	_backdrop_box = VBoxContainer.new()
	_backdrop_box.add_theme_constant_override("separation", 6)
	section.add_child(_backdrop_box)
	_backdrop_show = CheckBox.new()
	_backdrop_show.text = "Mostrar la imagen"
	_backdrop_show.tooltip_text = "Oculta o muestra la imagen sin quitarla"
	_backdrop_show.toggled.connect(func(on: bool) -> void: editor.set_backdrop_value("visible", on))
	_backdrop_box.add_child(_backdrop_show)
	_backdrop_alpha = _slider_row(_backdrop_box, "Transparencia", 0.0, 95.0, 40.0, 5.0,
		func(value: float) -> void: editor.set_backdrop_value("opacity", 1.0 - value / 100.0), "%d %%")
	_backdrop_alpha.tooltip_text = "0 %: la imagen tapa el terreno; más alto: se ve el terreno a través"
	_backdrop_box.add_child(_hint("Mover: arrastrá la imagen con el botón izquierdo del mouse."))
	var yaw_row := HBoxContainer.new()
	var yaw_label := _field_label("Giro")
	yaw_label.custom_minimum_size = Vector2(70, 0)
	yaw_row.add_child(yaw_label)
	_backdrop_yaw = _spin(-180.0, 180.0, 0.5, " °")
	_backdrop_yaw.tooltip_text = "Gira la imagen (positivo: como las agujas del reloj)"
	_backdrop_yaw.value_changed.connect(func(value: float) -> void: editor.set_backdrop_value("yaw", value))
	yaw_row.add_child(_backdrop_yaw)
	_backdrop_box.add_child(yaw_row)
	var width_row := HBoxContainer.new()
	var width_label := _field_label("Ancho")
	width_label.custom_minimum_size = Vector2(70, 0)
	width_row.add_child(width_label)
	_backdrop_width = _spin(1.0, 100000.0, 1.0, " m")
	_backdrop_width.tooltip_text = "Cuántos metros del mapa ocupa la imagen de izquierda a derecha (el alto sigue solo)"
	_backdrop_width.value_changed.connect(func(value: float) -> void: editor.set_backdrop_value("width", value))
	width_row.add_child(_backdrop_width)
	_backdrop_box.add_child(width_row)
	_backdrop_box.add_child(_button("Ajustar al mapa", editor.fit_backdrop_to_map, "Centra la imagen, la endereza y la estira al ancho del mapa"))
	_backdrop_box.add_child(HSeparator.new())
	_backdrop_box.add_child(_title("Calibrar la escala"))
	_backdrop_box.add_child(_hint("1. Tocá «Marcar dos puntos». 2. Hacé clic en dos lugares de la imagen cuya distancia real sepas (las puntas de una calle, un campo). 3. Escribí los metros reales y tocá «Aplicar escala»."))
	_backdrop_mark = _button("Marcar dos puntos", func() -> void:
		editor.set_backdrop_mode("move" if editor.backdrop_mode == "calibrate" else "calibrate"), "Cada clic en el mapa marca un punto; Esc cancela")
	_backdrop_mark.toggle_mode = true
	_backdrop_box.add_child(_backdrop_mark)
	_backdrop_measured = _hint("")
	_backdrop_box.add_child(_backdrop_measured)
	var meters_row := HBoxContainer.new()
	var meters_label := _field_label("Metros reales")
	meters_label.custom_minimum_size = Vector2(100, 0)
	meters_row.add_child(meters_label)
	_backdrop_meters = _spin(0.5, 100000.0, 0.5, " m")
	_backdrop_meters.value = 100.0
	_backdrop_meters.tooltip_text = "La distancia de verdad entre los dos puntos (por ejemplo, lo que mide esa calle en un mapa de internet)"
	meters_row.add_child(_backdrop_meters)
	_backdrop_box.add_child(meters_row)
	_backdrop_apply = _button("Aplicar escala", func() -> void: editor.apply_backdrop_calibration(_backdrop_meters.value),
		"Agranda o achica la imagen para que entre los dos puntos haya esos metros")
	_backdrop_box.add_child(_backdrop_apply)
	_backdrop_box.add_child(HSeparator.new())
	var remove := _button("Quitar imagen", editor.remove_backdrop, "Saca la imagen del mapa (Ctrl+Z la devuelve)")
	remove.add_theme_color_override("font_color", EditorTheme.DANGER)
	_backdrop_box.add_child(remove)
	_backdrop_dialog = FileDialog.new()
	_backdrop_dialog.title = "Elegir imagen de fondo"
	_backdrop_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_backdrop_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_backdrop_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Imágenes"])
	# El diálogo de Windows (más conocido) cuando está; si no, el de Godot.
	_backdrop_dialog.use_native_dialog = true
	_backdrop_dialog.ok_button_text = "Abrir"
	_backdrop_dialog.cancel_button_text = "Cancelar"
	_backdrop_dialog.file_selected.connect(func(path: String) -> void: editor.load_backdrop(path))
	_root.add_child(_backdrop_dialog)
	refresh_backdrop()


func _open_backdrop_dialog() -> void:
	if _backdrop_dialog.current_dir.is_empty() or _backdrop_dialog.current_dir == "/":
		var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
		if not pictures.is_empty():
			_backdrop_dialog.current_dir = pictures
	_backdrop_dialog.popup_centered_ratio(0.6)


## Pone los controles de la página Calco como están los datos (sin disparar cambios).
func refresh_backdrop() -> void:
	if _backdrop_info == null or editor == null or editor.map == null:
		return
	var settings := editor.map.backdrop
	var has := editor.backdrop != null and editor.backdrop.has_image()
	_backdrop_box.visible = has
	if has:
		var shown_name := str(settings.get("source", ""))
		if shown_name.is_empty():
			shown_name = str(settings["file"])
		_backdrop_info.text = "«%s» · %d × %d px · cubre %.0f × %.0f m. Al guardar el mapa se guarda una copia de la imagen junto a él." % [shown_name,
			editor.backdrop.image_size.x, editor.backdrop.image_size.y, float(settings["width"]), float(settings["height"])]
		_backdrop_show.set_pressed_no_signal(bool(settings["visible"]))
		_backdrop_alpha.set_value_no_signal(roundf((1.0 - float(settings["opacity"])) * 100.0))
		_backdrop_yaw.set_value_no_signal(float(settings["yaw"]))
		_backdrop_width.set_value_no_signal(float(settings["width"]))
		refresh_slider_values()
	elif not settings.is_empty():
		_backdrop_info.text = "Falta la imagen «%s». Cargala de nuevo con «Cargar imagen…»." % str(settings.get("file", ""))
	else:
		_backdrop_info.text = "Sin imagen."
	var calibrating := editor.backdrop_mode == "calibrate"
	_backdrop_mark.set_pressed_no_signal(calibrating)
	_backdrop_mark.text = "Marcando puntos… (Esc cancela)" if calibrating else "Marcar dos puntos"
	var measured := editor.backdrop.marked_distance() if editor.backdrop != null else 0.0
	_backdrop_measured.text = "En el mapa: %.1f m entre los puntos." % measured if measured > 0.0 \
		else ("Falta el segundo punto." if calibrating and editor.backdrop.calibrate_a.is_finite() else "")
	_backdrop_apply.disabled = measured <= 0.0


## Zona de la pantalla que no tapan los paneles (en coordenadas de la ventana).
func free_view_rect() -> Rect2:
	var view := get_viewport().get_visible_rect().size
	var right := RIGHT_W if _right != null and _right.visible else 0.0
	return Rect2(LEFT_W, TOP_H, view.x - LEFT_W - right, view.y - TOP_H - STATUS_H)


func refresh_overview_button() -> void:
	if _overview_button != null:
		_overview_button.text = "Volver a la vista" if editor.is_overview() else "Ver todo el mapa"


# --- Página y reglas ------------------------------------------------------------------------------------

func _refresh_page() -> void:
	# JUG-185: el ratón mueve la imagen de fondo solo en la página Calco.
	if page == "backdrop" and editor.backdrop_mode.is_empty():
		editor.set_backdrop_mode("move")
	elif page != "backdrop" and not editor.backdrop_mode.is_empty():
		editor.set_backdrop_mode("")
	for id: String in _page_buttons:
		var entry: Dictionary = _page_buttons[id]
		var on := id == page
		(entry["button"] as Button).set_pressed_no_signal(on)
		(entry["icon"] as EditorIcon).color = EditorTheme.ACCENT if on else EditorTheme.TEXT
		(entry["label"] as Label).add_theme_color_override("font_color", EditorTheme.ACCENT if on else EditorTheme.TEXT)
	for id: String in _page_sections:
		(_page_sections[id] as Control).visible = id == page
	for pair in _tool_buttons:
		(pair[0] as Button).set_pressed_no_signal(int(pair[1]) == editor.tool)
	for id: String in _building_buttons:
		(_building_buttons[id] as Button).set_pressed_no_signal(id == editor.object_definition_id)
	for info in PAGES:
		if info["id"] == page and _inspector_title != null:
			_inspector_title.text = str(info["name"])
	refresh_slider_values()
	if _fill_list != null:
		MapEditor._select_texture(_fill_list, editor.fill_texture)
	_refresh_field()
	on_selection_changed()
	refresh_layers()


func _refresh_rules() -> void:
	for rule in _rules:
		(rule[0] as Control).visible = bool((rule[1] as Callable).call())


func _rule(control: Control, condition: Callable) -> void:
	_rules.append([control, condition])


func _refresh_field() -> void:
	if _field_info != null and editor.map != null:
		var summary := editor.field_summary().strip_edges()
		_field_info.text = summary if not summary.is_empty() else "Este mapa no tiene campo guardado."
	editor._refresh_field_button()


func _show_validation() -> void:
	var problems := editor.validate()
	var notes := editor.warnings()
	var lines: Array[String] = []
	if problems.is_empty():
		lines.append("Se puede probar.")
	else:
		lines.append("No se puede probar:")
		for problem in problems:
			lines.append("• " + problem)
	for note in notes:
		lines.append("Aviso: " + note)
	var text := "\n".join(lines)
	if _validation_label != null:
		_validation_label.text = text
	editor._say(text)
	page = "tests"
	_refresh_page()


func _confirm_clear_field() -> void:
	if editor.map == null or editor.map.battle.is_empty():
		editor._say("Este mapa no tiene campo guardado.")
		return
	_ask("¿Borrar el campo guardado? Se quitan los cráteres, las casas rotas y los escombros. Deshacer no lo devuelve.", func() -> void:
		editor.clear_field()
		_refresh_field())


func _unless_dirty(question: String, action: Callable) -> void:
	if editor.is_dirty():
		_ask(question, action)
	else:
		action.call()


func _ask(question: String, action: Callable) -> void:
	_confirm.dialog_text = question
	_confirm_action = action
	_confirm.popup_centered(Vector2i(420, 140))


func _fit_to_window() -> void:
	var height := get_viewport().get_visible_rect().size.y
	if _history_fold != null:
		_history_fold.folded = height < SHORT_WINDOW_H
	# JUG-183: con más alto disponible, el catálogo muestra más filas (150 px a 648 de alto, como antes).
	if _object_list != null:
		_object_list.custom_minimum_size.y = clampf(CATALOG_MIN_H + (height - 648.0) * 0.6, CATALOG_MIN_H, CATALOG_MAX_H)


func _pick_tool(which: MapEditor.Tool, building: bool) -> void:
	if which == MapEditor.Tool.PLACE_OBJECT and _is_building_definition(editor.object_definition_id) != building:
		for id in MapObjectCatalog.ids():
			if _is_building_definition(id) == building:
				editor.select_object_definition(id)
				break
	editor.select_tool(which)


# --- Piezas -----------------------------------------------------------------------------------------

func _section(box: VBoxContainer, id: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = "Page_" + id
	box.add_child(section)
	_page_sections[id] = section
	return section


## Botones de subherramientas («Subir · 1»), marcados con la herramienta actual.
func _tool_grid(tools: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	for which: int in tools:
		var button := Button.new()
		button.text = "%s · %s" % [MapEditor.TOOL_NAMES[which], MapEditor.TOOL_KEYS[which]]
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.tooltip_text = "%s (tecla %s)" % [MapEditor.TOOL_NAMES[which], MapEditor.TOOL_KEYS[which]]
		# En las grillas, «Colocar» es siempre de la página Objetos (los edificios tienen sus botones).
		button.pressed.connect(func() -> void: _pick_tool(which as MapEditor.Tool, false))
		grid.add_child(button)
		_tool_buttons.append([button, which])
	return grid


func _slider_row(parent: Control, text: String, minimum: float, maximum: float, value: float, step: float,
		on_change: Callable, format: String) -> HSlider:
	var header := HBoxContainer.new()
	var label := _field_label(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var value_label := Label.new()
	header.add_child(value_label)
	parent.add_child(header)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(on_change)
	slider.value_changed.connect(func(now: float) -> void: value_label.text = format % now)
	value_label.text = format % value
	parent.add_child(slider)
	_slider_values.append([slider, value_label, format])
	return slider


func _spin(minimum: float, maximum: float, step: float, suffix: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.suffix = suffix
	spin.select_all_on_focus = true
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := spin.get_line_edit()
	line.text_submitted.connect(func(_text: String) -> void: line.release_focus())
	return spin


func _fit(list: OptionButton) -> OptionButton:
	list.fit_to_longest_item = false
	list.clip_text = true
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return list


func _button(text: String, action: Callable, tip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	return button


func _icon_button(kind: String, tip: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(26, 24)
	button.flat = true
	button.tooltip_text = tip
	var icon := EditorIcon.make(kind, 16)
	icon.position = Vector2(5, 4)
	button.add_child(icon)
	return button


func _title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	return label


func _field_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	return label


func _hint(text: String) -> Label:
	var label := EditorTheme.dim(Label.new())
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.custom_minimum_size = Vector2(120, 0)
	return label


func _bar_style(vertical: bool) -> StyleBoxFlat:
	var style := EditorTheme.box(EditorTheme.PANEL, EditorTheme.LINE, 0)
	if vertical:
		style.border_width_right = 1
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 8
	else:
		style.border_width_bottom = 1
		style.border_width_top = 1
		style.content_margin_left = 12
		style.content_margin_right = 12
		style.content_margin_top = 7
		style.content_margin_bottom = 7
	return style


func _side_style() -> StyleBoxFlat:
	var style := EditorTheme.box(EditorTheme.PANEL_ALT, EditorTheme.LINE, 0)
	style.border_width_left = 1
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 8
	return style


static func _is_building_definition(definition_id: String) -> bool:
	var definition := MapObjectCatalog.get_definition(definition_id)
	return definition != null and MapObjectBuilder.is_building_kind(definition.kind)


static func _definition_name(definition_id: String) -> String:
	var definition := MapObjectCatalog.get_definition(definition_id)
	return definition.display_name if definition != null else definition_id



## JUG-162: los números junto a los deslizadores (después de cambiarlos sin señal).
func refresh_slider_values() -> void:
	for entry in _slider_values:
		(entry[1] as Label).text = str(entry[2]) % (entry[0] as HSlider).value

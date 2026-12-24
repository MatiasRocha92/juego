class_name SoundLabHud
extends CanvasLayer

## JUG-196 (S-1e): interfaz del laboratorio de sonido, con el esqueleto del creador de mapas (D344) y
## el tema compartido DevTheme (D415/D417):
## - Barra superior: título, de dónde salen los sonidos, Recargar, carpeta, Silenciar y Salir.
## - Barra izquierda de páginas: Probar, Biblioteca (JUG-205: todos los sonidos), Ajustar (JUG-199),
##   Editor (JUG-204), Papelera (JUG-205) y Revisar. Editor, Biblioteca y Papelera ocupan toda la vista.
## - JUG-205: archivos soltados desde Windows (Window.files_dropped) preguntan ficha y capa destino.
## - Panel derecho: Probar = 1 qué suena, 2 dónde está la fuente (mapa de escucha y distancia);
##   Revisar = el validador de sonidos con los problemas en español.
## - Sobre la vista: «Lo que se oyó» (distancia, demora, banda de lejanía, eco y línea de tiempo con
##   cada capa), el entorno del lugar con las voces en uso, y la barra de disparo (una vez, ráfaga,
##   tiroteo de prueba).
## - Barra de estado: punto de escucha, cámara, entorno, sonido y atajos.
## Solo arma controles y llama a SoundLabController; no calcula sonido.

const TOP_H: float = 46.0
const LEFT_W: float = 84.0
const RIGHT_W: float = 360.0
const STATUS_H: float = 28.0
const GAP: float = 12.0
const HEARD_W: float = 460.0
## Panel de arriba a la derecha de la vista: entorno del lugar y voces en uso.
const VIEW_PANEL_W: float = 250.0
const BOOT_SCENE: String = "res://game/boot/boot.tscn"
const GUIDE_PATH: String = "res://assets/sound/LEEME.md"

const PAGES: Array[Dictionary] = [
	{"id": "play", "name": "Probar", "icon": "speaker", "tip": "Elegir un sonido, ponerlo a una distancia y escucharlo"},
	{"id": "library", "name": "Biblioteca", "icon": "folder", "tip": "Todos los sonidos por ficha y capa: buscarlos, oírlos al pasar el mouse, abrirlos en el editor y agregar archivos arrastrándolos desde Windows"},
	{"id": "tune", "name": "Ajustar", "icon": "brush", "tip": "Cambiar volumen, alcance y grabaciones del sonido elegido, y guardar su ficha"},
	{"id": "edit", "name": "Editor", "icon": "wave", "tip": "Editor de audio: cortar, copiar, pegar, efectos, y cortar una ráfaga en disparos sueltos"},
	{"id": "analyze", "name": "Analizar", "icon": "flask", "tip": "Abrir una grabación larga (video de combate, wartape): la corta en trozos y propone disparo cercano, cola/eco, disparo lejano u otro; corregir y guardar los trozos en una ficha"},
	{"id": "trash", "name": "Papelera", "icon": "trash", "tip": "Lo quitado o reemplazado (nunca se borra): oírlo y devolverlo a su capa"},
	{"id": "check", "name": "Revisar", "icon": "tests", "tip": "Buscar problemas en las grabaciones y fichas de assets/sound"},
]
## JUG-204/205: páginas que ocupan toda la vista (se esconden el panel derecho, «Lo que se oyó» y el disparo).
const FULL_PAGES: PackedStringArray = ["edit", "library", "trash", "analyze"]
const PLAY_KEYS_TEXT: String = "Espacio disparar · R ráfaga · T tiroteo · M silencio · Esc salir"
const PLAY_KEYS_TIP: String = "Espacio: disparar una vez · R: ráfaga · T: tiroteo de prueba · M: silenciar · Esc: salir al menú\nCámara: WASD mover · Q/E girar · rueda zoom\nArrastrá WAV, Ogg o MP3 desde Windows para agregarlos a una ficha"
const QUICK_DISTANCES: Array[int] = [25, 100, 300, 800, 1500]
const BAND_NAMES: PackedStringArray = ["muy cerca", "cerca", "media distancia", "lejos", "muy lejos"]
const GROUP_TITLES: Dictionary = {
	SoundLabController.Kind.EXPLOSION: "EXPLOSIONES DEL JUEGO",
	SoundLabController.Kind.WEAPON: "ARMAS (disparo completo)",
	SoundLabController.Kind.SOURCE: "VEHÍCULOS Y OTRAS FUENTES",
	SoundLabController.Kind.CUE: "FICHAS SUELTAS",
}
const ENVIRONMENT_TIPS: PackedStringArray = [
	"Campo abierto: eco largo y lejano que rueda por el horizonte.",
	"Pueblo: eco más claro, con rebotes en las paredes.",
	"Bosque: eco apagado, los árboles se comen los agudos.",
]

var controller: SoundLabController
## JUG-199: perillas, fichas y grabaciones (página Ajustar).
var tuning := SoundLabTuning.new()
var camera: TacticalCamera
var page: String = "play"

var _root: Control
var _right: PanelContainer
var _page_buttons: Dictionary = {}
var _page_sections: Dictionary = {}
var _check_badge: Label
var _library_chip: Label
var _mute_button: Button
## JUG-252: lista «Qué suena» agrupada por dueño (Tree plegable), con buscador, «Solo los que faltan», estado por
## fila y el botón «Crear su sonido».
var _entry_list: Tree
var _entry_ids: Array[String] = []
var _entry_info: Label
var _entry_search: LineEdit
var _missing_only: CheckBox
var _entry_count: Label
var _entry_action: Button
var _entry_unassign: Button
## JUG-252: altura del aviso «Deshacer» sobre la barra de estado (px lógicos).
const TOAST_LIFT: float = 112.0
## JUG-252: aviso «Borrado… [Deshacer]» de todas las páginas (y Ctrl+Z).
var _undo_toast: SoundUndoToast
var _entry_menu: PopupMenu
var _menu_entry_id: String = ""
## Grupos plegados (id del grupo → true). Las fichas sueltas empiezan plegadas.
var _collapsed: Dictionary = {"cues": true}
var _filling_entries: bool = false
## JUG-252: marcha del motor y las orugas (bucles).
var _loop_box: VBoxContainer
var _loop_slider: HSlider
var _loop_value: Label
var _loop_button: Button
var _loop_whole: CheckBox
## JUG-252: «Falta sonido» de Revisar abierta o plegada (se recuerda al rehacer la página).
var _missing_folded: bool = false
var _map: SoundListeningMap
var _distance_slider: HSlider
var _distance_value: Label
var _distance_dragging: bool = false
var _aim_box: VBoxContainer
var _aim_list: OptionButton
## JUG-203: casilla «Impacto de la bala» (solo en el laboratorio).
var _impact_check: CheckBox
var _environment_list: OptionButton
var _environment_hint: Label
var _heard_panel: PanelContainer
var _facts: GridContainer
var _heard_title: Label
var _heard_chip: Label
var _heard_chip_color: Color = DevTheme.ACCENT
var _heard_empty: Label
var _heard_body: VBoxContainer
var _fact_values: Dictionary = {}
var _timeline: SoundArrivalTimeline
var _salvo_check: CheckBox
var _heard_notes: Label
var _voices_value: Label
var _voices_bar: ProgressBar
var _voices_panel: PanelContainer
var _fire_button: Button
var _burst_button: Button
var _firefight_button: Button
var _status_info: Label
var _status_keys: Label
var _check_summary: HBoxContainer
var _check_results: VBoxContainer
var _check_time: Label
var _shown_shot: SoundLabController.Shot
var _voices_refresh: float = 0.0
var _tune_page: SoundTunePage
## JUG-204: editor de audio (página «Editor»).
var _editor_page: SoundEditorPage
## JUG-205: páginas «Biblioteca» y «Papelera», y el destino de los archivos soltados desde Windows.
var _library_page: SoundLibraryPage
var _trash_page: SoundTrashPage
## JUG-251: página «Analizar» (grabaciones largas).
var _analyze_page: SoundAnalyzePage
var _drop_dialog: SoundDestinationDialog
var _drop_files := PackedStringArray()
## JUG-199 (S-3): cómo llega el mortero, la artillería o el Grad.
var _flight_box: VBoxContainer
var _flight_list: OptionButton
var _flight_hint: Label
var _exit_dialog: ConfirmationDialog
## Al rehacer la lista tras un cambio de la página Ajustar, la selección no rehace esa página.
var _quiet_select: bool = false


func build(lab_controller: SoundLabController, tactical_camera: TacticalCamera) -> void:
	controller = lab_controller
	camera = tactical_camera
	tuning.setup(controller)
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = DevTheme.shared()
	add_child(_root)
	_build_top_bar()
	_build_left_bar()
	_build_right_panel()
	_build_status_bar()
	_build_heard_panel()
	_build_voices_panel()
	_build_fire_bar()
	_build_editor_page()
	_build_library_pages()
	_build_undo_toast()
	controller.fired.connect(_on_fired)
	# JUG-205: archivos soltados desde el explorador de Windows sobre la ventana del juego.
	get_window().files_dropped.connect(_on_files_dropped)
	get_viewport().size_changed.connect(_fit_to_window)
	_fit_to_window()
	refresh_entries()
	_select_first_entry()
	_run_check()
	open_page("play")


func _process(delta: float) -> void:
	if controller == null:
		return
	_refresh_source()
	if _flight_box != null and _flight_box.visible and _voices_refresh <= delta:
		_refresh_flight_box(selected_entry())
	_refresh_heard()
	_voices_refresh -= delta
	if _voices_refresh <= 0.0:
		_voices_refresh = 0.1
		_refresh_voices()
		_refresh_status()
		if _loop_box != null and _loop_box.visible:
			_refresh_loop_box(selected_entry())
	_refresh_fire_buttons()


## Atajos (solo si no se está escribiendo en un campo de texto). Se toman antes que los botones y la
## lista, así Espacio dispara aunque el foco esté en la lista.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	# JUG-204: con el editor abierto, sus atajos (Espacio oye, Ctrl+Z deshace…) van primero.
	if page == "edit" and _editor_page != null and not key.alt_pressed:
		if _editor_page.handle_key(key):
			get_viewport().set_input_as_handled()
			return
		if key.physical_keycode != KEY_ESCAPE:
			return
	# JUG-252: Ctrl+Z deshace el último borrado (el editor tiene el suyo y va antes).
	if key.ctrl_pressed and not key.shift_pressed and key.physical_keycode == KEY_Z and not key.echo and _undo_toast != null:
		var typing := get_viewport().gui_get_focus_owner()
		if not (typing is LineEdit or typing is TextEdit):
			_undo_toast.undo_last()
			get_viewport().set_input_as_handled()
			return
	# JUG-205: Biblioteca y Papelera: Espacio oye el archivo elegido (no dispara) e Intro abre o devuelve.
	if (page == "library" or page == "trash" or page == "analyze") and not key.alt_pressed:
		var full: Control = _library_page if page == "library" else (_trash_page if page == "trash" else _analyze_page)
		if full != null and full.call("handle_key", key):
			get_viewport().set_input_as_handled()
			return
		if key.physical_keycode != KEY_ESCAPE:
			return
	# JUG-252: Ctrl+F busca en la lista de Probar.
	if key.ctrl_pressed and key.physical_keycode == KEY_F and page == "play" and _entry_search != null:
		_entry_search.grab_focus()
		_entry_search.select_all()
		get_viewport().set_input_as_handled()
		return
	if key.echo or key.ctrl_pressed or key.alt_pressed:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return
	match key.physical_keycode:
		KEY_SPACE:
			fire_once()
		KEY_R:
			toggle_burst()
		KEY_T:
			toggle_firefight()
		KEY_M:
			set_muted(not controller.is_muted())
		KEY_DELETE:
			if page != "play" or not unassign_selected():
				return
		KEY_ESCAPE:
			exit_to_menu()
		_:
			return
	get_viewport().set_input_as_handled()


# --- Acciones -----------------------------------------------------------------------------------------

func selected_entry() -> SoundLabController.Entry:
	var item := _entry_list.get_selected()
	if item == null or str(item.get_metadata(0)).is_empty():
		return null
	return controller.find_entry(str(item.get_metadata(0)))


## Elige `id` en la lista (si el buscador o «Solo los que faltan» lo esconden, los limpia; si su grupo está
## plegado, lo abre).
func select_entry(id: String) -> void:
	var item := _entry_item(id)
	if item == null and (not _entry_search.text.is_empty() or _missing_only.button_pressed):
		_entry_search.text = ""
		_missing_only.set_pressed_no_signal(false)
		refresh_entries()
		item = _entry_item(id)
	if item == null:
		return
	var parent := item.get_parent()
	if parent != null and parent != _entry_list.get_root() and parent.collapsed:
		parent.collapsed = false
	_filling_entries = true
	item.select(0)
	_filling_entries = false
	_entry_list.scroll_to_item(item)
	_on_entry_selected()


## La fila de `id` en la lista (null si no se ve).
func _entry_item(id: String) -> TreeItem:
	var root := _entry_list.get_root()
	if root == null:
		return null
	var group := root.get_first_child()
	while group != null:
		var item := group.get_first_child()
		while item != null:
			if str(item.get_metadata(0)) == id:
				return item
			item = item.get_next()
		group = group.get_next()
	return null


## Texto de la fila de `id` («nombre · estado»), o «» si no se ve (pruebas y capturas).
func entry_row_text(id: String) -> String:
	var item := _entry_item(id)
	return "" if item == null else "%s · %s" % [item.get_text(0), item.get_text(1)]


## Ids que muestra la lista ahora, en orden (pruebas).
func visible_entry_ids() -> PackedStringArray:
	var out := PackedStringArray()
	var root := _entry_list.get_root()
	if root == null:
		return out
	var group := root.get_first_child()
	while group != null:
		var item := group.get_first_child()
		while item != null:
			out.append(str(item.get_metadata(0)))
			item = item.get_next()
		group = group.get_next()
	return out


## Títulos de los grupos que muestra la lista ahora (pruebas).
func visible_group_titles() -> PackedStringArray:
	var out := PackedStringArray()
	var root := _entry_list.get_root()
	var group := root.get_first_child() if root != null else null
	while group != null:
		out.append(group.get_text(0))
		group = group.get_next()
	return out


## JUG-252: buscador y «Solo los que faltan» (lo usan los controles y las pruebas).
func set_entry_filter(query: String, missing_only: bool) -> void:
	_entry_search.text = query
	_missing_only.set_pressed_no_signal(missing_only)
	refresh_entries()


## Estado de `entry` en la lista: SoundEntryGroups.Status.
func entry_status(entry: SoundLabController.Entry) -> SoundEntryGroups.Status:
	return SoundEntryGroups.status_of(entry, controller, tuning)


func fire_once() -> void:
	var entry := selected_entry()
	if entry == null:
		return
	controller.stop()
	controller.trigger(entry)


func toggle_burst() -> void:
	if controller.is_running() and not controller.is_firefight():
		controller.stop()
		return
	var entry := selected_entry()
	if entry != null:
		controller.start_burst(entry)


func toggle_firefight() -> void:
	if controller.is_firefight():
		controller.stop()
		return
	controller.start_firefight()


func set_muted(on: bool) -> void:
	controller.set_muted(on)
	_mute_button.set_pressed_no_signal(on)
	_mute_button.text = "Sonido apagado · M" if on else "Silenciar · M"
	_refresh_status()


func set_source_distance(distance: float) -> void:
	controller.place_relative(distance, controller.source_relative().y)


func exit_to_menu() -> void:
	var unsaved := tuning.dirty_names()
	if _editor_page != null and _editor_page.session.is_dirty():
		unsaved.append("el editor de audio (%s)" % (_editor_page.session.path.get_file() if not _editor_page.session.path.is_empty() else "sonido sin guardar"))
	if not unsaved.is_empty() and (_exit_dialog == null or not _exit_dialog.visible):
		_ask_exit(unsaved)
		return
	_leave()


func _leave() -> void:
	if _editor_page != null:
		_editor_page.stop()
		_editor_page.session.wait()
	controller.close()
	get_tree().change_scene_to_file(BOOT_SCENE)


## Nada se pierde sin avisar: con perillas sin guardar, pregunta antes de salir.
func _ask_exit(unsaved: PackedStringArray) -> void:
	if _exit_dialog == null:
		_exit_dialog = ConfirmationDialog.new()
		_exit_dialog.name = "ExitDialog"
		_exit_dialog.title = "Hay cambios sin guardar"
		_exit_dialog.ok_button_text = "Salir sin guardar"
		_exit_dialog.cancel_button_text = "Volver"
		_exit_dialog.theme = DevTheme.shared()
		_exit_dialog.confirmed.connect(_leave)
		add_child(_exit_dialog)
	_exit_dialog.dialog_text = "Hay cambios sin guardar en %s.\nSi salís ahora se pierden. Para guardarlos: página Ajustar → «Guardar ficha», o en el Editor → «Guardar» o «Exportar…»." % ", ".join(unsaved)
	_exit_dialog.popup_centered()


func open_page(id: String) -> void:
	if id != "play" and id != "tune" and controller != null:
		controller.stop_loop_preview()
	page = id
	for page_id: String in _page_buttons:
		var parts: Dictionary = _page_buttons[page_id]
		var on := page_id == id
		(parts["button"] as Button).set_pressed_no_signal(on)
		(parts["icon"] as EditorIcon).color = DevTheme.ACCENT if on else DevTheme.TEXT
		(parts["label"] as Label).add_theme_color_override("font_color", DevTheme.ACCENT if on else DevTheme.TEXT)
	for page_id: String in _page_sections:
		(_page_sections[page_id] as Control).visible = page_id == id
	# JUG-204/205: el editor, la Biblioteca y la Papelera ocupan toda la vista; lo demás (panel derecho,
	# «Lo que se oyó», disparo) se esconde.
	var full := FULL_PAGES.has(id)
	if _editor_page != null:
		_editor_page.visible = id == "edit"
		if id != "edit":
			_editor_page.stop()
	if _library_page != null:
		_library_page.visible = id == "library"
		if id == "library":
			_library_page.refresh()
		else:
			_library_page.stop()
	if _trash_page != null:
		_trash_page.visible = id == "trash"
		if id == "trash":
			_trash_page.refresh()
		else:
			_trash_page.stop()
	if _analyze_page != null:
		_analyze_page.visible = id == "analyze"
		if id == "analyze":
			_analyze_page.refresh()
		else:
			_analyze_page.stop()
	for panel: Control in [_right, _heard_panel, _voices_panel, _root.get_node_or_null("FireArea") as Control]:
		if panel != null:
			panel.visible = not full
	if _status_keys != null:
		match id:
			"edit":
				_status_keys.text = SoundEditorPage.KEYS_TEXT
				_status_keys.tooltip_text = SoundEditorPage.KEYS_TIP
			"library":
				_status_keys.text = SoundLibraryPage.KEYS_TEXT
				_status_keys.tooltip_text = SoundLibraryPage.KEYS_TIP
			"trash":
				_status_keys.text = SoundTrashPage.KEYS_TEXT
				_status_keys.tooltip_text = SoundTrashPage.KEYS_TIP
			"analyze":
				_status_keys.text = SoundAnalyzePage.KEYS_TEXT
				_status_keys.tooltip_text = SoundAnalyzePage.KEYS_TIP
			_:
				_status_keys.text = PLAY_KEYS_TEXT
				_status_keys.tooltip_text = PLAY_KEYS_TIP
	# Revisar siempre muestra el estado de ahora (JUG-199: después de cambiar fichas o grabaciones).
	if id == "check":
		_run_check()


## Vuelve a leer las carpetas de sonidos (después de copiar grabaciones nuevas).
func reload_sounds() -> void:
	var keep := selected_entry()
	# Las perillas sin guardar de la página Ajustar no se pierden.
	tuning.reload_keep_edits()
	refresh_entries()
	if keep != null:
		select_entry(keep.id)
	else:
		_select_first_entry()
	_run_check()


## La página Ajustar cambió una ficha o sus grabaciones: la lista (en ámbar lo que suena con
## grabaciones) y la página Revisar se ponen al día, sin rehacer la página Ajustar.
func _on_library_changed() -> void:
	var keep := selected_entry()
	refresh_entries()
	if keep != null:
		_quiet_select = true
		select_entry(keep.id)
		_quiet_select = false
	_run_check()
	if _library_page != null and _library_page.visible:
		_library_page.refresh()
	if _trash_page != null and _trash_page.visible:
		_trash_page.refresh()


func refresh_entries() -> void:
	var keep := _entry_list.get_selected()
	var keep_id := str(keep.get_metadata(0)) if keep != null else ""
	_filling_entries = true
	_entry_list.clear()
	_entry_ids.clear()
	var root := _entry_list.create_item()
	var query := _entry_search.text.strip_edges() if _entry_search != null else ""
	var only_missing := _missing_only != null and _missing_only.button_pressed
	var recordings := 0
	var sources := 0
	var missing_total := 0
	var shown := 0
	for group in SoundEntryGroups.build(controller.entries()):
		var group_item: TreeItem = null
		var group_missing := 0
		var group_shown := 0
		for i in group.entries.size():
			var entry := group.entries[i]
			var status := entry_status(entry)
			if SoundEntryGroups.is_game_source(entry):
				sources += 1
				if status == SoundEntryGroups.Status.MISSING:
					missing_total += 1
			if status == SoundEntryGroups.Status.HAS_SOUND:
				recordings += 1
			if status == SoundEntryGroups.Status.MISSING or status == SoundEntryGroups.Status.PROVISIONAL:
				group_missing += 1
			var wanted := status == SoundEntryGroups.Status.MISSING or status == SoundEntryGroups.Status.PROVISIONAL
			if only_missing and not wanted:
				continue
			if not SoundEntryGroups.matches(entry, group.title, group.labels[i], query):
				continue
			if group_item == null:
				group_item = _entry_list.create_item(root)
				group_item.set_text(0, group.title)
				group_item.set_metadata(0, "")
				group_item.set_tooltip_text(0, group.tip)
				group_item.set_selectable(0, false)
				group_item.set_selectable(1, false)
				group_item.set_custom_bg_color(0, DevTheme.PANEL_ALT)
				group_item.set_custom_bg_color(1, DevTheme.PANEL_ALT)
				group_item.set_custom_color(0, DevTheme.TEXT)
				group_item.set_meta("group_id", group.id)
				# Con algo escrito en el buscador, los grupos con resultados se abren solos.
				group_item.collapsed = query.is_empty() and bool(_collapsed.get(group.id, false))
			var item := _entry_list.create_item(group_item)
			item.set_text(0, group.labels[i])
			item.set_metadata(0, entry.id)
			item.set_text(1, SoundEntryGroups.STATUS_TEXT[status])
			item.set_custom_color(1, SoundEntryGroups.status_color(status))
			item.set_text_alignment(1, HORIZONTAL_ALIGNMENT_LEFT)
			var tip := "%s\nEstado: %s. %s\n\n%s" % [entry.name, SoundEntryGroups.STATUS_TEXT[status], SoundEntryGroups.STATUS_TIPS[status], _source_text(entry)]
			item.set_tooltip_text(0, tip)
			item.set_tooltip_text(1, tip)
			if status != SoundEntryGroups.Status.HAS_SOUND and tuning.can_create(entry):
				item.add_button(1, SoundUi.plus_texture(), 0, false, "Crear su sonido (con un archivo o recortando una grabación larga)")
			_entry_ids.append(entry.id)
			group_shown += 1
			shown += 1
		if group_item != null:
			group_item.set_text(1, "%d faltan" % group_missing if group_missing > 0 else "completo")
			group_item.set_custom_color(1, DevTheme.DANGER if group_missing > 0 else DevTheme.SUCCESS)
			group_item.set_text_alignment(1, HORIZONTAL_ALIGNMENT_RIGHT)
	_filling_entries = false
	if _entry_count != null:
		_entry_count.text = "Faltan %d de %d" % [missing_total, sources]
		_entry_count.tooltip_text = "Sonidos del juego (descubiertos solos en content/definitions) que todavía suenan con un provisional. Mostrando %d filas." % shown
	if not keep_id.is_empty():
		var again := _entry_item(keep_id)
		if again != null:
			_filling_entries = true
			again.select(0)
			_filling_entries = false
	if _entry_list.get_root().get_child_count() == 0:
		var none := _entry_list.create_item(root)
		none.set_text(0, "Nada coincide con «%s»." % query if not query.is_empty() else "No falta ningún sonido.")
		none.set_metadata(0, "")
		none.set_selectable(0, false)
		none.set_selectable(1, false)
		none.set_custom_color(0, DevTheme.TEXT_DIM)
	var fichas := controller.service.library.definitions.size() if controller.service.library != null else 0
	if fichas == 0:
		_library_chip.text = "Sonidos de prueba"
		_library_chip.tooltip_text = "Todavía no hay fichas en assets/sound: suena un sonido de prueba generado por código.\nSirve para oír las reglas (demora, lejanía, eco), no el realismo.\nCómo agregar grabaciones: en «Probar», elegí un sonido que diga «falta sonido» y tocá «Crear su sonido…»."
	else:
		_library_chip.text = "1 ficha del usuario" if fichas == 1 else "%d fichas del usuario" % fichas
		_library_chip.tooltip_text = "Fichas leídas de assets/sound. En la lista, en verde, lo que suena con sus grabaciones."
	_refresh_entry_action()


## Botón «Crear su sonido…» / «Cambiar sus grabaciones» según la fila elegida.
func _refresh_entry_action() -> void:
	if _entry_action == null:
		return
	var entry := selected_entry()
	_entry_action.disabled = entry == null
	if entry == null:
		_entry_action.text = "Elegí un sonido de la lista"
		_entry_action.theme_type_variation = &""
		_entry_action.tooltip_text = ""
		_refresh_unassign(null)
		return
	var status := entry_status(entry)
	_refresh_unassign(entry)
	if tuning.can_create(entry):
		_entry_action.text = "Crear su sonido…" if status == SoundEntryGroups.Status.MISSING else "Darle su propio sonido…"
		_entry_action.theme_type_variation = &"HeroButton"
		_entry_action.tooltip_text = "Elegí cómo: con un archivo de sonido de tu computadora, o recortando una grabación larga (video de combate) en la página «Analizar»."
	elif status == SoundEntryGroups.Status.TEST:
		_entry_action.text = "Sonido de prueba (sin ficha)"
		_entry_action.theme_type_variation = &""
		_entry_action.disabled = true
		_entry_action.tooltip_text = "Es un sonido de prueba general del juego: no se le crea una ficha."
	else:
		_entry_action.text = "Cambiar sus grabaciones"
		_entry_action.theme_type_variation = &""
		_entry_action.tooltip_text = "Abre la página «Ajustar»: volumen, alcance, grabaciones y capas de su ficha."


func _refresh_unassign(entry: SoundLabController.Entry) -> void:
	if _entry_unassign == null:
		return
	var can := entry != null and tuning.can_unassign(entry)
	_entry_unassign.visible = can
	if not can:
		return
	var definition := tuning.definition_for(entry)
	if SoundLibrary.source_keys(definition).size() > 1:
		_entry_unassign.tooltip_text = "Le saca a este sonido la ficha «%s» (Supr). Vuelve a «falta». La ficha y sus grabaciones siguen sonando en los otros sonidos que la usan.\nSe deshace con «Deshacer» o Ctrl+Z." % SoundLabController.cue_name(definition)
	else:
		_entry_unassign.tooltip_text = "Le saca su sonido (Supr): la ficha «%s» y sus grabaciones van a la Papelera (no se borran). Vuelve a «falta» y le podés crear otro.\nSe deshace con «Deshacer» o Ctrl+Z." % SoundLabController.cue_name(definition)


## JUG-252: «Quitar su sonido» del elegido en Probar. Un paso, sin confirmar: el aviso trae «Deshacer».
func unassign_selected() -> bool:
	var entry := selected_entry()
	if entry == null or not tuning.can_unassign(entry):
		return false
	controller.stop_loop_preview()
	var title := entry.name
	var info := tuning.unassign(entry)
	if info.is_empty():
		_undo_toast.say("No se pudo quitar: %s" % tuning.writer.last_error)
		return false
	_on_library_changed()
	var keep_id := entry.id
	var shared := str(info["kind"]) == "unlink"
	_undo_toast.push("«%s» quedó sin sonido%s." % [title, " (la ficha sigue en los otros que la usan)" if shared else " (su ficha está en la Papelera)"],
		func() -> String:
			var text := tuning.undo_unassign(info)
			if not text.is_empty():
				_on_library_changed()
				select_entry(keep_id)
			return text)
	return true


func undo_toast() -> SoundUndoToast:
	return _undo_toast


func tune_page() -> SoundTunePage:
	return _tune_page


func _build_undo_toast() -> void:
	_undo_toast = SoundUndoToast.new()
	_undo_toast.anchor_left = 0.5
	_undo_toast.anchor_right = 0.5
	_undo_toast.anchor_top = 1.0
	_undo_toast.anchor_bottom = 1.0
	_undo_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_undo_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Por encima de las barras de acciones de abajo (Disparar, Guardar, botones de la Biblioteca): no las tapa.
	_undo_toast.offset_top = -STATUS_H - TOAST_LIFT
	_undo_toast.offset_bottom = -STATUS_H - TOAST_LIFT
	_undo_toast.custom_minimum_size = Vector2(460, 0)
	_root.add_child(_undo_toast)
	_undo_toast.undone.connect(func(_text: String) -> void: _on_editor_saved())
	_tune_page.toast = _undo_toast
	_library_page.toast = _undo_toast
	_analyze_page.toast = _undo_toast


## «Crear su sonido…»: muestra las dos maneras (o abre Ajustar si ya tiene sonido).
func entry_action(entry_id: String = "") -> void:
	var entry := controller.find_entry(entry_id) if not entry_id.is_empty() else selected_entry()
	if entry == null:
		return
	if not entry_id.is_empty() and (selected_entry() == null or selected_entry().id != entry_id):
		select_entry(entry_id)
	if not tuning.can_create(entry):
		open_page("tune")
		return
	_menu_entry_id = entry.id
	_entry_menu.reset_size()
	var at := _entry_action.get_screen_position() + Vector2(0.0, _entry_action.size.y) if _entry_action.is_visible_in_tree() else get_viewport().get_mouse_position()
	_entry_menu.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


## Una de las dos maneras de crear el sonido de `entry_id`: 0 con un archivo (Ajustar), 1 recortando una grabación
## larga (Analizar).
func create_sound_for(entry_id: String, way: int) -> void:
	var entry := controller.find_entry(entry_id)
	if entry == null:
		return
	if selected_entry() == null or selected_entry().id != entry_id:
		select_entry(entry_id)
	if way == 0:
		open_page("tune")
		_tune_page.show_entry(entry)
		_tune_page.ask_create()
	else:
		open_page("analyze")
		_analyze_page.set_target_entry(entry)


func entry_menu() -> PopupMenu:
	return _entry_menu


# --- Editor de audio (JUG-204) ---

func _build_editor_page() -> void:
	_editor_page = SoundEditorPage.new()
	_editor_page.anchor_right = 1.0
	_editor_page.anchor_bottom = 1.0
	_editor_page.offset_left = LEFT_W
	_editor_page.offset_top = TOP_H
	_editor_page.offset_bottom = -STATUS_H
	_editor_page.visible = false
	_root.add_child(_editor_page)
	_editor_page.build(tuning)
	_editor_page.library_changed.connect(_on_editor_saved)


## El editor guardó grabaciones en una ficha: la lista, Revisar y Ajustar se ponen al día.
func _on_editor_saved() -> void:
	_on_library_changed()
	if _tune_page != null and _tune_page.entry != null:
		_tune_page.rebuild()


## «Editar…» en un archivo de la página Ajustar: abre el editor con esa grabación de la ficha.
func edit_file(definition: SoundEventDefinition, layer: int, path: String) -> void:
	open_page("edit")
	_editor_page.open_file(path, definition, layer)


func editor_page() -> SoundEditorPage:
	return _editor_page


# --- Biblioteca, Papelera y arrastrar desde Windows (JUG-205) ---

func _build_library_pages() -> void:
	_library_page = _full_page(SoundLibraryPage.new()) as SoundLibraryPage
	_library_page.build(tuning)
	_library_page.edit_requested.connect(edit_file)
	_library_page.library_changed.connect(_on_editor_saved)
	_library_page.import_requested.connect(func(paths: PackedStringArray, definition: SoundEventDefinition, layer: int) -> void:
		ask_import(paths, definition, layer))
	_trash_page = _full_page(SoundTrashPage.new()) as SoundTrashPage
	_trash_page.build(tuning)
	_trash_page.library_changed.connect(_on_editor_saved)
	_analyze_page = _full_page(SoundAnalyzePage.new()) as SoundAnalyzePage
	_analyze_page.build(tuning)
	_analyze_page.library_changed.connect(_on_editor_saved)
	_editor_page.audition_requested.connect(_on_audition_requested)
	_drop_dialog = SoundDestinationDialog.new()
	add_child(_drop_dialog)
	_drop_dialog.setup(tuning)
	_drop_dialog.name = "DropDialog"
	_drop_dialog.allow_new = true
	_drop_dialog.chosen.connect(_on_drop_chosen)
	_drop_dialog.create_requested.connect(_on_drop_create)


func _full_page(control: Control) -> Control:
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	control.offset_left = LEFT_W
	control.offset_top = TOP_H
	control.offset_bottom = -STATUS_H
	control.visible = false
	_root.add_child(control)
	return control


func library_page() -> SoundLibraryPage:
	return _library_page


func analyze_page() -> SoundAnalyzePage:
	return _analyze_page


func trash_page() -> SoundTrashPage:
	return _trash_page


func drop_dialog() -> SoundDestinationDialog:
	return _drop_dialog


func _on_files_dropped(files: PackedStringArray) -> void:
	handle_dropped_files(files, get_viewport().get_mouse_position())


## Archivos soltados desde Windows (Window.files_dropped). Pregunta la ficha y la capa destino: en la
## Biblioteca propone la capa que quedó bajo el puntero; en el Editor, la del archivo abierto; en Ajustar,
## la ficha elegida. Devuelve si abrió el diálogo.
func handle_dropped_files(files: PackedStringArray, at: Vector2 = Vector2(-1.0, -1.0)) -> bool:
	var definition: SoundEventDefinition = null
	var layer := SoundEventDefinition.LAYER_MAIN
	match page:
		"library":
			var target := _library_page.drop_target_at(at)
			definition = target.get("definition") as SoundEventDefinition
			layer = int(target.get("layer", layer))
		"edit":
			if _editor_page.session.belongs_to_definition():
				definition = _editor_page.session.definition
				layer = _editor_page.session.layer
			else:
				definition = _editor_page.save_target()
		_:
			var entry := selected_entry()
			definition = tuning.definition_for(entry) if entry != null else null
	return ask_import(files, definition, layer)


## Pregunta dónde van `files` (proponiendo esa ficha y capa) y los agrega con el origen que se anote.
func ask_import(files: PackedStringArray, definition: SoundEventDefinition = null, layer: int = SoundEventDefinition.LAYER_MAIN) -> bool:
	_drop_files = PackedStringArray()
	var skipped := PackedStringArray()
	for path in files:
		if SoundLibrary.AUDIO_EXTENSIONS.has(path.get_extension().to_lower()):
			_drop_files.append(path)
		else:
			skipped.append(path.get_file())
	if _drop_files.is_empty():
		_notify("Solo se pueden agregar sonidos WAV, Ogg o MP3%s." % ((" (no: %s)" % ", ".join(skipped)) if not skipped.is_empty() else ""), false)
		return false
	if tuning.all_definitions().is_empty():
		_notify("Todavía no hay fichas donde agregarlos: elegí un sonido en «Probar» y, en «Ajustar», «Crear ficha con una grabación…».", false)
		return false
	# JUG-213: en orden alfabético, el mismo con que se emparejan al reemplazar varios.
	_drop_files.sort()
	var names := PackedStringArray()
	for path in _drop_files:
		names.append(path.get_file())
	var info := "Vas a agregar: %s. Se copian a la ficha (el original de tu computadora no se toca); Ogg y MP3 se pasan a WAV.%s" % [
		", ".join(names) if names.size() <= 4 else "%s y %d más" % [", ".join(names.slice(0, 3)), names.size() - 3],
		(" No se agregan (no son sonidos): %s." % ", ".join(skipped)) if not skipped.is_empty() else ""]
	var title := "Agregar %s" % (names[0] if names.size() == 1 else "%d sonidos" % names.size())
	return _drop_dialog.ask(title, info, _drop_files.size(), {}, definition, layer, true, names)


func _on_drop_chosen(definition: SoundEventDefinition, layer: int, replace_path: String, origin: Dictionary) -> void:
	var replaced := _drop_dialog.replace_paths()
	var paths := tuning.import_files(definition, layer, _drop_files, origin, replace_path, replaced if replaced.size() > 1 else PackedStringArray())
	_drop_files = PackedStringArray()
	var error := tuning.writer.last_error
	if paths.is_empty():
		_notify(error if not error.is_empty() else "No se pudo agregar.", false)
		return
	_on_editor_saved()
	if _library_page.visible:
		_library_page.select_path(paths[0])
	var where := "la capa %s de «%s»" % [SoundEventDefinition.LAYER_TEXT[layer], definition.display_name if not definition.display_name.is_empty() else definition.event_id]
	var text := "Agregado %s en %s." % [paths[0].get_file(), where] if paths.size() == 1 else "Agregados %d archivos en %s (%s…)." % [paths.size(), where, paths[0].get_file()]
	if replaced.size() > 1:
		text += " Reemplazaron a %d archivos (por orden), que quedaron en la papelera." % replaced.size()
	elif not replace_path.is_empty():
		text += " %s quedó en la papelera." % replace_path.get_file()
	_notify(text + (" Aviso: " + error if not error.is_empty() else "") + " Se deshace con «Deshacer» en Ajustar.", error.is_empty())


## JUG-252: «En una ficha nueva» del diálogo: crea la ficha de `entry` con el primer archivo como grabación principal
## y agrega los demás en `layer` (el motor y las orugas, en bucle, siempre en la principal).
func _on_drop_create(entry: SoundLabController.Entry, layer: int, origin: Dictionary) -> void:
	var files := _drop_files
	_drop_files = PackedStringArray()
	if files.is_empty() or entry == null:
		return
	var definition := tuning.create_definition(entry, files[0], origin)
	if definition == null:
		_notify(tuning.writer.last_error if not tuning.writer.last_error.is_empty() else "No se pudo crear la ficha.", false)
		return
	var added := 1
	if files.size() > 1:
		var target := SoundEventDefinition.LAYER_MAIN if entry.source != null and entry.source.loop else layer
		added += tuning.import_files(definition, target, files.slice(1), origin).size()
	_on_editor_saved()
	_notify("Ficha creada para «%s» con %s. Ya suena en el juego: probalo con «Disparar»." % [entry.name,
		"1 archivo" if added == 1 else "%d archivos" % added], true)


## «Probar en el juego» del editor: el laboratorio lo hace sonar (la función la tiene SoundLabController).
func _on_audition_requested(clip: SoundClip, layer: StringName, distance_m: float, place: StringName) -> void:
	if not controller.has_method("audition_clip"):
		_editor_page.show_message("«Probar en el juego» todavía no está listo en el laboratorio (lo hace otra parte del proyecto). Probá más tarde.", false)
		return
	# La copia en memoria se hace sobre la ficha del archivo abierto (archivo suelto: null, y el laboratorio
	# usa la del último sonido disparado).
	controller.set("audition_definition", _editor_page.session.definition if _editor_page.session.belongs_to_definition() else null)
	_shown_shot = null
	controller.call("audition_clip", clip, layer, distance_m, place)
	var text := "Sonando en el juego a %d m, %s. Se oye con la demora y la lejanía de esa distancia." % [roundi(distance_m), SoundEditorPage.place_text(place)]
	var note := str(_shown_shot.get("audition_note")) if _shown_shot != null and "audition_note" in _shown_shot else ""
	if not note.is_empty():
		text += " Nota: %s." % note.trim_suffix(".")
	_editor_page.show_message(text)


## Un aviso en la página que se ve.
func _notify(text: String, ok: bool) -> void:
	match page:
		"library":
			_library_page.show_message(text, ok)
		"trash":
			_trash_page.show_message(text, ok)
		"edit":
			_editor_page.show_message(text, ok)
		"tune":
			if _tune_page != null:
				_tune_page.show_message(text, ok)
		_:
			_entry_info.text = text


# --- Barra superior -----------------------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "TopBar"
	bar.theme_type_variation = &"TopBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = TOP_H
	_root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var logo := EditorIcon.make("diamond", 18)
	logo.color = DevTheme.ACCENT
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(logo)
	var title := Label.new()
	title.text = "Laboratorio de sonido"
	title.theme_type_variation = &"BarTitleLabel"
	row.add_child(title)
	row.add_child(VSeparator.new())
	_library_chip = DevTheme.chip(Label.new(), DevTheme.ACCENT)
	_library_chip.name = "LibraryChip"
	_library_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_library_chip.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_library_chip)
	row.add_child(_spacer())
	row.add_child(_button("Recargar sonidos", reload_sounds,
		"Vuelve a leer las carpetas de assets/sound.\nUsalo después de copiar grabaciones a mano o cambiar una ficha en el editor.\nLas perillas sin guardar de la página Ajustar se conservan."))
	_mute_button = _button("Silenciar · M", func() -> void: set_muted(_mute_button.button_pressed),
		"Apaga el sonido del laboratorio para que no moleste (tecla M).\nLos números y la línea de tiempo siguen funcionando.")
	_mute_button.name = "MuteButton"
	_mute_button.toggle_mode = true
	row.add_child(_mute_button)
	row.add_child(VSeparator.new())
	row.add_child(_button("Salir al menú", exit_to_menu, "Vuelve al menú del modo DEV (Esc)"))


# --- Barra de páginas ---------------------------------------------------------------------------------

func _build_left_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "PageBar"
	bar.anchor_bottom = 1.0
	bar.offset_top = TOP_H
	bar.offset_bottom = -STATUS_H
	bar.offset_right = LEFT_W
	bar.add_theme_stylebox_override("panel", DevTheme.bar_style(true))
	_root.add_child(bar)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	bar.add_child(column)
	for info in PAGES:
		var button := Button.new()
		button.name = "Page_" + str(info["id"])
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(LEFT_W - 12, 56)
		button.tooltip_text = str(info["tip"])
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 3)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := EditorIcon.make(str(info["icon"]), 22)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(icon)
		var label := Label.new()
		label.text = str(info["name"])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 12)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)
		button.add_child(box)
		var id := str(info["id"])
		button.pressed.connect(func() -> void: open_page(id))
		column.add_child(button)
		_page_buttons[id] = {"button": button, "icon": icon, "label": label}
	# Número de problemas sobre «Revisar».
	var check_button: Button = _page_buttons["check"]["button"]
	_check_badge = Label.new()
	_check_badge.name = "CheckBadge"
	_check_badge.add_theme_font_size_override("font_size", 10)
	_check_badge.add_theme_color_override("font_color", DevTheme.ON_ACCENT)
	var badge_style := DevTheme.box(DevTheme.DANGER, DevTheme.DANGER, 0, 8)
	badge_style.content_margin_left = 5
	badge_style.content_margin_right = 5
	badge_style.content_margin_top = 0
	badge_style.content_margin_bottom = 0
	_check_badge.add_theme_stylebox_override("normal", badge_style)
	_check_badge.position = Vector2(LEFT_W - 36, 3)
	_check_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_check_badge.visible = false
	check_button.add_child(_check_badge)


# --- Panel derecho ------------------------------------------------------------------------------------

func _build_right_panel() -> void:
	_right = PanelContainer.new()
	_right.name = "RightPanel"
	_right.anchor_left = 1.0
	_right.anchor_right = 1.0
	_right.anchor_bottom = 1.0
	_right.offset_left = -RIGHT_W
	_right.offset_top = TOP_H
	_right.offset_bottom = -STATUS_H
	var style := DevTheme.box(DevTheme.PANEL_ALT, DevTheme.LINE, 0)
	style.border_width_left = 1
	style.content_margin_left = 14
	style.content_margin_right = 6
	style.content_margin_top = 12
	style.content_margin_bottom = 10
	_right.add_theme_stylebox_override("panel", style)
	_root.add_child(_right)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right.add_child(scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	_build_play_page(_page(pages, "play"))
	_tune_page = SoundTunePage.new()
	_page(pages, "tune").add_child(_tune_page)
	_tune_page.build(tuning)
	_tune_page.library_changed.connect(_on_library_changed)
	_tune_page.edit_requested.connect(edit_file)
	_build_check_page(_page(pages, "check"))


func _page(parent: VBoxContainer, id: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = "Page_" + id
	section.add_theme_constant_override("separation", 8)
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Margen derecho para la barra de desplazamiento.
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_right", 10)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(section)
	parent.add_child(margin)
	_page_sections[id] = margin
	return section


func _build_play_page(box: VBoxContainer) -> void:
	box.add_child(_step_title("1", "Qué suena"))
	box.add_child(_hint("Buscá o elegí un sonido (doble clic lo dispara). En rojo, lo que todavía no tiene sonido: el «+» lo crea."))
	_entry_search = LineEdit.new()
	_entry_search.name = "EntrySearch"
	_entry_search.placeholder_text = "Buscar: Bradley, motor, granada…  (Ctrl+F)"
	_entry_search.clear_button_enabled = true
	_entry_search.tooltip_text = "Escribí parte del nombre (sin importar tildes). Busca en el nombre, el grupo y la clave.\nAbajo: pasar a la lista · Esc: dejar de escribir"
	_entry_search.text_changed.connect(func(_text: String) -> void: refresh_entries())
	_entry_search.gui_input.connect(_on_search_input)
	box.add_child(_entry_search)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	_missing_only = CheckBox.new()
	_missing_only.name = "EntryMissingOnly"
	_missing_only.text = "Solo los que faltan"
	_missing_only.focus_mode = Control.FOCUS_NONE
	_missing_only.tooltip_text = "Muestra solo los sonidos del juego sin grabación propia («falta sonido» o «provisional»)."
	_missing_only.toggled.connect(func(_on: bool) -> void: refresh_entries())
	filter_row.add_child(_missing_only)
	filter_row.add_child(_spacer())
	_entry_count = DevTheme.chip(Label.new(), DevTheme.DANGER)
	_entry_count.name = "EntryCount"
	_entry_count.mouse_filter = Control.MOUSE_FILTER_PASS
	_entry_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	filter_row.add_child(_entry_count)
	box.add_child(filter_row)
	_entry_list = Tree.new()
	_entry_list.name = "EntryList"
	_entry_list.custom_minimum_size = Vector2(0, 190)
	_entry_list.columns = 2
	_entry_list.hide_root = true
	_entry_list.select_mode = Tree.SELECT_ROW
	_entry_list.focus_mode = Control.FOCUS_ALL
	_entry_list.set_column_expand(0, true)
	_entry_list.set_column_expand(1, false)
	_entry_list.set_column_custom_minimum_width(1, 100)
	_entry_list.set_column_clip_content(0, true)
	_entry_list.item_selected.connect(func() -> void:
		if not _filling_entries:
			_on_entry_selected())
	_entry_list.item_activated.connect(func() -> void:
		var item := _entry_list.get_selected()
		if item != null and not str(item.get_metadata(0)).is_empty():
			fire_once())
	_entry_list.item_collapsed.connect(func(item: TreeItem) -> void:
		if not _filling_entries and item.has_meta("group_id") and _entry_search.text.strip_edges().is_empty():
			_collapsed[str(item.get_meta("group_id"))] = item.collapsed)
	_entry_list.button_clicked.connect(func(item: TreeItem, _column: int, _id: int, _mouse: int) -> void:
		entry_action(str(item.get_metadata(0))))
	box.add_child(_entry_list)
	var action_row := HBoxContainer.new()
	action_row.name = "EntryActionRow"
	action_row.add_theme_constant_override("separation", 6)
	box.add_child(action_row)
	_entry_action = _button("Crear su sonido…", func() -> void: entry_action(), "")
	_entry_action.name = "EntryAction"
	_entry_action.focus_mode = Control.FOCUS_NONE
	_entry_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_child(_entry_action)
	# JUG-252: quitarle el sonido elegido por error (vuelve a «falta»; se deshace con el aviso o Ctrl+Z).
	_entry_unassign = _button("Quitar su sonido", func() -> void: unassign_selected(), "")
	_entry_unassign.name = "EntryUnassign"
	_entry_unassign.focus_mode = Control.FOCUS_NONE
	_entry_unassign.add_theme_color_override("font_color", DevTheme.DANGER)
	action_row.add_child(_entry_unassign)
	_entry_menu = PopupMenu.new()
	_entry_menu.name = "EntryActionMenu"
	_entry_menu.theme = DevTheme.shared()
	_entry_menu.add_item("Con un archivo de sonido (WAV, Ogg o MP3)…", 0)
	_entry_menu.set_item_tooltip(0, "Página «Ajustar» → «Crear ficha con una grabación…»: elegís el archivo y anotás de dónde sale.")
	_entry_menu.add_item("Recortando una grabación larga (página «Analizar»)…", 1)
	_entry_menu.set_item_tooltip(1, "Abrí un video de combate o un wartape, revisá los trozos y guardalos en la ficha nueva de este sonido.")
	_entry_menu.id_pressed.connect(func(id: int) -> void: create_sound_for(_menu_entry_id, id))
	add_child(_entry_menu)
	_entry_info = _hint("")
	_entry_info.name = "EntryInfo"
	box.add_child(_entry_info)
	_build_loop_box(box)
	_build_flight_box(box)
	box.add_child(HSeparator.new())

	box.add_child(_step_title("2", "Dónde está la fuente"))
	box.add_child(_hint("Clic en el círculo o en el suelo de la vista. El centro es donde escuchás."))
	_map = SoundListeningMap.new()
	_map.name = "ListeningMap"
	_map.custom_minimum_size = Vector2(0, 230)
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.band_edges = controller.service.settings.band_edges_m
	_map.picked.connect(func(distance: float, angle: float) -> void: controller.place_relative(distance, angle))
	box.add_child(_map)
	var header := HBoxContainer.new()
	var label := _field_label("Distancia")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	_distance_value = Label.new()
	_distance_value.name = "DistanceValue"
	header.add_child(_distance_value)
	box.add_child(header)
	_distance_slider = HSlider.new()
	_distance_slider.name = "DistanceSlider"
	_distance_slider.min_value = SoundListeningMap.MIN_DISTANCE_M
	_distance_slider.max_value = SoundListeningMap.MAX_DISTANCE_M
	_distance_slider.exp_edit = true
	_distance_slider.step = 1.0
	_distance_slider.tooltip_text = "Distancia en el suelo entre la fuente y el punto de escucha.\nEl sonido tarda 1 segundo cada 343 m."
	_distance_slider.focus_mode = Control.FOCUS_NONE
	_style_slider(_distance_slider)
	_distance_slider.value_changed.connect(func(value: float) -> void:
		if _distance_dragging:
			set_source_distance(value))
	_distance_slider.drag_started.connect(func() -> void: _distance_dragging = true)
	_distance_slider.drag_ended.connect(func(_changed: bool) -> void: _distance_dragging = false)
	box.add_child(_distance_slider)
	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 4)
	for meters in QUICK_DISTANCES:
		var button := _button("%d m" % meters, set_source_distance.bind(float(meters)),
			"Poner la fuente a %d m, en la misma dirección" % meters)
		button.name = "Quick%d" % meters
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		quick.add_child(button)
	box.add_child(quick)
	_aim_box = VBoxContainer.new()
	_aim_box.add_child(_field_label("Hacia dónde tira el arma"))
	_aim_list = _option(["La bala pasa a tu lado (se oye el crack)", "Tira hacia otro lado (sin crack)"])
	_aim_list.name = "AimList"
	_aim_list.tooltip_text = "El crack es el latigazo de una bala más rápida que el sonido que pasa cerca.\nLlega antes que el estampido del arma."
	_aim_list.item_selected.connect(func(index: int) -> void: controller.aim = index as SoundLabController.Aim)
	_aim_box.add_child(_aim_list)
	# JUG-203: el impacto de la bala en el suelo se puede apagar para oír solo el arma.
	_impact_check = CheckBox.new()
	_impact_check.name = "ImpactCheck"
	_impact_check.text = "Impacto de la bala"
	_impact_check.button_pressed = controller.impacts_on()
	_impact_check.focus_mode = Control.FOCUS_NONE
	_impact_check.tooltip_text = "El golpe de la bala donde para (tierra, ladrillo, metal…).
Sin marcar: solo se oye el arma. Vale solo en el laboratorio: en la partida siempre suena."
	_impact_check.toggled.connect(func(on: bool) -> void: controller.set_impacts(on))
	_aim_box.add_child(_impact_check)
	box.add_child(_aim_box)


func _on_search_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	if key.physical_keycode == KEY_ESCAPE or key.physical_keycode == KEY_DOWN or key.physical_keycode == KEY_ENTER:
		_entry_list.grab_focus()
		if selected_entry() == null:
			var first := visible_entry_ids()
			if not first.is_empty():
				select_entry(first[0])
		_entry_search.accept_event()


## JUG-252: motor y orugas: se oyen en bucle a la marcha elegida (lo mismo que hace el juego al andar).
func _build_loop_box(box: VBoxContainer) -> void:
	_loop_box = VBoxContainer.new()
	_loop_box.name = "LoopBox"
	_loop_box.add_theme_constant_override("separation", 4)
	var header := HBoxContainer.new()
	var title := _field_label("Marcha del vehículo")
	title.tooltip_text = "En el juego el motor suena más fuerte y agudo al acelerar, y las orugas más cuanto más rápido anda.\nMové la marcha mientras suena para oír cómo cambia."
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_loop_value = Label.new()
	_loop_value.name = "LoopValue"
	header.add_child(_loop_value)
	_loop_box.add_child(header)
	_loop_slider = HSlider.new()
	_loop_slider.name = "LoopSlider"
	_loop_slider.min_value = 0.0
	_loop_slider.max_value = 100.0
	_loop_slider.step = 1.0
	_loop_slider.value = controller.loop_throttle() * 100.0
	_loop_slider.focus_mode = Control.FOCUS_NONE
	_loop_slider.tooltip_text = "0 %: parado (motor en ralentí, orugas quietas) · 100 %: a fondo, a la velocidad máxima en campo."
	_style_slider(_loop_slider)
	_loop_slider.value_changed.connect(func(value: float) -> void:
		controller.set_loop_throttle(value / 100.0)
		_refresh_loop_box(selected_entry()))
	_loop_box.add_child(_loop_slider)
	var ends := HBoxContainer.new()
	var idle := DevTheme.dim(Label.new())
	idle.text = "parado"
	idle.add_theme_font_size_override("font_size", 11)
	idle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ends.add_child(idle)
	var full := DevTheme.dim(Label.new())
	full.text = "a fondo"
	full.add_theme_font_size_override("font_size", 11)
	ends.add_child(full)
	_loop_box.add_child(ends)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_loop_button = _button("Oír en bucle", toggle_loop_preview, "Suena sin parar a la marcha elegida, desde la fuente (otra vez: parar).")
	_loop_button.name = "LoopButton"
	_loop_button.toggle_mode = true
	_loop_button.focus_mode = Control.FOCUS_NONE
	row.add_child(_loop_button)
	_loop_whole = CheckBox.new()
	_loop_whole.name = "LoopWhole"
	_loop_whole.text = "Motor y orugas juntos"
	_loop_whole.button_pressed = true
	_loop_whole.focus_mode = Control.FOCUS_NONE
	_loop_whole.tooltip_text = "Marcado: suenan todas las partes en bucle del vehículo (como en el juego). Sin marcar: solo la elegida."
	_loop_whole.toggled.connect(func(_on: bool) -> void:
		if controller.is_loop_preview():
			_start_loop(selected_entry()))
	row.add_child(_loop_whole)
	_loop_box.add_child(row)
	_loop_box.visible = false
	box.add_child(_loop_box)


## «Oír en bucle» / «Parar».
func toggle_loop_preview() -> void:
	if controller.is_loop_preview():
		controller.stop_loop_preview()
	else:
		_start_loop(selected_entry())
	_refresh_loop_box(selected_entry())


func _start_loop(entry: SoundLabController.Entry) -> void:
	if entry == null or entry.source == null or not entry.source.loop:
		return
	controller.stop()
	controller.start_loop_preview(entry, _loop_whole.button_pressed)


func _refresh_loop_box(entry: SoundLabController.Entry) -> void:
	if _loop_box == null:
		return
	_loop_box.visible = entry != null and entry.source != null and entry.source.loop
	if not _loop_box.visible:
		return
	var throttle := controller.loop_throttle()
	_loop_value.text = "%d %%  ·  %d km/h" % [roundi(throttle * 100.0), roundi(controller.loop_speed_mps(entry) * 3.6)]
	var on := controller.is_loop_preview()
	_loop_button.set_pressed_no_signal(on)
	_loop_button.text = "Parar" if on else "Oír en bucle"


## JUG-199 (S-3): mortero, artillería y Grad: con el disparo de la pieza y el vuelo, sin esperar o solo
## la explosión.
func _build_flight_box(box: VBoxContainer) -> void:
	_flight_box = VBoxContainer.new()
	_flight_box.name = "FlightBox"
	_flight_box.add_theme_constant_override("separation", 4)
	_flight_box.add_child(_field_label("Cómo llega"))
	_flight_list = _option(["Con el disparo de la pieza y el vuelo real", "Sin esperar: vuelo de 4 s, la pieza más cerca", "Solo la explosión, al instante"])
	_flight_list.name = "FlightList"
	_flight_list.tooltip_text = "Real: la pieza dispara desde lejos, se oye su disparo, después el silbido y al final la explosión.\nSin esperar: lo mismo, más corto (la pieza se acerca: el orden de llegada no cambia).\nSolo la explosión: como una granada."
	_flight_list.item_selected.connect(func(index: int) -> void:
		controller.arrival = index as SoundLabController.Arrival
		_refresh_flight_box(selected_entry()))
	_flight_box.add_child(_flight_list)
	# JUG-201: el Grad dispara la andanada completa (o un solo cohete, para oír mejor cada capa).
	_salvo_check = CheckBox.new()
	_salvo_check.name = "SalvoCheck"
	_salvo_check.button_pressed = controller.full_salvo
	_salvo_check.focus_mode = Control.FOCUS_NONE
	_salvo_check.toggled.connect(func(on: bool) -> void:
		controller.full_salvo = on
		_refresh_flight_box(selected_entry()))
	_flight_box.add_child(_salvo_check)
	_flight_hint = _hint("")
	_flight_hint.name = "FlightHint"
	_flight_box.add_child(_flight_hint)
	_flight_box.visible = false
	box.add_child(_flight_box)


func _refresh_flight_box(entry: SoundLabController.Entry) -> void:
	if _flight_box == null:
		return
	_flight_box.visible = SoundLabController.flies(entry)
	if not _flight_box.visible:
		return
	if _flight_list.selected != int(controller.arrival):
		_flight_list.select(int(controller.arrival))
	var salvo := maxi(entry.explosive.salvo_count, 1)
	_salvo_check.visible = salvo > 1 and controller.arrival != SoundLabController.Arrival.INSTANT
	_salvo_check.text = "Andanada completa: %d cohetes, uno cada %s s" % [salvo, _decimal(entry.explosive.salvo_interval_s, 1)]
	_salvo_check.tooltip_text = "Como en la partida: %d cohetes que caen repartidos en %d m alrededor de la fuente.\nSin marcar: uno solo (se oye mejor cada capa)." % [
		salvo, roundi(entry.explosive.salvo_spread_m)]
	if _salvo_check.button_pressed != controller.full_salvo:
		_salvo_check.set_pressed_no_signal(controller.full_salvo)
	if controller.arrival == SoundLabController.Arrival.INSTANT:
		_flight_hint.text = "Explota al instante en la fuente, sin disparo lejano ni silbido."
		return
	var plan := controller.flight_plan(entry)
	_flight_hint.text = "Vuelo de %s s. La pieza está %s m detrás de la fuente (a %s m de vos): su disparo llega a los %s s." % [
		_decimal(float(plan["flight"]), 0 if is_equal_approx(float(plan["flight"]), roundf(float(plan["flight"]))) else 1),
		_thousands(float(plan["battery"])), _thousands(float(plan["listener_distance"])), _decimal(float(plan["launch_delay"]), 1)]
	var count := controller.salvo_count(entry)
	if count > 1:
		_flight_hint.text += " Los %d cohetes caen en %s s." % [count, _decimal((count - 1) * entry.explosive.salvo_interval_s, 1)]


func _build_check_page(box: VBoxContainer) -> void:
	box.add_child(_step_title("", "Revisar los sonidos"))
	box.add_child(_hint("Busca problemas en las grabaciones y fichas de assets/sound: grabaciones que faltan, formato inconveniente y origen sin anotar. Solo informa: no cambia nada."))
	var run := _button("Revisar ahora", _run_check, "Vuelve a leer las carpetas y revisa todo")
	run.name = "RunCheckButton"
	run.theme_type_variation = &"BigButton"
	box.add_child(run)
	_check_time = _hint("")
	box.add_child(_check_time)
	_check_summary = HBoxContainer.new()
	_check_summary.name = "CheckSummary"
	_check_summary.add_theme_constant_override("separation", 6)
	box.add_child(_check_summary)
	_check_results = VBoxContainer.new()
	_check_results.name = "CheckResults"
	_check_results.add_theme_constant_override("separation", 6)
	box.add_child(_check_results)
	box.add_child(HSeparator.new())
	box.add_child(_field_label("Cómo agregar un sonido"))
	box.add_child(_hint("Lo más fácil: elegí el sonido en «Probar» y, en la página «Ajustar», tocá «Crear ficha con una grabación…». El laboratorio copia el archivo, crea la ficha y anota el origen.\nA mano: carpeta en assets/sound con main/ (o shot/ para armas), las grabaciones (mono, 48 000 Hz), la ficha .tres y origen.cfg; después «Recargar sonidos»."))
	var buttons := HBoxContainer.new()
	var guide := _button("Abrir la guía", func() -> void: OS.shell_open(ProjectSettings.globalize_path(GUIDE_PATH)),
		"Abre assets/sound/LEEME.md: la guía paso a paso")
	guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(guide)
	var folder := _button("Abrir la carpeta", func() -> void: OS.shell_open(ProjectSettings.globalize_path(controller.service.library_root)),
		"Abre la carpeta assets/sound en el explorador de archivos")
	folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(folder)
	box.add_child(buttons)


func _run_check() -> void:
	var validator := controller.validate()
	var old_missing := _check_results.get_node_or_null("MissingSounds") as FoldableContainer
	if old_missing != null:
		_missing_folded = old_missing.folded
	# JUG-252: se sacan ya del árbol (no al final del cuadro): así los nombres no cambian y el plegado de «Falta
	# sonido» se puede recordar (antes la captura abría la vieja, que se borraba).
	for child in _check_summary.get_children():
		_check_summary.remove_child(child)
		child.queue_free()
	for child in _check_results.get_children():
		_check_results.remove_child(child)
		child.queue_free()
	var fichas := controller.service.library.definitions.size() if controller.service.library != null else 0
	_check_time.text = "Revisado: %s, %s." % ["1 ficha" if fichas == 1 else "%d fichas" % fichas,
		"1 archivo" if validator.files_checked == 1 else "%d archivos" % validator.files_checked]
	_check_summary.add_child(_chip("Errores: %d" % validator.errors.size(), DevTheme.DANGER if not validator.errors.is_empty() else DevTheme.TEXT_DIM))
	_check_summary.add_child(_chip("Avisos: %d" % validator.warnings.size(), DevTheme.ACCENT if not validator.warnings.is_empty() else DevTheme.TEXT_DIM))
	_check_summary.add_child(_chip("Origen desconocido: %d" % validator.replace_before_release.size(), DevTheme.TEXT_DIM))
	if fichas == 0 and validator.errors.is_empty() and validator.warnings.is_empty():
		_check_results.add_child(_hint("No hay fichas todavía: no hay nada que revisar. El juego usa sonidos de prueba."))
	_add_check_group("Errores: hay que arreglarlos", validator.errors, DevTheme.DANGER)
	_add_check_group("Avisos: conviene arreglarlos", validator.warnings, DevTheme.ACCENT)
	_add_check_group("Origen desconocido: reemplazar antes de publicar el juego", validator.replace_before_release, DevTheme.TEXT_DIM)
	# JUG-251: las fuentes del juego (vehículos, armas, explosivos…) que todavía suenan con un provisional.
	if validator.sources_checked > 0 and not validator.missing_sounds.is_empty():
		_check_results.add_child(_missing_list(validator))
	if not validator.not_checked.is_empty():
		_add_check_group("Sin comprobar si son mono (Ogg)", validator.not_checked, DevTheme.TEXT_DIM)
	if not validator.credits.is_empty():
		var fold := FoldableContainer.new()
		fold.title = "Texto para los créditos (%d)" % validator.credits.size()
		fold.folded = true
		var credits := _hint("\n".join(validator.credits))
		fold.add_child(credits)
		_check_results.add_child(fold)
	var problems := validator.errors.size() + validator.warnings.size()
	_check_badge.text = str(problems)
	_check_badge.visible = problems > 0


## JUG-252: «Falta sonido» con una fila por sonido, agrupada por dueño: clic → «Probar» con ese sonido elegido y las
## dos maneras de crearlo. Recuerda si estaba abierta o plegada.
func _missing_list(validator: SoundValidator) -> Control:
	var missing := FoldableContainer.new()
	missing.name = "MissingSounds"
	missing.title = "Falta sonido: %d de %d" % [validator.missing_sounds.size(), validator.sources_checked]
	missing.tooltip_text = "Sonidos del juego (descubiertos solos en content/definitions) que todavía suenan con un sonido provisional.\nHacé clic en uno para ir a crearlo."
	missing.folded = _missing_folded
	missing.folding_changed.connect(func(is_folded: bool) -> void: _missing_folded = is_folded)
	var lines := VBoxContainer.new()
	lines.name = "MissingRows"
	lines.add_theme_constant_override("separation", 2)
	lines.add_child(_hint("Clic en un sonido: lo elige en «Probar» y muestra cómo crearlo."))
	var entries: Array[SoundLabController.Entry] = []
	var texts := {}
	var loose := PackedStringArray()
	for i in validator.missing_sources.size():
		var entry := _entry_for_source(validator.missing_sources[i])
		if entry == null:
			loose.append(validator.missing_sounds[i])
			continue
		if not entries.has(entry):
			entries.append(entry)
			texts[entry.id] = validator.missing_sounds[i]
	for group in SoundEntryGroups.build(entries):
		var heading := _field_label(group.title)
		heading.add_theme_color_override("font_color", DevTheme.TEXT_DIM)
		heading.add_theme_font_size_override("font_size", 12)
		lines.add_child(heading)
		for i in group.entries.size():
			var entry := group.entries[i]
			var row := Button.new()
			row.name = "Missing_" + entry.id.validate_node_name()
			row.text = group.labels[i]
			row.flat = true
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.focus_mode = Control.FOCUS_NONE
			row.clip_text = true
			row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			row.add_theme_color_override("font_color", DevTheme.DANGER)
			row.add_theme_color_override("font_hover_color", DevTheme.ACCENT)
			row.add_theme_font_size_override("font_size", 13)
			var flat := StyleBoxEmpty.new()
			flat.content_margin_left = 10
			flat.content_margin_top = 1
			flat.content_margin_bottom = 1
			for state in ["normal", "pressed", "disabled", "focus"]:
				row.add_theme_stylebox_override(state, flat)
			var hover := DevTheme.box(DevTheme.HOVER, DevTheme.HOVER, 0, 3)
			hover.content_margin_left = 10
			hover.content_margin_top = 1
			hover.content_margin_bottom = 1
			row.add_theme_stylebox_override("hover", hover)
			row.tooltip_text = "%s\n\nClic: ir a crearlo." % str(texts.get(entry.id, entry.name))
			row.pressed.connect(go_to_create.bind(entry.id))
			lines.add_child(row)
	for line in loose:
		var label := _hint("• " + line)
		label.tooltip_text = line
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		lines.add_child(label)
	missing.add_child(lines)
	return missing


## La fila del laboratorio de una fuente del validador (los impactos por material son los impactos de prueba).
func _entry_for_source(source: SoundSource) -> SoundLabController.Entry:
	for entry in controller.entries():
		if entry.source != null and entry.source.key == source.key:
			return entry
	if source.kind == SoundSource.KIND_MATERIAL:
		for entry in controller.entries():
			if entry.kind == SoundLabController.Kind.CUE and SoundLabTuning._test_material(entry) == source.owner_id:
				return entry
	return null


## JUG-252: desde «Falta sonido» de Revisar: vuelve a «Probar» con ese sonido elegido y abre «Crear su sonido…».
func go_to_create(entry_id: String) -> void:
	open_page("play")
	select_entry(entry_id)
	entry_action(entry_id)


func _add_check_group(title: String, lines: PackedStringArray, color: Color) -> void:
	if lines.is_empty():
		return
	var heading := _field_label(title)
	heading.add_theme_color_override("font_color", color)
	# JUG-199: los títulos largos se parten en líneas (no ensanchan el panel).
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.custom_minimum_size = Vector2(120, 0)
	_check_results.add_child(heading)
	for line in lines:
		var label := _hint("• " + _short_paths(line))
		label.tooltip_text = line
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		_check_results.add_child(label)


## Las rutas largas se acortan para leerlas mejor (la ayuda tiene el texto completo).
static func _short_paths(text: String) -> String:
	return text.replace("res://assets/sound/", "").replace("res://", "")


# --- Sobre la vista -----------------------------------------------------------------------------------

func _build_heard_panel() -> void:
	var panel := PanelContainer.new()
	_heard_panel = panel
	panel.name = "HeardPanel"
	panel.position = Vector2(LEFT_W + GAP, TOP_H + GAP)
	panel.custom_minimum_size = Vector2(HEARD_W, 0)
	var style := DevTheme.box(Color(DevTheme.PANEL, 0.94), DevTheme.LINE, 1, 6)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Lo que se oyó"
	title.theme_type_variation = &"BarTitleLabel"
	header.add_child(title)
	_heard_title = DevTheme.dim(Label.new())
	_heard_title.name = "HeardTitle"
	_heard_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heard_title.clip_text = true
	_heard_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_heard_title)
	_heard_chip = DevTheme.chip(Label.new(), DevTheme.ACCENT)
	_heard_chip.name = "HeardChip"
	_heard_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_heard_chip.visible = false
	header.add_child(_heard_chip)
	column.add_child(header)
	_heard_empty = _hint("Todavía no sonó nada. Elegí un sonido a la derecha y apretá «Disparar» (Espacio).")
	_heard_empty.name = "HeardEmpty"
	column.add_child(_heard_empty)
	_heard_body = VBoxContainer.new()
	_heard_body.name = "HeardBody"
	_heard_body.add_theme_constant_override("separation", 8)
	_heard_body.visible = false
	column.add_child(_heard_body)
	var facts := GridContainer.new()
	_facts = facts
	facts.columns = 4
	facts.add_theme_constant_override("h_separation", 16)
	facts.add_theme_constant_override("v_separation", 4)
	_heard_body.add_child(facts)
	for fact: Array in [
		["distance", "Distancia", "Distancia en el suelo hasta el punto de escucha. La altura de la cámara no suma demora."],
		["delay", "Demora", "Cuánto tarda en llegar: el sonido viaja a 343 m por segundo."],
		["band", "Lejanía", "Banda de distancia: cuanto más lejos, menos agudos y menos golpe.\nCuenta también el zoom: con la cámara más alta, todo suena un poco más lejos."],
		["echo", "Eco", "Parte del sonido que llega como eco, según la distancia y el entorno del lugar."],
	]:
		var name_label := DevTheme.dim(Label.new())
		name_label.text = str(fact[1])
		name_label.tooltip_text = str(fact[2])
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
		facts.add_child(name_label)
		var value := Label.new()
		value.name = "Fact_" + str(fact[0])
		value.tooltip_text = str(fact[2])
		value.mouse_filter = Control.MOUSE_FILTER_PASS
		value.custom_minimum_size = Vector2(130, 0)
		facts.add_child(value)
		_fact_values[fact[0]] = value
	_timeline = SoundArrivalTimeline.new()
	_timeline.name = "Timeline"
	_timeline.custom_minimum_size = Vector2(0, 86)
	_heard_body.add_child(_timeline)
	_heard_notes = _hint("")
	_heard_notes.name = "HeardNotes"
	_heard_body.add_child(_heard_notes)


func _build_voices_panel() -> void:
	_voices_panel = PanelContainer.new()
	_voices_panel.name = "VoicesPanel"
	_voices_panel.anchor_left = 1.0
	_voices_panel.anchor_right = 1.0
	_voices_panel.offset_right = -RIGHT_W - GAP
	_voices_panel.offset_left = -RIGHT_W - GAP - VIEW_PANEL_W
	_voices_panel.offset_top = TOP_H + GAP
	_voices_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var style := DevTheme.box(Color(DevTheme.PANEL, 0.94), DevTheme.LINE, 1, 6)
	style.set_content_margin_all(12)
	_voices_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_voices_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_voices_panel.add_child(column)
	column.add_child(_field_label("Entorno del lugar"))
	_environment_list = _option(["Campo abierto", "Pueblo", "Bosque"])
	_environment_list.name = "EnvironmentList"
	_environment_list.tooltip_text = "El eco depende del lugar donde está la fuente."
	_environment_list.item_selected.connect(func(index: int) -> void:
		controller.set_environment(index as SoundMixer.EchoSpace)
		_environment_hint.text = ENVIRONMENT_TIPS[index])
	column.add_child(_environment_list)
	_environment_hint = _hint(ENVIRONMENT_TIPS[0])
	column.add_child(_environment_hint)
	column.add_child(HSeparator.new())
	var header := HBoxContainer.new()
	var title := _field_label("Voces en uso")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_voices_value = Label.new()
	_voices_value.name = "VoicesValue"
	header.add_child(_voices_value)
	column.add_child(header)
	_voices_bar = ProgressBar.new()
	_voices_bar.name = "VoicesBar"
	_voices_bar.show_percentage = false
	_voices_bar.custom_minimum_size = Vector2(0, 8)
	_voices_bar.add_theme_stylebox_override("background", DevTheme.box(Color("#1A1B19"), DevTheme.LINE, 1, 3))
	var fill := DevTheme.box(DevTheme.ACCENT, DevTheme.ACCENT, 0, 3)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	_voices_bar.add_theme_stylebox_override("fill", fill)
	column.add_child(_voices_bar)
	_voices_bar.tooltip_text = "Cuántos sonidos suenan a la vez. Si se llenan, lo cercano e importante le quita el lugar a lo lejano."


func _build_fire_bar() -> void:
	var area := Control.new()
	area.name = "FireArea"
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.anchor_right = 1.0
	area.anchor_top = 1.0
	area.anchor_bottom = 1.0
	area.offset_left = LEFT_W
	area.offset_right = -RIGHT_W
	area.offset_top = -STATUS_H - GAP - 72
	area.offset_bottom = -STATUS_H - GAP
	_root.add_child(area)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "FireBar"
	var style := DevTheme.box(Color(DevTheme.PANEL, 0.96), DevTheme.LINE, 1, 6)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	_fire_button = _button("Disparar · Espacio", fire_once, "Dispara el sonido elegido una vez, desde la fuente")
	_fire_button.name = "FireButton"
	_fire_button.theme_type_variation = &"HeroButton"
	_fire_button.custom_minimum_size = Vector2(190, 0)
	row.add_child(_fire_button)
	_burst_button = _button("Ráfaga · R", toggle_burst, "Varias veces seguidas (las armas, a su cadencia). Otra vez: parar.")
	_burst_button.name = "BurstButton"
	_burst_button.theme_type_variation = &"BigButton"
	_burst_button.custom_minimum_size = Vector2(130, 0)
	row.add_child(_burst_button)
	_firefight_button = _button("Tiroteo de prueba · T", toggle_firefight,
		"Muchos disparos y algunas explosiones alrededor durante 6 segundos,\npara ver que no se sature. Otra vez: parar.")
	_firefight_button.name = "FirefightButton"
	_firefight_button.theme_type_variation = &"BigButton"
	# Ancho fijo: la barra no salta al cambiar a «Parar».
	_firefight_button.custom_minimum_size = Vector2(210, 0)
	row.add_child(_firefight_button)
	for button: Button in [_fire_button, _burst_button, _firefight_button]:
		button.focus_mode = Control.FOCUS_NONE


func _build_status_bar() -> void:
	var bar := PanelContainer.new()
	bar.name = "StatusBar"
	bar.theme_type_variation = &"StatusBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -STATUS_H
	_root.add_child(bar)
	var row := HBoxContainer.new()
	bar.add_child(row)
	_status_info = Label.new()
	_status_info.name = "StatusInfo"
	_status_info.add_theme_font_size_override("font_size", 12)
	_status_info.clip_text = true
	_status_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status_info)
	_status_keys = DevTheme.dim(Label.new())
	_status_keys.add_theme_font_size_override("font_size", 12)
	_status_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_keys.clip_text = true
	_status_keys.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_keys.text = "Espacio disparar · R ráfaga · T tiroteo · M silencio · Esc salir"
	_status_keys.tooltip_text = "Espacio: disparar una vez · R: ráfaga · T: tiroteo de prueba · M: silenciar · Esc: salir al menú\nCámara: WASD mover · Q/E girar · rueda zoom"
	row.add_child(_status_keys)


# --- Actualización ------------------------------------------------------------------------------------

func _fit_to_window() -> void:
	var visible_size := get_viewport().get_visible_rect().size
	var height := visible_size.y
	# «Lo que se oyó» no pisa al panel del entorno: en vistas angostas se achica y apila los datos.
	var view_w := visible_size.x - LEFT_W - RIGHT_W
	var heard_w := clampf(view_w - VIEW_PANEL_W - GAP * 3.0, 300.0, HEARD_W)
	_heard_panel.custom_minimum_size.x = heard_w
	_heard_panel.size.x = heard_w
	_facts.columns = 4 if heard_w >= HEARD_W else 2
	# Lista más alta cuando hay lugar (a 1080p muestra casi todo sin desplazar).
	_entry_list.custom_minimum_size.y = clampf(height * 0.3, 170.0, 330.0)
	_map.custom_minimum_size.y = clampf(height * 0.25, 170.0, 280.0)


func _on_entry_selected() -> void:
	var entry := selected_entry()
	if entry == null:
		return
	_entry_info.text = _source_text(entry)
	_aim_box.visible = entry.kind == SoundLabController.Kind.WEAPON
	_refresh_flight_box(entry)
	# Otro sonido: lo que sonaba en bucle (de otro vehículo o parte) se para.
	if controller.is_loop_preview():
		var same := false
		for part in controller.loop_preview_entries():
			same = same or part.id == entry.id
		if not same:
			controller.stop_loop_preview()
	_refresh_loop_box(entry)
	_refresh_entry_action()
	if not _quiet_select and _tune_page != null:
		_tune_page.show_entry(entry)
	if _editor_page != null:
		_editor_page.set_target(tuning.definition_for(entry), entry.name)


func _select_first_entry() -> void:
	var ids := visible_entry_ids()
	for id in ids:
		if not id.is_empty():
			select_entry(id)
			return


## Qué grabaciones usa `entry`, en palabras.
func _source_text(entry: SoundLabController.Entry) -> String:
	var definition := controller.definition_for(entry)
	if definition == null:
		return ""
	# JUG-251: de dónde sale la fuente, su clave y cuándo suena.
	var about := ""
	if entry.source != null:
		about = "Clave: %s · %s.%s\n" % [entry.source.key, entry.source.trigger if not entry.source.trigger.is_empty() else "",
			"" if entry.source.found_in.is_empty() else " Sale de %s." % entry.source.found_in.trim_prefix("res://")]
		if entry.source.loop:
			about += "Suena en bucle en el juego: «Disparar» lo prueba %d s; «Marcha del vehículo» lo hace sonar sin parar a la velocidad que elijas.\n" % roundi(SoundLabController.LOOP_PREVIEW_S)
	if not controller.uses_recordings(entry):
		var text := about + "Falta sonido: suena con un sonido provisional generado por código (todavía no hay grabación)."
		if tuning.can_create(entry):
			text += "\nPara usar la tuya: «Crear su sonido…» (con un archivo o recortando una grabación larga)."
		return text
	var extra := ""
	if definition.category == SoundEventDefinition.Category.EXPLOSIONS:
		extra = ", escombros %d" % definition.debris_variants.size()
		if SoundLabController.flies(entry):
			extra += ", disparo lejano %d, silbido %d" % [definition.launch_variants.size(), definition.whistle_variants.size()]
	elif definition.category == SoundEventDefinition.Category.WEAPONS:
		extra = ", mecánica %d" % definition.mech_variants.size()
	return about + "Suena con la ficha %s: %d grabaciones principales, cola %d, lejana %d%s. Se cambian en la página «Ajustar»." % [
		definition.resource_path.replace("res://assets/sound/", ""), definition.variants.size(),
		definition.tail_variants.size(), definition.far_variants.size(), extra]


func _refresh_source() -> void:
	var relative := controller.source_relative()
	_map.source_distance = relative.x
	_map.source_angle = relative.y
	var tone := SoundPropagation.tone_distance(relative.x, controller.service.listener.camera_height,
		controller.service.zoom_factor)
	_map.source_band = SoundPropagation.band_for(tone, controller.service.settings.band_edges_m)
	if not _distance_dragging:
		_distance_slider.set_value_no_signal(clampf(relative.x, _distance_slider.min_value, _distance_slider.max_value))
	_distance_value.text = "%d m  ·  llega en %s s" % [roundi(relative.x), _decimal(SoundPropagation.arrival_delay(relative.x), 2)]


func _on_fired(shot: SoundLabController.Shot) -> void:
	_shown_shot = shot
	_heard_empty.visible = false
	_heard_body.visible = true


func _refresh_heard() -> void:
	var shot := _shown_shot
	if shot == null:
		return
	var now := controller.service.clock - shot.fired_at
	if shot.entry == null:
		_refresh_firefight(shot)
		return
	_heard_title.text = shot.entry.name
	var main := _main_report(shot)
	var marks: Array[Dictionary] = []
	for report in shot.reports:
		var state := SoundArrivalTimeline.State.PENDING
		if report.outcome == SoundCueReport.Outcome.PLAYED:
			state = SoundArrivalTimeline.State.PLAYED
		elif report.outcome != SoundCueReport.Outcome.PENDING:
			state = SoundArrivalTimeline.State.NOT_PLAYED
		# JUG-199: con fuego indirecto la explosión se programa al caer, no al disparar.
		marks.append({"time": report.scheduled_at - shot.fired_at + report.delay, "label": _layer_name(shot, report), "state": state,
			"group": _layer_name(shot, report, false)})
	if shot.in_flight():
		# Las explosiones que faltan (una por proyectil en el aire).
		for rocket in shot.rockets:
			if not rocket.exploded:
				var to_target := SoundPropagation.ground_distance(rocket.target, controller.service.listener.ground_point)
				marks.append({"time": rocket.impact_at + SoundPropagation.arrival_delay(to_target), "label": "explosión",
					"state": SoundArrivalTimeline.State.PENDING, "group": "explosión"})
	if shot.salvo_size() > 1:
		marks = group_marks(marks)
	if shot.background > 0:
		var ground := SoundPropagation.ground_distance(shot.source, controller.service.listener.ground_point)
		marks.append({"time": SoundPropagation.arrival_delay(ground), "label": "estampido (fondo)",
			"state": SoundArrivalTimeline.State.PLAYED if now >= SoundPropagation.arrival_delay(ground) else SoundArrivalTimeline.State.PENDING})
	_timeline.visible = true
	_timeline.set_marks(marks)
	_timeline.impact = shot.impact_in
	_timeline.impact_end = shot.last_impact_in if shot.salvo_size() > 1 else -1.0
	_timeline.now = now
	if shot.in_flight():
		var ground := SoundPropagation.ground_distance(shot.source, controller.service.listener.ground_point)
		_set_fact("distance", "%d m" % roundi(ground))
		_set_fact("delay", "%s s" % _decimal(shot.impact_in + SoundPropagation.arrival_delay(ground), 2))
		_set_fact("band", "—")
		_set_fact("echo", "—")
		if shot.salvo_size() > 1 and shot.landed_count() > 0:
			_set_heard_chip("cayeron %d de %d" % [shot.landed_count(), shot.salvo_size()], DevTheme.ACCENT)
		elif shot.salvo_size() > 1:
			_set_heard_chip("%d cohetes · el primero cae en %s s" % [shot.salvo_size(), _decimal(controller.seconds_to_impact(shot), 1)], DevTheme.ACCENT)
		else:
			_set_heard_chip("cae en %s s" % _decimal(controller.seconds_to_impact(shot), 1), DevTheme.ACCENT)
	elif main != null:
		_set_fact("distance", "%d m" % roundi(main.ground_distance))
		_set_fact("delay", "%s s" % _decimal(main.scheduled_at - shot.fired_at + main.delay, 2))
		var cutoff := 0.0
		var cutoffs := controller.service.settings.band_cutoff_hz
		if main.band < cutoffs.size():
			cutoff = cutoffs[main.band]
		_set_fact("band", "%d de 5 · %s" % [main.band + 1, BAND_NAMES[clampi(main.band, 0, 4)]])
		(_fact_values["band"] as Label).tooltip_text = "Banda %d: %s. Distancia de tono %d m (con la altura de la cámara).\n%s" % [
			main.band + 1, BAND_NAMES[clampi(main.band, 0, 4)], roundi(main.tone_distance),
			"Sin filtro: todos los agudos." if cutoff <= 0.0 else "Se cortan los agudos por encima de %s Hz." % _thousands(cutoff)]
		_set_fact("echo", "%d %% · %s" % [roundi(main.tail_share * 100.0), SoundMixer.ENVIRONMENT_TEXT[main.environment]])
		var ok := main.outcome in [SoundCueReport.Outcome.PLAYED, SoundCueReport.Outcome.PENDING]
		_set_heard_chip(main.outcome_text(), DevTheme.ACCENT if ok else DevTheme.DANGER)
	else:
		var ground := SoundPropagation.ground_distance(shot.source, controller.service.listener.ground_point)
		_set_fact("distance", "%d m" % roundi(ground))
		_set_fact("delay", "%s s" % _decimal(SoundPropagation.arrival_delay(ground), 2))
		_set_fact("band", "tiroteo de fondo" if shot.background > 0 else "—")
		_set_fact("echo", "—")
		_set_heard_chip("tiroteo de fondo" if shot.background > 0 else "no sonó",
			DevTheme.ACCENT if shot.background > 0 else DevTheme.DANGER)
	# JUG-201: la andanada ya cayó entera: cuántas explosiones sonaron de cuántas.
	if shot.salvo_size() > 1 and shot.exploded:
		var played := 0
		for report in shot.reports:
			if _shell_layer(report.event_id).is_empty() and report.outcome == SoundCueReport.Outcome.PLAYED:
				played += 1
		_set_heard_chip("%d cayeron · %d sonaron" % [shot.salvo_size(), played], DevTheme.ACCENT)
	var lines := _notes(shot, main)
	# JUG-205/206: «Probar en el juego» trae una nota del lugar («a 300 m las casas ya no tapan»…).
	if not shot.audition_note.is_empty():
		lines.insert(0, "Lugar: %s" % shot.audition_note)
	_heard_notes.text = "\n".join(lines)


func _refresh_firefight(shot: SoundLabController.Shot) -> void:
	_heard_title.text = "Tiroteo de prueba"
	_set_heard_chip("en curso" if controller.is_firefight() else "terminado", DevTheme.ACCENT)
	var played := 0
	var not_played := 0
	for report in shot.reports:
		if report.outcome == SoundCueReport.Outcome.PLAYED:
			played += 1
		elif report.outcome != SoundCueReport.Outcome.PENDING:
			not_played += 1
	_set_fact("distance", "20 a 900 m")
	_set_fact("delay", "hasta %s s" % _decimal(SoundPropagation.arrival_delay(SoundLabController.FIREFIGHT_RANGE_M.y), 1))
	_set_fact("band", "todas")
	_set_fact("echo", "—")
	_timeline.visible = false
	_heard_notes.text = "%d disparos: %d al tiroteo de fondo (lejos, sin ocupar voces).\n%d sonidos sonaron sueltos; %d no sonaron (tapados por uno más fuerte, sin voz libre o fuera de alcance): así no se satura." % [
		shot.firefight_shots, shot.background, played, not_played]


## El informe principal del disparo: la explosión, el estampido o la ficha (no el crack ni el impacto).
func _main_report(shot: SoundLabController.Shot) -> SoundCueReport:
	for report in shot.reports:
		if shot.entry.kind == SoundLabController.Kind.EXPLOSION:
			if _shell_layer(report.event_id).is_empty():
				return report
			continue
		if shot.entry.kind != SoundLabController.Kind.WEAPON:
			return report
		if report.event_id == shot.shot_id and report.material.is_empty():
			return report
	return null


## JUG-199 (S-3): qué capa del fuego indirecto es un sonido («» si es la explosión).
static func _shell_layer(event_id: String) -> String:
	if event_id.begins_with("test_launch") or event_id.ends_with("_launch"):
		return "disparo lejano"
	if event_id == "test_rocket_incoming":
		return "soplido del cohete"
	if event_id == "test_whistle" or event_id.ends_with("_whistle"):
		return "silbido"
	if event_id == "test_debris" or event_id.ends_with("_debris"):
		return "escombros"
	return ""


## JUG-201: junta las marcas de la andanada por capa: una marca «silbido ×12» con su tramo (de la primera
## a la última), así la línea de tiempo no se llena de nombres encimados. Estado: pendiente si falta
## alguna; sonó si sonó alguna; si no, no sonó. Dice cuántas no sonaron.
static func group_marks(marks: Array[Dictionary]) -> Array[Dictionary]:
	var groups := {}
	var order: Array[String] = []
	for mark in marks:
		var key := str(mark.get("group", mark["label"]))
		if not groups.has(key):
			groups[key] = {"time": float(mark["time"]), "until": float(mark["time"]), "count": 0, "played": 0, "pending": 0, "missed": 0}
			order.append(key)
		var group: Dictionary = groups[key]
		group["time"] = minf(float(group["time"]), float(mark["time"]))
		group["until"] = maxf(float(group["until"]), float(mark["time"]))
		group["count"] = int(group["count"]) + 1
		match int(mark["state"]):
			SoundArrivalTimeline.State.PLAYED:
				group["played"] = int(group["played"]) + 1
			SoundArrivalTimeline.State.PENDING:
				group["pending"] = int(group["pending"]) + 1
			_:
				group["missed"] = int(group["missed"]) + 1
	var out: Array[Dictionary] = []
	for key in order:
		var group: Dictionary = groups[key]
		var count := int(group["count"])
		var label := key if count == 1 else "%s ×%d" % [key, count]
		if int(group["missed"]) > 0:
			label += " (%d no)" % int(group["missed"])
		var state := SoundArrivalTimeline.State.NOT_PLAYED
		if int(group["pending"]) > 0:
			state = SoundArrivalTimeline.State.PENDING
		elif int(group["played"]) > 0:
			state = SoundArrivalTimeline.State.PLAYED
		var mark := {"time": group["time"], "label": label, "state": state}
		if count > 1:
			mark["until"] = group["until"]
		out.append(mark)
	return out


func _layer_name(shot: SoundLabController.Shot, report: SoundCueReport, with_outcome: bool = true) -> String:
	var name := ""
	if not report.material.is_empty():
		name = "impacto (%s)" % SoundLabController.MATERIAL_NAMES.get(report.material, report.material)
	elif shot.entry.kind == SoundLabController.Kind.WEAPON and report.event_id == shot.crack_id:
		name = "crack"
	elif shot.entry.kind == SoundLabController.Kind.WEAPON:
		name = "estampido"
	elif shot.entry.kind == SoundLabController.Kind.EXPLOSION:
		name = _shell_layer(report.event_id)
		if name.is_empty():
			name = "explosión"
	else:
		name = "sonido"
	if report.layers.has("far") and not report.layers.has("main"):
		name += " · lejana"
	if report.layers.has("mech"):
		name += " + mecánica"
	if with_outcome and report.outcome != SoundCueReport.Outcome.PLAYED and report.outcome != SoundCueReport.Outcome.PENDING:
		name += " (no: %s)" % report.outcome_text()
	return name


## Por qué sonó o no cada capa, en palabras.
func _notes(shot: SoundLabController.Shot, main: SoundCueReport) -> PackedStringArray:
	var notes := PackedStringArray()
	if controller.is_muted():
		notes.append("El sonido está apagado (M): los números siguen siendo los mismos.")
	if shot.impact_in >= 0.0:
		notes.append_array(_flight_notes(shot))
	# JUG-197 (S-4): fuente dentro de la casa.
	if main != null and not main.occlusion_text().is_empty():
		var text := main.occlusion_text()
		notes.append(text.substr(0, 1).to_upper() + text.substr(1) + ".")
	if shot.entry.kind == SoundLabController.Kind.WEAPON:
		var has_crack := false
		var has_impact := false
		for report in shot.reports:
			has_crack = has_crack or report.event_id == shot.crack_id
			has_impact = has_impact or not report.material.is_empty()
		var definition := controller.definition_for(shot.entry)
		if not has_crack:
			if shot.aim == SoundLabController.Aim.AWAY:
				notes.append("Crack: no, la bala va hacia otro lado.")
			elif definition.bullet_speed_mps <= SoundPropagation.SPEED_OF_SOUND:
				notes.append("Crack: no, la bala es más lenta que el sonido.")
			else:
				notes.append("Crack: no, la bala no pasó a menos de %d m." % int(ShotSounds.CRACK_RADIUS_M))
		else:
			notes.append("Crack: la bala pasó cerca; llega antes que el estampido cuando el tirador está lejos.")
		if shot.background > 0:
			notes.append("Estampido: a más de %d m va al tiroteo de fondo (un rumor por dirección, no ocupa voces)." % roundi(controller.service.settings.background_from_m))
		if not has_impact:
			if not controller.impacts_on():
				notes.append("Impacto: no, está apagado (casilla «Impacto de la bala»).")
			else:
				notes.append("Impacto: no, la bala no tocó nada dentro de su alcance (%d m)." % roundi(shot.entry.weapon.max_range if shot.entry.weapon != null else 1000.0))
		if shot.background > 0 and definition.has_far():
			notes.append("Lejana: este disparo fue al tiroteo de fondo porque había muchos disparos lejanos a la vez (sueltos, como mucho %d por segundo)." % roundi(ShotSounds.FAR_SOLO_PER_S))
	if main != null and main.outcome == SoundCueReport.Outcome.PLAYED:
		notes.append_array(layer_notes(main))
		if main.layers.has("far") and main.layers.has("main"):
			notes.append("Grabación lejana real: %d %% (el resto, la de cerca con lejanía sintetizada)." % roundi(main.far_weight * 100.0))
		if main.stole_from != "":
			notes.append("Para sonar le quitó la voz a «%s», menos importante." % main.stole_from)
	return notes


## JUG-203: qué capas de la ficha sonaron y por qué faltó cada una (principal, cola grabada, eco,
## lejana, mecánica). El crack y el impacto van aparte (son otros sonidos).
static func layer_notes(report: SoundCueReport) -> PackedStringArray:
	var notes := PackedStringArray()
	notes.append("Capas que sonaron: %s." % (report.layers_text() if not report.layers.is_empty() else "ninguna"))
	for layer in SoundCueReport.LAYER_ORDER:
		if report.missing.has(layer):
			var name := str(SoundCueReport.LAYER_TEXT[layer])
			notes.append("%s: no, %s." % [name.substr(0, 1).to_upper() + name.substr(1), report.missing[layer]])
	return notes


## JUG-199 (S-3): disparo lejano, silbido y escombros, en palabras.
func _flight_notes(shot: SoundLabController.Shot) -> PackedStringArray:
	var notes := PackedStringArray()
	var listener := controller.service.listener.ground_point
	var to_battery := SoundPropagation.ground_distance(shot.battery_point, listener)
	var ground := SoundPropagation.ground_distance(shot.source, listener)
	var scale := " (sin esperar: la pieza más cerca)" if shot.arrival == SoundLabController.Arrival.QUICK else ""
	notes.append("Disparo lejano: la pieza está a %s m del blanco y a %s m de vos; su disparo tarda %s s en llegar%s." % [
		_thousands(shot.battery_distance), _thousands(to_battery), _decimal(SoundPropagation.arrival_delay(to_battery), 1), scale])
	if shot.salvo_size() > 1:
		notes.append("Andanada: %d cohetes, uno cada %s s, repartidos en %d m. Con tantos a la vez no suenan todos (sin voz libre: «Máximo a la vez» de la ficha o voces de la categoría): así no se satura." % [
			shot.salvo_size(), _decimal(shot.salvo_interval, 1), roundi(shot.salvo_spread)])
	var whistle := false
	var debris := false
	for report in shot.reports:
		var layer := _shell_layer(report.event_id)
		whistle = whistle or layer == "silbido" or layer == "soplido del cohete"
		debris = debris or layer == "escombros"
	var definition := controller.definition_for(shot.entry)
	if not whistle:
		notes.append("Silbido: no, solo se oye si cae a menos de %d m (cae a %d m)." % [roundi(definition.whistle_range_m if not definition.whistle_variants.is_empty() else 300.0), roundi(ground)])
	if shot.exploded and not debris:
		notes.append("Escombros: no, solo se oyen a menos de %d m." % roundi(definition.debris_range_m if not definition.debris_variants.is_empty() else 250.0))
	return notes


func _refresh_voices() -> void:
	var active := controller.active_voices()
	var capacity := maxi(controller.voice_capacity(), 1)
	_voices_value.text = "%d / %d" % [active, capacity]
	_voices_bar.max_value = capacity
	_voices_bar.value = active
	var parts := PackedStringArray()
	var by_category := controller.voices_by_category()
	for name: String in by_category:
		parts.append("%s: %d" % [name, by_category[name]])
	var detail := "Ahora: " + (", ".join(parts) if not parts.is_empty() else "ninguna")
	_voices_bar.tooltip_text = "%s\nCuántos sonidos suenan a la vez. Si se llenan, lo cercano e importante le quita el lugar a lo lejano." % detail


func _refresh_status() -> void:
	var service := controller.service
	var environment: String = SoundMixer.ENVIRONMENT_TEXT[service.environment]
	_status_info.text = "Escucha: centro de la pantalla · cámara a %d m · %s · sonido %s" % [
		roundi(service.listener.camera_height), environment, "apagado" if controller.is_muted() else "encendido"]


func _refresh_fire_buttons() -> void:
	var burst := controller.is_running() and not controller.is_firefight()
	_burst_button.text = "Parar · R" if burst else "Ráfaga · R"
	_firefight_button.text = "Parar · T" if controller.is_firefight() else "Tiroteo de prueba · T"
	var has_entry := selected_entry() != null
	_fire_button.disabled = not has_entry
	_burst_button.disabled = not has_entry and not burst


## Cambia el chip del resultado (el estilo solo se rehace si cambia el color).
func _set_heard_chip(text: String, color: Color) -> void:
	_heard_chip.visible = true
	_heard_chip.text = text
	if color != _heard_chip_color:
		_heard_chip_color = color
		DevTheme.chip(_heard_chip, color)


func _set_fact(id: String, text: String) -> void:
	(_fact_values[id] as Label).text = text


# --- Ayudantes ----------------------------------------------------------------------------------------

func _step_title(number: String, text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if not number.is_empty():
		var badge := Label.new()
		badge.text = number
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.custom_minimum_size = Vector2(22, 0)
		badge.add_theme_color_override("font_color", DevTheme.ON_ACCENT)
		badge.add_theme_font_size_override("font_size", 12)
		var style := DevTheme.box(DevTheme.ACCENT, DevTheme.ACCENT, 0, 11)
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		badge.add_theme_stylebox_override("normal", style)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(badge)
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"BarTitleLabel"
	row.add_child(label)
	return row


func _button(text: String, action: Callable, tip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	return button


func _option(items: Array) -> OptionButton:
	var list := OptionButton.new()
	for item: String in items:
		list.add_item(item)
	list.fit_to_longest_item = false
	list.clip_text = true
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return list


func _field_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _hint(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HintLabel"
	label.add_theme_font_size_override("font_size", 12)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(120, 0)
	return label


func _chip(text: String, color: Color) -> Label:
	var label := DevTheme.chip(Label.new(), color)
	label.text = text
	return label


func _spacer() -> Control:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _style_slider(slider: HSlider) -> void:
	var track := DevTheme.box(Color("#1A1B19"), DevTheme.LINE, 1, 3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	slider.add_theme_stylebox_override("slider", track)
	var filled := DevTheme.box(Color(DevTheme.ACCENT, 0.55), Color(DevTheme.ACCENT, 0.55), 0, 3)
	filled.content_margin_top = 3
	filled.content_margin_bottom = 3
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)


static func _decimal(value: float, decimals: int) -> String:
	return (("%." + str(decimals) + "f") % value).replace(".", ",")


static func _thousands(value: float) -> String:
	var text := str(roundi(value))
	if text.length() > 3:
		text = text.substr(0, text.length() - 3) + " " + text.substr(text.length() - 3)
	return text

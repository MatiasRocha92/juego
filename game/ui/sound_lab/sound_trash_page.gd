class_name SoundTrashPage
extends PanelContainer

## JUG-205: página «Papelera» del laboratorio de sonido. Lista lo que hay en todas las carpetas
## `_quitados/` de la biblioteca (lo quitado o reemplazado nunca se borra): ficha, capa, archivo, cuándo y
## por qué se quitó. Deja oírlo y «Devolver» a su capa (con un nombre nuevo si el suyo ya está usado), y
## deshacer el último «Devolver». Solo arma controles y llama a SoundLabTuning.
## JUG-213: también lista las versiones viejas de las fichas (`_quitados/_versiones/`, las que pasaron de
## las 10 de «Versiones guardadas»): dice qué cambiaría y «Volver la ficha a esta versión» (la de ahora queda
## en «Versiones guardadas»; «Deshacer» vuelve a ella). Filtro «Mostrar» para ver solo grabaciones o versiones.

## Se devolvió o se deshizo algo: la lista de sonidos, la Biblioteca y Ajustar se ponen al día.
signal library_changed

const KEYS_TEXT: String = "Espacio oír · Intro devolver a su capa · Esc salir"
const KEYS_TIP: String = "Espacio: oír o parar el archivo elegido\nIntro o doble clic: devolverlo a su capa (o volver la ficha a esa versión)\nEsc: salir al menú"
## Filtro «Mostrar».
const SHOW_ALL: int = 0
const SHOW_FILES: int = 1
const SHOW_VERSIONS: int = 2

var tuning: SoundLabTuning

var _tree: Tree
var _search: LineEdit
var _kind_filter: OptionButton
var _summary: Label
var _message: Label
var _play_button: Button
var _restore_button: Button
var _undo_button: Button
var _player: AudioStreamPlayer
var _playing_path: String = ""
var _items: Array[Dictionary] = []
## Carpeta de la ficha del último «Devolver» (para «Deshacer»).
var _last_folder: String = ""
## JUG-213: si lo último fue volver una ficha a una versión: {definition, kept (la versión que quedó de la de antes), date}.
var _last_version: Dictionary = {}


func build(lab_tuning: SoundLabTuning) -> void:
	tuning = lab_tuning
	name = "TrashPage"
	var style := DevTheme.box(DevTheme.PANEL_ALT, DevTheme.LINE, 0)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", style)
	_player = AudioStreamPlayer.new()
	_player.name = "TrashPlayer"
	_player.bus = SoundMixer.bus_for(SoundEventDefinition.Category.UI)
	_player.finished.connect(func() -> void:
		_playing_path = ""
		_refresh_buttons())
	add_child(_player)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	var icon := EditorIcon.make("trash", 20)
	icon.color = DevTheme.ACCENT
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(icon)
	var title := Label.new()
	title.text = "Papelera"
	title.theme_type_variation = &"BarTitleLabel"
	header.add_child(title)
	_summary = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_summary.name = "TrashSummary"
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_summary)
	column.add_child(header)
	column.add_child(_hint("Lo que se quita o se reemplaza en el laboratorio no se borra: queda acá (en la carpeta _quitados de cada ficha). Elegí un archivo para oírlo y «Devolver a su capa» para que vuelva a sonar en el juego; si su nombre ya está usado, toma uno nuevo. También están las versiones viejas de las fichas (sus perillas): «Volver la ficha a esta versión»."))
	var filter := HBoxContainer.new()
	filter.add_theme_constant_override("separation", 10)
	var search_label := Label.new()
	search_label.text = "Buscar"
	filter.add_child(search_label)
	_search = LineEdit.new()
	_search.name = "TrashSearch"
	_search.placeholder_text = "Ficha, capa o archivo"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: refresh())
	filter.add_child(_search)
	var kind_label := Label.new()
	kind_label.text = "Mostrar"
	filter.add_child(kind_label)
	_kind_filter = OptionButton.new()
	_kind_filter.name = "TrashKindFilter"
	_kind_filter.add_item("Todo", SHOW_ALL)
	_kind_filter.add_item("Solo grabaciones", SHOW_FILES)
	_kind_filter.add_item("Solo versiones de fichas", SHOW_VERSIONS)
	_kind_filter.tooltip_text = "Grabaciones: archivos de sonido quitados o reemplazados.\nVersiones de fichas: perillas guardadas hace más de 10 guardados."
	_kind_filter.item_selected.connect(func(_index: int) -> void: refresh())
	filter.add_child(_kind_filter)
	column.add_child(filter)
	_tree = Tree.new()
	_tree.name = "TrashTree"
	_tree.columns = 5
	_tree.column_titles_visible = true
	for info: Array in [[0, "Archivo", 2], [1, "Ficha", 2], [2, "Capa", 1], [3, "Quitado el", 1], [4, "Por qué", 3]]:
		_tree.set_column_title(info[0], info[1])
		_tree.set_column_expand(info[0], true)
		_tree.set_column_expand_ratio(info[0], info[2])
		_tree.set_column_clip_content(info[0], true)
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.focus_mode = Control.FOCUS_CLICK
	_tree.item_selected.connect(_on_selected)
	_tree.item_activated.connect(restore_selected)
	column.add_child(_tree)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	_play_button = _button("Oír · Espacio", toggle_play_selected, "Escucha el archivo elegido (otra vez: parar).")
	_play_button.name = "TrashPlay"
	_play_button.custom_minimum_size = Vector2(130, 0)
	actions.add_child(_play_button)
	_restore_button = _button("Devolver a su capa", restore_selected, "Lo saca de la papelera y lo vuelve a poner en su capa de la ficha: el juego lo vuelve a usar. Nunca pisa otro archivo.")
	_restore_button.name = "TrashRestore"
	DevTheme.accent_button(_restore_button)
	actions.add_child(_restore_button)
	_undo_button = _button("Deshacer", undo_last, "")
	_undo_button.name = "TrashUndo"
	actions.add_child(_undo_button)
	_message = _hint("")
	_message.name = "TrashMessage"
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	actions.add_child(_message)
	column.add_child(actions)
	refresh()


## Vuelve a leer las papeleras de todas las fichas.
func refresh() -> void:
	if _tree == null:
		return
	var keep := selected_path()
	_tree.clear()
	var root := _tree.create_item()
	_items = tuning.trash_items()
	var text := _search.text.strip_edges().to_lower()
	var show := _kind_filter.get_selected_id()
	var shown := 0
	var versions := 0
	for entry in _items:
		var is_version := str(entry.get("kind", "file")) == "version"
		if is_version:
			versions += 1
		if (show == SHOW_FILES and is_version) or (show == SHOW_VERSIONS and not is_version):
			continue
		var definition := tuning.definition_in(str(entry["folder"]))
		var definition_name := (definition.display_name if not definition.display_name.is_empty() else definition.event_id) if definition != null else str(entry["folder"]).get_file()
		var layer := SoundLabTuning.layer_of_folder(str(entry["sub"]))
		var layer_name := "Versión de la ficha" if is_version else (SoundLabTuning.layer_title(layer) if layer != 0 else str(entry["sub"]))
		if not text.is_empty() and not (str(entry["file"]).to_lower().contains(text) or definition_name.to_lower().contains(text) or layer_name.to_lower().contains(text)):
			continue
		var item := _tree.create_item(root)
		item.set_text(0, str(entry["file"]))
		item.set_tooltip_text(0, str(entry["path"]))
		item.set_text(1, definition_name)
		item.set_text(2, layer_name)
		item.set_text(3, date_text(entry))
		var reason := str(entry.get("reason", ""))
		item.set_text(4, reason if not reason.is_empty() else "—")
		item.set_tooltip_text(4, reason)
		for column in [1, 2, 3, 4]:
			item.set_custom_color(column, DevTheme.TEXT_DIM)
		if is_version:
			item.set_custom_color(2, DevTheme.ACCENT)
			var change := version_change_text(entry)
			entry["change"] = change
			item.set_tooltip_text(0, "%s\nSi volvés la ficha a esta versión cambia: %s" % [str(entry["path"]), change])
			item.set_tooltip_text(4, "%s\nSi volvés la ficha a esta versión cambia: %s" % [reason, change])
		item.set_metadata(0, entry)
		if str(entry["path"]) == keep:
			item.select(0)
		shown += 1
	if _items.is_empty():
		var empty := _tree.create_item(root)
		empty.set_text(0, "La papelera está vacía: no se quitó ni se reemplazó ninguna grabación.")
		empty.set_custom_color(0, DevTheme.TEXT_DIM)
		empty.set_selectable(0, false)
	elif shown == 0:
		var none := _tree.create_item(root)
		none.set_text(0, "Nada coincide con la búsqueda.")
		none.set_custom_color(0, DevTheme.TEXT_DIM)
		none.set_selectable(0, false)
	var files := _items.size() - versions
	var parts := PackedStringArray()
	if files > 0:
		parts.append("1 grabación" if files == 1 else "%d grabaciones" % files)
	if versions > 0:
		parts.append("1 versión de ficha" if versions == 1 else "%d versiones de fichas" % versions)
	_summary.text = "vacía" if _items.is_empty() else " · ".join(parts)
	_refresh_buttons()


## «Quitado el 02/12/2026 14:32» (del registro de «Deshacer»), o la fecha del archivo si no se sabe. Una
## versión de ficha dice cuándo se guardó: «guardada 01/12/2026 14:32».
static func date_text(entry: Dictionary) -> String:
	if str(entry.get("kind", "file")) == "version" and not str(entry.get("saved_at", "")).is_empty():
		var saved := str(entry["saved_at"])
		return "guardada %s" % (saved.substr(0, 16) if saved.length() >= 16 else saved)
	var when := str(entry.get("removed_at", ""))
	var found := RegEx.create_from_string("(\\d{4})-(\\d{2})-(\\d{2})[ T](\\d{2}):(\\d{2})").search(when)
	if found != null:
		return "%s/%s/%s %s:%s" % [found.get_string(3), found.get_string(2), found.get_string(1), found.get_string(4), found.get_string(5)]
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var local := Time.get_datetime_dict_from_unix_time(int(entry.get("modified", 0)) + bias * 60)
	return "%02d/%02d/%04d (archivo)" % [local["day"], local["month"], local["year"]]


func entries() -> Array[Dictionary]:
	return _items


func select_path(path: String) -> bool:
	var item := _tree.get_root().get_first_child() if _tree.get_root() != null else null
	while item != null:
		if str(_meta(item).get("path", "")) == path:
			item.select(0)
			_tree.scroll_to_item(item)
			_refresh_buttons()
			return true
		item = item.get_next()
	return false


func selected_path() -> String:
	return str(_meta(_tree.get_selected()).get("path", "")) if _tree != null else ""


## JUG-213: qué cambia si la ficha vuelve a esa versión («Volumen −8,0 dB (ahora −6,0 dB), …»).
func version_change_text(entry: Dictionary) -> String:
	var definition := tuning.definition_in(str(entry["folder"]))
	if definition == null:
		return "la ficha ya no está en la biblioteca"
	return SoundLabTuning.difference_text(SoundLibraryWriter.version_settings(str(entry["path"])), SoundLibraryWriter.settings_of(definition))


func _on_selected() -> void:
	_refresh_buttons()
	var entry := selected_entry()
	if str(entry.get("kind", "file")) == "version":
		show_message("Versión de la ficha. Si volvés a ella cambia: %s." % str(entry.get("change", "")).trim_suffix("."))


func selected_entry() -> Dictionary:
	return _meta(_tree.get_selected()) if _tree != null else {}


func toggle_play_selected() -> void:
	var path := selected_path()
	if path.is_empty():
		show_message("Elegí un archivo de la lista.", false)
		return
	if str(selected_entry().get("kind", "file")) == "version":
		show_message("Es una versión de la ficha (sus perillas), no una grabación: no se oye. «Volver la ficha a esta versión» la usa; después se prueba con «Disparar».", false)
		return
	if _playing_path == path and _player.playing:
		stop()
		return
	var stream := SoundLibraryWriter.load_stream(path)
	if stream == null:
		show_message("No se pudo leer %s." % path.get_file(), false)
		return
	_player.stream = stream
	_player.play()
	_playing_path = path
	_refresh_buttons()


func stop() -> void:
	_player.stop()
	_playing_path = ""
	_refresh_buttons()


func playing_path() -> String:
	return _playing_path if _player.playing else ""


## «Devolver a su capa» el archivo elegido. Devuelve la ruta nueva o «».
func restore_selected() -> String:
	var entry := _meta(_tree.get_selected())
	if entry.is_empty():
		show_message("Elegí un archivo de la lista.", false)
		return ""
	stop()
	if str(entry.get("kind", "file")) == "version":
		return _restore_version(entry)
	var result := tuning.restore_from_trash(str(entry["path"]))
	if result.is_empty():
		show_message(tuning.writer.last_error, false)
		return ""
	_last_folder = str(entry["folder"])
	_last_version = {}
	refresh()
	library_changed.emit()
	var renamed := "" if result.get_file() == str(entry["file"]) else " (con otro nombre: %s ya estaba usado)" % entry["file"]
	show_message("Devuelto: %s está otra vez en la capa %s%s. «Deshacer» lo vuelve a la papelera." % [result.get_file(),
		SoundLabTuning.layer_title(SoundLabTuning.layer_of_folder(str(entry["sub"]))).to_lower(), renamed])
	return result


## JUG-213: vuelve la ficha a una versión vieja de la papelera. La de ahora queda primera en «Versiones
## guardadas» (Ajustar) y «Deshacer» vuelve a ella. La copia de la papelera no se mueve. Devuelve la ruta de
## la ficha o «».
func _restore_version(entry: Dictionary) -> String:
	var definition := tuning.definition_in(str(entry["folder"]))
	if definition == null:
		show_message("La ficha de esta versión ya no está en la biblioteca.", false)
		return ""
	if tuning.is_dirty(definition):
		show_message("La ficha «%s» tiene perillas sin guardar en Ajustar: guardalas o deshacelas primero (si no, se perderían)." % _definition_name(definition), false)
		return ""
	if not tuning.restore_version(definition, str(entry["path"])):
		show_message(tuning.writer.last_error, false)
		return ""
	var kept := tuning.writer.version_files(definition)
	_last_version = {"definition": definition, "kept": kept[0] if not kept.is_empty() else "", "date": date_text(entry)}
	_last_folder = ""
	refresh()
	library_changed.emit()
	show_message("La ficha «%s» volvió a la versión %s. La que tenías quedó primera en «Versiones guardadas» (Ajustar); «Deshacer» vuelve a ella." % [
		_definition_name(definition), date_text(entry)])
	return definition.resource_path


## Deshace el último «Devolver» (cambio de archivos de esa ficha) o el último «Volver la ficha a esta versión».
func undo_last() -> String:
	if not _last_version.is_empty():
		var definition := _last_version["definition"] as SoundEventDefinition
		var kept := str(_last_version["kept"])
		if definition == null or kept.is_empty() or not FileAccess.file_exists(kept):
			show_message("La versión de antes ya no está en «Versiones guardadas».", false)
			return ""
		if tuning.is_dirty(definition):
			show_message("La ficha tiene perillas sin guardar en Ajustar: guardalas o deshacelas primero.", false)
			return ""
		if not tuning.restore_version(definition, kept):
			show_message(tuning.writer.last_error, false)
			return ""
		_last_version = {}
		refresh()
		library_changed.emit()
		var text := "la ficha «%s» volvió a como estaba" % _definition_name(definition)
		show_message("Deshecho: %s." % text)
		return text
	if _last_folder.is_empty() or not tuning.writer.can_undo(_last_folder):
		show_message("No hay nada para deshacer.", false)
		return ""
	var text := tuning.undo_files_in(_last_folder)
	refresh()
	library_changed.emit()
	if text.is_empty():
		show_message(tuning.writer.last_error, false)
	else:
		show_message("Deshecho: %s." % text)
	return text


func show_message(text: String, ok: bool = true) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", DevTheme.ACCENT if ok else DevTheme.DANGER)


func handle_key(key: InputEventKey) -> bool:
	if not key.pressed or key.echo or key.ctrl_pressed:
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return false
	match key.physical_keycode:
		KEY_SPACE:
			toggle_play_selected()
		KEY_ENTER, KEY_KP_ENTER:
			restore_selected()
		_:
			return false
	return true


func _refresh_buttons() -> void:
	if _play_button == null:
		return
	var path := selected_path()
	var is_version := str(selected_entry().get("kind", "file")) == "version"
	_play_button.disabled = path.is_empty() or is_version
	_play_button.text = "Parar · Espacio" if not path.is_empty() and _playing_path == path and _player.playing else "Oír · Espacio"
	_play_button.tooltip_text = "Una versión de ficha son perillas, no un sonido: no se oye." if is_version else "Escucha el archivo elegido (otra vez: parar)."
	_restore_button.disabled = path.is_empty()
	_restore_button.text = "Volver la ficha a esta versión" if is_version else "Devolver a su capa"
	_restore_button.tooltip_text = ("Pone las perillas de la ficha como estaban en esta versión. La de ahora queda primera en «Versiones guardadas» de Ajustar; «Deshacer» vuelve a ella." if is_version
		else "Lo saca de la papelera y lo vuelve a poner en su capa de la ficha: el juego lo vuelve a usar. Nunca pisa otro archivo.")
	if not _last_version.is_empty():
		_undo_button.disabled = false
		_undo_button.tooltip_text = "Deshacer: la ficha «%s» vuelve a como estaba antes de la versión %s." % [_definition_name(_last_version["definition"] as SoundEventDefinition), str(_last_version["date"])]
		return
	var can_undo := not _last_folder.is_empty() and tuning.writer.can_undo(_last_folder)
	_undo_button.disabled = not can_undo
	_undo_button.tooltip_text = "Deshacer: %s" % tuning.writer.undo_text(_last_folder) if can_undo else "Después de «Devolver», vuelve el archivo a la papelera."


## JUG-213: elige el filtro «Mostrar» (SHOW_ALL, SHOW_FILES o SHOW_VERSIONS).
func set_kind_filter(kind: int) -> void:
	_kind_filter.select(_kind_filter.get_item_index(kind))
	refresh()


static func _definition_name(definition: SoundEventDefinition) -> String:
	if definition == null:
		return "?"
	return definition.display_name if not definition.display_name.is_empty() else definition.event_id


static func _meta(item: TreeItem) -> Dictionary:
	if item == null:
		return {}
	var meta: Variant = item.get_metadata(0)
	return meta if meta is Dictionary else {}


func _button(text: String, action: Callable, tip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: action.call())
	return button


func _hint(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HintLabel"
	label.add_theme_font_size_override("font_size", 12)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(120, 0)
	return label

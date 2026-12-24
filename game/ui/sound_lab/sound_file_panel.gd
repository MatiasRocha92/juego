class_name SoundFilePanel
extends VBoxContainer

## JUG-207: estrella, nota y versiones anteriores de un archivo de una ficha. Lo usan la pestaña «Este
## archivo» del Editor y el diálogo «Versiones anteriores…» de la Biblioteca. Solo muestra y avisa con
## señales: quien lo usa guarda la nota (SoundLabTuning.set_note), hace oír y vuelve a una versión.

signal note_changed(star: bool, text: String)
signal listen_requested(path: String)
signal revert_requested(path: String)

var _star: Button
var _note: LineEdit
var _list: ItemList
var _listen: Button
var _revert: Button
var _empty: Label
var _history: Array[Dictionary] = []
var _saved_text: String = ""


func _init() -> void:
	name = "FilePanel"
	add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_star = Button.new()
	_star.name = "StarButton"
	_star.toggle_mode = true
	_star.focus_mode = Control.FOCUS_NONE
	_star.text = "Favorito"
	_star.icon = SoundUi.star_texture(false)
	_star.tooltip_text = "Marcá con estrella los archivos que más te gustan: en la Biblioteca se filtran con «Favoritos»."
	_star.toggled.connect(func(on: bool) -> void:
		_star.icon = SoundUi.star_texture(on)
		note_changed.emit(on, _note.text.strip_edges()))
	row.add_child(_star)
	_note = LineEdit.new()
	_note.name = "NoteEdit"
	_note.placeholder_text = "Nota (por ejemplo: «el mejor disparo»). Intro guarda."
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.clear_button_enabled = true
	_note.tooltip_text = "Se guarda en la ficha (en _versiones/notas.json) y sigue al archivo aunque se reemplace al guardar."
	_note.text_submitted.connect(func(_text: String) -> void: _commit_note())
	_note.focus_exited.connect(_commit_note)
	row.add_child(_note)
	add_child(SoundUi.label("Versiones anteriores de este archivo", "Cada vez que se guarda o se reemplaza, la versión de antes queda en la papelera (_quitados). Acá se oyen y se puede volver a cualquiera."))
	_list = ItemList.new()
	_list.name = "HistoryList"
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size = Vector2(0, 70)
	_list.focus_mode = Control.FOCUS_NONE
	_list.item_selected.connect(func(_index: int) -> void: _refresh_buttons())
	_list.item_activated.connect(func(index: int) -> void: listen_requested.emit(str(_history[index]["path"])))
	add_child(_list)
	_empty = SoundUi.hint("")
	_empty.name = "HistoryEmpty"
	add_child(_empty)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	add_child(actions)
	_listen = SoundUi.button("Oír la versión elegida", func() -> void:
		var path := selected_version()
		if not path.is_empty():
			listen_requested.emit(path), "Escucha esa versión tal como era (doble clic hace lo mismo).")
	_listen.name = "HistoryListen"
	actions.add_child(_listen)
	_revert = SoundUi.button("Volver a esta versión", func() -> void:
		var path := selected_version()
		if not path.is_empty():
			revert_requested.emit(path), "La versión elegida vuelve a su capa y la de ahora va a la papelera. Se deshace con «Deshacer».")
	_revert.name = "HistoryRevert"
	DevTheme.accent_button(_revert)
	actions.add_child(_revert)
	set_file(false, false, "", [], "Abrí una grabación de una ficha para ver su estrella, su nota y sus versiones anteriores.")


## Muestra el archivo: `enabled` false (archivo suelto o nada abierto) deja todo apagado con `why`.
func set_file(enabled: bool, star: bool, text: String, history: Array[Dictionary], why: String = "", can_revert: bool = true) -> void:
	_star.set_pressed_no_signal(star)
	_star.icon = SoundUi.star_texture(star)
	_star.disabled = not enabled
	_note.editable = enabled
	if _note.text != text and not _note.has_focus():
		_note.text = text
	_saved_text = text
	_history = history.duplicate()
	var keep := selected_version()
	_list.clear()
	for entry in _history:
		var when := _date_text(str(entry.get("time", "")))
		var reason := str(entry.get("reason", ""))
		var index := _list.add_item("%s%s%s" % [str(entry.get("file", "")), (" · " + when) if not when.is_empty() else "", (" · " + reason) if not reason.is_empty() else ""])
		_list.set_item_tooltip(index, str(entry.get("path", "")))
		if str(entry.get("path", "")) == keep:
			_list.select(index)
	if not enabled:
		_empty.text = why
	elif _history.is_empty():
		_empty.text = "Todavía no hay versiones anteriores: aparecen cuando se guarda o se reemplaza este archivo."
	else:
		_empty.text = why if not can_revert else "Doble clic: oír. «Volver a esta versión» la pone en lugar de la de ahora (la de ahora va a la papelera)."
	_revert.set_meta("allowed", enabled and can_revert)
	_refresh_buttons()


func selected_version() -> String:
	var picked := _list.get_selected_items()
	if picked.is_empty() or picked[0] >= _history.size():
		return ""
	return str(_history[picked[0]]["path"])


func select_version(path: String) -> bool:
	for i in _history.size():
		if str(_history[i]["path"]) == path:
			_list.select(i)
			_refresh_buttons()
			return true
	return false


func history() -> Array[Dictionary]:
	return _history


func is_starred() -> bool:
	return _star.button_pressed


func note_text() -> String:
	return _note.text.strip_edges()


## Pone la nota y la guarda (como si se escribiera y se apretara Intro).
func write_note(text: String) -> void:
	_note.text = text
	_commit_note()


func toggle_star() -> void:
	if not _star.disabled:
		_star.button_pressed = not _star.button_pressed


## «2026-12-02T23:49:52» → «02/12/2026 23:49».
static func _date_text(iso: String) -> String:
	var parts := iso.replace("T", " ").split(" ")
	var day := parts[0].split("-")
	if day.size() != 3:
		return iso
	return "%s/%s/%s%s" % [day[2], day[1], day[0], (" " + parts[1].substr(0, 5)) if parts.size() > 1 else ""]


func _commit_note() -> void:
	if not _note.editable or _note.text.strip_edges() == _saved_text:
		return
	_saved_text = _note.text.strip_edges()
	note_changed.emit(_star.button_pressed, _saved_text)


func _refresh_buttons() -> void:
	var picked := not selected_version().is_empty()
	_listen.disabled = not picked
	_revert.disabled = not picked or not bool(_revert.get_meta("allowed", false))

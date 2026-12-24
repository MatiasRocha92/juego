class_name SoundDestinationDialog
extends ConfirmationDialog

## JUG-205: «¿Dónde lo guardo?». Elige la ficha destino (cualquiera de la biblioteca, también otra distinta
## de la del archivo de origen), la capa y si el sonido entra como variante nueva o reemplaza un archivo de
## esa capa (el reemplazado va a `_quitados/`). Trae el origen y la licencia heredados para anotarlos en
## `origen.cfg` del destino. Lo usan «Guardar en…» y los trozos del editor, «Crear variantes…» y los
## archivos soltados desde Windows. Solo arma controles: quien lo abre escribe los archivos.
## JUG-213: con varios sonidos también se puede reemplazar: se elige desde qué archivo de la capa empezar y se
## emparejan por orden (el 1.º sonido reemplaza a ese archivo, el 2.º al siguiente…); los que sobran quedan
## como variantes nuevas. El resumen muestra cada pareja. `replace_paths()` da la lista.

## Lo elegido: ficha, capa, archivo a reemplazar («» = variante nueva; con varios, el primero: la lista entera
## está en `replace_paths()`) y origen {fuente, autor, licencia}.
signal chosen(definition: SoundEventDefinition, layer: int, replace_path: String, origin: Dictionary)
## JUG-252: se eligió crear una ficha nueva para `entry` (un sonido del juego que todavía no tiene). Quien abrió el
## diálogo la crea con el primer sonido como grabación principal y pone los demás en `layer`.
signal create_requested(entry: SoundLabController.Entry, layer: int, origin: Dictionary)

const MODE_ADD: int = 0
const MODE_REPLACE: int = 1

var tuning: SoundLabTuning
## JUG-252: si se ofrece «En una ficha nueva» (lo activa quien sabe crearla: Analizar y los archivos soltados).
var allow_new: bool = false
## Cuántos sonidos se van a guardar.
var count: int = 1
## JUG-213: nombres de los sonidos que llegan, en el orden en que se emparejan (para el resumen).
var source_names := PackedStringArray()
var _replace_allowed: bool = true

var _info: Label
var _target_box: HBoxContainer
var _existing_check: CheckBox
var _new_check: CheckBox
var _definition_label: Label
var _new_label: Label
var _new_list: OptionButton
var _new_entries: Array[SoundLabController.Entry] = []
var _mode_label: Label
var _definition_list: OptionButton
var _layer_list: OptionButton
var _mode_list: OptionButton
var _replace_box: VBoxContainer
var _replace_label: Label
var _replace_list: OptionButton
var _summary: Label
var _source: LineEdit
var _author: LineEdit
var _license: OptionButton
var _definitions: Array[SoundEventDefinition] = []
var _layers: Array[int] = []
var _replace_paths: PackedStringArray = PackedStringArray()


func setup(lab_tuning: SoundLabTuning) -> void:
	tuning = lab_tuning
	name = "DestinationDialog"
	ok_button_text = "Guardar"
	cancel_button_text = "Cancelar"
	theme = DevTheme.shared()
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(520, 0)
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_info = _hint("")
	_info.name = "TargetInfo"
	_info.custom_minimum_size = Vector2(520, 0)
	column.add_child(_info)
	# JUG-252: dónde: en una ficha que ya existe o en una ficha nueva para un sonido del juego que falta.
	_target_box = HBoxContainer.new()
	_target_box.name = "TargetMode"
	_target_box.add_theme_constant_override("separation", 16)
	var group := ButtonGroup.new()
	_existing_check = CheckBox.new()
	_existing_check.name = "TargetExisting"
	_existing_check.text = "En una ficha que ya existe"
	_existing_check.button_group = group
	_existing_check.tooltip_text = "Se suma a una ficha de assets/sound (un sonido que ya tiene grabaciones)."
	_existing_check.toggled.connect(func(on: bool) -> void:
		if on:
			_set_new_mode(false))
	_target_box.add_child(_existing_check)
	_new_check = CheckBox.new()
	_new_check.name = "TargetNew"
	_new_check.text = "En una ficha nueva"
	_new_check.button_group = group
	_new_check.tooltip_text = "Crea la ficha de un sonido del juego que todavía dice «falta sonido». Desde ese momento el juego usa tu grabación."
	_new_check.toggled.connect(func(on: bool) -> void:
		if on:
			_set_new_mode(true))
	_target_box.add_child(_new_check)
	column.add_child(_target_box)
	_definition_label = _label("Ficha", "El sonido del juego donde va a quedar (puede ser otra ficha, no solo la del archivo abierto).")
	column.add_child(_definition_label)
	_definition_list = _option("TargetDefinition")
	_definition_list.item_selected.connect(func(_index: int) -> void: _fill_layers(0))
	column.add_child(_definition_list)
	_new_label = _label("Sonido del juego", "Los sonidos del juego que todavía no tienen ficha propia, agrupados por dueño (vehículo, lanzador, armas…).")
	column.add_child(_new_label)
	_new_list = _option("TargetNewEntry")
	_new_list.item_selected.connect(func(_index: int) -> void: _fill_layers(0))
	column.add_child(_new_list)
	column.add_child(_label("Capa", "Qué parte del sonido es: el disparo en sí (principal), la cola, la versión lejana…"))
	_layer_list = _option("TargetLayer")
	_layer_list.item_selected.connect(func(_index: int) -> void: _fill_replace())
	column.add_child(_layer_list)
	_mode_label = _label("Cómo", "Variante nueva: se suma a las que ya hay (el juego elige una distinta cada vez).\nReemplazar: ocupa el lugar de un archivo; el viejo queda en la papelera (_quitados) y se puede devolver.")
	column.add_child(_mode_label)
	_mode_list = _option("TargetMode")
	_mode_list.add_item("Agregar como variante nueva")
	_mode_list.add_item("Reemplazar un archivo de esa capa")
	_mode_list.item_selected.connect(func(_index: int) -> void: _refresh())
	column.add_child(_mode_list)
	_replace_box = VBoxContainer.new()
	_replace_label = _label("Archivo a reemplazar", "El que se va a la papelera (_quitados). Se puede devolver desde la página Papelera o con «Deshacer».
Con varios sonidos: el primero reemplaza a este archivo, el segundo al siguiente de la lista, y así.")
	_replace_box.add_child(_replace_label)
	_replace_list = _option("TargetReplace")
	_replace_list.item_selected.connect(func(_index: int) -> void: _refresh())
	_replace_box.add_child(_replace_list)
	column.add_child(_replace_box)
	_summary = DevTheme.chip(Label.new(), DevTheme.ACCENT)
	_summary.name = "TargetSummary"
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(520, 0)
	column.add_child(_summary)
	column.add_child(HSeparator.new())
	column.add_child(_label("De dónde sale", "Se anota en origen.cfg de la ficha destino. Viene del archivo original."))
	_source = LineEdit.new()
	_source.name = "TargetSource"
	_source.placeholder_text = "Grabación propia, video de YouTube, freesound.org…"
	column.add_child(_source)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var author_box := VBoxContainer.new()
	author_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	author_box.add_child(_label("Autor (si se sabe)", ""))
	_author = LineEdit.new()
	_author.name = "TargetAuthor"
	_author.placeholder_text = "Nombre o usuario"
	author_box.add_child(_author)
	row.add_child(author_box)
	var license_box := VBoxContainer.new()
	license_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	license_box.add_child(_label("Licencia", ""))
	_license = _option("TargetLicense")
	for text in SoundTunePage.LICENSE_TEXT:
		_license.add_item(text)
	license_box.add_child(_license)
	# La licencia en su propia fila: sus textos son largos y no se cortan.
	column.add_child(row)
	column.add_child(license_box)
	confirmed.connect(confirm)


## Abre el diálogo. `preferred`/`preferred_layer`: lo que se propone (la ficha del archivo abierto, o la
## capa sobre la que se soltó). `origin` se hereda tal cual. `allow_replace`: si se ofrece reemplazar (JUG-213:
## también con varios sonidos, emparejados por orden). `names`: los nombres de los sonidos, en ese orden.
func ask(dialog_title: String, info: String, sound_count: int, origin: Dictionary,
		preferred: SoundEventDefinition = null, preferred_layer: int = 0, allow_replace: bool = true,
		names: PackedStringArray = PackedStringArray(), preferred_entry: SoundLabController.Entry = null) -> bool:
	_definitions = tuning.all_definitions()
	_fill_new_entries()
	if _definitions.is_empty() and _new_entries.is_empty():
		return false
	title = dialog_title
	count = maxi(sound_count, 1)
	source_names = names
	_info.text = info
	_mode_list.set_item_text(MODE_REPLACE, "Reemplazar un archivo de esa capa" if count == 1 else "Reemplazar archivos de esa capa (en orden)")
	_replace_label.text = "Archivo a reemplazar" if count == 1 else "Empezar a reemplazar desde"
	_definition_list.clear()
	var group := -1
	var chosen_index := 0
	for i in _definitions.size():
		var definition := _definitions[i]
		if int(definition.category) != group:
			group = definition.category
			_definition_list.add_separator(SoundLabTuning.category_title(definition.category))
		_definition_list.add_item("%s  (%s)" % [_name(definition), definition.folder.get_file()], i)
		if definition == preferred:
			chosen_index = i
	_select_definition(chosen_index)
	_mode_list.select(MODE_ADD)
	_replace_allowed = allow_replace
	# JUG-252: ficha nueva si se pidió para un sonido que falta o si todavía no hay ninguna ficha.
	var start_new := not _new_entries.is_empty() and (_definitions.is_empty() or (preferred == null and _new_entries.has(preferred_entry)))
	if start_new and _new_entries.has(preferred_entry):
		_new_list.select(_new_list.get_item_index(_new_entries.find(preferred_entry)))
	_existing_check.disabled = _definitions.is_empty()
	_target_box.visible = not _new_entries.is_empty()
	_press_mode(start_new)
	_apply_mode_visibility()
	_fill_layers(preferred_layer)
	_source.text = str(origin.get("fuente", ""))
	_author.text = str(origin.get("autor", ""))
	_license.select(maxi(SoundLibraryWriter.LICENSES.find(str(origin.get("licencia", "desconocido"))), 0))
	reset_size()
	popup_centered()
	return true


## Elige ficha, capa y (opcional) el archivo a reemplazar, como si se hiciera con el mouse.
func choose(definition: SoundEventDefinition, layer: int, replace_path: String = "") -> void:
	if is_new_mode():
		_press_mode(false)
		_apply_mode_visibility()
	var index := _definitions.find(definition)
	if index >= 0:
		_select_definition(index)
		_fill_layers(layer)
	if replace_path.is_empty():
		_mode_list.select(MODE_ADD)
	else:
		_mode_list.select(MODE_REPLACE)
		_fill_replace()
		var at := _replace_paths.find(replace_path)
		if at >= 0:
			_replace_list.select(at)
	_refresh()


## JUG-252: elige «En una ficha nueva» para `entry` y la capa de los demás sonidos (como con el mouse).
func choose_new(entry: SoundLabController.Entry, layer: int = SoundEventDefinition.LAYER_MAIN) -> bool:
	var index := _new_entries.find(entry)
	if index < 0:
		return false
	_press_mode(true)
	_apply_mode_visibility()
	_new_list.select(_new_list.get_item_index(index))
	_fill_layers(layer)
	return true


## Si está elegido «En una ficha nueva».
func is_new_mode() -> bool:
	return allow_new and _new_check != null and _new_check.button_pressed and not _new_entries.is_empty()


## El sonido del juego elegido para la ficha nueva (null si no se crea una).
func selected_new_entry() -> SoundLabController.Entry:
	if not is_new_mode():
		return null
	var id := _new_list.get_selected_id()
	return _new_entries[id] if id >= 0 and id < _new_entries.size() else null


## Los sonidos del juego que se ofrecen para una ficha nueva.
func new_entries() -> Array[SoundLabController.Entry]:
	return _new_entries


func selected_definition() -> SoundEventDefinition:
	if is_new_mode():
		return null
	var id := _definition_list.get_selected_id()
	return _definitions[id] if id >= 0 and id < _definitions.size() else null


func selected_layer() -> int:
	return _layers[_layer_list.selected] if _layer_list.selected >= 0 and _layer_list.selected < _layers.size() else 0


func replace_path() -> String:
	if _mode_list.selected != MODE_REPLACE or _replace_list.selected < 0 or _replace_list.selected >= _replace_paths.size():
		return ""
	return _replace_paths[_replace_list.selected]


## JUG-213: los archivos que se reemplazan, en el orden en que se emparejan con los sonidos: desde el elegido,
## uno por sonido, hasta el último de la capa (los sonidos que sobran quedan como variantes nuevas).
func replace_paths() -> PackedStringArray:
	var first := replace_path()
	if first.is_empty():
		return PackedStringArray()
	var at := _replace_list.selected
	return _replace_paths.slice(at, mini(at + count, _replace_paths.size()))


func origin() -> Dictionary:
	return {
		"fuente": _source.text.strip_edges(),
		"autor": _author.text.strip_edges(),
		"licencia": SoundLibraryWriter.LICENSES[clampi(_license.selected, 0, SoundLibraryWriter.LICENSES.size() - 1)],
	}


## «Guardar»: avisa lo elegido (lo llama el botón y las pruebas).
func confirm() -> void:
	var layer := selected_layer()
	var entry := selected_new_entry()
	if entry != null:
		if layer == 0:
			return
		hide()
		create_requested.emit(entry, layer, origin())
		return
	var definition := selected_definition()
	if definition == null or layer == 0:
		return
	hide()
	chosen.emit(definition, layer, replace_path(), origin())


# --- Internos -------------------------------------------------------------------------------------------

## JUG-252: los sonidos del juego sin ficha propia, por grupo (el mismo orden que la lista de Probar).
func _fill_new_entries() -> void:
	_new_entries.clear()
	_new_list.clear()
	if not allow_new or tuning == null or tuning.lab == null:
		return
	var creatable: Array[SoundLabController.Entry] = []
	for entry in tuning.lab.entries():
		if entry.kind != SoundLabController.Kind.CUE and tuning.can_create(entry):
			creatable.append(entry)
	for group in SoundEntryGroups.build(creatable):
		_new_list.add_separator(group.title)
		for i in group.entries.size():
			_new_list.add_item(group.entries[i].name, _new_entries.size())
			_new_list.set_item_tooltip(_new_list.item_count - 1, group.entries[i].name)
			_new_entries.append(group.entries[i])
	if not _new_entries.is_empty():
		_new_list.select(_new_list.get_item_index(0))


## Marca una de las dos casillas sin avisar (set_pressed_no_signal no pasa por el ButtonGroup: se marcan las dos).
func _press_mode(new_mode: bool) -> void:
	_existing_check.set_pressed_no_signal(not new_mode)
	_new_check.set_pressed_no_signal(new_mode)


func _set_new_mode(on: bool) -> void:
	if on and _new_entries.is_empty():
		return
	_apply_mode_visibility()
	_fill_layers(SoundEventDefinition.LAYER_MAIN if on else 0)


func _apply_mode_visibility() -> void:
	var new_mode := is_new_mode()
	_definition_label.visible = not new_mode
	_definition_list.visible = not new_mode
	_new_label.visible = new_mode
	_new_list.visible = new_mode
	_mode_label.visible = not new_mode
	_mode_list.visible = not new_mode

func _select_definition(index: int) -> void:
	var at := _definition_list.get_item_index(index)
	if at >= 0:
		_definition_list.select(at)


func _fill_layers(preferred_layer: int) -> void:
	var definition := selected_definition()
	var entry := selected_new_entry()
	_layer_list.clear()
	_layers = [] as Array[int]
	if definition != null:
		_layers = tuning.layers_for(definition)
	if entry != null:
		# Ficha nueva: el motor y las orugas (bucles) solo tienen la capa principal.
		if entry.source != null and entry.source.loop:
			_layers = [SoundEventDefinition.LAYER_MAIN] as Array[int]
		else:
			_layers = tuning.layers_for(tuning.draft_for(entry))
	var pick := 0
	for i in _layers.size():
		var layer := _layers[i]
		if entry != null:
			_layer_list.add_item("%s  ·  ficha nueva" % SoundLabTuning.layer_title(layer))
		else:
			var files := tuning.files(definition, layer).size()
			_layer_list.add_item("%s  ·  carpeta %s  ·  %s" % [SoundLabTuning.layer_title(layer), SoundLibraryWriter.layer_dir(definition, layer).get_file(),
				"vacía" if files == 0 else ("1 archivo" if files == 1 else "%d archivos" % files)])
		if layer == preferred_layer:
			pick = i
	if not _layers.is_empty():
		_layer_list.select(pick)
	_fill_replace()


func _fill_replace() -> void:
	_replace_list.clear()
	_replace_paths = PackedStringArray()
	var definition := selected_definition()
	if definition != null and selected_layer() != 0:
		_replace_paths = tuning.files(definition, selected_layer())
	for path in _replace_paths:
		_replace_list.add_item(path.get_file())
	if _replace_paths.is_empty() and _mode_list.selected == MODE_REPLACE:
		_mode_list.select(MODE_ADD)
	_refresh()


func _refresh() -> void:
	var entry := selected_new_entry()
	if entry != null:
		_mode_list.select(MODE_ADD)
		_replace_box.visible = false
		if selected_layer() == 0:
			_summary.text = "Elegí la capa."
			get_ok_button().disabled = true
			return
		get_ok_button().disabled = false
		ok_button_text = "Crear y guardar"
		var root := tuning.lab.service.library_root.trim_suffix("/") + "/"
		var folder := tuning.draft_folder(entry).trim_prefix(root).trim_suffix("/")
		if count <= 1:
			_summary.text = "Se crea la ficha «%s» en %s/ con este sonido como grabación principal. Desde ese momento el juego lo usa. Nada se pisa." % [entry.name, folder]
		else:
			var rest := count - 1
			_summary.text = "Se crea la ficha «%s» en %s/. El primero queda como grabación principal y %s como variante%s de la capa %s. Nada se pisa." % [
				entry.name, folder, "el otro" if rest == 1 else "los otros %d" % rest, "" if rest == 1 else "s",
				SoundLabTuning.layer_title(selected_layer()).to_lower()]
		return
	ok_button_text = "Guardar"
	var definition := selected_definition()
	var replacing := _mode_list.selected == MODE_REPLACE and not _replace_paths.is_empty()
	_mode_list.set_item_disabled(MODE_REPLACE, not _replace_allowed or _replace_paths.is_empty())
	_replace_box.visible = replacing
	if definition == null or selected_layer() == 0:
		_summary.text = "Elegí una ficha y una capa."
		get_ok_button().disabled = true
		return
	get_ok_button().disabled = false
	var where := "%s/%s" % [definition.folder.get_file(), SoundLibraryWriter.layer_dir(definition, selected_layer()).get_file()]
	var first := SoundLibraryWriter.next_name(definition, selected_layer(), "wav")
	if replacing and count > 1:
		_summary.text = _pairs_text(where)
	elif replacing:
		_summary.text = "Queda como %s/%s; %s va a la papelera (_quitados). Se deshace con «Deshacer»." % [where, first, replace_path().get_file()]
	elif count > 1:
		_summary.text = "Quedan %d archivos nuevos en %s, desde %s. Nada se pisa; se deshace todo junto con «Deshacer»." % [count, where, first]
	else:
		_summary.text = "Queda como archivo nuevo: %s/%s. Nada se pisa; se deshace con «Deshacer»." % [where, first]


## «sonido_a.wav reemplaza a main_02.wav · sonido_b.wav reemplaza a main_03.wav · 1 queda como variante nueva».
func _pairs_text(where: String) -> String:
	var targets := replace_paths()
	var lines := PackedStringArray()
	for i in mini(targets.size(), 4):
		var name := source_names[i] if i < source_names.size() else "sonido %d" % (i + 1)
		lines.append("%s reemplaza a %s" % [name, targets[i].get_file()])
	if targets.size() > 4:
		lines.append("y %d parejas más" % (targets.size() - 4))
	var extra := count - targets.size()
	if extra > 0:
		lines.append("%s como variante%s nueva%s" % ["1 queda" if extra == 1 else "%d quedan" % extra, "" if extra == 1 else "s", "" if extra == 1 else "s"])
	return "En %s, por orden (alfabético):
· %s
Los reemplazados van a la papelera (_quitados); un solo «Deshacer» devuelve todo." % [where, "
· ".join(lines)]


static func _name(definition: SoundEventDefinition) -> String:
	return definition.display_name if not definition.display_name.is_empty() else definition.event_id


func _option(node_name: String) -> OptionButton:
	var list := OptionButton.new()
	list.name = node_name
	list.fit_to_longest_item = false
	list.clip_text = true
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return list


func _label(text: String, tip: String) -> Label:
	var label := Label.new()
	label.text = text
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_PASS if not tip.is_empty() else Control.MOUSE_FILTER_IGNORE
	return label


func _hint(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HintLabel"
	label.add_theme_font_size_override("font_size", 12)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

class_name SoundTunePage
extends VBoxContainer

## JUG-199: página «Ajustar» del laboratorio de sonido (panel derecho). Para el sonido elegido en
## «Probar»:
## - sin ficha propia: explica que suena con un sonido de prueba y ofrece «Crear ficha con una
##   grabación…»;
## - 1 Perillas: volumen, alcance, variación de tono, prioridad, enfriamiento y las de sus capas
##   (escombros, silbido, disparo lejano, mecánica), con lo avanzado plegado. Se oyen al volver a
##   disparar. «Guardar ficha», «Deshacer cambios» y «Versiones guardadas» (JUG-201: las últimas 10,
##   con fecha y qué cambia; «Volver a esta»);
## - 2 Grabaciones: cada capa con sus versiones: Oír, Reemplazar…, Ajustar (recortar, suavizar,
##   igualar, fundido, mono) y Borrar (JUG-252: a la Papelera, con «Deshacer»); Ogg y MP3: «Convertir a WAV para poder ajustar»; «Agregar
##   variante…»; deshacer el último cambio (también los de antes de cerrar el laboratorio). JUG-204:
##   «Editar…» abre el archivo en el editor de audio (página «Editor»).
## Cada archivo nuevo pide su origen (fuente, autor, licencia). Nada se borra: va a `_quitados/`.
## JUG-213: las perillas van en pestañas (Básico · Lejanía · Capas · Firma y ráfaga · Avanzado) para que todas,
## y «Guardar ficha», se vean a 1920×1080 sin bajar; arriba, un índice «Ir a» lleva a Perillas, Guardar y
## versiones o Grabaciones.
## Solo arma controles y llama a SoundLabTuning.

## Algo cambió en las fichas (la interfaz rehace la lista de sonidos y la página Revisar).
signal library_changed
## JUG-204: «Editar…» en un archivo: abrirlo en el editor de audio.
signal edit_requested(definition: SoundEventDefinition, layer: int, path: String)

const LICENSE_TEXT: PackedStringArray = [
	"No sé (habrá que reemplazarla antes de publicar)",
	"Propia (la grabé yo)",
	"CC0 (dominio público)",
	"CC-BY (hay que nombrar al autor)",
	"Otra (anotala en «De dónde sale»)",
]
const AUDIO_FILTER: String = "*.wav, *.ogg, *.mp3 ; Sonidos (WAV, Ogg, MP3)"
## JUG-213: pestañas de perillas: [id, título, explicación, perillas]. Cada pestaña muestra solo las perillas
## que tiene la ficha; una pestaña sin ninguna no aparece. Lo que no esté en ninguna va a «Básico».
const KNOB_SECTIONS: Array = [
	[&"basic", "Básico", "Lo principal: qué tan fuerte suena, cuánto cambia de una vez a otra y qué pasa si suenan muchos.",
		["volume_db", "volume_variation_db", "pitch_random_semitones", "priority", "cooldown_s"]],
	[&"distance", "Lejanía", "Cómo cambia al alejarse: hasta dónde se oye, el eco, la cola grabada y la grabación lejana.",
		["audible_range_m", "echo_amount", "tail_volume_db", "far_blend_from_m", "far_blend_to_m", "far_range_m"]],
	[&"layers", "Capas", "Las partes propias de este tipo de sonido (escombros, silbido, disparo lejano, mecánica del arma, bala).",
		["debris_range_m", "whistle_range_m", "launch_volume_db", "launch_range_m", "mech_range_m", "bullet_speed_mps"]],
	[&"burst", "Firma y ráfaga", "Que cada soldado suene un poco distinto, y que en una ráfaga las colas no se amontonen.",
		["shooter_signature", "burst_tail_window_s", "burst_tail_fade_ms"]],
	[&"advanced", "Avanzado", "Rara vez hace falta tocarlos.", ["reference_distance_m", "max_instances"]],
]

var tuning: SoundLabTuning
## JUG-252: aviso con «Deshacer» del laboratorio (lo pone la interfaz; null en pruebas sueltas).
var toast: SoundUndoToast
var entry: SoundLabController.Entry
var definition: SoundEventDefinition

var _content: VBoxContainer
var _status_chip: Label
var _message: Label
var _save_button: Button
var _revert_button: Button
var _versions_box: FoldableContainer
var _saved_hint: Label
var _knob_values: Dictionary = {}
var _knob_tabs: SoundTabs
## Pestaña de perillas elegida (se mantiene al rehacer la página).
var _knob_tab: StringName = &"basic"
## Secciones para el índice «Ir a»: id → Control.
var _sections: Dictionary = {}
var _file_dialog: FileDialog
var _origin_dialog: ConfirmationDialog
var _origin_source: LineEdit
var _origin_author: LineEdit
var _origin_license: OptionButton
var _player: AudioStreamPlayer
var _playing_path: String = ""
## Lo que se hace con el archivo elegido y su origen: func(path: String, origin: Dictionary).
var _pending_action: Callable = Callable()
var _pending_path: String = ""
var _last_dir: String = ""
var _last_origin: Dictionary = {"fuente": "", "autor": "", "licencia": "desconocido"}


func build(lab_tuning: SoundLabTuning) -> void:
	tuning = lab_tuning
	name = "TunePage"
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content = VBoxContainer.new()
	_content.name = "TuneContent"
	_content.add_theme_constant_override("separation", 8)
	add_child(_content)
	_player = AudioStreamPlayer.new()
	_player.name = "Preview"
	_player.bus = SoundMixer.bus_for(SoundEventDefinition.Category.UI)
	_player.finished.connect(func() -> void: _playing_path = "")
	add_child(_player)
	_build_file_dialog()
	_build_origin_dialog()
	tuning.changed.connect(func() -> void: library_changed.emit())


## Muestra la ficha del sonido elegido en «Probar».
func show_entry(new_entry: SoundLabController.Entry) -> void:
	entry = new_entry
	rebuild()


func rebuild() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_knob_values.clear()
	_sections.clear()
	_knob_tabs = null
	definition = tuning.definition_for(entry) if entry != null else null
	_content.add_child(_step_title("", "Ajustar el sonido"))
	_content.add_child(_hint("El sonido elegido en la página «Probar»:"))
	var header := HBoxContainer.new()
	var name_label := Label.new()
	name_label.name = "TuneName"
	name_label.text = entry.name if entry != null else "Ningún sonido elegido"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(name_label)
	_status_chip = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_status_chip.name = "TuneStatus"
	_status_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_status_chip)
	_content.add_child(header)
	_message = _hint("")
	_message.name = "TuneMessage"
	_message.visible = false
	_content.add_child(_message)
	if entry == null:
		_content.add_child(_hint("Elegí un sonido en la página «Probar»."))
		_set_status("—", DevTheme.TEXT_DIM)
		return
	if definition == null:
		_build_no_definition()
		return
	_content.add_child(_hint("Los cambios se oyen al volver a disparar (Espacio). Nada se guarda hasta tocar «Guardar ficha»."))
	_content.add_child(_build_index())
	_content.add_child(HSeparator.new())
	_build_knobs()
	_content.add_child(HSeparator.new())
	_build_recordings()
	_refresh_status()


## Lo que pasó con lo último que se pidió (verde-ámbar si salió bien, rojo si no).
func show_message(text: String, ok: bool = true) -> void:
	if _message == null:
		return
	_message.text = text
	_message.visible = not text.is_empty()
	_message.add_theme_color_override("font_color", DevTheme.ACCENT if ok else DevTheme.DANGER)


# --- Sin ficha ----------------------------------------------------------------------------------------

func _build_no_definition() -> void:
	_set_status("sonido de prueba", DevTheme.TEXT_DIM)
	var card := PanelContainer.new()
	card.name = "NoDefinitionCard"
	var style := DevTheme.box(DevTheme.PANEL, DevTheme.LINE, 1, 4)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(_field_label("Todavía suena con un sonido de prueba"))
	if not tuning.can_create(entry):
		column.add_child(_hint("Es un sonido de prueba general del juego: no tiene ficha propia. Elegí una explosión, un arma o un impacto para ajustarlo."))
		_content.add_child(card)
		return
	column.add_child(_hint("Para ajustarlo hace falta una ficha propia con al menos una grabación principal. Se guarda en %s/ y, desde ese momento, el juego usa tu grabación." % _shown_path(tuning.draft_folder(entry))))
	var create := _button("Crear ficha con una grabación…", func() -> void: _pick_file(_create_with), "Elegí un archivo WAV, Ogg o MP3 de tu computadora. Se copia a la carpeta de la ficha (el original no se toca).")
	create.name = "CreateDefinitionButton"
	create.theme_type_variation = &"HeroButton"
	column.add_child(create)
	column.add_child(_hint("Después vas a poder agregar más versiones y las otras capas (cola, lejana, escombros…)."))
	_content.add_child(card)


## JUG-252: «Crear su sonido» → «Con un archivo de sonido» de la página Probar: abre el mismo «Crear ficha con una
## grabación…» (elegir archivo y anotar su origen). Devuelve si se puede crear.
func ask_create() -> bool:
	if entry == null or not tuning.can_create(entry):
		return false
	_pick_file(_create_with)
	return true


func _create_with(path: String, origin: Dictionary) -> void:
	var created := tuning.create_definition(entry, path, origin)
	if created == null:
		show_message(tuning.writer.last_error, false)
		return
	rebuild()
	show_message("Ficha creada: ahora suena con %s. Disparalo para oírlo." % path.get_file())


# --- Perillas -----------------------------------------------------------------------------------------

## JUG-213: índice «Ir a»: lleva a cada parte de la página (el panel es angosto y las grabaciones, largas).
func _build_index() -> Control:
	var row := HFlowContainer.new()
	row.name = "TuneIndex"
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	var label := DevTheme.dim(Label.new())
	label.text = "Ir a:"
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	for info: Array in [[&"knobs", "Perillas"], [&"save", "Guardar"], [&"recordings", "Grabaciones"]]:
		var id: StringName = info[0]
		var tip := {&"knobs": "Subir hasta las perillas.", &"save": "Ir a «Guardar ficha», «Deshacer cambios» y «Versiones guardadas».",
			&"recordings": "Bajar hasta las grabaciones de cada capa (oír, reemplazar, quitar, editar)."}
		var button := _button(str(info[1]), func() -> void: go_to_section(id), str(tip[id]))
		button.name = "GoTo_" + str(id)
		button.flat = true
		row.add_child(button)
	return row


## Lleva el panel hasta una sección (&"knobs", &"save" o &"recordings"). Devuelve si la encontró.
func go_to_section(id: StringName) -> bool:
	var target := _sections.get(id) as Control
	if target == null:
		return false
	var scroll := _scroll()
	if scroll == null:
		return true
	var top := target.global_position.y - (scroll.global_position.y - scroll.scroll_vertical)
	scroll.scroll_vertical = maxi(roundi(top) - 4, 0)
	return true


func _scroll() -> ScrollContainer:
	var node := get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	return node as ScrollContainer


## En qué pestaña va una perilla.
static func section_of(property: String) -> StringName:
	for info: Array in KNOB_SECTIONS:
		if (info[3] as Array).has(property):
			return info[0]
	return &"basic"


func knob_tabs() -> SoundTabs:
	return _knob_tabs


func _build_knobs() -> void:
	var knobs_title := _step_title("1", "Perillas")
	knobs_title.name = "Section_knobs"
	_sections[&"knobs"] = knobs_title
	_content.add_child(knobs_title)
	var shown := tuning.knobs_for(definition)
	shown.append_array(SoundLabTuning.ADVANCED_KNOBS)
	# Dentro de cada pestaña, en el orden de KNOB_SECTIONS (lo que no esté, al final de «Básico»).
	var order := func(property: String) -> int:
		for info: Array in KNOB_SECTIONS:
			var at := (info[3] as Array).find(property)
			if at >= 0:
				return at
		return 100
	var sorted: Array = Array(shown)
	sorted.sort_custom(func(a: String, b: String) -> bool: return int(order.call(a)) < int(order.call(b)))
	var by_section := {}
	for property: String in sorted:
		var id := section_of(property)
		if not by_section.has(id):
			by_section[id] = []
		(by_section[id] as Array).append(property)
	_knob_tabs = SoundTabs.new()
	_knob_tabs.name = "KnobTabs"
	for info: Array in KNOB_SECTIONS:
		var id: StringName = info[0]
		if not by_section.has(id):
			continue
		var page := VBoxContainer.new()
		page.name = "KnobPage_" + str(id)
		page.add_theme_constant_override("separation", 8)
		page.add_child(_hint(str(info[2])))
		for property: String in by_section[id]:
			page.add_child(_knob(property))
		var names := PackedStringArray()
		for property: String in by_section[id]:
			names.append(str(SoundLabTuning.KNOBS[property][0]))
		_knob_tabs.add_page(id, str(info[1]), page, "%s\n%s" % [str(info[2]), ", ".join(names)])
	_knob_tabs.show_page(_knob_tab if _knob_tabs.page(_knob_tab) != null else &"basic")
	_knob_tabs.page_changed.connect(func(id: StringName) -> void: _knob_tab = id)
	_content.add_child(_knob_tabs)
	var save_anchor := Control.new()
	save_anchor.name = "Section_save"
	_sections[&"save"] = save_anchor
	_content.add_child(save_anchor)
	_save_button = _button("Guardar ficha", save, "Guarda estos valores en el archivo de la ficha.\nAntes guarda la anterior en «Versiones guardadas», por si querés volver.")
	_save_button.name = "SaveButton"
	_save_button.theme_type_variation = &"HeroButton"
	_content.add_child(_save_button)
	_revert_button = _button("Deshacer cambios", revert, "Vuelve las perillas a lo último guardado.")
	_revert_button.name = "RevertButton"
	_content.add_child(_revert_button)
	_versions_box = FoldableContainer.new()
	_versions_box.name = "VersionsBox"
	_versions_box.folded = true
	_versions_box.tooltip_text = "Cada «Guardar ficha» guarda antes la versión anterior. Podés volver a cualquiera."
	_content.add_child(_versions_box)
	_saved_hint = _hint("")
	_saved_hint.name = "SavedHint"
	_content.add_child(_saved_hint)


func _knob(property: String) -> Control:
	var info: Array = SoundLabTuning.KNOBS[property]
	var box := VBoxContainer.new()
	box.name = "Knob_" + property
	box.add_theme_constant_override("separation", 2)
	var header := HBoxContainer.new()
	var label := _field_label(str(info[0]))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.tooltip_text = str(info[5])
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_child(label)
	var value_label := Label.new()
	value_label.name = "Value"
	header.add_child(value_label)
	box.add_child(header)
	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = float(info[1])
	slider.max_value = float(info[2])
	slider.step = float(info[3])
	slider.exp_edit = bool(info[6])
	slider.tooltip_text = str(info[5])
	slider.focus_mode = Control.FOCUS_NONE
	_style_slider(slider)
	slider.set_value_no_signal(float(definition.get(property)))
	slider.value_changed.connect(func(value: float) -> void: set_knob(property, value))
	box.add_child(slider)
	_knob_values[property] = value_label
	value_label.text = knob_text(property, float(definition.get(property)))
	return box


## Cambia una perilla (lo mismo que mover el deslizador).
func set_knob(property: String, value: float) -> void:
	if definition == null:
		return
	tuning.set_value(definition, property, value)
	# JUG-203: «Lejana: desde» y «Lejana: hasta» se empujan entre sí (desde nunca pasa a hasta).
	if property.begins_with("far_blend_"):
		_sync_sliders()
	if _knob_values.has(property):
		(_knob_values[property] as Label).text = knob_text(property, float(definition.get(property)))
	_refresh_status()


static func knob_text(property: String, value: float) -> String:
	var unit: String = SoundLabTuning.KNOBS[property][4]
	match unit:
		"dB":
			return ("%+.1f dB" % value).replace(".", ",")
		"m", "m/s":
			return "%s %s" % [_thousands(value), unit]
		"semitonos":
			return ("± %.1f semitonos" % value).replace(".", ",")
		"± dB":
			return ("± %.1f dB" % value).replace(".", ",")
		"eco":
			return "sin eco" if value <= 0.001 else "%d %%" % roundi(value * 100.0)
		"firma":
			return "todos iguales" if value <= 0.001 else "%d %%" % roundi(value * 100.0)
		"ms":
			return "%d ms" % roundi(value)
		"s":
			return ("%.2f s" % value).replace(".", ",")
	if property == "priority":
		return "%d de 100" % roundi(value)
	return str(roundi(value))


func save() -> void:
	if definition == null:
		return
	if tuning.save(definition):
		show_message("Guardada en %s. La versión anterior quedó en «Versiones guardadas»." % definition.resource_path.get_file())
	else:
		show_message(tuning.writer.last_error, false)
	_refresh_status()


func revert() -> void:
	if definition == null:
		return
	tuning.revert(definition)
	_sync_sliders()
	show_message("Perillas devueltas a lo último guardado.")
	_refresh_status()


## Vuelve a la versión guardada `version_path` (antes guarda la de ahora como versión).
func restore_version(version_path: String) -> void:
	if definition == null:
		return
	if tuning.is_dirty(definition):
		show_message("Primero guardá o deshacé los cambios de las perillas: si no, se perderían.", false)
		return
	var date := SoundLibraryWriter.version_date(version_path)
	if tuning.restore_version(definition, version_path):
		_sync_sliders()
		show_message("La ficha volvió a la versión del %s. La que tenías quedó primera en «Versiones guardadas»." % date)
	else:
		show_message(tuning.writer.last_error, false)
	_refresh_status()


func _sync_sliders() -> void:
	for property: String in _knob_values:
		var label := _knob_values[property] as Label
		var slider := label.get_parent().get_parent().get_node("Slider") as HSlider
		slider.set_value_no_signal(float(definition.get(property)))
		label.text = knob_text(property, float(definition.get(property)))


func _refresh_status() -> void:
	if definition == null or _save_button == null:
		return
	var dirty := tuning.is_dirty(definition)
	_set_status("cambios sin guardar" if dirty else "guardada", DevTheme.ACCENT if dirty else DevTheme.TEXT_DIM)
	_save_button.disabled = not dirty
	_revert_button.disabled = not dirty
	_saved_hint.text = "Ficha: %s" % _shown_path(definition.resource_path)
	_refresh_versions(dirty)


## Lista «Versiones guardadas»: fecha, qué cambia si se vuelve a esa y «Volver a esta».
func _refresh_versions(dirty: bool) -> void:
	if _versions_box == null:
		return
	for child in _versions_box.get_children():
		_versions_box.remove_child(child)
		child.queue_free()
	var list := tuning.versions(definition)
	_versions_box.title = "Versiones guardadas · %s" % ("ninguna todavía" if list.is_empty() else str(list.size()))
	var column := VBoxContainer.new()
	column.name = "VersionList"
	column.add_theme_constant_override("separation", 6)
	_versions_box.add_child(column)
	column.add_child(_hint("Cada «Guardar ficha» guarda antes la versión anterior. Quedan las últimas %d; las más viejas pasan a la carpeta _quitados (no se borran)." % SoundLibraryWriter.MAX_VERSIONS))
	if list.is_empty():
		column.add_child(_hint("Todavía no hay: aparecen al guardar la ficha."))
		return
	if dirty:
		var warn := _hint("Para volver a una versión, primero guardá o deshacé los cambios de las perillas.")
		warn.add_theme_color_override("font_color", DevTheme.ACCENT)
		column.add_child(warn)
	for i in list.size():
		var version: Dictionary = list[i]
		var card := PanelContainer.new()
		card.name = "Version_%d" % i
		var style := DevTheme.box(DevTheme.PANEL, DevTheme.LINE, 1, 4)
		style.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", style)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		card.add_child(row)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", 0)
		var date := Label.new()
		date.text = str(version["date"])
		date.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		date.custom_minimum_size = Vector2(120, 0)
		texts.add_child(date)
		var summary := _hint(("La anterior. Cambia: " if i == 0 else "Cambia: ") + str(version["summary"]))
		summary.tooltip_text = "Si volvés a esta versión cambia: %s" % str(version["summary"])
		summary.mouse_filter = Control.MOUSE_FILTER_PASS
		texts.add_child(summary)
		row.add_child(texts)
		var path := str(version["path"])
		var back := _button("Volver a esta", func() -> void: restore_version(path),
			"Vuelve la ficha a esta versión. La de ahora se guarda antes como versión: podés volver a ella.")
		back.name = "Restore"
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back.disabled = dirty
		row.add_child(back)
		column.add_child(card)


func _set_status(text: String, color: Color) -> void:
	_status_chip.text = text
	DevTheme.chip(_status_chip, color)


# --- Grabaciones --------------------------------------------------------------------------------------

func _build_recordings() -> void:
	var title := _step_title("2", "Grabaciones")
	title.name = "Section_recordings"
	_sections[&"recordings"] = title
	_content.add_child(title)
	_content.add_child(_hint("«Reemplazar…» copia un archivo de tu computadora a la carpeta de la ficha y suena al instante. «Borrar» y los cambios no destruyen nada: lo viejo va a la Papelera y «Deshacer» (o Ctrl+Z) lo devuelve."))
	for layer in tuning.layers_for(definition):
		_content.add_child(_layer_box(layer))
	var undo_text := tuning.writer.undo_text(definition.folder)
	var undo_count := tuning.writer.undo_count(definition.folder)
	var undo := _button("Deshacer: " + undo_text if not undo_text.is_empty() else "Deshacer el último cambio de archivos", undo_files,
		"Devuelve los archivos a como estaban antes del último cambio. Se acuerda de los últimos %d cambios, también de antes de cerrar el laboratorio.%s" % [
			SoundLibraryWriter.MAX_UNDO_STEPS, ("\nHay %d para deshacer." % undo_count) if undo_count > 0 else ""])
	undo.name = "UndoFilesButton"
	undo.disabled = undo_text.is_empty()
	undo.clip_text = true
	undo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_content.add_child(undo)
	var folder := _button("Abrir la carpeta de la ficha", func() -> void: OS.shell_open(ProjectSettings.globalize_path(definition.folder)),
		"Abre la carpeta de esta ficha en el explorador de archivos")
	_content.add_child(folder)
	var up := _button("Subir a las perillas", func() -> void: go_to_section(&"knobs"), "Vuelve arriba, a las perillas y «Guardar ficha».")
	up.name = "BackToKnobs"
	up.flat = true
	_content.add_child(up)


func _layer_box(layer: int) -> Control:
	var files := tuning.files(definition, layer)
	var sub: String = SoundEventDefinition.LAYER_FOLDERS[layer][0]
	var fold := FoldableContainer.new()
	fold.name = "Layer_" + sub
	var layer_name: String = SoundEventDefinition.LAYER_TEXT[layer]
	fold.title = "%s · %s" % [layer_name.substr(0, 1).to_upper() + layer_name.substr(1),"sin archivos" if files.is_empty() else ("1 archivo" if files.size() == 1 else "%d archivos" % files.size())]
	fold.folded = files.is_empty() and layer != SoundEventDefinition.LAYER_MAIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	fold.add_child(column)
	column.add_child(_hint(str(SoundLabTuning.LAYER_HELP.get(layer, ""))))
	if not definition.has_layer(layer):
		var off := _hint("Esta capa está desmarcada en la ficha: sus archivos no suenan.")
		off.add_theme_color_override("font_color", DevTheme.DANGER)
		column.add_child(off)
	if files.is_empty() and layer != SoundEventDefinition.LAYER_MAIN:
		column.add_child(_hint("Sin archivos: suena el sonido de prueba o se arma con el principal."))
	for path in files:
		column.add_child(_file_row(layer, path))
	var add := _button("Agregar variante…", func() -> void: _pick_file(func(source: String, origin: Dictionary) -> void: _add(layer, source, origin)),
		"Suma otro archivo a esta capa: el juego elige uno distinto cada vez.")
	add.name = "Add_" + sub
	column.add_child(add)
	return fold


func _file_row(layer: int, path: String) -> Control:
	var stream := tuning.load_file(path)
	var panel := PanelContainer.new()
	panel.name = "File_" + path.get_file().get_basename()
	var style := DevTheme.box(DevTheme.PANEL, DevTheme.LINE, 1, 4)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var top := HBoxContainer.new()
	var file_label := Label.new()
	file_label.text = path.get_file()
	file_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	file_label.clip_text = true
	file_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	file_label.tooltip_text = path
	file_label.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(file_label)
	var format := DevTheme.dim(Label.new())
	format.add_theme_font_size_override("font_size", 12)
	format.text = SoundWavTools.describe(stream, path)
	top.add_child(format)
	column.add_child(top)
	var origin := tuning.origin_of(definition, path)
	var unknown := str(origin["licencia"]).to_lower() == SoundValidator.UNKNOWN_LICENSE
	var origin_label := _hint("Origen: %s · %s" % [str(origin["fuente"]) if not str(origin["fuente"]).is_empty() else "sin anotar",
		"desconocido: reemplazar antes de publicar" if unknown else str(origin["licencia"])])
	origin_label.add_theme_font_size_override("font_size", 12)
	if unknown:
		origin_label.add_theme_color_override("font_color", DevTheme.ACCENT)
	column.add_child(origin_label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	var listen := _button("Oír", func() -> void: preview(path), "Escucha este archivo solo, tal cual (sin distancia ni eco)")
	listen.name = "Listen"
	buttons.add_child(listen)
	var replace := _button("Reemplazar…", func() -> void: _pick_file(func(source: String, new_origin: Dictionary) -> void: _replace(layer, path, source, new_origin)),
		"Elegí otro archivo: toma el lugar de este, y este va a la carpeta _quitados.")
	replace.name = "Replace"
	replace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(replace)
	var tools := MenuButton.new()
	tools.name = "Tools"
	tools.text = "Ajustar ▾"
	tools.flat = false
	var reason := SoundWavTools.why_not_editable(stream) if stream != null else "No se pudo leer el archivo."
	if reason.is_empty():
		tools.tooltip_text = "Recortar silencio, suavizar bordes, igualar volumen, fundido de salida o pasar a mono.\nGuarda un archivo nuevo; el original va a _quitados."
		var popup := tools.get_popup()
		var ids: Array = SoundWavTools.OPERATIONS.keys()
		for i in ids.size():
			var info: Array = SoundWavTools.OPERATIONS[ids[i]]
			popup.add_item(str(info[0]), i)
			popup.set_item_tooltip(i, str(info[1]))
		popup.id_pressed.connect(func(id: int) -> void: _edit(layer, path, str(ids[id])))
	else:
		tools.disabled = true
		tools.tooltip_text = reason
	buttons.add_child(tools)
	var edit := _button("Editar en el editor de audio…", func() -> void: edit_requested.emit(definition, layer, path),
		"Abre este archivo en el editor de audio: cortar, copiar, pegar, efectos y cortar una ráfaga en disparos.\nAl guardar, la versión editada lo reemplaza (el anterior queda en _quitados).")
	edit.name = "EditFile"
	edit.disabled = stream == null
	# JUG-252: «Borrar» en un clic: va a la Papelera y el aviso trae «Deshacer» (también Ctrl+Z).
	var only_main := layer == SoundEventDefinition.LAYER_MAIN and tuning.files(definition, layer).size() <= 1
	var remove := _button("Borrar", func() -> void: remove_file(layer, path),
		"Es la única grabación principal: sin ella la ficha no suena. Usá «Reemplazar…», o «Quitar su sonido» en Probar para dejar este sonido sin ficha." if only_main
		else "Borrar este archivo de la capa: va a la Papelera (no se destruye). El aviso de abajo trae «Deshacer» (o Ctrl+Z).")
	remove.name = "Remove"
	remove.add_theme_color_override("font_color", DevTheme.DANGER)
	remove.disabled = only_main
	buttons.add_child(remove)
	column.add_child(buttons)
	column.add_child(edit)
	if not reason.is_empty() and SoundWavTools.convertible(stream):
		# JUG-201: Ogg y MP3 se pasan a WAV y desde ahí se ajustan.
		var convert := _button("Convertir a WAV para poder ajustar", func() -> void: _convert(layer, path),
			"Hace una copia WAV de este archivo (suena igual) y la usa en su lugar; el original queda en la carpeta _quitados.\nDespués se puede recortar, suavizar, igualar…")
		convert.name = "Convert"
		column.add_child(convert)
	elif not reason.is_empty():
		var note := _hint(reason)
		note.add_theme_font_size_override("font_size", 12)
		column.add_child(note)
	return panel


## Escucha un archivo tal cual (otra vez: para).
func preview(path: String) -> void:
	if _playing_path == path and _player.playing:
		_player.stop()
		_playing_path = ""
		return
	var stream := tuning.load_file(path)
	if stream == null:
		show_message("No se pudo leer %s." % path.get_file(), false)
		return
	_player.stream = stream
	_player.play()
	_playing_path = path


func _add(layer: int, source: String, origin: Dictionary) -> void:
	var path := tuning.add_file(definition, layer, source, origin)
	_after_file_change(path, "Agregado como %s. Disparalo para oírlo." % path.get_file())


func _replace(layer: int, old_path: String, source: String, origin: Dictionary) -> void:
	var path := tuning.replace_file(definition, layer, old_path, source, origin)
	_after_file_change(path, "%s reemplazó a %s (que quedó en _quitados). Disparalo para oírlo." % [path.get_file(), old_path.get_file()])


## JUG-252: «Borrar» un archivo de la ficha (a la Papelera) con «Deshacer» en el aviso del laboratorio.
func remove_file(layer: int, path: String) -> bool:
	var result := tuning.remove_files(PackedStringArray([path]))
	var removed: Array = result["removed"]
	if removed.is_empty():
		var errors: PackedStringArray = result["errors"]
		tuning.writer.last_error = errors[0].get_slice(": ", 1) if not errors.is_empty() else ""
		_after_file_change("", "")
		return false
	_after_file_change(path, "%s fue a la Papelera." % path.get_file())
	library_changed.emit()
	if toast != null:
		var title := layer_name(layer)
		toast.push("Borrado %s (%s) de «%s»." % [path.get_file(), title, SoundLabController.cue_name(definition)], func() -> String:
			var back := tuning.undo_removed(removed)
			if back == 0:
				return ""
			if entry != null:
				rebuild()
			library_changed.emit()
			return "%s volvió a su capa" % path.get_file())
	return true


static func layer_name(layer: int) -> String:
	return SoundLabTuning.layer_title(layer)


func _edit(layer: int, path: String, operation: String) -> void:
	var result := tuning.edit_file(definition, layer, path, operation)
	var name: String = SoundWavTools.OPERATIONS[operation][0]
	_after_file_change(result, "%s: listo, ahora suena %s (el original quedó en _quitados)." % [name, result.get_file()])


func _convert(layer: int, path: String) -> void:
	var result := tuning.convert_file(definition, layer, path)
	_after_file_change(result, "Convertido: ahora suena %s, que se puede ajustar (el original quedó en _quitados)." % result.get_file())


func undo_files() -> void:
	var text := tuning.undo_files(definition)
	_after_file_change(text, "Deshecho: %s." % text)


func _after_file_change(result: String, ok_text: String) -> void:
	var error := tuning.writer.last_error
	_player.stop()
	_playing_path = ""
	if result.is_empty():
		show_message(error if not error.is_empty() else "No se pudo.", false)
		return
	rebuild()
	show_message(ok_text if error.is_empty() else ok_text + " Aviso: " + error, error.is_empty())


# --- Elegir archivo y origen --------------------------------------------------------------------------

func _build_file_dialog() -> void:
	_file_dialog = FileDialog.new()
	_file_dialog.name = "FileDialog"
	_file_dialog.title = "Elegir una grabación"
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray([AUDIO_FILTER])
	# El diálogo de Windows: el que el usuario ya conoce.
	_file_dialog.use_native_dialog = true
	_file_dialog.file_selected.connect(file_chosen)
	add_child(_file_dialog)


func _build_origin_dialog() -> void:
	_origin_dialog = ConfirmationDialog.new()
	_origin_dialog.name = "OriginDialog"
	_origin_dialog.title = "¿De dónde sale esta grabación?"
	_origin_dialog.ok_button_text = "Copiar y usar"
	_origin_dialog.cancel_button_text = "Cancelar"
	_origin_dialog.theme = DevTheme.shared()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.custom_minimum_size = Vector2(420, 0)
	_origin_dialog.add_child(column)
	var intro := _hint("Sirve para los créditos y para saber qué hay que reemplazar antes de publicar el juego. Si no sabés, dejá «No sé».")
	intro.name = "OriginIntro"
	# Ancho real desde el principio: si no, el alto se calcula con el ancho mínimo y queda un hueco.
	intro.custom_minimum_size = Vector2(420, 0)
	column.add_child(intro)
	column.add_child(_field_label("De dónde sale"))
	_origin_source = LineEdit.new()
	_origin_source.name = "OriginSource"
	_origin_source.placeholder_text = "Grabación propia, video de YouTube, freesound.org…"
	column.add_child(_origin_source)
	column.add_child(_field_label("Autor (si se sabe)"))
	_origin_author = LineEdit.new()
	_origin_author.name = "OriginAuthor"
	_origin_author.placeholder_text = "Nombre o usuario"
	column.add_child(_origin_author)
	column.add_child(_field_label("Licencia"))
	_origin_license = OptionButton.new()
	_origin_license.name = "OriginLicense"
	for text in LICENSE_TEXT:
		_origin_license.add_item(text)
	column.add_child(_origin_license)
	_origin_dialog.confirmed.connect(origin_confirmed)
	add_child(_origin_dialog)


## Pide un archivo y después su origen; `action(path, origin)` hace el cambio.
func _pick_file(action: Callable) -> void:
	_pending_action = action
	if not _last_dir.is_empty():
		_file_dialog.current_dir = _last_dir
	_file_dialog.popup_centered_ratio(0.6)


## Se eligió un archivo: pregunta su origen (con lo último que se anotó ya escrito).
func file_chosen(path: String) -> void:
	_pending_path = path
	_last_dir = path.get_base_dir()
	_origin_source.text = str(_last_origin.get("fuente", ""))
	_origin_author.text = str(_last_origin.get("autor", ""))
	_origin_license.select(maxi(SoundLibraryWriter.LICENSES.find(str(_last_origin.get("licencia", "desconocido"))), 0))
	_origin_dialog.title = "¿De dónde sale «%s»?" % path.get_file()
	_origin_dialog.reset_size()
	_origin_dialog.popup_centered()


## «Copiar y usar»: copia el archivo con su origen.
func origin_confirmed() -> void:
	var origin := {
		"fuente": _origin_source.text.strip_edges(),
		"autor": _origin_author.text.strip_edges(),
		"licencia": SoundLibraryWriter.LICENSES[clampi(_origin_license.selected, 0, SoundLibraryWriter.LICENSES.size() - 1)],
	}
	_last_origin = origin
	var action := _pending_action
	var path := _pending_path
	_pending_action = Callable()
	_pending_path = ""
	if action.is_valid() and not path.is_empty():
		action.call(path, origin)


func origin_dialog() -> ConfirmationDialog:
	return _origin_dialog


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
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button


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


## Ruta para mostrar: «assets/sound/…» si es la carpeta del juego; si no (pruebas), la ruta entera.
func _shown_path(path: String) -> String:
	if tuning.writer.root == SoundLibrary.DEFAULT_ROOT:
		return path.trim_prefix("res://")
	return path


static func _thousands(value: float) -> String:
	var text := str(roundi(value))
	if text.length() > 3:
		text = text.substr(0, text.length() - 3) + " " + text.substr(text.length() - 3)
	return text

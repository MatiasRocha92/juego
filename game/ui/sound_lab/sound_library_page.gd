class_name SoundLibraryPage
extends PanelContainer

## JUG-205: página «Biblioteca» del laboratorio de sonido. Muestra TODOS los sonidos de assets/sound en un
## árbol ficha → capa → archivo, con buscador y filtros (una capa; fichas a las que les falta alguna capa).
## - Doble clic (o Intro) abre el archivo en el Editor; «Oír» (o Espacio) lo escucha.
## - Oír al pasar el mouse: con el puntero 0,3 s quieto sobre un archivo, suena; se corta al salir o al
##   pasar a otro. Se apaga con su casilla.
## - Arrastrar desde Windows: la capa que queda bajo el puntero se propone como destino (lo maneja
##   SoundLabHud con `drop_target_at`). «Agregar archivo…» hace lo mismo para quien no arrastra.
## JUG-207:
## - columnas «Volumen» (cuánto se aparta de la mediana de su capa) y «Revisión» (satura, avisos de
##   calidad), medidas en otro hilo por SoundFileAnalysis; filtros «Saturados», «Con avisos» y «Favoritos»;
## - estrella (clic en ella) y nota de cada archivo (SoundLabTuning.set_note);
## - selección múltiple (Ctrl+clic, Mayús+clic; una capa o una ficha elegida cuenta todos sus archivos):
##   «Aplicar a los elegidos…» e «Igualar al resto de la capa», en otro hilo, con «Deshacer lo último»;
## - «Versiones anteriores…» del archivo elegido (oír y volver a una).
## JUG-213:
## - la columna «Tipo y formato» dice cuánto dura cada archivo (de su cabecera, sin decodificarlo);
## - lo revisado queda guardado en cada ficha (SoundFileAnalysis): al volver a abrir solo se revisa lo cambiado;
## - «Deshacer lo último» tiene historial: deshace los lotes de a uno, del más nuevo al más viejo.
## Solo arma controles y llama a SoundLabTuning; los archivos los escribe SoundLibraryWriter.

## Abrir el archivo en el Editor.
signal edit_requested(definition: SoundEventDefinition, layer: int, path: String)
## Agregar archivos de la computadora a esa capa (la interfaz pregunta el destino y el origen).
signal import_requested(paths: PackedStringArray, definition: SoundEventDefinition, layer: int)
## JUG-207: cambiaron grabaciones (aplicar a varios, volver a una versión): las otras páginas se ponen al día.
signal library_changed

## Segundos quieto sobre una fila antes de que suene.
const HOVER_DELAY_S: float = 0.3
const KEYS_TEXT: String = "Doble clic abrir · Espacio oír · Supr borrar · Ctrl+clic elegir varios · estrella: favorito · soltá archivos sobre una capa"
const KEYS_TIP: String = "Doble clic o Intro: abrir el archivo en el Editor\nEspacio: oír o parar el archivo elegido\nSupr: borrar los elegidos (a la Papelera; Ctrl+Z deshace)\nCtrl+clic / Mayús+clic: elegir varios (una capa o una ficha elegida cuenta todos sus archivos)\nClic en la estrella: marcar o desmarcar favorito\nPasar el mouse 0,3 s sobre un archivo: lo oye (casilla «Oír al pasar el mouse»)\nArrastrar WAV, Ogg o MP3 desde Windows sobre una capa: agregarlos ahí\nEsc: salir al menú"
## Columnas del árbol.
const COL_NAME: int = 0
const COL_FORMAT: int = 1
const COL_LOUDNESS: int = 2
const COL_REVIEW: int = 3
const COL_ORIGIN: int = 4
const STAR_BUTTON: int = 1
## Cada cuánto se rehace la lista mientras llegan revisiones con un filtro de revisión puesto (s).
const FILTER_REFRESH_S: float = 0.6

var tuning: SoundLabTuning
## JUG-252: aviso con «Deshacer» del laboratorio (lo pone la interfaz; null en pruebas sueltas).
var toast: SoundUndoToast
## Casilla «Oír al pasar el mouse».
var hover_listen: bool = true
## Revisión de los archivos (pico, volumen, avisos) en otro hilo.
var analysis := SoundFileAnalysis.new()

var _tree: Tree
var _search: LineEdit
var _layer_filter: OptionButton
var _layer_filter_ids: Array[int] = [0]
var _missing_check: CheckBox
var _clipped_check: CheckBox
var _warnings_check: CheckBox
var _favorites_check: CheckBox
var _hover_check: CheckBox
var _summary: Label
var _delete_button: Button
var _analysis_chip: Label
var _message: Label
var _play_button: Button
var _open_button: Button
var _add_button: Button
var _batch_button: Button
var _match_button: Button
var _history_button: Button
var _undo_button: Button
var _star_button: Button
var _note_edit: LineEdit
var _note_label: Label
var _file_dialog: FileDialog
var _batch_dialog: SoundBatchDialog
var _history_dialog: AcceptDialog
var _history_panel: SoundFilePanel
var _history_path: String = ""
var _player: AudioStreamPlayer
var _playing_path: String = ""
var _hover_item: TreeItem
var _hover_time: float = 0.0
var _hover_played: bool = false
var _files_shown := PackedStringArray()
var _definitions_shown: Array[SoundEventDefinition] = []
var _last_dir: String = ""
var _note_path: String = ""
var _filter_refresh_wait: float = -1.0
## Trabajo de «Aplicar a los elegidos» en otro hilo.
var _job: int = -1
var _job_result: Variant
var _job_done: Callable = Callable()
## false: todo en el mismo hilo (pruebas).
var threaded: bool = true
## JUG-213: historial de «Aplicar a los elegidos» / «Igualar»: [{note, folders, count, time}], el más nuevo al
## final (para «Deshacer lo último», de a un lote por vez).
var _batches: Array[Dictionary] = []
## Lotes que se recuerdan como mucho (los más viejos se siguen deshaciendo ficha por ficha en Ajustar).
const MAX_BATCHES: int = 20


func build(lab_tuning: SoundLabTuning) -> void:
	tuning = lab_tuning
	name = "LibraryPage"
	var style := DevTheme.box(DevTheme.PANEL_ALT, DevTheme.LINE, 0)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", style)
	_player = AudioStreamPlayer.new()
	_player.name = "LibraryPlayer"
	_player.bus = SoundMixer.bus_for(SoundEventDefinition.Category.UI)
	_player.finished.connect(func() -> void:
		_playing_path = ""
		_refresh_buttons())
	add_child(_player)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.add_child(_build_header())
	column.add_child(_hint("Todos los sonidos del juego, por ficha y por capa. Doble clic abre el archivo en el Editor; pasá el mouse sobre un archivo para oírlo. Ctrl+clic elige varios para cambiarlos juntos. Para agregar grabaciones, arrastralas desde Windows sobre una capa (o «Agregar archivo…»)."))
	column.add_child(_build_filters())
	column.add_child(_build_filters_2())
	_tree = Tree.new()
	_tree.name = "LibraryTree"
	_tree.columns = 5
	_tree.column_titles_visible = true
	_tree.set_column_title(COL_NAME, "Sonido")
	_tree.set_column_title(COL_FORMAT, "Tipo y formato")
	_tree.set_column_title(COL_LOUDNESS, "Volumen")
	_tree.set_column_title(COL_REVIEW, "Revisión")
	_tree.set_column_title(COL_ORIGIN, "Origen y licencia")
	_tree.set_column_title_tooltip_text(COL_LOUDNESS, "Cuánto más fuerte (+) o más bajo (−) suena cada archivo que el resto de su capa (la mediana). En rojo si se aparta más de 3 dB.")
	_tree.set_column_title_tooltip_text(COL_REVIEW, "Si satura (pasa del máximo) y los avisos de calidad que encontró el juego al revisarlo.")
	_tree.set_column_expand(COL_NAME, true)
	_tree.set_column_expand_ratio(COL_NAME, 2)
	_tree.set_column_expand(COL_FORMAT, true)
	_tree.set_column_expand_ratio(COL_FORMAT, 1)
	_tree.set_column_expand(COL_LOUDNESS, false)
	_tree.set_column_custom_minimum_width(COL_LOUDNESS, 130)
	_tree.set_column_expand(COL_REVIEW, true)
	_tree.set_column_expand_ratio(COL_REVIEW, 1)
	_tree.set_column_expand(COL_ORIGIN, true)
	_tree.set_column_expand_ratio(COL_ORIGIN, 2)
	for col in [COL_FORMAT, COL_LOUDNESS, COL_REVIEW, COL_ORIGIN]:
		_tree.set_column_clip_content(col, true)
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_MULTI
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.focus_mode = Control.FOCUS_CLICK
	_tree.multi_selected.connect(func(_item: TreeItem, _column: int, _selected: bool) -> void: _after_selection())
	_tree.item_activated.connect(open_selected)
	_tree.button_clicked.connect(_on_tree_button)
	_tree.gui_input.connect(_on_tree_input)
	_tree.mouse_exited.connect(func() -> void: hover_item(null))
	column.add_child(_tree)
	column.add_child(_build_note_row())
	column.add_child(_build_actions())
	_build_file_dialog()
	_build_batch_dialogs()
	analysis.updated.connect(_on_analysis_updated)
	refresh()


func _process(delta: float) -> void:
	analysis.poll()
	_poll_job()
	if _filter_refresh_wait >= 0.0:
		_filter_refresh_wait -= delta
		if _filter_refresh_wait < 0.0:
			refresh()
	if _hover_item == null or _hover_played or not hover_listen or not visible:
		return
	_hover_time += delta
	if _hover_time >= HOVER_DELAY_S:
		_hover_played = true
		var meta := _meta(_hover_item)
		if str(meta.get("kind", "")) == "file":
			preview(str(meta["path"]), true)


func _exit_tree() -> void:
	analysis.wait()
	if _job >= 0:
		_finish_job()


# --- Lista ----------------------------------------------------------------------------------------------

## Rehace el árbol con lo que hay en el disco y los filtros de ahora (conserva los archivos elegidos).
func refresh() -> void:
	if _tree == null:
		return
	_filter_refresh_wait = -1.0
	var keep := selected_path()
	var keep_many := selected_paths()
	var keep_layer := selected_layer()
	var keep_definition := selected_definition()
	_hover_item = null
	_tree.clear()
	_files_shown = PackedStringArray()
	_definitions_shown.clear()
	var root := _tree.create_item()
	var text := _search.text.strip_edges().to_lower()
	var only_layer := _layer_filter_ids[clampi(_layer_filter.selected, 0, _layer_filter_ids.size() - 1)]
	var only_missing := _missing_check.button_pressed
	var only_clipped := _clipped_check.button_pressed
	var only_warnings := _warnings_check.button_pressed
	var only_favorites := _favorites_check.button_pressed
	var review_filter := only_clipped or only_warnings
	var total_files := 0
	var definitions := tuning.all_definitions()
	var select_item: TreeItem = null
	var also_select: Array[TreeItem] = []
	var to_measure := PackedStringArray()
	for definition in definitions:
		var missing := tuning.missing_layers(definition)
		if only_missing and missing.is_empty():
			continue
		var favorites := tuning.writer.favorite_paths(definition.folder) if only_favorites else PackedStringArray()
		var name_hit := text.is_empty() or _matches(text, [_name(definition), definition.event_id, definition.folder.get_file()])
		var definition_item: TreeItem = null
		for layer in tuning.layers_for(definition):
			if only_layer != 0 and layer != only_layer:
				continue
			var files := tuning.files(definition, layer)
			total_files += files.size()
			to_measure.append_array(files)
			var layer_hit := name_hit or _matches(text, [SoundLabTuning.layer_title(layer), SoundLibraryWriter.layer_dir(definition, layer).get_file()])
			var shown := PackedStringArray()
			for path in files:
				if not (layer_hit or _matches(text, [path.get_file()])):
					continue
				if only_favorites and not favorites.has(path):
					continue
				if review_filter and not _passes_review(path, files, only_clipped, only_warnings):
					continue
				shown.append(path)
			var empty_layer := files.is_empty()
			var file_filter := only_favorites or review_filter
			if shown.is_empty() and (file_filter or not (empty_layer and layer_hit)):
				continue
			if only_missing and not missing.has(layer) and shown.is_empty():
				continue
			if definition_item == null:
				definition_item = _add_definition(root, definition, missing)
			var layer_item := _add_layer(definition_item, definition, layer, files.size())
			if definition == keep_definition and layer == keep_layer and keep.is_empty():
				select_item = layer_item
			for path in shown:
				var file_item := _add_file(layer_item, definition, layer, path, files)
				_files_shown.append(path)
				if path == keep:
					select_item = file_item
				elif keep_many.has(path):
					also_select.append(file_item)
	for item in also_select:
		item.select(COL_NAME)
	if select_item != null:
		select_item.select(COL_NAME)
		_tree.scroll_to_item(select_item)
	var count := definitions.size()
	_summary.text = "%s · %s" % ["1 ficha" if count == 1 else "%d fichas" % count, "1 archivo" if total_files == 1 else "%d archivos" % total_files]
	if count == 0:
		var empty := _tree.create_item(root)
		empty.set_text(COL_NAME, "Todavía no hay fichas en assets/sound. Creá la primera en «Ajustar» → «Crear ficha con una grabación…».")
		empty.set_custom_color(COL_NAME, DevTheme.TEXT_DIM)
		empty.set_selectable(COL_NAME, false)
	elif _definitions_shown.is_empty():
		var none := _tree.create_item(root)
		none.set_text(COL_NAME, "Nada coincide con la búsqueda o los filtros." + (" (Todavía se están revisando archivos.)" if analysis.is_busy() and review_filter else ""))
		none.set_custom_color(COL_NAME, DevTheme.TEXT_DIM)
		none.set_selectable(COL_NAME, false)
	if visible or not threaded:
		analysis.request(to_measure)
	_refresh_analysis_chip()
	_after_selection()


func _add_definition(root: TreeItem, definition: SoundEventDefinition, missing: Array[int]) -> TreeItem:
	var item := _tree.create_item(root)
	item.set_text(COL_NAME, _name(definition))
	item.set_tooltip_text(COL_NAME, "Ficha %s (carpeta %s)" % [_name(definition), definition.folder.trim_prefix(tuning.writer.root + "/")])
	item.set_custom_color(COL_NAME, DevTheme.ACCENT)
	var group := SoundLabTuning.category_title(definition.category)
	item.set_text(COL_FORMAT, group)
	item.set_custom_color(COL_FORMAT, DevTheme.TEXT_DIM)
	if missing.is_empty():
		item.set_text(COL_ORIGIN, "todas las capas con grabación")
		item.set_custom_color(COL_ORIGIN, DevTheme.TEXT_DIM)
	else:
		var names := PackedStringArray()
		for layer in missing:
			names.append(SoundEventDefinition.LAYER_TEXT[layer])
		item.set_text(COL_ORIGIN, "sin grabación: " + ", ".join(names))
		item.set_custom_color(COL_ORIGIN, DevTheme.DANGER)
	item.set_metadata(0, {"kind": "definition", "definition": definition, "layer": SoundEventDefinition.LAYER_MAIN})
	_definitions_shown.append(definition)
	return item


func _add_layer(parent: TreeItem, definition: SoundEventDefinition, layer: int, count: int) -> TreeItem:
	var item := parent.create_child()
	item.set_text(COL_NAME, "%s  (%s)" % [SoundLabTuning.layer_title(layer), SoundLibraryWriter.layer_dir(definition, layer).get_file()])
	item.set_tooltip_text(COL_NAME, str(SoundLabTuning.LAYER_HELP.get(layer, "")) + "\nSoltá archivos acá para agregarlos a esta capa. Elegir la capa elige todos sus archivos para «Aplicar a los elegidos…».")
	item.set_text(COL_FORMAT, "vacía" if count == 0 else ("1 archivo" if count == 1 else "%d archivos" % count))
	item.set_custom_color(COL_FORMAT, DevTheme.DANGER if count == 0 else DevTheme.TEXT_DIM)
	if count == 0:
		item.set_text(COL_ORIGIN, "soltá un archivo acá o «Agregar archivo…»")
		item.set_custom_color(COL_ORIGIN, DevTheme.TEXT_DIM)
	item.set_metadata(0, {"kind": "layer", "definition": definition, "layer": layer})
	return item


func _add_file(parent: TreeItem, definition: SoundEventDefinition, layer: int, path: String, layer_files: PackedStringArray) -> TreeItem:
	var item := parent.create_child()
	item.set_text(COL_NAME, path.get_file())
	var note := tuning.note_of(definition, path)
	var note_text := str(note["text"])
	item.set_tooltip_text(COL_NAME, "%s%s\nDoble clic: abrir en el Editor · Espacio: oír · clic en la estrella: favorito" % [path, ("\nNota: " + note_text) if not note_text.is_empty() else ""])
	if not note_text.is_empty():
		item.set_text(COL_NAME, "%s  — %s" % [path.get_file(), note_text])
	item.add_button(COL_NAME, SoundUi.star_texture(bool(note["star"])), STAR_BUTTON, false,
		"Favorito: clic para quitar la estrella" if bool(note["star"]) else "Clic para marcar como favorito")
	var size := _file_size(path)
	# JUG-213: la duración sale de la cabecera del archivo (no hace falta decodificarlo).
	var seconds := SoundFileAnalysis.header_duration(path)
	if seconds >= 0.0:
		item.set_text(COL_FORMAT, "%s · %s · %s" % [path.get_extension().to_upper(), SoundFileAnalysis.duration_text(seconds), _size_text(size)])
		item.set_tooltip_text(COL_FORMAT, "Dura %s · pesa %s" % [SoundFileAnalysis.duration_text(seconds), _size_text(size)])
	else:
		item.set_text(COL_FORMAT, "%s · %s" % [path.get_extension().to_upper(), _size_text(size)])
		item.set_tooltip_text(COL_FORMAT, "No se pudo leer cuánto dura de la cabecera del archivo.")
	item.set_custom_color(COL_FORMAT, DevTheme.TEXT_DIM)
	var origin := tuning.origin_of(definition, path)
	var source := str(origin.get("fuente", "")).strip_edges()
	item.set_text(COL_ORIGIN, "%s · %s" % [source if not source.is_empty() else "sin anotar", origin.get("licencia", "desconocido")])
	item.set_tooltip_text(COL_ORIGIN, "Fuente: %s\nAutor: %s\nLicencia: %s" % [source if not source.is_empty() else "sin anotar", origin.get("autor", ""), origin.get("licencia", "")])
	item.set_custom_color(COL_ORIGIN, DevTheme.TEXT_DIM)
	item.set_metadata(0, {"kind": "file", "definition": definition, "layer": layer, "path": path, "star": bool(note["star"]), "note": note_text, "layer_files": layer_files})
	_fill_review(item)
	return item


## Columnas «Volumen» y «Revisión» de un archivo con lo que se sabe hasta ahora.
func _fill_review(item: TreeItem) -> void:
	var meta := _meta(item)
	var path := str(meta.get("path", ""))
	var known := analysis.result(path)
	if known.is_empty():
		item.set_text(COL_LOUDNESS, "…")
		item.set_text(COL_REVIEW, "revisando…")
		item.set_custom_color(COL_LOUDNESS, DevTheme.TEXT_DIM)
		item.set_custom_color(COL_REVIEW, DevTheme.TEXT_DIM)
		item.set_tooltip_text(COL_REVIEW, "Se está revisando en otro hilo (pico, volumen y avisos).")
		return
	var difference := file_difference_db(path, meta.get("layer_files", PackedStringArray()))
	if is_nan(difference):
		item.set_text(COL_LOUDNESS, "—")
		item.set_custom_color(COL_LOUDNESS, DevTheme.TEXT_DIM)
		item.set_tooltip_text(COL_LOUDNESS, "Es el único archivo de su capa (o el resto falta medir): no hay con qué comparar.")
	else:
		var far := absf(difference) > SoundFileAnalysis.LOUDNESS_WARN_DB
		item.set_text(COL_LOUDNESS, SoundFileAnalysis.db_text(difference))
		item.set_custom_color(COL_LOUDNESS, DevTheme.DANGER if far else DevTheme.TEXT_DIM)
		item.set_tooltip_text(COL_LOUDNESS, "%s %s que la mediana de su capa.%s" % [SoundFileAnalysis.db_text(difference), "más fuerte" if difference > 0.0 else "más bajo",
			" Se aparta más de 3 dB: «Igualar al resto de la capa» lo corrige." if far else ""])
	var lines := review_lines(path, meta.get("layer_files", PackedStringArray()))
	var clipped := int(known.get("clipped", 0)) > 0
	var serious := SoundFileAnalysis.serious_count(known.get("warnings", []))
	var worst := SoundFileAnalysis.worst_severity(known.get("warnings", []))
	var parts := PackedStringArray()
	if bool(known.get("unreadable", false)):
		parts.append("no se pudo leer")
	if clipped:
		parts.append("satura")
	if serious > 0:
		parts.append("1 aviso" if serious == 1 else "%d avisos" % serious)
	elif not bool(known.get("quality", false)) and not clipped:
		parts.append("sin saturar")
	if parts.is_empty():
		parts.append("bien")
	item.set_text(COL_REVIEW, " · ".join(parts))
	item.set_custom_color(COL_REVIEW, DevTheme.DANGER if clipped or worst >= 2 else (DevTheme.ACCENT if serious > 0 else DevTheme.TEXT_DIM))
	item.set_tooltip_text(COL_REVIEW, "\n".join(lines) if not lines.is_empty() else "No se encontró nada raro.")


## Este archivo menos la mediana de los otros archivos de su capa (NAN si no se puede comparar todavía).
func file_difference_db(path: String, layer_files: PackedStringArray) -> float:
	var known := analysis.result(path)
	if known.is_empty() or bool(known.get("unreadable", false)):
		return NAN
	var median := analysis.layer_median(layer_files, path)
	return NAN if is_nan(median) else float(known["loudness_db"]) - median


## Lo que la revisión encontró en un archivo, en palabras (una línea por cosa).
func review_lines(path: String, layer_files: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var out := PackedStringArray()
	var known := analysis.result(path)
	if known.is_empty():
		return out
	var clipped := int(known.get("clipped", 0))
	if clipped > 0:
		out.append("Satura: %d muestras en el máximo (suena áspero). Bajá la ganancia o normalizá a -1 dB." % clipped)
	for warning: Variant in known.get("warnings", []):
		var one := warning as Dictionary
		var at := float(one.get("at_s", -1.0))
		out.append("%s%s: %s" % [SoundReviewPanel.SEVERITY_NAMES[clampi(int(one.get("severity", 0)), 0, 2)],
			(" en " + SoundEditorSession.seconds_text(at)) if at >= 0.0 else "", str(one.get("text", ""))])
	var difference := file_difference_db(path, layer_files)
	if not is_nan(difference) and absf(difference) > SoundFileAnalysis.LOUDNESS_WARN_DB:
		out.append("Volumen: %s respecto del resto de su capa." % SoundFileAnalysis.db_text(difference))
	if not bool(known.get("quality", false)):
		out.append("(Los avisos de calidad todavía no están instalados en el juego: solo se mira si satura.)")
	return out


## Si un archivo pasa los filtros «Saturados» y «Con avisos».
func _passes_review(path: String, layer_files: PackedStringArray, only_clipped: bool, only_warnings: bool) -> bool:
	var known := analysis.result(path)
	if known.is_empty():
		return false
	if only_clipped and int(known.get("clipped", 0)) <= 0:
		return false
	if only_warnings:
		var difference := file_difference_db(path, layer_files)
		var loud_far := not is_nan(difference) and absf(difference) > SoundFileAnalysis.LOUDNESS_WARN_DB
		if SoundFileAnalysis.serious_count(known.get("warnings", [])) == 0 and not loud_far and int(known.get("clipped", 0)) <= 0:
			return false
	return true


func _on_analysis_updated() -> void:
	if _tree == null:
		return
	# Se pone al día cada fila sin rehacer el árbol (no se pierde lo elegido ni el desplazamiento).
	_walk(_tree.get_root(), func(item: TreeItem) -> void:
		if str(_meta(item).get("kind", "")) == "file":
			_fill_review(item))
	_refresh_analysis_chip()
	if (_clipped_check.button_pressed or _warnings_check.button_pressed) and _filter_refresh_wait < 0.0:
		_filter_refresh_wait = 0.0 if not analysis.is_busy() else FILTER_REFRESH_S


func _refresh_analysis_chip() -> void:
	if _analysis_chip == null:
		return
	var left := analysis.pending_count()
	_analysis_chip.text = "revisando: faltan %d" % left if left > 0 else "todo revisado"
	DevTheme.chip(_analysis_chip, DevTheme.ACCENT if left > 0 else DevTheme.TEXT_DIM)


## Archivos que se ven ahora en la lista (en orden).
func visible_files() -> PackedStringArray:
	return _files_shown


## Fichas que se ven ahora en la lista.
func visible_definitions() -> Array[SoundEventDefinition]:
	return _definitions_shown


func set_search(text: String) -> void:
	_search.text = text
	refresh()


## Filtro de capa (0 = todas).
func set_layer_filter(layer: int) -> void:
	var at := _layer_filter_ids.find(layer)
	_layer_filter.select(maxi(at, 0))
	refresh()


func set_missing_only(on: bool) -> void:
	_missing_check.button_pressed = on
	refresh()


## JUG-207: filtros de revisión y favoritos.
func set_clipped_only(on: bool) -> void:
	_clipped_check.set_pressed_no_signal(on)
	refresh()


func set_warnings_only(on: bool) -> void:
	_warnings_check.set_pressed_no_signal(on)
	refresh()


func set_favorites_only(on: bool) -> void:
	_favorites_check.set_pressed_no_signal(on)
	refresh()


func set_hover_listen(on: bool) -> void:
	hover_listen = on
	_hover_check.set_pressed_no_signal(on)
	if not on and _playing_path != "" and _hover_played:
		stop()


## Elige SOLO la fila del archivo `path` (si se ve).
func select_path(path: String) -> bool:
	var item := item_for_path(path)
	if item == null:
		return false
	_tree.deselect_all()
	item.select(COL_NAME)
	_tree.scroll_to_item(item)
	_after_selection()
	return true


## JUG-207: elige varias filas de archivos (las que se vean). Devuelve cuántas.
func select_paths(paths: PackedStringArray) -> int:
	_tree.deselect_all()
	var count := 0
	for path in paths:
		var item := item_for_path(path)
		if item != null:
			item.select(COL_NAME)
			count += 1
	_after_selection()
	return count


func item_for_path(path: String) -> TreeItem:
	return _find(_tree.get_root(), func(meta: Dictionary) -> bool: return str(meta.get("path", "")) == path)


## La fila de la capa `layer` de `definition` (si se ve).
func item_for_layer(definition: SoundEventDefinition, layer: int) -> TreeItem:
	return _find(_tree.get_root(), func(meta: Dictionary) -> bool:
		return str(meta.get("kind", "")) == "layer" and meta.get("definition") == definition and int(meta.get("layer", 0)) == layer)


## La fila con el foco (la última elegida), si está elegida; si no, la primera elegida.
func _focus_item() -> TreeItem:
	if _tree == null:
		return null
	var focused := _tree.get_selected()
	if focused != null and focused.is_selected(COL_NAME):
		return focused
	return _tree.get_next_selected(null)


func selected_path() -> String:
	return str(_meta(_focus_item()).get("path", ""))


func selected_definition() -> SoundEventDefinition:
	return _meta(_focus_item()).get("definition") as SoundEventDefinition


func selected_layer() -> int:
	return int(_meta(_focus_item()).get("layer", 0))


## JUG-207: todos los archivos elegidos (una capa o una ficha elegida cuenta todos sus archivos visibles).
func selected_paths() -> PackedStringArray:
	var out := PackedStringArray()
	if _tree == null or _tree.get_root() == null:
		return out
	var item := _tree.get_next_selected(null)
	while item != null:
		var kind := str(_meta(item).get("kind", ""))
		if kind == "file":
			if not out.has(str(_meta(item)["path"])):
				out.append(str(_meta(item)["path"]))
		else:
			_walk(item, func(child: TreeItem) -> void:
				var meta := _meta(child)
				if str(meta.get("kind", "")) == "file" and not out.has(str(meta["path"])):
					out.append(str(meta["path"])))
		item = _tree.get_next_selected(item)
	return out


func tree() -> Tree:
	return _tree


## Destino propuesto para archivos soltados en `screen_pos` (coordenadas de la ventana): la ficha y la capa
## de la fila bajo el puntero, o las de la fila elegida. {} si no hay ninguna.
func drop_target_at(screen_pos: Vector2) -> Dictionary:
	var item: TreeItem = null
	if visible and _tree.get_global_rect().has_point(screen_pos):
		item = _tree.get_item_at_position(screen_pos - _tree.get_global_rect().position)
	if item == null:
		item = _focus_item()
	var meta := _meta(item)
	if meta.get("definition") == null:
		return {}
	return {"definition": meta["definition"], "layer": int(meta.get("layer", SoundEventDefinition.LAYER_MAIN))}


# --- Oír y abrir ----------------------------------------------------------------------------------------

## Escucha un archivo tal cual. Otra vez el mismo (sin `from_hover`): para.
func preview(path: String, from_hover: bool = false) -> void:
	if not from_hover and _playing_path == path and _player.playing:
		stop()
		return
	var stream := tuning.load_file(path)
	if stream == null:
		stream = SoundLibraryWriter.load_stream(path)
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


func toggle_play_selected() -> void:
	var path := selected_path()
	if path.is_empty():
		show_message("Elegí un archivo de la lista (no una ficha ni una capa).", false)
		return
	preview(path)


## Doble clic o Intro: abre el archivo elegido en el Editor.
func open_selected() -> void:
	var meta := _meta(_focus_item())
	if str(meta.get("kind", "")) != "file":
		var item := _focus_item()
		if item != null:
			item.collapsed = not item.collapsed
		return
	stop()
	edit_requested.emit(meta["definition"], int(meta["layer"]), str(meta["path"]))


## El puntero quedó sobre `item` (null: salió de la lista). Si es otro, corta lo que sonaba por pasar el
## mouse y empieza a contar de nuevo.
func hover_item(item: TreeItem) -> void:
	if item == _hover_item:
		return
	if _hover_played and _playing_path != "":
		stop()
	_hover_item = item
	_hover_time = 0.0
	_hover_played = false


func show_message(text: String, ok: bool = true) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", DevTheme.ACCENT if ok else DevTheme.DANGER)


func message_text() -> String:
	return _message.text


## Atajos de la página (los llama la interfaz del laboratorio con esta página abierta).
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
			open_selected()
		KEY_DELETE:
			delete_selected()
		_:
			return false
	return true


## JUG-252: «Borrar» los archivos elegidos (una capa o una ficha elegida cuenta todos sus archivos): van a la
## Papelera en un paso, sin preguntar; el aviso del laboratorio trae «Deshacer» (o Ctrl+Z). La única grabación
## principal de cada ficha se deja (sin ella la ficha no suena). Devuelve cuántos se borraron.
func delete_selected() -> int:
	var paths := selected_paths()
	if paths.is_empty() or _job >= 0:
		show_message("Elegí primero uno o más archivos de la lista." if paths.is_empty() else "Esperá a que termine el trabajo en curso.", false)
		return 0
	stop()
	var result := tuning.remove_files(paths)
	var removed: Array = result["removed"]
	var errors: PackedStringArray = result["errors"]
	refresh()
	library_changed.emit()
	if removed.is_empty():
		show_message("No se borró nada: %s" % (errors[0] if not errors.is_empty() else "no había archivos."), false)
		return 0
	var text := "%s fue a la Papelera" % str(removed[0][1]).get_file() if removed.size() == 1 else "%d archivos fueron a la Papelera" % removed.size()
	var kept := "" if errors.is_empty() else " (%d no: %s)" % [errors.size(), errors[0]]
	show_message(text + "." + kept, errors.is_empty())
	if toast != null:
		toast.push("Borrado: %s%s." % [text, kept], func() -> String:
			var back := tuning.undo_removed(removed)
			refresh()
			library_changed.emit()
			if back == 0:
				return ""
			select_paths(_paths_of(removed))
			return "%d archivo%s volvi%s a su capa" % [back, "" if back == 1 else "s", "ó" if back == 1 else "eron"])
	return removed.size()


static func _paths_of(removed: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for item: Variant in removed:
		out.append(str(item[1]))
	return out


func _ask_add() -> void:
	if selected_definition() == null:
		show_message("Elegí primero una ficha o una capa de la lista.", false)
		return
	if not _last_dir.is_empty():
		_file_dialog.current_dir = _last_dir
	_file_dialog.popup_centered_ratio(0.6)


# --- Estrella y nota (JUG-207) --------------------------------------------------------------------------

## Marca o desmarca la estrella de un archivo. Devuelve si quedó con estrella.
func toggle_star(path: String) -> bool:
	var definition := tuning.definition_of_path(path)
	if definition == null:
		return false
	var note := tuning.note_of(definition, path)
	var star := not bool(note["star"])
	if not tuning.set_note(definition, path, star, str(note["text"])):
		show_message(tuning.writer.last_error, false)
		return bool(note["star"])
	var item := item_for_path(path)
	if item != null:
		item.set_button(COL_NAME, 0, SoundUi.star_texture(star))
		item.set_button_tooltip_text(COL_NAME, 0, "Favorito: clic para quitar la estrella" if star else "Clic para marcar como favorito")
		var meta := _meta(item)
		meta["star"] = star
		item.set_metadata(0, meta)
	show_message("%s %s." % [path.get_file(), "marcado como favorito" if star else "ya no es favorito"])
	if _favorites_check.button_pressed:
		refresh()
	_refresh_note_row()
	return star


## Guarda la nota del archivo elegido.
func set_note(path: String, text: String) -> bool:
	var definition := tuning.definition_of_path(path)
	if definition == null:
		return false
	var note := tuning.note_of(definition, path)
	if not tuning.set_note(definition, path, bool(note["star"]), text):
		show_message(tuning.writer.last_error, false)
		return false
	var item := item_for_path(path)
	if item != null:
		item.set_text(COL_NAME, path.get_file() if text.strip_edges().is_empty() else "%s  — %s" % [path.get_file(), text.strip_edges()])
		var meta := _meta(item)
		meta["note"] = text.strip_edges()
		item.set_metadata(0, meta)
	show_message("Nota guardada para %s." % path.get_file() if not text.strip_edges().is_empty() else "Nota borrada de %s." % path.get_file())
	return true


func _on_tree_button(item: TreeItem, _column: int, id: int, mouse_button: int) -> void:
	if id == STAR_BUTTON and mouse_button == MOUSE_BUTTON_LEFT:
		toggle_star(str(_meta(item).get("path", "")))


func _refresh_note_row() -> void:
	if _note_edit == null:
		return
	var many := selected_paths()
	var path := selected_path()
	_note_path = path if many.size() <= 1 else ""
	var meta := _meta(item_for_path(_note_path)) if not _note_path.is_empty() else {}
	var has := not meta.is_empty()
	_star_button.disabled = not has
	_note_edit.editable = has
	_star_button.set_pressed_no_signal(has and bool(meta.get("star", false)))
	_star_button.icon = SoundUi.star_texture(_star_button.button_pressed)
	if not _note_edit.has_focus():
		_note_edit.text = str(meta.get("note", "")) if has else ""
	_note_label.text = "Archivo elegido: %s" % _note_path.get_file() if has else ("%d archivos elegidos" % many.size() if many.size() > 1 else "Elegí un archivo")


# --- Aplicar a varios, igualar y versiones (JUG-207) ----------------------------------------------------

## «Aplicar a los elegidos…»: abre el diálogo para los archivos elegidos.
func ask_batch() -> void:
	var paths := selected_paths()
	if paths.is_empty():
		show_message("Elegí uno o más archivos (Ctrl+clic), o una capa entera.", false)
		return
	_batch_dialog.ask(paths.size(), _definitions_of(paths).size())


## Hace lo elegido en el diálogo (o `ops`) a `paths` (por defecto, los elegidos). Devuelve si empezó.
func apply_batch(paths: PackedStringArray = PackedStringArray(), ops: Dictionary = {}) -> bool:
	var targets := paths if not paths.is_empty() else selected_paths()
	var chosen := ops if not ops.is_empty() else _batch_dialog.operations()
	var what := SoundBatchDialog.describe(chosen)
	if targets.is_empty() or what.is_empty():
		show_message("No hay archivos elegidos o no se eligió qué hacerles.", false)
		return false
	var eq: Dictionary = chosen.get("eq", {})
	var eq_script: Script = null
	if not eq.is_empty():
		eq_script = SoundDspBridge.resolve(&"equalize")
		if eq_script == null:
			show_message(SoundDspBridge.missing_text(&"equalize"), false)
			return false
	return _run_batch("aplicar a varios (%s)" % what, targets, chosen, eq_script, {})


## «Igualar al resto de la capa»: cada archivo elegido sube o baja a la mediana de los otros de su capa.
func match_selected_to_layer() -> bool:
	var gains := {}
	var skipped := 0
	for path in selected_paths():
		var item := item_for_path(path)
		var files: PackedStringArray = _meta(item).get("layer_files", PackedStringArray()) if item != null else PackedStringArray()
		var difference := file_difference_db(path, files)
		if is_nan(difference):
			skipped += 1
		elif absf(difference) >= 0.1:
			gains[path] = -difference
	if gains.is_empty():
		show_message("No hay nada para igualar: %s" % ("todavía se están midiendo, o son los únicos de su capa." if skipped > 0 else "ya están igual que el resto de su capa."), false)
		return false
	var paths := PackedStringArray(gains.keys())
	return _run_batch("igualar al resto de la capa", paths, {}, null, gains)


## «Deshacer lo último»: deshace el último «Aplicar a los elegidos» o «Igualar» en todas sus fichas. JUG-213:
## otra vez deshace el anterior, y así (hasta MAX_BATCHES lotes de esta sesión).
func undo_last_batch() -> String:
	if _batches.is_empty():
		show_message("No hay nada para deshacer acá (lo de antes se deshace en Ajustar o en la Papelera).", false)
		return ""
	var batch: Dictionary = _batches.pop_back()
	var note := str(batch["note"])
	var undone := 0
	for folder: String in batch["folders"]:
		if tuning.writer.undo_text(folder).begins_with(note):
			if not tuning.undo_files_in(folder).is_empty():
				undone += 1
	refresh()
	library_changed.emit()
	var left := "" if _batches.is_empty() else " Queda%s %d para deshacer." % ["" if _batches.size() == 1 else "n", _batches.size()]
	var text := ("Deshecho: %s (%s).%s" % [note, "1 ficha" if undone == 1 else "%d fichas" % undone, left]) if undone > 0 		else "No se pudo deshacer «%s»: hubo otros cambios en esas fichas después (deshacelos en Ajustar).%s" % [note, left]
	show_message(text, undone > 0)
	_refresh_buttons()
	return text


## JUG-213: los lotes que se pueden deshacer, del más viejo al más nuevo: [{note, folders, count, time}].
func batch_history() -> Array[Dictionary]:
	return _batches


## «Versiones anteriores…» del archivo elegido.
func ask_history() -> void:
	var path := selected_path()
	var definition := selected_definition()
	if path.is_empty() or definition == null:
		show_message("Elegí un archivo para ver sus versiones anteriores.", false)
		return
	_history_path = path
	_refresh_history()
	_history_dialog.title = "Versiones anteriores de %s" % path.get_file()
	_history_dialog.popup_centered()


## «Volver a esta versión» desde el diálogo (también lo llaman las pruebas). Devuelve la ruta nueva.
func revert_to_version(version_path: String) -> String:
	var definition := tuning.definition_of_path(_history_path)
	if definition == null:
		return ""
	stop()
	var result := tuning.revert_to_version(definition, SoundLabTuning.layer_of_path(_history_path), _history_path, version_path)
	if result.is_empty():
		show_message(tuning.writer.last_error, false)
		return ""
	var old := _history_path
	_history_path = result
	refresh()
	select_path(result)
	_refresh_history()
	library_changed.emit()
	show_message("Volviste a la versión %s: ahora es %s; la de antes (%s) quedó en la papelera." % [version_path.get_file(), result.get_file(), old.get_file()])
	return result


func history_dialog() -> AcceptDialog:
	return _history_dialog


func history_panel() -> SoundFilePanel:
	return _history_panel


func batch_dialog() -> SoundBatchDialog:
	return _batch_dialog


## Espera a que terminen las revisiones y el trabajo de varios archivos (pruebas y capturas).
func wait() -> void:
	analysis.wait()
	if _job >= 0:
		_finish_job()
	if _filter_refresh_wait >= 0.0:
		refresh()


func is_busy() -> bool:
	return _job >= 0


func _refresh_history() -> void:
	var definition := tuning.definition_of_path(_history_path)
	if definition == null:
		_history_panel.set_file(false, false, "", [], "El archivo ya no está.")
		return
	var note := tuning.note_of(definition, _history_path)
	_history_panel.set_file(true, bool(note["star"]), str(note["text"]), tuning.file_history(definition, _history_path))


func _run_batch(note: String, paths: PackedStringArray, ops: Dictionary, eq_script: Script, gains: Dictionary) -> bool:
	if _job >= 0:
		show_message("Esperá: todavía se está haciendo lo anterior.", false)
		return false
	stop()
	var work := func() -> Variant: return process_files(paths, ops, eq_script, gains)
	var done := func(result: Variant) -> void: _finish_batch(note, result as Array)
	show_message("Cambiando %d archivos…" % paths.size())
	if not threaded:
		done.call(work.call())
		return true
	_job_result = null
	_job_done = done
	_job = WorkerThreadPool.add_task(func() -> void: _job_result = work.call(), false, "Aplicar a varios")
	_refresh_buttons()
	return true


func _poll_job() -> void:
	if _job < 0 or not WorkerThreadPool.is_task_completed(_job):
		return
	_finish_job()


func _finish_job() -> void:
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	var done := _job_done
	var result: Variant = _job_result
	_job_done = Callable()
	_job_result = null
	done.call(result)


func _finish_batch(note: String, results: Array) -> void:
	var by_definition := {}
	var failed := 0
	for entry: Variant in results:
		var path := str(entry[0])
		var wav := entry[1] as AudioStreamWAV
		var definition := tuning.definition_of_path(path)
		if wav == null or definition == null:
			failed += 1
			continue
		if not by_definition.has(definition):
			by_definition[definition] = []
		(by_definition[definition] as Array).append([path, wav])
	var made := PackedStringArray()
	var folders: Array[String] = []
	var problems := PackedStringArray()
	for definition: SoundEventDefinition in by_definition:
		var paths := tuning.replace_many(definition, by_definition[definition], note)
		for path in paths:
			if not path.is_empty():
				made.append(path)
		if paths.size() > 0 and not paths[0].is_empty() or made.size() > 0:
			folders.append(definition.folder)
		if not tuning.writer.last_error.is_empty():
			problems.append(tuning.writer.last_error)
	if not made.is_empty():
		_batches.append({"note": note, "folders": folders, "count": made.size(), "time": Time.get_time_string_from_system()})
		while _batches.size() > MAX_BATCHES:
			_batches.pop_front()
	refresh()
	select_paths(made)
	library_changed.emit()
	var text := "%s: %s cambiados (los originales quedaron en la papelera). «Deshacer lo último» los devuelve." % [note.substr(0, 1).to_upper() + note.substr(1),
		"1 archivo" if made.size() == 1 else "%d archivos" % made.size()]
	if failed > 0 or not problems.is_empty():
		text += " No se pudo con %d: %s" % [failed + problems.size(), " ".join(problems)]
	show_message(text, failed == 0 and problems.is_empty() and not made.is_empty())
	_refresh_buttons()


## Lee y cambia cada archivo (se puede llamar desde otro hilo): ecualizar, quitar silencio, mono, fundido,
## igualar volumen (a la mediana de todos, después de lo anterior) y la ganancia de `gains` (ruta → dB).
## Si un pico pasa del techo, lo suaviza. Devuelve [[ruta, AudioStreamWAV o null], …].
static func process_files(paths: PackedStringArray, ops: Dictionary, eq_script: Script, gains: Dictionary) -> Array:
	var clips: Array = []
	for path in paths:
		var clip := SoundWavTools.read_clip(path)
		if clip != null and not clip.is_empty():
			var eq: Dictionary = ops.get("eq", {})
			if not eq.is_empty() and eq_script != null:
				clip = SoundDspBridge.equalize(eq_script, clip, float(eq["low_db"]), float(eq["mid_db"]), float(eq["high_db"]), float(eq["highpass_hz"]), float(eq["lowpass_hz"]))
		if clip != null and not clip.is_empty():
			if bool(ops.get("trim", false)):
				clip = clip.trimmed_silence()
			if bool(ops.get("mono", false)) and clip.is_stereo():
				clip = clip.mono()
			var fade_s := float(ops.get("fade_s", 0.0))
			if fade_s > 0.0:
				var n := clip.frame_count()
				clip = clip.faded(maxi(n - roundi(fade_s * clip.rate), 0), n, false)
		clips.append(clip if clip != null and not clip.is_empty() else null)
	var target := NAN
	if bool(ops.get("loudness", false)):
		var levels: Array[float] = []
		for clip: Variant in clips:
			if clip != null:
				levels.append(SoundVariantMaker.loudness_db(clip))
		target = SoundFileAnalysis.median(levels)
	var out: Array = []
	for i in paths.size():
		var clip: SoundClip = clips[i]
		if clip == null:
			out.append([paths[i], null])
			continue
		var gain := float(gains.get(paths[i], 0.0))
		if not is_nan(target):
			gain += target - SoundVariantMaker.loudness_db(clip)
		if absf(gain) >= 0.01:
			clip = clip.with_gain(gain, 0, clip.frame_count())
		if clip.peak() > SoundVariantMaker.PEAK_CEILING and (absf(gain) >= 0.01 or bool(ops.get("loudness", false))):
			SoundVariantMaker.limit_in_place(clip, SoundVariantMaker.PEAK_CEILING)
		out.append([paths[i], SoundWavTools.clip_to_wav(clip)])
	return out


func _definitions_of(paths: PackedStringArray) -> Array[SoundEventDefinition]:
	var out: Array[SoundEventDefinition] = []
	for path in paths:
		var definition := tuning.definition_of_path(path)
		if definition != null and not out.has(definition):
			out.append(definition)
	return out


# --- Construcción ---------------------------------------------------------------------------------------

func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := EditorIcon.make("folder", 20)
	icon.color = DevTheme.ACCENT
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var title := Label.new()
	title.text = "Biblioteca de sonidos"
	title.theme_type_variation = &"BarTitleLabel"
	row.add_child(title)
	_summary = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_summary.name = "LibrarySummary"
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_summary)
	_analysis_chip = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_analysis_chip.name = "AnalysisChip"
	_analysis_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_analysis_chip.mouse_filter = Control.MOUSE_FILTER_PASS
	_analysis_chip.tooltip_text = "Cada archivo se revisa en otro hilo (si satura, su volumen y los avisos de calidad). Mientras tanto se puede seguir usando la Biblioteca.
Lo revisado queda guardado en cada ficha (_versiones/revision.json): al volver a abrir el laboratorio solo se revisa lo que cambió."
	row.add_child(_analysis_chip)
	return row


func _build_filters() -> Control:
	var row := HBoxContainer.new()
	row.name = "LibraryFilters"
	row.add_theme_constant_override("separation", 10)
	var search_label := Label.new()
	search_label.text = "Buscar"
	row.add_child(search_label)
	_search = LineEdit.new()
	_search.name = "LibrarySearch"
	_search.placeholder_text = "Nombre de ficha, capa o archivo (por ejemplo: fusil, cola, shot_03)"
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: refresh())
	row.add_child(_search)
	var layer_label := Label.new()
	layer_label.text = "Capa"
	row.add_child(layer_label)
	_layer_filter = OptionButton.new()
	_layer_filter.name = "LibraryLayerFilter"
	_layer_filter.tooltip_text = "Mostrar solo una capa de todas las fichas (por ejemplo, todas las colas)."
	_layer_filter.add_item("Todas las capas")
	var layers: Array = SoundEventDefinition.LAYER_FOLDERS.keys()
	layers.sort()
	for layer: int in layers:
		_layer_filter.add_item(SoundLabTuning.layer_title(layer))
		_layer_filter_ids.append(layer)
	_layer_filter.item_selected.connect(func(_index: int) -> void: refresh())
	row.add_child(_layer_filter)
	_hover_check = CheckBox.new()
	_hover_check.name = "LibraryHoverCheck"
	_hover_check.text = "Oír al pasar el mouse"
	_hover_check.button_pressed = hover_listen
	_hover_check.tooltip_text = "Con el puntero quieto %s s sobre un archivo, suena. Se corta al salir o al pasar a otro." % str(HOVER_DELAY_S).replace(".", ",")
	_hover_check.focus_mode = Control.FOCUS_NONE
	_hover_check.toggled.connect(set_hover_listen)
	row.add_child(_hover_check)
	return row


## JUG-207: «Mostrar solo»: capas sin grabación, saturados, con avisos y favoritos.
func _build_filters_2() -> Control:
	var row := HBoxContainer.new()
	row.name = "LibraryFilters2"
	row.add_theme_constant_override("separation", 14)
	var label := DevTheme.dim(Label.new())
	label.text = "Mostrar solo:"
	row.add_child(label)
	_missing_check = CheckBox.new()
	_missing_check.name = "LibraryMissingCheck"
	_missing_check.text = "Fichas con capas sin grabación"
	_missing_check.tooltip_text = "Muestra solo las fichas a las que les falta alguna capa (por ejemplo, sin cola o sin lejana). Las capas vacías salen en rojo."
	_missing_check.focus_mode = Control.FOCUS_NONE
	_missing_check.toggled.connect(func(_on: bool) -> void: refresh())
	row.add_child(_missing_check)
	_clipped_check = SoundUi.check("Saturados", false, "Solo los archivos que llegan al máximo (suenan ásperos al recortarse).")
	_clipped_check.name = "LibraryClippedCheck"
	_clipped_check.toggled.connect(func(_on: bool) -> void: refresh())
	row.add_child(_clipped_check)
	_warnings_check = SoundUi.check("Con avisos de calidad", false, "Solo los archivos con avisos: saturación, avisos de la revisión de calidad o volumen a más de 3 dB del resto de su capa.")
	_warnings_check.name = "LibraryWarningsCheck"
	_warnings_check.toggled.connect(func(_on: bool) -> void: refresh())
	row.add_child(_warnings_check)
	_favorites_check = SoundUi.check("Favoritos", false, "Solo los archivos marcados con estrella.")
	_favorites_check.name = "LibraryFavoritesCheck"
	_favorites_check.toggled.connect(func(_on: bool) -> void: refresh())
	row.add_child(_favorites_check)
	return row


## JUG-207: estrella y nota del archivo elegido.
func _build_note_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "LibraryNoteRow"
	row.add_theme_constant_override("separation", 8)
	_note_label = DevTheme.dim(Label.new())
	_note_label.name = "LibraryNoteLabel"
	_note_label.custom_minimum_size = Vector2(260, 0)
	_note_label.clip_text = true
	_note_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_note_label)
	_star_button = Button.new()
	_star_button.name = "LibraryStar"
	_star_button.text = "Favorito"
	_star_button.toggle_mode = true
	_star_button.focus_mode = Control.FOCUS_NONE
	_star_button.icon = SoundUi.star_texture(false)
	_star_button.tooltip_text = "Marcá con estrella los archivos que más te gustan (también con clic en la estrella de la lista)."
	_star_button.toggled.connect(func(_on: bool) -> void:
		if not _note_path.is_empty():
			toggle_star(_note_path))
	row.add_child(_star_button)
	_note_edit = LineEdit.new()
	_note_edit.name = "LibraryNote"
	_note_edit.placeholder_text = "Nota del archivo elegido (por ejemplo: «el mejor disparo», «suena a lo lejos»). Intro guarda."
	_note_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_edit.clear_button_enabled = true
	_note_edit.text_submitted.connect(func(text: String) -> void:
		if not _note_path.is_empty():
			set_note(_note_path, text))
	_note_edit.focus_exited.connect(func() -> void:
		if not _note_path.is_empty() and _note_edit.text.strip_edges() != str(_meta(item_for_path(_note_path)).get("note", "")):
			set_note(_note_path, _note_edit.text))
	row.add_child(_note_edit)
	return row


func _build_actions() -> Control:
	# JUG-252: los botones pasan a otra línea si no entran (a 1366×768 la página no se sale de la pantalla).
	var row := HFlowContainer.new()
	row.name = "LibraryActions"
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	_play_button = _button("Oír · Espacio", toggle_play_selected, "Escucha el archivo elegido tal cual (otra vez: parar).")
	_play_button.name = "LibraryPlay"
	_play_button.custom_minimum_size = Vector2(130, 0)
	row.add_child(_play_button)
	_open_button = _button("Abrir en el editor", open_selected, "Abre el archivo elegido en la página Editor para cortarlo, cambiarlo y guardarlo (doble clic hace lo mismo).")
	_open_button.name = "LibraryOpen"
	DevTheme.accent_button(_open_button)
	row.add_child(_open_button)
	_add_button = _button("Agregar archivo…", _ask_add, "Elegí WAV, Ogg o MP3 de tu computadora para agregarlos a la capa elegida (Ogg y MP3 pasan a WAV). También podés arrastrarlos desde Windows.")
	_add_button.name = "LibraryAdd"
	row.add_child(_add_button)
	row.add_child(VSeparator.new())
	_batch_button = _button("Aplicar a los elegidos…", ask_batch, "Igualar volumen, quitar silencio, fundido, mono o ecualizar varios archivos de una vez. Los originales van a la papelera; «Deshacer lo último» los devuelve.")
	_batch_button.name = "LibraryBatch"
	row.add_child(_batch_button)
	_match_button = _button("Igualar al resto de la capa", func() -> void: match_selected_to_layer(), "Sube o baja cada archivo elegido al volumen del resto de su capa (la mediana). Los originales van a la papelera.")
	_match_button.name = "LibraryMatch"
	row.add_child(_match_button)
	_delete_button = _button("Borrar · Supr", func() -> void: delete_selected(), "")
	_delete_button.name = "LibraryDelete"
	_delete_button.add_theme_color_override("font_color", DevTheme.DANGER)
	row.add_child(_delete_button)
	_history_button = _button("Versiones anteriores…", ask_history, "Lo que fue a la papelera cada vez que este archivo se guardó o se reemplazó: oírlo y volver a una versión.")
	_history_button.name = "LibraryHistory"
	row.add_child(_history_button)
	_undo_button = _button("Deshacer lo último", func() -> void: undo_last_batch(), "Deshace el último «Aplicar a los elegidos» o «Igualar» (todos los archivos juntos). Otra vez: el anterior.")
	_undo_button.name = "LibraryUndo"
	row.add_child(_undo_button)
	_message = _hint("")
	_message.name = "LibraryMessage"
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_message)
	return row


func _build_file_dialog() -> void:
	_file_dialog = FileDialog.new()
	_file_dialog.name = "LibraryFileDialog"
	_file_dialog.title = "Agregar sonidos a la capa"
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray([SoundEditorPage.AUDIO_FILTER])
	_file_dialog.use_native_dialog = true
	_file_dialog.files_selected.connect(func(paths: PackedStringArray) -> void:
		if paths.is_empty():
			return
		_last_dir = paths[0].get_base_dir()
		import_requested.emit(paths, selected_definition(), selected_layer()))
	add_child(_file_dialog)


func _build_batch_dialogs() -> void:
	_batch_dialog = SoundBatchDialog.new()
	add_child(_batch_dialog)
	_batch_dialog.confirmed.connect(func() -> void: apply_batch())
	_history_dialog = AcceptDialog.new()
	_history_dialog.name = "HistoryDialog"
	_history_dialog.title = "Versiones anteriores"
	_history_dialog.ok_button_text = "Cerrar"
	_history_dialog.theme = DevTheme.shared()
	_history_panel = SoundFilePanel.new()
	_history_panel.custom_minimum_size = Vector2(640, 300)
	_history_panel.note_changed.connect(func(star: bool, text: String) -> void:
		var definition := tuning.definition_of_path(_history_path)
		if definition != null and tuning.set_note(definition, _history_path, star, text):
			refresh())
	_history_panel.listen_requested.connect(func(path: String) -> void: preview(path))
	_history_panel.revert_requested.connect(func(path: String) -> void: revert_to_version(path))
	_history_dialog.add_child(_history_panel)
	_history_dialog.canceled.connect(stop)
	_history_dialog.confirmed.connect(stop)
	add_child(_history_dialog)


# --- Internos -------------------------------------------------------------------------------------------

func _on_tree_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		hover_item(_tree.get_item_at_position(motion.position))


func _after_selection() -> void:
	_refresh_buttons()
	_refresh_note_row()


func _refresh_buttons() -> void:
	if _play_button == null:
		return
	var path := selected_path()
	var many := selected_paths()
	var busy := _job >= 0
	_play_button.disabled = path.is_empty()
	_play_button.text = "Parar · Espacio" if not path.is_empty() and _playing_path == path and _player.playing else "Oír · Espacio"
	_open_button.disabled = path.is_empty()
	_add_button.disabled = selected_definition() == null
	_batch_button.disabled = many.is_empty() or busy
	_batch_button.text = "Aplicar a los elegidos…" if many.size() <= 1 else "Aplicar a los %d elegidos…" % many.size()
	_match_button.disabled = many.is_empty() or busy
	_history_button.disabled = path.is_empty() or many.size() > 1
	_delete_button.disabled = many.is_empty() or busy
	_delete_button.text = "Borrar · Supr" if many.size() <= 1 else "Borrar %d · Supr" % many.size()
	_delete_button.tooltip_text = "Manda los archivos elegidos a la Papelera (no se destruyen). El aviso de abajo trae «Deshacer» (o Ctrl+Z).\nLa única grabación principal de una ficha no se borra: sin ella no suena."
	_undo_button.disabled = _batches.is_empty() or busy
	_undo_button.text = "Deshacer lo último" if _batches.size() <= 1 else "Deshacer lo último (%d)" % _batches.size()
	if _batches.is_empty():
		_undo_button.tooltip_text = "Deshace el último «Aplicar a los elegidos» o «Igualar» (todos los archivos juntos). Otra vez: el anterior."
	else:
		var lines := PackedStringArray(["Deshace, de a uno, del más nuevo al más viejo:"])
		for i in range(_batches.size() - 1, -1, -1):
			var batch := _batches[i]
			lines.append("%s  %s (%d archivos)%s" % [str(batch["time"]).substr(0, 5), str(batch["note"]), int(batch["count"]), "  ← el próximo" if i == _batches.size() - 1 else ""])
		_undo_button.tooltip_text = "
".join(lines)


func _walk(item: TreeItem, visit: Callable) -> void:
	if item == null:
		return
	visit.call(item)
	var child := item.get_first_child()
	while child != null:
		_walk(child, visit)
		child = child.get_next()


func _find(item: TreeItem, test: Callable) -> TreeItem:
	if item == null:
		return null
	if test.call(_meta(item)):
		return item
	var child := item.get_first_child()
	while child != null:
		var found := _find(child, test)
		if found != null:
			return found
		child = child.get_next()
	return null


static func _meta(item: TreeItem) -> Dictionary:
	if item == null:
		return {}
	var meta: Variant = item.get_metadata(0)
	return meta if meta is Dictionary else {}


static func _matches(text: String, fields: Array) -> bool:
	for field: Variant in fields:
		if str(field).to_lower().contains(text):
			return true
	return false


static func _name(definition: SoundEventDefinition) -> String:
	return definition.display_name if not definition.display_name.is_empty() else definition.event_id


static func _size_text(bytes: int) -> String:
	if bytes >= 1024 * 1024:
		return ("%.1f MB" % (bytes / 1048576.0)).replace(".", ",")
	return "%d KB" % maxi(roundi(bytes / 1024.0), 1)


func _button(text: String, action: Callable, tip: String = "") -> Button:
	return SoundUi.button(text, action, tip)


func _hint(text: String) -> Label:
	return SoundUi.hint(text)


## Tamaño del archivo sin leerlo entero.
static func _file_size(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return 0
	var length := file.get_length()
	file.close()
	return length

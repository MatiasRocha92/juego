class_name SoundAnalyzePage
extends PanelContainer

## JUG-251: página «Analizar» del laboratorio de sonido. Se abre una grabación larga (video de combate, wartape),
## SoundRecordingAnalyzer la corta en trozos y propone qué es cada uno (disparo cercano, cola/eco, disparo lejano,
## otro/ruido/voz) con su confianza; el usuario escucha, corrige y guarda los trozos como variantes de la ficha y
## capa que elija (o crea la ficha de una fuente que todavía no tiene). Cada corrección se guarda como ejemplo
## (SoundSegmentClassifier) y «Volver a proponer» usa lo aprendido.
## JUG-252 (diseño de la interfaz): tres pasos guiados (1 Abrir → 2 Revisar y corregir → 3 Guardar) con ayuda corta;
## franja con zoom, desplazamiento, cursor de reproducción y bordes que se arrastran (SoundAnalyzeLane); varios trozos
## elegidos a la vez (Mayús/Ctrl) con acciones sobre todos; confianza como barra de color; panel lateral con el
## trozo elegido; guardar «los elegidos» o «todos los de una clase» en una ficha existente o en una ficha nueva
## creada desde el mismo diálogo (SoundDestinationDialog).

signal library_changed

const KEYS_TEXT: String = "Espacio oír · 1–4 corregir · Intro confirmar · Supr borrar · Mayús/Ctrl+clic varios · rueda zoom"
const KEYS_TIP: String = "Espacio: oír o parar lo elegido (con el cursor sobre la franja)\n1 cercano · 2 cola/eco · 3 lejano · 4 otro: corregir lo elegido (y enseñarle)\nIntro: confirmar la propuesta (también le enseña) y pasar al siguiente\nSupr: sacar de la lista los trozos elegidos (Ctrl+Z los devuelve)\nFlechas: trozo anterior o siguiente · Mayús+flecha: sumar el de al lado · Ctrl+A: elegir todos los que se ven\nFranja: rueda acerca/aleja · Mayús+rueda o arrastrar mueve · arrastrar un borde ajusta el corte · + y − zoom · 0 ver todo\nEsc: salir al menú"
const KIND_COLORS: Array[Color] = [Color("#F2A541"), Color("#5B8FD9"), Color("#6FBF73"), Color("#8A8A8A")]
const FILTER_ALL: int = -1
const TEMP_PIECE: String = "user://analizador_trozo.wav"
const PIECE_FADE_IN_S: float = 0.003
const PIECE_FADE_OUT_S: float = 0.02
## Id de «Los elegidos» en la lista de qué guardar (las clases usan 0–3).
const SAVE_SELECTED: int = 100
## Debajo de esta confianza la propuesta se marca como dudosa.
const DOUBTFUL: float = 0.7
const STEP_TITLES: PackedStringArray = ["Abrir", "Revisar y corregir", "Guardar"]
const STEP_HINTS: PackedStringArray = [
	"Paso 1: tocá «Abrir grabación…» y elegí un video de combate o un wartape (WAV, Ogg o MP3). Después, «Analizar»: lo corta en trozos y propone qué es cada uno.",
	"Paso 2: escuchá cada trozo (Espacio) y corregí lo que esté mal con las teclas 1 a 4; Intro confirma y pasa al siguiente. Arrastrá los bordes en la franja para ajustar un corte. Lo dudoso tiene la barra corta y roja.",
	"Paso 3: elegí qué trozos guardar y tocá «Guardar en una ficha…». Ahí mismo podés crear la ficha de un sonido que todavía falta.",
]
const ABOUT_TIP: String = "Qué hace: corta la grabación en trozos y propone qué es cada uno: disparo cercano (golpe seco con muchos agudos), cola/eco (lo que sigue sonando después, sin golpe propio), disparo lejano (golpe opaco, con subida más suave) u otro (voces, motores, ruido).\nNo adivina el arma ni la distancia exacta: es una ayuda para cortar rápido.\nCada corrección le enseña (se guarda en assets/sound/_analizador/ejemplos.json): «Volver a proponer» usa lo aprendido."

var tuning: SoundLabTuning
## JUG-252: aviso con «Deshacer» del laboratorio (lo pone la interfaz; null en pruebas sueltas).
var toast: SoundUndoToast
var classifier: SoundSegmentClassifier
var clip: SoundClip
var analysis: SoundRecordingAnalyzer.Analysis
var file_path: String = ""
## El trozo principal elegido (el que muestra el panel lateral) y todos los elegidos.
var selected: int = -1

var _chosen: Dictionary = {}
var _file_dialog: FileDialog
var _destination: SoundDestinationDialog
var _file_label: Label
var _sensitivity: HSlider
var _status: Label
var _step_hint: Label
var _step_chips: Array[Label] = []
var _open_button: Button
var _run_button: Button
var _lane: SoundAnalyzeLane
var _overview: SoundAnalyzeLane.Overview
var _zoom_label: Label
var _tree: Tree
var _filter: OptionButton
var _learned: Label
var _side_title: Label
var _side_info: Label
var _side_bar: Control
var _side_proposal: Label
var _play_button: Button
var _kind_buttons: Array[Button] = []
var _confirm_button: Button
var _delete_button: Button
var _start_spin: SpinBox
var _end_spin: SpinBox
var _bounds_box: Control
var _save_kind: OptionButton
var _save_button: Button
var _player: AudioStreamPlayer
var _task: int = -1
var _pending: SoundRecordingAnalyzer.Analysis
var _pending_clip: SoundClip
var _save_indices: Array[int] = []
## JUG-252: el sonido del juego para el que se vino a crear la ficha (desde «Probar» → «Crear su sonido»).
var _target_entry: SoundLabController.Entry
var _play_from: float = -1.0
var _syncing: bool = false
var _tree_dirty: bool = false
var _saved_once: bool = false
var _edge_before := Vector2i(-1, -1)


func build(lab_tuning: SoundLabTuning) -> void:
	tuning = lab_tuning
	name = "AnalyzePage"
	classifier = SoundSegmentClassifier.load_from()
	var style := DevTheme.box(DevTheme.PANEL_ALT, DevTheme.LINE, 0)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", style)
	_player = AudioStreamPlayer.new()
	_player.name = "AnalyzePlayer"
	_player.bus = SoundMixer.bus_for(SoundEventDefinition.Category.UI)
	add_child(_player)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.add_child(_build_header())
	_step_hint = SoundUi.hint("", 13)
	_step_hint.name = "AnalyzeStepHint"
	_step_hint.add_theme_color_override("font_color", DevTheme.TEXT)
	column.add_child(_step_hint)
	column.add_child(_build_open_row())
	_status = SoundUi.hint("")
	_status.name = "AnalyzeStatus"
	column.add_child(_status)
	column.add_child(_build_lane())
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 10)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(split)
	split.add_child(_build_list())
	split.add_child(_build_side())
	column.add_child(_build_save_row())
	_file_dialog = FileDialog.new()
	_file_dialog.name = "AnalyzeFileDialog"
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.wav, *.ogg, *.mp3 ; Audio"])
	_file_dialog.title = "Abrir una grabación larga"
	_file_dialog.file_selected.connect(open_file)
	add_child(_file_dialog)
	_destination = SoundDestinationDialog.new()
	add_child(_destination)
	_destination.setup(tuning)
	_destination.allow_new = true
	_destination.name = "AnalyzeDestination"
	_destination.chosen.connect(_on_destination)
	_destination.create_requested.connect(_on_create_requested)
	_refresh_learned()
	_refresh_side()
	_refresh_steps()


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	var icon := EditorIcon.make("flask", 20)
	icon.color = DevTheme.ACCENT
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(icon)
	var title := SoundUi.title("Analizar una grabación larga")
	header.add_child(title)
	var about := DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	about.text = "¿Qué hace?"
	about.tooltip_text = ABOUT_TIP
	about.mouse_filter = Control.MOUSE_FILTER_PASS
	about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(about)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	for i in STEP_TITLES.size():
		if i > 0:
			var arrow := DevTheme.dim(Label.new())
			arrow.text = "→"
			header.add_child(arrow)
		var chip := DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
		chip.name = "AnalyzeStep%d" % (i + 1)
		chip.add_theme_font_size_override("font_size", 13)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.tooltip_text = STEP_HINTS[i]
		header.add_child(chip)
		_step_chips.append(chip)
	return header


func _build_open_row() -> Control:
	var open_row := HBoxContainer.new()
	open_row.add_theme_constant_override("separation", 8)
	_open_button = SoundUi.button("Abrir grabación…", ask_file, "Elegí el archivo de audio entero (de cualquier carpeta). El original no se toca.")
	_open_button.name = "AnalyzeOpen"
	_open_button.custom_minimum_size = Vector2(170, 0)
	open_row.add_child(_open_button)
	_file_label = SoundUi.hint("Ningún archivo abierto.")
	_file_label.name = "AnalyzeFile"
	_file_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_file_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_file_label.clip_text = true
	_file_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open_row.add_child(_file_label)
	var parts := SoundUi.slider_row("Sensibilidad", -70.0, -15.0, 1.0, SoundRecordingAnalyzer.DEFAULT_SENSITIVITY_DB,
		"Qué tan bajos pueden ser los golpes que busca, en dB debajo del más fuerte del archivo.\nMás a la izquierda: encuentra disparos más lejanos y también más ruido. Si cambiás esto, tocá «Analizar» otra vez.")
	_sensitivity = parts[0]
	_sensitivity.name = "AnalyzeSensitivity"
	var value_label := parts[1] as Label
	var show_value := func(value: float) -> void: value_label.text = "%d dB" % roundi(value)
	_sensitivity.value_changed.connect(show_value)
	show_value.call(_sensitivity.value)
	(parts[2] as Control).custom_minimum_size = Vector2(170, 0)
	(parts[2] as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open_row.add_child(parts[2])
	_run_button = SoundUi.button("Analizar", start_analysis, "Corta la grabación y propone qué es cada trozo (tarda unos segundos con archivos largos)")
	_run_button.name = "AnalyzeRun"
	_run_button.custom_minimum_size = Vector2(130, 0)
	open_row.add_child(_run_button)
	return open_row


func _build_lane() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_lane = SoundAnalyzeLane.new()
	_lane.name = "AnalyzeLane"
	_lane.page = self
	_lane.custom_minimum_size = Vector2(0, 130)
	box.add_child(_lane)
	_overview = SoundAnalyzeLane.Overview.new()
	_overview.name = "AnalyzeOverview"
	_overview.lane = _lane
	_overview.custom_minimum_size = Vector2(0, 14)
	box.add_child(_overview)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	var zoom_out := SoundUi.button("−", func() -> void: _zoom(1.0 / 1.6), "Alejar (tecla −)")
	zoom_out.name = "AnalyzeZoomOut"
	zoom_out.custom_minimum_size = Vector2(32, 0)
	tools.add_child(zoom_out)
	var zoom_in := SoundUi.button("+", func() -> void: _zoom(1.6), "Acercar (tecla +)")
	zoom_in.name = "AnalyzeZoomIn"
	zoom_in.custom_minimum_size = Vector2(32, 0)
	tools.add_child(zoom_in)
	var all := SoundUi.button("Ver todo", show_all, "Muestra la grabación entera (tecla 0)")
	all.name = "AnalyzeShowAll"
	tools.add_child(all)
	_zoom_label = SoundUi.hint("")
	_zoom_label.name = "AnalyzeZoom"
	_zoom_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_zoom_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_zoom_label.custom_minimum_size = Vector2(150, 0)
	tools.add_child(_zoom_label)
	var keys := SoundUi.hint("Rueda: acercar · Mayús+rueda o arrastrar: mover · Clic: elegir · Mayús/Ctrl+clic: varios · Arrastrar un borde: ajustar el corte")
	keys.name = "AnalyzeLaneKeys"
	keys.autowrap_mode = TextServer.AUTOWRAP_OFF
	keys.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	keys.clip_text = true
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	keys.tooltip_text = KEYS_TIP
	keys.mouse_filter = Control.MOUSE_FILTER_PASS
	tools.add_child(keys)
	box.add_child(tools)
	return box


func _build_list() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	filter_row.add_child(SoundUi.label("Mostrar"))
	_filter = OptionButton.new()
	_filter.name = "AnalyzeFilter"
	_filter.focus_mode = Control.FOCUS_NONE
	_filter.fit_to_longest_item = false
	_filter.clip_text = true
	_filter.custom_minimum_size = Vector2(190, 0)
	_filter.add_item("Todo", 0)
	for k in SoundRecordingAnalyzer.KIND_NAMES.size():
		_filter.add_item(_kind_title(k), k + 1)
	_filter.add_item("Solo dudosos (sin revisar, menos de %d %%)" % roundi(DOUBTFUL * 100.0), 10)
	_filter.add_item("Solo sin revisar", 11)
	_filter.item_selected.connect(func(_index: int) -> void: _fill_tree())
	filter_row.add_child(_filter)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.add_child(spacer)
	_learned = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_learned.name = "AnalyzeLearned"
	_learned.mouse_filter = Control.MOUSE_FILTER_PASS
	_learned.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	filter_row.add_child(_learned)
	filter_row.add_child(SoundUi.button("Volver a proponer", repropose, "Propone de nuevo los trozos sin revisar usando lo que aprendió de tus correcciones"))
	filter_row.add_child(SoundUi.button("Olvidar lo aprendido", forget_learned, "Borra los ejemplos guardados (assets/sound/_analizador/ejemplos.json) y vuelve a proponer solo con las reglas"))
	box.add_child(filter_row)
	_tree = Tree.new()
	_tree.name = "AnalyzeTree"
	_tree.columns = 5
	_tree.column_titles_visible = true
	for info: Array in [[0, "#", 0, 46], [1, "Desde", 1, 80], [2, "Largo", 1, 70], [3, "Es", 2, 150], [4, "Confianza", 2, 150]]:
		_tree.set_column_title(info[0], info[1])
		_tree.set_column_expand(info[0], int(info[2]) > 0)
		if int(info[2]) > 0:
			_tree.set_column_expand_ratio(info[0], info[2])
		_tree.set_column_custom_minimum_width(info[0], info[3])
		_tree.set_column_clip_content(info[0], true)
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_MULTI
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.focus_mode = Control.FOCUS_ALL
	_tree.tooltip_text = "Clic: elegir · Mayús+clic: de corrido · Ctrl+clic: sumar o quitar · Doble clic: oír"
	# Los clics los decide la página (filas enteras, Mayús/Ctrl como en la franja); la lista solo muestra.
	_tree.gui_input.connect(_on_tree_input)
	# Elegidos: un velo ámbar suave sin borde por celda (la fila se lee entera y la barra de confianza se sigue viendo).
	var picked_style := DevTheme.box(Color(DevTheme.ACCENT, 0.16), Color(DevTheme.ACCENT, 0.16), 0)
	for style_name: StringName in [&"selected", &"selected_focus", &"hovered_selected", &"hovered_selected_focus"]:
		_tree.add_theme_stylebox_override(style_name, picked_style)
	box.add_child(_tree)
	return box


func _build_side() -> Control:
	var panel := PanelContainer.new()
	panel.name = "AnalyzeSide"
	var style := DevTheme.box(DevTheme.PANEL, DevTheme.LINE, 1, 6)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(300, 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	_side_title = SoundUi.title("Ningún trozo elegido")
	_side_title.name = "AnalyzeSideTitle"
	column.add_child(_side_title)
	_side_info = SoundUi.hint("")
	_side_info.name = "AnalyzeSideInfo"
	column.add_child(_side_info)
	_side_bar = _ConfidenceBar.new()
	_side_bar.name = "AnalyzeConfidence"
	_side_bar.custom_minimum_size = Vector2(0, 10)
	column.add_child(_side_bar)
	_side_proposal = SoundUi.hint("")
	_side_proposal.name = "AnalyzeProposal"
	column.add_child(_side_proposal)
	# JUG-252: oír y borrar juntos, arriba (a 1366×768 todo lo de revisar entra sin desplazar).
	var play_row := HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 6)
	_play_button = SoundUi.button("Oír · Espacio", toggle_play, "Escucha lo elegido (varios trozos: de corrido, del primero al último). Otra vez: parar.")
	_play_button.name = "AnalyzePlay"
	_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_button.clip_text = true
	_play_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	play_row.add_child(_play_button)
	# Sacar de la lista los trozos que no sirven (sin preguntar; «Deshacer» o Ctrl+Z los devuelve).
	_delete_button = SoundUi.button("Borrar · Supr", func() -> void: delete_selected(), "Saca de la lista los trozos elegidos (no sirven o están mal cortados). La grabación no se toca.\nEl aviso de abajo trae «Deshacer» (o Ctrl+Z).")
	_delete_button.name = "AnalyzeDelete"
	_delete_button.add_theme_color_override("font_color", DevTheme.DANGER)
	play_row.add_child(_delete_button)
	column.add_child(play_row)
	var grid := GridContainer.new()
	grid.tooltip_text = "Qué es (teclas 1 a 4): marca lo elegido con esa clase. Cada corrección le enseña al analizador."
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for k in SoundRecordingAnalyzer.KIND_NAMES.size():
		var kind := k
		var button := SoundUi.button("%d  %s" % [k + 1, _kind_title(k)], func() -> void: set_label(kind),
			"Tecla %d: marcar lo elegido como %s" % [k + 1, SoundRecordingAnalyzer.KIND_NAMES[k]])
		button.name = "AnalyzeKind%d" % k
		button.toggle_mode = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_style_kind_button(button, KIND_COLORS[k])
		grid.add_child(button)
		_kind_buttons.append(button)
	column.add_child(grid)
	_confirm_button = SoundUi.button("Confirmar · Intro", confirm_selected, "La propuesta es correcta: queda revisada, le enseña y pasa al siguiente")
	_confirm_button.name = "AnalyzeConfirm"
	column.add_child(_confirm_button)
	var bounds := VBoxContainer.new()
	bounds.add_theme_constant_override("separation", 4)
	_bounds_box = bounds
	bounds.add_child(SoundUi.label("Corte (o arrastrá los bordes en la franja)", "Dónde empieza y termina el trozo, en segundos desde el principio de la grabación.\nSi el borde está pegado al trozo de al lado (golpe y su cola), lo mueve también."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_start_spin = _time_spin("AnalyzeStart", "Dónde empieza")
	_start_spin.value_changed.connect(func(value: float) -> void: _spin_bounds(value, true))
	row.add_child(_start_spin)
	_end_spin = _time_spin("AnalyzeEnd", "Dónde termina")
	_end_spin.value_changed.connect(func(value: float) -> void: _spin_bounds(value, false))
	row.add_child(_end_spin)
	bounds.add_child(row)
	column.add_child(bounds)
	return panel


func _build_save_row() -> Control:
	var panel := PanelContainer.new()
	panel.name = "AnalyzeSaveRow"
	var style := DevTheme.box(DevTheme.PANEL, DevTheme.LINE, 1, 6)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var step := DevTheme.chip(Label.new(), DevTheme.ACCENT)
	step.text = "3"
	step.add_theme_font_size_override("font_size", 13)
	step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(step)
	var label := SoundUi.title("Guardar")
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	_save_kind = OptionButton.new()
	_save_kind.name = "AnalyzeSaveKind"
	_save_kind.focus_mode = Control.FOCUS_NONE
	_save_kind.fit_to_longest_item = false
	_save_kind.custom_minimum_size = Vector2(280, 0)
	_save_kind.clip_text = true
	_save_kind.tooltip_text = "Qué trozos van a la ficha: los que elegiste en la lista o todos los de una clase."
	row.add_child(_save_kind)
	_save_button = SoundUi.button("Guardar en una ficha…", ask_save, "Cada trozo queda como una variante nueva (mono, con fundidos cortos) de la ficha y capa que elijas. Desde el diálogo también podés crear la ficha de un sonido que falta.")
	_save_button.name = "AnalyzeSave"
	_save_button.theme_type_variation = &"HeroButton"
	row.add_child(_save_button)
	var note := SoundUi.hint("Nada se pisa: se agregan como archivos nuevos y se deshacen con «Deshacer» en Ajustar.")
	note.autowrap_mode = TextServer.AUTOWRAP_OFF
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	note.clip_text = true
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(note)
	_refresh_save_options()
	return panel


func refresh() -> void:
	_refresh_learned()
	_refresh_save_options()
	_refresh_steps()


func stop() -> void:
	_player.stop()
	_play_from = -1.0
	_refresh_play_button()


## JUG-252: viene de «Probar» → «Crear su sonido» con una grabación larga: al guardar se propone la ficha nueva de
## `entry`.
func set_target_entry(entry: SoundLabController.Entry) -> void:
	_target_entry = entry
	if entry != null:
		_set_status("Vas a crear el sonido de «%s». Abrí una grabación, revisá los trozos y, al guardar, elegí «En una ficha nueva» (ya va a estar elegido)." % entry.name, true)


func target_entry() -> SoundLabController.Entry:
	return _target_entry


func destination_dialog() -> SoundDestinationDialog:
	return _destination


func ask_file() -> void:
	_file_dialog.popup_centered_ratio(0.6)


## Abre la grabación (en el hilo principal: Ogg y MP3 se decodifican con el reproductor de Godot).
func open_file(path: String) -> bool:
	var opened := SoundWavTools.read_clip(path)
	if opened == null or opened.is_empty():
		_set_status("No se pudo leer %s. Probá con otro archivo WAV, Ogg o MP3." % path.get_file(), false)
		return false
	stop()
	clip = opened
	file_path = path
	analysis = null
	selected = -1
	_chosen.clear()
	_saved_once = false
	_file_label.text = "%s · %s · %d Hz · %s" % [path.get_file(), _time(clip.duration()), clip.rate, "estéreo" if clip.is_stereo() else "mono"]
	_file_label.tooltip_text = path
	_lane.set_clip(clip)
	_fill_tree()
	_refresh_all()
	_set_status("Abierto. Ahora tocá «Analizar».", true)
	return true


## Analiza en otro hilo (la ventana sigue respondiendo).
func start_analysis() -> void:
	if clip == null:
		_set_status("Primero abrí una grabación (paso 1).", false)
		return
	if _task >= 0:
		return
	stop()
	_pending_clip = clip
	var sensitivity := _sensitivity.value
	var learned := classifier
	_pending = null
	_task = WorkerThreadPool.add_task(func() -> void:
		_pending = SoundRecordingAnalyzer.analyze(_pending_clip, sensitivity, learned))
	_run_button.disabled = true
	_set_status("Analizando %s de audio…" % _time(clip.duration()), true)


## Analiza ya, en este hilo (pruebas).
func analyze_now() -> void:
	if clip == null:
		return
	_finish(SoundRecordingAnalyzer.analyze(clip, _sensitivity.value, classifier))


func is_busy() -> bool:
	return _task >= 0


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_run_button.disabled = false
		if _pending_clip == clip:
			_finish(_pending)
		_pending = null
	if _play_from >= 0.0:
		if not _player.playing:
			_play_from = -1.0
			_refresh_play_button()
		_lane.queue_redraw()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _finish(result: SoundRecordingAnalyzer.Analysis) -> void:
	analysis = result
	selected = -1
	_chosen.clear()
	_fill_tree()
	if result == null or result.segments.is_empty():
		_refresh_all()
		_set_status("No encontré nada que sobresalga del ruido. Mové «Sensibilidad» a la izquierda y tocá «Analizar» otra vez.", false)
		return
	var counts := PackedStringArray()
	for k in SoundRecordingAnalyzer.KIND_NAMES.size():
		counts.append("%d %s" % [result.count_of(k), SoundRecordingAnalyzer.KIND_NAMES[k]])
	_set_status("Listo: %d trozos en %s s (%s). Ruido de fondo %d dB. Seguí con el paso 2." % [result.segments.size(),
		_decimal(result.usec / 1000000.0, 1), ", ".join(counts), roundi(result.floor_db)], true, true)
	select_segment(0)
	_refresh_all()


# --- Elegir -------------------------------------------------------------------------------------------

## Elige solo el trozo `index` (lo usan las flechas, la lista y las pruebas).
func select_segment(index: int, sync_tree: bool = true) -> void:
	if analysis == null or index < 0 or index >= analysis.segments.size():
		return
	selected = index
	_chosen = {index: true}
	_after_selection(sync_tree)


## Clic en un trozo: solo, de corrido desde el elegido (Mayús) o sumar/quitar (Ctrl).
func click_segment(index: int, shift: bool, ctrl: bool) -> void:
	if analysis == null or index < 0 or index >= analysis.segments.size():
		return
	if ctrl:
		if _chosen.has(index) and _chosen.size() > 1:
			_chosen.erase(index)
			if selected == index:
				selected = int(selection()[0])
		else:
			_chosen[index] = true
			selected = index
	elif shift and selected >= 0:
		for i in range(mini(selected, index), maxi(selected, index) + 1):
			if _visible_in_list(i):
				_chosen[i] = true
		selected = index
	else:
		select_segment(index)
		return
	_after_selection(true)


## Elige todos los trozos que muestra la lista (con el filtro de «Mostrar»).
func select_all_visible() -> void:
	if analysis == null:
		return
	_chosen.clear()
	for i in analysis.segments.size():
		if _visible_in_list(i):
			_chosen[i] = true
	if _chosen.is_empty():
		return
	if not _chosen.has(selected):
		selected = int(selection()[0])
	_after_selection(true)


## Los elegidos, en orden.
func selection() -> Array[int]:
	var out: Array[int] = []
	for i: int in _chosen:
		out.append(i)
	out.sort()
	return out


func is_selected(index: int) -> bool:
	return _chosen.has(index)


func current() -> SoundRecordingAnalyzer.Segment:
	if analysis == null or selected < 0 or selected >= analysis.segments.size():
		return null
	return analysis.segments[selected]


func _after_selection(sync_tree: bool) -> void:
	stop()
	if sync_tree:
		_sync_tree_selection()
	var segment := current()
	if segment != null:
		_lane.ensure_visible(float(segment.start) / clip.rate, float(segment.end) / clip.rate)
	_refresh_side()
	_refresh_save_options()
	_lane.queue_redraw()
	_overview.queue_redraw()
	_refresh_zoom()


func _on_tree_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or not click.pressed:
		return
	var item := _tree.get_item_at_position(click.position)
	if item == null:
		return
	var index := int(item.get_metadata(0))
	_tree.grab_focus()
	if click.double_click:
		select_segment(index)
		toggle_play()
	else:
		click_segment(index, click.shift_pressed, click.ctrl_pressed)
	_tree.accept_event()


func _read_tree_selection() -> void:
	_tree_dirty = false
	if analysis == null or _tree.get_root() == null:
		return
	var picked := {}
	var item := _tree.get_next_selected(null)
	while item != null:
		picked[int(item.get_metadata(0))] = true
		item = _tree.get_next_selected(item)
	if picked.is_empty():
		return
	_chosen = picked
	var focus := _tree.get_selected()
	selected = int(focus.get_metadata(0)) if focus != null and picked.has(int(focus.get_metadata(0))) else int(selection()[0])
	_after_selection(false)


func _sync_tree_selection() -> void:
	if _tree.get_root() == null:
		return
	_syncing = true
	var item := _tree.get_root().get_first_child()
	var focus: TreeItem = null
	while item != null:
		var index := int(item.get_metadata(0))
		for column in _tree.columns:
			if _chosen.has(index):
				item.select(column)
			else:
				item.deselect(column)
		if _chosen.has(index) and index == selected:
			focus = item
		item = item.get_next()
	if focus != null:
		_tree.scroll_to_item(focus)
	_syncing = false


# --- Revisar ------------------------------------------------------------------------------------------

## El usuario dice qué son los trozos elegidos: quedan revisados y cada uno se guarda como ejemplo.
func set_label(kind: int) -> void:
	if analysis == null or _chosen.is_empty():
		return
	for i in selection():
		var segment := analysis.segments[i]
		segment.label = kind
		segment.reviewed = true
		classifier.learn(segment.features, kind, "%s@%.2f" % [file_path.get_file(), float(segment.start) / clip.rate])
		_update_item(i)
	classifier.save()
	_refresh_learned()
	_refresh_side()
	_refresh_save_options()
	_refresh_steps()
	_lane.queue_redraw()
	_overview.queue_redraw()
	if _chosen.size() > 1:
		_set_status("%d trozos marcados como %s." % [_chosen.size(), SoundRecordingAnalyzer.KIND_NAMES[kind]], true, true)


## La propuesta de los elegidos es correcta: quedan revisados y pasa al trozo siguiente.
func confirm_selected() -> void:
	if analysis == null or _chosen.is_empty():
		return
	var last := int(selection()[selection().size() - 1])
	for i in selection():
		var segment := analysis.segments[i]
		segment.reviewed = true
		classifier.learn(segment.features, segment.label, "%s@%.2f" % [file_path.get_file(), float(segment.start) / clip.rate])
		_update_item(i)
	classifier.save()
	_refresh_learned()
	_refresh_steps()
	var next := _next_visible(last, 1)
	select_segment(next if next >= 0 else last)


func repropose() -> void:
	if analysis == null:
		_set_status("Primero abrí y analizá una grabación.", false)
		return
	var changed := SoundRecordingAnalyzer.reclassify(analysis, classifier)
	_fill_tree()
	_refresh_all()
	_set_status("Propuesto de nuevo con %d ejemplos: cambiaron %d trozos (los revisados no se tocan)." % [classifier.examples.size(), changed], true)


func forget_learned() -> void:
	classifier.forget()
	classifier.save()
	_refresh_learned()
	_set_status("Olvidé lo aprendido: vuelvo a proponer solo con las reglas.", true)


func toggle_play() -> void:
	if _player.playing:
		stop()
		return
	if analysis == null or _chosen.is_empty():
		return
	var picked := selection()
	var from := analysis.segments[picked[0]].start
	var to := analysis.segments[picked[0]].end
	for i in picked:
		from = mini(from, analysis.segments[i].start)
		to = maxi(to, analysis.segments[i].end)
	_player.stream = SoundWavTools.clip_to_wav(clip.slice(from, to))
	_player.play()
	_play_from = float(from) / clip.rate
	_refresh_play_button()


## Segundo de la grabación que está sonando (-1 si no suena nada).
func play_time() -> float:
	if _play_from < 0.0 or not _player.playing:
		return -1.0
	return _play_from + _player.get_playback_position()


func is_playing() -> bool:
	return _player.playing


func handle_key(key: InputEventKey) -> bool:
	if key.echo and key.physical_keycode not in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit:
		return false
	if key.ctrl_pressed:
		if key.physical_keycode == KEY_A:
			select_all_visible()
			return true
		return false
	# + y − por la tecla escrita (en el teclado español el «+» no está donde el «=» del inglés).
	if key.keycode in [KEY_PLUS, KEY_KP_ADD, KEY_EQUAL]:
		_zoom(1.6)
		return true
	if key.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		_zoom(1.0 / 1.6)
		return true
	match key.physical_keycode:
		KEY_SPACE:
			toggle_play()
		KEY_1, KEY_2, KEY_3, KEY_4:
			set_label(key.physical_keycode - KEY_1)
		KEY_ENTER, KEY_KP_ENTER:
			confirm_selected()
		KEY_DOWN, KEY_RIGHT:
			_step_selection(1, key.shift_pressed)
		KEY_UP, KEY_LEFT:
			_step_selection(-1, key.shift_pressed)
		KEY_0, KEY_KP_0:
			show_all()
		KEY_DELETE, KEY_BACKSPACE:
			delete_selected()
		_:
			return false
	return true


## JUG-252: saca de la lista los trozos elegidos (la grabación no se toca). Sin preguntar: el aviso del
## laboratorio trae «Deshacer» (o Ctrl+Z), que los devuelve tal cual (con lo revisado). Devuelve cuántos sacó.
func delete_selected() -> int:
	if analysis == null or _chosen.is_empty():
		return 0
	stop()
	var picked := selection()
	var before: Array[SoundRecordingAnalyzer.Segment] = analysis.segments.duplicate()
	var kept: Array[SoundRecordingAnalyzer.Segment] = []
	for i in analysis.segments.size():
		if not _chosen.has(i):
			kept.append(analysis.segments[i])
	var held := analysis
	analysis.segments = kept
	_chosen.clear()
	selected = -1
	_fill_tree()
	_refresh_all()
	var next := mini(int(picked[0]), analysis.segments.size() - 1)
	if next >= 0:
		select_segment(next)
	var text := "trozo %d" % (int(picked[0]) + 1) if picked.size() == 1 else "%d trozos" % picked.size()
	_set_status("Borrado: %s (la grabación no se tocó)." % text, true, true)
	if toast != null:
		toast.push("Borrado de la lista: %s." % text, func() -> String:
			return "volvieron %s" % text if restore_segments(held, before, picked) else "")
	return picked.size()


## Devuelve la lista de trozos a como estaba (deshacer «Borrar»). Falso si ya se abrió otra grabación.
func restore_segments(held: SoundRecordingAnalyzer.Analysis, segments: Array[SoundRecordingAnalyzer.Segment], picked: Array[int] = []) -> bool:
	if analysis == null or analysis != held:
		return false
	stop()
	analysis.segments = segments
	_chosen.clear()
	for i in picked:
		if i < segments.size():
			_chosen[i] = true
	selected = int(picked[0]) if not picked.is_empty() and picked[0] < segments.size() else -1
	_fill_tree()
	_refresh_all()
	_after_selection(true)
	_set_status("Volvieron los trozos borrados.", true, true)
	return true


func _step_selection(direction: int, extend: bool) -> void:
	if analysis == null:
		return
	var next := _next_visible(selected, direction) if selected >= 0 else _next_visible(-1, 1)
	if next < 0:
		return
	if extend:
		click_segment(next, false, true)
	else:
		select_segment(next)


# --- Bordes a mano ------------------------------------------------------------------------------------

## La franja arrastra un borde del trozo `index` hasta el cuadro `frame`.
func drag_edge(index: int, start_edge: bool, frame: int) -> void:
	if analysis == null or index < 0 or index >= analysis.segments.size():
		return
	var segment := analysis.segments[index]
	if _edge_before.x < 0:
		_edge_before = Vector2i(segment.start, segment.end)
	stop()
	set_segment_bounds(index, frame if start_edge else segment.start, segment.end if start_edge else frame)


func edge_drag_finished(index: int) -> void:
	if analysis == null or index < 0 or index >= analysis.segments.size() or _edge_before.x < 0:
		_edge_before = Vector2i(-1, -1)
		return
	var segment := analysis.segments[index]
	if Vector2i(segment.start, segment.end) != _edge_before:
		_set_status("Corte ajustado: el trozo va de %s a %s (%s s)." % [_time(float(segment.start) / clip.rate), _time(float(segment.end) / clip.rate),
			_decimal(segment.duration(clip.rate), 2)], true, true)
	_edge_before = Vector2i(-1, -1)


## Cambia dónde empieza y termina el trozo `index` (cuadros). Devuelve si cambió.
func set_segment_bounds(index: int, start: int, end: int) -> bool:
	if not SoundRecordingAnalyzer.set_bounds(analysis, index, start, end, classifier):
		return false
	for i in range(index - 1, index + 2):
		if i >= 0 and i < analysis.segments.size():
			_update_item(i)
	_refresh_side()
	_lane.queue_redraw()
	_overview.queue_redraw()
	return true


func _spin_bounds(value: float, start_edge: bool) -> void:
	if _syncing or analysis == null or current() == null or _chosen.size() != 1:
		return
	var segment := current()
	var frame := roundi(value * clip.rate)
	set_segment_bounds(selected, frame if start_edge else segment.start, segment.end if start_edge else frame)


# --- Vista --------------------------------------------------------------------------------------------

func show_all() -> void:
	_lane.show_all()
	lane_view_changed()


func _zoom(factor: float) -> void:
	var segment := current()
	var anchor := -1.0
	if segment != null:
		anchor = (segment.start + segment.end) * 0.5 / clip.rate
	_lane.zoom_by(factor, anchor)
	lane_view_changed()


## La franja cambió de zoom o de lugar.
func lane_view_changed() -> void:
	_overview.queue_redraw()
	_refresh_zoom()


func lane() -> SoundAnalyzeLane:
	return _lane


# --- Guardar ------------------------------------------------------------------------------------------

## Índices de los trozos de la clase `kind` (la etiqueta actual).
func indices_of(kind: int) -> Array[int]:
	var out: Array[int] = []
	if analysis == null:
		return out
	for i in analysis.segments.size():
		if analysis.segments[i].label == kind:
			out.append(i)
	return out


## Lo que se va a guardar según «Guardar»: los elegidos o todos los de una clase.
func indices_to_save() -> Array[int]:
	var id := _save_kind.get_selected_id()
	if id == SAVE_SELECTED:
		return selection()
	return indices_of(id)


## Los trozos listos para la biblioteca: mono, fundidos cortos; los golpes con el pico a −1 dB (las colas conservan
## su nivel: su volumen se ajusta con «Volumen de la cola» de la ficha).
func pieces(indices: Array[int]) -> Array[AudioStreamWAV]:
	var out: Array[AudioStreamWAV] = []
	for i in indices:
		var segment := analysis.segments[i]
		var piece := clip.slice(segment.start, segment.end).mono()
		var n := piece.frame_count()
		if n <= 0:
			continue
		if segment.label != SoundRecordingAnalyzer.Kind.TAIL:
			piece = piece.normalized(SoundWavTools.NORMALIZE_PEAK_DB, 0, n)
		piece = piece.faded(0, mini(roundi(PIECE_FADE_IN_S * piece.rate), n / 2), true)
		piece = piece.faded(n - mini(roundi(PIECE_FADE_OUT_S * piece.rate), n / 2), n, false)
		out.append(SoundWavTools.clip_to_wav(piece))
	return out


func ask_save() -> void:
	if analysis == null:
		_set_status("Todavía no hay trozos: abrí una grabación y tocá «Analizar».", false)
		return
	_save_indices = indices_to_save()
	if _save_indices.is_empty():
		_set_status("No hay trozos para guardar con esa opción. Elegí trozos en la lista o cambiá «Guardar».", false)
		return
	var layer := _layer_for(_save_indices)
	var names := PackedStringArray()
	for i in _save_indices:
		names.append("trozo de los %s" % _time(float(analysis.segments[i].start) / clip.rate))
	if not _destination.ask("Guardar %s en…" % ("1 trozo" if _save_indices.size() == 1 else "%d trozos" % _save_indices.size()),
			"Cada trozo queda como una variante nueva (mono, con fundidos cortos). Nada se pisa.", _save_indices.size(),
			_origin(), null, layer, false, names, _target_entry):
		_set_status("No hay fichas ni sonidos del juego sin ficha: no hay dónde guardar.", false)


## Guarda los trozos de la clase `kind` en la capa `layer` de `definition` (lo usa el diálogo y las pruebas).
func save_kind_to(kind: int, definition: SoundEventDefinition, layer: int, origin: Dictionary = {}) -> PackedStringArray:
	return save_indices_to(indices_of(kind), definition, layer, origin)


## Guarda los trozos `indices` en la capa `layer` de `definition`.
func save_indices_to(indices: Array[int], definition: SoundEventDefinition, layer: int, origin: Dictionary = {}) -> PackedStringArray:
	var wavs := pieces(indices)
	if wavs.is_empty() or definition == null:
		return PackedStringArray()
	var paths := tuning.add_variants(definition, layer, wavs, origin if not origin.is_empty() else _origin(),
		"trozo de %s (analizador de grabaciones)" % file_path.get_file())
	if not paths.is_empty():
		_saved_once = true
		library_changed.emit()
		_set_status("Guardado: %d trozos en la capa %s de «%s». Probalos en «Probar»." % [paths.size(), SoundEventDefinition.LAYER_TEXT[layer],
			definition.display_name if not definition.display_name.is_empty() else definition.event_id], true, true)
		_refresh_steps()
	else:
		_set_status(tuning.writer.last_error if not tuning.writer.last_error.is_empty() else "No se pudo guardar.", false)
	return paths


func _on_destination(definition: SoundEventDefinition, layer: int, _replace: String, origin: Dictionary) -> void:
	if _save_indices.is_empty():
		return
	save_indices_to(_save_indices, definition, layer, origin)


func _on_create_requested(entry: SoundLabController.Entry, layer: int, origin: Dictionary) -> void:
	if _save_indices.is_empty():
		return
	create_with(entry, _save_indices, layer, origin)


## Crea la ficha de `entry` con los trozos de la clase `kind` (el primero como grabación principal, los demás como
## variantes de la capa de esa clase).
func create_for(entry: SoundLabController.Entry, kind: int) -> SoundEventDefinition:
	var indices := indices_of(kind)
	if indices.is_empty():
		_set_status("No hay trozos marcados como %s." % SoundRecordingAnalyzer.KIND_NAMES[kind], false)
		return null
	return create_with(entry, indices, _layer_for(indices), _origin())


## Crea la ficha de `entry` con los trozos `indices`: el primero como grabación principal y los demás en `layer` (el
## motor y las orugas, en bucle, siempre en la principal).
func create_with(entry: SoundLabController.Entry, indices: Array[int], layer: int, origin: Dictionary = {}) -> SoundEventDefinition:
	var wavs := pieces(indices)
	if wavs.is_empty() or entry == null:
		_set_status("No hay trozos para crear la ficha.", false)
		return null
	var used_origin := origin if not origin.is_empty() else _origin()
	var first := SoundWavTools.to_clip(wavs[0])
	if first == null or SoundWavTools.write_wav(first, TEMP_PIECE) != OK:
		_set_status("No se pudo preparar el primer trozo.", false)
		return null
	var definition := tuning.create_definition(entry, ProjectSettings.globalize_path(TEMP_PIECE), used_origin)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PIECE))
	if definition == null:
		_set_status(tuning.writer.last_error, false)
		return null
	if wavs.size() > 1:
		var target := layer if layer > 0 else SoundEventDefinition.LAYER_MAIN
		if entry.source != null and entry.source.loop:
			target = SoundEventDefinition.LAYER_MAIN
		tuning.add_variants(definition, target, wavs.slice(1), used_origin, "trozo de %s (analizador de grabaciones)" % file_path.get_file())
	_saved_once = true
	if _target_entry == entry:
		_target_entry = null
	library_changed.emit()
	_set_status("Ficha creada para «%s» con %d trozos. Ya suena en el juego: probala en «Probar»." % [entry.name, wavs.size()], true, true)
	_refresh_steps()
	return definition


## Capa que se propone: la de la clase si todos los trozos son de la misma (cola → cola, lejano → lejana); si no,
## la principal.
func _layer_for(indices: Array[int]) -> int:
	var kind := -1
	for i in indices:
		var label := analysis.segments[i].label
		if kind >= 0 and label != kind:
			return SoundEventDefinition.LAYER_MAIN
		kind = label
	var layer: int = SoundRecordingAnalyzer.KIND_LAYERS[kind] if kind >= 0 else 0
	return layer if layer > 0 else SoundEventDefinition.LAYER_MAIN


func _origin() -> Dictionary:
	return {"fuente": "Recorte de %s (analizador de grabaciones)" % file_path.get_file(), "autor": "", "licencia": "desconocido"}


# --- Internos -----------------------------------------------------------------------------------------

func _visible_in_list(index: int) -> bool:
	var id := _filter.get_selected_id()
	var segment := analysis.segments[index]
	match id:
		0:
			return true
		10:
			return not segment.reviewed and segment.confidence < DOUBTFUL
		11:
			return not segment.reviewed
	return segment.label == id - 1


func _next_visible(from: int, direction: int) -> int:
	if analysis == null:
		return -1
	var i := from + direction
	while i >= 0 and i < analysis.segments.size():
		if _visible_in_list(i):
			return i
		i += direction
	return -1


func _fill_tree() -> void:
	_syncing = true
	_tree.clear()
	var root := _tree.create_item()
	if analysis != null:
		for i in analysis.segments.size():
			if not _visible_in_list(i):
				continue
			var item := _tree.create_item(root)
			item.set_metadata(0, i)
			item.set_cell_mode(4, TreeItem.CELL_MODE_CUSTOM)
			item.set_custom_draw_callback(4, _draw_confidence_cell)
			_write_item(item, i)
	_syncing = false
	_sync_tree_selection()


func _update_item(index: int) -> void:
	var item := _tree.get_root().get_first_child() if _tree.get_root() != null else null
	while item != null:
		if int(item.get_metadata(0)) == index:
			_write_item(item, index)
			return
		item = item.get_next()


func _write_item(item: TreeItem, index: int) -> void:
	var segment := analysis.segments[index]
	item.set_text(0, str(index + 1))
	item.set_custom_color(0, DevTheme.TEXT_DIM)
	item.set_text(1, _time(float(segment.start) / clip.rate))
	item.set_text(2, "%s s" % _decimal(segment.duration(clip.rate), 2))
	item.set_text(3, SoundRecordingAnalyzer.KIND_NAMES[segment.label] + ("  ✓" if segment.reviewed else ""))
	item.set_custom_color(3, KIND_COLORS[segment.label])
	var tip := "Revisado por vos." if segment.reviewed else "Propuesta: %s (%d %%)%s." % [SoundRecordingAnalyzer.KIND_NAMES[segment.proposed],
		roundi(segment.confidence * 100.0), " · dudoso: escuchalo" if segment.confidence < DOUBTFUL else ""]
	# La celda la dibuja _draw_confidence_cell (barra y porcentaje); sin texto propio para que no se encime.
	item.set_text(4, "")
	for column in 5:
		item.set_tooltip_text(column, tip)


## Celda «Confianza»: barra de color (corta y roja = dudosa; llena y verde = segura o revisada) con el porcentaje.
func _draw_confidence_cell(item: TreeItem, rect: Rect2) -> void:
	if analysis == null:
		return
	var index := int(item.get_metadata(0))
	if index < 0 or index >= analysis.segments.size():
		return
	var segment := analysis.segments[index]
	var trust := 1.0 if segment.reviewed else segment.confidence
	var bar := Rect2(rect.position.x + 6.0, rect.position.y + rect.size.y * 0.5 - 4.0, minf(rect.size.x * 0.5, 90.0), 8.0)
	_tree.draw_rect(bar, Color("#1A1B19"))
	_tree.draw_rect(Rect2(bar.position, Vector2(bar.size.x * trust, bar.size.y)), confidence_color(trust, segment.reviewed))
	var font := _tree.get_theme_font("font")
	var font_size := _tree.get_theme_font_size("font_size")
	var text := "revisado" if segment.reviewed else "%d %%" % roundi(segment.confidence * 100.0)
	_tree.draw_string(font, Vector2(bar.end.x + 8.0, rect.position.y + rect.size.y * 0.5 + font_size * 0.35), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DevTheme.TEXT if segment.reviewed or trust >= DOUBTFUL else DevTheme.DANGER)


## Color de la confianza: rojo apagado si es dudosa, ámbar en el medio, verde si es segura (o revisada).
static func confidence_color(trust: float, reviewed: bool = false) -> Color:
	if reviewed:
		return DevTheme.SUCCESS
	if trust < DOUBTFUL:
		return DevTheme.DANGER
	if trust < 0.85:
		return DevTheme.ACCENT
	return DevTheme.SUCCESS


func _refresh_all() -> void:
	_refresh_side()
	_refresh_save_options()
	_refresh_steps()
	_refresh_zoom()
	_lane.queue_redraw()
	_overview.queue_redraw()


func _refresh_side() -> void:
	if _side_title == null:
		return
	var picked := selection()
	var has := analysis != null and not picked.is_empty()
	for button in _kind_buttons:
		button.disabled = not has
	_play_button.disabled = not has
	_confirm_button.disabled = not has
	_delete_button.disabled = not has
	_delete_button.text = "Borrar · Supr" if picked.size() <= 1 else "Borrar %d · Supr" % picked.size()
	_bounds_box.visible = has and picked.size() == 1
	(_side_bar as _ConfidenceBar).value = -1.0
	if not has:
		_side_title.text = "Ningún trozo elegido"
		_side_info.text = "Elegí un trozo en la lista o en la franja." if analysis != null else "Cuando analices una grabación, acá vas a ver el trozo elegido."
		_side_proposal.text = ""
		for button in _kind_buttons:
			button.set_pressed_no_signal(false)
		return
	var labels := {}
	for i in picked:
		labels[analysis.segments[i].label] = true
	for k in _kind_buttons.size():
		_kind_buttons[k].set_pressed_no_signal(labels.size() == 1 and labels.has(k))
	_side_bar.visible = true
	_side_proposal.visible = true
	if picked.size() == 1:
		var segment := current()
		_side_title.text = "Trozo %d de %d" % [selected + 1, analysis.segments.size()]
		_side_info.text = "%s → %s · %s s" % [_time(float(segment.start) / clip.rate), _time(float(segment.end) / clip.rate), _decimal(segment.duration(clip.rate), 2)]
		(_side_bar as _ConfidenceBar).value = 1.0 if segment.reviewed else segment.confidence
		(_side_bar as _ConfidenceBar).reviewed = segment.reviewed
		if segment.reviewed:
			_side_proposal.text = "Revisado por vos: %s." % SoundRecordingAnalyzer.KIND_NAMES[segment.label]
		else:
			_side_proposal.text = "Propone: %s, con %d %% de confianza%s." % [SoundRecordingAnalyzer.KIND_NAMES[segment.proposed],
				roundi(segment.confidence * 100.0), " (dudoso: escuchalo)" if segment.confidence < DOUBTFUL else ""]
		_syncing = true
		var total := float(clip.frame_count()) / clip.rate
		for spin in [_start_spin, _end_spin]:
			(spin as SpinBox).max_value = total
		_start_spin.set_value_no_signal(float(segment.start) / clip.rate)
		_end_spin.set_value_no_signal(float(segment.end) / clip.rate)
		_syncing = false
	else:
		var reviewed := 0
		var seconds := 0.0
		for i in picked:
			reviewed += 1 if analysis.segments[i].reviewed else 0
			seconds += analysis.segments[i].duration(clip.rate)
		_side_bar.visible = false
		_side_proposal.visible = false
		_side_title.text = "%d trozos elegidos" % picked.size()
		_side_info.text = "En total %s s · %d revisados. Las teclas 1 a 4 y «Confirmar» cambian todos a la vez." % [_decimal(seconds, 2), reviewed]
		_side_proposal.text = ""
	_refresh_play_button()


func _refresh_play_button() -> void:
	if _play_button == null:
		return
	_play_button.text = "Parar · Espacio" if _player.playing else ("Oír los %d · Espacio" % _chosen.size() if _chosen.size() > 1 else "Oír · Espacio")


func _refresh_save_options() -> void:
	if _save_kind == null:
		return
	var keep := _save_kind.get_selected_id() if _save_kind.item_count > 0 else -2
	_save_kind.clear()
	var picked := _chosen.size()
	_save_kind.add_item("Los elegidos (%d)" % picked, SAVE_SELECTED)
	for k in SoundRecordingAnalyzer.KIND_NAMES.size():
		var count := indices_of(k).size()
		_save_kind.add_item("Todos los «%s» (%d)" % [SoundRecordingAnalyzer.KIND_NAMES[k], count], k)
	var pick := keep if keep != -2 else SAVE_SELECTED
	var at := _save_kind.get_item_index(pick)
	_save_kind.select(at if at >= 0 else 0)
	_save_button.disabled = analysis == null or analysis.segments.is_empty()


func _refresh_steps() -> void:
	if _step_chips.is_empty():
		return
	var step := 0
	if analysis != null and not analysis.segments.is_empty():
		step = 2 if _reviewed_count() > 0 or _saved_once else 1
	for i in _step_chips.size():
		var chip := _step_chips[i]
		var done := i < step or (i == 2 and _saved_once)
		var color := DevTheme.SUCCESS if done else (DevTheme.ACCENT if i == step else DevTheme.TEXT_DIM)
		DevTheme.chip(chip, color)
		chip.add_theme_font_size_override("font_size", 13)
		chip.text = "%s %d  %s" % ["✓" if done else "", i + 1, STEP_TITLES[i]]
		chip.text = chip.text.strip_edges()
	_step_hint.text = STEP_HINTS[step]
	# La acción del paso, en ámbar: abrir, analizar o guardar.
	_open_button.theme_type_variation = &"HeroButton" if clip == null else &""
	_run_button.theme_type_variation = &"HeroButton" if clip != null and analysis == null else &""


func _reviewed_count() -> int:
	var count := 0
	if analysis != null:
		for segment in analysis.segments:
			count += 1 if segment.reviewed else 0
	return count


func _refresh_zoom() -> void:
	if _zoom_label == null:
		return
	if clip == null:
		_zoom_label.text = ""
		return
	_zoom_label.text = "×%s · %s a %s" % [_decimal(_lane.zoom_factor(), 1 if _lane.zoom_factor() < 10.0 else 0),
		_time(_lane.view_start), _time(_lane.view_start + _lane.view_len)]


func _refresh_learned() -> void:
	if _learned == null or classifier == null:
		return
	var counts := classifier.counts()
	_learned.text = "Aprendido: 1 ejemplo" if classifier.examples.size() == 1 else "Aprendido: %d ejemplos" % classifier.examples.size()
	_learned.tooltip_text = "De tus correcciones: %d disparos cercanos, %d colas, %d lejanos y %d otros. Pesan %d %% en la propuesta (más ejemplos, más peso)." % [
		counts[0], counts[1], counts[2], counts[3], roundi(classifier.weight() * 100.0)]


## Mensaje del estado: normal, error (rojo) o hecho (verde).
func _set_status(text: String, ok: bool, done: bool = false) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", DevTheme.DANGER if not ok else (DevTheme.SUCCESS if done else DevTheme.TEXT))


func status_text() -> String:
	return _status.text


func _time_spin(node_name: String, tip: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.name = node_name
	spin.min_value = 0.0
	spin.max_value = 1.0
	spin.step = 0.001
	spin.suffix = "s"
	spin.tooltip_text = tip
	spin.select_all_on_focus = true
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return spin


static func _style_kind_button(button: Button, color: Color) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var on: bool = state == "pressed" or state == "hover_pressed"
		var style := DevTheme.box(Color(color, 0.35) if on else (DevTheme.HOVER if state == "hover" else DevTheme.PANEL_ALT),
			color if on else DevTheme.LINE, 1, 4)
		style.border_width_left = 5
		style.border_color = color if state != "disabled" else DevTheme.DISABLED_LINE
		button.add_theme_stylebox_override(state, style)
	for font_state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(font_state, DevTheme.TEXT)


static func _kind_title(kind: int) -> String:
	var kind_name := SoundRecordingAnalyzer.KIND_NAMES[kind]
	return kind_name.substr(0, 1).to_upper() + kind_name.substr(1)


static func _time(seconds: float) -> String:
	return "%d:%05.2f" % [floori(seconds / 60.0), fmod(seconds, 60.0)]


## Tiempo para la regla de la franja: «0:04» o «0:04.5» si el paso es menor a 1 s.
static func time_text(seconds: float, fine: bool) -> String:
	if fine:
		return ("%d:%04.1f" % [floori(seconds / 60.0), fmod(seconds, 60.0)]).replace(".", ",")
	return "%d:%02d" % [floori(seconds / 60.0), int(fmod(seconds, 60.0))]


static func _decimal(value: float, decimals: int) -> String:
	return (("%." + str(decimals) + "f") % value).replace(".", ",")


## Barra de confianza del panel lateral.
class _ConfidenceBar:
	extends Control
	var value: float = -1.0:
		set(v):
			value = v
			queue_redraw()
	var reviewed: bool = false

	func _draw() -> void:
		if value < 0.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("#1A1B19"))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * value, size.y)), SoundAnalyzePage.confidence_color(value, reviewed))
		var mark := size.x * SoundAnalyzePage.DOUBTFUL
		draw_line(Vector2(mark, 0.0), Vector2(mark, size.y), DevTheme.TEXT_DIM, 1.0)

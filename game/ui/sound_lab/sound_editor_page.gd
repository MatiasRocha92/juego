class_name SoundEditorPage
extends PanelContainer

## JUG-204: página «Editor» del laboratorio de sonido: un editor de audio sencillo, al estilo de Audacity,
## para cortar, cambiar, guardar y exportar grabaciones sin salir del juego. Ocupa toda la vista (entre la
## barra de páginas y el borde derecho).
## - Arriba: el archivo abierto, su estado y Abrir / Guardar / Guardar en… (JUG-205: cualquier ficha y capa) /
##   Exportar / Crear variantes… / Probar en el juego….
## - Botones de oír (reproducir, desde el principio, bucle, volumen) y de editar (cortar, copiar, pegar,
##   borrar, deshacer, rehacer, recortar a la selección).
## - La forma de onda (SoundWaveView) con su barra de desplazamiento, el tiempo, el pico y el zoom.
## - Abajo: Efectos (sobre la selección o todo) y «Cortar ráfaga en disparos» (busca los golpes, los
##   marca, deja oír cada trozo y los guarda como variantes de una capa de la ficha).
## JUG-207: abajo, dos tarjetas con pestañas:
## - «Efectos» (cada uno con su botón de «Escuchar antes»), «Ecualizador» y «Velocidad y tono» (SoundDsp,
##   otro módulo, por SoundDspBridge; en otro hilo);
## - «Cortar ráfaga», «Revisión» (volumen comparado con la capa y avisos de calidad que llevan el cursor
##   al punto) y «Este archivo» (estrella, nota y versiones anteriores con «Volver a esta versión»).
## La onda se puede ver como «Espectro». Solo arma controles y llama a SoundEditorSession y SoundLabTuning.

## La página Ajustar debe rehacerse (cambiaron grabaciones de una ficha).
signal library_changed
## JUG-205: «Probar en el juego»: el laboratorio lo hace sonar en su mundo con esa capa, distancia y lugar
## (`&"open"`, `&"indoor"` o `&"behind_houses"`). La interfaz lo pasa a SoundLabController.audition_clip.
signal audition_requested(clip: SoundClip, layer: StringName, distance_m: float, place: StringName)

const AUDIO_FILTER: String = "*.wav, *.ogg, *.mp3 ; Sonidos (WAV, Ogg, MP3)"
const KEYS_TEXT: String = "Espacio oír · O comparar con el original · Ctrl+X/C/V cortar, copiar, pegar · Supr borrar · Ctrl+Z/Y deshacer, rehacer · Ctrl+B marca"
const KEYS_TIP: String = "Espacio: oír o parar (la selección, o desde el cursor)\nMayús+Espacio: oír la selección en bucle\nO: comparar A/B (pasa del sonido editado al original abierto, y al revés, desde el mismo punto)\nCtrl+X / Ctrl+C / Ctrl+V: cortar, copiar, pegar\nSupr: borrar la selección\nCtrl+Z / Ctrl+Y: deshacer, rehacer\nCtrl+A: seleccionar todo · Ctrl+T: recortar a la selección\nInicio / Fin: cursor al principio o al final (con Mayús: seleccionar hasta ahí)\nCtrl+1 / Ctrl+3: acercar, alejar · Ctrl+F: ver todo · Ctrl+E: ver la selección\nCtrl+B: marca de disparo en el cursor · Ctrl+S: guardar"
## JUG-205: la clase de «Crear variantes…» la escribe otro módulo: se busca por su ruta, sin depender de ella.
const VARIANT_MAKER_PATH: String = "res://game/sound/sound_variant_maker.gd"
const VARIANT_STRENGTHS: Array[Array] = [["Suave", 0.3], ["Media", 0.6], ["Fuerte", 1.0]]
const AUDITION_DISTANCES: Array[int] = [25, 50, 100, 300, 800]
const AUDITION_PLACES: Array[Array] = [[&"open", "Campo abierto"], [&"indoor", "Adentro de una casa"], [&"behind_houses", "Detrás de casas"]]

var tuning: SoundLabTuning
var session := SoundEditorSession.new()
## La ficha del sonido elegido en «Probar» (para guardar variantes de un archivo suelto).
var target_definition: SoundEventDefinition
var target_name: String = ""

var _player: SoundEditorPlayer
var _wave: SoundWaveView
var _scroll: HScrollBar
var _empty: Control
var _file_label: Label
var _format_chip: Label
var _state_chip: Label
var _message: Label
var _save_button: Button
var _variant_button: Button
var _export_button: Button
var _play_button: Button
var _loop_button: Button
var _volume_value: Label
var _edit_buttons: Dictionary = {}
var _info_label: Label
var _peak_chip: Label
var _gain_spin: SpinBox
var _normalize_spin: SpinBox
var _silence_spin: SpinBox
var _speed_spin: SpinBox
var _threshold_slider: HSlider
var _threshold_value: Label
var _gap_slider: HSlider
var _gap_value: Label
var _hits_label: Label
var _pieces: ItemList
var _tail_check: CheckBox
var _trim_check: CheckBox
var _normalize_check: CheckBox
var _pieces_button: Button
var _open_dialog: FileDialog
var _export_dialog: FileDialog
var _export_options: ConfirmationDialog
var _export_bits: OptionButton
## JUG-205: «¿Dónde lo guardo?» (cualquier ficha y capa; variante nueva o reemplazar).
var _destination: SoundDestinationDialog
## «variant», «pieces» o «made»: qué guarda el diálogo de destino.
var _target_mode: String = ""
## JUG-205: «Comparar A/B»: si lo que suena es el original abierto.
var _ab_button: Button
var _ab_original: bool = false
var _variants_button: Button
var _variants_dialog: ConfirmationDialog
var _variants_count: SpinBox
var _variants_strength: OptionButton
var _variants_list: ItemList
var _variants_note: Label
## Variantes hechas con «Crear variantes…» (para oírlas y guardarlas).
var made_variants: Array[SoundClip] = []
var _audition_button: Button
var _audition_dialog: ConfirmationDialog
var _audition_distance: OptionButton
var _audition_place: OptionButton
var _discard_dialog: ConfirmationDialog
var _pending_open: Callable = Callable()
var _last_dir: String = ""
var _scroll_quiet: bool = false
var _last_version: int = -1
var _last_hits: PackedInt32Array = PackedInt32Array()
## JUG-207.
var _effects_tabs: SoundTabs
var _side_tabs: SoundTabs
var _eq_panel: SoundEqPanel
var _tempo_panel: SoundTempoPanel
var _review_panel: SoundReviewPanel
var _file_panel: SoundFilePanel
var _preview_buttons: Dictionary = {}
var _view_wave: Button
var _view_spectrum: Button
## Volumen de los otros archivos de la capa (en otro hilo).
var _analysis := SoundFileAnalysis.new()
## Revisión del sonido abierto (volumen y avisos), en otro hilo.
var _review_version: int = -1
var _review_task: int = -1
var _review_task_version: int = -1
var _review_result: Variant
var _review: Dictionary = {}
var _file_key: String = ""
## Qué se está oyendo con «Escuchar antes» («» si nada).
var _previewing: String = ""
## Si cada función de SoundDsp ya está (se vuelve a mirar cada 2 s: la escribe otro módulo).
var _dsp_cache: Dictionary = {}
var _dsp_checked_ms: int = -100000


func build(lab_tuning: SoundLabTuning) -> void:
	tuning = lab_tuning
	name = "EditorPage"
	var style := DevTheme.box(DevTheme.PANEL_ALT, DevTheme.LINE, 0)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", style)
	_player = SoundEditorPlayer.new()
	_player.name = "Player"
	add_child(_player)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	column.add_child(_build_header())
	_message = _hint("Arrastrá sobre la onda para elegir un tramo y usá los botones o los atajos. Nada se escribe en el disco hasta «Guardar», «Guardar en…» o «Exportar». Tecla O: comparar con el original.")
	_message.name = "EditorMessage"
	column.add_child(_message)
	column.add_child(_build_toolbar())
	var wave_box := VBoxContainer.new()
	wave_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wave_box.add_theme_constant_override("separation", 2)
	column.add_child(wave_box)
	var wave_frame := PanelContainer.new()
	wave_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var frame_style := DevTheme.box(Color("#141513"), DevTheme.LINE, 1, 4)
	frame_style.set_content_margin_all(1)
	wave_frame.add_theme_stylebox_override("panel", frame_style)
	wave_box.add_child(wave_frame)
	_wave = SoundWaveView.new()
	_wave.name = "WaveView"
	_wave.custom_minimum_size = Vector2(0, 220)
	_wave.bind(session)
	_wave.view_changed.connect(_sync_scroll)
	_wave.ruler_clicked.connect(_on_ruler_clicked)
	wave_frame.add_child(_wave)
	_empty = _build_empty_state()
	wave_frame.add_child(_empty)
	_scroll = HScrollBar.new()
	_scroll.name = "WaveScroll"
	_scroll.value_changed.connect(func(value: float) -> void:
		if not _scroll_quiet:
			_wave.scroll_to(value))
	wave_box.add_child(_scroll)
	column.add_child(_build_info_row())
	column.add_child(_build_bottom())
	_build_dialogs()
	session.changed.connect(_refresh)
	session.library_saved.connect(func() -> void: library_changed.emit())
	session.finished.connect(func(text: String, ok: bool) -> void: show_message(text, ok))
	_analysis.updated.connect(_refresh_loudness)
	_refresh()


func _process(_delta: float) -> void:
	session.poll()
	_analysis.poll()
	_poll_review()
	if _player.is_playing():
		var frame := _player.position()
		_wave.set_playhead(frame)
		if frame >= 0:
			_wave.ensure_visible(frame)
	else:
		_wave.set_playhead(-1)
		if _play_button.text.begins_with("Parar"):
			_refresh_transport()


func _exit_tree() -> void:
	# Los trabajos en otro hilo escriben en esta página: se espera a que terminen.
	if _review_task >= 0:
		_finish_review()
	_analysis.wait()
	session.wait()


# --- Abrir ----------------------------------------------------------------------------------------------

## Abre un archivo. `definition`/`layer`: si es una grabación de esa ficha (así «Guardar» lo reemplaza).
## Con cambios sin guardar, pregunta antes.
func open_file(path: String, definition: SoundEventDefinition = null, layer: int = 0) -> void:
	var action := func() -> void:
		_player.stop()
		session.open_path(path, definition, layer)
		_after_open()
	if session.is_dirty():
		_ask_discard(action)
		return
	action.call()


## Lo mismo con un sonido ya leído (pruebas y capturas).
func open_clip(clip: SoundClip, path: String = "", definition: SoundEventDefinition = null, layer: int = 0) -> void:
	_player.stop()
	session.load_clip(clip, path, definition, layer)
	_after_open()


func _after_open() -> void:
	if session.is_busy():
		# Se ajusta la vista cuando termine de leer.
		var once := func(_text: String, _ok: bool) -> void: _wave.fit_all()
		session.finished.connect(once, CONNECT_ONE_SHOT)
	else:
		_wave.fit_all()
	_pieces.clear()
	_refresh()


## Ficha del sonido elegido en «Probar».
func set_target(definition: SoundEventDefinition, entry_name: String) -> void:
	target_definition = definition
	target_name = entry_name
	_refresh()


## La ficha donde se guardan las variantes: la del archivo abierto o, si es suelto, la elegida en «Probar».
func save_target() -> SoundEventDefinition:
	return session.definition if session.belongs_to_definition() else target_definition


func show_message(text: String, ok: bool = true) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", DevTheme.ACCENT if ok else DevTheme.DANGER)


# --- Oír ------------------------------------------------------------------------------------------------

## Espacio: con selección la oye; si no, desde el cursor hasta el final. Si ya suena, para.
func toggle_play() -> void:
	if _player.is_playing():
		stop()
	else:
		play()


func play(loop: bool = false) -> void:
	if not session.has_clip():
		return
	var from := session.sel_from if session.has_selection() else session.cursor
	var to := session.sel_to if session.has_selection() else session.clip.frame_count()
	if to - from < 2:
		from = 0
		to = session.clip.frame_count()
	_wave.highlight = Vector2i.ZERO
	_ab_original = false
	_previewing = ""
	_player.play(session.clip, from, to, loop or _loop_button.button_pressed)
	_refresh_transport()


## JUG-205: «Comparar A/B» (tecla O). Si suena lo editado, pasa al original abierto desde el mismo punto
## (y al revés). Si no suena nada, empieza a oír el original desde el cursor.
func ab_toggle() -> void:
	if not session.has_clip() or session.original == null:
		return
	var at := _player.position() if _player.is_playing() else session.cursor
	_ab_original = not _ab_original if _player.is_playing() else true
	var source := session.original if _ab_original else session.clip
	var from := clampi(at, 0, maxi(source.frame_count() - 2, 0))
	_wave.highlight = Vector2i.ZERO
	_player.play(source, from, source.frame_count(), false)
	_refresh_transport()
	show_message("Comparar: suena %s desde %s. O (o el botón) pasa al %s." % ["el ORIGINAL (A)" if _ab_original else "lo EDITADO (B)",
		SoundEditorSession.seconds_text(source.frame_to_seconds(from)), "editado" if _ab_original else "original"])


## Si lo que suena ahora es el original (A/B).
func hearing_original() -> bool:
	return _player.is_playing() and _ab_original


func _on_loop_toggled() -> void:
	if _player.is_playing():
		play()


func _on_ruler_clicked(frame: int) -> void:
	session.set_cursor(frame)
	if _player.is_playing():
		play()


func play_from_start() -> void:
	if not session.has_clip():
		return
	_wave.highlight = Vector2i.ZERO
	_ab_original = false
	_player.play(session.clip, 0, session.clip.frame_count(), false)
	_refresh_transport()


func stop() -> void:
	_player.stop()
	_wave.highlight = Vector2i.ZERO
	_wave.queue_redraw()
	_refresh_transport()


func is_playing() -> bool:
	return _player.is_playing()


func player() -> SoundEditorPlayer:
	return _player


# --- Atajos ---------------------------------------------------------------------------------------------

## Atajos del editor (los llama la interfaz del laboratorio con esta página abierta). Devuelve si lo usó.
func handle_key(key: InputEventKey) -> bool:
	if not key.pressed:
		return false
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return false
	if session.is_busy():
		return key.physical_keycode != KEY_ESCAPE
	var ctrl := key.ctrl_pressed or key.meta_pressed
	match key.physical_keycode:
		KEY_SPACE:
			if key.echo:
				return true
			if key.shift_pressed:
				play(true)
			else:
				toggle_play()
		KEY_X when ctrl:
			_do_edit("cut")
		KEY_C when ctrl:
			_do_edit("copy")
		KEY_V when ctrl:
			_do_edit("paste")
		KEY_DELETE, KEY_BACKSPACE:
			_do_edit("delete")
		KEY_Z when ctrl and key.shift_pressed:
			_do_edit("redo")
		KEY_Z when ctrl:
			_do_edit("undo")
		KEY_Y when ctrl:
			_do_edit("redo")
		KEY_A when ctrl:
			session.select_all()
		KEY_T when ctrl:
			_do_edit("trim")
		KEY_S when ctrl:
			save()
		KEY_B when ctrl:
			add_mark_at_cursor()
		KEY_O when not ctrl and not key.shift_pressed:
			if not key.echo:
				ab_toggle()
		KEY_1 when ctrl:
			_wave.zoom(1.0 / SoundWaveView.ZOOM_STEP)
		KEY_3 when ctrl:
			_wave.zoom(SoundWaveView.ZOOM_STEP)
		KEY_F when ctrl:
			_wave.fit_all()
		KEY_E when ctrl:
			_zoom_selection()
		KEY_HOME:
			if key.shift_pressed:
				session.set_selection(0, session.sel_to if session.has_selection() else session.cursor)
			else:
				session.set_cursor(0)
			_wave.ensure_visible(0)
		KEY_END:
			if not session.has_clip():
				return true
			var end := session.clip.frame_count()
			if key.shift_pressed:
				session.set_selection(session.sel_from if session.has_selection() else session.cursor, end)
			else:
				session.set_cursor(end)
			_wave.ensure_visible(end)
		KEY_ESCAPE:
			if _player.is_playing():
				stop()
				return true
			return false
		_:
			return false
	return true


func _do_edit(action: String) -> void:
	if not session.has_clip():
		return
	var playing := _player.is_playing()
	match action:
		"cut":
			if not session.cut():
				show_message("Primero elegí un tramo arrastrando sobre la onda.", false)
		"copy":
			if not session.copy():
				show_message("Primero elegí un tramo arrastrando sobre la onda.", false)
		"paste":
			if not session.paste():
				show_message("No hay nada copiado todavía (Ctrl+C o Ctrl+X).", false)
		"delete":
			if not session.delete_selection():
				show_message("Primero elegí un tramo arrastrando sobre la onda.", false)
		"undo":
			if not session.undo():
				show_message("No hay nada para deshacer.", false)
		"redo":
			if not session.redo():
				show_message("No hay nada para rehacer.", false)
		"trim":
			if not session.trim_to_selection():
				show_message("Primero elegí el tramo que querés conservar.", false)
	# El sonido cambió: lo que estaba sonando ya no corresponde.
	if playing and action != "copy":
		stop()


func add_mark_at_cursor() -> void:
	if session.has_clip():
		session.add_hit(session.cursor)
		show_message("Marca agregada en %s. Arrastrala para moverla; clic derecho la borra." % SoundEditorSession.seconds_text(session.clip.frame_to_seconds(session.cursor)))


func _zoom_selection() -> void:
	if session.has_selection():
		_wave.zoom_to(session.sel_from, session.sel_to)


# --- Efectos --------------------------------------------------------------------------------------------

func apply_effect(effect: String) -> void:
	if not session.has_clip():
		return
	var value := 0.0
	match effect:
		"gain":
			value = _gain_spin.value
		"normalize":
			value = _normalize_spin.value
		"insert_silence":
			value = _silence_spin.value
		"speed":
			value = _speed_spin.value / 100.0
	if _player.is_playing():
		stop()
	if not session.apply_effect(effect, value):
		show_message("No se pudo aplicar: %s." % SoundClip.EFFECTS[effect][0], false)


# --- Escuchar antes, ecualizador, velocidad y tono (JUG-207) --------------------------------------------

## El valor de la casilla de un efecto (dB, segundos o factor).
func _effect_value(effect: String) -> float:
	match effect:
		"gain":
			return _gain_spin.value
		"normalize":
			return _normalize_spin.value
		"insert_silence":
			return _silence_spin.value
		"speed":
			return _speed_spin.value / 100.0
	return 0.0


## «Escuchar antes» de un efecto: oye la selección (o todo) con él, sin cambiar nada. Devuelve si empezó.
func preview_effect(effect: String) -> bool:
	if not session.has_clip() or not SoundClip.EFFECTS.has(effect):
		return false
	stop()
	var name_text := str(SoundClip.EFFECTS[effect][0]) if effect != "trim" else "Quitar silencio de los bordes"
	var started := session.preview_effect(effect, _effect_value(effect), func(made: SoundClip) -> void:
		_play_preview(made, "«%s»" % name_text, "apretá «%s»" % name_text))
	if not started:
		show_message("Ese efecto no se puede escuchar antes.", false)
	return started


## Ecualizador: `apply` false = «Escuchar antes»; true = «Aplicar» (con «Deshacer»). Devuelve si empezó.
func equalize(apply: bool) -> bool:
	if not session.has_clip():
		return false
	var script := SoundDspBridge.resolve(&"equalize")
	if script == null:
		show_message(SoundDspBridge.missing_text(&"equalize"), false)
		return false
	if _eq_panel.is_flat():
		show_message("Las perillas están en cero y los cortes apagados: así el ecualizador no cambia nada.", false)
		return false
	var p := _eq_panel.params()
	var process := func(piece: SoundClip) -> SoundClip:
		return SoundDspBridge.equalize(script, piece, float(p["low_db"]), float(p["mid_db"]), float(p["high_db"]), float(p["highpass_hz"]), float(p["lowpass_hz"]))
	stop()
	if apply:
		return session.apply_process("Ecualizar (%s)" % _eq_panel.summary(), process, true, true)
	return session.preview_process("Ecualizando para escuchar", process, func(made: SoundClip) -> void:
		_play_preview(made, "el ecualizador (%s)" % _eq_panel.summary(), "apretá «Aplicar»"), true)


## Velocidad sin cambiar el tono (`&"stretch"`) o tono sin cambiar el largo (`&"pitch"`). En otro hilo.
func change_tempo(kind: StringName, apply: bool) -> bool:
	if not session.has_clip():
		return false
	var function: StringName = &"time_stretch" if kind == &"stretch" else &"pitch_shift"
	var script := SoundDspBridge.resolve(function)
	if script == null:
		show_message(SoundDspBridge.missing_text(function), false)
		return false
	var amount := _tempo_panel.stretch_factor() if kind == &"stretch" else _tempo_panel.semitones()
	if (kind == &"stretch" and is_equal_approx(amount, 1.0)) or (kind == &"pitch" and absf(amount) < 0.01):
		show_message("Con ese valor no cambia nada: mové el deslizador primero.", false)
		return false
	var process := func(piece: SoundClip) -> SoundClip:
		return SoundDspBridge.time_stretch(script, piece, amount) if kind == &"stretch" else SoundDspBridge.pitch_shift(script, piece, amount)
	var what := _tempo_panel.describe(kind)
	stop()
	if apply:
		return session.apply_process(what.substr(0, 1).to_upper() + what.substr(1), process, kind == &"pitch", true)
	return session.preview_process("Preparando para escuchar", process, func(made: SoundClip) -> void:
		_play_preview(made, what, "apretá «Aplicar»"), true)


func _play_preview(made: SoundClip, what: String, how_to_apply: String) -> void:
	if made == null or made.is_empty():
		show_message("No se pudo preparar %s para escuchar." % what, false)
		return
	_wave.highlight = Vector2i.ZERO
	_ab_original = false
	_previewing = what
	_player.play(made, 0, made.frame_count(), false)
	_refresh_transport()
	show_message("Escuchando antes %s %s: no cambió nada. Si te gusta, %s; si no, probá otro valor." % [what,
		"en la selección" if session.has_selection() else "en todo el sonido", how_to_apply])


func _dsp(function: StringName) -> bool:
	if Time.get_ticks_msec() - _dsp_checked_ms > 2000:
		_dsp_cache.clear()
		_dsp_checked_ms = Time.get_ticks_msec()
	if not _dsp_cache.has(function):
		_dsp_cache[function] = SoundDspBridge.available(function)
	return _dsp_cache[function]


## Lo que suena con «Escuchar antes» («» si nada).
func previewing() -> String:
	return _previewing if _player.is_playing() else ""


func eq_panel() -> SoundEqPanel:
	return _eq_panel


func tempo_panel() -> SoundTempoPanel:
	return _tempo_panel


func review_panel() -> SoundReviewPanel:
	return _review_panel


func file_panel() -> SoundFilePanel:
	return _file_panel


func wave_view() -> SoundWaveView:
	return _wave


func effects_tabs() -> SoundTabs:
	return _effects_tabs


func side_tabs() -> SoundTabs:
	return _side_tabs


## Onda o Espectro.
func set_view_spectrum(on: bool) -> void:
	_wave.set_spectrum_mode(on)
	_view_spectrum.set_pressed_no_signal(on)
	_view_wave.set_pressed_no_signal(not on)


# --- Revisión: volumen comparado y avisos de calidad (JUG-207) ------------------------------------------

## Archivos de la capa del archivo abierto (vacío si es un archivo suelto).
func layer_files() -> PackedStringArray:
	if not session.belongs_to_definition():
		return PackedStringArray()
	return tuning.files(session.definition, session.layer)


## Este sonido menos la mediana de los otros archivos de su capa (NAN si no se puede comparar todavía).
func layer_difference_db() -> float:
	if _review.is_empty() or _review_version != session.version or not session.belongs_to_definition():
		return NAN
	var median := _analysis.layer_median(layer_files(), session.path)
	if is_nan(median):
		return NAN
	return float(_review["loudness_db"]) - median


## «Igualar al resto de la capa»: sube o baja todo el sonido a la mediana de su capa (sin saturar).
func match_layer() -> bool:
	var difference := layer_difference_db()
	if is_nan(difference) or not session.has_clip():
		show_message("Todavía no se puede comparar con la capa (hace falta otro archivo en la capa y terminar de medir).", false)
		return false
	var gain := -difference
	stop()
	return session.apply_process("Igualar al resto de la capa (%s)" % SoundFileAnalysis.db_text(gain), func(piece: SoundClip) -> SoundClip:
		var out := piece.with_gain(gain, 0, piece.frame_count())
		if out.peak() > SoundVariantMaker.PEAK_CEILING:
			SoundVariantMaker.limit_in_place(out, SoundVariantMaker.PEAK_CEILING)
		return out, true, false, true)


## Lleva el cursor a un aviso de calidad (segundos) y lo deja a la vista.
func go_to_warning(at_s: float) -> void:
	if not session.has_clip():
		return
	var frame := session.clip.seconds_to_frame(at_s)
	session.set_cursor(frame)
	_wave.ensure_visible(session.cursor)
	show_message("Cursor en %s (donde está el aviso). Espacio: oír desde ahí." % SoundEditorSession.seconds_text(at_s))


## Revisa ya el sonido abierto (sin esperar al otro hilo; pruebas y capturas) y los otros de la capa.
func review_now() -> void:
	if _review_task >= 0:
		_finish_review()
	if session.has_clip() and _review_version != session.version:
		_store_review(session.version, SoundFileAnalysis.analyze_clip(session.clip, SoundDspBridge.resolve(&"analyze"), _review_layer()))
	_analysis.wait()
	_refresh_loudness()


## La capa del archivo abierto (0 si es suelto): la revisión la usa para no avisar de más en las colas.
func _review_layer() -> int:
	return session.layer if session.belongs_to_definition() else 0


func _finish_review() -> void:
	WorkerThreadPool.wait_for_task_completion(_review_task)
	_review_task = -1
	_store_review(_review_task_version, _review_result)
	_review_result = null


func _poll_review() -> void:
	if _review_task >= 0:
		if not WorkerThreadPool.is_task_completed(_review_task):
			return
		_finish_review()
	if session.has_clip() and not session.is_busy() and _review_version != session.version and _review_task < 0:
		var clip := session.clip
		var quality := SoundDspBridge.resolve(&"analyze")
		var layer := _review_layer()
		_review_task_version = session.version
		_review_task = WorkerThreadPool.add_task(func() -> void: _review_result = SoundFileAnalysis.analyze_clip(clip, quality, layer), false, "Revisar el sonido")
		_refresh_review_texts(true)


func _store_review(for_version: int, measured: Variant) -> void:
	_review = measured if measured is Dictionary else {}
	_review_version = for_version
	if session.belongs_to_definition():
		_analysis.request(layer_files())
	_refresh_loudness()


func _refresh_loudness() -> void:
	_refresh_review_texts(_review_task >= 0)


func _refresh_review_texts(working: bool) -> void:
	if _review_panel == null:
		return
	if not session.has_clip():
		_review_panel.set_loudness(NAN, 0, "Abrí un sonido para revisarlo.")
		_review_panel.set_warnings([], "")
		_side_tabs.set_title(&"review", "Revisión")
		return
	var others := layer_files()
	var at := others.find(session.path)
	if at >= 0:
		others.remove_at(at)
	var difference := layer_difference_db()
	if not session.belongs_to_definition():
		_review_panel.set_loudness(NAN, 0, "Es un archivo suelto: no tiene capa con qué compararlo. Guardalo en una ficha para comparar.")
	elif others.is_empty():
		_review_panel.set_loudness(NAN, 0, "Es el único archivo de su capa: no hay con qué compararlo.")
	elif is_nan(difference):
		_review_panel.set_loudness(NAN, 0, "Midiendo el volumen de los %d archivos de la capa…" % (others.size() + 1))
	else:
		var far := absf(difference) > SoundFileAnalysis.LOUDNESS_WARN_DB
		_review_panel.set_loudness(difference, others.size(), ("Se aparta más de %d dB del resto de la capa: en el juego se va a notar que esta versión salta. «Igualar al resto de la capa» lo corrige." % roundi(SoundFileAnalysis.LOUDNESS_WARN_DB)) if far
			else "Está dentro de ±%d dB del resto de la capa: bien." % roundi(SoundFileAnalysis.LOUDNESS_WARN_DB))
	var warnings: Array[Dictionary] = []
	var status := ""
	if working or _review_version != session.version:
		status = "Revisando…"
	elif not bool(_review.get("quality", false)):
		status = "Los avisos de calidad todavía no están instalados en el juego (los hace otra parte del proyecto)."
	else:
		warnings.assign(_review.get("warnings", []))
		status = "Sin avisos: no se encontró nada raro." if warnings.is_empty() else ("1 aviso" if warnings.size() == 1 else "%d avisos" % warnings.size())
	_review_panel.set_warnings(warnings, status)
	var serious := SoundFileAnalysis.serious_count(warnings)
	var loud_far := not is_nan(difference) and absf(difference) > SoundFileAnalysis.LOUDNESS_WARN_DB
	var count := serious + (1 if loud_far else 0)
	_side_tabs.set_title(&"review", "Revisión" if count == 0 else "Revisión · %d" % count)
	var tab := _side_tabs.tab_button(&"review")
	if count > 0:
		tab.add_theme_color_override("font_color", DevTheme.DANGER)
		tab.add_theme_color_override("font_hover_color", DevTheme.DANGER)
	else:
		tab.remove_theme_color_override("font_color")
		tab.remove_theme_color_override("font_hover_color")


# --- Este archivo: estrella, nota y versiones anteriores (JUG-207) --------------------------------------

func _refresh_file_panel(force: bool = false) -> void:
	if _file_panel == null:
		return
	var key := "%s|%s|%s" % [session.path, session.is_dirty(), session.belongs_to_definition()]
	if key == _file_key and not force:
		return
	_file_key = key
	if not session.has_clip() or not session.belongs_to_definition():
		_file_panel.set_file(false, false, "", [], "Es un archivo suelto: la estrella, la nota y las versiones anteriores son de los archivos de una ficha." if session.has_clip()
			else "Abrí una grabación de una ficha para ver su estrella, su nota y sus versiones anteriores.")
		return
	var note := tuning.note_of(session.definition, session.path)
	_file_panel.set_file(true, bool(note["star"]), str(note["text"]), tuning.file_history(session.definition, session.path),
		"Hay cambios sin guardar: guardalos («Guardar») o deshacelos antes de volver a otra versión.", not session.is_dirty())


func _on_note_changed(star: bool, text: String) -> void:
	if not session.belongs_to_definition():
		return
	if tuning.set_note(session.definition, session.path, star, text):
		show_message("Guardado: %s%s." % ["con estrella" if star else "sin estrella", (", nota «%s»" % text) if not text.is_empty() else ", sin nota"])
	else:
		show_message(tuning.writer.last_error, false)


## Oye una versión anterior tal como era.
func listen_version(path: String) -> void:
	var clip := SoundWavTools.read_clip(path)
	if clip == null or clip.is_empty():
		show_message("No se pudo leer %s." % path.get_file(), false)
		return
	_wave.highlight = Vector2i.ZERO
	_ab_original = false
	_previewing = "la versión anterior %s" % path.get_file()
	_player.play(clip, 0, clip.frame_count(), false)
	_refresh_transport()
	show_message("Oyendo la versión anterior %s (%s). «Volver a esta versión» la pone en lugar de la de ahora." % [path.get_file(), SoundEditorSession.seconds_text(clip.duration())])


## «Volver a esta versión»: la elegida vuelve a la capa, la de ahora va a la papelera y se abre la devuelta.
func revert_to_version(path: String) -> bool:
	if not session.belongs_to_definition() or session.is_busy():
		return false
	if session.is_dirty():
		show_message("Hay cambios sin guardar: guardalos o deshacelos antes de volver a otra versión.", false)
		return false
	stop()
	var old := session.path
	var result := tuning.revert_to_version(session.definition, session.layer, old, path)
	if result.is_empty():
		show_message(tuning.writer.last_error, false)
		return false
	library_changed.emit()
	session.open_path(result, session.definition, session.layer)
	_after_open()
	show_message("Volviste a la versión %s: ahora es %s; la de antes (%s) quedó en la papelera. Se deshace con «Deshacer» en Ajustar o en la Papelera." % [path.get_file(), result.get_file(), old.get_file()])
	return true


# --- Ráfaga ---------------------------------------------------------------------------------------------

## Busca los golpes con el umbral y la separación de los deslizadores.
func detect_hits() -> int:
	if not session.has_clip():
		return 0
	var count := session.detect_hits(_threshold_slider.value, _gap_slider.value / 1000.0)
	_refresh_pieces()
	if count == 0:
		show_message("No se encontró ningún golpe: bajá el umbral (más sensible) o agregá marcas con doble clic.", false)
	else:
		show_message("Se encontraron %d disparos%s. Revisá las marcas (podés moverlas, borrarlas o agregar) y oí cada trozo en la lista." % [
			count, " en la selección" if session.has_selection() else ""])
	return count


func preview_piece(index: int) -> void:
	var spans := session.segments(_tail_check.button_pressed)
	if index < 0 or index >= spans.size():
		return
	var span := spans[index]
	_wave.highlight = span
	_wave.ensure_visible(span.x)
	_wave.queue_redraw()
	_ab_original = false
	_player.play(session.clip, span.x, span.y, false)
	_refresh_transport()


func _refresh_pieces() -> void:
	if _pieces == null:
		return
	_pieces.clear()
	var spans: Array[Vector2i] = []
	if session.has_clip():
		spans = session.segments(_tail_check.button_pressed)
	for i in spans.size():
		var span := spans[i]
		var a := session.clip.frame_to_seconds(span.x)
		var b := session.clip.frame_to_seconds(span.y)
		_pieces.add_item("%d · %s → %s · %d ms" % [i + 1, SoundEditorSession.seconds_text(a), SoundEditorSession.seconds_text(b), roundi((b - a) * 1000.0)])
	_hits_label.text = "Sin marcas todavía." if session.hits.is_empty() else ("1 marca → 1 trozo" if session.hits.size() == 1 else "%d marcas → %d trozos" % [session.hits.size(), spans.size()])
	_pieces_button.text = "Guardar los trozos en…" if spans.is_empty() else ("Guardar el trozo en…" if spans.size() == 1 else "Guardar %d trozos en…" % spans.size())
	_pieces_button.disabled = spans.is_empty() or not _has_library() or session.is_busy()
	_pieces_button.tooltip_text = "Todavía no hay fichas: creá una en «Ajustar» para guardar los trozos." if not _has_library() \
		else "Elegí la ficha y la capa (cualquiera, no solo la de este archivo): cada trozo queda como una variante nueva (nombres nuevos; nada se pisa). Se deshace con «Deshacer»."


# --- Guardar --------------------------------------------------------------------------------------------

## «Guardar»: reemplaza el archivo de la ficha (el anterior va a _quitados).
func save() -> void:
	if not session.has_clip():
		return
	if not session.belongs_to_definition():
		show_message("Este archivo no es de una ficha: usá «Guardar en…» o «Exportar…» (nunca se pisa el original).", false)
		return
	if not session.is_dirty():
		show_message("No hay cambios para guardar.")
		return
	_player.stop()
	session.save_to_definition(tuning)


## «Guardar en…»: todo el sonido en cualquier ficha y capa (variante nueva o reemplazar un archivo).
func ask_save_variant() -> void:
	_open_target_dialog("variant")


func ask_save_pieces() -> void:
	_open_target_dialog("pieces")


## «Guardar todas en…» de «Crear variantes…».
func ask_save_made() -> void:
	if made_variants.is_empty():
		show_message("Primero apretá «Crear» para hacer las variantes.", false)
		return
	_open_target_dialog("made")


## «Guardar» del diálogo de destino (también lo llaman las pruebas).
func target_confirmed() -> void:
	_destination.confirm()


## Guarda con lo elegido en el diálogo de destino: ficha, capa, archivo a reemplazar y origen.
func _on_destination_chosen(target: SoundEventDefinition, layer: int, replace_path: String, origin: Dictionary) -> void:
	_player.stop()
	match _target_mode:
		"pieces":
			session.save_pieces(tuning, target, layer, origin, _tail_check.button_pressed, _trim_check.button_pressed, _normalize_check.button_pressed)
		"made":
			session.save_clips_to(tuning, made_variants, target, layer, origin, "variante hecha con «Crear variantes» en el editor de audio",
				"", _destination.replace_paths())
		_:
			session.save_as_variant(tuning, target, layer, origin, replace_path)


# --- Crear variantes y probar en el juego (JUG-205) -----------------------------------------------------

## La clase SoundVariantMaker (la escribe otro módulo), o null si todavía no está.
static func variant_maker() -> Script:
	if not ResourceLoader.exists(VARIANT_MAKER_PATH):
		return null
	var script := load(VARIANT_MAKER_PATH) as Script
	if script == null or not script.can_instantiate():
		return null
	for method in script.get_script_method_list():
		if str(method["name"]) == "make":
			return script
	return null


func ask_variants() -> void:
	if not session.has_clip():
		return
	_variants_note.text = "Hace copias parecidas del sonido abierto (cambian un poco el tono, el largo y el timbre) para que cada disparo suene distinto." \
		if variant_maker() != null else "La herramienta de variantes todavía no está instalada en el juego (la hace otra parte del proyecto). Probá de nuevo más tarde."
	_variants_dialog.get_ok_button().disabled = made_variants.is_empty()
	_variants_dialog.popup_centered()


## «Crear»: hace `count` variantes con la intensidad elegida (0..1). Devuelve si pudo empezar.
func make_variants(count: int = -1, strength: float = -1.0, seed_value: int = -1) -> bool:
	var script := variant_maker()
	if script == null or not session.has_clip():
		show_message("La herramienta de variantes todavía no está en el juego: no se hizo nada.", false)
		if _variants_note != null:
			_variants_note.text = "La herramienta de variantes todavía no está instalada en el juego. Probá de nuevo más tarde."
		return false
	var amount := clampi(count if count > 0 else int(_variants_count.value), 2, 10)
	var power := clampf(strength if strength >= 0.0 else float(VARIANT_STRENGTHS[clampi(_variants_strength.selected, 0, VARIANT_STRENGTHS.size() - 1)][1]), 0.0, 1.0)
	var seed_used := seed_value if seed_value >= 0 else int(Time.get_ticks_usec() % 1000000)
	var source := session.clip
	session.run_job("Creando variantes", source.sample_count() * amount, func() -> Variant:
		var maker: Object = script.new()
		var made: Variant = maker.call("make", source, amount, power, seed_used)
		if maker is Node:
			(maker as Node).free()
		return made,
		func(result: Variant) -> void:
			made_variants.clear()
			if result is Array:
				for one: Variant in result:
					if one is SoundClip and not (one as SoundClip).is_empty():
						made_variants.append(one)
			_refresh_variants_list()
			if made_variants.is_empty():
				show_message("La herramienta de variantes no devolvió ningún sonido.", false)
			else:
				show_message("%d variantes listas: clic en cada una para oírla; «Guardar todas en…» las agrega a una ficha." % made_variants.size()))
	return true


func preview_variant(index: int) -> void:
	if index < 0 or index >= made_variants.size():
		return
	_ab_original = false
	_player.play(made_variants[index], 0, made_variants[index].frame_count(), false)
	_refresh_transport()


func _refresh_variants_list() -> void:
	if _variants_list == null:
		return
	_variants_list.clear()
	for i in made_variants.size():
		_variants_list.add_item("Variante %d · %s" % [i + 1, SoundEditorSession.seconds_text(made_variants[i].duration())])
	_variants_dialog.get_ok_button().disabled = made_variants.is_empty()


func ask_audition() -> void:
	if session.has_clip():
		_audition_dialog.popup_centered()


## «Probar en el juego»: avisa con `audition_requested` (la interfaz lo pasa al laboratorio).
func audition(distance_m: float = -1.0, place: StringName = &"") -> void:
	if not session.has_clip():
		return
	var meters := distance_m if distance_m > 0.0 else float(AUDITION_DISTANCES[clampi(_audition_distance.selected, 0, AUDITION_DISTANCES.size() - 1)])
	var where: StringName = place if place != &"" else AUDITION_PLACES[clampi(_audition_place.selected, 0, AUDITION_PLACES.size() - 1)][0]
	_player.stop()
	audition_requested.emit(session.clip, audition_layer(), meters, where)


## La capa del archivo abierto como nombre corto (`&"main"`, `&"tail"`…); un archivo suelto, `&"main"`.
func audition_layer() -> StringName:
	var layer := session.layer if session.belongs_to_definition() and session.layer != 0 else SoundEventDefinition.LAYER_MAIN
	return StringName(str(SoundEventDefinition.LAYER_FOLDERS[layer][0]))


static func place_text(place: StringName) -> String:
	for info: Array in AUDITION_PLACES:
		if info[0] == place:
			return str(info[1]).to_lower()
	return str(place)


func ask_export() -> void:
	if session.has_clip():
		_export_options.popup_centered()


## Exporta a `path` con la profundidad elegida (16, 24 o 32 bits).
func export_to(path: String) -> void:
	var bits: int = SoundWavTools.EXPORT_BITS.keys()[clampi(_export_bits.selected, 0, SoundWavTools.EXPORT_BITS.size() - 1)]
	var target := path if path.get_extension().to_lower() == "wav" else path + ".wav"
	session.export_to(tuning.writer, target, bits)


# --- Construcción ---------------------------------------------------------------------------------------

func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.name = "EditorHeader"
	row.add_theme_constant_override("separation", 8)
	var icon := EditorIcon.make("wave", 20)
	icon.color = DevTheme.ACCENT
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var title := Label.new()
	title.text = "Editor de audio"
	title.theme_type_variation = &"BarTitleLabel"
	row.add_child(title)
	row.add_child(VSeparator.new())
	_file_label = Label.new()
	_file_label.name = "EditorFile"
	_file_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_label.clip_text = true
	_file_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_file_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_file_label)
	_format_chip = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_format_chip.name = "EditorFormat"
	_format_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_format_chip)
	_state_chip = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_state_chip.name = "EditorState"
	_state_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_state_chip)
	row.add_child(VSeparator.new())
	row.add_child(_button("Abrir archivo…", _ask_open, "Abre un WAV, Ogg o MP3 de tu computadora para editarlo. El original no se toca.\nPara editar una grabación de una ficha: página Ajustar → «Editar…» en el archivo."))
	_save_button = _button("Guardar · Ctrl+S", save, "")
	_save_button.name = "SaveEditButton"
	DevTheme.accent_button(_save_button)
	row.add_child(_save_button)
	_variant_button = _button("Guardar en…", ask_save_variant, "")
	_variant_button.name = "SaveVariantButton"
	row.add_child(_variant_button)
	_export_button = _button("Exportar…", ask_export, "Guarda una copia como WAV en cualquier carpeta de tu computadora.\nOgg y MP3: Godot no trae cómo crearlos (solo leerlos).")
	_export_button.name = "ExportButton"
	row.add_child(_export_button)
	row.add_child(VSeparator.new())
	_variants_button = _button("Crear variantes…", ask_variants, "Hace de 2 a 10 copias parecidas del sonido (un poco distintas) para que no suene siempre igual. Las oís y elegís dónde guardarlas.")
	_variants_button.name = "VariantsButton"
	row.add_child(_variants_button)
	_audition_button = _button("Probar en el juego…", ask_audition, "Lo hace sonar en el mundo del laboratorio, a la distancia y en el lugar que elijas (campo abierto, adentro de una casa o detrás de casas), sin guardarlo.")
	_audition_button.name = "AuditionButton"
	row.add_child(_audition_button)
	return row


func _build_toolbar() -> Control:
	var row := HBoxContainer.new()
	row.name = "EditorToolbar"
	row.add_theme_constant_override("separation", 6)
	_play_button = _button("Oír · Espacio", toggle_play, "Oye la selección; sin selección, desde el cursor hasta el final. Otra vez: parar.")
	_play_button.name = "PlayButton"
	_play_button.custom_minimum_size = Vector2(130, 0)
	row.add_child(_play_button)
	var from_start := _button("Desde el principio", play_from_start, "Oye todo el archivo desde el principio")
	from_start.name = "PlayAllButton"
	_edit_buttons["play_all"] = from_start
	row.add_child(from_start)
	_loop_button = _button("Bucle", _on_loop_toggled, "Repite la selección sin parar (para escuchar un corte). También: Mayús+Espacio.")
	_loop_button.name = "LoopButton"
	_loop_button.toggle_mode = true
	_edit_buttons["loop"] = _loop_button
	row.add_child(_loop_button)
	_ab_button = _button("A/B · O: comparar", ab_toggle, "Comparar: pasa de lo editado al original abierto (y al revés) desde el mismo punto, para oír qué cambió (tecla O).")
	_ab_button.name = "CompareButton"
	_ab_button.custom_minimum_size = Vector2(190, 0)
	_edit_buttons["compare"] = _ab_button
	row.add_child(_ab_button)
	var volume_label := DevTheme.dim(Label.new())
	volume_label.text = "Volumen"
	volume_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(volume_label)
	var volume := HSlider.new()
	volume.name = "ListenVolume"
	volume.min_value = -30.0
	volume.max_value = 6.0
	volume.step = 1.0
	volume.value = 0.0
	volume.custom_minimum_size = Vector2(110, 0)
	volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	volume.focus_mode = Control.FOCUS_NONE
	volume.tooltip_text = "Volumen para escuchar acá (no cambia el archivo)"
	_style_slider(volume)
	row.add_child(volume)
	_volume_value = Label.new()
	_volume_value.custom_minimum_size = Vector2(48, 0)
	_volume_value.text = "0 dB"
	row.add_child(_volume_value)
	volume.value_changed.connect(func(value: float) -> void:
		_player.volume_db = value
		_volume_value.text = "%+d dB" % roundi(value) if absf(value) > 0.1 else "0 dB")
	row.add_child(VSeparator.new())
	for info: Array in [["cut", "Cortar", "Quita la selección y la guarda para pegar (Ctrl+X)"],
			["copy", "Copiar", "Guarda la selección para pegarla en otro lugar o en otro archivo (Ctrl+C)"],
			["paste", "Pegar", "Pega lo copiado en el cursor, o en lugar de la selección (Ctrl+V)"],
			["delete", "Borrar", "Quita la selección (Supr)"],
			["undo", "Deshacer", "Vuelve atrás el último cambio (Ctrl+Z). Recuerda los últimos %d." % SoundEditorSession.MAX_HISTORY],
			["redo", "Rehacer", "Vuelve a hacer lo deshecho (Ctrl+Y)"],
			["trim", "Recortar a la selección", "Deja solo la selección y quita todo lo demás (Ctrl+T)"]]:
		var action := str(info[0])
		if action == "undo":
			row.add_child(VSeparator.new())
		var button := _button(str(info[1]), func() -> void: _do_edit(action), str(info[2]))
		button.name = "Edit_" + action
		_edit_buttons[action] = button
		row.add_child(button)
	return row


func _build_empty_state() -> Control:
	var center := CenterContainer.new()
	center.name = "EmptyState"
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var title := Label.new()
	title.text = "Abrí un sonido para editarlo"
	title.theme_type_variation = &"CardTitleLabel"
	column.add_child(title)
	var text := _hint("Para una grabación de una ficha: página «Ajustar» → «Editar…» en el archivo; al guardar, la versión editada la reemplaza y la anterior queda en _quitados.\nPara cualquier otro archivo (WAV, Ogg o MP3) de tu computadora: «Abrir archivo…». El original nunca se toca.")
	text.custom_minimum_size = Vector2(480, 0)
	column.add_child(text)
	var open := _button("Abrir archivo…", _ask_open, "Elegí un WAV, Ogg o MP3")
	open.theme_type_variation = &"HeroButton"
	column.add_child(open)
	return center


func _build_info_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "EditorInfo"
	row.add_theme_constant_override("separation", 8)
	_info_label = Label.new()
	_info_label.name = "EditorInfoText"
	_info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_label.clip_text = true
	_info_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info_label.add_theme_font_size_override("font_size", 12)
	row.add_child(_info_label)
	_peak_chip = DevTheme.chip(Label.new(), DevTheme.TEXT_DIM)
	_peak_chip.name = "PeakChip"
	_peak_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_peak_chip.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_peak_chip)
	row.add_child(VSeparator.new())
	var view_label := DevTheme.dim(Label.new())
	view_label.text = "Ver"
	view_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(view_label)
	var view_group := ButtonGroup.new()
	_view_wave = _button("Onda", func() -> void: set_view_spectrum(false), "La forma de onda: qué tan fuerte suena en cada momento.")
	_view_wave.name = "ViewWave"
	_view_spectrum = _button("Espectro", func() -> void: set_view_spectrum(true), "El espectro: qué tan fuerte suena cada frecuencia en cada momento (lo grave abajo, lo agudo arriba; más claro = más fuerte). Sirve para ver zumbidos, siseo o un golpe sin graves.")
	_view_spectrum.name = "ViewSpectrum"
	for toggle: Button in [_view_wave, _view_spectrum]:
		toggle.toggle_mode = true
		toggle.button_group = view_group
		row.add_child(toggle)
	_view_wave.set_pressed_no_signal(true)
	row.add_child(VSeparator.new())
	var zoom_label := DevTheme.dim(Label.new())
	zoom_label.text = "Zoom"
	zoom_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(zoom_label)
	row.add_child(_button("Acercar", func() -> void: _wave.zoom(1.0 / SoundWaveView.ZOOM_STEP), "Ver más de cerca (rueda del mouse, Ctrl+1)"))
	row.add_child(_button("Alejar", func() -> void: _wave.zoom(SoundWaveView.ZOOM_STEP), "Ver más de lejos (rueda del mouse, Ctrl+3)"))
	row.add_child(_button("Ver todo", func() -> void: _wave.fit_all(), "Todo el archivo en la ventana (Ctrl+F)"))
	var to_selection := _button("Ver la selección", _zoom_selection, "La selección ocupa la ventana (Ctrl+E)")
	to_selection.name = "ZoomSelection"
	_edit_buttons["zoom_selection"] = to_selection
	row.add_child(to_selection)
	return row


func _build_bottom() -> Control:
	var row := HBoxContainer.new()
	row.name = "EditorBottom"
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(0, 300)
	var left := _card("EffectsPanel")
	left.size_flags_stretch_ratio = 0.85
	_effects_tabs = SoundTabs.new()
	_effects_tabs.name = "EffectsTabs"
	left.get_child(0).add_child(_effects_tabs)
	_effects_tabs.add_page(&"effects", "Efectos", _build_effects(), "Ganancia, fundidos, silencio, al revés, velocidad… sobre la selección o todo.")
	_eq_panel = SoundEqPanel.new()
	_eq_panel.preview_requested.connect(func() -> void: equalize(false))
	_eq_panel.apply_requested.connect(func() -> void: equalize(true))
	_effects_tabs.add_page(&"eq", "Ecualizador", _eq_panel, "Graves, medios y agudos; cortar graves o agudos.")
	_tempo_panel = SoundTempoPanel.new()
	_tempo_panel.preview_requested.connect(func(kind: StringName) -> void: change_tempo(kind, false))
	_tempo_panel.apply_requested.connect(func(kind: StringName) -> void: change_tempo(kind, true))
	_effects_tabs.add_page(&"tempo", "Velocidad y tono", _tempo_panel, "Cambiar la velocidad sin cambiar el tono, o el tono sin cambiar el largo.")
	row.add_child(left)
	var right := _card("BurstPanel")
	_side_tabs = SoundTabs.new()
	_side_tabs.name = "SideTabs"
	right.get_child(0).add_child(_side_tabs)
	_side_tabs.add_page(&"burst", "Cortar ráfaga", _build_burst(), "Una grabación con varios disparos: marcar cada golpe y guardarlos como variantes.")
	_review_panel = SoundReviewPanel.new()
	_review_panel.warning_chosen.connect(go_to_warning)
	_review_panel.match_requested.connect(func() -> void: match_layer())
	_side_tabs.add_page(&"review", "Revisión", _review_panel, "Volumen comparado con el resto de la capa y avisos de calidad.")
	_file_panel = SoundFilePanel.new()
	_file_panel.note_changed.connect(_on_note_changed)
	_file_panel.listen_requested.connect(listen_version)
	_file_panel.revert_requested.connect(func(path: String) -> void: revert_to_version(path))
	_side_tabs.add_page(&"file", "Este archivo", _file_panel, "Estrella, nota y versiones anteriores del archivo abierto.")
	row.add_child(right)
	return row


func _build_effects() -> Control:
	var column := VBoxContainer.new()
	column.name = "EffectsPage"
	column.add_theme_constant_override("separation", 6)
	var panel := column
	column.add_child(_hint("Se aplican a la selección; sin selección, a todo el archivo. Se deshacen con Ctrl+Z. El botón del parlante escucha antes cómo queda, sin cambiar nada."))
	var grid := GridContainer.new()
	grid.name = "EffectsGrid"
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	_gain_spin = _spin(-48.0, 48.0, 0.5, 3.0, " dB")
	_normalize_spin = _spin(-24.0, 0.0, 0.5, -1.0, " dB")
	_silence_spin = _spin(0.01, 30.0, 0.01, 0.5, " s")
	_speed_spin = _spin(SoundClip.MIN_SPEED * 100.0, SoundClip.MAX_SPEED * 100.0, 1.0, 110.0, " %")
	var spins := {"gain": _gain_spin, "normalize": _normalize_spin, "insert_silence": _silence_spin, "speed": _speed_spin}
	for effect: String in ["gain", "normalize", "fade_in", "fade_out", "silence", "reverse", "insert_silence", "speed", "trim", "mono"]:
		var info: Array = SoundClip.EFFECTS[effect]
		var button := _button(str(info[0]) if effect != "trim" else "Quitar silencio de los bordes", func() -> void: apply_effect(effect), str(info[1]))
		button.name = "Effect_" + effect
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(button)
		_edit_buttons["effect_" + effect] = button
		if spins.has(effect):
			var spin: SpinBox = spins[effect]
			spin.tooltip_text = str(info[1])
			grid.add_child(spin)
		else:
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(96, 0)
			grid.add_child(spacer)
		if effect == "insert_silence":
			var empty := Control.new()
			empty.custom_minimum_size = Vector2(36, 0)
			grid.add_child(empty)
		else:
			var listen := _icon_button("speaker", func() -> void: preview_effect(effect),
				"Escuchar antes: oye cómo queda la selección (o todo) con «%s», sin cambiar nada. Si te gusta, apretá el botón del efecto." % (str(info[0]) if effect != "trim" else "Quitar silencio de los bordes"))
			listen.name = "Preview_" + effect
			_preview_buttons[effect] = listen
			grid.add_child(listen)
	return panel


func _build_burst() -> Control:
	var column := VBoxContainer.new()
	column.name = "BurstPage"
	column.add_theme_constant_override("separation", 6)
	var panel := column
	column.add_child(_hint("Para una grabación con varios disparos seguidos: marca cada golpe y guarda cada uno como una variante distinta de la ficha (así no suenan todos iguales)."))
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(split)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	split.add_child(left)
	var threshold := _slider_row("Umbral", -48.0, -3.0, 1.0, SoundHitDetector.DEFAULT_THRESHOLD_DB,
		"Qué tan fuerte tiene que ser un golpe, respecto del más fuerte del archivo. Más bajo (-35 dB) encuentra golpes más suaves; más alto, solo los fuertes.")
	_threshold_slider = threshold[0]
	_threshold_value = threshold[1]
	left.add_child(threshold[2])
	var gap := _slider_row("Separación mínima", 20.0, 1000.0, 5.0, SoundHitDetector.DEFAULT_MIN_GAP_S * 1000.0,
		"Dos disparos nunca están más cerca que esto. Un fusil automático dispara cada 60 a 100 ms; subilo si encuentra golpes de más (ecos).")
	_gap_slider = gap[0]
	_gap_value = gap[1]
	left.add_child(gap[2])
	_threshold_slider.value_changed.connect(func(value: float) -> void: _threshold_value.text = "%d dB" % roundi(value))
	_gap_slider.value_changed.connect(func(value: float) -> void: _gap_value.text = "%d ms" % roundi(value))
	_threshold_value.text = "%d dB" % roundi(_threshold_slider.value)
	_gap_value.text = "%d ms" % roundi(_gap_slider.value)
	var find_row := HBoxContainer.new()
	var find := _button("Buscar disparos", func() -> void: detect_hits(), "Busca los golpes en todo el archivo (o en la selección) y pone una marca en cada uno. Reemplaza las marcas de antes.")
	find.name = "DetectButton"
	_edit_buttons["detect"] = find
	DevTheme.accent_button(find)
	find_row.add_child(find)
	_hits_label = DevTheme.dim(Label.new())
	_hits_label.name = "HitsLabel"
	_hits_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	find_row.add_child(_hits_label)
	left.add_child(find_row)
	_tail_check = _check("Con la cola de cada disparo", true, "Marcado: cada trozo sigue hasta el disparo siguiente (con su eco). Sin marcar: termina cuando el golpe se apaga (baja 30 dB).")
	_tail_check.name = "TailCheck"
	_tail_check.toggled.connect(func(_on: bool) -> void: _refresh_pieces())
	left.add_child(_tail_check)
	_trim_check = _check("Quitar el silencio del principio", true, "Cada trozo empieza justo en el golpe (deja 1 ms antes).")
	left.add_child(_trim_check)
	_normalize_check = _check("Igualar volumen (pico a -1 dB)", false, "Todos los trozos con el mismo pico. Sin marcar quedan como en la grabación (unos más fuertes que otros, como en la realidad).")
	left.add_child(_normalize_check)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	split.add_child(right)
	var list_title := DevTheme.dim(Label.new())
	list_title.text = "Trozos (clic: oír)"
	list_title.add_theme_font_size_override("font_size", 12)
	right.add_child(list_title)
	_pieces = ItemList.new()
	_pieces.name = "PiecesList"
	_pieces.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pieces.custom_minimum_size = Vector2(0, 90)
	_pieces.focus_mode = Control.FOCUS_NONE
	_pieces.item_selected.connect(preview_piece)
	right.add_child(_pieces)
	var marks_hint := _hint("Marcas: doble clic agrega · arrastrar mueve · clic derecho borra · Ctrl+B agrega en el cursor.")
	marks_hint.add_theme_font_size_override("font_size", 11)
	right.add_child(marks_hint)
	_pieces_button = _button("Guardar los trozos como variantes…", ask_save_pieces, "")
	_pieces_button.name = "SavePiecesButton"
	DevTheme.accent_button(_pieces_button)
	right.add_child(_pieces_button)
	return panel


func _build_dialogs() -> void:
	_open_dialog = FileDialog.new()
	_open_dialog.name = "OpenDialog"
	_open_dialog.title = "Abrir un sonido para editar"
	_open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_open_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_open_dialog.filters = PackedStringArray([AUDIO_FILTER])
	_open_dialog.use_native_dialog = true
	_open_dialog.file_selected.connect(func(path: String) -> void:
		_last_dir = path.get_base_dir()
		open_file(path))
	add_child(_open_dialog)
	_export_dialog = FileDialog.new()
	_export_dialog.name = "ExportDialog"
	_export_dialog.title = "Exportar como WAV"
	_export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_dialog.filters = PackedStringArray(["*.wav ; WAV"])
	_export_dialog.use_native_dialog = true
	_export_dialog.file_selected.connect(func(path: String) -> void:
		_last_dir = path.get_base_dir()
		export_to(path))
	add_child(_export_dialog)
	# Antes del diálogo de Windows: el formato y la aclaración de Ogg/MP3.
	_export_options = ConfirmationDialog.new()
	_export_options.name = "ExportOptions"
	_export_options.title = "Exportar"
	_export_options.ok_button_text = "Elegir dónde guardar…"
	_export_options.cancel_button_text = "Cancelar"
	_export_options.theme = DevTheme.shared()
	var export_column := VBoxContainer.new()
	export_column.custom_minimum_size = Vector2(440, 0)
	export_column.add_child(_label("Formato"))
	_export_bits = OptionButton.new()
	_export_bits.name = "ExportBits"
	for bits: int in SoundWavTools.EXPORT_BITS:
		_export_bits.add_item(str(SoundWavTools.EXPORT_BITS[bits]))
	export_column.add_child(_export_bits)
	var note := _hint("Ogg y MP3: Godot sabe abrirlos pero no crearlos. Exportá WAV y, si necesitás Ogg o MP3, convertilo con otro programa (por ejemplo Audacity). Si el archivo ya existe, el viejo queda como «(respaldo …)» en la misma carpeta.")
	note.custom_minimum_size = Vector2(440, 0)
	export_column.add_child(note)
	_export_options.add_child(export_column)
	_export_options.confirmed.connect(func() -> void:
		if not _last_dir.is_empty():
			_export_dialog.current_dir = _last_dir
		_export_dialog.current_file = (session.path.get_file().get_basename() if not session.path.is_empty() else "sonido") + "_editado.wav"
		_export_dialog.popup_centered_ratio(0.6))
	add_child(_export_options)
	_build_target_dialog()
	_discard_dialog = ConfirmationDialog.new()
	_discard_dialog.name = "DiscardDialog"
	_discard_dialog.title = "Hay cambios sin guardar"
	_discard_dialog.dialog_text = "El sonido abierto tiene cambios sin guardar. Si abrís otro, se pierden.\nPara conservarlos: «Cancelar» y después «Guardar» o «Exportar…»."
	_discard_dialog.ok_button_text = "Abrir sin guardar"
	_discard_dialog.cancel_button_text = "Cancelar"
	_discard_dialog.theme = DevTheme.shared()
	_discard_dialog.confirmed.connect(func() -> void:
		var action := _pending_open
		_pending_open = Callable()
		if action.is_valid():
			action.call())
	add_child(_discard_dialog)


func _build_target_dialog() -> void:
	_destination = SoundDestinationDialog.new()
	add_child(_destination)
	_destination.setup(tuning)
	_destination.name = "TargetDialog"
	_destination.chosen.connect(_on_destination_chosen)
	_build_variants_dialog()
	_build_audition_dialog()


func _build_variants_dialog() -> void:
	_variants_dialog = ConfirmationDialog.new()
	_variants_dialog.name = "VariantsDialog"
	_variants_dialog.title = "Crear variantes"
	_variants_dialog.ok_button_text = "Guardar todas en…"
	_variants_dialog.cancel_button_text = "Cerrar"
	_variants_dialog.theme = DevTheme.shared()
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(460, 0)
	column.add_theme_constant_override("separation", 6)
	_variants_note = _hint("")
	_variants_note.custom_minimum_size = Vector2(460, 0)
	column.add_child(_variants_note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_label("Cuántas"))
	_variants_count = _spin(2.0, 10.0, 1.0, 4.0, "")
	_variants_count.name = "VariantsCount"
	_variants_count.tooltip_text = "De 2 a 10 variantes."
	row.add_child(_variants_count)
	row.add_child(_label("Cuánto cambian"))
	_variants_strength = OptionButton.new()
	_variants_strength.name = "VariantsStrength"
	for info: Array in VARIANT_STRENGTHS:
		_variants_strength.add_item(str(info[0]))
	_variants_strength.select(1)
	_variants_strength.tooltip_text = "Suave: casi iguales. Fuerte: se nota que son distintas."
	row.add_child(_variants_strength)
	var make := _button("Crear", func() -> void: make_variants(), "Hace las variantes del sonido abierto (no guarda nada todavía).")
	make.name = "VariantsMake"
	DevTheme.accent_button(make)
	row.add_child(make)
	column.add_child(row)
	var list_title := DevTheme.dim(Label.new())
	list_title.text = "Variantes (clic: oír)"
	column.add_child(list_title)
	_variants_list = ItemList.new()
	_variants_list.name = "VariantsList"
	_variants_list.custom_minimum_size = Vector2(0, 150)
	_variants_list.focus_mode = Control.FOCUS_NONE
	_variants_list.item_selected.connect(preview_variant)
	column.add_child(_variants_list)
	_variants_dialog.add_child(column)
	_variants_dialog.get_ok_button().disabled = true
	# «Guardar todas en…» no cierra solo: abre el diálogo de destino.
	_variants_dialog.confirmed.connect(ask_save_made)
	add_child(_variants_dialog)


func _build_audition_dialog() -> void:
	_audition_dialog = ConfirmationDialog.new()
	_audition_dialog.name = "AuditionDialog"
	_audition_dialog.title = "Probar en el juego"
	_audition_dialog.ok_button_text = "Hacerlo sonar"
	_audition_dialog.cancel_button_text = "Cerrar"
	_audition_dialog.theme = DevTheme.shared()
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(420, 0)
	column.add_theme_constant_override("separation", 6)
	var note := _hint("Suena en el mundo del laboratorio como en la partida (con su demora, lejanía, eco y paredes), tal como está ahora en el editor: no hace falta guardarlo.")
	note.custom_minimum_size = Vector2(420, 0)
	column.add_child(note)
	column.add_child(_label("Distancia"))
	_audition_distance = OptionButton.new()
	_audition_distance.name = "AuditionDistance"
	for meters in AUDITION_DISTANCES:
		_audition_distance.add_item("%d m" % meters)
	_audition_distance.select(2)
	column.add_child(_audition_distance)
	column.add_child(_label("Lugar"))
	_audition_place = OptionButton.new()
	_audition_place.name = "AuditionPlace"
	for info: Array in AUDITION_PLACES:
		_audition_place.add_item(str(info[1]))
	column.add_child(_audition_place)
	_audition_dialog.add_child(column)
	_audition_dialog.confirmed.connect(func() -> void: audition())
	add_child(_audition_dialog)


## Diálogo de destino: propone la ficha y la capa del archivo abierto (o la elegida en «Probar» y la
## principal) y hereda su origen. Se puede elegir cualquier otra ficha y capa.
func _open_target_dialog(mode: String) -> void:
	if not session.has_clip() or not _has_library():
		show_message("Todavía no hay fichas donde guardar: creá una en «Ajustar» → «Crear ficha con una grabación…».", false)
		return
	_target_mode = mode
	var count := 1
	var title_text := "Guardar en…"
	var info := "Todo el sonido se guarda en la ficha y la capa que elijas (puede ser otra ficha). El archivo abierto no cambia."
	match mode:
		"pieces":
			count = session.segments(_tail_check.button_pressed).size()
			title_text = "Guardar %d trozos en…" % count
			info = "Cada trozo queda como un archivo nuevo de la capa elegida, con un fundido corto al final. Nada se pisa."
		"made":
			count = made_variants.size()
			title_text = "Guardar %d variantes en…" % count
			info = "Cada variante queda como un archivo nuevo de la capa elegida, o reemplaza a los de la capa por orden (los reemplazados van a la papelera)."
	var preferred := session.layer if session.belongs_to_definition() else SoundEventDefinition.LAYER_MAIN
	var names := PackedStringArray()
	for i in count:
		names.append("variante %d" % (i + 1) if mode == "made" else ("trozo %d" % (i + 1) if mode == "pieces" else "el sonido editado"))
	# JUG-213: las variantes hechas también pueden reemplazar varios archivos (emparejados por orden).
	_destination.ask(title_text, info, count, session.source_origin(tuning.writer), save_target(), preferred, mode == "variant" or mode == "made", names)


func target_dialog() -> SoundDestinationDialog:
	return _destination


func variants_dialog() -> ConfirmationDialog:
	return _variants_dialog


func audition_dialog() -> ConfirmationDialog:
	return _audition_dialog


func _has_library() -> bool:
	return tuning != null and not tuning.all_definitions().is_empty()


func _ask_open() -> void:
	if not _last_dir.is_empty():
		_open_dialog.current_dir = _last_dir
	_open_dialog.popup_centered_ratio(0.6)


func _ask_discard(action: Callable) -> void:
	_pending_open = action
	_discard_dialog.popup_centered()


# --- Actualización --------------------------------------------------------------------------------------

func _refresh() -> void:
	if _wave == null:
		return
	var has := session.has_clip()
	var busy := session.is_busy()
	_empty.visible = not has and not busy
	_wave.visible = has
	if session.version != _last_version or session.hits != _last_hits:
		_last_version = session.version
		_last_hits = session.hits.duplicate()
		if has and _wave.frames_per_px * _wave.wave_width() > session.clip.frame_count() * 4.0:
			_wave.fit_all()
		_refresh_pieces()
	if has:
		_file_label.text = (session.path.get_file() if not session.path.is_empty() else "sonido sin archivo") + \
			(" · %s (%s)" % [_definition_name(session.definition), SoundEventDefinition.LAYER_TEXT[session.layer]] if session.belongs_to_definition() else " · archivo suelto")
		_file_label.tooltip_text = "%s\n%s" % [session.path, ("Ficha «%s», capa %s" % [_definition_name(session.definition), SoundEventDefinition.LAYER_TEXT[session.layer]]) if session.belongs_to_definition() else "Archivo suelto (no es de una ficha)"]
		_format_chip.text = "%s · %s Hz · %s" % ["estéreo" if session.clip.is_stereo() else "mono", _thousands(session.clip.rate), SoundEditorSession.seconds_text(session.clip.duration())]
		_format_chip.visible = true
	else:
		_file_label.text = "Ningún sonido abierto"
		_file_label.tooltip_text = ""
		_format_chip.visible = false
	if busy:
		_set_state("%s…" % session.busy, DevTheme.ACCENT)
	elif session.is_dirty():
		_set_state("cambios sin guardar", DevTheme.ACCENT)
	else:
		_set_state("sin cambios", DevTheme.TEXT_DIM)
	_state_chip.visible = has or busy
	var selected := session.has_selection()
	_save_button.disabled = not has or busy or not session.belongs_to_definition() or not session.is_dirty()
	_save_button.tooltip_text = "La versión editada reemplaza al archivo de la ficha; el anterior queda en la carpeta _quitados (se deshace en Ajustar con «Deshacer»)." if session.belongs_to_definition() \
		else "Solo para grabaciones de una ficha (abrilas con «Editar…» en Ajustar). Este archivo: «Guardar en…» o «Exportar…»."
	_variant_button.disabled = not has or busy or not _has_library()
	_variant_button.tooltip_text = "Guarda todo el sonido en la ficha y la capa que elijas (cualquiera, también otra ficha): como variante nueva o en lugar de un archivo (el viejo va a la papelera). El archivo abierto no cambia." if _has_library() \
		else "Todavía no hay fichas: creá una en «Ajustar» para guardar ahí."
	_export_button.disabled = not has or busy
	_variants_button.disabled = not has or busy
	_audition_button.disabled = not has or busy
	for action: String in _edit_buttons:
		var button: Button = _edit_buttons[action]
		var enabled := has and not busy
		match action:
			"cut", "copy", "delete", "trim", "zoom_selection":
				enabled = enabled and selected
			"paste":
				enabled = enabled and SoundEditorSession.clipboard != null
			"undo":
				enabled = enabled and session.can_undo()
				button.tooltip_text = "Deshacer: %s (Ctrl+Z)" % session.undo_text() if session.can_undo() else "No hay nada para deshacer (Ctrl+Z)"
			"redo":
				enabled = enabled and session.can_redo()
				button.tooltip_text = "Rehacer: %s (Ctrl+Y)" % session.redo_text() if session.can_redo() else "No hay nada para rehacer (Ctrl+Y)"
		button.disabled = not enabled
	for effect: String in _preview_buttons:
		(_preview_buttons[effect] as Button).disabled = not has or busy
	if _eq_panel != null:
		var why := "Abrí un sonido primero." if not has else ("Esperá: %s…" % session.busy if busy else "")
		_eq_panel.set_enabled(has and not busy, why if why != "" else ("" if _dsp(&"equalize") else "El ecualizador todavía no está instalado (lo hace otra parte del proyecto)."))
		_tempo_panel.set_enabled(has and not busy, why if why != "" else ("" if _dsp(&"time_stretch") else "Estas herramientas todavía no están instaladas (las hace otra parte del proyecto)."))
	_view_wave.disabled = not has
	_view_spectrum.disabled = not has
	if _review_panel != null:
		_review_panel.set_match_enabled(has and not busy)
	_refresh_file_panel()
	_refresh_info()
	_refresh_transport()
	_sync_scroll()
	if _pieces_button != null:
		_pieces_button.disabled = session.segments(true).is_empty() or not _has_library() or busy


func _refresh_info() -> void:
	if not session.has_clip():
		_info_label.text = ""
		_peak_chip.visible = false
		return
	var clip := session.clip
	var parts := PackedStringArray()
	if session.has_selection():
		parts.append("Selección: %s → %s (%s)" % [SoundEditorSession.seconds_text(clip.frame_to_seconds(session.sel_from)),
			SoundEditorSession.seconds_text(clip.frame_to_seconds(session.sel_to)), SoundEditorSession.seconds_text(clip.frame_to_seconds(session.sel_to - session.sel_from))])
	else:
		parts.append("Cursor: %s" % SoundEditorSession.seconds_text(clip.frame_to_seconds(session.cursor)))
	parts.append("Largo: %s" % SoundEditorSession.seconds_text(clip.duration()))
	if not session.hits.is_empty():
		parts.append("%d marcas" % session.hits.size())
	_info_label.text = "   ·   ".join(parts)
	var from := session.sel_from if session.has_selection() else 0
	var to := session.sel_to if session.has_selection() else -1
	# Con los bloques de SoundPeaks: no recorre todo el archivo en cada movimiento del mouse.
	var top := session.peaks.peak_of(from, to if to >= 0 else clip.frame_count())
	var clipped := top >= 0.9999
	var where := "de la selección" if session.has_selection() else ""
	_peak_chip.visible = true
	if clipped:
		_peak_chip.text = "Satura: pico %s %s" % [_db_text(top), where]
		DevTheme.chip(_peak_chip, DevTheme.DANGER)
		_peak_chip.tooltip_text = "Hay muestras en el máximo o más: al guardar se recortan y suena áspero.\nBajá la ganancia o usá «Normalizar» (-1 dB)."
	else:
		_peak_chip.text = ("Pico %s %s" % [_db_text(top), where]).strip_edges()
		DevTheme.chip(_peak_chip, DevTheme.TEXT_DIM)
		_peak_chip.tooltip_text = "El punto más fuerte. 0 dB es el máximo: lo que pasa de ahí se recorta (satura)."


func _refresh_transport() -> void:
	if _play_button == null:
		return
	_play_button.text = "Parar · Espacio" if _player.is_playing() else "Oír · Espacio"
	_play_button.disabled = not session.has_clip()
	if _ab_button != null:
		_ab_button.text = "A/B · O: oyendo original" if hearing_original() else "A/B · O: comparar"
		if hearing_original():
			DevTheme.accent_button(_ab_button)
		else:
			for style: StringName in [&"normal", &"hover", &"pressed"]:
				_ab_button.remove_theme_stylebox_override(style)
			for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
				_ab_button.remove_theme_color_override(color)


func _sync_scroll() -> void:
	if _scroll == null or _wave == null:
		return
	_scroll_quiet = true
	var total := float(_wave.total_frames())
	_scroll.max_value = maxf(total, 1.0)
	_scroll.page = minf(_wave.visible_frames(), _scroll.max_value)
	_scroll.value = _wave.view_start
	_scroll.visible = total > _wave.visible_frames() + 1.0
	_scroll_quiet = false


func _set_state(text: String, color: Color) -> void:
	_state_chip.text = text
	DevTheme.chip(_state_chip, color)


func _target_title() -> String:
	var target := save_target()
	if target == null:
		return ""
	return _definition_name(target)


static func _definition_name(definition: SoundEventDefinition) -> String:
	if definition == null:
		return ""
	return definition.display_name if not definition.display_name.is_empty() else definition.event_id


static func _db_text(value: float) -> String:
	if value <= 0.00001:
		return "silencio"
	return ("%+.1f dB" % linear_to_db(value)).replace(".", ",")


static func _thousands(value: int) -> String:
	var text := str(value)
	if text.length() > 3:
		text = text.substr(0, text.length() - 3) + " " + text.substr(text.length() - 3)
	return text


# --- Ayudantes ------------------------------------------------------------------------------------------

func _card(card_name: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = card_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := DevTheme.box(DevTheme.PANEL, DevTheme.LINE, 1, 4)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	return panel


func _title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"BarTitleLabel"
	return label


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _button(text: String, action: Callable, tip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button


## Botón chico con un ícono dibujado (EditorIcon) en el medio.
func _icon_button(kind: String, action: Callable, tip: String) -> Button:
	var button := _button("", action, tip)
	button.custom_minimum_size = Vector2(36, 0)
	var icon := EditorIcon.make(kind, 18)
	icon.color = DevTheme.TEXT
	icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	icon.offset_left = -9
	icon.offset_top = -9
	icon.offset_right = 9
	icon.offset_bottom = 9
	button.add_child(icon)
	return button


func _check(text: String, on: bool, tip: String) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = on
	check.tooltip_text = tip
	check.focus_mode = Control.FOCUS_NONE
	return check


func _spin(low: float, high: float, step: float, value: float, suffix: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.value = value
	spin.suffix = suffix
	spin.custom_minimum_size = Vector2(96, 0)
	spin.select_all_on_focus = true
	return spin


## [deslizador, etiqueta del valor, fila].
func _slider_row(text: String, low: float, high: float, step: float, value: float, tip: String) -> Array:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var header := HBoxContainer.new()
	var label := _label(text)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	header.add_child(label)
	var value_label := Label.new()
	header.add_child(value_label)
	box.add_child(header)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.tooltip_text = tip
	slider.focus_mode = Control.FOCUS_NONE
	_style_slider(slider)
	box.add_child(slider)
	return [slider, value_label, box]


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

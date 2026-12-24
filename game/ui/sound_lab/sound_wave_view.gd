class_name SoundWaveView
extends Control

## JUG-204: forma de onda grande del editor de audio. Dibuja el sonido de SoundEditorSession con su
## regla de tiempo, un carril por canal (izquierdo y derecho si es estéreo), la selección, el cursor,
## las marcas de los golpes y el cursor de reproducción (en un hijo aparte: avanzar no redibuja la onda).
## Cada píxel es el mínimo y el máximo de sus muestras (SoundPeaks); el dibujo se guarda y solo se rehace
## si cambia el sonido, el zoom, el desplazamiento o el tamaño.
## Mouse: arrastrar elige un tramo; clic pone el cursor; Mayús+clic extiende la selección; doble clic
## agrega una marca; arrastrar una marca la mueve; clic derecho sobre una marca la borra; rueda acerca o
## aleja (donde está el mouse); Mayús+rueda desplaza. Solo dibuja y llama a la sesión.
## JUG-207: vista «Espectro» (`set_spectrum_mode`): los datos de SoundSpectrum.compute (otro módulo, por
## SoundDspBridge) calculados en otro hilo y pintados con SoundSpectrumImage; lo grave abajo, lo agudo
## arriba, con la misma regla, selección, cursor y marcas que la onda.

## Cambió el zoom o el desplazamiento (la barra de desplazamiento se pone al día).
signal view_changed
## Clic en la regla: oír desde ahí.
signal ruler_clicked(frame: int)

const RULER_H: float = 24.0
const LANE_GAP: float = 6.0
const LANE_LABEL_W: float = 22.0
## Distancia (px) a la que se agarra una marca.
const MARK_GRAB_PX: float = 6.0
const MIN_FRAMES_PER_PX: float = 0.02
const ZOOM_STEP: float = 1.5
const TICK_STEPS: Array[float] = [0.0005, 0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0, 15.0, 30.0, 60.0, 120.0, 300.0]

const BG: Color = Color("#141513")
const LANE_BG: Color = Color("#1A1B19")
const WAVE: Color = Color("#BFC8B8")
const WAVE_SELECTED: Color = Color("#F6D9A6")
const CENTER_LINE: Color = Color("#34352F")
const CLIP_COLOR: Color = Color("#E07A5F")
const SELECTION_BG: Color = Color(0.957, 0.737, 0.392, 0.16)
const CURSOR_COLOR: Color = Color("#EEEADE")
const PLAYHEAD_COLOR: Color = Color("#7FD1A8")
const MARK_COLOR: Color = Color("#F4BC64")
const HIGHLIGHT_COLOR: Color = Color(0.498, 0.82, 0.659, 0.14)
## Espectro: bandas de frecuencia y columnas por cuadro (con tope).
const SPECTRUM_BINS: int = 160
const SPECTRUM_MAX_COLUMNS: int = 4096
const SPECTRUM_MIN_COLUMNS: int = 64
const SPECTRUM_FRAMES_PER_COLUMN: int = 128
const SPECTRUM_LABELS_HZ: Array[float] = [50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0, 20000.0]

var session: SoundEditorSession
## Primer cuadro a la izquierda y cuadros por píxel.
var view_start: float = 0.0
var frames_per_px: float = 100.0
## Tramo resaltado (el trozo de la ráfaga que se está oyendo); x >= y = ninguno.
var highlight: Vector2i = Vector2i.ZERO

var _playhead: Control
var _playhead_frame: int = -1
var _cache_key: Array = []
var _cache_lines: Array[PackedVector2Array] = []
var _cache_selected: Array[PackedVector2Array] = []
var _cache_clipped: PackedVector2Array = PackedVector2Array()
var _drag_mode: int = 0 # 0 nada, 1 selección, 2 marca
var _drag_anchor: int = 0
var _drag_mark: int = -1
var _drag_moved: bool = false
var _press_x: float = 0.0
## JUG-207: vista Espectro.
var spectrum_mode: bool = false
var _spectrum_texture: ImageTexture
var _spectrum_version: int = -1
var _spectrum_task: int = -1
var _spectrum_task_version: int = -1
var _spectrum_result: Variant
## [fracción de alto desde abajo, texto] de las frecuencias marcadas.
var _spectrum_labels: Array = []
## «» listo; si no, lo que se muestra en el medio (calculando, falta la herramienta…).
var _spectrum_state: String = ""


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_IBEAM
	tooltip_text = "Arrastrá para elegir un tramo · clic: cursor · doble clic: marca · rueda: zoom · Mayús+rueda: desplazar"
	_playhead = Control.new()
	_playhead.name = "Playhead"
	_playhead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_playhead.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_playhead.draw.connect(_draw_playhead)
	add_child(_playhead)
	resized.connect(func() -> void:
		_clamp_view()
		queue_redraw())


func bind(editor_session: SoundEditorSession) -> void:
	session = editor_session
	session.changed.connect(queue_redraw)


# --- Espectro (JUG-207) -------------------------------------------------------------------------------

## Pasa de Onda a Espectro (y al revés). El espectro se calcula en otro hilo la primera vez y después de
## cada cambio del sonido.
func set_spectrum_mode(on: bool) -> void:
	spectrum_mode = on
	tooltip_text = ("Espectro: lo grave abajo, lo agudo arriba; más claro = más fuerte. " if on else "") + \
		"Arrastrá para elegir un tramo · clic: cursor · doble clic: marca · rueda: zoom · Mayús+rueda: desplazar"
	set_process(true)
	queue_redraw()


## Lo que dice la vista Espectro («» = listo).
func spectrum_state() -> String:
	return _spectrum_state


func spectrum_texture() -> ImageTexture:
	return _spectrum_texture if _spectrum_version == (session.version if session != null else -2) else null


## Espera a que termine el cálculo del espectro (pruebas y capturas).
func wait_spectrum() -> void:
	if _spectrum_task >= 0:
		_finish_spectrum()


func _process(_delta: float) -> void:
	_poll_spectrum()
	if not spectrum_mode or session == null or not session.has_clip():
		if _spectrum_task < 0:
			set_process(false)
		return
	if _spectrum_version != session.version and _spectrum_task < 0:
		_start_spectrum()


func _exit_tree() -> void:
	if _spectrum_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_spectrum_task)
		_spectrum_task = -1


func _start_spectrum() -> void:
	var script := SoundDspBridge.resolve(&"compute")
	if script == null:
		_spectrum_state = "La vista de espectro todavía no está instalada en el juego (la hace otra parte del proyecto). Usá «Onda» por ahora."
		_spectrum_version = session.version
		_spectrum_texture = null
		queue_redraw()
		return
	var clip := session.clip
	var columns := clampi(ceili(float(clip.frame_count()) / SPECTRUM_FRAMES_PER_COLUMN), SPECTRUM_MIN_COLUMNS, SPECTRUM_MAX_COLUMNS)
	var bins := SPECTRUM_BINS
	var labels: Array = []
	var frequency := SoundDspBridge.resolve(&"bin_frequency")
	if frequency != null:
		var lowest := SoundDspBridge.bin_frequency(frequency, 0, bins, clip.rate)
		var highest := SoundDspBridge.bin_frequency(frequency, bins - 1, bins, clip.rate)
		if lowest > 0.0 and highest > lowest:
			for hz in SPECTRUM_LABELS_HZ:
				if hz >= lowest and hz <= highest:
					labels.append([log(hz / lowest) / log(highest / lowest), SoundUi.hz(hz)])
	_spectrum_labels = labels
	_spectrum_state = "Calculando el espectro…"
	_spectrum_task_version = session.version
	_spectrum_result = null
	SoundSpectrumImage.prepare()
	_spectrum_task = WorkerThreadPool.add_task(func() -> void:
		var values := SoundDspBridge.spectrum(script, clip, columns, bins)
		_spectrum_result = SoundSpectrumImage.build(values, columns, bins), false, "Espectro")
	queue_redraw()


func _poll_spectrum() -> void:
	if _spectrum_task < 0 or not WorkerThreadPool.is_task_completed(_spectrum_task):
		return
	_finish_spectrum()


func _finish_spectrum() -> void:
	WorkerThreadPool.wait_for_task_completion(_spectrum_task)
	_spectrum_task = -1
	var image := _spectrum_result as Image
	_spectrum_result = null
	_spectrum_version = _spectrum_task_version
	if image == null:
		_spectrum_texture = null
		_spectrum_state = "No se pudo calcular el espectro de este sonido."
	else:
		_spectrum_texture = ImageTexture.create_from_image(image)
		_spectrum_state = ""
	queue_redraw()


func _draw_spectrum(font: Font) -> void:
	var area := Rect2(LANE_LABEL_W, RULER_H, wave_width(), size.y - RULER_H)
	draw_rect(area, LANE_BG)
	var texture := spectrum_texture()
	var total := float(total_frames())
	if texture != null and total > 0.0:
		var f0 := clampf(view_start, 0.0, total)
		var f1 := clampf(view_start + visible_frames(), 0.0, total)
		if f1 > f0:
			var columns := float(texture.get_width())
			var src := Rect2(f0 / total * columns, 0.0, (f1 - f0) / total * columns, texture.get_height())
			var dest := Rect2(x_of(f0), area.position.y, x_of(f1) - x_of(f0), area.size.y)
			draw_texture_rect_region(texture, dest, src)
		for label: Array in _spectrum_labels:
			var y := area.end.y - float(label[0]) * area.size.y
			draw_line(Vector2(area.position.x, y), Vector2(area.position.x + 8.0, y), DevTheme.TEXT_DIM, 1.0)
			var text := str(label[1])
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_rect(Rect2(area.position.x + 10.0, y - 8.0, w + 6.0, 14.0), Color(BG, 0.8))
			draw_string(font, Vector2(area.position.x + 13.0, y + 3.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DevTheme.TEXT_DIM)
	var state := _spectrum_state if texture == null or _spectrum_task >= 0 else ""
	if texture == null and state.is_empty():
		state = "Calculando el espectro…"
	if not state.is_empty():
		var w := minf(font.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.0, area.size.x - 20.0)
		var box := Rect2(area.get_center() - Vector2(w * 0.5, 16.0), Vector2(w, 32.0))
		draw_rect(box, Color(DevTheme.PANEL, 0.92))
		draw_rect(box, DevTheme.LINE, false, 1.0)
		draw_string(font, box.position + Vector2(12.0, 21.0), state, HORIZONTAL_ALIGNMENT_LEFT, w - 24.0, 14, DevTheme.TEXT)
	# Unidad de la escala de la izquierda.
	draw_string(font, Vector2(4, RULER_H + 16), "Hz", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DevTheme.TEXT_DIM)


## Cursor de reproducción (-1 = no se muestra).
func set_playhead(frame: int) -> void:
	if frame == _playhead_frame:
		return
	_playhead_frame = frame
	_playhead.queue_redraw()


# --- Zoom y desplazamiento ----------------------------------------------------------------------------

func wave_width() -> float:
	return maxf(size.x - LANE_LABEL_W, 1.0)


func total_frames() -> int:
	return session.clip.frame_count() if session != null and session.has_clip() else 0


## Todo el archivo en el ancho de la vista.
func fit_all() -> void:
	frames_per_px = maxf(float(total_frames()) / wave_width(), MIN_FRAMES_PER_PX)
	view_start = 0.0
	_after_view()


func zoom_to(from: int, to: int) -> void:
	if to <= from:
		return
	var margin := (to - from) * 0.05
	frames_per_px = maxf((to - from + margin * 2.0) / wave_width(), MIN_FRAMES_PER_PX)
	view_start = from - margin
	_after_view()


## Acerca (`factor` < 1) o aleja (> 1) dejando quieto el cuadro bajo `anchor_x` (px; < 0 = el centro).
func zoom(factor: float, anchor_x: float = -1.0) -> void:
	if total_frames() == 0:
		return
	var x := anchor_x - LANE_LABEL_W if anchor_x >= 0.0 else wave_width() * 0.5
	var anchor := view_start + x * frames_per_px
	var most := maxf(float(total_frames()) / wave_width(), MIN_FRAMES_PER_PX)
	frames_per_px = clampf(frames_per_px * factor, MIN_FRAMES_PER_PX, most)
	view_start = anchor - x * frames_per_px
	_after_view()


func scroll_to(frame: float) -> void:
	view_start = frame
	_after_view()


## Si `frame` salió de la vista, la corre (el cursor de reproducción no se va de la pantalla).
func ensure_visible(frame: int) -> void:
	var visible_frames := wave_width() * frames_per_px
	if frame < view_start or frame > view_start + visible_frames:
		scroll_to(frame - visible_frames * 0.1)


func visible_frames() -> float:
	return wave_width() * frames_per_px


func frame_at(x: float) -> int:
	return clampi(roundi(view_start + (x - LANE_LABEL_W) * frames_per_px), 0, total_frames())


func x_of(frame: float) -> float:
	return LANE_LABEL_W + (frame - view_start) / frames_per_px


func _clamp_view() -> void:
	# Nunca más alejado que «todo el archivo en la vista» (también si se abrió antes de tener tamaño).
	if total_frames() > 0:
		frames_per_px = clampf(frames_per_px, MIN_FRAMES_PER_PX, maxf(float(total_frames()) / wave_width(), MIN_FRAMES_PER_PX))
	var most := maxf(float(total_frames()) - visible_frames(), 0.0)
	view_start = clampf(view_start, 0.0, most)


func _after_view() -> void:
	_clamp_view()
	queue_redraw()
	_playhead.queue_redraw()
	view_changed.emit()


# --- Mouse --------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if session == null or not session.has_clip() or session.is_busy():
		return
	var button := event as InputEventMouseButton
	if button != null:
		_mouse_button(button)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_mouse_motion(motion)


func _mouse_button(button: InputEventMouseButton) -> void:
	if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var up := button.button_index == MOUSE_BUTTON_WHEEL_UP
		if button.shift_pressed:
			scroll_to(view_start + visible_frames() * (-0.15 if up else 0.15))
		else:
			zoom(1.0 / ZOOM_STEP if up else ZOOM_STEP, button.position.x)
		accept_event()
		return
	if button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
		var near := mark_near(button.position.x)
		if near >= 0:
			session.remove_hit(near)
		accept_event()
		return
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		if button.double_click:
			_drag_mode = 0
			session.add_hit(frame_at(button.position.x))
			accept_event()
			return
		if button.position.y < RULER_H:
			ruler_clicked.emit(frame_at(button.position.x))
			accept_event()
			return
		var near := mark_near(button.position.x)
		_press_x = button.position.x
		_drag_moved = false
		if near >= 0:
			_drag_mode = 2
			_drag_mark = near
		else:
			_drag_mode = 1
			var frame := frame_at(button.position.x)
			if button.shift_pressed:
				if session.has_selection():
					var sel := session.selection()
					_drag_anchor = sel.x if absi(frame - sel.y) < absi(frame - sel.x) else sel.y
				else:
					_drag_anchor = session.cursor
				session.set_selection(_drag_anchor, frame)
				_drag_moved = true
			else:
				_drag_anchor = frame
		accept_event()
	else:
		if _drag_mode == 1 and not _drag_moved:
			session.set_cursor(_drag_anchor)
		_drag_mode = 0
		_drag_mark = -1
		accept_event()


func _mouse_motion(motion: InputEventMouseMotion) -> void:
	if _drag_mode == 0:
		mouse_default_cursor_shape = Control.CURSOR_HSIZE if mark_near(motion.position.x) >= 0 and motion.position.y >= RULER_H \
			else Control.CURSOR_IBEAM
		return
	if absf(motion.position.x - _press_x) < 3.0 and not _drag_moved:
		return
	_drag_moved = true
	var frame := frame_at(motion.position.x)
	if _drag_mode == 1:
		session.set_selection(_drag_anchor, frame)
		# Arrastrar fuera de la vista la desplaza.
		if motion.position.x > size.x - 4.0:
			scroll_to(view_start + visible_frames() * 0.03)
		elif motion.position.x < LANE_LABEL_W + 4.0:
			scroll_to(view_start - visible_frames() * 0.03)
	elif _drag_mode == 2:
		_drag_mark = session.move_hit(_drag_mark, frame)
	accept_event()


## Índice de la marca a menos de MARK_GRAB_PX de `x`, o -1.
func mark_near(x: float) -> int:
	if session == null:
		return -1
	var best := -1
	var best_d := MARK_GRAB_PX
	for i in session.hits.size():
		var d := absf(x_of(session.hits[i]) - x)
		if d <= best_d:
			best = i
			best_d = d
	return best


# --- Dibujo -------------------------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font := get_theme_default_font()
	if session == null or not session.has_clip():
		return
	if spectrum_mode:
		_draw_spectrum(font)
		_draw_overlays(font)
		return
	var lanes := _lane_rects()
	for i in lanes.size():
		var lane: Rect2 = lanes[i]
		draw_rect(lane, LANE_BG)
		draw_line(Vector2(lane.position.x, lane.get_center().y), Vector2(lane.end.x, lane.get_center().y), CENTER_LINE, 1.0)
		if lanes.size() > 1:
			draw_string(font, Vector2(4, lane.position.y + 16), "I" if i == 0 else "D", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DevTheme.TEXT_DIM)
	# Selección y trozo resaltado detrás de la onda.
	if session.has_selection():
		var a := maxf(x_of(session.sel_from), LANE_LABEL_W)
		var b := minf(x_of(session.sel_to), size.x)
		if b > a:
			draw_rect(Rect2(a, RULER_H, maxf(b - a, 1.0), size.y - RULER_H), SELECTION_BG)
	if highlight.y > highlight.x:
		var a := maxf(x_of(highlight.x), LANE_LABEL_W)
		var b := minf(x_of(highlight.y), size.x)
		if b > a:
			draw_rect(Rect2(a, RULER_H, b - a, size.y - RULER_H), HIGHLIGHT_COLOR)
	_rebuild_cache(lanes)
	for i in _cache_lines.size():
		var lines := _cache_lines[i]
		if lines.size() >= 2:
			if frames_per_px >= 1.0:
				draw_multiline(lines, WAVE, 1.0)
			else:
				draw_polyline(lines, WAVE, 1.0, true)
		var selected := _cache_selected[i]
		if selected.size() >= 2:
			if frames_per_px >= 1.0:
				draw_multiline(selected, WAVE_SELECTED, 1.0)
			else:
				draw_polyline(selected, WAVE_SELECTED, 1.0, true)
	if _cache_clipped.size() >= 2:
		draw_multiline(_cache_clipped, CLIP_COLOR, 2.0)
	_draw_ruler(font)
	_draw_marks(font)
	_draw_cursor()


## Espectro: selección y resaltado por encima (translúcidos), regla, marcas y cursor.
func _draw_overlays(font: Font) -> void:
	if session.has_selection():
		var a := maxf(x_of(session.sel_from), LANE_LABEL_W)
		var b := minf(x_of(session.sel_to), size.x)
		if b > a:
			draw_rect(Rect2(a, RULER_H, maxf(b - a, 1.0), size.y - RULER_H), Color(SELECTION_BG, 0.22))
			draw_line(Vector2(a, RULER_H), Vector2(a, size.y), WAVE_SELECTED, 1.0)
			draw_line(Vector2(b, RULER_H), Vector2(b, size.y), WAVE_SELECTED, 1.0)
	if highlight.y > highlight.x:
		var a := maxf(x_of(highlight.x), LANE_LABEL_W)
		var b := minf(x_of(highlight.y), size.x)
		if b > a:
			draw_rect(Rect2(a, RULER_H, b - a, size.y - RULER_H), HIGHLIGHT_COLOR)
	_draw_ruler(font)
	_draw_marks(font)
	_draw_cursor()


func _draw_cursor() -> void:
	if not session.has_selection():
		var x := x_of(session.cursor)
		if x >= LANE_LABEL_W and x <= size.x:
			draw_line(Vector2(x, RULER_H), Vector2(x, size.y), CURSOR_COLOR, 1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 5, RULER_H - 7), Vector2(x + 5, RULER_H - 7), Vector2(x, RULER_H)]), CURSOR_COLOR)


func _lane_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var count := session.clip.channel_count()
	var height := (size.y - RULER_H - LANE_GAP * (count - 1)) / count
	for i in count:
		out.append(Rect2(LANE_LABEL_W, RULER_H + i * (height + LANE_GAP), wave_width(), height))
	return out


## Rehace las columnas min/máx por píxel solo si cambió algo que las afecte.
func _rebuild_cache(lanes: Array[Rect2]) -> void:
	var key := [session.version, view_start, frames_per_px, size, session.sel_from, session.sel_to]
	if key == _cache_key:
		return
	_cache_key = key
	_cache_lines.clear()
	_cache_selected.clear()
	_cache_clipped = PackedVector2Array()
	var clip := session.clip
	var peaks := session.peaks
	var frames := clip.frame_count()
	var width := int(wave_width())
	for c in clip.channel_count():
		var lane: Rect2 = lanes[c]
		var mid := lane.get_center().y
		var half := lane.size.y * 0.5 - 2.0
		var lines := PackedVector2Array()
		var selected := PackedVector2Array()
		if frames_per_px >= 1.0:
			for px in width:
				var from := int(view_start + px * frames_per_px)
				if from >= frames:
					break
				var to := int(view_start + (px + 1) * frames_per_px)
				var span := peaks.range_of(c, from, maxi(to, from + 1))
				var x := LANE_LABEL_W + px + 0.5
				var top := mid - clampf(span.y, -1.0, 1.0) * half
				var bottom := mid - clampf(span.x, -1.0, 1.0) * half
				if bottom - top < 1.0:
					bottom = top + 1.0
				var target := selected if session.has_selection() and from >= session.sel_from and from < session.sel_to else lines
				target.append(Vector2(x, top))
				target.append(Vector2(x, bottom))
				if span.y >= 0.9999:
					_cache_clipped.append(Vector2(x, lane.position.y))
					_cache_clipped.append(Vector2(x, lane.position.y + 4.0))
				if span.x <= -0.9999:
					_cache_clipped.append(Vector2(x, lane.end.y - 4.0))
					_cache_clipped.append(Vector2(x, lane.end.y))
		else:
			# Muy de cerca: una línea que pasa por cada muestra.
			var values := clip.data[c]
			var first := maxi(floori(view_start), 0)
			var last := mini(ceili(view_start + width * frames_per_px) + 1, frames)
			for i in range(first, last):
				lines.append(Vector2(x_of(i), mid - clampf(values[i], -1.0, 1.0) * half))
		_cache_lines.append(lines)
		_cache_selected.append(selected)


func _draw_ruler(font: Font) -> void:
	draw_rect(Rect2(0, 0, size.x, RULER_H), DevTheme.PANEL)
	draw_line(Vector2(0, RULER_H - 0.5), Vector2(size.x, RULER_H - 0.5), DevTheme.LINE, 1.0)
	var rate := float(session.clip.rate)
	var seconds_per_px := frames_per_px / rate
	var step := TICK_STEPS[TICK_STEPS.size() - 1]
	for candidate in TICK_STEPS:
		if candidate / seconds_per_px >= 90.0:
			step = candidate
			break
	var start_s := view_start / rate
	var end_s := (view_start + visible_frames()) / rate
	var t := floorf(start_s / step) * step
	var decimals := 0 if step >= 1.0 else (1 if step >= 0.1 else (2 if step >= 0.01 else 3))
	while t <= end_s + step:
		var x := x_of(t * rate)
		if x >= LANE_LABEL_W:
			draw_line(Vector2(x, RULER_H - 8), Vector2(x, RULER_H), DevTheme.TEXT_DIM, 1.0)
			var label := _time_label(t, decimals)
			draw_string(font, Vector2(x + 3, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DevTheme.TEXT_DIM)
		# Rayitas intermedias.
		for k in range(1, 5):
			var xm := x_of((t + step * k / 5.0) * rate)
			if xm >= LANE_LABEL_W and xm <= size.x:
				draw_line(Vector2(xm, RULER_H - 4), Vector2(xm, RULER_H), DevTheme.LINE, 1.0)
		t += step


static func _time_label(seconds: float, decimals: int) -> String:
	if seconds >= 60.0:
		var minutes := floori(seconds / 60.0)
		var rest := seconds - minutes * 60.0
		if decimals == 0:
			return "%d:%02d" % [minutes, roundi(rest)]
		var text := ("%." + str(decimals) + "f") % rest
		return ("%d:%s%s" % [minutes, "0" if rest < 10.0 else "", text]).replace(".", ",")
	return (("%." + str(decimals) + "f s") % seconds).replace(".", ",")


func _draw_marks(font: Font) -> void:
	for i in session.hits.size():
		var x := x_of(session.hits[i])
		if x < LANE_LABEL_W - 1.0 or x > size.x + 1.0:
			continue
		draw_line(Vector2(x, RULER_H), Vector2(x, size.y), MARK_COLOR, 1.5)
		var label := str(i + 1)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0
		draw_rect(Rect2(x, RULER_H, w, 15), MARK_COLOR)
		draw_string(font, Vector2(x + 4, RULER_H + 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DevTheme.ON_ACCENT)


func _draw_playhead() -> void:
	if _playhead_frame < 0 or session == null or not session.has_clip():
		return
	var x := x_of(_playhead_frame)
	if x < LANE_LABEL_W or x > size.x:
		return
	_playhead.draw_line(Vector2(x, 0), Vector2(x, size.y), PLAYHEAD_COLOR, 2.0)

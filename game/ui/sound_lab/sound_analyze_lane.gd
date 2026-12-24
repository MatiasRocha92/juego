class_name SoundAnalyzeLane
extends Control

## JUG-252: franja de la página «Analizar»: la onda de la grabación con los trozos pintados por clase, una regla de
## tiempo, el cursor de reproducción y la confianza de cada trozo (barra de color abajo). Se acerca y se aleja con la
## rueda (alrededor del mouse), se mueve con Mayús+rueda o arrastrando, se eligen trozos con clic (Mayús/Ctrl+clic:
## varios) y se mueven los bordes de un trozo arrastrándolos. Solo dibuja y avisa a la página: no cambia trozos por
## su cuenta (la página llama a SoundRecordingAnalyzer.set_bounds).

## Cuadros por bloque de la onda precalculada.
const BLOCK: int = 256
const RULER_H: float = 16.0
const CONFIDENCE_H: float = 5.0
## Distancia (px) para agarrar un borde.
const EDGE_GRAB_PX: float = 6.0
## Lo mínimo que se ve (s) y cuánto acerca cada paso de la rueda.
const MIN_VIEW_S: float = 0.05
const ZOOM_STEP: float = 1.25
const DRAG_THRESHOLD_PX: float = 4.0

enum Drag { NONE, PAN, EDGE_START, EDGE_END, PENDING }

var page: SoundAnalyzePage
## Lo que se ve: desde (s) y largo (s).
var view_start: float = 0.0
var view_len: float = 1.0

var _blocks := PackedFloat32Array()
var _duration: float = 0.0
var _drag: Drag = Drag.NONE
var _drag_index: int = -1
var _drag_from := Vector2.ZERO
var _drag_view_start: float = 0.0
var _hover_edge: int = -1


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	clip_contents = true
	tooltip_text = "Rueda: acercar o alejar · Mayús+rueda o arrastrar: mover\nClic: elegir un trozo · Mayús+clic: elegir de corrido · Ctrl+clic: sumar o quitar\nArrastrar el borde de un trozo: ajustar dónde empieza o termina · Doble clic: oír"


## Prepara la onda de `source` (pico por bloque de BLOCK cuadros, de todos los canales) y muestra todo.
func set_clip(source: SoundClip) -> void:
	_blocks = PackedFloat32Array()
	_duration = 0.0
	if source == null or source.is_empty():
		queue_redraw()
		return
	var frames := source.frame_count()
	_duration = source.duration()
	var count := ceili(float(frames) / BLOCK)
	_blocks.resize(count)
	_blocks.fill(0.0)
	# Muestra salteada en archivos largos (la ventana sigue respondiendo con cinco minutos de audio).
	var stride := 1 if frames < 2000000 else 8
	for values in source.data:
		for b in count:
			var from := b * BLOCK
			var to := mini(from + BLOCK, frames)
			var top := _blocks[b]
			var i := from
			while i < to:
				var v := absf(values[i])
				if v > top:
					top = v
				i += stride
			_blocks[b] = top
	show_all()


func duration() -> float:
	return _duration


func show_all() -> void:
	view_start = 0.0
	view_len = maxf(_duration, MIN_VIEW_S)
	queue_redraw()


## Acerca (`factor` > 1) o aleja alrededor del segundo `anchor_s` (el que queda quieto bajo el mouse).
func zoom_by(factor: float, anchor_s: float = -1.0) -> void:
	if _duration <= 0.0:
		return
	if anchor_s < 0.0:
		anchor_s = view_start + view_len * 0.5
	var share := (anchor_s - view_start) / maxf(view_len, 1e-6)
	view_len = clampf(view_len / factor, MIN_VIEW_S, maxf(_duration, MIN_VIEW_S))
	view_start = anchor_s - share * view_len
	_clamp_view()
	queue_redraw()


func pan_by(seconds: float) -> void:
	view_start += seconds
	_clamp_view()
	queue_redraw()


## Mueve la vista para que se vea el tramo [from_s, to_s) (sin cambiar el zoom si entra).
func ensure_visible(from_s: float, to_s: float) -> void:
	if to_s - from_s > view_len:
		view_len = minf((to_s - from_s) * 1.3, maxf(_duration, MIN_VIEW_S))
	if from_s < view_start:
		view_start = from_s - view_len * 0.1
	elif to_s > view_start + view_len:
		view_start = to_s - view_len * 0.9
	_clamp_view()
	queue_redraw()


func zoom_factor() -> float:
	return maxf(_duration, MIN_VIEW_S) / maxf(view_len, 1e-6)


func x_of_time(seconds: float) -> float:
	return (seconds - view_start) / maxf(view_len, 1e-6) * size.x


func time_at(x: float) -> float:
	return view_start + x / maxf(size.x, 1.0) * view_len


func _clamp_view() -> void:
	view_len = clampf(view_len, MIN_VIEW_S, maxf(_duration, MIN_VIEW_S))
	view_start = clampf(view_start, 0.0, maxf(_duration - view_len, 0.0))


# --- Dibujo -------------------------------------------------------------------------------------------

func _draw() -> void:
	var font := get_theme_default_font()
	var font_size := 11
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1A1B19"))
	if page == null or page.clip == null or _duration <= 0.0:
		var text := "Abrí una grabación (paso 1) para verla acá."
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(font, Vector2((size.x - width) * 0.5, size.y * 0.5 + 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DevTheme.TEXT_DIM)
		return
	var rate := float(page.clip.rate)
	var lane := Rect2(0.0, RULER_H, size.x, size.y - RULER_H - CONFIDENCE_H)
	# Trozos.
	if page.analysis != null:
		for i in page.analysis.segments.size():
			var segment := page.analysis.segments[i]
			var x0 := x_of_time(segment.start / rate)
			var x1 := x_of_time(segment.end / rate)
			if x1 < 0.0 or x0 > size.x:
				continue
			x1 = maxf(x1, x0 + 1.0)
			var color := SoundAnalyzePage.KIND_COLORS[segment.label]
			var chosen := page.is_selected(i)
			var fill := color
			fill.a = 0.55 if chosen else 0.16 + 0.22 * segment.confidence
			draw_rect(Rect2(x0, lane.position.y, x1 - x0, lane.size.y), fill)
			# Confianza: barra abajo, más llena y más verde cuanto más segura (revisado: llena).
			var trust := 1.0 if segment.reviewed else segment.confidence
			draw_rect(Rect2(x0, size.y - CONFIDENCE_H, (x1 - x0) * trust, CONFIDENCE_H), SoundAnalyzePage.confidence_color(trust, segment.reviewed))
			if chosen:
				draw_rect(Rect2(x0, lane.position.y, x1 - x0, lane.size.y), DevTheme.ACCENT, false, 2.0 if i == page.selected else 1.0)
			# Bordes: el que está bajo el mouse, más visible (se puede arrastrar).
			for edge: int in [0, 1]:
				var x := x0 if edge == 0 else x1
				var hot: bool = _hover_edge == i * 2 + edge or (_drag_index == i and ((_drag == Drag.EDGE_START and edge == 0) or (_drag == Drag.EDGE_END and edge == 1)))
				if hot:
					draw_line(Vector2(x, lane.position.y), Vector2(x, lane.end.y), DevTheme.TEXT, 2.0)
	# Onda: una línea por columna con el pico de ese tramo.
	var mid := lane.position.y + lane.size.y * 0.5
	var half := lane.size.y * 0.47
	var wave_color := Color(DevTheme.TEXT, 0.9)
	var columns := int(size.x)
	var frames_per_px := view_len * rate / maxf(size.x, 1.0)
	for c in columns:
		var f0 := int((view_start + c / size.x * view_len) * rate)
		var f1 := maxi(int(f0 + frames_per_px), f0 + 1)
		var peak := _peak(f0, f1)
		if peak <= 0.0005:
			continue
		var h := maxf(peak * half, 0.5)
		draw_line(Vector2(c + 0.5, mid - h), Vector2(c + 0.5, mid + h), wave_color, 1.0)
	# Regla de tiempo.
	draw_rect(Rect2(0.0, 0.0, size.x, RULER_H), DevTheme.PANEL)
	var step := _tick_step()
	var t := ceilf(view_start / step) * step
	while t <= view_start + view_len:
		var x := x_of_time(t)
		draw_line(Vector2(x, RULER_H - 5.0), Vector2(x, RULER_H), DevTheme.TEXT_DIM, 1.0)
		draw_string(font, Vector2(x + 3.0, RULER_H - 4.0), SoundAnalyzePage.time_text(t, step < 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, DevTheme.TEXT_DIM)
		t += step
	draw_line(Vector2(0.0, RULER_H), Vector2(size.x, RULER_H), DevTheme.LINE, 1.0)
	# Cursor de reproducción.
	var now := page.play_time()
	if now >= 0.0:
		var x := x_of_time(now)
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), DevTheme.ACCENT, 2.0)


## Pico (0–1) entre los cuadros [f0, f1): de los bloques si el tramo es largo; del audio si es corto.
func _peak(f0: int, f1: int) -> float:
	var frames := page.clip.frame_count()
	f0 = clampi(f0, 0, frames)
	f1 = clampi(f1, 0, frames)
	if f1 <= f0:
		return 0.0
	var top := 0.0
	if f1 - f0 >= BLOCK:
		for b in range(f0 / BLOCK, mini(ceili(float(f1) / BLOCK), _blocks.size())):
			top = maxf(top, _blocks[b])
		return top
	var stride := maxi((f1 - f0) / 48, 1)
	for values in page.clip.data:
		var i := f0
		while i < f1:
			top = maxf(top, absf(values[i]))
			i += stride
	return top


## Paso de las marcas de la regla: unas 8 a 14 marcas en la vista.
func _tick_step() -> float:
	for step: float in [0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0, 15.0, 30.0, 60.0, 120.0, 300.0]:
		if view_len / step <= 12.0:
			return step
	return 600.0


# --- Mouse --------------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if page == null or page.clip == null:
		return
	var button := event as InputEventMouseButton
	if button != null:
		_on_button(button)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_on_motion(motion)


func _on_button(button: InputEventMouseButton) -> void:
	match button.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if not button.pressed:
				return
			var up := button.button_index == MOUSE_BUTTON_WHEEL_UP
			if button.shift_pressed:
				pan_by((-0.15 if up else 0.15) * view_len)
			else:
				zoom_by(ZOOM_STEP if up else 1.0 / ZOOM_STEP, time_at(button.position.x))
			page.lane_view_changed()
			accept_event()
		MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
			if button.pressed:
				pan_by((-0.15 if button.button_index == MOUSE_BUTTON_WHEEL_LEFT else 0.15) * view_len)
				page.lane_view_changed()
				accept_event()
		MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
			if button.pressed:
				_start_pan(button.position)
			else:
				_drag = Drag.NONE
			accept_event()
		MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press_left(button)
			else:
				_release_left()
			accept_event()


func _press_left(button: InputEventMouseButton) -> void:
	var edge := _edge_at(button.position.x)
	if edge >= 0 and not button.shift_pressed and not button.ctrl_pressed:
		_drag_index = edge / 2
		_drag = Drag.EDGE_START if edge % 2 == 0 else Drag.EDGE_END
		if not page.is_selected(_drag_index):
			page.click_segment(_drag_index, false, false)
		return
	var index := segment_at(button.position.x)
	if index >= 0:
		if button.double_click:
			page.click_segment(index, false, false)
			page.toggle_play()
			return
		page.click_segment(index, button.shift_pressed, button.ctrl_pressed)
	_drag = Drag.PENDING
	_drag_from = button.position
	_drag_view_start = view_start


func _release_left() -> void:
	if _drag == Drag.EDGE_START or _drag == Drag.EDGE_END:
		page.edge_drag_finished(_drag_index)
	_drag = Drag.NONE
	_drag_index = -1
	queue_redraw()


func _start_pan(at: Vector2) -> void:
	_drag = Drag.PAN
	_drag_from = at
	_drag_view_start = view_start


func _on_motion(motion: InputEventMouseMotion) -> void:
	match _drag:
		Drag.PENDING:
			if absf(motion.position.x - _drag_from.x) > DRAG_THRESHOLD_PX:
				_drag = Drag.PAN
				_on_motion(motion)
		Drag.PAN:
			view_start = _drag_view_start - (motion.position.x - _drag_from.x) / maxf(size.x, 1.0) * view_len
			_clamp_view()
			page.lane_view_changed()
			queue_redraw()
		Drag.EDGE_START, Drag.EDGE_END:
			var frame := roundi(clampf(time_at(motion.position.x), 0.0, _duration) * page.clip.rate)
			page.drag_edge(_drag_index, _drag == Drag.EDGE_START, frame)
			queue_redraw()
		_:
			var edge := _edge_at(motion.position.x)
			if edge != _hover_edge:
				_hover_edge = edge
				queue_redraw()
			if edge >= 0:
				mouse_default_cursor_shape = Control.CURSOR_HSIZE
			elif segment_at(motion.position.x) >= 0:
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			else:
				mouse_default_cursor_shape = Control.CURSOR_ARROW


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover_edge >= 0:
		_hover_edge = -1
		queue_redraw()


## Trozo bajo la x (o -1).
func segment_at(x: float) -> int:
	if page.analysis == null:
		return -1
	var frame := time_at(x) * page.clip.rate
	for i in page.analysis.segments.size():
		var segment := page.analysis.segments[i]
		if frame >= segment.start and frame < segment.end:
			return i
	return -1


## Borde bajo la x: índice × 2 (+1 si es el final), o -1. Gana el del trozo elegido.
func _edge_at(x: float) -> int:
	if page.analysis == null:
		return -1
	var best := -1
	var best_d := EDGE_GRAB_PX
	var rate := float(page.clip.rate)
	for i in page.analysis.segments.size():
		var segment := page.analysis.segments[i]
		var x0 := x_of_time(segment.start / rate)
		var x1 := x_of_time(segment.end / rate)
		if x1 - x0 < EDGE_GRAB_PX * 2.5:
			continue
		for edge: int in [0, 1]:
			var d := absf(x - (x0 if edge == 0 else x1))
			var bonus := 0.5 if page.is_selected(i) else 0.0
			if d - bonus < best_d:
				best_d = d - bonus
				best = i * 2 + edge
	return best


## Vista general debajo de la franja: toda la grabación, los trozos y el recuadro de lo que se ve. Clic o arrastre:
## mover la vista ahí.
class Overview:
	extends Control
	var lane: SoundAnalyzeLane

	func _ready() -> void:
		tooltip_text = "Toda la grabación. El recuadro es lo que se ve arriba: hacé clic o arrastrá para moverlo."
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), DevTheme.PANEL)
		if lane == null or lane.page == null or lane.page.clip == null or lane.duration() <= 0.0:
			return
		var total := lane.duration()
		var rate := float(lane.page.clip.rate)
		if lane.page.analysis != null:
			for segment in lane.page.analysis.segments:
				var x0 := segment.start / rate / total * size.x
				var x1 := maxf(segment.end / rate / total * size.x, x0 + 1.0)
				var color := SoundAnalyzePage.KIND_COLORS[segment.label]
				color.a = 0.8
				draw_rect(Rect2(x0, 3.0, x1 - x0, size.y - 6.0), color)
		var v0 := lane.view_start / total * size.x
		var v1 := (lane.view_start + lane.view_len) / total * size.x
		draw_rect(Rect2(v0, 0.0, maxf(v1 - v0, 3.0), size.y), Color(DevTheme.ACCENT, 0.18))
		draw_rect(Rect2(v0, 0.0, maxf(v1 - v0, 3.0), size.y), DevTheme.ACCENT, false, 1.0)

	func _gui_input(event: InputEvent) -> void:
		if lane == null or lane.duration() <= 0.0:
			return
		var button := event as InputEventMouseButton
		var motion := event as InputEventMouseMotion
		var x := -1.0
		if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			x = button.position.x
		elif motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			x = motion.position.x
		if x < 0.0:
			return
		var center := x / maxf(size.x, 1.0) * lane.duration()
		lane.view_start = center - lane.view_len * 0.5
		lane.pan_by(0.0)
		lane.page.lane_view_changed()
		accept_event()

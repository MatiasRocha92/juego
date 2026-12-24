class_name SoundArrivalTimeline
extends Control

## JUG-196: línea de tiempo del último disparo del laboratorio de sonido. En 0 se ve el fogonazo; cada
## marca es una capa que llega al punto de escucha (crack, estampido, impacto, explosión) a su hora. La
## línea ámbar «ahora» avanza con el reloj del sonido: cuando cruza una marca, esa capa suena.
## Solo dibuja lo que le pasan.

enum State { PENDING, PLAYED, NOT_PLAYED }

const ROW_H: float = 15.0

## Marcas: {"time": float, "label": String, "state": State}. JUG-201: con "until" (s) la marca es un
## grupo (la andanada del Grad: «silbido ×12») y se dibuja como un tramo de la primera a la última.
var marks: Array[Dictionary] = []
## JUG-199 (S-3): segundos hasta que cae el proyectil (mortero, artillería, Grad); -1 si no vuela. Se
## dibuja como una línea punteada «cae»: la explosión se oye después, cuando su sonido llega.
var impact: float = -1.0:
	set(value):
		impact = value
		queue_redraw()
## JUG-201: cuándo cae el último proyectil de la andanada (-1: uno solo). Entre `impact` y este, una
## franja «caen».
var impact_end: float = -1.0:
	set(value):
		impact_end = value
		queue_redraw()
## Segundos desde el disparo.
var now: float = 0.0:
	set(value):
		now = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	tooltip_text = "Cuándo llega cada sonido al punto de escucha. En 0 s se ve el fogonazo; el sonido viaja a 343 m por segundo.\nLa línea ámbar es «ahora»."


func _get_minimum_size() -> Vector2:
	return Vector2(260, 74)


func set_marks(new_marks: Array[Dictionary]) -> void:
	marks = new_marks
	queue_redraw()


func span() -> float:
	var last := maxf(maxf(impact, impact_end), 0.0)
	for mark in marks:
		last = maxf(last, maxf(float(mark["time"]), float(mark.get("until", 0.0))))
	# Escalones redondos para que la escala no salte con cada disparo.
	for step: float in [1.0, 2.0, 3.0, 5.0, 8.0, 10.0, 12.0, 15.0, 20.0]:
		if last * 1.15 + 0.2 <= step:
			return step
	return ceilf(last * 1.15 + 0.5)


func _draw() -> void:
	var font := get_theme_default_font()
	var left := 8.0
	var right := size.x - 12.0
	var axis_y := size.y - 18.0
	var total := span()
	var x_of := func(t: float) -> float: return left + (right - left) * clampf(t / total, 0.0, 1.0)
	draw_line(Vector2(left, axis_y), Vector2(right, axis_y), DevTheme.HOVER_LINE, 1.0)
	var tick := 0.25 if total <= 1.0 else (0.5 if total <= 3.0 else (1.0 if total <= 8.0 else 2.0))
	var t := 0.0
	while t <= total + 0.001:
		var x: float = x_of.call(t)
		draw_line(Vector2(x, axis_y), Vector2(x, axis_y + 4.0), DevTheme.HOVER_LINE, 1.0)
		var text := ("%.2f s" % t) if tick < 0.5 else ("%.1f s" % t)
		text = text.replace(".", ",")
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2(clampf(x - width * 0.5, 0.0, size.x - width), axis_y + 15.0), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DevTheme.TEXT_DIM)
		t += tick
	# Fogonazo en 0.
	var flash_x: float = x_of.call(0.0)
	draw_line(Vector2(flash_x, 4.0), Vector2(flash_x, axis_y), Color(DevTheme.TEXT_DIM, 0.6), 1.0)
	# JUG-199: el proyectil cae (línea punteada); su explosión se oye después, al llegar el sonido.
	if impact >= 0.0:
		var impact_x: float = x_of.call(impact)
		draw_dashed_line(Vector2(impact_x, 4.0), Vector2(impact_x, axis_y), Color(DevTheme.TEXT_DIM, 0.8), 1.0, 4.0)
		var fall := "cae"
		if impact_end > impact:
			var end_x: float = x_of.call(impact_end)
			draw_rect(Rect2(impact_x, 4.0, end_x - impact_x, axis_y - 4.0), Color(DevTheme.TEXT_DIM, 0.08))
			draw_dashed_line(Vector2(end_x, 4.0), Vector2(end_x, axis_y), Color(DevTheme.TEXT_DIM, 0.8), 1.0, 4.0)
			fall = "caen"
		var fall_w := font.get_string_size(fall, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2(clampf(impact_x - fall_w - 3.0, 0.0, size.x - fall_w), axis_y - 3.0), fall,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DevTheme.TEXT_DIM)
	# Marcas, en filas para que los nombres no se pisen.
	var row_end: Array[float] = [-INF, -INF, -INF]
	var ordered := marks.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"]))
	for mark: Dictionary in ordered:
		var x: float = x_of.call(float(mark["time"]))
		var label := str(mark["label"])
		var state: int = mark["state"]
		var color := DevTheme.ACCENT if state == State.PLAYED else (DevTheme.TEXT if state == State.PENDING else DevTheme.DANGER)
		var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var row := 0
		while row < row_end.size() - 1 and row_end[row] > x - 2.0:
			row += 1
		var y := 4.0 + row * ROW_H
		var text_x := clampf(x + 4.0, 0.0, size.x - width)
		var end_x := x
		if mark.has("until"):
			end_x = x_of.call(float(mark["until"]))
		row_end[row] = maxf(text_x + width, end_x) + 6.0
		draw_line(Vector2(x, y), Vector2(x, axis_y), Color(color, 0.85), 2.0)
		if end_x > x + 1.0:
			# Tramo del grupo: de la primera a la última, a la altura del nombre.
			draw_rect(Rect2(x, y + 13.0, end_x - x, 2.0), Color(color, 0.6))
			draw_line(Vector2(end_x, y + 8.0), Vector2(end_x, y + 16.0), Color(color, 0.85), 2.0)
		if state == State.PLAYED:
			draw_circle(Vector2(x, axis_y), 4.0, color)
		else:
			draw_arc(Vector2(x, axis_y), 4.0, 0.0, TAU, 16, color, 1.5, true)
		draw_string(font, Vector2(text_x, y + 11.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)
	# Ahora.
	if now >= 0.0 and now <= total:
		var x: float = x_of.call(now)
		draw_line(Vector2(x, 0.0), Vector2(x, axis_y + 4.0), Color(DevTheme.ACCENT, 0.5), 1.0)

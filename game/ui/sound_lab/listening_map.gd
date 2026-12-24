class_name SoundListeningMap
extends Control

## JUG-196: mapa de escucha del laboratorio de sonido, visto desde arriba. El centro es el punto de
## escucha (el centro de la pantalla) y arriba es hacia donde mira la cámara. Los anillos son las
## bandas de lejanía de `mix_settings.tres` (cuanto más afuera, menos agudos y más eco). La escala es
## logarítmica para que se vea igual de bien una fuente a 25 m que una a 1500 m.
## Clic o arrastre: elige la distancia y la dirección de la fuente (`picked`). Solo dibuja.

signal picked(distance: float, angle: float)

const MAX_DISTANCE_M: float = 1500.0
const MIN_DISTANCE_M: float = 5.0
## Distancia que define la curva logarítmica (m).
const SCALE_KNEE_M: float = 20.0

## Bordes de las bandas (m) y si hay que marcarlas.
var band_edges := PackedFloat32Array([25.0, 100.0, 300.0, 800.0])
## Fuente: distancia (m) y ángulo a la derecha de «adelante» (radianes).
var source_distance: float = 100.0:
	set(value):
		source_distance = value
		queue_redraw()
var source_angle: float = 0.0:
	set(value):
		source_angle = value
		queue_redraw()
## Banda en la que cae la fuente (se resalta).
var source_band: int = -1:
	set(value):
		source_band = value
		queue_redraw()

var _dragging: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "Mapa de escucha visto desde arriba. El centro es el punto de escucha (el centro de la pantalla); arriba es hacia donde mira la cámara.\nClic o arrastrar: poner la fuente a esa distancia y dirección.\nLos anillos son las bandas de lejanía: cuanto más afuera, menos agudos y más eco."


func _get_minimum_size() -> Vector2:
	return Vector2(180, 180)


func radius() -> float:
	return minf(size.x, size.y) * 0.5 - 16.0


func center() -> Vector2:
	return size * 0.5


## Radio en pantalla para una distancia (m).
func to_radius(distance: float) -> float:
	var t := log(1.0 + clampf(distance, 0.0, MAX_DISTANCE_M) / SCALE_KNEE_M) / log(1.0 + MAX_DISTANCE_M / SCALE_KNEE_M)
	return t * radius()


func to_distance(pixels: float) -> float:
	var t := clampf(pixels / maxf(radius(), 1.0), 0.0, 1.0)
	return clampf(SCALE_KNEE_M * (pow(1.0 + MAX_DISTANCE_M / SCALE_KNEE_M, t) - 1.0), MIN_DISTANCE_M, MAX_DISTANCE_M)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		if button.pressed:
			_pick(button.position)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		_pick(motion.position)
		accept_event()


func _pick(at: Vector2) -> void:
	var offset := at - center()
	picked.emit(to_distance(offset.length()), atan2(offset.x, -offset.y))


func _draw() -> void:
	var font := get_theme_default_font()
	var c := center()
	var r := radius()
	draw_circle(c, r + 8.0, Color("#1A1B19"))
	# Bandas: de la más lejana a la más cercana, con un tono que se apaga hacia afuera.
	var edges := [MAX_DISTANCE_M]
	for i in range(band_edges.size() - 1, -1, -1):
		edges.append(band_edges[i])
	for i in edges.size():
		var band := band_edges.size() - i
		var fill := Color(DevTheme.ACCENT, 0.10 if band == source_band else 0.0)
		draw_circle(c, to_radius(edges[i]), Color(DevTheme.PANEL_ALT).lerp(Color("#2C2D29"), float(i) / edges.size()))
		if fill.a > 0.0:
			draw_circle(c, to_radius(edges[i]), fill)
	for distance: float in edges:
		draw_arc(c, to_radius(distance), 0.0, TAU, 72, DevTheme.HOVER_LINE, 1.0, true)
		if to_radius(distance) < 30.0:
			continue
		var label := "%d m" % int(distance)
		var at := c + Vector2(4.0, -to_radius(distance) + 13.0)
		draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DevTheme.TEXT_DIM)
	# Ejes.
	draw_line(c + Vector2(0, -r), c + Vector2(0, r), Color(DevTheme.LINE, 0.9), 1.0)
	draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), Color(DevTheme.LINE, 0.9), 1.0)
	_centered(font, "adelante", c + Vector2(0, -r - 4.0), DevTheme.TEXT_DIM)
	_centered(font, "atrás", c + Vector2(0, r + 13.0), DevTheme.TEXT_DIM)
	# Punto de escucha.
	draw_circle(c, 5.0, DevTheme.TEXT)
	draw_arc(c, 9.0, 0.0, TAU, 24, DevTheme.TEXT, 1.5, true)
	# Fuente.
	var direction := Vector2(sin(source_angle), -cos(source_angle))
	var at_source := c + direction * to_radius(source_distance)
	draw_dashed_line(c, at_source, Color(DevTheme.ACCENT, 0.7), 1.5, 5.0)
	draw_circle(at_source, 8.0, DevTheme.ACCENT)
	draw_circle(at_source, 3.0, DevTheme.ON_ACCENT)


func _centered(font: Font, text: String, baseline: Vector2, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, baseline - Vector2(width * 0.5, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)

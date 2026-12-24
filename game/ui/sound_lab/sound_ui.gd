class_name SoundUi
extends RefCounted

## JUG-207: piezas de interfaz repetidas en las páginas nuevas del laboratorio de sonido (mismo aspecto
## que las del Editor de JUG-204: botones sin foco, textos de ayuda de 12 px, deslizadores ámbar).

static var _stars: Dictionary = {}
static var _plus: Texture2D


static func button(text: String, action: Callable, tip: String = "") -> Button:
	var made := Button.new()
	made.text = text
	made.tooltip_text = tip
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	return made


static func hint(text: String, font_size: int = 12) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"HintLabel"
	label.add_theme_font_size_override("font_size", font_size)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(120, 0)
	return label


static func label(text: String, tip: String = "") -> Label:
	var made := Label.new()
	made.text = text
	made.tooltip_text = tip
	if not tip.is_empty():
		made.mouse_filter = Control.MOUSE_FILTER_PASS
	return made


static func check(text: String, on: bool, tip: String) -> CheckBox:
	var made := CheckBox.new()
	made.text = text
	made.button_pressed = on
	made.tooltip_text = tip
	made.focus_mode = Control.FOCUS_NONE
	return made


static func spin(low: float, high: float, step: float, value: float, suffix: String) -> SpinBox:
	var made := SpinBox.new()
	made.min_value = low
	made.max_value = high
	made.step = step
	made.value = value
	made.suffix = suffix
	made.custom_minimum_size = Vector2(110, 0)
	made.select_all_on_focus = true
	return made


## [deslizador, etiqueta del valor, fila]: título a la izquierda, valor a la derecha, deslizador debajo.
static func slider_row(text: String, low: float, high: float, step: float, value: float, tip: String) -> Array:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var header := HBoxContainer.new()
	var title := label(text, tip)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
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
	style_slider(slider)
	box.add_child(slider)
	return [slider, value_label, box]


static func style_slider(slider: Range) -> void:
	var track := DevTheme.box(Color("#1A1B19"), DevTheme.LINE, 1, 3)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	slider.add_theme_stylebox_override("slider", track)
	var filled := DevTheme.box(Color(DevTheme.ACCENT, 0.55), Color(DevTheme.ACCENT, 0.55), 0, 3)
	filled.content_margin_top = 3
	filled.content_margin_bottom = 3
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)


static func title(text: String) -> Label:
	var made := Label.new()
	made.text = text
	made.theme_type_variation = &"BarTitleLabel"
	return made


## «+3,0 dB», «0 dB».
static func db(value: float) -> String:
	if absf(value) < 0.05:
		return "0 dB"
	return ("%+.1f dB" % value).replace(".", ",")


## «80 Hz», «12,0 kHz».
static func hz(value: float) -> String:
	if value >= 1000.0:
		return ("%.1f kHz" % (value / 1000.0)).replace(".", ",")
	return "%d Hz" % roundi(value)


## Estrella dibujada (16 px) para los favoritos: sin depender de que la fuente tenga «★».
static func star_texture(filled: bool, size: int = 16) -> Texture2D:
	var key := "%s_%d" % [filled, size]
	if _stars.has(key):
		return _stars[key]
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var points := PackedVector2Array()
	var center := Vector2(size, size) * 0.5
	for i in 10:
		var angle := -PI / 2.0 + i * PI / 5.0
		var radius := (size * 0.48) if i % 2 == 0 else (size * 0.2)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	var color := DevTheme.ACCENT if filled else DevTheme.TEXT_DIM
	for y in size:
		for x in size:
			# Cuatro puntos por píxel: bordes suaves.
			var hits := 0
			for offset: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
				if Geometry2D.is_point_in_polygon(Vector2(x, y) + offset, points):
					hits += 1
			if filled:
				image.set_pixel(x, y, Color(color, hits / 4.0))
			else:
				# Vacía: solo el borde (lo que está adentro del contorno pero no del contorno achicado).
				var inner := 0
				for offset: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
					var p := center + ((Vector2(x, y) + offset) - center) * 1.45
					if Geometry2D.is_point_in_polygon(p, points):
						inner += 1
				image.set_pixel(x, y, Color(color, maxf(hits - inner, 0) / 4.0))
	var texture := ImageTexture.create_from_image(image)
	_stars[key] = texture
	return texture



## JUG-252: «+» dibujado (14 px, ámbar) para el botón «Crear su sonido» de cada fila que falta.
static func plus_texture() -> Texture2D:
	if _plus != null:
		return _plus
	var size := 14
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var color := DevTheme.ACCENT
	for i in range(2, size - 2):
		for t in range(-1, 1):
			image.set_pixel(i, size / 2 + t, color)
			image.set_pixel(size / 2 + t, i, color)
	_plus = ImageTexture.create_from_image(image)
	return _plus

class_name BmisTheme
extends RefCounted

## JUG-297: aspecto del HUD BMIS (doc 21): colores, letra y dibujo de texto y barras. Nada de estado: los
## componentes preguntan acá cómo se ve cada cosa. Las medidas de los componentes van en píxeles de la lámina
## de referencia (2688 × 1512) y `BmisHud` las escala a la pantalla.

const REFERENCE: Vector2 = Vector2(2688, 1512)
const AMBER: Color = Color("#F2BD72")
const AMBER_DIM: Color = Color("#A9803F")
const GREEN: Color = Color("#63E06B")
const YELLOW: Color = Color("#F0C93E")
const RED: Color = Color("#F2553D")
const GREY: Color = Color("#7D7F7A")
const TEXT: Color = Color("#F1EEE6")
const TEXT_DIM: Color = Color("#A5A69E")
const ON_LIT: Color = Color("#0C1A0D")
const PLATE: Color = Color(0.055, 0.063, 0.055, 0.72)
const PLATE_LINE: Color = Color(0.75, 0.78, 0.70, 0.22)
## Umbrales del PDF: verde > 80 %, amarillo 50–79 %, rojo < 50 %, gris destruido.
const GOOD_FROM: float = 0.8
const FAIR_FROM: float = 0.5
const MIN_FONT_PX: int = 8

static var _regular: Font
static var _bold: Font
static var _font_id: String = "?"
static var _theme: Theme


static func font(bold: bool = false) -> Font:
	var settings := HudSettings.shared()
	if _font_id != settings.font_id:
		_font_id = settings.font_id
		_regular = settings.load_font(false)
		_bold = settings.load_font(true)
		if _regular == null:
			_regular = ThemeDB.fallback_font
		if _bold == null:
			_bold = _regular
		_theme = null
	return _bold if bold else _regular


## Tema de los controles comunes (menú, tira de botones, panel de pruebas): el del modo DEV con esta letra.
static func controls() -> Theme:
	var face := font()
	if _theme == null:
		_theme = DevTheme.build()
		_theme.default_font = face
		_theme.default_font_size = 12
	return _theme


static func level_color(fraction: float) -> Color:
	if fraction <= 0.0:
		return GREY
	if fraction >= GOOD_FROM:
		return GREEN
	return YELLOW if fraction >= FAIR_FROM else RED


static func font_px(reference_px: float, unit: float) -> int:
	return maxi(roundi(reference_px * unit), MIN_FONT_PX)


## Mayor tamaño de letra, hasta `px`, con el que `text` entra en `width`.
static func fit_px(text: String, px: int, width: float, bold: bool = false) -> int:
	var face := font(bold)
	while px > 6 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px


## Parte `value` por palabras en renglones que entran en `width`.
static func wrap(value: String, px: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var current := ""
	for word in value.split(" ", false):
		var longer := word if current.is_empty() else current + " " + word
		if not current.is_empty() and font().get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			lines.append(current)
			longer = word
		current = longer
	if not current.is_empty():
		lines.append(current)
	return lines


## Un renglón con el texto apoyado en `top_left` (su borde de arriba, no la línea de base).
static func text(canvas: CanvasItem, top_left: Vector2, value: String, px: int, color: Color = TEXT, bold: bool = false,
		width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := font(bold)
	canvas.draw_string(face, top_left + Vector2(0, face.get_ascent(px)), value, align, width, px, color)


## Barra de `cells` casilleros llena hasta `fraction`.
static func bar(canvas: CanvasItem, rect: Rect2, fraction: float, color: Color, cells: int = 12) -> void:
	canvas.draw_rect(rect, Color(color, 0.45), false, 1.0)
	var inner := rect.grow(-2.0)
	var pitch := inner.size.x / cells
	var lit := int(ceilf(clampf(fraction, 0.0, 1.0) * cells - 0.001))
	for i in cells:
		canvas.draw_rect(Rect2(inner.position + Vector2(pitch * i, 0), Vector2(maxf(pitch - 1.5, 1.0), inner.size.y)),
			color if i < lit else Color(color, 0.12), true)


static func plate(margin: int = 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PLATE
	box.border_color = PLATE_LINE
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(margin)
	return box

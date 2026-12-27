class_name BmisKey
extends BaseButton

## JUG-297: tecla del HUD BMIS. La chapa está en la imagen del panel; acá van el rótulo, el icono, la luz y los
## estados: normal, con el puntero encima, apretada, encendida (`lit`), apagada (`disabled`) y en espera
## (`cooldown`, de 1 recién usada a 0 lista). Sirve para el monitor (verde), la matriz (ámbar) y lo que siga.

enum Kind { MONITOR, ACTION }

const LIT_MONITOR: Texture2D = preload("res://assets/ui/bmis/monitor_key_lit.png")
const LIT_ACTION: Texture2D = preload("res://assets/ui/bmis/key_lit.png")
## Dónde cae cada luz respecto de su tecla (px de la imagen).
const LIT_MONITOR_RECT: Rect2 = Rect2(-45, -12, 190, 76)
const LIT_ACTION_RECT: Rect2 = Rect2(-10, -10, 129, 129)

var kind: Kind = Kind.MONITOR
var label: String = "":
	set(value):
		label = value
		queue_redraw()
var icon: Texture2D:
	set(value):
		icon = value
		queue_redraw()
var lit: bool = false:
	set(value):
		if lit != value:
			lit = value
			queue_redraw()
## JUG-299: luz propia y dónde cae (px de la imagen del panel). Sin imagen usa la de su clase; con `plain_light`,
## un recuadro verde.
var lit_texture: Texture2D
var lit_rect: Rect2
var plain_light: bool = false
var label_size: float = 22.0
var cooldown: float = 0.0:
	set(value):
		if not is_equal_approx(cooldown, value):
			cooldown = value
			queue_redraw()
## Píxeles de pantalla por píxel de la imagen del panel.
var unit: float = 1.0:
	set(value):
		unit = value
		queue_redraw()


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	if lit and plain_light:
		var light := StyleBoxFlat.new()
		light.bg_color = Color(0.44, 0.88, 0.45)
		light.set_corner_radius_all(roundi(9.0 * unit))
		light.shadow_color = Color(BmisTheme.GREEN, 0.35)
		light.shadow_size = roundi(9.0 * unit)
		draw_style_box(light, Rect2(Vector2.ZERO, size).grow(-1.0 * unit))
	elif lit:
		var texture := LIT_MONITOR if kind == Kind.MONITOR else LIT_ACTION
		var rect := LIT_MONITOR_RECT if kind == Kind.MONITOR else LIT_ACTION_RECT
		if lit_texture != null:
			texture = lit_texture
			rect = lit_rect
		draw_texture_rect(texture, Rect2(rect.position * unit, rect.size * unit), false)
	var face := Rect2(Vector2.ZERO, size).grow(-3.0 * unit)
	match get_draw_mode():
		DRAW_HOVER:
			draw_rect(face, Color(1, 1, 1, 0.07), true)
		DRAW_PRESSED, DRAW_HOVER_PRESSED:
			draw_rect(face, Color(0, 0, 0, 0.35), true)
	if kind == Kind.MONITOR:
		_draw_monitor_face()
	else:
		_draw_action_face()
	if cooldown > 0.0:
		draw_rect(Rect2(face.position, Vector2(face.size.x, face.size.y * clampf(cooldown, 0.0, 1.0))), Color(0, 0, 0, 0.55), true)


func _draw_monitor_face() -> void:
	var color := BmisTheme.TEXT
	if disabled:
		color = Color(BmisTheme.TEXT_DIM, 0.45)
	elif lit:
		color = BmisTheme.ON_LIT
	_draw_lines(label, Rect2(Vector2.ZERO, size), BmisTheme.font_px(label_size, unit), color, lit)


func _draw_action_face() -> void:
	var tint := Color(BmisTheme.AMBER, 0.28) if disabled else BmisTheme.AMBER
	var color := Color(BmisTheme.TEXT_DIM, 0.45) if disabled else BmisTheme.TEXT
	if icon == null:
		_draw_lines(label, Rect2(Vector2.ZERO, size), BmisTheme.font_px(24.0, unit), tint, true)
		return
	# JUG-298: el icono trae sus colores; apagado, se ve gris.
	var side := 54.0 * unit
	draw_texture_rect(icon, Rect2(Vector2((size.x - side) * 0.5, 6.0 * unit), Vector2(side, side)), false,
		Color(0.5, 0.52, 0.54, 0.4) if disabled else Color.WHITE)
	_draw_lines(label, Rect2(0, 58.0 * unit, size.x, 38.0 * unit), BmisTheme.font_px(15.5, unit), color, false)


## El rótulo (con saltos de línea) centrado en `rect`, a un tamaño con el que entran todos sus renglones.
func _draw_lines(value: String, rect: Rect2, px: int, color: Color, bold: bool) -> void:
	var lines := value.split("\n")
	for line in lines:
		px = BmisTheme.fit_px(line, px, rect.size.x - (3.0 if plain_light else 9.0) * unit, bold)
	var height := BmisTheme.font(bold).get_ascent(px) * 1.06
	var top := rect.position.y + (rect.size.y - height * lines.size()) * 0.5
	for i in lines.size():
		BmisTheme.text(self, Vector2(rect.position.x, top + height * i - px * 0.08), lines[i], px, color, bold, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)

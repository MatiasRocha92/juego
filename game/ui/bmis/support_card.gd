class_name SupportCard
extends BaseButton

## JUG-303: tarjeta de un apoyo del panel de comandante: nombre, tecla, dibujo y la barra de espera. Solo dibuja.

const PLATE: Color = Color(0.075, 0.082, 0.078, 0.94)

var title: String = ""
var key_text: String = ""
var icon: Texture2D
## De 0 (recién usado) a 1 (listo).
var ready_level: float = 1.0
var note: String = ""
var armed: bool = false
var unit: float = 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP


func _draw() -> void:
	var u := unit
	var box := StyleBoxFlat.new()
	box.bg_color = PLATE.lightened(0.07) if is_hovered() and not disabled else PLATE
	box.set_corner_radius_all(roundi(7 * u))
	box.set_border_width_all(maxi(1, roundi((3.0 if armed else 1.5) * u)))
	box.border_color = BmisTheme.AMBER if armed else Color(0.42, 0.45, 0.42, 0.75)
	if armed:
		box.shadow_color = Color(BmisTheme.AMBER, 0.35)
		box.shadow_size = roundi(8 * u)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var waiting := ready_level < 1.0
	var text_color := Color(BmisTheme.TEXT_DIM, 0.5) if disabled and not waiting else BmisTheme.TEXT
	var px := BmisTheme.fit_px(title, BmisTheme.font_px(17, u), size.x - 12 * u, true)
	BmisTheme.text(self, Vector2(0, 5 * u), title, px, text_color, true, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var side := 62.0 * u
	draw_texture_rect(icon, Rect2((size.x - side) * 0.5, 27 * u, side, side), false,
		Color(0.5, 0.52, 0.54, 0.4) if disabled and not waiting else (Color(0.75, 0.75, 0.75, 0.7) if waiting else Color.WHITE))
	BmisTheme.text(self, Vector2(8 * u, 32 * u), key_text, BmisTheme.font_px(17, u), BmisTheme.AMBER if not disabled else BmisTheme.TEXT_DIM, true)
	var bar := Rect2(10 * u, size.y - 16 * u, size.x - 20 * u, 7 * u)
	draw_rect(bar, Color(1, 1, 1, 0.10), true)
	if not (disabled and not waiting):
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * ready_level, bar.size.y)), BmisTheme.AMBER_DIM if waiting else BmisTheme.AMBER, true)
	if not note.is_empty():
		BmisTheme.text(self, Vector2(0, size.y - 37 * u), note, BmisTheme.font_px(15, u), BmisTheme.TEXT, false, size.x - 10 * u, HORIZONTAL_ALIGNMENT_RIGHT)

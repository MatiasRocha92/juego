class_name EventFeed
extends Label

## JUG-297: avisos del juego, arriba a la izquierda, sin recuadro: los últimos se ven unos segundos y se apagan.
## El registro entero sigue en el panel de datos completos (menú Esc) y en la salida de consola.

const MAX_LINES: int = 5
const HOLD_SECONDS: float = 7.0
const FADE_SECONDS: float = 1.5

var _entries: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_theme_color_override("font_color", Color(BmisTheme.TEXT, 0.9))
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	add_theme_constant_override("outline_size", 4)


func push(message: String) -> void:
	for line in message.split("\n"):
		_entries.append({"text": line, "left": HOLD_SECONDS + FADE_SECONDS})
	while _entries.size() > MAX_LINES:
		_entries.pop_front()
	_show()


func _process(delta: float) -> void:
	if _entries.is_empty():
		return
	for entry in _entries:
		entry["left"] -= delta
	var before := _entries.size()
	while not _entries.is_empty() and float(_entries[0]["left"]) <= 0.0:
		_entries.pop_front()
	if _entries.size() != before:
		_show()
	if not _entries.is_empty():
		modulate.a = clampf(float(_entries[-1]["left"]) / FADE_SECONDS, 0.0, 1.0)


func _show() -> void:
	text = "\n".join(_entries.map(func(entry: Dictionary) -> String: return entry["text"]))

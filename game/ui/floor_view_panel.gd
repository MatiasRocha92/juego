class_name FloorViewPanel
extends PanelContainer

## JUG-076 (D260): elegir qué planta de la casa se ve, con botones (arriba, junto a la ayuda): «Auto»
## (la de los soldados seleccionados o de los tuyos dentro, D257) o una planta fija. Lo mismo que
## Re Pág / Av Pág / Fin. Solo dibujado: no toca la simulación. El laboratorio escucha
## `level_chosen` y aplica la vista; con `show_state` el panel refleja la elección y la planta que
## se ve.

signal level_chosen(level: int)

const AUTO: int = -1
const MARGIN: int = 12
## A la derecha del panel de ayuda del HUD (de x 12 a 312) y a la izquierda de las herramientas
## del campo (arriba a la derecha).
const LEFT: float = 324.0
const FONT_SIZE: int = 13
const LEVEL_NAMES: Array[String] = ["Planta baja", "Planta alta"]
## JUG-074: con tres plantas o más (casas generadas).
const MANY_LEVEL_NAMES: Array[String] = ["Planta baja", "Primera", "Segunda", "Tercera"]

var _buttons: Dictionary = {}
var _state := Label.new()
var _group := ButtonGroup.new()


## `levels`: cuántas plantas tiene la casa.
func setup(levels: int) -> void:
	name = "FloorViewPanel"
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, MARGIN)
	position = Vector2(LEFT, MARGIN)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.55)
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	add_child(box)
	var title := Label.new()
	title.text = "Ver planta"
	title.add_theme_font_size_override("font_size", FONT_SIZE)
	box.add_child(title)
	var row := HBoxContainer.new()
	box.add_child(row)
	_add_button(row, "Auto", AUTO, "La de los soldados seleccionados (o de los tuyos dentro) · Fin")
	for level in levels:
		var names := LEVEL_NAMES if levels <= LEVEL_NAMES.size() else MANY_LEVEL_NAMES
		var text := names[level] if level < names.size() else "Planta %d" % level
		_add_button(row, text, level, "Fija esta planta · Re Pág / Av Pág")
	_state.add_theme_font_size_override("font_size", FONT_SIZE)
	box.add_child(_state)
	show_state(AUTO, "")


func _add_button(row: HBoxContainer, text: String, level: int, tooltip: String) -> void:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_group = _group
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tooltip
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.pressed.connect(func() -> void: level_chosen.emit(level))
	row.add_child(button)
	_buttons[level] = button


## Marca el botón de `choice` (AUTO o una planta) y escribe qué se ve (`seen`).
func show_state(choice: int, seen: String) -> void:
	var button: Button = _buttons.get(choice, _buttons[AUTO])
	for other: Button in _buttons.values():
		if other.button_pressed != (other == button):
			other.set_pressed_no_signal(other == button)
	var text := "Se ve: %s" % seen if not seen.is_empty() else ""
	if _state.text != text:
		_state.text = text


## El botón de `choice` (para las pruebas).
func button_of(choice: int) -> Button:
	return _buttons.get(choice, null)

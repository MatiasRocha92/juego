class_name SoundTabs
extends VBoxContainer

## JUG-207: pestañas sencillas para las tarjetas del Editor de audio: una fila de botones (el elegido en
## ámbar, como los botones apretados del tema DEV) y debajo la página de esa pestaña. Usa los botones
## del tema compartido: no hace falta estilo propio de TabContainer.
## JUG-213: la fila de pestañas pasa a la línea siguiente si no entra (en el panel angosto de Ajustar).

signal page_changed(id: StringName)

var current: StringName = &""
var _bar: HFlowContainer
var _group := ButtonGroup.new()
var _buttons: Dictionary = {}
var _pages: Dictionary = {}


func _init() -> void:
	add_theme_constant_override("separation", 8)
	_bar = HFlowContainer.new()
	_bar.name = "TabBar"
	_bar.add_theme_constant_override("h_separation", 4)
	_bar.add_theme_constant_override("v_separation", 4)
	add_child(_bar)


## Agrega una pestaña. La primera queda elegida.
func add_page(id: StringName, title: String, page: Control, tip: String = "") -> Button:
	var button := Button.new()
	button.name = "Tab_" + str(id)
	button.text = title
	button.tooltip_text = tip
	button.toggle_mode = true
	button.button_group = _group
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void: show_page(id))
	_bar.add_child(button)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(page)
	_buttons[id] = button
	_pages[id] = page
	if current == &"":
		show_page(id)
	else:
		page.visible = false
	return button


func show_page(id: StringName) -> void:
	if not _pages.has(id):
		return
	var changed := id != current
	current = id
	for key: StringName in _pages:
		(_pages[key] as Control).visible = key == id
		(_buttons[key] as Button).set_pressed_no_signal(key == id)
	if changed:
		page_changed.emit(id)


func set_title(id: StringName, title: String) -> void:
	if _buttons.has(id):
		(_buttons[id] as Button).text = title


func tab_button(id: StringName) -> Button:
	return _buttons.get(id) as Button


func page(id: StringName) -> Control:
	return _pages.get(id) as Control


func page_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _pages:
		out.append(id)
	return out

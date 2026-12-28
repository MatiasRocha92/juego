class_name DayPanel
extends CanvasLayer

## JUG-316: panel chico para manejar la hora del día (DayCycle). Se abre con O o desde el menú de Esc y no pausa: lo que
## cambia se ve en el momento. Funciona también en pausa.

const WIDTH: float = 430.0
## A la izquierda de la columna de apoyos (parte del ancho) y debajo de la brújula (px).
const RIGHT: float = 0.912
const TOP: float = 130.0

var day: DayCycle
var _panel := PanelContainer.new()
var _time := Label.new()
var _slider := HSlider.new()
var _moon := HSlider.new()
var _speed := OptionButton.new()


## Lo agrega a `parent` para manejar `cycle`. null si no hay ciclo.
static func attach(parent: Node, cycle: DayCycle) -> DayPanel:
	if cycle == null:
		return null
	var panel := DayPanel.new()
	panel.day = cycle
	parent.add_child(panel)
	return panel


func _init() -> void:
	name = "DayPanel"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_panel.theme = BmisTheme.controls()
	var style := BmisTheme.plate(12)
	style.bg_color = Color(0.07, 0.078, 0.066, 0.94)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.custom_minimum_size.x = WIDTH
	_panel.anchor_left = RIGHT
	_panel.anchor_right = RIGHT
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = TOP
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	head.add_child(_label("HORA DEL DÍA", BmisTheme.AMBER, true))
	_time.add_theme_font_size_override("font_size", 20)
	head.add_child(_time)
	head.add_child(_button("Close", "✕", close))
	_setup_slider(_slider, "Hour", 24.0, 1.0 / 60.0, day.set_hour)
	box.add_child(_slider)
	var presets := HFlowContainer.new()
	presets.name = "Presets"
	box.add_child(presets)
	for preset in DayCycle.PRESETS:
		presets.add_child(_button(String(preset[0]), preset[0], day.set_hour.bind(float(preset[1]))))
	var pace := HBoxContainer.new()
	box.add_child(pace)
	pace.add_child(_label("El tiempo pasa", BmisTheme.TEXT, true))
	_speed.name = "Speed"
	_speed.focus_mode = Control.FOCUS_NONE
	for entry in DayCycle.SPEEDS:
		_speed.add_item(entry[0])
	_speed.item_selected.connect(func(index: int) -> void: day.speed = DayCycle.SPEEDS[index][1])
	pace.add_child(_speed)
	var night := HBoxContainer.new()
	box.add_child(night)
	night.add_child(_label("Luz de la luna", BmisTheme.TEXT, false))
	_setup_slider(_moon, "Moon", 1.0, 0.05, day.set_moon)
	night.add_child(_moon)
	box.add_child(_label("Mantén «,» o «.» para mover la hora; con Mayús, más despacio.", BmisTheme.TEXT_DIM, false))


func open() -> void:
	visible = true
	_sync()


func close() -> void:
	visible = false


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_O and not key.ctrl_pressed and not key.alt_pressed:
		toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		_sync()


func _sync() -> void:
	_time.text = day.text().left(5)
	_slider.set_value_no_signal(day.hour)
	_moon.set_value_no_signal(day.moon)
	for i in DayCycle.SPEEDS.size():
		if is_equal_approx(DayCycle.SPEEDS[i][1], day.speed):
			_speed.select(i)


func _setup_slider(slider: HSlider, id: String, top: float, step: float, write: Callable) -> void:
	slider.name = id
	slider.max_value = top
	slider.step = step
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 26
	slider.scrollable = false
	slider.value_changed.connect(write)


func _label(text: String, color: Color, wide: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wide else Control.SIZE_FILL
	return label


func _button(id: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button

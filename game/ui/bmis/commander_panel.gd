class_name CommanderPanel
extends Control

## JUG-303: panel de comandante, a la derecha: una tarjeta por apoyo (F1–F5) y una lengüeta que lo pliega. Apretar
## una la deja lista para marcar el blanco en el campo (TargetPicker); otra vez, Esc: la suelta. Lee
## `SupportCallService` y le pide los apoyos: no guarda esperas ni dispara nada.

const CARD: Vector2 = Vector2(168, 122)
const GAP: float = 9.0
const TAB: Vector2 = Vector2(30, 120)
const TOP: float = 120.0
const REFRESH_SECONDS: float = 0.1

var collapsed: bool = false:
	set(value):
		collapsed = value
		_place()
var cards: Dictionary[String, SupportCard] = {}
var tab := BmisKey.new()
var unit: float = 1.0
var _lab: Lab
var _left: float = 0.0


func _init() -> void:
	name = "CommanderPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(lab: Lab) -> void:
	_lab = lab
	for i in SupportCallService.CALLS.size():
		var call := SupportCallService.CALLS[i]
		var card := SupportCard.new()
		card.name = call.call_id
		card.title = call.title
		card.key_text = OS.get_keycode_string(call.hotkey)
		card.icon = load("res://assets/ui/bmis/icon_%s.png" % call.icon)
		card.pressed.connect(press.bind(call))
		cards[call.call_id] = card
		add_child(card)
	tab.name = "Tab"
	tab.tooltip_text = "Muestra u oculta los apoyos del comandante"
	tab.pressed.connect(func() -> void: collapsed = not collapsed)
	tab.draw.connect(_draw_tab)
	add_child(tab)
	lab.target_picker.changed.connect(refresh)


func set_unit(value: float, screen: Vector2) -> void:
	unit = value
	size = Vector2((TAB.x + CARD.x + 12) * unit, (CARD.y * cards.size() + GAP * (cards.size() - 1)) * unit)
	position = Vector2(screen.x - size.x, TOP * unit)
	_place()


func _place() -> void:
	tab.size = TAB * unit
	tab.position = Vector2((0.0 if not collapsed else CARD.x + 12) * unit, (size.y - tab.size.y) * 0.5)
	tab.queue_redraw()
	var i := 0
	for card: SupportCard in cards.values():
		card.visible = not collapsed
		card.unit = unit
		card.size = CARD * unit
		card.position = Vector2(TAB.x, i * (CARD.y + GAP)) * unit
		i += 1
	if _lab != null:
		refresh()


func press(call: SupportCallDefinition) -> void:
	var id := "support_" + call.call_id
	if _lab.target_picker.is_armed(id):
		_lab.target_picker.cancel()
		return
	var faction := _lab.controlled_faction_id
	var why := _lab.support_calls.refusal(call, faction)
	if not why.is_empty():
		_lab.dispatcher.notify("[APOYO] %s: %s" % [call.spoken(), why])
		return
	var danger := call.danger_radius(faction)
	var request := TargetPicker.Request.new()
	request.id = id
	request.title = call.title
	request.radius = maxf(call.spread_m, danger)
	request.for_selection = false
	if danger > 0.0:
		request.warning = func(hit: Dictionary) -> String: return _lab.infantry_orders.friends_near(hit["position"], danger)
	request.action = func(hit: Dictionary, _at: Vector2) -> void:
		var refused := _lab.support_calls.request(call, hit["position"], faction, LabField.facing_of(faction))
		if refused.is_empty():
			OrderMarker.spawn(_lab.markers_root, hit["position"], true)
		else:
			_lab.dispatcher.notify("[APOYO] %s: %s" % [call.spoken(), refused])
	_lab.target_picker.arm(request)


func refresh() -> void:
	_left = REFRESH_SECONDS
	if collapsed or not is_visible_in_tree():
		return
	for call in SupportCallService.CALLS:
		var card := cards[call.call_id]
		var why := _lab.support_calls.refusal(call, _lab.controlled_faction_id)
		var level := _lab.support_calls.readiness(call, _lab.controlled_faction_id)
		var armed := _lab.target_picker.is_armed("support_" + call.call_id)
		var note := "%.0f s" % ceilf(_lab.support_calls.seconds_left(call, _lab.controlled_faction_id)) if level < 1.0 else ""
		if card.disabled == not why.is_empty() and card.armed == armed and card.note == note and is_equal_approx(card.ready_level, level):
			continue
		card.disabled = not why.is_empty()
		card.armed = armed
		card.note = note
		card.ready_level = level
		card.queue_redraw()
	for call in SupportCallService.CALLS:
		var why := _lab.support_calls.refusal(call, _lab.controlled_faction_id)
		cards[call.call_id].tooltip_text = "%s (%s)\n%s" % [call.help, OS.get_keycode_string(call.hotkey),
			"Clic en el campo para marcar; Esc cancela" if why.is_empty() else "No se puede: " + why]


func refresh_font() -> void:
	for card: SupportCard in cards.values():
		card.queue_redraw()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0 and _lab != null:
		refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.is_pressed() or key.is_echo() or key.shift_pressed or _lab == null or not is_visible_in_tree():
		return
	for call in SupportCallService.CALLS:
		if key.keycode == call.hotkey:
			press(call)
			get_viewport().set_input_as_handled()
			return


func _draw_tab() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = SupportCard.PLATE
	box.corner_radius_top_left = roundi(8 * unit)
	box.corner_radius_bottom_left = roundi(8 * unit)
	box.set_border_width_all(1)
	box.border_color = Color(0.42, 0.45, 0.42, 0.75)
	tab.draw_style_box(box, Rect2(Vector2.ZERO, tab.size))
	var middle := tab.size * 0.5
	var way := (1.0 if not collapsed else -1.0) * 5.0 * unit
	tab.draw_polyline(PackedVector2Array([middle + Vector2(-way, -9 * unit), middle + Vector2(way, 0), middle + Vector2(-way, 9 * unit)]),
		BmisTheme.TEXT, maxf(1.5, 2.5 * unit), true)

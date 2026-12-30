class_name FieldTools
extends Control

## Herramientas del campo de pruebas (RTS-005, D083), arriba a la derecha de la pantalla, en
## cualquier tamaño de ventana:
## - «+ Azul» (1) y «+ Rojo» (2): mientras está activo, cada clic izquierdo en el suelo
##   añade un soldado de ese bando en el punto (`Lab.spawn_soldier`). Clic derecho, Esc o
##   el mismo botón lo terminan.
## - «+ Abatido» (3), «+ Crítico» (4) y «+ Herido» (5) (D108): igual, pero el soldado, del
##   bando que manda el jugador, aparece ya herido (`Lab.wound_soldier`): abatido (disco
##   naranja, hay que tratarlo), crítico (disco rojo, RCP antes de 20 s) o herido leve (de pie,
##   cojea). Sirven para ver a los rescatistas y las animaciones de los heridos.
## - «+ Pierna D» (8) y «+ Pierna I» (9) (JUG-054): igual, con una bala en esa pierna. Se
##   venda solo cuando está tranquilo (sin supresión ni enemigos a la vista) o a cubierto.
## - «Mandar: …» (Tab): cambia el bando que selecciona y manda el jugador.
## - «Disparo de prueba» (JUG-069, D253): elegida una munición, cada clic izquierdo dispara una
##   bala (fusil, 12,7 mm, 30 mm) contra lo que hay bajo el cursor, también un caído o un muerto,
##   o hace explotar ahí la granada del bando, un mortero o la artillería (`Lab.test_fire`), o enciende
##   ahí una granada de humo (JUG-139, `Lab.test_smoke`).
##   Clic derecho, Esc o «Nada» lo terminan.
## Solo pide cosas al laboratorio; el clic se resuelve en el frame de física siguiente,
## donde las consultas al espacio físico son seguras.

const RAY_LENGTH: float = 2000.0
const WORLD_LAYER_MASK: int = 1
const FACTION_NAMES: Dictionary = {"A": "azul", "B": "rojo"}
const PANEL_MARGIN: int = 12
## Herido que se coloca → [texto del botón, tecla, texto de la ayuda].
const CASUALTY_BUTTONS: Dictionary = {
	Lab.Casualty.DOWNED: ["+ Abatido (3)", KEY_3, "un abatido (hay que tratarlo)"],
	Lab.Casualty.CRITICAL: ["+ Crítico (4)", KEY_4, "un crítico (RCP antes de 20 s)"],
	Lab.Casualty.WOUNDED: ["+ Herido (5)", KEY_5, "un herido leve (cojea)"],
	Lab.Casualty.LEG_RIGHT: ["+ Pierna D (8)", KEY_8, "un herido en la pierna derecha (se venda solo)"],
	Lab.Casualty.LEG_LEFT: ["+ Pierna I (9)", KEY_9, "un herido en la pierna izquierda (se venda solo)"],
	# JUG-055 (D239).
	Lab.Casualty.ARM_RIGHT: ["+ Brazo (0)", KEY_0, "un herido en el brazo derecho (lo cura un compañero)"],
}
## Los heridos en una pierna (JUG-054), en la misma fila que los demás heridos: una fila más
## alargaba el panel hasta donde las pruebas hacen clic en el suelo (RUN-01).
const LEG_CASUALTIES: Array[Lab.Casualty] = [Lab.Casualty.LEG_RIGHT, Lab.Casualty.LEG_LEFT]
## JUG-069: municiones del disparo de prueba: [texto, recurso] (null: la granada del bando que se
## manda). La primera, «Nada», lo apaga.
const TEST_FIRE_OPTIONS: Array[Array] = [
	["Disparo de prueba: nada", null],
	["Bala de fusil", preload("res://content/definitions/weapons/rifle_provisional.tres")],
	["Bala de 12,7 mm", preload("res://content/definitions/weapons/mg_12_7_provisional.tres")],
	["Bala de 30 mm", preload("res://content/definitions/weapons/autocannon_30_provisional.tres")],
	["Granada del bando", null],
	["Mortero de 82 mm", preload("res://content/definitions/weapons/explosive_mortar_82.tres")],
	["Mortero de 120 mm", preload("res://content/definitions/weapons/explosive_mortar_120.tres")],
	["Artillería de 152 mm", preload("res://content/definitions/weapons/explosive_artillery_152.tres")],
	# JUG-139: al final, para no mover los índices de las demás.
	["Granada de humo", null],
	# JUG-195: andanada de Grad (llega con tiempo de vuelo, como el mortero y la artillería).
	["Andanada de Grad", preload("res://content/definitions/weapons/explosive_grad_122.tres")],
]
const TEST_FIRE_GRENADE: int = 4
const TEST_FIRE_SMOKE: int = 8

## Bando que se está colocando, o "".
var placing_faction: String = ""
var placing_invulnerable: bool = false
## Herido que se está colocando (del bando que manda el jugador), o NONE.
var placing_casualty: Lab.Casualty = Lab.Casualty.NONE
## JUG-069: índice de TEST_FIRE_OPTIONS que se dispara con el clic (0: ninguno).
var test_fire: int = 0
var _fire_option := OptionButton.new()
var _lab: Lab
var _pending_click: Variant = null
var _blue_button := Button.new()
var _red_button := Button.new()
var _control_button := Button.new()
var _casualty_buttons: Dictionary = {}
var _test_buttons: Dictionary = {}
var _hint := Label.new()
var _panel: PanelContainer
var _column: VBoxContainer


func setup(lab: Lab) -> void:
	_lab = lab
	# Con los márgenes también: `set_anchors_preset` solo conserva el tamaño anterior (0 × 0) y
	# el panel, anclado a su derecha, quedaba fuera de la pantalla.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	add_child(panel)
	panel.name = "Panel"
	var column := VBoxContainer.new()
	panel.add_child(column)
	var row := HBoxContainer.new()
	column.add_child(row)
	for button in [_blue_button, _red_button, _control_button]:
		button.focus_mode = Control.FOCUS_NONE
		row.add_child(button)
	_blue_button.pressed.connect(func() -> void: toggle_placing(Lab.FACTION_ID))
	_red_button.pressed.connect(func() -> void: toggle_placing(LabField.HOSTILE_FACTION_ID))
	_control_button.pressed.connect(switch_controlled_faction)
	_blue_button.toggle_mode = true
	_red_button.toggle_mode = true
	var test_row := HBoxContainer.new()
	column.add_child(test_row)
	for faction: String in [Lab.FACTION_ID, LabField.HOSTILE_FACTION_ID]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.text = "+ Prueba %s (%d)" % [FACTION_NAMES[faction], 6 if faction == Lab.FACTION_ID else 7]
		button.pressed.connect(func() -> void: toggle_placing(faction, true))
		test_row.add_child(button)
		_test_buttons[faction] = button
	var casualty_row := HBoxContainer.new()
	column.add_child(casualty_row)
	for kind: Lab.Casualty in CASUALTY_BUTTONS:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.text = CASUALTY_BUTTONS[kind][0]
		button.pressed.connect(func() -> void: toggle_casualty(kind))
		# JUG-055: el brazo, en la fila de las pruebas (más corta): en la de los heridos ensanchaba el
		# panel hasta tapar el punto del muro donde hace clic la prueba M3-39.
		(test_row if kind == Lab.Casualty.ARM_RIGHT else casualty_row).add_child(button)
		_casualty_buttons[kind] = button
	# JUG-069: en la fila del bando que se manda (una fila más alargaba el panel, ver arriba).
	_fire_option.focus_mode = Control.FOCUS_NONE
	for option: Array in TEST_FIRE_OPTIONS:
		_fire_option.add_item(option[0])
	_fire_option.item_selected.connect(select_test_fire)
	row.add_child(_fire_option)
	_hint.add_theme_font_size_override("font_size", 12)
	column.add_child(_hint)
	_refresh()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, PANEL_MARGIN)
	_panel = panel
	_column = column
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## JUG-069: elige la munición del disparo de prueba (0: ninguna) y deja de colocar soldados.
func select_test_fire(index: int) -> void:
	test_fire = clampi(index, 0, TEST_FIRE_OPTIONS.size() - 1)
	if test_fire != 0:
		placing_faction = ""
		placing_invulnerable = false
		placing_casualty = Lab.Casualty.NONE
	_refresh()


## JUG-069: lo que dispara ahora el clic (null con la granada del bando o sin disparo).
func test_fire_item() -> Resource:
	if test_fire == TEST_FIRE_GRENADE:
		return _lab.grenades.definition_for(_lab.controlled_faction_id)
	return TEST_FIRE_OPTIONS[test_fire][1]


## Empieza a colocar soldados de `faction_id`, o termina si ya se estaba colocando.
func toggle_placing(faction_id: String, invulnerable: bool = false) -> void:
	test_fire = 0
	placing_faction = "" if placing_faction == faction_id and placing_invulnerable == invulnerable else faction_id
	placing_invulnerable = invulnerable and not placing_faction.is_empty()
	placing_casualty = Lab.Casualty.NONE
	_refresh()


## Empieza a colocar heridos de la clase `kind`, o termina si ya se estaban colocando.
func toggle_casualty(kind: Lab.Casualty) -> void:
	test_fire = 0
	placing_invulnerable = false
	placing_casualty = Lab.Casualty.NONE if placing_casualty == kind else kind
	placing_faction = ""
	_refresh()


func is_placing() -> bool:
	return not placing_faction.is_empty() or placing_casualty != Lab.Casualty.NONE or test_fire != 0


func stop_placing() -> void:
	test_fire = 0
	placing_invulnerable = false
	placing_faction = ""
	placing_casualty = Lab.Casualty.NONE
	_refresh()


func switch_controlled_faction() -> void:
	var next := LabField.HOSTILE_FACTION_ID if _lab.controlled_faction_id == Lab.FACTION_ID else Lab.FACTION_ID
	_lab.set_controlled_faction(next)
	_refresh()


## Añade un soldado (o un herido del bando que manda el jugador) en el punto del suelo bajo
## `screen_pos`.
func place_at(screen_pos: Vector2) -> Soldier:
	if not is_placing():
		return null
	if test_fire == TEST_FIRE_SMOKE:
		_lab.test_smoke(screen_pos)
		return null
	if test_fire != 0:
		_lab.test_fire(test_fire_item(), screen_pos)
		return null
	var camera := _lab.tactical_camera.camera
	var from := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen_pos) * RAY_LENGTH,
		WORLD_LAYER_MASK, Building.hidden_roof_rids(_lab.dispatcher.buildings))
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_lab.hud.add_log("No se puede añadir un soldado ahí: el cursor no apunta al terreno")
		return null
	var faction_id := placing_faction if not placing_faction.is_empty() else _lab.controlled_faction_id
	var soldier := _lab.spawn_soldier(faction_id, hit["position"], LabField.facing_of(faction_id), placing_invulnerable)
	if soldier != null and placing_casualty != Lab.Casualty.NONE:
		_lab.wound_soldier(soldier, placing_casualty)
		if placing_casualty in LEG_CASUALTIES:
			_lab.hud.add_log("%s herido en la pierna: se venda cuando está tranquilo (sin supresión ni enemigos a la vista) o a cubierto" % soldier.entity_id)
		elif placing_casualty == Lab.Casualty.ARM_RIGHT:
			_lab.hud.add_log("%s herido en el brazo: va a curarlo el compañero libre más cercano (o clic derecho sobre él con otro seleccionado)" % soldier.entity_id)
	return soldier


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.keycode
		var casualty := _casualty_for_key(key)
		if casualty != Lab.Casualty.NONE:
			toggle_casualty(casualty)
		else:
			match key:
				KEY_1:
					toggle_placing(Lab.FACTION_ID)
				KEY_2:
					toggle_placing(LabField.HOSTILE_FACTION_ID)
				KEY_6:
					toggle_placing(Lab.FACTION_ID, true)
				KEY_7:
					toggle_placing(LabField.HOSTILE_FACTION_ID, true)
				KEY_TAB:
					switch_controlled_faction()
				KEY_ESCAPE:
					if not is_placing():
						return
					stop_placing()
				_:
					return
		get_viewport().set_input_as_handled()
		return
	if not is_placing() or not event is InputEventMouseButton:
		return
	var button: InputEventMouseButton = event
	if button.button_index == MOUSE_BUTTON_LEFT:
		if not button.pressed:
			_pending_click = button.position
		get_viewport().set_input_as_handled()
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		if not button.pressed:
			stop_placing()
		get_viewport().set_input_as_handled()


func _casualty_for_key(key: Key) -> Lab.Casualty:
	for kind: Lab.Casualty in CASUALTY_BUTTONS:
		if CASUALTY_BUTTONS[kind][1] == key:
			return kind
	return Lab.Casualty.NONE


func _physics_process(_delta: float) -> void:
	if _pending_click == null:
		return
	var screen_pos: Vector2 = _pending_click
	_pending_click = null
	place_at(screen_pos)


func _refresh() -> void:
	_blue_button.text = "+ Azul (1)"
	_red_button.text = "+ Rojo (2)"
	_blue_button.set_pressed_no_signal(placing_faction == Lab.FACTION_ID and not placing_invulnerable)
	_red_button.set_pressed_no_signal(placing_faction == LabField.HOSTILE_FACTION_ID and not placing_invulnerable)
	for faction: String in _test_buttons:
		(_test_buttons[faction] as Button).set_pressed_no_signal(placing_faction == faction and placing_invulnerable)
	for kind: Lab.Casualty in _casualty_buttons:
		(_casualty_buttons[kind] as Button).set_pressed_no_signal(placing_casualty == kind)
	var controlled: String = FACTION_NAMES.get(_lab.controlled_faction_id, _lab.controlled_faction_id)
	_control_button.text = "Mandas: %s (Tab)" % controlled
	_fire_option.select(test_fire)
	if test_fire != 0:
		_hint.text = "Clic izquierdo: %s donde apuntas\nClic derecho o Esc: terminar" % TEST_FIRE_OPTIONS[test_fire][0].to_lower()
	elif placing_casualty != Lab.Casualty.NONE:
		_hint.text = "Clic izquierdo en el suelo: añadir %s, bando %s\nClic derecho o Esc: terminar" % [
			CASUALTY_BUTTONS[placing_casualty][2], controlled]
	elif not placing_faction.is_empty():
		_hint.text = "Clic izquierdo en el suelo: añadir %s\nClic derecho o Esc: terminar" % FACTION_NAMES[placing_faction]
		if placing_invulnerable:
			_hint.text = "Vida infinita: %s de prueba\nClic en suelo; clic derecho o Esc: terminar" % FACTION_NAMES[placing_faction]
	else:
		_hint.text = "Elige un bando o un herido para añadir soldados"


## JUG-297: controles de prueba de quien lo usa (guardar el campo, tejados…), al pie de este panel.
func add_extra(control: Control) -> void:
	_column.add_child(control)


## Baja el panel `pixels` (el HUD BMIS tiene su botón «PRUEBAS» en esa esquina).
func set_top_margin(pixels: float) -> void:
	_panel.offset_top = pixels
	_panel.offset_bottom = pixels

class_name BmisHud
extends Control

## JUG-297 (doc 21): HUD BMIS de la partida. Arma los módulos de abajo (monitor, estado de la unidad y matriz),
## la barra de arriba y los avisos, y los une con el juego: lee la selección y manda por `CommandInput` y
## `VehicleForce`, como las teclas. El HUD anterior queda debajo, escondido: sigue dando el recuadro de
## selección, el registro y el panel de datos completos.
##
## JUG-322: los módulos van sueltos, sin chapa que los una, y el campo se ve y se toca entre ellos. El estado de
## la unidad y la matriz solo están con algo elegido (o con la página de escuadrones abierta).
##
## Medidas: todo está en px de la lámina de 2688 × 1512; `unit` los pasa a la pantalla, con el tamaño que eligió
## el jugador (`HudSettings.hud_scale()`).

const MONITOR_SCALE: float = 0.694
const EDGE: float = 16.0
## El centro de la cámara queda esta fracción más arriba, por los módulos. No cambia al elegir o soltar: movería
## el campo debajo del puntero.
const CAMERA_BIAS: float = 0.09
## Lo que tardan en subir o bajar los módulos que dependen de la selección.
const SLIDE_SECONDS: float = 0.16
const SQUADS_REFRESH_SECONDS: float = 0.25

var state := BmisState.new()
var unit: float = 1.0
var _lab: Lab
var _tools_panel: Control
var _vehicle_actions: BmisVehicleActions
var _infantry_actions: BmisInfantryActions
## JUG-303: apoyos del comandante (F1–F5).
var commander := CommanderPanel.new()
## JUG-299: la vista del artillero (null sin vehículos).
var gunner_view: GunnerView
## 0: los módulos de la selección están escondidos; 1: en su lugar.
var _shown: float = 0.0
var _squads_left: float = 0.0

@onready var top_bar: BmisTopBar = $TopBar
@onready var feed: EventFeed = $EventFeed
@onready var dock: Control = $Dock
@onready var monitor: BmisMonitor = $Dock/Monitor
@onready var unit_panel: BmisUnitPanel = $Dock/UnitPanel
@onready var matrix: BmisActionMatrix = $Dock/ActionMatrix
@onready var squads_button: Button = $Dock/SquadsButton
@onready var tools_button: Button = $ToolsButton


func setup(lab: Lab) -> void:
	_lab = lab
	top_bar.setup(lab)
	monitor.setup(lab, state)
	unit_panel.setup(state, lab.cover, lab.squads)
	lab.selection.selection_changed.connect(func(_ids: Array[String]) -> void: _read_selection())
	lab.selection.vehicles_selection_changed.connect(func(_vehicles: Array[TrackedVehicle]) -> void: _read_selection())
	lab.hud.logged.connect(_on_logged)
	lab.minimap.visible = false
	lab.squad_panel.collapsed = true
	monitor.menu_pressed.connect(lab.game_menu.open)
	tools_button.toggled.connect(HudSettings.shared().set_show_tools)
	add_child(commander)
	commander.setup(lab)
	_bind_actions()
	squads_button.pressed.connect(matrix.show_page.bind(BmisActionMatrix.SQUADS))
	HudSettings.shared().changed.connect(_layout)
	_apply_settings()
	_refresh_monitor()
	resized.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if _lab == null:
		return
	_squads_left -= delta
	if _squads_left <= 0.0:
		_squads_left = SQUADS_REFRESH_SECONDS
		squads_button.text = "ESCUADRONES (%d)" % _squad_count()
		squads_button.disabled = _squad_count() == 0
	var target := 1.0 if wants_modules() else 0.0
	if _shown != target:
		# Sin la cámara lenta: la interfaz va siempre a su ritmo.
		_shown = move_toward(_shown, target, delta / maxf(Engine.time_scale, 0.01) / SLIDE_SECONDS)
		_place_modules()


## Si hacen falta el estado de la unidad y la matriz. Sin selección, la matriz solo sirve para los escuadrones.
func wants_modules() -> bool:
	return not state.soldiers.is_empty() or not state.vehicles.is_empty() or matrix.page == BmisActionMatrix.SQUADS


## Los vehículos de la partida: el mapa los muestra y sus órdenes van en la matriz (JUG-298).
func add_vehicles(force: VehicleForce) -> void:
	state.vehicle_force = force
	monitor.map.vehicle_force = force
	for v in force.vehicles:
		unit_panel.wireframe.warm_up(v)
	_vehicle_actions = BmisVehicleActions.new(state, force)
	_vehicle_actions.bind(matrix)
	gunner_view = GunnerView.new()
	get_parent().add_child(gunner_view)
	get_parent().move_child(gunner_view, get_index() + 1)
	gunner_view.setup(_lab, force, monitor.map)
	gunner_view.opened.connect(_on_gunner_opened)
	gunner_view.closed.connect(_on_gunner_closed)
	monitor.gunner_pressed.connect(open_gunner_view)
	_lab.command_input.gunner_view_requested.connect(open_gunner_view)


## Pone al jugador en la mira del vehículo elegido (el primero, si son varios).
func open_gunner_view() -> void:
	if gunner_view == null or gunner_view.is_open() or state.vehicles.is_empty():
		return
	var reason := gunner_view.open(state.vehicles[0])
	if not reason.is_empty():
		feed.push("[VEH] No se puede tomar la mira: %s" % reason)
		return


func _on_gunner_opened() -> void:
	visible = false
	if _tools_panel != null:
		_tools_panel.visible = false


func _on_gunner_closed(reason: String) -> void:
	visible = true
	_apply_settings()
	_read_selection()
	if not reason.is_empty():
		feed.push("[VEH] Vista del artillero: %s" % reason)


## Lo que solo sirve para probar: se muestra o se esconde con el botón «PRUEBAS».
func set_tools(panel: Control) -> void:
	_tools_panel = panel
	_apply_settings()


## Las órdenes que salieron bien no se avisan (ya se ven en el campo); lo rechazado y lo demás, sí.
func _on_logged(message: String) -> void:
	if not (message.begins_with("[CMD]") and message.contains(" 0 rechazada(s)")):
		feed.push(message)


func _bind_actions() -> void:
	var input := _lab.command_input
	var has_soldiers := func() -> bool: return not state.soldiers.is_empty()
	matrix.bind("hold_fire", func() -> void: input.set_fire_stance(Soldier.FireStance.HOLD_FIRE), has_soldiers,
		func() -> bool: return _all_have(Soldier.FireStance.HOLD_FIRE))
	matrix.bind("fire_at_will", func() -> void: input.set_fire_stance(Soldier.FireStance.FIRE_AT_WILL), has_soldiers,
		func() -> bool: return _all_have(Soldier.FireStance.FIRE_AT_WILL))
	# Con soldados y vehículos elegidos, esta tecla pasa a las órdenes del vehículo.
	matrix.bind_checked("squads", _press_squads, _squads_refusal,
		func() -> bool: return state.vehicles.is_empty() and not _lab.squad_panel.collapsed, _squads_face)
	_infantry_actions = BmisInfantryActions.new(_lab)
	_infantry_actions.bind(matrix)
	matrix.bind_checked("vehicle_back", _leave_vehicle_page, func() -> String: return "")


func _press_squads() -> void:
	if not state.vehicles.is_empty():
		matrix.show_page(BmisActionMatrix.VEHICLE)
	else:
		matrix.show_page(BmisActionMatrix.SQUADS)


func _squads_refusal() -> String:
	return "" if not state.vehicles.is_empty() or _squad_count() > 0 else "no quedan escuadrones"


func _squads_face() -> Dictionary:
	if not state.vehicles.is_empty():
		return {"label": "ÓRDENES DEL\nVEHÍCULO", "icon": "escort", "help": "Pasa a las órdenes del vehículo elegido"}
	return {"label": "ESCUADRO-\nNES (%d)" % _squad_count(), "icon": "squads"}


func _squad_count() -> int:
	return _lab.squads.squads_of(_lab.controlled_faction_id).size()


func _leave_vehicle_page() -> void:
	if state.soldiers.is_empty():
		_lab.selection.clear_selection()
	matrix.show_page(BmisActionMatrix.INFANTRY)


func _all_have(stance: Soldier.FireStance) -> bool:
	return not state.soldiers.is_empty() and state.soldiers.all(func(s: Soldier) -> bool: return is_instance_valid(s) and s.fire_stance == stance)


func _read_selection() -> void:
	state.set_selection(_lab.selection.selected_units(), _lab.selection.selected_vehicles())
	matrix.show_page(BmisActionMatrix.VEHICLE if not state.vehicles.is_empty() and state.soldiers.is_empty() else BmisActionMatrix.INFANTRY)
	matrix.refresh()
	_refresh_monitor()


func _refresh_monitor() -> void:
	var v: TrackedVehicle = state.vehicles[0] if not state.vehicles.is_empty() and is_instance_valid(state.vehicles[0]) else null
	monitor.set_vehicle(v, VehicleManualControl.refusal_for(v) if v != null else "elige un vehículo")


func _apply_settings() -> void:
	var settings := HudSettings.shared()
	theme = BmisTheme.controls()
	_lab.squad_panel.theme = theme
	_lab.hud.set_panel_visible(settings.show_full_data)
	tools_button.set_pressed_no_signal(settings.show_tools)
	if _tools_panel != null:
		_tools_panel.theme = theme
		_tools_panel.visible = settings.show_tools
	monitor.refresh_font()
	matrix.refresh_font()
	unit_panel.queue_redraw()
	commander.refresh_font()
	feed.position.y = 330.0 * unit if settings.show_full_data else top_bar.bottom() + 10.0 * unit


func _layout() -> void:
	var reference := BmisTheme.REFERENCE
	var scale_factor := HudSettings.shared().hud_scale()
	unit = minf(size.x / reference.x, size.y / reference.y) * scale_factor
	if unit <= 0.0:
		return
	top_bar.set_unit(unit)
	commander.set_unit(unit, size)
	_lab.tactical_camera.view_bias = CAMERA_BIAS * scale_factor
	var monitor_unit := unit * MONITOR_SCALE
	monitor.set_unit(monitor_unit)
	monitor.position = Vector2(EDGE * unit, size.y - monitor.size.y - EDGE * unit)
	matrix.set_unit(unit)
	unit_panel.set_unit(unit)
	_place_modules()
	_lab.squad_panel.bottom_margin = int(monitor.size.y + 2.0 * EDGE * unit)
	_apply_settings()
	feed.position.x = 14.0
	feed.size.x = minf(430.0, size.x * 0.3)


## El estado de la unidad y la matriz, a la altura que les toca según `_shown`.
func _place_modules() -> void:
	var margin := EDGE * unit
	var hidden_by := (matrix.size.y + margin) * (1.0 - ease(_shown, 0.4))
	matrix.position = Vector2(size.x - matrix.size.x - margin, size.y - matrix.size.y - margin + hidden_by)
	# En pantallas más anchas, el centro queda a mitad de camino.
	var left := monitor.position.x + monitor.size.x
	unit_panel.position = Vector2(left + (matrix.position.x - left - unit_panel.size.x) * 0.5, matrix.position.y)
	matrix.visible = _shown > 0.0
	unit_panel.visible = _shown > 0.0
	squads_button.visible = _shown <= 0.0

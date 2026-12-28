class_name BmisHud
extends Control

## JUG-297 (doc 21): HUD BMIS de la partida. Arma la consola de abajo (monitor, estado de la unidad y matriz),
## la barra de arriba y los avisos, y los une con el juego: lee la selección y manda por `CommandInput` y
## `VehicleForce`, como las teclas. El HUD anterior queda debajo, escondido: sigue dando el recuadro de
## selección, el registro y el panel de datos completos.
##
## Medidas: todo está en px de la lámina de 2688 × 1512; `unit` los pasa a la pantalla.

const MONITOR_SCALE: float = 0.694
const MONITOR_X: float = 45.0
const DOCK_HEIGHT: float = 508.0
const PANEL_TOP: float = 1031.0
const EDGE: float = 25.0
## Con la consola tapando el tercio de abajo, el centro de lo que se ve queda esta fracción más arriba.
const CAMERA_BIAS: float = 0.15
const DOCK: Texture2D = preload("res://assets/ui/bmis/dock_base.png")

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

@onready var top_bar: BmisTopBar = $TopBar
@onready var feed: EventFeed = $EventFeed
@onready var dock: Control = $Dock
@onready var monitor: BmisMonitor = $Dock/Monitor
@onready var unit_panel: BmisUnitPanel = $Dock/UnitPanel
@onready var matrix: BmisActionMatrix = $Dock/ActionMatrix
@onready var tools_button: Button = $ToolsButton


func setup(lab: Lab) -> void:
	_lab = lab
	dock.draw.connect(_draw_dock)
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
	HudSettings.shared().changed.connect(_apply_settings)
	_apply_settings()
	_refresh_monitor()
	lab.tactical_camera.view_bias = CAMERA_BIAS
	resized.connect(_layout)
	_layout()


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
	unit = minf(size.x / reference.x, size.y / reference.y)
	if unit <= 0.0:
		return
	top_bar.set_unit(unit)
	var floor_y := size.y
	commander.set_unit(unit, size)
	dock.position = Vector2(0, floor_y - DOCK_HEIGHT * unit)
	dock.size = Vector2(size.x, DOCK_HEIGHT * unit)
	var monitor_unit := unit * MONITOR_SCALE
	monitor.set_unit(monitor_unit)
	monitor.position = Vector2(MONITOR_X * unit, dock.size.y - monitor.size.y - 4.0 * unit)
	var panel_y := dock.size.y - (reference.y - PANEL_TOP) * unit
	matrix.set_unit(unit)
	matrix.position = Vector2(size.x - matrix.size.x - EDGE * unit, panel_y)
	unit_panel.set_unit(unit)
	# En pantallas más anchas, el centro queda a mitad de camino.
	var left := monitor.position.x + monitor.size.x
	unit_panel.position = Vector2(left + (matrix.position.x - left - unit_panel.size.x) * 0.5, panel_y)
	_lab.squad_panel.bottom_margin = int(monitor.size.y + 14.0 * unit)
	_apply_settings()
	feed.position.x = 14.0
	feed.size.x = minf(430.0, size.x * 0.3)
	monitor.map.dock_top = dock.position.y
	dock.queue_redraw()


func _draw_dock() -> void:
	var scale_px := unit
	var tile := DOCK.get_width() * scale_px
	var x := 0.0
	while x < dock.size.x:
		dock.draw_texture_rect(DOCK, Rect2(x, 0, tile + 1.0, dock.size.y + 2.0), false)
		x += tile

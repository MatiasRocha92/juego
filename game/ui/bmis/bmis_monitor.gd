class_name BmisMonitor
extends Control

## JUG-297: monitor de la consola: el marco, la pantalla y las nueve teclas de la derecha. Cada tecla avisa al
## estado (`BmisState`); la pantalla muestra la señal elegida. Las teclas de señales que todavía no existen
## están apagadas y su texto de ayuda lo dice.

signal menu_pressed
signal gunner_pressed

const FRAME: Texture2D = preload("res://assets/ui/bmis/monitor_frame.png")
const FRAME_SIZE: Vector2 = Vector2(1389, 961)
const SCREEN: Rect2 = Rect2(188, 118, 970, 728)
const KEY_CENTERS: Array[int] = [145, 229, 313, 397, 481, 565, 649, 733, 817]
const KEY_X: float = 1240.0
const KEY_SIZE: Vector2 = Vector2(131, 52)
const NOT_YET: String = "Sin señal todavía"
const ONLY_GUNNER: String = "En la vista del artillero"
const GUNNER_HELP: String = "Toma la mira del vehículo elegido: apuntas, tiras y manejas (V)"
## [nombre, rótulo, ayuda].
const KEYS: Array[Array] = [
	["Map", "MAPA", "Mapa táctico. Clic en el mapa: lleva la cámara ahí"],
	["Gunner", "ARTILLERO", GUNNER_HELP],
	["Drone", "DRONE", NOT_YET + ": en el juego aún no hay drones"],
	["Pov", "POV", "Cámara del conductor del vehículo elegido"],
	["Zoom", "ZOOM", "Aumento del mapa: 1x, 2x, 4x (con aumento sigue a la cámara)"],
	["Vision", "MODO", ONLY_GUNNER + ": día, térmica o noche"],
	["Filter", "FILTRO", ONLY_GUNNER + ": lo caliente en blanco o en negro"],
	["Menu", "MENU", "Menú, teclas y ayudas (Esc)"],
	["Back", "< BACK /\nRETORNO", "Vuelve al mapa entero"],
]

var state: BmisState
var map := TacticalMap.new()
var feed := DriverFeed.new()
var keys: Dictionary[String, BmisKey] = {}
var map_title: String = ""
var _unit: float = 1.0
var _vehicle: TrackedVehicle
var _overlay := Control.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(map)
	add_child(feed)
	_overlay.name = "Overlay"
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	for entry in KEYS:
		var key := BmisKey.new()
		key.name = entry[0]
		key.label = entry[1]
		key.tooltip_text = entry[2]
		key.disabled = String(entry[2]).begins_with(NOT_YET) or String(entry[2]).begins_with(ONLY_GUNNER)
		keys[entry[0]] = key
		add_child(key)


func setup(lab: Lab, new_state: BmisState) -> void:
	state = new_state
	map.setup(lab)
	var play := lab as MapLab
	map_title = play.map.display_name.to_upper() if play != null and play.map != null else String(lab.name).to_upper()
	keys["Map"].pressed.connect(func() -> void: state.select_source(BmisState.Source.MAP))
	keys["Gunner"].pressed.connect(gunner_pressed.emit)
	keys["Pov"].pressed.connect(func() -> void: state.select_source(BmisState.Source.MAP if state.source == BmisState.Source.POV else BmisState.Source.POV))
	keys["Zoom"].pressed.connect(state.cycle_zoom)
	keys["Menu"].pressed.connect(menu_pressed.emit)
	keys["Back"].pressed.connect(state.go_back)
	state.zoom_changed.connect(map.set_zoom)
	state.zoom_changed.connect(func(_zoom: float) -> void: _overlay.queue_redraw())
	state.source_changed.connect(func(_source: BmisState.Source) -> void: _refresh())
	_refresh()


func unit() -> float:
	return _unit


## Vehículo elegido (null: ninguno): su cámara y por qué no se puede tomar su mira ("" si se puede).
func set_vehicle(v: TrackedVehicle, gunner_refusal: String) -> void:
	state.set_signal(BmisState.Source.POV, v != null)
	keys["Pov"].disabled = v == null
	keys["Gunner"].disabled = not gunner_refusal.is_empty()
	keys["Gunner"].tooltip_text = GUNNER_HELP if gunner_refusal.is_empty() else "%s.\nAhora no: %s" % [GUNNER_HELP, gunner_refusal]
	_vehicle = v
	_refresh()


## Coloca todo para que el marco mida `FRAME_SIZE * unit`.
func set_unit(new_unit: float) -> void:
	_unit = new_unit
	size = FRAME_SIZE * _unit
	feed.place(Rect2(SCREEN.position * _unit, SCREEN.size * _unit))
	map.position = SCREEN.position * _unit
	map.size = SCREEN.size * _unit
	map.refresh_view()
	_overlay.position = map.position
	_overlay.size = map.size
	for i in KEYS.size():
		var key := keys[KEYS[i][0]]
		key.unit = _unit
		key.position = Vector2(KEY_X, KEY_CENTERS[i] - KEY_SIZE.y * 0.5) * _unit
		key.size = KEY_SIZE * _unit
	queue_redraw()
	_overlay.queue_redraw()


func refresh_font() -> void:
	_overlay.queue_redraw()
	for key: BmisKey in keys.values():
		key.queue_redraw()


func _refresh() -> void:
	var showing_map := state.source == BmisState.Source.MAP
	map.visible = showing_map
	feed.show_vehicle(_vehicle if state.source == BmisState.Source.POV else null)
	keys["Map"].lit = showing_map
	keys["Pov"].lit = state.source == BmisState.Source.POV
	keys["Zoom"].disabled = not showing_map
	_overlay.queue_redraw()


func _draw() -> void:
	draw_texture_rect(FRAME, Rect2(Vector2.ZERO, size), false)


func _draw_overlay() -> void:
	var px := BmisTheme.font_px(23.0, _unit)
	var pad := 10.0 * _unit
	if state != null and state.source == BmisState.Source.POV:
		_tag("POV // %s" % (_vehicle.definition.display_name.to_upper() if is_instance_valid(_vehicle) else ""), Vector2(pad, pad), px, false)
		return
	_tag("MAPA // %s" % map_title, Vector2(pad, pad), px, false)
	_tag("ZOOM %dx" % roundi(state.map_zoom() if state != null else 1.0), Vector2(_overlay.size.x - pad, pad), px, true)
	_tag("N", Vector2(_overlay.size.x * 0.5, pad), px, false)
	# Escala: un cuadro de la cuadrícula.
	var view := map.view_rect()
	if not view.has_area():
		return
	var step := map.grid_step()
	var length := step / view.size.x * _overlay.size.x
	var from := Vector2(pad, _overlay.size.y - pad)
	_overlay.draw_polyline(PackedVector2Array([from - Vector2(0, 7 * _unit), from, from + Vector2(length, 0), from + Vector2(length, -7 * _unit)]), BmisTheme.TEXT, 1.5)
	BmisTheme.text(_overlay, from + Vector2(length + pad, -px * 1.05), "%d m" % roundi(step), px, BmisTheme.TEXT)


func _tag(value: String, at: Vector2, px: int, from_right: bool) -> void:
	var width := BmisTheme.font().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box := Rect2(at.x - (width + 12 * _unit if from_right else 0.0), at.y, width + 12 * _unit, px * 1.35)
	_overlay.draw_rect(box, Color(0, 0, 0, 0.7), true)
	_overlay.draw_rect(box, Color(BmisTheme.TEXT, 0.55), false, 1.0)
	BmisTheme.text(_overlay, box.position + Vector2(6 * _unit, px * 0.08), value, px)

class_name BmisUnitPanel
extends Control

## JUG-297: módulo central de la consola: qué está elegido y cómo está (`UnitReadout`). Con un vehículo, el
## dibujo de sus piezas (VehicleDamageSchematic) y el detalle del daño; con soldados, un renglón por cada uno.
## Solo lee. El dibujo en alambre con el modelo real es la etapa 3 del HUD.

const FRAME: Texture2D = preload("res://assets/ui/bmis/unit_frame.png")
const PORTRAIT: Texture2D = preload("res://assets/ui/bmis/portrait_crew.png")
const FRAME_SIZE: Vector2 = Vector2(933, 461)
const MAIN: Rect2 = Rect2(70, 52, 574, 364)
const SIDE: Rect2 = Rect2(660, 52, 196, 364)
const PORTRAIT_HEIGHT: float = 146.0
const SCHEMATIC: Rect2 = Rect2(80, 92, 170, 280)
const REFRESH_SECONDS: float = 0.2
const MEMBER_ROW: float = 30.0

var readout := UnitReadout.new()
var schematic := VehicleDamageSchematic.new()
var _state: BmisState
var _cover: CoverService
var _squads: SquadRoster
var _unit: float = 1.0
var _left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	schematic.name = "Schematic"
	schematic.custom_minimum_size = Vector2.ZERO
	schematic.visible = false
	add_child(schematic)


func setup(state: BmisState, cover: CoverService, squads: SquadRoster) -> void:
	_state = state
	_cover = cover
	_squads = squads
	state.selection_changed.connect(refresh)
	refresh()


func set_unit(unit: float) -> void:
	_unit = unit
	size = FRAME_SIZE * unit
	schematic.position = SCHEMATIC.position * unit
	schematic.size = SCHEMATIC.size * unit
	schematic.set_vehicle(readout.vehicle)
	queue_redraw()


func refresh() -> void:
	_left = REFRESH_SECONDS
	readout = UnitReadout.of(_state, _cover, _squads)
	if schematic.vehicle != readout.vehicle:
		schematic.set_vehicle(readout.vehicle)
	schematic.visible = readout.vehicle != null
	queue_redraw()


func _process(delta: float) -> void:
	if _state == null or not is_visible_in_tree():
		return
	_left -= delta
	if _left <= 0.0:
		refresh()


func _draw() -> void:
	draw_texture_rect(FRAME, Rect2(Vector2.ZERO, size), false)
	var u := _unit
	draw_rect(Rect2(MAIN.position * u, MAIN.size * u), Color(BmisTheme.AMBER_DIM, 0.45), false, 1.0)
	# Franja de abajo: quién es.
	var px := BmisTheme.font_px(21.0, u)
	var strip := Rect2(MAIN.position.x * u, (MAIN.end.y - 32) * u, MAIN.size.x * u, 32 * u)
	draw_rect(strip, Color(BmisTheme.AMBER_DIM, 0.16), true)
	px = BmisTheme.fit_px(readout.title, px, strip.size.x - 20 * u)
	BmisTheme.text(self, strip.position + Vector2(10 * u, (strip.size.y - px * 1.25) * 0.5), readout.title, px, BmisTheme.AMBER)
	if not readout.status.is_empty():
		var tag_px := BmisTheme.font_px(17.0, u)
		var width := BmisTheme.font(true).get_string_size(readout.status, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_px).x
		var tag := Rect2((MAIN.position + Vector2(10, 9)) * u, Vector2(width + 14 * u, tag_px * 1.4))
		draw_rect(tag, Color(readout.status_color, 0.14), true)
		draw_rect(tag, Color(readout.status_color, 0.7), false, 1.0)
		BmisTheme.text(self, tag.position + Vector2(7 * u, tag_px * 0.1), readout.status, tag_px, readout.status_color, true)
	if readout.vehicle != null:
		_draw_vehicle_lines()
	elif not readout.members.is_empty():
		_draw_members()
	else:
		BmisTheme.text(self, Vector2(MAIN.position.x, MAIN.get_center().y - 20) * u, "ELEGÍ SOLDADOS O UN VEHÍCULO",
			BmisTheme.font_px(19.0, u), Color(BmisTheme.AMBER, 0.4), false, MAIN.size.x * u, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_side()


func _draw_vehicle_lines() -> void:
	var u := _unit
	var px := BmisTheme.font_px(16.5, u)
	var at := Vector2(SCHEMATIC.end.x + 14, MAIN.position.y + 12) * u
	var width := (MAIN.end.x - 8) * u - at.x
	var bottom := (MAIN.end.y - 36) * u
	for i in readout.lines.size():
		var row: Array = readout.lines[i]
		if at.y + px * 2.6 > bottom and i < readout.lines.size() - 1:
			BmisTheme.text(self, at, "… %d más" % (readout.lines.size() - i), px, BmisTheme.TEXT_DIM)
			return
		var indent := (String(row[0]).length() - String(row[0]).strip_edges(true, false).length()) * px * 0.6
		for part in BmisTheme.wrap(row[0], px, width - indent):
			BmisTheme.text(self, at + Vector2(indent, 0), part, px, row[1], false, width - indent)
			at.y += px * 1.3


func _draw_members() -> void:
	var u := _unit
	var px := BmisTheme.font_px(18.0, u)
	var left := (MAIN.position.x + 12) * u
	var y := (MAIN.position.y + 46) * u
	var row := maxf(MEMBER_ROW * u, px * 1.4)
	var room := int(((MAIN.end.y - 36) * u - y) / row)
	var shown := mini(readout.members.size(), room if readout.members.size() <= room else room - 1)
	for i in shown:
		var member: Array = readout.members[i]
		BmisTheme.text(self, Vector2(left, y), member[0], px, BmisTheme.TEXT, false, 120 * u)
		var color := BmisTheme.level_color(member[1])
		BmisTheme.bar(self, Rect2(left + 126 * u, y + px * 0.25, 92 * u, px * 0.8), member[1], color, 8)
		BmisTheme.text(self, Vector2(left + 228 * u, y), member[2], px, BmisTheme.AMBER, false, 40 * u)
		BmisTheme.text(self, Vector2(left + 270 * u, y), member[3], px, BmisTheme.TEXT_DIM, false, (MAIN.end.x - 8) * u - left - 270 * u)
		y += row
	if shown < readout.members.size():
		BmisTheme.text(self, Vector2(left, y), "… y %d más" % (readout.members.size() - shown), px, BmisTheme.TEXT_DIM)


func _draw_side() -> void:
	var u := _unit
	var x := SIDE.position.x * u
	var width := SIDE.size.x * u
	var frame := Rect2(x, SIDE.position.y * u, width, PORTRAIT_HEIGHT * u)
	if readout.vehicle != null:
		var scale_px := frame.size.y / PORTRAIT.get_height()
		var picture := Vector2(PORTRAIT.get_width(), PORTRAIT.get_height()) * scale_px
		draw_texture_rect(PORTRAIT, Rect2(frame.position + Vector2((width - picture.x) * 0.5, 0), picture), false,
			Color(0.4, 0.4, 0.4) if readout.integrity <= 0.0 else Color.WHITE)
	elif not readout.members.is_empty():
		var side := frame.size.y * 0.95
		draw_texture_rect(preload("res://assets/ui/bmis/icon_cqb.png"), Rect2(frame.get_center() - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, BmisTheme.AMBER)
	draw_rect(frame, Color(BmisTheme.AMBER_DIM, 0.6), false, 1.0)
	var px := BmisTheme.font_px(18.0, u)
	var y := frame.end.y + 8 * u
	var line := px * 1.3
	if readout.integrity >= 0.0:
		var color := BmisTheme.level_color(readout.integrity)
		BmisTheme.text(self, Vector2(x, y), "INTEGRIDAD", px)
		BmisTheme.text(self, Vector2(x, y), "%d%%" % roundi(readout.integrity * 100.0), px, color, true, width, HORIZONTAL_ALIGNMENT_RIGHT)
		BmisTheme.bar(self, Rect2(x, y + line, width, 14 * u), readout.integrity, color)
	y += line + 22 * u
	if not readout.ammo.is_empty():
		BmisTheme.text(self, Vector2(x, y), "MUNICIÓN", px)
		var small := BmisTheme.font_px(16.5, u)
		y += line
		for value in readout.ammo:
			for part in BmisTheme.wrap(value, small, width):
				BmisTheme.text(self, Vector2(x, y), part, small, BmisTheme.AMBER)
				y += small * 1.25
		y += 6 * u
	if not readout.speed.is_empty():
		BmisTheme.text(self, Vector2(x, y), "VELOC.", px)
		BmisTheme.text(self, Vector2(x, y), readout.speed, px, BmisTheme.AMBER, false, width, HORIZONTAL_ALIGNMENT_RIGHT)

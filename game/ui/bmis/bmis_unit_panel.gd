class_name BmisUnitPanel
extends Control

## JUG-297: módulo central de la consola: qué está elegido y cómo está (`UnitReadout`). Con un vehículo, el
## modelo en alambre con cada pieza del color de su daño (VehicleWireframe, JUG-301), lo que anda mal y quién va adentro;
## con soldados, un renglón por cada uno. A la derecha, quién manda: el vehículo o el jefe del escuadrón y su jerarquía.
## Solo lee.

const FRAME: Texture2D = preload("res://assets/ui/bmis/unit_frame.png")
const FRAME_SIZE: Vector2 = Vector2(933, 461)
const MAIN: Rect2 = Rect2(70, 52, 574, 364)
const SIDE: Rect2 = Rect2(660, 52, 196, 364)
const NAME_HEIGHT: float = 146.0
const WIREFRAME: Rect2 = Rect2(150, 54, 490, 290)
const TEXT_WIDTH: float = 176.0
const REFRESH_SECONDS: float = 0.2
const MEMBER_ROW: float = 30.0

var readout := UnitReadout.new()
var wireframe := VehicleWireframe.new()
var _overlay := Control.new()
var _state: BmisState
var _cover: CoverService
var _squads: SquadRoster
var _unit: float = 1.0
var _left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Sin texto propio Godot no pide _get_tooltip.
	tooltip_text = " "
	wireframe.name = "Wireframe"
	wireframe.visible = false
	add_child(wireframe)
	# Los textos y la gente van encima del dibujo.
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(func() -> void:
		if readout.vehicle != null:
			_draw_vehicle_lines())
	add_child(_overlay)


func setup(state: BmisState, cover: CoverService, squads: SquadRoster) -> void:
	_state = state
	_cover = cover
	_squads = squads
	state.selection_changed.connect(refresh)
	refresh()


func set_unit(unit: float) -> void:
	_unit = unit
	size = FRAME_SIZE * unit
	wireframe.position = WIREFRAME.position * unit
	wireframe.size = WIREFRAME.size * unit
	queue_redraw()


func refresh() -> void:
	_left = REFRESH_SECONDS
	readout = UnitReadout.of(_state, _cover, _squads)
	wireframe.set_vehicle(readout.vehicle)
	wireframe.visible = readout.vehicle != null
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
	_overlay.queue_redraw()
	if not readout.members.is_empty():
		_draw_members()
	elif readout.vehicle == null:
		BmisTheme.text(self, Vector2(MAIN.position.x, MAIN.get_center().y - 20) * u, "ELIGE SOLDADOS O UN VEHÍCULO",
			BmisTheme.font_px(19.0, u), Color(BmisTheme.AMBER, 0.4), false, MAIN.size.x * u, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_side()


## Sobre el dibujo: lo que hace y lo que anda mal. El resto está en la ayuda del ratón.
func _draw_vehicle_lines() -> void:
	var u := _unit
	var px := BmisTheme.font_px(16.0, u)
	var at := Vector2(MAIN.position.x + 11, MAIN.position.y + 44) * u
	# Con el HUD chico la letra no baja del mínimo: el ancho la acompaña, para que los renglones corten igual.
	var width := TEXT_WIDTH * px / 16.0
	var bottom := (MAIN.end.y - 40) * u
	for i in readout.alerts.size():
		var row: Array = readout.alerts[i]
		var parts := BmisTheme.wrap(row[0], px, width)
		if at.y + px * 1.25 * (parts.size() + 1) > bottom and i < readout.alerts.size() - 1:
			_shadowed(at, "… %d más" % (readout.alerts.size() - i), px, BmisTheme.TEXT_DIM)
			break
		for part in parts:
			_shadowed(at, part, px, row[1])
			at.y += px * 1.25
		at.y += px * 0.15
	_draw_crew()


func _shadowed(at: Vector2, value: String, px: int, color: Color) -> void:
	BmisTheme.text(_overlay, at + Vector2.ONE, value, px, Color(0, 0, 0, 0.85))
	BmisTheme.text(_overlay, at, value, px, color)


## Quién va adentro, abajo a la derecha: conductor, artillero y comandante; después, los pasajeros.
func _draw_crew() -> void:
	var crew := readout.vehicle.crew
	if crew == null:
		return
	var u := _unit
	var x := (MAIN.end.x - 12) * u
	var y := (MAIN.end.y - 72) * u
	for i in range(readout.vehicle.definition.passenger_capacity - 1, -1, -1):
		x -= 15 * u
		_person(Vector2(x, y + 6 * u), 26 * u, crew.occupant("passenger_%d" % i))
	x -= 14 * u
	for i in range(VehicleCrew.CREW_ROLES.size() - 1, -1, -1):
		x -= 20 * u
		_person(Vector2(x, y), 32 * u, crew.occupant(VehicleCrew.CREW_ROLES[i]))


func _person(at: Vector2, height: float, who: Soldier) -> void:
	var color := Color(BmisTheme.GREY, 0.5)
	if who != null:
		color = BmisTheme.GREY if who.health.state == HealthComponent.State.DEAD else VehicleDamageSchematic.health_color(who)
	var head := height * 0.17
	var body := Rect2(at + Vector2(0, head * 2.3), Vector2(height * 0.42, height - head * 2.3))
	if who == null:
		_overlay.draw_arc(at + Vector2(body.size.x * 0.5, head), head, 0.0, TAU, 12, color, 1.0)
		_overlay.draw_rect(body, color, false, 1.0)
	else:
		_overlay.draw_circle(at + Vector2(body.size.x * 0.5, head), head, color)
		_overlay.draw_rect(body, color, true)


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
		BmisTheme.text(self, Vector2(left, y), member[0], BmisTheme.fit_px(member[0], px, 118 * u, member[4]), BmisTheme.AMBER if member[4] else BmisTheme.TEXT, member[4])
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
	var frame := Rect2(x, SIDE.position.y * u, width, NAME_HEIGHT * u)
	draw_rect(frame, Color(BmisTheme.AMBER_DIM, 0.10), true)
	draw_rect(frame, Color(BmisTheme.AMBER_DIM, 0.6), false, 1.0)
	if not readout.name_lines.is_empty():
		_draw_name(frame.grow(-8 * u))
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


## Distintivo, nombre y jerarquía (como la ve el jugador y como se dice en ese ejército).
func _draw_name(area: Rect2) -> void:
	var u := _unit
	BmisTheme.text(self, area.position, readout.name_label, BmisTheme.fit_px(readout.name_label, BmisTheme.font_px(13.5, u), area.size.x), BmisTheme.TEXT_DIM)
	var y := area.position.y + maxf(20 * u, BmisTheme.font_px(13.5, u) * 1.45)
	var badge := Rect2(area.position.x, y, 50 * u, 50 * u)
	var beside := badge.end.x + 9 * u
	if readout.rank != null:
		RankBadge.draw(self, badge, readout.rank, BmisTheme.AMBER)
		var lines := BmisTheme.wrap(readout.rank.title.to_upper(), BmisTheme.font_px(15.0, u), area.end.x - beside)
		var rank_y := y + 25 * u - lines.size() * 10 * u
		for line in lines:
			BmisTheme.text(self, Vector2(beside, rank_y), line, BmisTheme.fit_px(line, BmisTheme.font_px(15.0, u), area.end.x - beside), BmisTheme.AMBER)
			rank_y += 20 * u
	y = badge.end.y + 8 * u
	for i in readout.name_lines.size():
		var line := readout.name_lines[i]
		var last := i == readout.name_lines.size() - 1
		var px := BmisTheme.fit_px(line, BmisTheme.font_px(20.0 if last else 16.0, u), area.size.x, last)
		BmisTheme.text(self, Vector2(area.position.x, y), line, px, BmisTheme.TEXT, last)
		y += px * 1.25


## Encima de un soldado o de la ficha: nombre completo, como se escribe allá, e identificador.
func _get_tooltip(at: Vector2) -> String:
	var place := at / _unit
	if place.x >= SIDE.position.x and place.y < SIDE.position.y + NAME_HEIGHT:
		var rank := "" if readout.rank == null else "%s (%s)" % [readout.rank.title, readout.rank.native_title]
		return "%s\n%s" % [" ".join(readout.name_lines), rank]
	if MAIN.has_point(place):
		var row := int((place.y - MAIN.position.y - 46) / maxf(MEMBER_ROW, BmisTheme.font_px(18.0, _unit) * 1.4 / _unit))
		if place.y >= MAIN.position.y + 46 and row < readout.members.size():
			return readout.members[row][5]
		if readout.vehicle != null:
			return "\n".join(readout.lines.map(func(line: Array) -> String: return line[0]))
	return ""

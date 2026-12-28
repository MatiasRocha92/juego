class_name BmisTopBar
extends Control

## JUG-297: barra de arriba, sin marco: reloj táctico, coordenadas y rumbo de la cámara, sector y soldados en
## condiciones, y debajo la brújula que gira con la cámara. El reloj es la hora del día (DayCycle, JUG-316): se detiene con la
## pausa. Las coordenadas salen de la posición de la cámara sobre el mapa, con el centro del mapa en ORIGIN.

## Centro del mapa (latitud, longitud): este de Ucrania. Es ambientación: el mapa no es un lugar real.
const ORIGIN: Vector2 = Vector2(48.5900, 38.0000)
const METERS_PER_DEGREE: float = 111320.0
const TOP: float = 30.0
const FONT: float = 22.0
const BAR_LINES: float = 1.75
const START_SECONDS: int = 9 * 3600 + 40 * 60
const COMPASS_SPAN: float = 150.0
const WIND: Array[String] = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]

var sector: String = ""
var _lab: Lab
var _unit: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(lab: Lab) -> void:
	_lab = lab
	var play := lab as MapLab
	sector = play.map.display_name.to_upper() if play != null and play.map != null else String(lab.name).to_upper()


func set_unit(unit: float) -> void:
	_unit = unit
	queue_redraw()


## Hasta dónde llega la barra: los avisos empiezan debajo.
func bottom() -> float:
	return TOP * _unit + BmisTheme.font_px(FONT, _unit) * BAR_LINES


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


## Rumbo de la cámara en grados: 0 norte (−z), 90 este (+x).
static func heading_of(yaw: float) -> float:
	return fposmod(-rad_to_deg(yaw), 360.0)


static func clock_text(ticks: int) -> String:
	@warning_ignore("integer_division")
	var seconds := (START_SECONDS + ticks / SimulationClock.TICKS_PER_SECOND) % 86400
	@warning_ignore("integer_division")
	return "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]


static func gps_text(point: Vector3) -> String:
	var latitude := ORIGIN.x - point.z / METERS_PER_DEGREE
	var longitude := ORIGIN.y + point.x / (METERS_PER_DEGREE * cos(deg_to_rad(ORIGIN.x)))
	return "%s %s" % [_degrees_text(latitude, "N", "S"), _degrees_text(longitude, "E", "O")]


static func _degrees_text(value: float, positive: String, negative: String) -> String:
	var tenths := roundi(absf(value) * 36000.0)
	@warning_ignore("integer_division")
	return "%d°%02d'%04.1f\"%s" % [tenths / 36000, tenths / 600 % 60, (tenths % 600) / 10.0, positive if value >= 0.0 else negative]


func _draw() -> void:
	if _lab == null or _lab.tactical_camera == null:
		return
	var u := _unit
	var px := BmisTheme.font_px(FONT, u)
	var heading := heading_of(_lab.tactical_camera.rotation.y)
	var ready := 0
	var total := 0
	for unit in _lab.units:
		if unit.faction_id == _lab.controlled_faction_id:
			total += 1
			ready += 1 if unit.is_capable() else 0
	var parts := PackedStringArray([_lab.day.text() if _lab.day != null else clock_text(_lab.clock.tick), "GPS %s" % gps_text(_lab.tactical_camera.position),
		"RUMBO %03d° %s" % [roundi(heading) % 360, WIND[roundi(heading / 45.0) % 8]], "SECTOR // %s" % sector])
	var bars := 5
	var bars_width := (bars * 9.0 + 12.0) * u
	var count_text := "%d/%d" % [ready, total]
	var face := BmisTheme.font()
	var gap := 22.0 * u
	var width := gap
	for part in parts:
		width += face.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + gap * 2.0
	width += bars_width + gap + face.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var bar := Rect2((size.x - width) * 0.5, TOP * u, width, px * BAR_LINES)
	draw_style_box(BmisTheme.plate(), bar)
	var x := bar.position.x + gap
	var y := bar.position.y + px * 0.22
	for part in parts:
		BmisTheme.text(self, Vector2(x, y), part, px)
		x += face.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + gap
		draw_line(Vector2(x, bar.position.y + 5), Vector2(x, bar.end.y - 5), BmisTheme.PLATE_LINE, 1.0)
		x += gap
	# Soldados en condiciones, como las rayitas de una señal.
	var share := ready / float(maxi(total, 1))
	for i in bars:
		var height := px * (0.35 + 0.17 * i)
		var on := share > i / float(bars)
		draw_rect(Rect2(x + i * 9.0 * u, bar.end.y - px * 0.38 - height, 6.0 * u, height), BmisTheme.level_color(share) if on else Color(BmisTheme.TEXT, 0.2), true)
	BmisTheme.text(self, Vector2(x + bars_width, y), count_text, px)
	_draw_compass(heading, bar.end.y + 26.0 * u)


func _draw_compass(heading: float, top: float) -> void:
	var u := _unit
	var width := 620.0 * u
	var center := size.x * 0.5
	var per_degree := width / COMPASS_SPAN
	var px := BmisTheme.font_px(20.0, u)
	var base := top + px * 1.3
	var shade := Color(0, 0, 0, 0.55)
	var first := ceili((heading - COMPASS_SPAN * 0.5) / 5.0) * 5
	for degrees in range(first, int(heading + COMPASS_SPAN * 0.5) + 1, 5):
		var x := center + (degrees - heading) * per_degree
		var fade := clampf(1.0 - absf(x - center) / (width * 0.5), 0.0, 1.0)
		var color := Color(BmisTheme.TEXT, minf(fade * 2.5, 1.0))
		var major := degrees % 30 == 0
		var tall := (16.0 if major else 9.0) * u
		draw_line(Vector2(x + 1, base + 1), Vector2(x + 1, base + tall + 1), Color(shade, shade.a * color.a), 1.5)
		draw_line(Vector2(x, base), Vector2(x, base + tall), color, 1.5)
		if major:
			var value := posmod(degrees, 360)
			var label := WIND[roundi(value / 45.0) % 8] if value % 90 == 0 else str(value)
			BmisTheme.text(self, Vector2(x - 39 * u, top + 1), label, px, Color(shade, shade.a * color.a), value % 90 == 0, 80 * u, HORIZONTAL_ALIGNMENT_CENTER)
			BmisTheme.text(self, Vector2(x - 40 * u, top), label, px, color, value % 90 == 0, 80 * u, HORIZONTAL_ALIGNMENT_CENTER)
	var tip := base + 20.0 * u
	draw_colored_polygon(PackedVector2Array([Vector2(center, tip), Vector2(center - 7 * u, tip + 9 * u), Vector2(center + 7 * u, tip + 9 * u)]), BmisTheme.AMBER)

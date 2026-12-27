class_name GunnerOverlay
extends Control

## JUG-299: lo que va escrito y dibujado sobre la imagen de la mira: la retícula, el telémetro, el blanco encuadrado, el
## giro de la torreta, las armas con su munición, el azimut y la elevación. Lee de VehicleManualControl y GunnerState y no
## cambia nada. Medidas en px de la lámina (la pantalla mide 1563 × 1146) por `unit`.

const TEXTS: Dictionary = {
	"en": {"seat": "COMMANDER", "auto": "AUTO", "single": "SINGLE", "elevation": "EL", "none": "----"},
	"ru": {"seat": "КОМАНДИР", "auto": "АВТ", "single": "ОД", "elevation": "КН", "none": "----"},
}
const REFERENCE_SIZE: Vector2 = Vector2(1563, 1146)
const FONT: float = 38.0
const NOTICE_SECONDS: float = 2.6
## Milésimas del goniómetro ruso: 6000 en la vuelta, escritas «00-49».
const MILS: float = 6000.0
const TAPE_DEGREES: float = 180.0

var control: VehicleManualControl
var state: GunnerState
var camera: Camera3D
## (Node3D) -> bool: el blanco es del bando del jugador.
var is_friend: Callable
var unit: float = 1.0
var notice: String = ""
## JUG-300: salto vertical de la imagen (fracción del alto): lo escrito salta con ella y se ve partido.
var roll: float = 0.0
var _notice_left: float = 0.0
var _ink := Color.WHITE
var _paper := Color.BLACK


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func say(text: String) -> void:
	notice = text
	_notice_left = NOTICE_SECONDS


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_notice_left -= delta
	queue_redraw()


func texts() -> Dictionary:
	return TEXTS.get(control.vehicle.definition.sight_language, TEXTS["en"])


## Giro en milésimas, a la derecha, con la escritura de la mira: «00-49».
static func mils_text(angle: float) -> String:
	var mils := int(fposmod(roundf(angle / TAU * MILS), MILS))
	@warning_ignore("integer_division")
	return "%02d-%02d" % [mils / 100, mils % 100]


## Grados y minutos: «-1°24'».
static func angle_text(angle: float) -> String:
	var minutes := roundi(absf(rad_to_deg(angle)) * 60.0)
	@warning_ignore("integer_division")
	return "%s%d°%02d'" % ["-" if angle < 0.0 and minutes > 0 else "", minutes / 60, minutes % 60]


static func count_text(slot: VehicleManualControl.Slot) -> String:
	var ready := slot.ready()
	return "∞" if ready < 0 else str(ready)


## Lo que no anda y le importa al jugador.
static func warnings_for(control: VehicleManualControl) -> PackedStringArray:
	var lines := PackedStringArray()
	var v := control.vehicle
	if not control.can_drive():
		lines.append("SIN CONDUCTOR" if v.crew != null and v.crew.manned and not v.crew.is_capable("driver") else "NO SE PUEDE MOVER")
	elif v.is_track_broken(0) or v.is_track_broken(1):
		lines.append("ORUGA CORTADA")
	if not control.can_fire():
		lines.append("SIN ARTILLERO: NO DISPARA")
	elif v.turret_locked:
		lines.append("TORRETA TRABADA")
	return lines


func _draw() -> void:
	if control == null or not is_instance_valid(control.vehicle) or state.source == BmisState.Source.MAP:
		return
	var dark := state.active_vision() == GunnerState.Vision.THERMAL and state.black_hot
	_ink = Color(0.03, 0.04, 0.03) if dark else Color(0.96, 0.98, 0.95)
	_paper = Color(0.93, 0.95, 0.92) if dark else Color(0.02, 0.025, 0.02)
	draw_set_transform(Vector2(0.0, -roll * size.y))
	_draw_all()
	if roll != 0.0:
		draw_set_transform(Vector2(0.0, (signf(roll) - roll) * size.y))
		_draw_all()
	draw_set_transform(Vector2.ZERO)


func _draw_all() -> void:
	if state.source == BmisState.Source.GUNNER:
		_draw_target()
		_draw_reticle()
	else:
		_box("CÁMARA DEL CONDUCTOR", Vector2(242, 0), 0.0, false)
	_draw_hull()
	_draw_weapons()
	_draw_tape()
	_draw_foot()


# --- Centro --------------------------------------------------------------------------------

func _draw_reticle() -> void:
	var c := size * 0.5
	var u := unit
	_corners(Rect2(c - Vector2(206, 170) * u, Vector2(412, 340) * u), 60.0 * u, 4.0 * u)
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_stroke(c + side * 7.0 * u, c + side * 24.0 * u, 3.0 * u)
	draw_circle(c, 1.6 * u, _ink)
	# Milésimas hacia abajo: 5 por marca, según el aumento.
	var per_radian := size.y * 0.5 / tan(deg_to_rad(state.field_of_view()) * 0.5)
	for i in range(1, 5):
		var y := per_radian * 0.005 * i
		if y < 26.0 * u or y > 150.0 * u:
			continue
		_stroke(c + Vector2(-10 if i % 2 else -18, 0) * u + Vector2(0, y), c + Vector2(10 if i % 2 else 18, 0) * u + Vector2(0, y), 2.0 * u)
	# Escala de arriba: la flecha marca adónde se pidió ir y la torreta todavía no llegó.
	var top := c.y - 46.0 * u
	for i in range(-5, 6):
		if i != 0:
			var tall := 20.0 if i % 2 else 11.0
			_stroke(Vector2(c.x + i * 20.0 * u, top), Vector2(c.x + i * 20.0 * u, top + tall * u), 2.5 * u)
	var lead := wrapf(control.view_yaw - control.yaw, -PI, PI) * per_radian
	var rise := (control.pitch - control.view_pitch) * per_radian
	var at := Vector2(c.x + clampf(lead, -100.0 * u, 100.0 * u), top + 4.0 * u)
	draw_polyline(PackedVector2Array([at + Vector2(-8, 13) * u, at, at + Vector2(8, 13) * u]), _ink, 3.0 * u, true)
	if absf(lead) + absf(rise) > 14.0 * u and not control.launcher_busy():
		draw_arc(c + Vector2(lead, -rise), 9.0 * u, 0.0, TAU, 20, _ink, 2.5 * u, true)
	_text("%d m" % roundi(control.range_m) if control.range_m > 0.0 else texts()["none"], c + Vector2(226, -20) * u, 40.0)


## Corchetes alrededor de lo que hay en el centro; si es propio, lo dice.
func _draw_target() -> void:
	var found := control.target
	if not is_instance_valid(found) or camera == null or camera.is_position_behind(found.global_position):
		return
	var rect := _screen_rect(found)
	if is_friend.is_valid() and is_friend.call(found):
		_text("PROPIO", Vector2(rect.position.x, rect.end.y + 6.0 * unit), 28.0)
	_corners(rect, minf(34.0 * unit, rect.size.x * 0.3), 3.0 * unit)


func _screen_rect(body: Node3D) -> Rect2:
	var half := Vector3(0.45, 0.9, 0.45)
	var middle := Vector3(0.0, 0.9, 0.0)
	if body is TrackedVehicle:
		var definition := (body as TrackedVehicle).definition
		half = Vector3(definition.hull_width * 0.5, 1.35, definition.hull_length * 0.5)
		middle = Vector3(0.0, 1.35 - (body as TrackedVehicle).rig.ground_offset, 0.0)
	var rect := Rect2()
	for i in 8:
		var corner := middle + half * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var world := body.global_transform * corner
		if camera.is_position_behind(world):
			return Rect2(size * 0.1, size * 0.8)
		var at := camera.unproject_position(world) - position
		rect = Rect2(at, Vector2.ZERO) if i == 0 else rect.expand(at)
	return rect.grow(6.0 * unit).intersection(Rect2(Vector2.ONE * 8.0 * unit, size - Vector2.ONE * 16.0 * unit))


# --- Bordes --------------------------------------------------------------------------------

## Casco visto de arriba y la torreta con su giro.
func _draw_hull() -> void:
	var u := unit
	draw_rect(Rect2(0, 0, 208 * u, 267 * u), Color(_ink, 0.86), true)
	var line := PackedVector2Array()
	for p: Vector2 in [Vector2(28, 218), Vector2(28, 66), Vector2(70, 9), Vector2(138, 9), Vector2(180, 66), Vector2(180, 218), Vector2(28, 218)]:
		line.append(p * u)
	draw_polyline(line, _paper, 3.0 * u, true)
	var c := Vector2(104, 138) * u
	draw_arc(c, 44.0 * u, 0.0, TAU, 40, _paper, 3.0 * u, true)
	var bearing := control.turret_bearing()
	var ahead := Vector2(sin(bearing), -cos(bearing))
	draw_line(c + ahead * 6.0 * u, c + ahead * 86.0 * u, _paper, 4.0 * u, true)
	draw_line(Vector2(104, 186) * u, Vector2(104, 218) * u, _paper, 3.0 * u)
	var px := BmisTheme.font_px(FONT, u)
	BmisTheme.text(self, Vector2(0, 218 * u), mils_text(bearing), px, _paper, false, 208 * u, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_weapons() -> void:
	var u := unit
	var words := texts()
	if state.source == BmisState.Source.GUNNER:
		_box(words["seat"], Vector2(242, 0), 0.0, false)
	var gun := control.vehicle.active_gun()
	var single := control.uses_missile() or gun == null or gun.definition.interval_ticks(gun.fire_mode) == 0
	_box(words["single"] if single else words["auto"], Vector2(1186, 0), 0.0, true, true)
	var rows := control.slots.size()
	var row := 42.0
	var px := BmisTheme.font_px(FONT, u)
	draw_rect(Rect2(1197 * u, 0, 158 * u, row * rows * u), Color(_paper, 0.72), true)
	draw_rect(Rect2(1360 * u, 0, 203 * u, row * rows * u), Color(_paper, 0.86), true)
	for i in rows:
		var slot := control.slots[i]
		var chosen := i == control.slot
		var y := row * i * u
		if chosen:
			draw_rect(Rect2(1360 * u, y, 203 * u, row * u), Color(_ink, 0.9), true)
		var color := _paper if chosen else _ink
		var label := slot.label()
		var size_px := BmisTheme.fit_px("%s %s" % [count_text(slot), label], px, 190 * u)
		BmisTheme.text(self, Vector2(1366 * u, y - 2.0 * u), count_text(slot), size_px, color, false, 72 * u, HORIZONTAL_ALIGNMENT_RIGHT)
		BmisTheme.text(self, Vector2(1440 * u, y - 2.0 * u), label, size_px, color, false, 119 * u, HORIZONTAL_ALIGNMENT_RIGHT)
		# Barra: lo que queda en la cinta o, cambiándola, lo que falta.
		var full := 1.0 if slot.capacity() <= 0 else float(slot.ready()) / slot.capacity()
		var bar := Rect2(1203 * u, y + 6.0 * u, 146 * u, (row - 12.0) * u)
		draw_rect(bar, Color(_ink, 0.14), true)
		if slot.reloading():
			full = fposmod(Time.get_ticks_msec() / 900.0, 1.0)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(full, 0.0, 1.0), bar.size.y)), Color(_ink, 0.35 if slot.reloading() else 0.6), true)
	draw_rect(Rect2(1197 * u, 0, 158 * u, row * rows * u), _ink, false, 2.0 * u)
	draw_rect(Rect2(1360 * u, 0, 203 * u, row * rows * u), _ink, false, 2.0 * u)
	_box("ZOOM %dx" % (state.zoom() if state.source == BmisState.Source.GUNNER else 1), Vector2(1562, row * rows + 10.0), 0.0, true, true)


## Cinta de azimut: el norte es 0.
func _draw_tape() -> void:
	var u := unit
	var rect := Rect2(403 * u, 1058 * u, 757 * u, 84 * u)
	draw_rect(rect, Color(_paper, 0.8), true)
	draw_rect(rect, _ink, false, 2.5 * u)
	var heading := BmisTopBar.heading_of(control.view_yaw if state.source == BmisState.Source.GUNNER else control.vehicle.global_rotation.y)
	var middle := rect.get_center().x
	var per_degree := rect.size.x / TAPE_DEGREES
	var px := BmisTheme.font_px(30.0, u)
	var first := int(ceilf((heading - TAPE_DEGREES * 0.5) / 5.0)) * 5
	for degree in range(first, first + int(TAPE_DEGREES) + 1, 5):
		var x := middle + (degree - heading) * per_degree
		if x < rect.position.x + 6.0 * u or x > rect.end.x - 6.0 * u:
			continue
		var big := posmod(degree, 30) == 0
		draw_line(Vector2(x, rect.position.y + 10.0 * u), Vector2(x, rect.position.y + (38.0 if big else 24.0) * u), _ink, 2.5 * u)
		if big and absf(x - middle) < rect.size.x * 0.5 - 30.0 * u:
			BmisTheme.text(self, Vector2(x - 40.0 * u, rect.position.y + 40.0 * u), str(posmod(degree, 360)), px, _ink, false, 80.0 * u, HORIZONTAL_ALIGNMENT_CENTER)
	draw_colored_polygon(PackedVector2Array([Vector2(middle - 13 * u, rect.position.y - 24 * u), Vector2(middle + 13 * u, rect.position.y - 24 * u),
		Vector2(middle, rect.position.y - 4 * u)]), _ink)


func _draw_foot() -> void:
	var u := unit
	var v := control.vehicle
	_box("%s %8s" % [texts()["elevation"], angle_text(v.state.gun_pitch)], Vector2(1562, 1099), 0.0, true, true)
	_box("%d km/h" % roundi(absf(v.forward_speed()) * 3.6), Vector2(0, 1099), 0.0, true)
	var y := 1040.0
	for line in warnings_for(control):
		_box(line, Vector2(0, y), 30.0, true)
		y -= 50.0
	var text := notice if _notice_left > 0.0 else _launcher_text()
	if not text.is_empty() and state.source == BmisState.Source.GUNNER:
		_text(text.to_upper(), Vector2(0, 790 * u), 30.0, HORIZONTAL_ALIGNMENT_CENTER)


## Qué hace el lanzamisiles, si es lo que se está usando.
func _launcher_text() -> String:
	if not control.uses_missile():
		return ""
	var launcher := control.vehicle.missile_launcher
	if not control.launcher_busy() and launcher.state != VehicleMissileLauncher.State.RELOADING and launcher.raised < 1.0 and launcher.ready_count() > 0:
		return "levantando el lanzador" if launcher.raised > 0.0 else "para el vehículo para levantar el lanzador"
	return "" if launcher.state == VehicleMissileLauncher.State.READY else launcher.status_text()


# --- Trazos --------------------------------------------------------------------------------

func _stroke(from: Vector2, to: Vector2, width: float) -> void:
	draw_line(from + Vector2.ONE * 1.2 * unit, to + Vector2.ONE * 1.2 * unit, Color(_paper, 0.55), width)
	draw_line(from, to, _ink, width)


func _corners(rect: Rect2, arm: float, width: float) -> void:
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var at := rect.position + rect.size * corner
		_stroke(at, at + Vector2(arm if corner.x < 0.5 else -arm, 0), width)
		_stroke(at, at + Vector2(0, arm if corner.y < 0.5 else -arm), width)


func _text(value: String, at: Vector2, reference_px: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var px := BmisTheme.font_px(reference_px, unit)
	var width := size.x if align == HORIZONTAL_ALIGNMENT_CENTER else -1.0
	draw_string_outline(BmisTheme.font(), at + Vector2(0, BmisTheme.font().get_ascent(px)), value, align, width, px, maxi(roundi(6.0 * unit), 2), Color(_paper, 0.75))
	BmisTheme.text(self, at, value, px, _ink, false, width, align)


## Rótulo en recuadro. `solid`: fondo claro con letra oscura; `from_right`: `at` es la esquina derecha.
func _box(value: String, at: Vector2, reference_px: float, solid: bool, from_right: bool = false) -> void:
	var px := BmisTheme.font_px(reference_px if reference_px > 0.0 else FONT, unit)
	var width := BmisTheme.font().get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 28.0 * unit
	var corner := at * unit - (Vector2(width, 0) if from_right else Vector2.ZERO)
	var rect := Rect2(corner, Vector2(width, px * 1.2))
	draw_rect(rect, Color(_ink, 0.86) if solid else Color(_paper, 0.86), true)
	if not solid:
		draw_rect(rect, _ink, false, 2.0 * unit)
	BmisTheme.text(self, corner + Vector2(14.0 * unit, -px * 0.06), value, px, _paper if solid else _ink)

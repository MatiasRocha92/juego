class_name VehicleDamageSchematic
extends Control

## JUG-253: dibujo del vehículo visto desde arriba (el frente arriba) con el estado de cada pieza, hecho con los datos
## del `rig.json` (VehicleDamageLayout): sirve para cualquier vehículo con bloque `armor`. Solo lee el modelo de daño.
## Colores: verde sano, amarillo dañado, rojo destruido; naranja que titila: arde. Ruedas rotas en rojo con cruz;
## oruga dañada amarilla, cortada roja y partida. Puntos: ocupantes (verde sano, amarillo herido, rojo abatido o
## muerto, hueco vacío). Al pasar el mouse sobre una pieza dice cuál es y cómo está.

const PAD: float = 8.0
const OK_COLOR: Color = Color("#6FA866")
const HURT_COLOR: Color = Color("#E8B04A")
const DEAD_COLOR: Color = Color("#E0563F")
const FIRE_COLOR: Color = Color("#FF8A2A")
const HULL_FILL: Color = Color("#2A2C27")
const TRACK_WIDTH_M: float = 0.45

var vehicle: TrackedVehicle
var _bounds := Rect2()
var _scale: float = 1.0
var _offset := Vector2.ZERO


func _init() -> void:
	custom_minimum_size = Vector2(118, 236)
	mouse_filter = Control.MOUSE_FILTER_PASS
	# Sin texto propio Godot no pide _get_tooltip.
	tooltip_text = " "


func set_vehicle(v: TrackedVehicle) -> void:
	vehicle = v
	_bounds = Rect2()
	queue_redraw()


static func state_color(state: int) -> Color:
	match state:
		VehicleDamageModel.PartState.DAMAGED:
			return HURT_COLOR
		VehicleDamageModel.PartState.DESTROYED:
			return DEAD_COLOR
	return OK_COLOR


static func health_color(s: Soldier) -> Color:
	if s == null:
		return Color(DevTheme.TEXT_DIM, 0.6)
	match s.health.state:
		HealthComponent.State.OPERATIONAL:
			return OK_COLOR
		HealthComponent.State.WOUNDED_MOBILE, HealthComponent.State.STABILIZED:
			return HURT_COLOR
	return DEAD_COLOR


func _ready_model() -> bool:
	return vehicle != null and is_instance_valid(vehicle) and vehicle.damage_model != null \
		and vehicle.damage_model.layout != null and vehicle.damage_model.layout.valid


## Rectángulo del vehículo en metros (x, z del modelo) y la escala que entra en el control.
func _fit() -> void:
	var layout := vehicle.damage_model.layout
	var box := AABB()
	var first := true
	for r in layout.regions:
		if r.frame != VehicleDamageLayout.Frame.HULL:
			continue
		box = r.box if first else box.merge(r.box)
		first = false
	for w in vehicle.road_wheels:
		var wb := AABB(w.center - Vector3.ONE * w.radius, Vector3.ONE * w.radius * 2.0)
		box = wb if first else box.merge(wb)
		first = false
	_bounds = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	var room := size - Vector2(PAD, PAD) * 2.0
	_scale = minf(room.x / maxf(_bounds.size.x, 0.1), room.y / maxf(_bounds.size.y, 0.1))
	_offset = (size - _bounds.size * _scale) * 0.5 - _bounds.position * _scale


## Punto del modelo (torreta a 0° si `turret`) → pantalla del control.
func _to_screen(p: Vector3, turret: bool) -> Vector2:
	if turret:
		var pivot := vehicle.damage_model.layout.turret_pivot
		p = pivot + Basis(Vector3.UP, vehicle.state.turret_yaw) * (p - pivot)
	return Vector2(p.x, p.z) * _scale + _offset


func _box_points(box: AABB, turret: bool) -> PackedVector2Array:
	var y := box.get_center().y
	var a := box.position
	var b := box.end
	return PackedVector2Array([_to_screen(Vector3(a.x, y, a.z), turret), _to_screen(Vector3(b.x, y, a.z), turret),
		_to_screen(Vector3(b.x, y, b.z), turret), _to_screen(Vector3(a.x, y, b.z), turret)])


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if not _ready_model():
		return
	_fit()
	var model := vehicle.damage_model
	var layout := model.layout
	var hull := Rect2(_bounds.position * _scale + _offset, _bounds.size * _scale)
	draw_rect(hull, HULL_FILL)
	draw_rect(hull, DevTheme.HOVER_LINE, false, 1.5)
	_draw_tracks()
	var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012)
	for turret_pass in [false, true]:
		if turret_pass:
			var ring_center := _to_screen(layout.turret_pivot, false)
			for c in layout.components:
				if c.shape == VehicleDamageLayout.Shape.RING:
					draw_circle(ring_center, c.outer_radius * _scale, Color(HULL_FILL.lightened(0.08), 0.9))
		for c in layout.components:
			var on_turret := c.frame == VehicleDamageLayout.Frame.TURRET
			if on_turret != turret_pass:
				continue
			var color := state_color(model.part_state(c.id))
			color.a = lerpf(0.95, 0.45, model.health_fraction(c.id)) if model.part_state(c.id) == VehicleDamageModel.PartState.OK \
				else 0.85
			if model.burning_part(c.id):
				color = Color(FIRE_COLOR, pulse)
			if c.shape == VehicleDamageLayout.Shape.RING:
				var center := _to_screen(c.center, on_turret)
				var r := (c.inner_radius + c.outer_radius) * 0.5 * _scale
				draw_arc(center, r, 0.0, TAU, 40, color, maxf(2.0, (c.outer_radius - c.inner_radius) * _scale))
			else:
				var pts := _box_points(c.box, on_turret)
				draw_colored_polygon(pts, color)
				pts.append(pts[0])
				draw_polyline(pts, Color(color.darkened(0.5), 0.9), 1.0)
	if vehicle.crew != null:
		for seat in layout.crew_seats:
			var s := vehicle.crew.occupant(seat.role)
			var at := _to_screen(seat.position, seat.frame == VehicleDamageLayout.Frame.TURRET)
			if s == null:
				draw_arc(at, 3.5, 0.0, TAU, 12, health_color(null), 1.2)
			else:
				draw_circle(at, 3.5, health_color(s))
				draw_arc(at, 3.5, 0.0, TAU, 12, Color(0, 0, 0, 0.7), 1.0)
	# El frente.
	var nose := Vector2(hull.get_center().x, hull.position.y - 4.0)
	draw_colored_polygon(PackedVector2Array([nose + Vector2(-5, 0), nose + Vector2(5, 0), nose + Vector2(0, -5)]), DevTheme.TEXT_DIM)


func _draw_tracks() -> void:
	var model := vehicle.damage_model
	for track in 2:
		var side := -1 if track == 0 else 1
		var x := vehicle.rig.track_x(side)
		var z0 := INF
		var z1 := -INF
		for i in vehicle.road_wheels.size():
			if vehicle.road_track[i] == track:
				z0 = minf(z0, vehicle.road_wheels[i].center.z - vehicle.road_wheels[i].radius)
				z1 = maxf(z1, vehicle.road_wheels[i].center.z + vehicle.road_wheels[i].radius)
		if z0 > z1:
			continue
		if vehicle.rig.wheeled:
			_draw_tires(track)
			continue
		var a := Vector2(x - TRACK_WIDTH_M * 0.5, z0) * _scale + _offset
		var b := Vector2(x + TRACK_WIDTH_M * 0.5, z1) * _scale + _offset
		var rect := Rect2(a, b - a)
		if vehicle.is_track_broken(track):
			var gap := rect.size.y * 0.12
			var mid := rect.position.y + rect.size.y * 0.55
			draw_rect(Rect2(rect.position, Vector2(rect.size.x, mid - gap * 0.5 - rect.position.y)), Color(DEAD_COLOR, 0.8))
			draw_rect(Rect2(Vector2(rect.position.x, mid + gap * 0.5), Vector2(rect.size.x, rect.end.y - mid - gap * 0.5)),
				Color(DEAD_COLOR, 0.8))
		else:
			var integrity := model.track_integrity_fraction(track)
			var color := OK_COLOR if integrity >= 0.999 else (HURT_COLOR if integrity > 0.35 else DEAD_COLOR)
			draw_rect(rect, Color(color, 0.55))
		for i in vehicle.road_wheels.size():
			if vehicle.road_track[i] != track:
				continue
			var w := vehicle.road_wheels[i]
			var at := _to_screen(w.center, false)
			var r := maxf(2.5, w.radius * _scale * 0.55)
			if model.part_state("wheel_%d" % i) == VehicleDamageModel.PartState.DESTROYED:
				draw_circle(at, r, DEAD_COLOR)
				draw_line(at - Vector2(r, r), at + Vector2(r, r), Color.BLACK, 1.2)
				draw_line(at - Vector2(r, -r), at + Vector2(r, -r), Color.BLACK, 1.2)
			else:
				draw_circle(at, r, Color(0.08, 0.08, 0.08, 0.9))
				draw_arc(at, r, 0.0, TAU, 12, Color(DevTheme.TEXT_DIM, 0.7), 1.0)


## JUG-291: neumáticos vistos desde arriba (vehículos de ruedas).
func _draw_tires(track: int) -> void:
	for i in vehicle.road_wheels.size():
		if vehicle.road_track[i] != track:
			continue
		var w := vehicle.road_wheels[i]
		var size := Vector2(maxf(5.0, vehicle.rig.tire_width * 1.6 * _scale), w.radius * 1.8 * _scale)
		var rect := Rect2(_to_screen(w.center, false) - size * 0.5, size)
		# JUG-293: verde sana; se vacía de arriba abajo mientras pierde aire; naranja desinflada; roja reventada; solo la
		# llanta, un rectángulo angosto; arrancada, el hueco.
		var tires := vehicle.tires
		if tires == null:
			draw_rect(rect, Color(OK_COLOR, 0.55))
			continue
		match tires.stage(i):
			VehicleTires.Stage.OK:
				var air := tires.tires[i].pressure
				draw_rect(rect, Color(HURT_COLOR, 0.3 if tires.is_damaged(i) else 0.0))
				draw_rect(Rect2(rect.position + Vector2(0.0, rect.size.y * (1.0 - air)), Vector2(rect.size.x, rect.size.y * air)),
					Color(HURT_COLOR if tires.is_damaged(i) else OK_COLOR, 0.55))
			VehicleTires.Stage.FLAT:
				draw_rect(rect, Color(HURT_COLOR, 0.9))
				draw_line(rect.position, rect.end, Color.BLACK, 1.2)
			VehicleTires.Stage.BURST:
				draw_rect(rect, Color(DEAD_COLOR, 0.85))
				draw_line(rect.position, rect.end, Color.BLACK, 1.2)
				draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), Color.BLACK, 1.2)
			VehicleTires.Stage.RIM:
				draw_rect(rect.grow_individual(0.0, -rect.size.y * 0.24, 0.0, -rect.size.y * 0.24), Color(DEAD_COLOR, 0.9))
				draw_rect(rect, Color(DEAD_COLOR, 0.6), false, 1.0)
			_:
				draw_rect(rect, Color(DEAD_COLOR, 0.8), false, 1.0)


func _get_tooltip(at_position: Vector2) -> String:
	if not _ready_model():
		return ""
	var model := vehicle.damage_model
	var layout := model.layout
	if vehicle.crew != null:
		for seat in layout.crew_seats:
			if _to_screen(seat.position, seat.frame == VehicleDamageLayout.Frame.TURRET).distance_to(at_position) <= 6.0:
				var s := vehicle.crew.occupant(seat.role)
				var role: String = VehicleCrew.TEXT_ROLE.get(seat.role, seat.role.replace("passenger_", "pasajero "))
				return "%s: %s" % [role, "vacío" if s == null else VehicleCrew._health_word(s)]
	for i in vehicle.road_wheels.size():
		if _to_screen(vehicle.road_wheels[i].center, false).distance_to(at_position) <= maxf(4.0, vehicle.road_wheels[i].radius * _scale * 0.6):
			if vehicle.tires != null:
				return "rueda %s %d: %s" % ["izq." if vehicle.road_track[i] == 0 else "der.", vehicle.road_wheels[i].axle, vehicle.tires.describe(i)]
			var broken := model.part_state("wheel_%d" % i) == VehicleDamageModel.PartState.DESTROYED
			return "rueda %s %d: %s" % ["izq." if vehicle.road_track[i] == 0 else "der.", i + 1, "rota" if broken else "sana"]
	# Las de la torreta primero (quedan arriba en el dibujo).
	for turret_pass in [true, false]:
		for c in layout.components:
			var on_turret := c.frame == VehicleDamageLayout.Frame.TURRET
			if on_turret != turret_pass:
				continue
			var hit := false
			if c.shape == VehicleDamageLayout.Shape.RING:
				var d := _to_screen(c.center, on_turret).distance_to(at_position)
				hit = d >= c.inner_radius * _scale - 3.0 and d <= c.outer_radius * _scale + 3.0
			else:
				hit = Geometry2D.is_point_in_polygon(at_position, _box_points(c.box, on_turret))
			if hit:
				var name: String = model.part_name(c.id)
				var text := "%s: %s (%.0f %%)" % [name, VehicleDamageModel.STATE_TEXT[model.part_state(c.id)],
					model.health_fraction(c.id) * 100.0]
				return text + (" · ARDE" if model.burning_part(c.id) else "")
	for track in 0 if vehicle.rig.wheeled else 2:
		var x := vehicle.rig.track_x(-1 if track == 0 else 1) * _scale + _offset.x
		if absf(at_position.x - x) <= TRACK_WIDTH_M * _scale * 0.5 + 2.0:
			var side := "izquierda" if track == 0 else "derecha"
			if vehicle.is_track_broken(track):
				return "oruga %s: cortada" % side
			return "oruga %s: %.0f %%" % [side, model.track_integrity_fraction(track) * 100.0]
	return ""

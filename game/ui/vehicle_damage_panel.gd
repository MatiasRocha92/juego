class_name VehicleDamagePanel
extends PanelContainer

## JUG-253: panel de daño de un vehículo (laboratorio y escaramuza): estado general, dibujo desde arriba con cada pieza
## (VehicleDamageSchematic), cómo anda (VehicleDamageModel.mobility_lines), piezas que no están sanas, ocupantes y la
## reparación en curso o el motivo por el que no se pudo. Solo lee: las órdenes (evacuar, reparar) las da quien lo
## pone, con sus botones. Se actualiza cuatro veces por segundo; el dibujo, cada cuadro.

const REFRESH_SECONDS: float = 0.25

var vehicle: TrackedVehicle
var schematic: VehicleDamageSchematic
var _title: Label
var _chip: Label
var _lines: VBoxContainer
var _timer: float = 0.0
var _signature: String = ""


func _init() -> void:
	name = "VehicleDamagePanel"
	theme = DevTheme.shared()
	var style := DevTheme.box(Color(DevTheme.PANEL, 0.86), DevTheme.LINE, 1, 4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	add_theme_stylebox_override("panel", style)
	mouse_filter = Control.MOUSE_FILTER_PASS
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	_title = Label.new()
	_title.name = "Title"
	head.add_child(_title)
	_chip = Label.new()
	_chip.name = "Overall"
	head.add_child(_chip)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	box.add_child(body)
	schematic = VehicleDamageSchematic.new()
	schematic.name = "Schematic"
	body.add_child(schematic)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 236)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_lines = VBoxContainer.new()
	_lines.name = "Lines"
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines.add_theme_constant_override("separation", 1)
	scroll.add_child(_lines)
	visible = false


## Vehículo que muestra (null: oculto). Sin modelo de daño también se oculta.
func set_vehicle(v: TrackedVehicle) -> void:
	if v != null and (not is_instance_valid(v) or v.damage_model == null):
		v = null
	if v == vehicle:
		return
	vehicle = v
	schematic.set_vehicle(v)
	_signature = ""
	_timer = 0.0
	visible = v != null
	if v != null:
		refresh()


func _process(delta: float) -> void:
	if vehicle == null:
		return
	if not is_instance_valid(vehicle):
		set_vehicle(null)
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH_SECONDS
		refresh()


## Renglones del panel: [[texto, color]] (también para las pruebas).
func rows() -> Array:
	return rows_of(vehicle)


## Los mismos renglones para cualquier vehículo (los usa también el HUD BMIS, JUG-297).
static func rows_of(vehicle: TrackedVehicle) -> Array:
	var out: Array = []
	if vehicle == null or vehicle.damage_model == null:
		return out
	var model := vehicle.damage_model
	out.append(["Movilidad", DevTheme.TEXT_DIM])
	var mobility := model.mobility_lines()
	if mobility.is_empty():
		out.append(["  anda bien", VehicleDamageSchematic.OK_COLOR])
	for line: Array in mobility:
		out.append(["  " + String(line[0]), VehicleDamageSchematic.DEAD_COLOR if int(line[1]) >= 2 else VehicleDamageSchematic.HURT_COLOR])
	var parts: Array = []
	for f in model.fires:
		parts.append(["  fuego en %s %.0f %%" % [model.part_name(f["component"]),
			float(f["intensity"]) * 100.0], VehicleDamageSchematic.FIRE_COLOR])
	for c in model.layout.components:
		var s := model.part_state(c.id)
		if s != VehicleDamageModel.PartState.OK and c.id != "engine" and c.id != "transmission":
			parts.append(["  %s %s" % [model.part_name(c.id), VehicleDamageModel.STATE_TEXT[s]],
				VehicleDamageSchematic.state_color(s)])
	if model.turret_jammed():
		parts.append(["  torreta trabada: solo se repara en un taller", VehicleDamageSchematic.DEAD_COLOR])
	var external := PackedStringArray()
	for p in model.layout.external_parts:
		if p.kind == "plate":
			if int(model.plate_state.get(p.id, 0)) > 0:
				external.append("%s %s" % [p.id.trim_prefix("plate_").replace("_", " "), "agrietada" if int(model.plate_state[p.id]) == 1 else "caída"])
		elif model.part_state(p.id) == VehicleDamageModel.PartState.DESTROYED:
			external.append(p.id.replace("_", " "))
	if not external.is_empty():
		parts.append(["  afuera: " + ", ".join(external), VehicleDamageSchematic.HURT_COLOR])
	if not parts.is_empty():
		out.append(["Piezas", DevTheme.TEXT_DIM])
		out.append_array(parts)
	if vehicle.crew != null and vehicle.crew.count() > 0:
		out.append(["Ocupantes%s" % (" · EVACUANDO" if vehicle.crew.is_evacuating() else ""), DevTheme.TEXT_DIM])
		var passengers := 0
		var passengers_ok := 0
		for role in VehicleCrew.CREW_ROLES:
			var s := vehicle.crew.occupant(role)
			out.append(["  %s: %s" % [VehicleCrew.TEXT_ROLE[role], "—" if s == null else VehicleCrew._health_word(s)],
				VehicleDamageSchematic.health_color(s)])
		for role: String in vehicle.crew.occupants:
			if role.begins_with("passenger_"):
				passengers += 1
				if vehicle.crew.is_capable(role):
					passengers_ok += 1
		if passengers > 0:
			out.append(["  pasajeros: %d de %d capaces" % [passengers_ok, passengers],
				VehicleDamageSchematic.OK_COLOR if passengers_ok == passengers else VehicleDamageSchematic.HURT_COLOR])
	if vehicle.crew != null and vehicle.crew.dismount_group.count() > 0:
		out.append([vehicle.crew.dismount_group.status_text(), DevTheme.TEXT])
	elif vehicle.crew != null and vehicle.crew.is_dismounting():
		out.append(["desembarcando por la rampa", DevTheme.TEXT])
	if model.is_repairing():
		var r := model.repair
		out.append(["Reparando %s: faltan %.0f s" % ["oruga" if r["kind"] == "track" else "aro de torreta", float(r["left"])], DevTheme.ACCENT])
	elif not model.last_repair_failure.is_empty():
		out.append(["Reparar: %s" % model.last_repair_failure, DevTheme.TEXT_DIM])
	return out


func refresh() -> void:
	if vehicle == null:
		return
	var model := vehicle.damage_model
	_title.text = "Daño · %s" % vehicle.entity_id
	var overall := model.overall_text()
	var color := VehicleDamageSchematic.OK_COLOR
	if overall == "DAÑADO":
		color = VehicleDamageSchematic.HURT_COLOR
	elif overall != "OPERATIVO":
		color = VehicleDamageSchematic.DEAD_COLOR
	DevTheme.chip(_chip, color)
	_chip.text = overall
	var list := rows()
	var signature := ""
	for row: Array in list:
		signature += String(row[0]) + "|" + String(row[1].to_html()) + "\n"
	if signature == _signature:
		return
	_signature = signature
	for child in _lines.get_children():
		child.queue_free()
	for row: Array in list:
		var label := Label.new()
		label.text = row[0]
		label.add_theme_color_override("font_color", row[1])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_lines.add_child(label)


## Texto plano del panel (pruebas y registro).
func plain_text() -> String:
	var out := PackedStringArray()
	for row: Array in rows():
		out.append(String(row[0]))
	return "\n".join(out)

class_name VehicleForce
extends Node3D

## JUG-217: vehículos del juego principal (partida de un mapa del creador). Arma cada vehículo con su
## conductor (VehicleDriver, con la navegación de vehículos compartida) y su artillero (VehicleGunner),
## comparte proyectiles, vainas y daño por explosión, y recibe las órdenes de la selección del jugador
## (SelectionController / CommandInput): ir en formación, punto de paso, disparar a un punto, detener.
## No es IA: los vehículos solo hacen lo que se les ordena (los soldados todavía no montan). Dibuja
## anillos y rutas de los seleccionados (VehicleOrderView) y un panel chico con su estado.
## Quien cambia la geometría llama a `invalidate_area` (cráteres, casas, trincheras, objetos sueltos).
## JUG-225: B (CommandInput) o el botón del panel bajan o suben la rampa trasera de los seleccionados.

signal message(text: String)

## Un clic a menos de esto (px) del vehículo en pantalla, o dentro de su silueta, lo señala.
const PICK_MIN_RADIUS_PX: float = 18.0

## JUG-266: deja las huellas de los vehículos (lo pone quien arma la partida; puede faltar).
var track_marker: VehicleTrackMarker
var vehicles: Array[TrackedVehicle] = []
var drivers: Dictionary[TrackedVehicle, VehicleDriver] = {}
var gunners: Dictionary[TrackedVehicle, VehicleGunner] = {}
## Bando de cada vehículo (TrackedVehicle no lo guarda).
var faction_by_vehicle: Dictionary[TrackedVehicle, String] = {}
var selected: Array[TrackedVehicle] = []
## Bando que manda el jugador: solo esos se pueden seleccionar.
var controlled_faction_id: String = "A"
var navigation := VehicleNavigation.new()
var view := VehicleOrderView.new()
var projectiles := VehicleProjectiles.new()
var cases := CaseEjector.new()
var blast_damage := VehicleBlastDamage.new()
var sound: SoundService
## JUG-216: humo de la escaramuza (vista) y su dibujo volumétrico; se pasan a cada vehículo nuevo.
var smoke: SmokeService
var smoke_volumes: SmokeVolumes
## JUG-226: lo sólido del mapa (chispas y restos de los daños chocan con él) y el dibujo de daños del mapa
## (VehicleDamageEffects de JUG-227, uno por mapa: lo crea esta fuerza en `setup`).
var solids: SolidField
var damage_effects: VehicleDamageEffects

var _height: Callable
var _cases_ready: bool = false
var _status_label: Label
var _status_panel: PanelContainer
## JUG-253: panel de daño del primer vehículo elegido y botón de reparar orugas.
var damage_panel: VehicleDamagePanel
var _repair_button: Button
var _ramp_button: Button
var _evacuate_button: Button
## JUG-258: subir y bajar a la infantería, escolta, y la cobertura de la partida para los que bajan.
var _dismount_button: Button
var _escort_button: Button
var cover: CoverService


## `bounds`: rectángulo del mapa (x, z); `height`: (x, z) -> y del terreno sin edificios.
func setup(explosions: ExplosionService, bounds: Rect2, height: Callable, sound_service: SoundService = null) -> void:
	_height = height
	sound = sound_service
	navigation.setup(get_world_3d(), bounds, height)
	view.name = "OrderView"
	view.ground_height = height
	add_child(view)
	projectiles.name = "VehicleProjectiles"
	projectiles.explosions = explosions
	add_child(projectiles)
	cases.name = "Cases"
	add_child(cases)
	blast_damage.name = "VehicleBlastDamage"
	add_child(blast_damage)
	if explosions != null:
		blast_damage.setup(explosions)
	damage_effects = VehicleDamageEffects.new()
	damage_effects.name = "VehicleDamageEffects"
	if smoke_volumes != null and not smoke_volumes.volumes.is_empty():
		damage_effects.smoke_volumes = smoke_volumes
	damage_effects.solids = solids
	add_child(damage_effects)
	blast_damage.set_effects(damage_effects)
	_build_status_panel()


## Agrega un vehículo de `definition` apoyado en `ground_point` mirando a `yaw` (rad).
func spawn(definition: VehicleDefinition, ground_point: Vector3, yaw: float, id: String, faction_id: String) -> TrackedVehicle:
	var v := TrackedVehicle.create(definition, id)
	v.name = id
	add_child(v)
	v.debris_parent = self
	v.place_on_ground(ground_point, yaw)
	blast_damage.register(v)
	if v.gun != null:
		if not _cases_ready and definition.main_gun != null:
			cases.setup(definition.main_gun, v.rig.case_scene)
			_cases_ready = true
		v.gun.projectiles = projectiles
		v.gun.cases = cases
		v.gun.fired.connect(_on_fired.bind(v))
	if smoke != null:
		v.set_smoke_services(smoke, smoke_volumes if smoke_volumes != null and not smoke_volumes.volumes.is_empty() else null)
	vehicles.append(v)
	if track_marker != null:
		track_marker.register(v)
	if sound != null:
		sound.register_vehicle(v)
	faction_by_vehicle[v] = faction_id
	navigation.vehicles.append(v)
	var driver := VehicleDriver.attach(v, navigation)
	drivers[v] = driver
	driver.stuck.connect(func(_point: Vector3, reason: String) -> void: message.emit("[VEH] %s atascado: %s" % [id, reason]))
	gunners[v] = VehicleGunner.attach(v)
	if v.crew != null:
		v.crew.dismount_group.cover = cover
	return v


## Los que el jugador puede seleccionar (los de su bando).
func selectable() -> Array[TrackedVehicle]:
	var list: Array[TrackedVehicle] = []
	for v in vehicles:
		if is_instance_valid(v) and faction_by_vehicle.get(v, "") == controlled_faction_id:
			list.append(v)
	return list


func set_selected(list: Array[TrackedVehicle]) -> void:
	selected.assign(list)


## Ir a `point` (con `queue`, como punto de paso); varios, en formación. Devuelve el lugar de cada uno.
func order_move(list: Array[TrackedVehicle], point: Vector3, queue: bool = false) -> PackedVector3Array:
	return VehicleFormation.order_move(list, drivers, point, queue, _height)


## Apuntar y disparar a `point` (un tiro o una ráfaga corta según la cadencia).
func order_fire(list: Array[TrackedVehicle], point: Vector3) -> bool:
	for v in list:
		gunners[v].fire_at(point)
	return not list.is_empty()


func order_stop(list: Array[TrackedVehicle]) -> void:
	for v in list:
		drivers[v].stop()
		gunners[v].cancel()


## JUG-216: salva de granadas de humo de los vehículos de `list`. Devuelve cuántos dispararon.
func order_smoke(list: Array[TrackedVehicle]) -> int:
	var fired := 0
	for v in list:
		if v.smoke_launcher != null and v.fire_smoke_grenades():
			fired += 1
	return fired


## JUG-216: prende el humo de motor si alguno de `list` lo tenía apagado; si no, lo apaga en todos.
## Devuelve el estado pedido.
func order_engine_smoke(list: Array[TrackedVehicle]) -> bool:
	var turn_on := false
	for v in list:
		if v.smoke_launcher != null and not v.smoke_launcher.engine_smoke_on:
			turn_on = true
	for v in list:
		if v.smoke_launcher != null:
			v.set_engine_smoke(turn_on)
	return turn_on


## JUG-225: baja la rampa trasera si alguno de `list` la tiene cerrada o subiendo; si no, la sube en todos.
## Devuelve true si ahora bajan.
func order_ramp(list: Array[TrackedVehicle]) -> bool:
	var lower := false
	for v in list:
		if is_instance_valid(v) and v.ramp != null and (v.ramp.is_closed() or v.ramp.state == VehicleRamp.State.RAISING):
			lower = true
	for v in list:
		if is_instance_valid(v) and v.ramp != null:
			if lower:
				v.open_ramp()
			else:
				v.close_ramp()
	return lower


## JUG-226: evacuar los vehículos de `list` (los ocupantes capaces bajan por la rampa y las escotillas); si alguno
## ya evacúa, se cancela en todos. Devuelve true si empezó alguna evacuación.
func order_evacuate(list: Array[TrackedVehicle]) -> bool:
	var cancel := false
	for v in list:
		if is_instance_valid(v) and v.crew != null and v.crew.is_evacuating():
			cancel = true
	var started := false
	for v in list:
		if not is_instance_valid(v):
			continue
		if cancel:
			v.cancel_evacuation()
		elif v.evacuate():
			started = true
	return started


## JUG-258: con pasajeros adentro, bajan (abanico detrás de la rampa); si no, suben los que bajaron de cada vehículo.
## Devuelve cuántos bajan o suben.
func order_dismount(list: Array[TrackedVehicle]) -> int:
	var inside := false
	for v in list:
		if is_instance_valid(v) and v.crew != null and _passengers_inside(v) > 0:
			inside = true
	var total := 0
	for v in list:
		if is_instance_valid(v) and v.crew != null:
			total += v.crew.dismount() if inside else v.crew.embark()
	message.emit("[VEH] %s: %d" % ["desembarcan" if inside else "embarcan", total])
	return total


## JUG-258: `soldiers` suben a `v` (del mismo bando): caminan a la rampa y entran de a uno hasta llenar los asientos.
func order_embark(v: TrackedVehicle, soldiers: Array[Soldier]) -> int:
	if not is_instance_valid(v) or v.crew == null:
		return 0
	var own: Array[Soldier] = []
	for s in soldiers:
		if s != null and s.faction_id == faction_by_vehicle.get(v, ""):
			own.append(s)
	var n := v.crew.embark_soldiers(own)
	message.emit("[VEH] %d suben a %s%s" % [n, v.entity_id, "" if n == own.size() else " (no hay asiento para todos)"])
	return n


## JUG-258: los de afuera siguen al vehículo en dos filas cuando anda (o se quedan en sus puestos).
func toggle_escort(list: Array[TrackedVehicle]) -> bool:
	var on := true
	for v in list:
		if is_instance_valid(v) and v.crew != null:
			on = not v.crew.dismount_group.escort_enabled
			break
	for v in list:
		if is_instance_valid(v) and v.crew != null:
			v.crew.dismount_group.escort_enabled = on
	return on


func _passengers_inside(v: TrackedVehicle) -> int:
	var n := 0
	for role: String in v.crew.occupants:
		if role.begins_with("passenger_") and v.crew.is_capable(role):
			n += 1
	return n


## JUG-253: reparar las orugas en el campo (quietos; lleva el tiempo de la ficha). Devuelve si alguno empezó; el
## motivo de los que no queda en su modelo de daño (`last_repair_failure`, lo muestra el panel de daño).
func order_repair(list: Array[TrackedVehicle]) -> bool:
	var started := false
	for v in list:
		if is_instance_valid(v) and v.damage_model != null and v.damage_model.start_track_repair().is_empty():
			started = true
	return started


## La geometría cambió en `area`: los vehículos vuelven a evaluar la zona y recalculan sus rutas.
func invalidate_area(area: AABB) -> void:
	navigation.invalidate_area(area)


## Vehículo de `candidates` bajo `screen_pos` (silueta proyectada del casco), o null.
static func pick(camera: Camera3D, candidates: Array[TrackedVehicle], screen_pos: Vector2) -> TrackedVehicle:
	var best: TrackedVehicle = null
	var best_distance := INF
	for v in candidates:
		if not is_instance_valid(v) or camera.is_position_behind(v.global_position):
			continue
		var center := v.global_position + v.global_transform.basis.y * 0.6
		var center_px := camera.unproject_position(center)
		var reach := 0.0
		var half_length := v.definition.hull_length * 0.5
		var half_width := v.definition.hull_width * 0.5
		for corner: Vector3 in [Vector3(half_width, 0.0, half_length), Vector3(-half_width, 0.0, half_length),
				Vector3(half_width, 0.0, -half_length), Vector3(-half_width, 0.0, -half_length)]:
			reach = maxf(reach, center_px.distance_to(camera.unproject_position(v.global_transform * corner)))
		var distance := screen_pos.distance_to(center_px)
		# El casco es más largo que ancho: se acepta hasta el 70 % del alcance de las esquinas.
		if distance <= maxf(reach * 0.7, PICK_MIN_RADIUS_PX) and distance < best_distance:
			best = v
			best_distance = distance
	return best


## Vehículos de `candidates` cuyo centro cae en `rect` (pantalla).
static func in_rect(camera: Camera3D, candidates: Array[TrackedVehicle], rect: Rect2) -> Array[TrackedVehicle]:
	var list: Array[TrackedVehicle] = []
	for v in candidates:
		if is_instance_valid(v) and not camera.is_position_behind(v.global_position) \
				and rect.has_point(camera.unproject_position(v.global_position)):
			list.append(v)
	return list


func _process(_delta: float) -> void:
	view.update_view(vehicles, selected, drivers)
	_update_status()


## JUG-251: el sonido del disparo (y del motor, orugas, lanzahumos y daño) lo pone SoundService.register_vehicle.
func _on_fired(_muzzle: Transform3D, _direction: Vector3, _shooter: TrackedVehicle) -> void:
	pass


## Panel chico (abajo a la izquierda, junto al panel de escuadrones) con el estado de los vehículos
## seleccionados; oculto sin selección.
func _build_status_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "VehicleHud"
	add_child(layer)
	_status_panel = PanelContainer.new()
	_status_panel.name = "VehiclePanel"
	_status_panel.theme = DevTheme.shared()
	var style := DevTheme.box(Color(DevTheme.PANEL, 0.78), DevTheme.LINE, 0, 4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	_status_panel.add_theme_stylebox_override("panel", style)
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.anchor_top = 1.0
	_status_panel.anchor_bottom = 1.0
	_status_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_status_panel.offset_left = 12
	_status_panel.offset_bottom = -12
	_status_panel.visible = false
	layer.add_child(_status_panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_child(box)
	_status_label = Label.new()
	_status_label.name = "VehicleStatus"
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_status_label)
	# JUG-225: botón de la rampa trasera (como la tecla B).
	_ramp_button = Button.new()
	_ramp_button.name = "RampButton"
	_ramp_button.text = "Bajar rampa (B)"
	_ramp_button.focus_mode = Control.FOCUS_NONE
	_ramp_button.tooltip_text = "Baja o sube la rampa trasera (tecla B)"
	_ramp_button.visible = false
	_ramp_button.pressed.connect(func() -> void: order_ramp(selected))
	box.add_child(_ramp_button)
	# JUG-226: botón de evacuar (como la tecla P).
	_evacuate_button = Button.new()
	_evacuate_button.name = "EvacuateButton"
	_evacuate_button.text = "Evacuar (P)"
	_evacuate_button.focus_mode = Control.FOCUS_NONE
	_evacuate_button.tooltip_text = "Los ocupantes bajan por la rampa y las escotillas (tecla P; otra vez cancela)"
	_evacuate_button.visible = false
	_evacuate_button.pressed.connect(func() -> void: order_evacuate(selected))
	box.add_child(_evacuate_button)
	# JUG-258: subir y bajar a la infantería (tecla U) y escolta.
	_dismount_button = Button.new()
	_dismount_button.name = "DismountButton"
	_dismount_button.text = "Desembarcar (U)"
	_dismount_button.focus_mode = Control.FOCUS_NONE
	_dismount_button.tooltip_text = "Los pasajeros bajan por la rampa en abanico; otra vez, suben (tecla U). Para subir a otros: selecciónalos y clic derecho sobre el vehículo"
	_dismount_button.visible = false
	_dismount_button.pressed.connect(func() -> void: order_dismount(selected))
	box.add_child(_dismount_button)
	_escort_button = Button.new()
	_escort_button.name = "EscortButton"
	_escort_button.toggle_mode = true
	_escort_button.button_pressed = true
	_escort_button.text = "Escoltar detrás"
	_escort_button.focus_mode = Control.FOCUS_NONE
	_escort_button.tooltip_text = "Los que bajaron siguen al vehículo detrás en dos filas cuando anda (el vehículo va despacio)"
	_escort_button.visible = false
	_escort_button.toggled.connect(func(_on: bool) -> void: toggle_escort(selected))
	box.add_child(_escort_button)
	_repair_button = Button.new()
	_repair_button.name = "RepairButton"
	_repair_button.text = "Reparar orugas"
	_repair_button.focus_mode = Control.FOCUS_NONE
	_repair_button.tooltip_text = "Reparación en el campo: el vehículo quieto, lleva el tiempo de la ficha"
	_repair_button.visible = false
	_repair_button.pressed.connect(func() -> void: order_repair(selected))
	box.add_child(_repair_button)
	damage_panel = VehicleDamagePanel.new()
	damage_panel.anchor_top = 1.0
	damage_panel.anchor_bottom = 1.0
	damage_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	damage_panel.offset_bottom = -12
	_status_panel.get_parent().add_child(damage_panel)


func _update_status() -> void:
	if _status_panel == null:
		return
	_status_panel.visible = not selected.is_empty()
	var first: TrackedVehicle = null
	for v in selected:
		if is_instance_valid(v):
			first = v
			break
	damage_panel.set_vehicle(first)
	if damage_panel.visible:
		damage_panel.offset_left = _status_panel.position.x + _status_panel.size.x + 8.0
	if selected.is_empty():
		_repair_button.visible = false
		return
	var lines: PackedStringArray = []
	for v in selected.slice(0, 4):
		lines.append("%s · %.0f km/h · %s" % [v.entity_id, v.forward_speed() * 3.6, status_text(v)])
		if gunners[v].status != VehicleGunner.Status.IDLE:
			lines.append("   torreta: %s" % gunners[v].status_name())
		if v.ramp != null and not v.ramp.is_closed():
			lines.append("   rampa: %s" % v.ramp.state_name())
		if v.damage_model != null and v != first and v.damage_model.overall_text() != "OPERATIVO":
			lines.append("   daño: %s" % v.damage_model.status_text())
	if selected.size() > 4:
		lines.append("… y %d más" % (selected.size() - 4))
	_status_label.text = "\n".join(lines)
	var ramps := 0
	var lowering := false
	for v in selected:
		if is_instance_valid(v) and v.ramp != null:
			ramps += 1
			lowering = lowering or v.ramp.is_closed() or v.ramp.state == VehicleRamp.State.RAISING
	_ramp_button.visible = ramps > 0
	_ramp_button.text = "Bajar rampa (B)" if lowering else "Subir rampa (B)"
	var occupied := 0
	var evacuating := false
	for v in selected:
		if is_instance_valid(v) and v.crew != null and v.crew.count() > 0:
			occupied += 1
			evacuating = evacuating or v.crew.is_evacuating()
	_evacuate_button.visible = occupied > 0
	var inside := 0
	var outside := 0
	var escort := true
	for v in selected:
		if is_instance_valid(v) and v.crew != null:
			inside += _passengers_inside(v)
			outside += v.crew.dismount_group.count()
			escort = v.crew.dismount_group.escort_enabled
	_dismount_button.visible = inside > 0 or outside > 0
	_dismount_button.text = "Desembarcar (U)" if inside > 0 else "Embarcar (U)"
	_escort_button.visible = outside > 0
	_escort_button.set_pressed_no_signal(escort)
	var worn := false
	for v in selected:
		if is_instance_valid(v) and v.damage_model != null:
			for track in 2:
				worn = worn or v.is_track_broken(track) or v.state.track_integrity[track] < v.definition.track_integrity
	_repair_button.visible = worn
	_evacuate_button.text = "Cancelar evacuación (P)" if evacuating else "Evacuar (P)"


## Estado de la orden de `v` en pocas palabras (panel y pruebas).
func status_text(v: TrackedVehicle) -> String:
	var driver := drivers[v]
	if driver.status == VehicleDriver.Status.MOVING:
		if driver.is_planning():
			return "calculando ruta"
		if driver.recovering:
			return "trabado, reintenta"
		return "%s, faltan %.0f m" % ["cede el paso" if driver.yielding else "yendo", driver.remaining_distance()]
	if driver.status == VehicleDriver.Status.STUCK:
		return "atascado: %s" % driver.failure_reason
	return driver.status_name()

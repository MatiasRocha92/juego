class_name VehicleCrew
extends Node

## JUG-226: tripulantes (conductor, artillero, comandante) y pasajeros de un vehículo, que son soldados del juego
## (Soldier con su HealthComponent). Montado, el soldado queda oculto, sin colisión y sin procesar su IA ni su
## movimiento; solo su HealthComponent sigue (sangrado y plazos con el reloj de simulación). Su cuerpo de impacto
## es una cápsula en su asiento (VehicleDamageLayout); el daño le llega por DamageService desde
## VehicleDamageModel, en la parte del cuerpo tocada.
## Evacuar (orden del jugador o automática con incendio o munición en deflagración): los capaces salen, los
## tripulantes por sus escotillas (cada escotilla de a uno) y los pasajeros por la rampa (se baja; salen de a uno
## cuando está casi abajo). Cada uno queda parado en el suelo junto al vehículo, en un lugar libre; si no hay
## lugar espera y, pasado EXIT_TIMEOUT, la evacuación termina con fallo (se puede volver a ordenar). Se cancela
## con `cancel_evacuation`. Los abatidos, críticos y muertos quedan adentro (a los heridos se los puede atender
## ahí: VehicleMedevac).
## Un puesto de conductor o artillero sin nadie capaz lo toma otro a los `crew_swap_seconds` (de la ficha):
## conductor ← pasajero o comandante; artillero ← comandante o pasajero. El herido pasa al asiento del que lo
## reemplaza. Llamar en el hilo principal (paso de física del vehículo).

signal evacuation_finished(outcome: String)
signal occupant_left(soldier: Soldier, role: String)
signal seat_taken(role: String, soldier: Soldier)

enum EvacState { IDLE, EVACUATING }

const CREW_ROLES: PackedStringArray = ["driver", "gunner", "commander"]
const TEXT_ROLE: Dictionary = {"driver": "conductor", "gunner": "artillero", "commander": "comandante"}
## Abrir una escotilla y salir por ella (s, de a uno por escotilla).
const HATCH_OPEN_SECONDS: float = 1.5
const HATCH_INTERVAL: float = 2.0
## Por la rampa: salen cuando bajó esta parte y de a uno cada RAMP_INTERVAL.
const RAMP_READY_PROGRESS: float = 0.85
const RAMP_INTERVAL: float = 0.8
## Sin lugar libre para salir durante esto (s): la evacuación termina con fallo.
const EXIT_TIMEOUT: float = 12.0
## Lugar libre para un soldado parado: mundo, obstáculos, vehículos y soldados.
const EXIT_CLEAR_MASK: int = 1 | 2 | (1 << 6) | (1 << 7)
const GROUND_MASK: int = 1 | (1 << 6)

var vehicle: TrackedVehicle
var layout: VehicleDamageLayout
## Ocupantes por rol: "driver", "gunner", "commander", "passenger_0"…
var occupants: Dictionary = {}
## Se montó alguien alguna vez (sin tripulación, el vehículo no depende de ella: vehículos sin soldados).
var manned: bool = false
var evac_state: int = EvacState.IDLE
var evac_auto: bool = false
var last_outcome: String = ""
## Pruebas y HUD: cuántos salieron en la última evacuación.
var evacuated_count: int = 0
var swap_count: int = 0
var _saved_layer: Dictionary = {}
var _vacant_time: Dictionary = {"driver": 0.0, "gunner": 0.0}
var _channel_wait: Dictionary = {}
var _blocked_time: float = 0.0
## JUG-257: los pasajeros que están afuera (desembarco, escolta, embarco, evacuados) y la salida en curso por la rampa.
var dismount_group: VehicleDismountGroup
## JUG-298: evacuación médica (null: el vehículo no sirve para eso, o la partida no tiene atención a heridos).
var medevac: VehicleMedevac
var _dismount_queue: PackedStringArray = PackedStringArray()
var _dismount_wait: float = 0.0
## JUG-291: salida que le toca al próximo (con dos puertas, alternan).
var _next_exit: int = 0
var _dismount_rng := RandomNumberGenerator.new()
var _shape := CapsuleShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()


func setup(owner_vehicle: TrackedVehicle, damage_layout: VehicleDamageLayout) -> void:
	vehicle = owner_vehicle
	layout = damage_layout
	_shape.radius = Soldier.BODY_RADIUS
	_shape.height = Soldier.BODY_HEIGHT
	_query.shape = _shape
	_query.collision_mask = EXIT_CLEAR_MASK
	_ray.collision_mask = GROUND_MASK
	dismount_group = VehicleDismountGroup.new()
	dismount_group.name = "Dismounted"
	add_child(dismount_group)
	dismount_group.setup(owner_vehicle)
	_dismount_rng.seed = hash("dismount:%s" % owner_vehicle.entity_id)


## Roles con asiento: los de la tripulación que trae el rig y un "passenger_i" por asiento del compartimento.
func roles() -> PackedStringArray:
	var list := PackedStringArray()
	for s in layout.crew_seats:
		list.append(s.role)
	for i in vehicle.rig.seats.size():
		list.append("passenger_%d" % i)
	return list


## Sube a `soldier` (ya en el árbol) al asiento `role`. false si el asiento no existe o está ocupado.
func mount(soldier: Soldier, role: String) -> bool:
	if not roles().has(role) or occupants.has(role) or soldier == null:
		return false
	occupants[role] = soldier
	manned = true
	# JUG-228: la tripulación lleva su uniforme (mismas animaciones); los pasajeros, el de siempre.
	if CREW_ROLES.has(role):
		var visual := soldier.get_node_or_null(^"SoldierVisual") as SoldierVisual
		if visual != null:
			visual.set_body_variant(SoldierVisual.BODY_VARIANT_CREW)
	soldier.aboard_vehicle = vehicle
	soldier.stop()
	_saved_layer[soldier] = soldier.collision_layer if soldier.is_capable() else 2
	soldier.collision_layer = 0
	soldier.velocity = Vector3.ZERO
	soldier.visible = false
	soldier.process_mode = Node.PROCESS_MODE_DISABLED
	# El sangrado y los plazos siguen con el reloj de simulación.
	soldier.health.process_mode = Node.PROCESS_MODE_PAUSABLE
	_place(soldier, role)
	return true


func occupant(role: String) -> Soldier:
	var s: Variant = occupants.get(role)
	return s as Soldier if s != null and is_instance_valid(s) else null


func role_of(soldier: Soldier) -> String:
	for role: String in occupants:
		if occupants[role] == soldier:
			return role
	return ""


func count() -> int:
	return occupants.size()


## El puesto `role` tiene alguien capaz.
func is_capable(role: String) -> bool:
	var s := occupant(role)
	return s != null and s.is_capable()


func capable_count() -> int:
	var n := 0
	for role: String in occupants:
		if is_capable(role):
			n += 1
	return n


## Cadera del asiento `role` (sistema del vehículo, con la torreta como está) y su "arriba".
func seat_hip(role: String) -> Vector3:
	if role.begins_with("passenger_"):
		var i := int(role.get_slice("_", 1))
		return vehicle.rig.seats[i].position if i < vehicle.rig.seats.size() else Vector3.ZERO
	var s := layout.seat(role)
	if s == null:
		return Vector3.ZERO
	return turret_to_hull(s.position) if s.frame == VehicleDamageLayout.Frame.TURRET else s.position


## Punto del sistema de la torreta a 0° → sistema del vehículo con el giro actual.
func turret_to_hull(point: Vector3) -> Vector3:
	return layout.turret_pivot + Basis(Vector3.UP, vehicle.state.turret_yaw) * (point - layout.turret_pivot)


func is_evacuating() -> bool:
	return evac_state == EvacState.EVACUATING


## Empieza a evacuar (los capaces salen). `auto`: por incendio o munición. false si no hay a quién sacar o ya
## está evacuando.
func evacuate(auto: bool = false) -> bool:
	if is_evacuating():
		return false
	if capable_count() == 0:
		last_outcome = "sin ocupantes capaces de salir"
		return false
	evac_state = EvacState.EVACUATING
	evac_auto = auto
	evacuated_count = 0
	_blocked_time = 0.0
	_channel_wait.clear()
	for role: String in occupants:
		_channel_wait[_channel(role)] = HATCH_OPEN_SECONDS if not role.begins_with("passenger_") else 0.0
	last_outcome = "evacuando%s" % (" (automática)" if auto else "")
	if _has_passengers():
		vehicle.open_ramp()
		dismount_group.note_exits()
	return true


## JUG-257: desembarco táctico: los pasajeros capaces salen de a uno por la rampa (0,8–1,2 s entre cada uno) en el
## orden del abanico (VehicleDismountGroup.SLOTS); la tripulación se queda. Devuelve cuántos van a salir.
func dismount() -> int:
	if is_evacuating() or is_dismounting() or dismount_group.is_boarding():
		return 0
	var list: Array[String] = []
	for role: String in occupants:
		if role.begins_with("passenger_") and is_capable(role):
			list.append(role)
	list.sort_custom(func(a: String, b: String) -> bool: return int(a.get_slice("_", 1)) < int(b.get_slice("_", 1)))
	if list.is_empty():
		last_outcome = "no hay pasajeros capaces"
		return 0
	_dismount_queue = PackedStringArray(list)
	_dismount_wait = 0.0
	_next_exit = 0
	vehicle.open_ramp()
	dismount_group.note_exits()
	last_outcome = "desembarcando %d" % list.size()
	return list.size()


func is_dismounting() -> bool:
	return not _dismount_queue.is_empty()


## Subiendo o bajando gente: el vehículo no se mueve (y la rampa no se cierra).
func is_transferring() -> bool:
	return is_dismounting() or dismount_group.is_boarding() or medevac != null and medevac.is_loading()


## JUG-257: los de afuera suben (orden inverso, el jefe último). Devuelve cuántos van a subir.
func embark() -> int:
	if is_evacuating() or is_dismounting():
		return 0
	return dismount_group.board()


## JUG-258: `soldiers` (afuera, del bando del vehículo) suben por la rampa, de a uno, hasta llenar los asientos de
## pasajeros libres. Devuelve cuántos van a subir.
func embark_soldiers(soldiers: Array[Soldier]) -> int:
	if is_evacuating() or is_dismounting() or vehicle.damage_model != null and vehicle.damage_model.is_destroyed():
		return 0
	var free := 0
	for role in roles():
		if role.begins_with("passenger_") and not occupants.has(role):
			free += 1
	free -= dismount_group.count()
	var added := 0
	for s in soldiers:
		if added >= free:
			break
		if s == null or not s.is_capable() or s.is_aboard() or dismount_group.has(s):
			continue
		dismount_group.adopt(s)
		added += 1
	if dismount_group.count() == 0:
		return 0
	return dismount_group.board()


func _step_dismount(delta: float) -> void:
	var ramp_ready := vehicle.ramp == null or vehicle.ramp.is_open()
	if not ramp_ready:
		return
	_dismount_wait -= delta
	if _dismount_wait > 0.0:
		return
	while not _dismount_queue.is_empty() and not is_capable(_dismount_queue[0]):
		_dismount_queue.remove_at(0)
	if _dismount_queue.is_empty():
		last_outcome = "desembarcaron"
		return
	var spot: Variant = _ramp_spot()
	if spot == null:
		return
	var role := _dismount_queue[0]
	_dismount_queue.remove_at(0)
	var s := occupant(role)
	var slot: int = dismount_group.count()
	_release(role, spot)
	dismount_group.add(s, role, slot, false)
	# Bajo fuego salen más seguido (0,5–0,8 s).
	var interval := dismount_group.exit_interval()
	_dismount_wait = _dismount_rng.randf_range(interval.x, interval.y)
	if _dismount_queue.is_empty():
		last_outcome = "desembarcaron"
		# Bajó el último: la rampa sube al rato (el vehículo queda listo para moverse o apoyar con fuego).
		dismount_group.close_ramp_later(VehicleDismountGroup.RAMP_CLOSE_DELAY)


## Salidas (sistema del vehículo): las de la rampa o las puertas; sin ninguna, el punto del rig.
func exit_frames() -> Array[Transform3D]:
	if vehicle.ramp != null:
		return vehicle.ramp.exit_frames()
	return [Transform3D(Basis.IDENTITY, vehicle.rig.exit_point)]


## Lugar libre al pie de la rampa o de la puerta que toca (mundo) o null.
func _ramp_spot() -> Variant:
	var frames := exit_frames()
	for k in frames.size():
		var spot: Variant = _spot_at(frames[(_next_exit + k) % frames.size()])
		if spot != null:
			_next_exit = (_next_exit + k + 1) % frames.size()
			return spot
	return null


func _spot_at(frame: Transform3D) -> Variant:
	var space := vehicle.get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, Vector3(0.6, 0, 0.3), Vector3(-0.6, 0, 0.3), Vector3(0, 0, 0.9)]:
		var world := vehicle.global_transform * (frame * offset)
		_ray.from = world + Vector3.UP * 3.0
		_ray.to = world - Vector3.UP * 6.0
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var ground: Vector3 = hit["position"]
		_query.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (Soldier.BODY_HEIGHT * 0.5 + 0.05))
		if space.intersect_shape(_query, 1).is_empty():
			return ground
	return null


## Corta la evacuación: los que salieron quedan afuera; los demás, adentro.
func cancel_evacuation() -> bool:
	if not is_evacuating():
		return false
	_finish("cancelada")
	return true


func physics_step(delta: float) -> void:
	for role: String in occupants.keys():
		var s := occupant(role)
		if s == null:
			occupants.erase(role)
			continue
		_place(s, role)
	if manned:
		_step_swaps(delta)
	if is_evacuating():
		_step_evacuation(delta)
	if is_dismounting():
		_step_dismount(delta)
	dismount_group.physics_step(delta)


func status_text() -> String:
	var parts := PackedStringArray()
	for role in CREW_ROLES:
		var s := occupant(role)
		parts.append("%s %s" % [TEXT_ROLE[role], "—" if s == null else _health_word(s)])
	var passengers := 0
	var passengers_ok := 0
	for role: String in occupants:
		if role.begins_with("passenger_"):
			passengers += 1
			if is_capable(role):
				passengers_ok += 1
	parts.append("pasajeros %d/%d capaces" % [passengers_ok, passengers])
	if is_evacuating():
		parts.append("EVACUANDO")
	return " · ".join(parts)


# --- Internos ------------------------------------------------------------------------------

func _place(s: Soldier, role: String) -> void:
	# Los pies bajo la cadera (sentado): solo para que la posición registrada esté en el asiento.
	s.global_position = vehicle.global_transform * (seat_hip(role) - Vector3.UP * 0.45)


func _step_swaps(delta: float) -> void:
	for role: String in ["driver", "gunner"]:
		if layout.seat(role) == null:
			continue
		if is_capable(role):
			_vacant_time[role] = 0.0
			continue
		_vacant_time[role] = float(_vacant_time[role]) + delta
		if float(_vacant_time[role]) < vehicle.definition.crew_swap_seconds:
			continue
		var substitute := _substitute_for(role)
		if substitute.is_empty():
			continue
		var taker := occupant(substitute)
		var former := occupant(role)
		occupants[role] = taker
		if former != null:
			occupants[substitute] = former
		else:
			occupants.erase(substitute)
		_vacant_time[role] = 0.0
		swap_count += 1
		seat_taken.emit(role, taker)


func _substitute_for(role: String) -> String:
	var order := PackedStringArray()
	var passengers := PackedStringArray()
	for r: String in occupants:
		if r.begins_with("passenger_"):
			passengers.append(r)
	passengers.sort()
	if role == "driver":
		order.append_array(passengers)
		order.append("commander")
	else:
		order.append("commander")
		order.append_array(passengers)
	for r in order:
		if r != role and is_capable(r):
			return r
	return ""


func _has_passengers() -> bool:
	for role: String in occupants:
		if role.begins_with("passenger_") and is_capable(role):
			return true
	return false


## Por dónde sale cada uno: su escotilla (tripulantes) o la rampa (pasajeros; sin rampa, la del comandante).
func _channel(role: String) -> String:
	if role.begins_with("passenger_"):
		return "ramp" if vehicle.ramp != null else "commander"
	return role


func _step_evacuation(delta: float) -> void:
	var pending := 0
	var blocked := false
	var ramp_ready := vehicle.ramp == null or vehicle.ramp.is_open() \
		or (vehicle.ramp.is_moving() and vehicle.ramp.state == VehicleRamp.State.LOWERING and vehicle.ramp.progress() >= RAMP_READY_PROGRESS)
	for channel: String in _channel_wait.keys():
		_channel_wait[channel] = maxf(0.0, float(_channel_wait[channel]) - delta)
	var roles_now := occupants.keys()
	roles_now.sort()
	for role: String in roles_now:
		if not is_capable(role):
			continue
		pending += 1
		var channel := _channel(role)
		if float(_channel_wait.get(channel, 0.0)) > 0.0:
			continue
		if channel == "ramp" and not ramp_ready:
			continue
		var spot: Variant = _free_exit(role)
		if spot == null:
			blocked = true
			continue
		_dismount(role, spot)
		_channel_wait[channel] = RAMP_INTERVAL if channel == "ramp" else HATCH_INTERVAL
		pending -= 1
	_blocked_time = _blocked_time + delta if blocked else 0.0
	if pending == 0:
		_finish("completa: salieron %d" % evacuated_count)
	elif _blocked_time >= EXIT_TIMEOUT:
		_finish("falló: no hay lugar libre para salir (quedan %d adentro)" % pending)


func _finish(outcome: String) -> void:
	evac_state = EvacState.IDLE
	last_outcome = outcome
	evacuation_finished.emit(outcome)


## Lugar libre en el suelo para que salga `role` (mundo), o null.
func _free_exit(role: String) -> Variant:
	var base := Vector3.ZERO
	var spread := Vector3.RIGHT
	if role.begins_with("passenger_"):
		var i := int(role.get_slice("_", 1))
		# Al pie de la rampa (o de la puerta que toca), en dos columnas que se abren hacia afuera.
		var frames := exit_frames()
		var frame := frames[i % frames.size()]
		var row := i / frames.size()
		base = frame * Vector3((0.8 if row % 2 == 0 else -0.8), 0.0, 0.7 * float(row / 2))
	else:
		var s := layout.seat(role)
		base = s.exit if s != null else Vector3(2.5, 0.0, 0.0)
		spread = Vector3.BACK
	var space := vehicle.get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, spread * 1.0, -spread * 1.0, spread * 2.0, -spread * 2.0, Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)]:
		var world := vehicle.global_transform * (base + offset)
		_ray.from = world + Vector3.UP * 3.0
		_ray.to = world - Vector3.UP * 6.0
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var ground: Vector3 = hit["position"]
		_query.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (Soldier.BODY_HEIGHT * 0.5 + 0.05))
		if space.intersect_shape(_query, 1).is_empty():
			return ground
	return null


func _dismount(role: String, ground: Vector3) -> void:
	var s := occupant(role)
	_release(role, ground)
	evacuated_count += 1
	# JUG-257: evacuación de emergencia: se alejan 35–45 m del vehículo.
	dismount_group.add(s, role, dismount_group.count(), true)
	occupant_left.emit(s, role)


## Saca a `role` al suelo en `ground` (visible, con colisión y procesando), mirando hacia afuera.
func _release(role: String, ground: Vector3) -> void:
	var s := occupant(role)
	occupants.erase(role)
	s.aboard_vehicle = null
	s.process_mode = Node.PROCESS_MODE_INHERIT
	s.health.process_mode = Node.PROCESS_MODE_INHERIT
	s.visible = true
	s.collision_layer = int(_saved_layer.get(s, 2))
	_saved_layer.erase(s)
	s.velocity = Vector3.ZERO
	s.global_position = ground
	var away := ground - vehicle.global_position
	away.y = 0.0
	if away.length() > 0.01:
		s.face(away.normalized())
	s.leave_vehicle()


static func _health_word(s: Soldier) -> String:
	var text: String = HealthComponent.STATE_TEXT.get(s.health.state, "")
	return "sano" if text.is_empty() else text

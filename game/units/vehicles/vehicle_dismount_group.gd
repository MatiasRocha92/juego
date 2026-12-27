class_name VehicleDismountGroup
extends Node

## JUG-257: los pasajeros de un vehículo cuando están afuera. Asesor táctico (FM 3-21.71, ATP 3-21.8; cifras de
## criterio propio en docs/tareas/JUG-257.md):
## - Desembarco: salen de a uno por la rampa en el orden del dibujo del usuario (dibujos/evacuacion-bradley.png),
##   alternando lados en abanico (SLOTS, desde el pie de la rampa), cada uno con su sector de vigilancia (la torreta
##   cubre de 11 a 1 h) y de rodilla.
## - Escolta: si el vehículo anda, lo siguen detrás en dos filas escalonadas sobre su rastro (no cortan las curvas), a
##   8–10 m de la popa y 5 m entre ellos; si el vehículo frena se detienen a 6 m; parado más de 2 s, de rodilla en
##   sectores alternos; si retrocede, salen del pasillo de atrás. Con la escolta el vehículo no pasa de ESCORT_SPEED.
## - Cono del arma: nadie se queda delante del cañón (±8°) ni a menos de 3 m de la boca.
## - Embarco: orden inverso (el último en salir sube primero, el jefe último); la rampa se cierra 1 s después.
## - Evacuación de emergencia: corren 35–45 m lejos del vehículo y se ponen de rodilla.
## - Bajo fuego (amenaza conocida: el vehículo recibió un tiro directo, o alguno de afuera vio u oyó al enemigo, o
##   `report_threat`): salen más seguido (0,5–0,8 s) y corriendo (4 m/s), y en vez del abanico se ponen a la sombra del
##   casco, del lado contrario a la amenaza, en filas a 1 m del casco y 2 m entre ellos (FM 3-21.71: desmontar con el
##   vehículo entre la escuadra y el enemigo); de rodilla mirando a la amenaza, cuerpo a tierra si están clavados por la
##   supresión; reaccionan antes (0,15–0,4 s) y no se reacomodan. La evacuación corre lejos del enemigo. Pasados
##   THREAT_MEMORY s sin novedades vuelven al abanico. Si el vehículo dispara, la fila de escolta del lado del blanco
##   se pega 1 m al eje.
## - Naturalidad: cada soldado con su semilla (id): retardo de reacción 0,2–0,8 s (el jefe primero), paso ±10 %,
##   mira su sector ±20° cambiando cada 2–5 s, cada 15–30 s mira al jefe, posturas no sincronizadas, pequeños
##   reacomodos cada 8–20 s. Nunca salen de su sector ni se acercan a menos de MIN_SEPARATION.
## Solo da órdenes a los soldados (move_to, postura, giro quieto); no toca su salud ni su IA de combate. La
## escribe y la lee VehicleCrew (dueño) y el panel; un soldado que sube al vehículo sale del grupo.

enum Mode { HOLD, ESCORT, BOARDING, EVAC }
enum State { WAIT, MOVING, POSTED, BOARDING }

## Puestos del abanico, en el orden de salida: (x a la derecha del vehículo, z hacia atrás) desde el pie de la rampa,
## y la hora hacia la que mira (12 al frente del vehículo).
const SLOTS: Array[Vector3] = [
	Vector3(-2.5, 9.5, 0.5), Vector3(2.5, 2.5, 0.5), Vector3(-3.0, 7.0, 6.0), Vector3(3.0, 5.0, 6.0),
	Vector3(-4.5, 8.5, 2.0), Vector3(4.5, 3.5, 2.0), Vector3(1.3, 6.0, 2.5), Vector3(-1.3, 6.0, 2.5),
]
## JUG-291: con puertas laterales, puestos de cada costado en orden de salida: (m hacia afuera de la puerta, m hacia
## atrás, hora a la que mira el del costado izquierdo; el derecho, en espejo).
const SIDE_SLOTS: Array[Vector3] = [
	Vector3(2.5, 3.2, 8.0), Vector3(2.8, -2.6, 10.0), Vector3(5.0, 5.8, 7.5), Vector3(5.0, 0.4, 9.0),
	Vector3(5.6, -4.8, 10.5), Vector3(2.3, 6.2, 7.0), Vector3(7.3, 3.0, 9.0), Vector3(7.3, -2.2, 9.5),
]
const EXIT_INTERVAL := Vector2(0.8, 1.2)
const BOARD_INTERVAL := Vector2(0.8, 1.2)
const REACTION := Vector2(0.2, 0.8)
const LEADER_REACTION: float = 0.1
const SPEED_VARIATION: float = 0.1
const SCAN_HALF_DEG: float = 20.0
const SCAN_PAUSE := Vector2(2.0, 5.0)
const LOOK_LEADER_EVERY := Vector2(15.0, 30.0)
const LOOK_LEADER_SECONDS: float = 1.0
const POSTURE_DELAY := Vector2(0.3, 1.5)
const FIDGET_EVERY := Vector2(8.0, 20.0)
const FIDGET_STEP := Vector2(0.5, 1.0)
const FIDGET_RADIUS: float = 1.5
const TURN_RATE: float = 3.0
const MIN_SEPARATION: float = 2.0
## Escolta.
const FILE_X: float = 2.5
const FILE_FIRST := Vector2(8.0, 10.0)
const FILE_SPACING: float = 5.0
const FILE_STAGGER: float = 2.5
const ESCORT_STOP_DISTANCE: float = 6.0
const ESCORT_KNEEL_AFTER: float = 2.0
const ESCORT_SPEED: float = 2.5
const ESCORT_MOVING: float = 0.5
const ESCORT_REPATH: float = 1.2
const TRAIL_STEP: float = 1.0
const TRAIL_LENGTH: int = 120
const REVERSE_SPEED: float = 0.3
const CORRIDOR_LENGTH: float = 15.0
const CORRIDOR_MARGIN: float = 1.5
## Cono del arma.
const CONE_HALF_DEG: float = 8.0
const CONE_RANGE: float = 120.0
const MUZZLE_CLEAR: float = 3.0
const CONE_STEP: float = 2.5
## Evacuación.
const EVAC_DISTANCE := Vector2(35.0, 45.0)
const BOARD_REACH: float = 1.2
## JUG-298: a esta distancia del casco (m) se lo rodea para llegar a la rampa.
const HULL_CLEARANCE: float = 1.3
## Después del último que baja (o sube), la rampa sube a los (s).
const RAMP_CLOSE_DELAY: float = 1.5
## Reenvío si la marcha se corta lejos de la meta (bloqueos entre ellos; respaldo si no hay mapa de caminos).
const RESEND_DISTANCE: float = 1.5
const MAX_RESENDS: int = 30
## Bajo fuego.
const THREAT_MEMORY: float = 20.0
const THREAT_POLL: float = 0.25
const THREAT_FRESH: float = 8.0
const HEARD_RANGE: float = 40.0
const THREAT_SHIFT_DEG: float = 35.0
const UNDER_FIRE_EXIT := Vector2(0.5, 0.8)
const UNDER_FIRE_BOARD: float = 0.5
const UNDER_FIRE_REACTION := Vector2(0.15, 0.4)
const UNDER_FIRE_SPEED: float = 4.0
const LEE_GAP: float = 1.0
const LEE_ROW: float = 2.0
const LEE_SPACING: float = 2.4
## JUG-291: medio ancho (m) de la franja que se deja libre delante de una puerta lateral.
const DOOR_CLEAR: float = 1.1
const THREAT_SCAN_DEG: float = 8.0
const FIRE_HUG_SECONDS: float = 3.0
const FIRE_HUG: float = 1.0
## Con cobertura en la partida: a los 3–6 s a la sombra del casco, cada uno va a la cubierta libre más cercana a menos
## de 15 m que lo proteja de la amenaza y quede fuera del cono del arma (regla 4 del asesor).
const COVER_AFTER := Vector2(3.0, 6.0)
const COVER_RADIUS: float = 15.0
const COVER_FACING: float = 0.5
const COVER_RENEW: float = 10.0

var vehicle: TrackedVehicle
## JUG-258: cobertura de la partida (null en el laboratorio): bajo fuego, desde la sombra del casco van a la cubierta
## libre más cercana.
var cover: CoverService
var mode: int = Mode.HOLD
## Seguir al vehículo cuando anda (si no, se quedan en sus puestos).
var escort_enabled: bool = true
## Miembros en orden de salida: {"soldier", "slot", "role", "state", "rng", "speed", "wait", "goal", "posture_at",
## "scan_at", "scan_yaw", "leader_at", "leader_until", "fidget_at", "offset", "file", "rank", "board_order"}.
var members: Array[Dictionary] = []
var boarding_left: int = 0
var last_outcome: String = ""
## Para las pruebas: segundos (reloj del grupo) en que cada uno empezó a moverse en la última orden.
var start_times: Dictionary = {}
## Costo medido (pasos con alguien afuera y µs acumulados), para las pruebas.
var step_count: int = 0
var step_usec_total: int = 0
var _clock: float = 0.0
var _trail: PackedVector3Array = PackedVector3Array()
var _stopped_time: float = 0.0
var _board_next: float = 0.0
var _close_ramp_at: float = -1.0
var _was_moving: bool = false
## Amenaza conocida (mundo) y hasta cuándo vale (reloj del grupo).
var threat_point: Vector3 = Vector3.INF
var _threat_until: float = -1.0
var _threat_poll: float = 0.0
var _was_under_fire: bool = false
var _lee_dir: Vector3 = Vector3.ZERO
var _last_gun_fire: float = -100.0
var _sources_connected: bool = false
## JUG-291: salidas usadas en el último desembarco (de ellas salen los puestos del abanico); vacío: las de ahora.
var _used_exits: Array[Transform3D] = []


func setup(owner_vehicle: TrackedVehicle) -> void:
	vehicle = owner_vehicle


## Hay una amenaza conocida y reciente.
func under_fire() -> bool:
	return threat_point != Vector3.INF and _clock < _threat_until


## Avisa de una amenaza en `point` (la usan el modelo de daño, lo que ven y oyen los de afuera, y las órdenes).
func report_threat(point: Vector3, seconds: float = THREAT_MEMORY) -> void:
	threat_point = point
	_threat_until = maxf(_threat_until, _clock + seconds)


## Intervalo entre los que salen por la rampa (lo usa VehicleCrew).
func exit_interval() -> Vector2:
	return UNDER_FIRE_EXIT if under_fire() else EXIT_INTERVAL


func count() -> int:
	return members.size()


func is_boarding() -> bool:
	return mode == Mode.BOARDING and not members.is_empty()


func has(soldier: Soldier) -> bool:
	return _index_of(soldier) >= 0


func leader() -> Soldier:
	for m in members:
		var s: Soldier = m["soldier"]
		if is_instance_valid(s) and s.is_capable():
			return s
	return null


func has_side_doors() -> bool:
	return vehicle.ramp is VehicleSideDoors and (vehicle.ramp as VehicleSideDoors).are_lateral()


## JUG-291: guarda por dónde se está saliendo (lo llama VehicleCrew al abrir).
func note_exits() -> void:
	_used_exits = _exits_now()


func _exits_now() -> Array[Transform3D]:
	if vehicle.ramp != null:
		return vehicle.ramp.exit_frames()
	return [Transform3D(Basis.IDENTITY, vehicle.rig.exit_point)]


## Pie de la rampa, o de la puerta en uso más cercana a `near` (mundo, en el suelo): de ahí salen y ahí suben.
func ramp_foot(near: Vector3 = Vector3.INF) -> Vector3:
	var best := Vector3.INF
	for frame in _exits_now():
		var foot := vehicle.global_transform * frame.origin
		if best == Vector3.INF or near.is_finite() and near.distance_to(foot) < near.distance_to(best):
			best = foot
	return best


## JUG-298: puntos por los que pasar desde `from` hasta el pie de la rampa sin atravesar el casco (los soldados no
## chocan con los vehículos): por el costado que tiene más cerca. Con puertas laterales, directo a la más cercana.
func route_to_ramp(from: Vector3) -> Array[Vector3]:
	var stops: Array[Vector3] = []
	if not has_side_doors():
		var at := vehicle.to_local(from)
		var half_length := vehicle.definition.hull_length * 0.5
		var side := (vehicle.definition.hull_width * 0.5 + HULL_CLEARANCE) * (1.0 if at.x >= 0.0 else -1.0)
		if at.z < -half_length and absf(at.x) < absf(side):
			stops.append(vehicle.to_global(Vector3(side, 0.0, -half_length - HULL_CLEARANCE * 0.5)))
		if at.z < half_length:
			stops.append(vehicle.to_global(Vector3(side, 0.0, half_length + HULL_CLEARANCE * 0.5)))
	stops.append(ramp_foot(from))
	return stops


## Popa del vehículo (sistema del vehículo): de ahí sale el rastro de la escolta.
func _stern_local() -> Vector3:
	return Vector3(0.0, 0.0, vehicle.definition.hull_length * 0.5 + 0.9) if has_side_doors() else vehicle.rig.exit_point


## Puesto `slot` del abanico (mundo, sobre el suelo aproximado) y la dirección en que mira.
func slot_point(slot: int) -> Vector3:
	if has_side_doors():
		var frame := _slot_exit(slot)
		var k := slot / maxi(1, _slot_exits().size())
		var own := SIDE_SLOTS[k % SIDE_SLOTS.size()]
		var out := frame.basis.z
		return vehicle.global_transform * (frame.origin + out * (own.x + 2.5 * (k / SIDE_SLOTS.size())) + Vector3.BACK * own.y)
	var s := SLOTS[slot % SLOTS.size()]
	var ring := 1.0 + float(slot / SLOTS.size()) * 0.5
	return vehicle.global_transform * (vehicle.rig.exit_point + Vector3(s.x * ring, 0.0, s.z * ring))


func _slot_exits() -> Array[Transform3D]:
	return _used_exits if not _used_exits.is_empty() else _exits_now()


func _slot_exit(slot: int) -> Transform3D:
	var frames := _slot_exits()
	return frames[slot % frames.size()]


func slot_facing(slot: int) -> Vector3:
	if has_side_doors():
		var hour := SIDE_SLOTS[(slot / maxi(1, _slot_exits().size())) % SIDE_SLOTS.size()].z
		return vehicle.global_transform.basis * _hour_dir(hour if _slot_exit(slot).basis.z.x < 0.0 else 12.0 - hour)
	return vehicle.global_transform.basis * _hour_dir(SLOTS[slot % SLOTS.size()].y)


static func _hour_dir(hour: float) -> Vector3:
	var a := deg_to_rad(hour * 30.0)
	return Vector3(sin(a), 0.0, -cos(a))


## Agrega a `soldier` (ya afuera, en `at`) con el puesto `slot` del abanico. `evac`: emergencia, corre lejos.
func add(soldier: Soldier, role: String, slot: int, evac: bool) -> void:
	if soldier == null or has(soldier):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("dismount:%s" % soldier.entity_id)
	var m := {"soldier": soldier, "slot": slot, "role": role, "state": State.WAIT, "rng": rng,
		"speed": 1.0 + rng.randf_range(-SPEED_VARIATION, SPEED_VARIATION), "wait": 0.0, "goal": Vector3.INF,
		"posture_at": -1.0, "scan_at": 0.0, "scan_yaw": 0.0, "leader_at": 0.0, "leader_until": -1.0,
		"fidget_at": 0.0, "offset": Vector3.ZERO, "file": slot % 2, "rank": slot / 2, "evac": evac}
	m["leader_at"] = _clock + rng.randf_range(LOOK_LEADER_EVERY.x, LOOK_LEADER_EVERY.y)
	m["fidget_at"] = _clock + rng.randf_range(FIDGET_EVERY.x, FIDGET_EVERY.y)
	members.append(m)
	soldier.vehicle_group = self
	if evac:
		mode = Mode.EVAC
	elif mode == Mode.BOARDING:
		mode = Mode.HOLD
	# Al salir ya va a su puesto (sin retardo: la salida misma está espaciada).
	if evac:
		_send(m, _evac_point(m), Locomotion.MOVE_SPEED)
	else:
		_send(m, _home(m), UNDER_FIRE_SPEED if under_fire() else Locomotion.TACTICAL_SPEED)


## JUG-258: suma a alguien que estaba afuera sin haber bajado de este vehículo (para subirlo): queda quieto donde
## está hasta la orden de subir.
func adopt(soldier: Soldier) -> void:
	if soldier == null or has(soldier):
		return
	soldier.stop()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("dismount:%s" % soldier.entity_id)
	var m := {"soldier": soldier, "slot": members.size(), "role": "", "state": State.POSTED, "rng": rng,
		"speed": 1.0 + rng.randf_range(-SPEED_VARIATION, SPEED_VARIATION), "wait": 0.0, "goal": soldier.global_position,
		"posture_at": -1.0, "scan_at": _clock + 1.0, "scan_yaw": 0.0, "leader_at": _clock + 30.0, "leader_until": -1.0,
		"fidget_at": _clock + 60.0, "offset": Vector3.ZERO, "file": members.size() % 2, "rank": members.size() / 2,
		"evac": false}
	members.append(m)
	soldier.vehicle_group = self


func close_ramp_later(seconds: float) -> void:
	_close_ramp_at = _clock + seconds


func remove(soldier: Soldier) -> void:
	var i := _index_of(soldier)
	if i >= 0:
		_release_cover(members[i])
		members.remove_at(i)
		if is_instance_valid(soldier) and soldier.vehicle_group == self:
			soldier.vehicle_group = null


## Orden de subir: en orden inverso de salida (el jefe último). Con `only`, solo esos. Los que no tienen asiento
## (JUG-298: lo puede ocupar un herido) quedan afuera. Devuelve cuántos van a subir.
func board(only: Array[Soldier] = []) -> int:
	_prune()
	if members.is_empty():
		return 0
	var before := mode
	mode = Mode.BOARDING
	var seats := 0
	for role in vehicle.crew.roles():
		if role.begins_with("passenger_") and not vehicle.crew.occupants.has(role):
			seats += 1
	var order := members.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) > int(b["slot"]))
	var k := 0
	for m: Dictionary in order:
		var s: Soldier = m["soldier"]
		m.erase("board_order")
		var own_post := VehicleCrew.CREW_ROLES.has(m["role"]) and not vehicle.crew.occupants.has(m["role"])
		if not s.is_capable() or not only.is_empty() and not only.has(s) or seats == 0 and not own_post:
			continue
		seats -= 0 if own_post else 1
		m["board_order"] = k
		m["state"] = State.WAIT
		k += 1
	boarding_left = k
	if k == 0:
		mode = before
		last_outcome = "no hay quién suba"
		return 0
	_board_next = _clock
	if has_side_doors() and vehicle.ramp.is_closed():
		_used_exits.clear()
	vehicle.open_ramp()
	last_outcome = "subiendo %d" % k
	return k


## Corta la subida: los que no subieron vuelven a sus puestos.
func cancel_boarding() -> void:
	if mode != Mode.BOARDING:
		return
	mode = Mode.HOLD
	for m in members:
		_reorder(m, _home(m), Locomotion.TACTICAL_SPEED)


func physics_step(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_physics_step(delta)
	if not members.is_empty():
		step_count += 1
		step_usec_total += Time.get_ticks_usec() - t0


func _physics_step(delta: float) -> void:
	_clock += delta
	_prune()
	_connect_sources()
	_poll_threats(delta)
	_step_trail()
	if _close_ramp_at >= 0.0 and _clock >= _close_ramp_at:
		_close_ramp_at = -1.0
		if not vehicle.crew.is_transferring():
			vehicle.close_ramp()
	vehicle.escort_speed_limit = ESCORT_SPEED if escort_enabled and mode == Mode.HOLD and not members.is_empty() else INF
	if members.is_empty():
		_was_moving = false
		return
	var moving := absf(vehicle.forward_speed()) > ESCORT_MOVING
	_stopped_time = 0.0 if moving else _stopped_time + delta
	_step_threat_change(moving)
	match mode:
		Mode.BOARDING:
			_step_boarding()
		Mode.HOLD:
			if escort_enabled and (moving or _was_moving):
				_step_escort(moving)
			_was_moving = moving or (_was_moving and _stopped_time < ESCORT_KNEEL_AFTER)
	for m in members:
		_step_member(m, delta)
	if mode != Mode.EVAC and mode != Mode.BOARDING:
		_step_cone()


# --- Órdenes a cada soldado ---------------------------------------------------------------

## Orden con retardo de reacción propio (el jefe casi enseguida).
func _reorder(m: Dictionary, goal: Vector3, speed: float) -> void:
	var rng: RandomNumberGenerator = m["rng"]
	var s: Soldier = m["soldier"]
	var reaction := UNDER_FIRE_REACTION if under_fire() else REACTION
	m["wait"] = _clock + (LEADER_REACTION if s == leader() else rng.randf_range(reaction.x, reaction.y))
	m["goal"] = goal
	m["goal_speed"] = speed
	m["state"] = State.WAIT


func _send(m: Dictionary, goal: Vector3, speed: float) -> void:
	var s: Soldier = m["soldier"]
	if not s.is_capable():
		return
	m["goal"] = goal
	m["goal_speed"] = speed
	m["state"] = State.MOVING
	m["posture_at"] = -1.0
	if not start_times.has(s.entity_id):
		start_times[s.entity_id] = _clock
	s.move_to(goal, 0.4, speed * float(m["speed"]))


func _step_member(m: Dictionary, delta: float) -> void:
	var s: Soldier = m["soldier"]
	if not s.is_capable():
		return
	var rng: RandomNumberGenerator = m["rng"]
	match int(m["state"]):
		State.WAIT:
			if mode == Mode.BOARDING:
				return
			if m["goal"] != Vector3.INF and _clock >= float(m["wait"]):
				_send(m, m["goal"], float(m.get("goal_speed", Locomotion.TACTICAL_SPEED)))
		State.MOVING:
			if not s.locomotion.is_moving and not s.locomotion.is_braking():
				# Se paró lejos (bloqueo de la marcha o sin mapa de caminos en un tramo largo): sigue.
				var goal: Vector3 = m["goal"]
				if goal != Vector3.INF and GroundMath.flat(goal - s.global_position).length() > RESEND_DISTANCE \
						and int(m.get("resends", 0)) < MAX_RESENDS:
					m["resends"] = int(m.get("resends", 0)) + 1
					s.move_to(goal, 0.6, float(m.get("goal_speed", Locomotion.TACTICAL_SPEED)) * float(m["speed"]))
					return
				m["resends"] = 0
				m["fidgeting"] = false
				m["state"] = State.POSTED
				m["posted_at"] = _clock
				m["posture_at"] = _clock + rng.randf_range(POSTURE_DELAY.x, POSTURE_DELAY.y)
				m["scan_at"] = _clock + rng.randf_range(SCAN_PAUSE.x, SCAN_PAUSE.y)
				m["scan_yaw"] = 0.0
		State.POSTED:
			var hot := under_fire()
			# Bajo fuego, cuerpo a tierra si la supresión lo clavó; si no, de rodilla.
			var wanted := Posture.Stance.PRONE if hot and s.suppression.is_pinned() else Posture.Stance.CROUCHED
			if m["posture_at"] < 0.0 and s.posture.target_stance != wanted:
				m["posture_at"] = _clock + rng.randf_range(0.1, 0.4)
			if m["posture_at"] >= 0.0 and _clock >= float(m["posture_at"]):
				s.posture.request(wanted)
				# Si todavía no podía (frenando, girando), lo vuelve a intentar enseguida.
				m["posture_at"] = -1.0 if s.posture.target_stance == wanted else _clock + 0.4
			if _clock >= float(m["scan_at"]):
				m["scan_at"] = _clock + rng.randf_range(SCAN_PAUSE.x, SCAN_PAUSE.y)
				var half := THREAT_SCAN_DEG if hot else SCAN_HALF_DEG
				m["scan_yaw"] = deg_to_rad(rng.randf_range(-half, half))
			var look := _sector(m).rotated(Vector3.UP, float(m["scan_yaw"]))
			var lead := leader()
			if not hot and lead != null and lead != s and _clock >= float(m["leader_at"]):
				m["leader_at"] = _clock + rng.randf_range(LOOK_LEADER_EVERY.x, LOOK_LEADER_EVERY.y)
				m["leader_until"] = _clock + LOOK_LEADER_SECONDS
			if not hot and _clock < float(m["leader_until"]) and lead != null:
				look = lead.global_position - s.global_position
			_turn(s, look, delta)
			if hot and mode == Mode.HOLD and not _was_moving:
				_step_cover(m)
			if mode == Mode.HOLD and not hot and not _was_moving and _clock >= float(m["fidget_at"]):
				m["fidget_at"] = _clock + rng.randf_range(FIDGET_EVERY.x, FIDGET_EVERY.y)
				_fidget(m)
		State.BOARDING:
			var foot := ramp_foot(s.global_position)
			var gap := GroundMath.flat(foot - s.global_position).length()
			if gap <= BOARD_REACH or (not s.locomotion.is_moving and not s.locomotion.is_braking() and gap <= BOARD_REACH * 2.0):
				_mount(m)
			elif not s.locomotion.is_moving and not s.locomotion.is_braking():
				s.move_to(foot, 0.5, Locomotion.TACTICAL_SPEED * float(m["speed"]))


## Hacia dónde vigila: su sector del abanico; en escolta, la fila izquierda a las 7–10 h, la derecha a las 2–5 h y el
## último de cada fila a las 6; en evacuación, lejos del vehículo.
func _sector(m: Dictionary) -> Vector3:
	if under_fire():
		var to := GroundMath.flat(threat_point - (m["soldier"] as Soldier).global_position)
		if to.length() > 0.1:
			return to.normalized()
	if mode == Mode.EVAC:
		var away := GroundMath.flat((m["soldier"] as Soldier).global_position - vehicle.global_position)
		return away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	if bool(m.get("escort_posted", false)):
		var last := int(m["rank"]) == _file_size(int(m["file"])) - 1
		var hour := 6.0 if last else (8.5 if int(m["file"]) == 0 else 3.5)
		return vehicle.global_transform.basis * _hour_dir(hour)
	return slot_facing(int(m["slot"]))


func _turn(s: Soldier, look: Vector3, delta: float) -> void:
	var flat := GroundMath.flat(look)
	if flat.length() < 0.01 or s.locomotion.is_moving:
		return
	s.rotation.y = rotate_toward(s.rotation.y, GroundMath.yaw_toward(flat), TURN_RATE * delta)


## Pequeño reacomodo dentro de su puesto (sin salir del radio ni acercarse a otro).
func _fidget(m: Dictionary) -> void:
	var rng: RandomNumberGenerator = m["rng"]
	var s: Soldier = m["soldier"]
	var home: Vector3 = slot_point(int(m["slot"])) if not bool(m.get("escort_posted", false)) else Vector3(m["goal"])
	for attempt in 4:
		var step := Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI)) * rng.randf_range(FIDGET_STEP.x, FIDGET_STEP.y)
		var target := s.global_position + step
		if GroundMath.flat(target - home).length() > FIDGET_RADIUS or not _free_of_others(target, s):
			continue
		m["fidgeting"] = true
		_send(m, target, Locomotion.TACTICAL_SPEED * 0.6)
		return


func _free_of_others(point: Vector3, me: Soldier) -> bool:
	for o in members:
		var other: Soldier = o["soldier"]
		if other != me and is_instance_valid(other) and GroundMath.flat(other.global_position - point).length() < MIN_SEPARATION:
			return false
	return true


# --- Escolta -------------------------------------------------------------------------------

## Rastro de la popa cada TRAIL_STEP m (el más nuevo al final).
func _step_trail() -> void:
	var stern := vehicle.global_transform * _stern_local()
	if _trail.is_empty() or GroundMath.flat(stern - _trail[_trail.size() - 1]).length() >= TRAIL_STEP:
		_trail.append(stern)
		if _trail.size() > TRAIL_LENGTH:
			_trail.remove_at(0)


func _file_size(file: int) -> int:
	var n := 0
	for m in members:
		if int(m["file"]) == file:
			n += 1
	return n


## Punto del rastro a `back` m detrás de la popa, corrido `side` m a la derecha de la marcha de ese tramo.
func _trail_point(back: float, side: float) -> Vector3:
	var walked := 0.0
	var prev := vehicle.global_transform * _stern_local()
	for i in range(_trail.size() - 1, -1, -1):
		var p := _trail[i]
		var seg := GroundMath.flat(prev - p).length()
		if seg > 0.001:
			var forward := GroundMath.flat(prev - p).normalized()
			if walked + seg >= back:
				var at := prev.lerp(p, (back - walked) / seg)
				return at + forward.cross(Vector3.UP) * side
			walked += seg
		prev = p
	# Rastro corto: recto hacia atrás desde el último punto.
	var behind := vehicle.global_transform.basis.z.normalized()
	var right := vehicle.global_transform.basis.x.normalized()
	return prev + behind * (back - walked) + right * side


func _step_escort(moving: bool) -> void:
	# Ranking dentro de cada fila por orden de salida.
	var ranks := [0, 0]
	for m in members:
		var f := int(m["file"])
		m["rank"] = ranks[f]
		ranks[f] += 1
	var reversing := vehicle.forward_speed() < -REVERSE_SPEED
	var inv := vehicle.global_transform.affine_inverse()
	var half_width := 0.0
	for box in vehicle.rig.hull_boxes:
		half_width = maxf(half_width, maxf(absf(box.position.x), absf(box.end.x)))
	var hug_side := 0.0
	if _clock - _last_gun_fire < FIRE_HUG_SECONDS and vehicle.gun != null:
		var gx := (inv.basis * -vehicle.gun_frame().basis.z).x
		hug_side = signf(gx) if absf(gx) > 0.2 else 0.0
	for m in members:
		var s: Soldier = m["soldier"]
		if not s.is_capable():
			continue
		var rng: RandomNumberGenerator = m["rng"]
		if not m.has("first_gap"):
			m["first_gap"] = rng.randf_range(FILE_FIRST.x, FILE_FIRST.y)
		var file := int(m["file"])
		var back: float = float(m["first_gap"]) + float(m["rank"]) * FILE_SPACING + (FILE_STAGGER if file == 1 else 0.0)
		var side := -FILE_X if file == 0 else FILE_X
		# El vehículo acaba de disparar: la fila del lado del blanco se pega 1 m al eje.
		if hug_side != 0.0 and signf(side) == hug_side:
			side -= hug_side * FIRE_HUG
		var goal := _trail_point(back, side)
		if reversing:
			# Fuera del pasillo de atrás.
			var local := inv * s.global_position
			if absf(local.x) < half_width + CORRIDOR_MARGIN and local.z > 0.0 and local.z < _stern_local().z + CORRIDOR_LENGTH:
				var out_x := (half_width + CORRIDOR_MARGIN + 1.0) * (signf(local.x) if absf(local.x) > 0.05 else (-1.0 if file == 0 else 1.0))
				goal = vehicle.global_transform * Vector3(out_x, 0.0, local.z)
				m["escort_posted"] = false
				if GroundMath.flat(Vector3(m["goal"]) - goal).length() > ESCORT_REPATH or int(m["state"]) != State.MOVING:
					_send(m, goal, Locomotion.MOVE_SPEED)
			continue
		if not moving:
			# Frenó: se quedan donde están (de rodilla al rato, en sectores alternos).
			if _stopped_time >= ESCORT_KNEEL_AFTER and not bool(m.get("escort_posted", false)):
				if under_fire():
					# Frenó bajo fuego: a la sombra del casco en vez de quedarse en la fila.
					_reorder(m, _home(m), UNDER_FIRE_SPEED)
					continue
				m["escort_posted"] = true
				if int(m["state"]) == State.MOVING:
					s.stop()
				m["state"] = State.MOVING
			continue
		m["escort_posted"] = false
		var old: Vector3 = m["goal"]
		if int(m["state"]) == State.WAIT:
			m["goal"] = goal
			continue
		if int(m["state"]) == State.POSTED:
			# Arrancan con su retardo propio, no todos juntos.
			if not start_times.has("escort:" + s.entity_id):
				start_times["escort:" + s.entity_id] = _clock + float(m["rng"].randf_range(REACTION.x, REACTION.y))
			_reorder(m, goal, Locomotion.TACTICAL_SPEED * 1.2)
		elif old == Vector3.INF or GroundMath.flat(old - goal).length() > ESCORT_REPATH:
			# Cerca de la popa (el vehículo frenó): no se le arriman; siguen a su punto del rastro, que queda atrás.
			_send(m, goal, Locomotion.TACTICAL_SPEED * 1.2)


# --- Cono del arma -------------------------------------------------------------------------

func _step_cone() -> void:
	if vehicle.gun == null:
		return
	var frame := vehicle.gun_frame()
	var axis := GroundMath.flat(-frame.basis.z)
	if axis.length() < 0.01:
		return
	axis = axis.normalized()
	var muzzle := vehicle.muzzle_position()
	var cos_half := cos(deg_to_rad(CONE_HALF_DEG))
	for m in members:
		var s: Soldier = m["soldier"]
		if not s.is_capable() or int(m["state"]) == State.BOARDING:
			continue
		var to := GroundMath.flat(s.global_position - muzzle)
		var d := to.length()
		# La onda de la boca: a menos de MUZZLE_CLEAR m (en 3D, a la altura del cuerpo) y por delante de la boca; al
		# costado del casco, detrás y abajo del cañón, no molesta.
		var blast := s.get_center().distance_to(muzzle) < MUZZLE_CLEAR and to.dot(axis) > 0.0
		var inside := blast or (d < CONE_RANGE and d > 0.01 and to.normalized().dot(axis) > cos_half)
		if not inside:
			# Ya libre el cono: el que se apartó vuelve a su puesto del abanico (si ese puesto no está en el cono).
			if bool(m.get("displaced", false)) and int(m["state"]) == State.POSTED and not bool(m.get("escort_posted", false)):
				var home := _home(m)
				var h := GroundMath.flat(home - muzzle)
				if (h.length() >= MUZZLE_CLEAR or h.dot(axis) <= 0.0) and h.normalized().dot(axis) <= cos_half:
					m["displaced"] = false
					_reorder(m, home, Locomotion.TACTICAL_SPEED)
			continue
		if _clock < float(m.get("cone_until", -1.0)):
			continue
		if int(m["state"]) == State.MOVING and Vector3(m["goal"]) != Vector3.INF:
			var g := GroundMath.flat(Vector3(m["goal"]) - muzzle)
			if (g.length() >= MUZZLE_CLEAR or g.dot(axis) <= 0.0) and g.normalized().dot(axis) <= cos_half:
				continue
		# Al costado del cono, hacia el lado donde ya está.
		var right := Vector3(-axis.z, 0.0, axis.x)
		var sign := 1.0 if to.dot(right) >= 0.0 else -1.0
		var need := maxf(CONE_STEP, d * tan(deg_to_rad(CONE_HALF_DEG)) + 1.5)
		var goal := s.global_position + right * sign * need
		if blast:
			goal += GroundMath.flat(s.global_position - muzzle).normalized() * MUZZLE_CLEAR
		m["displaced"] = true
		m["cone_until"] = _clock + 1.0
		_send(m, goal, Locomotion.MOVE_SPEED)


# --- Embarco y evacuación ------------------------------------------------------------------

func _step_boarding() -> void:
	if vehicle.ramp != null and not vehicle.ramp.is_open():
		return
	if _clock < _board_next:
		return
	var next: Dictionary = {}
	var best := 1 << 20
	for m in members:
		if int(m["state"]) == State.BOARDING or not m.has("board_order"):
			continue
		var s: Soldier = m["soldier"]
		if s.is_capable() and int(m["board_order"]) < best:
			best = int(m["board_order"])
			next = m
	if next.is_empty():
		return
	var rng: RandomNumberGenerator = next["rng"]
	next["state"] = State.BOARDING
	var s: Soldier = next["soldier"]
	start_times["board:" + s.entity_id] = _clock
	var stops := route_to_ramp(s.global_position)
	s.move_to(stops.pop_back(), 0.5, Locomotion.TACTICAL_SPEED * float(next["speed"]))
	s.locomotion.add_waypoints(stops)
	_board_next = _clock + (UNDER_FIRE_BOARD if under_fire() else rng.randf_range(BOARD_INTERVAL.x, BOARD_INTERVAL.y))


func _mount(m: Dictionary) -> void:
	var s: Soldier = m["soldier"]
	var crew := vehicle.crew
	var role: String = m["role"]
	if crew.occupants.has(role) or not crew.roles().has(role):
		role = ""
		for r in crew.roles():
			if r.begins_with("passenger_") and not crew.occupants.has(r):
				role = r
				break
	if role.is_empty():
		last_outcome = "no hay asiento libre"
		m["state"] = State.POSTED
		return
	s.stop()
	s.posture.request(Posture.Stance.STANDING)
	_release_cover(m)
	members.erase(m)
	s.vehicle_group = null
	crew.mount(s, role)
	boarding_left = maxi(0, boarding_left - 1)
	if boarding_left == 0:
		mode = Mode.HOLD
		last_outcome = "subieron todos"
		_close_ramp_at = _clock + 1.0


## Punto de evacuación: 35–45 m del vehículo, hacia afuera desde su puesto (abanico hacia atrás y los costados).
func _evac_point(m: Dictionary) -> Vector3:
	var rng: RandomNumberGenerator = m["rng"]
	var s: Soldier = m["soldier"]
	var away := GroundMath.flat(s.global_position - vehicle.global_position)
	# Los que salen por la rampa: cada uno por la dirección de su puesto del abanico (no todos por el mismo lado).
	if String(m["role"]).begins_with("passenger_"):
		away = GroundMath.flat(slot_point(int(m["slot"])) - vehicle.global_position)
	if away.length() < 0.5:
		away = vehicle.global_transform.basis.z
	away = away.normalized()
	# Con amenaza conocida: lejos del enemigo (sin dejar de abrirse cada uno hacia su lado).
	if under_fire():
		var from_enemy := GroundMath.flat(vehicle.global_position - threat_point)
		if from_enemy.length() > 0.1:
			away = (away + from_enemy.normalized() * 1.5).normalized()
	away = away.rotated(Vector3.UP, deg_to_rad(rng.randf_range(-12.0, 12.0)))
	return vehicle.global_position + away * rng.randf_range(EVAC_DISTANCE.x, EVAC_DISTANCE.y)


func _prune() -> void:
	var i := 0
	while i < members.size():
		var s: Soldier = members[i]["soldier"]
		if not is_instance_valid(s) or s.is_dead():
			if is_instance_valid(s):
				s.vehicle_group = null
			_release_cover(members[i])
			members.remove_at(i)
			continue
		i += 1


func _index_of(soldier: Soldier) -> int:
	for i in members.size():
		if members[i]["soldier"] == soldier:
			return i
	return -1


## Texto corto para el panel.
func status_text() -> String:
	if members.is_empty():
		return ""
	var what := ""
	match mode:
		Mode.BOARDING:
			what = "subiendo (%d por subir)" % boarding_left
		Mode.EVAC:
			what = "evacuados, lejos del vehículo"
		_:
			if under_fire():
				what = "bajo fuego, a cubierto detrás del casco"
			else:
				what = "escoltando detrás en dos filas" if escort_enabled and _was_moving else "vigilando alrededor"
	return "afuera: %d · %s" % [members.size(), what]


# --- Bajo fuego ----------------------------------------------------------------------------

## A dónde vuelve cada uno: bajo fuego, a la sombra del casco; si no, a su puesto del abanico.
func _home(m: Dictionary) -> Vector3:
	if under_fire() and mode != Mode.EVAC:
		var spot := _held_cover(m)
		if spot != null:
			return spot.position
		return _lee_point(m)
	return slot_point(int(m["slot"]))


## Puesto a la sombra del casco: filas paralelas al casco del lado contrario a la amenaza, la primera a LEE_GAP m
## del casco y LEE_ROW m entre filas, LEE_SPACING m entre soldados. Se llenan primero la fila de más cerca y, en cada
## fila, los lugares más lejos de la rampa: el que sale después nunca pasa entre los que ya están (llegan desde la
## rampa por fuera de su fila).
func _lee_point(m: Dictionary) -> Vector3:
	var xf := vehicle.global_transform
	var inv := xf.affine_inverse()
	var hull := AABB()
	var first := true
	for box in vehicle.rig.hull_boxes:
		hull = box if first else hull.merge(box)
		first = false
	var center := hull.get_center()
	center.y = 0.0
	var hw := hull.size.x * 0.5
	var hl := hull.size.z * 0.5
	var td := GroundMath.flat(inv.basis * (threat_point - vehicle.global_position))
	td = td.normalized() if td.length() > 0.1 else Vector3.FORWARD
	var lee := -td
	var across := Vector3(-td.z, 0.0, td.x)
	var depth := absf(td.x) * hw + absf(td.z) * hl
	var width := absf(across.x) * hw + absf(across.z) * hl
	var per_row := maxi(1, floori((width * 2.0 - 1.0) / LEE_SPACING) + 1)
	var index := members.find(m)
	var rows := members.size() / (per_row if not has_side_doors() else maxi(1, per_row - 1)) + 1
	var foot := _exits_now()[0].origin
	var spots: Array[Vector3] = []
	for row in rows:
		var row_spots: Array[Vector3] = []
		for col in per_row:
			var shift := (float(col) - float(per_row - 1) * 0.5) * LEE_SPACING
			var spot := center + lee * (depth + LEE_GAP + float(row) * LEE_ROW) + across * shift
			# JUG-291: la franja de adelante de una puerta lateral queda libre (si no, los de adentro no salen).
			if not has_side_doors() or not _blocks_door(spot):
				row_spots.append(spot)
		row_spots.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return GroundMath.flat(a - foot).length() > GroundMath.flat(b - foot).length())
		spots.append_array(row_spots)
	return xf * spots[clampi(index, 0, spots.size() - 1)]


## `spot` (sistema del vehículo) tapa la salida de una puerta en uso.
func _blocks_door(spot: Vector3) -> bool:
	for frame in _exits_now():
		var local := frame.affine_inverse() * spot
		if absf(local.x) < DOOR_CLEAR and local.z > -DOOR_CLEAR:
			return true
	return false


## Fuentes de amenaza que no son de los soldados: tiros directos al vehículo y sus propios disparos (para la escolta).
func _connect_sources() -> void:
	if _sources_connected or vehicle.damage_model == null:
		return
	_sources_connected = true
	vehicle.damage_model.hit_resolved.connect(_on_vehicle_hit)
	if vehicle.gun != null:
		vehicle.gun.fired.connect(func(_muzzle: Transform3D, _direction: Vector3) -> void: _last_gun_fire = _clock)


func _on_vehicle_hit(result: Dictionary) -> void:
	var from: Variant = result.get("from")
	if from is Vector3:
		report_threat(from)


## Lo que ven y oyen los de afuera (contacto reciente en su memoria de amenazas, o disparos que oyeron).
func _poll_threats(delta: float) -> void:
	_threat_poll -= delta
	if _threat_poll > 0.0 or members.is_empty():
		return
	_threat_poll = THREAT_POLL
	for m in members:
		var s: Soldier = m["soldier"]
		if not s.is_capable():
			continue
		var tick := s.sim_tick()
		var seen := s.memory.last_contact_tick
		if tick >= 0 and seen >= 0 and tick - seen <= int(THREAT_FRESH * SimulationClock.TICKS_PER_SECOND):
			report_threat(s.memory.last_contact_position)
		elif s.is_alerted() and GroundMath.flat(s.alert_direction).length() > 0.1:
			report_threat(s.global_position + GroundMath.flat(s.alert_direction).normalized() * HEARD_RANGE)


## Empezó o terminó el fuego, o la amenaza cambió de lado: los que están quietos van a su nuevo lugar.
func _step_threat_change(moving: bool) -> void:
	var hot := under_fire()
	var dir := Vector3.ZERO
	if hot:
		dir = GroundMath.flat(threat_point - vehicle.global_position)
		dir = dir.normalized() if dir.length() > 0.1 else Vector3.FORWARD
	var shifted := hot and _was_under_fire and _lee_dir.length() > 0.1 \
		and _lee_dir.angle_to(dir) > deg_to_rad(THREAT_SHIFT_DEG)
	if hot == _was_under_fire and not shifted:
		return
	_was_under_fire = hot
	_lee_dir = dir
	# Pasó el fuego o cambió de lado: las cubiertas elegidas ya no sirven.
	for m in members:
		_release_cover(m)
	if mode != Mode.HOLD or moving or _was_moving:
		return
	for m in members:
		var s: Soldier = m["soldier"]
		if not s.is_capable():
			continue
		m["escort_posted"] = false
		m["displaced"] = false
		_reorder(m, _home(m), UNDER_FIRE_SPEED if hot else Locomotion.TACTICAL_SPEED)


# --- Cubierta (con CoverService, en la partida) ------------------------------------------

func _held_cover(m: Dictionary) -> CoverCandidate:
	var id: String = m.get("cover_id", "")
	if cover == null or id.is_empty():
		return null
	return cover.get_candidate(id)


func _release_cover(m: Dictionary) -> void:
	var id: String = m.get("cover_id", "")
	m["cover_id"] = ""
	m["cover_at"] = -1.0
	m["cover_tried"] = false
	if cover != null and not id.is_empty():
		var s: Soldier = m["soldier"]
		if is_instance_valid(s):
			cover.release(id, s.entity_id)


## Quieto a la sombra del casco bajo fuego: al rato busca una cubierta cerca; ya en ella, la renueva.
func _step_cover(m: Dictionary) -> void:
	if cover == null:
		return
	var s: Soldier = m["soldier"]
	var held := _held_cover(m)
	if held != null:
		if _clock >= float(m.get("cover_renew", 0.0)):
			m["cover_renew"] = _clock + COVER_RENEW
			cover.renew(held.candidate_id, s.entity_id)
		return
	if float(m.get("cover_at", -1.0)) < 0.0:
		var rng: RandomNumberGenerator = m["rng"]
		m["cover_at"] = float(m.get("posted_at", _clock)) + rng.randf_range(COVER_AFTER.x, COVER_AFTER.y)
		return
	if _clock < float(m["cover_at"]) or bool(m.get("cover_tried", false)):
		return
	m["cover_tried"] = true
	var best: CoverCandidate = null
	var best_d := INF
	for c in cover.candidates_near(s.global_position, COVER_RADIUS):
		if not cover.is_available(c, s.entity_id):
			continue
		var to_threat := GroundMath.flat(threat_point - c.position).normalized()
		if GroundMath.flat(-c.normal).normalized().dot(to_threat) < COVER_FACING or _in_cone(c.position):
			continue
		var d := GroundMath.flat(c.position - s.global_position).length()
		if d < best_d:
			best_d = d
			best = c
	if best == null or not cover.reserve(best.candidate_id, s.entity_id):
		return
	m["cover_id"] = best.candidate_id
	m["cover_renew"] = _clock + COVER_RENEW
	_send(m, best.position, Locomotion.MOVE_SPEED)


## `point` cae en el cono del arma del vehículo (±CONE_HALF_DEG) o en la onda de la boca.
func _in_cone(point: Vector3) -> bool:
	if vehicle.gun == null:
		return false
	var axis := GroundMath.flat(-vehicle.gun_frame().basis.z)
	if axis.length() < 0.01:
		return false
	axis = axis.normalized()
	var to := GroundMath.flat(point - vehicle.muzzle_position())
	if to.length() < MUZZLE_CLEAR and to.dot(axis) > 0.0:
		return true
	return to.length() > 0.01 and to.length() < CONE_RANGE and to.normalized().dot(axis) > cos(deg_to_rad(CONE_HALF_DEG))

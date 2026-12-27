class_name VehicleDriver
extends Node

## JUG-215: conductor automático de un TrackedVehicle. Recibe órdenes explícitas (`move_to`,
## `add_waypoint`, `stop`) y en cada paso de física calcula acelerador, giro y freno de servicio:
## - persecución pura (pure pursuit) sobre la ruta, con distancia de mira que crece con la velocidad;
##   el giro pedido es la curvatura que lleva al punto de mira;
## - velocidad: tope del vehículo, la de la curva (v ≤ √(a_lat·r)), la de la esquina del próximo punto
##   y la de frenar suave hasta el destino final (sin pasarse);
## - gira en el lugar solo si el punto queda muy de costado o atrás estando casi detenido; andando,
##   baja la velocidad y dobla en curva sin parar;
## - reversa corta si al dar la orden el destino está cerca (≤ REVERSE_MAX_DISTANCE) y detrás
##   (> REVERSE_MIN_ANGLE), como haría un conductor.
## JUG-217:
## - con `navigation` (VehicleNavigation) la ruta (`route`) la calcula la navegación de vehículos y
##   rodea casas, muros, árboles y lomas empinadas; `waypoints` siguen siendo los puntos que pidió el
##   jugador (`waypoint_reached` avisa solo esos). Sin navegación, la ruta son los puntos (línea recta,
##   como en JUG-215). Las esquinas de la navegación se toman con un radio más corto (NAV_CORNER_CUT);
## - si la geometría cambia cerca de la ruta (la navegación sube su revisión), la recalcula;
## - atascado (sin moverse ni girar STUCK_SECONDS), reintenta MAX_RETRIES vez: retrocede un poco, marca
##   el lugar como bloqueado por un rato, vuelve a evaluar la zona y recalcula; si vuelve a trabarse (o
##   se pasa del tiempo de la orden) la abandona, se detiene y avisa con `stuck`;
## - cede el paso: con otro vehículo de la misma navegación delante en su carril frena para no
##   acercarse a menos de PEER_GAP; si espera más de PEER_REPLAN_SECONDS detenido, recalcula rodeándolo.
## Solo manda mientras tiene una orden: sin orden no toca el vehículo (las pruebas y el laboratorio
## pueden seguir usando set_drive directamente). Corre antes que el vehículo en cada paso.

signal waypoint_reached(point: Vector3, remaining: int)
signal arrived(point: Vector3)
signal stopped
signal stuck(point: Vector3, reason: String)

enum Status { IDLE, MOVING, STOPPING, ARRIVED, STOPPED, STUCK }

const STATUS_NAMES: PackedStringArray = ["sin orden", "yendo", "deteniéndose", "llegó", "detenido", "atascado"]
## Llegó al destino final: a menos de esto (m); ahí frena con STOP_BRAKE y avisa al quedar quieto.
const ARRIVE_RADIUS: float = 1.5
## Un punto intermedio se da por pasado a menos de esto (m) o, si es mayor, de donde hay que empezar
## a doblar: radio de giro a la velocidad actual × tan(ángulo / 2) más YAW_LAG s de marcha (lo que
## tarda el casco en tomar el giro), sin pasar de WAYPOINT_MAX_RADIUS.
const WAYPOINT_RADIUS: float = 4.0
const WAYPOINT_MAX_RADIUS: float = 16.0
const YAW_LAG: float = 0.9
## Distancia de mira: mínima, segundos de marcha y máxima (m, s, m).
const LOOKAHEAD_MIN: float = 4.0
const LOOKAHEAD_TIME: float = 1.1
const LOOKAHEAD_MAX: float = 14.0
## Fracción de la aceleración lateral máxima del vehículo que usa el conductor (margen).
const LATERAL_MARGIN: float = 0.8
## Desaceleración con la que planea frenar (m/s²) y freno de servicio máximo que usa (0…1).
const PLAN_DECELERATION: float = 1.3
const MAX_SERVICE_BRAKE: float = 0.5
## Freno de servicio al detenerse por orden (Espacio).
const STOP_BRAKE: float = 0.7
## Velocidad mínima de aproximación (m/s) mientras falta más que ARRIVE_RADIUS.
const CREEP_SPEED: float = 0.9
## JUG-217: destino final a menos de NEAR_MISS_DISTANCE m y a más de NEAR_MISS_DEG del rumbo: frena y gira
## en el lugar (si no, el radio de giro lo deja dando vueltas alrededor).
const NEAR_MISS_DISTANCE: float = 12.0
const NEAR_MISS_DEG: float = 60.0
## Para la planificación de la frenada, el destino se pone esto antes (m): para sin pasarse.
const STOP_OFFSET: float = 0.8
## Giro en el lugar: empieza con el punto a más de PIVOT_ENTER_DEG y menos de PIVOT_MAX_SPEED (m/s);
## termina con el punto a menos de PIVOT_EXIT_DEG.
const PIVOT_ENTER_DEG: float = 75.0
const PIVOT_EXIT_DEG: float = 20.0
const PIVOT_MAX_SPEED: float = 1.5
## Gira en el lugar con el giro a fondo hasta que el punto queda a menos de esto (grados); después,
## proporcional sin bajar de PIVOT_MIN_STEER (con menos, la resistencia lateral de las orugas lo frena).
const PIVOT_FULL_DEG: float = 35.0
const PIVOT_MIN_STEER: float = 0.9
## Reversa: destino a no más de esto (m) y a más de este ángulo del frente (grados), casi detenido.
const REVERSE_MAX_DISTANCE: float = 25.0
const REVERSE_MIN_ANGLE_DEG: float = 120.0
const REVERSE_MAX_START_SPEED: float = 2.0
## Esquina en un punto del jugador: distancia que se corta antes del punto (m) para estimar el radio.
const CORNER_CUT: float = 8.0
## JUG-217: en una esquina de la navegación (junto a un obstáculo) se corta menos: más lento y cerrado,
## y el punto se da por pasado recién a NAV_PASS_RADIUS m (antes, la persecución pura ya mira el tramo
## siguiente con su distancia de mira): no se adelanta a doblar y no corta la esquina contra el obstáculo.
const NAV_CORNER_CUT: float = 3.0
const NAV_PASS_RADIUS: float = 2.5
## En una esquina cerrada de la navegación (donde gira casi en el lugar) llega más cerca: la navegación
## dejó libre para girar el círculo alrededor de la esquina, no el de antes.
const NAV_SHARP_PASS_RADIUS: float = 1.2
const NAV_SHARP_CORNER_SPEED: float = 1.2
## Un punto también queda pasado si el vehículo ya cruzó la bisectriz de la esquina estando a menos de
## esto (m): si se abrió o la cortó, no vuelve atrás a buscarlo.
const PASSED_MAX_DISTANCE: float = 12.0
## Hasta dónde mira las esquinas que vienen para frenar a tiempo (m de ruta).
const CORNER_LOOKAHEAD: float = 60.0
## Atasco: sin moverse STUCK_PROGRESS m ni girar STUCK_YAW_DEG en STUCK_SECONDS s.
const STUCK_SECONDS: float = 4.0
const STUCK_PROGRESS: float = 1.0
const STUCK_YAW_DEG: float = 10.0
## Tiempo máximo de una orden: largo del recorrido a esta velocidad (m/s) más un margen (s).
const TIMEOUT_SPEED: float = 1.5
const TIMEOUT_MARGIN: float = 20.0
## JUG-217: reintentos al trabarse; al reintentar retrocede RECOVER_DISTANCE m (o RECOVER_SECONDS s)
## con RECOVER_THROTTLE y marca el lugar del choque (a TEMP_BLOCK_AHEAD m del centro, hacia donde iba)
## como bloqueado TEMP_BLOCK_SECONDS s con radio TEMP_BLOCK_RADIUS.
const MAX_RETRIES: int = 1
const RECOVER_DISTANCE: float = 4.0
const RECOVER_SECONDS: float = 4.0
const RECOVER_THROTTLE: float = 0.5
const TEMP_BLOCK_AHEAD: float = 5.0
const TEMP_BLOCK_RADIUS: float = 4.5
const TEMP_BLOCK_SECONDS: float = 60.0
## Zona que se vuelve a evaluar delante al reintentar (m, medio lado).
const RECHECK_HALF_SIZE: float = 8.0
## JUG-217: ceder el paso. Mira PEER_LOOK m adelante en un carril de ±PEER_LANE m; no se acerca a
## menos de PEER_GAP m (centro a centro). Detenido por otro más de PEER_REPLAN_SECONDS, recalcula
## rodeándolo (radio PEER_AVOID_RADIUS para el centro) y no vuelve a hacerlo antes de PEER_REPLAN_COOLDOWN.
const PEER_LOOK: float = 24.0
const PEER_LANE: float = 4.5
const PEER_GAP: float = 10.0
const PEER_REPLAN_SECONDS: float = 2.5
const PEER_REPLAN_COOLDOWN: float = 5.0
const PEER_AVOID_RADIUS: float = 6.5
const PEER_AVOID_RANGE: float = 40.0

## JUG-291 (D553): vehículo de ruedas (`min_turn_radius` > 0): no gira en el lugar. Si el punto queda adentro del círculo
## que no puede hacer, o muy de costado sin lugar para dar la vuelta andando, maniobra: tramos de hasta WHEEL_LEG m
## adelante y atrás con el volante a fondo (al ir para atrás lo cambia de lado), hasta apuntar a menos de WHEEL_EXIT_DEG.
const WHEEL_LEG: float = 9.0
const WHEEL_LEG_THROTTLE: float = 0.22
const WHEEL_LEG_REVERSE: float = 0.7
const WHEEL_EXIT_DEG: float = 12.0
## Tramo que tiene que estar libre adelante (o atrás) para seguir, y cuánto espera trabado antes de cambiar (s).
const WHEEL_LOOK: float = 5.5
const WHEEL_BLOCKED_SECONDS: float = 1.2
const WHEEL_MAX_SECONDS: float = 60.0
## Margen sobre el radio mínimo con que maneja; velocidad en una curva cerrada; a esto de un destino que no puede
## alcanzar sin maniobrar, da por llegado.
const WHEEL_RADIUS_MARGIN: float = 1.1
const WHEEL_TIGHT_SPEED: float = 4.0
const WHEEL_ARRIVE: float = 3.5

var vehicle: TrackedVehicle
var status: Status = Status.IDLE
## Navegación de vehículos (null: línea recta entre puntos).
var navigation: VehicleNavigation
## Puntos que pidió el jugador y faltan (mundo); el primero es el actual.
var waypoints: PackedVector3Array = PackedVector3Array()
## Ruta que sigue (puntos de la navegación y del jugador); el primero es el actual.
var route: PackedVector3Array = PackedVector3Array()
var reversing: bool = false
var pivoting: bool = false
## Retrocediendo para reintentar tras trabarse.
var recovering: bool = false
## Cediendo el paso a otro vehículo.
var yielding: bool = false
## Por qué abandonó la última orden ("" si no la abandonó).
var failure_reason: String = ""
## Lo último que mandó (pruebas y HUD): acelerador, giro, freno de servicio y velocidad pedida (m/s).
var last_throttle: float = 0.0
var last_steer: float = 0.0
var last_brake: float = 0.0
var last_target_speed: float = 0.0
## Medidas de la orden actual: reintentos y rutas calculadas.
var retries: int = 0
var replans: int = 0

## 1 si el punto de la ruta del mismo índice es un punto del jugador.
var _route_goal := PackedByteArray()
## Donde empieza el tramo actual (el punto anterior o donde estaba el vehículo al recibir la orden).
var _segment_start := Vector3.ZERO
var _watch_time: float = 0.0
var _watch_position := Vector3.ZERO
var _watch_yaw: float = 0.0
var _order_time: float = 0.0
var _order_timeout: float = INF
## Frenando en el destino final: avisa `arrived` con este punto al quedar quieto.
var _arriving: bool = false
var _arrive_point := Vector3.ZERO
var _plan_pending: bool = false
var _plan_revision: int = -1
var _plan_avoid: Array[Vector4] = []
var _recover_time: float = 0.0
var _recover_start := Vector3.ZERO
var _recover_sign: float = -1.0
var _blocked_point := Vector3.ZERO
var _yield_time: float = 0.0
var _peer_replan_at: float = -INF
## Acaba de pasar una esquina cerrada de la navegación y todavía no apunta al tramo nuevo.
var _sharp_exit: bool = false
## Maniobra de ruedas: sentido del tramo (+1 adelante), dónde empezó, tiempo trabado, giro elegido y tramos hechos.
var _leg_sign: float = 1.0
var _leg_start := Vector3.ZERO
var _leg_blocked: float = 0.0
var _leg_turn: float = 1.0
var _leg_time: float = 0.0
var legs: int = 0


## Conductor listo, agregado como hijo del vehículo.
static func attach(target: TrackedVehicle, nav: VehicleNavigation = null) -> VehicleDriver:
	var driver := VehicleDriver.new()
	driver.name = "Driver"
	driver.vehicle = target
	driver.navigation = nav
	target.add_child(driver)
	return driver


func _ready() -> void:
	# Antes que el vehículo (prioridad 0): lo que manda se usa en el mismo paso.
	process_physics_priority = -1


# --- Órdenes --------------------------------------------------------------------------------

## Va a `point` (reemplaza la orden en curso).
func move_to(point: Vector3) -> void:
	waypoints = PackedVector3Array([point])
	_start_order()


## Agrega `point` al final de la ruta; sin orden en curso, empieza a ir.
func add_waypoint(point: Vector3) -> void:
	waypoints.append(point)
	if status != Status.MOVING:
		_start_order()
	elif navigation != null:
		_plan_pending = true
	else:
		route.append(point)
		_route_goal.append(1)
		_order_timeout += _path_length_from(route.size() - 2) / TIMEOUT_SPEED


## Frena y se queda quieto; borra la ruta.
func stop() -> void:
	_clear_route()
	pivoting = false
	_arriving = false
	recovering = false
	yielding = false
	if vehicle == null:
		status = Status.STOPPED
		return
	status = Status.STOPPING
	vehicle.set_drive(0.0, 0.0)
	vehicle.set_brake_amount(STOP_BRAKE)


## JUG-299: alguien toma los mandos a mano: olvida la orden y suelta el vehículo como esté andando.
func hand_over() -> void:
	_clear_route()
	_arriving = false
	recovering = false
	_release(Status.STOPPED)


func is_moving() -> bool:
	return status == Status.MOVING or status == Status.STOPPING


func status_name() -> String:
	return STATUS_NAMES[status]


## Calculando la ruta (todavía no la tiene).
func is_planning() -> bool:
	return status == Status.MOVING and _plan_pending


## Metros que faltan siguiendo la ruta (0 sin orden).
func remaining_distance() -> float:
	if route.is_empty() or vehicle == null:
		return 0.0
	return GroundMath.flat(route[0] - vehicle.global_position).length() + _path_length_from(0)


## Si `index` de `route` es un punto del jugador (las cruces de la ruta dibujada).
func is_goal(index: int) -> bool:
	return index >= 0 and index < _route_goal.size() and _route_goal[index] == 1


# --- Paso ------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if vehicle == null or delta <= 0.0:
		return
	match status:
		Status.MOVING:
			# JUG-256: con una oruga cortada no puede avanzar (solo gira sobre ella): abandona la orden.
			if vehicle.is_track_broken(0) or vehicle.is_track_broken(1):
				_abandon(waypoints[0] if not waypoints.is_empty() else vehicle.global_position, "oruga cortada: solo gira, no puede avanzar")
				return
			_drive(delta)
		Status.STOPPING:
			if absf(vehicle.forward_speed()) < 0.15:
				if _arriving:
					_arriving = false
					_release(Status.ARRIVED)
					arrived.emit(_arrive_point)
				else:
					_release(Status.STOPPED)
					stopped.emit()


func _start_order() -> void:
	if vehicle == null or waypoints.is_empty():
		return
	status = Status.MOVING
	failure_reason = ""
	pivoting = false
	recovering = false
	yielding = false
	_arriving = false
	retries = 0
	replans = 0
	_yield_time = 0.0
	_plan_avoid = []
	_sharp_exit = false
	_segment_start = vehicle.global_position
	_order_time = 0.0
	route = waypoints.duplicate()
	_route_goal = PackedByteArray()
	_route_goal.resize(route.size())
	_route_goal.fill(1)
	_order_timeout = (GroundMath.flat(route[0] - vehicle.global_position).length() + _path_length_from(0)) / TIMEOUT_SPEED \
		+ TIMEOUT_MARGIN
	_reset_watch()
	_plan_pending = navigation != null
	if not _plan_pending:
		_choose_direction()


## Calcula la ruta por la navegación desde donde está hasta cada punto del jugador. Devuelve false si
## todavía no pudo (otro conductor planificó en este paso) o si abandonó la orden (sin camino).
func _plan() -> bool:
	if not navigation.claim_plan():
		return false
	var new_route := PackedVector3Array()
	var flags := PackedByteArray()
	var from := vehicle.global_position
	for i in waypoints.size():
		var path := navigation.find_path(from, waypoints[i], _plan_avoid)
		if path.is_empty():
			_abandon(waypoints[i], "sin camino: %s" % navigation.last_failure)
			return false
		waypoints[i] = path[path.size() - 1]
		for k in path.size():
			new_route.append(path[k])
			flags.append(1 if k == path.size() - 1 else 0)
		from = path[path.size() - 1]
	route = new_route
	_route_goal = flags
	_segment_start = vehicle.global_position
	_plan_pending = false
	_plan_revision = navigation.revision
	_plan_avoid = []
	_sharp_exit = false
	replans += 1
	_order_timeout = maxf(_order_timeout, _order_time + remaining_distance() / TIMEOUT_SPEED + TIMEOUT_MARGIN)
	_choose_direction()
	_reset_watch()
	return true


func _drive(delta: float) -> void:
	if _plan_pending:
		# Quieto mientras calcula (normalmente un solo paso).
		_order_time += delta
		_command(0.0, 0.0, 0.3 if absf(vehicle.forward_speed()) > 0.5 else 0.0, 0.0)
		if not _plan():
			return
	elif navigation != null and navigation.revision != _plan_revision:
		if _route_touches(navigation.changes_since(_plan_revision)):
			_plan_pending = true
			return
		_plan_revision = navigation.revision
	if recovering:
		_recover(delta)
		return
	var position := vehicle.global_position
	var speed := vehicle.forward_speed()
	var target := route[0]
	var final := route.size() == 1
	var distance := GroundMath.flat(target - position).length()
	# Punto intermedio: se pasa sin detenerse.
	if not final and _passed(target, route[1], position, speed, distance):
		_pass_route_point()
		if absf(speed) < REVERSE_MAX_START_SPEED:
			_choose_direction()
		target = route[0]
		final = route.size() == 1
		distance = GroundMath.flat(target - position).length()
	var travel := _travel_direction()
	var to_target := GroundMath.flat(target - position)
	var target_angle := travel.signed_angle_to(to_target.normalized(), Vector3.UP) if distance > 0.01 else 0.0
	if final and (distance < ARRIVE_RADIUS or distance < ARRIVE_RADIUS * 1.5 and absf(target_angle) > PI * 0.5):
		_finish_arrived(target)
		return
	if _check_stuck(delta, position, target):
		return
	# Persecución pura: punto de mira sobre el tramo, a la distancia de mira.
	var lookahead := clampf(absf(speed) * LOOKAHEAD_TIME, LOOKAHEAD_MIN, LOOKAHEAD_MAX)
	var carrot := _carrot(position, lookahead)
	var to_carrot := GroundMath.flat(carrot - position)
	var carrot_distance := maxf(to_carrot.length(), 0.5)
	var alpha := travel.signed_angle_to(to_carrot.normalized(), Vector3.UP) if to_carrot.length() > 0.01 else 0.0
	# Con el punto a más de 90° la curvatura queda en la máxima de la persecución pura (2 / distancia):
	# andando sigue doblando cerrado en vez de abrirse.
	var curvature := 2.0 * (sin(alpha) if absf(alpha) <= PI * 0.5 else signf(alpha)) / carrot_distance
	var definition := vehicle.definition
	# JUG-217: el destino final quedó muy de costado estando cerca (llegó cruzado): en vez de dar vueltas
	# alrededor, frena, gira en el lugar y entra derecho.
	var wheeled := definition.min_turn_radius > 0.0
	if wheeled:
		curvature = clampf(curvature, -1.0 / definition.min_turn_radius, 1.0 / definition.min_turn_radius)
		if final and distance < WHEEL_ARRIVE and _inside_turn(distance, target_angle):
			_finish_arrived(target)
			return
		if _wheel_maneuver(delta, position, speed, alpha, carrot_distance, target_angle, distance, final):
			return
	var near_miss := not wheeled and final and not reversing and distance > ARRIVE_RADIUS * 1.5 and distance < NEAR_MISS_DISTANCE \
		and absf(target_angle) > deg_to_rad(NEAR_MISS_DEG)
	# Giro en el lugar: el punto muy de costado o atrás y casi detenido (no en reversa).
	if wheeled:
		_sharp_exit = false
	elif not reversing:
		# JUG-217: saliendo de una esquina cerrada de la navegación termina de girar casi en el lugar.
		if _sharp_exit and absf(alpha) < deg_to_rad(PIVOT_EXIT_DEG):
			_sharp_exit = false
		var enter := deg_to_rad(VehicleNavigation.SHARP_CORNER_DEG if _sharp_exit else PIVOT_ENTER_DEG)
		if pivoting and absf(alpha) < deg_to_rad(PIVOT_EXIT_DEG):
			pivoting = false
		elif not pivoting and near_miss and absf(speed) < PIVOT_MAX_SPEED:
			pivoting = true
		elif not pivoting and absf(alpha) > enter and absf(speed) < PIVOT_MAX_SPEED \
				and distance > ARRIVE_RADIUS * 3.0:
			pivoting = true
	if pivoting:
		var pivot_steer := -signf(alpha) * clampf(absf(alpha) / deg_to_rad(PIVOT_FULL_DEG), PIVOT_MIN_STEER, 1.0)
		_command(0.0, pivot_steer, 0.0, 0.0)
		return
	# Velocidad pedida.
	var lateral := LATERAL_MARGIN * definition.max_lateral_accel_g * 9.81
	var top := vehicle.top_speed(reversing)
	var wanted := top
	if absf(curvature) > 0.0001:
		wanted = minf(wanted, sqrt(lateral / absf(curvature)))
	var remaining := distance + _path_length_from(0)
	if final:
		wanted = minf(wanted, sqrt(2.0 * PLAN_DECELERATION * maxf(0.0, remaining - STOP_OFFSET)))
		if remaining > ARRIVE_RADIUS * 0.7:
			wanted = maxf(wanted, minf(CREEP_SPEED, top))
	else:
		# JUG-217: frena a tiempo para el final de la ruta y para cada esquina que viene (no solo la próxima:
		# la navegación puede dejar dos esquinas juntas).
		wanted = minf(wanted, sqrt(2.0 * PLAN_DECELERATION * maxf(0.0, remaining - STOP_OFFSET)))
		wanted = minf(wanted, _corner_limit(distance, lateral))
	if _sharp_exit:
		wanted = minf(wanted, NAV_SHARP_CORNER_SPEED)
	if near_miss:
		wanted = minf(wanted, CREEP_SPEED)
	# Ceder el paso a otro vehículo delante.
	var peer_limit := _peer_speed_limit(position, travel)
	yielding = peer_limit < wanted and peer_limit < 1.0
	wanted = minf(wanted, peer_limit)
	if yielding:
		_on_yield(delta, position)
	else:
		_yield_time = 0.0
	# Giro: la curvatura a la velocidad actual (al menos 1 m/s para que arranque girando).
	var travel_speed := maxf(absf(speed), 1.0)
	var yaw_wanted := travel_speed * curvature
	var steer := clampf(-yaw_wanted / definition.max_yaw_rate(absf(speed)), -1.0, 1.0)
	# El vehículo pierde velocidad al girar: el conductor pide un poco más para compensar.
	var loss := 1.0 - definition.turn_speed_loss * absf(steer)
	var throttle := clampf(wanted / maxf(top * loss, 0.1), 0.0, 1.0)
	var excess := absf(speed) - wanted
	var brake := clampf(excess * 0.5, 0.0, MAX_SERVICE_BRAKE) if excess > 0.3 else 0.0
	if yielding and absf(speed) < 0.5:
		brake = MAX_SERVICE_BRAKE
		steer = 0.0
	_command(-throttle if reversing else throttle, steer, brake, wanted)


## JUG-291: un punto a `distance` m y `angle` del rumbo que ningún arco del radio mínimo alcanza.
func _inside_turn(distance: float, angle: float) -> bool:
	var diameter := 2.0 * vehicle.definition.min_turn_radius * WHEEL_RADIUS_MARGIN
	if absf(angle) > PI * 0.5:
		return distance < diameter
	return distance < diameter * absf(sin(angle))


## Hay lugar para dar la vuelta andando hacia adelante con el volante a fondo hasta apuntar al punto.
func _arc_free(position: Vector3, angle: float) -> bool:
	if navigation == null:
		return true
	var radius := vehicle.definition.min_turn_radius * WHEEL_RADIUS_MARGIN
	var forward := _travel_direction()
	var from := position
	var left := absf(angle)
	var step := deg_to_rad(30.0)
	while left > 0.0:
		var turn := signf(angle) * minf(step, left)
		var heading := forward.rotated(Vector3.UP, turn * 0.5)
		var to := from + heading * (2.0 * radius * sin(absf(turn) * 0.5))
		if not navigation.segment_free(from, to):
			return false
		from = to
		forward = forward.rotated(Vector3.UP, turn)
		left -= step
	return true


## Maniobra adelante y atrás de un vehículo de ruedas. Devuelve true si manejó este paso.
func _wheel_maneuver(delta: float, position: Vector3, speed: float, alpha: float, carrot_distance: float,
		target_angle: float, distance: float, final: bool) -> bool:
	if not pivoting:
		if reversing:
			# En reversa, si el punto ya no se alcanza, sale adelante.
			if not (final and _inside_turn(distance, target_angle) and absf(target_angle) > deg_to_rad(WHEEL_EXIT_DEG)):
				return false
			reversing = false
			return false
		var unreachable := final and _inside_turn(distance, target_angle)
		var sideways := absf(alpha) > deg_to_rad(PIVOT_ENTER_DEG) and not _arc_free(position, alpha)
		if not unreachable and not sideways:
			return false
		if absf(speed) > PIVOT_MAX_SPEED:
			_command(0.0, clampf(-signf(alpha), -1.0, 1.0), MAX_SERVICE_BRAKE, 0.0)
			return true
		pivoting = true
		legs = 0
		_leg_time = 0.0
		_leg_turn = -signf(alpha)
		# Con el punto adentro del círculo conviene empezar para atrás: se aleja y ya apunta.
		_start_leg(position, -1.0 if unreachable or not _leg_free(position, 1.0) else 1.0)
	_leg_time += delta
	var facing := target_angle if final else alpha
	var aligned := absf(facing) < deg_to_rad(WHEEL_EXIT_DEG) or not final and absf(alpha) < deg_to_rad(PIVOT_EXIT_DEG)
	if aligned and not (final and _inside_turn(distance, facing)) or _leg_time > WHEEL_MAX_SECONDS:
		pivoting = false
		return false
	# Pasado de largo: el punto cambió de lado.
	if absf(facing) < PI * 0.75:
		_leg_turn = -signf(facing)
	var moved := GroundMath.flat(position - _leg_start).length()
	_leg_blocked = _leg_blocked + delta if absf(speed) < 0.2 else 0.0
	if moved > WHEEL_LEG or _leg_blocked > WHEEL_BLOCKED_SECONDS or moved > 1.0 and not _leg_free(position, _leg_sign):
		_start_leg(position, -_leg_sign)
	var throttle := WHEEL_LEG_THROTTLE if _leg_sign > 0.0 else -WHEEL_LEG_REVERSE
	_command(throttle, _leg_turn, 0.0, vehicle.top_speed(_leg_sign < 0.0) * absf(throttle))
	return true


func _start_leg(position: Vector3, sign: float) -> void:
	_leg_sign = sign
	_leg_start = position
	_leg_blocked = 0.0
	legs += 1


func _leg_free(position: Vector3, sign: float) -> bool:
	if navigation == null:
		return true
	return navigation.segment_free(position, position + _travel_direction() * sign * WHEEL_LOOK)


## Pasa al siguiente punto de la ruta; si era un punto del jugador, avisa.
func _pass_route_point() -> void:
	var point := route[0]
	var was_goal := is_goal(0)
	_sharp_exit = not was_goal and route.size() > 1 and _angle_at(_segment_start, point, route[1]) > deg_to_rad(VehicleNavigation.SHARP_CORNER_DEG)
	route.remove_at(0)
	_route_goal.remove_at(0)
	_segment_start = point
	if was_goal and not waypoints.is_empty():
		waypoints.remove_at(0)
		waypoint_reached.emit(point, waypoints.size())


## Dirección de marcha en el plano: el frente, o la cola en reversa.
func _travel_direction() -> Vector3:
	var forward := GroundMath.flat(-vehicle.global_transform.basis.z).normalized()
	return -forward if reversing else forward


func _choose_direction() -> void:
	reversing = false
	if route.is_empty():
		return
	var to_target := GroundMath.flat(route[0] - vehicle.global_position)
	var distance := to_target.length()
	if distance < 0.5 or distance > REVERSE_MAX_DISTANCE or absf(vehicle.forward_speed()) > REVERSE_MAX_START_SPEED:
		return
	# Con navegación, solo en el último tramo: una ruta que rodea obstáculos no se hace en reversa.
	if navigation != null and route.size() > 1:
		return
	var forward := GroundMath.flat(-vehicle.global_transform.basis.z).normalized()
	reversing = absf(forward.signed_angle_to(to_target.normalized(), Vector3.UP)) > deg_to_rad(REVERSE_MIN_ANGLE_DEG)


## Punto de mira: la proyección del vehículo sobre el tramo actual más `lookahead` m a lo largo de la
## ruta (sigue por los tramos siguientes; nunca pasa del último punto).
func _carrot(position: Vector3, lookahead: float) -> Vector3:
	var start := GroundMath.flat(_segment_start)
	var end := GroundMath.flat(route[0])
	var segment := end - start
	var length := segment.length()
	var along := 0.0
	if length > 0.01:
		along = clampf((GroundMath.flat(position) - start).dot(segment / length), 0.0, length)
	var left := lookahead
	var from := along
	var points: PackedVector3Array = [start]
	points.append_array(route)
	for i in range(points.size() - 1):
		var a := GroundMath.flat(points[i])
		var b := GroundMath.flat(points[i + 1])
		var piece := (b - a).length()
		if piece - from >= left:
			var t := (from + left) / maxf(piece, 0.001)
			var point := a.lerp(b, t)
			return Vector3(point.x, route[0].y, point.z)
		left -= maxf(0.0, piece - from)
		from = 0.0
	return route[route.size() - 1]


func _corner_cut(index: int) -> float:
	return CORNER_CUT if is_goal(index) else NAV_CORNER_CUT


## El punto actual `corner` (hacia `next`) quedó atrás: a menos de la distancia de paso, o ya del otro
## lado de la bisectriz de la esquina y cerca.
func _passed(corner: Vector3, next: Vector3, position: Vector3, speed: float, distance: float) -> bool:
	if distance < _pass_distance(corner, next, speed):
		return true
	if distance > PASSED_MAX_DISTANCE:
		return false
	var incoming := GroundMath.flat(corner - _segment_start).normalized()
	var outgoing := GroundMath.flat(next - corner).normalized()
	var ahead := incoming + outgoing
	if ahead.length() < 0.05:
		return false
	return GroundMath.flat(position - corner).dot(ahead.normalized()) > 0.0


## Velocidad máxima ahora para llegar a cada esquina de la ruta (hasta CORNER_LOOKAHEAD m) a su
## velocidad de esquina, frenando a PLAN_DECELERATION. `distance`: hasta el punto actual.
func _corner_limit(distance: float, lateral: float) -> float:
	var limit := INF
	var along := distance
	for i in range(route.size() - 1):
		var previous := _segment_start if i == 0 else route[i - 1]
		var angle := _angle_at(previous, route[i], route[i + 1])
		var corner := _corner_speed_for(angle, lateral, _corner_cut(i))
		var sharp := angle > deg_to_rad(VehicleNavigation.SHARP_CORNER_DEG)
		# Esquina cerrada de la navegación: casi a paso de giro en el lugar (la curva no se abre contra
		# lo que hay del lado de adentro).
		if sharp and not is_goal(i) and vehicle.definition.min_turn_radius <= 0.0:
			corner = minf(corner, NAV_SHARP_CORNER_SPEED)
		var pass_at := NAV_SHARP_PASS_RADIUS if sharp else NAV_PASS_RADIUS
		if is_goal(i) or vehicle.definition.min_turn_radius > 0.0:
			pass_at = _turn_in_for(angle, corner)
		limit = minf(limit, sqrt(corner * corner + 2.0 * PLAN_DECELERATION * maxf(0.0, along - pass_at)))
		along += GroundMath.flat(route[i + 1] - route[i]).length()
		if along > CORNER_LOOKAHEAD:
			break
	return limit


## Velocidad para doblar en `corner` hacia `next`: el radio de la esquina se estima cortando `cut` m
## antes; la velocidad es la mayor con la que el vehículo hace ese radio (por la aceleración lateral y
## por su velocidad de giro máxima, con margen).
func _corner_speed(corner: Vector3, next: Vector3, lateral: float, cut: float = CORNER_CUT) -> float:
	return _corner_speed_for(_corner_angle(corner, next), lateral, cut)


func _corner_speed_for(angle: float, lateral: float, cut: float) -> float:
	var top := vehicle.top_speed(reversing)
	if angle < 0.05:
		return top
	var radius := cut / tan(minf(angle, 3.0) * 0.5)
	if vehicle.definition.min_turn_radius > 0.0:
		# JUG-291: con ruedas la curva nunca es más cerrada que el radio mínimo; las cerradas, despacio.
		var tightest := vehicle.definition.min_turn_radius * WHEEL_RADIUS_MARGIN
		var by_grip := sqrt(lateral * maxf(radius, tightest))
		return minf(top, by_grip if radius > tightest else minf(by_grip, WHEEL_TIGHT_SPEED))
	var by_rate := radius * LATERAL_MARGIN * deg_to_rad(vehicle.definition.max_turn_rate_deg)
	return minf(top, minf(sqrt(lateral * radius), by_rate))


## Ángulo (rad) que dobla la ruta en `corner` para ir hacia `next`.
func _corner_angle(corner: Vector3, next: Vector3) -> float:
	return _angle_at(_segment_start, corner, next)


## Ángulo (rad) que dobla la ruta en `corner` viniendo de `previous` y yendo a `next`.
func _angle_at(previous: Vector3, corner: Vector3, next: Vector3) -> float:
	var incoming := GroundMath.flat(corner - previous)
	var outgoing := GroundMath.flat(next - corner)
	if incoming.length() < 0.5 or outgoing.length() < 0.5:
		return 0.0
	return absf(incoming.normalized().signed_angle_to(outgoing.normalized(), Vector3.UP))


## Radio de giro (m) que el vehículo hace a `speed` con el margen del conductor.
func _turn_radius(speed: float) -> float:
	var speed_abs := maxf(absf(speed), 0.5)
	return speed_abs / (LATERAL_MARGIN * vehicle.definition.max_yaw_rate(speed_abs))


## A qué distancia de la esquina `corner` (hacia `next`) empieza a doblar yendo a `speed`.
func _turn_in_distance(corner: Vector3, next: Vector3, speed: float) -> float:
	return _turn_in_for(_corner_angle(corner, next), speed)


func _turn_in_for(angle: float, speed: float) -> float:
	var start := _turn_radius(speed) * tan(minf(angle, 2.6) * 0.5) + YAW_LAG * absf(speed)
	return clampf(start, WAYPOINT_RADIUS, WAYPOINT_MAX_RADIUS)


## Dónde se da por pasado el punto actual de la ruta: en un punto del jugador, donde hay que empezar a
## doblar; en una esquina de la navegación, recién a NAV_PASS_RADIUS m.
func _pass_distance(corner: Vector3, next: Vector3, speed: float) -> float:
	if is_goal(0):
		return _turn_in_distance(corner, next, speed)
	if vehicle.definition.min_turn_radius > 0.0:
		# JUG-291: empieza a doblar antes si el atajo está libre; si no, llega a la esquina (y maniobra).
		var early := _turn_in_distance(corner, next, speed)
		var out := corner + GroundMath.flat(next - corner).limit_length(early)
		return early if navigation == null or navigation.segment_free(vehicle.global_position, out) else NAV_PASS_RADIUS
	return NAV_SHARP_PASS_RADIUS if _corner_angle(corner, next) > deg_to_rad(VehicleNavigation.SHARP_CORNER_DEG) else NAV_PASS_RADIUS


## Largo de la ruta desde el punto `index` hasta el último (m).
func _path_length_from(index: int) -> float:
	var total := 0.0
	for i in range(maxi(index, 0), route.size() - 1):
		total += GroundMath.flat(route[i + 1] - route[i]).length()
	return total


## Algún tramo que falta pasa por alguna de `areas` (con el radio del vehículo).
func _route_touches(areas: Array[AABB]) -> bool:
	if areas.is_empty() or route.is_empty():
		return false
	var margin := (navigation.clearance if navigation != null else 3.0) + 2.0
	var previous := vehicle.global_position
	for point in route:
		var box := AABB(Vector3(minf(previous.x, point.x), -1e5, minf(previous.z, point.z)), Vector3.ZERO)
		box = box.expand(Vector3(maxf(previous.x, point.x), 1e5, maxf(previous.z, point.z))).grow(margin)
		for area in areas:
			var flat_area := AABB(Vector3(area.position.x, -1e5, area.position.z), Vector3(area.size.x, 2e5, area.size.z))
			if box.intersects(flat_area):
				return true
		previous = point
	return false


## Atasco o tiempo agotado. La primera vez reintenta (retrocede y recalcula); la siguiente abandona la
## orden, se detiene y avisa. Devuelve true si este paso ya no hay que manejar.
func _check_stuck(delta: float, position: Vector3, target: Vector3) -> bool:
	_order_time += delta
	_watch_time += delta
	var yaw := vehicle.global_rotation.y
	if position.distance_to(_watch_position) > STUCK_PROGRESS or absf(angle_difference(_watch_yaw, yaw)) > deg_to_rad(STUCK_YAW_DEG):
		_reset_watch()
		if _order_time <= _order_timeout:
			return false
	var reason := ""
	if _watch_time > STUCK_SECONDS:
		if retries < MAX_RETRIES:
			_begin_recovery(position)
			return true
		reason = "no avanza (%.0f s sin moverse %.0f m%s)" % [STUCK_SECONDS, STUCK_PROGRESS, ", tras reintentar" if retries > 0 else ""]
	elif _order_time > _order_timeout:
		reason = "tiempo agotado (%.0f s)" % _order_timeout
	if reason.is_empty():
		return false
	_abandon(target, reason)
	return true


## Reintento: retrocede (o avanza, si iba en reversa) un poco desde `position`.
func _begin_recovery(position: Vector3) -> void:
	retries += 1
	recovering = true
	pivoting = false
	_recover_time = 0.0
	_recover_start = position
	_recover_sign = 1.0 if reversing else -1.0
	_blocked_point = position + _travel_direction() * TEMP_BLOCK_AHEAD
	_reset_watch()


func _recover(delta: float) -> void:
	_order_time += delta
	_recover_time += delta
	var moved := GroundMath.flat(vehicle.global_position - _recover_start).length()
	if moved < RECOVER_DISTANCE and _recover_time < RECOVER_SECONDS:
		_command(RECOVER_THROTTLE * _recover_sign, 0.0, 0.0, 0.0)
		return
	recovering = false
	reversing = false
	_segment_start = vehicle.global_position
	_reset_watch()
	if navigation != null:
		# Lo que lo trabó quizá no estaba cuando se evaluó la zona: se vuelve a mirar y se rodea un rato.
		var half := Vector3(RECHECK_HALF_SIZE, 4.0, RECHECK_HALF_SIZE)
		navigation.invalidate_area(AABB(_blocked_point - half, half * 2.0))
		navigation.add_temporary_block(_blocked_point, TEMP_BLOCK_RADIUS, TEMP_BLOCK_SECONDS)
		_plan_pending = true
	else:
		_choose_direction()
	_command(0.0, 0.0, 0.3, 0.0)


## Velocidad máxima para no acercarse a otro vehículo delante en el carril (INF si no hay).
func _peer_speed_limit(position: Vector3, travel: Vector3) -> float:
	if navigation == null:
		return INF
	var side := travel.cross(Vector3.UP)
	var limit := INF
	for other in navigation.vehicles:
		if other == vehicle or not is_instance_valid(other):
			continue
		var rel := GroundMath.flat(other.global_position - position)
		var ahead := rel.dot(travel)
		if ahead <= 0.0 or ahead > PEER_LOOK or absf(rel.dot(side)) > PEER_LANE:
			continue
		var away := maxf(0.0, other.linear_velocity.dot(travel))
		limit = minf(limit, sqrt(2.0 * PLAN_DECELERATION * maxf(0.0, ahead - PEER_GAP)) + away)
	return limit


## Esperando a otro vehículo: no cuenta como atasco; si espera mucho detenido, lo rodea.
func _on_yield(delta: float, position: Vector3) -> void:
	_reset_watch()
	_order_timeout += delta
	if absf(vehicle.forward_speed()) > 0.5:
		return
	_yield_time += delta
	if _yield_time < PEER_REPLAN_SECONDS or _order_time - _peer_replan_at < PEER_REPLAN_COOLDOWN:
		return
	_yield_time = 0.0
	_peer_replan_at = _order_time
	_plan_avoid = []
	for other in navigation.vehicles:
		if other != vehicle and is_instance_valid(other) and GroundMath.flat(other.global_position - position).length() < PEER_AVOID_RANGE:
			_plan_avoid.append(Vector4(other.global_position.x, other.global_position.z, PEER_AVOID_RADIUS, 0.0))
	_plan_pending = true


func _reset_watch() -> void:
	_watch_time = 0.0
	_watch_position = vehicle.global_position
	_watch_yaw = vehicle.global_rotation.y


## Abandona la orden: se detiene, suelta los mandos y avisa `stuck`.
func _abandon(target: Vector3, reason: String) -> void:
	failure_reason = reason
	_clear_route()
	recovering = false
	_plan_pending = false
	_release(Status.STUCK)
	stuck.emit(target, reason)


## En el destino: frena con el freno de servicio y avisa `arrived` al quedar quieto (STOPPING).
func _finish_arrived(point: Vector3) -> void:
	_clear_route()
	pivoting = false
	yielding = false
	_arriving = true
	_arrive_point = point
	status = Status.STOPPING
	_command(0.0, 0.0, STOP_BRAKE, 0.0)


func _clear_route() -> void:
	waypoints.clear()
	route.clear()
	_route_goal.clear()
	_plan_pending = false


## Suelta los mandos (el vehículo queda quieto con las orugas agarradas) y deja de mandar.
func _release(new_status: Status) -> void:
	status = new_status
	pivoting = false
	reversing = false
	yielding = false
	_command(0.0, 0.0, 0.0, 0.0)
	vehicle.set_brake(false)


func _command(throttle: float, steer: float, brake: float, target_speed: float) -> void:
	last_throttle = throttle
	last_steer = steer
	last_brake = brake
	last_target_speed = target_speed
	vehicle.set_drive(throttle, steer)
	vehicle.set_brake_amount(brake)

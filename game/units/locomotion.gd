class_name Locomotion
extends Node

## Único escritor del movimiento de su cuerpo. Sigue la ruta del NavigationAgent3D, aplica
## la evitación entre agentes y decide llegada o bloqueo. El bloqueo se mide por lo que
## se acorta la ruta pendiente en una ventana de tiempo, no por velocidad ni por
## desplazamiento: la evitación puede hacer temblar a una unidad atascada, o hacerla ir y
## venir contra una pared, sin que se acerque a su destino (D066). Si la evitación la saca
## más de REPATH_DISTANCE de su ruta, el agente la recalcula desde donde está.
## Puntos de paso: salir de un puesto hacia atrás (D130) y llegar a otro por detrás (D085).
## Con varios que salen a la vez, TrafficCoordinator le dice cuándo le toca (D142).
## JUG-065 (D249): donde la ruta cruza un obstáculo bajo por un VaultLink, salta por encima
## (`is_vaulting`): mueve el cuerpo sin colisión de un lado al otro en VAULT_SECONDS y el salto
## siempre termina, aunque se pare o se cambie la orden o caiga herido a mitad.

signal move_finished(outcome: OrderOutcome.Kind)
## JUG-084 (D271): quieto, le piden paso (`give_way`) y no cabe a un lado (escalera, pasillo
## estrecho): GiveWayService le da una orden autónoma para retirarse (`back_off_point`).
signal way_blocked(from: Vector3, ahead: Vector3, requester_id: String)

## D169: inercia del cuerpo para todos los soldados. Apagada, el movimiento es el de antes:
## la velocidad y el giro siguen al instante a la evitación.
static var inertia_enabled: bool = true

## JUG-004 (D170), JUG-030 (D211): modo de marcha de la orden. RUN es el trote de siempre
## (MOVE_SPEED, low ready); TACTICAL, el trote apuntando en busca de objetivos (TACTICAL_SPEED,
## algo más lento y por eso más estable). Ya no hay andar (D211).
enum Gait { TACTICAL, RUN, SPRINT }

const MOVE_SPEED: float = 3.5
const TACTICAL_SPEED: float = 2.5
## JUG-082 (D269): paso sigiloso, por debajo de HearingService.SILENT_SPEED.
const STEALTH_SPEED: float = 1.2
## Carrera: los saltos de un avance (D077). Un soldado con equipo esprinta unos 6 m/s en
## tramos cortos; los saltos son de 20 m como mucho, así que no hay cansancio todavía.
const SPRINT_SPEED: float = 6.0
## JUG-003 (D169): inercia del cuerpo. La velocidad no salta a la de la evitación: en la
## dirección de la marcha cambia como mucho ACCELERATION o DECELERATION m/s² y de lado (al
## curvar) LATERAL_ACCELERATION. Al llegar frena con DECELERATION a tiempo (v² = 2·a·d) hasta
## ARRIVE_SPEED. Con un giro fuerte afloja hasta TURN_SPEED_FACTOR del paso. El cuerpo gira
## como mucho TURN_RATE_STILL °/s parado y TURN_RATE_SPRINT esprintando. Las paradas
## forzadas son inmediatas salvo `stop(…, true)` (D171).
## Encendida por defecto desde JUG-003; `inertia_enabled = false` vuelve al movimiento de
## antes (las herramientas de prueba lo hacen con `--no-inertia`).
const ACCELERATION: float = 8.0
const DECELERATION: float = 10.0
const LATERAL_ACCELERATION: float = 40.0
const ARRIVE_SPEED: float = 0.6
## La frenada se planifica con esta fracción de DECELERATION: la velocidad segura de la
## evitación llega un paso físico tarde y frenar al límite deja llegar demasiado rápido.
const BRAKE_MARGIN: float = 0.7
const TURN_SPEED_FACTOR: float = 0.4
const TURN_RATE_STILL: float = 360.0
const TURN_RATE_SPRINT: float = 150.0
## Con el cuerpo mirando lejos de la marcha (más de FACING_FREE_DEGREES) no corre de espaldas:
## el paso baja hasta FACING_SPEED_FACTOR mientras se orienta (salvo de espaldas a propósito o
## con `heading`).
## Con inercia la evitación no consigue frenar o apartarse a tiempo junto a un compañero
## quieto: en marcha, un soldado no se acerca a menos de PERSONAL_SPACE de otro capaz (la
## distancia que RTS-038 cuenta como contacto). Solo se quita la parte de la velocidad que va
## hacia él; los caídos no cuentan (RCP y arrastre se acercan a ellos).
const PERSONAL_SPACE: float = 0.75
## Margen numérico: no asentarse un ulp por dentro de la distancia mínima.
const SPACE_SKIN: float = 0.001
## Entrada a un puesto exacto (cobertura, PRECISE_ARRIVE_DISTANCE): el último tramo recto, sin
## puntos de paso y a menos de SLOT_APPROACH, va sin evitación. El puesto está reservado y los
## vecinos de la fila están a 0,8 m, justo la suma de los radios de evitación: con inercia, la
## evitación lo dejaba empujando contra ellos.
const SLOT_APPROACH: float = 1.2
## JUG-005 (D171): `stop(…, true)` termina la orden en el acto, pero el cuerpo sigue frenando con
## DECELERATION en línea recta, sin girar, hasta bajar de BRAKE_END_SPEED.
const BRAKE_END_SPEED: float = 0.001
const FACING_FREE_DEGREES: float = 30.0
const FACING_SPEED_FACTOR: float = 0.2
## Sin inercia (lo de antes de D169): rampa lineal al llegar.
const SLOWDOWN_DISTANCE: float = 1.0
const MIN_SPEED_FACTOR: float = 0.3
const ARRIVE_DISTANCE: float = 0.3
## Para llegar al punto exacto (cobertura): la protección se midió ahí, y pararse antes
## puede dejar al soldado tapando el paso junto a una esquina.
const PRECISE_ARRIVE_DISTANCE: float = 0.1
const STUCK_WINDOW: float = 3.0
const MIN_PROGRESS: float = 0.25
## Por defecto el agente no recalcula hasta alejarse 5 m: tras una pared, eso es seguir
## empujando hacia un punto del otro lado.
const REPATH_DISTANCE: float = 1.0
## Por debajo de esta velocidad no se gira: la evitación hace temblar la dirección.
const MIN_TURN_SPEED: float = 0.5
## A esta distancia del punto de paso se sigue hacia el destino.
const WAYPOINT_REACH: float = 0.5
## Casi en el destino y sin acercarse durante SETTLE_SECONDS: ha llegado (D130). Junto a un
## compañero ya sentado, la evitación no deja recorrer los últimos centímetros; esperar al
## bloqueo (STUCK_WINDOW) lo dejaba 3 s empujando y luego como bloqueado.
## D134: una orden nueva a menos de esto del destino que lleva es la misma marcha.
const SAME_DESTINATION_DISTANCE: float = 0.3
const SETTLE_DISTANCE: float = 0.5
const SETTLE_SECONDS: float = 0.5
const SETTLE_SPEED: float = 0.3
## Destino ocupado: si lleva CROWDED_SECONDS (sumados) rondando el último tramo (a menos de
## CROWDED_ARRIVE_DISTANCE; cuentan también los rodeos de compañeros, D130) sin llegar, sin puesto exacto, y un soldado quieto está a menos de
## CROWDED_TAKEN_RADIUS del destino, da por llegado donde está (las filas y los grupos normales
## llegan antes y no se ven afectados). Si no, al reunirse un escuadrón, el último daba vueltas sin fin alrededor de
## un sitio que otro había tomado al apartarse (VT-06).
const CROWDED_ARRIVE_DISTANCE: float = 2.0
const CROWDED_TAKEN_RADIUS: float = 0.6
const CROWDED_SECONDS: float = 4.0
## Rodeo de un compañero quieto (D130): la ruta del navmesh no sabe de soldados y pasa
## pegada a paredes y esquinas; si un compañero parado ocupa ese hueco, la evitación lo deja
## empujando contra él. Si en STALL_SECONDS no acorta su ruta STALL_PROGRESS (la evitación
## lo hace temblar: la velocidad no sirve de medida, D066) y tiene un soldado quieto a menos de DETOUR_SEARCH_RADIUS, añade un punto de paso por el lado
## abierto de ese compañero, DETOUR_CLEARANCE al costado y DETOUR_AHEAD por delante.
const STALL_SECONDS: float = 0.5
const STALL_PROGRESS: float = 0.3
## Un soldado más lento que esto cuenta como quieto.
const STALL_SPEED: float = 0.5
## D140: desvío de lado hacia la columna (lane_offset): cuánto gira por metro que falta, el
## máximo (tangente: 0,6 son unos 31°) y a qué distancia de lado se mira si hay suelo.
const LANE_GAIN: float = 0.4
const MAX_LANE_TURN: float = 0.6
const LANE_PROBE: float = 0.8
const LANE_PROBE_TOLERANCE: float = 0.15
const DETOUR_SEARCH_RADIUS: float = 1.3
const DETOUR_CLEARANCE: float = 0.9
const DETOUR_AHEAD: float = 0.6
const MAX_DETOURS: int = 3
## JUG-074 (D262): sin nadie delante, recalcula la ruta si en STALL_SECONDS se movió menos que
## esto (m) y le quedan más de STUCK_REPATH_MIN_REMAINING (m).
const STUCK_REPATH_DISTANCE: float = 0.05
const STUCK_REPATH_MIN_REMAINING: float = 1.0
## JUG-074 (D263): clavado así, sigue la ruta ciñéndose a cada esquina (el agente pasa al punto
## siguiente a esto, m, en vez de a path_desired_distance) hasta que vuelve a avanzar. Con la
## distancia normal daba por pasada la esquina del pie de una escalera y, ruta nueva o no, seguía
## empujando contra el lateral del tramo.
const STUCK_PATH_DESIRED: float = 0.15
## Un punto de rodeo vale si el navmesh lo tiene a esto o menos.
const DETOUR_NAVMESH_TOLERANCE: float = 0.15
## JUG-075 (D259): sin rodeo posible (un pasillo o un rellano estrecho), el compañero quieto que
## tapa el paso se arrima a un costado: a uno de estos pasos (m), si así se aparta de la línea de
## marcha del otro GIVE_WAY_GAIN o más; despacio y como mucho GIVE_WAY_SECONDS.
const GIVE_WAY_STEPS: Array[float] = [0.25, 0.4, 0.55, 0.7]
const GIVE_WAY_GAIN: float = 0.15
const GIVE_WAY_SPEED: float = 1.0
const GIVE_WAY_SECONDS: float = 1.5
## JUG-083: retroceder para dejar pasar a otro que viene de frente sin hueco a los lados.
const BACK_OFF_DISTANCES: Array[float] = [1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0]
const BACK_OFF_LATERALS: Array[float] = [1.0, -1.0, 1.4, -1.4, 0.6, -0.6]
const BACK_OFF_RISES: Array[float] = [0.0, -1.5, 1.5, -3.0, 3.0]
const BACK_OFF_MAX_PATH: float = 7.0
const UNITS_LAYER: int = 2
## JUG-065 (D249): lo que dura el salto: el clip `vault` (20 claves a 24 por segundo, 19/24 s).
const VAULT_SECONDS: float = 19.0 / 24.0
## Empieza a saltar a esto de la cara cercana del obstáculo (1,1 m de la línea media de un muro de
## 0,3 m, como en el clip) y cae a VAULT_LANDING de la cara lejana.
const VAULT_TAKEOFF: float = 0.95
const VAULT_LANDING: float = 0.75
## JUG-176 (D391): al trepar fuera de una trinchera, parte del cruce en que llega al borde, ya arriba.
const CLIMB_RIM_TIME: float = 0.55
## Si va más despacio que VAULT_LATE_SPEED despega aunque esté hasta esto de la cara: frenando
## cerca del destino o junto a un compañero parado en el sitio de despegue se quedaba antes de
## VAULT_TAKEOFF y no saltaba nunca (AF-01). En marcha despega siempre a VAULT_TAKEOFF.
const VAULT_TAKEOFF_LATE: float = 1.5
const VAULT_LATE_SPEED: float = 1.0
## Si la evitación lo dejó frente a la punta del obstáculo, a lo sumo esto fuera del tramo que se
## salta, salta igual: mientras se acerca a la cara se corre de lado hasta ese tramo (AF-01).
const VAULT_SIDE_REACH: float = 0.7
## Salta sólo si la ruta con salto es al menos esto más corta que rodeando (sin salto, la ruta
## pierde la capa VaultLink.NAV_LAYER). Saltar cuesta lo que andar unos 2 m.
const VAULT_MIN_SAVING: float = 1.5
## JUG-176: una ruta sin saltos que acaba esto más lejos del destino que la que salta, no llega.
const UNREACHED_MARGIN: float = 0.5
## En el clip (un muro de 0,3 m; de 1,1 m antes de su línea media a 0,9 m después, a paso
## constante), la cadera pasa sobre la cara cercana y sobre la lejana en estos momentos. El cuerpo
## llega a cada cara en el mismo momento que en el clip: un obstáculo más hondo se cruza más
## deprisa por encima, y quien despega más cerca va más despacio hasta la cara.
const VAULT_NEAR_TIME: float = (1.1 - 0.15) / 2.0
const VAULT_FAR_TIME: float = (1.1 + 0.15) / 2.0

@export var agent: NavigationAgent3D

var is_moving: bool = false
## De espaldas: al moverse mira contra la velocidad (quien arrastra a un herido, D103). Lo
## pone y lo quita CasualtyCare.
var face_backward: bool = false
## En espera (D111): conserva la orden sin avanzar ni contar como atascado. Lo pone y lo
## quita Soldier mientras se recupera.
var held: bool = false
## D142: espera su turno para salir (conserva la orden sin avanzar ni contar como atascado,
## como `held`). Lo pone y lo quita TrafficCoordinator; se borra al terminar o con otro destino.
var wait_turn: bool = false
## Fuego en marcha (D116): tope de velocidad (INF sin tope) y hacia dónde mira el cuerpo
## mientras anda (INF: hacia donde va). Los pone y los quita FireControl.
var pace_limit: float = INF
## D177: referencia opcional inyectada por Soldier; el arma aporta límite, no velocidad.
var weapon: WeaponComponent
var heading: Vector3 = Vector3.INF
## D137: se quedó atrás de su grupo en una marcha al paso y corre hasta alcanzarlo. Lo pone y
## lo quita MarchDiscipline; se borra al terminar la marcha.
var catch_up: bool = false
## D140: va pegado al de delante de su columna y afloja el paso para abrir el intervalo
## (fracción del paso; 1 = sin aflojar). Lo pone y lo quita MarchDiscipline; se borra al
## terminar la marcha.
var interval_pace: float = 1.0
## JUG-066 (D250): velocidad relativa por la conmoción (aturdido). Solo la escribe Soldier.
var concussion_factor: float = 1.0
## D140: se aparta de lado (vector en el plano, metros que le faltan hacia su columna) porque
## va demasiado cerca de la otra columna. Lo pone y lo quita MarchDiscipline.
var lane_offset: Vector3 = Vector3.ZERO
var target: Vector3 = Vector3.ZERO
## D170: modo de la orden en curso. Lo escribe solo `Soldier.move_to`; vuelve a RUN al acabar.
var gait: Gait = Gait.RUN
var _arrive_distance: float = ARRIVE_DISTANCE
## Tiempo seguido en el último tramo sin llegar (destino ocupado).
var _crowded_time: float = 0.0
var _speed: float = MOVE_SPEED
## Puntos de paso pendientes antes de `target`, en orden.
var _waypoints: Array[Vector3] = []
## JUG-074 (D263): path_desired_distance normal mientras va ceñido (`_tighten_path`); −1 si no.
var _normal_path_desired: float = -1.0
var _window_time: float = 0.0
## Ruta pendiente al empezar la ventana y la menor alcanzada dentro de ella.
var _window_start_remaining: float = 0.0
var _window_best_remaining: float = 0.0
var _settle_time: float = 0.0
var _stall_time: float = 0.0
var _stall_remaining: float = 0.0
var _stall_position: Vector3 = Vector3.INF
var _detours_left: int = MAX_DETOURS
## D169: hacia dónde quiere ir (plano, normalizado): casi parado pivota hacia ahí.
var _wanted_direction: Vector3 = Vector3.ZERO
## D171: frenando tras `stop(…, true)`, ya sin orden.
var _braking: bool = false
var _personal_shape: SphereShape3D
var _personal_query: PhysicsShapeQueryParameters3D
## JUG-065: el salto en curso (null sin salto).
var _vault: VaultLink = null
var _vault_elapsed: float = 0.0
var _vault_start: Vector3 = Vector3.ZERO
var _vault_direction: Vector3 = Vector3.ZERO
## Corrimiento de lado hasta el tramo que se salta (VAULT_SIDE_REACH), hecho antes de la cara.
var _vault_shift: Vector3 = Vector3.ZERO
var _vault_near: float = 0.0
var _vault_depth: float = 0.0
var _vault_rise: float = 0.0
var _vault_rim_along: float = 0.0
## Saltos terminados (pruebas y registro).
var vaults_done: int = 0
## JUG-174 (D380): lo que dura el cruce en curso (VAULT_SECONDS al saltar; más al cruzar una alambrada).
var _vault_seconds: float = VAULT_SECONDS
## JUG-174 (D381): la marcha en curso puede entrar en un campo minado (la ordenó el jugador hacia dentro).
var _mines_allowed: bool = false
## Lo pone quien da la orden (CommandDispatcher, orden del jugador) antes de `move_to`; la marcha lo toma.
var minefield_pass: bool = false
var wire_crossings_done: int = 0
## JUG-075: a dónde se arrima para dejar pasar (INF: a ningún sitio), cuánto lleva y cuántas veces
## lo ha hecho.
var _sidestep: Vector3 = Vector3.INF
var _sidestep_time: float = 0.0
var gave_way: int = 0

@onready var _body: CharacterBody3D = get_parent()


func _ready() -> void:
	agent.path_max_distance = REPATH_DISTANCE
	agent.velocity_computed.connect(_on_velocity_computed)
	agent.path_changed.connect(_on_path_changed)


## `speed`: MOVE_SPEED al paso o SPRINT_SPEED corriendo. La evitación limita a `max_speed`
## del agente, que se ajusta a la misma velocidad. `approach`, si es finito, es un punto de
## paso antes del destino (D085): llegar a un puesto de una pared por detrás, no a lo
## largo de ella pasando por encima de los compañeros. `depart`, si es finito, es el primer
## punto de paso (D130): salir del puesto actual hacia atrás, por detrás de los compañeros
## que siguen en la pared. `target` es siempre el destino.
func move_to(destination: Vector3, arrive_distance: float = ARRIVE_DISTANCE, speed: float = MOVE_SPEED,
		approach: Vector3 = Vector3.INF, depart: Vector3 = Vector3.INF) -> void:
	_tighten_path(false)
	_crowded_time = 0.0
	_mines_allowed = minefield_pass
	minefield_pass = false
	if is_moving:
		move_finished.emit(OrderOutcome.Kind.SUPERSEDED)
		# D134: la misma marcha a otro paso (el doble clic tras el clic): sigue la ruta que
		# llevaba, sin volver a empezarla.
		if GroundMath.reach_distance(destination, target) <= SAME_DESTINATION_DISTANCE:
			_arrive_distance = arrive_distance
			_speed = speed
			agent.max_speed = speed
			return
	# D171: si venía frenando, sigue desde la velocidad que lleva.
	_braking = false
	_sidestep = Vector3.INF
	target = destination
	_arrive_distance = arrive_distance
	_speed = speed
	catch_up = false
	interval_pace = 1.0
	lane_offset = Vector3.ZERO
	wait_turn = false
	_waypoints.clear()
	_detours_left = MAX_DETOURS
	for point in [depart, approach]:
		if point.is_finite():
			_waypoints.append(point)
	agent.max_speed = speed
	is_moving = true
	_reset_window()
	_set_agent_target(_waypoints[0] if not _waypoints.is_empty() else destination)


## F6-3 (D275): añade puntos de paso al final de la marcha en curso (antes del destino), p. ej. una
## ruta de flanqueo. Si no llevaba ninguno, va ya hacia el primero.
func add_waypoints(points: Array[Vector3]) -> void:
	if not is_moving or points.is_empty():
		return
	var was_empty := _waypoints.is_empty()
	_waypoints.append_array(points)
	if was_empty:
		_set_agent_target(_waypoints[0])


## Tiene orden de moverse pero ahora no avanza: se recupera, se levanta o se asoma (`held`) o
## espera su turno para salir (`wait_turn`, D142).
func is_holding() -> bool:
	return held or wait_turn or _vault != null


## JUG-065 (D249): saltando un obstáculo (no al cruzar una alambrada: is_crossing_wire).
func is_vaulting() -> bool:
	return _vault != null and _vault.crossing_seconds <= 0.0


## JUG-174 (D380): cruzando una alambrada despacio.
func is_crossing_wire() -> bool:
	return _vault != null and _vault.crossing_seconds > 0.0


## Saltando o cruzando una alambrada: el cuerpo va sin colisión por el enlace.
func is_traversing() -> bool:
	return _vault != null


## Del salto o cruce en curso: 0 al empezar, 1 al terminar (0 sin ninguno).
func vault_progress() -> float:
	return clampf(_vault_elapsed / _vault_seconds, 0.0, 1.0) if _vault != null else 0.0


## Altura del obstáculo que salta (0 sin salto).
func vault_height() -> float:
	return _vault.obstacle_height if _vault != null else 0.0


## El obstáculo que salta, o null.
func vault_link() -> VaultLink:
	return _vault


## Ruta que le queda (D142): del navmesh, desde donde está, por los puntos de paso pendientes
## hasta el destino. Vacía sin orden de moverse.
func planned_route() -> PackedVector3Array:
	var route := PackedVector3Array()
	if not is_moving:
		return route
	var map := agent.get_navigation_map()
	var from := _body.global_position
	route.append(from)
	var points: Array[Vector3] = _waypoints.duplicate()
	points.append(target)
	for point in points:
		var leg := NavigationServer3D.map_get_path(map, from, point, true)
		for i in range(1, leg.size()):
			route.append(leg[i])
		if leg.size() < 2:
			route.append(point)
		from = point
	return route


## D170: el modo que corresponde a un paso pedido (antes del factor de heridas).
static func gait_for(speed: float) -> Gait:
	if speed > MOVE_SPEED:
		return Gait.SPRINT
	return Gait.RUN if speed > TACTICAL_SPEED else Gait.TACTICAL


func is_sprinting() -> bool:
	return is_moving and (_speed > MOVE_SPEED or catch_up)


## Paso pedido por la orden (sin el alcance de D137).
func ordered_speed() -> float:
	return _speed


## Hacia dónde va ahora, en el plano y normalizado: el siguiente punto de la ruta o, sin ella,
## el destino. Cero si no se mueve.
func travel_direction() -> Vector3:
	if not is_moving:
		return Vector3.ZERO
	var position := _body.global_position
	var direction := GroundMath.flat(agent.get_next_path_position() - position)
	if direction.length() < 0.01:
		direction = GroundMath.flat(target - position)
	return direction.normalized()


## `brake` (D171, con inercia): la orden termina igual, pero el cuerpo frena en unos pasos en
## vez de clavarse. Sin `brake`, también corta una frenada en curso.
func stop(outcome: OrderOutcome.Kind = OrderOutcome.Kind.CANCELLED, brake: bool = false) -> void:
	if not is_moving:
		if not brake:
			_end_braking()
		return
	_finish(outcome, brake)


## D171: sin orden, todavía frenando tras `stop(…, true)`.
func is_braking() -> bool:
	return _braking


func _physics_process(delta: float) -> void:
	if _vault != null:
		_step_vault(delta)
		return
	if not is_moving:
		if _braking:
			_brake(delta)
		elif _sidestep.is_finite():
			_step_aside(delta)
		else:
			_rest_avoidance()
		return
	if is_holding():
		_body.velocity = Vector3.ZERO
		agent.velocity = Vector3.ZERO
		_rest_avoidance()
		_reset_window()
		return
	# JUG-083: se arrima para dejar pasar a otro que también andaba (`give_way`) y luego sigue.
	if _sidestep.is_finite():
		_step_aside(delta)
		_reset_window()
		_stall_time = 0.0
		return

	var position := _body.global_position
	# JUG-072: en otra planta (justo encima o debajo) no se ha llegado.
	var remaining := GroundMath.reach_distance(position, target)
	if remaining <= _arrive_distance:
		_finish(OrderOutcome.Kind.ARRIVED)
		return
	if _waypoints.is_empty() and remaining <= SETTLE_DISTANCE and GroundMath.flat(_body.velocity).length() < SETTLE_SPEED:
		_settle_time += delta
		if _settle_time >= SETTLE_SECONDS:
			_finish(OrderOutcome.Kind.ARRIVED)
			return
	else:
		_settle_time = 0.0
	if not _waypoints.is_empty() and GroundMath.reach_distance(position, _waypoints[0]) <= WAYPOINT_REACH:
		_waypoints.remove_at(0)
		_set_agent_target(_waypoints[0] if not _waypoints.is_empty() else target)
	if _try_vault(position):
		_step_vault(delta)
		return

	_stall_time += delta
	if _stall_time >= STALL_SECONDS:
		var now_remaining := _remaining_path_length()
		# Se acumula mientras ronda el destino (sale y entra del radio al esquivar), no seguido.
		if remaining <= CROWDED_ARRIVE_DISTANCE * 2.0 and _arrive_distance > PRECISE_ARRIVE_DISTANCE:
			_crowded_time += _stall_time
			if _crowded_time >= CROWDED_SECONDS and remaining <= CROWDED_ARRIVE_DISTANCE and _destination_taken(target):
				_finish(OrderOutcome.Kind.ARRIVED)
				return
		if _stall_remaining - now_remaining < STALL_PROGRESS and remaining > SETTLE_DISTANCE:
			_try_detour(GroundMath.flat_distance(position, _stall_position) < STUCK_REPATH_DISTANCE and remaining > STUCK_REPATH_MIN_REMAINING)
		else:
			_tighten_path(false)
		_stall_time = 0.0
		_stall_remaining = _remaining_path_length()
		_stall_position = position

	var next_position := agent.get_next_path_position()
	_window_best_remaining = minf(_window_best_remaining, _remaining_path_length())
	_window_time += delta
	if _window_time >= STUCK_WINDOW:
		if _window_start_remaining - _window_best_remaining < MIN_PROGRESS:
			_finish(OrderOutcome.Kind.BLOCKED)
			return
		_reset_window()

	var direction := GroundMath.flat(next_position - position)
	if direction.length() < 0.01:
		direction = GroundMath.flat(target - position)
	direction = _with_lane(direction.normalized(), position)
	var pace := minf(SPRINT_SPEED if catch_up else _speed * interval_pace, pace_limit) * concussion_factor
	if weapon != null:
		pace = minf(pace, weapon.movement_speed_limit())
	agent.max_speed = pace
	if not inertia_enabled:
		# La evitación devuelve la velocidad segura en velocity_computed.
		agent.velocity = direction * pace * clampf(remaining / SLOWDOWN_DISTANCE, MIN_SPEED_FACTOR, 1.0)
		return
	var speed := minf(pace, _braking_speed(position, remaining, pace))
	var current := GroundMath.flat(_body.velocity)
	# Al paso se gira y se para casi en el acto; los dos frenos pesan con la velocidad que lleva
	# (nada parado, del todo esprintando) y con la que pide la orden.
	var momentum := clampf(maxf(current.length(), pace) / SPRINT_SPEED, 0.0, 1.0) * clampf(current.length() / MOVE_SPEED, 0.0, 1.0)
	if current.length() > MIN_TURN_SPEED:
		var turn := clampf(current.normalized().angle_to(direction) / (PI / 2.0), 0.0, 1.0)
		speed *= lerpf(1.0, TURN_SPEED_FACTOR, turn * momentum)
	_wanted_direction = direction
	if pace > MOVE_SPEED and not face_backward and not (heading.is_finite() and not heading.is_zero_approx()):
		var facing := Vector3(-sin(_body.rotation.y), 0.0, -cos(_body.rotation.y))
		var off := rad_to_deg(facing.angle_to(direction)) - FACING_FREE_DEGREES
		speed *= lerpf(1.0, FACING_SPEED_FACTOR, clampf(off / 90.0, 0.0, 1.0))
	# La evitación devuelve la velocidad segura en velocity_computed.
	agent.velocity = direction * speed
	# D169: a menos de target_desired_distance el agente da la navegación por terminada y la
	# evitación devuelve cero; el último tramo hasta el destino exacto va sin ella.
	if _driving_direct():
		_drive(agent.velocity)


## D169: lo más rápido que puede ir para llegar al destino a ARRIVE_SPEED y a cada punto de
## paso a la velocidad que permite el giro que hay en él, frenando con BRAKE_MARGIN de
## DECELERATION. Las distancias por los puntos de paso son en línea recta.
func _braking_speed(position: Vector3, remaining: float, pace: float) -> float:
	var brake := 2.0 * DECELERATION * BRAKE_MARGIN
	if _waypoints.is_empty():
		return maxf(sqrt(brake * maxf(remaining - _arrive_distance, 0.0)), ARRIVE_SPEED)
	var points: Array[Vector3] = [position]
	points.append_array(_waypoints)
	points.append(target)
	var best := INF
	var travelled := 0.0
	for i in range(1, points.size()):
		travelled += GroundMath.flat_distance(points[i - 1], points[i])
		var allowed := ARRIVE_SPEED
		var margin := _arrive_distance
		if i < points.size() - 1:
			var into := GroundMath.flat(points[i] - points[i - 1])
			var out := GroundMath.flat(points[i + 1] - points[i])
			var corner := 0.0 if into.length() < 0.01 or out.length() < 0.01 else into.angle_to(out)
			allowed = maxf(pace * lerpf(1.0, TURN_SPEED_FACTOR, clampf(corner / (PI / 2.0), 0.0, 1.0)), ARRIVE_SPEED)
			margin = WAYPOINT_REACH
		best = minf(best, sqrt(allowed * allowed + brake * maxf(travelled - margin, 0.0)))
	return best


## D140: la dirección de la ruta más un desvío de lado hacia `lane_offset` (LANE_GAIN por metro,
## como mucho MAX_LANE_TURN), si por ese lado hay suelo transitable.
func _with_lane(direction: Vector3, position: Vector3) -> Vector3:
	if lane_offset.is_zero_approx():
		return direction
	var side := lane_offset - direction * lane_offset.dot(direction)
	if side.length() < 0.05:
		return direction
	var probe := position + side.normalized() * LANE_PROBE
	var ground := NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), probe)
	if GroundMath.flat_distance(ground, probe) > LANE_PROBE_TOLERANCE:
		return direction
	return (direction + side.normalized() * minf(side.length() * LANE_GAIN, MAX_LANE_TURN)).normalized()


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if _vault != null or not is_moving or is_holding():
		return
	if not inertia_enabled:
		_body.velocity = GroundMath.flat(safe_velocity)
		if heading.is_finite() and not heading.is_zero_approx():
			_body.rotation.y = GroundMath.yaw_toward(heading)
		elif _body.velocity.length() > MIN_TURN_SPEED:
			_body.rotation.y = GroundMath.yaw_toward(-_body.velocity if face_backward else _body.velocity)
		_body.move_and_slide()
		return
	if _driving_direct():
		return
	_drive(safe_velocity)


## D169/JUG-015: último tramo sin evitación, con navegación terminada, entrando al
## puesto exacto o completando un punto de paso. _drive conserva colisión y espacio personal.
func _driving_direct() -> bool:
	if agent.is_navigation_finished():
		return true
	# Un rodeo corto también necesita completar su apoyo: RVO puede dejarlo
	# parado a 0,65 m del punto, aunque el cuerpo y su espacio personal caben.
	if not _waypoints.is_empty() and GroundMath.reach_distance(_body.global_position, _waypoints[0]) <= SLOT_APPROACH:
		return true
	return _arrive_distance <= PRECISE_ARRIVE_DISTANCE and _waypoints.is_empty() \
		and GroundMath.reach_distance(_body.global_position, target) <= SLOT_APPROACH


func _drive(wanted_velocity: Vector3) -> void:
	var delta := get_physics_process_delta_time()
	_body.velocity = _keep_personal_space(accelerated(GroundMath.flat(_body.velocity), GroundMath.flat(wanted_velocity), delta), delta)
	if heading.is_finite() and not heading.is_zero_approx():
		_turn_toward(heading, delta)
	elif _body.velocity.length() > MIN_TURN_SPEED:
		_turn_toward(-_body.velocity if face_backward else _body.velocity, delta)
	elif not _wanted_direction.is_zero_approx():
		# Casi parado: pivota en el sitio hacia donde quiere ir.
		_turn_toward(-_wanted_direction if face_backward else _wanted_direction, delta)
	_body.move_and_slide()


## JUG-043 (D227): quieto, también para la evitación. Sin esto, RVO sigue calculándole a un
## soldado parado una velocidad de esquive que el cuerpo nunca sigue, y los que vienen hacia
## él la toman por real: se frenan del todo frente a un compañero inmóvil a 2,5 m.
func _rest_avoidance() -> void:
	if agent.avoidance_enabled:
		agent.set_velocity_forced(Vector3.ZERO)


## D171: un paso de la frenada. Levantarse, inclinarse o recoger el fusil (`held`) la cortan.
func _brake(delta: float) -> void:
	var current := GroundMath.flat(_body.velocity)
	var speed := move_toward(current.length(), 0.0, DECELERATION * delta)
	if held or speed < BRAKE_END_SPEED:
		_end_braking()
		return
	_body.velocity = _keep_personal_space(current.normalized() * speed, delta)
	agent.velocity = _body.velocity
	_body.move_and_slide()


func _end_braking() -> void:
	if not _braking:
		return
	_braking = false
	_body.velocity = Vector3.ZERO
	agent.velocity = Vector3.ZERO


## D169: `velocity` sin la parte que en este paso lo dejaría a menos de PERSONAL_SPACE de un
## compañero capaz.
func _keep_personal_space(velocity: Vector3, delta: float) -> Vector3:
	if velocity.is_zero_approx():
		return velocity
	if _personal_query == null:
		_personal_shape = SphereShape3D.new()
		_personal_query = PhysicsShapeQueryParameters3D.new()
		_personal_query.shape = _personal_shape
		_personal_query.collision_mask = UNITS_LAYER
		_personal_query.exclude = [_body.get_rid()]
	var radius := PERSONAL_SPACE + SPACE_SKIN + velocity.length() * delta
	if _personal_shape.radius != radius:
		_personal_shape.radius = radius
	_personal_query.transform = Transform3D(Basis.IDENTITY, _body.global_position)
	for hit in _body.get_world_3d().direct_space_state.intersect_shape(_personal_query, 8):
		var other := hit["collider"] as Soldier
		if other == null or not other.is_capable():
			continue
		var offset := GroundMath.flat(other.global_position - _body.global_position)
		var distance := offset.length()
		if distance < 0.01:
			continue
		var toward := offset / distance
		var closing := velocity.dot(toward)
		# Lo que puede acercarse en este paso sin entrar en su espacio (nada si ya está dentro).
		var allowed := maxf(distance - PERSONAL_SPACE - SPACE_SKIN, 0.0) / delta
		if closing > allowed:
			velocity -= toward * (closing - allowed)
	return velocity


## D169: de `current` hacia `wanted` en `delta` s con la inercia del cuerpo: a lo largo de la
## marcha, ACCELERATION o DECELERATION; de lado, LATERAL_ACCELERATION. Desde parado, en línea
## recta.
static func accelerated(current: Vector3, wanted: Vector3, delta: float) -> Vector3:
	var speed := current.length()
	if speed < 0.05:
		return current.move_toward(wanted, ACCELERATION * delta)
	var forward := current / speed
	var along := wanted.dot(forward)
	var lateral := wanted - forward * along
	var rate := ACCELERATION if along > speed else DECELERATION
	return forward * move_toward(speed, along, rate * delta) + Vector3.ZERO.move_toward(lateral, LATERAL_ACCELERATION * delta)


## JUG-065 (D249): el agente va a `point`; saltando obstáculos (capa VaultLink.NAV_LAYER) sólo
## si la ruta con salto ahorra VAULT_MIN_SAVING o más frente a la ruta sin salto.
func _set_agent_target(point: Vector3) -> void:
	var walk_layers := agent.navigation_layers & ~VaultLink.NAV_LAYER & ~MinefieldService.NAV_LAYER
	var map := agent.get_navigation_map()
	# JUG-174 (D381): por un campo minado marcado solo si la orden del jugador lleva dentro de él.
	if _mines_allowed and MinefieldService.is_minefield_point(map, point):
		walk_layers |= MinefieldService.NAV_LAYER
	var vault_layers := walk_layers | VaultLink.NAV_LAYER
	var query := NavigationPathQueryParameters3D.new()
	query.map = map
	query.start_position = _body.global_position
	query.target_position = point
	query.navigation_layers = vault_layers
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	var layers := vault_layers
	if result.path_types.has(NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK):
		# JUG-174 (D380): una alambrada pide ahorrar más que un salto.
		var needed := VAULT_MIN_SAVING
		for i in result.path_types.size():
			if result.path_types[i] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK and i < result.path_owner_ids.size():
				var link := instance_from_id(result.path_owner_ids[i]) as VaultLink
				if link != null:
					needed = maxf(needed, link.min_saving)
		var with_vault := _path_length(result.path)
		var vault_gap := result.path[result.path.size() - 1].distance_to(point) if not result.path.is_empty() else INF
		query.navigation_layers = walk_layers
		NavigationServer3D.query_path(query, result)
		# JUG-176: sin saltar ni trepar puede no llegar (un pozo sin rampa): esa ruta acaba antes y no vale.
		var walk_gap := result.path[result.path.size() - 1].distance_to(point) if not result.path.is_empty() else INF
		if not result.path.is_empty() and walk_gap <= vault_gap + UNREACHED_MARGIN and _path_length(result.path) - with_vault < needed:
			layers = walk_layers
	agent.navigation_layers = layers
	agent.target_position = point


static func _path_length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


## JUG-065 (D249): si el tramo de la ruta al que va es un VaultLink y ya está delante del
## obstáculo, a VAULT_TAKEOFF de su cara y frente a él, empieza el salto. Lo busca en
## el punto al que va y en el anterior: el agente pasa al siguiente punto a path_desired_distance
## del inicio del enlace.
func _try_vault(position: Vector3) -> bool:
	var result := agent.get_current_navigation_result()
	if result == null:
		return false
	var path := result.path
	var types := result.path_types
	var owners := result.path_owner_ids
	var index := agent.get_current_navigation_path_index()
	for i in [index - 1, index]:
		if i < 0 or i + 1 >= path.size() or i >= types.size() or i >= owners.size():
			continue
		if types[i] != NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK:
			continue
		var link := instance_from_id(owners[i]) as VaultLink
		if link == null or not is_instance_valid(link):
			continue
		var direction := link.normal if link.normal.dot(GroundMath.flat(path[i + 1] - path[i])) >= 0.0 else -link.normal
		var ahead := link.ahead_of(position, direction)
		var half_depth := link.obstacle_depth * 0.5
		# Delante de la cara cercana (si sale pegado a ella, salta igual desde ahí) y frente al
		# obstáculo o casi: salta recto, aunque la evitación lo haya apartado del enlace.
		var slow := GroundMath.flat(_body.velocity).length() < VAULT_LATE_SPEED
		var reach := VAULT_TAKEOFF_LATE if slow else VAULT_TAKEOFF
		if ahead > half_depth + reach or ahead <= half_depth or link.span_shift(position).length() > VAULT_SIDE_REACH:
			continue
		_begin_vault(link, direction, position, ahead)
		return true
	return false


func _begin_vault(link: VaultLink, direction: Vector3, position: Vector3, ahead: float) -> void:
	_vault = link
	_vault_elapsed = 0.0
	_vault_start = position
	_vault_direction = direction
	_vault_shift = link.span_shift(position)
	_vault_near = ahead - link.obstacle_depth * 0.5
	_vault_depth = link.obstacle_depth
	_vault_seconds = link.crossing_seconds if link.crossing_seconds > 0.0 else VAULT_SECONDS
	var total := _vault_near + _vault_depth + VAULT_LANDING
	# Diferencia de altura del suelo entre los dos lados (en llano, 0), del navmesh.
	var map := agent.get_navigation_map()
	var landing := position + _vault_shift + direction * total
	_vault_rise = NavigationServer3D.map_get_closest_point(map, landing).y \
		- NavigationServer3D.map_get_closest_point(map, position).y
	# JUG-176: hasta el borde de la trinchera (subiendo, antes de la línea media; bajando, después).
	_vault_rim_along = ahead - link.rim_back if _vault_rise >= 0.0 else ahead + link.rim_back
	_braking = false
	_body.velocity = direction * total / _vault_seconds
	_rest_avoidance()


## Un paso del salto: el cuerpo, sin colisión, de donde despegó a VAULT_LANDING tras la cara
## lejana, sobre cada cara en el momento del clip (VAULT_NEAR_TIME, VAULT_FAR_TIME); entre ellos,
## a paso constante.
func _step_vault(delta: float) -> void:
	_vault_elapsed += delta
	var t := vault_progress()
	var along: float
	var lift := t
	if _vault.crossing_seconds > 0.0 and _vault.rim_back >= 0.0:
		# JUG-176: trepar: sube pegado a la pared y pasa el borde ya arriba; bajando, baja pasado el borde.
		var total := _vault_near + _vault_depth + VAULT_LANDING
		var rim := clampf(_vault_rim_along, 0.0, total)
		if _vault_rise >= 0.0:
			along = rim * minf(t / CLIMB_RIM_TIME, 1.0) + (total - rim) * maxf(0.0, (t - CLIMB_RIM_TIME) / (1.0 - CLIMB_RIM_TIME))
			lift = smoothstep(0.1, CLIMB_RIM_TIME, t)
		else:
			along = total * t
			var at_rim := rim / maxf(total, 0.01)
			lift = smoothstep(at_rim, minf(1.0, at_rim + 0.3), t)
	elif _vault.crossing_seconds > 0.0:
		# JUG-174: la alambrada se cruza a paso constante (enganchándose, despacio).
		along = (_vault_near + _vault_depth + VAULT_LANDING) * t
	elif t <= VAULT_NEAR_TIME:
		along = _vault_near * t / VAULT_NEAR_TIME
	elif t <= VAULT_FAR_TIME:
		along = _vault_near + _vault_depth * (t - VAULT_NEAR_TIME) / (VAULT_FAR_TIME - VAULT_NEAR_TIME)
	else:
		along = _vault_near + _vault_depth + VAULT_LANDING * (t - VAULT_FAR_TIME) / (1.0 - VAULT_FAR_TIME)
	var point := _vault_start + _vault_direction * along + _vault_shift * minf(t / VAULT_NEAR_TIME, 1.0)
	point.y = _vault_start.y + _vault_rise * lift
	_body.global_position = point
	_turn_toward(_vault_direction, delta)
	agent.velocity = Vector3.ZERO
	if t >= 1.0:
		_end_vault()


func _end_vault() -> void:
	if _vault != null and _vault.crossing_seconds > 0.0:
		wire_crossings_done += 1
	else:
		vaults_done += 1
	_vault = null
	_vault_elapsed = 0.0
	_body.velocity = _vault_direction * minf(_speed, MOVE_SPEED) if is_moving else Vector3.ZERO
	agent.velocity = _body.velocity
	if is_moving:
		_reset_window()


## D169: giro máximo del cuerpo (rad/s) a la velocidad `speed`.
static func turn_rate(speed: float) -> float:
	return deg_to_rad(lerpf(TURN_RATE_STILL, TURN_RATE_SPRINT, clampf(speed / SPRINT_SPEED, 0.0, 1.0)))


func _turn_toward(direction: Vector3, delta: float) -> void:
	var wanted := GroundMath.yaw_toward(direction)
	_body.rotation.y = rotate_toward(_body.rotation.y, wanted, turn_rate(_body.velocity.length()) * delta)


## Si un soldado quieto le tapa el paso, rodearlo por un costado. Solo lo hace MAX_DETOURS veces
## por orden. JUG-033 (D215): cada costado pasa por detrás de él y, si es navegable, por delante;
## vale si la ruta del navmesh desde ahí hasta el siguiente punto de la marcha no vuelve a pasar a
## menos de PERSONAL_SPACE de él (o de lo que dista de él ese punto, si está más cerca), y de los
## que valen, el más corto. Junto a una esquina, el punto de delante cae en el margen del obstáculo
## y el lado contrario a la ruta lo dejaba al otro lado. Si ninguno vale, como D130: el primer
## costado con los dos puntos navegables.
## JUG-074 (D263): ciñe (o deja como estaba) el paso de un punto de la ruta al siguiente.
func _tighten_path(tight: bool) -> void:
	if agent == null:
		return
	if tight and _normal_path_desired < 0.0:
		_normal_path_desired = agent.path_desired_distance
		agent.path_desired_distance = STUCK_PATH_DESIRED
	elif not tight and _normal_path_desired >= 0.0:
		agent.path_desired_distance = _normal_path_desired
		_normal_path_desired = -1.0


func _try_detour(stuck: bool = false) -> void:
	var position := _body.global_position
	var ahead := GroundMath.flat(agent.get_next_path_position() - position)
	if ahead.length() < 0.01:
		ahead = GroundMath.flat(target - position)
	ahead = ahead.normalized()
	var blocker := _stationary_unit_near(position, ahead)
	if blocker == null:
		# JUG-074 (D262): nadie delante y sin avanzar: el agente dio por pasada una esquina de la
		# ruta (a path_desired_distance) y empuja en diagonal contra lo que la forma (el pie de una
		# barandilla). Ruta nueva desde donde está: vuelve a doblar la esquina.
		# Solo clavado (no al ir despacio, frenando o girando: lo hacía más lento).
		if stuck:
			_tighten_path(true)
			_set_agent_target(_waypoints[0] if not _waypoints.is_empty() else target)
		return
	if _detours_left <= 0:
		# JUG-075: sin rodeos que gastar, que se arrime él.
		_ask_give_way(blocker, position, ahead)
		return
	var offset := GroundMath.flat(blocker.global_position - position)
	var lateral := offset - ahead * offset.dot(ahead)
	lateral = lateral.normalized() if lateral.length() > 0.01 else Vector3(-ahead.z, 0.0, ahead.x)
	var next_goal: Vector3 = _waypoints[0] if not _waypoints.is_empty() else target
	var clearance := minf(PERSONAL_SPACE, GroundMath.flat_distance(next_goal, blocker.global_position))
	var best_cost := INF
	var best_points: Array[Vector3] = []
	var fallback: Array[Vector3] = []
	for side: Vector3 in [lateral, -lateral]:
		# Primero al costado por detrás y luego por delante: en línea recta hacia un punto
		# del otro lado pasaría por encima de él.
		var behind := _navigable(blocker.global_position + side * DETOUR_CLEARANCE - ahead * DETOUR_AHEAD, position.y)
		if not behind.is_finite():
			continue
		var beyond := _navigable(blocker.global_position + side * DETOUR_CLEARANCE + ahead * DETOUR_AHEAD, position.y)
		var points: Array[Vector3] = [behind]
		if beyond.is_finite():
			points.append(beyond)
			if fallback.is_empty():
				fallback = points
		var cost := _detour_cost(position, points, next_goal, blocker.global_position, clearance)
		if cost < best_cost:
			best_cost = cost
			best_points = points
	if best_points.is_empty():
		best_points = fallback
	if best_points.is_empty():
		# JUG-075 (D259): no cabe por ningún lado: que se arrime él (sin gastar un rodeo).
		_ask_give_way(blocker, position, ahead)
		return
	if not best_points.is_empty():
		_detours_left -= 1
		for i in range(best_points.size() - 1, -1, -1):
			_waypoints.insert(0, best_points[i])
		_set_agent_target(best_points[0])


func _ask_give_way(blocker: CharacterBody3D, position: Vector3, ahead: Vector3) -> void:
	var other := blocker as Soldier
	if other != null and other.is_capable() and not other.posture.is_prone():
		var me := _body as Soldier
		# JUG-084 (D271): si se aparta, espera a que acabe sin darse por bloqueado.
		if other.locomotion.give_way(position, ahead, me.entity_id if me != null else ""):
			_reset_window()


## JUG-075 (D259): un compañero en `from`, que va hacia `ahead`, no puede rodearlo. Si está quieto
## (sin orden, sin frenar ni saltar), se arrima a un costado: al punto del navmesh (de los
## GIVE_WAY_STEPS a cada lado) que más lo aparta de la línea de marcha del otro, si lo aparta
## GIVE_WAY_GAIN o más. No cambia su orden ni su destino. Devuelve si se aparta.
## JUG-077: se está arrimando a un lado para dejar pasar a un compañero (`give_way`).
func is_giving_way() -> bool:
	return _sidestep.is_finite()


func give_way(from: Vector3, ahead: Vector3, requester_id: String = "") -> bool:
	if _braking or _vault != null or held or _sidestep.is_finite():
		return false
	# JUG-083: los dos andando y clavados uno frente al otro (la evitación los bloquea a los dos al pie
	# de una escalera, PRC-02 casa 7): cede el de ID mayor; se arrima sin dejar su orden. Antes solo
	# cedía uno quieto y se quedaban así hasta que el despeje se rendía.
	if is_moving:
		var me := _body as Soldier
		if requester_id.is_empty() or me == null or me.entity_id < requester_id \
				or GroundMath.flat(_body.velocity).length() >= STALL_SPEED:
			return false
	var position := _body.global_position
	var offset := GroundMath.flat(position - from)
	var lateral := offset - ahead * offset.dot(ahead)
	var current := lateral.length()
	var side := lateral / current if current > 0.01 else Vector3(-ahead.z, 0.0, ahead.x)
	var best := Vector3.INF
	var best_gap := current + GIVE_WAY_GAIN
	for direction: Vector3 in [side, -side]:
		for step in GIVE_WAY_STEPS:
			var point := _navigable(position + direction * step, position.y)
			if not point.is_finite():
				continue
			var off := GroundMath.flat(point - from)
			var gap := (off - ahead * off.dot(ahead)).length()
			if gap > best_gap:
				best_gap = gap
				best = point
	if not best.is_finite():
		# JUG-083: andando y sin hueco a los lados (una escalera de una plaza, de frente): retrocede
		# por donde vino hasta salir de la línea del otro y luego sigue.
		if not is_moving:
			way_blocked.emit(from, ahead, requester_id)
			# GiveWayService le da la orden de retirarse en el acto (ya anda) o no.
			return is_moving
		var back := back_off_point(position, from, ahead)
		if not back.is_finite():
			return false
		_waypoints.insert(0, back)
		_set_agent_target(back)
		_reset_window()
		gave_way += 1
		return true
	_sidestep = best
	_sidestep_time = 0.0
	gave_way += 1
	return true


## JUG-083: punto del navmesh hacia donde va el otro (`ahead`, desde `from`), a BACK_OFF_DISTANCES
## y como mucho BACK_OFF_LATERALS a un lado, que quede a DETOUR_CLEARANCE o más de su línea y al que
## se llega andando poco (BACK_OFF_MAX_PATH); en otra altura si hace falta (escaleras). INF si no hay.
func back_off_point(position: Vector3, from: Vector3, ahead: Vector3) -> Vector3:
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	var map := agent.get_navigation_map()
	for distance: float in BACK_OFF_DISTANCES:
		for lateral: float in BACK_OFF_LATERALS:
			var wanted := position + ahead * distance + side * lateral
			for rise: float in BACK_OFF_RISES:
				var point := _navigable(wanted, position.y + rise)
				if not point.is_finite():
					continue
				var off := GroundMath.flat(point - from)
				if off.dot(ahead) <= 0.0 or (off - ahead * off.dot(ahead)).length() < DETOUR_CLEARANCE:
					break
				var path := NavigationServer3D.map_get_path(map, position, point, true, agent.navigation_layers & ~VaultLink.NAV_LAYER)
				var length := 0.0
				for i in range(1, path.size()):
					length += path[i - 1].distance_to(path[i])
				if not path.is_empty() and path[path.size() - 1].distance_to(point) < 0.2 and length <= BACK_OFF_MAX_PATH:
					return point
				break
	return Vector3.INF


## JUG-075: un paso del arrimarse (sin orden: el cuerpo se desliza despacio hasta el sitio).
func _step_aside(delta: float) -> void:
	_sidestep_time += delta
	var offset := GroundMath.flat(_sidestep - _body.global_position)
	if offset.length() <= 0.05 or _sidestep_time >= GIVE_WAY_SECONDS or held:
		_sidestep = Vector3.INF
		_body.velocity = Vector3.ZERO
		agent.velocity = Vector3.ZERO
		_rest_avoidance()
		return
	_body.velocity = offset.normalized() * minf(GIVE_WAY_SPEED, offset.length() / delta)
	_body.move_and_slide()
	_rest_avoidance()


## Metros por el navmesh de `from` a `goal` pasando por `points`, o INF si no hay ruta o si desde
## el primer punto pasa a menos de `clearance` de `avoid` (el compañero que rodea).
func _detour_cost(from: Vector3, points: Array[Vector3], goal: Vector3, avoid: Vector3, clearance: float) -> float:
	var map := agent.get_navigation_map()
	var total := GroundMath.flat_distance(from, points[0])
	var stops: Array[Vector3] = points.duplicate()
	stops.append(goal)
	for i in range(1, stops.size()):
		var path := NavigationServer3D.map_get_path(map, stops[i - 1], stops[i], true, agent.navigation_layers)
		if path.is_empty():
			return INF
		var previous := stops[i - 1]
		for corner in path:
			var closest := Geometry3D.get_closest_point_to_segment(GroundMath.flat(avoid), GroundMath.flat(previous),
				GroundMath.flat(corner))
			# Un poco de margen: el último tramo acaba justo a `clearance` cuando la limita el destino.
			if closest.distance_to(GroundMath.flat(avoid)) < clearance - 0.01:
				return INF
			total += GroundMath.flat_distance(previous, corner)
			previous = corner
	return total


## El punto del navmesh más cercano a `wanted` (a la altura `height`), o INF si queda lejos.
func _navigable(wanted: Vector3, height: float) -> Vector3:
	wanted.y = height
	var point := NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), wanted)
	return point if GroundMath.flat_distance(point, wanted) <= DETOUR_NAVMESH_TOLERANCE else Vector3.INF


## El soldado quieto más cercano a menos de DETOUR_SEARCH_RADIUS que tapa el paso hacia `ahead`
## (delante y a menos de DETOUR_CLEARANCE de la línea de marcha), o null. JUG-033 (D215): uno al
## lado o detrás no tapa nada; rodearlo lo mandaba hacia atrás, pegado a él.
## Si un soldado quieto (otro) está a menos de CROWDED_TAKEN_RADIUS de `destination`.
func _destination_taken(destination: Vector3) -> bool:
	var shape := SphereShape3D.new()
	shape.radius = CROWDED_TAKEN_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, destination + Vector3.UP * 0.9)
	query.collision_mask = UNITS_LAYER
	query.exclude = [_body.get_rid()]
	for hit in _body.get_world_3d().direct_space_state.intersect_shape(query, 4):
		var other := hit["collider"] as CharacterBody3D
		if other != null and GroundMath.flat(other.velocity).length() < STALL_SPEED:
			return true
	return false


func _stationary_unit_near(position: Vector3, ahead: Vector3) -> CharacterBody3D:
	var shape := SphereShape3D.new()
	shape.radius = DETOUR_SEARCH_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, position)
	query.collision_mask = UNITS_LAYER
	query.exclude = [_body.get_rid()]
	var best: CharacterBody3D = null
	var best_distance := INF
	for hit in _body.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var other := hit["collider"] as CharacterBody3D
		if other == null or GroundMath.flat(other.velocity).length() >= STALL_SPEED:
			continue
		var offset := GroundMath.flat(other.global_position - position)
		var along := offset.dot(ahead)
		if along <= 0.0 or (offset - ahead * along).length() >= DETOUR_CLEARANCE:
			continue
		var distance := GroundMath.flat_distance(other.global_position, position)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best


func _finish(outcome: OrderOutcome.Kind, brake: bool = false) -> void:
	_tighten_path(false)
	# Publicar el estado físico antes de avisar: los oyentes pueden cancelar o dar otra orden.
	_braking = brake and inertia_enabled and GroundMath.flat(_body.velocity).length() > BRAKE_END_SPEED
	is_moving = false
	gait = Gait.RUN
	catch_up = false
	interval_pace = 1.0
	lane_offset = Vector3.ZERO
	wait_turn = false
	_body.velocity = GroundMath.flat(_body.velocity) if _braking else Vector3.ZERO
	agent.velocity = _body.velocity
	agent.target_position = _body.global_position
	move_finished.emit(outcome)


func _reset_window() -> void:
	_window_time = 0.0
	_settle_time = 0.0
	_stall_time = 0.0
	_window_start_remaining = _remaining_path_length()
	_stall_remaining = _window_start_remaining
	_stall_position = _body.global_position if _body != null else Vector3.INF
	_window_best_remaining = _window_start_remaining


## Una ruta nueva (la primera, o recalculada al salirse) cambia la medida: lo ya avanzado en
## la ventana se conserva, sin reiniciar el tiempo. Así, recalcular en cada frame sin
## acercarse acaba en bloqueo igual que quedarse quieto.
func _on_path_changed() -> void:
	if not is_moving:
		return
	var earned := maxf(_window_start_remaining - _window_best_remaining, 0.0)
	_window_best_remaining = _remaining_path_length()
	_window_start_remaining = _window_best_remaining + earned
	_stall_remaining = _window_best_remaining


## Metros de ruta que quedan hasta el destino (0 sin orden de moverse).
func remaining_path_length() -> float:
	return _remaining_path_length() if is_moving else 0.0


## Longitud de lo que queda de la ruta desde la posición actual. Sin ruta todavía (justo
## tras la orden), la distancia en línea recta.
func _remaining_path_length() -> float:
	var position := _body.global_position
	var path := agent.get_current_navigation_path()
	var index := agent.get_current_navigation_path_index()
	if path.is_empty() or index < 0 or index >= path.size():
		return GroundMath.reach_distance(position, target)
	var length := GroundMath.reach_distance(position, path[index])
	for i in range(index, path.size() - 1):
		length += GroundMath.reach_distance(path[i], path[i + 1])
	return length

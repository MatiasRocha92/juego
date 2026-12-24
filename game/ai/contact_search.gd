class_name ContactSearch
extends Node

## Avance cauteloso hacia el último contacto (D099). Tras cada barrido, un soldado sin
## órdenes que lleva QUIET_SECONDS sin ver a nadie a quien pueda disparar y sin estar
## suprimido, y que sabe dónde fue el último contacto (ThreatMemory: visto, oído o señalado),
## da un paso hacia él: a un puesto libre que lo acerque y que proteja de ese lado, con un
## TAKE_COVER propio al paso; sin puesto válido, un paso corto al descubierto (MOVE propio).
## En cada puesto espera PAUSE_SECONDS antes del siguiente. Si queda suprimido durante un
## paso, o ve a alguien en un paso al descubierto, se detiene (STOP propio) y decide
## AutonomousCover; un paso a un puesto sigue aunque vea a alguien, porque ya va a cubierto.
## Cerca del contacto lo da por revisado y lo borra. Un paso bloqueado termina el avance
## hasta que haya otro contacto.
## Solo usa la memoria del soldado. Respeta `enabled` y `disabled_factions` de
## AutonomousCover: lo apagan las mismas pruebas.
## No da pasos mientras sabe de un compañero caído sin estabilizar a menos de 50 m
## (CasualtyCare.knows_casualty_near, D102): no se deja atrás a los heridos.

const QUIET_SECONDS: float = 8.0
const PAUSE_SECONDS: float = 4.0
const ARRIVE_RADIUS: float = 10.0
const STEP_MIN: float = 3.0
const STEP_MAX: float = 20.0
## Sitios por fila de cada cara de cobertura que se consideran (D125).
const SITES_PER_SURFACE: int = 3
const MIN_PROGRESS: float = 4.0
## Producto mínimo entre la dirección que protege el puesto y la dirección al contacto.
const MIN_FACING: float = 0.3
const PATH_FACTOR: float = 1.5
const PATH_SLACK: float = 4.0
const MAX_PATH_CHECKS: int = 6
const OPEN_STEP: float = 12.0
## Si el navmesh da un punto más lejos que esto del pedido (dentro de un obstáculo o el mapa
## aún sin sincronizar), no se da el paso al descubierto.
const OPEN_STEP_TOLERANCE: float = 3.0
const MAX_PATH_END_ERROR: float = 0.5
const DESCRIBE_TEXT: String = "avanzando con cautela"

var enabled: bool = true
## Si está, se consulta antes de cada paso (D102). Lo asigna Lab.
var care: CasualtyCare
## Pasos empezados en total (pruebas y medidas).
var step_count: int = 0
## Pasos cortados por ver a alguien o quedar suprimido.
var stopped_count: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _cover: CoverService
var _cover_ai: AutonomousCover
var _peek: PeekController
var _clock: SimulationClock
var _map: RID
## entity_id → tick del último barrido en que vio a alguien, estaba suprimido o disparaba.
var _busy_tick: Dictionary = {}
## entity_id → tick en que terminó su último paso.
var _settled_tick: Dictionary = {}
## entity_id → true si el paso en curso va a un puesto, false si es al descubierto.
var _stepping: Dictionary = {}
## entity_id → tick del contacto cuyo paso se bloqueó: no se reintenta.
var _blocked_contact: Dictionary = {}


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, perception: PerceptionService,
		cover: CoverService, cover_ai: AutonomousCover, peek: PeekController, clock: SimulationClock) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_cover = cover
	_cover_ai = cover_ai
	_peek = peek
	_clock = clock
	perception.scanned.connect(_on_scanned)


func set_navigation_map(map: RID) -> void:
	_map = map


func register(soldier: Soldier) -> void:
	soldier.order_finished.connect(_on_order_finished)


func is_stepping(entity_id: String) -> bool:
	return _stepping.has(entity_id)


## «avanzando con cautela» mientras da un paso, o "".
func describe(entity_id: String) -> String:
	return DESCRIBE_TEXT if _stepping.has(entity_id) else ""


func _active_for(soldier: Soldier) -> bool:
	return enabled and _cover_ai.enabled and _map.is_valid() and soldier.is_capable() \
		and not soldier.faction_id in _cover_ai.disabled_factions


func _on_scanned(soldier: Soldier) -> void:
	if not _active_for(soldier):
		return
	var id := soldier.entity_id
	var now := _clock.tick
	var sees := _sees_shootable(soldier)
	var suppressed := soldier.suppression.is_suppressed()
	if sees or suppressed or soldier.fire_control.is_busy():
		_busy_tick[id] = now
	if _stepping.has(id):
		# Un paso a un puesto ya va a cubierto: verlo no lo corta (si no, la IA de cobertura lo
		# devolvía a su puesto anterior y no avanzaba nunca). Al descubierto, sí.
		var to_post: bool = _stepping[id]
		if (suppressed or sees and not to_post) and soldier.locomotion.is_moving:
			_stepping.erase(id)
			_settled_tick[id] = now
			stopped_count += 1
			var actor_ids: Array[String] = [id]
			_dispatcher.submit(_dispatcher.create_command(Command.Kind.STOP, Command.AUTONOMOUS_ISSUER_ID,
				soldier.faction_id, actor_ids))
		return
	if _dispatcher.has_player_order(id) or soldier.has_active_order() or soldier.locomotion.is_moving:
		return
	# JUG-077 (D264): quien defiende un edificio espera en su puesto a que entren; no sale a buscarlos.
	if soldier.watch_point.is_finite():
		return
	if care != null and care.knows_casualty_near(soldier):
		return
	if _peek != null and _peek.is_peeking(id):
		return
	var ticks := SimulationClock.TICKS_PER_SECOND
	if now - int(_busy_tick.get(id, 0)) < QUIET_SECONDS * ticks or now - int(_settled_tick.get(id, 0)) < PAUSE_SECONDS * ticks:
		return
	var memory := soldier.memory
	if not memory.has_contact(now) or _blocked_contact.get(id, -1) == memory.last_contact_tick:
		return
	if GroundMath.reach_distance(soldier.global_position, memory.last_contact_position) <= ARRIVE_RADIUS:
		memory.clear_contact()
		return
	_step(soldier, memory.last_contact_position)


## Ve a algún enemigo al que podría disparar. Ver a alguien sin línea de tiro (por encima de
## una pared, la cabeza tapada) no cuenta: si no, dos que se ven así no se movían nunca
## (RTS-009, combates 8 y 21 del campo).
func _sees_shootable(soldier: Soldier) -> bool:
	for record in soldier.memory.visible_records():
		var target := _registry.get_entity(record.entity_id) as Soldier
		if target != null and target.is_capable() and soldier.fire_control.attack_blocker(target).is_empty():
			return true
	return false


func _step(soldier: Soldier, target: Vector3) -> void:
	var actor_ids: Array[String] = [soldier.entity_id]
	var post := _best_post(soldier, target)
	var command: Command
	if post != null:
		var destination := NavigationServer3D.map_get_closest_point(_map, post.position)
		command = _dispatcher.create_command(Command.Kind.TAKE_COVER, Command.AUTONOMOUS_ISSUER_ID,
			soldier.faction_id, actor_ids, destination, post.candidate_id)
	else:
		var toward := GroundMath.flat(target - soldier.global_position)
		var length := minf(OPEN_STEP, toward.length() - ARRIVE_RADIUS * 0.5)
		var requested := soldier.global_position + toward.normalized() * length
		var point := NavigationServer3D.map_get_closest_point(_map, requested)
		if GroundMath.reach_distance(point, requested) > OPEN_STEP_TOLERANCE:
			_blocked_contact[soldier.entity_id] = soldier.memory.last_contact_tick
			return
		command = _dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID,
			soldier.faction_id, actor_ids, point)
	if _dispatcher.submit(command).accepted_actor_ids.is_empty():
		_blocked_contact[soldier.entity_id] = soldier.memory.last_contact_tick
		return
	_stepping[soldier.entity_id] = post != null
	step_count += 1


## El puesto libre que más lo acerca a `target`, a STEP_MIN–STEP_MAX, que protege de ese
## lado y con una ruta razonable; null si no hay.
func _best_post(soldier: Soldier, target: Vector3) -> CoverCandidate:
	var from := soldier.global_position
	var remaining := GroundMath.reach_distance(from, target)
	var options: Array[Array] = []
	# D125: en cada cara, los sitios más cercanos al objetivo.
	for candidate in _cover.candidates_near(from, STEP_MAX, target, SITES_PER_SURFACE):
		if not _cover.is_available(candidate, soldier.entity_id):
			continue
		var distance := GroundMath.reach_distance(candidate.position, from)
		if distance < STEP_MIN or distance > STEP_MAX:
			continue
		var progress := remaining - GroundMath.reach_distance(candidate.position, target)
		if progress < MIN_PROGRESS:
			continue
		var to_target := GroundMath.flat(target - candidate.position).normalized()
		if (-candidate.normal).dot(to_target) < MIN_FACING:
			continue
		options.append([progress, candidate])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for option in options.slice(0, MAX_PATH_CHECKS):
		var candidate: CoverCandidate = option[1]
		var destination := NavigationServer3D.map_get_closest_point(_map, candidate.position)
		var path := NavigationServer3D.map_get_path(_map, from, destination, true)
		if path.is_empty() or GroundMath.reach_distance(path[path.size() - 1], destination) > MAX_PATH_END_ERROR:
			continue
		if _path_length(path) <= GroundMath.reach_distance(from, destination) * PATH_FACTOR + PATH_SLACK:
			return candidate
	return null


static func _path_length(path: PackedVector3Array) -> float:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


func _on_order_finished(entity_id: String, outcome: OrderOutcome.Kind) -> void:
	if not _stepping.erase(entity_id):
		return
	_settled_tick[entity_id] = _clock.tick
	var soldier := _registry.get_entity(entity_id) as Soldier
	if soldier == null or not soldier.is_capable():
		return
	var memory := soldier.memory
	match outcome:
		OrderOutcome.Kind.ARRIVED:
			_cover_ai.set_anchor(entity_id, soldier.global_position)
			if not soldier.has_active_order():
				soldier.face(memory.last_contact_position - soldier.global_position)
			if GroundMath.reach_distance(soldier.global_position, memory.last_contact_position) <= ARRIVE_RADIUS:
				memory.clear_contact()
		OrderOutcome.Kind.BLOCKED:
			_blocked_contact[entity_id] = memory.last_contact_tick

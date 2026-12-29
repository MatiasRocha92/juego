class_name PerceptionService
extends Node

## Percepción visual de los soldados de una batalla (doc 03 §1). Cada soldado vivo barre a
## 5 Hz de media, escalonado para no concentrar barridos en el mismo tick. La fase inicial
## de cada uno se sortea y cada intervalo varía ±SCAN_JITTER_TICKS: con fases fijas por
## orden de registro, un bando reaccionaba siempre antes que el otro (la cadencia de tiro y
## el asomo se acompasan con el barrido) y ganaba casi todos los duelos simétricos (D065).
## El sorteo usa un RandomNumberGenerator con semilla: la misma semilla da los mismos
## barridos. Un enemigo se ve si está
## dentro del alcance y del campo de visión (o muy cerca) y un rayo desde los ojos llega a
## su pecho o su cabeza sin cruzar el escenario. Los rayos por tick tienen un presupuesto:
## lo que no cabe espera al tick siguiente. Con poca población basta recorrer la lista de
## soldados; antes de subirla hará falta un índice espacial.

signal scanned(observer: Soldier)

const SCAN_INTERVAL_TICKS: int = 12
const SCAN_JITTER_TICKS: int = 2
const DEFAULT_STAGGER_SEED: int = 20261020
const VIEW_RANGE: float = 60.0
const FIELD_OF_VIEW_DEGREES: float = 140.0
## A esta distancia se nota a un enemigo aunque esté a la espalda.
const AWARENESS_RADIUS: float = 6.0
const MAX_RAYS_PER_TICK: int = 48
const RAYS_PER_CANDIDATE: int = 2
const VISION_MASK: int = 1
## JUG-061: nubes de humo que tapan la vista (null: ninguna).
var smoke: SmokeService
## JUG-320: lo que tapa la vista sin chocar (las cortinas de los refugios): (desde, hasta) -> bool.
var screens: Array[Callable] = []

## Mayor número de rayos lanzados en un tick y barridos por soldado, para pruebas y medidas.
var peak_rays_per_tick: int = 0
var scans_by_observer: Dictionary = {}
var _clock: SimulationClock
var _soldiers: Array[Soldier] = []
var _next_scan_tick: Dictionary = {}
var _running: bool = false
var _rng := RandomNumberGenerator.new()
var _ray_query: PhysicsRayQueryParameters3D


func setup(clock: SimulationClock) -> void:
	_clock = clock


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	_next_scan_tick[soldier] = _soldiers.size() % SCAN_INTERVAL_TICKS
	soldier.tree_exiting.connect(func() -> void:
		_soldiers.erase(soldier)
		_next_scan_tick.erase(soldier))


## Empieza a barrer. El laboratorio lo llama cuando la batalla acepta órdenes, con el reloj
## ya en marcha: el escalonado se fija desde el tick actual, o todos barrerían a la vez
## (y desde entonces, siempre en el mismo tick, D062).
func start(stagger_seed: int = DEFAULT_STAGGER_SEED) -> void:
	_running = true
	restagger(stagger_seed)


## Vuelve a sortear la fase de cada soldado con `stagger_seed`. Las herramientas de medida
## lo llaman con una semilla por combate, para que el resultado no dependa de un sorteo.
func restagger(stagger_seed: int) -> void:
	_rng.seed = stagger_seed
	for soldier in _soldiers:
		_next_scan_tick[soldier] = _clock.tick + _rng.randi_range(1, SCAN_INTERVAL_TICKS)


func can_see(observer: Soldier, target: Soldier) -> bool:
	return _in_view(observer, target) and _has_sight(observer, target)


func _physics_process(_delta: float) -> void:
	if not _running:
		return
	var rays := 0
	for observer in _soldiers:
		# JUG-019: primero el tick (barato); las dos condiciones solo leen.
		if _clock.tick < _next_scan_tick[observer] or not observer.is_capable() or observer.is_aboard():
			continue
		var candidates := _candidates(observer)
		var cost := candidates.size() * RAYS_PER_CANDIDATE
		if rays > 0 and rays + cost > MAX_RAYS_PER_TICK:
			break
		rays += _scan(observer, candidates)
		_next_scan_tick[observer] = _clock.tick + SCAN_INTERVAL_TICKS \
			+ _rng.randi_range(-SCAN_JITTER_TICKS, SCAN_JITTER_TICKS)
		scans_by_observer[observer.entity_id] = scans_by_observer.get(observer.entity_id, 0) + 1
		scanned.emit(observer)
	peak_rays_per_tick = maxi(peak_rays_per_tick, rays)


## Enemigos dentro del alcance y del campo de visión. Los abatidos solo cuentan si el
## observador aún los recuerda: verlos caídos es lo que le permite olvidarlos.
## JUG-019: la posición y la mirada del observador se leen una vez por barrido (no cambian
## mientras se recorre la lista); el resultado es el mismo que con `_in_view` por candidato.
func _candidates(observer: Soldier) -> Array[Soldier]:
	var found: Array[Soldier] = []
	var faction := observer.faction_id
	var origin := observer.global_position
	var look := observer.get_look_direction()
	for target in _soldiers:
		if target.faction_id == faction or target.is_aboard():
			continue
		if not target.is_capable() and not observer.memory.has(target.entity_id):
			continue
		if _in_view_from(origin, look, target.global_position):
			found.append(target)
	return found


func _scan(observer: Soldier, candidates: Array[Soldier]) -> int:
	var seen: Dictionary = {}
	var rays := 0
	# JUG-019: los ojos del observador no cambian durante el barrido.
	var eye := observer.get_eye_point()
	var space := observer.get_world_3d().direct_space_state
	for target in candidates:
		# Pecho y, si está tapado, cabeza: un rayo por punto, como antes.
		rays += 1
		var visible := _clear_from(space, eye, target.get_aim_point())
		if not visible:
			rays += 1
			visible = _clear_from(space, eye, target.get_head_point())
		if not visible:
			continue
		if target.is_capable():
			observer.memory.observe(target.entity_id, target.global_position, _clock.tick)
			seen[target.entity_id] = true
		else:
			observer.memory.forget(target.entity_id)
	observer.memory.end_scan(seen, _clock.tick)
	return rays


func _in_view(observer: Soldier, target: Soldier) -> bool:
	return _in_view_from(observer.global_position, observer.get_look_direction(), target.global_position)


## `_in_view` con la posición y la mirada del observador ya leídas.
static func _in_view_from(origin: Vector3, look: Vector3, target_position: Vector3) -> bool:
	var offset := GroundMath.flat(target_position - origin)
	var distance := offset.length()
	if distance > VIEW_RANGE:
		return false
	if distance <= AWARENESS_RADIUS:
		return true
	return rad_to_deg(look.angle_to(offset)) <= FIELD_OF_VIEW_DEGREES * 0.5


func _has_sight(observer: Soldier, target: Soldier) -> bool:
	return _ray_clear(observer, target.get_aim_point()) or _ray_clear(observer, target.get_head_point())


## Solo el escenario tapa la vista; las unidades no (sí tapan las balas, D036).
func _ray_clear(observer: Soldier, point: Vector3) -> bool:
	return _clear_from(observer.get_world_3d().direct_space_state, observer.get_eye_point(), point)


## JUG-019: una sola consulta reutilizada (mismos parámetros que `create(from, to, VISION_MASK)`);
## solo cambian los extremos. Hilo principal.
## JUG-061 (D245): el humo espeso también tapa (`smoke`).
func _clear_from(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	if _ray_query == null:
		_ray_query = PhysicsRayQueryParameters3D.create(from, to, VISION_MASK)
	_ray_query.from = from
	_ray_query.to = to
	if not space.intersect_ray(_ray_query).is_empty() or (smoke != null and smoke.blocks(from, to)):
		return false
	for screen in screens:
		if screen.call(from, to):
			return false
	return true

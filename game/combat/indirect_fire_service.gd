class_name IndirectFireService
extends Node

## JUG-195 (D416): fuego indirecto con tiempo de vuelo (mortero, artillería, lanzacohetes Grad).
## Es simulación: un disparo deja proyectiles en vuelo que explotan con `ExplosionService.detonate`
## cuando el reloj de simulación (ticks de física, no tiempo real) llega a su hora. Determinista: la
## dispersión de una andanada sale de un generador con la semilla de la batalla (`reseed`).
## Los datos (tiempo de vuelo, distancia de la pieza, andanada) están en `ExplosiveDefinition`.
## Con `flight_time_s` 0 o con `instant` (pruebas) explota en el acto, como antes de JUG-195.
## `launched` y `impacted` son para la presentación (sonido, registro): escucharlas no cambia nada.
## Llamar desde el hilo principal en la física.

## Un proyectil sale del tubo (en su tick). El sonido lo usa para el disparo lejano y el silbido.
signal launched(shell: Shell)
## Un proyectil explotó; `report` es el de ExplosionService.
signal impacted(shell: Shell, report: ExplosionService.ExplosionReport)

const WORLD_LAYER_MASK: int = 1
## Rayo hacia abajo para apoyar en el suelo los proyectiles dispersos de una andanada (m).
const GROUND_PROBE_UP: float = 60.0
const GROUND_PROBE_DOWN: float = 120.0


class Shell:
	extends RefCounted
	var shell_id: String
	var definition: ExplosiveDefinition
	var source_id: String
	## Dónde está la pieza que lo disparó y dónde va a caer.
	var launch_point: Vector3
	var target: Vector3
	## Si `target` todavía hay que apoyarlo en el suelo al caer (andanadas dispersas).
	var snap_to_ground: bool = false
	var launch_tick: int
	var impact_tick: int
	var launched: bool = false

	## JUG-260: hacia dónde baja al llegar (de la pieza al blanco en planta, inclinado DESCENT_DEG hacia abajo).
	func incoming() -> Vector3:
		var flat := Vector3(target.x - launch_point.x, 0.0, target.z - launch_point.z)
		if flat.length_squared() < 0.0001:
			return Vector3.DOWN
		var descent := deg_to_rad(definition.descent_deg())
		return (flat.normalized() * cos(descent) + Vector3.DOWN * sin(descent)).normalized()

	## Segundos de simulación que faltan para la explosión, vistos desde `tick`.
	func seconds_to_impact(tick: int) -> float:
		return float(impact_tick - tick) / SimulationClock.TICKS_PER_SECOND


## Pruebas: explota al instante aunque la munición tenga tiempo de vuelo.
var instant: bool = false
## Medidas.
var fired_count: int = 0
var impact_count: int = 0

var _clock: SimulationClock
var _explosions: ExplosionService
var _world: Node3D
var _rng := RandomNumberGenerator.new()
## Proyectiles por salir o en vuelo, en el orden en que se dispararon.
var _shells: Array[Shell] = []
var _next_id: int = 1
## Tick del próximo disparo o impacto: antes de eso no se revisa nada.
var _next_due: int = 0


func setup(clock: SimulationClock, explosions: ExplosionService, world: Node3D) -> void:
	_clock = clock
	_explosions = explosions
	_world = world


func simulation_clock() -> SimulationClock:
	return _clock


func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


## Dispara `definition` contra `target` (punto del suelo). La pieza está a `battery_distance_m` en la
## dirección `from_direction` (plana; se normaliza). Devuelve los proyectiles de la andanada. JUG-303: `rounds`,
## `spread_m` e `interval_s` cambian la andanada de la ficha (apoyos del comandante).
func fire(definition: ExplosiveDefinition, target: Vector3, from_direction: Vector3 = Vector3.FORWARD,
		source_id: String = "", rounds: int = 0, spread_m: float = -1.0, interval_s: float = -1.0) -> Array[Shell]:
	var direction := Vector3(from_direction.x, 0.0, from_direction.z)
	direction = direction.normalized() if direction.length_squared() > 0.0001 else Vector3.FORWARD
	var launch_point := target + direction * definition.battery_distance_m
	var flight_ticks := roundi(definition.flight_time_s * SimulationClock.TICKS_PER_SECOND)
	var out: Array[Shell] = []
	var count := rounds if rounds > 0 else maxi(definition.salvo_count, 1)
	var spread := spread_m if spread_m >= 0.0 else definition.salvo_spread_m
	var interval := interval_s if interval_s >= 0.0 else definition.salvo_interval_s
	for i in count:
		var shell := Shell.new()
		shell.shell_id = "shell_%d" % _next_id
		_next_id += 1
		shell.definition = definition
		shell.source_id = source_id
		shell.launch_point = launch_point
		shell.target = target
		if i > 0 and spread > 0.0:
			var angle := _rng.randf() * TAU
			var radius := sqrt(_rng.randf()) * spread
			shell.target = target + Vector3(cos(angle), 0.0, sin(angle)) * radius
			shell.snap_to_ground = true
		shell.launch_tick = _clock.tick + roundi(i * interval * SimulationClock.TICKS_PER_SECOND)
		shell.impact_tick = shell.launch_tick + flight_ticks
		out.append(shell)
		fired_count += 1
		if instant or flight_ticks <= 0:
			_launch(shell)
			_impact(shell)
		else:
			_shells.append(shell)
	if not _shells.is_empty():
		_next_due = 0
		_process_due()
	return out


func pending_count() -> int:
	return _shells.size()


func pending() -> Array[Shell]:
	return _shells.duplicate()


## Cancela todo lo que está en vuelo (al cerrar el laboratorio o recargar el mapa).
func cancel_all() -> void:
	_shells.clear()
	_next_due = 0


func _exit_tree() -> void:
	cancel_all()


func _physics_process(_delta: float) -> void:
	if not _shells.is_empty() and _clock.tick >= _next_due:
		_process_due()


func _process_due() -> void:
	var tick := _clock.tick
	var next := 1 << 62
	var i := 0
	while i < _shells.size():
		var shell := _shells[i]
		if not shell.launched and tick >= shell.launch_tick:
			_launch(shell)
		if shell.launched and tick >= shell.impact_tick:
			_shells.remove_at(i)
			_impact(shell)
			continue
		next = mini(next, shell.impact_tick if shell.launched else shell.launch_tick)
		i += 1
	_next_due = next


func _launch(shell: Shell) -> void:
	shell.launched = true
	launched.emit(shell)


func _impact(shell: Shell) -> void:
	if shell.snap_to_ground:
		shell.target = ground_at(shell.target)
	impact_count += 1
	var report := _explosions.detonate(shell.definition, shell.target, shell.source_id, false, shell.incoming())
	impacted.emit(shell, report)


## El suelo (o techo, escombro) bajo `point`, mirando en el momento de caer: los cráteres ya hechos
## cuentan. Sin nada debajo, el mismo punto.
func ground_at(point: Vector3) -> Vector3:
	if _world == null or not _world.is_inside_tree():
		return point
	var space := _world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * GROUND_PROBE_UP,
		point + Vector3.DOWN * GROUND_PROBE_DOWN, WORLD_LAYER_MASK)
	var hit := space.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else point

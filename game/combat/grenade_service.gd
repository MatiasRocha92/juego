class_name GrenadeService
extends Node

## JUG-042 (D226): granadas de mano en vuelo. Una granada es un hecho de simulación: sale de la
## mano de quien la lanza con la velocidad que la deja en el punto pedido en FLIGHT_SECONDS (tiro
## bajo, que pasa por un hueco de puerta), cae con la gravedad y rebota en el escenario (capa del
## mundo: paredes, suelo, puertas cerradas) perdiendo velocidad; no atraviesa nada. A los
## FUSE_SECONDS de soltarla explota con `ExplosionService.detonate` (onda y metralla por la línea
## de tiro). Cada soldado lleva CARRIED (`Soldier.grenades`); `throw` gasta una.
## JUG-061 (D245): también de humo (`Kind.SMOKE`, `Soldier.smoke_grenades`): vuela igual y a los
## SMOKE_FUSE_SECONDS suelta una nube (SmokeService) en vez de explotar.
## No hay aún reacción de quien la ve caer (huir, tirarse al suelo: M4-I) ni animación de lanzar.
## Llamar desde el hilo principal en la física.

signal thrown(grenade_id: String, thrower_id: String, target: Vector3)
signal detonated(grenade_id: String, position: Vector3)

const CARRIED: int = 2
enum Kind { FRAG, SMOKE }
const SMOKE_FUSE_SECONDS: float = 1.2
const DEFINITION: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_frag_grenade.tres")
## JUG-066 (D250): la granada de cada bando (la pone el laboratorio); sin entrada, DEFINITION.
var definitions: Dictionary = {}
const FUSE_SECONDS: float = 3.5
## Altura de la mano al soltarla y lo que sale por delante del cuerpo (m).
const HAND_HEIGHT: float = 1.4
const HAND_FORWARD: float = 0.4
## Tiempo de vuelo hasta el punto pedido: la distancia entre esta velocidad, entre los límites (s).
const FLIGHT_SPEED: float = 7.0
const MIN_FLIGHT_SECONDS: float = 0.35
const MAX_FLIGHT_SECONDS: float = 1.2
const LONG_THROW_SPEED: float = 22.0
## La de humo no se abre en el aire: espera a caer y esto más.
const SMOKE_AFTER_LANDING: float = 0.4
const GRAVITY: float = 9.8
## Al rebotar conserva esta parte de la velocidad; contra el suelo, el roce frena lo horizontal.
const RESTITUTION: float = 0.3
const GROUND_FRICTION: float = 0.5
## Por debajo de esto, apoyada en el suelo, se queda quieta (m/s).
const REST_SPEED: float = 0.6
const RADIUS: float = 0.04
const WORLD_LAYER_MASK: int = 1
## `trajectory_clear` mira esta parte del vuelo (el final ya toca el suelo del destino).
const TRAJECTORY_CHECKED: float = 0.9


class Grenade:
	extends RefCounted
	var grenade_id: String
	var thrower_id: String
	var position: Vector3
	var velocity: Vector3
	var detonate_tick: int
	var resting: bool = false
	var mesh: MeshInstance3D
	var kind: Kind = Kind.FRAG
	var definition: ExplosiveDefinition


var enabled: bool = true
var thrown_count: int = 0
## JUG-061: de humo lanzadas (también cuentan en `thrown_count`).
var smoke_thrown_count: int = 0
## JUG-061: dónde sueltan su nube las de humo (null: no sueltan nada).
var smoke: SmokeService
var detonated_count: int = 0
var _clock: SimulationClock
var _explosions: ExplosionService
var _world: Node3D
var _effects_parent: Node3D
var _active: Array[Grenade] = []
var _last_number: int = 0
var _query: PhysicsRayQueryParameters3D


## `world`: de dónde sale el espacio de física; `effects_parent`: dónde se dibujan (null: nada).
func setup(clock: SimulationClock, explosions: ExplosionService, world: Node3D, effects_parent: Node3D = null) -> void:
	_clock = clock
	_explosions = explosions
	_world = world
	_effects_parent = effects_parent


## Punto de la mano de quien, con los pies en `feet`, lanza hacia `target`.
static func hand_point(feet: Vector3, target: Vector3) -> Vector3:
	var forward := GroundMath.flat(target - feet).normalized()
	return feet + Vector3.UP * HAND_HEIGHT + forward * HAND_FORWARD


## El vuelo sin rebotes de `from` a `target` no toca el escenario antes de llegar (casi) al suelo
## del destino: la granada lanzada desde ahí cae donde se pide, no rebota en un marco o una pared.
static func trajectory_clear(space: PhysicsDirectSpaceState3D, from: Vector3, target: Vector3) -> bool:
	var landing := target + Vector3.UP * RADIUS
	var velocity := launch_velocity(from, landing)
	var seconds := flight_seconds(from, landing) * TRAJECTORY_CHECKED
	var steps := maxi(4, ceili(seconds * SimulationClock.TICKS_PER_SECOND / 2.0))
	var previous := from
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = WORLD_LAYER_MASK
	for i in range(1, steps + 1):
		var t := seconds * i / steps
		var next := from + velocity * t + Vector3.DOWN * (0.5 * GRAVITY * t * t)
		query.from = previous
		query.to = next
		if not space.intersect_ray(query).is_empty():
			return false
		previous = next
	return true


## Velocidad con la que, sin chocar, pasa por `target` a los `flight_seconds`.
static func launch_velocity(from: Vector3, target: Vector3) -> Vector3:
	var seconds := flight_seconds(from, target)
	return (target - from) / seconds + Vector3.UP * (0.5 * GRAVITY * seconds)


static func flight_seconds(from: Vector3, target: Vector3) -> float:
	var distance := GroundMath.flat_distance(from, target)
	# JUG-302: más allá de lo que da MAX_FLIGHT_SECONDS, un lanzamiento largo en arco, no un tiro tendido.
	var beyond := maxf(0.0, distance - FLIGHT_SPEED * MAX_FLIGHT_SECONDS)
	return clampf(distance / FLIGHT_SPEED, MIN_FLIGHT_SECONDS, MAX_FLIGHT_SECONDS) + beyond / LONG_THROW_SPEED


## `thrower` lanza una granada (`kind`: de mano o de humo) hacia el punto del suelo `target`.
## Devuelve su ID, o "" si no le quedan o no está en condiciones. JUG-062: `from`, de dónde sale
## (la mano asomada por el canto de una abertura, CornerThrow); INF: delante de él (`hand_point`).
func throw(thrower: Soldier, target: Vector3, kind: Kind = Kind.FRAG, from: Vector3 = Vector3.INF) -> String:
	if not enabled or thrower == null or not thrower.is_capable():
		return ""
	if kind == Kind.SMOKE:
		if thrower.smoke_grenades <= 0:
			return ""
		thrower.smoke_grenades -= 1
		smoke_thrown_count += 1
	else:
		if thrower.grenades <= 0:
			return ""
		thrower.grenades -= 1
	_last_number += 1
	thrown_count += 1
	var grenade := Grenade.new()
	grenade.kind = kind
	grenade.grenade_id = "GRN-%06d" % _last_number
	grenade.thrower_id = thrower.entity_id
	grenade.definition = definition_for(thrower.faction_id)
	grenade.position = from if from.is_finite() else hand_point(thrower.global_position, target)
	grenade.velocity = launch_velocity(grenade.position, target + Vector3.UP * RADIUS)
	var fuse := FUSE_SECONDS
	if kind == Kind.SMOKE:
		fuse = maxf(SMOKE_FUSE_SECONDS, flight_seconds(grenade.position, target) + SMOKE_AFTER_LANDING) \
			if flight_seconds(grenade.position, target) > MAX_FLIGHT_SECONDS else SMOKE_FUSE_SECONDS
	grenade.detonate_tick = _clock.tick + roundi(fuse * SimulationClock.TICKS_PER_SECOND)
	if _effects_parent != null:
		grenade.mesh = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = RADIUS * 1.5
		sphere.height = RADIUS * 3.0
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.75, 0.75, 0.7) if kind == Kind.SMOKE else Color(0.2, 0.25, 0.15)
		sphere.material = material
		grenade.mesh.mesh = sphere
		_effects_parent.add_child(grenade.mesh)
		grenade.mesh.global_position = grenade.position
	_active.append(grenade)
	thrown.emit(grenade.grenade_id, thrower.entity_id, target)
	return grenade.grenade_id


## Lo que haría una granada del bando `faction_id` ("" la de por defecto) que explotase en
## `target` (sin aplicar nada), o null sin explosiones.
func simulate(target: Vector3, rng: RandomNumberGenerator, faction_id: String = "") -> ExplosionService.ExplosionReport:
	return _explosions.simulate(definition_for(faction_id), target, rng) if _explosions != null else null


## JUG-066: la granada que lanza el bando `faction_id`.
func definition_for(faction_id: String) -> ExplosiveDefinition:
	return definitions.get(faction_id, DEFINITION)


func is_live(grenade_id: String) -> bool:
	for grenade in _active:
		if grenade.grenade_id == grenade_id:
			return true
	return false


## Dónde está la granada `grenade_id` (INF si ya explotó o no existe).
func position_of(grenade_id: String) -> Vector3:
	for grenade in _active:
		if grenade.grenade_id == grenade_id:
			return grenade.position
	return Vector3.INF


func _physics_process(delta: float) -> void:
	if _clock == null:
		return
	for grenade in _active.duplicate():
		if not grenade.resting:
			_fly(grenade, delta)
		if grenade.mesh != null:
			grenade.mesh.global_position = grenade.position
		if _clock.tick >= grenade.detonate_tick:
			_detonate(grenade)


func _fly(grenade: Grenade, delta: float) -> void:
	var space := _world.get_world_3d().direct_space_state
	var remaining := delta
	# Hasta dos rebotes por paso: en una esquina puede tocar pared y suelo a la vez.
	for bounce in 3:
		var next := grenade.position + grenade.velocity * remaining + Vector3.DOWN * (0.5 * GRAVITY * remaining * remaining)
		var hit := space.intersect_ray(_ray(grenade.position, next))
		if hit.is_empty():
			grenade.position = next
			grenade.velocity += Vector3.DOWN * GRAVITY * remaining
			return
		var travelled := grenade.position.distance_to(hit["position"]) / maxf(grenade.position.distance_to(next), 0.0001)
		var normal: Vector3 = hit["normal"]
		grenade.position = hit["position"] + normal * RADIUS
		grenade.velocity += Vector3.DOWN * GRAVITY * remaining * travelled
		grenade.velocity = grenade.velocity.bounce(normal) * RESTITUTION
		if normal.y > 0.7:
			grenade.velocity.x *= GROUND_FRICTION
			grenade.velocity.z *= GROUND_FRICTION
			if grenade.velocity.length() < REST_SPEED:
				grenade.velocity = Vector3.ZERO
				grenade.resting = true
				return
		remaining *= 1.0 - travelled
		if remaining <= 0.0001:
			return


func _detonate(grenade: Grenade) -> void:
	_active.erase(grenade)
	if grenade.mesh != null:
		grenade.mesh.queue_free()
	detonated_count += 1
	# Al suelo bajo la granada (ExplosionService levanta el origen ORIGIN_LIFT).
	var ground := grenade.position
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(_ray(grenade.position, grenade.position + Vector3.DOWN * 3.0))
	if not hit.is_empty():
		ground = hit["position"]
	if grenade.kind == Kind.SMOKE:
		if smoke != null:
			smoke.add_cloud(ground)
	elif _explosions != null:
		_explosions.detonate(grenade.definition if grenade.definition != null else DEFINITION, ground, grenade.thrower_id)
	detonated.emit(grenade.grenade_id, ground)


func _ray(from: Vector3, to: Vector3) -> PhysicsRayQueryParameters3D:
	if _query == null:
		_query = PhysicsRayQueryParameters3D.new()
		_query.collision_mask = WORLD_LAYER_MASK
	_query.from = from
	_query.to = to
	return _query

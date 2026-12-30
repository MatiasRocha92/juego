class_name MissileProjectiles
extends Node3D

## JUG-286: misiles de vehículo en vuelo (TOW). Animación de juego: el misil avanza hacia el blanco (que puede moverse) con
## la velocidad de su ficha; el meneo de la salida es solo dibujo. Si el vehículo deja de atenderlo (`release`), cae.
## Un rayo por paso busca lo que toca; el daño va por VehicleDamageModel y ExplosionService, como el RPG-7.

signal finished(missile: Missile, result: Dictionary)

const GRAVITY: float = 9.8
const MAX_AGE: float = 25.0
## JUG-287: ondas de polvo (radio en m, cantidad, desde qué radio, alto) al disparar (bajo el tubo y atrás) y al explotar; se apagan con el alto.
const LAUNCH_WAVE := Vector4(7.0, 1.0, 3.2, 0.5)
const BACK_WAVE := Vector4(5.0, 0.6, 0.8, 0.5)
const BACK_WAVE_M: float = 7.5
const IMPACT_WAVE := Vector4(9.0, 0.7, 1.0, 0.65)
const WAVE_MAX_HEIGHT: float = 7.0


class Missile:
	extends RefCounted
	var definition: MissileDefinition
	var position: Vector3
	var direction: Vector3
	var origin: Vector3
	## Blanco: el vehículo (si vive) o el punto.
	var target: TrackedVehicle
	var target_point: Vector3
	var shooter: TrackedVehicle
	var age: float = 0.0
	var travelled: float = 0.0
	var speed: float = 0.0
	var attended: bool = true
	var fall_speed: float = 0.0
	var phase: float = 0.0
	var visual: MissileVisual


	func aim_point() -> Vector3:
		if is_instance_valid(target):
			target_point = target.global_position + target.global_transform.basis.y * TARGET_HEIGHT
		return target_point


## Altura del centro del blanco cuando es un vehículo (m sobre el suelo).
const TARGET_HEIGHT: float = 1.25

var explosions: ExplosionService
var smoke_volumes: SmokeVolumes
var registry: EntityRegistry
var damage: DamageService
var clock: SimulationClock
var missiles: Array[Missile] = []
var fired_count: int = 0
var last_result: Dictionary = {}
var last_debris: MissileDebris
var last_physics_usec: int = 0
var _rng := RandomNumberGenerator.new()
## Solo para el contrachorro (el mismo del RPG-7).
var _backblast := RocketProjectiles.new()
var _ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_backblast.name = "Backblast"
	add_child(_backblast)
	_ray.collision_mask = RocketProjectiles.HIT_MASK


## Definiciones ya preparadas: el modelo cargado y una muestra del misil y de sus restos (guardan vivos los sombreadores).
var _warm: Dictionary = {}


## JUG-288 (D550): arma una vez, lejos y sin que se vea, el misil, sus restos y su explosión: el primer tiro no carga modelos
## ni sombreadores (33 ms al salir y 45 al pegar).
func warm_up(definition: MissileDefinition) -> void:
	if definition == null or not is_inside_tree() or _warm.has(definition):
		return
	var far := Vector3(0.0, -1000.0, 0.0)
	var visual := MissileVisual.new()
	add_child(visual)
	visual.setup(definition, Transform3D(Basis.IDENTITY, far))
	var debris := MissileDebris.spawn(self, definition.model_path, far, Vector3.FORWARD, Vector3.UP, false, 1)
	if explosions != null and definition.warhead != null:
		explosions.warm_up_effects(definition.warhead)
	remove_child(visual)
	remove_child(debris)
	_warm[definition] = [load(definition.model_path), visual, debris]


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for kept: Array in _warm.values():
			kept[1].free()
			kept[2].free()


## Sale un misil del tubo `muzzle` (−Z adelante) de `shooter` hacia `target` o, si es null, hacia `point`.
func fire(definition: MissileDefinition, muzzle: Transform3D, point: Vector3, target: TrackedVehicle, shooter: TrackedVehicle) -> Missile:
	var m := Missile.new()
	m.definition = definition
	m.position = muzzle.origin
	m.origin = muzzle.origin
	m.direction = -muzzle.basis.z.normalized()
	m.target = target
	m.target_point = point
	m.shooter = shooter
	m.phase = float(fired_count) * 2.4
	m.visual = MissileVisual.new()
	add_child(m.visual)
	m.visual.setup(definition, muzzle)
	missiles.append(m)
	fired_count += 1
	var back := muzzle.basis.z.normalized()
	if smoke_volumes != null:
		smoke_volumes.add_muzzle_blast(Transform3D(muzzle.basis, muzzle.origin + back * 1.4), back)
		smoke_volumes.add_muzzle_blast(Transform3D(muzzle.basis, muzzle.origin + back * 3.2), back)
		_dust_wave(muzzle.origin, LAUNCH_WAVE, shooter)
		_dust_wave(muzzle.origin + back * BACK_WAVE_M, BACK_WAVE, shooter)
	_backblast.registry = registry
	_backblast.damage = damage
	_backblast.clock = clock
	_backblast.backblast(definition, muzzle.origin + back * 1.1, m.direction, shooter.entity_id if shooter != null else "")
	return m


## El vehículo deja de atender el misil: sigue derecho y cae.
func release(m: Missile) -> void:
	m.attended = false


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or missiles.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var i := 0
	while i < missiles.size():
		if _step(missiles[i], delta):
			missiles.remove_at(i)
		else:
			i += 1
	last_physics_usec = Time.get_ticks_usec() - t0


## Un paso de `m`. true si terminó.
func _step(m: Missile, delta: float) -> bool:
	var from := m.position
	m.age += delta
	m.speed = m.definition.speed_at(m.age)
	var step := m.speed * delta
	var to: Vector3
	if m.attended:
		var ahead := m.aim_point() - from
		# Con el blanco al alcance del paso, sigue de largo un poco: el rayo encuentra la chapa o el suelo.
		if ahead.length() > 0.5:
			m.direction = ahead.normalized()
		to = from + m.direction * step
	else:
		m.fall_speed += GRAVITY * delta
		to = from + m.direction * step + Vector3.DOWN * m.fall_speed * delta
	_ray.from = from
	_ray.to = to
	_ray.exclude = own_bodies(m.shooter)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	m.position = to
	m.travelled += from.distance_to(to)
	# JUG-339: antes de la chapa puede haber una reja o una jaula (nunca la propia).
	var screen := VehicleArmorKit.screen_hit(from, hit.get("position", to), m.definition.armor.caliber_mm * 0.0005,
		m.shooter.get_rid() if is_instance_valid(m.shooter) else RID()) if m.definition.armor != null else {}
	if not screen.is_empty():
		_hit_screen(m, screen, (to - from).normalized())
		return true
	if not hit.is_empty():
		m.position = hit["position"]
		_impact(m, hit, (to - from).normalized())
		return true
	if m.age > MAX_AGE or m.travelled > m.definition.max_range_m:
		_finish(m, {"outcome_name": "se perdió"})
		return true
	m.visual.follow(m.position + _wobble(m), (to - from).normalized(), m.age)
	return false


## Meneo del dibujo: sale movido y se asienta; después queda un temblor de centímetros.
func _wobble(m: Missile) -> Vector3:
	var d := m.definition
	var side := m.direction.cross(Vector3.UP).normalized()
	var size := d.wobble_m * smoothstep(0.0, 0.3, m.age) * exp(-m.age / d.wobble_fade_s) + 0.04
	return (side * sin(m.age * 5.2 + m.phase) + Vector3.UP * sin(m.age * 6.7 + m.phase * 1.7) * 0.8) * size


static func own_bodies(v: TrackedVehicle) -> Array[RID]:
	var own: Array[RID] = []
	if is_instance_valid(v):
		own.append(v.get_rid())
		if v.turret_body != null:
			own.append(v.turret_body.get_rid())
		for body in v.find_children("*", "CollisionObject3D", true, false):
			own.append((body as CollisionObject3D).get_rid())
	return own


## Toca una reja o una jaula: rara vez lo aplasta; casi siempre detona ahí y el chorro sigue hasta la chapa.
func _hit_screen(m: Missile, screen: Dictionary, direction: Vector3) -> void:
	var point: Vector3 = screen["point"]
	m.position = point
	(screen["kit"] as VehicleArmorKit).punch(screen)
	var velocity := direction * m.speed
	var struck := (screen["kit"] as VehicleArmorKit).vehicle
	if m.travelled < m.definition.min_range_m or VehicleArmorKit.screen_stops(screen, m.definition.armor, _rng):
		last_debris = MissileDebris.spawn(self, m.definition.model_path, point, velocity * 0.3, -direction, false, fired_count * 31 + 7)
		_finish(m, {"outcome_name": "la reja lo aplastó: no detonó", "screen": true, "dud": true})
		return
	var source := m.shooter.entity_id if is_instance_valid(m.shooter) else ""
	var result := VehicleArmorKit.jet(get_world_3d().direct_space_state, _ray, screen, direction, m.definition.armor, m.travelled, source)
	if explosions != null and m.definition.warhead != null:
		explosions.detonate(m.definition.warhead, point - direction * 0.1 - Vector3.UP * ExplosionService.ORIGIN_LIFT, source, false, velocity, false)
	if smoke_volumes != null:
		_dust_wave(point, IMPACT_WAVE, struck)
	last_debris = MissileDebris.spawn(self, m.definition.model_path, point, velocity, -direction, false, fired_count * 31 + 7)
	if result.is_empty():
		result["outcome_name"] = "detonó en la reja"
	result["screen"] = true
	result["detonated"] = true
	result["detonation_point"] = point
	_finish(m, result)


func _impact(m: Missile, hit: Dictionary, direction: Vector3) -> void:
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit.get("normal", -direction)
	var result: Dictionary = {}
	if m.travelled < m.definition.min_range_m:
		_finish(m, {"outcome_name": "cayó sin armarse"})
		return
	var tree := hit["collider"] as Node
	var through := tree != null and TreeBreaker.tree_of(tree) != null
	var velocity := direction * m.speed
	var source := m.shooter.entity_id if is_instance_valid(m.shooter) else ""
	var struck := TrackedVehicle.of_collider(hit["collider"])
	if struck != null and struck.damage_model != null:
		result = struck.damage_model.resolve_ray_hit(hit, direction, m.definition.armor, m.travelled, source)
		point = result.get("point", point)
	if explosions != null and m.definition.warhead != null:
		explosions.detonate(m.definition.warhead, point + normal * 0.1 - Vector3.UP * ExplosionService.ORIGIN_LIFT, source, false, velocity, through)
	if smoke_volumes != null:
		_dust_wave(point + normal * 0.2, IMPACT_WAVE, struck)
	last_debris = MissileDebris.spawn(self, m.definition.model_path, point, velocity, normal, through, fired_count * 31 + 7)
	result["through"] = through
	result["detonated"] = true
	result["detonation_point"] = point
	_finish(m, result)


## Onda de polvo en el suelo bajo `at` (nada si está muy alto).
func _dust_wave(at: Vector3, wave: Vector4, own: TrackedVehicle) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * WAVE_MAX_HEIGHT, 1, own_bodies(own))
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	var ground: Vector3 = hit["position"]
	var weaker := 1.0 - 0.6 * clampf((at.y - ground.y) / WAVE_MAX_HEIGHT, 0.0, 1.0)
	smoke_volumes.add_dust_wave(ground, wave.x * weaker, wave.y * weaker, wave.z, wave.w)


func _finish(m: Missile, result: Dictionary) -> void:
	result["flight_s"] = m.age
	result["travelled_m"] = m.travelled
	last_result = result
	m.visual.finish(m.position)
	finished.emit(m, result)

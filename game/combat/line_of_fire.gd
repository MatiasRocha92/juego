class_name LineOfFire
extends RefCounted

## Consultas de tiro sobre la física: la misma geometría que bloquea el paso bloquea las balas.
## Llamar desde el hilo principal (físicas o comandos), nunca desde hilos de trabajo.

## Qué hay primero entre el tirador y el objetivo.
enum Blocker { NONE, WORLD, UNIT }

const WORLD_LAYER: int = 1
const UNITS_LAYER: int = 2
## JUG-226: los vehículos (casco, capa 8) y su torreta y rampa (capa 10) paran las balas y las esquirlas como el
## mundo; el daño que reciben lo resuelve su VehicleDamageModel (FireControl.fire_shot).
const VEHICLE_LAYERS: int = (1 << 7) | (1 << 9)
const SHOT_MASK: int = WORLD_LAYER | UNITS_LAYER | VEHICLE_LAYERS
## JUG-083 (D270): metadato de los cuerpos del mundo que una bala puede atravesar (paredes finas).
const PENETRABLE_META: StringName = &"penetrable"


## JUG-083 (D270): `collider` es una pared fina (la puede atravesar una bala disparada a propósito).
static func is_penetrable(collider: Object) -> bool:
	return collider != null and not collider is Soldier and collider.has_meta(PENETRABLE_META) \
		and collider.get_meta(PENETRABLE_META) == true


static func blocker(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3,
		exclude: Array[RID], target: CollisionObject3D) -> Blocker:
	var hit := cast(space, from, to, exclude)
	if hit.is_empty() or hit["collider"] == target:
		return Blocker.NONE
	return Blocker.UNIT if hit["collider"] is Soldier else Blocker.WORLD


static func cast(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, SHOT_MASK, exclude)
	return space.intersect_ray(query)


## JUG-019: consulta de tiro reutilizable por tirador: los mismos parámetros que crea `cast`
## con ese `exclude`. Se cambian solo los extremos con `cast_with` / `blocker_with`.
static func shot_query(exclude: Array[RID]) -> PhysicsRayQueryParameters3D:
	return PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, SHOT_MASK, exclude)


## `cast` con una consulta de `shot_query` (sin crear otra).
static func cast_with(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D,
		from: Vector3, to: Vector3) -> Dictionary:
	query.from = from
	query.to = to
	return space.intersect_ray(query)


## `blocker` con una consulta de `shot_query` (sin crear otra).
static func blocker_with(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D,
		from: Vector3, to: Vector3, target: CollisionObject3D) -> Blocker:
	var hit := cast_with(space, query, from, to)
	if hit.is_empty() or hit["collider"] == target:
		return Blocker.NONE
	return Blocker.UNIT if hit["collider"] is Soldier else Blocker.WORLD


## Dirección aleatoria dentro de un cono de semiángulo `spread_degrees` alrededor de `direction`.
static func spread_direction(direction: Vector3, spread_degrees: float, rng: RandomNumberGenerator) -> Vector3:
	if spread_degrees <= 0.0:
		return direction
	var axis := direction.cross(Vector3.UP)
	if axis.length() < 0.001:
		axis = direction.cross(Vector3.RIGHT)
	axis = axis.normalized().rotated(direction, rng.randf() * TAU)
	# sqrt reparte los impactos de forma uniforme sobre el disco del cono.
	return direction.rotated(axis, deg_to_rad(spread_degrees) * sqrt(rng.randf()))

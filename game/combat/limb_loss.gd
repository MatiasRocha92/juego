class_name LimbLoss
extends RefCounted

## JUG-068 (D252): qué partes del cuerpo se pierden, fuera de la granada de JUG-066. Reglas
## puras (sin escena): las usan FireControl (bala de gran calibre) y ExplosionService (destrozo de
## mortero y artillería). Quien aplica es siempre `HealthComponent.amputate`.
## Zonas (las mismas claves que `HealthComponent.amputations`):
## - de cada miembro, de la punta al tronco: pie / media pierna / pierna desde el muslo (encima de
##   la rodilla), mano / antebrazo / brazo entero (desde el hombro);
## - «face» y «torso»: destrozo de la cara o del tronco (no se arrancan: se ven como heridas).

## Miembro → [pequeña (distal), grande (media), entera (proximal)].
const LIMB_PARTS: Dictionary = {
	"left_leg": ["foot_left", "shin_left", "thigh_left"],
	"right_leg": ["foot_right", "shin_right", "thigh_right"],
	"left_arm": ["hand_left", "forearm_left", "upper_arm_left"],
	"right_arm": ["hand_right", "forearm_right", "upper_arm_right"],
}
const FACE: String = "face"
const TORSO: String = "torso"
## Zona de impacto de una bala (FireControl.hit_zone_of) → miembro.
const HIT_LIMBS: Dictionary = {
	"leg_left": "left_leg", "leg_right": "right_leg", "arm_left": "left_arm", "arm_right": "right_arm",
}
## Bala en una pierna: por debajo de esto (m sobre los pies, de pie) el pie; hasta la rodilla, la
## media pierna; más arriba, desde el muslo.
const FOOT_HEIGHT: float = 0.15
const KNEE_HEIGHT: float = 0.5
## Bala en un brazo (no se sabe la altura con el brazo en el fusil): mano, antebrazo, brazo entero.
const ARM_PART_SHARES: Array[float] = [0.25, 0.45, 0.30]


## La parte que una bala con `chance` de arrancar le quita a quien alcanza en `hit_zone` (un
## miembro), a `height` sobre sus pies (de pie; tendido se reparte como en el brazo). "" si nada.
static func bullet_zone(chance: float, hit_zone: String, height: float, prone: bool,
		rng: RandomNumberGenerator) -> String:
	if chance <= 0.0 or not HIT_LIMBS.has(hit_zone):
		return ""
	if rng.randf() >= chance:
		return ""
	var parts: Array = LIMB_PARTS[HIT_LIMBS[hit_zone]]
	if hit_zone.begins_with("leg") and not prone:
		return parts[0] if height < FOOT_HEIGHT else (parts[1] if height < KNEE_HEIGHT else parts[2])
	return parts[_pick(ARM_PART_SHARES, rng)]


## Destrozo (dentro de `ExplosiveDefinition.devastation_radius`): varios miembros a la vez, de
## `limbs.x` a `limbs.y` distintos (los más cercanos a `origin` primero); de cada uno la parte con
## `part_shares` (pequeña, grande, entera); y la cara y el tronco con sus probabilidades.
static func devastation_zones(definition: ExplosiveDefinition, feet: Vector3, facing: Vector3, origin: Vector3,
		rng: RandomNumberGenerator) -> Array[String]:
	var zones: Array[String] = []
	var count := rng.randi_range(definition.devastation_limbs.x, definition.devastation_limbs.y)
	var limbs := limbs_by_distance(feet, facing, origin)
	var shares: Array[float] = [definition.devastation_part_shares.x, definition.devastation_part_shares.y,
		definition.devastation_part_shares.z]
	for i in mini(count, limbs.size()):
		zones.append(LIMB_PARTS[limbs[i]][_pick(shares, rng)])
	if rng.randf() < definition.devastation_face_chance:
		zones.append(FACE)
	if rng.randf() < definition.devastation_torso_chance:
		zones.append(TORSO)
	return zones


## Los miembros de un soldado en `feet` mirando a `facing`, del más cercano a `origin` al más lejano
## (ExplosionService.LIMB_OFFSETS).
static func limbs_by_distance(feet: Vector3, facing: Vector3, origin: Vector3) -> Array[String]:
	var right := GroundMath.flat(facing).normalized().cross(Vector3.UP)
	var pairs: Array = []
	for limb: String in ExplosionService.LIMB_OFFSETS:
		var offset: Vector2 = ExplosionService.LIMB_OFFSETS[limb]
		var point := feet + right * offset.x + Vector3.UP * offset.y
		pairs.append([point.distance_squared_to(origin), limb])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var limbs: Array[String] = []
	for pair: Array in pairs:
		limbs.append(pair[1])
	return limbs


## Índice elegido al azar con estos pesos (no hace falta que sumen 1).
static func _pick(shares: Array[float], rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for share in shares:
		total += share
	var roll := rng.randf() * total
	for i in shares.size():
		roll -= shares[i]
		if roll < 0.0:
			return i
	return shares.size() - 1

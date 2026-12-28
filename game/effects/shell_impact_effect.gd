class_name ShellImpactEffect
extends Node3D

## JUG-224: lo que se ve del impacto de un proyectil explosivo chico (25 o 30 mm) contra el suelo o un edificio. Solo
## presentación: el daño, la metralla y el polvo los resuelve ExplosionService (que además dibuja el humo volumétrico).
## JUG-313 (dibujos/explosion-25mm-30mm-HE.png): el fogonazo, las chispas y la luz son de HeBurstFx. Un nodo para todos
## los impactos de un VehicleProjectiles.
## JUG-239 (video real, logs/jug237/referencia_video): la tierra o nieve que levanta un tiro que pega en el suelo
## (`play_earth`, la usa ExplosionService en lugar de la explosión de suelo grande, que para 40 g de explosivo levantaba
## una columna de polvo de varios metros).

## Rayo que busca el suelo donde rebotan las chispas de un impacto en alto: alcance (m) y capa.
const FLOOR_REACH_M: float = 25.0
const FLOOR_MASK: int = 1
## JUG-239: terrones (o nieve) que levanta un impacto en el suelo: cuántos, rapidez (m/s), vida (s) y grosor (m).
const EARTH_CLODS: int = 34
const EARTH_SPEED_MIN: float = 3.0
const EARTH_SPEED_MAX: float = 13.0
const EARTH_LIFE_MIN: float = 0.6
const EARTH_LIFE_MAX: float = 1.4
const EARTH_WIDTH_MIN: float = 0.02
const EARTH_WIDTH_MAX: float = 0.05
## Polvillo fino que sube con los terrones (más claro, más lento).
const EARTH_DUST: int = 14
## Las herramientas lo apagan para comparar.
static var enabled: bool = true

## Lo sólido donde chocan los terrones.
var solids: SolidField:
	set(value):
		solids = value
		if _earth != null:
			_earth.solids = value
var burst: HeBurstFx
## Impactos dibujados (pruebas).
var played: int = 0
## JUG-239: terrones del impacto en el suelo (se crea con el primero).
var _earth: EjectaStreaks
## Impactos en el suelo dibujados (pruebas).
var earth_played: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.seed = 20261208
	burst = HeBurstFx.new()
	add_child(burst)


## Impacto en `point` sobre una superficie `surface` (HeBurstFx.Surface) con normal `normal`, de un proyectil que venía
## hacia `incoming`; `size`: 1 para 25 mm.
func play(point: Vector3, normal: Vector3, incoming: Vector3 = Vector3.ZERO, surface: int = HeBurstFx.Surface.EARTH, size: float = 1.0) -> void:
	if not enabled or not is_inside_tree():
		return
	played += 1
	burst.play(point, normal, surface, incoming, _floor_under(point, normal), size)


func _floor_under(point: Vector3, normal: Vector3) -> float:
	if normal.y > 0.7:
		return point.y
	var from := point + normal * 0.1
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * FLOOR_REACH_M, FLOOR_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


## Chispas vivas (pruebas y medidas).
func spark_count() -> int:
	return burst.alive_count() * HeBurstFx.SPARKS if burst != null else 0


## JUG-239: tierra o nieve (`dust_color`: el color del suelo) que levanta un proyectil chico que pega en el suelo en
## `point`: terrones oscuros que salen en un cono hacia arriba y caen, y polvillo claro más lento. El polvo en el
## aire lo pone el humo volumétrico (ExplosionService). Sin luz ni destello: eso lo dibuja `play`.
func play_earth(point: Vector3, dust_color: Color) -> void:
	if not enabled or not is_inside_tree():
		return
	if _earth == null:
		_earth = EjectaStreaks.new()
		_earth.name = "Earth"
		_earth.solids = solids
		_earth.set_drag(1.2)
		_earth.set_exposure(0.01)
		_earth.set_taper(0.5)
		_earth.set_min_pixels(1.0)
		add_child(_earth)
	earth_played += 1
	var clod := Color(dust_color.r * 0.45, dust_color.g * 0.42, dust_color.b * 0.4, 1.0)
	var dust := Color(lerpf(dust_color.r, 1.0, 0.15), lerpf(dust_color.g, 1.0, 0.15), lerpf(dust_color.b, 1.0, 0.15), 0.7)
	for k in EARTH_CLODS + EARTH_DUST:
		var fine := k >= EARTH_CLODS
		var dir := (Vector3.UP * 1.3 + _random_unit()).normalized()
		var f := _rng.randf()
		var speed := lerpf(EARTH_SPEED_MIN, EARTH_SPEED_MAX, f * f) * (0.55 if fine else 1.0)
		var width := _rng.randf_range(EARTH_WIDTH_MIN, EARTH_WIDTH_MAX) * (0.6 if fine else 1.0)
		_earth.add(point + Vector3.UP * 0.1 + dir * 0.1, dir * speed, _rng.randf_range(EARTH_LIFE_MIN, EARTH_LIFE_MAX),
			width, dust if fine else clod, 0.0, point.y - 0.05)


## Terrones vivos (pruebas).
func earth_count() -> int:
	return _earth.count() if _earth != null else 0


func _random_unit() -> Vector3:
	var z := _rng.randf_range(-1.0, 1.0)
	var a := _rng.randf_range(0.0, TAU)
	var s := sqrt(1.0 - z * z)
	return Vector3(s * cos(a), s * sin(a), z)

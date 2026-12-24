class_name ShellImpactEffect
extends Node3D

## JUG-224: lo que se ve del impacto de un proyectil explosivo chico (25 mm HEI-T M792; dibujos/explosion-25mm.png).
## Solo presentación: el daño, la metralla y el polvo los resuelve ExplosionService (que además dibuja su núcleo
## y el humo volumétrico). Encima de eso:
## - destello blanco amarillo muy brillante con rayos finos en todas direcciones (FLASH_SECONDS), en un
##   MultiMesh de cuadrados que miran a la cámara (impact_flash.gdshader; una llamada de dibujo para todos);
## - una luz breve (pocas a la vez: las más viejas se reutilizan);
## - muchas chispas incandescentes (la carga incendiaria): salen en todas direcciones desde la superficie, con
##   gravedad y frenado del aire, chocan con lo sólido y rebotan, y se enfrían de amarillo a rojo. Son trazos
##   de EjectaStreaks (la GPU calcula el vuelo; la CPU solo mira los choques), sin nodos por chispa.
## JUG-231: el destello es una bola con forma y color (impact_fireball.gdshader: núcleo blanco, amarillo, borde naranja
## y lóbulos que se abren) en lugar del disco con rayos de estrella; las chispas son más finas y más variadas (muchas
## chicas rápidas, pocos pedacitos incendiarios gruesos que caen en arcos).
## Un nodo para todos los impactos de un VehicleProjectiles. Presupuesto: 200 disparos/min por arma ≈ 3,3
## impactos/s × SPARKS chispas × ~0,7 s ≈ 280 chispas vivas (EjectaStreaks.MAX_STREAKS = 600 por nodo).
## JUG-239 (video real, logs/jug237/referencia_video): luz y chispas amarillo naranja (no blancas con el glow), y la
## tierra o nieve que levanta un tiro que pega en el suelo (`play_earth`, la usa ExplosionService en lugar de la
## explosión de suelo grande, que para 40 g de explosivo levantaba una columna de polvo de varios metros).

const FLASH_SHADER: Shader = preload("res://game/effects/impact_fireball.gdshader")
const MAX_FLASHES: int = 8
const MAX_LIGHTS: int = 2
## Destello: duración (s) y diámetro (m, con los rayos).
const FLASH_SECONDS: float = 0.1
const FLASH_SIZE_M: float = 1.6
const LIGHT_SECONDS: float = 0.09
const LIGHT_ENERGY: float = 7.0
const LIGHT_COLOR: Color = Color(1.0, 0.62, 0.28)
## Chispas por impacto, rapidez (m/s), vida (s), grosor (m) y frenado del aire (1/s).
## JUG-247: 120 → 260 («faltan muchas chispas»).
const SPARKS: int = 260
const SPARK_SPEED_MIN: float = 6.0
const SPARK_SPEED_MAX: float = 32.0
const SPARK_LIFE_MIN: float = 0.25
const SPARK_LIFE_MAX: float = 1.0
const SPARK_DRAG: float = 1.8
const SPARK_COLOR: Color = Color(1.0, 0.62, 0.2, 1.0)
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
## Adelanto de orden de dibujo (m) sobre lo transparente: destello y chispas se dibujan encima del humo.
const SORT_AHEAD_M: float = 60.0
## Las herramientas lo apagan para comparar.
static var enabled: bool = true

## Con lo sólido (SolidField) las chispas chocan con el suelo y las casas; sin él, caen libres.
var solids: SolidField:
	set(value):
		solids = value
		if _sparks != null:
			_sparks.solids = value
		if _earth != null:
			_earth.solids = value
## Impactos dibujados (pruebas).
var played: int = 0
var _sparks: EjectaStreaks
## JUG-239: terrones del impacto en el suelo (se crea con el primero).
var _earth: EjectaStreaks
## Impactos en el suelo dibujados (pruebas).
var earth_played: int = 0
var _flashes: MultiMeshInstance3D
var _flash_material: ShaderMaterial
var _next_flash: int = 0
var _lights: Array[OmniLight3D] = []
var _light_age := PackedFloat32Array()
var _next_light: int = 0
var _now: float = 0.0
var _last_flash_at: float = -INF
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.seed = 20261208
	_sparks = EjectaStreaks.new()
	_sparks.name = "Sparks"
	_sparks.solids = solids
	_sparks.set_drag(SPARK_DRAG)
	_sparks.set_exposure(0.008)
	_sparks.set_taper(0.8)
	_sparks.set_min_pixels(1.0)
	_sparks.set_heat_colors(Color(1.0, 0.7, 0.26), Color(1.0, 0.5, 0.1), Color(0.95, 0.3, 0.05))
	# Se dibujan después del humo volumétrico de la explosión (si no, la bola de polvo y fuego las tapaba en los
	# primeros cuadros, justo cuando más brillan).
	_sparks.sorting_offset = SORT_AHEAD_M
	add_child(_sparks)
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = FLASH_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _flash_material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_FLASHES
	mm.visible_instance_count = 0
	_flashes = MultiMeshInstance3D.new()
	_flashes.name = "Flashes"
	_flashes.multimesh = mm
	_flashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flashes.visible = false
	_flashes.sorting_offset = SORT_AHEAD_M
	add_child(_flashes)
	for i in MAX_LIGHTS:
		var light := OmniLight3D.new()
		light.light_color = LIGHT_COLOR
		light.omni_range = 9.0
		light.visible = false
		add_child(light)
		_lights.append(light)
		_light_age.append(INF)


## Impacto en `point` sobre una superficie con normal `normal`.
func play(point: Vector3, normal: Vector3) -> void:
	if not enabled or not is_inside_tree():
		return
	played += 1
	var n := normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP
	var center := point + n * 0.25
	# Destello.
	var slot := _next_flash
	_next_flash = (_next_flash + 1) % MAX_FLASHES
	var mm := _flashes.multimesh
	mm.visible_instance_count = maxi(mm.visible_instance_count, slot + 1)
	mm.set_instance_transform(slot, Transform3D(Basis.IDENTITY, center))
	# Bola explosiva (calor 1) de brillo 1.
	mm.set_instance_color(slot, Color(1.0, 1.0, 0.0, 1.0))
	mm.set_instance_custom_data(slot, Color(_now, _rng.randf_range(0.0, 100.0), FLASH_SIZE_M * _rng.randf_range(0.85, 1.15), FLASH_SECONDS))
	mm.custom_aabb = AABB(center - Vector3.ONE * 4.0, Vector3.ONE * 8.0) if _now - _last_flash_at > FLASH_SECONDS \
		else mm.custom_aabb.merge(AABB(center - Vector3.ONE * 4.0, Vector3.ONE * 8.0))
	_last_flash_at = _now
	_flashes.visible = true
	# Luz.
	var light := _lights[_next_light]
	_light_age[_next_light] = 0.0
	_next_light = (_next_light + 1) % MAX_LIGHTS
	light.global_position = point + n * 0.8
	light.light_energy = LIGHT_ENERGY
	light.visible = true
	# Chispas: hacia fuera de la superficie (la mayoría) y algunas rasantes; pocas rápidas y largas.
	for k in SPARKS:
		var dir := (n * 0.9 + _random_unit()).normalized()
		var f := _rng.randf()
		var speed := lerpf(SPARK_SPEED_MIN, SPARK_SPEED_MAX, f * f)
		var life := _rng.randf_range(SPARK_LIFE_MIN, SPARK_LIFE_MAX)
		var width := _rng.randf_range(0.008, 0.02)
		if k % 9 == 0:
			# Pedacitos incendiarios grandes: más lentos, más gruesos y duran más.
			life *= 1.6
			width = _rng.randf_range(0.02, 0.035)
			speed *= 0.5
		elif k % 3 == 0:
			# Unas pocas muy rápidas y cortas.
			speed *= 2.2
			life *= 0.6
		_sparks.add(center + dir * 0.05, dir * speed, life, width, SPARK_COLOR, life * 0.9)


## Chispas vivas (pruebas y medidas).
func spark_count() -> int:
	return _sparks.count() if _sparks != null else 0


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


func _process(delta: float) -> void:
	_now += delta
	_flash_material.set_shader_parameter("now", _now)
	if _flashes.visible and _now - _last_flash_at > FLASH_SECONDS:
		_flashes.visible = false
		_flashes.multimesh.visible_instance_count = 0
		_next_flash = 0
	for i in _lights.size():
		if _light_age[i] == INF:
			continue
		_light_age[i] += delta
		var t := _light_age[i] / LIGHT_SECONDS
		if t >= 1.0:
			_light_age[i] = INF
			_lights[i].visible = false
		else:
			_lights[i].light_energy = LIGHT_ENERGY * (1.0 - t) * (1.0 - t)


func _random_unit() -> Vector3:
	var z := _rng.randf_range(-1.0, 1.0)
	var a := _rng.randf_range(0.0, TAU)
	var s := sqrt(1.0 - z * z)
	return Vector3(s * cos(a), s * sin(a), z)

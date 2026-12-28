class_name DayCycle
extends Node

## JUG-316 (D630): la hora del día de una escena. Único que mueve el sol y cambia el cielo, la niebla y la luz ambiente.
## - `hour` (0–24) da la altura y el rumbo del sol (latitud del este de Ucrania, a fines de abril); con el sol bajo el
##   horizonte, la misma luz pasa a ser la luna (la cambia de lugar cuando está apagada).
## - A DEFAULT_HOUR la escena se ve exactamente como la dejó su autor: todo lo demás sale de multiplicar lo suyo.
## - Los sombreadores que no reciben las luces de la escena (humo, polvo, tierra que vuela) leen los parámetros globales
##   `day_ambient` (luz del cielo) y `day_light` (cielo y sol), blancos a DEFAULT_HOUR.
## - El reloj avanza con el de la simulación: se detiene con la pausa.
## Solo luz: la percepción de los soldados no cambia con la hora.

signal changed

const DEFAULT_HOUR: float = 11.4
const LATITUDE_DEG: float = 48.6
const DECLINATION_DEG: float = 17.7
const NOON: float = 12.75
## Con el sol más bajo que esto manda la luna; entre las dos alturas, ninguna de las dos alumbra.
const SUN_OUT_DEG: float = -1.0
const MOON_FROM_DEG: float = -2.0
const MOON_FULL_DEG: float = -7.0
const MOON_COLOR := Color(0.62, 0.74, 1.0)
## Energía de la luna llena, como parte de la del sol, y la altura a la que está.
const MOON_SHARE: float = 0.14
const MOON_HEIGHT_DEG := Vector2(28.0, 52.0)
const STARS: int = 1500
## Tamaño del disco en el cielo: con el sol bajo se achica el halo que puso el autor (parte); la luna, en grados.
const LOW_SUN_HALO: float = 0.35
const MOON_DISC_DEG: float = 2.4
const MOON_DISC_CURVE: float = 0.6
## El ojo se acostumbra a la poca luz: todo lo que alumbra sube con (1 / luz) elevado a EYE, hasta EYE_MAX veces. Se sube la
## luz y no la exposición: así las marcas, los letreros y el fuego (que brillan solos) quedan como de día.
const EYE: float = 0.36
const EYE_MAX: float = 3.2
## Por altura del sol (grados): energía del sol, su color, y luz del cielo arriba y en el horizonte (lineal, 1 = de día).
const KEYS: Array[Array] = [
	[-16.0, 0.0, Vector3(1.0, 0.42, 0.2), Vector3(0.010, 0.014, 0.030), Vector3(0.014, 0.019, 0.034)],
	[-8.0, 0.0, Vector3(1.0, 0.42, 0.2), Vector3(0.030, 0.040, 0.085), Vector3(0.075, 0.070, 0.105)],
	[-3.0, 0.0, Vector3(1.0, 0.42, 0.2), Vector3(0.10, 0.12, 0.22), Vector3(0.42, 0.22, 0.17)],
	[-1.0, 0.0, Vector3(1.0, 0.42, 0.2), Vector3(0.17, 0.19, 0.30), Vector3(0.68, 0.34, 0.20)],
	[1.5, 0.3, Vector3(1.0, 0.48, 0.22), Vector3(0.25, 0.27, 0.39), Vector3(0.84, 0.46, 0.27)],
	[5.0, 0.55, Vector3(1.0, 0.62, 0.34), Vector3(0.42, 0.44, 0.56), Vector3(0.95, 0.62, 0.38)],
	[14.0, 0.85, Vector3(1.0, 0.83, 0.62), Vector3(0.74, 0.76, 0.82), Vector3(1.0, 0.86, 0.70)],
	[35.0, 1.0, Vector3.ONE, Vector3.ONE, Vector3.ONE],
]
## Horas con nombre para los botones.
const PRESETS: Array[Array] = [["Amanecer", 5.6], ["Mañana", 8.0], ["Día", DEFAULT_HOUR], ["Tarde", 17.0], ["Atardecer", 19.7],
	["Crepúsculo", 20.6], ["Noche", 0.5]]
## Segundos de juego que pasan por cada segundo de simulación.
const SPEEDS: Array[Array] = [["Detenido", 0.0], ["Normal", 1.0], ["1 minuto por segundo", 60.0], ["10 minutos por segundo", 600.0]]
## A cuántas horas de DEFAULT_HOUR el sol deja de estar corrido hacia donde lo puso el autor de la escena.
const AUTHOR_HOURS: float = 5.0
## Con el reloj normal, cada cuántas horas se vuelve a poner la luz.
const APPLY_STEP: float = 1.0 / 60.0
## Horas por segundo al mantener «,» o «.» (con Mayús, más despacio).
const SCRUB: float = 2.5
const SCRUB_FINE: float = 0.4

## Luz total de la escena ahora, ya subida por `eye` (1 a DEFAULT_HOUR): la leen las cámaras que compensan la exposición.
static var level: float = 1.0
## Cuánto subió la luz por acostumbrarse el ojo (1 de día). Las luces de explosiones, disparos y fuegos se multiplican por
## esto para alumbrar de noche lo que les corresponde al lado de la luna.
static var eye: float = 1.0
## Hora elegida por el usuario en cada escena, para que «Reiniciar» la conserve.
static var _kept: Dictionary = {}

var hour: float = DEFAULT_HOUR
var speed: float = 1.0
## 0 (sin luna) a 1 (llena).
var moon: float = 0.7
var clock: SimulationClock
var environment: Environment
## El ambiente que puso el autor de la escena.
var source: Environment
var sun: DirectionalLight3D

var _key: String = ""
var _tick: int = 0
var _applied: float = -100.0
var _scrub: float = 0.0
var _sky: ProceduralSkyMaterial
var _base: Dictionary = {}


## Lo pone en `scene`, sobre su WorldEnvironment y su sol. null si la escena no tiene los dos.
static func attach(scene: Node, simulation_clock: SimulationClock = null, key: String = "") -> DayCycle:
	var worlds := scene.find_children("*", "WorldEnvironment", true, false)
	var suns := scene.find_children("*", "DirectionalLight3D", true, false)
	if worlds.is_empty() or suns.is_empty() or (worlds[0] as WorldEnvironment).environment == null:
		return null
	var day := DayCycle.new()
	day.name = "DayCycle"
	day.clock = simulation_clock
	day._key = key
	day._take(worlds[0] as WorldEnvironment, suns[0] as DirectionalLight3D)
	scene.add_child(day)
	day.hour = fposmod(float(_kept.get(key, DEFAULT_HOUR)), 24.0)
	day.apply()
	return day


func _init() -> void:
	# También en pausa: la hora se mueve con el juego detenido (el reloj de la simulación no avanza).
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	level = 1.0
	eye = 1.0
	RenderingServer.global_shader_parameter_set(&"day_ambient", Vector3.ONE)
	RenderingServer.global_shader_parameter_set(&"day_light", Vector3.ONE)


## Guarda lo que puso el autor. El ambiente se copia: el recurso lo comparten otras escenas.
func _take(world: WorldEnvironment, light: DirectionalLight3D) -> void:
	sun = light
	source = world.environment
	environment = source.duplicate() as Environment
	# Lo que el autor corrió el sol respecto del de verdad a esa hora: se va perdiendo al alejarse de ella.
	var author := Quaternion(sun.basis.orthonormalized() * _facing(sun_direction(DEFAULT_HOUR)).inverse())
	_base = {"offset": author, "energy": sun.light_energy, "color": sun.light_color, "fog": environment.fog_light_color}
	if environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
		environment.sky = environment.sky.duplicate() as Sky
		_sky = environment.sky.sky_material.duplicate() as ProceduralSkyMaterial
		environment.sky.sky_material = _sky
		for property: StringName in [&"sky_top_color", &"sky_horizon_color", &"ground_bottom_color", &"ground_horizon_color",
				&"sun_angle_max", &"sun_curve"]:
			_base[property] = _sky.get(property)
	world.environment = environment


## Pone la hora elegida por el usuario.
func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)
	_kept[_key] = hour
	apply()


func set_moon(value: float) -> void:
	moon = clampf(value, 0.0, 1.0)
	apply()


func text() -> String:
	var seconds := floori(hour * 3600.0 + 0.001) % 86400
	@warning_ignore("integer_division")
	return "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]


func _process(delta: float) -> void:
	if _scrub != 0.0:
		set_hour(hour + _scrub * delta * (SCRUB_FINE if Input.is_key_pressed(KEY_SHIFT) else SCRUB))
	if clock == null:
		return
	var ticks := clock.tick - _tick
	_tick = clock.tick
	if ticks <= 0 or speed <= 0.0:
		return
	hour = fposmod(hour + ticks * speed / (SimulationClock.TICKS_PER_SECOND * 3600.0), 24.0)
	if absf(hour - _applied) >= APPLY_STEP:
		apply()


## «,» y «.» atrasan y adelantan la hora mientras se mantienen.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.echo or (key.keycode != KEY_COMMA and key.keycode != KEY_PERIOD \
			and key.physical_keycode != KEY_COMMA and key.physical_keycode != KEY_PERIOD):
		return
	var way := -1.0 if key.keycode == KEY_COMMA or key.physical_keycode == KEY_COMMA else 1.0
	if key.pressed:
		_scrub = way
	elif _scrub == way:
		_scrub = 0.0
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_scrub = 0.0


## Hacia dónde está el sol a la hora `at` (unitario; −z norte, +x este).
static func sun_direction(at: float) -> Vector3:
	var turn := deg_to_rad((at - NOON) * 15.0)
	var latitude := deg_to_rad(LATITUDE_DEG)
	var declination := deg_to_rad(DECLINATION_DEG)
	return Vector3(-cos(declination) * sin(turn),
		sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(turn),
		-(cos(latitude) * sin(declination) - sin(latitude) * cos(declination) * cos(turn))).normalized()


static func sun_height(at: float) -> float:
	return rad_to_deg(asin(clampf(sun_direction(at).y, -1.0, 1.0)))


static func _facing(way: Vector3) -> Basis:
	return Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.99 else Vector3.FORWARD)


## [energía, color, cielo arriba, horizonte] con el sol a `height` grados.
static func light_at(height: float) -> Array:
	for i in range(1, KEYS.size()):
		if height < float(KEYS[i][0]):
			var low := KEYS[i - 1]
			var high := KEYS[i]
			var t := clampf(inverse_lerp(float(low[0]), float(high[0]), height), 0.0, 1.0)
			return [lerpf(low[1], high[1], t), (low[2] as Vector3).lerp(high[2], t), (low[3] as Vector3).lerp(high[3], t), (low[4] as Vector3).lerp(high[4], t)]
	return KEYS[-1].slice(1)


func apply() -> void:
	_applied = hour
	var height := sun_height(hour)
	var light := light_at(height)
	var share: float = light[0]
	var tint: Vector3 = light[1]
	var near := 1.0 - smoothstep(0.0, AUTHOR_HOURS, absf(hour - DEFAULT_HOUR))
	var way := Quaternion.IDENTITY.slerp(_base["offset"], near) * sun_direction(hour)
	var base_color: Color = _base["color"]
	if height < SUN_OUT_DEG:
		var night := smoothstep(MOON_FROM_DEG, MOON_FULL_DEG, height)
		share = MOON_SHARE * moon * night
		tint = Vector3(MOON_COLOR.r, MOON_COLOR.g, MOON_COLOR.b)
		base_color = Color.WHITE
		# Enfrente del sol, siempre a buena altura.
		var up := deg_to_rad(lerpf(MOON_HEIGHT_DEG.x, MOON_HEIGHT_DEG.y, clampf(-way.y * 2.0, 0.0, 1.0)))
		var flat := Vector3(-way.x, 0.0, -way.z).normalized()
		way = flat * cos(up) + Vector3.UP * sin(up)
	sun.light_color = Color(base_color.r * tint.x, base_color.g * tint.y, base_color.b * tint.z)
	sun.basis = _facing(way)
	var top: Vector3 = light[2]
	var horizon: Vector3 = light[3]
	var ambient := top * 0.6 + horizon * 0.4
	var direct := tint * share
	eye = clampf(pow(1.0 / maxf(_strength(ambient * 0.45 + direct * 0.55), 0.0001), EYE), 1.0, EYE_MAX)
	top *= eye
	horizon *= eye
	ambient *= eye
	direct *= eye
	sun.light_energy = float(_base["energy"]) * share * eye
	if _sky != null:
		_sky.sky_top_color = _lit(_base[&"sky_top_color"], top)
		_sky.sky_horizon_color = _lit(_base[&"sky_horizon_color"], horizon)
		_sky.ground_bottom_color = _lit(_base[&"ground_bottom_color"], ambient)
		_sky.ground_horizon_color = _lit(_base[&"ground_horizon_color"], horizon)
		_sky.sun_angle_max = MOON_DISC_DEG if height < SUN_OUT_DEG else float(_base[&"sun_angle_max"]) * lerpf(LOW_SUN_HALO, 1.0, smoothstep(0.0, 30.0, height))
		_sky.sun_curve = MOON_DISC_CURVE if height < SUN_OUT_DEG else float(_base[&"sun_curve"])
		var stars := 1.0 - smoothstep(-13.0, -5.0, height)
		if stars > 0.0 and _sky.sky_cover == null:
			_sky.sky_cover = _star_texture()
		_sky.sky_cover_modulate = Color(1, 1, 1, stars)
	environment.fog_light_color = _lit(_base["fog"], ambient)
	var total := ambient * 0.45 + direct * 0.55
	level = _strength(total)
	RenderingServer.global_shader_parameter_set(&"day_ambient", ambient)
	RenderingServer.global_shader_parameter_set(&"day_light", total)
	changed.emit()


static func _strength(light: Vector3) -> float:
	return light.dot(Vector3(0.3, 0.55, 0.15))


## `color` (de pantalla) con la luz multiplicada por `share` (lineal).
static func _lit(color: Color, share: Vector3) -> Color:
	var linear := color.srgb_to_linear()
	return Color(linear.r * share.x, linear.g * share.y, linear.b * share.z, color.a).linear_to_srgb()


static var _stars: ImageTexture


static func _star_texture() -> ImageTexture:
	if _stars != null:
		return _stars
	var image := Image.create_empty(2048, 1024, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 316
	for i in STARS:
		# Repartidas parejo en la esfera (y = altura).
		var row := acos(rng.randf_range(0.0, 1.0)) / PI
		var shine := pow(rng.randf(), 4.0) * 0.8 + 0.12
		var warm := rng.randf()
		image.set_pixel(rng.randi() % 2048, int(row * 1023.0), Color(shine * lerpf(0.8, 1.0, warm), shine * 0.92, shine * lerpf(1.0, 0.8, warm), 1.0))
	_stars = ImageTexture.create_from_image(image)
	return _stars

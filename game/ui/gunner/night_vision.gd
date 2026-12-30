class_name NightVision
extends Node

## JUG-314 (D628; dibujos/vision-nocturna.png): cámara nocturna del artillero, un tubo que amplifica la luz.
## - La escena se dibuja con poca exposición (`environment`) y lo que arde o chispea, `HOT_GAIN` veces más brillante: el
##   parámetro global de sombreadores `night_gain` (0: apagada). Lo leen los sombreadores de fuego, fogonazos y chispas;
##   las chispas además titilan y llevan un disco de brillo alrededor.
## - Cada explosión encandila: vela la imagen desde donde estalló, deja un reflejo e ilumina lo que tiene cerca (`flares`,
##   que dibuja gunner_screen.gdshader). Después el tubo baja la ganancia y la recupera de a poco (`gain`).
## Solo dibujo: nada de esto llega a la simulación.

const GLOBAL: StringName = &"night_gain"
const HOT_GAIN: float = 5.0
const EXPOSURE: float = 0.42
## Parte del brillo del cielo de día.
const SKY_SHARE: float = 0.4
const MAX_FLARES: int = 4
## Fuegos que se muestran con halo: cuántos, y su fuerza por nivel y metro.
const MAX_FIRES: int = 4
const FIRE_REACH: float = 13.0
const FIRE_MAX: float = 0.4
## Fuerza de un encandilamiento: por raíz cúbica de los kg y metro de distancia, y la vida de sus dos partes (s).
const FLARE_REACH: float = 26.0
const FLASH_SECONDS: float = 0.09
const TAIL_SECONDS: float = 0.3
const TAIL_SHARE: float = 0.45
const FLARE_END: float = 1.4
## Lo que encandila el hongo de fuego mientras arde.
const BURN_SHARE: float = 0.5
## Tapado por algo, solo llega el resplandor.
const HIDDEN_SHARE: float = 0.35
const MIN_FLARE: float = 0.03
## Ganancia más baja y cuánto tarda en bajar y en volver (s).
## JUG-315 (el usuario: «que brille más y alrededor se oscurezca la pantalla por este brillo»): 0,38 → 0,2 y 0,12 → 0,04 s.
## Lo que arde no baja con la ganancia (`night_gain` la compensa): se oscurece el resto.
const GAIN_MIN: float = 0.2
const GAIN_DROP_SECONDS: float = 0.04
const GAIN_BACK_SECONDS: float = 1.1
const EYE_MASK: int = 1
## JUG-316: el tubo compensa la luz que falta en la escena (DayCycle.level) hasta esta ganancia.
const BOOST_MAX: float = 24.0

var active: bool = false
var environment: Environment
## Brillo del tubo ahora (1: en reposo).
var gain: float = 1.0
## Cada uno: [punto del mundo, fuerza 0–1, edad en s, semilla, segundos que sigue ardiendo].
var flares: Array[Array] = []
## () -> Array[Vector4]: lo que arde (x, y, z, fuerza).
var burning: Callable
var _clock: float = 0.0
var _day: Environment


func _init() -> void:
	name = "NightVision"
	set_process(false)


## Prende o apaga la cámara. `day`: el ambiente del mapa, del que sale el de la noche.
func set_active(on: bool, day: Environment = null) -> void:
	if active == on:
		return
	active = on
	set_process(on)
	RenderingServer.global_shader_parameter_set(GLOBAL, HOT_GAIN / boost() if on else 0.0)
	flares.clear()
	gain = 1.0
	_day = day if on else null
	if on:
		environment = _build(day)


func _exit_tree() -> void:
	set_active(false)


## Cuánto amplifica por la hora: 1 de día.
static func boost() -> float:
	return clampf(1.0 / maxf(DayCycle.level, 0.001), 1.0, BOOST_MAX)


static func _build(day: Environment) -> Environment:
	var env: Environment = day.duplicate() if day != null else Environment.new()
	env.background_energy_multiplier *= SKY_SHARE
	env.ambient_light_energy *= 0.8 / SKY_SHARE
	# JUG-335: el tubo amplificaría la bruma iluminada y velaría toda la imagen.
	env.volumetric_fog_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = EXPOSURE
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_normalized = false
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 1.6
	for level: Array in [[0, 0.0], [1, 0.35], [2, 0.6], [3, 0.8], [4, 0.8], [5, 0.6], [6, 0.35]]:
		env.set_glow_level(level[0], level[1])
	return env


## Una explosión de `kg` en `point`, vista por `camera` con aumento `zoom`. `burn`: segundos que queda ardiendo (hongo).
func flash_at(point: Vector3, kg: float, camera: Camera3D, zoom: float, burn: float = 0.0) -> void:
	if not active or camera == null:
		return
	var away := point - camera.global_position
	var distance := maxf(away.length(), 1.0)
	var strength := clampf(FLARE_REACH * pow(maxf(kg, 0.001), 1.0 / 3.0) / distance * sqrt(zoom), 0.0, 1.0)
	# Fuera de cuadro, menos cuanto más lejos del centro.
	var off := rad_to_deg((-camera.global_basis.z).angle_to(away)) / maxf(camera.fov, 1.0)
	strength *= 1.0 - smoothstep(0.7, 2.2, off)
	if strength > MIN_FLARE and _is_hidden(camera, point):
		strength *= HIDDEN_SHARE
	if strength <= MIN_FLARE:
		return
	# Con el tubo ya cerrado, encandila menos: en una ráfaga se sigue viendo el blanco.
	flares.append([point, strength * gain, 0.0, randf(), burn])
	if flares.size() > MAX_FLARES:
		flares.pop_front()


static func _is_hidden(camera: Camera3D, point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point + Vector3.UP * 0.8, EYE_MASK)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and (hit["position"] as Vector3).distance_to(point) > 4.0


static func brightness(age: float, burn: float = 0.0) -> float:
	if age >= FLARE_END:
		return 0.0
	var fire := BURN_SHARE * (1.0 - smoothstep(burn * 0.3, burn * 1.15, age)) if burn > 0.0 else 0.0
	return maxf(fire, ((1.0 - TAIL_SHARE) * exp(-age / FLASH_SECONDS) + TAIL_SHARE * exp(-age / TAIL_SECONDS)) * (1.0 - smoothstep(FLARE_END * 0.6, FLARE_END, age)))


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	var light := 0.0
	for flare in flares:
		light += float(flare[1]) * maxf(exp(-float(flare[2]) / 0.25), brightness(flare[2], flare[4]))
		flare[2] += delta
	flares = flares.filter(func(flare: Array) -> bool: return flare[2] < FLARE_END)
	var target := lerpf(1.0, GAIN_MIN, clampf(light * 1.5, 0.0, 1.0))
	gain = lerpf(gain, target, 1.0 - exp(-delta / (GAIN_DROP_SECONDS if target < gain else GAIN_BACK_SECONDS)))
	if environment != null:
		environment.tonemap_exposure = EXPOSURE * gain * boost()
		# El cielo es el mismo recurso; la niebla está copiada.
		if _day != null:
			environment.fog_light_color = _day.fog_light_color
	if active:
		RenderingServer.global_shader_parameter_set(GLOBAL, HOT_GAIN / (gain * boost()))


## Para gunner_screen.gdshader: por encandilamiento, (x, y en la imagen 0–1, fuerza ahora, semilla). `screen`: la parte de
## la ventana (px) que ocupa la imagen. Después, los fuegos, con semilla −1.
func flare_data(camera: Camera3D, screen: Rect2, zoom: float = 1.0) -> PackedVector4Array:
	var list := PackedVector4Array()
	for flare in flares:
		var point: Vector3 = flare[0] + Vector3.UP * 0.6
		var at := _on_screen(camera, point, screen)
		list.append(Vector4(at.x, at.y, float(flare[1]) * brightness(flare[2], flare[4]), flare[3]))
	list.resize(MAX_FLARES)
	list.append_array(_fire_data(camera, screen, zoom))
	list.resize(MAX_FLARES + MAX_FIRES)
	return list


static func _on_screen(camera: Camera3D, point: Vector3, screen: Rect2) -> Vector2:
	if camera.is_position_behind(point) or screen.size.x <= 0.0:
		return Vector2(0.5, -1.0)
	return (camera.unproject_position(point) - screen.position) / screen.size


func _fire_data(camera: Camera3D, screen: Rect2, zoom: float) -> Array[Vector4]:
	var found: Array[Vector4] = []
	if not burning.is_valid():
		return found
	for spot: Vector4 in burning.call():
		var point := Vector3(spot.x, spot.y, spot.z)
		if camera.is_position_behind(point):
			continue
		var at := _on_screen(camera, point, screen)
		if absf(at.x - 0.5) > 1.0 or absf(at.y - 0.5) > 1.0:
			continue
		var strength := minf(spot.w * FIRE_REACH / maxf(camera.global_position.distance_to(point), 4.0) * sqrt(zoom), FIRE_MAX)
		# Tiembla, cada uno a su ritmo.
		var pace := _clock + spot.x * 3.1 + spot.z * 1.7
		strength *= 0.82 + 0.11 * sin(pace * 17.0) + 0.07 * sin(pace * 41.0)
		if _is_hidden(camera, point):
			strength *= HIDDEN_SHARE
		found.append(Vector4(at.x, at.y, strength, -1.0))
	found.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.z > b.z)
	found.resize(mini(found.size(), MAX_FIRES))
	return found

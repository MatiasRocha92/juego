class_name ShotSounds
extends RefCounted

## Sonido de los disparos de infantería (doc 20 §4, JUG-194 S-2). Escucha `Soldier.shot_fired(origen,
## fin)` y arma la receta por capas, cada una con su regla y su hora de llegada:
## - **estampido** del arma (`shot/`), desde el tirador: distancia en el suelo / 343;
## - **mecánica** (`mech/`), solo a menos de `mech_range_m` de distancia de tono (la agrega SoundService);
## - **crack**, si la bala es supersónica y pasa a menos de 25 m del punto de escucha, desde el punto de
##   paso más cercano: tiempo de vuelo de la bala hasta ahí + distancia al oyente / 343. Con el tirador
##   lejos, el crack llega antes que el estampido;
## - **impacto** según el material donde paró la bala (ImpactSurface): tiempo de vuelo + distancia / 343;
## - **cola o eco**: la de S-1c.
## Los disparos más lejanos que `background_from_m` (distancia de tono) no suenan sueltos: van al
## «tiroteo de fondo» (BackgroundFirefight), que cuesta casi nada por disparo.
## JUG-203: salvo los de un arma con grabación lejana (`far/`) mientras sean pocos: hasta
## FAR_SOLO_PER_S por segundo (con un margen de FAR_SOLO_BURST seguidos) suenan sueltos con esa
## grabación, como un disparo aislado a lo lejos; los que sobran (un combate grande) van al fondo.
## Solo presentación: lee el disparo y la física, nunca escribe en la simulación.

const CRACK_RADIUS_M: float = 25.0
## Una bala que paró antes de su alcance máximo tocó algo (m de margen).
const HIT_EPSILON_M: float = 0.05
const TEST_SHOT_ID: String = "test_shot"
const TEST_CRACK_ID: String = "test_crack"
## JUG-203: disparos lejanos con grabación lejana que pueden sonar sueltos por segundo, y seguidos.
const FAR_SOLO_PER_S: float = 6.0
const FAR_SOLO_BURST: float = 6.0

var service: SoundService
var test_shot: SoundEventDefinition
var test_crack: SoundEventDefinition
## Impacto de prueba por material.
var test_impacts: Dictionary = {}
## Medidas: disparos recibidos, sonados sueltos, al fondo, cracks e impactos programados.
var shots: int = 0
var near_shots: int = 0
var background_shots: int = 0
var cracks: int = 0
var impacts: int = 0
## JUG-203: disparos lejanos que sonaron sueltos con la grabación lejana, y los que fueron al fondo
## aunque tenían grabación lejana (demasiados a la vez).
var far_solo_shots: int = 0
var far_crowded_shots: int = 0
## JUG-203: el impacto de la bala. Solo el laboratorio lo apaga (casilla «Impacto de la bala»).
var play_impacts: bool = true
## Cupo de disparos lejanos sueltos (fichas) y hora del reloj de sonido en que se recargó.
var _far_tokens: float = FAR_SOLO_BURST
var _far_refill_at: float = 0.0
## Alcance del impacto que más lejos se oye (se calcula una vez).
var _impact_range: float = -1.0


func _init(owner: SoundService) -> void:
	service = owner
	test_shot = SoundEventDefinition.new()
	test_shot.event_id = TEST_SHOT_ID
	test_shot.display_name = "Disparo de prueba"
	test_shot.category = SoundEventDefinition.Category.WEAPONS
	test_shot.volume_db = -8.0
	test_shot.audible_range_m = 2500.0
	test_shot.pitch_random_semitones = 0.6
	test_shot.priority = 50
	test_shot.max_instances = 12
	for i in 3:
		test_shot.variants.append(TestTones.shot(i))
	test_shot.mech_variants.append(TestTones.mech(0))
	test_shot.mech_variants.append(TestTones.mech(1))
	test_crack = SoundEventDefinition.new()
	test_crack.event_id = TEST_CRACK_ID
	test_crack.display_name = "Crack de prueba"
	test_crack.category = SoundEventDefinition.Category.WEAPONS
	test_crack.volume_db = -6.0
	test_crack.reference_distance_m = 5.0
	test_crack.audible_range_m = 120.0
	test_crack.pitch_random_semitones = 1.0
	test_crack.priority = 70
	test_crack.cooldown_s = 0.02
	test_crack.layers = SoundEventDefinition.LAYER_MAIN
	for i in 3:
		test_crack.variants.append(TestTones.crack(i))
	for material in ImpactSurface.MATERIALS:
		var definition := SoundEventDefinition.new()
		definition.event_id = "test_impact_" + material
		definition.display_name = "Impacto de prueba (%s)" % material
		definition.category = SoundEventDefinition.Category.IMPACTS
		definition.volume_db = -14.0
		definition.reference_distance_m = 5.0
		definition.audible_range_m = 150.0
		definition.pitch_random_semitones = 1.0
		definition.priority = 30
		definition.material_ids = PackedStringArray([material])
		for i in 3:
			definition.variants.append(TestTones.impact(material, i))
		test_impacts[material] = definition


## Ficha del disparo de un arma: la de la biblioteca (`weapon_ids`) o la de prueba.
func shot_definition(weapon: WeaponDefinition) -> SoundEventDefinition:
	if weapon != null and service.library != null:
		var definition: SoundEventDefinition = service.library.by_weapon.get(weapon.weapon_id)
		if definition == null:
			# JUG-251: una ficha unida por `source_ids` («weapon:<id>»).
			definition = service.library.definition_for_source(SoundSource.weapon_key(weapon.weapon_id))
		if definition != null and not definition.variants.is_empty():
			return definition
	return test_shot


func crack_definition(shot: SoundEventDefinition) -> SoundEventDefinition:
	if not shot.crack_event_id.is_empty() and service.library != null:
		var definition: SoundEventDefinition = service.library.by_event.get(shot.crack_event_id)
		if definition != null and not definition.variants.is_empty():
			return definition
	return test_crack


func impact_definition(material: String) -> SoundEventDefinition:
	if service.library != null:
		var definition: SoundEventDefinition = service.library.by_material.get(material)
		if definition != null and not definition.variants.is_empty():
			return definition
	return test_impacts.get(material, test_impacts["dirt"])


## Un disparo de `weapon` (puede ser null) desde `origin` que paró en `end`. `shooter_id` (JUG-209): id
## del tirador; el estampido lleva su firma y corta la cola de su disparo anterior si es una ráfaga
## (el crack y el impacto son de la bala: no llevan firma).
## JUG-251: `override` (opcional) es la ficha que suena en lugar de la del arma (el arma de un vehículo con ficha
## propia); el alcance para el impacto sigue siendo el de `weapon`.
func on_shot(origin: Vector3, end: Vector3, weapon: WeaponDefinition, shooter_id: String = "",
		override: SoundEventDefinition = null) -> void:
	shots += 1
	var definition := override if override != null and not override.variants.is_empty() else shot_definition(weapon)
	service.refresh_listener_state()
	var listener := service.listener
	var speed := maxf(definition.bullet_speed_mps, 1.0)
	if speed > SoundPropagation.SPEED_OF_SOUND:
		_crack(origin, end, definition, speed, listener)
	var hit := weapon == null or origin.distance_to(end) < weapon.max_range - HIT_EPSILON_M
	if hit and play_impacts:
		_impact(origin, end, speed, listener)
	# Estampido: suelto si está cerca; si no, al tiroteo de fondo.
	var ground := SoundPropagation.ground_distance(origin, listener.ground_point)
	var range_m := definition.effective_range_m()
	if not SoundPropagation.in_range(ground, range_m):
		return
	var tone := SoundPropagation.tone_distance(ground, listener.camera_height, service.zoom_factor)
	if tone >= service.settings.background_from_m:
		# JUG-203: pocos disparos lejanos de un arma con grabación lejana suenan sueltos con ella.
		if definition.has_far():
			if _take_far_token():
				far_solo_shots += 1
				_play_report(definition, origin, shooter_id)
				return
			far_crowded_shots += 1
		background_shots += 1
		var gain := definition.volume_db + SoundPropagation.distance_gain_db(tone, definition.reference_distance_m,
			range_m)
		service.background.add(origin, listener.ground_point, service.clock + SoundPropagation.arrival_delay(ground),
			gain, tone)
		return
	near_shots += 1
	_play_report(definition, origin, shooter_id)


func _play_report(definition: SoundEventDefinition, origin: Vector3, shooter_id: String) -> void:
	if shooter_id.is_empty():
		service.play_cue(definition, origin)
	else:
		service.play_cue(definition, origin, {"shooter": shooter_id})


## JUG-203: gasta un lugar del cupo de disparos lejanos sueltos (se recarga FAR_SOLO_PER_S por segundo
## del reloj de sonido, hasta FAR_SOLO_BURST). Devuelve si había lugar.
func _take_far_token() -> bool:
	var now := service.clock
	_far_tokens = minf(_far_tokens + maxf(now - _far_refill_at, 0.0) * FAR_SOLO_PER_S, FAR_SOLO_BURST)
	_far_refill_at = now
	if _far_tokens < 1.0:
		return false
	_far_tokens -= 1.0
	return true


## Crack: si la bala pasa por el costado del punto de escucha (no si paró antes o si el oyente está
## detrás del tirador). Se mide en el plano del suelo, como la demora.
func _crack(origin: Vector3, end: Vector3, shot: SoundEventDefinition, speed: float,
		listener: SoundListenerState) -> void:
	var o := Vector2(origin.x, origin.z)
	var segment := Vector2(end.x, end.z) - o
	var length_sq := segment.length_squared()
	if length_sq < 1.0:
		return
	var l := Vector2(listener.ground_point.x, listener.ground_point.z)
	var t := (l - o).dot(segment) / length_sq
	if t <= 0.0 or t >= 1.0:
		return
	var closest := o + segment * t
	var miss := closest.distance_to(l)
	if miss > CRACK_RADIUS_M:
		return
	var flight := sqrt(length_sq) * t / speed
	var at := Vector3(closest.x, lerpf(origin.y, end.y, t), closest.y)
	cracks += 1
	service.play_cue(crack_definition(shot), at, {"arrival_delay": flight + miss / SoundPropagation.SPEED_OF_SOUND})


## Impacto: el material se mira con un rayo corto solo si el impacto entra en su alcance.
func _impact(origin: Vector3, end: Vector3, speed: float, listener: SoundListenerState) -> void:
	var ground := SoundPropagation.ground_distance(end, listener.ground_point)
	if _impact_range < 0.0:
		_impact_range = 0.0
		for definition: SoundEventDefinition in test_impacts.values():
			_impact_range = maxf(_impact_range, definition.audible_range_m)
		if service.library != null:
			for definition: SoundEventDefinition in service.library.by_material.values():
				_impact_range = maxf(_impact_range, definition.audible_range_m)
	if ground >= _impact_range:
		return
	var space := service.voices.get_world_3d().direct_space_state if service.voices.is_inside_tree() else null
	var material := ImpactSurface.classify(space, origin, end)
	impacts += 1
	service.play_cue(impact_definition(material), end, {"extra_delay": origin.distance_to(end) / speed,
		"material": material})

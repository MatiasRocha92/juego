class_name ShellSounds
extends RefCounted

## Sonido del fuego indirecto y de las explosiones (doc 20 §4, JUG-195 S-3). Receta, por orden de llegada:
## - **disparo lejano** de la pieza (`launch/`), desde donde está (a km del blanco): se oye en todo el
##   mapa, lejano y grave (D411); llega a la distancia / 343;
## - **silbido** de llegada (`whistle/`; el Grad, un soplido): solo cerca del lugar del impacto. Se
##   programa para que termine justo cuando llega el sonido de la explosión;
## - **explosión** y **cola o eco** (S-1);
## - **tierra y escombros** que caen (`debris/`): un momento después de la explosión, solo cerca; también
##   en granadas y minas.
## Escucha `IndirectFireService.launched` y `ExplosionService.exploded`; nunca escribe en la simulación.

## Los escombros empiezan a caer un poco después del golpe (s).
const DEBRIS_DELAY_S: float = 0.25
## Si falta menos que esta parte del silbido para el impacto, no se toca (sonaría cortado).
const MIN_WHISTLE_SHARE: float = 0.4

var service: SoundService
## Sonidos de prueba: disparo por tipo de pieza (`ExplosiveDefinition.LaunchKind`), silbido de
## proyectil, soplido de cohete y escombros.
var test_launch: Dictionary = {}
var test_whistle: SoundEventDefinition
var test_rocket: SoundEventDefinition
var test_debris: SoundEventDefinition
## Medidas.
var launches: int = 0
var whistles: int = 0
var whistles_skipped: int = 0
var debris: int = 0

## Fichas de una capa armadas a partir de una ficha de la biblioteca (instance_id * 8 + capa).
var _layer_cache: Dictionary = {}


func _init(owner: SoundService) -> void:
	service = owner
	for kind in [ExplosiveDefinition.LaunchKind.MORTAR, ExplosiveDefinition.LaunchKind.GUN,
			ExplosiveDefinition.LaunchKind.ROCKET]:
		var launch := _launch_template("test_launch_%d" % kind, "Disparo lejano de prueba")
		for i in 3:
			launch.variants.append(TestTones.launch(kind, i))
		test_launch[kind] = launch
	test_whistle = _whistle_template("test_whistle", "Silbido de prueba")
	test_rocket = _whistle_template("test_rocket_incoming", "Cohete que llega (prueba)")
	for i in 3:
		test_whistle.variants.append(TestTones.whistle(i))
		test_rocket.variants.append(TestTones.rocket_incoming(i))
	test_debris = _debris_template("test_debris", "Escombros de prueba")
	for i in 3:
		test_debris.variants.append(TestTones.debris(i))


## La pieza disparó: `seconds_to_impact` s de simulación hasta la explosión en `target`.
func on_launched(explosive: ExplosiveDefinition, launch_point: Vector3, target: Vector3,
		seconds_to_impact: float) -> void:
	var base: SoundEventDefinition = service.explosion_definitions.get(explosive.explosive_id, null)
	var launch := _layer(base, SoundEventDefinition.LAYER_LAUNCH)
	if launch == null:
		launch = test_launch.get(explosive.launch_kind, test_launch[ExplosiveDefinition.LaunchKind.GUN])
	launches += 1
	service.play_cue(launch, launch_point)
	var whistle := _layer(base, SoundEventDefinition.LAYER_WHISTLE)
	if whistle == null:
		whistle = test_rocket if explosive.launch_kind == ExplosiveDefinition.LaunchKind.ROCKET else test_whistle
	service.refresh_listener_state()
	var ground := SoundPropagation.ground_distance(target, service.listener.ground_point)
	var tone := SoundPropagation.tone_distance(ground, service.listener.camera_height, service.zoom_factor)
	if tone >= whistle.audible_range_m:
		return
	var length := whistle.variants[0].get_length()
	if seconds_to_impact < length * MIN_WHISTLE_SHARE:
		whistles_skipped += 1
		return
	# Termina cuando llega la explosión: impacto + distancia / 343.
	var arrival := maxf(seconds_to_impact - length, 0.0) + SoundPropagation.arrival_delay(ground)
	whistles += 1
	service.play_cue(whistle, target, {"arrival_delay": arrival})


## Una explosión ya sonó: agrega los escombros si está cerca. `base` es la ficha de la explosión (o
## null: la de prueba) y `volume_offset_db` el ajuste por carga de la de prueba.
func on_exploded(origin: Vector3, base: SoundEventDefinition, volume_offset_db: float) -> void:
	var definition := _layer(base, SoundEventDefinition.LAYER_DEBRIS)
	if definition == null:
		definition = test_debris
	service.refresh_listener_state()
	var ground := SoundPropagation.ground_distance(origin, service.listener.ground_point)
	if SoundPropagation.tone_distance(ground, service.listener.camera_height, service.zoom_factor) >= definition.audible_range_m:
		return
	debris += 1
	service.play_cue(definition, origin, {"extra_delay": DEBRIS_DELAY_S, "volume_offset_db": volume_offset_db})


## JUG-199: olvida las fichas de capa ya armadas. El laboratorio de sonido la llama cuando cambia una
## perilla o una grabación de una ficha, así el próximo disparo usa los valores nuevos.
func forget_layers() -> void:
	_layer_cache.clear()


## La ficha de una capa armada desde `base` (sus grabaciones de esa capa), o null si no tiene.
func _layer(base: SoundEventDefinition, layer: int) -> SoundEventDefinition:
	if base == null:
		return null
	var key := base.get_instance_id() * 8 + int(log(float(layer)) / log(2.0))
	if _layer_cache.has(key):
		return _layer_cache[key]
	var streams := base.streams_for(layer)
	var definition: SoundEventDefinition = null
	if not streams.is_empty():
		var id := "%s_%s" % [base.event_id, SoundEventDefinition.LAYER_FOLDERS[layer][0]]
		match layer:
			SoundEventDefinition.LAYER_LAUNCH:
				definition = _launch_template(id, base.display_name)
				definition.volume_db = base.launch_volume_db
				definition.audible_range_m = base.launch_range_m
			SoundEventDefinition.LAYER_WHISTLE:
				definition = _whistle_template(id, base.display_name)
				definition.audible_range_m = base.whistle_range_m
			_:
				definition = _debris_template(id, base.display_name)
				definition.audible_range_m = base.debris_range_m
		definition.pitch_random_semitones = base.pitch_random_semitones
		definition.volume_variation_db = base.volume_variation_db
		definition.variants = streams
	_layer_cache[key] = definition
	return definition


func _launch_template(id: String, name: String) -> SoundEventDefinition:
	var definition := SoundEventDefinition.new()
	definition.event_id = id
	definition.display_name = name
	definition.category = SoundEventDefinition.Category.WEAPONS
	definition.layers = SoundEventDefinition.LAYER_MAIN | SoundEventDefinition.LAYER_TAIL
	definition.reference_distance_m = 100.0
	definition.audible_range_m = 20000.0
	definition.priority = 60
	definition.pitch_random_semitones = 1.0
	definition.cooldown_s = 0.05
	return definition


func _whistle_template(id: String, name: String) -> SoundEventDefinition:
	var definition := SoundEventDefinition.new()
	definition.event_id = id
	definition.display_name = name
	definition.category = SoundEventDefinition.Category.EXPLOSIONS
	definition.layers = SoundEventDefinition.LAYER_MAIN
	definition.volume_db = -6.0
	definition.reference_distance_m = 30.0
	definition.audible_range_m = 300.0
	definition.priority = 85
	definition.pitch_random_semitones = 1.5
	definition.cooldown_s = 0.0
	definition.max_instances = 12
	return definition


func _debris_template(id: String, name: String) -> SoundEventDefinition:
	var definition := SoundEventDefinition.new()
	definition.event_id = id
	definition.display_name = name
	definition.category = SoundEventDefinition.Category.IMPACTS
	definition.layers = SoundEventDefinition.LAYER_MAIN
	definition.volume_db = -10.0
	definition.reference_distance_m = 15.0
	definition.audible_range_m = 250.0
	definition.priority = 35
	definition.pitch_random_semitones = 1.5
	definition.max_instances = 12
	return definition

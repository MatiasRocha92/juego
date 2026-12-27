class_name SoundService
extends Node

## Entrada única del sonido del jugador (doc 20, JUG-182 S-1a y S-1b). Escucha eventos del juego,
## calcula cuándo llega cada sonido al punto de escucha (distancia en el suelo / 343 m/s) y lo
## reproduce en ese momento. Es solo presentación: nunca cambia la simulación ni usa la semilla de la
## batalla.
##
## Uso: `add_child(sound)`, luego `sound.setup(camera)` y `sound.connect_explosions(explosions)`.
## La hora del sonido avanza con el `delta` de `_process`: va con la cámara lenta (Engine.time_scale)
## y se congela con el juego en pausa.
##
## S-1b: antes de sonar, cada sonido pasa por:
## - el enfriamiento (la misma ficha en el mismo lugar hace muy poco: se descarta);
## - la mezcla HDR (como Battlefield): si llega mucho más bajo que el sonido más fuerte reciente, no se
##   oiría y no se reproduce;
## - la elección de grabación y tono (SoundVariantPicker);
## - el gestor de voces (límites y robo por puntaje).
## Cámara lenta (D416): según `mix_settings.tres`, el sonido del mundo se vuelve grave y lento o se
## silencia. Solo toca las voces del mundo y sus buses, nunca la interfaz.
##
## S-1c (lejanía sintetizada, D412): con la distancia de tono cada sonido elige una banda (agudos
## cortados, golpe aplastado) y reparte su volumen entre el sonido directo y una segunda voz que va
## solo al eco del entorno del lugar del disparo (D416). De lejos se oye sobre todo el eco. Si la ficha
## tiene grabación lejana real, la mezcla con la de cerca en su tramo.
##
## S-4 (edificios, JUG-197): si el mapa pasa sus edificios (`buildings`), lo que suena dentro de uno se
## oye apagado a través de sus paredes (misma regla que el oído de los soldados, D269) y más claro si
## sale por una puerta, ventana o brecha cercana (SoundOcclusion).
## S-4b (JUG-198): también se apaga lo que tiene otras casas en el medio (la fuente afuera o adentro):
## cada pared cruzada cuenta como el doble de distancia, menos de lejos y nada desde 300 m.
## S-4c (JUG-200): si el sonido puede rodear esas casas por las esquinas (por la calle) y eso cuesta
## menos que atravesarlas, llega por el rodeo: claro, con menos agudos por cada esquina, algo más de eco
## de calle y la demora del camino más largo. Variación de volumen al azar por ficha.
## JUG-203: la cola grabada (`tail/`) suena como capa propia, seca y junto con el disparo (con su propia
## caída por distancia y el mismo filtro y oclusión que el principal); el eco del entorno va aparte.
## Con grabación lejana (`far/`) la ficha se oye hasta `far_range_m`: pasado el alcance de la de cerca
## suena solo la lejana.

## Señales para el laboratorio y las pruebas.
signal cue_scheduled(report: SoundCueReport)
signal cue_played(report: SoundCueReport)

## Ficha de prueba de las explosiones sin ficha propia: el golpe de TestTones.
const TEST_EXPLOSION_ID: String = "test_explosion"
## Carga (kg) con la que la explosión de prueba suena con el volumen de la ficha; menos carga, más baja.
const TEST_REFERENCE_CHARGE_KG: float = 6.8
const TEST_MIN_OFFSET_DB: float = -18.0
## Grabaciones distintas del golpe de prueba (para oír que no se repite la misma).
const TEST_EXPLOSION_VARIANTS: int = 3
## «Mismo lugar» para el enfriamiento (m).
const COOLDOWN_RADIUS_M: float = 1.5
## Categorías que entran en la mezcla HDR: el combate. Las voces de los soldados, el ambiente y la
## interfaz no se tapan.
## S-4c (JUG-200): eco de más cuando el sonido llega rodeando por la calle (parte del volumen que pasa
## del sonido directo al eco: el «cañón urbano» de las fachadas).
const STREET_TAIL_BONUS: float = 0.1
## JUG-209: tiradores recordados para cortar las colas de sus ráfagas (luego se olvidan los viejos).
const BURST_TAILS_MAX: int = 256
const HDR_CATEGORIES: Array[int] = [
	SoundEventDefinition.Category.WEAPONS,
	SoundEventDefinition.Category.EXPLOSIONS,
	SoundEventDefinition.Category.IMPACTS,
]

## Enfriamiento de una ficha: lugares recientes (x, z, hora) en orden de hora; `head` salta los vencidos.
class RecentPlaces:
	extends RefCounted
	var places := PackedVector3Array()
	var head: int = 0


## JUG-209: colas del último disparo de un tirador (para cortarlas si sigue la ráfaga).
class BurstTail:
	extends RefCounted
	var at: float = 0.0
	var voices := PackedInt32Array()
	var serials := PackedInt64Array()


## Peso del alto de la cámara en la distancia de tono (D409). Lo fija `mix_settings.tres`.
var zoom_factor: float = 1.0
## Entorno del mapa (SoundMixer.EchoSpace): lo fija el mapa o el laboratorio.
var environment: SoundMixer.EchoSpace = SoundMixer.EchoSpace.FIELD
## Opcional: entorno de cada lugar, `func(posición: Vector3) -> int` (zonas del creador de mapas).
var environment_provider: Callable = Callable()
## Hora del sonido (s). Avanza en `_process` salvo con `manual_clock` (pruebas: `advance`).
var clock: float = 0.0
var manual_clock: bool = false
var listener := SoundListenerState.new()
var settings: SoundMixSettings
var voices: VoicePool
## Elige grabación y tono, con su propia semilla (nunca la de la batalla).
var picker := SoundVariantPicker.new()
var scheduler := SoundScheduler.new()
var audio_listener: AudioListener3D
## Ficha por `explosive_id`.
var explosion_definitions: Dictionary = {}
var test_explosion: SoundEventDefinition
## Carpeta de las fichas (S-1d). Se cambia antes de `setup` (pruebas).
var library_root: String = SoundLibrary.DEFAULT_ROOT
var library: SoundLibrary
## Disparos de infantería (S-2) y tiroteo de fondo.
var shots: ShotSounds
var background: BackgroundFirefight
## Fuego indirecto y escombros (S-3).
var shells: ShellSounds
## JUG-251: vehículos (disparo, motor, orugas, lanzahumos, daño) y cohetes. Solo escucha.
var vehicle_sounds: VehicleSounds
## Edificios del mapa (S-4): el mapa pasa su lista (la misma del despachador); solo se lee.
var buildings: Array[Building] = []
## Fuentes dentro de edificios: paredes, aberturas y caché (S-4).
var occlusion := SoundOcclusion.new()
## Medidas: tiempo del último `advance` (µs).
var last_advance_usec: int = 0
## Cámara lenta: 0 = sonido normal, 1 = silenciado del todo (modo «silenciar»).
var slow_motion_mute_level: float = 0.0
## JUG-203: anotar en cada informe por qué no sonó cada capa (`SoundCueReport.missing`). Solo el
## laboratorio lo enciende: en la partida no gasta nada.
var explain_layers: bool = false
## JUG-209: colas de ráfaga cortadas (medida).
var burst_tail_cuts: int = 0
## JUG-212: «color» de la firma por tirador: copias ecualizadas de las grabaciones (SoundColorCache).
## `shooter_colors` lo apaga (medidas y comparaciones); la perilla de cada ficha es `shooter_signature`.
var colors := SoundColorCache.new()
var shooter_colors: bool = true

var _camera: TacticalCamera
## JUG-251: fuentes del juego descubiertas en las definiciones (se arma la primera vez que se pide) y sonidos
## provisionales por clave de fuente.
var _sources: SoundSourceRegistry
var _provisional: Dictionary = {}
var _manual_listener: bool = false
var _warned: Dictionary = {}
var _explosion_sources: Array[ExplosionService] = []
## Soldados escuchados → su función conectada (para desconectarla).
var _shot_sources: Dictionary = {}
## Servicios de fuego indirecto escuchados → su función conectada.
var _indirect_sources: Dictionary = {}
## Mezcla HDR: el volumen más fuerte reciente (dB) y a qué hora del reloj de sonido sonó.
var _hdr_mark_db: float = SoundPropagation.SILENCE_DB
var _hdr_mark_time: float = -INF
## Enfriamiento: por ficha (id de instancia), lugares (x, z) y horas de lo último encolado.
var _recent: Dictionary = {}
## Volumen de los buses del mundo antes de silenciarlos por la cámara lenta.
var _unmuted_db: Dictionary = {}
var _last_real_usec: int = 0
## JUG-209: por clave de tirador, las colas de su último disparo (BurstTail).
var _burst_tails: Dictionary = {}


## Llamar después de agregarlo al árbol. `camera` null: el punto de escucha se fija con
## `set_listener_point` (si no, queda en el origen y avisa una vez). `mix` null: la ficha
## `assets/sound/mix_settings.tres` (o los valores por defecto si no existe).
func setup(camera: TacticalCamera = null, voice_count: int = VoicePool.DEFAULT_VOICES,
		mix: SoundMixSettings = null) -> void:
	settings = mix if mix != null else SoundMixSettings.load_default()
	SoundMixer.setup(settings)
	zoom_factor = settings.zoom_factor
	_camera = camera
	voices = VoicePool.new()
	voices.name = "Voices"
	add_child(voices)
	voices.setup(voice_count, settings)
	audio_listener = AudioListener3D.new()
	audio_listener.name = "Listener"
	voices.add_child(audio_listener)
	audio_listener.make_current()
	test_explosion = _make_test_explosion()
	load_library()
	background = BackgroundFirefight.new()
	background.name = "BackgroundFirefight"
	add_child(background)
	background.setup(TestTones.firefight_bed())
	shots = ShotSounds.new(self)
	shells = ShellSounds.new(self)
	vehicle_sounds = VehicleSounds.new(self)
	_prepare_provisional()
	_refresh_listener(false)


## JUG-288 (D550): las fuentes sin grabación usan sonidos de prueba que se sintetizan muestra por muestra; hacerlo la primera
## vez que suenan frenaba el juego (la deflagración de un vehículo: 167 ms). Se arman en otro hilo al empezar.
func _prepare_provisional() -> void:
	var makers: Dictionary = {}
	for source: SoundSource in sources().missing(library):
		match String(source.provisional):
			"engine":
				makers["engine"] = TestTones.engine_loop
			"tracks":
				makers["tracks"] = TestTones.tracks_loop
			"tires":
				makers["tires"] = TestTones.tires_loop
			"tire_flap":
				makers["tire_flap"] = TestTones.tire_flap_loop
			"rim":
				makers["rim"] = TestTones.rim_loop
			"tire_burst":
				makers["tire_burst"] = TestTones.tire_burst
			"tire_hiss":
				makers["tire_hiss"] = TestTones.tire_hiss
			"roar":
				for i in 3:
					makers["roar%d" % i] = TestTones.roar.bind(i)
			"smoke_pop":
				for i in 3:
					makers["pop%d" % i] = TestTones.smoke_pop.bind(i)
	if not makers.is_empty():
		_tones_task = WorkerThreadPool.add_task(func() -> void:
			for maker: Callable in makers.values():
				maker.call(), false, "sonidos de prueba")


var _tones_task: int = -1


## Carga las fichas de `library_root` y une las explosiones del juego con ellas. Las fichas sin
## grabaciones principales no se usan (sigue sonando el sonido de prueba) y avisan una vez.
func load_library() -> void:
	# JUG-212: las copias de color son de las grabaciones viejas.
	colors.clear()
	library = SoundLibrary.new().load_all(library_root)
	# JUG-252: al volver a leer, las uniones con fichas de la biblioteca se rehacen (una ficha quitada o
	# desunida deja de sonar en esa explosión); las registradas por código se quedan.
	for explosive_id: String in explosion_definitions.keys():
		var linked: SoundEventDefinition = explosion_definitions[explosive_id]
		if linked != null and not linked.resource_path.is_empty() and linked.resource_path.begins_with(library_root):
			explosion_definitions.erase(explosive_id)
	for definition in library.definitions:
		if definition.variants.is_empty():
			_warn_once(definition.resource_path, "Sonido: la ficha %s no tiene grabaciones principales; no se usa." % definition.resource_path)
	# Con conflicto manda la primera ficha en orden alfabético (la que eligió la biblioteca).
	# JUG-251: también las fichas unidas por `source_ids` («explosive:<id>»).
	for key: String in library.by_source:
		if not key.begins_with(SoundSource.KIND_EXPLOSIVE + ":"):
			continue
		var definition: SoundEventDefinition = library.by_source[key]
		var explosive_id := key.trim_prefix(SoundSource.KIND_EXPLOSIVE + ":")
		if not definition.variants.is_empty() and not explosion_definitions.has(explosive_id):
			explosion_definitions[explosive_id] = definition


## Punto de escucha fijo (pruebas o mapas sin cámara táctica).
func set_listener_point(point: Vector3, camera_height: float = 0.0, yaw: float = 0.0) -> void:
	_manual_listener = true
	listener.set_point(point, camera_height, yaw)
	_place_audio_listener()


func connect_explosions(service: ExplosionService) -> void:
	if service.exploded.is_connected(_on_exploded):
		return
	service.exploded.connect(_on_exploded)
	_explosion_sources.append(service)


func disconnect_sources() -> void:
	for service in _explosion_sources:
		if is_instance_valid(service) and service.exploded.is_connected(_on_exploded):
			service.exploded.disconnect(_on_exploded)
	_explosion_sources.clear()
	for soldier: Soldier in _shot_sources:
		if is_instance_valid(soldier) and soldier.shot_fired.is_connected(_shot_sources[soldier]):
			soldier.shot_fired.disconnect(_shot_sources[soldier])
	_shot_sources.clear()
	if vehicle_sounds != null:
		vehicle_sounds.disconnect_all()
	for service: IndirectFireService in _indirect_sources:
		if is_instance_valid(service) and service.launched.is_connected(_indirect_sources[service]):
			service.launched.disconnect(_indirect_sources[service])
	_indirect_sources.clear()


## Escucha el fuego indirecto (S-3): disparo lejano y silbido de llegada. Solo lee.
func connect_indirect_fire(service: IndirectFireService) -> void:
	if _indirect_sources.has(service):
		return
	var clock_of := service.simulation_clock()
	var handler := func(shell: IndirectFireService.Shell) -> void:
		if shells != null:
			shells.on_launched(shell.definition, shell.launch_point, shell.target,
				shell.seconds_to_impact(clock_of.tick if clock_of != null else shell.launch_tick))
	service.launched.connect(handler)
	_indirect_sources[service] = handler


## Pruebas y demostraciones: una pieza dispara `explosive` desde `launch_point` y cae en `target` dentro
## de `seconds_to_impact` s (solo el disparo lejano y el silbido; la explosión la pone quien llama).
func play_incoming(explosive: ExplosiveDefinition, launch_point: Vector3, target: Vector3,
		seconds_to_impact: float) -> void:
	shells.on_launched(explosive, launch_point, target, seconds_to_impact)


## Escucha los disparos de `soldier` (S-2), igual que HearingService y SuppressionService. Solo lee.
func register(soldier: Soldier) -> void:
	if _shot_sources.has(soldier):
		return
	var handler := func(from: Vector3, to: Vector3) -> void: _on_shot(soldier, from, to)
	soldier.shot_fired.connect(handler)
	_shot_sources[soldier] = handler
	soldier.tree_exiting.connect(func() -> void: _shot_sources.erase(soldier), CONNECT_ONE_SHOT)


## Un disparo de `weapon` (puede ser null: arma de prueba) desde `origin` que paró en `end`.
## `shooter_id` (JUG-209): id persistente del tirador (`Soldier.entity_id`) para su firma de sonido y
## para cortar las colas de sus ráfagas; "" = tirador anónimo (sin firma ni corte).
func play_shot(origin: Vector3, end: Vector3, weapon: WeaponDefinition = null, shooter_id: String = "") -> void:
	shots.on_shot(origin, end, weapon, shooter_id)


func _on_shot(soldier: Soldier, from: Vector3, to: Vector3) -> void:
	if shots == null:
		return
	var weapon: WeaponDefinition = null
	var shooter_id := ""
	if is_instance_valid(soldier):
		shooter_id = soldier.entity_id
		if soldier.fire_control != null and soldier.fire_control.weapon != null:
			weapon = soldier.fire_control.weapon.definition
	shots.on_shot(from, to, weapon, shooter_id)


## JUG-251: escucha un vehículo (disparo, motor, orugas, lanzahumos, oruga cortada, deflagración e impactos en el
## blindaje). Llamar después de agregarlo al árbol. Solo lee.
func register_vehicle(vehicle: TrackedVehicle) -> void:
	if vehicle_sounds != null:
		vehicle_sounds.register(vehicle)


## JUG-251: escucha la salida de los cohetes (RPG-7). Solo lee.
func connect_rockets(rockets: RocketProjectiles) -> void:
	if vehicle_sounds != null:
		vehicle_sounds.connect_rockets(rockets)


## JUG-251: disparo del arma de un vehículo: su propia ficha (`weapon:<id>`) si tiene grabaciones; si no, la del
## arma que la reemplaza (`sound_weapon`) o el disparo de prueba. Las capas (crack, impacto, eco) son las de un
## disparo de infantería.
func play_vehicle_shot(weapon: VehicleWeaponDefinition, origin: Vector3, end: Vector3, shooter_id: String = "") -> void:
	if shots == null or weapon == null:
		return
	var own: SoundEventDefinition = null
	if library != null and library.has_recordings_for(SoundSource.weapon_key(weapon.weapon_id)):
		own = library.definition_for_source(SoundSource.weapon_key(weapon.weapon_id))
	shots.on_shot(origin, end, weapon.sound_weapon, shooter_id, own)


## JUG-251: fuentes de sonido del juego (se leen de las definiciones la primera vez).
func sources() -> SoundSourceRegistry:
	if _sources == null:
		_sources = SoundSourceRegistry.new().scan()
	return _sources


## Vuelve a leer las definiciones del juego (después de agregar un vehículo o un explosivo).
func rescan_sources() -> SoundSourceRegistry:
	_sources = SoundSourceRegistry.new().scan()
	_provisional.clear()
	return _sources


## JUG-251: ficha que suena para la fuente `key`: la del usuario con grabaciones, o la provisional. Null si la
## clave no es de ninguna fuente conocida y no tiene ficha.
func source_definition(key: String) -> SoundEventDefinition:
	if library != null and library.has_recordings_for(key):
		return library.definition_for_source(key)
	var source := sources().get_source(key)
	if source == null:
		return null
	return provisional_definition(source)


## Sonido provisional de una fuente sin grabación (sonidos de prueba generados por código; ver TestTones).
func provisional_definition(source: SoundSource) -> SoundEventDefinition:
	if _provisional.has(source.key):
		return _provisional[source.key]
	var definition: SoundEventDefinition = null
	var tag := String(source.provisional)
	if tag == "shot" and shots != null:
		definition = shots.test_shot
	elif tag.begins_with("impact_") and shots != null:
		definition = shots.test_impacts.get(tag.trim_prefix("impact_"), shots.test_impacts["metal"])
	elif tag == "boom":
		definition = test_explosion
	else:
		definition = SoundEventDefinition.new()
		definition.event_id = "provisional_" + source.definition_id()
		definition.display_name = "%s (provisional)" % source.display_name()
		definition.category = source.category
		definition.volume_db = -6.0
		definition.audible_range_m = 1500.0
		definition.pitch_random_semitones = 0.5
		definition.priority = 50
		definition.layers = SoundEventDefinition.LAYER_MAIN | SoundEventDefinition.LAYER_TAIL
		match tag:
			"engine":
				definition.variants.append(TestTones.engine_loop())
				definition.layers = SoundEventDefinition.LAYER_MAIN
				definition.volume_db = -10.0
				definition.audible_range_m = 900.0
			"tracks":
				definition.variants.append(TestTones.tracks_loop())
				definition.layers = SoundEventDefinition.LAYER_MAIN
				definition.volume_db = -12.0
				definition.audible_range_m = 500.0
			"tires":
				definition.variants.append(TestTones.tires_loop())
				definition.layers = SoundEventDefinition.LAYER_MAIN
				definition.volume_db = -16.0
				definition.audible_range_m = 300.0
			"tire_flap":
				definition.variants.append(TestTones.tire_flap_loop())
				definition.layers = SoundEventDefinition.LAYER_MAIN
				definition.volume_db = -8.0
				definition.audible_range_m = 300.0
			"rim":
				definition.variants.append(TestTones.rim_loop())
				definition.layers = SoundEventDefinition.LAYER_MAIN
				definition.volume_db = -8.0
				definition.audible_range_m = 400.0
			"tire_burst":
				definition.variants.append(TestTones.tire_burst())
				definition.audible_range_m = 900.0
			"tire_hiss":
				definition.variants.append(TestTones.tire_hiss())
				definition.layers = SoundEventDefinition.LAYER_MAIN
				definition.volume_db = -10.0
				definition.audible_range_m = 80.0
			"roar":
				for i in 3:
					definition.variants.append(TestTones.roar(i))
				definition.audible_range_m = 2000.0
				definition.priority = 75
			"smoke_pop":
				for i in 3:
					definition.variants.append(TestTones.smoke_pop(i))
				definition.audible_range_m = 800.0
			"launch_mortar", "launch_cannon", "launch_rocket":
				var kind := {"launch_mortar": ExplosiveDefinition.LaunchKind.MORTAR, "launch_cannon": ExplosiveDefinition.LaunchKind.GUN,
					"launch_rocket": ExplosiveDefinition.LaunchKind.ROCKET}[tag] as int
				for i in 2:
					definition.variants.append(TestTones.launch(kind, i))
				definition.audible_range_m = 2500.0
			_:
				definition = test_explosion
	_provisional[source.key] = definition
	return definition


## JUG-251: hace sonar la fuente `key` en `position` (su ficha o la provisional) con las opciones de `play_cue`.
## Null si no hay nada que sonar (fuente desconocida sin ficha, o la ficha va en bucle: eso lo hace VehicleSounds).
func play_source(key: String, position: Vector3, options: Dictionary = {}) -> SoundCueReport:
	var definition := source_definition(key)
	if definition == null or definition.variants.is_empty():
		return null
	return play_cue(definition, position, options)


func set_environment(value: SoundMixer.EchoSpace) -> void:
	environment = value


## Entorno del lugar `position` (D416: el eco lo decide el lugar del disparo, no el del oyente).
func environment_at(position: Vector3) -> SoundMixer.EchoSpace:
	if environment_provider.is_valid():
		return clampi(int(environment_provider.call(position)), 0, SoundMixer.ECHO_BUSES.size() - 1) as SoundMixer.EchoSpace
	return environment


func register_definition(definition: SoundEventDefinition) -> void:
	for explosive_id in definition.explosive_ids:
		explosion_definitions[explosive_id] = definition


## Programa `definition` en `position` (mundo). Opciones:
## - "volume_offset_db" (float): volumen extra;
## - "extra_delay" (float, s): se suma a la demora del sonido (vuelo de la bala hasta el impacto);
## - "arrival_delay" (float, s): reemplaza la demora (el crack, que llega desde el paso de la bala);
## - "material" (String): para el informe de los impactos;
## - "shooter" (String), JUG-209: id del tirador (firma por tirador y corte de colas en ráfaga);
## - "listener_point" (Vector3), JUG-206: calcula este sonido como si el punto de escucha estuviera en
##   ese punto del suelo (distancia, demora, lejanía, paredes y casas en el medio). Solo lo usa el
##   laboratorio para escuchar una grabación «desde» un lugar armado; el punto de escucha real no cambia.
func play_cue(definition: SoundEventDefinition, position: Vector3, options: Dictionary = {}) -> SoundCueReport:
	_refresh_listener_state()
	if not options.has("listener_point"):
		return _schedule_cue(definition, position, options)
	var real := listener.ground_point
	var ear: Vector3 = options["listener_point"]
	listener.ground_point = Vector3(ear.x, real.y, ear.z)
	var report := _schedule_cue(definition, position, options)
	listener.ground_point = real
	return report


func _schedule_cue(definition: SoundEventDefinition, position: Vector3, options: Dictionary) -> SoundCueReport:
	var report := SoundCueReport.new()
	report.event_id = definition.event_id
	report.position = position
	report.listener_point = listener.ground_point
	report.ground_distance = SoundPropagation.ground_distance(position, listener.ground_point)
	report.tone_distance = SoundPropagation.tone_distance(report.ground_distance, listener.camera_height, zoom_factor)
	report.delay = SoundPropagation.arrival_delay(report.ground_distance)
	if not options.is_empty():
		report.delay = float(options.get("arrival_delay", report.delay + float(options.get("extra_delay", 0.0))))
		report.material = str(options.get("material", ""))
		report.shooter = str(options.get("shooter", ""))
		report.shooter_key = SoundVariantPicker.shooter_key(report.shooter)
	report.scheduled_at = clock
	report.bus = SoundMixer.bus_for(definition.category)
	# JUG-203: con grabación lejana la ficha llega más lejos que su alcance de cerca.
	var range_m := definition.effective_range_m()
	if not SoundPropagation.in_range(report.ground_distance, range_m):
		report.outcome = SoundCueReport.Outcome.OUT_OF_RANGE
		cue_scheduled.emit(report)
		return report
	if _in_cooldown(definition, position):
		report.outcome = SoundCueReport.Outcome.COOLDOWN
		cue_scheduled.emit(report)
		return report
	# S-4: dentro de un edificio. Los rayos solo para lo que ya pasó el alcance y el enfriamiento.
	if not buildings.is_empty() and SoundMixer.is_banded(definition.category):
		if _occlude(report, position) \
				and not SoundPropagation.in_range(report.ground_distance * pow(2.0, report.effective_walls), range_m):
			report.outcome = SoundCueReport.Outcome.OUT_OF_RANGE
			cue_scheduled.emit(report)
			return report
		# S-4b: casas en el medio (también para fuentes afuera).
		_obstruct(report, position, range_m)
	var base_db := definition.volume_db + float(options.get("volume_offset_db", 0.0))
	report.gain_db = base_db + SoundPropagation.distance_gain_db(report.tone_distance, definition.reference_distance_m,
		range_m)
	report.score = VoicePool.score_for(definition.priority, definition.category, report.tone_distance, range_m)
	report.band = SoundPropagation.band_for(report.tone_distance, settings.band_edges_m)
	report.bus = SoundMixer.band_bus(definition.category, report.band)
	if SoundMixer.is_banded(definition.category):
		report.tail_share = SoundPropagation.tail_share(report.tone_distance, settings.near_tail_share,
			settings.far_tail_share, settings.far_tail_m)
		report.environment = environment_at(position)
		report.echo_bus = SoundMixer.echo_bus(report.environment)
		# JUG-202: el eco de la ficha (perilla «Eco»; sin la capa «Cola», ninguno).
		var echo_scale := definition.echo_amount if definition.has_layer(SoundEventDefinition.LAYER_TAIL) else 0.0
		report.tail_share = clampf(report.tail_share * echo_scale, 0.0, 0.95)
		if definition.has_far():
			report.far_weight = SoundPropagation.far_weight(report.tone_distance, definition.far_blend_m)
		if report.muffled:
			# A través de paredes: apagado y sin la grabación lejana. Desde adentro de un edificio
			# tampoco lleva el eco brillante de afuera; detrás de otras casas sí (el eco de la calle
			# llega por encima de los techos).
			report.bus = SoundMixer.muffled_bus(definition.category)
			if report.effective_walls > 0:
				report.tail_share = 0.0
			report.far_weight = 0.0
		elif report.detour:
			# S-4c: rodea las casas por la calle: claro, pero las esquinas se comen agudos (una banda más
			# lejos, dos si el rodeo cuesta 1,5 paredes o más) y la calle suma un poco de eco (cañón
			# urbano). Sin la grabación lejana: la que llega por la calle es la de cerca filtrada.
			report.band = mini(report.band + detour_band_shift(report.detour_walls), SoundMixer.BAND_COUNT - 1)
			if report.inside and not occlusion.last_listener_over:
				report.band = mini(report.band + 1, SoundMixer.BAND_COUNT - 1)
			report.bus = SoundMixer.band_bus(definition.category, report.band)
			if report.tail_share > 0.0:
				report.tail_share = minf(report.tail_share + STREET_TAIL_BONUS * definition.echo_amount, 0.95)
			report.far_weight = 0.0
		elif report.inside and not occlusion.last_listener_over:
			# Sale por una abertura o con línea libre: claro, pero una banda más lejos que al aire libre
			# (un poco menos de agudos: el marco y la habitación se comen algo).
			report.band = mini(report.band + 1, SoundMixer.BAND_COUNT - 1)
			report.bus = SoundMixer.band_bus(definition.category, report.band)
	# JUG-203: pasado el alcance de la de cerca (`audible_range_m`) la grabación lejana la reemplaza; si
	# la lejana no puede sonar (a través de paredes, por la calle), la de cerca se desvanece en su borde.
	if range_m > definition.audible_range_m:
		var near := SoundPropagation.range_fade(report.tone_distance, definition.audible_range_m)
		if SoundMixer.is_banded(definition.category) and not report.muffled and not report.detour:
			report.far_weight = maxf(report.far_weight, 1.0 - near)
		elif near <= 0.0:
			report.outcome = SoundCueReport.Outcome.OUT_OF_RANGE
			cue_scheduled.emit(report)
			return report
		else:
			report.gain_db += linear_to_db(near)
	if definition.has_recorded_tail():
		report.tail_rec_db = base_db + definition.tail_volume_db + SoundPropagation.tail_gain_db(report.tone_distance,
			definition.reference_distance_m, definition.audible_range_m)
	var cue := SoundScheduler.PendingCue.new()
	cue.arrival = clock + report.delay
	cue.priority = definition.priority
	cue.definition = definition
	cue.report = report
	var dropped := scheduler.push(cue)
	if dropped != null:
		dropped.report.outcome = SoundCueReport.Outcome.DROPPED_QUEUE_FULL
		if dropped != cue:
			cue_played.emit(dropped.report)
	cue_scheduled.emit(report)
	return report


## S-4: si `position` está dentro de un edificio, anota en `report` las paredes y la abertura, y
## alarga la distancia de tono: cada pared que queda cuenta como el doble (D269). Devuelve si está dentro.
func _occlude(report: SoundCueReport, position: Vector3) -> bool:
	var t0 := Time.get_ticks_usec()
	var inside := occlusion.evaluate(buildings, position, listener.ground_point, clock, voices)
	occlusion.busy_usec += Time.get_ticks_usec() - t0
	if not inside:
		return false
	report.inside = true
	report.walls = occlusion.last_walls
	report.opening = occlusion.last_opening
	report.effective_walls = occlusion.effective_walls()
	report.muffled = report.effective_walls > 0
	report.occlusion_walls = report.effective_walls
	report.tone_distance *= pow(2.0, report.effective_walls)
	return true


## S-4b (JUG-198): casas entre `position` y el punto de escucha (la fuente adentro o afuera). Cada pared
## cruzada cuenta como el doble de distancia (D269), multiplicada por su parte según la distancia
## (difracción simple: nada desde 300 m). Tope: entre las de adentro y estas, como mucho
## SoundOcclusion.MAX_WALLS paredes; y las casas nunca llevan el sonido más allá del 80 % de su alcance
## (donde empieza a desvanecerse): el sonido del jugador nunca desaparece por las casas.
func _obstruct(report: SoundCueReport, position: Vector3, range_m: float) -> void:
	if report.ground_distance >= SoundOcclusion.BLOCKED_END_M:
		return
	var limit := SoundOcclusion.MAX_WALLS - report.effective_walls
	if limit <= 0:
		return
	var t0 := Time.get_ticks_usec()
	var skip: Building = occlusion.last_building if report.inside else null
	occlusion.evaluate_between(buildings, position, listener.ground_point,
		SoundOcclusion.between_ear_height(listener.camera_height), skip, clock, voices, limit)
	var spent := Time.get_ticks_usec() - t0
	occlusion.busy_usec += spent
	occlusion.between_busy_usec += spent
	report.blocked_walls = occlusion.last_blocked_walls
	report.blocked_buildings = occlusion.last_blocked_buildings
	report.over_roofs = occlusion.last_over_roofs
	if report.blocked_walls == 0:
		return
	report.blocked_share = SoundOcclusion.blocked_share(report.ground_distance)
	# S-4c (JUG-200): el camino más fuerte. `last_detour` solo se marca si rodear cuesta menos que
	# atravesar las paredes.
	var cost := float(report.blocked_walls)
	if occlusion.last_detour:
		report.detour = true
		report.detour_walls = occlusion.last_detour_walls
		report.detour_extra_m = occlusion.last_detour_extra_m
		report.detour_bends = occlusion.last_detour_bends
		cost = report.detour_walls
		# El rodeo es más largo: llega más tarde (el sonido viaja por la calle, D407).
		report.delay += report.detour_extra_m / SoundPropagation.SPEED_OF_SOUND
	var extra := cost * report.blocked_share
	report.occlusion_walls += extra
	var longer := report.tone_distance * pow(2.0, extra)
	if range_m > 0.0:
		longer = minf(longer, maxf(report.tone_distance, range_m * SoundPropagation.RANGE_FADE_START))
	report.tone_distance = longer
	if not report.detour:
		report.muffled = report.muffled or extra >= SoundOcclusion.BLOCKED_MUFFLE_FROM


## S-4c: bandas de agudos que pierde un rodeo que cuesta `detour_walls` paredes equivalentes (1 o 2).
static func detour_band_shift(detour_walls: float) -> int:
	return clampi(roundi(detour_walls), 1, 2)


## Avanza la hora del sonido `delta` segundos y reproduce lo que ya llegó.
func advance(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	clock += delta
	if scheduler.size() > 0 and scheduler.next_arrival() <= clock:
		_refresh_listener()
		for cue in scheduler.pop_due(clock):
			_play(cue)
	if background != null:
		background.advance(clock, delta, listener.ground_point, settings.band_edges_m,
			voices.time_pitch if voices != null else 1.0)
	colors.poll()
	if vehicle_sounds != null:
		vehicle_sounds.update()
	last_advance_usec = Time.get_ticks_usec() - t0


## Vacía la cola y apaga las voces (al salir del laboratorio o recargar el mapa).
func clear() -> void:
	for cue in scheduler.clear():
		cue.report.outcome = SoundCueReport.Outcome.CLEARED
	if voices != null:
		voices.stop_all()
	if background != null:
		background.clear()
	if vehicle_sounds != null:
		vehicle_sounds.stop_all()
	_recent.clear()
	_burst_tails.clear()
	occlusion.clear()
	_hdr_mark_db = SoundPropagation.SILENCE_DB
	_hdr_mark_time = -INF


func pending_count() -> int:
	return scheduler.size()


## Marca HDR ahora (dB): el más fuerte reciente, que se mantiene `hdr_hold_s` y luego baja.
func hdr_mark_db() -> float:
	var since := clock - _hdr_mark_time - settings.hdr_hold_s
	if since <= 0.0:
		return _hdr_mark_db
	return maxf(_hdr_mark_db - since * settings.hdr_release_db_per_s, SoundPropagation.SILENCE_DB)


## Cámara lenta (D416). `real_delta`: segundos de tiempo real desde la última llamada.
## «Seguir»: las voces del mundo suenan a la velocidad del juego (más graves y lentas).
## «Silenciar»: los buses del mundo bajan a silencio con un fundido corto y vuelven al terminar.
func update_slow_motion(real_delta: float, time_scale: float = Engine.time_scale) -> void:
	var slow := time_scale < 0.999
	var mute := slow and settings.slow_motion_audio == SoundMixSettings.SlowMotionAudio.MUTE
	if voices != null:
		voices.set_time_pitch(time_scale if slow and not mute else 1.0)
	var step := real_delta / maxf(settings.slow_motion_fade_s, 0.001)
	var level := clampf(slow_motion_mute_level + (step if mute else -step), 0.0, 1.0)
	if level == slow_motion_mute_level:
		return
	if slow_motion_mute_level == 0.0:
		for bus_name in SoundMixer.WORLD_SOUND_BUSES:
			_unmuted_db[bus_name] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus_name))
	slow_motion_mute_level = level
	_apply_mute_level()


func _process(delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_delta := 0.0 if _last_real_usec == 0 else (now_usec - _last_real_usec) / 1000000.0
	_last_real_usec = now_usec
	if settings != null:
		update_slow_motion(real_delta)
	if not manual_clock:
		advance(delta)


func _exit_tree() -> void:
	# JUG-212: ningún cálculo de color queda corriendo en otro hilo.
	colors.flush()
	if _tones_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_tones_task)
		_tones_task = -1
	# Al cerrar el laboratorio o el mapa en cámara lenta, los buses vuelven a su volumen.
	if slow_motion_mute_level > 0.0:
		slow_motion_mute_level = 0.0
		_apply_mute_level()


func _apply_mute_level() -> void:
	for bus_name in SoundMixer.WORLD_SOUND_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			continue
		var base: float = _unmuted_db.get(bus_name, 0.0)
		var volume := SoundMixer.MUTED_DB
		if slow_motion_mute_level < 1.0:
			volume = maxf(base + linear_to_db(1.0 - slow_motion_mute_level), SoundMixer.MUTED_DB)
		AudioServer.set_bus_volume_db(index, volume)


func _play(cue: SoundScheduler.PendingCue) -> void:
	var report := cue.report
	report.played_at = clock
	var definition := cue.definition
	if definition.variants.is_empty():
		report.outcome = SoundCueReport.Outcome.NO_STREAM
		_warn_once(definition.event_id, "Sonido «%s»: la ficha no tiene grabaciones; no suena." % definition.event_id)
		cue_played.emit(report)
		return
	var in_hdr := HDR_CATEGORIES.has(definition.category)
	if in_hdr:
		var mark := hdr_mark_db()
		report.hdr_mark_db = mark
		if report.gain_db < mark - settings.hdr_window_db:
			report.outcome = SoundCueReport.Outcome.MASKED
			cue_played.emit(report)
			return
	report.variant = picker.pick(definition, clock, report.shooter_key)
	report.pitch_scale = picker.last_pitch_scale
	report.semitones = picker.last_semitones
	# JUG-209: firma por tirador (tono ya en `pitch_scale`; volumen fijo del tirador).
	report.signature_semitones = picker.last_signature_semitones
	report.signature_db = picker.last_signature_db
	# JUG-200: variación de volumen al azar (azar propio del sonido, nunca la semilla de la batalla).
	report.volume_variation_db = picker.volume_offset(definition)
	report.gain_db += report.volume_variation_db + report.signature_db
	var stream := definition.variants[report.variant]
	# JUG-212: color del tirador (copia ecualizada; la primera vez suena la original mientras se calcula).
	if report.shooter_key != 0 and shooter_colors and definition.shooter_signature > 0.0:
		report.signature_color = SoundColorCache.color_of(report.shooter_key)
		if report.signature_color > 0:
			var tinted := colors.colored(stream, report.signature_color, definition.shooter_signature)
			report.colored = tinted != stream
			stream = tinted
	var key := definition.get_instance_id()
	# Reparto de volumen (potencia): directo, eco y grabación lejana.
	var direct_db := report.gain_db + _power_db(1.0 - report.tail_share)
	var main_db := direct_db + _power_db(1.0 - report.far_weight)
	# El resultado del evento es el de su primera voz (la de cerca, o la lejana si solo suena esa).
	var result := VoicePool.Result.PLAYED
	var stolen: SoundCueReport = null
	var stole_by_tail := false
	var stolen_age_ms := 0
	if report.far_weight < 1.0:
		report.voice = voices.request(stream, report.position, report.bus, main_db, report.pitch_scale,
			definition.category, report.score, key, definition.max_instances, report)
		result = voices.last_result
		stolen = voices.last_stolen_owner as SoundCueReport
		stole_by_tail = voices.last_tail_steal
		stolen_age_ms = voices.last_stolen_age_ms
	if report.far_weight > 0.0 and (report.far_weight >= 1.0 or report.voice >= 0):
		var far_index := picker.choose(key ^ 0x5F, definition.far_variants.size(), clock)
		# La grabación lejana ya suena lejana: no se le cortan más los agudos que en B1.
		report.far_voice = voices.request(definition.far_variants[far_index], report.position,
			SoundMixer.band_bus(definition.category, mini(report.band, 1)), direct_db + _power_db(report.far_weight),
			report.pitch_scale, definition.category, report.score, key, definition.max_instances, report)
		if report.far_weight >= 1.0:
			report.voice = report.far_voice
			result = voices.last_result
			stolen = voices.last_stolen_owner as SoundCueReport
			stole_by_tail = voices.last_tail_steal
			stolen_age_ms = voices.last_stolen_age_ms
		if report.far_voice >= 0:
			report.layers.append("far")
	match result:
		VoicePool.Result.PLAYED:
			report.outcome = SoundCueReport.Outcome.PLAYED
		VoicePool.Result.FULL_CATEGORY:
			report.outcome = SoundCueReport.Outcome.NO_VOICE_CATEGORY
		VoicePool.Result.FULL_EVENT:
			report.outcome = SoundCueReport.Outcome.NO_VOICE_EVENT
		_:
			report.outcome = SoundCueReport.Outcome.NO_VOICE
	if stolen != null and stolen != report:
		stolen.cut_short = true
		report.stole_from = stolen.event_id
		report.stole_tail = stole_by_tail
		report.stolen_age_s = stolen_age_ms / 1000.0
	if report.outcome == SoundCueReport.Outcome.PLAYED:
		if report.far_weight < 1.0:
			report.layers.insert(0, "main")
		if definition.has_recorded_tail():
			_play_recorded_tail(definition, report, key)
		if report.tail_share > 0.0:
			_play_tail(report, stream)
		if report.tone_distance < definition.mech_range_m and not definition.streams_for(SoundEventDefinition.LAYER_MECH).is_empty():
			_play_mech(definition, report, key)
		if report.shooter_key != 0 and definition.burst_tail_window_s > 0.0:
			_cut_burst_tails(definition, report)
		if explain_layers:
			_explain(definition, report)
	if in_hdr and report.outcome == SoundCueReport.Outcome.PLAYED and report.gain_db >= hdr_mark_db():
		_hdr_mark_db = report.gain_db
		_hdr_mark_time = clock
	cue_played.emit(report)


## JUG-209: ráfagas. Si el mismo tirador sonó hace menos de `burst_tail_window_s` (las dos horas son de
## llegada al oído: `_play` corre cuando el sonido llega), las colas de aquel disparo (grabada y eco)
## se apagan en `burst_tail_fade_ms`; el golpe sigue. Luego anota las colas de este disparo.
func _cut_burst_tails(definition: SoundEventDefinition, report: SoundCueReport) -> void:
	var previous: BurstTail = _burst_tails.get(report.shooter_key)
	if previous != null and clock - previous.at <= definition.burst_tail_window_s:
		var seconds := definition.burst_tail_fade_ms / 1000.0
		for i in previous.voices.size():
			if voices.fade_out(previous.voices[i], previous.serials[i], seconds):
				report.cut_tails += 1
		burst_tail_cuts += report.cut_tails
	if previous == null:
		if _burst_tails.size() >= BURST_TAILS_MAX:
			_forget_old_bursts()
		previous = BurstTail.new()
		_burst_tails[report.shooter_key] = previous
	previous.at = clock
	previous.voices.clear()
	previous.serials.clear()
	for voice in [report.tail_rec_voice, report.tail_voice]:
		if voice >= 0:
			previous.voices.append(voice)
			previous.serials.append(voices.serial_of(voice))


## Olvida los tiradores que no dispararon en el último segundo (la lista no crece sin fin).
func _forget_old_bursts() -> void:
	for key: int in _burst_tails.keys():
		if clock - (_burst_tails[key] as BurstTail).at > 1.0:
			_burst_tails.erase(key)


## Eco del entorno (sintetizado): el mismo sonido principal mandado al bus de eco del lugar (que solo
## devuelve la reverberación). Menos importante que el sonido directo. JUG-203: ya no usa la cola
## grabada (esa suena tal cual, en `_play_recorded_tail`).
func _play_tail(report: SoundCueReport, stream: AudioStream) -> void:
	var tail_db := report.gain_db + _power_db(report.tail_share) + settings.echo_volume_db
	report.tail_voice = voices.request(stream, report.position, report.echo_bus, tail_db, report.pitch_scale,
		VoicePool.ECHO_CATEGORY, report.score - 10.0, 0, 0, null)
	if report.tail_voice >= 0:
		report.layers.append("tail")


## JUG-203: cola grabada (`tail/`), seca. Empieza junto con el principal (convención: el archivo de cola
## arranca en el instante del disparo y trae solo la reverberación), por el mismo bus que el principal
## (filtro de lejanía u oclusión), con su propia caída por distancia (la mitad que el directo) y su
## perilla de volumen. Se apaga a medida que la grabación lejana toma el relevo. Usa las voces de las
## colas, con un poco más de puntaje que el eco sintetizado.
func _play_recorded_tail(definition: SoundEventDefinition, report: SoundCueReport, key: int) -> void:
	var tail_db := report.tail_rec_db + report.volume_variation_db + report.signature_db + _power_db(1.0 - report.far_weight)
	if tail_db <= SoundPropagation.SILENCE_DB + 1.0:
		return
	var stream := definition.tail_variants[picker.choose(key ^ 0x7A, definition.tail_variants.size(), clock)]
	report.tail_rec_voice = voices.request(stream, report.position, report.bus, tail_db, report.pitch_scale,
		VoicePool.ECHO_CATEGORY, report.score - 8.0, 0, 0, null)
	if report.tail_rec_voice >= 0:
		report.layers.append("tail_rec")


## JUG-203 (laboratorio): por qué no sonó cada capa que la ficha podría tener.
func _explain(definition: SoundEventDefinition, report: SoundCueReport) -> void:
	if not report.layers.has("main"):
		if SoundPropagation.far_weight(report.tone_distance, definition.far_blend_m) >= 1.0:
			report.miss("main", "desde «Lejana: hasta» (%d m) suena solo la grabación lejana" % roundi(definition.far_blend_m.y))
		else:
			report.miss("main", "pasado el «Alcance» de la de cerca (%d m) suena solo la grabación lejana" % roundi(definition.audible_range_m))
	if not report.layers.has("tail_rec"):
		if definition.tail_variants.is_empty():
			report.miss("tail_rec", "la ficha no tiene grabaciones de cola (carpeta tail/)")
		elif not definition.has_layer(SoundEventDefinition.LAYER_TAIL):
			report.miss("tail_rec", "la capa «Cola» está desmarcada")
		elif report.far_weight >= 1.0:
			report.miss("tail_rec", "a esta distancia suena solo la lejana")
		elif report.tail_rec_db <= SoundPropagation.SILENCE_DB + 1.0:
			report.miss("tail_rec", "ya no se oye a esta distancia")
		else:
			report.miss("tail_rec", "sin voz libre para las colas")
	if not report.layers.has("tail") and SoundMixer.is_banded(definition.category):
		if not definition.has_layer(SoundEventDefinition.LAYER_TAIL):
			report.miss("tail", "la capa «Cola» está desmarcada")
		elif definition.echo_amount <= 0.0:
			report.miss("tail", "perilla «Eco» en «sin eco»")
		elif report.tail_share <= 0.0 and report.effective_walls > 0:
			report.miss("tail", "desde adentro de un edificio no llega el eco de afuera")
		elif report.tail_share <= 0.0:
			report.miss("tail", "la mezcla no tiene eco a esta distancia")
		else:
			report.miss("tail", "sin voz libre para las colas")
	if not report.layers.has("far"):
		if definition.far_variants.is_empty():
			report.miss("far", "la ficha no tiene grabación lejana (carpeta far/)")
		elif not definition.has_layer(SoundEventDefinition.LAYER_FAR):
			report.miss("far", "la capa «Lejana» está desmarcada")
		elif report.muffled:
			report.miss("far", "a través de paredes suena la de cerca, apagada")
		elif report.detour:
			report.miss("far", "rodea las casas por la calle: suena la de cerca filtrada")
		elif report.far_weight <= 0.0:
			var from_m := minf(definition.far_blend_m.x, definition.audible_range_m * SoundPropagation.RANGE_FADE_START)
			report.miss("far", "solo desde %d m (con la altura de la cámara está a %d m)" % [roundi(from_m), roundi(report.tone_distance)])
		else:
			report.miss("far", "sin voz libre")
	if not report.layers.has("mech") and definition.category == SoundEventDefinition.Category.WEAPONS:
		if definition.streams_for(SoundEventDefinition.LAYER_MECH).is_empty():
			report.miss("mech", "la ficha no tiene grabaciones de mecánica")
		elif report.tone_distance >= definition.mech_range_m:
			report.miss("mech", "solo a menos de %d m" % roundi(definition.mech_range_m))
		else:
			report.miss("mech", "sin voz libre")


## Mecánica del arma (cerrojo, eslabones): solo muy cerca; cae rápido con la distancia.
func _play_mech(definition: SoundEventDefinition, report: SoundCueReport, key: int) -> void:
	var streams := definition.mech_variants
	var stream := streams[picker.choose(key ^ 0x3C, streams.size(), clock)]
	var fade := 1.0 - report.tone_distance / maxf(definition.mech_range_m, 0.01)
	report.mech_voice = voices.request(stream, report.position, report.bus, report.gain_db - 6.0 + _power_db(fade),
		report.pitch_scale, definition.category, report.score - 5.0, 0, 0, null)
	if report.mech_voice >= 0:
		report.layers.append("mech")


## Fracción de potencia (0–1) en dB; 0 → silencio.
static func _power_db(share: float) -> float:
	return 10.0 * log(share) / SoundPropagation.LN10 if share > 0.00000001 else SoundPropagation.SILENCE_DB


## Si la misma ficha ya se encoló en el mismo lugar hace menos de `cooldown_s`. Si no, lo anota.
func _in_cooldown(definition: SoundEventDefinition, position: Vector3) -> bool:
	if definition.cooldown_s <= 0.0:
		return false
	var key := definition.get_instance_id()
	var recent: RecentPlaces = _recent.get(key)
	if recent == null:
		recent = RecentPlaces.new()
		_recent[key] = recent
	# Las entradas están en orden de hora: las vencidas quedan al principio y se saltan.
	var places := recent.places
	var count := places.size()
	var head := recent.head
	while head < count and clock - places[head].z >= definition.cooldown_s:
		head += 1
	var radius_sq := COOLDOWN_RADIUS_M * COOLDOWN_RADIUS_M
	for i in range(head, count):
		var entry := places[i]
		var dx := entry.x - position.x
		var dz := entry.y - position.z
		if dx * dx + dz * dz < radius_sq:
			recent.head = head
			return true
	if head > 64:
		places = places.slice(head)
		head = 0
	# Se suelta la referencia del objeto antes de agregar: así la lista no se copia entera.
	recent.places = PackedVector3Array()
	places.append(Vector3(position.x, position.z, clock))
	recent.places = places
	recent.head = head
	return false


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	var definition: SoundEventDefinition = explosion_definitions.get(report.explosive_id, null)
	if definition != null:
		play_cue(definition, report.origin)
		if shells != null:
			shells.on_exploded(report.origin, definition, 0.0)
		return
	var charge := report.definition.charge_kg if report.definition != null else 0.0
	var offset := TEST_MIN_OFFSET_DB
	if charge > 0.0:
		offset = clampf(10.0 * log(charge / TEST_REFERENCE_CHARGE_KG) / SoundPropagation.LN10, TEST_MIN_OFFSET_DB, 0.0)
	play_cue(test_explosion, report.origin, {"volume_offset_db": offset})
	if shells != null:
		shells.on_exploded(report.origin, null, offset)


func _refresh_listener(warn: bool = true) -> void:
	_refresh_listener_state(warn)
	_place_audio_listener()


## Solo copia el punto de escucha (barato, para cada evento); el AudioListener3D se mueve al sonar.
func refresh_listener_state() -> void:
	_refresh_listener_state()


func _refresh_listener_state(warn: bool = true) -> void:
	if is_instance_valid(_camera) and _camera.is_inside_tree():
		listener.copy_from_camera(_camera)
	elif not _manual_listener and warn:
		_warn_once("_listener", "SoundService: sin cámara táctica; se escucha desde el origen.")


func _place_audio_listener() -> void:
	if audio_listener != null and audio_listener.is_inside_tree():
		audio_listener.global_transform = Transform3D(Basis(Vector3.UP, listener.yaw), listener.ground_point)


func _warn_once(key: String, text: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning(text)


static func _make_test_explosion() -> SoundEventDefinition:
	var definition := SoundEventDefinition.new()
	definition.event_id = TEST_EXPLOSION_ID
	definition.display_name = "Explosión de prueba"
	definition.category = SoundEventDefinition.Category.EXPLOSIONS
	definition.priority = 80
	definition.audible_range_m = 3000.0
	definition.pitch_random_semitones = 1.0
	for i in TEST_EXPLOSION_VARIANTS:
		definition.variants.append(TestTones.boom(i))
	return definition

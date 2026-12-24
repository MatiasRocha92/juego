class_name SoundLabController
extends RefCounted

## JUG-196 (S-1e): lo que hace el laboratorio de sonido, sin interfaz. La interfaz (SoundLabHud) solo
## llama a estas funciones y muestra lo que devuelven. No calcula demoras ni filtros: todo pasa por la
## API pública de `game/sound/` (SoundService.play_cue, play_shot, la señal `exploded` de una
## explosión, cue_scheduled/cue_played, el validador). Solo presentación: no toca la simulación.
##
## Qué se puede disparar (`entries()`):
## - **Explosiones del juego** (granadas, mortero, obús, mina, Grad): se avisa al sonido igual que lo
##   hace ExplosionService en la partida (señal `exploded`), así suena la ficha de la carpeta si existe
##   o el golpe de prueba si no.
## - **Armas del juego**: el disparo completo (estampido, mecánica, crack, impacto, eco o tiroteo de
##   fondo) con `SoundService.play_shot`.
## - **Fichas sueltas**: cualquier ficha (las de la carpeta y las de prueba) con `play_cue`.
## - JUG-251, **vehículos y otras fuentes** (motor, orugas, lanzahumos, cohetes, impactos en blindaje…) con
##   `SoundService.play_source`.
## JUG-251: la lista sale de SoundSourceRegistry (todas las carpetas de `content/definitions/`), no de una lista
## escrita a mano: un vehículo o un explosivo nuevo aparece solo.

enum Kind { EXPLOSION, WEAPON, CUE, SOURCE }
## Hacia dónde tira el arma: la bala pasa al lado del punto de escucha (se oye el crack) o se aleja.
enum Aim { PAST_LISTENER, AWAY }
## JUG-199 (S-3): cómo llega el mortero, la artillería o el Grad: con el disparo de la pieza y su tiempo
## de vuelo real (6 a 12 s), sin esperar (vuelo corto y la pieza más cerca, todo a escala: el mismo
## orden de llegada) o solo la explosión, al instante.
enum Arrival { REAL, QUICK, INSTANT }

## JUG-209: id del tirador del laboratorio (firma por tirador y ráfagas que cortan la cola).
const LAB_SHOOTER_ID: String = "sound_lab_shooter"
## Nombres de los materiales de impacto (JUG-251: los nombres de explosivos y armas los da SoundSourceRegistry).
const MATERIAL_NAMES: Dictionary = {
	"dirt": "tierra", "brick": "ladrillo", "concrete": "hormigón", "metal": "metal", "wood": "madera",
	"body": "cuerpo",
}
const CATEGORY_NAMES: PackedStringArray = ["Armas", "Explosiones", "Impactos", "Voces", "Ambiente", "Interfaz", "Ecos"]
## Altura de la boca del arma sobre el suelo (m).
const MUZZLE_HEIGHT: float = 1.5
## La bala que «pasa cerca» pasa a esta distancia del punto de escucha (m) y sigue este largo después.
const PASS_OFFSET_M: float = 4.0
const PASS_BEYOND_M: float = 30.0
## Ráfaga: cuántas veces y cada cuánto (s) para cada tipo.
const BURST_COUNT: Dictionary = {Kind.EXPLOSION: 4, Kind.WEAPON: 10, Kind.CUE: 6, Kind.SOURCE: 4}
## JUG-251: un bucle (motor, orugas) se prueba sonando este tiempo (s), sin repetirse para siempre.
const LOOP_PREVIEW_S: float = 3.0
## JUG-252: velocidad a fondo (m/s) para la marcha del laboratorio si el vehículo no dice la suya.
const LOOP_TOP_SPEED_MPS: float = 12.0
const BURST_EXPLOSION_S: float = 0.9
const BURST_CUE_S: float = 0.15
## Tiroteo de prueba: duración (s), disparos por segundo y anillo de distancias (m).
const FIREFIGHT_SECONDS: float = 6.0
const FIREFIGHT_RATE: float = 30.0
const FIREFIGHT_RANGE_M: Vector2 = Vector2(20.0, 900.0)
const FIREFIGHT_EXPLOSIONS: int = 3
const RNG_SEED: int = 20261201
## «Sin esperar»: tiempo de vuelo (s). El silbido de prueba dura 2,5 s, así entra entero.
const QUICK_FLIGHT_S: float = 4.0
## «Sin esperar»: la pieza nunca queda tan lejos que su disparo llegue después de que empiece el silbido
## (parte del tiempo libre entre el disparo y el silbido que puede usar).
const QUICK_ORDER_SHARE: float = 0.8
const QUICK_MIN_BATTERY_M: float = 100.0
## JUG-206: lugares para escuchar una grabación sin guardarla (`audition_clip`): campo abierto, la
## fuente adentro de la casa del laboratorio, o la casa en el medio.
const AUDITION_PLACES: Array[StringName] = [&"open", &"indoor", &"behind_houses"]
const AUDITION_PLACE_NAMES: Dictionary = {
	&"open": "campo abierto", &"indoor": "adentro de una casa", &"behind_houses": "con casas en el medio",
}
## Escuchar: la fuente a esta altura (m), como las fichas sueltas.
const AUDITION_LIFT_M: float = 0.5
## «Con casas en el medio»: la fuente queda a esta distancia (m) detrás de la casa.
const AUDITION_BEHIND_GAP_M: float = 4.0
## Margen (m) para que el punto de escucha quede afuera de la casa.
const AUDITION_OUTSIDE_M: float = 2.0
## «Campo abierto»: la línea hasta la fuente pasa al menos a esto (m) del borde de cualquier casa.
const AUDITION_CLEARANCE_M: float = 10.0
## Id de la entrada de una escucha (no está en `entries()`).
const AUDITION_ENTRY_ID: String = "audition"


## JUG-201: un proyectil de la andanada (el Grad dispara 12): cuándo sale y cuándo cae (s desde el
## disparo) y dónde cae.
class Rocket:
	extends RefCounted
	var launch_at: float = 0.0
	var impact_at: float = 0.0
	var target: Vector3 = Vector3.ZERO
	var launched: bool = false
	var exploded: bool = false


## Algo que se puede disparar.
class Entry:
	extends RefCounted
	var id: String = ""
	var kind: Kind = Kind.CUE
	var name: String = ""
	var explosive: ExplosiveDefinition
	var weapon: WeaponDefinition
	var definition: SoundEventDefinition
	## JUG-251: la fuente del juego (todas las entradas menos las fichas sueltas) y, si es el arma de un vehículo,
	## su definición (`weapon` es entonces el arma que la reemplaza en el sonido, puede ser null).
	var source: SoundSource
	var vehicle_weapon: VehicleWeaponDefinition

	## Id del arma para unir fichas (`weapon_ids`): el del arma del vehículo si es una.
	func weapon_id() -> String:
		if vehicle_weapon != null:
			return vehicle_weapon.weapon_id
		return weapon.weapon_id if weapon != null else ""

	## Clave de la fuente ("" en las fichas sueltas).
	func source_key() -> String:
		return source.key if source != null else ""


## Lo que pasó con un disparo del laboratorio: los sonidos que programó (cada uno con su informe, que
## SoundService completa al sonar) y lo que fue al tiroteo de fondo.
class Shot:
	extends RefCounted
	var entry: Entry
	var source: Vector3 = Vector3.ZERO
	## Hora del reloj de sonido al disparar (s).
	var fired_at: float = 0.0
	var reports: Array[SoundCueReport] = []
	## Disparos que fueron al tiroteo de fondo (más lejos que «Tiroteo de fondo» de mix_settings).
	var background: int = 0
	## Armas: id del crack y de la ficha del estampido, para nombrar las capas.
	var crack_id: String = ""
	var shot_id: String = ""
	var aim: Aim = Aim.PAST_LISTENER
	## Tiroteo de prueba: disparos en total.
	var firefight_shots: int = 0
	## JUG-199 (S-3), fuego indirecto: segundos desde el disparo hasta que el proyectil cae (-1: no
	## vuela), si ya cayó, dónde está la pieza y a cuánto del blanco.
	var impact_in: float = -1.0
	var exploded: bool = false
	var battery_point: Vector3 = Vector3.ZERO
	var battery_distance: float = 0.0
	var arrival: Arrival = Arrival.REAL
	## JUG-201: los proyectiles de la andanada (uno solo si la pieza no tira andanadas). `impact_in` es
	## cuándo cae el primero; `last_impact_in`, el último.
	var rockets: Array[Rocket] = []
	var last_impact_in: float = -1.0
	var salvo_interval: float = 0.0
	var salvo_spread: float = 0.0
	## JUG-206, escuchar sin guardar: el lugar que se armó (`AUDITION_PLACES`), la distancia que se
	## usó (m) y una aclaración si hubo que cambiar algo (sin casa, distancia muy corta…).
	var audition_place: StringName = &""
	var audition_distance: float = 0.0
	var audition_note: String = ""

	## Si algún proyectil todavía está en el aire.
	func in_flight() -> bool:
		return impact_in >= 0.0 and not exploded

	## Cuántos proyectiles tiene la andanada (1 si no es andanada).
	func salvo_size() -> int:
		return maxi(rockets.size(), 1)

	## Cuántos ya cayeron.
	func landed_count() -> int:
		var count := 0
		for rocket in rockets:
			if rocket.exploded:
				count += 1
		return count


signal fired(shot: Shot)
## JUG-199: un proyectil de un disparo con vuelo cayó en `point` (la explosión ya se programó). JUG-201:
## una vez por cada cohete de la andanada.
signal impacted(shot: Shot, point: Vector3)

var service: SoundService
## Recibe las explosiones del laboratorio y se las pasa al sonido como en la partida (no se configura:
## solo se usa su señal `exploded`).
var relay: ExplosionService
var source_position: Vector3 = Vector3(0.0, 0.0, -100.0)
var aim: Aim = Aim.PAST_LISTENER
var arrival: Arrival = Arrival.REAL
## JUG-201: el Grad (y cualquier pieza con `salvo_count` > 1) dispara la andanada completa, como
## IndirectFireService. Apagado: un solo cohete (se oyen mejor las capas).
var full_salvo: bool = true
var last_shot: Shot
## JUG-206: ficha que se copia para escuchar una grabación sin guardarla (la del archivo abierto en el
## editor). Null: la del último sonido disparado, o el disparo de prueba.
var audition_definition: SoundEventDefinition

var _entries: Array[Entry] = []
var _collecting: Shot
var _rng := RandomNumberGenerator.new()
## Ráfaga o tiroteo en curso.
var _burst_entry: Entry
var _burst_left: int = 0
var _burst_wait: float = 0.0
var _firefight_left: float = 0.0
var _firefight_debt: float = 0.0
var _firefight_shot: Shot
var _firefight_explosions: Array[float] = []
## Proyectiles en el aire (disparos con vuelo que todavía no cayeron).
var _incoming: Array[Shot] = []
## Ficha del último sonido disparado (para escuchar sin guardar si no hay `audition_definition`).
var _last_definition: SoundEventDefinition
## JUG-251: copias sin bucle para probar el motor y las orugas (por ficha).
var _previews: Dictionary = {}
## JUG-252: escucha en bucle del motor y las orugas a una marcha elegida (0 parado, 1 a fondo): partes que suenan
## (clave de la fuente → reproductor) y la marcha.
var _loop_players: Dictionary = {}
var _loop_entries: Array[Entry] = []
var _loop_throttle: float = 0.35


func setup(sound: SoundService, explosion_relay: ExplosionService) -> void:
	service = sound
	relay = explosion_relay
	_rng.seed = RNG_SEED
	# JUG-203: el panel «Lo que se oyó» dice por qué no sonó cada capa.
	service.explain_layers = true
	service.connect_explosions(relay)
	service.cue_scheduled.connect(_on_cue_scheduled)
	reload_entries()


## Vuelve a leer las carpetas de sonidos y arma la lista.
func reload() -> void:
	service.load_library()
	# JUG-251: también vuelve a leer las definiciones del juego (un vehículo o explosivo nuevo aparece).
	service.rescan_sources()
	reload_entries()


func reload_entries() -> void:
	stop_loop_preview()
	_entries.clear()
	_previews.clear()
	var registry := service.sources()
	var explosives := registry.of_kind(SoundSource.KIND_EXPLOSIVE)
	explosives.sort_custom(func(a: SoundSource, b: SoundSource) -> bool:
		return (a.definition as ExplosiveDefinition).charge_kg < (b.definition as ExplosiveDefinition).charge_kg)
	for source in explosives:
		var explosive := source.definition as ExplosiveDefinition
		var entry := Entry.new()
		entry.kind = Kind.EXPLOSION
		entry.id = "explosion:" + explosive.explosive_id
		entry.name = source.display_name()
		entry.explosive = explosive
		entry.source = source
		_entries.append(entry)
	for source in registry.of_kind(SoundSource.KIND_WEAPON):
		var entry := Entry.new()
		entry.kind = Kind.WEAPON
		entry.id = source.key
		entry.name = source.display_name()
		entry.source = source
		if source.definition is VehicleWeaponDefinition:
			entry.vehicle_weapon = source.definition as VehicleWeaponDefinition
			entry.weapon = entry.vehicle_weapon.sound_weapon
		else:
			entry.weapon = source.definition as WeaponDefinition
		_entries.append(entry)
	for source in registry.sources:
		if source.kind in [SoundSource.KIND_EXPLOSIVE, SoundSource.KIND_WEAPON, SoundSource.KIND_MATERIAL]:
			continue
		var entry := Entry.new()
		entry.kind = Kind.SOURCE
		entry.id = "source:" + source.key
		entry.name = source.display_name()
		entry.source = source
		_entries.append(entry)
	var cues: Array[SoundEventDefinition] = []
	if service.library != null:
		cues.append_array(service.library.definitions)
	cues.append(service.test_explosion)
	if service.shots != null:
		cues.append(service.shots.test_shot)
		cues.append(service.shots.test_crack)
		for material in ImpactSurface.MATERIALS:
			cues.append(service.shots.test_impacts[material])
	for definition in cues:
		var entry := Entry.new()
		entry.kind = Kind.CUE
		entry.id = "cue:" + (definition.resource_path if not definition.resource_path.is_empty() else definition.event_id)
		entry.name = cue_name(definition)
		entry.definition = definition
		_entries.append(entry)


func entries() -> Array[Entry]:
	return _entries


func find_entry(id: String) -> Entry:
	for entry in _entries:
		if entry.id == id:
			return entry
	return null


## Ficha que suena hoy para `entry` (la de la carpeta o la de prueba).
func definition_for(entry: Entry) -> SoundEventDefinition:
	match entry.kind:
		Kind.EXPLOSION:
			return service.explosion_definitions.get(entry.explosive.explosive_id, service.test_explosion)
		Kind.WEAPON:
			if entry.vehicle_weapon != null and service.library != null \
					and service.library.has_recordings_for(entry.source_key()):
				return service.library.definition_for_source(entry.source_key())
			return service.shots.shot_definition(entry.weapon)
		Kind.SOURCE:
			return service.source_definition(entry.source_key())
	return entry.definition


## Si `entry` suena con grabaciones del usuario (y no con un sonido de prueba).
func uses_recordings(entry: Entry) -> bool:
	var definition := definition_for(entry)
	return definition != null and not definition.resource_path.is_empty() and not definition.variants.is_empty()


static func cue_name(definition: SoundEventDefinition) -> String:
	var material := ""
	for id in definition.material_ids:
		material = id
	if definition.event_id.begins_with("test_impact_") and not material.is_empty():
		return "Impacto de prueba: %s" % MATERIAL_NAMES.get(material, material)
	if not definition.display_name.is_empty():
		return definition.display_name
	return definition.event_id if not definition.event_id.is_empty() else definition.resource_path.get_file()


# --- Punto de escucha y fuente -----------------------------------------------------------------------

func listener_point() -> Vector3:
	service.refresh_listener_state()
	return service.listener.ground_point


func place_source(position: Vector3) -> void:
	source_position = Vector3(position.x, 0.0, position.z)


## Pone la fuente a `distance` m del punto de escucha, `angle` radianes a la derecha de «adelante»
## (adelante = hacia donde mira la cámara, arriba de la pantalla).
func place_relative(distance: float, angle: float) -> void:
	var listener := listener_point()
	var forward := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, service.listener.yaw)
	place_source(listener + forward.rotated(Vector3.UP, -angle) * maxf(distance, 0.0))


## Distancia en el suelo (m) y ángulo (radianes, a la derecha de adelante) de la fuente.
func source_relative() -> Vector2:
	var listener := listener_point()
	var offset := source_position - listener
	offset.y = 0.0
	var forward := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, service.listener.yaw)
	var right := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, service.listener.yaw)
	return Vector2(offset.length(), atan2(offset.dot(right), offset.dot(forward)))


func set_environment(value: SoundMixer.EchoSpace) -> void:
	service.set_environment(value)


# --- Disparar ----------------------------------------------------------------------------------------

## Dispara `entry` una vez desde la fuente. Devuelve lo que programó.
func trigger(entry: Entry) -> Shot:
	var shot := _new_shot(entry)
	_last_definition = definition_for(entry)
	_fire(entry, source_position, shot, true)
	last_shot = shot
	fired.emit(shot)
	return shot


## Ráfaga: varias veces seguidas (armas a su cadencia). Se para con `stop()`.
func start_burst(entry: Entry) -> void:
	stop()
	_burst_entry = entry
	_burst_left = BURST_COUNT[entry.kind]
	_burst_wait = 0.0


## Tiroteo de prueba alrededor del punto de escucha: muchos disparos y algunas explosiones a distancias
## al azar, para ver cómo se reparten las voces y el tiroteo de fondo sin saturar.
func start_firefight() -> void:
	stop()
	_firefight_left = FIREFIGHT_SECONDS
	_firefight_debt = 0.0
	_firefight_shot = _new_shot(null)
	_firefight_explosions.clear()
	for i in FIREFIGHT_EXPLOSIONS:
		_firefight_explosions.append(FIREFIGHT_SECONDS * (i + 0.5) / FIREFIGHT_EXPLOSIONS)
	last_shot = _firefight_shot
	fired.emit(_firefight_shot)


func is_running() -> bool:
	return _burst_left > 0 or _firefight_left > 0.0


func is_firefight() -> bool:
	return _firefight_left > 0.0


func stop() -> void:
	_burst_left = 0
	_burst_entry = null
	_firefight_left = 0.0
	stop_loop_preview()


## Avanza la ráfaga, el tiroteo y los proyectiles en el aire (llamar cada cuadro con el tiempo del juego).
func process(delta: float) -> void:
	_land_incoming()
	_update_loop_preview()
	if _burst_left > 0:
		_burst_wait -= delta
		while _burst_left > 0 and _burst_wait <= 0.0:
			trigger(_burst_entry)
			_burst_left -= 1
			_burst_wait += _burst_interval(_burst_entry)
		if _burst_left == 0:
			_burst_entry = null
	if _firefight_left > 0.0:
		var elapsed := FIREFIGHT_SECONDS - _firefight_left
		_firefight_left -= delta
		_firefight_debt += delta * FIREFIGHT_RATE
		while _firefight_debt >= 1.0:
			_firefight_debt -= 1.0
			_firefight_round()
		while not _firefight_explosions.is_empty() and _firefight_explosions[0] <= elapsed + delta:
			_firefight_explosions.remove_at(0)
			var heavy := find_entry("explosion:mortar_82")
			if heavy != null:
				_fire(heavy, _random_point(), _firefight_shot)
		if _firefight_left <= 0.0:
			_firefight_left = 0.0


func _burst_interval(entry: Entry) -> float:
	match entry.kind:
		Kind.WEAPON:
			return 60.0 / maxf(entry.weapon.rounds_per_minute if entry.weapon != null else 200.0, 60.0)
		Kind.EXPLOSION:
			return BURST_EXPLOSION_S
		Kind.SOURCE:
			return BURST_EXPLOSION_S
	return BURST_CUE_S


func _firefight_round() -> void:
	var shooter := _random_point()
	var listener := listener_point()
	# Uno de cada tres pasa cerca del punto de escucha (crack); los demás van hacia un costado.
	var target := listener + Vector3(_rng.randf_range(-6.0, 6.0), 1.0, _rng.randf_range(-6.0, 6.0))
	if _rng.randf() > 0.33:
		target = shooter + Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized() * 80.0
	var origin := shooter + Vector3(0.0, MUZZLE_HEIGHT, 0.0)
	var direction := (target - origin).normalized()
	var end := origin + direction * (origin.distance_to(target) + PASS_BEYOND_M)
	_firefight_shot.firefight_shots += 1
	var before := service.shots.background_shots
	_collecting = _firefight_shot
	service.play_shot(origin, end, null)
	_collecting = null
	_firefight_shot.background += service.shots.background_shots - before


func _random_point() -> Vector3:
	var listener := listener_point()
	var distance := FIREFIGHT_RANGE_M.x * pow(FIREFIGHT_RANGE_M.y / FIREFIGHT_RANGE_M.x, _rng.randf())
	return listener + Vector3(0.0, 0.0, -distance).rotated(Vector3.UP, _rng.randf() * TAU)


func _new_shot(entry: Entry) -> Shot:
	var shot := Shot.new()
	shot.entry = entry
	shot.source = source_position
	shot.fired_at = service.clock
	shot.aim = aim
	return shot


func _fire(entry: Entry, at: Vector3, shot: Shot, allow_flight: bool = false) -> void:
	_collecting = shot
	match entry.kind:
		Kind.EXPLOSION:
			if allow_flight and arrival != Arrival.INSTANT and flies(entry):
				_launch(entry, at, shot)
				_collecting = null
				return
			var report := ExplosionService.ExplosionReport.new()
			report.explosion_id = "sound_lab"
			report.explosive_id = entry.explosive.explosive_id
			report.definition = entry.explosive
			report.origin = at + Vector3(0.0, ExplosionService.ORIGIN_LIFT, 0.0)
			relay.exploded.emit(report)
		Kind.WEAPON:
			var definition := service.shots.shot_definition(entry.weapon)
			shot.shot_id = definition.event_id
			shot.crack_id = service.shots.crack_definition(definition).event_id
			var shots := _weapon_path(at, entry.weapon)
			var before := service.shots.background_shots
			# JUG-209: el tirador del laboratorio tiene id: su firma y el corte de colas en ráfaga.
			if entry.vehicle_weapon != null:
				shot.shot_id = definition_for(entry).event_id
				service.play_vehicle_shot(entry.vehicle_weapon, shots[0], shots[1], LAB_SHOOTER_ID)
			else:
				service.play_shot(shots[0], shots[1], entry.weapon, LAB_SHOOTER_ID)
			shot.background += service.shots.background_shots - before
		Kind.CUE:
			service.play_cue(entry.definition, at + Vector3(0.0, 0.5, 0.0))
		Kind.SOURCE:
			var definition := definition_for(entry)
			if definition != null and not definition.variants.is_empty():
				service.play_cue(preview_definition(definition, entry.source), at + Vector3(0.0, 1.0, 0.0))
	_collecting = null


## JUG-251: lo que suena al probar una fuente. Un bucle (motor, orugas) no puede ir a una voz común (sonaría para
## siempre): se prueba una copia sin bucle de LOOP_PREVIEW_S segundos.
func preview_definition(definition: SoundEventDefinition, source: SoundSource) -> SoundEventDefinition:
	if source == null or not source.loop:
		return definition
	if _previews.has(definition):
		return _previews[definition]
	var copy := SoundEventDefinition.new()
	SoundLibraryWriter.copy_settings(definition, copy)
	copy.layers = SoundEventDefinition.LAYER_MAIN
	for stream in definition.variants:
		copy.variants.append(_preview_stream(stream))
	_previews[definition] = copy
	return copy


static func _preview_stream(stream: AudioStream) -> AudioStream:
	var wav := stream as AudioStreamWAV
	if wav == null:
		return stream
	var clip := SoundWavTools.to_clip(wav)
	if clip == null:
		return stream
	var frames := roundi(LOOP_PREVIEW_S * clip.rate)
	var parts: Array[SoundClip] = [clip]
	var total := clip.frame_count()
	while total < frames and clip.frame_count() > 0:
		parts.append(clip)
		total += clip.frame_count()
	var joined := clip
	for i in range(1, parts.size()):
		joined = joined.inserted(joined.frame_count(), parts[i])
	joined = joined.slice(0, mini(frames, joined.frame_count()))
	var n := joined.frame_count()
	joined = joined.faded(n - mini(roundi(0.3 * joined.rate), n / 2), n, false)
	return SoundWavTools.clip_to_wav(joined)


# --- JUG-252: motor y orugas en bucle, con la marcha ------------------------------------------------------

## Las partes en bucle (motor, orugas…) del mismo dueño que `entry`; solo `entry` si `whole` es falso.
func loop_parts(entry: Entry, whole: bool = true) -> Array[Entry]:
	var out: Array[Entry] = []
	if entry == null or entry.source == null or not entry.source.loop:
		return out
	if not whole:
		out.append(entry)
		return out
	for other in _entries:
		if other.source != null and other.source.loop and other.source.kind == entry.source.kind \
				and other.source.owner_id == entry.source.owner_id:
			out.append(other)
	return out


## Empieza a sonar en bucle `entry` (y, con `whole`, las otras partes en bucle de su vehículo) en la fuente, con la
## marcha `loop_throttle()`. Suena hasta `stop_loop_preview()` o `stop()`. Devuelve si sonó algo.
func start_loop_preview(entry: Entry, whole: bool = false) -> bool:
	stop_loop_preview()
	for part in loop_parts(entry, whole):
		var definition := definition_for(part)
		if definition == null or definition.variants.is_empty():
			continue
		var player := AudioStreamPlayer3D.new()
		player.name = "LoopPreview_" + part.source.part
		player.stream = VehicleSounds.looped(definition.variants[0])
		# Como los bucles del juego (VehicleSounds): sin la atenuación de Godot; el volumen lo pone el sistema.
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.max_db = 6.0
		player.bus = SoundMixer.bus_for(definition.category)
		service.add_child(player)
		_loop_players[part.source.key] = player
		_loop_entries.append(part)
	_update_loop_preview()
	for key: String in _loop_players:
		(_loop_players[key] as AudioStreamPlayer3D).play()
	return not _loop_players.is_empty()


func stop_loop_preview() -> void:
	for key: String in _loop_players:
		var player := _loop_players[key] as AudioStreamPlayer3D
		if is_instance_valid(player):
			player.stop()
			player.queue_free()
	_loop_players.clear()
	_loop_entries.clear()


func is_loop_preview() -> bool:
	return not _loop_players.is_empty()


## Lo que suena ahora en bucle (para la interfaz y las pruebas).
func loop_preview_entries() -> Array[Entry]:
	return _loop_entries


func loop_preview_player(key: String) -> AudioStreamPlayer3D:
	return _loop_players.get(key, null)


## Marcha de 0 (parado, motor en ralentí) a 1 (a fondo).
func set_loop_throttle(value: float) -> void:
	_loop_throttle = clampf(value, 0.0, 1.0)
	_update_loop_preview()


func loop_throttle() -> float:
	return _loop_throttle


## Velocidad (m/s) que corresponde a la marcha para el vehículo de `entry` (su velocidad máxima en campo).
func loop_speed_mps(entry: Entry) -> float:
	var top := LOOP_TOP_SPEED_MPS
	if entry != null and entry.source != null and entry.source.definition is VehicleDefinition:
		top = maxf((entry.source.definition as VehicleDefinition).max_speed_field_kmh / 3.6, 1.0)
	return _loop_throttle * top


## Volumen extra (dB, x) y tono (y) de la parte `entry` a la marcha actual: los mismos que usa VehicleSounds en el
## juego. Las orugas paradas dan -80 dB.
func loop_tone(entry: Entry) -> Vector2:
	if entry.source != null and entry.source.part == "tracks":
		var speed := loop_speed_mps(entry)
		if speed < VehicleSounds.TRACKS_MIN_SPEED:
			return Vector2(-80.0, 1.0)
		return VehicleSounds.tracks_tone(speed)
	return VehicleSounds.engine_tone(_loop_throttle)


func _update_loop_preview() -> void:
	if _loop_players.is_empty():
		return
	var ground := SoundPropagation.ground_distance(source_position, service.listener.ground_point)
	var tone_m := SoundPropagation.tone_distance(ground, service.listener.camera_height, service.zoom_factor)
	for part in _loop_entries:
		var player := _loop_players.get(part.source.key, null) as AudioStreamPlayer3D
		var definition := definition_for(part)
		if player == null or not is_instance_valid(player) or definition == null:
			continue
		var tone := loop_tone(part)
		var gain := SoundPropagation.distance_gain_db(tone_m, definition.reference_distance_m, definition.effective_range_m())
		if player.is_inside_tree():
			player.global_position = source_position + Vector3.UP
		player.volume_db = definition.volume_db + gain + tone.x
		player.pitch_scale = maxf(tone.y, 0.05)


## Boca del arma y fin de la bala según `aim`.
func _weapon_path(at: Vector3, weapon: WeaponDefinition) -> Array[Vector3]:
	var origin := at + Vector3(0.0, MUZZLE_HEIGHT, 0.0)
	var listener := listener_point()
	var to_listener := listener - at
	to_listener.y = 0.0
	if to_listener.length() < 1.0:
		to_listener = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, service.listener.yaw)
	var side := to_listener.normalized().cross(Vector3.UP)
	if aim == Aim.PAST_LISTENER:
		var target := listener + side * PASS_OFFSET_M + Vector3(0.0, 1.0, 0.0)
		var direction := (target - origin).normalized()
		return [origin, origin + direction * (origin.distance_to(target) + PASS_BEYOND_M)]
	# Hacia el otro lado: la bala se aleja del punto de escucha y para a media distancia de su alcance.
	var away := -to_listener.normalized()
	var reach := weapon.max_range if weapon != null else 1000.0
	return [origin, origin + away * maxf(reach * 0.5, 5.0) + Vector3(0.0, -MUZZLE_HEIGHT + 0.05, 0.0)]


# --- Fuego indirecto (JUG-199, S-3) --------------------------------------------------------------------

## Si `entry` es un mortero, una pieza de artillería o un cohete con tiempo de vuelo.
static func flies(entry: Entry) -> bool:
	return entry != null and entry.kind == Kind.EXPLOSION and entry.explosive != null 		and entry.explosive.launch_kind != ExplosiveDefinition.LaunchKind.NONE and entry.explosive.flight_time_s > 0.0


## Plan del disparo de `entry` con `mode`: vuelo (s), distancia de la pieza al blanco (m), dónde está la
## pieza (detrás del blanco, del lado contrario al punto de escucha: el lado enemigo) y su distancia al
## punto de escucha (m). «Sin esperar» achica el vuelo y la distancia en la misma proporción.
func flight_plan(entry: Entry, mode: Arrival = arrival) -> Dictionary:
	if not flies(entry):
		return {}
	var flight := entry.explosive.flight_time_s
	var battery := entry.explosive.battery_distance_m
	if mode == Arrival.QUICK and flight > QUICK_FLIGHT_S:
		var scale := QUICK_FLIGHT_S / flight
		flight = QUICK_FLIGHT_S
		# Más cerca en proporción, y si hace falta un poco más: el disparo se oye antes que el silbido.
		var free := maxf(flight - whistle_length(entry), 0.0)
		battery = maxf(minf(battery * scale, SoundPropagation.SPEED_OF_SOUND * free * QUICK_ORDER_SHARE), QUICK_MIN_BATTERY_M)
	var listener := listener_point()
	var away := source_position - listener
	away.y = 0.0
	if away.length() < 1.0:
		away = Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, service.listener.yaw)
	var point := source_position + away.normalized() * battery
	var to_listener := SoundPropagation.ground_distance(point, listener)
	return {"flight": flight, "battery": battery, "point": point, "listener_distance": to_listener,
		"launch_delay": SoundPropagation.arrival_delay(to_listener)}


## Largo del silbido (o del soplido del cohete) que va a sonar para `entry` (s).
func whistle_length(entry: Entry) -> float:
	var base: SoundEventDefinition = service.explosion_definitions.get(entry.explosive.explosive_id, null)
	if base != null and not base.streams_for(SoundEventDefinition.LAYER_WHISTLE).is_empty():
		return base.streams_for(SoundEventDefinition.LAYER_WHISTLE)[0].get_length()
	var test := service.shells.test_rocket if entry.explosive.launch_kind == ExplosiveDefinition.LaunchKind.ROCKET else service.shells.test_whistle
	return test.variants[0].get_length() if not test.variants.is_empty() else 0.0


## Segundos que faltan para que caiga el proyectil de `shot` (0 si ya cayó o no vuela).
func seconds_to_impact(shot: Shot) -> float:
	if shot == null or not shot.in_flight():
		return 0.0
	return maxf(shot.impact_in - (service.clock - shot.fired_at), 0.0)


## Proyectiles en el aire.
func incoming_count() -> int:
	return _incoming.size()


## Los proyectiles en el aire no caen (al cerrar el laboratorio).
func cancel_incoming() -> void:
	_incoming.clear()


func _launch(entry: Entry, at: Vector3, shot: Shot) -> void:
	var plan := flight_plan(entry)
	var flight := float(plan["flight"])
	shot.arrival = arrival
	shot.impact_in = flight
	shot.battery_point = plan["point"]
	shot.battery_distance = float(plan["battery"])
	shot.source = at
	# JUG-201: la andanada, como IndirectFireService.fire: uno cada `salvo_interval_s`, el primero al
	# blanco y los demás repartidos al azar en un círculo de `salvo_spread_m`.
	var count := salvo_count(entry)
	shot.salvo_interval = entry.explosive.salvo_interval_s if count > 1 else 0.0
	shot.salvo_spread = entry.explosive.salvo_spread_m if count > 1 else 0.0
	for i in count:
		var rocket := Rocket.new()
		rocket.launch_at = i * shot.salvo_interval
		rocket.impact_at = rocket.launch_at + flight
		rocket.target = at
		if i > 0 and shot.salvo_spread > 0.0:
			var angle := _rng.randf() * TAU
			var radius := sqrt(_rng.randf()) * shot.salvo_spread
			rocket.target = at + Vector3(cos(angle), 0.0, sin(angle)) * radius
		shot.rockets.append(rocket)
	shot.last_impact_in = shot.rockets[shot.rockets.size() - 1].impact_at
	_launch_rocket(shot, shot.rockets[0], flight)
	_incoming.append(shot)


## Cuántos proyectiles dispara `entry` en el laboratorio (la andanada completa si `full_salvo`).
func salvo_count(entry: Entry) -> int:
	if not flies(entry):
		return 1
	return maxi(entry.explosive.salvo_count, 1) if full_salvo else 1


func _launch_rocket(shot: Shot, rocket: Rocket, seconds_to_impact: float) -> void:
	rocket.launched = true
	_collecting = shot
	service.play_incoming(shot.entry.explosive, shot.battery_point + Vector3(0.0, MUZZLE_HEIGHT, 0.0),
		rocket.target + Vector3(0.0, ExplosionService.ORIGIN_LIFT, 0.0), maxf(seconds_to_impact, 0.0))
	_collecting = null


## Hace salir y caer los proyectiles cuya hora llegó: cada uno que sale suena con `play_incoming` (su
## disparo lejano y su silbido); cada uno que cae se avisa como siempre (señal `exploded`).
func _land_incoming() -> void:
	var index := 0
	while index < _incoming.size():
		var shot := _incoming[index]
		var elapsed := service.clock - shot.fired_at
		var pending := false
		for rocket in shot.rockets:
			if not rocket.launched and elapsed >= rocket.launch_at:
				_launch_rocket(shot, rocket, rocket.impact_at - elapsed)
			if rocket.launched and not rocket.exploded and elapsed >= rocket.impact_at:
				rocket.exploded = true
				_fire(shot.entry, rocket.target, shot, false)
				impacted.emit(shot, rocket.target)
			pending = pending or not rocket.exploded
		if pending:
			index += 1
			continue
		_incoming.remove_at(index)
		shot.exploded = true


func _on_cue_scheduled(report: SoundCueReport) -> void:
	if _collecting != null:
		_collecting.reports.append(report)


# --- Escuchar sin guardar (JUG-206) --------------------------------------------------------------------

## Hace sonar `clip` sin guardarlo, por el mismo camino que el juego (SoundService: demora por la
## distancia, lejanía, eco y paredes), como si viniera de `distance_m` metros en `place`:
## - &"open": campo abierto (la fuente en una dirección sin casas en el medio);
## - &"indoor": la fuente adentro de la casa del laboratorio, el oído afuera, del lado de una pared sin
##   aberturas (suena apagado);
## - &"behind_houses": la fuente detrás de la casa y el oído del otro lado.
## Usa una copia en memoria de la ficha (`audition_definition`, o la del último sonido) con `clip` como
## única grabación de la capa `layer` (&"main", &"tail", &"far", &"mech"; los escombros, el silbido y el
## disparo lejano suenan como principal). No escribe nada en disco ni registra la copia en ningún lado.
## Avisa con `fired` como un disparo más: «Lo que se oyó» muestra la demora y las capas.
func audition_clip(clip: SoundClip, layer: StringName, distance_m: float, place: StringName) -> void:
	if clip == null or clip.is_empty() or service == null:
		return
	var base := audition_base()
	var temp := audition_copy(base, clip, layer)
	var stage := audition_stage(distance_m, place)
	var entry := Entry.new()
	entry.kind = Kind.CUE
	entry.id = AUDITION_ENTRY_ID
	var layer_text := str(SoundEventDefinition.LAYER_TEXT.get(audition_layer(layer), "principal"))
	entry.name = "Escuchar: %s (%s) · %s" % [cue_name(base), layer_text, AUDITION_PLACE_NAMES.get(stage["place"], "")]
	entry.definition = temp
	var shot := _new_shot(entry)
	shot.source = stage["source"]
	shot.audition_place = stage["place"]
	shot.audition_distance = float(stage["distance"])
	shot.audition_note = str(stage["note"])
	var options := {}
	if stage["ear"] != null:
		options["listener_point"] = stage["ear"]
	_collecting = shot
	service.play_cue(temp, stage["source"], options)
	_collecting = null
	last_shot = shot
	fired.emit(shot)


## La ficha que se copia para escuchar.
func audition_base() -> SoundEventDefinition:
	if audition_definition != null:
		return audition_definition
	if _last_definition != null:
		return _last_definition
	return service.shots.test_shot if service.shots != null else service.test_explosion


## Capa de la ficha (`SoundEventDefinition.LAYER_*`) para el nombre de su carpeta (&"main", &"shot",
## &"tail", &"far"…). Las que suenan aparte del sonido principal (escombros, silbido, disparo lejano)
## y los nombres desconocidos: la principal.
static func audition_layer(layer: StringName) -> int:
	var name := str(layer)
	for flag: int in SoundEventDefinition.LAYER_FOLDERS:
		if (SoundEventDefinition.LAYER_FOLDERS[flag] as Array).has(name):
			if flag in [SoundEventDefinition.LAYER_DEBRIS, SoundEventDefinition.LAYER_WHISTLE, SoundEventDefinition.LAYER_LAUNCH]:
				return SoundEventDefinition.LAYER_MAIN
			return flag
	return SoundEventDefinition.LAYER_MAIN


## Copia en memoria de `base` con `clip` como única grabación de la capa `layer` (y esa capa marcada).
## Las demás capas usan las grabaciones de `base`; sin grabación principal (escuchando la cola, por
## ejemplo) lleva un silencio cortito como principal, para que la cola pueda sonar. Sin enfriamiento
## (cada escucha suena) y sin ruta: no es una ficha de la carpeta.
static func audition_copy(base: SoundEventDefinition, clip: SoundClip, layer: StringName) -> SoundEventDefinition:
	var temp := base.duplicate() as SoundEventDefinition
	for flag: int in SoundEventDefinition.LAYER_FOLDERS:
		var streams: Array[AudioStream] = []
		match flag:
			SoundEventDefinition.LAYER_MAIN:
				streams.assign(base.variants)
			SoundEventDefinition.LAYER_TAIL:
				streams.assign(base.tail_variants)
			SoundEventDefinition.LAYER_FAR:
				streams.assign(base.far_variants)
			SoundEventDefinition.LAYER_MECH:
				streams.assign(base.mech_variants)
			SoundEventDefinition.LAYER_DEBRIS:
				streams.assign(base.debris_variants)
			SoundEventDefinition.LAYER_WHISTLE:
				streams.assign(base.whistle_variants)
			SoundEventDefinition.LAYER_LAUNCH:
				streams.assign(base.launch_variants)
		temp.set_streams(flag, streams)
	var flag := audition_layer(layer)
	var only: Array[AudioStream] = [SoundWavTools.clip_to_wav(clip)]
	temp.set_streams(flag, only)
	temp.layers |= flag
	if temp.variants.is_empty():
		var silence: Array[AudioStream] = [SoundWavTools.clip_to_wav(SoundClip.create(1, maxi(clip.rate / 100, 1), clip.rate))]
		temp.variants = silence
	temp.cooldown_s = 0.0
	temp.folder = ""
	return temp


## Dónde poner la fuente y el oído para escuchar a `distance_m` en `place`: {place, source, ear (null =
## el punto de escucha de siempre), distance, note}. Sin casa en el laboratorio, campo abierto.
func audition_stage(distance_m: float, place: StringName) -> Dictionary:
	var listener := listener_point()
	var distance := maxf(distance_m, 1.0)
	var note := ""
	var house := _audition_house()
	var chosen := place if AUDITION_PLACES.has(place) else &"open"
	if chosen != &"open" and house == null:
		note = "No hay ninguna casa en el laboratorio: se escuchó en campo abierto."
		chosen = &"open"
	if chosen == &"open":
		var direction := _open_direction(listener, distance)
		return {"place": chosen, "source": listener + direction * distance + Vector3(0.0, AUDITION_LIFT_M, 0.0),
			"ear": null, "distance": distance, "note": note}
	var footprint := _house_footprint(house)
	var center: Vector3 = footprint["center"]
	var radius: float = footprint["radius"]
	var side := _solid_side(house)
	var source := center
	if chosen == &"indoor":
		var least := radius + AUDITION_OUTSIDE_M
		if distance < least:
			note = "Desde adentro de la casa, como mínimo %d m (el oído queda afuera)." % ceili(least)
			distance = least
	else:
		var gap := radius + AUDITION_BEHIND_GAP_M
		var least := gap + radius + AUDITION_OUTSIDE_M
		if distance < least:
			note = "Con la casa en el medio, como mínimo %d m." % ceili(least)
			distance = least
		elif distance >= SoundOcclusion.BLOCKED_END_M:
			note = "A %d m o más las casas ya no tapan el sonido (regla del juego): suena como en campo abierto." % roundi(SoundOcclusion.BLOCKED_END_M)
		source = center - side * gap
	var ear := source + side * distance
	return {"place": chosen, "source": source + Vector3(0.0, AUDITION_LIFT_M, 0.0), "ear": Vector3(ear.x, 0.0, ear.z),
		"distance": distance, "note": note}


## La casa del laboratorio (el primer edificio que conoce el sonido), o null.
func _audition_house() -> Building:
	for building in service.buildings:
		if is_instance_valid(building) and building.is_inside_tree() and not building.room_ids().is_empty():
			return building
	return null


## Centro (en el suelo) y radio (m, media diagonal de la planta) de las habitaciones de `house`.
static func _house_footprint(house: Building) -> Dictionary:
	var box := AABB()
	var first := true
	for room_id in house.room_ids():
		var bounds := house.room(room_id).bounds
		box = bounds if first else box.merge(bounds)
		first = false
	var center := house.to_global(Vector3(box.get_center().x, 0.0, box.get_center().z))
	return {"center": Vector3(center.x, house.global_position.y, center.z),
		"radius": Vector2(box.size.x, box.size.z).length() * 0.5}


## Dirección horizontal desde el centro de `house` hacia una pared sin puerta ni ventana: de costado
## respecto de la primera entrada (y del lado contrario a una ventana, si la hay).
static func _solid_side(house: Building) -> Vector3:
	var basis := house.global_transform.basis
	var side := basis.x
	var entries := house.portals_of(Building.OUTSIDE)
	if not entries.is_empty():
		side = basis * Vector3.UP.cross(house.portal(entries[0]).normal)
	side.y = 0.0
	if side.length() < 0.001:
		side = Vector3.RIGHT
	side = side.normalized()
	for window_id in house.window_ids():
		var outward := basis * house.window(window_id).normal
		outward.y = 0.0
		if outward.length() > 0.001 and absf(outward.normalized().dot(side)) > 0.7:
			side = side if outward.normalized().dot(side) < 0.0 else -side
			break
	return side


## Dirección (desde el punto de escucha) sin casas en el medio para la fuente a `distance` m: la de
## adelante de la cámara o la primera libre girando de a 30°.
func _open_direction(listener: Vector3, distance: float) -> Vector3:
	var forward := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, service.listener.yaw)
	for step in 12:
		var direction := forward.rotated(Vector3.UP, step * PI / 6.0)
		var clear := true
		for building in service.buildings:
			if not is_instance_valid(building) or building.room_ids().is_empty():
				continue
			var footprint := _house_footprint(building)
			var center: Vector3 = footprint["center"]
			var along := clampf((center - listener).dot(direction), 0.0, distance)
			var closest := listener + direction * along
			if Vector2(closest.x - center.x, closest.z - center.z).length() < float(footprint["radius"]) + AUDITION_CLEARANCE_M:
				clear = false
				break
		if clear:
			return direction
	return forward


# --- Lo que se oye -----------------------------------------------------------------------------------

func active_voices() -> int:
	return service.voices.active_count() if service.voices != null else 0


func voice_capacity() -> int:
	return service.voices.voice_count() if service.voices != null else 0


## Voces sonando por categoría (nombre → cantidad), solo las que tienen alguna.
func voices_by_category() -> Dictionary:
	var out := {}
	if service.voices == null:
		return out
	for category in VoicePool.CATEGORY_COUNT:
		var count := service.voices.active_in_category(category)
		if count > 0:
			out[CATEGORY_NAMES[category]] = count
	return out


## Revisa las carpetas de sonidos (lo mismo que `tools/validate_sound.gd`). Solo informa.
func validate() -> SoundValidator:
	# Copias aparte (JUG-199): no refresca las fichas en uso, que pueden tener perillas sin guardar.
	var library := SoundLibrary.new().load_all(service.library_root, ResourceLoader.CACHE_MODE_IGNORE)
	# JUG-251: con las fuentes del juego, para la lista «Falta sonido».
	return SoundValidator.new().validate(library, service.sources())


## Silencio del laboratorio («para que no moleste»): apaga la salida (bus Master). Los cálculos, el
## informe y las voces siguen igual. Se devuelve al cerrar.
func set_muted(on: bool) -> void:
	var index := AudioServer.get_bus_index(SoundMixer.MASTER)
	if index >= 0:
		AudioServer.set_bus_mute(index, on)


func is_muted() -> bool:
	var index := AudioServer.get_bus_index(SoundMixer.MASTER)
	return index >= 0 and AudioServer.is_bus_mute(index)


## JUG-203: casilla «Impacto de la bala» de la página Probar: apaga el impacto de los disparos de las
## armas, solo en el laboratorio (en la partida siempre suena).
func set_impacts(on: bool) -> void:
	if service.shots != null:
		service.shots.play_impacts = on


func impacts_on() -> bool:
	return service.shots == null or service.shots.play_impacts


## Al cerrar el laboratorio: sin ráfagas, sin sonidos pendientes, sin voces sonando y sin silencio.
func close() -> void:
	stop()
	cancel_incoming()
	set_muted(false)
	if service != null:
		set_impacts(true)
		if service.cue_scheduled.is_connected(_on_cue_scheduled):
			service.cue_scheduled.disconnect(_on_cue_scheduled)
		service.disconnect_sources()
		service.clear()


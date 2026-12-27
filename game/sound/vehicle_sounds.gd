class_name VehicleSounds
extends RefCounted

## JUG-251 (primer paso de S-7): el sonido de los vehículos y de los cohetes. Solo escucha señales que ya existen
## y lee el estado del vehículo; nunca lo cambia.
##
## Golpes sueltos (pasan por SoundService.play_source, con demora por distancia, lejanía, paredes y voces):
## - disparo del arma principal (`VehicleGun.fired`): su ficha propia (`weapon:<id>`) o la del `sound_weapon`;
## - salva del lanzahumos (`TrackedVehicle.smoke_fired`): un «pop» por granada (hasta 4) separados por `ripple_seconds`;
## - oruga cortada (`track_broken`), deflagración de la munición (`VehicleDamageModel.cookoff_started`);
## - impacto contra el blindaje (`hit_resolved`): ficha `armor_hit:<munición>` o, si no hay, el impacto en metal;
## - salida de un cohete (`RocketProjectiles.launched`): ficha `rocket:<id>`.
## La explosión del vehículo y el impacto HE ya suenan por `ExplosionService.exploded` (`explosive:<id>`).
##
## En bucle: motor (más fuerte y agudo al acelerar) y orugas (solo andando, más fuertes cuanto más rápido). Para no
## cargar un combate grande suenan solo los MAX_LOOPS vehículos más cercanos al punto de escucha y dentro del alcance
## de su ficha. Limitación (documentada): el bucle no pasa todavía por la demora, la lejanía sintetizada ni las paredes;
## solo baja con la distancia.

## Vehículos con motor y orugas sonando a la vez como mucho.
const MAX_LOOPS: int = 4
## Motor: tono en ralentí y a plena carga (× velocidad de la grabación) y volumen extra de ralentí (dB).
const ENGINE_IDLE_PITCH: float = 0.8
const ENGINE_FULL_PITCH: float = 1.3
const ENGINE_IDLE_DB: float = -6.0
## Orugas: desde qué velocidad suenan (m/s), velocidad de volumen pleno y tonos.
const TRACKS_MIN_SPEED: float = 0.3
const TRACKS_FULL_SPEED: float = 8.0
const TRACKS_SLOW_PITCH: float = 0.7
const TRACKS_FAST_PITCH: float = 1.4
## Lanzahumos: cuántos «pop» como mucho por salva.
const SMOKE_POPS_MAX: int = 4

var service: SoundService
var vehicles: Array[TrackedVehicle] = []
## Medidas: duración del último `update` (µs) y bucles sonando.
var last_update_usec: int = 0
var loops_playing: int = 0
## Golpes programados por tipo (para el laboratorio y las pruebas).
var counts: Dictionary = {}
var _handlers: Dictionary = {}
var _loops: Dictionary = {}
var _rockets: Dictionary = {}
var _loop_parent: Node3D


func _init(owner: SoundService) -> void:
	service = owner


## Escucha a `vehicle` (llamar después de agregarlo al árbol: necesita su arma y su modelo de daño).
func register(vehicle: TrackedVehicle) -> void:
	if vehicle == null or vehicles.has(vehicle):
		return
	vehicles.append(vehicle)
	var links: Array = []
	if vehicle.gun != null:
		links.append([vehicle.gun.fired, func(muzzle: Transform3D, direction: Vector3) -> void: _on_gun(vehicle, muzzle, direction)])
	for extra in vehicle.extra_guns():
		links.append([extra.fired, func(muzzle: Transform3D, direction: Vector3) -> void: _on_gun(vehicle, muzzle, direction, extra)])
	if vehicle.missile_launcher != null:
		links.append([vehicle.missile_launcher.fired, func(muzzle: Transform3D, definition: MissileDefinition) -> void:
			_play("%s:%s" % [SoundSource.KIND_ROCKET, definition.rocket_id], muzzle.origin, "missile")])
	links.append([vehicle.smoke_fired, func(count: int) -> void: _on_smoke(vehicle, count)])
	links.append([vehicle.track_broken, func(_track: int, point: Vector3) -> void:
		_play(SoundSource.vehicle_key(_vehicle_id(vehicle), "track_break"), point, "track_break")])
	if vehicle.damage_model != null and vehicle.rig != null and vehicle.rig.wheeled:
		# JUG-293: pinchadura (silbido) y goma que revienta o se sale (golpe).
		links.append([vehicle.tires.punctured, func(_wheel: int, point: Vector3) -> void:
			_play(SoundSource.vehicle_key(_vehicle_id(vehicle), "puncture"), point, "puncture")])
		links.append([vehicle.tires.stage_changed, func(wheel: int, stage: int, previous: int, _impulse: Vector3) -> void:
			# JUG-294: los que revientan con la explosión del vehículo no se oyen aparte.
			if stage > previous and stage > VehicleTires.Stage.FLAT and (vehicle.wheel_wreck == null or not vehicle.wheel_wreck.is_quiet()):
				_play(SoundSource.vehicle_key(_vehicle_id(vehicle), "track_break"),
					vehicle.global_transform * vehicle.road_wheel_center(wheel), "track_break")])
	if vehicle.damage_model != null:
		links.append([vehicle.damage_model.hit_resolved, func(result: Dictionary) -> void: _on_hit(result)])
		links.append([vehicle.damage_model.cookoff_started, func() -> void:
			_play(SoundSource.vehicle_key(_vehicle_id(vehicle), "cookoff"), vehicle.global_position + Vector3.UP * 1.5, "cookoff")])
	for link: Array in links:
		(link[0] as Signal).connect(link[1])
	_handlers[vehicle] = links
	vehicle.tree_exiting.connect(func() -> void: unregister(vehicle), CONNECT_ONE_SHOT)


func unregister(vehicle: TrackedVehicle) -> void:
	vehicles.erase(vehicle)
	for link: Array in _handlers.get(vehicle, []):
		if (link[0] as Signal).is_connected(link[1]):
			(link[0] as Signal).disconnect(link[1])
	_handlers.erase(vehicle)
	_stop_loops(vehicle)


## Escucha la salida de los cohetes (RPG-7).
func connect_rockets(rockets: RocketProjectiles) -> void:
	if rockets == null or _rockets.has(rockets):
		return
	var handler := func(origin: Vector3, _direction: Vector3, definition: RocketDefinition) -> void:
		if definition != null:
			_play("%s:%s" % [SoundSource.KIND_ROCKET, definition.rocket_id], origin, "rocket")
	rockets.launched.connect(handler)
	_rockets[rockets] = handler


func disconnect_all() -> void:
	for vehicle in vehicles.duplicate():
		if is_instance_valid(vehicle):
			unregister(vehicle)
	vehicles.clear()
	for rockets: RocketProjectiles in _rockets:
		if is_instance_valid(rockets) and rockets.launched.is_connected(_rockets[rockets]):
			rockets.launched.disconnect(_rockets[rockets])
	_rockets.clear()


## Motor y orugas: volumen y tono según la marcha y la distancia (llamar cada cuadro).
func update() -> void:
	var t0 := Time.get_ticks_usec()
	loops_playing = 0
	if vehicles.is_empty():
		last_update_usec = 0
		return
	var ear := service.listener.ground_point
	var order: Array[TrackedVehicle] = []
	for vehicle in vehicles:
		if is_instance_valid(vehicle) and vehicle.is_inside_tree():
			order.append(vehicle)
	order.sort_custom(func(a: TrackedVehicle, b: TrackedVehicle) -> bool:
		return SoundPropagation.ground_distance(a.global_position, ear) < SoundPropagation.ground_distance(b.global_position, ear))
	for i in order.size():
		var vehicle := order[i]
		var alive := vehicle.damage_model == null or not vehicle.damage_model.destroyed
		if i >= MAX_LOOPS or not alive:
			_stop_loops(vehicle)
			continue
		var id := _vehicle_id(vehicle)
		var ground := SoundPropagation.ground_distance(vehicle.global_position, ear)
		var tone := SoundPropagation.tone_distance(ground, service.listener.camera_height, service.zoom_factor)
		var speed := absf(vehicle.forward_speed())
		var top := maxf(vehicle.definition.max_speed_field_kmh / 3.6, 1.0) if vehicle.definition != null else 12.0
		var load := clampf(speed / top + absf(vehicle.state.throttle) * 0.3, 0.0, 1.0) * vehicle.engine_factor
		var engine := engine_tone(load)
		_set_loop(vehicle, "engine", SoundSource.vehicle_key(id, "engine"), tone, engine.x, engine.y)
		if speed >= TRACKS_MIN_SPEED:
			var tracks := tracks_tone(speed)
			_set_loop(vehicle, "tracks", SoundSource.vehicle_key(id, "tracks"), tone, tracks.x, tracks.y)
		else:
			_stop_loop(vehicle, "tracks")
		_update_broken_tires(vehicle, id, tone, speed)
	last_update_usec = Time.get_ticks_usec() - t0


## JUG-293: goma suelta que golpea y llanta que raspa, solo las que cargan y andando; más rápido, más seguido y fuerte.
func _update_broken_tires(vehicle: TrackedVehicle, id: String, tone: float, speed: float) -> void:
	var flapping := false
	var grinding := false
	if vehicle.tires != null and vehicle.tires.any_damaged and speed >= TRACKS_MIN_SPEED:
		for i in vehicle.tires.tires.size():
			if vehicle.state.wheel_contact[i]:
				var stage := vehicle.tires.stage(i)
				flapping = flapping or stage == VehicleTires.Stage.FLAT or stage == VehicleTires.Stage.BURST
				grinding = grinding or stage == VehicleTires.Stage.RIM
	var share := clampf(speed / TRACKS_FULL_SPEED, 0.05, 1.0)
	for entry: Array in [["flat_tire", flapping], ["rim", grinding]]:
		if entry[1]:
			_set_loop(vehicle, entry[0], SoundSource.vehicle_key(id, entry[0]), tone, linear_to_db(share), lerpf(0.5, 1.5, share))
		else:
			_stop_loop(vehicle, entry[0])


## JUG-252: volumen extra (dB, x) y tono (× velocidad, y) del motor con carga `load` (0 ralentí, 1 a fondo). Lo usa
## también el laboratorio para oír el motor a distintas marchas.
static func engine_tone(engine_load: float) -> Vector2:
	var t := clampf(engine_load, 0.0, 1.0)
	return Vector2(lerpf(ENGINE_IDLE_DB, 0.0, t), lerpf(ENGINE_IDLE_PITCH, ENGINE_FULL_PITCH, t))


## JUG-252: volumen extra (dB, x) y tono (y) de las orugas andando a `speed` m/s (por debajo de TRACKS_MIN_SPEED no
## suenan: el que llama las apaga).
static func tracks_tone(speed: float) -> Vector2:
	var share := clampf(speed / TRACKS_FULL_SPEED, 0.05, 1.0)
	return Vector2(linear_to_db(share), lerpf(TRACKS_SLOW_PITCH, TRACKS_FAST_PITCH, clampf(speed / (TRACKS_FULL_SPEED * 1.5), 0.0, 1.0)))


## Reproductor del bucle `part` de `vehicle` (null si no suena).
func loop_player(vehicle: TrackedVehicle, part: String) -> AudioStreamPlayer3D:
	return (_loops.get(vehicle, {}) as Dictionary).get(part, null)


func stop_all() -> void:
	for vehicle: TrackedVehicle in _loops.keys():
		_stop_loops(vehicle)


# --- Golpes -------------------------------------------------------------------------------------------

func _on_gun(vehicle: TrackedVehicle, muzzle: Transform3D, direction: Vector3, gun: VehicleGun = null) -> void:
	if not is_instance_valid(vehicle) or vehicle.gun == null:
		return
	if gun == null:
		gun = vehicle.gun
	service.play_vehicle_shot(gun.definition, muzzle.origin, muzzle.origin + direction * 300.0, vehicle.entity_id)
	counts["gun"] = int(counts.get("gun", 0)) + 1


func _on_smoke(vehicle: TrackedVehicle, count: int) -> void:
	var launcher := vehicle.definition.smoke_launcher if vehicle.definition != null else null
	if launcher == null:
		return
	var id := launcher.launcher_id if not launcher.launcher_id.is_empty() else launcher.resource_path.get_file().get_basename()
	var key := "%s:%s" % [SoundSource.KIND_SMOKE_LAUNCHER, id]
	for i in mini(count, SMOKE_POPS_MAX):
		_play(key, vehicle.global_position + Vector3.UP * 2.0, "smoke", {"extra_delay": i * launcher.ripple_seconds})


func _on_hit(result: Dictionary) -> void:
	if not result.has("point"):
		return
	var key := "%s:%s" % [SoundSource.KIND_ARMOR_HIT, str(result.get("ammo", ""))]
	if service.source_definition(key) == null:
		key = SoundSource.material_key("metal")
	_play(key, result["point"], "armor_hit", {"material": "metal"})


func _play(key: String, position: Vector3, what: String, options: Dictionary = {}) -> void:
	service.play_source(key, position, options)
	counts[what] = int(counts.get(what, 0)) + 1


# --- Bucles -------------------------------------------------------------------------------------------

func _set_loop(vehicle: TrackedVehicle, part: String, key: String, tone_m: float, extra_db: float, pitch: float) -> void:
	var definition := service.source_definition(key)
	if definition == null or definition.variants.is_empty():
		_stop_loop(vehicle, part)
		return
	var range_m := definition.effective_range_m()
	if not SoundPropagation.in_range(tone_m, range_m):
		_stop_loop(vehicle, part)
		return
	var player := loop_player(vehicle, part)
	if player == null:
		player = _make_player(definition)
		if player == null:
			return
		if not _loops.has(vehicle):
			_loops[vehicle] = {}
		(_loops[vehicle] as Dictionary)[part] = player
	player.global_position = vehicle.global_position + Vector3.UP
	var gain := SoundPropagation.distance_gain_db(tone_m, definition.reference_distance_m, range_m)
	player.volume_db = definition.volume_db + gain + extra_db
	player.pitch_scale = maxf(pitch * (service.voices.time_pitch if service.voices != null else 1.0), 0.05)
	if not player.playing:
		player.play()
	loops_playing += 1


func _make_player(definition: SoundEventDefinition) -> AudioStreamPlayer3D:
	if _loop_parent == null or not is_instance_valid(_loop_parent):
		_loop_parent = Node3D.new()
		_loop_parent.name = "VehicleLoops"
		service.add_child(_loop_parent)
	var player := AudioStreamPlayer3D.new()
	player.stream = looped(definition.variants[0])
	# Como las voces del sonido (D418): sin la atenuación de Godot; el volumen por distancia lo pone el sistema.
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	player.max_db = 6.0
	player.bus = SoundMixer.bus_for(definition.category)
	_loop_parent.add_child(player)
	return player


## Copia en bucle de una grabación (no cambia la de la ficha, que es compartida).
static func looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			return wav
		var copy := wav.duplicate() as AudioStreamWAV
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
		copy.loop_begin = 0
		copy.loop_end = roundi(wav.get_length() * wav.mix_rate)
		return copy
	if stream is AudioStreamOggVorbis:
		var ogg := (stream as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		ogg.loop = true
		return ogg
	if stream is AudioStreamMP3:
		var mp3 := (stream as AudioStreamMP3).duplicate() as AudioStreamMP3
		mp3.loop = true
		return mp3
	return stream


func _stop_loop(vehicle: TrackedVehicle, part: String) -> void:
	var parts: Dictionary = _loops.get(vehicle, {})
	var player: AudioStreamPlayer3D = parts.get(part, null)
	if player != null:
		if is_instance_valid(player):
			player.queue_free()
		parts.erase(part)


func _stop_loops(vehicle: TrackedVehicle) -> void:
	for part: String in (_loops.get(vehicle, {}) as Dictionary).keys():
		_stop_loop(vehicle, part)
	_loops.erase(vehicle)


static func _vehicle_id(vehicle: TrackedVehicle) -> String:
	return vehicle.definition.vehicle_id if vehicle.definition != null else ""

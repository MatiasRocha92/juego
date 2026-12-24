class_name BackgroundFirefight
extends Node3D

## «Tiroteo de fondo» (doc 20 §7, JUG-194 S-2), como el combate lejano de Hell Let Loose o Company of
## Heroes: los disparos lejanos no suenan sueltos. Cada uno suma su energía a uno de 8 sectores
## alrededor del punto de escucha, en el momento en que su sonido llegaría (demora por distancia, D407).
## Cada sector es un solo reproductor con un fondo de tiroteo en bucle; su volumen sigue la energía que
## llega (más disparos o más cerca: más fuerte) y se apaga solo cuando deja de llegar.
## Usa sus propios 8 reproductores: no ocupa las voces del VoicePool. Solo presentación.

const SECTORS: int = 8
## Rueda de tiempo: casillas de 50 ms para los próximos 6,4 s de llegadas.
const SLOT_S: float = 0.05
const SLOTS: int = 128
## Cuánto «dura» la energía de un disparo en el fondo (s): integra los disparos en un nivel parejo.
const SMOOTHING_S: float = 0.6
## Cada disparo lejano cubre unos 0,3 s de sonido: relación entre energía por segundo y volumen.
const SHOT_LENGTH_S: float = 0.3
## Por debajo de esto el sector se calla (dB).
const SILENT_DB: float = -60.0
const FADE_DB_PER_S: float = 40.0

var bed: AudioStream
## Medidas.
var shots_added: int = 0

var _players: Array[AudioStreamPlayer3D] = []
## Energía por sector y casilla (SECTORS × SLOTS): suma de 10^(dB/10) de los disparos que llegan ahí.
var _wheel := PackedFloat32Array()
## Distancia de tono por energía (para colocar el sector a la distancia media de sus disparos).
var _wheel_distance := PackedFloat32Array()
## Nivel actual (energía por segundo, suavizada) y distancia media de cada sector.
var _level := PackedFloat32Array()
var _distance := PackedFloat32Array()
var _volume := PackedFloat32Array()
## Casilla consumida hasta ahora (número absoluto de casilla).
var _consumed_slot: int = -1
## Casillas con energía todavía sin consumir: con 0 y todo en silencio, `advance` no hace nada.
var _pending: int = 0
## Sectores sonando.
var _active: int = 0
## Lo último que se le dio a cada reproductor: solo se le vuelve a escribir si cambió.
var _set_volume := PackedFloat32Array()
var _set_band := PackedInt32Array()
var _set_position := PackedVector3Array()


func setup(stream: AudioStream) -> void:
	bed = stream
	for i in SECTORS:
		var player := AudioStreamPlayer3D.new()
		player.name = "Sector%d" % i
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		player.area_mask = 0
		player.stream = stream
		add_child(player)
		_players.append(player)
	_wheel.resize(SECTORS * SLOTS)
	_wheel_distance.resize(SECTORS * SLOTS)
	_level.resize(SECTORS)
	_distance.resize(SECTORS)
	_volume.resize(SECTORS)
	_volume.fill(SoundPropagation.SILENCE_DB)
	_set_volume.resize(SECTORS)
	_set_band.resize(SECTORS)
	_set_band.fill(-1)
	_set_position.resize(SECTORS)


## Un disparo lejano: llega a la hora `arrival` (reloj de sonido) desde `origin`, con volumen `gain_db`
## y distancia de tono `tone_m`. Barato: solo suma en la rueda.
func add(origin: Vector3, listener_point: Vector3, arrival: float, gain_db: float, tone_m: float) -> void:
	var angle := atan2(origin.z - listener_point.z, origin.x - listener_point.x)
	var sector := posmod(floori((angle + PI) / TAU * SECTORS), SECTORS)
	var slot := floori(arrival / SLOT_S)
	if _consumed_slot >= 0:
		slot = clampi(slot, _consumed_slot + 1, _consumed_slot + SLOTS)
	var index := sector * SLOTS + posmod(slot, SLOTS)
	var energy := pow(10.0, gain_db / 10.0)
	if _wheel[index] == 0.0:
		_pending += 1
	_wheel[index] += energy
	_wheel_distance[index] += energy * tone_m
	shots_added += 1


## Avanza hasta la hora `now` (reloj de sonido): consume lo que llegó, ajusta el volumen de cada sector
## y lo coloca en su dirección. `real_delta` (s reales) para los fundidos.
func advance(now: float, real_delta: float, listener_point: Vector3, band_edges: PackedFloat32Array,
		pitch: float = 1.0) -> void:
	var current := floori(now / SLOT_S)
	if _consumed_slot < 0:
		_consumed_slot = current - 1
	if _pending == 0 and _active == 0:
		_consumed_slot = maxi(_consumed_slot, current)
		return
	var steps := mini(current - _consumed_slot, SLOTS)
	var decay := exp(-SLOT_S / SMOOTHING_S)
	for step in steps:
		var slot := posmod(_consumed_slot + 1 + step, SLOTS)
		for sector in SECTORS:
			var index := sector * SLOTS + slot
			var energy := _wheel[index]
			_level[sector] *= decay
			if energy > 0.0:
				_level[sector] += energy / SMOOTHING_S
				_distance[sector] = _wheel_distance[index] / energy if _distance[sector] <= 0.0 \
					else lerpf(_distance[sector], _wheel_distance[index] / energy, 0.3)
				_wheel[index] = 0.0
				_wheel_distance[index] = 0.0
				_pending -= 1
	if current > _consumed_slot:
		_consumed_slot = current
	for sector in SECTORS:
		var target := SoundPropagation.SILENCE_DB
		if _level[sector] > 0.0:
			target = 10.0 * log(_level[sector] * SHOT_LENGTH_S) / SoundPropagation.LN10
		# Sube al instante, baja con un fundido (sin cortes).
		var volume := _volume[sector]
		volume = target if target > volume else maxf(target, volume - FADE_DB_PER_S * real_delta)
		_volume[sector] = volume
		var player := _players[sector]
		if volume > SILENT_DB:
			var angle := (sector + 0.5) / SECTORS * TAU - PI
			var distance := maxf(_distance[sector], 50.0)
			var place := listener_point + Vector3(cos(angle), 0.0, sin(angle)) * distance
			if not player.playing or place.distance_squared_to(_set_position[sector]) > 4.0:
				player.global_position = place
				_set_position[sector] = place
			if not player.playing or absf(volume - _set_volume[sector]) > 0.1:
				player.volume_db = volume
				_set_volume[sector] = volume
			if player.pitch_scale != pitch:
				player.pitch_scale = pitch
			var band := SoundPropagation.band_for(distance, band_edges)
			if band != _set_band[sector]:
				player.bus = SoundMixer.band_bus(SoundEventDefinition.Category.WEAPONS, band)
				_set_band[sector] = band
			if not player.playing:
				# Cada sector empieza en otra parte del bucle: no suenan todos iguales.
				player.play(fmod(sector * 0.53, maxf(bed.get_length(), 0.1)))
				_active += 1
		elif player.playing:
			player.stop()
			_active -= 1
			_level[sector] = 0.0
			_distance[sector] = 0.0


func active_count() -> int:
	var count := 0
	for player in _players:
		count += 1 if player.playing else 0
	return count


func sector_volume_db(sector: int) -> float:
	return _volume[sector]


func clear() -> void:
	for player in _players:
		player.stop()
	_active = 0
	_pending = 0
	_set_band.fill(-1)
	_wheel.fill(0.0)
	_wheel_distance.fill(0.0)
	_level.fill(0.0)
	_distance.fill(0.0)
	_volume.fill(SoundPropagation.SILENCE_DB)
	_consumed_slot = -1

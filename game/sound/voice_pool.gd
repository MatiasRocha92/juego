class_name VoicePool
extends Node3D

## Grupo fijo de reproductores 3D («voces») que se reutilizan: no se crea un nodo por sonido.
## Cada voz tiene la atenuación de Godot apagada: el volumen lo calcula SoundService y el reproductor
## solo pone el sonido del lado correcto (izquierda/derecha) según el AudioListener3D.
##
## S-1b (doc 20 §7): límite total, por categoría y por ficha. Si no hay lugar, el sonido nuevo le quita
## la voz al de menor puntaje del grupo que está lleno, siempre que lo supere por `steal_margin`.
## Al cortar una voz, Godot la apaga con un fundido de un bloque de mezcla (unos 10 ms) en vez de un
## corte seco (medido en tools/probe_sound_steal.gd). JUG-212: eso suena a corte en colas largas; ahora
## la voz robada se apaga con un fundido propio de `steal_fade_ms` (40 ms): su reproductor pasa a uno
## de los STEAL_SPARES reproductores de reserva, que termina el fundido, y la voz sigue de inmediato con
## el reproductor de reserva que estaba libre (el sonido nuevo no se demora). Si las reservas están
## todas ocupadas (más de STEAL_SPARES robos en 40 ms), corta como antes con el fundido de Godot.
## JUG-209:
## - robo de colas: si el robo por puntaje no alcanza, el sonido nuevo puede tomar la voz de un sonido
##   de su misma categoría (o ficha, si lo que se llenó es la ficha) que ya pasó su golpe (más de
##   TAIL_STEAL_AGE_MS sonando) y al que menos le falta para terminar, salvo que sea mucho más
##   importante (TAIL_STEAL_MARGIN). Así una andanada no pierde golpes nuevos por colas viejas, sin
##   usar más voces ni quitarle voces a otras categorías;
## - `fade_out`: baja una voz a silencio en unos ms y la libera (las colas de una ráfaga).
## JUG-212 (reloj de las voces): la hora de las voces es la de reproducción: corre con la hora real
## salvo con el juego en pausa (árbol en pausa), en que se congela, igual que los reproductores (Godot
## los pone en pausa) y que el reloj del sonido. Los fundidos se miden en segundos del reloj del sonido:
## con la cámara lenta en «seguir» (voces más lentas) duran 1 / `time_pitch` veces más en hora real.

enum Result {
	PLAYED = 0,
	## Todas las voces ocupadas por sonidos más importantes.
	FULL_TOTAL = -1,
	## Las voces de su categoría ocupadas por sonidos más importantes.
	FULL_CATEGORY = -2,
	## Las voces de su misma ficha ocupadas (`max_instances`).
	FULL_EVENT = -3,
	## El grupo no está en el árbol.
	NOT_READY = -4,
}

const DEFAULT_VOICES: int = 40
## Grupo propio de las colas de eco (S-1c): no es una categoría de ficha.
const ECHO_CATEGORY: int = 6
const CATEGORY_COUNT: int = 7
## Peso de cada categoría en el puntaje (SoundEventDefinition.Category y, al final, el eco). Las voces
## de los soldados pesan más que el combate: una orden del líder no la tapa un tiroteo.
const CATEGORY_WEIGHT: PackedFloat32Array = [10.0, 20.0, 0.0, 30.0, -10.0, 40.0, -5.0]
## Cuánto puntaje pierde un sonido en el borde de su alcance (doc 20: 40 × distancia / alcance).
const DISTANCE_WEIGHT: float = 40.0
const MAX_MS: int = 9223372036854775807
## JUG-209: robo de colas. Un sonido con menos de esto sonando (ms) todavía está en su golpe: no se roba.
const TAIL_STEAL_AGE_MS: int = 400
## JUG-209: el robo de colas no le quita la voz a un sonido que supera al nuevo por más de este puntaje
## (la mitad del peso de la distancia: un sonido en el borde de su alcance no corta uno cercano).
const TAIL_STEAL_MARGIN: float = 20.0
## Volumen al que termina un fundido (dB).
const FADE_FLOOR_DB: float = -60.0
## JUG-212: fundido propio de una voz robada (ms del reloj de sonido) y reproductores de reserva para
## hacerlo sin demorar el sonido nuevo. 6 reservas = 6 robos en 40 ms (150 por segundo) sin volver al
## corte de Godot; cada reserva solo suena durante su fundido.
const STEAL_FADE_MS: int = 40
const STEAL_SPARES: int = 6

var settings: SoundMixSettings
## JUG-209 (pruebas): se suma a la hora real de las voces, para simular el paso del tiempo sin esperar.
var clock_offset_ms: int = 0
## JUG-209: robo de colas encendido (solo se apaga para medir la diferencia).
var tail_steal_enabled: bool = true
## JUG-209: medidas: voces tomadas por el robo de colas y fundidos terminados.
var tail_steal_count: int = 0
var fade_count: int = 0
## Factor de tono por la cámara lenta (1 = normal). No se aplica a la interfaz.
var time_pitch: float = 1.0
## Resultado del último pedido y, si robó, a quién (el `owner` que se le pasó a esa voz).
var last_result: Result = Result.PLAYED
var last_stolen_owner: Object = null
## JUG-209: si el último robo fue por la regla de las colas, y cuánto llevaba sonando la voz robada (ms).
var last_tail_steal: bool = false
var last_stolen_age_ms: int = 0
## Medidas.
var steal_count: int = 0
## JUG-212: fundido de los robos (ms; 0 = el corte de Godot de ~10 ms). Robos que se apagaron con el
## fundido propio y los que no encontraron reserva libre.
var steal_fade_ms: int = STEAL_FADE_MS
var steal_fades: int = 0
var steal_fade_misses: int = 0

var _players: Array[AudioStreamPlayer3D] = []
## Hora real (ms, Time.get_ticks_msec) en que cada voz queda libre. Se usa la hora real porque el
## sonido suena en tiempo real; y porque el controlador de audio de las pruebas (Dummy) no garantiza
## la señal `finished`.
var _busy_until_ms := PackedInt64Array()
var _category := PackedInt32Array()
var _score := PackedFloat32Array()
var _event_key := PackedInt64Array()
var _base_pitch := PackedFloat32Array()
var _owner: Array[Object] = []
## Cuentas al día de las voces sonando (se rehacen en `_rescan` cuando alguna termina).
var _active_total: int = 0
var _category_counts := PackedInt32Array()
var _event_counts: Dictionary = {}
## Voces libres; la última es la próxima en usarse.
var _free := PackedInt32Array()
## Hora real (ms) en que termina la primera voz sonando: hasta entonces las cuentas valen.
var _next_expiry_ms: int = 0
## JUG-209: hora real (ms) en que empezó cada voz, y número de serie de su reproducción (cambia con cada
## sonido nuevo en esa voz: así un fundido pedido tarde no apaga al sonido que la reusó).
var _started_ms := PackedInt64Array()
var _serial := PackedInt64Array()
var _next_serial: int = 1
## JUG-209: fundidos en curso: hora de inicio (−1 = ninguno), duración (ms) y volumen de partida (dB).
var _fade_start_ms := PackedInt64Array()
var _fade_ms := PackedInt64Array()
var _fade_from_db := PackedFloat32Array()
var _fading: int = 0
## JUG-209: voz para el robo de colas que encontró la última búsqueda de _weakest (−1 = ninguna).
var _tail_candidate: int = -1
## JUG-212: reservas para el fundido de los robos: su reproductor, hora de inicio del fundido (−1 =
## libre), duración (ms) y volumen de partida (dB).
var _spares: Array[AudioStreamPlayer3D] = []
var _spare_start_ms := PackedInt64Array()
var _spare_ms := PackedInt64Array()
var _spare_from_db := PackedFloat32Array()
var _releasing: int = 0
## JUG-212: pausa. Hora real (ms) en que empezó la pausa en curso (−1 = sin pausa) y ms de pausa sumados.
var _paused_since_ms: int = -1
var _paused_total_ms: int = 0


## Puntaje de un sonido (doc 20 §7 y JUG-182): prioridad de la ficha + peso de la categoría, menos lo
## lejos que está dentro de su alcance.
static func score_for(priority: int, category: int, tone_m: float, range_m: float) -> float:
	var share := clampf(tone_m / range_m, 0.0, 1.0) if range_m > 0.0 else 0.0
	return float(priority) + CATEGORY_WEIGHT[category] - DISTANCE_WEIGHT * share


func setup(voice_count: int = DEFAULT_VOICES, mix: SoundMixSettings = null) -> void:
	settings = mix if mix != null else SoundMixSettings.new()
	for i in voice_count:
		var player := AudioStreamPlayer3D.new()
		player.name = "Voice%02d" % i
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		player.max_polyphony = 1
		# Ningún Area3D le cambia el bus: el oyente no tiene eco de habitación (D410).
		player.area_mask = 0
		add_child(player)
		_players.append(player)
	_busy_until_ms.resize(voice_count)
	_busy_until_ms.fill(0)
	_category.resize(voice_count)
	_score.resize(voice_count)
	_event_key.resize(voice_count)
	_base_pitch.resize(voice_count)
	_base_pitch.fill(1.0)
	_owner.resize(voice_count)
	_category_counts.resize(CATEGORY_COUNT)
	_started_ms.resize(voice_count)
	_started_ms.fill(0)
	_serial.resize(voice_count)
	_serial.fill(0)
	_fade_start_ms.resize(voice_count)
	_fade_start_ms.fill(-1)
	_fade_ms.resize(voice_count)
	_fade_from_db.resize(voice_count)
	for i in STEAL_SPARES:
		var spare := AudioStreamPlayer3D.new()
		spare.name = "StealFade%d" % i
		spare.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		spare.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		spare.max_polyphony = 1
		spare.area_mask = 0
		add_child(spare)
		_spares.append(spare)
	_spare_start_ms.resize(STEAL_SPARES)
	_spare_start_ms.fill(-1)
	_spare_ms.resize(STEAL_SPARES)
	_spare_from_db.resize(STEAL_SPARES)
	_next_expiry_ms = 0
	set_process(false)


func voice_count() -> int:
	return _players.size()


## Hora de las voces (ms): la real menos lo que estuvo el juego en pausa (JUG-212).
func _now() -> int:
	var real := _paused_since_ms if _paused_since_ms >= 0 else Time.get_ticks_msec()
	return real - _paused_total_ms + clock_offset_ms


## JUG-212: hora de las voces (ms), para pruebas y medidas.
func now_ms() -> int:
	return _now()


## JUG-212: con el árbol en pausa la hora de las voces se congela (los reproductores también se pausan).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		set_paused_clock(true)
	elif what == NOTIFICATION_UNPAUSED:
		set_paused_clock(false)


## JUG-212: congela (`paused`) o reanuda la hora de las voces. Lo llama la pausa del árbol.
func set_paused_clock(paused: bool) -> void:
	var real := Time.get_ticks_msec()
	if paused and _paused_since_ms < 0:
		_paused_since_ms = real
	elif not paused and _paused_since_ms >= 0:
		_paused_total_ms += real - _paused_since_ms
		_paused_since_ms = -1


func is_clock_paused() -> bool:
	return _paused_since_ms >= 0


## JUG-212: ms de hora real que dura un fundido de `seconds` del reloj del sonido en una voz de
## `category` (con la cámara lenta en «seguir» las voces del mundo van más lentas).
func _fade_real_ms(seconds: float, category: int) -> int:
	var pitch := time_pitch if category != SoundEventDefinition.Category.UI else 1.0
	return maxi(roundi(seconds * 1000.0 / maxf(pitch, 0.05)), 1)


## JUG-209: número de serie de la reproducción que ocupa la voz `index` (para `fade_out`).
func serial_of(index: int) -> int:
	return _serial[index] if index >= 0 and index < _serial.size() else 0


## JUG-209: si la voz `index` se está apagando con un fundido.
func is_fading(index: int) -> bool:
	return index >= 0 and index < _fade_start_ms.size() and _fade_start_ms[index] >= 0


func fading_count() -> int:
	return _fading


## JUG-209: baja la voz `index` a silencio en `seconds` y la libera, si sigue sonando la misma
## reproducción (`serial`). Devuelve si empezó el fundido.
func fade_out(index: int, serial: int, seconds: float) -> bool:
	if index < 0 or index >= _players.size() or serial == 0 or _serial[index] != serial:
		return false
	var now := _now()
	if _busy_until_ms[index] <= now or _fade_start_ms[index] >= 0:
		return false
	_fade_start_ms[index] = now
	_fade_ms[index] = _fade_real_ms(seconds, _category[index])
	_fade_from_db[index] = _players[index].volume_db
	# La voz queda ocupada hasta que termina el fundido (no más que lo que le quedaba).
	_busy_until_ms[index] = mini(_busy_until_ms[index], now + _fade_ms[index] + 1)
	_next_expiry_ms = mini(_next_expiry_ms, _busy_until_ms[index])
	_fading += 1
	set_process(true)
	return true


## JUG-209: avanza los fundidos (lo llama `_process`; las pruebas pueden llamarlo directo).
func update_fades() -> void:
	if _fading == 0 and _releasing == 0:
		set_process(false)
		return
	var now := _now()
	if _releasing > 0:
		_update_releases(now)
	if _fading == 0:
		if _releasing == 0:
			set_process(false)
		return
	for i in _fade_start_ms.size():
		var start := _fade_start_ms[i]
		if start < 0:
			continue
		var t := float(now - start) / float(_fade_ms[i])
		if t >= 1.0:
			_end_fade(i)
			_players[i].stop()
			_busy_until_ms[i] = mini(_busy_until_ms[i], now)
			_next_expiry_ms = 0
			fade_count += 1
			continue
		# Baja la amplitud en línea recta (suena parejo, sin el «pozo» de bajar en dB).
		_players[i].volume_db = maxf(_fade_from_db[i] + linear_to_db(maxf(1.0 - t, 0.001)), _fade_from_db[i] + FADE_FLOOR_DB)
	if _fading == 0 and _releasing == 0:
		set_process(false)


## JUG-212: avanza los fundidos de las voces robadas (en las reservas) y las libera al terminar.
func _update_releases(now: int) -> void:
	for k in _spare_start_ms.size():
		var start := _spare_start_ms[k]
		if start < 0:
			continue
		var t := float(now - start) / float(_spare_ms[k])
		var spare := _spares[k]
		if t >= 1.0:
			spare.stop()
			_spare_start_ms[k] = -1
			_releasing -= 1
			continue
		spare.volume_db = maxf(_spare_from_db[k] + linear_to_db(maxf(1.0 - t, 0.001)), _spare_from_db[k] + FADE_FLOOR_DB)


## JUG-212: reservas apagándose ahora.
func releasing_count() -> int:
	return _releasing


## JUG-212: la voz `index` (sonando, a punto de reusarse) se apaga en `steal_fade_ms` en una reserva
## libre, y la voz se queda con el reproductor de esa reserva (parado). Devuelve si hubo reserva.
func _release_to_spare(index: int, now: int) -> bool:
	if steal_fade_ms <= 0:
		return false
	var k := _spare_start_ms.find(-1)
	if k < 0:
		steal_fade_misses += 1
		return false
	var playing := _players[index]
	if not playing.playing:
		return false
	var idle := _spares[k]
	_players[index] = idle
	_spares[k] = playing
	_spare_start_ms[k] = now
	_spare_ms[k] = _fade_real_ms(steal_fade_ms / 1000.0, _category[index])
	# Si ya se estaba apagando (ráfaga), sigue desde el volumen que tenía.
	_spare_from_db[k] = playing.volume_db
	_releasing += 1
	steal_fades += 1
	set_process(true)
	return true


func _process(_delta: float) -> void:
	update_fades()


func _end_fade(index: int) -> void:
	if _fade_start_ms[index] >= 0:
		_fade_start_ms[index] = -1
		_fading -= 1


func active_count() -> int:
	var now := _now()
	var count := 0
	for i in _players.size():
		if _busy_until_ms[i] > now:
			count += 1
	return count


## Voces sonando de una categoría.
func active_in_category(category: int) -> int:
	var now := _now()
	var count := 0
	for i in _players.size():
		if _busy_until_ms[i] > now and _category[i] == category:
			count += 1
	return count


func is_active(index: int) -> bool:
	return _busy_until_ms[index] > _now()


func owner_of(index: int) -> Object:
	return _owner[index]


## Reproduce `stream` en `position` (mundo). Devuelve el número de voz (≥ 0) o un `Result` negativo.
## `event_key` agrupa los sonidos de una misma ficha (para `max_instances`); `owner` es lo que se
## devuelve en `last_stolen_owner` si otra voz se la quita a esta.
func request(stream: AudioStream, position: Vector3, bus: StringName, volume_db: float,
		pitch_scale: float = 1.0, category: int = SoundEventDefinition.Category.WEAPONS,
		score: float = 50.0, event_key: int = 0, max_instances: int = 0, owner: Object = null) -> int:
	last_stolen_owner = null
	last_tail_steal = false
	if not is_inside_tree() or _players.is_empty():
		last_result = Result.NOT_READY
		return Result.NOT_READY
	var now := _now()
	# Las cuentas se rehacen solo si alguna voz terminó desde la última vez.
	if now >= _next_expiry_ms:
		_rescan(now)
	var in_event: int = _event_counts.get(event_key, 0) if event_key != 0 else 0
	var full := Result.PLAYED
	if max_instances > 0 and in_event >= max_instances:
		full = Result.FULL_EVENT
	elif _category_counts[category] >= settings.category_limit(category):
		full = Result.FULL_CATEGORY
	elif _active_total >= mini(settings.max_voices, _players.size()) or _free.is_empty():
		full = Result.FULL_TOTAL
	var index := -1
	if full == Result.PLAYED:
		index = _free[-1]
		_free.remove_at(_free.size() - 1)
	else:
		var victim := _weakest(now, full, category, event_key, score)
		if victim < 0 or score < _score[victim] + settings.steal_margin:
			# JUG-209: robo de colas (la voz que ya pasó su golpe y menos le falta; la buscó `_weakest`).
			victim = _tail_candidate
			if victim < 0:
				last_result = full
				return full
			tail_steal_count += 1
			last_tail_steal = true
		index = victim
		last_stolen_owner = _owner[victim]
		last_stolen_age_ms = now - _started_ms[victim]
		steal_count += 1
		_forget(victim)
		_release_to_spare(victim, now)
	_start(index, stream, position, bus, volume_db, pitch_scale, category, score, event_key, owner, now)
	last_result = Result.PLAYED
	return index


## Rehace las cuentas de voces sonando (total, por categoría, por ficha), la lista de libres y la
## próxima hora en que alguna termina.
func _rescan(now: int) -> void:
	_active_total = 0
	_category_counts.fill(0)
	_event_counts.clear()
	_free.clear()
	var next := MAX_MS
	var busy := _busy_until_ms
	# Al revés: la voz libre de número más bajo queda al final de `_free` y se usa primero.
	for i in range(busy.size() - 1, -1, -1):
		var until := busy[i]
		if until <= now:
			_free.append(i)
			continue
		_active_total += 1
		_category_counts[_category[i]] += 1
		var key := _event_key[i]
		if key != 0:
			_event_counts[key] = int(_event_counts.get(key, 0)) + 1
		if until < next:
			next = until
	_next_expiry_ms = next


## La voz sonando de menor puntaje del grupo lleno (`full`); −1 si no hay. En la misma pasada (JUG-209)
## deja en `_tail_candidate` la voz para el robo de colas (regla en el encabezado de la clase), o −1.
func _weakest(now: int, full: Result, category: int, event_key: int, score: float = -INF) -> int:
	var weakest := -1
	var low := INF
	var busy := _busy_until_ms
	var scores := _score
	var tail := -1
	var tail_left := MAX_MS
	var tail_ok := tail_steal_enabled
	var oldest_start := now - TAIL_STEAL_AGE_MS
	var tail_limit := score + TAIL_STEAL_MARGIN
	for i in busy.size():
		var until := busy[i]
		if until <= now:
			continue
		if full == Result.FULL_EVENT and _event_key[i] != event_key:
			continue
		var same_category := _category[i] == category
		if full == Result.FULL_CATEGORY and not same_category:
			continue
		if scores[i] < low:
			low = scores[i]
			weakest = i
		# Robo de colas: misma ficha (si se llenó la ficha) o misma categoría; pasado su golpe; no mucho
		# más importante; la que menos le falta.
		if tail_ok and same_category and _started_ms[i] <= oldest_start and scores[i] <= tail_limit and until - now < tail_left:
			tail_left = until - now
			tail = i
	_tail_candidate = tail
	return weakest


## Saca de las cuentas a una voz sonando (antes de reusarla).
func _forget(index: int) -> void:
	_active_total -= 1
	_category_counts[_category[index]] -= 1
	var key := _event_key[index]
	if key != 0 and _event_counts.has(key):
		_event_counts[key] = int(_event_counts[key]) - 1


func _start(index: int, stream: AudioStream, position: Vector3, bus: StringName, volume_db: float,
		pitch_scale: float, category: int, score: float, event_key: int, owner: Object, now: int) -> void:
	var player := _players[index]
	# stop() deja que Godot apague lo que sonaba con su fundido corto: sin clic.
	player.stop()
	var pitch := pitch_scale * (time_pitch if category != SoundEventDefinition.Category.UI else 1.0)
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.global_position = position
	player.play()
	_category[index] = category
	_score[index] = score
	_event_key[index] = event_key
	_base_pitch[index] = pitch_scale
	_owner[index] = owner
	_end_fade(index)
	_started_ms[index] = now
	_serial[index] = _next_serial
	_next_serial += 1
	var until := now + ceili(stream.get_length() / maxf(pitch, 0.01) * 1000.0) + 1
	_busy_until_ms[index] = until
	_active_total += 1
	_category_counts[category] += 1
	if event_key != 0:
		_event_counts[event_key] = int(_event_counts.get(event_key, 0)) + 1
	_next_expiry_ms = mini(_next_expiry_ms, until)


## Cambia el tono de todas las voces del mundo (cámara lenta). Las que suenan cambian al instante y su
## hora de fin se recalcula.
func set_time_pitch(factor: float) -> void:
	factor = clampf(factor, 0.05, 1.0)
	if is_equal_approx(factor, time_pitch):
		return
	var now := _now()
	for i in _players.size():
		if _category[i] == SoundEventDefinition.Category.UI:
			continue
		var player := _players[i]
		var old_pitch := player.pitch_scale
		var new_pitch := _base_pitch[i] * factor
		player.pitch_scale = new_pitch
		if _busy_until_ms[i] > now:
			_busy_until_ms[i] = now + ceili((_busy_until_ms[i] - now) * old_pitch / new_pitch)
		# JUG-212: un fundido en curso se estira igual, sin saltar (mismo avance).
		if _fade_start_ms[i] >= 0 and old_pitch > 0.0:
			var done := clampf(float(now - _fade_start_ms[i]) / float(_fade_ms[i]), 0.0, 1.0)
			_fade_ms[i] = maxi(roundi(_fade_ms[i] * old_pitch / new_pitch), 1)
			_fade_start_ms[i] = now - roundi(done * _fade_ms[i])
			_busy_until_ms[i] = mini(_busy_until_ms[i], _fade_start_ms[i] + _fade_ms[i] + 1)
	time_pitch = factor
	_next_expiry_ms = 0


func player(index: int) -> AudioStreamPlayer3D:
	return _players[index]


func stop_all() -> void:
	for player in _players:
		player.stop()
	_busy_until_ms.fill(0)
	_owner.fill(null)
	_fade_start_ms.fill(-1)
	_fading = 0
	for spare in _spares:
		spare.stop()
	_spare_start_ms.fill(-1)
	_releasing = 0
	set_process(false)
	_next_expiry_ms = 0

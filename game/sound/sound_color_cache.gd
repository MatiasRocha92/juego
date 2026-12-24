class_name SoundColorCache
extends RefCounted

## JUG-212: «color» de la firma por tirador. Cada tirador suena con uno de COLOR_COUNT colores fijos
## (uno es el original): una copia de la grabación con un ecualizador suave ya aplicado (SoundDsp.equalize).
## Así dos soldados con el mismo fusil no solo cambian de tono y volumen: uno suena un poco más oscuro,
## otro más brillante, otro más «hueco». El color sale del id del soldado (cuenta fija, sin azar).
##
## Costo: nada por cuadro ni por voz (no hay filtros en vivo ni buses por voz). La primera vez que se
## pide una grabación con un color, se calcula la copia en otro hilo (WorkerThreadPool) y mientras tanto
## suena la original; desde que está lista se usa siempre la copia. Memoria: una copia por grabación,
## color y fuerza usados (unos 96 KB por segundo de sonido mono a 48 kHz).
## Sirve con WAV sin comprimir y también con WAV comprimidos (QOA, ADPCM: la importación por defecto) y
## Ogg: esos se decodifican en el mismo hilo con `SoundWavTools.decode`. El hilo solo recibe una copia
## propia del sonido (`duplicate`, nunca toca la grabación que usan los reproductores) y devuelve bytes;
## el AudioStreamWAV nuevo se arma en el hilo principal.

## Colores: graves (estante 200 Hz), medios (campana 1 kHz) y agudos (estante 5 kHz) en dB, con la
## perilla «Firma por tirador» en 1. El 0 es la grabación tal cual.
const COLOR_COUNT: int = 4
const COLORS: Array[Vector3] = [
	Vector3(0.0, 0.0, 0.0),
	## Más oscuro: menos agudos, un poco más de cuerpo.
	Vector3(1.0, 0.0, -3.0),
	## Más brillante: más agudos, menos graves.
	Vector3(-1.5, 0.0, 2.0),
	## Más hueco: medios hundidos.
	Vector3(0.0, -3.0, 0.5),
]
## Copias guardadas como mucho (con más, los colores nuevos suenan con la original).
const MAX_ENTRIES: int = 512
## Cálculos en otro hilo a la vez; los demás esperan su turno.
const MAX_JOBS: int = 2


## Un cálculo pendiente. El hilo solo escribe `bytes`; el hilo principal lo lee cuando terminó.
class Job:
	extends RefCounted
	var key: int = 0
	var source: AudioStream
	var eq := Vector3.ZERO
	var rate: int = 48000
	var stereo: bool = false
	var bytes := PackedByteArray()
	var task_id: int = -1
	var usec: int = 0


## Calcular en el hilo principal al pedir (pruebas y herramientas: resultado inmediato).
var synchronous: bool = false
## Medidas: copias hechas, pedidos que sonaron con la original por estar calculándose, µs en el hilo
## principal (armar pedidos y recoger resultados) y µs que tardó el último cálculo.
var built: int = 0
var pending_hits: int = 0
var main_usec: int = 0
var last_build_usec: int = 0
## clave → AudioStreamWAV listo (o null si no se puede colorear).
var _ready: Dictionary = {}
## clave → Job en espera o en cálculo.
var _pending: Dictionary = {}
var _queue: Array[Job] = []
var _running: Array[Job] = []


## Color (0 a COLOR_COUNT − 1) de un tirador (`SoundVariantPicker.shooter_key`); 0 sin tirador.
static func color_of(shooter_key: int) -> int:
	if shooter_key == 0:
		return 0
	var unit := SoundVariantPicker.signature_unit(shooter_key, 4) * 0.5 + 0.5
	return clampi(floori(unit * COLOR_COUNT), 0, COLOR_COUNT - 1)


## Ecualizador (graves, medios, agudos en dB) del color `color` con la perilla `amount` (se redondea a
## pasos de 0,5 para no guardar una copia por cada valor).
static func eq_of(color: int, amount: float) -> Vector3:
	if color <= 0 or color >= COLOR_COUNT or amount <= 0.0:
		return Vector3.ZERO
	return COLORS[color] * strength_step(amount)


static func strength_step(amount: float) -> float:
	return clampf(snappedf(amount, 0.5), 0.5, 2.0)


## Si `stream` se puede colorear (WAV de cualquier formato u Ogg, con largo).
static func can_color(stream: AudioStream) -> bool:
	if stream == null or stream.get_length() <= 0.0:
		return false
	return stream is AudioStreamWAV or stream is AudioStreamOggVorbis


## La grabación `stream` con el color `color` y la fuerza `amount`. Si la copia todavía no existe, la
## pide y devuelve la original.
func colored(stream: AudioStream, color: int, amount: float) -> AudioStream:
	if color <= 0 or amount <= 0.0 or stream == null:
		return stream
	var key := _key(stream, color, amount)
	var done: Variant = _ready.get(key, false)
	if done is AudioStream:
		return done
	if done == null:
		# No se puede colorear (formato) o la caché está llena.
		return stream
	if _pending.has(key):
		pending_hits += 1
		return stream
	var t0 := Time.get_ticks_usec()
	if not can_color(stream) or _ready.size() + _pending.size() >= MAX_ENTRIES:
		_ready[key] = null
		main_usec += Time.get_ticks_usec() - t0
		return stream
	var job := Job.new()
	job.key = key
	# Copia propia (los datos empaquetados se comparten hasta que alguien escribe): el hilo nunca lee la
	# grabación que están usando los reproductores.
	job.source = stream.duplicate() as AudioStream
	job.eq = eq_of(color, amount)
	if synchronous:
		_compute(job)
		_finish(job)
		main_usec += Time.get_ticks_usec() - t0
		return _ready.get(key, stream)
	_pending[key] = job
	_queue.append(job)
	_start_jobs()
	main_usec += Time.get_ticks_usec() - t0
	pending_hits += 1
	return stream


## Recoge los cálculos terminados y arranca los que esperan. Barato si no hay nada pendiente.
func poll() -> void:
	if _running.is_empty() and _queue.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	for i in range(_running.size() - 1, -1, -1):
		var job := _running[i]
		if WorkerThreadPool.is_task_completed(job.task_id):
			WorkerThreadPool.wait_for_task_completion(job.task_id)
			_running.remove_at(i)
			_pending.erase(job.key)
			_finish(job)
	_start_jobs()
	main_usec += Time.get_ticks_usec() - t0


## Espera a que terminen todos los cálculos (al salir o en pruebas).
func flush() -> void:
	while not _running.is_empty() or not _queue.is_empty():
		# Cada tarea se espera una sola vez (esperar dos veces la misma es un error de Godot).
		for job in _running:
			WorkerThreadPool.wait_for_task_completion(job.task_id)
			_pending.erase(job.key)
			_finish(job)
		_running.clear()
		_start_jobs()


func pending_count() -> int:
	return _pending.size()


func ready_count() -> int:
	var count := 0
	for value: Variant in _ready.values():
		if value != null:
			count += 1
	return count


## Olvida las copias (al recargar la biblioteca). Espera los cálculos en curso.
func clear() -> void:
	flush()
	_ready.clear()


func _start_jobs() -> void:
	while _running.size() < MAX_JOBS and not _queue.is_empty():
		var job: Job = _queue.pop_front()
		job.task_id = WorkerThreadPool.add_task(_compute.bind(job), false, "SoundColorCache")
		_running.append(job)


## En el hilo de trabajo: decodifica (si viene comprimido), ecualiza y devuelve bytes de 16 bits. Solo
## toca `job` y su copia del sonido.
static func _compute(job: Job) -> void:
	var t0 := Time.get_ticks_usec()
	var clip := SoundWavTools.to_clip(job.source) if job.source != null else null
	if clip == null or clip.is_empty():
		return
	var out := SoundDsp.equalize(clip, job.eq.x, job.eq.y, job.eq.z, 0.0, 0.0)
	job.bytes = SoundWavTools.pcm_bytes(out, 16)
	job.source = null
	job.rate = out.rate
	job.stereo = out.is_stereo()
	job.usec = Time.get_ticks_usec() - t0


## En el hilo principal: arma el AudioStreamWAV con los bytes del cálculo.
func _finish(job: Job) -> void:
	if job.bytes.is_empty():
		_ready[job.key] = null
		return
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = job.rate
	wav.stereo = job.stereo
	wav.data = job.bytes
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_ready[job.key] = wav
	built += 1
	last_build_usec = job.usec


static func _key(stream: AudioStream, color: int, amount: float) -> int:
	return (stream.get_instance_id() << 6) ^ (color << 3) ^ roundi(strength_step(amount) * 2.0)

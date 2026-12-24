class_name SoundFileAnalysis
extends RefCounted

## JUG-207: revisa los archivos de la biblioteca en otro hilo, de a uno, para la Biblioteca y el Editor:
## pico y muestras saturadas, volumen (SoundVariantMaker.loudness_db, el mismo con que se igualan las
## variantes) y avisos de calidad (SoundQuality.analyze, si ya está en el juego). Lo recuerda mientras el
## laboratorio esté abierto (memoria compartida por todas las páginas), y vuelve a medir un archivo si
## cambió su fecha o su tamaño.
## JUG-213: lo medido también queda guardado por ficha en `_versiones/revision.json` (lo escribe
## SoundLibraryWriter; SoundLibrary no lo lee): al volver a abrir el laboratorio solo se mide lo que cambió
## (ruta + fecha de modificación + tamaño). Y `header_duration` lee cuánto dura un WAV, Ogg o MP3 de su
## cabecera, sin decodificarlo.

## Llegó al menos un resultado nuevo.
signal updated

## Cuánto puede apartarse un archivo de la mediana de su capa antes de avisar (dB).
const LOUDNESS_WARN_DB: float = 3.0

## Ruta → {stamp, peak, clipped, loudness_db, warnings, quality, duration}.
static var _cache: Dictionary = {}

## JUG-213: carpetas de ficha cuyo `revision.json` ya se leyó, las que tienen algo nuevo para guardar y si
## una carpeta es de una ficha (tiene su `.tres`).
static var _disk_loaded: Dictionary = {}
static var _dirty_folders: Dictionary = {}
static var _is_definition_folder: Dictionary = {}
static var _writer: SoundLibraryWriter = null
## Duración leída de la cabecera: ruta → [stamp, segundos].
static var _durations: Dictionary = {}

## false: todo en el mismo hilo (pruebas).
var threaded: bool = true
var _queue := PackedStringArray()
var _task: int = -1
var _task_path: String = ""
var _task_result: Variant


## Pide revisar estos archivos (los que ya están al día no se repiten).
func request(paths: PackedStringArray) -> void:
	for path in paths:
		if not result(path).is_empty() or _queue.has(path) or path == _task_path:
			continue
		_queue.append(path)
	_start_next()


## Llamar en cada cuadro: guarda lo que terminó y empieza el siguiente. Devuelve si llegó algo.
func poll() -> bool:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return false
	_finish_task()
	return true


## Termina la tarea en curso (espera si hace falta; después de esperar su id ya no vale).
func _finish_task() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_store(_task_path, _task_result)
	_task_path = ""
	_task_result = null
	_start_next()
	if not is_busy():
		flush()
	updated.emit()


## Espera a que termine todo lo pedido (pruebas y capturas).
func wait() -> void:
	while _task >= 0 or not _queue.is_empty():
		if _task >= 0:
			_finish_task()
		elif not _queue.is_empty():
			_start_next()
	flush()


func pending_count() -> int:
	return _queue.size() + (1 if _task >= 0 else 0)


func is_busy() -> bool:
	return pending_count() > 0


## Lo medido para `path` ({} si todavía no se midió o el archivo cambió desde entonces).
func result(path: String) -> Dictionary:
	var now := stamp(path)
	var known: Variant = _cache.get(path)
	if known == null or str((known as Dictionary).get("stamp", "")) != now:
		# JUG-213: lo revisado en otra sesión, si el archivo no cambió.
		if not _load_disk(path):
			return {}
		known = _cache.get(path)
		if known == null or str((known as Dictionary).get("stamp", "")) != now:
			return {}
	return known


## Olvida lo medido en memoria (después de cambiar archivos con el mismo nombre; normalmente no hace falta).
## `disk` también deja de usar lo guardado en `revision.json` hasta volver a medir (pruebas).
static func forget(path: String = "", disk: bool = false) -> void:
	if path.is_empty():
		_cache.clear()
		_durations.clear()
		if disk:
			_disk_loaded.clear()
			_is_definition_folder.clear()
	else:
		_cache.erase(path)
		_durations.erase(path)


## JUG-213: carpeta de la ficha de un archivo de capa (`<ficha>/<capa>/archivo`), o «» si no es de una ficha.
static func definition_folder(path: String) -> String:
	var folder := path.get_base_dir().get_base_dir()
	if folder.is_empty() or folder.get_file().begins_with("_") or path.get_base_dir().get_file().begins_with("_"):
		return ""
	if not _is_definition_folder.has(folder):
		var found := false
		if DirAccess.dir_exists_absolute(folder):
			for file in DirAccess.get_files_at(folder):
				if file.trim_suffix(".remap").get_extension() == "tres":
					found = true
					break
		_is_definition_folder[folder] = found
	return folder if bool(_is_definition_folder[folder]) else ""


## Lee (una vez por carpeta) lo revisado que quedó guardado en la ficha de `path`. Devuelve si leyó algo nuevo.
static func _load_disk(path: String) -> bool:
	return _load_folder(definition_folder(path))


static func _load_folder(folder: String) -> bool:
	if folder.is_empty() or _disk_loaded.has(folder):
		return false
	_disk_loaded[folder] = true
	var saved := SoundLibraryWriter.read_review_cache(folder)
	if saved.is_empty():
		return false
	# Lo medido sin los avisos de calidad se vuelve a medir si ahora están.
	var quality_now := SoundDspBridge.resolve(&"analyze") != null
	for relative: String in saved:
		var entry: Variant = saved[relative]
		if not entry is Dictionary:
			continue
		var one := entry as Dictionary
		if quality_now and not bool(one.get("quality", false)):
			continue
		var full := folder.path_join(relative)
		var known: Variant = _cache.get(full)
		# Nunca pisa algo medido en esta sesión con lo guardado viejo: solo si lo guardado sigue al día.
		if known == null or (str((known as Dictionary).get("stamp", "")) != str(one.get("stamp", "")) and str(one.get("stamp", "")) == stamp(full)):
			_cache[full] = one
	return true


## JUG-213: guarda en cada ficha lo que se midió nuevo (lo llaman al terminar la cola y `wait`).
static func flush() -> void:
	if _dirty_folders.is_empty():
		return
	if _writer == null:
		_writer = SoundLibraryWriter.new()
	for folder: String in _dirty_folders.keys():
		# Antes, lo que ya estaba guardado (otras sesiones), para no perderlo.
		_load_folder(folder)
		var entries := {}
		var prefix := folder + "/"
		for path: String in _cache:
			if path.begins_with(prefix):
				entries[path.trim_prefix(prefix)] = _cache[path]
		_writer.write_review_cache(folder, entries)
	_dirty_folders.clear()


## JUG-213: cuántos segundos dura un archivo de sonido según su cabecera (WAV: bloque «data»; Ogg: la
## posición de la última página; MP3: cabecera Xing/Info/VBRI o, sin ella, por la tasa de bits). -1 si no
## se puede saber. Lee solo el principio (y el final en Ogg); lo recuerda por fecha y tamaño.
static func header_duration(path: String) -> float:
	var now := stamp(path)
	if now.is_empty():
		return -1.0
	var known: Variant = _durations.get(path)
	if known != null and str((known as Array)[0]) == now:
		return float((known as Array)[1])
	var seconds := -1.0
	var file := FileAccess.open(path, FileAccess.READ)
	if file != null:
		match path.get_extension().to_lower():
			"wav":
				seconds = _wav_duration(file)
			"ogg":
				seconds = _ogg_duration(file)
			"mp3":
				seconds = _mp3_duration(file)
		file.close()
	_durations[path] = [now, seconds]
	return seconds


## «0,84 s», «12,3 s» o «1:05 min».
static func duration_text(seconds: float) -> String:
	if seconds < 0.0:
		return "?"
	if seconds >= 60.0:
		return "%d:%02d min" % [int(seconds) / 60, int(seconds) % 60]
	return ("%.2f s" % seconds if seconds < 10.0 else "%.1f s" % seconds).replace(".", ",")


static func _wav_duration(file: FileAccess) -> float:
	var length := file.get_length()
	if length < 12:
		return -1.0
	var head := file.get_buffer(12)
	if head.slice(0, 4).get_string_from_ascii() != "RIFF" or head.slice(8, 12).get_string_from_ascii() != "WAVE":
		return -1.0
	var byte_rate := 0
	var data_size := -1
	var pos := 12
	while pos + 8 <= length and (byte_rate == 0 or data_size < 0):
		file.seek(pos)
		var id := file.get_buffer(4).get_string_from_ascii()
		var size := file.get_32()
		if id == "fmt " and size >= 16:
			file.get_16()
			var channels := file.get_16()
			var rate := file.get_32()
			byte_rate = file.get_32()
			var block_align := file.get_16()
			if byte_rate == 0:
				byte_rate = rate * maxi(block_align, channels)
		elif id == "data":
			# Tamaño sin escribir (grabación cortada): hasta el final del archivo.
			data_size = size if size > 0 and pos + 8 + size <= length else length - pos - 8
		pos += 8 + size + (size & 1)
	if byte_rate <= 0 or data_size < 0:
		return -1.0
	return float(data_size) / float(byte_rate)


static func _ogg_duration(file: FileAccess) -> float:
	var length := file.get_length()
	if length < 64:
		return -1.0
	var head := file.get_buffer(mini(length, 512))
	if head.slice(0, 4).get_string_from_ascii() != "OggS":
		return -1.0
	var data := 27 + int(head[26])
	var rate := 0
	if head.size() >= data + 16 and head[data] == 1 and head.slice(data + 1, data + 7).get_string_from_ascii() == "vorbis":
		rate = head.decode_u32(data + 12)
	elif head.size() >= data + 16 and head.slice(data, data + 8).get_string_from_ascii() == "OpusHead":
		rate = 48000
	if rate <= 0:
		return -1.0
	var tail_size := mini(length, 65536)
	file.seek(length - tail_size)
	var tail := file.get_buffer(tail_size)
	for i in range(tail.size() - 14, -1, -1):
		if tail[i] == 0x4F and tail[i + 1] == 0x67 and tail[i + 2] == 0x67 and tail[i + 3] == 0x53:
			var granule := tail.decode_s64(i + 6)
			return float(granule) / float(rate) if granule > 0 else -1.0
	return -1.0


const _MP3_BITRATES: Dictionary = {
	"1-1": [0, 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448],
	"1-2": [0, 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384],
	"1-3": [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320],
	"2-1": [0, 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256],
	"2-2": [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
	"2-3": [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160],
}
const _MP3_RATES: Dictionary = {3: [44100, 48000, 32000], 2: [22050, 24000, 16000], 0: [11025, 12000, 8000]}


static func _mp3_duration(file: FileAccess) -> float:
	var length := file.get_length()
	var head := file.get_buffer(mini(length, 10))
	var start := 0
	if head.size() == 10 and head.slice(0, 3).get_string_from_ascii() == "ID3":
		start = 10 + ((head[6] & 0x7F) << 21 | (head[7] & 0x7F) << 14 | (head[8] & 0x7F) << 7 | (head[9] & 0x7F))
		if head[5] & 0x10:
			start += 10
	file.seek(start)
	var bytes := file.get_buffer(mini(length - start, 16384))
	for i in maxi(bytes.size() - 4, 0):
		if bytes[i] != 0xFF or (bytes[i + 1] & 0xE0) != 0xE0:
			continue
		var version := (bytes[i + 1] >> 3) & 3
		var layer_bits := (bytes[i + 1] >> 1) & 3
		var bitrate_index := bytes[i + 2] >> 4
		var rate_index := (bytes[i + 2] >> 2) & 3
		if version == 1 or layer_bits == 0 or bitrate_index == 0 or bitrate_index == 15 or rate_index == 3:
			continue
		var layer := 4 - layer_bits
		var rate: int = _MP3_RATES[version][rate_index]
		var bitrate: int = _MP3_BITRATES["%d-%d" % [1 if version == 3 else 2, layer]][bitrate_index] * 1000
		var samples := 384 if layer == 1 else (1152 if layer == 2 or version == 3 else 576)
		var mono := (bytes[i + 3] >> 6) == 3
		var side := (17 if mono else 32) if version == 3 else (9 if mono else 17)
		var xing := i + 4 + side
		if bytes.size() >= xing + 12:
			var tag := bytes.slice(xing, xing + 4).get_string_from_ascii()
			var flags := _u32_be(bytes, xing + 4)
			if (tag == "Xing" or tag == "Info") and (flags & 1):
				var total := float(_u32_be(bytes, xing + 8)) * samples
				# Etiqueta LAME (si está): el silencio que el codificador agregó al principio y al final.
				var lame := xing + 12 + (4 if flags & 2 else 0) + (100 if flags & 4 else 0) + (4 if flags & 8 else 0)
				if bytes.size() >= lame + 24 and bytes[lame] >= 0x41 and bytes[lame] <= 0x5A:
					var delay := (bytes[lame + 21] << 4) | (bytes[lame + 22] >> 4)
					var padding := ((bytes[lame + 22] & 0x0F) << 8) | bytes[lame + 23]
					if delay + padding < total:
						total -= delay + padding
				return total / rate
		if bytes.size() >= i + 36 + 18 and bytes.slice(i + 36, i + 40).get_string_from_ascii() == "VBRI":
			return float(_u32_be(bytes, i + 36 + 14)) * samples / rate
		var audio := length - start - i
		file.seek(maxi(length - 128, 0))
		if length >= 128 and file.get_buffer(3).get_string_from_ascii() == "TAG":
			audio -= 128
		return float(audio) * 8.0 / float(bitrate) if bitrate > 0 else -1.0
	return -1.0


static func _u32_be(bytes: PackedByteArray, at: int) -> int:
	return bytes[at] << 24 | bytes[at + 1] << 16 | bytes[at + 2] << 8 | bytes[at + 3]


## Mediana del volumen de esos archivos (sin contar `except`), o NAN si no hay ninguno medido.
func layer_median(paths: PackedStringArray, except: String = "") -> float:
	var values: Array[float] = []
	for path in paths:
		if path == except:
			continue
		var known := result(path)
		if not known.is_empty() and float(known["loudness_db"]) > SoundVariantMaker.SILENCE_DB + 1.0:
			values.append(float(known["loudness_db"]))
	return median(values)


static func median(values: Array[float]) -> float:
	if values.is_empty():
		return NAN
	var sorted := values.duplicate()
	sorted.sort()
	var middle := sorted.size() / 2
	return sorted[middle] if sorted.size() % 2 == 1 else (sorted[middle - 1] + sorted[middle]) * 0.5


## Mide un sonido ya leído (se puede llamar desde otro hilo). `quality_script`: SoundQuality, o null.
## `layer`: la capa del archivo (en la cola, el silencio del principio es normal y baja a dato).
static func analyze_clip(clip: SoundClip, quality_script: Script, layer: int = 0) -> Dictionary:
	if clip == null or clip.is_empty():
		return {}
	var warnings: Array[Dictionary] = []
	if quality_script != null:
		warnings = for_layer(SoundDspBridge.quality(quality_script, clip), layer)
	return {"peak": clip.peak(), "clipped": clip.clipped_count(), "loudness_db": SoundVariantMaker.loudness_db(clip),
		"warnings": warnings, "quality": quality_script != null, "duration": clip.duration()}


## Avisos ajustados a la capa: las colas (D441) empiezan en el instante del disparo, así que su silencio
## del principio (`leading_silence`) es a propósito: pasa a dato (no cuenta como aviso ni para los filtros).
static func for_layer(warnings: Array[Dictionary], layer: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for warning in warnings:
		var one := warning.duplicate()
		if layer == SoundEventDefinition.LAYER_TAIL and StringName(str(one.get("code", ""))) == &"leading_silence":
			one["severity"] = 0
			one["text"] = "%s (normal en una cola: empieza junto con el disparo)" % str(one.get("text", ""))
		out.append(one)
	return out


## El peor aviso (0 info, 1 aviso, 2 problema; -1 si no hay).
static func worst_severity(warnings: Array) -> int:
	var worst := -1
	for one: Variant in warnings:
		worst = maxi(worst, int((one as Dictionary).get("severity", 0)))
	return worst


## Avisos que merecen atención (aviso o problema, sin los informativos).
static func serious_count(warnings: Array) -> int:
	var count := 0
	for one: Variant in warnings:
		if int((one as Dictionary).get("severity", 0)) >= 1:
			count += 1
	return count


## «+4,2 dB» o «−1,0 dB».
static func db_text(value: float) -> String:
	return ("%+.1f dB" % value).replace(".", ",").replace("-", "−")


## Fecha y tamaño del archivo: si cambian, se vuelve a medir.
static func stamp(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	var length := file.get_length() if file != null else 0
	if file != null:
		file.close()
	return "%d:%d" % [FileAccess.get_modified_time(path), length]


func _start_next() -> void:
	if _task >= 0 or _queue.is_empty():
		return
	var path := _queue[0]
	_queue.remove_at(0)
	var quality_script := SoundDspBridge.resolve(&"analyze")
	if not threaded:
		_store(path, _measure(path, quality_script))
		updated.emit()
		_start_next()
		if not is_busy():
			flush()
		return
	_task_path = path
	_task_result = null
	_task = WorkerThreadPool.add_task(func() -> void: _task_result = _measure(path, quality_script), false, "Revisar sonido")


static func _measure(path: String, quality_script: Script) -> Dictionary:
	var clip := SoundWavTools.read_clip(path)
	return analyze_clip(clip, quality_script, SoundLabTuning.layer_of_path(path))


static func _store(path: String, measured: Variant) -> void:
	var entry: Dictionary = (measured as Dictionary).duplicate() if measured is Dictionary and not (measured as Dictionary).is_empty() \
		else {"peak": 0.0, "clipped": 0, "loudness_db": SoundVariantMaker.SILENCE_DB, "warnings": [], "quality": false, "duration": 0.0, "unreadable": true}
	entry["stamp"] = stamp(path)
	_cache[path] = entry
	var folder := definition_folder(path)
	if not folder.is_empty():
		_dirty_folders[folder] = true

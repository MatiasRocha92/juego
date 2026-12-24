class_name SoundEditorSession
extends RefCounted

## JUG-204: el editor de audio del laboratorio de sonido, sin interfaz. Tiene el sonido abierto
## (SoundClip), la selección, el cursor, el historial de «Deshacer»/«Rehacer», el portapapeles (el mismo
## para todos los archivos), las marcas de «Cortar ráfaga en disparos» y el guardado:
## - «Guardar»: la versión editada reemplaza al archivo de la ficha (el anterior va a `_quitados/`);
## - «Guardar como variante nueva» y «Guardar los trozos como variantes»: archivos nuevos en una capa;
## - «Exportar»: WAV de 16, 24 o 32 bits en cualquier carpeta (con respaldo si ya existía).
## Los archivos los escribe SoundLibraryWriter (a través de SoundLabTuning, que vuelve a cargar la capa).
## Lo que tarda (abrir, efectos y guardar archivos largos) corre en WorkerThreadPool: el trabajo solo
## lee el sonido de ahora (que nunca cambia: cada operación hace uno nuevo) y devuelve el resultado; la
## interfaz lo aplica en el hilo principal con `poll()`.
## JUG-207: `apply_process` aplica cualquier función (ecualizar, velocidad o tono sin cambiar lo otro,
## igualar volumen) a la selección con su paso de «Deshacer»; `preview_effect` y `preview_process` hacen
## lo mismo sobre una copia para «Escuchar antes», sin tocar el historial.

## Algo cambió (sonido, selección, cursor, marcas o historial): la interfaz se redibuja.
signal changed
## Terminó un trabajo: qué pasó, en palabras, y si salió bien.
signal finished(text: String, ok: bool)
## Se guardaron grabaciones en una ficha (la lista de sonidos y la página Ajustar se ponen al día).
signal library_saved

const MAX_HISTORY: int = 40
## Tope de memoria del historial (muestras guardadas entre todos los pasos: unos 160 MB).
const HISTORY_BUDGET: int = 40_000_000
## Desde cuántas muestras una operación va a otro hilo (unos 3 s en estéreo).
const THREAD_MIN_SAMPLES: int = 300_000
## Trozos de una ráfaga: fundido de entrada y de salida (s) y margen al quitar el silencio inicial.
const PIECE_FADE_IN_S: float = 0.0005
const PIECE_FADE_OUT_S: float = 0.01
## `_edit`: la selección después es el tramo procesado (largo nuevo incluido).
const KEEP_PROCESSED: Vector2i = Vector2i(-1, -1)

## Portapapeles compartido por todos los archivos que se abran.
static var clipboard: SoundClip

var clip: SoundClip
## JUG-205: el sonido como se abrió (o como se guardó por última vez): «Comparar A/B» lo hace oír.
var original: SoundClip
var peaks: SoundPeaks
## Sube con cada cambio del sonido (la vista rehace su dibujo).
var version: int = 0
## Archivo abierto («» si nada) y su nombre para mostrar.
var path: String = ""
## Ficha y capa del archivo, si es una grabación de una ficha (si no, null y 0).
var definition: SoundEventDefinition
var layer: int = 0
var sel_from: int = 0
var sel_to: int = 0
var cursor: int = 0
## Marcas de los golpes (cuadros, en orden).
var hits: PackedInt32Array = PackedInt32Array()
## false: todo en el mismo hilo (algunas pruebas).
var threaded: bool = true
## Qué se está haciendo en otro hilo («» si nada).
var busy: String = ""

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _state_id: int = 0
var _saved_id: int = 0
var _next_id: int = 0
var _job_id: int = -1
var _job_result: Variant
var _job_done: Callable = Callable()


func has_clip() -> bool:
	return clip != null


# --- Abrir --------------------------------------------------------------------------------------------

## Abre un archivo del disco (WAV, Ogg o MP3). `file_definition`/`file_layer`: si es una grabación de una
## ficha. Avisa con `finished`.
func open_path(file_path: String, file_definition: SoundEventDefinition = null, file_layer: int = 0) -> void:
	if is_busy():
		return
	var size := FileAccess.get_file_as_bytes(file_path).size() if FileAccess.file_exists(file_path) else 0
	_run("Abriendo %s" % file_path.get_file(), size / 2, func() -> Variant:
		var opened := SoundWavTools.read_clip(file_path)
		return [opened, SoundPeaks.build(opened)] if opened != null and not opened.is_empty() else null,
		func(result: Variant) -> void:
			if result == null:
				finished.emit("No se pudo abrir %s: no es un sonido que Godot sepa leer (WAV, Ogg o MP3)." % file_path.get_file(), false)
				return
			_set_loaded(result[0], result[1], file_path, file_definition, file_layer)
			finished.emit("Abierto: %s." % file_path.get_file(), true))


## Pone un sonido ya leído (sin hilo; las pruebas y el laboratorio).
func load_clip(source: SoundClip, file_path: String = "", file_definition: SoundEventDefinition = null, file_layer: int = 0) -> void:
	_set_loaded(source, SoundPeaks.build(source), file_path, file_definition, file_layer)


func _set_loaded(source: SoundClip, source_peaks: SoundPeaks, file_path: String, file_definition: SoundEventDefinition, file_layer: int) -> void:
	clip = source
	original = source
	peaks = source_peaks
	path = file_path
	definition = file_definition
	layer = file_layer
	sel_from = 0
	sel_to = 0
	cursor = 0
	hits = PackedInt32Array()
	_undo.clear()
	_redo.clear()
	_next_id += 1
	_state_id = _next_id
	_saved_id = _state_id
	version += 1
	changed.emit()


## Si el archivo es una grabación de una ficha (se puede «Guardar» sobre él).
func belongs_to_definition() -> bool:
	return definition != null and not path.is_empty() and path.begins_with(definition.folder + "/")


func is_dirty() -> bool:
	return clip != null and _state_id != _saved_id


# --- Selección y cursor -------------------------------------------------------------------------------

func has_selection() -> bool:
	return sel_to > sel_from


func selection() -> Vector2i:
	return Vector2i(sel_from, sel_to)


func set_selection(from: int, to: int) -> void:
	if clip == null:
		return
	var n := clip.frame_count()
	sel_from = clampi(mini(from, to), 0, n)
	sel_to = clampi(maxi(from, to), 0, n)
	cursor = sel_from
	changed.emit()


func clear_selection() -> void:
	sel_from = 0
	sel_to = 0
	changed.emit()


func select_all() -> void:
	if clip != null:
		set_selection(0, clip.frame_count())


func set_cursor(frame: int) -> void:
	if clip == null:
		return
	cursor = clampi(frame, 0, clip.frame_count())
	sel_from = 0
	sel_to = 0
	changed.emit()


# --- Cortar, copiar, pegar ----------------------------------------------------------------------------

func copy() -> bool:
	if not has_selection():
		return false
	clipboard = clip.slice(sel_from, sel_to)
	finished.emit("Copiado: %s." % seconds_text(clipboard.duration()), true)
	return true


func cut() -> bool:
	if not has_selection() or is_busy():
		return false
	clipboard = clip.slice(sel_from, sel_to)
	var a := sel_from
	var b := sel_to
	_edit("Cortar", func(source: SoundClip) -> SoundClip: return source.removed(a, b), Vector2i(a, a), a, a, b, 0)
	return true


func delete_selection() -> bool:
	if not has_selection() or is_busy():
		return false
	var a := sel_from
	var b := sel_to
	_edit("Borrar", func(source: SoundClip) -> SoundClip: return source.removed(a, b), Vector2i(a, a), a, a, b, 0)
	return true


## Pega el portapapeles: reemplaza la selección o entra en el cursor. Si el portapapeles viene de otro
## archivo con otros canales o frecuencia, se adapta.
func paste() -> bool:
	if clipboard == null or clip == null or is_busy():
		return false
	var a := sel_from if has_selection() else cursor
	var b := sel_to if has_selection() else cursor
	var piece := clipboard.conformed(clip.channel_count(), clip.rate)
	var length := piece.frame_count()
	_edit("Pegar", func(source: SoundClip) -> SoundClip: return source.replaced(a, b, piece), Vector2i(a, a + length), a, a, b, length)
	return true


## Deja solo la selección («Recortar a la selección»).
func trim_to_selection() -> bool:
	if not has_selection() or is_busy():
		return false
	var a := sel_from
	var b := sel_to
	var kept := PackedInt32Array()
	for hit in hits:
		if hit >= a and hit < b:
			kept.append(hit - a)
	_edit("Recortar a la selección", func(source: SoundClip) -> SoundClip: return source.slice(a, b), Vector2i.ZERO, 0, -1, -1, 0, kept)
	return true


# --- Efectos ------------------------------------------------------------------------------------------

## Aplica un efecto de SoundClip.EFFECTS a la selección (o a todo). `value`: dB, segundos o factor.
func apply_effect(effect: String, value: float = 0.0) -> bool:
	if clip == null or is_busy() or not SoundClip.EFFECTS.has(effect):
		return false
	var a := sel_from
	var b := sel_to
	var selected := has_selection()
	var name: String = SoundClip.EFFECTS[effect][0]
	var keep := Vector2i(a, b) if selected else Vector2i.ZERO
	match effect:
		"insert_silence":
			var at := a if selected else cursor
			var until := b if selected else cursor
			var length := roundi(maxf(value, 0.0) * clip.rate)
			if length <= 0:
				return false
			_edit(name, func(source: SoundClip) -> SoundClip: return source.apply_effect(effect, at, until, value),
				Vector2i(at, at + length), at, at, until, length)
		"speed":
			var from := a if selected else 0
			var to := b if selected else clip.frame_count()
			var length := maxi(floori(float(to - from) / clampf(value, SoundClip.MIN_SPEED, SoundClip.MAX_SPEED)), 1)
			_edit(name, func(source: SoundClip) -> SoundClip: return source.with_speed(value, from, to),
				Vector2i(from, from + length) if selected else Vector2i.ZERO, from, from, to, length)
		"trim":
			_edit(name, func(source: SoundClip) -> SoundClip: return source.trimmed_silence(), Vector2i.ZERO, 0, -1, -1, 0, PackedInt32Array())
		_:
			_edit(name, func(source: SoundClip) -> SoundClip: return source.apply_effect(effect, a, b, value), keep, cursor, -1, -1, 0)
	return true


## JUG-207: el tramo al que se aplica un efecto: la selección o, sin selección, todo el archivo.
func edit_range() -> Vector2i:
	if clip == null:
		return Vector2i.ZERO
	return Vector2i(sel_from, sel_to) if has_selection() else Vector2i(0, clip.frame_count())


## JUG-207: aplica `process(trozo) -> trozo` a la selección (o a todo; `whole`: siempre a todo) y lo anota
## en el historial. `keeps_length`: el trozo sale del mismo largo (las marcas no se tocan). `force_thread`:
## siempre en otro hilo (lo lento, como cambiar velocidad o tono). Si `process` devuelve null o vacío, no
## cambia nada y avisa. Devuelve si empezó.
func apply_process(label: String, process: Callable, keeps_length: bool, force_thread: bool = false, whole: bool = false) -> bool:
	if clip == null or is_busy():
		return false
	var selected := has_selection() and not whole
	var a := sel_from if selected else 0
	var b := sel_to if selected else clip.frame_count()
	var make := func(source: SoundClip) -> SoundClip:
		var piece: SoundClip = process.call(source.slice(a, b))
		if piece == null or piece.is_empty():
			return null
		piece = piece.conformed(source.channel_count(), source.rate)
		return source.replaced(a, b, piece) if selected else piece
	var keep_selection := Vector2i(sel_from, sel_to) if has_selection() else Vector2i.ZERO
	var kept: Variant = hits.duplicate() if keeps_length else (null if selected else PackedInt32Array())
	_edit(label, make, KEEP_PROCESSED if selected else keep_selection, a, a, b, -1, kept, force_thread)
	return true


## JUG-207: «Escuchar antes» de un efecto de SoundClip.EFFECTS: cómo queda la selección (o todo) con él,
## sin tocar el historial. Llama `done(sonido)` (en el hilo principal; null si no se pudo). Devuelve si empezó.
func preview_effect(effect: String, value: float, done: Callable) -> bool:
	if clip == null or is_busy() or not SoundClip.EFFECTS.has(effect) or effect == "insert_silence":
		return false
	var selected := has_selection() and effect != "trim" and effect != "mono"
	var a := sel_from
	var b := sel_to
	var source := clip
	_run("Preparando para escuchar", source.sample_count() if not selected else (b - a) * source.channel_count(), func() -> Variant:
		if not selected:
			return source.apply_effect(effect, 0, 0, value)
		var piece := source.slice(a, b)
		return piece.apply_effect(effect, 0, piece.frame_count(), value),
		func(result: Variant) -> void: done.call(result as SoundClip))
	return true


## JUG-207: «Escuchar antes» de `process(trozo) -> trozo` sobre una copia de la selección (o de todo): no
## toca el historial. `done(sonido)` en el hilo principal (null si no se pudo). Devuelve si empezó.
func preview_process(label: String, process: Callable, done: Callable, force_thread: bool = false) -> bool:
	if clip == null or is_busy():
		return false
	var span := edit_range()
	var piece := clip.slice(span.x, span.y)
	_run(label, piece.sample_count(), func() -> Variant:
		var made: Variant = process.call(piece)
		return made if made is SoundClip and not (made as SoundClip).is_empty() else null,
		func(result: Variant) -> void: done.call(result as SoundClip), force_thread)
	return true


# --- Deshacer -----------------------------------------------------------------------------------------

func can_undo() -> bool:
	return not _undo.is_empty() and not is_busy()


func can_redo() -> bool:
	return not _redo.is_empty() and not is_busy()


## Qué deshace `undo` («» si nada).
func undo_text() -> String:
	return str(_undo.back()["label"]) if not _undo.is_empty() else ""


func redo_text() -> String:
	return str(_redo.back()["label"]) if not _redo.is_empty() else ""


func undo() -> bool:
	if not can_undo():
		return false
	var state: Dictionary = _undo.pop_back()
	_redo.append(_snapshot(str(state["label"])))
	_restore(state)
	finished.emit("Deshecho: %s." % state["label"], true)
	return true


func redo() -> bool:
	if not can_redo():
		return false
	var state: Dictionary = _redo.pop_back()
	_undo.append(_snapshot(str(state["label"])))
	_restore(state)
	finished.emit("Rehecho: %s." % state["label"], true)
	return true


func undo_count() -> int:
	return _undo.size()


# --- Ráfaga en disparos -------------------------------------------------------------------------------

## Busca los golpes y pone una marca en cada uno (reemplaza las marcas de antes). Devuelve cuántos.
func detect_hits(threshold_db: float = SoundHitDetector.DEFAULT_THRESHOLD_DB, min_gap_s: float = SoundHitDetector.DEFAULT_MIN_GAP_S) -> int:
	if clip == null:
		return 0
	var source := clip
	if has_selection():
		source = clip.slice(sel_from, sel_to)
	var found := SoundHitDetector.detect(source, threshold_db, min_gap_s)
	if has_selection():
		for i in found.size():
			found[i] += sel_from
	hits = found
	changed.emit()
	return hits.size()


func add_hit(frame: int) -> int:
	if clip == null:
		return -1
	var at := clampi(frame, 0, clip.frame_count() - 1)
	if hits.has(at):
		return hits.find(at)
	hits.append(at)
	hits.sort()
	changed.emit()
	return hits.find(at)


## Mueve la marca `index` al cuadro `frame` (no pasa a sus vecinas). Devuelve su índice nuevo.
func move_hit(index: int, frame: int) -> int:
	if index < 0 or index >= hits.size():
		return -1
	var low := hits[index - 1] + 1 if index > 0 else 0
	var high := hits[index + 1] - 1 if index + 1 < hits.size() else clip.frame_count() - 1
	hits[index] = clampi(frame, low, maxi(high, low))
	changed.emit()
	return index


func remove_hit(index: int) -> void:
	if index < 0 or index >= hits.size():
		return
	hits.remove_at(index)
	changed.emit()


func clear_hits() -> void:
	hits = PackedInt32Array()
	changed.emit()


func segments(with_tail: bool) -> Array[Vector2i]:
	return SoundHitDetector.segments(clip, hits, with_tail)


## Cada trozo listo para guardar: con o sin la cola, sin el silencio del principio (opcional),
## normalizado a -1 dB (opcional) y con fundidos cortísimos (sin «clic»).
func piece_clips(with_tail: bool, trim_start: bool, normalize: bool) -> Array[SoundClip]:
	var out: Array[SoundClip] = []
	for span in segments(with_tail):
		out.append(_finish_piece(clip.slice(span.x, span.y), trim_start, normalize))
	return out


static func _finish_piece(source: SoundClip, trim_start: bool, normalize: bool) -> SoundClip:
	var piece := source
	if trim_start:
		var start := piece.sound_range().x
		var margin := roundi(SoundHitDetector.PRE_ROLL_S * piece.rate)
		if start - margin > 0:
			piece = piece.slice(start - margin, piece.frame_count())
	if normalize:
		piece = piece.normalized(SoundWavTools.NORMALIZE_PEAK_DB, 0, piece.frame_count())
	var n := piece.frame_count()
	piece = piece.faded(0, mini(roundi(PIECE_FADE_IN_S * piece.rate), n / 2), true)
	return piece.faded(n - mini(roundi(PIECE_FADE_OUT_S * piece.rate), n / 2), n, false)


# --- Guardar ------------------------------------------------------------------------------------------

## Origen anotado del archivo abierto si es de una ficha ({} si es un archivo suelto del disco).
func source_origin(writer: SoundLibraryWriter) -> Dictionary:
	if not belongs_to_definition():
		return {}
	return writer.read_origin(definition.folder, path)


## «Guardar»: la versión editada reemplaza al archivo de la ficha (el anterior va a `_quitados/`).
func save_to_definition(tuning: SoundLabTuning) -> void:
	if not belongs_to_definition() or is_busy():
		finished.emit("Este archivo no es de una ficha: usá «Guardar como variante nueva» o «Exportar».", false)
		return
	var source := clip
	var saved_id := _state_id
	_run("Guardando", source.sample_count(), func() -> Variant: return SoundWavTools.clip_to_wav(source),
		func(wav: Variant) -> void:
			var old := path
			var result := tuning.save_edit(definition, layer, old, wav as AudioStreamWAV)
			if result.is_empty():
				finished.emit(tuning.writer.last_error, false)
				return
			path = result
			_saved_id = saved_id
			original = source
			changed.emit()
			library_saved.emit()
			finished.emit("Guardado como %s (el anterior, %s, quedó en _quitados). Disparalo para oírlo." % [result.get_file(), old.get_file()], true))


## «Guardar en…» (JUG-205; antes «Guardar como variante nueva»): todo el sonido en la capa `target_layer`
## de `target` (cualquier ficha). Sin `replace_path` es una variante nueva; con él, reemplaza ese archivo
## (que va a `_quitados/`). El archivo abierto no cambia.
func save_as_variant(tuning: SoundLabTuning, target: SoundEventDefinition, target_layer: int, origin: Dictionary,
		replace_path: String = "") -> void:
	if clip == null or target == null or is_busy():
		return
	var list: Array[SoundClip] = [clip]
	save_clips_to(tuning, list, target, target_layer, origin, "editado en el editor de audio", replace_path)


## JUG-205: guarda `clips` (el sonido, o las variantes de «Crear variantes…») en una capa de cualquier
## ficha, en un solo paso de «Deshacer». Avisa con `finished` y `library_saved`. JUG-213: `replace_paths`
## reemplaza varios archivos de la capa, emparejados por orden con `clips` (los que sobran quedan como nuevos).
func save_clips_to(tuning: SoundLabTuning, clips: Array[SoundClip], target: SoundEventDefinition, target_layer: int,
		origin: Dictionary, note: String, replace_path: String = "", replace_paths: PackedStringArray = PackedStringArray()) -> void:
	if clips.is_empty() or target == null or is_busy():
		return
	var samples := 0
	for one in clips:
		samples += one.sample_count()
	_run("Guardando", samples, func() -> Variant:
		var wavs: Array[AudioStreamWAV] = []
		for one in clips:
			wavs.append(SoundWavTools.clip_to_wav(one))
		return wavs,
		func(wavs: Variant) -> void:
			var paths := tuning.save_clips(target, target_layer, wavs as Array[AudioStreamWAV], origin, note, replace_path, replace_paths)
			if paths.is_empty():
				finished.emit(tuning.writer.last_error, false)
				return
			library_saved.emit()
			var where := "la capa %s de «%s»" % [SoundEventDefinition.LAYER_TEXT[target_layer], _title(target)]
			if not replace_paths.is_empty() and paths.size() > 1:
				finished.emit("%d sonidos guardados en %s: reemplazaron por orden a %d archivos (quedaron en la papelera)%s." % [paths.size(), where,
					replace_paths.size(), (" y %d quedaron como nuevos" % (paths.size() - replace_paths.size())) if paths.size() > replace_paths.size() else ""], true)
			elif not replace_path.is_empty() or not replace_paths.is_empty():
				finished.emit("Guardado como %s en %s; %s quedó en la papelera (_quitados)." % [paths[0].get_file(), where,
					(replace_path if not replace_path.is_empty() else replace_paths[0]).get_file()], true)
			elif paths.size() == 1:
				finished.emit("Guardado como variante nueva: %s, en %s." % [paths[0].get_file(), where], true)
			else:
				finished.emit("%d sonidos guardados en %s (%s a %s)." % [paths.size(), where, paths[0].get_file(), paths[paths.size() - 1].get_file()], true))


static func _title(target: SoundEventDefinition) -> String:
	return target.display_name if not target.display_name.is_empty() else target.event_id


## «Guardar los trozos como variantes»: cada trozo entre marcas, un archivo nuevo de la capa.
func save_pieces(tuning: SoundLabTuning, target: SoundEventDefinition, target_layer: int, origin: Dictionary,
		with_tail: bool, trim_start: bool, normalize: bool) -> void:
	if clip == null or target == null or hits.is_empty() or is_busy():
		finished.emit("Primero buscá los disparos (o agregá marcas con doble clic).", false)
		return
	var source := clip
	var marks := hits.duplicate()
	_run("Cortando la ráfaga", source.sample_count(), func() -> Variant:
		var wavs: Array[AudioStreamWAV] = []
		for span in SoundHitDetector.segments(source, marks, with_tail):
			wavs.append(SoundWavTools.clip_to_wav(_finish_piece(source.slice(span.x, span.y), trim_start, normalize)))
		return wavs,
		func(wavs: Variant) -> void:
			var list := wavs as Array[AudioStreamWAV]
			var paths := tuning.add_variants(target, target_layer, list, origin, "disparo cortado de una ráfaga en el editor de audio")
			if paths.is_empty():
				finished.emit(tuning.writer.last_error, false)
				return
			var error := tuning.writer.last_error
			library_saved.emit()
			finished.emit("%d trozos guardados como variantes de la capa %s (%s a %s).%s" % [paths.size(),
				SoundEventDefinition.LAYER_TEXT[target_layer], paths[0].get_file(), paths[paths.size() - 1].get_file(),
				(" Aviso: " + error) if not error.is_empty() else ""], error.is_empty()))


## «Exportar»: WAV de `bits` en `file_path` (si ya existe, antes se renombra como respaldo).
func export_to(writer: SoundLibraryWriter, file_path: String, bits: int) -> void:
	if clip == null or is_busy():
		return
	var source := clip
	_run("Exportando", source.sample_count(), func() -> Variant: return SoundWavTools.wav_bytes(source, bits),
		func(bytes: Variant) -> void:
			var backup := writer.export_bytes(bytes as PackedByteArray, file_path)
			if backup == "!":
				finished.emit(writer.last_error, false)
				return
			finished.emit("Exportado: %s (WAV %d bits).%s" % [file_path, bits,
				(" El que había quedó como «%s»." % backup.get_file()) if not backup.is_empty() else ""], true))


# --- Trabajos en otro hilo ----------------------------------------------------------------------------

func is_busy() -> bool:
	return _job_id >= 0


## Llamar en cada cuadro: si terminó el trabajo de otro hilo, aplica su resultado.
func poll() -> void:
	if _job_id < 0 or not WorkerThreadPool.is_task_completed(_job_id):
		return
	_finish_job()


## JUG-207: aplica el resultado del trabajo en curso (espera si hace falta; después de esperar, el id de
## la tarea ya no vale y no se puede volver a preguntar por él).
func _finish_job() -> void:
	WorkerThreadPool.wait_for_task_completion(_job_id)
	_job_id = -1
	busy = ""
	var done := _job_done
	var result: Variant = _job_result
	_job_done = Callable()
	_job_result = null
	done.call(result)
	changed.emit()


## Espera a que termine el trabajo en curso (pruebas y salida).
func wait() -> void:
	# Un trabajo puede encadenar otro (por ejemplo, guardar después de procesar).
	while _job_id >= 0:
		_finish_job()


## JUG-205: corre `work() -> resultado` (en otro hilo si `samples` es grande, o siempre con `force_thread`)
## y después `done(resultado)` en el hilo principal. «Crear variantes…» lo usa con la función de otro módulo.
func run_job(label: String, samples: int, work: Callable, done: Callable, force_thread: bool = false) -> void:
	if is_busy():
		return
	_run(label, samples, work, done, force_thread)


func _run(label: String, samples: int, work: Callable, done: Callable, force_thread: bool = false) -> void:
	if not threaded or (samples < THREAD_MIN_SAMPLES and not force_thread):
		done.call(work.call())
		return
	busy = label
	_job_done = done
	_job_result = null
	_job_id = WorkerThreadPool.add_task(func() -> void: _job_result = work.call(), false, label)
	changed.emit()


## Cambia el sonido con `make(sonido) -> sonido` (en otro hilo si es largo) y lo anota en el historial.
## `new_selection`: selección después (ZERO = ninguna); `new_cursor`. Las marcas: si `kept_hits` no es
## null se usan esas; si no, las del tramo [hit_from, hit_to) se quitan y las de después se corren
## (el tramo pasó a medir `new_length`). hit_from < 0 = no se tocan.
## JUG-207: `new_length` < 0 = se calcula con el resultado; `new_selection` = KEEP_PROCESSED: queda elegido
## el tramo [hit_from, hit_from + largo nuevo). Si `make` devuelve null, no cambia nada y avisa.
func _edit(label: String, make: Callable, new_selection: Vector2i, new_cursor: int, hit_from: int, hit_to: int,
		new_length: int, kept_hits: Variant = null, force_thread: bool = false) -> void:
	var source := clip
	_run(label, source.sample_count(), func() -> Variant:
		var made: SoundClip = make.call(source)
		if made == null:
			return null
		return [made, SoundPeaks.build(made)],
		func(result: Variant) -> void:
			if result == null:
				finished.emit("%s: no se pudo (no se cambió nada)." % label, false)
				return
			var made_clip: SoundClip = result[0]
			var length := new_length if new_length >= 0 else (hit_to - hit_from) + made_clip.frame_count() - source.frame_count()
			var chosen := new_selection if new_selection != KEEP_PROCESSED else Vector2i(hit_from, hit_from + length)
			_undo.append(_snapshot(label))
			_redo.clear()
			_trim_history()
			clip = result[0]
			peaks = result[1]
			if kept_hits != null:
				hits = kept_hits
			elif hit_from >= 0:
				hits = _shifted_hits(hit_from, hit_to, length)
			var n := clip.frame_count()
			sel_from = clampi(chosen.x, 0, n)
			sel_to = clampi(chosen.y, 0, n)
			cursor = clampi(new_cursor, 0, n)
			_next_id += 1
			_state_id = _next_id
			version += 1
			changed.emit()
			finished.emit("%s: listo." % label, true), force_thread)


func _shifted_hits(from: int, to: int, new_length: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var delta := new_length - (to - from)
	for hit in hits:
		if hit < from:
			out.append(hit)
		elif hit >= to:
			out.append(hit + delta)
	return out


func _snapshot(label: String) -> Dictionary:
	return {"clip": clip, "peaks": peaks, "sel": Vector2i(sel_from, sel_to), "cursor": cursor, "hits": hits.duplicate(),
		"label": label, "id": _state_id}


func _restore(state: Dictionary) -> void:
	clip = state["clip"]
	peaks = state["peaks"]
	var sel: Vector2i = state["sel"]
	sel_from = sel.x
	sel_to = sel.y
	cursor = int(state["cursor"])
	hits = state["hits"]
	_state_id = int(state["id"])
	version += 1
	changed.emit()


## Se olvidan los pasos más viejos si son demasiados o pesan demasiado (el sonido de ahora no se toca).
func _trim_history() -> void:
	var total := 0
	for state in _undo:
		total += (state["clip"] as SoundClip).sample_count()
	while _undo.size() > MAX_HISTORY or (total > HISTORY_BUDGET and _undo.size() > 1):
		total -= (_undo[0]["clip"] as SoundClip).sample_count()
		_undo.remove_at(0)


## «1,250 s», o «1:05,200» si pasa del minuto.
static func seconds_text(seconds: float) -> String:
	if seconds >= 60.0:
		var minutes := floori(seconds / 60.0)
		return ("%d:%06.3f" % [minutes, seconds - minutes * 60.0]).replace(".", ",")
	return ("%.3f s" % seconds).replace(".", ",")

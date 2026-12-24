extends TestSuite

## JUG-204: editor de audio del laboratorio de sonido.
## - SoundClip: cortar, copiar, pegar, borrar y recortar exactos en muestras; deshacer y rehacer de varios
##   pasos; efectos (ganancia, normalizar, fundidos, silenciar, al revés, quitar silencio, mono, insertar
##   silencio, velocidad) solo sobre la selección; pico y saturación.
## - Ráfaga: una ráfaga sintética de N disparos (con cola que se pisa con el siguiente) da N golpes en su
##   lugar; trozos con y sin cola, fundido final, marcas movibles/borrables.
## - WAV: exportar 16, 24 y 32 bits y releer idéntico; exportar sobre un archivo existente deja respaldo.
## - Guardar en la ficha: «Guardar» (el anterior a _quitados), variantes de la ráfaga con nombres nuevos y
##   origen heredado, un solo «Deshacer»; trabajo en otro hilo sin congelar; la página Editor del
##   laboratorio (atajos, «Editar…» desde Ajustar).
## - JUG-205: Biblioteca (lista, buscador, filtros, oír al pasar el mouse), «Guardar en…» otra ficha y capa
##   (variante o reemplazo), arrastrar desde Windows, comparar A/B, «Probar en el juego» y la Papelera.
## - JUG-207: notas y estrella que siguen al archivo, versiones anteriores y «Volver a esta versión»,
##   filtros de revisión y favoritos, aplicar a varios con un solo «Deshacer», igualar a la capa, escuchar
##   antes, ecualizador, velocidad y tono, espectro, avisos de calidad (la cola no avisa del silencio inicial).
## - JUG-213: lo revisado queda guardado por ficha y solo se vuelve a medir lo cambiado; duración de la
##   cabecera (WAV, Ogg, MP3); historial de «Deshacer lo último»; versiones viejas de fichas en la Papelera;
##   reemplazar varios a la vez emparejando por orden; pestañas de perillas e índice en Ajustar.
## Todo se escribe en `user://jug204_editor/` (nunca en assets/sound).

const SCENE_PATH: String = "res://content/maps/labs/lab_sound.tscn"
const ROOT: String = "user://jug204_editor"
const RATE: int = 48000
const BURST_N: int = 8
const BURST_SPACING_S: float = 0.11
const BURST_START_S: float = 0.15


func run() -> void:
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT.path_join("src"))
	var assets_before := _snapshot_files("res://assets/sound")
	_check_clip_edits()
	_check_session_history()
	_check_effects()
	_check_hits()
	_check_wav_files()
	await _check_threaded()
	await _check_lab()
	await _check_jug205()
	await _check_jug207()
	await _check_jug213()
	check(_snapshot_files("res://assets/sound") == assets_before, "nada se escribió ni se borró en assets/sound")
	_wipe(ROOT)


# --- SoundClip ------------------------------------------------------------------------------------------

## Sonido de prueba con un valor distinto en cada muestra (así un corrimiento de una muestra se nota).
func _ramp(frames: int, stereo: bool = false) -> SoundClip:
	var clip := SoundClip.create(2 if stereo else 1, frames, RATE)
	for c in clip.channel_count():
		var values := clip.data[c]
		for i in frames:
			values[i] = float(i % 1000) / 1000.0 * (1.0 if c == 0 else -0.5) + 0.0001 * float(i / 1000)
		clip.data[c] = values
	return clip


func _check_clip_edits() -> void:
	var clip := _ramp(5000, true)
	var cut := clip.removed(1000, 1500)
	check(cut.frame_count() == 4500 and cut.data[0][999] == clip.data[0][999] and cut.data[0][1000] == clip.data[0][1500]
		and cut.data[1][1000] == clip.data[1][1500], "cortar [1000, 1500): 500 muestras menos y lo de después corrido exacto")
	var piece := clip.slice(1000, 1500)
	check(piece.frame_count() == 500 and piece.data[0][0] == clip.data[0][1000] and piece.data[1][499] == clip.data[1][1499], "copiar el tramo: 500 muestras exactas")
	var back := cut.inserted(1000, piece)
	check(back.data[0] == clip.data[0] and back.data[1] == clip.data[1], "pegar lo cortado en el mismo lugar devuelve el original muestra por muestra")
	var replaced := clip.replaced(0, 100, piece)
	check(replaced.frame_count() == 5400 and replaced.data[0][0] == clip.data[0][1000] and replaced.data[0][500] == clip.data[0][100],
		"pegar sobre una selección la reemplaza")
	var mono_piece := _ramp(300, false)
	var into_stereo := clip.inserted(10, mono_piece)
	check(into_stereo.is_stereo() and into_stereo.data[1][10] == mono_piece.data[0][0], "pegar mono en estéreo: el mismo sonido en los dos canales")
	var other_rate := SoundClip.create(1, 2205, 22050)
	check(clip.inserted(0, other_rate).frame_count() == 5000 + 4800, "pegar algo de 22 050 Hz en 48 000 Hz: se remuestrea (dura lo mismo)")


func _check_session_history() -> void:
	var session := SoundEditorSession.new()
	session.threaded = false
	var original := _ramp(4000, false)
	session.load_clip(original, "", null, 0)
	check(not session.is_dirty() and not session.can_undo(), "recién abierto: sin cambios y nada para deshacer")
	session.set_selection(500, 900)
	check(session.cut() and session.clip.frame_count() == 3600 and session.cursor == 500 and not session.has_selection(), "Ctrl+X: corta 400 muestras y deja el cursor donde estaba")
	session.set_cursor(3000)
	check(session.paste() and session.clip.frame_count() == 4000 and session.selection() == Vector2i(3000, 3400)
		and session.clip.data[0][3000] == original.data[0][500], "Ctrl+V en el cursor: pega exacto y queda elegido lo pegado")
	session.set_selection(0, 100)
	check(session.delete_selection() and session.clip.frame_count() == 3900, "Supr: borra la selección")
	session.select_all()
	check(session.selection() == Vector2i(0, 3900), "Ctrl+A elige todo")
	session.set_selection(200, 1200)
	check(session.trim_to_selection() and session.clip.frame_count() == 1000, "Ctrl+T: queda solo la selección")
	check(session.is_dirty() and session.undo_count() == 4, "cuatro pasos en el historial (%d) y cambios sin guardar" % session.undo_count())
	var labels := PackedStringArray()
	while session.can_undo():
		labels.append(session.undo_text())
		session.undo()
	check(session.clip.data[0] == original.data[0] and not session.is_dirty(), "deshacer todo devuelve el original exacto y ya no hay cambios")
	check(labels == PackedStringArray(["Recortar a la selección", "Borrar", "Pegar", "Cortar"]), "deshace en orden: %s" % ", ".join(labels))
	check(session.redo() and session.redo() and session.clip.frame_count() == 4000 and session.clip.data[0][3000] == original.data[0][500],
		"Ctrl+Y rehace dos pasos (cortar y pegar)")
	session.set_selection(10, 20)
	session.apply_effect("silence")
	check(not session.can_redo(), "un cambio nuevo borra lo que se podía rehacer")
	# Marcas: se corren con lo que se corta antes que ellas.
	session.load_clip(_ramp(4000), "", null, 0)
	session.add_hit(1000)
	session.add_hit(3000)
	session.set_selection(1500, 2000)
	session.cut()
	check(session.hits == PackedInt32Array([1000, 2500]), "cortar antes de una marca la corre (%s)" % str(session.hits))
	session.undo()
	check(session.hits == PackedInt32Array([1000, 3000]), "deshacer también devuelve las marcas")
	# Tope del historial.
	session.load_clip(_ramp(1000), "", null, 0)
	for i in SoundEditorSession.MAX_HISTORY + 5:
		session.apply_effect("gain", 0.1)
	check(session.undo_count() == SoundEditorSession.MAX_HISTORY, "el historial guarda los últimos %d pasos" % SoundEditorSession.MAX_HISTORY)


func _check_effects() -> void:
	var clip := _ramp(4800, false)
	var louder := clip.with_gain(6.0, 1000, 2000)
	check(absf(louder.data[0][1500] - clip.data[0][1500] * db_to_linear(6.0)) < 1e-5 and louder.data[0][999] == clip.data[0][999]
		and louder.data[0][2000] == clip.data[0][2000], "ganancia +6 dB solo dentro de la selección")
	var normalized := clip.normalized(-1.0, 0, clip.frame_count())
	check(absf(normalized.peak() - db_to_linear(-1.0)) < 1e-4, "normalizar: pico a -1 dB (%.4f)" % normalized.peak())
	var faded_in := clip.faded(100, 600, true)
	check(faded_in.data[0][100] == 0.0 and absf(faded_in.data[0][599] - clip.data[0][599]) < 1e-6 and faded_in.data[0][50] == clip.data[0][50],
		"fundido de entrada: empieza en silencio y termina igual al original")
	var faded_out := clip.apply_effect("fade_out", 0, 0)
	check(faded_out.data[0][faded_out.frame_count() - 1] == 0.0 and faded_out.data[0][0] == clip.data[0][0], "fundido de salida sin selección: el final baja a silencio")
	var silent := clip.silenced(10, 20)
	check(silent.peak(10, 20) == 0.0 and silent.data[0][20] == clip.data[0][20], "silenciar el tramo")
	var reversed := clip.reversed_range(0, 100)
	check(reversed.data[0][0] == clip.data[0][99] and reversed.data[0][99] == clip.data[0][0] and reversed.data[0][100] == clip.data[0][100], "al revés solo el tramo")
	var padded := SoundClip.create(1, 4800, RATE).replaced(2000, 2000, clip.slice(0, 1000))
	padded = padded.inserted(padded.frame_count(), SoundClip.create(1, 4800, RATE))
	var trimmed := padded.trimmed_silence()
	check(trimmed.frame_count() < 1000 + roundi(0.025 * RATE) and trimmed.frame_count() >= 999, "quitar silencio del principio y del final: %d de %d muestras" % [trimmed.frame_count(), padded.frame_count()])
	var stereo := _ramp(1000, true)
	var mono := stereo.mono()
	check(not mono.is_stereo() and absf(mono.data[0][500] - (stereo.data[0][500] + stereo.data[1][500]) * 0.5) < 1e-6, "pasar a mono promedia los canales")
	var with_silence := clip.apply_effect("insert_silence", 100, 100, 0.25)
	check(with_silence.frame_count() == clip.frame_count() + 12000 and with_silence.peak(100, 12100) == 0.0 and with_silence.data[0][12100] == clip.data[0][100],
		"insertar 0,25 s de silencio en el cursor")
	var faster := clip.with_speed(2.0, 0, clip.frame_count())
	check(faster.frame_count() == 2400 and absf(faster.data[0][10] - clip.data[0][20]) < 1e-6, "velocidad ×2: la mitad de largo (una octava más agudo)")
	var hot := clip.with_gain(20.0, 0, clip.frame_count())
	check(hot.clipped_count() > 0 and clip.clipped_count() == 0 and SoundPeaks.build(hot).peak_of(0, hot.frame_count()) >= 0.9999,
		"subir 20 dB satura: se cuenta y el pico de los bloques lo ve")
	var wav := SoundWavTools.clip_to_wav(hot)
	var back := SoundWavTools.to_clip(wav)
	check(back.peak() <= 1.0 and back.peak() > 0.999, "al guardar lo que pasa de 0 dB se recorta (pico %.4f)" % back.peak())


# --- Ráfaga ---------------------------------------------------------------------------------------------

## Ráfaga sintética: N disparos (golpe de ruido con caída rápida y una cola larga que se pisa con el
## siguiente), con volúmenes algo distintos y un piso de ruido.
func _burst(count: int, spacing_s: float, stereo: bool = true) -> SoundClip:
	var seconds := BURST_START_S + count * spacing_s + 0.6
	var clip := SoundClip.create(2 if stereo else 1, roundi(seconds * RATE), RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 204
	for c in clip.channel_count():
		var values := clip.data[c]
		for i in values.size():
			values[i] = rng.randf_range(-0.004, 0.004)
		for k in count:
			var start := roundi((BURST_START_S + k * spacing_s) * RATE)
			var level := 0.85 if k % 3 != 1 else 0.5
			for i in range(start, mini(start + roundi(0.5 * RATE), values.size())):
				var t := float(i - start) / RATE
				var shape := exp(-t / 0.012) * 0.8 + exp(-t / 0.09) * 0.2
				values[i] += rng.randf_range(-1.0, 1.0) * level * shape
		clip.data[c] = values
	return clip


func _check_hits() -> void:
	var burst := _burst(BURST_N, BURST_SPACING_S)
	var hits := SoundHitDetector.detect(burst)
	check(hits.size() == BURST_N, "ráfaga sintética de %d disparos: encuentra %d golpes" % [BURST_N, hits.size()])
	var worst := 0.0
	for k in mini(hits.size(), BURST_N):
		worst = maxf(worst, absf(float(hits[k]) / RATE - (BURST_START_S + k * BURST_SPACING_S)))
	check(hits.size() == BURST_N and worst < 0.004, "cada marca cae en su disparo (error máximo %.1f ms)" % (worst * 1000.0))
	var fast := _burst(12, 0.07, false)
	check(SoundHitDetector.detect(fast).size() == 12, "fusil a 850 disparos por minuto (cada 70 ms): 12 de 12 (%d)" % SoundHitDetector.detect(fast).size())
	check(SoundHitDetector.detect(burst, -20.0, 0.25).size() < BURST_N, "con separación mínima de 250 ms encuentra menos (no inventa)")
	var single := _burst(1, 0.1)
	check(SoundHitDetector.detect(single).size() == 1, "un disparo solo: 1 golpe")
	check(SoundHitDetector.detect(SoundClip.create(1, 4800, RATE)).is_empty(), "silencio: ningún golpe")
	var with_tail := SoundHitDetector.segments(burst, hits, true)
	var without := SoundHitDetector.segments(burst, hits, false)
	check(with_tail.size() == BURST_N and with_tail[0].y == hits[1] and with_tail[BURST_N - 1].y == burst.frame_count(),
		"con la cola: cada trozo va hasta el disparo siguiente; el último, hasta el final")
	check(without.size() == BURST_N and without[BURST_N - 1].y < burst.frame_count() - roundi(0.2 * RATE),
		"sin la cola: el último trozo termina cuando el golpe se apaga (%.3f s de %.3f s)" % [float(without[BURST_N - 1].y) / RATE, burst.duration()])
	var session := SoundEditorSession.new()
	session.threaded = false
	session.load_clip(burst)
	check(session.detect_hits() == BURST_N, "la sesión pone %d marcas" % session.hits.size())
	var pieces := session.piece_clips(true, true, true)
	var ok := pieces.size() == BURST_N
	for piece in pieces:
		ok = ok and piece.data[0][piece.frame_count() - 1] == 0.0 and absf(piece.peak() - db_to_linear(-1.0)) < 0.002
	check(ok, "trozos listos: terminan en silencio (fundido) y con pico a -1 dB")
	session.remove_hit(3)
	check(session.hits.size() == BURST_N - 1 and session.segments(true).size() == BURST_N - 1, "borrar una marca deja un trozo menos")
	var index := session.add_hit(hits[3])
	check(index == 3 and session.hits.size() == BURST_N, "agregar una marca la ordena en su lugar")
	session.move_hit(3, hits[4] + 500)
	check(session.hits[3] < session.hits[4], "mover una marca no la pasa por encima de la siguiente")
	session.set_selection(0, hits[3] - 10)
	check(session.detect_hits() == 3, "buscar con una selección: solo los golpes de la selección (%d)" % session.hits.size())


# --- WAV ------------------------------------------------------------------------------------------------

func _check_wav_files() -> void:
	var clip := _burst(3, 0.1, true)
	var writer := SoundLibraryWriter.new(ROOT.path_join("sound"))
	for bits: int in [16, 24, 32]:
		var path := ROOT.path_join("export_%d.wav" % bits)
		var backup := writer.export_clip(clip, path, bits)
		var read := SoundWavTools.read_wav(path)
		var expected := SoundWavTools.read_wav(path)
		var again := ROOT.path_join("export_%d_b.wav" % bits)
		writer.export_clip(read, again, bits)
		var same := read != null and read.channel_count() == 2 and read.rate == RATE and read.frame_count() == clip.frame_count()
		var reread := SoundWavTools.read_wav(again)
		same = same and reread.data[0] == expected.data[0] and reread.data[1] == expected.data[1]
		var error := 0.0
		for i in range(0, clip.frame_count(), 97):
			error = maxf(error, absf(read.data[0][i] - clip.data[0][i]))
		var limit := 1.0 / 32768.0 if bits == 16 else (1.0 / 8388608.0 if bits == 24 else 0.0)
		check(backup.is_empty() and same and error <= limit + 1e-9 and FileAccess.get_file_as_bytes(path) == FileAccess.get_file_as_bytes(again),
			"WAV %d bits: se relee igual (error máx. %.9f) y volver a exportarlo da el mismo archivo byte a byte" % [bits, error])
	var stream := AudioStreamWAV.load_from_file(ROOT.path_join("export_16.wav"))
	check(stream != null and stream.stereo and absf(stream.get_length() - clip.duration()) < 0.001, "Godot lee el WAV exportado (%.3f s)" % (stream.get_length() if stream else -1.0))
	var target := ROOT.path_join("export_16.wav")
	var before := FileAccess.get_file_as_bytes(target)
	var backup := writer.export_clip(clip.slice(0, 1000), target, 16)
	check(not backup.is_empty() and backup != "!" and FileAccess.get_file_as_bytes(backup) == before and SoundWavTools.read_wav(target).frame_count() == 1000,
		"exportar sobre un archivo que ya existe: el viejo queda como «%s»" % backup.get_file())


# --- Otro hilo ------------------------------------------------------------------------------------------

func _check_threaded() -> void:
	var long := SoundClip.create(2, 30 * RATE, RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for c in 2:
		var values := long.data[c]
		for i in range(0, values.size(), 7):
			values[i] = rng.randf_range(-0.5, 0.5)
		long.data[c] = values
	var session := SoundEditorSession.new()
	session.load_clip(long)
	session.select_all()
	var start := Time.get_ticks_usec()
	session.apply_effect("normalize", -1.0)
	var call_ms := (Time.get_ticks_usec() - start) / 1000.0
	check(session.is_busy() and call_ms < 100.0, "30 s en estéreo: normalizar va a otro hilo y la llamada tarda %.1f ms (meta < 100)" % call_ms)
	var worst := 0.0
	var frames := 0
	var waited := Time.get_ticks_msec()
	while session.is_busy() and Time.get_ticks_msec() - waited < 20000:
		var t := Time.get_ticks_usec()
		session.poll()
		await tree.process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		frames += 1
	check(not session.is_busy() and absf(session.clip.peak() - db_to_linear(-1.0)) < 0.001,
		"terminó en %d ms (%d cuadros) y el resultado es correcto (pico %.4f)" % [Time.get_ticks_msec() - waited, frames, session.clip.peak()])
	check(worst < 100.0, "mientras trabajaba ningún cuadro tardó más de 100 ms (el peor: %.1f ms)" % worst)
	check(session.undo() and absf(session.clip.peak() - long.peak()) < 1e-6, "deshacer el efecto hecho en otro hilo")
	start = Time.get_ticks_usec()
	session.set_selection(RATE * 5, RATE * 9)
	session.peaks.peak_of(session.sel_from, session.sel_to)
	check((Time.get_ticks_usec() - start) / 1000.0 < 20.0, "elegir un tramo y medir su pico es instantáneo (%.2f ms)" % ((Time.get_ticks_usec() - start) / 1000.0))


# --- Laboratorio ----------------------------------------------------------------------------------------

func _check_lab() -> void:
	var src := ROOT.path_join("src")
	var burst_path := src.path_join("rafaga.wav")
	SoundWavTools.write_wav(_burst(BURST_N, BURST_SPACING_S, false), burst_path, 16)
	var lab := (load(SCENE_PATH) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = ROOT.path_join("sound")
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	var hud := lab.hud
	var tuning := hud.tuning
	var editor := hud.editor_page()
	check(editor != null and not editor.visible, "existe la página Editor y empieza escondida")
	var entry := lab.controller.find_entry("weapon:rifle_provisional")
	var origin := {"fuente": "Video de práctica de tiro", "autor": "Canal X", "licencia": "propia"}
	var definition := tuning.create_definition(entry, burst_path, origin)
	check(definition != null, "ficha del fusil creada con la ráfaga como única grabación")
	hud.select_entry("weapon:rifle_provisional")
	hud.open_page("tune")
	var tune := hud.find_child("TunePage", true, false) as SoundTunePage
	tune.show_entry(entry)
	await tree.process_frame
	var edit_button := tune.find_child("EditFile", true, false) as Button
	check(edit_button != null and not edit_button.disabled, "cada archivo de Ajustar tiene «Editar en el editor de audio…»")
	edit_button.pressed.emit()
	editor.session.wait()
	for i in 3:
		await tree.process_frame
	var main_path := SoundLibrary.audio_files(definition.folder, SoundEventDefinition.LAYER_MAIN)[0]
	check(hud.page == "edit" and editor.visible and editor.session.has_clip() and editor.session.path == main_path
		and editor.session.belongs_to_definition(), "«Editar…» abre el editor con esa grabación de la ficha")
	check(not (hud.find_child("RightPanel", true, false) as Control).visible and not (hud.find_child("FireArea", true, false) as Control).visible,
		"con el editor abierto se esconden el panel derecho y la barra de disparo")
	var wave := editor.find_child("WaveView", true, false) as SoundWaveView
	check(wave != null and wave.visible and wave.frames_per_px * wave.wave_width() >= editor.session.clip.frame_count() * 0.99, "la onda muestra todo el archivo al abrir")
	# Atajos.
	_key(hud, KEY_A, true)
	check(editor.session.selection() == Vector2i(0, editor.session.clip.frame_count()), "Ctrl+A elige todo")
	_key(hud, KEY_SPACE)
	check(editor.is_playing(), "Espacio empieza a oír")
	_key(hud, KEY_SPACE)
	check(not editor.is_playing(), "Espacio otra vez para")
	var frames_before := editor.session.clip.frame_count()
	editor.session.set_selection(0, 4800)
	_key(hud, KEY_X, true)
	check(editor.session.clip.frame_count() == frames_before - 4800 and editor.session.is_dirty(), "Ctrl+X corta 0,1 s")
	_key(hud, KEY_Z, true)
	check(editor.session.clip.frame_count() == frames_before and not editor.session.is_dirty(), "Ctrl+Z lo deshace")
	_key(hud, KEY_Y, true)
	_key(hud, KEY_Z, true)
	check(editor.session.clip.frame_count() == frames_before, "Ctrl+Y rehace y Ctrl+Z vuelve a deshacer")
	check(lab.controller.is_running() == false, "Espacio no disparó el sonido del laboratorio mientras el editor está abierto")
	# Cortar la ráfaga y guardar los trozos como variantes de la capa principal.
	editor.session.clear_selection()
	check(editor.detect_hits() == BURST_N, "«Buscar disparos» marca los %d disparos" % BURST_N)
	var pieces := editor.find_child("PiecesList", true, false) as ItemList
	check(pieces.item_count == BURST_N, "la lista muestra %d trozos" % pieces.item_count)
	editor.preview_piece(2)
	check(editor.is_playing() and wave.highlight == editor.session.segments(true)[2], "clic en un trozo lo hace oír y lo resalta")
	editor.stop()
	editor.ask_save_pieces()
	var dialog := editor.target_dialog()
	var source_field := dialog.find_child("TargetSource", true, false) as LineEdit
	check(dialog.visible and source_field.text == "Video de práctica de tiro", "el diálogo hereda el origen del archivo (%s)" % source_field.text)
	dialog.hide()
	var undo_before := tuning.writer.undo_count(definition.folder)
	editor.target_confirmed()
	editor.session.wait()
	await tree.process_frame
	var files := SoundLibrary.audio_files(definition.folder, SoundEventDefinition.LAYER_MAIN)
	check(files.size() == BURST_N + 1, "la capa principal tiene la ráfaga y %d variantes nuevas (%d archivos)" % [BURST_N, files.size()])
	var names := PackedStringArray()
	for path in files:
		names.append(path.get_file())
	check(names.has("shot_02.wav") and names.has("shot_%02d.wav" % (BURST_N + 1)), "nombres nuevos, nunca usados: %s" % ", ".join(names))
	var piece_origin := tuning.writer.read_origin(definition.folder, definition.folder.path_join("shot/shot_03.wav"))
	check(str(piece_origin["fuente"]).begins_with("Video de práctica de tiro (") and str(piece_origin["fuente"]).contains("trozo 2 de %d" % BURST_N)
		and piece_origin["licencia"] == "propia" and piece_origin["autor"] == "Canal X", "origen.cfg: cada trozo hereda el origen («%s»)" % piece_origin["fuente"])
	check(definition.variants.size() == BURST_N + 1, "la ficha viva ya suena con las %d grabaciones" % definition.variants.size())
	var first_piece := SoundWavTools.read_wav(definition.folder.path_join("shot/shot_02.wav"))
	check(first_piece != null and first_piece.data[0][first_piece.frame_count() - 1] == 0.0 and first_piece.duration() < BURST_SPACING_S + 0.01,
		"cada trozo dura hasta el siguiente disparo (%.3f s) y termina en silencio" % (first_piece.duration() if first_piece else -1.0))
	check(tuning.writer.undo_count(definition.folder) == undo_before + 1 and tuning.writer.undo_text(definition.folder).contains("%d trozos" % BURST_N),
		"un solo paso de «Deshacer» para todos los trozos (%s)" % tuning.writer.undo_text(definition.folder))
	tuning.undo_files(definition)
	check(SoundLibrary.audio_files(definition.folder, SoundEventDefinition.LAYER_MAIN).size() == 1 and _count_audio(definition.folder.path_join(SoundLibraryWriter.REMOVED_DIR)) == BURST_N,
		"deshacer quita los %d trozos (van a _quitados, no se borran)" % BURST_N)
	# Guardar como variante nueva en la capa cola.
	editor.session.select_all()
	editor.session.apply_effect("gain", -6.0)
	editor.session.save_as_variant(tuning, definition, SoundEventDefinition.LAYER_TAIL, editor.session.source_origin(tuning.writer))
	editor.session.wait()
	check(SoundLibrary.audio_files(definition.folder, SoundEventDefinition.LAYER_TAIL).size() == 1 and definition.tail_variants.size() == 1,
		"«Guardar como variante nueva» en la capa cola")
	# Guardar: reemplaza el archivo (el anterior a _quitados).
	check(editor.session.is_dirty(), "la ganancia dejó cambios sin guardar")
	editor.save()
	editor.session.wait()
	await tree.process_frame
	var mains := SoundLibrary.audio_files(definition.folder, SoundEventDefinition.LAYER_MAIN)
	check(mains.size() == 1 and mains[0] != main_path and editor.session.path == mains[0] and not editor.session.is_dirty()
		and FileAccess.file_exists(definition.folder.path_join("_quitados/shot/shot_01.wav")),
		"«Guardar»: %s reemplaza a shot_01.wav, que quedó en _quitados" % mains[0].get_file())
	var saved := SoundWavTools.read_wav(mains[0])
	check(absf(saved.peak() - editor.session.clip.peak()) < 0.0001, "lo guardado es lo que se ve en el editor")
	# Archivo suelto: no se puede «Guardar» encima, sí exportar.
	editor.open_file(burst_path)
	editor.session.wait()
	await tree.process_frame
	check(editor.session.has_clip() and not editor.session.belongs_to_definition(), "«Abrir archivo…» abre un WAV suelto del disco")
	var save_button := editor.find_child("SaveEditButton", true, false) as Button
	check(save_button.disabled, "con un archivo suelto «Guardar» está deshabilitado (no se pisa el original)")
	editor.session.select_all()
	editor.session.delete_selection()
	editor.session.undo()
	editor.session.apply_effect("reverse")
	var discard := editor.find_child("DiscardDialog", true, false) as ConfirmationDialog
	editor.open_file(main_path)
	check(discard.visible, "abrir otro archivo con cambios sin guardar pregunta antes")
	discard.hide()
	hud.exit_to_menu()
	var exit_dialog := hud.find_child("ExitDialog", true, false) as ConfirmationDialog
	check(exit_dialog != null and exit_dialog.visible and exit_dialog.dialog_text.contains("editor de audio"), "salir con cambios en el editor avisa")
	exit_dialog.hide()
	hud.open_page("play")
	check(not editor.visible and (hud.find_child("RightPanel", true, false) as Control).visible, "volver a Probar esconde el editor")
	lab.controller.close()
	lab.queue_free()
	await tree.process_frame


# --- JUG-205: Biblioteca, Guardar en…, arrastrar, A/B y Papelera ----------------------------------------

func _check_jug205() -> void:
	var src := ROOT.path_join("src205")
	DirAccess.make_dir_recursive_absolute(src)
	var burst_path := src.path_join("rafaga.wav")
	SoundWavTools.write_wav(_burst(4, BURST_SPACING_S, false), burst_path, 16)
	var tone_path := src.path_join("tono.wav")
	SoundWavTools.write_wav(_ramp(RATE, false), tone_path, 16)
	var lab := (load(SCENE_PATH) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = ROOT.path_join("sound205")
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	var hud := lab.hud
	var tuning := hud.tuning
	var editor := hud.editor_page()
	var rifle := tuning.create_definition(lab.controller.find_entry("weapon:rifle_provisional"),
		burst_path, {"fuente": "Video de práctica de tiro", "autor": "Canal X", "licencia": "propia"})
	var boom_entry: SoundLabController.Entry = null
	for entry in lab.controller.entries():
		if entry.kind == SoundLabController.Kind.EXPLOSION and not SoundLabController.flies(entry):
			boom_entry = entry
			break
	var boom := tuning.create_definition(boom_entry, tone_path, {"fuente": "Grabación propia", "licencia": "CC0"})
	check(rifle != null and boom != null, "dos fichas para probar: el fusil y «%s»" % (boom_entry.name if boom_entry else "?"))
	if rifle == null or boom == null:
		lab.controller.close()
		lab.queue_free()
		return
	var rifle_main := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)[0]
	var boom_main := SoundLibrary.audio_files(boom.folder, SoundEventDefinition.LAYER_MAIN)[0]

	# Biblioteca: lista, buscador y filtros.
	hud.open_page("library")
	await tree.process_frame
	var library := hud.library_page()
	check(library != null and library.visible and not (hud.find_child("RightPanel", true, false) as Control).visible,
		"la página Biblioteca ocupa toda la vista")
	check(library.visible_definitions().size() == 2 and library.visible_files() == PackedStringArray([rifle_main, boom_main]) or
		library.visible_files() == PackedStringArray([boom_main, rifle_main]), "la Biblioteca lista las 2 fichas y sus 2 archivos (%s)" % ", ".join(library.visible_files()))
	library.set_search("shot")
	check(library.visible_files() == PackedStringArray([rifle_main]), "buscar «shot» deja solo la capa principal del fusil")
	library.set_search(boom.display_name.substr(0, 4))
	check(library.visible_definitions().size() == 1 and library.visible_definitions()[0] == boom, "buscar por el nombre de la ficha")
	library.set_search("")
	library.set_layer_filter(SoundEventDefinition.LAYER_TAIL)
	check(library.visible_files().is_empty() and library.item_for_layer(rifle, SoundEventDefinition.LAYER_TAIL) != null
		and library.item_for_layer(rifle, SoundEventDefinition.LAYER_MAIN) == null, "filtro «Cola»: solo esa capa de cada ficha (vacía, para soltar archivos)")
	library.set_layer_filter(0)
	library.set_missing_only(true)
	check(library.visible_definitions().size() == 2, "«Solo fichas con capas sin grabación»: las dos (no tienen cola)")
	library.set_missing_only(false)

	# Oír al pasar el mouse.
	library.hover_item(library.item_for_path(rifle_main))
	library._process(0.1)
	check(library.playing_path().is_empty(), "al pasar el mouse no suena antes de 0,3 s")
	library._process(0.25)
	check(library.playing_path() == rifle_main, "con el puntero 0,3 s quieto sobre la fila, suena")
	library.hover_item(library.item_for_path(boom_main))
	check(library.playing_path().is_empty(), "pasar a otra fila corta lo que sonaba")
	library._process(0.35)
	check(library.playing_path() == boom_main, "y suena la nueva fila")
	library.hover_item(null)
	check(library.playing_path().is_empty(), "salir de la lista lo corta")
	library.set_hover_listen(false)
	library.hover_item(library.item_for_path(rifle_main))
	library._process(1.0)
	check(library.playing_path().is_empty(), "con la casilla apagada no suena al pasar el mouse")
	library.hover_item(null)
	library.set_hover_listen(true)
	library.select_path(rifle_main)
	_key(hud, KEY_SPACE)
	check(library.playing_path() == rifle_main and not lab.controller.is_running(), "Espacio oye el archivo elegido (no dispara el laboratorio)")
	_key(hud, KEY_SPACE)
	check(library.playing_path().is_empty(), "Espacio otra vez lo para")

	# Doble clic: abre en el editor.
	library.open_selected()
	editor.session.wait()
	await tree.process_frame
	check(hud.page == "edit" and editor.session.path == rifle_main and editor.session.definition == rifle, "doble clic abre el archivo en el Editor")

	# Guardar en otra ficha y otra capa.
	editor.session.select_all()
	editor.session.apply_effect("gain", -3.0)
	editor.ask_save_variant()
	var dest := editor.target_dialog()
	check(dest.visible and dest.selected_definition() == rifle and dest.selected_layer() == SoundEventDefinition.LAYER_MAIN
		and (dest.find_child("TargetSource", true, false) as LineEdit).text == "Video de práctica de tiro",
		"«Guardar en…» propone la ficha y capa del archivo y hereda su origen")
	dest.choose(boom, SoundEventDefinition.LAYER_TAIL)
	var undo_before := tuning.writer.undo_count(boom.folder)
	editor.target_confirmed()
	editor.session.wait()
	await tree.process_frame
	var boom_tails := SoundLibrary.audio_files(boom.folder, SoundEventDefinition.LAYER_TAIL)
	check(boom_tails.size() == 1 and boom.tail_variants.size() == 1 and SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN).size() == 1,
		"guardado en la cola de OTRA ficha (%s); la del fusil no cambió" % (boom_tails[0].get_file() if not boom_tails.is_empty() else "nada"))
	var tail_origin := tuning.writer.read_origin(boom.folder, boom_tails[0] if not boom_tails.is_empty() else "")
	check(str(tail_origin["fuente"]).begins_with("Video de práctica de tiro") and tail_origin["licencia"] == "propia" and tail_origin["autor"] == "Canal X",
		"origen.cfg de la ficha destino hereda fuente, autor y licencia («%s»)" % tail_origin["fuente"])
	check(tuning.writer.undo_count(boom.folder) == undo_before + 1, "un solo paso de «Deshacer» en la ficha destino")
	check(editor.session.is_dirty() and editor.session.path == rifle_main, "el archivo abierto no cambió (sigue con cambios sin guardar)")
	# Reemplazar un archivo elegido de esa capa.
	editor.ask_save_variant()
	dest.choose(boom, SoundEventDefinition.LAYER_MAIN, boom_main)
	check(dest.replace_path() == boom_main, "se puede elegir el archivo a reemplazar")
	editor.target_confirmed()
	editor.session.wait()
	await tree.process_frame
	var boom_mains := SoundLibrary.audio_files(boom.folder, SoundEventDefinition.LAYER_MAIN)
	var trashed_main := boom.folder.path_join("_quitados/main").path_join(boom_main.get_file())
	check(boom_mains.size() == 1 and boom_mains[0] != boom_main and FileAccess.file_exists(trashed_main),
		"«Reemplazar»: %s ocupa el lugar y %s quedó en _quitados" % [boom_mains[0].get_file() if not boom_mains.is_empty() else "?", boom_main.get_file()])
	check(tuning.writer.undo_text(boom.folder).begins_with("reemplazar"), "también es un solo «Deshacer» (%s)" % tuning.writer.undo_text(boom.folder))
	tuning.undo_files(boom)
	check(SoundLibrary.audio_files(boom.folder, SoundEventDefinition.LAYER_MAIN) == PackedStringArray([boom_main]), "deshacer devuelve el reemplazado a su lugar")

	# Comparar A/B.
	check(editor.session.original != editor.session.clip, "el editor recuerda el original abierto")
	editor.session.set_cursor(RATE / 10)
	editor.play()
	check(editor.is_playing() and not editor.hearing_original() and editor.player().current_clip() == editor.session.clip, "Oír: suena lo editado")
	var at := editor.player().position()
	_key(hud, KEY_O)
	check(editor.hearing_original() and editor.player().current_clip() == editor.session.original and absi(editor.player().position() - at) < RATE / 5,
		"tecla O: pasa al original desde el mismo punto (%d → %d)" % [at, editor.player().position()])
	_key(hud, KEY_O)
	check(not editor.hearing_original() and editor.player().current_clip() == editor.session.clip, "O otra vez: vuelve a lo editado")
	editor.stop()
	(editor.find_child("CompareButton", true, false) as Button).pressed.emit()
	check(editor.hearing_original(), "el botón «A/B» sin nada sonando empieza por el original")
	editor.stop()

	# «Probar en el juego» y «Crear variantes…».
	var heard: Array = []
	var catch_audition := func(clip: SoundClip, layer: StringName, meters: float, place: StringName) -> void:
		heard.assign([clip, layer, meters, place])
	editor.audition_requested.connect(catch_audition)
	editor.audition(300.0, &"behind_houses")
	editor.audition_requested.disconnect(catch_audition)
	check(heard.size() == 4 and heard[0] == editor.session.clip and heard[1] == &"main" and is_equal_approx(float(heard[2]), 300.0) and heard[3] == &"behind_houses",
		"«Probar en el juego» avisa el sonido, la capa, 300 m y «detrás de casas»")
	var message := editor.find_child("EditorMessage", true, false) as Label
	check(lab.controller.has_method("audition_clip") or message.text.contains("todavía no está listo"),
		"la interfaz lo pasa al laboratorio (o avisa que todavía no está): %s" % message.text)
	if lab.controller.has_method("audition_clip"):
		check(lab.controller.get("audition_definition") == rifle and lab.controller.last_shot != null and lab.controller.last_shot.audition_place == &"behind_houses",
			"la audición usa la ficha del archivo abierto (%s) y el lugar elegido" % SoundEditorPage._definition_name(rifle))
	check(editor.find_child("VariantsButton", true, false) != null and editor.find_child("AuditionButton", true, false) != null, "botones «Crear variantes…» y «Probar en el juego…»")
	if SoundEditorPage.variant_maker() == null:
		check(not editor.make_variants(3, 0.5, 7) and editor.made_variants.is_empty(), "sin la herramienta de variantes, «Crear» avisa y no hace nada")
	else:
		check(editor.make_variants(3, 0.5, 7), "«Crear variantes» empieza")
		editor.session.wait()
		check(editor.made_variants.size() == 3, "3 variantes hechas (%d)" % editor.made_variants.size())

	# Arrastrar desde Windows sobre una capa de la Biblioteca (Ogg y MP3 pasan a WAV).
	hud.open_page("library")
	for i in 2:
		await tree.process_frame
	var tail_item := library.item_for_layer(rifle, SoundEventDefinition.LAYER_TAIL)
	var area := library.tree().get_item_area_rect(tail_item)
	var point := library.tree().get_global_rect().position + area.get_center()
	check(not hud.handle_dropped_files(PackedStringArray([src.path_join("nota.txt")]), point), "soltar algo que no es sonido avisa y no abre nada")
	var drop := hud.drop_dialog()
	var sources := PackedStringArray([ProjectSettings.globalize_path("res://tests/fixtures/sound/tone_mono.ogg"),
		ProjectSettings.globalize_path("res://tests/fixtures/sound/tone_stereo.mp3")])
	check(hud.handle_dropped_files(sources, point) and drop.visible and drop.selected_definition() == rifle and drop.selected_layer() == SoundEventDefinition.LAYER_TAIL,
		"soltar sobre la capa «Cola» del fusil la propone como destino")
	undo_before = tuning.writer.undo_count(rifle.folder)
	drop.confirm()
	var rifle_tails := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_TAIL)
	check(rifle_tails.size() == 2 and rifle_tails[0].ends_with(".wav") and rifle_tails[1].ends_with(".wav") and rifle.tail_variants.size() == 2,
		"el Ogg y el MP3 quedaron como WAV en la cola (%s)" % ", ".join(rifle_tails))
	var dropped_origin := tuning.writer.read_origin(rifle.folder, rifle_tails[0] if not rifle_tails.is_empty() else "")
	check(str(dropped_origin["fuente"]).contains("convertido a WAV"), "origen.cfg anota la conversión («%s»)" % dropped_origin["fuente"])
	check(tuning.writer.undo_count(rifle.folder) == undo_before + 1 and library.visible_files().has(rifle_tails[0] if not rifle_tails.is_empty() else ""),
		"un solo «Deshacer» y la Biblioteca ya los muestra")
	check(FileAccess.file_exists(sources[0]) and FileAccess.file_exists(sources[1]), "los originales soltados no se tocaron")

	# Papelera: listar, devolver (sin pisar) y deshacer.
	var boom_tail := SoundLibrary.audio_files(boom.folder, SoundEventDefinition.LAYER_TAIL)[0]
	tuning.remove_file(boom, SoundEventDefinition.LAYER_TAIL, boom_tail)
	# Alguien copia a mano otro archivo con el mismo nombre en la capa.
	DirAccess.copy_absolute(ProjectSettings.globalize_path(tone_path), ProjectSettings.globalize_path(boom_tail))
	var hand_copy := FileAccess.get_file_as_bytes(boom_tail)
	hud.open_page("trash")
	await tree.process_frame
	var trash := hud.trash_page()
	var trashed_tail := boom.folder.path_join("_quitados/tail").path_join(boom_tail.get_file())
	var found: Dictionary = {}
	for entry in trash.entries():
		if str(entry["path"]) == trashed_tail:
			found = entry
	check(not found.is_empty() and str(found["reason"]).contains("quitar") and not str(found["removed_at"]).is_empty(),
		"la Papelera lista el archivo quitado con cuándo y por qué (%s, %s)" % [found.get("removed_at", "?"), found.get("reason", "?")])
	check(trash.entries().size() >= 2, "y también el principal reemplazado antes (%d archivos en total)" % trash.entries().size())
	check(trash.select_path(trashed_tail), "se puede elegir en la lista")
	_key(hud, KEY_SPACE)
	check(trash.playing_path() == trashed_tail, "Espacio lo oye")
	var restored := trash.restore_selected()
	check(not restored.is_empty() and restored != boom_tail and restored.get_base_dir() == boom_tail.get_base_dir() and FileAccess.get_file_as_bytes(boom_tail) == hand_copy,
		"«Devolver»: vuelve a la cola con otro nombre (%s) y no pisa el archivo que ya estaba" % restored.get_file())
	check(boom.tail_variants.size() == 2 and str(tuning.writer.read_origin(boom.folder, restored)["fuente"]).begins_with("Video de práctica de tiro"),
		"la ficha viva ya lo usa y su origen viajó con él")
	check(not FileAccess.file_exists(trashed_tail), "ya no está en la papelera")
	trash.undo_last()
	check(not FileAccess.file_exists(restored) and FileAccess.file_exists(boom.folder.path_join("_quitados/tail").path_join(restored.get_file())) and boom.tail_variants.size() == 1,
		"«Deshacer» lo vuelve a la papelera")
	# Devolver sin choque: conserva el nombre.
	var trashed_main_now := ""
	for entry in trash.entries():
		if str(entry["folder"]) == boom.folder and str(entry["sub"]) == "main":
			trashed_main_now = str(entry["path"])
	check(not trashed_main_now.is_empty() and trash.select_path(trashed_main_now), "en la papelera está el archivo principal reemplazado antes")
	var back := trash.restore_selected()
	check(back == boom.folder.path_join("main").path_join(trashed_main_now.get_file()), "sin choque, vuelve con su mismo nombre (%s)" % back.get_file())
	hud.open_page("play")
	lab.controller.close()
	lab.queue_free()
	await tree.process_frame


# --- JUG-207: notas, versiones, filtros, aplicar a varios, escuchar antes, ecualizador, espectro ----------

## Disparo de prueba: ruido que cae, con `level` de pico y `lead_s` de silencio al principio.
func _shot(level: float, seed_value: int, stereo: bool = true, lead_s: float = 0.0, seconds: float = 0.4) -> SoundClip:
	var clip := SoundClip.create(2 if stereo else 1, roundi(seconds * RATE), RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var start := roundi(lead_s * RATE)
	for c in clip.channel_count():
		var values := clip.data[c]
		for i in range(start, values.size()):
			var t := float(i - start) / RATE
			values[i] = rng.randf_range(-1.0, 1.0) * level * (exp(-t / 0.03) * 0.85 + 0.15 * exp(-t / 0.15))
		clip.data[c] = values
	return clip


func _check_jug207() -> void:
	var src := ROOT.path_join("src207")
	DirAccess.make_dir_recursive_absolute(src)
	var normal_path := src.path_join("normal.wav")
	var loud_path := src.path_join("fuerte.wav")
	var quiet_path := src.path_join("bajo.wav")
	SoundWavTools.write_wav(_shot(0.6, 1), normal_path, 16)
	SoundWavTools.write_wav(_shot(1.6, 2), loud_path, 16)
	SoundWavTools.write_wav(_shot(0.08, 3), quiet_path, 16)
	var lab := (load(SCENE_PATH) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = ROOT.path_join("sound207")
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	var hud := lab.hud
	var tuning := hud.tuning
	var editor := hud.editor_page()
	var origin := {"fuente": "Grabación propia", "autor": "", "licencia": "propia"}
	var rifle := tuning.create_definition(lab.controller.find_entry("weapon:rifle_provisional"), normal_path, origin)
	tuning.add_file(rifle, SoundEventDefinition.LAYER_MAIN, loud_path, origin)
	tuning.add_file(rifle, SoundEventDefinition.LAYER_MAIN, quiet_path, origin)
	var mains := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	check(mains.size() == 3, "ficha con 3 disparos: normal, fuerte (satura) y bajo")
	var normal := mains[0]
	var loud := mains[1]
	var quiet := mains[2]
	check(SoundDspBridge.available(&"equalize") and SoundDspBridge.available(&"compute") and SoundDspBridge.available(&"analyze"),
		"SoundDsp, SoundSpectrum y SoundQuality (JUG-208) se encuentran por su ruta")

	# Notas y estrella.
	check(tuning.set_note(rifle, normal, true, "el mejor disparo"), "se guarda estrella y nota")
	var note := tuning.note_of(rifle, normal)
	check(bool(note["star"]) and note["text"] == "el mejor disparo", "se leen de vuelta (%s)" % str(note))
	check(FileAccess.file_exists(rifle.folder.path_join("_versiones/notas.json")) and SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN).size() == 3
		and tuning.all_definitions().size() == 1, "quedan en _versiones/notas.json y la biblioteca no lo toma como sonido")

	# Editor: guardar dos veces → versiones anteriores; la nota sigue al archivo.
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, normal)
	editor.session.wait()
	await tree.process_frame
	editor.session.apply_effect("gain", -2.0)
	editor.save()
	editor.session.wait()
	var saved_1 := editor.session.path
	editor.session.apply_effect("reverse")
	editor.save()
	editor.session.wait()
	await tree.process_frame
	var saved_2 := editor.session.path
	var moved_note := tuning.note_of(rifle, saved_2)
	check(saved_2 != normal and bool(moved_note["star"]) and moved_note["text"] == "el mejor disparo", "al guardar (reemplazo) la estrella y la nota pasan al archivo nuevo (%s)" % saved_2.get_file())
	var history := tuning.file_history(rifle, saved_2)
	check(history.size() == 2 and str(history[0]["path"]).contains("_quitados") and str(history[0]["file"]) == saved_1.get_file()
		and str(history[1]["file"]) == normal.get_file(), "dos versiones anteriores, la más nueva primero (%s)" % ", ".join(history.map(func(h: Dictionary) -> String: return str(h["file"]))))
	var panel := editor.file_panel()
	check(panel.history().size() == 2 and panel.is_starred() and panel.note_text() == "el mejor disparo", "la pestaña «Este archivo» muestra estrella, nota y las 2 versiones")
	editor.listen_version(str(history[1]["path"]))
	check(editor.is_playing() and editor.previewing().contains(normal.get_file()), "«Oír» una versión anterior suena")
	editor.stop()
	editor.session.apply_effect("gain", 1.0)
	check(not editor.revert_to_version(str(history[1]["path"])), "con cambios sin guardar no deja volver a otra versión")
	editor.session.undo()
	var undo_before := tuning.writer.undo_count(rifle.folder)
	check(editor.revert_to_version(str(history[1]["path"])), "«Volver a esta versión» con la más vieja")
	editor.session.wait()
	await tree.process_frame
	var restored := editor.session.path
	var restored_clip := SoundWavTools.read_wav(restored)
	var original_clip := SoundWavTools.read_wav(normal_path)
	check(restored != saved_2 and not FileAccess.file_exists(saved_2) and restored_clip != null and restored_clip.data[0] == original_clip.data[0],
		"la versión vieja volvió a la capa (%s, igual al original) y la de ahora fue a la papelera" % restored.get_file())
	check(tuning.writer.undo_count(rifle.folder) == undo_before + 1 and bool(tuning.note_of(rifle, restored)["star"]), "un solo «Deshacer» y la estrella sigue")
	var history_after := tuning.file_history(rifle, restored)
	check(not history_after.is_empty() and str(history_after[0]["file"]) == saved_2.get_file(), "la de antes queda como su versión anterior")
	tuning.undo_files(rifle)
	check(FileAccess.file_exists(saved_2) and not FileAccess.file_exists(restored), "«Deshacer» lo vuelve a como estaba")

	# Revisión en el Editor: volumen comparado e «Igualar al resto de la capa».
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, quiet)
	editor.session.wait()
	await tree.process_frame
	editor.review_now()
	var difference := editor.layer_difference_db()
	check(not is_nan(difference) and difference < -SoundFileAnalysis.LOUDNESS_WARN_DB, "el disparo bajo está %s respecto de su capa" % SoundFileAnalysis.db_text(difference))
	check(editor.side_tabs().tab_button(&"review").text.begins_with("Revisión ·"), "la pestaña «Revisión» lo marca (%s)" % editor.side_tabs().tab_button(&"review").text)
	var frames := editor.session.clip.frame_count()
	check(editor.match_layer(), "«Igualar al resto de la capa» empieza")
	editor.session.wait()
	editor.review_now()
	check(absf(editor.layer_difference_db()) < 1.0 and editor.session.clip.frame_count() == frames and editor.session.can_undo(),
		"queda a %s de la capa, mismo largo, y se deshace con Ctrl+Z" % SoundFileAnalysis.db_text(editor.layer_difference_db()))
	editor.session.undo()

	# Escuchar antes: no toca el historial.
	var count_before := editor.session.undo_count()
	var clip_before := editor.session.clip
	check(editor.preview_effect("gain"), "«Escuchar antes» de Ganancia empieza")
	editor.session.wait()
	check(editor.is_playing() and editor.previewing().contains("Ganancia") and editor.session.undo_count() == count_before and editor.session.clip == clip_before,
		"suena la versión con el efecto y no cambió el sonido ni el historial")
	check(editor.player().current_clip() != clip_before and absf(editor.player().current_clip().peak() - clip_before.peak() * db_to_linear(3.0)) < 0.01,
		"lo que suena es el sonido con +3 dB")
	editor.stop()
	check(not editor.preview_effect("insert_silence"), "«Insertar silencio» no tiene escuchar antes")

	# Ecualizador.
	editor.eq_panel().set_params(0.0, 0.0, 0.0)
	check(not editor.equalize(true), "con todo en cero el ecualizador avisa y no hace nada")
	editor.eq_panel().set_params(6.0, 0.0, -6.0, 80.0, 0.0)
	check(editor.equalize(false), "ecualizador: «Escuchar antes»")
	editor.session.wait()
	check(editor.is_playing() and editor.session.undo_count() == count_before, "suena sin cambiar el historial")
	editor.stop()
	check(editor.equalize(true), "ecualizador: «Aplicar»")
	editor.session.wait()
	check(editor.session.undo_count() == count_before + 1 and editor.session.clip.frame_count() == frames and editor.session.clip != clip_before
		and editor.session.undo_text().begins_with("Ecualizar"), "cambió el sonido, mismo largo, un paso «%s»" % editor.session.undo_text())
	editor.session.undo()
	# Sin la herramienta: avisa.
	SoundDspBridge.overrides[&"equalize"] = ROOT.path_join("no_existe.gd")
	check(not editor.equalize(true) and (editor.find_child("EditorMessage", true, false) as Label).text.contains("Todavía no está"), "si falta el ecualizador, avisa en español y no cambia nada")
	SoundDspBridge.overrides.clear()

	# Velocidad sin cambiar el tono y tono sin cambiar el largo (en otro hilo).
	editor.tempo_panel().set_speed_percent(50.0)
	check(editor.change_tempo(&"stretch", true), "«Cambiar velocidad sin cambiar el tono» a 50 %")
	editor.session.wait()
	check(absi(editor.session.clip.frame_count() - frames * 2) < RATE / 50, "dura el doble (%d → %d cuadros)" % [frames, editor.session.clip.frame_count()])
	editor.session.undo()
	editor.tempo_panel().set_semitones(5.0)
	check(editor.change_tempo(&"pitch", false), "«Cambiar tono»: escuchar antes")
	editor.session.wait()
	check(editor.is_playing() and editor.session.undo_count() == count_before, "suena sin tocar el historial")
	editor.stop()
	check(editor.change_tempo(&"pitch", true), "«Cambiar tono sin cambiar el largo» +5")
	editor.session.wait()
	check(editor.session.clip.frame_count() == frames and editor.session.undo_count() == count_before + 1, "mismo largo, un paso de «Deshacer»")
	editor.session.undo()
	editor.session.set_selection(0, frames / 2)
	editor.tempo_panel().set_speed_percent(200.0)
	editor.change_tempo(&"stretch", true)
	editor.session.wait()
	check(absi(editor.session.clip.frame_count() - (frames - frames / 4)) < RATE / 50 and editor.session.has_selection(),
		"sobre la selección: solo ese tramo se acorta y queda elegido")
	editor.session.undo()

	# Espectro.
	editor.set_view_spectrum(true)
	editor.wave_view()._process(0.0)
	editor.wave_view().wait_spectrum()
	check(editor.wave_view().spectrum_mode and editor.wave_view().spectrum_texture() != null and editor.wave_view().spectrum_state().is_empty(),
		"vista «Espectro»: calculado en otro hilo (%d × %d)" % [editor.wave_view().spectrum_texture().get_width() if editor.wave_view().spectrum_texture() else 0,
		editor.wave_view().spectrum_texture().get_height() if editor.wave_view().spectrum_texture() else 0])
	editor.session.apply_effect("gain", -1.0)
	check(editor.wave_view().spectrum_texture() == null, "al cambiar el sonido el espectro viejo no se usa")
	editor.wave_view()._process(0.0)
	editor.wave_view().wait_spectrum()
	check(editor.wave_view().spectrum_texture() != null, "y se vuelve a calcular")
	editor.session.undo()
	editor.set_view_spectrum(false)

	# Avisos de calidad: clic lleva el cursor.
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, loud)
	editor.session.wait()
	await tree.process_frame
	editor.review_now()
	var warnings := editor.review_panel().warnings()
	var clipping := -1
	for i in warnings.size():
		if str(warnings[i]["code"]) == "clipping":
			clipping = i
	check(clipping >= 0, "el disparo fuerte tiene el aviso de saturación (%d avisos)" % warnings.size())
	if clipping >= 0:
		editor.review_panel().choose_warning(clipping)
		check(editor.session.cursor == editor.session.clip.seconds_to_frame(float(warnings[clipping]["at_s"])), "clic en el aviso lleva el cursor a %s" % SoundEditorSession.seconds_text(float(warnings[clipping]["at_s"])))
	# La cola empieza en el disparo: su silencio inicial no es un aviso.
	var quality := SoundDspBridge.resolve(&"analyze")
	var late := _shot(0.5, 9, false, 0.2)
	var as_main := SoundFileAnalysis.analyze_clip(late, quality, SoundEventDefinition.LAYER_MAIN)
	var as_tail := SoundFileAnalysis.analyze_clip(late, quality, SoundEventDefinition.LAYER_TAIL)
	var main_codes: Array = (as_main["warnings"] as Array).filter(func(w: Dictionary) -> bool: return str(w["code"]) == "leading_silence" and int(w["severity"]) >= 1)
	var tail_codes: Array = (as_tail["warnings"] as Array).filter(func(w: Dictionary) -> bool: return str(w["code"]) == "leading_silence" and int(w["severity"]) >= 1)
	check(main_codes.size() == 1 and tail_codes.is_empty(), "silencio al principio: aviso en la capa principal, solo dato en la cola")

	# Biblioteca: columnas, filtros, estrella.
	hud.open_page("library")
	var library := hud.library_page()
	library.refresh()
	library.wait()
	library.refresh()
	check(library.analysis.result(loud).get("clipped", 0) > 0 and library.analysis.result(quiet).has("loudness_db"), "la Biblioteca revisó los archivos en otro hilo")
	var quiet_item := library.item_for_path(quiet)
	check(quiet_item != null and quiet_item.get_text(SoundLibraryPage.COL_LOUDNESS).begins_with("−") and quiet_item.get_custom_color(SoundLibraryPage.COL_LOUDNESS) == DevTheme.DANGER,
		"columna «Volumen»: el bajo en rojo (%s)" % (quiet_item.get_text(SoundLibraryPage.COL_LOUDNESS) if quiet_item else "?"))
	var loud_item := library.item_for_path(loud)
	check(loud_item != null and loud_item.get_text(SoundLibraryPage.COL_REVIEW).contains("satura"), "columna «Revisión»: el fuerte satura (%s)" % (loud_item.get_text(SoundLibraryPage.COL_REVIEW) if loud_item else "?"))
	library.set_clipped_only(true)
	check(library.visible_files() == PackedStringArray([loud]), "filtro «Saturados»: solo el fuerte")
	library.set_clipped_only(false)
	library.set_warnings_only(true)
	check(library.visible_files().has(loud) and library.visible_files().has(quiet), "filtro «Con avisos»: el que satura y el que se aparta de la capa (%d)" % library.visible_files().size())
	library.set_warnings_only(false)
	library.set_favorites_only(true)
	check(library.visible_files() == PackedStringArray([saved_2]), "filtro «Favoritos»: el de la estrella")
	library.set_favorites_only(false)
	check(library.toggle_star(quiet) and bool(tuning.note_of(rifle, quiet)["star"]), "clic en la estrella marca favorito")
	check(not library.toggle_star(quiet), "otro clic la quita")
	check(library.set_note(quiet, "muy bajo") and tuning.note_of(rifle, quiet)["text"] == "muy bajo" and library.item_for_path(quiet).get_text(0).contains("muy bajo"), "la nota se guarda y se ve en la lista")

	# Aplicar a varios (en otro hilo), un solo «Deshacer».
	var boom_entry := lab.controller.find_entry("explosion:rgd5")
	var boom := tuning.create_definition(boom_entry, normal_path, origin)
	library.refresh()
	var targets := PackedStringArray([saved_2, loud, quiet])
	check(library.select_paths(targets) == 3 and library.selected_paths().size() == 3, "Ctrl+clic: 3 archivos elegidos")
	library.select_paths(PackedStringArray())
	library.item_for_layer(rifle, SoundEventDefinition.LAYER_MAIN).select(0)
	check(library.selected_paths().size() == 3, "elegir la capa elige sus 3 archivos")
	undo_before = tuning.writer.undo_count(rifle.folder)
	check(library.apply_batch(targets, {"loudness": true, "trim": false, "fade_s": 0.1, "mono": true, "eq": {}}), "«Aplicar a los elegidos»: igualar volumen, fundido y mono")
	library.wait()
	var after := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	var levels: Array[float] = []
	var all_mono := true
	for path in after:
		var made := SoundWavTools.read_wav(path)
		levels.append(SoundVariantMaker.loudness_db(made))
		all_mono = all_mono and not made.is_stereo() and absf(made.data[0][made.frame_count() - 1]) < 0.001
	levels.sort()
	check(after.size() == 3 and not after.has(saved_2) and not after.has(loud) and all_mono, "3 archivos nuevos, en mono y con fundido; los originales a la papelera")
	check(levels.size() == 3 and levels[2] - levels[0] < 1.0, "quedaron con el mismo volumen (diferencia %.2f dB)" % (levels[2] - levels[0] if levels.size() == 3 else -1.0))
	check(tuning.writer.undo_count(rifle.folder) == undo_before + 1, "un solo paso de «Deshacer» en la ficha")
	var starred_now := tuning.writer.favorite_paths(rifle.folder)
	check(starred_now.size() == 1 and starred_now[0] != saved_2, "la estrella pasó al archivo nuevo (%s)" % (starred_now[0].get_file() if not starred_now.is_empty() else "ninguno"))
	library.undo_last_batch()
	check(SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN).size() == 3 and FileAccess.file_exists(loud)
		and FileAccess.file_exists(quiet) and FileAccess.file_exists(saved_2), "«Deshacer lo último» devuelve los 3 originales")
	# Varias fichas a la vez: un «Deshacer lo último» para las dos.
	var boom_main := SoundLibrary.audio_files(boom.folder, SoundEventDefinition.LAYER_MAIN)[0]
	library.refresh()
	library.apply_batch(PackedStringArray([quiet, boom_main]), {"loudness": false, "trim": true, "fade_s": 0.0, "mono": false, "eq": {"low_db": 3.0, "mid_db": 0.0, "high_db": 0.0, "highpass_hz": 0.0, "lowpass_hz": 0.0}})
	library.wait()
	check(not FileAccess.file_exists(quiet) and not FileAccess.file_exists(boom_main), "ecualizar y quitar silencio en 2 fichas")
	library.undo_last_batch()
	check(FileAccess.file_exists(quiet) and FileAccess.file_exists(boom_main), "un «Deshacer lo último» las devuelve en las dos fichas")
	# Igualar al resto de la capa desde la Biblioteca.
	library.refresh()
	library.wait()
	library.select_path(quiet)
	check(library.match_selected_to_layer(), "«Igualar al resto de la capa» con el bajo")
	library.wait()
	var main_files := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	var new_quiet := ""
	for path in main_files:
		if path != loud and path != saved_2:
			new_quiet = path
	library.refresh()
	library.wait()
	var new_difference := library.file_difference_db(new_quiet, main_files)
	check(not new_quiet.is_empty() and absf(new_difference) < 1.5, "quedó a %s de la capa" % SoundFileAnalysis.db_text(new_difference))
	check(tuning.note_of(rifle, new_quiet)["text"] == "muy bajo", "la nota siguió al archivo igualado")
	# Versiones anteriores desde la Biblioteca.
	library.select_path(new_quiet)
	library.ask_history()
	var lib_history := library.history_panel().history()
	check(library.history_dialog().visible and lib_history.size() >= 1, "«Versiones anteriores…» de la Biblioteca (%d)" % lib_history.size())
	var back := library.revert_to_version(str(lib_history[0]["path"])) if not lib_history.is_empty() else ""
	check(not back.is_empty() and FileAccess.file_exists(back) and not FileAccess.file_exists(new_quiet), "«Volver a esta versión» desde la Biblioteca")
	library.history_dialog().hide()
	hud.open_page("play")
	lab.controller.close()
	lab.queue_free()
	await tree.process_frame


# --- JUG-213: revisión guardada, duración, historial de lotes, versiones en la papelera, reemplazar varios --

func _check_jug213() -> void:
	var src := ROOT.path_join("src213")
	DirAccess.make_dir_recursive_absolute(src)
	var a_path := src.path_join("a.wav")
	var b_path := src.path_join("b.wav")
	var c_path := src.path_join("c.wav")
	SoundWavTools.write_wav(_shot(0.6, 11, true, 0.0, 0.4), a_path, 16)
	SoundWavTools.write_wav(_shot(0.3, 12, true, 0.0, 0.4), b_path, 16)
	SoundWavTools.write_wav(_shot(0.5, 13, false, 0.0, 0.25), c_path, 16)
	var lab := (load(SCENE_PATH) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = ROOT.path_join("sound213")
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	var hud := lab.hud
	var tuning := hud.tuning
	var origin := {"fuente": "Grabación propia", "autor": "", "licencia": "propia"}
	var rifle := tuning.create_definition(lab.controller.find_entry("weapon:rifle_provisional"), a_path, origin)
	tuning.add_file(rifle, SoundEventDefinition.LAYER_MAIN, b_path, origin)
	tuning.add_file(rifle, SoundEventDefinition.LAYER_MAIN, c_path, origin)
	var mains := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	check(mains.size() == 3, "ficha de prueba con 3 disparos")

	# 1) Lo revisado queda guardado y solo se mide lo cambiado.
	SoundFileAnalysis.forget("", true)
	hud.open_page("library")
	var library := hud.library_page()
	library.refresh()
	library.wait()
	var cache_path := rifle.folder.path_join("_versiones").path_join(SoundLibraryWriter.REVIEW_FILE)
	var saved := SoundLibraryWriter.read_review_cache(rifle.folder)
	check(FileAccess.file_exists(cache_path) and saved.size() == 3 and saved.has("shot/" + mains[0].get_file()),
		"lo revisado quedó en _versiones/revision.json (%d archivos)" % saved.size())
	check(SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN).size() == 3 and tuning.all_definitions().size() == 1,
		"la biblioteca no toma revision.json como sonido ni como ficha")
	var measured_before := library.analysis.result(mains[1]).duplicate()
	# Como si se cerrara el laboratorio: se olvida todo lo de memoria.
	SoundFileAnalysis.forget("", true)
	var fresh := SoundFileAnalysis.new()
	fresh.threaded = false
	var measured := [0]
	fresh.updated.connect(func() -> void: measured[0] += 1)
	fresh.request(mains)
	check(measured[0] == 0 and fresh.pending_count() == 0 and not fresh.result(mains[1]).is_empty()
		and is_equal_approx(float(fresh.result(mains[1])["loudness_db"]), float(measured_before.get("loudness_db", 0.0))),
		"al volver a abrir no se mide nada: lo guardado vale (%d medidos)" % measured[0])
	# Se cambia un archivo: solo ese se vuelve a medir.
	SoundWavTools.write_wav(_shot(0.9, 14, true, 0.0, 0.6), mains[2], 16)
	SoundFileAnalysis.forget("", true)
	fresh.request(mains)
	check(measured[0] == 1 and absf(float(fresh.result(mains[2]).get("duration", 0.0)) - 0.6) < 0.01,
		"cambió un archivo (fecha y tamaño): solo ese se volvió a medir (%d)" % measured[0])
	check(absf(float(SoundLibraryWriter.read_review_cache(rifle.folder)["shot/" + mains[2].get_file()]["duration"]) - 0.6) < 0.01,
		"y lo guardado se puso al día")

	# 2) Duración de la cabecera, sin decodificar.
	check(absf(SoundFileAnalysis.header_duration(mains[0]) - 0.4) < 0.001 and absf(SoundFileAnalysis.header_duration(mains[2]) - 0.6) < 0.001,
		"WAV: duración de la cabecera (%.3f s y %.3f s)" % [SoundFileAnalysis.header_duration(mains[0]), SoundFileAnalysis.header_duration(mains[2])])
	for fixture in ["res://tests/fixtures/sound/tone_mono.ogg", "res://tests/fixtures/sound/tone_stereo.mp3"]:
		var fixture_path := ProjectSettings.globalize_path(fixture)
		var real := SoundLibraryWriter.load_stream(fixture_path).get_length()
		var header := SoundFileAnalysis.header_duration(fixture_path)
		check(absf(header - real) < 0.03, "%s: duración de la cabecera %.3f s (Godot: %.3f s)" % [fixture.get_extension().to_upper(), header, real])
	check(SoundFileAnalysis.header_duration(src.path_join("no_existe.wav")) < 0.0, "sin archivo: duración desconocida, sin errores")
	library.refresh()
	var row := library.item_for_path(mains[0])
	check(row != null and row.get_text(SoundLibraryPage.COL_FORMAT).contains("0,40 s"), "la Biblioteca muestra la duración (%s)" % (row.get_text(SoundLibraryPage.COL_FORMAT) if row else "?"))

	# 3) Historial de «Deshacer lo último».
	library.wait()
	library.refresh()
	check(library.apply_batch(PackedStringArray([mains[0], mains[1]]), {"loudness": false, "trim": false, "fade_s": 0.05, "mono": false, "eq": {}}), "lote 1: fundido en 2")
	library.wait()
	var after_1 := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	library.refresh()
	check(library.apply_batch(after_1, {"loudness": false, "trim": false, "fade_s": 0.0, "mono": true, "eq": {}}), "lote 2: mono en los 3")
	library.wait()
	check(library.batch_history().size() == 2 and (library.find_child("LibraryUndo", true, false) as Button).text.contains("(2)"),
		"«Deshacer lo último» recuerda 2 lotes (%d)" % library.batch_history().size())
	library.undo_last_batch()
	check(SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN) == after_1 and library.batch_history().size() == 1,
		"el primer «Deshacer lo último» deshace el lote 2")
	library.undo_last_batch()
	var back_files := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	check(back_files.has(mains[0]) and back_files.has(mains[1]) and back_files.has(mains[2]) and back_files.size() == 3 and library.batch_history().is_empty(),
		"el segundo deshace el lote 1: vuelven los originales")
	check(library.undo_last_batch().is_empty(), "sin más lotes, avisa y no hace nada")

	# 4) Versiones viejas de fichas en la Papelera (la ficha viva puede ser otro objeto después de recargar).
	rifle = tuning.definition_in(rifle.folder)
	var original_volume := rifle.volume_db
	var old_version := rifle.duplicate() as SoundEventDefinition
	old_version.volume_db = -21.0
	var trashed_dir := rifle.folder.path_join("_quitados/_versiones")
	DirAccess.make_dir_recursive_absolute(trashed_dir)
	var trashed_version := trashed_dir.path_join("%s_2020-01-02_03-04-05.tres" % rifle.resource_path.get_file().get_basename())
	check(ResourceSaver.save(old_version, trashed_version) == OK, "una versión vieja de la ficha en _quitados/_versiones")
	hud.open_page("trash")
	await tree.process_frame
	var trash := hud.trash_page()
	trash.refresh()
	var version_entry: Dictionary = {}
	for entry in trash.entries():
		if str(entry["path"]) == trashed_version:
			version_entry = entry
	check(str(version_entry.get("kind", "")) == "version" and SoundTrashPage.date_text(version_entry).contains("02/01/2020"),
		"la Papelera la lista como versión de la ficha, con su fecha (%s)" % SoundTrashPage.date_text(version_entry))
	check(trash.version_change_text(version_entry).contains("Volumen"), "dice qué cambiaría (%s)" % trash.version_change_text(version_entry))
	trash.set_kind_filter(SoundTrashPage.SHOW_VERSIONS)
	check(trash.select_path(trashed_version) and (trash.find_child("TrashPlay", true, false) as Button).disabled
		and (trash.find_child("TrashRestore", true, false) as Button).text == "Volver la ficha a esta versión", "elegida: no se oye y el botón dice «Volver la ficha a esta versión»")
	var tree_rows := 0
	var item := (trash.find_child("TrashTree", true, false) as Tree).get_root().get_first_child()
	while item != null:
		tree_rows += 1
		item = item.get_next()
	check(tree_rows == 1, "filtro «Solo versiones de fichas» (%d fila)" % tree_rows)
	var versions_before := tuning.writer.version_files(rifle).size()
	check(not trash.restore_selected().is_empty() and is_equal_approx(tuning.definition_in(rifle.folder).volume_db, -21.0), "«Volver la ficha a esta versión»: la ficha viva tiene -21 dB")
	check(tuning.writer.version_files(rifle).size() == versions_before + 1 and not tuning.is_dirty(tuning.definition_in(rifle.folder)), "la de antes quedó en «Versiones guardadas» y no hay cambios sin guardar")
	trash.undo_last()
	check(is_equal_approx(tuning.definition_in(rifle.folder).volume_db, original_volume), "«Deshacer» la vuelve a como estaba (%.1f dB)" % tuning.definition_in(rifle.folder).volume_db)
	trash.set_kind_filter(SoundTrashPage.SHOW_ALL)

	# 5) Reemplazar varios a la vez, emparejados por orden.
	hud.open_page("library")
	rifle = tuning.definition_in(rifle.folder)
	var layer_files := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	var drops := PackedStringArray([ProjectSettings.globalize_path(c_path), ProjectSettings.globalize_path(a_path)])
	check(hud.ask_import(drops, rifle, SoundEventDefinition.LAYER_MAIN), "soltar 2 archivos abre el diálogo")
	var dialog := hud.drop_dialog()
	dialog.choose(rifle, SoundEventDefinition.LAYER_MAIN, layer_files[1])
	check(dialog.replace_paths() == PackedStringArray([layer_files[1], layer_files[2]]), "con 2 sonidos se reemplazan 2 archivos desde el elegido")
	var summary_text := (dialog.find_child("TargetSummary", true, false) as Label).text
	check(summary_text.contains("a.wav reemplaza a %s" % layer_files[1].get_file()) and summary_text.contains("c.wav reemplaza a %s" % layer_files[2].get_file()),
		"el resumen muestra cada pareja, en orden alfabético (%s)" % summary_text)
	var undo_before := tuning.writer.undo_count(rifle.folder)
	dialog.confirm()
	var now := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	check(now.size() == 3 and now.has(layer_files[0]) and not now.has(layer_files[1]) and not now.has(layer_files[2])
		and FileAccess.file_exists(rifle.folder.path_join("_quitados/shot").path_join(layer_files[1].get_file())), "los 2 reemplazados fueron a la papelera; queda el primero")
	check(tuning.writer.undo_count(rifle.folder) == undo_before + 1, "un solo paso de «Deshacer»")
	tuning.undo_files(rifle)
	check(SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN) == layer_files, "«Deshacer» devuelve los 2")
	# Más sonidos que archivos desde el elegido: los que sobran quedan como nuevos.
	var wavs: Array[AudioStreamWAV] = [SoundWavTools.clip_to_wav(_shot(0.4, 21)), SoundWavTools.clip_to_wav(_shot(0.4, 22))]
	var made := tuning.save_clips(rifle, SoundEventDefinition.LAYER_MAIN, wavs, origin, "prueba", "", PackedStringArray([layer_files[2]]))
	var made_files := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	check(made.size() == 2 and made_files.size() == 4 and not made_files.has(layer_files[2]), "2 sonidos sobre el último: 1 reemplazado y 1 nuevo (%d archivos)" % made_files.size())
	tuning.undo_files(rifle)

	# 6) Ajustar: perillas en pestañas e índice.
	hud.open_page("tune")
	var page := hud.find_child("TunePage", true, false) as SoundTunePage
	page.show_entry(lab.controller.find_entry("weapon:rifle_provisional"))
	await tree.process_frame
	var tabs := page.knob_tabs()
	var expected_tabs: Array[StringName] = [&"basic", &"distance", &"layers", &"burst", &"advanced"]
	check(tabs != null and tabs.page_ids() == expected_tabs, "pestañas Básico, Lejanía, Capas, Firma y ráfaga, Avanzado (%s)" % str(tabs.page_ids() if tabs else []))
	var burst_names := PackedStringArray()
	for child in tabs.page(&"burst").get_children():
		burst_names.append(str(child.name))
	check(burst_names.has("Knob_burst_tail_window_s") and burst_names.has("Knob_burst_tail_fade_ms"),
		"«Ráfaga: ventana» y «Ráfaga: fundido» están en «Firma y ráfaga» (%s)" % ", ".join(burst_names))
	tabs.show_page(&"burst")
	page.rebuild()
	check(page.knob_tabs().current == &"burst", "la pestaña elegida se mantiene al rehacer la página")
	check(page.go_to_section(&"recordings") and page.go_to_section(&"save") and page.go_to_section(&"knobs"), "el índice «Ir a» encuentra sus 3 secciones")
	hud.open_page("play")
	lab.controller.close()
	lab.queue_free()
	await tree.process_frame


func _key(hud: SoundLabHud, code: Key, ctrl: bool = false) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	event.physical_keycode = code
	event.ctrl_pressed = ctrl
	hud._input(event)


func _snapshot_files(dir: String) -> Dictionary:
	var out := {}
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file in DirAccess.get_files_at(dir):
		out[dir.path_join(file)] = FileAccess.get_modified_time(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.merge(_snapshot_files(dir.path_join(sub)))
	return out


func _count_audio(dir: String) -> int:
	var total := 0
	if not DirAccess.dir_exists_absolute(dir):
		return 0
	for file in DirAccess.get_files_at(dir):
		if SoundLibrary.AUDIO_EXTENSIONS.has(file.get_extension().to_lower()):
			total += 1
	for sub in DirAccess.get_directories_at(dir):
		total += _count_audio(dir.path_join(sub))
	return total


## Borra la carpeta de la prueba (solo dentro de user://jug204_editor).
func _wipe(dir: String) -> void:
	if not dir.begins_with(ROOT) or not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	DirAccess.remove_absolute(dir)

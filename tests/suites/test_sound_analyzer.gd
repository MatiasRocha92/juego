extends TestSuite

## JUG-251: el analizador de grabaciones enteras. Arma una grabación sintética de 16 s (disparos cercanos con su
## cola, disparos lejanos opacos con ataque más suave, una voz y un crack seguido de su estampido lejano) y
## comprueba que la corta y clasifica bien; que aprender de correcciones cambia la respuesta; y que lo aprendido
## se guarda y se lee. Sintético: comprueba las reglas, no el acierto con grabaciones reales (eso lo juzga el
## usuario).

const RATE: int = 48000
const SECONDS: float = 16.0
const EXAMPLES_PATH: String = "user://jug251_test_examples.json"

## Qué hay y dónde (s): cercanos, lejanos, la voz (desde, hasta) y el crack con su estampido.
const NEAR_AT: Array[float] = [0.5, 10.0]
const FAR_AT: Array[float] = [4.0]
const VOICE_SPAN: Vector2 = Vector2(7.0, 8.6)
const CRACK_AT: float = 13.0
const CRACK_BOOM_DELAY: float = 0.25


func run() -> void:
	var clip := make_clip()
	check(absf(clip.duration() - SECONDS) < 0.01, "grabación sintética de %.0f s" % SECONDS)
	var analysis := SoundRecordingAnalyzer.analyze(clip)
	print("    análisis: %d trozos en %.1f ms (ruido %.1f dB, pico %.1f dB)" % [analysis.segments.size(), analysis.usec / 1000.0,
		analysis.floor_db, analysis.peak_db])
	for segment in analysis.segments:
		print("      %6.3f–%6.3f s  %-16s %3d %%  golpe %s  rasgos %s" % [float(segment.start) / RATE, float(segment.end) / RATE,
			SoundRecordingAnalyzer.KIND_NAMES[segment.label], roundi(segment.confidence * 100.0), segment.has_onset, _short(segment.features)])

	# Disparos cercanos: un trozo con golpe que empieza ahí, «disparo cercano», y después su cola.
	for at in NEAR_AT:
		var shot := _segment_at(analysis, at, true)
		check(shot != null and shot.label == SoundRecordingAnalyzer.Kind.NEAR_SHOT,
			"a los %.1f s: disparo cercano (%s)" % [at, _describe(shot)])
		check(shot != null and shot.confidence >= 0.6, "a los %.1f s: con confianza (%d %%)" % [at, roundi(shot.confidence * 100.0) if shot != null else -1])
		var tail := _after(analysis, shot)
		check(tail != null and tail.label == SoundRecordingAnalyzer.Kind.TAIL and not tail.has_onset,
			"después del disparo de los %.1f s: su cola/eco (%s)" % [at, _describe(tail)])
		check(tail != null and tail.duration(RATE) > 0.5, "la cola dura más de 0,5 s (%.2f s)" % (tail.duration(RATE) if tail != null else 0.0))
	# Disparo lejano: opaco, con ataque más suave.
	for at in FAR_AT:
		var far := _segment_at(analysis, at, true)
		check(far != null and far.label == SoundRecordingAnalyzer.Kind.FAR_SHOT, "a los %.1f s: disparo lejano (%s)" % [at, _describe(far)])
		check(far != null and far.features[0] > log(3.1) / log(10.0),
			"el lejano tiene ataque más lento que 3 ms (%.1f ms)" % (pow(10.0, far.features[0]) - 0.1 if far != null else -1.0))
	# La voz: «otro».
	var voice_ok := true
	var voice_count := 0
	for segment in analysis.segments:
		var t := float(segment.start) / RATE
		if t >= VOICE_SPAN.x - 0.05 and t < VOICE_SPAN.y:
			voice_count += 1
			voice_ok = voice_ok and segment.label == SoundRecordingAnalyzer.Kind.OTHER
	check(voice_count > 0 and voice_ok, "la voz queda como otro/ruido/voz (%d trozos)" % voice_count)
	# Crack y estampido: el estampido que llega después, opaco, es un disparo lejano.
	var boom := _segment_at(analysis, CRACK_AT + CRACK_BOOM_DELAY, true)
	check(boom != null and boom.label == SoundRecordingAnalyzer.Kind.FAR_SHOT, "el estampido tras el crack: disparo lejano (%s)" % _describe(boom))
	check(boom != null and boom.features[10] > 0.5, "el estampido sabe que antes hubo un golpe mucho más agudo (%.2f)" % (boom.features[10] if boom != null else -1.0))
	# Acierto general sobre lo que se sabe.
	var known := 0
	var right := 0
	for segment in analysis.segments:
		var expected := _expected(analysis, segment)
		if expected < 0:
			continue
		known += 1
		if segment.label == expected:
			right += 1
	check(known >= 9 and float(right) / known >= 0.85, "acierto %d de %d (≥ 85 %%)" % [right, known])
	check(analysis.usec < 3000000, "16 s se analizan en menos de 3 s (%.0f ms)" % (analysis.usec / 1000.0))

	# Aprender: el usuario dice que esos lejanos son «otro» (por ejemplo, golpes de una puerta en su grabación).
	var classifier := SoundSegmentClassifier.new()
	classifier.path = EXAMPLES_PATH
	check(classifier.weight() == 0.0, "sin ejemplos, lo aprendido no pesa")
	for segment in analysis.segments:
		var expected := _expected(analysis, segment)
		if expected < 0:
			continue
		var taught := SoundRecordingAnalyzer.Kind.OTHER if expected == SoundRecordingAnalyzer.Kind.FAR_SHOT else expected
		for i in 4:
			classifier.learn(segment.features, taught, "sintética")
	check(classifier.weight() > 0.5, "con ejemplos de varias clases, lo aprendido pesa (%.2f)" % classifier.weight())
	var changed := SoundRecordingAnalyzer.reclassify(analysis, classifier)
	var far_now := _segment_at(analysis, FAR_AT[0], true)
	check(changed > 0 and far_now != null and far_now.label == SoundRecordingAnalyzer.Kind.OTHER,
		"tras corregir, el lejano pasa a otro (%d cambios, %s)" % [changed, _describe(far_now)])
	var near_now := _segment_at(analysis, NEAR_AT[0], true)
	check(near_now != null and near_now.label == SoundRecordingAnalyzer.Kind.NEAR_SHOT, "el cercano sigue siendo cercano")
	# Un trozo revisado por el usuario no lo cambia el reclasificar.
	near_now.reviewed = true
	near_now.label = SoundRecordingAnalyzer.Kind.TAIL
	SoundRecordingAnalyzer.reclassify(analysis, classifier)
	check(near_now.label == SoundRecordingAnalyzer.Kind.TAIL, "lo revisado a mano no se pisa al volver a proponer")

	# Guardar y leer.
	check(classifier.save() == OK, "lo aprendido se guarda en un archivo")
	var loaded := SoundSegmentClassifier.load_from(EXAMPLES_PATH)
	check(loaded.examples.size() == classifier.examples.size() and loaded.counts() == classifier.counts(),
		"se lee igual (%d ejemplos)" % loaded.examples.size())
	var a := classifier.vote(far_now.features)
	var b := loaded.vote(far_now.features)
	var same := true
	for k in a.size():
		same = same and absf(a[k] - b[k]) < 0.001
	check(same, "vota igual después de leerlo")
	check(FileAccess.file_exists(EXAMPLES_PATH.get_base_dir().path_join(".gdignore")) or EXAMPLES_PATH.begins_with("user://"),
		"la carpeta del archivo no es un recurso del juego")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(EXAMPLES_PATH))
	var empty := SoundSegmentClassifier.load_from("user://no_existe_jug251.json")
	check(empty.examples.is_empty(), "sin archivo: empieza sin ejemplos y sin error")

	# Cortar en otro hilo da lo mismo.
	var task := WorkerThreadPool.add_task(func() -> void: _threaded = SoundRecordingAnalyzer.analyze(clip))
	WorkerThreadPool.wait_for_task_completion(task)
	check(_threaded != null and _threaded.segments.size() == SoundRecordingAnalyzer.analyze(clip).segments.size(),
		"en otro hilo corta igual (%d trozos)" % (_threaded.segments.size() if _threaded != null else -1))


var _threaded: SoundRecordingAnalyzer.Analysis


# --- Grabación sintética ------------------------------------------------------------------------------

static func make_clip() -> SoundClip:
	var count := roundi(SECONDS * RATE)
	var x := PackedFloat32Array()
	x.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 251
	for i in count:
		x[i] = rng.randf_range(-1.0, 1.0) * 0.0004
	for at in NEAR_AT:
		_add_near(x, roundi(at * RATE), rng)
	for at in FAR_AT:
		_add_far(x, roundi(at * RATE), rng)
	_add_voice(x, roundi(VOICE_SPAN.x * RATE), roundi((VOICE_SPAN.y - VOICE_SPAN.x) * RATE))
	_add_crack(x, roundi(CRACK_AT * RATE), rng)
	_add_far(x, roundi((CRACK_AT + CRACK_BOOM_DELAY) * RATE), rng)
	var channels: Array[PackedFloat32Array] = [x]
	return SoundClip.from_channels(channels, RATE)


## Disparo cercano: ruido de todo el espectro con caída de 20 ms y, encima, la cola (ruido más opaco que se apaga
## en ~2,5 s).
static func _add_near(x: PackedFloat32Array, at: int, rng: RandomNumberGenerator) -> void:
	var lp := 0.0
	for i in roundi(2.6 * RATE):
		if at + i >= x.size():
			break
		var t := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.15
		x[at + i] += n * 0.9 * exp(-t / 0.02) + lp * 0.12 * exp(-t / 0.5) * minf(t / 0.01, 1.0)


## Disparo lejano: ruido muy opaco (dos filtros de graves), subida de 12 ms, caída de 120 ms y su eco largo.
static func _add_far(x: PackedFloat32Array, at: int, rng: RandomNumberGenerator) -> void:
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for i in roundi(2.0 * RATE):
		if at + i >= x.size():
			break
		var t := float(i) / RATE
		var n := rng.randf_range(-1.0, 1.0)
		a += (n - a) * 0.08
		b += (a - b) * 0.08
		c += (n - c) * 0.05
		x[at + i] += b * 1.6 * minf(t / 0.012, 1.0) * exp(-t / 0.12) + c * 0.05 * exp(-t / 0.6) * minf(t / 0.03, 1.0)


## Voz: tono de 140 Hz con armónicos y sílabas a 5 por segundo que no bajan a cero.
static func _add_voice(x: PackedFloat32Array, at: int, length: int) -> void:
	for i in length:
		if at + i >= x.size():
			break
		var t := float(i) / RATE
		var syllable := 0.35 + 0.65 * pow(sin(PI * 5.0 * t), 2.0)
		var fade := minf(minf(t / 0.08, 1.0), minf(float(length - i) / RATE / 0.08, 1.0))
		var v := 0.0
		for h in range(1, 9):
			var formant := exp(-pow((140.0 * h - 700.0) / 400.0, 2.0)) + 0.3
			v += sin(TAU * 140.0 * h * t) * formant / h
		x[at + i] += v * 0.08 * syllable * fade


## Crack de la bala: chasquido muy agudo de 3 ms.
static func _add_crack(x: PackedFloat32Array, at: int, rng: RandomNumberGenerator) -> void:
	for i in roundi(0.01 * RATE):
		if at + i >= x.size():
			break
		var t := float(i) / RATE
		x[at + i] += rng.randf_range(-1.0, 1.0) * 0.7 * exp(-t / 0.0015)


# --- Ayudas -------------------------------------------------------------------------------------------

## El trozo (con golpe propio o no) que empieza a menos de 30 ms de `at`.
static func _segment_at(analysis: SoundRecordingAnalyzer.Analysis, at: float, onset: bool) -> SoundRecordingAnalyzer.Segment:
	for segment in analysis.segments:
		if segment.has_onset == onset and absf(float(segment.start) / RATE - at) < 0.03:
			return segment
	return null


static func _after(analysis: SoundRecordingAnalyzer.Analysis, segment: SoundRecordingAnalyzer.Segment) -> SoundRecordingAnalyzer.Segment:
	if segment == null:
		return null
	var i := analysis.segments.find(segment)
	return analysis.segments[i + 1] if i >= 0 and i + 1 < analysis.segments.size() else null


## Lo que debería ser cada trozo según cómo se armó la grabación (-1 si no se sabe).
static func _expected(analysis: SoundRecordingAnalyzer.Analysis, segment: SoundRecordingAnalyzer.Segment) -> int:
	var t := float(segment.start) / RATE
	if t >= VOICE_SPAN.x - 0.05 and t < VOICE_SPAN.y:
		return SoundRecordingAnalyzer.Kind.OTHER
	if not segment.has_onset:
		return SoundRecordingAnalyzer.Kind.TAIL if segment.parent >= 0 else -1
	for at in NEAR_AT:
		if absf(t - at) < 0.03:
			return SoundRecordingAnalyzer.Kind.NEAR_SHOT
	for at in FAR_AT:
		if absf(t - at) < 0.03:
			return SoundRecordingAnalyzer.Kind.FAR_SHOT
	if absf(t - CRACK_AT - CRACK_BOOM_DELAY) < 0.03:
		return SoundRecordingAnalyzer.Kind.FAR_SHOT
	return -1


static func _describe(segment: SoundRecordingAnalyzer.Segment) -> String:
	if segment == null:
		return "no hay trozo"
	return "%s, %d %%" % [SoundRecordingAnalyzer.KIND_NAMES[segment.label], roundi(segment.confidence * 100.0)]


static func _short(features: PackedFloat32Array) -> String:
	var parts := PackedStringArray()
	for v in features:
		parts.append("%.2f" % v)
	return "[" + ", ".join(parts) + "]"

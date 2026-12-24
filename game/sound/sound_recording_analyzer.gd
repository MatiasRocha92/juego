class_name SoundRecordingAnalyzer
extends RefCounted

## JUG-251: analizador de grabaciones enteras (un video de combate, un wartape). Corta la grabación en trozos y
## propone qué es cada uno: «disparo cercano», «cola/eco», «disparo lejano» u «otro/ruido/voz», con su confianza.
##
## Qué hace de verdad (sin magia y sin modelos externos):
## 1. Mide la grabación en ventanas de 5 ms: energía, energía de los cambios rápidos (agudos) y energía de los graves.
## 2. Busca los golpes (el arranque de cada disparo) con SoundHitDetector, el mismo de «Cortar ráfaga».
## 3. Cada golpe da un trozo «directo» (hasta que bajó 18 dB o 0,18 s) y, si después sigue sonando por encima del
##    ruido de fondo, un trozo «lo que sigue» (la cola). Lo que suena sin golpe (voces, motores, viento) queda en
##    trozos aparte.
## 4. De cada trozo saca rasgos: cuánto tarda en subir (ataque), cuánto subió respecto de lo anterior, proporción de
##    agudos, de graves, cuánto baja por segundo, cuán pareja es esa bajada, largo, nivel sobre el ruido, distancia al
##    trozo anterior, si tiene golpe propio y si el golpe anterior fue mucho más agudo (crack y después estampido).
## 5. Unas reglas calibradas con esos rasgos dan una propuesta; SoundSegmentClassifier la mezcla con lo que aprendió
##    de las correcciones del usuario (vecinos más cercanos).
## Límites: no reconoce armas ni distancias exactas; disparos encimados cuentan como uno; con mucho ruido, música o
## compresión fuerte se equivoca más. Es una ayuda para cortar rápido, no un juez: el usuario revisa.
##
## Cálculo puro (sin nodos): se puede correr en otro hilo.

enum Kind { NEAR_SHOT, TAIL, FAR_SHOT, OTHER }
const KIND_KEYS: PackedStringArray = ["near", "tail", "far", "other"]
const KIND_NAMES: PackedStringArray = ["disparo cercano", "cola/eco", "disparo lejano", "otro/ruido/voz"]
## Capa de la ficha donde va cada clase al guardarla (0 = no se guarda como capa de un disparo).
const KIND_LAYERS: Array[int] = [SoundEventDefinition.LAYER_MAIN, SoundEventDefinition.LAYER_TAIL, SoundEventDefinition.LAYER_FAR, 0]
const FEATURE_NAMES: PackedStringArray = ["ataque_ms_log", "subida_db", "agudos_log", "graves", "bajada_db_s_log",
	"largo_ms_log", "sobre_ruido_db", "pausa_previa_s", "tiene_golpe", "irregularidad_db", "golpe_previo_mas_agudo"]

const WINDOW_S: float = 0.005
## Sensibilidad por defecto: golpes hasta 45 dB por debajo del más fuerte del archivo.
const DEFAULT_SENSITIVITY_DB: float = -45.0
## Cuánto tiene que subir un golpe en 20 ms (dB) para contar.
const HIT_RISE_DB: float = 9.0
const HIT_MIN_GAP_S: float = 0.06
## Un golpe tiene que sobresalir esto del ruido de fondo (dB).
const HIT_OVER_FLOOR_DB: float = 12.0
## Trozo directo: termina al bajar esto respecto de su pico (dB) o a lo sumo en DIRECT_MAX_S.
const DIRECT_DROP_DB: float = 18.0
const DIRECT_MIN_S: float = 0.02
const DIRECT_MAX_S: float = 0.18
## «Lo que sigue» termina cuando baja a esto sobre el ruido de fondo (dB) durante 30 ms; largo mínimo y máximo.
const TAIL_FLOOR_DB: float = 6.0
const TAIL_MIN_S: float = 0.08
const TAIL_MAX_S: float = 4.0
## Sonidos sin golpe: lo que pasa esto sobre el ruido (dB) al menos SOUND_MIN_S; se parten cada SOUND_MAX_S.
const SOUND_OVER_FLOOR_DB: float = 10.0
const SOUND_MIN_S: float = 0.15
const SOUND_MAX_S: float = 2.0
## Graves: corte del filtro (Hz).
const LOW_HZ: float = 300.0
## Ventana para medir el ataque con detalle (s) y su paso (s).
const ATTACK_SPAN_S: float = 0.08
const ATTACK_STEP_S: float = 0.0005
## JUG-252: largo mínimo (s) de un trozo al moverle los bordes a mano.
const MIN_MANUAL_S: float = 0.01


## Un trozo de la grabación.
class Segment:
	extends RefCounted
	## Cuadros [start, end) en la grabación.
	var start: int = 0
	var end: int = 0
	## Lo que propone el analizador, su confianza (0–1) y las probabilidades por clase.
	var proposed: int = Kind.OTHER
	var confidence: float = 0.0
	var probabilities := PackedFloat32Array([0.0, 0.0, 0.0, 1.0])
	## La etiqueta final (la propuesta o la que eligió el usuario) y si el usuario la revisó.
	var label: int = Kind.OTHER
	var reviewed: bool = false
	var features := PackedFloat32Array()
	## Si empieza con un golpe propio y, si es «lo que sigue», el índice del trozo del golpe.
	var has_onset: bool = false
	var parent: int = -1

	func duration(rate: int) -> float:
		return float(end - start) / maxf(rate, 1)


## Resultado del análisis.
class Analysis:
	extends RefCounted
	var segments: Array[Segment] = []
	var rate: int = 48000
	var frames: int = 0
	## Ruido de fondo y pico del archivo (dB de la envolvente RMS de 5 ms).
	var floor_db: float = -90.0
	var peak_db: float = -90.0
	var usec: int = 0
	## JUG-252: medidas guardadas para volver a sacar los rasgos de un trozo al moverle los bordes a mano.
	var mono := PackedFloat32Array()
	var measures: Dictionary = {}
	var window: int = 0

	func count_of(kind: int) -> int:
		var n := 0
		for segment in segments:
			if segment.label == kind:
				n += 1
		return n


## Analiza `clip`. `sensitivity_db`: golpes hasta tantos dB bajo el más fuerte. `classifier`: lo aprendido (null:
## solo reglas).
static func analyze(clip: SoundClip, sensitivity_db: float = DEFAULT_SENSITIVITY_DB,
		classifier: SoundSegmentClassifier = null) -> Analysis:
	var t0 := Time.get_ticks_usec()
	var result := Analysis.new()
	if clip == null or clip.is_empty():
		return result
	result.rate = clip.rate
	result.frames = clip.frame_count()
	var x := _mono(clip)
	var window := maxi(roundi(WINDOW_S * clip.rate), 16)
	var measures := _windows(x, window, clip.rate)
	var env_db: PackedFloat32Array = measures["env_db"]
	result.floor_db = _percentile(env_db, 0.1)
	var top := -200.0
	for v in env_db:
		top = maxf(top, v)
	result.peak_db = top
	var hits := SoundHitDetector.detect(clip, sensitivity_db, HIT_MIN_GAP_S, HIT_RISE_DB)
	var segments: Array[Segment] = []
	var covered := PackedByteArray()
	covered.resize(env_db.size())
	for i in hits.size():
		var onset := hits[i]
		var w0 := onset / window
		if w0 >= env_db.size():
			continue
		var w_peak := w0
		for w in range(w0, mini(w0 + roundi(0.03 / WINDOW_S) + 1, env_db.size())):
			if env_db[w] > env_db[w_peak]:
				w_peak = w
		if env_db[w_peak] < result.floor_db + HIT_OVER_FLOOR_DB:
			continue
		var limit := result.frames if i + 1 >= hits.size() else hits[i + 1]
		var w_limit := mini(ceili(float(limit) / window), env_db.size())
		var w_end := mini(w0 + roundi(DIRECT_MAX_S / WINDOW_S), w_limit)
		for w in range(w_peak + 1, w_end):
			if env_db[w] < env_db[w_peak] - DIRECT_DROP_DB:
				w_end = w
				break
		w_end = maxi(w_end, mini(w0 + roundi(DIRECT_MIN_S / WINDOW_S), w_limit))
		var direct := Segment.new()
		direct.start = onset
		direct.end = mini(w_end * window, limit)
		direct.has_onset = true
		segments.append(direct)
		var direct_index := segments.size() - 1
		_cover(covered, w0, w_end)
		# Lo que sigue: hasta que baja cerca del ruido durante 30 ms, o el golpe siguiente.
		var quiet := 0
		var need := maxi(roundi(0.03 / WINDOW_S), 1)
		var w_tail_end := mini(w_end + roundi(TAIL_MAX_S / WINDOW_S), w_limit)
		var w := w_end
		while w < w_tail_end:
			if env_db[w] < result.floor_db + TAIL_FLOOR_DB:
				quiet += 1
				if quiet >= need:
					w = w - quiet + 1
					break
			else:
				quiet = 0
			w += 1
		w = mini(w, w_tail_end)
		if float(w - w_end) * WINDOW_S >= TAIL_MIN_S:
			var tail := Segment.new()
			tail.start = direct.end
			tail.end = mini(w * window, limit)
			tail.parent = direct_index
			segments.append(tail)
			_cover(covered, w_end, w)
	# Lo que suena sin golpe propio.
	var run_start := -1
	for w in env_db.size() + 1:
		var active := w < env_db.size() and covered[w] == 0 and env_db[w] >= result.floor_db + SOUND_OVER_FLOOR_DB
		if active and run_start < 0:
			run_start = w
		elif not active and run_start >= 0:
			var length := w - run_start
			if float(length) * WINDOW_S >= SOUND_MIN_S:
				var step := maxi(roundi(SOUND_MAX_S / WINDOW_S), 1)
				var a := run_start
				while a < w:
					var b := mini(a + step, w)
					if float(b - a) * WINDOW_S >= SOUND_MIN_S or a == run_start:
						var other := Segment.new()
						other.start = a * window
						other.end = mini(b * window, result.frames)
						segments.append(other)
					a = b
			run_start = -1
	segments.sort_custom(func(p: Segment, q: Segment) -> bool: return p.start < q.start)
	# Los índices de «parent» cambian al ordenar: se rehacen por posición.
	for i in segments.size():
		segments[i].parent = -1
		if not segments[i].has_onset and i > 0 and segments[i - 1].has_onset and segments[i - 1].end == segments[i].start:
			segments[i].parent = i - 1
	for i in segments.size():
		segments[i].features = features_of(segments, i, x, measures, window, result)
	for segment in segments:
		var probs := rule_probabilities(segment.features)
		if classifier != null:
			probs = classifier.blend(segment.features, probs)
		_apply(segment, probs)
	result.segments = segments
	result.mono = x
	result.measures = measures
	result.window = window
	result.usec = Time.get_ticks_usec() - t0
	return result


## JUG-252: el usuario mueve los bordes del trozo `index` a mano (cuadros [start, end)). Un borde pegado al trozo
## vecino (el corte entre el golpe y su cola) lo arrastra con él; si no, no puede pisar al vecino. Largo mínimo:
## MIN_MANUAL_S. Vuelve a sacar los rasgos de los trozos que cambiaron y, si no están revisados, vuelve a proponer
## qué son. Devuelve si cambió algo.
static func set_bounds(analysis: Analysis, index: int, start: int, end: int, classifier: SoundSegmentClassifier = null) -> bool:
	if analysis == null or index < 0 or index >= analysis.segments.size():
		return false
	var segments := analysis.segments
	var segment := segments[index]
	var min_len := maxi(roundi(MIN_MANUAL_S * analysis.rate), 1)
	var prev: Segment = segments[index - 1] if index > 0 else null
	var next: Segment = segments[index + 1] if index + 1 < segments.size() else null
	var low := 0
	if prev != null:
		# Pegado: el vecino puede achicarse hasta su largo mínimo; separado: no se lo pisa.
		low = prev.start + min_len if prev.end == segment.start else prev.end
	var high := analysis.frames
	if next != null:
		high = next.end - min_len if next.start == segment.end else next.start
	var new_start := clampi(start, low, maxi(segment.end - min_len, low))
	var new_end := clampi(end, mini(new_start + min_len, high), high)
	if new_start == segment.start and new_end == segment.end:
		return false
	var changed: Array[int] = [index]
	if prev != null and prev.end == segment.start:
		prev.end = new_start
		changed.append(index - 1)
	if next != null and next.start == segment.end:
		next.start = new_end
		changed.append(index + 1)
	segment.start = new_start
	segment.end = new_end
	if analysis.mono.is_empty() or analysis.measures.is_empty() or analysis.window <= 0:
		return true
	changed.sort()
	for i in changed:
		segments[i].features = features_of(segments, i, analysis.mono, analysis.measures, analysis.window, analysis)
		var probs := rule_probabilities(segments[i].features)
		if classifier != null:
			probs = classifier.blend(segments[i].features, probs)
		_apply(segments[i], probs)
	return true


## Vuelve a proponer con lo aprendido (después de corregir): los revisados por el usuario no cambian.
static func reclassify(analysis: Analysis, classifier: SoundSegmentClassifier) -> int:
	var changed := 0
	for segment in analysis.segments:
		var probs := rule_probabilities(segment.features)
		if classifier != null:
			probs = classifier.blend(segment.features, probs)
		var before := segment.proposed
		_apply(segment, probs)
		if segment.proposed != before:
			changed += 1
	return changed


static func _apply(segment: Segment, probs: PackedFloat32Array) -> void:
	var best := 0
	for k in probs.size():
		if probs[k] > probs[best]:
			best = k
	segment.probabilities = probs
	segment.proposed = best
	segment.confidence = probs[best]
	if not segment.reviewed:
		segment.label = best


## Probabilidades por clase según las reglas (suma 1). Ver FEATURE_NAMES para el orden de los rasgos.
static func rule_probabilities(f: PackedFloat32Array) -> PackedFloat32Array:
	var attack_ms := pow(10.0, f[0]) - 0.1
	var bright := f[2]
	var decay := pow(10.0, f[4]) - 1.0
	var over := f[6]
	var gap := f[7]
	var onset := f[8] > 0.5
	var rough := f[9]
	var rise := f[1]
	var crack_before := f[10]
	var p := PackedFloat32Array([0.02, 0.02, 0.02, 0.02])
	if onset:
		var sharp := _soft(-attack_ms, -3.0, 1.0)
		var brilliant := _soft(bright, -1.3, 0.2)
		var decays := _soft(decay, 25.0, 8.0)
		# Un disparo sube de golpe más de ~10 dB sobre lo que sonaba y llega a su pico en menos de ~40 ms; las
		# sílabas de una voz o un motor que acelera suben menos o más despacio.
		var jumps := _soft(rise, 10.0, 2.5) * _soft(-attack_ms, -40.0, 8.0)
		var shot := decays * jumps
		var near := sharp * brilliant * shot
		var far := (1.0 - sharp * brilliant) * shot
		# Un golpe opaco poco después de uno mucho más agudo: el estampido lejano que llega tras el crack.
		far += 0.3 * _soft(crack_before, 0.5, 0.15) * shot
		p[Kind.NEAR_SHOT] += near
		p[Kind.FAR_SHOT] += far
		p[Kind.OTHER] += (1.0 - shot) * 0.9 + 0.05 * _soft(-over, -15.0, 3.0)
	else:
		var decays := _soft(decay, 4.0, 1.5)
		var follows := _soft(-gap, -0.06, 0.02)
		var smooth := _soft(-rough, -4.0, 1.0)
		var tail := decays * follows * smooth
		p[Kind.TAIL] += tail
		p[Kind.OTHER] += 1.0 - tail
	var total := 0.0
	for v in p:
		total += v
	for k in p.size():
		p[k] /= total
	return p


## Rasgos del trozo `index` (ver FEATURE_NAMES).
static func features_of(segments: Array[Segment], index: int, x: PackedFloat32Array, measures: Dictionary, window: int,
		analysis: Analysis) -> PackedFloat32Array:
	var segment := segments[index]
	var env_db: PackedFloat32Array = measures["env_db"]
	var energy: PackedFloat32Array = measures["energy"]
	var diff: PackedFloat32Array = measures["diff"]
	var low: PackedFloat32Array = measures["low"]
	var rate := analysis.rate
	var w0 := clampi(segment.start / window, 0, env_db.size() - 1)
	var w1 := clampi(ceili(float(segment.end) / window), w0 + 1, env_db.size())
	# Ataque (ms, 10 % → 90 % de la envolvente fina) en los primeros 80 ms.
	var attack_ms := _attack_ms(x, segment.start, mini(segment.end, segment.start + roundi(ATTACK_SPAN_S * rate)), rate)
	# Subida: pico de los primeros 30 ms contra lo más alto de los 30 ms anteriores.
	var head := mini(w0 + roundi(0.03 / WINDOW_S), w1)
	var peak := -200.0
	var w_peak := w0
	for w in range(w0, maxi(head, w0 + 1)):
		if env_db[w] > peak:
			peak = env_db[w]
			w_peak = w
	var before := analysis.floor_db
	for w in range(maxi(w0 - roundi(0.03 / WINDOW_S), 0), w0):
		before = maxf(before, env_db[w])
	var rise := clampf(peak - before, -30.0, 60.0)
	# Agudos y graves en los primeros 40 ms.
	var span_end := mini(w0 + roundi(0.04 / WINDOW_S), w1)
	var e := 0.0
	var d := 0.0
	var l := 0.0
	for w in range(w0, maxi(span_end, w0 + 1)):
		e += energy[w]
		d += diff[w]
		l += low[w]
	var bright := log(d / maxf(e, 1e-12) + 1e-6) / log(10.0)
	var low_share := clampf(l / maxf(e, 1e-12), 0.0, 1.0)
	# Bajada: recta por la envolvente en dB desde el pico (hasta 1 s) y cuán lejos de la recta queda (irregularidad).
	var fit := _fit(env_db, w_peak, mini(w1, w_peak + roundi(1.0 / WINDOW_S)))
	var decay := maxf(-fit.x, 0.0)
	var length_ms := maxf(float(segment.end - segment.start) / rate * 1000.0, 1.0)
	var over := peak - analysis.floor_db
	var gap := 2.0
	if index > 0:
		gap = clampf(float(segment.start - segments[index - 1].end) / rate, 0.0, 2.0)
	# Golpe anterior (hasta 0,8 s antes) mucho más agudo que este.
	var crack_before := 0.0
	if segment.has_onset:
		for j in range(index - 1, -1, -1):
			var other := segments[j]
			if float(segment.start - other.start) / rate > 0.8:
				break
			if other.has_onset and other.features.size() == FEATURE_NAMES.size():
				crack_before = clampf(other.features[2] - bright, 0.0, 3.0)
				break
	return PackedFloat32Array([log(attack_ms + 0.1) / log(10.0), rise, bright, low_share, log(decay + 1.0) / log(10.0),
		log(length_ms) / log(10.0), over, gap, 1.0 if segment.has_onset else 0.0, fit.y, crack_before])


# --- Medidas ------------------------------------------------------------------------------------------

static func _mono(clip: SoundClip) -> PackedFloat32Array:
	if clip.channel_count() == 1:
		return clip.data[0]
	var out := PackedFloat32Array()
	out.resize(clip.frame_count())
	var scale := 1.0 / clip.channel_count()
	for values in clip.data:
		for i in out.size():
			out[i] += values[i] * scale
	return out


## Por ventana: energía media, energía de la diferencia (agudos), energía bajo LOW_HZ y envolvente RMS en dB.
static func _windows(x: PackedFloat32Array, window: int, rate: int) -> Dictionary:
	var count := ceili(float(x.size()) / window)
	var energy := PackedFloat32Array()
	var diff := PackedFloat32Array()
	var low := PackedFloat32Array()
	var env_db := PackedFloat32Array()
	energy.resize(count)
	diff.resize(count)
	low.resize(count)
	env_db.resize(count)
	var a := 1.0 - exp(-TAU * LOW_HZ / rate)
	var lp := 0.0
	var prev := 0.0
	var n := x.size()
	for w in count:
		var from := w * window
		var to := mini(from + window, n)
		var se := 0.0
		var sd := 0.0
		var sl := 0.0
		for i in range(from, to):
			var v := x[i]
			var dv := v - prev
			prev = v
			lp += (v - lp) * a
			se += v * v
			sd += dv * dv
			sl += lp * lp
		var size := float(maxi(to - from, 1))
		energy[w] = se / size
		diff[w] = sd / size
		low[w] = sl / size
		env_db[w] = 10.0 * log(maxf(se / size, 1e-12)) / log(10.0)
	return {"energy": energy, "diff": diff, "low": low, "env_db": env_db}


## Ataque en ms: envolvente de picos en pasos de 0,5 ms; del 10 % al 90 % de su máximo.
static func _attack_ms(x: PackedFloat32Array, from: int, to: int, rate: int) -> float:
	var step := maxi(roundi(ATTACK_STEP_S * rate), 1)
	var env := PackedFloat32Array()
	var i := from
	while i < to:
		var top := 0.0
		for k in range(i, mini(i + step, to)):
			top = maxf(top, absf(x[k]))
		env.append(top)
		i += step
	if env.is_empty():
		return 0.0
	var peak_at := 0
	for k in env.size():
		if env[k] > env[peak_at]:
			peak_at = k
	var top := env[peak_at]
	if top <= 0.0:
		return 0.0
	var low_at := 0
	for k in range(peak_at + 1):
		if env[k] >= top * 0.1:
			low_at = k
			break
	var high_at := peak_at
	for k in range(low_at, peak_at + 1):
		if env[k] >= top * 0.9:
			high_at = k
			break
	return float(high_at - low_at) * ATTACK_STEP_S * 1000.0


## Recta por mínimos cuadrados de `values[from, to)` en dB por segundo: (pendiente, desvío medio en dB).
static func _fit(values: PackedFloat32Array, from: int, to: int) -> Vector2:
	var n := to - from
	if n < 3:
		return Vector2(0.0, 0.0)
	var sx := 0.0
	var sy := 0.0
	var sxx := 0.0
	var sxy := 0.0
	for k in n:
		var t := k * WINDOW_S
		var y := values[from + k]
		sx += t
		sy += y
		sxx += t * t
		sxy += t * y
	var den := n * sxx - sx * sx
	if absf(den) < 1e-12:
		return Vector2(0.0, 0.0)
	var slope := (n * sxy - sx * sy) / den
	var icept := (sy - slope * sx) / n
	var dev := 0.0
	for k in n:
		dev += absf(values[from + k] - (icept + slope * k * WINDOW_S))
	return Vector2(slope, dev / n)


static func _percentile(values: PackedFloat32Array, share: float) -> float:
	if values.is_empty():
		return -90.0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[clampi(roundi(share * (sorted.size() - 1)), 0, sorted.size() - 1)]


static func _cover(covered: PackedByteArray, from: int, to: int) -> void:
	for w in range(maxi(from, 0), mini(to, covered.size())):
		covered[w] = 1


static func _soft(value: float, center: float, width: float) -> float:
	return 1.0 / (1.0 + exp(-(value - center) / maxf(width, 1e-6)))

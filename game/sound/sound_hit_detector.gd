class_name SoundHitDetector
extends RefCounted

## JUG-204: «Cortar ráfaga en disparos». Busca los golpes (el arranque de cada disparo) en una grabación
## de varios disparos seguidos, para guardar cada uno como una variante distinta de la ficha.
## Cómo: envolvente de picos en ventanas de 5 ms (de todos los canales). Hay golpe donde la envolvente
## pasa el umbral (dB respecto del pico de todo el archivo) **y** sube de golpe respecto de lo más bajo
## de los 20 ms anteriores (al menos `rise_db`): así un disparo que llega encima de la cola del anterior
## también cuenta, y la cola sola no. Dos golpes nunca están más cerca que la separación mínima.
## El cuadro exacto es la primera muestra fuerte del arranque, con 1 ms de margen antes.

const WINDOW_S: float = 0.005
const LOOK_BACK_S: float = 0.02
## Cuánto tiene que subir la envolvente para contar como golpe (dB).
const RISE_DB: float = 6.0
## Margen antes del arranque (s): no se corta el ataque.
const PRE_ROLL_S: float = 0.001
## «Sin la cola»: el trozo termina cuando el golpe bajó esto respecto de su pico (dB).
const TAIL_CUT_DB: float = -30.0
const DEFAULT_THRESHOLD_DB: float = -20.0
const DEFAULT_MIN_GAP_S: float = 0.06
const MIN_GAP_LIMITS: Vector2 = Vector2(0.02, 2.0)


## Pico por ventana de `window` cuadros (todos los canales).
static func envelope(clip: SoundClip, window: int) -> PackedFloat32Array:
	var frames := clip.frame_count()
	var count := ceili(float(frames) / float(window))
	var out := PackedFloat32Array()
	out.resize(count)
	for values in clip.data:
		for w in count:
			var top := out[w]
			var end := mini((w + 1) * window, frames)
			for i in range(w * window, end):
				var v := absf(values[i])
				if v > top:
					top = v
			out[w] = top
	return out


## Cuadros donde arranca cada golpe, en orden.
static func detect(clip: SoundClip, threshold_db: float = DEFAULT_THRESHOLD_DB, min_gap_s: float = DEFAULT_MIN_GAP_S,
		rise_db: float = RISE_DB) -> PackedInt32Array:
	var hits := PackedInt32Array()
	if clip == null or clip.is_empty():
		return hits
	var window := maxi(roundi(WINDOW_S * clip.rate), 16)
	var env := envelope(clip, window)
	var top := 0.0
	for v in env:
		top = maxf(top, v)
	if top <= 0.0:
		return hits
	var threshold := top * db_to_linear(threshold_db)
	var rise := db_to_linear(rise_db)
	var back := maxi(roundi(LOOK_BACK_S / WINDOW_S), 1)
	var gap := maxi(roundi(clampf(min_gap_s, MIN_GAP_LIMITS.x, MIN_GAP_LIMITS.y) * clip.rate), 1)
	var last := -gap
	for w in env.size():
		var level := env[w]
		if level < threshold:
			continue
		var base := INF
		for k in range(maxi(w - back, 0), w):
			base = minf(base, env[k])
		if base == INF:
			base = 0.0
		if level < base * rise:
			continue
		var onset := _onset(clip, maxi(w - 1, 0) * window, mini((w + 1) * window, clip.frame_count()), maxf(threshold * 0.5, base * 1.5))
		onset = maxi(onset - roundi(PRE_ROLL_S * clip.rate), 0)
		if onset - last < gap:
			continue
		hits.append(onset)
		last = onset
	return hits


## Tramos [inicio, fin) de cada trozo. Con la cola, cada trozo va hasta el golpe siguiente (el último,
## hasta el final). Sin la cola, termina cuando el golpe bajó TAIL_CUT_DB respecto de su pico (o en el
## golpe siguiente, si llega antes).
static func segments(clip: SoundClip, hits: PackedInt32Array, with_tail: bool = true) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if clip == null:
		return out
	var sorted := hits.duplicate()
	sorted.sort()
	var window := maxi(roundi(WINDOW_S * clip.rate), 16)
	for i in sorted.size():
		var start := clampi(sorted[i], 0, clip.frame_count())
		var end := clip.frame_count() if i + 1 >= sorted.size() else clampi(sorted[i + 1], start, clip.frame_count())
		if not with_tail:
			end = mini(end, _decay_end(clip, start, end, window))
		if end - start > 0:
			out.append(Vector2i(start, end))
	return out


## Primera muestra de [from, to) con valor absoluto de al menos `level`.
static func _onset(clip: SoundClip, from: int, to: int, level: float) -> int:
	var best := to
	for values in clip.data:
		for i in range(from, mini(to, best)):
			if absf(values[i]) >= level:
				best = i
				break
	return best if best < to else from


## Dónde el golpe que arranca en `start` bajó TAIL_CUT_DB respecto de su pico (buscando hasta `limit`).
static func _decay_end(clip: SoundClip, start: int, limit: int, window: int) -> int:
	var piece := clip.slice(start, limit)
	var env := envelope(piece, window)
	if env.is_empty():
		return limit
	var peak_w := 0
	var peak_search := mini(env.size(), maxi(roundi(0.03 / WINDOW_S), 1))
	for w in peak_search:
		if env[w] > env[peak_w]:
			peak_w = w
	var floor_level := env[peak_w] * db_to_linear(TAIL_CUT_DB)
	for w in range(peak_w + 1, env.size()):
		if env[w] < floor_level:
			return start + mini((w + 1) * window, piece.frame_count())
	return limit

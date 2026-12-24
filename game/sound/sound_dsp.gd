class_name SoundDsp
extends RefCounted

## JUG-208: herramientas de estudio del editor de audio, como cálculo puro sobre un `SoundClip`:
## - `equalize`: graves, medios y agudos en dB y dos cortes (quitar lo más grave, quitar lo más agudo);
## - `time_stretch`: más largo o más corto sin cambiar el tono;
## - `pitch_shift`: más agudo o más grave sin cambiar el largo.
## Nunca cambian el sonido de entrada: devuelven uno nuevo. No tocan escenas ni recursos, así que se
## pueden llamar desde WorkerThreadPool. Los filtros y el remuestreo son los de `SoundVariantMaker`.

## Ecualizador: graves (estante), medios (campana ancha) y agudos (estante).
const LOW_HZ: float = 200.0
const MID_HZ: float = 1000.0
const MID_Q: float = 0.7
const HIGH_HZ: float = 5000.0
const MAX_EQ_DB: float = 24.0
## Cortes de graves y agudos: Butterworth de 4.º orden (24 dB por octava) = dos filtros con estos Q.
const BUTTERWORTH4_Q1: float = 0.5411961
const BUTTERWORTH4_Q2: float = 1.3065630
## Filtro antialias de `pitch_shift` al subir: dos Butterworth de 8.º orden seguidos (96 dB por octava),
## con el corte en ANTIALIAS_CUT de lo que va a ser el nuevo límite.
const BUTTERWORTH8_Q: Array[float] = [0.5097956, 0.6013449, 0.8999762, 2.5629154]
const ANTIALIAS_CUT: float = 0.84
## Lo más bajo que acepta el corte de graves (Hz).
const MIN_CUT_HZ: float = 10.0
## Techo de los picos: si el resultado lo pasa, el limitador baja solo los picos (nunca llega a 1,0).
const SAFE_PEAK: float = 0.99

## Estirar: factor permitido, largo de cada trozo y cuánto puede correrse para empalmar mejor (s).
const MIN_STRETCH: float = 0.5
const MAX_STRETCH: float = 2.0
const WINDOW_S: float = 0.02
const TOLERANCE_S: float = 0.005
## Golpes que no se estiran: bloques de 5 ms; un golpe es un bloque 6 dB (×4 en energía) más fuerte que
## los 20 ms anteriores y a menos de 30 dB del bloque más fuerte; al menos 60 ms entre golpes (como
## «Cortar ráfaga», D442). Se copia desde 2 ms antes hasta 30 ms después.
const ONSET_BLOCK_S: float = 0.005
const ONSET_RISE: float = 4.0
const ONSET_FLOOR_DB: float = -30.0
const ONSET_GAP_S: float = 0.06
const ONSET_PRE_S: float = 0.002
const ONSET_KEEP_S: float = 0.03
## Si los golpes ocupan casi todo el sonido, se estira todo parejo.
const MIN_FREE_PART: float = 0.2

const MAX_SEMITONES: float = 12.0


# --- Ecualizador --------------------------------------------------------------------------------------------

## `clip` con graves (`low_db`, estante en 200 Hz), medios (`mid_db`, campana ancha en 1 kHz) y agudos
## (`high_db`, estante en 5 kHz) cambiados, sin lo que está por debajo de `highpass_hz` ni por encima de
## `lowpass_hz` (24 dB por octava; 0 = apagado). Todo en 0: copia exacta. Si algún pico llega a
## saturar, el limitador lo baja por debajo de SAFE_PEAK; si no, el volumen queda igual.
static func equalize(clip: SoundClip, low_db: float, mid_db: float, high_db: float, highpass_hz: float, lowpass_hz: float) -> SoundClip:
	if clip == null:
		return SoundClip.create(1, 0, 48000)
	var out := clip.copy()
	if out.is_empty():
		return out
	var filters := eq_filters(out.rate, low_db, mid_db, high_db, highpass_hz, lowpass_hz)
	if filters.is_empty():
		return out
	for values in out.data:
		SoundVariantMaker.filter_in_place(values, filters)
	protect_peaks(out)
	return out


## Los filtros del ecualizador (coeficientes para `SoundVariantMaker.filter_in_place`); vacío si no
## cambia nada.
static func eq_filters(rate: int, low_db: float, mid_db: float, high_db: float, highpass_hz: float, lowpass_hz: float) -> Array[PackedFloat64Array]:
	var filters: Array[PackedFloat64Array] = []
	var nyquist := 0.5 * float(rate)
	if highpass_hz > 0.0:
		var hz := clampf(highpass_hz, MIN_CUT_HZ, 0.45 * rate)
		filters.append(SoundVariantMaker.highpass(hz, BUTTERWORTH4_Q1, rate))
		filters.append(SoundVariantMaker.highpass(hz, BUTTERWORTH4_Q2, rate))
	if absf(low_db) > 0.001:
		filters.append(SoundVariantMaker.low_shelf(LOW_HZ, clampf(low_db, -MAX_EQ_DB, MAX_EQ_DB), rate))
	if absf(mid_db) > 0.001:
		filters.append(SoundVariantMaker.peaking(MID_HZ, clampf(mid_db, -MAX_EQ_DB, MAX_EQ_DB), MID_Q, rate))
	if absf(high_db) > 0.001:
		filters.append(SoundVariantMaker.high_shelf(minf(HIGH_HZ, 0.4 * rate), clampf(high_db, -MAX_EQ_DB, MAX_EQ_DB), rate))
	# Un corte de agudos en la mitad de la frecuencia de muestreo o más arriba no corta nada.
	if lowpass_hz > 0.0 and lowpass_hz < 0.98 * nyquist:
		var hz := clampf(lowpass_hz, MIN_CUT_HZ, 0.45 * rate)
		filters.append(lowpass(hz, BUTTERWORTH4_Q1, rate))
		filters.append(lowpass(hz, BUTTERWORTH4_Q2, rate))
	return filters


## Filtro que quita lo que está por encima de `hz` (12 dB por octava; dos seguidos, 24).
static func lowpass(hz: float, q: float, rate: int) -> PackedFloat64Array:
	var w := TAU * minf(hz, 0.45 * rate) / float(rate)
	var cw := cos(w)
	var alpha := sin(w) / (2.0 * q)
	var a0 := 1.0 + alpha
	return PackedFloat64Array([(1.0 - cw) * 0.5 / a0, (1.0 - cw) / a0, (1.0 - cw) * 0.5 / a0, -2.0 * cw / a0, (1.0 - alpha) / a0])


## Si algún pico pasa SAFE_PEAK, el limitador de `SoundVariantMaker` baja solo esos picos.
static func protect_peaks(clip: SoundClip) -> void:
	if clip.peak() > SAFE_PEAK:
		SoundVariantMaker.limit_in_place(clip, SAFE_PEAK)


# --- Estirar sin cambiar el tono ----------------------------------------------------------------------------

## `clip` con el largo multiplicado por `factor` (0,5 a 2) y el mismo tono. WSOLA: trozos de 20 ms que
## se solapan a la mitad; cada trozo se toma del lugar que le corresponde en el original, corrido hasta
## ±5 ms hacia donde mejor empalma con el anterior (el mismo corrimiento en los dos canales, para no
## mover la imagen estéreo). El golpe de cada disparo se copia sin estirar y se estira lo demás, así el
## chasquido no se duplica ni se borronea. 1 = copia.
static func time_stretch(clip: SoundClip, factor: float) -> SoundClip:
	if clip == null:
		return SoundClip.create(1, 0, 48000)
	var f := clampf(factor, MIN_STRETCH, MAX_STRETCH)
	if clip.is_empty() or absf(f - 1.0) < 0.0005:
		return clip.copy()
	var out := _stretched(clip, f)
	protect_peaks(out)
	return out


# --- Cambiar el tono sin cambiar el largo -------------------------------------------------------------------

## `clip` `semitones` más agudo (o más grave si es negativo; ±12) con el mismo largo: se estira por la
## relación de tono y después se lee más rápido (o más lento) hasta volver al largo original. Al subir,
## antes de leer más rápido se quita lo que quedaría por encima del límite de la frecuencia de
## muestreo (si no, aparecerían silbidos falsos). 0 = copia.
static func pitch_shift(clip: SoundClip, semitones: float) -> SoundClip:
	if clip == null:
		return SoundClip.create(1, 0, 48000)
	var s := clampf(semitones, -MAX_SEMITONES, MAX_SEMITONES)
	if clip.is_empty() or absf(s) < 0.001:
		return clip.copy()
	var ratio := pow(2.0, s / 12.0)
	var frames := clip.frame_count()
	var stretched := _stretched(clip, ratio)
	var antialias: Array[PackedFloat64Array] = []
	if ratio > 1.0:
		var cutoff := ANTIALIAS_CUT * 0.5 * float(clip.rate) / ratio
		for repeat in 2:
			for q in BUTTERWORTH8_Q:
				antialias.append(lowpass(cutoff, q, clip.rate))
	var channels: Array[PackedFloat32Array] = []
	for values in stretched.data:
		if not antialias.is_empty():
			SoundVariantMaker.filter_in_place(values, antialias)
		var read := SoundVariantMaker.resampled(values, ratio)
		read.resize(frames)
		channels.append(read)
	var out := SoundClip.from_channels(channels, clip.rate)
	protect_peaks(out)
	return out


# --- Internos -----------------------------------------------------------------------------------------------

## Estirar sin límite de picos (lo usan `time_stretch` y `pitch_shift`); `factor` ya validado. El sonido
## se parte en tramos: cada golpe (ver ONSET_*) se copia tal cual y cada tramo libre entre golpes se
## estira por su cuenta con WSOLA, sin leer fuera de su tramo (así un golpe nunca aparece dos veces).
## Los tramos libres se estiran al factor que hace falta para llegar al largo pedido. Al pasar de un
## tramo libre a un golpe hay 1 ms de fundido cruzado, antes de que empiece el golpe.
static func _stretched(clip: SoundClip, factor: float) -> SoundClip:
	var n := clip.frame_count()
	var rate := clip.rate
	var target := maxi(roundi(float(n) * factor), 1)
	var guide := clip.mono().data[0] if clip.is_stereo() else clip.data[0]
	var regions := _transient_regions(guide, rate)
	var locked := 0
	for r in regions:
		locked += r.y - r.x
	var free := n - locked
	var free_factor := factor
	if not regions.is_empty() and float(free) >= MIN_FREE_PART * n:
		free_factor = float(target - locked) / float(free)
	if float(free) < MIN_FREE_PART * n or free_factor < 0.25 or free_factor > 4.0:
		regions.clear()
	var out: Array[PackedFloat32Array] = []
	for c in clip.channel_count():
		out.append(PackedFloat32Array())
	var fade := maxi(roundi(0.001 * rate), 1)
	var in_pos := 0
	for r in regions:
		if r.x > in_pos:
			_append(out, _wsola(clip, guide, in_pos, r.x, maxi(roundi(float(r.x - in_pos) * free_factor), 1)))
		var overlap := mini(fade, mini(out[0].size(), r.x))
		for c in out.size():
			var piece := clip.data[c].slice(r.x - overlap, r.y)
			var dest := out[c]
			var base := dest.size() - overlap
			for k in overlap:
				var t := (float(k) + 0.5) / float(overlap)
				dest[base + k] = dest[base + k] * (1.0 - t) + piece[k] * t
			dest.append_array(piece.slice(overlap))
		in_pos = r.y
	if in_pos < n:
		_append(out, _wsola(clip, guide, in_pos, n, maxi(target - out[0].size(), 1)))
	for values in out:
		values.resize(target)
	return SoundClip.from_channels(out, rate)


static func _append(out: Array[PackedFloat32Array], piece: Array[PackedFloat32Array]) -> void:
	for c in out.size():
		out[c].append_array(piece[c])


## WSOLA del tramo [a, b) de cada canal a `length` cuadros: trozos de WINDOW_S solapados a la mitad
## (ventana Hann); cada uno se toma de donde le toca en el original, corrido hasta ±TOLERANCE_S hacia
## donde mejor empalma con la continuación del anterior (buscado en `guide`, la mezcla mono, y el mismo
## corrimiento para todos los canales). Nunca lee fuera de [a, b). El primer trozo empieza justo en `a`,
## así el tramo arranca igual que el original.
static func _wsola(clip: SoundClip, guide: PackedFloat32Array, a: int, b: int, length: int) -> Array[PackedFloat32Array]:
	var span := b - a
	var result: Array[PackedFloat32Array] = []
	if span < 64:
		# Tramo diminuto (menos de 1,3 ms a 48 kHz): se lee a otra velocidad, no se nota.
		for values in clip.data:
			var piece := values.slice(a, b)
			var read := SoundVariantMaker.resampled(piece, float(maxi(span - 1, 1)) / float(maxi(length - 1, 1)))
			read.resize(length)
			result.append(read)
		return result
	var window := maxi(roundi(WINDOW_S * clip.rate / 2.0) * 2, 32)
	window = mini(window, maxi((span / 2) * 2, 32))
	var hop := window / 2
	var tolerance := mini(roundi(TOLERANCE_S * clip.rate), hop)
	var hann := PackedFloat32Array()
	hann.resize(window)
	for k in window:
		hann[k] = 0.5 - 0.5 * cos(TAU * float(k) / float(window))
	var size := length + window
	var sums: Array[PackedFloat32Array] = []
	for c in clip.channel_count():
		var values := PackedFloat32Array()
		values.resize(size)
		sums.append(values)
	var norm := PackedFloat32Array()
	norm.resize(size)
	var last_start := maxi(b - window, a)
	var step := float(span) / float(length)
	var previous := -1
	var out_pos := 0
	while out_pos < length:
		var start := mini(a + floori(float(out_pos) * step), last_start)
		if previous >= 0:
			start = _best_start(guide, mini(previous + hop, last_start), start, tolerance, window, a, last_start)
		var count := mini(window, b - start)
		for c in clip.channel_count():
			var source := clip.data[c]
			var sum := sums[c]
			for k in count:
				sum[out_pos + k] += source[start + k] * hann[k]
		for k in count:
			norm[out_pos + k] += hann[k]
		previous = start
		out_pos += hop
	for sum in sums:
		var values := sum.slice(0, length)
		for i in length:
			var w := norm[i]
			if w > 0.000001:
				values[i] /= w
		result.append(values)
	return result


## Dónde empieza el trozo: en [lo_limit, hi_limit], cerca de `nominal` (±`tolerance`), el lugar del
## original que más se parece a `natural` (la continuación del trozo anterior). Primero una búsqueda
## gruesa (cada 4 posiciones, una muestra de cada 8) y después fina alrededor del mejor.
static func _best_start(guide: PackedFloat32Array, natural: int, nominal: int, tolerance: int, length: int, lo_limit: int, hi_limit: int) -> int:
	var lo := maxi(nominal - tolerance, lo_limit)
	var hi := mini(nominal + tolerance, hi_limit)
	if hi <= lo:
		return clampi(nominal, lo_limit, hi_limit)
	var best := lo
	var best_score := -INF
	var candidate := lo
	while candidate <= hi:
		var score := _similarity(guide, natural, candidate, length, 8)
		if score > best_score:
			best_score = score
			best = candidate
		candidate += 4
	var coarse := best
	best_score = -INF
	for fine in range(maxi(coarse - 3, lo), mini(coarse + 3, hi) + 1):
		var score := _similarity(guide, natural, fine, length, 4)
		if score > best_score:
			best_score = score
			best = fine
	return best


## Correlación (suma de productos) entre dos tramos de `guide`, una muestra de cada `step`.
static func _similarity(guide: PackedFloat32Array, a: int, b: int, length: int, step: int) -> float:
	var count := mini(length, guide.size() - maxi(a, b))
	var total := 0.0
	var k := 0
	while k < count:
		total += guide[a + k] * guide[b + k]
		k += step
	return total


## Tramos [desde, hasta) de cada golpe (ver ONSET_*), en cuadros, ordenados y sin solaparse.
static func _transient_regions(guide: PackedFloat32Array, rate: int) -> Array[Vector2i]:
	var regions: Array[Vector2i] = []
	var n := guide.size()
	var block := maxi(roundi(ONSET_BLOCK_S * rate), 1)
	var blocks := n / block
	if blocks < 2:
		return regions
	var energy := PackedFloat32Array()
	energy.resize(blocks)
	var loudest := 0.0
	for b in blocks:
		var sum := 0.0
		for i in range(b * block, (b + 1) * block):
			sum += guide[i] * guide[i]
		energy[b] = sum / float(block)
		loudest = maxf(loudest, energy[b])
	if loudest <= 0.0:
		return regions
	var floor_energy := loudest * pow(10.0, ONSET_FLOOR_DB / 10.0)
	var gap := roundi(ONSET_GAP_S * rate)
	var pre := roundi(ONSET_PRE_S * rate)
	var keep := roundi(ONSET_KEEP_S * rate)
	var last_onset := -gap
	for b in blocks:
		if energy[b] < floor_energy:
			continue
		var before := 0.0
		var used := 0
		for j in range(maxi(b - 4, 0), b):
			before += energy[j]
			used += 1
		before = before / float(used) if used > 0 else 0.0
		if energy[b] < before * ONSET_RISE:
			continue
		var onset := b * block
		if onset - last_onset < gap:
			continue
		last_onset = onset
		var from := maxi(onset - pre, 0)
		var to := mini(onset + keep, n)
		if not regions.is_empty() and from <= regions[-1].y:
			regions[-1].y = maxi(regions[-1].y, to)
		else:
			regions.append(Vector2i(from, to))
	return regions

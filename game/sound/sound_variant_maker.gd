class_name SoundVariantMaker
extends RefCounted

## JUG-206: de una sola grabación saca varias versiones distintas pero creíbles, para que los disparos
## no suenen todos iguales cuando hay un solo archivo. Cada versión cambia un poco:
## - el tono (se lee el sonido un poco más rápido o más lento, como una cinta: hasta ±1,5 semitonos con
##   fuerza 1; por eso el largo también cambia un poco, hasta un 9 %);
## - el color (filtros suaves de graves, medios y agudos: unos pocos dB);
## - el golpe del principio (el ataque: un poco más seco o más blando);
## - el largo de la cola (se apaga antes, con un fundido).
## Al final todas quedan con el mismo volumen que el original (volumen RMS sin contar el silencio, ver
## `loudness_db`) y sin picos que saturen (un limitador baja solo los picos).
##
## Solo datos: no toca escenas ni recursos, así que se puede llamar desde WorkerThreadPool para
## sonidos largos. Determinista: la misma semilla da las mismas versiones.

## Tope del cambio de tono (semitonos) con fuerza 1.
const MAX_SEMITONES: float = 1.5
## Tope de los filtros de graves y agudos (dB) con fuerza 1.
const MAX_SHELF_DB: float = 3.0
const LOW_SHELF_HZ: float = 220.0
const HIGH_SHELF_HZ: float = 4200.0
## Filtro de medios: tope (dB) y tramo de frecuencias donde cae al azar (Hz).
const MAX_MID_DB: float = 2.5
const MID_HZ_RANGE: Vector2 = Vector2(600.0, 3200.0)
const MID_Q: float = 1.0
## Golpe del principio: más blando hasta −4 dB o más seco hasta +2,5 dB con fuerza 1, durante
## ATTACK_HOLD_S y volviendo a la normalidad en ATTACK_RELEASE_S.
const ATTACK_SOFTER_DB: float = -4.0
const ATTACK_HARDER_DB: float = 2.5
const ATTACK_HOLD_S: float = 0.003
const ATTACK_RELEASE_S: float = 0.012
## Dónde empieza el sonido: la primera muestra a menos de esto del pico (dB).
const ONSET_DB: float = -30.0
## La cola (lo que viene después del pico) se acorta hasta esta parte con fuerza 1.
const MAX_TAIL_CUT: float = 0.4
## Techo de los picos (−0,2 dB): nunca llegan a 1,0.
const PEAK_CEILING: float = 0.977
## Limitador: rampa de bajada antes del pico y de subida después (s).
const LIMIT_ATTACK_S: float = 0.001
const LIMIT_RELEASE_S: float = 0.05
## Volumen: bloques de 20 ms; solo cuentan los que están a menos de 20 dB del más fuerte.
const LOUDNESS_BLOCK_S: float = 0.02
const LOUDNESS_GATE_DB: float = -20.0
const SILENCE_DB: float = -120.0


## Hasta `count` versiones de `clip`. `strength` de 0 a 1 (la interfaz usa suave ≈ 0,3, media ≈ 0,6 y
## fuerte ≈ 1); con 0 salen copias. `seed`: la misma da las mismas versiones.
static func make(clip: SoundClip, count: int, strength: float, seed: int) -> Array[SoundClip]:
	var out: Array[SoundClip] = []
	if clip == null or count <= 0:
		return out
	if clip.is_empty():
		for i in count:
			out.append(clip.copy())
		return out
	var target := loudness_db(clip)
	for settings in plan(count, strength, seed):
		out.append(make_one(clip, settings, target))
	return out


## Los cambios de cada versión (sin aplicarlos), para mostrarlos en palabras: `semitones`, `low_db`,
## `mid_db`, `mid_hz`, `high_db`, `attack_db`, `tail_keep` (parte de la cola que queda, 0,6 a 1).
## El tono se reparte en franjas (barajadas) para que dos versiones nunca queden con el mismo.
static func plan(count: int, strength: float, seed: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if count <= 0:
		return out
	var s := clampf(strength, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var slots: Array[int] = []
	for i in count:
		slots.append(i)
	for i in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := slots[i]
		slots[i] = slots[j]
		slots[j] = swap
	for i in count:
		var place := rng.randf_range(-1.0, 1.0)
		if count > 1:
			var width := 2.0 / float(count)
			place = -1.0 + width * (float(slots[i]) + 0.5) + rng.randf_range(-0.35, 0.35) * width
		out.append({
			"semitones": place * MAX_SEMITONES * s,
			"low_db": rng.randf_range(-MAX_SHELF_DB, MAX_SHELF_DB) * s,
			"high_db": rng.randf_range(-MAX_SHELF_DB, MAX_SHELF_DB) * s,
			"mid_db": rng.randf_range(-MAX_MID_DB, MAX_MID_DB) * s,
			"mid_hz": MID_HZ_RANGE.x * pow(MID_HZ_RANGE.y / MID_HZ_RANGE.x, rng.randf()),
			"attack_db": rng.randf_range(ATTACK_SOFTER_DB, ATTACK_HARDER_DB) * s,
			"tail_keep": 1.0 - rng.randf() * MAX_TAIL_CUT * s,
		})
	return out


## Una versión de `clip` con los cambios de `settings` (uno de `plan`), con la sonoridad `target_db`
## (la de `loudness_db`; NAN = la del original).
static func make_one(clip: SoundClip, settings: Dictionary, target_db: float = NAN) -> SoundClip:
	if clip.is_empty():
		return clip.copy()
	var target := loudness_db(clip) if is_nan(target_db) else target_db
	var rate := clip.rate
	var channels: Array[PackedFloat32Array] = []
	var ratio := pow(2.0, float(settings.get("semitones", 0.0)) / 12.0)
	for values in clip.data:
		channels.append(resampled(values, ratio) if absf(ratio - 1.0) > 0.000001 else values.duplicate())
	var filters: Array[PackedFloat64Array] = []
	var low := float(settings.get("low_db", 0.0))
	var mid := float(settings.get("mid_db", 0.0))
	var high := float(settings.get("high_db", 0.0))
	if absf(low) > 0.01:
		filters.append(low_shelf(LOW_SHELF_HZ, low, rate))
	if absf(mid) > 0.01:
		filters.append(peaking(float(settings.get("mid_hz", 1200.0)), mid, MID_Q, rate))
	if absf(high) > 0.01:
		filters.append(high_shelf(HIGH_SHELF_HZ, high, rate))
	if not filters.is_empty():
		for values in channels:
			filter_in_place(values, filters)
	var out := SoundClip.from_channels(channels, rate)
	_shape_attack(out, float(settings.get("attack_db", 0.0)))
	out = _shorten_tail(out, float(settings.get("tail_keep", 1.0)))
	# Mismo volumen percibido: dos pasadas (el limitador puede bajar un poco la primera).
	for attempt in 2:
		var now := loudness_db(out)
		if now <= SILENCE_DB:
			break
		var gain := db_to_linear(target - now)
		if absf(target - now) < 0.05 and out.peak() <= PEAK_CEILING:
			break
		for values in out.data:
			for i in values.size():
				values[i] *= gain
		limit_in_place(out, PEAK_CEILING)
	limit_in_place(out, PEAK_CEILING)
	return out


# --- Medir ------------------------------------------------------------------------------------------------

## Volumen (dB) para igualar las versiones: el RMS (la energía promedio) medido en bloques de 20 ms,
## contando solo los bloques a menos de 20 dB del más fuerte. Así la cola casi en silencio no baja el
## número y una versión con la cola más corta no sale más fuerte. Sin pesar frecuencias: el golpe
## grave de un disparo cuenta tanto como el chasquido.
static func loudness_db(clip: SoundClip) -> float:
	if clip == null or clip.is_empty():
		return SILENCE_DB
	var block := maxi(roundi(LOUDNESS_BLOCK_S * clip.rate), 1)
	var blocks := ceili(float(clip.frame_count()) / float(block))
	var energy := PackedFloat64Array()
	energy.resize(blocks)
	for values in clip.data:
		var b := 0
		var left := block
		var sum := 0.0
		for v in values:
			sum += v * v
			left -= 1
			if left == 0:
				energy[b] += sum
				b += 1
				sum = 0.0
				left = block
		if left != block:
			energy[b] += sum
	var loudest := 0.0
	for b in blocks:
		energy[b] /= float(block)
		loudest = maxf(loudest, energy[b])
	if loudest <= 0.0:
		return SILENCE_DB
	var gate := loudest * pow(10.0, LOUDNESS_GATE_DB / 10.0)
	var total := 0.0
	var used := 0
	for b in blocks:
		if energy[b] >= gate:
			total += energy[b]
			used += 1
	return 10.0 * log(total / float(used)) / log(10.0)


## Raíz cuadrática media común (dB) de todo el sonido, sin pesar ni filtrar.
static func rms_db(clip: SoundClip) -> float:
	var total := 0.0
	var count := 0
	for values in clip.data:
		for v in values:
			total += v * v
		count += values.size()
	if count == 0 or total <= 0.0:
		return SILENCE_DB
	return 10.0 * log(total / float(count)) / log(10.0)


## Cuánto se diferencian dos sonidos (dB): energía de la resta sobre la energía de `a`, en el tramo
## común del primer canal. −∞ (SILENCE_DB) = idénticos; 0 dB = tan distinto como el sonido mismo.
static func difference_db(a: SoundClip, b: SoundClip) -> float:
	var length := mini(a.frame_count(), b.frame_count())
	var diff := 0.0
	var base := 0.0
	var x := a.data[0]
	var y := b.data[0]
	for i in length:
		var d := x[i] - y[i]
		diff += d * d
		base += x[i] * x[i]
	if diff <= 0.0 or base <= 0.0:
		return SILENCE_DB
	return 10.0 * log(diff / base) / log(10.0)


# --- Piezas -----------------------------------------------------------------------------------------------

## `values` leído a `ratio` muestras por muestra nueva (más de 1: más agudo y más corto), con
## interpolación cúbica (más limpia que la lineal).
static func resampled(values: PackedFloat32Array, ratio: float) -> PackedFloat32Array:
	var n := values.size()
	var out := PackedFloat32Array()
	if n == 0:
		return out
	var count := floori(float(n - 1) / ratio) + 1
	out.resize(count)
	var last := n - 1
	for i in count:
		var position := float(i) * ratio
		var k := floori(position)
		var t := position - float(k)
		var x0 := values[maxi(k - 1, 0)]
		var x1 := values[mini(k, last)]
		var x2 := values[mini(k + 1, last)]
		var x3 := values[mini(k + 2, last)]
		out[i] = x1 + 0.5 * t * (x2 - x0 + t * (2.0 * x0 - 5.0 * x1 + 4.0 * x2 - x3 + t * (3.0 * (x1 - x2) + x3 - x0)))
	return out


## Pasa `values` por los filtros (coeficientes de `low_shelf`, `high_shelf`, `peaking`, `highpass`), uno
## detrás de otro. La memoria de cada filtro va en variables sueltas: en GDScript es varias veces más
## rápido que en un arreglo.
static func filter_in_place(values: PackedFloat32Array, filters: Array[PackedFloat64Array]) -> void:
	for c in filters:
		var b0 := c[0]
		var b1 := c[1]
		var b2 := c[2]
		var a1 := c[3]
		var a2 := c[4]
		var x1 := 0.0
		var x2 := 0.0
		var y1 := 0.0
		var y2 := 0.0
		for i in values.size():
			var x: float = values[i]
			var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
			values[i] = y


## Filtro de graves (estante): sube o baja lo que está por debajo de `hz` en `db`.
static func low_shelf(hz: float, db: float, rate: int) -> PackedFloat64Array:
	var a := pow(10.0, db / 40.0)
	var w := TAU * minf(hz, 0.45 * rate) / float(rate)
	var cw := cos(w)
	var alpha := sin(w) * 0.5 * sqrt(2.0)
	var sa := 2.0 * sqrt(a) * alpha
	return _normalized(a * ((a + 1.0) - (a - 1.0) * cw + sa), 2.0 * a * ((a - 1.0) - (a + 1.0) * cw),
		a * ((a + 1.0) - (a - 1.0) * cw - sa), (a + 1.0) + (a - 1.0) * cw + sa, -2.0 * ((a - 1.0) + (a + 1.0) * cw),
		(a + 1.0) + (a - 1.0) * cw - sa)


## Filtro de agudos (estante): sube o baja lo que está por encima de `hz` en `db`.
static func high_shelf(hz: float, db: float, rate: int) -> PackedFloat64Array:
	var a := pow(10.0, db / 40.0)
	var w := TAU * minf(hz, 0.45 * rate) / float(rate)
	var cw := cos(w)
	var alpha := sin(w) * 0.5 * sqrt(2.0)
	var sa := 2.0 * sqrt(a) * alpha
	return _normalized(a * ((a + 1.0) + (a - 1.0) * cw + sa), -2.0 * a * ((a - 1.0) + (a + 1.0) * cw),
		a * ((a + 1.0) + (a - 1.0) * cw - sa), (a + 1.0) - (a - 1.0) * cw + sa, 2.0 * ((a - 1.0) - (a + 1.0) * cw),
		(a + 1.0) - (a - 1.0) * cw - sa)


## Filtro de campana: sube o baja una franja alrededor de `hz` en `db` (`q`: qué tan angosta).
static func peaking(hz: float, db: float, q: float, rate: int) -> PackedFloat64Array:
	var a := pow(10.0, db / 40.0)
	var w := TAU * minf(hz, 0.45 * rate) / float(rate)
	var cw := cos(w)
	var alpha := sin(w) / (2.0 * q)
	return _normalized(1.0 + alpha * a, -2.0 * cw, 1.0 - alpha * a, 1.0 + alpha / a, -2.0 * cw, 1.0 - alpha / a)


## Filtro que quita lo que está por debajo de `hz`.
static func highpass(hz: float, q: float, rate: int) -> PackedFloat64Array:
	var w := TAU * minf(hz, 0.45 * rate) / float(rate)
	var cw := cos(w)
	var alpha := sin(w) / (2.0 * q)
	return _normalized((1.0 + cw) * 0.5, -(1.0 + cw), (1.0 + cw) * 0.5, 1.0 + alpha, -2.0 * cw, 1.0 - alpha)


## Baja solo los picos que pasan `ceiling`: la ganancia baja en rampa justo antes del pico
## (LIMIT_ATTACK_S) y vuelve despacio después (LIMIT_RELEASE_S). Igual en todos los canales.
static func limit_in_place(clip: SoundClip, ceiling: float) -> void:
	if clip.is_empty() or clip.peak() <= ceiling:
		return
	var frames := clip.frame_count()
	var gain := PackedFloat32Array()
	gain.resize(frames)
	gain.fill(1.0)
	for values in clip.data:
		for i in frames:
			var v := absf(values[i])
			if v > ceiling:
				gain[i] = minf(gain[i], ceiling / v)
	var down := 1.0 / maxf(LIMIT_ATTACK_S * clip.rate, 1.0)
	var up := 1.0 / maxf(LIMIT_RELEASE_S * clip.rate, 1.0)
	var i := frames - 2
	while i >= 0:
		gain[i] = minf(gain[i], gain[i + 1] + down)
		i -= 1
	for k in range(1, frames):
		gain[k] = minf(gain[k], gain[k - 1] + up)
	for values in clip.data:
		for k in frames:
			# El redondeo en coma flotante nunca deja pasar el techo.
			values[k] = clampf(values[k] * gain[k], -ceiling, ceiling)


# --- Internos ---------------------------------------------------------------------------------------------

static func _normalized(b0: float, b1: float, b2: float, a0: float, a1: float, a2: float) -> PackedFloat64Array:
	return PackedFloat64Array([b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0])


## Golpe del principio: desde donde empieza el sonido, `db` durante ATTACK_HOLD_S y vuelta suave a 0 dB.
static func _shape_attack(clip: SoundClip, db: float) -> void:
	if absf(db) < 0.01:
		return
	var onset := _onset(clip)
	var hold := roundi(ATTACK_HOLD_S * clip.rate)
	var release := maxi(roundi(ATTACK_RELEASE_S * clip.rate), 1)
	var g := db_to_linear(db)
	var end := mini(onset + hold + release, clip.frame_count())
	for values in clip.data:
		for i in range(onset, end):
			var j := i - onset
			var e := g
			if j >= hold:
				var t := float(j - hold) / float(release)
				e = g + (1.0 - g) * (0.5 - 0.5 * cos(PI * t))
			values[i] *= e


## La cola (lo que viene después del pico) acortada a `keep` (0 a 1) con un fundido al final; corta
## el archivo donde termina el fundido.
static func _shorten_tail(clip: SoundClip, keep: float) -> SoundClip:
	if keep >= 0.9999:
		return clip
	var frames := clip.frame_count()
	var top := _peak_frame(clip)
	var tail := frames - top
	var end := clampi(top + roundi(float(tail) * keep), top + 1, frames)
	var fade := maxi(roundi(float(tail) * clampf((1.0 - keep) * 1.5, 0.0, 0.5)), 1)
	var start := maxi(end - fade, top + 1)
	var out := clip.slice(0, end)
	return out.faded(start, end, false)


static func _onset(clip: SoundClip) -> int:
	var threshold := clip.peak() * db_to_linear(ONSET_DB)
	var first := clip.frame_count()
	for values in clip.data:
		for i in mini(values.size(), first):
			if absf(values[i]) >= threshold:
				first = i
				break
	return first if first < clip.frame_count() else 0


static func _peak_frame(clip: SoundClip) -> int:
	var top := 0.0
	var at := 0
	for values in clip.data:
		for i in values.size():
			var v := absf(values[i])
			if v > top:
				top = v
				at = i
	return at

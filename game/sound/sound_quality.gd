class_name SoundQuality
extends RefCounted

## JUG-208: revisa un sonido y avisa, en palabras simples, de los problemas típicos de un archivo:
## silencio al principio, corte de golpe al final, saturación, volumen muy bajo, canales desparejos o
## iguales, corrimiento del cero (DC), clics y largo excesivo. Cada aviso es un diccionario:
## - `code` (StringName): qué problema es (para la interfaz);
## - `text` (String): la explicación y qué hacer;
## - `severity` (int): INFO, WARNING o PROBLEM;
## - `at_s` (float): dónde está (segundos), para llevar el cursor ahí.
## Solo datos: se puede llamar desde WorkerThreadPool.

const INFO: int = 0
const WARNING: int = 1
const PROBLEM: int = 2

## Silencio: por debajo de −45 dB (lo mismo que «Quitar silencio»).
const SILENCE_DB: float = -45.0
## Más de esto de silencio al principio es un aviso (s).
const MAX_LEADING_SILENCE_S: float = 0.015
## Final: si los últimos 5 ms siguen a menos de 30 dB del pico, el sonido corta de golpe.
const END_WINDOW_S: float = 0.005
const END_LOUD_DB: float = -30.0
## Saturación: 3 o más muestras seguidas en 0,999 o más.
const CLIP_LEVEL: float = 0.999
const CLIP_RUN: int = 3
## Muy bajo: pico por debajo de −18 dB.
const QUIET_PEAK_DB: float = -18.0
## Estéreo: más de 3 dB de diferencia entre canales; canales casi iguales si la diferencia entre ellos
## queda 40 dB por debajo del sonido.
const BALANCE_DB: float = 3.0
const SAME_CHANNELS_DB: float = -40.0
## Corrimiento del cero: el promedio de las muestras pasa 0,01 (−40 dB).
const DC_LIMIT: float = 0.01
## Clic: un salto aislado. Se mira la «segunda diferencia» (cuánto cambia el cambio de una muestra a
## la siguiente): es un clic si pasa CLICK_MIN y es CLICK_RATIO veces más grande que su promedio en
## los 2 ms de antes y también en los 2 ms de después. El chasquido de un disparo es ruido fuerte pero
## parejo, y el comienzo de un golpe tiene mucho movimiento después: ninguno cuenta.
const CLICK_MIN: float = 0.15
const CLICK_RATIO: float = 8.0
const CLICK_AROUND_S: float = 0.002
## Largo: más que esto se avisa como información (s).
const LONG_S: float = 20.0


static func analyze(clip: SoundClip) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if clip == null or clip.is_empty():
		found.append(_item(&"empty", "El archivo está vacío: no tiene sonido.", PROBLEM, 0.0))
		return found
	var top := clip.peak()
	if top <= db_to_linear(SILENCE_DB):
		found.append(_item(&"silent", "Todo el archivo está en silencio (nada pasa de %d dB)." % roundi(SILENCE_DB), PROBLEM, 0.0))
		return found
	_check_leading_silence(clip, found)
	_check_clipping(clip, found)
	_check_quiet(top, found)
	_check_end(clip, top, found)
	_check_dc(clip, found)
	_check_clicks(clip, found)
	_check_stereo(clip, found)
	if clip.duration() > LONG_S:
		found.append(_item(&"too_long", "Dura %.0f s. Si es un disparo o un golpe, conviene recortarlo; los sonidos largos o en bucle se guardan mejor como Ogg." % clip.duration(), INFO, 0.0))
	return found


static func _item(code: StringName, text: String, severity: int, at_s: float) -> Dictionary:
	return {"code": code, "text": text, "severity": severity, "at_s": at_s}


static func _check_leading_silence(clip: SoundClip, found: Array[Dictionary]) -> void:
	var span := clip.sound_range(SILENCE_DB)
	var lead := clip.frame_to_seconds(span.x)
	if lead > MAX_LEADING_SILENCE_S:
		found.append(_item(&"leading_silence",
			"Empieza con %d ms de silencio: en el juego el sonido llegaría tarde. Usá «Quitar silencio del principio y del final». (Si es una cola grabada, es normal: la cola empieza en el instante del disparo y el eco llega después.)" % roundi(lead * 1000.0),
			WARNING, 0.0))


static func _check_clipping(clip: SoundClip, found: Array[Dictionary]) -> void:
	var runs := 0
	var first := -1
	for values in clip.data:
		var run := 0
		for i in values.size():
			if absf(values[i]) >= CLIP_LEVEL:
				run += 1
				if run == CLIP_RUN:
					runs += 1
					if first < 0 or i - CLIP_RUN + 1 < first:
						first = i - CLIP_RUN + 1
			else:
				run = 0
	if runs > 0:
		found.append(_item(&"clipping",
			"Satura en %d lugar%s: las ondas llegan al máximo y quedan cortadas (suena áspero o roto). Si ya venía así de la grabación, no tiene arreglo: buscá otra; si es por subir la ganancia, bajala o normalizá a -1 dB." % [runs, "" if runs == 1 else "es"],
			PROBLEM, clip.frame_to_seconds(first)))


static func _check_quiet(top: float, found: Array[Dictionary]) -> void:
	var db := linear_to_db(top)
	if db < QUIET_PEAK_DB:
		found.append(_item(&"too_quiet",
			"Está muy bajo: lo más fuerte llega a %.0f dB. Usá «Normalizar» a -1 dB para que se oiga bien sin saturar." % db,
			WARNING, 0.0))


static func _check_end(clip: SoundClip, top: float, found: Array[Dictionary]) -> void:
	var frames := clip.frame_count()
	var window := clampi(roundi(END_WINDOW_S * clip.rate), 1, frames)
	var total := 0.0
	for values in clip.data:
		for i in range(frames - window, frames):
			total += values[i] * values[i]
	var rms := sqrt(total / float(window * clip.channel_count()))
	if rms > top * db_to_linear(END_LOUD_DB):
		found.append(_item(&"abrupt_end",
			"Corta de golpe al final: el sonido sigue fuerte hasta el último instante y se va a oír un corte o un clic. Usá «Fundido de salida».",
			WARNING, clip.duration()))


static func _check_dc(clip: SoundClip, found: Array[Dictionary]) -> void:
	var worst := 0.0
	for values in clip.data:
		var sum := 0.0
		for v in values:
			sum += v
		worst = maxf(worst, absf(sum / float(values.size())))
	if worst > DC_LIMIT:
		found.append(_item(&"dc_offset",
			"La onda está corrida hacia un lado (corrimiento del cero, %.1f %%): quita espacio antes de saturar y puede hacer clics al cortar. Se arregla con el ecualizador: «quitar graves» en 20 Hz." % (worst * 100.0),
			WARNING, 0.0))


static func _check_clicks(clip: SoundClip, found: Array[Dictionary]) -> void:
	var around := maxi(roundi(CLICK_AROUND_S * clip.rate), 4)
	var count := 0
	var first := -1
	for values in clip.data:
		var n := values.size()
		if n < 3:
			continue
		var jump := PackedFloat32Array()
		jump.resize(n)
		for i in range(2, n):
			jump[i] = absf(values[i] - 2.0 * values[i - 1] + values[i - 2])
		# Promedio alrededor de cada muestra con una suma que corre (sin contar la muestra y sus vecinas).
		var prefix := PackedFloat64Array()
		prefix.resize(n + 1)
		for i in n:
			prefix[i + 1] = prefix[i] + jump[i]
		var last_click := -around * 4
		for i in range(2, n):
			var j := jump[i]
			if j < CLICK_MIN:
				continue
			# Promedio de cada lado por separado (sin la muestra y sus vecinas): el comienzo de un disparo
			# tiene silencio antes pero mucho movimiento después, y no es un clic.
			var a := maxi(i - around, 0)
			var before_end := maxi(i - 2, a)
			var after_start := mini(i + 3, n)
			var b := mini(i + around + 1, n)
			var mean := 0.0
			if before_end > a:
				mean = (prefix[before_end] - prefix[a]) / float(before_end - a)
			if b > after_start:
				mean = maxf(mean, (prefix[b] - prefix[after_start]) / float(b - after_start))
			if j > CLICK_RATIO * mean and i - last_click > around:
				last_click = i
				count += 1
				if first < 0 or i < first:
					first = i
	if count > 0:
		found.append(_item(&"click",
			"Hay %d clic%s (un salto brusco de la onda que se oye como un «tic»). Elegí el tramo y usá un fundido corto o «Silenciar»." % [count, "" if count == 1 else "s"],
			WARNING, clip.frame_to_seconds(first)))


static func _check_stereo(clip: SoundClip, found: Array[Dictionary]) -> void:
	if not clip.is_stereo():
		return
	var left := clip.data[0]
	var right := clip.data[1]
	var el := 0.0
	var er := 0.0
	var ed := 0.0
	for i in left.size():
		el += left[i] * left[i]
		er += right[i] * right[i]
		var d := left[i] - right[i]
		ed += d * d
	var louder := maxf(el, er)
	if louder <= 0.0:
		return
	if ed <= louder * pow(10.0, SAME_CHANNELS_DB / 10.0):
		found.append(_item(&"same_channels",
			"Los dos canales son casi iguales: es un sonido mono guardado como estéreo. Usá «Pasar a mono» (ocupa la mitad y los sonidos del mundo deben ser mono).",
			INFO, 0.0))
		return
	var quieter := minf(el, er)
	var difference := 10.0 * log(louder / maxf(quieter, 1e-20)) / log(10.0)
	if difference > BALANCE_DB:
		found.append(_item(&"stereo_imbalance",
			"Un canal suena %.1f dB más fuerte que el otro (el %s). En el juego los sonidos del mundo van en mono: usá «Pasar a mono»." % [difference, "izquierdo" if el > er else "derecho"],
			WARNING, 0.0))

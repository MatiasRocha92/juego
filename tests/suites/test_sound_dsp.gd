extends TestSuite

## JUG-208: herramientas de estudio del editor de audio, medidas con tonos y disparos sintéticos:
## ecualizador (copia exacta en 0, graves/medios/agudos, cortes), estirar sin cambiar el tono, cambiar el
## tono sin cambiar el largo, espectro y revisión de calidad. También que nada sature, que den lo mismo
## en otro hilo y cuánto tardan. Solo datos: cómo suenan queda para el usuario con auriculares.

const RATE: int = 48000


func run() -> void:
	_test_equalizer()
	_test_time_stretch()
	_test_pitch_shift()
	_test_spectrum()
	_test_quality()
	_test_no_clipping()
	_test_speed()
	await _test_threads()


# --- Ecualizador --------------------------------------------------------------------------------------------

func _test_equalizer() -> void:
	var mix := _tones([50.0, 1000.0, 5000.0, 10000.0], 1.0, 0.2)
	var same := SoundDsp.equalize(mix, 0.0, 0.0, 0.0, 0.0, 0.0)
	check(same != mix and same.data[0] == mix.data[0] and same.frame_count() == mix.frame_count(),
		"ecualizador todo en 0: copia exacta (otro objeto, las mismas muestras)")

	var low := SoundDsp.equalize(mix, 6.0, 0.0, 0.0, 0.0, 0.0)
	var d50 := _tone_db(low, 50.0) - _tone_db(mix, 50.0)
	var d5k := _tone_db(low, 5000.0) - _tone_db(mix, 5000.0)
	check(absf(d50 - 6.0) <= 1.0 and absf(d5k) <= 0.5,
		"graves +6 dB: 50 Hz sube %.2f dB (≈ +6) y 5 kHz cambia %.2f dB (≈ 0)" % [d50, d5k])

	var mid := SoundDsp.equalize(mix, 0.0, 6.0, 0.0, 0.0, 0.0)
	var m1k := _tone_db(mid, 1000.0) - _tone_db(mix, 1000.0)
	var m50 := _tone_db(mid, 50.0) - _tone_db(mix, 50.0)
	check(absf(m1k - 6.0) <= 0.5 and absf(m50) <= 1.0,
		"medios +6 dB: 1 kHz sube %.2f dB y 50 Hz cambia %.2f dB" % [m1k, m50])

	var high := SoundDsp.equalize(mix, 0.0, 0.0, -6.0, 0.0, 0.0)
	var h10k := _tone_db(high, 10000.0) - _tone_db(mix, 10000.0)
	var h50 := _tone_db(high, 50.0) - _tone_db(mix, 50.0)
	check(absf(h10k + 6.0) <= 1.0 and absf(h50) <= 0.3,
		"agudos -6 dB: 10 kHz baja %.2f dB y 50 Hz cambia %.2f dB" % [h10k, h50])

	var pair := _tones([50.0, 2000.0], 1.0, 0.3)
	var cut := SoundDsp.equalize(pair, 0.0, 0.0, 0.0, 200.0, 0.0)
	var c50 := _tone_db(cut, 50.0) - _tone_db(pair, 50.0)
	var c2k := _tone_db(cut, 2000.0) - _tone_db(pair, 2000.0)
	check(c50 <= -35.0 and absf(c2k) <= 0.5,
		"quitar graves en 200 Hz: el tono de 50 Hz baja %.1f dB y el de 2 kHz cambia %.2f dB" % [c50, c2k])

	var pair_hi := _tones([100.0, 4000.0], 1.0, 0.3)
	var top_cut := SoundDsp.equalize(pair_hi, 0.0, 0.0, 0.0, 0.0, 1000.0)
	var t4k := _tone_db(top_cut, 4000.0) - _tone_db(pair_hi, 4000.0)
	var t100 := _tone_db(top_cut, 100.0) - _tone_db(pair_hi, 100.0)
	check(t4k <= -40.0 and absf(t100) <= 0.5,
		"quitar agudos en 1 kHz: 4 kHz baja %.1f dB y 100 Hz cambia %.2f dB" % [t4k, t100])

	var quiet := _tones([3000.0], 0.5, 0.5)
	var boosted := SoundDsp.equalize(quiet, 6.0, 0.0, 0.0, 0.0, 0.0)
	check(absf(boosted.peak() - quiet.peak()) <= 0.03,
		"si no satura, el ecualizador no toca el volumen (pico %.3f → %.3f con graves +6 sobre un tono agudo)" % [quiet.peak(), boosted.peak()])

	var loud := _tones([60.0], 0.5, 0.9)
	var hot := SoundDsp.equalize(loud, 12.0, 0.0, 0.0, 0.0, 0.0)
	check(hot.peak() <= SoundDsp.SAFE_PEAK + 0.0001,
		"graves +12 dB sobre un tono de pico 0,9: el limitador deja el pico en %.3f (< 1,0)" % hot.peak())

	var stereo := _tones([50.0, 2000.0], 0.5, 0.3).conformed(2, RATE)
	var stereo_cut := SoundDsp.equalize(stereo, 0.0, 0.0, 0.0, 200.0, 0.0)
	check(stereo_cut.channel_count() == 2 and stereo_cut.data[0] == stereo_cut.data[1],
		"estéreo: los dos canales pasan por el mismo ecualizador")


# --- Estirar -------------------------------------------------------------------------------------------------

func _test_time_stretch() -> void:
	var tone := _tones([440.0], 1.0, 0.5)
	var same := SoundDsp.time_stretch(tone, 1.0)
	check(same.data[0] == tone.data[0], "estirar ×1: copia exacta")
	for factor: float in [2.0, 0.5, 1.37]:
		var out := SoundDsp.time_stretch(tone, factor)
		var expected := roundi(tone.frame_count() * factor)
		var hz := _zero_crossing_hz(out)
		check(absf(out.frame_count() - expected) <= 1 and absf(hz / 440.0 - 1.0) <= 0.01,
			"estirar ×%s: largo %d cuadros (pedido %d) y el tono sigue en %.1f Hz (440)" % [str(factor), out.frame_count(), expected, hz])
	check(SoundDsp.time_stretch(tone, 5.0).frame_count() == tone.frame_count() * 2,
		"estirar más de ×2 queda en ×2 (tope)")

	# Disparo: el golpe se copia tal cual (no se duplica ni se borronea); lo demás se estira.
	var shot := _shot(0.8, 0.9, 7)
	var origin_onset := _first_above(shot, 0.3)
	var attack := roundi(0.025 * RATE)
	for factor: float in [1.6, 0.6]:
		var out := SoundDsp.time_stretch(shot, factor)
		var onset := _first_above(out, 0.3)
		var same_attack := SoundVariantMaker.difference_db(shot.slice(origin_onset, origin_onset + attack), out.slice(onset, onset + attack))
		var hits := SoundDsp._transient_regions(out.data[0], RATE).size()
		check(out.frame_count() == roundi(shot.frame_count() * factor) and same_attack < -60.0 and hits == 1,
			"disparo estirado ×%s: los primeros 25 ms del golpe quedan idénticos (diferencia %.0f dB) y hay %d golpe (no se repite)" % [
				str(factor), same_attack, hits])

	var stereo := _shot(0.4, 0.9, 3).conformed(2, RATE)
	var stereo_out := SoundDsp.time_stretch(stereo, 1.5)
	check(stereo_out.channel_count() == 2 and stereo_out.data[0] == stereo_out.data[1],
		"estéreo: los dos canales se estiran igual (no se mueve la imagen)")
	var tiny := _tones([440.0], 0.01, 0.5)
	check(SoundDsp.time_stretch(tiny, 2.0).frame_count() == tiny.frame_count() * 2,
		"un sonido de 10 ms también se estira sin romperse")


# --- Tono ----------------------------------------------------------------------------------------------------

func _test_pitch_shift() -> void:
	var tone := _tones([440.0], 1.0, 0.5)
	check(SoundDsp.pitch_shift(tone, 0.0).data[0] == tone.data[0], "tono 0 semitonos: copia exacta")
	for semitones: float in [12.0, -12.0, 7.0, -3.0]:
		var out := SoundDsp.pitch_shift(tone, semitones)
		var expected := 440.0 * pow(2.0, semitones / 12.0)
		var hz := _zero_crossing_hz(out)
		check(out.frame_count() == tone.frame_count() and absf(hz / expected - 1.0) <= 0.015,
			"tono %+d semitonos: %.1f Hz (pedido %.1f) y el mismo largo (%d cuadros)" % [roundi(semitones), hz, expected, out.frame_count()])
	# Al subir una octava, un tono de 15 kHz quedaría en 30 kHz (más que el límite de 24 kHz): el filtro
	# antialias lo quita en vez de dejar un silbido falso en 18 kHz.
	var high := _tones([15000.0], 0.5, 0.5)
	var up := SoundDsp.pitch_shift(high, 12.0)
	var alias_db := _tone_db(up, 18000.0) - _tone_db(high, 15000.0)
	check(alias_db <= -40.0, "subir una octava no deja silbidos falsos: lo que caería en 18 kHz queda a %.1f dB" % alias_db)


# --- Espectro ------------------------------------------------------------------------------------------------

func _test_spectrum() -> void:
	var columns := 64
	var bins := 128
	for hz: float in [1000.0, 100.0, 8000.0]:
		var spectrum := SoundSpectrum.compute(_tones([hz], 1.0, 0.5), columns, bins)
		var column := columns / 2
		var best := 0
		for b in bins:
			if spectrum[column * bins + b] > spectrum[column * bins + best]:
				best = b
		var expected := _bin_of(hz, bins, RATE)
		check(spectrum.size() == columns * bins and absi(best - expected) <= 1 and spectrum[column * bins + best] > 0.95,
			"espectro de un tono de %d Hz: el máximo cae en la franja %d (%.0f Hz; la del tono es la %d)" % [roundi(hz), best, SoundSpectrum.bin_frequency(best, bins, RATE), expected])
	# 22 050 Hz: la FFT es de 512 (otra combinación de etapas).
	var low_rate := PackedFloat32Array()
	low_rate.resize(22050)
	for i in low_rate.size():
		low_rate[i] = 0.5 * sin(TAU * 3000.0 * i / 22050.0)
	var lr := SoundSpectrum.compute(SoundClip.from_channels([low_rate], 22050), 8, 96)
	var lr_best := 0
	for b in 96:
		if lr[4 * 96 + b] > lr[4 * 96 + lr_best]:
			lr_best = b
	var lr_expected := _bin_of(3000.0, 96, 22050)
	check(absi(lr_best - lr_expected) <= 1, "espectro a 22 050 Hz: un tono de 3 kHz cae en la franja %d (la del tono es la %d)" % [lr_best, lr_expected])
	var mixed := SoundSpectrum.compute(_tones([1000.0], 1.0, 0.5), 32, 64)
	var in_range := true
	for v in mixed:
		in_range = in_range and v >= 0.0 and v <= 1.0
	check(in_range, "los valores del espectro quedan entre 0 y 1")
	var half_silent := _tones([1000.0], 1.0, 0.5)
	half_silent = half_silent.silenced(0, RATE / 2)
	var hs := SoundSpectrum.compute(half_silent, 16, 32)
	var silent_top := 0.0
	for b in 32:
		silent_top = maxf(silent_top, hs[2 * 32 + b])
	check(silent_top <= 0.01, "las columnas en silencio quedan en 0 (la más alta %.3f)" % silent_top)
	check(SoundSpectrum.compute(SoundClip.create(1, 0, RATE), 4, 4).size() == 16, "un sonido vacío da la grilla en 0 sin romperse")
	var low_edge := SoundSpectrum.bin_frequency(0, bins, RATE)
	var high_edge := SoundSpectrum.bin_frequency(bins - 1, bins, RATE)
	check(low_edge > 20.0 and low_edge < 25.0 and high_edge < 24000.0 and high_edge > 22000.0,
		"las franjas van de 20 Hz a 24 kHz (centros %.1f Hz y %.0f Hz)" % [low_edge, high_edge])


# --- Calidad -------------------------------------------------------------------------------------------------

func _test_quality() -> void:
	var clean := _clean_tone(0.5, 0.5)
	var clean_found := SoundQuality.analyze(clean)
	check(clean_found.is_empty(), "un tono limpio no tiene avisos (%s)" % _codes(clean_found))
	var shot_found := SoundQuality.analyze(_shot(0.8, 0.9, 11))
	check(shot_found.is_empty(), "un disparo sintético limpio no tiene avisos: el chasquido no cuenta como clic (%s)" % _codes(shot_found))

	var cases: Dictionary = {}
	var lead := SoundClip.create(1, roundi(0.05 * RATE), RATE).inserted(roundi(0.05 * RATE), clean)
	cases[&"leading_silence"] = lead
	var cut_end := _tones([440.0], 0.5, 0.5).faded(0, roundi(0.005 * RATE), true)
	cases[&"abrupt_end"] = cut_end
	var clipped := _clean_tone(0.5, 1.6)
	for values in clipped.data:
		for i in values.size():
			values[i] = clampf(values[i], -1.0, 1.0)
	cases[&"clipping"] = clipped
	cases[&"too_quiet"] = _clean_tone(0.5, 0.05)
	var dc := _clean_tone(0.5, 0.4)
	for i in dc.data[0].size():
		dc.data[0][i] += 0.05 * minf(1.0, minf(i, dc.data[0].size() - 1 - i) / (0.05 * RATE))
	cases[&"dc_offset"] = dc
	var click := _clean_tone(0.5, 0.4)
	click.data[0][RATE / 4] += 0.5
	cases[&"click"] = click
	var unbalanced := _clean_tone(0.5, 0.5).conformed(2, RATE)
	var right := unbalanced.data[1]
	var other := _clean_tone(0.5, 0.25, 660.0).data[0]
	for i in right.size():
		right[i] = other[i]
	cases[&"stereo_imbalance"] = unbalanced
	cases[&"same_channels"] = _clean_tone(0.5, 0.5).conformed(2, RATE)
	cases[&"too_long"] = _clean_tone(21.0, 0.5)
	for code: StringName in cases:
		var found := SoundQuality.analyze(cases[code])
		var hit := {}
		for item in found:
			if item["code"] == code:
				hit = item
		var only := found.size() == 1
		var well_formed := not hit.is_empty() and hit["text"] is String and not String(hit["text"]).is_empty() \
			and hit["severity"] is int and hit["at_s"] is float
		check(well_formed and only, "calidad «%s»: se detecta solo ese aviso (%s) — %s" % [code, _codes(found), hit.get("text", "")])
	var at_click := 0.0
	for item in SoundQuality.analyze(click):
		at_click = item["at_s"]
	check(absf(at_click - 0.25) <= 0.002, "el clic se ubica donde está (%.3f s; está en 0,250 s)" % at_click)
	var empty_found := SoundQuality.analyze(SoundClip.create(1, 0, RATE))
	check(empty_found.size() == 1 and empty_found[0]["severity"] == SoundQuality.PROBLEM, "un archivo vacío es un problema")


# --- Sin saturar ---------------------------------------------------------------------------------------------

func _test_no_clipping() -> void:
	var worst := 0.0
	for peak: float in [0.999, 1.3]:
		var hot := _shot(0.5, peak, 5)
		var results: Array[SoundClip] = [
			SoundDsp.equalize(hot, 6.0, 3.0, 6.0, 40.0, 16000.0),
			SoundDsp.time_stretch(hot, 1.5),
			SoundDsp.time_stretch(hot, 0.7),
			SoundDsp.pitch_shift(hot, 5.0),
			SoundDsp.pitch_shift(hot, -7.0),
		]
		for r in results:
			worst = maxf(worst, r.peak())
	check(worst < 1.0, "ninguna herramienta deja picos en 1,0 o más, aun con originales de pico 0,999 y 1,3 (pico más alto %.3f)" % worst)


# --- Velocidad -----------------------------------------------------------------------------------------------

func _test_speed() -> void:
	var clip := _shot(1.0, 0.9, 13)
	var stereo := clip.conformed(2, RATE)
	stereo.data[1] = _shot(1.0, 0.85, 14).data[0]
	var t := Time.get_ticks_usec()
	SoundDsp.equalize(stereo, 3.0, -2.0, 4.0, 80.0, 12000.0)
	var eq_ms := _ms_since(t)
	t = Time.get_ticks_usec()
	SoundDsp.time_stretch(stereo, 1.5)
	var stretch_ms := _ms_since(t)
	t = Time.get_ticks_usec()
	SoundDsp.pitch_shift(stereo, 5.0)
	var pitch_ms := _ms_since(t)
	t = Time.get_ticks_usec()
	SoundSpectrum.compute(stereo, 512, 128)
	var spectrum_ms := _ms_since(t)
	t = Time.get_ticks_usec()
	SoundQuality.analyze(stereo)
	var quality_ms := _ms_since(t)
	print("    1 s estéreo 48 kHz: ecualizador (5 filtros + 2 cortes) %.0f ms; estirar ×1,5 %.0f ms; tono +5 %.0f ms; espectro 512×128 %.0f ms; calidad %.0f ms" % [
		eq_ms, stretch_ms, pitch_ms, spectrum_ms, quality_ms])
	# Topes generosos (la máquina de prueba puede estar ocupada): lo importante es el número impreso.
	check(eq_ms < 2000.0 and stretch_ms < 3000.0 and pitch_ms < 4000.0 and spectrum_ms < 2000.0 and quality_ms < 1500.0,
		"velocidad razonable con 1 s estéreo (ver los números arriba)")


# --- Otro hilo -----------------------------------------------------------------------------------------------

func _test_threads() -> void:
	var clip := _shot(0.5, 0.9, 21).conformed(2, RATE)
	var holder: Array = []
	var task := WorkerThreadPool.add_task(func() -> void:
		holder.append(SoundDsp.equalize(clip, 4.0, 0.0, -3.0, 60.0, 0.0))
		holder.append(SoundDsp.time_stretch(clip, 1.3))
		holder.append(SoundDsp.pitch_shift(clip, -4.0))
		holder.append(SoundSpectrum.compute(clip, 64, 48))
		holder.append(SoundQuality.analyze(clip)))
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var same := holder.size() == 5
	if same:
		same = (holder[0] as SoundClip).data[0] == SoundDsp.equalize(clip, 4.0, 0.0, -3.0, 60.0, 0.0).data[0] \
			and (holder[1] as SoundClip).data[0] == SoundDsp.time_stretch(clip, 1.3).data[0] \
			and (holder[2] as SoundClip).data[0] == SoundDsp.pitch_shift(clip, -4.0).data[0] \
			and holder[3] == SoundSpectrum.compute(clip, 64, 48) \
			and (holder[4] as Array).size() == SoundQuality.analyze(clip).size()
	check(same, "en otro hilo (WorkerThreadPool) las cinco herramientas dan lo mismo que en el principal")


# --- Ayudas --------------------------------------------------------------------------------------------------

## Suma de tonos (seno), cada uno de amplitud `amp`, mono.
static func _tones(freqs: Array, seconds: float, amp: float) -> SoundClip:
	var frames := roundi(seconds * RATE)
	var values := PackedFloat32Array()
	values.resize(frames)
	for i in frames:
		var t := float(i) / RATE
		var v := 0.0
		for f in freqs:
			v += sin(TAU * float(f) * t)
		values[i] = v * amp
	return SoundClip.from_channels([values], RATE)


## Tono con fundidos de 5 ms (entrada) y 50 ms (salida): sin clics ni cortes.
static func _clean_tone(seconds: float, amp: float, hz: float = 440.0) -> SoundClip:
	var clip := _tones([hz], seconds, amp)
	var n := clip.frame_count()
	clip = clip.faded(0, roundi(0.005 * RATE), true)
	return clip.faded(n - roundi(0.05 * RATE), n, false)


## Nivel (dB) de la frecuencia `hz` en la mitad central del primer canal (Goertzel con ventana Hann).
static func _tone_db(clip: SoundClip, hz: float) -> float:
	var values := clip.data[0]
	var a := values.size() / 4
	var b := values.size() * 3 / 4
	var length := b - a
	var w := TAU * hz / clip.rate
	var coeff := 2.0 * cos(w)
	var s1 := 0.0
	var s2 := 0.0
	for i in length:
		var window := 0.5 - 0.5 * cos(TAU * float(i) / float(length))
		var s := values[a + i] * window + coeff * s1 - s2
		s2 = s1
		s1 = s
	var power := s1 * s1 + s2 * s2 - coeff * s1 * s2
	return 10.0 * log(maxf(power, 1e-30)) / log(10.0)


## Frecuencia (Hz) por los cruces por cero de subida en la mitad central (con interpolación).
static func _zero_crossing_hz(clip: SoundClip) -> float:
	var values := clip.data[0]
	var a := values.size() / 4
	var b := values.size() * 3 / 4
	var first := -1.0
	var last := -1.0
	var count := 0
	for i in range(a + 1, b):
		if values[i - 1] < 0.0 and values[i] >= 0.0:
			var at := float(i - 1) + values[i - 1] / (values[i - 1] - values[i])
			if first < 0.0:
				first = at
			last = at
			count += 1
	if count < 2:
		return 0.0
	return float(count - 1) * clip.rate / (last - first)


static func _bin_of(hz: float, bins: int, rate: int) -> int:
	return clampi(floori(log(hz / SoundSpectrum.MIN_HZ) / log(0.5 * rate / SoundSpectrum.MIN_HZ) * bins), 0, bins - 1)


static func _first_above(clip: SoundClip, level: float) -> int:
	var values := clip.data[0]
	for i in values.size():
		if absf(values[i]) >= level:
			return i
	return -1


static func _codes(found: Array[Dictionary]) -> String:
	var names: Array[String] = []
	for item in found:
		names.append(String(item["code"]))
	return ", ".join(names) if not names.is_empty() else "ninguno"


static func _ms_since(t: int) -> float:
	return (Time.get_ticks_usec() - t) / 1000.0


## Disparo sintético como en test_sound_variants (golpe grave + chasquido de ruido + cola), con un
## fundido de 30 ms al final; pico en `peak`.
static func _shot(seconds: float, peak: float, seed: int) -> SoundClip:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var frames := roundi(seconds * RATE)
	var values := PackedFloat32Array()
	values.resize(frames)
	var onset := roundi(0.01 * RATE)
	var brown := 0.0
	for i in range(onset, frames):
		var t := float(i - onset) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		brown = brown * 0.97 + noise * 0.03
		var crack := noise * exp(-t / 0.012)
		var body := sin(TAU * 60.0 * t) * exp(-t / 0.05) * 0.8
		var tail := (noise * 0.3 + brown * 4.0) * 0.15 * exp(-t / (seconds * 0.3))
		values[i] = crack + body + tail
	var clip := SoundClip.from_channels([values], RATE)
	var top := clip.peak()
	clip = clip.with_gain(linear_to_db(peak / top), 0, frames)
	return clip.faded(frames - roundi(0.03 * RATE), frames, false)

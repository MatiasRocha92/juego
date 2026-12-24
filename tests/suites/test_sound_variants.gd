extends TestSuite

## JUG-206: «Crear variantes» saca de una grabación varias versiones distintas pero creíbles: distintas
## entre sí y del original, con el mismo volumen percibido, sin saturar, siempre iguales con la misma
## semilla, tantas como se pidan, copias con fuerza 0, y se pueden hacer en otro hilo. Solo datos: no
## se escucha nada (eso queda para el usuario con auriculares).

const RATE: int = 48000
const STRENGTHS: Array[float] = [0.3, 0.6, 1.0]
const COUNT: int = 6
## Diferencia mínima (dB, energía de la resta / energía del sonido) para decir que dos versiones son
## distintas: −20 dB es una diferencia clara a la escucha; el ruido de redondeo queda por debajo de −90.
const MIN_DIFFERENCE_DB: float = -20.0
const MAX_LOUDNESS_ERROR_DB: float = 1.0


func run() -> void:
	var shot := _synthetic_shot(0.8, 0.891, 11)
	var reference := SoundVariantMaker.loudness_db(shot)
	var reference_rms := _gated_rms_db(shot)

	# Cuántas: las pedidas (y ninguna con 0).
	check(SoundVariantMaker.make(shot, COUNT, 0.6, 1).size() == COUNT, "salen las %d versiones pedidas" % COUNT)
	check(SoundVariantMaker.make(shot, 1, 0.6, 1).size() == 1 and SoundVariantMaker.make(shot, 0, 0.6, 1).is_empty(),
		"con 1 sale una; con 0, ninguna")

	for strength in STRENGTHS:
		var t0 := Time.get_ticks_usec()
		var variants := SoundVariantMaker.make(shot, COUNT, strength, 42)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var worst_vs_original := 0.0
		var worst_between := 0.0
		var worst_loudness := 0.0
		var worst_rms := 0.0
		var top := 0.0
		var longest := 0.0
		for i in variants.size():
			var v := variants[i]
			worst_vs_original = minf(worst_vs_original, SoundVariantMaker.difference_db(shot, v))
			for j in range(i + 1, variants.size()):
				worst_between = minf(worst_between, SoundVariantMaker.difference_db(v, variants[j]))
			worst_loudness = maxf(worst_loudness, absf(SoundVariantMaker.loudness_db(v) - reference))
			worst_rms = maxf(worst_rms, absf(_gated_rms_db(v) - reference_rms))
			top = maxf(top, v.peak())
			longest = maxf(longest, absf(float(v.frame_count()) / float(shot.frame_count()) - 1.0))
		var label := "fuerza %s" % str(strength)
		check(worst_vs_original > MIN_DIFFERENCE_DB, "%s: todas se diferencian del original (la más parecida a %.1f dB)" % [label, worst_vs_original])
		check(worst_between > MIN_DIFFERENCE_DB, "%s: se diferencian entre sí (el par más parecido a %.1f dB)" % [label, worst_between])
		check(worst_loudness <= MAX_LOUDNESS_ERROR_DB, "%s: mismo volumen que el original según el generador (peor diferencia %.2f dB)" % [label, worst_loudness])
		check(worst_rms <= MAX_LOUDNESS_ERROR_DB, "%s: mismo volumen RMS que el original, sin contar el silencio (peor diferencia %.2f dB)" % [label, worst_rms])
		check(top <= 1.0 and top <= SoundVariantMaker.PEAK_CEILING + 0.0001, "%s: ningún pico llega a 1,0 (pico más alto %.3f)" % [label, top])
		check(longest <= 0.45, "%s: el largo cambia poco (como mucho %d %%)" % [label, roundi(longest * 100.0)])
		print("    %s: %d versiones de 0,8 s en %.0f ms" % [label, COUNT, ms])

	# Fuerza 0: copias.
	var copies := SoundVariantMaker.make(shot, 3, 0.0, 5)
	var copy_diff := SoundVariantMaker.SILENCE_DB
	var same_length := true
	for v in copies:
		copy_diff = maxf(copy_diff, SoundVariantMaker.difference_db(shot, v))
		same_length = same_length and v.frame_count() == shot.frame_count()
	check(same_length and copy_diff < -80.0, "con fuerza 0 salen copias (diferencia %.0f dB, mismo largo: %s)" % [copy_diff, same_length])

	# La misma semilla, las mismas versiones; otra semilla, otras.
	var a := SoundVariantMaker.make(shot, 4, 0.6, 99)
	var b := SoundVariantMaker.make(shot, 4, 0.6, 99)
	var c := SoundVariantMaker.make(shot, 4, 0.6, 100)
	var identical := true
	for i in a.size():
		identical = identical and a[i].data[0] == b[i].data[0]
	check(identical, "la misma semilla da exactamente las mismas versiones")
	check(SoundVariantMaker.difference_db(a[0], c[0]) > MIN_DIFFERENCE_DB, "otra semilla da otras versiones")

	# Un original muy fuerte (pico 0,999) y uno que ya satura (1,3, sin guardar): igual no pasan el techo.
	for loud: float in [0.999, 1.3]:
		var hot := _synthetic_shot(0.5, loud, 3)
		var hot_top := 0.0
		for v in SoundVariantMaker.make(hot, 5, 1.0, 8):
			hot_top = maxf(hot_top, v.peak())
		check(hot_top <= SoundVariantMaker.PEAK_CEILING + 0.0001, "original con pico %s: las versiones no saturan (pico %.3f)" % [str(loud), hot_top])

	# Estéreo: conserva los dos canales.
	var stereo := shot.conformed(2, RATE)
	var stereo_variants := SoundVariantMaker.make(stereo, 2, 0.6, 4)
	check(stereo_variants[0].channel_count() == 2 and stereo_variants[0].data[0].size() == stereo_variants[0].data[1].size(),
		"un sonido estéreo da versiones estéreo")

	# Vacío: copias vacías (no se rompe).
	var empty := SoundClip.create(1, 0, RATE)
	check(SoundVariantMaker.make(empty, 2, 1.0, 1).size() == 2, "un sonido vacío no rompe nada")

	# Plan en palabras: tono dentro de ±1,5 semitonos con fuerza 1 y repartido (dos nunca iguales).
	var plan := SoundVariantMaker.plan(8, 1.0, 3)
	var tones: Array[float] = []
	var in_range := true
	for item in plan:
		var semitones := float(item["semitones"])
		in_range = in_range and absf(semitones) <= SoundVariantMaker.MAX_SEMITONES + 0.0001
		tones.append(semitones)
	tones.sort()
	var min_gap := INF
	for i in range(1, tones.size()):
		min_gap = minf(min_gap, tones[i] - tones[i - 1])
	check(in_range and min_gap > 0.05, "el tono queda dentro de ±1,5 semitonos y repartido (separación mínima %.2f)" % min_gap)

	# Otro hilo: 3 s, el mismo resultado que en el hilo principal, sin tocar la escena.
	var long_clip := _synthetic_shot(3.0, 0.891, 21)
	var holder: Array = []
	var t1 := Time.get_ticks_usec()
	var task := WorkerThreadPool.add_task(func() -> void: holder.append(SoundVariantMaker.make(long_clip, 4, 0.6, 77)))
	var waited_frames := 0
	while not WorkerThreadPool.is_task_completed(task):
		waited_frames += 1
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var thread_ms := (Time.get_ticks_usec() - t1) / 1000.0
	var threaded: Array[SoundClip] = []
	if not holder.is_empty():
		threaded.assign(holder[0])
	var direct := SoundVariantMaker.make(long_clip, 4, 0.6, 77)
	var same := threaded.size() == direct.size()
	for i in mini(threaded.size(), direct.size()):
		same = same and threaded[i].data[0] == direct[i].data[0]
	check(same, "en otro hilo (WorkerThreadPool) da lo mismo que en el principal: 4 versiones de 3 s en %.0f ms, %d cuadros esperando" % [thread_ms, waited_frames])


## Disparo sintético: golpe grave (60 Hz que cae rápido) + ruido con caída exponencial y una cola
## larga; pico en `peak`. Determinista por `seed`.
static func _synthetic_shot(seconds: float, peak: float, seed: int) -> SoundClip:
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
	return clip.with_gain(linear_to_db(peak / top), 0, frames) if top > 0.0 else clip


## RMS común (sin pesar), solo de los bloques de 20 ms a menos de 20 dB del más fuerte (sin el silencio).
static func _gated_rms_db(clip: SoundClip) -> float:
	var block := roundi(0.02 * clip.rate)
	var blocks := ceili(float(clip.frame_count()) / block)
	var energy := PackedFloat64Array()
	energy.resize(blocks)
	for values in clip.data:
		for i in values.size():
			energy[i / block] += values[i] * values[i]
	var loudest := 0.0
	for e in energy:
		loudest = maxf(loudest, e)
	var gate := loudest * 0.01
	var total := 0.0
	var used := 0
	for e in energy:
		if e >= gate:
			total += e
			used += 1
	return 10.0 * log(total / (used * block)) / log(10.0)

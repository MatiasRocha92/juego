extends SceneTree

## JUG-190 (S-1b), experimento de la mezcla. Mide la señal que sale por el Master con un
## AudioEffectCapture puesto al final de la cadena (después del limitador).
##   A. Robo de voz: un tono de 220 Hz suena fuerte y a los 0,5 s otro sonido le quita la voz. Si el
##      corte fuera seco, entre dos muestras seguidas la señal saltaría casi todo su alto (un clic).
##      Se mide el salto más grande entre muestras alrededor del corte y cuánto dura la bajada.
##   B. Saturación: 5 s de tiroteo de prueba (300 disparos por segundo de 0 a 300 m) con explosiones
##      a 20 m. Se mide el pico de la salida: no debe pasar el techo del limitador (−1 dB).
## Uso: Godot [--headless] --path . --script res://tools/probe_sound_steal.gd

const TONE_HZ: float = 220.0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var mix_rate := AudioServer.get_mix_rate()
	print("Controlador de audio: %s, %d Hz" % [AudioServer.get_driver_name(), mix_rate])
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 40, 30)
	world.add_child(camera)
	camera.make_current()
	var settings := SoundMixSettings.new()
	settings.max_voices = 1
	var service := SoundService.new()
	root.add_child(service)
	service.setup(null, 1, settings)
	service.set_listener_point(Vector3.ZERO)
	await process_frame
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 4.0
	var master := AudioServer.get_bus_index(SoundMixer.MASTER)
	AudioServer.add_bus_effect(master, capture, -1)

	# A. Robo de voz.
	var tone := SoundEventDefinition.new()
	tone.event_id = "probe_tone"
	tone.category = SoundEventDefinition.Category.WEAPONS
	tone.pitch_random_semitones = 0.0
	tone.volume_db = -3.0
	tone.variants.append(TestTones.tone(TONE_HZ, 2.0))
	var thief := SoundEventDefinition.new()
	thief.event_id = "probe_thief"
	# Categoría fuera de la mezcla HDR: si no, un sonido casi mudo queda «tapado» y no roba.
	thief.category = SoundEventDefinition.Category.VOICES
	thief.priority = 100
	# Casi mudo: lo que se oye después del corte es solo la bajada del tono robado.
	thief.volume_db = -80.0
	thief.variants.append(TestTones.click())
	service.play_cue(tone, Vector3(0, 0, 0))
	await create_timer(0.5).timeout
	capture.clear_buffer()
	await create_timer(0.1).timeout
	var report := service.play_cue(thief, Vector3(1, 0, 0))
	await create_timer(0.3).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	var steady_step := 0.0
	var cut_step := 0.0
	var peak := 0.0
	var cut_at := -1
	var silent_at := -1
	for i in range(1, frames.size()):
		var value := absf(frames[i].x)
		var step := absf(frames[i].x - frames[i - 1].x)
		peak = maxf(peak, value)
		if cut_at < 0:
			steady_step = maxf(steady_step, step)
	# El corte: la primera ventana de un ciclo donde la señal ya no llega a la mitad de su alto.
	var cycle := int(mix_rate / TONE_HZ)
	for i in range(0, frames.size() - cycle):
		var window_peak := 0.0
		for j in cycle:
			window_peak = maxf(window_peak, absf(frames[i + j].x))
		if cut_at < 0 and window_peak < peak * 0.9:
			cut_at = i
		if cut_at >= 0 and window_peak < peak * 0.01:
			silent_at = i + cycle
			break
	var fade_ms := (silent_at - cut_at) * 1000.0 / mix_rate if silent_at > 0 and cut_at >= 0 else -1.0
	if cut_at >= 0:
		for i in range(maxi(cut_at, 1), mini(frames.size(), cut_at + 4 * cycle)):
			cut_step = maxf(cut_step, absf(frames[i].x - frames[i - 1].x))
	var expected_step := peak * TAU * TONE_HZ / mix_rate
	print("A. Robo de voz (%s): pico del tono %.3f; salto máximo entre muestras sonando %.4f (esperado %.4f); en el corte %.4f; bajada hasta silencio %.1f ms"
		% [report.outcome_text(), peak, steady_step, expected_step, cut_step, fade_ms])
	var steal_ok := report.stole_from == "probe_tone" and cut_step <= steady_step * 1.5 and fade_ms > 2.0
	print("   %s" % ("sin clic: el corte es una bajada, no un salto" if steal_ok else "REVISAR: el corte salta más que la señal normal"))
	service.queue_free()
	await process_frame

	# B. Saturación con tiroteo y explosiones.
	var full := SoundService.new()
	root.add_child(full)
	full.setup(null, VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	full.set_listener_point(Vector3.ZERO)
	var shot := SoundEventDefinition.new()
	shot.event_id = "probe_shot"
	shot.category = SoundEventDefinition.Category.WEAPONS
	shot.volume_db = 0.0
	shot.max_instances = 16
	for i in 3:
		shot.variants.append(TestTones.shot(i))
	var blast := SoundEventDefinition.new()
	blast.event_id = "probe_blast"
	blast.category = SoundEventDefinition.Category.EXPLOSIONS
	blast.priority = 80
	blast.volume_db = 12.0
	for i in 3:
		blast.variants.append(TestTones.boom(i))
	var outcomes: Dictionary = {}
	full.cue_played.connect(func(r: SoundCueReport) -> void:
		outcomes[r.outcome_text()] = int(outcomes.get(r.outcome_text(), 0)) + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 190
	capture.clear_buffer()
	var out_peak := 0.0
	var over := 0
	var ceiling := db_to_linear(settings.limiter_ceiling_db)
	var carry := 0.0
	var elapsed := 0.0
	var next_blast := 1.0
	var peak_voices := 0
	while elapsed < 5.0:
		var delta := 1.0 / 60.0
		carry += 300.0 * delta
		while carry >= 1.0:
			carry -= 1.0
			var angle := rng.randf() * TAU
			full.play_cue(shot, Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(5.0, 300.0))
		if elapsed >= next_blast:
			full.play_cue(blast, Vector3(20, 0, rng.randf_range(-5.0, 5.0)))
			next_blast += 1.5
		await process_frame
		elapsed += delta
		peak_voices = maxi(peak_voices, full.voices.active_count())
		for frame in capture.get_buffer(capture.get_frames_available()):
			var value := maxf(absf(frame.x), absf(frame.y))
			out_peak = maxf(out_peak, value)
			over += 1 if value > ceiling + 0.001 else 0
	print("B. Tiroteo de prueba 5 s (300 por segundo, 0–300 m) con 3 explosiones a 20 m: pico de salida %.1f dB (techo %.1f dB), muestras por encima del techo: %d; voces a la vez como máximo %d"
		% [linear_to_db(out_peak), settings.limiter_ceiling_db, over, peak_voices])
	print("   resultado de cada sonido: %s" % outcomes)
	AudioServer.remove_bus_effect(master, AudioServer.get_bus_effect_count(master) - 1)
	var ok := steal_ok and over == 0
	print("RESULTADO: %s" % ("OK" if ok else "REVISAR"))
	quit(0 if ok else 1)

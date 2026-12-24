extends SceneTree

## JUG-190 (S-1b): demostración para ESCUCHAR la mezcla, con auriculares o parlantes. Dura ~40 s y
## anuncia en la consola cada parte. Los sonidos son de prueba (ruido y golpes generados por código):
## sirven para oír las reglas de la mezcla, no para juzgar el realismo.
##   1. Variantes: la misma explosión 6 veces: no se repite la misma grabación y el tono varía un poco.
##   2. Tiroteo: 300 disparos por segundo alrededor, de 10 a 400 m: no distorsiona y se oyen los cercanos.
##   3. HDR: tiroteo lejano (200–600 m) y una explosión a 20 m: los disparos lejanos se apagan un
##      momento y vuelven.
##   4. Cámara lenta «seguir»: todo grave y lento (×0,25).
##   5. Cámara lenta «silenciar»: el sonido baja a silencio y vuelve al terminar.
## Uso: Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_mix.gd

var _service: SoundService
var _shot: SoundEventDefinition
var _far_shot: SoundEventDefinition
var _blast: SoundEventDefinition
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	print("Controlador de audio: %s" % AudioServer.get_driver_name())
	var world := Node3D.new()
	root.add_child(world)
	# Sin una Camera3D en el viewport los reproductores 3D no suenan.
	var camera := Camera3D.new()
	camera.position = Vector3(0, 30, 20)
	world.add_child(camera)
	camera.make_current()
	_service = SoundService.new()
	root.add_child(_service)
	_service.setup(null, VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	_service.set_listener_point(Vector3.ZERO, 15.0)
	_rng.seed = 2026
	_make_definitions()
	_service.cue_played.connect(func(report: SoundCueReport) -> void:
		if report.event_id == "demo_blast" and report.outcome == SoundCueReport.Outcome.PLAYED:
			print("   explosión: grabación %d, tono %+.2f semitonos" % [report.variant + 1, report.semitones]))
	await _wait(1.0)

	print("\n1. VARIANTES: la misma explosión 6 veces, a 40 m adelante a la izquierda.")
	print("   Escuchar: no suena la misma dos veces seguidas; el tono cambia un poco.")
	for i in 6:
		_service.play_cue(_blast, Vector3(-30, 0, -26))
		await _wait(1.3)
	await _wait(1.0)

	print("\n2. TIROTEO: 300 disparos por segundo alrededor, de 10 a 400 m, durante 5 s.")
	print("   Escuchar: no distorsiona ni cruje; mandan los disparos cercanos.")
	await _firefight(5.0, 10.0, 400.0, _shot)
	await _wait(1.5)

	print("\n3. HDR: tiroteo lejano (200 a 600 m); a los 2 s, una explosión a 20 m.")
	print("   Escuchar: tras la explosión, el tiroteo lejano se apaga un momento y vuelve solo.")
	var masked_before := _count_masked()
	_firefight_async(6.0, 200.0, 600.0, _far_shot)
	await _wait(2.0)
	_service.play_cue(_blast, Vector3(20, 0, 0))
	await _wait(4.5)
	print("   disparos tapados por la explosión: %d" % (_count_masked() - masked_before))
	await _wait(1.0)

	print("\n4. CÁMARA LENTA «seguir» (×0,25): tiroteo y explosión, graves y lentos, 6 s de reloj real.")
	Engine.time_scale = 0.25
	_firefight_async(6.0, 10.0, 300.0, _shot)
	await _wait(1.0)
	_service.play_cue(_blast, Vector3(-15, 0, 5))
	await _wait(5.0)
	Engine.time_scale = 1.0
	_service.clear()
	await _wait(1.5)

	print("\n5. CÁMARA LENTA «silenciar»: tiroteo normal 2 s; luego cámara lenta: el sonido baja a silencio.")
	print("   Al volver a velocidad normal (a los 3 s), el sonido vuelve.")
	_service.settings.slow_motion_audio = SoundMixSettings.SlowMotionAudio.MUTE
	_firefight_async(7.0, 10.0, 300.0, _shot)
	await _wait(2.0)
	Engine.time_scale = 0.25
	await _wait(3.0)
	Engine.time_scale = 1.0
	await _wait(2.5)
	_service.settings.slow_motion_audio = SoundMixSettings.SlowMotionAudio.FOLLOW
	print("\nFin. Robos de voz durante la demostración: %d" % _service.voices.steal_count)
	_service.clear()
	_service.queue_free()
	await _wait(0.5)
	quit(0)


func _make_definitions() -> void:
	_shot = SoundEventDefinition.new()
	_shot.event_id = "demo_shot"
	_shot.category = SoundEventDefinition.Category.WEAPONS
	_shot.volume_db = -6.0
	_shot.pitch_random_semitones = 0.8
	_shot.max_instances = 16
	for i in 3:
		_shot.variants.append(TestTones.shot(i))
	_far_shot = _shot.duplicate()
	_far_shot.event_id = "demo_far_shot"
	_far_shot.volume_db = -10.0
	_far_shot.variants = _shot.variants.duplicate()
	_blast = SoundEventDefinition.new()
	_blast.event_id = "demo_blast"
	_blast.category = SoundEventDefinition.Category.EXPLOSIONS
	_blast.priority = 80
	_blast.volume_db = 6.0
	_blast.pitch_random_semitones = 1.0
	for i in 3:
		_blast.variants.append(TestTones.boom(i))


## Espera `seconds` de tiempo real (no se estira con la cámara lenta).
func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _firefight(seconds: float, near_m: float, far_m: float, definition: SoundEventDefinition) -> void:
	var carry := 0.0
	var start := Time.get_ticks_msec()
	var last := start
	while Time.get_ticks_msec() - start < seconds * 1000.0:
		var now := Time.get_ticks_msec()
		carry += 300.0 * (now - last) / 1000.0
		last = now
		while carry >= 1.0:
			carry -= 1.0
			var angle := _rng.randf() * TAU
			_service.play_cue(definition, Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(near_m, far_m))
		await process_frame


func _firefight_async(seconds: float, near_m: float, far_m: float, definition: SoundEventDefinition) -> void:
	_firefight(seconds, near_m, far_m, definition)


var _masked: int = 0
var _masked_hooked: bool = false


func _count_masked() -> int:
	if not _masked_hooked:
		_masked_hooked = true
		_service.cue_played.connect(func(report: SoundCueReport) -> void:
			if report.outcome == SoundCueReport.Outcome.MASKED:
				_masked += 1)
	return _masked

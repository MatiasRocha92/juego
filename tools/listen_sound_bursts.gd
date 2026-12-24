extends SceneTree

## JUG-209: demostración para ESCUCHAR la firma por tirador, las ráfagas que cortan la cola y la
## andanada del Grad completa, con auriculares. Dura ~75 s y anuncia en la consola cada parte. Los
## sonidos son de prueba (generados por código), salvo el fusil si tiene ficha en `assets/sound/`.
##   1. Dos soldados con el mismo fusil, a 25 m a la izquierda y a la derecha, disparan por turnos:
##      se distinguen un poco (tono, volumen, grabaciones y, desde JUG-212, «color»: uno más oscuro,
##      más brillante o más hueco). Luego el mismo soldado tres veces: igual.
##   2. Lo mismo con la «Firma por tirador» en 0: los dos suenan igual.
##   3. Ráfaga de 6 tiros a 120 m con el corte de colas encendido (solo la última cola suena entera) y
##      apagado (las colas se amontonan). El golpe de cada tiro suena siempre.
##   4. Andanada del Grad (12 cohetes cada 0,5 s) a 150 m: 12 lanzamientos lejanos, los soplidos y las
##      12 explosiones (con las fichas que haya, o los sonidos de prueba).
## Uso: Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_bursts.gd

var _service: SoundService
var _rifle: WeaponDefinition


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
	_service.set_listener_point(Vector3.ZERO, 10.0)
	# JUG-212: el color de cada soldado se calcula al primer disparo (en el juego, en otro hilo).
	_service.colors.synchronous = true
	_rifle = load("res://content/definitions/weapons/rifle_provisional.tres")
	var definition := _service.shots.shot_definition(_rifle)
	await _wait(1.0)

	var left := Vector3(-25, 1.5, -5)
	var right := Vector3(25, 1.5, -5)
	print("\n1. FIRMA POR TIRADOR (%.2f): soldado A a la izquierda y soldado B a la derecha, mismo fusil, por turnos." % definition.shooter_signature)
	for i in 4:
		_shot(left, "SOL-DEMO-A")
		await _wait(0.9)
		_shot(right, "SOL-DEMO-B")
		await _wait(0.9)
	_print_signature(definition, "SOL-DEMO-A")
	_print_signature(definition, "SOL-DEMO-B")
	print("   El mismo soldado A tres veces, al frente: suena igual cada vez.")
	for i in 3:
		_shot(Vector3(0, 1.5, -25), "SOL-DEMO-A")
		await _wait(0.9)
	await _wait(1.0)

	var saved := definition.shooter_signature
	print("\n2. SIN FIRMA (perilla en 0): A y B suenan igual (solo el azar de cada tiro).")
	definition.shooter_signature = 0.0
	for i in 3:
		_shot(left, "SOL-DEMO-A")
		await _wait(0.9)
		_shot(right, "SOL-DEMO-B")
		await _wait(0.9)
	definition.shooter_signature = saved
	await _wait(1.0)

	var saved_window := definition.burst_tail_window_s
	var far := Vector3(0, 1.5, -120)
	print("\n3. RÁFAGAS a 120 m: 6 tiros cada 0,1 s. Primero con el corte de colas (%.2f s, %d ms): solo la última cola suena entera."
		% [definition.burst_tail_window_s, roundi(definition.burst_tail_fade_ms)])
	for burst in 2:
		var cuts_before := _service.burst_tail_cuts
		for i in 6:
			_shot(far, "SOL-DEMO-C")
			await _wait(0.1)
		await _wait(3.0)
		print("   colas cortadas: %d" % (_service.burst_tail_cuts - cuts_before))
		if burst == 0:
			print("   Ahora sin el corte (ventana 0): las colas se amontonan.")
			definition.burst_tail_window_s = 0.0
	definition.burst_tail_window_s = saved_window
	await _wait(1.0)

	print("\n4. ANDANADA DEL GRAD a 150 m: 12 cohetes cada 0,5 s (lanzamientos a 1,5 km, soplidos y explosiones).")
	var grad_def: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_grad_122.tres")
	var explosions := ExplosionService.new()
	root.add_child(explosions)
	_service.connect_explosions(explosions)
	var counts := {}
	_service.cue_played.connect(func(report: SoundCueReport) -> void:
		if report.outcome == SoundCueReport.Outcome.PLAYED:
			counts[report.event_id] = int(counts.get(report.event_id, 0)) + 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 209
	var targets: Array[Vector3] = []
	for i in 12:
		targets.append(Vector3(rng.randf_range(-40, 40), ExplosionService.ORIGIN_LIFT, -150.0 + rng.randf_range(-30, 30)))
	var start := Time.get_ticks_msec()
	var launched := 0
	var exploded := 0
	while exploded < 12:
		var elapsed := (Time.get_ticks_msec() - start) / 1000.0
		while launched < 12 and elapsed >= launched * 0.5:
			_service.play_incoming(grad_def, Vector3(300, 0, 1500), targets[launched], 6.0)
			launched += 1
		while exploded < 12 and elapsed >= exploded * 0.5 + 6.0:
			var report := ExplosionService.ExplosionReport.new()
			report.explosive_id = grad_def.explosive_id
			report.definition = grad_def
			report.origin = targets[exploded]
			explosions.exploded.emit(report)
			exploded += 1
		await process_frame
	await _wait(5.0)
	print("   sonaron: %s; voces tomadas por el robo de colas: %d" % [counts, _service.voices.tail_steal_count])
	print("\nFin.")
	_service.clear()
	_service.queue_free()
	explosions.queue_free()
	await _wait(0.5)
	quit(0)


func _shot(origin: Vector3, shooter: String) -> void:
	# La bala va hacia adelante y se aleja del punto de escucha (sin crack).
	_service.play_shot(origin, origin + Vector3(0, -1.4, -30), _rifle, shooter)


func _print_signature(definition: SoundEventDefinition, shooter: String) -> void:
	var key := SoundVariantPicker.shooter_key(shooter)
	var signature := SoundVariantPicker.signature_of(key, definition.shooter_signature)
	var subset := SoundVariantPicker.signature_subset(key, definition.variants.size())
	var color_names := ["original", "más oscuro", "más brillante", "más hueco"]
	print("   %s: tono %+.2f semitonos, volumen %+.2f dB, grabaciones preferidas %d a %d de %d, color %s"
		% [shooter, signature.x, signature.y, subset.x + 1, (subset.x + subset.y - 1) % maxi(definition.variants.size(), 1) + 1,
			definition.variants.size(), color_names[SoundColorCache.color_of(key)]])


## Espera `seconds` de tiempo real.
func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

extends SceneTree

## JUG-194 (S-2) y JUG-192 (S-1c): demostración para ESCUCHAR los disparos y la lejanía, con
## auriculares. Dura ~70 s y anuncia en la consola cada parte. Los sonidos son de prueba (generados
## por código): sirven para oír las reglas, no para juzgar el realismo.
##   1. Disparos cerca (10 m): estampido + mecánica del arma.
##   2. Te disparan desde 200 m y la bala pasa a 3 m: primero el crack (latigazo agudo), después el
##      estampido del arma («crack… bum»).
##   3. Impactos por material a 15 m: tierra, ladrillo, metal, madera, cuerpo.
##   4. Lejanía: la misma explosión a 20, 150, 500 y 1500 m: más grave, menos seca, más eco y más tarde.
##   5. Entornos: la misma explosión a 300 m en campo abierto, pueblo y bosque.
##   6. Zoom: explosión a 100 m con la cámara cerca y lejos: suena más lejana; la demora es la misma.
##   7. Tiroteo de fondo: combate lejano al norte (fuerte) y al este (suave), con disparos cercanos sueltos.
## Uso: Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_shots.gd

var _service: SoundService
var _rng := RandomNumberGenerator.new()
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
	_rng.seed = 194
	_rifle = load("res://content/definitions/weapons/rifle_provisional.tres")
	var targets := _make_targets(world)
	await _wait(1.0)

	print("\n1. DISPAROS CERCA: 5 disparos a 10 m a la derecha. Escuchar el estampido y el clic-clac de la mecánica.")
	for i in 5:
		_service.play_shot(Vector3(10, 1.5, 0), Vector3(10, 1.5, -50), _rifle)
		await _wait(0.6)
	await _wait(1.0)

	print("\n2. CRACK: te disparan desde 200 m (adelante) y la bala pasa a 3 m. Primero el latigazo, después el estampido.")
	for i in 4:
		_service.play_shot(Vector3(3, 1.5, -200), Vector3(3, 1.5, 60), null)
		await _wait(1.5)
	await _wait(0.5)

	print("\n3. IMPACTOS a 15 m (el disparo es lejano y no se oye): tierra, ladrillo, metal, madera, cuerpo.")
	var heard := func(report: SoundCueReport) -> void:
		if not report.material.is_empty():
			print("      material detectado: %s" % report.material)
	_service.cue_scheduled.connect(heard)
	for material in ["dirt", "brick", "metal", "wood", "body"]:
		print("   %s" % material)
		var target: Vector3 = targets[material]
		for i in 3:
			_service.shots._impact(target + Vector3(0, 0, -30), target, 900.0, _service.listener)
			await _wait(0.5)
		await _wait(0.4)
	_service.cue_scheduled.disconnect(heard)
	await _wait(1.0)

	print("\n4. LEJANÍA: la misma explosión a 20, 150, 500 y 1500 m (adelante). Más grave, menos seca, más eco y más tarde.")
	for distance in [20.0, 150.0, 500.0, 1500.0]:
		print("   %d m (llega %.1f s después)" % [distance, distance / 343.0])
		_service.play_cue(_service.test_explosion, Vector3(0, 0, -distance))
		await _wait(2.5 + distance / 343.0)

	print("\n5. ENTORNOS: explosión a 300 m en campo abierto, pueblo y bosque. Cambia el eco.")
	for space in [SoundMixer.EchoSpace.FIELD, SoundMixer.EchoSpace.TOWN, SoundMixer.EchoSpace.FOREST]:
		print("   %s" % SoundMixer.ENVIRONMENT_TEXT[space])
		_service.set_environment(space)
		_service.play_cue(_service.test_explosion, Vector3(-200, 0, -224))
		await _wait(4.0)
	_service.set_environment(SoundMixer.EchoSpace.FIELD)

	print("\n6. ZOOM: explosión a 100 m con la cámara cerca (10 m de alto) y lejos (70 m). La demora no cambia.")
	for height in [10.0, 70.0]:
		print("   cámara a %d m" % height)
		_service.set_listener_point(Vector3.ZERO, height)
		_service.play_cue(_service.test_explosion, Vector3(100, 0, 0))
		await _wait(3.0)
	_service.set_listener_point(Vector3.ZERO, 10.0)

	print("\n7. TIROTEO DE FONDO: combate lejano al norte (600 m, mucho) y al este (1000 m, poco), y a veces un disparo cerca.")
	var start := Time.get_ticks_msec()
	var carry := 0.0
	var last := start
	while Time.get_ticks_msec() - start < 9000:
		var now := Time.get_ticks_msec()
		carry += 250.0 * (now - last) / 1000.0
		last = now
		while carry >= 1.0:
			carry -= 1.0
			var north := _rng.randf() < 0.85
			var center := Vector3(0, 0, -600) if north else Vector3(1000, 0, 0)
			var origin := center + Vector3(_rng.randf_range(-150, 150), 1.5, _rng.randf_range(-150, 150))
			_service.play_shot(origin, origin + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * 60.0, _rifle)
		if _rng.randf() < 0.03:
			var near := Vector3(_rng.randf_range(-80, 80), 1.5, _rng.randf_range(-80, 80))
			_service.play_shot(near, near + Vector3(0, 0, -60), _rifle)
		await process_frame
	await _wait(4.0)
	var s := _service.shots
	print("\nFin. Disparos: %d (sueltos %d, al fondo %d), cracks %d, impactos %d." % [s.shots, s.near_shots,
		s.background_shots, s.cracks, s.impacts])
	_service.clear()
	_service.queue_free()
	await _wait(0.5)
	quit(0)


## Blancos para los impactos: una caja por material a 15 m, con el metadato `sound_material` (la tierra
## es el suelo sin marcar; el cuerpo, una caja marcada «body»).
func _make_targets(world: Node3D) -> Dictionary:
	var out := {}
	var materials := ["dirt", "brick", "metal", "wood", "body"]
	for i in materials.size():
		var angle := lerpf(-1.0, 1.0, i / 4.0)
		var at := Vector3(sin(angle), 0, -cos(angle)) * 15.0 + Vector3(0, 1.0, 0)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1, 2, 1)
		shape.shape = box
		body.add_child(shape)
		if materials[i] != "dirt":
			body.set_meta(ImpactSurface.META, materials[i])
		world.add_child(body)
		body.global_position = at
		# La bala toca la cara de la caja que mira hacia donde viene (desde −z, 30 m antes).
		out[materials[i]] = at - Vector3(0, 0, 0.5) if materials[i] != "dirt" else at + Vector3(0, -1.0, 0)
	return out


## Espera `seconds` de tiempo real.
func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

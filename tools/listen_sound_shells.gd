extends SceneTree

## JUG-195 (S-3): demostración para ESCUCHAR el fuego indirecto, con auriculares. Dura ~2 min y anuncia
## en la consola cada parte. Los tiempos de vuelo y las distancias de las piezas son los del juego
## (`ExplosiveDefinition`); los sonidos son de prueba (generados por código).
##   1. Mortero de 82 mm desde 1,8 km cae a 40 m: «tunk» lejano, ~9 s de espera, silbido, explosión,
##      escombros.
##   2. Artillería de 152 mm desde 6 km cae a 60 m: estampido grave y lejano, silbido, explosión.
##   3. Andanada de Grad (12 cohetes) desde 6 km cae a ~150 m: rugidos lejanos, soplidos, explosiones.
##   4. Granada a 20 m: explosión y, enseguida, tierra y piedritas que caen.
##   5. Artillería que cae a 800 m: se oye el disparo y la explosión lejana, sin silbido.
## Uso: Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_shells.gd

const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const ARTILLERY_152: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const GRAD_122: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_grad_122.tres")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_frag_grenade.tres")

var _service: SoundService
var _explosions: ExplosionService
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	print("Controlador de audio: %s" % AudioServer.get_driver_name())
	# Sin una Camera3D en el viewport los reproductores 3D no suenan.
	var camera := Camera3D.new()
	camera.position = Vector3(0, 30, 20)
	root.add_child(camera)
	camera.make_current()
	_service = SoundService.new()
	root.add_child(_service)
	_service.setup(null, VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	_service.set_listener_point(Vector3.ZERO, 10.0)
	# Solo la señal: aquí no hay simulación, la demostración «detona» a la hora del impacto.
	_explosions = ExplosionService.new()
	root.add_child(_explosions)
	_service.connect_explosions(_explosions)
	_rng.seed = 195
	await _wait(1.0)

	print("
1. MORTERO DE 82 mm desde %.1f km (al norte), cae a 40 m: tunk lejano a los %.1f s, silbido, explosión a los %.0f s, escombros." % [MORTAR_82.battery_distance_m / 1000.0, MORTAR_82.battery_distance_m / 343.0, MORTAR_82.flight_time_s])
	await _incoming(MORTAR_82, Vector3(0, 0, -1), [Vector3(40, 0, 0)])
	await _wait(4.0)

	print("
2. ARTILLERÍA DE 152 mm desde %.1f km (al este): estampido grave a los %.1f s, silbido, explosión a 60 m a los %.0f s." % [ARTILLERY_152.battery_distance_m / 1000.0, ARTILLERY_152.battery_distance_m / 343.0, ARTILLERY_152.flight_time_s])
	await _incoming(ARTILLERY_152, Vector3(1, 0, 0), [Vector3(-30, 0, -52)])
	await _wait(4.0)

	print("\n3. ANDANADA DE GRAD: 12 cohetes desde 2,5 km (al norte), uno cada 0,5 s; caen a unos 150 m.")
	var targets: Array[Vector3] = []
	for i in GRAD_122.salvo_count:
		var angle := _rng.randf() * TAU
		targets.append(Vector3(0, 0, -150) + Vector3(cos(angle), 0, sin(angle)) * sqrt(_rng.randf()) * GRAD_122.salvo_spread_m)
	await _incoming(GRAD_122, Vector3(0, 0, -1), targets)
	await _wait(5.0)

	print("\n4. GRANADA a 20 m: explosión y, enseguida, tierra y piedritas que caen.")
	for i in 2:
		_boom(GRENADE, Vector3(-20, 0, 0))
		await _wait(3.0)

	print("\n5. ARTILLERÍA que cae a 800 m: el disparo lejano y la explosión lejana, sin silbido.")
	await _incoming(ARTILLERY_152, Vector3(-1, 0, 0), [Vector3(0, 0, 800)])
	await _wait(6.0)
	var s := _service.shells
	print("\nFin. Disparos lejanos %d, silbidos %d, escombros %d." % [s.launches, s.whistles, s.debris])
	_service.clear()
	_service.queue_free()
	await _wait(0.5)
	quit(0)


## Una pieza en `direction` (a `battery_distance_m`) dispara un proyectil por blanco, separados por
## `salvo_interval_s`; cada uno explota a su hora (tiempo real = tiempo de simulación aquí).
func _incoming(definition: ExplosiveDefinition, direction: Vector3, targets: Array) -> void:
	var start := Time.get_ticks_msec() / 1000.0
	var pending: Array[Dictionary] = []
	for i in targets.size():
		var target: Vector3 = targets[i]
		var launch_at := i * definition.salvo_interval_s
		pending.append({"launch": launch_at, "impact": launch_at + definition.flight_time_s, "target": target, "launched": false})
	while not pending.is_empty():
		var now := Time.get_ticks_msec() / 1000.0 - start
		for item in pending.duplicate():
			if not item["launched"] and now >= item["launch"]:
				item["launched"] = true
				var target: Vector3 = item["target"]
				_service.play_incoming(definition, target + direction.normalized() * definition.battery_distance_m, target,
					item["impact"] - now)
			if item["launched"] and now >= item["impact"]:
				_boom(definition, item["target"])
				pending.erase(item)
		await process_frame


func _boom(definition: ExplosiveDefinition, origin: Vector3) -> void:
	var report := ExplosionService.ExplosionReport.new()
	report.explosive_id = definition.explosive_id
	report.definition = definition
	report.origin = origin
	_explosions.exploded.emit(report)


## Espera `seconds` de tiempo real.
func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

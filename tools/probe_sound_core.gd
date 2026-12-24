extends SceneTree

## JUG-182 S-1a-0: experimento corto antes de construir encima del audio de Godot 4.7.2.
##   1. AudioStreamPlayer3D con la atenuación apagada sigue sonando del lado correcto (AudioListener3D).
##   2. El filtro de atenuación nativo no actúa con la atenuación apagada.
##   3. Un oyente y 40 reproductores no dan errores ni avisos.
##   4. Cuánto se atrasa la demora con la cola en `_process` (un cuadro como mucho).
## Mide lo que de verdad sale por el bus Master con un AudioEffectCapture.
## Uso: Godot --path . --script res://tools/probe_sound_core.gd   (con --headless usa el controlador
## Dummy; si ese no mezcla, 1 y 2 quedan «no comprobables» y hay que correrlo con ventana).

var _capture: AudioEffectCapture
var _root: Node3D
var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	# En _initialize la raíz todavía no está en el árbol: ni make_current ni play funcionan.
	await process_frame
	print("Controlador de audio: %s, %d Hz" % [AudioServer.get_driver_name(), AudioServer.get_mix_rate()])
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	SoundMixer.setup()
	_root = Node3D.new()
	root.add_child(_root)
	# Hallazgo de S-1a-0: sin ninguna Camera3D en el viewport, los AudioStreamPlayer3D no suenan
	# aunque haya un AudioListener3D actual (Godot recorre las cámaras para hallar el oyente).
	var camera := Camera3D.new()
	camera.position = Vector3(0, 30, 30)
	_root.add_child(camera)
	var listener := AudioListener3D.new()
	_root.add_child(listener)
	listener.make_current()
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = 2.0
	var master := AudioServer.get_bus_index(&"Master")
	AudioServer.add_bus_effect(master, _capture, 0)
	await process_frame

	# 1. Lados.
	var right := await _measure(Vector3(20, 0, 0), AudioStreamPlayer3D.ATTENUATION_DISABLED)
	var left := await _measure(Vector3(-20, 0, 0), AudioStreamPlayer3D.ATTENUATION_DISABLED)
	var mixes: bool = int(right["frames"]) > 0
	if not mixes:
		print("1-2: NO COMPROBABLE: el controlador «%s» no entrega muestras al AudioEffectCapture." % AudioServer.get_driver_name())
	else:
		print("1. Fuente a la derecha: izq %.1f dB, der %.1f dB" % [right["left_db"], right["right_db"]])
		print("   Fuente a la izquierda: izq %.1f dB, der %.1f dB" % [left["left_db"], left["right_db"]])
		_expect(right["right_db"] > right["left_db"] + 3.0 and left["left_db"] > left["right_db"] + 3.0,
			"1: con la atenuación apagada, el lado sigue al AudioListener3D")
		# Oyente girado 180°: la fuente de la derecha pasa a la izquierda.
		listener.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		var turned := await _measure(Vector3(20, 0, 0), AudioStreamPlayer3D.ATTENUATION_DISABLED)
		listener.global_transform = Transform3D.IDENTITY
		print("   Oyente girado 180°, fuente en +X: izq %.1f dB, der %.1f dB" % [turned["left_db"], turned["right_db"]])
		_expect(turned["left_db"] > turned["right_db"] + 3.0, "1b: al girar el oyente, el lado gira con él")

		# 2. Filtro nativo: agudos (relación entre la derivada y la señal) cerca, lejos sin atenuación
		# y lejos con atenuación.
		var near := await _measure(Vector3(0, 0, -1), AudioStreamPlayer3D.ATTENUATION_DISABLED)
		var far_off := await _measure(Vector3(0, 0, -200), AudioStreamPlayer3D.ATTENUATION_DISABLED)
		var far_on := await _measure(Vector3(0, 0, -200), AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE)
		print("2. Agudos (1,41 = ruido blanco sin filtrar): a 1 m %.2f; a 200 m sin atenuación %.2f (nivel %.1f dB); a 200 m con atenuación %.2f (nivel %.1f dB)"
			% [near["brightness"], far_off["brightness"], far_off["left_db"], far_on["brightness"], far_on["left_db"]])
		_expect(absf(far_off["brightness"] - near["brightness"]) < 0.08 and far_on["brightness"] < near["brightness"] - 0.3,
			"2: con la atenuación apagada, el filtro nativo no actúa (con atenuación sí)")
		_expect(absf(far_off["left_db"] - near["left_db"]) < 1.0, "2b: con la atenuación apagada, el volumen no depende de la distancia")

	# 3. 40 reproductores y oyente sin avisos.
	var before := catcher.count
	var service := SoundService.new()
	root.add_child(service)
	service.setup(null, 40)
	service.set_listener_point(Vector3.ZERO)
	var definition := SoundEventDefinition.new()
	definition.event_id = "probe"
	definition.variants.append(TestTones.click())
	for i in 40:
		service.play_cue(definition, Vector3(i - 20.0, 0, -5))
	for i in 10:
		await process_frame
	_expect(catcher.count == before, "3: oyente y 40 voces sonando sin errores ni avisos (%d)" % (catcher.count - before))
	service.queue_free()
	await process_frame

	# 4. Atraso por cuadro: 2000 eventos a distancias al azar con cuadros de 1/60 s.
	var quant := SoundService.new()
	root.add_child(quant)
	quant.setup(null, 4)
	quant.manual_clock = true
	quant.scheduler.capacity = 8192
	quant.set_listener_point(Vector3.ZERO)
	# Acumuladores en un diccionario: las funciones anónimas copian las variables locales.
	var stats := {"worst": 0.0, "early": 0, "total": 0.0, "count": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	quant.cue_played.connect(func(report: SoundCueReport) -> void:
		var late := report.played_at - (report.scheduled_at + report.delay)
		if late < -0.000001:
			stats["early"] += 1
		stats["worst"] = maxf(stats["worst"], late)
		stats["total"] += late
		stats["count"] += 1)
	for frame in 60 * 12:
		if frame < 60 * 4:
			for k in 8:
				quant.play_cue(definition, Vector3(rng.randf_range(0, 1500), 0, 0))
		quant.advance(1.0 / 60.0)
	var count: int = stats["count"]
	var worst: float = stats["worst"]
	print("4. %d eventos: atraso medio %.1f ms, máximo %.1f ms (un cuadro = 16,7 ms), adelantados %d"
		% [count, float(stats["total"]) / maxi(count, 1) * 1000.0, worst * 1000.0, stats["early"]])
	_expect(count == 60 * 4 * 8 and stats["early"] == 0 and worst <= 1.0 / 60.0 + 0.000001, "4: atraso de un cuadro como mucho")
	quant.queue_free()

	AudioServer.remove_bus_effect(master, 0)
	OS.remove_logger(catcher)
	print("RESULTADO: %s (%d fallo(s)); avisos del motor: %d" % ["OK" if _failures == 0 else "FALLÓ", _failures, catcher.count])
	for sample in catcher.samples:
		print("  %s" % sample)
	quit(1 if _failures > 0 else 0)


## Toca 0,5 s de ruido en `position` y mide el nivel de cada lado y los agudos de lo que salió.
func _measure(position: Vector3, model: AudioStreamPlayer3D.AttenuationModel) -> Dictionary:
	var player := AudioStreamPlayer3D.new()
	player.attenuation_model = model
	player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	player.unit_size = 10.0
	player.attenuation_filter_cutoff_hz = 1000.0
	player.attenuation_filter_db = -24.0
	player.stream = TestTones.noise(1.0)
	_root.add_child(player)
	player.global_position = position
	await create_timer(0.1, true, false, true).timeout
	_capture.clear_buffer()
	player.play()
	await create_timer(0.6, true, false, true).timeout
	var frames := _capture.get_frames_available()
	var buffer := _capture.get_buffer(frames)
	player.queue_free()
	await create_timer(0.1, true, false, true).timeout
	var sum_l := 0.0
	var sum_r := 0.0
	var sum_d := 0.0
	var previous := 0.0
	var used := 0
	# Se salta el principio (el fundido y el arranque de la mezcla).
	for i in range(mini(4800, buffer.size()), buffer.size()):
		var sample := buffer[i]
		sum_l += sample.x * sample.x
		sum_r += sample.y * sample.y
		var mono := (sample.x + sample.y) * 0.5
		sum_d += (mono - previous) * (mono - previous)
		previous = mono
		used += 1
	var rms_l := sqrt(sum_l / maxi(used, 1))
	var rms_r := sqrt(sum_r / maxi(used, 1))
	var rms_m := sqrt((sum_l + sum_r) * 0.5 / maxi(used, 1))
	return {
		"frames": frames,
		"left_db": linear_to_db(maxf(rms_l, 0.0000001)),
		"right_db": linear_to_db(maxf(rms_r, 0.0000001)),
		"brightness": sqrt(sum_d / maxi(used, 1)) / maxf(rms_m, 0.0000001),
	}


func _expect(condition: bool, label: String) -> void:
	print("  %s: %s" % ["PASS" if condition else "FAIL", label])
	if not condition:
		_failures += 1

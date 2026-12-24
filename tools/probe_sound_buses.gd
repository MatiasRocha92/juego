extends SceneTree

## JUG-192 (S-1c): costo de los buses de lejanía y de eco. El mezclado corre en el hilo de audio, así
## que se mide el tiempo de CPU de todo el proceso (Windows: Get-Process) durante 3 tramos iguales:
##   0. sin sonido (los 27 buses creados, vacíos);
##   1. 40 voces de ruido sin parar por los buses simples (Weapons/Explosions, sin filtros);
##   2. las mismas 40 voces repartidas en las bandas B0–B4 y 8 de ellas por los buses de eco;
##   3. las 40 por las bandas, sin eco (para separar el costo de las bandas del del eco).
## La diferencia 2 − 1 es lo que cuestan las bandas y el eco.
## Uso: Godot [--headless] --path . --script res://tools/probe_sound_buses.gd

const SECONDS: float = 10.0
const VOICES: int = 40


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	print("Controlador de audio: %s, %d Hz" % [AudioServer.get_driver_name(), AudioServer.get_mix_rate()])
	var world := Node3D.new()
	root.add_child(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 40, 30)
	world.add_child(camera)
	camera.make_current()
	var service := SoundService.new()
	root.add_child(service)
	service.setup(null, VOICES, SoundMixSettings.new())
	service.set_listener_point(Vector3.ZERO)
	var loop := TestTones.noise(2.0).duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = loop.data.size() / 2
	await process_frame
	var idle := await _measure("0. sin sonido")
	_route(service, loop, false)
	var flat := await _measure("1. 40 voces por buses simples")
	_route(service, loop, true)
	var banded := await _measure("2. 40 voces por bandas B0–B4 (8 por el eco)")
	_route(service, loop, true, false)
	var bands_only := await _measure("3. 40 voces por bandas B0–B4, sin eco")
	for i in VOICES:
		service.voices.player(i).stop()
	print("Costo de bandas y eco: %+.1f ms de CPU por segundo (%+.1f %% de un núcleo); 40 voces simples: %.1f ms/s sobre el reposo"
		% [banded - flat, (banded - flat) / 10.0, flat - idle])
	print("   de eso: bandas %+.1f ms/s, eco (3 reverberaciones y un eco de pueblo) %+.1f ms/s" % [bands_only - flat, banded - bands_only])
	print("Buses: %d" % AudioServer.bus_count)
	quit(0)


## 40 voces en bucle: por buses simples, o repartidas por bandas y eco.
func _route(service: SoundService, loop: AudioStreamWAV, banded: bool, echo: bool = true) -> void:
	var categories := [SoundEventDefinition.Category.WEAPONS, SoundEventDefinition.Category.EXPLOSIONS]
	for i in VOICES:
		var player := service.voices.player(i)
		player.stop()
		player.stream = loop
		player.volume_db = -30.0
		player.global_position = Vector3(cos(i), 0, sin(i)) * 50.0
		var category: SoundEventDefinition.Category = categories[i % 2]
		if not banded:
			player.bus = SoundMixer.bus_for(category)
		elif echo and i < 8:
			player.bus = SoundMixer.ECHO_BUSES[i % 3]
		else:
			player.bus = SoundMixer.band_bus(category, i % SoundMixer.BAND_COUNT)
		player.play()


## CPU del proceso (ms por segundo de reloj) durante SECONDS.
func _measure(label: String) -> float:
	var cpu0 := _cpu_ms()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < SECONDS * 1000.0:
		await process_frame
	var cpu1 := _cpu_ms()
	var per_s := (cpu1 - cpu0) / ((Time.get_ticks_msec() - t0) / 1000.0)
	print("%s: %.1f ms de CPU por segundo" % [label, per_s])
	return per_s


func _cpu_ms() -> float:
	var out := []
	OS.execute("powershell", ["-NoProfile", "-Command",
		"(Get-Process -Id %d).TotalProcessorTime.TotalMilliseconds" % OS.get_process_id()], out)
	return float(str(out[0]).strip_edges().replace(",", "."))

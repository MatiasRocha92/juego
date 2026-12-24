extends SceneTree

## JUG-182 S-1a: costo del sonido en el hilo principal con muchos eventos.
##   A. 300 sonidos por segundo durante SECONDS s, repartidos de 0 a 1500 m alrededor del punto de
##      escucha (se encolan por el mismo camino que las explosiones del juego).
##   B. Andanada: 60 explosiones del juego (señal `exploded`) en un mismo cuadro.
##   C. Disparos del juego (S-2). D y E: fuentes dentro de edificios (S-4, JUG-197).
## Informa el costo por cuadro (promedio y percentil 99), el de cada evento, el tamaño máximo de la
## cola y las voces activas.
## JUG-212: I. Color por tirador y fundido propio de los robos: C con 40 tiradores, sin y con el
##   color; y la línea «Referencia de la máquina» (un cálculo fijo en GDScript, al empezar y al terminar)
##   para comparar corridas con la máquina más o menos cargada. Los contadores de A se desconectan al
##   terminar A (antes seguían sumando costo a C–H) y la cola máxima se cuenta por parte.
## Uso: Godot [--headless] --path . --script res://tools/probe_sound_load.gd
## (con ventana usa el controlador de audio real; los cuadros van al ritmo de la pantalla).

const SECONDS: float = 20.0
const EVENTS_PER_SECOND: int = 300
const BURST: int = 60
const BUDGET_AVG_MS: float = 0.3
const BUDGET_P99_MS: float = 1.0
## Parte D (S-4): casas del pueblo, parte de los disparos desde adentro, meta extra por cuadro y
## sonidos de la microprueba.
const TOWN_HOUSES: int = 30
const INDOOR_SHARE: float = 0.3
const INDOOR_BUDGET_MS: float = 0.05
const MICRO_EVENTS: int = 2000
const POSTS_PER_HOUSE: int = 3


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	print("Controlador de audio: %s" % AudioServer.get_driver_name())
	var reference_start := _machine_reference_ms()
	print("Referencia de la máquina (cálculo fijo): %.1f ms" % reference_start)
	var world := Node3D.new()
	root.add_child(world)
	# Sin una Camera3D en el viewport los reproductores 3D no suenan (hallazgo de S-1a-0).
	var camera := Camera3D.new()
	camera.position = Vector3(0, 40, 30)
	world.add_child(camera)
	camera.make_current()
	var service := SoundService.new()
	root.add_child(service)
	service.setup()
	service.set_listener_point(Vector3.ZERO, 30.0)
	var definition := SoundEventDefinition.new()
	definition.event_id = "load_click"
	definition.category = SoundEventDefinition.Category.WEAPONS
	definition.variants.append(TestTones.click())
	var outcomes: Dictionary = {}
	var count_played := func(report: SoundCueReport) -> void:
		outcomes[report.outcome_text()] = int(outcomes.get(report.outcome_text(), 0)) + 1
	var count_dropped := func(report: SoundCueReport) -> void:
		if report.outcome == SoundCueReport.Outcome.DROPPED_QUEUE_FULL:
			outcomes[report.outcome_text()] = int(outcomes.get(report.outcome_text(), 0)) + 1
	service.cue_played.connect(count_played)
	service.cue_scheduled.connect(count_dropped)
	var rng := RandomNumberGenerator.new()
	rng.seed = 300
	var frame_costs := PackedFloat64Array()
	var enqueue_usec := 0
	var enqueued := 0
	var peak_voices := 0
	var carry := 0.0
	var start_ms := Time.get_ticks_msec()
	var game_time := 0.0
	while game_time < SECONDS:
		var delta := get_process_frame_time_hint()
		carry += EVENTS_PER_SECOND * delta
		var t0 := Time.get_ticks_usec()
		while carry >= 1.0:
			carry -= 1.0
			var angle := rng.randf() * TAU
			var distance := rng.randf_range(0.0, 1500.0)
			service.play_cue(definition, Vector3(cos(angle), 0, sin(angle)) * distance)
			enqueued += 1
		var cost := Time.get_ticks_usec() - t0
		enqueue_usec += cost
		await process_frame
		game_time += delta
		frame_costs.append(float(cost + service.last_advance_usec) / 1000.0)
		peak_voices = maxi(peak_voices, service.voices.active_count())
	var real_s := (Time.get_ticks_msec() - start_ms) / 1000.0
	frame_costs.sort()
	var total := 0.0
	for value in frame_costs:
		total += value
	var avg := total / frame_costs.size()
	var p99 := frame_costs[mini(frame_costs.size() - 1, int(frame_costs.size() * 0.99))]
	print("A. %d sonidos en %.0f s de juego (%.1f s reales, %d cuadros)" % [enqueued, game_time, real_s, frame_costs.size()])
	print("   costo por cuadro: promedio %.3f ms, percentil 99 %.3f ms, máximo %.3f ms (presupuesto %.1f / %.1f ms)"
		% [avg, p99, frame_costs[-1], BUDGET_AVG_MS, BUDGET_P99_MS])
	print("   encolar: %.1f µs por sonido; cola máxima %d; voces activas máximas %d" % [float(enqueue_usec) / maxi(enqueued, 1),
		service.scheduler.peak_size, peak_voices])
	print("   resultado de cada sonido: %s" % outcomes)
	# JUG-212: los contadores son de A; en el juego nadie cuenta.
	service.cue_played.disconnect(count_played)
	service.cue_scheduled.disconnect(count_dropped)
	await create_timer(5.0).timeout
	service.clear()

	# B. Andanada de explosiones del juego por la señal.
	var explosions := ExplosionService.new()
	root.add_child(explosions)
	service.connect_explosions(explosions)
	var definition_152: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_artillery_152.tres")
	var t1 := Time.get_ticks_usec()
	for i in BURST:
		var report := ExplosionService.ExplosionReport.new()
		report.explosive_id = definition_152.explosive_id
		report.definition = definition_152
		report.origin = Vector3(rng.randf_range(-800, 800), 0, rng.randf_range(-800, 800))
		explosions.exploded.emit(report)
	var burst_usec := Time.get_ticks_usec() - t1
	var worst_advance := 0
	for i in 300:
		await process_frame
		worst_advance = maxi(worst_advance, service.last_advance_usec)
	print("B. %d explosiones en un cuadro: %.3f ms al recibirlas (%.1f µs cada una); peor cuadro al sonar %.3f ms"
		% [BURST, burst_usec / 1000.0, float(burst_usec) / BURST, worst_advance / 1000.0])
	service.clear()

	# C (JUG-194, S-2). Disparos de verdad: 300 por segundo por el camino de los disparos (estampido,
	# crack, impacto, mecánica y tiroteo de fondo), de 0 a 1500 m, con el fusil del juego (alcance 60 m).
	var rifle: WeaponDefinition = load("res://content/definitions/weapons/rifle_provisional.tres")
	service.scheduler.peak_size = 0
	var shot_costs := PackedFloat64Array()
	var fired := 0
	var peak_shot_voices := 0
	var peak_beds := 0
	carry = 0.0
	game_time = 0.0
	while game_time < SECONDS:
		var delta := get_process_frame_time_hint()
		carry += EVENTS_PER_SECOND * delta
		var t0 := Time.get_ticks_usec()
		while carry >= 1.0:
			carry -= 1.0
			var angle := rng.randf() * TAU
			var origin := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.0, 1500.0) + Vector3(0, 1.5, 0)
			var aim := rng.randf() * TAU
			service.play_shot(origin, origin + Vector3(cos(aim), 0, sin(aim)) * rifle.max_range * rng.randf_range(0.3, 1.0), rifle)
			fired += 1
		var cost := Time.get_ticks_usec() - t0
		await process_frame
		game_time += delta
		shot_costs.append(float(cost + service.last_advance_usec) / 1000.0)
		peak_shot_voices = maxi(peak_shot_voices, service.voices.active_count())
		peak_beds = maxi(peak_beds, service.background.active_count())
	shot_costs.sort()
	var shot_total := 0.0
	for value in shot_costs:
		shot_total += value
	var shot_avg := shot_total / shot_costs.size()
	var shot_p99 := shot_costs[mini(shot_costs.size() - 1, int(shot_costs.size() * 0.99))]
	var s := service.shots
	print("C. %d disparos en %.0f s (300 por segundo, 0–1500 m): costo por cuadro promedio %.3f ms, percentil 99 %.3f ms"
		% [fired, game_time, shot_avg, shot_p99])
	print("   sueltos %d, al tiroteo de fondo %d, cracks %d, impactos %d; voces a la vez como máximo %d; sectores del fondo %d; cola máxima %d"
		% [s.near_shots, s.background_shots, s.cracks, s.impacts, peak_shot_voices, peak_beds, service.scheduler.peak_size])
	var ok := shot_avg <= BUDGET_AVG_MS and shot_p99 <= BUDGET_P99_MS
	print("A (sonidos sueltos, sin agrupar): %s" % ("dentro del presupuesto" if avg <= BUDGET_AVG_MS and p99 <= BUDGET_P99_MS else "fuera del presupuesto"))
	print("RESULTADO (C, disparos del juego): %s" % ("dentro del presupuesto" if ok else "FUERA del presupuesto"))
	var far_ok := await _far_part(service, rifle)
	var salvo_ok := await _salvo_part(service, explosions, rifle)
	var color_ok := await _color_part(service, rifle)
	var indoor_ok := await _indoor_part(world, service, rifle)
	print("Referencia de la máquina al terminar: %.1f ms (al empezar %.1f ms)" % [_machine_reference_ms(), reference_start])
	quit(0 if ok and indoor_ok and far_ok and salvo_ok and color_ok else 1)


## JUG-212: tiempo (ms) de un cálculo fijo en GDScript (sumas, senos y una lista): sube si la máquina
## está cargada. Sirve para comparar dos corridas: si la referencia sube un 20 %, C y G también.
func _machine_reference_ms() -> float:
	var t0 := Time.get_ticks_usec()
	var total := 0.0
	var values := PackedFloat32Array()
	values.resize(1000)
	for i in 200000:
		total += sin(float(i) * 0.001) * 0.5
		values[i % 1000] = total
	return float(Time.get_ticks_usec() - t0) / 1000.0 + values[0] * 0.0


## I (JUG-212). C con 40 tiradores (cada disparo con su id): sin y con el color por tirador. Mide el
## costo por cuadro, el costo del color en el hilo principal (pedir copias y recogerlas), cuántas copias
## se hicieron y cuánto tardó cada una en el otro hilo, y los robos de voz con el fundido propio.
func _color_part(service: SoundService, rifle: WeaponDefinition) -> bool:
	var results: Array[Dictionary] = []
	for colors_on in [false, true]:
		service.clear()
		service.shooter_colors = colors_on
		service.scheduler.peak_size = 0
		var pool := service.voices
		var fades_before := pool.steal_fades
		var misses_before := pool.steal_fade_misses
		var steals_before := pool.steal_count
		var color_usec_before := service.colors.main_usec
		var built_before := service.colors.built
		var rng := RandomNumberGenerator.new()
		rng.seed = 212
		var costs := PackedFloat64Array()
		var carry := 0.0
		var game_time := 0.0
		var peak_release := 0
		while game_time < SECONDS:
			var delta := get_process_frame_time_hint()
			carry += EVENTS_PER_SECOND * delta
			var t0 := Time.get_ticks_usec()
			while carry >= 1.0:
				carry -= 1.0
				var angle := rng.randf() * TAU
				var origin := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.0, 1500.0) + Vector3(0, 1.5, 0)
				var aim := rng.randf() * TAU
				service.play_shot(origin, origin + Vector3(cos(aim), 0, sin(aim)) * rifle.max_range * rng.randf_range(0.3, 1.0),
					rifle, "PROBE-COLOR-%02d" % rng.randi_range(0, 39))
			var cost := Time.get_ticks_usec() - t0
			await process_frame
			game_time += delta
			costs.append(float(cost + service.last_advance_usec) / 1000.0)
			peak_release = maxi(peak_release, pool.releasing_count())
		costs.sort()
		var total := 0.0
		for value in costs:
			total += value
		results.append({"avg": total / costs.size(), "p99": costs[mini(costs.size() - 1, int(costs.size() * 0.99))],
			"color_ms": float(service.colors.main_usec - color_usec_before) / 1000.0 / costs.size(),
			"built": service.colors.built - built_before, "build_ms": service.colors.last_build_usec / 1000.0,
			"steals": pool.steal_count - steals_before, "fades": pool.steal_fades - fades_before,
			"misses": pool.steal_fade_misses - misses_before, "peak_release": peak_release})
	service.shooter_colors = true
	service.colors.flush()
	service.clear()
	for i in 2:
		var r: Dictionary = results[i]
		print("I. C con 40 tiradores %s color: promedio %.3f ms, percentil 99 %.3f ms; color en el hilo principal %.4f ms por cuadro; copias hechas %d (la última tardó %.1f ms en otro hilo); robos de voz %d, con fundido propio %d, con el corte de Godot %d; reservas apagándose a la vez como máximo %d"
			% ["sin" if i == 0 else "con", r["avg"], r["p99"], r["color_ms"], r["built"], r["build_ms"], r["steals"], r["fades"],
				r["misses"], r["peak_release"]])
	var on: Dictionary = results[1]
	var ok: bool = on["avg"] <= BUDGET_AVG_MS and on["p99"] <= BUDGET_P99_MS and on["color_ms"] <= 0.01
	print("RESULTADO (I, color por tirador y fundido de robos): %s (diferencia con y sin color %+.3f ms por cuadro; meta del color en el hilo principal 0,01 ms)"
		% ["dentro del presupuesto" if ok else "FUERA del presupuesto", on["avg"] - results[0]["avg"]])
	return ok


## H (JUG-209). Andanada del Grad en tiempo real (12 cohetes cada 0,5 s, 6 s de vuelo, a 100–160 m)
## con grabaciones largas como las reales (explosión y lanzamiento de 5 s), mientras sigue un tiroteo de
## 100 disparos por segundo. Dos corridas: sin y con el robo de colas. Meta: el presupuesto de C y que
## suenen las 12 explosiones y los 12 lanzamientos.
func _salvo_part(service: SoundService, explosions: ExplosionService, rifle: WeaponDefinition) -> bool:
	var grad_def: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_grad_122.tres")
	var previous: Variant = service.explosion_definitions.get(grad_def.explosive_id)
	var grad := SoundEventDefinition.new()
	grad.event_id = "probe_grad"
	grad.category = SoundEventDefinition.Category.EXPLOSIONS
	grad.priority = 80
	grad.explosive_ids = PackedStringArray([grad_def.explosive_id])
	grad.variants.append(_mute_stream(5.0))
	grad.launch_variants.append(_mute_stream(5.0))
	service.register_definition(grad)
	var results: Array[Dictionary] = []
	for tail_steal in [false, true]:
		service.clear()
		service.voices.tail_steal_enabled = tail_steal
		var played := {}
		var on_played := func(report: SoundCueReport) -> void:
			if report.outcome == SoundCueReport.Outcome.PLAYED:
				played[report.event_id] = int(played.get(report.event_id, 0)) + 1
		service.cue_played.connect(on_played)
		var rng := RandomNumberGenerator.new()
		rng.seed = 209
		var steals_before := service.voices.tail_steal_count
		var costs := PackedFloat64Array()
		var start := Time.get_ticks_msec()
		var launched := 0
		var exploded := 0
		var carry := 0.0
		var last := start
		var peak := 0
		while Time.get_ticks_msec() - start < 15000:
			var now := Time.get_ticks_msec()
			var elapsed := (now - start) / 1000.0
			carry += 100.0 * (now - last) / 1000.0
			last = now
			var t0 := Time.get_ticks_usec()
			while launched < 12 and elapsed >= launched * 0.5:
				var target := Vector3(rng.randf_range(-30, 30), ExplosionService.ORIGIN_LIFT, -100.0 + rng.randf_range(-30, 30))
				service.play_incoming(grad_def, Vector3(0, 0, 1000), target, 6.0)
				launched += 1
			while exploded < 12 and elapsed >= exploded * 0.5 + 6.0:
				var report := ExplosionService.ExplosionReport.new()
				report.explosive_id = grad_def.explosive_id
				report.definition = grad_def
				report.origin = Vector3(rng.randf_range(-30, 30), ExplosionService.ORIGIN_LIFT, -100.0 + rng.randf_range(-30, 30))
				explosions.exploded.emit(report)
				exploded += 1
			while carry >= 1.0:
				carry -= 1.0
				var angle := rng.randf() * TAU
				var origin := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(20.0, 1500.0) + Vector3(0, 1.5, 0)
				var aim := rng.randf() * TAU
				service.play_shot(origin, origin + Vector3(cos(aim), 0, sin(aim)) * rifle.max_range * 0.5, rifle, "PROBE-%d" % rng.randi_range(0, 40))
			var cost := Time.get_ticks_usec() - t0
			await process_frame
			costs.append(float(cost + service.last_advance_usec) / 1000.0)
			peak = maxi(peak, service.voices.active_count())
		service.cue_played.disconnect(on_played)
		costs.sort()
		var total := 0.0
		for value in costs:
			total += value
		results.append({"booms": int(played.get("probe_grad", 0)), "launches": int(played.get("probe_grad_launch", 0)),
			"avg": total / costs.size(), "p99": costs[mini(costs.size() - 1, int(costs.size() * 0.99))],
			"steals": service.voices.tail_steal_count - steals_before, "frames": costs.size(), "peak": peak,
			"cuts": service.burst_tail_cuts})
	service.voices.tail_steal_enabled = true
	if previous != null:
		service.explosion_definitions[grad_def.explosive_id] = previous
	else:
		service.explosion_definitions.erase(grad_def.explosive_id)
	service.clear()
	for i in 2:
		var r: Dictionary = results[i]
		print("H. Andanada del Grad %s robo de colas, con 100 disparos por segundo: explosiones %d de 12, lanzamientos %d de 12; costo por cuadro promedio %.3f ms, percentil 99 %.3f ms (%d cuadros); voces a la vez como máximo %d; robos de colas %d"
			% ["sin" if i == 0 else "con", r["booms"], r["launches"], r["avg"], r["p99"], r["frames"], r["peak"], r["steals"]])
	print("   colas de ráfaga cortadas en total: %d" % results[1]["cuts"])
	var after: Dictionary = results[1]
	var ok: bool = after["booms"] == 12 and after["launches"] == 12 and after["avg"] <= BUDGET_AVG_MS and after["p99"] <= BUDGET_P99_MS
	print("RESULTADO (H, andanada del Grad): %s" % ("dentro del presupuesto y completa" if ok else "FUERA del presupuesto o incompleta"))
	return ok


## Grabación muda de `seconds` (para las voces solo cuenta su largo).
func _mute_stream(seconds: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(roundi(seconds * 22050) * 2)
	stream.data = data
	return stream


## G (JUG-203). C otra vez, con el fusil sonando con una ficha que tiene cola grabada y grabación
## lejana: los disparos lejanos sueltos con la lejana (como mucho 6 por segundo) y la cola grabada como
## voz más. Meta: la misma que C. La ficha vive solo en memoria (no se escribe nada).
func _far_part(service: SoundService, rifle: WeaponDefinition) -> bool:
	service.clear()
	var definition := SoundEventDefinition.new()
	definition.event_id = "probe_far_rifle"
	definition.category = SoundEventDefinition.Category.WEAPONS
	definition.weapon_ids = PackedStringArray([rifle.weapon_id])
	for i in 3:
		definition.variants.append(TestTones.shot(i))
	definition.tail_variants.append(TestTones.boom(1))
	definition.far_variants.append(TestTones.boom(2))
	var previous: Variant = service.library.by_weapon.get(rifle.weapon_id)
	service.library.by_weapon[rifle.weapon_id] = definition
	service.scheduler.peak_size = 0
	var s := service.shots
	var solo_before := s.far_solo_shots
	var near_before := s.near_shots
	var background_before := s.background_shots
	var rng := RandomNumberGenerator.new()
	rng.seed = 203
	var costs := PackedFloat64Array()
	var peak := 0
	var carry := 0.0
	var game_time := 0.0
	while game_time < SECONDS:
		var delta := get_process_frame_time_hint()
		carry += EVENTS_PER_SECOND * delta
		var t0 := Time.get_ticks_usec()
		while carry >= 1.0:
			carry -= 1.0
			var angle := rng.randf() * TAU
			var origin := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.0, 1500.0) + Vector3(0, 1.5, 0)
			var aim := rng.randf() * TAU
			service.play_shot(origin, origin + Vector3(cos(aim), 0, sin(aim)) * rifle.max_range * rng.randf_range(0.3, 1.0), rifle)
		var cost := Time.get_ticks_usec() - t0
		await process_frame
		game_time += delta
		costs.append(float(cost + service.last_advance_usec) / 1000.0)
		peak = maxi(peak, service.voices.active_count())
	costs.sort()
	var total := 0.0
	for value in costs:
		total += value
	var avg := total / costs.size()
	var p99 := costs[mini(costs.size() - 1, int(costs.size() * 0.99))]
	print("G. Como C, con cola grabada y grabación lejana en la ficha del fusil: promedio %.3f ms, percentil 99 %.3f ms"
		% [avg, p99])
	print("   sueltos cerca %d, sueltos lejos con la lejana %d (%.1f por segundo), al tiroteo de fondo %d; voces a la vez como máximo %d"
		% [s.near_shots - near_before, s.far_solo_shots - solo_before, (s.far_solo_shots - solo_before) / game_time,
			s.background_shots - background_before, peak])
	if previous != null:
		service.library.by_weapon[rifle.weapon_id] = previous
	else:
		service.library.by_weapon.erase(rifle.weapon_id)
	service.clear()
	var ok := avg <= BUDGET_AVG_MS and p99 <= BUDGET_P99_MS
	print("RESULTADO (G, con lejana y cola grabada): %s" % ("dentro del presupuesto" if ok else "FUERA del presupuesto"))
	return ok


## D (JUG-197, S-4). Fuentes dentro de edificios: un pueblo de TOWN_HOUSES casas de prueba entre 40 y
## 280 m del punto de escucha (la mitad con la puerta tumbada).
## Cada parte corre los mismos disparos dos veces, sin y con los edificios registrados en el sonido:
##   D1: el tiroteo de C (nadie adentro): costo de mirar si cada fuente está dentro.
##   D2: el INDOOR_SHARE de los disparos desde puestos fijos dentro de las casas (lo normal en combate).
##   D3: lo mismo desde cualquier lugar de la casa en cada disparo (peor caso: casi sin caché).
##   E: microprueba de una fuente dentro, con la caché vacía y con la caché llena.
##   F (JUG-198, S-4b): D1 con la cámara al ras del suelo (las casas en el medio con más rayos).
## Desde JUG-198 las partes D incluyen también las casas en el medio (S-4b): la cámara a 30 m.
## Desde JUG-200 incluyen los rodeos por las esquinas (S-4c), medidos aparte dentro de S-4b.
## Meta: D1 y D2 no más de INDOOR_BUDGET_MS por cuadro sobre su referencia.
func _indoor_part(world: Node3D, service: SoundService, rifle: WeaponDefinition) -> bool:
	service.clear()
	var houses: Array[Building] = []
	var town_rng := RandomNumberGenerator.new()
	town_rng.seed = 197
	for i in TOWN_HOUSES:
		var angle := town_rng.randf() * TAU
		var center := Vector3(cos(angle), 0, sin(angle)) * town_rng.randf_range(40.0, 280.0)
		var house := SoundTestHouse.build(world, center, i % 3 == 0, "BLD-PROBE-%02d" % i)
		if i % 2 == 0:
			SoundTestHouse.open_door(house)
		houses.append(house)
	for i in 3:
		await physics_frame
	var base := await _shot_run(service, rifle, houses, false, 0.0, true)
	var town := await _shot_run(service, rifle, houses, true, 0.0, true)
	var posts_off := await _shot_run(service, rifle, houses, false, INDOOR_SHARE, true)
	var posts := await _shot_run(service, rifle, houses, true, INDOOR_SHARE, true)
	var scattered_off := await _shot_run(service, rifle, houses, false, INDOOR_SHARE, false)
	var scattered := await _shot_run(service, rifle, houses, true, INDOOR_SHARE, false)
	# F (JUG-198, S-4b): nadie adentro con la cámara al ras del suelo: el oído no sube, ninguna línea pasa
	# por encima de los techos (el peor caso de rayos de las casas en el medio).
	service.set_listener_point(Vector3.ZERO, 0.0)
	var low_off := await _shot_run(service, rifle, houses, false, 0.0, true)
	var low_on := await _shot_run(service, rifle, houses, true, 0.0, true)
	service.set_listener_point(Vector3.ZERO, 30.0)
	print("D. Edificios (S-4): %d casas; %d disparos por parte (300 por segundo, %.0f s). Cada par: los mismos disparos sin y con los edificios registrados."
		% [TOWN_HOUSES, base["fired"], SECONDS])
	print("   D1 nadie adentro:                       %s" % _pair_text(base, town))
	print("   D2 %d %% desde %d puestos fijos por casa: %s" % [roundi(INDOOR_SHARE * 100.0), POSTS_PER_HOUSE, _pair_text(posts_off, posts)])
	print("   D3 %d %% desde cualquier lugar (peor caso): %s" % [roundi(INDOOR_SHARE * 100.0), _pair_text(scattered_off, scattered)])
	print("   F  nadie adentro, cámara al ras (S-4b, más rayos): %s" % _pair_text(low_off, low_on))
	# E. Microprueba: la misma fuente dentro de una casa, oyente que cambia de celda (caché vacía) o fijo.
	service.clear()
	service.buildings = houses
	var definition := SoundEventDefinition.new()
	definition.event_id = "probe_indoor"
	definition.category = SoundEventDefinition.Category.WEAPONS
	definition.cooldown_s = 0.0
	definition.variants.append(TestTones.click())
	var source := houses[1].global_position + Vector3(0.5, 1.5, 0.5)
	var outside := houses[1].global_position + Vector3(30, 1.5, 30)
	var micro := {}
	for mode in ["afuera", "dentro, caché vacía", "dentro, caché llena"]:
		var t0 := Time.get_ticks_usec()
		for i in MICRO_EVENTS:
			# Caché vacía: cada sonido con el oyente en otra celda (rejilla de 5 m).
			var listener := Vector3(-60.0 - (i % 40) * 5.0, 0, (i / 40) * 5.0) if mode == "dentro, caché vacía" else Vector3(-60, 0, 0)
			service.set_listener_point(listener)
			service.play_cue(definition, outside if mode == "afuera" else source)
		micro[mode] = float(Time.get_ticks_usec() - t0) / MICRO_EVENTS
		service.clear()
		service.buildings = houses
	print("E. Microprueba (µs por sonido encolado): afuera %.1f; dentro con la caché vacía %.1f; dentro con la caché llena %.1f"
		% [micro["afuera"], micro["dentro, caché vacía"], micro["dentro, caché llena"]])
	service.buildings = [] as Array[Building]
	# La meta se juzga con lo medido por dentro de la oclusión (exacto); la diferencia entre dos corridas
	# del cuadro completo tiene ±0,01 ms de ruido y además incluye que los sonidos apagados no llevan cola.
	var extra := maxf(town["occlusion_ms"] - town["between_ms"], posts["occlusion_ms"] - posts["between_ms"])
	var ok := extra <= INDOOR_BUDGET_MS
	print("RESULTADO (D1 y D2, S-4 adentro): %s (S-4 por dentro %.4f ms por cuadro; meta %.2f ms; el cuadro completo sube %+.3f ms con S-4 y S-4b). Peor caso D3: %.4f ms por dentro, %+.3f ms el cuadro"
		% ["dentro de la meta" if ok else "FUERA de la meta", extra, INDOOR_BUDGET_MS, posts["avg"] - posts_off["avg"],
			scattered["occlusion_ms"], scattered["avg"] - scattered_off["avg"]])
	# JUG-198: la meta de las casas en el medio es aparte (lo que suman a S-4) en el caso típico (D1 y D2).
	# JUG-200: el rodeo (S-4c) se mide aparte; corre dentro de la búsqueda de casas en el medio.
	var between_extra := maxf(town["between_ms"] - town["detour_ms"], posts["between_ms"] - posts["detour_ms"])
	var between_ok := between_extra <= INDOOR_BUDGET_MS
	print("RESULTADO (D1 y D2, S-4b casas en el medio): %s (%.4f ms por cuadro; meta %.2f ms). Cámara al ras (F): %.4f ms"
		% ["dentro de la meta" if between_ok else "FUERA de la meta", between_extra, INDOOR_BUDGET_MS, low_on["between_ms"] - low_on["detour_ms"]])
	var detour_extra := maxf(town["detour_ms"], posts["detour_ms"])
	var detour_ok := detour_extra <= INDOOR_BUDGET_MS
	print("RESULTADO (D1 y D2, S-4c rodeos): %s (%.4f ms por cuadro; meta %.2f ms; búsquedas D1 %d, D2 %d; tramos D2 %d; con rodeo D2 %d de %d tapados). D3: %.4f ms; F: %.4f ms"
		% ["dentro de la meta" if detour_ok else "FUERA de la meta", detour_extra, INDOOR_BUDGET_MS, town["detours"], posts["detours"],
			posts["segments"], posts["around"], posts["blocked"], scattered["detour_ms"], low_on["detour_ms"]])
	print("   S-4 + S-4b + S-4c por dentro: D1 %.4f, D2 %.4f, D3 %.4f, F %.4f ms por cuadro"
		% [town["occlusion_ms"], posts["occlusion_ms"], scattered["occlusion_ms"], low_on["occlusion_ms"]])
	return ok and between_ok and detour_ok


func _pair_text(off: Dictionary, on: Dictionary) -> String:
	return ("%.3f → %.3f ms (%+.3f), percentil 99 %.3f → %.3f; S-4 + S-4b por dentro %.4f ms por cuadro; dentro %d, evaluaciones %d, caché %d;"
		+ " casas en el medio (S-4b, %.4f ms por cuadro): búsquedas %d, caché %d, candidatas %d, tapados %d; rayos %d (%.0f/s);"
		+ " rodeos (S-4c, %.4f ms por cuadro): búsquedas %d, tramos %d, suenan por el rodeo %d") % [
		off["avg"], on["avg"], on["avg"] - off["avg"], off["p99"], on["p99"], on["occlusion_ms"], on["inside"], on["evaluations"],
		on["hits"], on["between_ms"] - on["detour_ms"], on["between"], on["between_hits"], on["candidates"], on["blocked"], on["rays"],
		on["rays"] / SECONDS, on["detour_ms"], on["detours"], on["segments"], on["around"]]


## El tiroteo de la parte C con una semilla fija. `share` de los disparos sale de dentro de `houses`: de
## POSTS_PER_HOUSE puestos fijos por casa (`posts`, como soldados que tiran desde su ventana) o de
## cualquier lugar de la casa. `register`: si el sonido conoce los edificios (sin ellos, los mismos
## disparos suenan como si fueran afuera: la referencia).
func _shot_run(service: SoundService, rifle: WeaponDefinition, houses: Array[Building], register: bool, share: float,
		posts: bool) -> Dictionary:
	service.clear()
	var registered: Array[Building] = []
	if register:
		registered = houses
	service.buildings = registered
	var occlusion := service.occlusion
	var start_evaluations := occlusion.evaluations
	var start_hits := occlusion.cache_hits
	var start_rays := occlusion.rays
	var start_busy := occlusion.busy_usec
	var start_between_busy := occlusion.between_busy_usec
	var start_between := occlusion.between_evaluations
	var start_between_hits := occlusion.between_hits
	var start_candidates := occlusion.between_candidates
	var start_detour_busy := occlusion.detour_busy_usec
	var start_detours := occlusion.detour_searches
	var start_segments := occlusion.detour_segments
	var blocked := [0]
	var count_blocked := func(report: SoundCueReport) -> void:
		if report.blocked_walls > 0:
			blocked[0] += 1
	service.cue_scheduled.connect(count_blocked)
	var inside := [0]
	var count_inside := func(report: SoundCueReport) -> void:
		if report.inside:
			inside[0] += 1
	service.cue_scheduled.connect(count_inside)
	var around := [0]
	var count_around := func(report: SoundCueReport) -> void:
		if report.detour:
			around[0] += 1
	service.cue_scheduled.connect(count_around)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1970
	var costs := PackedFloat64Array()
	var fired := 0
	var carry := 0.0
	var game_time := 0.0
	await create_timer(1.0).timeout
	while game_time < SECONDS:
		var delta := get_process_frame_time_hint()
		carry += EVENTS_PER_SECOND * delta
		var t0 := Time.get_ticks_usec()
		while carry >= 1.0:
			carry -= 1.0
			var angle := rng.randf() * TAU
			var origin := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.0, 1500.0) + Vector3(0, 1.5, 0)
			var pick := rng.randf()
			var house_index := rng.randi_range(0, maxi(houses.size() - 1, 0))
			var spot := Vector3(rng.randf_range(-3.5, 3.5), 1.5, rng.randf_range(-2.5, 2.5))
			if posts:
				var post := rng.randi_range(0, POSTS_PER_HOUSE - 1)
				spot = Vector3(-3.0 + 3.0 * post, 1.5, 2.0 if post % 2 == 0 else -2.0)
			if pick < share and not houses.is_empty():
				origin = houses[house_index].global_position + spot
			var aim := rng.randf() * TAU
			service.play_shot(origin, origin + Vector3(cos(aim), 0, sin(aim)) * rifle.max_range * rng.randf_range(0.3, 1.0), rifle)
			fired += 1
		var cost := Time.get_ticks_usec() - t0
		await process_frame
		game_time += delta
		costs.append(float(cost + service.last_advance_usec) / 1000.0)
	service.cue_scheduled.disconnect(count_around)
	service.cue_scheduled.disconnect(count_inside)
	service.cue_scheduled.disconnect(count_blocked)
	costs.sort()
	var total := 0.0
	for value in costs:
		total += value
	return {"avg": total / costs.size(), "p99": costs[mini(costs.size() - 1, int(costs.size() * 0.99))], "fired": fired,
		"inside": inside[0], "evaluations": occlusion.evaluations - start_evaluations,
		"hits": occlusion.cache_hits - start_hits, "rays": occlusion.rays - start_rays,
		"occlusion_ms": float(occlusion.busy_usec - start_busy) / 1000.0 / costs.size(),
		"between_ms": float(occlusion.between_busy_usec - start_between_busy) / 1000.0 / costs.size(),
		"between": occlusion.between_evaluations - start_between, "between_hits": occlusion.between_hits - start_between_hits,
		"candidates": occlusion.between_candidates - start_candidates, "blocked": blocked[0],
		"detour_ms": float(occlusion.detour_busy_usec - start_detour_busy) / 1000.0 / costs.size(),
		"detours": occlusion.detour_searches - start_detours, "segments": occlusion.detour_segments - start_segments,
		"around": around[0]}


## Duración prevista del próximo cuadro (con --fixed-fps es fija; si no, la del último cuadro).
func get_process_frame_time_hint() -> float:
	var fixed := Engine.max_fps
	return 1.0 / 60.0 if fixed <= 0 else 1.0 / fixed

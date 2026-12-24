extends TestSuite

## JUG-182 S-1a (doc 20, D407): núcleo del sonido del jugador. El sonido llega con la demora de la
## distancia en el suelo (343 m/s) hasta el punto de escucha; la altura y el zoom no suman demora; lo
## que está fuera de alcance no se encola; la pausa congela la cola; y el sonido no cambia la
## simulación. En headless el audio es el controlador Dummy: se prueba la lógica, no lo que se oye.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_frag_grenade.tres")
const FRAME: float = 1.0 / 60.0
const EPSILON: float = 0.000001
## Campo abierto del sur del campo de pruebas (el mismo de test_explosions).
const OPEN_POINT: Vector3 = Vector3(-12, 0, -50)
const SEED: int = 20261130
const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
## S-4: casa de prueba lejos del resto (las pruebas sueltas escuchan desde el origen).
const HOUSE_CENTER: Vector3 = Vector3(400, 0, 0)
## S-4b: calle de prueba (casas en fila a lo largo de z), lejos de todo lo demás.
const STREET: Vector3 = Vector3(-400, 0, 600)


func run() -> void:
	# Corrida sola, la suite empieza antes de que la raíz entre al árbol: sin esto nada puede sonar.
	await tree.process_frame
	_check_propagation()
	_check_queue_order()
	_check_mixer()
	await _check_standalone()
	await _check_pause()
	# S-1b: voces, prioridades, variantes, HDR, mezcla y cámara lenta.
	_check_variant_picker()
	await _check_voice_limits()
	await _check_steal()
	await _check_cooldown()
	await _check_hdr()
	await _check_slow_motion()
	# S-1c: lejanía sintetizada, zoom y eco por entorno.
	_check_bands()
	await _check_far_layer()
	await _check_environment()
	# S-1d: fichas, carpetas, biblioteca y validador.
	await _check_library()
	# S-2: disparos de infantería.
	await _check_shot_layers()
	_check_impact_materials()
	await _check_background()
	await _check_lab_shots()
	# S-3: fuego indirecto y escombros.
	await _check_shell_layers()
	await _check_lab_shells()
	# S-4: fuentes dentro de edificios.
	await _check_indoor()
	await _check_lab_indoor()
	# S-4b: casas en el medio.
	await _check_between()
	await _check_lab_sound_house()
	# S-4c: rodeos por las esquinas y las calles; variación de volumen.
	await _check_detour()
	await _check_volume_variation()
	await _check_echo_amount()
	# JUG-203: cola grabada, grabación lejana y el impacto apagable.
	_check_tail_gain()
	await _check_recorded_tail()
	await _check_far_reach()
	await _check_far_shots()
	await _check_impact_toggle()
	# JUG-209: firma por tirador, ráfagas que cortan la cola y andanada del Grad completa.
	await _check_shooter_signature()
	await _check_burst_tails()
	await _check_grad_salvo()
	# JUG-212: color por tirador, fundido propio de los robos y fundidos con el juego en pausa.
	await _check_shooter_color()
	await _check_steal_fade()
	await _check_paused_fades()
	await _check_lab()
	await _check_equivalence()


func _definition(range_m: float = 3000.0) -> SoundEventDefinition:
	var definition := SoundEventDefinition.new()
	definition.event_id = "test_click"
	definition.category = SoundEventDefinition.Category.WEAPONS
	definition.audible_range_m = range_m
	definition.variants.append(TestTones.click())
	return definition


func _check_propagation() -> void:
	check(is_equal_approx(SoundPropagation.arrival_delay(343.0), 1.0), "SND-P1: 343 m tardan 1,000 s")
	check(SoundPropagation.ground_distance(Vector3(0, 0, 0), Vector3(3, 50, 4)) == 5.0,
		"SND-P2: la distancia en el suelo no cuenta la altura")
	check(SoundPropagation.tone_distance(100.0, 40.0) == 140.0 and SoundPropagation.tone_distance(100.0, 40.0, 0.5) == 120.0,
		"SND-P3: la distancia de tono suma el alto de la cámara por el factor del zoom (D409)")
	var at_ref := SoundPropagation.distance_gain_db(10.0, 10.0, 3000.0)
	var at_double := SoundPropagation.distance_gain_db(20.0, 10.0, 3000.0)
	var near_edge := SoundPropagation.distance_gain_db(2900.0, 10.0, 3000.0)
	check(is_zero_approx(at_ref) and absf(at_double + 6.02) < 0.05,
		"SND-P4: −6 dB al duplicar la distancia (a 10 m %.2f dB, a 20 m %.2f dB)" % [at_ref, at_double])
	check(near_edge < SoundPropagation.distance_gain_db(2300.0, 10.0, 3000.0) - 6.0
			and SoundPropagation.distance_gain_db(3000.0, 10.0, 3000.0) == SoundPropagation.SILENCE_DB,
		"SND-P5: cerca del borde del alcance baja hasta silencio (a 2900 m %.1f dB)" % near_edge)


## Regresión de la cola: un sonido a 0 m y otro a 1000 m en el mismo cuadro, con 500 pendientes en
## medio y mezclados: salen en orden de llegada, y a igual hora en orden de entrada.
func _check_queue_order() -> void:
	var scheduler := SoundScheduler.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var far := _cue(1000.0 / 343.0, 50)
	scheduler.push(far)
	for i in 500:
		scheduler.push(_cue(rng.randf_range(0.0, 1000.0) / 343.0, 50))
	var near := _cue(0.0, 50)
	scheduler.push(near)
	var tie_a := _cue(1.5, 50)
	var tie_b := _cue(1.5, 50)
	scheduler.push(tie_a)
	scheduler.push(tie_b)
	var out := scheduler.pop_due(10.0)
	var ordered := true
	for i in range(1, out.size()):
		ordered = ordered and out[i - 1].arrival <= out[i].arrival
	check(out.size() == 504 and out[0] == near and out[-1] == far and ordered
			and out.find(tie_a) < out.find(tie_b) and scheduler.size() == 0,
		"SND-Q1: 504 sonidos salen en orden de llegada (el de 0 m primero, el de 1000 m último, empates en orden de entrada)")
	# Cola llena: sale el de menor prioridad; el nuevo de prioridad baja no entra.
	var small := SoundScheduler.new()
	small.capacity = 3
	small.push(_cue(1.0, 50))
	var weak := _cue(2.0, 10)
	small.push(weak)
	small.push(_cue(3.0, 50))
	var dropped := small.push(_cue(0.5, 90))
	var rejected := _cue(0.1, 5)
	check(dropped == weak and small.push(rejected) == rejected and small.size() == 3,
		"SND-Q2: con la cola llena sale el de menor prioridad (tope %d)" % small.capacity)


func _cue(arrival: float, priority: int) -> SoundScheduler.PendingCue:
	var cue := SoundScheduler.PendingCue.new()
	cue.arrival = arrival
	cue.priority = priority
	return cue


func _check_mixer() -> void:
	SoundMixer.setup()
	var count := AudioServer.bus_count
	SoundMixer.setup()
	var names: Array[StringName] = []
	for i in AudioServer.bus_count:
		names.append(AudioServer.get_bus_name(i))
	var unique := true
	for bus_name in SoundMixer.BUS_ORDER:
		unique = unique and names.count(bus_name) == 1
	var limiters := 0
	var master := AudioServer.get_bus_index(SoundMixer.MASTER)
	for i in AudioServer.get_bus_effect_count(master):
		limiters += 1 if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter else 0
	check(AudioServer.bus_count == count and unique and limiters == 1
			and is_equal_approx(SoundMixer.master_limiter().ceiling_db, SoundMixer.LIMITER_CEILING_DB),
		"SND-12a: los buses se crean una vez (Master con limitador a −1 dB y las 6 categorías), sin duplicar")
	# SND-12 (S-1b): en Master, compresor y después limitador (lo último); en World, el compresor que
	# escucha a «Voices». Sin duplicados tras dos llamadas.
	var master_chain := SoundMixer.effect_classes(SoundMixer.MASTER)
	var world_chain := SoundMixer.effect_classes(SoundMixer.WORLD)
	var glue_at := master_chain.find("AudioEffectCompressor")
	check(master_chain.count("AudioEffectCompressor") == 1 and glue_at >= 0
			and glue_at == master_chain.find("AudioEffectHardLimiter") - 1
			and master_chain[-1] == "AudioEffectHardLimiter"
			and world_chain.count("AudioEffectCompressor") == 1
			and SoundMixer.world_ducker().sidechain == SoundMixer.VOICES,
		"SND-12: Master = %s (compresor y luego limitador); World = %s con sidechain «%s»"
			% [master_chain, world_chain, SoundMixer.world_ducker().sidechain])
	check(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Explosions")) == &"World"
			and AudioServer.get_bus_send(AudioServer.get_bus_index(&"UI")) == &"Master",
		"SND-12b: las categorías del mundo pasan por World; la interfaz va directo al Master")


## Servicio suelto con la mezcla por defecto (no la de `assets/sound/mix_settings.tres`, que el usuario
## puede cambiar).
## Mezcla por defecto sin colas de eco: las pruebas de S-1a y S-1b cuentan una voz por sonido.
func _no_tail_mix() -> SoundMixSettings:
	var mix := SoundMixSettings.new()
	mix.near_tail_share = 0.0
	mix.far_tail_share = 0.0
	return mix


func _new_service(voice_count: int = 8, mix: SoundMixSettings = null) -> SoundService:
	var service := SoundService.new()
	tree.root.add_child(service)
	service.setup(null, voice_count, mix if mix != null else _no_tail_mix())
	service.manual_clock = true
	service.set_listener_point(Vector3.ZERO)
	return service


## Avanza `service` de a un cuadro hasta que no queden pendientes (como mucho `seconds`).
func _drain(service: SoundService, seconds: float) -> void:
	for i in ceili(seconds / FRAME):
		if service.pending_count() == 0:
			return
		service.advance(FRAME)


func _late(report: SoundCueReport) -> float:
	return report.played_at - report.scheduled_at - report.delay


func _check_standalone() -> void:
	var service := _new_service()
	var definition := _definition()
	var played: Array[SoundCueReport] = []
	service.cue_played.connect(func(report: SoundCueReport) -> void: played.append(report))

	# SND-02: dos eventos en el mismo cuadro, el lejano primero.
	var far := service.play_cue(definition, Vector3(0, 0, -343.0))
	var near := service.play_cue(definition, Vector3(34.3, 0, 0))
	_drain(service, 2.0)
	check(played.size() == 2 and played[0] == near and played[1] == far
			and absf(near.played_at - near.scheduled_at - 0.1) <= FRAME + EPSILON
			and absf(far.played_at - far.scheduled_at - 1.0) <= FRAME + EPSILON
			and far.outcome == SoundCueReport.Outcome.PLAYED,
		"SND-02: a 34,3 m y a 343 m en el mismo cuadro salen en ese orden, a %.3f s y %.3f s"
			% [near.played_at - near.scheduled_at, far.played_at - far.scheduled_at])

	# SND-03: 10 m encima del punto de escucha: demora 0.
	played.clear()
	var above := service.play_cue(definition, Vector3(0, 10, 0))
	service.advance(FRAME)
	check(above.delay == 0.0 and played.size() == 1, "SND-03: una fuente 10 m arriba suena sin demora (la altura no suma, D407)")

	# SND-04: fuera de alcance.
	var short := _definition(500.0)
	var pending := service.pending_count()
	var outside := service.play_cue(short, Vector3(600, 0, 0))
	check(outside.outcome == SoundCueReport.Outcome.OUT_OF_RANGE and service.pending_count() == pending
			and outside.outcome_text() == "fuera de alcance",
		"SND-04: más allá del alcance no se encola; el informe dice «%s»" % outside.outcome_text())

	# Sin voces libres: se descarta (S-1a; robo de voces en S-1b).
	played.clear()
	# Las voces de los chasquidos de arriba pueden seguir ocupadas (30 ms de tiempo real).
	service.voices.stop_all()
	var long := _definition()
	long.variants = [TestTones.boom()]
	# Sin tope por ficha (S-1b), para medir el límite total.
	long.max_instances = 64
	for i in 12:
		# A 3 m entre sí: lugares distintos para el enfriamiento (S-1b).
		service.play_cue(long, Vector3(3 * i, 0, 0))
	_drain(service, 1.0)
	var no_voice := played.filter(func(r: SoundCueReport) -> bool: return r.outcome == SoundCueReport.Outcome.NO_VOICE).size()
	check(no_voice == 4 and service.voices.active_count() == 8,
		"SND-V1: con 8 voces y 12 sonidos a la vez, 8 suenan y 4 se descartan «sin voz libre» (%d)" % no_voice)

	# clear(): sin pendientes ni voces.
	service.play_cue(definition, Vector3(300, 0, 0))
	service.clear()
	check(service.pending_count() == 0 and service.voices.active_count() == 0, "SND-C1: clear() vacía la cola y apaga las voces")

	# El generador del sonido es propio: no es la semilla de ninguna batalla.
	check(service.picker.rng_seed() == SoundVariantPicker.DEFAULT_SEED, "SND-R1: el sonido usa su propio generador al azar")
	service.queue_free()
	await tree.process_frame


# --- S-1b -------------------------------------------------------------------------------------------

func _def(event_id: String, category: SoundEventDefinition.Category, stream: AudioStream,
		priority: int = 50, volume_db: float = 0.0) -> SoundEventDefinition:
	var definition := SoundEventDefinition.new()
	definition.event_id = event_id
	definition.category = category
	definition.priority = priority
	definition.volume_db = volume_db
	definition.max_instances = 64
	definition.variants.append(stream)
	return definition


func _count(reports: Array[SoundCueReport], outcome: SoundCueReport.Outcome) -> int:
	return reports.filter(func(r: SoundCueReport) -> bool: return r.outcome == outcome).size()


## SND-09: 3 variantes, 300 elecciones con semilla fija: nunca la misma dos veces seguidas, tono
## dentro de ± semitonos, y la misma semilla da la misma secuencia.
func _check_variant_picker() -> void:
	var definition := _def("variants", SoundEventDefinition.Category.WEAPONS, TestTones.shot(0))
	definition.variants.append(TestTones.shot(1))
	definition.variants.append(TestTones.shot(2))
	definition.pitch_random_semitones = 1.5
	var runs: Array[String] = []
	var repeats := 0
	var pitch_ok := true
	var used := [0, 0, 0]
	for run_index in 2:
		var picker := SoundVariantPicker.new(1234)
		var sequence := PackedStringArray()
		var last := -1
		for i in 300:
			var choice := picker.pick(definition, i * 0.1)
			repeats += 1 if choice == last else 0
			last = choice
			used[choice] += 1
			pitch_ok = pitch_ok and absf(picker.last_semitones) <= 1.5 \
				and is_equal_approx(picker.last_pitch_scale, pow(2.0, picker.last_semitones / 12.0))
			sequence.append("%d:%.4f" % [choice, picker.last_semitones])
		runs.append(",".join(sequence))
	check(repeats == 0 and pitch_ok and runs[0] == runs[1] and used.min() > 100,
		"SND-09: 300 elecciones con 3 variantes: ninguna repetida seguida, tono dentro de ±1,5 semitonos, misma semilla → misma secuencia (usos %s)" % [used])
	# Con una sola variante no hay nada que alternar: siempre la 0, sin fallar.
	var single := _def("single", SoundEventDefinition.Category.WEAPONS, TestTones.shot(0))
	var single_picker := SoundVariantPicker.new()
	check(single_picker.pick(single, 0.0) == 0 and single_picker.pick(single, 0.1) == 0,
		"SND-09b: con una sola grabación se usa siempre esa")


## SND-07: 100 pedidos en un cuadro con límite 40: 40 suenan y los 60 restantes dicen por qué.
func _check_voice_limits() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES)
	var definitions: Array[SoundEventDefinition] = []
	for category in SoundEventDefinition.Category.size():
		# Prioridad que compensa el peso de la categoría: todos con el mismo puntaje, nadie roba.
		definitions.append(_def("limit_%d" % category, category, TestTones.boom(), 50 - int(VoicePool.CATEGORY_WEIGHT[category])))
	var played: Array[SoundCueReport] = []
	service.cue_played.connect(func(report: SoundCueReport) -> void: played.append(report))
	for i in 100:
		# En un anillo de 50 m: todos a la misma distancia, cada uno en su lugar.
		var angle := TAU * i / 100.0
		service.play_cue(definitions[i % definitions.size()], Vector3(cos(angle), 0, sin(angle)) * 50.0)
	_drain(service, 0.5)
	var ok_count := _count(played, SoundCueReport.Outcome.PLAYED)
	var total_full := _count(played, SoundCueReport.Outcome.NO_VOICE)
	var category_full := _count(played, SoundCueReport.Outcome.NO_VOICE_CATEGORY)
	check(played.size() == 100 and ok_count == 40 and service.voices.active_count() == 40
			and total_full + category_full == 60 and total_full > 0 and category_full > 0,
		"SND-07: 100 pedidos en un cuadro, límite 40: suenan %d; descartados %d por «%s» y %d por «%s»"
			% [ok_count, total_full, SoundCueReport.OUTCOME_TEXT[SoundCueReport.Outcome.NO_VOICE], category_full,
				SoundCueReport.OUTCOME_TEXT[SoundCueReport.Outcome.NO_VOICE_CATEGORY]])
	var ui_active := service.voices.active_in_category(SoundEventDefinition.Category.UI)
	var weapons_active := service.voices.active_in_category(SoundEventDefinition.Category.WEAPONS)
	check(ui_active <= service.settings.ui_voices and weapons_active <= service.settings.weapons_voices,
		"SND-07b: ninguna categoría pasa su límite (armas %d de %d, interfaz %d de %d)"
			% [weapons_active, service.settings.weapons_voices, ui_active, service.settings.ui_voices])
	# Límite de la ficha (max_instances).
	service.clear()
	played.clear()
	var limited := _def("limited", SoundEventDefinition.Category.EXPLOSIONS, TestTones.boom())
	limited.max_instances = 3
	for i in 5:
		service.play_cue(limited, Vector3(10.0 + 3.0 * i, 0, 0))
	_drain(service, 0.5)
	check(_count(played, SoundCueReport.Outcome.PLAYED) == 3 and _count(played, SoundCueReport.Outcome.NO_VOICE_EVENT) == 2,
		"SND-07c: una ficha con «máximo 3 a la vez» y 5 pedidos: 3 suenan y 2 dicen «%s»"
			% SoundCueReport.OUTCOME_TEXT[SoundCueReport.Outcome.NO_VOICE_EVENT])
	service.queue_free()
	await tree.process_frame


## SND-08: armas llenas de disparos lejanos; una explosión cercana suena igual (su propio límite), y
## si además el total está lleno le quita la voz a un arma lejana. Un arma cercana le quita la voz a
## una lejana de su categoría; una igual de lejana no.
func _check_steal() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES)
	var far_gun := _def("far_gun", SoundEventDefinition.Category.WEAPONS, TestTones.boom())
	var explosion := _def("near_blast", SoundEventDefinition.Category.EXPLOSIONS, TestTones.boom(), 80)
	var played: Array[SoundCueReport] = []
	service.cue_played.connect(func(report: SoundCueReport) -> void: played.append(report))
	for i in 16:
		service.play_cue(far_gun, Vector3(cos(i * 0.3), 0, sin(i * 0.3)) * 800.0)
	_drain(service, 3.0)
	var weapons_full := service.voices.active_in_category(SoundEventDefinition.Category.WEAPONS) == 16
	var blast := service.play_cue(explosion, Vector3(30, 0, 0))
	_drain(service, 1.0)
	check(weapons_full and blast.outcome == SoundCueReport.Outcome.PLAYED and blast.stole_from.is_empty(),
		"SND-08a: con las 16 voces de armas ocupadas, una explosión a 30 m suena con su propio límite sin robar")
	# Arma cercana contra armas lejanas: roba; arma igual de lejana: no.
	var near_gun := _def("near_gun", SoundEventDefinition.Category.WEAPONS, TestTones.boom())
	var other_far := _def("other_far_gun", SoundEventDefinition.Category.WEAPONS, TestTones.boom())
	var near := service.play_cue(near_gun, Vector3(20, 0, 0))
	var equal := service.play_cue(other_far, Vector3(0, 0, 800))
	_drain(service, 3.0)
	var cut := played.filter(func(r: SoundCueReport) -> bool: return r.cut_short).size()
	check(near.outcome == SoundCueReport.Outcome.PLAYED and near.stole_from == "far_gun" and cut >= 1
			and equal.outcome == SoundCueReport.Outcome.NO_VOICE_CATEGORY and service.voices.steal_count == 1,
		"SND-08b: un arma a 20 m (puntaje %.1f) le quita la voz a una a 800 m (%.1f); otra a 800 m no roba («%s»)"
			% [near.score, played[0].score, equal.outcome_text()])
	service.queue_free()
	await tree.process_frame
	# Total lleno (16 voces en total): la explosión roba a un arma lejana.
	var tight := SoundMixSettings.new()
	tight.max_voices = 16
	tight.near_tail_share = 0.0
	tight.far_tail_share = 0.0
	var small := _new_service(16, tight)
	for i in 16:
		small.play_cue(far_gun, Vector3(cos(i * 0.3), 0, sin(i * 0.3)) * 800.0)
	_drain(small, 3.0)
	var blast2 := small.play_cue(explosion, Vector3(30, 0, 0))
	_drain(small, 1.0)
	check(blast2.outcome == SoundCueReport.Outcome.PLAYED and blast2.stole_from == "far_gun"
			and small.voices.active_count() == 16,
		"SND-08: con el total lleno de armas lejanas, la explosión cercana (puntaje %.1f) le quita la voz a un arma a 800 m"
			% blast2.score)
	small.queue_free()
	await tree.process_frame


## SND-10: la misma ficha en el mismo lugar dos veces dentro de `cooldown_s`: la segunda se descarta.
func _check_cooldown() -> void:
	var service := _new_service()
	var definition := _def("cooldown", SoundEventDefinition.Category.WEAPONS, TestTones.click())
	definition.cooldown_s = 0.1
	var first := service.play_cue(definition, Vector3(40, 0, 0))
	service.advance(0.05)
	var second := service.play_cue(definition, Vector3(40.5, 0, 0))
	var elsewhere := service.play_cue(definition, Vector3(60, 0, 0))
	service.advance(0.1)
	var later := service.play_cue(definition, Vector3(40, 0, 0))
	check(first.outcome != SoundCueReport.Outcome.COOLDOWN and second.outcome == SoundCueReport.Outcome.COOLDOWN
			and elsewhere.outcome != SoundCueReport.Outcome.COOLDOWN and later.outcome != SoundCueReport.Outcome.COOLDOWN,
		"SND-10: el mismo evento a 0,5 m y 0,05 s del anterior se descarta («%s»); en otro lugar o pasado el enfriamiento, no"
			% second.outcome_text())
	service.queue_free()
	await tree.process_frame


## SND-11: una explosión a 20 m tapa un disparo a 600 m que llega justo después (HDR); sin la
## explosión, el mismo disparo suena.
func _check_hdr() -> void:
	var shot := _def("hdr_shot", SoundEventDefinition.Category.WEAPONS, TestTones.click(), 50, -10.0)
	var blast := _def("hdr_blast", SoundEventDefinition.Category.EXPLOSIONS, TestTones.boom(), 80)
	var results: Array[SoundCueReport] = []
	for with_blast in [true, false]:
		var service := _new_service()
		var far_shot := service.play_cue(shot, Vector3(600, 0, 0))
		# El disparo llega a los 1,749 s; la explosión a 20 m se pide para llegar 0,1 s antes.
		_advance_to(service, far_shot.delay - 0.1 - 20.0 / 343.0)
		var near_blast: SoundCueReport = service.play_cue(blast, Vector3(0, 0, 20)) if with_blast else null
		_drain(service, 2.0)
		results.append(far_shot)
		if with_blast:
			results.append(near_blast)
		service.queue_free()
		await tree.process_frame
	var masked := results[0]
	var blast_report := results[1]
	var alone := results[2]
	check(blast_report.outcome == SoundCueReport.Outcome.PLAYED and masked.outcome == SoundCueReport.Outcome.MASKED
			and alone.outcome == SoundCueReport.Outcome.PLAYED,
		"SND-11: explosión a 20 m (%.1f dB) y disparo a 600 m (%.1f dB) justo después: el disparo «%s»; sin la explosión, «%s»"
			% [blast_report.gain_db, masked.gain_db, masked.outcome_text(), alone.outcome_text()])
	# La marca se olvida: 1 s quieta y luego baja 10 dB por segundo.
	var service := _new_service()
	service.play_cue(blast, Vector3.ZERO)
	service.advance(FRAME)
	var top := service.hdr_mark_db()
	service.advance(1.0)
	var held := service.hdr_mark_db()
	service.advance(2.0)
	var released := service.hdr_mark_db()
	check(is_equal_approx(held, top) and absf(released - (top - 20.0)) < 0.5,
		"SND-11b: la marca HDR se mantiene 1 s (%.1f dB) y luego baja 10 dB/s (a los 3 s: %.1f dB)" % [held, released])
	service.queue_free()
	await tree.process_frame


func _advance_to(service: SoundService, at: float) -> void:
	while service.clock + FRAME <= at:
		service.advance(FRAME)
	service.advance(maxf(at - service.clock, 0.0))


## SND-12c: cámara lenta ×0,25. «Seguir»: las voces del mundo van a 0,25 de velocidad (la interfaz no);
## «silenciar»: los buses del mundo quedan en silencio. Al volver a ×1, todo vuelve.
func _check_slow_motion() -> void:
	var service := _new_service()
	var world := _def("slow_world", SoundEventDefinition.Category.EXPLOSIONS, TestTones.boom())
	world.pitch_random_semitones = 0.0
	var ui := _def("slow_ui", SoundEventDefinition.Category.UI, TestTones.boom())
	ui.pitch_random_semitones = 0.0
	var world_report := service.play_cue(world, Vector3(5, 0, 0))
	var ui_report := service.play_cue(ui, Vector3(-5, 0, 0))
	_drain(service, 0.5)
	service.update_slow_motion(0.1, 0.25)
	var world_pitch := service.voices.player(world_report.voice).pitch_scale
	var ui_pitch := service.voices.player(ui_report.voice).pitch_scale
	service.update_slow_motion(0.1, 1.0)
	var back_pitch := service.voices.player(world_report.voice).pitch_scale
	check(is_equal_approx(world_pitch, 0.25) and is_equal_approx(ui_pitch, 1.0) and is_equal_approx(back_pitch, 1.0)
			and is_equal_approx(AudioServer.playback_speed_scale, 1.0) and service.slow_motion_mute_level == 0.0,
		"SND-12c: «seguir» con ×0,25: el mundo suena a %.2f de velocidad, la interfaz a %.2f; al volver, %.2f"
			% [world_pitch, ui_pitch, back_pitch])
	service.queue_free()
	await tree.process_frame
	var mute_mix := SoundMixSettings.new()
	mute_mix.near_tail_share = 0.0
	mute_mix.slow_motion_audio = SoundMixSettings.SlowMotionAudio.MUTE
	var muted := _new_service(8, mute_mix)
	var world_bus := AudioServer.get_bus_index(SoundMixer.WORLD)
	var ui_bus := AudioServer.get_bus_index(&"UI")
	var before := AudioServer.get_bus_volume_db(world_bus)
	muted.update_slow_motion(0.1, 0.25)
	var halfway := AudioServer.get_bus_volume_db(world_bus)
	muted.update_slow_motion(0.5, 0.25)
	var silent := AudioServer.get_bus_volume_db(world_bus)
	var ui_volume := AudioServer.get_bus_volume_db(ui_bus)
	var voices_silent := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(SoundMixer.VOICES))
	muted.update_slow_motion(0.5, 1.0)
	var restored := AudioServer.get_bus_volume_db(world_bus)
	check(halfway < before and halfway > SoundMixer.MUTED_DB and silent == SoundMixer.MUTED_DB
			and voices_silent == SoundMixer.MUTED_DB and is_equal_approx(ui_volume, 0.0)
			and is_equal_approx(restored, before) and is_equal_approx(muted.voices.time_pitch, 1.0),
		"SND-12d: «silenciar» con ×0,25: el bus World baja con fundido (%.1f dB a los 0,1 s) hasta silencio (%.0f dB), la interfaz no; al volver, %.1f dB"
			% [halfway, silent, restored])
	# Si se cierra el mapa en cámara lenta silenciada, los buses vuelven a su volumen.
	muted.update_slow_motion(0.5, 0.25)
	muted.queue_free()
	await tree.process_frame
	check(is_equal_approx(AudioServer.get_bus_volume_db(world_bus), before),
		"SND-12e: al cerrar el mapa en cámara lenta silenciada, el bus World vuelve a %.1f dB" % AudioServer.get_bus_volume_db(world_bus))


## SND-05: con el árbol en pausa la cola se congela y la demora restante se conserva.
func _check_pause() -> void:
	var service := _new_service()
	service.manual_clock = false
	var report := service.play_cue(_definition(), Vector3(171.5, 0, 0))
	for i in 10:
		await tree.process_frame
	var clock_before := service.clock
	tree.paused = true
	for i in 60:
		await tree.process_frame
	var frozen := service.clock == clock_before and report.outcome == SoundCueReport.Outcome.PENDING
	tree.paused = false
	for i in 60:
		if report.outcome != SoundCueReport.Outcome.PENDING:
			break
		await tree.process_frame
	var waited := report.played_at - report.scheduled_at
	check(frozen and report.outcome == SoundCueReport.Outcome.PLAYED and _late(report) >= -EPSILON and _late(report) <= FRAME + EPSILON,
		"SND-05: en pausa no suena; al despausar llega a los %.3f s de reloj de sonido (demora 0,500 s)" % waited)
	service.queue_free()
	await tree.process_frame


## En el campo de pruebas, con la cámara táctica: demora igual con zoom cercano y lejano, y la
## explosión del juego llega al sonido.
func _check_lab() -> void:
	var h := LabHarness.new(tree, LAB_FIELD_SCENE)
	var lab := await h.open()
	var service := lab.player_sound
	var camera := lab.tactical_camera
	check(service.audio_listener.is_current() and service.voices.voice_count() == VoicePool.DEFAULT_VOICES,
		"SND-L1: el laboratorio crea el sonido: oyente actual y %d voces" % service.voices.voice_count())
	service.manual_clock = true
	var results: Array[String] = []
	var ok := true
	for zoom in [TacticalCamera.MIN_DISTANCE, TacticalCamera.MAX_DISTANCE]:
		camera.distance = zoom
		var report := service.play_cue(_definition(), camera.global_position + Vector3(343.0, 0, 0))
		_drain(service, 2.0)
		var waited := report.played_at - report.scheduled_at
		results.append("cámara a %d m: %.3f s (tono %.0f m)" % [zoom, waited, report.tone_distance])
		ok = ok and is_equal_approx(report.delay, 1.0) and _late(report) >= -EPSILON and _late(report) <= FRAME + EPSILON
	check(ok, "SND-01: fuente a 343 m: demora 1,000 s ± 1 cuadro con el zoom cercano y el lejano (%s)" % ", ".join(results))

	# La explosión del juego (señal `exploded`) programa el golpe de prueba con su demora.
	service.manual_clock = false
	var scheduled: Array[SoundCueReport] = []
	service.cue_scheduled.connect(func(report: SoundCueReport) -> void: scheduled.append(report))
	var point := camera.global_position + Vector3(68.6, 0, 0)
	point.y = 0.0
	lab.explosions.detonate(GRENADE, point)
	# S-3: la explosión y, un momento después, sus escombros.
	var booms := _reports_by_event(scheduled, SoundService.TEST_EXPLOSION_ID)
	var report: SoundCueReport = booms[0] if booms.size() == 1 and scheduled.size() == 2 else null
	for i in 40:
		if report == null or report.outcome != SoundCueReport.Outcome.PENDING:
			break
		await tree.process_frame
	check(report != null and report.event_id == SoundService.TEST_EXPLOSION_ID and absf(report.delay - 0.2) < 0.002
			and report.outcome == SoundCueReport.Outcome.PLAYED and String(report.bus).begins_with("Explosions_B"),
		"SND-L2: una granada a 68,6 m del punto de escucha suena %.3f s después, en el bus Explosions" % (report.played_at - report.scheduled_at if report != null else -1.0))
	await h.close_lab()
	await h.dispose()


## SND-06: la misma explosión, con el sonido conectado y sin él, da el mismo resultado en la
## simulación (daño, metralla, presión de supresión y estado del generador de la batalla).
func _check_equivalence() -> void:
	var with_sound := await _battle_snapshot(true)
	var without_sound := await _battle_snapshot(false)
	check(with_sound["played"] >= 1 and without_sound["played"] == 0,
		"SND-06a: en una corrida el sonido sonó (%d) y en la otra no (%d)" % [with_sound["played"], without_sound["played"]])
	check(with_sound["state"] == without_sound["state"] and not str(with_sound["state"]).is_empty(),
		"SND-06: la simulación da lo mismo con sonido y sin él (%s)" % with_sound["summary"])


func _battle_snapshot(sound_on: bool) -> Dictionary:
	var h := LabHarness.new(tree, LAB_FIELD_SCENE)
	var lab := await h.open()
	lab.reseed(SEED)
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	var played := [0]
	if sound_on:
		lab.player_sound.cue_played.connect(func(_report: SoundCueReport) -> void: played[0] += 1)
	else:
		lab.player_sound.disconnect_sources()
	var blues: Array[Soldier] = []
	for unit in lab.units:
		if unit.faction_id == Lab.FACTION_ID:
			blues.append(unit)
	for i in mini(6, blues.size()):
		var angle := TAU * i / 6.0
		var unit := blues[i]
		unit.global_position = OPEN_POINT + Vector3(cos(angle), 0, sin(angle)) * (3.0 + i)
		unit.velocity = Vector3.ZERO
		unit.posture.target_stance = Posture.Stance.STANDING
		unit.posture._apply(Posture.Stance.STANDING)
	await h.wait_physics(5)
	var report := lab.explosions.detonate(GRENADE, OPEN_POINT)
	var state: Array[String] = []
	for i in mini(6, blues.size()):
		var unit := blues[i]
		state.append("%s:%.3f:%d:%s" % [unit.entity_id, unit.health.current, unit.health.state, unit.health.wounds.keys()])
	state.append("hits=%s" % report.fragment_hits)
	state.append("pressure=%s" % report.pressure_by_id)
	state.append("rng=%d" % lab.explosions._rng.state)
	for i in 30:
		await tree.process_frame
	var total_hits := 0
	for hits: int in report.fragment_hits.values():
		total_hits += hits
	var summary := "%d soldados alcanzados, %d fragmentos" % [report.fragment_hits.size(), total_hits]
	await h.close_lab()
	await h.dispose()
	return {"state": "|".join(state), "played": played[0], "summary": summary}


# --- S-1c -------------------------------------------------------------------------------------------

## SND-13, SND-15 y los buses: bandas por distancia de tono, eco que crece con la distancia, y los
## buses de banda y de eco creados una sola vez con sus efectos.
func _check_bands() -> void:
	var edges := SoundMixSettings.new().band_edges_m
	var bands := PackedInt32Array()
	for tone in [10.0, 60.0, 200.0, 500.0, 1000.0]:
		bands.append(SoundPropagation.band_for(tone, edges))
	check(bands == PackedInt32Array([0, 1, 2, 3, 4]), "SND-13: a 10, 60, 200, 500 y 1000 m de tono: bandas %s" % [bands])
	var near := SoundPropagation.tail_share(20.0, 0.1, 0.8, 600.0)
	var far := SoundPropagation.tail_share(600.0, 0.1, 0.8, 600.0)
	var rising := true
	var last := 0.0
	for d in range(1, 3000, 7):
		var share := SoundPropagation.tail_share(float(d), 0.1, 0.8, 600.0)
		rising = rising and share >= last - EPSILON
		last = share
	check(is_equal_approx(near, 0.1) and is_equal_approx(far, 0.8) and rising,
		"SND-15: la parte de eco sube de %.2f (20 m) a %.2f (600 m) sin bajar en ningún tramo" % [near, far])
	SoundMixer.setup()
	var count := AudioServer.bus_count
	SoundMixer.setup()
	var cutoffs := PackedFloat32Array()
	var b0_filtered := false
	for band in SoundMixer.BAND_COUNT:
		var index := AudioServer.get_bus_index(SoundMixer.band_bus(SoundEventDefinition.Category.WEAPONS, band))
		for i in AudioServer.get_bus_effect_count(index):
			var filter := AudioServer.get_bus_effect(index, i) as AudioEffectLowPassFilter
			if filter != null and AudioServer.is_bus_effect_enabled(index, i):
				if band == 0:
					b0_filtered = true
				cutoffs.append(filter.cutoff_hz)
	var town := SoundMixer.effect_classes(&"Echo_Town")
	var field := SoundMixer.effect_classes(&"Echo_Field")
	var reverb := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Echo_Field"), 0) as AudioEffectReverb
	check(AudioServer.bus_count == count and not b0_filtered and cutoffs == PackedFloat32Array([9000, 4500, 2000, 800])
			and town == PackedStringArray(["AudioEffectDelay", "AudioEffectReverb"]) and field == PackedStringArray(["AudioEffectReverb"])
			and reverb != null and reverb.dry == 0.0
			and AudioServer.get_bus_send(AudioServer.get_bus_index(&"Weapons_B3")) == &"Weapons"
			and AudioServer.get_bus_send(AudioServer.get_bus_index(&"Echo_Town")) == SoundMixer.ECHO,
		"SND-12f: %d buses sin duplicar; cortes de agudos B1–B4 %s Hz (B0 sin filtro); eco del pueblo %s, del campo %s (solo eco)"
			% [count, cutoffs, town, field])


## SND-14 y SND-16: zoom y grabación lejana real.
func _check_far_layer() -> void:
	var mix := SoundMixSettings.new()
	var service := _new_service(VoicePool.DEFAULT_VOICES, mix)
	var definition := _def("far_test", SoundEventDefinition.Category.EXPLOSIONS, TestTones.boom())
	definition.audible_range_m = 3000.0
	# SND-14: misma fuente a 90 m con la cámara a 8 m y a 65 m de alto.
	service.set_listener_point(Vector3.ZERO, 8.0)
	var low := service.play_cue(definition, Vector3(90, 0, 0))
	service.set_listener_point(Vector3.ZERO, 65.0)
	var high := service.play_cue(definition, Vector3(90, 0, 3))
	check(high.tone_distance > low.tone_distance and high.band >= low.band and absf(high.delay - low.delay) < 0.001
			and high.tail_share > low.tail_share,
		"SND-14: zoom cercano: tono %.0f m, banda B%d, eco %.2f; lejano: %.0f m, B%d, eco %.2f; demora igual (%.3f s)"
			% [low.tone_distance, low.band, low.tail_share, high.tone_distance, high.band, high.tail_share, high.delay])
	service.clear()
	service.voices.stop_all()
	# SND-16: con grabación lejana: a 450 m suenan las dos repartidas a la mitad; a 700 m solo la lejana.
	service.set_listener_point(Vector3.ZERO, 0.0)
	definition.far_variants.append(TestTones.boom(2))
	var mid := service.play_cue(definition, Vector3(450, 0, 0))
	var beyond := service.play_cue(definition, Vector3(0, 0, 700))
	_drain(service, 3.0)
	var main_db := service.voices.player(mid.voice).volume_db if mid.voice >= 0 else -999.0
	var far_db := service.voices.player(mid.far_voice).volume_db if mid.far_voice >= 0 else -999.0
	check(mid.layers.has("main") and mid.layers.has("far") and is_equal_approx(mid.far_weight, 0.5)
			and absf(main_db - far_db) < 0.01 and beyond.layers.has("far") and not beyond.layers.has("main")
			and beyond.outcome == SoundCueReport.Outcome.PLAYED,
		"SND-16: a 450 m capas %s (cerca %.1f dB, lejana %.1f dB); a 700 m capas %s" % [mid.layers, main_db, far_db, beyond.layers])
	service.queue_free()
	await tree.process_frame


## SND-17 y SND-17b: el eco va al bus del entorno del lugar del disparo; los otros quedan en silencio.
func _check_environment() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	service.set_environment(SoundMixer.EchoSpace.TOWN)
	var definition := _def("env_test", SoundEventDefinition.Category.EXPLOSIONS, TestTones.boom())
	# Sin una Camera3D en el viewport los reproductores 3D no suenan (hallazgo de S-1a).
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.make_current()
	# El controlador Dummy mezcla de verdad: se captura lo que sale de cada bus de eco.
	var captures := {}
	for bus_name in SoundMixer.ECHO_BUSES:
		var capture := AudioEffectCapture.new()
		capture.buffer_length = 1.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus_name), capture, -1)
		captures[bus_name] = capture
	var report := service.play_cue(definition, Vector3(200, 0, 0))
	_drain(service, 1.0)
	var tail_bus := service.voices.player(report.tail_voice).bus if report.tail_voice >= 0 else &""
	var peaks := {}
	var until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < until:
		await tree.process_frame
		for bus_name in SoundMixer.ECHO_BUSES:
			var capture: AudioEffectCapture = captures[bus_name]
			var peak := 0.0
			for frame in capture.get_buffer(capture.get_frames_available()):
				peak = maxf(peak, absf(frame.x))
			peaks[bus_name] = maxf(float(peaks.get(bus_name, -200.0)), linear_to_db(peak) if peak > 0.0 else -200.0)
	for bus_name in SoundMixer.ECHO_BUSES:
		var index := AudioServer.get_bus_index(bus_name)
		AudioServer.remove_bus_effect(index, AudioServer.get_bus_effect_count(index) - 1)
	camera.queue_free()
	check(report.layers.has("tail") and tail_bus == &"Echo_Town" and report.echo_bus == &"Echo_Town"
			and peaks[&"Echo_Town"] > -150.0 and peaks[&"Echo_Field"] <= -150.0 and peaks[&"Echo_Forest"] <= -150.0,
		"SND-17: en el pueblo la cola va a %s (pico %.0f dB); campo %.0f dB y bosque %.0f dB en silencio"
			% [tail_bus, peaks[&"Echo_Town"], peaks[&"Echo_Field"], peaks[&"Echo_Forest"]])
	# SND-17b: oyente en el campo, disparo dentro de una zona de pueblo (x > 100).
	service.set_environment(SoundMixer.EchoSpace.FIELD)
	service.environment_provider = func(position: Vector3) -> int:
		return SoundMixer.EchoSpace.TOWN if position.x > 100.0 else SoundMixer.EchoSpace.FIELD
	var in_town := service.play_cue(definition, Vector3(150, 0, 30))
	var in_field := service.play_cue(definition, Vector3(-150, 0, 30))
	check(in_town.echo_bus == &"Echo_Town" and in_field.echo_bus == &"Echo_Field",
		"SND-17b: oyente en el campo; disparo en el pueblo → %s, disparo en el campo → %s (manda el lugar del disparo, D416)"
			% [in_town.echo_bus, in_field.echo_bus])
	service.queue_free()
	await tree.process_frame


# --- S-1d -------------------------------------------------------------------------------------------

const FIXTURE_ROOT: String = "user://test_sound_library"


## Arma en `user://` una biblioteca como la que haría el usuario copiando archivos (sin importar):
## - explosions/grenade_test: 3 WAV en main/, tail/ vacía y marcada, origen [*] desconocido salvo uno
##   «propia»; une `frag_grenade` y `conflict_id`;
## - explosions/stereo_test: un WAV estéreo de 44,1 kHz, sin origen.cfg; también une `conflict_id`.
func _build_fixture() -> void:
	_remove_dir(ProjectSettings.globalize_path(FIXTURE_ROOT))
	var grenade := FIXTURE_ROOT.path_join("explosions/grenade_test")
	DirAccess.make_dir_recursive_absolute(grenade.path_join("main"))
	DirAccess.make_dir_recursive_absolute(grenade.path_join("tail"))
	for i in 3:
		TestTones.boom(i).save_to_wav(grenade.path_join("main/boom_%02d.wav" % (i + 1)))
	var origins := ConfigFile.new()
	origins.set_value("*", "origen", "Recorte de video sin autor")
	origins.set_value("*", "licencia", "desconocido")
	origins.set_value("main/boom_02.wav", "origen", "Grabación propia")
	origins.set_value("main/boom_02.wav", "licencia", "propia")
	origins.save(grenade.path_join("origen.cfg"))
	var definition := SoundEventDefinition.new()
	definition.event_id = "grenade_test"
	definition.category = SoundEventDefinition.Category.EXPLOSIONS
	definition.layers = SoundEventDefinition.LAYER_MAIN | SoundEventDefinition.LAYER_TAIL
	definition.explosive_ids = PackedStringArray(["frag_grenade", "conflict_id"])
	ResourceSaver.save(definition, grenade.path_join("grenade_test.tres"))
	var stereo := FIXTURE_ROOT.path_join("explosions/stereo_test")
	DirAccess.make_dir_recursive_absolute(stereo.path_join("main"))
	_stereo_wav().save_to_wav(stereo.path_join("main/stereo.wav"))
	var second := SoundEventDefinition.new()
	second.event_id = "stereo_test"
	second.category = SoundEventDefinition.Category.EXPLOSIONS
	second.explosive_ids = PackedStringArray(["conflict_id"])
	ResourceSaver.save(second, stereo.path_join("stereo_test.tres"))


func _stereo_wav() -> AudioStreamWAV:
	var frames := 4410
	var data := PackedByteArray()
	data.resize(frames * 4)
	for i in frames:
		var value := roundi(sin(TAU * 440.0 * i / 44100.0) * 12000.0)
		data.encode_s16(i * 4, value)
		data.encode_s16(i * 4 + 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 44100
	stream.stereo = true
	stream.data = data
	return stream


func _remove_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


func _has_text(list: PackedStringArray, needle: String) -> bool:
	for text in list:
		if text.contains(needle):
			return true
	return false


## SND-18 a SND-22 y el resultado de S-1d: la granada suena con las grabaciones de la carpeta.
func _check_library() -> void:
	_build_fixture()
	var library := SoundLibrary.new().load_all(FIXTURE_ROOT)
	var grenade: SoundEventDefinition = library.by_event.get("grenade_test")
	var validator := SoundValidator.new().validate(library)
	check(grenade != null and grenade.variants.size() == 3 and grenade.tail_variants.is_empty()
			and library.unimported.size() == 4 and _has_text(validator.warnings, "capa cola marcada sin archivos"),
		"SND-18: la biblioteca carga %d grabaciones de main/ (sin importar: %d); el validador avisa «capa cola marcada sin archivos»"
			% [grenade.variants.size() if grenade != null else -1, library.unimported.size()])
	check(_has_text(validator.warnings, "stereo.wav: es estéreo") and _has_text(validator.warnings, "stereo.wav: frecuencia 44100"),
		"SND-19: un WAV estéreo de 44,1 kHz: el validador avisa estéreo y frecuencia")
	var unknown := validator.replace_before_release
	check(unknown.size() == 2 and _has_text(unknown, "boom_01.wav") and _has_text(unknown, "boom_03.wav")
			and not _has_text(unknown, "boom_02.wav") and _has_text(validator.credits, "Grabación propia (licencia: propia)"),
		"SND-20: con [*] «desconocido» y un archivo «propia»: reemplazar antes de publicar %s; ese no" % [unknown])
	check(_has_text(validator.errors, "stereo.wav: sin origen") and not validator.is_ok(),
		"SND-21: un archivo sin ninguna entrada de origen da error «sin origen»")
	var conflict: SoundEventDefinition = library.by_explosive.get("conflict_id")
	check(conflict == grenade and _has_text(library.warnings, "Conflicto: la explosión «conflict_id»"),
		"SND-22: dos fichas con la misma explosión: aviso de conflicto y se usa la primera en orden alfabético (%s)"
			% (conflict.event_id if conflict != null else "ninguna"))
	# Resultado de S-1d: una granada del juego suena con esas grabaciones, sin tocar código.
	var service := SoundService.new()
	service.library_root = FIXTURE_ROOT
	tree.root.add_child(service)
	service.setup(null, 8, _no_tail_mix())
	service.manual_clock = true
	service.set_listener_point(Vector3.ZERO)
	var scheduled: Array[SoundCueReport] = []
	service.cue_scheduled.connect(func(report: SoundCueReport) -> void: scheduled.append(report))
	var explosion := ExplosionService.ExplosionReport.new()
	explosion.explosive_id = "frag_grenade"
	explosion.definition = GRENADE
	explosion.origin = Vector3(30, 0, 0)
	service._on_exploded(explosion)
	_drain(service, 1.0)
	# S-3: la ficha no tiene `debris/`: los escombros son los de prueba.
	check(scheduled.size() == 2 and scheduled[0].event_id == "grenade_test" and scheduled[0].outcome == SoundCueReport.Outcome.PLAYED
			and scheduled[0].variant >= 0 and scheduled[1].event_id == "test_debris",
		"SND-18b: una granada del juego suena con la ficha de la carpeta («%s», grabación %d)"
			% [scheduled[0].event_id if not scheduled.is_empty() else "", scheduled[0].variant + 1 if not scheduled.is_empty() else 0])
	service.queue_free()
	await tree.process_frame
	_remove_dir(ProjectSettings.globalize_path(FIXTURE_ROOT))


# --- S-2 --------------------------------------------------------------------------------------------

func _reports_by_event(reports: Array[SoundCueReport], event_id: String) -> Array[SoundCueReport]:
	var out: Array[SoundCueReport] = []
	for report in reports:
		if report.event_id == event_id:
			out.append(report)
	return out


## SND-30 a SND-32: crack antes que el estampido, cuándo no hay crack, mecánica solo cerca, impacto
## con la demora del vuelo de la bala.
func _check_shot_layers() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES)
	var scheduled: Array[SoundCueReport] = []
	service.cue_scheduled.connect(func(report: SoundCueReport) -> void: scheduled.append(report))
	# Tirador a 150 m, la bala pasa a 2 m del punto de escucha y para 50 m más allá.
	service.play_shot(Vector3(-150, 1.5, 2), Vector3(50, 1.5, 2))
	var bang := _reports_by_event(scheduled, ShotSounds.TEST_SHOT_ID)
	var crack := _reports_by_event(scheduled, ShotSounds.TEST_CRACK_ID)
	var impact := _reports_by_event(scheduled, "test_impact_dirt")
	var expected_crack := 150.0 / 900.0 + 2.0 / 343.0
	var expected_impact := 200.0 / 900.0 + 50.0 / 343.0
	check(bang.size() == 1 and crack.size() == 1 and absf(crack[0].delay - expected_crack) < 0.002
			and crack[0].delay < bang[0].delay and impact.size() == 1 and absf(impact[0].delay - expected_impact) < 0.002,
		"SND-30: tirador a 150 m, bala a 2 m: crack a los %.3f s, estampido a los %.3f s (el crack llega antes); impacto a los %.3f s (vuelo + distancia)"
			% [crack[0].delay if crack.size() == 1 else -1.0, bang[0].delay if bang.size() == 1 else -1.0,
				impact[0].delay if impact.size() == 1 else -1.0])
	# Sin crack: oyente detrás del tirador, bala que para antes, o que pasa a 40 m.
	var before := service.shots.cracks
	service.play_shot(Vector3(20, 1.5, 0), Vector3(200, 1.5, 0))
	service.play_shot(Vector3(-100, 1.5, 3), Vector3(-30, 1.5, 3))
	service.play_shot(Vector3(-100, 1.5, 40), Vector3(100, 1.5, 40))
	check(service.shots.cracks == before,
		"SND-31: sin crack con el oyente detrás del tirador, con la bala que para antes de pasar o que pasa a 40 m")
	_drain(service, 2.0)
	service.voices.stop_all()
	scheduled.clear()
	# Mecánica: a 10 m sí, a 60 m no.
	var played: Array[SoundCueReport] = []
	service.cue_played.connect(func(report: SoundCueReport) -> void: played.append(report))
	service.play_shot(Vector3(10, 1.5, 0), Vector3(10, 1.5, 60))
	service.play_shot(Vector3(-60, 1.5, -5), Vector3(-60, 1.5, -65))
	_drain(service, 1.0)
	var near := _reports_by_event(played, ShotSounds.TEST_SHOT_ID).filter(func(r: SoundCueReport) -> bool: return r.ground_distance < 20.0)
	var far := _reports_by_event(played, ShotSounds.TEST_SHOT_ID).filter(func(r: SoundCueReport) -> bool: return r.ground_distance > 50.0)
	check(near.size() == 1 and near[0].layers.has("mech") and far.size() == 1 and not far[0].layers.has("mech"),
		"SND-32: la mecánica del arma suena a 10 m (capas %s) y no a 60 m (capas %s)"
			% [near[0].layers if near.size() == 1 else [], far[0].layers if far.size() == 1 else []])
	service.queue_free()
	await tree.process_frame


## SND-33: el material del impacto. Nodos sueltos para las reglas y el campo de pruebas para un
## soldado y el terreno de verdad.
func _check_impact_materials() -> void:
	var building := Building.new()
	var wall := StaticBody3D.new()
	building.add_child(wall)
	var plate := StaticBody3D.new()
	plate.set_meta(ImpactSurface.META, "metal")
	var plain := StaticBody3D.new()
	check(ImpactSurface.material_of(wall) == "brick" and ImpactSurface.material_of(plate) == "metal"
			and ImpactSurface.material_of(plain) == "dirt",
		"SND-33a: dentro de un edificio «brick», con el metadato sound_material «metal», lo demás «dirt»")
	building.free()
	plate.free()
	plain.free()


## SND-34 y SND-35: tiroteo de fondo. 300 disparos por segundo a más de 400 m no ocupan voces ni la
## cola, usan como mucho 8 reproductores, y su volumen sigue la cantidad y llega con la demora.
func _check_background() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	var peak_beds := 0
	for frame in 180:
		for i in 5:
			var angle := rng.randf() * TAU
			var origin := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(400.0, 1500.0)
			service.play_shot(origin + Vector3(0, 1.5, 0), origin * 1.05 + Vector3(0, 1.5, 0))
		service.advance(FRAME)
		peak_beds = maxi(peak_beds, service.background.active_count())
	check(service.shots.background_shots == 900 and service.shots.near_shots == 0 and peak_beds > 0 and peak_beds <= 8
			and service.voices.active_count() == 0 and service.pending_count() == 0,
		"SND-34: 900 disparos lejanos (300 por segundo): todos al tiroteo de fondo, %d reproductores a la vez (≤ 8), 0 voces y 0 en la cola"
			% peak_beds)
	service.clear()
	# Un solo sector: 30 y 300 disparos por segundo a 686 m (llegan a los 2,0 s).
	var levels := PackedFloat32Array()
	for rate in [30, 300]:
		service.background.clear()
		var start := service.clock
		var silent_before := true
		var carry := 0.0
		for frame in 180:
			var t := service.clock - start
			carry += rate * FRAME
			while carry >= 1.0:
				carry -= 1.0
				service.play_shot(Vector3(686, 1.5, 0), Vector3(720, 1.5, 0))
			service.advance(FRAME)
			if t < 1.9:
				silent_before = silent_before and service.background.active_count() == 0
		levels.append(service.background.sector_volume_db(_sector_of(Vector3(686, 0, 0))))
		check(silent_before, "SND-35: el tiroteo de fondo a 686 m no suena antes de los 2,0 s (%d disparos por segundo)" % rate)
	check(levels[1] - levels[0] > 7.0 and levels[1] - levels[0] < 13.0,
		"SND-34b: el volumen del fondo sigue la cantidad: 30 por segundo %.1f dB, 300 por segundo %.1f dB (+%.1f dB)"
			% [levels[0], levels[1], levels[1] - levels[0]])
	service.queue_free()
	await tree.process_frame


func _sector_of(origin: Vector3) -> int:
	var angle := atan2(origin.z, origin.x)
	return posmod(floori((angle + PI) / TAU * BackgroundFirefight.SECTORS), BackgroundFirefight.SECTORS)


## SND-33b y SND-06b, en el campo de pruebas: impacto en un soldado y en el terreno; y la simulación
## igual con el sonido de los disparos conectado y sin él.
func _check_lab_shots() -> void:
	var h := LabHarness.new(tree, LAB_FIELD_SCENE)
	var lab := await h.open()
	var space := lab.get_world_3d().direct_space_state
	var target: Soldier = lab.units[0]
	# Como FireControl: la bala para en la superficie que toca (primer choque del rayo).
	var chest := target.global_position + Vector3(0, 1.2, 0)
	var shooter := chest + Vector3(3, 0, 0)
	var body_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(shooter, chest - Vector3(1, 0, 0)))
	var on_body := ImpactSurface.classify(space, shooter, body_hit["position"]) if not body_hit.is_empty() else "nada"
	var sky := target.global_position + Vector3(6, 30, 6)
	var ground_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sky, sky - Vector3(0, 60, 0)))
	var on_ground := ImpactSurface.classify(space, sky, ground_hit["position"]) if not ground_hit.is_empty() else "nada"
	check(on_body == "body" and on_ground == "dirt",
		"SND-33b: en el campo de pruebas, una bala en el pecho de un soldado suena a «%s» y en el suelo a «%s»" % [on_body, on_ground])
	await h.close_lab()
	await h.dispose()
	var with_sound := await _firefight_snapshot(true)
	var without_sound := await _firefight_snapshot(false)
	check(with_sound["shots"] > 0 and without_sound["heard"] == 0 and with_sound["heard"] > 0,
		"SND-06c: en 10 s de combate hubo %d disparos; con sonido se oyeron %d, sin sonido %d" % [with_sound["shots"], with_sound["heard"], without_sound["heard"]])
	check(with_sound["state"] == without_sound["state"],
		"SND-06b: la simulación de 10 s de combate da lo mismo con el sonido de los disparos y sin él")


func _firefight_snapshot(sound_on: bool) -> Dictionary:
	var h := LabHarness.new(tree, LAB_FIELD_SCENE)
	var lab := await h.open()
	lab.reseed(SEED)
	if not sound_on:
		lab.player_sound.disconnect_sources()
	var shots := [0]
	for unit in lab.units:
		unit.shot_fired.connect(func(_a: Vector3, _b: Vector3) -> void: shots[0] += 1)
	await h.wait_physics(600)
	var state: Array[String] = []
	for unit in lab.units:
		var p := unit.global_position
		state.append("%s:%.3f:%.3f:%.3f:%.3f" % [unit.entity_id, p.x, p.y, p.z, unit.health.current])
	var heard := lab.player_sound.shots.shots
	await h.close_lab()
	await h.dispose()
	return {"state": "|".join(state), "shots": shots[0], "heard": heard}


# --- S-3 --------------------------------------------------------------------------------------------

const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const GRAD_122: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_grad_122.tres")


func _explosion_report(definition: ExplosiveDefinition, origin: Vector3) -> ExplosionService.ExplosionReport:
	var report := ExplosionService.ExplosionReport.new()
	report.explosive_id = definition.explosive_id
	report.definition = definition
	report.origin = origin
	return report


## SND-40 a SND-42: disparo lejano, silbido y escombros, con el servicio solo.
func _check_shell_layers() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES)
	var scheduled: Array[SoundCueReport] = []
	service.cue_scheduled.connect(func(report: SoundCueReport) -> void: scheduled.append(report))
	# Mortero desde 1800 m que cae a 20 m del punto de escucha dentro de 14 s.
	service.play_incoming(MORTAR_82, Vector3(0, 0, -1800), Vector3(20, 0, 0), 14.0)
	var launch := _reports_by_event(scheduled, "test_launch_%d" % ExplosiveDefinition.LaunchKind.MORTAR)
	var whistle := _reports_by_event(scheduled, "test_whistle")
	var expected_whistle := 14.0 - TestTones.WHISTLE_SECONDS + 20.0 / 343.0
	check(launch.size() == 1 and absf(launch[0].delay - 1800.0 / 343.0) < 0.002 and launch[0].band == 4
			and launch[0].outcome != SoundCueReport.Outcome.OUT_OF_RANGE
			and whistle.size() == 1 and absf(whistle[0].delay - expected_whistle) < 0.002,
		"SND-40: mortero a 1800 m: el disparo lejano llega a los %.2f s (banda de lejanía %d, grave); el silbido empieza a los %.2f s y termina con la explosión (14,06 s)"
			% [launch[0].delay if launch.size() == 1 else -1.0, launch[0].band if launch.size() == 1 else -1,
				whistle[0].delay if whistle.size() == 1 else -1.0])
	# Disparo lejano en todo el mapa: a 6 km sigue en alcance.
	scheduled.clear()
	service.play_incoming(GRAD_122, Vector3(0, 0, 6000), Vector3(0, 0, -600), 25.0)
	var far_launch := _reports_by_event(scheduled, "test_launch_%d" % ExplosiveDefinition.LaunchKind.ROCKET)
	var far_whistle := scheduled.filter(func(r: SoundCueReport) -> bool: return r.event_id.begins_with("test_whistle") or r.event_id.begins_with("test_rocket"))
	scheduled.clear()
	service.play_incoming(GRAD_122, Vector3(0, 0, 6000), Vector3(10, 0, 0), 25.0)
	var rocket := _reports_by_event(scheduled, "test_rocket_incoming")
	scheduled.clear()
	var skipped_before := service.shells.whistles_skipped
	service.play_incoming(MORTAR_82, Vector3(0, 0, -1800), Vector3(10, 0, 0), 0.5)
	check(far_launch.size() == 1 and far_launch[0].outcome != SoundCueReport.Outcome.OUT_OF_RANGE and far_whistle.is_empty()
			and rocket.size() == 1 and service.shells.whistles_skipped == skipped_before + 1,
		"SND-41: Grad a 6 km: su disparo se oye (llega a los %.1f s); no hay silbido si cae a 600 m; el cohete que cae cerca sopla en vez de silbar; sin silbido si falta muy poco para caer"
			% [far_launch[0].delay if far_launch.size() == 1 else -1.0])
	# Escombros: a 50 m sí (0,25 s después del golpe), a 400 m no.
	var explosions := ExplosionService.new()
	tree.root.add_child(explosions)
	service.connect_explosions(explosions)
	scheduled.clear()
	explosions.exploded.emit(_explosion_report(GRENADE, Vector3(50, 0, 0)))
	explosions.exploded.emit(_explosion_report(MORTAR_82, Vector3(400, 0, 0)))
	var debris := _reports_by_event(scheduled, "test_debris")
	check(debris.size() == 1 and absf(debris[0].delay - (50.0 / 343.0 + ShellSounds.DEBRIS_DELAY_S)) < 0.002,
		"SND-42: escombros de la granada a 50 m: llegan a los %.3f s (0,25 s después del golpe); a 400 m no hay"
			% [debris[0].delay if debris.size() == 1 else -1.0])
	service.disconnect_sources()
	explosions.queue_free()
	service.queue_free()
	await tree.process_frame


## SND-43: en el campo de pruebas, el mortero con tiempo de vuelo: el silbido termina cuando llega la
## explosión (reloj del sonido contra el de la simulación), y la simulación da lo mismo con sonido y sin él.
func _check_lab_shells() -> void:
	var with_sound := await _shell_snapshot(true)
	var without_sound := await _shell_snapshot(false)
	var gap: float = with_sound["gap"]
	check(with_sound["whistles"] == 1 and absf(gap) < 0.05,
		"SND-43a: en el laboratorio el silbido termina %.3f s %s la explosión (margen 0,05 s)"
			% [absf(gap), "antes de" if gap <= 0.0 else "después de"])
	check(with_sound["exploded"] == 1 and without_sound["exploded"] == 1 and without_sound["launches"] == 0
			and with_sound["state"] == without_sound["state"],
		"SND-43b: un mortero de 82 mm junto a los soldados: la simulación da lo mismo con el sonido del fuego indirecto y sin él")


func _shell_snapshot(sound_on: bool) -> Dictionary:
	var h := LabHarness.new(tree, LAB_FIELD_SCENE)
	var lab := await h.open()
	lab.reseed(SEED)
	if not sound_on:
		lab.player_sound.disconnect_sources()
	var target := lab.units[0].global_position + Vector3(5, 0, 5)
	var space := lab.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(target + Vector3.UP * 30.0, target + Vector3.DOWN * 30.0, 1))
	if not hit.is_empty():
		target = hit["position"]
	lab.tactical_camera.center_on(target)
	var whistle_end := [INF]
	var boom_arrival := [INF]
	lab.player_sound.cue_scheduled.connect(func(report: SoundCueReport) -> void:
		if report.event_id == "test_whistle":
			whistle_end[0] = report.scheduled_at + report.delay + TestTones.WHISTLE_SECONDS
		elif report.event_id == SoundService.TEST_EXPLOSION_ID:
			boom_arrival[0] = report.scheduled_at + report.delay)
	var exploded := [0]
	lab.explosions.exploded.connect(func(_r: ExplosionService.ExplosionReport) -> void: exploded[0] += 1)
	await h.wait_physics(3)
	lab.indirect_fire.fire(MORTAR_82, target, Vector3.FORWARD)
	await h.wait_physics(roundi(MORTAR_82.flight_time_s * 60.0) + 120)
	var state: Array[String] = []
	for unit in lab.units:
		var p := unit.global_position
		state.append("%s:%.3f:%.3f:%.3f:%.3f" % [unit.entity_id, p.x, p.y, p.z, unit.health.current])
	var result := {"state": "|".join(state), "exploded": exploded[0], "whistles": lab.player_sound.shells.whistles,
		"launches": lab.player_sound.shells.launches, "gap": whistle_end[0] - boom_arrival[0]}
	await h.close_lab()
	await h.dispose()
	return result


# --- S-4 (JUG-197): fuentes dentro de edificios -------------------------------------------------------

## Un sonido de prueba en `at` escuchado desde `listener`; devuelve su informe.
func _indoor_cue(service: SoundService, definition: SoundEventDefinition, at: Vector3, listener: Vector3) -> SoundCueReport:
	service.set_listener_point(listener)
	return service.play_cue(definition, at)


## SND-50 a SND-55, con la casa de prueba (SoundTestHouse) y el servicio solo.
func _check_indoor() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES)
	var world := Node3D.new()
	tree.root.add_child(world)
	var house := SoundTestHouse.build(world, HOUSE_CENTER, false, "BLD-SND-A")
	var windowed := SoundTestHouse.build(world, HOUSE_CENTER + Vector3(0, 0, 200), true, "BLD-SND-B")
	service.buildings = [house, windowed] as Array[Building]
	await tree.physics_frame
	await tree.physics_frame
	var definition := _definition()
	definition.cooldown_s = 0.0
	var inside := HOUSE_CENTER + Vector3(0, 1.5, 0)
	var north := HOUSE_CENTER + Vector3(0, 0, 40)
	# La misma distancia en el suelo, afuera: 40 m al sur de un punto libre.
	var open_air := _indoor_cue(service, definition, HOUSE_CENTER + Vector3(0, 1.5, -100), HOUSE_CENTER + Vector3(0, 0, -140))
	var closed := _indoor_cue(service, definition, inside, north)
	check(not open_air.inside and closed.inside and closed.walls == 1 and closed.muffled
			and closed.bus == SoundMixer.muffled_bus(SoundEventDefinition.Category.WEAPONS)
			and absf(closed.gain_db - (open_air.gain_db - 6.02)) < 0.1 and is_equal_approx(closed.delay, open_air.delay)
			and closed.tail_share == 0.0,
		"SND-50: disparo dentro de una casa cerrada, oído a 40 m: %s; bus %s; %.1f dB contra %.1f dB afuera (una pared = el doble de distancia, −6 dB, D269); misma demora (%.3f s)"
			% [closed.occlusion_text(), closed.bus, closed.gain_db, open_air.gain_db, closed.delay])
	var space := service.voices.get_world_3d().direct_space_state
	var query := WallCount.make_query()
	var shared := WallCount.between(space, query, inside + Vector3.UP * SoundOcclusion.SOURCE_LIFT_M,
		north + Vector3.UP * SoundOcclusion.EAR_HEIGHT_M, HearingService.MAX_WALLS + 1)
	check(shared == 1 and closed.walls == shared,
		"SND-50b: la cuenta de paredes da lo mismo que la del oído de los soldados (WallCount: %d pared; JUG-198: el sonido cuenta paredes cruzadas)" % shared)
	# Puerta: cerrada tapa; tumbada y en línea con el oyente, el sonido sale por ella.
	var diagonal := HOUSE_CENTER + Vector3(25, 0, -40)
	var door_closed := _indoor_cue(service, definition, inside, diagonal)
	SoundTestHouse.open_door(house)
	await tree.physics_frame
	var door_open := _indoor_cue(service, definition, inside, diagonal)
	var door_behind := _indoor_cue(service, definition, inside, north)
	check(door_closed.muffled and door_closed.opening == SoundOcclusion.Opening.NONE
			and door_open.inside and door_open.opening == SoundOcclusion.Opening.DOOR and not door_open.muffled
			and door_open.effective_walls == 0 and door_open.band == SoundPropagation.band_for(door_open.tone_distance, service.settings.band_edges_m) + 1
			and door_open.gain_db > door_closed.gain_db + 5.0 and door_behind.muffled,
		"SND-51: puerta cerrada: %s; tumbada y en línea con el oyente: %s (%.1f dB contra %.1f dB; banda %d, una más que al aire libre); con el oyente detrás de la casa sigue apagado"
			% [door_closed.occlusion_text(), door_open.occlusion_text(), door_open.gain_db, door_closed.gain_db, door_open.band])
	# Brecha en la pared norte y ventana al este.
	var north_east := HOUSE_CENTER + Vector3(20, 0, 40)
	var before_breach := _indoor_cue(service, definition, inside, north_east)
	SoundTestHouse.break_wall(house)
	await tree.physics_frame
	var breach := _indoor_cue(service, definition, inside, north_east)
	var east := HOUSE_CENTER + Vector3(0, 0, 200) + Vector3(40, 0, 10)
	var window := _indoor_cue(service, definition, HOUSE_CENTER + Vector3(0, 1.5, 200), east)
	check(before_breach.muffled and breach.opening == SoundOcclusion.Opening.BREACH and not breach.muffled
			and window.opening == SoundOcclusion.Opening.WINDOW and not window.muffled,
		"SND-52: pared norte rota: %s (antes: %s); ventana al este: %s"
			% [breach.occlusion_text(), before_breach.occlusion_text(), window.occlusion_text()])
	# Caché: el mismo lugar y la misma celda del oyente no vuelven a tirar rayos durante 0,25 s.
	var occlusion := service.occlusion
	var cache_house := SoundTestHouse.build(world, HOUSE_CENTER + Vector3(0, 0, -200), false, "BLD-SND-C")
	service.buildings.append(cache_house)
	await tree.physics_frame
	await tree.physics_frame
	var source := HOUSE_CENTER + Vector3(0, 1.5, -200)
	var far_listener := source + Vector3(0, -1.5, 60)
	_indoor_cue(service, definition, source, far_listener)
	var rays := occlusion.rays
	var hits := occlusion.cache_hits
	for i in 10:
		_indoor_cue(service, definition, source + Vector3(0.1 * i, 0, 0), far_listener + Vector3(0.2 * i, 0, 0))
	var cached_ok := occlusion.rays == rays and occlusion.cache_hits == hits + 10
	SoundTestHouse.open_door(cache_house)
	_indoor_cue(service, definition, source, far_listener)
	var after_revision := occlusion.rays > rays
	rays = occlusion.rays
	service.advance(0.3)
	_indoor_cue(service, definition, source, far_listener)
	var after_expiry := occlusion.rays > rays
	rays = occlusion.rays
	var evaluations := occlusion.evaluations
	for i in 100:
		_indoor_cue(service, definition, Vector3(50 + i, 1.5, 30), Vector3.ZERO)
	check(cached_ok and after_revision and after_expiry and occlusion.rays == rays and occlusion.evaluations == evaluations,
		"SND-53: caché de 0,25 s: 10 sonidos del mismo lugar, 0 rayos nuevos (%s); se recalcula al cambiar la casa (%s) y al vencer (%s); 100 sonidos afuera: 0 rayos"
			% [cached_ok, after_revision, after_expiry])
	# Explosión dentro: la explosión y sus escombros salen apagados.
	service.voices.stop_all()
	var scheduled: Array[SoundCueReport] = []
	var on_cue := func(report: SoundCueReport) -> void: scheduled.append(report)
	service.cue_scheduled.connect(on_cue)
	service.set_listener_point(HOUSE_CENTER + Vector3(0, 0, 240))
	service._on_exploded(_explosion_report(GRENADE, HOUSE_CENTER + Vector3(-2, 0, 200)))
	service.cue_scheduled.disconnect(on_cue)
	var all_muffled := scheduled.size() >= 2
	var buses := PackedStringArray()
	for report in scheduled:
		buses.append("%s → %s" % [report.event_id, report.bus])
		all_muffled = all_muffled and report.muffled and String(report.bus).ends_with(SoundMixer.MUFFLED_SUFFIX)
	check(all_muffled,
		"SND-54: una granada dentro de la casa, oída desde 40 m detrás: explosión y escombros apagados (%s)" % ", ".join(buses))
	# Con el punto de escucha sobre la misma casa (la cámara mira adentro) suena claro; y el sonido no
	# cambia los edificios.
	var revisions := [house.revision, windowed.revision, cache_house.revision]
	var over := _indoor_cue(service, definition, HOUSE_CENTER + Vector3(0, 1.5, 200), HOUSE_CENTER + Vector3(1, 0, 201))
	var listener_over := occlusion.last_listener_over
	for i in 50:
		_indoor_cue(service, definition, inside + Vector3(0.1 * i, 0, 0), north_east + Vector3(i, 0, 0))
	check(over.inside and not over.muffled and listener_over
			and revisions == [house.revision, windowed.revision, cache_house.revision]
			and house.door_state(SoundTestHouse.DOOR_PORTAL) == Building.DoorState.BROKEN,
		"SND-55: con el punto de escucha sobre la misma casa suena claro; 50 sonidos dentro no cambian la revisión ni las puertas de los edificios")
	service.clear()
	service.queue_free()
	world.queue_free()
	await tree.process_frame


## SND-56: en el laboratorio de la casa (Building real, lista del despachador): un disparo en la
## habitación oeste suena apagado desde el norte (pared entera) y sale claro por el hueco de la entrada
## hacia el sureste.
func _check_lab_indoor() -> void:
	var h := LabHarness.new(tree, LAB_HOUSE_SCENE)
	var lab := await h.open() as LabHouse
	var sound := lab.player_sound
	var building := lab.building
	var scheduled: Array[SoundCueReport] = []
	sound.cue_scheduled.connect(func(report: SoundCueReport) -> void:
		if report.event_id == ShotSounds.TEST_SHOT_ID:
			scheduled.append(report))
	await h.wait_physics(3)
	var revision := building.revision
	var muzzle := building.to_global(Vector3(-2.5, 1.5, 0.5))
	var results: Array[SoundCueReport] = []
	for listener: Vector3 in [Vector3(-2.5, 0, 18), Vector3(10, 0, -18)]:
		lab.tactical_camera.center_on(building.to_global(listener))
		scheduled.clear()
		sound.play_shot(muzzle, muzzle + Vector3(0, 0, 1.2))
		# Pasado el enfriamiento del disparo (0,05 s en el mismo lugar).
		for i in 10:
			await tree.process_frame
		results.append(scheduled[0] if not scheduled.is_empty() else SoundCueReport.new())
	check(sound.buildings.has(building) and results[0].inside and results[0].muffled
			and results[1].inside and not results[1].muffled
			and results[1].opening == SoundOcclusion.Opening.HOLE and building.revision == revision,
		"SND-56: laboratorio de la casa: desde el norte (%s) %s; desde el sureste (%s) %s; la casa no cambia"
			% [results[0].listener_point, results[0].occlusion_text(), results[1].listener_point, results[1].occlusion_text()])
	await h.close_lab()
	await h.dispose()


# --- S-4b (JUG-198): casas en el medio ------------------------------------------------------------------

## Columna de la calle de prueba `index` (cada columna, sus casas en fila a lo largo de z; 60 m entre
## columnas para que las líneas de una no toquen las casas de otra).
func _street(index: int, z: float = 0.0) -> Vector3:
	return STREET + Vector3(60.0 * index, 0.0, z)


## Un sonido en `at` oído desde `listener` con la cámara a `camera_height` m.
func _street_cue(service: SoundService, definition: SoundEventDefinition, at: Vector3, listener: Vector3,
		camera_height: float = 0.0) -> SoundCueReport:
	service.set_listener_point(listener, camera_height)
	return service.play_cue(definition, at)


## Casa de un solo cuerpo con dos paredes (como la del laboratorio de sonido): un Building con una
## habitación y un StaticBody3D con dos formas.
func _single_body_house(parent: Node3D, center: Vector3) -> Building:
	var building := Building.new()
	building.name = "SingleBodyHouse"
	building.building_id = "BLD-SND-ONEBODY"
	parent.add_child(building)
	building.global_position = center
	var body := StaticBody3D.new()
	building.add_child(body)
	for z: float in [-3.0, 3.0]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(8.0, 2.8, 0.3)
		shape.shape = box
		shape.position = Vector3(0.0, 1.4, z)
		body.add_child(shape)
	building.add_room("room", "habitación", AABB(Vector3(-4, 0, -3), Vector3(8, 2.8, 6)))
	building.rebuild_graph()
	return building


## SND-57 a SND-63: disparos en la calle detrás de una o varias casas, por encima de los techos, de
## lejos, desde adentro con otra casa en el medio, la casa de un solo cuerpo, la caché y el costo.
func _check_between() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	var world := Node3D.new()
	tree.root.add_child(world)
	var one := SoundTestHouse.build(world, _street(0), false, "BLD-SND-S1")
	var row: Array[Building] = []
	for i in 3:
		row.append(SoundTestHouse.build(world, _street(1, 14.0 * i), false, "BLD-SND-R%d" % i))
	var near_house := SoundTestHouse.build(world, _street(2), false, "BLD-SND-FAR")
	var own := SoundTestHouse.build(world, _street(3), false, "BLD-SND-OWN")
	var behind_own := SoundTestHouse.build(world, _street(3, 15.0), false, "BLD-SND-OWN2")
	var one_body := _single_body_house(world, _street(5))
	var list: Array[Building] = [one, near_house, own, behind_own, one_body]
	list.append_array(row)
	service.buildings = list
	await tree.physics_frame
	await tree.physics_frame
	var definition := _definition()
	definition.cooldown_s = 0.0
	var side := Vector3(2.0, 1.5, 0.0)
	var occlusion := service.occlusion
	# S-4b mide la regla de las paredes sola: sin rodeos (S-4c, JUG-200, se prueba en SND-65 en adelante).
	occlusion.detours_enabled = false

	# SND-57: en la calle detrás de una casa (2 paredes: el doble de distancia dos veces, −12 dB).
	var open_air := _street_cue(service, definition, _street(4, -12.0) + side, _street(4, 30.0))
	var behind_one := _street_cue(service, definition, _street(0, -12.0) + side, _street(0, 30.0))
	check(not open_air.muffled and not behind_one.inside and behind_one.blocked_walls == 2 and behind_one.blocked_buildings == 1
			and behind_one.muffled and behind_one.bus == SoundMixer.muffled_bus(SoundEventDefinition.Category.WEAPONS)
			and absf(behind_one.gain_db - (open_air.gain_db - 12.04)) < 0.1 and is_equal_approx(behind_one.delay, open_air.delay)
			and behind_one.tail_share > 0.0 and behind_one.far_weight == 0.0,
		"SND-57: disparo en la calle detrás de 1 casa, a 42 m: %s; bus %s; %.1f dB contra %.1f dB sin casas (−12 dB); misma demora (%.3f s); conserva el eco de la calle (%.2f)"
			% [behind_one.occlusion_text(), behind_one.bus, behind_one.gain_db, open_air.gain_db, behind_one.delay, behind_one.tail_share])

	# SND-58: detrás de 3 casas: tope de 3 paredes (−18 dB), sigue sonando.
	var open_row := _street_cue(service, definition, _street(4, -12.0) + side, _street(4, 50.0))
	var behind_row := _street_cue(service, definition, _street(1, -12.0) + side, _street(1, 50.0))
	check(behind_row.blocked_walls == SoundOcclusion.MAX_WALLS and behind_row.blocked_buildings == 3 and behind_row.occlusion_walls == float(SoundOcclusion.MAX_WALLS)
			and absf(behind_row.gain_db - (open_row.gain_db - 18.06)) < 0.1 and behind_row.muffled
			and behind_row.outcome == SoundCueReport.Outcome.PENDING,
		"SND-58: detrás de 3 casas en fila: %s; %.1f dB contra %.1f dB sin casas (tope de %d paredes, −18 dB); sigue en camino"
			% [behind_row.occlusion_text(), behind_row.gain_db, open_row.gain_db, SoundOcclusion.MAX_WALLS])

	# SND-59: con la cámara alta la línea pasa por encima del techo; con la cámara baja o la normal
	# (25 m de alto), no. Si la línea va muy por encima del edificio ni se tiran rayos.
	var low := _street_cue(service, definition, _street(0, -12.0) + side, _street(0, 15.0), 0.0)
	var normal := _street_cue(service, definition, _street(0, -12.0) + side, _street(0, 15.0), 25.0)
	var high := _street_cue(service, definition, _street(0, -12.0) + side, _street(0, 15.0), 60.0)
	var rays := occlusion.rays
	occlusion.evaluate_between(service.buildings, _street(0, -12.0) + side, _street(0, 15.0), 20.0, null,
		service.clock, service.voices, SoundOcclusion.MAX_WALLS)
	var skipped := occlusion.last_over_roofs == 1 and occlusion.rays == rays
	check(low.blocked_walls == 2 and low.muffled and normal.blocked_walls >= 1 and normal.muffled
			and high.blocked_walls == 0 and high.over_roofs == 1 and not high.muffled
			and high.occlusion_text().contains("encima de los techos") and skipped,
		"SND-59: la misma casa a 27 m: cámara baja %s; cámara normal a 25 m (oído a %.1f m) %s; cámara a 60 m (oído a %.1f m) %s; oído a 20 m: por encima sin rayos (%s)"
			% [low.occlusion_text(), SoundOcclusion.between_ear_height(25.0), normal.occlusion_text(),
				SoundOcclusion.between_ear_height(60.0), high.occlusion_text(), skipped])

	# SND-60: de lejos cuenta menos (200 m: la mitad, −6 dB por 2 paredes) y desde 300 m nada (sin buscar).
	var open_far := _street_cue(service, definition, _street(4, -188.0) + side, _street(4, 12.0))
	var far := _street_cue(service, definition, _street(2, -188.0) + side, _street(2, 12.0))
	var evaluations := occlusion.between_evaluations
	var very_far := _street_cue(service, definition, _street(2, -308.0) + side, _street(2, 12.0))
	check(far.blocked_walls == 2 and absf(far.blocked_share - 0.5) < 0.001 and far.muffled
			and absf(far.gain_db - (open_far.gain_db - 6.02)) < 0.1
			and very_far.blocked_walls == 0 and not very_far.muffled and occlusion.between_evaluations == evaluations,
		"SND-60: casa junto al oyente y disparo a 200 m: %s (%.1f dB contra %.1f dB); a 320 m: sin casas, sin buscar"
			% [far.occlusion_text(), far.gain_db, open_far.gain_db])

	# SND-61: dentro de una casa y otra casa en el medio: suman (1 + 2 = 3 paredes, −18 dB).
	var open_own := _street_cue(service, definition, _street(4, 0.0) + side, _street(4, 40.0))
	var summed := _street_cue(service, definition, _street(3, 0.0) + side, _street(3, 40.0))
	check(summed.inside and summed.walls == 1 and summed.effective_walls == 1 and summed.blocked_walls == 2
			and summed.occlusion_walls == 3.0 and summed.tail_share == 0.0
			and absf(summed.gain_db - (open_own.gain_db - 18.06)) < 0.1 and summed.occlusion_text().contains("1 casa más"),
		"SND-61: disparo dentro de una casa con otra casa en el medio: %s; %.1f dB contra %.1f dB afuera sin casas"
			% [summed.occlusion_text(), summed.gain_db, open_own.gain_db])

	# SND-62: casa de un solo cuerpo (como la del laboratorio de sonido): el oído de los soldados cuenta 1
	# (un cuerpo), el sonido del jugador cuenta las 2 paredes que cruza.
	var space := service.voices.get_world_3d().direct_space_state
	var a := _street(5, -12.0) + side + Vector3.UP * SoundOcclusion.SOURCE_LIFT_M
	var b := _street(5, 30.0) + Vector3(2.0, SoundOcclusion.EAR_HEIGHT_M, 0.0)
	var by_body := WallCount.between(space, WallCount.make_query(), a, b, HearingService.MAX_WALLS + 1)
	var by_crossing := WallCount.crossings(space, WallCount.make_crossing_query(), a, b, HearingService.MAX_WALLS + 1)
	var shift := _street(0) - _street(5)
	var same_on_test_house := WallCount.crossings(space, WallCount.make_crossing_query(), a + shift, b + shift, 4) \
		== WallCount.between(space, WallCount.make_query(), a + shift, b + shift, 4)
	var lab_like := _street_cue(service, definition, _street(5, -12.0) + side, _street(5, 30.0))
	check(by_body == 1 and by_crossing == 2 and same_on_test_house and lab_like.blocked_walls == 2,
		"SND-62: casa de un solo cuerpo: por cuerpo %d, por paredes cruzadas %d (el sonido: %s); con un cuerpo por pared dan lo mismo (%s)"
			% [by_body, by_crossing, lab_like.occlusion_text(), same_on_test_house])

	# SND-63: caché y costo: 20 disparos del mismo lugar no tiran rayos; las líneas que pasan al lado de
	# las casas no tiran rayos (se descartan por la planta); el sonido no cambia las casas.
	service.advance(0.3)
	_street_cue(service, definition, _street(0, -12.0) + side, _street(0, 30.0))
	rays = occlusion.rays
	var hits := occlusion.between_hits
	for i in 20:
		_street_cue(service, definition, _street(0, -12.0) + side + Vector3(0.04 * i, 0, 0.04 * i), _street(0, 30.0))
	var cached_ok := occlusion.rays == rays and occlusion.between_hits == hits + 20
	var candidates := occlusion.between_candidates
	for i in 50:
		_street_cue(service, definition, _street(0, -12.0 - i) + Vector3(12.0, 1.5, 0.0), _street(0, 30.0) + Vector3(12.0, 0, 0))
	var beside_ok := occlusion.rays == rays and occlusion.between_candidates > candidates
	var revisions: Array[int] = []
	for building in list:
		revisions.append(building.revision)
	for i in 30:
		_street_cue(service, definition, _street(1, -12.0 - 0.5 * i) + side, _street(1, 50.0))
	var unchanged := true
	for i in list.size():
		unchanged = unchanged and list[i].revision == revisions[i]
	unchanged = unchanged and row[0].door_state(SoundTestHouse.DOOR_PORTAL) == Building.DoorState.CLOSED
	check(cached_ok and beside_ok and unchanged,
		"SND-63: caché de casas en el medio: 20 disparos del mismo lugar, 0 rayos (%s); 50 líneas al lado de una casa: 0 rayos (%s); las casas no cambian (%s)"
			% [cached_ok, beside_ok, unchanged])
	service.clear()
	service.queue_free()
	world.queue_free()
	await tree.process_frame


## SND-64: la casa del laboratorio de sonido (un solo cuerpo) da paredes reales: un disparo 15 m detrás
## de ella, oído 25 m delante con la cámara del laboratorio, cruza 2 paredes y suena apagado; al costado,
## claro. Solo instancia la escena (no la cambia).
func _check_lab_sound_house() -> void:
	var lab := (load("res://content/maps/labs/lab_sound.tscn") as PackedScene).instantiate()
	tree.root.add_child(lab)
	for i in 3:
		await tree.physics_frame
	var building: Building = lab.get("building")
	var sound: SoundService = lab.get("sound")
	var camera: TacticalCamera = lab.get("camera")
	if building == null or sound == null or camera == null:
		check(false, "SND-64: la escena del laboratorio de sonido no tiene building, sound o camera")
		lab.queue_free()
		await tree.process_frame
		return
	var definition := _definition()
	definition.cooldown_s = 0.0
	var revision := building.revision
	var behind := building.to_global(Vector3(1.0, 1.5, -15.0))
	# S-4b sola (sin rodeos): la regla de las paredes.
	sound.occlusion.detours_enabled = false
	camera.center_on(building.to_global(Vector3(1.0, 0.0, 25.0)))
	var through := sound.play_cue(definition, behind)
	camera.center_on(building.to_global(Vector3(25.0, 0.0, -15.0)))
	var beside := sound.play_cue(definition, behind)
	check(through.blocked_walls == 2 and through.muffled and beside.blocked_walls == 0 and not beside.muffled
			and building.revision == revision,
		"SND-64: casa del laboratorio de sonido (un cuerpo): detrás %s; al costado %s; la casa no cambia"
			% [through.occlusion_text(), "claro" if not beside.muffled else beside.occlusion_text()])
	# SND-69 (S-4c, JUG-200): con los rodeos (lo normal) el sonido rodea la casa sola del laboratorio:
	# claro, con menos agudos, más fuerte que a través de las paredes y un poco más tarde.
	sound.occlusion.detours_enabled = true
	sound.clear()
	camera.center_on(building.to_global(Vector3(1.0, 0.0, 25.0)))
	var around := sound.play_cue(definition, behind)
	check(around.detour and not around.muffled and around.blocked_walls == 2 and around.gain_db > through.gain_db + 3.0
			and around.delay > through.delay and around.detour_bends >= 1
			and around.band == mini(SoundPropagation.band_for(around.tone_distance, sound.settings.band_edges_m) + SoundService.detour_band_shift(around.detour_walls), SoundMixer.BAND_COUNT - 1)
			and building.revision == revision,
		"SND-69: casa del laboratorio con rodeos: %s; %.1f dB contra %.1f dB a través; llega %.0f ms más tarde; banda %d"
			% [around.occlusion_text(), around.gain_db, through.gain_db, (around.delay - through.delay) * 1000.0, around.band])
	sound.clear()
	lab.queue_free()
	await tree.process_frame
	await tree.process_frame


# --- S-4c (JUG-200): el sonido dobla las esquinas y se encauza por las calles -------------------------

## Manzana de 2 × 2 casas pegadas (1 m entre paredes) con la casa de abajo a la izquierda en `base`.
func _block(world: Node3D, base: Vector3, prefix: String) -> Array[Building]:
	var out: Array[Building] = []
	for i in 4:
		out.append(SoundTestHouse.build(world, base + Vector3(9.0 * (i % 2), 0.0, 7.0 * (i / 2)), false, "%s%d" % [prefix, i]))
	return out


## Fila de `count` casas pegadas a lo largo de x desde `base` (9 m entre centros, 1 m entre paredes).
func _row(world: Node3D, base: Vector3, count: int, prefix: String) -> Array[Building]:
	var out: Array[Building] = []
	for i in count:
		out.append(SoundTestHouse.build(world, base + Vector3(9.0 * i, 0.0, 0.0), false, "%s%d" % [prefix, i]))
	return out


## SND-65 a SND-68 y SND-70: a la vuelta de la esquina, calle entre filas de casas (abierta y cerrada),
## sin rodeo con línea libre, la simulación no cambia, la caché y el costo.
func _check_detour() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	var world := Node3D.new()
	tree.root.add_child(world)
	var corner_base := _street(6)
	var street_base := _street(8)
	var closed_base := _street(10)
	var open_base := _street(12)
	var list: Array[Building] = []
	list.append_array(_block(world, corner_base, "BLD-SND-K"))
	# Calle entre dos filas de 4 casas (la calle va de z = 3 a z = 17).
	list.append_array(_row(world, street_base, 4, "BLD-SND-A"))
	list.append_array(_row(world, street_base + Vector3(0, 0, 20), 4, "BLD-SND-B"))
	# La misma calle cerrada al final por tres casas giradas (de z = −5 a z = 19).
	list.append_array(_row(world, closed_base, 4, "BLD-SND-CA"))
	list.append_array(_row(world, closed_base + Vector3(0, 0, 20), 4, "BLD-SND-CB"))
	for i in 3:
		var closing := SoundTestHouse.build(world, closed_base + Vector3(36.0, 0.0, -1.0 + 8.0 * i), false, "BLD-SND-CC%d" % i)
		closing.rotate_y(PI * 0.5)
		list.append(closing)
	service.buildings = list
	for i in 3:
		await tree.physics_frame
	var definition := _definition()
	definition.cooldown_s = 0.0
	var occlusion := service.occlusion
	var shooter := Vector3(0, 1.5, 0)

	# SND-65: a la vuelta de la esquina de una manzana. La línea recta atraviesa la manzana; por la calle
	# el sonido dobla la esquina: suena claro (sin apagar), con menos agudos, más fuerte que a través de
	# las casas y más bajo que al aire libre, y llega un poco más tarde (el camino es más largo).
	var source := corner_base + Vector3(-10.0, 0.0, -6.5) + shooter
	var ear := corner_base + Vector3(17.0, 0.0, 15.0)
	var open_ref := _street_cue(service, definition, open_base + Vector3(-10.0, 0.0, -6.5) + shooter, open_base + Vector3(17.0, 0.0, 15.0))
	occlusion.detours_enabled = false
	var through := _street_cue(service, definition, source, ear)
	occlusion.detours_enabled = true
	service.clear()
	var around := _street_cue(service, definition, source, ear)
	var direct_delay := SoundPropagation.arrival_delay(SoundPropagation.ground_distance(source, ear))
	check(through.muffled and through.blocked_walls >= 2 and not through.detour
			and around.detour and not around.muffled and around.blocked_walls == through.blocked_walls
			and around.gain_db > through.gain_db + 3.0 and around.gain_db < open_ref.gain_db - 1.0
			and around.bus == SoundMixer.band_bus(SoundEventDefinition.Category.WEAPONS, around.band) and around.band > open_ref.band
			and absf(around.delay - (direct_delay + around.detour_extra_m / SoundPropagation.SPEED_OF_SOUND)) < 0.0001
			and around.detour_extra_m > 2.0 and around.tail_share > open_ref.tail_share,
		"SND-65: disparo a la vuelta de la esquina (%.0f m en línea recta): %s; %.1f dB (a través de la manzana %.1f dB, apagado; al aire libre %.1f dB); banda %d (al aire libre %d); llega %.0f ms más tarde; eco %.2f (al aire libre %.2f)"
			% [around.ground_distance, around.occlusion_text(), around.gain_db, through.gain_db, open_ref.gain_db, around.band,
				open_ref.band, (around.delay - direct_delay) * 1000.0, around.tail_share, open_ref.tail_share])

	# SND-66: calle entre dos filas de casas. El disparo en la calle, el oyente detrás de la primera fila
	# cerca del final: el sonido sale por la calle y dobla al final de la fila (más claro que atravesar
	# las casas). Con la calle cerrada al final por otras casas no hay rodeo: suena a través (apagado).
	var in_street := Vector3(5.0, 0.0, 10.0) + shooter
	var behind_row := Vector3(45.0, 0.0, -14.0)
	occlusion.detours_enabled = false
	var street_through := _street_cue(service, definition, street_base + in_street, street_base + behind_row)
	occlusion.detours_enabled = true
	service.clear()
	var street_open := _street_cue(service, definition, street_base + in_street, street_base + behind_row)
	var street_closed := _street_cue(service, definition, closed_base + in_street, closed_base + behind_row)
	check(street_through.muffled and street_open.detour and not street_open.muffled
			and street_open.gain_db > street_through.gain_db + 3.0
			and not street_closed.detour and street_closed.muffled and street_closed.blocked_walls == street_through.blocked_walls
			and absf(street_closed.gain_db - street_through.gain_db) < 0.1,
		"SND-66: calle entre filas de casas: abierta %s (%.1f dB); a través de las casas %s (%.1f dB); calle cerrada al final: %s (%.1f dB)"
			% [street_open.occlusion_text(), street_open.gain_db, street_through.occlusion_text(), street_through.gain_db,
				street_closed.occlusion_text(), street_closed.gain_db])

	# SND-67: el rodeo solo se busca si algo tapa; en la misma calle (línea libre) no hay rodeo ni casas.
	var searches := occlusion.detour_searches
	var free := _street_cue(service, definition, street_base + in_street, street_base + Vector3(40.0, 0.0, 12.0))
	check(free.blocked_walls == 0 and not free.detour and not free.muffled and occlusion.detour_searches == searches
			and free.occlusion_text().is_empty(),
		"SND-67: en la misma calle, con línea libre: sin casas, sin rodeo y sin buscarlo (%d búsquedas)" % (occlusion.detour_searches - searches))

	# SND-68: la simulación no cambia: 200 sonidos con rodeos no cambian las casas (revisión ni puertas).
	var revisions: Array[int] = []
	for building in list:
		revisions.append(building.revision)
	var detours := 0
	for i in 200:
		var report := _street_cue(service, definition, corner_base + Vector3(-10.0 - 0.3 * i, 1.5, -6.5), ear + Vector3(0.0, 0.0, 0.2 * i))
		detours += 1 if report.detour else 0
	var unchanged := true
	for i in list.size():
		unchanged = unchanged and list[i].revision == revisions[i]
		unchanged = unchanged and list[i].door_state(SoundTestHouse.DOOR_PORTAL) == Building.DoorState.CLOSED
	check(unchanged and detours > 0,
		"SND-68: 200 sonidos (%d con rodeo) no cambian las casas (revisión y puertas: %s)" % [detours, unchanged])

	# SND-70: caché y costo: 20 sonidos del mismo lugar no vuelven a buscar el rodeo; una búsqueda prueba
	# pocos tramos (como mucho dos por esquina más los de dos dobleces que pueden ganar).
	service.advance(0.3)
	_street_cue(service, definition, source, ear)
	searches = occlusion.detour_searches
	var segments := occlusion.detour_segments
	for i in 20:
		_street_cue(service, definition, source + Vector3(0.05 * i, 0, 0), ear)
	var cached_ok := occlusion.detour_searches == searches and occlusion.detour_segments == segments
	service.advance(0.3)
	var busy := occlusion.detour_busy_usec
	_street_cue(service, definition, street_base + in_street, street_base + behind_row)
	var one_search_usec := occlusion.detour_busy_usec - busy
	var one_search_segments := occlusion.detour_segments - segments
	check(cached_ok and occlusion.detour_searches == searches + 1 and one_search_segments <= 3 * 4 * SoundOcclusion.MAX_DETOUR_BUILDINGS,
		"SND-70: caché del rodeo: 20 sonidos del mismo lugar, 0 búsquedas nuevas (%s); una búsqueda en la calle: %d tramos, %d µs"
			% [cached_ok, one_search_segments, one_search_usec])
	service.clear()
	service.queue_free()
	world.queue_free()
	await tree.process_frame


## SND-71 y SND-72 (JUG-200): variación de volumen al azar por reproducción (`volume_variation_db`).
func _check_volume_variation() -> void:
	var definition := _definition()
	definition.cooldown_s = 0.0
	definition.volume_variation_db = 3.0
	definition.max_instances = 64
	var first := await _variation_run(definition, SEED)
	var again := await _variation_run(definition, SEED)
	var other := await _variation_run(definition, SEED + 1)
	var low := INF
	var high := -INF
	var within: bool = (first["offsets"] as Array).size() == 40
	for i in first["offsets"].size():
		var offset: float = first["offsets"][i]
		low = minf(low, offset)
		high = maxf(high, offset)
		within = within and absf(offset) <= 3.0 + EPSILON and absf(first["gains"][i] - first["base"][i] - offset) < 0.0001
	check(within and high - low > 3.0 and first["offsets"] == again["offsets"] and first["offsets"] != other["offsets"],
		"SND-71: variación de volumen ±3 dB: 40 disparos entre %+.2f y %+.2f dB, aplicados al volumen; la misma semilla del sonido da la misma secuencia; otra semilla, otra"
			% [low, high])
	# Con 0 (por defecto) no hay variación y no gasta azar: los tonos salen iguales que sin el campo.
	var plain := _definition()
	plain.cooldown_s = 0.0
	plain.max_instances = 64
	plain.pitch_random_semitones = 1.0
	var run := await _variation_run(plain, SEED)
	var reference := SoundVariantPicker.new(SEED)
	var same_pitch := true
	var zero := true
	for i in run["offsets"].size():
		reference.pick(plain, 0.0)
		same_pitch = same_pitch and is_equal_approx(reference.last_semitones, run["semitones"][i])
		zero = zero and run["offsets"][i] == 0.0
	check(SoundEventDefinition.new().volume_variation_db == 0.0 and zero and same_pitch,
		"SND-72: sin variación (0, por defecto) todos los disparos al mismo volumen y los tonos al azar no cambian (%s)" % same_pitch)


## JUG-202: la perilla «Eco» de la ficha escala el eco del entorno (0 = sin eco, sin voz de cola) y sin
## la capa «Cola» no hay eco; con 1 (por defecto) queda como antes.
func _check_echo_amount() -> void:
	var mix := SoundMixSettings.new()
	var results := {}
	for label: String in ["normal", "double", "none", "no_layer"]:
		var service := _new_service(16, mix)
		var definition := _definition()
		definition.cooldown_s = 0.0
		match label:
			"double":
				definition.echo_amount = 2.0
			"none":
				definition.echo_amount = 0.0
			"no_layer":
				definition.layers = SoundEventDefinition.ALL_LAYERS & ~SoundEventDefinition.LAYER_TAIL
		var report := service.play_cue(definition, Vector3(200.0, 0.0, 0.0))
		_drain(service, 1.0)
		results[label] = [report.tail_share, report.layers.has("tail")]
		service.clear()
		service.queue_free()
		await tree.process_frame
	var expected := SoundPropagation.tail_share(200.0, mix.near_tail_share, mix.far_tail_share, mix.far_tail_m)
	var normal_ok: bool = absf(results["normal"][0] - expected) < 0.02 and results["normal"][1]
	var double_ok: bool = results["double"][0] > results["normal"][0] * 1.5 and results["double"][1]
	var none_ok: bool = results["none"][0] == 0.0 and not results["none"][1]
	var layer_ok: bool = results["no_layer"][0] == 0.0 and not results["no_layer"][1]
	check(SoundEventDefinition.new().echo_amount == 1.0 and normal_ok and double_ok and none_ok and layer_ok,
		"SND-73: perilla Eco: normal %.2f (como antes %s), doble %.2f, sin eco %.2f y sin voz de cola %s, sin capa Cola %.2f %s"
			% [results["normal"][0], normal_ok, results["double"][0], results["none"][0], none_ok, results["no_layer"][0], layer_ok])


## SND-74: la cola grabada baja −3 dB al duplicar la distancia (la mitad que el directo) y se desvanece
## igual en el borde del alcance.
func _check_tail_gain() -> void:
	var at_ref := SoundPropagation.tail_gain_db(10.0, 10.0, 3000.0)
	var at_double := SoundPropagation.tail_gain_db(20.0, 10.0, 3000.0)
	var at_edge := SoundPropagation.tail_gain_db(3000.0, 10.0, 3000.0)
	var fading := SoundPropagation.tail_gain_db(2700.0, 10.0, 3000.0)
	check(is_zero_approx(at_ref) and absf(at_double + 3.01) < 0.05 and at_edge == SoundPropagation.SILENCE_DB
			and fading < SoundPropagation.tail_gain_db(2300.0, 10.0, 3000.0) - 3.0
			and is_equal_approx(SoundPropagation.range_fade(2700.0, 3000.0), 0.5),
		"SND-74: cola grabada: a 20 m %.2f dB (−3 dB al duplicar), a 2700 m de 3000 se desvanece (%.1f dB), en el borde silencio" % [at_double, fading])


func _tail_definition() -> SoundEventDefinition:
	var definition := _def("tail_test", SoundEventDefinition.Category.WEAPONS, TestTones.shot(0))
	definition.cooldown_s = 0.0
	definition.tail_variants.append(TestTones.boom(1))
	return definition


## SND-75 a SND-77: la cola grabada suena como capa propia, seca (por el bus del principal, no por el
## eco), al mismo tiempo que el principal, con su perilla de volumen y aunque «Eco» esté en «sin eco»;
## el eco del entorno va aparte y usa el sonido principal; sin la capa «Cola» no suena y lo explica.
func _check_recorded_tail() -> void:
	var service := _new_service(32, SoundMixSettings.new())
	service.explain_layers = true
	var definition := _tail_definition()
	definition.echo_amount = 0.0
	var report := service.play_cue(definition, Vector3(80.0, 0.0, 0.0))
	_drain(service, 1.0)
	var tail_player := service.voices.player(report.tail_rec_voice) if report.tail_rec_voice >= 0 else null
	var main_player := service.voices.player(report.voice) if report.voice >= 0 else null
	var same_start := tail_player != null and main_player != null and tail_player.playing and main_player.playing
	check(report.layers.has("tail_rec") and not report.layers.has("tail") and tail_player != null
			and tail_player.bus == report.bus and tail_player.bus != report.echo_bus
			and definition.tail_variants.has(tail_player.stream) and same_start and report.missing.has("tail"),
		"SND-75: con «Eco» en «sin eco» suena la cola grabada tal cual (capas %s, bus %s, no el eco %s), junto con el principal (%s); el eco falta: «%s»"
			% [report.layers, tail_player.bus if tail_player else &"?", report.echo_bus, same_start, report.missing.get("tail", "")])
	# Volumen: la perilla «Cola: volumen» y la caída por distancia (la mitad que el directo).
	service.clear()
	definition.tail_volume_db = 6.0
	var loud := service.play_cue(definition, Vector3(80.0, 0.0, 0.0))
	var far := service.play_cue(definition, Vector3(0.0, 0.0, 160.0))
	_drain(service, 1.0)
	var loud_db := service.voices.player(loud.tail_rec_voice).volume_db if loud.tail_rec_voice >= 0 else -999.0
	var far_db := service.voices.player(far.tail_rec_voice).volume_db if far.tail_rec_voice >= 0 else -999.0
	var main_drop := loud.gain_db - far.gain_db
	check(absf(loud.tail_rec_db - report.tail_rec_db - 6.0) < 0.01 and absf(loud_db - far_db - 3.01) < 0.1 and absf(main_drop - 6.02) < 0.1,
		"SND-76: «Cola: volumen» +6 dB sube la cola %.2f dB; de 80 a 160 m la cola baja %.2f dB y el principal %.2f dB"
			% [loud.tail_rec_db - report.tail_rec_db, loud_db - far_db, main_drop])
	# Con el eco normal suenan las dos: el eco usa el sonido principal (no la cola).
	service.clear()
	definition.tail_volume_db = 0.0
	definition.echo_amount = 1.0
	var both := service.play_cue(definition, Vector3(200.0, 0.0, 0.0))
	_drain(service, 1.0)
	var echo_player := service.voices.player(both.tail_voice) if both.tail_voice >= 0 else null
	var echo_ok := echo_player != null and echo_player.bus == both.echo_bus and definition.variants.has(echo_player.stream)
	# Sin la capa «Cola»: ni cola grabada ni eco, y lo explica.
	service.clear()
	definition.layers = SoundEventDefinition.ALL_LAYERS & ~SoundEventDefinition.LAYER_TAIL
	var off := service.play_cue(definition, Vector3(80.0, 0.0, 0.0))
	_drain(service, 1.0)
	check(both.layers.has("tail_rec") and both.layers.has("tail") and echo_ok and both.layers_text() == "principal, cola grabada, eco"
			and not off.layers.has("tail_rec") and not off.layers.has("tail") and str(off.missing.get("tail_rec", "")).contains("desmarcada"),
		"SND-77: con «Eco» normal suenan %s (el eco usa el sonido principal: %s); sin la capa Cola: capas %s, «%s»"
			% [both.layers_text(), echo_ok, off.layers, off.missing.get("tail_rec", "")])
	service.clear()
	service.queue_free()
	await tree.process_frame


## SND-78: con grabación lejana la ficha llega más lejos que su alcance de cerca: pasado ese alcance
## suena solo la lejana (sin hueco de silencio), hasta «Lejana: alcance». Sin lejana, igual que antes.
func _check_far_reach() -> void:
	var service := _new_service(32, SoundMixSettings.new())
	service.explain_layers = true
	var definition := _def("far_reach", SoundEventDefinition.Category.WEAPONS, TestTones.shot(0))
	definition.cooldown_s = 0.0
	definition.audible_range_m = 280.0
	var without := service.play_cue(definition, Vector3(500.0, 0.0, 0.0))
	definition.far_variants.append(TestTones.boom(2))
	definition.far_range_m = 2000.0
	var near := service.play_cue(definition, Vector3(100.0, 0.0, 0.0))
	var edge := service.play_cue(definition, Vector3(0.0, 0.0, 250.0))
	var beyond := service.play_cue(definition, Vector3(-500.0, 0.0, 0.0))
	var very_far := service.play_cue(definition, Vector3(0.0, 0.0, -1500.0))
	var outside := service.play_cue(definition, Vector3(2100.0, 0.0, 0.0))
	_drain(service, 6.0)
	var expected_edge := 1.0 - SoundPropagation.range_fade(250.0, 280.0)
	check(without.outcome == SoundCueReport.Outcome.OUT_OF_RANGE and near.layers.has("main") and not near.layers.has("far")
			and str(near.missing.get("far", "")).contains("desde")
			and absf(edge.far_weight - expected_edge) < 0.01 and edge.layers.has("main") and edge.layers.has("far")
			and beyond.layers.has("far") and not beyond.layers.has("main") and very_far.outcome == SoundCueReport.Outcome.PLAYED
			and very_far.layers.has("far") and outside.outcome == SoundCueReport.Outcome.OUT_OF_RANGE,
		"SND-78: alcance de cerca 280 m: sin lejana, a 500 m %s; con lejana: 100 m %s («%s»), 250 m lejana %.0f %% (%s), 500 m %s, 1500 m %s, 2100 m %s"
			% [without.outcome_text(), near.layers, near.missing.get("far", ""), edge.far_weight * 100.0, edge.layers, beyond.layers,
				very_far.layers, outside.outcome_text()])
	service.clear()
	service.queue_free()
	await tree.process_frame


## SND-79 y SND-80: disparos lejanos de un arma con grabación lejana: uno suelto suena con la lejana (no
## va al tiroteo de fondo); con 300 por segundo solo unos pocos por segundo suenan sueltos y el resto va
## al fondo.
func _check_far_shots() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	var weapon := WeaponDefinition.new()
	weapon.weapon_id = "jug203_far_rifle"
	weapon.max_range = 800.0
	var definition := _def("jug203_far_rifle", SoundEventDefinition.Category.WEAPONS, TestTones.shot(0))
	definition.weapon_ids = PackedStringArray([weapon.weapon_id])
	definition.far_variants.append(TestTones.boom(2))
	service.library.by_weapon[weapon.weapon_id] = definition
	var played: Array[SoundCueReport] = []
	service.cue_played.connect(func(report: SoundCueReport) -> void:
		if report.event_id == definition.event_id:
			played.append(report))
	service.play_shot(Vector3(0.0, 1.5, -700.0), Vector3(0.0, 1.5, -1400.0), weapon)
	_drain(service, 4.0)
	var single_ok := service.shots.far_solo_shots == 1 and service.shots.background_shots == 0 and played.size() == 1
	single_ok = single_ok and played[0].layers.has("far") and played[0].outcome == SoundCueReport.Outcome.PLAYED
	check(single_ok, "SND-79: un disparo a 700 m de un arma con grabación lejana suena suelto con ella (capas %s), no al tiroteo de fondo"
		% (played[0].layers if not played.is_empty() else PackedStringArray()))
	service.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 79
	var solo_before := service.shots.far_solo_shots
	var added_before := service.background.shots_added
	var t0 := Time.get_ticks_usec()
	for frame in 180:
		for i in 5:
			var angle := rng.randf() * TAU
			var origin := Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(400.0, 1500.0) + Vector3(0.0, 1.5, 0.0)
			service.play_shot(origin, origin + Vector3(cos(angle), 0.0, sin(angle)) * 700.0, weapon)
		service.advance(FRAME)
	var usec := Time.get_ticks_usec() - t0
	var solo := service.shots.far_solo_shots - solo_before
	var to_background := service.background.shots_added - added_before
	var limit := ShotSounds.FAR_SOLO_BURST + ShotSounds.FAR_SOLO_PER_S * 3.0 + 1.0
	check(solo >= 10 and solo <= limit and to_background == 900 - solo and service.shots.far_crowded_shots == 900 - solo,
		"SND-80: 900 disparos lejanos en 3 s (300 por segundo): %d sueltos con la lejana (≤ %d), %d al tiroteo de fondo; %.2f ms en total"
			% [solo, int(limit), to_background, usec / 1000.0])
	service.clear()
	service.queue_free()
	await tree.process_frame


## SND-81: el impacto de la bala se puede apagar (solo lo usa el laboratorio); encendido por defecto.
func _check_impact_toggle() -> void:
	var service := _new_service(VoicePool.DEFAULT_VOICES)
	var scheduled: Array[SoundCueReport] = []
	service.cue_scheduled.connect(func(report: SoundCueReport) -> void: scheduled.append(report))
	var default_on := service.shots.play_impacts
	service.play_shot(Vector3(-50.0, 1.5, 2.0), Vector3(10.0, 1.5, 2.0))
	var with_impact := scheduled.filter(func(r: SoundCueReport) -> bool: return not r.material.is_empty()).size()
	scheduled.clear()
	service.shots.play_impacts = false
	service.play_shot(Vector3(-50.0, 1.5, 12.0), Vector3(10.0, 1.5, 12.0))
	var without := scheduled.filter(func(r: SoundCueReport) -> bool: return not r.material.is_empty()).size()
	var others := scheduled.size()
	check(default_on and with_impact == 1 and without == 0 and others >= 1,
		"SND-81: impacto de la bala: encendido por defecto (%d impacto); apagado, 0 impactos y el estampido sigue (%d sonidos)" % [with_impact, others])
	service.clear()
	service.queue_free()
	await tree.process_frame


# --- JUG-209 ----------------------------------------------------------------------------------------

## Ficha de 3 grabaciones sin azar de tono ni de volumen (solo se ve la firma).
func _signature_definition() -> SoundEventDefinition:
	var definition := _def("signature_test", SoundEventDefinition.Category.WEAPONS, TestTones.shot(0))
	definition.variants.append(TestTones.shot(1))
	definition.variants.append(TestTones.shot(2))
	definition.cooldown_s = 0.0
	definition.pitch_random_semitones = 0.0
	return definition


## `count` disparos de `shooter` a 20 m (uno por cuadro); devuelve sus informes ya sonados.
func _signature_shots(service: SoundService, definition: SoundEventDefinition, shooter: String, count: int) -> Array[SoundCueReport]:
	var reports: Array[SoundCueReport] = []
	for i in count:
		var options := {} if shooter.is_empty() else {"shooter": shooter}
		reports.append(service.play_cue(definition, Vector3(20.0, 0.0, 0.0), options))
		_drain(service, 0.2)
		service.voices.stop_all()
	return reports


## SND-82 a SND-84: firma por tirador.
func _check_shooter_signature() -> void:
	var definition := _signature_definition()
	var service := _new_service(16)
	var anonymous := _signature_shots(service, definition, "", 1)[0]
	var a := _signature_shots(service, definition, "SOL-RED-0001", 12)
	var b := _signature_shots(service, definition, "SOL-RED-0002", 12)
	# SND-82: el mismo tirador siempre igual; dos tiradores distintos; dentro de ±0,5 st y ±1 dB; grabaciones
	# solo de su grupo preferido.
	var stable := true
	var used_a := {}
	var used_b := {}
	for i in a.size():
		stable = stable and a[i].signature_semitones == a[0].signature_semitones and a[i].signature_db == a[0].signature_db \
			and b[i].signature_semitones == b[0].signature_semitones and b[i].signature_db == b[0].signature_db \
			and absf(a[i].gain_db - anonymous.gain_db - a[0].signature_db) < 0.0001 \
			and is_equal_approx(a[i].pitch_scale, pow(2.0, a[0].signature_semitones / 12.0))
		used_a[a[i].variant] = true
		used_b[b[i].variant] = true
	var key_a := SoundVariantPicker.shooter_key("SOL-RED-0001")
	var key_b := SoundVariantPicker.shooter_key("SOL-RED-0002")
	var subset_a := SoundVariantPicker.signature_subset(key_a, 3)
	var subset_b := SoundVariantPicker.signature_subset(key_b, 3)
	var in_subset := func(used: Dictionary, subset: Vector2i) -> bool:
		for variant: int in used:
			if (variant - subset.x + 3) % 3 >= subset.y:
				return false
		return used.size() == subset.y
	var distinct := absf(a[0].signature_semitones - b[0].signature_semitones) > 0.05 or absf(a[0].signature_db - b[0].signature_db) > 0.1
	var bounded := absf(a[0].signature_semitones) <= 0.5 and absf(b[0].signature_semitones) <= 0.5 \
		and absf(a[0].signature_db) <= 1.0 and absf(b[0].signature_db) <= 1.0
	var again := SoundVariantPicker.signature_of(SoundVariantPicker.shooter_key("SOL-RED-0001"), 1.0)
	check(stable and distinct and bounded and in_subset.call(used_a, subset_a) and in_subset.call(used_b, subset_b)
			and again == Vector2(a[0].signature_semitones, a[0].signature_db) and anonymous.signature_db == 0.0
			and anonymous.semitones == 0.0,
		"SND-82: firma por tirador: SOL-RED-0001 %+.2f st %+.2f dB (grabaciones %s de su grupo %s), SOL-RED-0002 %+.2f st %+.2f dB (%s de %s); cada uno igual en sus 12 disparos; sin tirador, sin firma"
			% [a[0].signature_semitones, a[0].signature_db, used_a.keys(), subset_a, b[0].signature_semitones, b[0].signature_db,
				used_b.keys(), subset_b])
	# SND-83: con la perilla en 0 el tirador suena como uno anónimo (mismo volumen, tono y secuencia).
	definition.shooter_signature = 0.0
	service.picker.reseed(83)
	var off := _signature_shots(service, definition, "SOL-RED-0001", 8)
	service.picker.reseed(83)
	var plain := _signature_shots(service, definition, "", 8)
	var same := true
	for i in off.size():
		same = same and off[i].variant == plain[i].variant and off[i].gain_db == plain[i].gain_db \
			and off[i].pitch_scale == plain[i].pitch_scale and off[i].signature_db == 0.0
	definition.shooter_signature = 2.0
	var doubled := _signature_shots(service, definition, "SOL-RED-0001", 1)[0]
	check(same and absf(doubled.signature_semitones - 2.0 * a[0].signature_semitones) < 0.0001,
		"SND-83: «Firma por tirador» en 0: el tirador suena igual que uno anónimo (8 disparos); en 2, el doble (%+.2f st)" % doubled.signature_semitones)
	# SND-84: no gasta azar: ni el generador global (el de la partida) ni el del sonido; la firma no
	# depende de la semilla del sonido.
	definition.shooter_signature = 1.0
	definition.variants = [TestTones.shot(0)]
	definition.pitch_random_semitones = 0.6
	seed(4242)
	var expected := randi()
	seed(4242)
	service.picker.reseed(84)
	_signature_shots(service, definition, "SOL-RED-0001", 6)
	var state_with := service.picker.rng_state()
	var global_after := randi()
	service.picker.reseed(84)
	_signature_shots(service, definition, "", 6)
	var state_without := service.picker.rng_state()
	service.picker.reseed(999)
	var other_seed := _signature_shots(service, definition, "SOL-RED-0001", 1)[0]
	check(global_after == expected and state_with == state_without and other_seed.signature_db == a[0].signature_db
			and other_seed.signature_semitones == a[0].signature_semitones,
		"SND-84: la firma sale del id (cuenta fija): el azar global queda igual (%s), el generador del sonido gasta lo mismo con y sin firma (%s) y otra semilla da la misma firma"
			% [global_after == expected, state_with == state_without])
	# Por el camino de los disparos (play_shot) el estampido lleva el tirador; el crack y el impacto no.
	var shot_reports: Array[SoundCueReport] = []
	service.cue_scheduled.connect(func(report: SoundCueReport) -> void: shot_reports.append(report))
	service.play_shot(Vector3(-50.0, 1.5, 2.0), Vector3(10.0, 1.5, 2.0), null, "SOL-RED-0003")
	var with_shooter := shot_reports.filter(func(r: SoundCueReport) -> bool: return r.shooter == "SOL-RED-0003")
	check(with_shooter.size() == 1 and with_shooter[0].event_id == ShotSounds.TEST_SHOT_ID and shot_reports.size() >= 2,
		"SND-84b: play_shot con tirador: solo el estampido lleva su id (%d de %d sonidos)" % [with_shooter.size(), shot_reports.size()])
	service.clear()
	service.queue_free()
	await tree.process_frame


## Ficha de ráfaga: golpe largo (para que siga sonando) y cola grabada; con el eco del entorno.
func _burst_definition() -> SoundEventDefinition:
	var definition := _def("burst_test", SoundEventDefinition.Category.WEAPONS, TestTones.boom(0))
	definition.cooldown_s = 0.0
	definition.tail_variants.append(TestTones.boom(1))
	return definition


## Avanza el reloj del sonido y la hora de las voces juntos (como si pasara el tiempo real).
func _step_both(service: SoundService, seconds: float) -> void:
	for i in maxi(roundi(seconds / FRAME), 1):
		service.voices.clock_offset_ms += roundi(FRAME * 1000.0)
		service.advance(FRAME)
		service.voices.update_fades()


## Voces de cola (grabada y eco) de un disparo.
func _tail_voices(report: SoundCueReport) -> PackedInt32Array:
	var out := PackedInt32Array()
	for voice in [report.tail_rec_voice, report.tail_voice]:
		if voice >= 0:
			out.append(voice)
	return out


## SND-85 a SND-87: ráfagas que cortan la cola del disparo anterior del mismo tirador.
func _check_burst_tails() -> void:
	var service := _new_service(32, SoundMixSettings.new())
	var definition := _burst_definition()
	var at := Vector3(100.0, 0.0, 0.0)
	var first := service.play_cue(definition, at, {"shooter": "SOL-BLUE-0001"})
	_step_both(service, 0.1)
	# El segundo disparo sale 0,1 s después; los dos llegan al oído 0,29 s después de salir.
	var second := service.play_cue(definition, at, {"shooter": "SOL-BLUE-0001"})
	_step_both(service, 0.25)
	var first_tails := _tail_voices(first)
	var none_before := second.played_at < 0.0
	for voice in first_tails:
		none_before = none_before and not service.voices.is_fading(voice) and service.voices.is_active(voice)
	_step_both(service, 0.06)
	var fading_after := second.played_at > 0.0
	for voice in first_tails:
		fading_after = fading_after and service.voices.is_fading(voice)
	var main_fading := service.voices.is_fading(first.voice)
	check(first_tails.size() == 2 and none_before and fading_after and second.cut_tails == 2 and not main_fading,
		"SND-85: ráfaga del mismo tirador a 100 m: las colas del disparo anterior (%d: cola grabada y eco) no se tocan antes de que llegue el segundo (%s) y se apagan cuando llega (%s, a los %.2f s del reloj); el golpe no"
			% [first_tails.size(), none_before, fading_after, second.played_at])
	# A los 60 ms el fundido terminó: las colas quedan libres y el golpe sigue sonando; las colas del
	# segundo disparo siguen enteras.
	_step_both(service, 0.06)
	var freed := true
	for voice in first_tails:
		freed = freed and not service.voices.is_active(voice)
	var second_tails := _tail_voices(second)
	var second_ok := second_tails.size() == 2
	for voice in second_tails:
		second_ok = second_ok and service.voices.is_active(voice) and not service.voices.is_fading(voice)
	check(freed and service.voices.is_active(first.voice) and service.voices.player(first.voice).volume_db > -50.0 and second_ok,
		"SND-86: tras el fundido de %d ms las colas viejas quedan libres; el golpe del primer disparo sigue (%s) y las colas del último suenan enteras (%s)"
			% [roundi(definition.burst_tail_fade_ms), service.voices.is_active(first.voice), second_ok])
	# SND-87: otro tirador, un disparo anónimo, o el mismo fuera de la ventana: no cortan nada.
	service.clear()
	var own := service.play_cue(definition, at, {"shooter": "SOL-BLUE-0002"})
	_step_both(service, 0.1)
	service.play_cue(definition, at + Vector3(0.0, 0.0, 3.0), {"shooter": "SOL-BLUE-0003"})
	service.play_cue(definition, at + Vector3(0.0, 0.0, -3.0))
	_step_both(service, 0.35)
	var untouched := own.tail_rec_voice >= 0
	for voice in _tail_voices(own):
		untouched = untouched and not service.voices.is_fading(voice) and service.voices.is_active(voice)
	_step_both(service, 0.4)
	var late := service.play_cue(definition, at, {"shooter": "SOL-BLUE-0002"})
	_step_both(service, 0.35)
	var off_definition := _burst_definition()
	off_definition.burst_tail_window_s = 0.0
	var off_first := service.play_cue(off_definition, at + Vector3(0.0, 0.0, 6.0), {"shooter": "SOL-BLUE-0004"})
	_step_both(service, 0.1)
	var off_second := service.play_cue(off_definition, at + Vector3(0.0, 0.0, 6.0), {"shooter": "SOL-BLUE-0004"})
	_step_both(service, 0.35)
	check(untouched and late.cut_tails == 0 and late.played_at > 0.0 and off_second.cut_tails == 0 and off_first.tail_rec_voice >= 0
			and not service.voices.is_fading(off_first.tail_rec_voice),
		"SND-87: no cortan la cola: otro tirador y un disparo anónimo al lado (%s), el mismo tirador 0,75 s después (fuera de la ventana de %.2f s: %d cortes), ventana 0 (%d cortes)"
			% [untouched, definition.burst_tail_window_s, late.cut_tails, off_second.cut_tails])
	service.clear()
	service.queue_free()
	await tree.process_frame


## SND-88 y SND-89: la andanada del Grad (12 cohetes cada 0,5 s) con el reparto de voces por defecto y
## grabaciones largas como las reales (explosión y lanzamiento de 5 s con su cola): con el robo de colas
## suenan los 12 lanzamientos y las 12 explosiones (sin él se pierden); el robo solo toma voces de la
## misma categoría que ya pasaron su golpe, y un fusil que suena al mismo tiempo no se corta.
func _check_grad_salvo() -> void:
	var before := await _salvo_run(false)
	var after := await _salvo_run(true)
	check(after["booms"] == 12 and after["launches"] == 12 and after["limits_ok"] and before["booms"] < 12,
		"SND-88: andanada del Grad a 100 m, reparto por defecto, grabaciones de 5 s: suenan %d de 12 explosiones y %d de 12 lanzamientos (sin el robo de colas %d y %d); silbidos %d de 12 (antes %d); ninguna categoría pasa su límite (%s); %d voces por el robo de colas; %.2f ms en %d cuadros (sin robo %.2f ms)"
			% [after["booms"], after["launches"], before["booms"], before["launches"], after["whistles"], before["whistles"],
				after["limits_ok"], after["tail_steals"], after["ms"], after["steps"], before["ms"]])
	check(after["steals_ok"] and after["young"] == 0 and after["rifles_ok"] and after["tail_steals"] > 0,
		"SND-89: robo de colas: %d robos, todos dentro de su categoría (%s), ninguno antes de 0,4 s de sonar (%d); los %d disparos del fusil cercano sonaron enteros (%s)"
			% [after["tail_steals"], after["steals_ok"], after["young"], after["rifles"], after["rifles_ok"]])


## Grabación muda de `seconds` (para las voces solo cuenta su largo).
func _long_stream(seconds: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(roundi(seconds * 22050) * 2)
	stream.data = data
	return stream


## Una andanada del Grad con el robo de colas encendido o apagado; devuelve lo que sonó.
func _salvo_run(tail_steal: bool) -> Dictionary:
	var service := _new_service(VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	service.voices.tail_steal_enabled = tail_steal
	var grad := SoundEventDefinition.new()
	grad.event_id = "grad_salvo_test"
	grad.category = SoundEventDefinition.Category.EXPLOSIONS
	grad.priority = 80
	grad.explosive_ids = PackedStringArray([GRAD_122.explosive_id])
	grad.variants.append(_long_stream(5.0))
	grad.launch_variants.append(_long_stream(5.0))
	service.register_definition(grad)
	var explosions := ExplosionService.new()
	tree.root.add_child(explosions)
	service.connect_explosions(explosions)
	var launch_id := "grad_salvo_test_launch"
	var played: Array[SoundCueReport] = []
	service.cue_played.connect(func(report: SoundCueReport) -> void: played.append(report))
	var rng := RandomNumberGenerator.new()
	rng.seed = 209
	var launch_point := Vector3(0.0, 0.0, 1000.0)
	var targets: Array[Vector3] = []
	for i in GRAD_122.salvo_count:
		var angle := rng.randf() * TAU
		targets.append(Vector3(0.0, ExplosionService.ORIGIN_LIFT, -100.0) + Vector3(cos(angle), 0.0, sin(angle)) * sqrt(rng.randf()) * GRAD_122.salvo_spread_m)
	var flight := 6.0
	var interval := GRAD_122.salvo_interval_s
	var limits_ok := true
	var steps := roundi((interval * (targets.size() - 1) + flight + 3.0) / FRAME)
	var launched := 0
	var exploded := 0
	var rifle_reports: Array[SoundCueReport] = []
	var rifle := _def("salvo_rifle", SoundEventDefinition.Category.WEAPONS, TestTones.shot(0))
	rifle.cooldown_s = 0.0
	var next_rifle := 0.0
	var steal_before := service.voices.tail_steal_count
	var t0 := Time.get_ticks_usec()
	for step in steps:
		var now := step * FRAME
		while launched < targets.size() and now >= launched * interval:
			service.play_incoming(GRAD_122, launch_point, targets[launched], flight)
			launched += 1
		while exploded < targets.size() and now >= exploded * interval + flight:
			explosions.exploded.emit(_explosion_report(GRAD_122, targets[exploded]))
			exploded += 1
		# Un fusil cercano dispara cada 0,25 s durante toda la andanada.
		if now >= next_rifle:
			next_rifle += 0.25
			rifle_reports.append(service.play_cue(rifle, Vector3(30.0, 0.0, 10.0)))
		service.voices.clock_offset_ms += roundi(FRAME * 1000.0)
		service.advance(FRAME)
		for category in VoicePool.CATEGORY_COUNT:
			limits_ok = limits_ok and service.voices.active_in_category(category) <= service.settings.category_limit(category)
	var usec := Time.get_ticks_usec() - t0
	var steals_ok := true
	var young := 0
	var booms := 0
	var launches := 0
	var whistles := 0
	for report in played:
		if report.outcome == SoundCueReport.Outcome.PLAYED:
			booms += 1 if report.event_id == grad.event_id else 0
			launches += 1 if report.event_id == launch_id else 0
			whistles += 1 if report.event_id.contains("rocket") or report.event_id.contains("whistle") else 0
		if report.stole_tail:
			steals_ok = steals_ok and _category_of(report.stole_from, grad.event_id, launch_id) == _category_of(report.event_id, grad.event_id, launch_id)
			young += 1 if report.stolen_age_s < VoicePool.TAIL_STEAL_AGE_MS / 1000.0 else 0
	var rifles_ok := rifle_reports.all(func(r: SoundCueReport) -> bool:
		return r.outcome == SoundCueReport.Outcome.PLAYED and not r.cut_short)
	var result := {"booms": booms, "launches": launches, "whistles": whistles, "limits_ok": limits_ok,
		"tail_steals": service.voices.tail_steal_count - steal_before, "ms": usec / 1000.0, "steps": steps,
		"steals_ok": steals_ok, "young": young, "rifles": rifle_reports.size(), "rifles_ok": rifles_ok}
	explosions.queue_free()
	service.clear()
	service.queue_free()
	await tree.process_frame
	return result


## Categoría de un evento de la andanada (por su id).
func _category_of(event_id: String, explosion_id: String, launch_id: String) -> int:
	if event_id == launch_id or event_id == "salvo_rifle":
		return SoundEventDefinition.Category.WEAPONS
	if event_id == explosion_id or event_id.contains("rocket") or event_id.contains("whistle"):
		return SoundEventDefinition.Category.EXPLOSIONS
	return SoundEventDefinition.Category.IMPACTS


## 40 reproducciones de `definition` con la semilla del sonido `seed_value`: desvíos, volúmenes y tonos.
func _variation_run(definition: SoundEventDefinition, seed_value: int) -> Dictionary:
	var service := _new_service(64, _no_tail_mix())
	service.picker.reseed(seed_value)
	var base: Array[float] = []
	var reports: Array[SoundCueReport] = []
	for i in 40:
		var report := service.play_cue(definition, Vector3(20.0, 0.0, 0.0))
		base.append(report.gain_db)
		reports.append(report)
	_drain(service, 0.5)
	var offsets: Array[float] = []
	var gains: Array[float] = []
	var semitones: Array[float] = []
	for report in reports:
		offsets.append(report.volume_variation_db)
		gains.append(report.gain_db)
		semitones.append(report.semitones)
	service.clear()
	service.queue_free()
	await tree.process_frame
	return {"offsets": offsets, "gains": gains, "base": base, "semitones": semitones}


# --- JUG-212 ----------------------------------------------------------------------------------------

## Energía de la diferencia entre muestras seguidas (crece con los agudos) dividida por la energía total.
func _brightness(stream: AudioStream) -> float:
	var values := SoundWavTools.samples(stream as AudioStreamWAV)
	var total := 0.0
	var diff := 0.0
	for i in range(1, values.size()):
		total += values[i] * values[i]
		var d := values[i] - values[i - 1]
		diff += d * d
	return diff / maxf(total, 0.000001)


## Un id de tirador con el color `color` (busca entre ids de prueba).
func _shooter_with_color(color: int) -> String:
	for i in 500:
		var id := "SOL-COLOR-%04d" % i
		if SoundColorCache.color_of(SoundVariantPicker.shooter_key(id)) == color:
			return id
	return ""


## SND-90 a SND-92: color por tirador (copias ecualizadas en caché).
func _check_shooter_color() -> void:
	# SND-90: el color sale del id (siempre el mismo) y se reparte entre los 4.
	var counts := PackedInt32Array([0, 0, 0, 0])
	var stable := true
	for i in 400:
		var key := SoundVariantPicker.shooter_key("SOL-SPREAD-%04d" % i)
		var color := SoundColorCache.color_of(key)
		counts[color] += 1
		stable = stable and SoundColorCache.color_of(key) == color
	var spread_ok := stable and SoundColorCache.color_of(0) == 0
	for count in counts:
		spread_ok = spread_ok and count >= 60 and count <= 140
	check(spread_ok, "SND-90: color por tirador: el mismo id da siempre el mismo color; 400 tiradores se reparten %s entre original, oscuro, brillante y hueco" % counts)
	# SND-91: en modo inmediato, el tirador oscuro suena con una copia con menos agudos y el brillante con
	# más; mismo largo; sin saturar; el original intacto; el mismo tirador reusa la copia; sin tirador o
	# con la perilla en 0, la grabación original.
	var definition := _signature_definition()
	definition.variants = [TestTones.shot(0)]
	var original: AudioStreamWAV = definition.variants[0]
	var original_bytes := original.data.duplicate()
	var service := _new_service(16)
	service.colors.synchronous = true
	var dark_id := _shooter_with_color(1)
	var bright_id := _shooter_with_color(2)
	var streams := {}
	var reports := {}
	for id in ["", dark_id, bright_id, dark_id]:
		var report := service.play_cue(definition, Vector3(20.0, 0.0, 0.0), {} if id.is_empty() else {"shooter": id})
		_drain(service, 0.2)
		streams[id + "#%d" % reports.size()] = service.voices.player(report.voice).stream if report.voice >= 0 else null
		reports[id + "#%d" % reports.size()] = report
		service.voices.stop_all()
	var plain: AudioStream = streams["#0"]
	var dark: AudioStream = streams[dark_id + "#1"]
	var bright: AudioStream = streams[bright_id + "#2"]
	var dark_again: AudioStream = streams[dark_id + "#3"]
	var base_b := _brightness(original)
	var dark_b := _brightness(dark) if dark != null else 0.0
	var bright_b := _brightness(bright) if bright != null else 0.0
	var peak_ok := dark != null and bright != null and SoundWavTools.peak(dark as AudioStreamWAV) <= 1.0 \
		and SoundWavTools.peak(bright as AudioStreamWAV) <= 1.0
	var length_ok := dark != null and absf(dark.get_length() - original.get_length()) < 0.001
	definition.shooter_signature = 0.0
	var off := service.play_cue(definition, Vector3(20.0, 0.0, 0.0), {"shooter": dark_id})
	_drain(service, 0.2)
	var off_stream := service.voices.player(off.voice).stream if off.voice >= 0 else null
	service.voices.stop_all()
	definition.shooter_signature = 1.0
	check(plain == original and dark != original and bright != original and dark_again == dark and dark_b < base_b * 0.97
			and bright_b > base_b * 1.03 and peak_ok and length_ok and original.data == original_bytes and off_stream == original
			and (reports[dark_id + "#1"] as SoundCueReport).colored and (reports[dark_id + "#1"] as SoundCueReport).signature_color == 1
			and service.colors.built == 2,
		"SND-91: color: sin tirador suena la original; el tirador oscuro con menos agudos (%.3f → %.3f) y el brillante con más (%.3f); mismo largo, sin saturar, la original intacta, la copia se reusa (%d copias hechas); perilla en 0: la original"
			% [base_b, dark_b, bright_b, service.colors.built])
	service.clear()
	service.queue_free()
	await tree.process_frame
	# SND-92: en el juego la copia se calcula en otro hilo: la primera vez suena la original y el pedido
	# cuesta poco en el hilo principal; cuando está lista, suena la copia. No gasta azar.
	var async_service := _new_service(16)
	var rng_before := async_service.picker.rng_state()
	var first := async_service.play_cue(definition, Vector3(20.0, 0.0, 0.0), {"shooter": dark_id})
	_drain(async_service, 0.2)
	var first_stream := async_service.voices.player(first.voice).stream if first.voice >= 0 else null
	var pending := async_service.colors.pending_count()
	var main_usec := async_service.colors.main_usec
	async_service.voices.stop_all()
	async_service.colors.flush()
	var second := async_service.play_cue(definition, Vector3(20.0, 0.0, 0.0), {"shooter": dark_id})
	_drain(async_service, 0.2)
	var second_stream := async_service.voices.player(second.voice).stream if second.voice >= 0 else null
	var anon_service := _new_service(16)
	anon_service.picker.reseed(async_service.picker.rng_seed())
	var anon_before := anon_service.picker.rng_state()
	check(first_stream == original and not first.colored and pending == 1 and second_stream != original and second.colored
			and main_usec < 2000 and rng_before == anon_before,
		"SND-92: en otro hilo: el primer disparo suena con la original (%s) mientras se calcula; el pedido costó %d µs en el hilo principal; luego suena la copia (%s, el cálculo tardó %.1f ms en el otro hilo)"
			% [first_stream == original, main_usec, second_stream != original, async_service.colors.last_build_usec / 1000.0])
	# SND-92b: grabaciones importadas comprimidas (QOA, lo que hace Godot por defecto) también se colorean:
	# se decodifican en el otro hilo. Con un WAV de 8 bits y otro comprimido de la biblioteca, si existe.
	var compressed: AudioStream = null
	if async_service.library != null:
		for candidate: SoundEventDefinition in async_service.library.definitions:
			for variant: AudioStream in candidate.variants:
				if variant is AudioStreamWAV and not SoundWavTools.editable(variant):
					compressed = variant
					break
			if compressed != null:
				break
	var compressed_ok := true
	var compressed_text := "sin grabación comprimida en la biblioteca (no se prueba)"
	if compressed != null:
		async_service.colors.colored(compressed, 1, 1.0)
		async_service.colors.flush()
		var tinted := async_service.colors.colored(compressed, 1, 1.0)
		compressed_ok = tinted != compressed and tinted is AudioStreamWAV and absf(tinted.get_length() - compressed.get_length()) < 0.05 			and _brightness(tinted) < _brightness(SoundWavTools.decode(compressed))
		compressed_text = "%s (%.2f s) → copia oscura de %.2f s" % [compressed.resource_path.get_file(), compressed.get_length(),
			tinted.get_length() if tinted != null else 0.0]
	check(compressed_ok, "SND-92b: grabación comprimida: %s" % compressed_text)
	async_service.clear()
	async_service.queue_free()
	anon_service.queue_free()
	await tree.process_frame


## SND-93 y SND-94: el robo de una voz la apaga con un fundido propio de 40 ms, sin demorar el sonido nuevo.
func _check_steal_fade() -> void:
	var service := _new_service(2, SoundMixSettings.new())
	var pool := service.voices
	var long_stream := _long_stream(3.0)
	var weak := pool.request(long_stream, Vector3(10, 0, 0), &"Master", -6.0, 1.0, 0, 10.0, 0, 0, null)
	pool.request(long_stream, Vector3(12, 0, 0), &"Master", -6.0, 1.0, 0, 20.0, 0, 0, null)
	var weak_player := pool.player(weak)
	pool.clock_offset_ms += 500
	var strong := pool.request(TestTones.shot(0), Vector3(5, 0, 0), &"Master", -3.0, 1.0, 0, 90.0, 0, 0, null)
	var swapped := strong == weak and pool.player(strong) != weak_player and pool.player(strong).stream == TestTones.shot(0)
	var started := pool.releasing_count() == 1 and pool.steal_fades == 1 and weak_player.stream == long_stream
	pool.clock_offset_ms += 20
	pool.update_fades()
	var mid_db := weak_player.volume_db
	var halfway := mid_db < -6.0 - 4.0 and mid_db > -6.0 - 12.0
	pool.clock_offset_ms += 25
	pool.update_fades()
	var done := pool.releasing_count() == 0 and pool.player(strong).stream == TestTones.shot(0) and pool.is_active(strong)
	check(swapped and started and halfway and done,
		"SND-93: robo con fundido propio: el sonido nuevo suena enseguida en la misma voz (%s); el robado se apaga en una reserva (a los 20 ms en %.1f dB, partió de −6) y a los 45 ms la reserva queda libre (%s)"
			% [swapped, mid_db, done])
	# SND-94: más robos seguidos que reservas: los que sobran usan el corte de Godot; con 0 ms, siempre.
	service.clear()
	var big := _new_service(4, SoundMixSettings.new())
	var bp := big.voices
	for i in 4:
		bp.request(long_stream, Vector3(i, 0, 0), &"Master", -6.0, 1.0, 0, 10.0 + i, 0, 0, null)
	bp.clock_offset_ms += 500
	var played := 0
	for i in VoicePool.STEAL_SPARES + 3:
		# Cada pedido supera al anterior por más que el margen de robo: siempre roba.
		if bp.request(long_stream, Vector3(i, 0, 3), &"Master", -6.0, 1.0, 0, 30.0 + 20.0 * i, 0, 0, null) >= 0:
			played += 1
	var fades := bp.steal_fades
	var misses := bp.steal_fade_misses
	bp.clock_offset_ms += 50
	bp.update_fades()
	var released := bp.releasing_count() == 0
	bp.steal_fade_ms = 0
	bp.clock_offset_ms += 500
	bp.request(long_stream, Vector3(9, 0, 9), &"Master", -6.0, 1.0, 0, 99.0, 0, 0, null)
	check(played == VoicePool.STEAL_SPARES + 3 and fades == VoicePool.STEAL_SPARES and misses == 3 and released
			and bp.steal_fades == fades and bp.releasing_count() == 0,
		"SND-94: %d robos seguidos con %d reservas: suenan todos, %d con fundido propio y %d con el corte de Godot; con 0 ms no usa reservas"
			% [played, VoicePool.STEAL_SPARES, fades, misses])
	big.clear()
	big.queue_free()
	service.queue_free()
	await tree.process_frame


## SND-95 y SND-96: los fundidos usan la hora de las voces, que se congela con el juego en pausa y se
## estira con la cámara lenta.
func _check_paused_fades() -> void:
	var service := _new_service(32, SoundMixSettings.new())
	var definition := _burst_definition()
	var at := Vector3(30.0, 0.0, 0.0)
	var first := service.play_cue(definition, at, {"shooter": "SOL-PAUSE-0001"})
	_step_both(service, 0.1)
	service.play_cue(definition, at, {"shooter": "SOL-PAUSE-0001"})
	_step_both(service, 0.1)
	var tails := _tail_voices(first)
	var fading := tails.size() > 0 and service.voices.is_fading(tails[0])
	_step_both(service, 0.0)
	var pool := service.voices
	pool.set_paused_clock(true)
	pool.update_fades()
	var db_before := pool.player(tails[0]).volume_db if fading else 0.0
	var paused_now := pool.now_ms()
	OS.delay_msec(80)
	pool.update_fades()
	var frozen := pool.now_ms() == paused_now and pool.is_fading(tails[0]) and pool.player(tails[0]).volume_db == db_before \
		and pool.is_active(tails[0])
	pool.set_paused_clock(false)
	var resumed := absi(pool.now_ms() - paused_now) <= 2
	OS.delay_msec(60)
	pool.update_fades()
	var finished := not pool.is_fading(tails[0]) and not pool.is_active(tails[0])
	check(fading and frozen and resumed and finished,
		"SND-95: juego en pausa: la hora de las voces se congela (%s): el fundido de la ráfaga no avanza en 80 ms reales de pausa ni libera la voz; al seguir arranca donde estaba (%s) y termina (%s)"
			% [frozen, resumed, finished])
	# La pausa real del árbol: la hora de las voces se congela y Godot pone en pausa los reproductores.
	service.clear()
	var playing := pool.request(_long_stream(3.0), Vector3(5, 0, 0), &"Master", -6.0, 1.0, 0, 50.0, 0, 0, null)
	tree.paused = true
	await tree.process_frame
	var tree_paused := pool.is_clock_paused()
	var player_paused := pool.player(playing).stream_paused
	var at_pause := pool.now_ms()
	OS.delay_msec(40)
	var still := pool.now_ms() == at_pause
	tree.paused = false
	await tree.process_frame
	var unpaused := not pool.is_clock_paused() and not pool.player(playing).stream_paused
	# SND-96: cámara lenta en «seguir» (voces a la mitad de velocidad): el fundido de 45 ms del reloj del
	# sonido dura 90 ms reales; si cambia la velocidad a mitad del fundido, se estira sin saltar.
	pool.set_time_pitch(0.5)
	var slow := service.play_cue(definition, at, {"shooter": "SOL-PAUSE-0002"})
	_step_both(service, 0.1)
	var slow_second := service.play_cue(definition, at, {"shooter": "SOL-PAUSE-0002"})
	_step_both(service, 0.1)
	var slow_tails := _tail_voices(slow)
	var slow_ms := pool._fade_ms[slow_tails[0]] if slow_tails.size() > 0 else 0
	pool.set_time_pitch(1.0)
	var back_ms := pool._fade_ms[slow_tails[0]] if slow_tails.size() > 0 else 0
	# Que Godot pause el reproductor (`stream_paused`) solo se anota: con el controlador Dummy no se
	# puede comprobar que deje de sonar; se juzga escuchando.
	check(tree_paused and still and unpaused and slow_second.cut_tails > 0 and absi(slow_ms - 90) <= 1 and absi(back_ms - 45) <= 1,
		"SND-96: pausa del árbol: hora de las voces congelada (%s), stream_paused del reproductor %s (informativo), sigue al quitar la pausa (%s); cámara lenta a la mitad: el fundido de 45 ms dura %d ms reales y al volver a velocidad normal %d ms"
			% [tree_paused and still, player_paused, unpaused, slow_ms, back_ms])
	service.clear()
	service.queue_free()
	await tree.process_frame

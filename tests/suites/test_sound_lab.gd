extends TestSuite

## JUG-196 (S-1e): el laboratorio de sonido abre, dispara una ficha, informa demora y capas, silencia y
## cierra sin dejar sonidos ni avisos. Headless usa el controlador de audio Dummy: se comprueba la lógica
## y la interfaz, no lo que se oye.

const SCENE_PATH: String = "res://content/maps/labs/lab_sound.tscn"
const DELAY_TOLERANCE_S: float = 0.01


func run() -> void:
	check(ResourceLoader.exists(SCENE_PATH), "existe la escena del laboratorio de sonido (el menú DEV la habilita)")
	var scene := load(SCENE_PATH) as PackedScene
	check(scene != null, "la escena del laboratorio carga")
	if scene == null:
		return
	var lab := scene.instantiate() as SoundLab
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	var controller := lab.controller
	var hud := lab.hud
	var sound := lab.sound

	# Interfaz: tema compartido y controles principales a la vista.
	var root := hud.get_node("Root") as Control
	check(root.theme == DevTheme.shared(), "la interfaz usa el tema compartido DevTheme")
	for node_name: String in ["FireButton", "BurstButton", "FirefightButton", "MuteButton", "EntryList", "ListeningMap",
			"DistanceSlider", "EnvironmentList", "HeardPanel", "VoicesPanel", "StatusBar"]:
		var control := hud.find_child(node_name, true, false) as Control
		check(control != null and control.is_visible_in_tree(), "se ve %s" % node_name)
	var empty := hud.find_child("HeardEmpty", true, false) as Label
	check(empty != null and empty.visible and not empty.text.is_empty(), "antes de disparar, «Lo que se oyó» explica qué hacer")

	# Lista: explosiones, armas y fichas sueltas.
	var kinds := {}
	for entry in controller.entries():
		kinds[entry.kind] = true
	# JUG-251: y el grupo de vehículos y otras fuentes (descubiertas en las definiciones).
	check(kinds.size() == 4, "la lista tiene explosiones, armas, vehículos y otras fuentes, y fichas sueltas")
	check(controller.find_entry("explosion:rgd5") != null and controller.find_entry("weapon:rifle_provisional") != null,
		"están la granada RGD-5 y el fusil")

	# Fuente a 343 m adelante: la explosión llega en 1 s.
	controller.place_relative(343.0, 0.0)
	var relative := controller.source_relative()
	check(absf(relative.x - 343.0) < 0.5 and absf(relative.y) < 0.01, "la fuente queda a 343 m adelante (%.1f m, %.3f rad)" % [relative.x, relative.y])
	hud.select_entry("explosion:rgd5")
	hud.fire_once()
	var shot := controller.last_shot
	check(shot != null and shot.entry.id == "explosion:rgd5" and shot.reports.size() == 1,
		"disparar la granada programa un sonido (%d)" % (shot.reports.size() if shot != null else -1))
	if shot == null or shot.reports.is_empty():
		lab.queue_free()
		await tree.process_frame
		return
	var report := shot.reports[0]
	check(absf(report.delay - 1.0) < DELAY_TOLERANCE_S, "demora de 1,0 s a 343 m (%.3f s)" % report.delay)
	check(report.outcome == SoundCueReport.Outcome.PENDING, "recién disparada está en camino")
	# JUG-206: se espera hasta que llegue (con tope): el reloj avanza con el tiempo real de cada cuadro,
	# así que una cantidad fija de cuadros dependía de la velocidad de la máquina.
	for i in 600:
		await tree.process_frame
		if report.outcome != SoundCueReport.Outcome.PENDING:
			break
	await tree.process_frame
	check(report.outcome == SoundCueReport.Outcome.PLAYED and report.layers.has("main"),
		"al llegar suena con su capa principal (%s, capas %s)" % [report.outcome_text(), report.layers])
	check(report.band == SoundPropagation.band_for(report.tone_distance, sound.settings.band_edges_m) and report.band >= 2,
		"a 343 m cae en una banda lejana (banda %d)" % report.band)
	var delay_label := hud.find_child("Fact_delay", true, false) as Label
	check(delay_label != null and delay_label.text == "1,00 s", "«Lo que se oyó» muestra la demora (%s)" % (delay_label.text if delay_label else "?"))
	var chip := hud.find_child("HeardChip", true, false) as Label
	check(chip != null and chip.visible and chip.text == "sonó", "el resultado dice «sonó» (%s)" % (chip.text if chip else "?"))

	# Fusil a 150 m con la bala pasando al lado: el crack llega antes que el estampido.
	controller.place_relative(150.0, PI * 0.5)
	controller.aim = SoundLabController.Aim.PAST_LISTENER
	var rifle := controller.trigger(controller.find_entry("weapon:rifle_provisional"))
	var crack: SoundCueReport = null
	var bang: SoundCueReport = null
	for item in rifle.reports:
		if item.event_id == rifle.crack_id:
			crack = item
		elif item.event_id == rifle.shot_id and item.material.is_empty():
			bang = item
	check(crack != null and bang != null and crack.delay < bang.delay,
		"fusil a 150 m: el crack llega antes que el estampido (%s / %s)" % [
			"%.3f" % crack.delay if crack else "sin crack", "%.3f" % bang.delay if bang else "sin estampido"])
	# Hacia otro lado: sin crack.
	controller.aim = SoundLabController.Aim.AWAY
	var away := controller.trigger(controller.find_entry("weapon:rifle_provisional"))
	var away_crack := away.reports.any(func(item: SoundCueReport) -> bool: return item.event_id == away.crack_id)
	check(not away_crack, "tirando hacia otro lado no hay crack")

	# JUG-197 (S-4): la granada dentro de la casa: el sonido sabe que está adentro y el panel lo dice.
	controller.place_source(SoundLab.HOUSE_CENTER)
	var indoor := controller.trigger(controller.find_entry("explosion:rgd5"))
	var indoor_report: SoundCueReport = null
	for item in indoor.reports:
		if item.inside and indoor_report == null:
			indoor_report = item
	for i in 3:
		await tree.process_frame
	var notes := hud.find_child("HeardNotes", true, false) as Label
	check(indoor_report != null and notes != null and notes.text.contains("Dentro de un edificio"),
		"granada dentro de la casa del laboratorio: %s; el panel lo dice (%s)" % [
			indoor_report.occlusion_text() if indoor_report else "no se marcó adentro", notes.text.replace("\n", " / ") if notes else "?"])
	controller.place_relative(150.0, PI * 0.5)

	# JUG-206: escuchar una grabación sin guardarla, por la misma tubería, desde tres lugares.
	await _check_audition(lab)

	# Entorno y silencio.
	controller.set_environment(SoundMixer.EchoSpace.TOWN)
	check(sound.environment == SoundMixer.EchoSpace.TOWN, "el entorno cambia a pueblo")
	hud.set_muted(true)
	var master := AudioServer.get_bus_index(SoundMixer.MASTER)
	check(AudioServer.is_bus_mute(master), "«Silenciar» apaga la salida")

	# Ráfaga y tiroteo de prueba: corren y se paran.
	hud.toggle_burst()
	check(controller.is_running(), "la ráfaga arranca")
	for i in 10:
		await tree.process_frame
	hud.toggle_firefight()
	for i in 30:
		await tree.process_frame
	check(controller.is_firefight() and controller.last_shot.firefight_shots > 0, "el tiroteo de prueba dispara (%d)" % controller.last_shot.firefight_shots)
	check(controller.active_voices() <= controller.voice_capacity(), "las voces no pasan el límite (%d de %d)" % [controller.active_voices(), controller.voice_capacity()])
	hud.toggle_firefight()
	check(not controller.is_running(), "el tiroteo se para")

	# Revisar: el validador corre y muestra el resumen.
	var summary := hud.find_child("CheckSummary", true, false) as HBoxContainer
	check(summary != null and summary.get_child_count() == 3, "la página Revisar muestra errores, avisos y origen desconocido")

	# Cerrar: sin sonidos pendientes ni voces, y el silencio vuelve.
	controller.close()
	check(sound.pending_count() == 0 and controller.active_voices() == 0,
		"al cerrar no quedan sonidos pendientes ni voces (%d, %d)" % [sound.pending_count(), controller.active_voices()])
	check(not AudioServer.is_bus_mute(master), "al cerrar se devuelve el sonido")
	lab.queue_free()
	await tree.process_frame
	await tree.process_frame
	check(tree.root.get_child_count() == 0, "el laboratorio se libera sin dejar nodos (%d)" % tree.root.get_child_count())


## JUG-206: `audition_clip` suena por SoundService con la demora de la distancia, en campo abierto, con la
## fuente adentro de la casa (oclusión de interior) y con la casa en el medio (`evaluate_between`); no
## escribe archivos y no deja la ficha temporal registrada.
func _check_audition(lab: SoundLab) -> void:
	var controller := lab.controller
	var sound := lab.sound
	var hud := lab.hud
	var assets_before := _snapshot_files("res://assets/sound")
	var entries_before := controller.entries().size()
	var library_before := sound.library.definitions.size() if sound.library != null else 0
	sound.clear()
	sound.set_environment(SoundMixer.EchoSpace.FIELD)
	var clip := _test_clip()
	var real_listener := controller.listener_point()

	# Campo abierto a 343 m: llega en 1 s, sin paredes ni casas.
	controller.audition_definition = null
	var base := controller.audition_base()
	controller.audition_clip(clip, &"main", 343.0, &"open")
	var shot := controller.last_shot
	var report: SoundCueReport = shot.reports[0] if shot != null and shot.entry.id == SoundLabController.AUDITION_ENTRY_ID and shot.reports.size() == 1 else null
	check(report != null, "escuchar sin guardar programa un sonido por SoundService (%d)" % (shot.reports.size() if shot != null else -1))
	if report == null:
		return
	var temp := shot.entry.definition
	check(temp != base and temp.variants.size() == 1 and absf(temp.variants[0].get_length() - clip.duration()) < 0.01,
		"usa una copia de la ficha con la grabación como única principal (%d, %.3f s)" % [temp.variants.size(), temp.variants[0].get_length()])
	check(absf(report.ground_distance - 343.0) < 0.5 and absf(report.delay - 343.0 / SoundPropagation.SPEED_OF_SOUND) < DELAY_TOLERANCE_S,
		"campo abierto a 343 m: demora distancia/343 (%.1f m, %.3f s)" % [report.ground_distance, report.delay])
	check(not report.inside and report.blocked_walls == 0 and not report.detour, "campo abierto: sin paredes ni casas en el medio")
	controller.audition_clip(clip, &"main", 100.0, &"open")
	var near := controller.last_shot.reports[0]
	for i in 60:
		await tree.process_frame
		if near.outcome != SoundCueReport.Outcome.PENDING:
			break
	check(near.outcome == SoundCueReport.Outcome.PLAYED and near.layers.has("main"),
		"a 100 m suena al llegar con su capa principal (%s, %s)" % [near.outcome_text(), near.layers])
	await tree.process_frame
	var title := hud.find_child("HeardTitle", true, false) as Label
	var notes := hud.find_child("HeardNotes", true, false) as Label
	check(title != null and title.text.begins_with("Escuchar:") and notes != null and notes.text.contains("Capas que sonaron"),
		"«Lo que se oyó» muestra la escucha y sus capas (%s / %s)" % [title.text if title else "?", notes.text.replace("\n", " / ") if notes else "?"])

	# Adentro de la casa a 60 m: oclusión de interior (paredes), demora 60/343, el oído vuelve a su lugar.
	controller.audition_clip(clip, &"main", 60.0, &"indoor")
	var indoor := controller.last_shot.reports[0]
	check(controller.last_shot.audition_place == &"indoor" and indoor.inside and indoor.walls > 0 and indoor.muffled,
		"adentro de la casa: el sonido sabe que está adentro y suena apagado (%s)" % indoor.occlusion_text())
	check(absf(indoor.ground_distance - 60.0) < 0.5 and absf(indoor.delay - 60.0 / SoundPropagation.SPEED_OF_SOUND) < DELAY_TOLERANCE_S,
		"adentro a 60 m: demora distancia/343 (%.1f m, %.3f s)" % [indoor.ground_distance, indoor.delay])
	check(sound.listener.ground_point.distance_to(real_listener) < 0.01 and indoor.listener_point.distance_to(real_listener) > 1.0,
		"el punto de escucha real no cambia (solo se calculó desde el oído armado)")

	# Con la casa en el medio a 80 m: las casas entre la fuente y el oído (evaluate_between).
	var between_before := sound.occlusion.between_evaluations
	controller.audition_clip(clip, &"main", 80.0, &"behind_houses")
	var behind := controller.last_shot.reports[0]
	check(not behind.inside and sound.occlusion.between_evaluations > between_before and (behind.blocked_walls > 0 or behind.detour),
		"con la casa en el medio: se miran las casas entre fuente y oído (%d paredes, rodeo: %s)" % [behind.blocked_walls, behind.detour])
	check(absf(behind.ground_distance - 80.0) < 0.5, "con la casa en el medio a 80 m (%.1f m)" % behind.ground_distance)
	controller.audition_clip(clip, &"main", 5.0, &"behind_houses")
	check(controller.last_shot.audition_distance > 5.0 and not controller.last_shot.audition_note.is_empty(),
		"muy cerca para poner la casa en el medio: alarga la distancia y lo explica (%.1f m)" % controller.last_shot.audition_distance)

	# La capa cola: la grabación suena como cola grabada.
	controller.audition_clip(clip, &"tail", 40.0, &"open")
	var tail := controller.last_shot.reports[0]
	var tail_def := controller.last_shot.entry.definition
	check(tail_def.tail_variants.size() == 1 and tail_def.has_recorded_tail() and not tail_def.variants.is_empty(),
		"capa cola: la grabación es la única cola (y hay principal para que suene)")
	for i in 30:
		await tree.process_frame
		if tail.outcome != SoundCueReport.Outcome.PENDING:
			break
	check(tail.layers.has("tail_rec"), "capa cola: suena como cola grabada (%s)" % tail.layers)

	# Nada guardado ni registrado.
	var registered := false
	for entry in controller.entries():
		registered = registered or entry.id == SoundLabController.AUDITION_ENTRY_ID or entry.definition == temp
	for definition: SoundEventDefinition in sound.explosion_definitions.values():
		registered = registered or definition == temp
	if sound.library != null:
		registered = registered or sound.library.definitions.has(temp)
	check(not registered and controller.entries().size() == entries_before
		and (sound.library.definitions.size() if sound.library != null else 0) == library_before,
		"la ficha temporal no queda registrada en ningún lado")
	check(temp.resource_path.is_empty() and _snapshot_files("res://assets/sound") == assets_before,
		"escuchar no escribe nada en disco (assets/sound igual)")
	sound.clear()


## Un golpe de prueba de 0,4 s.
static func _test_clip() -> SoundClip:
	var values := PackedFloat32Array()
	values.resize(19200)
	for i in values.size():
		var t := float(i) / 48000.0
		values[i] = sin(TAU * 90.0 * t) * exp(-t / 0.08) * 0.8
	return SoundClip.from_channels([values], 48000)


func _snapshot_files(dir: String) -> Dictionary:
	var out := {}
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file in DirAccess.get_files_at(dir):
		out[dir.path_join(file)] = FileAccess.get_modified_time(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.merge(_snapshot_files(dir.path_join(sub)))
	return out

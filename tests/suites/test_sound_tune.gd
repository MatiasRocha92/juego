extends TestSuite

## JUG-199: laboratorio de sonido, página «Ajustar» y fuego indirecto.
## - SoundWavTools: recortar silencio, suavizar, igualar, fundido, mono; Ogg/MP3 no se editan.
## - Mortero con el disparo de la pieza, el silbido, la explosión y los escombros, en ese orden; vuelo
##   real, «sin esperar» y al instante; cuenta regresiva.
## - Crear ficha con una grabación, perillas en vivo (se oyen al volver a disparar), guardar, deshacer;
##   reemplazar, agregar, quitar y ajustar archivos sin borrar nada; origen.cfg; Revisar al día.
## - JUG-201: Ogg y MP3 a WAV (largo, canales, origen, deshacer); versiones guardadas (10 en _versiones,
##   las viejas en _quitados, volver a cualquiera); «Deshacer» de archivos desde otra sesión; perilla
##   «Variación de volumen» si la ficha la tiene; andanada completa del Grad y línea de tiempo agrupada.
## Todo se escribe en `user://jug199_tune/` (nunca en assets/sound). Headless usa el controlador Dummy.

const SCENE_PATH: String = "res://content/maps/labs/lab_sound.tscn"
const ROOT: String = "user://jug199_tune"
const TOLERANCE_S: float = 0.05
const FIXTURES: String = "res://tests/fixtures/sound"

var _sound: SoundService


func run() -> void:
	_wipe(ROOT)
	DirAccess.make_dir_recursive_absolute(ROOT.path_join("src"))
	var assets_before := _count_files("res://assets/sound")
	_check_wav_tools()
	var sources := _make_sources()

	var lab := (load(SCENE_PATH) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = ROOT.path_join("sound")
	tree.root.add_child(lab)
	_sound = lab.sound
	for i in 3:
		await tree.process_frame
	var controller := lab.controller
	var hud := lab.hud
	var tuning := hud.tuning
	var page := hud.find_child("TunePage", true, false) as SoundTunePage
	check(page != null, "existe la página Ajustar")
	check(tuning.writer.root == ROOT.path_join("sound"), "el escritor usa la carpeta de la prueba (%s)" % tuning.writer.root)

	# --- Fuego indirecto sin ficha (sonidos de prueba) ---
	var mortar := controller.find_entry("explosion:mortar_82")
	check(SoundLabController.flies(mortar) and not SoundLabController.flies(controller.find_entry("explosion:rgd5")),
		"el mortero vuela; la granada no")
	hud.select_entry("explosion:mortar_82")
	var flight_box := hud.find_child("FlightBox", true, false) as Control
	check(flight_box != null and flight_box.is_visible_in_tree(), "con el mortero elegido se ve «Cómo llega»")
	controller.place_relative(100.0, 0.0)
	controller.arrival = SoundLabController.Arrival.REAL
	var real := controller.trigger(mortar)
	var launch_real := _layer_report(real, "disparo lejano")
	check(is_equal_approx(real.impact_in, 6.0) and is_equal_approx(real.battery_distance, 800.0),
		"vuelo real: cae a los 6 s con la pieza a 800 m (%.2f s, %.0f m)" % [real.impact_in, real.battery_distance])
	check(launch_real != null and absf(launch_real.delay - 900.0 / 343.0) < 0.02,
		"el disparo lejano llega a los %.2f s (pieza a 900 m del punto de escucha)" % (launch_real.delay if launch_real else -1.0))
	for i in 30:
		await tree.process_frame
	var left := controller.seconds_to_impact(real)
	var chip := hud.find_child("HeardChip", true, false) as Label
	check(left > 5.0 and left < 5.8 and chip.text.begins_with("cae en"), "cuenta regresiva: %s (faltan %.2f s)" % [chip.text, left])
	controller.cancel_incoming()

	controller.arrival = SoundLabController.Arrival.QUICK
	var quick := controller.trigger(mortar)
	check(is_equal_approx(quick.impact_in, SoundLabController.QUICK_FLIGHT_S), "sin esperar: vuelo de %.1f s" % quick.impact_in)
	await _wait_until(func() -> bool: return quick.exploded and _layer_report(quick, "escombros") != null \
		and _layer_report(quick, "escombros").outcome != SoundCueReport.Outcome.PENDING, 8.0)
	var times := {}
	for layer: String in ["disparo lejano", "silbido", "explosión", "escombros"]:
		var report := _layer_report(quick, layer)
		times[layer] = (report.scheduled_at - quick.fired_at + report.delay) if report != null else -1.0
	check(float(times["disparo lejano"]) > 0.0 and float(times["disparo lejano"]) < float(times["silbido"])
		and float(times["silbido"]) < float(times["explosión"]) and float(times["explosión"]) < float(times["escombros"]),
		"orden de llegada: disparo lejano %.2f s → silbido %.2f s → explosión %.2f s → escombros %.2f s" % [
			times["disparo lejano"], times["silbido"], times["explosión"], times["escombros"]])
	check(absf(float(times["explosión"]) - (quick.impact_in + 100.0 / 343.0)) < TOLERANCE_S,
		"la explosión llega al caer + distancia / 343 (%.3f s)" % times["explosión"])
	check(absf(float(times["silbido"]) + TestTones.WHISTLE_SECONDS - float(times["explosión"])) < TOLERANCE_S,
		"el silbido termina cuando llega la explosión")
	await tree.process_frame
	var timeline := hud.find_child("Timeline", true, false) as SoundArrivalTimeline
	var labels := timeline.marks.map(func(mark: Dictionary) -> String: return str(mark["label"]))
	check(labels.has("disparo lejano") and labels.has("silbido") and labels.has("explosión") and labels.has("escombros"),
		"la línea de tiempo muestra cada capa (%s)" % ", ".join(labels))

	controller.arrival = SoundLabController.Arrival.INSTANT
	var instant := controller.trigger(mortar)
	check(instant.impact_in < 0.0 and _layer_report(instant, "explosión") != null and _layer_report(instant, "disparo lejano") == null,
		"«solo la explosión»: explota al instante, sin disparo lejano")
	controller.arrival = SoundLabController.Arrival.QUICK
	await _check_salvo(controller, hud)

	# --- Página Ajustar sin ficha: crear una con su grabación ---
	hud.open_page("tune")
	await tree.process_frame
	check(tuning.definition_for(mortar) == null and tuning.can_create(mortar), "el mortero todavía no tiene ficha y se puede crear")
	var create := page.find_child("CreateDefinitionButton", true, false) as Button
	check(create != null and create.is_visible_in_tree(), "se ve «Crear ficha con una grabación…»")
	check(not tuning.can_create(controller.find_entry("cue:test_crack")), "al crack de prueba general no se le crea ficha")
	# El botón abre el diálogo de archivos; la prueba elige el archivo en su lugar.
	create.pressed.emit()
	var file_dialog := page.find_child("FileDialog", true, false) as FileDialog
	check(file_dialog != null and file_dialog.access == FileDialog.ACCESS_FILESYSTEM, "«Crear ficha…» abre el diálogo de archivos de la computadora")
	if file_dialog != null:
		file_dialog.hide()
	page.file_chosen(sources["boom_a"])
	var dialog := page.origin_dialog()
	check(dialog.visible, "elegido el archivo, pregunta de dónde sale")
	(dialog.find_child("OriginSource", true, false) as LineEdit).text = "Grabación de prueba"
	(dialog.find_child("OriginAuthor", true, false) as LineEdit).text = "Laboratorio"
	(dialog.find_child("OriginLicense", true, false) as OptionButton).select(1)
	page.origin_confirmed()
	dialog.hide()
	var definition := tuning.definition_for(mortar)
	var folder := ROOT.path_join("sound/explosions/mortar_82")
	check(definition != null and FileAccess.file_exists(folder.path_join("mortar_82.tres"))
		and FileAccess.file_exists(folder.path_join("main/main_01.wav")), "ficha creada con main/main_01.wav")
	check(controller.uses_recordings(mortar), "el mortero ya suena con la grabación")
	var origin := ConfigFile.new()
	origin.load(folder.path_join("origen.cfg"))
	check(str(origin.get_value("main/main_01.wav", "licencia", "")) == "propia"
		and str(origin.get_value("main/main_01.wav", "origen", "")).contains("Laboratorio"), "origen.cfg anotado (fuente, autor, licencia)")
	check(controller.validate().errors.is_empty(), "el validador no encuentra errores")
	for node_name: String in ["Knob_volume_db", "Knob_launch_volume_db", "Knob_whistle_range_m", "Knob_debris_range_m",
			"Layer_main", "Layer_launch", "Layer_whistle", "Layer_debris", "SaveButton", "UndoFilesButton"]:
		check(page.find_child(node_name, true, false) != null, "la página muestra %s" % node_name)

	# --- Disparo lejano propio con origen desconocido; Revisar se pone al día ---
	var launch_path := tuning.add_file(definition, SoundEventDefinition.LAYER_LAUNCH, sources["launch"],
		{"fuente": "video", "autor": "", "licencia": "desconocido"})
	check(launch_path.ends_with("launch/launch_01.wav") and definition.launch_variants.size() == 1, "agregado launch/launch_01.wav")
	hud.open_page("check")
	await tree.process_frame
	var unknown_chip := (hud.find_child("CheckSummary", true, false) as HBoxContainer).get_child(2) as Label
	check(unknown_chip.text == "Origen desconocido: 1", "Revisar se pone al día (%s)" % unknown_chip.text)
	hud.open_page("tune")

	# --- Perillas en vivo ---
	var before := controller.trigger(mortar)
	var base_launch := _layer_report(before, "disparo lejano")
	check(base_launch != null and base_launch.event_id == "mortar_82_launch", "el disparo lejano usa la grabación de la ficha (%s)" % (base_launch.event_id if base_launch else "?"))
	# El disparo lejano ya se programó: la perilla vale para el próximo. El volumen, después de que cayó.
	page.set_knob("launch_volume_db", definition.launch_volume_db - 12.0)
	await _wait_until(func() -> bool: return before.exploded, 6.0)
	var base_boom := _layer_report(before, "explosión")
	page.set_knob("volume_db", definition.volume_db + 6.0)
	var after := controller.trigger(mortar)
	await _wait_until(func() -> bool: return after.exploded, 6.0)
	var new_launch := _layer_report(after, "disparo lejano")
	var new_boom := _layer_report(after, "explosión")
	check(base_launch != null and new_launch != null and absf(new_launch.gain_db - base_launch.gain_db + 12.0) < 0.01,
		"la perilla del disparo lejano se oye al volver a disparar (%.2f → %.2f dB)" % [base_launch.gain_db if base_launch else 0.0, new_launch.gain_db if new_launch else 0.0])
	check(base_boom != null and new_boom != null and absf(new_boom.gain_db - base_boom.gain_db - 6.0) < 0.01,
		"la perilla de volumen se oye al volver a disparar (+6 dB)")
	var status := page.find_child("TuneStatus", true, false) as Label
	var save_button := page.find_child("SaveButton", true, false) as Button
	check(tuning.is_dirty(definition) and status.text == "cambios sin guardar" and not save_button.disabled, "avisa «cambios sin guardar»")

	# Salir con cambios sin guardar pregunta antes.
	hud.exit_to_menu()
	var exit_dialog := hud.find_child("ExitDialog", true, false) as ConfirmationDialog
	check(exit_dialog != null and exit_dialog.visible and is_instance_valid(lab) and lab.is_inside_tree(),
		"salir con cambios sin guardar pregunta antes y no sale")
	if exit_dialog != null:
		exit_dialog.hide()

	# --- Guardar, deshacer y versiones guardadas (JUG-201) ---
	var old_volume := definition.volume_db - 6.0
	var saved_volume := definition.volume_db
	page.save()
	var on_disk := ResourceLoader.load(definition.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SoundEventDefinition
	check(on_disk != null and is_equal_approx(on_disk.volume_db, saved_volume), "«Guardar ficha» escribe el .tres (%.1f dB)" % (on_disk.volume_db if on_disk else -99.0))
	var versions := tuning.versions(definition)
	check(versions.size() == 1 and not FileAccess.file_exists(definition.resource_path + ".bak")
		and FileAccess.file_exists(folder.path_join("_versiones/.gdignore")),
		"antes de guardar dejó la versión anterior en _versiones (con .gdignore), sin .bak (%d)" % versions.size())
	check(versions.size() == 1 and str(versions[0]["summary"]).contains("Volumen") and str(versions[0]["date"]).contains("/"),
		"la versión dice su fecha y qué cambia (%s · %s)" % [versions[0]["date"] if not versions.is_empty() else "?", versions[0]["summary"] if not versions.is_empty() else "?"])
	check(status.text == "guardada" and save_button.disabled, "después de guardar dice «guardada»")
	var versions_box := page.find_child("VersionsBox", true, false) as FoldableContainer
	check(versions_box != null and versions_box.title.ends_with("1") and versions_box.find_child("Restore", true, false) != null,
		"«Versiones guardadas» muestra la lista con «Volver a esta» (%s)" % (versions_box.title if versions_box else "?"))
	page.set_knob("volume_db", saved_volume + 3.0)
	await tree.process_frame
	var restore_button := page.find_child("VersionsBox", true, false).find_child("Restore", true, false) as Button
	check(restore_button != null and restore_button.disabled, "con cambios sin guardar no se puede volver a una versión")
	page.revert()
	check(is_equal_approx(definition.volume_db, saved_volume) and not tuning.is_dirty(definition), "«Deshacer cambios» vuelve a lo guardado")
	page.restore_version(str(versions[0]["path"]))
	on_disk = ResourceLoader.load(definition.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SoundEventDefinition
	check(is_equal_approx(definition.volume_db, old_volume) and on_disk != null and is_equal_approx(on_disk.volume_db, old_volume),
		"«Volver a esta» devuelve la ficha de antes de guardar (%.1f dB)" % definition.volume_db)
	versions = tuning.versions(definition)
	check(versions.size() == 2, "la ficha que había quedó guardada como versión (%d)" % versions.size())
	page.restore_version(str(versions[0]["path"]))
	check(is_equal_approx(definition.volume_db, saved_volume), "volver a la más nueva rehace lo guardado")
	# Doce guardados: quedan 10 versiones y las más viejas pasan a _quitados (nada se borra).
	for i in 12:
		page.set_knob("priority", 10.0 + i)
		page.save()
	var kept := tuning.writer.version_files(definition)
	var moved_versions := DirAccess.get_files_at(folder.path_join("_quitados/_versiones")) if DirAccess.dir_exists_absolute(folder.path_join("_quitados/_versiones")) else PackedStringArray()
	check(kept.size() == SoundLibraryWriter.MAX_VERSIONS and moved_versions.size() == 5,
		"doce guardados más: %d versiones en _versiones y %d en _quitados/_versiones" % [kept.size(), moved_versions.size()])
	page.set_knob("priority", 50.0)
	page.save()

	# --- Variación de volumen (perilla de JUG-201; el campo lo agrega ingeniero-audio) ---
	if "volume_variation_db" in definition:
		check(page.find_child("Knob_volume_variation_db", true, false) != null, "la página muestra «Variación de volumen»")
		page.set_knob("volume_variation_db", 2.5)
		check(is_equal_approx(float(definition.get("volume_variation_db")), 2.5) and tuning.is_dirty(definition)
			and SoundTunePage.knob_text("volume_variation_db", 2.5) == "± 2,5 dB", "la perilla cambia la ficha en vivo (± 2,5 dB)")
		page.save()
		on_disk = ResourceLoader.load(definition.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SoundEventDefinition
		check(on_disk != null and is_equal_approx(float(on_disk.get("volume_variation_db")), 2.5), "«Guardar ficha» guarda la variación de volumen")
	else:
		check(page.find_child("Knob_volume_variation_db", true, false) == null, "sin el campo en la ficha no aparece la perilla (todavía no existe volume_variation_db)")

	# --- Archivos: reemplazar, deshacer, quitar, rechazar, ajustar ---
	var main_dir := folder.path_join("main")
	var audio_total := _count_audio(folder)
	var replaced := tuning.replace_file(definition, SoundEventDefinition.LAYER_MAIN, main_dir.path_join("main_01.wav"), sources["boom_b"],
		{"fuente": "otra", "autor": "", "licencia": "CC0"})
	check(replaced.ends_with("main/main_02.wav") and FileAccess.file_exists(folder.path_join("_quitados/main/main_01.wav"))
		and not FileAccess.file_exists(main_dir.path_join("main_01.wav")) and definition.variants.size() == 1,
		"«Reemplazar» deja main_02.wav y mueve main_01.wav a _quitados")
	check(FileAccess.file_exists(folder.path_join("_quitados/.gdignore")), "_quitados tiene .gdignore (el editor no lo importa)")
	page.undo_files()
	check(FileAccess.file_exists(main_dir.path_join("main_01.wav")) and not FileAccess.file_exists(main_dir.path_join("main_02.wav"))
		and FileAccess.file_exists(folder.path_join("_quitados/main/main_02.wav")), "«Deshacer» devuelve main_01.wav (main_02.wav va a _quitados)")
	check(not tuning.remove_file(definition, SoundEventDefinition.LAYER_MAIN, main_dir.path_join("main_01.wav"))
		and tuning.writer.last_error.contains("única"), "la única grabación principal no se quita (%s)" % tuning.writer.last_error)
	check(tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, sources["bad"], {}).is_empty()
		and tuning.writer.last_error.contains("no se pudo leer"), "un archivo que no es audio no se copia (%s)" % tuning.writer.last_error)
	check(tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, sources["text"], {}).is_empty()
		and tuning.writer.last_error.contains("no admitido"), "un .txt no se acepta")
	var padded := tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, sources["padded"], {"fuente": "video", "licencia": "propia"})
	check(definition.variants.size() == 2, "«Agregar versión» suma una grabación principal (%d)" % definition.variants.size())
	var padded_length := AudioStreamWAV.load_from_file(padded).get_length()
	var trimmed := tuning.edit_file(definition, SoundEventDefinition.LAYER_MAIN, padded, "trim")
	var trimmed_stream := AudioStreamWAV.load_from_file(trimmed) if not trimmed.is_empty() else null
	check(trimmed_stream != null and trimmed_stream.get_length() < padded_length - 0.4 and not FileAccess.file_exists(padded),
		"«Recortar silencio» escribe un archivo más corto (%.2f → %.2f s) y guarda el original" % [padded_length, trimmed_stream.get_length() if trimmed_stream else -1.0])
	check(tuning.origin_of(definition, trimmed)["fuente"].contains("recortar silencio"), "el archivo ajustado conserva su origen")
	check(tuning.writer.edit_file(definition, SoundEventDefinition.LAYER_MAIN, main_dir.path_join("x.ogg"), "trim").is_empty(),
		"un archivo que no está no se edita")
	await _check_convert(tuning, page, definition, folder, sources)
	check(tuning.remove_file(definition, SoundEventDefinition.LAYER_MAIN, trimmed) and definition.variants.size() == 1,
		"«Quitar versión» la saca de la capa")
	check(_count_audio(folder) >= audio_total + 5, "nada se borró: todo lo quitado sigue en la carpeta (%d → %d archivos)" % [audio_total, _count_audio(folder)])

	# Un arma: su grabación principal va a shot/.
	var rifle := controller.find_entry("weapon:rifle_provisional")
	var rifle_definition := tuning.create_definition(rifle, sources["boom_b"], {"fuente": "prueba", "autor": "", "licencia": "propia"})
	check(rifle_definition != null and FileAccess.file_exists(ROOT.path_join("sound/weapons/rifle_provisional/shot/shot_01.wav"))
		and controller.uses_recordings(rifle) and tuning.knobs_for(rifle_definition).has("mech_range_m"),
		"ficha de arma creada con shot/shot_01.wav y sus perillas (mecánica, bala)")

	await _check_tail_and_far(controller, hud, page, tuning, rifle, rifle_definition, sources)

	# Recargar no pierde las perillas sin guardar.
	page.set_knob("priority", 77.0)
	hud.reload_sounds()
	var reloaded := tuning.definition_for(mortar)
	check(reloaded != null and reloaded.priority == 77 and tuning.is_dirty(reloaded), "«Recargar sonidos» conserva las perillas sin guardar")
	tuning.revert(reloaded)

	# Cerrar.
	controller.close()
	check(controller.incoming_count() == 0 and lab.sound.pending_count() == 0, "al cerrar no quedan proyectiles ni sonidos pendientes")
	lab.queue_free()
	await tree.process_frame
	await tree.process_frame
	check(_count_files("res://assets/sound") == assets_before, "la prueba no escribió nada en assets/sound")
	_wipe(ROOT)


## JUG-203: con la ficha del fusil (en user://): la cola grabada suena tal cual aunque «Eco» esté en «sin
## eco»; la grabación lejana suena con la fuente a 800 m (no va al tiroteo de fondo); «Lo que se oyó» dice
## qué capas sonaron y por qué faltó cada una; la casilla «Impacto de la bala» lo apaga; perillas
## «Cola: volumen» y «Lejana: desde / hasta» (desde nunca pasa a hasta).
func _check_tail_and_far(controller: SoundLabController, hud: SoundLabHud, page: SoundTunePage, tuning: SoundLabTuning,
		rifle: SoundLabController.Entry, definition: SoundEventDefinition, sources: Dictionary) -> void:
	var tail_path := tuning.add_file(definition, SoundEventDefinition.LAYER_TAIL, sources["boom_a"], {"fuente": "prueba", "autor": "", "licencia": "propia"})
	check(tail_path.ends_with("tail/tail_01.wav") and definition.tail_variants.size() == 1, "agregada la cola grabada tail/tail_01.wav")
	tuning.set_value(definition, "echo_amount", 0.0)
	hud.select_entry("weapon:rifle_provisional")
	hud.open_page("play")
	await tree.process_frame
	var impact_check := hud.find_child("ImpactCheck", true, false) as CheckBox
	check(impact_check != null and impact_check.is_visible_in_tree() and impact_check.button_pressed and controller.impacts_on(),
		"con un arma elegida se ve la casilla «Impacto de la bala», marcada")
	controller.aim = SoundLabController.Aim.AWAY
	controller.place_relative(60.0, 0.0)
	var with_impact := controller.trigger(rifle)
	var impacts := with_impact.reports.filter(func(r: SoundCueReport) -> bool: return not r.material.is_empty()).size()
	# Pasado el enfriamiento de la ficha (el mismo sonido en el mismo lugar no se repite enseguida).
	for i in 12:
		await tree.process_frame
	impact_check.button_pressed = false
	var no_impact := controller.trigger(rifle)
	var impacts_off := no_impact.reports.filter(func(r: SoundCueReport) -> bool: return not r.material.is_empty()).size()
	check(impacts == 1 and impacts_off == 0 and not controller.impacts_on(),
		"la casilla apaga el impacto de la bala (marcada %d, sin marcar %d)" % [impacts, impacts_off])
	await _wait_until(func() -> bool: return _bang(no_impact) != null and _bang(no_impact).outcome != SoundCueReport.Outcome.PENDING, 2.0)
	await tree.process_frame
	var bang := _bang(no_impact)
	var notes := hud.find_child("HeardNotes", true, false) as Label
	var text := notes.text if notes != null else ""
	check(bang != null and bang.layers.has("tail_rec") and not bang.layers.has("tail"),
		"con «Eco» en «sin eco» suena la cola grabada tal cual (capas %s)" % (bang.layers if bang else PackedStringArray()))
	check(text.contains("Capas que sonaron: principal, cola grabada") and text.contains("Eco: no, perilla «Eco» en «sin eco»")
		and text.contains("Impacto: no, está apagado") and text.contains("Lejana: no, la ficha no tiene grabación lejana"),
		"«Lo que se oyó» dice qué capas sonaron y por qué faltan las otras:\n%s" % text)
	# Grabación lejana: la fuente a 800 m suena suelta con ella.
	tuning.add_file(definition, SoundEventDefinition.LAYER_FAR, sources["boom_b"], {"fuente": "prueba", "autor": "", "licencia": "propia"})
	controller.place_relative(800.0, 0.0)
	var far_shot := controller.trigger(rifle)
	await _wait_until(func() -> bool: return _bang(far_shot) != null and _bang(far_shot).outcome != SoundCueReport.Outcome.PENDING, 4.0)
	await tree.process_frame
	var far_bang := _bang(far_shot)
	text = notes.text if notes != null else ""
	check(far_shot.background == 0 and far_bang != null and far_bang.outcome == SoundCueReport.Outcome.PLAYED and far_bang.layers.has("far")
		and text.contains("lejana"), "a 800 m suena la grabación lejana del usuario (capas %s), no el tiroteo de fondo:\n%s"
			% [far_bang.layers if far_bang else PackedStringArray(), text])
	impact_check.button_pressed = true
	controller.aim = SoundLabController.Aim.PAST_LISTENER
	# Perillas nuevas.
	hud.open_page("tune")
	await tree.process_frame
	for node_name: String in ["Knob_tail_volume_db", "Knob_far_blend_from_m", "Knob_far_blend_to_m", "Knob_far_range_m"]:
		check(page.find_child(node_name, true, false) != null, "la página Ajustar muestra %s" % node_name)
	page.set_knob("far_blend_from_m", 900.0)
	var to_slider := page.find_child("Knob_far_blend_to_m", true, false).find_child("Slider", true, false) as HSlider
	check(definition.far_blend_m == Vector2(900.0, 900.0) and is_equal_approx(to_slider.value, 900.0),
		"«Lejana: desde» a 900 m empuja «hasta» a 900 m (%s)" % definition.far_blend_m)
	page.set_knob("tail_volume_db", -6.0)
	check(is_equal_approx(definition.tail_volume_db, -6.0) and SoundTunePage.knob_text("tail_volume_db", -6.0) == "-6,0 dB",
		"«Cola: volumen» cambia la ficha en vivo")
	tuning.revert(definition)
	await _check_shooter_knobs(page, tuning, definition)
	hud.select_entry("explosion:mortar_82")
	await tree.process_frame


## JUG-209/JUG-207: perillas «Firma por tirador», «Ráfaga: ventana» y «Ráfaga: fundido» en el arma; se
## guardan en la ficha y se recargan del disco.
func _check_shooter_knobs(page: SoundTunePage, tuning: SoundLabTuning, definition: SoundEventDefinition) -> void:
	var knobs := tuning.knobs_for(definition)
	check(knobs.has("shooter_signature") and knobs.has("burst_tail_window_s") and knobs.has("burst_tail_fade_ms"), "el arma tiene las perillas de tirador y ráfaga")
	page.rebuild()
	await tree.process_frame
	for node_name: String in ["Knob_shooter_signature", "Knob_burst_tail_window_s", "Knob_burst_tail_fade_ms"]:
		check(page.find_child(node_name, true, false) != null, "la página Ajustar muestra %s" % node_name)
	check(SoundTunePage.knob_text("shooter_signature", 0.0) == "todos iguales" and SoundTunePage.knob_text("shooter_signature", 1.5) == "150 %"
		and SoundTunePage.knob_text("burst_tail_fade_ms", 45.0) == "45 ms" and SoundTunePage.knob_text("burst_tail_window_s", 0.3) == "0,30 s", "textos de las perillas")
	page.set_knob("shooter_signature", 1.5)
	page.set_knob("burst_tail_window_s", 0.5)
	page.set_knob("burst_tail_fade_ms", 80.0)
	check(is_equal_approx(definition.shooter_signature, 1.5) and is_equal_approx(definition.burst_tail_window_s, 0.5)
		and is_equal_approx(definition.burst_tail_fade_ms, 80.0) and tuning.is_dirty(definition), "las perillas cambian la ficha en vivo")
	check(tuning.save(definition), "se guarda la ficha")
	var path := definition.resource_path
	var on_disk := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as SoundEventDefinition
	check(on_disk != null and is_equal_approx(on_disk.shooter_signature, 1.5) and is_equal_approx(on_disk.burst_tail_window_s, 0.5)
		and is_equal_approx(on_disk.burst_tail_fade_ms, 80.0), "en el disco quedaron 150 %, 0,5 s y 80 ms")
	tuning.reload_keep_edits()
	var fresh := tuning.definition_in(definition.folder)
	check(fresh != null and is_equal_approx(fresh.shooter_signature, 1.5) and is_equal_approx(fresh.burst_tail_fade_ms, 80.0)
		and not tuning.is_dirty(fresh), "al recargar los sonidos vuelven con esos valores")


## El estampido de un disparo del laboratorio (no el crack ni el impacto).
func _bang(shot: SoundLabController.Shot) -> SoundCueReport:
	for report in shot.reports:
		if report.event_id == shot.shot_id and report.material.is_empty():
			return report
	return null


## JUG-201: un Ogg mono y un MP3 estéreo se convierten a WAV ajustables; deshacer desde otra sesión.
func _check_convert(tuning: SoundLabTuning, page: SoundTunePage, definition: SoundEventDefinition, folder: String, sources: Dictionary) -> void:
	var ogg := tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, sources["ogg"], {"fuente": "video", "licencia": "propia"})
	check(ogg.ends_with(".ogg"), "se agrega un Ogg (%s)" % ogg.get_file())
	page.rebuild()
	await tree.process_frame
	var row := page.find_child("File_" + ogg.get_file().get_basename(), true, false)
	var convert := row.find_child("Convert", true, false) as Button if row != null else null
	var tools := row.find_child("Tools", true, false) as MenuButton if row != null else null
	check(convert != null and convert.text == "Convertir a WAV para poder ajustar" and tools != null and tools.disabled,
		"un Ogg muestra «Convertir a WAV para poder ajustar» (y «Ajustar» espera)")
	check(page.find_children("*", "Label", true, false).all(func(label: Node) -> bool: return not (label as Label).text.contains("No se edita")),
		"ya no aparece «No se edita acá»")
	var ogg_length := AudioStreamOggVorbis.load_from_file(ogg).get_length()
	var converted_name := SoundLibraryWriter.next_name(definition, SoundEventDefinition.LAYER_MAIN, "wav")
	convert.pressed.emit()
	var wav_path := folder.path_join("main").path_join(converted_name)
	var wav := AudioStreamWAV.load_from_file(wav_path) if FileAccess.file_exists(wav_path) else null
	check(wav != null and absf(wav.get_length() - ogg_length) < 0.03 and not wav.stereo and SoundWavTools.editable(wav),
		"el Ogg pasa a un WAV mono de 16 bits del mismo largo (%.3f → %.3f s)" % [ogg_length, wav.get_length() if wav else -1.0])
	var values := SoundWavTools.samples(wav) if wav != null else PackedFloat32Array()
	var first_sound := -1
	for i in values.size():
		if absf(values[i]) > 0.05:
			first_sound = i
			break
	check(wav != null and absf(float(first_sound) / wav.mix_rate - 0.2) < 0.02 and absf(SoundWavTools.peak(wav) - 0.5) < 0.06,
		"suena igual: el tono empieza a los %.3f s con pico %.2f (original: 0,2 s, 0,5)" % [float(first_sound) / maxf(wav.mix_rate if wav else 1.0, 1.0), SoundWavTools.peak(wav) if wav else 0.0])
	check(not FileAccess.file_exists(ogg) and FileAccess.file_exists(folder.path_join("_quitados/main").path_join(ogg.get_file()))
		and tuning.origin_of(definition, wav_path)["fuente"].contains("convertido a WAV"), "el Ogg original queda en _quitados y el WAV conserva el origen")
	var trimmed := tuning.edit_file(definition, SoundEventDefinition.LAYER_MAIN, wav_path, "trim")
	check(not trimmed.is_empty() and AudioStreamWAV.load_from_file(trimmed).get_length() < 0.75, "el WAV convertido ya se puede recortar")
	# «Deshacer» guardado en el disco: otra sesión (otro escritor) deshace el recorte.
	var other := SoundLibraryWriter.new(tuning.writer.root)
	check(FileAccess.file_exists(folder.path_join("_versiones").path_join(SoundLibraryWriter.UNDO_FILE)) and other.can_undo(folder)
		and other.undo_text(folder).contains("recortar"), "el registro de «Deshacer» está en el disco (%s)" % other.undo_text(folder))
	check(not other.undo(folder).is_empty() and FileAccess.file_exists(wav_path) and not FileAccess.file_exists(trimmed),
		"otra sesión del laboratorio deshace el recorte")
	tuning.undo_files(definition)
	check(FileAccess.file_exists(ogg) and not FileAccess.file_exists(wav_path), "deshacer la conversión devuelve el Ogg")
	tuning.remove_file(definition, SoundEventDefinition.LAYER_MAIN, ogg)
	# MP3 estéreo (canales distintos): queda estéreo.
	var mp3 := tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, sources["mp3"], {"fuente": "video", "licencia": "propia"})
	var mp3_length := AudioStreamMP3.load_from_file(mp3).get_length()
	var mp3_wav := tuning.convert_file(definition, SoundEventDefinition.LAYER_MAIN, mp3)
	var mp3_stream := AudioStreamWAV.load_from_file(mp3_wav) if not mp3_wav.is_empty() else null
	check(mp3_stream != null and mp3_stream.stereo and absf(mp3_stream.get_length() - mp3_length) < 0.03,
		"el MP3 estéreo pasa a un WAV estéreo del mismo largo (%.3f → %.3f s)" % [mp3_length, mp3_stream.get_length() if mp3_stream else -1.0])
	check(tuning.convert_file(definition, SoundEventDefinition.LAYER_MAIN, mp3_wav).is_empty() and tuning.writer.last_error.contains("ya es un WAV"),
		"un WAV común no se «convierte»")
	tuning.remove_file(definition, SoundEventDefinition.LAYER_MAIN, mp3_wav)


## JUG-201: el Grad dispara la andanada completa (12 cohetes cada 0,5 s repartidos en 60 m) y la línea
## de tiempo junta las marcas por capa.
func _check_salvo(controller: SoundLabController, hud: SoundLabHud) -> void:
	var grad := controller.find_entry("explosion:grad_122")
	hud.select_entry("explosion:grad_122")
	var salvo_check := hud.find_child("SalvoCheck", true, false) as CheckBox
	check(salvo_check != null and salvo_check.is_visible_in_tree() and salvo_check.button_pressed and salvo_check.text.contains("12 cohetes"),
		"con el Grad se ve «Andanada completa» marcada (%s)" % (salvo_check.text if salvo_check else "?"))
	controller.place_relative(100.0, 0.0)
	controller.arrival = SoundLabController.Arrival.QUICK
	var shot := controller.trigger(grad)
	check(shot.salvo_size() == 12 and is_equal_approx(shot.last_impact_in - shot.impact_in, 5.5),
		"andanada: %d cohetes, el último cae %.1f s después del primero" % [shot.salvo_size(), shot.last_impact_in - shot.impact_in])
	var spread_ok := true
	for rocket in shot.rockets:
		spread_ok = spread_ok and rocket.target.distance_to(shot.source) <= 60.01
	check(spread_ok and shot.rockets[1].target.distance_to(shot.source) > 0.1, "los cohetes caen repartidos dentro de 60 m")
	await _wait_until(func() -> bool: return shot.exploded, 14.0)
	await tree.process_frame
	var launches := 0
	var booms := 0
	for report in shot.reports:
		var layer := SoundLabHud._shell_layer(report.event_id)
		if layer == "disparo lejano":
			launches += 1
		elif layer.is_empty():
			booms += 1
	check(shot.exploded and shot.landed_count() == 12 and launches == 12 and booms == 12,
		"salen 12 disparos lejanos y caen 12 explosiones (%d, %d)" % [launches, booms])
	var timeline := hud.find_child("Timeline", true, false) as SoundArrivalTimeline
	var labels := timeline.marks.map(func(mark: Dictionary) -> String: return str(mark["label"]))
	var grouped := labels.any(func(label: String) -> bool: return label.begins_with("disparo lejano ×12")) \
		and labels.any(func(label: String) -> bool: return label.begins_with("explosión ×12"))
	check(grouped and timeline.marks.size() <= 5 and timeline.impact_end > timeline.impact,
		"la línea de tiempo agrupa la andanada: %d marcas (%s)" % [timeline.marks.size(), ", ".join(labels)])
	var chip := hud.find_child("HeardChip", true, false) as Label
	check(not chip.text.begins_with("cae en"), "el chip ya no cuenta un solo cohete (%s)" % chip.text)
	controller.full_salvo = false
	var single := controller.trigger(grad)
	check(single.salvo_size() == 1, "sin «Andanada completa», un solo cohete")
	controller.cancel_incoming()
	controller.full_salvo = true
	hud.select_entry("explosion:mortar_82")


func _check_wav_tools() -> void:
	var boom := TestTones.boom(0)
	var values := SoundWavTools.samples(boom)
	var silence := PackedFloat32Array()
	silence.resize(roundi(0.3 * boom.mix_rate))
	var padded_values := silence.duplicate()
	padded_values.append_array(values)
	padded_values.append_array(silence)
	var padded := SoundWavTools.from_samples(padded_values, boom, false)
	var trimmed := SoundWavTools.trim_silence(padded)
	check(trimmed.get_length() < padded.get_length() - 0.55, "recortar silencio: %.2f → %.2f s" % [padded.get_length(), trimmed.get_length()])
	var trimmed_values := SoundWavTools.samples(trimmed)
	check(absf(trimmed_values[0]) < 0.001 and absf(trimmed_values[trimmed_values.size() - 1]) < 0.001, "el recorte empieza y termina en silencio (sin clic)")
	var normalized := SoundWavTools.normalize(boom)
	check(absf(SoundWavTools.peak(normalized) - db_to_linear(-1.0)) < 0.002, "igualar volumen: pico a -1 dB (%.3f)" % SoundWavTools.peak(normalized))
	var faded := SoundWavTools.samples(SoundWavTools.fade_out(boom))
	check(absf(faded[faded.size() - 1]) < 0.0001, "el fundido de salida termina en silencio")
	var stereo_values := PackedFloat32Array()
	for value in values:
		stereo_values.append(value)
		stereo_values.append(-value * 0.5)
	var stereo := SoundWavTools.from_samples(stereo_values, boom, true)
	var mono := SoundWavTools.to_mono(stereo)
	check(not mono.stereo and absf(mono.get_length() - boom.get_length()) < 0.001, "pasar a mono: un canal, mismo largo")
	check(SoundWavTools.editable(boom) and not SoundWavTools.editable(AudioStreamOggVorbis.new())
		and SoundWavTools.why_not_editable(AudioStreamMP3.new()).contains("Convertir a WAV"), "WAV se ajusta; Ogg y MP3 primero se convierten, y lo explica")


func _make_sources() -> Dictionary:
	var src := ROOT.path_join("src")
	var out := {
		"boom_a": src.path_join("boom_a.wav"), "boom_b": src.path_join("boom_b.wav"), "launch": src.path_join("lejano.wav"),
		"padded": src.path_join("con_silencio.wav"), "bad": src.path_join("roto.wav"), "text": src.path_join("nota.txt"),
		"ogg": src.path_join("tono.ogg"), "mp3": src.path_join("tono.mp3"),
	}
	DirAccess.copy_absolute(ProjectSettings.globalize_path(FIXTURES.path_join("tone_mono.ogg")), ProjectSettings.globalize_path(out["ogg"]))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(FIXTURES.path_join("tone_stereo.mp3")), ProjectSettings.globalize_path(out["mp3"]))
	TestTones.boom(0).save_to_wav(out["boom_a"])
	TestTones.boom(1).save_to_wav(out["boom_b"])
	TestTones.launch(ExplosiveDefinition.LaunchKind.MORTAR, 0).save_to_wav(out["launch"])
	var boom := TestTones.boom(2)
	var silence := PackedFloat32Array()
	silence.resize(roundi(0.4 * boom.mix_rate))
	var values := silence.duplicate()
	values.append_array(SoundWavTools.samples(boom))
	values.append_array(silence)
	SoundWavTools.from_samples(values, boom, false).save_to_wav(out["padded"])
	for key: String in ["bad", "text"]:
		var file := FileAccess.open(out[key], FileAccess.WRITE)
		file.store_string("esto no es un sonido")
		file.close()
	return out


## Informe de una capa del disparo («disparo lejano», «silbido», «explosión», «escombros»).
func _layer_report(shot: SoundLabController.Shot, layer: String) -> SoundCueReport:
	for report in shot.reports:
		var name := SoundLabHud._shell_layer(report.event_id)
		if (name if not name.is_empty() else "explosión") == layer:
			return report
	return null


func _wait_until(condition: Callable, seconds: float) -> void:
	# El reloj del sonido avanza con el tiempo real de cada cuadro: se espera `seconds` de ese reloj
	# (no una cantidad fija de cuadros, que dependía de la velocidad de la máquina).
	var start := _sound.clock if _sound != null else 0.0
	for i in 20000:
		if condition.call():
			return
		if _sound != null and _sound.clock - start > seconds:
			return
		await tree.process_frame


func _count_files(dir: String) -> int:
	if not DirAccess.dir_exists_absolute(dir):
		return 0
	var total := DirAccess.get_files_at(dir).size()
	for sub in DirAccess.get_directories_at(dir):
		total += _count_files(dir.path_join(sub))
	return total


func _count_audio(dir: String) -> int:
	var total := 0
	for file in DirAccess.get_files_at(dir):
		if SoundLibrary.AUDIO_EXTENSIONS.has(file.get_extension().to_lower()):
			total += 1
	for sub in DirAccess.get_directories_at(dir):
		total += _count_audio(dir.path_join(sub))
	return total


## Borra la carpeta de la prueba (solo dentro de user://jug199_tune).
func _wipe(dir: String) -> void:
	if not dir.begins_with(ROOT) or not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	DirAccess.remove_absolute(dir)

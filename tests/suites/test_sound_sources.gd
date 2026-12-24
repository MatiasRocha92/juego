extends TestSuite

## JUG-251: las fuentes de sonido se descubren solas desde las definiciones del juego (vehículos, armas de vehículo,
## explosivos, cohetes, lanzahumos, munición contra blindaje), se unen a fichas por `source_ids`, aparecen en el
## validador como «falta sonido» y en el laboratorio; el Bradley suena (disparo, motor, orugas, lanzahumos, oruga
## cortada, deflagración, impactos) y el RPG-7 al salir. Headless: se comprueba la lógica, no lo que se oye.

const DEFS_DIR: String = "user://jug251_defs"
const LIB_DIR: String = "user://jug251_lib"
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
const M242: VehicleWeaponDefinition = preload("res://content/definitions/vehicles/m242_25mm.tres")
const RPG: RocketDefinition = preload("res://content/definitions/weapons/rocket_pg7v.tres")
const LAB_SCENE: String = "res://content/maps/labs/lab_sound.tscn"
const AnalyzerSuite = preload("res://tests/suites/test_sound_analyzer.gd")


func run() -> void:
	_cleanup()
	_test_registry()
	_test_new_definitions()
	_test_library_and_validator()
	await _test_service_and_vehicle()
	await _test_lab()
	await _test_analyze_page()
	_cleanup()


func _test_registry() -> void:
	var registry := SoundSourceRegistry.new().scan()
	print("    fuentes: %d en %d archivos" % [registry.sources.size(), registry.files_scanned])
	for key: String in ["explosive:rgd5", "explosive:hei_25mm", "explosive:vehicle_cookoff", "explosive:warhead_pg7v",
			"weapon:rifle_provisional", "weapon:m242_25mm", "vehicle:bradley_m3a3:engine", "vehicle:bradley_m3a3:tracks",
			"vehicle:bradley_m3a3:track_break", "vehicle:bradley_m3a3:cookoff", "smoke_launcher:m257_wp", "rocket:rpg7_pg7v",
			"armor_hit:25_apds_m791", "material:dirt"]:
		check(registry.get_source(key) != null, "se descubre %s" % key)
	var hei := registry.get_source("explosive:hei_25mm")
	check(hei != null and hei.owner_name.contains("M242"), "el HE de 25 mm se nombra por su arma (%s)" % (hei.owner_name if hei != null else "-"))
	var warhead := registry.get_source("explosive:warhead_pg7v")
	check(warhead != null and warhead.owner_name.contains("RPG-7"), "la cabeza del RPG se nombra por su cohete (%s)" % (warhead.owner_name if warhead != null else "-"))
	var engine := registry.get_source("vehicle:bradley_m3a3:engine")
	check(engine != null and engine.loop and engine.group == "vehicles" and engine.display_name() == "M3A3 Bradley — motor",
		"el motor del Bradley va en bucle, en vehicles/ («%s»)" % (engine.display_name() if engine != null else "-"))
	check(registry.get_source("explosive:rgd5").owner_name == "Granada RGD-5", "lo de antes conserva su nombre claro")
	check(registry.warnings.is_empty(), "sin avisos al leer las definiciones (%s)" % ", ".join(registry.warnings))


## Un vehículo y un explosivo nuevos, en una carpeta cualquiera, aparecen sin tocar el código del sonido; también
## una clase de un addon que declara sus fuentes.
func _test_new_definitions() -> void:
	DirAccess.make_dir_recursive_absolute(DEFS_DIR.path_join("tanks"))
	var tank := VehicleDefinition.new()
	tank.vehicle_id = "test_tank"
	tank.display_name = "Tanque de prueba"
	ResourceSaver.save(tank, DEFS_DIR.path_join("tanks/test_tank.tres"))
	var charge := ExplosiveDefinition.new()
	charge.explosive_id = "test_charge"
	ResourceSaver.save(charge, DEFS_DIR.path_join("test_charge.tres"))
	var registry := SoundSourceRegistry.new().scan(PackedStringArray([DEFS_DIR]))
	check(registry.get_source("vehicle:test_tank:engine") != null and registry.get_source("vehicle:test_tank:tracks") != null,
		"un vehículo nuevo trae solo su motor y sus orugas")
	check(registry.get_source("explosive:test_charge") != null, "un explosivo nuevo aparece solo")
	SoundSourceRegistry.extra_roots = PackedStringArray([DEFS_DIR])
	var with_extra := SoundSourceRegistry.new().scan()
	SoundSourceRegistry.extra_roots = PackedStringArray()
	check(with_extra.get_source("explosive:test_charge") != null and with_extra.get_source("explosive:rgd5") != null,
		"una carpeta de addon se suma a las de siempre")
	var script := GDScript.new()
	script.source_code = "extends Resource\nfunc sound_sources() -> Array:\n\treturn [{\"key\": \"generator:diesel:hum\", \"name\": \"Generador\", \"part_name\": \"zumbido\", \"category\": 4, \"loop\": true}]\n"
	script.reload()
	var addon := Resource.new()
	addon.set_script(script)
	var declared := SoundSourceRegistry.new()
	declared.describe(addon, "addon")
	var hum := declared.get_source("generator:diesel:hum")
	check(hum != null and hum.loop and hum.display_name() == "Generador — zumbido" and not hum.wired,
		"una clase nueva declara sus fuentes con sound_sources()")


## Ficha unida por `source_ids` y lista «Falta sonido».
func _test_library_and_validator() -> void:
	_make_definition("vehicles/bradley_m3a3_engine", "bradley_m3a3_engine", PackedStringArray(["vehicle:bradley_m3a3:engine"]),
		PackedStringArray(), SoundEventDefinition.Category.AMBIENCE, TestTones.engine_loop())
	_make_definition("weapons/m242_25mm", "m242_25mm", PackedStringArray(), PackedStringArray(["m242_25mm"]),
		SoundEventDefinition.Category.WEAPONS, TestTones.shot(1))
	var library := SoundLibrary.new().load_all(LIB_DIR)
	check(library.has_recordings_for("vehicle:bradley_m3a3:engine"), "la ficha del motor se une por source_ids")
	check(library.has_recordings_for("weapon:m242_25mm"), "weapon_ids también vale como clave weapon:<id>")
	check(not library.has_recordings_for("vehicle:bradley_m3a3:tracks"), "las orugas siguen sin grabación")
	var validator := SoundValidator.new().validate(library, SoundSourceRegistry.new().scan())
	var text := "\n".join(validator.missing_sounds)
	check(text.contains("vehicle:bradley_m3a3:tracks") and not text.contains("vehicle:bradley_m3a3:engine"),
		"el validador dice «falta sonido» de las orugas y no del motor")
	check(text.contains("explosive:vehicle_cookoff") and text.contains("rocket:rpg7_pg7v"), "y de la explosión del vehículo y del RPG-7")
	check(validator.report_text().contains("Falta sonido"), "el informe tiene la sección «Falta sonido»")
	check(validator.is_ok(), "faltar sonido no es un error (%s)" % ", ".join(validator.errors))


func _test_service_and_vehicle() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	var sound := SoundService.new()
	sound.library_root = LIB_DIR
	sound.manual_clock = true
	world.add_child(sound)
	sound.setup(null)
	sound.set_listener_point(Vector3.ZERO)
	var tracks := sound.source_definition("vehicle:bradley_m3a3:tracks")
	check(tracks != null and tracks.resource_path.is_empty() and not tracks.variants.is_empty(), "sin grabación: suena un provisional")
	check((tracks.variants[0] as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "el provisional de las orugas va en bucle")
	check(sound.source_definition("vehicle:bradley_m3a3:engine").resource_path.begins_with(LIB_DIR), "con ficha: suena la del usuario")
	check(sound.source_definition("no:existe") == null, "una clave desconocida no suena")
	var report := sound.play_source("smoke_launcher:m257_wp", Vector3(0.0, 0.0, -343.0))
	check(report != null and absf(report.delay - 1.0) < 0.02, "el lanzahumos a 343 m llega en 1 s (%.3f s)" % (report.delay if report != null else -1.0))
	var events := []
	var catch := func(r: SoundCueReport) -> void: events.append(r.event_id)
	sound.cue_scheduled.connect(catch)
	sound.play_vehicle_shot(M242, Vector3(0.0, 2.0, -50.0), Vector3(0.0, 2.0, -350.0), "B1")
	check(events.has("m242_25mm"), "el M242 suena con su propia ficha (%s)" % ", ".join(events))

	# El Bradley: motor en bucle, golpes por sus señales.
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 2.0, 60.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0.0, -1.0, 0.0)
	world.add_child(ground)
	var vehicle := TrackedVehicle.create(BRADLEY, "B1")
	world.add_child(vehicle)
	vehicle.place_on_ground(Vector3(0.0, 0.0, -20.0))
	sound.register_vehicle(vehicle)
	await tree.physics_frame
	sound.advance(0.016)
	var engine := sound.vehicle_sounds.loop_player(vehicle, "engine")
	check(engine != null and engine.playing and engine.stream is AudioStreamWAV and (engine.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED,
		"el motor suena en bucle")
	check(sound.vehicle_sounds.loop_player(vehicle, "tracks") == null, "quieto, las orugas no suenan")
	check(sound.vehicle_sounds.last_update_usec < 20000, "primer cuadro (crea el reproductor y el bucle provisional): %d µs" % sound.vehicle_sounds.last_update_usec)
	var total_usec := 0
	for i in 60:
		sound.vehicle_sounds.update()
		total_usec += sound.vehicle_sounds.last_update_usec
	check(total_usec / 60 < 200, "motor y orugas, cuadro normal: %d µs por cuadro con un vehículo" % (total_usec / 60))
	var idle_db := engine.volume_db if engine != null else 0.0
	events.clear()
	vehicle.gun.fired.emit(vehicle.global_transform.translated(Vector3.UP * 2.0), -vehicle.global_transform.basis.z)
	check(int(sound.vehicle_sounds.counts.get("gun", 0)) == 1 and events.has("m242_25mm"), "el disparo del cañón suena (%s)" % ", ".join(events))
	vehicle.smoke_fired.emit(8)
	check(int(sound.vehicle_sounds.counts.get("smoke", 0)) == VehicleSounds.SMOKE_POPS_MAX, "la salva de humo suena (%d golpes)" % int(sound.vehicle_sounds.counts.get("smoke", 0)))
	vehicle.track_broken.emit(0, vehicle.global_position)
	check(int(sound.vehicle_sounds.counts.get("track_break", 0)) == 1, "la oruga cortada suena")
	events.clear()
	vehicle.damage_model.hit_resolved.emit({"point": vehicle.global_position + Vector3.UP, "ammo": "25_apds_m791"})
	check(int(sound.vehicle_sounds.counts.get("armor_hit", 0)) == 1 and events.has("test_impact_metal"), "el impacto en el blindaje suena (%s)" % ", ".join(events))
	vehicle.damage_model.cookoff_started.emit()
	check(int(sound.vehicle_sounds.counts.get("cookoff", 0)) == 1, "la deflagración suena")
	# Andando (velocidad leída, no pedida: el vehículo se empuja a mano).
	vehicle.linear_velocity = -vehicle.global_transform.basis.z * 8.0
	sound.advance(0.016)
	var moving := sound.vehicle_sounds.loop_player(vehicle, "tracks")
	check(moving != null and moving.playing, "andando, las orugas suenan (%.1f m/s)" % absf(vehicle.forward_speed()))
	check(engine != null and engine.volume_db > idle_db, "andando, el motor suena más fuerte (%.1f → %.1f dB)" % [idle_db, engine.volume_db if engine != null else 0.0])
	# Cohete.
	var rockets := RocketProjectiles.new()
	world.add_child(rockets)
	sound.connect_rockets(rockets)
	rockets.launched.emit(Vector3(10.0, 1.5, 0.0), Vector3.FORWARD, RPG)
	check(int(sound.vehicle_sounds.counts.get("rocket", 0)) == 1, "la salida del RPG-7 suena")
	sound.disconnect_sources()
	vehicle.smoke_fired.emit(2)
	check(int(sound.vehicle_sounds.counts.get("smoke", 0)) == VehicleSounds.SMOKE_POPS_MAX and sound.vehicle_sounds.vehicles.is_empty(),
		"al desconectar ya no escucha")
	sound.clear()
	world.queue_free()
	await tree.process_frame


func _test_lab() -> void:
	var lab := (load(LAB_SCENE) as PackedScene).instantiate() as SoundLab
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	var controller := lab.controller
	for id: String in ["explosion:hei_25mm", "explosion:vehicle_cookoff", "explosion:warhead_pg7v", "weapon:m242_25mm",
			"source:vehicle:bradley_m3a3:engine", "source:smoke_launcher:m257_wp", "source:rocket:rpg7_pg7v", "source:armor_hit:25_apds_m791"]:
		check(controller.find_entry(id) != null, "el laboratorio muestra %s" % id)
	var engine := controller.find_entry("source:vehicle:bradley_m3a3:engine")
	if engine != null:
		# JUG-252: la lista es un árbol agrupado por dueño; la fila dice su estado.
		var row := lab.hud.entry_row_text(engine.id)
		var shown := row.ends_with("· falta") or controller.uses_recordings(engine)
		check(shown, "en la lista dice «falta» si no tiene grabación («%s»)" % row)
		controller.place_relative(100.0, 0.0)
		var shot := controller.trigger(engine)
		check(shot.reports.size() == 1, "probar el motor programa un sonido")
		var preview := controller.preview_definition(controller.definition_for(engine), engine.source)
		var wav := preview.variants[0] as AudioStreamWAV
		check(wav != null and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED and absf(wav.get_length() - SoundLabController.LOOP_PREVIEW_S) < 0.05,
			"el bucle se prueba sin repetirse (%.2f s)" % (wav.get_length() if wav != null else -1.0))
		check(lab.hud.tuning.can_create(engine) == (lab.hud.tuning.definition_for(engine) == null), "se le puede crear una ficha propia")
		check(lab.hud.tuning.draft_folder(engine).contains("/vehicles/"), "su ficha nueva va a vehicles/ (%s)" % lab.hud.tuning.draft_folder(engine))
		check(lab.hud.tuning.draft_for(engine).source_ids == PackedStringArray(["vehicle:bradley_m3a3:engine"]), "y se une por su clave")
	var m242 := controller.find_entry("weapon:m242_25mm")
	if m242 != null:
		var shot := controller.trigger(m242)
		check(not shot.reports.is_empty(), "probar el M242 programa su disparo (%d sonidos)" % shot.reports.size())
	var validator := controller.validate()
	check(validator.sources_checked > 20, "Revisar mira las fuentes del juego (%d)" % validator.sources_checked)
	controller.stop()
	lab.queue_free()
	await tree.process_frame
	await tree.process_frame


## Página «Analizar»: abrir una grabación, analizarla, corregir (aprende en un archivo aparte), crear la ficha del
## motor del Bradley con los disparos cercanos y guardar las colas en su capa. Biblioteca aparte (no toca assets/).
func _test_analyze_page() -> void:
	var src := LIB_DIR.path_join("src")
	DirAccess.make_dir_recursive_absolute(src)
	var wav_path := src.path_join("wartape.wav")
	SoundWavTools.write_wav(AnalyzerSuite.make_clip(), wav_path, 16)
	var lab := (load(LAB_SCENE) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = LIB_DIR.path_join("lab")
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	var hud := lab.hud
	var page := hud.analyze_page()
	check(page != null and not page.visible, "existe la página Analizar y empieza escondida")
	page.classifier = SoundSegmentClassifier.new()
	page.classifier.path = LIB_DIR.path_join("ejemplos.json")
	hud.open_page("analyze")
	check(page.visible and not hud.editor_page().visible, "se abre la página Analizar")
	check(page.open_file(wav_path), "abre la grabación larga")
	page.analyze_now()
	var near := page.indices_of(SoundRecordingAnalyzer.Kind.NEAR_SHOT)
	var tails := page.indices_of(SoundRecordingAnalyzer.Kind.TAIL)
	check(page.analysis != null and near.size() == 3 and tails.size() == 4,
		"propone 3 golpes cercanos (2 disparos y el crack) y 4 colas (%d, %d)" % [near.size(), tails.size()])
	var tree_view := page.find_child("AnalyzeTree", true, false) as Tree
	check(tree_view != null and tree_view.get_root() != null and tree_view.get_root().get_child_count() == page.analysis.segments.size(),
		"la lista muestra todos los trozos")
	# Corregir: el crack (golpe cercano de los 13 s) es «otro» para este usuario.
	var crack := near[near.size() - 1]
	page.select_segment(crack)
	page.set_label(SoundRecordingAnalyzer.Kind.OTHER)
	check(page.analysis.segments[crack].reviewed and page.classifier.examples.size() == 1, "corregir guarda un ejemplo")
	check(FileAccess.file_exists(LIB_DIR.path_join("ejemplos.json")), "lo aprendido queda en su archivo")
	var engine := lab.controller.find_entry("source:vehicle:bradley_m3a3:engine")
	var definition := page.create_for(engine, SoundRecordingAnalyzer.Kind.NEAR_SHOT)
	check(definition != null and definition.source_ids.has("vehicle:bradley_m3a3:engine") and definition.folder.contains("/vehicles/"),
		"crea la ficha del motor con los trozos (%s)" % (definition.folder if definition != null else tuning_error(hud)))
	check(definition != null and definition.variants.size() == 2, "con los 2 disparos cercanos (%d)" % (definition.variants.size() if definition != null else -1))
	check(lab.controller.uses_recordings(lab.controller.find_entry("source:vehicle:bradley_m3a3:engine")), "el motor ya suena con la grabación")
	if definition != null:
		var paths := page.save_kind_to(SoundRecordingAnalyzer.Kind.TAIL, definition, SoundEventDefinition.LAYER_TAIL)
		check(paths.size() == 4, "las 4 colas quedan en la capa cola (%d)" % paths.size())
		var stream := lab.sound.library.load_audio(paths[0]) as AudioStreamWAV if not paths.is_empty() else null
		check(stream != null and not stream.stereo, "los trozos se guardan en mono")
	lab.queue_free()
	await tree.process_frame
	await tree.process_frame


static func tuning_error(hud: SoundLabHud) -> String:
	return hud.tuning.writer.last_error


func _make_definition(folder: String, id: String, sources: PackedStringArray, weapons: PackedStringArray,
		category: SoundEventDefinition.Category, stream: AudioStreamWAV) -> void:
	var dir := LIB_DIR.path_join(folder)
	DirAccess.make_dir_recursive_absolute(dir.path_join("main"))
	var definition := SoundEventDefinition.new()
	definition.event_id = id
	definition.category = category
	definition.source_ids = sources
	definition.weapon_ids = weapons
	definition.layers = SoundEventDefinition.LAYER_MAIN
	ResourceSaver.save(definition, dir.path_join(id + ".tres"))
	var copy := stream.duplicate() as AudioStreamWAV
	copy.loop_mode = AudioStreamWAV.LOOP_DISABLED
	copy.save_to_wav(dir.path_join("main/a.wav"))
	var origin := FileAccess.open(dir.path_join("origen.cfg"), FileAccess.WRITE)
	origin.store_string("[*]\norigen = \"prueba\"\nlicencia = \"propia\"\n")
	origin.close()


func _cleanup() -> void:
	for root in [DEFS_DIR, LIB_DIR]:
		_remove_tree(ProjectSettings.globalize_path(root))


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for sub in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)

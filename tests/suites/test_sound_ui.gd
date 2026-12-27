extends TestSuite

## JUG-252: usabilidad del laboratorio de sonido. Probar: lista agrupada por dueño (Bradley con sus partes, RPG-7, armas,
## explosivos), buscador sin tildes, «Solo los que faltan», estado por fila, grupos plegables que se recuerdan y
## «Crear su sonido» que lleva a Ajustar o a Analizar; motor y orugas en bucle con la marcha. Revisar: «Falta sonido»
## abierta, con filas que llevan a crear el sonido, y el plegado que se recuerda al rehacer la página. Analizar:
## varios trozos elegidos (Mayús/Ctrl), acciones sobre todos, bordes movidos a mano (con el vecino pegado y rasgos
## nuevos), zoom de la franja y guardar en una ficha nueva desde el diálogo. Archivos soltados: ficha nueva desde el
## diálogo. Biblioteca aparte (no toca assets/). Headless: lógica e interfaz, no lo que se oye.

const LIB_DIR: String = "user://jug252_lib"
const LAB_SCENE: String = "res://content/maps/labs/lab_sound.tscn"
const AnalyzerSuite = preload("res://tests/suites/test_sound_analyzer.gd")
const ENGINE: String = "source:vehicle:bradley_m3a3:engine"
const TRACKS: String = "source:vehicle:bradley_m3a3:tracks"

var _wav_path: String = ""


func run() -> void:
	_cleanup()
	DirAccess.make_dir_recursive_absolute(LIB_DIR.path_join("src"))
	_wav_path = LIB_DIR.path_join("src/wartape.wav")
	SoundWavTools.write_wav(AnalyzerSuite.make_clip(), _wav_path, 16)
	_test_bounds_logic()
	var lab := (load(LAB_SCENE) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = LIB_DIR.path_join("lab")
	tree.root.add_child(lab)
	for i in 3:
		await tree.process_frame
	_test_groups(lab)
	_test_search_and_filter(lab)
	_test_entry_action(lab)
	_test_loop_preview(lab)
	await _test_check_page(lab)
	await _test_analyze(lab)
	_test_drop_new_definition(lab)
	_test_delete(lab)
	await _test_layout(lab)
	lab.queue_free()
	await tree.process_frame
	await tree.process_frame
	_cleanup()


## Mover bordes a mano (lógica pura del analizador): el corte entre un golpe y su cola mueve a los dos; un borde
## separado no pisa al vecino; los rasgos se vuelven a sacar.
func _test_bounds_logic() -> void:
	var clip := AnalyzerSuite.make_clip()
	var analysis := SoundRecordingAnalyzer.analyze(clip)
	var pair := -1
	for i in analysis.segments.size() - 1:
		if analysis.segments[i].has_onset and analysis.segments[i].end == analysis.segments[i + 1].start:
			pair = i
			break
	check(pair >= 0, "hay un golpe pegado a su cola")
	if pair < 0:
		return
	var hit := analysis.segments[pair]
	var tail := analysis.segments[pair + 1]
	var old_features := tail.features.duplicate()
	var cut := hit.end + roundi(0.03 * clip.rate)
	check(SoundRecordingAnalyzer.set_bounds(analysis, pair, hit.start, cut), "mover el final del golpe cambia el trozo")
	check(hit.end == cut and tail.start == cut, "la cola pegada empieza donde termina el golpe (%d, %d)" % [hit.end, tail.start])
	check(tail.features != old_features, "los rasgos de la cola se vuelven a sacar")
	check(not SoundRecordingAnalyzer.set_bounds(analysis, pair, hit.start, cut), "el mismo corte no cambia nada")
	# Borde separado: el trozo anterior al golpe no se pisa.
	if pair > 0 and analysis.segments[pair - 1].end < hit.start:
		var before := analysis.segments[pair - 1]
		SoundRecordingAnalyzer.set_bounds(analysis, pair, before.start - 100, hit.end)
		check(hit.start == before.end, "un borde separado se frena en el vecino (%d, %d)" % [hit.start, before.end])
	# Largo mínimo.
	SoundRecordingAnalyzer.set_bounds(analysis, pair, hit.start, hit.start)
	check(hit.end - hit.start >= roundi(SoundRecordingAnalyzer.MIN_MANUAL_S * clip.rate), "un trozo no queda más corto que el mínimo")


func _test_groups(lab: SoundLab) -> void:
	var hud := lab.hud
	var groups := SoundEntryGroups.build(lab.controller.entries())
	var by_title := {}
	for group in groups:
		by_title[group.title] = group
	check(by_title.has("M3A3 Bradley") and by_title.has("RPG-7") and by_title.has(SoundEntryGroups.TITLE_WEAPONS)
		and by_title.has(SoundEntryGroups.TITLE_EXPLOSIVES) and by_title.has(SoundEntryGroups.TITLE_CUES),
		"grupos por dueño: Bradley, RPG-7, armas, explosivos y fichas sueltas (%s)" % ", ".join(by_title.keys()))
	if by_title.has("M3A3 Bradley"):
		var bradley: SoundEntryGroups.Group = by_title["M3A3 Bradley"]
		var ids := PackedStringArray()
		for entry in bradley.entries:
			ids.append(entry.id)
		for id: String in [ENGINE, TRACKS, "weapon:m242_25mm", "source:smoke_launcher:m257_wp", "explosion:hei_25mm", "weapon:m242_25mm_ap", "weapon:m240c_7_62"]:
			check(ids.has(id), "el Bradley trae %s" % id)
		# La explosión de la munición la comparten los tres vehículos: sale una vez, bajo el primero.
		check(groups.any(func(g: SoundEntryGroups.Group) -> bool: return g.id.begins_with("owner:") and g.entries.any(func(e: SoundLabController.Entry) -> bool: return e.id == "explosion:vehicle_cookoff")),
			"la explosión de la munición está bajo un vehículo")
		check(not ids.has("weapon:autocannon_30_provisional"), "el cañón de 30 mm (sonido prestado) no es del Bradley")
		check(bradley.labels[ids.find(ENGINE)] == "Motor", "dentro del grupo el motor se llama «Motor» (%s)" % bradley.labels[ids.find(ENGINE)])
	if by_title.has("RPG-7"):
		var rpg: SoundEntryGroups.Group = by_title["RPG-7"]
		var keys := PackedStringArray()
		for entry in rpg.entries:
			keys.append(entry.id)
		check(keys.has("source:rocket:rpg7_pg7v") and keys.has("explosion:warhead_pg7v"), "el RPG-7 trae su cohete y su cabeza")
	check(groups[groups.size() - 1].title == SoundEntryGroups.TITLE_CUES, "las fichas sueltas van al final")
	var titles := hud.visible_group_titles()
	check(titles.size() == groups.size() and titles[0] == groups[0].title, "la lista muestra los grupos en ese orden")
	var row := hud.entry_row_text(ENGINE)
	check(row.contains("Motor") and row.ends_with("· falta"), "la fila del motor dice su estado («%s»)" % row)
	var test_cue: SoundLabController.Entry = null
	for entry in lab.controller.entries():
		if entry.kind == SoundLabController.Kind.CUE and entry.definition.resource_path.is_empty():
			test_cue = entry
			break
	check(test_cue != null and hud.entry_status(test_cue) == SoundEntryGroups.Status.TEST, "los sonidos de prueba dicen «de prueba»")


func _test_search_and_filter(lab: SoundLab) -> void:
	var hud := lab.hud
	var total := hud.visible_entry_ids().size()
	hud.set_entry_filter("bradley motor", false)
	var ids := hud.visible_entry_ids()
	check(ids.has(ENGINE) and ids.size() <= 2 and hud.visible_group_titles() == PackedStringArray(["M3A3 Bradley"]),
		"buscar «bradley motor» deja el motor (y lo que dice «motor» del Bradley) (%s)" % ", ".join(ids))
	hud.set_entry_filter("BRADLEY DEFLAGRACION", false)
	ids = hud.visible_entry_ids()
	check(ids == PackedStringArray(["source:vehicle:bradley_m3a3:cookoff"]), "la búsqueda no distingue tildes ni mayúsculas (%s)" % ", ".join(ids))
	hud.set_entry_filter("zzz-nada", false)
	check(hud.visible_entry_ids().is_empty() and hud.visible_group_titles()[0].begins_with("Nada coincide"), "sin resultados la lista lo dice")
	hud.set_entry_filter("", true)
	ids = hud.visible_entry_ids()
	var all_missing := not ids.is_empty()
	for id in ids:
		var status := hud.entry_status(lab.controller.find_entry(id))
		all_missing = all_missing and status in [SoundEntryGroups.Status.MISSING, SoundEntryGroups.Status.PROVISIONAL]
	check(all_missing and ids.size() < total, "«Solo los que faltan» deja solo lo que falta (%d de %d)" % [ids.size(), total])
	var count := hud.find_child("EntryCount", true, false) as Label
	check(count != null and count.text.begins_with("Faltan "), "el contador dice cuántos faltan («%s»)" % (count.text if count != null else "-"))
	# Elegir algo escondido limpia los filtros.
	hud.select_entry("explosion:rgd5")
	var chosen := hud.selected_entry()
	check(chosen != null and chosen.id == "explosion:rgd5", "elegir un sonido escondido limpia el filtro y lo elige")
	hud.set_entry_filter("", false)
	# Plegar un grupo se recuerda al rehacer la lista.
	var tree_view := hud.find_child("EntryList", true, false) as Tree
	var first := tree_view.get_root().get_first_child()
	first.collapsed = true
	hud.refresh_entries()
	first = tree_view.get_root().get_first_child()
	check(first.collapsed, "un grupo plegado sigue plegado al rehacer la lista")
	first.collapsed = false
	hud.select_entry(ENGINE)
	check(hud.selected_entry() != null and hud.selected_entry().id == ENGINE, "se elige el motor")


func _test_entry_action(lab: SoundLab) -> void:
	var hud := lab.hud
	hud.select_entry(ENGINE)
	var action := hud.find_child("EntryAction", true, false) as Button
	check(action != null and action.is_visible_in_tree() and action.text.begins_with("Crear su sonido"), "el motor ofrece «Crear su sonido…» (%s)" % (action.text if action != null else "-"))
	hud.entry_action()
	var menu := hud.entry_menu()
	check(menu.visible and menu.item_count == 2, "«Crear su sonido…» muestra las dos maneras")
	menu.hide()
	hud.create_sound_for(ENGINE, 1)
	check(hud.page == "analyze" and hud.analyze_page().target_entry() != null and hud.analyze_page().target_entry().id == ENGINE,
		"«Recortando una grabación larga» abre Analizar con el motor como destino")
	hud.open_page("play")
	hud.create_sound_for(ENGINE, 0)
	check(hud.page == "tune", "«Con un archivo de sonido» abre Ajustar")
	# Cierra el selector de archivos que abrió Ajustar.
	for dialog in hud.find_children("*", "FileDialog", true, false):
		(dialog as FileDialog).hide()
	hud.open_page("play")


func _test_loop_preview(lab: SoundLab) -> void:
	var hud := lab.hud
	var controller := lab.controller
	hud.select_entry(ENGINE)
	var box := hud.find_child("LoopBox", true, false) as Control
	check(box != null and box.is_visible_in_tree(), "con el motor elegido se ve «Marcha del vehículo»")
	var engine := controller.find_entry(ENGINE)
	check(controller.start_loop_preview(engine, true) and controller.loop_preview_entries().size() == 2, "suenan motor y orugas juntos en bucle")
	controller.set_loop_throttle(0.0)
	controller.process(0.0)
	var engine_player := controller.loop_preview_player("vehicle:bradley_m3a3:engine")
	var tracks_player := controller.loop_preview_player("vehicle:bradley_m3a3:tracks")
	check(engine_player != null and absf(engine_player.pitch_scale - VehicleSounds.ENGINE_IDLE_PITCH) < 0.01, "parado: motor en ralentí (tono %.2f)" % (engine_player.pitch_scale if engine_player != null else -1.0))
	var definition := controller.definition_for(controller.find_entry(TRACKS))
	check(tracks_player != null and tracks_player.volume_db < definition.volume_db - 40.0, "parado: las orugas no suenan (%.1f dB)" % (tracks_player.volume_db if tracks_player != null else 0.0))
	controller.set_loop_throttle(1.0)
	check(absf(engine_player.pitch_scale - VehicleSounds.ENGINE_FULL_PITCH) < 0.01, "a fondo: motor agudo (tono %.2f)" % engine_player.pitch_scale)
	var expected := VehicleSounds.tracks_tone(controller.loop_speed_mps(engine))
	check(absf(tracks_player.pitch_scale - expected.y) < 0.01 and controller.loop_speed_mps(engine) > 5.0,
		"a fondo: orugas con el tono del juego a %.1f m/s" % controller.loop_speed_mps(engine))
	check(engine_player.stream is AudioStreamWAV and (engine_player.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED, "suena en bucle de verdad")
	hud.select_entry("explosion:rgd5")
	check(not controller.is_loop_preview(), "elegir otro sonido para el bucle")
	hud.select_entry(ENGINE)
	hud.toggle_loop_preview()
	check(controller.is_loop_preview(), "«Oír en bucle» lo hace sonar")
	hud.open_page("analyze")
	check(not controller.is_loop_preview(), "cambiar a otra página lo para")
	hud.open_page("play")
	controller.set_loop_throttle(0.35)


func _test_check_page(lab: SoundLab) -> void:
	var hud := lab.hud
	hud.open_page("check")
	await tree.process_frame
	var missing := hud.find_child("MissingSounds", true, false) as FoldableContainer
	check(missing != null and not missing.folded, "«Falta sonido» se ve abierta")
	var rows := missing.find_children("Missing_*", "Button", true, false) if missing != null else []
	check(rows.size() > 20, "una fila clicable por sonido que falta (%d)" % rows.size())
	if missing != null:
		missing.folded = true
	hud.open_page("play")
	hud.open_page("check")
	await tree.process_frame
	missing = hud.find_child("MissingSounds", true, false) as FoldableContainer
	check(missing != null and missing.folded and hud.find_children("MissingSounds*", "", true, false).size() == 1,
		"al rehacer Revisar se recuerda el plegado y no quedan copias")
	missing.folded = false
	var engine_row := missing.find_child("Missing_" + ENGINE.validate_node_name(), true, false) as Button
	check(engine_row != null and engine_row.text == "Motor", "la fila del motor está en su grupo")
	if engine_row != null:
		engine_row.pressed.emit()
		check(hud.page == "play" and hud.selected_entry() != null and hud.selected_entry().id == ENGINE and hud.entry_menu().visible,
			"clic en la fila: vuelve a Probar con el motor elegido y muestra cómo crearlo")
		hud.entry_menu().hide()


func _test_analyze(lab: SoundLab) -> void:
	var hud := lab.hud
	var page := hud.analyze_page()
	page.classifier = SoundSegmentClassifier.new()
	page.classifier.path = LIB_DIR.path_join("ejemplos.json")
	hud.open_page("analyze")
	check(page.find_child("AnalyzeStep1", true, false) != null, "se ven los tres pasos")
	var hint := page.find_child("AnalyzeStepHint", true, false) as Label
	check(hint != null and hint.text.begins_with("Paso 1"), "sin archivo, la ayuda dice el paso 1")
	check(page.open_file(_wav_path), "abre la grabación")
	page.analyze_now()
	check(hint.text.begins_with("Paso 2"), "analizada, la ayuda pasa al paso 2")
	var n := page.analysis.segments.size()
	# Elegir varios.
	page.select_segment(0)
	page.click_segment(3, true, false)
	check(str(page.selection()) == "[0, 1, 2, 3]", "Mayús+clic elige de corrido (%s)" % str(page.selection()))
	page.click_segment(1, false, true)
	check(str(page.selection()) == "[0, 2, 3]", "Ctrl+clic quita uno (%s)" % str(page.selection()))
	page.click_segment(5, false, true)
	check(str(page.selection()) == "[0, 2, 3, 5]" and page.selected == 5, "Ctrl+clic suma otro y queda como principal")
	var tree_view := page.find_child("AnalyzeTree", true, false) as Tree
	var tree_selected := 0
	var item := tree_view.get_next_selected(null)
	while item != null:
		tree_selected += 1
		item = tree_view.get_next_selected(item)
	check(tree_selected == 4, "la lista marca los 4 elegidos (%d)" % tree_selected)
	page.set_label(SoundRecordingAnalyzer.Kind.FAR_SHOT)
	var all_far := true
	for i in page.selection():
		all_far = all_far and page.analysis.segments[i].label == SoundRecordingAnalyzer.Kind.FAR_SHOT and page.analysis.segments[i].reviewed
	check(all_far and page.classifier.examples.size() == 4, "la tecla 3 marca los 4 como lejanos y aprende 4 ejemplos")
	check(hint.text.begins_with("Paso 3"), "con algo revisado, la ayuda pasa al paso 3")
	page.select_all_visible()
	check(page.selection().size() == n, "Ctrl+A elige todos (%d de %d)" % [page.selection().size(), n])
	# Filtro «Solo sin revisar».
	var filter := page.find_child("AnalyzeFilter", true, false) as OptionButton
	filter.select(filter.get_item_index(11))
	filter.item_selected.emit(filter.selected)
	check(tree_view.get_root().get_child_count() == n - 4, "«Solo sin revisar» esconde los revisados (%d)" % tree_view.get_root().get_child_count())
	filter.select(0)
	filter.item_selected.emit(0)
	# Bordes a mano desde la página (como la franja).
	var pair := -1
	for i in n - 1:
		if page.analysis.segments[i].has_onset and page.analysis.segments[i].end == page.analysis.segments[i + 1].start:
			pair = i
			break
	if pair >= 0:
		page.select_segment(pair)
		var hit := page.analysis.segments[pair]
		var target := hit.end + roundi(0.02 * page.clip.rate)
		page.drag_edge(pair, false, target)
		page.edge_drag_finished(pair)
		check(hit.end == target and page.analysis.segments[pair + 1].start == target, "arrastrar el borde mueve el corte y la cola")
		check(page.status_text().begins_with("Corte ajustado"), "y lo avisa («%s»)" % page.status_text())
		var end_spin := page.find_child("AnalyzeEnd", true, false) as SpinBox
		check(end_spin != null and absf(end_spin.value - float(target) / page.clip.rate) < 0.002, "el campo «Fin» muestra el corte nuevo")
	# Zoom de la franja.
	var lane := page.lane()
	lane.size = Vector2(800.0, 130.0)
	lane.show_all()
	var whole := lane.view_len
	lane.zoom_by(4.0, 8.0)
	check(absf(lane.view_len - whole / 4.0) < 0.01 and lane.view_start <= 8.0 and lane.view_start + lane.view_len >= 8.0, "la rueda acerca alrededor del mouse")
	var before := lane.view_start
	lane.pan_by(1.0)
	check(lane.view_start > before, "y se puede mover")
	lane.zoom_by(1000.0, 8.0)
	check(lane.view_len >= SoundAnalyzeLane.MIN_VIEW_S - 0.0001, "con un tope de acercamiento")
	page.show_all()
	check(absf(lane.view_len - whole) < 0.01 and lane.view_start == 0.0, "«Ver todo» vuelve a toda la grabación")
	# Guardar los elegidos en una ficha nueva desde el diálogo (el motor del Bradley vino de «Probar»).
	var engine := lab.controller.find_entry(ENGINE)
	page.set_target_entry(engine)
	var near := page.indices_of(SoundRecordingAnalyzer.Kind.NEAR_SHOT)
	page.select_segment(near[0])
	page.click_segment(near[1], false, true)
	var save_kind := page.find_child("AnalyzeSaveKind", true, false) as OptionButton
	save_kind.select(save_kind.get_item_index(SoundAnalyzePage.SAVE_SELECTED))
	check(save_kind.get_item_text(save_kind.selected).contains("(2)"), "«Guardar» ofrece los 2 elegidos")
	page.ask_save()
	var dialog := page.destination_dialog()
	check(dialog.visible and dialog.is_new_mode() and dialog.selected_new_entry() == engine, "el diálogo abre en «En una ficha nueva» con el motor ya elegido")
	var layer_list := dialog.find_child("TargetLayer", true, false) as OptionButton
	check(layer_list != null and layer_list.item_count == 1, "el motor (bucle) solo tiene la capa principal")
	dialog.confirm()
	var definition := hud.tuning.definition_for(engine)
	check(definition != null and definition.variants.size() == 2 and definition.source_ids.has("vehicle:bradley_m3a3:engine"),
		"se crea la ficha del motor con los 2 elegidos (%d)" % (definition.variants.size() if definition != null else -1))
	check(lab.controller.uses_recordings(engine) and hud.entry_status(engine) == SoundEntryGroups.Status.HAS_SOUND, "y en Probar ya dice «con sonido»")
	check(page.find_child("AnalyzeStep3", true, false) != null and (page.find_child("AnalyzeStep3", true, false) as Label).text.begins_with("✓"), "el paso 3 queda hecho")
	# Con fichas, el diálogo también deja elegir una que ya existe.
	page.select_segment(page.indices_of(SoundRecordingAnalyzer.Kind.TAIL)[0])
	page.ask_save()
	check(dialog.visible and not dialog.is_new_mode(), "sin destino pedido, el diálogo propone una ficha que ya existe")
	dialog.choose(definition, SoundEventDefinition.LAYER_MAIN)
	dialog.confirm()
	check(definition.variants.size() == 3, "y guarda ahí el trozo elegido (%d)" % definition.variants.size())
	hud.open_page("play")


## Archivos soltados desde Windows: el mismo diálogo crea la ficha de un sonido que falta.
func _test_drop_new_definition(lab: SoundLab) -> void:
	var hud := lab.hud
	var paths := PackedStringArray()
	for k in 2:
		var path := LIB_DIR.path_join("src/golpe_%d.wav" % k)
		SoundWavTools.write_wav(AnalyzerSuite.make_clip().slice(0, 24000), path, 16)
		paths.append(ProjectSettings.globalize_path(path))
	var rgd := lab.controller.find_entry("explosion:rgd5")
	hud.select_entry("explosion:rgd5")
	check(hud.ask_import(paths), "soltar 2 archivos abre el diálogo")
	var dialog := hud.drop_dialog()
	check(dialog.choose_new(rgd, SoundEventDefinition.LAYER_TAIL), "se elige «En una ficha nueva» para la granada RGD-5")
	dialog.confirm()
	var definition := hud.tuning.definition_for(rgd)
	check(definition != null and definition.variants.size() == 1 and definition.tail_variants.size() == 1,
		"la ficha nueva tiene el primero como principal y el otro en la cola (%s)" % ("%d/%d" % [definition.variants.size(), definition.tail_variants.size()] if definition != null else "-"))


## «Borrar» (pedido del usuario): en Ajustar, Biblioteca, Analizar y Probar, en un paso, a la Papelera y con
## «Deshacer» (aviso o Ctrl+Z); varios a la vez; quitar el sonido de una fuente la deja en «falta» sin borrar las
## grabaciones que usa otra.
func _test_delete(lab: SoundLab) -> void:
	var hud := lab.hud
	var toast := hud.undo_toast()
	var tuning := hud.tuning
	# Ajustar: «Borrar» un archivo de la cola de la RGD-5.
	var rgd := lab.controller.find_entry("explosion:rgd5")
	hud.select_entry(rgd.id)
	var definition := tuning.definition_for(rgd)
	var tail := tuning.files(definition, SoundEventDefinition.LAYER_TAIL)
	var tune := hud.tune_page()
	tune.show_entry(rgd)
	var steps := toast.steps_count()
	check(tail.size() == 1 and tune.remove_file(SoundEventDefinition.LAYER_TAIL, tail[0]), "Ajustar: «Borrar» quita el archivo de la cola")
	check(definition.tail_variants.is_empty() and not FileAccess.file_exists(tail[0]) and _in_trash(definition.folder, tail[0].get_file()),
		"el archivo fue a la Papelera (no se destruyó)")
	check(toast.visible and toast.steps_count() == steps + 1 and toast.text().begins_with("Borrado"), "el aviso dice qué se borró y trae «Deshacer» («%s»)" % toast.text())
	check(not toast.undo_last().is_empty() and FileAccess.file_exists(tail[0]) and definition.tail_variants.size() == 1, "«Deshacer» lo devuelve a su capa")
	var main := tuning.files(definition, SoundEventDefinition.LAYER_MAIN)
	var remove := _file_button(tune, main[0].get_file(), "Remove")
	check(remove != null and remove.disabled, "la única grabación principal no se puede borrar (el botón lo explica)")
	check(tuning.remove_files(main)["removed"].is_empty() and FileAccess.file_exists(main[0]), "y aunque se pida, queda")
	# Biblioteca: varios a la vez (Supr) y deshacer con Ctrl+Z.
	var engine := lab.controller.find_entry(ENGINE)
	var engine_def := tuning.definition_for(engine)
	var mains := tuning.files(engine_def, SoundEventDefinition.LAYER_MAIN)
	hud.open_page("library")
	var library := hud.library_page()
	library.refresh()
	var two := PackedStringArray([mains[1], mains[2]])
	check(library.select_paths(two) == 2, "Biblioteca: se eligen 2 archivos del motor")
	var delete_button := library.find_child("LibraryDelete", true, false) as Button
	check(delete_button != null and not delete_button.disabled and delete_button.text.contains("2"), "el botón dice «Borrar 2» («%s»)" % (delete_button.text if delete_button != null else "-"))
	check(library.handle_key(_key(KEY_DELETE)) and engine_def.variants.size() == 1 and _in_trash(engine_def.folder, mains[1].get_file()) and _in_trash(engine_def.folder, mains[2].get_file()),
		"Supr manda los 2 a la Papelera (queda %d)" % engine_def.variants.size())
	hud._input(_key(KEY_Z, true))
	check(engine_def.variants.size() == 3 and FileAccess.file_exists(mains[1]) and FileAccess.file_exists(mains[2]), "Ctrl+Z los devuelve a los 2 (%d)" % engine_def.variants.size())
	# La ficha entera elegida: se borra todo menos la última principal.
	library.select_paths(mains)
	check(library.delete_selected() == 2 and engine_def.variants.size() == 1, "elegir las 3 principales borra 2 y deja la última")
	check(not toast.undo_last().is_empty() and engine_def.variants.size() == 3, "y se deshace igual")
	# Analizar: trozos fuera de la lista y de vuelta.
	hud.open_page("analyze")
	var page := hud.analyze_page()
	var count := page.analysis.segments.size()
	var second_label := page.analysis.segments[1].label
	page.select_segment(0)
	page.click_segment(1, false, true)
	check(page.handle_key(_key(KEY_DELETE)) and page.analysis.segments.size() == count - 2, "Analizar: Supr saca los 2 trozos elegidos (%d → %d)" % [count, page.analysis.segments.size()])
	check(not toast.undo_last().is_empty() and page.analysis.segments.size() == count and page.analysis.segments[1].label == second_label and str(page.selection()) == "[0, 1]",
		"«Deshacer» los devuelve tal cual y elegidos")
	# Probar: quitar el sonido de una fuente cuya ficha no comparte nadie (RGD-5): vuelve a «falta».
	hud.open_page("play")
	hud.select_entry(rgd.id)
	var unassign := hud.find_child("EntryUnassign", true, false) as Button
	check(unassign != null and unassign.visible, "Probar: «Quitar su sonido» se ve en la RGD-5")
	var folder := definition.folder
	var tres := definition.resource_path
	hud._input(_key(KEY_DELETE))
	check(tuning.definition_for(rgd) == null and hud.entry_status(rgd) == SoundEntryGroups.Status.MISSING and tuning.can_create(rgd),
		"Supr la deja en «falta» y se le puede crear otra (%s, %d, %s)" % [str(tuning.definition_for(rgd)), hud.entry_status(rgd), str(tuning.can_create(rgd))])
	check(not FileAccess.file_exists(tres) and _in_trash(folder, tres.get_file()) and _in_trash(folder, main[0].get_file()), "su ficha y sus grabaciones están en la Papelera")
	check(not toast.undo_last().is_empty() and tuning.definition_for(rgd) != null and tuning.definition_for(rgd).variants.size() == 1, "«Deshacer» la devuelve con sus grabaciones")
	# Ficha compartida: el motor también suena en las orugas; quitarle el sonido a las orugas no toca las grabaciones.
	var tracks := lab.controller.find_entry(TRACKS)
	engine_def = tuning.definition_for(engine)
	engine_def.source_ids.append(tracks.source_key())
	check(tuning.writer.save_definition(engine_def) == OK, "el motor se une también a las orugas")
	tuning.reload_keep_edits()
	hud.select_entry(tracks.id)
	check(tuning.definition_for(tracks) == tuning.definition_for(engine), "las orugas usan la ficha del motor")
	check(hud.unassign_selected() and tuning.definition_for(tracks) == null and hud.entry_status(tracks) == SoundEntryGroups.Status.MISSING,
		"quitar el sonido de las orugas las deja en «falta»")
	engine_def = tuning.definition_for(engine)
	check(engine_def != null and engine_def.variants.size() == 3 and FileAccess.file_exists(mains[0]), "el motor sigue con sus 3 grabaciones (no se borró nada)")
	check(not toast.undo_last().is_empty() and tuning.definition_for(tracks) == tuning.definition_for(engine), "«Deshacer» une otra vez las orugas")
	tuning.unassign(tracks)


func _file_button(tune: SoundTunePage, file: String, button: String) -> Button:
	var row := tune.find_child("File_" + file.get_basename(), true, false)
	return row.find_child(button, true, false) as Button if row != null else null


static func _in_trash(folder: String, file: String) -> bool:
	return _find_file(folder.path_join(SoundLibraryWriter.REMOVED_DIR), file)


static func _find_file(dir: String, file: String) -> bool:
	if FileAccess.file_exists(dir.path_join(file)):
		return true
	for sub in DirAccess.get_directories_at(dir):
		if _find_file(dir.path_join(sub), file):
			return true
	return false


static func _key(code: Key, ctrl: bool = false) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.ctrl_pressed = ctrl
	key.pressed = true
	return key


## Nada se sale de la pantalla en la ventana de las pruebas (1152×648, la más chica).
func _test_layout(lab: SoundLab) -> void:
	var hud := lab.hud
	var view := Rect2(Vector2.ZERO, hud.get_viewport().get_visible_rect().size)
	hud.open_page("analyze")
	for i in 3:
		await tree.process_frame
	var page := hud.analyze_page()
	var inside := true
	var bad := PackedStringArray()
	for node_name: String in ["AnalyzeSave", "AnalyzeSide", "AnalyzeTree", "AnalyzeLane", "AnalyzeRun", "AnalyzeSaveRow"]:
		var control := page.find_child(node_name, true, false) as Control
		var rect := control.get_global_rect() if control != null else Rect2()
		if control == null or not view.encloses(rect.grow(-0.5)) or rect.size.y < 8.0:
			inside = false
			bad.append("%s %s" % [node_name, str(rect)])
	check(inside, "Analizar entra entera en %s (%s)" % [str(view.size), ", ".join(bad)])
	hud.open_page("play")
	for i in 3:
		await tree.process_frame
	var right := hud.find_child("RightPanel", true, false) as Control
	var list := hud.find_child("EntryList", true, false) as Control
	check(list != null and right.get_global_rect().grow(0.5).encloses(list.get_global_rect()), "la lista de Probar entra en el panel derecho")


func _cleanup() -> void:
	_remove_tree(ProjectSettings.globalize_path(LIB_DIR))


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for sub in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)

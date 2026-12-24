extends SceneTree

## JUG-196: capturas del laboratorio de sonido a un tamaño exacto, con el escalado de la interfaz
## (canvas_items + expand y la corrección de UiScale), aunque el monitor sea más chico. Mismo mecanismo
## que tools/capture_ui_scale.gd (SubViewport con size_2d_override).
## Uso: Godot --path . --script res://tools/capture_sound_lab.gd -- <carpeta> <ancho>x<alto>
## Guarda sonido_<estado>_<ancho>.png y avisa de textos cortados y paneles que se pisan.
## JUG-203: con un tercer argumento `jug203` solo saca las capturas de la cola grabada y la lejana.
## JUG-205: con `jug205`, Biblioteca, soltar archivos, «Guardar en…», variantes, probar en el juego y Papelera.
## JUG-207: con `jug207`, Biblioteca (columnas de revisión, estrellas, notas, filtro de avisos, aplicar a
## varios, versiones anteriores) y Editor (efectos con escuchar antes, ecualizador, velocidad y tono,
## revisión, este archivo y espectro).
## JUG-213: con `jug213`, Biblioteca con duración e historial de «Deshacer lo último», Ajustar con pestañas
## de perillas (Básico y Firma y ráfaga), Papelera con versiones de fichas y reemplazar varios a la vez.
## JUG-204: con `jug204`, solo las del editor de audio (vacío, onda con selección, ráfaga con marcas,
## saturación, diálogo de guardar trozos, exportar y «Editar…» en Ajustar).

const SCENE: String = "res://content/maps/labs/lab_sound.tscn"
## JUG-199: las fichas y grabaciones de las capturas van a una carpeta temporal (nunca a assets/sound).
const CAPTURE_ROOT: String = "user://jug199_capture"

var _view: SubViewport


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Uso: -- <carpeta> <ancho>x<alto>")
		quit(1)
		return
	var out_dir := args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var parts := args[1].split("x")
	var target := Vector2i(int(parts[0]), int(parts[1]))
	var base := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	var scale := UiScale.final_scale(Vector2(target), base)
	var logical := Vector2i((Vector2(target) / scale).round())
	_view = SubViewport.new()
	_view.size = target
	_view.size_2d_override = logical
	_view.size_2d_override_stretch = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.audio_listener_enable_3d = true
	# JUG-199: los diálogos (origen de la grabación) se dibujan dentro de la captura.
	_view.gui_embed_subwindows = true
	root.add_child(_view)
	print("[CAPTURE] laboratorio de sonido a %s: área lógica %s (escala %.3f)" % [target, logical, scale])
	_wipe(CAPTURE_ROOT)
	DirAccess.make_dir_recursive_absolute(CAPTURE_ROOT.path_join("src"))
	var lab := (load(SCENE) as PackedScene).instantiate() as SoundLab
	lab.sound.library_root = CAPTURE_ROOT.path_join("sound")
	_view.add_child(lab)
	await _frames(10)
	lab.camera.distance = 45.0
	await _frames(4)
	if args.size() >= 3 and args[2] == "jug204":
		await _capture_jug204(lab, out_dir, target)
		lab.controller.close()
		_wipe(CAPTURE_ROOT)
		quit()
		return
	if args.size() >= 3 and args[2] == "jug213":
		await _capture_jug213(lab, out_dir, target)
		lab.controller.close()
		_wipe(CAPTURE_ROOT)
		quit()
		return
	if args.size() >= 3 and args[2] == "jug207":
		await _capture_jug207(lab, out_dir, target)
		lab.controller.close()
		_wipe(CAPTURE_ROOT)
		quit()
		return
	if args.size() >= 3 and args[2] == "jug205":
		await _capture_jug205(lab, out_dir, target)
		lab.controller.close()
		_wipe(CAPTURE_ROOT)
		quit()
		return
	if args.size() >= 3 and args[2] == "jug203":
		await _capture_jug203(lab, out_dir, target)
		lab.controller.close()
		_wipe(CAPTURE_ROOT)
		quit()
		return
	await _save(out_dir, "sonido_inicio_%d.png" % target.x)
	# Granada a 420 m adelante a la izquierda, a medio camino (la línea «ahora» antes de que llegue).
	lab.hud.select_entry("explosion:rgd5")
	lab.controller.place_relative(420.0, -0.6)
	lab.hud.fire_once()
	await _seconds(0.7)
	_report(lab, "explosión en camino")
	await _save(out_dir, "sonido_explosion_%d.png" % target.x)
	await _seconds(1.2)
	await _save(out_dir, "sonido_explosion_llego_%d.png" % target.x)
	# Fusil a 150 m a la derecha, bala que pasa al lado: crack, estampido e impacto.
	lab.hud.select_entry("weapon:rifle_provisional")
	lab.controller.place_relative(150.0, 1.2)
	lab.controller.aim = SoundLabController.Aim.PAST_LISTENER
	lab.controller.place_source(lab.controller.source_position)
	lab.hud.fire_once()
	await _seconds(0.9)
	_report(lab, "fusil")
	await _save(out_dir, "sonido_fusil_%d.png" % target.x)
	# Tiroteo de prueba.
	lab.hud.toggle_firefight()
	await _seconds(2.0)
	await _save(out_dir, "sonido_tiroteo_%d.png" % target.x)
	lab.controller.stop()
	# Página Revisar.
	lab.hud.open_page("check")
	await _frames(6)
	_report(lab, "revisar")
	await _save(out_dir, "sonido_revisar_%d.png" % target.x)
	await _capture_jug199(lab, out_dir, target)
	await _capture_jug201(lab, out_dir, target)
	await _capture_jug203(lab, out_dir, target)
	await _capture_jug204(lab, out_dir, target)
	lab.controller.close()
	_wipe(CAPTURE_ROOT)
	quit()


## JUG-199: fuego indirecto (en vuelo y al caer) y la página Ajustar (sin ficha, perillas, grabaciones,
## diálogo de origen) y Revisar después de los cambios.
func _capture_jug199(lab: SoundLab, out_dir: String, target: Vector2i) -> void:
	var hud := lab.hud
	hud.open_page("play")
	hud.select_entry("explosion:mortar_82")
	lab.controller.place_relative(180.0, -0.4)
	lab.controller.arrival = SoundLabController.Arrival.QUICK
	hud.fire_once()
	await _seconds(1.9)
	_report(lab, "mortero en vuelo")
	await _save(out_dir, "sonido_vuelo_%d.png" % target.x)
	await _seconds(3.0)
	_report(lab, "mortero cayó")
	await _save(out_dir, "sonido_vuelo_cayo_%d.png" % target.x)
	# Ajustar sin ficha.
	hud.open_page("tune")
	await _frames(4)
	_report(lab, "ajustar sin ficha")
	await _save(out_dir, "sonido_ajustar_sin_ficha_%d.png" % target.x)
	# Ficha creada con grabaciones de prueba (como si el usuario las eligiera).
	var src := CAPTURE_ROOT.path_join("src")
	TestTones.boom(0).save_to_wav(src.path_join("mortero_cerca.wav"))
	TestTones.boom(1).save_to_wav(src.path_join("mortero_cerca_2.wav"))
	TestTones.launch(ExplosiveDefinition.LaunchKind.MORTAR, 0).save_to_wav(src.path_join("mortero_lejos.wav"))
	var entry := lab.controller.find_entry("explosion:mortar_82")
	var origin := {"fuente": "Grabación propia", "autor": "", "licencia": "propia"}
	var definition := hud.tuning.create_definition(entry, src.path_join("mortero_cerca.wav"), origin)
	hud.tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, src.path_join("mortero_cerca_2.wav"), origin)
	hud.tuning.add_file(definition, SoundEventDefinition.LAYER_LAUNCH, src.path_join("mortero_lejos.wav"),
		{"fuente": "Recorte de video", "autor": "", "licencia": "desconocido"})
	var page := hud.find_child("TunePage", true, false) as SoundTunePage
	page.show_entry(entry)
	page.set_knob("volume_db", definition.volume_db + 3.0)
	page.show_message("Agregado como launch_01.wav. Disparalo para oírlo.")
	await _frames(6)
	_report(lab, "ajustar perillas")
	await _save(out_dir, "sonido_ajustar_%d.png" % target.x)
	var scroll := hud.find_child("RightPanel", true, false).find_child("Scroll", true, false) as ScrollContainer
	scroll.scroll_vertical = int((page.find_child("Layer_main", true, false) as Control).position.y + page.position.y)
	await _frames(6)
	_report(lab, "ajustar grabaciones")
	await _save(out_dir, "sonido_ajustar_grabaciones_%d.png" % target.x)
	page.file_chosen(src.path_join("mortero_cerca_2.wav"))
	await _frames(6)
	await _save(out_dir, "sonido_origen_%d.png" % target.x)
	page.origin_dialog().hide()
	hud.tuning.revert(definition)
	scroll.scroll_vertical = 0
	hud.open_page("check")
	await _frames(6)
	_report(lab, "revisar con ficha")
	await _save(out_dir, "sonido_revisar_ficha_%d.png" % target.x)


## JUG-201: andanada del Grad (en vuelo y al caer, línea de tiempo agrupada), un Ogg con «Convertir a
## WAV para poder ajustar» y la lista «Versiones guardadas».
func _capture_jug201(lab: SoundLab, out_dir: String, target: Vector2i) -> void:
	var hud := lab.hud
	hud.open_page("play")
	hud.select_entry("explosion:grad_122")
	lab.controller.place_relative(250.0, 0.5)
	lab.controller.arrival = SoundLabController.Arrival.QUICK
	lab.controller.full_salvo = true
	hud.fire_once()
	await _seconds(6.0)
	_report(lab, "andanada en vuelo")
	await _save(out_dir, "sonido_andanada_%d.png" % target.x)
	await _seconds(5.0)
	_report(lab, "andanada cayó")
	await _save(out_dir, "sonido_andanada_cayo_%d.png" % target.x)
	# Ajustar: el mortero con un Ogg en la capa principal.
	var entry := lab.controller.find_entry("explosion:mortar_82")
	hud.select_entry("explosion:mortar_82")
	var definition := hud.tuning.definition_for(entry)
	var src := CAPTURE_ROOT.path_join("src")
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/sound/tone_mono.ogg"), ProjectSettings.globalize_path(src.path_join("tono.ogg")))
	hud.tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, src.path_join("tono.ogg"), {"fuente": "Video", "autor": "", "licencia": "propia"})
	hud.open_page("tune")
	var page := hud.find_child("TunePage", true, false) as SoundTunePage
	page.rebuild()
	await _frames(6)
	var scroll := hud.find_child("RightPanel", true, false).find_child("Scroll", true, false) as ScrollContainer
	scroll.scroll_vertical = int((page.find_child("Layer_main", true, false) as Control).position.y + page.position.y)
	await _frames(6)
	_report(lab, "ajustar ogg")
	await _save(out_dir, "sonido_ajustar_ogg_%d.png" % target.x)
	# Versiones guardadas: tres guardados con perillas distintas.
	for change: Array in [["volume_db", -3.0], ["audible_range_m", 2500.0], ["volume_variation_db", 2.0]]:
		if str(change[0]) in definition:
			page.set_knob(str(change[0]), float(change[1]))
			page.save()
	page.rebuild()
	(page.find_child("VersionsBox", true, false) as FoldableContainer).folded = false
	page.show_message("Guardada en mortar_82.tres. La versión anterior quedó en «Versiones guardadas».")
	await _frames(6)
	scroll.scroll_vertical = int((page.find_child("SaveButton", true, false) as Control).position.y + page.position.y) - 40
	await _frames(6)
	_report(lab, "versiones guardadas")
	await _save(out_dir, "sonido_versiones_%d.png" % target.x)
	scroll.scroll_vertical = 0


## JUG-203: ficha del fusil con disparo, cola grabada y grabación lejana (sonidos de prueba, en la carpeta
## temporal), «Eco» en «sin eco» y el impacto apagado: «Lo que se oyó» a 60 m (principal + cola grabada)
## y a 900 m (la lejana), y las perillas nuevas de Ajustar.
func _capture_jug203(lab: SoundLab, out_dir: String, target: Vector2i) -> void:
	var hud := lab.hud
	var src := CAPTURE_ROOT.path_join("src")
	DirAccess.make_dir_recursive_absolute(src)
	TestTones.shot(0).save_to_wav(src.path_join("fusil.wav"))
	TestTones.boom(1).save_to_wav(src.path_join("fusil_cola.wav"))
	TestTones.boom(2).save_to_wav(src.path_join("fusil_lejos.wav"))
	var entry := lab.controller.find_entry("weapon:rifle_provisional")
	var origin := {"fuente": "Grabación propia", "autor": "", "licencia": "propia"}
	var definition := hud.tuning.definition_for(entry)
	if definition == null:
		definition = hud.tuning.create_definition(entry, src.path_join("fusil.wav"), origin)
	hud.tuning.add_file(definition, SoundEventDefinition.LAYER_TAIL, src.path_join("fusil_cola.wav"), origin)
	hud.tuning.add_file(definition, SoundEventDefinition.LAYER_FAR, src.path_join("fusil_lejos.wav"), origin)
	hud.tuning.set_value(definition, "echo_amount", 0.0)
	hud.open_page("play")
	hud.select_entry("weapon:rifle_provisional")
	(hud.find_child("ImpactCheck", true, false) as CheckBox).button_pressed = false
	lab.controller.aim = SoundLabController.Aim.PAST_LISTENER
	lab.controller.place_relative(60.0, 0.9)
	hud.fire_once()
	# La casilla «Impacto de la bala» queda abajo del panel derecho: se baja hasta ella.
	var play_scroll := hud.find_child("RightPanel", true, false).find_child("Scroll", true, false) as ScrollContainer
	await _seconds(0.6)
	play_scroll.scroll_vertical = int(play_scroll.get_v_scroll_bar().max_value)
	await _frames(3)
	_report(lab, "cola grabada")
	await _save(out_dir, "sonido_cola_%d.png" % target.x)
	lab.controller.place_relative(900.0, -0.5)
	hud.fire_once()
	await _seconds(3.0)
	_report(lab, "lejana")
	await _save(out_dir, "sonido_lejana_%d.png" % target.x)
	play_scroll.scroll_vertical = 0
	hud.open_page("tune")
	var page := hud.find_child("TunePage", true, false) as SoundTunePage
	page.show_entry(entry)
	await _frames(6)
	var scroll := hud.find_child("RightPanel", true, false).find_child("Scroll", true, false) as ScrollContainer
	scroll.scroll_vertical = int((page.find_child("Knob_echo_amount", true, false) as Control).position.y + page.position.y) - 20
	await _frames(6)
	_report(lab, "ajustar cola y lejana")
	await _save(out_dir, "sonido_ajustar_cola_lejana_%d.png" % target.x)
	scroll.scroll_vertical = 0
	hud.tuning.revert(definition)
	(hud.find_child("ImpactCheck", true, false) as CheckBox).button_pressed = true


## JUG-204: el editor de audio con una ráfaga de prueba de 8 disparos (estéreo) en la ficha del fusil.
func _capture_jug204(lab: SoundLab, out_dir: String, target: Vector2i) -> void:
	var hud := lab.hud
	var src := CAPTURE_ROOT.path_join("src")
	DirAccess.make_dir_recursive_absolute(src)
	var burst_path := src.path_join("rafaga_ak.wav")
	SoundWavTools.write_wav(_burst(8, 0.105), burst_path, 16)
	var entry := lab.controller.find_entry("weapon:rifle_provisional")
	var origin := {"fuente": "Video de práctica de tiro", "autor": "", "licencia": "desconocido"}
	var definition := hud.tuning.definition_for(entry)
	if definition == null:
		definition = hud.tuning.create_definition(entry, burst_path, origin)
	else:
		hud.tuning.add_file(definition, SoundEventDefinition.LAYER_MAIN, burst_path, origin)
	hud.select_entry("weapon:rifle_provisional")
	var editor := hud.editor_page()
	hud.open_page("edit")
	await _frames(6)
	_report(lab, "editor vacío")
	await _save(out_dir, "sonido_editor_vacio_%d.png" % target.x)
	# «Editar…» en Ajustar.
	hud.open_page("tune")
	var page := hud.find_child("TunePage", true, false) as SoundTunePage
	page.show_entry(entry)
	await _frames(6)
	var scroll := hud.find_child("RightPanel", true, false).find_child("Scroll", true, false) as ScrollContainer
	var files := SoundLibrary.audio_files(definition.folder, SoundEventDefinition.LAYER_MAIN)
	var file_path := files[files.size() - 1]
	var row := page.find_child("File_" + file_path.get_file().get_basename(), true, false) as Control
	scroll.scroll_vertical = int(row.global_position.y - scroll.global_position.y + scroll.scroll_vertical) - 60
	await _frames(6)
	_report(lab, "ajustar con editar")
	await _save(out_dir, "sonido_ajustar_editar_%d.png" % target.x)
	scroll.scroll_vertical = 0
	hud.edit_file(definition, SoundEventDefinition.LAYER_MAIN, file_path)
	editor.session.wait()
	await _frames(6)
	editor.session.set_selection(roundi(0.37 * 48000), roundi(0.58 * 48000))
	await _frames(4)
	_report(lab, "editor con selección")
	await _save(out_dir, "sonido_editor_onda_%d.png" % target.x)
	editor.session.clear_selection()
	editor.detect_hits()
	editor.preview_piece(2)
	(editor.find_child("PiecesList", true, false) as ItemList).select(2)
	await _frames(8)
	_report(lab, "editor ráfaga")
	await _save(out_dir, "sonido_editor_rafaga_%d.png" % target.x)
	editor.stop()
	editor.ask_save_pieces()
	await _frames(6)
	await _save(out_dir, "sonido_editor_guardar_trozos_%d.png" % target.x)
	editor.target_dialog().hide()
	editor.session.set_selection(roundi(0.15 * 48000), roundi(0.5 * 48000))
	editor.session.apply_effect("gain", 12.0)
	editor.session.wait()
	editor.show_message("Ganancia: listo.")
	await _frames(6)
	_report(lab, "editor satura")
	await _save(out_dir, "sonido_editor_satura_%d.png" % target.x)
	editor.ask_export()
	await _frames(6)
	await _save(out_dir, "sonido_editor_exportar_%d.png" % target.x)
	(editor.find_child("ExportOptions", true, false) as Window).hide()
	editor.session.undo()
	hud.open_page("play")


## JUG-205: Biblioteca (con los filtros), diálogo de destino al soltar archivos, «Guardar en…» con
## reemplazo, Papelera, «Crear variantes…» y «Probar en el juego…».
func _capture_jug205(lab: SoundLab, out_dir: String, target: Vector2i) -> void:
	var hud := lab.hud
	var tuning := hud.tuning
	var src := CAPTURE_ROOT.path_join("src")
	DirAccess.make_dir_recursive_absolute(src)
	var burst_path := src.path_join("rafaga_ak.wav")
	SoundWavTools.write_wav(_burst(6, 0.105), burst_path, 16)
	var rifle := tuning.create_definition(lab.controller.find_entry("weapon:rifle_provisional"), burst_path,
		{"fuente": "Video de práctica de tiro", "autor": "Canal X", "licencia": "propia"})
	var editor := hud.editor_page()
	# La ráfaga cortada en 6 disparos (variantes), una cola y una lejana.
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)[0])
	editor.session.wait()
	editor.detect_hits()
	editor.session.save_pieces(tuning, rifle, SoundEventDefinition.LAYER_MAIN, {"fuente": "Video de práctica de tiro", "autor": "Canal X", "licencia": "propia"}, true, true, false)
	editor.session.wait()
	tuning.add_file(rifle, SoundEventDefinition.LAYER_TAIL, burst_path, {"fuente": "Grabación propia", "licencia": "propia"})
	var boom_entry := lab.controller.find_entry("explosion:rgd5")
	var tone_path := src.path_join("explosion.wav")
	SoundWavTools.write_wav(_burst(1, 0.2), tone_path, 16)
	var boom := tuning.create_definition(boom_entry, tone_path, {"fuente": "freesound.org", "autor": "usuario123", "licencia": "CC0"})
	tuning.add_file(boom, SoundEventDefinition.LAYER_MAIN, tone_path, {"fuente": "freesound.org", "licencia": "CC0"})
	# Algo en la papelera: un disparo quitado y la cola reemplazada.
	var mains := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	tuning.remove_file(rifle, SoundEventDefinition.LAYER_MAIN, mains[0])
	tuning.remove_file(rifle, SoundEventDefinition.LAYER_MAIN, mains[3])
	var tails := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_TAIL)
	tuning.replace_file(rifle, SoundEventDefinition.LAYER_TAIL, tails[0], tone_path, {"fuente": "Grabación propia", "licencia": "propia"})
	hud.reload_sounds()
	hud.open_page("library")
	var library := hud.library_page()
	await _frames(6)
	var shown := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	library.select_path(shown[1])
	await _frames(4)
	_report(lab, "biblioteca")
	await _save(out_dir, "sonido_biblioteca_%d.png" % target.x)
	library.set_missing_only(true)
	await _frames(4)
	_report(lab, "biblioteca sin grabación")
	await _save(out_dir, "sonido_biblioteca_faltan_%d.png" % target.x)
	library.set_missing_only(false)
	await _frames(4)
	# Soltar dos archivos sobre la capa «Lejana» del fusil.
	var far_item := library.item_for_layer(rifle, SoundEventDefinition.LAYER_FAR)
	var point := library.tree().get_global_rect().position + library.tree().get_item_area_rect(far_item).get_center()
	hud.handle_dropped_files(PackedStringArray(["C:/Users/usuario/Descargas/ak_lejos_01.ogg", "C:/Users/usuario/Descargas/ak_lejos_02.mp3"]), point)
	await _frames(6)
	await _save(out_dir, "sonido_soltar_archivos_%d.png" % target.x)
	hud.drop_dialog().hide()
	# «Guardar en…» otra ficha, reemplazando un archivo.
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, shown[1])
	editor.session.wait()
	editor.session.select_all()
	editor.session.apply_effect("gain", -3.0)
	await _frames(4)
	_report(lab, "editor con botones nuevos")
	await _save(out_dir, "sonido_editor_jug205_%d.png" % target.x)
	editor.ask_save_variant()
	var boom_mains := SoundLibrary.audio_files(boom.folder, SoundEventDefinition.LAYER_MAIN)
	editor.target_dialog().choose(boom, SoundEventDefinition.LAYER_MAIN, boom_mains[1])
	await _frames(6)
	await _save(out_dir, "sonido_guardar_en_%d.png" % target.x)
	editor.target_dialog().hide()
	# Crear variantes (si la herramienta ya está) y Probar en el juego.
	editor.ask_variants()
	if SoundEditorPage.variant_maker() != null:
		editor.make_variants(4, 0.6, 205)
		editor.session.wait()
	await _frames(6)
	await _save(out_dir, "sonido_crear_variantes_%d.png" % target.x)
	editor.variants_dialog().hide()
	editor.ask_audition()
	await _frames(6)
	await _save(out_dir, "sonido_probar_en_juego_%d.png" % target.x)
	editor.audition_dialog().hide()
	editor.session.undo()
	# Papelera.
	hud.open_page("trash")
	var trash := hud.trash_page()
	await _frames(4)
	if not trash.entries().is_empty():
		trash.select_path(str(trash.entries()[0]["path"]))
	await _frames(4)
	_report(lab, "papelera")
	await _save(out_dir, "sonido_papelera_%d.png" % target.x)
	hud.open_page("play")


## JUG-207: ficha del fusil con disparos de distinto volumen (uno satura, otro muy bajo), una cola con
## silencio al principio, notas y estrellas, dos versiones guardadas de un archivo.
func _capture_jug207(lab: SoundLab, out_dir: String, target: Vector2i) -> void:
	var hud := lab.hud
	var tuning := hud.tuning
	var src := CAPTURE_ROOT.path_join("src")
	DirAccess.make_dir_recursive_absolute(src)
	var origin := {"fuente": "Video de práctica de tiro", "autor": "Canal X", "licencia": "propia"}
	var levels := [0.55, 0.7, 1.7, 0.08, 0.6]
	var paths := PackedStringArray()
	for i in levels.size():
		var path := src.path_join("disparo_%d.wav" % i)
		SoundWavTools.write_wav(_burst_level(1, 0.2, float(levels[i]), 300 + i), path, 16)
		paths.append(path)
	var rifle := tuning.create_definition(lab.controller.find_entry("weapon:rifle_provisional"), paths[0], origin)
	for i in range(1, paths.size()):
		tuning.add_file(rifle, SoundEventDefinition.LAYER_MAIN, paths[i], origin)
	var tail_path := src.path_join("cola.wav")
	SoundWavTools.write_wav(_burst_level(1, 0.2, 0.3, 400), tail_path, 16)
	tuning.add_file(rifle, SoundEventDefinition.LAYER_TAIL, tail_path, {"fuente": "Grabación propia", "licencia": "propia"})
	var boom := tuning.create_definition(lab.controller.find_entry("explosion:rgd5"), paths[4], {"fuente": "freesound.org", "autor": "usuario123", "licencia": "CC0"})
	tuning.add_file(boom, SoundEventDefinition.LAYER_MAIN, paths[1], {"fuente": "freesound.org", "licencia": "CC0"})
	var mains := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	tuning.set_note(rifle, mains[1], true, "el mejor disparo")
	tuning.set_note(rifle, mains[4], true, "")
	tuning.set_note(rifle, mains[3], false, "grabado de lejos")
	# Dos guardados del primero: versiones anteriores.
	var editor := hud.editor_page()
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, mains[0])
	editor.session.wait()
	editor.session.apply_effect("gain", -2.0)
	editor.save()
	editor.session.wait()
	editor.session.apply_effect("fade_out")
	editor.save()
	editor.session.wait()
	var edited := editor.session.path
	hud.reload_sounds()
	# Biblioteca.
	hud.open_page("library")
	var library := hud.library_page()
	library.refresh()
	library.wait()
	library.refresh()
	mains = SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	library.select_paths(PackedStringArray([mains[0], mains[1], mains[2]]))
	library.show_message("3 archivos elegidos: «Aplicar a los 3 elegidos…» los cambia juntos.")
	await _frames(6)
	_report(lab, "biblioteca jug207")
	await _save(out_dir, "sonido_biblioteca_jug207_%d.png" % target.x)
	library.set_warnings_only(true)
	library.wait()
	await _frames(4)
	_report(lab, "biblioteca con avisos")
	await _save(out_dir, "sonido_biblioteca_avisos_%d.png" % target.x)
	library.set_warnings_only(false)
	library.select_paths(PackedStringArray([mains[0], mains[1], mains[2]]))
	library.ask_batch()
	library.batch_dialog().set_operations(true, false, 0.2, true)
	await _frames(6)
	await _save(out_dir, "sonido_aplicar_varios_%d.png" % target.x)
	library.batch_dialog().hide()
	library.select_path(edited)
	library.ask_history()
	if not library.history_panel().history().is_empty():
		library.history_panel().select_version(str(library.history_panel().history()[0]["path"]))
	await _frames(6)
	await _save(out_dir, "sonido_versiones_biblioteca_%d.png" % target.x)
	library.history_dialog().hide()
	# Editor: efectos con escuchar antes, ecualizador, velocidad y tono, revisión, este archivo y espectro.
	var quiet := ""
	for path in mains:
		if tuning.note_of(rifle, path)["text"] == "grabado de lejos":
			quiet = path
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, quiet)
	editor.session.wait()
	editor.review_now()
	editor.session.set_selection(roundi(0.15 * 48000), roundi(0.45 * 48000))
	editor.show_message("Escuchando antes «Ganancia» en la selección: no cambió nada. Si te gusta, apretá «Ganancia».")
	await _frames(6)
	_report(lab, "editor efectos")
	await _save(out_dir, "sonido_editor_efectos_jug207_%d.png" % target.x)
	editor.effects_tabs().show_page(&"eq")
	editor.eq_panel().set_params(4.0, -2.0, 3.0, 80.0, 0.0)
	editor.side_tabs().show_page(&"review")
	await _frames(6)
	_report(lab, "editor ecualizador y revisión")
	await _save(out_dir, "sonido_editor_ecualizador_revision_%d.png" % target.x)
	editor.effects_tabs().show_page(&"tempo")
	editor.tempo_panel().set_speed_percent(125.0)
	editor.tempo_panel().set_semitones(-2.0)
	hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, edited)
	editor.session.wait()
	editor.review_now()
	editor.side_tabs().show_page(&"file")
	await _frames(6)
	_report(lab, "editor velocidad y este archivo")
	await _save(out_dir, "sonido_editor_tono_archivo_%d.png" % target.x)
	var loud := ""
	for path in mains:
		var clip := SoundWavTools.read_wav(path)
		if clip != null and clip.clipped_count() > 0:
			loud = path
	if not loud.is_empty():
		hud.edit_file(rifle, SoundEventDefinition.LAYER_MAIN, loud)
		editor.session.wait()
	editor.review_now()
	editor.side_tabs().show_page(&"review")
	editor.effects_tabs().show_page(&"effects")
	editor.set_view_spectrum(true)
	editor.wave_view()._process(0.0)
	editor.wave_view().wait_spectrum()
	await _frames(6)
	_report(lab, "editor espectro")
	await _save(out_dir, "sonido_editor_espectro_%d.png" % target.x)
	editor.set_view_spectrum(false)
	# Ajustar del fusil: perillas de JUG-209 (firma por tirador, ráfaga).
	hud.select_entry("weapon:rifle_provisional")
	hud.open_page("tune")
	await _frames(6)
	var tune := hud.find_child("TunePage", true, false) as Control
	var knob := tune.find_child("Knob_shooter_signature", true, false) as Control
	var scroll := knob.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(knob)
	await _frames(4)
	_report(lab, "ajustar fusil")
	await _save(out_dir, "sonido_ajustar_tirador_rafaga_%d.png" % target.x)
	hud.open_page("play")


## Disparos de ruido con un pico dado (mono no: estéreo como las grabaciones de video).
func _burst_level(count: int, spacing_s: float, level: float, seed_value: int) -> SoundClip:
	var rate := 48000
	var clip := SoundClip.create(2, roundi((0.15 + count * spacing_s + 0.5) * rate), rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for c in 2:
		var values := clip.data[c]
		for k in count:
			var start := roundi((0.15 + k * spacing_s) * rate)
			for i in range(start, values.size()):
				var t := float(i - start) / rate
				values[i] += rng.randf_range(-1.0, 1.0) * level * (exp(-t / 0.015) * 0.8 + exp(-t / 0.12) * 0.2)
		clip.data[c] = values
	return clip


## Ráfaga de prueba: disparos de ruido con caída rápida y cola que se pisa con el siguiente (estéreo).
func _burst(count: int, spacing_s: float) -> SoundClip:
	var rate := 48000
	var clip := SoundClip.create(2, roundi((0.15 + count * spacing_s + 0.7) * rate), rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = 204
	for c in 2:
		var values := clip.data[c]
		for i in values.size():
			values[i] = rng.randf_range(-0.003, 0.003)
		for k in count:
			var start := roundi((0.15 + k * spacing_s) * rate)
			var level := 0.8 if k % 3 != 1 else 0.55
			for i in range(start, mini(start + roundi(0.6 * rate), values.size())):
				var t := float(i - start) / rate
				values[i] += rng.randf_range(-1.0, 1.0) * level * (exp(-t / 0.012) * 0.8 + exp(-t / 0.1) * 0.2)
		clip.data[c] = values
	return clip


## JUG-213: ficha del fusil con 4 disparos y una versión vieja en la papelera; dos lotes para deshacer.
func _capture_jug213(lab: SoundLab, out_dir: String, target: Vector2i) -> void:
	var hud := lab.hud
	var tuning := hud.tuning
	var src := CAPTURE_ROOT.path_join("src")
	DirAccess.make_dir_recursive_absolute(src)
	var origin := {"fuente": "Video de práctica de tiro", "autor": "Canal X", "licencia": "propia"}
	var paths := PackedStringArray()
	for i in 4:
		var path := src.path_join("disparo_%d.wav" % i)
		SoundWavTools.write_wav(_burst_level(1 + i % 2, 0.2 + 0.05 * i, 0.5 + 0.1 * i, 500 + i), path, 16)
		paths.append(path)
	var rifle := tuning.create_definition(lab.controller.find_entry("weapon:rifle_provisional"), paths[0], origin)
	for i in range(1, paths.size()):
		tuning.add_file(rifle, SoundEventDefinition.LAYER_MAIN, paths[i], origin)
	var boom := tuning.create_definition(lab.controller.find_entry("explosion:rgd5"), paths[2], {"fuente": "freesound.org", "autor": "usuario123", "licencia": "CC0"})
	hud.reload_sounds()
	rifle = tuning.definition_in(rifle.folder)
	# Biblioteca: duración y dos lotes en el historial.
	hud.open_page("library")
	var library := hud.library_page()
	library.refresh()
	library.wait()
	var mains := SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	library.apply_batch(PackedStringArray([mains[0], mains[1]]), {"loudness": true, "trim": false, "fade_s": 0.0, "mono": false, "eq": {}})
	library.wait()
	library.refresh()
	mains = SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	library.apply_batch(mains, {"loudness": false, "trim": false, "fade_s": 0.1, "mono": false, "eq": {}})
	library.wait()
	library.refresh()
	library.wait()
	library.refresh()
	await _frames(6)
	_report(lab, "biblioteca jug213")
	await _save(out_dir, "sonido_biblioteca_jug213_%d.png" % target.x)
	# Reemplazar varios: 3 archivos soltados sobre la capa principal, desde el segundo.
	mains = SoundLibrary.audio_files(rifle.folder, SoundEventDefinition.LAYER_MAIN)
	hud.ask_import(PackedStringArray([ProjectSettings.globalize_path(paths[3]), ProjectSettings.globalize_path(paths[1]), ProjectSettings.globalize_path(paths[2])]),
		rifle, SoundEventDefinition.LAYER_MAIN)
	hud.drop_dialog().choose(rifle, SoundEventDefinition.LAYER_MAIN, mains[1])
	await _frames(6)
	await _save(out_dir, "sonido_reemplazar_varios_%d.png" % target.x)
	hud.drop_dialog().hide()
	# Ajustar con pestañas.
	hud.select_entry("weapon:rifle_provisional")
	hud.open_page("tune")
	await _frames(6)
	var tune := hud.find_child("TunePage", true, false) as SoundTunePage
	_report(lab, "ajustar básico")
	await _save(out_dir, "sonido_ajustar_basico_%d.png" % target.x)
	tune.knob_tabs().show_page(&"burst")
	await _frames(4)
	_report(lab, "ajustar firma y ráfaga")
	await _save(out_dir, "sonido_ajustar_rafaga_%d.png" % target.x)
	tune.knob_tabs().show_page(&"distance")
	await _frames(4)
	_report(lab, "ajustar lejanía")
	await _save(out_dir, "sonido_ajustar_lejania_%d.png" % target.x)
	tune.go_to_section(&"recordings")
	await _frames(4)
	await _save(out_dir, "sonido_ajustar_ir_a_grabaciones_%d.png" % target.x)
	# Papelera con una versión vieja de la ficha (y lo que dejaron los lotes).
	var old_version := rifle.duplicate() as SoundEventDefinition
	old_version.volume_db = -14.0
	old_version.burst_tail_window_s = 0.5
	var trashed_dir := rifle.folder.path_join("_quitados/_versiones")
	DirAccess.make_dir_recursive_absolute(trashed_dir)
	var trashed := trashed_dir.path_join("%s_2026-11-20_18-42-10.tres" % rifle.resource_path.get_file().get_basename())
	ResourceSaver.save(old_version, trashed)
	hud.open_page("trash")
	var trash := hud.trash_page()
	trash.refresh()
	await _frames(4)
	trash.select_path(trashed)
	trash._on_selected()
	await _frames(4)
	_report(lab, "papelera con versiones")
	await _save(out_dir, "sonido_papelera_versiones_%d.png" % target.x)
	hud.open_page("play")


## Borra la carpeta temporal de las capturas (solo dentro de user://jug199_capture).
func _wipe(dir: String) -> void:
	if not dir.begins_with(CAPTURE_ROOT) or not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


## Textos cortados (con clip y más largos que su control) y controles fuera del área lógica.
func _report(lab: SoundLab, label: String) -> void:
	var problems := PackedStringArray()
	var area := Rect2(Vector2.ZERO, Vector2(_view.size_2d_override))
	for node in lab.hud.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		# Lo que está dentro del panel con desplazamiento puede quedar abajo: se mira aparte.
		var scrolled := false
		var parent := control.get_parent()
		while parent != null and parent != lab.hud:
			scrolled = scrolled or parent is ScrollContainer
			parent = parent.get_parent()
		if rect.size.x > 0.0 and not scrolled and not area.grow(1.0).encloses(rect):
			problems.append("%s %s fuera de la pantalla %s" % [control.get_class(), control.name, rect])
		var text_label := control as Label
		if text_label != null and text_label.clip_text and not text_label.text.is_empty():
			var font := text_label.get_theme_font("font")
			var font_size := text_label.get_theme_font_size("font_size")
			var width := font.get_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			if width > text_label.size.x + 1.0:
				problems.append("Label %s cortado: «%s» (%d de %d px)" % [text_label.name, text_label.text, width, text_label.size.x])
	var floating: Array[Control] = []
	for panel_name: String in ["HeardPanel", "VoicesPanel", "FireBar", "EditorPage", "LibraryPage", "TrashPage"]:
		var panel := lab.hud.find_child(panel_name, true, false) as Control
		if panel != null and panel.is_visible_in_tree():
			floating.append(panel)
	for i in floating.size():
		for j in range(i + 1, floating.size()):
			if floating[i].get_global_rect().intersects(floating[j].get_global_rect()):
				problems.append("%s y %s se pisan" % [floating[i].name, floating[j].name])
	var right := lab.hud.find_child("RightPanel", true, false) as Control
	var scroll := right.find_child("Scroll", true, false) as ScrollContainer
	print("[CAPTURE] %s: contenido del panel derecho %.0f px de alto, visible %.0f px" % [label,
		(scroll.get_child(0) as Control).size.y, scroll.size.y])
	print("[CAPTURE] %s: panel derecho pide %.0f px de %.0f; %s" % [label, right.get_combined_minimum_size().x,
		SoundLabHud.RIGHT_W, "sin problemas" if problems.is_empty() else "; ".join(problems)])


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _seconds(seconds: float) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		await process_frame


func _save(out_dir: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(file_name)
	var error := _view.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

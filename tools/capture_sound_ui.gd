extends SceneTree

## JUG-252: capturas de la interfaz rediseñada del laboratorio de sonido: Probar (lista agrupada, estado por fila,
## «Crear su sonido», marcha del motor), Probar con búsqueda y «Solo los que faltan», el menú «Crear su sonido…»,
## Revisar con «Falta sonido» abierta, Analizar vacía (paso 1) y con una grabación analizada (zoom, varios elegidos),
## y el diálogo de destino en «En una ficha nueva». Mismo mecanismo que tools/capture_sound_sources.gd (SubViewport con
## el escalado de la interfaz). Biblioteca temporal: nunca toca assets/sound.
## Uso: Godot --path . --script res://tools/capture_sound_ui.gd -- <carpeta> <ancho>x<alto>

const SCENE: String = "res://content/maps/labs/lab_sound.tscn"
const CAPTURE_ROOT: String = "user://jug252_capture"
const AnalyzerSuite = preload("res://tests/suites/test_sound_analyzer.gd")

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
	_view = SubViewport.new()
	_view.size = target
	_view.size_2d_override = Vector2i((Vector2(target) / scale).round())
	_view.size_2d_override_stretch = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.gui_embed_subwindows = true
	root.add_child(_view)
	DirAccess.make_dir_recursive_absolute(CAPTURE_ROOT.path_join("src"))
	var wav := CAPTURE_ROOT.path_join("src/wartape_sintetico.wav")
	SoundWavTools.write_wav(AnalyzerSuite.make_clip(), wav, 16)
	var lab := (load(SCENE) as PackedScene).instantiate() as SoundLab
	# Biblioteca temporal limpia en cada corrida (las capturas parten sin fichas).
	_remove_tree(ProjectSettings.globalize_path(CAPTURE_ROOT.path_join("sound_%d" % target.x)))
	lab.sound.library_root = CAPTURE_ROOT.path_join("sound_%d" % target.x)
	_view.add_child(lab)
	await _frames(10)
	lab.camera.distance = 45.0
	var hud := lab.hud
	var w := target.x
	# Probar: el motor del Bradley elegido (marcha del vehículo a la vista).
	hud.select_entry("source:vehicle:bradley_m3a3:engine")
	await _frames(6)
	await _save(out_dir.path_join("probar_%d.png" % w))
	# Probar con búsqueda y «Solo los que faltan».
	hud.set_entry_filter("bradley", true)
	hud.select_entry("source:vehicle:bradley_m3a3:tracks")
	await _frames(6)
	await _save(out_dir.path_join("probar_buscar_%d.png" % w))
	hud.set_entry_filter("", false)
	# El menú «Crear su sonido…».
	hud.select_entry("source:vehicle:bradley_m3a3:engine")
	await _frames(3)
	hud.entry_action()
	await _frames(6)
	await _save(out_dir.path_join("probar_crear_%d.png" % w))
	hud.entry_menu().hide()
	# Revisar.
	hud.open_page("check")
	await _frames(10)
	await _save(out_dir.path_join("revisar_%d.png" % w))
	# Analizar vacía (paso 1).
	hud.open_page("analyze")
	var page := hud.analyze_page()
	page.classifier = SoundSegmentClassifier.new()
	page.classifier.path = CAPTURE_ROOT.path_join("ejemplos_%d.json" % w)
	await _frames(6)
	await _save(out_dir.path_join("analizar_vacio_%d.png" % w))
	# Analizada: zoom en los primeros segundos, dos trozos elegidos y uno corregido.
	page.open_file(wav)
	page.analyze_now()
	await _frames(3)
	page.select_segment(2)
	page.set_label(SoundRecordingAnalyzer.Kind.FAR_SHOT)
	page.select_segment(0)
	page.click_segment(1, false, true)
	page.lane().zoom_by(2.5, 3.0)
	page.lane_view_changed()
	await _frames(8)
	await _save(out_dir.path_join("analizar_%d.png" % w))
	# Diálogo de destino en «En una ficha nueva» (el motor del Bradley vino de «Probar»).
	page.set_target_entry(lab.controller.find_entry("source:vehicle:bradley_m3a3:engine"))
	page.ask_save()
	await _frames(8)
	await _save(out_dir.path_join("destino_nueva_%d.png" % w))
	# JUG-252 «Borrar»: se crea la ficha del motor con los 2 elegidos y se borran cosas (el aviso trae «Deshacer»).
	page.destination_dialog().confirm()
	await _frames(4)
	page.select_segment(4)
	page.click_segment(5, false, true)
	page.delete_selected()
	await _frames(8)
	await _save(out_dir.path_join("analizar_borrar_%d.png" % w))
	hud.undo_toast().hide_toast()
	hud.open_page("play")
	hud.select_entry("source:vehicle:bradley_m3a3:engine")
	await _frames(6)
	await _save(out_dir.path_join("probar_quitar_%d.png" % w))
	hud.open_page("tune")
	await _frames(4)
	hud.tune_page().go_to_section(&"recordings")
	await _frames(8)
	await _save(out_dir.path_join("ajustar_borrar_%d.png" % w))
	hud.open_page("library")
	var library := hud.library_page()
	library.refresh()
	var engine_def := hud.tuning.definition_for(lab.controller.find_entry("source:vehicle:bradley_m3a3:engine"))
	var mains := hud.tuning.files(engine_def, SoundEventDefinition.LAYER_MAIN)
	library.select_paths(PackedStringArray([mains[mains.size() - 1]]))
	library.delete_selected()
	library.select_paths(PackedStringArray([mains[0]]))
	await _frames(8)
	await _save(out_dir.path_join("biblioteca_borrar_%d.png" % w))
	lab.queue_free()
	await _frames(2)
	quit(0)


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var error := _view.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s (%s)" % [path, error_string(error)])


func _frames(count: int) -> void:
	for i in count:
		await process_frame


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for sub in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)

extends SceneTree

## JUG-251: capturas del laboratorio de sonido con las fuentes descubiertas solas (lista de Probar con «falta
## sonido»), la página Revisar con «Falta sonido» abierta y la página Analizar con una grabación sintética analizada.
## Mismo mecanismo que tools/capture_sound_lab.gd (SubViewport con el escalado de la interfaz). Biblioteca temporal:
## nunca toca assets/sound.
## Uso: Godot --path . --script res://tools/capture_sound_sources.gd -- <carpeta> <ancho>x<alto>

const SCENE: String = "res://content/maps/labs/lab_sound.tscn"
const CAPTURE_ROOT: String = "user://jug251_capture"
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
	lab.sound.library_root = CAPTURE_ROOT.path_join("sound")
	_view.add_child(lab)
	await _frames(10)
	lab.camera.distance = 45.0
	var hud := lab.hud
	# JUG-252: la lista es un árbol agrupado por dueño; select_entry elige la fila y la hace visible.
	hud.select_entry("source:vehicle:bradley_m3a3:engine")
	await _frames(6)
	await _save(out_dir.path_join("fuentes_probar_%d.png" % target.x))
	hud.open_page("check")
	await _frames(10)
	var missing := hud.find_child("MissingSounds", true, false) as FoldableContainer
	if missing != null:
		missing.folded = false
	await _frames(6)
	await _save(out_dir.path_join("fuentes_revisar_%d.png" % target.x))
	hud.open_page("analyze")
	var page := hud.analyze_page()
	page.classifier = SoundSegmentClassifier.new()
	page.classifier.path = CAPTURE_ROOT.path_join("ejemplos.json")
	page.open_file(wav)
	page.analyze_now()
	page.select_segment(2)
	await _frames(8)
	await _save(out_dir.path_join("analizar_%d.png" % target.x))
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

extends SceneTree

## JUG-251: mide el analizador de grabaciones. Sin argumentos arma una grabación sintética de 5 minutos (la de la
## prueba repetida) y dice cuánto tarda; con una ruta (`-- C:/ruta/wartape.wav`) analiza ese archivo e imprime cada
## trozo con su clase y confianza.
## Uso: Godot_v4.7.2-stable_win64.exe --headless --path . --script res://tools/probe_sound_analyzer.gd [-- <archivo>]

const AnalyzerSuite = preload("res://tests/suites/test_sound_analyzer.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var clip: SoundClip
	if args.is_empty():
		var one := AnalyzerSuite.make_clip()
		var joined := one
		while joined.duration() < 300.0:
			joined = joined.inserted(joined.frame_count(), one)
		clip = joined
		print("Grabación sintética: %.0f s" % clip.duration())
	else:
		clip = SoundWavTools.read_clip(args[0])
		if clip == null:
			print("No se pudo leer %s" % args[0])
			quit(1)
			return
		print("%s: %.1f s, %d Hz, %d canales" % [args[0], clip.duration(), clip.rate, clip.channel_count()])
	var classifier := SoundSegmentClassifier.load_from()
	var analysis := SoundRecordingAnalyzer.analyze(clip, SoundRecordingAnalyzer.DEFAULT_SENSITIVITY_DB, classifier)
	print("Trozos: %d en %.2f s (ruido %.1f dB, pico %.1f dB, %d ejemplos aprendidos)" % [analysis.segments.size(),
		analysis.usec / 1000000.0, analysis.floor_db, analysis.peak_db, classifier.examples.size()])
	for k in SoundRecordingAnalyzer.KIND_NAMES.size():
		print("  %s: %d" % [SoundRecordingAnalyzer.KIND_NAMES[k], analysis.count_of(k)])
	if not args.is_empty():
		for segment in analysis.segments:
			print("  %8.3f s  %6.2f s  %-16s %3d %%" % [float(segment.start) / clip.rate, segment.duration(clip.rate),
				SoundRecordingAnalyzer.KIND_NAMES[segment.label], roundi(segment.confidence * 100.0)])
	quit(0)

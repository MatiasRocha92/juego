extends SceneTree

## Validador de sonidos (JUG-193, S-1d). Revisa `assets/sound/` (o la carpeta que se le pase) e imprime
## errores, avisos, la lista «reemplazar antes de publicar» y el texto para docs/CREDITOS.md.
## Uso: Godot_v4.7.2-stable_win64.exe --headless --path . --script res://tools/validate_sound.gd [-- <carpeta>]
## Termina con código 1 si hay errores. JUG-251: lista «Falta sonido» con cada fuente del juego sin grabación
## (eso es un aviso, no un error).


func _initialize() -> void:
	var root_path := SoundLibrary.DEFAULT_ROOT
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		root_path = args[0]
	var library := SoundLibrary.new().load_all(root_path)
	print("Biblioteca de sonidos: %s — %d fichas" % [root_path, library.definitions.size()])
	for definition in library.definitions:
		print("  %s (%s): principal %d, cola %d, lejana %d, mecánica %d" % [definition.event_id, definition.resource_path,
			definition.variants.size(), definition.tail_variants.size(), definition.far_variants.size(),
			definition.mech_variants.size()])
	# JUG-251: también lista las fuentes del juego (vehículos, armas, explosivos…) que todavía no tienen grabación.
	var sources := SoundSourceRegistry.new().scan()
	var validator := SoundValidator.new().validate(library, sources)
	print(validator.report_text())
	quit(0 if validator.is_ok() else 1)

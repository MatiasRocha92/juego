class_name SoundValidator
extends RefCounted

## Revisa la biblioteca de sonidos y avisa lo que falta (doc 20 §8, D413, JUG-193 S-1d). Solo informa:
## no cambia nada.
## - Errores: ficha sin grabaciones principales; archivo sin origen.
## - Avisos: capa marcada con su carpeta vacía; carpeta con grabaciones pero capa desmarcada; estéreo en
##   un sonido 3D; frecuencia distinta de 48 kHz; WAV largo (mejor Ogg) u Ogg corto (mejor WAV); MP3;
##   archivo sin importar; conflictos entre fichas.
## - Lista «reemplazar antes de publicar»: archivos con licencia «desconocido».
## - Texto listo para la sección «Sonidos» de docs/CREDITOS.md.

const ORIGIN_FILE: String = "origen.cfg"
const UNKNOWN_LICENSE: String = "desconocido"
const MIX_RATE: int = 48000
## Más largo que esto, mejor Ogg; más corto, mejor WAV (s).
const LONG_SOUND_S: float = 5.0

var errors := PackedStringArray()
var warnings := PackedStringArray()
## Archivos con licencia «desconocido» (permitidos, pero hay que reemplazarlos antes de publicar).
var replace_before_release := PackedStringArray()
## Ogg cuyo número de canales no se puede saber sin decodificarlos.
var not_checked := PackedStringArray()
## Líneas de créditos: «carpeta — origen (licencia)».
var credits := PackedStringArray()
var files_checked: int = 0
## JUG-251: fuentes del juego (descubiertas en las definiciones) que todavía no tienen grabación: suenan con un
## sonido provisional. Una línea por fuente: «nombre (clave): cuándo suena».
var missing_sounds := PackedStringArray()
## Las mismas fuentes (para el laboratorio).
var missing_sources: Array[SoundSource] = []
var sources_checked: int = 0


## `sources` (JUG-251, opcional): las fuentes del juego; las que no tienen grabación van a `missing_sounds`.
func validate(library: SoundLibrary, sources: SoundSourceRegistry = null) -> SoundValidator:
	missing_sounds.clear()
	missing_sources.clear()
	sources_checked = 0
	errors.clear()
	warnings.clear()
	replace_before_release.clear()
	not_checked.clear()
	credits.clear()
	files_checked = 0
	for text in library.warnings:
		warnings.append(text)
	for path in library.unimported:
		warnings.append("%s todavía no está importado: abrir el editor de Godot una vez antes de exportar el juego." % path)
	for definition in library.definitions:
		_check_definition(library, definition)
	if sources != null:
		for text in sources.warnings:
			warnings.append(text)
		sources_checked = sources.sources.size()
		for source in sources.missing(library):
			missing_sources.append(source)
			missing_sounds.append(missing_text(source))
	return self


## «Bradley — motor (vehicle:bradley_m3a3:engine): en bucle mientras…; suena con un sonido provisional».
static func missing_text(source: SoundSource) -> String:
	var text := "%s (%s)" % [source.display_name(), source.key]
	if not source.trigger.is_empty():
		text += ": " + source.trigger
	if not source.wired:
		text += " — el juego todavía no lo hace sonar"
	return text


func is_ok() -> bool:
	return errors.is_empty()


## Informe para leer (en español).
func report_text() -> String:
	var lines := PackedStringArray()
	lines.append("Archivos revisados: %d" % files_checked)
	lines.append("Errores (%d):" % errors.size())
	for text in errors:
		lines.append("  - " + text)
	lines.append("Avisos (%d):" % warnings.size())
	for text in warnings:
		lines.append("  - " + text)
	if sources_checked > 0:
		lines.append("Falta sonido: %d de %d fuentes del juego no tienen grabación propia (suenan con un provisional o con la ficha que se indica):" % [missing_sounds.size(), sources_checked])
		for text in missing_sounds:
			lines.append("  - " + text)
	lines.append("Reemplazar antes de publicar: origen desconocido (%d):" % replace_before_release.size())
	for text in replace_before_release:
		lines.append("  - " + text)
	if not not_checked.is_empty():
		lines.append("No comprobado si son mono (Ogg): %s" % ", ".join(not_checked))
	lines.append("")
	lines.append("Texto para docs/CREDITOS.md, sección «Sonidos»:")
	for text in credits:
		lines.append("- " + text)
	return "\n".join(lines)


func _check_definition(library: SoundLibrary, definition: SoundEventDefinition) -> void:
	var name := definition.resource_path
	var origins := _load_origins(definition.folder)
	for layer: int in SoundEventDefinition.LAYER_FOLDERS:
		var files := SoundLibrary.audio_files(definition.folder, layer)
		var layer_text: String = SoundEventDefinition.LAYER_TEXT[layer]
		var folder_exists := false
		for sub: String in SoundEventDefinition.LAYER_FOLDERS[layer]:
			folder_exists = folder_exists or DirAccess.dir_exists_absolute(definition.folder.path_join(sub))
		if definition.has_layer(layer):
			if files.is_empty() and layer == SoundEventDefinition.LAYER_MAIN:
				errors.append("%s: no tiene grabaciones principales (carpeta main/ o shot/)." % name)
			elif files.is_empty() and folder_exists:
				warnings.append("%s: capa %s marcada sin archivos." % [name, layer_text])
		elif not files.is_empty():
			warnings.append("%s: la carpeta de la capa %s tiene grabaciones pero la capa está desmarcada: no se usan." % [name, layer_text])
		for path in files:
			_check_file(library, definition.folder, path, origins)


func _check_file(library: SoundLibrary, folder: String, path: String, origins: ConfigFile) -> void:
	files_checked += 1
	var relative := path.trim_prefix(folder + "/")
	var section := relative if origins != null and origins.has_section(relative) else "*"
	if origins == null or not origins.has_section(section) or not origins.has_section_key(section, "origen"):
		errors.append("%s: sin origen (falta en %s)." % [path, folder.path_join(ORIGIN_FILE)])
	else:
		var origin := str(origins.get_value(section, "origen", ""))
		var license := str(origins.get_value(section, "licencia", UNKNOWN_LICENSE))
		if license.strip_edges().to_lower() == UNKNOWN_LICENSE:
			replace_before_release.append(path)
		var line := "%s — %s (licencia: %s)" % [folder.trim_prefix("res://").path_join(relative.get_base_dir()), origin, license]
		if not credits.has(line):
			credits.append(line)
	var stream := library.load_audio(path)
	if stream == null:
		errors.append("%s: no se pudo leer." % path)
		return
	var length := stream.get_length()
	var wav := stream as AudioStreamWAV
	if wav != null:
		if wav.stereo:
			warnings.append("%s: es estéreo; un sonido del mundo debe ser mono." % path)
		if wav.mix_rate != MIX_RATE:
			warnings.append("%s: frecuencia %d Hz; se recomienda 48000 Hz." % [path, wav.mix_rate])
		if length > LONG_SOUND_S:
			warnings.append("%s: WAV de %.1f s; para sonidos largos conviene Ogg Vorbis." % [path, length])
	elif stream is AudioStreamOggVorbis:
		not_checked.append(path)
		if length < LONG_SOUND_S:
			warnings.append("%s: Ogg de %.1f s; para sonidos cortos conviene WAV." % [path, length])
	else:
		warnings.append("%s: formato %s; se recomienda WAV (corto) u Ogg Vorbis (largo)." % [path, path.get_extension()])


static func _load_origins(folder: String) -> ConfigFile:
	var path := folder.path_join(ORIGIN_FILE)
	if not FileAccess.file_exists(path):
		return null
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return null
	return config

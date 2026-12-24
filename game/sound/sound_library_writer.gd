class_name SoundLibraryWriter
extends RefCounted

## JUG-199 (doc 20 §8–§9): escribe en la biblioteca de sonidos lo que el laboratorio cambia, sin borrar
## nunca nada del usuario:
## - **Fichas:** crear una ficha nueva con su primera grabación; guardar (JUG-201: antes guarda la
##   anterior en `<ficha>/_versiones/<id>_<fecha>.tres`, las últimas 10; las más viejas pasan a
##   `_quitados/_versiones/`); volver a cualquier versión guardada (antes guarda la actual).
## - **Grabaciones:** agregar, reemplazar, quitar, ajustar y convertir Ogg/MP3 a WAV (SoundWavTools). Lo que se quita o se
##   cambia se **mueve** a `<ficha>/_quitados/<capa>/`; los archivos nuevos toman siempre un nombre
##   que no se usó antes (`main_04.wav`), así nunca se pisa un archivo ni una importación vieja.
## - **Origen:** anota fuente, autor y licencia en `origen.cfg` (las claves que lee SoundValidator).
## - **Deshacer:** cada cambio de archivos queda en un historial por ficha guardado en el disco
##   (`_versiones/deshacer_archivos.json`): sobrevive a cerrar el laboratorio.
## - **JUG-205:** guardar en cualquier ficha y capa (variante nueva o reemplazo), agregar archivos soltados
##   desde Windows (Ogg/MP3 a WAV), listar la papelera (`_quitados/` de todas las fichas) y devolver a su capa.
## - **JUG-207:** estrella y nota de cada archivo en `_versiones/notas.json` (viajan con el archivo cuando
##   va a `_quitados/`, vuelve o es reemplazado); versiones anteriores de un archivo y «Volver a esta
##   versión»; reemplazar varios archivos procesados («Aplicar a los elegidos») en un solo «Deshacer».
## - **JUG-213:** reemplazar varios archivos a la vez emparejando por orden (`save_wavs_replacing`,
##   `import_files_replacing`); la papelera lista también las versiones viejas de fichas
##   (`_quitados/_versiones/`); lo revisado en la Biblioteca se guarda en `_versiones/revision.json`
##   (`read_review_cache`, `write_review_cache`; SoundLibrary no lo lee).
## No toca SoundService: quien lo usa vuelve a cargar las grabaciones de la capa.

const REMOVED_DIR: String = "_quitados"
## JUG-201: versiones guardadas de la ficha y registro de «Deshacer» de archivos.
const VERSIONS_DIR: String = "_versiones"
const MAX_VERSIONS: int = 10
const UNDO_FILE: String = "deshacer_archivos.json"
## JUG-207: estrella, nota y versión anterior de cada archivo de la ficha (no es un sonido: SoundLibrary no lo lee).
const NOTES_FILE: String = "notas.json"
## JUG-213: lo revisado en la Biblioteca (pico, volumen, avisos, duración) por archivo, con su fecha y tamaño.
const REVIEW_FILE: String = "revision.json"
## Sube si cambia la forma de medir: lo guardado con otra versión se vuelve a medir.
const REVIEW_VERSION: int = 1
## Cuántas versiones anteriores se siguen hacia atrás como mucho.
const MAX_HISTORY: int = 30
## Pasos de «Deshacer» que se recuerdan por ficha (los más viejos se olvidan; los archivos no se tocan).
const MAX_UNDO_STEPS: int = 50
## Copia única de JUG-199: si existe, se pasa a `_versiones/` al guardar.
const OLD_BACKUP_SUFFIX: String = ".bak"
## Subcarpeta de cada tipo de ficha dentro de la biblioteca.
const GROUP_FOLDERS: Dictionary = {
	SoundEventDefinition.Category.WEAPONS: "weapons",
	SoundEventDefinition.Category.EXPLOSIONS: "explosions",
	SoundEventDefinition.Category.IMPACTS: "impacts",
	SoundEventDefinition.Category.VOICES: "voices",
	SoundEventDefinition.Category.AMBIENCE: "ambience",
	SoundEventDefinition.Category.UI: "ui",
}
## Licencias que ofrece la interfaz (lo que se escribe en `licencia`).
const LICENSES: PackedStringArray = ["desconocido", "propia", "CC0", "CC-BY", "otra"]

## Raíz de la biblioteca (la de SoundService.library_root).
var root: String = SoundLibrary.DEFAULT_ROOT
## Por qué falló lo último que se pidió, en palabras.
var last_error: String = ""


func _init(library_root: String = SoundLibrary.DEFAULT_ROOT) -> void:
	root = library_root.trim_suffix("/")


# --- Fichas -------------------------------------------------------------------------------------------

## Carpeta donde va la ficha `id` de esa categoría.
## JUG-251: `group` (opcional) elige otra subcarpeta (las fuentes de vehículos van a `vehicles/`).
func folder_for(category: SoundEventDefinition.Category, id: String, group: String = "") -> String:
	return root.path_join(group if not group.is_empty() else GROUP_FOLDERS.get(category, "otros")).path_join(id)


## Crea `<carpeta>/<id>.tres` con los datos de `definition` (event_id, nombre, categoría, uniones) y la
## primera grabación principal `main_source` con su origen. Devuelve la ruta de la ficha o «».
func create_definition(definition: SoundEventDefinition, main_source: String, origin: Dictionary, group: String = "") -> String:
	last_error = ""
	var folder := folder_for(definition.category, definition.event_id, group)
	var path := folder.path_join(definition.event_id + ".tres")
	if FileAccess.file_exists(path):
		last_error = "Ya existe una ficha en %s." % path
		return ""
	if not _readable(main_source):
		return ""
	if DirAccess.make_dir_recursive_absolute(_os(folder)) != OK:
		last_error = "No se pudo crear la carpeta %s." % folder
		return ""
	var error := ResourceSaver.save(definition, path)
	if error != OK:
		last_error = "No se pudo guardar la ficha (%s)." % error_string(error)
		return ""
	definition.take_over_path(path)
	definition.folder = folder
	var target := _copy_in(definition, SoundEventDefinition.LAYER_MAIN, main_source, origin)
	if target.is_empty():
		return ""
	return path


## Guarda la ficha. Si ya había una en el disco, antes la guarda como versión en `_versiones/`.
func save_definition(definition: SoundEventDefinition) -> Error:
	last_error = ""
	var path := definition.resource_path
	if path.is_empty():
		last_error = "Esta ficha no tiene archivo: es un sonido de prueba."
		return ERR_FILE_BAD_PATH
	if FileAccess.file_exists(path):
		var kept := keep_version(definition)
		if kept != OK:
			return kept
	var error := ResourceSaver.save(definition, path)
	if error != OK:
		last_error = "No se pudo guardar la ficha (%s)." % error_string(error)
	return error


## Copia la ficha como está en el disco a `_versiones/<id>_<fecha>.tres`. Si quedan más de 10, la más
## vieja pasa a `_quitados/_versiones/` (no se borra). Pasa también la copia `.bak` de JUG-199.
func keep_version(definition: SoundEventDefinition) -> Error:
	var path := definition.resource_path
	var folder := path.get_base_dir()
	var dir := _versions_dir(folder)
	var old_backup := path + OLD_BACKUP_SUFFIX
	if FileAccess.file_exists(old_backup):
		var stamp := Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(old_backup))
		DirAccess.rename_absolute(_os(old_backup), _os(_free_version_path(definition, dir, stamp)))
	var target := _free_version_path(definition, dir, Time.get_datetime_dict_from_system())
	var copy := DirAccess.copy_absolute(_os(path), _os(target))
	if copy != OK:
		last_error = "No se pudo guardar la versión anterior (%s); no se guardó nada." % error_string(copy)
		return copy
	var all := version_files(definition)
	while all.size() > MAX_VERSIONS:
		_move_out(folder, all[all.size() - 1])
		all.remove_at(all.size() - 1)
	return OK


## Versiones guardadas de la ficha, de la más nueva a la más vieja (rutas).
func version_files(definition: SoundEventDefinition) -> PackedStringArray:
	var out := PackedStringArray()
	if definition == null or definition.resource_path.is_empty():
		return out
	var dir := definition.resource_path.get_base_dir().path_join(VERSIONS_DIR)
	if not DirAccess.dir_exists_absolute(dir):
		return out
	var prefix := definition.resource_path.get_file().get_basename() + "_"
	for file in DirAccess.get_files_at(dir):
		if file.begins_with(prefix) and file.get_extension() == "tres":
			out.append(dir.path_join(file))
	out.sort()
	out.reverse()
	return out


## Fecha de una versión, en palabras: «01/12/2026 14:32:05» (sale del nombre del archivo).
static func version_date(version_path: String) -> String:
	var found := RegEx.create_from_string("(\\d{4})-(\\d{2})-(\\d{2})_(\\d{2})-(\\d{2})-(\\d{2})").search(version_path.get_file())
	if found == null:
		return version_path.get_file()
	return "%s/%s/%s %s:%s:%s" % [found.get_string(3), found.get_string(2), found.get_string(1),
		found.get_string(4), found.get_string(5), found.get_string(6)]


## Valores guardados en una versión (los `@export`), o {} si no se pudo leer.
static func version_settings(version_path: String) -> Dictionary:
	var resource := ResourceLoader.load(version_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SoundEventDefinition
	return settings_of(resource) if resource != null else {}


## Vuelve a la versión `version_path`: antes guarda la ficha actual del disco como versión (así se
## puede volver), copia la versión elegida sobre `<id>.tres` y pasa sus valores a `definition`.
func restore_version(definition: SoundEventDefinition, version_path: String) -> Error:
	last_error = ""
	var path := definition.resource_path
	if path.is_empty() or not FileAccess.file_exists(version_path):
		last_error = "Esa versión ya no está en la carpeta _versiones."
		return ERR_FILE_NOT_FOUND
	var fresh := ResourceLoader.load(version_path, "", ResourceLoader.CACHE_MODE_IGNORE) as SoundEventDefinition
	if fresh == null:
		last_error = "Esa versión no se pudo leer: no se cambió nada."
		return ERR_FILE_CORRUPT
	# La elegida se lee antes: guardar la actual puede pasar la más vieja a _quitados.
	var content := FileAccess.get_file_as_bytes(version_path)
	if FileAccess.file_exists(path):
		var kept := keep_version(definition)
		if kept != OK:
			return kept
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		last_error = "No se pudo volver a esa versión (%s)." % error_string(FileAccess.get_open_error())
		return ERR_FILE_CANT_WRITE
	file.store_buffer(content)
	file.close()
	copy_settings(fresh, definition)
	return OK

## Copia los valores guardables (los `@export`) de una ficha a otra. Las grabaciones no se tocan.
static func copy_settings(from: SoundEventDefinition, to: SoundEventDefinition) -> void:
	var values := settings_of(from)
	for key: String in values:
		to.set(key, values[key])


## Valores guardables de la ficha (nombre → valor).
static func settings_of(definition: SoundEventDefinition) -> Dictionary:
	var out := {}
	for property in definition.get_property_list():
		var usage: int = property["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			var value: Variant = definition.get(property["name"])
			if value is PackedStringArray:
				value = (value as PackedStringArray).duplicate()
			out[property["name"]] = value
	return out


# --- Grabaciones --------------------------------------------------------------------------------------

## Carpeta de la capa (la que existe, o la que corresponde: `shot/` en las armas, `main/` en el resto).
static func layer_dir(definition: SoundEventDefinition, layer: int) -> String:
	var options: Array = SoundEventDefinition.LAYER_FOLDERS[layer]
	for sub: String in options:
		if DirAccess.dir_exists_absolute(definition.folder.path_join(sub)):
			return definition.folder.path_join(sub)
	var sub := str(options[0])
	if layer == SoundEventDefinition.LAYER_MAIN and definition.category == SoundEventDefinition.Category.WEAPONS:
		sub = "shot"
	return definition.folder.path_join(sub)


## Agrega una versión más a la capa. Devuelve la ruta nueva o «».
func add_file(definition: SoundEventDefinition, layer: int, source: String, origin: Dictionary) -> String:
	last_error = ""
	if not _readable(source):
		return ""
	var before := _origins_text(definition.folder)
	var target := _copy_in(definition, layer, source, origin)
	if not target.is_empty():
		_remember(definition.folder, "agregar %s" % target.get_file(), [target], [], before)
	return target


## Reemplaza `old_path` por `source`: el viejo va a `_quitados/`. Devuelve la ruta nueva o «».
func replace_file(definition: SoundEventDefinition, layer: int, old_path: String, source: String, origin: Dictionary) -> String:
	last_error = ""
	if not _readable(source):
		return ""
	var before := _origins_text(definition.folder)
	var target := _copy_in(definition, layer, source, origin)
	if target.is_empty():
		return ""
	var removed := _move_out(definition.folder, old_path)
	if removed.is_empty():
		return target
	_link_replacement(definition.folder, removed, target, "reemplazado por otro archivo")
	_remember(definition.folder, "reemplazar %s" % old_path.get_file(), [target], [[old_path, removed]], before)
	return target


## Quita una versión (la mueve a `_quitados/`). La última grabación principal no se quita: la ficha
## dejaría de sonar; hay que reemplazarla.
func remove_file(definition: SoundEventDefinition, layer: int, path: String) -> bool:
	last_error = ""
	if layer == SoundEventDefinition.LAYER_MAIN and SoundLibrary.audio_files(definition.folder, layer).size() <= 1:
		last_error = "Es la única grabación principal: sin ella la ficha no suena. Reemplazala en vez de quitarla."
		return false
	var before := _origins_text(definition.folder)
	var removed := _move_out(definition.folder, path)
	if removed.is_empty():
		return false
	_remember(definition.folder, "quitar %s" % path.get_file(), [], [[path, removed]], before)
	return true


## JUG-252: «Quitar su sonido» de una fuente cuya ficha no usa nadie más: la ficha (`.tres`) y todas sus
## grabaciones van a `_quitados/` en un solo paso de «Deshacer» (no se borra nada). Sin `.tres` la ficha deja
## de cargarse: la fuente vuelve a «falta» y se le puede crear otra. Devuelve si se pudo.
func remove_definition(definition: SoundEventDefinition) -> bool:
	last_error = ""
	var folder := definition.folder
	var path := definition.resource_path
	if folder.is_empty() or path.is_empty() or not FileAccess.file_exists(path):
		last_error = "Esta ficha no tiene archivo: es un sonido de prueba."
		return false
	var before := _origins_text(folder)
	var moved: Array = []
	for layer: int in SoundEventDefinition.LAYER_FOLDERS:
		for file in SoundLibrary.audio_files(folder, layer):
			var target := _move_out(folder, file)
			if not target.is_empty():
				moved.append([file, target])
	var removed := _move_out(folder, path)
	if removed.is_empty():
		# Sin poder sacar la ficha, lo movido vuelve (queda anotado y se deshace al instante).
		_remember(folder, "quitar la ficha %s" % path.get_file(), [], moved, before)
		var error := last_error
		undo(folder)
		last_error = error
		return false
	moved.append([path, removed])
	_remember(folder, "quitar la ficha %s" % path.get_file(), [], moved, before)
	return true


## Ajusta un WAV (SoundWavTools.OPERATIONS): escribe el resultado con un nombre nuevo y mueve el
## original a `_quitados/`. El origen pasa al archivo nuevo. Devuelve la ruta nueva o «».
func edit_file(definition: SoundEventDefinition, layer: int, path: String, operation: String) -> String:
	last_error = ""
	var stream := load_stream(path)
	if stream == null:
		last_error = "El archivo %s no se pudo leer." % path.get_file()
		return ""
	if not SoundWavTools.editable(stream):
		last_error = SoundWavTools.why_not_editable(stream)
		return ""
	var edited := SoundWavTools.apply(stream, operation)
	if edited == null:
		last_error = "Ajuste desconocido: %s." % operation
		return ""
	var name: String = SoundWavTools.OPERATIONS[operation][0]
	return _write_derived(definition, layer, path, edited, name.to_lower())


## JUG-201: convierte un Ogg, un MP3 o un WAV comprimido de la capa a un WAV de 16 bits que se puede
## ajustar. El WAV toma un nombre nuevo y el origen del original; el original va a `_quitados/`.
## Devuelve la ruta nueva o «».
func convert_file(definition: SoundEventDefinition, layer: int, path: String) -> String:
	last_error = ""
	var stream := load_stream(path)
	if stream == null:
		last_error = "El archivo %s no se pudo leer." % path.get_file()
		return ""
	if SoundWavTools.editable(stream):
		last_error = "%s ya es un WAV que se puede ajustar." % path.get_file()
		return ""
	var wav := SoundWavTools.decode(stream)
	if wav == null:
		last_error = "No se pudo convertir %s: Godot no pudo leer sus muestras." % path.get_file()
		return ""
	return _write_derived(definition, layer, path, wav, "convertido a WAV")


## JUG-204: «Guardar» del editor de audio. Escribe `wav` (la versión editada de `path`) con un nombre
## nuevo en la capa y mueve `path` a `_quitados/` (como cualquier ajuste: se deshace igual). Devuelve la
## ruta nueva o «».
func replace_with_edit(definition: SoundEventDefinition, layer: int, path: String, wav: AudioStreamWAV,
		note: String = "editado en el editor de audio") -> String:
	last_error = ""
	if not FileAccess.file_exists(path):
		last_error = "El archivo %s ya no está en la ficha: usá «Guardar como variante nueva»." % path.get_file()
		return ""
	return _write_derived(definition, layer, path, wav, note)


## JUG-204: guarda cada sonido de `wavs` como una variante nueva de la capa (nombres nunca usados), con
## el origen `origin` más `note` (y el número de trozo si son varios). Es un solo paso de «Deshacer».
## Devuelve las rutas nuevas (vacío si falló el primero; si falla uno a mitad, quedan los anteriores).
func add_variants(definition: SoundEventDefinition, layer: int, wavs: Array[AudioStreamWAV], origin: Dictionary,
		note: String) -> PackedStringArray:
	last_error = ""
	var out := PackedStringArray()
	if wavs.is_empty():
		last_error = "No hay nada para guardar."
		return out
	var dir := layer_dir(definition, layer)
	if DirAccess.make_dir_recursive_absolute(_os(dir)) != OK:
		last_error = "No se pudo crear la carpeta %s." % dir
		return out
	var before := _origins_text(definition.folder)
	for i in wavs.size():
		var target := dir.path_join(next_name(definition, layer, "wav"))
		var error := wavs[i].save_to_wav(target)
		if error != OK:
			last_error = "No se pudo escribir %s (%s)." % [target.get_file(), error_string(error)]
			break
		var piece := origin.duplicate()
		var extra := note if wavs.size() == 1 else "%s, trozo %d de %d" % [note, i + 1, wavs.size()]
		piece["fuente"] = "%s (%s)" % [str(origin.get("fuente", "")).strip_edges(), extra] if not str(origin.get("fuente", "")).strip_edges().is_empty() else "sin anotar (%s)" % extra
		write_origin(definition.folder, target, piece)
		out.append(target)
	if not out.is_empty():
		var text := "agregar %s" % out[0].get_file() if out.size() == 1 else "agregar %d trozos (%s…)" % [out.size(), out[0].get_file()]
		_remember(definition.folder, text, Array(out), [], before)
	return out


## JUG-205: «Guardar en…» del editor. Escribe `wavs` en la capa `layer` de `definition` (cualquier ficha,
## no solo la del archivo abierto) con el origen `origin` (heredado del archivo de donde salen) más `note`.
## Sin `replace_path`: variantes nuevas (como `add_variants`). Con `replace_path` (un archivo de esa capa y
## un solo sonido): el nuevo toma un nombre nuevo y el reemplazado va a `_quitados/`. Siempre un solo paso
## de «Deshacer» en la ficha destino. Devuelve las rutas nuevas (vacío si falló).
func save_wavs_to(definition: SoundEventDefinition, layer: int, wavs: Array[AudioStreamWAV], origin: Dictionary,
		note: String, replace_path: String = "") -> PackedStringArray:
	if replace_path.is_empty():
		return add_variants(definition, layer, wavs, origin, note)
	return save_wavs_replacing(definition, layer, wavs, origin, note, PackedStringArray([replace_path]))


## JUG-213: «Guardar en…» reemplazando varios archivos a la vez, emparejados por orden: `wavs[i]` toma el lugar
## de `replace_paths[i]` (que va a `_quitados/`, y su estrella y nota pasan al nuevo). Si hay más sonidos que
## archivos a reemplazar, los que sobran quedan como variantes nuevas. Un solo paso de «Deshacer».
## Devuelve las rutas nuevas en el mismo orden que `wavs` (vacío si no se pudo nada).
func save_wavs_replacing(definition: SoundEventDefinition, layer: int, wavs: Array[AudioStreamWAV], origin: Dictionary,
		note: String, replace_paths: PackedStringArray) -> PackedStringArray:
	last_error = ""
	var out := PackedStringArray()
	if wavs.is_empty():
		last_error = "No hay nada para guardar."
		return out
	for path in replace_paths:
		if not FileAccess.file_exists(path) or not path.begins_with(definition.folder + "/"):
			last_error = "El archivo a reemplazar (%s) ya no está en esa ficha." % path.get_file()
			return out
	var dir := layer_dir(definition, layer)
	if DirAccess.make_dir_recursive_absolute(_os(dir)) != OK:
		last_error = "No se pudo crear la carpeta %s." % dir
		return out
	var before := _origins_text(definition.folder)
	var moved: Array = []
	for i in wavs.size():
		var target := dir.path_join(next_name(definition, layer, "wav"))
		var error := wavs[i].save_to_wav(target)
		if error != OK:
			last_error = "No se pudo escribir %s (%s)." % [target.get_file(), error_string(error)]
			break
		var extra := note if wavs.size() == 1 else "%s, %d de %d" % [note, i + 1, wavs.size()]
		write_origin(definition.folder, target, _noted(origin, extra))
		if i < replace_paths.size():
			var removed := _move_out(definition.folder, replace_paths[i])
			if not removed.is_empty():
				_link_replacement(definition.folder, removed, target, note)
				moved.append([replace_paths[i], removed])
		out.append(target)
	if not out.is_empty():
		_remember(definition.folder, _replace_text(out, moved), Array(out), moved, before)
	return out


## Texto del paso de «Deshacer» de un reemplazo: «reemplazar main_01.wav por main_04.wav» o «reemplazar 3 archivos…».
static func _replace_text(created: PackedStringArray, moved: Array) -> String:
	if moved.is_empty():
		return "agregar %s" % created[0].get_file() if created.size() == 1 else "agregar %d archivos (%s…)" % [created.size(), created[0].get_file()]
	if moved.size() == 1 and created.size() == 1:
		return "reemplazar %s por %s" % [str(moved[0][0]).get_file(), created[0].get_file()]
	var text := "reemplazar %d archivos (%s…)" % [moved.size(), str(moved[0][0]).get_file()] if moved.size() > 1 \
		else "reemplazar %s por %s" % [str(moved[0][0]).get_file(), created[0].get_file()]
	var added := created.size() - moved.size()
	return text + ((" y agregar %d" % added) if added > 0 else "")


## JUG-205: archivos soltados desde Windows (o elegidos con «Agregar archivo…») a una capa de una ficha.
## Un WAV que se puede ajustar se copia tal cual; un Ogg, un MP3 o un WAV comprimido se convierte a WAV de
## 16 bits (como D439). El original de la computadora nunca se toca. Con `replace_path` (un solo archivo)
## el reemplazado va a `_quitados/`. Un solo paso de «Deshacer». Devuelve las rutas nuevas.
func import_files(definition: SoundEventDefinition, layer: int, sources: PackedStringArray, origin: Dictionary,
		replace_path: String = "") -> PackedStringArray:
	return import_files_replacing(definition, layer, sources, origin,
		PackedStringArray([replace_path]) if not replace_path.is_empty() else PackedStringArray())


## JUG-213: como `import_files`, reemplazando varios archivos de la capa emparejados por orden: el archivo
## `sources[i]` toma el lugar de `replace_paths[i]` (que va a `_quitados/`). Los que sobran quedan como
## variantes nuevas. Un solo paso de «Deshacer». Devuelve las rutas nuevas (solo las que se pudieron).
func import_files_replacing(definition: SoundEventDefinition, layer: int, sources: PackedStringArray, origin: Dictionary,
		replace_paths: PackedStringArray) -> PackedStringArray:
	last_error = ""
	var out := PackedStringArray()
	if sources.is_empty():
		last_error = "No hay archivos para agregar."
		return out
	for path in replace_paths:
		if not FileAccess.file_exists(path) or not path.begins_with(definition.folder + "/"):
			last_error = "El archivo a reemplazar (%s) ya no está en esa ficha." % path.get_file()
			return out
	var dir := layer_dir(definition, layer)
	if DirAccess.make_dir_recursive_absolute(_os(dir)) != OK:
		last_error = "No se pudo crear la carpeta %s." % dir
		return out
	var before := _origins_text(definition.folder)
	var problems := PackedStringArray()
	var moved: Array = []
	for i in sources.size():
		var source := sources[i]
		if not _readable(source):
			problems.append(last_error)
			continue
		var stream := load_stream(source)
		var target := ""
		var piece := origin.duplicate()
		if stream != null and SoundWavTools.editable(stream):
			target = dir.path_join(next_name(definition, layer, "wav"))
			if DirAccess.copy_absolute(_os(source), _os(target)) != OK:
				problems.append("No se pudo copiar %s." % source.get_file())
				continue
		else:
			var wav := SoundWavTools.decode(stream) if stream != null else null
			if wav == null:
				problems.append("No se pudo convertir %s: Godot no pudo leer sus muestras." % source.get_file())
				continue
			target = dir.path_join(next_name(definition, layer, "wav"))
			if wav.save_to_wav(target) != OK:
				problems.append("No se pudo escribir %s." % target.get_file())
				continue
			piece = _noted(origin, "%s convertido a WAV" % source.get_file())
		write_origin(definition.folder, target, piece)
		# Emparejado por orden: el que no se pudo leer no corre a los demás de lugar.
		if i < replace_paths.size():
			var removed := _move_out(definition.folder, replace_paths[i])
			if not removed.is_empty():
				moved.append([replace_paths[i], removed])
				_link_replacement(definition.folder, removed, target, "reemplazado por un archivo agregado")
		out.append(target)
	if not out.is_empty():
		_remember(definition.folder, _replace_text(out, moved), Array(out), moved, before)
	last_error = " ".join(problems)
	return out


# --- Papelera (JUG-205) -------------------------------------------------------------------------------

## Todo lo que hay en las carpetas `_quitados/` de la biblioteca: [{kind, path, folder (la ficha), sub (carpeta
## de la capa), file, modified (unix), removed_at, reason}], lo más nuevo primero. `kind` es «file» (una
## grabación de una capa) o, desde JUG-213, «version» (una versión vieja de la ficha que pasó de
## `_versiones/` a `_quitados/_versiones/` al guardar más de 10 veces; `sub` = «_versiones»).
func trash_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if DirAccess.dir_exists_absolute(root):
		_find_trash(root, out)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["modified"]) > int(b["modified"]) if int(a["modified"]) != int(b["modified"]) else str(a["path"]) < str(b["path"]))
	return out


## «Devolver»: saca `trash_path` de `<ficha>/_quitados/<capa>/` y lo vuelve a poner en `<ficha>/<capa>/`.
## Si ya hay un archivo con ese nombre, toma uno nuevo (nunca pisa). Su origen va con él. Queda un paso de
## «Deshacer» en la ficha (deshacerlo lo vuelve a `_quitados/`). Devuelve la ruta nueva o «».
func restore_from_trash(trash_path: String) -> String:
	last_error = ""
	var marker := "/" + REMOVED_DIR + "/"
	var cut := trash_path.find(marker)
	if cut < 0 or not FileAccess.file_exists(trash_path):
		last_error = "%s ya no está en la papelera." % trash_path.get_file()
		return ""
	var folder := trash_path.substr(0, cut)
	var relative := trash_path.substr(cut + marker.length())
	var sub := relative.get_base_dir()
	if sub.is_empty() or sub.begins_with("_"):
		last_error = "%s no es una grabación de una capa: no se devuelve." % trash_path.get_file()
		return ""
	var dir := folder.path_join(sub)
	var target := dir.path_join(trash_path.get_file())
	if FileAccess.file_exists(target) or _name_used_before(folder, sub, trash_path.get_file(), trash_path):
		target = dir.path_join(_free_name(folder, sub, trash_path.get_extension()))
	if DirAccess.make_dir_recursive_absolute(_os(dir)) != OK:
		last_error = "No se pudo crear la carpeta %s." % dir
		return ""
	var before := _origins_text(folder)
	var origin := read_origin(folder, folder.path_join(relative))
	var error := DirAccess.rename_absolute(_os(trash_path), _os(target))
	if error != OK:
		last_error = "No se pudo devolver %s (%s)." % [trash_path.get_file(), error_string(error)]
		return ""
	if FileAccess.file_exists(trash_path + ".import"):
		DirAccess.rename_absolute(_os(trash_path + ".import"), _os(target + ".import"))
	_move_note(folder, trash_path, target)
	if target.get_file() != trash_path.get_file():
		write_origin(folder, target, origin)
	_remember(folder, "devolver %s de la papelera" % target.get_file(), [target], [], before)
	return target


## Nombre libre `<capa>_NN.<ext>` para la carpeta `sub` de la ficha (mira también `_quitados/`).
static func _free_name(folder: String, sub: String, extension: String) -> String:
	var highest := 0
	var pattern := RegEx.create_from_string("^" + sub + "_(\\d+)\\.")
	for dir in [folder.path_join(sub), folder.path_join(REMOVED_DIR).path_join(sub)]:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file in DirAccess.get_files_at(dir):
			var found := pattern.search(file)
			if found != null:
				highest = maxi(highest, int(found.get_string(1)))
	return "%s_%02d.%s" % [sub, highest + 1, extension.to_lower()]


## Si otro archivo de `_quitados/<sub>/` (no el que se devuelve) ya usa ese nombre: así se evita que al
## deshacer se pisen dos archivos con el mismo nombre.
static func _name_used_before(folder: String, sub: String, file: String, except: String) -> bool:
	var other := folder.path_join(REMOVED_DIR).path_join(sub).path_join(file)
	return other != except and FileAccess.file_exists(other)


func _find_trash(dir: String, out: Array[Dictionary]) -> void:
	for sub in DirAccess.get_directories_at(dir):
		if sub == REMOVED_DIR:
			# Cuándo y por qué se quitó cada archivo: sale del registro de «Deshacer» de la ficha.
			var why := {}
			for step: Variant in _steps(dir):
				for move: Variant in (step as Dictionary).get("moved", []):
					why[str(move[1])] = [str((step as Dictionary).get("time", "")), str((step as Dictionary).get("text", ""))]
			_collect_trash(dir, dir.path_join(sub), out, why)
			_collect_versions(dir, dir.path_join(sub).path_join(VERSIONS_DIR), out)
		elif not sub.begins_with("_"):
			_find_trash(dir.path_join(sub), out)


func _collect_trash(folder: String, dir: String, out: Array[Dictionary], why: Dictionary) -> void:
	for file in DirAccess.get_files_at(dir):
		if not SoundLibrary.AUDIO_EXTENSIONS.has(file.get_extension().to_lower()):
			continue
		var path := dir.path_join(file)
		var relative := path.trim_prefix(folder.path_join(REMOVED_DIR) + "/")
		var known: Array = why.get(path.trim_prefix(folder + "/"), ["", ""])
		out.append({"kind": "file", "path": path, "folder": folder, "sub": relative.get_base_dir(), "file": file,
			"modified": FileAccess.get_modified_time(path), "removed_at": known[0], "reason": known[1]})
	for sub in DirAccess.get_directories_at(dir):
		if sub != VERSIONS_DIR:
			_collect_trash(folder, dir.path_join(sub), out, why)


## JUG-213: versiones viejas de la ficha que quedaron en `_quitados/_versiones/` (solo las `.tres`).
func _collect_versions(folder: String, dir: String, out: Array[Dictionary]) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() != "tres":
			continue
		var path := dir.path_join(file)
		out.append({"kind": "version", "path": path, "folder": folder, "sub": VERSIONS_DIR, "file": file,
			"modified": FileAccess.get_modified_time(path), "removed_at": "", "saved_at": version_date(path),
			"reason": "versión vieja de la ficha (se guardó más de %d veces)" % MAX_VERSIONS})


## El origen con una nota entre paréntesis en la fuente.
static func _noted(origin: Dictionary, note: String) -> Dictionary:
	var out := origin.duplicate()
	var source := str(origin.get("fuente", "")).strip_edges()
	out["fuente"] = ("%s (%s)" % [source, note]) if not source.is_empty() else "sin anotar (%s)" % note
	return out


## JUG-204: «Exportar…» del editor: escribe el sonido como WAV en cualquier carpeta. Si ya había un
## archivo con ese nombre, antes lo renombra a «<nombre> (respaldo AAAA-MM-DD hh-mm-ss).wav» en la misma
## carpeta: nunca se pisa nada. Devuelve la ruta del respaldo («» si no hizo falta) o «!» si falló.
func export_clip(clip: SoundClip, path: String, bits: int = 16) -> String:
	return export_bytes(SoundWavTools.wav_bytes(clip, bits), path)


## Lo mismo que `export_clip` con el archivo WAV ya armado (SoundWavTools.wav_bytes, en otro hilo).
func export_bytes(bytes: PackedByteArray, path: String) -> String:
	last_error = ""
	var backup := ""
	if FileAccess.file_exists(path):
		var when := Time.get_datetime_dict_from_system()
		backup = "%s (respaldo %04d-%02d-%02d %02d-%02d-%02d).%s" % [path.get_basename(), when["year"], when["month"],
			when["day"], when["hour"], when["minute"], when["second"], path.get_extension()]
		var n := 2
		while FileAccess.file_exists(backup):
			backup = "%s (respaldo %04d-%02d-%02d %02d-%02d-%02d) %d.%s" % [path.get_basename(), when["year"], when["month"],
				when["day"], when["hour"], when["minute"], when["second"], n, path.get_extension()]
			n += 1
		var moved := DirAccess.rename_absolute(_os(path), _os(backup))
		if moved != OK:
			last_error = "Ya hay un %s y no se pudo guardar su respaldo (%s): no se exportó." % [path.get_file(), error_string(moved)]
			return "!"
	var error := OK
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		error = FileAccess.get_open_error()
	else:
		file.store_buffer(bytes)
		file.close()
	if error != OK:
		last_error = "No se pudo escribir %s (%s)." % [path.get_file(), error_string(error)]
		if not backup.is_empty() and not FileAccess.file_exists(path):
			DirAccess.rename_absolute(_os(backup), _os(path))
		return "!"
	return backup


## Lee un archivo de audio de la carpeta del usuario (sin la caché de recursos), o null.
static func load_stream(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	match path.get_extension().to_lower():
		"wav":
			return AudioStreamWAV.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			return AudioStreamMP3.load_from_file(path)
	return null

## Nombre libre para un archivo nuevo de la capa: `<capa>_NN.<ext>`, con NN más alto que cualquiera ya
## usado en la carpeta o en `_quitados/`.
static func next_name(definition: SoundEventDefinition, layer: int, extension: String) -> String:
	var dir := layer_dir(definition, layer)
	var prefix := dir.get_file()
	var highest := 0
	var pattern := RegEx.create_from_string("^" + prefix + "_(\\d+)\\.")
	for folder in [dir, definition.folder.path_join(REMOVED_DIR).path_join(prefix)]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			var found := pattern.search(file)
			if found != null:
				highest = maxi(highest, int(found.get_string(1)))
	return "%s_%02d.%s" % [prefix, highest + 1, extension.to_lower()]


# --- Deshacer -----------------------------------------------------------------------------------------

func can_undo(folder: String) -> bool:
	return not _steps(folder).is_empty()


## Qué deshace `undo` en esa carpeta, en palabras («» si nada).
func undo_text(folder: String) -> String:
	var steps := _steps(folder)
	return str((steps[steps.size() - 1] as Dictionary).get("text", "")) if not steps.is_empty() else ""


## Cuántos cambios de archivos se pueden deshacer en esa carpeta.
func undo_count(folder: String) -> int:
	return _steps(folder).size()


## Deshace el último cambio de archivos de la ficha (aunque sea de otra sesión del laboratorio): lo
## creado va a `_quitados/` y lo movido vuelve a su lugar; `origen.cfg` vuelve a como estaba. Devuelve
## lo que deshizo o «».
func undo(folder: String) -> String:
	last_error = ""
	var steps := _steps(folder)
	if steps.is_empty():
		last_error = "No hay cambios de archivos para deshacer."
		return ""
	var step: Dictionary = steps.pop_back()
	_save_steps(folder, steps)
	for relative: Variant in step.get("created", []):
		var path := folder.path_join(str(relative))
		if FileAccess.file_exists(path):
			_move_out(folder, path)
	for move: Variant in step.get("moved", []):
		var back := folder.path_join(str(move[0]))
		var from := folder.path_join(str(move[1]))
		if not FileAccess.file_exists(from):
			last_error = "%s ya no está en _quitados: no se pudo devolver." % back.get_file()
			continue
		if FileAccess.file_exists(back):
			last_error = "Ya hay otro %s en su lugar: no se pisó." % back.get_file()
			continue
		DirAccess.make_dir_recursive_absolute(_os(back.get_base_dir()))
		if DirAccess.rename_absolute(_os(from), _os(back)) != OK:
			last_error = "No se pudo devolver %s." % back.get_file()
			continue
		if FileAccess.file_exists(from + ".import"):
			DirAccess.rename_absolute(_os(from + ".import"), _os(back + ".import"))
		_move_note(folder, from, back)
	var origins := str(step["origins"])
	var origin_path := folder.path_join(SoundValidator.ORIGIN_FILE)
	if origins.is_empty():
		# Antes no había origen.cfg: se guarda lo que hay en _quitados en vez de borrarlo.
		if FileAccess.file_exists(origin_path):
			_move_out(folder, origin_path)
	else:
		var file := FileAccess.open(origin_path, FileAccess.WRITE)
		if file != null:
			file.store_string(origins)
			file.close()
	return str(step["text"])


# --- Origen -------------------------------------------------------------------------------------------

## Origen anotado para `path` (su sección o la general `[*]`): {fuente, autor, licencia}.
func read_origin(folder: String, path: String) -> Dictionary:
	var config := ConfigFile.new()
	var out := {"fuente": "", "autor": "", "licencia": SoundValidator.UNKNOWN_LICENSE}
	if config.load(folder.path_join(SoundValidator.ORIGIN_FILE)) != OK:
		return out
	var relative := path.trim_prefix(folder + "/")
	var section := relative if config.has_section(relative) else "*"
	if not config.has_section(section):
		return out
	out["fuente"] = str(config.get_value(section, "fuente", config.get_value(section, "origen", "")))
	out["autor"] = str(config.get_value(section, "autor", ""))
	out["licencia"] = str(config.get_value(section, "licencia", SoundValidator.UNKNOWN_LICENSE))
	return out


## Anota el origen de `path` en su propia sección de `origen.cfg`. `origen` (lo que leen el validador
## y los créditos) junta la fuente y el autor.
func write_origin(folder: String, path: String, origin: Dictionary) -> Error:
	var config := ConfigFile.new()
	var cfg_path := folder.path_join(SoundValidator.ORIGIN_FILE)
	if FileAccess.file_exists(cfg_path) and config.load(cfg_path) != OK:
		last_error = "origen.cfg no se pudo leer; no se cambió."
		return ERR_FILE_CORRUPT
	var section := path.trim_prefix(folder + "/")
	var source := str(origin.get("fuente", "")).strip_edges()
	var author := str(origin.get("autor", "")).strip_edges()
	var license := str(origin.get("licencia", "")).strip_edges()
	if license.is_empty():
		license = SoundValidator.UNKNOWN_LICENSE
	if source.is_empty():
		source = "sin anotar"
	config.set_value(section, "origen", source + ((", autor: " + author) if not author.is_empty() else ""))
	config.set_value(section, "fuente", source)
	config.set_value(section, "autor", author)
	config.set_value(section, "licencia", license)
	return config.save(cfg_path)


# --- Notas, versiones anteriores y varios a la vez (JUG-207) --------------------------------------------

## Estrella y nota de un archivo: {star: bool, text: String}.
func note_of(folder: String, path: String) -> Dictionary:
	var entry: Dictionary = notes(folder).get(path.trim_prefix(folder + "/"), {})
	return {"star": bool(entry.get("star", false)), "text": str(entry.get("text", ""))}


## Cambia la estrella y la nota de un archivo (se guardan en `_versiones/notas.json`). Devuelve si pudo.
func set_note(folder: String, path: String, star: bool, text: String) -> bool:
	last_error = ""
	if not FileAccess.file_exists(path) or not path.begins_with(folder + "/"):
		last_error = "El archivo %s ya no está en la ficha." % path.get_file()
		return false
	var files := notes(folder)
	var relative := path.trim_prefix(folder + "/")
	var entry: Dictionary = files.get(relative, {})
	entry["star"] = star
	entry["text"] = text.strip_edges()
	if not star:
		entry.erase("star")
	if str(entry["text"]).is_empty():
		entry.erase("text")
	if entry.is_empty():
		files.erase(relative)
	else:
		files[relative] = entry
	return _save_notes(folder, files)


## Todo lo anotado de la ficha: ruta relativa → {star, text, previous, replaced_at, reason}.
func notes(folder: String) -> Dictionary:
	var path := folder.path_join(VERSIONS_DIR).path_join(NOTES_FILE)
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and (data as Dictionary).get("files") is Dictionary:
		return (data as Dictionary)["files"]
	return {}


## Archivos con estrella de la ficha (rutas completas, solo los que siguen en sus capas).
func favorite_paths(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	var files := notes(folder)
	for relative: String in files:
		if bool((files[relative] as Dictionary).get("star", false)) and not relative.begins_with(REMOVED_DIR + "/") \
				and FileAccess.file_exists(folder.path_join(relative)):
			out.append(folder.path_join(relative))
	return out


## Versiones anteriores de `path` que siguen en `_quitados/` (la más nueva primero):
## [{path, file, time, reason}]. Sigue la cadena anotada al reemplazar y, para lo de antes de JUG-207,
## el registro de «Deshacer».
func file_history(folder: String, path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var files := notes(folder)
	var steps := _steps(folder)
	var current := path.trim_prefix(folder + "/")
	var seen := {current: true}
	for i in MAX_HISTORY:
		var entry: Dictionary = files.get(current, {})
		var previous := str(entry.get("previous", ""))
		var when := str(entry.get("replaced_at", ""))
		var reason := str(entry.get("reason", ""))
		if previous.is_empty():
			for k in range(steps.size() - 1, -1, -1):
				var step: Dictionary = steps[k]
				var moved: Array = step.get("moved", [])
				if (step.get("created", []) as Array).has(current) and not moved.is_empty():
					previous = str(moved[0][1])
					when = str(step.get("time", ""))
					reason = str(step.get("text", ""))
					break
		if previous.is_empty() or seen.has(previous):
			break
		seen[previous] = true
		var full := folder.path_join(previous)
		if FileAccess.file_exists(full):
			out.append({"path": full, "file": previous.get_file(), "time": when, "reason": reason})
		current = previous
	return out


## «Volver a esta versión»: `version_path` (una versión anterior en `_quitados/`) vuelve a la capa con un
## nombre nuevo y `current_path` va a `_quitados/`. La estrella y la nota del archivo pasan a la versión
## devuelta; la de ahora queda como su versión anterior. Un solo paso de «Deshacer». Devuelve la ruta nueva.
func revert_to_version(definition: SoundEventDefinition, layer: int, current_path: String, version_path: String) -> String:
	last_error = ""
	var folder := definition.folder
	if not FileAccess.file_exists(current_path) or not current_path.begins_with(folder + "/"):
		last_error = "El archivo %s ya no está en la ficha." % current_path.get_file()
		return ""
	if not FileAccess.file_exists(version_path) or not version_path.begins_with(folder.path_join(REMOVED_DIR) + "/"):
		last_error = "La versión %s ya no está en la papelera de la ficha." % version_path.get_file()
		return ""
	var dir := layer_dir(definition, layer)
	if DirAccess.make_dir_recursive_absolute(_os(dir)) != OK:
		last_error = "No se pudo crear la carpeta %s." % dir
		return ""
	var before := _origins_text(folder)
	var version_relative := version_path.trim_prefix(folder.path_join(REMOVED_DIR) + "/")
	var origin := read_origin(folder, folder.path_join(version_relative))
	var note := note_of(folder, current_path)
	var target := dir.path_join(next_name(definition, layer, version_path.get_extension()))
	var removed := _move_out(folder, current_path)
	if removed.is_empty():
		return ""
	var error := DirAccess.rename_absolute(_os(version_path), _os(target))
	if error != OK:
		last_error = "No se pudo devolver %s (%s)." % [version_path.get_file(), error_string(error)]
		DirAccess.rename_absolute(_os(removed), _os(current_path))
		_move_note(folder, removed, current_path)
		return ""
	if FileAccess.file_exists(version_path + ".import"):
		DirAccess.rename_absolute(_os(version_path + ".import"), _os(target + ".import"))
	var files := notes(folder)
	var version_key := version_path.trim_prefix(folder + "/")
	var removed_key := removed.trim_prefix(folder + "/")
	var older := str((files.get(version_key, {}) as Dictionary).get("previous", ""))
	files.erase(version_key)
	var removed_entry: Dictionary = files.get(removed_key, {})
	if older.is_empty():
		removed_entry.erase("previous")
	else:
		removed_entry["previous"] = older
	if removed_entry.is_empty():
		files.erase(removed_key)
	else:
		files[removed_key] = removed_entry
	var entry := {"previous": removed_key, "replaced_at": Time.get_datetime_string_from_system(false, true),
		"reason": "volver a la versión %s" % version_path.get_file()}
	if bool(note["star"]):
		entry["star"] = true
	if not str(note["text"]).is_empty():
		entry["text"] = note["text"]
	files[target.trim_prefix(folder + "/")] = entry
	_save_notes(folder, files)
	write_origin(folder, target, origin)
	_remember(folder, "volver a la versión %s de %s" % [version_path.get_file(), current_path.get_file()], [target],
		[[current_path, removed]], before)
	return target


## «Aplicar a los elegidos»: cada [ruta, AudioStreamWAV] de `items` (archivos de esta ficha) se escribe con
## un nombre nuevo y el original va a `_quitados/` (estrella, nota y origen pasan al nuevo, con `note`).
## Un solo paso de «Deshacer» para todos. Devuelve las rutas nuevas en el mismo orden («» si alguno falló).
func replace_many(definition: SoundEventDefinition, items: Array, note: String) -> PackedStringArray:
	last_error = ""
	var out := PackedStringArray()
	var folder := definition.folder
	var before := _origins_text(folder)
	var created: Array = []
	var moved: Array = []
	var problems := PackedStringArray()
	for item: Variant in items:
		var path := str(item[0])
		var wav := item[1] as AudioStreamWAV
		if wav == null or not FileAccess.file_exists(path) or not path.begins_with(folder + "/"):
			problems.append("%s ya no está en la ficha." % path.get_file())
			out.append("")
			continue
		var layer := 0
		for candidate: int in SoundEventDefinition.LAYER_FOLDERS:
			if (SoundEventDefinition.LAYER_FOLDERS[candidate] as Array).has(path.get_base_dir().get_file()):
				layer = candidate
		if layer == 0:
			problems.append("%s no está en una capa." % path.get_file())
			out.append("")
			continue
		var target := layer_dir(definition, layer).path_join(next_name(definition, layer, "wav"))
		var error := wav.save_to_wav(target)
		if error != OK:
			problems.append("No se pudo escribir %s (%s)." % [target.get_file(), error_string(error)])
			out.append("")
			continue
		var origin := read_origin(folder, path)
		origin["fuente"] = str(origin.get("fuente", "")) + (" (%s en el laboratorio)" % note)
		write_origin(folder, target, origin)
		var removed := _move_out(folder, path)
		if not removed.is_empty():
			_link_replacement(folder, removed, target, note)
			moved.append([path, removed])
		created.append(target)
		out.append(target)
	if not created.is_empty():
		var text := "%s: %s" % [note, str(created[0]).get_file()] if created.size() == 1 else "%s: %d archivos" % [note, created.size()]
		_remember(folder, text, created, moved, before)
	last_error = " ".join(problems)
	return out


## La nota de `from` pasa a `to` (los dos, rutas completas dentro de la ficha).
func _move_note(folder: String, from: String, to: String) -> void:
	var files := notes(folder)
	var key := from.trim_prefix(folder + "/")
	if not files.has(key):
		return
	files[to.trim_prefix(folder + "/")] = files[key]
	files.erase(key)
	_save_notes(folder, files)


## `new_path` reemplaza al archivo que quedó en `removed` (en `_quitados/`): hereda su estrella y su nota, y
## anota que su versión anterior es esa.
func _link_replacement(folder: String, removed: String, new_path: String, reason: String) -> void:
	var files := notes(folder)
	var old: Dictionary = files.get(removed.trim_prefix(folder + "/"), {})
	var entry := {"previous": removed.trim_prefix(folder + "/"), "replaced_at": Time.get_datetime_string_from_system(false, true), "reason": reason}
	if bool(old.get("star", false)):
		entry["star"] = true
	if not str(old.get("text", "")).is_empty():
		entry["text"] = old["text"]
	files[new_path.trim_prefix(folder + "/")] = entry
	_save_notes(folder, files)


func _save_notes(folder: String, files: Dictionary) -> bool:
	var file := FileAccess.open(_versions_dir(folder).path_join(NOTES_FILE), FileAccess.WRITE)
	if file == null:
		last_error = "No se pudo guardar la nota (%s)." % error_string(FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify({"version": 1, "files": files}, "\t"))
	file.close()
	return true


# --- Revisión guardada (JUG-213) ------------------------------------------------------------------------

## Lo revisado de los archivos de la ficha que quedó guardado: ruta relativa → {stamp, peak, clipped,
## loudness_db, warnings, quality, duration…}. {} si no hay archivo, no se puede leer o es de otra versión.
static func read_review_cache(folder: String) -> Dictionary:
	var path := folder.path_join(VERSIONS_DIR).path_join(REVIEW_FILE)
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and int((data as Dictionary).get("version", 0)) == REVIEW_VERSION and (data as Dictionary).get("files") is Dictionary:
		return (data as Dictionary)["files"]
	return {}


## Guarda lo revisado (`entries`: ruta relativa → resultado) en `_versiones/revision.json` de la ficha. Solo
## quedan los archivos que siguen existiendo. No es un sonido ni un cambio de archivos: no deja «Deshacer».
func write_review_cache(folder: String, entries: Dictionary) -> bool:
	if not DirAccess.dir_exists_absolute(folder):
		return false
	var kept := {}
	for relative: String in entries:
		if FileAccess.file_exists(folder.path_join(relative)):
			kept[relative] = entries[relative]
	var file := FileAccess.open(_versions_dir(folder).path_join(REVIEW_FILE), FileAccess.WRITE)
	if file == null:
		last_error = "No se pudo guardar lo revisado (%s)." % error_string(FileAccess.get_open_error())
		return false
	file.store_string(JSON.stringify({"version": REVIEW_VERSION, "files": kept}, "	"))
	file.close()
	return true


# --- Internos -----------------------------------------------------------------------------------------

## Si `source` es un archivo de audio que se puede leer (antes de copiar nada).
func _readable(source: String) -> bool:
	var extension := source.get_extension().to_lower()
	if not SoundLibrary.AUDIO_EXTENSIONS.has(extension):
		last_error = "Formato %s no admitido: usá WAV, Ogg o MP3." % (extension if not extension.is_empty() else "desconocido")
		return false
	if not FileAccess.file_exists(source):
		last_error = "No se encontró el archivo %s." % source
		return false
	# Antes de leerlo, la cabecera: un archivo que no es audio se rechaza con un mensaje claro (sin
	# errores del motor).
	if not _header_matches(source, extension):
		last_error = "El archivo %s no se pudo leer como audio %s: no se copió." % [source.get_file(), extension.to_upper()]
		return false
	var stream: AudioStream = null
	match extension:
		"wav":
			stream = AudioStreamWAV.load_from_file(source)
		"ogg":
			stream = AudioStreamOggVorbis.load_from_file(source)
		"mp3":
			stream = AudioStreamMP3.load_from_file(source)
	if stream == null or stream.get_length() <= 0.0:
		last_error = "El archivo %s no se pudo leer como audio: no se copió." % source.get_file()
		return false
	return true


## Si los primeros bytes son los de un WAV («RIFF…WAVE»), un Ogg («OggS») o un MP3 (etiqueta «ID3» o
## marca de cuadro 0xFFE).
static func _header_matches(path: String, extension: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 12:
		return false
	var head := file.get_buffer(12)
	file.close()
	match extension:
		"wav":
			return head.slice(0, 4).get_string_from_ascii() == "RIFF" and head.slice(8, 12).get_string_from_ascii() == "WAVE"
		"ogg":
			return head.slice(0, 4).get_string_from_ascii() == "OggS"
		"mp3":
			return head.slice(0, 3).get_string_from_ascii() == "ID3" or (head[0] == 0xFF and head[1] & 0xE0 == 0xE0)
	return false


## Copia `source` a la capa con un nombre nuevo y anota su origen. Devuelve la ruta nueva o «».
func _copy_in(definition: SoundEventDefinition, layer: int, source: String, origin: Dictionary) -> String:
	var dir := layer_dir(definition, layer)
	if DirAccess.make_dir_recursive_absolute(_os(dir)) != OK:
		last_error = "No se pudo crear la carpeta %s." % dir
		return ""
	var target := dir.path_join(next_name(definition, layer, source.get_extension()))
	var error := DirAccess.copy_absolute(_os(source), _os(target))
	if error != OK:
		last_error = "No se pudo copiar el archivo (%s)." % error_string(error)
		return ""
	write_origin(definition.folder, target, origin)
	return target


## Escribe `wav` (hecho a partir de `path`) con un nombre nuevo en la capa, le pasa el origen de `path`
## con la nota `note`, mueve `path` a `_quitados/` y lo anota para «Deshacer». Devuelve la ruta nueva o «».
func _write_derived(definition: SoundEventDefinition, layer: int, path: String, wav: AudioStreamWAV, note: String) -> String:
	var dir := layer_dir(definition, layer)
	DirAccess.make_dir_recursive_absolute(_os(dir))
	var target := dir.path_join(next_name(definition, layer, "wav"))
	var error := wav.save_to_wav(target)
	if error != OK:
		last_error = "No se pudo escribir el archivo nuevo (%s)." % error_string(error)
		return ""
	var before := _origins_text(definition.folder)
	var origin := read_origin(definition.folder, path)
	origin["fuente"] = str(origin.get("fuente", "")) + (" (%s en el laboratorio)" % note)
	write_origin(definition.folder, target, origin)
	var removed := _move_out(definition.folder, path)
	if not removed.is_empty():
		_link_replacement(definition.folder, removed, target, note)
	_remember(definition.folder, "%s: %s" % [note, path.get_file()], [target],
		[[path, removed]] if not removed.is_empty() else [], before)
	return target

## Mueve `path` a `<folder>/_quitados/<capa>/` (sin pisar nada). Devuelve dónde quedó o «».
func _move_out(folder: String, path: String) -> String:
	var relative := path.trim_prefix(folder + "/")
	var target := folder.path_join(REMOVED_DIR).path_join(relative)
	if FileAccess.file_exists(target):
		target = target.get_basename() + "_" + str(Time.get_unix_time_from_system()).replace(".", "") + "." + target.get_extension()
	DirAccess.make_dir_recursive_absolute(_os(target.get_base_dir()))
	# `.gdignore`: el editor de Godot no importa lo quitado (no va al juego exportado).
	var ignore := folder.path_join(REMOVED_DIR).path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		var marker := FileAccess.open(ignore, FileAccess.WRITE)
		if marker != null:
			marker.store_string("Archivos quitados desde el laboratorio de sonido (respaldo). Godot no los importa.\n")
			marker.close()
	var error := DirAccess.rename_absolute(_os(path), _os(target))
	if error != OK:
		last_error = "No se pudo mover %s a %s (%s)." % [path.get_file(), REMOVED_DIR, error_string(error)]
		return ""
	# Su importación (si el editor la creó) va con él: si no, el editor buscaría un archivo que no está.
	if FileAccess.file_exists(path + ".import"):
		DirAccess.rename_absolute(_os(path + ".import"), _os(target + ".import"))
	_move_note(folder, path, target)
	return target


func _origins_text(folder: String) -> String:
	var path := folder.path_join(SoundValidator.ORIGIN_FILE)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


## Anota un cambio de archivos en el registro de «Deshacer» de la ficha (en el disco, rutas relativas a
## la carpeta de la ficha: sigue valiendo si se mueve el proyecto).
func _remember(folder: String, text: String, created: Array, moved: Array, origins: String) -> void:
	var relative_created: Array = []
	for path: Variant in created:
		relative_created.append(str(path).trim_prefix(folder + "/"))
	var relative_moved: Array = []
	for move: Variant in moved:
		relative_moved.append([str(move[0]).trim_prefix(folder + "/"), str(move[1]).trim_prefix(folder + "/")])
	var steps := _steps(folder)
	steps.append({"text": text, "created": relative_created, "moved": relative_moved, "origins": origins,
		"time": Time.get_datetime_string_from_system(false, true)})
	while steps.size() > MAX_UNDO_STEPS:
		steps.pop_front()
	_save_steps(folder, steps)


## Pasos de «Deshacer» guardados para la ficha (del más viejo al más nuevo).
func _steps(folder: String) -> Array:
	var path := folder.path_join(VERSIONS_DIR).path_join(UNDO_FILE)
	if not FileAccess.file_exists(path):
		return []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and (data as Dictionary).get("steps") is Array:
		return (data as Dictionary)["steps"]
	return []


func _save_steps(folder: String, steps: Array) -> void:
	var path := _versions_dir(folder).path_join(UNDO_FILE)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		last_error = "No se pudo anotar el cambio para «Deshacer» (%s)." % error_string(FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"version": 1, "steps": steps}, "\t"))
	file.close()


## Carpeta `_versiones/` de la ficha, con su `.gdignore` (la crea si falta).
func _versions_dir(folder: String) -> String:
	var dir := folder.path_join(VERSIONS_DIR)
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(_os(dir))
	var ignore := dir.path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		var marker := FileAccess.open(ignore, FileAccess.WRITE)
		if marker != null:
			marker.store_string("Versiones guardadas de la ficha y registro de «Deshacer» del laboratorio de sonido. Godot no las importa.\n")
			marker.close()
	return dir


## Ruta libre en `_versiones/` para una versión con esa fecha.
func _free_version_path(definition: SoundEventDefinition, dir: String, when: Dictionary) -> String:
	var base := "%s_%04d-%02d-%02d_%02d-%02d-%02d" % [definition.resource_path.get_file().get_basename(),
		when["year"], when["month"], when["day"], when["hour"], when["minute"], when["second"]]
	var target := dir.path_join(base + ".tres")
	var n := 2
	while FileAccess.file_exists(target):
		target = dir.path_join("%s_%02d.tres" % [base, n])
		n += 1
	return target

## Ruta del sistema (las funciones de archivos funcionan igual con res://, user:// o rutas absolutas).
static func _os(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path

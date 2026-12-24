class_name SoundLibrary
extends RefCounted

## Biblioteca de sonidos (doc 20 §8, JUG-193 S-1d). Recorre `assets/sound/`, carga cada ficha
## (`SoundEventDefinition` en un `.tres`) y llena sus grabaciones desde las subcarpetas de capa de su
## propia carpeta. Une las fichas con el juego por `explosive_ids`, `weapon_ids` y `material_ids`, sin
## tocar las definiciones del juego.
##
## Archivos recién copiados que Godot todavía no importó (sin `.import`) se cargan directo del disco
## (`load_from_file`), así se pueden probar sin abrir el editor; el validador avisa que hay que abrir el
## editor una vez antes de exportar el juego.

const DEFAULT_ROOT: String = "res://assets/sound"
const AUDIO_EXTENSIONS: PackedStringArray = ["wav", "ogg", "mp3"]

## Fichas cargadas, en orden alfabético de ruta.
var definitions: Array[SoundEventDefinition] = []
## Uniones con el juego: id → ficha (la primera en orden alfabético si hay conflicto).
var by_explosive: Dictionary = {}
var by_weapon: Dictionary = {}
var by_material: Dictionary = {}
## JUG-251: por clave de fuente (SoundSource.key): `source_ids` y también `explosive:<id>`, `weapon:<id>` y
## `material:<id>` de las listas viejas.
var by_source: Dictionary = {}
## Por `event_id`.
var by_event: Dictionary = {}
## Avisos de la carga (conflictos, archivos que no se pudieron leer).
var warnings := PackedStringArray()
## Archivos cargados sin importar (ruta).
var unimported := PackedStringArray()
var root: String = DEFAULT_ROOT


## Carga todo lo que haya bajo `root_path`. Sin carpeta, queda vacía (sin error).
## `cache_mode` (JUG-199): con CACHE_MODE_REPLACE (lo normal) las fichas ya cargadas se refrescan desde
## el disco en el mismo objeto; el validador del laboratorio usa CACHE_MODE_IGNORE para leer copias
## aparte y no pisar las perillas sin guardar.
func load_all(root_path: String = DEFAULT_ROOT, cache_mode: ResourceLoader.CacheMode = ResourceLoader.CACHE_MODE_REPLACE) -> SoundLibrary:
	root = root_path.trim_suffix("/")
	definitions.clear()
	by_explosive.clear()
	by_weapon.clear()
	by_material.clear()
	by_source.clear()
	by_event.clear()
	warnings.clear()
	unimported.clear()
	if not DirAccess.dir_exists_absolute(root):
		return self
	var paths := PackedStringArray()
	_find_definitions(root, paths)
	paths.sort()
	for path in paths:
		var definition := ResourceLoader.load(path, "", cache_mode) as SoundEventDefinition
		if definition == null:
			continue
		definition.folder = path.get_base_dir()
		for layer: int in SoundEventDefinition.LAYER_FOLDERS:
			var streams: Array[AudioStream] = []
			if definition.has_layer(layer):
				streams = load_layer(definition.folder, layer)
			definition.set_streams(layer, streams)
		definitions.append(definition)
		_link(by_explosive, definition.explosive_ids, definition, "la explosión")
		_link(by_weapon, definition.weapon_ids, definition, "el arma")
		_link(by_material, definition.material_ids, definition, "el material")
		# Las claves de las listas viejas ya avisaron arriba si chocan; las de `source_ids` avisan aquí.
		_link(by_source, source_keys(definition), definition, "")
		_link(by_source, definition.source_ids, definition, "la fuente")
		if not definition.event_id.is_empty():
			_link(by_event, PackedStringArray([definition.event_id]), definition, "el evento")
	return self


## JUG-251: claves de fuente que cubre una ficha (sus `source_ids` y las listas viejas convertidas).
static func source_keys(definition: SoundEventDefinition) -> PackedStringArray:
	var out := PackedStringArray()
	for id in definition.explosive_ids:
		out.append(SoundSource.explosive_key(id))
	for id in definition.weapon_ids:
		out.append(SoundSource.weapon_key(id))
	for id in definition.material_ids:
		out.append(SoundSource.material_key(id))
	for key in definition.source_ids:
		if not out.has(key):
			out.append(key)
	return out


## JUG-251: la ficha unida a la fuente `key` (aunque todavía no tenga grabaciones), o null.
func definition_for_source(key: String) -> SoundEventDefinition:
	return by_source.get(key, null)


## JUG-251: si la fuente `key` tiene una ficha con grabaciones principales.
func has_recordings_for(key: String) -> bool:
	var definition := definition_for_source(key)
	return definition != null and not definition.variants.is_empty()


## Grabaciones de una capa (`SoundEventDefinition.LAYER_*`) en `folder`, en orden alfabético.
func load_layer(folder: String, layer: int) -> Array[AudioStream]:
	var streams: Array[AudioStream] = []
	for path in audio_files(folder, layer):
		var stream := load_audio(path)
		if stream != null:
			streams.append(stream)
	return streams


## Rutas de los archivos de audio de una capa (en la primera subcarpeta de la capa que exista).
static func audio_files(folder: String, layer: int) -> PackedStringArray:
	var out := PackedStringArray()
	for sub: String in SoundEventDefinition.LAYER_FOLDERS[layer]:
		var dir := folder.path_join(sub)
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file in DirAccess.get_files_at(dir):
			# En un juego exportado solo quedan los `.import`: el nombre original es lo de antes.
			var name := file.trim_suffix(".import").trim_suffix(".remap")
			if AUDIO_EXTENSIONS.has(name.get_extension().to_lower()) and not out.has(dir.path_join(name)):
				out.append(dir.path_join(name))
		out.sort()
		return out
	return out


## Carga un archivo de audio: importado (lo normal) o directo del disco si todavía no se importó.
func load_audio(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	var stream: AudioStream = null
	match path.get_extension().to_lower():
		"wav":
			stream = AudioStreamWAV.load_from_file(path)
		"ogg":
			stream = AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			stream = AudioStreamMP3.load_from_file(path)
	if stream == null:
		warnings.append("No se pudo leer %s." % path)
	elif not unimported.has(path):
		unimported.append(path)
	return stream


func _find_definitions(dir: String, out: PackedStringArray) -> void:
	for file in DirAccess.get_files_at(dir):
		var name := file.trim_suffix(".remap")
		if name.get_extension() == "tres":
			out.append(dir.path_join(name))
	for sub in DirAccess.get_directories_at(dir):
		# JUG-201: las carpetas que empiezan con «_» (`_quitados/`, `_versiones/`) son respaldos del
		# laboratorio de sonido, no fichas.
		if sub.begins_with("_"):
			continue
		_find_definitions(dir.path_join(sub), out)


func _link(table: Dictionary, ids: PackedStringArray, definition: SoundEventDefinition, what: String) -> void:
	for id in ids:
		if id.is_empty():
			continue
		if table.has(id):
			var first: SoundEventDefinition = table[id]
			if what.is_empty() or first == definition:
				continue
			warnings.append("Conflicto: %s «%s» está en dos fichas (%s y %s); se usa la primera."
				% [what, id, first.resource_path, definition.resource_path])
			continue
		table[id] = definition

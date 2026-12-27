class_name HudSettings
extends RefCounted

## JUG-297: preferencias de la interfaz (tipo de letra, panel de pruebas, datos completos), guardadas en
## `user://hud.cfg`. Una sola instancia (`shared()`); avisa con `changed` para que todo se vuelva a dibujar.
##
## Tipo de letra: cada carpeta de `res://assets/fonts/` con un `*-Regular.ttf` (y, si está, `*-Bold.ttf`) es
## una opción; también los `.ttf` sueltos que se pongan en `user://fonts/`. «Sistema» es la letra de Godot.

signal changed

const PATH: String = "user://hud.cfg"
const SECTION: String = "hud"
const FONTS_DIR: String = "res://assets/fonts"
const USER_FONTS_DIR: String = "user://fonts"
const DEFAULT_FONT: String = "jetbrains_mono"
const SYSTEM_FONT: String = "sistema"

static var _shared: HudSettings
## Las pruebas lo apagan para no tocar las preferencias del usuario.
static var persistent: bool = true

var font_id: String = DEFAULT_FONT
## El panel de pruebas (soldados, disparos, guardar el campo…) desplegado.
var show_tools: bool = false
## El panel de texto anterior, con todos los datos de los seleccionados.
var show_full_data: bool = false
## JUG-300: destellos y fallas de imagen de la mira al disparar (apagado: solo vibra).
var sight_glitches: bool = true


static func shared() -> HudSettings:
	if _shared == null:
		_shared = HudSettings.new()
		_shared.load_file()
	return _shared


func load_file() -> void:
	var file := ConfigFile.new()
	if not persistent or file.load(PATH) != OK:
		return
	font_id = str(file.get_value(SECTION, "font", font_id))
	show_tools = bool(file.get_value(SECTION, "show_tools", show_tools))
	show_full_data = bool(file.get_value(SECTION, "show_full_data", show_full_data))
	sight_glitches = bool(file.get_value(SECTION, "sight_glitches", sight_glitches))


func set_font(id: String) -> void:
	font_id = id
	_store()


func set_show_tools(on: bool) -> void:
	show_tools = on
	_store()


func set_show_full_data(on: bool) -> void:
	show_full_data = on
	_store()


func set_sight_glitches(on: bool) -> void:
	sight_glitches = on
	_store()


func _store() -> void:
	if persistent:
		var file := ConfigFile.new()
		file.set_value(SECTION, "font", font_id)
		file.set_value(SECTION, "show_tools", show_tools)
		file.set_value(SECTION, "show_full_data", show_full_data)
		file.set_value(SECTION, "sight_glitches", sight_glitches)
		var error := file.save(PATH)
		if error != OK:
			push_warning("No se pudieron guardar las preferencias de la interfaz: %s" % error_string(error))
	changed.emit()


## Letras disponibles: {id: nombre para el menú}.
static func font_choices() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for folder in ResourceLoader.list_directory(FONTS_DIR):
		if folder.ends_with("/"):
			var id := folder.trim_suffix("/")
			if not _face(FONTS_DIR.path_join(id), "Regular").is_empty():
				found[id] = id.replace("_", " ").capitalize()
	if DirAccess.dir_exists_absolute(USER_FONTS_DIR):
		for file in DirAccess.get_files_at(USER_FONTS_DIR):
			if file.get_extension().to_lower() in ["ttf", "otf"]:
				found[USER_FONTS_DIR.path_join(file)] = file.get_basename()
	found[SYSTEM_FONT] = "Sistema"
	return found


## La letra elegida (null: la de Godot). Si falta el archivo, también la de Godot.
func load_font(bold: bool) -> Font:
	if font_id == SYSTEM_FONT:
		return null
	if font_id.begins_with(USER_FONTS_DIR):
		var loose := FontFile.new()
		return loose if loose.load_dynamic_font(font_id) == OK else null
	var folder := FONTS_DIR.path_join(font_id)
	var path := _face(folder, "Bold" if bold else "Regular")
	if path.is_empty():
		path = _face(folder, "Regular")
	return load(path) as Font if not path.is_empty() else null


static func _face(folder: String, style: String) -> String:
	for file in ResourceLoader.list_directory(folder):
		if file.get_basename().ends_with("-" + style) and file.get_extension().to_lower() in ["ttf", "otf"]:
			return folder.path_join(file)
	return ""

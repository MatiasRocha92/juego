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

## JUG-322: tamaño del HUD. La barra del menú va de 0 a 100 de a SIZE_STEP; en la pantalla eso es de MIN_SCALE a 1.
const SIZE_STEP: int = 20
const MIN_SCALE: float = 0.75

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
## Lo que marca la barra «Tamaño del HUD» (0–100).
var size_percent: int = 100
## JUG-327: ventana de rendimiento: si está abierta, si muestra solo los cuadros por segundo y dónde.
var show_performance: bool = false
## JUG-335: luz volumétrica (rayos de sol, aire encendido por el fuego).
var light_shafts: bool = true
var performance_compact: bool = false
var performance_position: Vector2 = PerfWindow.NO_POSITION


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
	size_percent = _valid_size(int(file.get_value(SECTION, "size_percent", size_percent)))
	show_performance = bool(file.get_value(SECTION, "show_performance", show_performance))
	light_shafts = bool(file.get_value(SECTION, "light_shafts", light_shafts))
	performance_compact = bool(file.get_value(SECTION, "performance_compact", performance_compact))
	var at: Variant = file.get_value(SECTION, "performance_position", performance_position)
	if at is Vector2 and (at as Vector2).is_finite():
		performance_position = at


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


func set_show_performance(on: bool) -> void:
	show_performance = on
	_store()


func set_light_shafts(on: bool) -> void:
	light_shafts = on
	_store()


func set_performance_compact(on: bool) -> void:
	performance_compact = on
	_store()


func set_performance_position(at: Vector2) -> void:
	performance_position = at
	_store()


func set_size_percent(value: int) -> void:
	value = _valid_size(value)
	if value == size_percent:
		return
	size_percent = value
	_store()


## Por cuánto se multiplican las medidas del HUD: MIN_SCALE con la barra en 0, 1 con la barra en 100.
func hud_scale() -> float:
	return lerpf(MIN_SCALE, 1.0, size_percent / 100.0)


static func _valid_size(value: int) -> int:
	return clampi(snappedi(value, SIZE_STEP), 0, 100)


func _store() -> void:
	if persistent:
		var file := ConfigFile.new()
		file.set_value(SECTION, "font", font_id)
		file.set_value(SECTION, "show_tools", show_tools)
		file.set_value(SECTION, "show_full_data", show_full_data)
		file.set_value(SECTION, "sight_glitches", sight_glitches)
		file.set_value(SECTION, "size_percent", size_percent)
		file.set_value(SECTION, "show_performance", show_performance)
		file.set_value(SECTION, "light_shafts", light_shafts)
		file.set_value(SECTION, "performance_compact", performance_compact)
		file.set_value(SECTION, "performance_position", performance_position)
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

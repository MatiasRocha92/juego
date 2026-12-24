class_name GoreSettings
extends RefCounted

## JUG-068 (D252): opción de contenido gráfico. Encendida (por defecto) se ven sangre, quemaduras,
## charcos, salpicaduras y miembros arrancados; apagada, nada de eso (la simulación es la misma:
## las heridas y amputaciones siguen en HealthComponent). Se guarda en `user://settings.cfg`.
## En el laboratorio, F8 la cambia.

const PATH: String = "user://settings.cfg"
const SECTION: String = "graphics"
const KEY: String = "graphic_content"

static var _loaded: bool = false
static var _enabled: bool = true


static func is_enabled() -> bool:
	if not _loaded:
		_loaded = true
		var config := ConfigFile.new()
		if config.load(PATH) == OK:
			_enabled = bool(config.get_value(SECTION, KEY, true))
	return _enabled


## Cambia la opción (y la guarda si `save`). Lo ya mostrado se queda; vale para lo nuevo.
static func set_enabled(value: bool, save: bool = true) -> void:
	_loaded = true
	_enabled = value
	if not save:
		return
	var config := ConfigFile.new()
	config.load(PATH)
	config.set_value(SECTION, KEY, value)
	config.save(PATH)

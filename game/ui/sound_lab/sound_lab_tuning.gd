class_name SoundLabTuning
extends RefCounted

## JUG-199: la página «Ajustar» del laboratorio de sonido, sin interfaz. Cambia en vivo las perillas de
## la ficha que suena (se oye al volver a disparar), la guarda con respaldo, la devuelve a como estaba,
## crea fichas nuevas y cambia sus grabaciones. Los archivos los escribe SoundLibraryWriter; el sonido lo
## sigue haciendo SoundService con sus fichas (las mismas que se cambian acá). JUG-201: versiones
## guardadas, «Deshacer» de archivos en el disco, Ogg/MP3 a WAV y la perilla de variación de volumen. Solo presentación y
## archivos del usuario: nunca toca la simulación.

## Algo cambió en las fichas o en las grabaciones (la interfaz rehace la lista y la página Revisar).
signal changed

## Perillas de la ficha: propiedad → [nombre, mínimo, máximo, paso, unidad, ayuda, exponencial].
const KNOBS: Dictionary = {
	"volume_db": ["Volumen", -30.0, 12.0, 0.5, "dB", "Qué tan fuerte suena a la distancia de referencia. +6 dB es el doble de fuerte; -6 dB, la mitad.", false],
	"audible_range_m": ["Alcance", 50.0, 20000.0, 10.0, "m", "Hasta dónde se oye. Más lejos, no suena.", true],
	"volume_variation_db": ["Variación de volumen", 0.0, 12.0, 0.1, "± dB", "Cada vez suena un poco más fuerte o más suave, al azar, hasta esta cantidad de dB. 0 = siempre igual.", false],
	"echo_amount": ["Eco", 0.0, 2.0, 0.05, "eco", "El eco del lugar que se le suma (el juego lo arma solo, más fuerte cuanto más lejos). 0 % = sin eco; 100 % = el normal. Si tu grabación ya trae eco, bajalo.", false],
	"tail_volume_db": ["Cola: volumen", -30.0, 12.0, 0.5, "dB", "Qué tan fuerte suena la cola grabada (carpeta tail/) respecto del sonido principal. Suena tal cual, empezando junto con el disparo. El eco del lugar (perilla «Eco») va aparte.", false],
	"far_blend_from_m": ["Lejana: desde", 10.0, 5000.0, 10.0, "m", "Desde esta distancia empieza a sonar la grabación lejana (carpeta far/), mezclada con la de cerca. Pasado el «Alcance» de la de cerca suena solo la lejana aunque no se haya llegado a «Lejana: hasta».", true],
	"far_blend_to_m": ["Lejana: hasta", 10.0, 5000.0, 10.0, "m", "Desde esta distancia suena solo la grabación lejana (la de cerca ya no).", true],
	"far_range_m": ["Lejana: alcance", 100.0, 20000.0, 10.0, "m", "Hasta dónde se oye la grabación lejana. Solo cuenta si la ficha tiene grabaciones en far/.", true],
	"pitch_random_semitones": ["Variación de tono", 0.0, 6.0, 0.1, "semitonos", "Cada vez suena un poco más agudo o más grave, al azar, para que no se repita igual.", false],
	"priority": ["Prioridad", 0.0, 100.0, 1.0, "", "Con todas las voces ocupadas, lo más importante le quita la voz a lo menos importante.", false],
	"cooldown_s": ["Enfriamiento", 0.0, 2.0, 0.01, "s", "El mismo sonido en el mismo lugar dentro de este tiempo no se repite (evita que se amontone).", false],
	"debris_range_m": ["Escombros: hasta", 0.0, 1000.0, 5.0, "m", "La tierra y los escombros que caen solo se oyen hasta esta distancia.", false],
	"whistle_range_m": ["Silbido: hasta", 0.0, 2000.0, 10.0, "m", "El silbido del proyectil que llega solo se oye si cae a menos de esta distancia.", false],
	"launch_volume_db": ["Disparo lejano: volumen", -30.0, 12.0, 0.5, "dB", "Qué tan fuerte suena el disparo de la pieza (a 100 m de ella).", false],
	"launch_range_m": ["Disparo lejano: hasta", 500.0, 40000.0, 100.0, "m", "Hasta dónde se oye el disparo de la pieza (normalmente en todo el mapa).", true],
	"mech_range_m": ["Mecánica: hasta", 0.0, 100.0, 1.0, "m", "El cerrojo y los eslabones del arma solo se oyen muy cerca.", false],
	"bullet_speed_mps": ["Velocidad de la bala", 100.0, 1800.0, 10.0, "m/s", "Más de 343 m/s es más rápida que el sonido: hace crack al pasar cerca.", false],
	"reference_distance_m": ["Distancia de referencia", 1.0, 200.0, 1.0, "m", "A esta distancia suena con el volumen de arriba.", false],
	"shooter_signature": ["Firma por tirador", 0.0, 2.0, 0.05, "firma", "Cada soldado suena un poco distinto con la misma arma, y siempre igual él mismo: un poco más agudo o grave (hasta medio semitono), un poco más fuerte o suave (hasta 1 dB), con uno de 4 colores (normal, más oscuro, más brillante o más hueco) y, si hay 3 grabaciones o más, prefiere las suyas. Así una escuadra no suena como un solo fusil. 0 % = todos iguales; 100 % = lo normal; 200 % = el doble de diferencia.", false],
	"burst_tail_window_s": ["Ráfaga: ventana", 0.0, 1.0, 0.01, "s", "Si el mismo soldado vuelve a disparar antes de este tiempo, la cola del disparo anterior se apaga rápido y solo la última suena entera (en una ráfaga las colas no se amontonan). 0 = nunca se corta.", false],
	"burst_tail_fade_ms": ["Ráfaga: fundido", 10.0, 200.0, 5.0, "ms", "Cuánto tarda en apagarse esa cola cortada. Muy corto puede sonar a corte; largo, se amontonan.", false],
	"max_instances": ["Máximo a la vez", 1.0, 64.0, 1.0, "", "Cuántas veces puede sonar esta ficha al mismo tiempo.", false],
}
const BASIC_KNOBS: PackedStringArray = ["volume_db", "volume_variation_db", "echo_amount", "tail_volume_db", "audible_range_m", "far_blend_from_m", "far_blend_to_m", "far_range_m", "pitch_random_semitones", "priority", "cooldown_s"]
## JUG-201: perillas que solo existen si la ficha tiene ese campo (lo agrega otro módulo).
const OPTIONAL_KNOBS: PackedStringArray = ["volume_variation_db"]
const ADVANCED_KNOBS: PackedStringArray = ["reference_distance_m", "max_instances"]
## Capas que se muestran para cada tipo de ficha, y qué es cada una en palabras.
const LAYER_HELP: Dictionary = {
	SoundEventDefinition.LAYER_MAIN: "El sonido en sí. Varias versiones: el juego elige una distinta cada vez.",
	SoundEventDefinition.LAYER_TAIL: "Cola grabada (opcional): la reverberación del disparo. El archivo empieza en el mismo instante que el disparo (puede traer silencio al principio). Suena tal cual: perilla «Cola: volumen». El eco que arma el juego va aparte: perilla «Eco» (en «sin eco» se oye solo tu cola).",
	SoundEventDefinition.LAYER_FAR: "La misma fuente grabada de lejos (opcional). Suena desde «Lejana: desde» y reemplaza a la de cerca pasado su «Alcance», hasta «Lejana: alcance».",
	SoundEventDefinition.LAYER_MECH: "Cerrojo y eslabones: solo se oye muy cerca del arma.",
	SoundEventDefinition.LAYER_DEBRIS: "Tierra y escombros que caen un momento después de la explosión, solo cerca.",
	SoundEventDefinition.LAYER_WHISTLE: "Silbido del proyectil que llega (el Grad, un soplido). Termina cuando llega la explosión.",
	SoundEventDefinition.LAYER_LAUNCH: "El disparo de la pieza, que está a kilómetros: se oye en todo el mapa, lejano.",
}

var lab: SoundLabController
var writer: SoundLibraryWriter
## Valores guardados de cada ficha tocada (ruta → valores), para saber si hay cambios sin guardar.
var _saved: Dictionary = {}


func setup(controller: SoundLabController) -> void:
	lab = controller
	writer = SoundLibraryWriter.new(controller.service.library_root)


# --- Qué ficha ----------------------------------------------------------------------------------------

## La ficha del usuario para `entry` (aunque todavía no tenga grabaciones), o null si no hay.
func definition_for(entry: SoundLabController.Entry) -> SoundEventDefinition:
	var library := lab.service.library
	if entry == null or library == null:
		return null
	var definition: SoundEventDefinition = null
	match entry.kind:
		SoundLabController.Kind.EXPLOSION:
			definition = library.by_explosive.get(entry.explosive.explosive_id)
		SoundLabController.Kind.WEAPON:
			definition = library.by_weapon.get(entry.weapon_id())
			if definition == null:
				definition = library.definition_for_source(entry.source_key())
		SoundLabController.Kind.SOURCE:
			# JUG-251: vehículos y otras fuentes, por su clave (`source_ids`).
			definition = library.definition_for_source(entry.source_key())
		_:
			if not entry.definition.resource_path.is_empty():
				definition = entry.definition
			else:
				var material := _test_material(entry)
				if not material.is_empty():
					definition = library.by_material.get(material)
	if definition != null:
		_remember_saved(definition)
	return definition


## Si se le puede crear una ficha propia (explosiones, armas e impactos por material).
func can_create(entry: SoundLabController.Entry) -> bool:
	if entry == null or definition_for(entry) != null:
		return false
	return entry.kind != SoundLabController.Kind.CUE or not _test_material(entry).is_empty()


## La ficha nueva que se crearía para `entry` (sin guardar): nombre, categoría, unión con el juego y
## los valores del sonido de prueba que suena hoy (así suena parecido al empezar).
func draft_for(entry: SoundLabController.Entry) -> SoundEventDefinition:
	var draft := SoundEventDefinition.new()
	var template := lab.definition_for(entry)
	if template != null:
		SoundLibraryWriter.copy_settings(template, draft)
	draft.layers = SoundEventDefinition.ALL_LAYERS
	draft.explosive_ids = PackedStringArray()
	draft.weapon_ids = PackedStringArray()
	draft.material_ids = PackedStringArray()
	draft.source_ids = PackedStringArray()
	draft.crack_event_id = ""
	draft.display_name = entry.name
	match entry.kind:
		SoundLabController.Kind.EXPLOSION:
			draft.event_id = entry.explosive.explosive_id
			draft.category = SoundEventDefinition.Category.EXPLOSIONS
			draft.explosive_ids = PackedStringArray([entry.explosive.explosive_id])
		SoundLabController.Kind.WEAPON:
			draft.event_id = entry.weapon_id()
			draft.category = SoundEventDefinition.Category.WEAPONS
			draft.weapon_ids = PackedStringArray([entry.weapon_id()])
		SoundLabController.Kind.SOURCE:
			# JUG-251: la ficha se une a la fuente por su clave; motor y orugas solo con la capa principal (bucle).
			draft.event_id = entry.source.definition_id()
			draft.category = entry.source.category
			draft.source_ids = PackedStringArray([entry.source.key])
			draft.display_name = entry.source.display_name()
			if entry.source.loop:
				draft.layers = SoundEventDefinition.LAYER_MAIN
		_:
			var material := _test_material(entry)
			draft.event_id = "impact_" + material
			draft.display_name = "Impacto en %s" % SoundLabController.MATERIAL_NAMES.get(material, material)
			draft.category = SoundEventDefinition.Category.IMPACTS
			draft.material_ids = PackedStringArray([material])
	return draft


## Carpeta donde quedaría la ficha nueva de `entry`.
func draft_folder(entry: SoundLabController.Entry) -> String:
	var draft := draft_for(entry)
	return writer.folder_for(draft.category, draft.event_id, _group_of(entry))


## JUG-251: subcarpeta de la ficha nueva (la de la fuente: `vehicles/`, `impacts/`…; vacío = por categoría).
static func _group_of(entry: SoundLabController.Entry) -> String:
	if entry != null and entry.kind == SoundLabController.Kind.SOURCE and entry.source != null:
		return entry.source.group
	return ""


## Crea la ficha de `entry` con su primera grabación principal y la deja sonando. Devuelve la ficha o
## null (el motivo queda en `writer.last_error`).
func create_definition(entry: SoundLabController.Entry, main_source: String, origin: Dictionary) -> SoundEventDefinition:
	var path := writer.create_definition(draft_for(entry), main_source, origin, _group_of(entry))
	if path.is_empty():
		return null
	reload_keep_edits()
	var definition := definition_for(entry)
	changed.emit()
	return definition


## Vuelve a leer las carpetas sin perder las perillas sin guardar.
func reload_keep_edits() -> void:
	var unsaved := {}
	for path: String in _saved:
		var current := _live(path)
		if current != null and is_dirty(current):
			unsaved[path] = SoundLibraryWriter.settings_of(current)
	lab.reload()
	_forget_layers()
	for path: String in unsaved:
		var fresh := _live(path)
		if fresh != null:
			for key: String in unsaved[path]:
				fresh.set(key, unsaved[path][key])


# --- Perillas -----------------------------------------------------------------------------------------

## Perillas que tienen sentido para esta ficha (las básicas, las de sus capas y las avanzadas aparte).
func knobs_for(definition: SoundEventDefinition) -> PackedStringArray:
	var out := PackedStringArray()
	for property in BASIC_KNOBS:
		if not OPTIONAL_KNOBS.has(property) or property in definition:
			out.append(property)
	match definition.category:
		SoundEventDefinition.Category.EXPLOSIONS:
			out.append("debris_range_m")
			if is_indirect(definition):
				out.append_array(["whistle_range_m", "launch_volume_db", "launch_range_m"])
		SoundEventDefinition.Category.WEAPONS:
			out.append_array(["mech_range_m", "bullet_speed_mps"])
			# JUG-209: firma por tirador y colas en ráfaga (solo si la ficha ya tiene esos campos).
			for property: String in ["shooter_signature", "burst_tail_window_s", "burst_tail_fade_ms"]:
				if property in definition:
					out.append(property)
	return out


## Si alguna explosión de la ficha es de mortero, artillería o cohetes (tiene disparo lejano y silbido).
func is_indirect(definition: SoundEventDefinition) -> bool:
	for entry in lab.entries():
		if entry.kind == SoundLabController.Kind.EXPLOSION and definition.explosive_ids.has(entry.explosive.explosive_id) \
				and SoundLabController.flies(entry):
			return true
	return false


## Cambia una perilla en vivo: el próximo disparo ya suena así.
func set_value(definition: SoundEventDefinition, property: String, value: float) -> void:
	_remember_saved(definition)
	if typeof(definition.get(property)) == TYPE_INT:
		definition.set(property, roundi(value))
	else:
		definition.set(property, value)
	_forget_layers()


func is_dirty(definition: SoundEventDefinition) -> bool:
	if definition == null or definition.resource_path.is_empty():
		return false
	var saved: Variant = _saved.get(definition.resource_path)
	return saved != null and saved != SoundLibraryWriter.settings_of(definition)


## Nombres de las fichas con cambios sin guardar (para avisar antes de salir).
func dirty_names() -> PackedStringArray:
	var out := PackedStringArray()
	for path: String in _saved:
		var definition := _live(path)
		if definition != null and is_dirty(definition):
			out.append(definition.display_name if not definition.display_name.is_empty() else path.get_file())
	return out


## Guarda la ficha (antes guarda la del disco como versión en `_versiones/`).
func save(definition: SoundEventDefinition) -> bool:
	if writer.save_definition(definition) != OK:
		return false
	_saved[definition.resource_path] = SoundLibraryWriter.settings_of(definition)
	changed.emit()
	return true


## Deshace las perillas sin guardar: vuelve a lo último guardado.
func revert(definition: SoundEventDefinition) -> void:
	var saved: Variant = _saved.get(definition.resource_path)
	if saved == null:
		return
	for key: String in saved:
		definition.set(key, saved[key])
	_forget_layers()


## JUG-201: versiones guardadas de la ficha, de la más nueva a la más vieja:
## [{path, date, summary}], donde `summary` dice en palabras qué cambia si se vuelve a esa.
func versions(definition: SoundEventDefinition) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if definition == null:
		return out
	var current := SoundLibraryWriter.settings_of(definition)
	for path in writer.version_files(definition):
		out.append({"path": path, "date": SoundLibraryWriter.version_date(path),
			"summary": difference_text(SoundLibraryWriter.version_settings(path), current)})
	return out


## Qué perillas cambian de `current` a `other`, en palabras: «Volumen +3,0 dB (ahora +6,0 dB), …».
static func difference_text(other: Dictionary, current: Dictionary) -> String:
	if other.is_empty():
		return "no se pudo leer"
	var parts := PackedStringArray()
	var others := 0
	for key: String in other:
		if current.has(key) and other[key] == current[key]:
			continue
		if key == "far_blend_m" and other[key] is Vector2:
			var blend: Vector2 = other[key]
			parts.append("Lejana: desde %s hasta %s" % [SoundTunePage.knob_text("far_blend_from_m", blend.x),
				SoundTunePage.knob_text("far_blend_to_m", blend.y)])
		elif KNOBS.has(key):
			var now_text := (" (ahora %s)" % SoundTunePage.knob_text(key, float(current[key]))) if current.has(key) else ""
			parts.append("%s %s%s" % [KNOBS[key][0], SoundTunePage.knob_text(key, float(other[key])), now_text])
		else:
			others += 1
	if parts.size() > 3:
		var rest := parts.size() - 3
		parts.resize(3)
		parts.append("y %d más" % rest)
	if others > 0:
		parts.append("otros datos de la ficha")
	return "nada (igual a la de ahora)" if parts.is_empty() else ", ".join(parts)


## Vuelve a una versión guardada (antes guarda la actual como versión, así se puede volver).
func restore_version(definition: SoundEventDefinition, version_path: String) -> bool:
	if writer.restore_version(definition, version_path) != OK:
		return false
	_saved[definition.resource_path] = SoundLibraryWriter.settings_of(definition)
	_forget_layers()
	changed.emit()
	return true


# --- Grabaciones --------------------------------------------------------------------------------------

## Capas que se muestran para la ficha.
func layers_for(definition: SoundEventDefinition) -> Array[int]:
	var out: Array[int] = [SoundEventDefinition.LAYER_MAIN]
	match definition.category:
		SoundEventDefinition.Category.EXPLOSIONS:
			if is_indirect(definition):
				out.append_array([SoundEventDefinition.LAYER_LAUNCH, SoundEventDefinition.LAYER_WHISTLE])
			out.append_array([SoundEventDefinition.LAYER_DEBRIS, SoundEventDefinition.LAYER_TAIL, SoundEventDefinition.LAYER_FAR])
		SoundEventDefinition.Category.WEAPONS:
			out.append_array([SoundEventDefinition.LAYER_MECH, SoundEventDefinition.LAYER_TAIL, SoundEventDefinition.LAYER_FAR])
		_:
			out.append_array([SoundEventDefinition.LAYER_TAIL, SoundEventDefinition.LAYER_FAR])
	return out


## Archivos de la capa, en orden.
func files(definition: SoundEventDefinition, layer: int) -> PackedStringArray:
	return SoundLibrary.audio_files(definition.folder, layer)


func load_file(path: String) -> AudioStream:
	return lab.service.library.load_audio(path) if lab.service.library != null else null


func add_file(definition: SoundEventDefinition, layer: int, source: String, origin: Dictionary) -> String:
	var path := writer.add_file(definition, layer, source, origin)
	_after_files(definition, layer, not path.is_empty())
	return path


func replace_file(definition: SoundEventDefinition, layer: int, old_path: String, source: String, origin: Dictionary) -> String:
	var path := writer.replace_file(definition, layer, old_path, source, origin)
	_after_files(definition, layer, not path.is_empty())
	return path


func remove_file(definition: SoundEventDefinition, layer: int, path: String) -> bool:
	var ok := writer.remove_file(definition, layer, path)
	_after_files(definition, layer, ok)
	return ok


func edit_file(definition: SoundEventDefinition, layer: int, path: String, operation: String) -> String:
	var result := writer.edit_file(definition, layer, path, operation)
	_after_files(definition, layer, not result.is_empty())
	return result


## JUG-201: pasa un Ogg o MP3 de la capa a WAV para poder ajustarlo (el original va a `_quitados/`).
func convert_file(definition: SoundEventDefinition, layer: int, path: String) -> String:
	var result := writer.convert_file(definition, layer, path)
	_after_files(definition, layer, not result.is_empty())
	return result


## JUG-204: «Guardar» del editor de audio: la versión editada reemplaza a `path` (que va a `_quitados/`).
func save_edit(definition: SoundEventDefinition, layer: int, path: String, wav: AudioStreamWAV) -> String:
	var result := writer.replace_with_edit(definition, layer, path, wav)
	_after_files(definition, layer, not result.is_empty())
	return result


## JUG-204: guarda sonidos del editor (uno o los trozos de una ráfaga) como variantes nuevas de la capa.
func add_variants(definition: SoundEventDefinition, layer: int, wavs: Array[AudioStreamWAV], origin: Dictionary,
		note: String) -> PackedStringArray:
	var paths := writer.add_variants(definition, layer, wavs, origin, note)
	_after_files(definition, layer, not paths.is_empty())
	return paths


## JUG-205: «Guardar en…» del editor en cualquier ficha y capa (variantes nuevas o reemplazar un archivo).
## JUG-213: `replace_paths` reemplaza varios a la vez, emparejados por orden con `wavs`.
func save_clips(definition: SoundEventDefinition, layer: int, wavs: Array[AudioStreamWAV], origin: Dictionary,
		note: String, replace_path: String = "", replace_paths: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var paths := writer.save_wavs_replacing(definition, layer, wavs, origin, note, replace_paths) if not replace_paths.is_empty() \
		else writer.save_wavs_to(definition, layer, wavs, origin, note, replace_path)
	_after_files(definition, layer, not paths.is_empty())
	return paths


## JUG-205: archivos soltados desde Windows o elegidos con «Agregar archivo…» (Ogg y MP3 pasan a WAV).
## JUG-213: `replace_paths` reemplaza varios archivos de la capa, emparejados por orden con `sources`.
func import_files(definition: SoundEventDefinition, layer: int, sources: PackedStringArray, origin: Dictionary,
		replace_path: String = "", replace_paths: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var paths := writer.import_files_replacing(definition, layer, sources, origin, replace_paths) if not replace_paths.is_empty() \
		else writer.import_files(definition, layer, sources, origin, replace_path)
	_after_files(definition, layer, not paths.is_empty())
	return paths


## JUG-205: todas las fichas de la biblioteca, en orden.
func all_definitions() -> Array[SoundEventDefinition]:
	var out: Array[SoundEventDefinition] = []
	if lab.service.library != null:
		out.assign(lab.service.library.definitions)
	return out


## La ficha cargada cuya carpeta es `folder` (o null).
func definition_in(folder: String) -> SoundEventDefinition:
	for definition in all_definitions():
		if definition.folder == folder:
			return definition
	return null


## Capas que se muestran para la ficha y no tienen ninguna grabación.
func missing_layers(definition: SoundEventDefinition) -> Array[int]:
	var out: Array[int] = []
	for layer in layers_for(definition):
		if files(definition, layer).is_empty():
			out.append(layer)
	return out


## La capa que corresponde a una carpeta (`shot` o `main` → principal…), o 0.
static func layer_of_folder(sub: String) -> int:
	for layer: int in SoundEventDefinition.LAYER_FOLDERS:
		if (SoundEventDefinition.LAYER_FOLDERS[layer] as Array).has(sub):
			return layer
	return 0


## La capa en palabras con mayúscula: «Principal», «Cola»…
static func layer_title(layer: int) -> String:
	var text: String = SoundEventDefinition.LAYER_TEXT.get(layer, "otra")
	return text.substr(0, 1).to_upper() + text.substr(1)


## JUG-205: lo que hay en las papeleras (`_quitados/`) de todas las fichas.
func trash_items() -> Array[Dictionary]:
	return writer.trash_items()


## JUG-205: «Devolver» un archivo de la papelera a su capa (sin pisar). Vuelve a cargar la capa.
func restore_from_trash(trash_path: String) -> String:
	var result := writer.restore_from_trash(trash_path)
	if result.is_empty():
		return ""
	var definition := definition_in(result.get_base_dir().get_base_dir())
	if definition != null:
		_after_files(definition, layer_of_folder(result.get_base_dir().get_file()), true)
	else:
		changed.emit()
	return result


## «Deshacer» de archivos de una carpeta de ficha (la papelera la usa con la ficha del último «Devolver»).
func undo_files_in(folder: String) -> String:
	var definition := definition_in(folder)
	if definition != null:
		return undo_files(definition)
	var text := writer.undo(folder)
	if not text.is_empty():
		changed.emit()
	return text


func can_undo_files(definition: SoundEventDefinition) -> bool:
	return writer.can_undo(definition.folder)


func undo_files(definition: SoundEventDefinition) -> String:
	var text := writer.undo(definition.folder)
	if not text.is_empty():
		for layer: int in SoundEventDefinition.LAYER_FOLDERS:
			_reload_layer(definition, layer)
		_forget_layers()
		changed.emit()
	return text


# --- Borrar (JUG-252) ---------------------------------------------------------------------------------

## Manda varios archivos a la Papelera (`_quitados/` de su ficha), cada uno con su paso de «Deshacer».
## Devuelve {removed: [[carpeta, ruta]] en el orden en que se quitaron, errors: PackedStringArray}.
## La única grabación principal de una ficha no se quita (la ficha dejaría de sonar).
func remove_files(paths: PackedStringArray) -> Dictionary:
	var removed: Array = []
	var errors := PackedStringArray()
	var touched: Array[SoundEventDefinition] = []
	for path in paths:
		var definition := definition_of_path(path)
		if definition == null:
			errors.append("%s no es de ninguna ficha." % path.get_file())
			continue
		var layer := layer_of_path(path)
		if writer.remove_file(definition, layer, path):
			removed.append([definition.folder, path])
			_reload_layer(definition, layer)
			if not touched.has(definition):
				touched.append(definition)
		else:
			errors.append("%s: %s" % [path.get_file(), writer.last_error])
	if not removed.is_empty():
		_forget_layers()
		changed.emit()
	return {"removed": removed, "errors": errors}


## Deshace lo quitado por `remove_files` (del último al primero). Solo deshace el paso de cada archivo si
## sigue siendo el último de su ficha (si después se cambió otra cosa ahí, ese archivo se deja en la
## Papelera para no deshacer otro cambio). Devuelve cuántos volvieron.
func undo_removed(removed: Array) -> int:
	var back := 0
	for i in range(removed.size() - 1, -1, -1):
		var folder := str(removed[i][0])
		var path := str(removed[i][1])
		if writer.undo_text(folder) != "quitar %s" % path.get_file():
			continue
		if not writer.undo(folder).is_empty():
			back += 1
	if back > 0:
		for folder: String in _folders_of(removed):
			var definition := definition_in(folder)
			if definition != null:
				for layer: int in SoundEventDefinition.LAYER_FOLDERS:
					_reload_layer(definition, layer)
		_forget_layers()
		changed.emit()
	return back


## Si a `entry` se le puede quitar su sonido (tiene una ficha propia con archivo).
func can_unassign(entry: SoundLabController.Entry) -> bool:
	var definition := definition_for(entry)
	return definition != null and not definition.resource_path.is_empty() and not _entry_key(entry).is_empty()


## «Quitar su sonido»: la fuente vuelve a «falta». Si la ficha la comparten otras fuentes, solo se le saca la
## unión con esta (las grabaciones siguen sonando en las otras); si es solo suya, la ficha y sus grabaciones
## van a la Papelera. Devuelve lo necesario para `undo_unassign` ({} si no se pudo; motivo en
## `writer.last_error`).
func unassign(entry: SoundLabController.Entry) -> Dictionary:
	writer.last_error = ""
	if not can_unassign(entry):
		writer.last_error = "Este sonido no tiene una ficha propia para quitar."
		return {}
	var definition := definition_for(entry)
	var key := _entry_key(entry)
	var title := SoundLabController.cue_name(definition)
	if SoundLibrary.source_keys(definition).size() > 1:
		for property: String in LINK_LISTS:
			var ids: PackedStringArray = definition.get(property)
			for id in ids:
				if _link_key(property, id) == key:
					ids.remove_at(ids.find(id))
					definition.set(property, ids)
					if not _save_links(definition):
						ids.append(id)
						definition.set(property, ids)
						return {}
					reload_keep_edits()
					changed.emit()
					return {"kind": "unlink", "path": definition.resource_path, "property": property, "id": id, "name": title}
		writer.last_error = "No encontré la unión de la ficha con este sonido."
		return {}
	var folder := definition.folder
	var path := definition.resource_path
	if not writer.remove_definition(definition):
		return {}
	_saved.erase(path)
	reload_keep_edits()
	changed.emit()
	return {"kind": "removed", "folder": folder, "path": path, "name": title}


## Deshace `unassign`. Devuelve qué deshizo («» si no se pudo).
func undo_unassign(info: Dictionary) -> String:
	writer.last_error = ""
	match str(info.get("kind", "")):
		"unlink":
			var definition := _live(str(info["path"]))
			if definition == null:
				writer.last_error = "La ficha ya no está."
				return ""
			var property := str(info["property"])
			var ids: PackedStringArray = definition.get(property)
			if not ids.has(str(info["id"])):
				ids.append(str(info["id"]))
				definition.set(property, ids)
				if not _save_links(definition):
					return ""
			reload_keep_edits()
			changed.emit()
			return "«%s» vuelve a sonar en este sonido" % str(info["name"])
		"removed":
			var folder := str(info["folder"])
			if FileAccess.file_exists(str(info["path"])):
				writer.last_error = "Ya hay otra ficha en su lugar: no se pisó."
				return ""
			if not writer.undo_text(folder).begins_with("quitar la ficha"):
				writer.last_error = "Después se cambió otra cosa en esa ficha: devolvé sus archivos desde la Papelera."
				return ""
			if writer.undo(folder).is_empty():
				return ""
			reload_keep_edits()
			changed.emit()
			return "la ficha «%s» volvió con sus grabaciones" % str(info["name"])
	return ""


## Listas de la ficha que la unen con sonidos del juego.
const LINK_LISTS: PackedStringArray = ["explosive_ids", "weapon_ids", "material_ids", "source_ids"]


static func _link_key(property: String, id: String) -> String:
	match property:
		"explosive_ids":
			return SoundSource.explosive_key(id)
		"weapon_ids":
			return SoundSource.weapon_key(id)
		"material_ids":
			return SoundSource.material_key(id)
	return id


## Clave de la fuente de `entry` («» en las fichas sueltas).
static func _entry_key(entry: SoundLabController.Entry) -> String:
	if entry == null:
		return ""
	match entry.kind:
		SoundLabController.Kind.EXPLOSION:
			return SoundSource.explosive_key(entry.explosive.explosive_id)
		SoundLabController.Kind.WEAPON:
			return SoundSource.weapon_key(entry.weapon_id())
		SoundLabController.Kind.SOURCE:
			return entry.source_key()
	var material := _test_material(entry)
	return SoundSource.material_key(material) if not material.is_empty() and entry.definition.resource_path.is_empty() else ""


## Guarda solo las uniones de la ficha: las perillas sin guardar no se escriben (quedan sin guardar).
func _save_links(definition: SoundEventDefinition) -> bool:
	var current := SoundLibraryWriter.settings_of(definition)
	var saved: Dictionary = _saved.get(definition.resource_path, current)
	for key: String in saved:
		if not LINK_LISTS.has(key):
			definition.set(key, saved[key])
	var ok := writer.save_definition(definition) == OK
	for key: String in current:
		if not LINK_LISTS.has(key):
			definition.set(key, current[key])
	if ok and _saved.has(definition.resource_path):
		for key: String in LINK_LISTS:
			(_saved[definition.resource_path] as Dictionary)[key] = (definition.get(key) as PackedStringArray).duplicate()
	return ok


static func _folders_of(removed: Array) -> PackedStringArray:
	var out := PackedStringArray()
	for item: Variant in removed:
		if not out.has(str(item[0])):
			out.append(str(item[0]))
	return out


## Origen anotado de un archivo: {fuente, autor, licencia}.
func origin_of(definition: SoundEventDefinition, path: String) -> Dictionary:
	return writer.read_origin(definition.folder, path)


# --- JUG-207: notas, versiones anteriores y varios a la vez ---------------------------------------------

## Estrella y nota del archivo: {star, text}.
func note_of(definition: SoundEventDefinition, path: String) -> Dictionary:
	return writer.note_of(definition.folder, path)


## Cambia la estrella y la nota (no cambia el sonido: no recarga la capa).
func set_note(definition: SoundEventDefinition, path: String, star: bool, text: String) -> bool:
	return writer.set_note(definition.folder, path, star, text)


## Versiones anteriores del archivo que siguen en `_quitados/` (la más nueva primero).
func file_history(definition: SoundEventDefinition, path: String) -> Array[Dictionary]:
	return writer.file_history(definition.folder, path)


## «Volver a esta versión» (la de ahora va a `_quitados/`; un solo «Deshacer»). Recarga la capa.
func revert_to_version(definition: SoundEventDefinition, layer: int, current_path: String, version_path: String) -> String:
	var result := writer.revert_to_version(definition, layer, current_path, version_path)
	_after_files(definition, layer, not result.is_empty())
	return result


## «Aplicar a los elegidos» en una ficha: [[ruta, AudioStreamWAV], …] en un solo «Deshacer». Recarga sus capas.
func replace_many(definition: SoundEventDefinition, items: Array, note: String) -> PackedStringArray:
	var paths := writer.replace_many(definition, items, note)
	var touched := {}
	for path in paths:
		if not path.is_empty():
			touched[layer_of_path(path)] = true
	for layer: int in touched:
		_reload_layer(definition, layer)
	if not touched.is_empty():
		_forget_layers()
		changed.emit()
	return paths


## La capa de un archivo por su carpeta (`.../shot/shot_02.wav` → principal), o 0.
static func layer_of_path(path: String) -> int:
	return layer_of_folder(path.get_base_dir().get_file())


## La ficha cargada a la que pertenece un archivo (o null).
func definition_of_path(path: String) -> SoundEventDefinition:
	for definition in all_definitions():
		if path.begins_with(definition.folder + "/"):
			return definition
	return null


# --- Internos -----------------------------------------------------------------------------------------

func _after_files(definition: SoundEventDefinition, layer: int, ok: bool) -> void:
	if not ok:
		return
	_reload_layer(definition, layer)
	_forget_layers()
	changed.emit()


## Vuelve a leer las grabaciones de una capa de la ficha viva (sin perder las perillas).
func _reload_layer(definition: SoundEventDefinition, layer: int) -> void:
	var streams: Array[AudioStream] = []
	if definition.has_layer(layer) and lab.service.library != null:
		streams = lab.service.library.load_layer(definition.folder, layer)
	definition.set_streams(layer, streams)


func _forget_layers() -> void:
	if lab.service.shells != null:
		lab.service.shells.forget_layers()


func _remember_saved(definition: SoundEventDefinition) -> void:
	if definition.resource_path.is_empty() or _saved.has(definition.resource_path):
		return
	_saved[definition.resource_path] = SoundLibraryWriter.settings_of(definition)


## La ficha cargada hoy con esa ruta (después de recargar es otro objeto).
func _live(path: String) -> SoundEventDefinition:
	if lab.service.library == null:
		return null
	for definition in lab.service.library.definitions:
		if definition.resource_path == path:
			return definition
	return null


static func _test_material(entry: SoundLabController.Entry) -> String:
	if entry.definition == null or not entry.definition.event_id.begins_with("test_impact_"):
		return ""
	for id in entry.definition.material_ids:
		return id
	return ""


## JUG-205: el tipo de ficha en palabras («Explosión», «Arma»…).
static func category_title(category: SoundEventDefinition.Category) -> String:
	match category:
		SoundEventDefinition.Category.WEAPONS:
			return "Arma"
		SoundEventDefinition.Category.EXPLOSIONS:
			return "Explosión"
		SoundEventDefinition.Category.IMPACTS:
			return "Impacto"
		SoundEventDefinition.Category.VOICES:
			return "Voz"
		SoundEventDefinition.Category.AMBIENCE:
			return "Ambiente"
		SoundEventDefinition.Category.UI:
			return "Interfaz"
	return "Otro"

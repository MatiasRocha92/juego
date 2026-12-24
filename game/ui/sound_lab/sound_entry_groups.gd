class_name SoundEntryGroups
extends RefCounted

## JUG-252: arma los grupos de la lista «Qué suena» de la página Probar, por dueño: cada vehículo con sus partes
## (motor, orugas, disparo, lanzahumos, explosión…), cada lanzador de cohetes con sus cohetes, y después las armas,
## los explosivos, los impactos en blindaje, otras fuentes y las fichas sueltas. Solo presentación: lee las entradas
## de SoundLabController y las definiciones del juego; no cambia nada.
##
## Dueño genérico (sirve para vehículos y addons nuevos): se recorren las propiedades de la definición del vehículo
## (y de los cohetes) y toda definición que cuelgue de ella pasa a su grupo. Las propiedades que empiezan con
## `sound_` no cuentan: son sonidos prestados (el M242 suena como el cañón de 30 mm, pero ese cañón no es del Bradley).
## Los cohetes se juntan por lanzador: la primera palabra del nombre («RPG-7 PG-7V» → «RPG-7»).

## Estado de una fila.
enum Status { HAS_SOUND, PROVISIONAL, MISSING, TEST }

const STATUS_TEXT: PackedStringArray = ["con sonido", "provisional", "falta", "de prueba"]
const STATUS_TIPS: PackedStringArray = [
	"Suena con tus grabaciones (su ficha propia).",
	"Suena con una grabación prestada de otra ficha (por ejemplo, el cañón del Bradley con la del cañón de 30 mm). Conviene darle la suya.",
	"Todavía no tiene grabación: suena con un sonido provisional generado por código.",
	"Sonido de prueba general del juego (no es de una fuente concreta).",
]
const TITLE_WEAPONS: String = "Armas"
const TITLE_EXPLOSIVES: String = "Explosivos"
const TITLE_ARMOR: String = "Impactos en blindaje"
const TITLE_OTHER: String = "Otras fuentes"
const TITLE_IMPACTS: String = "Impactos de bala"
const TITLE_CUES: String = "Fichas sueltas y sonidos de prueba"
## Hasta dónde se baja por las definiciones de adentro.
const MAX_DEPTH: int = 4


## Un grupo: título, ayuda, entradas en orden y el nombre corto de cada una.
class Group:
	extends RefCounted
	var id: String = ""
	var title: String = ""
	var tip: String = ""
	var entries: Array[SoundLabController.Entry] = []
	var labels := PackedStringArray()


## Los grupos en el orden en que se muestran (vehículos y lanzadores primero; fichas sueltas al final).
static func build(entries: Array[SoundLabController.Entry]) -> Array[Group]:
	var owners := owner_titles(entries)
	var by_id := {}
	var order: Array[String] = []
	for entry in entries:
		var info := _group_of(entry, owners)
		var id := str(info["id"])
		if not by_id.has(id):
			var group := Group.new()
			group.id = id
			group.title = str(info["title"])
			group.tip = str(info["tip"])
			by_id[id] = group
			order.append(id)
		var group: Group = by_id[id]
		group.entries.append(entry)
		group.labels.append(short_name(entry, group.title))
	# Orden: dueños (vehículos, lanzadores) por nombre, después los grupos fijos.
	var fixed := [TITLE_WEAPONS, TITLE_EXPLOSIVES, TITLE_ARMOR, TITLE_IMPACTS, TITLE_OTHER, TITLE_CUES]
	var owned: Array[Group] = []
	var rest: Array[Group] = []
	for id in order:
		var group: Group = by_id[id]
		if fixed.has(group.title):
			rest.append(group)
		else:
			owned.append(group)
	owned.sort_custom(func(a: Group, b: Group) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)
	# Dentro de un dueño: primero sus partes (motor, orugas…), después el arma, el humo y las explosiones.
	for group in owned:
		_sort_owned(group)
	rest.sort_custom(func(a: Group, b: Group) -> bool: return fixed.find(a.title) < fixed.find(b.title))
	var out: Array[Group] = []
	out.append_array(owned)
	out.append_array(rest)
	return out


## Definición del juego (por id de instancia) → título del dueño. Vehículos: su nombre; cohetes: el lanzador.
static func owner_titles(entries: Array[SoundLabController.Entry]) -> Dictionary:
	var out := {}
	for entry in entries:
		var source := entry.source
		if source == null or source.definition == null:
			continue
		if source.kind == SoundSource.KIND_VEHICLE:
			_claim(source.definition, source.owner_name, out, 0)
	for entry in entries:
		var source := entry.source
		if source == null or source.definition == null or source.kind != SoundSource.KIND_ROCKET:
			continue
		if out.has(source.definition.get_instance_id()):
			continue
		_claim(source.definition, launcher_title(source.owner_name), out, 0)
	return out


## «RPG-7 PG-7V» → «RPG-7». Un nombre de una sola palabra queda igual.
static func launcher_title(rocket_name: String) -> String:
	var cut := rocket_name.find(" ")
	return rocket_name.substr(0, cut) if cut > 0 else rocket_name


## Estado de `entry` en el laboratorio.
static func status_of(entry: SoundLabController.Entry, lab: SoundLabController, tuning: SoundLabTuning) -> Status:
	if entry.kind == SoundLabController.Kind.CUE:
		if not entry.definition.resource_path.is_empty():
			return Status.HAS_SOUND
		# Los impactos de bala por material son sonidos del juego: sin ficha, les falta.
		if is_game_source(entry) and (tuning == null or tuning.definition_for(entry) == null):
			return Status.MISSING
		return Status.HAS_SOUND if is_game_source(entry) else Status.TEST
	if not lab.uses_recordings(entry):
		return Status.MISSING
	if tuning != null and tuning.definition_for(entry) == null:
		return Status.PROVISIONAL
	return Status.HAS_SOUND


static func status_color(status: Status) -> Color:
	match status:
		Status.HAS_SOUND:
			return DevTheme.SUCCESS
		Status.PROVISIONAL:
			return DevTheme.ACCENT
		Status.MISSING:
			return DevTheme.DANGER
	return DevTheme.TEXT_DIM


## Si `entry` es un sonido del juego (una fuente o el impacto de bala de un material), no una ficha suelta.
static func is_game_source(entry: SoundLabController.Entry) -> bool:
	return entry.kind != SoundLabController.Kind.CUE or not SoundLabTuning._test_material(entry).is_empty()


## Nombre dentro del grupo: «M3A3 Bradley — motor» en el grupo «M3A3 Bradley» queda «Motor»; los cohetes dicen
## qué son («Salida del cohete PG-7V»); lo demás conserva su nombre completo.
static func short_name(entry: SoundLabController.Entry, group_title: String) -> String:
	var text := entry.name
	if entry.source != null and entry.source.kind == SoundSource.KIND_ROCKET:
		var rest := text.trim_prefix(group_title).strip_edges()
		return "Salida del cohete %s" % (rest if not rest.is_empty() else text)
	if entry.source != null and entry.source.kind == SoundSource.KIND_WEAPON and entry.vehicle_weapon != null \
			and group_title != TITLE_WEAPONS:
		return "Disparo: %s" % text
	if text.begins_with(group_title) and text.length() > group_title.length():
		var rest := text.substr(group_title.length()).strip_edges()
		for separator in ["—", "-", ":", "·"]:
			rest = rest.trim_prefix(separator).strip_edges()
		if not rest.is_empty():
			return rest.substr(0, 1).to_upper() + rest.substr(1)
	if text.begins_with("Impacto en blindaje: ") and group_title == TITLE_ARMOR:
		return text.trim_prefix("Impacto en blindaje: ")
	return text


## Texto para buscar: sin tildes y en minúsculas.
static func folded(text: String) -> String:
	var out := text.to_lower()
	for pair: Array in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]:
		out = out.replace(pair[0], pair[1])
	return out


## Si `entry` (en el grupo `group_title`, con nombre corto `label`) coincide con la búsqueda: todas las palabras
## tienen que aparecer en el nombre, el grupo o la clave.
static func matches(entry: SoundLabController.Entry, group_title: String, label: String, query: String) -> bool:
	var words := folded(query).split(" ", false)
	if words.is_empty():
		return true
	var haystack := folded("%s %s %s %s" % [entry.name, group_title, label, entry.source_key() if entry.source != null else entry.id])
	for word in words:
		if not haystack.contains(word):
			return false
	return true


# --- Internos -------------------------------------------------------------------------------------------

static func _group_of(entry: SoundLabController.Entry, owners: Dictionary) -> Dictionary:
	if entry.kind == SoundLabController.Kind.CUE and is_game_source(entry):
		return {"id": "impacts", "title": TITLE_IMPACTS, "tip": "El golpe de la bala donde para, por material (tierra, ladrillo, metal…)."}
	if entry.kind == SoundLabController.Kind.CUE or entry.source == null:
		return {"id": "cues", "title": TITLE_CUES, "tip": "Fichas de assets/sound que no son de una fuente del juego y los sonidos de prueba generados por código."}
	var source := entry.source
	if source.kind == SoundSource.KIND_VEHICLE:
		return {"id": "owner:" + source.owner_name, "title": source.owner_name, "tip": "Todo lo que suena de %s: motor, orugas, disparo, humo, daños." % source.owner_name}
	if source.definition != null and owners.has(source.definition.get_instance_id()):
		var title := str(owners[source.definition.get_instance_id()])
		return {"id": "owner:" + title, "title": title, "tip": "Todo lo que suena de %s." % title}
	match source.kind:
		SoundSource.KIND_WEAPON:
			return {"id": "weapons", "title": TITLE_WEAPONS, "tip": "Armas sueltas (infantería y otras): el disparo completo con estampido, mecánica, crack, impacto y eco."}
		SoundSource.KIND_EXPLOSIVE:
			return {"id": "explosives", "title": TITLE_EXPLOSIVES, "tip": "Granadas, minas, morteros, obuses y cohetes que no son de un vehículo."}
		SoundSource.KIND_ARMOR_HIT:
			return {"id": "armor", "title": TITLE_ARMOR, "tip": "El golpe de cada munición contra el blindaje de un vehículo."}
	return {"id": "other", "title": TITLE_OTHER, "tip": "Fuentes de otros tipos (por ejemplo, de un addon)."}


const OWNED_ORDER: Array[StringName] = [SoundSource.KIND_VEHICLE, SoundSource.KIND_WEAPON, SoundSource.KIND_ROCKET,
	SoundSource.KIND_SMOKE_LAUNCHER, SoundSource.KIND_EXPLOSIVE, SoundSource.KIND_ARMOR_HIT]


static func _sort_owned(group: Group) -> void:
	var order: Array[int] = []
	for i in group.entries.size():
		order.append(i)
	var rank := func(i: int) -> int:
		var source := group.entries[i].source
		var at := OWNED_ORDER.find(source.kind) if source != null else -1
		return (at if at >= 0 else OWNED_ORDER.size()) * 1000 + i
	order.sort_custom(func(a: int, b: int) -> bool: return int(rank.call(a)) < int(rank.call(b)))
	var entries: Array[SoundLabController.Entry] = []
	var labels := PackedStringArray()
	for i in order:
		entries.append(group.entries[i])
		labels.append(group.labels[i])
	group.entries = entries
	group.labels = labels


## Marca `resource` y todo lo que cuelga de él como de `title`.
static func _claim(resource: Resource, title: String, out: Dictionary, depth: int) -> void:
	if resource == null or depth > MAX_DEPTH:
		return
	var id := resource.get_instance_id()
	if out.has(id) and depth > 0:
		return
	out[id] = title
	for property in resource.get_property_list():
		var usage := int(property["usage"])
		if usage & PROPERTY_USAGE_STORAGE == 0 or str(property["name"]).begins_with("sound_") or str(property["name"]) == "script":
			continue
		var value: Variant = resource.get(str(property["name"]))
		if value is Resource:
			_claim(value as Resource, title, out, depth + 1)
		elif value is Array:
			for item: Variant in value:
				if item is Resource:
					_claim(item as Resource, title, out, depth + 1)

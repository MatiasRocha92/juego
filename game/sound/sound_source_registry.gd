class_name SoundSourceRegistry
extends RefCounted

## JUG-251: descubre solas todas las fuentes de sonido del juego recorriendo las carpetas de definiciones
## (`content/definitions/` y las que agregue un addon en `extra_roots`). Antes el laboratorio solo miraba
## `content/definitions/weapons` y nombraba todo con listas escritas a mano: un vehículo o un explosivo nuevo
## no aparecía. Ahora cualquier `.tres` de una clase conocida (o que declare sus fuentes) aparece en el
## laboratorio y en el validador, sin tocar el código del sonido.
##
## Cómo se describe cada definición:
## - si tiene `func sound_sources() -> Array` (addons, clases nuevas), cada diccionario es una fuente:
##   `key` (obligatorio), `name`, `part_name`, `category` (SoundEventDefinition.Category), `group`, `provisional`,
##   `loop`, `trigger`, `wired`;
## - si no, las clases que ya trae el juego se describen solas (explosivo, arma, arma de vehículo, vehículo con
##   sus partes, lanzagranadas de humo, cohete, munición contra blindaje);
## - se siguen las definiciones de adentro (el cañón y el lanzahumos de un vehículo, la cabeza de un cohete), así
##   un vehículo guardado con todo adentro también trae sus partes.
## Solo lee: no cambia ninguna definición.

const DEFAULT_ROOTS: PackedStringArray = ["res://content/definitions"]
## Carpetas extra (addons, mapas con contenido propio). Se suman a las de siempre.
static var extra_roots: PackedStringArray = PackedStringArray()

## Nombres más claros para lo que ya trae el juego cuando la definición no tiene nombre visible (solo nombres:
## lo que aparece lo deciden las carpetas, no esta tabla).
const KNOWN_NAMES: Dictionary = {
	"explosive:rgd5": "Granada RGD-5",
	"explosive:m67": "Granada M67",
	"explosive:frag_grenade": "Granada de fragmentación",
	"explosive:mine_pmn2": "Mina PMN-2",
	"explosive:mortar_82": "Mortero de 82 mm",
	"explosive:mortar_120": "Mortero de 120 mm",
	"explosive:artillery_152": "Obús de 152 mm",
	"explosive:artillery_155": "Obús de 155 mm",
	"explosive:artillery_155_airburst": "Obús de 155 mm en el aire",
	"explosive:mortar_120_airburst": "Mortero de 120 mm en el aire",
	"explosive:grad_122": "Cohete Grad de 122 mm",
	"weapon:rifle_provisional": "Fusil de asalto",
	"weapon:mg_12_7_provisional": "Ametralladora de 12,7 mm",
	"weapon:autocannon_30_provisional": "Cañón automático de 30 mm",
}
const MATERIAL_NAMES: Dictionary = {
	"dirt": "tierra", "brick": "ladrillo", "concrete": "hormigón", "metal": "metal", "wood": "madera", "body": "cuerpo",
}
## Partes de un vehículo con su nombre, categoría, sonido provisional, si va en bucle y cuándo suena.
const VEHICLE_PARTS: Array[Dictionary] = [
	{"part": "engine", "name": "motor", "category": SoundEventDefinition.Category.AMBIENCE, "provisional": &"engine", "loop": true,
		"trigger": "en bucle mientras el vehículo existe: más fuerte y agudo al acelerar"},
	{"part": "tracks", "name": "orugas", "category": SoundEventDefinition.Category.AMBIENCE, "provisional": &"tracks", "loop": true,
		"trigger": "en bucle mientras anda: más fuerte cuanto más rápido"},
	{"part": "track_break", "name": "oruga cortada", "category": SoundEventDefinition.Category.IMPACTS, "provisional": &"impact_metal",
		"trigger": "cuando se corta una oruga"},
	{"part": "cookoff", "name": "deflagración de la munición", "category": SoundEventDefinition.Category.EXPLOSIONS, "provisional": &"roar",
		"trigger": "cuando la munición de adentro empieza a quemarse (antes de la explosión, si explota)"},
]
## JUG-291: en un vehículo de ruedas, estas partes se llaman y suenan distinto.
const WHEELED_PARTS: Dictionary = {
	"tracks": {"name": "neumáticos", "provisional": &"tires"},
	"track_break": {"name": "neumático reventado", "provisional": &"tire_burst", "trigger": "cuando revienta un neumático o se sale la goma"},
}
## JUG-293: partes que solo tienen los vehículos de ruedas.
const WHEELED_ONLY: Array[Dictionary] = [
	{"part": "puncture", "name": "neumático pinchado", "category": SoundEventDefinition.Category.IMPACTS, "provisional": &"tire_hiss",
		"trigger": "cuando una bala agujerea un neumático (el aire que se escapa)"},
	{"part": "flat_tire", "name": "goma desinflada o rota", "category": SoundEventDefinition.Category.AMBIENCE, "provisional": &"tire_flap", "loop": true,
		"trigger": "en bucle mientras anda sobre una goma desinflada o reventada"},
	{"part": "rim", "name": "llanta sin goma", "category": SoundEventDefinition.Category.AMBIENCE, "provisional": &"rim", "loop": true,
		"trigger": "en bucle mientras anda apoyado en una llanta"},
]
## Por nombre de rango: el nombre que viene de la definición gana a uno armado desde otra.
const NAME_OWN: int = 3
const NAME_PARENT: int = 2
const NAME_KNOWN: int = 1
const NAME_ID: int = 0

## Fuentes por clave, y en orden de aparición.
var by_key: Dictionary = {}
var sources: Array[SoundSource] = []
## Avisos de la lectura (archivos que no cargan, claves repetidas).
var warnings := PackedStringArray()
var files_scanned: int = 0
var _name_rank: Dictionary = {}
var _seen: Dictionary = {}


## Recorre `roots` (por defecto las de siempre más `extra_roots`) y arma la lista. Siempre trae los impactos por
## material (no son definiciones, son reglas del juego).
func scan(roots: PackedStringArray = PackedStringArray()) -> SoundSourceRegistry:
	by_key.clear()
	sources.clear()
	warnings.clear()
	_name_rank.clear()
	_seen.clear()
	files_scanned = 0
	var all := roots.duplicate() if not roots.is_empty() else DEFAULT_ROOTS.duplicate()
	if roots.is_empty():
		all.append_array(extra_roots)
	var paths := PackedStringArray()
	for root in all:
		if DirAccess.dir_exists_absolute(root):
			_find(root.trim_suffix("/"), paths)
	paths.sort()
	for path in paths:
		var resource := ResourceLoader.load(path)
		files_scanned += 1
		if resource == null:
			warnings.append("No se pudo leer %s." % path)
			continue
		describe(resource, path)
	for material: String in ImpactSurface.MATERIALS:
		var source := _make(SoundSource.material_key(material), SoundSource.KIND_MATERIAL, material,
			"Impacto en %s" % MATERIAL_NAMES.get(material, material), SoundEventDefinition.Category.IMPACTS, "impacts",
			StringName("impact_" + material), "cuando una bala pega en %s" % MATERIAL_NAMES.get(material, material))
		_add(source, NAME_KNOWN)
	return self


func get_source(key: String) -> SoundSource:
	return by_key.get(key, null)


## Fuentes de un tipo (`SoundSource.KIND_*`).
func of_kind(kind: StringName) -> Array[SoundSource]:
	var out: Array[SoundSource] = []
	for source in sources:
		if source.kind == kind:
			out.append(source)
	return out


## Fuentes sin ninguna grabación principal asignada en `library`.
func missing(library: SoundLibrary) -> Array[SoundSource]:
	var out: Array[SoundSource] = []
	for source in sources:
		if library == null or not library.has_recordings_for(source.key):
			out.append(source)
	return out


## Agrega las fuentes de `resource` (y de las definiciones que lleva adentro). `path`: de dónde salió.
func describe(resource: Resource, path: String = "", parent_name: String = "") -> void:
	if resource == null:
		return
	# Ya visto: solo se vuelve a mirar si llega con el nombre de quien la contiene (mejora el nombre; las claves
	# repetidas no se duplican).
	if _seen.has(resource.get_instance_id()) and parent_name.is_empty():
		return
	_seen[resource.get_instance_id()] = true
	if resource.has_method("sound_sources"):
		for item: Variant in resource.call("sound_sources"):
			if item is Dictionary:
				_add_declared(item as Dictionary, resource, path)
		return
	if resource is ExplosiveDefinition:
		_explosive(resource as ExplosiveDefinition, path, parent_name)
	elif resource is VehicleWeaponDefinition:
		_vehicle_weapon(resource as VehicleWeaponDefinition, path)
	elif resource is WeaponDefinition:
		_weapon(resource as WeaponDefinition, path)
	elif resource is VehicleDefinition:
		_vehicle(resource as VehicleDefinition, path)
	elif resource is VehicleSmokeLauncherDefinition:
		_smoke_launcher(resource as VehicleSmokeLauncherDefinition, path, parent_name)
	elif resource is RocketDefinition:
		_rocket(resource as RocketDefinition, path)
	elif resource is ArmorPenetration:
		_armor(resource as ArmorPenetration, path)


# --- Clases que trae el juego -------------------------------------------------------------------------

func _explosive(definition: ExplosiveDefinition, path: String, parent_name: String) -> void:
	if definition.explosive_id.is_empty():
		return
	var key := SoundSource.explosive_key(definition.explosive_id)
	var trigger := "al explotar"
	if definition.launch_kind != ExplosiveDefinition.LaunchKind.NONE:
		trigger = "disparo lejano de la pieza, silbido al caer, explosión y escombros"
	var source := _make(key, SoundSource.KIND_EXPLOSIVE, definition.explosive_id, "", SoundEventDefinition.Category.EXPLOSIONS,
		"explosions", &"boom", trigger)
	source.definition = definition
	source.found_in = path
	_add_named(source, "", parent_name, definition.explosive_id)


func _weapon(definition: WeaponDefinition, path: String) -> void:
	if definition.weapon_id.is_empty():
		return
	var source := _make(SoundSource.weapon_key(definition.weapon_id), SoundSource.KIND_WEAPON, definition.weapon_id, "",
		SoundEventDefinition.Category.WEAPONS, "weapons", &"shot", "cada disparo: estampido, mecánica, crack de la bala, impacto y eco")
	source.definition = definition
	source.found_in = path
	_add_named(source, "", "", definition.weapon_id)


func _vehicle_weapon(definition: VehicleWeaponDefinition, path: String) -> void:
	if definition.weapon_id.is_empty():
		return
	var source := _make(SoundSource.weapon_key(definition.weapon_id), SoundSource.KIND_WEAPON, definition.weapon_id, "",
		SoundEventDefinition.Category.WEAPONS, "weapons", &"shot",
		"cada disparo del arma del vehículo (sin ficha propia suena como «%s»)" % (definition.sound_weapon.weapon_id
			if definition.sound_weapon != null else "el disparo de prueba"))
	source.definition = definition
	source.found_in = path
	_add_named(source, definition.display_name, "", definition.weapon_id)
	var name := get_source(source.key).owner_name
	if definition.impact_explosive != null:
		describe(definition.impact_explosive, path, "Impacto de %s" % name)
	if definition.sound_weapon != null:
		describe(definition.sound_weapon, path)


func _vehicle(definition: VehicleDefinition, path: String) -> void:
	if definition.vehicle_id.is_empty():
		return
	var name := definition.display_name if not definition.display_name.is_empty() else _humanize(definition.vehicle_id)
	var parts := VEHICLE_PARTS.duplicate()
	if definition.min_turn_radius > 0.0:
		parts.append_array(WHEELED_ONLY)
	for part: Dictionary in parts:
		var spec: Dictionary = part.merged(WHEELED_PARTS.get(part["part"], {}), true) if definition.min_turn_radius > 0.0 else part
		var source := _make(SoundSource.vehicle_key(definition.vehicle_id, str(spec["part"])), SoundSource.KIND_VEHICLE,
			definition.vehicle_id, name, spec["category"], "vehicles", spec["provisional"], str(spec["trigger"]))
		source.part = str(spec["part"])
		source.part_name = str(spec["name"])
		source.loop = bool(spec.get("loop", false))
		source.definition = definition
		source.found_in = path
		_add(source, NAME_OWN if not definition.display_name.is_empty() else NAME_ID)
	if definition.main_gun != null:
		describe(definition.main_gun, path)
		if definition.main_gun.second_feed != null:
			describe(definition.main_gun.second_feed, path)
	if definition.coax_gun != null:
		describe(definition.coax_gun, path)
	if definition.grenade_launcher != null:
		describe(definition.grenade_launcher, path)
	if definition.smoke_launcher != null:
		describe(definition.smoke_launcher, path, name)
	if definition.missile != null:
		describe(definition.missile, path)
	if definition.cookoff_explosive != null:
		describe(definition.cookoff_explosive, path, "Explosión de %s (munición)" % name)


func _smoke_launcher(definition: VehicleSmokeLauncherDefinition, path: String, parent_name: String) -> void:
	var id := definition.launcher_id if not definition.launcher_id.is_empty() else path.get_file().get_basename()
	var source := _make("%s:%s" % [SoundSource.KIND_SMOKE_LAUNCHER, id], SoundSource.KIND_SMOKE_LAUNCHER, id, "",
		SoundEventDefinition.Category.WEAPONS, "vehicles", &"smoke_pop", "cuando el vehículo lanza la salva de granadas de humo")
	source.definition = definition
	source.found_in = path
	var own := ("Lanzahumos: %s" % definition.display_name) if not definition.display_name.is_empty() else ""
	_add_named(source, own, "Lanzahumos de %s" % parent_name if not parent_name.is_empty() else "", id)


func _rocket(definition: RocketDefinition, path: String) -> void:
	if definition.rocket_id.is_empty():
		return
	var source := _make("%s:%s" % [SoundSource.KIND_ROCKET, definition.rocket_id], SoundSource.KIND_ROCKET, definition.rocket_id, "",
		SoundEventDefinition.Category.WEAPONS, "weapons", &"launch_rocket", "cuando sale el cohete (disparo y contrachorro)")
	source.definition = definition
	source.found_in = path
	_add_named(source, definition.display_name, "", definition.rocket_id)
	var name := get_source(source.key).owner_name
	if definition.warhead != null:
		describe(definition.warhead, path, "Cabeza de %s" % name)
	if definition.armor != null:
		describe(definition.armor, path)


func _armor(definition: ArmorPenetration, path: String) -> void:
	if definition.ammo_id.is_empty():
		return
	var source := _make("%s:%s" % [SoundSource.KIND_ARMOR_HIT, definition.ammo_id], SoundSource.KIND_ARMOR_HIT, definition.ammo_id, "",
		SoundEventDefinition.Category.IMPACTS, "impacts", &"impact_metal", "cuando pega contra el blindaje de un vehículo")
	source.definition = definition
	source.found_in = path
	var own := ("Impacto en blindaje: %s" % definition.display_name) if not definition.display_name.is_empty() else ""
	_add_named(source, own, "", "impacto en blindaje " + definition.ammo_id)


func _add_declared(item: Dictionary, resource: Resource, path: String) -> void:
	var key := str(item.get("key", ""))
	if key.is_empty():
		warnings.append("%s: una fuente de sonido declarada no tiene «key»." % path)
		return
	var parts := key.split(":", false)
	var source := _make(key, StringName(parts[0]) if parts.size() > 0 else &"", parts[1] if parts.size() > 1 else key,
		str(item.get("name", _humanize(key))), int(item.get("category", SoundEventDefinition.Category.EXPLOSIONS)),
		str(item.get("group", "otros")), StringName(str(item.get("provisional", "boom"))), str(item.get("trigger", "")))
	source.part = parts[2] if parts.size() > 2 else ""
	source.part_name = str(item.get("part_name", ""))
	source.loop = bool(item.get("loop", false))
	source.wired = bool(item.get("wired", false))
	source.definition = resource
	source.found_in = path
	_add(source, NAME_OWN)


# --- Ayudas -------------------------------------------------------------------------------------------

func _make(key: String, kind: StringName, owner_id: String, owner_name: String, category: int, group: String,
		provisional: StringName, trigger: String) -> SoundSource:
	var source := SoundSource.new()
	source.key = key
	source.kind = kind
	source.owner_id = owner_id
	source.owner_name = owner_name
	source.category = category as SoundEventDefinition.Category
	source.group = group
	source.provisional = provisional
	source.trigger = trigger
	return source


## Pone el mejor nombre disponible: el propio de la definición, el que viene de quien la contiene, el conocido o
## el id hecho legible.
func _add_named(source: SoundSource, own: String, from_parent: String, id: String) -> void:
	if not own.is_empty():
		source.owner_name = own
		_add(source, NAME_OWN)
	elif not from_parent.is_empty():
		source.owner_name = from_parent
		_add(source, NAME_PARENT)
	elif KNOWN_NAMES.has(source.key):
		source.owner_name = KNOWN_NAMES[source.key]
		_add(source, NAME_KNOWN)
	else:
		source.owner_name = _humanize(id)
		_add(source, NAME_ID)


func _add(source: SoundSource, name_rank: int) -> void:
	var old: SoundSource = by_key.get(source.key, null)
	if old == null:
		by_key[source.key] = source
		sources.append(source)
		_name_rank[source.key] = name_rank
		return
	# Ya estaba (la misma definición vista desde otra, o dos archivos con el mismo id): queda la primera, con el
	# mejor nombre.
	if name_rank > int(_name_rank.get(source.key, NAME_ID)):
		old.owner_name = source.owner_name
		_name_rank[source.key] = name_rank
	if old.definition != null and source.definition != null and old.definition != source.definition \
			and not old.found_in.is_empty() and old.found_in != source.found_in and not source.found_in.is_empty():
		var text := "La fuente %s está en dos archivos (%s y %s): se usa la primera." % [source.key, old.found_in, source.found_in]
		if not warnings.has(text):
			warnings.append(text)


static func _humanize(id: String) -> String:
	var text := id.replace("_", " ").strip_edges()
	return text.substr(0, 1).to_upper() + text.substr(1) if not text.is_empty() else id


static func _find(dir: String, out: PackedStringArray) -> void:
	for file in DirAccess.get_files_at(dir):
		var name := file.trim_suffix(".remap")
		if name.get_extension() == "tres" or name.get_extension() == "res":
			if not out.has(dir.path_join(name)):
				out.append(dir.path_join(name))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("_") and not sub.begins_with("."):
			_find(dir.path_join(sub), out)

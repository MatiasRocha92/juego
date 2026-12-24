class_name MapTemplates
extends RefCounted

## JUG-155 (C-4, D352): plantillas propias del creador de mapas. Una plantilla es un grupo de objetos
## guardado con un nombre, para ponerlo en cualquier mapa. Archivo JSON en
## `user://map_templates/<template_id>.template.json`:
##
## ```text
## schema_version: 1
## template_id, name
## objects: [{definition_id, dx, dz, yaw_degrees, y_offset?, params}]
##   dx, dz: desde el centro de la plantilla (m); y_offset: altura de la base de un edificio sobre el
##   terreno en su lugar (si se ajustó a mano; si no, se asienta solo).
## ```
##
## No guarda capas ni IDs: al ponerla, cada objeto recibe un ID nuevo y la capa de destino de su tipo.

const SCHEMA_VERSION: int = 1
const DIR: String = "user://map_templates"
const SUFFIX: String = ".template.json"


static func path_for(template_id: String) -> String:
	return DIR.path_join(template_id + SUFFIX)


## Plantillas guardadas, por nombre: [{template_id, name, count}].
static func list() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return found
	for file in dir.get_files():
		if not file.ends_with(SUFFIX):
			continue
		var data := load_template(file.trim_suffix(SUFFIX))
		if not data.is_empty():
			found.append({"template_id": data["template_id"], "name": data["name"], "count": (data["objects"] as Array).size()})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["name"]).naturalnocasecmp_to(str(b["name"])) < 0)
	return found


## Lee una plantilla ({} si no existe o no se entiende).
static func load_template(template_id: String) -> Dictionary:
	var path := path_for(template_id)
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or not (data as Dictionary).has("objects") or int((data as Dictionary).get("schema_version", 0)) > SCHEMA_VERSION:
		return {}
	var result := data as Dictionary
	result["template_id"] = template_id
	result["name"] = str(result.get("name", template_id))
	return result


## Guarda `objects` con el nombre `name`; devuelve el ID nuevo ("" si falló).
static func save_template(name: String, objects: Array) -> String:
	var clean := name.strip_edges()
	if clean.is_empty() or objects.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(DIR)
	var base := clean.to_lower().validate_filename().replace(" ", "_").left(40)
	if base.is_empty():
		base = "plantilla"
	var template_id := base
	var n := 2
	while FileAccess.file_exists(path_for(template_id)):
		template_id = "%s_%d" % [base, n]
		n += 1
	return template_id if _write(template_id, clean, objects) else ""


static func rename(template_id: String, name: String) -> bool:
	var data := load_template(template_id)
	if data.is_empty() or name.strip_edges().is_empty():
		return false
	return _write(template_id, name.strip_edges(), data["objects"])


static func remove(template_id: String) -> bool:
	return FileAccess.file_exists(path_for(template_id)) and DirAccess.remove_absolute(path_for(template_id)) == OK


static func _write(template_id: String, name: String, objects: Array) -> bool:
	var file := FileAccess.open(path_for(template_id), FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"schema_version": SCHEMA_VERSION, "template_id": template_id, "name": name,
		"objects": objects}, "\t"))
	return true

class_name TextureLibrary
extends RefCounted

## WB-3/WB-4 (JUG-096, D285): texturas descargadas por el usuario (assets/terrain/LEEME.md).
## Recorre `ROOT/<categoría>/<textura>/` (con o sin subcarpeta `textures/`) y reconoce los mapas
## por su nombre: color (`_diff_`, `_color`, `_albedo`), normal OpenGL (`_nor_gl_`, `normalgl`) y
## rugosidad (`_rough_`, `_roughness`). Los EXR no se usan (Godot no lee su compresión: ver
## tools/convert_exr_textures.py, que deja un PNG al lado).
## El ID de una textura es el nombre de su carpeta, sin `_1k`, `_2k`, `.blend`… (por ejemplo
## `wall_bricks_plaster`); la categoría, la carpeta de arriba (`wall`, `grass`, `mud`…).
## Materiales con proyección triplanar en el espacio del mundo: sirven para cajas sin UV y la
## escala queda igual en paredes de cualquier tamaño. Un material por (textura, escala), en caché.
## JUG-144 (D338): primero los suelos procedurales (ProceduralGround.ROOT, mismas carpetas y nombres),
## con su nombre en español y su tamaño de repetición; las descargadas quedan como opción.

const ROOT: String = "res://assets/terrain"
## Metros que cubre una repetición de la textura.
const DEFAULT_TILE_M: float = 2.5

class Entry:
	extends RefCounted
	var texture_id: String
	var category: String
	var albedo_path: String = ""
	var normal_path: String = ""
	var roughness_path: String = ""
	var procedural: bool = false
	## Nombre para mostrar (los procedurales lo traen; los descargados salen del ID).
	var label: String = ""
	## Metros por repetición en el suelo (0: el de MapTerrain).
	var tile_m: float = 0.0
	## JUG-144: dibujo regular (sin la lectura girada del shader).
	var regular: bool = false

	func display_name() -> String:
		return label if not label.is_empty() else texture_id.replace("_", " ").capitalize()

static var _entries: Dictionary = {}
static var _order: Array[String] = []
static var _scanned: bool = false
static var _materials: Dictionary = {}


## Vuelve a recorrer las carpetas (tras descargar texturas nuevas).
static func rescan() -> void:
	_entries.clear()
	_order.clear()
	_materials.clear()
	_scanned = true
	for root in [ProceduralGround.ROOT, ROOT]:
		for category in _dirs(root):
			for folder in _dirs(root.path_join(category)):
				var entry := Entry.new()
				entry.texture_id = _clean_id(folder)
				entry.category = category
				var base: String = root.path_join(category).path_join(folder)
				for path in _files(base) + _files(base.path_join("textures")):
					_classify(entry, path)
				if entry.albedo_path.is_empty() or _entries.has(entry.texture_id):
					continue
				var definition := ProceduralGround.get_definition(entry.texture_id)
				if root == ProceduralGround.ROOT and definition != null:
					entry.procedural = true
					entry.label = definition.label
					entry.tile_m = definition.tile_m
					entry.regular = definition.regular
				_entries[entry.texture_id] = entry
				_order.append(entry.texture_id)


static func ids(category: String = "") -> Array[String]:
	if not _scanned:
		rescan()
	var result: Array[String] = []
	for id in _order:
		if category.is_empty() or (_entries[id] as Entry).category == category:
			result.append(id)
	return result


## JUG-144: la primera descargada de `category` (si no hay, la primera procedural). La tierra de los
## cráteres y de las trincheras sigue con el barro descargado aprobado en JUG-142.
static func first_downloaded(category: String) -> String:
	var found := ids(category)
	for id in found:
		if not (_entries[id] as Entry).procedural:
			return id
	return found[0] if not found.is_empty() else ""


static func get_entry(texture_id: String) -> Entry:
	if not _scanned:
		rescan()
	return _entries.get(texture_id)


## Material triplanar de la textura (null si no existe). `tint` multiplica el color.
static func material(texture_id: String, tile_m: float = DEFAULT_TILE_M) -> StandardMaterial3D:
	var entry := get_entry(texture_id)
	if entry == null:
		return null
	var key := "%s@%.2f" % [texture_id, tile_m]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(entry.albedo_path)
	if not entry.normal_path.is_empty():
		mat.normal_enabled = true
		mat.normal_texture = load(entry.normal_path)
	if not entry.roughness_path.is_empty():
		mat.roughness_texture = load(entry.roughness_path)
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness = 1.0
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE / tile_m
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = mat
	return mat


static func _classify(entry: Entry, path: String) -> void:
	var name := path.get_file().to_lower()
	var extension := name.get_extension()
	if not ["png", "jpg", "jpeg", "webp"].has(extension):
		return
	if name.contains("_diff") or name.contains("_color") or name.contains("_albedo") or name.contains("basecolor"):
		entry.albedo_path = path
	elif name.contains("_nor_gl") or name.contains("normalgl"):
		entry.normal_path = path
	elif name.contains("_rough"):
		entry.roughness_path = path


static func _clean_id(folder: String) -> String:
	var id := folder.to_lower().trim_suffix(".blend")
	for suffix in ["_1k", "_2k", "_4k", "_8k"]:
		id = id.trim_suffix(suffix)
	return id


static func _dirs(path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(path)
	if dir == null:
		return result
	for name in dir.get_directories():
		result.append(name)
	result.sort()
	return result


## Archivos de `path` por su nombre original (en un juego exportado solo quedan los `.import`).
static func _files(path: String) -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(path)
	if dir == null:
		return result
	for name in dir.get_files():
		var original := name.trim_suffix(".import").trim_suffix(".remap")
		var full := path.path_join(original)
		if not result.has(full):
			result.append(full)
	return result

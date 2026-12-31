class_name SoldierCatalog
extends RefCounted
## Qué soldados, caras, armas y clips hay (JUG-348). Lee una vez las tablas y comparte mallas y materiales entre todos.

const ROOT: String = "res://assets/characters/soldiers_v2/"
const ANIMS: String = ROOT + "anims/soldier_anims.glb"
const TAPES: Dictionary = {
	&"blue": Color("1f5fc4"), &"yellow": Color("e8c81e"), &"green": Color("3fae3a"),
	&"white": Color("e4e4de"), &"red": Color("c0231f"),
}

static var _table: Dictionary = {}
static var _clips: Dictionary = {}
static var _parts: Dictionary = {}
static var _materials: Dictionary = {}


static func roles() -> Dictionary:
	return _load_table()["roles"]


## Caras del grupo («blue_sof», «red_regular»…).
static func heads(group: String) -> Array:
	return _load_table()["heads"][group]


## `count` caras sin repetir mientras alcancen; la misma semilla da el mismo escuadrón.
static func pick_heads(group: String, count: int, squad_seed: int) -> PackedStringArray:
	var pool: Array = heads(group).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = squad_seed
	for i: int in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var other: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = other
	var out := PackedStringArray()
	for i: int in count:
		out.append(pool[i % pool.size()])
	return out


## Todos los clips exportados con sus datos.
static func clips() -> Dictionary:
	clip_info(&"")
	return _clips


static func clip_info(animation: StringName) -> Dictionary:
	if _clips.is_empty():
		_clips = (JSON.parse_string(FileAccess.get_file_as_string(ROOT + "soldier_clips.json")) as Dictionary)["clips"]
	return _clips.get(String(animation), {})


## Nombre real de un clip para un arma: los generales están hechos una vez por arma («pkm_run_forward»).
static func resolve(clip: StringName, weapon: StringName) -> StringName:
	if not clip_info(clip).is_empty():
		return clip
	var gun := "rpg7" if weapon == &"rpg7v2" else String(weapon)
	var full := StringName("%s_%s" % [gun, clip])
	return full if not clip_info(full).is_empty() else &""


## Niveles de detalle de una pieza: [{mesh, skin}], del más fino al más simple. `path` sin extensión, p. ej. «heads/head_01».
static func part(path: String) -> Array:
	if _parts.has(path):
		return _parts[path]
	var scene: Node = (load(ROOT + path + ".glb") as PackedScene).instantiate()
	var out: Array = []
	var found := scene.find_children("*_LOD*", "MeshInstance3D", true, false)
	found.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	for node: MeshInstance3D in found:
		out.append({"mesh": node.mesh, "skin": node.skin})
	scene.free()
	_parts[path] = out
	return out


## Piel que deja un arma quieta en la espalda, en el lugar que calculó `sling_slots.py`, siguiendo a la mochila.
static func sling_skin(gun: StringName, skeleton: Skeleton3D, level: int) -> Skin:
	var key := "sling_%s_%d" % [gun, level]
	if not _parts.has(key):
		var s: Array = _load_table()["slings"][String(gun)]
		var slot := Transform3D(Vector3(s[0], s[1], s[2]), Vector3(s[3], s[4], s[5]), Vector3(s[6], s[7], s[8]), Vector3(s[9], s[10], s[11]))
		var hands := weapon_rest(gun)
		var pose := skeleton.get_bone_global_rest(skeleton.find_bone("pack")).affine_inverse() * slot * hands.affine_inverse()
		var original: Skin = part("weapons/" + String(gun))[level]["skin"]
		var skin := Skin.new()
		for i: int in original.get_bind_count():
			skin.add_named_bind("pack", pose)
		_parts[key] = skin
	return _parts[key]


## Lugar del arma en el modelo en reposo, con sus propios ejes (a lo largo del caño).
static func weapon_rest(gun: StringName) -> Transform3D:
	var r: Array = (JSON.parse_string(FileAccess.get_file_as_string(ROOT + "weapons/%s.json" % gun)) as Dictionary)["rest"]
	return Transform3D(Vector3(r[0], r[4], r[8]), Vector3(r[1], r[5], r[9]), Vector3(r[2], r[6], r[10]), Vector3(r[3], r[7], r[11]))


## Caja ajustada del arma: [lugar respecto de `prop_weapon`, tamaño]. Algo más fina que la malla, para que apoye.
static func weapon_box(gun: StringName) -> Array:
	var key := "box_%s" % gun
	if not _parts.has(key):
		var levels := part("weapons/" + String(gun))
		var level: Dictionary = levels[levels.size() - 1]
		var rest := weapon_rest(gun).orthonormalized()
		var inverse := rest.affine_inverse()
		var points: PackedVector3Array = (level["mesh"] as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var box := AABB(inverse * points[0], Vector3.ZERO)
		for point: Vector3 in points:
			box = box.expand(inverse * point)
		var skin: Skin = level["skin"]
		var bind := Transform3D.IDENTITY
		for i: int in skin.get_bind_count():
			if skin.get_bind_name(i) == &"prop_weapon":
				bind = skin.get_bind_pose(i)
		_parts[key] = [bind * rest * Transform3D(Basis.IDENTITY, box.get_center()), Vector3(box.size.x * 0.75, box.size.y * 0.85, box.size.z * 0.98)]
	return _parts[key]


static func material(maps: String, head: bool = false) -> ShaderMaterial:
	if not _materials.has(maps):
		var made := ShaderMaterial.new()
		made.shader = load("res://game/units/soldiers_v2/%s.gdshader" % ("head" if head else "soldier"))
		made.set_shader_parameter(&"albedo_map", load(ROOT + maps + "_color.png"))
		made.set_shader_parameter(&"normal_map", load(ROOT + maps + "_normal.png"))
		made.set_shader_parameter(&"orm_map", load(ROOT + maps + "_orm.png"))
		_materials[maps] = made
	return _materials[maps]


static func glass() -> StandardMaterial3D:
	if not _materials.has("glass"):
		var made := StandardMaterial3D.new()
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.albedo_color = Color(0.85, 0.87, 0.87, 0.18)
		made.roughness = 0.05
		_materials["glass"] = made
	return _materials["glass"]


static func _load_table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "soldiers.json"))
	return _table

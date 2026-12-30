class_name TreeModels
extends RefCounted

## JUG-275 a JUG-277 (D537 a D539): modelos de árboles. Cada definición del catálogo tiene varios árboles distintos, con
## esqueleto (TreeSkeleton), hechos por tools/tree_grow.py con las ramitas y cortezas de Poly Haven y armados por
## tools/build_vegetation.gd. Cuál le toca a cada árbol del mapa, su tamaño, su grosor de copa y su tono de verde salen de su
## id: siempre los mismos. Las mallas y los materiales se comparten.

const FOLDER: String = "res://assets/vegetation/game/"
const FOLIAGE: Shader = preload("res://game/maps/tree_foliage.gdshader")
const WOOD: Shader = preload("res://game/maps/tree_wood.gdshader")

const LEAF_GREENS: Array[Color] = [
	Color(1.15, 0.95, 0.60), Color(1.0, 0.88, 0.52), Color(0.90, 0.78, 0.48), Color(1.32, 1.02, 0.52),
	Color(1.12, 0.84, 0.52), Color(1.0, 0.92, 0.72), Color(1.42, 1.04, 0.48), Color(0.80, 0.72, 0.42),
]
const PINE_GREENS: Array[Color] = [
	Color(0.90, 1.0, 0.85), Color(0.78, 0.92, 0.88), Color(1.05, 1.02, 0.72), Color(0.72, 0.84, 0.70), Color(0.95, 1.05, 1.0),
]
## Definición -> malla (sin el número), cuántas hay, atlas, corteza, brillo de la corteza, brillo del follaje, verdes, hoja que
## suelta (LeafFall: 0 ancha, 1 compuesta, 2 agujas) y su color.
const MODELS: Dictionary = {
	"tree": {"mesh": "leafy", "count": 6, "atlas": "leafy", "bark": "leafy_bark", "bark_light": 1.15, "light": 1.5, "greens": LEAF_GREENS, "litter": 0, "litter_color": Color(0.13, 0.21, 0.06)},
	"tree_broad": {"mesh": "broad", "count": 5, "atlas": "leafy", "bark": "leafy_bark", "bark_light": 1.3, "light": 1.4, "greens": LEAF_GREENS, "litter": 0, "litter_color": Color(0.13, 0.2, 0.06)},
	"tree_pine_tall": {"mesh": "pine_tall", "count": 5, "atlas": "pine", "bark": "pine_bark", "bark_light": 1.7, "light": 1.75, "greens": PINE_GREENS, "litter": 2, "litter_color": Color(0.22, 0.24, 0.09)},
	"tree_pine": {"mesh": "pine", "count": 4, "atlas": "pine", "bark": "pine_bark", "bark_light": 1.7, "light": 1.75, "greens": PINE_GREENS, "litter": 2, "litter_color": Color(0.22, 0.24, 0.09)},
	"tree_pine_young": {"mesh": "pine_young", "count": 4, "atlas": "pine", "bark": "pine_bark", "bark_light": 1.7, "light": 1.75, "greens": PINE_GREENS, "litter": 2, "litter_color": Color(0.22, 0.24, 0.09)},
}
## Metadatos de un árbol (MeshInstance3D «Tree») y de sus ramas caídas.
const MODEL_META: StringName = &"tree_model"   # [definición, variante]
const HIDDEN: StringName = &"hidden_bones"
const TONE: StringName = &"leaf_tone"
## Cuánto cambia el tamaño de un árbol a otro del mismo modelo.
const SIZE_SPREAD: float = 0.08

static var _meshes: Dictionary = {}
## Materiales de los árboles ya usados (VegetationBlast les pasa la onda).
static var _materials: Array[ShaderMaterial] = []


static func has_model(definition_id: String) -> bool:
	return MODELS.has(definition_id)


static func materials() -> Array[ShaderMaterial]:
	return _materials


static func variants(definition_id: String) -> int:
	return MODELS[definition_id]["count"]


## Malla con los materiales puestos. No se modifica: la comparten todos los árboles de esa variante.
static func mesh_of(definition_id: String, variant: int = 0) -> ArrayMesh:
	var model: Dictionary = MODELS[definition_id]
	var key := "%s_%d" % [model["mesh"], variant]
	if _meshes.has(key):
		return _meshes[key]
	var mesh: ArrayMesh = load(FOLDER + key + ".res")
	var height := float(mesh.get_meta("height"))
	var bark := ShaderMaterial.new()
	bark.shader = WOOD
	bark.set_shader_parameter("bark", load(FOLDER + model["bark"] + ".png"))
	bark.set_shader_parameter("bark_normal", load(FOLDER + model["bark"] + "_nor.png"))
	bark.set_shader_parameter("bark_brightness", model["bark_light"])
	bark.set_shader_parameter("model_height", height)
	var leaves := ShaderMaterial.new()
	leaves.shader = FOLIAGE
	leaves.set_shader_parameter("atlas", load(FOLDER + model["atlas"] + "_atlas.png"))
	leaves.set_shader_parameter("relief", load(FOLDER + model["atlas"] + "_relief.png"))
	leaves.set_shader_parameter("brightness", model["light"])
	leaves.set_shader_parameter("model_height", height)
	mesh.surface_set_material(0, bark)
	mesh.surface_set_material(1, leaves)
	_materials.append_array([bark, leaves])
	_meshes[key] = mesh
	return mesh


## Alto del modelo sin escalar (m).
static func height_of(definition_id: String, variant: int = 0) -> float:
	return float(mesh_of(definition_id, variant).get_meta("height"))


## Tono de verde de un árbol: mezcla de dos verdes de su clase, un poco más claro o más oscuro.
static func tone_of(definition_id: String, rng: RandomNumberGenerator) -> Color:
	var greens: Array[Color] = MODELS[definition_id]["greens"]
	var tone := greens[rng.randi() % greens.size()].lerp(greens[rng.randi() % greens.size()], rng.randf() * 0.6)
	var light := rng.randf_range(0.85, 1.12)
	return Color(tone.r * light, tone.g * light, tone.b * light)


## Un árbol listo para poner, de unos `tall` m de alto.
static func instance(definition_id: String, tall: float, item_id: String) -> MeshInstance3D:
	var model: Dictionary = MODELS[definition_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(item_id + definition_id)
	var variant := rng.randi() % int(model["count"])
	var tree := bare(definition_id, variant)
	tree.name = "Tree"
	# Las variantes ya difieren de alto: se escala por el alto de la clase, no por el de la malla.
	var size := tall / float(MapObjectCatalog.get_definition(definition_id).size.y) * rng.randf_range(1.0 - SIZE_SPREAD, 1.0 + SIZE_SPREAD)
	tree.scale = Vector3(size, size * rng.randf_range(0.95, 1.05), size)
	# Lo que la onda dobla la copa se sale de la caja de la malla.
	tree.extra_cull_margin = tall * 0.2
	tree.set_meta(&"item_id", item_id)
	var tone := tone_of(definition_id, rng)
	set_tone(tree, tone, rng.randf_range(0.8, 1.2))
	tree.add_to_group(VegetationBlast.GROUP)
	return tree


## Solo el dibujo (también para las ramas caídas).
static func bare(definition_id: String, variant: int) -> MeshInstance3D:
	var tree := MeshInstance3D.new()
	tree.layers = LAYER
	tree.mesh = mesh_of(definition_id, variant)
	tree.set_meta(MODEL_META, [definition_id, variant])
	return tree


static func set_tone(tree: MeshInstance3D, tone: Color, bark: float) -> void:
	tree.set_meta(TONE, [tone, bark])
	tree.set_instance_shader_parameter(TONE, Vector3(tone.r, tone.g, tone.b))
	tree.set_instance_shader_parameter(&"bark_tone", bark)
	var id: String = tree.get_meta(MODEL_META)[0]
	var litter: Color = MODELS[id]["litter_color"]
	tree.set_meta(&"litter", [MODELS[id]["litter"], Color(litter.r * tone.r * 0.7, litter.g * tone.g * 0.72, litter.b * tone.b * 0.8)])


const BROKEN_LOD_BIAS: float = 4.0
## JUG-328: capa de dibujo propia: los fogonazos de día no les piden sombra (`ExplosionEffect.shadow_casters`).
const LAYER: int = 1 << 4


static func hidden(tree: MeshInstance3D) -> Vector4i:
	return tree.get_meta(HIDDEN, Vector4i.ZERO)


static func set_hidden(tree: MeshInstance3D, mask: Vector4i) -> void:
	tree.set_meta(HIDDEN, mask)
	# JUG-278: de lejos la malla pierde las ramas finas y las hojas que quedan parecerían flotar: a lo quebrado se le exige más detalle.
	tree.lod_bias = 1.0 if mask == Vector4i.ZERO else BROKEN_LOD_BIAS
	tree.set_instance_shader_parameter(HIDDEN, mask)


## La misma malla de `tree` con solo los huesos `bones` a la vista: una rama arrancada. Mismo lugar en el mundo si se le pone
## la misma transformación.
static func piece(tree: MeshInstance3D, bones: PackedInt32Array) -> MeshInstance3D:
	var model: Array = tree.get_meta(MODEL_META)
	var out := bare(model[0], model[1])
	out.name = "Branch"
	var others := PackedInt32Array()
	for bone in TreeSkeleton.of(tree.mesh).size():
		if not bones.has(bone):
			others.append(bone)
	set_hidden(out, TreeSkeleton.mask_of(others))
	var tone: Array = tree.get_meta(TONE)
	set_tone(out, tone[0], tone[1])
	VegetationBlast.set_loss(out, VegetationBlast.loss_of(tree))
	out.set_instance_shader_parameter(&"loose", 1.0)
	return out


static var _bare_wood: Dictionary = {}


## JUG-331: deja la pieza caída `branch` en tronco y ramas: otra malla con la misma madera y sin las hojas, que comparten todas
## las de esa variante. Así no se calculan las hojas escondidas.
static func strip(branch: MeshInstance3D) -> void:
	var full := branch.mesh as ArrayMesh
	if full.get_surface_count() < 2:
		return
	if not _bare_wood.has(full):
		var wood := full.duplicate() as ArrayMesh
		wood.surface_remove(1)
		TreeSkeleton.share(full, wood)
		_bare_wood[full] = wood
	branch.mesh = _bare_wood[full]
	VegetationBlast.set_loss(branch, 1.0)


static func is_stripped(branch: MeshInstance3D) -> bool:
	return branch.mesh.get_surface_count() < 2


## Para guardar una rama caída con el campo, y volver a ponerla (JUG-331: siempre sin hojas).
static func capture_piece(branch: MeshInstance3D) -> Dictionary:
	var model: Array = branch.get_meta(MODEL_META)
	var tone: Array = branch.get_meta(TONE)
	var mask := hidden(branch)
	var t := branch.transform
	return {"model": model[0], "variant": model[1], "hidden": [mask.x, mask.y, mask.z, mask.w], "loss": VegetationBlast.loss_of(branch),
		"tone": [tone[0].r, tone[0].g, tone[0].b, tone[1]],
		"xf": [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]}


static func restore_piece(data: Dictionary) -> MeshInstance3D:
	var id := str(data.get("model", ""))
	if not has_model(id) or int(data.get("variant", 0)) >= variants(id):
		return null
	var branch := bare(id, int(data["variant"]))
	branch.name = "Branch"
	var m: Array = data["hidden"]
	set_hidden(branch, Vector4i(int(m[0]), int(m[1]), int(m[2]), int(m[3])))
	var c: Array = data["tone"]
	set_tone(branch, Color(float(c[0]), float(c[1]), float(c[2])), float(c[3]))
	VegetationBlast.set_loss(branch, float(data["loss"]))
	branch.set_instance_shader_parameter(&"loose", 1.0)
	strip(branch)
	var x: Array = data["xf"]
	branch.transform = Transform3D(Basis(Vector3(x[0], x[1], x[2]), Vector3(x[3], x[4], x[5]), Vector3(x[6], x[7], x[8])), Vector3(x[9], x[10], x[11]))
	return branch

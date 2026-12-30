class_name TreeSkeleton
extends RefCounted

## JUG-277 (D539): esqueleto de un modelo de árbol (metadato «skeleton» de su malla, de tools/tree_grow.py). Cada hueso es
## un tramo del tronco o una rama, con su padre (siempre anterior en la lista). Cada vértice de la malla lleva el número de su
## hueso (COLOR.a): así se oculta una rama en un árbol sin tocar la malla, que comparten todos.
## Medidas en el marco del modelo, sin escalar. No se modifica: hay uno por malla.

## Huesos por número de `hidden_bones` en los sombreadores (4 × 30 = 120).
const BITS: int = 30

var parent: PackedInt32Array
var from: PackedVector3Array
var to: PackedVector3Array
var radius: PackedFloat32Array
var tip_radius: PackedFloat32Array
var leaves: PackedInt32Array
var _trunk: PackedInt32Array

static var _cache: Dictionary = {}


## `copy` es la misma madera que `mesh`: usa su esqueleto.
static func share(mesh: Mesh, copy: Mesh) -> void:
	_cache[copy] = of(mesh)


static func of(mesh: Mesh) -> TreeSkeleton:
	if _cache.has(mesh):
		return _cache[mesh]
	var data: Dictionary = mesh.get_meta(&"skeleton")
	var out := TreeSkeleton.new()
	out.parent = data["parent"]
	out.from = data["from"]
	out.to = data["to"]
	out.radius = data["r0"]
	out.tip_radius = data["r1"]
	out.leaves = data["leaves"]
	out._trunk = data["trunk"]
	_cache[mesh] = out
	return out


func size() -> int:
	return parent.size()


func is_trunk(bone: int) -> bool:
	return _trunk[bone] == 1


func length(bone: int) -> float:
	return from[bone].distance_to(to[bone])


## Volumen de madera (m³ del modelo).
func volume(bone: int) -> float:
	var a := radius[bone]
	var b := tip_radius[bone]
	return PI * length(bone) * (a * a + a * b + b * b) / 3.0


## Para cada hueso, cuál de `cuts` lo arranca: el corte más cercano entre él y sus padres (-1: ninguno).
func owners(cuts: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(size())
	for bone in size():
		out[bone] = bone if cuts.has(bone) else (out[parent[bone]] if parent[bone] >= 0 else -1)
	return out


## Máscara de huesos ocultos (uniforme `hidden_bones`).
static func mask_of(bones: PackedInt32Array) -> Vector4i:
	var mask := Vector4i.ZERO
	for bone in bones:
		mask[bone / BITS] |= 1 << (bone % BITS)
	return mask


static func merge(a: Vector4i, b: Vector4i) -> Vector4i:
	return Vector4i(a.x | b.x, a.y | b.y, a.z | b.z, a.w | b.w)


static func is_hidden(mask: Vector4i, bone: int) -> bool:
	return (mask[bone / BITS] >> (bone % BITS)) & 1 == 1

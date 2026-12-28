class_name HouseKit
extends RefCounted

## JUG-306: piezas modeladas de las casas (assets/buildings/kit/house_kit.glb, tools/build_house_kit.py). Cada malla
## tiene «huecos» de material con nombre (frame, trim, metal…); `piece` la pone con los materiales de la casa.

const PATH: String = "res://assets/buildings/kit/house_kit.glb"

## Para la malla lejana (HouseFarProxy, más de 50 m) no cuentan los triángulos menores que esto (m²): no llegan a un píxel.
const FAR_MIN_AREA: float = 0.002
## Piezas pegadas a la fachada: de lejos tampoco cuenta su cara de atrás.
const FLAT_PIECES: Array[String] = ["arch_simple", "arch_carved", "arch_brick", "shutter"]
## Finas: se quedan enteras o desaparecerían.
const WHOLE_PIECES: Array[String] = ["antenna", "gutter", "pipe"]

static var _meshes: Dictionary = {}


## Malla de la pieza (null si no existe).
static func mesh(piece_name: String) -> Mesh:
	if _meshes.is_empty():
		var scene := (load(PATH) as PackedScene).instantiate()
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			var piece_mesh := (node as MeshInstance3D).mesh
			_meshes[str(node.name)] = piece_mesh
			piece_mesh.set_meta(HouseFarProxy.ARRAYS_META, _far_arrays(piece_mesh, str(node.name)))
		scene.free()
	return _meshes.get(piece_name)


## Superficies de la pieza para la malla lejana, sin índices y sin los triángulos que de lejos no se ven.
static func _far_arrays(source: Mesh, piece_name: String) -> Array:
	var result: Array = []
	var flat := FLAT_PIECES.has(piece_name)
	var min_area := 0.0 if WHOLE_PIECES.has(piece_name) else FAR_MIN_AREA
	for s in source.get_surface_count():
		var arrays := HouseFarProxy.without_indices(source.surface_get_arrays(s))
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var far_vertices := PackedVector3Array()
		var far_normals := PackedVector3Array()
		for k in range(0, vertices.size(), 3):
			var area := (vertices[k + 1] - vertices[k]).cross(vertices[k + 2] - vertices[k]).length() * 0.5
			if area < min_area or (flat and normals[k].z < -0.9):
				continue
			for n in 3:
				far_vertices.append(vertices[k + n])
				far_normals.append(normals[k + n])
		var far := []
		far.resize(Mesh.ARRAY_MAX)
		far[Mesh.ARRAY_VERTEX] = far_vertices
		far[Mesh.ARRAY_NORMAL] = far_normals
		result.append(far)
	return result


## Nodo con la pieza en `transform`, con `materials` (hueco → Material) en sus superficies. Solo dibujo.
static func piece(piece_name: String, transform: Transform3D, materials: Dictionary) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = piece_name
	node.mesh = mesh(piece_name)
	node.transform = transform
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in node.mesh.get_surface_count():
		var slot := node.mesh.surface_get_material(s).resource_name
		if materials.has(slot):
			node.set_surface_override_material(s, materials[slot])
	return node

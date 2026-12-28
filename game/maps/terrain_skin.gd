class_name TerrainSkin
extends MeshInstance3D

## JUG-308 (D622): tierra que no es del terreno (el montículo de la bodega) dibujada con el suelo del mapa: el material de
## MapTerrain lee el dibujo por la posición, así que sigue sin corte. Los pesos de las capas salen del mapa; sobre asfalto
## u hormigón se usa la primera capa blanda. Sin terreno a la vista (laboratorios), un verde liso.

const PLAIN: Color = Color(0.36, 0.4, 0.24)
const SEARCH_FRAMES: int = 20
## Relieve mínimo de una capa para que sea tierra o pasto (MapTerrain.RELIEF_BY_CATEGORY).
const SOFT_RELIEF: float = 0.3

var map: MapData
var _arrays: Array = []
var _terrain: MapTerrain
var _wait: int = 0


static func create(map_data: MapData, faces: PackedVector3Array) -> TerrainSkin:
	var skin := TerrainSkin.new()
	skin.map = map_data
	skin._arrays = arrays_of(faces)
	skin.material_override = SharedMeshes.color_material(PLAIN)
	skin._rebuild(PackedColorArray())
	return skin


## JUG-309: otra forma con el mismo material (las partes caras, `arrays_of` y `colors_for`, valen en otro hilo).
func replace(arrays: Array, colors: PackedColorArray) -> void:
	_arrays = arrays
	if (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		mesh = null
		return
	_rebuild(colors)


## Vértices sueltos → malla con índices y normales suaves.
static func arrays_of(faces: PackedVector3Array) -> Array:
	var index_of: Dictionary = {}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in range(0, faces.size(), 3):
		var normal := (faces[k + 2] - faces[k]).cross(faces[k + 1] - faces[k])
		for n in 3:
			var point := faces[k + n]
			var key := point.snappedf(0.001)
			if not index_of.has(key):
				index_of[key] = vertices.size()
				vertices.append(point)
				normals.append(Vector3.ZERO)
			var i: int = index_of[key]
			normals[i] += normal
			indices.append(i)
	var tangents := PackedFloat32Array()
	for i in normals.size():
		normals[i] = normals[i].normalized()
		var tangent := Vector3(normals[i].y, -normals[i].x, 0.0).normalized()
		tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, -1.0]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _rebuild(colors: PackedColorArray) -> void:
	_arrays[Mesh.ARRAY_COLOR] = colors if not colors.is_empty() else null
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays)
	mesh = result


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	_wait = SEARCH_FRAMES
	if map == null:
		set_process(false)
		return
	for node in get_tree().get_nodes_in_group(MapTerrain.GROUP):
		if (node as MapTerrain).data == map:
			_terrain = node as MapTerrain
			_terrain.materials_changed.connect(_wear)
			set_process(false)
			_wear()
			return


func _exit_tree() -> void:
	if is_instance_valid(_terrain) and _terrain.materials_changed.is_connected(_wear):
		_terrain.materials_changed.disconnect(_wear)
	_terrain = null
	set_process(true)


func _wear() -> void:
	# La vista previa del creador le puso su material transparente: se deja.
	if material_override is StandardMaterial3D and (material_override as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	var skin := _terrain.skin_material()
	if skin == null:
		return
	if not (_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		_rebuild(colors_for(_arrays, global_transform))
	material_override = skin


## Pesos de las capas del suelo en cada vértice (o el color del suelo liso).
func colors_for(arrays: Array, to_world: Transform3D) -> PackedColorArray:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	if map == null:
		return colors
	colors.resize(vertices.size())
	if map.ground_layers.is_empty():
		colors.fill(MapTerrain.FLAT_COLOR)
		return colors
	var soft := Color(0, 0, 0, 0)
	var first := -1
	for k in mini(map.ground_layers.size(), MapData.MAX_GROUND_LAYERS):
		var entry := TextureLibrary.get_entry(map.ground_layers[k])
		if entry != null and MapTerrain.relief_of(entry) >= SOFT_RELIEF:
			soft[k] = 1.0
			first = k if first < 0 else first
	var fallback := Color(0, 0, 0, 0)
	fallback[maxi(first, 0)] = 1.0
	for i in vertices.size():
		var grid := map.grid_of(to_world * vertices[i])
		var column := clampi(roundi(grid.x), 0, map.size_m)
		var row := clampi(roundi(grid.y), 0, map.size_m)
		var weight := Color(0, 0, 0, 0)
		var total := 0.0
		for k in map.ground_layers.size():
			weight[k] = map.ground_weight(row * map.side() + column, k) * soft[k]
			total += weight[k]
		colors[i] = weight / total if total > 1.0 else fallback
	return colors

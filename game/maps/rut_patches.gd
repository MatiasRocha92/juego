class_name RutPatches
extends Node3D

## JUG-272 (D533): relieve de verdad en la huella de las orugas sobre barro. La malla del terreno tiene un vértice por
## metro: no puede formar el borde de una oruga. Las celdas de barro que pisó una oruga se dibujan aparte con una rejilla
## de SUBDIV × SUBDIV (un MultiMesh, un dibujo) que terrain_layers.gdshader sube y baja leyendo la máscara de GroundMarks:
## fondo hundido y tierra levantada a los costados. El trozo de siempre no dibuja esas celdas (`fine_cells`).
## - Alturas, pesos y celdas van por cuadros de TILE_M (capas de Texture2DArray), solo donde hay barro pisado.
## - Más lejos que `fine_range` (shader) se vuelve a ver el terreno de siempre.
## Solo dibujo: la colisión es la del surco físico (TerrainRuts). Se guarda con el campo (capture/restore).

const TILE_M: int = 32
const SUBDIV: int = 8
const START_LAYERS: int = 4
const MAX_LAYERS: int = 256
const START_CELLS: int = 256
## Barro mínimo de una esquina de la celda para que tenga relieve.
const MIN_MUD: float = 0.03
## Cuánto barro es cada suelo (también para el dibujo: `layer_mud` del shader).
const MUD_BY_CATEGORY: Dictionary = {"mud": 1.0, "ploughed_field": 0.55, "dirt": 0.3}
const MUD_BY_TEXTURE: Dictionary = {"proc_dirt_road": 0.1}

var map: MapData
var terrain: MapTerrain
## Celdas con relieve: Vector2i -> lugar en el MultiMesh.
var _cells: Dictionary = {}
var _layer_of: Dictionary = {}
var _keys: Array[Vector2i] = []
var _height_images: Array[Image] = []
var _weight_images: Array[Image] = []
var _cell_images: Array[Image] = []
var _dirty: Dictionary = {}
var _heights: Texture2DArray
var _weights: Texture2DArray
var _flags: Texture2DArray
var _index_image: Image
var _index: ImageTexture
var _per_side: int = 0
var _mud_by_layer := PackedFloat32Array()
var _mesh: MultiMesh
var _node: MultiMeshInstance3D


func setup(map_terrain: MapTerrain, map_data: MapData) -> void:
	terrain = map_terrain
	map = map_data
	_mud_by_layer.resize(MapData.MAX_GROUND_LAYERS)
	for k in MapData.MAX_GROUND_LAYERS:
		_mud_by_layer[k] = mud_of(TextureLibrary.get_entry(map.ground_layers[k])) if k < map.ground_layers.size() else 0.0
	if _node == null:
		_build_mesh()
	if terrain != null and not terrain.heights_changed.is_connected(_on_heights_changed):
		terrain.heights_changed.connect(_on_heights_changed)
		terrain.materials_changed.connect(_take_material)
	clear()


static func mud_of(entry: TextureLibrary.Entry) -> float:
	if entry == null:
		return 0.0
	if MUD_BY_TEXTURE.has(entry.texture_id):
		return float(MUD_BY_TEXTURE[entry.texture_id])
	return float(MUD_BY_CATEGORY.get(entry.category, 0.0))


func clear() -> void:
	_cells.clear()
	_layer_of.clear()
	_keys.clear()
	_height_images.clear()
	_weight_images.clear()
	_cell_images.clear()
	_dirty.clear()
	_heights = null
	_weights = null
	_flags = null
	if map == null:
		return
	_per_side = ceili(float(map.size_m) / TILE_M)
	_index_image = Image.create(_per_side, _per_side, false, Image.FORMAT_RF)
	_index = ImageTexture.create_from_image(_index_image)
	_mesh.visible_instance_count = 0
	if terrain != null:
		terrain.set_fine(null, null, null, null, Vector4.ZERO)


func cell_count() -> int:
	return _cells.size()


func has_cell_at(point: Vector3) -> bool:
	var g := map.grid_of(point)
	return _cells.has(Vector2i(floori(g.x), floori(g.y)))


## Cuánto barro hay en `point` (0 a 1), en el vértice más cercano.
func mud_at(point: Vector3) -> float:
	if map == null or map.ground_weights.is_empty() or not map.contains(point):
		return 0.0
	var g := map.grid_of(point)
	return _mud_vertex(clampi(roundi(g.x), 0, map.size_m), clampi(roundi(g.y), 0, map.size_m))


## La oruga pisó un rectángulo de `length` × `width` en `center` según `forward` (xz), con tierra corrida hasta `reach`
## m a cada lado: esas celdas, si son de barro, pasan a tener relieve. Devuelve cuántas nuevas.
func cover(center: Vector3, forward: Vector2, length: float, width: float, reach: float) -> int:
	if map == null or map.ground_weights.is_empty() or forward.length_squared() < 1e-6:
		return 0
	var dir := forward.normalized()
	var side := Vector2(-dir.y, dir.x)
	# Media diagonal de una celda de más: entra toda celda que el rectángulo toque.
	var half_l := length * 0.5 + 0.71
	var half_w := width * 0.5 + reach + 0.71
	var extent := Vector2(absf(dir.x) * half_l + absf(side.x) * half_w, absf(dir.y) * half_l + absf(side.y) * half_w)
	var c := map.grid_of(center)
	var last := map.size_m - 1
	var added := 0
	for iz in range(clampi(floori(c.y - extent.y), 0, last), clampi(floori(c.y + extent.y), 0, last) + 1):
		for ix in range(clampi(floori(c.x - extent.x), 0, last), clampi(floori(c.x + extent.x), 0, last) + 1):
			var cell := Vector2i(ix, iz)
			if _cells.has(cell):
				continue
			var rel := Vector2(ix + 0.5, iz + 0.5) - c
			if absf(rel.dot(dir)) > half_l or absf(rel.dot(side)) > half_w:
				continue
			if _add_cell(cell):
				added += 1
	return added


func capture() -> String:
	var data := PackedInt32Array()
	for cell: Vector2i in _cells:
		data.append(cell.x)
		data.append(cell.y)
	return "" if data.is_empty() else Marshalls.raw_to_base64(data.to_byte_array())


func restore(text: String) -> void:
	clear()
	if text.is_empty():
		return
	var data := Marshalls.base64_to_raw(text).to_int32_array()
	for k in range(0, data.size() - 1, 2):
		var cell := Vector2i(data[k], data[k + 1])
		if cell.x >= 0 and cell.y >= 0 and cell.x < map.size_m and cell.y < map.size_m:
			_add_cell(cell)


## Una trinchera nueva: sus celdas vuelven al terreno de siempre (que sabe recortarse).
func drop_cut(box: AABB) -> void:
	if terrain == null or _cells.is_empty():
		return
	var keep := PackedInt32Array()
	var dropped := false
	var bounds := Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(2.0)
	for cell: Vector2i in _cells:
		var corner := _corner_of(cell)
		if bounds.has_point(Vector2(corner.x, corner.z)) and _is_cut(cell):
			dropped = true
			continue
		keep.append(cell.x)
		keep.append(cell.y)
	if dropped:
		restore("" if keep.is_empty() else Marshalls.raw_to_base64(keep.to_byte_array()))


func _process(_delta: float) -> void:
	if _dirty.is_empty() or _heights == null:
		return
	for layer: int in _dirty:
		if int(_dirty[layer]) & 1 != 0:
			RenderingServer.texture_2d_update(_heights.get_rid(), _height_images[layer], layer)
		if int(_dirty[layer]) & 2 != 0:
			RenderingServer.texture_2d_update(_flags.get_rid(), _cell_images[layer], layer)
	_dirty.clear()


func _add_cell(cell: Vector2i) -> bool:
	if maxf(maxf(_mud_vertex(cell.x, cell.y), _mud_vertex(cell.x + 1, cell.y)),
			maxf(_mud_vertex(cell.x, cell.y + 1), _mud_vertex(cell.x + 1, cell.y + 1))) < MIN_MUD:
		return false
	if _is_cut(cell):
		return false
	var key := Vector2i(cell.x / TILE_M, cell.y / TILE_M)
	var layer: int = _layer_of.get(key, -1)
	if layer < 0:
		layer = _add_tile(key)
		if layer < 0:
			return false
	_cell_images[layer].set_pixel(cell.x - key.x * TILE_M, cell.y - key.y * TILE_M, Color(1, 1, 1))
	_dirty[layer] = int(_dirty.get(layer, 0)) | 2
	var slot := _cells.size()
	if slot >= _mesh.instance_count:
		_grow(_mesh.instance_count * 2)
	_cells[cell] = slot
	_mesh.set_instance_transform(slot, Transform3D(Basis.IDENTITY, _corner_of(cell)))
	_mesh.visible_instance_count = slot + 1
	return true


func _corner_of(cell: Vector2i) -> Vector3:
	var p := map.vertex_position(cell.x, cell.y)
	return Vector3(p.x, 0.0, p.z)


func _is_cut(cell: Vector2i) -> bool:
	if terrain == null:
		return false
	return MapTerrain.in_cutout(terrain.cutouts, _corner_of(cell) + Vector3(0.5, 0.0, 0.5), 0.75)


func _mud_vertex(ix: int, iz: int) -> float:
	var w := map.index_of(ix, iz) * 4
	var total := 0.0
	var mud := 0.0
	for k in MapData.MAX_GROUND_LAYERS:
		var weight := float(map.ground_weights[w + k])
		total += weight
		mud += weight * _mud_by_layer[k]
	return mud / total if total > 0.0 else 0.0


## Cambiar instance_count borra lo que había: se vuelven a poner todas.
func _grow(count: int) -> void:
	_mesh.instance_count = count
	for cell: Vector2i in _cells:
		_mesh.set_instance_transform(_cells[cell], Transform3D(Basis.IDENTITY, _corner_of(cell)))


func _add_tile(key: Vector2i) -> int:
	if _keys.size() >= MAX_LAYERS:
		return -1
	var layer := _keys.size()
	_keys.append(key)
	_layer_of[key] = layer
	_height_images.append(_height_image(key))
	_weight_images.append(_weight_image(key))
	_cell_images.append(Image.create(TILE_M, TILE_M, false, Image.FORMAT_R8))
	_index_image.set_pixel(key.x, key.y, Color(layer + 1, 0, 0))
	_index.update(_index_image)
	if _heights == null or layer >= _heights.get_layers():
		_rebuild_arrays()
	else:
		RenderingServer.texture_2d_update(_weights.get_rid(), _weight_images[layer], layer)
		_dirty[layer] = 3
	return layer


## Alturas del cuadro con un vértice de más a cada lado (para las normales): TILE_M + 3 por lado.
func _height_image(key: Vector2i) -> Image:
	var size := TILE_M + 3
	var out := PackedFloat32Array()
	var x0 := key.x * TILE_M - 1
	for iz in range(key.y * TILE_M - 1, key.y * TILE_M + TILE_M + 2):
		var row := clampi(iz, 0, map.size_m) * map.side()
		if x0 >= 0 and x0 + size <= map.side():
			out.append_array(map.heights.slice(row + x0, row + x0 + size))
		else:
			for ix in range(x0, x0 + size):
				out.append(map.heights[row + clampi(ix, 0, map.size_m)])
	return Image.create_from_data(size, size, false, Image.FORMAT_RF, out.to_byte_array())


func _weight_image(key: Vector2i) -> Image:
	var size := TILE_M + 1
	var out := PackedByteArray()
	for iz in range(key.y * TILE_M, key.y * TILE_M + size):
		for ix in range(key.x * TILE_M, key.x * TILE_M + size):
			var w := map.index_of(mini(ix, map.size_m), mini(iz, map.size_m)) * 4
			out.append_array(map.ground_weights.slice(w, w + 4))
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, out)


func _rebuild_arrays() -> void:
	var count := START_LAYERS
	while count < _keys.size():
		count *= 2
	_heights = _array_of(_height_images, count)
	_weights = _array_of(_weight_images, count)
	_flags = _array_of(_cell_images, count)
	_dirty.clear()
	if terrain != null:
		var corner := map.vertex_position(0, 0)
		terrain.set_fine(_index, _flags, _heights, _weights, Vector4(corner.x, corner.z, TILE_M, _per_side))


static func _array_of(images: Array[Image], count: int) -> Texture2DArray:
	var list: Array[Image] = []
	list.append_array(images)
	var blank := Image.create(images[0].get_width(), images[0].get_height(), false, images[0].get_format())
	while list.size() < count:
		list.append(blank)
	var out := Texture2DArray.new()
	out.create_from_images(list)
	return out


func _on_heights_changed(area: Rect2i) -> void:
	for layer in _keys.size():
		var key := _keys[layer]
		if area.grow(2).intersects(Rect2i(key * TILE_M, Vector2i.ONE * (TILE_M + 1))):
			_height_images[layer] = _height_image(key)
			_dirty[layer] = int(_dirty.get(layer, 0)) | 1


func _take_material() -> void:
	_node.material_override = terrain.fine_material()


## Rejilla de una celda (0 a 1 m), con la misma diagonal que los trozos del terreno.
func _build_mesh() -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var row := SUBDIV + 1
	for z in row:
		for x in row:
			vertices.append(Vector3(float(x) / SUBDIV, 0.0, float(z) / SUBDIV))
			normals.append(Vector3.UP)
			tangents.append_array([1.0, 0.0, 0.0, -1.0])
			colors.append(Color(1, 0, 0, 0))
	for z in SUBDIV:
		for x in SUBDIV:
			var a := z * row + x
			indices.append_array([a, a + 1, a + row, a + 1, a + row + 1, a + row])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var grid := ArrayMesh.new()
	grid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh = MultiMesh.new()
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.mesh = grid
	_mesh.instance_count = START_CELLS
	_mesh.visible_instance_count = 0
	_node = MultiMeshInstance3D.new()
	_node.name = "Cells"
	_node.multimesh = _mesh
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var half := map.half_size() + 10.0
	_node.custom_aabb = AABB(Vector3(-half, -200, -half), Vector3(half * 2.0, 600, half * 2.0))
	add_child(_node)

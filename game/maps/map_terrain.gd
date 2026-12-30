class_name MapTerrain
extends StaticBody3D

## WB-1 (JUG-094): terreno de un mapa del creador de mapas. Lee las alturas de `MapData` (no las
## escribe) y construye:
## - la colisión, un HeightMapShape3D con las mismas alturas (capa del mundo: sirve a la física,
##   a las líneas de visión y al horneado de navegación, que la lee como colisión estática);
## - la malla visible, en trozos de CHUNK_CELLS × CHUNK_CELLS celdas, para rehacer solo los que
##   toca un pincel (`refresh`). Cada celda se parte por la misma diagonal que la colisión.
## El color oscurece con la pendiente para leer el relieve desde la cámara táctica.
## WB-4 (JUG-097, D286): si el mapa tiene capas de suelo, un shader las mezcla con los pesos de cada
## vértice (en el color de vértice) en lugar del color por pendiente.
## WB-4 (JUG-098, D287): el pasto alto (`MapGrass`) es un hijo que se rehace con el terreno.
## JUG-102 (D291): las plantas de los edificios (`set_cutouts`) recortan el terreno, sin tocar las
## alturas del mapa (se puede subir tierra contra una pared o cavar al lado sin mover la casa):
## - dibujo: el shader no pinta dentro de cada planta (al píxel);
## - colisión: los vértices dentro de una planta bajan a un pozo (PIT_DEPTH, alternando
##   PIT_STAGGER para que ningún triángulo del fondo sea transitable y el navmesh no haga islas), y
##   las celdas que cruza la pared llevan un parche (CutoutPatches) con el terreno de verdad
##   recortado por fuera de la planta. Así el terreno nunca asoma dentro de la casa;
##   JUG-103: se guarda por planta y un pincel solo rehace las plantas que toca (antes se rehacían
##   todas en cada paso y con varias casas el editor se congelaba);
## - pasto: no crece dentro de una planta.

const CHUNK_CELLS: int = 32
## JUG-308: grupo donde TerrainSkin busca el terreno de su mapa.
const GROUP: StringName = &"map_terrain"
const FLAT_COLOR: Color = Color(0.38, 0.45, 0.27)
const STEEP_COLOR: Color = Color(0.42, 0.36, 0.27)
## Pendiente (en altura por metro) a la que el color ya es el de cuesta.
const STEEP_SLOPE: float = 1.0
const WORLD_LAYER: int = 1
const LAYER_SHADER: Shader = preload("res://game/maps/terrain_layers.gdshader")
## Metros por repetición de las texturas de suelo.
const GROUND_TILE_M: float = 3.0
## JUG-118: textura de la tierra removida de los cráteres (categoría de la biblioteca) y lo que mide.
const CRATER_SOIL_CATEGORY: String = "mud"
## JUG-142 (D336): 6 m (con 2 m el barro se veía como un grano fino; el shader mezcla otra escala).
const CRATER_SOIL_TILE_M: float = 6.0
const PIT_DEPTH: float = 40.0
const PIT_STAGGER: float = 15.0
## JUG-184: la colisión va en teselas de COLLISION_TILE_CELLS × COLLISION_TILE_CELLS celdas (un
## HeightMapShape3D cada una): un pincel solo vuelve a subir a la física las teselas que toca (con una sola
## forma, cada paso subía el mapa entero: 250 ms por paso en un mapa de 2048 m).
const COLLISION_TILE_CELLS: int = 128
## Recortes por trozo de malla (como MAX_CUTS en el shader).
const MAX_CUTS_PER_CHUNK: int = 64
var _warned_cuts: bool = false
## Un vértice a menos de esto del borde de una planta cuenta como de fuera (m).
const CUT_EDGE: float = 0.01

var data: MapData
## JUG-184: formas de colisión de las teselas, fila a fila (ver COLLISION_TILE_CELLS).
var _tiles: Array[HeightMapShape3D] = []
var _chunks: Dictionary = {}
var _material: Material
var _skin: ShaderMaterial
var _scorch_map: Texture2D
## JUG-266: marcas del suelo (GroundMarks): capas, índice y (esquina x, z, metros por cuadro, cuadros por lado).
var _marks_tiles: Texture2DArray
var _marks_index: Texture2D
var _marks_rect := Vector4.ZERO
## JUG-272: celdas de barro con relieve fino (RutPatches): índice de cuadros, celdas, alturas, pesos y rectángulo.
var _fine_textures: Array = [null, null, null, null]
var _fine_rect := Vector4.ZERO
var _scorch_rect := Rect2()
## Capas con las que se hizo `_material` (si cambian, se rehace).
var _layers_key: String = "-"
var grass: MapGrass
## JUG-102: plantas de edificio, [{center: Vector2 (x, z), half: Vector2, yaw: float (rad)}].
var cutouts: Array[Dictionary] = []
## JUG-118: zonas donde no crece el pasto aunque el terreno sí se dibuje (el parapeto de una trinchera),
## con la misma forma que `cutouts`.
var grass_clear: Array[Dictionary] = []
var _patches: StaticBody3D
## JUG-103: alturas de la colisión (con los pozos) y, por planta (en el orden de `cutouts`), su
## rejilla, sus pozos y las caras de su parche.
var _collision := PackedFloat32Array()
var _cut_cache: Array[Dictionary] = []
## JUG-185: capas de dibujo de los trozos de malla (el creador suma la de la imagen de fondo, que solo se
## proyecta sobre el terreno; la partida deja la de siempre).
var chunk_layers: int = 1


func build(map: MapData) -> void:
	data = map
	add_to_group(GROUP)
	collision_layer = WORLD_LAYER
	collision_mask = 0
	# Fuera del árbol ya: si no, los trozos nuevos no podrían llevar su nombre.
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_chunks.clear()
	_masks.clear()
	_tops.clear()
	# JUG-103: la colisión recortada guardada era del mapa anterior.
	_collision = PackedFloat32Array()
	_cut_cache.clear()
	_tiles.clear()
	var tile := collision_tile_cells()
	var count := data.size_m / tile
	var half := data.half_size()
	for tz in count:
		for tx in count:
			var shape := HeightMapShape3D.new()
			shape.map_width = tile + 1
			shape.map_depth = tile + 1
			var collider := CollisionShape3D.new()
			collider.name = "Collision" if count == 1 else "Collision_%d_%d" % [tx, tz]
			collider.shape = shape
			# HeightMapShape3D va centrado en su nodo, con un vértice por metro (CELL_M = 1).
			collider.position = Vector3((tx + 0.5) * tile * MapData.CELL_M - half, 0.0, (tz + 0.5) * tile * MapData.CELL_M - half)
			add_child(collider)
			_tiles.append(shape)
	_patches = StaticBody3D.new()
	_patches.name = "CutoutPatches"
	_patches.collision_layer = WORLD_LAYER
	_patches.collision_mask = 0
	add_child(_patches)
	_layers_key = "-"
	_update_material()
	var chunks := ceili(float(data.size_m) / CHUNK_CELLS)
	for cz in chunks:
		for cx in chunks:
			var mesh := MeshInstance3D.new()
			mesh.name = "Chunk_%d_%d" % [cx, cz]
			mesh.material_override = _material
			mesh.layers = chunk_layers
			# JUG-105: las manchas de los cráteres (Decal) solo se proyectan sobre el terreno.
			add_child(mesh)
			_chunks[Vector2i(cx, cz)] = mesh
	grass = MapGrass.new()
	grass.name = "Grass"
	grass.cutouts = cutouts
	add_child(grass)
	grass.build(data)
	# JUG-184: antes `refresh` de todo el mapa, que volvía a armar todo el pasto (ya armado arriba) y cada
	# trozo de malla uno tras otro en el hilo principal.
	_update_collision(Rect2i())
	_build_all_chunks()


## JUG-184: arma los datos de todos los trozos de malla en los hilos de trabajo (solo leen el mapa) y crea
## las mallas aquí. En un mapa de 1024 m eran 1027 trozos seguidos.
func _build_all_chunks() -> void:
	var keys: Array[Vector2i] = []
	for key: Vector2i in _chunks:
		keys.append(key)
	var results: Array = []
	results.resize(keys.size())
	var mutex := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var arrays := _chunk_arrays(keys[i].x, keys[i].y)
		mutex.lock()
		results[i] = arrays
		mutex.unlock(), keys.size(), -1, true, "MapTerrain chunks")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i in keys.size():
		_apply_chunk_arrays(keys[i], results[i])


## Solo el pasto (pincel de pasto: no cambian las alturas ni los colores).
## JUG-163: con más de 0, `refresh(area, true)` deja la colisión para cuando pasen estos cuadros de física sin otro
## cambio (el creador: RePág, deslizadores). `flush_collision` la pone al día ya.
var collision_delay_frames: int = 0
var _collision_dirty := Rect2i()
var _collision_wait: int = 0


func _physics_process(_delta: float) -> void:
	if _collision_dirty.size == Vector2i.ZERO:
		set_physics_process(false)
		return
	_collision_wait -= 1
	if _collision_wait <= 0:
		flush_collision()


var _mesh_queue: Dictionary[Vector2i, bool] = {}


func _process(_delta: float) -> void:
	if _mesh_queue.is_empty():
		set_process(false)
		return
	var key: Vector2i = _mesh_queue.keys()[0]
	_mesh_queue.erase(key)
	if _chunks.has(key):
		_build_chunk(key.x, key.y)


## Rehace ya las mallas pendientes.
func flush_meshes() -> void:
	for key: Vector2i in _mesh_queue.keys():
		if _chunks.has(key):
			_build_chunk(key.x, key.y)
	_mesh_queue.clear()


## Pone al día la colisión que quedó pendiente.
func flush_collision() -> void:
	if _collision_dirty.size == Vector2i.ZERO:
		return
	var area := _collision_dirty
	_collision_dirty = Rect2i()
	_update_collision(area)


func refresh_grass(area: Rect2i) -> void:
	if grass != null:
		grass.refresh(area)


## JUG-325 (D639): lo mismo en plena partida (cráteres): el pasto alto se arma en un hilo y se cambia al estar. En el
## cuadro costaba de 140 a 310 ms por cráter en los mapas con pasto pintado.
func refresh_grass_soon(area: Rect2i) -> void:
	if grass != null:
		grass.refresh_soon([area] as Array[Rect2i])


## JUG-144: rehace solo el material (por ejemplo, al girar una capa de suelo).
func refresh_material() -> void:
	if data != null:
		_update_material()


## JUG-271: cambiaron las alturas en `area` (vértices), ya con la malla y la colisión rehechas.
signal heights_changed(area: Rect2i)
## JUG-272: cambió el material del suelo (capas, marcas, cráteres).
signal materials_changed
## JUG-272: cambiaron los recortes (trincheras, plantas) dentro de `box` (metros, en xz), ya aplicados.
signal cutouts_changed(box: AABB)


## Rehace la colisión y los trozos de malla que tocan la zona de vértices `area`.
## JUG-268: `with_grass` false no rehace el pasto (surcos de pocos cm: las matas no se ven flotar).
## JUG-304: con `defer_mesh` (cráteres) lo que choca queda listo ya y la malla de cada trozo se rehace en los cuadros
## siguientes, de a uno: cuatro trozos juntos costaban 8 ms, tapados por la explosión.
func refresh(area: Rect2i, defer_collision: bool = false, with_grass: bool = true, defer_mesh: bool = false) -> void:
	if data == null or area.size == Vector2i.ZERO:
		return
	_forget_tops(area)
	# JUG-163: con `defer_collision` (creador: RePág, deslizadores) la colisión se pone al día cuando se
	# deja de cambiar el terreno un rato. Si no, enseguida (y con lo pendiente).
	if defer_collision and collision_delay_frames > 0:
		_collision_dirty = area if _collision_dirty.size == Vector2i.ZERO else _collision_dirty.merge(area)
		_collision_wait = collision_delay_frames
		set_physics_process(true)
	else:
		if _collision_dirty.size != Vector2i.ZERO:
			area = area.merge(_collision_dirty)
			_collision_dirty = Rect2i()
		_update_collision(area)
	if _update_material():
		area = Rect2i(0, 0, data.side(), data.side())
	# Un vértice del borde de un trozo también es del vecino; las normales miran un vértice más allá.
	var from := Vector2i(maxi(0, (area.position.x - 2) / CHUNK_CELLS), maxi(0, (area.position.y - 2) / CHUNK_CELLS))
	var to := Vector2i((area.end.x + 1) / CHUNK_CELLS, (area.end.y + 1) / CHUNK_CELLS)
	for cz in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			if not _chunks.has(Vector2i(cx, cz)):
				continue
			if defer_mesh:
				_mesh_queue[Vector2i(cx, cz)] = true
				set_process(true)
			else:
				_mesh_queue.erase(Vector2i(cx, cz))
				_build_chunk(cx, cz)
	# El pasto sigue a las alturas (y a deshacer un trazo de pasto, que también pasa por aquí).
	if with_grass and grass != null and grass.data != null:
		grass.refresh(area)
	heights_changed.emit(area)


## JUG-325 (D639): como `refresh` con varias zonas a la vez (la obra de un camino largo): cada trozo una sola vez y sin
## tocar lo que queda entre ellas.
func refresh_areas(areas: Array[Rect2i], defer_collision: bool = false) -> void:
	if data == null or areas.is_empty():
		return
	var all := areas[0]
	for area in areas:
		all = all.merge(area)
	if _update_material() or _collision.size() != data.heights.size():
		refresh(all, defer_collision)
		return
	if defer_collision and collision_delay_frames > 0:
		_collision_dirty = all if _collision_dirty.size == Vector2i.ZERO else _collision_dirty.merge(all)
		_collision_wait = collision_delay_frames
		set_physics_process(true)
	else:
		var rects := areas.duplicate()
		if _collision_dirty.size != Vector2i.ZERO:
			rects.append(_collision_dirty)
			_collision_dirty = Rect2i()
		_update_collision_rects(rects)
	var meshes := {}
	var clumps := {}
	for area in areas:
		_forget_tops(area)
		for cz in range(maxi(0, (area.position.y - 2) / CHUNK_CELLS), (area.end.y + 1) / CHUNK_CELLS + 1):
			for cx in range(maxi(0, (area.position.x - 2) / CHUNK_CELLS), (area.end.x + 1) / CHUNK_CELLS + 1):
				if _chunks.has(Vector2i(cx, cz)):
					meshes[Vector2i(cx, cz)] = true
		if grass != null and grass.data != null:
			grass.refresh(area, clumps)
	for key: Vector2i in meshes:
		_mesh_queue.erase(key)
		_build_chunk(key.x, key.y)
	heights_changed.emit(all)


## JUG-159 (D356): solo cambiaron los pesos del suelo (y quizá el pasto) en `area`: vuelve a poner los
## colores de los trozos que la tocan, sin rehacer la colisión ni las posiciones, normales y tangentes.
func refresh_ground(area: Rect2i, with_grass: bool = false) -> void:
	if data == null or area.size == Vector2i.ZERO:
		return
	if _update_material():
		area = Rect2i(0, 0, data.side(), data.side())
	var from := Vector2i(maxi(0, (area.position.x - 1) / CHUNK_CELLS), maxi(0, (area.position.y - 1) / CHUNK_CELLS))
	var to := Vector2i(area.end.x / CHUNK_CELLS, area.end.y / CHUNK_CELLS)
	for cz in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			if _chunks.has(Vector2i(cx, cz)):
				_recolor_chunk(cx, cz)
	if grass != null and grass.data != null:
		if with_grass:
			grass.refresh(area)
		else:
			grass.refresh_lawn(area)


## Cambia solo los colores (pesos del suelo) de un trozo ya armado; si no tiene malla, lo arma.
func _recolor_chunk(cx: int, cz: int) -> void:
	var instance := _chunks[Vector2i(cx, cz)] as MeshInstance3D
	var old := instance.mesh as ArrayMesh
	if old == null or old.get_surface_count() == 0 or data.ground_layers.is_empty():
		_build_chunk(cx, cz)
		return
	var x0 := cx * CHUNK_CELLS
	var z0 := cz * CHUNK_CELLS
	var x1 := mini(x0 + CHUNK_CELLS, data.size_m)
	var z1 := mini(z0 + CHUNK_CELLS, data.size_m)
	var width := x1 - x0 + 1
	# Camino rápido: el color es lo único del búfer de atributos (4 bytes RGBA8 por vértice, en el orden
	# de los vértices): se copian los pesos tal cual, fila por fila.
	var count := width * (z1 - z0 + 1)
	if RenderingServer.mesh_surface_get_format_attribute_stride(old.surface_get_format(0), count) == 4:
		var bytes := PackedByteArray()
		for iz in range(z0, z1 + 1):
			var start := (iz * data.side() + x0) * 4
			bytes.append_array(data.ground_weights.slice(start, start + width * 4))
		RenderingServer.mesh_surface_update_attribute_region(old.get_rid(), 0, 0, bytes)
		return
	var arrays := old.surface_get_arrays(0)
	var colors := PackedColorArray()
	colors.resize((x1 - x0 + 1) * (z1 - z0 + 1))
	var weights := data.ground_weights
	var side := data.side()
	var k := 0
	for iz in range(z0, z1 + 1):
		var base := (iz * side + x0) * 4
		for ix in range(x0, x1 + 1):
			colors[k] = Color(weights[base] / 255.0, weights[base + 1] / 255.0, weights[base + 2] / 255.0, weights[base + 3] / 255.0)
			base += 4
			k += 1
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	instance.mesh = mesh


func _build_chunk(cx: int, cz: int) -> void:
	_apply_chunk_arrays(Vector2i(cx, cz), _chunk_arrays(cx, cz))


## JUG-184: vértices, normales, colores y tangentes de un trozo (sin índices). Solo lee el mapa: se puede
## llamar desde un hilo de trabajo.
func _chunk_arrays(cx: int, cz: int) -> Array:
	var x0 := cx * CHUNK_CELLS
	var z0 := cz * CHUNK_CELLS
	var x1 := mini(x0 + CHUNK_CELLS, data.size_m)
	var z1 := mini(z0 + CHUNK_CELLS, data.size_m)
	var width := x1 - x0 + 1
	var rows := z1 - z0 + 1
	# JUG-163: lugar de una vez y alturas leídas directo (mismo resultado, la mitad del tiempo).
	var count := width * rows
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var tangents := PackedFloat32Array()
	vertices.resize(count)
	normals.resize(count)
	colors.resize(count)
	tangents.resize(count * 4)
	var layered := not data.ground_layers.is_empty()
	var heights := data.heights
	var weights := data.ground_weights
	var has_weights := not weights.is_empty()
	var side := data.side()
	var last := data.size_m
	var half := data.half_size()
	var inv := 1.0 / (2.0 * MapData.CELL_M)
	var n := 0
	for iz in range(z0, z1 + 1):
		var row_index := iz * side
		var up := mini(iz + 1, last) * side
		var down := maxi(iz - 1, 0) * side
		var pz := iz * MapData.CELL_M - half
		for ix in range(x0, x1 + 1):
			var index := row_index + ix
			vertices[n] = Vector3(ix * MapData.CELL_M - half, heights[index], pz)
			var dx := (heights[row_index + mini(ix + 1, last)] - heights[row_index + maxi(ix - 1, 0)]) * inv
			var dz := (heights[up + ix] - heights[down + ix]) * inv
			normals[n] = Vector3(-dx, 1.0, -dz).normalized()
			# Tangente a lo largo de x (la U de la proyección desde arriba); binormal hacia +z.
			var tangent := Vector3(1.0, dx, 0.0).normalized()
			tangents[n * 4] = tangent.x
			tangents[n * 4 + 1] = tangent.y
			tangents[n * 4 + 2] = tangent.z
			tangents[n * 4 + 3] = -1.0
			if layered:
				if has_weights:
					var w := index * 4
					colors[n] = Color(weights[w] / 255.0, weights[w + 1] / 255.0, weights[w + 2] / 255.0, weights[w + 3] / 255.0)
				else:
					colors[n] = Color(MapData.FULL_WEIGHT / 255.0, 0.0, 0.0, 0.0)
			else:
				colors[n] = FLAT_COLOR.lerp(STEEP_COLOR, clampf(Vector2(dx, dz).length() / STEEP_SLOPE, 0.0, 1.0))
			n += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TANGENT] = tangents
	return arrays


## Pone en el trozo `key` la malla con los datos de `_chunk_arrays` (hilo principal).
func _apply_chunk_arrays(key: Vector2i, arrays: Array) -> void:
	var x0 := key.x * CHUNK_CELLS
	var z0 := key.y * CHUNK_CELLS
	var width := mini(x0 + CHUNK_CELLS, data.size_m) - x0 + 1
	var rows := mini(z0 + CHUNK_CELLS, data.size_m) - z0 + 1
	arrays[Mesh.ARRAY_INDEX] = _chunk_indices(width, rows)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	(_chunks[key] as MeshInstance3D).mesh = mesh


## JUG-163: índices de una rejilla de `width` × `rows` vértices (los mismos para todos los trozos enteros).
var _index_cache: Dictionary = {}


func _chunk_indices(width: int, rows: int) -> PackedInt32Array:
	var key := Vector2i(width, rows)
	if _index_cache.has(key):
		return _index_cache[key]
	var indices := PackedInt32Array()
	indices.resize((width - 1) * (rows - 1) * 6)
	var n := 0
	for row in rows - 1:
		for column in width - 1:
			var a := row * width + column
			var b := a + 1
			var c := a + width
			var d := c + 1
			# Diagonal de b (1,0) a c (0,1), como la colisión y `MapData.height_at`; caras hacia arriba.
			indices[n] = a
			indices[n + 1] = b
			indices[n + 2] = c
			indices[n + 3] = b
			indices[n + 4] = d
			indices[n + 5] = c
			n += 6
	_index_cache[key] = indices
	return indices


## JUG-102: cambia las plantas que recortan el terreno (rehace colisión, recortes del dibujo y pasto).
func set_cutouts(list: Array[Dictionary]) -> void:
	# JUG-103: las mismas plantas (al acabar un trazo de pincel): la colisión ya está al día.
	if data != null and list == cutouts and _cut_cache.size() == list.size() and _collision.size() == data.heights.size():
		return
	# JUG-178 (D400): solo lo que cambió. Rehacer toda la colisión, todos los materiales y todo el pasto
	# costaba hasta 177 ms con 5 trincheras (cada tira derrumbada cambia la lista).
	if data != null and _collision.size() == data.heights.size() and _cut_cache.size() == cutouts.size():
		_set_cutouts_changed(list)
		return
	var touched := _cutout_area(cutouts)
	cutouts = list
	if grass != null:
		grass.cutouts = _grass_cutouts()
	if data == null:
		return
	_update_collision(Rect2i())
	_apply_chunk_materials()
	var now := _cutout_area(list)
	if touched.size == Vector2i.ZERO:
		touched = now
	elif now.size != Vector2i.ZERO:
		touched = touched.merge(now)
	if grass != null and grass.data != null and touched.size != Vector2i.ZERO:
		grass.refresh(touched)
	_emit_cutouts(touched)


## Cambia las plantas rehaciendo solo las que entran o salen y las vecinas: la colisión de su zona, el
## material de los trozos que tocan y el pasto de su zona.
func _set_cutouts_changed(list: Array[Dictionary]) -> void:
	var old := cutouts
	var old_cache := _cut_cache
	# Cada planta nueva que ya estaba conserva su caché (pozos y caras); las otras entran o salen.
	var unused := {}
	var by_key := {}
	for k in old.size():
		var key := old[k]
		if not by_key.has(key):
			by_key[key] = []
		(by_key[key] as Array).append(k)
		unused[k] = true
	var cache: Array[Dictionary] = []
	var changed: Array[Dictionary] = []
	for cut in list:
		var key := cut
		var reuse := -1
		if by_key.has(key) and not (by_key[key] as Array).is_empty():
			reuse = (by_key[key] as Array).pop_back()
		if reuse >= 0:
			unused.erase(reuse)
			cache.append(old_cache[reuse])
		else:
			cache.append({"rect": _cut_grid_rect(cut), "faces": PackedVector3Array()})
			changed.append(cut)
	for k: int in unused:
		changed.append(old[k])
		_drop_patch(old_cache[k])
	cutouts = list
	_cut_cache = cache
	if grass != null:
		grass.cutouts = _grass_cutouts()
	if changed.is_empty():
		return
	var rects: Array[Rect2i] = []
	for cut in changed:
		var rect := _cut_grid_rect(cut)
		if rect.size != Vector2i.ZERO:
			rects.append(rect)
	_update_collision_rects(rects)
	_apply_chunk_materials(changed)
	if grass != null and grass.data != null:
		grass.refresh_soon(rects)
	var touched := Rect2i()
	for rect in rects:
		touched = rect if touched.size == Vector2i.ZERO else touched.merge(rect)
	_emit_cutouts(touched)


func _emit_cutouts(area: Rect2i) -> void:
	if area.size == Vector2i.ZERO:
		return
	var from := data.vertex_position(area.position.x, area.position.y)
	cutouts_changed.emit(AABB(Vector3(from.x, 0.0, from.z), Vector3(area.size.x, 0.0, area.size.y) * MapData.CELL_M))


## Como `_update_collision(area)` con varias zonas a la vez (una sola forma de parches al final).
func _update_collision_rects(rects: Array[Rect2i]) -> void:
	var whole := Rect2i(0, 0, data.side(), data.side())
	# JUG-184: cada zona por separado (unirlas en una caja subía las teselas de entre medio).
	var dirty: Array[Rect2i] = []
	for rect in rects:
		var area := rect.intersection(whole)
		if area.size == Vector2i.ZERO:
			continue
		_copy_heights(area)
		dirty.append(area)
	var cuts: Array[int] = []
	var areas: Array[Rect2i] = []
	for k in cutouts.size():
		var cut_rect := _cut_cache[k]["rect"] as Rect2i
		var grown := cut_rect.grow(1)
		var touched := Rect2i()
		for rect in rects:
			if grown.intersects(rect):
				touched = rect if touched.size == Vector2i.ZERO else touched.merge(rect)
		if touched.size != Vector2i.ZERO:
			cuts.append(k)
			areas.append(touched)
			dirty.append(cut_rect)
	_rebuild_cuts(cuts, areas)
	var uploaded := {}
	for area in dirty:
		_upload_collision(area, uploaded)
	_sync_patches()


## JUG-118: zonas sin pasto además de las plantas (el parapeto de las trincheras). Solo rehace el pasto.
func set_grass_clear(list: Array[Dictionary]) -> void:
	if list == grass_clear:
		return
	var before := grass_clear
	grass_clear = list
	if grass == null:
		return
	grass.cutouts = _grass_cutouts()
	if grass.data == null:
		return
	# JUG-319: solo el pasto de las franjas que entran o salen (antes, la caja de todas las trincheras del mapa).
	var kept := {}
	for cut in before:
		kept[cut] = true
	var rects: Array[Rect2i] = []
	for cut in list:
		if kept.has(cut):
			kept.erase(cut)
		else:
			rects.append(_cut_grid_rect(cut))
	for cut: Dictionary in kept:
		rects.append(_cut_grid_rect(cut))
	grass.refresh_soon(rects)


func _grass_cutouts() -> Array[Dictionary]:
	var merged: Array[Dictionary] = cutouts.duplicate()
	merged.append_array(grass_clear)
	return merged


## ¿Cae (x, z) de `point` dentro de alguna planta de `list`?
static func in_cutout(list: Array[Dictionary], point: Vector3, margin: float = 0.0) -> bool:
	for cut in list:
		var local := cut_local(cut, point)
		var half: Vector2 = cut["half"]
		if absf(local.x) < half.x + margin and absf(local.y) < half.y + margin:
			return true
	return false


## (x, z) de `point` en el marco de la planta `cut`.
static func cut_local(cut: Dictionary, point: Vector3) -> Vector2:
	var center: Vector2 = cut["center"]
	var yaw: float = cut["yaw"]
	var d := Vector2(point.x - center.x, point.z - center.y)
	return Vector2(d.x * cos(yaw) - d.y * sin(yaw), d.x * sin(yaw) + d.y * cos(yaw))


## Vértices (rejilla) que puede tocar la lista de plantas.
func _cutout_area(list: Array[Dictionary]) -> Rect2i:
	var area := Rect2i()
	for cut in list:
		var rect := _cut_grid_rect(cut)
		if rect.size == Vector2i.ZERO:
			continue
		area = rect if area.size == Vector2i.ZERO else area.merge(rect)
	return area


func _cut_grid_rect(cut: Dictionary) -> Rect2i:
	var center: Vector2 = cut["center"]
	var half: Vector2 = cut["half"]
	var reach := half.length() + 1.0
	var low := data.grid_of(Vector3(center.x - reach, 0, center.y - reach))
	var high := data.grid_of(Vector3(center.x + reach, 0, center.y + reach))
	var from := Vector2i(floori(low.x), floori(low.y))
	return Rect2i(from, Vector2i(ceili(high.x), ceili(high.y)) - from + Vector2i.ONE).intersection(Rect2i(0, 0, data.side(), data.side()))


## Colisión: alturas con los pozos bajo las plantas y parches por fuera de las paredes. Con `area`
## (vértices que cambiaron), solo se rehacen esas alturas y las plantas que la tocan; sin ella
## (Rect2i vacío), todo (al cambiar las plantas o construir el terreno).
func _update_collision(area: Rect2i = Rect2i()) -> void:
	var full := area.size == Vector2i.ZERO or _collision.size() != data.heights.size() or _cut_cache.size() != cutouts.size()
	if full:
		_collision = data.heights.duplicate()
		for cache in _cut_cache:
			_drop_patch(cache)
		_cut_cache.clear()
		for k in cutouts.size():
			_cut_cache.append({"rect": _cut_grid_rect(cutouts[k])})
		var every: Array[int] = []
		var whole: Array[Rect2i] = []
		for k in cutouts.size():
			every.append(k)
			whole.append(Rect2i())
		_rebuild_cuts(every, whole)
		_upload_collision(Rect2i())
		_sync_patches()
		return
	# JUG-184: solo la zona cambiada y las plantas que la tocan; a la física, solo sus teselas.
	area = area.intersection(Rect2i(0, 0, data.side(), data.side()))
	if area.size == Vector2i.ZERO:
		return
	_copy_heights(area)
	var uploaded := {}
	var cuts: Array[int] = []
	var areas: Array[Rect2i] = []
	for k in cutouts.size():
		var cut_rect := _cut_cache[k]["rect"] as Rect2i
		if cut_rect.grow(1).intersects(area):
			cuts.append(k)
			areas.append(area)
	_rebuild_cuts(cuts, areas)
	_upload_collision(area, uploaded)
	for k in cuts:
		_upload_collision(_cut_cache[k]["rect"], uploaded)
	_sync_patches()


## JUG-184: copia a la colisión las alturas del mapa de la zona de vértices `area` (fila a fila).
func _copy_heights(area: Rect2i) -> void:
	var side := data.side()
	var width := area.size.x
	for iz in range(area.position.y, area.end.y):
		var start := iz * side + area.position.x
		for k in width:
			_collision[start + k] = data.heights[start + k]


## JUG-319: rehace varias plantas a la vez, repartidas en los hilos de trabajo (solo leen); los pozos se escriben aquí.
func _rebuild_cuts(cuts: Array[int], areas: Array[Rect2i]) -> void:
	if cuts.is_empty():
		return
	var pits: Array[PackedInt32Array] = []
	pits.resize(cuts.size())
	if cuts.size() == 1:
		pits[0] = _rebuild_cut(cuts[0], areas[0])
	else:
		var group := WorkerThreadPool.add_group_task(func(n: int) -> void: pits[n] = _rebuild_cut(cuts[n], areas[n]),
			cuts.size(), -1, true)
		WorkerThreadPool.wait_for_group_task_completion(group)
	var side := data.side()
	for list in pits:
		for index in list:
			_collision[index] = data.heights[index] - PIT_DEPTH - (PIT_STAGGER if (index % side + index / side) % 2 == 1 else 0.0)


## JUG-184: celdas por lado de cada tesela de colisión (una sola tesela si el lado no es múltiplo).
func collision_tile_cells() -> int:
	var tile := mini(COLLISION_TILE_CELLS, data.size_m)
	return tile if data.size_m % tile == 0 else data.size_m


## JUG-184: sube a la física las teselas que tocan la zona de vértices `area` (vacía: todas). Un vértice
## del borde entre dos teselas está en las dos.
func _upload_collision(area: Rect2i, done: Dictionary = {}) -> void:
	var tile := collision_tile_cells()
	var count := data.size_m / tile
	var from := Vector2i.ZERO
	var to := Vector2i(count - 1, count - 1)
	if area.size != Vector2i.ZERO:
		from = Vector2i(clampi((area.position.x - 1) / tile, 0, count - 1), clampi((area.position.y - 1) / tile, 0, count - 1))
		to = Vector2i(clampi((area.end.x - 1) / tile, 0, count - 1), clampi((area.end.y - 1) / tile, 0, count - 1))
	var side := data.side()
	var width := tile + 1
	for tz in range(from.y, to.y + 1):
		for tx in range(from.x, to.x + 1):
			# `done`: teselas ya subidas en esta misma tanda (varias zonas).
			if done.has(tz * count + tx):
				continue
			done[tz * count + tx] = true
			var values := PackedFloat32Array()
			for row in width:
				var start := (tz * tile + row) * side + tx * tile
				values.append_array(_collision.slice(start, start + width))
			_tiles[tz * count + tx].map_data = values


## Pozo y parche de la planta `k`: baja en `_collision` los vértices de dentro y rehace las caras del
## parche de las celdas que tocan el pozo, recortadas solo contra las plantas cercanas.
## JUG-187: plantas rehechas solo en parte (_rebuild_cut con `changed`), para pruebas y medidas.
var partial_cut_rebuilds: int = 0


## Rehace las caras de la planta `k` en su caché y devuelve los vértices de sus pozos. Se puede llamar desde un hilo (cada
## uno, otra planta).
func _rebuild_cut(k: int, changed: Rect2i = Rect2i()) -> PackedInt32Array:
	var pits := PackedInt32Array()
	var cut := cutouts[k]
	var rect: Rect2i = _cut_cache[k]["rect"]
	var half: Vector2 = cut["half"]
	# JUG-178 (D400): las plantas que pueden tocar alguna celda, una vez (antes, todas las del mapa por celda).
	var candidates: Array[int] = []
	var near_cuts: Array[Dictionary] = []
	var reach := rect.grow(2)
	for j in cutouts.size():
		if (_cut_cache[j]["rect"] as Rect2i).grow(1).intersects(reach):
			candidates.append(j)
			near_cuts.append(cutouts[j])
	# JUG-187: con `changed` (vértices cuya altura cambió, p. ej. un cráter al lado) y las mismas plantas
	# vecinas que la última vez, solo se rehacen los pozos de esos vértices y las caras de las celdas que los
	# usan; las demás celdas guardan sus caras y todo se une en el mismo orden: el resultado es idéntico.
	var entry: Dictionary = _cut_cache[k]
	var partial: bool = changed.size != Vector2i.ZERO and entry.has("cells") and entry.get("near", []) == near_cuts
	if partial:
		partial_cut_rebuilds += 1
	var cells := {}
	var vertices := rect.intersection(changed.grow(1)) if partial else rect
	for iz in range(vertices.position.y, vertices.end.y):
		for ix in range(vertices.position.x, vertices.end.x):
			var local := cut_local(cut, data.vertex_position(ix, iz))
			if absf(local.x) < half.x - CUT_EDGE and absf(local.y) < half.y - CUT_EDGE:
				var index := data.index_of(ix, iz)
				pits.append(index)
				if partial:
					continue
				for dz in [-1, 0]:
					for dx in [-1, 0]:
						var cell := Vector2i(ix + dx, iz + dz)
						if cell.x >= 0 and cell.y >= 0 and cell.x < data.size_m and cell.y < data.size_m:
							cells[cell] = true
	var order: Array[Vector2i] = []
	var pieces_of: Array[PackedVector3Array] = []
	if partial:
		order = entry["cells"]
		pieces_of = entry["cell_faces"]
	else:
		for cell: Vector2i in cells:
			order.append(cell)
		pieces_of.resize(order.size())
	var faces := PackedVector3Array()
	for n in order.size():
		var cell := order[n]
		if partial and not Rect2i(cell, Vector2i(2, 2)).intersects(changed):
			faces.append_array(pieces_of[n])
			continue
		var cell_faces := _cell_faces(cell, candidates)
		pieces_of[n] = cell_faces
		faces.append_array(cell_faces)
	entry["cells"] = order
	entry["cell_faces"] = pieces_of
	entry["near"] = near_cuts
	entry["faces"] = faces
	entry["fresh"] = true
	return pits


## Caras de la celda `cell` fuera de las plantas que la tocan (de `candidates`).
func _cell_faces(cell: Vector2i, candidates: Array[int]) -> PackedVector3Array:
	var faces := PackedVector3Array()
	# Plantas que tocan la celda (casi siempre solo esta): por su forma girada, no por su caja (la de un
	# tramo largo y diagonal abarca mucho más y cada una de más cuesta una prueba por triángulo).
	var near: Array[Dictionary] = []
	var middle := data.vertex_position(cell.x, cell.y) + Vector3(MapData.CELL_M, 0, MapData.CELL_M) * 0.5
	for j in candidates:
		var other := cutouts[j]
		var local := cut_local(other, middle)
		var other_half: Vector2 = other["half"]
		if absf(local.x) < other_half.x + MapData.CELL_M and absf(local.y) < other_half.y + MapData.CELL_M:
			near.append(other)
	var a := data.vertex_position(cell.x, cell.y)
	var b := data.vertex_position(cell.x + 1, cell.y)
	var c := data.vertex_position(cell.x, cell.y + 1)
	var d := data.vertex_position(cell.x + 1, cell.y + 1)
	for triangle: Array in [[a, b, c], [b, d, c]]:
		var pieces: Array = [triangle]
		for other in near:
			var outside: Array = []
			for piece: Array in pieces:
				# Del todo fuera de esta planta: queda igual; del todo dentro: se va (sin recortar).
				match _side_of(other, piece):
					1:
						outside.append(piece)
					-1:
						pass
					_:
						outside.append_array(_outside_of(other, piece))
			pieces = outside
			if pieces.is_empty():
				break
		for piece: Array in pieces:
			_append_fan(faces, piece)
	return faces


## 1 si el polígono convexo queda del todo fuera de la planta (todos sus puntos más allá del mismo lado),
## -1 si queda del todo dentro, 0 si la cruza.
static func _side_of(cut: Dictionary, polygon: Array) -> int:
	var half: Vector2 = cut["half"]
	var center: Vector2 = cut["center"]
	var yaw: float = cut["yaw"]
	var cs := cos(yaw)
	var sn := sin(yaw)
	var all_inside := true
	var beyond := [true, true, true, true]
	for point: Vector3 in polygon:
		var dx := point.x - center.x
		var dz := point.z - center.y
		var lx := dx * cs - dz * sn
		var lz := dx * sn + dz * cs
		if absf(lx) >= half.x or absf(lz) >= half.y:
			all_inside = false
		if lx < half.x:
			beyond[0] = false
		if lx > -half.x:
			beyond[1] = false
		if lz < half.y:
			beyond[2] = false
		if lz > -half.y:
			beyond[3] = false
	if beyond[0] or beyond[1] or beyond[2] or beyond[3]:
		return 1
	return -1 if all_inside else 0


## JUG-319: un parche por planta (antes, una sola forma con las caras de todas: cada cambio las volvía a subir).
func _sync_patches() -> void:
	for entry in _cut_cache:
		if not bool(entry.get("fresh", false)):
			continue
		entry["fresh"] = false
		var faces: PackedVector3Array = entry["faces"]
		if faces.is_empty():
			_drop_patch(entry)
			continue
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var collider: CollisionShape3D = entry.get("patch")
		if collider == null:
			collider = CollisionShape3D.new()
			collider.shape = shape
			_patches.add_child(collider)
			entry["patch"] = collider
		else:
			collider.shape = shape


func _drop_patch(entry: Dictionary) -> void:
	var collider: CollisionShape3D = entry.get("patch")
	entry.erase("patch")
	if collider != null and is_instance_valid(collider):
		_patches.remove_child(collider)
		collider.queue_free()


## Trozo de malla que contiene (x, z) de `point` (null fuera del mapa).
func chunk_at(point: Vector3) -> MeshInstance3D:
	var grid := data.grid_of(point)
	return _chunks.get(Vector2i(floori(grid.x) / CHUNK_CELLS, floori(grid.y) / CHUNK_CELLS))


## Caras de los parches (para las pruebas).
func patch_faces() -> PackedVector3Array:
	var faces := PackedVector3Array()
	for child in _patches.get_children():
		faces.append_array(((child as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces())
	return faces


## Alturas de la colisión (con los pozos; para las pruebas).
func collision_heights() -> PackedFloat32Array:
	return _collision


## Partes del polígono `polygon` (puntos del mundo) fuera de la planta `cut`: una por lado (fuera de
## ese lado y dentro de los anteriores, para que no se solapen).
static func _outside_of(cut: Dictionary, polygon: Array) -> Array:
	# JUG-178 (D400): se pasa el polígono una vez al marco de la planta (giro y traslado: interpolar allí es
	# lo mismo que en el mundo) y se recorta contra la caja con comparaciones; antes cada lado volvía a
	# girar cada punto (~50 µs por triángulo).
	var half: Vector2 = cut["half"]
	var center: Vector2 = cut["center"]
	var yaw: float = cut["yaw"]
	var cs := cos(yaw)
	var sn := sin(yaw)
	var local: Array = []
	for point: Vector3 in polygon:
		var dx := point.x - center.x
		var dz := point.z - center.y
		local.append(Vector3(dx * cs - dz * sn, point.y, dx * sn + dz * cs))
	var result: Array = []
	# Lados: (eje local: 0 = x, 2 = z; signo; medio tamaño).
	var sides: Array = [[0, 1.0, half.x], [0, -1.0, half.x], [2, 1.0, half.y], [2, -1.0, half.y]]
	for k in sides.size():
		var piece: Array = _clip_local(local, sides[k], true)
		for j in k:
			if piece.size() < 3:
				break
			piece = _clip_local(piece, sides[j], false)
		if piece.size() >= 3:
			var world: Array = []
			for q: Vector3 in piece:
				world.append(Vector3(center.x + q.x * cs + q.z * sn, q.y, center.y - q.x * sn + q.z * cs))
			result.append(world)
	return result


## Sutherland–Hodgman en el marco de la planta con el semiplano del lado `side`: `beyond` = la parte de fuera
## (coordenada · signo ≥ medio tamaño); si no, la de dentro.
static func _clip_local(polygon: Array, side: Array, beyond: bool) -> Array:
	var axis: int = side[0]
	var sign_value: float = side[1]
	var limit: float = side[2]
	var count := polygon.size()
	var values := PackedFloat32Array()
	values.resize(count)
	for i in count:
		var point: Vector3 = polygon[i]
		var distance := point[axis] * sign_value - limit
		values[i] = distance if beyond else -distance
	var result: Array = []
	for i in count:
		var j := (i + 1) % count
		var current: Vector3 = polygon[i]
		if values[i] >= 0.0:
			result.append(current)
		if (values[i] >= 0.0) != (values[j] >= 0.0):
			result.append(current.lerp(polygon[j], values[i] / (values[i] - values[j])))
	return result


## Triángulos en abanico de un polígono convexo, de cara hacia arriba como la malla del terreno.
static func _append_fan(faces: PackedVector3Array, polygon: Array) -> void:
	var a: Vector3 = polygon[0]
	for i in range(1, polygon.size() - 1):
		var b: Vector3 = polygon[i]
		var c: Vector3 = polygon[i + 1]
		if (b - a).cross(c - a).length_squared() < 1e-8:
			continue
		if (b - a).cross(c - a).y > 0.0:
			faces.append_array(PackedVector3Array([a, c, b]))
		else:
			faces.append_array(PackedVector3Array([a, b, c]))


## Material de cada trozo: el común, con los recortes de las plantas que lo tocan.
## Con `only_near` (JUG-178), solo los trozos que tocan alguna de esas plantas (las que entraron o salieron).
func _apply_chunk_materials(only_near: Array[Dictionary] = []) -> void:
	if _material == null:
		return
	for key: Vector2i in _chunks:
		var chunk := _chunks[key] as MeshInstance3D
		var corner := data.vertex_position(key.x * CHUNK_CELLS, key.y * CHUNK_CELLS)
		var bounds := Rect2(corner.x, corner.z, CHUNK_CELLS * MapData.CELL_M, CHUNK_CELLS * MapData.CELL_M)
		if not only_near.is_empty():
			var touches := false
			var hard := false
			for cut in only_near:
				if bounds.grow((cut["half"] as Vector2).length()).has_point(cut["center"]):
					touches = true
					hard = hard or not bool(cut.get("soft", false))
			if not touches:
				continue
			# JUG-319: solo cambiaron recortes de trincheras y el trozo ya tiene su máscara: se actualiza la máscara.
			if not hard and _masks.has(key):
				_update_mask(key, bounds, only_near)
				continue
		var rects: Array[Vector4] = []
		var dirs: Array[Vector2] = []
		var masked := false
		for cut in cutouts:
			var center: Vector2 = cut["center"]
			var half: Vector2 = cut["half"]
			if not bounds.grow(half.length()).has_point(center):
				continue
			if bool(cut.get("soft", false)):
				masked = true
				continue
			if rects.size() == MAX_CUTS_PER_CHUNK:
				if not _warned_cuts:
					_warned_cuts = true
					push_warning("MapTerrain: más de %d recortes en un trozo de terreno; los demás no se recortan." % MAX_CUTS_PER_CHUNK)
				continue
			rects.append(Vector4(center.x, center.y, half.x, half.y))
			dirs.append(Vector2(cos(float(cut["yaw"])), sin(float(cut["yaw"]))))
		if not masked:
			_masks.erase(key)
		if rects.is_empty() and not masked:
			chunk.material_override = _material
			continue
		var material := _material.duplicate() as ShaderMaterial
		if masked:
			if not _masks.has(key):
				_masks[key] = TerrainCutMask.new(bounds.position, bounds.size.x)
				_update_mask(key, bounds, cutouts)
			else:
				_update_mask(key, bounds, only_near if not only_near.is_empty() else cutouts)
			var mask: TerrainCutMask = _masks[key]
			material.set_shader_parameter("has_cut_mask", true)
			material.set_shader_parameter("cut_mask", mask.texture)
			material.set_shader_parameter("cut_mask_rect", mask.rect())
		material.set_shader_parameter("cut_count", rects.size())
		while rects.size() < MAX_CUTS_PER_CHUNK:
			rects.append(Vector4.ZERO)
			dirs.append(Vector2.ZERO)
		material.set_shader_parameter("cut_rect", rects)
		material.set_shader_parameter("cut_dir", dirs)
		chunk.material_override = material
	if only_near.is_empty():
		_skin = null
		materials_changed.emit()


## JUG-319: trozo -> TerrainCutMask (los que tienen trincheras).
var _masks: Dictionary = {}


func _update_mask(key: Vector2i, bounds: Rect2, changed: Array[Dictionary]) -> void:
	var near: Array[Dictionary] = []
	for cut in cutouts:
		if bool(cut.get("soft", false)) and bounds.grow((cut["half"] as Vector2).length() + TerrainCutMask.RANGE).has_point(cut["center"]):
			near.append(cut)
	(_masks[key] as TerrainCutMask).update(changed, near)


## Rehace el material si cambiaron las capas de suelo. true si hay que rehacer los colores de todos los
## trozos: JUG-184, solo al pasar de no tener capas a tenerlas o al revés (el color de vértice pasa de la
## pendiente a los pesos). Añadir otra capa no cambia los pesos que ya había: antes se recoloreaba todo el
## mapa (24 s en uno de 2048 m al pintar con una textura nueva).
func _update_material() -> bool:
	var key := ",".join(data.ground_layers) + "@" + str(data.ground_angles)
	if key == _layers_key:
		return false
	var was_layered := _layers_key != "-" and not _layers_key.begins_with("@")
	var first := _layers_key == "-"
	_layers_key = key
	var recolor := first or was_layered != (not data.ground_layers.is_empty())
	if data.ground_layers.is_empty():
		# JUG-102: también sin capas es el shader (por los recortes); el color va en el vértice.
		var plain := ShaderMaterial.new()
		plain.shader = LAYER_SHADER
		plain.set_shader_parameter("layered", false)
		_material = plain
	else:
		var layered := ShaderMaterial.new()
		layered.shader = LAYER_SHADER
		layered.set_shader_parameter("layered", true)
		layered.set_shader_parameter("tile_m", GROUND_TILE_M)
		# JUG-144: tamaño de repetición de cada capa (los procedurales traen el suyo) y su giro.
		var tiles := Vector4.ONE * GROUND_TILE_M
		var angles := Vector4.ZERO
		var breakup := Vector4.ONE
		var relief := Vector4.ZERO
		var mud := Vector4.ZERO
		var lawn := Vector4.ZERO
		for k in MapData.MAX_GROUND_LAYERS:
			var entry := TextureLibrary.get_entry(data.ground_layers[k]) if k < data.ground_layers.size() else null
			if entry == null:
				continue
			if entry.tile_m > 0.0:
				tiles[k] = entry.tile_m
			angles[k] = deg_to_rad(data.ground_angle(k))
			breakup[k] = 0.0 if entry.regular else 1.0
			relief[k] = relief_of(entry)
			mud[k] = RutPatches.mud_of(entry)
			lawn[k] = float(MapGrass.LAWN_CATEGORIES.get(entry.category, 0.0))
			layered.set_shader_parameter("albedo%d" % k, load(entry.albedo_path))
			if not entry.normal_path.is_empty():
				layered.set_shader_parameter("normal%d" % k, load(entry.normal_path))
			if not entry.roughness_path.is_empty():
				layered.set_shader_parameter("rough%d" % k, load(entry.roughness_path))
		layered.set_shader_parameter("layer_tile", tiles)
		layered.set_shader_parameter("layer_angle", angles)
		layered.set_shader_parameter("layer_breakup", breakup)
		layered.set_shader_parameter("layer_relief", relief)
		layered.set_shader_parameter("layer_mud", mud)
		layered.set_shader_parameter("layer_lawn", lawn)
		_material = layered
	_material.set_shader_parameter("relief_map", RELIEF_MAP)
	_apply_soil(_material)
	_apply_scorch(_material)
	_apply_marks(_material)
	_apply_fine(_material)
	_apply_chunk_materials()
	return recolor


## JUG-265: microrrelieve de cada categoría de suelo (terrain_layers.gdshader `layer_relief`): lo blando con grumos y
## terrones; el asfalto, el hormigón y las paredes, lisos (0). Una categoría desconocida (de un addon), como tierra.
const RELIEF_BY_CATEGORY: Dictionary = {
	"grass": 0.8, "dry_grass": 0.9, "dirt": 1.0, "mud": 0.85, "ploughed_field": 1.4, "gravel": 0.55,
	"asphalt": 0.0, "concrete": 0.0, "wall": 0.0, "brick-block": 0.0,
}
## JUG-265: terrones y grano que se repiten cada 4 m (tools/generate_relief.gd).
const RELIEF_MAP: Texture2D = preload("res://assets/terrain_relief/relief_detail.png")
## Texturas que se apartan de su categoría (el camino de tierra está apisonado).
const RELIEF_BY_TEXTURE: Dictionary = {"proc_dirt_road": 0.5}
static func relief_of(entry: TextureLibrary.Entry) -> float:
	if RELIEF_BY_TEXTURE.has(entry.texture_id):
		return float(RELIEF_BY_TEXTURE[entry.texture_id])
	return float(RELIEF_BY_CATEGORY.get(entry.category, 1.0))


## JUG-105: máscara de cráteres que lee el shader del suelo (CraterService la pinta). `rect` en
## metros (esquina x, z y tamaño). La textura se comparte entre los materiales de todos los trozos.
func set_scorch_map(texture: Texture2D, rect: Rect2) -> void:
	_scorch_map = texture
	_scorch_rect = rect
	if grass != null:
		grass.set_scorch_map(texture, rect)
	_apply_scorch(_material)
	_apply_chunk_materials()


## JUG-266: máscara de huellas (GroundMarks); null la quita.
func set_marks(tiles: Texture2DArray, index: Texture2D, rect: Vector4) -> void:
	_marks_tiles = tiles
	_marks_index = index
	_marks_rect = rect
	_apply_marks(_material)
	_apply_chunk_materials()
	if grass != null:
		grass.set_marks(tiles, index, rect)


func _apply_marks(material: Material) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	shader_material.set_shader_parameter("has_marks", _marks_tiles != null)
	if _marks_tiles != null:
		shader_material.set_shader_parameter("marks_tiles", _marks_tiles)
		shader_material.set_shader_parameter("marks_index", _marks_index)
		shader_material.set_shader_parameter("marks_rect", _marks_rect)


## JUG-272: celdas de barro que dibuja RutPatches con relieve (null: ninguna).
func set_fine(index: Texture2D, cells: Texture2DArray, heights: Texture2DArray, weights: Texture2DArray, rect: Vector4) -> void:
	_fine_textures = [index, cells, heights, weights]
	_fine_rect = rect
	_apply_fine(_material)
	_apply_chunk_materials()


func _apply_fine(material: Material) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	shader_material.set_shader_parameter("has_fine", _fine_textures[0] != null)
	if _fine_textures[0] != null:
		shader_material.set_shader_parameter("fine_index", _fine_textures[0])
		shader_material.set_shader_parameter("fine_cells", _fine_textures[1])
		shader_material.set_shader_parameter("fine_heights", _fine_textures[2])
		shader_material.set_shader_parameter("fine_weights", _fine_textures[3])
		shader_material.set_shader_parameter("fine_rect", _fine_rect)


## JUG-308: el material del suelo para tierra que no es del terreno (TerrainSkin): el mismo dibujo por posición, sin los
## recortes de las plantas ni el relieve fino.
func skin_material() -> ShaderMaterial:
	if _skin == null and _material != null:
		_skin = _material.duplicate() as ShaderMaterial
		_skin.set_shader_parameter("has_fine", false)
		# En lo empinado los terrones proyectados desde arriba se estiran: menos relieve.
		_skin.set_shader_parameter("relief_scale", 0.35)
	return _skin


## El material del suelo para la rejilla fina de RutPatches.
func fine_material() -> ShaderMaterial:
	var material := _material.duplicate() as ShaderMaterial
	material.set_shader_parameter("fine_patch", true)
	return material


## JUG-118: la tierra removida de los cráteres lleva la textura de barro de la biblioteca (la primera de
## la categoría CRATER_SOIL_CATEGORY); sin ninguna, el shader usa su color de tierra.
func _apply_soil(material: Material) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	var entry := TextureLibrary.get_entry(TextureLibrary.first_downloaded(CRATER_SOIL_CATEGORY))
	shader_material.set_shader_parameter("has_mud", entry != null)
	if entry == null:
		return
	shader_material.set_shader_parameter("mud_albedo", load(entry.albedo_path))
	shader_material.set_shader_parameter("mud_tile_m", CRATER_SOIL_TILE_M)
	if not entry.normal_path.is_empty():
		shader_material.set_shader_parameter("mud_normal", load(entry.normal_path))
		shader_material.set_shader_parameter("has_mud_normal", true)
	if not entry.roughness_path.is_empty():
		shader_material.set_shader_parameter("mud_rough", load(entry.roughness_path))


func _apply_scorch(material: Material) -> void:
	var shader_material := material as ShaderMaterial
	if shader_material == null or _scorch_map == null:
		return
	shader_material.set_shader_parameter("has_scorch", true)
	shader_material.set_shader_parameter("scorch_map", _scorch_map)
	shader_material.set_shader_parameter("scorch_rect",
		Vector4(_scorch_rect.position.x, _scorch_rect.position.y, _scorch_rect.size.x, _scorch_rect.size.y))


## JUG-146: máscara de cráteres (null si todavía no hay) y su rectángulo, para los caminos.
func scorch_map() -> Texture2D:
	return _scorch_map


func scorch_rect() -> Rect2:
	return _scorch_rect


## Material del terreno (para las pruebas).
func terrain_material() -> Material:
	return _material


## Punto del terreno bajo un rayo de cámara (INF si no toca el terreno). Usa las alturas, no la
## física: sirve también en el editor sin esperar a un paso de física.
## JUG-325 (D639): el rayo se recorta a la caja del mapa y salta los trozos que pasa por encima de su punto más alto;
## solo cerca del suelo avanza de a medio metro (antes, desde la cámara: hasta 5 ms por llamada desde lejos, y a más de
## 2000 m no tocaba nada).
func ray_hit(origin: Vector3, direction: Vector3, max_distance: float = 20000.0) -> Vector3:
	if data == null:
		return Vector3.INF
	var half := data.half_size()
	var enter := 0.0
	var leave := max_distance
	for axis: int in [0, 2]:
		if absf(direction[axis]) < 0.000001:
			if absf(origin[axis]) > half:
				return Vector3.INF
			continue
		var t0 := (-half - origin[axis]) / direction[axis]
		var t1 := (half - origin[axis]) / direction[axis]
		enter = maxf(enter, minf(t0, t1))
		leave = minf(leave, maxf(t0, t1))
	var step := MapData.CELL_M * 0.5
	var chunk_m := CHUNK_CELLS * MapData.CELL_M
	var last := ceili(float(data.size_m) / CHUNK_CELLS) - 1
	# Se miran los puntos a un número entero de pasos de la cámara (los mismos, se salte lo que se salte).
	var n := ceili(enter / step)
	while n * step <= leave:
		var travelled := n * step
		var at := origin + direction * travelled
		var key := Vector2i(clampi(floori((at.x + half) / chunk_m), 0, last), clampi(floori((at.z + half) / chunk_m), 0, last))
		# Hasta dónde sigue el rayo dentro de este trozo.
		var exit := leave
		for axis: int in [0, 2]:
			if absf(direction[axis]) < 0.000001:
				continue
			var cell := key.x if axis == 0 else key.y
			var edge := (cell + (1 if direction[axis] > 0.0 else 0)) * chunk_m - half
			exit = minf(exit, (edge - origin[axis]) / direction[axis])
		exit = maxf(exit, travelled)
		var top := _top_of(key)
		if minf(at.y, origin.y + direction.y * exit) <= top:
			if at.y > top:
				n = maxi(n, ceili((top - origin.y) / direction.y / step))
			while n * step <= exit:
				var point := origin + direction * (n * step)
				if point.y <= data.height_at(point):
					# Afinar entre el punto anterior y este.
					var low := origin + direction * (maxi(n - 1, 0) * step)
					var high := point
					for i in 12:
						var middle := (low + high) * 0.5
						if middle.y <= data.height_at(middle):
							high = middle
						else:
							low = middle
					return data.on_ground(high)
				n += 1
		n = maxi(n, floori(exit / step) + 1)
	return Vector3.INF


## JUG-325: altura del vértice más alto de cada trozo (se calcula la primera vez que un rayo pasa por él).
var _tops: Dictionary[Vector2i, float] = {}


func _top_of(key: Vector2i) -> float:
	if _tops.has(key):
		return _tops[key]
	var top := -INF
	var x0 := key.x * CHUNK_CELLS
	var x1 := mini(x0 + CHUNK_CELLS, data.size_m)
	for iz in range(key.y * CHUNK_CELLS, mini(key.y * CHUNK_CELLS + CHUNK_CELLS, data.size_m) + 1):
		var row := iz * data.side()
		for k in range(row + x0, row + x1 + 1):
			top = maxf(top, data.heights[k])
	_tops[key] = top
	return top


func _forget_tops(area: Rect2i) -> void:
	for cz in range(floori((area.position.y - 1.0) / CHUNK_CELLS), area.end.y / CHUNK_CELLS + 1):
		for cx in range(floori((area.position.x - 1.0) / CHUNK_CELLS), area.end.x / CHUNK_CELLS + 1):
			_tops.erase(Vector2i(cx, cz))

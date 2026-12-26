class_name MapGrass
extends Node3D

## WB-4, segunda parte (JUG-098, D287): pasto alto de un mapa, solo visual. Lee la densidad por
## vértice de `MapData.grass_density` (no la escribe) y pone matas de briznas con un MultiMesh por
## trozo de CHUNK_CELLS × CHUNK_CELLS celdas, para rehacer solo lo que toca un pincel.
## - Cada celda de 1 m² recibe hasta MAX_CLUMPS_PER_CELL matas según la densidad media de sus
##   cuatro vértices; su posición, giro y tamaño salen de un hash de la celda (siempre igual).
## - Se dibuja hasta VISIBLE_DISTANCE de la cámara, sin sombras.
## - No da cobertura ni ocultación todavía (la percepción no lo lee).
## JUG-276: manchón de césped de 1,2 m con matas reales de Poly Haven (tools/vegetation_bake.py), acostado en la cuesta.

const CHUNK_CELLS: int = 32
const MAX_CLUMPS_PER_CELL: int = 5
const VISIBLE_DISTANCE: float = 140.0
const CLUMP: ArrayMesh = preload("res://assets/vegetation/game/grass_tall.res")
const CARDS: Texture2D = preload("res://assets/vegetation/game/grass_tall_atlas.png")
const SHADER: Shader = preload("res://game/maps/grass.gdshader")
## JUG-267: puntos de pasto doblado que lee el shader (MAX_TRAIL de grass.gdshader).
const TRAIL_MAX: int = 48

var data: MapData
## JUG-102 (D291): plantas de edificio (MapTerrain.cutouts); dentro no crece.
var cutouts: Array[Dictionary] = []
var _chunks: Dictionary = {}
## Trozo -> posiciones de sus matas (el servidor de dibujo sin pantalla no las devuelve).
var _positions: Dictionary = {}
var _material: ShaderMaterial
## JUG-267: máscara de GroundMarks (pasto aplastado), como en el terreno.
var _marks: Array = [null, null, Vector4.ZERO]


## JUG-276: el material de este pasto (VegetationBlast le pasa la onda).
func material() -> ShaderMaterial:
	return _material


## Material de las matas (también las de los caminos).
static func make_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("cards", CARDS)
	return material


func build(map: MapData) -> void:
	data = map
	for child in get_children():
		child.queue_free()
	_chunks.clear()
	_positions.clear()
	if _material == null:
		_material = make_material()
		_apply_marks()
	# JUG-184: las matas de todos los trozos se calculan en los hilos de trabajo (solo leen el mapa).
	var chunks := ceili(float(data.size_m) / CHUNK_CELLS)
	var results: Array = []
	results.resize(chunks * chunks)
	var mutex := Mutex.new()
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		var result := _chunk_data(i % chunks, i / chunks)
		mutex.lock()
		results[i] = result
		mutex.unlock(), chunks * chunks, -1, true, "MapGrass chunks")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i in results.size():
		_apply_chunk(Vector2i(i % chunks, i / chunks), results[i])


## JUG-267: máscara de pasto aplastado (GroundMarks); null la quita.
func set_marks(tiles: Texture2DArray, index: Texture2D, rect: Vector4) -> void:
	_marks = [tiles, index, rect]
	_apply_marks()


## JUG-267: matas dobladas por los soldados (GrassTrample): (x, z, radio, fuerza), hasta TRAIL_MAX.
func set_trail(points: PackedVector4Array) -> void:
	if _material == null:
		return
	var count := mini(points.size(), TRAIL_MAX)
	var padded := points.slice(0, count)
	padded.resize(TRAIL_MAX)
	_material.set_shader_parameter("trail_count", count)
	_material.set_shader_parameter("trail", padded)


func _apply_marks() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("has_marks", _marks[0] != null)
	if _marks[0] != null:
		_material.set_shader_parameter("marks_tiles", _marks[0])
		_material.set_shader_parameter("marks_index", _marks[1])
		_material.set_shader_parameter("marks_rect", _marks[2])


## Rehace los trozos que tocan la zona de vértices `area`.
func refresh(area: Rect2i) -> void:
	if data == null or area.size == Vector2i.ZERO:
		return
	var from := Vector2i(maxi(0, (area.position.x - 1) / CHUNK_CELLS), maxi(0, (area.position.y - 1) / CHUNK_CELLS))
	var last := ceili(float(data.size_m) / CHUNK_CELLS) - 1
	var to := Vector2i(mini(last, area.end.x / CHUNK_CELLS), mini(last, area.end.y / CHUNK_CELLS))
	for cz in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			_build_chunk(cx, cz)


## Matas en total (para las pruebas).
func clump_count() -> int:
	var total := 0
	for points: PackedVector3Array in _positions.values():
		total += points.size()
	return total


## Dónde está cada mata (para las pruebas).
func clump_positions() -> PackedVector3Array:
	var all := PackedVector3Array()
	for points: PackedVector3Array in _positions.values():
		all.append_array(points)
	return all


func _build_chunk(cx: int, cz: int) -> void:
	_apply_chunk(Vector2i(cx, cz), _chunk_data(cx, cz))


## JUG-184: las matas de un trozo: {"buffer": datos de la MultiMesh (12 floats de transformación y 4 de
## color por mata), "points": dónde está cada una}. Solo lee el mapa: se puede llamar desde un hilo.
func _chunk_data(cx: int, cz: int) -> Dictionary:
	var buffer := PackedFloat32Array()
	var points := PackedVector3Array()
	# JUG-184: todo lo del mapa en variables locales: leer `data.…` en cada celda desde varios hilos los
	# frenaba (en paralelo tardaba más que de a uno).
	var grass := data.grass_density
	var heights := data.heights
	var cuts := cutouts
	var size := data.size_m
	var side := size + 1
	var half := size * MapData.CELL_M * 0.5
	if not grass.is_empty():
		for iz in range(cz * CHUNK_CELLS, mini((cz + 1) * CHUNK_CELLS, size)):
			for ix in range(cx * CHUNK_CELLS, mini((cx + 1) * CHUNK_CELLS, size)):
				var k0 := iz * side + ix
				var density := (grass[k0] + grass[k0 + 1] + grass[k0 + side] + grass[k0 + side + 1]) / (4.0 * 255.0)
				var count := roundi(density * MAX_CLUMPS_PER_CELL)
				if count == 0:
					continue
				# JUG-184: azar propio por celda (crear un RandomNumberGenerator por celda bloqueaba los hilos).
				var state: int = hash(Vector2i(ix, iz)) * 2654435761 + 1
				var corner := Vector3(ix * MapData.CELL_M - half, 0.0, iz * MapData.CELL_M - half)
				for k in count:
					state = state * 6364136223846793005 + 1442695040888963407
					var rx := float((state >> 33) & 0x7FFFFFFF) / 2147483648.0
					state = state * 6364136223846793005 + 1442695040888963407
					var rz := float((state >> 33) & 0x7FFFFFFF) / 2147483648.0
					var point := Vector3(corner.x + rx * MapData.CELL_M, 0.0, corner.z + rz * MapData.CELL_M)
					state = state * 6364136223846793005 + 1442695040888963407
					var r_size := float((state >> 33) & 0x7FFFFFFF) / 2147483648.0
					state = state * 6364136223846793005 + 1442695040888963407
					var r_yaw := float((state >> 33) & 0x7FFFFFFF) / 2147483648.0
					state = state * 6364136223846793005 + 1442695040888963407
					var r_tall := float((state >> 33) & 0x7FFFFFFF) / 2147483648.0
					state = state * 6364136223846793005 + 1442695040888963407
					var r_shade := float((state >> 33) & 0x7FFFFFFF) / 2147483648.0
					if not cuts.is_empty() and MapTerrain.in_cutout(cuts, point):
						continue
					# Como MapData.height_at (la diagonal de la celda, de (1,0) a (0,1)).
					var h00 := heights[k0]
					var h10 := heights[k0 + 1]
					var h01 := heights[k0 + side]
					var h11 := heights[k0 + side + 1]
					point.y = h00 + (h10 - h00) * rx + (h01 - h00) * rz if rx + rz <= 1.0 						else h11 + (h01 - h11) * (1.0 - rx) + (h10 - h11) * (1.0 - rz)
					var scale := lerpf(0.6, 1.0, density) * lerpf(0.8, 1.25, r_size)
					var basis := Basis(Vector3.UP, r_yaw * TAU).scaled(Vector3(scale, scale * lerpf(0.85, 1.2, r_tall), scale))
					var shade := 1.0 - lerpf(0.0, 0.25, r_shade)
					# JUG-276: el manchón sigue la cuesta (cada columna sube lo que sube el terreno).
					var slope_x := (h10 - h00 + h11 - h01) * 0.5
					var slope_z := (h01 - h00 + h11 - h10) * 0.5
					basis.x.y += slope_x * basis.x.x + slope_z * basis.x.z
					basis.z.y += slope_x * basis.z.x + slope_z * basis.z.z
					# Orden de MultiMesh.buffer: filas de la base con el origen al final de cada una, y el color.
					var n := buffer.size()
					buffer.resize(n + 16)
					buffer[n] = basis.x.x
					buffer[n + 1] = basis.y.x
					buffer[n + 2] = basis.z.x
					buffer[n + 3] = point.x
					buffer[n + 4] = basis.x.y
					buffer[n + 5] = basis.y.y
					buffer[n + 6] = basis.z.y
					buffer[n + 7] = point.y
					buffer[n + 8] = basis.x.z
					buffer[n + 9] = basis.y.z
					buffer[n + 10] = basis.z.z
					buffer[n + 11] = point.z
					buffer[n + 12] = shade
					buffer[n + 13] = shade
					buffer[n + 14] = shade
					buffer[n + 15] = 1.0
					points.append(point)
	return {"buffer": buffer, "points": points}


func _apply_chunk(key: Vector2i, chunk: Dictionary) -> void:
	var points: PackedVector3Array = chunk["points"]
	_positions.erase(key)
	if points.is_empty():
		if _chunks.has(key):
			(_chunks[key] as Node).queue_free()
			_chunks.erase(key)
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = CLUMP
	multimesh.instance_count = points.size()
	multimesh.buffer = chunk["buffer"]
	var instance: MultiMeshInstance3D = _chunks.get(key)
	if instance == null:
		instance = MultiMeshInstance3D.new()
		instance.name = "Grass_%d_%d" % [key.x, key.y]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = VISIBLE_DISTANCE
		instance.visibility_range_end_margin = 20.0
		instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		instance.material_override = _material
		add_child(instance)
		_chunks[key] = instance
	instance.multimesh = multimesh
	_positions[key] = points

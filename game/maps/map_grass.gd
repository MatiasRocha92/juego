class_name MapGrass
extends Node3D

## WB-4, segunda parte (JUG-098, D287): pasto alto de un mapa, solo visual. Lee la densidad por
## vértice de `MapData.grass_density` (no la escribe) y pone matas de briznas con un MultiMesh por
## trozo de CHUNK_CELLS × CHUNK_CELLS celdas, para rehacer solo lo que toca un pincel.
## - Cada celda de 1 m² recibe hasta MAX_CLUMPS_PER_CELL matas según la densidad media de sus
##   cuatro vértices; su posición, giro y tamaño salen de un hash de la celda (siempre igual).
## - Se dibuja hasta VISIBLE_DISTANCE de la cámara, sin sombras.
## - No da cobertura ni ocultación todavía (la percepción no lo lee).
## JUG-285 (D547): matas de briznas de geometría (tools/make_grass_mesh.gd), sin foto, acostadas en la cuesta. Y césped corto:
## donde el suelo pintado es pasto (o no hay capas) crecen matas bajas sin que nadie las ponga. No se guarda ni cuenta como
## pasto alto: se arma por trozos cerca de la cámara, en un hilo, y se suelta al alejarse. Respeta caminos, recortes y cráteres.

const CHUNK_CELLS: int = 32
const MAX_CLUMPS_PER_CELL: int = 5
const VISIBLE_DISTANCE: float = 140.0
const CLUMP: ArrayMesh = preload("res://assets/vegetation/game/grass_blades.res")
## Las matas llegan más allá de su centro: así no asoman sobre un pozo ni por una pared.
const CUT_MARGIN: float = 0.25
const LAWN_DISTANCE: float = 75.0
const LAWN_CLUMPS: int = 4
const LAWN_ROAD_MARGIN: float = 0.45
const LAWN_CATEGORIES: Dictionary = {"grass": 1.0, "dry_grass": 0.6}
const LAWN_TASKS: int = 2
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
var _scorch: Array = [null, Vector4.ZERO]
## Césped corto: sin pantalla no se arma (las pruebas lo prenden).
var lawn_enabled: bool = DisplayServer.get_name() != "headless"
var _lawn: Dictionary = {}
## JUG-319: trozos de pasto alto que esperan rehacerse en un hilo, y el que se está armando.
var _tall_dirty: Dictionary = {}
var _tall_job: Dictionary = {}
## Trozo -> hay que rehacerlo aunque ya esté.
var _lawn_dirty: Dictionary = {}
## Trozo -> {"task": id, "out": resultado}
var _lawn_jobs: Dictionary = {}
var _roads: Array[Dictionary] = []
var _roads_key: int = 0
var _roads_wait: float = 0.0


## JUG-276: el material de este pasto (VegetationBlast le pasa la onda).
func material() -> ShaderMaterial:
	return _material


## Material de las matas (también las de los caminos).
static func make_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	return material


func build(map: MapData) -> void:
	data = map
	for child in get_children():
		child.queue_free()
	_chunks.clear()
	_positions.clear()
	_tall_dirty.clear()
	if not _tall_job.is_empty():
		_tall_job["stale"] = true
	if _material == null:
		_material = make_material()
		_apply_marks()
		_apply_scorch()
	_drop_lawn()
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
func refresh(area: Rect2i, built: Dictionary = {}) -> void:
	if data == null or area.size == Vector2i.ZERO:
		return
	var from := Vector2i(maxi(0, (area.position.x - 1) / CHUNK_CELLS), maxi(0, (area.position.y - 1) / CHUNK_CELLS))
	var last := ceili(float(data.size_m) / CHUNK_CELLS) - 1
	var to := Vector2i(mini(last, area.end.x / CHUNK_CELLS), mini(last, area.end.y / CHUNK_CELLS))
	for cz in range(from.y, to.y + 1):
		for cx in range(from.x, to.x + 1):
			# `built`: trozos ya rehechos en esta misma tanda (varias zonas).
			if built.has(Vector2i(cx, cz)):
				continue
			built[Vector2i(cx, cz)] = true
			# JUG-325: lo que un hilo estuviera armando de este trozo ya es viejo.
			_tall_dirty.erase(Vector2i(cx, cz))
			if _tall_job.get("key") == Vector2i(cx, cz):
				_tall_job["stale"] = true
			_build_chunk(cx, cz)
	refresh_lawn(area)


## JUG-319: lo mismo para varias zonas (recortes que cambian en plena partida), pero el pasto alto se arma en un hilo y se
## cambia cuando está: rehacer un trozo en el cuadro costaba varios ms, una vez por recorte.
func refresh_soon(areas: Array[Rect2i]) -> void:
	if data == null:
		return
	var last := ceili(float(data.size_m) / CHUNK_CELLS) - 1
	for area in areas:
		if area.size == Vector2i.ZERO:
			continue
		if not data.grass_density.is_empty():
			for cz in range(maxi(0, (area.position.y - 1) / CHUNK_CELLS), mini(last, area.end.y / CHUNK_CELLS) + 1):
				for cx in range(maxi(0, (area.position.x - 1) / CHUNK_CELLS), mini(last, area.end.x / CHUNK_CELLS) + 1):
					_tall_dirty[Vector2i(cx, cz)] = true
		refresh_lawn(area)


func _collect_tall() -> void:
	if not _tall_job.is_empty():
		if not WorkerThreadPool.is_task_completed(_tall_job["task"]):
			return
		WorkerThreadPool.wait_for_task_completion(_tall_job["task"])
		var key: Vector2i = _tall_job["key"]
		# JUG-325: aunque ya haya otro cambio esperando se pone igual: bajo fuego seguido, si no, no cambiaría nunca.
		if not _tall_job.has("stale"):
			_apply_chunk(key, _tall_job["out"])
		_tall_job = {}
	if _tall_dirty.is_empty():
		return
	var next: Vector2i = _tall_dirty.keys()[0]
	_tall_dirty.erase(next)
	var out := {}
	# Copias: el hilo principal los cambia (cráteres) mientras tanto.
	var grass := data.grass_density.duplicate()
	var heights := data.heights.duplicate()
	var cuts := cutouts.duplicate()
	var size := data.size_m
	_tall_job = {"key": next, "out": out, "task": WorkerThreadPool.add_task(func() -> void:
		out.merge(_tall_data(grass, heights, cuts, size, next.x, next.y)))}


## Trozos de pasto alto que todavía se están rehaciendo (para las pruebas).
func pending_tall() -> int:
	return _tall_dirty.size() + (0 if _tall_job.is_empty() else 1)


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
	return _tall_data(data.grass_density, data.heights, cutouts, data.size_m, cx, cz)


static func _tall_data(grass: PackedByteArray, heights: PackedFloat32Array, cuts: Array[Dictionary], size: int, cx: int, cz: int) -> Dictionary:
	var buffer := PackedFloat32Array()
	var points := PackedVector3Array()
	# JUG-184: todo lo del mapa en variables locales: leer `data.…` en cada celda desde varios hilos los
	# frenaba (en paralelo tardaba más que de a uno).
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
					if not cuts.is_empty() and MapTerrain.in_cutout(cuts, point, CUT_MARGIN):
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
		# El shader ya lo raleó hasta nada; se mide al centro del trozo.
		instance.visibility_range_end = VISIBLE_DISTANCE + CHUNK_CELLS * 0.71
		instance.material_override = _material
		add_child(instance)
		_chunks[key] = instance
	instance.multimesh = multimesh
	_positions[key] = points

## JUG-285: máscara de tierra removida de los cráteres, como en el terreno.
func set_scorch_map(texture: Texture2D, rect: Rect2) -> void:
	_scorch = [texture, Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y)]
	_apply_scorch()


func _apply_scorch() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("has_scorch", _scorch[0] != null)
	if _scorch[0] != null:
		_material.set_shader_parameter("scorch_map", _scorch[0])
		_material.set_shader_parameter("scorch_rect", _scorch[1])


## JUG-285: hay que rehacer el césped corto de los trozos que tocan la zona de vértices `area`.
func refresh_lawn(area: Rect2i) -> void:
	for key: Vector2i in _lawn:
		if Rect2i(key * CHUNK_CELLS, Vector2i.ONE * (CHUNK_CELLS + 1)).intersects(area.grow(1)):
			_lawn_dirty[key] = true
	for key: Vector2i in _lawn_jobs:
		_lawn_dirty[key] = true


## Matas de césped corto armadas ahora (para las pruebas).
func lawn_positions() -> PackedVector3Array:
	var all := PackedVector3Array()
	for node: MultiMeshInstance3D in _lawn.values():
		if node != null:
			all.append_array(node.get_meta("points"))
	return all


func _process(delta: float) -> void:
	if data == null:
		return
	if not _tall_job.is_empty() or not _tall_dirty.is_empty():
		_collect_tall()
	if not lawn_enabled:
		return
	_collect_lawn()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_roads_wait -= delta
	if _roads_wait <= 0.0:
		_roads_wait = 0.5
		_update_roads()
	var eye := to_local(camera.global_position)
	var half := data.half_size()
	var chunk_m := CHUNK_CELLS * MapData.CELL_M
	for key: Vector2i in _lawn.keys():
		if _lawn_far(key, eye) > LAWN_DISTANCE + chunk_m:
			if _lawn[key] != null:
				(_lawn[key] as Node).queue_free()
			_lawn.erase(key)
			_lawn_dirty.erase(key)
	if _lawn_jobs.size() >= LAWN_TASKS or eye.y > LAWN_DISTANCE + 60.0:
		return
	# El más cercano que falte.
	var last := ceili(float(data.size_m) / CHUNK_CELLS) - 1
	var reach := ceili(LAWN_DISTANCE / chunk_m)
	var here := Vector2i(floori((eye.x + half) / chunk_m), floori((eye.z + half) / chunk_m))
	var best := Vector2i(-1, -1)
	var best_far := LAWN_DISTANCE
	for cz in range(maxi(0, here.y - reach), mini(last, here.y + reach) + 1):
		for cx in range(maxi(0, here.x - reach), mini(last, here.x + reach) + 1):
			var key := Vector2i(cx, cz)
			if _lawn_jobs.has(key) or (_lawn.has(key) and not _lawn_dirty.has(key)):
				continue
			var far := _lawn_far(key, eye)
			if far < best_far:
				best_far = far
				best = key
	if best.x >= 0:
		_lawn_dirty.erase(best)
		var job := _lawn_snapshot(best)
		job["task"] = WorkerThreadPool.add_task(_run_lawn.bind(job), false, "MapGrass lawn")
		_lawn_jobs[best] = job


func _exit_tree() -> void:
	if not _tall_job.is_empty():
		WorkerThreadPool.wait_for_task_completion(_tall_job["task"])
		_tall_job = {}
	_drop_lawn()


func _drop_lawn() -> void:
	for job: Dictionary in _lawn_jobs.values():
		WorkerThreadPool.wait_for_task_completion(job["task"])
	_lawn_jobs.clear()
	for node: Node in _lawn.values():
		if node != null:
			node.queue_free()
	_lawn.clear()
	_lawn_dirty.clear()


## Metros (en el plano) de la cámara al trozo.
func _lawn_far(key: Vector2i, eye: Vector3) -> float:
	var chunk_m := CHUNK_CELLS * MapData.CELL_M
	var corner := Vector2(key) * chunk_m - Vector2.ONE * data.half_size()
	var at := Vector2(eye.x, eye.z)
	return at.distance_to(at.clamp(corner, corner + Vector2.ONE * chunk_m))


func _update_roads() -> void:
	var parts := []
	for road in data.roads:
		if not road.is_trench():
			parts.append([road.points, road.width, road.shoulder])
	var key := hash(parts)
	if key == _roads_key:
		return
	_roads_key = key
	_roads.clear()
	for road in data.roads:
		if road.is_trench() or road.points.size() < 2:
			continue
		var line: PackedVector2Array = RoadPath.sample(road.points, 1.0).positions
		var box := Rect2(line[0], Vector2.ZERO)
		for p in line:
			box = box.expand(p)
		var reach := road.width * 0.5 + road.shoulder + LAWN_ROAD_MARGIN
		_roads.append({"line": line, "reach": reach, "box": box.grow(reach)})
	for chunk: Vector2i in _lawn:
		_lawn_dirty[chunk] = true
	for chunk: Vector2i in _lawn_jobs:
		_lawn_dirty[chunk] = true


## Copia de lo que necesita el hilo: el mapa puede cambiar mientras tanto.
func _lawn_snapshot(key: Vector2i) -> Dictionary:
	var side := data.side()
	var from := key * CHUNK_CELLS
	var to := (from + Vector2i.ONE * CHUNK_CELLS).min(Vector2i.ONE * data.size_m)
	var wide := to.x - from.x + 1
	var heights := PackedFloat32Array()
	var tall := PackedByteArray()
	var weights := PackedByteArray()
	for iz in range(from.y, to.y + 1):
		var row := iz * side + from.x
		heights.append_array(data.heights.slice(row, row + wide))
		if not data.grass_density.is_empty():
			tall.append_array(data.grass_density.slice(row, row + wide))
		if not data.ground_weights.is_empty():
			weights.append_array(data.ground_weights.slice(row * 4, (row + wide) * 4))
	var shares := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k in data.ground_layers.size():
		var entry := TextureLibrary.get_entry(data.ground_layers[k])
		shares[k] = float(LAWN_CATEGORIES.get(entry.category, 0.0)) if entry != null else 0.0
	var corner := Vector2(from) * MapData.CELL_M - Vector2.ONE * data.half_size()
	var box := Rect2(corner, Vector2(to - from) * MapData.CELL_M)
	var cuts: Array[Dictionary] = []
	for cut in cutouts:
		if box.grow((cut["half"] as Vector2).length() + 1.0).has_point(cut["center"]):
			cuts.append(cut)
	# Tramos de camino cerca del trozo: (x, z) de punta a punta y hasta dónde llega.
	var ways: Array = []
	for road in _roads:
		if not (road["box"] as Rect2).intersects(box):
			continue
		var line: PackedVector2Array = road["line"]
		var near := box.grow(float(road["reach"]) + 1.5)
		for i in line.size() - 1:
			if near.has_point(line[i]) or near.has_point(line[i + 1]):
				ways.append([line[i], line[i + 1], float(road["reach"])])
	return {"from": from, "to": to, "corner": corner, "heights": heights, "tall": tall, "weights": weights, "shares": shares,
		"cuts": cuts, "ways": ways}


static func _run_lawn(job: Dictionary) -> void:
	var from: Vector2i = job["from"]
	var to: Vector2i = job["to"]
	var corner: Vector2 = job["corner"]
	var heights: PackedFloat32Array = job["heights"]
	var tall: PackedByteArray = job["tall"]
	var weights: PackedByteArray = job["weights"]
	var shares: PackedFloat32Array = job["shares"]
	var cuts: Array[Dictionary] = job["cuts"]
	var ways: Array = job["ways"]
	var wide := to.x - from.x + 1
	var buffer := PackedFloat32Array()
	var points := PackedVector3Array()
	for iz in to.y - from.y:
		for ix in to.x - from.x:
			var k0 := iz * wide + ix
			var corners := [k0, k0 + 1, k0 + wide, k0 + wide + 1]
			var share := 1.0
			if not weights.is_empty():
				share = 0.0
				for k: int in corners:
					for layer in 4:
						share += weights[k * 4 + layer] * shares[layer]
				share /= 4.0 * MapData.FULL_WEIGHT
			if share < 0.3:
				continue
			var thick := 0.0
			if not tall.is_empty():
				for k: int in corners:
					thick += tall[k] / (4.0 * 255.0)
			# Entre el pasto alto alcanza con una mata que tape el suelo.
			var count := 1 if thick > 0.25 else roundi(share * LAWN_CLUMPS)
			var state: int = hash(Vector2i(from.x + ix, from.y + iz)) * 2654435761 + 77
			for n in count:
				var r := PackedFloat32Array()
				for i in 5:
					state = state * 6364136223846793005 + 1442695040888963407
					r.append(float((state >> 33) & 0x7FFFFFFF) / 2147483648.0)
				var at := corner + Vector2(ix + r[0], iz + r[1]) * MapData.CELL_M
				var point := Vector3(at.x, 0.0, at.y)
				if not cuts.is_empty() and MapTerrain.in_cutout(cuts, point, CUT_MARGIN):
					continue
				var on_road := false
				for way: Array in ways:
					if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, way[0], way[1])) < way[2] * way[2]:
						on_road = true
						break
				if on_road:
					continue
				var h00 := heights[k0]
				var h10 := heights[k0 + 1]
				var h01 := heights[k0 + wide]
				var h11 := heights[k0 + wide + 1]
				point.y = h00 + (h10 - h00) * r[0] + (h01 - h00) * r[1] if r[0] + r[1] <= 1.0 \
					else h11 + (h01 - h11) * (1.0 - r[0]) + (h10 - h11) * (1.0 - r[1])
				var scale := lerpf(0.85, 1.15, r[2])
				var yaw := r[3] * TAU
				var x := Vector3(cos(yaw), 0.0, -sin(yaw)) * scale
				var z := Vector3(sin(yaw), 0.0, cos(yaw)) * scale
				var slope_x := (h10 - h00 + h11 - h01) * 0.5
				var slope_z := (h01 - h00 + h11 - h10) * 0.5
				x.y = slope_x * x.x + slope_z * x.z
				z.y = slope_x * z.x + slope_z * z.z
				buffer.append_array(PackedFloat32Array([x.x, 0.0, z.x, point.x, x.y, lerpf(0.28, 0.5, r[4]), z.y, point.y,
					x.z, 0.0, z.z, point.z, lerpf(0.85, 1.05, r[2]), 1.0, 0.0, 1.0]))
				points.append(point)
	job["buffer"] = buffer
	job["points"] = points


func _collect_lawn() -> void:
	for key: Vector2i in _lawn_jobs.keys():
		var job: Dictionary = _lawn_jobs[key]
		if not WorkerThreadPool.is_task_completed(job["task"]):
			continue
		WorkerThreadPool.wait_for_task_completion(job["task"])
		_lawn_jobs.erase(key)
		var points: PackedVector3Array = job["points"]
		var node: MultiMeshInstance3D = _lawn.get(key)
		if points.is_empty():
			if node != null:
				node.queue_free()
			_lawn[key] = null
			continue
		if node == null:
			node = MultiMeshInstance3D.new()
			node.name = "Lawn_%d_%d" % [key.x, key.y]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = LAWN_DISTANCE + CHUNK_CELLS * 0.71
			node.material_override = _material
			add_child(node)
			_lawn[key] = node
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = CLUMP
		multimesh.instance_count = points.size()
		multimesh.buffer = job["buffer"]
		node.multimesh = multimesh
		node.set_meta("points", points)

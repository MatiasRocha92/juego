class_name CraterService
extends Node

## JUG-105 (D295, F8-7, doc 12): las explosiones que caen en el terreno de un mapa dejan un cráter
## físico. Escucha ExplosionService.exploded y, si el proyectil tiene cráter
## (`ExplosiveDefinition.crater_radius`/`crater_depth`) y estalló en el suelo:
## 1. cambia las alturas del mapa (TerrainCrater, con los límites sobre las alturas originales);
## 2. rehace solo la colisión y la malla de esa zona (MapTerrain.refresh) y quema el pasto;
## 3. pinta la mancha de tierra removida y quemada en una máscara de todo el mapa que lee el shader
##    del suelo (solo dibujo): las manchas vecinas se funden, no se enciman al mover la cámara;
## 4. pide que se vuelva a hornear la navegación (`navigation_dirty`, agrupado por quien la hornea).
## JUG-107: en las superficies que no son terreno (paredes y suelos de casas, a menos de
## SURFACE_REACH radios del cráter) pone una marca de quemado (Decal orientado a la superficie, solo
## sobre lo que tiene SCORCH_LAYER, no sobre los soldados; como mucho MAX_SURFACE_MARKS). Una marca
## donde ya hay otra no se pone (las marcas no se enciman).
## Cada explosión cuenta una vez (por su ID). No cava dentro de la planta de un edificio ni si estalló
## en alto (un tejado, una pared, un objeto: más de GROUND_TOLERANCE sobre el terreno).
## Las coberturas no se regeneran: el borde tapa las balas porque es colisión del terreno.

signal crater_made(explosion_id: String, center: Vector3, radius: float, depth: float)
## La geometría cambió: hay que volver a hornear la navegación.
signal navigation_dirty
## JUG-147: una explosión no hizo cráter (en el aire, en una zona sin terreno o porque `blocks_crater`
## dijo que la superficie aguanta; p. ej. una granada sobre el asfalto).
signal crater_skipped(explosion_id: String, origin: Vector3, definition: ExplosiveDefinition)

const GROUND_TOLERANCE: float = 0.8
## Pasto quemado hasta esto veces el radio.
const BURN_REACH: float = 1.4
## Mancha hasta esto veces el radio del cuenco.
const SCORCH_REACH: float = 1.9
## JUG-129 (D323): rayos de tierra lanzada hasta esto veces el radio (como en las fotos de cráteres
## frescos: lenguas oscuras que salen del borde, más largas donde salieron los chorros).
const EJECTA_REACH: float = 3.6
## Resolución de la máscara de manchas (128 m → 512 px; los mapas grandes bajan para no pasar de 2048).
const SCORCH_PX_PER_M: float = 4.0
const SCORCH_MAX_PX: float = 2048.0
## Capa de dibujo de lo que recibe las marcas de las superficies (casas, objetos; no soldados).
const SCORCH_LAYER: int = 1 << 19
const SURFACE_REACH: float = 1.6
const MAX_SURFACE_MARKS: int = 200
## Una marca nueva a menos de esto de otra con la misma orientación no se pone.
const MARK_MERGE_DISTANCE: float = 0.45
const WORLD_LAYER_MASK: int = 1

## Perfilado: tiempo total gastado en las explosiones (µs).
var usec_total: int = 0
var map: MapData
var terrain: MapTerrain
## Alturas y pasto del mapa antes de la partida (límites del cráter y para restaurar al salir).
var base_heights := PackedFloat32Array()
var base_grass := PackedByteArray()
## JUG-143 (D337): alturas del suelo antes de cualquier cráter, también de los guardados con el campo.
## Los límites de profundidad (MAX_TOTAL_DEPTH) se miden desde acá: guardar el campo y volver a
## disparar no excava más hondo.
var ground_heights := PackedFloat32Array()
var crater_count: int = 0
## JUG-147: (origen: Vector3, definición: ExplosiveDefinition) -> bool: true si la superficie aguanta y
## no hay que hacer cráter (la carpeta de asfalto entera ante una granada). Vacío: siempre cráter.
var blocks_crater: Callable
## JUG-309: () -> Array[CellarEarth].
var earth_covers: Callable
var _done: Dictionary = {}
var _scorch_image: Image
var _scorch_texture: ImageTexture
var _scorch_noise: FastNoiseLite
var _scorch_rect := Rect2()
var _scorch_px_per_m: float = SCORCH_PX_PER_M
var _scorch_stamps: int = 0
var _marks: Array[Decal] = []
## JUG-112: manchas hechas (centro y radio) para guardarlas con el campo.
var _stamps: Array = []
## JUG-262: picaduras de metralla de los estallidos en el aire (x, y, z seguidos) para guardarlas con el campo.
var _pocks: Array = []
var airburst_marks: int = 0
## JUG-269: cráteres tras los que algo se desmoronó (pruebas).
var slump_count: int = 0
static var _mark_texture: ImageTexture


## `marks_root`: lo que puede recibir marcas de quemado (se le pone SCORCH_LAYER a sus mallas, salvo
## el terreno, que lleva la máscara).
func setup(explosions: ExplosionService, map_terrain: MapTerrain, map_data: MapData, marks_root: Node = null) -> void:
	terrain = map_terrain
	map = map_data
	base_heights = map.heights.duplicate()
	base_grass = map.grass_density.duplicate()
	ground_heights = undone_heights(map.heights, map.battle.get("undo", {}))
	explosions.exploded.connect(_on_exploded)
	# JUG-288: con el mapa, no en la primera explosión.
	_mark_texture_get()
	_create_scorch_map()
	if marks_root != null:
		_tag_marks(marks_root)


func _tag_marks(node: Node) -> void:
	if node == terrain:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).layers |= SCORCH_LAYER
	for child in node.get_children():
		_tag_marks(child)


## Deja el mapa como estaba antes de la partida (alturas y pasto).
func restore_map() -> void:
	_waiting.clear()
	if map == null:
		return
	flush()
	map.heights = base_heights.duplicate()
	map.grass_density = base_grass.duplicate()


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	# JUG-262: estallido en el aire: sin cráter ni cambio del terreno; marca de la metralla en el suelo.
	if report.airburst:
		var start := Time.get_ticks_usec()
		airburst_mark(report.explosion_id, report.ground_hits)
		usec_total += Time.get_ticks_usec() - start
		return
	var definition := report.definition
	if definition == null or definition.crater_radius <= 0.0 or definition.crater_depth <= 0.0:
		if definition != null and definition.charge_kg > 0.0:
			crater_skipped.emit(report.explosion_id, report.origin, definition)
		return
	_waiting.append(report)


## JUG-330: el hoyo se abre en el cuadro siguiente, de a uno por cuadro: rehacer el suelo (hasta 11 ms junto a una casa) caía en
## el mismo instante que la onda, la metralla y los efectos. El fogonazo lo tapa.
var _waiting: Array[ExplosionService.ExplosionReport] = []


func _open_next() -> void:
	var report: ExplosionService.ExplosionReport = _waiting.pop_front()
	var definition := report.definition
	var start := Time.get_ticks_usec()
	mark_surfaces(report.origin, definition.crater_radius)
	var made := false
	if not (blocks_crater.is_valid() and bool(blocks_crater.call(report.origin, definition))):
		made = make_crater(report.explosion_id, report.origin - Vector3.UP * ExplosionService.ORIGIN_LIFT, definition.crater_radius,
			definition.crater_depth)
	if _mark_earth(report.origin - Vector3.UP * ExplosionService.ORIGIN_LIFT, definition.crater_radius, made):
		made = true
	usec_total += Time.get_ticks_usec() - start
	if not made:
		crater_skipped.emit(report.explosion_id, report.origin, definition)


## JUG-309 (D623): la tierra que cubre una bodega: un hundimiento de una sola profundidad (CellarEarth), la mancha y nada
## más. Si el cráter ya cayó al lado, la tierra solo se acomoda a él.
func _mark_earth(point: Vector3, radius: float, made: bool) -> bool:
	var marked := false
	for cover: CellarEarth in earth_covers.call() if earth_covers.is_valid() else []:
		if made and cover.is_near(point, radius):
			cover.add_crater(point, radius)
		elif not made and cover.covers(point):
			cover.add_crater(point, radius)
			_scorch(point, radius, func() -> void:
				_bury_grass(point, radius * EJECTA_REACH)
				var grid := map.grid_of(point)
				terrain.refresh_grass_soon(_grow_area(Rect2i(floori(grid.x), floori(grid.y), 1, 1), point, radius * EJECTA_REACH)))
			marked = true
	return marked


## Cráter de la explosión `explosion_id` en `point`. Devuelve si cambió el terreno.
func make_crater(explosion_id: String, point: Vector3, radius: float, depth: float) -> bool:
	if map == null or terrain == null or _done.has(explosion_id):
		return false
	_done[explosion_id] = true
	if not map.contains(point) or point.y - map.height_at(point) > GROUND_TOLERANCE:
		return false
	if MapTerrain.in_cutout(terrain.cutouts, point, 0.2):
		return false
	if ground_heights.size() != map.heights.size():
		ground_heights = map.heights.duplicate()
	var area := TerrainCrater.apply(map, ground_heights, point, radius, depth)
	if area.size == Vector2i.ZERO:
		return false
	# JUG-269: lo que quedó más empinado que el ángulo de reposo (cráteres encimados) se desmorona hacia adentro.
	var slumped := TerrainSlump.relax(map, area, _blocked_vertex)
	if slumped.size != Vector2i.ZERO:
		area = area.merge(slumped)
		slump_count += 1
	_burn_grass(point, radius * BURN_REACH)
	# JUG-129: la tierra lanzada tapa el pasto donde cae espesa (los rayos).
	_scorch(point, radius, func() -> void:
		_bury_grass(point, radius * EJECTA_REACH)
		terrain.refresh_grass_soon(_grow_area(area, point, radius * EJECTA_REACH)))
	# El pasto de esta zona se rehace al terminar la mancha.
	terrain.refresh(area, false, false, true)
	crater_count += 1
	crater_made.emit(explosion_id, point, radius, depth)
	navigation_dirty.emit()
	return true


## JUG-269: vértices que el desmoronado no toca (bajo casas y trincheras: su geometría es aparte).
func _blocked_vertex(index: int) -> bool:
	var side := map.side()
	return MapTerrain.in_cutout(terrain.cutouts, map.vertex_position(index % side, index / side), 0.5)


## Pasto tapado donde la máscara tiene tierra espesa (más de 0,5), hasta `reach` m.
func _bury_grass(center: Vector3, reach: float) -> void:
	if map.grass_density.is_empty() or _scorch_image == null:
		return
	var grid := map.grid_of(center)
	var cells := ceili(reach / MapData.CELL_M)
	var size := _scorch_image.get_width()
	for iz in range(maxi(0, floori(grid.y) - cells), mini(map.side(), floori(grid.y) + cells + 2)):
		for ix in range(maxi(0, floori(grid.x) - cells), mini(map.side(), floori(grid.x) + cells + 2)):
			var point := map.vertex_position(ix, iz)
			var px := Vector2i(int((point.x - _scorch_rect.position.x) * _scorch_px_per_m),
				int((point.z - _scorch_rect.position.y) * _scorch_px_per_m))
			if px.x < 0 or px.y < 0 or px.x >= size or px.y >= size:
				continue
			if _scorch_image.get_pixel(px.x, px.y).g > 0.5:
				map.grass_density[map.index_of(ix, iz)] = 0


## La zona que rehacer: la del cuenco agrandada hasta `reach` m (el pasto tapado también se ve ahí).
func _grow_area(area: Rect2i, center: Vector3, reach: float) -> Rect2i:
	var grid := map.grid_of(center)
	var cells := ceili(reach / MapData.CELL_M) + 1
	var grown := Rect2i(floori(grid.x) - cells, floori(grid.y) - cells, cells * 2 + 1, cells * 2 + 1)
	return area.merge(grown).intersection(Rect2i(0, 0, map.side(), map.side()))


func _burn_grass(center: Vector3, reach: float) -> void:
	if map.grass_density.is_empty():
		return
	var grid := map.grid_of(center)
	var cells := ceili(reach / MapData.CELL_M)
	for iz in range(maxi(0, floori(grid.y) - cells), mini(map.side(), floori(grid.y) + cells + 2)):
		for ix in range(maxi(0, floori(grid.x) - cells), mini(map.side(), floori(grid.x) + cells + 2)):
			var point := map.vertex_position(ix, iz)
			if Vector2(point.x - center.x, point.z - center.z).length() <= reach:
				map.grass_density[map.index_of(ix, iz)] = 0


## Mancha del cráter en la máscara del suelo (solo dibujo). Cada píxel se queda con el máximo de lo
## que ya había y de la mancha nueva: los cráteres vecinos se funden en una sola zona.
## Dentro del cuenco (hasta el borde) tierra removida; en el borde, un anillo quemado irregular;
## fuera, tierra salpicada que se aclara hasta SCORCH_REACH radios; más allá, rayos de tierra lanzada hasta
## EJECTA_REACH radios (JUG-129).
## JUG-288 (D550): se pinta en otro hilo (10 ms de un 155), de a una mancha; `after` corre en el principal al terminar.
func _scorch(center: Vector3, radius: float, after: Callable = Callable()) -> void:
	if _scorch_image == null:
		_create_scorch_map()
	_scorch_stamps += 1
	_stamps.append([center.x, center.y, center.z, radius])
	_paints.append([_paint_scorch.bind(center, radius), after])
	_next_paint()


## Pinturas que esperan: [pintar (otro hilo), después (principal)]. La primera es la que está en marcha.
var _paints: Array = []
var _paint_task: int = -1


func _next_paint() -> void:
	if _paint_task < 0 and not _paints.is_empty():
		_paint_task = WorkerThreadPool.add_task(_paints[0][0], false, "mancha de cráter")


func _process(_delta: float) -> void:
	if not _waiting.is_empty():
		_open_next()
	if _paint_task >= 0 and WorkerThreadPool.is_task_completed(_paint_task):
		_finish_paint()
		_next_paint()


func _finish_paint() -> void:
	WorkerThreadPool.wait_for_task_completion(_paint_task)
	_paint_task = -1
	var after: Callable = _paints.pop_front()[1]
	_scorch_texture.update(_scorch_image)
	if after.is_valid():
		after.call()


## Termina las manchas pendientes: antes de leer o tocar la máscara o el pasto desde afuera.
func flush() -> void:
	while not _waiting.is_empty():
		_open_next()
	while _paint_task >= 0:
		_finish_paint()
		_next_paint()


func _exit_tree() -> void:
	_waiting.clear()
	if _paint_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_paint_task)
	_paint_task = -1
	_paints.clear()


func _paint_scorch(center: Vector3, radius: float) -> void:
	var reach := radius * EJECTA_REACH
	var px := Vector2((center.x - _scorch_rect.position.x) * _scorch_px_per_m,
		(center.z - _scorch_rect.position.y) * _scorch_px_per_m)
	var reach_px := reach * _scorch_px_per_m
	# Los rayos arrancan un poco dentro de la mancha salpicada, para que salgan de ella.
	var inner_px := radius * SCORCH_REACH * _scorch_px_per_m
	var ray_from_px := radius * 1.2 * _scorch_px_per_m
	var size := _scorch_image.get_width()
	var salt := float(absi(hash(center)) % 1000)
	# Rayos de tierra lanzada: de 7 a 11, cada uno con su dirección, ancho y largo.
	var ray_rng := RandomNumberGenerator.new()
	ray_rng.seed = hash(center) + 77
	var rays: Array[Vector3] = []
	for k in ray_rng.randi_range(7, 11):
		rays.append(Vector3(ray_rng.randf() * TAU, ray_rng.randf_range(0.12, 0.3), ray_rng.randf_range(0.55, 1.0)))
	for y in range(maxi(0, floori(px.y - reach_px)), mini(size, ceili(px.y + reach_px) + 1)):
		for x in range(maxi(0, floori(px.x - reach_px)), mini(size, ceili(px.x + reach_px) + 1)):
			var world := Vector2(x + 0.5, y + 0.5) / _scorch_px_per_m
			var offset := Vector2(x + 0.5, y + 0.5) - px
			var dist_px := offset.length()
			if dist_px > reach_px:
				continue
			var old := _scorch_image.get_pixel(x, y)
			if dist_px > ray_from_px:
				# Fuera de la mancha: solo los rayos (tierra suelta encima del pasto, sin quemar).
				var angle := atan2(offset.y, offset.x)
				var along := (dist_px - ray_from_px) / (reach_px - ray_from_px)
				var ray_soil := 0.0
				for ray in rays:
					var diff := absf(wrapf(angle - ray.x, -PI, PI))
					# Ancho angular que se angosta hacia la punta (en metros casi constante: una lengua).
					var width := ray.y * (1.0 - along / ray.z * 0.75)
					if diff < width and along < ray.z:
						var side := 1.0 - diff / width
						var tip := 1.0 - smoothstep(0.0, ray.z, along) * 0.55
						ray_soil = maxf(ray_soil, sqrt(side) * tip)
				var clods := _scorch_noise.get_noise_3d(x * 1.7 / _scorch_px_per_m, y * 1.7 / _scorch_px_per_m, salt + 90.0)
				ray_soil = clampf(ray_soil * 1.6, 0.0, 1.0) * clampf(0.75 + clods * 1.2, 0.0, 1.0)
				if ray_soil > 0.01:
					_scorch_image.set_pixel(x, y, Color(maxf(old.r, ray_soil * 0.12), maxf(old.g, ray_soil * 0.95), 0.0))
				if dist_px > inner_px:
					continue
				old = _scorch_image.get_pixel(x, y)
			var d := dist_px / inner_px
			var n := _scorch_noise.get_noise_3d(world.x * 6.0, world.y * 6.0, salt)
			var ragged := d + n * 0.12
			var soil := 0.0
			var burn := 0.0
			if ragged < 0.5:
				soil = 0.95
				burn = smoothstep(0.3, 0.5, ragged) * 0.45
			elif ragged < 0.78:
				soil = 0.9
				burn = 0.55 + clampf(-n, 0.0, 0.5) * 0.7
			else:
				var speck := _scorch_noise.get_noise_3d(world.x * 20.0, world.y * 20.0, salt + 50.0)
				soil = clampf((speck + 0.15) * 3.0, 0.0, 1.0) * (1.0 - smoothstep(0.78, 1.0, ragged)) * 0.8
				burn = soil * 0.4
			_scorch_image.set_pixel(x, y, Color(maxf(old.r, burn), maxf(old.g, soil), 0.0))


## Máscara de todo el mapa: SCORCH_PX_PER_M píxeles por metro, como mucho SCORCH_MAX_PX de lado.
func _create_scorch_map() -> void:
	var map_size := float(map.size_m)
	_scorch_px_per_m = minf(SCORCH_PX_PER_M, SCORCH_MAX_PX / map_size)
	var side := maxi(1, ceili(map_size * _scorch_px_per_m))
	var corner := map.vertex_position(0, 0)
	_scorch_rect = Rect2(corner.x, corner.z, side / _scorch_px_per_m, side / _scorch_px_per_m)
	_scorch_image = Image.create(side, side, false, Image.FORMAT_RG8)
	_scorch_texture = ImageTexture.create_from_image(_scorch_image)
	_scorch_noise = FastNoiseLite.new()
	_scorch_noise.seed = 9137
	_scorch_noise.frequency = 0.09
	terrain.set_scorch_map(_scorch_texture, _scorch_rect)


## Marcas de quemado en las superficies que no son terreno alrededor de `origin` (rayos hacia abajo y
## en horizontal, a SURFACE_REACH radios). Devuelve cuántas puso.
func mark_surfaces(origin: Vector3, radius: float) -> int:
	if terrain == null or not terrain.is_inside_tree():
		return 0
	var space := terrain.get_world_3d().direct_space_state
	var reach := maxf(radius * SURFACE_REACH, 0.8)
	var placed := 0
	var directions: Array[Vector3] = [Vector3.DOWN]
	for k in 8:
		directions.append(Vector3(cos(k * TAU / 8.0), 0.0, sin(k * TAU / 8.0)))
	for direction in directions:
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * reach, WORLD_LAYER_MASK)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or _is_terrain(hit["collider"]):
			continue
		var point: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		var size := clampf(radius * 2.6 * (1.0 - point.distance_to(origin) / (reach * 1.4)), 0.9, 3.5)
		# En una pared, el hollín de una explosión baja trepa: la marca va algo más arriba.
		if absf(normal.y) < 0.5:
			point += Vector3.UP * size * 0.3
		if _add_mark(point, normal, size):
			placed += 1
	return placed


func _is_terrain(collider: Object) -> bool:
	var node := collider as Node
	return node != null and (node == terrain or terrain.is_ancestor_of(node) or node.has_node("Earth"))


func _add_mark(point: Vector3, normal: Vector3, size: float) -> bool:
	for mark in _marks:
		if is_instance_valid(mark) and mark.global_position.distance_to(point) < MARK_MERGE_DISTANCE \
				and mark.global_basis.y.dot(normal) > 0.9:
			return false
	var decal := Decal.new()
	decal.name = "ScorchMark"
	decal.texture_albedo = _mark_texture_get()
	decal.size = Vector3(size, 0.3, size)
	decal.cull_mask = SCORCH_LAYER
	decal.normal_fade = 0.4
	decal.sorting_offset = float(_marks.size())
	terrain.add_child(decal)
	var up := normal.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	var basis := Basis(side, up, side.cross(up)).rotated(up, randf() * TAU)
	decal.global_transform = Transform3D(basis, point)
	_marks.append(decal)
	while _marks.size() > MAX_SURFACE_MARKS:
		var old: Decal = _marks.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	return true


## JUG-112 (D303): manchas del suelo y marcas de quemado de las superficies, para guardarlas en el mapa
## (los cráteres y el pasto quemado ya están en las alturas y el pasto del mapa).
func capture_field() -> Dictionary:
	flush()
	var marks: Array = []
	for mark in _marks:
		if is_instance_valid(mark):
			var at := mark.global_position
			var up := mark.global_basis.y.normalized()
			marks.append([at.x, at.y, at.z, up.x, up.y, up.z, mark.size.x])
	return {"scorch": _stamps.duplicate(true), "marks": marks, "pocks": _pocks.duplicate()}


## JUG-112: vuelve a poner las manchas y las marcas guardadas (sin tocar el terreno: ya lo tiene el mapa).
func restore_field(data: Dictionary) -> void:
	for entry: Variant in data.get("scorch", []):
		if entry is Array and (entry as Array).size() >= 4:
			_scorch(Vector3(float(entry[0]), float(entry[1]), float(entry[2])), float(entry[3]))
	var pocks: Array = data.get("pocks", [])
	if pocks.size() >= 3:
		var points := PackedVector3Array()
		for k in range(0, pocks.size() - 2, 3):
			points.append(Vector3(float(pocks[k]), float(pocks[k + 1]), float(pocks[k + 2])))
		_pock(points)
		_pocks.append_array(pocks)
	for entry: Variant in data.get("marks", []):
		if entry is Array and (entry as Array).size() >= 7:
			_add_mark(Vector3(float(entry[0]), float(entry[1]), float(entry[2])),
				Vector3(float(entry[3]), float(entry[4]), float(entry[5])), float(entry[6]))


## JUG-112: el terreno de ahora pasa a ser el del mapa (al volver al editor no se deshacen los cráteres
## guardados).
func accept_as_base() -> void:
	if map == null:
		return
	flush()
	base_heights = map.heights.duplicate()
	base_grass = map.grass_density.duplicate()


## JUG-112: alturas y pasto de antes de los cráteres en cada punto que cambiaron (para «Borrar el
## campo»), sumados a los de `previous` (se queda el más antiguo de cada punto).
func terrain_undo(previous: Dictionary) -> Dictionary:
	flush()
	var index := Marshalls.base64_to_raw(str(previous.get("index", ""))).to_int32_array()
	var heights := Marshalls.base64_to_raw(str(previous.get("heights", ""))).to_float32_array()
	var grass := Marshalls.base64_to_raw(str(previous.get("grass", "")))
	if heights.size() != index.size() or grass.size() != index.size():
		index = PackedInt32Array()
		heights = PackedFloat32Array()
		grass = PackedByteArray()
	var known: Dictionary = {}
	for n in index.size():
		known[index[n]] = true
	for k in map.heights.size():
		var grass_changed := not base_grass.is_empty() and k < map.grass_density.size() and map.grass_density[k] != base_grass[k]
		if known.has(k) or (map.heights[k] == base_heights[k] and not grass_changed):
			continue
		index.append(k)
		heights.append(base_heights[k])
		grass.append(base_grass[k] if k < base_grass.size() else 0)
	return {"index": MapData.encode_bytes(index.to_byte_array()), "heights": MapData.encode_bytes(heights.to_byte_array()),
		"grass": MapData.encode_bytes(grass)}


## JUG-112: deja el terreno del mapa como estaba antes de los cráteres guardados (`undo` de terrain_undo).
func undo_terrain(undo: Dictionary) -> void:
	flush()
	apply_terrain_undo(map, undo)
	base_heights = map.heights.duplicate()
	base_grass = map.grass_density.duplicate()
	ground_heights = map.heights.duplicate()


## JUG-143: `heights` con las alturas de antes de los cráteres guardados (`undo` de terrain_undo).
static func undone_heights(heights: PackedFloat32Array, undo: Dictionary) -> PackedFloat32Array:
	var result := heights.duplicate()
	var index := Marshalls.base64_to_raw(str(undo.get("index", ""))).to_int32_array()
	var old := Marshalls.base64_to_raw(str(undo.get("heights", ""))).to_float32_array()
	if old.size() != index.size():
		return result
	for n in index.size():
		if index[n] >= 0 and index[n] < result.size():
			result[index[n]] = old[n]
	return result


## JUG-112: lo mismo sobre un mapa cualquiera (el editor, al borrar el campo guardado).
static func apply_terrain_undo(map: MapData, undo: Dictionary) -> void:
	var index := Marshalls.base64_to_raw(str(undo.get("index", ""))).to_int32_array()
	var heights := Marshalls.base64_to_raw(str(undo.get("heights", ""))).to_float32_array()
	var grass := Marshalls.base64_to_raw(str(undo.get("grass", "")))
	if heights.size() != index.size():
		return
	for n in index.size():
		var k := index[n]
		if k < 0 or k >= map.heights.size():
			continue
		map.heights[k] = heights[n]
		if n < grass.size() and k < map.grass_density.size():
			map.grass_density[k] = grass[n]


## Marcas en superficies (pruebas).
func surface_mark_count() -> int:
	return _marks.size()


## Textura de la marca: hollín negro irregular que se aclara hacia el borde.
static func _mark_texture_get() -> ImageTexture:
	if _mark_texture != null:
		return _mark_texture
	var size := 96
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 5521
	noise.frequency = 0.08
	for y in size:
		for x in size:
			var d := Vector2(x - size * 0.5 + 0.5, y - size * 0.5 + 0.5).length() / (size * 0.5)
			var n := noise.get_noise_2d(x, y)
			var ragged := d + n * 0.22
			var alpha := clampf(1.0 - smoothstep(0.35, 0.95, ragged), 0.0, 1.0) * 0.92
			var streak := noise.get_noise_2d(x * 4.0, y * 0.6)
			alpha = clampf(alpha + maxf(streak, 0.0) * 0.35 * (1.0 - d), 0.0, 0.95)
			image.set_pixel(x, y, Color(0.04, 0.035, 0.03, alpha))
	_mark_texture = ImageTexture.create_from_image(image)
	return _mark_texture


## JUG-262 (el usuario: «no queda cráter pero sí una marca en el suelo»): la metralla de un estallido en el aire pica
## el suelo donde pegó (`hits`, los puntos de la simulación): una picadura de tierra removida y algo quemada por golpe
## en el terreno (POCK_RADIUS_M) y pasto rasgado (POCK_GRASS_CUT del pasto del vértice más cercano). No cambia alturas,
## colisión ni navegación. Devuelve cuántas picaduras puso.
const POCK_RADIUS_M: float = 0.22
const POCK_GRASS_CUT: float = 0.45
func airburst_mark(explosion_id: String, hits: PackedVector3Array) -> int:
	if map == null or terrain == null or _done.has(explosion_id):
		return 0
	_done[explosion_id] = true
	var placed := PackedVector3Array()
	for p in hits:
		if map.contains(p) and absf(p.y - map.height_at(p)) <= GROUND_TOLERANCE and not MapTerrain.in_cutout(terrain.cutouts, p, 0.1):
			placed.append(p)
	if placed.is_empty():
		return 0
	_pock(placed)
	var area := Rect2i()
	if not map.grass_density.is_empty():
		for p in placed:
			var grid := map.grid_of(p)
			var ix := clampi(roundi(grid.x), 0, map.side() - 1)
			var iz := clampi(roundi(grid.y), 0, map.side() - 1)
			var index := map.index_of(ix, iz)
			map.grass_density[index] = int(map.grass_density[index] * (1.0 - POCK_GRASS_CUT))
			area = Rect2i(ix, iz, 1, 1) if area.size == Vector2i.ZERO else area.expand(Vector2i(ix, iz))
		terrain.refresh_grass_soon(area.grow(1).intersection(Rect2i(0, 0, map.side(), map.side())))
	for p in placed:
		_pocks.append_array([p.x, p.y, p.z])
	airburst_marks += 1
	return placed.size()


func _pock(points: PackedVector3Array) -> void:
	if _scorch_image == null:
		_create_scorch_map()
	flush()
	var size := _scorch_image.get_width()
	var r_px := maxf(POCK_RADIUS_M * _scorch_px_per_m, 0.75)
	for p in points:
		var c := Vector2((p.x - _scorch_rect.position.x) * _scorch_px_per_m, (p.z - _scorch_rect.position.y) * _scorch_px_per_m)
		var shade := 0.55 + 0.4 * absf(_scorch_noise.get_noise_2d(p.x * 3.0, p.z * 3.0)) * 2.0
		for y in range(maxi(0, floori(c.y - r_px - 1.0)), mini(size, ceili(c.y + r_px + 1.0))):
			for x in range(maxi(0, floori(c.x - r_px - 1.0)), mini(size, ceili(c.x + r_px + 1.0))):
				var d := (Vector2(x + 0.5, y + 0.5) - c).length() / (r_px + 0.5)
				if d >= 1.0:
					continue
				var k := 1.0 - d * d
				var old := _scorch_image.get_pixel(x, y)
				_scorch_image.set_pixel(x, y, Color(maxf(old.r, 0.35 * k * shade), maxf(old.g, minf(shade, 1.0) * k), 0.0))
	_scorch_texture.update(_scorch_image)


## Manchas pintadas (pruebas).
func scorch_count() -> int:
	return _scorch_stamps


## Cuánto quemado hay en `point` (0..1, de la máscara; pruebas).
func scorch_at(point: Vector3) -> float:
	flush()
	if _scorch_image == null:
		return 0.0
	var x := clampi(floori((point.x - _scorch_rect.position.x) * _scorch_px_per_m), 0, _scorch_image.get_width() - 1)
	var y := clampi(floori((point.z - _scorch_rect.position.y) * _scorch_px_per_m), 0, _scorch_image.get_height() - 1)
	var c := _scorch_image.get_pixel(x, y)
	return maxf(c.r, c.g)

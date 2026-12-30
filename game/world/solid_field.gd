class_name SolidField
extends RefCounted

## JUG-120 (D314): qué espacio está ocupado por algo sólido del mundo, en celdas de CELL m, para que el
## humo, el polvo, la tierra lanzada y la onda expansiva choquen con el terreno, las casas y los objetos
## sin atravesarlos y salgan por los huecos que haya (puertas, ventanas, brechas).
##
## Se lee de la física (cualquier colisionador de la capa del mundo), no de un generador concreto: sirve
## para las casas generadas, las del creador de mapas y lo que añadan los addons. Las celdas se arman
## por trozos de CHUNK celdas cuando algo las consulta, rasterizando cada forma (caja, esfera, cápsula,
## cilindro, convexa, malla, mapa de alturas). Los sólidos finos se engordan MARGIN para que una pared de
## 20 cm forme una barrera sin huecos. Bajo un mapa de alturas todo es sólido.
##
## Revisiones: `invalidate(aabb)` vuelve a armar los trozos que toca (cráteres, trincheras, casas rotas,
## puertas): quien cambia la geometría debe invalidar. Con STALE_SECONDS > 0, además, un trozo más viejo se
## vuelve a armar en segundo plano (como mucho REFRESH_PER_FRAME por cuadro). Apagado (JUG-122): rehacía
## miles de trozos sin cambios y daba cuadros de 65 ms.
## Solo hilo principal (usa el espacio de física).

const CELL: float = 0.25
const CHUNK: int = 16
const CHUNK_M: float = CELL * CHUNK
const MARGIN: float = CELL * 0.75
const STALE_SECONDS: float = 0.0
const REFRESH_PER_FRAME: int = 2
const MAX_SHAPES: int = 512
## JUG-177 (D392): un cuerpo con este meta ({"ix", "iz", "nx", "nz", "heights"}, ver TrenchShape.height_grid)
## se rasteriza por columnas (sólido todo lo que está bajo su superficie) en vez de por sus formas.
const HEIGHTS_META: StringName = &"solid_heights"
## JUG-187: margen (m) para decidir sin la consulta si un mapa de alturas toca un trozo (ver _terrain_pass).
const TERRAIN_TOL: float = 0.1

var collision_mask: int = 1
## Trozos armados (pruebas y medidas).
var chunks_built: int = 0
var build_usec: int = 0
## JUG-187: formas que devolvieron las consultas de los trozos (cuenta de trabajo para las pruebas y medidas).
var query_hits: int = 0
## JUG-187: tiempo (µs) por cuadro para armar trozos que piden los efectos con presupuesto (trocitos, impactos,
## terrones); 0 = sin límite. Pasado el presupuesto, esos efectos esperan un cuadro en vez de armar trozos nuevos
## (ver budget_left y thrift). No cambia lo que dice cada trozo: solo cuándo se arma.
var frame_budget_usec: int = 0
## JUG-191: mientras está en true (lo ponen los efectos con presupuesto alrededor de sus consultas), pasado el
## presupuesto no se arman trozos: la consulta da una respuesta que no vale y `starved` queda en true.
var thrifty: bool = false
var starved: bool = false
var _thrift_budget: bool = true
## JUG-191: false solo en pruebas (BE-10), para rasterizar como antes, sin saltar las celdas ya marcadas.
static var raster_skip: bool = true
var _budget_frame: int = -1
var _frame_usec: int = 0
var _world: Node3D
## Vector3i → PackedByteArray (CHUNK³, 1 = sólido) o null si está vacío.
var _chunks: Dictionary = {}
## Vector3i → msec en que se armó.
var _built_at: Dictionary = {}
var _query := PhysicsShapeQueryParameters3D.new()
var _box := BoxShape3D.new()
var _convex_planes: Dictionary = {}
var _warned: Dictionary = {}
var _refresh_frame: int = -1
## JUG-177 (D392): triángulos de cada malla (ConcavePolygonShape3D) ya en el mundo y repartidos por los
## trozos que tocan: shape instance id -> {"ref": WeakRef, "xform": Transform3D, "faces": PackedVector3Array,
## "bins": {Vector3i: PackedInt32Array}}. Antes, cada trozo copiaba y recorría la malla entera (una
## trinchera tiene miles de triángulos: cientos de ms tras cada bomba).
var _face_bins: Dictionary = {}
## JUG-191: tareas de _start_mesh_cells todavía sin recoger (se esperan al borrar el campo).
var _mesh_tasks: Array[int] = []
## JUG-191: instance id de la malla -> casillas que se arman en otro hilo (ver _bins_of).
var _bins_pending: Dictionary = {}
var _refreshed_this_frame: int = 0
## JUG-187: con false, el terreno va siempre por la consulta de física (como antes; las pruebas comparan).
var fast_terrain: bool = true
## Si la consulta del último trozo armado llegó a MAX_SHAPES (pudo perder formas; pruebas).
var last_build_truncated: bool = false
## JUG-187: cuerpos de solo mapas de alturas (RID -> WeakRef) que salen de las consultas de los trozos.
var _height_bodies: Dictionary = {}
## JUG-187: cuerpos con HEIGHTS_META (trincheras; RID -> WeakRef), también fuera de las consultas.
var _meta_bodies: Dictionary = {}
## JUG-187: cuerpos fijos de solo mallas (RID -> WeakRef), también fuera de las consultas.
var _mesh_bodies: Dictionary = {}
var _excluded_rids: Array[RID] = []
var _no_rids: Array[RID] = []
## JUG-187: instance id de la forma -> map_data (ver _heights_of).
var _heights_cache: Dictionary = {}
var _heights_watched: Dictionary = {}
var _heights_top: Dictionary = {}
## JUG-187: instance id de la forma -> {Vector2i columna de trozos: [suelos, márgenes]} (_terrain_columns).
var _columns_cache: Dictionary = {}
## JUG-187: ver _compute_excluded_top (NAN: por calcular).
var _excluded_top: float = NAN


func setup(world: Node3D, mask: int = 1) -> void:
	_world = world
	collision_mask = mask
	_query.collision_mask = mask
	_query.collide_with_areas = false
	_query.collide_with_bodies = true
	_box.size = Vector3.ONE * (CHUNK_M + 2.0 * MARGIN)
	_query.shape = _box


func is_ready() -> bool:
	return _world != null and _world.is_inside_tree()


static func cell_of(point: Vector3) -> Vector3i:
	return Vector3i(floori(point.x / CELL), floori(point.y / CELL), floori(point.z / CELL))


static func cell_center(cell: Vector3i) -> Vector3:
	return (Vector3(cell) + Vector3.ONE * 0.5) * CELL


func is_solid(point: Vector3) -> bool:
	return is_cell_solid(cell_of(point))


func is_cell_solid(cell: Vector3i) -> bool:
	var key := Vector3i(floori(float(cell.x) / CHUNK), floori(float(cell.y) / CHUNK), floori(float(cell.z) / CHUNK))
	var data: Variant = _chunk(key)
	if data == null:
		return false
	var local := cell - key * CHUNK
	return (data as PackedByteArray)[(local.y * CHUNK + local.z) * CHUNK + local.x] != 0


## JUG-123: avisa qué zona (mundo) cambió, para quien copia lo sólido a otro lado (el fluido del humo).
signal changed(box: AABB)

const _EMPTY_CHUNK_SIZE: int = CHUNK * CHUNK * CHUNK
var _empty_chunk := PackedByteArray()
var _full_layer := PackedByteArray()
var _zero_layer := PackedByteArray()


## JUG-123: los bytes de un trozo (16³, x más rápido, luego z, luego y; 0 libre). Lo arma si hace falta.
## Un trozo sin nada sólido devuelve ceros.
func chunk_bytes(key: Vector3i) -> PackedByteArray:
	var data: Variant = _chunk(key)
	if data == null:
		if _empty_chunk.is_empty():
			_empty_chunk.resize(_EMPTY_CHUNK_SIZE)
		return _empty_chunk
	return data


## Vuelve a armar los trozos que toca `box` (mundo) la próxima vez que se consulten.
func invalidate(box: AABB) -> void:
	# Las alturas guardadas no se borran: cambian con la forma (`changed`, _on_height_shape_changed).
	_excluded_top = NAN
	if not _columns_cache.is_empty():
		var c0 := _chunk_key(box.position - Vector3.ONE * MARGIN)
		var c1 := _chunk_key(box.end + Vector3.ONE * MARGIN)
		if (c1.x - c0.x + 1) * (c1.z - c0.z + 1) > 4096:
			_columns_cache.clear()
		else:
			for cache: Dictionary in _columns_cache.values():
				for cz in range(c0.z, c1.z + 1):
					for cx in range(c0.x, c1.x + 1):
						cache.erase(Vector2i(cx, cz))
	changed.emit(box)
	var low := _chunk_key(box.position - Vector3.ONE * MARGIN)
	var high := _chunk_key(box.end + Vector3.ONE * MARGIN)
	var span := high - low + Vector3i.ONE
	# JUG-178: una caja chica recorre sus trozos; recorrer todos los guardados (20 000 tras unas bombas)
	# costaba ~5 ms por cada trinchera rehecha.
	if span.x * span.y * span.z < _chunks.size():
		for z in range(low.z, high.z + 1):
			for y in range(low.y, high.y + 1):
				for x in range(low.x, high.x + 1):
					var key := Vector3i(x, y, z)
					_chunks.erase(key)
					_built_at.erase(key)
		return
	for key: Vector3i in _chunks.keys():
		if key.x >= low.x and key.y >= low.y and key.z >= low.z and key.x <= high.x and key.y <= high.y and key.z <= high.z:
			_chunks.erase(key)
			_built_at.erase(key)


func invalidate_all() -> void:
	_heights_cache.clear()
	_excluded_top = NAN
	_columns_cache.clear()
	changed.emit(AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6))
	_chunks.clear()
	_built_at.clear()


func chunk_count() -> int:
	return _chunks.size()


## Mueve `from` por `delta` sin entrar en lo sólido, en pasos de como mucho CELL (lo sólido mide al
## menos CELL + 2 MARGIN de grueso: no se salta). Si choca, se
## queda en el último punto libre y `hit_normal` dice por qué eje chocó (hacia fuera de lo sólido);
## si no, `hit_normal` es cero. Prueba eje por eje para deslizar por la pared o el suelo.
var hit_normal: Vector3 = Vector3.ZERO


func sweep(from: Vector3, delta: Vector3) -> Vector3:
	hit_normal = Vector3.ZERO
	var length := delta.length()
	if length <= 0.0:
		return from
	var steps := maxi(1, ceili(length / CELL))
	var step := delta / float(steps)
	var point := from
	# JUG-135: el trozo de la celda anterior casi siempre es el mismo: no se busca otra vez.
	var last_key := Vector3i(0x7fffffff, 0, 0)
	var last_data: Variant = null
	var i := 0
	while i < steps:
		i += 1
		var next := point + step
		var cell := cell_of(next)
		var key := Vector3i(floori(float(cell.x) / CHUNK), floori(float(cell.y) / CHUNK), floori(float(cell.z) / CHUNK))
		if key != last_key:
			last_key = key
			last_data = _chunk(key)
		if last_data == null:
			point = next
			# JUG-187: en un trozo vacío, los pasos que seguro siguen dentro (con dos de margen) solo suman
			# (las mismas sumas, el mismo punto final), sin buscar celda ni trozo.
			var inside := steps - i
			for axis in 3:
				if step[axis] > 0.0:
					inside = mini(inside, floori(((key[axis] + 1) * CHUNK_M - point[axis]) / step[axis]) - 2)
				elif step[axis] < 0.0:
					inside = mini(inside, floori((point[axis] - key[axis] * CHUNK_M) / -step[axis]) - 2)
			if inside > 0:
				for j in inside:
					point += step
				i += inside
			continue
		var local := cell - key * CHUNK
		if (last_data as PackedByteArray)[(local.y * CHUNK + local.z) * CHUNK + local.x] == 0:
			point = next
			continue
		# Choca: desliza por los ejes libres y anota la normal de los bloqueados.
		var moved := point
		for axis in 3:
			if step[axis] == 0.0:
				continue
			var trial := moved
			trial[axis] += step[axis]
			if is_solid(trial):
				hit_normal[axis] = -signf(step[axis])
				step[axis] = 0.0
			else:
				moved = trial
		point = moved
		if step == Vector3.ZERO:
			break
	if hit_normal != Vector3.ZERO:
		hit_normal = hit_normal.normalized()
	return point


## JUG-187: al cargar, arma la columna de trozos de `point` (el terreno y los parches salen en su consulta y
## quedan anotados) y el alto de lo anotado (casillas de las mallas): lo que si no pagaba la primera explosión
## (~15 ms). Lo armado es lo mismo que se armaría después.
func warm_up(point: Vector3) -> void:
	if not is_ready():
		return
	for k in range(-3, 4):
		_chunk(_chunk_key(point + Vector3.UP * (k * CHUNK_M)))
	if fast_terrain and is_nan(_excluded_top):
		_mesh_list_ready = false
		_excluded_top = _compute_excluded_top()


## JUG-191: empieza (`on`) o termina una tanda de consultas de un efecto que puede esperar. Con `budget`, pasado
## el presupuesto del cuadro no se arman trozos nuevos; siempre, una malla grande nueva se prepara en otro hilo en
## vez de esperarla (ver _bins_of). Al empezar borra `starved`; al terminar devuelve si alguna consulta se quedó
## sin lo que necesitaba (su respuesta no vale y hay que repetirla otro cuadro).
func thrift(on: bool, budget: bool = true) -> bool:
	thrifty = on and (frame_budget_usec > 0 or not budget)
	_thrift_budget = budget
	var was := starved
	starved = false
	return was


## JUG-187: true si en este cuadro todavía queda presupuesto para armar trozos (o no hay presupuesto).
func budget_left() -> bool:
	if frame_budget_usec <= 0:
		return true
	if Engine.get_process_frames() != _budget_frame:
		return true
	return _frame_usec < frame_budget_usec * effort()


## JUG-304: cuánto pueden gastar los efectos en este cuadro. Si el anterior ya fue lento, la mitad: el juego da varios pasos
## seguidos para alcanzar el tiempo real y los efectos no tienen que alargarlo más. Lo que falta sigue en el próximo.
const SLOW_FRAME_S: float = 0.02
static var _effort: float = 1.0
static var _effort_frame: int = -1


static func effort() -> float:
	var frame := Engine.get_process_frames()
	if frame != _effort_frame:
		_effort_frame = frame
		var loop := Engine.get_main_loop() as SceneTree
		_effort = 0.5 if loop != null and loop.root.get_process_delta_time() > SLOW_FRAME_S else 1.0
	return _effort


func _spend(t0: int) -> void:
	var spent := Time.get_ticks_usec() - t0
	build_usec += spent
	var frame := Engine.get_process_frames()
	if frame != _budget_frame:
		_budget_frame = frame
		_frame_usec = 0
	_frame_usec += spent


## JUG-328: a dónde llega lo que va de `from` en línea recta por `move`, con un rayo del motor de física; `hit_normal` como en
## `sweep` (cero: no chocó). No desliza: para lo que rebota o se para. Recorrer la rejilla celda por celda desde un guion (y
## armar los trozos que faltan) era lo que más costaba de una explosión.
const SURFACE_GAP_M: float = 0.02
var _ray := PhysicsRayQueryParameters3D.new()


func fly(from: Vector3, move: Vector3) -> Vector3:
	hit_normal = Vector3.ZERO
	if not is_ready() or move == Vector3.ZERO:
		return from + move
	_ray.from = from
	_ray.to = from + move
	_ray.collision_mask = collision_mask
	var hit := _world.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return from + move
	hit_normal = hit["normal"]
	return (hit["position"] as Vector3) + hit_normal * SURFACE_GAP_M


## JUG-329: el espacio físico donde choca `fly`, para el código en C++.
func space() -> PhysicsDirectSpaceState3D:
	return _world.get_world_3d().direct_space_state


## JUG-135 (D329): true si en toda la caja (mundo) no hay nada sólido: todos los trozos que toca están
## vacíos. Barato (un trozo mide CHUNK_M): sirve para saltarse barridos en el aire.
func region_is_empty(box: AABB) -> bool:
	var low := _chunk_key(box.position)
	var high := _chunk_key(box.end)
	for y in range(low.y, high.y + 1):
		for z in range(low.z, high.z + 1):
			for x in range(low.x, high.x + 1):
				if _chunk(Vector3i(x, y, z)) != null:
					return false
	return true


## Distancia libre (m) desde `point` en `direction` hasta lo sólido, mirando hasta `max_distance`.
func clearance(point: Vector3, direction: Vector3, max_distance: float) -> float:
	var steps := maxi(1, ceili(max_distance / CELL))
	var step := direction.normalized() * (max_distance / steps)
	for i in range(1, steps + 1):
		if is_solid(point + step * i):
			return (i - 1) * max_distance / steps
	return max_distance


## JUG-122: sitio libre (m) en el plano de un cartel que mira a la cámara (`right`, `up`: sus ejes en el
## mundo), mirando en 8 direcciones hasta `reach`. Un cartel de radio mayor asomaría por detrás de una
## pared o de un tejado.
func plane_clearance(point: Vector3, right: Vector3, up: Vector3, reach: float) -> float:
	var room := reach
	for direction: Vector3 in [right, -right, up, -up, (right + up) * 0.7071, (right - up) * 0.7071,
			(-right + up) * 0.7071, (-right - up) * 0.7071]:
		room = minf(room, clearance(point, direction, room))
		if room <= 0.0:
			break
	return room


static func _chunk_key(point: Vector3) -> Vector3i:
	return Vector3i(floori(point.x / CHUNK_M), floori(point.y / CHUNK_M), floori(point.z / CHUNK_M))


func _chunk(key: Vector3i) -> Variant:
	if _chunks.has(key):
		var age := Time.get_ticks_msec() - int(_built_at.get(key, 0))
		if STALE_SECONDS > 0.0 and age > STALE_SECONDS * 1000.0 and _may_refresh():
			_build(key)
		return _chunks.get(key)
	# JUG-191: un efecto con presupuesto (`thrifty`) que ya lo gastó no arma el trozo: lo anota en `starved` y
	# descarta lo que estaba mirando (lo repite el cuadro siguiente con el trozo armado).
	if thrifty and _thrift_budget and not budget_left():
		starved = true
		return null
	_build(key)
	return _chunks.get(key)


func _may_refresh() -> bool:
	var frame := Engine.get_process_frames()
	if frame != _refresh_frame:
		_refresh_frame = frame
		_refreshed_this_frame = 0
	if _refreshed_this_frame >= REFRESH_PER_FRAME:
		return false
	_refreshed_this_frame += 1
	return true


## JUG-330: el trozo que se está armando, en C++ (native/src/chunk_raster.cpp); null: las cuentas de este guion.
var _native: RefCounted
static var _tools: RefCounted


## Las cuentas sin estado de ChunkRaster (también desde otro hilo), o null.
static func _native_tools() -> RefCounted:
	if _tools == null:
		_tools = NativeCode.make(&"ChunkRaster")
	return _tools if NativeCode.enabled else null


func _query_shapes() -> Array[Dictionary]:
	return _world.get_world_3d().direct_space_state.intersect_shape(_query, MAX_SHAPES)


func _build(key: Vector3i) -> void:
	if _native == null or not NativeCode.enabled:
		_native = NativeCode.make(&"ChunkRaster")
	var t0 := Time.get_ticks_usec()
	chunks_built += 1
	_built_at[key] = Time.get_ticks_msec()
	_chunks[key] = null
	if not is_ready():
		return
	var starved_before := starved
	starved = false
	var origin := Vector3(key) * CHUNK_M
	_query.transform = Transform3D(Basis.IDENTITY, origin + Vector3.ONE * CHUNK_M * 0.5)
	# JUG-187: el terreno (cuerpos de solo mapas de alturas) se resuelve aparte si se puede decidir sin la
	# consulta; si no, la consulta completa, como siempre.
	var terrain: Array = _terrain_pass(origin) if fast_terrain else []
	var fast := not terrain.is_empty()
	_query.exclude = _excluded_rids if fast else _no_rids
	var hits := _query_shapes()
	query_hits += hits.size()
	last_build_truncated = hits.size() >= MAX_SHAPES
	if hits.is_empty() and terrain.size() <= 1:
		if starved:
			_chunks.erase(key)
			_built_at.erase(key)
		starved = starved or starved_before
		_spend(t0)
		return
	var data := PackedByteArray()
	var any := false
	if _native != null:
		_native.call(&"begin", origin)
	# Primero el terreno: si es lo primero que se marca, sus capas se arman de una vez (_tops_bytes).
	for k in range(1, terrain.size()):
		if terrain[k][0] != &"tops":
			continue
		var tops: PackedInt32Array = terrain[k][1]
		if _native != null:
			_native.call(&"tops", tops)
		elif not any:
			var fresh := _tops_bytes(tops)
			if not fresh.is_empty():
				data = fresh
				any = true
		elif _raster_tops(data, tops):
			any = true
	if data.is_empty() and _native == null:
		data.resize(CHUNK * CHUNK * CHUNK)
	for k in range(1, terrain.size()):
		if terrain[k][0] == &"mesh" and _raster_binned(data, origin, terrain[k][1], terrain[k][2]):
			any = true
	# La consulta puede devolver la misma forma varias veces (una por triángulo de una malla o un mapa
	# de alturas): cada forma se rasteriza una vez.
	var seen := {}
	for hit in hits:
		var key_shape := Vector2i(int(hit["collider_id"]), int(hit["shape"]))
		if seen.has(key_shape):
			continue
		seen[key_shape] = true
		var body := hit.get("collider") as CollisionObject3D
		if body == null or (body is RigidBody3D and not (body as RigidBody3D).freeze and not (body as RigidBody3D).sleeping):
			continue
		if body.has_meta(HEIGHTS_META):
			register_heights(body)
			var grid_key := Vector2i(int(hit["collider_id"]), -1)
			if not seen.has(grid_key):
				seen[grid_key] = true
				if _native != null:
					_native.call(&"grid", key, body.get_meta(HEIGHTS_META))
				elif _raster_heights(data, key, body.get_meta(HEIGHTS_META)):
					any = true
			continue
		var owner_id := body.shape_find_owner(int(hit["shape"]))
		var owner := body.shape_owner_get_owner(owner_id) as CollisionShape3D
		if owner == null or owner.disabled or owner.shape == null:
			continue
		if fast_terrain and (owner.shape is HeightMapShape3D or owner.shape is ConcavePolygonShape3D) \
				and not _height_bodies.has(body.get_rid()) and not _mesh_bodies.has(body.get_rid()):
			_register_height_body(body)
		if _rasterize(data, origin, owner.shape, owner.global_transform):
			any = true
	if _native != null:
		any = _native.call(&"is_marked")
		if any:
			data = _native.call(&"result")
	if starved:
		# JUG-191: faltó una malla todavía en otro hilo: el trozo no está completo, se rearma luego.
		_chunks.erase(key)
		_built_at.erase(key)
	elif any:
		_chunks[key] = data
	starved = starved or starved_before
	_spend(t0)




## JUG-187: si `body` es un cuerpo fijo hecho solo de mapas de alturas (el terreno) o solo de mallas (los parches
## del terreno, los caminos), lo anota para sacarlo de las consultas de los trozos: cada triángulo suyo era un
## resultado (~50 diccionarios por trozo, y la consulta llegaba a MAX_SHAPES y perdía formas).
func _register_height_body(body: CollisionObject3D) -> void:
	if not body is StaticBody3D or body.has_meta(HEIGHTS_META):
		return
	var kind := ""
	for owner_id in body.get_shape_owners():
		var owner := body.shape_owner_get_owner(owner_id) as CollisionShape3D
		if owner == null:
			return
		if owner.disabled or owner.shape == null:
			continue
		var this := "heights" if owner.shape is HeightMapShape3D else "mesh" if owner.shape is ConcavePolygonShape3D else "other"
		if this == "other" or (not kind.is_empty() and this != kind):
			return
		kind = this
	if kind.is_empty():
		return
	if kind == "heights":
		_height_bodies[body.get_rid()] = weakref(body)
	else:
		_mesh_bodies[body.get_rid()] = weakref(body)
	_watch_shapes(body)
	_excluded_rids.append(body.get_rid())
	_excluded_top = NAN


## JUG-319: anota un cuerpo con HEIGHTS_META. Quien los crea (TrenchService) avisa al ponerlos: descubrirlos en la consulta
## devolvía un resultado por triángulo, y la primera bomba junto a una trinchera los descubría todos en el mismo cuadro.
func register_heights(body: CollisionObject3D) -> void:
	if not fast_terrain or not body is StaticBody3D or _meta_bodies.has(body.get_rid()):
		return
	_meta_bodies[body.get_rid()] = weakref(body)
	_watch_shapes(body)
	_excluded_rids.append(body.get_rid())
	_excluded_top = NAN


## JUG-187: si cambian las formas de un cuerpo anotado (hijos nuevos o que se van), hay que recalcular.
func _watch_shapes(body: CollisionObject3D) -> void:
	if not body.child_entered_tree.is_connected(_on_excluded_shapes_changed):
		body.child_entered_tree.connect(_on_excluded_shapes_changed)
		body.child_exiting_tree.connect(_on_excluded_shapes_changed)


## JUG-187: map_data del mapa de alturas (leerlo copia todo el arreglo: 66 KB por tesela). Se guarda hasta que
## la forma cambia (`changed`).
func _heights_of(shape: HeightMapShape3D) -> PackedFloat32Array:
	var id := shape.get_instance_id()
	if _heights_cache.has(id):
		return _heights_cache[id]
	var heights := shape.map_data
	_heights_cache[id] = heights
	var top := -INF
	for h in heights:
		top = maxf(top, h)
	_heights_top[id] = top
	if not _heights_watched.has(id):
		_heights_watched[id] = true
		shape.changed.connect(_on_height_shape_changed.bind(id))
	return heights


func _on_height_shape_changed(id: int) -> void:
	_heights_cache.erase(id)
	_excluded_top = NAN
	_columns_cache.erase(id)


func _forget_height_body(rid: RID) -> void:
	_height_bodies.erase(rid)
	_meta_bodies.erase(rid)
	_mesh_bodies.erase(rid)
	_excluded_rids.erase(rid)
	_excluded_top = NAN


## JUG-187: decide sin la consulta de física qué hace cada mapa de alturas anotado en el trozo de esquina
## `origin`. Devuelve [] si alguno queda dudoso (decide la consulta completa, como siempre), o [true, [forma,
## altos de las columnas], ...] con los que marcan algo. La consulta de Jolt solo informa los triángulos que
## cortan su caja (el trozo más MARGIN). Sin consulta se sabe que:
## - la forma no cuenta si su planta no toca la caja, si la superficie queda toda por encima de la caja (un
##   trozo enterrado no la toca y queda vacío, como siempre) o si queda tan baja que no marcaría ninguna celda
##   aunque la tocara;
## - la toca seguro si alguna columna del trozo tiene la superficie dentro de la caja, lejos de sus caras.
## Lo demás (la superficie pegada a la cara de arriba, formas giradas o alturas raras), dudoso.
func _terrain_pass(origin: Vector3) -> Array:
	if _excluded_rids.is_empty():
		return []
	var out: Array = [true]
	var low := origin - Vector3.ONE * MARGIN
	var high := origin + Vector3.ONE * (CHUNK_M + MARGIN)
	# Por encima de todo lo anotado (trozos en el aire, la mayoría): nada que mirar.
	if is_nan(_excluded_top):
		_mesh_list_ready = false
		_excluded_top = _compute_excluded_top()
	if low.y > _excluded_top + CELL:
		return out
	if not _meta_pass(origin, low, high, out):
		return []
	if not _mesh_pass(origin, out):
		return []
	for rid: RID in _height_bodies.keys():
		var body := (_height_bodies[rid] as WeakRef).get_ref() as CollisionObject3D
		if body == null or not body.is_inside_tree():
			_forget_height_body(rid)
			return []
		if (body.collision_layer & collision_mask) == 0:
			continue
		for owner_id in body.get_shape_owners():
			var owner := body.shape_owner_get_owner(owner_id) as CollisionShape3D
			if owner == null:
				_forget_height_body(rid)
				return []
			if owner.disabled or owner.shape == null:
				continue
			var shape := owner.shape as HeightMapShape3D
			if shape == null:
				_forget_height_body(rid)
				return []
			var xform := owner.global_transform
			if xform.basis != Basis.IDENTITY:
				return []
			var width := shape.map_width
			var depth := shape.map_depth
			var t := xform.origin
			var gx0 := low.x - t.x + (width - 1) * 0.5
			var gx1 := high.x - t.x + (width - 1) * 0.5
			var gz0 := low.z - t.z + (depth - 1) * 0.5
			var gz1 := high.z - t.z + (depth - 1) * 0.5
			if gx1 < -TERRAIN_TOL or gz1 < -TERRAIN_TOL or gx0 > width - 1 + TERRAIN_TOL or gz0 > depth - 1 + TERRAIN_TOL:
				continue
			var heights := _heights_of(shape)
			if heights.size() < width * depth or width < 2 or depth < 2:
				return []
			# Toda la forma más baja que lo que marcaría una columna (trozos en el aire): nada que mirar.
			if float(_heights_top[shape.get_instance_id()]) + t.y < low.y + CELL * 0.5 - 0.001:
				continue
			# Alturas de los vértices de las celdas que tocan la planta: acotan la superficie dentro de ella.
			var lo := INF
			var hi := -INF
			for iz in range(clampi(floori(gz0), 0, depth - 1), clampi(ceili(gz1), 0, depth - 1) + 1):
				var row := iz * width
				for ix in range(clampi(floori(gx0), 0, width - 1), clampi(ceili(gx1), 0, width - 1) + 1):
					var h := heights[row + ix]
					if is_nan(h) or is_inf(h):
						return []
					lo = minf(lo, h)
					hi = maxf(hi, h)
			var tol := TERRAIN_TOL + (hi - lo) / 128.0
			if lo + t.y > high.y + tol:
				continue
			# Una columna marca celdas si su suelo pasa de la caja (low.y = origin.y - MARGIN) en media celda.
			if hi + t.y < low.y + CELL * 0.5 - 0.001:
				continue
			var tops := _heightmap_tops(origin, shape, xform, heights, low.y, high.y, true)
			if tops.is_empty() or tops[tops.size() - 1] != 1:
				return []
			tops.resize(CHUNK * CHUNK)
			out.append([&"tops", tops])
	return out


## JUG-187: alto (mundo) por encima del cual ningún cuerpo anotado marca nada (INF si no se sabe). Se vuelve a
## calcular tras cada invalidación, cambio de un mapa de alturas o de las formas de un cuerpo anotado.
func _compute_excluded_top() -> float:
	var top := -INF
	for rid: RID in _height_bodies.keys():
		var body := (_height_bodies[rid] as WeakRef).get_ref() as CollisionObject3D
		if body == null or not body.is_inside_tree():
			return INF
		for owner_id in body.get_shape_owners():
			var owner := body.shape_owner_get_owner(owner_id) as CollisionShape3D
			if owner == null or not owner.shape is HeightMapShape3D:
				return INF
			if owner.disabled:
				continue
			var xform := owner.global_transform
			if xform.basis != Basis.IDENTITY:
				return INF
			_heights_of(owner.shape as HeightMapShape3D)
			top = maxf(top, float(_heights_top[owner.shape.get_instance_id()]) + xform.origin.y + MARGIN)
	for rid: RID in _meta_bodies.keys():
		var body := (_meta_bodies[rid] as WeakRef).get_ref() as CollisionObject3D
		if body == null or not body.is_inside_tree() or not body.has_meta(HEIGHTS_META):
			return INF
		var grid: Dictionary = body.get_meta(HEIGHTS_META)
		if not grid.is_empty():
			top = maxf(top, float(grid.get("top", INF)) + MARGIN)
	for rid: RID in _mesh_bodies.keys():
		var body := (_mesh_bodies[rid] as WeakRef).get_ref() as CollisionObject3D
		if body == null or not body.is_inside_tree():
			return INF
		for owner_id in body.get_shape_owners():
			var owner := body.shape_owner_get_owner(owner_id) as CollisionShape3D
			if owner == null or not owner.shape is ConcavePolygonShape3D:
				return INF
			if owner.disabled:
				continue
			var binned := _bins_of(owner.shape as ConcavePolygonShape3D, owner.global_transform)
			if binned.is_empty():
				return INF
			top = maxf(top, float(binned["top"]) + MARGIN)
	return top


func _on_excluded_shapes_changed(_node: Node = null) -> void:
	_excluded_top = NAN


## JUG-187: lo mismo que _terrain_pass con los cuerpos con HEIGHTS_META (trincheras): su rejilla es el alto de
## su malla en el centro de cada columna. No cuentan si la rejilla no toca el trozo o no marcaría nada; los
## toca seguro la consulta si alguna columna tiene ese alto dentro de la caja, lejos de sus caras. Añade a
## `out` los altos de las columnas de los que marcan algo; false si alguno queda dudoso.
func _meta_pass(origin: Vector3, low: Vector3, high: Vector3, out: Array) -> bool:
	var key := _chunk_key(origin + Vector3.ONE * CHUNK_M * 0.5)
	for rid: RID in _meta_bodies.keys():
		var body := (_meta_bodies[rid] as WeakRef).get_ref() as CollisionObject3D
		if body == null or not body.is_inside_tree() or not body.has_meta(HEIGHTS_META):
			_forget_height_body(rid)
			return false
		if (body.collision_layer & collision_mask) == 0:
			continue
		var grid: Dictionary = body.get_meta(HEIGHTS_META)
		if grid.is_empty():
			continue
		var heights: PackedFloat32Array = grid["heights"]
		var ix0: int = grid["ix"]
		var iz0: int = grid["iz"]
		var nx: int = grid["nx"]
		var nz: int = grid["nz"]
		var base_x := key.x * CHUNK - ix0
		var base_z := key.z * CHUNK - iz0
		if base_x + CHUNK <= 0 or base_z + CHUNK <= 0 or base_x >= nx or base_z >= nz:
			continue
		var origin_y := key.y * CHUNK_M
		# Toda la rejilla por debajo de lo que marcaría una columna: nada (el trozo queda por encima).
		if float(grid.get("top", INF)) + MARGIN < origin_y:
			continue
		var tops := PackedInt32Array()
		tops.resize(CHUNK * CHUNK)
		tops.fill(-1)
		var marks := false
		var inside := false
		for z in range(maxi(0, -base_z), mini(CHUNK, nz - base_z)):
			var row := (base_z + z) * nx
			for x in range(maxi(0, -base_x), mini(CHUNK, nx - base_x)):
				var h := heights[row + base_x + x]
				if is_nan(h):
					continue
				var top := mini(CHUNK - 1, floori((h + MARGIN - origin_y) / CELL))
				tops[z * CHUNK + x] = top
				if top >= 0:
					marks = true
				if h > low.y + TERRAIN_TOL and h < high.y - TERRAIN_TOL:
					inside = true
		if not marks:
			continue
		if not inside:
			return false
		out.append([&"tops", tops])
	return true


## JUG-187: las mallas de los cuerpos anotados con algún triángulo cerca del trozo (sus casillas). Se rasterizan
## sin preguntar a la consulta: una celda solo se marca si un triángulo pasa a menos de MARGIN de su centro, y
## entonces ese triángulo entra en la caja de la consulta (la tocaría seguro). Añade [&"mesh", forma,
## transformación] a `out`; false si un cuerpo cambió de formas (decide la consulta completa).
## JUG-330: las mallas de los cuerpos anotados ([forma de colisión, malla, sitio, casillas]), para no recorrer todos los cuerpos
## en cada trozo. Vale hasta que algo avisa un cambio (como `_excluded_top`) o una dejó de ser la misma.
var _mesh_list: Array[Array] = []
var _mesh_list_ready: bool = false


## True si la lista guardada sirvió para el trozo `key`.
func _mesh_list_pass(key: Vector3i, out: Array) -> bool:
	if not _mesh_list_ready:
		return false
	var found: Array = []
	for entry in _mesh_list:
		if not (entry[3] as Dictionary).has(key):
			continue
		var owner: Variant = entry[0]
		if not is_instance_valid(owner) or not (owner as CollisionShape3D).is_inside_tree() or (owner as CollisionShape3D).disabled \
				or (owner as CollisionShape3D).shape != entry[1] or not (owner as CollisionShape3D).global_transform.is_equal_approx(entry[2]):
			_mesh_list_ready = false
			return false
		found.append([&"mesh", entry[1], entry[2]])
	out.append_array(found)
	return true


func _mesh_pass(origin: Vector3, out: Array) -> bool:
	if _mesh_bodies.is_empty():
		return true
	var key := _chunk_key(origin + Vector3.ONE * CHUNK_M * 0.5)
	if _mesh_list_pass(key, out):
		return true
	var list: Array[Array] = []
	for rid: RID in _mesh_bodies.keys():
		var body := (_mesh_bodies[rid] as WeakRef).get_ref() as CollisionObject3D
		if body == null or not body.is_inside_tree():
			_forget_height_body(rid)
			return false
		if (body.collision_layer & collision_mask) == 0:
			continue
		for owner_id in body.get_shape_owners():
			var owner := body.shape_owner_get_owner(owner_id) as CollisionShape3D
			if owner == null:
				_forget_height_body(rid)
				return false
			if owner.disabled or owner.shape == null:
				continue
			var shape := owner.shape as ConcavePolygonShape3D
			if shape == null:
				_forget_height_body(rid)
				return false
			var xform := owner.global_transform
			var entry := _bins_of(shape, xform)
			if entry.is_empty():
				return true # (la lista queda sin guardar) JUG-191: malla en otro hilo; el trozo se descarta (starved) y se rearma luego.
			list.append([owner, shape, xform, entry["bins"]])
			if (entry["bins"] as Dictionary).has(key):
				out.append([&"mesh", shape, xform])
	_mesh_list = list
	_mesh_list_ready = true
	return true


## Marca en `data` (trozo con esquina `origin`) las celdas de `shape` en `xform`. Devuelve si marcó alguna.
func _rasterize(data: PackedByteArray, origin: Vector3, shape: Shape3D, xform: Transform3D) -> bool:
	if shape is BoxShape3D:
		return _raster_box(data, origin, xform, (shape as BoxShape3D).size * 0.5)
	if shape is HeightMapShape3D:
		return _raster_heightmap(data, origin, shape as HeightMapShape3D, xform)
	if shape is ConcavePolygonShape3D:
		return _raster_binned(data, origin, shape as ConcavePolygonShape3D, xform)
	if shape is ConvexPolygonShape3D:
		return _raster_convex(data, origin, shape as ConvexPolygonShape3D, xform)
	if shape is SphereShape3D:
		var r := (shape as SphereShape3D).radius
		return _raster_capsule(data, origin, xform.origin, xform.origin, r * xform.basis.get_scale().x)
	if shape is CapsuleShape3D:
		var capsule := shape as CapsuleShape3D
		var half := maxf(capsule.height * 0.5 - capsule.radius, 0.0)
		return _raster_capsule(data, origin, xform * Vector3(0, -half, 0), xform * Vector3(0, half, 0), capsule.radius)
	if shape is CylinderShape3D:
		var cylinder := shape as CylinderShape3D
		return _raster_box(data, origin, xform, Vector3(cylinder.radius, cylinder.height * 0.5, cylinder.radius))
	if shape is WorldBoundaryShape3D:
		var plane := xform * (shape as WorldBoundaryShape3D).plane
		return _raster_where(data, origin, func(p: Vector3) -> bool: return plane.distance_to(p) <= MARGIN)
	var type := shape.get_class()
	if not _warned.has(type):
		_warned[type] = true
		push_warning("SolidField: forma %s sin rasterizar (el humo la atravesará)" % type)
	return false


## Celdas del trozo cuyo centro está a menos de MARGIN de la caja (local, medias medidas `half`).
func _raster_box(data: PackedByteArray, origin: Vector3, xform: Transform3D, half: Vector3) -> bool:
	if _native != null:
		_native.call(&"box", xform, half)
		return true
	var inverse := xform.affine_inverse()
	var scale := xform.basis.get_scale()
	var grown := half + Vector3(MARGIN / maxf(scale.x, 0.001), MARGIN / maxf(scale.y, 0.001), MARGIN / maxf(scale.z, 0.001))
	var bounds := xform * AABB(-grown, grown * 2.0)
	var range_cells := _cells_in(origin, bounds)
	if range_cells.is_empty():
		return false
	var low: Vector3i = range_cells[0]
	var high: Vector3i = range_cells[1]
	var any := false
	for y in range(low.y, high.y + 1):
		for z in range(low.z, high.z + 1):
			for x in range(low.x, high.x + 1):
				var p := inverse * (origin + (Vector3(x, y, z) + Vector3.ONE * 0.5) * CELL)
				if absf(p.x) <= grown.x and absf(p.y) <= grown.y and absf(p.z) <= grown.z:
					data[(y * CHUNK + z) * CHUNK + x] = 1
					any = true
	return any


func _raster_capsule(data: PackedByteArray, origin: Vector3, a: Vector3, b: Vector3, radius: float) -> bool:
	if _native != null:
		_native.call(&"capsule", a, b, radius)
		return true
	var r := radius + MARGIN
	var bounds := AABB(a, Vector3.ZERO).expand(b).grow(r)
	var range_cells := _cells_in(origin, bounds)
	if range_cells.is_empty():
		return false
	var low: Vector3i = range_cells[0]
	var high: Vector3i = range_cells[1]
	var any := false
	for y in range(low.y, high.y + 1):
		for z in range(low.z, high.z + 1):
			for x in range(low.x, high.x + 1):
				var p := origin + (Vector3(x, y, z) + Vector3.ONE * 0.5) * CELL
				if Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p) <= r:
					data[(y * CHUNK + z) * CHUNK + x] = 1
					any = true
	return any


## Mapa de alturas: sólido todo lo que queda por debajo del suelo (más MARGIN).
func _raster_heightmap(data: PackedByteArray, origin: Vector3, shape: HeightMapShape3D, xform: Transform3D) -> bool:
	return _raster_tops(data, _heightmap_tops(origin, shape, xform, shape.map_data))


## Marca en `data` cada columna (índice z * CHUNK + x) hasta su alto.
func _raster_tops(data: PackedByteArray, tops: PackedInt32Array) -> bool:
	if _native != null:
		_native.call(&"tops", tops)
		return true
	var any := false
	for i in tops.size():
		for y in range(0, tops[i] + 1):
			data[y * CHUNK * CHUNK + i] = 1
			any = true
	return any


## JUG-187: los bytes de un trozo con solo esas columnas (vacío si no marcan nada). Lo mismo que _raster_tops
## sobre un trozo vacío, pero por capas: una capa llena o vacía se copia de una vez.
func _tops_bytes(tops: PackedInt32Array) -> PackedByteArray:
	var out := PackedByteArray()
	var lowest := CHUNK
	var highest := -1
	for top in tops:
		lowest = mini(lowest, top)
		highest = maxi(highest, top)
	if highest < 0:
		return out
	if _full_layer.is_empty():
		_full_layer.resize(CHUNK * CHUNK)
		_full_layer.fill(1)
		_zero_layer.resize(CHUNK * CHUNK)
	for y in CHUNK:
		if y <= lowest:
			out.append_array(_full_layer)
		elif y > highest:
			out.append_array(_zero_layer)
		else:
			var layer := PackedByteArray()
			layer.resize(CHUNK * CHUNK)
			for i in tops.size():
				if tops[i] >= y:
					layer[i] = 1
			out.append_array(layer)
	return out


## Celda más alta que marca (-1: ninguna) cada columna del trozo (índice z * CHUNK + x); vacío si la forma no
## sirve. JUG-187: con `inside_low` < `inside_high`, añade al final un 1 si alguna columna de la forma tiene el
## suelo (mundo) entre los dos, lejos de ellos (TERRAIN_TOL más lo desparejo de su celda), o un 0 si no.
func _heightmap_tops(origin: Vector3, shape: HeightMapShape3D, xform: Transform3D, heights: PackedFloat32Array,
		inside_low: float = 0.0, inside_high: float = -1.0, cached: bool = false) -> PackedInt32Array:
	var shape_id := shape.get_instance_id() if cached else 0
	var tops := PackedInt32Array()
	var width := shape.map_width
	var depth := shape.map_depth
	if heights.size() < width * depth or width < 2 or depth < 2:
		return tops
	tops.resize(CHUNK * CHUNK)
	tops.fill(-1)
	var inside := false
	if xform.basis == Basis.IDENTITY:
		inside = _heightmap_tops_moved(tops, origin, xform.origin, width, depth, heights, inside_low, inside_high, shape_id)
		if inside_low < inside_high:
			tops.append(1 if inside else 0)
		return tops
	var inverse := xform.affine_inverse()
	var scale_y := xform.basis.get_scale().y
	for z in CHUNK:
		for x in CHUNK:
			var world := origin + Vector3((x + 0.5) * CELL, 0.0, (z + 0.5) * CELL)
			var local := inverse * world
			# HeightMapShape3D: vértices cada 1 unidad local, centrado en el origen.
			var gx := local.x + (width - 1) * 0.5
			var gz := local.z + (depth - 1) * 0.5
			if gx < 0.0 or gz < 0.0 or gx > width - 1 or gz > depth - 1:
				continue
			var ix := mini(floori(gx), width - 2)
			var iz := mini(floori(gz), depth - 2)
			var fx := gx - ix
			var fz := gz - iz
			var h00 := heights[iz * width + ix]
			var h10 := heights[iz * width + ix + 1]
			var h01 := heights[(iz + 1) * width + ix]
			var h11 := heights[(iz + 1) * width + ix + 1]
			# Triángulos como los de Jolt/Godot: la diagonal de (ix, iz) a (ix + 1, iz + 1).
			var h: float
			if fx >= fz:
				h = h00 + (h10 - h00) * fx + (h11 - h10) * fz
			else:
				h = h00 + (h11 - h01) * fx + (h01 - h00) * fz
			var ground := (xform * Vector3(local.x, h, local.z)).y if scale_y != 0.0 else h
			tops[z * CHUNK + x] = mini(CHUNK - 1, floori((ground + MARGIN - origin.y) / CELL - 0.5))
			var tol := TERRAIN_TOL + (maxf(maxf(h00, h10), maxf(h01, h11)) - minf(minf(h00, h10), minf(h01, h11))) / 128.0
			if ground > inside_low + tol and ground < inside_high - tol and gx > TERRAIN_TOL and gz > TERRAIN_TOL \
					and gx < width - 1 - TERRAIN_TOL and gz < depth - 1 - TERRAIN_TOL:
				inside = true
	if inside_low < inside_high:
		tops.append(1 if inside else 0)
	return tops


## JUG-187: _heightmap_tops con la forma solo desplazada (el terreno): mismas cuentas, en float de 32 bits
## como Vector3 (mismo resultado, bit a bit), pero lo que depende solo de x o de z se calcula una vez.
## Devuelve si alguna columna tiene el suelo entre `inside_low` e `inside_high`.
func _heightmap_tops_moved(tops: PackedInt32Array, origin: Vector3, t: Vector3, width: int, depth: int,
		heights: PackedFloat32Array, inside_low: float, inside_high: float, shape_id: int = 0) -> bool:
	var columns := _terrain_columns(origin, t, width, depth, heights, shape_id)
	var grounds: PackedFloat32Array = columns[0]
	var tols: PackedFloat32Array = columns[1]
	var inside := false
	var check := inside_low < inside_high
	for i in CHUNK * CHUNK:
		var ground := grounds[i]
		if is_nan(ground):
			continue
		tops[i] = mini(CHUNK - 1, floori((ground + MARGIN - origin.y) / CELL - 0.5))
		if check and not inside and tols[i] >= 0.0:
			inside = ground > inside_low + tols[i] and ground < inside_high - tols[i]
	return inside


## JUG-187: suelo (mundo, el mismo float de 32 bits que daba el Vector3) de cada columna del trozo (índice
## z * CHUNK + x; NAN fuera de la forma) y su margen para _terrain_pass (TERRAIN_TOL más lo desparejo de su
## celda, porque Jolt guarda las alturas por bloques con 8 bits; -1 junto al borde de la forma). No depende del
## alto del trozo: se guarda por columna de trozos hasta que la forma cambia o se invalida esa zona.
func _terrain_columns(origin: Vector3, t: Vector3, width: int, depth: int, heights: PackedFloat32Array, shape_id: int) -> Array:
	var column := Vector2i(floori(origin.x / CHUNK_M + 0.5), floori(origin.z / CHUNK_M + 0.5))
	var cache: Dictionary = _columns_cache.get(shape_id, {})
	if cache.has(column):
		return cache[column]
	var tools := _native_tools()
	if tools != null:
		var made: Array = tools.call(&"columns", origin, t, width, depth, heights)
		if shape_id != 0:
			cache[column] = made
			_columns_cache[shape_id] = cache
		return made
	var col_i := PackedInt32Array()
	var col_f := PackedFloat64Array()
	var row_i := PackedInt32Array()
	var row_f := PackedFloat64Array()
	col_i.resize(CHUNK)
	col_f.resize(CHUNK)
	row_i.resize(CHUNK)
	row_f.resize(CHUNK)
	var col_edge := PackedByteArray()
	var row_edge := PackedByteArray()
	col_edge.resize(CHUNK)
	row_edge.resize(CHUNK)
	for k in CHUNK:
		var local := origin + Vector3((k + 0.5) * CELL, 0.0, (k + 0.5) * CELL) - t
		var gx := local.x + (width - 1) * 0.5
		var gz := local.z + (depth - 1) * 0.5
		if gx < 0.0 or gx > width - 1:
			col_i[k] = -1
		else:
			col_i[k] = mini(floori(gx), width - 2)
			col_f[k] = gx - col_i[k]
			col_edge[k] = 1 if gx > TERRAIN_TOL and gx < width - 1 - TERRAIN_TOL else 0
		if gz < 0.0 or gz > depth - 1:
			row_i[k] = -1
		else:
			row_i[k] = mini(floori(gz), depth - 2)
			row_f[k] = gz - row_i[k]
			row_edge[k] = 1 if gz > TERRAIN_TOL and gz < depth - 1 - TERRAIN_TOL else 0
	var grounds := PackedFloat32Array()
	var tols := PackedFloat32Array()
	grounds.resize(CHUNK * CHUNK)
	grounds.fill(NAN)
	tols.resize(CHUNK * CHUNK)
	tols.fill(-1.0)
	for z in CHUNK:
		var iz := row_i[z]
		if iz < 0:
			continue
		var fz := row_f[z]
		var r0 := iz * width
		var r1 := r0 + width
		for x in CHUNK:
			var ix := col_i[x]
			if ix < 0:
				continue
			var fx := col_f[x]
			var h00 := heights[r0 + ix]
			var h10 := heights[r0 + ix + 1]
			var h01 := heights[r1 + ix]
			var h11 := heights[r1 + ix + 1]
			# Triángulos como los de Jolt/Godot: la diagonal de (ix, iz) a (ix + 1, iz + 1).
			var h: float
			if fx >= fz:
				h = h00 + (h10 - h00) * fx + (h11 - h10) * fz
			else:
				h = h00 + (h11 - h01) * fx + (h01 - h00) * fz
			grounds[z * CHUNK + x] = (Vector3(0.0, h, 0.0) + t).y
			if col_edge[x] == 1 and row_edge[z] == 1:
				tols[z * CHUNK + x] = TERRAIN_TOL + (maxf(maxf(h00, h10), maxf(h01, h11)) - minf(minf(h00, h10), minf(h01, h11))) / 128.0
	var columns := [grounds, tols]
	if shape_id != 0:
		cache[column] = columns
		_columns_cache[shape_id] = cache
	return columns


## Malla (triángulos sueltos): las caras casi horizontales por columnas, las demás por muestras.
## JUG-177: columnas de la rejilla de alturas `grid` en el trozo `key`: sólido hasta su alto (+ MARGIN).
func _raster_heights(data: PackedByteArray, key: Vector3i, grid: Dictionary) -> bool:
	if grid.is_empty():
		return false
	var heights: PackedFloat32Array = grid["heights"]
	var ix0: int = grid["ix"]
	var iz0: int = grid["iz"]
	var nx: int = grid["nx"]
	var nz: int = grid["nz"]
	var base_x := key.x * CHUNK - ix0
	var base_z := key.z * CHUNK - iz0
	if base_x + CHUNK <= 0 or base_z + CHUNK <= 0 or base_x >= nx or base_z >= nz:
		return false
	var origin_y := key.y * CHUNK_M
	var any := false
	for z in range(maxi(0, -base_z), mini(CHUNK, nz - base_z)):
		var row := (base_z + z) * nx
		for x in range(maxi(0, -base_x), mini(CHUNK, nx - base_x)):
			var h := heights[row + base_x + x]
			if is_nan(h):
				continue
			var top := mini(CHUNK - 1, floori((h + MARGIN - origin_y) / CELL))
			for y in range(0, top + 1):
				data[(y * CHUNK + z) * CHUNK + x] = 1
				any = true
	return any


## JUG-177: la malla `shape` en `xform`, solo con los triángulos que tocan este trozo.
func _raster_binned(data: PackedByteArray, origin: Vector3, shape: ConcavePolygonShape3D, xform: Transform3D) -> bool:
	var entry := _bins_of(shape, xform)
	if entry.is_empty():
		return false
	var key := _chunk_key(origin + Vector3.ONE * CHUNK_M * 0.5)
	var list: PackedInt32Array = (entry["bins"] as Dictionary).get(key, PackedInt32Array())
	if list.is_empty():
		return false
	# JUG-191: lo que marca esta malla en este trozo depende solo de la malla, su sitio y el trozo (como sus
	# casillas): se guarda la lista de celdas. Las mallas grandes (caminos: 6k–23k triángulos por tramo) la
	# calculan en otro hilo al hacer sus casillas (_start_mesh_cells); si todavía no está, se calcula aquí, igual.
	var marked_by: Dictionary = entry["marked"]
	if not marked_by.has(key):
		_collect_mesh_cells(entry)
	var marked: PackedInt32Array
	if marked_by.has(key):
		marked = marked_by[key]
	else:
		marked = _mesh_cells(entry["faces"], list, Vector3(key) * CHUNK_M)
		marked_by[key] = marked
	if _native != null:
		_native.call(&"cells", marked)
		return true
	for index in marked:
		data[index] = 1
	return not marked.is_empty()


## JUG-191: celdas (índices del trozo de esquina `origin`) que marcan los triángulos `list` de `faces`. Sin estado:
## se puede llamar desde otro hilo.
static func _mesh_cells(faces: PackedVector3Array, list: PackedInt32Array, origin: Vector3) -> PackedInt32Array:
	var tools := _native_tools()
	if tools != null:
		return tools.call(&"mesh_cells", faces, list, origin)
	var scratch := PackedByteArray()
	scratch.resize(CHUNK * CHUNK * CHUNK)
	for i in list:
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 1e-10:
			continue
		normal = normal.normalized()
		if absf(normal.y) > 0.5:
			_raster_flat_triangle(scratch, origin, a, b, c, normal)
		else:
			_raster_steep_triangle(scratch, origin, a, b, c)
	var marked := PackedInt32Array()
	var at := scratch.find(1)
	while at >= 0:
		marked.append(at)
		at = scratch.find(1, at + 1)
	return marked


## JUG-191: mallas con al menos esto de triángulos calculan sus celdas en otro hilo.
const THREADED_MESH_FACES: int = 150


## JUG-191: lanza en otro hilo las celdas de todas las casillas de una malla grande (copias de sus datos).
func _start_mesh_cells(entry: Dictionary) -> void:
	var faces: PackedVector3Array = entry["faces"]
	if faces.size() / 3 < THREADED_MESH_FACES:
		return
	var bins: Dictionary = (entry["bins"] as Dictionary).duplicate(true)
	var out := {}
	entry["pending"] = out
	entry["task"] = WorkerThreadPool.add_task(func() -> void:
		for key: Vector3i in bins:
			out[key] = _mesh_cells(faces, bins[key], Vector3(key) * CHUNK_M))
	_mesh_tasks.append(entry["task"])


## JUG-191: si el hilo de `entry` terminó, pasa sus celdas a la caché (sin esperar si no terminó).
func _collect_mesh_cells(entry: Dictionary) -> void:
	if not entry.has("task"):
		return
	var task: int = entry["task"]
	if not WorkerThreadPool.is_task_completed(task):
		return
	WorkerThreadPool.wait_for_task_completion(task)
	_mesh_tasks.erase(task)
	var marked_by: Dictionary = entry["marked"]
	var out: Dictionary = entry["pending"]
	for key: Vector3i in out:
		if not marked_by.has(key):
			marked_by[key] = out[key]
	entry.erase("task")
	entry.erase("pending")


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for task in _mesh_tasks:
			WorkerThreadPool.wait_for_task_completion(task)
		_mesh_tasks.clear()
		_bins_pending.clear()


func _bins_of(shape: ConcavePolygonShape3D, xform: Transform3D) -> Dictionary:
	var id := shape.get_instance_id()
	var entry: Dictionary = _face_bins.get(id, {})
	if not entry.is_empty() and (entry["ref"] as WeakRef).get_ref() == shape and (entry["xform"] as Transform3D).is_equal_approx(xform):
		return entry
	# JUG-191: una malla grande nueva (un tramo de camino rehecho) arma sus casillas y sus celdas en otro hilo
	# si quien pregunta tiene presupuesto (`thrifty`): mientras tanto su consulta no vale (`starved`) y la repite.
	# Quien no tiene presupuesto no espera al hilo: arma las casillas aquí y toma las celdas del hilo al terminar
	# (o las calcula por trozo, igual). El resultado es el mismo por cualquier camino.
	var pending: Dictionary = _bins_pending.get(id, {})
	if not pending.is_empty():
		_bins_pending.erase(id)
		var same: bool = (pending["ref"] as WeakRef).get_ref() == shape and (pending["xform"] as Transform3D).is_equal_approx(xform)
		var task: int = pending["task"]
		if same and WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_mesh_tasks.erase(task)
			entry = pending["result"]
			entry["ref"] = weakref(shape)
			_face_bins[id] = entry
			_excluded_top = NAN
			return entry
		if same and thrifty:
			_bins_pending[id] = pending
			starved = true
			return {}
		if same:
			entry = _make_bins(shape.get_faces(), xform)
			entry["ref"] = weakref(shape)
			entry["task"] = task
			entry["pending"] = pending["cells"]
			_face_bins[id] = entry
			return entry
	_prune_bins()
	var source := shape.get_faces()
	if thrifty and source.size() / 3 >= THREADED_MESH_FACES:
		var result := {}
		var cells := {}
		var task := WorkerThreadPool.add_task(func() -> void:
			var made := _make_bins(source, xform)
			var bins: Dictionary = made["bins"]
			var out := {}
			for key: Vector3i in bins:
				out[key] = _mesh_cells(made["faces"], bins[key], Vector3(key) * CHUNK_M)
			cells.merge(out)
			made["marked"] = out
			result.merge(made))
		_mesh_tasks.append(task)
		_bins_pending[id] = {"ref": weakref(shape), "xform": xform, "task": task, "result": result, "cells": cells}
		starved = true
		return {}
	entry = _make_bins(source, xform)
	entry["ref"] = weakref(shape)
	_face_bins[id] = entry
	_start_mesh_cells(entry)
	return entry


## Casillas de una malla: caras en el mundo, triángulos por trozo, el alto mayor. Sin estado (otro hilo).
static func _make_bins(source: PackedVector3Array, xform: Transform3D) -> Dictionary:
	var tools := _native_tools()
	if tools != null:
		return tools.call(&"make_bins", source, xform)
	var faces := PackedVector3Array()
	faces.resize(source.size())
	var bins: Dictionary = {}
	for i in range(0, source.size() - 2, 3):
		var a := xform * source[i]
		var b := xform * source[i + 1]
		var c := xform * source[i + 2]
		faces[i] = a
		faces[i + 1] = b
		faces[i + 2] = c
		var box := AABB(a, Vector3.ZERO).expand(b).expand(c).grow(MARGIN)
		var low := _chunk_key(box.position)
		var high := _chunk_key(box.end)
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				for x in range(low.x, high.x + 1):
					var key := Vector3i(x, y, z)
					if not bins.has(key):
						bins[key] = PackedInt32Array()
					var list: PackedInt32Array = bins[key]
					list.append(i)
					bins[key] = list
	var face_top := -INF
	for v in faces:
		face_top = maxf(face_top, v.y)
	return {"xform": xform, "faces": faces, "bins": bins, "top": face_top, "marked": {}}


## Quita las mallas que ya no existen.
func _prune_bins() -> void:
	# JUG-191: las tareas terminadas que ya nadie va a recoger (su malla no está o cambió) se cierran.
	for id: int in _bins_pending.keys():
		if (_bins_pending[id]["ref"] as WeakRef).get_ref() == null:
			_bins_pending.erase(id)
	for task in _mesh_tasks.duplicate():
		if WorkerThreadPool.is_task_completed(task):
			var alive := false
			for entry: Dictionary in _face_bins.values() + _bins_pending.values():
				if int(entry.get("task", -1)) == task:
					alive = true
					break
			if not alive:
				WorkerThreadPool.wait_for_task_completion(task)
				_mesh_tasks.erase(task)
	for id: int in _face_bins.keys():
		if (_face_bins[id]["ref"] as WeakRef).get_ref() == null:
			_face_bins.erase(id)


static func _raster_flat_triangle(data: PackedByteArray, origin: Vector3, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> bool:
	var range_cells := _cells_in(origin, AABB(a, Vector3.ZERO).expand(b).expand(c).grow(MARGIN))
	if range_cells.is_empty():
		return false
	var low: Vector3i = range_cells[0]
	var high: Vector3i = range_cells[1]
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var c2 := Vector2(c.x, c.z)
	var any := false
	for z in range(low.z, high.z + 1):
		for x in range(low.x, high.x + 1):
			var p2 := Vector2(origin.x + (x + 0.5) * CELL, origin.z + (z + 0.5) * CELL)
			# Altura del plano del triángulo en la columna.
			var y_plane := a.y - (normal.x * (p2.x - a.x) + normal.z * (p2.y - a.z)) / normal.y
			var y0 := maxi(low.y, floori((y_plane - MARGIN - origin.y) / CELL))
			var y1 := mini(high.y, floori((y_plane + MARGIN - origin.y) / CELL))
			# JUG-191: si esas celdas ya están marcadas (mallas densas: muchos triángulos por celda), no
			# cambiaría nada: se ahorra la prueba de cercanía.
			var pending := not raster_skip
			for y in range(y0, y1 + 1):
				if data[(y * CHUNK + z) * CHUNK + x] == 0:
					pending = true
					break
			if not pending:
				if y0 <= y1:
					any = true
				continue
			if not _near_triangle_2d(p2, a2, b2, c2, MARGIN):
				continue
			for y in range(y0, y1 + 1):
				data[(y * CHUNK + z) * CHUNK + x] = 1
				any = true
	return any


static func _raster_steep_triangle(data: PackedByteArray, origin: Vector3, a: Vector3, b: Vector3, c: Vector3) -> bool:
	var range_cells := _cells_in(origin, AABB(a, Vector3.ZERO).expand(b).expand(c).grow(MARGIN))
	if range_cells.is_empty():
		return false
	var low: Vector3i = range_cells[0]
	var high: Vector3i = range_cells[1]
	var any := false
	for y in range(low.y, high.y + 1):
		for z in range(low.z, high.z + 1):
			for x in range(low.x, high.x + 1):
				# JUG-191: ya marcada: la prueba no cambiaría nada.
				if raster_skip and data[(y * CHUNK + z) * CHUNK + x] != 0:
					continue
				var p := origin + (Vector3(x, y, z) + Vector3.ONE * 0.5) * CELL
				if _closest_on_triangle(p, a, b, c).distance_to(p) <= MARGIN:
					data[(y * CHUNK + z) * CHUNK + x] = 1
					any = true
	return any


func _raster_convex(data: PackedByteArray, origin: Vector3, shape: ConvexPolygonShape3D, xform: Transform3D) -> bool:
	var planes := _planes_of(shape)
	var points := shape.points
	if points.is_empty():
		return false
	if _native != null:
		_native.call(&"convex", planes, points, xform)
		return true
	var bounds := AABB(xform * points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(xform * point)
	if planes.is_empty():
		# Demasiados puntos para calcular sus caras: su caja.
		return _raster_where(data, origin, func(p: Vector3) -> bool: return bounds.grow(MARGIN).has_point(p))
	var world_planes: Array[Plane] = []
	for plane in planes:
		world_planes.append(xform * plane)
	var range_cells := _cells_in(origin, bounds.grow(MARGIN))
	if range_cells.is_empty():
		return false
	var low: Vector3i = range_cells[0]
	var high: Vector3i = range_cells[1]
	var any := false
	for y in range(low.y, high.y + 1):
		for z in range(low.z, high.z + 1):
			for x in range(low.x, high.x + 1):
				var p := origin + (Vector3(x, y, z) + Vector3.ONE * 0.5) * CELL
				var inside := true
				for plane in world_planes:
					if plane.distance_to(p) > MARGIN:
						inside = false
						break
				if inside:
					data[(y * CHUNK + z) * CHUNK + x] = 1
					any = true
	return any


## Caras de una forma convexa (planos con la normal hacia fuera). Vacío si tiene demasiados puntos.
func _planes_of(shape: ConvexPolygonShape3D) -> Array[Plane]:
	var id := shape.get_instance_id()
	if _convex_planes.has(id):
		return _convex_planes[id]
	var planes: Array[Plane] = []
	var points := shape.points
	if points.size() <= 32:
		for i in points.size():
			for j in range(i + 1, points.size()):
				for k in range(j + 1, points.size()):
					var normal := (points[j] - points[i]).cross(points[k] - points[i])
					if normal.length_squared() < 1e-10:
						continue
					var plane := Plane(normal.normalized(), points[i])
					var above := 0
					var below := 0
					for point in points:
						var d := plane.distance_to(point)
						if d > 1e-4:
							above += 1
						elif d < -1e-4:
							below += 1
					if above > 0 and below > 0:
						continue
					if above > 0:
						plane = -plane
					var duplicate := false
					for other in planes:
						if other.normal.dot(plane.normal) > 0.9999 and absf(other.d - plane.d) < 1e-4:
							duplicate = true
							break
					if not duplicate:
						planes.append(plane)
	_convex_planes[id] = planes
	return planes


func _raster_where(data: PackedByteArray, origin: Vector3, solid: Callable) -> bool:
	var any := false
	var marked := PackedInt32Array()
	for y in CHUNK:
		for z in CHUNK:
			for x in CHUNK:
				if solid.call(origin + (Vector3(x, y, z) + Vector3.ONE * 0.5) * CELL):
					if _native != null:
						marked.append((y * CHUNK + z) * CHUNK + x)
						continue
					data[(y * CHUNK + z) * CHUNK + x] = 1
					any = true
	if not marked.is_empty():
		_native.call(&"cells", marked)
		return true
	return any


## [mínimo, máximo] de las celdas locales del trozo que toca `bounds`, o vacío si no toca.
static func _cells_in(origin: Vector3, bounds: AABB) -> Array:
	var low := Vector3i(floori((bounds.position.x - origin.x) / CELL), floori((bounds.position.y - origin.y) / CELL),
		floori((bounds.position.z - origin.z) / CELL))
	var high := Vector3i(floori((bounds.end.x - origin.x) / CELL), floori((bounds.end.y - origin.y) / CELL),
		floori((bounds.end.z - origin.z) / CELL))
	low = low.clamp(Vector3i.ZERO, Vector3i.ONE * (CHUNK - 1))
	high = high.clamp(Vector3i.ZERO, Vector3i.ONE * (CHUNK - 1))
	if bounds.end.x < origin.x or bounds.end.y < origin.y or bounds.end.z < origin.z:
		return []
	if bounds.position.x > origin.x + CHUNK_M or bounds.position.y > origin.y + CHUNK_M or bounds.position.z > origin.z + CHUNK_M:
		return []
	return [low, high]


static func _near_triangle_2d(p: Vector2, a: Vector2, b: Vector2, c: Vector2, margin: float) -> bool:
	if Geometry2D.point_is_inside_triangle(p, a, b, c):
		return true
	for edge: Array in [[a, b], [b, c], [c, a]]:
		if Geometry2D.get_closest_point_to_segment(p, edge[0], edge[1]).distance_to(p) <= margin:
			return true
	return false


## Punto del triángulo abc más cercano a p (Ericson, «Real-Time Collision Detection», 5.1.5).
static func _closest_on_triangle(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and (d4 - d3) >= 0.0 and (d5 - d6) >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var denom := 1.0 / (va + vb + vc)
	return a + ab * (vb * denom) + ac * (vc * denom)



class_name TerrainRuts
extends Node

## JUG-268 (D528): surcos que las orugas hunden en el suelo blando. Baja las alturas del mapa (MapData.heights) bajo el
## rectángulo que pisa cada oruga: cada pisada hunde una parte de lo que falta hasta la profundidad máxima del suelo
## (barro 16 cm, arado 12, tierra 9, pasto 6, grava 2; asfalto y hormigón nada), así una pasada hunde ~60 % y las
## siguientes cada vez menos (la tierra se compacta). Girar en el lugar también cava.
## - La malla y la colisión se rehacen juntas (MapTerrain.refresh) a lo sumo cada FLUSH_SECONDS, con la zona sumada.
## - La navegación no se vuelve a hornear: el navmesh no guarda depresiones de menos de RUT_MAX_DEPTH (ver CR-02);
##   se emite `changed` con la zona por si alguien la necesita.
## - Las alturas cambiadas entran solas en el campo guardado y en el «volver como estaba» de CraterService (comparan
##   contra base_heights); lo hundido por vértice se guarda aparte (`capture`) para no pasar del máximo al recargar.
## Quién escribe: VehicleTrackMarker (`sink`). Las alturas las escribe solo este servicio y los cráteres/trincheras.

signal changed(area: Rect2i)

const FLUSH_SECONDS: float = 0.25
const RUT_MAX_DEPTH: float = 0.16
## Profundidad máxima del surco por categoría de suelo (TextureLibrary). Desconocida (addon): como tierra.
const DEPTH_BY_CATEGORY: Dictionary = {
	"grass": 0.06, "dry_grass": 0.05, "dirt": 0.09, "mud": 0.16, "ploughed_field": 0.12, "gravel": 0.02,
	"asphalt": 0.0, "concrete": 0.0, "brick-block": 0.0, "wall": 0.0,
}
const DEPTH_BY_TEXTURE: Dictionary = {"proc_dirt_road": 0.04}
## Sin capas pintadas.
const PLAIN_DEPTH: float = 0.06
## Los vértices de la rejilla están a 1 m: hunde también los que quedan hasta esto fuera del borde (m), menos.
const SIDE_REACH_M: float = 0.7

var map: MapData
var terrain: MapTerrain
## Vértices hundidos (para las pruebas).
var sunk_vertices: int = 0
var flush_count: int = 0
var flush_usec: int = 0
## Índice de vértice -> metros hundidos hasta ahora.
var _sunk: Dictionary = {}
var _depth_by_layer := PackedFloat32Array()
var _dirty := Rect2i()
var _wait: float = 0.0


func setup(map_terrain: MapTerrain, map_data: MapData) -> void:
	terrain = map_terrain
	map = map_data
	_sunk.clear()
	_dirty = Rect2i()
	_depth_by_layer.resize(MapData.MAX_GROUND_LAYERS)
	for k in MapData.MAX_GROUND_LAYERS:
		var entry := TextureLibrary.get_entry(map.ground_layers[k]) if map != null and k < map.ground_layers.size() else null
		_depth_by_layer[k] = depth_of(entry)


static func depth_of(entry: TextureLibrary.Entry) -> float:
	if entry == null:
		return DEPTH_BY_CATEGORY["dirt"]
	if DEPTH_BY_TEXTURE.has(entry.texture_id):
		return float(DEPTH_BY_TEXTURE[entry.texture_id])
	return float(DEPTH_BY_CATEGORY.get(entry.category, DEPTH_BY_CATEGORY["dirt"]))


## Profundidad máxima del surco en el vértice `index` según sus capas.
func max_depth(index: int) -> float:
	if map.ground_weights.is_empty() or map.ground_layers.is_empty():
		return PLAIN_DEPTH
	var w := index * 4
	var total := 0.0
	var depth := 0.0
	for k in MapData.MAX_GROUND_LAYERS:
		var weight := float(map.ground_weights[w + k])
		total += weight
		depth += weight * _depth_by_layer[k]
	return depth / total if total > 0.0 else PLAIN_DEPTH


## Una pisada de oruga: rectángulo de `length` × `width` en `center` según `forward` (xz). `share`: qué parte de lo
## que falta hunde (la pisada avanzó share × largo). En un camino o una casa no hace nada.
func sink(center: Vector3, forward: Vector2, length: float, width: float, share: float) -> int:
	if map == null or share <= 0.0 or forward.length_squared() < 1e-6:
		return 0
	if terrain != null and MapTerrain.in_cutout(terrain.cutouts, center, 0.5):
		return 0
	var dir := forward.normalized()
	var side := Vector2(-dir.y, dir.x)
	var half_l := length * 0.5
	var reach := width * 0.5 + SIDE_REACH_M
	var c := Vector2(center.x, center.z)
	var extent := Vector2(absf(dir.x) * half_l + absf(side.x) * reach, absf(dir.y) * half_l + absf(side.y) * reach)
	var g0 := map.grid_of(Vector3(c.x - extent.x, 0, c.y - extent.y))
	var g1 := map.grid_of(Vector3(c.x + extent.x, 0, c.y + extent.y))
	var last := map.side() - 1
	var x0 := clampi(ceili(g0.x), 0, last)
	var z0 := clampi(ceili(g0.y), 0, last)
	var x1 := clampi(floori(g1.x), 0, last)
	var z1 := clampi(floori(g1.y), 0, last)
	var changed_count := 0
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var p := map.vertex_position(ix, iz)
			var rel := Vector2(p.x, p.z) - c
			if absf(rel.dot(dir)) > half_l:
				continue
			var v := absf(rel.dot(side))
			var weight := 1.0 - clampf((v - width * 0.5) / SIDE_REACH_M, 0.0, 1.0)
			if weight <= 0.0:
				continue
			var index := map.index_of(ix, iz)
			var deepest := max_depth(index) * weight
			var done: float = _sunk.get(index, 0.0)
			var step := (deepest - done) * share
			if step < 0.0005:
				continue
			_sunk[index] = done + step
			map.heights[index] -= step
			changed_count += 1
			var cell := Rect2i(ix, iz, 1, 1)
			_dirty = cell if _dirty.size == Vector2i.ZERO else _dirty.merge(cell)
	sunk_vertices += changed_count
	return changed_count


## Cuánto se hundió el vértice más cercano a `point` (m).
func sunk_at(point: Vector3) -> float:
	var g := map.grid_of(point)
	return float(_sunk.get(map.index_of(clampi(roundi(g.x), 0, map.side() - 1), clampi(roundi(g.y), 0, map.side() - 1)), 0.0))


## Rehace ya la malla y la colisión de lo pendiente.
func flush() -> void:
	if _dirty.size == Vector2i.ZERO or terrain == null:
		return
	var started := Time.get_ticks_usec()
	var area := _dirty.grow(1).intersection(Rect2i(0, 0, map.side(), map.side()))
	_dirty = Rect2i()
	terrain.refresh(area, false, false)
	flush_count += 1
	flush_usec += Time.get_ticks_usec() - started
	changed.emit(area)


func _process(delta: float) -> void:
	if _dirty.size == Vector2i.ZERO:
		_wait = 0.0
		return
	_wait += delta
	if _wait >= FLUSH_SECONDS:
		_wait = 0.0
		flush()


## Lo hundido por vértice (las alturas ya van en el mapa): {"index": base64, "sunk": base64}.
func capture() -> Dictionary:
	var index := PackedInt32Array()
	var sunk := PackedFloat32Array()
	for k: int in _sunk:
		index.append(k)
		sunk.append(float(_sunk[k]))
	return {"index": MapData.encode_bytes(index.to_byte_array()), "sunk": MapData.encode_bytes(sunk.to_byte_array())}


## Vuelve a poner lo hundido guardado (sin tocar alturas: ya las tiene el mapa).
func restore(data: Dictionary) -> void:
	_sunk.clear()
	var index := Marshalls.base64_to_raw(str(data.get("index", ""))).to_int32_array()
	var sunk := Marshalls.base64_to_raw(str(data.get("sunk", ""))).to_float32_array()
	if index.size() != sunk.size():
		return
	for n in index.size():
		_sunk[index[n]] = sunk[n]

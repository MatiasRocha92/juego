class_name AutoPaintJob
extends RefCounted
## JUG-159 (D356): las reglas del pintado automático (C-6) sobre una copia de los datos del mapa. Se
## arma en el hilo principal (`MapEditor._prepare_auto`). `target` da lo que piden las reglas en un
## vértice (lo usa el pincel «Auto»). `run` calcula todo el mapa en franjas en hilos
## (WorkerThreadPool): cada franja escribe solo sus propios arreglos. Quien la usa compara y escribe el
## resultado en el mapa desde el hilo principal, anotando el historial.

## Igual que MapEditor.AutoMode.
const SLOPE_ABOVE: int = 0
const SLOPE_BELOW: int = 1
const HEIGHT_ABOVE: int = 2
const HEIGHT_BELOW: int = 3
const ROAD_NEAR: int = 4
const ROAD_FAR: int = 5
const FAR: float = 1.0e6
## Filas por franja al calcular todo el mapa.
const BAND_ROWS: int = 32


## Una franja de filas [z0, z1): pesos (4 bytes por vértice) y pasto (1 byte) calculados.
class Band:
	extends RefCounted
	var z0: int
	var z1: int
	var words := PackedByteArray()
	var grass := PackedByteArray()
	var noise: FastNoiseLite


var side: int
var heights := PackedFloat32Array()
var weights := PackedByteArray()
var grass := PackedByteArray()
var manual := PackedByteArray()
var roads := PackedFloat32Array()
var keep_painted: bool = false
## Reglas activas preparadas.
var modes := PackedInt32Array()
var values := PackedFloat32Array()
var softs := PackedFloat32Array()
var roughs := PackedFloat32Array()
var layers := PackedInt32Array()
var grass_goals := PackedFloat32Array()
var has_texture: bool = false
var needs_slope: bool = false
var noise: FastNoiseLite
var bands: Array[Band] = []


## Agrega una regla ya activa (la capa de suelo −1 si no tiene textura; `grass_goal` −1 si no toca el pasto).
func add_rule(mode: int, value: float, blend: float, rough: float, layer: int, grass_goal: float) -> void:
	modes.append(mode)
	values.append(value)
	softs.append(maxf(blend, 0.001) * 0.5)
	roughs.append(rough)
	layers.append(layer)
	grass_goals.append(grass_goal)
	has_texture = has_texture or layer >= 0
	needs_slope = needs_slope or mode <= SLOPE_BELOW


## Lo que piden las reglas en el vértice (ix, iz) con pasto actual `grass_now` (0–1): [w0, w1, w2, w3,
## tocado por textura (0/1), pasto (0–1), pasto tocado (0/1)]. Los pesos parten de la base y cada regla,
## en orden, los lleva hacia su capa según cuánto se cumple (borde suave, corrido por el ruido).
func target(ix: int, iz: int, grass_now: float, with_noise: FastNoiseLite = null) -> PackedFloat32Array:
	var index := iz * side + ix
	var height := heights[index]
	var slope := 0.0
	if needs_slope:
		var dx := (heights[index + 1 if ix < side - 1 else index] - heights[index - 1 if ix > 0 else index]) * 0.5
		var dz := (heights[index + side if iz < side - 1 else index] - heights[index - side if iz > 0 else index]) * 0.5
		slope = rad_to_deg(atan(sqrt(dx * dx + dz * dz) / MapData.CELL_M))
	var sampler := with_noise if with_noise != null else noise
	var w0 := 1.0
	var w1 := 0.0
	var w2 := 0.0
	var w3 := 0.0
	var touched := 0.0
	var green := grass_now
	var green_touched := 0.0
	for r in modes.size():
		var mode := modes[r]
		var value := height
		if mode <= SLOPE_BELOW:
			value = slope
		elif mode >= ROAD_NEAR:
			value = roads[index] if index < roads.size() else FAR
		var edge := values[r]
		if roughs[r] > 0.0:
			edge += sampler.get_noise_2d(ix, iz) * roughs[r]
		var factor := smoothstep(edge - softs[r], edge + softs[r], value)
		if mode == SLOPE_BELOW or mode == HEIGHT_BELOW or mode == ROAD_NEAR:
			factor = 1.0 - factor
		if factor <= 0.0:
			continue
		var layer := layers[r]
		if layer >= 0:
			touched = 1.0
			var keep := 1.0 - factor
			w0 = w0 * keep + (factor if layer == 0 else 0.0)
			w1 = w1 * keep + (factor if layer == 1 else 0.0)
			w2 = w2 * keep + (factor if layer == 2 else 0.0)
			w3 = w3 * keep + (factor if layer == 3 else 0.0)
		if grass_goals[r] >= 0.0:
			green = lerpf(green, grass_goals[r], factor)
			green_touched = 1.0
	return PackedFloat32Array([w0, w1, w2, w3, touched, green, green_touched])


## Mezcla `current` (4 pesos en un entero) hacia `goal` (w0..w3 de `target`) una fracción `amount`; los
## bytes siempre suman 255 (lo que sobra o falta va al más pesado).
static func blend_word(current: int, goal: PackedFloat32Array, amount: float) -> int:
	var bytes := PackedInt32Array([0, 0, 0, 0])
	var total := 0
	var biggest := 0
	for m in 4:
		var now := ((current >> (8 * m)) & 0xFF) / 255.0
		bytes[m] = roundi(lerpf(now, goal[m], amount) * 255.0)
		total += bytes[m]
		if bytes[m] > bytes[biggest]:
			biggest = m
	bytes[biggest] += 255 - total
	return bytes[0] | (bytes[1] << 8) | (bytes[2] << 16) | (bytes[3] << 24)


## Calcula todo el mapa en franjas, en hilos. Deja el resultado en `bands`.
func run() -> void:
	bands.clear()
	var z := 0
	while z < side:
		var band := Band.new()
		band.z0 = z
		band.z1 = mini(side, z + BAND_ROWS)
		band.noise = noise.duplicate() as FastNoiseLite
		bands.append(band)
		z = band.z1
	var task := WorkerThreadPool.add_group_task(_run_band, bands.size(), -1, true, "Pintado automático")
	WorkerThreadPool.wait_for_group_task_completion(task)


## Una franja: solo lee la copia de los datos y escribe sus propios arreglos.
func _run_band(which: int) -> void:
	var band := bands[which]
	var rows := band.z1 - band.z0
	var words := PackedByteArray()
	words.resize(rows * side * 4)
	var greens := PackedByteArray()
	greens.resize(rows * side)
	var has_weights := not weights.is_empty()
	var has_grass := grass.size() == side * side
	var has_manual := manual.size() == side * side
	for iz in range(band.z0, band.z1):
		for ix in side:
			var index := iz * side + ix
			var local := index - band.z0 * side
			var current := weights.decode_u32(index * 4) if has_weights else 255
			var green_now := grass[index] if has_grass else 0
			var goal := target(ix, iz, green_now / 255.0, band.noise)
			var word := current
			var is_manual := has_manual and manual[index] != 0
			if has_texture and has_weights and not (is_manual and keep_painted):
				if goal[4] > 0.0 or current != 255 or is_manual:
					word = blend_word(current, goal, 1.0)
			words.encode_u32(local * 4, word)
			greens[local] = roundi(goal[5] * 255.0) if goal[6] > 0.0 else green_now
	band.words = words
	band.grass = greens

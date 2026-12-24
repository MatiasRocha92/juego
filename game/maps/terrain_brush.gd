class_name TerrainBrush
extends RefCounted

## WB-1 (JUG-094): pinceles de terreno del creador de mapas. Cambian las alturas de `MapData`
## dentro de un círculo de `radius` m, con caída suave hacia el borde (coseno), y devuelven la zona
## de vértices cambiada (Rect2i en índices de rejilla; vacía si no cambió nada).
## - RAISE / LOWER: suben o bajan `strength` m por aplicación en el centro.
## - SMOOTH: acercan cada altura a la media de sus vecinos (`strength` como fracción, 0..1).
## - FLATTEN: acercan cada altura a `target` (`strength` como fracción, 0..1).

enum Mode { RAISE, LOWER, SMOOTH, FLATTEN }

const MIN_HEIGHT: float = -20.0
const MAX_HEIGHT: float = 60.0


static func mode_name(mode: Mode) -> String:
	return ["Subir", "Bajar", "Alisar", "Aplanar"][mode]


static func apply(data: MapData, center: Vector3, radius: float, strength: float, mode: Mode, target: float = 0.0) -> Rect2i:
	var grid := data.grid_of(center)
	var cells := radius / MapData.CELL_M
	var x0 := maxi(0, floori(grid.x - cells))
	var x1 := mini(data.size_m, ceili(grid.x + cells))
	var z0 := maxi(0, floori(grid.y - cells))
	var z1 := mini(data.size_m, ceili(grid.y + cells))
	if x0 > x1 or z0 > z1:
		return Rect2i()
	# Las vecinas se leen de una copia: el alisado no depende del orden de recorrido.
	var before := data.heights.duplicate() if mode == Mode.SMOOTH else PackedFloat32Array()
	var changed := false
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var distance := Vector2(ix - grid.x, iz - grid.y).length() * MapData.CELL_M
			if distance > radius:
				continue
			var falloff := 0.5 + 0.5 * cos(PI * distance / radius)
			var current := data.height_at_index(ix, iz)
			var value := current
			match mode:
				Mode.RAISE:
					value = current + strength * falloff
				Mode.LOWER:
					value = current - strength * falloff
				Mode.SMOOTH:
					value = lerpf(current, _neighbour_mean(data, before, ix, iz), clampf(strength, 0.0, 1.0) * falloff)
				Mode.FLATTEN:
					value = lerpf(current, target, clampf(strength, 0.0, 1.0) * falloff)
			value = clampf(value, MIN_HEIGHT, MAX_HEIGHT)
			if not is_equal_approx(value, current):
				data.set_height(ix, iz, value)
				changed = true
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1) if changed else Rect2i()


## WB-4 (JUG-097): pinta la capa de suelo `layer`: en cada vértice del círculo su peso sube hacia
## 255 (`strength` como fracción por aplicación, con caída coseno) y las demás bajan en proporción;
## los cuatro siguen sumando 255. Devuelve la zona cambiada.
static func paint_layer(data: MapData, center: Vector3, radius: float, strength: float, layer: int) -> Rect2i:
	if layer < 0 or layer >= data.ground_layers.size() or data.ground_weights.is_empty():
		return Rect2i()
	var grid := data.grid_of(center)
	var cells := radius / MapData.CELL_M
	var x0 := maxi(0, floori(grid.x - cells))
	var x1 := mini(data.size_m, ceili(grid.x + cells))
	var z0 := maxi(0, floori(grid.y - cells))
	var z1 := mini(data.size_m, ceili(grid.y + cells))
	var changed := false
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var distance := Vector2(ix - grid.x, iz - grid.y).length() * MapData.CELL_M
			if distance > radius:
				continue
			var amount := clampf(strength, 0.0, 1.0) * (0.5 + 0.5 * cos(PI * distance / radius))
			var index := data.index_of(ix, iz)
			var weights: Array[float] = []
			for k in MapData.MAX_GROUND_LAYERS:
				weights.append(data.ground_weights[index * 4 + k] / float(MapData.FULL_WEIGHT))
			var target := lerpf(weights[layer], 1.0, amount)
			var rest := 1.0 - weights[layer]
			var new_rest := 1.0 - target
			var bytes: Array[int] = []
			var total := 0
			for k in MapData.MAX_GROUND_LAYERS:
				var value := target if k == layer else (weights[k] * new_rest / rest if rest > 0.0001 else 0.0)
				bytes.append(roundi(value * MapData.FULL_WEIGHT))
				total += bytes[k]
			# Redondeo: lo que sobre o falte va a la capa pintada; siempre suman 255.
			bytes[layer] += MapData.FULL_WEIGHT - total
			for k in MapData.MAX_GROUND_LAYERS:
				if data.ground_weights[index * 4 + k] != bytes[k]:
					data.ground_weights[index * 4 + k] = bytes[k]
					changed = true
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1) if changed else Rect2i()


## WB-4 (JUG-098): pinta (`erase` false) o borra pasto alto: en cada vértice del círculo la densidad
## va hacia 255 (o 0), `strength` como fracción por aplicación, con caída coseno. Devuelve la zona
## cambiada.
static func paint_grass(data: MapData, center: Vector3, radius: float, strength: float, erase: bool) -> Rect2i:
	if data.grass_density.is_empty():
		if erase:
			return Rect2i()
		data.grass_density.resize(data.side() * data.side())
		data.grass_density.fill(0)
	var grid := data.grid_of(center)
	var cells := radius / MapData.CELL_M
	var x0 := maxi(0, floori(grid.x - cells))
	var x1 := mini(data.size_m, ceili(grid.x + cells))
	var z0 := maxi(0, floori(grid.y - cells))
	var z1 := mini(data.size_m, ceili(grid.y + cells))
	var target := 0.0 if erase else 255.0
	var changed := false
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var distance := Vector2(ix - grid.x, iz - grid.y).length() * MapData.CELL_M
			if distance > radius:
				continue
			var amount := clampf(strength, 0.0, 1.0) * (0.5 + 0.5 * cos(PI * distance / radius))
			var index := data.index_of(ix, iz)
			var old := data.grass_density[index]
			var value := roundi(lerpf(old, target, amount))
			# Que siempre avance al menos 1 (si no, un pincel suave nunca llega al final).
			if value == old and old != int(target):
				value += 1 if target > old else -1
			if value != old:
				data.grass_density[index] = value
				changed = true
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1) if changed else Rect2i()


static func _neighbour_mean(data: MapData, source: PackedFloat32Array, ix: int, iz: int) -> float:
	var total := 0.0
	var count := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nx := ix + dx
			var nz := iz + dz
			if nx < 0 or nz < 0 or nx > data.size_m or nz > data.size_m:
				continue
			total += source[data.index_of(nx, nz)]
			count += 1
	return total / maxf(count, 1)

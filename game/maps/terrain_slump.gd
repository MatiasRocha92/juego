class_name TerrainSlump
extends RefCounted

## JUG-269 (D529): la tierra suelta no se sostiene más empinada que su ángulo de reposo (~37°): donde entre dos
## vértices vecinos (rejilla de 1 m) la diferencia pasa de TALUS_M, la parte de arriba se desmorona hacia abajo.
## Conserva la tierra (lo que baja de un vértice sube en el vecino). Solo datos: cambia `heights` y devuelve la zona
## tocada; malla, colisión y navegación las rehace quien llama (CraterService, TerrainRuts). No toca los vértices de
## casas ni trincheras (`blocked`).

## tan(37°) por 1 m de rejilla. Más empinado que esto, cae.
const TALUS_M: float = 0.75
## Diagonal: la misma pendiente sobre √2 m.
const TALUS_DIAGONAL_M: float = TALUS_M * 1.4142
## Qué parte del exceso se mueve en cada vuelta (la mitad lo deja justo en el límite entre dos vértices).
const SHARE: float = 0.45
const MAX_ROUNDS: int = 40
## La tierra que cae se reparte hasta esto fuera de la zona pedida (vértices).
const SPREAD: int = 4
const NEIGHBOURS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]


## Desmorona dentro de `area` (vértices; se agranda SPREAD para que la tierra se reparta). `blocked(index) -> bool`: vértices que
## no se tocan. Devuelve la zona que cambió (vacía si nada).
static func relax(map: MapData, area: Rect2i, blocked: Callable = Callable()) -> Rect2i:
	var whole := Rect2i(0, 0, map.side(), map.side())
	var box := area.grow(SPREAD).intersection(whole)
	if box.size == Vector2i.ZERO:
		return Rect2i()
	var tools := NativeCode.make(&"GroundSampler")
	if tools != null:
		# JUG-330: lo mismo en C++ sobre una copia de la caja; se escribe solo lo que cambió (sin copiar el mapa entero).
		var made: Array = tools.call(&"relax", map.heights, map.side(), box, blocked)
		var part: PackedFloat32Array = made[0]
		var touched: Rect2i = made[1]
		for iz in range(touched.position.y, touched.end.y):
			for ix in range(touched.position.x, touched.end.x):
				map.heights[iz * map.side() + ix] = part[(iz - box.position.y) * box.size.x + ix - box.position.x]
		return touched
	var heights := map.heights
	var side := map.side()
	# JUG-288: `blocked` se pregunta solo donde algo va a caer, y desde la segunda vuelta se miran solo los vértices que
	# cambiaron o tienen un vecino que cambió (los demás darían lo mismo que la vez anterior): igual resultado.
	var asked := {}
	var width := box.size.x
	var awake := PackedByteArray()
	awake.resize(width * box.size.y)
	awake.fill(1)
	var changed := Rect2i()
	for round in MAX_ROUNDS:
		var moved := false
		for iz in range(box.position.y, box.end.y):
			for ix in range(box.position.x, box.end.x):
				var spot := (iz - box.position.y) * width + ix - box.position.x
				if awake[spot] == 0:
					continue
				awake[spot] = 0
				var index := iz * side + ix
				for offset in NEIGHBOURS:
					var nx := ix + offset.x
					var nz := iz + offset.y
					if nx < box.position.x or nz < box.position.y or nx >= box.end.x or nz >= box.end.y:
						continue
					var other := nz * side + nx
					var limit := TALUS_M if offset.x == 0 or offset.y == 0 else TALUS_DIAGONAL_M
					var excess := heights[index] - heights[other] - limit
					if excess <= 0.002:
						continue
					if blocked.is_valid():
						if not asked.has(index):
							asked[index] = bool(blocked.call(index))
						if asked[index]:
							break
						if not asked.has(other):
							asked[other] = bool(blocked.call(other))
						if asked[other]:
							continue
					var amount := excess * SHARE * 0.5
					heights[index] -= amount
					heights[other] += amount
					moved = true
					for wz in range(maxi(box.position.y, mini(iz, nz) - 1), mini(box.end.y, maxi(iz, nz) + 2)):
						for wx in range(maxi(box.position.x, mini(ix, nx) - 1), mini(box.end.x, maxi(ix, nx) + 2)):
							awake[(wz - box.position.y) * width + wx - box.position.x] = 1
					var cells := Rect2i(mini(ix, nx), mini(iz, nz), absi(nx - ix) + 1, absi(nz - iz) + 1)
					changed = cells if changed.size == Vector2i.ZERO else changed.merge(cells)
		if not moved:
			break
	map.heights = heights
	return changed


## Pendiente más fuerte entre vecinos en `area` (m de diferencia por 1 m), para las pruebas; sin los pares que tocan un
## vértice `blocked`.
static func steepest(map: MapData, area: Rect2i, blocked: Callable = Callable()) -> float:
	var box := area.intersection(Rect2i(0, 0, map.side(), map.side()))
	var best := 0.0
	for iz in range(box.position.y, box.end.y - 1):
		for ix in range(box.position.x, box.end.x - 1):
			var index := iz * map.side() + ix
			if blocked.is_valid() and bool(blocked.call(index)):
				continue
			var h := map.heights[index]
			if not (blocked.is_valid() and bool(blocked.call(index + 1))):
				best = maxf(best, absf(h - map.heights[index + 1]))
			if not (blocked.is_valid() and bool(blocked.call(index + map.side()))):
				best = maxf(best, absf(h - map.heights[index + map.side()]))
	return best

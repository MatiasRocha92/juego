class_name TerrainStamp
extends RefCounted
## JUG-161 (C-8, D358): sellos de relieve del creador. Una forma (loma, hondonada, meseta, terraplén,
## zanja) con ancho, largo, alto o profundidad, giro y borde suave, que se suma a las alturas del
## terreno de una vez. Solo cuentas: quien la usa guarda el deshacer y refresca el terreno.

enum Shape { HILL, HOLLOW, PLATEAU, EMBANKMENT, DITCH }

const SHAPE_NAMES: Array[String] = ["Loma", "Hondonada", "Meseta", "Terraplén", "Zanja ancha"]
## Formas con la parte de arriba (o el fondo) plana.
const FLAT_SHAPES: Array[int] = [Shape.PLATEAU, Shape.EMBANKMENT, Shape.DITCH]
## Formas rectangulares (las demás son elipses).
const LONG_SHAPES: Array[int] = [Shape.EMBANKMENT, Shape.DITCH]
const MIN_SIZE: float = 2.0
const MAX_SIZE: float = 200.0
const MAX_HEIGHT: float = 30.0


## −1 para las formas que bajan el terreno, +1 para las que lo suben.
static func sign_of(shape: int) -> float:
	return -1.0 if shape == Shape.HOLLOW or shape == Shape.DITCH else 1.0


## Cuánto (0–1) sube o baja la forma en `local` (metros, en los ejes de la forma: x a lo ancho, z a lo
## largo). `soft` (0,05–1): parte del radio que es talud en las formas planas.
static func profile(shape: int, local: Vector2, size: Vector2, soft: float) -> float:
	var half := Vector2(maxf(size.x, MIN_SIZE), maxf(size.y, MIN_SIZE)) * 0.5
	var edge := clampf(soft, 0.05, 1.0)
	if LONG_SHAPES.has(shape):
		# Corte de trapecio a lo ancho y rampas en las puntas.
		var across := absf(local.x) / half.x
		var along := absf(local.y) / half.y
		if across >= 1.0 or along >= 1.0:
			return 0.0
		return smoothstep(1.0, 1.0 - edge, across) * smoothstep(1.0, 1.0 - edge, along)
	var r := (local / half).length()
	if r >= 1.0:
		return 0.0
	if shape == Shape.PLATEAU:
		return smoothstep(1.0, 1.0 - edge, r)
	# Loma y hondonada: campana de coseno, más ancha arriba cuanto más suave.
	var bell := 0.5 + 0.5 * cos(PI * r)
	return lerpf(bell * bell * (3.0 - 2.0 * bell), bell, edge)


## Pasa `point` (mundo) a los ejes de una forma con centro `center` y giro `yaw_degrees`.
static func to_local(point: Vector3, center: Vector3, yaw_degrees: float) -> Vector2:
	var offset := Vector3(point.x - center.x, 0, point.z - center.z).rotated(Vector3.UP, -deg_to_rad(yaw_degrees))
	return Vector2(offset.x, offset.z)


## Zona de vértices que puede tocar la forma (para el deshacer y para refrescar).
static func area_of(map: MapData, center: Vector3, size: Vector2, yaw_degrees: float) -> Rect2i:
	var reach := (Vector2(maxf(size.x, MIN_SIZE), maxf(size.y, MIN_SIZE)) * 0.5).length()
	var a := map.grid_of(center - Vector3(reach, 0, reach))
	var b := map.grid_of(center + Vector3(reach, 0, reach))
	var from := Vector2i(clampi(floori(a.x), 0, map.side() - 1), clampi(floori(a.y), 0, map.side() - 1))
	var to := Vector2i(clampi(ceili(b.x), 0, map.side() - 1), clampi(ceili(b.y), 0, map.side() - 1))
	return Rect2i(from, to - from + Vector2i.ONE)


## Suma la forma a las alturas del mapa. `height`: alto (o profundidad) en metros, siempre positivo.
## Devuelve la zona tocada (vacía si no cambió nada).
static func apply(map: MapData, center: Vector3, shape: int, size: Vector2, height: float, yaw_degrees: float, soft: float) -> Rect2i:
	var area := area_of(map, center, size, yaw_degrees)
	var amount := clampf(height, 0.0, MAX_HEIGHT) * sign_of(shape)
	var changed := false
	for iz in range(area.position.y, area.end.y):
		for ix in range(area.position.x, area.end.x):
			var p := map.vertex_position(ix, iz)
			var value := profile(shape, to_local(p, center, yaw_degrees), size, soft)
			if value <= 0.0:
				continue
			map.set_height(ix, iz, map.height_at_index(ix, iz) + amount * value)
			changed = true
	return area if changed else Rect2i()


## Contorno de la forma (puntos del mundo sin altura; cerrado): el borde y, en las planas, el borde de
## la parte plana.
static func outline(shape: int, center: Vector3, size: Vector2, yaw_degrees: float, soft: float) -> Array[PackedVector3Array]:
	var half := Vector2(maxf(size.x, MIN_SIZE), maxf(size.y, MIN_SIZE)) * 0.5
	var rings: Array[PackedVector3Array] = []
	var scales: Array[float] = [1.0]
	if FLAT_SHAPES.has(shape):
		scales.append(1.0 - clampf(soft, 0.05, 1.0))
	for factor in scales:
		var ring := PackedVector3Array()
		if LONG_SHAPES.has(shape):
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
				ring.append(_to_world(corner * half * factor, center, yaw_degrees))
		else:
			for k in 49:
				var angle := TAU * k / 48.0
				ring.append(_to_world(Vector2(cos(angle), sin(angle)) * half * factor, center, yaw_degrees))
		rings.append(ring)
	return rings


static func _to_world(local: Vector2, center: Vector3, yaw_degrees: float) -> Vector3:
	var offset := Vector3(local.x, 0, local.y).rotated(Vector3.UP, deg_to_rad(yaw_degrees))
	return Vector3(center.x + offset.x, 0, center.z + offset.z)

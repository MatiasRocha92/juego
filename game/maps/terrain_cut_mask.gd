class_name TerrainCutMask
extends RefCounted

## JUG-319 (D633): máscara de los recortes «blandos» (trincheras) de un trozo de terreno. Antes el sombreador del terreno
## recorría la lista de rectángulos en cada píxel (hasta 64): con una red de trincheras era la mitad del cuadro. Ahora lee un
## solo texel: la distancia con signo al borde del recorte (negativa adentro), una muestra cada STEP m, en los nodos (las dos
## máscaras vecinas comparten los del borde). Solo se recalcula la zona de los recortes que cambian.

const STEP: float = 0.25
## Distancia (m) que cabe a cada lado en el texel de 8 bits.
const RANGE: float = 1.0

var origin: Vector2
var side: int
var texture: ImageTexture
var _bytes := PackedByteArray()


func _init(corner: Vector2, size_m: float) -> void:
	origin = corner
	side = roundi(size_m / STEP) + 1
	_bytes.resize(side * side)
	_bytes.fill(255)


## (x, z del texel 0, metros por texel, texeles por lado) para el sombreador.
func rect() -> Vector4:
	return Vector4(origin.x, origin.y, STEP, side)


## Vuelve a calcular la zona que tocan `changed` con los recortes `cuts` (todos los blandos que tocan el trozo).
func update(changed: Array[Dictionary], cuts: Array[Dictionary]) -> void:
	var region := Rect2i()
	for cut in changed:
		var box := _box(cut)
		if box.size.x > 0 and box.size.y > 0:
			region = box if region.size == Vector2i.ZERO else region.merge(box)
	if region.size == Vector2i.ZERO and texture != null:
		return
	for z in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			_bytes[z * side + x] = 255
	for cut in cuts:
		var box := _box(cut).intersection(region)
		if box.size.x <= 0 or box.size.y <= 0:
			continue
		var center: Vector2 = cut["center"]
		var half: Vector2 = cut["half"]
		var yaw: float = cut["yaw"]
		var cs := cos(yaw)
		var sn := sin(yaw)
		var step_x := STEP * cs
		var step_z := STEP * sn
		for z in range(box.position.y, box.end.y):
			var dz := origin.y + z * STEP - center.y
			var dx := origin.x + box.position.x * STEP - center.x
			var lx := dx * cs - dz * sn
			var lz := dx * sn + dz * cs
			var row := z * side
			for x in range(box.position.x, box.end.x):
				var ex := absf(lx) - half.x
				var ez := absf(lz) - half.y
				var d := maxf(ex, ez) if ex < 0.0 or ez < 0.0 else sqrt(ex * ex + ez * ez)
				if d < RANGE:
					var value := int((clampf(d / RANGE, -1.0, 1.0) * 0.5 + 0.5) * 255.0)
					if value < _bytes[row + x]:
						_bytes[row + x] = value
				lx += step_x
				lz += step_z
	var image := Image.create_from_data(side, side, false, Image.FORMAT_R8, _bytes)
	if texture == null:
		texture = ImageTexture.create_from_image(image)
	else:
		texture.update(image)


## Texeles que puede tocar un recorte (con RANGE m alrededor).
func _box(cut: Dictionary) -> Rect2i:
	var center: Vector2 = cut["center"]
	var half: Vector2 = cut["half"]
	var yaw: float = cut["yaw"]
	var reach := Vector2(absf(cos(yaw)) * half.x + absf(sin(yaw)) * half.y, absf(sin(yaw)) * half.x + absf(cos(yaw)) * half.y) + Vector2.ONE * RANGE
	var low := Vector2i(((center - reach - origin) / STEP).floor())
	var high := Vector2i(((center + reach - origin) / STEP).ceil()) + Vector2i.ONE
	return Rect2i(low, high - low).intersection(Rect2i(0, 0, side, side))

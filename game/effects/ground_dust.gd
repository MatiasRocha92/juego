class_name GroundDust
extends RefCounted

## JUG-136 (D330): color del polvo que levanta una explosión, según el suelo donde cae (solo dibujo).
## El polvo es tierra molida: del pasto sale el marrón de la tierra de debajo, no verde; del asfalto y
## la grava, gris; del campo arado, el negro de la tierra ucraniana. Cada tipo de suelo es una carpeta de
## assets/terrain (la categoría de TextureLibrary). Lejos del terreno (pisos, techos, escombro de una
## casa) el polvo es de revoque y ladrillo.

## Color seco del polvo por categoría de suelo (el dibujo lo oscurece en las zonas húmedas).
const BY_CATEGORY: Dictionary = {
	"grass": Color(0.33, 0.27, 0.19),
	"dry_grass": Color(0.43, 0.37, 0.27),
	"dirt": Color(0.37, 0.3, 0.22),
	"mud": Color(0.26, 0.21, 0.16),
	"ploughed_field": Color(0.25, 0.21, 0.17),
	"asphalt": Color(0.38, 0.37, 0.35),
	"gravel": Color(0.43, 0.41, 0.37),
	"wall": Color(0.5, 0.46, 0.4),
}
## Texturas cuyo polvo no es el de su carpeta (los cascotes de `dirt` son de hormigón).
const BY_TEXTURE: Dictionary = {
	"rubble": Color(0.42, 0.39, 0.35),
}
## Mapa sin texturas de suelo o suelo desconocido: el de siempre.
const DEFAULT := SmokeFluid.DEFAULT_DUST
## Revoque, ladrillo y hormigón molidos.
const MASONRY := Color(0.5, 0.45, 0.39)
## Metros por encima del terreno desde los que se considera que cayó en una casa.
const ABOVE_GROUND_M: float = 0.35
## Radio (en vértices del mapa, de 1 m) del promedio: la tierra que levanta es de toda la zona.
const SPREAD: int = 1


## Color del polvo en `point` de `map` (null: DEFAULT).
static func at(map: MapData, point: Vector3) -> Color:
	if map == null:
		return DEFAULT
	if map.contains(point) and point.y - map.height_at(point) > ABOVE_GROUND_M:
		return MASONRY
	if map.ground_layers.is_empty() or map.ground_weights.is_empty():
		return DEFAULT
	var layer_colors: Array[Color] = []
	for id in map.ground_layers:
		layer_colors.append(color_of(id))
	var grid := map.grid_of(point)
	var cx := roundi(grid.x)
	var cz := roundi(grid.y)
	var last := map.side() - 1
	var sum := Color(0, 0, 0, 0)
	var total := 0.0
	for iz in range(cz - SPREAD, cz + SPREAD + 1):
		for ix in range(cx - SPREAD, cx + SPREAD + 1):
			var index := map.index_of(clampi(ix, 0, last), clampi(iz, 0, last))
			for k in layer_colors.size():
				var w := map.ground_weight(index, k) / float(MapData.FULL_WEIGHT)
				sum += layer_colors[k] * w
				total += w
	if total <= 0.0:
		return DEFAULT
	var mean := sum / total
	return Color(mean.r, mean.g, mean.b)


## Color del polvo de la textura de suelo `texture_id` (por su categoría).
static func color_of(texture_id: String) -> Color:
	var entry := TextureLibrary.get_entry(texture_id)
	if entry == null:
		return DEFAULT
	if BY_TEXTURE.has(texture_id):
		return BY_TEXTURE[texture_id]
	return BY_CATEGORY.get(entry.category, DEFAULT)

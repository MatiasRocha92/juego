class_name CellarSpec
extends RefCounted

## JUG-308 (D622): forma de la entrada de la bodega y de la tierra que la cubre, en el marco de la casa. Solo medidas: la
## construye CellarEntrance. Las alturas son sobre el suelo de la entrada (HouseGenerator.FLOOR_HEIGHT en el edificio).
## Dos tipos, como los погреби de pueblo:
## - cuello (`front` falso): angosto, con el frente a la altura de la puerta y el techo que baja hacia atrás con la
##   escalera hasta el suelo; al lado, un montículo bajo sobre la bóveda;
## - frente (`front`): una pared con hombros que sostiene un montículo alto, y el cuello enterrado detrás.

const ROOF_THICKNESS: float = 0.1
## Alto libre bajo el techo donde termina el hueco de la escalera (m).
const END_CLEARANCE: float = 0.1
const MOUND_SLOPE: float = 1.25
const EARTH_COVER: float = 0.15
## Lo que se entierra el borde del montículo bajo el terreno (m).
const RIM_DEPTH: float = 0.06
const EXPOSED_SLOPE: float = 0.8

var front: bool = false
## Remate del frente: "slab" (la losa del techo sobresale), "gable" (frontón), "arch" (arco rebajado) o "flat".
var top_style: String = "slab"
## Planta del cuello por fuera de sus paredes; empieza en la cara de fuera del frente (−z).
var neck: Rect2
## Medio tamaño de la planta de la bóveda por fuera de sus paredes.
var half: Vector2
var ceiling: float = 2.2
## z donde el techo empieza a bajar y donde termina el hueco de la escalera.
var bend_z: float = 0.0
var end_z: float = 0.0
var mound_height: float = 0.7
## Metros que se extiende la tierra fuera de la bóveda.
var reach: float = 1.1
var vent: Vector2 = Vector2.ZERO


func slope() -> float:
	return (ceiling - END_CLEARANCE) / (end_z - bend_z)


## Cara de abajo del techo del cuello en `z`.
func roof_under(z: float) -> float:
	return ceiling - maxf(z - bend_z, 0.0) * slope()


func roof_top(z: float) -> float:
	return roof_under(z) + ROOF_THICKNESS


## z donde empieza el techo del cuello, y donde su cara de arriba llega al suelo.
func roof_start() -> float:
	return neck.position.y - 0.22 if top_style == "slab" and not front else behind_front()


func roof_end() -> float:
	return end_z + (END_CLEARANCE + ROOF_THICKNESS) / slope()


## Contorno de arriba del remate del frente (x, alto), de oeste a este; vacío si remata la losa.
func top_line() -> Array[Vector2]:
	var line: Array[Vector2] = []
	if top_style == "slab" and not front:
		return line
	var x0 := neck.position.x
	var x1 := neck.end.x
	match top_style:
		"gable":
			line = [Vector2(x0, ceiling + 0.16), Vector2((x0 + x1) * 0.5, ceiling + 0.58), Vector2(x1, ceiling + 0.16)]
		"arch":
			for k in 9:
				var u := k / 8.0
				line.append(Vector2(lerpf(x0, x1, u), ceiling + 0.14 + 0.36 * sin(PI * u)))
		_:
			line = [Vector2(x0, ceiling + 0.38), Vector2(x1, ceiling + 0.38)]
	if front:
		# Los hombros arrancan a la altura del remate.
		line[0].y = maxf(line[0].y, shoulder(0.0))
		line[-1].y = line[0].y
		if top_style == "gable":
			line[1].y = line[0].y + 0.34
		elif top_style == "arch":
			for k in range(1, 8):
				line[k].y = line[0].y + 0.3 * sin(PI * k / 8.0)
	return line


## z de la cara de dentro de la pared del frente.
func behind_front() -> float:
	return neck.position.y + HouseGenerator.WALL_THICKNESS


## Alto del montículo en (x, z), sobre el terreno. Cero delante del frente.
func mound_at(x: float, z: float) -> float:
	# Loma sobre la bóveda: una meseta que baja hacia todos lados.
	var band := reach + 0.6
	var inner := Rect2(-half.x + 0.6, neck.position.y + band + 0.4, 2.0 * half.x - 1.2, 0.0)
	inner.end.y = half.y - 0.6
	var t := clampf(1.0 - _distance(inner, x, z) / band, 0.0, 1.0)
	var height := mound_height * t * t * (3.0 - 2.0 * t)
	if front and z >= behind_front() - 0.001:
		# El cuello enterrado: la tierra sigue su techo y cae a los lados.
		var along := clampf((z - bend_z) / (end_z - bend_z), 0.0, 1.0)
		var ridge := maxf(roof_top(z) + EARTH_COVER, lerpf(ceiling, mound_height, along))
		var beyond := maxf(z - end_z, 0.0)
		ridge = maxf(ridge, mound_height) - beyond * 0.5 if beyond > 0.0 else ridge
		# Lomo redondeado, y sin quiebre donde se junta con la loma.
		var aside := maxf(maxf(neck.position.x - x, x - neck.end.x), 0.0)
		var side := ridge - (sqrt(aside * aside + 0.09) - 0.3) * MOUND_SLOPE
		var blend := clampf(0.5 + (side - height) / 0.8, 0.0, 1.0)
		height = maxf(lerpf(height, side, blend) + 0.4 * blend * (1.0 - blend), side) if side > 0.0 else height
	return maxf(height, 0.0)


## Lo que sobresalen los hombros a cada lado del cuello (m; 0 sin ellos).
func shoulder_length() -> float:
	return (shoulder(0.0) - 0.3) / MOUND_SLOPE if front else 0.0


## Alto de los hombros del frente a `aside` m del cuello.
func shoulder(aside: float) -> float:
	return ceiling + 0.38 - aside * MOUND_SLOPE


## Alto de la superficie de tierra en (x, z), con el terreno a `ground` (casi siempre un poco bajo cero).
func surface_at(x: float, z: float, ground: float) -> float:
	var outside := _distance(Rect2(-half, half * 2.0), x, z)
	var base := maxf(ground, 0.0) + 0.015 if outside <= 0.0 else maxf(ground - RIM_DEPTH, -outside * EXPOSED_SLOPE)
	return base + mound_at(x, z)


static func _distance(rect: Rect2, x: float, z: float) -> float:
	return Vector2(maxf(maxf(rect.position.x - x, x - rect.end.x), 0.0), maxf(maxf(rect.position.y - z, z - rect.end.y), 0.0)).length()

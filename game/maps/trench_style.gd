class_name TrenchStyle
extends RefCounted

## JUG-319 (D633): los dos tipos de trinchera. Solo números: TrenchShape les da la forma, TrenchDressing lo que lleva
## encima y TrenchDigging lo que tarda.
## - HAND, a pala: angosta y despareja; el borde entra y sale, las paredes tienen panza y cortes de pala, hay tierra
##   caída al pie que angosta el fondo, charcos y montones de terrones a los dos lados.
## - MACHINE, con excavadora: el trazado se curva en vez de quebrarse, paredes lisas y casi verticales con el labio
##   redondeado, fondo parejo, un hombro limpio junto al borde y la tierra amontonada más atrás.

enum Kind { HAND, MACHINE }

const NAMES: PackedStringArray = ["A mano", "Con excavadora"]
## Ancho del fondo de cada una si nadie lo elige (m).
const WIDTHS: Array[float] = [1.5, 1.3]
## Lo que tarda la obra respecto de cavarla a mano.
const TIME_SHARE: Array[float] = [1.0, 0.5]

## m, salvo lo que dice otra cosa.
const SHAPES: Array[Dictionary] = [
	{
		"row": 0.3, # paso de las filas
		"rim": 0.2, # el borde de arriba entra y sale
		"edge": 0.17, # el pie de la pared entra hacia el fondo
		"debris": 0.17, "debris_width": 0.4, # tierra caída al pie de las paredes
		"wall_power": 0.6, "wall_bump": 0.13, # panza de la pared (exponente ±) y bultos
		"lip": 0.03, "round": 0.0, # labio de tierra suelta; caída del borde redondeado
		"shoulder": 0.0, "crest": 0.5, # franja limpia junto al borde y cresta del montón
		"berm_vary": 0.4, "crest_vary": 0.4, "foot_vary": 0.4, # partes
		"clump": 0.09, "floor_bump": 0.06, "puddle": 1.0,
	},
	{
		"row": 0.4,
		"rim": 0.05,
		"edge": 0.04,
		"debris": 0.04, "debris_width": 0.25,
		"wall_power": 0.12, "wall_bump": 0.025,
		"lip": 0.0, "round": 0.07,
		"shoulder": 0.45, "crest": 1.0,
		"berm_vary": 0.35, "crest_vary": 0.12, "foot_vary": 0.35,
		"clump": 0.08, "floor_bump": 0.015, "puddle": 0.45,
	},
]
## JUG-320 (D634): hueco de un refugio: recto y liso (lo de adentro va forrado con tablas).
const ROOFED: Dictionary = {
	"row": 0.4, "rim": 0.0, "edge": 0.0, "debris": 0.0, "debris_width": 0.25, "wall_power": 0.0, "wall_bump": 0.0, "lip": 0.0, "round": 0.0,
	"shoulder": 0.0, "crest": 0.5, "berm_vary": 0.0, "crest_vary": 0.0, "foot_vary": 0.0, "clump": 0.0, "floor_bump": 0.01, "puddle": 0.0,
}
## Radio con que la excavadora toma los quiebres del trazado (m) y paso de la curva (rad).
const TURN_RADIUS: float = 3.2
const TURN_STEP: float = 0.2


static func shape(kind: int) -> Dictionary:
	return SHAPES[clampi(kind, 0, SHAPES.size() - 1)]


static func default_width(kind: int) -> float:
	return WIDTHS[clampi(kind, 0, WIDTHS.size() - 1)]


## El trazado `line` como lo cava `kind`: a mano, tal cual; con la excavadora, cada quiebre es una curva.
static func route(line: PackedVector3Array, kind: int) -> PackedVector3Array:
	if kind != Kind.MACHINE or line.size() < 3:
		return line
	var out := PackedVector3Array([line[0]])
	for i in range(1, line.size() - 1):
		var corner := line[i]
		var before := line[i - 1] - corner
		var after := line[i + 1] - corner
		before.y = 0.0
		after.y = 0.0
		if before.length() < 0.1 or after.length() < 0.1:
			continue
		var turn := PI - before.angle_to(after)
		if turn < deg_to_rad(8.0):
			out.append(corner)
			continue
		# Un arco de círculo que toca los dos tramos (en un quiebre muy cerrado, cuantas menos vueltas quepan).
		var cut := minf(TURN_RADIUS * tan(minf(turn, 2.6) * 0.5), minf(before.length(), after.length()) * 0.48)
		var radius := cut / tan(turn * 0.5)
		var inward := (before.normalized() + after.normalized()).normalized()
		var center := corner + inward * sqrt(cut * cut + radius * radius)
		var from := corner + before.normalized() * cut - center
		var sweep := Vector2(from.x, from.z).angle_to(Vector2((corner + after.normalized() * cut - center).x, (corner + after.normalized() * cut - center).z))
		var steps := maxi(2, ceili(absf(sweep) / TURN_STEP))
		for n in steps + 1:
			out.append(center + from.rotated(Vector3.UP, -sweep * n / steps))
	out.append(line[line.size() - 1])
	return out

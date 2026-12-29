class_name ShelterKind
extends RefCounted

## JUG-321 (D635): los tipos de refugio de trinchera. Solo datos: TrenchShelters los pone y los castiga, TrenchShelter los arma
## (`dugout`: con las piezas de TrenchDugout), el menú de T y el creador de mapas los ofrecen. Uno nuevo (addon): `register`.
## - "logs": blindaje de rollizos con sacos y estufa; asoma cerca de metro y medio.
## - "dugout": hueco precario, más hondo que la trinchera (`sink`: se baja un escalón de tierra frente a la puerta), con techo de
##   palos, un nailon y poca tierra: casi no se ve de lejos, caben menos, se hace antes y aguanta mucho menos.

var id: String = ""
var title: String = ""
var capacity: int = 6
## Medio ancho y fondo de adentro (m).
var half: float = 1.3
var length: float = 3.4
## Cuánto más hondo que la trinchera está el piso, y a cuánto del suelo de afuera queda el techo por dentro (m).
var sink: float = 0.0
var roof_over: float = 0.74
## Grueso de los palos del techo, tierra encima y hasta dónde baja la loma (m); `hump`: cuánto se abomba (1 entera).
var roof_log: float = 0.2
var earth: float = 0.36
var skirt: float = 1.9
var hump: float = 1.0
## Cuánto más daño le hace la misma explosión.
var frailty: float = 1.0
var dig_seconds: float = 3.0
var build_seconds: float = 5.0
var repair_seconds: float = 4.0
## Dónde se paran los de adentro (x del eje, z desde la puerta), del fondo hacia la puerta.
var spots: PackedVector2Array = PackedVector2Array([Vector2(-0.68, 2.35), Vector2(0.68, 2.35), Vector2(-0.68, 1.5), Vector2(0.68, 1.5), Vector2(-0.68, 0.68), Vector2(0.68, 0.68)])
var dugout: bool = false
## Objeto del creador de mapas que lo pone.
var object_id: String = ""

static var _all: Array[ShelterKind] = []


static func all() -> Array[ShelterKind]:
	if _all.is_empty():
		var logs := ShelterKind.new()
		logs.id = "logs"
		logs.title = "Refugio de rollizos"
		logs.object_id = "trench_shelter"
		var low := ShelterKind.new()
		low.id = "dugout"
		low.title = "Refugio precario"
		low.object_id = "trench_dugout"
		low.capacity = 4
		low.half = 1.05
		low.length = 2.6
		low.sink = 0.5
		low.roof_over = 0.18
		low.roof_log = 0.11
		low.earth = 0.12
		low.skirt = 0.95
		low.hump = 0.3
		low.frailty = 1.8
		low.dig_seconds = 2.5
		low.build_seconds = 2.5
		low.repair_seconds = 2.0
		low.spots = PackedVector2Array([Vector2(-0.5, 1.6), Vector2(0.5, 1.6), Vector2(-0.5, 0.7), Vector2(0.5, 0.7)])
		low.dugout = true
		_all = [logs, low]
	return _all


static func register(kind: ShelterKind) -> void:
	all().append(kind)


## El tipo `id` (el primero si no se conoce: un campo guardado antes de JUG-321 no lo dice).
static func by_id(id: String) -> ShelterKind:
	for kind in all():
		if kind.id == id:
			return kind
	return all()[0]


static func of(stub: Trench) -> ShelterKind:
	return by_id(str(stub.shelter.get("kind", "")))


static func by_object(object_id: String) -> ShelterKind:
	for kind in all():
		if kind.object_id == object_id:
			return kind
	return all()[0]


## Lo que ocupa el frente a lo ancho, a cada lado de la puerta (m).
func wide() -> float:
	return half + TrenchShelter.FLANK


## Alto de la loma sobre el suelo (m), sin el abombado.
func rise() -> float:
	return roof_over + roof_log + earth

class_name RubblePiles
extends RefCounted

## JUG-333 (D647): montículos de escombro de los edificios (RubblePile, uno por planta con algo). Lo que se rompe deja la mitad de los
## trozos sueltos de antes; el resto de su volumen se vierte al pie de la pared, más del lado hacia donde empuja la explosión.
## Solo casas del juego sin bodega: las bodegas y los objetos sueltos siguen como antes.

## Apagado: todos los trozos sueltos y ningún montículo (mediciones y pruebas de lo de antes).
static var enabled: bool = true
## Parte del volumen roto que va al montículo (lo demás es polvo y cascotes) y cuánto abulta suelto.
const SHARE: float = 0.62
const BULK: float = 1.3
## Parte que cae hacia donde empuja la explosión.
const AWAY_SHARE: float = 0.62
## Lo que se aleja de la pared (m), más si cae de alto.
const THROW: float = 0.35
## Lo que pesa menos que esto (kg/m³) es hueco por dentro (techos de cabios): deja menos escombro.
const SOLID_DENSITY: float = 1600.0
## Trozos sueltos a la vez con montículos (la mitad de StructureService.MAX_ACTIVE_DEBRIS): lo demás va al montículo.
const MAX_LOOSE: int = 60

var service: StructureService
var piles: Dictionary[DestructibleStructure, Dictionary] = {}
var _halves: int = 0
var _ready: bool = false
## Última planta de cada edificio.
var _tops: Dictionary[DestructibleStructure, int] = {}


func _init(owner: StructureService) -> void:
	service = owner


## Al preparar el servicio, antes de la partida.
func prepare() -> void:
	if not _ready and enabled and service.debris_root != null:
		_ready = true
		RubblePile.warm_up(service.debris_root)


func handles(structure: DestructibleStructure) -> bool:
	return enabled and structure.building != null and structure.vault == null and service.debris_root != null


## Uno de cada dos: el trozo no sale suelto y su volumen va al montículo.
func takes(structure: DestructibleStructure) -> bool:
	if not handles(structure):
		return false
	_halves += 1
	return _halves % 2 == 0


## Vierte `volume` m³ de `look` (de `density` kg/m³) caídos desde `at` (marco del edificio).
func pour(structure: DestructibleStructure, at: Vector3, volume: float, look: DebrisLook, density: float) -> void:
	if volume <= 0.0 or not handles(structure):
		return
	var level := maxi(floori((at.y + 0.05) / HouseGenerator.FLOOR_HEIGHT), 0)
	if not _tops.has(structure):
		var top := 0
		for k in structure.graph.levels:
			top = maxi(top, k)
		_tops[structure] = top
	level = mini(level, _tops[structure])
	while level >= 0:
		if _pile(structure, level).pour(at, volume * SHARE * BULK * minf(density / SOLID_DENSITY, 1.0), look):
			return
		level -= 1


## Pared rota en `at`: se reparte entre sus dos lados. `normal`: hacia dónde mira, en el marco del edificio, del lado de la explosión.
func pour_wall(structure: DestructibleStructure, at: Vector3, normal: Vector3, thickness: float, volume: float, look: DebrisLook,
		density: float) -> void:
	var flat := Vector3(normal.x, 0.0, normal.z)
	if flat.length() < 0.3:
		pour(structure, at + Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5)), volume, look, density)
		return
	flat = flat.normalized()
	var along := Vector3(-flat.z, 0.0, flat.x)
	var drop := fposmod(at.y, HouseGenerator.FLOOR_HEIGHT)
	for side: float in [1.0, -1.0]:
		var away := thickness * 0.5 + 0.15 + randf() * THROW * (0.5 + drop * 0.5)
		pour(structure, at + flat * side * away + along * randf_range(-0.2, 0.2), volume * (AWAY_SHARE if side < 0.0 else 1.0 - AWAY_SHARE), look, density)


func _pile(structure: DestructibleStructure, level: int) -> RubblePile:
	if not piles.has(structure):
		piles[structure] = {}
	var floors: Dictionary = piles[structure]
	if not floors.has(level):
		var pile := RubblePile.new()
		structure.add_child(pile)
		pile.setup(service, structure, level)
		pile.spilled.connect(func(point: Vector3, volume: float) -> void:
			if level > 0:
				var under := _pile(structure, level - 1)
				under.pour(structure.global_transform.affine_inverse() * point, volume, null)
				for part: Array in pile._recipe():
					under._blend(part[0], float(part[1]) * volume, part[2]))
		floors[level] = pile
	return floors[level]


## Cambió algo en `box` (mundo): los montículos de ahí se acomodan de nuevo.
func disturb(structure: DestructibleStructure, box: AABB) -> void:
	for pile: RubblePile in (piles.get(structure, {}) as Dictionary).values():
		pile.disturb(structure.global_transform.affine_inverse() * box)


## Una explosión en `point`: el suelo de alrededor pudo hundirse.
func blast(point: Vector3, charge_kg: float) -> void:
	var reach := 1.6 * pow(charge_kg, 1.0 / 3.0)
	for structure in piles:
		if is_instance_valid(structure):
			disturb(structure, AABB(point - Vector3.ONE * reach, Vector3.ONE * reach * 2.0))


func step(delta: float) -> void:
	for structure: DestructibleStructure in piles.keys():
		if not is_instance_valid(structure):
			piles.erase(structure)
			_tops.erase(structure)
			continue
		for pile: RubblePile in piles[structure].values():
			pile.step(delta)


func all() -> Array[RubblePile]:
	var out: Array[RubblePile] = []
	for structure in piles:
		if is_instance_valid(structure):
			out.append_array(piles[structure].values())
	return out


func is_idle() -> bool:
	return all().all(func(pile: RubblePile) -> bool: return pile.is_idle())


func finish() -> void:
	for pile in all():
		pile.finish()


func capture(structure: DestructibleStructure) -> Array:
	var out: Array = []
	for pile: RubblePile in (piles.get(structure, {}) as Dictionary).values():
		var data := pile.capture()
		if not data.is_empty():
			out.append(data)
	return out


func restore(structure: DestructibleStructure, data: Variant) -> void:
	if not data is Array or not handles(structure):
		return
	for entry: Variant in data:
		if entry is Dictionary and int(entry.get("level", -1)) >= 0 and int(entry["level"]) < 12:
			_pile(structure, int(entry["level"])).restore(entry)

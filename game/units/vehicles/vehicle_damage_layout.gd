class_name VehicleDamageLayout
extends RefCounted

## JUG-226: dónde está cada cosa que se puede dañar en un vehículo, leído de su `rig.json` (bloques `armor`,
## `components`, `crew_seats`, `turret_hatches`, `driver_hatch`, `external_parts`). Inmutable y compartido por
## todos los vehículos del mismo tipo (`for_rig`, cacheado por ruta). Todo en el sistema del modelo con la torreta
## a 0°: FRAME_TURRET gira con la torreta alrededor de `turret_pivot` (VehicleDamageModel lleva el rayo a ese
## sistema). Eficacia de cada material contra cada tipo de munición: `material_efficiency`.

enum Frame { HULL, TURRET }
enum Shape { BOX, RING }

## Eficacia (mm RHA por mm de chapa) por material y tipo de munición (ArmorPenetration.Kind): aluminio de casco
## ~0,36 contra perforantes (≈ 1/3 del acero a igual grosor; mejor contra esquirlas); acero de alta dureza algo
## mejor que el de blindaje contra balas chicas; chapas espaciadas: tuercen y rompen balas chicas y hacen
## estallar los explosivos lejos del casco (HEI casi sin efecto detrás).
## JUG-230: sexta columna, carga hueca (HEAT): aluminio ~0,4 por mm (un tercio de la densidad del acero; algo mejor por
## masa); acero de alta dureza como el de blindaje; las chapas espaciadas rompen y desvían parte del chorro (~1,5;
## estimación de juego: el Bradley real sin BRAT no para un PG-7).
const MATERIALS: Dictionary = {
	"al": [0.36, 0.36, 0.36, 0.45, 0.45, 0.4],
	"rha": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
	"hhs": [1.3, 1.25, 1.0, 1.1, 1.1, 1.0],
	"hhs_spaced": [1.5, 1.4, 0.9, 2.5, 1.2, 1.5],
}


class ArmorRegion:
	extends RefCounted
	var name: String = ""
	var frame: int = Frame.HULL
	var box: AABB = AABB()
	## JUG-295: dónde está la cara de afuera a lo largo de `face` (m; tools/measure_armor_outer.gd). INF: la esquina de la caja.
	var outer: float = INF
	var face: Vector3 = Vector3.UP
	## [[material, mm], …]
	var layers: Array = []
	## Placa externa (id de `external_parts`) que suma sobre esta región; "" ninguna.
	var plate: String = ""
	## JUG-291: puerta lateral que tapa esta región ("left", "right" o ""): abierta, no protege.
	var door: String = ""


class Component:
	extends RefCounted
	var id: String = ""
	var kind: String = ""
	var frame: int = Frame.HULL
	var shape: int = Shape.BOX
	var box: AABB = AABB()
	## Aro: centro, radios y alto.
	var center: Vector3 = Vector3.ZERO
	var inner_radius: float = 0.0
	var outer_radius: float = 0.0
	var height: float = 0.0
	var health: float = 100.0
	var absorb_mm: float = 10.0
	var fire_chance: float = 0.0
	var ignite_chance: float = 0.0
	## JUG-291: nombre para mostrar ("" : el común de su id).
	var label: String = ""
	## Punto central (sistema del modelo, torreta a 0°): de ahí sale el fuego.
	func middle() -> Vector3:
		return center if shape == Shape.RING else box.get_center()


class CrewSeat:
	extends RefCounted
	var role: String = ""
	var frame: int = Frame.HULL
	var position: Vector3 = Vector3.ZERO
	var forward: Vector3 = Vector3.FORWARD
	var hatch: Vector3 = Vector3.ZERO
	var exit: Vector3 = Vector3.ZERO


class ExternalPart:
	extends RefCounted
	var id: String = ""
	var kind: String = ""
	var node: String = ""
	var frame: int = Frame.HULL
	var box: AABB = AABB()
	var health: float = 10.0
	var blast_break_scaled: float = 1.0
	var side: int = 0
	var armor_mm: float = 0.0
	var material: String = "hhs"
	## JUG-337: es parte de la chapa del casco: los proyectiles la agrietan pero no la sacan (solo una explosión, que se
	## lleva los ladrillos de encima); la malla del casco nunca se arranca.
	var baked: bool = false


var valid: bool = false
var turret_pivot: Vector3 = Vector3.ZERO
var armor_margin: float = 0.12
var regions: Array[ArmorRegion] = []
var components: Array[Component] = []
var crew_seats: Array[CrewSeat] = []
var external_parts: Array[ExternalPart] = []
var road_wheel_health: float = 60.0
## Cápsula del sentado: alto, radio, desde dónde es cabeza y hasta dónde piernas (m sobre la cadera).
var occupant_height: float = 0.85
var occupant_radius: float = 0.22
var occupant_head_from: float = 0.62
var occupant_legs_below: float = 0.18
## Escotillas de la torreta (sistema del modelo, torreta a 0°) y del conductor (casco).
var turret_hatches: PackedVector3Array = PackedVector3Array()
var driver_hatch: Vector3 = Vector3.INF
var warnings: PackedStringArray = []

static var _cache: Dictionary = {}


## Diseño de daño del rig de `definition` (cacheado). Sin bloques: `valid` false (el vehículo no se daña así).
static func for_definition(definition: VehicleDefinition, rig: VehicleRig) -> VehicleDamageLayout:
	var key := definition.rig_path
	if _cache.has(key):
		return _cache[key]
	var layout := VehicleDamageLayout.new()
	layout.turret_pivot = rig.turret_pivot
	if not key.is_empty() and FileAccess.file_exists(key) and not rig.model_faces_plus_z:
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(key)) == OK and json.data is Dictionary:
			layout._read(json.data)
	for warning in layout.warnings:
		push_warning("[%s] %s" % [definition.vehicle_id, warning])
	_cache[key] = layout
	return layout


## Eficacia del material `material` contra `kind` (ArmorPenetration.Kind).
static func material_efficiency(material: String, kind: int) -> float:
	var row: Array = MATERIALS.get(material, MATERIALS["rha"])
	return float(row[clampi(kind, 0, row.size() - 1)])


## Región de blindaje para un punto y una normal (sistema del modelo, torreta a 0° si `frame` es TURRET): la que
## contiene el punto (con margen) y cuya cara se parece más a la normal; si ninguna lo contiene, la de la cara
## más parecida de ese sistema.
## JUG-226: con `direction` (del tiro) se descartan caras que miran para el otro lado y se prefiere la que da al
## tirador: la normal de la colisión del casco (celdas de 0,1 m) a veces sale de costado en los escalones. Si el
## punto no cae en ninguna caja (la colisión de los faldones está hasta 0,7 m adentro de la chapa visible), gana
## la región más cercana con cara compatible.
func region_at(frame: int, point: Vector3, normal: Vector3, direction: Vector3 = Vector3.ZERO) -> ArmorRegion:
	var best: ArmorRegion = null
	var best_score := -INF
	var fallback: ArmorRegion = null
	var fallback_score := -INF
	for region in regions:
		if region.frame != frame:
			continue
		var facing := region.face.normalized().dot(-direction) if direction != Vector3.ZERO else 1.0
		if facing <= 0.05:
			continue
		var score := region.face.normalized().dot(normal) + 0.5 * facing
		if region.box.grow(armor_margin).has_point(point):
			if score > best_score:
				best_score = score
				best = region
		else:
			var gap := (point.clamp(region.box.position, region.box.end) - point).length()
			if score - 2.0 * gap > fallback_score:
				fallback_score = score - 2.0 * gap
				fallback = region
	return best if best != null else fallback


## JUG-226: el punto de la superficie visible de `region` sobre la línea del tiro: desde `point` (colisión) hacia
## atrás por `direction` hasta el plano exterior de la caja de la región (como mucho `max_back` m).
static func visible_point(region: ArmorRegion, point: Vector3, direction: Vector3, max_back: float = 1.0) -> Vector3:
	var face := region.face.normalized()
	var outer := region.outer
	if not is_finite(outer):
		outer = -INF
		for i in 8:
			outer = maxf(outer, region.box.get_endpoint(i).dot(face))
	var along := point.dot(face)
	var rate := -direction.dot(face)
	if along >= outer or rate < 0.1:
		return point
	return point - direction * minf((outer - along) / rate, max_back)


## JUG-230: la cara por donde sale de la carrocería un rayo que va de `origin` por `direction` (sistema del vehículo;
## `to_turret` lleva un punto del casco al sistema del modelo de la torreta a 0°, `dir_to_turret` una dirección).
## Devuelve {"region", "t" (m desde el origen hasta la chapa exterior), "frame"} o vacío. Solo caras que miran
## hacia donde va el rayo (cos > 0,1); la primera que cruza a más de `min_t` m.
func exit_region(origin: Vector3, direction: Vector3, origin_turret: Vector3, direction_turret: Vector3,
		max_t: float, min_t: float = 0.3) -> Dictionary:
	var best: Dictionary = {}
	var best_t := INF
	for region in regions:
		var turret := region.frame == Frame.TURRET
		var o := origin_turret if turret else origin
		var d := direction_turret if turret else direction
		if region.face.dot(d) <= 0.1:
			continue
		var span := _box_span(region.box, o, d, max_t)
		if span.x < 0.0 or span.y < min_t or span.y >= best_t:
			continue
		best_t = span.y
		best = {"region": region, "t": span.y, "frame": region.frame}
	return best


## Entrada y salida (t) de un rayo en una caja; (−1, −1) si no la cruza dentro de [0, max_t].
static func _box_span(box: AABB, o: Vector3, d: Vector3, max_t: float) -> Vector2:
	var t_min := 0.0
	var t_max := max_t
	for axis in 3:
		if absf(d[axis]) < 1e-6:
			if o[axis] < box.position[axis] or o[axis] > box.end[axis]:
				return Vector2(-1.0, -1.0)
			continue
		var t1 := (box.position[axis] - o[axis]) / d[axis]
		var t2 := (box.end[axis] - o[axis]) / d[axis]
		if t1 > t2:
			var swap := t1
			t1 = t2
			t2 = swap
		t_min = maxf(t_min, t1)
		t_max = minf(t_max, t2)
		if t_min > t_max:
			return Vector2(-1.0, -1.0)
	return Vector2(t_min, t_max)


func component(id: String) -> Component:
	for c in components:
		if c.id == id:
			return c
	return null


func external_part(id: String) -> ExternalPart:
	for p in external_parts:
		if p.id == id:
			return p
	return null


func seat(role: String) -> CrewSeat:
	for s in crew_seats:
		if s.role == role:
			return s
	return null


func _read(data: Dictionary) -> void:
	var armor: Variant = data.get("armor")
	if armor is Dictionary:
		armor_margin = float((armor as Dictionary).get("margin", armor_margin))
		for entry: Variant in (armor as Dictionary).get("regions", []):
			if not entry is Dictionary:
				continue
			var e: Dictionary = entry
			var region := ArmorRegion.new()
			region.name = String(e.get("name", ""))
			region.frame = Frame.TURRET if String(e.get("frame", "hull")) == "turret" else Frame.HULL
			region.box = _box(e.get("box_min"), e.get("box_max"))
			region.face = (_vec(e.get("face"), Vector3.UP) as Vector3).normalized()
			for layer: Variant in e.get("layers", []):
				if layer is Dictionary:
					region.layers.append([String((layer as Dictionary).get("material", "rha")), float((layer as Dictionary).get("mm", 0.0))])
			region.outer = float(e.get("outer", INF))
			region.plate = String(e.get("plate", ""))
			region.door = String(e.get("door", ""))
			regions.append(region)
	var parts: Variant = data.get("components")
	if parts is Dictionary:
		for entry: Variant in (parts as Dictionary).get("parts", []):
			if not entry is Dictionary:
				continue
			var e: Dictionary = entry
			var c := Component.new()
			c.id = String(e.get("id", ""))
			c.kind = String(e.get("kind", c.id))
			c.frame = Frame.TURRET if String(e.get("frame", "hull")) == "turret" else Frame.HULL
			c.shape = Shape.RING if String(e.get("shape", "box")) == "ring" else Shape.BOX
			if c.shape == Shape.RING:
				c.center = _vec(e.get("center"), turret_pivot)
				c.inner_radius = float(e.get("inner_radius", 0.8))
				c.outer_radius = float(e.get("outer_radius", 1.0))
				c.height = float(e.get("height", 0.2))
			else:
				c.box = _box(e.get("box_min"), e.get("box_max"))
			c.health = float(e.get("health", 100.0))
			c.absorb_mm = float(e.get("absorb_mm", 10.0))
			c.fire_chance = float(e.get("fire_chance", 0.0))
			c.ignite_chance = float(e.get("ignite_chance", 0.0))
			c.label = String(e.get("label", ""))
			components.append(c)
	var seats: Variant = data.get("crew_seats")
	if seats is Dictionary:
		for entry: Variant in (seats as Dictionary).get("seats", []):
			if not entry is Dictionary:
				continue
			var e: Dictionary = entry
			var s := CrewSeat.new()
			s.role = String(e.get("role", ""))
			s.frame = Frame.TURRET if String(e.get("frame", "hull")) == "turret" else Frame.HULL
			s.position = _vec(e.get("position"), Vector3.ZERO)
			s.forward = (_vec(e.get("forward"), Vector3.FORWARD) as Vector3).normalized()
			s.hatch = _vec(e.get("hatch"), s.position + Vector3.UP)
			s.exit = _vec(e.get("exit"), s.position)
			crew_seats.append(s)
		var capsule: Variant = (seats as Dictionary).get("occupant_capsule")
		if capsule is Dictionary:
			occupant_height = float((capsule as Dictionary).get("height", occupant_height))
			occupant_radius = float((capsule as Dictionary).get("radius", occupant_radius))
			occupant_head_from = float((capsule as Dictionary).get("head_from", occupant_head_from))
			occupant_legs_below = float((capsule as Dictionary).get("legs_below", occupant_legs_below))
	var hatches: Variant = data.get("turret_hatches")
	if hatches is Dictionary:
		for key: String in ["commander", "gunner"]:
			var local: Variant = _vec((hatches as Dictionary).get(key), null)
			if local != null:
				turret_hatches.append(turret_pivot + (local as Vector3))
	var driver: Variant = data.get("driver_hatch")
	if driver is Dictionary:
		driver_hatch = _vec((driver as Dictionary).get("position"), Vector3.INF)
	var external: Variant = data.get("external_parts")
	if external is Dictionary:
		road_wheel_health = float((external as Dictionary).get("road_wheel_health", road_wheel_health))
		for entry: Variant in (external as Dictionary).get("parts", []):
			if not entry is Dictionary:
				continue
			var e: Dictionary = entry
			var p := ExternalPart.new()
			p.id = String(e.get("id", ""))
			p.kind = String(e.get("kind", ""))
			p.node = String(e.get("node", "Hull"))
			p.frame = Frame.TURRET if p.node.ends_with("Turret") else Frame.HULL
			p.box = _box(e.get("box_min"), e.get("box_max"))
			p.health = float(e.get("health", 10.0))
			p.blast_break_scaled = float(e.get("blast_break_scaled", 1.0))
			p.side = int(e.get("side", 0))
			p.armor_mm = float(e.get("armor_mm", 0.0))
			p.material = String(e.get("material", "hhs"))
			p.baked = bool(e.get("baked", false))
			external_parts.append(p)
	valid = not regions.is_empty()
	if not valid:
		warnings.append("rig.json sin «armor»: el vehículo no recibe daño por punto (JUG-226)")


static func _vec(value: Variant, fallback: Variant) -> Variant:
	if value is Array and (value as Array).size() == 3:
		var a: Array = value
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


static func _box(low: Variant, high: Variant) -> AABB:
	var a: Vector3 = _vec(low, Vector3.ZERO)
	var b: Vector3 = _vec(high, Vector3.ZERO)
	return AABB(a.min(b), (b - a).abs())

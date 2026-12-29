class_name TrenchShelters
extends Node

## JUG-320 (D634): los refugios de las trincheras de una batalla. Único que escribe su estado: `stub.shelter` =
## {"kind" ShelterKind.id, "progress" 0–1 de la obra, "faction" quién lo hizo ("": ya estaba), "integrity" 1–0 lo que aguanta, "curtain" ShelterCurtain.State, "dents"}; el hueco es una
## Trench techada de TrenchService (se cava, se recorta, se une a la trinchera y se guarda como las demás).
## - `plan_at` dice dónde quedaría señalando un punto (pegado a la trinchera más cercana, de ese lado) y por qué no se puede.
## - `build` avanza la obra; con el progreso entero el refugio es un edificio más (`opened`: entrar, despejar, defender).
## - Explosiones: k = ∛carga; daño = STRENGTH · k² · (1 − z / REACH)², con z la distancia al techo o las paredes / k. Un mortero
##   de 82 mm encima le quita cerca de un cuarto; uno de 155 mm encima lo hunde (por ShelterKind.frailty: el precario, casi la mitad). Cada una cava además un hoyo en la loma y mueve
##   la cortina. En 0 se derrumba: el techo cae sobre los de adentro y queda un pozo con los rollizos rotos, abierto a la trinchera.
## - Un soldado puede repararlo (la obra `needs_repair`).

signal opened(shelter: TrenchShelter)
signal collapsed(shelter: TrenchShelter)
signal changed(box: AABB)

## Lo que se aleja el cursor de la trinchera para elegirla (m).
const PICK_REACH: float = 5.0
const MAX_GROUND_CHANGE: float = 0.55
const MIN_MAIN_DEPTH: float = 1.0
const STRENGTH: float = 0.42
const REACH: float = 2.2
## Una explosión adentro castiga menos la estructura.
const INSIDE_SHARE: float = 0.4
const CRUSH_DAMAGE: float = 85.0
const DAMAGED: float = 0.72

var trenches: TrenchService
var obstacles: TrenchObstacles
## Para el polvo y para herir a los de adentro al hundirse (null en pruebas sin casas).
var structures: StructureService
var splinters: SplinterField
var shelters: Array[TrenchShelter] = []
var _map: MapData
var _root: Node3D
var _nav_region: Node3D
var _by_stub: Dictionary = {} # Trench -> TrenchShelter
var _rng := RandomNumberGenerator.new()


## `root`: de quien cuelgan los refugios (fuera de la región de navegación); `nav_region`: la región.
func setup(service: TrenchService, map: MapData, root: Node3D, nav_region: Node3D, explosions: ExplosionService, craters: CraterService = null) -> void:
	trenches = service
	_map = map
	_root = root
	_nav_region = nav_region
	_rng.seed = 320
	if explosions != null:
		explosions.exploded.connect(_on_exploded)
	if craters != null:
		craters.crater_made.connect(func(_id: String, point: Vector3, radius: float, _depth: float) -> void:
			for shelter in shelters:
				if shelter.world_box().grow(radius).has_point(point):
					shelter.refresh_earth())


# --- Dónde ----------------------------------------------------------------------------------------------

## Refugio señalando `point`: {"ok": bool, "reason": String, "line": [principio, final], "front", "depth", "trench", "kind"} (sin
## "line" si no hay ninguna trinchera cerca).
func plan_at(point: Vector3, kind_id: String = "") -> Dictionary:
	var kind := ShelterKind.by_id(kind_id)
	var spot := nearest(trenches.trenches, point, kind)
	if not spot.has("side"):
		return spot
	return plan_for(spot["trench"], spot["s"], spot["side"], kind)


## Sitio de un refugio en la trinchera de `list` más cercana a `point`: {"trench", "s", "side"}; sin "side" si no hay o si el
## tramo es corto ("ok" false y "reason").
static func nearest(list: Array[Trench], point: Vector3, kind: ShelterKind) -> Dictionary:
	var best: Trench = null
	var best_s := 0.0
	var best_distance := PICK_REACH
	for trench in list:
		if trench.roofed or trench.ruined or not trench.centers_box().grow(PICK_REACH + 1.0).has_point(Vector2(point.x, point.z)):
			continue
		var s := TrenchDigging._along(trench, point)
		var distance := GroundMath.flat_distance(trench.point_at(s), point)
		if distance < best_distance:
			best_distance = distance
			best = trench
			best_s = s
	if best == null:
		return {"ok": false, "reason": "señala una trinchera"}
	# A media tira de un quiebre no: el frente quedaría torcido.
	var i := best._segment_at(best_s)
	var margin := kind.wide()
	var low := best.distances[i] + margin
	var high := best.distances[i + 1] - margin
	if high < low:
		return {"ok": false, "reason": "el tramo es muy corto: hacen falta %.1f m rectos" % (margin * 2.0), "trench": best}
	best_s = clampf(best_s, low, high)
	var left := Vector3.UP.cross(best.direction_at(best_s))
	return {"trench": best, "s": best_s, "side": 1.0 if (point - best.point_at(best_s)).dot(left) >= 0.0 else -1.0}


## Centro y giro (grados) del objeto del creador para el refugio de `point`: {"point", "yaw"}, o {} si no hay trinchera cerca.
static func fit(list: Array[Trench], point: Vector3, kind: ShelterKind) -> Dictionary:
	var spot := nearest(list, point, kind)
	if not spot.has("side"):
		return {}
	var trench: Trench = spot["trench"]
	var out := Vector3.UP.cross(trench.direction_at(spot["s"])) * float(spot["side"])
	var at := trench.point_at(spot["s"]) + out * (trench.half_top() + 0.05 + TrenchShelter.WALL + kind.length * 0.5)
	return {"point": Vector3(at.x, point.y, at.z), "yaw": rad_to_deg(atan2(out.x, out.z))}


## El plan en `s` m de `trench`, del lado `side` (1: izquierda).
func plan_for(trench: Trench, s: float, side: float, kind: ShelterKind) -> Dictionary:
	var at := GroundMath.flat(trench.point_at(s))
	var out := Vector3.UP.cross(trench.direction_at(s)) * side
	var front := trench.half_top() + 0.05
	var total := front + TrenchShelter.WALL + kind.length + Trench.BATTER
	var plan := {"ok": false, "reason": "", "trench": trench, "line": PackedVector3Array([at, at + out * total]), "front": front, "depth": trench.depth, "kind": kind.id}
	var across := Vector3.UP.cross(out)
	var half := kind.wide()
	for step: float in [-half, 0.0, half]:
		var k := clampi(floori((s + step) / Trench.SECTION), 0, trench.section_count() - 1)
		if not trench.is_section_open(k) or trench.open_depth(k) < MIN_MAIN_DEPTH or s + step < 0.0 or s + step > trench.length:
			plan["reason"] = "ahí la trinchera no está bastante honda o está derrumbada"
			return plan
	var top := -INF
	var low := INF
	for n in 6:
		for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var z := lerpf(front, total, n / 5.0)
			var p := at + out * z + across * x * (half + 0.3)
			if not _map.contains(p + out * 1.5) or not _map.contains(p + across * x * 1.5):
				plan["reason"] = "se sale del mapa"
				return plan
			var y := _map.height_at(p)
			top = maxf(top, y)
			low = minf(low, y)
			for other in trenches.trenches:
				var reach := other.half_top() + (0.35 if other == trench else 1.3)
				if n == 0 and other == trench:
					continue
				if not other.centers_box().grow(reach + 1.0).has_point(Vector2(p.x, p.z)):
					continue
				if GroundMath.flat_distance(other.point_at(TrenchDigging._along(other, p)), p) < reach:
					plan["reason"] = "hay otro refugio ahí" if other.roofed else "choca con otra parte de la trinchera"
					return plan
			if obstacles != null and obstacles.blocks(p, 0.5):
				plan["reason"] = "hay algo en el lugar (casa, camino, árbol o muro)"
				return plan
	if top - low > MAX_GROUND_CHANGE:
		plan["reason"] = "el terreno tiene demasiada pendiente ahí"
		return plan
	plan["ok"] = true
	return plan


## Marca el refugio de `plan` (sin cavar todavía). Devuelve su hueco, o null.
func place(plan: Dictionary) -> Trench:
	if not bool(plan.get("ok", false)):
		return null
	var stub := trenches.add_trench(plan["line"])
	if stub == null:
		return null
	stub.roofed = true
	stub.style = (plan["trench"] as Trench).style
	stub.front = plan["front"]
	var kind := ShelterKind.by_id(str(plan.get("kind", "")))
	stub.width = kind.half * 2.0
	stub.sink = kind.sink
	stub.depth = plan["depth"]
	stub.ramp_start = 0.0
	stub.ramp_end = 0.0
	stub.shelter = {"kind": kind.id, "progress": 0.0, "integrity": 1.0, "curtain": ShelterCurtain.State.HUNG, "dents": []}
	trenches.mark_dirty(stub)
	return stub


## Lo mismo, ya construido (creador de mapas y pruebas).
func place_built(plan: Dictionary, author: bool = false) -> Trench:
	var stub := place(plan)
	if stub == null:
		return null
	stub.author = author
	stub.dig_all()
	build(stub, 1.0)
	return stub


# --- Obra -----------------------------------------------------------------------------------------------

func shelter_of(stub: Trench) -> TrenchShelter:
	return _by_stub.get(stub)


## Refugio (hecho o en obra) cuya loma señala `point`, o null.
func stub_at(point: Vector3) -> Trench:
	for shelter in shelters:
		if shelter.entrance_at(point) != Building.OUTSIDE or shelter.room_at(point) != Building.OUTSIDE:
			return shelter.stub
	for trench in trenches.trenches:
		if trench.roofed and MapTerrain.in_cutout([{"center": _middle(trench), "half": Vector2(trench.length * 0.5, trench.half_top() + 0.6),
				"yaw": atan2(-trench.direction_at(0.0).z, trench.direction_at(0.0).x)}] as Array[Dictionary], point):
			return trench
	return null


static func _middle(trench: Trench) -> Vector2:
	var p := trench.point_at(trench.length * 0.5 + 0.4)
	return Vector2(p.x, p.z)


static func progress_of(stub: Trench) -> float:
	return float(stub.shelter.get("progress", 0.0))


static func integrity_of(stub: Trench) -> float:
	return float(stub.shelter.get("integrity", 1.0))


func is_finished(stub: Trench) -> bool:
	return stub.roofed and stub.remaining_sections() == 0 and progress_of(stub) >= 1.0


func needs_repair(stub: Trench) -> bool:
	return is_finished(stub) and (integrity_of(stub) < 0.98 or int(stub.shelter.get("curtain", 0)) != ShelterCurtain.State.HUNG)


## Avanza `share` de la obra (o de la reparación, con el refugio ya hecho). Devuelve si terminó.
func build(stub: Trench, share: float) -> bool:
	if not stub.roofed:
		return true
	if is_finished(stub) and _by_stub.has(stub):
		return _repair(stub, share)
	stub.shelter["progress"] = minf(1.0, progress_of(stub) + share)
	_sync(stub)
	return progress_of(stub) >= 1.0


func _repair(stub: Trench, share: float) -> bool:
	var shelter: TrenchShelter = _by_stub[stub]
	stub.shelter["integrity"] = minf(1.0, integrity_of(stub) + share)
	if integrity_of(stub) < 1.0:
		return false
	stub.shelter["dents"] = []
	stub.shelter["curtain"] = ShelterCurtain.State.HUNG
	shelter.dents = []
	shelter.refresh_earth()
	if shelter.curtain == null or shelter.curtain.state != ShelterCurtain.State.HUNG:
		shelter.hang_curtain()
	changed.emit(shelter.world_box())
	return true


## Pone en el mundo lo que la obra lleva hecho.
func _sync(stub: Trench) -> void:
	var shelter: TrenchShelter = _by_stub.get(stub)
	if shelter == null:
		if progress_of(stub) < TrenchShelter.STAGE_FRONT:
			return
		shelter = TrenchDugout.new() if ShelterKind.of(stub).dugout else TrenchShelter.new()
		shelter.setup(_map, stub)
		shelter.home_faction = str(stub.shelter.get("faction", ""))
		shelter.dents = (stub.shelter.get("dents", []) as Array).duplicate()
		_root.add_child(shelter)
		if _nav_region != null:
			shelter.nav_root = Node3D.new()
			shelter.nav_root.name = "Nav_%s" % stub.trench_id
			_nav_region.add_child(shelter.nav_root)
			shelter.nav_root.global_transform = shelter.global_transform
		_by_stub[stub] = shelter
		shelters.append(shelter)
	if not shelter.show_stage(progress_of(stub)):
		return
	changed.emit(shelter.world_box())
	if progress_of(stub) >= 1.0:
		if int(stub.shelter.get("curtain", 0)) == ShelterCurtain.State.FALLEN:
			shelter.curtain.drop()
		opened.emit(shelter)


## Los refugios de un campo guardado (después de TrenchService.restore_field).
func restore() -> void:
	for trench in trenches.trenches:
		if trench.roofed and not _by_stub.has(trench) and trench.remaining_sections() == 0:
			_sync(trench)


## Quita el refugio entero: el terreno vuelve.
func remove(stub: Trench) -> void:
	_drop(stub)
	trenches.remove_trench(stub)


func _drop(stub: Trench) -> void:
	var shelter: TrenchShelter = _by_stub.get(stub)
	if shelter == null:
		return
	_by_stub.erase(stub)
	shelters.erase(shelter)
	var box := shelter.world_box()
	# El nodo sigue vivo (quien lo estaba despejando lo tiene a mano) pero vacío: ya no es un sitio al que entrar.
	shelter.close_down()
	collapsed.emit(shelter)
	changed.emit(box)


func clear_all() -> void:
	for shelter: TrenchShelter in shelters.duplicate():
		_drop(shelter.stub)


# --- Vista y ocupación ----------------------------------------------------------------------------------

## ¿Alguna cortina tapa la vista de `from` a `to`?
func blocks_sight(from: Vector3, to: Vector3) -> bool:
	for shelter in shelters:
		if shelter.curtain != null and shelter.curtain.blocks(from, to):
			return true
	return false


# --- Daño -----------------------------------------------------------------------------------------------

## Parte de la resistencia que quita una carga de `charge_kg` a `distance` m del techo o las paredes.
static func blast_damage(charge_kg: float, distance: float, inside: bool = false, frailty: float = 1.0) -> float:
	var k := pow(maxf(charge_kg, 0.0), 1.0 / 3.0)
	if k <= 0.0:
		return 0.0
	var left := maxf(0.0, 1.0 - distance / k / REACH)
	return STRENGTH * k * k * left * left * (INSIDE_SHARE if inside else 1.0) * frailty


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if report.definition == null or report.definition.charge_kg <= 0.0:
		return
	blast(report.origin, report.definition.charge_kg)


func blast(origin: Vector3, charge_kg: float) -> void:
	var k := pow(charge_kg, 1.0 / 3.0)
	for shelter: TrenchShelter in shelters.duplicate():
		var distance := shelter.distance_to(origin)
		if shelter.curtain != null and distance < ShelterCurtain.REACH * k:
			shelter.curtain.blast(origin, charge_kg, _is_covered(shelter, origin))
			shelter.stub.shelter["curtain"] = shelter.curtain.state
		var inside := shelter.is_inside(origin)
		var harm := blast_damage(charge_kg, distance, inside, shelter.kind.frailty)
		if harm < 0.004:
			continue
		var stub := shelter.stub
		var left := integrity_of(stub) - harm
		stub.shelter["integrity"] = maxf(0.0, left)
		_dust(shelter, harm)
		if left <= 0.0:
			collapse(stub)
			continue
		if not inside and distance < 0.7:
			shelter.dent(origin, clampf(0.62 * k, 0.35, 1.5), minf(0.3 * k, shelter.kind.earth + 0.05))
			stub.shelter["dents"] = shelter.dents.duplicate()
			changed.emit(shelter.world_box())


func _is_covered(shelter: TrenchShelter, origin: Vector3) -> bool:
	if not shelter.is_inside_tree():
		return false
	var query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.15, shelter.curtain.frame.origin, 1)
	return not shelter.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Se viene abajo: hiere a los de adentro y queda un pozo con los rollizos rotos.
func collapse(stub: Trench) -> void:
	var shelter: TrenchShelter = _by_stub.get(stub)
	if shelter == null:
		return
	_dust(shelter, 2.0)
	if structures != null:
		structures.crush_inside(shelter.global_transform, AABB(Vector3(-shelter.kind.half, 0.0, 0.1), Vector3(shelter.kind.half * 2.0, 1.9, shelter.kind.length)), CRUSH_DAMAGE)
	if splinters != null:
		for n in 26:
			var at := shelter.global_transform * Vector3(_rng.randf_range(-1.5, 1.5), shelter.ceiling, _rng.randf_range(0.1, shelter.kind.length))
			splinters.add(Transform3D(Basis.from_euler(Vector3(_rng.randf() * 3.0, _rng.randf() * 3.0, _rng.randf())), at), Vector3(_rng.randf_range(0.2, 0.6), 0.03, 0.09),
				Vector3(_rng.randf_range(-2.0, 2.0), _rng.randf_range(1.0, 4.0), _rng.randf_range(-2.0, 2.0)), TrenchRevetment.WOOD[n % 4])
	_drop(stub)
	stub.roofed = false
	stub.ruined = true
	stub.shelter = {}
	for k in stub.section_count():
		var amount := stub.dug[k] * (0.5 + 0.2 * _rng.randf())
		# La boca queda abierta: los heridos se pueden sacar.
		if stub.section_distance(k) < stub.front + 0.8:
			amount *= 0.35
		stub.fill_left[k] = amount
		stub.fill_right[k] = amount
	stub.revision += 1
	trenches.mark_dirty(stub)


func _dust(shelter: TrenchShelter, harm: float) -> void:
	if structures == null:
		return
	for n in clampi(roundi(harm * 6.0), 1, 8):
		structures.dust_at(shelter.global_transform * Vector3(_rng.randf_range(-1.2, 1.2), shelter.ceiling - 0.1, _rng.randf_range(0.2, shelter.kind.length)),
			TrenchDressing.TOPSOIL, clampi(roundi(20.0 * harm), 4, 40))

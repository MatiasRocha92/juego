class_name CoverService
extends Node

## Candidatos de cobertura de una batalla y sus reservas (doc 03 §2). Es el único que
## escribe reservas. Un candidato tiene como mucho un dueño y un soldado reserva como mucho
## un candidato. La reserva se renueva mientras el dueño va hacia el punto o uno de sus
## puntos de asomo, o está en ellos, y
## se libera al morir, al quedarse lejos (STOP, bloqueo, otra orden) o al caducar sin
## renovarse. Una reserva hecha con otra revisión del candidato deja de valer.
##
## Cobertura continua (D125). Los CoverVolume no tienen puestos fijos: son superficies (una
## por cara) y `candidates_near` genera los sitios al momento, en cualquier tramo de la cara:
## cada fila se reparte cada `spacing` a partir del punto de la cara más cercano a `anchor`
## (donde apunta el jugador, o donde está el soldado), redondeado a SPOT_LATTICE para poder
## reutilizar el candidato. Un sitio reservado ocupa el sitio de un cuerpo: no se ofrece ni
## se puede reservar otro a menos de BODY_CLEARANCE (`blocking_holder`). Los sitios que nadie
## reserva desaparecen a los OFFER_SECONDS de ofrecerse por última vez. Los CoverPoint de
## autor (laboratorios de prueba) siguen siendo puestos fijos.

signal reservation_changed(candidate_id: String, owner_id: String)
## Un puesto deja de existir (`remove`; la destrucción de M5 lo usará, D095; o un sitio
## ofrecido que nadie reservó, D125).
signal candidate_removed(candidate_id: String)

const ID_PREFIX: String = "CV"
## Sin renovar durante este tiempo, una reserva caduca (red de seguridad).
const RESERVATION_EXPIRY_SECONDS: float = 30.0
## Más lejos que esto del punto, y sin ir hacia él, el dueño lo ha abandonado.
const LEAVE_DISTANCE: float = 1.0
## Tolerancia para reconocer que el destino de un soldado es el punto reservado.
const DESTINATION_TOLERANCE: float = 0.75
const MAINTENANCE_INTERVAL_TICKS: int = 12
## Un sitio generado vale si el navmesh pasa a esto o menos de él.
const NAVMESH_TOLERANCE: float = 0.3
## Sitio que ocupa un cuerpo (D125): dos sitios reservados no están más cerca que esto.
const BODY_CLEARANCE: float = 0.75
## Rejilla a la que se redondea dónde empieza el reparto de una cara (reutiliza candidatos).
const SPOT_LATTICE: float = 0.2
## Un sitio ofrecido y no reservado desaparece pasado este tiempo.
const OFFER_SECONDS: float = 30.0

var _candidates: Array[CoverCandidate] = []
var _by_id: Dictionary = {}
## Último número de ID dado: un ID no se reutiliza aunque se quite su puesto.
var _serial: int = 0
var _clock: SimulationClock
var _registry: EntityRegistry
var _map: RID
## CoverVolume a la espera del navmesh: [{node, owner_id}].
var _pending_volumes: Array[Dictionary] = []
## F8-4: superficies quitadas porque su cuerpo desapareció (pruebas y medidas).
var surfaces_removed: int = 0
## Superficies (D125), ver CoverVolume.faces, más owner_id.
var _surfaces: Array[Dictionary] = []
## "surface_id|paso|fila" → CoverCandidate, o null si ese sitio no cae en el navmesh.
var _spot_cache: Dictionary = {}
## candidate_id → tick en que se ofreció por última vez (solo sitios generados).
var _offered_tick: Dictionary = {}
## soldier_id → CoverCandidate que reserva (índice de `reserved_by`).
var _held: Dictionary = {}
## Sitios que faltan revisar tras cambiar el navmesh.
var _recheck: Array[CoverCandidate] = []
const RECHECKS_PER_STEP: int = 3
## Sitios que se miran por paso, preguntando o no.
const RECHECK_LOOKS: int = 60
var _footing := CoverFooting.new()
## Puestos de autor (CoverPoint), en orden de ID.
var _authored: Array[CoverCandidate] = []
## candidate_id → clave de `_spot_cache` (solo sitios generados).
var _key_of: Dictionary = {}


func setup(clock: SimulationClock, registry: EntityRegistry) -> void:
	_clock = clock
	_registry = registry


## Registra los CoverPoint que haya bajo `root`, ordenados por ruta en la escena para que
## los IDs sean estables entre ejecuciones. Las superficies de los CoverVolume quedan
## pendientes hasta `add_generated`, que necesita el navmesh.
func collect(root: Node) -> void:
	var points: Array[Node] = root.find_children("*", "CoverPoint", true, false)
	points.sort_custom(func(a: Node, b: Node) -> bool: return str(a.get_path()) < str(b.get_path()))
	for node in points:
		var point := node as CoverPoint
		var candidate := CoverCandidate.new()
		candidate.owner_id = point.cover_owner.name if point.cover_owner != null else ""
		candidate.position = point.global_position
		candidate.normal = -point.toward_cover()
		candidate.peek_positions = point.peek_positions()
		_add(candidate)
		_authored.append(candidate)
	var volumes: Array[Node] = root.find_children("*", "CoverVolume", true, false)
	volumes.sort_custom(func(a: Node, b: Node) -> bool: return str(a.get_path()) < str(b.get_path()))
	for node in volumes:
		_pending_volumes.append({"node": node, "owner_id": String(node.get_parent().name)})


## Registra las superficies de los CoverVolume pendientes; los sitios se generan después,
## contra el navmesh de `map` (uno pegado a otra cobertura o en un hueco donde no cabe un
## cuerpo no está en él). Devuelve cuántas superficies añadió.
func add_generated(map: RID) -> int:
	_map = map
	_footing.set_map(map)
	_footing.prepare(_surfaces)
	var added := 0
	for pending in _pending_volumes:
		if not is_instance_valid(pending["node"]) or not (pending["node"] as Node).is_inside_tree():
			continue
		added += _add_faces(pending["node"], pending["owner_id"])
	_pending_volumes.clear()
	return added


func _add_faces(volume: CoverVolume, owner_id: String) -> int:
	var added := 0
	for face in volume.faces(owner_id):
		face["owner_id"] = owner_id
		face["volume"] = volume
		_surfaces.append(face)
		_footing.prepare([face] as Array[Dictionary])
		added += 1
	return added


## F8-4 (JUG-116, D308): cobertura nueva durante la batalla (una pared rota, un escombro grande). Con el
## navmesh ya listo, sus superficies valen al momento; si no, esperan a `add_generated`. `owner_id`
## (único en la batalla) da nombre a sus superficies.
func add_volume(volume: CoverVolume, owner_id: String) -> void:
	if _map.is_valid():
		_add_faces(volume, owner_id)
	else:
		_pending_volumes.append({"node": volume, "owner_id": owner_id})


## F8-4: quita las superficies cuyo CoverVolume ya no está en el mundo (su pared o su escombro se
## rompió, cayó o se retiró) y los sitios generados en ellas; quien tenía reservado uno lo pierde (su IA
## busca otro). Devuelve cuántas superficies quitó.
func prune_dead() -> int:
	var gone: Dictionary = {}
	var kept: Array[Dictionary] = []
	for face in _surfaces:
		# Un objeto ya liberado es igual a null: se mira si la superficie tiene cuerpo, no su valor.
		var volume: Variant = face.get("volume")
		if face.has("volume") and (not is_instance_valid(volume) or not (volume as Node).is_inside_tree()):
			gone[face["surface_id"]] = true
			_footing.remove(face["surface_id"])
		else:
			kept.append(face)
	if gone.is_empty():
		return 0
	_surfaces = kept
	for candidate in _candidates.duplicate():
		if gone.has(candidate.surface_id):
			remove(candidate.candidate_id)
	for key: String in _spot_cache.keys():
		if gone.has(key.get_slice("|", 0)):
			_spot_cache.erase(key)
	surfaces_removed += gone.size()
	return gone.size()


## F8-4: el navmesh cambió (cráter, brecha, escombro): los sitios que no caían en él se vuelven a mirar, y
## los ofrecidos que ya no caen en él (y nadie reserva) se quitan.
## JUG-318: las respuestas nuevas se preparan en un hilo (CoverFooting) y al llegar se revisan los sitios.
func navigation_changed() -> void:
	if _map.is_valid():
		_footing.navigation_changed(_surfaces)


## JUG-318: llegaron las respuestas del navmesh nuevo.
func _footing_changed() -> void:
	for key: String in _spot_cache.keys():
		if _spot_cache[key] == null:
			_spot_cache.erase(key)
	_recheck.clear()
	for candidate in _candidates:
		if not candidate.surface_id.is_empty() and candidate.reserved_by.is_empty():
			_recheck.append(candidate)


## Mira si los siguientes sitios ofrecidos siguen cayendo en el navmesh nuevo. Los que el hilo no respondió se preguntan,
## de a `asks` por paso (0,45 ms cada uno).
func _step_recheck(asks: int) -> void:
	var looked := 0
	while asks > 0 and looked < RECHECK_LOOKS and not _recheck.is_empty():
		looked += 1
		var candidate: CoverCandidate = _recheck.pop_back()
		if not _by_id.has(candidate.candidate_id) or not candidate.reserved_by.is_empty():
			continue
		if not _footing.knows(candidate.surface_id, candidate.position):
			asks -= 1
		if not _footing.holds({"surface_id": candidate.surface_id}, candidate.position):
			remove(candidate.candidate_id)


func surfaces() -> Array[Dictionary]:
	return _surfaces


func _add(candidate: CoverCandidate) -> void:
	_serial += 1
	candidate.candidate_id = "%s-%02d" % [ID_PREFIX, _serial]
	_candidates.append(candidate)
	_by_id[candidate.candidate_id] = candidate


## La muerte libera en el acto. El resto de finales se revisan al acabar el frame: una
## orden que sustituye a otra emite el final de la vieja antes de empezar la nueva, y en
## ese instante el soldado aún no va hacia el punto que acaba de reservar.
func watch_unit(soldier: Soldier) -> void:
	soldier.went_down.connect(func(entity_id: String, _killer_id: String) -> void: release_all(entity_id))
	soldier.order_finished.connect(func(_entity_id: String, _outcome: OrderOutcome.Kind) -> void:
		_maintain_holder_of.call_deferred(soldier))


## Todos los candidatos registrados ahora: los de autor y los sitios generados que siguen
## vivos (para depurar y medir). Para elegir dónde cubrirse, `candidates_near`.
func candidates() -> Array[CoverCandidate]:
	return _candidates


## Candidatos a ≤ `radius` de `center` en el plano: los de autor, los sitios reservados y, en
## cada superficie, los sitios generados repartidos desde el punto de la cara más cercano a
## `anchor` (INF: `center`), sin los que caen a menos de BODY_CLEARANCE de uno reservado.
## `per_surface` > 0 limita los sitios nuevos por fila de cada superficie (los más cercanos a
## `anchor`).
func candidates_near(center: Vector3, radius: float, anchor: Vector3 = Vector3.INF,
		per_surface: int = 0) -> Array[CoverCandidate]:
	var from := center if not anchor.is_finite() else anchor
	var result: Array[CoverCandidate] = []
	var reserved: Array[CoverCandidate] = []
	var seen: Dictionary = {}
	for candidate: CoverCandidate in _held.values():
		if _is_held(candidate):
			reserved.append(candidate)
	for candidate in _authored:
		if GroundMath.reach_distance(candidate.position, center) <= radius:
			result.append(candidate)
	for candidate in reserved:
		if not candidate.surface_id.is_empty() and GroundMath.reach_distance(candidate.position, center) <= radius:
			result.append(candidate)
			seen[candidate] = true
	for face in _surfaces:
		if _distance_to_face(face, center) > radius + face["depths"][-1]:
			continue
		for row in (face["depths"] as Array).size():
			var taken := 0
			for offset in _row_offsets(face, from, per_surface):
				var spot := _spot(face, offset, row)
				if spot == null or seen.has(spot) \
						or GroundMath.reach_distance(spot.position, center) > radius \
						or _blocked(spot, reserved):
					continue
				result.append(spot)
				seen[spot] = true
				_offered_tick[spot.candidate_id] = _clock.tick if _clock != null else 0
				taken += 1
				if per_surface > 0 and taken >= per_surface:
					break
	return result


## Hay una cobertura a ≤ `distance` de `point`: una cara de CoverVolume o un puesto de autor.
func is_near_surface(point: Vector3, distance: float) -> bool:
	for face in _surfaces:
		if _distance_to_face(face, point) <= distance:
			return true
	for candidate in _authored:
		if GroundMath.reach_distance(candidate.position, point) <= distance:
			return true
	return false


## Sitios reservados ahora (con su dueño vigente).
func held_spots() -> Array[CoverCandidate]:
	var spots: Array[CoverCandidate] = []
	for candidate: CoverCandidate in _held.values():
		if _is_held(candidate):
			spots.append(candidate)
	return spots


## Dueño de un sitio reservado a menos de BODY_CLEARANCE de `candidate` que no sea
## `soldier_id` ni esté en `except` (IDs), o "". Entre puestos de autor no cuenta (los coloca
## el autor).
func blocking_holder(candidate: CoverCandidate, soldier_id: String, except: Dictionary = {}) -> String:
	for other: CoverCandidate in _held.values():
		if other == candidate or other.reserved_by == soldier_id or except.has(other.reserved_by) or not _is_held(other):
			continue
		if candidate.surface_id.is_empty() and other.surface_id.is_empty():
			continue
		if GroundMath.reach_distance(other.position, candidate.position) < BODY_CLEARANCE:
			return other.reserved_by
	return ""


func get_candidate(candidate_id: String) -> CoverCandidate:
	return _by_id.get(candidate_id)


## Libre para `soldier_id`: sin dueño, con dueño caducado o con revisión vieja, o ya suyo, y
## sin otro sitio reservado encima (D125).
func is_available(candidate: CoverCandidate, soldier_id: String) -> bool:
	if candidate.reserved_by != soldier_id and _is_held(candidate):
		return false
	return blocking_holder(candidate, soldier_id).is_empty()


## Reserva `candidate_id` para `soldier_id` y le suelta la que tuviera antes.
func reserve(candidate_id: String, soldier_id: String) -> bool:
	var candidate := get_candidate(candidate_id)
	if candidate == null or not is_available(candidate, soldier_id):
		return false
	var previous: CoverCandidate = _held.get(soldier_id)
	if previous != null and previous != candidate:
		release(previous.candidate_id, soldier_id)
	if candidate.reserved_by != soldier_id and _held.get(candidate.reserved_by) == candidate:
		_held.erase(candidate.reserved_by)
	candidate.reserved_by = soldier_id
	candidate.reserved_revision = candidate.revision
	candidate.renewed_tick = _clock.tick
	_held[soldier_id] = candidate
	reservation_changed.emit(candidate_id, soldier_id)
	return true


func renew(candidate_id: String, soldier_id: String) -> bool:
	var candidate := get_candidate(candidate_id)
	if candidate == null or candidate.reserved_by != soldier_id or not _is_held(candidate):
		return false
	candidate.renewed_tick = _clock.tick
	return true


## Solo el dueño libera. Devuelve si había algo que liberar.
func release(candidate_id: String, soldier_id: String) -> bool:
	var candidate := get_candidate(candidate_id)
	if candidate == null or candidate.reserved_by != soldier_id:
		return false
	candidate.reserved_by = ""
	candidate.reserved_revision = -1
	if _held.get(soldier_id) == candidate:
		_held.erase(soldier_id)
	if _offered_tick.has(candidate_id) and _clock != null:
		_offered_tick[candidate_id] = _clock.tick
	reservation_changed.emit(candidate_id, "")
	return true


func release_all(soldier_id: String) -> void:
	var candidate: CoverCandidate = _held.get(soldier_id)
	if candidate != null:
		release(candidate.candidate_id, soldier_id)
	for other in _candidates:
		if other.reserved_by == soldier_id:
			release(other.candidate_id, soldier_id)


## Quita un puesto (D095): libera su reserva y avisa con `candidate_removed`. Quien lo tenga
## guardado por su ID ya no podrá reservarlo. Devuelve si existía.
func remove(candidate_id: String) -> bool:
	var candidate := get_candidate(candidate_id)
	if candidate == null:
		return false
	if not candidate.reserved_by.is_empty():
		release(candidate_id, candidate.reserved_by)
	_candidates.erase(candidate)
	_by_id.erase(candidate_id)
	_offered_tick.erase(candidate_id)
	_authored.erase(candidate)
	if _key_of.has(candidate_id):
		_spot_cache.erase(_key_of[candidate_id])
		_key_of.erase(candidate_id)
	candidate_removed.emit(candidate_id)
	return true


## Cambiar la geometría de un candidato sube su revisión e invalida su reserva.
func bump_revision(candidate_id: String) -> void:
	var candidate := get_candidate(candidate_id)
	if candidate != null:
		candidate.revision += 1


func holder_of(candidate_id: String) -> String:
	var candidate := get_candidate(candidate_id)
	return candidate.reserved_by if candidate != null and _is_held(candidate) else ""


## Candidato reservado ahora por `soldier_id`, o null.
func held_by(soldier_id: String) -> CoverCandidate:
	var candidate: CoverCandidate = _held.get(soldier_id)
	return candidate if candidate != null and candidate.reserved_by == soldier_id and _is_held(candidate) else null


## El soldado está en su cobertura reservada (no solo yendo hacia ella).
func is_in_cover(soldier: Soldier) -> bool:
	var candidate := held_by(soldier.entity_id)
	return candidate != null and not soldier.locomotion.is_moving \
		and GroundMath.reach_distance(soldier.global_position, candidate.position) <= LEAVE_DISTANCE


func _exit_tree() -> void:
	_footing.finish()


func _physics_process(_delta: float) -> void:
	if _footing.step():
		_footing_changed()
	_step_recheck(RECHECKS_PER_STEP)
	if _clock == null or _clock.tick % MAINTENANCE_INTERVAL_TICKS != 0:
		return
	prune_dead()
	for candidate: CoverCandidate in _held.values().duplicate():
		var holder := _registry.get_entity(candidate.reserved_by) as Soldier
		if holder == null or not _is_held(candidate):
			release(candidate.candidate_id, candidate.reserved_by)
		else:
			_maintain(candidate, holder)
	_prune_offers()


## Quita los sitios generados que nadie reserva desde hace OFFER_SECONDS.
func _prune_offers() -> void:
	var limit := int(OFFER_SECONDS * SimulationClock.TICKS_PER_SECOND)
	for candidate_id: String in _offered_tick.keys():
		var candidate := get_candidate(candidate_id)
		if candidate != null and candidate.reserved_by.is_empty() and _clock.tick - int(_offered_tick[candidate_id]) > limit:
			remove(candidate_id)


func _maintain_holder_of(soldier: Soldier) -> void:
	if not is_instance_valid(soldier):
		return
	var candidate: CoverCandidate = _held.get(soldier.entity_id)
	if candidate != null and candidate.reserved_by == soldier.entity_id:
		_maintain(candidate, soldier)


func _maintain(candidate: CoverCandidate, holder: Soldier) -> void:
	if not holder.is_capable():
		release(candidate.candidate_id, holder.entity_id)
		return
	var near := _near_post(candidate, holder.global_position, LEAVE_DISTANCE)
	var heading := holder.locomotion.is_moving \
		and _near_post(candidate, holder.locomotion.target, DESTINATION_TOLERANCE)
	# JUG-084 (D271): apartado para dejar pasar a otro, vuelve: el puesto sigue siendo suyo.
	if near or heading or holder.giving_way:
		renew(candidate.candidate_id, holder.entity_id)
	else:
		release(candidate.candidate_id, holder.entity_id)


## El puesto es el punto de cobertura y sus puntos de asomo: asomarse no es abandonarlo.
static func _near_post(candidate: CoverCandidate, point: Vector3, tolerance: float) -> bool:
	if GroundMath.reach_distance(point, candidate.position) <= tolerance:
		return true
	for peek in candidate.peek_positions:
		if GroundMath.reach_distance(point, peek) <= tolerance:
			return true
	return false


func _is_held(candidate: CoverCandidate) -> bool:
	if candidate.reserved_by.is_empty() or candidate.reserved_revision != candidate.revision:
		return false
	var expiry_ticks := RESERVATION_EXPIRY_SECONDS * SimulationClock.TICKS_PER_SECOND
	return _clock.tick - candidate.renewed_tick <= expiry_ticks


# --- Sitios generados (D125) ------------------------------------------------------------------

## Distancia en el plano de `point` al tramo de la cara.
static func _distance_to_face(face: Dictionary, point: Vector3) -> float:
	var along: Vector3 = face["along"]
	var half_width: float = face["half_width"]
	var center: Vector3 = face["center"]
	var a := center - along * half_width
	var b := center + along * half_width
	var closest := Geometry3D.get_closest_point_to_segment(GroundMath.flat(point), GroundMath.flat(a), GroundMath.flat(b))
	return closest.distance_to(GroundMath.flat(point))


## Desplazamientos de una fila: desde el punto de la cara más cercano a `from` (redondeado a
## SPOT_LATTICE y dentro del tramo útil), hacia los dos lados cada `spacing`, primero los más
## cercanos a ese punto.
static func _row_offsets(face: Dictionary, from: Vector3, per_surface: int) -> Array[float]:
	var usable: float = face["usable"]
	var spacing: float = face["spacing"]
	var start := clampf((from - (face["center"] as Vector3)).dot(face["along"]), -usable, usable)
	start = clampf(snappedf(start, SPOT_LATTICE), -usable, usable)
	var offsets: Array[float] = [start]
	var steps := int(ceil(2.0 * usable / spacing)) + 1
	for k in range(1, steps + 1):
		for side in [1.0, -1.0]:
			var offset: float = start + side * k * spacing
			if absf(offset) <= usable + 0.001:
				offsets.append(offset)
		if per_surface > 0 and offsets.size() >= per_surface:
			break
	return offsets


## El sitio de `face` a `offset` en la fila `row` (lo crea la primera vez), o null si no cae
## en el navmesh.
func _spot(face: Dictionary, offset: float, row: int) -> CoverCandidate:
	var key := "%s|%d|%d" % [face["surface_id"], roundi(offset / SPOT_LATTICE), row]
	if _spot_cache.has(key):
		var cached: CoverCandidate = _spot_cache[key]
		if cached == null or _by_id.has(cached.candidate_id):
			return cached
	var depth: float = face["depths"][row]
	var position: Vector3 = face["center"] + face["normal"] * depth + face["along"] * offset
	if not _footing.holds(face, position):
		_spot_cache[key] = null
		return null
	var candidate := CoverCandidate.new()
	candidate.owner_id = face["owner_id"]
	candidate.surface_id = face["surface_id"]
	candidate.position = position
	candidate.normal = face["normal"]
	for peek in CoverVolume.peeks_for(face, offset, depth):
		if _footing.holds(face, peek):
			candidate.peek_positions.append(peek)
	_add(candidate)
	_spot_cache[key] = candidate
	_key_of[candidate.candidate_id] = key
	return candidate


func _blocked(spot: CoverCandidate, reserved: Array[CoverCandidate]) -> bool:
	for other in reserved:
		if other != spot and GroundMath.reach_distance(other.position, spot.position) < BODY_CLEARANCE:
			return true
	return false

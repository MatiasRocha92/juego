class_name DebrisPhysics
extends RefCounted

## JUG-312 (D626): peso y apoyo de los escombros de StructureService. Un trozo solo se da por posado si su centro de masa cae
## entre los puntos donde se apoya; si no, sigue siendo un cuerpo rígido y el motor lo vuelca. Los de obra se quiebran al golpear
## fuerte o al quedar en puente o en voladizo de más; su peso carga la pieza de la casa donde caen, y otra explosión los
## levanta y los parte.

## Holgura (m) para que el centro de masa cuente como sostenido, y lo que se bajan las formas para buscar contactos.
const BALANCE_MARGIN: float = 0.07
const CONTACT_DROP: float = 0.05
const MAX_CONTACTS: int = 24
## Escombros que se recorren como mucho buscando el suelo.
const MAX_CHAIN: int = 24
const PILE_SECONDS: float = 1.8
## Quieto todo este rato con el motor moviéndolo: está trabado, diga lo que diga la cuenta.
const TRUST_SECONDS: float = 2.4
## Desde esta edad (s), lo que casi no se mueve pierde el temblor (un marco de ventana liviano se hamacaba 20 s).
const CALM_SECONDS: float = 4.0
const CALM_SPEED: float = 0.6
## Veces que un escombro puede volver a caer por falta de equilibrio en la misma explosión: después está trabado de verdad.
const MAX_WAKES: int = 2
## Golpe (m/s que pierde de un paso a otro) que quiebra un trozo de ladrillo u hormigón de más de MIN_SPLIT m.
const BREAK_SPEED: float = 4.5
const MIN_SPLIT: float = 0.9
const MAX_SPLITS: int = 3
const SPLITS_PER_STEP: int = 2
## Luz entre apoyos y voladizo que aguantan una placa y una viga de madera.
const SPAN: Dictionary = {false: Vector2(1.5, 0.8), true: Vector2(3.6, 1.8)}
const THICK: float = 0.45
const SPOT_STEP: float = 0.25
const SPOT_GAP: float = 0.1
## Kilos por m² que un piso y un techo aguantan de más sin contar.
const LIVE_LOAD: Dictionary = {StructureGraph.Kind.SLAB: 200.0, StructureGraph.Kind.ROOF: 80.0}
const MIN_LOAD: float = 40.0
## Explosión sobre escombros ya posados: alcance (m por raíz cúbica de kilo), empujón y cuántos como mucho.
const BLAST_REACH: float = 1.4
const BLAST_SPLIT: float = 0.6
const BLAST_SPEED: float = 7.0
const MAX_BLASTED: int = 10

var service: StructureService
## Contadores (pruebas).
var split_count: int = 0
var tipped_count: int = 0
var _speed: Dictionary = {}
var _hit: Array[RigidBody3D] = []
var _query := PhysicsShapeQueryParameters3D.new()


func _init(owner: StructureService) -> void:
	service = owner


# --- Equilibrio ------------------------------------------------------------------------------

## Puntos (mundo) donde `body` toca por debajo o al costado algo fijo, u otro trozo que también lleva PILE_SECONDS quieto
## (varios quietos uno sobre otro se posan juntos: si no, cada uno espera al otro).
func contacts(space: PhysicsDirectSpaceState3D, body: CollisionObject3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var rests := service.rest_of(body)
	_query.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER
	var ignored: Array[RID] = [body.get_rid()]
	for child in body.get_children():
		var shape := child as CollisionShape3D
		if shape == null or shape.shape == null:
			continue
		_query.shape = shape.shape
		_query.transform = shape.global_transform.translated(Vector3.DOWN * CONTACT_DROP)
		_query.exclude = ignored
		for result in space.intersect_shape(_query, 12):
			if result["collider"] is RigidBody3D and not ignored.has(result["rid"]) and not (rests > PILE_SECONDS and service.rest_of(result["collider"]) > PILE_SECONDS):
				ignored.append(result["rid"])
		_query.exclude = ignored
		var pairs := space.collide_shape(_query, MAX_CONTACTS)
		for k in range(0, pairs.size(), 2):
			points.append((pairs[k] + pairs[k + 1]) * 0.5)
		# El terreno de altura no siempre da contacto con una caja apoyada justo encima: sus esquinas bajas.
		var box := shape.shape as BoxShape3D
		if box != null:
			for n in 8:
				var corner := shape.global_transform * (box.size * 0.5 * Vector3(1 if n & 1 else -1, 1 if n & 2 else -1, 1 if n & 4 else -1))
				var ray := PhysicsRayQueryParameters3D.create(corner + Vector3.UP * 0.12, corner + Vector3.DOWN * 0.08, _query.collision_mask, ignored)
				if not space.intersect_ray(ray).is_empty():
					points.append(corner)
	return points


static func center_of(body: Node3D) -> Vector3:
	var sum := Vector3.ZERO
	var volume := 0.0
	for child in body.get_children():
		var shape := child as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D:
			continue
		var size := (shape.shape as BoxShape3D).size
		var part := size.x * size.y * size.z
		sum += shape.global_position * part
		volume += part
	return sum / volume if volume > 0.0 else body.global_position


## Si el centro de masa cae dentro de lo que encierran los apoyos, con al menos uno por debajo.
static func holds(center: Vector3, points: PackedVector3Array) -> bool:
	var flat := PackedVector2Array()
	var below := false
	for point in points:
		below = below or point.y < center.y + 0.02
		flat.append(Vector2(point.x, point.z))
	if not below:
		return false
	var at := Vector2(center.x, center.z)
	var hull := Geometry2D.convex_hull(flat) if flat.size() >= 3 else flat
	if hull.size() >= 4 and Geometry2D.is_point_in_polygon(at, hull):
		return true
	for k in hull.size():
		var next := hull[(k + 1) % hull.size()]
		if Geometry2D.get_closest_point_to_segment(at, hull[k], next).distance_to(at) <= BALANCE_MARGIN:
			return true
	return false


## Si `body` está en equilibrio. Uno que ya volvió a caer MAX_WAKES veces está trabado: basta con que toque algo.
func is_balanced(space: PhysicsDirectSpaceState3D, body: CollisionObject3D) -> bool:
	var points := contacts(space, body)
	if points.is_empty() or not _is_grounded(space, body):
		return false
	return _wakes_of(body) >= MAX_WAKES or service.rest_of(body) > TRUST_SECONDS or holds(center_of(body), points)


## Si la cadena de escombros en que se apoya llega a algo que no es un escombro: dos trozos en el aire se sostenían uno al otro.
func _is_grounded(space: PhysicsDirectSpaceState3D, body: CollisionObject3D) -> bool:
	var seen := {body: true}
	var queue: Array[CollisionObject3D] = [body]
	var head := 0
	_query.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER
	while head < queue.size() and head < MAX_CHAIN:
		var piece := queue[head]
		head += 1
		_query.exclude = [piece.get_rid()]
		for child in piece.get_children():
			var shape := child as CollisionShape3D
			if shape == null or shape.shape == null:
				continue
			_query.shape = shape.shape
			_query.transform = shape.global_transform.translated(Vector3.DOWN * CONTACT_DROP)
			for result in space.intersect_shape(_query, 12):
				var other: Object = result["collider"]
				if not service.is_loose(other):
					return true
				# Los que aún se mueven no llevan a ningún lado, salvo los que se están posando juntos.
				if not seen.has(other) and (other is StaticBody3D or service.rest_of(other) > PILE_SECONDS):
					seen[other] = true
					queue.append(other)
			if _over_ground(space, piece, shape):
				return true
	return head >= MAX_CHAIN


## El terreno de altura no siempre da contacto con una caja apoyada justo encima.
func _over_ground(space: PhysicsDirectSpaceState3D, piece: CollisionObject3D, shape: CollisionShape3D) -> bool:
	var box := shape.shape as BoxShape3D
	if box == null:
		return false
	for n in 8:
		var corner := shape.global_transform * (box.size * 0.5 * Vector3(1 if n & 1 else -1, 1 if n & 2 else -1, 1 if n & 4 else -1))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(corner + Vector3.UP * 0.12, corner + Vector3.DOWN * 0.08, _query.collision_mask, [piece.get_rid()]))
		if not hit.is_empty() and not service.is_loose(hit["collider"]):
			return true
	return false


func _wakes_of(body: Node) -> int:
	var entry: Vector2i = body.get_meta(&"wakes", Vector2i.ZERO)
	return entry.y if entry.x == service._blast_serial else 0


## `rubble` queda posado como estaba `body`; uno trabado, con una oportunidad menos.
func settle(body: Node, rubble: Node) -> void:
	var jammed := int(service.rest_of(body) > TRUST_SECONDS)
	rubble.set_meta(&"wakes", Vector2i(service._blast_serial, _wakes_of(body) + jammed))
	rubble.set_meta(&"jammed", jammed > 0)
	rubble.set_meta(&"splits", body.get_meta(&"splits", 0))


## Como `is_balanced`, cuando nada cambió desde que se posó: el que ya demostró que está trabado se queda si toca algo.
func still_holds(space: PhysicsDirectSpaceState3D, rubble: CollisionObject3D) -> bool:
	return is_balanced(space, rubble) or bool(rubble.get_meta(&"jammed", false)) and not contacts(space, rubble).is_empty() and _is_grounded(space, rubble)


## Uno que se pone ya posado (partida guardada): solo cae si no toca nada.
func trust(rubble: Node) -> void:
	rubble.set_meta(&"wakes", Vector2i(service._blast_serial, MAX_WAKES))


## `rubble` vuelve a caer: lo que recuerda pasa al cuerpo nuevo.
func woke(rubble: Node, body: Node) -> void:
	unload(rubble)
	tipped_count += 1
	body.set_meta(&"wakes", Vector2i(service._blast_serial, _wakes_of(rubble) + 1))
	body.set_meta(&"splits", rubble.get_meta(&"splits", 0))


# --- Quiebre ---------------------------------------------------------------------------------

## Anota los que frenaron de golpe en este paso.
func watch(body: RigidBody3D) -> void:
	var before: Vector3 = _speed.get(body, Vector3.ZERO)
	var now := body.linear_velocity
	_speed[body] = now
	var calm := now.length() < CALM_SPEED and float(service._age[body]) > CALM_SECONDS
	if calm != (body.angular_damp > 1.0):
		body.angular_damp = 6.0 if calm else 0.0
		body.linear_damp = 1.5 if calm else 0.0
	if before.length() > BREAK_SPEED and (before - now).length() > BREAK_SPEED and now.length() < before.length() * 0.6 and _is_masonry(body):
		_hit.append(body)


func forget(body: Variant) -> void:
	_speed.erase(body)


func break_hit() -> void:
	var done := 0
	for body in _hit:
		if done >= SPLITS_PER_STEP:
			break
		if is_instance_valid(body) and split(body, -1, 0.0, _speed.get(body, Vector3.ZERO)):
			done += 1
	_hit.clear()


static func _is_masonry(body: Node) -> bool:
	var look: DebrisLook = body.get_meta(&"rubble_look", null)
	return look != null and look.kind in [DebrisLook.Kind.LUMP, DebrisLook.Kind.BRICK]


static func _extent(boxes: Array) -> AABB:
	var out := AABB()
	for k in boxes.size():
		var part: AABB = (boxes[k][0] as Transform3D) * AABB(-(boxes[k][1] as Vector3) * 0.5, boxes[k][1])
		out = part if k == 0 else out.merge(part)
	return out


## Si queda en puente entre apoyos lejanos o con una punta en el aire de más, se quiebra ahí. Devuelve si se quebró.
func sag(space: PhysicsDirectSpaceState3D, body: RigidBody3D) -> bool:
	var look: DebrisLook = body.get_meta(&"rubble_look", null)
	var boxes: Array = body.get_meta(&"rubble_boxes", [])
	if look == null or boxes.is_empty() or not look.kind in [DebrisLook.Kind.LUMP, DebrisLook.Kind.BRICK, DebrisLook.Kind.WOOD]:
		return false
	var extent := _extent(boxes)
	var axis := extent.size.max_axis_index()
	var limit: Vector2 = SPAN[look.kind == DebrisLook.Kind.WOOD]
	var thin := extent.size[extent.size.min_axis_index()]
	# Parada o gruesa, no trabaja a flexión.
	if extent.size[axis] < limit.y + 0.4 or thin > THICK or absf(body.global_basis[axis].normalized().y) > 0.75:
		return false
	var inverse := body.global_transform.affine_inverse()
	var spots: Array[float] = []
	for point in contacts(space, body):
		spots.append(clampf((inverse * point)[axis], extent.position[axis], extent.end[axis]))
	spots.append_array(_held_spots(space, body, extent, axis))
	if spots.is_empty():
		return false
	spots.sort()
	var cut := NAN
	if spots[0] - extent.position[axis] > limit.y:
		cut = spots[0]
	elif extent.end[axis] - spots[-1] > limit.y:
		cut = spots[-1]
	else:
		for k in spots.size() - 1:
			if spots[k + 1] - spots[k] > limit.x:
				cut = (spots[k] + spots[k + 1]) * 0.5
	if is_nan(cut):
		return false
	return split(body, axis, clampf(cut, extent.position[axis] + extent.size[axis] * 0.25, extent.end[axis] - extent.size[axis] * 0.25), Vector3.ZERO)


## Tramos del eje `axis` de `body` con algo fijo justo debajo. Plano contra el suelo, el motor solo da contactos en las esquinas.
func _held_spots(space: PhysicsDirectSpaceState3D, body: RigidBody3D, extent: AABB, axis: int) -> Array[float]:
	var flat := extent.size.min_axis_index()
	var side := 3 - axis - flat
	var tall := absf(body.global_basis[flat].normalized().y)
	var reach := extent.size[flat] * 0.5 / maxf(tall, 0.3) + SPOT_GAP
	var steps := ceili(extent.size[axis] / SPOT_STEP)
	var found: Array[float] = []
	for k in steps + 1:
		for across: float in [-0.35, 0.0, 0.35]:
			var local := extent.get_center()
			local[axis] = extent.position[axis] + extent.size[axis] * clampf(float(k) / steps, 0.02, 0.98)
			local[side] += extent.size[side] * across
			var at := body.global_transform * local
			var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * reach, StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER, [body.get_rid()])
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and not hit["collider"] is RigidBody3D:
				found.append(local[axis])
				break
	return found


## Parte `body` en dos por su eje más largo (o por `axis`, en `at`); los pedazos siguen cayendo. Devuelve si se partió.
func split(body: RigidBody3D, axis: int, at: float, velocity: Vector3) -> bool:
	var boxes: Array = body.get_meta(&"rubble_boxes", [])
	var splits: int = body.get_meta(&"splits", 0)
	if boxes.is_empty() or splits >= MAX_SPLITS or StructureService._is_tree_piece(body) or service.active_debris() + 2 > StructureService.MAX_ACTIVE_DEBRIS:
		return false
	var extent := _extent(boxes)
	if axis < 0:
		axis = extent.size.max_axis_index()
		at = extent.position[axis] + extent.size[axis] * randf_range(0.36, 0.64)
	if extent.size[axis] < MIN_SPLIT:
		return false
	var halves: Array[Array] = [[], []]
	for entry: Array in boxes:
		var frame: Transform3D = entry[0]
		var size: Vector3 = entry[1]
		if not frame.basis.is_equal_approx(Basis.IDENTITY):
			halves[0 if frame.origin[axis] < at else 1].append(entry)
			continue
		var low := frame.origin[axis] - size[axis] * 0.5
		var high := low + size[axis]
		for side in 2:
			var from := low if side == 0 else maxf(low, at)
			var to := minf(high, at) if side == 0 else high
			if to - from < 0.04:
				continue
			var part := size
			part[axis] = to - from
			var origin := frame.origin
			origin[axis] = (from + to) * 0.5
			halves[side].append([Transform3D(Basis.IDENTITY, origin), part])
	if halves[0].is_empty() or halves[1].is_empty():
		return false
	var look: DebrisLook = body.get_meta(&"rubble_look")
	var color: Color = body.get_meta(&"rubble_color", look.color)
	# Uno que todavía espera entrar al mundo solo tiene su transformación propia.
	var place := body.global_transform if body.is_inside_tree() else body.transform
	var out := place.basis[axis].normalized()
	for side in 2:
		_spawn(place, halves[side], look, color, body, velocity * 0.4 + out * (0.4 if side == 1 else -0.4), extent, splits + 1)
	var crack := extent.get_center()
	crack[axis] = at
	for k in 6:
		var offset := extent.size * Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))
		offset[axis] = 0.0
		service.fragments.spawn(place * (crack + offset), Vector3(randf_range(-1.2, 1.2), randf_range(0.3, 1.8), randf_range(-1.2, 1.2)),
			randf_range(0.05, 0.13), look.core, look.fragment())
	if look.kind != DebrisLook.Kind.WOOD:
		service.dust_at(place * crack, look.core, 5)
	service._drop_body(body)
	split_count += 1
	return true


func _spawn(place: Transform3D, boxes: Array, look: DebrisLook, color: Color, whole: RigidBody3D, velocity: Vector3, extent: AABB, splits: int) -> void:
	var span := _extent(boxes)
	var center := span.get_center()
	var body := RigidBody3D.new()
	body.name = "Debris"
	var moved: Array = []
	var share := 0.0
	for entry: Array in boxes:
		var frame: Transform3D = entry[0]
		frame.origin -= center
		moved.append([frame, entry[1]])
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = entry[1]
		shape.shape = box
		shape.transform = frame
		body.add_child(shape)
	share = span.get_volume() / maxf(extent.get_volume(), 0.0001)
	body.mass = clampf(whole.mass * share, 5.0, StructureService.MAX_BODY_MASS)
	var big := span.size[span.size.max_axis_index()] > 1.0 and not whole.has_meta(&"rubble_small")
	body.collision_layer = StructureService.WORLD_LAYER if big else StructureService.DEBRIS_LAYER
	body.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER
	if whole.has_meta(&"rubble_small"):
		body.set_meta(&"rubble_small", true)
	body.set_meta(&"splits", splits)
	body.set_meta(&"wakes", whole.get_meta(&"wakes", Vector2i.ZERO))
	body.add_child(look.drawing(moved))
	service._add_debris(body, place * Transform3D(Basis.IDENTITY, center), moved, color, true, look)
	body.linear_velocity = velocity
	body.angular_velocity = whole.angular_velocity * 0.5 + Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5), randf_range(-1.0, 1.0))


# --- Peso sobre la casa ----------------------------------------------------------------------

## El escombro `rubble` se posó: su peso va a la pieza de la casa que tiene debajo.
func load_house(space: PhysicsDirectSpaceState3D, rubble: StaticBody3D) -> void:
	var mass := float(rubble.get_meta(&"rubble_mass", 0.0))
	if mass < MIN_LOAD:
		return
	var bounds: AABB = rubble.get_meta(&"rubble_aabb")
	for structure in service.structures:
		if not is_instance_valid(structure) or not structure.graph.strict_support:
			continue
		var local: AABB = structure.global_transform.affine_inverse() * bounds
		if not service._bounds(structure).intersects(local):
			continue
		var graph := structure.graph
		var foot := AABB(local.position - Vector3(0.0, 0.12, 0.0), Vector3(local.size.x, 0.2, local.size.z))
		var best := -1
		var most := 0.02
		for i in graph.element_count():
			if graph.alive[i] == 0 or not LIVE_LOAD.has(graph.kinds[i]):
				continue
			var shared := graph.world_box(i).intersection(foot)
			if shared.size.x * shared.size.z > most and shared.size.y > 0.0:
				most = shared.size.x * shared.size.z
				best = i
		if best >= 0:
			var before := graph._extra_load(best)
			graph.add_load(best, mass)
			rubble.set_meta(&"load", [structure, best, mass])
			# Dentro de lo que el piso aguanta de más, no hay nada que recalcular.
			if graph._extra_load(best) > before + MIN_LOAD or before == 0.0 and graph._extra_load(best) > 0.0:
				service.mark_dirty(structure)
			return


func unload(rubble: Node) -> void:
	if not rubble.has_meta(&"load"):
		return
	var entry: Array = rubble.get_meta(&"load")
	rubble.remove_meta(&"load")
	if is_instance_valid(entry[0]):
		(entry[0] as DestructibleStructure).graph.add_load(entry[1], -float(entry[2]))


# --- Otra explosión --------------------------------------------------------------------------

## Una explosión levanta los escombros posados cerca y parte los de más cerca.
func blast(point: Vector3, charge_kg: float) -> void:
	var reach := BLAST_REACH * pow(charge_kg, 1.0 / 3.0)
	if reach < 0.3 or service.debris_root == null or not service.debris_root.is_inside_tree():
		return
	var near: Array = []
	for rubble in service._rubble:
		if not is_instance_valid(rubble) or StructureService._is_tree_piece(rubble):
			continue
		var bounds: AABB = rubble.get_meta(&"rubble_aabb", AABB(rubble.global_position, Vector3.ZERO))
		var gap := point.clamp(bounds.position, bounds.end).distance_to(point)
		if gap < reach:
			near.append([gap, rubble, bounds])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var space := service.debris_root.get_world_3d().direct_space_state
	var done := 0
	for entry: Array in near:
		if done >= MAX_BLASTED:
			break
		var rubble: StaticBody3D = entry[1]
		var center := (entry[2] as AABB).get_center()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.25, center, StructureService.WORLD_LAYER, [rubble.get_rid()]))
		if not hit.is_empty() and not service.is_loose(hit["collider"]):
			continue
		var body := service._revive(rubble)
		if body == null:
			continue
		done += 1
		var strength := 1.0 - float(entry[0]) / reach
		var velocity := ((center - point).normalized() + Vector3.UP * 0.7).normalized() * BLAST_SPEED * strength * minf(1.0, 200.0 / body.mass)
		body.linear_velocity = velocity
		body.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-1, 1), randf_range(-2, 2)) * strength
		if float(entry[0]) < reach * BLAST_SPLIT and _is_masonry(body):
			body.set_meta(&"splits", mini(int(body.get_meta(&"splits", 0)), MAX_SPLITS - 1))
			split(body, -1, 0.0, velocity * 2.5)

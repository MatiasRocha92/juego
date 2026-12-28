class_name FloatProbe
extends RefCounted

## JUG-310: qué quedó flotando en un edificio roto, medido con la física (no con las cuentas del servicio): cascotes,
## escombros quietos y pedazos de pared o techo sin nada debajo.

const GAP: float = 0.3
## Lo más que puede sobresalir una pared sin nada debajo (m).
const OVERHANG: float = 0.8
const ARCH: float = 1.2
## Lo más gruesa que es la tierra sobre el techo del cuello (m).
const EARTH_COVER: float = 1.0
const MASK: int = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER


## {"fragments", "rubble", "walls", "roofs", "earth"}: lo que flota, como textos «qué (x, y, z)» en el marco de `structure`.
static func floating(service: StructureService, structure: DestructibleStructure, reach: float = 6.0) -> Dictionary:
	var out := {"fragments": [], "rubble": [], "walls": [], "roofs": [], "earth": []}
	var space := structure.get_world_3d().direct_space_state
	var to_local := structure.global_transform.affine_inverse()
	var field := service.fragments
	for k in field.fragment_count():
		var at := field.position_of(k)
		var local := to_local * at
		if field._moving[k] == 1 or Vector2(local.x, local.z).length() > reach:
			continue
		var half := field._scale[k].y * 0.5
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.03, at + Vector3.DOWN * (GAP + half), MASK)
		query.hit_from_inside = true
		if not space.intersect_ray(query).is_empty():
			continue
		# Un poco hundido en una malla de tierra no flota (por debajo, la malla no para el rayo).
		var over := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.35, at, MASK))
		if over.is_empty() or (over["normal"] as Vector3).y < 0.3:
			var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.03, at + Vector3.DOWN * 5.0, MASK))
			out["fragments"].append("(%.1f, %.1f, %.1f) sobre %s a %.2f" % [local.x, local.y, local.z,
				below["collider"].name if not below.is_empty() else "nada", at.y - (below["position"] as Vector3).y if not below.is_empty() else 0.0])
	for rubble in service._rubble:
		if not is_instance_valid(rubble):
			continue
		var local := to_local * rubble.global_position
		if Vector2(local.x, local.z).length() <= reach and not _rests(space, rubble):
			var bounds := StructureService._body_bounds(rubble)
			var from := bounds.get_center()
			var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, MASK, [rubble.get_rid()]))
			out["rubble"].append("(%.1f, %.1f, %.1f) de %.2v a %.2f de %s" % [local.x, local.y, local.z, bounds.size,
				bounds.position.y - (below["position"] as Vector3).y if not below.is_empty() else INF, below["collider"].name if not below.is_empty() else "nada"])
	if structure.vault != null:
		out["earth"] = _loose_earth(space, structure)
	var graph := structure.graph
	for i in graph.element_count():
		if graph.alive[i] == 0 or structure.bodies[i] == null or graph.shielded.has(i):
			continue
		var kind := graph.kinds[i]
		if kind == StructureGraph.Kind.SLAB or kind == StructureGraph.Kind.LINTEL:
			continue
		for group in _groups(graph, i):
			if (_hanging(space, structure, i, group) > OVERHANG) if kind == StructureGraph.Kind.WALL else not _group_rests(space, structure, i, group):
				var middle := Vector3.ZERO
				for c: int in group:
					middle += graph.frames[i] * graph.cell_box(i, c).get_center()
				middle /= group.size()
				out["roofs" if kind == StructureGraph.Kind.ROOF else "walls"].append("%s×%d (%.1f, %.1f, %.1f)" % [graph.names[i], group.size(), middle.x, middle.y, middle.z])
	return out


## Puntos de la tierra del cuello sin techo ni pared debajo.
static func _loose_earth(space: PhysicsDirectSpaceState3D, structure: DestructibleStructure) -> Array:
	var earth := structure.vault.earth
	var spec := earth.spec
	var found := []
	if earth.neck_body == null:
		return found
	var x := spec.neck.position.x + 0.3
	while x < spec.neck.end.x - 0.25:
		var z := spec.neck.position.y
		while z < spec.end_z:
			var ray := PhysicsRayQueryParameters3D.create(structure.to_global(Vector3(x, 9.0, z)), structure.to_global(Vector3(x, 0.5, z)), MASK)
			while true:
				var hit := space.intersect_ray(ray)
				if hit.is_empty() or hit["collider"] == earth.neck_body:
					if not hit.is_empty():
						var at: Vector3 = hit["position"]
						var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.DOWN * 0.01, at + Vector3.DOWN * EARTH_COVER, MASK, [earth.neck_body.get_rid()]))
						if below.is_empty():
							found.append("(%.1f, %.1f, %.1f)" % [x, structure.to_local(at).y, z])
					break
				ray.exclude = ray.exclude + [hit["rid"]]
			z += 0.2
		x += 0.2
	return found


static func total(found: Dictionary) -> int:
	var sum := 0
	for key: String in found:
		sum += (found[key] as Array).size()
	return sum


## Metros seguidos de la pared, a lo largo, sin nada firme bajo su celda más baja.
static func _hanging(space: PhysicsDirectSpaceState3D, structure: DestructibleStructure, i: int, group: PackedInt32Array) -> float:
	var graph := structure.graph
	var nu := graph.cell_nu[i]
	var lowest := {}
	for c in group:
		var column := c % nu
		lowest[column] = mini(int(lowest.get(column, c)), c)
	var step := graph.boxes[i].size[graph.cell_u[i]] / nu
	var run := 0.0
	var worst := 0.0
	# Entre dos apoyos el muro hace arco: cuenta lo que pasa de ARCH.
	var held := false
	for column in nu:
		if lowest.has(column) and not _group_rests(space, structure, i, PackedInt32Array([lowest[column]])):
			run += step
			continue
		if run > 0.0:
			worst = maxf(worst, run - ARCH if held and lowest.has(column) else run)
		run = 0.0
		held = lowest.has(column)
	worst = maxf(worst, run)
	return worst


static func _rests(space: PhysicsDirectSpaceState3D, body: CollisionObject3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = MASK
	query.exclude = [body.get_rid()]
	for child in body.get_children():
		var shape := child as CollisionShape3D
		if shape == null or shape.shape == null:
			continue
		query.shape = shape.shape
		query.transform = shape.global_transform.translated(Vector3.DOWN * 0.1)
		if not space.intersect_shape(query, 1).is_empty():
			return true
	# El terreno de altura no siempre da contacto con cajas apoyadas justo encima.
	var bounds := StructureService._body_bounds(body)
	for at: Vector2 in [Vector2(0.5, 0.5), Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9)]:
		var from := bounds.position + Vector3(bounds.size.x * at.x, minf(bounds.size.y * 0.5, 0.4), bounds.size.z * at.y)
		var ray := PhysicsRayQueryParameters3D.create(from, Vector3(from.x, bounds.position.y - 0.12, from.z), MASK, [body.get_rid()])
		if not space.intersect_ray(ray).is_empty():
			return true
	return false


## Trozos unidos de las celdas en pie del elemento `i`.
static func _groups(graph: StructureGraph, i: int) -> Array[PackedInt32Array]:
	var nu := graph.cell_nu[i]
	var nv := graph.cell_nv[i]
	var seen := {}
	var result: Array[PackedInt32Array] = []
	for c in nu * nv:
		if seen.has(c) or not graph.cell_alive(i, c):
			continue
		var members := PackedInt32Array()
		var stack: Array[int] = [c]
		seen[c] = true
		while not stack.is_empty():
			var at: int = stack.pop_back()
			members.append(at)
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var u := at % nu + d.x
				var v := at / nu + d.y
				if u >= 0 and v >= 0 and u < nu and v < nv and not seen.has(v * nu + u) and graph.cell_alive(i, v * nu + u):
					seen[v * nu + u] = true
					stack.append(v * nu + u)
		result.append(members)
	return result


## Si alguna celda del trozo tiene algo firme debajo, que no sea su propia pieza ni un trozo de techo.
static func _group_rests(space: PhysicsDirectSpaceState3D, structure: DestructibleStructure, i: int, group: PackedInt32Array) -> bool:
	var graph := structure.graph
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	query.shape = box
	query.collision_mask = MASK
	query.exclude = [structure.bodies[i].get_rid()]
	for c in group:
		var cell := graph.cell_box(i, c)
		box.size = cell.size * 0.9
		query.transform = structure.global_transform * graph.frames[i] * Transform3D(Basis.IDENTITY, cell.get_center())
		query.transform.origin += Vector3.DOWN * 0.14
		for hit in space.intersect_shape(query, 8):
			var other := hit["collider"] as Node
			if other is RigidBody3D:
				continue
			var element := int(other.get_meta(&"structure_element", -1))
			if element >= 0 and graph.kinds[element] == StructureGraph.Kind.ROOF and other.get_parent() == structure and graph.kinds[i] != StructureGraph.Kind.ROOF:
				continue
			# Otro paño a la misma altura no lo sostiene: solo lo que llega más abajo que su base.
			if element >= 0 and other.get_parent() == structure and graph.world_box(element).position.y > graph.world_box(i).position.y - 0.05 and graph.kinds[i] == StructureGraph.Kind.WALL:
				continue
			return true
	return false

class_name GhostProbe
extends RefCounted

## JUG-312: colisiones invisibles: superficies físicas donde algo se puede apoyar y no se dibuja nada. Baja rayos en una rejilla y
## compara cada superficie con las mallas visibles. Los escombros no cuentan (se dibujan desde sus mismas cajas).

const SEEN_LAYER: int = 1 << 19
const MASK: int = 1 | StructureService.SMALL_RUBBLE_LAYER
const STEP: float = 0.12
const NEAR: float = 0.12
const BURIED: float = 0.8


## Metros cuadrados invisibles de cada cuerpo dentro de `area` (mundo, x/z), entre `top` y `bottom`: {nombre: [m², ejemplo]}.
static func find(root: Node3D, service: StructureService, area: Rect2, top: float, bottom: float, cutouts: Array[Dictionary] = []) -> Dictionary:
	var seen := StaticBody3D.new()
	seen.collision_layer = SEEN_LAYER
	seen.collision_mask = 0
	var faces := PackedVector3Array()
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not node.is_visible_in_tree() or node.mesh == null or node.visibility_range_begin > 0.0:
			continue
		# El terreno se dibuja con huecos que hace el sombreador: su malla los tapa.
		if str(node.get_path()).contains("Terrain") or node.mesh.get_faces().size() > 60000:
			continue
		var box: AABB = node.global_transform * node.get_aabb()
		if not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).intersects(area):
			continue
		var transform := node.global_transform
		for point in node.mesh.get_faces():
			faces.append(transform * point)
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(faces)
	shape.shape = concave
	seen.add_child(shape)
	root.add_child(seen)
	await root.get_tree().physics_frame
	await root.get_tree().physics_frame
	var space := root.get_world_3d().direct_space_state
	var rubble := {}
	for body in service._rubble:
		if is_instance_valid(body):
			rubble[body] = true
	var out := {}
	var x := area.position.x
	while x < area.end.x:
		var z := area.position.y
		while z < area.end.y:
			var y := top
			for guard in 24:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, bottom, z), MASK)
				var hit := space.intersect_ray(ray)
				if hit.is_empty():
					break
				var at: Vector3 = hit["position"]
				y = at.y - 0.02
				if (hit["normal"] as Vector3).y < 0.35 or rubble.has(hit["collider"]) or hit["collider"] is RigidBody3D or str((hit["collider"] as Node).name) == "Terrain" or hit["collider"] is CharacterBody3D:
					continue
				var look := PhysicsRayQueryParameters3D.create(at + Vector3.UP * NEAR, at + Vector3.DOWN * NEAR, SEEN_LAYER)
				look.hit_back_faces = true
				# Fuera de las plantas recortadas, los parches son terreno que se dibuja.
				var patch := str((hit["collider"] as Node).name) == "CutoutPatches" and not MapTerrain.in_cutout(cutouts, at)
				# Lo enterrado bajo algo que se ve no sostiene nada.
				var up := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.02, at + Vector3.UP * BURIED, SEEN_LAYER)
				up.hit_back_faces = true
				if not patch and space.intersect_ray(look).is_empty() and space.intersect_ray(up).is_empty():
					var name := str((hit["collider"] as Node).name)
					if not out.has(name):
						out[name] = [0.0, []]
					out[name][0] += STEP * STEP
					if (out[name][1] as Array).size() < 4 or randf() < 0.02:
						(out[name][1] as Array).append(at.snapped(Vector3.ONE * 0.01))
						if (out[name][1] as Array).size() > 6:
							(out[name][1] as Array).pop_front()
			z += STEP
		x += STEP
	seen.queue_free()
	return out

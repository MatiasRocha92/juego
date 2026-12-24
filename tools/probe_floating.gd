extends SceneTree

## JUG-110: busca escombros y cascotes que quedan en el aire tras un bombardeo del laboratorio de
## destrucción. Para cada cascote posado y cada escombro estático mira qué tiene debajo (rayos y la
## caja del escombro algo bajada) y lo clasifica: terreno, pieza de la casa, escombro, cuerpo de la casa,
## otro; y si eso que lo sostiene se ve (tiene malla visible) o es «invisible».
## Uso: Godot --headless --path . --script res://tools/probe_floating.gd -- [disparos] [semilla]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shots := int(args[0]) if args.size() > 0 else 20
	seed(int(args[1]) if args.size() > 1 else 7)
	MapLab.pending_map = MapLab.destruction_lab_map()
	MapLab.pending_structures = MapLab.destruction_lab_houses()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	var service := lab.structures
	var targets: Array[Vector3] = []
	for structure in service.structures:
		var box := AABB()
		for i in structure.graph.element_count():
			box = structure.graph.world_box(i) if i == 0 else box.merge(structure.graph.world_box(i))
		targets.append(structure.global_transform * box.get_center())
	var kinds: Array[ExplosiveDefinition] = [ARTILLERY, MORTAR_82, MORTAR_120]
	for shot in shots:
		var target := targets[randi() % targets.size()] + Vector3(randf_range(-4, 4), randf_range(-2, 3), randf_range(-4, 4))
		lab.explosions.detonate(kinds[shot % kinds.size()], target)
		for f in 30:
			await physics_frame
	for f in 1800:
		await physics_frame
		if service.is_settled():
			break
	for f in 60:
		await physics_frame
	_report(lab)
	quit()


func _report(lab: MapLab) -> void:
	var service := lab.structures
	var space := lab.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1 | 32
	var counts: Dictionary = {}
	var examples: Dictionary = {}
	var field := service.fragments
	for k in field.fragment_count():
		if field._moving[k] == 1:
			continue
		var point := field.position_of(k)
		var half := field._scale[k].y * 0.5
		query.from = point + Vector3.UP * 0.02
		query.to = point - Vector3.UP * (half + 0.25)
		var hit := space.intersect_ray(query)
		var ground: float = field.ground_height.call(point)
		var label := ""
		if hit.is_empty():
			label = "suelo" if point.y - half - ground < 0.1 else "NADA debajo (%.2f m sobre el suelo)" % snappedf(point.y - half - ground, 0.5)
			if not label.begins_with("suelo"):
				# Qué hay cerca (todas las capas): para saber dónde se posó.
				var near := PhysicsShapeQueryParameters3D.new()
				var sphere := SphereShape3D.new()
				sphere.radius = 0.4
				near.shape = sphere
				near.collide_with_areas = true
				near.transform = Transform3D(Basis.IDENTITY, point)
				var around: Array[String] = []
				for result in space.intersect_shape(near, 8):
					var n := result["collider"] as Node
					around.append("%s capa %d" % [n.get_path(), (n as CollisionObject3D).collision_layer if n is CollisionObject3D else -1])
				print("[FLOAT] cascote en el aire en %s (tamaño %s, %d rebotes): cerca %s" % [point, field._scale[k], field._bounces[k], around])
		else:
			label = _classify(hit["collider"] as Node, service)
		_count(counts, examples, "cascote sobre " + label, point)
	for rubble in service._rubble:
		if not is_instance_valid(rubble):
			continue
		var params := PhysicsShapeQueryParameters3D.new()
		params.collision_mask = 1 | 32
		params.exclude = [rubble.get_rid()]
		var supported := ""
		for child in rubble.get_children():
			var shape := child as CollisionShape3D
			if shape == null:
				continue
			params.shape = shape.shape
			params.transform = shape.global_transform.translated(Vector3.DOWN * 0.06)
			for result in space.intersect_shape(params, 4):
				var label := _classify(result["collider"] as Node, service)
				if supported.is_empty() or label.begins_with("terreno"):
					supported = label
		var ground: float = field.ground_height.call(rubble.global_position)
		if supported.is_empty():
			# JUG-113: lo que está a ras del terreno está en el suelo (la consulta a veces no toca el terreno).
			var bottom: float = (rubble.get_meta(&"rubble_aabb", AABB(rubble.global_position, Vector3.ZERO)) as AABB).position.y
			supported = "suelo" if bottom - ground < 0.15 else "NADA (%.1f m sobre el suelo)" % (rubble.global_position.y - ground)
		_count(counts, examples, "escombro sobre " + supported, rubble.global_position)
	var keys := counts.keys()
	keys.sort()
	for key in keys:
		print("[FLOAT] %s: %d (p. ej. %s)" % [key, counts[key], examples[key]])
	print("[FLOAT] escombros %d · cascotes %d · rígidos %d" % [service.rubble_count(), field.fragment_count(), service.active_debris()])


func _count(counts: Dictionary, examples: Dictionary, key: String, point: Vector3) -> void:
	counts[key] = int(counts.get(key, 0)) + 1
	if not examples.has(key):
		examples[key] = str(point.snappedf(0.01))


func _classify(node: Node, service: StructureService) -> String:
	if node == null:
		return "nulo"
	if node is StaticBody3D and node.has_meta(&"rubble_boxes"):
		var indices: PackedInt32Array = node.get_meta(&"rubble_boxes")
		var id := int(node.get_meta(&"rubble_id"))
		var visible := false
		for k in indices:
			visible = visible or service.rubble_field._owner[k] == id
		return "escombro" + ("" if visible else " INVISIBLE")
	var name := str(node.name)
	if node.has_meta(&"structure_element"):
		return "pieza del grafo" + ("" if _has_visible_mesh(node) else " INVISIBLE")
	if node is RigidBody3D:
		return "cuerpo rígido"
	if name.begins_with("Rubble"):
		return "escombro con malla" + ("" if _has_visible_mesh(node) else " INVISIBLE")
	if node.get_parent() != null and (name.contains("Terrain") or name.contains("Ground") or node is StaticBody3D and (node as StaticBody3D).get_child_count() > 0 and (node.get_child(0) as CollisionShape3D) != null and (node.get_child(0) as CollisionShape3D).shape is HeightMapShape3D):
		return "terreno"
	return "%s (%s)%s" % [name, node.get_class(), "" if _has_visible_mesh(node) else " INVISIBLE"]


func _has_visible_mesh(node: Node) -> bool:
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).visible and (child as MeshInstance3D).mesh != null:
			return true
	return false

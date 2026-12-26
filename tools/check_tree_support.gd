extends SceneTree

## JUG-278: después de muchas explosiones entre árboles, cuenta lo que quedó en el aire. Sin ventana.
##   Godot --headless --fixed-fps 60 --path . --script res://tools/check_tree_support.gd -- [semilla]
## - «sin madre»: huesos a la vista de un árbol cuyo hueso madre ya no está.
## - «en el aire»: piezas quietas que no llegan al suelo ni tocan, 15 cm más abajo, otra pieza o un tocón.
## - «paradas»: troncos quietos casi verticales.

func _init() -> void:
	_run()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	seed(int(args[0]) if args.size() > 0 else 1)
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world, func(_p: Vector3) -> float: return 0.0)
	var breaker := TreeBreaker.new()
	world.add_child(breaker)
	breaker.setup(service, null)
	breaker._rng.seed = int(args[0]) if args.size() > 0 else 1
	var map := MapData.create(128, "apoyo")
	var kinds := ["tree", "tree_broad", "tree_pine_tall", "tree_pine", "tree_pine_young"]
	var bodies: Array[StaticBody3D] = []
	for x in 5:
		for z in 5:
			var at := Vector3(x * 5.0 - 10.0, 0, z * 5.0 - 10.0) + Vector3(randf(), 0, randf()) * 1.5
			bodies.append(MapObjectBuilder.add(world, map, map.add_object(kinds[(x + z * 2) % 5], at, 0.0), true) as StaticBody3D)
	await physics_frame
	for shot in 5:
		var point := Vector3(randf_range(-10, 10), 0.3, randf_range(-10, 10))
		for body in bodies:
			if is_instance_valid(body) and body.global_position.distance_to(point) < 30.0:
				breaker.blast(body, point, 6.6)
		for i in 240:
			await physics_frame
	for i in 1500:
		await physics_frame
		if service.is_settled() and i > 200:
			break
	var orphans := 0
	for body in bodies:
		var tree := TreeBreaker.tree_of(body) if is_instance_valid(body) else null
		if tree == null:
			continue
		var bones := TreeSkeleton.of(tree.mesh)
		for bone in range(1, bones.size()):
			if not TreeSkeleton.is_hidden(TreeModels.hidden(tree), bone) and TreeSkeleton.is_hidden(TreeModels.hidden(tree), bones.parent[bone]):
				orphans += 1
	var pieces := world.find_children("Branch", "MeshInstance3D", true, false).filter(func(p: Node) -> bool: return p.get_parent() is PhysicsBody3D)
	var lows: Array = []
	var floating := 0
	var upright := 0
	for piece: MeshInstance3D in pieces:
		var bones := TreeSkeleton.of(piece.mesh)
		var low := INF
		var first := -1
		for bone in bones.size():
			if not TreeSkeleton.is_hidden(TreeModels.hidden(piece), bone):
				first = bone if first < 0 else first
				low = minf(low, minf((piece.global_transform * bones.from[bone]).y, (piece.global_transform * bones.to[bone]).y))
		if low > 0.3 and not _held(piece.get_parent()):
			floating += 1
			lows.append("%.1f" % low)
		if first >= 0 and bones.is_trunk(first) and absf((piece.global_basis * (bones.to[first] - bones.from[first])).normalized().y) > 0.8:
			upright += 1
			var thick := bones.radius[first] * piece.global_basis.get_scale().x
			print("[PARADA] hueso %d radio %.2f largo %.1f bajo %.2f padre %s caja vertical %s" % [first, thick, bones.length(first), low, piece.get_parent().get_class(), StructureService._is_upright(piece.get_parent())])
	var hanging := world.find_children("Branch", "MeshInstance3D", true, false).size() - pieces.size()
	print("[TRONCOS] soltadas de un tronco %d, pulverizadas %d" % [service.unhooked, service.pulverized])
	print("[APOYO] piezas %d, asentado %s, sin madre %d, colgando %d, en el aire %d %s, paradas %d" % [pieces.size(), service.is_settled(), orphans, hanging, floating, lows, upright])
	quit()


func _held(body: CollisionObject3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER
	query.exclude = [body.get_rid()]
	for child in body.get_children():
		if child is CollisionShape3D:
			query.shape = (child as CollisionShape3D).shape
			query.transform = (child as CollisionShape3D).global_transform.translated(Vector3.DOWN * 0.15)
			for hit in body.get_world_3d().direct_space_state.intersect_shape(query, 16):
				if not (hit["collider"] as Node).has_meta(StructureService.STANDING_TREE):
					return true
	return false

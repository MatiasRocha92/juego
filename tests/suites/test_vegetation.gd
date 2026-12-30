extends TestSuite

## JUG-275 (D537): modelos de árboles y pasto.
## - VG-01: cada árbol del catálogo tiene modelo liviano y queda del alto de su definición, apoyado; el tronco sigue
##   parando balas y paso (la copa no).
## - VG-02: el pasto usa la mata nueva, también a los costados de los caminos.

## JUG-276 (D538):
## - VG-03: la onda llega a los materiales, envejece y se apaga sola.
## - VG-04: un árbol al lado pierde hojas (más el más cercano), uno lejano no; las hojas salen de a poco y bajan al suelo.
## - VG-12: una granada tumba el pasto y arranca algunas hojas, pero no dobla el árbol ni parte ramas gruesas.
## - VG-13 (JUG-285, D547): césped corto donde el suelo es pasto.
## - VG-05: lo que perdió cada árbol se guarda y se recupera.

## JUG-277 (D539):
## - VG-06: varios árboles distintos por clase, cada uno con su esqueleto coherente; el mismo id da siempre el mismo árbol.
## - VG-07: de lejos caen ramas chicas; al lado se parte el tronco, queda el tocón y su colisión baja.
## - VG-08: lo caído es escombro físico con su dibujo; no falta ni sobra ningún hueso.
## - VG-10 (JUG-278, D540): nada queda en el aire: ninguna rama sin su madre aunque se llegue al límite de piezas, lo caído no se
##   apoya en la caja de un árbol entero, y sin suelo el árbol baja o cae.
## - VG-11 (JUG-279, D541): un tronco que cae contra otro entero choca con él (sin esa colisión, de control, lo atraviesa) y
##   termina en el suelo.
## - VG-09: árbol quebrado y ramas caídas se guardan y se recuperan.

const MAX_TRIANGLES: int = 40000


func suite_name() -> String:
	return "Vegetación: modelos de árboles y pasto (JUG-275 a JUG-277)"


func run() -> void:
	await tree.process_frame
	var map := MapData.create(64, "prueba_vegetacion")
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var count := 0
	for id in MapObjectCatalog.ids():
		var definition := MapObjectCatalog.get_definition(id)
		if definition.kind != "tree":
			continue
		count += 1
		check(TreeModels.has_model(id), "VG-01: %s tiene modelo" % id)
		if not TreeModels.has_model(id):
			continue
		var body := MapObjectBuilder.add(holder, map, map.add_object(id, Vector3(count * 8 - 25, 0, 0), 30.0), true) as StaticBody3D
		var model := body.get_node("Tree") as MeshInstance3D
		var box := model.transform * model.get_aabb()
		check(absf(box.end.y - definition.size.y) < definition.size.y * 0.25 and box.position.y > -0.8 and box.position.y < 0.2,
			"VG-01: %s mide lo que dice y está apoyado (%.1f de %.1f m, base %.2f)" % [id, box.end.y, definition.size.y, box.position.y])
		var mesh := model.mesh as ArrayMesh
		var triangles := 0
		for s in mesh.get_surface_count():
			triangles += mesh.surface_get_array_index_len(s) / 3
		check(triangles > 500 and triangles < MAX_TRIANGLES, "VG-01: %s es liviano (%d triángulos)" % [id, triangles])
		var shape := (body.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
		check(shape.size.x == definition.size.x and shape.size.y < definition.size.y, "VG-01: %s solo choca el tronco" % id)
	check(count == 5, "VG-01: cinco árboles en el catálogo (%d)" % count)
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(200)
	var grass := MapGrass.new()
	holder.add_child(grass)
	grass.build(map)
	var node := grass.get_child(0) as MultiMeshInstance3D
	check(grass.clump_count() > 1000 and node.multimesh.mesh == MapGrass.CLUMP, "VG-02: el pasto usa la mata nueva (%d matas)" % grass.clump_count())
	var material := node.material_override as ShaderMaterial
	check(MapGrass.CLUMP.surface_get_array_index_len(0) / 3 > 200, "VG-02: son briznas de geometría (%d triángulos por mata)" % (MapGrass.CLUMP.surface_get_array_index_len(0) / 3))
	_test_blast(holder, map, material)
	await _test_lawn(holder)
	_test_variants()
	await _test_breaking(holder, map)
	await _test_support(map)
	await _test_trunk_hit(map)
	holder.queue_free()


## Césped corto: solo sobre suelo de pasto, nunca en el camino ni en un recorte, y se rehace si cambia el suelo.
func _test_lawn(holder: Node3D) -> void:
	var map := MapData.create(64, "prueba_cesped")
	var lawn := map.ground_layer_index("grass_ground")
	var mud := map.ground_layer_index("brown_mud")
	for iz in map.side():
		for ix in map.side():
			if map.vertex_position(ix, iz).x > 10.0:
				map.set_ground_word(map.index_of(ix, iz), MapData.FULL_WEIGHT << (8 * mud))
	var road := MapData.Road.new()
	road.road_id = "camino"
	road.width = 5.0
	road.points = PackedVector2Array([Vector2(-30, -10), Vector2(30, -10)])
	map.roads.append(road)
	var grass := MapGrass.new()
	grass.lawn_enabled = true
	grass.cutouts = [{"center": Vector2(-10, 10), "half": Vector2(3, 2), "yaw": 0.0}] as Array[Dictionary]
	var camera := Camera3D.new()
	holder.add_child(camera)
	camera.position = Vector3(0, 12, 0)
	camera.make_current()
	holder.add_child(grass)
	grass.build(map)
	var points := await _grown(grass)
	var wrong := 0
	for p in points:
		if p.x > 11.0 or absf(p.z + 10.0) < 2.5 + road.shoulder or (absf(p.x + 10.0) < 3.0 and absf(p.z - 10.0) < 2.0):
			wrong += 1
	check(lawn == 0 and points.size() > 5000 and wrong == 0 and grass.clump_count() == 0,
		"VG-13: el suelo de pasto lleva césped corto (%d matas), sin tapar camino, recorte ni barro (%d mal puestas)" % [points.size(), wrong])
	for iz in map.side():
		for ix in map.side():
			map.set_ground_word(map.index_of(ix, iz), MapData.FULL_WEIGHT << (8 * mud))
	grass.refresh_lawn(Rect2i(0, 0, map.side(), map.side()))
	points = await _grown(grass)
	check(points.is_empty(), "VG-13: al pintar barro encima, el césped se va (%d matas)" % points.size())
	grass.queue_free()
	camera.queue_free()


func _grown(grass: MapGrass) -> PackedVector3Array:
	var limit := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < limit:
		await tree.process_frame
		if grass._lawn.size() == 4 and grass._lawn_jobs.is_empty() and grass._lawn_dirty.is_empty():
			break
	return grass.lawn_positions()


func _test_blast(holder: Node3D, map: MapData, grass: ShaderMaterial) -> void:
	var trees: Array[MeshInstance3D] = []
	for x: float in [-24.0, -12.0, 28.0]:
		var body := MapObjectBuilder.add(holder, map, map.add_object("tree", Vector3(x, 0, 20), 0.0), true)
		trees.append(body.get_node("Tree") as MeshInstance3D)
	var leaves := LeafFall.new()
	leaves.ground = func(_point: Vector3) -> float: return 0.0
	holder.add_child(leaves)
	var blast := VegetationBlast.new()
	blast.leaves = leaves
	blast.materials = func() -> Array[ShaderMaterial]: return [grass, trees[0].mesh.surface_get_material(1) as ShaderMaterial]
	holder.add_child(blast)
	blast.set_process(false)
	blast.add_blast(Vector3(-28, 0, 20), 6.6)
	for material: ShaderMaterial in blast.materials.call():
		var sent: PackedVector4Array = material.get_shader_parameter("blasts")
		check(material.get_shader_parameter("blast_count") == 1 and is_equal_approx(sent[0].x, -28.0) and sent[0].w > 10.0,
			"VG-03: la onda llega al pasto y a las copas (alcance %.1f m)" % sent[0].w)
	var loss := trees.map(VegetationBlast.loss_of)
	check(loss[0] > 0.3 and loss[0] > loss[1] and loss[1] > 0.0 and loss[2] == 0.0,
		"VG-04: pierde más hojas el más cercano y ninguna el lejano (%.2f, %.2f, %.2f)" % loss)
	var waiting := blast.pending()
	blast._process(0.1)
	check(waiting > 400 and leaves.dropped == VegetationBlast.LEAVES_PER_FRAME and blast.pending() == waiting - leaves.dropped,
		"VG-04: las hojas se sueltan de a poco (%d de %d)" % [leaves.dropped, waiting])
	for speed: float in [-6.0, 0.0, 12.0]:
		var seconds := LeafFall.fall_seconds(6.0, speed)
		check(absf(6.0 + LeafFall.rise_at(seconds, speed)) < 0.02 and seconds > 1.0 and seconds < 12.0,
			"VG-04: a %.0f m/s llega justo al suelo en %.1f s" % [speed, seconds])
	check(leaves.visible, "VG-04: se ven")
	var saved := blast.capture()
	var ids := trees.map(func(one: MeshInstance3D) -> String: return str(one.get_meta(&"item_id")))
	check(saved.has(ids[0]) and saved.has(ids[1]) and not saved.has(ids[2]), "VG-05: se guardan los dos árboles dañados")
	blast.restore({})
	check(VegetationBlast.loss_of(trees[0]) == 0.0, "VG-05: al borrar el campo vuelven enteros")
	blast.restore(saved)
	check(absf(VegetationBlast.loss_of(trees[0]) - float(loss[0])) < 0.01, "VG-05: se recupera lo que había perdido")
	for i in 60:
		blast._process(0.1)
	# VG-12: M67 (0,18 kg) a 2 m del tronco, contra un 155.
	blast.restore({})
	var foot := trees[0].global_position
	blast.add_blast(foot + Vector3(2.0, 0.2, 0.0), 0.18)
	var sent_trees: PackedVector4Array = grass.get_shader_parameter("blast_trees")
	var sent_grass: PackedVector4Array = grass.get_shader_parameter("blasts")
	var few := blast.pending()
	check(sent_trees[0].y == 0.0 and sent_trees[0].w > 0.0 and sent_grass[0].w > 3.0, "VG-12: la granada no dobla el árbol; sacude hojas y tumba el pasto (%.1f m)" % sent_grass[0].w)
	check(few > 5 and few < 70 and VegetationBlast.loss_of(trees[0]) < 0.04, "VG-12: arranca algunas hojas (%d; copa %.3f más rala)" % [few, VegetationBlast.loss_of(trees[0])])
	check(VegetationBlast.tree_power(10.8) == 1.0 and VegetationBlast.tree_power(0.4) < 0.1 and VegetationBlast.tree_power(2.2) > 0.6, "VG-12: un 155 lo dobla del todo, un mortero de 82 casi nada")
	check(TreeBreaker.breaking_radius(0.18, 1.0) < 0.025 and TreeBreaker.breaking_radius(10.8, 1.0) > 0.5, "VG-12: a 1 m la granada solo parte ramitas")
	for i in 60:
		blast._process(0.1)
	check(blast.blasts.is_empty() and blast.tree_blasts.is_empty() and grass.get_shader_parameter("blast_count") == 0 and blast.pending() == 0, "VG-03: la onda se apaga sola")


func _test_variants() -> void:
	for id: String in TreeModels.MODELS:
		var sizes := {}
		var good := true
		for n in TreeModels.variants(id):
			var mesh := TreeModels.mesh_of(id, n)
			var bones := TreeSkeleton.of(mesh)
			sizes[mesh.surface_get_array_len(0)] = true
			good = good and bones.size() > 20 and bones.size() <= TreeSkeleton.BITS * 4 and bones.parent[0] == -1 and bones.is_trunk(0)
			for bone in range(1, bones.size()):
				# Cada hueso nace de otro anterior, pegado a él.
				var mother := bones.parent[bone]
				if mother < 0 or mother >= bone:
					good = false
					continue
				var gap := Geometry3D.get_closest_point_to_segment(bones.from[bone], bones.from[mother], bones.to[mother]).distance_to(bones.from[bone])
				good = good and gap < 0.6 and bones.length(bone) > 0.05
		check(sizes.size() == TreeModels.variants(id) and good, "VG-06: %s tiene %d árboles distintos con su esqueleto" % [id, sizes.size()])
	var a := TreeModels.instance("tree", 8.0, "obj_7")
	var b := TreeModels.instance("tree", 8.0, "obj_7")
	var looks := {}
	for i in 20:
		var one := TreeModels.instance("tree", 8.0, "obj_%d" % i)
		looks[str(one.get_meta(TreeModels.TONE))] = true
		one.free()
	check(a.mesh == b.mesh and a.scale == b.scale and str(a.get_meta(TreeModels.TONE)) == str(b.get_meta(TreeModels.TONE)) and looks.size() == 20,
		"VG-06: el mismo id da el mismo árbol y cada id su verde")
	a.free()
	b.free()


func _test_breaking(holder: Node3D, map: MapData) -> void:
	check(TreeBreaker.breaking_radius(6.6, 2.0) > 0.25 and TreeBreaker.breaking_radius(6.6, 12.0) < 0.06 and TreeBreaker.breaking_radius(0.18, 6.0) < 0.01,
		"VG-07: un 155 parte un tronco al lado, ramas a 12 m, y una granada a 6 m nada")
	var world := Node3D.new()
	tree.root.add_child(world)
	world.position = Vector3(0, 0, 500)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(120, 1, 120)
	floor_shape.shape = floor_box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world, func(_point: Vector3) -> float: return 0.0)
	var breaker := TreeBreaker.new()
	world.add_child(breaker)
	breaker.setup(service, null)
	var bodies: Array[StaticBody3D] = []
	for x: float in [-20.0, 20.0]:
		bodies.append(MapObjectBuilder.add(world, map, map.add_object("tree", Vector3(x, 0, 0), 0.0), true) as StaticBody3D)
	await tree.physics_frame
	var near := TreeBreaker.tree_of(bodies[0])
	var far := TreeBreaker.tree_of(bodies[1])
	var base := bodies[0].global_position
	var fell := breaker.blast(bodies[0], base + Vector3(1.4, 0.3, 0), 6.6)
	breaker.blast(bodies[1], bodies[1].global_position + Vector3(9, 0.3, 0), 6.6)
	var top := ((bodies[0].get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size.y
	check(fell and top < 2.5 and not TreeSkeleton.is_hidden(TreeModels.hidden(near), 0), "VG-07: el de al lado se parte y queda un tocón de %.1f m" % top)
	var far_top := ((bodies[1].get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size.y
	check(far_top > 2.8 and breaker.broken_branches > 0 and TreeModels.hidden(far) != Vector4i.ZERO, "VG-07: al de 9 m le caen ramas pero el tronco sigue en pie (%.1f m; ramas de los dos: %d)" % [far_top, breaker.broken_branches])
	for frame in 700:
		await tree.physics_frame
		if frame > 60 and service.is_settled():
			break
	var shown := {}
	var repeated := 0
	var pieces: Array[MeshInstance3D] = []
	for node in world.find_children("Branch", "MeshInstance3D", true, false):
		pieces.append(node as MeshInstance3D)
	var bones := TreeSkeleton.of(near.mesh)
	for mesh: MeshInstance3D in pieces + ([near] as Array[MeshInstance3D]):
		if mesh != near and (mesh.global_position.distance_to(base) > 30.0 or TreeSkeleton.of(mesh.mesh) != bones):
			continue
		if mesh != near and far.is_ancestor_of(mesh):
			continue
		for bone in bones.size():
			if not TreeSkeleton.is_hidden(TreeModels.hidden(mesh), bone):
				repeated += 1 if shown.has(bone) else 0
				shown[bone] = true
	check(service.is_settled() and service.rubble_count() >= 2 and pieces.size() >= service.rubble_count(),
		"VG-08: lo caído queda quieto como escombro con su dibujo (%d)" % service.rubble_count())
	check(breaker.destroyed_bones > 0 and shown.size() < bones.size() and shown.size() + breaker.destroyed_bones >= bones.size() and (repeated == 0 or near.mesh == far.mesh),
		"VG-08 y JUG-332: están todos los huesos, sin repetir, menos los que deshizo la explosión (%d de %d; deshechos en los dos árboles: %d)" % [shown.size(), bones.size(), breaker.destroyed_bones])
	var bare := pieces.filter(func(piece: MeshInstance3D) -> bool: return TreeModels.is_stripped(piece)).size()
	check(bare == pieces.size() and not TreeModels.is_stripped(near), "JUG-331: lo caído queda en tronco y ramas (%d de %d) y el tocón no cambia" % [bare, pieces.size()])
	var saved: Dictionary = JSON.parse_string(JSON.stringify(breaker.capture()))
	var field: Dictionary = JSON.parse_string(JSON.stringify(service.capture_field()))
	var id := str(near.get_meta(&"item_id"))
	var mask := TreeModels.hidden(near)
	TreeModels.set_hidden(near, Vector4i.ZERO)
	breaker.restore(saved)
	check(saved.has(id) and TreeModels.hidden(near) == mask, "VG-09: el árbol vuelve quebrado")
	var again := Node3D.new()
	tree.root.add_child(again)
	var other := StructureService.new()
	again.add_child(other)
	other.setup(null, again, func(_point: Vector3) -> float: return 0.0)
	other.restore_field(field)
	var back := again.find_children("Branch", "MeshInstance3D", true, false)
	check(other.rubble_count() == service.rubble_count() and back.size() == other.rubble_count(), "VG-09: vuelven las ramas caídas (%d)" % back.size())
	again.queue_free()
	world.queue_free()
	await tree.physics_frame


func _test_support(map: MapData) -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	world.position = Vector3(300, 0, 500)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(80, 1, 80)
	floor_shape.shape = floor_box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	var service := StructureService.new()
	world.add_child(service)
	var sunk := {"lost": 0.0}
	service.setup(null, world, func(point: Vector3) -> float: return -float(sunk["lost"]) if point.x > 320.0 else 0.0)
	var breaker := TreeBreaker.new()
	world.add_child(breaker)
	breaker.setup(service, null)
	var bodies: Array[StaticBody3D] = []
	for i in 9:
		bodies.append(MapObjectBuilder.add(world, map, map.add_object("tree_broad" if i % 2 == 0 else "tree", Vector3((i % 3) * 4.0 - 4.0, 0, (i / 3) * 4.0 - 4.0), 0.0), true) as StaticBody3D)
	var edge := MapObjectBuilder.add(world, map, map.add_object("tree", Vector3(30, 0, 0), 0.0), true) as StaticBody3D
	await tree.physics_frame
	for body in bodies:
		breaker.blast(body, world.position + Vector3(1.5, 0.3, 1.5), 6.6)
	var orphans := 0
	for body in bodies:
		var model := TreeBreaker.tree_of(body)
		var bones := TreeSkeleton.of(model.mesh)
		var mask := TreeModels.hidden(model)
		for bone in range(1, bones.size()):
			orphans += 1 if TreeSkeleton.is_hidden(mask, bones.parent[bone]) and not TreeSkeleton.is_hidden(mask, bone) else 0
	check(breaker.broken_branches >= 15 and orphans == 0, "VG-10: ninguna rama queda sin su madre (%d ramas y %d troncos)" % [breaker.broken_branches, breaker.broken_trunks])
	for frame in 1400:
		await tree.physics_frame
		if frame > 60 and service.is_settled():
			break
	var high := 0
	var pieces := 0
	for body in world.get_children():
		if body is StaticBody3D and body.has_meta(&"rubble_aabb"):
			pieces += 1
			high += 1 if (body.get_meta(&"rubble_aabb") as AABB).position.y > 1.2 else 0
	check(service.is_settled() and pieces > 10 and high == 0, "VG-10: todo lo caído llega abajo (%d piezas, %d en alto)" % [pieces, high])
	sunk["lost"] = 0.4
	breaker.check_ground(AABB(edge.global_position - Vector3.ONE * 5.0, Vector3.ONE * 10.0))
	check(absf(edge.global_position.y + 0.4) < 0.01, "VG-10: con el suelo 40 cm más abajo, el árbol baja")
	sunk["lost"] = 2.0
	breaker.check_ground(AABB(edge.global_position - Vector3.ONE * 5.0, Vector3.ONE * 10.0))
	check(not is_instance_valid(edge) or edge.is_queued_for_deletion(), "VG-10: con un pozo debajo, cae entero")
	world.queue_free()
	await tree.physics_frame


func _test_trunk_hit(map: MapData) -> void:
	var solid := await _fell_against(map, true)
	var control := await _fell_against(map, false)
	check(float(control["deep"]) > 0.3, "VG-11: de control, sin el tronco verdadero lo atraviesa (%.2f m adentro)" % control["deep"])
	check(float(solid["deep"]) < 0.12, "VG-11: con él, choca (%.2f m adentro)" % solid["deep"])
	check(solid["settled"] and float(solid["low"]) < 0.3, "VG-11: y termina en el suelo (soltado: %d)" % solid["unhooked"])


## Voltea un pino contra un árbol grande a 3 m. {"deep": lo más que se metió un tronco en el otro, "low", "settled", "unhooked"}.
func _fell_against(map: MapData, solid: bool) -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	world.position = Vector3(-300, 0, 500)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(80, 1, 80)
	floor_shape.shape = floor_box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world, func(_point: Vector3) -> float: return 0.0)
	var breaker := TreeBreaker.new()
	world.add_child(breaker)
	breaker.setup(service, null)
	var pine := MapObjectBuilder.add(world, map, map.add_object("tree_pine_tall", Vector3.ZERO, 0.0), true) as StaticBody3D
	var big := MapObjectBuilder.add(world, map, map.add_object("tree_broad", Vector3(3, 0, 0), 0.0), true) as StaticBody3D
	await tree.physics_frame
	breaker.cut(pine, PackedInt32Array([1]), pine.global_position + Vector3(-1.5, 0.3, 0), 6.6)
	var model := TreeBreaker.tree_of(big)
	var bones := TreeSkeleton.of(model.mesh)
	var deep := 0.0
	var low := INF
	for frame in 1500:
		await tree.physics_frame
		for piece in service.falling_debris():
			if not solid:
				piece.collision_mask &= ~StructureService.TREE_TRUNK_LAYER
			low = StructureService._body_bounds(piece).position.y
			for child in piece.get_children():
				if not child is CollisionShape3D or ((child as CollisionShape3D).shape as BoxShape3D).size.x < 0.15:
					continue
				var part := child as CollisionShape3D
				var size := (part.shape as BoxShape3D).size
				var half := part.global_basis.y * size.y * 0.5
				for bone in bones.size():
					if bones.is_trunk(bone):
						var pair := Geometry3D.get_closest_points_between_segments(part.global_position - half, part.global_position + half,
							model.global_transform * bones.from[bone], model.global_transform * bones.to[bone])
						deep = maxf(deep, (size.x + (bones.radius[bone] + bones.tip_radius[bone]) * model.scale.x * 0.9) * 0.5 - pair[0].distance_to(pair[1]))
		if frame > 60 and service.is_settled():
			break
	var out := {"deep": deep, "low": low, "settled": service.is_settled(), "unhooked": service.unhooked}
	world.queue_free()
	await tree.physics_frame
	return out

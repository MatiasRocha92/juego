extends TestSuite

## JUG-279 (D541): cráteres de verdad al pie de árboles, en la partida (MapLab con sus conexiones).
## - TC-01: tras varios 155 al pie, ningún árbol ni tocón queda sobre el vacío.
## - TC-02: todo lo caído (y el escombro que ya estaba ahí) termina apoyado en el terreno nuevo o en otra cosa.
## - TC-04 (JUG-284): las hojas caen adentro de la trinchera, y las que ya estaban bajan si se cava o se abre un cráter debajo.
## - TC-03: guardar y volver a abrir el campo deja lo mismo, también apoyado.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const KINDS: Array[String] = ["tree", "tree_broad", "tree_pine_tall", "tree_pine", "tree_pine_young"]
const SAVE_PATH: String = "user://prueba_arboles_crateres.json"
## Lo que puede faltar bajo la base sin que se vea (raíces enterradas) (m).
const ALLOWED: float = 0.15


func run() -> void:
	var map := MapLab.explosion_lab_map()
	var feet: Array[Vector3] = []
	for i in KINDS.size():
		feet.append(Vector3(4.0 + i * 11.0, 0, 6))
		map.add_object(KINDS[i], feet[i], 40.0 * i)
		# Un vecino a unos metros, para que también le llegue el borde del cráter.
		map.add_object(KINDS[(i + 2) % KINDS.size()], feet[i] + Vector3(3.0, 0, 2.5), 15.0 * i)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var craters_before: int = lab.craters.crater_count
	# Dos tandas: al pie, y de nuevo en el mismo lugar (sobre tocones y ramas ya caídas).
	for turn in 2:
		for i in feet.size():
			lab.explosions.detonate(ARTILLERY_155, lab.map.on_ground(feet[i] + Vector3([0.5, 1.0, 1.6, 2.2, 0.0][i], 0, 0.4 * turn)))
			await h.wait_physics(20)
		await _settle(lab)
	check(lab.craters.crater_count - craters_before == 10, "TC-01: hubo 10 cráteres reales (%d)" % (lab.craters.crater_count - craters_before))
	var state := _hanging_trees(lab)
	check(state[1] == 0, "TC-01: ningún árbol ni tocón sobre el vacío (quedan %d en pie, peor hueco %.2f m)" % [state[0], state[2]])
	var rubble := _hanging_rubble(lab)
	check(lab.structures.is_settled() and rubble[0] > 10 and rubble[1] == 0, "TC-02: lo caído está apoyado (%d piezas de árbol, %d en el aire)" % [rubble[0], rubble[1]])
	# Se guarda en un archivo de la prueba y se vuelve a abrir.
	MapLab.map_path = SAVE_PATH
	lab.save_field_to_map()
	MapLab.map_path = ""
	var pieces: int = rubble[0]
	await h.close_lab()
	MapLab.pending_map = MapData.load_file(SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	lab = await h.open() as MapLab
	await h.wait_physics(10)
	await _settle(lab)
	var again := _hanging_trees(lab)
	var back := _hanging_rubble(lab)
	check(again[0] == state[0] and again[1] == 0, "TC-03: al reabrir están los mismos %d en pie, sin huecos (peor %.2f m)" % [again[0], again[2]])
	check(back[0] == pieces and back[1] == 0, "TC-03: y las piezas caídas, apoyadas (%d de %d, %d en el aire)" % [back[0], pieces, back[1]])
	await _check_leaves(lab)
	await h.close_lab()
	h.dispose()


func _check_leaves(lab: MapLab) -> void:
	var leaves := lab.leaf_fall
	var line := PackedVector3Array([lab.map.on_ground(Vector3(-40, 0, -30)), lab.map.on_ground(Vector3(-28, 0, -30))])
	# Hojas en el suelo, sobre donde se va a cavar.
	var first := leaves._next
	for i in 60:
		leaves.drop(lab.map.on_ground(Vector3(-39.0 + i * 0.17, 0, -30.0 + (i % 13) * 0.25 - 1.5)) + Vector3.UP * 0.5, Vector3.ZERO, 0.0, 0.15, 0, Color.GREEN, 0.5)
	for i in 90:
		await tree.process_frame
	var flat := _leaf_gap(lab, first, 60)
	var trench := lab.trenches.add_trench(line)
	trench.dig_all()
	lab.trenches.mark_dirty(trench)
	for i in 60:
		await tree.physics_frame
	var after := _leaf_gap(lab, first, 60)
	check(flat[0] < 0.1 and after[0] < 0.1 and after[1] > 0.8, "TC-04: al cavar debajo, las hojas del suelo bajan (hueco %.2f m, bajan hasta %.2f m)" % after)
	# Hojas que caen de un árbol sobre la trinchera ya cavada, algunas con la onda.
	first = leaves._next
	for i in 60:
		leaves.drop(lab.map.on_ground(Vector3(-39.0 + i * 0.17, 0, -30)) + Vector3.UP * 5.0, Vector3(0, 1, (i % 13 - 6) * 0.6), 0.0, 0.15, 0, Color.GREEN, 0.5)
	var falling := _leaf_gap(lab, first, 60)
	check(falling[0] < 0.1 and falling[1] > 0.8, "TC-04: las que caen entran en la trinchera (hueco %.2f m, hasta %.2f m bajo el terreno)" % falling)
	lab.explosions.detonate(ARTILLERY_155, lab.map.on_ground(Vector3(-34, 0, -27)))
	for i in 60:
		await tree.physics_frame
	var blasted := _leaf_gap(lab, first, 60)
	check(blasted[0] < 0.1, "TC-04: tras un 155 al lado siguen apoyadas (hueco %.2f m)" % blasted[0])


## [peor hueco (m) entre una hoja y la geometría de colisión de abajo, lo más hondo bajo el terreno]
func _leaf_gap(lab: MapLab, first: int, count: int) -> Array:
	var out := [0.0, 0.0]
	for k in count:
		var at := lab.leaf_fall.rest_point((first + k) % LeafFall.MAX_LEAVES)
		var top := Vector3(at.x, lab.map.height_at(at) + 0.7, at.z)
		var hit := lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 5.0, 1))
		out[0] = maxf(out[0], absf(at.y - hit["position"].y) if not hit.is_empty() else 9.0)
		out[1] = maxf(out[1], lab.map.height_at(at) - at.y)
	return out


func _settle(lab: MapLab) -> void:
	for i in 1500:
		await tree.physics_frame
		if i > 30 and lab.structures.is_settled():
			return


## [árboles y tocones en pie, cuántos sobre el vacío, peor hueco (m)]
func _hanging_trees(lab: MapLab) -> Array:
	var out := [0, 0, 0.0]
	for node in lab.get_tree().get_nodes_in_group(VegetationBlast.GROUP):
		var body := node.get_parent() as StaticBody3D
		if body == null or not lab.is_ancestor_of(body):
			continue
		var gap := body.global_position.y - lab.trenches.ground_height(lab.map, body.global_position)
		out[0] += 1
		out[1] += 1 if gap > ALLOWED else 0
		out[2] = maxf(out[2], gap)
	return out


## [piezas de árbol quietas, cuántas sin nada debajo]: ni el terreno bajo alguna de sus esquinas ni otro cuerpo 15 cm más abajo.
func _hanging_rubble(lab: MapLab) -> Array:
	var out := [0, 0]
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER
	for branch in lab.find_children("Branch", "MeshInstance3D", true, false):
		var body := branch.get_parent() as StaticBody3D
		if body == null:
			continue
		out[0] += 1
		var held := false
		query.exclude = [body.get_rid()]
		for child in body.get_children():
			if held or not child is CollisionShape3D:
				continue
			var part := child as CollisionShape3D
			var half := (part.shape as BoxShape3D).size * 0.5
			for k in 8:
				var corner := part.global_transform * Vector3(half.x * (1 if k & 1 else -1), half.y * (1 if k & 2 else -1), half.z * (1 if k & 4 else -1))
				held = held or corner.y - lab.trenches.ground_height(lab.map, corner) < 0.15
			query.shape = part.shape
			# De a poco: una rama fina bajada 15 cm de una vez pasa de largo a otra igual de fina.
			for drop: float in [0.03, 0.06, 0.09, 0.12, 0.15]:
				query.transform = part.global_transform.translated(Vector3.DOWN * drop)
				for hit in body.get_world_3d().direct_space_state.intersect_shape(query, 16):
					var other := hit["collider"] as Node3D
					if not other.has_meta(StructureService.STANDING_TREE):
						if not held and drop < 0.1 and OS.get_cmdline_user_args().has("detalle"):
							print("    [SOSTIENE] %s <- %s a %.2f m más abajo" % [body.global_position, "otra pieza" if other.has_meta(&"rubble_aabb") else other.name, drop])
						held = true
		if not held:
			out[1] += 1
			_describe(lab, body)
	return out


func _describe(lab: MapLab, body: StaticBody3D) -> void:
	var lowest := INF
	var middle := INF
	for child in body.get_children():
		if child is CollisionShape3D:
			var part := child as CollisionShape3D
			var half := (part.shape as BoxShape3D).size * 0.5
			for i in 21:
				var at := part.global_transform * Vector3(0, half.y * (i / 10.0 - 1.0), 0)
				middle = minf(middle, at.y - half.x - lab.trenches.ground_height(lab.map, at))
			for k in 8:
				var corner := part.global_transform * Vector3(half.x * (1 if k & 1 else -1), half.y * (1 if k & 2 else -1), half.z * (1 if k & 4 else -1))
				lowest = minf(lowest, corner.y - lab.trenches.ground_height(lab.map, corner))
	var space := body.get_world_3d().direct_space_state
	print("    [SIN APOYO] en %s, capa %d, formas %d, esquina a %.2f m del suelo, eje a %.2f m; el juego dice apoyada: %s" % [body.global_position, body.collision_layer,
		body.find_children("*", "CollisionShape3D", false, false).size(), lowest, middle, lab.structures._is_supported(space, body, body.get_meta(&"rubble_aabb"))])

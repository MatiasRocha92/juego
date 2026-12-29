extends TestSuite

## JUG-175 (C-12, D383–D386): trincheras, pozos de tirador y posiciones preparadas del creador de mapas.
## - EW-01: rampas por punta (un pozo tiene la punta recta del todo honda) y se guardan; los tramos que se
##   tocan por la punta se unen en una trinchera quebrada; una punta que cae en otra trinchera pierde su rampa
##   y se mete en ella.
## - EW-02: en el creador, la herramienta de caminos con el tipo «Trinchera» traza una trinchera (banda, sin
##   carpeta ni uniones con los caminos); otra se pega a su nodo y el asfalto no; se deshace; una posición
##   preparada pone sus piezas y se
##   deshace de una vez; el parapeto de sacos bajo trae en la partida su caja de obstáculos con enlaces de paso.
## - EW-04 (JUG-176): cavadas a pala: la angosta y poco honda tiene su ancho y su hondura; en todo lo
##   recortado del terreno hay tierra debajo (curvas, codos, T y pozos sin agujeros); el parapeto cambia de
##   alto a lo largo (tierra removida) sin pasar de su tope; hay enlaces para trepar y el soldado sale
##   trepando de la trinchera hacia atrás, lejos de las rampas.
## - EW-03: en la partida, las trincheras y pozos del creador ya están cavados (las dos trazadas que se tocan
##   forman una sola; la T pierde su rampa); un soldado baja al pozo de la ametralladora; desde ahí, de pie, ve por encima de los sacos y,
##   agachado, queda tapado; las paredes del pozo son cobertura; llega por el fondo al codo del zigzag; el
##   campo guardado las conserva.

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const TEST_ID: String = "prueba_trincheras"
const ZIGZAG_A: Array[Vector2] = [Vector2(-13.5, -23.5), Vector2(-4.5, -26.5), Vector2(4.5, -23.5)]
const ZIGZAG_B: Array[Vector2] = [Vector2(4.5, -23.5), Vector2(13.5, -26.5)]
const TEE_LINE: Array[Vector2] = [Vector2(-4.5, -16.0), Vector2(-4.5, -25.5)]
## JUG-176: angosta y poco honda (fondo de 1,2 m, 0,8 m de hondo).
const SHALLOW_LINE: Array[Vector2] = [Vector2(20, -5), Vector2(32, -5)]
const SHALLOW_WIDTH: float = 1.2
const SHALLOW_DEPTH: float = 0.8
const MG_AT: Vector3 = Vector3(-30, 0, 20)
const RIFLE_AT: Vector3 = Vector3(30, 0, 20)
const NAV_TIMEOUT_FRAMES: int = 6000


func run() -> void:
	_check_logic()
	await _check_editor()
	await _check_editor_incremental()
	await _check_play()
	DirAccess.remove_absolute(MapData.path_for(TEST_ID))


## JUG-188 (D423): en el creador, colocar un objeto lejos de las trincheras no las rearma (antes se rearmaban todas en
## cada edición: 25 s de congelamiento con trincheras largas); uno encima de una trinchera la corta y rearma solo esa,
## igual que si se rearmara todo de cero.
func _check_editor_incremental() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(128, TEST_ID + "_inc")
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.set_road_kind(MapData.Road.KIND_TRENCH)
	for line: Array in [[Vector3(-50, 0, -20), Vector3(50, 0, -20)], [Vector3(-50, 0, 20), Vector3(50, 0, 20)]]:
		for point: Vector3 in line:
			editor.add_road_point(point)
		editor.finish_road()
	editor.roads.rebuild_trenches()
	var before := {}
	for view in editor.roads.trench_views():
		before[view.name] = view.get_instance_id()
	editor.place_object(Vector3(0, 0, 45), "tree", 0.0)
	for frame in 4:
		await tree.process_frame
	editor.roads.finish_trench_builds()
	var kept := 0
	for view in editor.roads.trench_views():
		if before.get(view.name, -1) == view.get_instance_id():
			kept += 1
	# Un árbol sobre la segunda trinchera: se corta y se rearma solo esa.
	editor.place_object(Vector3(0, 0, 20), "tree", 0.0)
	for frame in 4:
		await tree.process_frame
	editor.roads.finish_trench_builds()
	for frame in 2:
		await tree.process_frame
	var kept_near := 0
	for view in editor.roads.trench_views():
		if before.get(view.name, -1) == view.get_instance_id():
			kept_near += 1
	var cut := 0
	for trench in editor.roads.editor_trenches:
		for k in trench.section_count():
			cut += 1 if trench.gone[k] != 0 else 0
	# Rearmar todo de cero da las mismas tiras cortadas.
	var fresh := RoadNetwork.new()
	var same_cut := -1
	editor.add_child(fresh)
	fresh.map = editor.map
	fresh.rebuild_trenches()
	same_cut = 0
	for trench in fresh.editor_trenches:
		for k in trench.section_count():
			same_cut += 1 if trench.gone[k] != 0 else 0
	fresh.queue_free()
	editor.queue_free()
	await tree.process_frame
	DirAccess.remove_absolute(MapData.path_for(TEST_ID + "_inc"))
	check(before.size() == 2 and kept == 2 and kept_near == 1 and cut > 0 and cut == same_cut,
		"EW-05: árbol lejos: %d de %d trincheras sin rearmar; árbol encima de una: %d sin rearmar, %d tiras cortadas (de cero: %d)"
			% [kept, before.size(), kept_near, cut, same_cut])


func _check_logic() -> void:
	var pit := Trench.create("pit", PackedVector3Array([Vector3(0, 0, 0), Vector3(4.4, 0, 0)]))
	pit.ramp_start = 0.0
	pit.ramp_end = 2.0
	var front := pit.max_depth(0)
	var back := pit.max_depth(pit.section_count() - 1)
	var copy := Trench.from_dict(pit.to_dict())
	pit.author = true
	var authored := Trench.from_dict(pit.to_dict())
	check(is_equal_approx(front, Trench.DEPTH) and back < 0.4 and copy.ramp_start == 0.0 and is_equal_approx(copy.ramp_end, 2.0)
			and not copy.author and authored.author,
		"EW-01: pozo con la punta recta honda %.2f m y la de la rampa %.2f m; las rampas y el autor se guardan %s" % [
			front, back, copy.ramp_start == 0.0 and authored.author])
	# Zigzag de tres tramos (uno al revés) y una T.
	var pieces: Array[Dictionary] = [
		{"line": PackedVector3Array([Vector3(0, 0, 0), Vector3(9, 0, 3)]), "ramp_start": Trench.RAMP, "ramp_end": Trench.RAMP, "join": true},
		{"line": PackedVector3Array([Vector3(18, 0, 0), Vector3(9.3, 0, 3.2)]), "ramp_start": Trench.RAMP, "ramp_end": Trench.RAMP, "join": true},
		{"line": PackedVector3Array([Vector3(18.2, 0, 0.1), Vector3(27, 0, 3)]), "ramp_start": Trench.RAMP, "ramp_end": Trench.RAMP, "join": true},
		{"line": PackedVector3Array([Vector3(4.5, 0, 8), Vector3(4.5, 0, 3.2)]), "ramp_start": Trench.RAMP, "ramp_end": Trench.RAMP, "join": true},
	]
	var joined := TrenchService.join_pieces(pieces)
	var zigzag: Dictionary = {}
	var tee: Dictionary = {}
	for entry in joined:
		if (entry["line"] as PackedVector3Array).size() == 4:
			zigzag = entry
		elif (entry["line"] as PackedVector3Array).size() == 2:
			tee = entry
	var tee_line: PackedVector3Array = tee.get("line", PackedVector3Array())
	# La T termina en el eje del primer tramo (z = x / 3 en x 4,5: 1,5).
	var tee_ok := not tee.is_empty() and float(tee["ramp_end"]) == 0.0 and float(tee["ramp_start"]) > 0.0 \
		and absf(tee_line[1].z - tee_line[1].x / 3.0) < 0.05
	var zig_ok := not zigzag.is_empty() and float(zigzag["ramp_start"]) > 0.0 and float(zigzag["ramp_end"]) > 0.0
	check(joined.size() == 2 and zig_ok and tee_ok,
		"EW-01: %d trincheras de 4 tramos; zigzag de 4 puntas con rampas en los extremos %s; la T (punta a 1,7 m del eje) pierde la rampa y llega al eje %s (punta en z %.2f)" % [
			joined.size(), zig_ok, tee_ok, tee_line[1].z if tee_line.size() > 1 else 99.0])


func _check_editor() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	# La trinchera se traza con la herramienta de caminos.
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.set_road_kind(MapData.Road.KIND_TRENCH)
	for point: Vector3 in [Vector3(-10, 0, 0), Vector3(0, 0, 4), Vector3(10, 0, 0)]:
		editor.add_road_point(point)
	var trench := editor.finish_road()
	var is_trench := trench != null and trench.is_trench() and not trench.graded and is_equal_approx(trench.width, 1.8)
	var holder := editor.roads.get_node_or_null(NodePath(trench.road_id)) if trench != null else null
	# JUG-176 (D390): en el creador, la trinchera como en la partida (hueco y terreno recortado), no carpeta.
	editor.roads.rebuild_trenches()
	var views := editor.roads.trench_views().size()
	var cut := editor.terrain.cutouts.size()
	var band := holder != null and holder.get_node_or_null("Segment0") == null and views == 1 and cut > 0
	var picked := editor.road_at(Vector3(0, 0, 4)) == (trench.road_id if trench != null else "-")
	check(is_trench and band and picked,
		"EW-02: «Trinchera» en Caminos traza una trinchera (tipo trinchera, sin nivelar, 1,8 m) %s; se ve cavada (%d mallas, %d recortes del terreno) y sin carpeta %s; se elige con el ratón %s" % [
			is_trench, views, cut, band, picked])
	# JUG-176 (D389): ancho del fondo y hondura de la trinchera elegida.
	editor.choose_road(trench.road_id)
	editor.set_trench_width(2.0)
	editor.set_trench_depth(0.8)
	editor.roads.rebuild_trenches()
	var built: Trench = editor.roads.editor_trenches[0] if not editor.roads.editor_trenches.is_empty() else null
	var sized := is_equal_approx(trench.trench_floor_width(), 2.0) and is_equal_approx(trench.trench_depth, 0.8) and built != null \
		and is_equal_approx(built.width, 2.0) and is_equal_approx(built.depth, 0.8)
	var copy := MapData.Road.from_dict(trench.to_dict())
	check(sized and is_equal_approx(copy.trench_depth, 0.8),
		"EW-02: ancho del fondo %.1f m y hondura %.1f m en la trinchera elegida y en la del creador %s; se guardan %s" % [
			trench.trench_floor_width(), trench.trench_depth, sized, is_equal_approx(copy.trench_depth, 0.8)])
	editor.set_trench_width(Trench.WIDTH)
	editor.set_trench_depth(Trench.DEPTH)
	# Otra trinchera empieza pegada a su nodo; un camino de asfalto no se pega a la trinchera.
	editor.add_road_point(Vector3(10.7, 0, 0.6))
	editor.add_road_point(Vector3(18, 0, -6))
	var second := editor.finish_road()
	var stuck := second != null and second.points[0].distance_to(Vector2(10, 0)) < 0.01
	editor.set_road_kind(MapData.Road.KIND_ASPHALT)
	editor.add_road_point(Vector3(-10.7, 0, 0.6))
	editor.add_road_point(Vector3(-10.7, 0, 20))
	var asphalt := editor.finish_road()
	var apart := asphalt != null and asphalt.points[0].distance_to(Vector2(-10.7, 0.6)) < 0.01
	var no_joins := true
	for join in editor.roads.joins:
		no_joins = no_joins and not join.through.is_trench() and not join.joining.is_trench()
	var count := editor.map.roads.size()
	editor.undo()
	var road_undone := editor.map.roads.size() == count - 1
	check(stuck and apart and no_joins and road_undone,
		"EW-02: la segunda trinchera se pega al nodo de la primera %s; el asfalto no se pega a la trinchera %s; sin uniones de asfalto con trincheras %s; se deshace %s" % [
			stuck, apart, no_joins, road_undone])
	var before := editor.map.objects.size()
	editor.select_object_definition("position_mg")
	var piece := editor.place_object(Vector3(-10, 0, 15), "position_mg", 0.0)
	var added := editor.map.objects.size() - before
	var kinds: Array[String] = []
	for entry in editor.map.objects:
		kinds.append(entry.definition_id)
	editor.undo()
	var undone := editor.map.objects.size() == before
	check(piece != null and added == 4 and kinds.has("foxhole_double") and kinds.has("sandbags_low") and undone,
		"EW-02: la posición de ametralladora pone %d piezas (pozo doble %s, parapeto %s); un deshacer las quita %s" % [
			added, kinds.has("foxhole_double"), kinds.has("sandbags_low"), undone])
	# Parapeto bajo: en la partida, caja de la capa de obstáculos con enlaces para pasar por encima despacio.
	var parapet := editor.map.add_object("sandbags_low", Vector3(10, 0, -15), 0.0, {})
	var play := MapObjectBuilder.add(editor, editor.map, parapet, true)
	await tree.physics_frame
	var block := play.get_node_or_null("StepBlock") as StaticBody3D
	var step := block.get_node_or_null("StepOver") as VaultVolume if block != null else null
	var step_links := step.links() if step != null else []
	var step_ok := block != null and block.collision_layer == MapObjectBuilder.OBSTACLE_LAYER and not step_links.is_empty() \
		and is_equal_approx(step_links[0].crossing_seconds, MapObjectBuilder.STEP_SECONDS)
	var editor_view := MapObjectBuilder.add(editor, editor.map, parapet, false)
	check(step_ok and editor_view.get_node_or_null("StepBlock") == null and not MapObjectBuilder.prop_model_of(play).is_empty(),
		"EW-02: parapeto bajo con modelo de grafo; en la partida, caja de obstáculos con %d enlaces de %.1f s %s; en el creador sin caja %s" % [
			step_links.size(), MapObjectBuilder.STEP_SECONDS, step_ok, editor_view.get_node_or_null("StepBlock") == null])
	editor.queue_free()
	await tree.physics_frame


func _check_shovel(lab: MapLab, zigzag: Trench, shallow: Trench, pit: Trench, soldier: Soldier) -> void:
	var space := lab.get_world_3d().direct_space_state
	# Angosta y poco honda.
	var middle := Vector3(26, 0, -5)
	var floor_depth := lab.map.height_at(middle) - _ray_y(space, middle)
	var sized := shallow != null and is_equal_approx(shallow.width, SHALLOW_WIDTH) and is_equal_approx(shallow.depth, SHALLOW_DEPTH) \
		and absf(floor_depth - SHALLOW_DEPTH) < 0.08
	check(sized, "EW-04: trinchera angosta y poco honda: fondo %.1f m, hondura %.1f m; el fondo está a %.2f m bajo el suelo" % [
		shallow.width if shallow != null else 0.0, shallow.depth if shallow != null else 0.0, floor_depth])
	# Nada de agujeros en lo recortado del terreno.
	var points := 0
	var holes := 0
	var first_hole := Vector3.INF
	for cut: Dictionary in lab.terrain.cutouts:
		var center: Vector2 = cut["center"]
		var half: Vector2 = cut["half"]
		var basis := Vector2.RIGHT.rotated(-float(cut["yaw"]))
		var across := Vector2(basis.y, -basis.x)
		var step := 0.3
		var x := -half.x
		while x <= half.x:
			var z := -half.y
			while z <= half.y:
				var p := center + basis * x + across * z
				var at := Vector3(p.x, 0, p.y)
				if not is_finite(_ray_y(space, at)):
					# JUG-319: un rayo justo por la arista entre dos mallas puede no tocar ninguna; es un hueco si también falta al lado.
					var open := false
					for r: Vector3 in [Vector3(0.004, 0, 0), Vector3(-0.004, 0, 0), Vector3(0, 0, 0.004), Vector3(0, 0, -0.004)]:
						open = open or not is_finite(_ray_y(space, at + r))
					if open:
						holes += 1
					if open and not first_hole.is_finite():
						first_hole = at
				points += 1
				z += step
			x += step
	check(points > 500 and holes == 0, "EW-04: en lo recortado del terreno, %d puntos, %d sin tierra debajo%s" % [points, holes,
		"" if holes == 0 else " (el primero en %s)" % first_hole])
	# Parapeto desparejo a lo largo del zigzag (tierra removida), sin pasar de su tope.
	var heights: Array[float] = []
	var other_cuts: Array[Dictionary] = []
	for trench in lab.author_trenches:
		if trench != zigzag:
			for rect in TrenchService.rects_of(trench):
				other_cuts.append(rect["cut"])
	if zigzag != null:
		var s := 4.0
		while s < zigzag.length - 4.0:
			var center := zigzag.point_at(s)
			var left := Vector3.UP.cross(zigzag.direction_at(s))
			for side: float in [1.0, -1.0]:
				var crest := center + left * side * (zigzag.half_top() + Trench.BERM_CREST)
				# Donde entra otra trinchera (la T) no hay parapeto.
				if not MapTerrain.in_cutout(other_cuts, crest, 0.3):
					heights.append(_ray_y(space, crest) - lab.map.height_at(crest))
			s += 1.5
	var low := INF
	var high := -INF
	for value in heights:
		low = minf(low, value)
		high = maxf(high, value)
	var cap := Trench.BERM_HEIGHT * TrenchShape.BERM_CAP + 0.02
	check(heights.size() > 20 and high - low > 0.05 and high <= cap and low >= 0.0,
		"EW-04: parapeto del zigzag de %.2f a %.2f m de alto en %d puntos (tope %.2f): desparejo %s" % [low, high, heights.size(), cap, high - low > 0.05])
	# Trepar: fuera del zigzag hacia atrás (+z), lejos de sus rampas.
	var links := lab.trenches.climb_links_of(zigzag).size() if zigzag != null else 0
	var pit_links := lab.trenches.climb_links_of(pit).size() if pit != null else 0
	var before := soldier.locomotion.wire_crossings_done
	var out := Vector3(ZIGZAG_A[2].x, 0, ZIGZAG_A[2].y + 5.0)
	out = lab.map.on_ground(out)
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, soldier.faction_id,
		[soldier.entity_id] as Array[String], out)
	var accepted := not lab.dispatcher.submit(order).accepted_actor_ids.is_empty()
	for frame in 60 * 30:
		await tree.physics_frame
		if frame > 30 and not soldier.locomotion.is_moving:
			break
	var feet := soldier.global_position
	var above := lab.map.height_at(feet) - feet.y
	var climbed := soldier.locomotion.wire_crossings_done - before
	check(links > 4 and pit_links >= 1 and accepted and GroundMath.flat_distance(feet, out) < 1.0 and above < 0.3 and climbed >= 1,
		"EW-04: %d enlaces para trepar en el zigzag y %d en el pozo; sale trepando: orden %s, a %.2f m del punto, pies a %.2f m bajo el suelo, %d trepadas" % [
			links, pit_links, accepted, GroundMath.flat_distance(feet, out), above, climbed])


## Altura de lo primero que hay bajo `point` (capa del mundo), o INF si nada.
func _ray_y(space: PhysicsDirectSpaceState3D, point: Vector3) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(point.x, 50.0, point.z), Vector3(point.x, -50.0, point.z), 1))
	return (hit["position"] as Vector3).y if not hit.is_empty() else INF


func _play_map() -> MapData:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(-30, 0, 32), 180.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	# Zigzag en dos trincheras trazadas que se tocan por la punta, y una que llega en T por detrás.
	for line: Array in [ZIGZAG_A, ZIGZAG_B, TEE_LINE]:
		var points := PackedVector2Array()
		for point: Vector2 in line:
			points.append(point)
		map.add_road(MapData.Road.KIND_TRENCH, MapEditor.ROAD_WIDTHS["trench"], points)
	var shallow := map.add_road(MapData.Road.KIND_TRENCH, SHALLOW_WIDTH + 2.0 * Trench.BATTER, PackedVector2Array(SHALLOW_LINE))
	shallow.trench_depth = SHALLOW_DEPTH
	for preset: Array in [["position_mg", MG_AT], ["position_rifle", RIFLE_AT]]:
		for entry: Dictionary in MapEditor.position_entries(preset[0]):
			var at: Vector3 = preset[1]
			map.add_object(entry["definition_id"], at + Vector3(float(entry["dx"]), 0, float(entry["dz"])), float(entry["yaw_degrees"]),
				entry["params"])
	return map


## Hasta que acaba un horneado de la navegación con las trincheras (corre en otro hilo y puede tardar varios
## segundos; el contador sube al lanzarlo, no al acabar), como en la suite de trincheras.
func _wait_navigation(lab: MapLab) -> bool:
	var baked: Array[bool] = [false]
	var on_baked := func() -> void:
		if lab.nav_rebakes > 0:
			baked[0] = true
	lab.navigation_region.bake_finished.connect(on_baked)
	for frame in NAV_TIMEOUT_FRAMES:
		await tree.physics_frame
		if baked[0]:
			break
	lab.navigation_region.bake_finished.disconnect(on_baked)
	for frame in 5:
		await tree.physics_frame
	return baked[0]


func _check_play() -> void:
	var map := _play_map()
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var baked := await _wait_navigation(lab)
	var dug := 0
	var zigzag: Trench = null
	var mg_pit: Trench = null
	var tee: Trench = null
	var shallow: Trench = null
	for trench in lab.author_trenches:
		dug += 1 if trench.is_dug() and lab.trenches.body_of(trench) != null else 0
		if trench.depth < Trench.DEPTH - 0.1:
			shallow = trench
		elif trench.length > 25.0:
			zigzag = trench
		elif GroundMath.flat_distance(trench.point_at(trench.length * 0.5), MG_AT) < 3.0:
			mg_pit = trench
		elif trench.length > 6.0:
			tee = trench
	var tee_ok := tee != null and (tee.ramp_end == 0.0 or tee.ramp_start == 0.0)
	check(baked and lab.author_trenches.size() == 5 and dug == 5 and zigzag != null and tee_ok and mg_pit != null and mg_pit.ramp_start == 0.0,
		"EW-03: navegación horneada %s; %d trincheras del creador cavadas al empezar (%d con cuerpo); las dos del zigzag en una sola de %.1f m %s; la T sin rampa en la punta %s; pozo de ametralladora con punta recta %s" % [
			baked, lab.author_trenches.size(), dug, zigzag.length if zigzag != null else 0.0, zigzag != null, tee_ok,
			mg_pit != null and mg_pit.ramp_start == 0.0])
	if mg_pit == null:
		await h.dispose()
		return
	# Al pozo: la parte honda, junto a la punta recta (x de -2,2 a 0,2 del pozo).
	var soldier := lab.player_units[0]
	var spot := MG_AT + Vector3(-1.2, 0, 0)
	spot.y = lab.map.height_at(spot) - Trench.DEPTH
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, soldier.faction_id,
		[soldier.entity_id] as Array[String], spot)
	var accepted := not lab.dispatcher.submit(order).accepted_actor_ids.is_empty()
	for frame in 60 * 25:
		await tree.physics_frame
		if frame > 30 and not soldier.locomotion.is_moving:
			break
	var feet := soldier.global_position
	var below := lab.map.height_at(feet) - feet.y
	check(accepted and GroundMath.flat_distance(feet, spot) < 1.0 and below > Trench.DEPTH - 0.25,
		"EW-03: el soldado baja al pozo: orden aceptada %s, a %.2f m del punto, pies %.2f m bajo el suelo" % [
			accepted, GroundMath.flat_distance(feet, spot), below])
	# Vista y protección hacia el frente (-z), por encima de los sacos.
	var space := lab.get_world_3d().direct_space_state
	var floor_y := lab.map.height_at(spot) - Trench.DEPTH
	var ahead := spot + Vector3(0, 0, -30)
	ahead.y = lab.map.height_at(ahead) + 1.2
	var eyes := Vector3(spot.x, floor_y + Posture.EYE_HEIGHTS[Posture.Stance.STANDING], spot.z)
	var muzzle := Vector3(spot.x, floor_y + Posture.MUZZLE_HEIGHTS[Posture.Stance.STANDING], spot.z)
	var head := Vector3(spot.x, floor_y + Posture.HEAD_HEIGHTS[Posture.Stance.CROUCHED] - 0.1, spot.z)
	var sees := space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, ahead, 1)).is_empty()
	var fires := space.intersect_ray(PhysicsRayQueryParameters3D.create(muzzle, ahead, 1)).is_empty()
	var shot := space.intersect_ray(PhysicsRayQueryParameters3D.create(ahead, head, 1))
	var covered := not shot.is_empty() and (shot["position"] as Vector3).distance_to(head) > 0.3
	var volumes := lab.trenches.cover_volumes_of(mg_pit).size()
	check(sees and fires and covered and volumes >= 2,
		"EW-03: de pie ve %s y tira %s por encima de los sacos; agachado lo tapa la tierra %s; %d coberturas en las paredes del pozo" % [
			sees, fires, covered, volumes])
	# Por dentro del zigzag: al codo del medio, por el fondo.
	if zigzag != null:
		var bend := Vector3(ZIGZAG_A[2].x, 0, ZIGZAG_A[2].y)
		bend.y = lab.map.height_at(bend) - Trench.DEPTH
		var walk := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, soldier.faction_id,
			[soldier.entity_id] as Array[String], bend)
		var walk_ok := not lab.dispatcher.submit(walk).accepted_actor_ids.is_empty()
		for frame in 60 * 60:
			await tree.physics_frame
			if frame > 30 and not soldier.locomotion.is_moving:
				break
		var at := soldier.global_position
		var deep := lab.map.height_at(at) - at.y
		check(walk_ok and GroundMath.flat_distance(at, bend) < 1.0 and deep > Trench.DEPTH - 0.25,
			"EW-03: llega al codo del zigzag por el fondo: orden aceptada %s, a %.2f m, pies %.2f m bajo el suelo" % [
				walk_ok, GroundMath.flat_distance(at, bend), deep])
	# Campo guardado: las trincheras del creador quedan marcadas y no se cavan dos veces.
	var saved := lab.trenches.capture_field()
	await _check_shovel(lab, zigzag, shallow, mg_pit, soldier)
	check(TrenchService.has_author_trenches(saved) and saved.size() == 5,
		"EW-03: el campo guardado tiene %d trincheras, del creador %s" % [saved.size(), TrenchService.has_author_trenches(saved)])
	await h.dispose()

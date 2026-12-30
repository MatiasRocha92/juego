extends TestSuite

## JUG-145/146 (WB-6, D339/D340): caminos trazados con la herramienta de línea y asfalto que se rompe.
## - RD-01: la curva pasa por todos los puntos de control, sin rulos (largo parecido al de la poligonal).
## - RD-02: los caminos se guardan y se cargan con el mapa.
## - RD-03: la malla del asfalto queda ASPHALT_THICKNESS por encima del terreno y tiene biseles; la de
##   tierra, casi a ras.
## - RD-04: en el creador: trazar con clics y terminar crea el camino y quita el pasto alto de abajo;
##   deshacer lo borra y devuelve el pasto; rehacer; arrastrar un punto lo mueve (y se deshace);
##   agregar un punto (y se deshace); Supr lo borra.
## - RD-05: en la partida, un rayo pega en la carpeta (encima del terreno); artillería de 152 mm sobre el
##   asfalto lo rompe (celdas sacadas, trozos sueltos) y un rayo en el centro llega al fondo del cráter;
##   el daño se guarda con el campo y se vuelve a poner. Los trozos sueltos tienen colisión (JUG-147).
## JUG-147 (D341), las limitaciones de JUG-145/146:
## - RD-06: curva cerrada (horquilla más cerrada que medio ancho): ninguna celda plegada; un camino de
##   400 m con daños se arma en tramos (los finos solo donde hay daños) y en poco tiempo.
## - RD-07: cruces: el camino de tierra no tiene celdas debajo del asfalto; el asfalto de menos prioridad
##   queda hundido debajo del otro, salvo en la franja del borde, donde queda apenas encima y tapa el
##   bisel; los dos tienen el cruce para cortar la línea central.
## - RD-08: aplanar: en una ladera, el camino deja el terreno sin pendiente de costado; deshacer devuelve
##   la ladera y rehacer la aplana; sin la casilla no toca el terreno.
## - RD-09: una granada sobre el asfalto no hace cráter: bache, grietas y esquirlas; sobre la tierra sí.
## - RD-10: el creador con eventos del ratón: clics trazan (con vista previa), clic derecho termina,
##   arrastrar mueve el punto, Ctrl+clic agrega uno y se deshace en un solo paso.
## JUG-148 (D342):
## - RD-11: el borde del asfalto no es recto (mordidas de distinto ancho); el asfalto tiene banquina
##   (segunda superficie, a ras del terreno, de ancho variable); la tierra no. Textura y banquina se
##   guardan con el mapa; en el creador, cambiarlas cambia el camino elegido, el deslizador junta sus
##   cambios en un paso y deshacer los devuelve.
## JUG-149: el camino de tierra también tiene banquina; la banquina tiene relieve (más baja que la carpeta).
## - RD-12: la banquina tiene matas de pasto 3D y piedras sueltas, ninguna sobre otro camino ni en un
##   cráter, siempre en el mismo lugar; con la casilla, aplanar cava una cuneta a cada lado.
## JUG-162 (D359):
## - RD-13: terraplén: un camino con los nodos a +3 m sobre un mapa plano: corona a 3 m, talud 1:2 (a
##   1,5 m de alto en la mitad, nada al pie), terreno original guardado; deshacer y rehacer exactos;
##   RePág en un nodo (evento de teclado) sube cerca de ese nodo; desmonte a −2 m; mover un nodo deja el
##   lugar viejo como era; un deslizador de talud es un paso y la tierra se suma al paso; borrar el camino
##   devuelve el terreno; se guarda y se carga (alturas, talud, corona, original).
## - RD-14: uniones: la punta nueva se pega al eje del otro (T) y al nodo del otro (punta con punta); la T
##   tiene parche con esquinas redondeadas (cubre la esquina, no la calle de afuera) y nada de pasto encima;
##   el que llega se corta en el borde del que pasa aunque sea de asfalto y el otro de tierra; con el
##   principal en terraplén, la punta del que llega queda a la altura de la corona.
## JUG-163 (D360):
## - RD-15: cruce en X: dos parches con las cuatro esquinas redondeadas y banquina en los arcos; el que no
##   manda no queda adentro del otro; nada de pasto encima; el codo punta con punta tiene banquina en la
##   cuña de afuera; en terraplén, el que cruza sube a la corona del otro (sin zanja en el terraplén).
## - RD-16: puente: sin tierra debajo del tramo; tablero recto; pilas; el camino de abajo entero; un nodo
##   nuevo en el tramo sigue siendo puente (deshacer); se guarda; en la partida se pisa el tablero
##   (colisión) y `surface_height` da el tablero; sacar el puente rellena.
## - RD-17: retoques del pincel encima de un terraplén: se quedan al subir el camino, se deshacen exactos y
##   quedan en el terreno al borrar el camino.
## JUG-325 (D639):
## - RD-18: la vista previa va en otro hilo: sale lo último pedido (no lo de antes); terminar o cancelar no deja
##   nada a la vista; arrastrar un nodo esconde el camino de verdad y al soltar vuelve, también si quedó donde estaba;
##   elegir un camino muestra las rayas de su terraplén.
## - RD-19: la obra de tierra por casillas da las mismas alturas, original guardado y cambios que el rectángulo entero,
##   con dos caminos que se cruzan, retoques y obra vieja que se quita.

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_152: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const M67: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")
const TEST_ID: String = "prueba_caminos"


func run() -> void:
	_check_path()
	_check_round_trip()
	_check_mesh()
	_check_hairpin()
	_check_crossing()
	await _check_editor()
	await _check_flatten()
	_check_style()
	await _check_style_editor()
	await _check_scatter()
	await _check_ditch()
	await _check_mouse()
	await _check_play()
	await _check_async_damage()
	await _check_grenade()
	await _check_embankment()
	await _check_joins()
	await _check_cross()
	await _check_bridge()
	await _check_touch_ups()
	DirAccess.remove_absolute(MapData.path_for(TEST_ID))
	await _check_previews()
	_check_tiled_earth()


func _check_path() -> void:
	var points := PackedVector2Array([Vector2(0, 0), Vector2(20, 2), Vector2(30, 20), Vector2(25, 40)])
	var samples := RoadPath.sample(points, 0.5)
	var worst := 0.0
	for p in points:
		worst = maxf(worst, RoadPath.nearest(samples, p).x)
	var poly := 0.0
	for k in range(1, points.size()):
		poly += points[k].distance_to(points[k - 1])
	var ratio := samples.length() / poly
	check(worst < 0.3 and ratio > 1.0 and ratio < 1.15,
		"RD-01: la curva pasa a %.2f m de los puntos de control como mucho; largo %.1f m contra %.1f m de la poligonal (×%.2f)" % [
			worst, samples.length(), poly, ratio])


func _check_round_trip() -> void:
	var map := MapData.create(64, TEST_ID)
	var road := map.add_road(MapData.Road.KIND_DIRT, 4.5, PackedVector2Array([Vector2(-10, 0), Vector2(0, 5), Vector2(12, -3)]))
	var loaded := MapData.from_dict(map.to_dict())
	var copy := loaded.find_road(road.road_id) if loaded != null else null
	var same := copy != null and copy.kind == MapData.Road.KIND_DIRT and is_equal_approx(copy.width, 4.5) and copy.points == road.points
	check(same, "RD-02: camino %s guardado y cargado igual: %s" % [road.road_id, same])


func _check_mesh() -> void:
	var map := MapData.create(64, TEST_ID)
	for i in map.heights.size():
		map.heights[i] = 1.5
	var asphalt := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-20, 0), Vector2(20, 0)]))
	var dirt := map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(0, -20), Vector2(0, 20)]))
	var a := RoadBuilder.build(map, asphalt)
	var d := RoadBuilder.build(map, dirt)
	var top := -INF
	var low := INF
	for v in a.faces:
		top = maxf(top, v.y)
		low = minf(low, v.y)
	var dirt_top := -INF
	for v in d.faces:
		dirt_top = maxf(dirt_top, v.y)
	var raised := is_equal_approx(top, 1.5 + RoadBuilder.ASPHALT_THICKNESS)
	var bevel := low < 1.5
	var flush := absf(dirt_top - (1.5 + RoadBuilder.DIRT_THICKNESS)) < 0.001
	check(raised and bevel and flush and a.removed_cells == 0,
		"RD-03: asfalto arriba a %.3f m (terreno 1,5 + %.2f) %s, bisel hasta %.3f m %s; tierra a %.3f m %s" % [
			top, RoadBuilder.ASPHALT_THICKNESS, raised, low, bevel, dirt_top, flush])


func _check_hairpin() -> void:
	var map := MapData.create(128, TEST_ID)
	var road := map.add_road(MapData.Road.KIND_ASPHALT, 8.0, PackedVector2Array([Vector2(-20, 0), Vector2(10, 0), Vector2(13, 2.5), Vector2(10, 5), Vector2(-20, 5)]))
	var bent := RoadBuilder.build(map, road)
	var long_road := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-60, -60), Vector2(60, -50), Vector2(-60, 0), Vector2(60, 50), Vector2(-60, 60)]))
	var holes: Array[Vector4] = []
	for k in 40:
		holes.append(Vector4(-50.0 + k * 2.6, -59.0 + k * 0.22, 1.8, RoadBuilder.KIND_HOLE))
	var start := Time.get_ticks_usec()
	var long := RoadBuilder.build(map, long_road)
	var plain_ms := (Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	var damaged := RoadBuilder.build(map, long_road, holes)
	var damaged_ms := (Time.get_ticks_usec() - start) / 1000.0
	var length := RoadPath.sample(long_road.points).length()
	var fine := 0
	for segment in damaged.segments:
		fine += 1 if segment.fine else 0
	check(bent.folded == 0 and bent.cells > 0 and long.folded == 0 and damaged.folded == 0 and long.segments.size() >= 6 \
			and fine >= 1 and fine < damaged.segments.size(),
		"RD-06: horquilla de 8 m de ancho y 2,5 m de radio: %d celdas plegadas de %d; camino de %.0f m en %d tramos, armado en %.0f ms (con 40 huecos: %.0f ms, %d tramos finos, %d plegadas)" % [
			bent.folded, bent.cells, length, long.segments.size(), plain_ms, damaged_ms, fine, damaged.folded])


func _check_crossing() -> void:
	var map := MapData.create(64, TEST_ID)
	var main := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-25, 0), Vector2(25, 0)]))
	var dirt := map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(0, -25), Vector2(0, 25)]))
	var side := map.add_road(MapData.Road.KIND_ASPHALT, 5.0, PackedVector2Array([Vector2(10, -25), Vector2(14, 25)]))
	var net := RoadNetwork.new()
	tree.root.add_child(net)
	net.build(map)
	var top := RoadBuilder.ASPHALT_THICKNESS
	# Tierra: ningún triángulo con el centro más de 0,3 m adentro del asfalto.
	var dirt_faces := RoadBuilder.build(map, dirt, [], net._footprint_for(dirt)).faces
	var buried := 0
	for k in range(0, dirt_faces.size(), 3):
		var c := (dirt_faces[k] + dirt_faces[k + 1] + dirt_faces[k + 2]) / 3.0
		if absf(c.z) < 3.0 - 0.3:
			buried += 1
	# Asfalto angosto: lo que queda adentro del ancho del principal va hundido debajo.
	var side_faces := RoadBuilder.build(map, side, [], net._footprint_for(side)).faces
	# Bien adentro del principal: hundido. En la franja del borde: apenas encima (tapa el bisel).
	var above := 0
	var inside := 0
	var band := 0
	var band_low := 0
	for v in side_faces:
		var depth := 3.0 - absf(v.z)
		if depth > RoadBuilder.JOIN_COVER + 0.05:
			inside += 1
			if v.y > top - 0.01:
				above += 1
		elif depth > 0.05 and depth < RoadBuilder.JOIN_COVER - 0.05 and v.y > 0.0:
			band += 1
			if v.y < top:
				band_low += 1
	var main_cut := net._junctions(main).size()
	var dirt_cut := net._junctions(dirt).size()
	var main_first := RoadNetwork._priority_over(main, side) and RoadNetwork._priority_over(main, dirt)
	net.queue_free()
	check(buried == 0 and inside > 0 and above == 0 and band > 0 and band_low == 0 and main_cut >= 2 and dirt_cut >= 1 and main_first,
		"RD-07: cruces: triángulos de tierra debajo del asfalto %d; asfalto angosto: %d vértices bien adentro del principal, %d sin hundir; %d en la franja del borde, %d debajo del principal; cortes de línea: principal %d, tierra %d; prioridad %s" % [
			buried, inside, above, band, band_low, main_cut, dirt_cut, main_first])


func _check_editor() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(120)
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.set_road_kind(MapData.Road.KIND_ASPHALT)
	for p: Vector3 in [Vector3(-20, 0, -10), Vector3(0, 0, 0), Vector3(20, 0, -8)]:
		editor.add_road_point(map.on_ground(p))
	var road := editor.finish_road()
	var mid := map.index_of(roundi(map.grid_of(Vector3(0, 0, 0)).x), roundi(map.grid_of(Vector3(0, 0, 0)).y))
	var far := map.index_of(roundi(map.grid_of(Vector3(0, 0, 20)).x), roundi(map.grid_of(Vector3(0, 0, 20)).y))
	var made := road != null and map.roads.size() == 1 and road.points.size() == 3 and editor.roads.road_node(road.road_id) != null
	var cleared := map.grass_density[mid] == 0 and map.grass_density[far] == 120
	editor.undo()
	await tree.process_frame
	var undone := map.roads.is_empty() and map.grass_density[mid] == 120
	editor.redo()
	await tree.process_frame
	var redone := map.roads.size() == 1 and map.grass_density[mid] == 0
	# Arrastrar el punto del medio.
	var id := map.roads[0].road_id
	editor._begin_road_drag(id, 1)
	editor.move_road_point(id, 1, map.on_ground(Vector3(0, 0, 10)))
	editor._end_road_drag()
	var moved := map.find_road(id).points[1].is_equal_approx(Vector2(0, 10))
	editor.undo()
	await tree.process_frame
	var move_undone := map.find_road(id).points[1].is_equal_approx(Vector2(0, 0))
	var inserted := editor.insert_road_point(id, map.on_ground(Vector3(10, 0, -4)))
	var has_four := map.find_road(id).points.size() == 4 and inserted == 2
	editor.undo()
	var insert_undone := map.find_road(id).points.size() == 3
	editor.redo()
	var under := editor.road_at(map.on_ground(Vector3(0, 0, 0)))
	var deleted := editor.delete_road(under) and map.roads.is_empty()
	editor.queue_free()
	await tree.physics_frame
	check(made and cleared and undone and redone and moved and move_undone and has_four and insert_undone and deleted,
		"RD-04: creador: camino hecho %s, pasto quitado debajo %s; deshacer %s, rehacer %s; mover punto %s (deshecho %s); punto agregado %s (deshecho %s); borrar %s" % [
			made, cleared, undone, redone, moved, move_undone, has_four, insert_undone, deleted])


func _check_flatten() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	# Ladera: sube 0,25 m por metro hacia +z.
	for iz in map.side():
		for ix in map.side():
			map.heights[map.index_of(ix, iz)] = map.vertex_position(ix, iz).z * 0.25
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	var before := _edge_gap(map)
	for p: Vector3 in [Vector3(-20, 0, 0), Vector3(0, 0, 0), Vector3(20, 0, 0)]:
		editor.add_road_point(map.on_ground(p))
	editor.finish_road()
	var flat := _edge_gap(map)
	var far_kept := absf(map.height_at(Vector3(0, 0, 10)) - 2.5) < 0.01
	editor.undo()
	await tree.process_frame
	var undone := _edge_gap(map)
	editor.redo()
	await tree.process_frame
	var redone := _edge_gap(map)
	editor.undo()
	editor.road_flatten = false
	for p: Vector3 in [Vector3(-20, 0, 0), Vector3(20, 0, 0)]:
		editor.add_road_point(map.on_ground(p))
	editor.finish_road()
	var untouched := _edge_gap(map)
	editor.queue_free()
	await tree.physics_frame
	check(before > 1.0 and flat < 0.05 and far_kept and absf(undone - before) < 0.001 and redone < 0.05 and absf(untouched - before) < 0.001,
		"RD-08: aplanar: desnivel entre los bordes %.2f m -> %.3f m (a 10 m, sin tocar %s); deshacer %.2f m, rehacer %.3f m; sin aplanar %.2f m" % [
			before, flat, far_kept, undone, redone, untouched])


func _check_style() -> void:
	var map := MapData.create(64, TEST_ID)
	var road := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-25, 0), Vector2(25, 0)]))
	road.surface = "brick_pavement"
	road.shoulder = 1.0
	var result := RoadBuilder.build(map, road)
	# Borde: distancia al eje de los vértices de arriba del costado z < 0.
	var edge_min := INF
	var edge_max := -INF
	var shoulder_surfaces := 0
	var shoulder_min := INF
	var shoulder_max := -INF
	var shoulder_lift := 0.0
	for segment in result.segments:
		var top := segment.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var along_edge: Dictionary = {}
		for v in top:
			if v.y > RoadBuilder.ASPHALT_THICKNESS - 0.005 and v.z < 0.0 and absf(v.x) < 20.0:
				var key := snappedf(v.x, 0.25)
				along_edge[key] = minf(float(along_edge.get(key, 0.0)), v.z)
		for value: float in along_edge.values():
			edge_min = minf(edge_min, -value)
			edge_max = maxf(edge_max, -value)
		if segment.has_shoulder and segment.mesh.get_surface_count() == 2:
			shoulder_surfaces += 1
			var verts := segment.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for v in verts:
				if v.z < -3.5 and absf(v.x) < 20.0:
					shoulder_min = minf(shoulder_min, -v.z)
					shoulder_max = maxf(shoulder_max, -v.z)
				shoulder_lift = maxf(shoulder_lift, v.y)
	var saved := MapData.Road.from_dict(road.to_dict())
	var kept := saved.surface == "brick_pavement" and is_equal_approx(saved.shoulder, 1.0) and saved.shoulder_texture == ""
	var dirt := map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(-25, 20), Vector2(25, 20)]))
	var dirt_shoulder := false
	for segment in RoadBuilder.build(map, dirt).segments:
		dirt_shoulder = dirt_shoulder or segment.has_shoulder
	var bites := edge_max - edge_min
	check(bites > 0.1 and edge_max <= 3.0 + 0.01 and edge_min >= 3.0 - RoadBuilder.EDGE_BITE - 0.01
		and shoulder_surfaces == result.segments.size() and shoulder_max - shoulder_min > 0.3 and shoulder_lift > RoadBuilder.SHOULDER_LIFT + 0.01 and shoulder_lift < RoadBuilder.ASPHALT_THICKNESS
		and dirt_shoulder and kept and RoadNetwork.surface_texture(road) == "brick_pavement",
		"RD-11: borde del asfalto entre %.2f y %.2f m del eje (mordidas %.2f m); banquina en %d/%d tramos, hasta %.2f..%.2f m del eje, %.3f m de alto; tierra con banquina %s; se guarda %s" % [
			edge_min, edge_max, bites, shoulder_surfaces, result.segments.size(), shoulder_min, shoulder_max, shoulder_lift, dirt_shoulder, kept])


func _check_style_editor() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_flatten = false
	for p: Vector3 in [Vector3(-20, 0, 0), Vector3(20, 0, 0)]:
		editor.add_road_point(map.on_ground(p))
	var road := editor.finish_road()
	var chosen := editor.chosen_road_id == road.road_id
	editor.set_road_surface("concrete_pavers")
	for value: float in [1.2, 1.5, 1.8]:
		editor.set_road_shoulder(value)
	var changed := road.surface == "concrete_pavers" and is_equal_approx(road.shoulder, 1.8)
	editor.undo()
	var one_step := is_equal_approx(road.shoulder, 1.0) and road.surface == "concrete_pavers"
	editor.undo()
	var undone := road.surface == "" and map.find_road(road.road_id) != null
	editor.redo()
	editor.redo()
	var redone := road.surface == "concrete_pavers" and is_equal_approx(road.shoulder, 1.8)
	# Empezar otro camino suelta el elegido; el nuevo sale con lo de los controles.
	editor.add_road_point(map.on_ground(Vector3(-20, 0, 15)))
	var released := editor.chosen_road_id.is_empty()
	editor.add_road_point(map.on_ground(Vector3(20, 0, 15)))
	var second := editor.finish_road()
	var inherits := second.surface == "concrete_pavers" and is_equal_approx(second.shoulder, 1.8)
	editor.queue_free()
	await tree.physics_frame
	check(chosen and changed and one_step and undone and redone and released and inherits,
		"RD-11: creador: elegido al terminar %s; cambiar textura y banquina %s; deshacer el deslizador en un paso %s, la textura %s; rehacer %s; otro camino suelta el elegido %s y hereda los controles %s" % [
			chosen, changed, one_step, undone, redone, released, inherits])


func _check_scatter() -> void:
	var map := MapData.create(64, TEST_ID)
	var main := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-25, 0), Vector2(25, 0)]))
	var cross := map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(0, -25), Vector2(0, 25)]))
	var net := RoadNetwork.new()
	tree.root.add_child(net)
	net.build(map)
	var grass := net.scatter_count(main.road_id, "Grass")
	var stones := net.scatter_count(main.road_id, "Stones")
	var dirt_grass := net.scatter_count(cross.road_id, "Grass")
	# Nada encima de otro camino (el cruce de tierra, 2 m de medio ancho) ni de la carpeta propia.
	var on_road := 0
	for p in net.scatter_positions(main.road_id, "Grass") + net.scatter_positions(main.road_id, "Stones"):
		# El borde del asfalto tiene mordidas: la banquina puede empezar hasta EDGE_BITE más adentro.
		if absf(p.x) < 2.0 or absf(p.z) < 3.0 - RoadBuilder.EDGE_BITE:
			on_road += 1
	var first := net.scatter_positions(main.road_id, "Grass")
	net.rebuild(main.road_id)
	# Al rehacer, el pasto queda para los cuadros siguientes; después, el mismo.
	var deferred := net.pending_scatter() > 0 and net.scatter_count(main.road_id, "Grass") == 0
	for k in 120:
		if net.pending_scatter() == 0:
			break
		await tree.process_frame
	var same := net.scatter_positions(main.road_id, "Grass") == first
	# Un cráter en la banquina saca lo que había adentro.
	net.damage_at(Vector3(-12, 0, 4.0), 1.5)
	net.flush_scatter()
	await tree.process_frame
	var in_crater := 0
	for p in net.scatter_positions(main.road_id, "Grass") + net.scatter_positions(main.road_id, "Stones"):
		if Vector2(p.x, p.z).distance_to(Vector2(-12, 4)) < 1.4:
			in_crater += 1
	net.queue_free()
	await tree.process_frame
	# 50 m de camino, dos lados: unas 6 matas y 1,4 piedras por metro.
	check(grass > 400 and stones > 80 and dirt_grass > 200 and on_road == 0 and deferred and same and in_crater == 0,
		"RD-12: banquina: %d matas y %d piedras en 50 m de asfalto, %d matas en el de tierra; %d encima de un camino; al rehacer quedan para después %s y son las mismas %s; %d en el cráter" % [
			grass, stones, dirt_grass, on_road, deferred, same, in_crater])


func _check_ditch() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	for p: Vector3 in [Vector3(-20, 0, 0), Vector3(20, 0, 0)]:
		editor.add_road_point(map.on_ground(p))
	var road := editor.finish_road()
	var hw := road.width * 0.5
	var bottom := hw + road.shoulder + MapEditor.ROAD_DITCH_OFFSET
	var center := map.height_at(Vector3(0, 0, 0))
	var shoulder := map.height_at(Vector3(0, 0, hw + road.shoulder * 0.5))
	var ditch_n := map.height_at(Vector3(0, 0, -bottom))
	var ditch_s := map.height_at(Vector3(0, 0, bottom))
	var far := map.height_at(Vector3(0, 0, 12))
	editor.undo()
	var undone := absf(map.height_at(Vector3(0, 0, bottom))) < 0.001
	editor.road_ditch = false
	for p: Vector3 in [Vector3(-20, 0, 0), Vector3(20, 0, 0)]:
		editor.add_road_point(map.on_ground(p))
	editor.finish_road()
	var without := absf(map.height_at(Vector3(0, 0, bottom))) < 0.001
	editor.queue_free()
	await tree.physics_frame
	check(absf(center) < 0.001 and absf(shoulder) < 0.03 and ditch_n < -0.15 and ditch_s < -0.15 and absf(far) < 0.001 and undone and without,
		"RD-12: cunetas: centro %.2f, banquina %.2f, fondo de las cunetas %.2f / %.2f m, a 12 m %.2f; deshacer %s; sin la casilla no cava %s" % [
			center, shoulder, ditch_n, ditch_s, far, undone, without])


static func _edge_gap(map: MapData) -> float:
	return absf(map.height_at(Vector3(0, 0, 2.5)) - map.height_at(Vector3(0, 0, -2.5)))


## En headless la ventana mide 64 × 64 px (D027): el creador va en un SubViewport como el de LabHarness.
func _click(view: SubViewport, editor: MapEditor, world: Vector3, button: MouseButton, pressed: bool, ctrl: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	event.position = editor.camera.camera.unproject_position(world)
	event.global_position = event.position
	view.push_input(event)
	await tree.physics_frame


func _move(view: SubViewport, editor: MapEditor, world: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = editor.camera.camera.unproject_position(world)
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	view.push_input(event)
	await tree.physics_frame
	await tree.physics_frame


func _check_mouse() -> void:
	var view := SubViewport.new()
	view.size = LabHarness.VIEWPORT_SIZE
	tree.root.add_child(view)
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	view.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_flatten = false
	await tree.physics_frame
	await tree.process_frame
	# Puntos elegidos en la pantalla, entre la barra de herramientas y el panel derecho (JUG-150).
	var size := Vector2(LabHarness.VIEWPORT_SIZE)
	var a := editor._mouse_hit_at(size * Vector2(0.28, 0.45))
	var b := editor._mouse_hit_at(size * Vector2(0.44, 0.55))
	var c := editor._mouse_hit_at(size * Vector2(0.62, 0.45))
	var visible_x := editor.camera.camera.unproject_position(a).x
	for p: Vector3 in [a, b]:
		await _click(view, editor, p, MOUSE_BUTTON_LEFT, true)
		await _click(view, editor, p, MOUSE_BUTTON_LEFT, false)
	await _move(view, editor, c)
	editor.finish_road_previews()
	var preview := editor.roads.get_node_or_null("Preview") as Node3D
	var previewing := preview != null and preview.visible and preview.get_child_count() > 0
	await _click(view, editor, c, MOUSE_BUTTON_RIGHT, true)
	await _click(view, editor, c, MOUSE_BUTTON_RIGHT, false)
	var made := map.roads.size() == 1 and map.roads[0].points.size() == 3
	var moved := false
	var one_step := false
	if made:
		var target := b + Vector3(0, 0, 4)
		await _click(view, editor, b, MOUSE_BUTTON_LEFT, true)
		await _move(view, editor, b + Vector3(0, 0, 2))
		await _move(view, editor, target)
		await _click(view, editor, target, MOUSE_BUTTON_LEFT, false)
		moved = map.roads[0].points[1].distance_to(Vector2(target.x, target.z)) < 0.3
		# Un punto del camino a mitad de camino entre el segundo y el tercero.
		var curve := RoadPath.sample(map.roads[0].points, 0.5)
		var mid := curve.positions[roundi(curve.positions.size() * 0.75)]
		var on_road := map.on_ground(Vector3(mid.x, 0, mid.y))
		var count := map.roads[0].points.size()
		await _click(view, editor, on_road, MOUSE_BUTTON_LEFT, true, true)
		await _click(view, editor, on_road, MOUSE_BUTTON_LEFT, false, true)
		var added := map.roads[0].points.size() == count + 1
		editor.undo()
		one_step = added and map.roads[0].points.size() == count
	view.queue_free()
	await tree.physics_frame
	# JUG-150: los clics caen en el mapa libre, entre la barra de herramientas y el panel derecho.
	var free_x := visible_x > MapEditorHud.LEFT_W + 20.0 and visible_x < float(LabHarness.VIEWPORT_SIZE.x) - MapEditorHud.RIGHT_W - 20.0
	check(free_x and previewing and made and moved and one_step,
		"RD-10: ratón (x en pantalla %.0f): vista previa %s; dos clics y clic derecho hacen un camino de 3 puntos %s; arrastrar mueve el punto %s; Ctrl+clic agrega uno y se deshace en un paso %s" % [
			visible_x, previewing, made, moved, one_step])


func _check_play() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-50, 10), Vector2(0, 10), Vector2(50, 14)]))
	map.add_spawn("A", Vector3(-50, 0, -45), 0.0, 1)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var space := lab.get_world_3d().direct_space_state
	var at := Vector3(0, 0, 10)
	var ground := lab.map.height_at(at)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 10.0, at + Vector3.DOWN * 10.0))
	var hit_y := float((hit.get("position", Vector3.INF) as Vector3).y) if not hit.is_empty() else INF
	var on_top := absf(hit_y - (ground + RoadBuilder.ASPHALT_THICKNESS)) < 0.03
	lab.explosions.detonate(ARTILLERY_152, lab.map.on_ground(at) + Vector3.UP * RoadBuilder.ASPHALT_THICKNESS)
	for f in 4:
		await tree.physics_frame
	var road_id := lab.map.roads[0].road_id
	var removed := lab.roads.removed_cells(road_id)
	var chunks := lab.roads.chunk_count()
	var bottom := lab.map.height_at(at)
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 10.0, at + Vector3.DOWN * 10.0))
	hit_y = float((hit.get("position", Vector3.INF) as Vector3).y) if not hit.is_empty() else INF
	var through := absf(hit_y - bottom) < 0.1 and bottom < ground - 0.5
	var saved := lab.roads.capture_field()
	var copy := RoadNetwork.new()
	tree.root.add_child(copy)
	copy.build(lab.map)
	copy.restore_field(saved)
	var restored := copy.removed_cells(road_id) == removed and copy.chunk_count() == chunks
	copy.queue_free()
	var shapes := lab.roads.chunk_shape_count()
	await h.close_lab()
	await h.dispose()
	check(on_top and removed > 10 and chunks > 0 and through and restored and shapes == chunks,
		"RD-05: el rayo pega en la carpeta a %.3f m sobre el suelo %s; 152 mm: %d celdas sacadas, %d trozos (%d con colisión); el rayo del centro llega al fondo del cráter (%.2f m, suelo antes %.2f) %s; daño guardado y repuesto %s" % [
			(hit_y if not through else ground + RoadBuilder.ASPHALT_THICKNESS) - ground, on_top, removed, chunks, shapes, bottom, ground, through, restored])


## JUG-191 (D428): en la partida, el tramo que rompe una explosión se arma en otro hilo y se aplica justo
## DAMAGE_DELAY_FRAMES cuadros de física después; queda igual que armado de una vez (mallas, trozos y su colisión),
## también con dos huecos seguidos en el mismo tramo y uno en el cruce con un camino de tierra.
const DAMAGE_STEPS: int = 30
func _check_async_damage() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-50, 10), Vector2(0, 10), Vector2(50, 14)]))
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(20, -40), Vector2(21, 40)]))
	map.add_spawn("A", Vector3(-50, 0, -45), 0.0, 1)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	RoadNetwork.async_damage = true
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var timing := true
	for at: Vector3 in [Vector3(-10, 0, 10), Vector3(-7.5, 0, 10.2), Vector3(20.5, 0, 12)]:
		var due := Engine.get_physics_frames() + RoadNetwork.DAMAGE_DELAY_FRAMES
		lab.explosions.detonate(ARTILLERY_152, lab.map.on_ground(at) + Vector3.UP * RoadBuilder.ASPHALT_THICKNESS)
		# JUG-330: el cráter se abre en el cuadro siguiente.
		lab.craters.flush()
		var waiting := lab.roads.pending_damage() > 0
		var early := false
		# JUG-318: desde el cuadro DAMAGE_DELAY_FRAMES, una pieza por paso.
		while Engine.get_physics_frames() < due + 1 or (lab.roads.pending_damage() > 0 and Engine.get_physics_frames() < due + DAMAGE_STEPS):
			if Engine.get_physics_frames() < due - 1 and lab.roads.pending_damage() == 0:
				early = true
			await tree.physics_frame
		timing = timing and waiting and not early and lab.roads.pending_damage() == 0
	RoadNetwork.async_damage = false
	var copy := RoadNetwork.new()
	copy.with_collision = true
	lab.add_child(copy)
	copy.build(lab.map, true)
	copy.restore_field(lab.roads.capture_field())
	var same_meshes := true
	var compared := 0
	for road in lab.map.roads:
		var mine := {}
		for mesh in lab.roads.segment_meshes(road.road_id):
			if not mesh.is_queued_for_deletion():
				mine[mesh.name] = mesh
		for mesh in copy.segment_meshes(road.road_id):
			var other: MeshInstance3D = mine.get(mesh.name)
			if other == null or other.mesh.get_surface_count() != mesh.mesh.get_surface_count():
				same_meshes = false
				continue
			for surface in mesh.mesh.get_surface_count():
				if other.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] != mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					same_meshes = false
			compared += 1
	var chunks := lab.roads.chunk_count()
	var shapes := lab.roads.chunk_shape_count()
	var same_chunks := chunks > 0 and chunks == copy.chunk_count() and shapes == copy.chunk_shape_count()
	copy.queue_free()
	await h.close_lab()
	await h.dispose()
	check(timing and same_meshes and compared > 4 and same_chunks,
		"RD-21: tramos rotos en otro hilo: aplicados de a uno desde los %d cuadros %s; %d tramos iguales a armarlos de una vez %s; %d trozos y %d con colisión, como de una vez %s" % [
			RoadNetwork.DAMAGE_DELAY_FRAMES, timing, compared, same_meshes, chunks, shapes, same_chunks])


func _check_grenade() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-50, 10), Vector2(50, 10)]))
	map.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(-30, -50), Vector2(-30, -10)]))
	map.add_spawn("A", Vector3(-50, 0, -45), 0.0, 1)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var at := Vector3(5, 0, 10)
	var ground := lab.map.height_at(at)
	lab.explosions.detonate(M67, lab.map.on_ground(at) + Vector3.UP * RoadBuilder.ASPHALT_THICKNESS)
	for f in 3:
		await tree.physics_frame
	var asphalt_id := lab.map.roads[0].road_id
	var kept := absf(lab.map.height_at(at) - ground) < 0.001
	var scars := 0
	for d in lab.roads.damages:
		scars += 1 if d.w < 0.5 else 0
	var intact := lab.roads.removed_cells(asphalt_id) == 0
	var chips := lab.roads.chunk_count()
	var dirt_at := Vector3(-30, 0, -30)
	var dirt_ground := lab.map.height_at(dirt_at)
	lab.explosions.detonate(M67, lab.map.on_ground(dirt_at))
	for f in 3:
		await tree.physics_frame
	var dug := lab.map.height_at(dirt_at) < dirt_ground - 0.02
	var dirt_hole := lab.roads.removed_cells(lab.map.roads[1].road_id) > 0
	await h.close_lab()
	await h.dispose()
	check(kept and scars == 1 and intact and chips > 0 and dug and dirt_hole,
		"RD-09: granada sobre el asfalto: terreno sin cráter %s, %d marca, carpeta entera %s, %d esquirlas; sobre la tierra: cráter %s y hueco en el camino %s" % [
			kept, scars, intact, chips, dug, dirt_hole])



## JUG-162 (D359): terraplén y desmonte.
func _check_embankment() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(96, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_ditch = false
	editor.road_elevation = 3.0
	for p: Vector3 in [Vector3(-30, 0, 0), Vector3(0, 0, 0), Vector3(30, 0, 0)]:
		editor.add_road_point(p)
	var road := editor.finish_road()
	var h := func(x: float, z: float) -> float: return map.height_at(Vector3(x, 0, z))
	# Corona: 3 m de medio ancho + 1 de banquina + 0,6 = 4,6 m; talud 1:2 hasta 4,6 + 6 = 10,6 m.
	var core := road.width * 0.5 + road.shoulder + 0.6
	# (El terreno tiene un vértice por metro: el borde de la corona se mide en el último vértice adentro.)
	var crown_heights := [h.call(0, 0), h.call(0, floorf(core)), h.call(-20, 0)]
	var crown: bool = absf(h.call(0, 0) - 3.0) < 0.01 and absf(h.call(0, floorf(core)) - 3.0) < 0.01 and absf(h.call(-20, 0) - 3.0) < 0.01
	var bank: bool = absf(h.call(0, core + 3.0) - 1.5) < 0.1 and absf(h.call(0, core + 6.5)) < 0.001
	var saved_base := not map.earth_base.is_empty() and is_zero_approx(float(map.earth_base.values()[0]))
	editor.undo()
	var undone: bool = absf(h.call(0, 0)) < 0.001 and map.earth_base.is_empty()
	editor.redo()
	var redone: bool = absf(h.call(0, 0) - 3.0) < 0.01 and not map.earth_base.is_empty()
	road = map.find_road(road.road_id)
	# RePág con el nodo de la punta este elegido (evento de teclado del creador).
	editor.choose_road_point(road.road_id, 2)
	var steps := editor.history.done_count()
	for k in 4:
		var key := InputEventKey.new()
		key.keycode = KEY_PAGEUP
		key.pressed = true
		editor._unhandled_input(key)
	await tree.physics_frame
	await tree.physics_frame
	var page_up: bool = absf(road.elevation_at(2) - 5.0) < 0.001 and editor.history.done_count() == steps + 1 \
		and h.call(29, 0) > 4.8 and absf(h.call(-29, 0) - 3.0) < 0.05
	editor.undo()
	var page_undone: bool = absf(h.call(29, 0) - 3.0) < 0.06 and absf(road.elevation_at(2) - 3.0) < 0.001
	# Desmonte: todo el camino a −2 m (con el panel, sin nodo elegido).
	editor.choose_road_point(road.road_id, -1)
	editor.set_road_elevation(-2.0)
	editor._flush_earth()
	var cut: bool = absf(h.call(0, 0) + 2.0) < 0.01 and absf(h.call(0, core + 3.0) + 0.5) < 0.1 and absf(h.call(0, core + 5.0)) < 0.001
	editor.undo()
	# Mover el nodo del medio 20 m al norte: donde estaba vuelve a ser llano.
	editor._begin_road_drag(road.road_id, 1)
	editor.move_road_point(road.road_id, 1, Vector3(0, 0, 25))
	editor._end_road_drag()
	var moved: bool = absf(h.call(0, 0)) < 0.001 and absf(h.call(0, 25) - 3.0) < 0.05
	editor.undo()
	var moved_back: bool = absf(h.call(0, 0) - 3.0) < 0.01 and absf(h.call(0, 25)) < 0.001
	# Deslizador de talud (1:4): un paso; la tierra entra en ese paso.
	steps = editor.history.done_count()
	editor.set_road_bank_slope(3.0)
	editor.set_road_bank_slope(4.0)
	await tree.physics_frame
	await tree.physics_frame
	var wider: bool = editor.history.done_count() == steps + 1 and h.call(0, core + 6.5) > 1.2
	editor.undo()
	var slope_back: bool = absf(h.call(0, core + 6.5)) < 0.001 and absf(road.bank_slope - 2.0) < 0.001
	# Guardar y cargar.
	map.save()
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var same: bool = loaded != null and loaded.roads[0].to_dict() == road.to_dict() and loaded.earth_base == map.earth_base
	# Borrar el camino: el terreno vuelve; deshacer lo trae.
	editor.delete_road(road.road_id)
	var cleared: bool = absf(h.call(0, 0)) < 0.001 and map.earth_base.is_empty()
	editor.undo()
	var restored: bool = absf(h.call(0, 0) - 3.0) < 0.01
	editor.queue_free()
	await tree.physics_frame
	check(crown and bank and saved_base and undone and redone and page_up and page_undone and cut and moved and moved_back \
		and wider and slope_back and same and cleared and restored,
		"RD-13: terraplén: corona %s %s, talud %s, original guardado %s; deshacer %s, rehacer %s; RePág ×4 en la punta %s (deshecho %s); desmonte %s; mover nodo %s (deshecho %s); talud 1:4 en un paso %s (deshecho %s); guardado %s; borrar devuelve el terreno %s (deshacer %s)" % [
			crown, crown_heights, bank, saved_base, undone, redone, page_up, page_undone, cut, moved, moved_back, wider, slope_back, same, cleared, restored])


## JUG-162 (D359): uniones.
func _check_joins() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(96, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_flatten = false
	for p: Vector3 in [Vector3(-40, 0, 0), Vector3(40, 0, 0)]:
		editor.add_road_point(p)
	var main := editor.finish_road()
	# T: la punta cae a 0,8 m del eje (sobre la calle): se pega al eje.
	editor.set_road_width(5.0)
	for p: Vector3 in [Vector3(5, 0, 0.8), Vector3(5, 0, 30)]:
		editor.add_road_point(p)
	var tee := editor.finish_road()
	var snapped: bool = tee.points[0].distance_to(Vector2(5, 0)) < 0.05
	# Punta con punta: a 2 m del nodo oeste del principal.
	for p: Vector3 in [Vector3(-41.5, 0, 1.2), Vector3(-30, 0, -30)]:
		editor.add_road_point(p)
	var elbow := editor.finish_road()
	var node_snap: bool = elbow.points[0] == main.points[0]
	var kinds := {}
	for join in editor.roads.joins:
		kinds[join.kind] = int(kinds.get(join.kind, 0)) + 1
	var tee_join: RoadJoins.Join = null
	for join in editor.roads.joins:
		if join.kind == RoadJoins.KIND_TEE:
			tee_join = join
	var found: bool = int(kinds.get(RoadJoins.KIND_TEE, 0)) == 1 and int(kinds.get(RoadJoins.KIND_END, 0)) == 1 and tee_join != null \
		and tee_join.through == main and tee_join.joining == tee and editor.roads.join_meshes().size() == 2
	# La esquina (borde del principal en z = 3, borde del que llega en x = 7,5): adentro a 0,5 m; la calle
	# de afuera (8 m más allá) no.
	var corner: bool = tee_join != null and Geometry2D.is_point_in_polygon(Vector2(8.0, 3.5), tee_join.polygon) \
		and not Geometry2D.is_point_in_polygon(Vector2(16.0, 3.5), tee_join.polygon) \
		and not Geometry2D.is_point_in_polygon(Vector2(5.0, 9.0), tee_join.polygon)
	editor.roads.flush_scatter()
	var on_patch := 0
	for road in [main, tee]:
		for node_name: String in ["Grass", "Stones"]:
			for q in editor.roads.scatter_positions(road.road_id, node_name):
				if RoadJoins.covers(editor.roads.joins, Vector2(q.x, q.z)):
					on_patch += 1
	# El que llega no tiene celdas bien adentro del principal.
	var deep := _faces_inside(editor.roads.segment_meshes(tee.road_id), 5.0, 2.0)
	editor.queue_free()
	await tree.physics_frame
	# Asfalto que llega sobre uno de tierra: igual se corta el que llega.
	var map2 := MapData.create(96, TEST_ID)
	var dirt := map2.add_road(MapData.Road.KIND_DIRT, 4.0, PackedVector2Array([Vector2(-40, 0), Vector2(40, 0)]))
	var paved := map2.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(0, 0), Vector2(0, 30)]))
	var net := RoadNetwork.new()
	tree.root.add_child(net)
	net.build(map2)
	var paved_deep := _faces_inside(net.segment_meshes(paved.road_id), 0.0, 1.4)
	var dirt_whole := net.removed_cells(dirt.road_id) == 0
	net.queue_free()
	await tree.process_frame
	# En terraplén: el principal a +2 m, el que llega queda a la altura de la corona en su punta.
	var editor2: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor2)
	await tree.physics_frame
	editor2.new_map(96, TEST_ID)
	editor2.select_tool(MapEditor.Tool.ROAD_LINE)
	editor2.road_elevation = 2.0
	for p: Vector3 in [Vector3(-40, 0, 0), Vector3(40, 0, 0)]:
		editor2.add_road_point(p)
	editor2.finish_road()
	editor2.road_elevation = 0.0
	for p: Vector3 in [Vector3(0, 0, 0.5), Vector3(0, 0, 35)]:
		editor2.add_road_point(p)
	editor2.finish_road()
	var m2 := editor2.map
	var at_join := m2.height_at(Vector3(0, 0, 4.0))
	var far := m2.height_at(Vector3(0, 0, 30.0))
	var level: bool = absf(m2.height_at(Vector3(0, 0, 0)) - 2.0) < 0.02 and absf(at_join - 2.0) < 0.15 and absf(far) < 0.05
	editor2.queue_free()
	await tree.physics_frame
	check(snapped and node_snap and found and corner and on_patch == 0 and deep == 0 and paved_deep == 0 and dirt_whole and level,
		"RD-14: uniones: punta pegada al eje %s y al nodo %s; uniones %s (T y punta con punta, con parche) %s; esquina redondeada %s; %d matas o piedras sobre el parche; %d vértices del que llega dentro del principal; asfalto sobre tierra: %d adentro, la de tierra entera %s; en terraplén la punta a %.2f m (corona 2), lejos %.2f %s" % [
			snapped, node_snap, kinds, found, corner, on_patch, deep, paved_deep, dirt_whole, at_join, far, level])



## Triángulos (de la superficie) con el centro a menos de `half_z` m del eje z = 0, sobre la calle del que
## llega (|x - x0| < 2 m).
static func _faces_inside(meshes: Array[MeshInstance3D], x0: float, half_z: float) -> int:
	var count := 0
	for mesh in meshes:
		var faces := mesh.mesh.get_faces()
		for k in range(0, faces.size(), 3):
			var c := (faces[k] + faces[k + 1] + faces[k + 2]) / 3.0
			if absf(c.z) < half_z and absf(c.x - x0) < 2.0:
				count += 1
	return count



## JUG-163 (D360): cruce en X y banquina de las uniones.
func _check_cross() -> void:
	var map := MapData.create(96, TEST_ID)
	var main := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-40, 0), Vector2(40, 0)]))
	var side := map.add_road(MapData.Road.KIND_ASPHALT, 5.0, PackedVector2Array([Vector2(0, -40), Vector2(0, 40)]))
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-40, 30), Vector2(-20, 30)]))
	map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-20, 30), Vector2(-20, 44)]))
	var net := RoadNetwork.new()
	tree.root.add_child(net)
	net.build(map)
	net.flush_scatter()
	var arms := 0
	var shoulders := net.join_shoulders().size()
	var polygons: Array[PackedVector2Array] = []
	for join in net.joins:
		if join.kind == RoadJoins.KIND_CROSS:
			arms += 1
			polygons.append(join.polygon)
	# Las cuatro esquinas (bordes en z = ±3 y x = ±2,5): adentro a medio metro; la calle de afuera, no.
	var corners := 0
	for q: Vector2 in [Vector2(3.0, 3.5), Vector2(-3.0, 3.5), Vector2(3.0, -3.5), Vector2(-3.0, -3.5)]:
		for polygon in polygons:
			if Geometry2D.is_point_in_polygon(q, polygon):
				corners += 1
				break
	var outside := 0
	for q: Vector2 in [Vector2(12.0, 3.5), Vector2(-12.0, -3.5), Vector2(3.0, 12.0)]:
		for polygon in polygons:
			if Geometry2D.is_point_in_polygon(q, polygon):
				outside += 1
	var deep := _faces_inside(net.segment_meshes(side.road_id), 0.0, 2.0)
	var on_patch := 0
	for road in [main, side]:
		for node_name: String in ["Grass", "Stones"]:
			for q in net.scatter_positions(road.road_id, node_name):
				if RoadJoins.covers(net.joins, Vector2(q.x, q.z)):
					on_patch += 1
	net.queue_free()
	await tree.process_frame
	# En terraplén: el principal a +2 m; el que cruza (más angosto, manda menos) sube a su corona.
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(96, TEST_ID)
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_ditch = false
	editor.road_elevation = 2.0
	for p: Vector3 in [Vector3(-40, 0, 0), Vector3(40, 0, 0)]:
		editor.add_road_point(p)
	editor.finish_road()
	editor.road_elevation = 0.0
	editor.set_road_width(5.0)
	for p: Vector3 in [Vector3(1, 0, -40), Vector3(1, 0, 40)]:
		editor.add_road_point(p)
	editor.finish_road()
	var m := editor.map
	var profile := [m.height_at(Vector3(1, 0, 0)), m.height_at(Vector3(1, 0, 6)), m.height_at(Vector3(1, 0, 9)), m.height_at(Vector3(1, 0, 20))]
	var ramp: bool = absf(profile[0] - 2.0) < 0.05 and profile[1] > 0.8 and profile[1] < profile[0] and profile[2] <= profile[1] + 0.01 \
		and absf(profile[3]) < 0.05
	editor.queue_free()
	await tree.physics_frame
	check(arms == 2 and corners == 4 and outside == 0 and deep == 0 and on_patch == 0 and shoulders >= 3 and ramp,
		"RD-15: cruce en X: %d parches (2), %d esquinas redondeadas de 4, %d puntos de afuera adentro; %d triángulos del que cruza dentro del otro; %d matas sobre los parches; %d banquinas de uniones (X y codo, ≥ 3); en terraplén el que cruza: %s (sube a 2 sin zanja: %s)" % [
			arms, corners, outside, deep, on_patch, shoulders, profile, ramp])


## JUG-163 (D360): puentes.
func _check_bridge() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(128, TEST_ID)
	var map := editor.map
	# Valle a lo largo de z (6 m de hondo en x = 0).
	for iz in map.side():
		for ix in map.side():
			var v := map.vertex_position(ix, iz)
			map.heights[map.index_of(ix, iz)] = -6.0 * exp(-(v.x * v.x) / (2.0 * 9.0 * 9.0))
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_flatten = false
	editor.road_kind = MapData.Road.KIND_DIRT
	editor.road_width = 4.0
	for p: Vector3 in [Vector3(0, 0, -50), Vector3(0, 0, 50)]:
		editor.add_road_point(p)
	var under := editor.finish_road()
	editor.road_kind = MapData.Road.KIND_ASPHALT
	editor.road_width = 6.0
	editor.road_flatten = true
	for p: Vector3 in [Vector3(-45, 0, 0), Vector3(-17, 0, 0), Vector3(17, 0, 0), Vector3(45, 0, 0)]:
		editor.add_road_point(p)
	var road := editor.finish_road()
	var filled := map.height_at(Vector3(0, 0, 0))
	editor.choose_road_point(road.road_id, 1)
	editor.set_road_bridge(true)
	editor._flush_earth()
	road = map.find_road(road.road_id)
	var spans: bool = road.bridges == PackedByteArray([0, 1, 0])
	# (Sin puente, el camino a altura 0 sigue el valle suavizado: rellena un poco el fondo.)
	var valley: bool = absf(map.height_at(Vector3(0, 0, 0)) + 6.0) < 0.01 and filled > -5.9
	var d0 := editor.roads.bridge_deck_at(road, Vector2(-8, 0))
	var d1 := editor.roads.bridge_deck_at(road, Vector2(0, 0))
	var d2 := editor.roads.bridge_deck_at(road, Vector2(8, 0))
	var straight: bool = not is_nan(d1) and absf(d1 - (d0 + d2) * 0.5) < 0.03 and d1 > map.height_at(Vector3(0, 0, 0)) + 4.0
	var piers := editor.roads.bridge_piers(road.road_id)
	var under_whole := editor.roads.removed_cells(under.road_id) == 0 and _faces_inside(editor.roads.segment_meshes(under.road_id), 0.0, 3.0) > 0
	# Nodo nuevo en el medio del puente: sigue siendo puente.
	editor.insert_road_point(road.road_id, Vector3(5, 0, 0))
	var split: bool = road.bridges == PackedByteArray([0, 1, 1, 0])
	editor.undo()
	road = map.find_road(road.road_id)
	var unsplit: bool = road.bridges == PackedByteArray([0, 1, 0])
	map.save()
	var loaded := MapData.load_file(MapData.path_for(TEST_ID))
	var saved: bool = loaded != null and loaded.find_road(road.road_id) != null and loaded.find_road(road.road_id).bridges == road.bridges
	# Partida: el tablero se pisa.
	editor.terrain.flush_collision()
	var net := RoadNetwork.new()
	tree.root.add_child(net)
	net.build(map, true)
	await tree.physics_frame
	await tree.physics_frame
	var space := net.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(2, 30, 0), Vector3(2, -30, 0))
	var hit := space.intersect_ray(ray)
	var deck_top := editor.roads.bridge_deck_at(road, Vector2(2, 0)) + RoadBuilder.ASPHALT_THICKNESS
	var walk: bool = not hit.is_empty() and absf((hit["position"] as Vector3).y - deck_top) < 0.06
	var surface: bool = absf(net.surface_height(Vector2(2, 0)) - deck_top) < 0.01
	net.queue_free()
	await tree.process_frame
	# Sin puente: la tierra rellena el valle.
	editor.choose_road_point(road.road_id, 1)
	editor.set_road_bridge(false)
	editor._flush_earth()
	var refilled: bool = absf(map.height_at(Vector3(0, 0, 0)) - filled) < 0.01
	editor.queue_free()
	await tree.physics_frame
	check(spans and valley and straight and piers >= 1 and under_whole and split and unsplit and saved and walk and surface and refilled,
		"RD-16: puente: tramos %s; valle sin tocar %s (relleno antes %.2f); tablero %.2f / %.2f / %.2f recto %s; %d pilas; camino de abajo entero %s; nodo nuevo sigue puente %s (deshecho %s); guardado %s; en la partida se pisa a %s (tablero %.2f) %s, surface_height %s; sin puente rellena %s" % [
			road.bridges, valley, filled, d0, d1, d2, straight, piers, under_whole, split, unsplit, saved,
			str((hit["position"] as Vector3).y) if not hit.is_empty() else "nada", deck_top, walk, surface, refilled])


## JUG-163 (D360): retoques del pincel encima de una obra.
func _check_touch_ups() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(96, TEST_ID)
	var map := editor.map
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.road_ditch = false
	editor.road_elevation = 3.0
	for p: Vector3 in [Vector3(-30, 0, 0), Vector3(30, 0, 0)]:
		editor.add_road_point(p)
	var road := editor.finish_road()
	editor.choose_road("")
	# Pincel «Subir» en la corona.
	editor.select_tool(MapEditor.Tool.RAISE)
	editor.radius = 2.0
	editor.begin_paint(Vector3(0, 0, 0))
	for k in 6:
		editor.paint(Vector3(0, 0, 0), 0.1)
	editor.end_paint()
	var bump := map.height_at(Vector3(0, 0, 0)) - 3.0
	var keyed := map.earth_base.has(Earthwork.offset_key(map.index_of(48, 48)))
	# Subir todo el camino 1 m: el bulto sube con la corona.
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.choose_road_point(road.road_id, -1)
	editor.raise_road(1.0)
	editor._flush_earth()
	var kept: bool = absf(map.height_at(Vector3(0, 0, 0)) - (4.0 + bump)) < 0.01 and absf(map.height_at(Vector3(-20, 0, 0)) - 4.0) < 0.01
	editor.undo()
	var raise_undone: bool = absf(map.height_at(Vector3(0, 0, 0)) - (3.0 + bump)) < 0.01
	editor.undo()
	var brush_undone: bool = absf(map.height_at(Vector3(0, 0, 0)) - 3.0) < 0.01 and not map.earth_base.has(Earthwork.offset_key(map.index_of(48, 48)))
	editor.redo()
	# Borrar el camino: el bulto queda en el terreno; nada guardado.
	editor.delete_road(road.road_id)
	var left: bool = absf(map.height_at(Vector3(0, 0, 0)) - bump) < 0.01 and map.earth_base.is_empty()
	editor.undo()
	var back: bool = absf(map.height_at(Vector3(0, 0, 0)) - (3.0 + bump)) < 0.01
	editor.queue_free()
	await tree.physics_frame
	check(bump > 0.1 and keyed and kept and raise_undone and brush_undone and left and back,
		"RD-17: retoques: bulto de %.2f m en la corona (guardado %s); al subir el camino se queda %s; deshacer la subida %s y el pincel %s; borrar el camino deja el bulto %s (deshacer %s)" % [
			bump, keyed, kept, raise_undone, brush_undone, left, back])


func _check_previews() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(128, TEST_ID)
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	editor.set_road_kind(MapData.Road.KIND_ASPHALT)
	editor.road_flatten = true
	editor.road_elevation = 2.0
	editor.add_road_point(Vector3(-50, 0, 0))
	editor.add_road_point(Vector3(0, 0, 0))
	# Varios pedidos seguidos, como con el ratón: queda el último.
	for x: float in [10.0, 20.0, 40.0]:
		editor._update_road_preview(Vector3(x, 0, 0))
	editor.finish_road_previews()
	var preview := editor.roads._preview
	var reach := -INF
	for piece in preview.get_children():
		if not piece.is_queued_for_deletion():
			reach = maxf(reach, (piece as MeshInstance3D).get_aabb().end.x)
	var last := preview.visible and absf(reach - 40.0) < 0.5
	var crown := editor._earth_lines.visible and editor._earth_crown.visible and absf(editor._earth_crown.get_aabb().end.x - 40.0) < 0.5 \
		and absf(editor._earth_crown.get_aabb().end.y - 2.1) < 0.05
	# Terminar con un pedido todavía en el hilo: no reaparece.
	editor._update_road_preview(Vector3(45, 0, 0))
	var road := editor.finish_road()
	editor.finish_road_previews()
	for f in 3:
		await tree.process_frame
	var hidden := not preview.visible and editor._earth_lines.visible and not editor._earth_crown.visible
	var id := road.road_id
	editor._begin_road_drag(id, 1)
	editor.move_road_point(id, 1, Vector3(0, 0, 12))
	editor.finish_road_previews()
	var dragging := preview.visible and not editor.roads.road_node(id).visible and editor._earth_crown.visible
	editor.move_road_point(id, 1, Vector3(0, 0, 0))
	editor._end_road_drag()
	editor.finish_road_previews()
	var back := not preview.visible and editor.roads.road_node(id).visible and not editor.roads.is_drag_previewing() and not editor._earth_crown.visible
	# Un clic sin mover: el camino no se rehace.
	var node := editor.roads.road_node(id)
	editor._begin_road_drag(id, 1)
	editor._end_road_drag()
	var untouched := editor.roads.road_node(id) == node
	editor.add_road_point(Vector3(-50, 0, 30))
	editor.add_road_point(Vector3(0, 0, 30))
	editor.cancel_road()
	editor.finish_road_previews()
	var cancelled := not preview.visible
	editor.queue_free()
	await tree.physics_frame
	check(last and crown and hidden and dragging and back and untouched and cancelled,
		"RD-18: vista previa en otro hilo: la última %s (llega a x %.1f), terraplén %s; al terminar se va %s; arrastrar tapa el camino %s y soltar lo devuelve %s; un clic no lo rehace %s; cancelar %s" % [
		last, reach, crown, hidden, dragging, back, untouched, cancelled])


func _check_tiled_earth() -> void:
	var maps: Array[MapData] = []
	var same := true
	var moved := 0
	for tiled: bool in [false, true]:
		var map := MapData.create(128)
		for iz in map.side():
			for ix in map.side():
				var v := map.vertex_position(ix, iz)
				map.set_height(ix, iz, sin(v.x * 0.09) * 2.0 + cos(v.z * 0.06) * 2.5)
		maps.append(map)
	var whole := Rect2i(0, 0, maps[0].side(), maps[0].side())
	# Un camino, los dos, y solo el segundo (la obra del primero se quita).
	for turn in 3:
		var results: Array[Dictionary] = []
		for n in 2:
			var map := maps[n]
			var lines: Array[Earthwork.Line] = []
			for k in 2:
				if (turn == 0 and k == 1) or (turn == 2 and k == 0):
					continue
				var line := Earthwork.Line.new()
				line.points = PackedVector2Array([Vector2(-60, -50), Vector2(-5, 10), Vector2(12, 14), Vector2(58, 55)]) if k == 0 \
					else PackedVector2Array([Vector2(-55, 40), Vector2(0, 0), Vector2(50, -45)])
				line.elevations = PackedFloat32Array([1.0, 3.0, 2.0, -1.0]) if k == 0 else PackedFloat32Array([0.0, 2.0, 0.0])
				line.ditch = true
				Earthwork.prepare(map, map.earth_base, line)
				lines.append(line)
			results.append(Earthwork.rebuild(map, map.earth_base, lines, whole) if n == 0 else Earthwork.rebuild_tiled(map, map.earth_base, lines, whole))
			# Un retoque del pincel sobre la obra.
			if turn == 0:
				map.earth_base[Earthwork.offset_key(map.index_of(64, 72))] = 0.5
		same = same and maps[0].heights == maps[1].heights and maps[0].earth_base == maps[1].earth_base \
			and results[0]["heights"] == results[1]["heights"] and results[0]["area"] == results[1]["area"] \
			and str(_sorted_pairs(results[0]["base"])) == str(_sorted_pairs(results[1]["base"]))
		moved += (results[1]["heights"] as Dictionary).size()
	check(same and moved > 3000, "RD-19: la obra por casillas es idéntica a la del rectángulo entero %s (%d vértices en tres pasos)" % [same, moved])


## Pares ordenados por clave (con NAN no se pueden comparar los diccionarios).
static func _sorted_pairs(values: Dictionary) -> Array:
	var keys := values.keys()
	keys.sort()
	return keys.map(func(key: int) -> Array: return [key, values[key]])

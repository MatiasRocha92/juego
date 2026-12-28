extends TestSuite

## F8-1 (D296, doc 17 §3.1 y §3.3): edificios destructibles con grafo estructural y cargas.
## - ST-01: treinta casas generadas, intactas, se sostienen (ningún enlace roto ni nada cae) y la
##   pasada del solucionador cuesta poco.
## - ST-02: quitar el paño del medio de la fachada sur de la planta baja no tira nada; quitar todas
##   las paredes de la planta baja tira toda la casa (todo lo de arriba se queda sin apoyo).
## - ST-03 (JUG-107, daño por celdas): un mortero de 82 mm a 0,65 m no arranca celdas a la primera y sí
##   a la segunda (daño acumulado), abriendo un agujero pequeño sin romper el paño entero; la artillería
##   pegada abre un agujero de más de 1 m de radio y rompe paños enteros; una explosión lejos no toca
##   nada; los rectángulos de las celdas en pie cubren justo las celdas en pie.
## - ST-04: en el laboratorio de destrucción, tres de artillería contra la planta baja de una casa:
##   rompen piezas, lo de encima cae como cuerpos rígidos, todo se asienta en escombro estático, la
##   casa queda en pie en parte y la navegación se vuelve a hornear.
## - ST-05 (JUG-107): una granada junto a la pared no arranca nada y deja una marca de quemado en la
##   pared; la artillería de lleno lanza fragmentos que suben y caen lejos (más de 12 m), bastante más
##   lejos que los de un mortero de 82 mm a 0,6 m.
## - ST-06 (JUG-108): un cascote que cae sobre el tejado de una casa se queda encima; uno que cae sobre
##   un soldado rebota y termina en el suelo; si se vuela el tejado bajo el primero, vuelve a caer.
## - ST-07 (JUG-108): los grafos de 120 casas del juego (ucranianas de una y dos plantas, intactas,
##   dañadas y en ruinas) se sostienen intactos.
## - ST-08 (JUG-108): las casas del juego del laboratorio son destructibles y empiezan dormidas (sin
##   cuerpos propios: las representan los cuerpos de la casa); una granada no despierta nada; un mortero
##   de 82 mm junto a la pared quita los cuerpos de la casa que toca y pone las piezas del grafo con el
##   material de la casa y en su planta; la artillería contra el tejado quita el techo entero y lo
##   sustituyen trozos que se ocultan con él; las molduras donde se arrancan celdas se ocultan.
## - ST-09 (JUG-109): tras la artillería, el tejado inclinado de la casa de una planta sigue inclinado
##   (faldones girados en pie, con la malla recortada a su contorno y el material de teja) y se ven sus
##   cabios de madera; un mueble junto a una explosión se rompe o sale despedido; una puerta junto a un
##   mortero se arranca (portal roto) y su hoja cae con física; un mueble de la planta alta cae cuando
##   desaparece el forjado en que se apoya.
## - ST-10 (JUG-110): un escombro que se quedó quieto sobre un tejado y un cascote posado ahí vuelven a
##   caer cuando ese tejado desaparece (antes quedaban en el aire, «apoyados en una pared invisible»).
## - ST-11 (JUG-111): gravedad dentro de las piezas. En una casa del juego: (a) un bloque de pared rodeado
##   de celdas arrancadas se suelta y cae entero; (b) una pared apoyada en el suelo sin su fila de abajo
##   deja de estar apoyada en él; (c) una unión cuyas celdas de contacto se arrancan se rompe; (d) un paño
##   sin ninguna celda que toque a sus vecinos ni al suelo cae en la siguiente pasada (antes seguía en el
##   aire «como si la pared estuviera entera»).
## - ST-13 (JUG-113): una pared de la planta alta sin su parte de abajo ni sus lados, colgada solo del techo
##   o forjado de encima: no se queda colgada (antes el mínimo de la casa construida, calibrado con el techo
##   apoyado en ella, la sostenía igual colgando); se quiebra el trozo de techo de encima y cae con ella.
## - ST-14 (JUG-114, F8-3): un trozo de 40 kg que cae desde 3 m sobre un soldado lo hiere (por el servicio
##   de daño, tipo «crush», una sola vez); uno de 2 kg sobre otro soldado no le hace nada.
## - ST-15 (JUG-115): bajo un trozo de 300 kg que cae desde 9 m, un soldado sin orden se aparta (orden
##   autónoma, corriendo) tras su tiempo de reacción y no le da; otro con una orden del jugador en curso no.
## - ST-16 (JUG-116, F8-4): BreachFinder: en casas intactas (8 trazados) ninguna brecha; un hueco de 1 m por
##   2 m al pie de una pared de la planta baja es una brecha de 1 m; uno de 1 m por 1 m a media altura, no.
## - ST-17 (JUG-116): en la partida, ese hueco en una casa del juego pasa a ser un portal OPENING de su
##   edificio entre una habitación y el exterior; la pared rota da cobertura (superficies nuevas) y, al
##   caer entera, sus superficies y sitios se quitan.
## - ST-20 (JUG-167, D364; JUG-168, D365): objetos sueltos del mapa ante las explosiones: una granada hace
##   muchos pedazos una valla de tablas a medio metro (no sale entera ni deja escombro) y no toca la de
##   4,5 m; un mortero a 3 m hace pedazos la hoja de un portón cerrado (deja de abrirse); los pedazos se
##   paran, quedan unos segundos y desaparecen; la artillería a 1,5 m rompe un cobertizo en pocos trozos; un mortero tumba un
##   árbol y no le hace nada a un muro de hormigón; todo se asienta en escombro y se avisa a la navegación.
## - ST-22 (JUG-171, D368): muros, vallas de ladrillo, bloques y sacos con modelo de grafo: enteros, su
##   cuerpo de siempre (cobertura y salto) los representa; una explosión lejos no hace nada; un mortero
##   pegado a los sacos quita el cuerpo y hace saltar sacos; la artillería rompe el muro bajo; todo se
##   asienta en escombro; las variantes cambian el modelo.
## - ST-23 (JUG-172, D369): los cuatro tipos de casa rural de una planta salen válidos (se entra, a todas
##   las habitaciones se llega, grafo y tejado); la veranda al frente tiene su faldón; un mapa viejo sin
##   «type» carga la casa de siempre; «según la semilla» reparte los cuatro tipos.
## - ST-18 (JUG-116): un escombro grande que se asienta da cobertura (superficie nueva); al retirarlo, se quita.
## - ST-19 (JUG-116): un soldado anda 46 m hacia un punto y a 38 m le cae en medio del camino un muro de 8 m
##   (cuerpo del mundo; la navegación se vuelve a hornear mientras aún anda): cambia de ruta, lo rodea y llega.
## - ST-12 (JUG-111): sin la pared que rodea una ventana, su marco, vidrio y molduras caen juntos con física
##   (antes se quedaban en el aire); los de las demás ventanas siguen en su sitio.

## - ST-24 (JUG-189): sustituto lejano de la casa (HouseFarProxy): funde todas las mallas visibles de una casa
##   de dos plantas con su misma geometría (mismos triángulos y misma caja) en pocas superficies; cada pieza
##   fundida depende de su parte (HLOD); sin colisión; al ocultar el techo se apaga al momento y se rehace
##   sin el techo (y con él al volver a mostrarlo); una explosión que despierta piezas lo apaga y se rehace con
##   las piezas nuevas y sin los cuerpos quitados; dos casas iguales comparten las cajas del mismo tamaño y las piezas del kit
##   (SharedMeshes). El minimapa junta sus obstáculos en una malla con los mismos triángulos y colores.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const SETTLE_FRAMES: int = 1800
const NAV_TIMEOUT_MS: int = 20000
const PASS_BUDGET_MS: float = 8.0


func run() -> void:
	_check_as_built()
	_check_support()
	_check_blast_damage()
	_check_game_house_graphs()
	_check_gravity()
	_check_hanging_wall()
	_check_breach_finder()
	await _check_collapse_in_play()
	await _check_field_props()
	await _check_prop_structures()
	await _check_house_types()
	await _check_far_proxy()


func _check_as_built() -> void:
	var unstable: Array[int] = []
	var worst_ms := 0.0
	var largest := 0
	for house_seed in range(1, 31):
		var graph := StructureBuilder.from_layout(HouseGenerator.generate(house_seed))
		largest = maxi(largest, graph.element_count())
		var t0 := Time.get_ticks_usec()
		var result := graph.step()
		worst_ms = maxf(worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		if not (result["broken"] as PackedInt32Array).is_empty() or not (result["fallen"] as PackedInt32Array).is_empty():
			unstable.append(house_seed)
	check(unstable.is_empty() and worst_ms < PASS_BUDGET_MS,
		"ST-01: 30 casas intactas se sostienen (inestables %s); la pasada más cara %.2f ms con hasta %d piezas (límite %.0f ms)" % [
			unstable, worst_ms, largest, PASS_BUDGET_MS])


func _check_support() -> void:
	var layout := HouseGenerator.generate(18)
	var graph := StructureBuilder.from_layout(layout)
	var south: Array[int] = []
	for i in graph.element_count():
		if graph.names[i].begins_with("L0SP"):
			south.append(i)
	graph.remove(south[south.size() / 2])
	var one_fallen := _settle(graph)
	var whole := StructureBuilder.from_layout(layout)
	var above := 0
	for i in whole.element_count():
		if whole.levels[i] == 0 and whole.kinds[i] != StructureGraph.Kind.SLAB and whole.kinds[i] != StructureGraph.Kind.ROOF:
			whole.remove(i)
		elif whole.alive[i] == 1:
			above += 1
	var all_fallen := _settle(whole)
	check(not south.is_empty() and one_fallen == 0 and all_fallen == above and whole.alive_count() == 0,
		"ST-02: casa 18 sin un paño de la fachada sur de la planta baja: cae %d; sin ninguna pared de la planta baja: caen %d de %d (en pie %d)" % [
			one_fallen, all_fallen, above, whole.alive_count()])


## Pasadas hasta que no cambia nada; devuelve cuántos elementos cayeron.
func _settle(graph: StructureGraph) -> int:
	var fallen := 0
	for k in 100:
		var result := graph.step()
		fallen += (result["fallen"] as PackedInt32Array).size()
		if (result["broken"] as PackedInt32Array).is_empty() and (result["fallen"] as PackedInt32Array).is_empty():
			break
	return fallen


func _check_blast_damage() -> void:
	var graph := StructureBuilder.from_layout(HouseGenerator.generate(18))
	# Un paño de ladrillo de la fachada sur de al menos 1 m; las explosiones, por fuera (la fachada sur
	# está del lado de z negativo de la casa).
	var panel := -1
	for i in graph.element_count():
		if graph.names[i].begins_with("L0SP") and graph.materials[i] == StructureBuilder.BRICK and graph.boxes[i].size.x >= 1.0:
			panel = i
			break
	var box := graph.boxes[panel]
	var outward := -1.0 if box.get_center().z < 0.0 else 1.0
	var face := Vector3(box.get_center().x, 1.2, box.position.z if outward < 0.0 else box.end.z)
	graph.apply_blast(face + Vector3(0, 0, 0.65 * outward), MORTAR_82.charge_kg)
	var first_cells := (graph.last_removed.get(panel, PackedInt32Array()) as PackedInt32Array).size()
	var worst := 0.0
	for c in graph.cell_count(panel):
		worst = maxf(worst, graph.cell_damage[graph.cell_start[panel] + c])
	var destroyed := graph.apply_blast(face + Vector3(0, 0, 0.65 * outward), MORTAR_82.charge_kg)
	var second_cells := (graph.last_removed.get(panel, PackedInt32Array()) as PackedInt32Array).size()
	var small_hole := second_cells > 0 and second_cells < graph.cell_count(panel) / 2 and not destroyed.has(panel)
	# Los rectángulos cubren justo las celdas en pie (ni de más ni de menos).
	var area := 0.0
	for rect in graph.cell_rects(panel):
		area += rect.size.x * rect.size.y
	var cell := graph.cell_box(panel, 0)
	var standing := roundi(graph.integrity[panel] * graph.cell_count(panel))
	var rects_ok := absf(area - standing * cell.size.x * cell.size.y) < 0.001
	var far := graph.apply_blast(face + Vector3(0, 0, 30.0 * outward), ARTILLERY.charge_kg)
	var far_clean := far.is_empty() and graph.last_removed.is_empty()
	# Artillería pegada a otro sitio de la fachada.
	var other := StructureBuilder.from_layout(HouseGenerator.generate(18))
	var hit := face + Vector3(0, 0, 0.2 * outward)
	var broken := other.apply_blast(hit, ARTILLERY.charge_kg)
	var radius := 0.0
	for i: int in other.last_removed:
		for c: int in other.last_removed[i]:
			var cb := other.cell_box(i, c)
			radius = maxf(radius, Vector2(cb.get_center().x - hit.x, cb.get_center().y - hit.y).length())
	check(first_cells == 0 and worst > 0.5 and small_hole and rects_ok and far_clean and broken.size() >= 1 and radius > 1.0,
		"ST-03: mortero de 82 mm a 0,65 m: el primero arranca %d celdas (daño máx. %.2f), el segundo %d de %d sin romper el paño %s; rectángulos = celdas en pie %s; artillería a 30 m no toca nada %s; artillería pegada rompe %d piezas enteras y arranca celdas hasta %.2f m" % [
			first_cells, worst, second_cells, graph.cell_count(panel), small_hole, rects_ok, far_clean, broken.size(), radius])


func _check_collapse_in_play() -> void:
	MapLab.pending_map = MapLab.destruction_lab_map()
	MapLab.pending_structures = MapLab.destruction_lab_houses()
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var service := lab.structures
	var house := _lab_house(service, 1)
	var total := house.graph.element_count()
	var box := AABB()
	for i in total:
		box = house.graph.world_box(i) if i == 0 else box.merge(house.graph.world_box(i))
	var front := house.global_transform * Vector3(box.get_center().x, 1.2, box.end.z + 0.2)
	var rebakes := lab.nav_rebakes
	var destroyed := 0
	for k in 3:
		var before := house.graph.alive_count()
		lab.explosions.detonate(ARTILLERY, front + Vector3(-2.5 + k * 3.0, 0, 0))
		# JUG-304: la rotura se reparte en pasos; aquí se termina ya para contar lo que rompió la explosión.
		service.finish_blasts()
		destroyed += before - house.graph.alive_count()
	var peak_bodies := 0
	var frames := 0
	while frames < SETTLE_FRAMES:
		await tree.physics_frame
		frames += 1
		peak_bodies = maxi(peak_bodies, service.active_debris())
		if service.is_settled() and frames > 30:
			break
	var standing := house.graph.alive_count()
	var fell := total - standing - destroyed
	var deadline := Time.get_ticks_msec() + NAV_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline and (lab.nav_rebakes == rebakes or lab.navigation_region.is_baking()):
		await tree.physics_frame
	var settled := service.is_settled()
	check(destroyed > 0 and fell > 0 and peak_bodies > 0 and settled and service.rubble_count() > 0
			and standing > total / 2 and lab.nav_rebakes > rebakes,
		"ST-04: tres de artillería: rompen %d piezas, caen %d (hasta %d cuerpos a la vez), asentado en %d pasos %s con %d escombros estáticos; en pie %d de %d; navegación rehorneada %s; solucionador %.2f ms/pasada" % [
			destroyed, fell, peak_bodies, frames, settled, service.rubble_count(), standing, total, lab.nav_rebakes > rebakes,
			service.solver_usec / 1000.0 / maxf(service.solver_passes, 1)])
	await _check_grenade_and_fragments(lab)
	await _check_fragment_collisions(lab)
	await _check_game_houses(lab)
	await _check_roof_and_props(lab)
	await _check_nothing_floats(lab)
	await _check_window_decor(lab)
	await _check_crush(lab)
	await _check_evasion(lab)
	await _check_breach_portal(lab)
	await _check_rubble_cover(lab)
	await _check_reroute(lab)
	await h.dispose()


func _check_grenade_and_fragments(lab: MapLab) -> void:
	var service := lab.structures
	var house := _lab_house(service, 0)
	var box := AABB()
	for i in house.graph.element_count():
		box = house.graph.world_box(i) if i == 0 else box.merge(house.graph.world_box(i))
	var front := house.global_transform * Vector3(box.get_center().x, 0.0, box.end.z + 0.5)
	var marks := lab.craters.surface_mark_count()
	var cells_before := _standing_cells(house.graph)
	lab.explosions.detonate(GRENADE, lab.map.on_ground(front))
	await tree.physics_frame
	var untouched := _standing_cells(house.graph) == cells_before
	var marked := lab.craters.surface_mark_count() > marks
	# Mortero de 82 mm a 0,6 m (dos veces, para que arranque celdas) y artillería pegada, en la otra
	# fachada: lo lejos que caen los fragmentos de cada uno.
	var side := house.global_transform * Vector3(box.position.x - 0.6, 1.2, box.get_center().z)
	var first := service.fragments.fragment_count()
	lab.explosions.detonate(MORTAR_82, side)
	lab.explosions.detonate(MORTAR_82, side)
	service.finish_blasts()
	await _land(service)
	var mortar_far := service.fragments.farthest_from(side, first)
	var mortar_count := service.fragments.fragment_count() - first
	var direct := house.global_transform * Vector3(box.get_center().x, 1.2, box.end.z + 0.15)
	first = service.fragments.fragment_count()
	lab.explosions.detonate(ARTILLERY, direct)
	service.finish_blasts()
	var highest := -INF
	for frame in 30:
		await tree.physics_frame
		highest = maxf(highest, service.fragments.highest_since(first))
	await _land(service)
	var artillery_far := service.fragments.farthest_from(direct, first)
	var artillery_count := service.fragments.fragment_count() - first
	check(untouched and marked and mortar_count > 0 and artillery_count > mortar_count and artillery_far > 12.0
			and artillery_far > mortar_far * 1.5 and highest > direct.y + 3.0,
		"ST-05: granada junto a la pared: no arranca celdas %s y deja marca %s; mortero de 82 mm a 0,6 m: %d fragmentos, el más lejano a %.1f m; artillería de lleno: %d fragmentos, suben hasta %.1f m sobre la explosión y el más lejano cae a %.1f m" % [
			untouched, marked, mortar_count, mortar_far, artillery_count, highest - direct.y, artillery_far])


func _standing_cells(graph: StructureGraph) -> int:
	var total := 0
	for value in graph.cells:
		total += value
	return total


func _land(service: StructureService) -> void:
	for frame in 600:
		await tree.physics_frame
		if service.fragments.flying_count() == 0:
			return


func _check_fragment_collisions(lab: MapLab) -> void:
	var service := lab.structures
	var field := service.fragments
	var house := _lab_house(service, 2)
	var box := AABB()
	for i in house.graph.element_count():
		if house.graph.alive[i] == 1:
			box = house.graph.boxes[i] if box.size == Vector3.ZERO else box.merge(house.graph.boxes[i])
	var roof_top := house.global_transform * Vector3(box.get_center().x, box.end.y, box.get_center().z)
	var on_roof := field.fragment_count()
	field.spawn(roof_top + Vector3.UP * 4.0, Vector3.DOWN * 2.0, 0.1, Color.WHITE)
	# Un soldado en pie (con colisión: los abatidos por la artillería de ST-05 no la tienen) y el más
	# quieto (los demás pueden ir a rescatar al herido).
	var soldier: Soldier = null
	for unit in lab.player_units:
		if is_instance_valid(unit) and not unit.health.is_dead() and (unit.collision_layer & FragmentField.SOLDIER_LAYER) != 0:
			if soldier == null or unit.velocity.length() < soldier.velocity.length():
				soldier = unit
	var bounces := field.soldier_bounces
	var on_soldier := field.fragment_count()
	field.spawn(soldier.global_position + Vector3.UP * 2.6, Vector3.DOWN * 3.0, 0.1, Color.WHITE)
	for frame in 180:
		await tree.physics_frame
		if field.flying_count() == 0:
			break
	var roof_y := field.position_of(on_roof).y
	var stays_on_roof := absf(roof_y - roof_top.y) < 0.3
	var bounced := field.soldier_bounces > bounces
	var soldier_fragment := field.position_of(on_soldier)
	var on_ground := absf(soldier_fragment.y - lab.map.height_at(soldier_fragment)) < 0.3
	# Se vuela el tejado bajo el primero: vuelve a caer.
	lab.structures.blast(roof_top + Vector3.UP * 0.2, ARTILLERY.charge_kg)
	for frame in 600:
		await tree.physics_frame
		if field.flying_count() == 0 and service.is_settled():
			break
	var fell := field.position_of(on_roof).y < roof_y - 1.0
	check(stays_on_roof and bounced and on_ground and fell,
		"ST-06: cascote sobre el tejado: queda a %.2f m del techo (%.2f) %s; sobre un soldado (%s): rebota %s y termina en el suelo %s (%s); al volar el tejado vuelve a caer (a %.2f m) %s" % [
			roof_y, roof_top.y, stays_on_roof, soldier.global_position, bounced, on_ground, soldier_fragment, field.position_of(on_roof).y, fell])


## Casa del laboratorio número `index` (las del grafo provisional; las casas del juego van aparte).
func _lab_house(service: StructureService, index: int) -> DestructibleStructure:
	var lab_houses: Array[DestructibleStructure] = []
	for structure in service.structures:
		if structure.building == null:
			lab_houses.append(structure)
	return lab_houses[index]


func _check_game_house_graphs() -> void:
	var unstable: Array[String] = []
	var largest := 0
	for damage in HouseDamage.STATES:
		for floors in [1, 2]:
			for house_seed in 20:
				var graph := StructureBuilder.from_layout(MapObjectBuilder.house_layout(house_seed, "ua", floors, damage))
				largest = maxi(largest, graph.element_count())
				var result := graph.step()
				if not (result["broken"] as PackedInt32Array).is_empty() or not (result["fallen"] as PackedInt32Array).is_empty():
					unstable.append("%s/%d/%d" % [damage, floors, house_seed])
	# JUG-111: sin casas en ruinas, 80 casas (intactas y dañadas, de 1 y 2 plantas, 20 semillas).
	check(unstable.is_empty(), "ST-07: %d casas del juego intactas se sostienen (inestables %s; hasta %d piezas)" % [
		HouseDamage.STATES.size() * 40, unstable, largest])


func _check_game_houses(lab: MapLab) -> void:
	var service := lab.structures
	var houses: Array[DestructibleStructure] = []
	for structure in service.structures:
		if structure.building != null:
			houses.append(structure)
	var two := houses[0]
	var asleep := two.dormant_count() == two.graph.element_count() and two.host_count() > 0
	var own_bodies := 0
	for body in two.bodies:
		own_bodies += 1 if body != null else 0
	var box := AABB()
	for i in two.graph.element_count():
		box = two.graph.world_box(i) if i == 0 else box.merge(two.graph.world_box(i))
	var front := two.global_transform * Vector3(box.get_center().x, 0.0, box.end.z + 0.4)
	var hosts_before := two.host_count()
	lab.explosions.detonate(GRENADE, lab.map.on_ground(front))
	await tree.physics_frame
	var grenade_quiet := two.host_count() == hosts_before and two.dormant_count() == two.graph.element_count()
	# Mortero de 82 mm dos veces junto a la planta baja.
	var wall_point := front + Vector3(0, 1.3, 0)
	lab.explosions.detonate(MORTAR_82, wall_point)
	lab.explosions.detonate(MORTAR_82, wall_point)
	service.finish_blasts()
	await tree.physics_frame
	var woken := two.graph.element_count() - two.dormant_count()
	var hosts_removed := hosts_before - two.host_count()
	var house_material := false
	var in_level := false
	var hole := false
	for i in two.graph.element_count():
		if two.bodies[i] == null:
			continue
		# JUG-109: la pieza usa el mismo material de la casa (sin copias).
		var material := two.meshes[i].material_override
		house_material = house_material or (material != null and material == two._element_materials[i])
		in_level = in_level or (two.building._level_bodies.get(two.graph.levels[i], []) as Array).has(two.bodies[i])
		hole = hole or two.graph.integrity[i] < 0.999
	# Artillería contra el tejado de la casa de una planta.
	var flat := houses[1]
	var had_roof := flat.building.roof_body() != null
	var top := flat.global_transform * Vector3(0.0, flat.building.top_level() * HouseGenerator.FLOOR_HEIGHT + 3.4, 0.0)
	lab.explosions.detonate(ARTILLERY, top)
	service.finish_blasts()
	await tree.physics_frame
	var roof_gone := flat.building.roof_body() == null
	var parts := 0
	for part: Variant in flat.building._roof_parts:
		parts += 1 if is_instance_valid(part) else 0
	flat.building.set_roof_hidden(true)
	var hidden_ok := true
	for part: Variant in flat.building._roof_parts:
		if is_instance_valid(part):
			for child in (part as Node).get_children():
				if child is MeshInstance3D and (child as MeshInstance3D).visible:
					hidden_ok = false
	flat.building.set_roof_hidden(false)
	var trims_hidden := 0
	var trims := two.building.get_node_or_null("Trims")
	if trims != null:
		for node in trims.find_children("*", "GeometryInstance3D", true, false):
			trims_hidden += 0 if (node as Node3D).visible else 1
	for frame in 600:
		await tree.physics_frame
		if service.is_settled():
			break
	check(houses.size() == 3 and asleep and own_bodies == 0 and grenade_quiet and woken > 0 and hosts_removed > 0 and house_material
			and in_level and hole and had_roof and roof_gone and parts > 0 and hidden_ok,
		"ST-08: %d casas del juego; empiezan dormidas %s (%d cuerpos de la casa, %d propios); la granada no despierta nada %s; dos de 82 mm: %d piezas despiertas, %d cuerpos de la casa quitados, material de la casa %s, en su planta %s, agujero %s; artillería al tejado: tenía techo %s, quitado %s, %d trozos que se ocultan con él %s; molduras ocultas %d" % [
			houses.size(), asleep, hosts_before, own_bodies, grenade_quiet, woken, hosts_removed, house_material, in_level, hole,
			had_roof, roof_gone, parts, hidden_ok, trims_hidden])


func _check_roof_and_props(lab: MapLab) -> void:
	var service := lab.structures
	var houses: Array[DestructibleStructure] = []
	for structure in service.structures:
		if structure.building != null:
			houses.append(structure)
	# Tejado inclinado de la casa de una planta (ya alcanzado por la artillería en ST-08).
	var veranda := houses[1]
	var graph := veranda.graph
	var tilted_alive := 0
	var tilted_bodies := 0
	var clipped := 0
	var tile_material := 0
	var rafters_visible := 0
	for i in graph.element_count():
		if graph.kinds[i] != StructureGraph.Kind.ROOF or graph.oriented[i] == 0 or graph.alive[i] == 0:
			continue
		tilted_alive += 1
		var body := veranda.bodies[i]
		if body == null:
			continue
		if absf(body.global_transform.basis.y.normalized().dot(Vector3.UP)) < 0.995:
			tilted_bodies += 1
		if graph.materials[i] == StructureBuilder.BEAM:
			rafters_visible += 1 if veranda.meshes[i].visible else 0
		elif not graph.polygons[i].is_empty():
			clipped += 1
			tile_material += 1 if veranda._element_materials[i] != null and veranda.meshes[i].material_override == veranda._element_materials[i] else 0
	# Mueble junto a una explosión (casa de dos plantas, planta baja).
	var props := service.props_of(houses[0])
	var furniture := -1
	for k in props.props.size():
		var prop: Dictionary = props.props[k]
		if prop["kind"] == "furniture" and prop["body"] != null and is_instance_valid(prop["body"]) and (prop["box"] as AABB).position.y < 0.5:
			furniture = k
			break
	var hit_before := props.broken_count + props.launched_count
	if furniture >= 0:
		var box: AABB = props.props[furniture]["box"]
		lab.explosions.detonate(MORTAR_82, houses[0].global_transform * (box.get_center() + Vector3(0.0, 0.3, 0.0)))
		service.finish_blasts()
		await tree.physics_frame
	var furniture_hit := props.broken_count + props.launched_count > hit_before and furniture >= 0 and props.props[furniture]["body"] == null
	# Puerta junto a un mortero (la casa dañada).
	var door_props := service.props_of(houses[2])
	var door_id := ""
	var door_box := AABB()
	for door in door_props.doors:
		if door["portal_id"] != "":
			door_id = door["portal_id"]
			door_box = door["box"]
			break
	var debris_before := service.active_debris()
	var torn := false
	if not door_id.is_empty():
		var normal := houses[2].building.portal(door_id).normal
		lab.explosions.detonate(MORTAR_82, houses[2].global_transform * door_box.get_center() + normal * 1.6)
		service.finish_blasts()
		await tree.physics_frame
		torn = houses[2].building.door_state(door_id) == Building.DoorState.BROKEN and door_props.torn_doors > 0
	var leaf_falls := service.active_debris() > debris_before or door_props.broken_count > 0
	# Mueble de la planta alta cuyo forjado desaparece (se quitan las piezas en que se apoya).
	var upper := -1
	for k in props.props.size():
		var prop: Dictionary = props.props[k]
		if prop["body"] != null and is_instance_valid(prop["body"]) and not (prop["supports"] as PackedInt32Array).is_empty() and prop["kind"] == "furniture":
			upper = k
			break
	var fallen_before := props.fallen_count
	if upper >= 0:
		var supports: PackedInt32Array = props.props[upper]["supports"]
		for i in supports:
			houses[0].graph.remove(i)
		houses[0].elements_gone.emit(supports)
	var upper_falls := upper >= 0 and props.fallen_count > fallen_before and props.props[upper]["body"] == null
	for frame in 600:
		await tree.physics_frame
		if service.is_settled():
			break
	check(tilted_alive > 0 and tilted_bodies > 0 and clipped > 0 and tile_material > 0 and rafters_visible > 0 and furniture_hit
			and torn and leaf_falls and upper_falls,
		"ST-09: tejado inclinado tras la artillería: %d faldones y cabios girados en pie (%d con cuerpo inclinado), %d paneles recortados (%d con el material de teja), %d cabios de madera a la vista; mueble junto al mortero roto o despedido %s; puerta %s arrancada %s, hoja cae %s; mueble de arriba cae sin su forjado %s (muebles %d en pie de %d)" % [
			tilted_alive, tilted_bodies, clipped, tile_material, rafters_visible, furniture_hit, door_id, torn, leaf_falls, upper_falls,
			props.standing_count(), props.props.size()])


func _check_nothing_floats(lab: MapLab) -> void:
	var service := lab.structures
	# La pieza de tejado en pie más alta de las casas del laboratorio (las del grafo provisional).
	var house: DestructibleStructure = null
	var roof := -1
	var best := -INF
	for structure in service.structures:
		if structure.building != null:
			continue
		for i in structure.graph.element_count():
			if structure.graph.kinds[i] != StructureGraph.Kind.ROOF or structure.bodies[i] == null:
				continue
			var box := structure.graph.world_box(i)
			if box.size.x < 1.5 or box.size.z < 1.5:
				continue
			var top := (structure.global_transform * box).end.y
			if top > best:
				best = top
				house = structure
				roof = i
	if house == null:
		check(false, "ST-10: no queda ninguna pieza de tejado en pie para la prueba")
		return
	var top_center := house.global_transform * house.graph.world_box(roof).get_center()
	var drop := Vector3(top_center.x, best + 0.6, top_center.z)
	service._blast_chunks = 0
	var rubble_before := service.rubble_count()
	service._spawn_chunk(Transform3D(Basis.IDENTITY, drop), Vector3(0.3, 0.3, 0.3), DebrisLook.plain(Color.GRAY), 20.0)
	var fragment := service.fragments._next
	service.fragments.spawn(drop + Vector3(0.4, 0.0, 0.0), Vector3.ZERO, 0.1, Color.GRAY)
	for frame in 600:
		await tree.physics_frame
		if service.is_settled() and service.rubble_count() > rubble_before and service.fragments._moving[fragment] == 0:
			break
	# JUG-312: el que cayó aquí; otro lejano se puede posar después.
	var rubble: StaticBody3D = null
	for body in service._rubble:
		if is_instance_valid(body) and service.rubble_count() > rubble_before and Vector2(body.global_position.x - drop.x, body.global_position.z - drop.z).length() < 1.0 and body.global_position.y > best - 0.5:
			rubble = body
	var rested := rubble != null and absf(rubble.global_position.y - (best + 0.15)) < 0.2
	var fragment_rested := service.fragments._moving[fragment] == 0 and service.fragments.position_of(fragment).y > best - 0.1
	# El tejado desaparece (como si cayera o se rompiera).
	var revived_before := service.revived_rubble
	house.graph.remove(roof)
	house._drop_body(roof)
	house.elements_gone.emit(PackedInt32Array([roof]))
	for frame in 30:
		await tree.physics_frame
	var revived := service.revived_rubble > revived_before
	var fragment_falls := service.fragments._moving[fragment] == 1 or service.fragments.position_of(fragment).y < best - 0.3
	for frame in 900:
		await tree.physics_frame
		if service.is_settled():
			break
	var lowest := INF
	for body in service._rubble:
		if is_instance_valid(body) and Vector2(body.global_position.x - drop.x, body.global_position.z - drop.z).length() < 1.5:
			lowest = minf(lowest, body.global_position.y)
	var landed_low := lowest < best - 0.5
	var fragment_low := service.fragments.position_of(fragment).y < best - 0.5
	check(rested and fragment_rested and revived and fragment_falls and landed_low and fragment_low,
		"ST-10: escombro quieto sobre el tejado (y %.2f) %s y cascote %s; sin el tejado: el escombro vuelve a caer %s y queda abajo %s (y %.2f); el cascote cae %s y queda abajo %s (y %.2f)" % [
			best, rested, fragment_rested, revived, landed_low, lowest, fragment_falls, fragment_low, service.fragments.position_of(fragment).y])


func _check_gravity() -> void:
	var graph := StructureBuilder.from_layout(MapObjectBuilder.house_layout(4, "ua", 2, ""))
	# Paño de la planta baja apoyado en el suelo, de al menos 1,5 x 2 m.
	var panel := -1
	for i in graph.element_count():
		var box := graph.boxes[i]
		if graph.kinds[i] == StructureGraph.Kind.WALL and graph.grounded[i] == 1 and graph.cell_nu[i] >= 6 and graph.cell_nv[i] >= 8:
			panel = i
			break
	if panel < 0:
		check(false, "ST-11: no hay paño de pared para la prueba")
		return
	var nu := graph.cell_nu[panel]
	var nv := graph.cell_nv[panel]
	# (a) Anillo alrededor de un bloque de 2 x 3 celdas en el centro.
	var cu := nu / 2 - 1
	var cv := nv / 2 - 1
	var ring := PackedInt32Array()
	for v in range(cv - 1, cv + 4):
		for u in range(cu - 1, cu + 3):
			if v == cv - 1 or v == cv + 3 or u == cu - 1 or u == cu + 2:
				ring.append(v * nu + u)
	graph.remove_cells(panel, ring)
	var groups: Array = graph.last_detached.get(panel, [])
	var block_falls := groups.size() == 1 and (groups[0] as PackedInt32Array).size() == 6 and not graph.cell_alive(panel, cv * nu + cu)
	# (b) Sin la fila de abajo, ya no se apoya en el suelo.
	var bottom := PackedInt32Array()
	for u in nu:
		bottom.append(u)
	graph.remove_cells(panel, bottom)
	var off_ground := graph.grounded[panel] == 0
	# (c) Una unión de lado con sus celdas de contacto arrancadas se rompe.
	var side_link := -1
	for link in graph.links_of(panel):
		var list: PackedInt32Array = graph.link_cells_a[link] if graph.link_a[link] == panel else graph.link_cells_b[link]
		if graph.link_broken[link] == 0 and graph.link_axis[link] != 1 and not list.is_empty():
			side_link = link
			break
	var link_breaks := false
	if side_link >= 0:
		var list: PackedInt32Array = graph.link_cells_a[side_link] if graph.link_a[side_link] == panel else graph.link_cells_b[side_link]
		graph.remove_cells(panel, list)
		link_breaks = graph.link_broken[side_link] == 1
	# (d) Todas las demás celdas de contacto fuera: el paño cae en la siguiente pasada.
	for link in graph.links_of(panel):
		var list: PackedInt32Array = graph.link_cells_a[link] if graph.link_a[link] == panel else graph.link_cells_b[link]
		if graph.link_broken[link] == 0:
			graph.remove_cells(panel, list)
	var falls := false
	if graph.alive[panel] == 1:
		for k in 5:
			var result := graph.step()
			if (result["fallen"] as PackedInt32Array).has(panel):
				falls = true
				break
	else:
		falls = true
	check(block_falls and off_ground and link_breaks and falls,
		"ST-11: paño %s (%dx%d celdas): bloque rodeado se suelta entero %s (%s); sin la fila de abajo deja el suelo %s; unión de lado sin sus celdas se rompe %s; sin ninguna celda de contacto cae %s" % [
			graph.names[panel], nu, nv, block_falls, groups.map(func(g: PackedInt32Array) -> int: return g.size()), off_ground, link_breaks, falls])


func _check_window_decor(lab: MapLab) -> void:
	var service := lab.structures
	var house: DestructibleStructure = null
	for structure in service.structures:
		if structure.building != null and structure.building.get_node_or_null("Trims") != null and structure.decor_standing() > 10:
			house = structure
			break
	if house == null:
		check(false, "ST-12: ninguna casa del juego con molduras en pie")
		return
	# Una moldura de ventana en pie (de las que caen) y las piezas que la sostienen.
	var target := -1
	for k in house._decor.size():
		if house._decor[k] != null and house._decor_falls[k] == 1 and house._decor_cells[k].size() >= 4:
			target = k
			break
	if target < 0:
		check(false, "ST-12: ninguna moldura con piezas que la sostengan")
		return
	var standing_before := house.decor_standing()
	var trim := house._decor[target]
	var supports := PackedInt32Array()
	var pairs := house._decor_cells[target]
	for n in range(0, pairs.size(), 2):
		if not supports.has(pairs[n]):
			supports.append(pairs[n])
	var debris_before := service.active_debris()
	for i in supports:
		house._wake(i)
		house.graph.remove(i)
		house._drop_body(i)
	house.elements_gone.emit(supports)
	house._check_decor()
	await tree.physics_frame
	await tree.physics_frame
	var fell := house._decor[target] == null and is_instance_valid(trim) and trim.get_parent() is RigidBody3D
	var group := house.decor_standing()
	var others_stay := group > 0 and standing_before - group < 12
	var bodies := service.active_debris() > debris_before
	var start_y := trim.global_position.y if is_instance_valid(trim) else 0.0
	# (antes de que se quede quieto y pase a escombro: SETTLE_SECONDS)
	for frame in 50:
		await tree.physics_frame
	var dropped := is_instance_valid(trim) and trim.global_position.y < start_y - 0.3
	check(fell and others_stay and bodies and dropped,
		"ST-12: sin las %d piezas de pared de su ventana, la moldura cae en un cuerpo rígido %s (baja %s: %.2f -> %.2f); adornos en pie %d de %d (los demás siguen %s)" % [
			supports.size(), fell, dropped, start_y, trim.global_position.y if is_instance_valid(trim) else 0.0, group, standing_before, others_stay])


func _check_hanging_wall() -> void:
	var graph := StructureBuilder.from_layout(MapObjectBuilder.house_layout(4, "ua", 2, ""))
	# Pared con un techo o forjado encima (unión vertical) que pese más de lo que aguanta colgada.
	var wall := -1
	var above := -1
	for i in graph.element_count():
		if graph.kinds[i] != StructureGraph.Kind.WALL or graph.cell_nv[i] < 8 or graph.cell_nu[i] < 4:
			continue
		for link in graph.links_of(i):
			var o := graph.other(link, i)
			if graph.link_axis[link] == 1 and graph.centers[o].y > graph.centers[i].y 					and (graph.kinds[o] == StructureGraph.Kind.ROOF or graph.kinds[o] == StructureGraph.Kind.SLAB):
				wall = i
				above = o
				break
		if wall >= 0:
			break
	if wall < 0:
		check(false, "ST-13: ninguna pared con techo o forjado encima")
		return
	var nu := graph.cell_nu[wall]
	# Sin las dos filas de abajo y sin las celdas que tocan a los vecinos de lado o de abajo.
	var cut := PackedInt32Array()
	for v in 2:
		for u in nu:
			cut.append(v * nu + u)
	for link in graph.links_of(wall):
		var o := graph.other(link, wall)
		if graph.link_axis[link] == 1 and graph.centers[o].y > graph.centers[wall].y:
			continue
		var list: PackedInt32Array = graph.link_cells_a[link] if graph.link_a[link] == wall else graph.link_cells_b[link]
		cut.append_array(list)
	graph.remove_cells(wall, cut)
	var cells_above_before := 0
	var overhead := PackedInt32Array()
	for link in graph.links_of(wall):
		var o := graph.other(link, wall)
		if graph.link_axis[link] == 1 and graph.centers[o].y > graph.centers[wall].y:
			overhead.append(o)
	for o in overhead:
		for c in graph.cell_count(o):
			cells_above_before += graph.cells[graph.cell_start[o] + c]
	var torn := 0
	var fell := graph.alive[wall] == 0
	for k in 6:
		var result := graph.step()
		torn += (result["torn"] as PackedInt32Array).size()
		if graph.alive[wall] == 0:
			fell = true
			break
	var cells_above := 0
	for o in overhead:
		for c in graph.cell_count(o):
			cells_above += graph.cells[graph.cell_start[o] + c] if graph.alive[o] == 1 else 0
	check(fell and torn > 0 and cells_above < cells_above_before,
		"ST-13: pared %s colgada de %s (%s): cae %s; techo quebrado %d veces (celdas en pie de las %d piezas de encima: %d -> %d)" % [
			graph.names[wall], graph.names[above], StructureGraph.Kind.keys()[graph.kinds[above]], fell, torn,
			overhead.size(), cells_above_before, cells_above])


func _drop_on(service: StructureService, soldier: Soldier, mass: float, size: float, height: float = 3.0) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = "Debris"
	body.mass = mass
	body.collision_layer = StructureService.DEBRIS_LAYER
	body.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * size
	shape.shape = box
	body.add_child(shape)
	service._add_debris(body, Transform3D(Basis.IDENTITY, soldier.global_position + Vector3.UP * height), [[Transform3D.IDENTITY, box.size]], Color.GRAY, true)
	return body


## Soldados nuevos y sanos en campo abierto (lejos de las casas y de lo que hayan roto otras pruebas).
func _fresh_soldiers(lab: MapLab, count: int, z: float) -> Array[Soldier]:
	var out: Array[Soldier] = []
	for i in count:
		var soldier := lab.spawn_soldier(Lab.FACTION_ID, Vector3(-12.0 + 7.0 * i, 0.0, z))
		if soldier != null:
			out.append(soldier)
	return out


func _check_crush(lab: MapLab) -> void:
	var service := lab.structures
	var fresh := _fresh_soldiers(lab, 2, 12.0)
	if fresh.size() < 2:
		check(false, "ST-14: no se pudieron poner dos soldados en campo abierto")
		return
	for frame in 30:
		await tree.physics_frame
	var heavy_target := fresh[0]
	var light_target := fresh[1]
	lab.debris_evasion.enabled = false
	var heavy_before := heavy_target.health.current
	var light_before := light_target.health.current
	var hits_before := service.crush_hits
	_drop_on(service, heavy_target, 40.0, 0.5)
	_drop_on(service, light_target, 2.0, 0.2)
	for frame in 90:
		await tree.physics_frame
	var heavy_hurt := heavy_target.health.current < heavy_before
	var light_safe := is_equal_approx(light_target.health.current, light_before)
	var once := service.crush_hits - hits_before == 1
	lab.debris_evasion.enabled = true
	check(heavy_hurt and light_safe and once and service.damage != null,
		"ST-14: 40 kg desde 3 m: salud %.0f -> %.0f (%s) %s; 2 kg: %.0f -> %.0f %s; golpes que hieren %d (uno: %s)" % [
			heavy_before, heavy_target.health.current, HealthComponent.State.keys()[heavy_target.health.state], heavy_hurt,
			light_before, light_target.health.current, light_safe, service.crush_hits - hits_before, once])


func _check_evasion(lab: MapLab) -> void:
	var service := lab.structures
	var evasion := lab.debris_evasion
	var fresh := _fresh_soldiers(lab, 2, 20.0)
	if fresh.size() < 2:
		check(false, "ST-15: no se pudieron poner dos soldados en campo abierto")
		return
	var free := fresh[0]
	var ordered := fresh[1]
	for frame in 30:
		await tree.physics_frame
	# El que tiene orden: una orden del jugador de moverse lejos, en curso.
	var far := ordered.global_position + Vector3(0.0, 0.0, 25.0)
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, ordered.faction_id, [ordered.entity_id] as Array[String], far)
	lab.dispatcher.submit(order)
	await tree.physics_frame
	var free_start := free.global_position
	var health_before := free.health.current
	var count_before := evasion.evade_count
	_drop_on(service, free, 300.0, 1.0, 9.0)
	_drop_on(service, ordered, 300.0, 1.0, 9.0)
	for frame in 120:
		await tree.physics_frame
	var moved := GroundMath.flat_distance(free.global_position, free_start)
	var safe := is_equal_approx(free.health.current, health_before)
	var free_evaded := evasion.evade_target.has(free.entity_id)
	var ordered_obeyed := not evasion.evade_target.has(ordered.entity_id)
	check(free_evaded and moved > 1.0 and safe and ordered_obeyed,
		"ST-15: sin orden se aparta %s (%.1f m, salud %.0f -> %.0f); con orden del jugador sigue su orden %s; apartados %d" % [
			free_evaded, moved, health_before, free.health.current, ordered_obeyed, evasion.evade_count - count_before])


## Un tramo de pared de la planta baja de al menos 1,2 m de largo y 2,4 m de alto (sin girar); -1 si no hay.
static func _ground_wall(graph: StructureGraph) -> int:
	for i in graph.element_count():
		var box := graph.boxes[i]
		if graph.kinds[i] == StructureGraph.Kind.WALL and graph.oriented[i] == 0 and graph.levels[i] == 0 				and graph.alive[i] == 1 and box.size.y >= 2.4 and maxf(box.size.x, box.size.z) >= 1.2 				and graph.cell_v[i] == 1:
			return i
	return -1


## Celdas de la pared `i` en un rectángulo de `width` x `height` m desde `low` m sobre su pie, centrado.
static func _hole_cells(graph: StructureGraph, i: int, width: float, low: float, height: float) -> PackedInt32Array:
	var box := graph.boxes[i]
	var along := graph.cell_u[i]
	var middle := box.get_center()[along]
	var list := PackedInt32Array()
	for c in graph.cell_nu[i] * graph.cell_nv[i]:
		var cell := graph.cell_box(i, c)
		var center := cell.get_center()
		if absf(center[along] - middle) < width * 0.5 and center.y > box.position.y + low and center.y < box.position.y + low + height:
			list.append(c)
	return list


func _check_breach_finder() -> void:
	var phantom := 0
	for k in 8:
		var graph := StructureBuilder.from_layout(MapObjectBuilder.house_layout(k + 1, "ua", 1 + k % 2, ""))
		phantom += BreachFinder.breaches(graph).size()
	var graph := StructureBuilder.from_layout(MapObjectBuilder.house_layout(4, "ua", 2, ""))
	var wall := _ground_wall(graph)
	if wall < 0:
		check(false, "ST-16: ningún tramo de pared baja de 1,2 m")
		return
	graph.remove_cells(wall, _hole_cells(graph, wall, 1.0, 0.0, 2.0))
	var door := BreachFinder.breaches(graph)
	var graph2 := StructureBuilder.from_layout(MapObjectBuilder.house_layout(4, "ua", 2, ""))
	graph2.remove_cells(wall, _hole_cells(graph2, wall, 1.0, 1.0, 1.0))
	var window := BreachFinder.breaches(graph2)
	var width := float(door[0]["width"]) if door.size() == 1 else 0.0
	check(phantom == 0 and door.size() == 1 and absf(width - 1.0) < 0.3 and window.is_empty(),
		"ST-16: casas intactas: %d brechas (0); hueco de 1 x 2 m al pie: %d brecha(s) de %.2f m; hueco a media altura: %d" % [
			phantom, door.size(), width, window.size()])


func _check_breach_portal(lab: MapLab) -> void:
	var service := lab.structures
	var house: DestructibleStructure = null
	var wall := -1
	for structure in service.structures:
		if structure.building == null:
			continue
		var i := _ground_wall(structure.graph)
		# Una pared de fuera (con el exterior a un lado) y sin tocar.
		if i >= 0 and structure.graph.cell_total[i] == structure.graph.cell_nu[i] * structure.graph.cell_nv[i]:
			var box := structure.graph.boxes[i]
			var thin := 0 if box.size.x < box.size.z else 2
			var normal := Vector3.ZERO
			normal[thin] = 1.0
			var a := structure.building._room_at_local(box.get_center() + normal * 0.6)
			var b := structure.building._room_at_local(box.get_center() - normal * 0.6)
			if (a == Building.OUTSIDE) != (b == Building.OUTSIDE):
				house = structure
				wall = i
				break
	if house == null:
		check(false, "ST-17: ninguna casa del juego con un tramo de pared exterior intacto de 1,2 m")
		return
	var portals_before := house.building.portal_ids().size()
	var surfaces_before := lab.cover.surfaces().size()
	var cells := _hole_cells(house.graph, wall, 1.0, 0.0, 2.0)
	house.graph.remove_cells(wall, cells)
	house._wake(wall)
	house._rebuild(wall)
	house.cells_removed.emit(wall, cells, house.global_transform * house.graph.boxes[wall].get_center(), 0.0)
	await tree.physics_frame
	await tree.physics_frame
	var breach := ""
	for portal_id in house.building.portal_ids():
		if portal_id.begins_with(StructureService.BREACH_PREFIX):
			breach = portal_id
	var sides: Array[String] = house.building.portal(breach).sides if not breach.is_empty() else [] as Array[String]
	var joins := sides.size() == 2 and (sides[0] == Building.OUTSIDE) != (sides[1] == Building.OUTSIDE)
	var surfaces_mid := lab.cover.surfaces().size()
	var owner := "%s/%s" % [house.structure_id, house.graph.names[wall]]
	var wall_faces := 0
	for face in lab.cover.surfaces():
		if str(face["owner_id"]) == owner:
			wall_faces += 1
	# Cae la pared entera: sus superficies se van.
	house.graph.remove(wall)
	house._drop_body(wall)
	house.elements_gone.emit(PackedInt32Array([wall]))
	for frame in CoverService.MAINTENANCE_INTERVAL_TICKS + 2:
		await tree.physics_frame
	var left := 0
	for face in lab.cover.surfaces():
		if str(face["owner_id"]) == owner:
			left += 1
	check(not breach.is_empty() and joins and house.building.portal_ids().size() == portals_before + 1 and wall_faces > 0 and left == 0,
		"ST-17: brecha %s en %s (lados %s, une habitación y exterior %s); portales %d -> %d; superficies %d -> %d (de la pared rota %d; tras caer %d)" % [
			breach, house.name, sides, joins, portals_before, house.building.portal_ids().size(), surfaces_before, surfaces_mid,
			wall_faces, left])


func _check_rubble_cover(lab: MapLab) -> void:
	var service := lab.structures
	var spot := Vector3(20.0, 0.0, 28.0)
	spot.y = lab.map.height_at(spot)
	var body := RigidBody3D.new()
	body.name = "Debris"
	body.mass = 400.0
	body.collision_layer = StructureService.DEBRIS_LAYER
	body.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 0.9, 0.6)
	shape.shape = box
	body.add_child(shape)
	service._add_debris(body, Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.5), [[Transform3D.IDENTITY, box.size]], Color.GRAY, true)
	var frames := 0
	while frames < 600 and not service.is_settled():
		await tree.physics_frame
		frames += 1
	var rubble: StaticBody3D = null
	for candidate in service._rubble:
		if is_instance_valid(candidate) and absf(float(candidate.get_meta(&"rubble_mass", 0.0)) - 400.0) < 0.1:
			rubble = candidate
	var volume := rubble.get_node_or_null("CoverVolume") if rubble != null else null
	var faces := _faces_of(lab.cover, volume)
	var had_volume := volume != null
	if rubble != null:
		service._rubble.erase(rubble)
		service._retire(rubble)
	for frame in CoverService.MAINTENANCE_INTERVAL_TICKS + 2:
		await tree.physics_frame
	var left := _faces_of(lab.cover, volume)
	check(had_volume and faces > 0 and left == 0,
		"ST-18: escombro de 1,6 x 0,9 x 0,6 m asentado en %d pasos: cobertura %s con %d superficies; retirado, quedan %d" % [
			frames, had_volume, faces, left])


static func _faces_of(cover: CoverService, volume: Variant) -> int:
	if volume == null:
		return 0
	var count := 0
	for face in cover.surfaces():
		if is_same(face.get("volume"), volume):
			count += 1
	return count


func _check_reroute(lab: MapLab) -> void:
	var walker := lab.spawn_soldier(Lab.FACTION_ID, Vector3(-5.0, 0.0, 10.0))
	if walker == null:
		check(false, "ST-19: no se pudo poner al soldado")
		return
	for frame in 30:
		await tree.physics_frame
	var start := walker.global_position
	var goal := Vector3(-5.0, 0.0, 56.0)
	goal.y = lab.map.height_at(goal)
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, walker.faction_id, [walker.entity_id] as Array[String], goal)
	lab.dispatcher.submit(order)
	for frame in 20:
		await tree.physics_frame
	# Un muro de 8 m atravesado en su camino (como un paño de pared caído), bajo la región de navegación.
	var wall := StaticBody3D.new()
	wall.name = "TestFallenWall"
	wall.collision_layer = StructureService.WORLD_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 2.0, 0.6)
	shape.shape = box
	wall.add_child(shape)
	lab.navigation_region.add_child(wall)
	var at := Vector3(-5.0, 0.0, 48.0)
	wall.global_position = at + Vector3.UP * (lab.map.height_at(at) + 1.0)
	var rebakes := lab.nav_rebakes
	lab.structures.navigation_dirty.emit()
	var widest := 0.0
	var arrived := false
	for frame in 60 * 35:
		await tree.physics_frame
		widest = maxf(widest, absf(walker.global_position.x - start.x))
		if GroundMath.flat_distance(walker.global_position, goal) < 1.0:
			arrived = true
			break
	var rebaked := lab.nav_rebakes > rebakes
	wall.get_parent().remove_child(wall)
	wall.queue_free()
	lab.structures.navigation_dirty.emit()
	check(arrived and widest > 3.0 and rebaked,
		"ST-19: muro en el camino: navegación rehorneada %s; se aparta de la recta hasta %.1f m (rodea: > 3); llega %s (a %.1f m)" % [
			rebaked, widest, arrived, GroundMath.flat_distance(walker.global_position, goal)])


## JUG-167 (D364): vallas, portones y adornos sueltos ante las explosiones.
func _check_field_props() -> void:
	var world := Node3D.new()
	world.name = "FieldPropsWorld"
	tree.root.add_child(world)
	var ground := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(80, 1, 80)
	ground_shape.shape = ground_box
	ground_shape.position.y = -0.5
	ground.add_child(ground_shape)
	world.add_child(ground)
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world, func(_point: Vector3) -> float: return 0.0)
	var field := FieldProps.new()
	world.add_child(field)
	field.setup(null, service)
	var splinters := SplinterField.new()
	world.add_child(splinters)
	field.splinters = splinters
	var dirty := [0]
	service.navigation_dirty.connect(func() -> void: dirty[0] += 1)
	var map := MapData.new()
	map.size_m = 64
	map.heights = PackedFloat32Array()
	map.heights.resize(map.side() * map.side())
	var specs: Array = [["fence_boards", Vector3(0, 0, 0), 0.0, {}], ["fence_boards", Vector3(6, 0, 0), 0.0, {}],
		["gate_leaf_boards", Vector3(-6, 0, 0), 0.0, {"open": 0.0}], ["crate", Vector3(0, 0, -10), 0.0, {"variant": 0}],
		["tree", Vector3(10, 0, 10), 0.0, {}], ["well", Vector3(20, 0, 0), 0.0, {"variant": 0}]]
	var nodes: Array[Node3D] = []
	var registered := 0
	for spec: Array in specs:
		var item := map.add_object(spec[0], spec[1], spec[2], spec[3])
		var node := MapObjectBuilder.add(world, map, item, true, world)
		nodes.append(node)
		if field.add(node, item):
			registered += 1
	var gate := MapObjectBuilder.gate_of(nodes[2])
	await tree.physics_frame
	await tree.physics_frame
	# Granada (0,18 kg) a medio metro de la primera valla: la hace muchos pedazos (no sale entera, no deja
	# escombro); la de al lado (a 4,5 m) ni se mueve.
	field.blast(Vector3(0, 0.3, 0.6), 0.18)
	var fence_pieces := splinters.count()
	var grenade_ok: bool = field.broken_count == 1 and field.launched_count == 0 and is_instance_valid(nodes[1]) 		and fence_pieces >= 40 and fence_pieces <= FieldProps.RULES["wood_fence"]["pieces"] and service.active_debris() == 0
	# Mortero (2,2 kg) a 3 m del portón cerrado: la hoja también se hace pedazos y deja de abrirse.
	field.blast(Vector3(-5.25, 0.3, -3.0), 2.2)
	var gate_ok: bool = field.broken_count == 2 and field.launched_count == 0 and splinters.count() > fence_pieces + 20 		and gate != null and gate.is_open and gate.body == null
	# Mortero (2,2 kg) a 1,5 m de la caja de tablas: se hace pedazos (tablas, esquineros, tapa).
	var before_crate := splinters.count()
	field.blast(Vector3(0, 0.5, -8.3), 2.2)
	var shed_pieces := splinters.count() - before_crate
	var shed_ok: bool = field.broken_count == 3 and shed_pieces > 20 and shed_pieces <= FieldProps.RULES["crate"]["pieces"]
	# Mortero junto al árbol: se tumba. A 3 m del pozo de hormigón: aguanta.
	field.blast(Vector3(10.5, 0.3, 11.0), 2.2)
	var tree_ok: bool = field.launched_count == 1
	field.blast(Vector3(20, 0.3, 3.5), 2.2)
	var wall_ok: bool = field.broken_count == 3 and field.launched_count == 1 and is_instance_valid(nodes[5]) and nodes[5].is_inside_tree()
	var standing := field.standing_count()
	# Todo se asienta en escombro estático; nada se cae del mundo.
	for frame in 600:
		await tree.physics_frame
		if service.is_settled() and frame > 60:
			break
	var rubble := service.rubble_count()
	var settled: bool = service.is_settled()
	# Los pedazos de las vallas se paran, quedan unos segundos y se hunden (como los terrones).
	var resting_frame := -1
	var gone_frame := -1
	for frame in 900:
		await tree.process_frame
		if resting_frame < 0 and splinters.flying_count() == 0:
			resting_frame = frame
		if splinters.count() == 0:
			gone_frame = frame
			break
	var splinters_ok := resting_frame >= 0 and gone_frame > 0
	var spawned := splinters.spawned_total
	# JUG-173 (D377): «Guardar el campo»: los rotos y despedidos se anotan; al reponer se quitan sin efectos.
	var gone := field.capture_state()
	var saved_ok := gone.size() == field.props.size() - field.standing_count()
	var standing_id := ""
	for prop: Dictionary in field.props:
		var body: StaticBody3D = prop["body"]
		if body != null and is_instance_valid(body):
			standing_id = str(prop["item_id"])
	var flying_before := splinters.count()
	var removed := field.restore_state([standing_id])
	var restore_ok := saved_ok and removed == 1 and field.standing_count() == standing - 1 and splinters.count() <= flying_before
	world.queue_free()
	await tree.physics_frame
	check(restore_ok and registered == 6 and grenade_ok and gate_ok and shed_ok and tree_ok and wall_ok and standing == 2 and settled and dirty[0] >= 4
		and splinters_ok,
		"ST-20/ST-21: guardar y reponer los rotos %s; objetos sueltos registrados %d/6; granada hace %d pedazos la valla de al lado y no toca la de 4,5 m %s; mortero hace pedazos la hoja del portón %s; los %d pedazos se paran y desaparecen en %d cuadros %s; mortero hace %d pedazos la caja %s; mortero tumba el árbol %s; el pozo a 3 m aguanta %s; en pie %d; asentado en escombro %s (%d); navegación avisada %d veces" % [
			restore_ok, registered, fence_pieces, grenade_ok, gate_ok, spawned, gone_frame, splinters_ok, shed_pieces, shed_ok, tree_ok, wall_ok, standing, settled, rubble, dirty[0]])


## JUG-171 (D368): muros, vallas de ladrillo, bloques y sacos con modelo de grafo: se rompen como las casas.
func _check_prop_structures() -> void:
	var world := Node3D.new()
	world.name = "PropStructuresWorld"
	tree.root.add_child(world)
	var ground := StaticBody3D.new()
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(80, 1, 80)
	ground_shape.shape = ground_box
	ground_shape.position.y = -0.5
	ground.add_child(ground_shape)
	world.add_child(ground)
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world, func(_point: Vector3) -> float: return 0.0)
	var map := MapData.new()
	map.size_m = 64
	map.heights = PackedFloat32Array()
	map.heights.resize(map.side() * map.side())
	var specs: Array = [["sandbags", Vector3(0, 0, 0), 0], ["low_wall", Vector3(0, 0, 12), 1], ["concrete_wall", Vector3(20, 0, 0), 2],
		["fence_brick", Vector3(-15, 0, 0), 2], ["concrete_block", Vector3(-15, 0, 12), 1]]
	var hosts: Array[StaticBody3D] = []
	var props: Array[DestructibleStructure] = []
	var elements := 0
	var variants_differ := true
	for spec: Array in specs:
		var item := map.add_object(spec[0], spec[1], 0.0, {"variant": spec[2]})
		var node := MapObjectBuilder.add(world, map, item, true, world) as StaticBody3D
		hosts.append(node)
		var structure := service.add_prop(node, MapObjectBuilder.prop_model_of(node))
		props.append(structure)
		if structure != null:
			elements += structure.graph.element_count()
		var other := PropStructures.parts(spec[0], MapObjectCatalog.get_definition(spec[0]).size, (int(spec[2]) + 1) % 3)
		var mine := PropStructures.parts(spec[0], MapObjectCatalog.get_definition(spec[0]).size, int(spec[2]))
		variants_differ = variants_differ and other.size() != mine.size() or (other.size() > 0 and (other[0]["box"] as AABB) != (mine[0]["box"] as AABB))
	await tree.physics_frame
	var built: bool = not props.has(null) and elements > 40
	var sandbag_host := hosts[0]
	var hosted: bool = props[0] != null and props[0].dormant_count() == props[0].graph.element_count() \
		and sandbag_host.get_node_or_null("CoverVolume") != null and sandbag_host.get_node_or_null("VaultVolume") != null
	# Explosión lejos: nada cambia, el cuerpo sigue.
	service.blast(Vector3(20, 0.3, 12.0), 2.2)
	var far_ok: bool = is_instance_valid(hosts[2]) and hosts[2].is_inside_tree() and props[2].graph.alive_count() == props[2].graph.element_count()
	# Mortero (2,2 kg) pegado a los sacos: se quita el cuerpo, saltan sacos y queda parte en pie.
	var bags := props[0].graph.element_count()
	var bag_cells := props[0].graph.cells.count(1)
	service.blast(Vector3(0, 0.4, -0.7), 2.2)
	var bags_alive := props[0].graph.alive_count()
	var bag_cells_left := props[0].graph.cells.count(1)
	var bags_ok: bool = not (is_instance_valid(sandbag_host) and sandbag_host.is_inside_tree()) and bag_cells_left < bag_cells 		and bags_alive > 0
	# Artillería (10,8 kg) a 1 m del muro bajo con pilares: rompe piezas; el muro de hormigón de bloques a
	# 1,2 m de un mortero pierde celdas o bloques.
	var wall_total := props[1].graph.element_count()
	service.blast(Vector3(0, 0.5, 13.3), 10.8)
	var wall_ok: bool = props[1].graph.alive_count() < wall_total
	var blocks_before := props[2].graph.alive_count()
	var cells_before := props[2].graph.cells.count(1)
	service.blast(Vector3(20, 0.6, -0.9), 2.2)
	var blocks_ok: bool = props[2].graph.alive_count() < blocks_before or props[2].graph.cells.count(1) < cells_before
	for frame in 900:
		await tree.physics_frame
		if service.is_settled() and frame > 60:
			break
	var settled: bool = service.is_settled() and service.rubble_count() > 0
	var rubble := service.rubble_count()
	# JUG-173 (D371): una granada (0,18 kg) pegada a la valla de ladrillo la daña; (D376) las piezas llevan su
	# dibujo (juntas, trama) también rotas.
	var fence_cells := props[3].graph.cells.count(1)
	service.blast(Vector3(-15, 0.5, -0.45), 0.18, true)
	var grenade_ok: bool = props[3].graph.cells.count(1) < fence_cells
	var textured := 0
	for structure in [props[0], props[3]]:
		for i in structure.graph.element_count():
			var material := structure.element_material(i) as StandardMaterial3D
			textured += 1 if material != null and material.albedo_texture != null and material.uv1_triplanar else 0
	var textures_ok := textured >= props[0].graph.element_count()
	world.queue_free()
	await tree.physics_frame
	check(built and hosted and far_ok and bags_ok and wall_ok and blocks_ok and settled and variants_differ and grenade_ok and textures_ok,
		"ST-22: 5 objetos con grafo (%d piezas) %s; mientras están enteros los representa su cuerpo con cobertura y salto %s; lejos no pasa nada %s; mortero pegado a los sacos: quedan %d/%d sacos y %d/%d celdas %s; artillería rompe el muro bajo %s; mortero rompe bloques %s; asentado en %d escombros %s; las variantes cambian el modelo %s; una granada daña la valla de ladrillo %s; piezas con su dibujo %d %s" % [
			elements, built, hosted, far_ok, bags_alive, bags, bag_cells_left, bag_cells, bags_ok, wall_ok, blocks_ok, rubble, settled, variants_differ,
			grenade_ok, textured, textures_ok])


## JUG-172 (D369): más tipos de casa rural de una planta (jata, cuadrada, veranda al frente).
func _check_house_types() -> void:
	var holder := Node3D.new()
	holder.name = "HouseTypesWorld"
	tree.root.add_child(holder)
	var valid := 0
	var total := 0
	var problems: Array[String] = []
	var shapes := {}
	var front_roof := true
	# JUG-173: también la cuadrada de dos plantas.
	for kind: String in UkrainianHouseGenerator.HOUSE_TYPES + ["two_square"]:
		for k in 8:
			total += 1
			var house_seed := 300 + k * 17
			var layout := MapObjectBuilder.house_layout(house_seed, "ua", 2 if kind == "two_square" else 1, "", kind)
			if layout == null:
				problems.append("%s %d: sin casa" % [kind, house_seed])
				continue
			var builder := HouseBuilder.new()
			builder.layout = layout
			builder.region = holder
			builder.prefix = "HT%s%d_" % [kind, k]
			var building := builder.build(holder, "HT_%s_%d" % [kind, k], Transform3D.IDENTITY)
			var found := building.validate()
			var graph := StructureBuilder.from_layout(layout)
			var has_front := false
			for portal in layout.portals:
				has_front = has_front or portal.portal_id == "front"
			if found.is_empty() and graph.element_count() > 30 and has_front and building.roof_body() != null:
				valid += 1
			else:
				problems.append("%s %d: %s, %d piezas, entrada %s" % [kind, house_seed, found, graph.element_count(), has_front])
			var rooms := 0
			for room in layout.rooms:
				rooms += 0 if room.is_hall else 1
			shapes[kind] = "%.1f×%.1f %s %d hab." % [2 * layout.half_x, 2 * layout.half_z, layout.roof_kind, rooms]
			if kind == "front_veranda":
				var veranda_slope := false
				for i in graph.element_count():
					veranda_slope = veranda_slope or str(graph.names[i]).begins_with("Slope_V")
				front_roof = front_roof and HouseBuilder.annex_roof_points(layout).size() == 4 and veranda_slope
	await tree.process_frame
	holder.queue_free()
	# Un mapa viejo (sin «type») carga la casa de siempre; «auto» elige el tipo por la semilla.
	var map := MapData.new()
	var old_item := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3.ZERO, 0.0, {"seed": 5, "style": "ua"})
	var legacy := MapObjectBuilder.layout_of(old_item) == MapObjectBuilder.house_layout(5, "ua", 1, "", "veranda") \
		and MapObjectBuilder.layout_of(old_item).annex_rect.size != Vector2.ZERO
	var kinds_by_seed := {}
	for s in range(1, 41):
		kinds_by_seed[UkrainianHouseGenerator.resolve_type("auto", s, 1)] = true
	var two_kinds := {}
	for s in range(1, 41):
		two_kinds[UkrainianHouseGenerator.resolve_type("auto", s, 2)] = true
	var auto_ok: bool = kinds_by_seed.size() == UkrainianHouseGenerator.HOUSE_TYPES.size() and two_kinds.size() == 2 \
		and UkrainianHouseGenerator.resolve_type("veranda", 7, 2) == "two_storey" and UkrainianHouseGenerator.resolve_type("square", 7, 2) == "two_square"
	# JUG-173: casa en L (ala con su tejado, terraza con escalones) y cuadrada de dos plantas (escalera).
	var l_layout := MapObjectBuilder.house_layout(301, "ua", 1, "", "l_shape")
	var l_graph := StructureBuilder.from_layout(l_layout)
	var wing_parts := 0
	for i in l_graph.element_count():
		wing_parts += 1 if str(l_graph.names[i]).begins_with("Slope_W") or str(l_graph.names[i]) == "GableW" \
			or str(l_graph.names[i]).begins_with("CeilingW") else 0
	var l_ok: bool = l_layout.wing_rect.size != Vector2.ZERO and l_layout.terrace_rect.size != Vector2.ZERO \
		and l_layout.terrace_entry.is_finite() and wing_parts >= 4 and not HouseBuilder.wing_roof_points(l_layout).is_empty()
	var two := MapObjectBuilder.house_layout(301, "ua", 2, "", "square")
	var two_ok: bool = two.floors == 2 and two.stairs.size() == 1 and absf(two.half_x - two.half_z) <= 0.5
	# JUG-173: tejado a una agua del cobertizo y semilla por id en mapas viejos.
	var mono := 0
	for s in range(1, 21):
		var shed := OutbuildingGenerator.create(s, "shed")
		if shed.roof_kind == "mono":
			var shed_graph := StructureBuilder.from_layout(shed)
			for i in shed_graph.element_count():
				mono += 1 if str(shed_graph.names[i]) == "GableFront" else 0
	var old_a := map.add_object("shed", Vector3(30, 0, 0), 0.0, {})
	var old_b := map.add_object("shed", Vector3(40, 0, 0), 0.0, {})
	var seeds_ok := MapObjectBuilder.house_seed(old_a) != MapObjectBuilder.house_seed(old_b)
	# JUG-173: techo de paja dibujado en la jata.
	var thatch := false
	for s in range(1, 21):
		var khata := MapObjectBuilder.house_layout(s, "ua", 1, "", "khata")
		thatch = thatch or khata.roof_pattern == "thatch"
	check(valid == total and front_roof and legacy and auto_ok and l_ok and two_ok and mono >= 3 and seeds_ok and thatch,
		"ST-23: tipos de casa válidos %d/%d (se entra, a todas las habitaciones se llega, grafo y tejado) %s; ejemplos %s; veranda al frente con su faldón %s; mapa viejo = casa de siempre %s; «según la semilla» da los %d tipos (y 2 de dos plantas) %s; en L con ala (%d piezas) y terraza %s; cuadrada de dos plantas con escalera %s; cobertizos a una agua %d; cobertizos viejos sin semilla distintos %s; jata de paja %s" % [
			valid, total, problems, shapes, front_roof, legacy, kinds_by_seed.size(), auto_ok, wing_parts, l_ok, two_ok, mono, seeds_ok, thatch])


func _proxy_wait(proxy: HouseFarProxy) -> bool:
	var end := Time.get_ticks_msec() + int(HouseFarProxy.REBUILD_DELAY * 1000.0) + 3000
	while Time.get_ticks_msec() < end:
		await tree.process_frame
		if proxy.is_active():
			return true
	return false


## Triángulos (vértices sin índices) de las piezas fundidas y su caja en el marco del sustituto.
func _proxy_expected(proxy: HouseFarProxy) -> Dictionary:
	var count := 0
	var box := AABB()
	var first := true
	var to_local := proxy.global_transform.affine_inverse()
	for mesh in proxy._members:
		if mesh.mesh is BoxMesh:
			count += 36
		else:
			# JUG-306: las piezas de carpintería tienen varias superficies (una por material).
			for s in HouseFarProxy._surface_count(mesh.mesh):
				var arrays := HouseFarProxy.surface_arrays(mesh.mesh, s)
				var indices: Variant = arrays[Mesh.ARRAY_INDEX]
				count += (indices as PackedInt32Array).size() if indices != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var part_box: AABB = (to_local * mesh.global_transform) * mesh.get_aabb()
		box = part_box if first else box.merge(part_box)
		first = false
	return {"count": count, "box": box}


func _proxy_actual(proxy: HouseFarProxy) -> Dictionary:
	var count := 0
	var box := AABB()
	var first := true
	for part in proxy.parts():
		for s in part.mesh.get_surface_count():
			count += (part.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		box = part.mesh.get_aabb() if first else box.merge(part.mesh.get_aabb())
		first = false
	return {"count": count, "box": box}


func _proxy_linked(proxy: HouseFarProxy) -> bool:
	for mesh in proxy._members:
		if not is_instance_valid(mesh) or not mesh.is_inside_tree() or mesh.visibility_parent.is_empty():
			return false
		var target := mesh.get_node_or_null(mesh.visibility_parent)
		if target == null or target.get_parent() != proxy:
			return false
	return true


func _check_far_proxy() -> void:
	var world := Node3D.new()
	world.name = "FarProxyWorld"
	tree.root.add_child(world)
	var builder := HouseBuilder.new()
	builder.layout = MapObjectBuilder.house_layout(11, MapObjectBuilder.DEFAULT_HOUSE_STYLE, 2)
	builder.region = world
	builder.prefix = "FP_"
	builder.gameplay = false
	var building := builder.build(world, "FarProxyHouse", Transform3D(Basis(Vector3.UP, 0.4), Vector3(700, 0, 700)))
	var proxy := HouseFarProxy.of(building)
	var built := proxy != null and await _proxy_wait(proxy)
	var expected := _proxy_expected(proxy) if built else {}
	var actual := _proxy_actual(proxy) if built else {}
	var visible := 0
	var surfaces := 0
	if built:
		for mesh in proxy._candidates():
			visible += 1 if mesh.is_visible_in_tree() else 0
		for part in proxy.parts():
			surfaces += part.mesh.get_surface_count()
	var same_geometry := built and int(expected["count"]) == int(actual["count"]) and int(actual["count"]) > 0 \
		and (expected["box"] as AABB).position.distance_to((actual["box"] as AABB).position) < 0.01 \
		and (expected["box"] as AABB).size.distance_to((actual["box"] as AABB).size) < 0.01
	var all_merged := built and proxy.merged_count == visible
	var linked := built and _proxy_linked(proxy)
	var no_collision := proxy.find_children("*", "CollisionObject3D", true, false).is_empty() \
		and proxy.find_children("*", "CollisionShape3D", true, false).is_empty()
	# Techo oculto (soldados dentro): se apaga al momento y se rehace sin el techo.
	var roof_meshes: Array[MeshInstance3D] = []
	for child in building.roof_body().get_children():
		if child is MeshInstance3D:
			roof_meshes.append(child)
	building.set_roof_hidden(true)
	var off_at_once := not proxy.is_active()
	var rebuilt_roofless := await _proxy_wait(proxy)
	var roof_out := not roof_meshes.is_empty()
	for mesh in roof_meshes:
		roof_out = roof_out and not proxy._members.has(mesh) and mesh.visibility_parent.is_empty()
	building.set_roof_hidden(false)
	var rebuilt_roof := await _proxy_wait(proxy)
	var roof_back := true
	for mesh in roof_meshes:
		roof_back = roof_back and proxy._members.has(mesh)
	# Explosión contra la planta baja: piezas despiertas.
	var structure := DestructibleStructure.new()
	world.add_child(structure)
	structure.global_transform = building.global_transform
	structure.setup_house("FP_Structure", StructureBuilder.from_layout(builder.layout), builder)
	await _proxy_wait(proxy)
	var hosts_before := structure.host_count()
	var point := building.global_transform * Vector3(0.0, 1.3, builder.layout.half_z + 0.5)
	structure.apply_blast(point, 6.0)
	var off_after_blast := not proxy.is_active()
	var rebuilt_after_blast := await _proxy_wait(proxy)
	var pieces_in := 0
	var pieces := 0
	for i in structure.graph.element_count():
		if structure.meshes[i] != null and structure.meshes[i].is_visible_in_tree():
			pieces += 1
			pieces_in += 1 if proxy._members.has(structure.meshes[i]) else 0
	var after := _proxy_expected(proxy)
	var after_actual := _proxy_actual(proxy)
	var blast_ok := structure.host_count() < hosts_before and pieces > 0 and pieces_in == pieces and _proxy_linked(proxy) \
		and int(after["count"]) == int(after_actual["count"])
	# Cajas compartidas entre casas iguales.
	var twin := HouseBuilder.new()
	twin.layout = builder.layout
	twin.region = world
	twin.prefix = "FP2_"
	twin.gameplay = false
	var twin_building := twin.build(world, "FarProxyTwin", Transform3D(Basis.IDENTITY, Vector3(760, 0, 700)))
	# JUG-306: la carpintería son piezas del kit (ArrayMesh); cuentan igual, y ninguna caja puede quedar sin compartir.
	var shared := 0
	var lonely_boxes := 0
	var a_meshes := building.find_children("*", "MeshInstance3D", true, false)
	var b_meshes := twin_building.find_children("*", "MeshInstance3D", true, false)
	for k in mini(a_meshes.size(), b_meshes.size()):
		var a_mesh := (a_meshes[k] as MeshInstance3D).mesh
		if a_mesh == (b_meshes[k] as MeshInstance3D).mesh:
			shared += 1
		elif a_mesh is BoxMesh:
			lonely_boxes += 1
	# Minimapa: una malla con los mismos triángulos y colores que los polígonos de antes.
	var minimap := Minimap.new()
	minimap._obstacles.append({"polygon": PackedVector2Array([Vector2(1, 1), Vector2(5, 1), Vector2(5, 4), Vector2(1, 4)]),
		"color": Minimap.OBSTACLE_LOW})
	minimap._obstacles.append({"polygon": PackedVector2Array([Vector2(3, 2), Vector2(8, 2), Vector2(8, 9), Vector2(3, 9)]),
		"color": Minimap.OBSTACLE_HIGH})
	var map_arrays := minimap.obstacle_arrays()
	var minimap_ok := minimap.obstacle_mesh() != null and (map_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == 12 \
		and (map_arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[0].is_equal_approx(Minimap.OBSTACLE_LOW) \
		and (map_arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[7].is_equal_approx(Minimap.OBSTACLE_HIGH)
	minimap.free()
	var merged := proxy.merged_count
	var part_count := proxy.parts().size()
	var hosts_after := structure.host_count()
	builder.free_all()
	twin.free_all()
	world.queue_free()
	await tree.process_frame
	check(built and same_geometry and all_merged and linked and no_collision and surfaces * 10 <= visible and off_at_once and rebuilt_roofless
			and roof_out and rebuilt_roof and roof_back and off_after_blast and rebuilt_after_blast and blast_ok and shared > 20 and lonely_boxes == 0 and minimap_ok,
		"ST-24: sustituto hecho %s: %d mallas visibles, %d fundidas en %d partes y %d superficies; misma geometría %s (%s/%s vértices); dependen de su parte %s; sin colisión %s; techo oculto: apagado al momento %s, rehecho %s sin el techo %s; techo visible: rehecho %s con el techo %s; explosión: apagado %s, rehecho %s, %d piezas propias, %d en el sustituto, %d → %d cuerpos de la casa, todo bien %s; mallas compartidas con la casa gemela %d (cajas sin compartir %d); minimapa %s" % [
			built, visible, merged, part_count, surfaces, same_geometry, expected.get("count", -1), actual.get("count", -1),
			linked, no_collision, off_at_once, rebuilt_roofless, roof_out, rebuilt_roof, roof_back, off_after_blast, rebuilt_after_blast,
			pieces, pieces_in, hosts_before, hosts_after, blast_ok, shared, lonely_boxes, minimap_ok])

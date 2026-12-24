extends TestSuite

## JUG-174 (C-11, D380–D382): obstáculos del creador de mapas.
## - OB-01: cada obstáculo se construye en el creador y en la partida; la alambrada y el erizo van solo en la
##   capa de obstáculos (la vista y las balas los cruzan); la alambrada de la partida trae sus enlaces de
##   cruce lento; el diente de dragón tiene modelo de grafo y cobertura; el campo minado se ve en el
##   creador y en la partida lo marca su metadato; las minas salen siempre iguales de la misma semilla.
## - OB-02: en la partida, un soldado cruza despacio una alambrada larga (sin rodear) y rodea una corta;
##   un mortero corta la alambrada.
## - OB-03: el soldado rodea el campo minado si el destino está del otro lado; si el jugador lo manda
##   adentro, entra y pisa una mina, que estalla y lo hiere; un mortero dentro del campo destruye minas;
##   el estado de las minas se guarda y se repone.
## - OB-04: el diente de dragón se rompe con el grafo (mortero pegado) y el erizo sale despedido.

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MORTAR: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const TEST_ID: String = "prueba_obstaculos"
const OBSTACLES: Array[String] = ["wire_concertina", "wire_fence", "dragon_tooth", "czech_hedgehog", "minefield_small", "minefield",
	"minefield_large"]
const WIRE_Z: float = 0.0
const SHORT_WIRE: Vector3 = Vector3(-45, 0, -30)
const FIELD: Vector3 = Vector3(30, 0, -30)
const FIELD_YAW: float = 30.0
const TOOTH: Vector3 = Vector3(-30, 0, 30)
const HEDGEHOG: Vector3 = Vector3(-24, 0, 30)


func run() -> void:
	await _check_builders()
	await _check_play()
	DirAccess.remove_absolute(MapData.path_for(TEST_ID))


func _check_builders() -> void:
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	tree.root.add_child(editor)
	await tree.physics_frame
	editor.new_map(64, TEST_ID)
	var built := 0
	var x := -24.0
	for id in OBSTACLES:
		var item := editor.map.add_object(id, Vector3(x, 0, 0), 0.0, {})
		x += 10.0
		var node := MapObjectBuilder.add(editor, editor.map, item, false)
		var play := MapObjectBuilder.add(editor, editor.map, item, true)
		built += 1 if node != null and play != null else 0
		var definition := MapObjectCatalog.get_definition(id)
		match definition.kind:
			"wire":
				var body := play as StaticBody3D
				var crossing := body.get_node_or_null("WireCrossing") as VaultVolume
				var links := crossing.links() if crossing != null else []
				var slow := not links.is_empty() and links[0].crossing_seconds > 0.0 and links[0].min_saving > VaultVolume.ENTER_COST
				var layer_ok := body.collision_layer == MapObjectBuilder.OBSTACLE_LAYER and (node as StaticBody3D).get_node_or_null("WireCrossing") == null
				check(slow and layer_ok, "OB-01: %s en la capa de obstáculos %s; %d enlaces de cruce lento %s" % [id, layer_ok, links.size(), slow])
			"hedgehog":
				check((play as StaticBody3D).collision_layer == MapObjectBuilder.OBSTACLE_LAYER,
					"OB-01: erizo en la capa de obstáculos %d" % (play as StaticBody3D).collision_layer)
			"minefield":
				var area := node.get_node_or_null("Area") != null
				var meta := MapObjectBuilder.minefield_size_of(play) == definition.size and MapObjectBuilder.minefield_size_of(node) == Vector3.ZERO
				var signs := 0
				for child in node.get_children():
					signs += 1 if child is Label3D else 0
				check(area and meta and signs >= 4, "OB-01: %s con zona en el creador %s, metadato en la partida %s, %d carteles" % [id, area, meta, signs])
			_:
				var model := MapObjectBuilder.prop_model_of(play)
				var graph: StructureGraph = PropStructures.graph_of(model)["graph"] if not model.is_empty() else null
				var cover := play.get_node_or_null("CoverVolume") != null
				var variants := PropStructures.parts(id, definition.size, 0).size() != PropStructures.parts(id, definition.size, 1).size()
				check(graph != null and graph.element_count() >= 3 and cover and variants,
					"OB-01: diente de dragón con grafo de %d piezas, cobertura %s, variantes distintas %s" % [graph.element_count() if graph != null else 0,
						cover, variants])
	await tree.physics_frame
	# La vista (máscara 1) cruza la alambrada; la capa de obstáculos la ve.
	var space := editor.get_world_3d().direct_space_state
	var wire_x := -24.0
	var see := PhysicsRayQueryParameters3D.create(Vector3(wire_x, 0.5, 4), Vector3(wire_x, 0.5, -4), 1)
	var bump := PhysicsRayQueryParameters3D.create(Vector3(wire_x, 0.5, 4), Vector3(wire_x, 0.5, -4), MapObjectBuilder.OBSTACLE_LAYER)
	var seen_through := space.intersect_ray(see).is_empty()
	var blocks := not space.intersect_ray(bump).is_empty()
	var same := MinefieldService.mine_layout(Vector2(10, 5), 77, 6.0) == MinefieldService.mine_layout(Vector2(10, 5), 77, 6.0)
	var count := MinefieldService.mine_layout(Vector2(10, 5), 77, 6.0).size()
	check(built == OBSTACLES.size() and seen_through and blocks and same and count >= 8,
		"OB-01: %d/%d obstáculos construidos; la vista cruza la alambrada %s y la capa de obstáculos no %s; minas iguales con la misma semilla %s (%d)" % [
			built, OBSTACLES.size(), seen_through, blocks, same, count])
	editor.queue_free()
	await tree.physics_frame


func _play_map() -> MapData:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, 12), 180.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	for k in 7:
		map.add_object("wire_concertina", Vector3(-18 + k * 6.0, 0, WIRE_Z), 0.0, {})
	map.add_object("wire_concertina", SHORT_WIRE, 0.0, {})
	map.add_object("minefield", FIELD, FIELD_YAW, {"seed": 5, "density": 60.0})
	map.add_object("dragon_tooth", TOOTH, 0.0, {})
	map.add_object("czech_hedgehog", HEDGEHOG, 0.0, {})
	return map


## Lleva a `walker` a `point` (orden del jugador). Devuelve {arrived, seconds, inside (veces dentro del campo)}.
func _walk(h: LabHarness, lab: MapLab, walker: Soldier, point: Vector3, seconds: int, field: Node3D = null,
		autonomous: bool = false) -> Dictionary:
	var command := h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], point)
	if autonomous:
		command = lab.dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, Lab.FACTION_ID,
			[walker.entity_id] as Array[String], point, "")
	lab.dispatcher.submit(command)
	var inside := 0
	var start := lab.clock.tick
	var arrived := false
	for frame in seconds * SimulationClock.TICKS_PER_SECOND:
		await tree.physics_frame
		if not is_instance_valid(walker) or walker.is_dead():
			break
		if field != null:
			var local := field.global_transform.affine_inverse() * walker.global_position
			inside += 1 if absf(local.x) < 10.0 and absf(local.z) < 5.0 else 0
		if frame > 10 and not walker.locomotion.is_moving and GroundMath.flat_distance(walker.global_position, point) < 2.0:
			arrived = true
			break
	return {"arrived": arrived, "seconds": float(lab.clock.tick - start) / SimulationClock.TICKS_PER_SECOND, "inside": inside}


func _check_play() -> void:
	var map := _play_map()
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var walker := lab.player_units[0]
	var field: Node3D = null
	for entry in lab.minefields.fields:
		field = entry["node"]
	# OB-02: alambrada larga: cruza despacio.
	var long := await _walk(h, lab, walker, Vector3(0, 0, -12), 60)
	var crossed := walker.locomotion.wire_crossings_done
	var slow_ok: bool = long["arrived"] and crossed == 1 and float(long["seconds"]) >= MapObjectBuilder.WIRE_CONCERTINA_SECONDS
	# Alambrada corta: la rodea.
	await _walk(h, lab, walker, SHORT_WIRE + Vector3(0, 0, 6), 60)
	var around := await _walk(h, lab, walker, SHORT_WIRE + Vector3(0, 0, -6), 40)
	var around_ok: bool = around["arrived"] and walker.locomotion.wire_crossings_done == crossed
	var cut_before := lab.field_props.broken_count
	lab.explosions.detonate(MORTAR, Vector3(-12, 0, WIRE_Z + 0.5))
	await h.wait_physics(5)
	var cut := lab.field_props.broken_count - cut_before
	check(slow_ok and around_ok and cut >= 1,
		"OB-02: alambrada larga cruzada despacio %s (%d cruce, %.1f s); la corta la rodea %s (%.1f s); el mortero corta %d tramo(s)" % [
			slow_ok, crossed, float(long["seconds"]), around_ok, float(around["seconds"]), cut])
	# OB-03: campo minado: lo rodea si el destino está del otro lado.
	var nav_map := lab.navigation_region.get_navigation_map()
	var recognized := MinefieldService.is_minefield_point(nav_map, FIELD) and not MinefieldService.is_minefield_point(nav_map, FIELD + Vector3(0, 0, 20))
	var mines_before := lab.minefields.mines_left()
	await _walk(h, lab, walker, FIELD + Vector3(0, 0, 14), 60, field)
	var pass_by := await _walk(h, lab, walker, FIELD + Vector3(0, 0, -14), 60, field)
	var avoided: bool = pass_by["arrived"] and int(pass_by["inside"]) == 0 and lab.minefields.exploded_count == 0
	# Una orden de la propia IA hacia dentro del campo no lo hace entrar (se queda en el borde).
	var auto := await _walk(h, lab, walker, FIELD, 15, field, true)
	var auto_out := int(auto["inside"]) == 0 and lab.minefields.exploded_count == 0
	# Mandado adentro: entra y pisa una mina.
	var health_before := walker.health.current
	var into := await _walk(h, lab, walker, FIELD, 40, field)
	await h.wait_physics(30)
	var entered := int(into["inside"]) > 0
	var exploded := lab.minefields.exploded_count
	var hurt: bool = walker.is_dead() or not walker.is_capable() or walker.health.current < health_before \
		or not walker.health.wounds.is_empty() or not walker.health.amputations.is_empty()
	# Mortero dentro del campo: destruye minas sin hacerlas estallar.
	var left := lab.minefields.mines_left()
	var exploded_now := lab.minefields.exploded_count
	lab.explosions.detonate(MORTAR, field.global_transform * Vector3(-6, 0, 2))
	await h.wait_physics(3)
	var cleared := left - lab.minefields.mines_left()
	var no_chain := lab.minefields.exploded_count == exploded_now
	var state := lab.minefields.capture_state()
	var gone := 0
	for key: String in state:
		gone += (state[key] as Array).size()
	var saved_ok := gone == mines_before - lab.minefields.mines_left()
	check(recognized and avoided and auto_out and entered and exploded >= 1 and hurt and cleared > 0 and no_chain and saved_ok,
		"OB-03: campo reconocido por la navegación %s; lo rodea %s (%d pasos dentro, %.1f s); la IA por su cuenta no entra %s; mandado por el jugador adentro entra %s y estalla(n) %d mina(s), herido %s; el mortero destruye %d sin estallarlas %s; guardadas %d %s" % [
			recognized, avoided, int(pass_by["inside"]), float(pass_by["seconds"]), auto_out, entered, exploded, hurt, cleared, no_chain, gone, saved_ok])
	# OB-04: diente de dragón y erizo.
	var tooth: DestructibleStructure = null
	for structure in lab.structures.structures:
		if GroundMath.flat_distance(structure.global_position, TOOTH) < 0.5:
			tooth = structure
	var cells_before := tooth.graph.cells.count(1) if tooth != null else 0
	var launched_before := lab.field_props.launched_count
	lab.explosions.detonate(MORTAR, TOOTH + Vector3(0.9, 0, 0))
	lab.explosions.detonate(MORTAR, HEDGEHOG + Vector3(0.6, 0, 0.6))
	await h.wait_physics(5)
	var tooth_hit: bool = tooth != null and tooth.graph.cells.count(1) < cells_before
	var hedgehog_moved := lab.field_props.launched_count > launched_before
	check(tooth_hit and hedgehog_moved, "OB-04: el mortero rompe el diente de dragón %s (%d → %d celdas) y despide el erizo %s" % [
		tooth_hit, cells_before, tooth.graph.cells.count(1) if tooth != null else 0, hedgehog_moved])
	await h.dispose()
	MapLab.map_path = ""

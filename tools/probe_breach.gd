extends SceneTree

## JUG-111: qué tapa la brecha a ras de suelo de una casa dañada en la partida (rayos de fuera hacia dentro
## por el centro de la brecha a varias alturas) y si el navmesh la cruza.
## Uso: Godot --headless --path . --script res://tools/probe_breach.gd -- [semilla] [auto: casa a su altura] [daño] [solo: sin rojo]
## Después manda al soldado azul a 1,8 m dentro de la primera brecha e imprime por dónde va (D304).

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var house_seed := int(args[0]) if args.size() > 0 else 1
	var layout := MapObjectBuilder.house_layout(house_seed, "ua", 1, HouseDamage.DAMAGED)
	var map := MapData.create(128, "probe_breach")
	map.add_spawn("A", Vector3(0, 0, 40), 180.0, 1)
	var item := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3.ZERO, 0.0, {"seed": house_seed, "style": "ua", "floors": 1, "damage": args[2] if args.size() > 2 else HouseDamage.DAMAGED})
	if args.size() > 1 and args[1] == "auto":
		item.y = MapObjectBuilder.auto_base_height(map, item)
	var first: HouseGenerator.PortalSpec = null
	for portal in layout.portals:
		if portal.breach and first == null:
			first = portal
	if first != null:
		map.spawns.clear()
		var at := first.center + first.normal * 14.0
		map.add_spawn("A", Vector3(at.x, 0, at.z), 0.0, 1)
	if not (args.size() > 3 and args[3] == "solo"):
		map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	var building: Building = lab.dispatcher.buildings[0]
	var space := lab.get_world_3d().direct_space_state
	var nav_map := lab.navigation_region.get_navigation_map()
	for portal in layout.portals:
		if not portal.breach:
			continue
		print("[BREACH] %s centro %s normal %s" % [portal.portal_id, portal.center, portal.normal])
		for height: float in [0.1, 0.3, 0.6, 1.0, 1.5]:
			var from := building.to_global(portal.center + portal.normal * 1.5 + Vector3.UP * height)
			var to := building.to_global(portal.center - portal.normal * 1.5 + Vector3.UP * height)
			var query := PhysicsRayQueryParameters3D.create(from, to, 1)
			var hit := space.intersect_ray(query)
			print("  rayo a %.1f m: %s" % [height, "libre" if hit.is_empty() else "%s en %s" % [(hit["collider"] as Node).get_path(), hit["position"]]])
		var outside := building.to_global(portal.center + portal.normal * 4.0)
		var inside := building.to_global(portal.center - portal.normal * 2.0)
		var path := NavigationServer3D.map_get_path(nav_map, NavigationServer3D.map_get_closest_point(nav_map, outside),
			NavigationServer3D.map_get_closest_point(nav_map, inside), true)
		var end := path[path.size() - 1] if not path.is_empty() else Vector3.INF
		print("  navmesh: de %s a %s, llega a %s (falta %.2f m)" % [outside, inside, end, end.distance_to(inside)])
	if first != null:
		var walker := lab.player_units[0]
		var target := NavigationServer3D.map_get_closest_point(nav_map, building.to_global(first.center - first.normal * 1.8))
		lab.dispatcher.message.connect(func(text: String) -> void: print("[MSG] ", text))
		lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
			[walker.entity_id] as Array[String], target, ""))
		print("[WALK] de %s a %s (casa en y %.2f)" % [walker.global_position, target, building.global_position.y])
		print("  ruta: ", NavigationServer3D.map_get_path(nav_map, walker.global_position, target, true))
		for far: Vector3 in [Vector3(40, 0, 40), Vector3(-40, 0, -40), Vector3(5.6, 0, 10), Vector3(5.6, 0, 20), Vector3(-20, 0, 16)]:
			print("  navmesh en %s: %s" % [far, NavigationServer3D.map_get_closest_point(nav_map, far)])
		var probe := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 2.0
		probe.shape = sphere
		probe.collision_mask = 0xFFFFFFFF
		probe.collide_with_areas = true
		probe.transform = Transform3D(Basis.IDENTITY, walker.global_position + Vector3.UP * 0.6)
		for hit in space.intersect_shape(probe, 256):
			if str((hit["collider"] as Node).name) == "Terrain":
				continue
			print("  cerca: ", (hit["collider"] as Node).get_path())
		for k in 40:
			for f in 60:
				await physics_frame
			print("  %ds: %s moviéndose %s" % [k + 1, walker.global_position, walker.locomotion.is_moving])
			var agent := walker.locomotion.agent
			print("     siguiente %s fin %s vel %s max %.2f obstáculos %d" % [agent.get_next_path_position(), agent.get_final_position(), agent.velocity, agent.max_speed,
				root.find_children("*", "NavigationObstacle3D", true, false).size()])
			if not walker.locomotion.is_moving and k > 3:
				break
	quit()

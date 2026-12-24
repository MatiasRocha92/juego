extends SceneTree

## JUG-060 (D244): qué sitios de la habitación este de la casa elige el reparto de tomar posiciones.
## Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/probe_room_defense.gd -- <n> [none|south|east|north]
## Pone <n> azules dentro, les hace recordar un rojo fuera en esa dirección (none: ninguno), pide el
## plan y lo imprime: sitio de cada uno, protección, oportunidad, qué aberturas vigila, rayos y
## tiempo. Después da la orden y, 20 s más tarde, dónde está cada uno.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
const THREATS: Dictionary = {"south": Vector3(2.5, 0, -14), "east": Vector3(16, 0, 0), "north": Vector3(2.5, 0, 14)}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if not args.is_empty() else 3
	var side: String = args[1] if args.size() > 1 else "none"
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.clearing.enabled = false
	lab.contact_search.enabled = false
	for unit in lab.player_units:
		unit.global_position += Vector3(-12, 0, 0)
	var squad: Array[Soldier] = []
	for i in count:
		squad.append(lab.spawn_soldier(Lab.FACTION_ID, EAST_ROOM + Vector3(-1.5 + (i % 3) * 1.2, 0, -0.8 + (i / 3) * 1.5), Vector3.BACK))
	for i in 10:
		await physics_frame
	if THREATS.has(side):
		for unit in squad:
			unit.memory.observe("probe_red", THREATS[side], lab.clock.tick)
	var started := Time.get_ticks_usec()
	var plan := lab.dispatcher.cover_line_plan(squad, EAST_ROOM)
	var elapsed := (Time.get_ticks_usec() - started) / 1000.0
	print("[PROBE] %d azules, amenaza %s: plan en %.1f ms, %d sitios, %d rayos al medirlos" % [count, side, elapsed,
		plan.candidate_ids.size(), lab.squad.last_room_rays])
	var openings := SquadController._probable_threats(lab.building, "east")
	print("[PROBE] aberturas: %s" % [openings.keys()])
	for unit in squad:
		var post: CoverEvaluation = plan.assignments.get(unit.entity_id)
		if post == null:
			print("[PROBE] %s: sin sitio (%s)" % [unit.entity_id, plan.rejections.get(unit.entity_id, "")])
			continue
		var candidate := lab.cover.get_candidate(post.candidate_id)
		var watches: Array[String] = []
		var evaluator := CoverEvaluator.new(lab.get_world_3d().direct_space_state, lab.navigation_region.get_navigation_map(), Lab.COVER_WEIGHTS)
		for key: String in openings:
			if SquadController._watches(evaluator, candidate, openings[key]):
				watches.append(key)
		print("[PROBE] %s: %s prot %.2f opp %.2f%s total %.2f vigila %s" % [unit.entity_id, post.position, post.protection,
			post.opportunity, " asomado" if post.opportunity_from_peek else "", post.total, watches])
	var ids: Array[String] = []
	for unit in squad:
		ids.append(unit.entity_id)
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, CommandInput.ISSUER_ID,
		Lab.FACTION_ID, ids, EAST_ROOM))
	for i in 20 * 60:
		await physics_frame
	for unit in squad:
		print("[PROBE] a los 20 s %s en %s, %s, habitación %s" % [unit.entity_id, unit.global_position,
			Posture.Stance.keys()[unit.posture.stance], lab.building.room_at(unit.global_position)])
	quit()

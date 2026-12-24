extends SceneTree

## Diagnóstico del despeje (JUG-043): cuatro azules entran en la casa del laboratorio y, cada medio
## segundo, se anota de cada uno dónde está, hacia dónde mira y apunta, a qué paso va y qué cree que
## hace (RoomClearing.describe); cada segundo, una captura desde arriba con el techo oculto.
## Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/diagnose_clearing.gd -- <carpeta> [tactica|agresiva|clic] [n]
## Escribe <carpeta>/diag.txt y <carpeta>/t%03d.png.
## Quien debería andar y no avanza sale como ATASCO, con lo que lo retiene, sus choques y la evitación.
## DIAG_AGENTS=1 añade cada medio segundo la velocidad de evitación del servidor de cada uno;
## DIAG_SEED=<n> cambia la semilla del combate; DIAG_EXPERIMENT=<entity_id> le apaga la evitación a los 920 pasos (así se aisló D227).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const EXTRA: Array[Vector3] = [Vector3(-4.5, 0, -9), Vector3(-0.5, 0, -10), Vector3(-6, 0, -8), Vector3(1, 0, -8)]
const TARGET: Vector3 = Vector3(-2.5, 0, 0.5)
const SECONDS: float = 60.0


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode: String = args[1] if args.size() > 1 else "tactica"
	var count: int = int(args[2]) if args.size() > 2 else 4
	var lab: LabHouse = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	if OS.has_environment("DIAG_SEED"):
		lab.reseed(int(OS.get_environment("DIAG_SEED")))
	for i in range(2, count):
		lab.spawn_soldier(Lab.FACTION_ID, EXTRA[i - 2], Vector3.BACK)
	lab.tactical_camera.use_orthographic(16.0)
	lab.tactical_camera.center_on(Vector3(-1, 0, -2.5))
	for i in 30:
		await physics_frame
	var ids: Array[String] = []
	for unit in lab.player_units:
		ids.append(unit.entity_id)
	lab.selection.select_squad(lab.squads.squad_of(ids[0]), false)
	match mode:
		"clic":
			lab.command_input._issue_move(TARGET)
		"agresiva":
			lab.building_menu.open_at(lab.building, TARGET, Vector2(640, 360))
			lab.building_menu.choose(2)
		_:
			lab.building_menu.open_at(lab.building, TARGET, Vector2(640, 360))
			lab.building_menu.choose(1)
	var lines: PackedStringArray = []
	lab.dispatcher.message.connect(func(text: String) -> void:
		lines.append("    [%5.1f] %s" % [lab.clock.tick / 60.0, text]))
	lab.explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		var hit: PackedStringArray = []
		for unit in lab.player_units:
			if report.blast_ids.has(unit.entity_id) or report.hits_on(unit.entity_id) > 0:
				hit.append("%s en %s" % [unit.entity_id, unit.global_position])
		lines.append("    [%5.1f] explosión en %s; azules alcanzados: %s" % [lab.clock.tick / 60.0, report.origin, hit]))
	var previous: Dictionary = {}
	var safe: Dictionary = {}
	for unit in lab.player_units:
		var id := unit.entity_id
		unit.locomotion.agent.velocity_computed.connect(func(v: Vector3) -> void: safe[id] = [lab.clock.tick, v])
	for tick in roundi(SECONDS * 60):
		await physics_frame
		if tick == 920 and OS.has_environment("DIAG_EXPERIMENT"):
			for unit in lab.player_units:
				if unit.entity_id == OS.get_environment("DIAG_EXPERIMENT"):
					unit.locomotion.agent.avoidance_enabled = false
		if tick % 30 == 0:
			lines.append("t=%5.1f" % (tick / 60.0))
			for unit in lab.player_units:
				var position := unit.global_position
				var last: Vector3 = previous.get(unit.entity_id, position)
				previous[unit.entity_id] = position
				var facing := unit.get_facing()
				lines.append("  %s %-16s (%5.2f,%5.2f) mira %4.0f° vel %.2f %s%s %s | %s" % [unit.entity_id,
					lab.building.display_name_of(lab.building.room_at(position)), position.x, position.z,
					rad_to_deg(atan2(facing.x, -facing.z)), GroundMath.flat_distance(position, last) * 2.0,
					WeaponComponent.Carry.keys()[unit.weapon.carry_target()],
					" disparando" if unit.fire_control.is_busy() else "",
					"orden" if lab.dispatcher.has_player_order(unit.entity_id) else "libre",
					lab.clearing.describe(unit.entity_id)])
				if OS.has_environment("DIAG_AGENTS"):
					lines.append("      agente: anda %s espera %s turno %s pide %s servidor %s" % [unit.locomotion.is_moving,
						unit.locomotion.held, unit.locomotion.wait_turn, unit.locomotion.agent.velocity,
						NavigationServer3D.agent_get_velocity(unit.locomotion.agent.get_rid())])
				# Quien tiene que andar y no avanza: por qué.
				if unit.locomotion.is_moving and GroundMath.flat_distance(position, last) < 0.1:
					var locomotion := unit.locomotion
					lines.append("      ATASCO: destino %s siguiente %s quiere %s espera %s turno %s puerta %s rumbo %s frena %s" % [
						locomotion.target, locomotion.agent.get_next_path_position(), locomotion.agent.velocity,
						locomotion.held, locomotion.wait_turn, unit.door_hold, locomotion.heading, locomotion.is_braking()])
					var hits: PackedStringArray = []
					for c in unit.get_slide_collision_count():
						var collision := unit.get_slide_collision(c)
						hits.append("%s en %s" % [(collision.get_collider() as Node).name, collision.get_position()])
					lines.append("      cuerpo: vel %s choques %s segura %s (tick %d) directo %s" % [unit.velocity, hits,
						safe.get(unit.entity_id, [0, Vector3.ZERO])[1], safe.get(unit.entity_id, [0, Vector3.ZERO])[0], lab.clock.tick])
					var map := unit.locomotion.agent.get_navigation_map()
					for rid in NavigationServer3D.map_get_agents(map):
						var at := NavigationServer3D.agent_get_position(rid)
						if GroundMath.flat_distance(at, position) < 4.0:
							lines.append("      agente en servidor: %s r %.2f evita %s vel %s pausa %s" % [at,
								NavigationServer3D.agent_get_radius(rid), NavigationServer3D.agent_get_avoidance_enabled(rid),
								NavigationServer3D.agent_get_velocity(rid), NavigationServer3D.agent_get_paused(rid)])
					for other in lab.units:
						if other != unit and GroundMath.flat_distance(other.global_position, position) < 6.0:
							lines.append("      cerca: %s %s agente %s evita %s" % [other.entity_id, other.global_position,
								other.locomotion.agent.velocity, other.locomotion.agent.avoidance_enabled])
		if tick % 60 == 0:
			await _shot(lab, out_dir.path_join("t%03d.png" % (tick / 60)))
		var busy := false
		for unit in lab.player_units:
			busy = busy or lab.dispatcher.has_player_order(unit.entity_id)
		if not busy and tick > 120:
			lines.append("fin a %.1f s" % (tick / 60.0))
			await _shot(lab, out_dir.path_join("t%03d.png" % (tick / 60 + 1)))
			break
	var file := FileAccess.open(out_dir.path_join("diag.txt"), FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	quit()


func _shot(lab: LabHouse, file: String) -> void:
	await process_frame
	lab.building.set_roof_hidden(true)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)

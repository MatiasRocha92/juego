extends SceneTree

## Prueba de estrés de la destrucción (con ventana: mide también el dibujo). En el laboratorio de
## destrucción dispara una salva de artillería y morteros contra todas las casas, una cada pocos
## cuadros, y espera a que todo se asiente. Cada segundo imprime el peor cuadro y su reparto
## (física, servicio de estructuras, cascotes, lanzar el horneado), las llamadas de dibujo, los
## cuerpos rígidos, escombros, cascotes en el aire y horneados.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/stress_destruction.gd -- [disparos] [cuadros entre disparos]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const MORTAR_120: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_120.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var shots := int(args[0]) if args.size() > 0 else 30
	var gap := int(args[1]) if args.size() > 1 else 12
	seed(7)
	MapLab.pending_map = MapLab.destruction_lab_map()
	MapLab.pending_structures = MapLab.destruction_lab_houses()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	var service := lab.structures
	var camera := Camera3D.new()
	camera.fov = 60.0
	lab.add_child(camera)
	camera.make_current()
	camera.look_at_from_position(Vector3(0, 30, 45), Vector3(0, 0, -10))
	var targets: Array[Vector3] = []
	for structure in service.structures:
		var box := AABB()
		for i in structure.graph.element_count():
			box = structure.graph.world_box(i) if i == 0 else box.merge(structure.graph.world_box(i))
		targets.append(structure.global_transform * box.get_center())
	var kinds: Array[ExplosiveDefinition] = [ARTILLERY, MORTAR_82, MORTAR_120]
	var fired := 0
	var frame := 0
	var second_worst := 0.0
	var second_parts := ""
	var overall_worst := 0.0
	var slow_frames := 0
	var total_frames := 0
	var last := Time.get_ticks_usec()
	var quiet := 0
	var blast_log: Array[String] = []
	while frame < 60 * 60:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		frame += 1
		total_frames += 1
		if ms > 33.0:
			slow_frames += 1
		if ms > second_worst:
			second_worst = ms
			second_parts = "física %.1f · estructuras %.1f · cascotes %.1f · horneado %.1f · proceso %.1f" % [
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, service.last_physics_usec / 1000.0,
				service.fragments.last_usec / 1000.0, lab.last_bake_call_usec / 1000.0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0]
			lab.last_bake_call_usec = 0
		overall_worst = maxf(overall_worst, ms)
		if fired < shots and frame % gap == 0:
			var target := targets[randi() % targets.size()] + Vector3(randf_range(-4, 4), randf_range(-2, 3), randf_range(-4, 4))
			var t0 := Time.get_ticks_usec()
			var t_structures := service.blast_usec_total
			var t_craters := lab.craters.usec_total
			lab.explosions.detonate(kinds[fired % kinds.size()], target)
			blast_log.append("%.1f (edificios %.1f, cráter %.1f)" % [(Time.get_ticks_usec() - t0) / 1000.0,
				(service.blast_usec_total - t_structures) / 1000.0, (lab.craters.usec_total - t_craters) / 1000.0])
			fired += 1
		if frame % 60 == 0:
			print("[STRESS] s%02d peor %.1f ms (%s) · fps %.0f · dibujo %d · rígidos %d · escombros %d · cascotes %d/%d · horneados %d · objetos %d" % [
				frame / 60, second_worst, second_parts, Performance.get_monitor(Performance.TIME_FPS),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), service.active_debris(), service.rubble_count(),
				service.fragments.flying_count(), service.fragments.fragment_count(), lab.nav_rebakes,
				Performance.get_monitor(Performance.OBJECT_COUNT)])
			second_worst = 0.0
			if fired >= shots and service.is_settled() and not lab.navigation_region.is_baking():
				quiet += 1
				if quiet >= 3:
					break
			else:
				quiet = 0
	print("[STRESS] coste de cada detonación (ms): %s" % ", ".join(blast_log))
	await _steady(lab, "asentado")
	for node in service._rubble:
		if is_instance_valid(node):
			node.queue_free()
	await _steady(lab, "sin escombros")
	for unit in lab.units.duplicate():
		if is_instance_valid(unit):
			unit.process_mode = Node.PROCESS_MODE_DISABLED
	await _steady(lab, "sin escombros ni soldados")
	print("[STRESS] total: %d disparos, %d cuadros, %d de más de 33 ms (%.0f %%), peor %.1f ms" % [fired, total_frames, slow_frames,
		100.0 * slow_frames / maxf(total_frames, 1), overall_worst])
	quit()


## Física y proceso medios durante dos segundos.
func _steady(lab: MapLab, label: String) -> void:
	var physics := 0.0
	var process := 0.0
	for i in 120:
		await process_frame
		physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		process += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	print("[STRESS] %s: física media %.1f ms · proceso medio %.1f ms · dibujo %d" % [label, physics / 120.0, process / 120.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])

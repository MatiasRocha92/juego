extends SceneTree

## JUG-066 (D250): granada RGD-5 junto a dos azules en el campo de pruebas: a uno (a 0,6 m) le
## arranca la media pierna izquierda (forzado: amputate) y al otro (a 4,5 m) lo derriba. Capturas
## en varios momentos. Uso:
##   Godot --resolution 960x720 --path . --script res://tools/capture_amputation.gd -- <carpeta existente> [zona]
## Guarda amputacion_<zona>_<segundos>.png y derribo_<segundos>.png.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const RGD5: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_rgd5.tres")
const SPOT: Vector3 = Vector3(-12, 0, -50)
const MOMENTS: Array[float] = [0.0, 0.3, 0.8, 2.0, 4.0]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var zone: String = args[1] if args.size() > 1 else "shin_left"
	var lab: Lab = LAB_FIELD_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.contact_search.enabled = false
	for unit in lab.units:
		if unit.faction_id != Lab.FACTION_ID:
			unit.global_position += Vector3(0, 0, 200)
	var blues: Array[Soldier] = []
	for unit in lab.units:
		if unit.faction_id == Lab.FACTION_ID:
			blues.append(unit)
	for i in range(2, blues.size()):
		blues[i].global_position = Vector3(30 + i * 1.5, 0, -45)
	var maimed := blues[0]
	var knocked := blues[1]
	maimed.global_position = SPOT
	maimed.face(Vector3.LEFT)
	knocked.global_position = SPOT + Vector3(0, 0, 4.5)
	knocked.face(Vector3.LEFT)
	knocked.health.invulnerable = true
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 40.0
	lab.add_child(camera)
	camera.look_at_from_position(SPOT + Vector3(-4.5, 1.6, 2.2), SPOT + Vector3(0, 0.5, 1.2))
	camera.make_current()
	for i in 10:
		await physics_frame
	# La granada a la izquierda de sus pies (lado de la pierna izquierda al mirar a −X: +Z... se
	# toma la del lado que diga `zone`). La explosión real y, además, la amputación forzada (la
	# real sale el 60 % a menos de 1 m).
	var blast := SPOT + Vector3(0.1, 0, -0.6 if zone.ends_with("_right") else 0.6)
	lab.explosions.detonate(RGD5, blast)
	if maimed.health.amputations.is_empty():
		maimed.health.amputate(zone, blast + Vector3.UP * ExplosionService.ORIGIN_LIFT)
	var start := lab.clock.tick
	var next := 0
	while next < MOMENTS.size():
		await physics_frame
		var seconds := float(lab.clock.tick - start) / SimulationClock.TICKS_PER_SECOND
		if seconds < MOMENTS[next]:
			continue
		await _shot(out_dir.path_join("amputacion_%s_%02d.png" % [zone, roundi(MOMENTS[next] * 10)]))
		for piece in lab.find_children("AmputatedPiece*", "RigidBody3D", true, false):
			print("[PIECE] %.1f s: %s v=%s" % [seconds, (piece as RigidBody3D).global_position, (piece as RigidBody3D).linear_velocity])
		next += 1
	# El cuerpo tendido (el ragdoll) no está donde el nodo del soldado.
	var body := maimed.global_position
	var rag := maimed.visual().ragdoll() if maimed.visual() != null else null
	if rag != null:
		body = rag.hips.global_position
	camera.look_at_from_position(body + Vector3(-1.4, 1.3, 1.2), body + Vector3(0, -0.1, 0))
	await _shot(out_dir.path_join("amputacion_%s_cerca.png" % zone))
	for piece in lab.find_children("AmputatedPiece*", "RigidBody3D", true, false):
		var at := (piece as RigidBody3D).global_position
		camera.look_at_from_position(at + Vector3(-0.9, 0.8, 0.6), at)
		await _shot(out_dir.path_join("amputacion_%s_trozo.png" % zone))
	print("[AMPUTATION] %s amputaciones=%s estado=%s; derribado=%s" % [maimed.entity_id, maimed.health.amputations.keys(),
		maimed.health.describe(), knocked.concussion.knockdowns])
	quit()


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s" % file.get_file())

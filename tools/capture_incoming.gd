extends SceneTree

## JUG-260: un 155 de fuego indirecto que llega desde un costado, en cámara lenta: el proyectil que se ve caer en las
## últimas décimas y la explosión orientada por la trayectoria. Uso (con ventana):
##   Godot --resolution 1280x720 --fixed-fps 60 --path . --script res://tools/capture_incoming.gd -- <carpeta> [s=<forma>]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
## JUG-262, arg `air`: el de espoleta de proximidad (y al final una foto desde arriba de la marca en el suelo).
const A155_AIR: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155_airburst.tres")
const MOMENTS: Array[float] = [-0.3, -0.2, -0.1, -0.04, 0.05, 0.3, 1.0, 2.0]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(out)
	for a in args:
		if a.begins_with("s="):
			ExplosionEffect.forced_style = int(a.substr(2))
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var point := lab.map.on_ground(Vector3(14, 0, 12))
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	# De costado a la trayectoria (llega desde +x): se ve bajar en diagonal.
	camera.look_at_from_position(point + Vector3(4, 6, 34), point + Vector3(4, 12, 0))
	camera.make_current()
	for i in 20:
		await process_frame
	var weapon := A155_AIR if args.has("air") else A155
	var shells := lab.indirect_fire.fire(weapon, point, Vector3.RIGHT, "captura")
	var shell := shells[0]
	var impact_tick := shell.impact_tick
	while lab.clock.tick < impact_tick - 30:
		await physics_frame
	Engine.time_scale = 0.02
	for moment in MOMENTS:
		while true:
			var now := (float(lab.clock.tick) + Engine.get_physics_interpolation_fraction() - impact_tick) / SimulationClock.TICKS_PER_SECOND
			if now >= moment:
				break
			Engine.time_scale = 0.02 if moment < 0.6 else 0.5
			await process_frame
		Engine.time_scale = 0.0001
		await RenderingServer.frame_post_draw
		var path := out.path_join("llegada_%+05dms.png" % roundi(moment * 1000.0))
		root.get_texture().get_image().save_png(path)
		print("[CAPTURE] %s, cuerpos dibujados %d" % [path, lab.incoming_view.shown_count])
	if args.has("air"):
		Engine.time_scale = 1.0
		for i in 60 * 14:
			await process_frame
		camera.look_at_from_position(point + Vector3(0.5, 30, 6), point)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("marca_arriba.png"))
		print("[CAPTURE] marca: %d picaduras" % lab.craters.airburst_marks)
	if lab.explosions.last_effect != null:
		print("[CAPTURE] forma %s, eje %s, llegada %s" % [lab.explosions.last_effect.style_name(), lab.explosions.last_effect.axis, shell.incoming()])
	Engine.time_scale = 1.0
	ExplosionEffect.forced_style = -1
	quit()

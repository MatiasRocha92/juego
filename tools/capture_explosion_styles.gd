extends SceneTree

## JUG-259: una explosión de 155 mm de cada forma (ExplosionEffect.Style) en el laboratorio de explosiones, vista baja,
## a varios tiempos. Uso (con ventana):
##   Godot --resolution 1280x720 --fixed-fps 60 --path . --script res://tools/capture_explosion_styles.gd -- <carpeta> [w=<id>] [s=<forma>,<forma>…] [libre=<cuántas>: al azar, como en la partida] [corto: cuatro momentos] [near] [late]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MOMENTS: Array[float] = [0.05, 0.15, 0.3, 0.6, 1.0, 1.6, 2.5, 4.0]
## JUG-261, arg `late`: cómo se aclara el hollín.
const LATE_MOMENTS: Array[float] = [1.0, 2.5, 4.0, 6.0, 8.0, 10.0, 13.0, 16.0]

var _weapon: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	DirAccess.make_dir_recursive_absolute(out)
	var styles: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
	for a in args:
		if a.begins_with("w="):
			_weapon = load("res://content/definitions/weapons/explosive_%s.tres" % a.substr(2))
		if a.begins_with("s="):
			styles.clear()
			for one in a.substr(2).split(","):
				styles.append(int(one))
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	# Ocultar los paneles: solo la explosión.
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var point := lab.map.on_ground(Vector3(14, 0, 12))
	var camera := Camera3D.new()
	camera.fov = 50.0
	lab.add_child(camera)
	camera.look_at_from_position(point + Vector3(-26, 5, 24), point + Vector3(0, 6, 0))
	# `near`: de cerca (el detalle del humo).
	if args.has("near"):
		camera.look_at_from_position(point + Vector3(-13, 2.5, 12), point + Vector3(0, 4, 0))
	for a in args:
		if a.begins_with("libre="):
			styles.clear()
			for i in int(a.substr(6)):
				await _sequence(lab, point, out, "libre%02d" % i, camera)
	for st in styles:
		ExplosionEffect.forced_style = st
		await _sequence(lab, point, out, ExplosionEffect.STYLE_NAMES[st], camera)
	ExplosionEffect.forced_style = -1
	Engine.time_scale = 1.0
	quit()


func _sequence(lab: MapLab, point: Vector3, out: String, label: String, camera: Camera3D) -> void:
	lab.gas.clear()
	lab.smoke_volumes.clear()
	camera.make_current()
	for i in 20:
		await process_frame
	Engine.time_scale = 0.05
	lab.explosions.detonate(_weapon, point)
	print("[CAPTURE] forma %s, columna %.1f m" % [lab.explosions.last_effect.style_name(), lab.explosions.last_effect.column_m])
	var age := 0.0
	var args := OS.get_cmdline_user_args()
	SmokeFluid.soot_greying = not args.has("nogrey")
	var moments: Array[float] = LATE_MOMENTS if args.has("late") else ([0.05, 0.2, 0.45, 0.8, 1.3, 3.0] as Array[float] if args.has("corto") else MOMENTS)
	for moment in moments:
		Engine.time_scale = 0.05 if moment < 0.6 else (0.5 if moment < 4.5 else 1.0)
		while age < moment:
			await process_frame
			age += root.get_process_delta_time()
		Engine.time_scale = 0.0001
		await RenderingServer.frame_post_draw
		var path := out.path_join("%s_%04dms.png" % [label, roundi(moment * 1000.0)])
		root.get_texture().get_image().save_png(path)
	Engine.time_scale = 1.0
	for i in 20 if args.has("corto") else 120:
		await process_frame
	print("[CAPTURE] %s listo" % label)

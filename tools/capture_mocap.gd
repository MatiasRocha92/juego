extends SceneTree

## JUG-026: el clip de hoy (izquierda) y el de captura de movimiento (derecha) en el modelo del
## juego (assets/characters/lab/soldier_<lado>_mocap.glb, de tools/retarget_mocap.py), de lado y de
## tres cuartos, en varias fases del ciclo. Sin fusil (se ajusta después). Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_mocap.gd -- <carpeta> <clip actual> <clip mocap> [azul|rojo] [fases]
## Guarda mocap_<clip mocap>_<lado>_<vista>_<fase>.png. Con <lado> juego_azul o juego_rojo compara el GLB
## del juego antes de D207 (copia en assets/characters/lab/soldier_<side>_old.glb, izquierda) con el de
## ahora (derecha); los dos clips pueden tener el mismo nombre.

const SCENES: Dictionary = {"azul": "res://assets/characters/lab/soldier_blue_mocap.glb",
	"rojo": "res://assets/characters/lab/soldier_red_mocap.glb"}
const GAME_SCENES: Dictionary = {"juego_azul": ["res://assets/characters/lab/soldier_blue_old.glb",
	"res://assets/characters/soldier_blue.glb"], "juego_rojo": ["res://assets/characters/lab/soldier_red_old.glb",
	"res://assets/characters/soldier_red.glb"]}
## JUG-027: en los GLB del juego el fusil va aparte, en el hueso Weapon como en SoldierVisual.
const RIFLES: Dictionary = {"juego_azul": "res://assets/characters/rifle_blue.glb",
	"juego_rojo": "res://assets/characters/rifle_red.glb"}
const VIEWS: Dictionary = {"lado": Vector3(4.2, 1.0, 0.0), "tres_cuartos": Vector3(3.2, 1.3, -3.0),
	"derecha": Vector3(-3.2, 1.3, -3.0), "arriba": Vector3(1.2, 4.2, 0.0)}
const SPACING: float = 1.1


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	var clips: Array[String] = [args[1], args[2]]
	var side: String = args[3] if args.size() > 3 else "azul"
	var phases := int(args[4]) if args.size() > 4 else 4
	var world := Node3D.new()
	root.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	light.shadow_enabled = true
	world.add_child(light)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.62, 0.68, 0.74)
	environment.environment.ambient_light_color = Color(0.7, 0.7, 0.72)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.add_child(environment)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20, 20)
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)
	var players: Array[AnimationPlayer] = []
	for i in 2:
		var path: String = GAME_SCENES[side][i] if GAME_SCENES.has(side) else SCENES[side]
		var model := (load(path) as PackedScene).instantiate() as Node3D
		world.add_child(model)
		model.position = Vector3(0, 0, (i - 0.5) * 2.0 * SPACING)
		var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if not player.has_animation(clips[i]):
			push_error("sin clip %s" % clips[i])
			quit(1)
			return
		player.play(clips[i])
		players.append(player)
		if RIFLES.has(side):
			_attach_rifle(model, RIFLES[side])
	var camera := Camera3D.new()
	camera.fov = 40.0
	world.add_child(camera)
	camera.current = true
	await process_frame
	for phase in phases:
		for player in players:
			var length := player.get_animation(player.current_animation).length
			player.seek(length * phase / float(phases), true)
			player.advance(0.0)
		for view: String in VIEWS:
			camera.global_position = Vector3(0, 0.9, 0) + VIEWS[view]
			camera.look_at(Vector3(0, 0.9, 0), Vector3.UP)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out_dir.path_join("mocap_%s_%s_%s_%d.png" % [clips[1], side, view, phase]))
	print("[MOCAP] %s frente a %s (%s): %d fases" % [clips[1], clips[0], side, phases])
	quit()


## El fusil (modelado en el espacio del cuerpo) en el hueso Weapon: el montaje deshace su reposo.
func _attach_rifle(model: Node3D, path: String) -> void:
	var skeleton := model.find_child("*", true, false) as Skeleton3D
	if skeleton == null:
		for node in model.find_children("*", "Skeleton3D", true, false):
			skeleton = node as Skeleton3D
	var bone := skeleton.find_bone("Weapon")
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = "Weapon"
	skeleton.add_child(attachment)
	var rifle := (load(path) as PackedScene).instantiate() as Node3D
	rifle.transform = skeleton.get_bone_global_rest(bone).affine_inverse()
	attachment.add_child(rifle)

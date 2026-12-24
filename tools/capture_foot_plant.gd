extends SceneTree

## JUG-022 (F2-5): de cerca, en la rampa de 12° del laboratorio de heridos, un azul quieto de
## través y otro subiendo, con y sin los pies al suelo (FootPlant). Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_foot_plant.gd -- <carpeta> [--off]
## Guarda foot_<on|off>_<quieto|sube>_<n>.png.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const ACROSS: Vector3 = Vector3(16.5, 0, 1)
const UP_FROM: Vector3 = Vector3(12.8, 0, 9)
const UP_TO: Vector3 = Vector3(12.8, 0, -4)
## Para el que sube, más lejos: se ve el cuerpo entero.
const WALK_VIEW: Vector3 = Vector3(-4.0, 1.3, 0.0)
## Las fotos del que sube, al pasar por estas z (las mismas con y sin).
const WALK_SHOTS: Array[float] = [1.5, 0.8, 0.1, -0.6]
const SIDE_VIEW: Vector3 = Vector3(2.6, 0.1, 0.0)
## Delante del quieto (mira al oeste): se ve un pie más alto que el otro.
const FRONT_VIEW: Vector3 = Vector3(-2.2, 0.15, 0.0)


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	FootPlant.enabled = not args.has("--off")
	SoldierVisual.animation_lod_enabled = false
	var tag := "on" if FootPlant.enabled else "off"
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.hud.set("visible", false)
	var space := lab.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(ACROSS + Vector3.UP * 5.0, ACROSS + Vector3.DOWN, 1))
	var still := lab.spawn_soldier(Lab.FACTION_ID, hit["position"], Vector3.LEFT)
	var walker := lab.spawn_soldier(Lab.FACTION_ID, UP_FROM, Vector3.FORWARD)
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	camera.current = true
	for i in 60:
		await process_frame
	# Quieto de través: de frente (se ve un pie más alto que el otro) y de lado.
	await _shot(camera, still, FRONT_VIEW, out_dir.path_join("foot_%s_quieto_0.png" % tag))
	await _shot(camera, still, SIDE_VIEW, out_dir.path_join("foot_%s_quieto_1.png" % tag))
	walker.move_to(UP_TO)
	var shot := 0
	for frame in 400:
		await process_frame
		if shot < WALK_SHOTS.size() and walker.global_position.z < WALK_SHOTS[shot]:
			await _shot(camera, walker, WALK_VIEW, out_dir.path_join("foot_%s_sube_%d.png" % [tag, shot]))
			shot += 1
	quit()


func _shot(camera: Camera3D, unit: Soldier, offset: Vector3, path: String) -> void:
	var center := unit.global_position + Vector3.UP * 0.35
	camera.global_position = center + offset
	camera.look_at(center, Vector3.UP)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s" % path)

extends SceneTree

## JUG-024: un azul de rodillas, de cuerpo entero, de lado y de frente; en llano y de través en
## la rampa del laboratorio de heridos (rodilla y pies sobre el suelo real). Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_kneel.gd -- <carpeta> [--off]
## Guarda kneel_<on|off>_<llano|rampa>_<vista>.png.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const SPOTS: Dictionary = {"llano": Vector3(-4, 0, 10), "rampa": Vector3(16.5, 0, 1)}
const VIEWS: Dictionary = {"lado": Vector3(0.0, 0.25, 2.6), "frente": Vector3(-2.6, 0.25, 0.0)}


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
	lab.postures.enabled = false
	var space := lab.get_world_3d().direct_space_state
	var units: Dictionary = {}
	for spot: String in SPOTS:
		var at: Vector3 = SPOTS[spot]
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5.0, at + Vector3.DOWN, 1))
		var unit := lab.spawn_soldier(Lab.FACTION_ID, hit["position"], Vector3.LEFT)
		units[spot] = unit
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	camera.current = true
	for i in 60:
		await process_frame
	for spot: String in units:
		(units[spot] as Soldier).posture.request(Posture.Stance.CROUCHED)
	for i in 180:
		await process_frame
	for spot: String in units:
		var unit: Soldier = units[spot]
		print("[KNEEL] %s %s clip %s · postura: %s" % [tag, spot, unit.visual().active_animation(), unit.posture.blocked_reason])
		for view: String in VIEWS:
			var center := unit.global_position + Vector3.UP * 0.45
			camera.global_position = center + VIEWS[view]
			camera.look_at(center, Vector3.UP)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out_dir.path_join("kneel_%s_%s_%s.png" % [tag, spot, view]))
	quit()

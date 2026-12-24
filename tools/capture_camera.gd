extends SceneTree

## D195: cómo se ve el campo con la cámara en perspectiva, en el zoom más cercano, el de
## partida y el más lejano. Uso:
##   Godot --resolution 1600x900 --path . --script res://tools/capture_camera.gd -- <carpeta_destino>
## Guarda camera_near.png, camera_default.png y camera_far.png, con el pivote sobre los azules
## a los 3 s de empezar.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const SHOTS: Dictionary = {
	"camera_near.png": TacticalCamera.MIN_DISTANCE,
	"camera_default.png": TacticalCamera.DEFAULT_DISTANCE,
	"camera_far.png": TacticalCamera.MAX_DISTANCE,
}

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for i in 180:
		await physics_frame
	var center := Vector3.ZERO
	var count := 0
	for unit: Soldier in lab.units:
		if unit.faction_id == Lab.FACTION_ID:
			center += unit.global_position
			count += 1
	lab.tactical_camera.center_on(center / maxf(count, 1.0))
	for file_name: String in SHOTS:
		lab.tactical_camera.distance = SHOTS[file_name]
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := _out_dir.path_join(file_name)
		var error := root.get_texture().get_image().save_png(path)
		var visual := lab.units[0].visual()
		print("[CAPTURE] %s -> %s (a %.0f m, %.0f°, %s de alto %.0f px)" % [path, error_string(error),
			SHOTS[file_name], lab.tactical_camera.pitch_degrees(), lab.units[0].entity_id,
			visual.screen_height(lab.tactical_camera.camera)])
	quit()

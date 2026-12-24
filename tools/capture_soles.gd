extends SceneTree

## JUG-025: de cerca y a ras de suelo, un azul andando en llano y otro cruzando un bordillo de
## 4 cm (una losa que pone la herramienta), con y sin FootPlant: la suela, sobre el suelo. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_soles.gd -- <carpeta> [--off]
## Guarda soles_<on|off>_<llano|bordillo>_<n>.png.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const FLAT_FROM: Vector3 = Vector3(-8, 0, 10)
const CURB_FROM: Vector3 = Vector3(-4, 0, 10)
const CURB_CENTER: Vector3 = Vector3(-4, 0.02, 4)
const CURB_SIZE: Vector3 = Vector3(4, 0.04, 2)
## Las fotos, al pasar por estas z (las mismas con y sin).
const SHOTS: Array[float] = [5.4, 5.0, 3.4, 3.0]
const VIEW: Vector3 = Vector3(2.4, 0.05, 0.0)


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
	var curb := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = CURB_SIZE
	shape.shape = box
	curb.add_child(shape)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = CURB_SIZE
	mesh.mesh = box_mesh
	curb.add_child(mesh)
	lab.add_child(curb)
	curb.global_position = CURB_CENTER
	var camera := Camera3D.new()
	camera.fov = 35.0
	root.add_child(camera)
	camera.current = true
	for case: Array in [["llano", FLAT_FROM], ["bordillo", CURB_FROM]]:
		var from: Vector3 = case[1]
		var unit := lab.spawn_soldier(Lab.FACTION_ID, from, Vector3.FORWARD)
		for i in 30:
			await physics_frame
		unit.move_to(from + Vector3(0, 0, -12))
		var shot := 0
		for i in 600:
			await process_frame
			if shot >= SHOTS.size() or not unit.locomotion.is_moving:
				break
			if unit.global_position.z <= SHOTS[shot]:
				var center := unit.global_position + Vector3.UP * 0.3
				camera.global_position = center + VIEW
				camera.look_at(center, Vector3.UP)
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out_dir.path_join("soles_%s_%s_%d.png" % [tag, case[0], shot]))
				shot += 1
		print("[SOLES] %s %s: %d fotos" % [tag, case[0], shot])
	quit()

extends SceneTree

## ART-011: la recarga real en Godot (WeaponComponent recarga y SoldierVisual la anima), un
## soldado de cada bando, de perfil, en varios puntos de la recarga. Uso:
##   Godot --path . --resolution 1152x648 --script res://tools/capture_reload.gd -- <carpeta_destino>
## Guarda reload_<bando>_<porcentaje>.png e imprime dónde está el cargador respecto al fusil.

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const MOMENTS: Array[float] = [0.0, 0.2, 0.3, 0.5, 0.7, 0.8, 1.0]

var _out_dir: String
var _lab: LabPosture


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab := LAB.instantiate() as LabPosture
	root.add_child(lab)
	_lab = lab
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.peek.enabled = false
	lab.help_calls.enabled = false
	lab.hud.visible = false
	lab.cover_debug.visible = false
	var blue := lab.player_units[0] as Soldier
	var red := lab.enemy_units()[0] as Soldier
	await _capture(blue, "azul")
	blue.global_position = Vector3(-20, 0, 10)
	await _capture(red, "rojo")
	quit()


func _capture(soldier: Soldier, label: String) -> void:
	soldier.global_position = Vector3(-6, 0, -5)
	# De perfil para la cámara, con el lado izquierdo (el de la recarga) hacia ella.
	soldier.face(Vector3.LEFT)
	for i in 30:
		await physics_frame
	var visual := soldier.get_node("SoldierVisual") as SoldierVisual
	var prop := visual.weapon_prop()
	soldier.weapon.rounds_in_magazine = 0
	soldier.weapon.start_reload()
	var total := soldier.weapon.definition.reload_ticks()
	var tick := 0
	for moment in MOMENTS:
		while tick < roundi(moment * total) - 1:
			await physics_frame
			tick += 1
		await process_frame
		var magazine := prop.global_transform.affine_inverse() * prop.magazine_position()
		print("[CAPTURE] %s %d%%: cargador en %s del fusil, animación %s" % [label, roundi(moment * 100.0),
			magazine, (visual.find_child("AnimationPlayer", true, false) as AnimationPlayer).assigned_animation])
		var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
		print("[CAPTURE]   en %.2f s a x%.2f; hueso Weapon %s" % [player.current_animation_position, player.speed_scale,
			skeleton.get_bone_pose_rotation(skeleton.find_bone("Weapon"))])
		await _save("reload_%s_%d.png" % [label, roundi(moment * 100.0)])


func _save(file_name: String) -> void:
	# De cerca, con la cámara táctica a 45°.
	_lab.tactical_camera.position = Vector3(-6, 1.0, -5.2)
	_lab.tactical_camera.camera.position = Vector3(0, 4.8, 4.8)
	_lab.tactical_camera.use_orthographic(1.4)
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

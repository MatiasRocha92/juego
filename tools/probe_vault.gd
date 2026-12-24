extends SceneTree

## JUG-065: un azul salta el muro bajo de LabVault; por cada tick del salto, el avance, la
## distancia del cuerpo a la línea del muro y la altura y distancia de cadera, rodillas, tobillos y
## boca del fusil (z respecto a la línea media del muro, + al otro lado). Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/probe_vault.gd -- [obstáculo]

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_vault.tscn")
const BONES: Array[String] = ["Hips", "LegLower.L", "Foot.L", "LegLower.R", "Foot.R"]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var obstacle_name: String = args[0] if not args.is_empty() else "LowWall"
	var lab: LabVault = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	var body := lab.obstacle(obstacle_name)
	var line := body.global_position
	var unit: Soldier = lab.player_units[0]
	for other in lab.player_units:
		if other != unit:
			other.global_position += Vector3(15, 0, -15)
	unit.global_position = Vector3(line.x + 0.4, 0, line.z - 4)
	unit.face(Vector3.BACK)
	for i in 5:
		await physics_frame
	unit.move_to(Vector3(line.x - 0.3, 0, line.z + 4))
	for frame in 6 * 60:
		await physics_frame
		await process_frame
		if not unit.locomotion.is_vaulting():
			continue
		var visual := unit.visual()
		var parts: Array[String] = []
		for bone in BONES:
			var p := visual.bone_world(bone)
			parts.append("%s z%+.2f y%.2f" % [bone, p.z - line.z, p.y])
		var muzzle := visual.weapon_prop().muzzle_point() if visual.weapon_prop() != null else Vector3.ZERO
		parts.append("boca z%+.2f y%.2f" % [muzzle.z - line.z, muzzle.y])
		print("[VAULT] t%.3f cuerpo z%+.2f | %s" % [unit.locomotion.vault_progress(), unit.global_position.z - line.z, " | ".join(parts)])
	quit()

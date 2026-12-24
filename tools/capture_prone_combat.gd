extends "res://tools/capture_integrated_gameplay.gd"

## JUG-028: cuerpo a tierra en la partida (con AimPose, FootPlant y la capa superior), un soldado
## de cada bando: apuntando, disparando y recargando, de lado (por la derecha), de frente y desde
## arriba. Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_prone_combat.gd -- <carpeta>
## Guarda prone_<bando>_<momento>_<vista>.png e imprime la altura de la cadera, el pecho y los codos.

const VIEWS: Dictionary = {"derecha": Vector3(-2.6, 0.9, 0.6), "frente": Vector3(0.4, 0.8, 2.6), "arriba": Vector3(0.6, 3.2, 0.2)}
## Terreno abierto del campo: delante, nada que obligue al fusil comprimido.
const SPOT: Vector3 = Vector3(-30, 0, 30)
const RELOAD_MOMENTS: Array[float] = [0.2, 0.4, 0.6, 0.8]


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	_lab = FIELD.instantiate() as Lab
	root.add_child(_lab)
	await _lab.ready_for_commands
	_lab.reseed(20261020)
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek, _lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)
	for actor: Soldier in _lab.units:
		actor.stop()
		actor.visible = false
	(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	_lab.get_node("FieldToolsLayer").hide()
	_lab.cover_debug.visible = false
	_lab.sight_debug.visible = false
	_label = Label.new()
	_label.position = Vector2(20, 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	root.add_child(_label)
	for faction in ["A", "B"]:
		var unit := _lab.spawn_soldier(faction, SPOT, Vector3.BACK)
		await _wait(4)
		unit.posture.request(Posture.Stance.PRONE)
		print("[PRONE] %s pide tendido: %s" % [faction, unit.posture.blocked_reason])
		await _wait(90)
		unit.weapon.hold_aim(_lab.clock.tick + 2000)
		await _wait(40)
		await _views(unit, faction + "_aim")
		unit.visual()._on_shot_fired(Vector3.ZERO, Vector3.ZERO)
		await _wait(2)
		await _views(unit, faction + "_fire")
		await _wait(30)
		unit.weapon.rounds_in_magazine = 0
		unit.weapon.start_reload()
		var total := unit.weapon.definition.reload_ticks()
		var tick := 0
		for moment in RELOAD_MOMENTS:
			while tick < roundi(moment * total):
				await physics_frame
				tick += 1
			await _views(unit, faction + "_reload%d" % roundi(moment * 100.0))
		unit.visible = false
	quit()


func _views(unit: Soldier, label: String) -> void:
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var heights: Array[String] = []
	for bone_name in ["Hips", "Chest", "ArmLower.L", "ArmLower.R", "Hand.L", "Hand.R", "Weapon"]:
		var point := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
		var local := unit.global_transform.affine_inverse() * point
		heights.append("%s (%.2f, %.2f, %.2f)" % [bone_name, local.x, local.y, local.z])
	print("[PRONE] %s %s (listo %s, recargando %s, comprimido %s): %s" % [label, unit.visual().active_animation(),
		unit.weapon.is_aim_ready(), unit.weapon.is_reloading(), unit.weapon.carry_state(), ", ".join(heights)])
	var camera := _lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.6
	for view: String in VIEWS:
		# Mira hacia +Z del mundo (BACK): su derecha es -X.
		camera.global_position = unit.global_position + VIEWS[view]
		camera.look_at(unit.global_position + Vector3(0, 0.2, 0.3), Vector3.UP)
		_label.text = "%s · %s · %s" % [label, unit.visual().active_animation(), view]
		await _save(label + "_" + view)

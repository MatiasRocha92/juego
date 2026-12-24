extends "res://tools/capture_integrated_gameplay.gd"

## JUG-029: bajar al suelo y levantarse en la partida, un soldado de cada bando, de lado:
## - `dive`: esprintando, se tira (Soldier.dive);
## - `walk`: andando, «al suelo» (Soldier.get_down): frena y se tiende;
## - `up`: tendido, se levanta.
## Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_prone_transitions.gd -- <carpeta> [A|B]
## Guarda trans_<bando>_<caso>_<nn>.png cada FRAME_TICKS y, por cuadro, imprime la posición del
## nodo, la altura de la cadera y lo más bajo y lo más alto de pies, rodillas y manos sobre el suelo.

const SPOT: Vector3 = Vector3(-30, 0, 20)
const FRAME_TICKS: int = 6
const PROBE_BONES: Array[String] = ["Hips", "Foot.L", "Foot.R", "LegLower.L", "LegLower.R", "Hand.L", "Hand.R", "Chest", "Head"]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	var sides: Array = [args[1]] if args.size() > 1 else ["A", "B"]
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
	for faction: String in sides:
		# Esprintando hacia +Z: se tira a los 8 m.
		var unit := _lab.spawn_soldier(faction, SPOT, Vector3.BACK)
		await _wait(10)
		unit.locomotion.move_to(SPOT + Vector3(0, 0, 30), Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
		while unit.global_position.z < SPOT.z + 8.0:
			await physics_frame
		unit.dive()
		await _film(unit, faction + "_dive", 24)
		await _wait(30)
		# Levantarse desde el tendido.
		unit.posture.request(Posture.Stance.STANDING)
		print("[TRANS] %s pide de pie: %s" % [faction, unit.posture.blocked_reason])
		await _film(unit, faction + "_up", 24)
		# Andando hacia +Z, se para y se tiende.
		unit.locomotion.move_to(unit.global_position + Vector3(0, 0, 30), Locomotion.ARRIVE_DISTANCE, Locomotion.TACTICAL_SPEED)
		await _wait(120)
		# «Al suelo» andando (orden DIVE, D210): frena y se tiende.
		print("[TRANS] %s al suelo andando: «%s»" % [faction, unit.get_down()])
		await _film(unit, faction + "_walk", 30)
		unit.visible = false
	quit()


func _film(unit: Soldier, label: String, frames: int) -> void:
	var camera := _lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.4
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	for index in frames:
		var heights: Array[String] = []
		for bone_name in PROBE_BONES:
			var point := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
			heights.append("%s %.2f" % [bone_name, point.y - unit.global_position.y])
		print("[TRANS] %s %02d tick %d nodo (%.2f, %.2f, %.2f) v %.2f postura %s→%s clip %s: %s" % [label, index,
			_lab.clock.tick, unit.global_position.x, unit.global_position.y, unit.global_position.z,
			GroundMath.flat(unit.velocity).length(), unit.posture.stance, unit.posture.target_stance,
			unit.visual().active_animation(), ", ".join(heights)])
		var player := unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
		print("[TRANS2] %s %02d modelo %.3f esqueleto %.3f Root %.3f reproductor %s %.3f/%.3f x%.2f" % [label, index,
			unit.visual().model_node().global_position.y - unit.global_position.y,
			skeleton.global_position.y - unit.global_position.y,
			skeleton.get_bone_global_pose(skeleton.find_bone("Root")).origin.y,
			player.current_animation, player.current_animation_position, player.current_animation_length, player.speed_scale])
		# De lado, por la izquierda del soldado (mira a +Z: su izquierda es +X).
		camera.global_position = unit.global_position + Vector3(5.0, 0.9, 0.0)
		camera.look_at(unit.global_position + Vector3(0, 0.6, 0), Vector3.UP)
		_label.text = "%s · %02d · %s" % [label, index, unit.visual().active_animation()]
		await _save("trans_%s_%02d" % [label, index])
		for tick in FRAME_TICKS - 1:
			await physics_frame

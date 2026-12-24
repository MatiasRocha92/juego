extends SceneTree

## Captura el laboratorio de heridos (D108) con ventana: un crítico junto a los azules
## (RCP), un abatido (tratamiento y levantarse) y un abatido sobre la rampa (cuerpo
## inclinado). Los heridos se colocan como lo haría el jugador, con `Lab.wound_soldier`; los
## compañeros acuden solos. Uso:
##   Godot --path . --resolution 1152x648 --script res://tools/capture_medical.gd -- <carpeta_destino>
## Guarda medical_cpr_arranging.png, medical_cpr.png, medical_cpr_close.png, medical_cpr_close_side.png, medical_treat.png, medical_getting_up.png, medical_ramp.png y
## medical_call_help.png (D110: abatido pidiendo ayuda).

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const SETTLE_FRAMES: int = 30
const TIMEOUT_FRAMES: int = 60 * 20

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabMedical = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for i in SETTLE_FRAMES:
		await physics_frame
	var critical := _add(lab, Vector3(0, 0, 1), Lab.Casualty.CRITICAL)
	_frame(lab, critical.global_position, 7.0)
	await _wait(func() -> bool: return critical.health.is_cpr_active(), TIMEOUT_FRAMES)
	for i in 45:
		await physics_frame
	# JUG-050: al empezar, el rescatista acomoda al herido boca arriba; después, las compresiones.
	await _save("medical_cpr_arranging.png")
	var critical_visual := critical.get_node("SoldierVisual") as SoldierVisual
	await _wait(func() -> bool: return not critical_visual.is_arranging(), TIMEOUT_FRAMES)
	for i in 30:
		await physics_frame
	for node in lab.units:
		var unit := node as Soldier
		if unit != null and unit.care_victim_id == critical.entity_id and unit.visual().cpr_lean() != null:
			print("[CAPTURE] RCP: inclinación %.0f°, cadera subida %.2f m, IK %.2f" % [unit.visual().cpr_lean().lean_degrees(),
				unit.visual().cpr_lean().rise().length(), unit.visual().cpr_reach().influence])
			var vsk := critical_visual.find_child("Skeleton3D", true, false) as Skeleton3D
			# Las cuatro manos con la pose ya modificada (IK), respecto al esternón.
			var sk := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
			var seen := {}
			var read := func(skeleton: Skeleton3D, who: String) -> void:
				for bone in ["Hand.L", "Hand.R"]:
					seen["%s %s" % [who, bone]] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
			var on_victim := func() -> void: read.call(vsk, "herido")
			var on_rescuer := func() -> void: read.call(sk, "rescatista")
			vsk.skeleton_updated.connect(on_victim)
			sk.skeleton_updated.connect(on_rescuer)
			await process_frame
			await process_frame
			vsk.skeleton_updated.disconnect(on_victim)
			sk.skeleton_updated.disconnect(on_rescuer)
			var sternum := critical_visual.cpr_point()
			for key in seen:
				var at: Vector3 = seen[key]
				print("[CAPTURE]   final %s: altura %.2f, en planta a %.2f del esternón" % [key, at.y, GroundMath.flat_distance(at, sternum)])
	await _save("medical_cpr.png")
	_frame(lab, critical.global_position, 2.5)
	for i in 3:
		await physics_frame
	await _save("medical_cpr_close.png")
	lab.tactical_camera.rotate_yaw(90.0)
	for i in 20:
		await physics_frame
	await _save("medical_cpr_close_side.png")
	lab.tactical_camera.rotate_yaw(-90.0)
	# Bajas, en perspectiva: desde el otro lado del herido (de frente al rescatista) y desde su cabeza.
	var chest_at := critical_visual.cpr_point()
	var across := critical.get_facing().cross(Vector3.UP).normalized()
	var low := Camera3D.new()
	low.fov = 40.0
	lab.add_child(low)
	for shot in [["medical_cpr_low_front.png", across], ["medical_cpr_low_front2.png", -across],
			["medical_cpr_low_head.png", critical.get_facing()]]:
		low.global_position = chest_at + (shot[1] as Vector3) * 2.2 + Vector3.UP * 0.8
		low.look_at(chest_at + Vector3.UP * 0.2, Vector3.UP)
		low.make_current()
		for i in 3:
			await physics_frame
		await _save(shot[0])
	low.queue_free()
	lab.tactical_camera.camera.make_current()
	_frame(lab, critical.global_position, 7.0)
	await _wait(func() -> bool: return critical.health.is_treatment_active(), TIMEOUT_FRAMES)
	for i in 60:
		await physics_frame
	await _save("medical_treat.png")
	await _wait(func() -> bool: return critical.is_capable(), TIMEOUT_FRAMES)
	for i in 30:
		await physics_frame
	await _save("medical_getting_up.png")
	var on_ramp := _add(lab, LabMedical.RAMP_POINT, Lab.Casualty.DOWNED)
	_frame(lab, on_ramp.global_position, 7.0)
	lab.tactical_camera.rotate_yaw(90.0)
	for i in 120:
		await physics_frame
	print("[CAPTURE] inclinación en la rampa: %.1f°" % (on_ramp.get_node("SoldierVisual") as SoldierVisual).tilt_degrees())
	await _save("medical_ramp.png")
	# D110: un abatido sin nadie que acuda, pidiendo ayuda con el brazo.
	lab.care.enabled = false
	var caller := _add(lab, Vector3(-4, 0, 12), Lab.Casualty.DOWNED)
	_frame(lab, caller.global_position, 6.0)
	lab.tactical_camera.rotate_yaw(-90.0)
	await _wait(func() -> bool: return caller.help_gesture, TIMEOUT_FRAMES)
	for i in 40:
		await physics_frame
	print("[CAPTURE] %s" % Hud.describe(caller))
	await _save("medical_call_help.png")
	quit()


func _add(lab: Lab, point: Vector3, kind: Lab.Casualty) -> Soldier:
	var soldier := lab.spawn_soldier(Lab.FACTION_ID, point, Vector3.FORWARD)
	lab.wound_soldier(soldier, kind)
	print("[CAPTURE] %s" % Hud.describe(soldier))
	return soldier


func _frame(lab: Lab, point: Vector3, size: float) -> void:
	lab.tactical_camera.position = Vector3(point.x, 0, point.z)
	lab.tactical_camera.use_orthographic(size)


func _wait(condition: Callable, max_frames: int) -> void:
	for i in max_frames:
		if condition.call():
			return
		await physics_frame


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

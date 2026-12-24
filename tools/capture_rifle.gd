extends SceneTree

## ART-004 (D111): el fusil como objeto aparte, desde la cámara táctica de Godot, de perfil.
## Poses (apuntar, disparar, reposo, andar, correr, agachado apuntando) y la secuencia real:
## cae abatido y el fusil cae con física, se le trata, se levanta y lo recoge. Uso:
##   Godot --path . --resolution 1152x648 --script res://tools/capture_rifle.gd -- <carpeta_destino>
## Guarda rifle_<pose>.png, rifle_dropped.png, rifle_fetch.png, rifle_grab.png, rifle_pickup.png y
## rifle_back_in_hand.png.

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const POSES: Array[Array] = [["aim", 0.0], ["fire", 0.05], ["idle", 0.0], ["walk", 0.25], ["run", 0.25],
	["run", 0.75], ["crouch_aim", 0.0]]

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
	var soldier := lab.player_units[0] as Soldier
	soldier.global_position = Vector3(-6, 0, -5)
	# De perfil para la cámara: mira hacia +X.
	soldier.face(Vector3.RIGHT)
	var visual := soldier.get_node("SoldierVisual") as SoldierVisual
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	visual.set_process(false)
	for i in 20:
		await physics_frame
	for pose: Array in POSES:
		var animation_name: String = pose[0]
		player.play(animation_name, 0.0)
		player.seek(player.get_animation(animation_name).length * float(pose[1]), true)
		await _save("rifle_%s_%d.png" % [animation_name, roundi(float(pose[1]) * 100.0)])
	player.play("idle", 0.0)
	visual.set_process(true)
	for i in 10:
		await physics_frame
	lab.wound_soldier(soldier, Lab.Casualty.DOWNED)
	var prop := visual.weapon_prop()
	for i in 180:
		await physics_frame
	print("[CAPTURE] fusil suelto=%s en reposo=%s a %.2f m del suelo, %.2f m del soldado" % [prop.is_loose(),
		prop.is_resting(), prop.global_position.y, GroundMath.flat_distance(prop.global_position, soldier.global_position)])
	await _save("rifle_dropped.png")
	soldier.health.start_treatment("capture")
	for i in roundi(HealthComponent.TREATMENT_SECONDS * SimulationClock.TICKS_PER_SECOND) + 1:
		await physics_frame
	soldier.health.complete_treatment()
	# D112: camina hasta el fusil, lo toma donde está y lo levanta.
	for i in 600:
		if soldier.recovery.phase == SoldierRecovery.Phase.FETCHING:
			break
		await process_frame
	for i in 12:
		await process_frame
	await _save("rifle_fetch.png")
	for i in 600:
		if not prop.is_loose():
			break
		await process_frame
	print("[CAPTURE] la mano toma el fusil a %.2f m de donde lo pone la animación" % prop.grab_offset.origin.length())
	await _save("rifle_grab.png")
	for i in 14:
		await process_frame
	await _save("rifle_pickup.png")
	for i in 120:
		await process_frame
	print("[CAPTURE] fusil en la mano=%s" % prop.is_held())
	await _save("rifle_back_in_hand.png")
	# D112: el disparo sale de la boca del fusil (trazadora y fogonazo).
	soldier.stop()
	var enemy := lab.enemy_units()[0]
	var shots: Array[Vector3] = []
	soldier.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots.append(soldier.visual_muzzle_point()))
	soldier.attack(enemy)
	for i in 600:
		if shots.size() >= 3:
			break
		await process_frame
	if not shots.is_empty():
		print("[CAPTURE] disparo desde la boca del fusil %s (cuerpo del soldado en %s)" % [shots[-1], soldier.global_position])
	await _save("rifle_shot.png")
	quit()


func _save(file_name: String) -> void:
	# Encuadre fijo sobre el punto del soldado, a 45° y de cerca.
	_lab.tactical_camera.position = Vector3(-6, 0, -5.6)
	_lab.tactical_camera.camera.position = Vector3(0, 4.8, 4.8)
	_lab.tactical_camera.use_orthographic(3.2)
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

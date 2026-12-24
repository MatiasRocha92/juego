extends SceneTree

## ART-008 (D116, D117): posiciones de tiro y fuego en marcha, en el laboratorio de posturas.
## Un azul al descubierto apunta al rojo de pie (postura de combate), de rodillas y tendido;
## otro avanza disparando caminando. Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_positions.gd -- <carpeta_destino>
## Guarda stand.png, kneel.png, prone.png y walk_fire_NN.png (uno cada 0,25 s).

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TOUGH_HEALTH: float = 100000.0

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
	lab.contact_search.enabled = false
	lab.hud.visible = false
	lab.cover_debug.visible = false
	# De costado: el rojo queda a la derecha de la imagen.
	lab.tactical_camera.rotate_yaw(90.0)
	var enemy := lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.health.max_health = TOUGH_HEALTH
	enemy.health.current = TOUGH_HEALTH
	var shooter := lab.spawn_soldier(Lab.FACTION_ID, Vector3(14, 0, -5), Vector3.BACK)
	shooter.health.max_health = TOUGH_HEALTH
	shooter.health.current = TOUGH_HEALTH
	for i in 30:
		await physics_frame
	var ids: Array[String] = [shooter.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.ATTACK, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids,
		enemy.global_position, enemy.entity_id))
	await _wait(40)
	await _shot("stand", shooter)
	shooter.posture.request(Posture.Stance.CROUCHED)
	await _wait(60)
	await _shot("kneel", shooter)
	shooter.posture.request(Posture.Stance.PRONE)
	await _wait(120)
	await _shot("prone", shooter)
	# Fuego en marcha: otro azul avanza por el este con el rojo por delante.
	lab.autonomous_fire.enabled = true
	shooter.stop()
	var hold := lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		["A-SOL-01", "A-SOL-02", shooter.entity_id] as Array[String])
	hold.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	lab.dispatcher.submit(hold)
	var hold_enemy := lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID,
		LabField.HOSTILE_FACTION_ID, [enemy.entity_id] as Array[String])
	hold_enemy.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	lab.dispatcher.submit(hold_enemy)
	var walker := lab.spawn_soldier(Lab.FACTION_ID, Vector3(10, 0, -22), Vector3.BACK)
	await _wait(30)
	var walker_ids: Array[String] = [walker.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		walker_ids, Vector3(10, 0, 6)))
	for n in 16:
		await _wait(15)
		await _shot("walk_fire_%02d" % n, walker)
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(name: String, soldier: Soldier) -> void:
	# De costado (desde el este), a la altura del soldado.
	_lab.tactical_camera.position = Vector3(soldier.global_position.x, 0, soldier.global_position.z)
	_lab.tactical_camera.camera.position = Vector3(0, 4.8, 4.8)
	_lab.tactical_camera.use_orthographic(3.6)
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join("%s.png" % name)
	root.get_texture().get_image().save_png(path)
	var player := soldier.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	print("[CAPTURE] %s %s %s moviendo=%s en_marcha=%s" % [path.get_file(), player.current_animation,
		soldier.posture.describe(), soldier.locomotion.is_moving, soldier.fire_control.is_firing_on_move()])

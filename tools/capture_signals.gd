extends SceneTree

## Captura una señal visual (RTS-007, etapa 2) en el laboratorio de posturas, con ventana.
## Sin IA: A-SOL-02, en su puesto tras la pared baja y viendo al rojo, queda suprimido y lo
## señala; A-SOL-01, tras la pared alta y mirándolo, recibe la zona. Uso:
##   Godot --path . --script res://tools/capture_signals.gd -- <carpeta_destino>
## Guarda signals_gesture.png: brazo amarillo del emisor hacia el rojo y, con F3, la línea
## celeste de A-SOL-01 hacia la zona señalada, que no es la posición del rojo.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const SETTLE_FRAMES: int = 90

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabPosture = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.peek.enabled = false
	lab.hearing.enabled = false
	var emitter := lab.registry.get_entity("A-SOL-02") as Soldier
	var receiver := lab.registry.get_entity("A-SOL-01") as Soldier
	var enemy := lab.registry.get_entity("B-SOL-01") as Soldier
	# Señala solo desde un puesto reservado: el más cercano, con TAKE_COVER.
	var post: CoverCandidate = null
	for candidate in lab.cover.candidates():
		if post == null or candidate.position.distance_to(emitter.global_position) < post.position.distance_to(emitter.global_position):
			post = candidate
	var ids: Array[String] = [emitter.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.TAKE_COVER, "capture", Lab.FACTION_ID, ids,
		Vector3.ZERO, post.candidate_id))
	for i in SETTLE_FRAMES:
		await physics_frame
	receiver.global_position = Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z)
	receiver.face(emitter.global_position - receiver.global_position)
	receiver.memory.forget(enemy.entity_id)
	emitter.face(enemy.global_position - emitter.global_position)
	lab.tactical_camera.position = Vector3(4, 0, -9)
	lab.tactical_camera.use_orthographic(12.0)
	lab.tactical_camera.rotate_yaw(110.0)
	var key := InputEventKey.new()
	key.keycode = KEY_F10
	key.shift_pressed = true
	key.pressed = true
	root.push_input(key)
	for i in SETTLE_FRAMES:
		await physics_frame
	# Suprimido (sin inmovilizar) hasta que señale; la captura, en mitad del gesto.
	for i in SETTLE_FRAMES:
		lab.suppression.add_pressure(emitter, maxf(0.0, 0.5 - emitter.suppression.value))
		await physics_frame
		if lab.signals.is_gesturing(emitter.entity_id):
			break
	for i in 20:
		await process_frame
	print("[CAPTURE] señales emitidas: %d, gesto activo: %s" % [lab.signals.emitted_count, lab.signals.is_gesturing(emitter.entity_id)])
	await _save("signals_gesture.png")
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

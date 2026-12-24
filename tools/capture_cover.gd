extends SceneTree

## Captura el laboratorio de cobertura con ventana para revisar la parte visual. Uso:
##   Godot --path . --script res://tools/capture_cover.gd -- <carpeta_destino>
## El fuego autónomo va apagado hasta la última captura, para que nadie caiga antes. Guarda:
##   cover_start.png    — inicio: A (azul) al descubierto, delante de la línea; cruces
##                        blancas = coberturas libres, con la flecha hacia lo que cubre
##   cover_settled.png  — B ha llegado a su línea; A seleccionado, cada uno en su cobertura
##                        (cruces azules = reservadas), fichas con la decisión y sus términos
##   cover_flanked.png  — B-SOL-03 rodea por el este; quien queda expuesto cambia de puesto
##   cover_firing.png   — con el fuego autónomo encendido, A dispara desde las paredes bajas
##   cover_peek.png     — un soldado de la pared alta o del pilar, asomado y disparando; su
##                        ficha dice «asomado (CV-NN)»
##   cover_suppressed.png — un soldado de A con supresión; su ficha muestra el valor y el nivel

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const FLANK_POSITION: Vector3 = Vector3(30, 0, -15)
const MAX_WAIT_FRAMES: int = 60 * 30
const SETTLE_SECONDS_FRAMES: int = 60 * 4

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabCover = LAB_SCENE.instantiate()
	lab.ready_for_commands.connect(func() -> void: lab.autonomous_fire.enabled = false, CONNECT_ONE_SHOT)
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	await _settle()
	await _save("cover_start.png")

	var threat := lab.hostile_units[2]
	await _wait_physics_until(func() -> bool: return not threat.locomotion.is_moving)
	await _wait_physics(SETTLE_SECONDS_FRAMES)
	lab.selection.select_in_rect(Rect2(Vector2.ZERO, Vector2(root.size)), false)
	lab.sight_debug.show_all = true
	await _settle()
	await _save("cover_settled.png")

	var actor_ids: Array[String] = [threat.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, "capture", LabCover.HOSTILE_FACTION_ID,
		actor_ids, FLANK_POSITION))
	await _wait_physics(60)
	await _wait_physics_until(func() -> bool: return not threat.locomotion.is_moving)
	await _wait_physics(SETTLE_SECONDS_FRAMES)
	await _settle()
	await _save("cover_flanked.png")
	await _settle()

	var shots := {"count": 0}
	for unit in lab.units:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots["count"] += 1)
	lab.autonomous_fire.enabled = true
	await _wait_physics_until(func() -> bool: return shots["count"] >= 3)
	await process_frame
	await _save("cover_firing.png")

	var peeker: Array[Soldier] = []
	await _wait_physics_until(func() -> bool:
		for unit in lab.player_units:
			if lab.peek.phase_of(unit.entity_id) == PeekController.Phase.AIMING and unit.fire_control.is_attacking:
				peeker.assign([unit])
				return true
		return false)
	if not peeker.is_empty():
		lab.selection.select_in_rect(Rect2(), false)
		lab.selection.select_at(lab.tactical_camera.camera.unproject_position(peeker[0].get_center()), false)
		await _settle()
		await _save("cover_peek.png")
	else:
		print("[CAPTURE] cover_peek.png: nadie se asomó a disparar")

	var suppressed: Array[Soldier] = []
	await _wait_physics_until(func() -> bool:
		for unit in lab.player_units:
			if unit.is_capable() and unit.suppression.is_suppressed():
				suppressed.assign([unit])
				return true
		return false)
	if not suppressed.is_empty():
		lab.selection.select_in_rect(Rect2(), false)
		lab.selection.select_at(lab.tactical_camera.camera.unproject_position(suppressed[0].get_center()), false)
		await _settle()
		await _save("cover_suppressed.png")
	else:
		print("[CAPTURE] cover_suppressed.png: nadie de A llegó a estar suprimido")
	quit()


func _wait_physics(frames: int) -> void:
	for i in frames:
		await physics_frame


func _wait_physics_until(condition: Callable) -> void:
	for i in MAX_WAIT_FRAMES:
		if condition.call():
			return
		await physics_frame


func _settle() -> void:
	for i in 10:
		await process_frame


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

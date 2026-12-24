extends SceneTree

## ART-009 (D118, D119): guardia alta a cubierto y subida del fusil, en el laboratorio de
## posturas. A-SOL-01 va a su puesto tras la pared media: de pie en guardia alta, de rodillas
## en guardia alta y, al asomarse (hold_aim), sube el fusil; un azul avanza al paso con el
## fusil al hombro. Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_raise.gd -- <carpeta_destino>
## Guarda cover_stand.png, cover_kneel.png, raise_NN.png (cada 3 cuadros físicos, 0,05 s),
## y walk_NN.png (cada 0,1 s).

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")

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
	lab.tactical_camera.rotate_yaw(90.0)
	var unit := lab.registry.get_entity("A-SOL-01") as Soldier
	var post: CoverCandidate = null
	for candidate in lab.cover.candidates():
		if lab.cover.is_available(candidate, unit.entity_id) and (post == null
				or candidate.position.distance_to(unit.global_position) < post.position.distance_to(unit.global_position)):
			post = candidate
	var ids: Array[String] = [unit.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.TAKE_COVER, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		ids, Vector3.ZERO, post.candidate_id))
	await _wait(240)
	# De costado para la cámara: mirando al enemigo (al llegar mira a lo largo de la pared).
	unit.face(Vector3.BACK)
	await _wait(30)
	await _shot("cover_stand", unit)
	unit.posture.request(Posture.Stance.CROUCHED)
	await _wait(90)
	await _shot("cover_kneel", unit)
	unit.fire_control.hold_aim(lab.clock.tick + 120)
	for n in 10:
		await _shot("raise_%02d" % n, unit)
		await _wait(3)
	var walker := lab.spawn_soldier(Lab.FACTION_ID, Vector3(14, 0, -22), Vector3.BACK)
	await _wait(30)
	var walker_ids: Array[String] = [walker.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		walker_ids, Vector3(14, 0, 6)))
	await _wait(60)
	for n in 8:
		await _shot("walk_%02d" % n, walker)
		await _wait(6)
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(name: String, soldier: Soldier) -> void:
	_lab.tactical_camera.position = Vector3(soldier.global_position.x, 0, soldier.global_position.z)
	_lab.tactical_camera.camera.position = Vector3(0, 4.8, 4.8)
	_lab.tactical_camera.use_orthographic(3.6)
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join("%s.png" % name)
	root.get_texture().get_image().save_png(path)
	var player := soldier.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	print("[CAPTURE] %s %s %.2f %s" % [path.get_file(), player.current_animation, player.current_animation_position,
		soldier.posture.describe()])

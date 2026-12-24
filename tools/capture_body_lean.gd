extends SceneTree

## JUG-034 (F2-6): de lado, un soldado que arranca trotando por el carril este del laboratorio de
## posturas, trota y frena al llegar. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_body_lean.gd -- <carpeta existente> [A|B] [sin] [esprint|tactico]
## Guarda lean_<bando>_<con|sin>_<arranca|trota>.png y lean_<bando>_<con|sin>_frena_<n>.png (`sin`: con BodyLean apagado). Sin BodyLean
## la inclinación es cero y solo sale «trota»: para comparar, las de «con».

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const FROM: Vector3 = Vector3(14, 0, -22)
const TO: Vector3 = Vector3(14, 0, -4)
const VIEW: Vector3 = Vector3(-3.6, 0.9, 0.0)
## JUG-035: fotos de la frenada al bajar de estas velocidades (m/s).
const BRAKE_SHOT_SPEEDS: Array[float] = [2.4, 1.6, 0.9, 0.4]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var side := "B" if args.has("B") else "A"
	BodyLean.enabled = not args.has("sin")
	var label := "con" if BodyLean.enabled else "sin"
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	lab.autonomous_fire.enabled = false
	lab.postures.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.contact_search.enabled = false
	SoldierVisual.animation_lod_enabled = false
	var faction := LabField.HOSTILE_FACTION_ID if side == "B" else Lab.FACTION_ID
	var walker := lab.spawn_soldier(faction, FROM, Vector3.BACK)
	for i in 30:
		await physics_frame
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	camera.current = true
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, faction,
		[walker.entity_id] as Array[String], TO)
	if args.has("esprint"):
		command.parameters[Command.SPRINT_PARAMETER] = true
	if args.has("tactico"):
		command.parameters[Command.GAIT_PARAMETER] = Command.GAIT_TACTICAL
	lab.dispatcher.submit(command)
	# Arranca: en lo más inclinado hacia delante; trota: a mitad; frena: con la frenada a media velocidad.
	var shots := {"arranca": false, "trota": false, "frena": false}
	var lean := walker.visual().body_lean()
	var top := 0.0
	var ticks := 0
	var brake_shot := 0
	while ticks < 8 * 60 and not shots["frena"]:
		await process_frame
		ticks += 1
		var pitch := lean.tilt_degrees().x
		top = maxf(top, pitch)
		if not shots["arranca"] and top > 3.0 and pitch < top * 0.97:
			await _shot(camera, walker, out_dir, "lean_%s_%s_arranca.png" % [side, label])
			shots["arranca"] = true
		elif shots["arranca"] and not shots["trota"] and walker.global_position.z > (FROM.z + TO.z) * 0.5:
			await _shot(camera, walker, out_dir, "lean_%s_%s_trota.png" % [side, label])
			shots["trota"] = true
		elif shots["trota"]:
			# JUG-035: frenando, el clip de frenada a media velocidad.
			var clip := walker.visual().active_animation()
			var speed := GroundMath.flat(walker.velocity).length()
			if lean.acceleration().dot(walker.get_facing()) < -1.0 or clip.begins_with("brake"):
				print("[BRAKE] %.2f m/s, clip %s a %.2f s, inclinación %.1f°" % [speed, clip,
					walker.visual()._player.current_animation_position, pitch])
			if clip.begins_with("brake") and brake_shot < BRAKE_SHOT_SPEEDS.size() and speed < BRAKE_SHOT_SPEEDS[brake_shot]:
				await _shot(camera, walker, out_dir, "lean_%s_%s_frena_%d.png" % [side, label, brake_shot])
				brake_shot += 1
				shots["frena"] = brake_shot == BRAKE_SHOT_SPEEDS.size()
			elif not walker.locomotion.is_moving and not walker.locomotion.is_braking():
				break
	quit()


func _shot(camera: Camera3D, walker: Soldier, out_dir: String, file: String) -> void:
	var center := walker.global_position + Vector3.UP * 1.0
	camera.global_position = center + VIEW
	camera.look_at(center, Vector3.UP)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file))
	var lean := walker.visual().body_lean()
	print("[CAPTURE] %s: %.2f m/s, inclinación %s°, clip %s" % [file, GroundMath.flat(walker.velocity).length(),
		lean.tilt_degrees(), walker.visual().active_animation()])

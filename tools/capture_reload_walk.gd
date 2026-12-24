extends SceneTree

## JUG-032 (F2-4): de cerca, un soldado que recarga andando (empieza trotando por el carril este
## del laboratorio de posturas y recarga sin pararse). Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_reload_walk.gd -- <carpeta existente> [A|B]
## Guarda reload_walk_<bando>_<vista>_<n>.png (vistas: lado, frente) a un 20, 50 y 80 % de la recarga.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const FROM: Vector3 = Vector3(14, 0, -22)
const TO: Vector3 = Vector3(14, 0, 8)
const VIEWS: Dictionary = {
	"lado": Vector3(3.2, 1.0, 0.0),
	"frente": Vector3(-1.0, 1.2, -3.0),
}
const PROGRESS: Array[float] = [0.2, 0.5, 0.8]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var side := "B" if args.has("B") else "A"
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
	var ids: Array[String] = [walker.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, faction, ids, TO))
	for i in 90:
		await physics_frame
	walker.weapon.rounds_in_magazine = 3
	walker.weapon.start_reload()
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	camera.current = true
	for shot in PROGRESS.size():
		while walker.weapon.is_reloading() and walker.weapon.reload_progress() < PROGRESS[shot]:
			await process_frame
		for view: String in VIEWS:
			var center := walker.global_position + Vector3.UP * 1.0
			camera.global_position = center + VIEWS[view]
			camera.look_at(center, Vector3.UP)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out_dir.path_join("reload_walk_%s_%s_%d.png" % [side, view, shot]))
		print("[CAPTURE] %s %d: recarga %.0f %%, %.2f m/s, piernas %s, torso %s (%.2f)" % [side, shot,
			walker.weapon.reload_progress() * 100.0, GroundMath.flat(walker.velocity).length(),
			walker.visual().active_animation(), walker.visual().upper_layer().upper_clip(), walker.visual().upper_layer().weight()])
	quit()

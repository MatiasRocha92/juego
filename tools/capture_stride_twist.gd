extends SceneTree

## JUG-021 (F2-3): de cerca, un azul que dispara caminando con el blanco desviado de la marcha,
## con y sin el giro de piernas (StrideTwist). Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_stride_twist.gd -- <carpeta> [--off]
## Guarda stride_<on|off>_<vista>_<n>.png (vistas: lado, frente, arriba) en tres momentos.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const FROM: Vector3 = Vector3(14, 0, -8)
const TO: Vector3 = Vector3(14, 0, 8)
const VIEWS: Dictionary = {
	"lado": Vector3(3.2, 1.2, 0.0),
	"frente": Vector3(-1.2, 1.3, 3.0),
	"arriba": Vector3(0.6, 4.0, 0.4),
}
const SHOT_FRAMES: Array[int] = [150, 260, 370]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	StrideTwist.enabled = not args.has("--off")
	var tag := "on" if StrideTwist.enabled else "off"
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	lab.autonomous_fire.enabled = true
	lab.postures.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.contact_search.enabled = false
	SoldierVisual.animation_lod_enabled = false
	var enemy := lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	_hold_fire(lab, ["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)
	_hold_fire(lab, [enemy.entity_id], LabField.HOSTILE_FACTION_ID)
	var walker := lab.spawn_soldier(Lab.FACTION_ID, FROM, Vector3.BACK)
	for i in 30:
		await physics_frame
	var ids: Array[String] = [walker.entity_id]
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID, ids, TO))
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	camera.current = true
	var frame := 0
	for shot in SHOT_FRAMES.size():
		while frame < SHOT_FRAMES[shot]:
			await process_frame
			frame += 1
		for view: String in VIEWS:
			var center := walker.global_position + Vector3.UP * 0.9
			camera.global_position = center + VIEWS[view]
			camera.look_at(center, Vector3.UP if view != "arriba" else Vector3.FORWARD)
			# La pose no cambia mientras se fotografía: el árbol sigue, pero solo dos cuadros.
			await process_frame
			await RenderingServer.frame_post_draw
			var path := out_dir.path_join("stride_%s_%s_%d.png" % [tag, view, shot])
			root.get_texture().get_image().save_png(path)
			frame += 1
		print("[CAPTURE] %s %d: dispara en marcha %s, giro %.1f°, clip %s" % [tag, shot,
			walker.fire_control.is_firing_on_move(), walker.visual().stride_twist().yaw_degrees(),
			walker.visual().active_animation()])
	quit()


func _hold_fire(lab: Lab, ids: Array[String], faction_id: String) -> void:
	var command := lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID, faction_id, ids, Vector3.ZERO)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	lab.dispatcher.submit(command)

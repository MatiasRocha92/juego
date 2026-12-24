extends SceneTree

## ART-007 (D114): el rescatista se cuelga el fusil a la espalda al empezar a tratar y se lo
## descuelga al terminar; el tratado recoge el suyo, se lo lleva al hombro arrodillado y se
## levanta. Laboratorio de posturas, sin fuego ni cobertura autónomos. Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_sling.gd -- <carpeta_destino>
## Guarda sling_NN.png (colgarlo), unsling_NN.png (descolgarlo) y pickup_NN.png (recoger),
## un fotograma de cada 6 (0,1 s).

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const EVERY_FRAMES: int = 6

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
	lab.help_calls.enabled = false
	lab.hud.visible = false
	lab.cover_debug.visible = false
	# Desde el lado de los azules, como capture_cpr: el muro queda detrás.
	lab.tactical_camera.rotate_yaw(180.0)
	var rescuer := lab.registry.get_entity("A-SOL-01") as Soldier
	var victim := lab.registry.get_entity("A-SOL-02") as Soldier
	for i in 60:
		await physics_frame
	lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	var ids: Array[String] = [rescuer.entity_id]
	var command := lab.dispatcher.create_command(Command.Kind.TREAT, CommandInput.ISSUER_ID, rescuer.faction_id, ids,
		victim.global_position, victim.entity_id)
	var result := lab.dispatcher.submit(command)
	print("[CAPTURE] TREAT aceptado por %s; rechazos %s; herido %s" % [result.accepted_actor_ids, result.reason_by_actor,
		victim.health.describe()])
	var player := rescuer.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	for i in 1200:
		if player.current_animation == "sling":
			break
		await process_frame
	await _sequence("sling", rescuer, player, func() -> bool: return player.current_animation == "sling", 3)
	for i in 1800:
		if player.current_animation == "sling" and player.get_playing_speed() < 0.0:
			break
		await process_frame
	await _sequence("unsling", rescuer, player, func() -> bool: return player.current_animation == "sling", 3)
	# El tratado: se levanta, va hasta su fusil y lo recoge.
	var victim_player := victim.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	for i in 1800:
		if victim.recovery.phase == SoldierRecovery.Phase.PICKING_UP:
			break
		await process_frame
	await _sequence("pickup", victim, victim_player, func() -> bool: return victim.is_recovering(), 6)
	quit()


## Captura cada EVERY_FRAMES mientras `going` y `after` capturas más.
func _sequence(prefix: String, soldier: Soldier, player: AnimationPlayer, going: Callable, after: int) -> void:
	var n := 0
	var tail := 0
	while tail <= after and n < 40:
		_lab.tactical_camera.position = Vector3(soldier.global_position.x, 0, soldier.global_position.z + 0.6)
		_lab.tactical_camera.camera.position = Vector3(0, 4.8, 4.8)
		_lab.tactical_camera.use_orthographic(3.2)
		await RenderingServer.frame_post_draw
		var path := _out_dir.path_join("%s_%02d.png" % [prefix, n])
		root.get_texture().get_image().save_png(path)
		print("[CAPTURE] %s %s@%.2f" % [path.get_file(), player.current_animation, player.current_animation_position])
		n += 1
		if not going.call():
			tail += 1
		for k in EVERY_FRAMES - 1:
			await process_frame

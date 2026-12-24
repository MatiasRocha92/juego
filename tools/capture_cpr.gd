extends SceneTree

## Captura la RCP (RTS-010, M4-B) en el laboratorio de posturas, con ventana. Sin fuego ni
## cobertura autónomos: A-SOL-02 queda crítico (disco rojo) y A-SOL-01 recibe la orden de
## reanimarlo; se captura durante la RCP (rescatista agachado junto al cuerpo) y al terminar
## (disco verde). Las fichas se imprimen en la consola. Uso:
##   Godot --path . --script res://tools/capture_cpr.gd -- <carpeta_destino>
## Guarda cpr_active.png y cpr_stabilized.png.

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
	var rescuer := lab.registry.get_entity("A-SOL-01") as Soldier
	var victim := lab.registry.get_entity("A-SOL-02") as Soldier
	for i in SETTLE_FRAMES:
		await physics_frame
	var event := lab.damage.new_event("capture", victim.entity_id, victim.get_center(), "bullet", 130.0, lab.clock.tick)
	# JUG-053 (D237): la bala en la cabeza mata; crítico por 30 de daño de más en el cuerpo.
	event.hit_zone = "body"
	lab.damage.apply(event)
	var ids: Array[String] = [rescuer.entity_id]
	var command := lab.dispatcher.create_command(Command.Kind.CPR, CommandInput.ISSUER_ID, rescuer.faction_id, ids,
		victim.global_position, victim.entity_id)
	var result := lab.dispatcher.submit(command)
	print("[CAPTURE] CPR aceptada por %s; rechazos %s" % [result.accepted_actor_ids, result.reason_by_actor])
	lab.tactical_camera.position = Vector3(victim.global_position.x, 0, victim.global_position.z)
	# D113: de cerca, para ver las manos sobre el pecho.
	lab.tactical_camera.use_orthographic(3.5)
	# Desde el lado de los azules, como capture_health: las paredes quedan detrás.
	lab.tactical_camera.rotate_yaw(180.0)
	while not victim.health.is_cpr_active() and victim.health.state == HealthComponent.State.CRITICAL:
		await physics_frame
	for i in 60:
		await physics_frame
	print("[CAPTURE] %s · %s" % [Hud.describe(victim), Hud.describe(rescuer, null, null, null, null, null, null, null, lab.care)])
	await _save("cpr_active.png")
	while victim.health.state == HealthComponent.State.CRITICAL:
		await physics_frame
	for i in 30:
		await physics_frame
	print("[CAPTURE] %s · %s" % [Hud.describe(victim), Hud.describe(rescuer, null, null, null, null, null, null, null, lab.care)])
	await _save("cpr_stabilized.png")
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

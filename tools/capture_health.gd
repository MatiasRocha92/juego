extends SceneTree

## Captura los estados de salud (RTS-009, M4-A) en el laboratorio de posturas, con ventana.
## Sin IA: A-SOL-01 queda abatido (disco naranja), A-SOL-02 crítico (disco rojo) y B-SOL-01
## herido. Quien cae sale de la selección: las fichas se imprimen en la consola. Uso:
##   Godot --path . --script res://tools/capture_health.gd -- <carpeta_destino>
## Guarda health_states.png.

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
	var downed := lab.registry.get_entity("A-SOL-01") as Soldier
	var critical := lab.registry.get_entity("A-SOL-02") as Soldier
	var wounded := lab.registry.get_entity("B-SOL-01") as Soldier
	for i in SETTLE_FRAMES:
		await physics_frame
	_hit(lab, downed, 100.0, "body")
	# JUG-053 (D237): la bala en la cabeza mata; crítico por 30 de daño de más en el cuerpo.
	_hit(lab, critical, 130.0, "body")
	_hit(lab, wounded, 34.0, "body")
	var midpoint := (downed.global_position + critical.global_position) * 0.5
	lab.tactical_camera.position = Vector3(midpoint.x, 0, midpoint.z)
	lab.tactical_camera.use_orthographic(14.0)
	# Desde el lado de los azules: las paredes quedan detrás de los cuerpos.
	lab.tactical_camera.rotate_yaw(180.0)
	for i in 60:
		await physics_frame
	print("[CAPTURE] %s · %s · %s" % [Hud.describe(downed), Hud.describe(critical), wounded.health.describe()])
	await _save("health_states.png")
	quit()


func _hit(lab: Lab, unit: Soldier, amount: float, zone: String) -> void:
	var event := lab.damage.new_event("capture", unit.entity_id, unit.get_center(), "bullet", amount, lab.clock.tick)
	event.hit_zone = zone
	lab.damage.apply(event)


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

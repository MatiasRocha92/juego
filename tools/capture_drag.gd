extends SceneTree

## Captura el arrastre (RTS-012, RTS-013) en el carril del laboratorio de rescate, con ventana.
## Sin fuego ni cobertura autónomos y con los rojos fuera: A-SOL-02 queda abatido al oeste de
## la pared del carril, A-SOL-01 recibe TREAT con una amenaza señalada al noreste, lo agarra y
## lo arrastra de espaldas detrás de la pared mientras A-SOL-03 lo cubre (D104). Se captura
## durante el arrastre (cinta y cuerpo tendido), al soltarlo, mientras se levanta y de pie.
## Las fichas se imprimen en la consola. Uso:
##   Godot --path . --script res://tools/capture_drag.gd -- <carpeta_destino>
## Guarda drag_active.png, drag_released.png, drag_getting_up.png y drag_recovered.png.

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_casualty.tscn")
const SETTLE_FRAMES: int = 30
const THREAT: Vector3 = LabCasualty.DRAG_LANE_THREAT

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabCasualty = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.contact_search.enabled = false
	lab.dispatcher.message.connect(func(text: String) -> void:
		if text.begins_with("[MED]"):
			print("[CAPTURE] %s" % text))
	for unit in lab.hostile_units:
		_hit(lab, unit, 100.0, "test_fatal")
	var rescuer := lab.registry.get_entity("A-SOL-01") as Soldier
	var victim := lab.registry.get_entity("A-SOL-02") as Soldier
	var supporter := lab.registry.get_entity("A-SOL-03") as Soldier
	rescuer.global_position = Vector3(-3, 0, -57)
	victim.global_position = LabCasualty.DRAG_LANE_VICTIM
	supporter.global_position = Vector3(-4, 0, -50)
	for i in SETTLE_FRAMES:
		await physics_frame
	supporter.memory.add_zone("capture", THREAT, 0.5, 1.0, lab.clock.tick)
	rescuer.memory.add_zone("capture", THREAT, 0.5, 1.0, lab.clock.tick)
	_hit(lab, victim, 100.0, "bullet")
	var ids: Array[String] = [rescuer.entity_id]
	var command := lab.dispatcher.create_command(Command.Kind.TREAT, CommandInput.ISSUER_ID, rescuer.faction_id, ids,
		victim.global_position, victim.entity_id)
	var result := lab.dispatcher.submit(command)
	print("[CAPTURE] TREAT aceptada por %s; rechazos %s" % [result.accepted_actor_ids, result.reason_by_actor])
	lab.tactical_camera.position = Vector3(0, 0, -56)
	lab.tactical_camera.use_orthographic(14.0)
	var frames := 0
	while frames < 600 and (lab.care.drag_of(rescuer.entity_id) == null or lab.care.drag_of(rescuer.entity_id).moved_distance < 1.5):
		rescuer.memory.add_zone("capture", THREAT, 0.5, 1.0, lab.clock.tick)
		await physics_frame
		frames += 1
	lab.tactical_camera.position = Vector3(rescuer.global_position.x, 0, rescuer.global_position.z)
	lab.tactical_camera.use_orthographic(6.0)
	await process_frame
	print("[CAPTURE] %s · %s" % [Hud.describe(victim), Hud.describe(rescuer, null, null, null, null, null, null, null, lab.care)])
	await _save("drag_active.png")
	frames = 0
	while frames < 900 and lab.care.drag_of(rescuer.entity_id) != null:
		rescuer.memory.add_zone("capture", THREAT, 0.5, 1.0, lab.clock.tick)
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame
	print("[CAPTURE] %s · %s" % [Hud.describe(victim), Hud.describe(rescuer, null, null, null, null, null, null, null, lab.care)])
	await _save("drag_released.png")
	frames = 0
	while frames < 900 and victim.health.state != HealthComponent.State.WOUNDED_MOBILE:
		await physics_frame
		frames += 1
	for i in 12:
		await physics_frame
	await _save("drag_getting_up.png")
	for i in 120:
		await physics_frame
	print("[CAPTURE] %s · %s" % [Hud.describe(victim), Hud.describe(rescuer, null, null, null, null, null, null, null, lab.care)])
	await _save("drag_recovered.png")
	quit()


func _hit(lab: Lab, unit: Soldier, amount: float, damage_type: String) -> void:
	var event := lab.damage.new_event("capture", unit.entity_id, unit.get_center(), damage_type, amount, lab.clock.tick)
	event.hit_zone = "body"
	lab.damage.apply(event)


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

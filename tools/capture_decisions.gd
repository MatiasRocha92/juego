extends SceneTree

## F6-1 (D273): captura de la vista de decisiones (F10) con ventana. Laboratorio de cobertura:
## B-SOL-03 avanza y A decide dónde cubrirse; se selecciona A-SOL-01 y se enciende la vista.
## Uso: Godot --path . --script res://tools/capture_decisions.gd -- <carpeta_destino>
## Guarda decisions_moving.png (al decidir moverse), decisions_settled.png (ya a cubierto) y
## threat_map.png (F11, F6-2).

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const MAX_FRAMES: int = 60 * 25

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = true
	lab.postures.enabled = false
	lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	var unit := lab.player_units[0]
	lab.decision_debug.visible = true
	lab.tactical_camera.center_on(unit.global_position + Vector3(0, 0, -6))
	lab.tactical_camera.frame_height(22.0)
	await physics_frame
	lab.selection.select_at(lab.tactical_camera.camera.unproject_position(unit.get_center()), false)
	var moved := false
	for frame in MAX_FRAMES:
		await physics_frame
		var decision := lab.autonomous_cover.decisions.get(unit.entity_id) as UtilityDecision
		if not moved and decision != null and decision.chosen > 0:
			await _save("decisions_moving.png")
			moved = true
		if moved and frame > 60 * 15:
			break
	await _save("decisions_settled.png")
	# F6-2 (D274): el mapa de amenaza conocido (F11) del mismo soldado.
	lab.decision_debug.visible = false
	lab.threat_map_view.visible = true
	lab.threat_map_view.refresh()
	await _save("threat_map.png")
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

extends SceneTree

## JUG-019 (D194): el cuerpo unido se ve igual que las piezas sueltas. Uso, una vez con y otra
## sin `--no-merge`:
##   Godot --path . --resolution 1280x720 --script res://tools/capture_merged_body.gd -- <carpeta> [--no-merge]
## Guarda `merged_body.png` (o `split_body.png`): un azul y un rojo de cerca, quietos en la
## misma pose (animación parada en un cuadro fijo) y otro grupo en marcha a media distancia.

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else OS.get_user_data_dir()
	SkinnedMeshMerger.enabled = not args.has("--no-merge")
	var lab := LAB.instantiate() as LabField
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek, lab.help_calls,
			lab.contact_search]:
		service.set("enabled", false)
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var blue := lab.player_units[0] as Soldier
	var red: Soldier = lab.units.filter(func(u: Soldier) -> bool: return u.faction_id != Lab.FACTION_ID)[0]
	blue.global_position = Vector3(-36, 0, -40)
	red.global_position = Vector3(-34.6, 0, -40)
	blue.face(Vector3(1, 0, 1))
	red.face(Vector3(-1, 0, 1))
	for i in 30:
		await physics_frame
	# Misma pose en las dos corridas: cada AnimationPlayer parado en el mismo instante del idle.
	for unit: Soldier in [blue, red]:
		for player: AnimationPlayer in unit.visual().find_children("*", "AnimationPlayer", true, false):
			player.seek(0.5, true)
			player.active = false
	var camera := lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 30.0
	camera.global_position = Vector3(-35.3, 1.5, -35.5)
	camera.look_at(Vector3(-35.3, 0.95, -40))
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var name := "merged_body.png" if SkinnedMeshMerger.enabled else "split_body.png"
	var path := out_dir.path_join(name)
	print("[CAPTURE] %s -> %s" % [name, error_string(image.save_png(path))])
	quit()

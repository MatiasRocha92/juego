extends SceneTree

## Captura el campo de pruebas (RTS-005) con ventana. Uso:
##   Godot --path . --script res://tools/capture_field.gd -- <carpeta_destino>
## Guarda:
##   field_start.png   — al empezar, con F4: puestos de cobertura repartidos por las caras
##                       de las paredes (cruces blancas) y la herramienta de añadir soldados;
##   field_cover.png   — cuando todos están a cubierto (o a los 30 s): puestos reservados
##                       del color de cada bando, varios en la misma pared;
##   field_spawned.png — tras añadir dos azules y dos rojos con la herramienta y pasar a
##                       mandar a los rojos;
##   field_overview.png — vista alejada de todo el campo.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const MAX_WAIT_FRAMES: int = 60 * 30
const SPAWN_POINTS: Dictionary = {"A": [Vector3(-4, 0, -20), Vector3(4, 0, -20)], "B": [Vector3(-4, 0, 20), Vector3(4, 0, 20)]}

var _out_dir: String


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var lab: LabField = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.cover_debug.visible = true
	await _save("field_start.png")
	for i in MAX_WAIT_FRAMES:
		if lab.units.all(func(unit: Soldier) -> bool: return lab.cover.is_in_cover(unit)):
			break
		await physics_frame
	await _save("field_cover.png")
	var tools := lab.get_node("FieldToolsLayer/FieldTools") as FieldTools
	var camera := lab.tactical_camera.camera
	for faction_id: String in SPAWN_POINTS:
		tools.toggle_placing(faction_id)
		for point: Vector3 in SPAWN_POINTS[faction_id]:
			tools.place_at(camera.unproject_position(point))
		tools.toggle_placing(faction_id)
	tools.switch_controlled_faction()
	for i in 90:
		await physics_frame
	await _save("field_spawned.png")
	lab.tactical_camera.position = Vector3.ZERO
	lab.tactical_camera.distance = TacticalCamera.MAX_DISTANCE
	for i in 10:
		await physics_frame
	await _save("field_overview.png")
	quit()


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

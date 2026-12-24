extends SceneTree

## RTS-032 (D129): saltos por binomios en el campo de pruebas, con ventana. Sin rojos, el
## escuadrón azul de 6 en avance táctico recibe el clic derecho como lo daría el jugador
## (CommandInput) hacia el norte. Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_pairs.gd -- <carpeta_destino> [alternos]
## Guarda pairs_moving.png (un binomio salta en el segundo salto; panel con «Saltos: …» y
## ficha de los seleccionados) y pairs_done.png (al acabar o a los 120 s).

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TARGET: Vector3 = Vector3(0, 0, 8)
const FATAL_DAMAGE: float = 10000.0
const CAPTURE_BOUND: int = 2
const MAX_FRAMES: int = 60 * 120

var _out_dir: String
var _lab: Lab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_lab = LAB.instantiate() as Lab
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	for unit in _lab.units:
		if unit.faction_id == LabField.HOSTILE_FACTION_ID:
			_lab.damage.apply(_lab.damage.new_event("tool", unit.entity_id, unit.get_center(), "tool_fatal",
				FATAL_DAMAGE, _lab.clock.tick))
	await _wait(2)
	var squad := _lab.squads.squads_of(Lab.FACTION_ID)[0]
	_lab.squad_panel.toggle_advance(squad.squad_id)
	if args.size() > 1 and args[1] == "alternos":
		_lab.squad_panel.toggle_bound_mode(squad.squad_id)
	_lab.squad_panel.select_squad(squad.squad_id, false)
	_lab.tactical_camera.center_on(Vector3(0, 0, -6))
	_lab.tactical_camera.use_orthographic(40.0)
	await _wait(5)
	_lab.command_input._issue_move(TARGET)
	var captured := false
	for frame in MAX_FRAMES:
		await physics_frame
		var moving := _lab.units.any(func(unit: Soldier) -> bool:
			return unit.faction_id == Lab.FACTION_ID and unit.locomotion.is_moving)
		if not captured and _lab.bounds.bound_count >= CAPTURE_BOUND and moving:
			await _wait(40)
			await _shot("pairs_moving")
			captured = true
		if captured and not _lab.bounds.is_advancing(squad.member_ids[0]) and not moving:
			break
	await _shot("pairs_done")
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join("%s.png" % shot_name)
	root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s · saltos: %d" % [path.get_file(), _lab.bounds.bound_count])

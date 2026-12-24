extends SceneTree

## RTS-033 (D131): barridas con el arma al avanzar, con ventana. Sin rojos, el escuadrón azul
## de 6 recibe un clic derecho (avance directo) hacia el norte como lo daría el jugador, con
## las líneas de visión (F3) encendidas. Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_sweep.gd -- <carpeta_destino>
## Guarda sweep_1.png … sweep_3.png, separadas 1 s, con la cámara cerca del escuadrón.

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TARGET: Vector3 = Vector3(0, 0, 8)
const FATAL_DAMAGE: float = 10000.0
const SHOTS: int = 3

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
	_lab.squad_panel.select_squad(squad.squad_id, false)
	_lab.sight_debug.show_all = true
	await _wait(5)
	_lab.command_input._issue_move(TARGET)
	await _wait(90)
	for i in SHOTS:
		var center := Vector3.ZERO
		var members := _lab.units.filter(func(unit: Soldier) -> bool: return unit.faction_id == Lab.FACTION_ID)
		for unit: Soldier in members:
			center += unit.global_position / members.size()
		_lab.tactical_camera.center_on(center)
		_lab.tactical_camera.use_orthographic(14.0)
		await _wait(2)
		await _shot("sweep_%d" % (i + 1), members)
		await _wait(58)
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(shot_name: String, members: Array) -> void:
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join("%s.png" % shot_name)
	root.get_texture().get_image().save_png(path)
	var yaws := PackedStringArray()
	for unit: Soldier in members:
		yaws.append("%s %+.0f°" % [unit.entity_id, rad_to_deg(unit.scan.yaw)])
	print("[CAPTURE] %s · barrida: %s" % [path.get_file(), ", ".join(yaws)])

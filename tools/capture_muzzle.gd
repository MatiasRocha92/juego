extends SceneTree

## RTS-034 (D132, D133), con ventana. Campo de pruebas sin rojos: el escuadrón azul de 6 va
## al paso a lo largo de su línea, en fila (clic derecho, avance directo), y luego corriendo (doble clic). Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_muzzle.gd -- <carpeta_destino>
## Guarda muzzle_walk.png (al paso: quien tiene a un compañero a menos de 4 m delante, en
## guardia alta) y muzzle_run.png (corriendo en guardia baja).

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const RUN_TARGET: Vector3 = Vector3(6, 0, 20)
const FATAL_DAMAGE: float = 10000.0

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
	var members := _lab.units.filter(func(unit: Soldier) -> bool: return unit.faction_id == Lab.FACTION_ID)
	await _wait(5)
	# A lo largo de su propia línea: van en fila hasta abrirse junto al destino.
	var line := (members[members.size() - 1] as Soldier).global_position - (members[0] as Soldier).global_position
	var start := (members[0] as Soldier).global_position
	_lab.command_input._issue_move(start + GroundMath.flat(line).normalized() * 30.0)
	await _wait(80)
	await _shot("muzzle_walk", members)
	_lab.command_input._issue_run(RUN_TARGET)
	await _wait(50)
	await _shot("muzzle_run", members)
	quit()


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(shot_name: String, members: Array) -> void:
	# Cerca del primero en guardia alta (con quien va delante) o, si no hay, del centro.
	var center := Vector3.ZERO
	for unit: Soldier in members:
		center += unit.global_position / members.size()
	var size := 14.0
	for unit: Soldier in members:
		if unit.scan.masked:
			center = (unit.global_position + unit.scan.mask_ally.global_position) / 2.0
			size = 7.0
			break
	_lab.tactical_camera.center_on(center)
	_lab.tactical_camera.use_orthographic(size)
	await _wait(1)
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join("%s.png" % shot_name)
	root.get_texture().get_image().save_png(path)
	var states := PackedStringArray()
	for unit: Soldier in members:
		states.append("%s %s%s %+.0f°" % [unit.entity_id, "alta" if unit.scan.masked else "-",
			" corre" if unit.locomotion.is_sprinting() else "", rad_to_deg(unit.scan.yaw)])
	print("[CAPTURE] %s · %s" % [path.get_file(), ", ".join(states)])

extends "res://tools/capture_integrated_gameplay.gd"

## JUG-030: el trote de los dos bandos, en la partida, con el fusil en low ready (paso normal)
## y apuntando (trote apuntando), visto por la derecha y de frente; y trotando detrás de un
## compañero (sin frenar ni guardia alta).
## Uso:
##   Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_trot.gd -- <carpeta> [A|B]
## Guarda trot_<bando>_<caso>_<vista>_<nn>.png y, por cuadro, imprime clip, guardia, velocidad
## y la boca y la culata del fusil respecto al pecho (derecha +, delante +, arriba +).

const LANE: Vector3 = Vector3(-36, 0, -50)
const FRAME_TICKS: int = 5
const CASES: Array[Array] = [
	["trote", {}],
	["apuntando", {Command.GAIT_PARAMETER: Command.GAIT_TACTICAL}],
]


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	var sides: Array = [args[1]] if args.size() > 1 else ["A", "B"]
	_lab = FIELD.instantiate() as Lab
	root.add_child(_lab)
	await _lab.ready_for_commands
	_lab.reseed(20261020)
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek, _lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)
	for actor: Soldier in _lab.units:
		actor.stop()
		actor.visible = false
	(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	_lab.get_node("FieldToolsLayer").hide()
	_lab.cover_debug.visible = false
	_lab.sight_debug.visible = false
	_label = Label.new()
	_label.position = Vector2(20, 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	root.add_child(_label)
	for faction: String in sides:
		for entry: Array in CASES:
			for view: String in ["derecha", "frente"]:
				var unit := _lab.spawn_soldier(faction, LANE, Vector3.BACK)
				await _wait(10)
				_order(unit, LANE + Vector3(0, 0, 40), entry[1])
				await _wait(70)
				await _film(unit, "%s_%s_%s" % [faction, entry[0], view], view, 8)
				_park(unit)
				await _wait(5)
		# Detrás de un compañero, a 2,5 m: ni frena ni sube a guardia alta.
		var leader := _lab.spawn_soldier(faction, LANE + Vector3(0, 0, 2.5), Vector3.BACK)
		var follower := _lab.spawn_soldier(faction, LANE, Vector3.BACK)
		await _wait(10)
		_order(leader, LANE + Vector3(0, 0, 42.5), {}, [leader])
		_order(follower, LANE + Vector3(0, 0, 40), {}, [follower])
		await _wait(60)
		await _film(follower, "%s_detras_derecha" % faction, "derecha", 8)
		_park(leader)
		_park(follower)
		await _wait(5)
	quit()


var _parked: int = 0


## Fuera de cuadro y quieto (borrarlo deja referencias colgando en los servicios).
func _park(unit: Soldier) -> void:
	unit.stop()
	_parked += 1
	unit.global_position = LANE + Vector3(-20, 0, 3.0 * _parked)
	unit.visible = false


func _order(unit: Soldier, to: Vector3, parameters: Dictionary, units: Array = []) -> void:
	var ids: Array[String] = [unit.entity_id]
	var command := _lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, unit.faction_id, ids, to)
	command.parameters = parameters
	_lab.dispatcher.submit(command)


func _film(unit: Soldier, label: String, view: String, frames: int) -> void:
	var camera := _lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.6
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var chest_bone := skeleton.find_bone("Chest")
	for index in frames:
		var chest := skeleton.global_transform * skeleton.get_bone_global_pose(chest_bone)
		var mount := unit.visual().find_child("WeaponMount", true, false) as Node3D
		var forward := unit.get_facing()
		var right := forward.cross(Vector3.UP).normalized()
		var rifle := "?"
		if mount != null:
			var at := mount.global_position - chest.origin
			rifle = "montura dcha %.2f dlnt %.2f arriba %.2f; cañón hacia abajo %.0f°" % [at.dot(right), at.dot(forward), at.y,
				rad_to_deg(asin(clampf(-(mount.global_basis * Vector3.FORWARD).normalized().y, -1.0, 1.0)))]
		print("[TROT] %s %02d clip %s guardia %s v %.2f · %s" % [label, index, unit.visual().active_animation(),
			unit.weapon.describe_carry(), GroundMath.flat(unit.velocity).length(), rifle])
		# Por la derecha (mira a +Z: su derecha es -X) o de frente.
		var offset := Vector3(-5.0, 1.2, 0.0) if view == "derecha" else Vector3(0.0, 1.2, 5.0)
		camera.global_position = unit.global_position + offset
		camera.look_at(unit.global_position + Vector3(0, 1.1, 0), Vector3.UP)
		_label.text = "%s · %02d · %s · %s" % [label, index, unit.visual().active_animation(), unit.weapon.describe_carry()]
		await _save("trot_%s_%02d" % [label, index])
		for tick in FRAME_TICKS - 1:
			await physics_frame

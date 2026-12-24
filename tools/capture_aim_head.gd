extends SceneTree

## JUG-023: la cabeza al apuntar, de cerca y de lado, de un azul y un rojo que apuntan al rojo
## B-SOL-01 de pie, quietos y andando. Imprime cuánto mira la cabeza por debajo del cañón. Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_aim_head.gd -- <carpeta> [--tag nombre]
##       [--off] [--stance crouched|prone]
## Guarda head_<tag>_<bando>_<vista>.png.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const SPOTS: Dictionary = {"azul": Vector3(10, 0, 4), "rojo": Vector3(-10, 0, 4)}
const VIEWS: Dictionary = {
	"lado": Vector3(1.4, 0.05, 0.0),
	"tres_cuartos": Vector3(0.9, 0.15, 0.9),
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var tag_at := args.find("--tag")
	var tag: String = args[tag_at + 1] if tag_at >= 0 and tag_at + 1 < args.size() else "now"
	SoldierVisual.animation_lod_enabled = false
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.hud.set("visible", false)
	lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	lab.autonomous_fire.enabled = true
	lab.postures.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.contact_search.enabled = false
	var enemy := lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	_hold(lab, ["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)
	_hold(lab, [enemy.entity_id], LabField.HOSTILE_FACTION_ID)
	var shooters: Dictionary = {}
	for side: String in SPOTS:
		# Los dos del bando azul (el rojo, con el modelo rojo: se fuerza con el bando B y un blanco azul).
		var faction := Lab.FACTION_ID if side == "azul" else LabField.HOSTILE_FACTION_ID
		var unit := lab.spawn_soldier(faction, SPOTS[side], Vector3.BACK, true)
		shooters[side] = unit
		var stance_at := args.find("--stance")
		if stance_at >= 0 and stance_at + 1 < args.size():
			unit.posture.request(Posture.Stance.CROUCHED if args[stance_at + 1] == "crouched" else Posture.Stance.PRONE)
	# Blanco del rojo: un azul con vida infinita delante.
	var target := lab.spawn_soldier(Lab.FACTION_ID, Vector3(-10, 0, 20), Vector3.FORWARD, true)
	_hold(lab, [target.entity_id], Lab.FACTION_ID)
	var camera := Camera3D.new()
	camera.fov = 30.0
	root.add_child(camera)
	camera.current = true
	for side: String in shooters:
		var unit: Soldier = shooters[side]
		var skeleton := _skeleton(unit)
		_poses[unit] = {}
		skeleton.skeleton_updated.connect(_read.bind(unit))
	AimPose.enabled = not args.has("--off")
	for i in 240:
		await process_frame
	for side: String in shooters:
		var unit: Soldier = shooters[side]
		var aim := unit.visual().aim_pose()
		print("[HEAD] %s %s clip %s · cara %.1f° bajo el cañón · cañón %.1f° de la horizontal · AimPose peso %.2f, endereza %.1f°, fusil sube %.3f m · ojo a %.3f m de la mira, cara %.1f° bajo el cañón (antes de AimPose); después, ojo a %.3f m (arriba %+.3f, derecha %+.3f); inclina %.1f°, ojo %.3f m sobre el cuello" % [
			tag, side, unit.visual().active_animation(), _head_below_barrel(unit), _barrel_pitch(unit),
			aim.weight(), aim.last_raise_degrees, aim.last_lift, aim.last_eye_off, aim.last_bow_degrees, aim.last_eye_gap, aim.last_gap_up, aim.last_gap_right, aim.last_roll_degrees, aim.last_eye_height])
		for view: String in VIEWS:
			var head := _head_point(unit)
			camera.global_position = head + VIEWS[view]
			camera.look_at(head + Vector3(0, -0.12, 0), Vector3.UP)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out_dir.path_join("head_%s_%s_%s.png" % [tag, side, view]))
	quit()


func _skeleton(unit: Soldier) -> Skeleton3D:
	return unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D


## Poses ya modificadas (solo se leen al emitir `skeleton_updated`).
var _poses: Dictionary = {}


func _read(unit: Soldier) -> void:
	var skeleton := _skeleton(unit)
	var head := skeleton.find_bone("Head")
	_poses[unit] = {"head": skeleton.global_transform * skeleton.get_bone_global_pose(head),
		"face_local": skeleton.get_bone_global_rest(head).basis.get_rotation_quaternion().inverse() * Vector3.BACK}


func _head_pose(unit: Soldier) -> Transform3D:
	return _poses[unit].get("head", Transform3D.IDENTITY)


func _head_point(unit: Soldier) -> Vector3:
	return _head_pose(unit).origin + Vector3(0, 0.08, 0)


## Ángulo entre el frente de la cabeza (+Z del hueso, como el modelo) y el cañón, en vertical
## (positivo: la cabeza mira más abajo que el cañón).
func _head_below_barrel(unit: Soldier) -> float:
	var forward: Vector3 = (_head_pose(unit).basis.get_rotation_quaternion() * (_poses[unit]["face_local"] as Vector3)).normalized()
	var barrel := _barrel(unit)
	return rad_to_deg(asin(clampf(barrel.y, -1, 1)) - asin(clampf(forward.y, -1, 1)))


func _barrel(unit: Soldier) -> Vector3:
	var prop := unit.visual().weapon_prop()
	return (prop.muzzle_point() - prop.global_position).normalized()


func _barrel_pitch(unit: Soldier) -> float:
	return rad_to_deg(asin(clampf(_barrel(unit).y, -1, 1)))


## Altura de la cabeza (hueso) sobre la línea del cañón, en la vertical de la cabeza.
func _eye_over_barrel(unit: Soldier) -> float:
	var prop := unit.visual().weapon_prop()
	var head := _head_pose(unit).origin
	var base := prop.global_position
	var barrel := _barrel(unit)
	var along := (head - base).dot(barrel)
	return (head - (base + barrel * along)).y


func _hold(lab: Lab, ids: Array, faction_id: String) -> void:
	var typed: Array[String] = []
	typed.assign(ids)
	var command := lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID, faction_id, typed, Vector3.ZERO)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	lab.dispatcher.submit(command)

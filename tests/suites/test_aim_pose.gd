extends TestSuite

## JUG-023 (F2-2, primer paso): al apuntar, la cabeza erguida sobre la mira (AimPose) y no
## mirando al suelo; el fusil sube a la cara y las manos van con él.
## - AP-01: la cara, como mucho ~30° por debajo del cañón (los clips: 45–70°).
## - AP-02: el ojo, junto a la línea de mira.
## - AP-03: las manos siguen en el fusil (igual que en el clip, respecto a él).
## - AP-04: el cañón apunta igual que sin AimPose.
## - AP-05: en guardia baja no hace nada.
## Laboratorio de posturas: un azul y un rojo (vida infinita) disparan de pie a blancos con alto
## el fuego; se compara con AimPose apagado.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const BLUE_SPOT: Vector3 = Vector3(10, 0, 4)
const RED_SPOT: Vector3 = Vector3(-10, 0, 4)
const RED_TARGET: Vector3 = Vector3(-10, 0, 20)
const FRAMES: int = 90

var _h: LabHarness
var _lab: Lab
var _lod: bool


func _init() -> void:
	full_rate_animation = true


func run() -> void:
	_lod = SoldierVisual.animation_lod_enabled
	SoldierVisual.animation_lod_enabled = false
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	var on := await _aim(true)
	var off := await _aim(false)
	AimPose.enabled = true
	for side: String in ["azul", "rojo"]:
		var a: Dictionary = on[side]
		var b: Dictionary = off[side]
		check(a["frames"] >= 60 and b["frames"] >= 60,
			"AP-00: %s apunta (%d y %d cuadros con la culata al hombro)" % [side, a["frames"], b["frames"]])
		check(a["bow"] <= 32.0 and b["bow"] >= 40.0,
			"AP-01: %s, la cara mira %.1f° por debajo del cañón (sin AimPose, %.1f°)" % [side, a["bow"], b["bow"]])
		check(a["gap"] <= 0.08,
			"AP-02: %s, el ojo queda a %.3f m de la línea de mira (antes de corregir, %.3f m)" % [side, a["gap"], a["gap_before"]])
		var hands := (a["hand_l"] as Vector3).distance_to(b["hand_l"]) + (a["hand_r"] as Vector3).distance_to(b["hand_r"])
		check(hands <= 0.03,
			"AP-03: %s, las manos siguen en el fusil (respecto a él se mueven %.3f m entre las dos)" % [side, hands])
		check(absf(a["pitch"] - b["pitch"]) <= 1.5 and absf(a["yaw"] - b["yaw"]) <= 1.5,
			"AP-04: %s, el cañón apunta igual (%.1f° / %.1f° de elevación; %.1f° / %.1f° del frente)" % [
				side, a["pitch"], b["pitch"], a["yaw"], b["yaw"]])
	await _check_low_ready()
	SoldierVisual.animation_lod_enabled = _lod
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = true
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.health.invulnerable = true
	_hold_fire(["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)
	_hold_fire([enemy.entity_id], LabField.HOSTILE_FACTION_ID)


func _hold_fire(ids: Array[String], faction_id: String) -> void:
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ids, Vector3.ZERO, "", faction_id)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


func _aim(enabled: bool) -> Dictionary:
	AimPose.enabled = enabled
	await _open()
	var blue := _lab.spawn_soldier(Lab.FACTION_ID, BLUE_SPOT, Vector3.BACK, true)
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, RED_SPOT, Vector3.BACK, true)
	var target := _lab.spawn_soldier(Lab.FACTION_ID, RED_TARGET, Vector3.FORWARD, true)
	var ids: Array[String] = [target.entity_id]
	_hold_fire(ids, Lab.FACTION_ID)
	var probes := {"azul": PoseProbe.new(blue), "rojo": PoseProbe.new(red)}
	await _h.wait_physics(120)
	for i in FRAMES:
		await tree.process_frame
		for side: String in probes:
			(probes[side] as PoseProbe).sample()
	var result := {}
	for side: String in probes:
		result[side] = (probes[side] as PoseProbe).result()
	await _h.close_lab()
	return result


## Poses ya modificadas (Godot solo las deja leer al emitir `skeleton_updated`).
class PoseProbe:
	var _unit: Soldier
	var _skeleton: Skeleton3D
	var _head: int
	var _weapon: int
	var _hands: Array[int] = []
	var _face_local: Vector3
	var _barrel_local: Vector3
	var _pose: Dictionary = {}
	var _sums: Dictionary = {"bow": 0.0, "gap": 0.0, "gap_before": 0.0, "pitch": 0.0, "yaw": 0.0,
		"hand_l": Vector3.ZERO, "hand_r": Vector3.ZERO}
	var _frames: int = 0

	func _init(unit: Soldier) -> void:
		_unit = unit
		_skeleton = unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
		_head = _skeleton.find_bone("Head")
		_weapon = _skeleton.find_bone("Weapon")
		_hands = [_skeleton.find_bone("Hand.L"), _skeleton.find_bone("Hand.R")]
		_face_local = _skeleton.get_bone_global_rest(_head).basis.get_rotation_quaternion().inverse() * Vector3.BACK
		_barrel_local = _skeleton.get_bone_global_rest(_weapon).basis.get_rotation_quaternion().inverse() * Vector3.BACK
		_skeleton.skeleton_updated.connect(_read)

	func _read() -> void:
		var weapon := _skeleton.get_bone_global_pose(_weapon)
		_pose = {"head": _skeleton.get_bone_global_pose(_head), "weapon": weapon,
			"hand_l": weapon.affine_inverse() * _skeleton.get_bone_global_pose(_hands[0]).origin,
			"hand_r": weapon.affine_inverse() * _skeleton.get_bone_global_pose(_hands[1]).origin}

	## Solo cuadros con la culata al hombro y AimPose (si está encendido) del todo dentro.
	func sample() -> void:
		var aim := _unit.visual().aim_pose()
		var clip := _unit.visual().active_animation()
		if _pose.is_empty() or not (clip == "aim" or clip == "fire") or (AimPose.enabled and aim.weight() < 1.0):
			return
		var head: Transform3D = _pose["head"]
		var weapon: Transform3D = _pose["weapon"]
		var face := (head.basis.get_rotation_quaternion() * _face_local).normalized()
		var barrel := (weapon.basis.get_rotation_quaternion() * _barrel_local).normalized()
		var world_barrel := (_skeleton.global_basis.orthonormalized() * barrel).normalized()
		_sums["bow"] += rad_to_deg(asin(clampf(barrel.y, -1, 1)) - asin(clampf(face.y, -1, 1)))
		_sums["gap"] += aim.last_eye_gap
		_sums["gap_before"] += aim.last_eye_off
		_sums["pitch"] += rad_to_deg(asin(clampf(world_barrel.y, -1, 1)))
		_sums["yaw"] += rad_to_deg(GroundMath.flat(world_barrel).signed_angle_to(GroundMath.flat(_unit.get_facing()), Vector3.UP))
		_sums["hand_l"] += _pose["hand_l"]
		_sums["hand_r"] += _pose["hand_r"]
		_frames += 1

	func result() -> Dictionary:
		var out := {"frames": _frames}
		for key: String in _sums:
			out[key] = _sums[key] / maxf(_frames, 1)
		return out


# --- AP-05: en guardia baja, nada ------------------------------------------------------------------

func _check_low_ready() -> void:
	AimPose.enabled = true
	await _open()
	var unit := _lab.registry.get_entity("A-SOL-01") as Soldier
	await _h.wait_physics(60)
	var active := 0
	for i in 60:
		await tree.process_frame
		if unit.visual().aim_pose().active:
			active += 1
	check(active == 0 and not SoldierVisual._aims_at_face(unit.visual().active_animation()),
		"AP-05: en guardia baja (%s) AimPose no se activa (%d cuadros)" % [unit.visual().active_animation(), active])
	await _h.close_lab()

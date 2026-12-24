class_name LyingPoseVariation
extends SkeletonModifier3D

## Presentación (D105, D107): gira un poco brazos, piernas y cabeza del cuerpo tendido
## después de la animación, siempre igual para el mismo soldado. Solo actúa con `active`.

## Giro máximo por hueso (radianes).
const LIMITS: Dictionary = {
	&"ArmUpper.L": 0.45, &"ArmUpper.R": 0.45, &"ArmLower.L": 0.35, &"ArmLower.R": 0.35,
	&"LegUpper.L": 0.2, &"LegUpper.R": 0.2, &"LegLower.L": 0.25, &"LegLower.R": 0.25, &"Head": 0.35,
}

## bone index → Quaternion.
var _offsets: Dictionary = {}


## Calcula los giros con un generador sembrado por `seed_text` (el ID del soldado).
func configure(skeleton: Skeleton3D, seed_text: String) -> void:
	_offsets.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	for bone_name: StringName in LIMITS:
		var limit: float = LIMITS[bone_name]
		var offset := Quaternion.from_euler(Vector3(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit),
			rng.randf_range(-limit, limit) * 0.5))
		var bone := skeleton.find_bone(bone_name)
		if bone >= 0:
			_offsets[bone] = offset


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for bone: int in _offsets:
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * _offsets[bone])

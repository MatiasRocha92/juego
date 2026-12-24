class_name ScanTwist
extends SkeletonModifier3D

## Presentación de la barrida (D131): después de la animación gira la columna y el pecho
## (y con él brazos, cabeza y fusil) alrededor de la vertical lo que dice ScanSweep.yaw. Las
## caderas y las piernas siguen la marcha.

## Parte del giro que lleva cada hueso; suman 1.
const SHARES: Dictionary = {&"Spine": 0.4, &"Chest": 0.6}

var sweep: ScanSweep
## bone index → share.
var _bones: Dictionary = {}


func configure(skeleton: Skeleton3D, scan_sweep: ScanSweep) -> void:
	sweep = scan_sweep
	_bones.clear()
	for bone_name: StringName in SHARES:
		var bone := skeleton.find_bone(bone_name)
		if bone >= 0 and skeleton.get_bone_parent(bone) >= 0:
			_bones[bone] = SHARES[bone_name]


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or sweep == null or is_zero_approx(sweep.yaw):
		return
	# La vertical del mundo, en el espacio del esqueleto.
	var to_skeleton := skeleton.global_basis.orthonormalized().inverse()
	var up := (to_skeleton * Vector3.UP).normalized()
	# Los giros son todos sobre el mismo eje, así que conmutan: cada hueso deshace el de su
	# padre con la pose del padre sin modificar.
	for bone: int in _bones:
		var parent_rotation := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		var twist := Quaternion(up, sweep.yaw * float(_bones[bone]))
		var local := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, (parent_rotation.inverse() * twist * parent_rotation * local).normalized())

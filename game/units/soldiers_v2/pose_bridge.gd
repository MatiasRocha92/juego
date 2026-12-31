class_name PoseBridge
extends SkeletonModifier3D
## Enlaza la pose en la que quedó el cuerpo con el clip que empieza (JUG-349): parte de la foto de los huesos y llega al clip.
## Sirve para levantarse desde cualquier caída; la foto puede venir de otro clip o del muñeco de trapo.

var _from: Array[Transform3D] = []
var _length: float = 0.0
var _time: float = 0.0
## Partes que no pueden quedar bajo el piso durante el enlace, con su altura mínima (m).
const CONTACTS: Dictionary = {"foot_L": 0.06, "foot_R": 0.06, "toe_L": 0.02, "toe_R": 0.02, "shin_L": 0.06, "shin_R": 0.06, "hand_L": 0.03, "hand_R": 0.03, "forearm_L": 0.04, "forearm_R": 0.04, "pelvis": 0.10}


func _ready() -> void:
	active = false


## poses: transformación local de cada hueso, ya expresada respecto de la posición nueva del soldado.
func start(poses: Array[Transform3D], seconds: float) -> void:
	_from = poses
	_length = seconds
	_time = 0.0
	active = true


func advance(delta: float) -> void:
	if active:
		_time += delta
		if _time >= _length:
			active = false


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or _from.size() != skeleton.get_bone_count():
		return
	var weight := smoothstep(0.0, _length, _time)
	for bone: int in _from.size():
		skeleton.set_bone_pose(bone, _from[bone].interpolate_with(skeleton.get_bone_pose(bone), weight))
	var low := 0.0
	for bone: String in CONTACTS:
		low = maxf(low, float(CONTACTS[bone]) - skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin.y)
	if low > 0.0:
		var hip := skeleton.find_bone("pelvis")
		var pose := skeleton.get_bone_global_pose(hip)
		pose.origin.y += low * (1.0 - smoothstep(0.8, 1.0, _time / _length))
		skeleton.set_bone_global_pose(hip, pose)

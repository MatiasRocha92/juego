extends TestSuite

## JUG-020 (F2-1): la capa de torso pone `Spine` y sus hijos de un clip sobre las piernas del
## AnimationPlayer, sin tocarlas, y se funde sin saltos.

const SCENES: Dictionary = {
	"azul": preload("res://assets/characters/soldier_blue.glb"),
	"rojo": preload("res://assets/characters/soldier_red.glb"),
}
const BASE_CLIP: StringName = &"walk_back"
const UPPER_CLIP: StringName = &"aim"
const AT: float = 0.3
## Posición (m) más diferencia de cuaterniones (≈ medio ángulo en rad) por hueso.
const SAME: float = 0.0005


func run() -> void:
	for side: String in SCENES:
		await _check_model(side, SCENES[side])


func _check_model(side: String, scene: PackedScene) -> void:
	var model := scene.instantiate() as Node3D
	tree.root.add_child(model)
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var upper := UpperBodyLayer.upper_bones(skeleton)
	var lower := PackedInt32Array()
	for bone in skeleton.get_bone_count():
		if not upper.has(bone):
			lower.append(bone)
	check(upper.size() == 14 and lower.size() == 8 and skeleton.get_bone_name(lower[1]) == "Hips",
		"UBL-02 (%s): torso = Spine y sus hijos (%d huesos), piernas y cadera aparte (%d)" % [side, upper.size(), lower.size()])
	var aim := _pose_at(player, skeleton, UPPER_CLIP, AT)
	var walk := _pose_at(player, skeleton, BASE_CLIP, AT)

	var layer := UpperBodyLayer.new()
	layer.configure(player, skeleton)
	await tree.process_frame
	_pose_at(player, skeleton, BASE_CLIP, AT)
	layer.apply(0.0)
	var off := _worst(_poses(skeleton), walk, range(skeleton.get_bone_count()))
	check(off <= SAME and not layer.active, "UBL-01 (%s): apagada no cambia la pose ni avanza (%.5f)" % [side, off])

	layer.show_upper(UPPER_CLIP, AT, 0.0)
	_pose_at(player, skeleton, BASE_CLIP, AT)
	layer.apply(0.0)
	var layered := _poses(skeleton)
	var legs := _worst(layered, walk, lower)
	var torso := _worst(layered, aim, upper)
	check(legs <= SAME and torso <= SAME,
		"UBL-02 (%s): piernas = %s (%.4f), torso = %s (%.4f)" % [side, BASE_CLIP, legs, UPPER_CLIP, torso])

	# A mitad de un fundido del reproductor las piernas son una mezcla de dos clips: la capa no
	# las toca (la base solo lleva un clip; sin la máscara las reescribiría).
	var blended_legs := _crossfaded(player, skeleton)
	var blended_layered := _crossfaded(player, skeleton, layer)
	var crossfade_legs := _worst(blended_layered, blended_legs, lower)
	check(crossfade_legs <= SAME and _worst(blended_legs, walk, lower) > 0.01,
		"UBL-02 (%s): con el reproductor fundiendo dos clips, piernas intactas (%.4f)" % [side, crossfade_legs])

	# Fundido de 0,2 s a 60 Hz desde apagada: el peso sube por igual y el torso se acerca sin saltos.
	layer.hide_upper(0.0)
	layer.show_upper(UPPER_CLIP, AT, 0.2, 0.0)
	var weights: Array[float] = []
	var errors: Array[float] = []
	var worst_legs := 0.0
	for frame in 14:
		_pose_at(player, skeleton, BASE_CLIP, AT)
		layer.apply(1.0 / 60.0)
		var pose := _poses(skeleton)
		weights.append(layer.weight())
		errors.append(_worst(pose, aim, upper))
		worst_legs = maxf(worst_legs, _worst(pose, walk, lower))
	var even := true
	var closer := true
	for i in range(1, weights.size()):
		var step := weights[i] - weights[i - 1]
		even = even and (is_equal_approx(step, 1.0 / 12.0) or weights[i] == 1.0 and step <= 1.0 / 12.0 + 0.0001)
		closer = closer and errors[i] <= errors[i - 1] + SAME
	check(even and weights[-1] == 1.0 and errors[-1] <= SAME and errors[0] > 0.01,
		"UBL-03 (%s): el peso sube 1/12 por cuadro hasta 1 (%s)" % [side, ", ".join(weights.map(func(w: float) -> String: return "%.2f" % w))])
	check(closer and worst_legs <= SAME,
		"UBL-03 (%s): el torso se acerca al clip sin retroceder y las piernas no se mueven (%.4f)" % [side, worst_legs])

	layer.hide_upper(0.0)
	_pose_at(player, skeleton, BASE_CLIP, AT)
	layer.apply(1.0 / 60.0)
	var back := _worst(_poses(skeleton), walk, range(skeleton.get_bone_count()))
	check(back <= SAME and not layer.active, "UBL-01 (%s): al apagarla vuelve la pose del reproductor (%.5f)" % [side, back])
	model.queue_free()
	await tree.process_frame


## Pose a mitad de pasar de `idle` a BASE_CLIP en 0,2 s; con `layer`, también la capa encima.
func _crossfaded(player: AnimationPlayer, skeleton: Skeleton3D, layer: UpperBodyLayer = null) -> Array[Transform3D]:
	player.play(&"idle", 0.0)
	player.seek(0.0, true)
	player.advance(0.0)
	player.play(BASE_CLIP, 0.2)
	player.seek(AT, true)
	player.advance(0.1)
	if layer != null:
		layer.apply(0.0)
	return _poses(skeleton)


func _pose_at(player: AnimationPlayer, skeleton: Skeleton3D, clip: StringName, time: float) -> Array[Transform3D]:
	player.play(clip, 0.0)
	player.seek(time, true)
	player.advance(0.0)
	return _poses(skeleton)


func _poses(skeleton: Skeleton3D) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_pose(bone))
	return poses


func _worst(a: Array[Transform3D], b: Array[Transform3D], bones: Array) -> float:
	var worst := 0.0
	for bone: int in bones:
		# `angle_to` (arcocoseno) da ≈ 0,001 rad entre cuaterniones iguales; la diferencia de
		# componentes es estable (≈ medio ángulo).
		var qa := a[bone].basis.get_rotation_quaternion()
		var qb := b[bone].basis.get_rotation_quaternion()
		var rotation := minf((qa - qb).length(), (qa + qb).length())
		worst = maxf(worst, a[bone].origin.distance_to(b[bone].origin) + rotation)
	return worst

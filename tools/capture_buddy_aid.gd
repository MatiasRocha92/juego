extends SceneTree

## JUG-055 (D239): captura a un compañero curando al herido en el brazo, con ventana. En el
## laboratorio de heridos: A-SOL-02 recibe una bala en el brazo derecho y va a curarlo el compañero
## libre más cercano. Fotos yendo, curando (dos lados, al principio y a la mitad) y al terminar,
## con la venda en el brazo. Uso:
##   Godot --path . --script res://tools/capture_buddy_aid.gd -- <carpeta_destino>

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const SETTLE_FRAMES: int = 90

var _out_dir: String
var _lab: Lab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_lab = LAB_SCENE.instantiate()
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	for i in SETTLE_FRAMES:
		await physics_frame
	var patient := _lab.registry.get_entity("A-SOL-02") as Soldier
	var event := _lab.damage.new_event("capture", patient.entity_id, patient.get_center(), "bullet", 34.0, _lab.clock.tick)
	event.hit_zone = "arm_right"
	_lab.damage.apply(event)
	_lab.hud.visible = false
	var helper_id := ""
	for frame in 20 * 60:
		await physics_frame
		helper_id = _lab.buddy_aid.helper_of(patient.entity_id)
		if not helper_id.is_empty():
			break
	if helper_id.is_empty():
		print("[CAPTURE] nadie fue a curarlo: %s" % _lab.buddy_aid.patient_blocker(patient, true))
		quit()
		return
	var helper := _lab.registry.get_entity(helper_id) as Soldier
	for i in 30:
		await physics_frame
	_frame_on(helper, patient, 3.5)
	await _save("1_going.png", patient, helper)
	while _lab.buddy_aid.seconds_left(helper_id) < 0.0 and _lab.buddy_aid.is_helping(helper_id):
		await physics_frame
	for shot in [[0.15, "2_start"], [0.55, "3_half"]]:
		while _lab.buddy_aid.is_helping(helper_id) and patient.aid_progress < shot[0]:
			await physics_frame
		_frame_on(helper, patient, 2.6)
		for turn in 2:
			await _save("%s_%d.png" % [shot[1], turn * 90], patient, helper)
			_lab.tactical_camera.rotate_yaw(90.0)
		_lab.tactical_camera.rotate_yaw(-180.0)
	while _lab.buddy_aid.is_helping(helper_id):
		await physics_frame
	for i in 90:
		await physics_frame
	_frame_on(helper, patient, 2.6)
	await _save("4_done.png", patient, helper)
	# De cerca, el antebrazo vendado desde cuatro lados (una cámara propia apuntando al antebrazo:
	# la táctica mira al suelo y deja fuera el pecho).
	var skeleton := patient.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var elbow := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("ArmLower.R")).origin
	var wrist := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Hand.R")).origin
	var target := (elbow + wrist) * 0.5
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	camera.make_current()
	for turn in 4:
		var around := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(90.0 * turn)) * 1.1 + Vector3(0, 0.35, 0)
		camera.look_at_from_position(target + around, target)
		await _save("5_close_%d.png" % (turn * 90), patient, helper)
	quit()


func _frame_on(a: Soldier, b: Soldier, size: float) -> void:
	var middle := (a.global_position + b.global_position) * 0.5
	_lab.tactical_camera.position = Vector3(middle.x, 0, middle.z)
	_lab.tactical_camera.use_orthographic(size)


func _save(file_name: String, patient: Soldier, helper: Soldier) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s · %s · %s · clip %s / %s · vueltas brazo %d" % [path, error_string(error),
		_lab.buddy_aid.describe(helper.entity_id), _lab.buddy_aid.describe(patient.entity_id),
		helper.visual().active_animation(), patient.visual().active_animation(),
		patient.visual().bandage_visual().rings_shown("arm_right")])

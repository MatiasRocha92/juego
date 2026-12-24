extends SceneTree

## JUG-054/056 (D238, D240): captura al herido en una pierna vendándose solo, con ventana. En el
## laboratorio de heridos (sin rojos): A-SOL-02, de pie, recibe una bala en la pierna derecha
## (se tiende girando de costado: `stand_to_bandage_right`); A-SOL-03, ya tendido, en la izquierda
## (`prone_to_bandage_left`). Fotografía cada fase (tenderse, ponerse de costado, la venda en
## varias vueltas, el remate) desde dos lados, y al terminar, tendido y de pie, con la venda
## puesta. Las medidas, en la consola. Uso:
##   Godot --path . --script res://tools/capture_self_bandage.gd -- <carpeta_destino>

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const SETTLE_FRAMES: int = 90
## Momentos fotografiados: [fase, parte hecha de la fase, nombre].
const SHOTS: Array = [
	[Soldier.BandageStage.DOWN, 0.55, "1_down"],
	[Soldier.BandageStage.SETTLE, 0.5, "2_settle"],
	[Soldier.BandageStage.WRAP, 0.02, "3_wrap_start"],
	[Soldier.BandageStage.WRAP, 0.115, "4_wrap_over"],
	[Soldier.BandageStage.WRAP, 0.17, "5_wrap_under"],
	[Soldier.BandageStage.WRAP, 0.55, "6_wrap_half"],
	[Soldier.BandageStage.WRAP, 0.93, "7_wrap_end"],
]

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
	var standing := _lab.registry.get_entity("A-SOL-02") as Soldier
	var prone := _lab.registry.get_entity("A-SOL-03") as Soldier
	_axes(standing)
	prone.posture.get_down()
	while not prone.posture.is_prone() or prone.posture.is_transitioning():
		await physics_frame
	for pair in [[standing, "leg_right"], [prone, "leg_left"]]:
		await _follow(pair[0], pair[1])
	# Un rojo (otro modelo), de pie, en la pierna derecha. Para que los azules no lo retengan
	# («enemigos a la vista»), nadie ve a nadie.
	_lab.perception.process_mode = Node.PROCESS_MODE_DISABLED
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, standing.global_position + Vector3(3, 0, -3), Vector3.FORWARD)
	for i in 30:
		await physics_frame
	for unit in _lab.units:
		for record in unit.memory.records():
			unit.memory.forget(record.entity_id)
	await _follow(red, "leg_right", "red_")
	quit()


func _follow(unit: Soldier, zone: String, prefix: String = "") -> void:
	var event := _lab.damage.new_event("capture", unit.entity_id, unit.get_center(), "bullet", 34.0, _lab.clock.tick)
	event.hit_zone = zone
	_lab.damage.apply(event)
	_lab.tactical_camera.position = Vector3(unit.global_position.x, 0, unit.global_position.z)
	_lab.tactical_camera.use_orthographic(1.7)
	_lab.hud.visible = false
	while not _lab.self_aid.is_bandaging(unit.entity_id):
		await physics_frame
	for shot in SHOTS:
		var stage: Soldier.BandageStage = shot[0]
		if stage == Soldier.BandageStage.DOWN and unit.bandage_from_prone:
			continue
		var reached := false
		for frame in 30 * 60:
			if unit.bandage_stage > stage or not _lab.self_aid.is_bandaging(unit.entity_id):
				break
			if unit.bandage_stage == stage and _progress(unit) >= shot[1]:
				reached = true
				break
			await physics_frame
		if not reached:
			print("[CAPTURE] %s: no llegó a %s" % [unit.entity_id, shot[2]])
			continue
		_report(unit, zone, shot[2])
		_centre_on_chest(unit)
		for turn in 2:
			await _save("%s%s_%s_%d.png" % [prefix, zone, shot[2], turn * 90])
			_lab.tactical_camera.rotate_yaw(90.0)
		_lab.tactical_camera.rotate_yaw(-180.0)
	while _lab.self_aid.is_bandaging(unit.entity_id):
		await physics_frame
	for i in 60:
		await physics_frame
	_report(unit, zone, "8_done")
	await _save("%s%s_8_done.png" % [prefix, zone])
	unit.posture.request(Posture.Stance.STANDING)
	for i in 150:
		await physics_frame
	_report(unit, zone, "9_standing")
	_lab.tactical_camera.use_orthographic(1.6)
	await _save("%s%s_9_standing.png" % [prefix, zone])


## JUG-057: la cámara sobre el pecho (no sobre el origen del soldado), para que la cabeza y la
## rodilla entren en la foto.
func _centre_on_chest(unit: Soldier) -> void:
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var chest := _bone(skeleton, "Chest")
	_lab.tactical_camera.position = Vector3(chest.x, 0, chest.z)


## Parte hecha de la fase en curso (DOWN: la de la postura).
func _progress(unit: Soldier) -> float:
	if unit.bandage_stage == Soldier.BandageStage.DOWN:
		return unit.posture.pose_progress()
	return unit.bandage_progress


func _report(unit: Soldier, zone: String, label: String) -> void:
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var side: String = "L" if zone == "leg_left" else "R"
	var knee := _bone(skeleton, "LegLower." + side)
	var ankle := _bone(skeleton, "Foot." + side)
	var bandage := unit.visual().bandage_visual()
	var roll := "-"
	if bandage.roll_visible():
		roll = "%.3f m del eje" % _off_axis(bandage.roll_position(), knee, ankle)
	print("[CAPTURE] %s %s: %s · clip %s · manos a %.3f/%.3f m del eje de la pantorrilla · vueltas %d · rollo %s" % [
		unit.entity_id, label, Hud.describe(unit, null, null, null, null, null, null, null, _lab.care, _lab.self_aid).replace("
", " · "),
		unit.visual().active_animation(), _off_axis(_bone(skeleton, "Hand.L"), knee, ankle),
		_off_axis(_bone(skeleton, "Hand.R"), knee, ankle), bandage.rings_shown(zone), roll])


## El pie en el espacio de la pantorrilla (¿el hueso va por su Y?) y el radio de la pierna.
func _axes(unit: Soldier) -> void:
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var foot := skeleton.get_bone_rest(skeleton.find_bone("Foot.R")).origin
	print("[CAPTURE] Foot.R en el espacio de LegLower.R: %s (largo %.3f)" % [foot, foot.length()])


func _off_axis(point: Vector3, knee: Vector3, ankle: Vector3) -> float:
	var along := (ankle - knee).normalized()
	var relative := point - knee
	return (relative - along * relative.dot(along)).length()


func _bone(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin


func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])

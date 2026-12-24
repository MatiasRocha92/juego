extends SceneTree

## Evidencia gráfica de estado real: no fuerza clips ni disponibilidad.
const LAB: PackedScene = preload("res://content/maps/labs/lab_weapon_space.tscn")
var _lab: Lab
var _out: String
var _label: Label

func _initialize() -> void:
	_run()

func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	_lab = LAB.instantiate() as Lab
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.autonomous_fire.enabled = false
	_lab.hud.visible = false
	_lab.cover_debug.visible = false
	(_lab.get_node("Presentation/HudLayer") as CanvasLayer).visible = false
	_lab.get_node("FieldToolsLayer").hide()
	var layer := CanvasLayer.new()
	root.add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20, 20)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(_label)
	for unit: Soldier in _lab.units:
		unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
		unit.locomotion.stop()
		unit.global_position = Vector3(-1.2, 0, -8.8)
		unit.face(Vector3.BACK)
		await _wait(50)
		await _save(unit, "standing")
		unit.locomotion.heading = Vector3.BACK
		unit.locomotion.move_to(Vector3(-3.5, 0, -8.8), .1, 1.0)
		unit.locomotion.gait = Locomotion.Gait.TACTICAL
		await _wait(60)
		await _save(unit, "walking")
		unit.locomotion.stop(OrderOutcome.Kind.CANCELLED, true)
		unit.locomotion.heading = Vector3.INF
		await _wait(30)
		unit.face(Vector3.FORWARD)
		unit.weapon.hold_aim(_lab.clock.tick + 300)
		await _wait(12)
		await _save(unit, "raising")
		await _wait(28)
		await _save(unit, "clear")
		unit.global_position = Vector3(15, 0, 12)
	quit()

func _wait(count: int) -> void:
	for frame in count:
		await physics_frame

func _save(unit: Soldier, pose: String) -> void:
	var camera := _lab.tactical_camera.camera
	camera.global_position = unit.global_position + Vector3(-3, 2.4, -1.2)
	camera.look_at(unit.global_position + Vector3.UP * .95)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.5
	var visual := unit.get_node("SoldierVisual") as SoldierVisual
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_label.text = "%s · %s\n%s · %.2f m/s · listo: %s" % [unit.faction_id, pose,
		player.current_animation, GroundMath.flat(unit.velocity).length(), unit.weapon.is_aim_ready()]
	await RenderingServer.frame_post_draw
	var path := _out.path_join(unit.faction_id + "_" + pose + ".png")
	print("[CAPTURE] ", path, " ", _label.text.replace("\n", " / "), " -> ", error_string(root.get_texture().get_image().save_png(path)))

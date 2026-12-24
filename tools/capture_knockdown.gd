extends SceneTree

## JUG-067 (D251): un azul derribado (empujado hacia atrás: cae boca arriba; `front`: hacia
## delante, boca abajo) en el campo de pruebas: la caída, quieto en el suelo, la vuelta a cuerpo a
## tierra, la recogida del fusil y, con una orden de moverse, el levantarse. Capturas cada
## STEP_SECONDS. Uso:
##   Godot --resolution 960x720 --path . --script res://tools/capture_knockdown.gd -- <carpeta existente> [back|front] [top]
## Con `top` (tercer argumento), vista desde arriba. Guarda derribo_<caso>_<décimas>.png y escribe en el registro la fase en cada captura.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const SPOT: Vector3 = Vector3(-12, 0, -50)
const STEP_SECONDS: float = 0.1
## Tras recoger el fusil, espera esto tumbado y luego recibe la orden de moverse.
const ORDER_AFTER_SECONDS: float = 1.0
const AFTER_ORDER_SECONDS: float = 3.0


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var case: String = args[1] if args.size() > 1 else "back"
	var top := args.size() > 2 and args[2] == "top"
	var lab: Lab = LAB_FIELD_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.contact_search.enabled = false
	for unit in lab.units:
		if unit.faction_id != Lab.FACTION_ID:
			unit.global_position += Vector3(0, 0, 200)
	var blues: Array[Soldier] = []
	for unit in lab.units:
		if unit.faction_id == Lab.FACTION_ID:
			blues.append(unit)
	for i in range(1, blues.size()):
		blues[i].global_position = Vector3(30 + i * 1.5, 0, -45)
	var subject := blues[0]
	subject.global_position = SPOT
	subject.face(Vector3.LEFT)
	subject.health.invulnerable = true
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 40.0
	lab.add_child(camera)
	camera.look_at_from_position(SPOT + Vector3(0.5, 1.8, 4.2), SPOT + Vector3(0.4, 0.3, 0))
	camera.make_current()
	for i in 10:
		await physics_frame
	var push := Vector3(1.0, 0, 0) if case == "back" else Vector3(-1.0, 0, 0)
	subject.knock_down(push, 4.0, true)
	var start := lab.clock.tick
	var next := 0.0
	var picked_at := -1.0
	var ordered_at := -1.0
	while true:
		await physics_frame
		var seconds := float(lab.clock.tick - start) / SimulationClock.TICKS_PER_SECOND
		if picked_at < 0.0 and subject.concussion.pickups > 0:
			picked_at = seconds
		if ordered_at < 0.0 and picked_at >= 0.0 and seconds >= picked_at + ORDER_AFTER_SECONDS:
			ordered_at = seconds
			subject.move_to(subject.global_position + Vector3(0, 0, 3))
		if ordered_at >= 0.0 and seconds >= ordered_at + AFTER_ORDER_SECONDS:
			break
		if seconds > 20.0:
			break
		if seconds < next:
			continue
		var at := subject.global_position
		if top:
			camera.look_at_from_position(at + Vector3(0.0, 3.2, 0.3), at, Vector3.FORWARD)
		else:
			camera.look_at_from_position(at + Vector3(0.3, 1.6, 3.6), at + Vector3(0.2, 0.3, 0))
		var file := out_dir.path_join("derribo_%s_%03d.png" % [case, roundi(seconds * 10)])
		await _shot(file)
		var visual := subject.visual()
		var prop := visual.weapon_prop() if visual != null else null
		var local := subject.global_transform.affine_inverse() * prop.global_position if prop != null else Vector3.ZERO
		print("[KNOCK] %.2f s fase=%d postura=%d anim=%s nodo=%s fusil(local)=%s" % [seconds, subject.concussion.phase,
			subject.posture.stance, visual._active if visual != null else "", at, local])
		if prop != null and (subject.concussion.phase == Concussion.Phase.PICKUP or (picked_at >= 0.0 and seconds < picked_at + 1.5)):
			var barrel := prop.global_basis * prop.muzzle_local
			print("[RIFLE] %.2f s altura=%.2f inclinación=%.0f° estado=%d" % [seconds, prop.global_position.y,
				rad_to_deg(asin(clampf(barrel.normalized().y, -1.0, 1.0))), prop.state])
		next += STEP_SECONDS
	quit()


func _shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)

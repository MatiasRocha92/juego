extends SceneTree

## JUG-068 (D252): capturas de las heridas que se ven, en el campo de pruebas. Uso:
##   Godot --resolution 960x720 --path . --script res://tools/capture_wounds.gd -- <carpeta existente> [hits|pool|artillery|devastation|open|mg] [red]
## - hits: cuatro balas (pecho, brazo, muslo, espinilla) a un azul de pie de vida infinita.
## - pool: un azul abatido de un tiro; el charco a los 2, 10 y 25 s.
## - artillery: un proyectil de 152 mm a 4 m de un azul (destrozo) y a 9 m de otro.
## - devastation: muslo, brazo entero, cara y tronco forzados a un azul muerto.
## - open: cara y tronco abiertos a un azul de pie de vida infinita, de cerca (JUG-070).
## - mg: un rojo con la ametralladora de 12,7 mm tira a las piernas de un azul hasta arrancarle algo.
## Guarda heridas_<modo>_<n>.png.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MG: WeaponDefinition = preload("res://content/definitions/weapons/mg_12_7_provisional.tres")
const SPOT: Vector3 = Vector3(-12, 0, -50)

var _lab: Lab
var _out: String
var _mode: String
var _camera: Camera3D
var _shots: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else OS.get_user_data_dir()
	_mode = args[1] if args.size() > 1 else "hits"
	GoreSettings.set_enabled(true, false)
	_lab = LAB_FIELD_SCENE.instantiate()
	root.add_child(_lab)
	if not _lab.is_ready_for_commands:
		await _lab.ready_for_commands
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	_lab.contact_search.enabled = false
	var blues: Array[Soldier] = []
	var reds: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == Lab.FACTION_ID:
			blues.append(unit)
		else:
			reds.append(unit)
			unit.global_position = Vector3(40 + reds.size() * 2.0, 0, 40)
	for i in blues.size():
		blues[i].global_position = Vector3(30 + i * 1.5, 0, -45)
	for layer in _lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_lab.add_child(_camera)
	_camera.make_current()
	# Tercer argumento «red»: el sujeto es un rojo (otro modelo).
	var subject := reds[0] if args.size() > 2 and args[2] == "red" else blues[0]
	subject.global_position = SPOT
	subject.face(Vector3.LEFT)
	for i in 10:
		await physics_frame
	match _mode:
		"hits":
			subject.health.invulnerable = true
			var from := Vector3.LEFT
			for height: float in [1.3, 1.25, 0.75, 0.3]:
				var side := 0.3 if is_equal_approx(height, 1.25) else (0.1 if height < 1.0 else 0.0)
				var point := subject.global_position + Vector3(-0.15, height, side)
				_hit(subject, point, -from, "bullet")
			_look(subject.global_position + Vector3(0, 0.9, 0), Vector3(-2.2, 0.4, 0.9))
			await _wait(0.15)
			await _shot()
			await _wait(1.5)
			await _shot()
			_look(subject.global_position + Vector3(0, 0.9, 0), Vector3(2.0, 0.4, -0.9))
			await _shot()
		"pool":
			_hit(subject, subject.get_center(), Vector3.RIGHT, "bullet", 100.0)
			for seconds: float in [2.0, 10.0, 25.0]:
				await _wait_until(seconds)
				_look(subject.visual().hips_point(), Vector3(-1.6, 1.6, 1.2))
				var pool := subject.visual().wounds().pool()
				print("[WOUNDS] %.0f s: charco %s en %s, cadera %s, %d manchas en el suelo" % [seconds,
					pool.size if pool != null else Vector3.ZERO, pool.global_position if pool != null else Vector3.ZERO,
					subject.visual().hips_point(), _lab.find_children("GroundBlood", "Decal", true, false).size()])
				await _shot()
		"artillery":
			var other := blues[1]
			other.global_position = SPOT + Vector3(0, 0, 5.0)
			other.face(Vector3.LEFT)
			for i in 3:
				await physics_frame
			var report := _lab.explosions.detonate(ARTILLERY, SPOT + Vector3(0.0, 0, -4.0))
			print("[WOUNDS] destrozo %s; amputaciones %s; muertos %s" % [report.devastations, report.amputations, report.blast_ids])
			_look(SPOT + Vector3(0, 0.5, 2.0), Vector3(-6.0, 3.5, 2.0))
			await _wait(0.4)
			await _shot()
			await _wait(4.0)
			await _shot()
			var body := subject.visual().hips_point()
			_look(body, Vector3(-1.5, 1.4, 1.1))
			await _shot()
			_look(body, Vector3(1.5, 1.4, -1.1))
			await _shot()
			body = other.visual().hips_point()
			_look(body, Vector3(-1.5, 1.4, 1.1))
			await _shot()
		"devastation":
			# Destrozo forzado (el del proyectil sale al azar): muslo, brazo entero, cara y tronco.
			var origin := subject.global_position + Vector3(2.0, 0.3, 1.0)
			_hit(subject, subject.get_center(), Vector3.LEFT, "blast", 10000.0)
			for zone: String in ["thigh_left", "upper_arm_right", "face", "torso"]:
				subject.health.amputate(zone, origin)
			await _wait(3.0)
			var body := subject.visual().hips_point()
			_look(body, Vector3(1.2, 1.6, 0.6))
			await _shot()
			_look(body + Vector3(-0.6, 0, 0), Vector3(-0.3, 1.2, 0.9))
			await _shot()
			_look(body, Vector3(-1.2, 1.6, -0.6))
			await _shot()
		"open":
			# JUG-070: cara y tronco abiertos, de pie (vida infinita) y de cerca; la explosión, delante.
			subject.health.invulnerable = true
			var origin := subject.global_position + Vector3(-3.0, 0.5, 0.6)
			for zone: String in ["face", "torso"]:
				subject.health.amputate(zone, origin)
			var holes := subject.visual().devastation().holes() if subject.visual().devastation() != null else []
			print("[WOUNDS] agujeros %s" % [holes])
			await _wait(0.5)
			var skeleton := subject.visual().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
			var head: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
			_look(head + Vector3(0, 0.06, 0), Vector3(-0.55, 0.05, 0.2))
			await _shot()
			_look(head + Vector3(0, 0.06, 0), Vector3(-0.4, 0.1, -0.4))
			await _shot()
			var chest := head + Vector3(0, -0.35, 0)
			_look(chest, Vector3(-0.8, 0.1, 0.35))
			await _shot()
			_look(chest, Vector3(-0.6, 0.25, -0.6))
			await _shot()
			# Muerto y tendido (lo normal tras un destrozo): pecho y cara desde arriba.
			subject.health.invulnerable = false
			_hit(subject, subject.get_center(), Vector3.RIGHT, "blast", 10000.0)
			await _wait(3.0)
			var body := subject.visual().ragdoll()
			chest = body.chest.global_position if body != null and body.chest != null else subject.visual().hips_point()
			head = chest
			for bone in subject.visual().find_children("*", "PhysicalBone3D", true, false):
				if (bone as PhysicalBone3D).bone_name == "Head":
					head = (bone as PhysicalBone3D).global_position
			print("[WOUNDS] tendido: cabeza %s, pecho %s, cadera %s" % [head, chest, subject.visual().hips_point()])
			_look(chest, Vector3(0.3, 0.75, 0.25))
			await _shot()
			_look(head, Vector3(0.2, 0.5, 0.15))
			await _shot()
		"mg":
			var gunner := reds[0]
			gunner.global_position = SPOT + Vector3(-15, 0, 0)
			gunner.face(Vector3.RIGHT)
			gunner.weapon.definition = MG
			# De vida infinita: sigue en pie y capaz, así cada bala puede arrancar algo.
			subject.health.invulnerable = true
			for i in 30:
				await physics_frame
			var tries := 0
			while subject.health.amputations.is_empty() and tries < 40:
				gunner.fire_control.fire_shot(subject.global_position + Vector3(0, 0.45, 0), subject)
				tries += 1
				await physics_frame
			print("[WOUNDS] %d tiros; amputaciones %s; estado %s" % [tries, subject.health.amputations.keys(), subject.health.describe()])
			await _wait(2.5)
			_look(subject.visual().hips_point(), Vector3(-1.6, 1.4, 1.2))
			await _shot()
	quit()


func _hit(victim: Soldier, point: Vector3, direction: Vector3, kind: String, amount: float = 30.0) -> void:
	var event := _lab.damage.new_event("test", victim.entity_id, point, kind, amount, _lab.clock.tick)
	event.direction = direction.normalized()
	event.hit_zone = FireControl.hit_zone_of(victim, point, event.direction)
	_lab.damage.apply(event)


func _look(target: Vector3, offset: Vector3) -> void:
	_camera.look_at_from_position(target + offset, target)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60):
		await physics_frame


var _start_tick: int = -1


func _wait_until(seconds: float) -> void:
	if _start_tick < 0:
		_start_tick = _lab.clock.tick
	while float(_lab.clock.tick - _start_tick) / 60.0 < seconds:
		await physics_frame


func _shot() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	_shots += 1
	var file := _out.path_join("heridas_%s_%d.png" % [_mode, _shots])
	root.get_texture().get_image().save_png(file)
	print("[CAPTURE] %s" % file.get_file())

extends SceneTree

## JUG-228: el tripulante azul (assets/characters/crew_blue.glb) al lado de un soldado azul, en el
## mismo esqueleto y las mismas animaciones. Uso:
##   Godot --path . --resolution 1600x900 --fixed-fps 60 --script res://tools/capture_crew_blue.gd -- <carpeta>
## Guarda `crew_<pose>_<vista>.png` (poses idle, walk, crouch, aim; vistas front, side, back y
## close, de cerca a hombros, codos y casco) y `crew_bradley.png` (tripulación bajada del Bradley).

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const VEHICLE_LAB: PackedScene = preload("res://content/maps/labs/lab_vehicle.tscn")
const CENTER := Vector3(-35.4, 0.0, -40.0)
## pose → [clip, segundo]
const POSES: Dictionary = {
	"idle": [&"idle", 0.5],
	"walk": [&"walk", 0.3],
	"crouch": [&"crouch_idle", 0.5],
	"aim": [&"aim", 0.2],
}
## vista → [dirección de la cámara desde el centro, distancia, altura del ojo, altura mirada, fov]
## Los soldados miran hacia -Z (el modelo va girado; ver SoldierVisual.setup).
const VIEWS: Dictionary = {
	"front": [Vector3(0, 0, -1), 6.5, 1.1, 0.9, 30.0],
	"side": [Vector3(-1, 0, 0.0001), 6.5, 1.1, 0.9, 30.0],
	"back": [Vector3(0, 0, 1), 6.5, 1.1, 0.9, 30.0],
	"close": [Vector3(-0.55, 0, -1), 2.2, 1.45, 1.2, 30.0],
	"close_back": [Vector3(-0.55, 0, 1), 2.2, 1.35, 1.05, 30.0],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var lab := LAB.instantiate() as LabField
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek, lab.help_calls,
			lab.contact_search]:
		service.set("enabled", false)
	for layer in lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var crew := lab.player_units[0] as Soldier
	var soldier := lab.player_units[1] as Soldier
	for unit: Soldier in lab.units:
		if unit != crew and unit != soldier:
			unit.global_position = Vector3(unit.global_position.x + 60.0, 0, unit.global_position.z + 60.0)
	crew.global_position = CENTER + Vector3(-0.6, 0, 0)
	soldier.global_position = CENTER + Vector3(0.6, 0, 0)
	for unit: Soldier in [crew, soldier]:
		unit.face(unit.global_position + Vector3(0, 0, 1))
	var changed := crew.visual().set_body_variant(SoldierVisual.BODY_VARIANT_CREW)
	print("[CAPTURE] crew variant -> %s (%s)" % [changed, crew.visual().body_variant()])
	for i in 30:
		await physics_frame
	var camera := lab.tactical_camera.camera
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	for pose: String in POSES:
		var clip: StringName = POSES[pose][0]
		for unit: Soldier in [crew, soldier]:
			for player: AnimationPlayer in unit.visual().find_children("*", "AnimationPlayer", true, false):
				player.active = true
				if not player.has_animation(clip):
					print("[CAPTURE] missing clip ", clip)
					continue
				player.play(clip, 0.0)
				player.seek(float(POSES[pose][1]), true)
				player.active = false
		for view: String in VIEWS:
			var spec: Array = VIEWS[view]
			var target := CENTER if not view.begins_with("close") else crew.global_position
			var direction := (spec[0] as Vector3).normalized()
			camera.fov = spec[4]
			camera.global_position = target + direction * float(spec[1]) + Vector3.UP * float(spec[2])
			camera.look_at(target + Vector3.UP * float(spec[3]))
			await _save(out_dir, "crew_%s_%s.png" % [pose, view])
	lab.queue_free()
	await process_frame
	await _bradley(out_dir)
	quit()


## La tripulación azul en el Bradley y bajada al lado (conductor, tirador, jefe).
func _bradley(out_dir: String) -> void:
	var lab := VEHICLE_LAB.instantiate()
	root.add_child(lab)
	for i in 60:
		await physics_frame
	var vehicles := lab.find_children("*", "TrackedVehicle", true, false)
	var seen: Array[Soldier] = []
	for v: Node in vehicles:
		var crew_node := v.get("crew") as VehicleCrew
		if crew_node == null:
			continue
		for role: String in VehicleCrew.CREW_ROLES:
			var s := crew_node.occupant(role)
			if s != null:
				seen.append(s)
				print("[CAPTURE] %s %s faction=%s variant=%s" % [v.name, role, s.faction_id, s.visual().body_variant()])
	if vehicles.is_empty() or seen.is_empty():
		print("[CAPTURE] crew_bradley: no hay tripulación en el laboratorio de vehículos")
		lab.queue_free()
		return
	var vehicle := vehicles[0] as Node3D
	var crew_node := vehicle.get("crew") as VehicleCrew
	var out: Array[Soldier] = []
	for role: String in VehicleCrew.CREW_ROLES:
		var s := crew_node.occupant(role)
		if s != null:
			out.append(s)
	print("[CAPTURE] evacuate -> %s" % crew_node.evacuate())
	for i in 1200:
		await physics_frame
		if not crew_node.is_evacuating() and i > 60:
			break
	for i in 60:
		await physics_frame
	print("[CAPTURE] evacuation %s, inside %d" % [crew_node.last_outcome, crew_node.count()])
	var camera := get_root().get_camera_3d()
	if camera == null:
		lab.queue_free()
		return
	var center := Vector3.ZERO
	for s: Soldier in out:
		center += s.global_position
	center /= maxf(out.size(), 1)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 35.0
	camera.global_position = center + (center - vehicle.global_position).normalized() * 6.0 + Vector3.UP * 2.5
	camera.look_at(center + Vector3.UP * 0.9)
	await _save(out_dir, "crew_bradley.png")
	lab.queue_free()


func _save(out_dir: String, file: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print("[CAPTURE] %s -> %s" % [file, error_string(image.save_png(out_dir.path_join(file)))])

extends SceneTree

## JUG-031 (F2-3): de cerca, un soldado que trota apuntando (Mayús + clic) y dispara en marcha
## de lado o hacia atrás al rojo B-SOL-01 (en 0, 0, 20). Uso:
##   Godot --resolution 1280x720 --path . --script res://tools/capture_strafe.gd -- <carpeta existente>
##       [lado|atras] [A|B]
## Guarda strafe_<recorrido>_<bando>_<vista>_<n>.png (vistas: lado, frente, arriba) en tres momentos.
## Con B el que anda es rojo y el blanco, un azul nuevo en el mismo sitio.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const ROUTES: Dictionary = {
	"lado": [Vector3(14, 0, 22.5), Vector3(14, 0, 17.5)],
	"atras": [Vector3(6, 0, 10), Vector3(8.572, 0, 5.713)],
}
const VIEWS: Dictionary = {
	"lado": Vector3(3.2, 1.2, 0.0),
	"frente": Vector3(-1.2, 1.3, 3.0),
	"arriba": Vector3(0.6, 4.0, 0.4),
}
const SHOT_FRAMES: Array[int] = [90, 140, 190]


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var route: String = "atras" if args.has("atras") else "lado"
	var red := args.has("B")
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.hud.set("visible", false)
	lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	lab.autonomous_fire.enabled = true
	lab.postures.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.contact_search.enabled = false
	SoldierVisual.animation_lod_enabled = false
	var enemy := lab.registry.get_entity("B-SOL-01") as Soldier
	var faction := Lab.FACTION_ID
	if red:
		# El rojo dispara a un azul que ocupa el sitio de B-SOL-01.
		var spot := enemy.global_position
		enemy.global_position = spot + Vector3(-30, 0, 0)
		enemy = lab.spawn_soldier(Lab.FACTION_ID, spot, Vector3.FORWARD, true)
		# Los azules del laboratorio, lejos: el rojo dispara al más cercano.
		for id: String in ["A-SOL-01", "A-SOL-02"]:
			(lab.registry.get_entity(id) as Soldier).global_position = Vector3(-28, 0, -28 + 2 * int(id.ends_with("2")))
		faction = LabField.HOSTILE_FACTION_ID
	enemy.health.max_health = 100000.0
	enemy.health.current = 100000.0
	_hold_fire(lab, ["A-SOL-01", "A-SOL-02", enemy.entity_id], Lab.FACTION_ID)
	_hold_fire(lab, ["B-SOL-01"], LabField.HOSTILE_FACTION_ID)
	var from: Vector3 = ROUTES[route][0]
	var walker := lab.spawn_soldier(faction, from, GroundMath.flat(enemy.global_position - from).normalized())
	for i in 30:
		await physics_frame
	var ids: Array[String] = [walker.entity_id]
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, faction, ids, ROUTES[route][1])
	command.parameters[Command.GAIT_PARAMETER] = Command.GAIT_TACTICAL
	lab.dispatcher.submit(command)
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	camera.current = true
	var frame := 0
	var side := "B" if red else "A"
	for shot in SHOT_FRAMES.size():
		while frame < SHOT_FRAMES[shot]:
			await process_frame
			frame += 1
		for view: String in VIEWS:
			var center := walker.global_position + Vector3.UP * 0.9
			camera.global_position = center + VIEWS[view]
			camera.look_at(center, Vector3.UP if view != "arriba" else Vector3.FORWARD)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out_dir.path_join("strafe_%s_%s_%s_%d.png" % [route, side, view, shot]))
			frame += 1
		print("[CAPTURE] %s %s %d: dispara en marcha %s, %.2f m/s, giro %.1f°, clip %s" % [route, side, shot,
			walker.fire_control.is_firing_on_move(), GroundMath.flat(walker.velocity).length(),
			walker.visual().stride_twist().yaw_degrees(), walker.visual().active_animation()])
	quit()


func _hold_fire(lab: Lab, ids: Array[String], faction_id: String) -> void:
	var command := lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID, faction_id, ids, Vector3.ZERO)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	lab.dispatcher.submit(command)

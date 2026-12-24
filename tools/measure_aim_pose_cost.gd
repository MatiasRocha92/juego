extends SceneTree

## JUG-023: coste de AimPose con muchos soldados apuntando a la vez (laboratorio de posturas:
## 24 azules con vida infinita disparan al rojo B-SOL-01, que tiene alto el fuego). Duración
## media del cuadro (CPU, sin vsync), con y sin AimPose. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_aim_pose_cost.gd -- [--off]

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const WARMUP_FRAMES: int = 240
const FRAMES: int = 600


func _initialize() -> void:
	_run()


func _run() -> void:
	AimPose.enabled = not OS.get_cmdline_user_args().has("--off")
	SoldierVisual.animation_lod_enabled = false
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	lab.postures.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.contact_search.enabled = false
	var enemy := lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.health.invulnerable = true
	var hold := lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID, LabField.HOSTILE_FACTION_ID, [enemy.entity_id] as Array[String], Vector3.ZERO)
	hold.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	lab.dispatcher.submit(hold)
	var units: Array[Soldier] = []
	for row in 3:
		for column in 8:
			var unit := lab.spawn_soldier(Lab.FACTION_ID, Vector3(-10.5 + column * 3.0, 0, 2 + row * 3.0), Vector3.BACK, true)
			if unit != null:
				units.append(unit)
	for i in WARMUP_FRAMES:
		await process_frame
	var start := Time.get_ticks_usec()
	var active := 0
	for i in FRAMES:
		await process_frame
		for unit in units:
			if unit.visual().aim_pose().active:
				active += 1
	print("[AIM COST] AimPose %s · %d soldados · %.3f ms/cuadro (%.1f activos)" % [
		"encendido" if AimPose.enabled else "apagado", units.size(), (Time.get_ticks_usec() - start) / 1000.0 / FRAMES, float(active) / FRAMES])
	quit()

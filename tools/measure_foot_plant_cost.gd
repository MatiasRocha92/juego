extends SceneTree

## JUG-022 (F2-5): coste de FootPlant con muchos soldados en suelo desigual (la rampa del
## laboratorio de heridos). Mide la duración media del cuadro (CPU, sin vsync) con ellos quietos
## en la rampa y luego andando de un lado a otro de ella. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_foot_plant_cost.gd -- [--off]

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const COLUMNS: Array[float] = [11.0, 12.2, 13.4, 14.6, 15.8, 17.0]
const ROWS: Array[float] = [-3.0, -1.8, -0.6, 0.6, 1.8]
const WARMUP_FRAMES: int = 120
const FRAMES: int = 600


func _initialize() -> void:
	_run()


func _run() -> void:
	FootPlant.enabled = not OS.get_cmdline_user_args().has("--off")
	SoldierVisual.animation_lod_enabled = false
	var lab: Lab = LAB_SCENE.instantiate()
	root.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	var space := lab.get_world_3d().direct_space_state
	var units: Array[Soldier] = []
	for x in COLUMNS:
		for z in ROWS:
			var at := Vector3(x, 0, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5.0, at + Vector3.DOWN, 1))
			var unit := lab.spawn_soldier(Lab.FACTION_ID, hit["position"] if not hit.is_empty() else at, Vector3.LEFT)
			if unit != null:
				units.append(unit)
	for i in WARMUP_FRAMES:
		await process_frame
	var still := await _measure(units)
	for unit in units:
		unit.move_to(Vector3(unit.global_position.x, 0, -unit.global_position.z))
	for i in 30:
		await process_frame
	var moving := await _measure(units)
	print("[FOOT COST] FootPlant %s · %d soldados en la rampa · quietos %.3f ms/cuadro (%.1f activos) · andando %.3f ms/cuadro (%.1f activos)" % [
		"encendido" if FootPlant.enabled else "apagado", units.size(), still["ms"], still["active"], moving["ms"], moving["active"]])
	quit()


func _measure(units: Array[Soldier]) -> Dictionary:
	var start := Time.get_ticks_usec()
	var active := 0
	for i in FRAMES:
		await process_frame
		for unit in units:
			if unit.visual().foot_plant().active:
				active += 1
	return {"ms": (Time.get_ticks_usec() - start) / 1000.0 / FRAMES, "active": float(active) / FRAMES}

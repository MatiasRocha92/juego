extends SceneTree

## JUG-318: cuánto tarda en el momento cada baja que se ve: miembro arrancado, cara o tronco destrozados, derribo y muerte.
##   Godot --path . --script res://tools/bench_casualties.gd
## Primera vuelta: el primero de cada cosa. Segunda: otro soldado del mismo modelo.

var _lab: MapLab


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	MapLab.pending_map = (load("res://tools/capture_bmis_hud.gd") as GDScript).build_map()
	_lab = (load("res://content/maps/play/map_play.tscn") as PackedScene).instantiate() as MapLab
	root.add_child(_lab)
	while not _lab.is_ready_for_commands:
		await physics_frame
	for i in 120:
		await process_frame
	var teams := {}
	for unit in _lab.units:
		if not teams.has(unit.faction_id):
			teams[unit.faction_id] = []
		(teams[unit.faction_id] as Array).append(unit)
	var steps: Array[String] = ["shin_left", "thigh_right", "forearm_left", "upper_arm_right", "face", "torso"]
	for team: String in teams:
		var soldiers: Array = teams[team]
		print("[bajas] bando %s, %d soldados" % [team, soldiers.size()])
		for turn in 2:
			var line: Array[String] = []
			for k in steps.size():
				var who: Soldier = soldiers[(turn * 3 + k) % soldiers.size()]
				line.append("%s %s" % [steps[k], await _time(func() -> void: who.health.amputate(steps[k], who.global_position + Vector3(1.5, 0.2, 0.5)))])
			print("  vuelta %d: %s" % [turn + 1, " · ".join(line)])
	var rest: Array = _lab.units.filter(func(s: Soldier) -> bool: return s.is_capable())
	for k in mini(rest.size(), 4):
		var who: Soldier = rest[k]
		if k < 2:
			print("  derribo %s" % await _time(func() -> void: who.knock_down(Vector3(3, 0, 1), 3.0, true)))
		else:
			print("  muerte %s" % await _time(func() -> void: _lab.explosions.damage_service().apply(_event(who))))
	quit()


func _event(who: Soldier) -> DamageEvent:
	var event := _lab.explosions.damage_service().new_event("", who.entity_id, who.get_aim_point(), "blast", 500.0, 0)
	event.direction = Vector3.RIGHT
	event.hit_zone = "torso"
	return event


## Lo que tarda la llamada y el peor de los 25 cuadros que siguen (ms).
func _time(what: Callable) -> String:
	await physics_frame
	var t0 := Time.get_ticks_usec()
	what.call()
	var now := Time.get_ticks_usec() - t0
	await process_frame
	var worst := 0
	var last := Time.get_ticks_usec()
	for i in 25:
		await process_frame
		worst = maxi(worst, Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
	return "%.1f (después %.0f)" % [now / 1000.0, worst / 1000.0]

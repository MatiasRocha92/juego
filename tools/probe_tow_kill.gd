extends SceneTree

## JUG-289: qué hace un TOW contra un Bradley según el ángulo: rayos reales desde todos los lados y alturas de tiro. Uso:
##   Godot --headless --path . --script res://tools/probe_tow_kill.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var v := TrackedVehicle.create(load("res://content/definitions/vehicles/bradley_m3a3.tres"), "BLANCO")
	world.add_child(v)
	v.place_on_ground(Vector3.ZERO)
	v.freeze = true
	for i in 5:
		await physics_frame
	var tow: ArmorPenetration = load("res://content/definitions/vehicles/tow_bgm71e.tres").armor
	var space := world.get_world_3d().direct_space_state
	for yaw_deg in range(0, 360, 30):
		var tally := {}
		for k in 60:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw_deg + randf_range(-15, 15)))
			var aim := Vector3(randf_range(-0.6, 0.6), randf_range(0.8, 2.2), randf_range(-0.6, 0.6))
			var ray := PhysicsRayQueryParameters3D.create(aim - dir * 60.0 + Vector3.UP * randf_range(0.0, 4.0), aim, VehicleDamageModel.HIT_MASK)
			var hit := space.intersect_ray(ray)
			var key := "sin tocar"
			if not hit.is_empty():
				var r := v.damage_model.resolve_ray_hit(hit, (ray.to - ray.from).normalized(), tow, 60.0, "")
				key = String(r["outcome_name"]) if r["region"] != "" else "sin chapa"
				if r["outcome"] == VehicleDamageModel.Outcome.RICOCHET:
					key += " " + String(r["region"])
				v.damage_model.dev_restore()
			tally[key] = int(tally.get(key, 0)) + 1
		print("%3d° %s" % [yaw_deg, tally])
	quit()

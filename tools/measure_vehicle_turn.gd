extends SceneTree

## JUG-215: mide el giro en marcha del Bradley en un llano de 400 × 400 m. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tools/measure_vehicle_turn.gd
## Para cada velocidad (20, 35 y 45 km/h): acelera derecho con el acelerador que da esa velocidad,
## gira con steer 1 sin frenar durante 8 s y mide, en los últimos 3 s: velocidad, giro (°/s), radio,
## aceleración lateral (g), deriva (ángulo entre el frente y la velocidad) y balanceo del casco.
## Imprime una línea [MEDIDA] por velocidad. También mide el giro en el lugar (steer 1 parado).

const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")

var _world: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	for kmh: float in [20.0, 35.0, 45.0]:
		await _measure_turn(kmh)
	await _measure_pivot()
	quit()


func _new_vehicle() -> TrackedVehicle:
	_world = Node3D.new()
	root.add_child(_world)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400.0, 2.0, 400.0)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -1.0, 0.0)
	_world.add_child(body)
	var v := TrackedVehicle.create(BRADLEY, "TURN")
	_world.add_child(v)
	v.place_on_ground(Vector3(0.0, 0.0, 150.0))
	return v


func _measure_turn(kmh: float) -> void:
	var v := _new_vehicle()
	await _physics(60)
	var top := BRADLEY.max_speed_mps(false)
	v.set_drive(clampf(kmh / 3.6 / top, 0.0, 1.0), 0.0)
	var waited := 0
	while v.forward_speed() < kmh / 3.6 - 0.15 and waited < 1800:
		await physics_frame
		waited += 1
	await _physics(60)
	var entry := v.forward_speed()
	v.set_drive(clampf(kmh / 3.6 / top, 0.0, 1.0), 1.0)
	var speeds := 0.0
	var yaw_rates := 0.0
	var lateral := 0.0
	var slip := 0.0
	var roll_peak := 0.0
	var min_speed := INF
	var samples := 0
	var rise := -1.0
	var rates := PackedFloat32Array()
	for i in 480:
		await physics_frame
		rates.append(absf(v.angular_velocity.y))
		var speed := GroundMath.flat(v.linear_velocity).length()
		min_speed = minf(min_speed, v.forward_speed())
		var roll := rad_to_deg(asin(clampf(v.global_transform.basis.x.y, -1.0, 1.0)))
		roll_peak = maxf(roll_peak, absf(roll))
		if i >= 300:
			var forward := GroundMath.flat(-v.global_transform.basis.z).normalized()
			var flat_v := GroundMath.flat(v.linear_velocity)
			speeds += speed
			yaw_rates += absf(v.angular_velocity.y)
			lateral += absf(v.angular_velocity.y) * speed
			slip += rad_to_deg(absf(forward.signed_angle_to(flat_v.normalized(), Vector3.UP))) if speed > 0.3 else 0.0
			samples += 1
	var mean_speed := speeds / samples
	var mean_rate := yaw_rates / samples
	var overshoot := 0.0
	for i in rates.size():
		if rise < 0.0 and rates[i] >= mean_rate * 0.9:
			rise = i / 60.0
		overshoot = maxf(overshoot, rates[i] / maxf(mean_rate, 0.0001) - 1.0)
	# Soltar el giro: cuánto sigue girando al segundo.
	v.set_drive(clampf(kmh / 3.6 / top, 0.0, 1.0), 0.0)
	await _physics(60)
	var residual := rad_to_deg(absf(v.angular_velocity.y))
	print("[MEDIDA] giro a %.0f km/h (entró a %.1f): velocidad en la curva %.1f km/h (mín. %.1f), giro %.1f °/s, radio %.1f m, lateral %.2f g, deriva %.1f°, balanceo pico %.2f°; 90 %% del giro en %.2f s, exceso %.0f %%, al soltar 1 s después %.1f °/s" % [
		kmh, entry * 3.6, mean_speed * 3.6, min_speed * 3.6, rad_to_deg(mean_rate),
		mean_speed / maxf(mean_rate, 0.0001), lateral / samples / 9.81, slip / samples, roll_peak, rise, overshoot * 100.0, residual])
	_world.queue_free()
	await _physics(3)


func _measure_pivot() -> void:
	var v := _new_vehicle()
	await _physics(60)
	var start := v.global_position
	v.set_drive(0.0, 1.0)
	await _physics(120)
	var yaw0 := v.global_rotation.y
	await _physics(120)
	var turned := absf(rad_to_deg(angle_difference(yaw0, v.global_rotation.y)))
	print("[MEDIDA] giro en el lugar: %.1f °/s, desplazamiento %.2f m" % [turned / 2.0, GroundMath.flat(v.global_position - start).length()])
	_world.queue_free()
	await _physics(3)


func _physics(count: int) -> void:
	for i in count:
		await physics_frame

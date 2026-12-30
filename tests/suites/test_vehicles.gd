extends TestSuite

## JUG-211 (D449): vehículo con oruga (Bradley M3A3). Torreta y cañón con límites y velocidades,
## suspensión independiente, manejo, cinta de eslabones, rotura por explosión, reparación, rig.json y
## coste por cuadro. Usa el laboratorio de vehículos (sin teclado: comandos directos).

const MUZZLE_LIFTS_MIN: int = 8
const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const LOG_PATH: String = "res://logs/jug211/medidas_test_vehicles.txt"
const LOG_PATH_214: String = "res://logs/jug214/medidas_test_vehicles.txt"
const LOG_PATH_215: String = "res://logs/jug215/medidas_test_vehicles.txt"
const LOG_PATH_217: String = "res://logs/jug217/medidas_test_vehicles.txt"
const LOG_PATH_225: String = "res://logs/jug225/medidas_test_vehicles.txt"
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const MAIN_MAP_ID: String = "jug217_vehiculos"
## Carril llano para arrancar y frenar (JUG-214): X = 45, de Z = +90 hacia −Z.
const PITCH_LANE: Vector3 = Vector3(45.0, 0.0, 90.0)

var _log: PackedStringArray = []


func run() -> void:
	await _test_turret()
	await _test_settle_and_drive()
	await _test_step_suspension()
	await _test_blast_and_repair()
	_test_rig_sources()
	await _test_provisional_vehicle()
	await _test_cost()
	await _test_pitch()
	await _test_fire_rate_and_recoil()
	await _test_recoil_impulse()
	await _test_case_ejection()
	await _test_case_cap()
	await _test_burst_cost()
	_test_tracer_span()
	await _test_tracer_from_muzzle()
	_test_muzzle_smoke_shape()
	await _test_impact_effect()
	await _test_turn_at_speed()
	await _test_driver_side_target()
	await _test_driver_pivot_start()
	await _test_driver_queue()
	await _test_driver_stop()
	await _test_driver_reverse()
	await _test_driver_stuck()
	await _test_gunner()
	await _test_lab_orders()
	await _test_nav_route_around_wall()
	await _test_nav_invalidate()
	await _test_nav_retry()
	await _test_formation()
	await _test_lab_hud_compact()
	await _test_lab_obstacle_course()
	await _test_lab_scenery()
	await _test_main_game_selection()
	await _test_ramp_flat()
	await _test_ramp_high_ground()
	await _test_ramp_collision()
	await _test_ramp_seats()
	await _test_ramp_lab_key()
	for path in [LOG_PATH, LOG_PATH_214, LOG_PATH_215, LOG_PATH_217, LOG_PATH_225]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string("\n".join(_log) + "\n")


func _open_lab() -> VehicleLab:
	var lab: VehicleLab = (load(LAB_SCENE) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	tree.root.add_child(lab)
	await _frames(2)
	return lab


func _close(node: Node) -> void:
	node.queue_free()
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _test_turret() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	# Elevación: velocidad y límites.
	v.aim_angles(0.0, 90.0)
	await _frames(60)
	var after_one := rad_to_deg(v.state.gun_pitch)
	check(absf(after_one - BRADLEY.gun_elevation_speed_deg) < BRADLEY.gun_elevation_speed_deg * 0.1,
		"el cañón sube a %.0f°/s (en 1 s subió %.1f°)" % [BRADLEY.gun_elevation_speed_deg, after_one])
	await _frames(120)
	check(is_equal_approx(snappedf(rad_to_deg(v.state.gun_pitch), 0.001), 65.0), "pedir 90° deja el cañón en +65° (%.3f°)" % rad_to_deg(v.state.gun_pitch))
	v.aim_angles(0.0, -45.0)
	await _frames(240)
	check(absf(rad_to_deg(v.state.gun_pitch) + 20.0) < 0.001, "pedir −45° hacia el frente deja el cañón en −20° (%.3f°)" % rad_to_deg(v.state.gun_pitch))
	# Giro de la torreta: 180° a 45°/s.
	v.aim_angles(0.0, 0.0)
	await _frames(90)
	v.aim_angles(180.0, 0.0)
	await _frames(120)
	var yaw_two := absf(rad_to_deg(v.state.turret_yaw))
	check(absf(yaw_two - BRADLEY.turret_yaw_speed_deg * 2.0) < BRADLEY.turret_yaw_speed_deg * 0.2,
		"la torreta gira a %.0f°/s (en 2 s giró %.1f°)" % [BRADLEY.turret_yaw_speed_deg, yaw_two])
	await _frames(130)
	check(absf(absf(rad_to_deg(v.state.turret_yaw)) - 180.0) < 0.01, "la torreta llega a 180° (%.2f°)" % rad_to_deg(v.state.turret_yaw))
	# Hacia atrás el casco limita la depresión (tabla del rig).
	v.aim_angles(180.0, -45.0)
	await _frames(120)
	var back_min := v.min_elevation_deg(PI)
	check(back_min > -20.0 and absf(rad_to_deg(v.state.gun_pitch) - back_min) < 0.01,
		"hacia atrás el cañón baja solo hasta %.1f° (tabla del rig; obtenido %.2f°)" % [back_min, rad_to_deg(v.state.gun_pitch)])
	# Apuntar a un punto del mundo a la derecha: la torreta gira a −90°.
	v.aim_at(v.global_position + Vector3(30.0, 1.0, 0.0))
	await _frames(300)
	check(absf(rad_to_deg(v.state.turret_yaw) + 90.0) < 3.0, "apuntar a un punto a la derecha gira la torreta a −90° (%.1f°)" % rad_to_deg(v.state.turret_yaw))
	var muzzle_dir := (v.muzzle_position() - v.gun_node.global_position).normalized()
	check(muzzle_dir.dot(Vector3.RIGHT) > 0.95, "el caño dibujado apunta hacia el punto (%.2f)" % muzzle_dir.dot(Vector3.RIGHT))
	_log.append("torreta: 1 s de elevación %.2f°, 2 s de giro %.2f°, depresión atrás %.1f°" % [after_one, yaw_two, back_min])
	await _close(lab)


func _test_settle_and_drive() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	var heights: PackedFloat32Array = []
	var max_vy := 0.0
	for i in 180:
		await tree.physics_frame
		if i >= 120:
			heights.append(v.global_position.y)
			max_vy = maxf(max_vy, absf(v.linear_velocity.y))
	var spread := _max(heights) - _min(heights)
	var ground := VehicleLab.ground_height(0.0, 0.0)
	var sink := v.global_position.y - (ground + v.rig.ground_offset)
	check(max_vy < 0.05, "quieto no vibra: velocidad vertical máx. %.4f m/s en el último segundo" % max_vy)
	check(spread < 0.02, "quieto la altura no cambia (%.4f m en el último segundo)" % spread)
	check(absf(sink) < 0.05, "no se hunde ni flota: %.3f m respecto del reposo de diseño" % sink)
	var comps := v.state.wheel_compression
	check(_min(comps) > 0.02 and _max(comps) < BRADLEY.suspension_travel, "todas las ruedas apoyan dentro del recorrido (%.3f…%.3f m)" % [_min(comps), _max(comps)])
	# Cinta: eslabones a la distancia del paso, pegada a cada rueda de rodaje.
	await tree.process_frame
	for track in 2:
		var belt := v.belts[track]
		var spacing := belt.spacing_range()
		check(spacing.x > belt.pitch * 0.75 and spacing.y < belt.pitch * 1.25,
			"oruga %d: %d eslabones a %.3f…%.3f m (paso %.3f), sin huecos" % [track, belt.link_count, spacing.x, spacing.y, belt.pitch])
	check(_belt_hugs_wheels(v), "la cinta pasa por debajo de cada rueda de rodaje a su radio (±3 cm)")
	_log.append("asentado: vy máx %.4f m/s, variación %.4f m, hundimiento %.4f m, compresiones %.3f…%.3f" % [max_vy, spread, sink, _min(comps), _max(comps)])
	# Avanzar (desde Z = +40 hacia −Z: lugar para 10 s sin salir del terreno).
	v.place_on_ground(Vector3(0.0, VehicleLab.ground_height(0.0, 40.0), 40.0))
	await _frames(60)
	var start := v.global_position
	v.set_drive(1.0, 0.0)
	var max_speed := 0.0
	for i in 600:
		await tree.physics_frame
		max_speed = maxf(max_speed, v.forward_speed())
	var moved := v.global_position - start
	check(moved.dot(Vector3.FORWARD) > 20.0, "avanza hacia su frente (%.1f m en 10 s)" % moved.dot(Vector3.FORWARD))
	check(max_speed <= BRADLEY.max_speed_mps(false) + 0.3, "no pasa la velocidad máxima en campo (%.1f km/h, máx. %.0f)" % [max_speed * 3.6, BRADLEY.max_speed_field_kmh])
	check(absf(moved.x) < 2.0, "va derecho (se desvió %.2f m)" % moved.x)
	var phase_moved := v.state.track_phase[0]
	check(phase_moved > 20.0, "los eslabones avanzan con la velocidad de la cinta (%.1f m)" % phase_moved)
	_log.append("avance: %.1f m en 10 s, velocidad máx %.1f km/h" % [moved.dot(Vector3.FORWARD), max_speed * 3.6])
	# Soltar el acelerador frena despacio (rodando); frenar a fondo lo detiene (JUG-214: rampas).
	v.set_drive(0.0, 0.0)
	var coast_from := v.forward_speed()
	await _frames(60)
	var coast_decel := coast_from - v.forward_speed()
	check(coast_decel > 0.5 and coast_decel < 2.5, "al soltar el acelerador pierde velocidad de a poco (%.2f m/s en 1 s)" % coast_decel)
	v.set_brake(true)
	await _frames(240)
	check(absf(v.forward_speed()) < 0.2, "frenando se detiene (%.2f m/s)" % v.forward_speed())
	v.set_brake(false)
	var pivot_start := v.global_position
	var yaw0 := v.global_rotation.y
	v.set_drive(0.0, 1.0)
	await _frames(240)
	var turned := rad_to_deg(angle_difference(yaw0, v.global_rotation.y))
	var drift := GroundMath.flat(v.global_position - pivot_start).length()
	check(turned < -45.0, "gira en el lugar a la derecha (%.1f° en 4 s)" % turned)
	check(drift < 1.5, "al girar en el lugar casi no se desplaza (%.2f m)" % drift)
	_log.append("giro en el lugar: %.1f° en 4 s, desplazamiento %.2f m" % [turned, drift])
	v.set_drive(0.0, 0.0)
	await _close(lab)


func _test_step_suspension() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	_add_box(world, Vector3(0.0, -1.0, 0.0), Vector3(60.0, 2.0, 60.0))
	var v := TrackedVehicle.create(BRADLEY, "STEP")
	world.add_child(v)
	v.place_on_ground(Vector3.ZERO)
	var left_first := -1
	var right_first := -1
	for i in v.road_wheels.size():
		var w := v.road_wheels[i]
		if w.node_name.ends_with("L1"):
			left_first = i
		elif w.node_name.ends_with("R1"):
			right_first = i
	var center := v.road_wheels[left_first].center
	# Escalón de 15 cm solo bajo la primera rueda izquierda.
	_add_box(world, Vector3(center.x, 0.075, center.z), Vector3(0.6, 0.15, 0.45))
	await _frames(180)
	var comps := v.state.wheel_compression
	var others := 0.0
	var count := 0
	for i in v.road_wheels.size():
		if v.road_track[i] == 0 and i != left_first:
			others = maxf(others, comps[i])
			count += 1
	check(comps[left_first] - others > 0.07, "la rueda sobre el escalón se comprime más que las otras del lado (%.3f contra máx. %.3f m)" % [comps[left_first], others])
	check(comps[left_first] - comps[right_first] > 0.07, "y más que su par del otro lado (%.3f contra %.3f m)" % [comps[left_first], comps[right_first]])
	await tree.process_frame
	check(_belt_hugs_wheels(v), "con una rueda arriba la cinta sigue pegada a cada rueda")
	var spacing := v.belts[0].spacing_range()
	check(spacing.x > v.belts[0].pitch * 0.75 and spacing.y < v.belts[0].pitch * 1.25,
		"con una rueda arriba los eslabones siguen sin huecos (%.3f…%.3f m)" % [spacing.x, spacing.y])
	_log.append("escalón 15 cm: rueda L1 %.3f m, resto del lado máx %.3f m, R1 %.3f m, caída máx de la cinta %.3f m" % [comps[left_first], others, comps[right_first], v.belts[0].path.max_sag])
	await _close(world)


func _test_blast_and_repair() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(90)
	# Lejos (20 m): nada.
	lab.explosive_index = 2
	lab.blast_at(Vector3(-20.0, VehicleLab.ground_height(-20.0, 0.0), 0.0) + v.global_position * Vector3(1, 0, 1))
	check(v.state.track_integrity[0] == BRADLEY.track_integrity and v.state.track_integrity[1] == BRADLEY.track_integrity,
		"un 155 mm a 20 m no daña las orugas")
	# Al lado de la oruga izquierda.
	var side := v.global_transform * Vector3(v.rig.track_x(-1) - 1.2, 0.0, 0.3)
	side.y = VehicleLab.ground_height(side.x, side.z)
	lab.blast_at(side)
	check(v.is_track_broken(0), "un 155 mm a 1,2 m de la oruga izquierda la corta")
	check(not v.is_track_broken(1), "la oruga derecha sigue sana (integridad %.0f)" % v.state.track_integrity[1])
	var loose := v.loose_tracks[0]
	check(loose != null and loose.links.size() == v.belts[0].link_count, "la cinta pasa a %d eslabones con física" % (loose.links.size() if loose != null else 0))
	check(not v.belts[0].visible, "la cinta sana de ese lado deja de dibujarse")
	await _frames(2)
	check(v.track_traction(0) == 0.0 and v.state.track_force[0] == 0.0, "la tracción del lado cortado es 0")
	var physics_peak := 0.0
	var waited := 0
	var stamp := Time.get_ticks_usec()
	while loose != null and not loose.is_settled and waited < 60 * 16:
		await tree.physics_frame
		var now := Time.get_ticks_usec()
		physics_peak = maxf(physics_peak, (now - stamp) / 1000.0)
		stamp = now
		waited += 1
	check(loose.is_settled and waited < 60 * LooseTrack.MAX_ACTIVE_SECONDS, "los eslabones se acomodan y quedan quietos en %.1f s" % (waited / 60.0))
	check(LooseTrack.active_link_count() == 0, "quietos, ya no tienen física (eslabones activos: %d)" % LooseTrack.active_link_count())
	var lowest := INF
	var highest := -INF
	var on_ground := 0
	var loose_in_air := 0
	for i in loose.final_transforms.size():
		var t := loose.final_transforms[i]
		var above := t.origin.y - VehicleLab.ground_height(t.origin.x, t.origin.z)
		lowest = minf(lowest, above)
		highest = maxf(highest, above)
		# JUG-256: con el lado cortado más bajo, algunos de los que cuelgan de las ruedas quedan cerca del suelo: cuentan
		# como colgando, no dos veces.
		if loose.rider_flags[i]:
			pass
		elif above < 0.15:
			on_ground += 1
		else:
			loose_in_air += 1
	check(lowest > -0.05, "ningún eslabón queda bajo el terreno (el más bajo a %.3f m)" % lowest)
	check(loose_in_air == 0, "ninguno queda flotando: los que no están en el suelo están apoyados en el vehículo (%d sueltos en el aire)" % loose_in_air)
	check(on_ground + loose.rider_count == loose.final_transforms.size() and on_ground > 0,
		"%d en el suelo y %d colgando de las ruedas (viajan con el vehículo)" % [on_ground, loose.rider_count])
	var riders_before := loose.rider_count
	_log.append("rotura: %d eslabones, quietos en %.1f s, altura %.3f…%.2f m, en el suelo %d, sobre el vehículo %d, cuadro de física pico %.2f ms" % [
		loose.final_transforms.size(), waited / 60.0, lowest, highest, on_ground, loose.rider_count, physics_peak])
	# Con la oruga izquierda cortada, avanzar lo hace girar sobre ella (a la izquierda).
	var yaw0 := v.global_rotation.y
	v.set_drive(1.0, 0.0)
	await _frames(300)
	var turned := rad_to_deg(angle_difference(yaw0, v.global_rotation.y))
	check(turned > 15.0, "con la izquierda cortada, al acelerar gira a la izquierda (%.1f°)" % turned)
	v.set_drive(0.0, 0.0)
	# El conductor frena (JUG-214: al soltar el acelerador solo rueda despacio).
	v.set_brake(true)
	# Al arrancar, lo que colgaba de las ruedas vuelve a tener física y cae o lo arrastra.
	var woken := loose.get_node_or_null("Woken") as LooseTrack
	check(riders_before == 0 or (woken != null and loose.rider_count == 0),
		"al arrancar, los %d eslabones que colgaban recuperan la física" % riders_before)
	if woken != null:
		var wait_woken := 0
		while not woken.is_settled and wait_woken < 60 * 16:
			await tree.physics_frame
			wait_woken += 1
		var in_air := 0
		for i in woken.final_transforms.size():
			var t := woken.final_transforms[i]
			if t.origin.y - VehicleLab.ground_height(t.origin.x, t.origin.z) > 0.15 and not woken.rider_flags[i] \
					and not _supported(lab, t.origin) and not _link_touches_ground(v, t) and not _on_other_link(woken.final_transforms, i):
				print("    eslabón %d en el aire a %.3f m del suelo en %s" % [i, t.origin.y - VehicleLab.ground_height(t.origin.x, t.origin.z), t.origin])
				in_air += 1
		check(woken.is_settled and in_air == 0, "y vuelven a quedar quietos en el suelo o sobre el vehículo (%.1f s, %d en el suelo, %d encima, %d en el aire)" % [
			wait_woken / 60.0, woken.final_transforms.size() - woken.rider_count - in_air, woken.rider_count, in_air])
	_log.append("con la izquierda cortada: giró %.1f° en 5 s" % turned)
	v.set_brake(false)
	# Reparar.
	lab.repair()
	await _frames(2)
	check(not v.is_track_broken(0) and v.state.track_integrity[0] == BRADLEY.track_integrity, "reparar deja la oruga sana")
	check(v.loose_tracks[0] == null and v.belts[0].visible, "reparar quita los eslabones sueltos y vuelve a dibujar la cinta")
	await _frames(60)
	var start := v.global_position
	var yaw1 := v.global_rotation.y
	v.set_drive(1.0, 0.0)
	await _frames(180)
	check(v.track_traction(0) > 0.0, "reparada, la oruga vuelve a traccionar")
	check(absf(rad_to_deg(angle_difference(yaw1, v.global_rotation.y))) < 5.0 and v.global_position.distance_to(start) > 5.0,
		"reparada, avanza derecho")
	v.set_drive(0.0, 0.0)
	await _close(lab)


func _test_rig_sources() -> void:
	var rig := VehicleRig.build(BRADLEY)
	check(rig.source == BRADLEY.rig_path or not FileAccess.file_exists(BRADLEY.rig_path),
		"con rig.json del modelo se usan sus medidas (%s)" % rig.source)
	var definition := BRADLEY.duplicate() as VehicleDefinition
	definition.rig_path = "user://jug211_rig_roto.json"
	definition.model_path = ""
	var file := FileAccess.open(definition.rig_path, FileAccess.WRITE)
	file.store_string("{esto no es json")
	file.close()
	var broken := VehicleRig.build(definition)
	check(broken.source == "provisional" and not broken.warnings.is_empty(), "un rig.json mal formado se avisa y se usa el provisional (%s)" % broken.warnings)
	definition.rig_path = "user://jug211_no_existe.json"
	var missing := VehicleRig.build(definition)
	check(missing.source == "provisional" and missing.wheels.size() == 2 * (BRADLEY.road_wheel_count + 2 + BRADLEY.return_roller_z.size()),
		"sin rig.json se usa el tren provisional (%d ruedas)" % missing.wheels.size())
	# Forma corta de JUG-211 y vehículo que mira a +Z.
	var short := VehicleRig.from_definition(definition)
	var ok := short.apply_json(JSON.stringify({"forward": "+z", "wheels": [
		{"node": "S_L", "kind": "sprocket", "center": [1.0, 0.6, 3.0], "radius": 0.3},
		{"node": "I_L", "kind": "idler", "center": [1.0, 0.6, -3.0], "radius": 0.3},
		{"node": "W_L1", "kind": "road", "center": [1.0, 0.35, 1.0], "radius": 0.28},
		{"node": "W_L2", "kind": "road", "center": [1.0, 0.35, -1.0], "radius": 0.28},
		{"node": "S_R", "kind": "sprocket", "center": [-1.0, 0.6, 3.0], "radius": 0.3},
		{"node": "I_R", "kind": "idler", "center": [-1.0, 0.6, -3.0], "radius": 0.3},
		{"node": "W_R1", "kind": "road", "center": [-1.0, 0.35, 1.0], "radius": 0.28},
		{"node": "W_R2", "kind": "road", "center": [-1.0, 0.35, -1.0], "radius": 0.28}]}), definition)
	var sprocket := short.side_wheels(-1, VehicleRig.Kind.SPROCKET)
	check(ok and not sprocket.is_empty() and sprocket[0].center.z < 0.0 and sprocket[0].node_name == "S_L",
		"un rig que mira a +Z se gira: el piñón queda adelante y su izquierda sigue siendo la izquierda")
	check(VehicleRig.kind_of_node("RoadWheel_L3") == VehicleRig.Kind.ROAD and VehicleRig.kind_of_node("Hull") == -1,
		"los nodos se reconocen por su nombre")


## Otro vehículo con oruga (ficha provisional, otras medidas): el código no está atado al Bradley.
func _test_provisional_vehicle() -> void:
	var definition := BRADLEY.duplicate() as VehicleDefinition
	definition.vehicle_id = "test_light_tracked"
	definition.model_path = ""
	definition.rig_path = ""
	definition.link_model_path = ""
	definition.mass_kg = 14000.0
	definition.spring_stiffness = 100000.0
	definition.spring_damping = 9000.0
	definition.road_wheel_count = 5
	definition.road_wheel_spacing = 0.8
	definition.road_wheel_first_z = -1.6
	definition.return_roller_z = PackedFloat32Array([-0.8, 0.8])
	definition.hull_length = 5.4
	definition.sprocket_center = Vector2(-2.3, 0.1)
	definition.idler_center = Vector2(2.3, 0.0)
	var world := Node3D.new()
	tree.root.add_child(world)
	_add_box(world, Vector3(0.0, -1.0, 0.0), Vector3(60.0, 2.0, 60.0))
	var v := TrackedVehicle.create(definition, "LIGHT")
	world.add_child(v)
	v.place_on_ground(Vector3.ZERO)
	await _frames(180)
	check(v.rig.source == "provisional" and v.road_wheels.size() == 10, "otra ficha arma su propio tren (%d ruedas de rodaje)" % v.road_wheels.size())
	check(absf(v.linear_velocity.y) < 0.05 and absf(v.global_position.y - v.rig.ground_offset) < 0.06,
		"y se asienta (%.3f m del reposo)" % (v.global_position.y - v.rig.ground_offset))
	await tree.process_frame
	var spacing := v.belts[1].spacing_range()
	check(spacing.x > v.belts[1].pitch * 0.75 and spacing.y < v.belts[1].pitch * 1.25, "su cinta tampoco tiene huecos (%.3f…%.3f)" % [spacing.x, spacing.y])
	await _close(world)


func _test_cost() -> void:
	var lab := await _open_lab()
	var vehicles: Array[TrackedVehicle] = [lab.vehicle]
	var one := await _measure(vehicles, 1)
	for spot: Vector3 in [Vector3(-8.0, 0.0, 0.0), Vector3(8.0, 0.0, 0.0), Vector3(0.0, 0.0, 9.0)]:
		vehicles.append(lab.spawn_vehicle(spot, 0.0, "COST-%d" % vehicles.size()))
	var four := await _measure(vehicles, 4)
	check(one.x < 1.5, "1 vehículo: %.3f ms de física y %.3f ms de dibujo (scripts) por cuadro" % [one.x, one.y])
	check(four.x < 6.0, "4 vehículos: %.3f ms de física y %.3f ms de dibujo (scripts) por cuadro" % [four.x, four.y])
	await _close(lab)


## Mueve los vehículos 2 s (avanzar girando) y devuelve (física, dibujo) en ms promedio por cuadro.
func _measure(vehicles: Array[TrackedVehicle], count: int) -> Vector2:
	for v in vehicles:
		v.set_drive(0.6, 0.3)
		v.aim_angles(90.0, 10.0)
	await _frames(30)
	var physics := 0.0
	var visual := 0.0
	var engine_physics := 0.0
	var frames := 120
	var stamp := Time.get_ticks_usec()
	for i in frames:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		engine_physics += (now - stamp) / 1000.0
		stamp = now
		for v in vehicles:
			physics += v.last_physics_usec / 1000.0
			visual += v.last_visual_usec / 1000.0
	for v in vehicles:
		v.set_drive(0.0, 0.0)
	var result := Vector2(physics / frames, visual / frames)
	_log.append("coste con %d vehículo(s): scripts de física %.3f ms/cuadro, dibujo (ruedas y eslabones) %.3f ms/cuadro, cuadro entero sin ventana %.3f ms" % [
		count, result.x, result.y, engine_physics / frames])
	print("  [MEDIDA] %s" % _log[_log.size() - 1])
	return result


## JUG-214 (B1–B3): cabeceo al arrancar y al frenar a fondo, con rampas y sacudida limitadas, barra
## antibalanceo y anticabeceo. Arranca en ruta y llega a 40 km/h; luego freno a fondo.
func _test_pitch() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	v.place_on_ground(Vector3(PITCH_LANE.x, VehicleLab.ground_height(PITCH_LANE.x, PITCH_LANE.z), PITCH_LANE.z))
	var max_vy := 0.0
	for i in 180:
		await tree.physics_frame
		if i >= 120:
			max_vy = maxf(max_vy, absf(v.linear_velocity.y))
	check(max_vy < 0.005, "quieto, la vibración vertical baja de 5 mm/s (%.4f m/s)" % max_vy)
	var rest := v.pitch_degrees()
	v.set_on_road(true)
	v.set_drive(1.0, 0.0)
	var launch_peak := 0.0
	var frames := 0
	while v.forward_speed() < 40.0 / 3.6 and frames < 1200:
		await tree.physics_frame
		frames += 1
		if v.forward_speed() < 20.0 / 3.6:
			launch_peak = maxf(launch_peak, absf(v.pitch_degrees() - rest))
	var to_40 := frames / 60.0
	check(launch_peak <= 1.0, "de 0 a 20 km/h cabecea %.2f° (máx. 1°)" % launch_peak)
	check(to_40 > 5.0 and to_40 < 14.0, "llega a 40 km/h en %.1f s (aceleración que sube de a poco)" % to_40)
	await _frames(30)
	var cruise := v.pitch_degrees()
	var brake_from := v.forward_speed() * 3.6
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	var brake_peak := 0.0
	var stop_frame := -1
	var trace := PackedFloat32Array()
	for i in 480:
		await tree.physics_frame
		brake_peak = maxf(brake_peak, absf(v.pitch_degrees() - cruise))
		if stop_frame < 0 and absf(v.forward_speed()) < 0.05:
			stop_frame = i
		if stop_frame >= 0:
			trace.append(v.pitch_degrees())
	check(stop_frame >= 0, "frenando a fondo desde %.0f km/h se detiene en %.2f s" % [brake_from, stop_frame / 60.0])
	check(brake_peak <= 2.0, "al frenar a fondo cabecea %.2f° (máx. 2°)" % brake_peak)
	# Después de detenerse: cuánto tarda en asentarse y cuántas veces rebota (umbral 0,15°).
	var final := trace[trace.size() - 1] if not trace.is_empty() else rest
	var last_out := 0
	var rebounds := 0
	var side := 0
	for i in trace.size():
		var d := trace[i] - final
		if absf(d) > 0.15:
			last_out = i
			var s := 1 if d > 0.0 else -1
			if side != 0 and s != side:
				rebounds += 1
			side = s
	var settle := last_out / 60.0
	check(settle < 1.0, "detenido, se asienta en %.2f s (máx. 1 s)" % settle)
	check(rebounds <= 1, "y rebota %d vez/veces (máx. 1)" % rebounds)
	_log.append("cabeceo: quieto vy máx %.4f m/s; 0-20 km/h pico %.2f°; 0-40 km/h en %.1f s; frenado desde %.0f km/h pico %.2f°, detenido en %.2f s, asentado %.2f s después, rebotes %d" % [
		max_vy, launch_peak, to_40, brake_from, brake_peak, stop_frame / 60.0, settle, rebounds])
	print("  [MEDIDA] %s" % _log[_log.size() - 1])
	v.set_brake(false)
	await _close(lab)


## JUG-214 (G1, G2): cadencias del M242 y retroceso del caño. Apunta alto: los proyectiles vuelan
## lejos sin tocar nada.
func _test_fire_rate_and_recoil() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	var gun := v.gun
	check(gun != null and gun.definition.weapon_id == "m242_25mm", "el Bradley tiene el M242 de 25 mm")
	if gun == null:
		await _close(lab)
		return
	v.aim_angles(0.0, 8.0)
	await _frames(60)
	var expected: Array[Vector2i] = [Vector2i(1, 1), Vector2i(5, 6), Vector2i(10, 11)]
	for mode in 3:
		gun.set_fire_mode(mode)
		var before := gun.shots_fired
		v.set_trigger(true)
		await _frames(180)
		v.set_trigger(false)
		var shots := gun.shots_fired - before
		check(shots >= expected[mode].x and shots <= expected[mode].y,
			"%s: %d disparos en 3 s (esperado %d–%d)" % [gun.fire_mode_name(), shots, expected[mode].x, expected[mode].y])
		await _frames(60)
	# Retroceso: un tiro y se mide el caño dibujado (GunBarrel) cuadro a cuadro.
	var barrel := v.gun_node.find_child("GunBarrel", true, false) as Node3D
	check(barrel != null, "el modelo tiene el caño aparte (GunBarrel) y retrocede solo él")
	var rest_z := barrel.position.z if barrel != null else 0.0
	gun.set_fire_mode(0)
	v.set_trigger(true)
	var peak := 0.0
	var peak_offset := 0.0
	var back_seconds := -1.0
	for i in 30:
		await tree.process_frame
		peak_offset = maxf(peak_offset, gun.recoil_offset())
		if barrel != null:
			peak = maxf(peak, barrel.position.z - rest_z)
		if gun.shots_fired > 0 and back_seconds < 0.0 and gun.seconds_since_shot > 0.02 and gun.recoil_offset() < 0.001:
			back_seconds = gun.seconds_since_shot
	v.set_trigger(false)
	check(peak_offset >= 0.02 and peak_offset <= 0.03, "el caño retrocede %.1f cm (2–3 cm)" % (peak_offset * 100.0))
	check(peak > 0.005, "el caño dibujado se mueve hacia atrás (%.1f cm en el cuadro de mayor recorrido)" % (peak * 100.0))
	check(back_seconds > 0.0 and back_seconds <= 0.15, "y vuelve a menos de 1 mm en %.0f ms" % (back_seconds * 1000.0))
	await _frames(10)
	check(barrel == null or absf(barrel.position.z - rest_z) < 0.0005, "en reposo el caño vuelve a su lugar")
	_log.append("cadencia y retroceso: pico %.1f cm, de vuelta a < 1 mm en %.0f ms" % [peak_offset * 100.0, back_seconds * 1000.0])
	await _close(lab)


## JUG-214 (G3): el disparo empuja el casco con su impulso real (proyectil + gases) en el muñón.
## Vehículo en el aire, sin gravedad ni suelo: la cantidad de movimiento cambia en lo que da el tiro.
func _test_recoil_impulse() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	var v := TrackedVehicle.create(BRADLEY, "IMPULSE")
	world.add_child(v)
	v.global_position = Vector3(0.0, 200.0, 0.0)
	v.gravity_scale = 0.0
	await _frames(5)
	v.linear_velocity = Vector3.ZERO
	v.angular_velocity = Vector3.ZERO
	await _frames(2)
	var before := v.linear_velocity
	v.gun.set_fire_mode(0)
	v.set_trigger(true)
	await _frames(2)
	v.set_trigger(false)
	var delta_p := (v.linear_velocity - before) * v.mass
	var expected := BRADLEY.main_gun.recoil_impulse()
	var axis := -v.gun_frame().basis.z.normalized()
	check(v.gun.shots_fired == 1, "un disparo")
	check(absf(delta_p.length() - expected) < expected * 0.15,
		"el casco recibe %.0f N·s (esperado %.0f: %.2f kg × %.0f m/s × %.2f)" % [delta_p.length(), expected,
			BRADLEY.main_gun.projectile_mass_kg, BRADLEY.main_gun.muzzle_velocity, BRADLEY.main_gun.gas_impulse_factor])
	check(delta_p.normalized().dot(-axis) > 0.95, "hacia atrás a lo largo del caño (%.2f)" % delta_p.normalized().dot(-axis))
	check(v.angular_velocity.length() > 0.0, "y lo hace girar un poco (el muñón no está en el centro de masa: %.5f rad/s)" % v.angular_velocity.length())
	_log.append("impulso del disparo: %.0f N·s (esperado %.0f), Δv del casco %.4f m/s" % [delta_p.length(), expected, delta_p.length() / v.mass])
	world.queue_free()
	await _frames(3)


## JUG-214 (G4): la vaina sale por el punto del rig (izquierda y arriba del caño, frente del
## mantelete), con la dirección del rig, cae, rebota y queda quieta en el suelo.
func _test_case_ejection() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(60)
	v.aim_angles(0.0, 8.0)
	await _frames(30)
	check(v.rig.has_case_eject, "el rig trae el punto y la dirección de expulsión de las vainas")
	v.gun.set_fire_mode(0)
	v.set_trigger(true)
	await _frames(1)
	v.set_trigger(false)
	var frame := v.gun_frame()
	var local := frame.affine_inverse() * v.gun.last_case_origin
	var expected := Vector3(-0.06, 0.06, -0.3208)
	check(local.distance_to(expected) < 0.01, "la vaina nace en el punto del rig (%s en el sistema del cañón)" % local)
	check(local.x < -0.03 and local.y > 0.03, "a la izquierda y arriba del caño (%.2f; %.2f)" % [local.x, local.y])
	var relative := v.gun.last_case_velocity - v.linear_velocity
	var direction := (frame.basis.inverse() * relative).normalized()
	check(direction.dot(Vector3(-0.2683, 0.3578, -0.8944).normalized()) > 0.98,
		"sale adelante, arriba y a la izquierda (%s), a %.1f m/s" % [direction, relative.length()])
	check(relative.length() >= 3.0 and relative.length() <= 5.0, "a 3–5 m/s (%.1f)" % relative.length())
	var case_body := v.gun.last_case
	var max_height := 0.0
	var waited := 0
	while lab.cases.active_count() > 0 and waited < 480:
		await tree.physics_frame
		waited += 1
		if case_body.visible:
			max_height = maxf(max_height, case_body.global_position.y)
	var settled := lab.cases.ground_count() + lab.cases.rider_count()
	check(lab.cases.active_count() == 0 and settled == 1 and waited < int(CaseEjector.MAX_FLIGHT_SECONDS * 60.0) - 5,
		"rebota, rueda y se queda quieta en %.1f s; pasa a dibujo sin física (%s)" % [waited / 60.0, "sobre el casco" if lab.cases.rider_count() == 1 else "en el suelo"])
	var on_hull := lab.cases.rider_count() == 1
	var rest := lab.cases.ground_transforms()[0].origin if lab.cases.ground_count() > 0 else v.gun.last_case.global_position
	if on_hull:
		# Quieta sobre el casco: viaja con él mientras el rozamiento la sostiene (arranque suave)…
		var start := v.global_position
		v.set_drive(1.0, 0.0)
		await _frames(150)
		v.set_drive(0.0, 0.0)
		check(lab.cases.rider_count() == 1 and v.global_position.distance_to(start) > 2.0,
			"la vaina que quedó en el casco viaja con él al arrancar suave (%.1f m)" % v.global_position.distance_to(start))
		# …y un tirón (bache) la despierta: vuelve a tener física, cae o rebota y queda quieta.
		v.set_brake(true)
		await _frames(150)
		v.apply_central_impulse(Vector3.UP * v.mass * 1.2)
		var woke := -1
		for i in 480:
			await tree.physics_frame
			if woke < 0 and lab.cases.rider_count() == 0:
				woke = i
			if woke >= 0 and lab.cases.active_count() == 0:
				break
		check(woke >= 0 and woke < 5, "con un tirón vuelve a tener física (cuadro %d)" % woke)
		check(lab.cases.active_count() == 0 and lab.cases.ground_count() + lab.cases.rider_count() == 1, "y vuelve a quedar quieta")
		on_hull = lab.cases.rider_count() == 1
		if lab.cases.ground_count() > 0:
			rest = lab.cases.ground_transforms()[0].origin
	if on_hull:
		_log.append("vaina: nace en %s (sistema del cañón), %.1f m/s, quieta en %.1f s sobre el casco (viaja con él)" % [local, relative.length(), waited / 60.0])
		v.set_brake(false)
		await _close(lab)
		return
	var terrain := VehicleLab.ground_height(rest.x, rest.z)
	check(rest.y > terrain - 0.03 and rest.y < terrain + 0.1, "queda sobre el suelo (%.2f m, suelo %.2f m)" % [rest.y, terrain])
	_log.append("vaina: nace en %s (sistema del cañón), %.1f m/s, quieta en %.1f s (%s), final en %s (suelo %.2f)" % [
		local, relative.length(), waited / 60.0, "sobre el casco, cae al arrancar" if on_hull else "en el suelo", rest, terrain])
	await _close(lab)


## JUG-214 (G5): tope de vainas. 320 expulsadas de golpe: nunca más de 40 con física y 300 en el suelo.
func _test_case_cap() -> void:
	var lab := await _open_lab()
	var cases := lab.cases
	var peak_active := 0
	for i in 320:
		var spot := Vector3(-20.0 + float(i % 20) * 0.5, 2.0, -30.0 + float(i / 20) * 0.5)
		cases.eject(Transform3D(Basis.IDENTITY, spot), Vector3(0.0, 1.0, 0.0), Vector3(3.0, 0.0, 0.0))
		peak_active = maxi(peak_active, cases.active_count())
		if i % 8 == 7:
			await tree.physics_frame
	var waited := 0
	while cases.active_count() > 0 and waited < 600:
		await tree.physics_frame
		waited += 1
	check(peak_active <= CaseEjector.MAX_ACTIVE, "nunca más de %d vainas con física (máx. %d)" % [CaseEjector.MAX_ACTIVE, peak_active])
	check(cases.ground_count() == CaseEjector.MAX_GROUND, "en el suelo quedan las %d más nuevas (%d de %d)" % [CaseEjector.MAX_GROUND, cases.ground_count(), cases.ejected_count])
	var newest := cases.ground_transforms()[cases.ground_count() - 1].origin
	check(newest.z > -30.0 + 7.0 - 0.5, "se borraron las más viejas (la última está en z %.1f)" % newest.z)
	await _close(lab)


## JUG-214 (G6): coste de una ráfaga de 10 s a 200/min (trazadores, impactos lejanos, vainas).
func _test_burst_cost() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(60)
	# Apenas hacia abajo: los proyectiles pegan en el suelo a ~70 m (impactos con explosión).
	v.aim_angles(0.0, -2.0)
	await _frames(30)
	v.gun.set_fire_mode(2)
	v.set_trigger(true)
	var gun_ms := 0.0
	var peak_ms := 0.0
	var vehicle_ms := 0.0
	var frames := 600
	var frame_ms := 0.0
	var stamp := Time.get_ticks_usec()
	for i in frames:
		await tree.physics_frame
		var now := Time.get_ticks_usec()
		frame_ms += (now - stamp) / 1000.0
		stamp = now
		var cost := (lab.projectiles.last_physics_usec + lab.cases.last_physics_usec) / 1000.0
		gun_ms += cost
		peak_ms = maxf(peak_ms, cost)
		vehicle_ms += v.last_physics_usec / 1000.0
	v.set_trigger(false)
	var shots := v.gun.shots_fired
	check(shots >= 33 and shots <= 34, "10 s a 200/min: %d disparos" % shots)
	check(lab.projectiles.impact_count >= shots - 2, "los proyectiles pegan en el suelo y estallan (%d impactos)" % lab.projectiles.impact_count)
	check(gun_ms / frames < 0.5, "proyectiles y vainas: %.3f ms por cuadro de física (pico %.3f ms)" % [gun_ms / frames, peak_ms])
	_log.append("ráfaga 10 s a 200/min: %d disparos, %d impactos; proyectiles+vainas %.3f ms/cuadro (pico %.3f), vehículo %.3f ms/cuadro, cuadro entero sin ventana %.3f ms; vainas en el suelo %d" % [
		shots, lab.projectiles.impact_count, gun_ms / frames, peak_ms, vehicle_ms / frames, frame_ms / frames, lab.cases.ground_count()])
	print("  [MEDIDA] %s" % _log[_log.size() - 1])
	await _close(lab)


## JUG-224: el trazador nunca se dibuja detrás de la boca. Antes era una caja de 12 m centrada 6 m detrás del
## proyectil: en el primer cuadro la cola quedaba ~10 m detrás de la boca, fuera del vehículo.
func _test_tracer_span() -> void:
	var muzzle := Vector3(1.0, 2.3, -2.5)
	var velocity := Vector3(0.0, 0.0, -1100.0)
	var dir := velocity.normalized()
	var worst := INF
	for k in 40:
		var head := muzzle + dir * (k * 1.5)
		for first in [true, false]:
			var span := VehicleProjectiles.tracer_span(muzzle, head, velocity, first)
			worst = minf(worst, ((span[0] as Vector3) - muzzle).dot(dir))
	check(worst >= -0.001, "la cola del trazador nunca queda detrás de la boca (peor %.3f m)" % worst)
	var near := VehicleProjectiles.tracer_span(muzzle, muzzle + dir * 5.0, velocity, false)
	var far := VehicleProjectiles.tracer_span(muzzle, muzzle + dir * 30.0, velocity, false)
	var first_frame := VehicleProjectiles.tracer_span(muzzle, muzzle + dir * 18.0, velocity, true)
	check(absf(near[2] - 5.0) < 0.001 and absf(far[2] - VehicleProjectiles.TRACER_LENGTH) < 0.001,
		"crece desde la boca (%.1f m a 5 m) hasta %.0f m (%.1f m a 30 m)" % [near[2], VehicleProjectiles.TRACER_LENGTH, far[2]])
	check((first_frame[0] as Vector3).distance_to(muzzle) < 0.001,
		"el primer cuadro dibujado va de la boca a la cabeza (%.1f m)" % first_frame[2])


## JUG-224: en el laboratorio, la boca (VehicleGun / muzzle_position) coincide con la punta del tubo que se ve
## (GunBarrel, con su retroceso en reposo) a menos de 5 cm; el fogonazo nace ahí y dura dos cuadros; el
## trazador dibujado (MultiMesh) nunca asoma detrás de la boca en los cuadros que siguen al disparo.
func _test_tracer_from_muzzle() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	v.aim_angles(0.0, 0.0)
	await _frames(90)
	var barrel := v.gun_node.find_child("GunBarrel", true, false) as Node3D
	var tip_error := INF
	var axis_error := INF
	var frame := v.gun_frame()
	var axis := -frame.basis.z.normalized()
	var muzzle := v.muzzle_position()
	if barrel != null:
		# Punta del tubo visible: lo más adelantado (a lo largo del caño) de las mallas del caño.
		var tip := -INF
		var tip_center := Vector3.ZERO
		for mesh: MeshInstance3D in barrel.find_children("*", "MeshInstance3D", true, false) + ([barrel] if barrel is MeshInstance3D else []):
			var box := mesh.get_aabb()
			var center := mesh.global_transform * box.get_center()
			for c in 8:
				var corner := mesh.global_transform * box.get_endpoint(c)
				var along := (corner - frame.origin).dot(axis)
				if along > tip:
					tip = along
					tip_center = center
		tip_error = absf(tip - (muzzle - frame.origin).dot(axis))
		var lateral := (tip_center - frame.origin) - axis * (tip_center - frame.origin).dot(axis)
		axis_error = lateral.length()
	check(tip_error < 0.05 and axis_error < 0.05,
		"la boca está a %.1f cm de la punta del tubo visible (a lo largo) y el tubo a %.1f cm del eje" % [tip_error * 100.0, axis_error * 100.0])
	v.gun.set_fire_mode(0)
	var shots := v.gun.shots_fired
	v.set_trigger(true)
	for i in 30:
		await tree.physics_frame
		if v.gun.shots_fired > shots:
			break
	v.set_trigger(false)
	var effect := v.muzzle_effect
	# JUG-245: chispitas de pólvora encendida con cada tiro.
	check(effect != null and effect.spark_count() >= MuzzleEffect.MUZZLE_SPARKS.x,
		"el disparo suelta %d chispitas de pólvora" % (effect.spark_count() if effect != null else 0))
	check(effect != null and effect.global_position.distance_to(muzzle) < 0.05,
		"el fogonazo nace en la boca (a %.1f cm)" % ((effect.global_position.distance_to(muzzle) if effect != null else INF) * 100.0))
	var mm := lab.projectiles._tracers.multimesh
	var worst := INF
	var drawn := 0
	var first_gap := INF
	var flash_frames := 0
	for i in 12:
		await tree.process_frame
		if effect != null and effect.is_flashing():
			flash_frames += 1
		if mm.visible_instance_count == 0:
			continue
		# Lo que _process mandó al MultiMesh (el búfer; leer el MultiMesh de vuelta no es fiable).
		var buf := lab.projectiles._buffer
		var tail := Vector3(buf[3], buf[7], buf[11]) - Vector3(buf[2], buf[6], buf[10]) * VehicleProjectiles.TRACER_LENGTH * 0.5
		var behind := (tail - muzzle).dot(axis)
		worst = minf(worst, behind)
		if drawn == 0:
			first_gap = behind
		drawn += 1
	check(drawn > 0 and worst >= -0.05, "el trazador dibujado nunca asoma detrás de la boca (peor %.2f m, %d cuadros)" % [worst, drawn])
	check(first_gap < 0.05, "y en el primer cuadro sale de la boca (cola a %.2f m)" % first_gap)
	check(flash_frames >= 1 and flash_frames <= 2, "el fogonazo dura %d cuadros (1–2)" % flash_frames)
	_log.append("JUG-224 boca y trazador: boca a %.1f cm de la punta del tubo; cola del trazador peor %.2f m; fogonazo %d cuadros" % [
		tip_error * 100.0, worst, flash_frames])
	await _close(lab)


## JUG-224: forma del humo de los gases (lo que se manda al fluido, sin GPU): un chorro adelante de más de 6 m,
## la cruz alrededor de la boca (ramas arriba, abajo y a los lados a ~1 m del eje), y polvo del suelo solo si la
## boca está baja.
func _test_muzzle_smoke_shape() -> void:
	var fluid := SmokeFluid.new()
	fluid.corner = Vector3(-24.0, -4.0, -24.0)
	var at := Vector3(0.0, 2.3, 0.0)
	var dir := Vector3(0.0, 0.0, -1.0)
	fluid.add_muzzle_smoke(at, dir, Vector3(0.0, 0.0, -1.5), SmokeFluid.DEFAULT_DUST, 7)
	var ahead := 0.0
	var up := 0.0
	var down := 0.0
	var side := 0.0
	var dust := 0
	var behind := 0.0
	var dust_grey := 0.0
	var dust_far := 0.0
	var dust_wide := 0.0
	var dust_push := 0.0
	var dust_rise := 0.0
	var dust_top := 0.0
	var smoke_total := 0.0
	for k in fluid._pending.size() / SmokeFluid.INJECT_FLOATS:
		var b := k * SmokeFluid.INJECT_FLOATS
		var p := Vector3(fluid._pending[b], fluid._pending[b + 1], fluid._pending[b + 2]) * SmokeFluid.CELL_M + fluid.corner - at
		if fluid._pending[b + 7] > 0.0:
			dust += 1
			dust_grey += fluid._pending[b + 4]
			dust_far = maxf(dust_far, p.dot(dir))
			dust_wide = maxf(dust_wide, absf(p.x))
			dust_push = maxf(dust_push, Vector3(fluid._pending[b + 8], fluid._pending[b + 9], fluid._pending[b + 10]).length())
			dust_rise = maxf(dust_rise, fluid._pending[b + 9])
			dust_top = maxf(dust_top, p.y + 2.3)
			continue
		smoke_total += fluid._pending[b + 4]
		ahead = maxf(ahead, p.dot(dir))
		behind = minf(behind, p.dot(dir))
		up = maxf(up, p.y)
		down = minf(down, p.y)
		side = maxf(side, absf(p.x))
	# JUG-246: chorro más chico (4,4 m; antes 7,2).
	check(ahead >= 4.0 and ahead <= 5.5 and behind > -0.5, "humo de boca: chorro hasta %.1f m adelante, nada más de 0,5 m detrás (%.1f m)" % [ahead, behind])
	# JUG-248: hacia abajo apenas (el humo no se mezcla con el polvo de la onda); hacia los costados, el freno de boca.
	check(up >= 0.9 and down > -0.6 and side >= 0.9, "y la cruz: arriba %.1f m, abajo solo %.1f m (no baja al polvo), a los lados %.1f m" % [up, down, side])
	var high := SmokeFluid.new()
	high.corner = fluid.corner
	high.add_muzzle_smoke(at, dir, Vector3.INF, SmokeFluid.DEFAULT_DUST, 7)
	var high_dust := 0
	for k in high._pending.size() / SmokeFluid.INJECT_FLOATS:
		if high._pending[k * SmokeFluid.INJECT_FLOATS + 7] > 0.0:
			high_dust += 1
	check(dust >= 3 and high_dust == 0, "levanta polvo con el suelo a 2,3 m (%d bocanadas) y nada sin suelo cerca" % dust)
	# JUG-245: el polvo aparece de una vez (ya repartido hasta ~4 m adelante y ~2 m a los lados, casi sin empuje) y solo
	# polvo; el humo de boca es poco (velo fino del video del Bradley).
	check(dust_far >= 3.5 and dust_wide >= 1.5 and dust_push < 3.5 and dust_top <= 0.9 and fluid._lifts.size() >= MUZZLE_LIFTS_MIN and dust_grey == 0.0 and smoke_total > 0.8 and smoke_total < 3.0 and side >= 1.8,
		"polvo de boca de una vez: hasta %.1f m adelante y %.1f m al costado, empuje %.1f m/s (sube %.1f m/s, nace a %.2f m; %d corrientes que lo suben despacio, JUG-248), gris %.2f; humo total %.2f; freno de boca hasta %.1f m al costado (JUG-247)" % [
			dust_far, dust_wide, dust_push, dust_rise, dust_top, fluid._lifts.size(), dust_grey, smoke_total, side])
	# JUG-249: el polvo de verdad se levanta después (cuando el humo ya se va): nada en el primer tercio de segundo,
	# más que la falda del disparo entre 0,35 y 2,2 s (cada corriente espera hasta 0,25 s), y nada después.
	var skirt := 0.0
	for i in fluid._pending.size() / SmokeFluid.INJECT_FLOATS:
		skirt += fluid._pending[i * SmokeFluid.INJECT_FLOATS + 7]
	var early := _lift_dust(fluid, 0.3)
	var middle := _lift_dust(fluid, 1.9)
	var late := _lift_dust(fluid, 1.5)
	check(early == 0.0 and middle > skirt and late == 0.0,
		"polvo de boca tarde: falda del disparo %.2f; levantado hasta 0,3 s %.2f, de 0,3 a 2,2 s %.2f, después %.2f (JUG-249)" % [
			skirt, early, middle, late])
	fluid.free()
	high.free()


func _lift_dust(fluid: SmokeFluid, seconds: float) -> float:
	var dust := 0.0
	for k in roundi(seconds / SmokeFluid.STEP_SECONDS):
		fluid._pending.clear()
		fluid._step_lifts()
		for i in fluid._pending.size() / SmokeFluid.INJECT_FLOATS:
			dust += fluid._pending[i * SmokeFluid.INJECT_FLOATS + 7]
	return dust


## JUG-224: el impacto del 25 mm dibuja el destello y muchas chispas (sin nodos por chispa) que vuelan.
func _test_impact_effect() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	v.aim_angles(0.0, -5.5)
	await _frames(90)
	var effect := lab.projectiles.impact_effect
	var before := lab.projectiles.impact_count
	var children := effect.get_child_count()
	v.gun.set_fire_mode(0)
	v.set_trigger(true)
	for i in 120:
		await tree.physics_frame
		if lab.projectiles.impact_count > before:
			break
	v.set_trigger(false)
	var sparks := effect.spark_count()
	check(effect.played >= 1 and sparks >= HeBurstFx.SPARKS and sparks % HeBurstFx.SPARKS == 0,
		"el impacto dibuja destello y %d chispas (%d impactos dibujados)" % [sparks, effect.played])
	await _frames(12)
	check(effect.spark_count() > 0 and effect.get_child_count() <= children + 1,
		"a los 0,2 s las chispas siguen y no hay nodos por impacto (%d hijos)" % effect.get_child_count())
	await _frames(150)
	check(effect.spark_count() == 0, "a los 2,7 s ya no queda ninguna (%d)" % effect.spark_count())
	await _close(lab)


## JUG-215: giro en marcha sin frenar a 20, 35 y 45 km/h (steer 1 durante 8 s) en un llano: describe
## una curva continua, el radio crece con la velocidad, la aceleración lateral queda en 0,25–0,5 g,
## pierde algo de velocidad pero no se detiene, sin derrape grande ni balanceo exagerado.
func _test_turn_at_speed() -> void:
	var radii := PackedFloat32Array()
	for kmh: float in [20.0, 35.0, 45.0]:
		var world := _flat_world()
		var v := _flat_vehicle(world, Vector3(0.0, 0.0, 150.0))
		await _frames(60)
		var throttle := kmh / BRADLEY.max_speed_field_kmh
		v.set_drive(throttle, 0.0)
		var waited := 0
		while v.forward_speed() < kmh / 3.6 - 0.15 and waited < 1800:
			await tree.physics_frame
			waited += 1
		await _frames(60)
		v.set_drive(throttle, 1.0)
		var min_speed := INF
		var roll_peak := 0.0
		var speed_sum := 0.0
		var rate_sum := 0.0
		var slip_sum := 0.0
		var samples := 0
		for i in 480:
			await tree.physics_frame
			min_speed = minf(min_speed, v.forward_speed())
			roll_peak = maxf(roll_peak, absf(rad_to_deg(asin(clampf(v.global_transform.basis.x.y, -1.0, 1.0)))))
			if i >= 300:
				var flat_v := GroundMath.flat(v.linear_velocity)
				speed_sum += flat_v.length()
				rate_sum += absf(v.yaw_rate())
				slip_sum += rad_to_deg(absf(GroundMath.flat(-v.global_transform.basis.z).normalized().signed_angle_to(flat_v.normalized(), Vector3.UP)))
				samples += 1
		var speed := speed_sum / samples
		var rate := rate_sum / samples
		var radius := speed / maxf(rate, 0.0001)
		var lateral_g := speed * rate / 9.81
		var slip := slip_sum / samples
		radii.append(radius)
		check(v.yaw_rate() < -0.05, "a %.0f km/h con giro a la derecha gira a la derecha (%.1f °/s)" % [kmh, rad_to_deg(v.yaw_rate())])
		check(min_speed > kmh / 3.6 * 0.7, "a %.0f km/h gira sin frenar: no baja de %.1f km/h (mín. %.1f)" % [kmh, kmh * 0.7, min_speed * 3.6])
		check(lateral_g <= 0.5 and lateral_g >= (0.15 if kmh < 25.0 else 0.3), "a %.0f km/h la aceleración lateral es %.2f g (radio %.1f m, %.1f °/s)" % [kmh, lateral_g, radius, rad_to_deg(rate)])
		check(slip < 10.0 and roll_peak < 4.0, "a %.0f km/h deriva %.1f° y se balancea %.2f° (sin derrape raro)" % [kmh, slip, roll_peak])
		if is_equal_approx(kmh, 35.0):
			check(speed * 3.6 >= 26.0 and radius >= 10.0 and radius <= 30.0,
				"a 35 km/h la curva es de %.1f m de radio a %.1f km/h (10–30 m, ≥ 26 km/h)" % [radius, speed * 3.6])
		_log.append("giro en marcha a %.0f km/h: %.1f km/h en la curva (mín. %.1f), %.1f °/s, radio %.1f m, lateral %.2f g, deriva %.1f°, balanceo pico %.2f°" % [
			kmh, speed * 3.6, min_speed * 3.6, rad_to_deg(rate), radius, lateral_g, slip, roll_peak])
		print("  [MEDIDA] %s" % _log[_log.size() - 1])
		await _close(world)
	check(radii[0] < radii[1] and radii[1] < radii[2], "el radio crece con la velocidad (%.1f < %.1f < %.1f m)" % [radii[0], radii[1], radii[2]])


## JUG-215: andando a 30 km/h, una orden a 60 m a 90° (a la derecha): dobla en curva sin pararse a
## girar en el lugar y se detiene a menos de 2 m sin pasarse.
func _test_driver_side_target() -> void:
	var world := _flat_world()
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 120.0))
	var driver := VehicleDriver.attach(v)
	await _frames(60)
	v.set_drive(30.0 / BRADLEY.max_speed_field_kmh, 0.0)
	var waited := 0
	while v.forward_speed() < 30.0 / 3.6 - 0.2 and waited < 1200:
		await tree.physics_frame
		waited += 1
	var target := v.global_position + Vector3(60.0, 0.0, 0.0)
	target.y = 0.0
	driver.move_to(target)
	var arrived := [false]
	driver.arrived.connect(func(_p: Vector3) -> void: arrived[0] = true)
	var min_curve_speed := INF
	var pivoted := false
	var closest := INF
	var frames := 0
	while not arrived[0] and frames < 60 * 40:
		await tree.physics_frame
		frames += 1
		var distance := GroundMath.flat(target - v.global_position).length()
		closest = minf(closest, distance)
		pivoted = pivoted or driver.pivoting
		var heading_error := absf(GroundMath.flat(-v.global_transform.basis.z).normalized().signed_angle_to(GroundMath.flat(target - v.global_position).normalized(), Vector3.UP))
		if distance > 8.0 and heading_error > deg_to_rad(10.0):
			min_curve_speed = minf(min_curve_speed, v.forward_speed())
	await _frames(60)
	var final := GroundMath.flat(target - v.global_position).length()
	check(arrived[0], "llega a un punto a 60 m a 90° (%.1f s)" % (frames / 60.0))
	check(not pivoted and min_curve_speed > 5.0 / 3.6, "dobla sin detenerse ni girar en el lugar (velocidad mínima en la curva %.1f km/h)" % (min_curve_speed * 3.6))
	check(final < 2.0 and absf(v.forward_speed()) < 0.2, "se detiene a %.2f m del punto (máx. 2 m)" % final)
	check(final - closest < 0.5, "sin pasarse (lo más cerca que estuvo: %.2f m)" % closest)
	_log.append("conductor, punto a 60 m a 90° desde 30 km/h: %.1f s, velocidad mínima en la curva %.1f km/h, final a %.2f m (más cerca %.2f m)" % [
		frames / 60.0, min_curve_speed * 3.6, final, closest])
	print("  [MEDIDA] %s" % _log[_log.size() - 1])
	await _close(world)


## JUG-215: detenido, un punto a 90° a 40 m: gira en el lugar primero (casi sin desplazarse) y luego va.
func _test_driver_pivot_start() -> void:
	var world := _flat_world()
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 100.0))
	var driver := VehicleDriver.attach(v)
	await _frames(60)
	var start := v.global_position
	var target := start + Vector3(40.0, 0.0, 0.0)
	target.y = 0.0
	driver.move_to(target)
	var pivot_frames := 0
	var pivot_drift := 0.0
	var frames := 0
	while driver.is_moving() and frames < 60 * 40:
		await tree.physics_frame
		frames += 1
		if driver.pivoting:
			pivot_frames += 1
			pivot_drift = maxf(pivot_drift, GroundMath.flat(v.global_position - start).length())
	check(pivot_frames > 30 and pivot_drift < 2.0, "detenido y con el punto de costado gira en el lugar primero (%.1f s, se desplaza %.2f m)" % [pivot_frames / 60.0, pivot_drift])
	check(driver.status == VehicleDriver.Status.ARRIVED and GroundMath.flat(target - v.global_position).length() < 2.0,
		"y después llega (%s, a %.2f m)" % [driver.status_name(), GroundMath.flat(target - v.global_position).length()])
	await _close(world)


## JUG-215: cola de puntos (ruta en zigzag con esquinas de 90°): los pasa en orden sin detenerse en
## las esquinas y se detiene en el último.
func _test_driver_queue() -> void:
	var world := _flat_world()
	var v := _flat_vehicle(world, Vector3(-40.0, 0.0, 120.0))
	var driver := VehicleDriver.attach(v)
	await _frames(60)
	var points: Array[Vector3] = [Vector3(-40.0, 0.0, 70.0), Vector3(10.0, 0.0, 70.0), Vector3(10.0, 0.0, 20.0)]
	driver.move_to(points[0])
	driver.add_waypoint(points[1])
	driver.add_waypoint(points[2])
	var reached: Array[Vector3] = []
	driver.waypoint_reached.connect(func(p: Vector3, _left: int) -> void: reached.append(p))
	var frames := 0
	var min_corner_speed := INF
	while driver.is_moving() and frames < 60 * 60:
		await tree.physics_frame
		frames += 1
		for corner in [points[0], points[1]]:
			if GroundMath.flat(corner - v.global_position).length() < 6.0:
				min_corner_speed = minf(min_corner_speed, v.forward_speed())
	var final := GroundMath.flat(points[2] - v.global_position).length()
	check(reached.size() == 2 and reached[0].is_equal_approx(points[0]) and reached[1].is_equal_approx(points[1]),
		"pasa los puntos de paso en orden (%d de 2)" % reached.size())
	check(min_corner_speed > 2.0 / 3.6, "no se detiene en las esquinas (velocidad mínima cerca de ellas %.1f km/h)" % (min_corner_speed * 3.6))
	check(driver.status == VehicleDriver.Status.ARRIVED and final < 2.0, "llega al último punto (%s, a %.2f m, %.1f s)" % [driver.status_name(), final, frames / 60.0])
	_log.append("conductor, ruta de 3 puntos con esquinas de 90°: %.1f s, velocidad mínima en las esquinas %.1f km/h, final a %.2f m" % [
		frames / 60.0, min_corner_speed * 3.6, final])
	await _close(world)


## JUG-215: detener en marcha: frena, queda quieto, avisa y deja de mandar.
func _test_driver_stop() -> void:
	var world := _flat_world()
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 150.0))
	var driver := VehicleDriver.attach(v)
	await _frames(60)
	driver.move_to(Vector3(0.0, 0.0, -150.0))
	await _frames(60 * 8)
	var from := v.forward_speed()
	var stopped := [false]
	driver.stopped.connect(func() -> void: stopped[0] = true)
	driver.stop()
	var frames := 0
	while not stopped[0] and frames < 60 * 10:
		await tree.physics_frame
		frames += 1
	await _frames(30)
	check(from > 5.0 and stopped[0] and absf(v.forward_speed()) < 0.2, "detener desde %.0f km/h: quieto en %.1f s" % [from * 3.6, frames / 60.0])
	check(driver.status == VehicleDriver.Status.STOPPED and driver.waypoints.is_empty() and v.state.throttle == 0.0 and v.state.brake_amount == 0.0,
		"queda detenido, sin ruta y con los mandos sueltos")
	await _close(world)


## JUG-215: destino cerca y detrás (15 m): va en reversa sin dar la vuelta.
func _test_driver_reverse() -> void:
	var world := _flat_world()
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 0.0))
	var driver := VehicleDriver.attach(v)
	await _frames(60)
	var yaw0 := v.global_rotation.y
	var target := v.global_position + Vector3(2.0, 0.0, 15.0)
	target.y = 0.0
	driver.move_to(target)
	var reversed := driver.reversing
	var min_speed := 0.0
	var frames := 0
	while driver.is_moving() and frames < 60 * 30:
		await tree.physics_frame
		frames += 1
		min_speed = minf(min_speed, v.forward_speed())
	var final := GroundMath.flat(target - v.global_position).length()
	var turned := absf(rad_to_deg(angle_difference(yaw0, v.global_rotation.y)))
	check(reversed and min_speed < -1.0, "con el destino a 15 m detrás va en reversa (%.1f km/h)" % (min_speed * 3.6))
	check(driver.status == VehicleDriver.Status.ARRIVED and final < 2.0 and turned < 20.0,
		"llega en reversa (a %.2f m) sin dar la vuelta (giró %.1f°)" % [final, turned])
	_log.append("conductor, reversa a 15 m: %.1f s, %.1f km/h, final a %.2f m, giró %.1f°" % [frames / 60.0, min_speed * 3.6, final, turned])
	await _close(world)


## JUG-215: un muro en el camino: no avanza, abandona la orden y avisa. JUG-217: antes reintenta una vez
## (retrocede y vuelve a probar); sin navegación vuelve a trabarse y entonces abandona.
func _test_driver_stuck() -> void:
	var world := _flat_world()
	_add_box(world, Vector3(0.0, 2.0, 80.0), Vector3(20.0, 4.0, 2.0))
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 100.0))
	var driver := VehicleDriver.attach(v)
	await _frames(60)
	var signals: Array[String] = []
	driver.stuck.connect(func(_p: Vector3, reason: String) -> void: signals.append(reason))
	driver.move_to(Vector3(0.0, 0.0, 40.0))
	var frames := 0
	while driver.is_moving() and frames < 60 * 40:
		await tree.physics_frame
		frames += 1
	check(signals.size() == 1 and driver.status == VehicleDriver.Status.STUCK, "contra un muro abandona la orden y avisa (%s, %.1f s: %s)" % [
		driver.status_name(), frames / 60.0, signals[0] if not signals.is_empty() else "sin señal"])
	check(driver.retries == 1, "antes de avisar reintentó una vez (%d reintentos)" % driver.retries)
	check(driver.waypoints.is_empty() and v.state.throttle == 0.0 and v.state.steer == 0.0, "y suelta los mandos")
	await _close(world)


## JUG-215: misión de fuego: apunta, dispara un tiro (tiro a tiro) o una ráfaga corta (200/min) y
## vuelve la torreta al frente.
func _test_gunner() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	var gunner := lab.gunners[v]
	await _frames(60)
	var point := Vector3(60.0, VehicleLab.ground_height(60.0, 0.0), 0.0)
	v.gun.set_fire_mode(0)
	var before := v.gun.shots_fired
	gunner.fire_at(point)
	var frames := 0
	while gunner.status != VehicleGunner.Status.HOLDING and frames < 60 * 8:
		await tree.physics_frame
		frames += 1
	check(v.gun.shots_fired - before == 1, "tiro a tiro: un disparo al punto (%d) en %.1f s" % [v.gun.shots_fired - before, frames / 60.0])
	check(absf(rad_to_deg(v.state.turret_yaw) + 90.0) < 3.0, "con la torreta hacia el punto (%.1f°)" % rad_to_deg(v.state.turret_yaw))
	await _frames(60 * 5)
	check(gunner.status == VehicleGunner.Status.IDLE and absf(rad_to_deg(v.state.turret_yaw)) < 1.0, "sin blanco la torreta vuelve al frente (%.1f°)" % rad_to_deg(v.state.turret_yaw))
	v.gun.set_fire_mode(2)
	before = v.gun.shots_fired
	gunner.fire_at(Vector3(0.0, VehicleLab.ground_height(0.0, -70.0), -70.0))
	await _frames(60 * 4)
	check(v.gun.shots_fired - before == VehicleGunner.BURST_SHOTS, "a 200/min: una ráfaga corta de %d disparos (%d)" % [VehicleGunner.BURST_SHOTS, v.gun.shots_fired - before])
	await _close(lab)


## JUG-215: órdenes del laboratorio (las del jugador): seleccionar, ir, punto de paso con ruta
## visible y anillo de selección, detener.
func _test_lab_orders() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	check(not lab.order_move(Vector3(0.0, 0.0, -30.0)), "sin selección la orden se rechaza")
	var list: Array[TrackedVehicle] = [v]
	lab.select_vehicles(list)
	check(lab.order_move(Vector3(0.0, VehicleLab.ground_height(0.0, -40.0), -40.0)), "con el vehículo seleccionado, ir a un punto")
	lab.order_move(Vector3(30.0, VehicleLab.ground_height(30.0, -60.0), -60.0), true)
	var driver := lab.drivers[v]
	check(driver.status == VehicleDriver.Status.MOVING and driver.waypoints.size() == 2, "Mayús agrega un punto de paso (%d puntos)" % driver.waypoints.size())
	await tree.process_frame
	await tree.process_frame
	var routes := lab.find_child("Routes", true, false) as MeshInstance3D
	check(routes != null and routes.mesh.get_surface_count() == 1, "la ruta se dibuja")
	var ring := lab.view.rings[v]
	check(ring.visible, "el seleccionado tiene su anillo")
	await _frames(120)
	check(v.forward_speed() > 1.0, "el vehículo arranca solo (%.1f km/h)" % (v.forward_speed() * 3.6))
	lab.order_stop()
	await _frames(60 * 6)
	check(driver.status == VehicleDriver.Status.STOPPED and absf(v.forward_speed()) < 0.2, "Espacio lo detiene (%s)" % driver.status_name())
	lab.selected.clear()
	await tree.process_frame
	await tree.process_frame
	check(not ring.visible, "sin selección el anillo se oculta")
	await _close(lab)


## JUG-217: navegación de vehículos en un llano con suelo a y = 0 (rectángulo de 300 m).
func _flat_navigation(world: Node3D) -> VehicleNavigation:
	var nav := VehicleNavigation.new()
	nav.setup(world.get_world_3d(), Rect2(-150.0, -150.0, 300.0, 300.0), func(_x: float, _z: float) -> float: return 0.0)
	return nav


## Lo más cerca (m, en el plano) que pasa una esquina del casco de `v` de la caja (centro, tamaño)
## en el plano; negativo si la toca.
func _hull_clearance(v: TrackedVehicle, center: Vector3, size: Vector3) -> float:
	var half_l := v.definition.hull_length * 0.5
	var half_w := v.definition.hull_width * 0.5
	var best := INF
	var points: Array[Vector3] = [Vector3(half_w, 0.0, half_l), Vector3(-half_w, 0.0, half_l), Vector3(half_w, 0.0, -half_l),
		Vector3(-half_w, 0.0, -half_l), Vector3(half_w, 0.0, 0.0), Vector3(-half_w, 0.0, 0.0), Vector3(0.0, 0.0, half_l), Vector3(0.0, 0.0, -half_l)]
	for corner in points:
		var p := v.global_transform * corner
		var dx := absf(p.x - center.x) - size.x * 0.5
		var dz := absf(p.z - center.z) - size.z * 0.5
		var outside := Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()
		best = minf(best, outside if outside > 0.0 else maxf(dx, dz))
	return best


## JUG-217: un muro de 30 m entre el vehículo y el destino: la ruta lo rodea y llega sin tocarlo.
func _test_nav_route_around_wall() -> void:
	var world := _flat_world()
	var wall_center := Vector3(0.0, 2.0, 20.0)
	var wall_size := Vector3(30.0, 4.0, 1.0)
	_add_box(world, wall_center, wall_size)
	var nav := _flat_navigation(world)
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 60.0))
	var driver := VehicleDriver.attach(v, nav)
	nav.vehicles.append(v)
	await _frames(60)
	var target := Vector3(0.0, 0.0, -20.0)
	driver.move_to(target)
	await _frames(2)
	var route_points := driver.route.size()
	var route_free := true
	var previous := v.global_position
	for point in driver.route:
		route_free = route_free and nav.segment_free(previous, point)
		previous = point
	var clearance := INF
	var frames := 0
	while driver.is_moving() and frames < 60 * 60:
		await tree.physics_frame
		frames += 1
		clearance = minf(clearance, _hull_clearance(v, wall_center, wall_size))
	var final := GroundMath.flat(target - v.global_position).length()
	check(route_points >= 2 and route_free, "la ruta rodea el muro (%d puntos, tramos libres %s, %d µs, %d celdas)" % [
		route_points, route_free, nav.last_plan_usec, nav.cells_sampled])
	check(driver.status == VehicleDriver.Status.ARRIVED and final < 2.0, "llega al otro lado (%s, a %.2f m, %.1f s)" % [driver.status_name(), final, frames / 60.0])
	check(clearance > 0.3, "sin tocar el muro (el casco pasa a %.2f m)" % clearance)
	_log.append("navegación, muro de 30 m: %d puntos, plan %d µs, %d celdas evaluadas, llegó en %.1f s a %.2f m, casco a %.2f m del muro" % [
		route_points, nav.last_plan_usec, nav.cells_sampled, frames / 60.0, final, clearance])
	print("  [MEDIDA] %s" % _log[_log.size() - 1])
	await _close(world)


## JUG-217: un obstáculo nuevo sobre la ruta en curso invalida la navegación de esa zona: el conductor
## recalcula, lo rodea y llega.
func _test_nav_invalidate() -> void:
	var world := _flat_world()
	var nav := _flat_navigation(world)
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 60.0))
	var driver := VehicleDriver.attach(v, nav)
	nav.vehicles.append(v)
	await _frames(60)
	var target := Vector3(0.0, 0.0, -60.0)
	driver.move_to(target)
	await _frames(90)
	var straight := driver.route.size() == 1 and driver.replans == 1
	var wall_center := Vector3(0.0, 2.0, 0.0)
	var wall_size := Vector3(24.0, 4.0, 1.0)
	_add_box(world, wall_center, wall_size)
	var revision := nav.revision
	nav.invalidate_area(AABB(wall_center - wall_size * 0.5, wall_size))
	await _frames(3)
	check(straight and nav.revision > revision and driver.replans == 2 and driver.route.size() >= 2,
		"al aparecer un muro en la ruta, la navegación se invalida y el conductor recalcula (recta antes %s, %d rutas, ahora %d puntos)" % [
		straight, driver.replans, driver.route.size()])
	var clearance := INF
	var frames := 0
	while driver.is_moving() and frames < 60 * 60:
		await tree.physics_frame
		frames += 1
		clearance = minf(clearance, _hull_clearance(v, wall_center, wall_size))
	var final := GroundMath.flat(target - v.global_position).length()
	check(driver.status == VehicleDriver.Status.ARRIVED and final < 2.0 and clearance > 0.3,
		"lo rodea y llega (%s, a %.2f m, casco a %.2f m del muro)" % [driver.status_name(), final, clearance])
	_log.append("navegación invalidada: recalculó (%d rutas), llegó a %.2f m, casco a %.2f m del muro nuevo" % [driver.replans, final, clearance])
	await _close(world)


## JUG-217: un obstáculo que la navegación no conocía (la zona ya estaba evaluada y nadie avisó): el
## vehículo se traba, reintenta (retrocede, vuelve a evaluar la zona, marca el lugar) y llega rodeándolo.
func _test_nav_retry() -> void:
	var world := _flat_world()
	var nav := _flat_navigation(world)
	var v := _flat_vehicle(world, Vector3(0.0, 0.0, 60.0))
	var driver := VehicleDriver.attach(v, nav)
	nav.vehicles.append(v)
	await _frames(60)
	var target := Vector3(0.0, 0.0, -20.0)
	# La navegación evalúa el pasillo recto; después aparece el muro sin invalidar nada.
	var before := nav.find_path(v.global_position, target)
	_add_box(world, Vector3(0.0, 2.0, 20.0), Vector3(10.0, 4.0, 1.0))
	await _frames(2)
	var signals: Array[String] = []
	driver.stuck.connect(func(_p: Vector3, reason: String) -> void: signals.append(reason))
	driver.move_to(target)
	var recovered := false
	var frames := 0
	while driver.is_moving() and frames < 60 * 70:
		await tree.physics_frame
		frames += 1
		recovered = recovered or driver.recovering
	var final := GroundMath.flat(target - v.global_position).length()
	check(before.size() == 1 and recovered and driver.retries == 1, "contra un muro desconocido retrocede y reintenta una vez (%d reintentos)" % driver.retries)
	check(driver.status == VehicleDriver.Status.ARRIVED and signals.is_empty() and final < 2.0,
		"al reintentar lo rodea y llega sin avisar atasco (%s, a %.2f m, %.1f s)" % [driver.status_name(), final, frames / 60.0])
	_log.append("reintento: retrocedió y recalculó (%d rutas), llegó en %.1f s a %.2f m" % [driver.replans, frames / 60.0, final])
	await _close(world)


## JUG-217: tres vehículos en formación (cuña a 20 m, orientada hacia la marcha) sin chocarse: de frente
## y saliendo en columna (el de atrás cede el paso).
func _test_formation() -> void:
	for layout in ["frente", "columna"]:
		var world := _flat_world()
		var nav := _flat_navigation(world)
		var list: Array[TrackedVehicle] = []
		var drivers: Dictionary = {}
		var starts: Array[Vector3] = [Vector3(-12.0, 0.0, 80.0), Vector3(0.0, 0.0, 80.0), Vector3(12.0, 0.0, 80.0)]
		if layout == "columna":
			starts = [Vector3(0.0, 0.0, 70.0), Vector3(0.0, 0.0, 84.0), Vector3(0.0, 0.0, 98.0)]
		for i in 3:
			var v := TrackedVehicle.create(BRADLEY, "F%d" % i)
			world.add_child(v)
			v.place_on_ground(starts[i])
			list.append(v)
			nav.vehicles.append(v)
			drivers[v] = VehicleDriver.attach(v, nav)
		await _frames(60)
		var target := Vector3(0.0, 0.0, -20.0)
		var spots := VehicleFormation.order_move(list, drivers, target, false, func(_x: float, _z: float) -> float: return 0.0)
		var min_gap := INF
		var yielded := false
		var frames := 0
		var moving := true
		while moving and frames < 60 * 90:
			await tree.physics_frame
			frames += 1
			moving = false
			for i in 3:
				var d: VehicleDriver = drivers[list[i]]
				moving = moving or d.is_moving()
				yielded = yielded or d.yielding
				for j in range(i + 1, 3):
					min_gap = minf(min_gap, GroundMath.flat(list[i].global_position - list[j].global_position).length())
		var arrived := 0
		var worst := 0.0
		for i in 3:
			var d: VehicleDriver = drivers[list[i]]
			arrived += 1 if d.status == VehicleDriver.Status.ARRIVED else 0
			worst = maxf(worst, GroundMath.flat(spots[i] - list[i].global_position).length())
		var spread := INF
		for i in 3:
			for j in range(i + 1, 3):
				spread = minf(spread, GroundMath.flat(spots[i] - spots[j]).length())
		var leader_ahead := true
		for spot in spots:
			leader_ahead = leader_ahead and spot.z >= target.z - 0.01
		check(spread >= 19.9 and leader_ahead, "%s: cada uno a su lugar de la cuña, a %.0f m o más entre sí y detrás del punto" % [layout, spread])
		check(arrived == 3 and worst < 2.5, "%s: los tres llegan a su lugar (%d de 3, el peor a %.2f m, %.1f s)" % [layout, arrived, worst, frames / 60.0])
		check(min_gap > 7.0, "%s: no se chocan (lo más cerca entre centros: %.1f m)%s" % [layout, min_gap, ", el de atrás cedió el paso" if yielded else ""])
		_log.append("formación %s: %d de 3 llegaron en %.1f s, peor a %.2f m, mínimo entre centros %.1f m, cedió el paso: %s" % [
			layout, arrived, frames / 60.0, worst, min_gap, yielded])
		print("  [MEDIDA] %s" % _log[_log.size() - 1])
		await _close(world)


## JUG-217: HUD compacto del laboratorio: una línea de estado, la ayuda plegada (se despliega y se
## vuelve a plegar) y un panel de selección chico que solo aparece con algo seleccionado.
func _test_lab_hud_compact() -> void:
	var lab := await _open_lab()
	await tree.process_frame
	await tree.process_frame
	var bar := lab.find_child("StatusBar", true, false) as Control
	var help := lab.find_child("HelpPanel", true, false) as Control
	var panel := lab.find_child("SelectionPanel", true, false) as Control
	check(bar != null and help != null and panel != null, "el HUD tiene línea de estado, ayuda y panel de selección")
	check(not lab.help_visible() and not panel.visible, "al empezar la ayuda está plegada y sin selección no hay panel")
	check(bar.size.y <= 40.0, "la línea de estado mide %.0f px de alto (máx. 40)" % bar.size.y)
	lab.toggle_help()
	await tree.process_frame
	check(lab.help_visible() and help.visible, "F1 o «?» despliega la ayuda de teclas")
	lab.toggle_help()
	await tree.process_frame
	check(not lab.help_visible(), "y la vuelve a plegar")
	var list: Array[TrackedVehicle] = [lab.vehicle]
	lab.select_vehicles(list)
	for i in 3:
		await tree.process_frame
	check(panel.visible and panel.size.y <= 130.0 and panel.size.x <= 760.0,
		"con el vehículo seleccionado aparece un panel chico (%.0f × %.0f px)" % [panel.size.x, panel.size.y])
	_log.append("HUD: línea de estado %.0f px de alto, panel de selección %.0f × %.0f px, ayuda plegada al empezar" % [bar.size.y, panel.size.x, panel.size.y])
	await _close(lab)


## JUG-217: en la pista de obstáculos del laboratorio (terreno real), del norte del portón al sur del
## muro largo: pasa por el portón y rodea el muro y los árboles; después un obstáculo agregado con
## `add_obstacle` sobre la ruta hace recalcular.
func _test_lab_obstacle_course() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(1)
	v.place_on_ground(Vector3(-60.0, VehicleLab.ground_height(-60.0, 92.0), 92.0), 0.0)
	await _frames(60)
	var list: Array[TrackedVehicle] = [v]
	lab.select_vehicles(list)
	var target := Vector3(-62.0, VehicleLab.ground_height(-62.0, 46.0), 46.0)
	lab.order_move(target)
	var driver := lab.drivers[v]
	await _frames(2)
	var points := driver.route.size()
	var frames := 0
	var touched := false
	while driver.is_moving() and frames < 60 * 90:
		await tree.physics_frame
		frames += 1
		touched = touched or _touches_obstacle(lab, v)
	var final := GroundMath.flat(target - v.global_position).length()
	check(points >= 3 and driver.status == VehicleDriver.Status.ARRIVED and final < 2.5,
		"pista de obstáculos: pasa el portón y rodea el muro largo (%d puntos, %s, a %.2f m, %.1f s)" % [points, driver.status_name(), final, frames / 60.0])
	check(not touched, "sin rozar casas, muros ni árboles")
	_log.append("pista de obstáculos del laboratorio: %d puntos, %s en %.1f s, a %.2f m, rozó: %s" % [points, driver.status_name(), frames / 60.0, final, touched])
	print("  [MEDIDA] %s" % _log[_log.size() - 1])
	# Obstáculo agregado sobre la ruta siguiente: se invalida y se recalcula.
	var next := Vector3(-62.0, VehicleLab.ground_height(-62.0, 12.0), 12.0)
	lab.order_move(next)
	await _frames(3)
	var replans := driver.replans
	var blocker := lab.add_obstacle(Vector3(-62.0, 0.0, 30.0), Vector3(14.0, 3.0, 1.0), 0.0, "TestBlocker")
	await _frames(3)
	check(driver.replans > replans and lab.navigation.segment_free(v.global_position, driver.route[0]),
		"add_obstacle sobre la ruta la hace recalcular (%d → %d rutas)" % [replans, driver.replans])
	lab.order_stop()
	lab.remove_obstacle(blocker)
	await _close(lab)


## JUG-237: luz y suelo del laboratorio. Entorno compartido (content/environments/battlefield_day.tres) con tonemap
## fílmico, glow con umbral HDR, SSAO y niebla; suelo con los suelos procedurales; el anillo exterior y las cortinas de
## árboles son solo dibujo (sin colisión, afuera del campo); la colisión del campo sigue en ground_height; un segundo
## laboratorio reutiliza las mallas (no las rearma).
func _test_lab_scenery() -> void:
	var t0 := Time.get_ticks_usec()
	var lab := await _open_lab()
	var open_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var world := lab.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var env := world.environment if world != null else null
	# JUG-316: la hora del día trabaja sobre una copia; `source` es el original.
	check(env != null and lab.day != null and lab.day.source.resource_path == "res://content/environments/battlefield_day.tres",
		"laboratorio de vehículos con el entorno compartido battlefield_day.tres")
	if env != null:
		check(env.tonemap_mode == Environment.TONE_MAPPER_FILMIC and env.tonemap_white > 1.5 and env.glow_enabled
			and env.glow_hdr_threshold >= 1.0 and env.ssao_enabled and env.fog_enabled and not env.ssil_enabled
			and not lab.day.source.volumetric_fog_enabled and env.volumetric_fog_enabled == HudSettings.shared().light_shafts and env.glow_bloom == 0.0,
			"entorno: fílmico con blanco %.1f, glow solo desde %.2f (HDR), SSAO y niebla; sin SSIL ni bloom; la niebla volumétrica es solo la de la luz (JUG-335)" % [
			env.tonemap_white, env.glow_hdr_threshold])
	var ground := lab.find_child("Ground", true, false) as MeshInstance3D
	var material := ground.mesh.surface_get_material(0) as ShaderMaterial if ground != null else null
	check(material != null and material.shader == VehicleLab.GROUND_SHADER and bool(material.get_shader_parameter("layered"))
		and material.get_shader_parameter("albedo3") is Texture2D, "suelo con cuatro suelos procedurales (shader del terreno)")
	# La colisión del campo sigue la altura de siempre (pozo, loma, zanja).
	var space := lab.get_world_3d().direct_space_state
	var worst := 0.0
	for p: Vector2 in [Vector2(-9.0, -12.0), Vector2(-24.0, -28.0), Vector2(0.0, VehicleLab.TRENCH_Z), Vector2(60.0, 80.0), Vector2(99.0, -99.0)]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 20.0, p.y), Vector3(p.x, -20.0, p.y), 1)
		var hit := space.intersect_ray(query)
		worst = maxf(worst, absf((hit["position"] as Vector3).y - VehicleLab.ground_height(p.x, p.y)) if not hit.is_empty() else 99.0)
	check(worst < 0.05, "la colisión del campo sigue ground_height (peor %.3f m)" % worst)
	# Afuera del campo no hay colisión nueva: el anillo y los árboles son solo dibujo.
	var outside := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(300.0, 30.0, 140.0), Vector3(300.0, -30.0, 140.0)))
	var skirt := lab.find_child("GroundSkirt", true, false) as MeshInstance3D
	var belts := lab.find_child("TreeBelts", true, false)
	var trees := VehicleLab.tree_positions()
	var inside := 0
	var half := VehicleLab.GROUND_SIZE * 0.5
	for p: Vector2 in trees:
		if absf(p.x) < half + 4.0 and absf(p.y) < half + 4.0:
			inside += 1
	check(outside.is_empty() and skirt != null and belts != null and belts.get_child_count() > 8 and trees.size() > 500 and inside == 0,
		"anillo de suelo y %d árboles en %d piezas afuera del campo, sin colisión (%d adentro o a menos de 4 m)" % [
		trees.size(), belts.get_child_count() if belts != null else 0, inside])
	var first_mesh: Mesh = ground.mesh if ground != null else null
	await _close(lab)
	var t1 := Time.get_ticks_usec()
	var again := await _open_lab()
	var reopen_ms := (Time.get_ticks_usec() - t1) / 1000.0
	var ground2 := again.find_child("Ground", true, false) as MeshInstance3D
	check(first_mesh != null and ground2 != null and ground2.mesh == first_mesh,
		"un segundo laboratorio reutiliza el suelo armado (abrir: %.0f ms la primera vez del proceso o no, %.0f ms después)" % [open_ms, reopen_ms])
	_log.append("JUG-237 laboratorio: abrir %.0f ms, reabrir %.0f ms" % [open_ms, reopen_ms])
	print("  [MEDIDA] %s" % _log[_log.size() - 1])
	await _close(again)


## El casco de `v` toca algún obstáculo del laboratorio (consulta de su caja contra la capa del mundo,
## sin el suelo: solo cuerpos de `lab.obstacles`).
func _touches_obstacle(lab: VehicleLab, v: TrackedVehicle) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(v.definition.hull_width, 1.0, v.definition.hull_length)
	query.shape = box
	query.transform = v.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.0))
	query.collision_mask = 1
	for hit in lab.get_world_3d().direct_space_state.intersect_shape(query, 8):
		if hit["collider"] is StaticBody3D and (lab.obstacles.has(hit["collider"]) or String((hit["collider"] as Node).name).begins_with("Tree")):
			return true
	return false


## JUG-217: juego principal (partida de un mapa): el Bradley azul se selecciona y se manda con los
## controles de los soldados; el rectángulo mezcla soldados y vehículos; con solo el vehículo los
## soldados no reciben la orden.
func _test_main_game_selection() -> void:
	var map := MapData.create(128, MAIN_MAP_ID)
	map.add_spawn("A", Vector3(-20, 0, 0), 0.0, 2)
	map.add_spawn("B", Vector3(50, 0, 55), 0.0, 1)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var force := lab.vehicle_force
	check(force != null and force.vehicles.size() == 3 and force.vehicles[1].definition.vehicle_id == "btr_82a"
		and force.vehicles[2].definition.vehicle_id == "bmp_2m", "la partida tiene un Bradley del Bando A, y un BTR y un BMP-2M del Bando B")
	if force == null or force.vehicles.is_empty():
		h.lab.queue_free()
		await h.dispose()
		return
	var v := force.vehicles[0]
	await h.wait_physics(60)
	for each in force.vehicles:
		check(absf(each.global_position.y) < 0.4 and absf(each.global_position.z) < 62.0, "%s está entero sobre el mapa (%s)" % [each.entity_id, each.global_position.snappedf(0.1)])
	lab.tactical_camera.center_on(v.global_position + Vector3(0.0, 0.0, -6.0))
	lab.tactical_camera.use_orthographic(70.0)
	await tree.process_frame
	await tree.process_frame
	# Rectángulo sobre toda la vista: soldados del Bando A y el vehículo.
	h.drag(Vector2(4, 4), Vector2(LabHarness.VIEWPORT_SIZE) - Vector2(4, 4))
	await tree.process_frame
	var soldiers := lab.selection.selected_ids()
	check(lab.selection.selected_vehicles().has(v) and not soldiers.is_empty(),
		"el rectángulo selecciona soldados y el vehículo juntos (%d soldados, %d vehículos)" % [soldiers.size(), lab.selection.selected_vehicles().size()])
	await h.wait_physics(2)
	var ring := force.view.rings.get(v) as MeshInstance3D
	check(ring != null and ring.visible, "el vehículo seleccionado muestra su anillo")
	# Clic derecho en el suelo: los dos reciben la orden.
	var goal := lab.map.on_ground(v.global_position + Vector3(0.0, 0.0, -25.0))
	h.click(h.screen_of(goal), false, MOUSE_BUTTON_RIGHT)
	await h.wait_physics(3)
	var driver := force.drivers[v]
	check(driver.status == VehicleDriver.Status.MOVING, "clic derecho: el vehículo va al punto (%s)" % driver.status_name())
	# Mayús + clic derecho: punto de paso.
	h.click(h.screen_of(lab.map.on_ground(goal + Vector3(15.0, 0.0, 0.0))), true, MOUSE_BUTTON_RIGHT)
	await h.wait_physics(3)
	check(driver.waypoints.size() == 2, "Mayús + clic derecho agrega un punto de paso (%d puntos)" % driver.waypoints.size())
	# Espacio: se detiene.
	h.key(KEY_SPACE)
	await h.wait_physics(2)
	check(driver.status == VehicleDriver.Status.STOPPING or driver.status == VehicleDriver.Status.STOPPED,
		"Espacio lo detiene (%s)" % driver.status_name())
	await h.wait_physics(240)
	# Clic sobre el vehículo: solo él.
	h.click(h.screen_of(v.global_position + Vector3.UP * 0.6))
	await h.wait_physics(2)
	check(lab.selection.selected_vehicles().size() == 1 and lab.selection.selected_vehicles()[0] == v and lab.selection.selected_ids().is_empty(),
		"un clic sobre el casco selecciona solo el vehículo (%d soldados)" % lab.selection.selected_ids().size())
	# JUG-225: B baja la rampa trasera del seleccionado; otra vez B, a mitad de camino, la vuelve a subir.
	if v.ramp != null:
		h.key(KEY_B)
		await h.wait_physics(30)
		check(v.ramp.state == VehicleRamp.State.LOWERING, "B baja la rampa del vehículo seleccionado (%s)" % v.ramp.state_name())
		h.key(KEY_B)
		await h.wait_physics(2)
		check(v.ramp.state == VehicleRamp.State.RAISING, "otra B a mitad de camino la sube (%s)" % v.ramp.state_name())
	else:
		check(false, "el Bradley de la partida tiene rampa")
	# Con solo el vehículo, la orden no llega a los soldados.
	var orders_before := lab.dispatcher.history.size()
	h.click(h.screen_of(goal), false, MOUSE_BUTTON_RIGHT)
	await h.wait_physics(3)
	var orders_after := lab.dispatcher.history.size()
	check(driver.status == VehicleDriver.Status.MOVING and orders_after == orders_before,
		"con solo el vehículo, clic derecho lo mueve y los soldados no reciben nada (%s, órdenes %d → %d)" % [driver.status_name(), orders_before, orders_after])
	# Alt + clic derecho: dispara al punto.
	var aim := lab.map.on_ground(v.global_position + Vector3(30.0, 0.0, -30.0))
	var alt := InputEventMouseButton.new()
	alt.button_index = MOUSE_BUTTON_RIGHT
	alt.alt_pressed = true
	alt.position = h.screen_of(aim)
	alt.global_position = alt.position
	alt.pressed = true
	h.viewport.push_input(alt)
	var release := alt.duplicate() as InputEventMouseButton
	release.pressed = false
	h.viewport.push_input(release)
	await h.wait_physics(3)
	check(force.gunners[v].status != VehicleGunner.Status.IDLE, "Alt + clic derecho: apunta y dispara al punto (%s)" % force.gunners[v].status_name())
	# Esc: deselecciona.
	h.key(KEY_ESCAPE)
	await h.wait_physics(2)
	check(lab.selection.selected_vehicles().is_empty(), "Esc quita la selección del vehículo")
	_log.append("juego principal: selección mixta %d soldados + vehículo, órdenes ir / punto de paso / detener / disparar por el vehículo" % soldiers.size())
	h.lab.queue_free()
	await tree.process_frame
	await h.dispose()
	MapLab.pending_map = null


## JUG-225: Bradley en el llano, asentado, con su rampa (null si no la tiene).
func _ramp_vehicle(world: Node3D) -> TrackedVehicle:
	var v := _flat_vehicle(world, Vector3.ZERO)
	await _frames(90)
	check(v.ramp != null, "el Bradley tiene rampa trasera (rig.json + nodo Ramp)")
	return v if v.ramp != null else null


## Pasos de física hasta que la rampa deja de moverse (o `limit` s). Devuelve los segundos.
func _wait_ramp(v: TrackedVehicle, limit: float) -> float:
	var steps := 0
	while v.ramp.is_moving() and steps < int(limit * 60.0):
		await tree.physics_frame
		steps += 1
	return steps / 60.0


## JUG-225: en el llano baja hasta apoyar la punta en el suelo en el tiempo de la ficha, sube y cierra;
## pedir B a mitad de camino invierte el movimiento; pedir marcha la sube sola y va al paso.
func _test_ramp_flat() -> void:
	var world := _flat_world()
	var v := await _ramp_vehicle(world)
	if v == null:
		world.queue_free()
		await _frames(3)
		return
	var r := v.ramp
	check(r.is_closed() and is_equal_approx(r.angle, v.rig.ramp_closed_angle), "empieza cerrada (%.1f°)" % r.angle_deg())
	check(v.rig.seats.size() == BRADLEY.passenger_capacity and BRADLEY.passenger_capacity == 8, "8 asientos en el rig y capacidad 8 en la ficha")
	var interior := v.find_child(v.rig.interior_node.get_file(), true, false) as Node3D
	check(interior != null and not interior.visible, "cerrada, el interior no se dibuja")
	check(r.open(), "open() baja la rampa")
	var seconds := await _wait_ramp(v, 15.0)
	var tip := r.tip_world()
	check(r.is_open() and r.ground_contact, "queda abierta y apoyada (%s, contacto %s)" % [r.state_name(), r.ground_contact])
	check(seconds <= BRADLEY.ramp_lower_seconds + 0.25 and seconds >= BRADLEY.ramp_lower_seconds * 0.8,
		"baja en %.2f s (ficha %.1f s)" % [seconds, BRADLEY.ramp_lower_seconds])
	check(absf(tip.y) < 0.06, "la punta toca el suelo llano (y = %.3f m)" % tip.y)
	check(absf(r.angle - v.rig.ramp_open_angle) < deg_to_rad(4.0), "ángulo de apoyo %.1f° (rig %.1f°)" % [r.angle_deg(), r.open_angle_deg()])
	await _frames(2)
	check(interior != null and interior.visible, "abierta, se ve el interior")
	var ramp_node := v.find_child(v.rig.ramp_node.get_file(), true, false) as Node3D
	var shown_tip := ramp_node.global_transform * v.rig.ramp_tips[1]
	check(shown_tip.distance_to(tip) < 0.03, "lo que se ve sigue al ángulo (punta dibujada a %.3f m)" % shown_tip.distance_to(tip))
	_log.append("rampa llano: baja en %.2f s hasta %.1f° (punta y = %.3f m)" % [seconds, r.angle_deg(), tip.y])
	check(r.close(), "close() la sube")
	seconds = await _wait_ramp(v, 15.0)
	check(r.is_closed() and is_equal_approx(r.angle, v.rig.ramp_closed_angle), "sube y cierra en %.2f s (ficha %.1f s)" % [seconds, BRADLEY.ramp_raise_seconds])
	check(seconds <= BRADLEY.ramp_raise_seconds + 0.25, "sube dentro del tiempo de la ficha")
	# A mitad de camino, toggle invierte.
	r.toggle()
	await _frames(int(BRADLEY.ramp_lower_seconds * 0.5 * 60.0))
	var half := r.angle
	check(r.state == VehicleRamp.State.LOWERING and half > v.rig.ramp_closed_angle + deg_to_rad(20.0), "a mitad de bajar va por %.1f°" % r.angle_deg())
	check(not r.toggle() and r.state == VehicleRamp.State.RAISING, "toggle a mitad de camino la sube")
	await _frames(10)
	check(r.angle < half, "y el ángulo empieza a bajar (%.1f° → %.1f°)" % [rad_to_deg(half), r.angle_deg()])
	check(r.toggle() and r.state == VehicleRamp.State.LOWERING, "otro toggle la vuelve a bajar")
	await _wait_ramp(v, 15.0)
	check(r.is_open(), "abierta otra vez")
	# Pedir marcha con la rampa abajo: sube sola y mientras tanto va al paso.
	v.set_drive(1.0, 0.0)
	await _frames(2)
	check(r.state == VehicleRamp.State.RAISING, "pedir marcha la sube sola (%s)" % r.state_name())
	var top := 0.0
	while not r.is_closed() and top < 30.0:
		v.set_drive(1.0, 0.0)
		await tree.physics_frame
		top = maxf(top, v.forward_speed() * 3.6)
	check(top <= BRADLEY.ramp_max_speed_kmh + 0.5, "mientras sube va al paso (máx. %.1f km/h, tope %.0f)" % [top, BRADLEY.ramp_max_speed_kmh])
	v.set_drive(0.0, 0.0)
	world.queue_free()
	await _frames(3)


## JUG-225: con un escalón de 30 cm detrás, la rampa se detiene antes al apoyarse en él.
func _test_ramp_high_ground() -> void:
	var world := _flat_world()
	_add_box(world, Vector3(0.0, 0.15, 5.0), Vector3(3.0, 0.3, 3.0))
	var v := await _ramp_vehicle(world)
	if v == null:
		world.queue_free()
		await _frames(3)
		return
	var r := v.ramp
	r.open()
	var seconds := await _wait_ramp(v, 15.0)
	var tip := r.tip_world()
	check(r.is_open() and r.ground_contact, "con escalón queda abierta y apoyada")
	check(r.angle < v.rig.ramp_open_angle - deg_to_rad(5.0), "se detiene antes: %.1f° (en el llano %.1f°)" % [r.angle_deg(), r.open_angle_deg()])
	check(seconds < BRADLEY.ramp_lower_seconds, "y antes de tiempo (%.2f s)" % seconds)
	check(absf(r.contact_point.y - 0.3) < 0.05 or absf(tip.y - 0.3) < 0.08, "apoyada en el escalón (contacto y = %.3f, punta y = %.3f)" % [r.contact_point.y, tip.y])
	_log.append("rampa escalón 30 cm: se apoya a %.1f° en %.2f s (contacto y = %.3f m)" % [r.angle_deg(), seconds, r.contact_point.y])
	world.queue_free()
	await _frames(3)


## JUG-225: la caja de choque de la rampa sigue el ángulo; cerrada, el hueco trasero está tapado y abierta
## está libre.
func _test_ramp_collision() -> void:
	var world := _flat_world()
	var v := await _ramp_vehicle(world)
	if v == null:
		world.queue_free()
		await _frames(3)
		return
	var r := v.ramp
	var space := v.get_world_3d().direct_space_state
	# Rayo horizontal desde atrás hacia adelante a la altura del compartimento.
	var back := v.global_transform * Vector3(0.0, 1.1, 6.0)
	var front := v.global_transform * Vector3(0.0, 1.1, 1.0)
	var closed_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(back, front, TrackedVehicle.VEHICLE_LAYER))
	var closed_z: float = (v.global_transform.affine_inverse() * closed_hit["position"]).z if not closed_hit.is_empty() else -INF
	check(closed_z > 2.6, "cerrada, el hueco trasero está tapado (choca en z = %.2f m)" % closed_z)
	r.open()
	await _wait_ramp(v, 15.0)
	await _frames(2)
	var open_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(back, front, TrackedVehicle.VEHICLE_LAYER))
	check(open_hit.is_empty(), "abierta, el compartimento queda libre hasta z = 1 m (%s)" % ("libre" if open_hit.is_empty() else str(v.global_transform.affine_inverse() * open_hit["position"])))
	# La caja de la rampa abierta: un rayo hacia abajo en su medio la encuentra a la altura de la rampa.
	var middle := r.frame() * v.rig.ramp_box.get_center()
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle + Vector3.UP, middle - Vector3.UP, TrackedVehicle.TURRET_LAYER))
	check(not down.is_empty() and down["collider"] == r.body, "abierta, la caja de la rampa está apoyada detrás")
	var y_open: float = down["position"].y if not down.is_empty() else INF
	check(absf(y_open - middle.y) < 0.12, "a la altura de la rampa dibujada (%.3f m vs %.3f m)" % [y_open, middle.y])
	# A mitad de subir sigue el ángulo.
	r.close()
	await _frames(int(BRADLEY.ramp_raise_seconds * 0.5 * 60.0))
	await tree.physics_frame
	var box_xf := r.body.global_transform
	var expected := v.global_transform * Transform3D(Basis(Vector3.RIGHT, r.angle), v.rig.ramp_pivot)
	check(box_xf.origin.distance_to(expected.origin) < 0.05 and box_xf.basis.y.angle_to(expected.basis.y) < deg_to_rad(2.0),
		"a mitad de subir la caja sigue el ángulo (%.1f°)" % r.angle_deg())
	await _wait_ramp(v, 15.0)
	await _frames(2)
	var again := space.intersect_ray(PhysicsRayQueryParameters3D.create(back, front, TrackedVehicle.VEHICLE_LAYER))
	check(not again.is_empty(), "cerrada otra vez, el hueco vuelve a estar tapado")
	world.queue_free()
	await _frames(3)


## JUG-225: los 8 asientos quedan dentro del compartimento y ninguno choca con la colisión del casco ni de la
## torreta.
func _test_ramp_seats() -> void:
	var world := _flat_world()
	var v := await _ramp_vehicle(world)
	if v == null:
		world.queue_free()
		await _frames(3)
		return
	var box := v.rig.compartment_free_box
	check(v.rig.seats.size() == 8, "8 asientos (%d)" % v.rig.seats.size())
	var space := v.get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = 0.18
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.collision_mask = TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER
	var inside := 0
	var free := 0
	var left := 0
	for seat in v.rig.seats:
		if box.has_point(seat.position):
			inside += 1
		left += 1 if seat.forward.x > 0.5 else 0
		for height: float in [0.0, 0.45]:
			query.transform = Transform3D(Basis.IDENTITY, v.global_transform * (seat.position + Vector3.UP * height))
			if space.intersect_shape(query, 4).is_empty():
				free += 1
	check(inside == 8, "los 8 asientos están dentro del compartimento (%d)" % inside)
	check(free == 16, "cadera y pecho de cada asiento no chocan con el casco ni la torreta (%d de 16 libres)" % free)
	check(left == 4, "4 de cada lado mirando hacia adentro (%d mirando a la derecha)" % left)
	# Al pie de la rampa apoyada en el llano: más atrás que la punta, en el eje.
	var tip_z := (Transform3D(Basis(Vector3.RIGHT, v.rig.ramp_open_angle), v.rig.ramp_pivot) * v.rig.ramp_tips[1]).z
	check(v.rig.exit_point.z > tip_z + 0.3 and v.rig.exit_point.z < tip_z + 1.0 and absf(v.rig.exit_point.x) < 0.1,
		"el punto de salida está al pie de la rampa (z = %.2f m, punta en %.2f m)" % [v.rig.exit_point.z, tip_z])
	world.queue_free()
	await _frames(3)


## JUG-225: en el laboratorio, la tecla B y el botón del panel bajan y suben la rampa del seleccionado.
func _test_ramp_lab_key() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(60)
	var list: Array[TrackedVehicle] = [v]
	lab.select_vehicles(list)
	lab.manual_control = true
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_B
	key.physical_keycode = KEY_B
	lab._unhandled_input(key)
	lab.manual_control = false
	await _frames(2)
	check(v.ramp != null and v.ramp.state == VehicleRamp.State.LOWERING, "B baja la rampa en el laboratorio (%s)" % (v.ramp.state_name() if v.ramp != null else "sin rampa"))
	await tree.process_frame
	var button := lab.find_child("RampButton", true, false) as Button
	check(button != null and button.visible and button.text.begins_with("Subir"), "el panel muestra el botón «Subir rampa (B)»")
	if button != null:
		button.pressed.emit()
	await _frames(2)
	check(v.ramp != null and v.ramp.state == VehicleRamp.State.RAISING, "el botón la vuelve a subir (%s)" % (v.ramp.state_name() if v.ramp != null else "-"))
	await _close(lab)


func _flat_world() -> Node3D:
	var world := Node3D.new()
	tree.root.add_child(world)
	_add_box(world, Vector3(0.0, -1.0, 0.0), Vector3(400.0, 2.0, 400.0))
	return world


func _flat_vehicle(world: Node3D, point: Vector3) -> TrackedVehicle:
	var v := TrackedVehicle.create(BRADLEY, "FLAT")
	world.add_child(v)
	v.place_on_ground(point)
	return v


## Hay algo (suelo, obstáculo, vehículo u otro eslabón congelado) a menos de 15 cm debajo de `point`:
## un eslabón quieto ahí está apoyado (por ejemplo sobre otros eslabones), no flotando.
func _supported(lab: VehicleLab, point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.01, point - Vector3.UP * 0.15, LooseTrack.LINK_MASK | LooseTrack.LINK_LAYER)
	return not lab.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## El punto más bajo de la caja del eslabón está a menos de 5 cm del suelo (eslabón de canto o
## inclinado, sostenido por sus vecinos con bisagra: su centro queda alto pero toca el suelo).
func _link_touches_ground(v: TrackedVehicle, t: Transform3D) -> bool:
	var half := Vector3(v.rig.track_width, v.rig.track_thickness, v.belts[0].pitch) * 0.5
	var b := t.basis
	var drop := absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z
	return t.origin.y - drop - VehicleLab.ground_height(t.origin.x, t.origin.z) < 0.05


## El eslabón `index` quedó encima de otro eslabón (más bajo y a menos de 20 cm): apilado, no flotando.
## Los eslabones congelados ya no tienen colisión, así que el rayo de `_supported` no los ve.
func _on_other_link(transforms: Array[Transform3D], index: int) -> bool:
	var p := transforms[index].origin
	for j in transforms.size():
		var q := transforms[j].origin
		if j != index and q.y < p.y - 0.02 and q.distance_to(p) < 0.2:
			return true
	return false


## Cada rueda de rodaje tiene un eslabón justo debajo, a su radio de cinta.
func _belt_hugs_wheels(v: TrackedVehicle) -> bool:
	for i in v.road_wheels.size():
		var belt := v.belts[v.road_track[i]]
		var center := v.road_wheel_center(i)
		center.x = belt.track_x
		var expected := v.rig.belt_radius(v.road_wheels[i].radius)
		var best := INF
		for p in belt.link_positions:
			if absf(p.z - center.z) < belt.pitch and p.y < center.y:
				best = minf(best, absf(p.distance_to(center) - expected))
		if best > 0.03:
			print("    rueda %s: la cinta pasa a %.3f m de su radio" % [v.road_wheels[i].node_name, best])
			return false
	return true


func _add_box(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	parent.add_child(body)


static func _min(values: PackedFloat32Array) -> float:
	var result := INF
	for value in values:
		result = minf(result, value)
	return result


static func _max(values: PackedFloat32Array) -> float:
	var result := -INF
	for value in values:
		result = maxf(result, value)
	return result

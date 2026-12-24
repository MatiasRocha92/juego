extends TestSuite

## JUG-216: colisión del casco y la torreta con la forma del modelo (las vainas resbalan del glacis y no
## quedan flotando sobre una caja invisible), la física del vehículo sin cambios, la torreta que sigue al
## casco, y la pantalla de humo del Bradley (salva de 8 granadas en abanico, recarga, humo de motor).
## JUG-219: las granadas son de fósforo blanco: pedazos que caen al suelo, arden y mantienen la cortina.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
const LOG_PATH: String = "res://logs/jug216/medidas_test_vehicle_hull_smoke.txt"
## Una vaina quieta no puede quedar más arriba que esto de lo que se ve debajo (m).
const MAX_GAP: float = 0.03

var _log: PackedStringArray = []


func run() -> void:
	await _test_hull_surface()
	await _test_cases_fall_off_glacis()
	await _test_turret_body_follows()
	await _test_physics_unchanged()
	await _test_smoke_salvo()
	await _test_smoke_needs_ammo_and_reloads()
	await _test_engine_smoke()
	await _test_smoke_wake()
	await _test_smoke_wake_drifts()
	_test_smoke_body_priority()
	await _test_smoke_push_records()
	await _test_lab_smoke_orders()
	var file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_log) + "\n")


# --- Casco y vainas ------------------------------------------------------------------------

## La superficie de choque de arriba coincide con la que se ve (rayos de arriba hacia abajo contra el
## vehículo y alturas de los triángulos del modelo), y es mucho más fiel que las cajas de antes.
func _test_hull_surface() -> void:
	TrackedVehicle.model_collision = true
	var world := _flat_world()
	var v := _flat_vehicle(world, Vector3.ZERO)
	await _frames(90)
	var shape := v.hull_shape
	check(shape != null and shape.hull_pieces.size() > 0 and shape.turret_pieces.size() > 0 and v.turret_body != null,
		"con modelo, la colisión sale de sus mallas: %d piezas de casco, %d de torreta (cuerpo aparte)" % [
			shape.hull_pieces.size() if shape != null else 0, shape.turret_pieces.size() if shape != null else 0])
	var reference := v.hull_shape
	var stats := _surface_error(v)
	check(stats.x < 0.01 and stats.y < 0.01, "la superficie de choque sigue la que se ve: mediana %.1f cm; sobra por encima más de 3 cm en el %.1f %% de %d puntos (bordes: se hunde más de 3 cm en el %.0f %%)" % [
		stats.x * 100.0, stats.y * 100.0, int(stats.z), stats_sink(v) * 100.0])
	world.queue_free()
	await _frames(3)
	# Antes (cajas del rig): la misma medida para comparar.
	TrackedVehicle.model_collision = false
	world = _flat_world()
	var old := _flat_vehicle(world, Vector3.ZERO)
	await _frames(90)
	var old_stats := _surface_error(old, reference)
	check(old_stats.y > 0.2, "las cajas de antes sobraban por encima más de 3 cm en el %.0f %% de los puntos (mediana %.1f cm)" % [old_stats.y * 100.0, old_stats.x * 100.0])
	_log.append("superficie de choque vs. la que se ve: piezas mediana %.1f cm, sobra > 3 cm en %.1f %% de los puntos; cajas de antes mediana %.1f cm, sobra > 3 cm en %.0f %%" % [
		stats.x * 100.0, stats.y * 100.0, old_stats.x * 100.0, old_stats.y * 100.0])
	TrackedVehicle.model_collision = true
	world.queue_free()
	await _frames(3)


## Ráfaga larga: las vainas que caen en el glacis resbalan y terminan en el suelo; ninguna queda quieta
## sobre una pendiente del casco ni más de 3 cm por encima de lo que se ve debajo.
func _test_cases_fall_off_glacis() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(60)
	v.aim_angles(0.0, 4.0)
	await _frames(60)
	v.gun.set_fire_mode(2)
	v.set_trigger(true)
	# Cada vaina en vuelo recibe un número al aparecer (los cuerpos se reciclan).
	var touched := {}
	var serial_of := {}
	var serial := 0
	var turret_front := v.rig.turret_pivot.z - 1.0
	for i in 60 * 12:
		await tree.physics_frame
		var now := {}
		for body in lab.cases.active_bodies():
			var id := body.get_instance_id()
			if not serial_of.has(id):
				serial += 1
				serial_of[id] = serial
			now[id] = serial_of[id]
			var local := v.global_transform.affine_inverse() * body.global_position
			if local.z < turret_front and absf(local.x) < 1.4 and local.y > 1.0:
				var surface := _surface_at(v.hull_shape.hull_faces, local)
				if surface > -INF and local.y - surface < 0.06 and _slope_at(v.hull_shape.hull_faces, local) > 10.0:
					touched[serial_of[id]] = true
		serial_of = now
	v.set_trigger(false)
	var waited := 0
	while lab.cases.active_count() > 0 and waited < 600:
		await tree.physics_frame
		waited += 1
	var shots := v.gun.shots_fired
	var worst := 0.0
	var on_slope := 0
	var floating := 0
	for t in lab.cases.ground_transforms():
		var gap := _case_bottom(t) - VehicleLab.ground_height(t.origin.x, t.origin.z)
		worst = maxf(worst, gap)
		if gap > MAX_GAP:
			floating += 1
	var riders := lab.cases.rider_transforms()
	var carriers := lab.cases.rider_carriers()
	for r in riders.size():
		var turret := carriers[r] != v
		var frame := v.turret_body.global_transform if turret else v.global_transform
		var faces := v.hull_shape.turret_faces if turret else v.hull_shape.hull_faces
		var local := frame.affine_inverse() * riders[r]
		var surface := _surface_at(faces, local.origin + Vector3.UP * 0.05)
		var gap := _case_bottom(local) - surface
		worst = maxf(worst, gap)
		if gap > MAX_GAP:
			floating += 1
		if _slope_at(faces, local.origin + Vector3.UP * 0.05) > 12.0:
			on_slope += 1
	check(shots >= 38 and lab.cases.active_count() == 0, "ráfaga de 12 s a 200/min: %d disparos, todas las vainas quietas" % shots)
	check(touched.size() >= 5, "varias vainas caen en el glacis inclinado (%d)" % touched.size())
	check(on_slope == 0, "ninguna queda quieta en una pendiente del casco (%d de %d encima)" % [on_slope, riders.size()])
	check(floating == 0, "ninguna queda flotando: la más alta está a %.1f cm de lo que tiene debajo (suelo %d, encima %d)" % [
		worst * 100.0, lab.cases.ground_count(), riders.size()])
	_log.append("ráfaga 12 s: %d disparos, %d vainas tocaron el glacis, %d en el suelo, %d encima (0 en pendiente), mayor separación %.1f cm" % [
		shots, touched.size(), lab.cases.ground_count(), riders.size(), worst * 100.0])
	await _close(lab)


## La forma de la torreta va con el casco y con su giro (andando y girando), y una vaina sobre el techo
## de la torreta viaja con ella al girar.
func _test_turret_body_follows() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(60)
	# Andar en curva y girar la torreta: error de la forma respecto del modelo, después de cada paso.
	v.aim_angles(90.0, 0.0)
	v.set_drive(0.5, 0.4)
	var worst_m := 0.0
	var worst_deg := 0.0
	for i in 240:
		await tree.physics_frame
		var expected := v.global_transform * Transform3D(Basis(Vector3.UP, v.state.turret_yaw), v.rig.turret_pivot)
		var actual: Transform3D = PhysicsServer3D.body_get_state(v.turret_body.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM)
		worst_m = maxf(worst_m, (actual * Vector3(0.0, 0.0, -1.2)).distance_to(expected * Vector3(0.0, 0.0, -1.2)))
		worst_deg = maxf(worst_deg, rad_to_deg((actual.basis.inverse() * expected.basis).get_rotation_quaternion().get_angle()))
	check(worst_m < 0.03 and worst_deg < 0.5, "la forma de la torreta sigue al casco y al giro, andando en curva (error máx. %.1f cm, %.2f°)" % [worst_m * 100.0, worst_deg])
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	v.aim_angles(0.0, 0.0)
	await _frames(240)
	# Una vaina sobre el techo plano de la torreta, a la derecha de la escotilla.
	var roof := v.turret_body.global_transform * Vector3(0.3, 0.0, 0.3)
	var surface := _surface_at(v.hull_shape.turret_faces, Vector3(0.3, 5.0, 0.3))
	roof.y = v.turret_body.global_position.y + surface + 0.2
	lab.cases.eject(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, PI * 0.5), roof), Vector3.ZERO, Vector3.ZERO)
	var waited := 0
	while lab.cases.active_count() > 0 and waited < 400:
		await tree.physics_frame
		waited += 1
	var carriers := lab.cases.rider_carriers()
	var on_turret := carriers.size() == 1 and carriers[0] == v.turret_body
	check(on_turret, "la vaina queda quieta sobre la torreta (sobre su forma: %s)" % ("sí" if on_turret else "no, %d encima, %d en el suelo" % [carriers.size(), lab.cases.ground_count()]))
	# La torreta gira 90° (a su velocidad): la vaina viaja con ella, apoyada.
	v.aim_angles(90.0, 0.0)
	await _frames(180)
	var riders := lab.cases.rider_transforms()
	var gap := INF
	var still_on := not riders.is_empty() and lab.cases.rider_carriers()[0] == v.turret_body
	if still_on:
		var local := v.turret_body.global_transform.affine_inverse() * riders[0]
		gap = _case_bottom(local) - _surface_at(v.hull_shape.turret_faces, local.origin + Vector3.UP * 0.05)
	check(still_on and absf(gap) < MAX_GAP and absf(rad_to_deg(v.state.turret_yaw) - 90.0) < 1.0,
		"con la torreta girada 90° la vaina sigue encima de ella, apoyada (%.1f cm)" % (gap * 100.0))
	_log.append("torreta: error de la forma andando y girando %.1f cm / %.2f°; vaina sobre la torreta a %.1f cm de su techo tras girar 90°" % [worst_m * 100.0, worst_deg, gap * 100.0])
	v.set_brake(false)
	await _close(lab)


## Las cajas y las piezas dan el mismo vehículo en el suelo (la colisión del casco no lo sostiene) y la
## misma marcha.
func _test_physics_unchanged() -> void:
	var results: Array[Vector4] = []
	for model in [false, true]:
		TrackedVehicle.model_collision = model
		var world := _flat_world()
		var v := _flat_vehicle(world, Vector3.ZERO)
		await _frames(180)
		var rest := v.global_position.y
		var pitch := v.pitch_degrees()
		v.set_drive(1.0, 0.0)
		await _frames(300)
		v.set_drive(0.6, 1.0)
		await _frames(240)
		var travelled := Vector2(v.global_position.x, v.global_position.z).length()
		results.append(Vector4(rest, pitch, travelled, rad_to_deg(v.global_rotation.y)))
		world.queue_free()
		await _frames(3)
	TrackedVehicle.model_collision = true
	var a := results[0]
	var b := results[1]
	check(absf(a.x - b.x) < 0.002 and absf(a.y - b.y) < 0.05, "en reposo, igual con cajas y con piezas (altura %.4f / %.4f m, cabeceo %.2f / %.2f°)" % [a.x, b.x, a.y, b.y])
	check(absf(a.z - b.z) < 0.5 and absf(angle_difference(deg_to_rad(a.w), deg_to_rad(b.w))) < deg_to_rad(2.0),
		"la misma marcha y la misma curva (%.2f / %.2f m, rumbo %.1f / %.1f°)" % [a.z, b.z, a.w, b.w])
	_log.append("física con cajas / piezas: altura %.4f / %.4f m, cabeceo %.2f / %.2f°, recorrido %.2f / %.2f m, rumbo %.1f / %.1f°" % [a.x, b.x, a.y, b.y, a.z, b.z, a.w, b.w])


# --- Humo ----------------------------------------------------------------------------------

## Una salva: 8 granadas desde las bocas de los tubos, estallan a ~30 m en abanico frente a la torreta,
## 8 nubes que forman una cortina ancha que corta la vista a su través y no fuera de ella.
func _test_smoke_salvo() -> void:
	var world := _flat_world()
	var clock := SimulationClock.new()
	world.add_child(clock)
	var smoke := SmokeService.new()
	world.add_child(smoke)
	smoke.setup(clock)
	var v := _flat_vehicle(world, Vector3.ZERO)
	v.set_smoke_services(smoke)
	await _frames(60)
	var fired := [0]
	v.smoke_fired.connect(func(count: int) -> void: fired[0] = count)
	var launcher := v.smoke_launcher
	check(launcher != null and launcher.tubes.size() == 8 and v.rig.smoke_tubes.size() == 8, "el Bradley tiene 2 lanzadores de 4 tubos (del rig)")
	var origins := PackedVector3Array()
	for i in launcher.tubes.size():
		origins.append(launcher.tube_transform(i).origin)
	check(v.fire_smoke_grenades() and fired[0] == 8 and launcher.ready_count() == 0, "la salva sale con las 8 granadas (señal smoke_fired: %d)" % fired[0])
	await _frames(150)
	var ring := v.global_transform * v.rig.turret_pivot
	var forward := -v.global_transform.basis.z
	var distances := PackedFloat32Array()
	var heights := PackedFloat32Array()
	var angles := PackedFloat32Array()
	for p in launcher.burst_points:
		var flat := Vector3(p.x - ring.x, 0.0, p.z - ring.z)
		distances.append(flat.length())
		heights.append(p.y)
		angles.append(rad_to_deg(forward.signed_angle_to(flat, Vector3.UP)))
	angles.sort()
	var spacing_ok := angles.size() == 8
	for i in range(1, angles.size()):
		spacing_ok = spacing_ok and absf(angles[i] - angles[i - 1] - 90.0 / 7.0) < 3.0
	var width := 0.0
	for p in launcher.burst_points:
		for q in launcher.burst_points:
			width = maxf(width, p.distance_to(q))
	check(launcher.bursts == 8 and smoke.cloud_count == 8 + launcher.wp_focuses, "estallan las 8 y dejan 8 nubes en el aire más una por foco de fósforo (%d, %d, focos %d)" % [launcher.bursts, smoke.cloud_count, launcher.wp_focuses])
	check(_min(distances) > 26.0 and _max(distances) < 34.0, "estallan a ~30 m de la torreta (%.1f–%.1f m)" % [_min(distances), _max(distances)])
	check(_min(heights) > 2.0 and _max(heights) < 9.0, "en el aire, a %.1f–%.1f m del suelo" % [_min(heights), _max(heights)])
	check(spacing_ok and angles[0] < -40.0 and angles[7] > 40.0, "en abanico de %.0f° a %.0f°, cada ~12,9° (%s)" % [angles[0], angles[angles.size() - 1], angles])
	check(width > 40.0, "la cortina mide %.0f m de punta a punta" % width)
	# Espesa a los 3 s del estallido: tapa la vista a través de toda la cortina.
	await _frames(120)
	var eye := v.global_transform * Vector3(0.0, 2.6, -1.0)
	var blocked := 0
	var tried := 0
	for deg in range(-50, 51, 10):
		var direction := Basis(Vector3.UP, deg_to_rad(float(deg))) * forward
		tried += 1
		if smoke.blocks(eye, eye + direction * 150.0 + Vector3.UP * 1.0):
			blocked += 1
	var behind := smoke.blocks(eye, eye - forward * 150.0)
	var beside := smoke.blocks(eye, eye + Basis(Vector3.UP, deg_to_rad(80.0)) * forward * 150.0)
	check(blocked == tried and not behind and not beside, "corta la vista hacia adelante en todo el abanico (%d de %d de −50° a 50°), no hacia atrás ni a 80°" % [blocked, tried])
	# Afuera, mirando desde 150 m hacia el vehículo: no se lo ve.
	var enemy := v.global_position + forward * 150.0 + Vector3.UP * 2.0
	check(smoke.blocks(enemy, v.global_position + Vector3.UP * 1.5), "desde 150 m adelante no se ve al vehículo")
	# JUG-219: fósforo blanco. A los ~6 s del estallido todos los pedazos están en el suelo, ardiendo.
	await _frames(180)
	var definition := launcher.definition
	var thrown := launcher.wp_pieces_thrown
	var focuses := launcher.wp_focuses
	check(definition.white_phosphorus and thrown == 8 * definition.wp_pieces and launcher.wp_positions.is_empty()
			and launcher.wp_pieces_landed == thrown and launcher.fire_left.size() == thrown,
		"fósforo blanco: %d pedazos (%d por granada), en vuelo %d, en el suelo %d, ardiendo %d" % [
		thrown, definition.wp_pieces, launcher.wp_positions.size(), launcher.wp_pieces_landed, launcher.fire_left.size()])
	var ground_ok := true
	var spread := 0.0
	for p in launcher.fire_positions:
		ground_ok = ground_ok and absf(p.y) < 0.3
		spread = maxf(spread, Vector2(p.x - ring.x, p.z - ring.z).length())
	check(ground_ok and spread < 60.0 and focuses >= 6 and focuses <= thrown,
		"los pedazos quedan en el suelo (a menos de 0,3 m: %s), hasta %.0f m del vehículo, en %d focos (una nube cada uno)" % [
		ground_ok, spread, focuses])
	# JUG-221: a los ~12 s del estallido la bocanada del aire se está yendo (15 s espesa) y la cortina la
	# mantienen los pedazos que todavía arden (6–18 s cada uno). Antes (30–80 s) se miraba a los 30 s.
	await _frames(60 * 6)
	var blocked_12 := 0
	for deg in range(-50, 51, 10):
		var direction := Basis(Vector3.UP, deg_to_rad(float(deg))) * forward
		if smoke.blocks(eye, eye + direction * 150.0 + Vector3.UP * 1.0):
			blocked_12 += 1
	var burning_12 := launcher.fire_left.size()
	check(blocked_12 >= tried - 1 and burning_12 > 0,
		"a los ~12 s los pedazos que arden en el suelo siguen cortando la vista (%d de %d rumbos; %d ardiendo)" % [
		blocked_12, tried, burning_12])
	# A los ~35 s del estallido ya se apagaron todos y la cortina se fue (antes duraba ~96 s).
	await _frames(60 * 23)
	check(launcher.fire_left.is_empty() and launcher.focus_left.is_empty() and not smoke.blocks(eye, eye + forward * 150.0),
		"a los ~35 s se apagaron todos los pedazos (%d ardiendo) y la cortina se fue" % launcher.fire_left.size())
	_log.append("salva: estallidos a %.1f–%.1f m de la torreta, %.1f–%.1f m de alto, de %.0f° a %.0f°, cortina de %.0f m; tapa %d/%d rumbos; fósforo: %d pedazos en %d focos, tapa a los ~12 s %d/%d" % [
		_min(distances), _max(distances), _min(heights), _max(heights), angles[0], angles[7], width, blocked, tried,
		thrown, focuses, blocked_12, tried])
	world.queue_free()
	await _frames(3)


## Sin tubos cargados no sale; recarga desde la reserva en el tiempo de la ficha; la salva sigue a la
## torreta; sin reserva no recarga más.
func _test_smoke_needs_ammo_and_reloads() -> void:
	var world := _flat_world()
	var clock := SimulationClock.new()
	world.add_child(clock)
	var smoke := SmokeService.new()
	world.add_child(smoke)
	smoke.setup(clock)
	var v := _flat_vehicle(world, Vector3.ZERO)
	v.set_smoke_services(smoke)
	await _frames(30)
	var launcher := v.smoke_launcher
	check(v.fire_smoke_grenades(-1) and launcher.ready_count() == 4, "una salva de un solo lado usa 4 tubos")
	check(launcher.is_reloading(), "y la tripulación empieza a recargar")
	check(v.fire_smoke_grenades(1) and launcher.ready_count() == 0, "el otro lado sale después")
	check(not v.fire_smoke_grenades(), "sin tubos cargados la salva no sale")
	var reload := launcher.definition.reload_seconds
	await _frames(roundi(reload * 60.0) - 30)
	check(launcher.ready_count() == 0, "a %.0f s todavía no terminó de recargar" % (reload - 0.5))
	await _frames(60)
	check(launcher.ready_count() == 8 and launcher.reserve == 0, "a los %.0f s están los 8 tubos cargados y la reserva vacía (%d, %d)" % [reload, launcher.ready_count(), launcher.reserve])
	# Con la torreta girada 90° a la izquierda la cortina sale hacia la izquierda.
	v.aim_angles(90.0, 0.0)
	await _frames(150)
	var before := launcher.burst_points.size()
	check(v.fire_smoke_grenades(), "vuelve a disparar")
	await _frames(150)
	var center := Vector3.ZERO
	for k in range(before, launcher.burst_points.size()):
		center += launcher.burst_points[k]
	center /= maxf(launcher.burst_points.size() - before, 1)
	var left := -v.global_transform.basis.x
	var flat := Vector3(center.x - v.global_position.x, 0.0, center.z - v.global_position.z)
	check(rad_to_deg(flat.angle_to(left)) < 10.0, "con la torreta a 90° la cortina queda a la izquierda (desvío %.1f°)" % rad_to_deg(flat.angle_to(left)))
	await _frames(roundi(reload * 60.0) + 30)
	check(launcher.ready_count() == 0 and not launcher.is_reloading() and not v.fire_smoke_grenades(),
		"sin reserva no recarga más ni dispara")
	world.queue_free()
	await _frames(3)


## Humo de motor: nubes por el escape mientras anda; tope de uso; sin lanzador ni humo, false.
func _test_engine_smoke() -> void:
	var world := _flat_world()
	var clock := SimulationClock.new()
	world.add_child(clock)
	var smoke := SmokeService.new()
	world.add_child(smoke)
	smoke.setup(clock)
	var v := _flat_vehicle(world, Vector3.ZERO)
	v.set_smoke_services(smoke)
	await _frames(30)
	var launcher := v.smoke_launcher
	var short := launcher.definition.duplicate() as VehicleSmokeLauncherDefinition
	short.engine_smoke_max_seconds = 6.0
	launcher.definition = short
	check(v.set_engine_smoke(true) and launcher.engine_smoke_on, "prende el humo de motor")
	v.set_drive(0.5, 0.0)
	await _frames(240)
	var clouds := launcher.engine_clouds
	check(clouds >= 4 and clouds <= 5 and smoke.cloud_count == clouds, "suelta una nube por segundo mientras anda (%d en 4 s)" % clouds)
	var behind := v.global_position + v.global_transform.basis.z * 30.0 + Vector3.UP * 1.5
	await _frames(150)
	check(not launcher.engine_smoke_on and launcher.engine_smoke_left() == 0.0 and not v.set_engine_smoke(true),
		"se apaga solo al llegar al tope de uso (%.0f s) y no vuelve a prender" % short.engine_smoke_max_seconds)
	await _frames(180)
	var ahead := v.global_position - v.global_transform.basis.z * 5.0 + Vector3.UP * 1.5
	check(smoke.blocks(ahead, behind), "la estela de humo tapa la vista a lo largo del camino recorrido")
	_log.append("humo de motor: %d nubes en 4 s; se apaga al tope" % clouds)
	world.queue_free()
	await _frames(3)
	# Un vehículo sin lanzador (ficha provisional sin humo): los comandos devuelven false.
	var plain := BRADLEY.duplicate() as VehicleDefinition
	plain.smoke_launcher = null
	plain.model_path = ""
	plain.rig_path = ""
	world = _flat_world()
	var bare := TrackedVehicle.create(plain, "BARE")
	world.add_child(bare)
	bare.place_on_ground(Vector3.ZERO)
	await _frames(5)
	check(not bare.fire_smoke_grenades() and not bare.set_engine_smoke(true), "sin lanzador, la salva y el humo de motor devuelven false")
	world.queue_free()
	await _frames(3)


## JUG-222: el vehículo que cruza humo espeso abre por unos segundos un hueco a lo largo de su camino (lo que
## tapa la vista baja a la mitad ahí); al costado sigue tapando, y al rato el hueco se cierra.
func _test_smoke_wake() -> void:
	var world := _flat_world()
	var clock := SimulationClock.new()
	world.add_child(clock)
	var smoke := SmokeService.new()
	world.add_child(smoke)
	smoke.setup(clock)
	var v := _flat_vehicle(world, Vector3.ZERO)
	v.set_smoke_services(smoke)
	await _frames(30)
	# Nube quieta de 5 m de hondo a lo largo del camino (espesor 5 > 3: tapa), 20 m adelante.
	var forward := -v.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var center := v.global_position + forward * 20.0
	center.y = 0.0
	smoke.add_cloud(center, 60.0, Vector3(14.0, 4.0, 5.0), atan2(-forward.x, -forward.z), 0.01, 2.0, false, false)
	var along_from := center - forward * 8.0 + Vector3.UP * 1.5
	var along_to := center + forward * 8.0 + Vector3.UP * 1.5
	var side := forward.cross(Vector3.UP).normalized() * 5.5
	await _frames(5)
	var before := smoke.blocks(along_from, along_to)
	v.set_drive(1.0, 0.0)
	var guard := 0
	while (v.global_position - center).dot(forward) < 4.0 and guard < 60 * 20:
		guard += 1
		await _frames(1)
	var speed := v.linear_velocity.length()
	var wakes := smoke.wake_count()
	var open_path := not smoke.blocks(along_from, along_to)
	var side_blocked := smoke.blocks(along_from + side, along_to + side)
	check(before and speed >= SmokeService.WAKE_MIN_SPEED and wakes > 0 and open_path and side_blocked,
		"al cruzar la nube a %.1f m/s abre un hueco en su camino (%d huecos; tapaba antes: %s, tapa ahora: %s; a 5,5 m al costado tapa: %s)" % [
		speed, wakes, before, not open_path, side_blocked])
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	await _frames(roundi((SmokeService.WAKE_SECONDS + 0.5) * 60.0))
	check(smoke.wake_count() == 0 and smoke.blocks(along_from, along_to),
		"a los %.0f s el hueco se cerró y la nube vuelve a tapar en el camino" % (SmokeService.WAKE_SECONDS + 0.5))
	_log.append("estela en el humo: %.1f m/s, %d huecos" % [speed, wakes])
	world.queue_free()
	await _frames(3)


## JUG-223: con viento, el hueco viaja con la nube (corrido igual que la caja de humo).
func _test_smoke_wake_drifts() -> void:
	var world := _flat_world()
	var clock := SimulationClock.new()
	world.add_child(clock)
	var smoke := SmokeService.new()
	world.add_child(smoke)
	smoke.setup(clock)
	smoke.drift = Vector3(3.0, 0.0, 0.0)
	var v := _flat_vehicle(world, Vector3.ZERO)
	v.set_smoke_services(smoke)
	await _frames(30)
	var center := v.global_position
	center.y = 0.0
	smoke.add_cloud(center, 60.0, Vector3(40.0, 4.0, 40.0), 0.0, 0.01, 2.0, false, false)
	await _frames(5)
	v.set_drive(1.0, 0.0)
	var guard := 0
	while smoke.wake_count() == 0 and guard < 60 * 10:
		guard += 1
		await _frames(1)
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	var wake_0 := smoke.wake_position(0) if smoke.wake_count() > 0 else Vector3.INF
	var cloud_0: Vector3 = smoke._clouds[0].transform.origin
	await _frames(60)
	var wake_1 := smoke.wake_position(0) if smoke.wake_count() > 0 else Vector3.INF
	var cloud_1: Vector3 = smoke._clouds[0].transform.origin
	var wake_moved := wake_1 - wake_0
	var cloud_moved := cloud_1 - cloud_0
	check(wake_moved.length() > 1.0 and wake_moved.normalized().dot(Vector3.RIGHT) > 0.9
		and wake_moved.distance_to(cloud_moved) < 0.05,
		"con viento el hueco se corre con la nube (hueco %.2f m, nube %.2f m en 1 s)" % [wake_moved.length(),
		cloud_moved.length()])
	world.queue_free()
	await _frames(3)


## JUG-223: con más de 32 cuerpos en un volumen entran primero los que se mueven (aunque estén lejos) y
## después los quietos más cercanos a la cámara.
func _test_smoke_body_priority() -> void:
	var found: Array[Array] = []
	for k in 35:
		found.append(SmokeVolumes._body_entry(Vector3(k + 1.0, 0.0, 0.0), Vector3(k + 1.0, 1.0, 0.0), 0.5,
			Vector3.ZERO, Vector3.ZERO))
	for k in 5:
		found.append(SmokeVolumes._body_entry(Vector3(100.0 + k, 0.0, 0.0), Vector3(100.0 + k, 1.0, 0.0), 0.5,
			Vector3(2.0, 0.0, 0.0), Vector3.ZERO))
	found.shuffle()
	var picked := SmokeVolumes.pick_bodies(found)
	var moving := 0
	var farthest_still := 0.0
	for entry in picked:
		var from: Vector3 = entry[1]
		if (entry[4] as Vector3).length() > 0.0:
			moving += 1
		else:
			farthest_still = maxf(farthest_still, from.x)
	check(picked.size() == SmokeFluid.MAX_BODIES and moving == 5 and is_equal_approx(farthest_still, 27.0),
		"de 40 cuerpos quedan %d: los 5 que se mueven (%d) y los quietos más cercanos (el más lejos a %.0f m)" % [
		picked.size(), moving, farthest_still])


## JUG-222: lo que el vehículo le manda al fluido (sin GPU: se miran los cuerpos y pedidos que quedan en cola).
## Andando dentro de un volumen activo, un cuerpo (cápsula a lo largo del casco) con su velocidad; quieto,
## también (JUG-223: velocidad 0, una pared).
## El disparo del cañón deja la onda de boca (hacia afuera y el chorro hacia adelante) varios cuadros; sin
## volumen que contenga la boca, nada. `push_bodies` apagado: nada.
func _test_smoke_push_records() -> void:
	var world := _flat_world()
	var volumes := SmokeVolumes.new()
	world.add_child(volumes)
	var fluid := SmokeFluid.new()
	volumes.add_child(fluid)
	volumes.volumes.append(fluid)
	var v := _flat_vehicle(world, Vector3.ZERO)
	await _frames(10)
	fluid.place(v.global_position)
	fluid.active = true
	v.set_smoke_services(SmokeService.new(), volumes)
	v.set_drive(1.0, 0.0)
	await _frames(90)
	volumes._process(1.0 / 60.0)
	var bodies := fluid.body_count()
	var body := fluid._bodies
	var velocity := Vector3(body[8], body[9], body[10]) if bodies > 0 else Vector3.INF
	var length_m := (Vector3(body[4], body[5], body[6]) - Vector3(body[0], body[1], body[2])).length() * SmokeFluid.CELL_M 		if bodies > 0 else 0.0
	# JUG-224: tres cápsulas (dos a lo largo del casco y la torreta); la boca del cañón queda afuera de todas.
	var capsules := SmokeVolumes.vehicle_capsules(v)
	var hull_axis := (capsules[0][1] as Vector3).distance_to(capsules[0][0])
	check(bodies == 3 and velocity.distance_to(v.linear_velocity) < 0.01 and absf(length_m - hull_axis) < 0.01,
		"andando a %.1f m/s dentro del volumen son %d cuerpos (casco: cápsulas de %.1f m de eje) con su velocidad" % [
		v.linear_velocity.length(), bodies, length_m])
	var muzzle_clear := INF
	for capsule in capsules:
		var a: Vector3 = capsule[0]
		var b: Vector3 = capsule[1]
		var t := clampf((v.muzzle_position() - a).dot(b - a) / maxf((b - a).length_squared(), 1e-6), 0.0, 1.0)
		muzzle_clear = minf(muzzle_clear, v.muzzle_position().distance_to(a.lerp(b, t)) - float(capsule[2]))
	var low := INF
	var high := -INF
	var wide := 0.0
	for capsule in capsules.slice(0, 2):
		var r: float = capsule[2]
		for end in [capsule[0], capsule[1]]:
			var local: Vector3 = v.global_transform.affine_inverse() * (end as Vector3)
			low = minf(low, local.y - r)
			high = maxf(high, local.y + r)
			wide = maxf(wide, absf(local.x) + r)
	check(muzzle_clear > 0.1 and high < v.muzzle_position().y - v.global_position.y and wide * 2.0 >= v.definition.hull_width - 0.01,
		"JUG-224: la boca queda %.2f m afuera de las cápsulas; el casco va de %.2f a %.2f m de alto y %.1f m de ancho" % [
		muzzle_clear, low, high, wide * 2.0])
	v.set_drive(0.0, 0.0)
	v.set_brake(true)
	await _frames(240)
	volumes._process(1.0 / 60.0)
	body = fluid._bodies
	check(fluid.body_count() == 3 and Vector3(body[8], body[9], body[10]) == Vector3.ZERO,
		"JUG-223: quieto sigue siendo un obstáculo (%d cuerpos, velocidad 0)" % fluid.body_count())
	var muzzle := v.gun_frame() * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -v.rig.gun_length))
	v.gun.fired.emit(muzzle, -muzzle.basis.z)
	var blast_frames := 0
	for i in 60:
		fluid._pending.clear()
		volumes._process(1.0 / 60.0)
		if not fluid._pending.is_empty():
			blast_frames += 1
	var expected := ceili(SmokeVolumes.BLAST_SECONDS * 60.0)
	check(absi(blast_frames - expected) <= 1, "el disparo empuja el humo de la boca %d cuadros (~%.2f s)" % [
		blast_frames, SmokeVolumes.BLAST_SECONDS])
	var far := Transform3D(Basis.IDENTITY, v.global_position + Vector3(200.0, 0.0, 0.0))
	volumes.add_muzzle_blast(far, Vector3.FORWARD)
	SmokeVolumes.push_bodies = false
	v.gun.fired.emit(muzzle, -muzzle.basis.z)
	SmokeVolumes.push_bodies = true
	fluid._pending.clear()
	volumes._process(1.0 / 60.0)
	check(fluid._pending.is_empty(), "sin volumen que contenga la boca, o con el empuje apagado, no hay onda")
	world.queue_free()
	await _frames(3)


# --- Ayudas --------------------------------------------------------------------------------

var _last_sink: float = 0.0


func stats_sink(_v: TrackedVehicle) -> float:
	return _last_sink


## Error de la superficie de choque de arriba (rayos) respecto de la que se ve (triángulos del modelo)
## sobre el casco y la torreta: (mediana del error, parte de los puntos donde el choque queda más de 3 cm
## por encima —la vaina flotaría—, puntos). Guarda en `_last_sink` la parte donde queda más de 3 cm por
## debajo. `reference` da los triángulos si `v` no tiene.
func _surface_error(v: TrackedVehicle, reference: VehicleHullShape = null) -> Vector3:
	var shape := v.hull_shape if v.hull_shape != null else reference
	var faces := shape.hull_faces.duplicate()
	var ring := Transform3D(Basis(Vector3.UP, v.state.turret_yaw), v.rig.turret_pivot)
	for p in shape.turret_faces:
		faces.append(ring * p)
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	for i in 31:
		xs.append(lerpf(-1.45, 1.45, i / 30.0))
	for j in 61:
		zs.append(lerpf(-3.1, 3.1, j / 60.0))
	var visual := VehicleHullShape._heights(faces, xs, zs)
	var space := v.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER
	var errors := PackedFloat32Array()
	var above := 0
	var below := 0
	for i in xs.size():
		for j in zs.size():
			var h := visual[i * zs.size() + j]
			if h < 0.5:
				continue
			query.from = v.global_transform * Vector3(xs[i], 6.0, zs[j])
			query.to = v.global_transform * Vector3(xs[i], 0.3, zs[j])
			var hit := space.intersect_ray(query)
			var collision_y := (v.global_transform.affine_inverse() * (hit["position"] as Vector3)).y if not hit.is_empty() else 0.3
			errors.append(absf(collision_y - h))
			if collision_y - h > MAX_GAP:
				above += 1
			elif collision_y - h < -MAX_GAP:
				below += 1
	errors.sort()
	if errors.is_empty():
		return Vector3(INF, INF, 0.0)
	_last_sink = float(below) / errors.size()
	return Vector3(errors[errors.size() / 2], float(above) / errors.size(), errors.size())


## Altura de lo que se ve justo debajo de `local` (triángulos más altos en esa x, z que no pasen de `local.y`).
static func _surface_at(faces: PackedVector3Array, local: Vector3) -> float:
	var best := -INF
	for t in range(0, faces.size(), 3):
		var y := _triangle_height(faces[t], faces[t + 1], faces[t + 2], local.x, local.z)
		if y > best and y <= local.y:
			best = y
	return best


## Pendiente (grados) del triángulo visible justo debajo de `local`.
static func _slope_at(faces: PackedVector3Array, local: Vector3) -> float:
	var best := -INF
	var slope := 0.0
	for t in range(0, faces.size(), 3):
		var y := _triangle_height(faces[t], faces[t + 1], faces[t + 2], local.x, local.z)
		if y > best and y <= local.y:
			best = y
			var n := (faces[t + 1] - faces[t]).cross(faces[t + 2] - faces[t]).normalized()
			slope = rad_to_deg(acos(clampf(absf(n.y), 0.0, 1.0)))
	return slope


static func _triangle_height(a: Vector3, b: Vector3, c: Vector3, x: float, z: float) -> float:
	var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(den) < 1e-10:
		return -INF
	var w1 := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / den
	var w2 := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / den
	var w3 := 1.0 - w1 - w2
	if w1 < -1e-5 or w2 < -1e-5 or w3 < -1e-5:
		return -INF
	return w1 * a.y + w2 * b.y + w3 * c.y


## Punto más bajo de una vaina (cilindro a lo largo de su Z) con la transformación `t`.
func _case_bottom(t: Transform3D) -> float:
	var definition := BRADLEY.main_gun
	var axis := t.basis.z.normalized()
	var radius := definition.case_diameter * 0.5
	var half := definition.case_length * 0.5
	return t.origin.y - absf(axis.y) * half - sqrt(maxf(0.0, 1.0 - axis.y * axis.y)) * radius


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


func _flat_world() -> Node3D:
	var world := Node3D.new()
	tree.root.add_child(world)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600.0, 2.0, 600.0)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -1.0, 0.0)
	world.add_child(body)
	return world


func _flat_vehicle(world: Node3D, point: Vector3) -> TrackedVehicle:
	var v := TrackedVehicle.create(BRADLEY, "HULL")
	world.add_child(v)
	v.place_on_ground(point)
	return v


static func _min(values: PackedFloat32Array) -> float:
	var m := INF
	for x in values:
		m = minf(m, x)
	return m


static func _max(values: PackedFloat32Array) -> float:
	var m := -INF
	for x in values:
		m = maxf(m, x)
	return m


## Laboratorio: G y V (order_smoke / order_engine_smoke) usan el SmokeService del laboratorio.
func _test_lab_smoke_orders() -> void:
	var lab := (load(LAB_SCENE) as PackedScene).instantiate() as VehicleLab
	lab.manual_control = false
	lab.with_sound = false
	tree.root.add_child(lab)
	await _frames(30)
	var v := lab.vehicle
	check(v.smoke_launcher != null and v.smoke_launcher.smoke == lab.smoke, "el laboratorio le pasa su SmokeService al Bradley")
	var before := lab.smoke.cloud_count
	check(lab.order_smoke() == 1, "G: la salva sale (sin selección, el vehículo principal)")
	await _frames(150)
	check(lab.smoke.cloud_count >= before + 8, "la salva del laboratorio deja nubes en su SmokeService (%d → %d)" % [before, lab.smoke.cloud_count])
	check(lab.order_smoke() == 0, "G otra vez sin granadas listas: no sale")
	check(lab.order_engine_smoke() and v.smoke_launcher.engine_smoke_on, "V prende el humo de motor")
	check(not lab.order_engine_smoke() and not v.smoke_launcher.engine_smoke_on, "V otra vez lo apaga")
	lab.queue_free()
	await _frames(3)

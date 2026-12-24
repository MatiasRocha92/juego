extends TestSuite

## JUG-257: subir y bajar del Bradley. Desembarco en abanico en el orden del dibujo del usuario, de rodilla y mirando su
## sector; vigilancia que no es igual para todos; escolta detrás en dos filas escalonadas (sin pegarse); pasillo de
## atrás libre al retroceder; nadie delante del cañón; embarco en orden inverso con la rampa que se cierra; evacuación
## de emergencia lejos; el artillero herido sigue disparando (solo muerto se calla el arma).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const LOG_PATH: String = "res://logs/jug257/medidas_test_vehicle_dismount.txt"
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const RIFLE: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_rifle_ball.tres")

var _log: PackedStringArray = []


func run() -> void:
	await _test_dismount_and_escort()
	await _test_evacuation_far()
	await _test_gunner_wounded()
	await _test_under_fire()
	await _test_skirmish()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs/jug257"))
	var file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_log) + "\n")


func _open_lab(occupants: int) -> VehicleLab:
	var lab: VehicleLab = (load(LAB_SCENE) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	lab.crew_size = occupants
	tree.root.add_child(lab)
	await _frames(2)
	# El navmesh de los soldados se hornea en un hilo al abrir.
	var waited := 0
	while not lab.soldier_navigation_ready and waited < 300:
		await tree.physics_frame
		waited += 1
	check(lab.soldier_navigation_ready, "el laboratorio tiene mapa de caminos para los soldados")
	return lab


func _close(node: Node) -> void:
	node.queue_free()
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _min_separation(group: VehicleDismountGroup) -> float:
	var best := INF
	for i in group.members.size():
		for j in range(i + 1, group.members.size()):
			var a: Soldier = group.members[i]["soldier"]
			var b: Soldier = group.members[j]["soldier"]
			best = minf(best, GroundMath.flat(a.global_position - b.global_position).length())
	return best


## De rodilla (o reacomodándose un poco en su puesto, que es parte de la naturalidad).
func _crouched(group: VehicleDismountGroup) -> int:
	var n := 0
	for m in group.members:
		if (m["soldier"] as Soldier).posture.stance == Posture.Stance.CROUCHED or bool(m.get("fidgeting", false)):
			n += 1
	return n


func _test_dismount_and_escort() -> void:
	var lab := await _open_lab(11)
	var v := lab.vehicle
	var crew := v.crew
	var group := crew.dismount_group
	await _frames(60)
	var inside_before := crew.count()
	var expected := crew.dismount()
	check(expected == 8, "salen los 8 pasajeros (%d)" % expected)
	await _frames(10)
	check(v.drive_locked, "mientras bajan el vehículo no se mueve")
	var frames := 0
	while (crew.is_dismounting() or group.count() < expected) and frames < 60 * 20:
		await tree.physics_frame
		frames += 1
	var out_seconds := frames / 60.0
	check(group.count() == expected and out_seconds < 14.0, "afuera en %.1f s (rampa incluida)" % out_seconds)
	check(crew.count() == inside_before - expected and crew.is_capable("driver") and crew.is_capable("gunner"),
		"la tripulación se queda adentro (%d adentro)" % crew.count())
	# Orden de salida = orden del abanico, espaciados.
	var times: Array[float] = []
	for m in group.members:
		times.append(float(group.start_times.get((m["soldier"] as Soldier).entity_id, -1.0)))
	var ordered := true
	var min_gap := INF
	for i in range(1, times.size()):
		ordered = ordered and times[i] > times[i - 1]
		min_gap = minf(min_gap, times[i] - times[i - 1])
	check(ordered and min_gap >= 0.75, "salen de a uno en el orden del dibujo (al menos %.2f s entre cada uno)" % min_gap)
	await _frames(60 * 8)
	var worst := 0.0
	var worst_facing := 0.0
	for m in group.members:
		var s: Soldier = m["soldier"]
		var slot := int(m["slot"])
		worst = maxf(worst, GroundMath.flat(s.global_position - group.slot_point(slot)).length())
		var facing := GroundMath.flat(s.get_facing()).normalized()
		worst_facing = maxf(worst_facing, rad_to_deg(facing.angle_to(group.slot_facing(slot))))
	_log.append("desembarco: %d afuera en %.1f s; peor distancia al puesto %.2f m; peor mirada %.0f° del sector; de rodilla %d; separación mínima %.1f m" % [
		group.count(), out_seconds, worst, worst_facing, _crouched(group), _min_separation(group)])
	check(worst < 1.8, "cada uno en su puesto del abanico (peor a %.2f m)" % worst)
	check(worst_facing < 45.0, "mirando su sector (peor a %.0f°)" % worst_facing)
	check(_crouched(group) >= 7, "de rodilla (%d de 8)" % _crouched(group))
	check(_min_separation(group) >= 1.5, "sin pegarse (separación mínima %.1f m)" % _min_separation(group))
	# Naturalidad: miran distinto y no cambian todos a la vez.
	var yaws: Array[float] = []
	for m in group.members:
		yaws.append((m["soldier"] as Soldier).rotation.y)
	var changes: Array[int] = []
	changes.resize(group.members.size())
	changes.fill(-1)
	for f in 60 * 8:
		await tree.physics_frame
		for i in group.members.size():
			var y := (group.members[i]["soldier"] as Soldier).rotation.y
			if changes[i] < 0 and absf(angle_difference(y, yaws[i])) > deg_to_rad(3.0):
				changes[i] = f
	var moved := 0
	var distinct := {}
	for c in changes:
		if c >= 0:
			moved += 1
			distinct[c / 15] = true
	check(moved >= 6 and distinct.size() >= 4, "vigilan moviendo la mirada, cada uno a su tiempo (%d miraron, en %d momentos distintos)" % [moved, distinct.size()])
	# Escolta: el vehículo avanza; ellos detrás en dos filas.
	var forward := -v.global_transform.basis.z.normalized()
	var goal := v.global_position + forward * 45.0
	lab.drivers[v].move_to(goal)
	var top_speed := 0.0
	var min_sep := INF
	var bad_file := 0
	var too_close := 0
	var samples := 0
	var escort_starts := {}
	var arrived_at := -1
	for f in 60 * 75:
		await tree.physics_frame
		top_speed = maxf(top_speed, absf(v.forward_speed()))
		for m in group.members:
			var s: Soldier = m["soldier"]
			if not escort_starts.has(s.entity_id) and s.locomotion.is_moving:
				escort_starts[s.entity_id] = f
		if f > 60 * 12 and f % 30 == 0 and absf(v.forward_speed()) > 0.8:
			samples += 1
			min_sep = minf(min_sep, _min_separation(group))
			var inv := v.global_transform.affine_inverse()
			for m in group.members:
				var local := inv * (m["soldier"] as Soldier).global_position
				if local.z < v.rig.exit_point.z + 3.0:
					too_close += 1
				var file := int(m["file"])
				if (file == 0 and (local.x > -0.8 or local.x < -5.0)) or (file == 1 and (local.x < 0.8 or local.x > 5.0)):
					bad_file += 1
		if lab.drivers[v].status != VehicleDriver.Status.MOVING and f > 60 * 5:
			arrived_at = f
			break
	var start_frames: Array = escort_starts.values()
	start_frames.sort()
	var spread_start: int = (start_frames[-1] - start_frames[0]) if start_frames.size() > 1 else 0
	_log.append("escolta: tope %.1f m/s; %d muestras; fuera de su fila %d; a menos de 3 m de la popa %d; separación mínima %.1f m; arrancaron en %.2f s de diferencia" % [
		top_speed, samples, bad_file, too_close, min_sep, spread_start / 60.0])
	check(arrived_at > 0, "el vehículo llega (%.0f s) con la escolta detrás" % (arrived_at / 60.0))
	check(top_speed <= VehicleDismountGroup.ESCORT_SPEED + 0.3, "con escolta el vehículo va despacio (%.1f m/s)" % top_speed)
	check(samples >= 3 and bad_file <= samples, "van en dos filas, izquierda y derecha (%d fuera de lugar en %d muestras)" % [bad_file, samples])
	check(too_close == 0, "nadie pegado a la popa")
	check(min_sep >= 1.5, "sin pegarse entre ellos (mínimo %.1f m)" % min_sep)
	check(spread_start >= 12, "no arrancan todos a la vez (%.2f s entre el primero y el último)" % (spread_start / 60.0))
	await _frames(60 * 5)
	check(_crouched(group) >= 6, "parado el vehículo, de rodilla (%d)" % _crouched(group))
	# Marcha atrás: el pasillo de atrás queda libre.
	v.set_drive(-0.5, 0.0)
	await _frames(120)
	var inv2 := v.global_transform.affine_inverse()
	var half := 0.0
	for box in v.rig.hull_boxes:
		half = maxf(half, maxf(absf(box.position.x), absf(box.end.x)))
	var in_corridor := 0
	for m in group.members:
		var local := inv2 * (m["soldier"] as Soldier).global_position
		if absf(local.x) < half + 1.0 and local.z > 0.0 and local.z < v.rig.exit_point.z + 10.0:
			in_corridor += 1
	v.set_drive(0.0, 0.0)
	check(in_corridor == 0, "al retroceder nadie queda en el pasillo de atrás (%d)" % in_corridor)
	await _frames(60 * 4)
	# Cono del cañón: la torreta apunta atrás; se apartan.
	v.aim_angles(180.0, 0.0)
	await _frames(60 * 6)
	var axis := GroundMath.flat(-v.gun_frame().basis.z).normalized()
	var muzzle := v.muzzle_position()
	var in_cone := 0
	for m in group.members:
		var to := GroundMath.flat((m["soldier"] as Soldier).global_position - muzzle)
		if to.length() < 3.0 or (to.length() < 120.0 and rad_to_deg(to.normalized().angle_to(axis)) < 8.0):
			in_cone += 1
	check(in_cone == 0, "con la torreta hacia atrás nadie queda delante del cañón (%d)" % in_cone)
	v.aim_angles(0.0, 0.0)
	await _frames(60 * 3)
	# Embarco.
	var order: Array[String] = []
	for m in group.members:
		order.append((m["soldier"] as Soldier).entity_id)
	var boarding := crew.embark()
	check(boarding == 8, "suben los 8 (%d)" % boarding)
	frames = 0
	while group.count() > 0 and frames < 60 * 40:
		await tree.physics_frame
		frames += 1
	check(group.count() == 0 and crew.count() == inside_before, "todos adentro en %.1f s (%d ocupantes)" % [frames / 60.0, crew.count()])
	var board_times: Array = []
	for id in order:
		board_times.append(float(group.start_times.get("board:" + id, -1.0)))
	var reverse := true
	for i in range(1, board_times.size()):
		reverse = reverse and board_times[i] < board_times[i - 1]
	check(reverse, "suben en orden inverso: el último en salir primero, el jefe último")
	await _frames(60 * 4)
	check(v.ramp.is_closed() or v.ramp.state == VehicleRamp.State.RAISING, "y la rampa se cierra (%s)" % v.ramp.state_name())
	_log.append("embarco: %.1f s" % (frames / 60.0))
	await _close(lab)


func _test_evacuation_far() -> void:
	var lab := await _open_lab(7)
	var v := lab.vehicle
	await _frames(60)
	v.crew.evacuate(false)
	await _frames(60 * 22)
	var group := v.crew.dismount_group
	var nearest := INF
	for m in group.members:
		nearest = minf(nearest, GroundMath.flat((m["soldier"] as Soldier).global_position - v.global_position).length())
	_log.append("evacuación: %d afuera, el más cerca a %.1f m" % [group.count(), nearest])
	check(group.count() == 7, "salen todos, tripulación incluida (%d)" % group.count())
	check(nearest >= 30.0, "y se alejan al menos 30 m (el más cerca a %.1f m)" % nearest)
	await _close(lab)


func _test_gunner_wounded() -> void:
	var lab := await _open_lab(3)
	var v := lab.vehicle
	await _frames(30)
	var gunner := v.crew.occupant("gunner")
	var event := lab.damage.new_event("PRUEBA", gunner.entity_id, gunner.global_position, "bullet", 30.0, lab.clock.tick)
	event.hit_zone = "arm_l"
	lab.damage.apply(event)
	await _frames(4)
	check(gunner.health.state == HealthComponent.State.WOUNDED_MOBILE, "artillero herido (%s)" % HealthComponent.State.keys()[gunner.health.state])
	check(not v.gun_locked and v.gun_spread_factor == 1.0 and v.turret_speed_factor == 1.0, "herido sigue disparando igual de bien")
	var kill := lab.damage.new_event("PRUEBA", gunner.entity_id, gunner.global_position, "bullet", 5000.0, lab.clock.tick)
	kill.hit_zone = "head"
	lab.damage.apply(kill)
	await _frames(4)
	check(gunner.is_dead() and v.gun_locked, "muerto, el arma se calla (hasta que otro tome el puesto)")
	await _close(lab)


static func _hull(v: TrackedVehicle) -> AABB:
	var hull := AABB()
	var first := true
	for box in v.rig.hull_boxes:
		hull = box if first else hull.merge(box)
		first = false
	return hull


## Bajo fuego (tiro directo desde la izquierda): salen más seguido y se ponen a la sombra del casco, a la derecha, de
## rodilla mirando a la amenaza, sin reacomodarse; pasada la amenaza vuelven al abanico. Mide el costo por paso.
func _test_under_fire() -> void:
	var lab := await _open_lab(11)
	var v := lab.vehicle
	var crew := v.crew
	var group := crew.dismount_group
	await _frames(60)
	var xf := v.global_transform
	var inv := xf.affine_inverse()
	v.damage_model.resolve_hit(xf * Vector3(-1.8, 1.0, 0.0), xf.basis * Vector3.RIGHT, xf.basis * Vector3.LEFT, RIFLE, 150.0, "ENEMIGO")
	var threat_local := inv * group.threat_point
	check(group.under_fire() and threat_local.x < -100.0,
		"un tiro directo al vehículo es amenaza conocida, del lado del tiro (x %.0f m)" % threat_local.x)
	crew.dismount()
	var frames := 0
	while (crew.is_dismounting() or group.count() < 8) and frames < 60 * 20:
		await tree.physics_frame
		frames += 1
	var gaps_ok := true
	var max_gap := 0.0
	for i in range(1, group.members.size()):
		var a := float(group.start_times.get((group.members[i - 1]["soldier"] as Soldier).entity_id, -1.0))
		var b := float(group.start_times.get((group.members[i]["soldier"] as Soldier).entity_id, -1.0))
		max_gap = maxf(max_gap, b - a)
		gaps_ok = gaps_ok and b - a >= 0.45
	check(group.count() == 8 and gaps_ok and max_gap <= 0.9,
		"bajo fuego salen más seguido (hasta %.2f s entre cada uno; afuera en %.1f s)" % [max_gap, frames / 60.0])
	# Siguen los tiros (si no, la amenaza se olvida a los 20 s).
	var shoot := func() -> void:
		var at := v.global_transform
		v.damage_model.resolve_hit(at * Vector3(-1.8, 1.0, 0.0), at.basis * Vector3.RIGHT, at.basis * Vector3.LEFT, RIFLE, 150.0, "ENEMIGO")
	shoot.call()
	# Hasta que todos llegaron a su lugar (el último sale a los ~10 s y rodea las filas), y un poco más.
	var settle := 0
	while settle < 60 * 12:
		var all_posted := true
		for m in group.members:
			all_posted = all_posted and int(m["state"]) == VehicleDismountGroup.State.POSTED
		if all_posted:
			break
		await tree.physics_frame
		settle += 1
	check(settle < 60 * 12, "llegan todos a cubierto en %.1f s después de salir" % (settle / 60.0))
	await _frames(60 * 2)
	shoot.call()
	var hull := _hull(v)
	var cz := hull.get_center().z
	var hl := hull.size.z * 0.5
	var hw := hull.size.x * 0.5
	var lee := 0
	var low := 0
	var worst_facing := 0.0
	var far := 0.0
	for m in group.members:
		var s: Soldier = m["soldier"]
		var local := inv * s.global_position
		if local.x > hw and absf(local.z - cz) <= hl + 0.6:
			lee += 1
		far = maxf(far, local.x - hw)
		if s.posture.stance != Posture.Stance.STANDING:
			low += 1
		var to := GroundMath.flat(group.threat_point - s.global_position).normalized()
		worst_facing = maxf(worst_facing, rad_to_deg(GroundMath.flat(s.get_facing()).normalized().angle_to(to)))
	_log.append("bajo fuego: salida cada ≤ %.2f s; %d de 8 a la sombra del casco (el más lejos a %.1f m del costado); %d abajo; peor mirada %.0f°; separación mínima %.1f m" % [
		max_gap, lee, far, low, worst_facing, _min_separation(group)])
	check(lee == 8, "a la sombra del casco, del lado contrario al tiro (%d de 8; el más lejos a %.1f m)" % [lee, far])
	check(far <= VehicleDismountGroup.LEE_GAP + VehicleDismountGroup.LEE_ROW * 2.0 + 1.0, "pegados al casco (%.1f m)" % far)
	check(low == 8, "de rodilla o cuerpo a tierra (%d de 8)" % low)
	check(worst_facing <= 30.0, "miran hacia la amenaza (peor %.0f°)" % worst_facing)
	check(_min_separation(group) >= 1.6, "sin amontonarse (%.1f m)" % _min_separation(group))
	var before: Array[Vector3] = []
	for m in group.members:
		before.append((m["soldier"] as Soldier).global_position)
	await _frames(60 * 8)
	var moved := 0.0
	for i in group.members.size():
		moved = maxf(moved, GroundMath.flat((group.members[i]["soldier"] as Soldier).global_position - before[i]).length())
	check(moved < 0.4, "bajo fuego no se reacomodan (%.2f m)" % moved)
	# Pasada la amenaza (20 s sin novedades), vuelven al abanico.
	while group.under_fire():
		await tree.physics_frame
	await _frames(60 * 10)
	var worst := 0.0
	for m in group.members:
		worst = maxf(worst, GroundMath.flat((m["soldier"] as Soldier).global_position - group.slot_point(int(m["slot"]))).length())
	check(worst <= 1.2, "pasada la amenaza vuelven al abanico (peor %.2f m)" % worst)
	# Evacuación con amenaza al frente: corren hacia atrás, lejos del enemigo.
	group.report_threat(v.global_position - v.global_transform.basis.z * 150.0)
	v.crew.evacuate(false)
	await _frames(60 * 16)
	var toward_enemy := 0
	var to_enemy := GroundMath.flat(group.threat_point - v.global_position).normalized()
	for m in group.members:
		if String(m["role"]).begins_with("passenger_"):
			continue
		if GroundMath.flat((m["soldier"] as Soldier).global_position - v.global_position).dot(to_enemy) > 0.0:
			toward_enemy += 1
	check(toward_enemy == 0, "evacuando con el enemigo al frente, la tripulación corre lejos de él (%d hacia él)" % toward_enemy)
	var avg := float(group.step_usec_total) / maxf(1.0, float(group.step_count))
	_log.append("costo: %.0f µs de media por paso con 8 afuera (%d pasos)" % [avg, group.step_count])
	check(avg < 250.0, "costo por paso con una escuadra afuera: %.0f µs de media" % avg)
	await _close(lab)


## JUG-258: en la partida. El Bradley lleva tripulación (adentro: ni se seleccionan ni los ven); soldados seleccionados
## y clic derecho sobre el vehículo: suben; U con el vehículo seleccionado: bajan; recién bajados la IA no les da
## órdenes; bajo fuego van a una cubierta cerca; una orden del jugador los saca del grupo.
func _test_skirmish() -> void:
	var map := MapData.create(128, "jug258_subir")
	var spawn := map.add_spawn("A", Vector3(-20, 0, 0), 0.0, 4)
	map.add_spawn("B", Vector3(50, 0, 55), 0.0, 1)
	var facing := spawn.facing()
	var right := facing.cross(Vector3.UP)
	var bradley_at := Vector3(-20, 0, 0) - facing * MapLab.VEHICLE_SPAWN_BEHIND
	# Pared a la derecha del vehículo (cubierta del lado contrario a un tiro desde la izquierda).
	map.add_object("concrete_wall", bradley_at + right * 10.0, 0.0)
	map.add_object("concrete_wall", bradley_at + right * 10.0, 90.0)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var force := lab.vehicle_force
	if force == null or force.vehicles.is_empty():
		check(false, "la partida tiene un Bradley")
		h.lab.queue_free()
		await h.dispose()
		return
	var v := force.vehicles[0]
	var crew := v.crew
	var group := crew.dismount_group
	await h.wait_physics(60)
	var crew_ok := crew.count() == 3
	for role: String in crew.occupants:
		var c := crew.occupant(role)
		crew_ok = crew_ok and c.is_aboard() and not lab.player_units.has(c) and lab.units.has(c)
	check(crew_ok, "el Bradley de la partida lleva su tripulación adentro (%d), aparte de la infantería" % crew.count())
	lab.tactical_camera.center_on(v.global_position + Vector3(0.0, 0.0, -6.0))
	lab.tactical_camera.use_orthographic(70.0)
	await tree.process_frame
	await tree.process_frame
	h.drag(Vector2(4, 4), Vector2(LabHarness.VIEWPORT_SIZE) - Vector2(4, 4))
	await tree.process_frame
	var picked_aboard := 0
	for unit in lab.selection.selected_units():
		if unit.is_aboard():
			picked_aboard += 1
	check(picked_aboard == 0, "el rectángulo no selecciona a los de adentro (%d)" % picked_aboard)
	# Elegir la infantería y clic derecho sobre el vehículo.
	lab.selection.clear_selection()
	var riders: Array[Soldier] = []
	for unit in lab.player_units:
		if unit.is_capable():
			riders.append(unit)
	await tree.process_frame
	for unit in riders:
		lab.selection.select_at(h.screen_of(unit.get_center()), true)
	await tree.process_frame
	check(lab.selection.selected_units().size() == riders.size(), "elegidos los %d de infantería (%d)" % [riders.size(), lab.selection.selected_units().size()])
	h.click(h.screen_of(v.global_position + Vector3.UP * 0.6), false, MOUSE_BUTTON_RIGHT)
	await h.wait_physics(3)
	check(group.count() == riders.size() and group.is_boarding(), "clic derecho sobre el vehículo: van a subir (%d)" % group.count())
	var frames := 0
	while crew.count() < 3 + riders.size() and frames < 60 * 45:
		await tree.physics_frame
		frames += 1
	check(crew.count() == 3 + riders.size(), "suben todos por la rampa (%d adentro en %.0f s)" % [crew.count(), frames / 60.0])
	await h.wait_physics(3)
	var still_selected := 0
	for unit in lab.selection.selected_units():
		if unit.is_aboard():
			still_selected += 1
	check(still_selected == 0, "los que subieron salen de la selección")
	var ids := h.ids_of(riders)
	var result := lab.dispatcher.submit(h.command(Command.Kind.MOVE, ids, v.global_position + facing * 20.0))
	check(result.accepted_actor_ids.is_empty(), "adentro no aceptan órdenes (%s)" % str(result.rejected_actor_ids))
	var seen := false
	for enemy in lab.hostile_units:
		enemy.global_position = v.global_position + right * -12.0
		for target in lab.perception._candidates(enemy):
			seen = seen or target.is_aboard()
	check(not seen, "un enemigo al lado no ve a los de adentro")
	if not lab.hostile_units.is_empty():
		lab.hostile_units[0].global_position = Vector3(50, 0, 55)
	# U con el vehículo seleccionado: bajan.
	lab.selection.clear_selection()
	h.click(h.screen_of(v.global_position + Vector3.UP * 0.6))
	await h.wait_physics(2)
	h.key(KEY_U)
	frames = 0
	while (crew.is_dismounting() or group.count() < riders.size()) and frames < 60 * 25:
		await tree.physics_frame
		frames += 1
	check(group.count() == riders.size() and crew.count() == 3, "U: bajan los %d por la rampa (%.0f s)" % [group.count(), frames / 60.0])
	var auto := lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, Command.AUTONOMOUS_ISSUER_ID, "A",
		[riders[0].entity_id] as Array[String], riders[0].global_position + right * 5.0))
	check(auto.accepted_actor_ids.is_empty(), "recién bajados, la IA no les da órdenes (los conduce el grupo)")
	# Tiro desde la izquierda: a la sombra del casco y después a la pared de la derecha.
	var shoot := func() -> void:
		var at := v.global_transform
		v.damage_model.resolve_hit(at * Vector3(-1.8, 1.0, 0.0), at.basis * Vector3.RIGHT, at.basis * Vector3.LEFT, RIFLE, 150.0, "ENEMIGO")
	shoot.call()
	await h.wait_physics(60 * 8)
	shoot.call()
	await h.wait_physics(60 * 6)
	var in_cover := 0
	for m in group.members:
		var id: String = m.get("cover_id", "")
		if not id.is_empty() and lab.cover.holder_of(id) == (m["soldier"] as Soldier).entity_id \
				and GroundMath.flat(lab.cover.get_candidate(id).position - (m["soldier"] as Soldier).global_position).length() < 1.5:
			in_cover += 1
	_log.append("partida: %d suben, %d bajan; bajo fuego %d de %d en cubierta" % [riders.size(), group.count(), in_cover, group.count()])
	check(in_cover >= 1, "bajo fuego van a la cubierta libre más cercana (%d de %d en una pared)" % [in_cover, group.count()])
	# Una orden del jugador los saca del grupo y suelta la cubierta.
	var first: Soldier = group.members[0]["soldier"]
	var mine := lab.dispatcher.submit(h.command(Command.Kind.MOVE, [first.entity_id] as Array[String], first.global_position - right * 4.0))
	check(not mine.accepted_actor_ids.is_empty() and first.vehicle_group == null and lab.cover.held_by(first.entity_id) == null,
		"una orden del jugador lo saca del grupo y suelta la cubierta")
	h.lab.queue_free()
	await h.dispose()

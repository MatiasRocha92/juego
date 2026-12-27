extends TestSuite

## JUG-286 (D548): misil TOW del Bradley.
## - TW-01: la caja se levanta, sale un misil por el tubo tras el retardo, llega al vehículo blanco y lo daña.
## - TW-02: se niega (con motivo) cerca, tapado y mientras dispara.
## - TW-03: moverse baja la caja; con un misil en vuelo, lo pierde.
## - TW-04: vacío y quieto, recarga desde la reserva; moverse corta la recarga.
## - TW-05: en la partida, la orden del jugador (M y blanco) dispara, y un soldado propio en el rebufo la frena.
## - TW-07 (JUG-289): un tiro destruye: casi siempre estalla enseguida; si no, se enciende la munición y estalla después.
## - TW-08 (JUG-290): la torreta sigue al vehículo marcado, quieto o en marcha; tapado, espera; al destruirlo lo suelta.
## - TW-06 (JUG-287): contra un árbol, fuego, chispas y pedazos siguen la inercia del misil.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")


func run() -> void:
	await _lab_cases()
	await _play_cases()


func _lab_cases() -> void:
	var lab: VehicleLab = (load(LAB_SCENE) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	lab.crew_size = 0
	tree.root.add_child(lab)
	await _frames(3)
	var v := lab.vehicle
	var t := v.missile_launcher
	check(t != null and t.ready_count() == 2, "el Bradley tiene dos misiles listos")
	if t == null:
		lab.queue_free()
		return
	t.definition = t.definition.duplicate() as MissileDefinition
	t.definition.reload_seconds = 1.0
	var spots := _open_lane(lab, 110.0)
	v.place_on_ground(spots[0], _yaw(spots[0], spots[1]))
	var victim := lab.spawn_vehicle(spots[1], _yaw(spots[0], spots[1]) + PI * 0.5, "BLANCO")
	await _frames(60)
	# TW-02.
	check(not t.engage(v.global_position + Vector3(0, 0, -30)) and t.last_refusal.contains("cerca"), "TW-02: a 30 m se niega (%s)" % t.last_refusal)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(12, 12, 12)
	wall.add_child(shape)
	lab.add_child(wall)
	wall.global_position = spots[0].lerp(spots[1], 0.5)
	await _frames(2)
	check(not t.engage(victim.global_position + Vector3.UP, victim) and t.last_refusal.contains("tapa"), "TW-02: con un muro en medio se niega (%s)" % t.last_refusal)
	wall.queue_free()
	await _frames(2)
	# TW-01.
	var hits: Array[Dictionary] = []
	t.impacted.connect(func(result: Dictionary) -> void: hits.append(result))
	lab.select_vehicles([v] as Array[TrackedVehicle])
	check(lab.toggle_missile_aim(), "TW-01: M levanta la caja y pide el blanco")
	await _frames(20)
	check(t.raised > 0.0 and t.raised < 1.0, "TW-01: la caja sube de a poco (%.2f)" % t.raised)
	check(lab.order_missile(victim.global_position + Vector3.UP, victim), "TW-01: acepta el tiro (%s)" % t.last_refusal)
	check(not t.refusal_for(victim.global_position, victim).is_empty(), "TW-02: no acepta otro mientras dispara")
	var launched := -1
	for step in 1200:
		await tree.physics_frame
		if launched < 0 and t.missile != null:
			launched = step
			check(t.raised == 1.0 and t.ready_count() == 1, "TW-01: sale con la caja arriba y vacía un tubo")
			check(t.missile.position.distance_to(t.tube_frame(0).origin) < 3.0, "TW-01: sale del tubo")
		if not hits.is_empty():
			break
	check(launched > 90, "TW-01: sale después del retardo (%.1f s)" % (launched / 60.0))
	check(hits.size() == 1 and bool(hits[0].get("detonated", false)) and hits[0].has("outcome_name"), "TW-01: explota en el blindaje (%s)" % (hits[0] if not hits.is_empty() else "sin impacto"))
	if not hits.is_empty():
		check((hits[0]["detonation_point"] as Vector3).distance_to(victim.global_position) < 4.5, "TW-01: explota sobre el blanco")
	# TW-07: ese tiro ya lo destruyó (o le encendió la munición, y estalla en unos segundos).
	for step in 400:
		await tree.physics_frame
		if victim.damage_model.exploded:
			break
	check(victim.damage_model.exploded and victim.damage_model.is_destroyed(), "TW-07: un solo tiro termina en explosión (%s)" % hits[0].get("outcome_name", ""))
	await _kill_cases(victim, t.definition.armor)
	# TW-03.
	await _frames(30)
	check(t.state == VehicleMissileLauncher.State.READY, "TW-01: queda lista para otro (%s)" % t.status_text())
	t.definition.top_speed = 70.0
	check(t.engage(victim.global_position + Vector3.UP, victim), "TW-03: segundo tiro (%s)" % t.last_refusal)
	for step in 900:
		await tree.physics_frame
		if t.missile != null and t.missile.age > 0.3:
			break
	var flying := t.missile
	check(flying != null, "TW-03: el segundo está en vuelo")
	v.freeze = false
	v.sleeping = false
	v.linear_velocity = -v.global_transform.basis.z * 5.0
	await _frames(2)
	check(flying != null and not flying.attended and t.state == VehicleMissileLauncher.State.STOWED, "TW-03: al moverse pierde el misil y baja la caja")
	# TW-04.
	v.linear_velocity = Vector3.ZERO
	var began := false
	for step in 900:
		await tree.physics_frame
		began = began or t.state == VehicleMissileLauncher.State.RELOADING
		if t.ready_count() == 2:
			break
	check(began and t.ready_count() == 2 and t.reserve == t.definition.reserve - 2, "TW-04: recarga los dos (%s)" % t.status_text())
	t.loaded.assign([false, false])
	t.state = VehicleMissileLauncher.State.RELOADING
	t.raise()
	v.linear_velocity = -v.global_transform.basis.z * 5.0
	await _frames(2)
	check(t.state == VehicleMissileLauncher.State.STOWED and t.ready_count() == 0, "TW-04: moverse corta la recarga")
	await _follow_cases(lab, spots)
	lab.queue_free()
	await _frames(4)


func _follow_cases(lab: VehicleLab, spots: Array) -> void:
	var v := lab.vehicle
	var t := v.missile_launcher
	t.stow()
	t.loaded.assign([true, true])
	t.definition.top_speed = 300.0
	v.linear_velocity = Vector3.ZERO
	v.place_on_ground(spots[0], _yaw(spots[0], spots[1]) + 0.9)
	var victim: TrackedVehicle = lab.vehicles[1]
	victim.damage_model.dev_restore()
	var along: Vector3 = (spots[1] as Vector3 - spots[0] as Vector3).normalized()
	victim.place_on_ground(spots[1], _yaw(spots[0], spots[1]) + PI * 0.5)
	await _frames(60)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(12, 12, 12)
	wall.add_child(shape)
	lab.add_child(wall)
	wall.global_position = (spots[0] as Vector3).lerp(spots[1], 0.5)
	await _frames(2)
	# Tapado: se niega, pero la torreta lo sigue y no gasta el misil.
	lab.select_vehicles([v] as Array[TrackedVehicle])
	check(not lab.order_missile(victim.global_position + Vector3.UP, victim) and t.is_following(), "TW-08: tapado, se niega pero lo sigue")
	await _frames(240)
	check(_off(t, victim) < 1.5 and t.missile == null and t.ready_count() == 2, "TW-08: la torreta lo apunta sin tirar (%.2f°)" % _off(t, victim))
	wall.queue_free()
	await _frames(2)
	# En marcha: lo sigue y el misil le pega.
	victim.freeze = false
	victim.sleeping = false
	victim.set_drive(0.35, 0.0)
	var start := victim.global_position
	check(lab.order_missile(victim.global_position + Vector3.UP, victim), "TW-08: acepta el tiro contra el blanco en marcha (%s)" % t.last_refusal)
	var hits: Array[Dictionary] = []
	t.impacted.connect(func(result: Dictionary) -> void: hits.append(result))
	var worst := 0.0
	for step in 900:
		await tree.physics_frame
		if step > 120:
			worst = maxf(worst, _off(t, victim))
		if not hits.is_empty():
			break
	check(start.distance_to(victim.global_position) > 5.0 and worst < 2.0, "TW-08: sigue al blanco que se movió %.0f m (error máximo %.2f°)" % [start.distance_to(victim.global_position), worst])
	check(hits.size() == 1 and hits[0].get("region", "") != "", "TW-08: le pega en marcha (%s)" % (hits[0].get("outcome_name", "") if not hits.is_empty() else "sin impacto"))
	victim.set_drive(0.0, 0.0)
	for step in 300:
		await tree.physics_frame
		if not t.is_following():
			break
	check(victim.damage_model.is_destroyed() and not t.is_following(), "TW-08: destruido, lo suelta")
	# El que espera a que su vehículo pare, y las órdenes que lo sueltan.
	victim.damage_model.dev_restore()
	t.follow(victim)
	v.freeze = false
	v.sleeping = false
	v.linear_velocity = -v.global_transform.basis.z * 5.0
	await _frames(2)
	check(t.is_following() and t.state == VehicleMissileLauncher.State.STOWED, "TW-08: en marcha baja la caja y lo sigue apuntando")
	lab.gunners[v].fire_at(victim.global_position + along)
	check(not t.is_following(), "TW-08: una orden al cañón suelta el blanco")
	t.follow(victim)
	lab.gunners[v].cancel()
	check(not t.is_following(), "TW-08: parar suelta el blanco")
	# Tiro pedido y blanco que se tapa antes de salir: espera, no gasta el misil, y sale al destaparse.
	v.linear_velocity = Vector3.ZERO
	v.place_on_ground(spots[0], _yaw(spots[0], spots[1]))
	victim.place_on_ground(spots[1], _yaw(spots[0], spots[1]) + PI * 0.5)
	t.loaded.assign([true, true])
	t.state = VehicleMissileLauncher.State.READY
	await _frames(60)
	check(t.engage(victim.global_position + Vector3.UP, victim), "TW-08: acepta otro tiro (%s)" % t.last_refusal)
	var cover := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	(box.shape as BoxShape3D).size = Vector3(12, 12, 12)
	cover.add_child(box)
	lab.add_child(cover)
	cover.global_position = (spots[0] as Vector3).lerp(spots[1], 0.5)
	await _frames(900)
	check(t.state == VehicleMissileLauncher.State.AIMING and t.ready_count() == 2 and t.status_text().contains("tapa"), "TW-08: tapado, espera más que el límite de apuntado (%s)" % t.status_text())
	cover.queue_free()
	for step in 300:
		await tree.physics_frame
		if t.missile != null:
			break
	check(t.missile != null, "TW-08: destapado, sale solo")
	for step in 300:
		await tree.physics_frame
		if t.missile == null:
			break
	# Con el tiro pedido y el propio vehículo andando, espera a que pare; M dos veces cancela.
	victim.damage_model.dev_restore()
	await _frames(10)
	check(t.engage(victim.global_position + Vector3.UP, victim), "TW-08: tercer tiro (%s)" % t.last_refusal)
	for step in 240:
		v.linear_velocity = -v.global_transform.basis.z * 2.0
		await tree.physics_frame
	check(t.state == VehicleMissileLauncher.State.AIMING and t.missile == null and t.raised < 0.1, "TW-08: andando no tira y baja la caja (%s)" % t.status_text())
	lab.toggle_missile_aim()
	lab.toggle_missile_aim()
	check(t.state == VehicleMissileLauncher.State.STOWED and not t.is_following(), "TW-08: M dos veces cancela el tiro que esperaba")


## Grados entre la dirección de la torreta y el vehículo `target`.
func _off(t: VehicleMissileLauncher, target: TrackedVehicle) -> float:
	var frame := t.launcher_frame()
	var flat := frame.affine_inverse() * target.global_position
	return absf(rad_to_deg(atan2(-flat.x, -flat.z)))


func _kill_cases(victim: TrackedVehicle, tow: ArmorPenetration) -> void:
	var model := victim.damage_model
	var side := victim.global_transform.basis.x
	var ray := PhysicsRayQueryParameters3D.create(victim.global_position + side * 20.0 + Vector3.UP * 1.2, victim.global_position + Vector3.UP * 1.2,
		VehicleDamageModel.HIT_MASK)
	var hit := victim.get_world_3d().direct_space_state.intersect_ray(ray)
	var tally := {"explosion": 0, "cookoff": 0, "": 0}
	for k in 60:
		model.dev_restore()
		model.reseed(1000 + k)
		tally[model.resolve_ray_hit(hit, -side, tow, 60.0, "").get("kill", "")] += 1
	check(tally["explosion"] >= 35 and tally["cookoff"] >= 6 and tally[""] <= 3, "TW-07: la mayoría estalla y el resto enciende la munición %s" % tally)
	# Cada final, con sus tiempos.
	for kind: String in ["explosion", "cookoff"]:
		for k in 60:
			model.dev_restore()
			model.reseed(2000 + k)
			if model.resolve_ray_hit(hit, -side, tow, 60.0, "").get("kill", "") == kind:
				break
		var burned := -1.0
		var blew := -1.0
		for step in 420:
			await tree.physics_frame
			if burned < 0.0 and model.cookoff:
				burned = step / 60.0
			if model.exploded:
				blew = step / 60.0
				break
		if kind == "explosion":
			check(blew >= 0.0 and blew < 0.6 and burned < 0.0, "TW-07: estalla enseguida (%.2f s)" % blew)
		else:
			check(burned > 0.3 and burned < 1.0 and blew - burned > 2.0 and blew - burned < 5.0,
				"TW-07: salen los chorros a los %.1f s y estalla a los %.1f s" % [burned, blew])
	# Otras armas siguen igual: el RPG no lleva muerte asegurada.
	model.dev_restore()
	check(not model.resolve_ray_hit(hit, -side, ArmorPenetration.for_weapon("rpg7_pg7vl"), 60.0, "").has("kill"), "TW-07: el RPG no destruye por esta regla")
	model.dev_restore()


func _play_cases() -> void:
	var map := MapData.create(256, "tow")
	map.add_spawn("A", Vector3(0, 0, 90), 180.0, 4)
	map.add_object("tree_broad", Vector3(30, 0, -40), 0.0)
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var force := lab.vehicle_force
	var bradley := force.vehicles[0]
	var t := bradley.missile_launcher
	bradley.place_on_ground(lab.map.on_ground(Vector3(0, 0, 60)), 0.0)
	await h.wait_physics(40)
	lab.selection._apply([] as Array[Soldier], [bradley] as Array[TrackedVehicle])
	await h.wait_physics(2)
	h.key(KEY_M)
	await h.wait_physics(3)
	check(force.missile_aiming and t.state == VehicleMissileLauncher.State.READY, "TW-05: la tecla M levanta la caja")
	var goal := lab.map.on_ground(Vector3(4, 0, -60))
	var friend := lab.registry.soldiers()[0]
	for s in lab.registry.soldiers():
		if s.collision_layer != 0 and s.faction_id == bradley.missile_launcher.faction_id:
			friend = s
	friend.global_position = lab.map.on_ground(Vector3(-1, 0, 70))
	var refused: Array[String] = []
	t.refused.connect(func(reason: String) -> void: refused.append(reason))
	check(force.order_missile([bradley] as Array[TrackedVehicle], goal), "TW-05: acepta la orden sobre el suelo")
	for step in 700:
		friend.global_position = lab.map.on_ground(Vector3(-1, 0, 70))
		await tree.physics_frame
		if not refused.is_empty():
			break
	check(not refused.is_empty() and refused[0].contains("rebufo") and force.missiles.fired_count == 0, "TW-05: un soldado propio detrás frena el tiro (%s)" % ", ".join(refused))
	friend.global_position = lab.map.on_ground(Vector3(40, 0, 60))
	await h.wait_physics(5)
	check(force.order_missile([bradley] as Array[TrackedVehicle], goal), "TW-05: despejado, acepta de nuevo")
	for step in 900:
		await tree.physics_frame
		if not force.missiles.last_result.is_empty():
			break
	var where: Vector3 = force.missiles.last_result.get("detonation_point", Vector3.INF)
	check(where.distance_to(goal) < 2.0, "TW-05: explota en el punto marcado (a %.1f m)" % where.distance_to(goal))
	# TW-06 (JUG-287): contra un árbol, la explosión sigue de largo.
	var reports: Array[ExplosionService.ExplosionReport] = []
	lab.explosions.exploded.connect(func(r: ExplosionService.ExplosionReport) -> void: reports.append(r))
	force.missiles.last_result = {}
	var wood := lab.map.on_ground(Vector3(30, 0, -40)) + Vector3.UP * 1.5
	check(force.order_missile([bradley] as Array[TrackedVehicle], wood), "TW-06: tira contra el árbol (%s)" % t.last_refusal)
	for step in 1500:
		await tree.physics_frame
		if not force.missiles.last_result.is_empty():
			break
	check(bool(force.missiles.last_result.get("through", false)), "TW-06: reconoce que pegó en un árbol")
	check(reports.size() == 1 and reports[0].carry.length() > 50.0 and reports[0].carry.normalized().dot((wood - bradley.global_position).normalized()) > 0.98,
		"TW-06: la explosión lleva la velocidad del misil")
	var effect := lab.explosions.last_effect
	check(is_instance_valid(effect) and effect.burst != null and effect.jet_velocities.is_empty() and effect.streaks.count() > 250,
		"TW-06: fuego y chispas, sin los chorros de tierra de la artillería")
	var ahead := reports[0].carry.normalized() if not reports.is_empty() else Vector3.FORWARD
	var debris := force.missiles.last_debris
	await h.wait_physics(40)
	var beyond := 0
	for piece in debris.bodies:
		if (piece.global_position - wood).dot(ahead) > 3.0:
			beyond += 1
	check(beyond >= debris.bodies.size() * 0.6, "TW-06: los pedazos pasan de largo (%d de %d)" % [beyond, debris.bodies.size()])
	check(lab.tree_breaker.carry == Vector3.ZERO, "TW-06: el empuje no queda puesto para la próxima explosión")
	h.dispose()
	await _frames(3)


## Dos puntos del laboratorio a `length` m con vista libre y suelo parejo.
func _open_lane(lab: VehicleLab, length: float) -> Array[Vector3]:
	var space := lab.get_world_3d().direct_space_state
	for z in range(80, -90, -10):
		for x in range(-80, 81, 10):
			for dir: Vector3 in [Vector3.LEFT, Vector3.FORWARD]:
				var a := Vector3(x, VehicleLab.ground_height(x, z), z)
				var b := a + dir * length
				b.y = VehicleLab.ground_height(b.x, b.z)
				if absf(a.y) > 0.05 or absf(b.y) > 0.05 or absf(b.x) > 88.0 or absf(b.z) > 88.0:
					continue
				var shape := BoxShape3D.new()
				shape.size = Vector3(9.0, 4.0, length + 14.0) if dir == Vector3.FORWARD else Vector3(length + 14.0, 4.0, 9.0)
				var query := PhysicsShapeQueryParameters3D.new()
				query.shape = shape
				query.transform = Transform3D(Basis.IDENTITY, (a + b) * 0.5 + Vector3.UP * 2.6)
				query.collision_mask = 0xFFFFFFFF
				query.exclude = MissileProjectiles.own_bodies(lab.vehicle)
				if space.intersect_shape(query, 1).is_empty():
					return [a, b]
	check(false, "hay una línea despejada de %.0f m" % length)
	return [Vector3(60, 0, 80), Vector3(60, 0, 80 - length)]


func _yaw(from: Vector3, to: Vector3) -> float:
	var d := (to - from).normalized()
	return atan2(-d.x, -d.z)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

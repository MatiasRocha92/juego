extends TestSuite

## JUG-232: explosión catastrófica del vehículo (VehicleDamageEffects.vehicle_explosion + VehicleWreckFx). Solo
## presentación: la bola de fuego es de 2–3 veces el vehículo aunque la carga del daño sea chica; la torreta vuela
## (sube, cae lejos del casco y arde) o salta y cae torcida sobre el aro, sin mover su colisión (turret_body) ni crear
## nodos bajo VehicleDamageEffects; onda de choque y luz breves; chorros y cook-off de lo que queda que terminan solos;
## el casco queda ardiendo; pedazos con forma (ruedas, tramos de oruga, chapas que no son negras); y reparar de
## laboratorio (VehicleDamageModel.dev_restore → clear_vehicle) lo deja todo como antes.
## Sin ventana no hay fluido: se prueba lo que no depende de la GPU.

const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")


func run() -> void:
	var world := _flat_world()
	var fx := VehicleDamageEffects.new()
	fx.name = "VehicleDamageEffects"
	world.add_child(fx)
	var v1 := _vehicle(world, Vector3.ZERO, "EX1")
	var v2 := _vehicle(world, Vector3(30.0, 0.0, 0.0), "EX2")
	var v3 := _vehicle(world, Vector3(-30.0, 0.0, 0.0), "EX3")
	await _frames(30)
	await _test_toss(fx, v1)
	await _test_pop(fx, v2)
	await _test_restore(fx, v3)
	world.queue_free()
	await _frames(3)
	await _test_toss_slope()
	await _test_single_explosion()
	await _test_fire_openings()
	await _test_vdb_explosion()
	await _test_ring_torches()
	await _test_torches_after_toss()
	await _test_firebrands_and_ceiling()
	_test_dust_without_grey()


## Bola grande, onda, luz, torreta que vuela, pedazos con forma, chorros que terminan y casco ardiendo.
func _test_toss(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var nodes := _count_nodes(fx)
	var fires := fx.fire_count()
	var body_before := v.turret_body.global_transform if v.turret_body != null else Transform3D.IDENTITY
	var turret_y := v.turret_node.global_position.y
	fx.turret_toss_next = 1
	# La carga del daño del Bradley es chica (2 kg): la bola igual es de 2–3 veces el largo del casco.
	fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
	var length := BRADLEY.hull_length
	check(fx.fireball_diameter_last >= 2.0 * length and fx.fireball_diameter_last <= 3.5 * length,
		"bola de fuego de %.1f m con 2 kg (casco de %.2f m: %.1f veces)" % [fx.fireball_diameter_last, length,
			fx.fireball_diameter_last / length])
	await tree.process_frame
	# JUG-238: la bola es la de simulación (VDB) si está el archivo; si no, la de siempre (bola y bolsas).
	check((fx.vdb_blast_count() == 1 or fx.flame_count() >= 1 + VehicleDamageEffects.FIREBALL_LOBES) and fx.shock_visible()
		and fx.explosion_light_on(),
		"primer cuadro: bola de fuego (de simulación: %d; llamas %d), onda de choque y luz grande a la vista" % [
			fx.vdb_blast_count(), fx.flame_count()])
	var flight := fx.turret_flight(v)
	check(flight != null and flight.tossed and not v.turret_node.visible and flight.copy.get_parent() != fx
		and _count_nodes(fx) == nodes and fx.turret_tossed_last == 1,
		"la torreta del modelo se oculta y vuela una copia colgada del mundo (no de los efectos: %d nodos antes y %d después)" % [
			nodes, _count_nodes(fx)])
	var shapes := {}
	var light_colored := 0
	for p in fx._pieces:
		shapes[p.shape] = true
		if maxf(p.color.r, maxf(p.color.g, p.color.b)) > 0.15:
			light_colored += 1
	check(shapes.has(VehicleDamageEffects.DebrisShape.WHEEL) and shapes.has(VehicleDamageEffects.DebrisShape.TRACK)
		and shapes.has(VehicleDamageEffects.DebrisShape.PLATE) and light_colored >= 4,
		"pedazos con forma: chapas, ruedas y tramos de oruga (%d de %d no son negros)" % [light_colored, fx._pieces.size()])
	var top := 0.0
	for i in 60:
		await tree.physics_frame
		top = maxf(top, flight.copy.global_position.y - turret_y)
	await tree.process_frame
	# JUG-234: sube poco (antes 6–15 m) y cae al costado del casco, a pocos metros.
	check(top > 1.0 and top < 5.0 and not fx.shock_visible(), "en 1 s la torreta sube %.1f m (1–5 m); la onda de choque ya pasó" % top)
	var body_now := v.turret_body.global_transform if v.turret_body != null else Transform3D.IDENTITY
	check(body_now.origin.distance_to(body_before.origin) < 0.05,
		"la colisión de la torreta (turret_body) no se movió: solo vuela el dibujo")
	await _frames(300)
	var flat := Vector2(flight.copy.global_position.x - v.global_position.x, flight.copy.global_position.z - v.global_position.z)
	var low := _lowest(flight)
	check(flight.resting and flat.length() > 2.5 and flat.length() < 5.5 and absf(low) < 0.08 and fx.is_fire_active(flight.fire_id),
		"a los 6 s la torreta quedó en el suelo a %.1f m del casco (2,5–5,5 m), apoyada (su vértice más bajo a %.3f m del suelo), ardiendo" % [flat.length(), low])
	# JUG-236: el casco arde solo por sus aberturas: el aro (la torreta voló) y la rejilla del motor; más la torreta.
	check(fx.wreck_count() == 1 and fx.fire_count() == fires + 3 and not fx.explosion_light_on(),
		"el casco sigue ardiendo (%d fuegos: aro, motor y torreta) y la luz de la explosión se apagó" % (fx.fire_count() - fires))
	_check_fire_openings(fx, v, flight)
	var during := fx.cookoff_count()
	await _frames(int(VehicleDamageEffects.AFTERMATH_SECONDS * 60.0))
	check(during == 1 and fx.cookoff_count() == 0,
		"los chorros y el cook-off de lo que queda terminan solos en %.0f s" % VehicleDamageEffects.AFTERMATH_SECONDS)


## JUG-236: los fuegos del casco están en sus aberturas (aro o rejilla del motor) y las llamas de incendio son del
## tamaño de una abertura (≤ 1,4 m de ancho y ≤ 3 m de alto); la de la torreta caída, en su escotilla o su aro.
func _check_fire_openings(fx: VehicleDamageEffects, v: TrackedVehicle, flight: VehicleWreckFx.Flight) -> void:
	var ring := v.global_transform * (v.rig.turret_pivot + Vector3.UP * 0.1)
	var engine := v.global_transform * v.rig.exhaust_point
	var worst := 0.0
	var on_hull := 0
	for f in fx._fires:
		if f.vehicle == v:
			on_hull += 1
			worst = maxf(worst, minf(f.last_at.distance_to(ring), f.last_at.distance_to(engine)))
	var turret_fire := fx.fire_position(flight.fire_id)
	var turret_top := flight.copy.global_transform * flight.box.get_center()
	# Sin ventana el MultiMesh no guarda las transformaciones: el tamaño lo anota VehicleDamageEffects.
	var widest := fx.fire_flame_max_last.x
	var tallest := fx.fire_flame_max_last.y
	check(on_hull == 2 and worst < 0.05 and turret_fire.distance_to(turret_top) < 2.0 and widest > 0.4 and widest <= 1.4 and tallest > 0.9 and tallest <= 3.01,
		"el fuego sale por las aberturas: %d fuegos del casco a %.2f m del aro o la rejilla del motor, la torreta por su escotilla o aro; llamas de %.2f m de ancho y %.2f m de alto como mucho" % [
			on_hull, worst, widest, tallest])


## JUG-236: incendio sin explosión: el del motor (centro del componente, adentro del casco) sale por la rejilla
## (rig.exhaust); la columna se inclina aunque no haya viento, hacia una dirección estable por vehículo, y con viento
## hacia el viento.
func _test_fire_openings() -> void:
	var world := _flat_world()
	var fx := VehicleDamageEffects.new()
	fx.name = "VehicleDamageEffects"
	world.add_child(fx)
	fx.wind_override = Vector3.ZERO
	var v := _vehicle(world, Vector3.ZERO, "FO1")
	v.damage_model.effects = fx
	await _frames(10)
	var started := v.damage_model.dev_start_fire("engine")
	await _frames(300)
	var id := int(v.damage_model.fires[0]["effect"]) if not v.damage_model.fires.is_empty() else -1
	var at := fx.fire_position(id)
	var grille := v.global_transform * v.rig.exhaust_point
	var inside := v.global_transform * v.damage_model.layout.component("engine").middle()
	var drift := fx._drift_dir(v)
	var again := fx._drift_dir(v)
	fx.wind_override = Vector3(8.0, 0.0, 0.0)
	var windy := fx._drift_dir(v)
	check(started and at.distance_to(grille) < 0.05 and at.distance_to(inside) > 0.5 and fx.flame_count() == 3,
		"incendio del motor: sale por la rejilla (a %.2f m; el centro del motor está a %.2f m), con %d llamas" % [
			at.distance_to(grille), at.distance_to(inside), fx.flame_count()])
	check(is_equal_approx(drift.length(), 1.0) and absf(drift.y) < 0.001 and drift.is_equal_approx(again)
		and windy.is_equal_approx(Vector3.RIGHT),
		"la columna se inclina sin viento hacia una dirección estable del vehículo (%s) y con viento hacia el viento" % str(drift))
	world.queue_free()
	await _frames(3)


## JUG-238: la bola de fuego con datos de simulación: el archivo carga (32 cuadros de 64 capas), la explosión usa una
## caja de simulación que dura lo que la animación (3,1 s a VDB_SPEED) y después se oculta; con las cajas ocupadas (o apagada) sale
## la bola de siempre.
func _test_vdb_explosion() -> void:
	var texture := load(VehicleDamageEffects.VDB_EXPLOSION_PATH) as Texture3D
	var world := _flat_world()
	var fx := VehicleDamageEffects.new()
	world.add_child(fx)
	var v := _vehicle(world, Vector3.ZERO, "VD1")
	await _frames(5)
	fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
	var life := fx._blasts[0].life if not fx._blasts.is_empty() else 0.0
	var first := fx.vdb_blast_count()
	fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
	fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
	var three := fx.vdb_blast_count()
	fx.use_vdb_explosion = false
	fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
	var off := fx.vdb_blast_count()
	await _frames(int(life * 60.0) + 10)
	var shown := 0
	for node in fx._vdb_boxes:
		if node.visible:
			shown += 1
	check(texture != null and int(texture.get_meta("frames", 0)) == 32 and texture.get_depth() == 32 * int(texture.get_meta("frame_layers", 64)) and texture.get_width() >= 112 and first == 1
		and absf(life - 3.1 / VehicleDamageEffects.VDB_SPEED) < 0.05 and three == VehicleDamageEffects.VDB_SLOTS and off == VehicleDamageEffects.VDB_SLOTS
		and shown == 0 and fx.vdb_blast_count() == 0,
		"bola de simulación: %d cuadros de %d capas, dura %.2f s; con 3 explosiones %d de simulación (tope %d) y la otra la de siempre; al final se ocultan (%d a la vista)" % [
			int(texture.get_meta("frames", 0)) if texture else 0, int(texture.get_meta("frame_layers", 0)) if texture else 0,
			life, three, VehicleDamageEffects.VDB_SLOTS, shown])
	world.queue_free()
	await _frames(3)


## JUG-238: la deflagración tiene sopletes chicos alrededor del anillo de la torreta: aparecen varios, por fuera de la
## torreta (a 0,6–2 m del eje del aro, a la altura del techo), y se terminan con la deflagración.
func _test_ring_torches() -> void:
	var world := _flat_world()
	var fx := VehicleDamageEffects.new()
	world.add_child(fx)
	var v := _vehicle(world, Vector3.ZERO, "RT1")
	await _frames(5)
	var vents: Array[Vector3] = [Vector3(-0.4, 2.6, 0.7), Vector3(0.4, 2.6, 0.7)]
	fx.ammo_cookoff(v, vents, 3.0)
	var most := 0
	var nearest := INF
	var farthest := 0.0
	var pivot := v.rig.turret_pivot
	for k in 150:
		await tree.process_frame
		most = maxi(most, fx.cookoff_torches_last)
		for c in fx._cookoffs:
			for j in c.torches.size():
				if c.torches[j].z > 0.0:
					var p: Vector3 = fx._torch_frame(v, c.torches[j].x, c.torch_up[j]).origin
					var flat := Vector2(p.x - pivot.x, p.z - pivot.z).length()
					nearest = minf(nearest, flat)
					farthest = maxf(farthest, flat)
	await _frames(120)
	check(most >= 4 and nearest > 0.5 and farthest < 2.0 and fx.cookoff_torches_last == 0 and fx.cookoff_count() == 0,
		"deflagración: hasta %d sopletes chicos a la vez alrededor del anillo (a %.2f–%.2f m del eje), y terminan con ella" % [
			most, nearest, farthest])
	world.queue_free()
	await _frames(3)


## JUG-242: sopletes de la deflagración con la torreta volada (salen del borde del agujero, a ~0,8 m del eje y casi a
## la altura del aro) y con la torreta caída torcida sobre el aro (por fuera de su planta, más de 0,9 m del eje).
func _test_torches_after_toss() -> void:
	for toss in [1, 0]:
		var world := _flat_world()
		var fx := VehicleDamageEffects.new()
		world.add_child(fx)
		var v := _vehicle(world, Vector3.ZERO, "RT%d" % (2 + toss))
		await _frames(5)
		fx.turret_toss_next = toss
		fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
		await _frames(20)
		fx.ammo_cookoff(v, [Vector3(-0.4, 2.6, 0.7), Vector3(0.4, 2.6, 0.7)] as Array[Vector3], 3.0)
		var most := 0
		var nearest := INF
		var farthest := 0.0
		var pivot := v.rig.turret_pivot
		for k in 120:
			await tree.process_frame
			for c in fx._cookoffs:
				var alive := 0
				for j in c.torches.size():
					if c.torches[j].z > 0.0:
						alive += 1
						var p: Vector3 = fx._torch_frame(v, c.torches[j].x, c.torch_up[j]).origin
						var flat := Vector2(p.x - pivot.x, p.z - pivot.z).length()
						nearest = minf(nearest, flat)
						farthest = maxf(farthest, flat)
				most = maxi(most, alive)
		var ok := most >= 3 and (absf(nearest - 0.8) < 0.05 and absf(farthest - 0.8) < 0.05 if toss == 1 else nearest > 0.9)
		check(ok, "deflagración con la torreta %s: hasta %d sopletes, a %.2f–%.2f m del eje" % [
			"volada (borde del agujero)" if toss == 1 else "caída sobre el aro (por fuera)", most, nearest, farthest])
		world.queue_free()
		await _frames(3)


## La torreta salta y cae torcida sobre el aro.
func _test_pop(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var start := v.turret_node.global_transform
	fx.turret_toss_next = 0
	fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
	var flight := fx.turret_flight(v)
	await _frames(90)
	var xf := flight.copy.global_transform
	var tilt := rad_to_deg(xf.basis.y.normalized().angle_to(start.basis.y.normalized()))
	var shift := Vector2(xf.origin.x - start.origin.x, xf.origin.z - start.origin.z).length()
	check(flight != null and not flight.tossed and flight.resting and tilt > 4.0 and tilt < 14.0 and shift < 1.0
		and fx.turret_tossed_last == 0,
		"la torreta salta y cae torcida sobre el aro (%.1f°, corrida %.2f m)" % [tilt, shift])


## Reparar de laboratorio: torreta en su lugar, sin copia, fuegos y cook-off apagados.
func _test_restore(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	v.damage_model.effects = fx
	fx.turret_toss_next = 1
	var exploded := v.damage_model.dev_explode()
	await _frames(30)
	var flight := fx.turret_flight(v)
	var copy := flight.copy if flight != null else null
	var hidden := not v.turret_node.visible
	v.damage_model.dev_restore()
	await _frames(200)
	var mine := 0
	for c in fx._cookoffs:
		if c.vehicle == v:
			mine += 1
	check(exploded and hidden and v.turret_node.visible and fx.turret_flight(v) == null and not is_instance_valid(copy)
		and mine == 0 and fx.wreck_count() == 2,
		"dev_explode → la torreta vuela; dev_restore → vuelve la torreta, se borra la copia, se apagan su casco y su cook-off (quedan los otros %d cascos)" % fx.wreck_count())
	fx.clear_vehicle(v)
	check(not v.damage_model.exploded and v.damage_model.dev_explode(), "después de reparar se puede volver a explotar")


## Altura del vértice más bajo de la torreta caída (el suelo de la prueba está en y = 0).
func _lowest(flight: VehicleWreckFx.Flight) -> float:
	var xf := flight.copy.global_transform
	var low := INF
	for p in flight.points:
		low = minf(low, (xf * p).y)
	return low


## JUG-234: la torreta que vuela cae al costado y nunca queda flotando, también en una ladera (suelo inclinado 12°);
## varias semillas (cada una con su inclinación y si queda dada vuelta).
func _test_toss_slope() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300.0, 2.0, 300.0)
	shape.shape = box
	body.add_child(shape)
	body.transform = Transform3D(Basis(Vector3.FORWARD, deg_to_rad(12.0)), Vector3(0.0, -1.0, 0.0))
	world.add_child(body)
	var fx := VehicleDamageEffects.new()
	world.add_child(fx)
	var worst := 0.0
	var far := 0.0
	var near := INF
	var count := 0
	for k in 4:
		var v := TrackedVehicle.create(BRADLEY, "SL%d" % k)
		world.add_child(v)
		var x := -30.0 + 20.0 * k
		v.place_on_ground(Vector3(x, _slope_y(body, Vector3(x, 0.0, 0.0)), 0.0))
		v.freeze = true
		await _frames(5)
		fx._rng.seed = 100 + k
		fx.turret_toss_next = 1
		fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
		var flight := fx.turret_flight(v)
		await _frames(360)
		if flight == null or not flight.resting:
			continue
		count += 1
		# El suelo bajo cada vértice: la cara de arriba de la caja inclinada.
		var xf := flight.copy.global_transform
		var gap := INF
		for p in flight.points:
			var w := xf * p
			gap = minf(gap, w.y - _slope_y(body, w))
		worst = maxf(worst, absf(gap))
		var d := Vector2(xf.origin.x - v.global_position.x, xf.origin.z - v.global_position.z).length()
		far = maxf(far, d)
		near = minf(near, d)
	check(count == 4 and worst < 0.06 and near > 2.0 and far < 6.0,
		"en una ladera de 12° las %d torretas quedan apoyadas (peor separación del suelo %.3f m) a %.1f–%.1f m del casco" % [count, worst, near, far])
	world.queue_free()
	await _frames(3)


## JUG-234: en el laboratorio real, la explosión del vehículo se dibuja una sola vez (la de VehicleDamageEffects):
## ExplosionService resuelve la onda y la metralla de la carga (cuenta la explosión) pero no crea su ExplosionEffect
## (bola chica, terrones y polvo encima de la otra: «doble explosión»).
func _test_single_explosion() -> void:
	var lab: VehicleLab = (load("res://content/maps/labs/lab_vehicle.tscn") as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	tree.root.add_child(lab)
	await _frames(30)
	var service := lab.explosions
	var count := service.explosion_count
	var effect := service.last_effect
	lab.last_test_vehicle = lab.vehicle
	var exploded := lab.dev_explode_vehicle() == 1
	await _frames(2)
	check(exploded and service.explosion_count == count + 1 and service.last_effect == effect
		and lab.damage_effects.blast_count() == 1,
		"una sola explosión a la vista: ExplosionService la resolvió (%d → %d) sin dibujar la suya (ExplosionEffect); la del vehículo sí" % [
			count, service.explosion_count])
	lab.queue_free()
	await _frames(3)


func _slope_y(body: StaticBody3D, w: Vector3) -> float:
	# Cara de arriba de la caja inclinada: punto (0, 1, 0) local y normal y local.
	var n := body.global_transform.basis.y.normalized()
	var p0 := body.global_transform * Vector3(0.0, 1.0, 0.0)
	return p0.y - (n.x * (w.x - p0.x) + n.z * (w.z - p0.z)) / n.y


func _count_nodes(node: Node) -> int:
	return node.find_children("*", "", true, false).size()


func _frames(count: int) -> void:
	for i in count:
		await tree.process_frame


func _flat_world() -> Node3D:
	var world := Node3D.new()
	tree.root.add_child(world)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(300.0, 2.0, 300.0)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0.0, -1.0, 0.0)
	world.add_child(body)
	return world


func _vehicle(world: Node3D, point: Vector3, id: String) -> TrackedVehicle:
	var v := TrackedVehicle.create(BRADLEY, id)
	world.add_child(v)
	v.place_on_ground(point)
	v.freeze = true
	return v


## JUG-243: la explosión suelta pedazos encendidos (naranjas, con estela de humo) que vuelan y caen al suelo, y el
## volumen de humo llega a 40 m o más de alto (antes 28: la columna se aplastaba contra el techo).
func _test_firebrands_and_ceiling() -> void:
	var world := _flat_world()
	var fx := VehicleDamageEffects.new()
	world.add_child(fx)
	var v := _vehicle(world, Vector3.ZERO, "FB1")
	await _frames(5)
	var ifx := fx.impact_fx()
	var trails := [0, 0]
	var sink := func(_p: Vector3, _v: Vector3, s: float = 1.0) -> void:
		trails[0] += 1
		if s > 1.0:
			trails[1] += 1
	ifx.trail_sink = sink
	var before := ifx.brands.count()
	fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 2.0)
	var spawned := ifx.brands.count() - before
	var highest := -INF
	var lowest := INF
	for k in 90:
		await tree.process_frame
		for q in ifx.brands.positions():
			highest = maxf(highest, q.y)
			lowest = minf(lowest, q.y)
	ifx.trail_sink = fx._glob_trail
	var top := float(SmokeFluid.DIMS.y) * SmokeFluid.CELL_M
	check(spawned >= VehicleDamageEffects.BLAST_FIREBRANDS * 9 / 10 and trails[1] >= 30 and highest > 8.0
		and lowest > -0.05 and top >= 40.0,
		"explosión: %d pedazos encendidos, %d bocanadas de estela gruesa, suben a %.1f m y no bajan del suelo (%.2f); techo del humo %.1f m" % [
			spawned, trails[1], highest, lowest, top])
	world.queue_free()


## JUG-244: el polvo de la onda es solo polvo (canal de polvo), sin humo gris: el gris dura 45 s y el polvo 14, y cuando
## el polvo se asentaba quedaba un velo gris claro alrededor del casco.
func _test_dust_without_grey() -> void:
	var fluid := SmokeFluid.new()
	fluid.add_shock_dust_ring(Vector3.ZERO, 6.0, 3.0, 4.0, SmokeFluid.DEFAULT_DUST, 1.5)
	fluid.add_ground_shock(Vector3.ZERO, 3.0, 18.0, 0.6)
	var grey := 0.0
	var dust := 0.0
	var stride := 16
	for k in range(0, fluid._pending.size(), stride):
		grey += fluid._pending[k + 4]
		dust += fluid._pending[k + 7]
	check(grey == 0.0 and dust > 10.0, "el polvo de la onda no deja humo gris (gris %.2f, polvo %.1f)" % [grey, dust])
	fluid.free()

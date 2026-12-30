extends TestSuite

## JUG-227: efectos del daño de vehículos (VehicleDamageEffects). Solo presentación: la API existe con las firmas
## acordadas con JUG-226, no crea nodos por chispa ni por impacto, respeta los topes de marcas y de luces, el fuego
## se apaga con stop_fire, la deflagración dura lo pedido y el quemado no cambia el material de otros vehículos.
## Sin ventana no hay fluido (SmokeFluid.available() falso): se prueba lo que no depende de la GPU.
## JUG-229: marcas legibles (tamaños), chisperío sin nodos y con su cantidad por calibre, impacto que se dibuja solo
## cuando la simulación pidió solo la marca, destello tipo flash de foto de 1–3 cuadros, humo del agujero que sigue
## al vehículo, salida (exit_spall), cohete HEAT (heat_jet), y pedazos con tope, reciclado, que caen al suelo y que
## se dan al fluido como cuerpos.
## JUG-231: impactos distintos por munición (estilo deducido o pedido), chispas finas que rebotan en el suelo y no lo
## atraviesan, el trazador que sigue después del rebote, HEI con pedacitos incendiarios y esquirlas, y la bola de
## destello con forma (sin nodos por impacto).

const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")


func run() -> void:
	var world := _flat_world()
	var fx := VehicleDamageEffects.new()
	fx.name = "VehicleDamageEffects"
	world.add_child(fx)
	var v1 := _vehicle(world, Vector3.ZERO, "FX1")
	var v2 := _vehicle(world, Vector3(12.0, 0.0, 0.0), "FX2")
	await _frames(30)
	_test_api(fx)
	await _test_no_nodes_per_spark(fx)
	await _test_marks(fx, v1)
	await _test_lights(fx, v1)
	await _test_fire_stops(fx, v1)
	await _test_cookoff_duration(fx, v1)
	await _test_explosion(fx, v1)
	await _test_burnt(fx, v1, v2)
	await _test_shower(fx, v1)
	await _test_auto_impact(fx, v1)
	await _test_photo_flash(fx)
	await _test_vent(fx, v1)
	await _test_exit_and_heat(fx)
	await _test_debris(fx, v1)
	await _test_impact_styles(fx, v1)
	await _test_sparks_floor(fx)
	await _test_hei_on_metal(fx)
	_test_impact_colors_239()
	world.queue_free()
	await _frames(3)
	await _test_invulnerable()
	_test_visible_surface_unit()
	await _test_visible_surface()


func _test_api(fx: VehicleDamageEffects) -> void:
	# JUG-231: ricochet, penetration, impact y exit_spall suman `ammo_kind` opcional (los obligatorios no cambian). JUG-287: heat_jet suma `with_ball` opcional.
	var expected := {
		"ricochet": 6, "penetration": 5, "add_mark": 6, "start_fire": 3, "set_fire_intensity": 2, "stop_fire": 1,
		"ammo_cookoff": 3, "vehicle_explosion": 3, "set_burnt": 2,
		"impact": 5, "exit_spall": 4, "heat_jet": 5, "debris": 5,
	}
	var found := {}
	for m in fx.get_method_list():
		found[m["name"]] = (m["args"] as Array).size()
	var ok := true
	for method: String in expected:
		if found.get(method, -1) != expected[method]:
			ok = false
			print("    falta o cambia %s (%s argumentos)" % [method, str(found.get(method, -1))])
	check(ok, "la API acordada existe con sus argumentos (ricochet, penetration, add_mark, start_fire, set_fire_intensity, stop_fire, ammo_cookoff, vehicle_explosion, set_burnt; JUG-229: impact, exit_spall, heat_jet, debris)")
	check("smoke_volumes" in fx, "tiene smoke_volumes para el humo en el fluido")


## Una ráfaga larga de rebotes y perforaciones no agrega nodos (las chispas son instancias de EjectaStreaks).
func _test_no_nodes_per_spark(fx: VehicleDamageEffects) -> void:
	var before := _count_nodes(fx)
	for i in 120:
		var p := Vector3(0.0, 1.5, -2.0)
		fx.ricochet(p, Vector3(0.0, 0.3, -1.0).normalized(), Vector3(0.0, -0.2, 1.0).normalized(),
			Vector3(0.0, 0.5, 1.0).normalized(), 25.0 if i % 2 == 0 else 12.7)
		if i % 10 == 0:
			fx.penetration(p, Vector3(0.0, 0.0, -1.0), Vector3(0.0, 0.0, 1.0), 25.0)
		if i % 4 == 0:
			await tree.process_frame
	var sparks := fx.impact_fx().fine.count()
	var after := _count_nodes(fx)
	check(after == before and sparks > 100, "120 rebotes y 12 perforaciones: %d nodos antes y %d después, %d chispas vivas" % [before, after, sparks])
	await _frames(60)
	check(fx.impact_fx().fine.count() < sparks, "las chispas se apagan (%d vivas después de 1 s)" % fx.impact_fx().fine.count())


func _test_marks(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var kinds := [0, 0, 0]
	for i in 100:
		var local := Vector3(randf_range(-1.5, 1.5), 1.2, -3.0)
		fx.add_mark(v, local, Vector3(0.0, 0.0, -1.0), 25.0 if i % 3 != 2 else 120.0, i % 3)
	await tree.process_frame
	for d in v.find_children("*", "Decal", true, false):
		kinds[int(d.get_meta("kind", 0))] += 1
	var count := fx.mark_count(v)
	check(count == VehicleDamageEffects.MAX_MARKS_PER_VEHICLE, "100 marcas en un vehículo: quedan %d (tope %d), de los tres tipos %s" % [
		count, VehicleDamageEffects.MAX_MARKS_PER_VEHICLE, str(kinds)])
	var decals := v.find_children("*", "Decal", true, false)
	check(decals.size() == count, "las marcas son hijas del vehículo (o de su torreta) y lo siguen: %d decals" % decals.size())
	# Una en la torreta va con la torreta.
	var turret := v.turret_node
	if turret != null:
		var top := v.global_transform.affine_inverse() * turret.global_transform * Vector3(0.0, 0.3, 0.0)
		fx.add_mark(v, top, Vector3.UP, 12.7, 0)
		await tree.process_frame
		check(turret.find_children("*", "Decal", true, false).size() >= 1, "una marca en la torreta queda hija de la torreta (gira con ella)")
	var hole := 0.0
	var scratch := 0.0
	for d: Decal in v.find_children("*", "Decal", true, false):
		if int(d.get_meta("kind", -1)) == 1:
			hole = d.size.x
		elif int(d.get_meta("kind", -1)) == 0 and is_equal_approx(d.size.x, 25.0 * VehicleDamageEffects.SCRATCH_WIDTH_PER_MM):
			scratch = d.size.z
	# JUG-337: el hueco mide lo que el proyectil y la pintura saltada, unas seis veces más.
	var gap := hole * float(VehicleDamageEffects.HOLE_CORE["shell"])
	check(absf(gap - 0.029) < 0.003, "el agujero de 25 mm mide lo que el proyectil (marca de %.0f cm, hueco de %.1f cm)" % [
		hole * 100.0, gap * 100.0])
	check(scratch > 0.6, "el rayón de 25 mm es largo (%.0f cm)" % (scratch * 100.0))
	await tree.process_frame


func _test_lights(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var ids: Array[int] = []
	for i in 10:
		ids.append(fx.start_fire(v, Vector3(randf_range(-1.0, 1.0), 1.8, randf_range(-2.0, 2.0)), 1.0))
	for i in 6:
		fx.ricochet(Vector3(0.0, 1.5, -3.0), Vector3.FORWARD, Vector3.BACK, Vector3.UP, 25.0)
	await _frames(300)
	var lights := fx.lights_on()
	check(lights <= VehicleDamageEffects.MAX_FIRE_LIGHTS + VehicleDamageEffects.MAX_FLASH_LIGHTS and lights >= 1,
		"10 fuegos y 6 rebotes: %d luces encendidas (tope %d + %d)" % [lights, VehicleDamageEffects.MAX_FIRE_LIGHTS, VehicleDamageEffects.MAX_FLASH_LIGHTS])
	# JUG-236: los 10 fuegos salen por las aberturas del Bradley (dos escotillas y el motor; la rampa está cerrada),
	# cada abertura una vez con tres llamas: 9, no 10 × 5.
	check(fx.flame_count() <= VehicleDamageEffects.MAX_FLAMES and fx.flame_count() >= 6 and fx.flame_count() <= 12,
		"las llamas son instancias de un MultiMesh (%d de tope %d; una vez por abertura)" % [fx.flame_count(), VehicleDamageEffects.MAX_FLAMES])
	for id in ids:
		fx.stop_fire(id)
	await _frames(roundi(VehicleDamageEffects.FIRE_FADE_SECONDS * 60.0) + 10)


func _test_fire_stops(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var id := fx.start_fire(v, Vector3(0.9, 1.9, -2.0), 1.0)
	check(fx.is_fire_active(id) and VehicleDamageEffects.fire_level(1.0, 0.0, 1.0) < 0.05
		and VehicleDamageEffects.fire_level(1.0, 5.0, 1.0) > 0.3 and VehicleDamageEffects.fire_level(1.0, 20.0, 1.0) > 0.95,
		"el fuego empieza con humo, a los 5 s tiene llamas (%.2f) y a los 20 s está pleno (%.2f)" % [
			VehicleDamageEffects.fire_level(1.0, 5.0, 1.0), VehicleDamageEffects.fire_level(1.0, 20.0, 1.0)])
	await _frames(240)
	var flames := fx.flame_count()
	# Sigue al vehículo: con un nodo que hace de vehículo (el cuerpo rígido lo mueve la física), se mueve y la llama
	# va con él.
	var dummy := Node3D.new()
	v.get_parent().add_child(dummy)
	var follow := fx.start_fire(dummy, Vector3(0.0, 1.0, 0.0), 1.0)
	await _frames(240)
	var before := fx.fire_position(follow)
	dummy.global_position += Vector3(0.0, 0.0, 5.0)
	# process_frame sale antes de los _process de ese cuadro: dos cuadros para ver el nuevo.
	await _frames(2)
	var after := fx.fire_position(follow)
	check(absf((after - before).z - 5.0) < 0.3, "la llama sigue al vehículo (se movió %.2f m con él)" % (after - before).z)
	fx.stop_fire(follow)
	dummy.queue_free()
	fx.set_fire_intensity(id, 0.4)
	fx.stop_fire(id)
	await _frames(roundi(VehicleDamageEffects.FIRE_FADE_SECONDS * 60.0) + 10)
	check(flames >= 3 and not fx.is_fire_active(id) and fx.fire_count() == 0 and fx.flame_count() == 0,
		"stop_fire apaga el fuego en %.1f s (tenía %d llamas; quedan %d fuegos y %d llamas)" % [
			VehicleDamageEffects.FIRE_FADE_SECONDS, flames, fx.fire_count(), fx.flame_count()])


func _test_cookoff_duration(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var vents: Array[Vector3] = [Vector3(-0.4, 2.6, 0.2), Vector3(0.4, 2.6, 0.2)]
	var nodes := _count_nodes(fx)
	fx.ammo_cookoff(v, vents, 3.0)
	await _frames(170)
	var during := fx.cookoff_count()
	# JUG-238: sin contar los sopletes chicos del anillo de la torreta (aparecen y se apagan).
	var jets := fx.flame_count() - fx.cookoff_torches_last
	var embers := fx._embers.count()
	await _frames(20)
	check(during == 1 and jets == 2 and fx.cookoff_count() == 0 and _count_nodes(fx) == nodes,
		"la deflagración de 3 s sigue a los 2,83 s (%d chorros, %d chispas) y terminó a los 3,17 s, sin nodos nuevos" % [jets, embers])


func _test_explosion(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var nodes := _count_nodes(fx)
	fx.vehicle_explosion(v, Vector3(0.0, 1.5, 0.0), 12.0)
	await _frames(10)
	check(fx.blast_count() == 1 and fx.flame_count() >= 1 and fx._embers.count() >= VehicleDamageEffects.BLAST_SPARKS
		and fx.mushroom_count() == 1 and fx.debris_count() == VehicleDamageEffects.BLAST_PIECES and _count_nodes(fx) == nodes,
		"la explosión del vehículo: bola de fuego, %d chispas y restos, hongo, %d pedazos (%d arden), sin nodos nuevos" % [
			fx._embers.count(), fx.debris_count(), fx.burning_debris_count()])
	# JUG-238: la bola de simulación (VDB) dura 3,1 s (la de siempre 2,1 s).
	await _frames(200)
	check(fx.blast_count() == 0, "la bola de fuego se apaga sola")
	# JUG-244: espera lo que dure el hongo (5,5 s) desde la explosión (ya pasaron 210 cuadros).
	await _frames(maxi(ceili(VehicleDamageEffects.MUSHROOM_SECONDS * 60.0) - 210 + 10, 10))
	check(fx.mushroom_count() == 0, "el hongo termina de formarse en %.1f s" % VehicleDamageEffects.MUSHROOM_SECONDS)


func _test_burnt(fx: VehicleDamageEffects, v1: TrackedVehicle, v2: TrackedVehicle) -> void:
	var meshes := v1.find_children("*", "MeshInstance3D", true, false)
	var shared: Array[Material] = []
	for node in meshes:
		var m := node as MeshInstance3D
		if m.mesh != null and m.mesh.get_surface_count() > 0:
			shared.append(m.get_active_material(0))
	fx.set_burnt(v1, 0.8)
	var covered := 0
	for node in v1.find_children("*", "GeometryInstance3D", true, false):
		if (node as GeometryInstance3D).material_overlay == fx.burnt_material():
			covered += 1
	var other := 0
	for node in v2.find_children("*", "GeometryInstance3D", true, false):
		if (node as GeometryInstance3D).material_overlay != null:
			other += 1
	var same := true
	var k := 0
	for node in meshes:
		var m := node as MeshInstance3D
		if m.mesh != null and m.mesh.get_surface_count() > 0:
			same = same and m.get_active_material(0) == shared[k]
			k += 1
	var param: Variant = (meshes[0] as GeometryInstance3D).get_instance_shader_parameter("burnt") if not meshes.is_empty() else null
	check(covered > 0 and other == 0 and same and is_equal_approx(fx.burnt_amount(v1), 0.8),
		"set_burnt: %d mallas con la capa de quemado (parámetro por instancia %s), el otro vehículo sin capa (%d) y los materiales propios sin cambiar" % [
			covered, str(param), other])
	# JUG-250: la capa no va sobre los efectos del vehículo (fogonazo y sus chispas): sobre las chispas, que guardan tiempos y
	# velocidades en la transformación de cada trazo, se dibujaba una franja negra enorme por el mapa.
	var effects := 0
	var effects_covered := 0
	for muzzle in v1.find_children("*", "MuzzleEffect", true, false):
		for node in (muzzle as Node).find_children("*", "GeometryInstance3D", true, false):
			effects += 1
			if (node as GeometryInstance3D).material_overlay != null:
				effects_covered += 1
	check(effects > 0 and effects_covered == 0,
		"set_burnt no tapa los efectos del vehículo: %d piezas del fogonazo (con las chispas), %d con la capa (JUG-250)" % [effects, effects_covered])
	fx.set_burnt(v1, 0.0)
	var left := 0
	for node in v1.find_children("*", "GeometryInstance3D", true, false):
		if (node as GeometryInstance3D).material_overlay != null:
			left += 1
	check(left == 0, "set_burnt(0) quita la capa")


## JUG-229: cuántas chispas del chisperío por calibre, sin nodos nuevos.
func _test_shower(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	await _frames(120)
	var nodes := _count_nodes(fx)
	var fine := fx.impact_fx().fine
	var before := fine.count()
	fx.impact(Vector3(0.0, 1.5, -3.0), Vector3.FORWARD, Vector3.BACK, 12.7)
	var small := fine.count() - before
	before = fine.count()
	fx.impact(Vector3(1.0, 1.5, -3.0), Vector3.FORWARD, Vector3.BACK, 25.0)
	var large := fine.count() - before
	before = fine.count()
	fx.ricochet(Vector3(0.0, 1.5, -3.0), Vector3.FORWARD, Vector3(0.0, -0.2, 1.0).normalized(), Vector3(0.0, 0.3, -1.0).normalized(), 25.0)
	var fan := fine.count() - before
	# JUG-239: el 12,7 API suelta más chispas finas (80; antes 50).
	check(small >= 30 and small <= 100 and large >= 120 and fan >= 100 and _count_nodes(fx) == nodes,
		"chisperío: %d chispas con 12,7, %d con 25 mm y %d en el abanico del rebote de 25 mm, sin nodos nuevos" % [small, large, fan])
	# Ráfaga de 200/min de 25 mm durante 3 s: no pasa del tope y no crea nodos.
	var shots := 0.0
	var peak := 0
	for i in 180:
		var before_shots := floori(shots)
		shots += 200.0 / 60.0 / 60.0
		if floori(shots) > before_shots:
			fx.impact(Vector3(randf_range(-1.0, 1.0), 1.5, -3.0), Vector3.FORWARD, Vector3.BACK, 25.0)
		peak = maxi(peak, fine.count())
		await tree.process_frame
	check(peak <= EjectaStreaks.MAX_STREAKS and _count_nodes(fx) == nodes,
		"ráfaga de 200/min de 25 mm durante 3 s: hasta %d chispas vivas (tope %d), sin nodos nuevos" % [peak, EjectaStreaks.MAX_STREAKS])
	await _frames(90)


## JUG-229: si la simulación pide solo la marca (no rebotó ni perforó), el impacto se dibuja solo; si llega el
## rebote en ese punto, no se dibuja dos veces.
func _test_auto_impact(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	await tree.process_frame
	var local := Vector3(0.0, 1.2, -3.0)
	var world := v.global_transform * local
	var before := fx.impacts
	fx.add_mark(v, local, Vector3(0.0, 0.0, -1.0), 12.7, 0)
	await _frames(2)
	var alone := fx.impacts - before
	before = fx.impacts
	fx.add_mark(v, local, Vector3(0.0, 0.0, -1.0), 25.0, 0)
	fx.ricochet(world, Vector3.FORWARD, Vector3.BACK, Vector3.UP, 25.0)
	await _frames(2)
	var with_ricochet := fx.impacts - before
	before = fx.impacts
	fx.add_mark(v, local, Vector3(0.0, 0.0, -1.0), 120.0, 2)
	await _frames(2)
	var big := fx.impacts - before
	check(alone == 1 and with_ricochet == 0 and big == 0,
		"marca sola de 12,7 → impacto dibujado solo (%d); marca + rebote → sin impacto extra (%d); quemadura de 120 mm → nada (%d)" % [
			alone, with_ricochet, big])


## JUG-229: el destello tipo flash de foto dura 1–3 cuadros y es más fuerte con 25 mm que con 12,7.
func _test_photo_flash(fx: VehicleDamageEffects) -> void:
	await _frames(5)
	fx.impact(Vector3(0.0, 1.5, -3.0), Vector3.FORWARD, Vector3.BACK, 12.7)
	await tree.process_frame
	await tree.process_frame
	var small := fx.photo_flash_strength()
	await _frames(5)
	fx.impact(Vector3(0.0, 1.5, -3.0), Vector3.FORWARD, Vector3.BACK, 25.0)
	var lit := 0
	var large := 0.0
	for i in 8:
		await tree.process_frame
		if fx.photo_flash_strength() > 0.0:
			lit += 1
			large = maxf(large, fx.photo_flash_strength())
	check(small > 0.0 and large > small * 2.0 and lit >= 1 and lit <= VehicleDamageEffects.PHOTO_FRAMES,
		"destello tipo flash de foto: %.2f con 12,7 y %.2f con 25 mm, encendido %d cuadros (tope %d)" % [small, large, lit,
			VehicleDamageEffects.PHOTO_FRAMES])


## JUG-229: el agujero de una perforación humea VENT_SECONDS y sigue al vehículo de la marca.
func _test_vent(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	await _frames(int(VehicleDamageEffects.VENT_SECONDS * 60.0) + 5)
	var local := Vector3(1.6, 1.2, 0.0)
	fx.add_mark(v, local, Vector3.RIGHT, 25.0, 1)
	fx.penetration(v.global_transform * local, v.global_transform.basis * Vector3.RIGHT, -(v.global_transform.basis * Vector3.RIGHT), 25.0)
	var attached := fx._vents.size() == 1 and fx._vents[0].vehicle == v
	await _frames(int(VehicleDamageEffects.VENT_SECONDS * 60.0) + 5)
	check(attached and fx.vent_count() == 0 and fx.impacts >= 0,
		"la perforación deja un agujero que humea pegado al vehículo y se apaga en %.0f s" % VehicleDamageEffects.VENT_SECONDS)


func _test_exit_and_heat(fx: VehicleDamageEffects) -> void:
	await _frames(90)
	var nodes := _count_nodes(fx)
	var before := fx.impact_fx().fine.count()
	fx.exit_spall(Vector3(0.0, 1.5, 3.0), Vector3.BACK, 25.0)
	var exit_sparks := fx.impact_fx().fine.count() - before
	var embers := fx._embers.count()
	fx.heat_jet(Vector3(0.0, 1.5, -3.0), Vector3.FORWARD, Vector3.BACK, 0.3)
	var splash := fx._embers.count() - embers
	await tree.process_frame
	check(exit_sparks >= 80 and splash >= 80 and fx.blast_count() == 1 and fx.heat_jets == 1 and _count_nodes(fx) == nodes,
		"exit_spall de 25 mm: %d chispas hacia afuera; heat_jet: bola chica, %d gotas de metal fundido, sin nodos nuevos" % [exit_sparks, splash])
	await _frames(60)
	check(fx.blast_count() == 0, "la bola del cohete se apaga en menos de 1 s")


## JUG-229: pedazos con tope y reciclado, que caen y quedan en el suelo, y los grandes se dan al fluido como cuerpos.
func _test_debris(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	var volumes := SmokeVolumes.new()
	fx.smoke_volumes = volumes
	var nodes := _count_nodes(fx)
	fx.vehicle_explosion(v, Vector3(0.0, 1.5, 0.0), 12.0)
	await tree.process_frame
	await tree.process_frame
	var bodies := fx.debris_bodies_last
	var queued := volumes.frame_body_count()
	fx.vehicle_explosion(v, Vector3(0.0, 1.5, 0.0), 12.0)
	var capped := fx.debris_count()
	var first: Object = fx._pieces[0]
	fx.debris(v, Vector3(0.0, 1.5, 0.0), 4, 10.0, 1.0)
	var recycled := fx.debris_count() == VehicleDamageEffects.MAX_DEBRIS and fx._pieces[0] != first
	check(bodies >= 1 and queued >= 1 and capped == VehicleDamageEffects.MAX_DEBRIS and recycled and _count_nodes(fx) == nodes,
		"pedazos: %d grandes dados al fluido como cuerpos (%d en SmokeVolumes), tope %d con dos explosiones, se recicla el más viejo, sin nodos nuevos" % [
			bodies, queued, capped])
	await _frames(600)
	var resting := 0
	var low := true
	for p in fx._pieces:
		if p.resting:
			resting += 1
			low = low and p.position.y < 1.5
	check(resting >= fx.debris_count() - 2 and low, "a los 10 s los pedazos quedaron en el suelo (%d de %d quietos)" % [resting, fx.debris_count()])
	fx.smoke_volumes = null
	volumes.free()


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
	box.size = Vector3(200.0, 2.0, 200.0)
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


## JUG-231: estilos por munición: se deducen del calibre y la marca (o se piden con `ammo_kind`), el HEI tiene
## pedacitos incendiarios y esquirlas y el perforante casi no; la quemadura de 25 mm que se dibuja sola es un HEI; el
## rebote de 25 mm deja el trazador volando; todo sin nodos nuevos y con la bola de destello.
func _test_impact_styles(fx: VehicleDamageEffects, v: TrackedVehicle) -> void:
	await _frames(150)
	var S := VehicleDamageEffects.ImpactStyle
	var K := ArmorPenetration.Kind
	var inferred := VehicleDamageEffects.impact_style(12.7, -1) == S.API \
		and VehicleDamageEffects.impact_style(7.62, -1) == S.BALL \
		and VehicleDamageEffects.impact_style(25.0, -1, VehicleDamageEffects.MarkKind.SCORCH) == S.HEI \
		and VehicleDamageEffects.impact_style(25.0, -1, VehicleDamageEffects.MarkKind.SCRATCH) == S.KINETIC \
		and VehicleDamageEffects.impact_style(25.0, K.APDS) == S.KINETIC \
		and VehicleDamageEffects.impact_style(25.0, K.HEI) == S.HEI \
		and VehicleDamageEffects.impact_style(30.0, K.AP) == S.KINETIC \
		and VehicleDamageEffects.impact_style(12.7, K.AP) == S.API
	check(inferred, "estilo del impacto: 12,7 API, 7,62 bala, quemadura de 25 mm HEI, rayón de 25 mm perforante, y por tipo pedido")
	var ifx := fx.impact_fx()
	var nodes := _count_nodes(fx)
	var p := Vector3(0.0, 1.5, -3.0)
	var coarse := ifx.coarse.count()
	var balls := ifx.balls_played
	fx.impact(p, Vector3.FORWARD, Vector3.BACK, 25.0, K.HEI)
	var hei_coarse := ifx.coarse.count() - coarse
	var hei_balls := ifx.balls_played - balls
	coarse = ifx.coarse.count()
	fx.impact(p, Vector3.FORWARD, Vector3.BACK, 25.0, K.APDS)
	var kinetic_coarse := ifx.coarse.count() - coarse
	await tree.process_frame
	var lit := ifx.balls_visible()
	# JUG-313: esquirlas y glóbulos pegados a la chapa; las chispas blancas son de HeBurstFx (test_he_burst).
	check(hei_coarse >= 12 and kinetic_coarse <= 12 and hei_balls >= 2 and lit and _count_nodes(fx) == nodes,
		"HEI: %d esquirlas, %d bolas; perforante: %d; bola visible %s; sin nodos nuevos" % [
			hei_coarse, hei_balls, kinetic_coarse, str(lit)])
	await _frames(270)
	check(not ifx.balls_visible(), "las bolas de destello (y los glóbulos pegados a la chapa) se apagan solas")
	# La quemadura de 25 mm que nadie reclamó se dibuja como HEI.
	fx.add_mark(v, Vector3(0.0, 1.2, -3.0), Vector3(0.0, 0.0, -1.0), 25.0, VehicleDamageEffects.MarkKind.SCORCH)
	await _frames(2)
	check(fx.impact_style_last == S.HEI, "la quemadura de 25 mm que se dibuja sola es un HEI (estilo %d)" % fx.impact_style_last)
	# El rebote de 25 mm deja el trazador volando con su color (sin enfriarse).
	var tracers := fx._sparks.count()
	fx.ricochet(p, Vector3.FORWARD, Vector3(0.0, -0.2, 1.0).normalized(), Vector3(0.0, 0.3, -1.0).normalized(), 25.0)
	check(fx._sparks.count() - tracers == 1, "el rebote de 25 mm deja su trazador volando (%d)" % (fx._sparks.count() - tracers))
	await _frames(90)


## JUG-231: las chispas rebotan en el suelo (un rayo por impacto) y no lo atraviesan; las lentas quedan quietas.
func _test_sparks_floor(fx: VehicleDamageEffects) -> void:
	await _frames(120)
	var ifx := fx.impact_fx()
	# Impacto a 1,2 m del suelo (y = 0) sobre una chapa que mira hacia abajo y afuera: las chispas van al suelo.
	fx.impact(Vector3(30.0, 1.2, 30.0), Vector3(0.0, -0.5, -1.0).normalized(), Vector3(0.0, 0.5, 1.0).normalized(), 25.0, ArmorPenetration.Kind.APDS)
	var lowest := INF
	var resting := 0
	for i in 50:
		await tree.process_frame
		# Solo las de este impacto (JUG-235: no las que siguen cayendo de impactos anteriores de la suite).
		for q in ifx.fine.positions():
			if Vector2(q.x - 30.0, q.z - 30.0).length() < 12.0:
				lowest = minf(lowest, q.y)
		for q in ifx.coarse.positions():
			if Vector2(q.x - 30.0, q.z - 30.0).length() < 12.0:
				lowest = minf(lowest, q.y)
		resting = maxi(resting, ifx.fine.resting_count() + ifx.coarse.resting_count())
	check(lowest > -0.05 and resting > 0, "las chispas no atraviesan el suelo (la más baja a %.2f m) y algunas quedan en el suelo (%d)" % [lowest, resting])


## JUG-233 y JUG-313: el HEI contra metal: el estallido de HeBurstFx (forma de chapa), glóbulos fundidos con estela de humo que
## caen y no atraviesan el suelo, y algunos pegados a la chapa ardiendo segundos; casi sin bocanada.
func _test_hei_on_metal(fx: VehicleDamageEffects) -> void:
	await _frames(240)
	var ifx := fx.impact_fx()
	var look := VehicleDamageEffects.impact_look(VehicleDamageEffects.ImpactStyle.HEI, 25.0)
	var bursts := fx.he_burst.played
	var globs := ifx.globs.count()
	# Con estela (como con un volumen de humo activo): cuenta las bocanadas.
	var trails := [0]
	var sink := func(_p: Vector3, _v: Vector3, _s: float = 1.0) -> void: trails[0] += 1
	ifx.trail_sink = sink
	fx.impact(Vector3(-20.0, 1.3, -20.0), Vector3.FORWARD, Vector3.BACK, 25.0, ArmorPenetration.Kind.HEI)
	var new_bursts := fx.he_burst.played - bursts
	var surface := fx.he_burst.last_surface
	var new_globs := ifx.globs.count() - globs
	var lowest := INF
	var stuck_lit := false
	for i in 120:
		await tree.process_frame
		for q in ifx.globs.positions():
			lowest = minf(lowest, q.y)
		if i == 90:
			stuck_lit = ifx.balls_visible()
	ifx.trail_sink = fx._glob_trail
	check(new_bursts == 1 and surface == HeBurstFx.Surface.METAL and new_globs >= 8 and trails[0] >= 10 and lowest > -0.05 and stuck_lit
		and look.puff_smoke < 0.5,
		"HEI contra metal: %d estallido con %d chispas, %d glóbulos fundidos con %d bocanadas de estela, ninguno bajo el suelo (%.2f m), pegados a la chapa ardiendo a 1,5 s: %s; humo %.2f (chico)" % [
			new_bursts, HeBurstFx.SPARKS, new_globs, trails[0], lowest, str(stuck_lit), look.puff_smoke])


## JUG-239: lo que se ve de los impactos, comparado con el video real: el destello del HEI amarillo naranja (núcleo con
## azul bajo: con el tonemap fílmico y el glow, un núcleo con azul alto se ve blanco), el perforante también amarillo
## pálido (no blanco azulado), chispas finas doradas y muchas (polvo de oro), y bocanada del HEI gris oscura (más hollín
## que humo claro) y chica. JUG-240: bola de 3 m o más (medio vehículo en el video), bocanada casi solo hollín (hasta
## 1 m), destello hasta 0,2 s; parte de las chispas finas pasó a las doradas gruesas (_impact_gold).
func _test_impact_colors_239() -> void:
	var hei := VehicleDamageEffects.impact_look(VehicleDamageEffects.ImpactStyle.HEI, 25.0)
	var apds := VehicleDamageEffects.impact_look(VehicleDamageEffects.ImpactStyle.KINETIC, 25.0)
	var core := VehicleDamageEffects.IMPACT_PHOTO_CORE_COLOR
	var cold := VehicleDamageEffects.IMPACT_PHOTO_COLD
	var spark := VehicleDamageEffects.IMPACT_SPARK_COLOR
	var light := VehicleDamageEffects.IMPACT_LIGHT_COLOR
	check(core.b < 0.5 and core.g < 0.85 and cold.b < cold.r * 0.7 and spark.b < 0.45 and light.b < 0.4
		and hei.fine >= 100 and apds.fine >= 180 and hei.puff_soot > hei.puff_smoke * 5.0 and hei.puff_m <= 1.0
		and hei.ball_s <= 0.1 and apds.warmth >= 0.2,
		"JUG-239: núcleo del flash amarillo (%s), perforante amarillo pálido (%s), chispas doradas (%s), luz naranja (%s), %d chispas finas en el HEI y %d en el perforante, bocanada gris oscura (hollín %.2f > humo %.2f, %.2f m), destello %.2f s" % [
			str(core), str(cold), str(spark), str(light), hei.fine, apds.fine, hei.puff_soot, hei.puff_smoke, hei.puff_m, hei.ball_s])


## JUG-233: Bradley invencible del laboratorio: todos los impactos se resuelven y se dibujan (marcas, rebote,
## perforación, atravesar, RPG) pero no hay daño a piezas, oruga, tripulantes, ni fuego, deflagración, explosión o
## destrucción; los botones DEV no lo rompen; «Reparar todo» borra las marcas; un Bradley nuevo nace invencible; al
## apagarlo vuelve a dañarse.
func _test_invulnerable() -> void:
	var lab: VehicleLab = (load("res://content/maps/labs/lab_vehicle.tscn") as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	lab.crew_size = 3
	tree.root.add_child(lab)
	await _frames(30)
	var v := lab.vehicle
	var model := v.damage_model
	lab.set_test_invulnerable(true)
	var xf := v.global_transform
	var outcomes := {}
	var exited := false
	var shots := 0
	for k in 60:
		var index := k % 5
		var target := xf * Vector3(-1.6, randf_range(0.5, 1.8), randf_range(-2.5, 2.5))
		var r := lab.test_shot(target + xf.basis * Vector3(-100.0, randf_range(-1.0, 3.0), randf_range(-30.0, 30.0)), target, index)
		shots += 1
		if r.has("outcome"):
			outcomes[int(r["outcome"])] = true
			exited = exited or bool(r.get("exited", false))
		if k % 6 == 0:
			await tree.physics_frame
	# Oruga y ruedas: tiros bajos.
	for k in 20:
		var low := xf * Vector3(-1.6, 0.35, randf_range(-2.5, 2.5))
		lab.test_shot(low + xf.basis * Vector3(-60.0, 0.0, 0.0), low, 4)
	# RPG.
	var before := lab.rockets.detonation_count
	var rpg_target := xf * Vector3(-1.72, 1.4, 0.2)
	lab.test_shot(rpg_target + xf.basis * Vector3(-100.0, 0.5, 0.0), rpg_target, 5)
	var frames := 0
	while lab.rockets.detonation_count == before and frames < 150:
		await tree.physics_frame
		frames += 1
	var rpg := lab.rockets.last_result
	var dev_ok := not model.dev_start_fire("fuel_upper") and not model.dev_ignite_ammo() and not model.dev_explode()
	await _frames(240)
	var whole := true
	for id: String in model.max_health:
		whole = whole and is_equal_approx(float(model.health[id]), float(model.max_health[id]))
	var crew_ok := true
	for role: String in model.crew.occupants.keys():
		var s := model.crew.occupant(role)
		crew_ok = crew_ok and s != null and s.health.current >= s.health.max_health and s.health.wounds.is_empty()
	var tracks_ok := not v.is_track_broken(0) and not v.is_track_broken(1)
	if not (whole and crew_ok and tracks_ok and dev_ok):
		for id: String in model.max_health:
			if not is_equal_approx(float(model.health[id]), float(model.max_health[id])):
				print("    dañado: %s %.1f/%.1f" % [id, float(model.health[id]), float(model.max_health[id])])
		for role: String in model.crew.occupants.keys():
			var s := model.crew.occupant(role)
			if s != null:
				print("    %s: %.1f/%.1f heridas %d" % [role, s.health.current, s.health.max_health, s.health.wounds.size()])
		print("    oruga %s, dev %s, fuegos %d" % [str(tracks_ok), str(dev_ok), model.fires.size()])
	var marks := lab.damage_effects.mark_count(v)
	var drew := lab.damage_effects.penetrations + lab.damage_effects.ricochets + lab.damage_effects.impacts
	check(whole and crew_ok and tracks_ok and model.fires.is_empty() and not model.destroyed and not model.cookoff
		and not model.exploded and model.cookoff_left <= 0.0 and dev_ok,
		"invencible: %d tiros y un RPG (%s): piezas y placas sanas, tripulantes sin heridas, oruga entera, sin fuego, deflagración ni explosión; los botones DEV no hacen nada" % [
			shots, rpg.get("outcome_name", "-")])
	check(marks > 0 and drew > 0 and outcomes.has(VehicleDamageModel.Outcome.PENETRATED),
		"invencible: los impactos se ven igual (%d marcas, %d impactos dibujados, resultados %s, atravesó: %s)" % [
			marks, drew, str(outcomes.keys()), str(exited)])
	lab.dev_repair_all()
	await _frames(3)
	var target_v := lab.spawn_target_bradley()
	check(lab.damage_effects.mark_count(v) == 0 and target_v.damage_model.invulnerable,
		"«Reparar todo» borra las marcas (%d) y un Bradley nuevo nace invencible" % lab.damage_effects.mark_count(v))
	# JUG-239: un 25 mm HEI que pega en el suelo al lado: tierra que salta, destello y chispas, sin la explosión de suelo
	# grande (ExplosionEffect); el daño lo resuelve igual el servicio (cuenta la explosión).
	var ground := xf * Vector3(-4.5, 0.0, 1.0)
	ground.y = VehicleLab.ground_height(ground.x, ground.z)
	var effect_before := lab.explosions.last_effect
	var count_before := lab.explosions.explosion_count
	var flashes_before := lab.projectiles.impact_effect.played
	lab.test_shot(ground + Vector3(-30.0, 25.0, 0.0), ground, 2)
	await tree.physics_frame
	var splash := lab.explosions.shell_splash
	var clods := splash.earth_count() if splash != null else 0
	check(clods >= ShellImpactEffect.EARTH_CLODS and lab.explosions.last_effect == effect_before
		and lab.explosions.explosion_count == count_before + 1 and lab.projectiles.impact_effect.played == flashes_before + 1,
		"JUG-239: 25 mm HEI en el suelo: %d terrones, destello del impacto (%d), sin explosión de suelo grande (%s), daño resuelto (%d explosión)" % [
			clods, lab.projectiles.impact_effect.played - flashes_before, str(lab.explosions.last_effect == effect_before),
			lab.explosions.explosion_count - count_before])
	lab.set_test_invulnerable(false)
	for k in 40:
		var target := xf * Vector3(-1.6, randf_range(0.6, 1.6), randf_range(-2.0, 2.0))
		lab.test_shot(target + xf.basis * Vector3(-50.0, 0.0, 0.0), target, 4)
	var hurt := false
	for id: String in model.max_health:
		hurt = hurt or float(model.health[id]) < float(model.max_health[id])
	check(hurt and not target_v.damage_model.invulnerable, "sin invencible, el mismo Bradley vuelve a dañarse")
	lab.queue_free()
	await _frames(3)


## JUG-235: VehicleVisibleSurface cruza segmentos con las mallas dibujadas (sin física), en la pose de ahora.
func _test_visible_surface_unit() -> void:
	var holder := Node3D.new()
	var model := Node3D.new()
	model.name = "Model"
	holder.add_child(model)
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.0, 1.0, 1.0)
	box.mesh = mesh
	model.add_child(box)
	tree.root.add_child(holder)
	holder.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(10.0, 0.0, 5.0))
	var surface := VehicleVisibleSurface.of(holder)
	# JUG-315: una pieza arrancada se queda sin malla y no tiene que fallar.
	var torn := MeshInstance3D.new()
	holder.add_child(torn)
	surface._meshes.append(torn)
	surface.queue_warm()
	var through := surface.crossings(torn.global_position + Vector3(-3.0, 0.1, 0.2), torn.global_position + Vector3(3.0, 0.1, 0.2))
	check(torn.mesh == null and through.size() == 2, "SUPERFICIE: una pieza sin malla no rompe la consulta (%d cruces)" % through.size())
	surface._meshes.erase(torn)
	torn.free()
	# La caja girada 90°: su lado de 2 m queda sobre z; el segmento por x cruza sus caras de x = 10 ± 0,5.
	var hits := surface.crossings(Vector3(8.0, 0.1, 5.2), Vector3(12.0, 0.1, 5.2))
	var ok := hits.size() == 2 and absf((hits[0]["position"] as Vector3).x - 9.5) < 0.001 		and absf((hits[1]["position"] as Vector3).x - 10.5) < 0.001 and (hits[0]["normal"] as Vector3).dot(Vector3.LEFT) > 0.99
	var near := surface.snap(Vector3(9.2, 0.1, 5.2), Vector3.RIGHT, 0.5, 0.5)
	var none := surface.crossings(Vector3(8.0, 2.0, 5.2), Vector3(12.0, 2.0, 5.2))
	check(ok and not near.is_empty() and absf((near["position"] as Vector3).x - 9.5) < 0.001 and none.is_empty(),
		"superficie visible: cruces con la malla girada y movida (%d, en x = %s), el más cercano a un punto en el aire y nada por arriba" % [
			hits.size(), str(hits.map(func(h: Dictionary) -> float: return snappedf((h["position"] as Vector3).x, 0.001)))])
	holder.queue_free()


## JUG-235: tiros directos del panel (Bradley invencible) desde seis direcciones: el efecto de entrada de rebotes y
## perforaciones nace sobre la chapa visible que cruza el tiro (< 3 cm), no sobre la colisión (que en partes está
## adentro y en partes sobresale), y ninguna marca queda a más de 3 cm de la malla, tampoco con la torreta girada.
func _test_visible_surface() -> void:
	var lab: VehicleLab = (load("res://content/maps/labs/lab_vehicle.tscn") as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	tree.root.add_child(lab)
	await _frames(30)
	lab.set_test_invulnerable(true)
	var fx := lab.damage_effects
	fx.impact_log_on = true
	var v := lab.vehicle
	var surface := VehicleVisibleSurface.of(v)
	var xf := v.global_transform
	# [mira local, de dónde viene (local)]
	var aims: Array = [
		[Vector3(-1.6, 1.3, 0.8), Vector3(-1.0, 0.05, 0.1)], [Vector3(1.6, 1.0, -1.2), Vector3(1.0, 0.05, -0.1)],
		[Vector3(0.4, 1.1, -3.2), Vector3(0.1, 0.1, -1.0)], [Vector3(-0.5, 1.2, 3.2), Vector3(-0.1, 0.1, 1.0)],
		[Vector3(0.3, 2.0, 1.6), Vector3(0.3, 1.0, 0.3)], [Vector3(-0.6, 2.4, -0.4), Vector3(-1.0, 0.15, 0.0)]]
	var entries := 0
	var worst := 0.0
	var worst_text := ""
	var shots := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 235
	for a: Array in aims:
		for k in 6:
			var local: Vector3 = (a[0] as Vector3) + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.15),
				rng.randf_range(-0.3, 0.3))
			var target := xf * local
			var from := target + xf.basis * (a[1] as Vector3).normalized() * 60.0
			var d := (target - from).normalized()
			fx.impact_log.clear()
			var r := lab.test_shot(from, target, [1, 3, 4][k % 3])
			shots += 1
			var outcome := int(r.get("outcome", -1))
			if (outcome != VehicleDamageModel.Outcome.RICOCHET and outcome != VehicleDamageModel.Outcome.PENETRATED) 					or fx.impact_log.is_empty():
				continue
			# Lo que el ojo ve tocar: el primer cruce del tiro con la malla dibujada, desde el tirador.
			var anchor: Vector3 = r.get("point", target)
			var hits := surface.crossings(from, anchor + d * 1.5)
			if hits.is_empty():
				continue
			entries += 1
			var miss := fx.impact_log[0].distance_to(hits[0]["position"] as Vector3)
			if miss > worst:
				worst = miss
				var inv := v.global_transform.affine_inverse()
				worst_text = "%s en %s, efecto %s, primer cruce %s, punto de la simulación %s" % [r.get("outcome_name", "-"),
					r.get("region", ""), inv * fx.impact_log[0], inv * (hits[0]["position"] as Vector3), inv * anchor]
		await tree.process_frame
	var marks := [0, 0.0]
	var measure := func() -> void:
		marks[0] = 0
		marks[1] = 0.0
		for decal: Variant in fx._marks.get(v.get_instance_id(), []):
			if not is_instance_valid(decal):
				continue
			var dc := decal as Decal
			var n := dc.global_transform.basis.y.normalized()
			# Una marca sobre un ladrillo llega hasta la chapa de atrás: su centro baja la mitad de eso.
			var center := dc.global_position + n * float(dc.get_meta("behind", 0.0)) * 0.5
			var near := surface.snap(center, -n, 0.5, 0.5)
			marks[0] += 1
			marks[1] = maxf(marks[1], center.distance_to(near["position"]) if not near.is_empty() else INF)
	measure.call()
	var placed: int = marks[0]
	var gap: float = marks[1]
	v.aim_angles(PI * 0.5, 0.0)
	await _frames(150)
	measure.call()
	check(entries >= 8 and worst < 0.03,
		"efectos sobre la chapa visible: %d entradas de rebotes y perforaciones (de %d tiros directos en 6 direcciones), la peor a %.3f m de donde el tiro cruza la malla dibujada%s" % [
			entries, shots, worst, "" if worst < 0.03 else " (%s)" % worst_text])
	check(placed >= 15 and gap < 0.03 and float(marks[1]) < 0.03,
		"marcas sobre la malla: %d, la peor a %.3f m; con la torreta girada 90°, la peor a %.3f m (las de la torreta giran con ella, las del casco no)" % [
			placed, gap, float(marks[1])])
	fx.impact_log_on = false
	lab.queue_free()
	await _frames(3)

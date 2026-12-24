extends SceneTree

## JUG-147: cuánto tarda armar un camino largo (lo que se rehace en cada paso al arrastrar un punto).
## Camino de asfalto de ~500 m con cuatro curvas; mide la curva, la malla sin daños y con 40 huecos, y un
## arrastre (mover un punto y rehacer con RoadNetwork, sin colisión, como en el creador).
## Uso: Godot --headless --path . --script res://tools/profile_roads.gd

func _initialize() -> void:
	var map := MapData.create(256, "perfil_caminos")
	for iz in map.side():
		for ix in map.side():
			var v := map.vertex_position(ix, iz)
			map.heights[map.index_of(ix, iz)] = sin(v.x * 0.05) * 1.5 + cos(v.z * 0.04) * 1.0
	var road := map.add_road(MapData.Road.KIND_ASPHALT, 6.0, PackedVector2Array([Vector2(-60, -60), Vector2(60, -50), Vector2(-60, 0), Vector2(60, 50), Vector2(-60, 60)]))
	var holes: Array[Vector4] = []
	for k in 40:
		holes.append(Vector4(-50.0 + k * 2.6, -59.0 + k * 0.22, 1.8, RoadBuilder.KIND_HOLE))
	var t := Time.get_ticks_usec()
	for k in 5:
		RoadPath.sample(road.points, RoadBuilder.FINE)
	print("[PERFIL] curva cada %.2f m: %.1f ms" % [RoadBuilder.FINE, (Time.get_ticks_usec() - t) / 5000.0])
	var probe := RoadBuilder._Build.new()
	probe.map = map
	probe.road = road
	probe.samples = RoadPath.sample(road.points, RoadBuilder.FINE)
	probe.rows = probe.samples.positions.size()
	probe.across = 2 * maxi(2, ceili(road.width / RoadBuilder.CELL))
	t = Time.get_ticks_usec()
	RoadBuilder._layout(probe)
	print("[PERFIL] planta de la rejilla fina (%d puntos): %.1f ms" % [probe.flat.size(), (Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	for k in 13000:
		map.height_at(Vector3(k * 0.01, 0, 3.0))
	print("[PERFIL] 13000 alturas del terreno: %.1f ms" % [(Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	var result: RoadBuilder.Result
	for k in 5:
		result = RoadBuilder.build(map, road)
	print("[PERFIL] malla sin daños (%.0f m, %d tramos): %.1f ms" % [RoadPath.sample(road.points).length(), result.segments.size(), (Time.get_ticks_usec() - t) / 5000.0])
	# JUG-149: lo que cuesta la banquina (el mismo camino sin ella).
	var bare := MapData.Road.new()
	bare.assign(road)
	bare.road_id = road.road_id
	bare.shoulder = 0.0
	t = Time.get_ticks_usec()
	for k in 5:
		RoadBuilder.build(map, bare)
	print("[PERFIL]   el mismo sin banquina: %.1f ms" % [(Time.get_ticks_usec() - t) / 5000.0])
	t = Time.get_ticks_usec()
	for k in 3:
		result = RoadBuilder.build(map, road, holes)
	print("[PERFIL] malla con 40 huecos: %.1f ms" % [(Time.get_ticks_usec() - t) / 3000.0])
	var net := RoadNetwork.new()
	root.add_child(net)
	net.build(map)
	t = Time.get_ticks_usec()
	for k in 10:
		road.points[2] = Vector2(-60 + k, 0)
		net.rebuild(road.road_id, true)
	print("[PERFIL] arrastre (mover un punto, malla liviana): %.1f ms por paso" % [(Time.get_ticks_usec() - t) / 10000.0])
	t = Time.get_ticks_usec()
	net.rebuild(road.road_id)
	print("[PERFIL] al soltar (malla buena): %.1f ms" % [(Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	var jobs := net.pending_scatter()
	net.flush_scatter()
	print("[PERFIL]   después, en los cuadros siguientes: pasto y piedras de %d tramos, %.1f ms en total" % [jobs, (Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	for k in 5:
		net.damage_at(Vector3(-40.0 + k * 20.0, 0, -58.0 + k * 1.6), 1.8)
	print("[PERFIL] un cráter nuevo en el camino (solo sus tramos): %.1f ms" % [(Time.get_ticks_usec() - t) / 5000.0])
	t = Time.get_ticks_usec()
	net._rebuild_chunks()
	print("[PERFIL]   de eso, los trozos sueltos (%d): %.1f ms" % [net.chunk_count(), (Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	RoadBuilder.build(map, road, net.damages, null, [1])
	print("[PERFIL]   de eso, un tramo fino: %.1f ms" % [(Time.get_ticks_usec() - t) / 1000.0])
	quit()

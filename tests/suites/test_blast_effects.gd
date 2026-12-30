extends TestSuite

## JUG-120 (D314): lo que se ve de las explosiones choca con el mundo y no lo atraviesa.
## - BE-01: SolidField marca sólido el interior y el contorno de una caja, deja libre el aire y bajo un
##   mapa de alturas todo es sólido; un barrido contra una pared de 20 cm se para antes de ella con la
##   normal hacia fuera.
## - (BE-02, la onda visible, se quitó en JUG-124: la onda dibujada costaba rendimiento.)
## - BE-03: el polvo lanzado contra una pared se queda dentro y desliza por el suelo sin hundirse.
## - BE-05 (JUG-122): los trocitos lanzados contra una pared no la atraviesan y caen al suelo, donde se
##   paran; los terrones de los chorros (con gravedad) tampoco se hunden.
## - BE-04: en el laboratorio de explosiones (sin GPU: bocanadas de respaldo), un 155 mm saca el destello,
##   los chorros de tierra y los trocitos; la cámara se sacude y todo se borra al acabar. Mide el coste de armar lo sólido.
## - SG-01 (JUG-138): con el dibujo volumétrico asignado (`visual_sink`), la granada de humo no dibuja la
##   caja: pasa el bote al humo (punto y segundos) y lo que tapa la vista sigue igual.
## - SG-02 (JUG-139): afuera, con `drift`, lo que tapa la vista se estira viento abajo desde el bote: a
##   los 20 s tapa una línea que cruza 7 m viento abajo y no una que cruza 5 m viento arriba.
## - SG-03 (JUG-218; antes JUG-140, 20 m): con el viento de los laboratorios, a los 50 s la pluma tapa de
##   través a 5, 15 y 25 m viento abajo y no a 35 ni 48 m; 4 m de humo junto al bote tapan y 4 m en la cola
##   no; es baja junto al bote y más alta viento abajo (cuña).
## - SG-04 (JUG-218): con el viento que gira (SmokeWind), la zona que tapa está donde el viento de cada
##   momento llevó cada bocanada (integrado aparte), no en la línea recta del viento medio.
## - SG-05 (JUG-218): al apagarse el bote la pluma se despega de él, sigue tapando viento abajo y después se va.
## - SW-01 (JUG-218): SmokeWind es determinista por semilla, acotado y gira a los dos lados.
## - BE-06 (JUG-137): la tierra que cae sin dibujarse golpea el suelo: muchos impactos, sobre el terreno
##   (o la casa), repartidos alrededor y a lo largo de más de un segundo.
## - BE-07 (JUG-187): con el terreno, las trincheras y las mallas fijas resueltos aparte (`fast_terrain`),
##   SolidField arma exactamente los mismos trozos que con la consulta completa de antes (salvo los que la
##   consulta vieja cortaba en MAX_SHAPES y perdía formas), también después de que un obús rompa una
##   trinchera sin borrarlo todo; y la consulta devuelve menos de un tercio de las formas.
## - BE-08 (JUG-187): el barrido que salta los trozos vacíos da el mismo punto y la misma normal que el barrido
##   celda a celda de antes en 400 tramos al azar (semilla fija) por lomas, trincheras y la casa; con el
##   presupuesto de lo sólido agotado, una consulta con `thrift` no arma trozos nuevos y lo avisa; con los armados, no.
## - BE-09 (JUG-187): un cráter junto a las trincheras rehace solo las celdas de sus plantas que tocó; la colisión
##   (alturas y pozos) y las caras de todas las plantas quedan idénticas a rehacerlo todo.
## - BE-10 (JUG-191): una malla densa (un tramo de camino con bordillo, miles de triángulos) marca exactamente las
##   mismas celdas rasterizada como antes (sin saltar celdas ya marcadas), con el salto, rearmada desde la caché
##   tras invalidar, y preparada en otro hilo (`thrift`: la consulta espera y avisa hasta que está).

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const SOLID_PROBE: GDScript = preload("res://tools/probe_solid_field.gd")
const HALF: float = 3.0
const HEIGHT: float = 3.0
const THICK: float = 0.2
const DOOR_HALF: float = 0.6
const DOOR_TOP: float = 2.1


func run() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	_build_room(world)
	for i in 3:
		await tree.physics_frame
	var solids := SolidField.new()
	solids.setup(world, 1)
	_check_field(solids)
	_check_dust(solids)
	_check_streaks(solids)
	await _check_smoke_sink(world)
	world.queue_free()
	await tree.process_frame
	await _check_in_lab()
	await _check_fast_terrain()
	await _check_dense_mesh()
	await _check_open_ground()
	await _check_styles()


## Habitación de 6 × 6 × 3 m con suelo, techo y una puerta en la pared +x; una pared suelta en z = 8;
## un mapa de alturas a 1 m en x = 20.
func _build_room(world: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	world.add_child(body)
	var t := THICK
	_box(body, Vector3(0, -t * 0.5, 0), Vector3(2 * HALF + 2 * t, t, 2 * HALF + 2 * t))
	_box(body, Vector3(0, HEIGHT + t * 0.5, 0), Vector3(2 * HALF + 2 * t, t, 2 * HALF + 2 * t))
	_box(body, Vector3(-HALF - t * 0.5, HEIGHT * 0.5, 0), Vector3(t, HEIGHT, 2 * HALF))
	_box(body, Vector3(0, HEIGHT * 0.5, -HALF - t * 0.5), Vector3(2 * HALF + 2 * t, HEIGHT, t))
	_box(body, Vector3(0, HEIGHT * 0.5, HALF + t * 0.5), Vector3(2 * HALF + 2 * t, HEIGHT, t))
	# Pared +x con la puerta: dos lados y el dintel.
	var side := HALF - DOOR_HALF
	_box(body, Vector3(HALF + t * 0.5, HEIGHT * 0.5, -DOOR_HALF - side * 0.5), Vector3(t, HEIGHT, side))
	_box(body, Vector3(HALF + t * 0.5, HEIGHT * 0.5, DOOR_HALF + side * 0.5), Vector3(t, HEIGHT, side))
	_box(body, Vector3(HALF + t * 0.5, (DOOR_TOP + HEIGHT) * 0.5, 0), Vector3(t, HEIGHT - DOOR_TOP, 2 * DOOR_HALF))
	# Pared suelta para el barrido.
	_box(body, Vector3(0, 1.5, 8), Vector3(0.2, 3, 4))
	var ground := StaticBody3D.new()
	world.add_child(ground)
	ground.position = Vector3(20, 0, 0)
	var shape := HeightMapShape3D.new()
	shape.map_width = 5
	shape.map_depth = 5
	var heights := PackedFloat32Array()
	heights.resize(25)
	heights.fill(1.0)
	shape.map_data = heights
	var collider := CollisionShape3D.new()
	collider.shape = shape
	ground.add_child(collider)


func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	body.add_child(collider)


func _check_field(solids: SolidField) -> void:
	var wall := solids.is_solid(Vector3(-HALF - 0.1, 1.5, 0))
	var air := not solids.is_solid(Vector3(0, 1.5, 0)) and not solids.is_solid(Vector3(0, 6, 0))
	var door := not solids.is_solid(Vector3(HALF + 0.1, 1.0, 0))
	var under := solids.is_solid(Vector3(20, 0.5, 0)) and solids.is_solid(Vector3(20, 0.05, 0)) and not solids.is_solid(Vector3(20, 1.6, 0))
	var stop := solids.sweep(Vector3(-1, 1.5, 8), Vector3(2, 0, 0))
	var stopped := stop.x < -0.1 and solids.hit_normal.is_equal_approx(Vector3.LEFT)
	check(wall and air and door and under and stopped,
		"BE-01: pared %s, aire libre %s, puerta libre %s, bajo el mapa de alturas %s; barrido contra la pared parado en x = %.2f (normal %s)" % [
		wall, air, door, under, stop.x, solids.hit_normal])


func _check_dust(solids: SolidField) -> void:
	var dust := DustPuffs.new()
	dust.solids = solids
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	dust.add(Vector3(0, 1.5, 0), Vector3(-25, 0, 0), 2.0, Vector2(1, 2), Color.GRAY, 1.0, rng)
	dust.add(Vector3(0, 0.4, 1), Vector3(0, -12, -6), 2.0, Vector2(1, 2), Color.GRAY, 1.0, rng)
	var lowest := INF
	var leftmost := INF
	for i in 90:
		dust.step(1.0 / 60.0)
		var positions: PackedVector3Array = dust.get("_position")
		leftmost = minf(leftmost, positions[0].x)
		lowest = minf(lowest, positions[1].y)
	check(leftmost > -HALF and lowest > 0.0, "BE-03: polvo contra la pared hasta x = %.2f (pared en %.1f); contra el suelo hasta y = %.2f" % [
		leftmost, -HALF, lowest])
	dust.free()


func _check_streaks(solids: SolidField) -> void:
	var streaks := EjectaStreaks.new()
	streaks.solids = solids
	for i in 20:
		streaks.add(Vector3(0, 1.0 + i * 0.05, -1.0 + i * 0.1), Vector3(-30, 4, 0), 5.0, 0.1, Color.BLACK)
	var jets := DustPuffs.new()
	jets.solids = solids
	jets.gravity = 7.5
	jets.lift = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	jets.add(Vector3(1, 2.5, 0), Vector3(2, -15, 0), 4.0, Vector2(1, 2), Color.BLACK, 1.0, rng)
	var leftmost := INF
	var lowest := INF
	var jet_low := INF
	for f in 120:
		streaks.step(1.0 / 60.0)
		jets.step(1.0 / 60.0)
		var positions: PackedVector3Array = streaks.positions()
		for p in positions:
			leftmost = minf(leftmost, p.x)
			lowest = minf(lowest, p.y)
		jet_low = minf(jet_low, (jets.get("_position") as PackedVector3Array)[0].y)
	var stopped := streaks.resting_count()
	check(leftmost > -HALF and lowest > 0.0 and stopped >= 15 and jet_low > 0.0,
		"BE-05: trocitos contra la pared hasta x = %.2f (pared en %.1f), nunca bajo el suelo (y mín. %.2f), %d de 20 parados; terrón con gravedad hasta y = %.2f" % [
		leftmost, -HALF, lowest, stopped, jet_low])
	streaks.free()
	jets.free()


func _check_smoke_sink(world: Node3D) -> void:
	var clock := SimulationClock.new()
	var service := SmokeService.new()
	world.add_child(clock)
	world.add_child(service)
	var effects := Node3D.new()
	world.add_child(effects)
	service.setup(clock, effects)
	var calls: Array = []
	service.visual_sink = func(at: Vector3, seconds: float) -> void: calls.append([at, seconds])
	service.add_cloud(Vector3(30, 0, 30))
	clock.tick += roundi(SmokeService.GROW_SECONDS * SimulationClock.TICKS_PER_SECOND)
	var blocks := service.blocks(Vector3(30, 1, 20), Vector3(30, 1, 40))
	var sent := calls.size() == 1 and (calls[0][0] as Vector3).is_equal_approx(Vector3(30, 0, 30)) 		and is_equal_approx(calls[0][1], SmokeService.LAST_SECONDS)
	check(sent and effects.get_child_count() == 0 and blocks,
		"SG-01: granada de humo con dibujo volumétrico: bote pasado %s (%s), cajas dibujadas %d, tapa la vista %s" % [
		sent, calls, effects.get_child_count(), blocks])
	# JUG-218: viento fijo para medir la pluma recta (SmokeWind.variation 0); SG-04 la mide con el que gira.
	SmokeWind.variation = 0.0
	# SG-02: viento hacia +x a 0,35 m/s.
	service.drift = Vector3(0.35, 0, 0)
	service.add_cloud(Vector3(60, 0, 30))
	clock.tick += roundi(20.0 * SimulationClock.TICKS_PER_SECOND)
	service._physics_process(0.0)
	var downwind := service.blocks(Vector3(67, 1, 20), Vector3(67, 1, 40))
	var upwind := service.blocks(Vector3(55, 1, 20), Vector3(55, 1, 40))
	check(downwind and not upwind,
		"SG-02: la nube de afuera se estira viento abajo: tapa 7 m viento abajo %s, 5 m viento arriba %s" % [
		downwind, upwind])
	service.queue_free()
	clock.queue_free()
	await _check_plume(world)
	SmokeWind.variation = 1.0
	await _check_plume_follows_wind(world)
	effects.queue_free()


## JUG-218: SG-03 y SG-05, la pluma del dibujo (dibujos/humo.png) con el viento de los laboratorios
## (SmokeFluid.DEFAULT_WIND × WHITE_DRIFT, ~1,4 m/s hacia +x) y sin giro.
func _check_plume(world: Node3D) -> void:
	var clock := SimulationClock.new()
	var service := SmokeService.new()
	world.add_child(clock)
	world.add_child(service)
	service.setup(clock)
	service.drift = Vector3(SmokeFluid.DEFAULT_WIND.length() * SmokeFluid.WHITE_DRIFT, 0, 0)
	var bote := Vector3(200, 0, 30)
	service.add_cloud(bote)
	clock.tick += roundi(50.0 * SimulationClock.TICKS_PER_SECOND)
	service._physics_process(0.0)
	# Líneas de 60 m de través a 1,2 m de alto, a 5/15/25/35/48 m viento abajo, y tramos de 4 m a lo largo.
	var across: Array[bool] = []
	for d in [5.0, 15.0, 25.0, 35.0, 48.0]:
		across.append(service.blocks(bote + Vector3(d, 1.2, -30), bote + Vector3(d, 1.2, 30)))
	var near_4 := service.blocks(bote + Vector3(2, 1.2, 0), bote + Vector3(6, 1.2, 0))
	var tail_4 := service.blocks(bote + Vector3(32, 1.2, 0), bote + Vector3(36, 1.2, 0))
	var low_near := service.is_smoky(bote + Vector3(4, 1.0, 0)) and not service.is_smoky(bote + Vector3(4, 4.5, 0))
	var high_far := service.is_smoky(bote + Vector3(18, 5.0, 0))
	check(across[0] and across[1] and across[2] and not across[3] and not across[4] and near_4 and not tail_4
			and low_near and high_far,
		"SG-03: pluma de ~40 m a los 50 s: tapa de través a 5/15/25/35/48 m %s (densa hasta ~20 m, media a 25 m, tenue a 35 m, nada a 48 m); 4 m junto al bote %s, 4 m en la cola %s; baja junto al bote %s y más alta viento abajo %s" % [
		across, near_4, tail_4, low_near, high_far])
	# SG-05: el bote se apaga (LAST_SECONDS): la pluma se despega del bote, sigue viajando y se deshace.
	clock.tick += roundi((SmokeService.LAST_SECONDS - 50.0 + 12.0) * SimulationClock.TICKS_PER_SECOND)
	service._physics_process(0.0)
	var left_bote := not service.is_smoky(bote + Vector3(2, 1.0, 0))
	var still_far := service.blocks(bote + Vector3(25, 1.2, -30), bote + Vector3(25, 1.2, 30))
	clock.tick += roundi(40.0 * SimulationClock.TICKS_PER_SECOND)
	service._physics_process(0.0)
	var gone := service._clouds.is_empty()
	check(left_bote and still_far and gone,
		"SG-05: 12 s después de apagarse el bote ya no hay humo junto a él %s y sigue tapando a 25 m %s; 40 s más tarde la nube ya no existe %s" % [
		left_bote, still_far, gone])
	service.queue_free()
	clock.queue_free()
	await tree.process_frame


## JUG-218: SG-04, con el viento que gira (SmokeWind) la zona que tapa sigue a cada bocanada: el centro de la
## pluma a ~18 m recorridos está donde la llevó el viento de cada momento (integrado aparte, aquí), corrido de
## la línea recta del viento medio; allí hay humo espeso y en el punto simétrico del otro lado no.
## SW-01: SmokeWind es determinista por semilla, gira como mucho SWING_DEG + FLUTTER_DEG y cambia de lado.
func _check_plume_follows_wind(world: Node3D) -> void:
	SmokeWind.seed = 7
	var yaws := PackedFloat32Array()
	for k in 400:
		yaws.append(SmokeWind.yaw_at(k * 0.5))
	var again := absf(SmokeWind.yaw_at(37.0) - yaws[74]) < 0.00001
	SmokeWind.seed = 8
	var other := absf(SmokeWind.yaw_at(37.0) - yaws[74]) > 0.001
	var bound := deg_to_rad(SmokeWind.SWING_DEG + SmokeWind.FLUTTER_DEG) + 0.0001
	var within := true
	var lowest := 0.0
	var highest := 0.0
	for y in yaws:
		within = within and absf(y) <= bound
		lowest = minf(lowest, y)
		highest = maxf(highest, y)
	check(again and other and within and highest > 0.1 and lowest < -0.1,
		"SW-01: viento que gira: misma semilla igual %s, otra semilla distinto %s, dentro de ±%.0f° %s, gira a los dos lados (%.0f° a %.0f°)" % [
		again, other, rad_to_deg(bound), within, rad_to_deg(lowest), rad_to_deg(highest)])
	SmokeWind.seed = 7
	var clock := SimulationClock.new()
	var service := SmokeService.new()
	world.add_child(clock)
	world.add_child(service)
	service.setup(clock)
	var drift := Vector3(1.4, 0, 0)
	service.drift = drift
	var bote := Vector3(300, 0, 30)
	service.add_cloud(bote)
	var start := clock.tick
	# El momento de la pluma más torcida entre 20 y 55 s (paso de 1 s): bocanada de ~18 m recorridos.
	var best := Vector3.ZERO
	var best_lateral := 0.0
	var best_tick := start
	var t := start
	while t < start + 55 * SimulationClock.TICKS_PER_SECOND:
		t += SimulationClock.TICKS_PER_SECOND
		if t < start + 20 * SimulationClock.TICKS_PER_SECOND:
			continue
		var point := _parcel_at(drift, start, t, 18.0)
		if absf(point.z) > absf(best_lateral):
			best_lateral = point.z
			best = point
			best_tick = t
	clock.tick = best_tick
	service._physics_process(0.0)
	var at := bote + best + Vector3.UP * 1.5
	var mirror := bote + Vector3(best.x, 1.5, -best.z)
	var here := service.is_smoky(at)
	var not_there := not service.is_smoky(mirror)
	var half_width := SmokeService.plume_width(18.0) * 0.5
	check(absf(best_lateral) > half_width + 0.5 and here and not_there,
		"SG-04: a los %.0f s la pluma se curvó %.1f m de la línea del viento medio a ~18 m (medio ancho %.1f m): humo espeso donde la llevó el viento %s, no del otro lado %s" % [
		(best_tick - start) / float(SimulationClock.TICKS_PER_SECOND), best_lateral, half_width, here, not_there])
	service.queue_free()
	clock.queue_free()
	SmokeWind.seed = 1
	await tree.process_frame


## Dónde está (respecto del bote) la bocanada que lleva `travelled` m recorridos en el tick `now`, si nació
## en un bote encendido en `start` con viento medio `drift` (integración fina de SmokeWind, aparte de
## SmokeService; mismo PLUME_SPEED y chorro).
func _parcel_at(drift: Vector3, start: int, now: int, travelled: float) -> Vector3:
	var offset := Vector3.ZERO
	var path := 0.0
	var dt := 1.0 / SimulationClock.TICKS_PER_SECOND
	var tick := now
	var jet := SmokeWind.apply(drift, now * dt).normalized() * SmokeService.PLUME_JET_M
	while tick > start:
		var w := SmokeWind.apply(drift, (tick - 0.5) * dt)
		offset += w * dt
		path += w.length() * dt
		tick -= 1
		if path * SmokeService.PLUME_SPEED + SmokeService.PLUME_JET_M >= travelled:
			break
	return offset * SmokeService.PLUME_SPEED + jet



func _check_in_lab() -> void:
	MapLab.pending_map = MapLab.explosion_lab_map()
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var rig := lab.tactical_camera
	rig.center_on(Vector3(10, 0, 18))
	var point := lab.map.on_ground(Vector3(10, 0, 10))
	var built_before := lab.solids.chunks_built
	var usec_before := lab.solids.build_usec
	var t0 := Time.get_ticks_usec()
	lab.explosions.detonate(ARTILLERY_155, point)
	var spawn_usec := Time.get_ticks_usec() - t0
	var effect := lab.explosions.last_effect
	var impacts_planned: int = effect.impacts.count() if effect != null else 0
	var hits: Array[Vector3] = []
	var hit_times: Array[float] = []
	var clock := [0.0]
	if effect != null:
		effect.impacts.impact_sink = func(at: Vector3, _size: float, _velocity: Vector3) -> void:
			hits.append(at)
			hit_times.append(clock[0])
	var has_parts := effect != null and effect.flash != null and effect.jets.count() > 0 and effect.streaks.count() > 0
	var max_shake := 0.0
	var ring_dust := 0
	var max_frame_usec := 0
	var max_solid_usec := 0
	for i in 60 * 20:
		var f0 := Time.get_ticks_usec()
		var s0 := lab.solids.build_usec
		await tree.process_frame
		max_frame_usec = maxi(max_frame_usec, Time.get_ticks_usec() - f0)
		max_solid_usec = maxi(max_solid_usec, lab.solids.build_usec - s0)
		max_shake = maxf(max_shake, rig.shake_strength())
		clock[0] += lab.get_process_delta_time()
		if is_instance_valid(effect) and is_instance_valid(effect.jets):
			ring_dust = maxi(ring_dust, effect.jets.count())
		if not is_instance_valid(effect):
			break
	var gone := not is_instance_valid(effect)
	check(has_parts and max_shake > 0.05 and ring_dust > 40 and gone,
		"BE-04: 155 mm en el laboratorio: destello, chorros y trocitos %s; sacudida máx. %.2f m; bocanadas máx. %d; se borra al acabar %s" % [
		has_parts, max_shake, ring_dust, gone])
	var off_ground := 0
	var farthest := 0.0
	for at in hits:
		if absf(at.y - lab.map.height_at(at)) > 0.75 and not lab.solids.is_solid(at + Vector3.DOWN * 0.3):
			off_ground += 1
		farthest = maxf(farthest, Vector2(at.x - point.x, at.z - point.z).length())
	var span: float = (float(hit_times.max()) - float(hit_times.min())) if hits.size() > 1 else 0.0
	check(impacts_planned >= 50 and hits.size() >= impacts_planned * 0.8 and off_ground == 0 and farthest > 8.0 and farthest < 45.0 and span > 1.0,
		"BE-06: tierra que cae: %d impactos previstos, %d golpes (%d fuera del suelo), el más lejano a %.1f m, entre el primero y el último %.1f s" % [
		impacts_planned, hits.size(), off_ground, farthest, span])
	print("  [medida] gas y efecto al detonar %.1f ms" % (lab.explosions.last_effect_usec / 1000.0))
	print("  [medida] detonar (daño, metralla, cráter y efecto) %.1f ms; lo sólido: %d trozos en %.1f ms (peor cuadro %.1f ms); peor cuadro entero %.1f ms" % [
		spawn_usec / 1000.0, lab.solids.chunks_built - built_before, (lab.solids.build_usec - usec_before) / 1000.0,
		max_solid_usec / 1000.0, max_frame_usec / 1000.0])
	await h.dispose()


func _check_fast_terrain() -> void:
	MapLab.pending_map = SOLID_PROBE.probe_map(128)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	for i in 30:
		await tree.physics_frame
	var solids := lab.solids
	var box := AABB(Vector3(-16, -6, -16), Vector3(32, 16, 32))
	var keys: Array[Vector3i] = []
	for z in range(-4, 4):
		for y in range(-2, 3):
			for x in range(-4, 4):
				keys.append(Vector3i(x, y, z))
	var cold: Dictionary = SOLID_PROBE.compare(solids, box)
	_check_sweep(solids)
	var hits_ratio := float(cold["fast_hits"]) / maxf(1.0, float(cold["reference_hits"]))
	# Cachés calientes; un obús rompe la trinchera; sin invalidate_all, lo armado debe seguir igual a la referencia.
	for key in keys:
		solids.chunk_bytes(key)
	lab.explosions.detonate(ARTILLERY_155, lab.map.on_ground(Vector3(-5, 0, -8)))
	for i in 240:
		await tree.physics_frame
	var warm: Array[PackedByteArray] = []
	for key in keys:
		warm.append(solids.chunk_bytes(key).duplicate())
	solids.fast_terrain = false
	solids.invalidate_all()
	var after_different := 0
	for k in keys.size():
		solids.last_build_truncated = false
		var reference := solids.chunk_bytes(keys[k])
		if reference != warm[k] and not solids.last_build_truncated:
			after_different += 1
	solids.fast_terrain = true
	solids.invalidate_all()
	_check_partial_cut(lab)
	check(int(cold["different"]) == 0 and after_different == 0 and int(cold["solid"]) > 50 and hits_ratio < 0.34,
		"BE-07: trozos distintos %d de %d (con algo %d; %d cortados por la consulta vieja), tras el obús %d; formas de la consulta %d -> %d (%.0f %%)" % [
		cold["different"], cold["chunks"], cold["solid"], cold["truncated"], after_different,
		cold["reference_hits"], cold["fast_hits"], hits_ratio * 100.0])
	await h.dispose()


func _check_sweep(solids: SolidField) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201
	var mismatches := 0
	var hits := 0
	for n in 400:
		var from := Vector3(rng.randf_range(-24, 24), rng.randf_range(-1, 6), rng.randf_range(-24, 24))
		var move := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 0.6), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.3, 14.0)
		var got := solids.sweep(from, move)
		var got_normal := solids.hit_normal
		var want := _reference_sweep(solids, from, move)
		if got != want or got_normal != solids.hit_normal:
			mismatches += 1
		if got_normal != Vector3.ZERO:
			hits += 1
	solids.frame_budget_usec = 1
	solids.invalidate_all()
	solids.chunk_bytes(Vector3i(0, 0, 0))
	var exhausted := not solids.budget_left()
	solids.thrift(true)
	solids.is_solid(Vector3(1, 1, 1))
	var built := not solids.thrift(false)
	solids.thrift(true)
	solids.is_solid(Vector3(41, 1, 1))
	var unbuilt := solids.thrift(false) and not solids._chunks.has(SolidField.cell_of(Vector3(41, 1, 1)) / SolidField.CHUNK)
	solids.frame_budget_usec = 0
	check(mismatches == 0 and hits > 40 and exhausted and built and unbuilt,
		"BE-08: barridos distintos del de antes %d de 400 (%d chocan); presupuesto agotado %s, trozo armado %s, sin armar %s" % [
		mismatches, hits, exhausted, built, unbuilt])


## El barrido de antes (JUG-135), celda a celda; hit_normal queda en `solids` como en SolidField.sweep.
func _reference_sweep(solids: SolidField, from: Vector3, delta: Vector3) -> Vector3:
	var normal := Vector3.ZERO
	var length := delta.length()
	if length <= 0.0:
		solids.hit_normal = normal
		return from
	var steps := maxi(1, ceili(length / SolidField.CELL))
	var step := delta / float(steps)
	var point := from
	for i in steps:
		var next := point + step
		if not solids.is_solid(next):
			point = next
			continue
		var moved := point
		for axis in 3:
			if step[axis] == 0.0:
				continue
			var trial := moved
			trial[axis] += step[axis]
			if solids.is_solid(trial):
				normal[axis] = -signf(step[axis])
				step[axis] = 0.0
			else:
				moved = trial
		point = moved
		if step == Vector3.ZERO:
			break
	solids.hit_normal = normal.normalized() if normal != Vector3.ZERO else normal
	return point


func _check_partial_cut(lab: MapLab) -> void:
	var terrain := lab.terrain
	var made := 0
	var partial_before := terrain.partial_cut_rebuilds
	for at: Vector3 in [Vector3(-9.5, 0, -9.2), Vector3(1.5, 0, -2.6), Vector3(11.8, 0, -4.4)]:
		if lab.craters.make_crater("BE09-%d" % made, lab.map.on_ground(at), 2.2, 0.8):
			made += 1
	var partial := terrain.partial_cut_rebuilds - partial_before
	# JUG-291: los surcos de un vehículo suben a la colisión con demora; se cierran antes de comparar.
	if lab.terrain_ruts != null:
		lab.terrain_ruts.flush()
	var collision := terrain._collision.duplicate()
	var faces: Array[PackedVector3Array] = []
	for entry: Dictionary in terrain._cut_cache:
		faces.append((entry.get("faces", PackedVector3Array()) as PackedVector3Array).duplicate())
	terrain._update_collision(Rect2i())
	var same_faces := faces.size() == terrain._cut_cache.size()
	if same_faces:
		for k in faces.size():
			if faces[k] != terrain._cut_cache[k]["faces"]:
				same_faces = false
	check(made >= 1 and partial > 0 and collision == terrain._collision and same_faces,
		"BE-09: %d cráteres junto a las plantas (%d plantas rehechas en parte); colisión igual a rehacer todo %s; caras de %d plantas iguales %s" % [
		made, partial, collision == terrain._collision, faces.size(), same_faces])


## Tramo de 12 × 6 m con ondas y un bordillo vertical: ~9500 triángulos en un ConcavePolygonShape3D.
func _dense_mesh_body() -> StaticBody3D:
	var faces := PackedVector3Array()
	var step := 0.125
	var nx := 96
	var nz := 48
	var height := func(x: float, z: float) -> float:
		return 0.3 + 0.12 * sin(x * 1.7) * cos(z * 2.3) + 0.04 * sin(x * 7.1 + z * 5.3)
	for iz in nz:
		for ix in nx:
			var x0 := -6.0 + ix * step
			var z0 := -3.0 + iz * step
			var p00 := Vector3(x0, height.call(x0, z0), z0)
			var p10 := Vector3(x0 + step, height.call(x0 + step, z0), z0)
			var p01 := Vector3(x0, height.call(x0, z0 + step), z0 + step)
			var p11 := Vector3(x0 + step, height.call(x0 + step, z0 + step), z0 + step)
			faces.append_array([p00, p10, p11, p00, p11, p01])
	for ix in nx:
		var x0 := -6.0 + ix * step
		var a := Vector3(x0, -0.2, 3.0)
		var b := Vector3(x0 + step, -0.2, 3.0)
		faces.append_array([a, b, Vector3(x0 + step, 0.6, 3.0), a, Vector3(x0 + step, 0.6, 3.0), Vector3(x0, 0.6, 3.0)])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = Vector3(1.3, 0.0, -0.7)
	return body


func _check_dense_mesh() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	world.add_child(_dense_mesh_body())
	for i in 3:
		await tree.physics_frame
	# El primer trozo toca la malla: al armarlo, el campo anota el cuerpo como malla fija y todos los demás se
	# resuelven por _mesh_pass, en todas las variantes por igual.
	var keys: Array[Vector3i] = [Vector3i.ZERO]
	for z in range(-2, 2):
		for y in range(-1, 1):
			for x in range(-2, 3):
				if Vector3i(x, y, z) != Vector3i.ZERO:
					keys.append(Vector3i(x, y, z))
	var t0 := Time.get_ticks_usec()
	SolidField.raster_skip = false
	var reference := _mesh_chunks(world, keys)
	SolidField.raster_skip = true
	var reference_usec := Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	var skipped := _mesh_chunks(world, keys)
	var skipped_usec := Time.get_ticks_usec() - t0
	# La misma malla, el mismo campo: invalidar y rearmar sale de la caché de celdas.
	var cached_field := SolidField.new()
	cached_field.setup(world, 1)
	cached_field.chunk_bytes(keys[0])
	cached_field.invalidate_all()
	for key in keys:
		cached_field.chunk_bytes(key)
	cached_field.invalidate_all()
	var cached: Array[PackedByteArray] = []
	for key in keys:
		cached.append(cached_field.chunk_bytes(key).duplicate())
	# En otro hilo: cada consulta con `thrift` avisa mientras la malla no está y se repite cuadros después.
	var threaded_field := SolidField.new()
	threaded_field.setup(world, 1)
	var threaded: Array[PackedByteArray] = []
	var waits := 0
	for key in keys:
		var bytes := PackedByteArray()
		# Hasta 20 s de reloj (con --fixed-fps los cuadros pasan más deprisa que el hilo).
		var started := Time.get_ticks_msec()
		while Time.get_ticks_msec() - started < 20000:
			threaded_field.thrift(true, false)
			bytes = threaded_field.chunk_bytes(key).duplicate()
			if not threaded_field.thrift(false):
				break
			waits += 1
			await tree.process_frame
		threaded.append(bytes)
	var solid := 0
	var differ := [0, 0, 0]
	for k in keys.size():
		if reference[k].count(1) > 0:
			solid += 1
		for v in 3:
			var other: PackedByteArray = [skipped, cached, threaded][v][k]
			if other != reference[k]:
				differ[v] += 1
	world.queue_free()
	await tree.process_frame
	check(solid >= 8 and differ == [0, 0, 0] and waits > 0,
		"BE-10: %d trozos (%d con algo) de una malla densa; distintos de rasterizar como antes: con el salto %d, desde la caché %d, en otro hilo %d (%d esperas); antes %.0f ms, con el salto %.0f ms" % [
		keys.size(), solid, differ[0], differ[1], differ[2], waits, reference_usec / 1000.0, skipped_usec / 1000.0])


## Trozos de `keys` armados en un campo nuevo sobre `world` (sin presupuesto ni hilos), con la malla ya anotada.
func _mesh_chunks(world: Node3D, keys: Array[Vector3i]) -> Array[PackedByteArray]:
	var field := SolidField.new()
	field.setup(world, 1)
	field.chunk_bytes(keys[0])
	field.invalidate_all()
	var out: Array[PackedByteArray] = []
	for key in keys:
		out.append(field.chunk_bytes(key).duplicate())
	return out


## JUG-247: la onda de polvo del impacto chico solo sale sobre el terreno abierto: sí en el medio del terreno, no al pie
## de una pared, ni encima de una caja en alto, ni en un piso con aire debajo.
func _check_open_ground() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	var ground := StaticBody3D.new()
	world.add_child(ground)
	var shape := HeightMapShape3D.new()
	shape.map_width = 13
	shape.map_depth = 13
	var heights := PackedFloat32Array()
	heights.resize(169)
	heights.fill(0.0)
	shape.map_data = heights
	var collider := CollisionShape3D.new()
	collider.shape = shape
	ground.add_child(collider)
	var body := StaticBody3D.new()
	world.add_child(body)
	_box(body, Vector3(2.0, 1.5, 0.0), Vector3(0.2, 3.0, 4.0))
	_box(body, Vector3(-3.0, 0.5, 0.0), Vector3(1.0, 1.0, 1.0))
	_box(body, Vector3(0.0, 2.0, 4.0), Vector3(3.0, 0.2, 3.0))
	for i in 3:
		await tree.physics_frame
	var solids := SolidField.new()
	solids.setup(world, 1)
	var service := ExplosionService.new()
	service.solids = solids
	var open := service.on_open_ground(Vector3(-0.5, 0.05, -3.5))
	var wall_base := service.on_open_ground(Vector3(1.8, 0.05, 0.0))
	var crate := service.on_open_ground(Vector3(-3.0, 1.05, 0.0))
	var slab := service.on_open_ground(Vector3(0.0, 2.15, 4.0))
	check(open and not wall_base and not crate and not slab,
		"JUG-247: onda de polvo en terreno abierto %s; al pie de una pared %s, sobre una caja %s, en un piso en alto %s" % [
			open, wall_base, crate, slab])
	service.free()
	world.queue_free()
	await tree.process_frame


## JUG-259 (video de artillería en cámara lenta): las explosiones grandes eligen una de diez formas (JUG-282) con su
## semilla visual, sin repetir las últimas; las chicas, siempre la de siempre. La mariposa tira los chorros hacia los dos costados de un eje y la
## columna los tira casi derechos. El fluido (sin GPU no corre, pero arma sus chorros igual) agrega lóbulos de hollín
## y una columna que sube derecho hasta cerca del alto pedido.
func _check_styles() -> void:
	var probe := ExplosionEffect.new()
	var counts := PackedInt32Array()
	counts.resize(ExplosionEffect.STYLE_NAMES.size())
	var recent: Array[int] = []
	var repeats := 0
	var columns := 0
	var root155 := pow(ARTILLERY_155.visual_kg(), 1.0 / 3.0)
	for i in 400:
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + i * 7919
		probe._choose_style(ARTILLERY_155.visual_kg(), root155, rng)
		counts[probe.style] += 1
		repeats += 1 if recent.has(probe.style) else 0
		recent.append(probe.style)
		if recent.size() > ExplosionEffect.NO_REPEAT:
			recent.pop_front()
		if probe.column_m > 0.0:
			columns += 1
	var all_styles := true
	for c in counts:
		all_styles = all_styles and c >= 400 * 0.06
	check(all_styles and repeats == 0 and columns > 50 and columns < 200,
		"JUG-282: el 155 elige entre las diez formas (%s), sin repetir las tres últimas, y %d de 400 llevan columna blanca" % [str(counts), columns])
	var mortar82: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_mortar_82.tres")
	var small := {}
	var small_ok := true
	for i in 200:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + i
		probe._choose_style(mortar82.visual_kg(), pow(mortar82.visual_kg(), 1.0 / 3.0), rng)
		small[probe.style] = true
		small_ok = small_ok and probe.column_m == 0.0 and ExplosionEffect.SMALL_STYLE_WEIGHTS[probe.style] > 0.0
	check(small_ok and small.size() == 7, "JUG-282: el mortero de 82 (%.1f kg visuales) usa siete formas, sin las de proyectil grande ni columna" % mortar82.visual_kg())
	var grenade: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_m67.tres")
	probe._choose_style(grenade.visual_kg(), 0.5, RandomNumberGenerator.new())
	check(probe.style == ExplosionEffect.Style.FAN and probe.column_m == 0.0, "JUG-282: la granada, siempre la de siempre")
	var m120: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_mortar_120.tres")
	var a152: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_artillery_152.tres")
	check(is_equal_approx(m120.visual_kg(), 6.8) and is_equal_approx(m120.visual_spread, 1.6) and a152.visual_kg() > 10.0 and is_equal_approx(a152.charge_kg, 6.8) and is_equal_approx(m120.charge_kg, 2.2),
		"JUG-282: el de 120 se ve como el 152 de antes, el 152 más grande, y el daño de los dos no cambia")
	probe.free()
	# Chorros de la mariposa y de la columna.
	var parent := Node3D.new()
	tree.root.add_child(parent)
	ExplosionEffect.forced_style = ExplosionEffect.Style.BUTTERFLY
	var butterfly := ExplosionEffect.spawn(parent, Vector3(0, 0, 0), ARTILLERY_155, null, 77)
	var lateral := not butterfly.jet_velocities.is_empty()
	var sides := 0.0
	for v in butterfly.jet_velocities:
		var d := v.normalized()
		lateral = lateral and d.y < cos(deg_to_rad(45.0)) and absf(GroundMath.flat(d).normalized().dot(butterfly.axis)) > 0.6
		sides += signf(GroundMath.flat(d).dot(butterfly.axis))
	check(lateral and is_zero_approx(sides), "JUG-259: la mariposa tira sus %d chorros bajos hacia los dos costados del eje (los mismos de cada lado)" % butterfly.jet_velocities.size())
	ExplosionEffect.forced_style = ExplosionEffect.Style.COLUMN
	var column := ExplosionEffect.spawn(parent, Vector3(20, 0, 0), ARTILLERY_155, null, 78)
	var steep := not column.jet_velocities.is_empty()
	for v in column.jet_velocities:
		steep = steep and v.normalized().y > cos(deg_to_rad(45.0))
	check(steep and column.column_m > 4.0 and column.column_m < 10.0, "JUG-259: la columna tira los chorros hacia arriba y lleva columna (%.1f m)" % column.column_m)
	# JUG-283: ninguna forma tira chorros altísimos.
	var highest := 0.0
	for st in ExplosionEffect.STYLE_NAMES.size():
		ExplosionEffect.forced_style = st
		for i in 6:
			var one := ExplosionEffect.spawn(parent, Vector3(-40 - i, 0, st * 5), ARTILLERY_155, null, 900 + i)
			for v in one.jet_velocities:
				highest = maxf(highest, v.y / sqrt(pow(one.visual_kg, 1.0 / 3.0)))
			one.free()
	check(highest <= ExplosionEffect.MAX_CLIMB + 0.01, "JUG-283: ningún chorro sube a más de %.0f m/s (%.1f)" % [ExplosionEffect.MAX_CLIMB, highest])
	# JUG-260: con la dirección de llegada, la mariposa revienta a los costados de la trayectoria.
	ExplosionEffect.forced_style = ExplosionEffect.Style.BUTTERFLY
	var worst := 0.0
	for i in 12:
		var flight := Vector3(cos(i * 0.5), 0.0, sin(i * 0.5))
		var oriented := ExplosionEffect.spawn(parent, Vector3(40 + i * 3, 0, 0), ARTILLERY_155, null, 100 + i, flight + Vector3.DOWN)
		worst = maxf(worst, absf(oriented.axis.dot(flight)))
	check(worst <= sin(ExplosionEffect.AXIS_JITTER_RAD) + 0.01,
		"JUG-260: con la dirección de llegada, el eje de la mariposa queda de costado a la trayectoria (peor coseno %.2f)" % worst)
	ExplosionEffect.forced_style = -1
	# JUG-260: el proyectil que se ve llegar baja por su línea a su rapidez.
	var shell := IndirectFireService.Shell.new()
	shell.definition = ARTILLERY_155
	shell.launch_point = Vector3(5000, 0, 0)
	shell.target = Vector3(10, 0, 10)
	var dir := shell.incoming()
	var above := IncomingShellView.position_at(shell, 0.2)
	var expected_height := ARTILLERY_155.arrival_speed() * 0.2 * sin(deg_to_rad(ARTILLERY_155.descent_deg()))
	check(dir.x < 0.0 and absf(dir.z) < 0.01 and absf(above.y - expected_height) < 0.5 and above.x > shell.target.x,
		"JUG-260: el 155 llega desde la pieza bajando %.0f° a %.0f m/s: 0,2 s antes está a %.1f m de alto (esperado %.1f), del lado de la pieza" % [
		ARTILLERY_155.descent_deg(), ARTILLERY_155.arrival_speed(), above.y, expected_height])
	# El fluido: lóbulos y columna.
	var fluid := SmokeFluid.new()
	var extras := butterfly.style_extras()
	extras["column_m"] = 15.0
	extras["style"] = SmokeFluid.STYLE_FAN
	# JUG-315: hongo de fuego y hollín de la artillería, que sin el dato no sale.
	var plain := extras.duplicate()
	plain["mushroom"] = 0.0
	fluid.add_blast(Vector3(10, 0.3, 10), ARTILLERY_155.visual_kg(), butterfly.jet_velocities, 1.0, SmokeFluid.DEFAULT_DUST, plain)
	var without := fluid._emitters.size()
	check(ARTILLERY_155.fire_mushroom > 0.0 and extras["mushroom"] == ARTILLERY_155.fire_mushroom and fluid.fire_broken == 0.0,
		"HONGO: la artillería lo pide en sus datos y sin él el fuego es solo el destello")
	fluid._emitters.clear()
	fluid.add_blast(Vector3(10, 0.3, 10), ARTILLERY_155.visual_kg(), butterfly.jet_velocities, 1.0, SmokeFluid.DEFAULT_DUST, extras)
	var burning := 0
	for e in fluid._emitters:
		burning += 1 if e.size() > 18 and e[18] > 0.4 and e[4] > 0.0 and e[16] > 1.0 else 0
	check(fluid._emitters.size() > without and burning >= 5 and fluid.fire_broken == 1.0,
		"HONGO: suben bulbos en llamas que largan hollín (%d)" % burning)
	fluid._emitters.clear()
	fluid.add_blast(Vector3(10, 0.3, 10), ARTILLERY_155.visual_kg(), butterfly.jet_velocities, 1.0, SmokeFluid.DEFAULT_DUST, plain)
	var plumes := 0
	var column_index := -1
	var straight := 0
	for i in fluid._emitters.size():
		var e: PackedFloat32Array = fluid._emitters[i]
		if e.size() > 14:
			plumes += 1
			var climb := Vector3(e[3], e[4], e[5]).normalized().y
			straight += 1 if climb > cos(0.09) else 0
			if column_index < 0 or e[4] > fluid._emitters[column_index][4]:
				column_index = i
	var top := 0.0
	var tracked: PackedFloat32Array = fluid._emitters[column_index] if column_index >= 0 else PackedFloat32Array()
	while column_index >= 0 and not fluid._emitters.is_empty():
		var before: int = fluid._emitters.find(tracked)
		fluid._step_emitters()
		if before < 0 or before >= fluid._emitters.size():
			break
		tracked = fluid._emitters[before]
		top = maxf(top, tracked[1] - 0.3)
	check(plumes == SmokeFluid.COLUMN_PUFFS and straight == 0 and top > 15.0 * 0.5 and top < 15.0 * 1.2,
		"JUG-283: la columna son %d bocanadas, ninguna derecha; la más alta de las de 15 m llega a %.1f m" % [plumes, top])
	# JUG-261: el hollín de las explosiones se aclara; el de un volumen con humo de vehículo no (pedido del usuario).
	var greying := fluid.soot_grey_rate()
	fluid.keep_soot_black()
	var with_vehicle := fluid.soot_grey_rate()
	fluid._sim_time += SmokeFluid.SOOT_HOLD_SECONDS + 1.0
	var after_vehicle := fluid.soot_grey_rate()
	check(greying > 0.0 and is_zero_approx(with_vehicle) and after_vehicle > 0.0,
		"JUG-261: el hollín de una explosión se aclara a gris (1/%.0f s); con humo de vehículo no (%.2f) hasta que se apaga (%.3f)" % [
		1.0 / greying, with_vehicle, after_vehicle])
	fluid.free()
	# JUG-263: la onda de polvo: alta solo cerca (< 5 m), lámina baja más lejos; sin chorros rápidos a ras del suelo.
	var front := SmokeFluid.new()
	var ground_y := 0.3
	front.add_shock_front(Vector3(10, ground_y, 10), 15.0, 1.0, SmokeFluid.DEFAULT_DUST, 2.0)
	var near_top := 0.0
	var far_top := 0.0
	var far_count := 0
	for step in 6:
		front._step_fronts()
	var formed := front._fronts.is_empty()
	for k in range(0, front._pending.size(), SmokeFluid.INJECT_FLOATS):
		var at := front.corner + Vector3(front._pending[k], front._pending[k + 1], front._pending[k + 2]) * SmokeFluid.CELL_M
		var reach := Vector2(at.x - 10.0, at.z - 10.0).length()
		var puff_top := at.y - ground_y + front._pending[k + 3] * SmokeFluid.CELL_M
		if reach < SmokeFluid.SHOCK_FRONT_TALL_M - 1.0:
			near_top = maxf(near_top, puff_top)
		elif reach > SmokeFluid.SHOCK_FRONT_LOW_M + 1.0:
			far_top = maxf(far_top, puff_top)
			far_count += 1
	front._pending.clear()
	front.add_blast(Vector3(10, ground_y, 10), ARTILLERY_155.visual_kg(), [] as Array[Vector3])
	var fastest := 0.0
	for k in range(0, front._pending.size(), SmokeFluid.INJECT_FLOATS):
		if front._pending[k + 1] * SmokeFluid.CELL_M + front.corner.y < ground_y + 1.0:
			fastest = maxf(fastest, Vector2(front._pending[k + 8], front._pending[k + 10]).length())
	check(far_count > 50 and far_top < 1.0 and near_top > far_top * 1.6 and fastest < 15.0 and formed,
		"JUG-263/264: la onda de polvo se forma en %.2f s (%s), llega lejos (%d bocanadas a más de 8 m) baja (tope %.2f m), hasta 4 m más alta (%.2f m); los soplos a ras del suelo salen a %.0f m/s" % [
		SmokeFluid.SHOCK_FRONT_SECONDS, formed, far_count, far_top, near_top, fastest])
	# JUG-264: el aire que vuelve: un tirón hacia adentro a ras del suelo y después la corriente que sube en el medio.
	var back := SmokeFluid.new()
	back.add_return_flow(Vector3(10, ground_y, 10), 15.0, 2.2)
	var pulled := 0.0
	var lifted := 0.0
	for step in roundi(2.0 / SmokeFluid.STEP_SECONDS):
		back._pending.clear()
		back._step_returns()
		for k in range(0, back._pending.size(), SmokeFluid.INJECT_FLOATS):
			var at := back.corner + Vector3(back._pending[k], back._pending[k + 1], back._pending[k + 2]) * SmokeFluid.CELL_M
			var flat := Vector3(at.x - 10.0, 0.0, at.z - 10.0)
			var v := Vector3(back._pending[k + 8], back._pending[k + 9], back._pending[k + 10])
			# JUG-288: los anillos que tiran hacia adentro van en un solo registro (velocidad hacia el centro en x).
			if back._pending[k + 6] == SmokeFluid.INJECT_RINGS:
				pulled = minf(pulled, -v.x)
				continue
			if flat.length() > 1.0:
				pulled = minf(pulled, v.dot(flat.normalized()))
			else:
				lifted = maxf(lifted, v.y)
	check(pulled < -1.0 and lifted > 3.0,
		"JUG-264: después de la onda el aire vuelve a ras del suelo hacia la explosión (%.1f m/s) y sube por el medio (%.1f m/s)" % [
		pulled, lifted])
	back.free()
	front.free()
	_check_smoke_budget()
	parent.queue_free()
	await tree.process_frame


## JUG-326 (D640): el humo no va en cámara lenta con muchas nubes: tope por tiempo, primero lo nuevo, paso largo en lo quieto
## y vida según la carga.
func _check_smoke_budget() -> void:
	check(SmokeVolumes.frame_steps(1.0 / 120.0) == 3 and SmokeVolumes.frame_steps(1.0 / 60.0) == 5 and SmokeVolumes.frame_steps(0.2) == 8,
		"JUG-326: el tope de pasos del humo sigue al tiempo del cuadro (3 a 120 cuadros/s, 5 a 60, como mucho 8)")
	var manager := SmokeVolumes.new()
	for i in 10:
		var v := SmokeFluid.new()
		v.active = true
		v._accumulator = 0.03
		# Las cuatro últimas acaban de recibir una explosión; las demás, quietas y más atrasadas.
		v.quiet = 10.0 if i < 6 else 0.1
		v._choose_step()
		if i < 6:
			v._accumulator = 0.12
		manager.volumes.append(v)
	manager._share_steps(1.0 / 30.0)
	var total := 0
	var fresh := 0
	for i in 10:
		total += manager.volumes[i].granted
		fresh += mini(manager.volumes[i].granted, 1) if i >= 6 else 0
	check(total == SmokeVolumes.MAX_FRAME_STEPS and fresh == 4, "JUG-326: con diez nubes las nuevas dan su paso primero (%d de 4; %d pasos en total)" % [fresh, total])
	var still := manager.volumes[0]
	var calm_due := still.step_seconds == SmokeFluid.CALM_STEP_SECONDS
	still.add_body(Vector3.ZERO, Vector3.UP, 0.5, Vector3(1.5, 0, 0))
	still._choose_step()
	var stirred := still.step_seconds == SmokeFluid.STEP_SECONDS
	still.clear_bodies()
	still._choose_step()
	var again := still.step_seconds == SmokeFluid.CALM_STEP_SECONDS
	still.add_earth_puff(Vector3.ZERO, 0.2)
	still._choose_step()
	var crumbs := still.step_seconds == SmokeFluid.CALM_STEP_SECONDS
	still.add_hot_smoke(Vector3.ZERO, 1.0, 0.5, 0.5, 2.0, Vector3.UP)
	still._choose_step()
	check(calm_due and stirred and again and crumbs and still.step_seconds == SmokeFluid.STEP_SECONDS,
		"JUG-326: la nube quieta usa el paso largo; un cuerpo que se mueve o humo nuevo la vuelven al corto y un terrón no")
	var small := SmokeFluid.new()
	small.place(Vector3.ZERO)
	small.add_blast(Vector3.ZERO, 0.04, [] as Array[Vector3])
	var small_life := small.left()
	small.add_blast(Vector3.ZERO, 10.8, [] as Array[Vector3])
	var big_life := small.left()
	small.age = 10.0
	small.add_blast(Vector3.ZERO, 0.04, [] as Array[Vector3])
	check(small_life < 15.0 and big_life == SmokeFluid.BLAST_LIFE_SECONDS and small.left() == SmokeFluid.BLAST_LIFE_SECONDS - 10.0,
		"JUG-326: una carga chica deja una nube corta (%.0f s), la de 155 mm la entera (%.0f s) y otra chica encima no la acorta (%.0f s)" % [
		small_life, big_life, small.left()])
	small.free()
	for v in manager.volumes:
		v.free()
	manager.free()

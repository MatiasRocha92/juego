extends TestSuite

## JUG-320 (D634): refugios de trinchera (hasta 6 soldados, con cortina de tela) y refuerzo con tablas y troncos.
## - TS-01: datos: reforzar una tira limpia lo caído y la deja entera; una trinchera poco honda no se refuerza; guardar y cargar.
## - TS-02: la misma bomba derrumba mucho menos una trinchera reforzada; si es muy fuerte, las tablas ceden (y se avisa).
## - TS-03: daño a un refugio según la carga: una granada casi nada, un mortero de 82 mm encima en parte, uno de 155 mm lo hunde.
## - TS-04: dónde se puede: pegado a la trinchera, del lado señalado; no sin trinchera, ni sobre otro refugio.
## - TS-05: un soldado refuerza la trinchera y después hace un refugio; al terminar es un edificio con 6 lugares.
## - TS-06: 8 soldados mandados adentro: entran 6 y el resto recibe otra orden; con 6 adentro no entra uno más.
## - TS-07: la cortina tapa la vista hasta que se arranca; una explosión la mueve; una muy cercana la arranca.
## - TS-08: guardar y cargar el campo: el refugio y el refuerzo vuelven como estaban.
## - TS-11: (JUG-321) el precario asoma menos de la mitad, aguanta menos, su piso queda más hondo y el de la trinchera baja hacia la
##   puerta sin cortar el paso; un soldado lo hace antes, entran 4, se guarda con su tipo y el creador también lo pone.
## - TS-07c: la cortina no se queda montada sobre los que entraron. TS-11c: borrar un refugio o su trinchera no entierra a nadie.
## - TS-10: en el creador el refugio se pega a la trinchera con la puerta hacia ella y, al probar el mapa, sale ya hecho.
## - TS-09: al hundirse: los de adentro quedan heridos, ya no es un edificio y queda un pozo abierto; Supr quita uno entero.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_KG: float = 10.8
const MORTAR_82_KG: float = 0.55
const GRENADE_KG: float = 0.18
const TEST_ID: String = "prueba_refugios"


func run() -> void:
	_check_data()
	_check_damage()
	_check_fit()
	_check_low_kind()
	MapLab.pending_map = _map()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var ready_made := lab.shelters.shelters.size() == 1 and lab.shelters.is_finished(lab.shelters.shelters[0].stub) \
		and lab.dispatcher.buildings.has(lab.shelters.shelters[0])
	check(ready_made, "TS-10b: el refugio puesto en el creador está hecho al empezar la partida %s" % ready_made)
	if ready_made:
		lab.shelters.remove(lab.shelters.shelters[0].stub)
	await _check_strength(lab)
	var main: Trench = lab.author_trenches[0]
	_check_where(lab, main)
	var stub := await _check_work(lab, main)
	if stub != null:
		await _check_curtain(lab, stub)
		await _check_capacity(lab, stub)
		await _check_torn(lab, stub)
		_check_saved(lab, stub)
		var field: Array = str_to_var(var_to_str(lab.trenches.capture_field()))
		await _check_collapse(lab, stub)
		_check_restored(lab, field)
		await _check_dugout(lab)
	await h.dispose()
	MapLab.map_path = ""


static func _map() -> MapData:
	var map := MapData.create(96, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, 14), 0.0, 8)
	map.add_road(MapData.Road.KIND_TRENCH, 1.8, PackedVector2Array([Vector2(-20, 3), Vector2(20, 3)]))
	for n in 2:
		var road := map.add_road(MapData.Road.KIND_TRENCH, 1.8, PackedVector2Array([Vector2(-20, -18 - 14 * n), Vector2(0, -18 - 14 * n)]))
		road.trench_braced = n == 1
	map.add_object(MapObjectCatalog.SHELTER_ID, Vector3(12, 0, 7), 0.0)
	return map


func _check_data() -> void:
	var trench := Trench.create("T", PackedVector3Array([Vector3.ZERO, Vector3(8, 0, 0)]))
	trench.dig_all()
	trench.fill_left[5] = 0.5
	var needed := trench.needs_brace(5) and trench.can_brace(5)
	trench.add_brace(5, 0.4)
	var half := trench.is_braced(5)
	trench.add_brace(5, 0.7)
	var done := trench.is_braced(5) and is_zero_approx(trench.fill_left[5]) and is_equal_approx(trench.brace_right[5], 1.0)
	var copy := Trench.from_dict(trench.to_dict())
	var shallow := Trench.create("S", PackedVector3Array([Vector3.ZERO, Vector3(8, 0, 0)]))
	shallow.dig(5, 0.3)
	check(needed and not half and done and copy.is_braced(5) and not copy.is_braced(6) and not shallow.can_brace(5),
		"TS-01: reforzar: hacía falta %s, a medias no aguanta %s, terminada limpia y entera %s, guardada %s; con 0,3 m de hondo no se puede %s" % [
			needed, not half, done, copy.is_braced(5), not shallow.can_brace(5)])


func _check_damage() -> void:
	var grenade := TrenchShelters.blast_damage(GRENADE_KG, 0.1)
	var mortar := TrenchShelters.blast_damage(MORTAR_82_KG, 0.1)
	var shell := TrenchShelters.blast_damage(ARTILLERY_KG, 0.3)
	var far := TrenchShelters.blast_damage(ARTILLERY_KG, 6.0)
	check(grenade < 0.2 and mortar > 0.15 and mortar < 0.5 and shell >= 1.0 and is_zero_approx(far),
		"TS-03: una granada encima le quita %.2f; un mortero de 82 mm, %.2f; uno de 155 mm, %.2f; el de 155 a 6 m, %.2f" % [grenade, mortar, shell, far])


func _check_fit() -> void:
	var trench := Trench.create("F", PackedVector3Array([Vector3(-10, 0, 0), Vector3(10, 0, 0)]))
	trench.dig_all()
	var list: Array[Trench] = [trench]
	var north := TrenchShelters.fit(list, Vector3(2, 0, -2), ShelterKind.all()[0])
	var south := TrenchShelters.fit(list, Vector3(2, 0, 2), ShelterKind.all()[0])
	var far := TrenchShelters.fit(list, Vector3(2, 0, 20), ShelterKind.all()[0])
	var door_n := Basis(Vector3.UP, deg_to_rad(north["yaw"])) * Vector3.FORWARD
	var door_s := Basis(Vector3.UP, deg_to_rad(south["yaw"])) * Vector3.FORWARD
	check(far.is_empty() and (north["point"] as Vector3).z < -2.0 and (south["point"] as Vector3).z > 2.0 and door_n.z > 0.99 and door_s.z < -0.99,
		"TS-10: en el creador se pega al norte (z %.1f) o al sur (z %.1f), con la puerta hacia la trinchera; lejos no va" % [
			(north["point"] as Vector3).z, (south["point"] as Vector3).z])


func _check_low_kind() -> void:
	var logs := ShelterKind.by_id("logs")
	var low := ShelterKind.by_id("dugout")
	var mortar := TrenchShelters.blast_damage(MORTAR_82_KG, 0.1, false, low.frailty)
	var trench := Trench.create("M", PackedVector3Array([Vector3(-10, 0, 0), Vector3(10, 0, 0)]))
	trench.dig_all()
	var stub := Trench.create("R", PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -4)]))
	stub.roofed = true
	stub.front = 0.95
	stub.width = low.half * 2.0
	stub.sink = low.sink
	stub.ramp_start = 0.0
	stub.ramp_end = 0.0
	stub.shelter = {"kind": low.id}
	stub.dig_all()
	var map := MapData.create(64, "hondo")
	var both: Array[Trench] = [trench, stub]
	var door := TrenchShape.height_at(map, both, Vector2(0, -0.6))
	var inside := TrenchShape.height_at(map, both, Vector2(0, -2.5))
	var beside := TrenchShape.height_at(map, both, Vector2(3.2, 0.0))
	# Cruzando por el medio de la trinchera no hay ningún escalón: se sigue pasando.
	var steepest := 0.0
	for n in 60:
		var x := -3.0 + n * 0.1
		steepest = maxf(steepest, absf(TrenchShape.height_at(map, both, Vector2(x + 0.1, 0.1)) - TrenchShape.height_at(map, both, Vector2(x, 0.1))) / 0.1)
	var copy := Trench.from_dict(stub.to_dict())
	var known := ShelterKind.by_object(MapObjectCatalog.DUGOUT_ID) == low and MapObjectCatalog.get_definition(MapObjectCatalog.DUGOUT_ID).kind == "shelter"
	check(low.rise() < logs.rise() * 0.5 and mortar > 0.3 and mortar < 0.8 and door < beside - 0.35 and inside < beside - 0.35 and steepest < 1.0
			and ShelterKind.of(copy) == low and is_equal_approx(copy.sink, low.sink) and known,
		"TS-11: el precario asoma %.2f m (el otro %.2f); un mortero de 82 mm le quita %.2f; piso a %.2f en la puerta y %.2f adentro, a un costado %.2f (pendiente mayor %.2f); guardado y en el creador %s" % [
			low.rise(), logs.rise(), mortar, door, inside, beside, steepest, known])


func _check_dugout(lab: MapLab) -> void:
	for n in 60:
		await tree.physics_frame
	var units := _free_units(lab)
	while units.size() < 6:
		var extra := lab.spawn_soldier("A", lab.map.on_ground(Vector3(6 + units.size(), 0, 10)))
		if extra == null:
			break
		units.append(extra)
	var stub := lab.shelters.place(lab.shelters.plan_at(Vector3(10, 0, 0.0), "dugout"))
	if stub == null:
		check(false, "TS-11b: no se pudo poner el refugio precario")
		return
	var worker: Array[Soldier] = [units[0]]
	lab.digging.assign(stub, worker, TrenchDigging.Job.SHELTER)
	var build_time := await _wait_job(lab, stub, 40.0)
	for n in 240:
		await tree.physics_frame
	var shelter := lab.shelters.shelter_of(stub)
	if shelter == null:
		check(false, "TS-11b: el refugio precario no se terminó")
		return
	var ids: Array[String] = []
	for soldier in units:
		ids.append(soldier.entity_id)
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, "p", units[0].faction_id, ids, shelter.room_floor(TrenchShelter.ROOM)))
	var frames := 0
	var settled := 0
	while settled < 60 and frames < 60 * 40:
		await tree.physics_frame
		frames += 1
		settled = settled + 1 if _inside(lab, shelter) >= 4 else 0
	var count := _inside(lab, shelter)
	var deepest := 0.0
	for soldier in units:
		if shelter.is_inside(soldier.global_position):
			deepest = maxf(deepest, lab.map.height_at(soldier.global_position) - soldier.global_position.y)
	var buried := await _check_buried(lab, units[0])
	lab.shelters.blast(shelter.to_global(Vector3(0, shelter.ceiling + 0.25, 1.4)), 2.3)
	check(buried < 0.15, "TS-11c: al borrar un refugio y su trinchera con un soldado adentro, queda sobre el suelo (%.2f m por debajo)" % buried)
	check(shelter is TrenchDugout and build_time > 0.0 and count == 4 and deepest > 1.5 and stub.ruined,
		"TS-11b: hecho en %.1f s; entran %d (en %.1f s), parados a %.2f m bajo el suelo; un mortero de 120 mm encima lo hunde %s" % [build_time, count, frames / 60.0, deepest, stub.ruined])


## Lo más enterrado que queda `soldier` al borrar con Supr el refugio en que está y, después, la trinchera (con otro refugio).
func _check_buried(lab: MapLab, soldier: Soldier) -> float:
	var home := soldier.global_position
	var main := lab.trenches.trenches[1]
	var worst := 0.0
	for n in 2:
		var stub := lab.shelters.place_built(lab.shelters.plan_at(main.point_at(6.0) + Vector3(0, 0, -2.5), "dugout"))
		if stub == null:
			return INF
		for k in 30:
			await tree.physics_frame
		var shelter := lab.shelters.shelter_of(stub)
		soldier.global_position = shelter.to_global(shelter.room_spots[TrenchShelter.ROOM][0]) + Vector3.UP * 0.05
		for k in 10:
			await tree.physics_frame
		lab.delete_trench(stub if n == 0 else main)
		for k in 40:
			await tree.physics_frame
		worst = maxf(worst, lab.map.height_at(soldier.global_position) - soldier.global_position.y)
		if n == 1 and (lab.shelters.shelter_of(stub) != null or lab.trenches.trenches.has(main)):
			worst = INF
	soldier.global_position = home
	return worst


func _fill_of(trench: Trench) -> float:
	var total := 0.0
	for k in trench.section_count():
		total += trench.fill_left[k] + trench.fill_right[k]
	return total


func _check_strength(lab: MapLab) -> void:
	var plain: Trench = lab.author_trenches[1]
	var braced: Trench = lab.author_trenches[2]
	var broken: Array[int] = [0]
	lab.trenches.brace_broken.connect(func(_trench: Trench, _k: int, _left: bool) -> void: broken[0] += 1)
	var ready := braced.sections_to_brace() == 0 and plain.sections_to_brace() > 0
	for trench in [plain, braced]:
		lab.trenches.collapse_at(lab.map.on_ground(trench.point_at(10.0) + Vector3(0, 0, 1.5)), MORTAR_82_KG)
	var loose := _fill_of(plain)
	var held := _fill_of(braced)
	var quiet: int = broken[0]
	for n in 4:
		lab.trenches.collapse_at(lab.map.on_ground(braced.point_at(10.0) + Vector3(0, 0, 1.4)), ARTILLERY_KG)
	check(ready and loose > 0.2 and held < loose * 0.25 and quiet == 0 and broken[0] > 0,
		"TS-02: la misma bomba tira %.2f m de tierra en la trinchera sola y %.2f en la reforzada; con 4 de 155 mm al lado ceden %d paredes" % [loose, held, broken[0]])
	await tree.physics_frame


func _check_where(lab: MapLab, main: Trench) -> void:
	var north := lab.shelters.plan_at(Vector3(-8, 0, 0.5))
	var south := lab.shelters.plan_at(Vector3(-8, 0, 5.5))
	var nowhere := lab.shelters.plan_at(Vector3(-8, 0, 30))
	var ends: Array[float] = [(north["line"] as PackedVector3Array)[1].z, (south["line"] as PackedVector3Array)[1].z]
	var first := lab.shelters.place(north)
	var again := lab.shelters.plan_at(Vector3(-7, 0, 0.5))
	lab.shelters.remove(first)
	check(bool(north["ok"]) and bool(south["ok"]) and ends[0] < 0.0 and ends[1] > 6.0 and not bool(nowhere["ok"]) and not bool(again["ok"])
			and not lab.trenches.trenches.has(first) and main.is_dug(),
		"TS-04: al norte %s (hasta z %.1f), al sur %s (hasta z %.1f), sin trinchera: «%s», sobre otro: «%s»" % [north["ok"], ends[0], south["ok"], ends[1],
			nowhere["reason"], again["reason"]])


func _wait_job(lab: MapLab, trench: Trench, seconds: float) -> float:
	var finished: Array[bool] = [false]
	var on_finished := func(done: Trench) -> void: finished[0] = finished[0] or done == trench
	lab.digging.job_finished.connect(on_finished)
	var frames := 0
	while not finished[0] and frames < int(seconds * 60.0):
		await tree.physics_frame
		frames += 1
	lab.digging.job_finished.disconnect(on_finished)
	return frames / 60.0 if finished[0] else -1.0


func _free_units(lab: MapLab) -> Array[Soldier]:
	var out: Array[Soldier] = []
	for soldier in lab.player_units:
		if soldier.is_capable() and not soldier.is_aboard():
			out.append(soldier)
	return out


func _check_work(lab: MapLab, main: Trench) -> Trench:
	var squad: Array[Soldier] = []
	squad.append(_free_units(lab)[0])
	lab.digging.assign(main, squad, TrenchDigging.Job.BRACE)
	var brace_time := await _wait_job(lab, main, 40.0)
	var braced := main.sections_to_brace() == 0
	var stub := lab.shelters.place(lab.shelters.plan_at(Vector3(0, 0, 0.0)))
	if stub == null:
		check(false, "TS-05: no se pudo poner el refugio")
		return null
	lab.digging.assign(stub, squad, TrenchDigging.Job.SHELTER)
	var build_time := await _wait_job(lab, stub, 40.0)
	var shelter := lab.shelters.shelter_of(stub)
	var known := shelter != null and lab.dispatcher.buildings.has(shelter)
	check(braced and brace_time > 0.0 and build_time > 0.0 and known and lab.shelters.is_finished(stub) and shelter.capacity == 6
			and (shelter.room_spots[TrenchShelter.ROOM] as PackedVector3Array).size() == 6 and shelter.curtain != null,
		"TS-05: reforzada %s en %.1f s; refugio hecho en %.1f s: edificio conocido %s, 6 lugares y cortina" % [braced, brace_time, build_time, known])
	# La navegación nueva.
	for n in 240:
		await tree.physics_frame
	return stub


func _inside(lab: MapLab, shelter: TrenchShelter) -> int:
	var count := 0
	for soldier in lab.registry.soldiers():
		count += 1 if shelter.is_inside(soldier.global_position) else 0
	return count


func _check_capacity(lab: MapLab, stub: Trench) -> void:
	var shelter := lab.shelters.shelter_of(stub)
	var units := _free_units(lab)
	while units.size() < 8:
		var extra := lab.spawn_soldier("A", lab.map.on_ground(Vector3(-6 + units.size(), 0, 10)))
		if extra == null:
			break
		units.append(extra)
	var ids: Array[String] = []
	for soldier in units:
		ids.append(soldier.entity_id)
	var spare: Array[int] = [0]
	var on_spare := func(_command: Command, left: Array[String], _building: Building) -> void: spare[0] += left.size()
	lab.dispatcher.overflowed.connect(on_spare)
	var room := shelter.entrance_at(shelter.to_global(Vector3(0, 2.4, 2.0)))
	var target := shelter.room_floor(room)
	var order := lab.dispatcher.create_command(Command.Kind.MOVE, "p", units[0].faction_id, ids, target)
	var result := lab.dispatcher.submit(order)
	var frames := 0
	# Adentro y quietos un segundo seguido (en la puerta, el último entra y sale mientras los demás se acomodan).
	var settled := 0
	while settled < 60 and frames < 60 * 40:
		await tree.physics_frame
		frames += 1
		settled = settled + 1 if _inside(lab, shelter) >= mini(6, units.size()) else 0
	var count := _inside(lab, shelter)
	var expected := mini(6, units.size())
	check(room == TrenchShelter.ROOM and count == expected and result.accepted_actor_ids.size() == expected and spare[0] == units.size() - expected,
		"TS-06: %d soldados mandados al refugio: aceptados %d, adentro %d (en %.1f s), con otra orden %d" % [units.size(), result.accepted_actor_ids.size(), count,
			frames / 60.0, spare[0]])
	lab.dispatcher.overflowed.disconnect(on_spare)


func _check_curtain(lab: MapLab, stub: Trench) -> void:
	var shelter := lab.shelters.shelter_of(stub)
	var curtain := shelter.curtain
	var outside := shelter.to_global(Vector3(0, 1.2, -1.5))
	var inside := shelter.to_global(Vector3(0, 1.2, 1.8))
	var hides := lab.shelters.blocks_sight(outside, inside) and not lab.shelters.blocks_sight(outside, shelter.to_global(Vector3(3.0, 1.2, -1.5)))
	var still := _sway(shelter, curtain)
	curtain.blast(shelter.to_global(Vector3(2.0, 2.5, -16.0)), ARTILLERY_KG)
	var moved := 0.0
	for n in 60:
		await tree.physics_frame
		moved = maxf(moved, _sway(shelter, curtain))
	var hung := curtain.state == ShelterCurtain.State.HUNG
	for n in 420:
		await tree.physics_frame
	var after := _sway(shelter, curtain)
	check(hides and still < 0.2 and moved > 0.4 and hung and after < 0.25,
		"TS-07: la cortina tapa la vista %s; quieta se aparta %.2f m de la puerta; una de 155 mm a 16 m la levanta %.2f (sigue clavada %s) y vuelve a %.2f" % [
			hides, still, moved, hung, after])


func _check_torn(lab: MapLab, stub: Trench) -> void:
	var shelter := lab.shelters.shelter_of(stub)
	var curtain := shelter.curtain
	# Con seis adentro, los de atrás de la puerta no se la quedan puesta.
	var low := 0.0
	for i in ShelterCurtain.COLUMNS + 1:
		low += shelter.to_local(curtain.get_point_transform(i)).y / (ShelterCurtain.COLUMNS + 1)
	check(low < 0.45, "TS-07c: con los soldados ya adentro la cortina vuelve a colgar: su borde de abajo a %.2f m del piso" % low)
	var before := PackedVector3Array()
	for i in curtain.point_count():
		before.append(curtain.get_point_transform(i))
	lab.shelters.blast(shelter.to_global(Vector3(0.3, 1.3, -1.6)), ARTILLERY_KG)
	for n in 150:
		await tree.physics_frame
	# Suelta y lejos de donde colgaba: puede caer al suelo, encima de un soldado o en el borde del techo.
	var moved := 0.0
	var pinned := 0
	for i in curtain.point_count():
		moved += curtain.get_point_transform(i).distance_to(before[i]) / before.size()
		pinned += 1 if curtain.is_point_pinned(i) else 0
	check(curtain.state == ShelterCurtain.State.FALLEN and pinned == 0 and moved > 0.6
			and not lab.shelters.blocks_sight(shelter.to_global(Vector3(0, 1.2, -1.5)), shelter.to_global(Vector3(0, 1.2, 1.8))),
		"TS-07b: con una de 155 mm a 1,6 m se arranca y cae (sus puntos quedan a %.2f m de donde colgaban); ya no tapa la vista" % moved)


## Lo más que se aparta un punto de la tela del plano de la puerta (m).
func _sway(shelter: TrenchShelter, curtain: ShelterCurtain) -> float:
	var most := 0.0
	for i in curtain.point_count():
		most = maxf(most, absf(shelter.to_local(curtain.get_point_transform(i)).z - TrenchShelter.WALL * 0.5))
	return most


func _check_saved(lab: MapLab, stub: Trench) -> void:
	stub.shelter["integrity"] = 0.6
	var text := var_to_str(lab.trenches.capture_field())
	var saved: Array = str_to_var(text)
	var braced := 0
	var roofed := 0
	var kept := false
	for data: Dictionary in saved:
		var trench := Trench.from_dict(data)
		if trench == null:
			continue
		if trench.roofed:
			roofed += 1
			kept = is_equal_approx(TrenchShelters.integrity_of(trench), 0.6) and TrenchShelters.progress_of(trench) >= 1.0 \
				and is_equal_approx(trench.width, stub.width) and is_equal_approx(trench.front, stub.front)
		elif trench.sections_to_brace() == 0:
			braced += 1
	check(roofed == 1 and kept and braced >= 1, "TS-08: guardado: %d refugio (con su resistencia y medidas %s), %d trinchera(s) reforzada(s)" % [roofed, kept, braced])


func _check_restored(lab: MapLab, field: Array) -> void:
	# La partida solo carga un campo al empezar: aquí, primero salen todos de las trincheras.
	var n := 0
	for soldier in lab.registry.soldiers():
		if not soldier.is_aboard():
			soldier.locomotion.stop()
			soldier.global_position = lab.map.on_ground(Vector3(-4 + n * 1.2, 0, 12)) + Vector3.UP * 0.05
			n += 1
	lab.shelters.clear_all()
	lab.trenches.clear_all()
	lab.trenches.restore_field(field)
	lab.shelters.restore()
	var back := lab.shelters.shelters
	var ok := back.size() == 1 and is_equal_approx(TrenchShelters.integrity_of(back[0].stub), 0.6) and back[0].home_faction == "A" \
		and back[0].curtain != null and back[0].curtain.state == ShelterCurtain.State.FALLEN and lab.dispatcher.buildings.has(back[0])
	check(ok, "TS-08b: al cargar el campo el refugio vuelve hecho, con su daño, su bando y la cortina caída: %s" % ok)


func _check_collapse(lab: MapLab, stub: Trench) -> void:
	var shelter := lab.shelters.shelter_of(stub)
	var health := 0.0
	var men: Array[Soldier] = []
	for soldier in lab.registry.soldiers():
		if shelter.is_inside(soldier.global_position):
			men.append(soldier)
			health += soldier.health.current
	lab.shelters.blast(shelter.to_global(Vector3(0, 2.6, 1.8)), ARTILLERY_KG)
	var left := 0.0
	for soldier in men:
		left += soldier.health.current
	for n in 120:
		await tree.physics_frame
	var pit := stub.ruined and not stub.roofed and lab.trenches.trenches.has(stub) and stub.open_depth(stub.section_count() - 2) > 0.2
	var gone := lab.shelters.shelter_of(stub) == null and not lab.dispatcher.buildings.has(shelter)
	var other := lab.shelters.place_built(lab.shelters.plan_at(Vector3(-12, 0, 0.0)))
	var made := lab.shelters.shelter_of(other) != null
	var text := lab.delete_trench(other)
	check(men.size() > 0 and left < health and pit and gone and made and lab.shelters.shelters.is_empty() and not lab.trenches.trenches.has(other),
		"TS-09: al hundirse los %d de adentro pasan de %.0f a %.0f de salud; queda un pozo %s y ya no es edificio %s; otro, quitado con Supr: %s" % [
			men.size(), health, left, pit, gone, text])

extends TestSuite

## JUG-318 (D632): lo que se repartió o pasó a otro hilo para que las explosiones no traben la partida da lo mismo que
## hacerlo de una vez.
## - SB-01: el suelo de las coberturas respondido de antemano (CoverFooting) es igual a preguntarle al navmesh, y buscar
##   cobertura en todo el mapa no hace ninguna pregunta en el momento.
## - SB-02: tras un cráter y su horneado, las respuestas se renuevan solas y vuelven a ser iguales a las del navmesh nuevo.
## - SB-04 (JUG-328): lo que se abarató para las salvas: el rayo no atraviesa paredes, el humo baja el detalle solo con varias
##   nubes, el vehículo quieto se levanta si se le quita el suelo y pierde goma sin hundirse.
## - SB-05 (JUG-329): los trocitos calculados en C++ vuelan, chocan y mueren igual que con el guion.
## - SB-03: la metralla sobre un vehículo repartida en pasos termina sola y toca parecido a la de una vez.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_152: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
const TEST_ID: String = "prueba_sin_tirones"
const READY_STEPS: int = 600
const REBAKE_STEPS: int = 1200


func run() -> void:
	await _check_cover()
	await _check_fragments()
	await _check_salvo()
	await _check_native_bits()


func _check_cover() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(-50, 0, -45), 0.0, 1)
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var cover := lab.cover
	# Seis muros bajos: cada uno, con sus caras.
	for i in 6:
		var wall := StaticBody3D.new()
		wall.collision_layer = 1
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4.0 + 0.37 * i, 1.0, 0.5)
		shape.shape = box
		wall.add_child(shape)
		var volume := CoverVolume.new()
		wall.add_child(volume)
		lab.add_child(wall)
		wall.global_position = Vector3(-15.0 + 6.0 * i, 0.5, 5.0)
		cover.add_volume(volume, "SB%d" % i)
	for i in READY_STEPS:
		if not cover._footing.is_busy():
			break
		await tree.physics_frame
	cover._footing.asked = 0
	var spots := cover.candidates_near(Vector3.ZERO, 60.0).size()
	var asked := cover._footing.asked
	var before := _compare(cover)
	check(spots >= 12 and asked == 0 and before[0] >= 100 and before[1] == 0,
		"SB-01: %d sitios de cobertura sin preguntar en el momento (%d); %d respuestas del hilo, %d distintas del navmesh" % [
			spots, asked, before[0], before[1]])
	# Un cráter junto a un muro: cambia el navmesh ahí.
	var bakes := lab.nav_rebakes
	lab.explosions.detonate(ARTILLERY_152, lab.map.on_ground(Vector3(-9.0, 0.0, 8.0)))
	var steps := 0
	while steps < REBAKE_STEPS and (lab.nav_rebakes == bakes or lab._nav_rebake_in >= 0 or lab.is_navigation_baking()
			or cover._footing.is_busy()):
		steps += 1
		await tree.physics_frame
	await h.wait_physics(10)
	var after := _compare(cover)
	check(lab.nav_rebakes > bakes and after[0] >= 100 and after[1] == 0 and after[2] != before[2],
		"SB-02: tras el cráter (%d pasos) el hilo respondió de nuevo: %d respuestas, %d distintas del navmesh nuevo; caen en él %d (antes %d)" % [
			steps, after[0], after[1], after[2], before[2]])
	await h.close_lab()
	await h.dispose()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MapData.path_for(TEST_ID)))


## [respuestas miradas, distintas de preguntar ahora, las que dicen que sí].
func _compare(cover: CoverService) -> Array[int]:
	var footing := cover._footing
	var total := 0
	var wrong := 0
	var good := 0
	for id: String in footing._answers:
		var answers: Dictionary = footing._answers[id]
		for key: Vector3i in answers:
			total += 1
			good += 1 if answers[key] else 0
			if CoverFooting.check(footing._map, Vector3(key) / 1000.0) != answers[key]:
				wrong += 1
	return [total, wrong, good]


func _check_fragments() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	var touched: Array[int] = []
	var steps := 0
	var pending := 0
	for later in [false, true]:
		var v := TrackedVehicle.create(BRADLEY, "SB")
		world.add_child(v)
		v.global_position = Vector3(0.0, 0.0, 100.0 if later else 0.0)
		v.freeze = true
		await tree.physics_frame
		await tree.physics_frame
		var blast := VehicleBlastDamage.new()
		world.add_child(blast)
		blast.register(v)
		VehicleBlastDamage.spread = later
		blast.apply_to_damage_models(v.global_position + Vector3(9.0, 0.6, 1.0), ARTILLERY_152)
		if later:
			pending = blast.pending_fragments()
			while blast.pending_fragments() > 0 and steps < 200:
				steps += 1
				await tree.physics_frame
		touched.append(blast.last_fragment_hits)
	VehicleBlastDamage.spread = false
	check(pending > 0 and steps > 1 and steps < 200 and touched[0] > 0
		and absf(touched[1] - touched[0]) <= 0.35 * touched[0],
		"SB-03: %d esquirlas repartidas en %d pasos; tocan el vehículo %d, de una vez %d" % [pending, steps, touched[1], touched[0]])
	world.queue_free()
	await tree.physics_frame


func _check_salvo() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	var floor_body := _box(world, Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0))
	_box(world, Vector3(0.1, 4.0, 10.0), Vector3(5.0, 2.0, 0.0))
	await tree.physics_frame
	await tree.physics_frame
	var solids := SolidField.new()
	solids.setup(world)
	await tree.physics_frame
	var through := 0
	for i in 40:
		var from := Vector3(0.0, 1.0, -4.0 + i * 0.2)
		through += 1 if solids.fly(from, Vector3(30.0, 0.0, 0.0)).x > 5.0 else 0
	var free_flight := solids.fly(Vector3(0, 1, 0), Vector3(-10, 0, 0))
	check(through == 0 and free_flight.is_equal_approx(Vector3(-10, 1, 0)), "SB-04: 40 rayos rápidos contra una pared de 10 cm: la cruzan %d; al aire libre llega entero (%s)" % [through, free_flight])
	check(SmokeVolumes.crowding_for(0) == 0.0 and SmokeVolumes.crowding_for(1) == 0.0 and SmokeVolumes.crowding_for(3) == 1.0
		and SmokeVolumes.crowding_for(10) == 1.0, "SB-04: una nube sola se dibuja con todo el detalle; tres o más, con menos")
	var v := TrackedVehicle.create(BRADLEY, "SB4")
	world.add_child(v)
	v.global_position = Vector3(-8.0, 0.4, 0.0)
	for i in 240:
		await tree.physics_frame
	var rest := v.global_position.y
	for i in 60:
		await tree.physics_frame
	var drift := absf(v.global_position.y - rest)
	floor_body.global_position.y -= 0.5
	for i in 180:
		await tree.physics_frame
	var fell := rest - v.global_position.y
	check(drift < 0.01 and absf(fell - 0.5) < 0.05, "SB-04: el vehículo quieto no se mueve (%.4f m) y baja con el suelo (%.2f m de 0,50)" % [drift, fell])
	world.queue_free()
	await tree.physics_frame


func _check_native_bits() -> void:
	if not ClassDB.class_exists(&"StreakSim"):
		check(false, "SB-05: falta la extensión game/native/juego_native.dll (compilar con tools/dev/build_native.sh)")
		return
	var world := Node3D.new()
	tree.root.add_child(world)
	_box(world, Vector3(200.0, 1.0, 200.0), Vector3(0.0, -0.5, 0.0))
	_box(world, Vector3(0.3, 3.0, 20.0), Vector3(6.0, 1.5, 0.0))
	await tree.physics_frame
	await tree.physics_frame
	var solids := SolidField.new()
	solids.setup(world)
	for with_solids: bool in [true, false]:
		var shots: Array[PackedVector3Array] = []
		var before := EjectaStreaks.all_live
		for native: bool in [false, true]:
			EjectaStreaks.use_native = native
			var bits := EjectaStreaks.new()
			bits.solids = solids if with_solids else null
			world.add_child(bits)
			bits.set_process(false)
			var rng := RandomNumberGenerator.new()
			rng.seed = 9
			for i in 400:
				var way := Vector3(rng.randfn(), absf(rng.randfn()), rng.randfn()).normalized()
				bits.add(Vector3(0.0, 0.4, 0.0), way * rng.randf_range(5.0, 40.0), rng.randf_range(1.5, 4.0), 0.02, Color.WHITE, 0.0, 0.0)
			for f in 90:
				bits.step(1.0 / 60.0)
			shots.append(bits.positions())
			for f in 200:
				bits.step(1.0 / 60.0)
			check(bits.count() == 0 and EjectaStreaks.all_live == before, "SB-05: al final no queda ninguno (C++: %s)" % native)
			bits.free()
		EjectaStreaks.use_native = true
		var far := 0
		for i in mini(shots[0].size(), shots[1].size()):
			far += 1 if shots[0][i].distance_to(shots[1][i]) > 0.1 else 0
		check(shots[0].size() > 300 and shots[0].size() == shots[1].size() and far <= 4,
			"SB-05: a 1,5 s, %d y %d trocitos; en otro lugar, %d (con lo sólido: %s)" % [shots[0].size(), shots[1].size(), far, with_solids])
	world.queue_free()
	await tree.physics_frame


func _box(parent: Node3D, size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	body.global_position = at
	return body

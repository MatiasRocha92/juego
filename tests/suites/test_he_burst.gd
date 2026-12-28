extends TestSuite

## JUG-313 (D627): estallido de los proyectiles HE de 25 y 30 mm (HeBurstFx) y fogonazo corto de la artillería.
## - HB-1: siempre SPARKS chispas por impacto; la forma no repite ninguna de las dos últimas y todas las que la
##   superficie permite salen.
## - HB-2: cada superficie se reconoce (pasto, hormigón, barro, pared y chapa) con tiros de verdad de 25 y 30 mm.
## - HB-3: esos tiros no dibujan la explosión de suelo genérica (ExplosionEffect).
## - HB-4: al apagarse no queda nada visible, y una ráfaga no crea nodos.
## - HB-5: la artillería dibuja su fogonazo y a los 0,2 s ya no hay fuego ni luz fuerte.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HE_25: VehicleWeaponDefinition = preload("res://content/definitions/vehicles/m242_25mm.tres")
const HE_30: VehicleWeaponDefinition = preload("res://content/definitions/vehicles/2a42_30mm_he.tres")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")

var _lab: MapLab


func run() -> void:
	seed(313)
	await _check_patterns()
	MapLab.pending_map = MapLab.explosion_lab_map()
	tree.change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await tree.physics_frame
		if tree.current_scene is MapLab and (tree.current_scene as MapLab).is_ready_for_commands:
			_lab = tree.current_scene
			break
	check(_lab != null, "el campo de pruebas de explosiones abre")
	if _lab == null:
		return
	await _check_surfaces()
	await _check_burst()
	await _check_artillery()
	tree.unload_current_scene()
	await tree.process_frame
	await tree.process_frame


func _check_patterns() -> void:
	var fx := HeBurstFx.new()
	tree.root.add_child(fx)
	await tree.process_frame
	var repeats := 0
	var missing := 0
	var wrong := 0
	for surface: int in HeBurstFx.LOOKS:
		var weights: Array = HeBurstFx.LOOKS[surface]["patterns"]
		var seen := {}
		var last: Array[int] = [-1, -1]
		for k in 120:
			fx.play(Vector3.ZERO, Vector3.UP, surface, Vector3(1.0, -0.3, 0.0), 0.0)
			repeats += 1 if last.has(fx.last_pattern) else 0
			last = [last[1], fx.last_pattern]
			seen[fx.last_pattern] = true
			wrong += 1 if float(weights[fx.last_pattern]) <= 0.0 else 0
		for i in weights.size():
			missing += 1 if float(weights[i]) > 0.0 and not seen.has(i) else 0
	check(repeats == 0 and missing == 0 and wrong == 0,
		"HB-1: 120 impactos por superficie: %d repiten una de las dos formas anteriores, %d formas no salieron y %d no correspondían" % [repeats, missing, wrong])
	check(HeBurstFx.spark_mesh().surface_get_array_len(0) == HeBurstFx.SPARKS * 4 and fx.alive_count() == HeBurstFx.MAX_BURSTS,
		"HB-1: %d chispas por impacto, siempre las mismas; hasta %d estallidos a la vez" % [HeBurstFx.SPARKS, fx.alive_count()])
	fx.queue_free()
	await tree.process_frame


func _check_surfaces() -> void:
	var target := _lab.vehicle_force.spawn(MapLab.ENEMY_VEHICLE, _lab.map.on_ground(Vector3(30, 0, 0)), 0.0, "B-VEH-1", "B")
	target.place_on_ground(_lab.map.on_ground(Vector3(30, 0, 0)), 0.0)
	await _frames(60)
	var ray := PhysicsRayQueryParameters3D.create(Vector3(1.5, 1.6, 10), Vector3(1.5, 1.6, -30), 1)
	var wall: Vector3 = _lab.get_world_3d().direct_space_state.intersect_ray(ray).get("position", Vector3.ZERO)
	var last := _lab.explosions.last_effect
	for weapon: VehicleWeaponDefinition in [HE_25, HE_30]:
		for site: Array in [[_lab.map.on_ground(Vector3(14, 0, 8)), Vector3(0, 10, -30), HeBurstFx.Surface.EARTH], [_lab.map.on_ground(Vector3(6, 0, 25)), Vector3(0, 10, -30), HeBurstFx.Surface.HARD],
				[_lab.map.on_ground(Vector3(-30, 0, 4)), Vector3(0, 10, -30), HeBurstFx.Surface.MUD], [wall, Vector3(6, 0.5, 30), HeBurstFx.Surface.MASONRY],
				[Vector3(30, 1.3, 0), Vector3(-30, 1, 8), HeBurstFx.Surface.METAL]]:
			var ground := _lab.vehicle_force.projectiles.impact_effect.burst
			var armor := _lab.vehicle_force.damage_effects.he_burst
			var before := ground.played + armor.played
			await _fire(weapon, site[0], site[1])
			var burst: HeBurstFx = armor if site[2] == HeBurstFx.Surface.METAL else ground
			check(ground.played + armor.played == before + 1 and burst.last_surface == site[2],
				"HB-2: %s contra %s: %d estallido, reconoció %s" % [weapon.resource_path.get_file().get_basename(), HeBurstFx.Surface.keys()[site[2]], ground.played + armor.played - before,
					HeBurstFx.Surface.keys()[burst.last_surface]])
	check(_lab.explosions.last_effect == last, "HB-3: ningún tiro de 25 ni de 30 mm dibuja la explosión de suelo genérica")


func _check_burst() -> void:
	var burst := _lab.vehicle_force.projectiles.impact_effect.burst
	var nodes := burst.get_child_count()
	for k in 10:
		await _fire(HE_30, _lab.map.on_ground(Vector3(14.0 + randf_range(-3, 3), 0, 8.0 + randf_range(-3, 3))), Vector3(-20, 12, 30))
	var alive := burst.alive_count()
	check(alive >= 8 and burst.get_child_count() == nodes, "HB-4: 10 tiros seguidos: %d estallidos vivos, sin nodos nuevos" % alive)
	await _frames(170)
	var lit := false
	for light in burst._lights:
		lit = lit or light.visible
	check(burst.alive_count() == 0 and not burst._sparks.visible and not burst._flashes.visible and not lit, "HB-4: a los 2,8 s no queda nada dibujado")


func _check_artillery() -> void:
	_lab.explosions.detonate(A155, _lab.map.on_ground(Vector3(-20, 0, 30)))
	var effect := _lab.explosions.last_effect
	await tree.process_frame
	await tree.process_frame
	var seen: bool = effect.core != null and effect.core.visible
	var energy := effect.flash.light_energy
	await _frames(12)
	var gone: bool = effect.core == null or not effect.core.visible
	check(seen and gone and effect.flash.light_energy < energy * 0.1,
		"HB-5: 155 mm: fogonazo al estallar (%s), apagado a los 0,2 s (%s), luz %.1f → %.1f" % [str(seen), str(gone), energy, effect.flash.light_energy])


func _fire(weapon: VehicleWeaponDefinition, point: Vector3, from: Vector3) -> void:
	var projectiles := _lab.vehicle_force.projectiles
	var before := projectiles.impact_count
	projectiles.fire(weapon, point + from.normalized() * 14.0, -from.normalized() * weapon.muzzle_velocity, "PRUEBA", RID(), false)
	for i in 60:
		await tree.physics_frame
		if projectiles.impact_count > before:
			break


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame

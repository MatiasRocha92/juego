extends TestSuite

## JUG-019 (percepción y FireControl): las versiones más baratas de las consultas de la
## simulación dan exactamente lo mismo que las de antes. La simulación entera no es
## repetible bit a bit entre corridas (la evitación de la navegación responde de forma
## asíncrona), así que la equivalencia se comprueba en el mismo instante: en un combate de
## 60 soldados en el campo de pruebas, antes de cada paso físico (cada 3 pasos) se evalúa
## para todos los soldados la consulta nueva y la de referencia (el código anterior, copiado
## aquí) y se cuentan las diferencias. Las consultas solo leen: no cambian el combate.

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const UNITS: int = 60
const SECONDS: float = 20.0
const SPACING: float = 2.2
const COLUMNS: int = 10
const RNG_SEED: int = 20261026

var _lab: Lab
var _frame: int = 0
var _counts: Dictionary = {}
var _diffs: Dictionary = {}
var _first_diff: Dictionary = {}


func run() -> void:
	_check_route_crossings()
	var h := LabHarness.new(tree, LAB)
	_lab = await h.open()
	_lab.reseed(RNG_SEED)
	_spawn_up_to(UNITS)
	check(_lab.units.size() == UNITS, "SEQ-00: combate de %d soldados (%d)" % [UNITS, _lab.units.size()])
	var shots := [0]
	for unit: Soldier in _lab.units:
		unit.fire_control.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[0] += 1)
	tree.physics_frame.connect(_compare)
	await h.wait_physics(roundi(SECONDS * 60.0))
	tree.physics_frame.disconnect(_compare)
	print("  comparaciones %s; diferencias %s" % [_counts, _diffs])
	_expect("candidates", 2000, "SEQ-01: candidatos de la percepción (posición y mirada leídas una vez por barrido)")
	_expect("sight", 2000, "SEQ-02: rayos de vista con la consulta reutilizada y los ojos leídos una vez")
	_expect("line", 2000, "SEQ-03: línea de tiro y punto apuntado (pecho o cabeza) sin repetir rayos")
	_expect("zone", 500, "SEQ-04: línea a una zona con el rayo de tiro reutilizado")
	_expect("barrel", 2000, "SEQ-05: espacio del fusil (sin repetir «en las manos», forma reasignada solo si cambia) igual que con consultas nuevas")
	check(_counts.get("barrel_blocked", 0) > 50, "SEQ-05b: entre ellas hay fusiles tapados (%d)" % _counts.get("barrel_blocked", 0))
	_expect("route", 500, "SEQ-09: cruces de rutas reales del navmesh con los puestos ocupados reales")
	_expect("cover", 500, "SEQ-06: protección y oportunidad de cobertura con la consulta reutilizada")
	check(shots[0] > 0, "SEQ-07: hubo combate durante la comparación (%d disparos)" % shots[0])
	await h.close_lab()
	await h.dispose()


func _expect(key: String, minimum: int, label: String) -> void:
	var count: int = _counts.get(key, 0)
	var diffs: int = _diffs.get(key, 0)
	check(count >= minimum and diffs == 0, "%s: %d comparaciones, %d diferencias%s" % [label, count, diffs,
		"" if diffs == 0 else " (primera: %s)" % _first_diff[key]])


func _compare() -> void:
	_frame += 1
	if _frame % 3 != 0:
		return
	var perception := _lab.perception
	for observer: Soldier in _lab.units:
		if not is_instance_valid(observer) or not observer.is_inside_tree() or not observer.is_capable():
			continue
		var candidates: Array[Soldier] = perception.call("_candidates", observer)
		_record("candidates", candidates == _reference_candidates(observer), observer.entity_id)
		var space := observer.get_world_3d().direct_space_state
		var eye := observer.get_eye_point()
		for target in candidates:
			for point: Vector3 in [target.get_aim_point(), target.get_head_point()]:
				_record("sight", perception.call("_clear_from", space, eye, point) == _reference_clear(observer, point),
					"%s→%s" % [observer.entity_id, target.entity_id])
		_compare_fire(observer, candidates)
		_compare_barrel(observer)
		_compare_cover(observer)


## Código anterior de PerceptionService._candidates / _in_view.
func _reference_candidates(observer: Soldier) -> Array[Soldier]:
	var found: Array[Soldier] = []
	for target: Soldier in _lab.units:
		if not is_instance_valid(target) or not target.is_inside_tree():
			continue
		if target.faction_id == observer.faction_id:
			continue
		if not target.is_capable() and not observer.memory.has(target.entity_id):
			continue
		var offset := GroundMath.flat(target.global_position - observer.global_position)
		var distance := offset.length()
		if distance > PerceptionService.VIEW_RANGE:
			continue
		if distance <= PerceptionService.AWARENESS_RADIUS \
				or rad_to_deg(observer.get_look_direction().angle_to(offset)) <= PerceptionService.FIELD_OF_VIEW_DEGREES * 0.5:
			found.append(target)
	return found


func _reference_clear(observer: Soldier, point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(observer.get_eye_point(), point, PerceptionService.VISION_MASK)
	return observer.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _compare_fire(shooter: Soldier, candidates: Array[Soldier]) -> void:
	var fire := shooter.fire_control
	var targets: Array[Soldier] = []
	if is_instance_valid(fire.target):
		targets.append(fire.target)
	for candidate in candidates:
		if targets.size() >= 3:
			break
		if candidate.is_capable() and not targets.has(candidate):
			targets.append(candidate)
	for target in targets:
		var blocker := fire.line_blocker(target)
		var aim: Vector3 = fire.get("_line_aim")
		var reference := _reference_line_blocker(shooter, target)
		var reference_aim := _reference_aim_point(shooter, target)
		_record("line", blocker == reference and aim == reference_aim,
			"%s→%s: %d/%d %s/%s" % [shooter.entity_id, target.entity_id, blocker, reference, aim, reference_aim])
		var zone := FireControl.zone_aim_point(target.global_position)
		_record("zone", fire.zone_blocker(zone) == _reference_zone_blocker(shooter, zone),
			"%s→zona de %s" % [shooter.entity_id, target.entity_id])


## Código anterior de FireControl._blocker_to / line_blocker / aim_point_for / zone_blocker.
func _reference_blocker_to(shooter: Soldier, candidate: Soldier, point: Vector3) -> LineOfFire.Blocker:
	var exclude: Array[RID] = [shooter.get_rid()]
	var from := shooter.get_muzzle_point()
	var space := shooter.get_world_3d().direct_space_state
	var blocker := LineOfFire.blocker(space, from, point, exclude, candidate)
	# JUG-077 (D264): el margen con los compañeros incluye el cono de la dispersión contra ese blanco.
	if blocker == LineOfFire.Blocker.NONE and shooter.fire_control.ally_near_line(from, point, candidate,
			shooter.fire_control.spread_degrees(candidate)):
		return LineOfFire.Blocker.UNIT
	return blocker


func _reference_line_blocker(shooter: Soldier, candidate: Soldier) -> LineOfFire.Blocker:
	var chest := _reference_blocker_to(shooter, candidate, candidate.get_aim_point())
	if chest == LineOfFire.Blocker.NONE:
		return chest
	var head := _reference_blocker_to(shooter, candidate, candidate.get_head_point())
	if head == LineOfFire.Blocker.UNIT and chest == LineOfFire.Blocker.WORLD:
		return head
	return head if head == LineOfFire.Blocker.NONE else chest


func _reference_aim_point(shooter: Soldier, candidate: Soldier) -> Vector3:
	if _reference_blocker_to(shooter, candidate, candidate.get_aim_point()) == LineOfFire.Blocker.NONE:
		return candidate.get_aim_point()
	if _reference_blocker_to(shooter, candidate, candidate.get_head_point()) == LineOfFire.Blocker.NONE:
		return candidate.get_head_point()
	return candidate.get_aim_point()


func _reference_zone_blocker(shooter: Soldier, aim: Vector3) -> LineOfFire.Blocker:
	var exclude: Array[RID] = [shooter.get_rid()]
	var space := shooter.get_world_3d().direct_space_state
	var hit := LineOfFire.cast(space, shooter.get_muzzle_point(), aim, exclude)
	if shooter.fire_control.ally_near_line(shooter.get_muzzle_point(), hit["position"] if not hit.is_empty() else aim):
		return LineOfFire.Blocker.UNIT
	if hit.is_empty():
		return LineOfFire.Blocker.NONE
	var unit := hit["collider"] as Soldier
	if unit != null:
		return LineOfFire.Blocker.UNIT if unit.faction_id == shooter.faction_id else LineOfFire.Blocker.NONE
	var position: Vector3 = hit["position"]
	return LineOfFire.Blocker.NONE if position.distance_to(aim) <= FireControl.ZONE_RADIUS else LineOfFire.Blocker.WORLD


## WeaponComponent.refresh_readiness ya no repite `_in_hands()`: mismo resultado que sample_barrel.
func _compare_barrel(soldier: Soldier) -> void:
	var weapon := soldier.weapon
	if not weapon.clearance_enabled or not weapon.call("_in_hands"):
		return
	var clip: StringName = weapon.call("_space_clip")
	var progress: float = weapon.call("_space_progress")
	for extra: float in [0.0, 0.1, 0.35]:
		var direct: bool = weapon.call("_sample_parts", clip, progress, Vector3.ZERO, extra)
		_counts["barrel_blocked"] = _counts.get("barrel_blocked", 0) + (1 if direct else 0)
		_record("barrel", direct == weapon.sample_barrel(Vector3.ZERO, extra)
			and direct == _reference_sample(soldier, clip, progress, extra), soldier.entity_id)


## Código anterior de WeaponComponent._sample_parts/_intersects, sin caché y con consultas nuevas.
func _reference_sample(soldier: Soldier, clip: StringName, progress: float, extra_reach: float) -> bool:
	var samples: Array = soldier.weapon.get("_profiles")[clip]
	var profile: Dictionary = samples[clampi(floori(clampf(progress, 0.0, 1.0) * float(samples.size() - 1)), 0, samples.size() - 1)]
	var forward := soldier.get_facing()
	var transform := Transform3D(Basis(Vector3.UP, atan2(-forward.x, -forward.z)), soldier.global_position)
	if extra_reach > 0:
		var sweep := RifleEnvelope.swept_filter(profile, extra_reach)
		if not _reference_intersects(soldier, sweep["bounds"], sweep["shape"], transform, 0.0):
			return false
	elif not _reference_intersects(soldier, profile["bounds"], profile["convex_shape"], transform, 0.0):
		return false
	var boxes: Array[AABB] = profile["boxes"]
	var shapes: Array[BoxShape3D] = profile["shapes"]
	for index in boxes.size():
		if _reference_intersects(soldier, boxes[index], shapes[index], transform, extra_reach):
			return true
	return false


func _reference_intersects(soldier: Soldier, box: AABB, shape: Shape3D, transform: Transform3D, extra_reach: float) -> bool:
	box.position.z -= maxf(0.0, extra_reach)
	box.size.z += maxf(0.0, extra_reach)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	query.exclude = [soldier.get_rid()]
	query.margin = 0.002
	if extra_reach > 0.0:
		var own := BoxShape3D.new()
		own.size = box.size
		query.shape = own
	else:
		query.shape = shape
	query.transform = transform * Transform3D(Basis.IDENTITY, box.get_center())
	query.motion = Vector3.ZERO
	return not soldier.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## CoverEvaluator reutiliza su consulta: mismo resultado que un rayo nuevo por consulta.
func _compare_cover(soldier: Soldier) -> void:
	var threats := soldier.memory.strongest(AutonomousCover.MAX_THREATS)
	if threats.is_empty() or _frame % 9 != 0:
		return
	var evaluator := CoverEvaluator.new(soldier.get_world_3d().direct_space_state, RID(), _lab.autonomous_cover._weights)
	var space := soldier.get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, Vector3(1.5, 0, 0), Vector3(0, 0, -2)]:
		var position := soldier.global_position + offset
		_record("cover", evaluator.protection_at(position, threats) == _reference_protection(space, position, threats)
			and evaluator.opportunity_at(position, threats) == _reference_opportunity(space, position, threats),
			soldier.entity_id)
	# Rutas reales del navmesh a coberturas cercanas contra los puntos ocupados reales.
	var autonomous := _lab.autonomous_cover
	var map: RID = autonomous.get("_map")
	var allies: Array[Soldier] = autonomous.call("_allies_of", soldier)
	var occupied: Array[Vector3] = autonomous.call("_occupied_points", soldier, allies)
	for candidate in _lab.cover.candidates_near(soldier.global_position, 15.0).slice(0, 3):
		var path := NavigationServer3D.map_get_path(map, soldier.global_position, candidate.position, true)
		_record("route", CoverEvaluator.route_crossings(path, occupied) == _reference_route_crossings(path, occupied),
			"%s→%s" % [soldier.entity_id, candidate.candidate_id])


func _reference_ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, CoverEvaluator.WORLD_MASK)).is_empty()


func _reference_protection(space: PhysicsDirectSpaceState3D, position: Vector3, threats: Array[ThreatRecord]) -> float:
	var covered := 0.0
	var weight := 0.0
	for threat in threats:
		var eye := threat.last_position + Vector3.UP * Soldier.EYE_HEIGHT
		var blocked := 0
		for height in CoverEvaluator.BODY_SAMPLE_HEIGHTS:
			if not _reference_ray(space, eye, position + Vector3.UP * height):
				blocked += 1
		covered += threat.confidence * blocked / CoverEvaluator.BODY_SAMPLE_HEIGHTS.size()
		weight += threat.confidence
	return covered / weight if weight > 0.0 else 0.0


func _reference_opportunity(space: PhysicsDirectSpaceState3D, position: Vector3, threats: Array[ThreatRecord]) -> float:
	var muzzle := position + Vector3.UP * Soldier.MUZZLE_HEIGHT
	var open := 0.0
	var weight := 0.0
	for threat in threats:
		weight += threat.confidence
		for height in [Soldier.AIM_HEIGHT, Soldier.HEAD_HEIGHT]:
			if _reference_ray(space, muzzle, threat.last_position + Vector3.UP * height):
				open += threat.confidence
				break
	return open / weight if weight > 0.0 else 0.0


## CoverEvaluator.route_crossings descarta por caja los puntos lejanos: mismo recuento que el
## código anterior en rutas y puntos al azar, muchos justo en el borde de ROUTE_CLEARANCE.
func _check_route_crossings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	var cases := 0
	var diffs := 0
	var crossings := 0
	for case_index in 3000:
		var path := PackedVector3Array()
		var corner := Vector3(rng.randf_range(-80, 80), rng.randf_range(-1, 1), rng.randf_range(-80, 80))
		for i in rng.randi_range(0, 7):
			path.append(corner)
			corner += Vector3(rng.randf_range(-12, 12), rng.randf_range(-0.5, 0.5), rng.randf_range(-12, 12))
		var occupied: Array[Vector3] = []
		for i in rng.randi_range(0, 40):
			if not path.is_empty() and rng.randf() < 0.6:
				# Junto a un punto de la ruta o de un tramo, cerca del borde de la holgura.
				var a := path[rng.randi() % path.size()]
				var b := path[rng.randi() % path.size()]
				var on := a.lerp(b, rng.randf())
				var side := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
				occupied.append(on + side * (CoverEvaluator.ROUTE_CLEARANCE + rng.randf_range(-0.02, 0.02)) + Vector3.UP * rng.randf_range(-2, 2))
			else:
				occupied.append(Vector3(rng.randf_range(-100, 100), 0, rng.randf_range(-100, 100)))
		var fast := CoverEvaluator.route_crossings(path, occupied)
		var reference := _reference_route_crossings(path, occupied)
		cases += 1
		crossings += reference
		diffs += 0 if fast == reference else 1
	check(diffs == 0 and crossings > 1000, "SEQ-08: cruces de ruta con descarte por caja: %d casos, %d cruces, %d diferencias" % [
		cases, crossings, diffs])


## Código anterior de CoverEvaluator.route_crossings.
func _reference_route_crossings(path: PackedVector3Array, occupied: Array[Vector3]) -> int:
	var crossings := 0
	for point in occupied:
		var flat_point := GroundMath.flat(point)
		for i in range(1, path.size()):
			var closest := Geometry3D.get_closest_point_to_segment(flat_point,
				GroundMath.flat(path[i - 1]), GroundMath.flat(path[i]))
			if closest.distance_to(flat_point) < CoverEvaluator.ROUTE_CLEARANCE:
				crossings += 1
				break
	return crossings


func _record(key: String, same: bool, detail: String) -> void:
	_counts[key] = _counts.get(key, 0) + 1
	if not same:
		_diffs[key] = _diffs.get(key, 0) + 1
		if not _first_diff.has(key):
			_first_diff[key] = "%s (paso %d)" % [detail, _frame]


## Como el benchmark: la mitad por bando, en rejilla delante de cada línea.
func _spawn_up_to(wanted: int) -> void:
	for faction: String in ["A", "B"]:
		var per_side := ceili(wanted / 2.0) if faction == "A" else floori(wanted / 2.0)
		var count := 0
		for unit in _lab.units:
			count += 1 if unit.faction_id == faction else 0
		var sign := -1.0 if faction == "A" else 1.0
		for i in 100:
			if count >= per_side:
				break
			var x := (i % COLUMNS - (COLUMNS - 1) / 2.0) * SPACING
			var z := sign * (30.0 + (i / COLUMNS) * SPACING)
			if _lab.spawn_soldier(faction, Vector3(x, 0, z), Vector3(0, 0, -sign)) != null:
				count += 1

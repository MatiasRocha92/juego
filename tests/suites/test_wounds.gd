extends TestSuite

## JUG-068 (D252): gran calibre, destrozo de mortero y artillería, y heridas que se ven (sangre,
## charco, contenido gráfico). Campo de pruebas como test_blast_shock.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const MG: WeaponDefinition = preload("res://content/definitions/weapons/mg_12_7_provisional.tres")
const CANNON: WeaponDefinition = preload("res://content/definitions/weapons/autocannon_30_provisional.tres")
const FATAL_DAMAGE: float = 10000.0
const OPEN_POINT: Vector3 = Vector3(-12, 0, -50)
## Lejos de la artillería (152 mm: metralla hasta 50 m).
const PARKING: Vector3 = Vector3(35, 0, 40)
const SAMPLES: int = 4000

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	_lab = await _h.open()
	GoreSettings.set_enabled(true, false)
	await _prepare()
	_check_bullet_rates()
	_check_devastation_rates()
	await _check_artillery()
	await _check_heavy_gun()
	await _check_body_layers()
	await _check_hit_marks()
	await _check_pool()
	await _check_gore_off()
	await _check_test_fire()
	await _check_open_body()
	GoreSettings.set_enabled(true, false)
	await _h.close_lab()
	await _h.dispose()


func _prepare() -> void:
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	_lab.contact_search.enabled = false
	for unit in _lab.units:
		if unit.faction_id == LabField.HOSTILE_FACTION_ID:
			_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal",
				FATAL_DAMAGE, _lab.clock.tick))
	await _h.wait_physics(2)
	var blues := _blues()
	for i in blues.size():
		_place(blues[i], PARKING + Vector3(i * 2.0, 0, 0))
	await _h.wait_physics(5)


func _blues() -> Array[Soldier]:
	var blues: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == Lab.FACTION_ID and unit.is_capable():
			blues.append(unit)
	return blues


## Un azul capaz y sin heridas.
func _fresh() -> Soldier:
	for unit in _blues():
		if not unit.health.invulnerable and is_equal_approx(unit.health.current, unit.health.max_health) \
				and unit.health.amputations.is_empty():
			return unit
	return null


func _place(unit: Soldier, position: Vector3) -> void:
	unit.global_position = position
	unit.velocity = Vector3.ZERO
	unit.posture.target_stance = Posture.Stance.STANDING
	unit.posture._apply(Posture.Stance.STANDING)


# --- WD-01: bala de gran calibre: tasas y parte según dónde da ---------------------------------

func _check_bullet_rates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 68
	var lost := 0
	var rifle := 0
	for i in SAMPLES:
		if not LimbLoss.bullet_zone(MG.limb_amputation_chance, "leg_left", 0.3, false, rng).is_empty():
			lost += 1
		if not LimbLoss.bullet_zone(0.0, "leg_left", 0.3, false, rng).is_empty():
			rifle += 1
	var rate := float(lost) / SAMPLES
	var foot := LimbLoss.bullet_zone(1.0, "leg_right", 0.1, false, rng)
	var shin := LimbLoss.bullet_zone(1.0, "leg_right", 0.4, false, rng)
	var thigh := LimbLoss.bullet_zone(1.0, "leg_right", 0.7, false, rng)
	var body := LimbLoss.bullet_zone(1.0, "body", 1.2, false, rng)
	var arms := {}
	for i in 300:
		arms[LimbLoss.bullet_zone(1.0, "arm_left", 1.2, false, rng)] = true
	check(absf(rate - MG.limb_amputation_chance) <= 0.03 and CANNON.limb_amputation_chance == 0.5 and rifle == 0
		and foot == "foot_right" and shin == "shin_right" and thigh == "thigh_right" and body.is_empty()
		and arms.size() == 3 and arms.has("upper_arm_left"),
		"WD-01: 12,7 mm arranca el %.0f %% de las piernas alcanzadas (fusil: %d); pie, media pierna y muslo según la altura (%s, %s, %s); el tronco no; el brazo, mano/antebrazo/entero (%s)" % [
			rate * 100.0, rifle, foot, shin, thigh, ", ".join(PackedStringArray(arms.keys()))])


# --- WD-02: destrozo: varios miembros a la vez, desde el muslo o el hombro, cara y tronco -------

func _check_devastation_rates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 152
	var counts := {}
	var proximal := 0
	var parts := 0
	var face := 0
	var torso := 0
	var distinct := true
	var runs := 1000
	for i in runs:
		var zones := LimbLoss.devastation_zones(ARTILLERY, OPEN_POINT, Vector3.FORWARD, OPEN_POINT + Vector3(2, 0, 0), rng)
		var limbs := 0
		var seen := {}
		for zone in zones:
			if zone == LimbLoss.FACE:
				face += 1
			elif zone == LimbLoss.TORSO:
				torso += 1
			else:
				limbs += 1
				parts += 1
				if zone.begins_with("thigh") or zone.begins_with("upper_arm"):
					proximal += 1
				var limb := zone.get_slice("_", zone.get_slice_count("_") - 1) + ("leg" if zone.begins_with("foot") or zone.begins_with("shin") or zone.begins_with("thigh") else "arm")
				distinct = distinct and not seen.has(limb)
				seen[limb] = true
		counts[limbs] = counts.get(limbs, 0) + 1
	var proximal_share := float(proximal) / maxf(parts, 1)
	check(counts.keys().all(func(n: int) -> bool: return n >= ARTILLERY.devastation_limbs.x and n <= ARTILLERY.devastation_limbs.y)
		and distinct and absf(proximal_share - ARTILLERY.devastation_part_shares.z) <= 0.04
		and absf(float(face) / runs - ARTILLERY.devastation_face_chance) <= 0.05
		and absf(float(torso) / runs - ARTILLERY.devastation_torso_chance) <= 0.05,
		"WD-02: 152 mm: de %d a %d miembros distintos a la vez (%s), %.0f %% desde el muslo o el hombro, cara %.0f %%, tronco %.0f %%" % [
			ARTILLERY.devastation_limbs.x, ARTILLERY.devastation_limbs.y, counts, proximal_share * 100.0,
			100.0 * face / runs, 100.0 * torso / runs])


# --- WD-03: el proyectil de 152 mm a 4 m destroza; a 10 m, como siempre dentro del radio letal ---

func _check_artillery() -> void:
	var near := _fresh()
	_place(near, OPEN_POINT)
	await _h.wait_physics(3)
	var report := _lab.explosions.detonate(ARTILLERY, OPEN_POINT + Vector3(4.0, 0, 0))
	await _h.wait_physics(10)
	var zones: Array = report.devastations.get(near.entity_id, [])
	var limbs := zones.filter(func(z: String) -> bool: return z != LimbLoss.FACE and z != LimbLoss.TORSO)
	var visual := near.visual()
	var shown := visual.amputation() if visual != null else null
	var all_shown := shown != null and limbs.all(func(z: String) -> bool: return shown.zones().has(z))
	var recorded := zones.all(func(z: String) -> bool: return near.health.amputations.has(z))
	var mortar := MORTAR_82.devastation_radius > 0.0 and MORTAR_82.devastation_radius < ARTILLERY.devastation_radius
	check(near.health.is_dead() and limbs.size() >= ARTILLERY.devastation_limbs.x and recorded and all_shown and mortar
		and not report.amputations.has(near.entity_id),
		"WD-03: 152 mm a 4 m: muerto (%s) y destrozado (%s), todo en la salud (%s) y lo arrancado se ve (%s)" % [
			near.health.describe(), ", ".join(PackedStringArray(zones)), recorded, all_shown])


# --- WD-04: la ametralladora de 12,7 mm arranca miembros; el fusil, nunca ------------------------

func _check_heavy_gun() -> void:
	var gunner := _fresh()
	var target := _blues().filter(func(u: Soldier) -> bool: return u != gunner and not u.health.invulnerable \
		and u.health.amputations.is_empty())[0] as Soldier
	_place(gunner, OPEN_POINT + Vector3(-10, 0, 8))
	_place(target, OPEN_POINT + Vector3(0, 0, 8))
	target.health.invulnerable = true
	gunner.face(Vector3.RIGHT)
	await _h.wait_physics(30)
	gunner.weapon.clearance_enabled = false
	var rifle := gunner.weapon.definition
	var rifle_lost := 0
	for i in 40:
		gunner.fire_control.fire_shot(target.global_position + Vector3(0, 0.4, 0), target)
		await _h.wait_physics(1)
	rifle_lost = target.health.amputations.size()
	gunner.weapon.definition = MG
	var shots := 0
	while target.health.amputations.is_empty() and shots < 80:
		gunner.fire_control.fire_shot(target.global_position + Vector3(0, 0.4, 0), target)
		shots += 1
		await _h.wait_physics(1)
	gunner.weapon.definition = rifle
	gunner.weapon.clearance_enabled = true
	var lost: Array = target.health.amputations.keys()
	check(rifle_lost == 0 and not lost.is_empty() and lost.all(func(z: String) -> bool: return AmputationVisual.ZONES.has(z)),
		"WD-04: con fusil, 40 tiros a las piernas sin arrancar nada (%d); con 12,7 mm, a los %d tiros: %s" % [
			rifle_lost, shots, ", ".join(PackedStringArray(lost))])
	target.health.invulnerable = false
	_place(gunner, PARKING)
	_place(target, PARKING + Vector3(0, 0, 4))
	await _h.wait_physics(3)


# --- WD-05: las mallas del cuerpo, en su capa (las manchas del suelo no las pintan) --------------

func _check_body_layers() -> void:
	var subject := _fresh()
	var meshes := subject.visual().model_node().find_children("*", "MeshInstance3D", true, false)
	var all_body := not meshes.is_empty() and meshes.all(func(m: MeshInstance3D) -> bool:
		return m.layers == WoundVisual.BODY_RENDER_LAYER)
	check(all_body, "WD-05: las %d mallas del soldado, solo en la capa del cuerpo" % meshes.size())


# --- WD-06: un tiro deja mancha en el cuerpo (colgada del hueso), gotas y salpicadura -------------

func _check_hit_marks() -> void:
	var subject := _fresh()
	_place(subject, OPEN_POINT + Vector3(0, 0, -6))
	subject.health.invulnerable = true
	await _h.wait_physics(5)
	var wounds := subject.visual().wounds()
	var before := wounds.body_decals().size()
	var ground_before := _ground_marks()
	_hit(subject, subject.get_center(), Vector3.RIGHT)
	await _h.wait_physics(2)
	var decals := wounds.body_decals()
	var on_bone: bool = decals.size() == before + 1 and decals.back().get_parent() is BoneAttachment3D \
		and decals.back().cull_mask == WoundVisual.BODY_RENDER_LAYER
	var drops := _lab.find_children("BloodDrops*", "CPUParticles3D", true, false).size()
	var ground := _ground_marks() - ground_before
	check(on_bone and drops >= 1 and ground >= 1,
		"WD-06: un tiro: mancha en el cuerpo colgada del hueso (%s), gotas (%d) y salpicadura en el suelo (%d)" % [
			on_bone, drops, ground])
	subject.health.invulnerable = false


# --- WD-07: abatido y tendido, el charco crece ------------------------------------------------

func _check_pool() -> void:
	var subject := _fresh()
	_place(subject, OPEN_POINT + Vector3(4, 0, -6))
	await _h.wait_physics(3)
	_hit(subject, subject.get_center(), Vector3.RIGHT, 100.0)
	await _h.wait_physics(roundi(3.0 * 60))
	var pool := subject.visual().wounds().pool()
	var early := pool.size.x if pool != null else 0.0
	await _h.wait_physics(roundi(10.0 * 60))
	var later := pool.size.x if pool != null else 0.0
	check(not subject.is_capable() and pool != null and pool.cull_mask == WoundVisual.WORLD_RENDER_LAYER
		and later > early + 0.1 and later <= WoundVisual.POOL_MAX + 0.01,
		"WD-07: abatido, el charco bajo la cadera crece de %.2f a %.2f m" % [early, later])


# --- WD-08: sin contenido gráfico no se ve nada nuevo, pero la simulación es la misma ------------

func _check_gore_off() -> void:
	GoreSettings.set_enabled(false, false)
	var subject := _fresh()
	_place(subject, OPEN_POINT + Vector3(-4, 0, -6))
	await _h.wait_physics(3)
	var ground_before := _ground_marks()
	var before := subject.visual().wounds().body_decals().size()
	_hit(subject, subject.get_center(), Vector3.RIGHT, 30.0)
	var recorded := subject.health.amputate("hand_left", subject.global_position)
	await _h.wait_physics(5)
	check(recorded and subject.health.amputations.has("hand_left") and subject.visual().amputation() == null
		and subject.visual().wounds().body_decals().size() == before and _ground_marks() == ground_before,
		"WD-08: sin contenido gráfico: la mano arrancada queda en la salud (%s) pero no se ve, ni manchas" % recorded)
	GoreSettings.set_enabled(true, false)


# --- WD-09 (JUG-069): disparo de prueba con el ratón: bala de 12,7 mm al que hay bajo el cursor y
# al muerto tendido (arranca la parte del hueso alcanzado); las explosiones, elegibles -----------

func _check_test_fire() -> void:
	var tools := _lab.find_child("FieldTools", true, false) as FieldTools
	var target := _fresh()
	_place(target, OPEN_POINT + Vector3(-8, 0, 6))
	target.health.invulnerable = true
	await _h.wait_physics(5)
	_lab.tactical_camera.center_on(target.global_position)
	await _h.wait_physics(3)
	tools.select_test_fire(2)
	var aiming := tools.is_placing() and tools.test_fire_item() == MG
	var before := target.visual().wounds().body_decals().size()
	var screen := _lab.tactical_camera.camera.unproject_position(target.get_center())
	tools.place_at(screen)
	await _h.wait_physics(2)
	var hit := target.visual().wounds().body_decals().size() > before
	target.health.invulnerable = false
	_lab.damage.apply(_lab.damage.new_event("test", target.entity_id, target.get_center(), "test_fatal", FATAL_DAMAGE,
		_lab.clock.tick))
	await _h.wait_physics(60)
	var shots := 0
	while not target.health.amputations.has("thigh_left") and shots < 60:
		_lab.apply_test_bullet(MG, target, target.visual().hips_point(), Vector3.DOWN, "LegUpper.L")
		shots += 1
	var grenade := tools.test_fire_item()
	tools.select_test_fire(4)
	grenade = tools.test_fire_item()
	tools.select_test_fire(7)
	var artillery := tools.test_fire_item() == ARTILLERY
	# JUG-139: la granada de humo se enciende donde apunta el cursor.
	tools.select_test_fire(FieldTools.TEST_FIRE_SMOKE)
	var clouds_before := _lab.smoke.cloud_count
	tools.place_at(_lab.tactical_camera.camera.unproject_position(OPEN_POINT + Vector3(-8, 0, 6)))
	var smoke_lit := _lab.smoke.cloud_count == clouds_before + 1
	tools.stop_placing()
	check(aiming and hit and target.health.amputations.has("thigh_left") and shots < 60
		and grenade == _lab.grenades.definition_for(_lab.controlled_faction_id) and artillery and smoke_lit
		and not tools.is_placing(),
		"WD-09: disparo de prueba: la bala de 12,7 mm da al que está bajo el cursor (%s); al muerto le arranca el muslo alcanzado a los %d tiros; granada del bando y artillería elegibles (%s); granada de humo encendida bajo el cursor (%s)" % [
			hit, shots, artillery, smoke_lit])


# --- WD-10 (JUG-070): cara y tronco abiertos: copia propia de la malla con menos triángulos (la
# compartida intacta), agujero por delante y cavidad colgada del hueso, en los dos bandos ---------

func _check_open_body() -> void:
	var results: Array[String] = []
	var ok := true
	for faction: String in [Lab.FACTION_ID, "B"]:
		var subject: Soldier = null
		var other: Soldier = null
		for unit in _lab.units:
			if unit.faction_id != faction or unit.health.invulnerable:
				continue
			if unit.health.amputations.has("face") or unit.health.amputations.has("torso"):
				continue
			if subject == null:
				subject = unit
			elif other == null:
				other = unit
		if subject == null or other == null:
			ok = false
			results.append("%s: sin soldados" % faction)
			continue
		var shared := _body(other).mesh
		var shared_triangles := _triangles(shared)
		var origin := subject.global_position + subject.get_facing() * 3.0 + Vector3.UP * 0.5
		var started := Time.get_ticks_usec()
		subject.health.amputate("face", origin)
		subject.health.amputate("torso", origin)
		var cost := (Time.get_ticks_usec() - started) / 1000.0
		var deferred := _body(subject).mesh == shared
		await _h.wait_physics(4)
		var view := subject.visual().devastation()
		# Lo que cuesta rehacer la malla (se hace sola en un cuadro posterior; aquí, otra vez a mano).
		started = Time.get_ticks_usec()
		if view != null:
			view._rebuild()
		var rebuild := (Time.get_ticks_usec() - started) / 1000.0
		var own := _body(subject).mesh
		var holes: Array[Dictionary] = view.holes() if view != null else []
		var front := holes.all(func(hole: Dictionary) -> bool: return (hole["normal"] as Vector3).z > 0.5) and holes.size() == 2
		var cavities := subject.visual().find_children("Devastation_*", "BoneAttachment3D", true, false).size()
		var carved := own != shared and _triangles(own) < shared_triangles and _body(other).mesh == shared \
			and _triangles(shared) == shared_triangles
		ok = ok and carved and front and cavities == 2 and deferred
		results.append("%s: %d → %d triángulos, compartida igual (%s), por delante (%s), cavidades %d, %.1f ms al momento y %.1f ms después (%s)" % [
			faction, shared_triangles, _triangles(own), _triangles(shared) == shared_triangles, front, cavities, cost,
			rebuild, "en otro cuadro" if deferred else "a la vez"])
	check(ok, "WD-10: cara y tronco abiertos: %s" % "; ".join(results))


func _body(unit: Soldier) -> MeshInstance3D:
	return unit.visual().find_child("MergedBody", true, false) as MeshInstance3D


static func _triangles(mesh: Mesh) -> int:
	var total := 0
	for surface in mesh.get_surface_count():
		total += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return total


func _hit(victim: Soldier, point: Vector3, direction: Vector3, amount: float = 30.0) -> void:
	var event := _lab.damage.new_event("test", victim.entity_id, point, "bullet", amount, _lab.clock.tick)
	event.direction = direction.normalized()
	event.hit_zone = "body"
	_lab.damage.apply(event)


func _ground_marks() -> int:
	var count := 0
	for decal in _lab.find_children("*", "Decal", true, false):
		if (decal as Decal).cull_mask == WoundVisual.WORLD_RENDER_LAYER and decal.is_inside_tree() \
				and not decal.is_queued_for_deletion():
			count += 1
	return count

extends TestSuite

## JUG-066 (D250, M4-H): la onda de la granada derriba, aturde y arranca miembros. Campo de
## pruebas como test_explosions: los rojos mueren al empezar, los azules que no se usan se
## apartan y la IA que movería o cambiaría de postura al sujeto se apaga.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const RGD5: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_rgd5.tres")
const M67: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")
const FATAL_DAMAGE: float = 10000.0
## Campo abierto del sur, sin coberturas a 12 m (CF-11).
const OPEN_POINT: Vector3 = Vector3(-12, 0, -50)
## Pared media de 1,3 m del oeste (CF-07): cara sur en z = −25,3.
const WALL_FACE_Z: float = -25.3
const WALL_SUBJECT: Vector3 = Vector3(-14, 0, -25.8)
const PARKING: Vector3 = Vector3(30, 0, -45)
const SAMPLES: int = 2000
## Tiempo máximo para levantarse, recoger el fusil y dejar de estar aturdido (s).
const RECOVERY_LIMIT_SECONDS: float = 20.0

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	_lab = await _h.open()
	await _prepare()
	var subject := _blues()[0]
	subject.health.invulnerable = true
	_check_factions()
	_check_bands(subject)
	await _check_cover(subject)
	await _check_prone(subject)
	_check_amputation_rates()
	_check_nearest_limb()
	await _check_knockdown_cycle(subject)
	await _check_stays_down(subject)
	await _check_suppressed_pickup(subject)
	await _check_order_unarmed(subject)
	await _check_wall_push(subject)
	await _check_incapacitated(subject)
	await _check_amputation_applied()
	await _h.close_lab()
	await _h.dispose()


func _prepare() -> void:
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	for unit in _lab.units:
		if unit.faction_id == LabField.HOSTILE_FACTION_ID:
			_lab.damage.apply(_lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal",
				FATAL_DAMAGE, _lab.clock.tick))
	await _h.wait_physics(2)
	var blues := _blues()
	for i in range(1, blues.size()):
		_place(blues[i], PARKING + Vector3(i * 1.5, 0, 0), Posture.Stance.STANDING)
	_place(blues[0], OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(5)


func _blues() -> Array[Soldier]:
	var blues: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == Lab.FACTION_ID and unit.is_capable():
			blues.append(unit)
	return blues


func _place(unit: Soldier, position: Vector3, stance: Posture.Stance) -> void:
	unit.global_position = position
	unit.velocity = Vector3.ZERO
	unit.posture.target_stance = stance
	unit.posture._apply(stance)


## Qué le hace la onda a `subject` en `report`: "blast", "knockdown", "stagger" o "none".
static func _effect(report: ExplosionService.ExplosionReport, subject: Soldier) -> String:
	if report.blast_ids.has(subject.entity_id):
		return "blast"
	if report.knockdowns.has(subject.entity_id):
		return "knockdown"
	if report.staggers.has(subject.entity_id):
		return "stagger"
	return "none"


func _simulate(definition: ExplosiveDefinition, point: Vector3, rng_seed: int) -> ExplosionService.ExplosionReport:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return _lab.explosions.simulate(definition, point, rng)


# --- BS-01: cada bando lanza su granada ---------------------------------------------------------

func _check_factions() -> void:
	var blue := _lab.grenades.definition_for(Lab.FACTION_ID)
	var red := _lab.grenades.definition_for(LabField.HOSTILE_FACTION_ID)
	# JUG-068 (D252): el usuario corrige: azul M67, rojo RGD-5.
	check(blue.explosive_id == "m67" and red.explosive_id == "rgd5"
		and _lab.grenades.definition_for("X") == GrenadeService.DEFINITION,
		"BS-01: el Bando A lanza la M67 (%s), el hostil la RGD-5 (%s); sin entrada, la de siempre" % [
			blue.explosive_id, red.explosive_id])


# --- BS-02: bandas de distancia al descubierto --------------------------------------------------

func _check_bands(subject: Soldier) -> void:
	var rows := PackedStringArray()
	var expected := {2.0: "blast", 4.5: "knockdown", 8.0: "stagger", 12.0: "none"}
	var ok := true
	for definition: ExplosiveDefinition in [RGD5, M67]:
		for distance: float in expected:
			# El pecho del sujeto, a `distance` de la explosión (la granada queda en el suelo).
			var report := _simulate(definition, OPEN_POINT + Vector3(distance, 0, 0), 21)
			var effect := _effect(report, subject)
			ok = ok and effect == expected[distance]
			if distance == 12.0:
				ok = ok and report.hits_on(subject.entity_id) == 0
			rows.append("%s %.1f m: %s" % [definition.explosive_id, distance, effect])
	check(ok, "BS-02: de pie al descubierto: mata a ≤3 m, derriba hasta 6, aturde hasta 10 y a 12 m nada ni metralla (%s)" % "; ".join(rows))


# --- BS-03: detrás de una pared la onda llega como desde más lejos ------------------------------

func _check_cover(subject: Soldier) -> void:
	var open_report := _simulate(RGD5, OPEN_POINT + Vector3(5.0, 0, 0), 22)
	_place(subject, WALL_SUBJECT, Posture.Stance.CROUCHED)
	await _h.wait_physics(3)
	# Al otro lado de la pared, a 5 m.
	var covered_report := _simulate(RGD5, WALL_SUBJECT + Vector3(0, 0, 5.0), 22)
	var open_effect := _effect(open_report, subject)
	var covered_effect := _effect(covered_report, subject)
	check(open_effect == "knockdown" and covered_effect == "stagger",
		"BS-03: a 5 m, al descubierto le derriba (%s) y tras la pared de 1,3 m solo le aturde (%s)" % [
			open_effect, covered_effect])
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- BS-04: tumbado, el derribo llega menos lejos -----------------------------------------------

func _check_prone(subject: Soldier) -> void:
	var point := OPEN_POINT + Vector3(5.0, 0, 0)
	var standing := _effect(_simulate(RGD5, point, 23), subject)
	_place(subject, OPEN_POINT, Posture.Stance.PRONE)
	await _h.wait_physics(3)
	var prone := _effect(_simulate(RGD5, point, 23), subject)
	check(standing == "knockdown" and prone == "stagger",
		"BS-04: a 5 m, de pie le derriba (%s) y tumbado solo le aturde (%s)" % [standing, prone])
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- BS-05: tasas de amputación según la distancia ----------------------------------------------

func _check_amputation_rates() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var contact := [0, 0]
	var near := [0, 0]
	for i in SAMPLES:
		var a := ExplosionService.amputation_part(RGD5, 0.6, rng)
		if a >= 0:
			contact[a] += 1
		var b := ExplosionService.amputation_part(RGD5, 2.5, rng)
		if b >= 0:
			near[b] += 1
	var contact_rate := float(contact[0] + contact[1]) / SAMPLES
	var major_share := float(contact[1]) / maxf(contact[0] + contact[1], 1)
	var near_distal := float(near[0]) / SAMPLES
	var near_major := float(near[1]) / SAMPLES
	check(absf(contact_rate - RGD5.contact_amputation_chance) <= 0.05
		and absf(major_share - RGD5.contact_major_share) <= 0.05
		and absf(near_distal - RGD5.near_distal_chance) <= 0.05
		and absf(near_major - RGD5.near_major_chance) <= 0.05,
		"BS-05: a 0,6 m arranca un miembro el %d %% (%d %% la parte grande); a 2,5 m pie/mano %d %%, media pierna/antebrazo %d %%" % [
			roundi(contact_rate * 100), roundi(major_share * 100), roundi(near_distal * 100), roundi(near_major * 100)])


# --- BS-06: el miembro arrancado es el más cercano ----------------------------------------------

func _check_nearest_limb() -> void:
	var feet := Vector3.ZERO
	var facing := Vector3(0, 0, -1)
	var right := facing.cross(Vector3.UP)
	var left_low := ExplosionService.nearest_limb(feet, facing, feet - right * 0.8 + Vector3.UP * 0.1)
	var right_low := ExplosionService.nearest_limb(feet, facing, feet + right * 0.8 + Vector3.UP * 0.1)
	var right_high := ExplosionService.nearest_limb(feet, facing, feet + right * 0.8 + Vector3.UP * 1.3)
	check(left_low == "left_leg" and right_low == "right_leg" and right_high == "right_arm",
		"BS-06: abajo a la izquierda pierde la pierna izquierda (%s), abajo a la derecha la derecha (%s), alto a la derecha el brazo (%s)" % [
			left_low, right_low, right_high])


# --- BS-07 (JUG-067): derribado, quieto en el suelo, cuerpo a tierra y recoge el fusil tumbado ---

func _check_knockdown_cycle(subject: Soldier) -> void:
	var start := subject.global_position
	var push := Vector3(1.0, 0, 0)
	subject.knock_down(push, 4.0, true)
	await _h.wait_physics(2)
	var visual := subject.visual()
	var shown := visual != null and visual.is_inside_tree()
	var knocked := subject.concussion.is_knocked() and subject.is_recovering() and subject.posture.is_prone()
	var lying := not shown or visual.is_lying()
	var loose := not shown or (visual.weapon_prop() != null and visual.weapon_prop().is_loose())
	await _h.wait_physics(roundi(Concussion.PUSH_SECONDS * 60) + 4)
	var moved := GroundMath.flat(subject.global_position - start)
	var pushed := moved.length() >= 0.8 and moved.length() <= 1.05 and moved.normalized().dot(push.normalized()) > 0.95
	# Quieto en el suelo hasta KNOCKED_SECONDS, acabado el empuje (lo que se mueva al reincorporarse
	# no cuenta).
	await _h.wait_physics(20)
	var still_at := subject.global_position
	var last_knocked := still_at
	var fallen_hips := Vector3.INF
	while subject.concussion.is_knocked():
		last_knocked = subject.global_position
		if shown and visual.ragdoll() != null:
			var body := visual.ragdoll()
			fallen_hips = (body.hips.global_transform * body.hips.body_offset.affine_inverse()).origin
		await _h.wait_physics(1)
	var quiet := GroundMath.flat(last_knocked - still_at).length()
	# Al reincorporarse, la cadera que se ve cuando el ragdoll ya cedió sigue donde cayó.
	var seam := -1.0
	if shown and fallen_hips.is_finite():
		var waited_fade := 0
		while visual.ragdoll() != null and waited_fade < 120:
			await _h.wait_physics(1)
			waited_fade += 1
		var hips_now: Array[Vector3] = []
		var skeleton: Skeleton3D = visual._skeleton
		var hips_bone := skeleton.find_bone("Hips")
		var read := func() -> void: hips_now.append(skeleton.global_transform * skeleton.get_bone_global_pose(hips_bone).origin)
		skeleton.skeleton_updated.connect(read)
		await _h.wait_physics(3)
		skeleton.skeleton_updated.disconnect(read)
		if not hips_now.is_empty():
			seam = GroundMath.flat(hips_now[0] - fallen_hips).length()
	var limit := roundi(RECOVERY_LIMIT_SECONDS * 60)
	var waited := 0
	while waited < limit and subject.concussion.holds():
		await _h.wait_physics(10)
		waited += 10
	# La mano lo tomó (puede seguir llevándolo a su sitio, D112) y enseguida lo tiene.
	var taken := not shown or (visual.weapon_prop() != null and not visual.weapon_prop().is_loose())
	var settle := 0
	while shown and settle < 120 and visual.weapon_prop() != null and not visual.weapon_prop().is_held():
		await _h.wait_physics(5)
		settle += 5
	var held := taken and (not shown or visual.weapon_prop().is_held())
	var armed := not subject.concussion.holds() and not subject.is_recovering() and subject.concussion.pickups == 1 \
		and not subject.concussion.dropped_weapon
	var prone := subject.posture.is_prone() and subject.posture.stays_down()
	var shaky := subject.concussion.is_staggering() and subject.concussion.aim_factor() == Concussion.AIM_FACTOR
	check(knocked and lying and loose and pushed and quiet < 0.02 and armed and held and prone and shaky
		and (seam < 0.0 or seam < 0.2),
		"BS-07: derribado tendido (%s, ragdoll %s, fusil suelto %s), empujado %.2f m, quieto en el suelo (se movió %.3f m), la pose tendida empieza sobre el cuerpo (cadera a %s m), recoge el fusil tumbado en %.1f s (%s) y sigue cuerpo a tierra y aturdido (%s, %s)" % [
			knocked, lying, loose, moved.length(), quiet, "%.3f" % seam if seam >= 0.0 else "—", waited / 60.0, armed and held,
			prone, shaky])
	await _wait_recovered(subject)


# --- BS-12 (JUG-067): no se levanta solo; con la IA de posturas y de cobertura encendidas ---------

func _check_stays_down(subject: Soldier) -> void:
	_lab.autonomous_cover.enabled = true
	_lab.postures.enabled = true
	await _h.wait_physics(roundi(20.0 * 60))
	var down := subject.posture.is_prone() and subject.posture.stays_down() and not subject.locomotion.is_moving
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	# Con una orden de moverse se levanta (transición normal) y va.
	var target := subject.global_position + Vector3(0, 0, 4)
	subject.move_to(target)
	var waited := 0
	var rose := false
	while waited < 10 * 60 and subject.locomotion.is_moving:
		await _h.wait_physics(10)
		waited += 10
		rose = rose or subject.posture.is_transitioning()
	var arrived := GroundMath.flat(subject.global_position - target).length() < 0.6
	check(down and rose and arrived and subject.posture.stance == Posture.Stance.STANDING and not subject.posture.stays_down(),
		"BS-12: derribado, a los 20 s sigue cuerpo a tierra con la IA encendida (%s); con una orden de moverse se levanta y llega (%s, %s)" % [
			down, rose, arrived])
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- BS-13 (JUG-067): suprimido no recoge el fusil; sin supresión, sí ----------------------------

func _check_suppressed_pickup(subject: Soldier) -> void:
	subject.knock_down(Vector3(0.6, 0, 0), 2.0, true)
	var waited := 0
	var pinned_for := 0
	while waited < 10 * 60:
		subject.suppression.value = 1.0
		subject.suppression.level = SuppressionState.Level.PINNED
		await _h.wait_physics(5)
		waited += 5
		if subject.concussion.phase == Concussion.Phase.UNARMED:
			pinned_for += 5
	var waits := subject.concussion.phase == Concussion.Phase.UNARMED and subject.concussion.dropped_weapon
	subject.suppression.value = 0.0
	subject.suppression.level = SuppressionState.Level.NONE
	waited = 0
	while waited < 5 * 60 and subject.concussion.holds():
		await _h.wait_physics(5)
		waited += 5
	check(waits and pinned_for >= 4 * 60 and not subject.concussion.holds() and not subject.concussion.dropped_weapon,
		"BS-13: suprimido espera tumbado sin el fusil (%.1f s sin recogerlo); sin supresión lo recoge en %.1f s" % [
			pinned_for / 60.0, waited / 60.0])
	await _wait_recovered(subject)
	subject.posture.stand_for_move()
	await _h.wait_physics(roundi(Posture.PRONE_TRANSITION_SECONDS * 60) + 5)
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- BS-14 (JUG-067): sin fusil y con orden de moverse, primero lo recoge y después se levanta ----

func _check_order_unarmed(subject: Soldier) -> void:
	subject.knock_down(Vector3(0.6, 0, 0), 2.0, true)
	while subject.concussion.phase != Concussion.Phase.UNARMED and subject.concussion.holds():
		subject.suppression.value = 1.0
		subject.suppression.level = SuppressionState.Level.PINNED
		await _h.wait_physics(5)
	subject.suppression.value = 1.0
	subject.suppression.level = SuppressionState.Level.PINNED
	var target := subject.global_position + Vector3(-4, 0, 0)
	subject.move_to(target)
	await _h.wait_physics(2)
	var picking := subject.concussion.phase == Concussion.Phase.PICKUP and subject.posture.is_prone() \
		and not subject.posture.is_transitioning()
	var waited := 0
	var rose_armed := true
	while waited < 12 * 60 and subject.locomotion.is_moving:
		subject.suppression.value = 0.0
		subject.suppression.level = SuppressionState.Level.NONE
		await _h.wait_physics(5)
		waited += 5
		if subject.posture.is_transitioning() and subject.concussion.dropped_weapon:
			rose_armed = false
	var arrived := GroundMath.flat(subject.global_position - target).length() < 0.6
	check(picking and rose_armed and arrived,
		"BS-14: sin fusil y con orden de moverse, primero lo recoge tumbado (%s), se levanta con él (%s) y llega (%s)" % [
			picking, rose_armed, arrived])
	await _wait_recovered(subject)
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- BS-08: la onda no le hace atravesar una pared ----------------------------------------------

func _check_wall_push(subject: Soldier) -> void:
	_place(subject, WALL_SUBJECT, Posture.Stance.STANDING)
	await _h.wait_physics(3)
	# Desde el sur, a 4 m: le empuja contra la pared.
	var report := _lab.explosions.detonate(RGD5, WALL_SUBJECT + Vector3(0, 0, -4.0))
	var knocked := report.knockdowns.has(subject.entity_id)
	await _h.wait_physics(roundi(Concussion.PUSH_SECONDS * 60) + 6)
	var z := subject.global_position.z
	check(knocked and z < WALL_FACE_Z,
		"BS-08: empujado contra la pared de 1,3 m, se queda de su lado (z %.2f < %.2f)" % [z, WALL_FACE_Z])
	await _wait_recovered(subject)
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- BS-09: abatido en el suelo, la conmoción se cancela ----------------------------------------

func _check_incapacitated(_subject: Soldier) -> void:
	var victim := _fresh_subject()
	_place(victim, OPEN_POINT + Vector3(0, 0, 6), Posture.Stance.STANDING)
	await _h.wait_physics(3)
	victim.knock_down(Vector3(0.5, 0, 0), 4.0, false)
	await _h.wait_physics(5)
	var was_knocked := victim.concussion.is_knocked()
	_lab.damage.apply(_lab.damage.new_event("test", victim.entity_id, victim.get_center(), "test_fatal",
		FATAL_DAMAGE, _lab.clock.tick))
	await _h.wait_physics(3)
	check(was_knocked and not victim.is_capable() and not victim.concussion.is_active() and not victim.recovery.is_active(),
		"BS-09: derribado y abatido después, la conmoción y la recuperación se cancelan (%s)" % victim.health.describe())


# --- BS-10: la amputación queda en la salud y deja crítico al que seguía capaz -----------------

func _check_amputation_applied() -> void:
	var victim := _fresh_subject()
	_place(victim, OPEN_POINT + Vector3(0, 0, 9), Posture.Stance.STANDING)
	await _h.wait_physics(3)
	var zones: Array[String] = []
	victim.health.amputated.connect(func(zone: String, _origin: Vector3) -> void: zones.append(zone))
	var first := victim.health.amputate("shin_left", victim.global_position)
	var again := victim.health.amputate("shin_left", victim.global_position)
	check(first and not again and victim.health.amputations.has("shin_left") and not victim.is_capable()
		and zones.size() == 1 and zones[0] == "shin_left",
		"BS-10: sin la media pierna izquierda queda fuera de combate (%s); repetirla no hace nada" % victim.health.describe())
	await _h.wait_physics(5)
	var visual := victim.visual()
	if visual == null or not visual.is_inside_tree():
		return
	var shown := visual.amputation()
	var bone := visual._skeleton.find_bone("LegLower.L")
	# La pose con los modificadores solo se lee dentro de la actualización del esqueleto.
	var scales: Array[float] = []
	var read := func() -> void: scales.append(visual._skeleton.get_bone_global_pose(bone).basis.get_scale().x)
	visual._skeleton.skeleton_updated.connect(read)
	await _h.wait_physics(10)
	visual._skeleton.skeleton_updated.disconnect(read)
	var scale: float = scales.back() if not scales.is_empty() else 1.0
	var rag := visual.ragdoll()
	var pieces := _lab.find_children("AmputatedPiece*", "RigidBody3D", true, false)
	check(shown != null and shown.zones().has("shin_left") and scale < 0.01 and pieces.size() >= 1
		and (rag == null or not rag._bodies.has("LegLower.L")),
		"BS-11: se ve: la pantorrilla izquierda encogida (escala %.3f), %d trozo(s) en el mundo y el ragdoll sin ese cuerpo (%s)" % [
			scale, pieces.size(), "sin ragdoll" if rag == null else str(not rag._bodies.has("LegLower.L"))])


func _wait_recovered(subject: Soldier) -> void:
	var waited := 0
	while waited < roundi(RECOVERY_LIMIT_SECONDS * 60) and (subject.concussion.is_active() or subject.recovery.is_active()):
		await _h.wait_physics(10)
		waited += 10


## Un azul sin heridas y que se puede herir.
func _fresh_subject() -> Soldier:
	for unit in _blues():
		if not unit.health.invulnerable and is_equal_approx(unit.health.current, unit.health.max_health):
			return unit
	return _blues()[1]

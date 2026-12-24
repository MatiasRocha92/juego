extends TestSuite

## RTS-025 (M4-G, D128): explosión con metralla y onda en el campo de pruebas. Los rojos
## mueren al empezar y los azules que no se usan se apartan a una esquina; la IA que movería
## o cambiaría de postura al sujeto se apaga.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_frag_grenade.tres")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const A155_AIR: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155_airburst.tres")
const FATAL_DAMAGE: float = 10000.0
## Campo abierto del sur, sin coberturas a 12 m (CF-11).
const OPEN_POINT: Vector3 = Vector3(-12, 0, -50)
## Pared media de 1,3 m del oeste (CF-07): cara sur en z = −25,3.
const WALL_SUBJECT: Vector3 = Vector3(-14, 0, -25.8)
const WALL_BLAST: Vector3 = Vector3(-14, 0, -22.5)
const SAMPLES: int = 200
const PARKING: Vector3 = Vector3(30, 0, -45)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	_lab = await _h.open()
	await _prepare()
	var subject := _blues()[0]
	_check_distances(subject)
	await _check_wall(subject)
	await _check_prone(subject)
	_check_seed(subject)
	await _check_suppression(subject)
	await _check_fragment_damage(subject)
	await _check_blast(subject)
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


## [impactos medios, fracción de explosiones con ≥ 1 impacto] sobre `subject` desde `point`.
func _stats(subject: Soldier, point: Vector3, rng_seed: int) -> Array[float]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var total := 0
	var hit := 0
	for i in SAMPLES:
		var hits := _lab.explosions.simulate(GRENADE, point, rng).hits_on(subject.entity_id)
		total += hits
		hit += 1 if hits > 0 else 0
	return [float(total) / SAMPLES, float(hit) / SAMPLES] as Array[float]


# --- EX-01: la probabilidad baja con la distancia ---------------------------------------------

func _check_distances(subject: Soldier) -> void:
	var rows := PackedStringArray()
	var means: Array[float] = []
	var at3 := 0.0
	var at12 := 0.0
	for distance: float in [3.0, 6.0, 12.0]:
		var stats := _stats(subject, OPEN_POINT + Vector3(distance, 0, 0), 11)
		means.append(stats[0])
		rows.append("%.0f m: %.2f impactos, %d %%" % [distance, stats[0], roundi(stats[1] * 100.0)])
		if distance == 3.0:
			at3 = stats[1]
		elif distance == 12.0:
			at12 = stats[1]
	check(means[0] > means[1] and means[1] > means[2] and at3 >= 0.7 and at12 <= 0.35,
		"EX-01: de pie al descubierto, la metralla alcanza menos cuanto más lejos (%s)" % "; ".join(rows))


# --- EX-02: la pared tapa metralla y onda -----------------------------------------------------

func _check_wall(subject: Soldier) -> void:
	_place(subject, WALL_SUBJECT, Posture.Stance.CROUCHED)
	await _h.wait_physics(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var hits := 0
	var blasts := 0
	for i in SAMPLES:
		var report := _lab.explosions.simulate(GRENADE, WALL_BLAST, rng)
		hits += report.hits_on(subject.entity_id)
		blasts += 1 if report.blast_ids.has(subject.entity_id) else 0
	check(hits == 0 and blasts == 0,
		"EX-02: agachado tras la pared de 1,3 m, la explosión al otro lado no le alcanza (%d fragmentos, %d ondas en %d)" % [
			hits, blasts, SAMPLES])
	# JUG-262: el mismo 155 mm reventando en el suelo no le llega; con espoleta de proximidad (7 m) sí, desde arriba.
	var ground_hits := 0
	var ground_blasts := 0
	var air_hits := 0
	var air_blasts := 0
	var air_report: ExplosionService.ExplosionReport
	for i in 10:
		var on_ground := _lab.explosions.simulate(A155, WALL_BLAST, rng)
		ground_hits += on_ground.hits_on(subject.entity_id)
		ground_blasts += 1 if on_ground.blast_ids.has(subject.entity_id) else 0
		air_report = _lab.explosions.simulate(A155_AIR, WALL_BLAST, rng)
		air_hits += air_report.hits_on(subject.entity_id)
		air_blasts += 1 if air_report.blast_ids.has(subject.entity_id) else 0
	var down_share := float(air_report.ground_hits.size()) / A155_AIR.fragment_count
	check(ground_hits == 0 and ground_blasts == 0 and (air_hits > 0 or air_blasts > 0) and air_report.airburst
			and absf(air_report.origin.y - WALL_BLAST.y - A155_AIR.airburst_height_m) < 0.5 and down_share > 0.6,
		"JUG-262: tras la pared, el 155 en el suelo no le llega (%d fragmentos, %d ondas en 10); en el aire a %.0f m sí (%d fragmentos, %d ondas); %d %% de la metralla pega en el suelo" % [
			ground_hits, ground_blasts, A155_AIR.airburst_height_m, air_hits, air_blasts, roundi(down_share * 100.0)])
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- EX-03: tumbado recibe menos ---------------------------------------------------------------

func _check_prone(subject: Soldier) -> void:
	var point := OPEN_POINT + Vector3(6, 0, 0)
	var standing := _stats(subject, point, 13)
	_place(subject, OPEN_POINT, Posture.Stance.PRONE)
	await _h.wait_physics(3)
	var prone := _stats(subject, point, 13)
	check(prone[0] < standing[0],
		"EX-03: a 6 m, tumbado recibe menos metralla que de pie (%.2f / %.2f)" % [prone[0], standing[0]])
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- EX-07: misma semilla, mismo resultado -----------------------------------------------------

func _check_seed(subject: Soldier) -> void:
	var first := RandomNumberGenerator.new()
	var second := RandomNumberGenerator.new()
	first.seed = 99
	second.seed = 99
	var same := true
	for i in 20:
		var a := _lab.explosions.simulate(GRENADE, OPEN_POINT + Vector3(4, 0, 0), first)
		var b := _lab.explosions.simulate(GRENADE, OPEN_POINT + Vector3(4, 0, 0), second)
		same = same and a.fragment_hits == b.fragment_hits and a.blast_ids == b.blast_ids
	check(same, "EX-07: con la misma semilla, la misma explosión da el mismo resultado")


# --- EX-06: suprime cerca, no lejos -------------------------------------------------------------

func _check_suppression(subject: Soldier) -> void:
	var far := _blues()[1]
	_place(far, OPEN_POINT + Vector3(-22, 0, 0), Posture.Stance.STANDING)
	await _h.wait_physics(3)
	subject.suppression.value = 0.0
	far.suppression.value = 0.0
	# A 8 m del sujeto y a 30 m del otro, hacia el lado contrario: la metralla puede herir al
	# sujeto, pero lo que se mira es la presión.
	_lab.explosions.detonate(GRENADE, OPEN_POINT + Vector3(8, 0, 0))
	check(subject.suppression.value > 0.0 and far.suppression.value == 0.0,
		"EX-06: la explosión suprime a 8 m (%.2f) y no a 30 m (%.2f)" % [subject.suppression.value, far.suppression.value])
	_place(far, PARKING, Posture.Stance.STANDING)
	await _h.wait_physics(3)


# --- EX-05: la metralla real pasa por DamageService ----------------------------------------------

func _check_fragment_damage(_subject: Soldier) -> void:
	var subject := _fresh_subject()
	_place(subject, OPEN_POINT, Posture.Stance.STANDING)
	await _h.wait_physics(3)
	var before := subject.health.current
	var report: ExplosionService.ExplosionReport = null
	for i in 30:
		report = _lab.explosions.detonate(GRENADE, OPEN_POINT + Vector3(6, 0, 0))
		if report.hits_on(subject.entity_id) > 0:
			break
	var applied := 0.0
	var all_fragments := true
	for event in report.events:
		if event.target_id == subject.entity_id:
			applied += event.effective_amount
			# JUG-053 (D237): la metralla también puede dar en brazos y piernas (antes solo cuerpo o cabeza).
			all_fragments = all_fragments and event.damage_type == "fragment" and (event.hit_zone in ["body", "head"] or event.hit_zone in HealthComponent.LIMB_ZONES)
	check(report.hits_on(subject.entity_id) > 0 and all_fragments and is_equal_approx(before - subject.health.current, applied),
		"EX-05: a 6 m, %d fragmentos le alcanzan como DamageEvent «fragment»; la salud baja %.0f (eventos: %.0f)" % [
			report.hits_on(subject.entity_id), before - subject.health.current, applied])


# --- EX-04: la onda a 1 m mata; el evento no se aplica dos veces ----------------------------------

func _check_blast(_subject: Soldier) -> void:
	var subject := _fresh_subject()
	_place(subject, OPEN_POINT + Vector3(0, 0, 4), Posture.Stance.STANDING)
	await _h.wait_physics(3)
	var report := _lab.explosions.detonate(GRENADE, OPEN_POINT + Vector3(1, 0, 4))
	var blast: DamageEvent = null
	for event in report.events:
		if event.target_id == subject.entity_id and event.damage_type == "blast":
			blast = event
	var again := blast != null and _lab.damage.apply(blast)
	check(report.blast_ids.has(subject.entity_id) and subject.health.is_dead() and blast != null and not again,
		"EX-04: a 1 m al descubierto la onda le mata (%s); repetir el evento no hace nada" % subject.health.describe())


## Un azul sin heridas (los sujetos anteriores pueden estar heridos).
func _fresh_subject() -> Soldier:
	for unit in _blues():
		if is_equal_approx(unit.health.current, unit.health.max_health):
			return unit
	return _blues()[0]

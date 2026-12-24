extends TestSuite

## RTS-009 (M4-A): estados de salud, gravedad y plazos (MED-01a a MED-02e, D100). Campo de
## pruebas sin fuego ni cobertura autónomos: los daños se aplican a mano por DamageService.

## Cobertura continua (D125): radio en que se generan los sitios de cobertura para elegir uno.
const NEAR_RADIUS: float = 30.0
const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const SPEED_FRAMES: int = 60
## Plazo del crítico del perfil de bala (D109: 20 s).
const CRITICAL_TICKS: int = 20 * TICKS

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	await _open()
	_check_classification()
	_check_worsening()
	await _check_downed_deadline()
	await _h.close_lab()

	await _open()
	await _check_critical_deadline_and_pause()
	await _h.close_lab()

	await _open()
	await _check_out_of_action()
	await _h.close_lab()

	await _open()
	await _check_wounded_speed()
	await _h.close_lab()

	await _open()
	await _check_zones()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false


# --- DMG-01…06 (JUG-053, D237): zonas del impacto ---------------------------------------------

## Pedido del usuario: «un disparo a la cabeza lo matara en el acto (el ragdoll reaccionara
## dependiendo donde le pegue la bala); de 2 a 4 disparos en el pecho quedara tendido en el suelo
## (abatido); un disparo en alguna pierna lo hara mas lento […] los disparos en los brazos»
## (con sus respuestas: los miembros solo restan capacidad; brazo herido, dispara peor).
func _check_zones() -> void:
	# DMG-01: la bala en la cabeza mata en el acto; el cuerpo cae hacia donde iba la bala.
	var head := _unit("A-SOL-01")
	var hips_before := head.visual().hips_point()
	var event := _lab.damage.new_event("test", head.entity_id, head.get_head_point(), "bullet", 34.0, _lab.clock.tick)
	event.hit_zone = "head"
	event.direction = Vector3.RIGHT
	_lab.damage.apply(event)
	check(head.is_dead() and head.health.death_cause == "herida fatal" and event.severity_reason == "cabeza: herida fatal (perfil bullet)",
		"DMG-01: una bala en la cabeza (34 de daño) lo mata en el acto («%s», «%s»)" % [event.severity_reason, head.health.death_cause])
	await _h.wait_physics(60)
	# JUG-079: lo que se comprueba es hacia dónde cae (el desplazamiento en planta, sobre todo hacia
	# la bala), no cuánto: con 0,2 m como mínimo fallaba según la física (de 0,11 a 0,30 m). Al
	# desplomarse también se va de lado (dirección medida: 0,57).
	var moved := GroundMath.flat(head.visual().hips_point() - hips_before)
	var toward := moved.normalized().dot(Vector3.RIGHT) if moved.length() > 0.01 else 0.0
	check(head.visual().ragdoll() != null and moved.dot(Vector3.RIGHT) > 0.1 and toward > 0.4,
		"DMG-01: el cuerpo cae hacia donde iba la bala (%.2f m hacia ella; dirección %.2f)" % [moved.dot(Vector3.RIGHT), toward])
	# DMG-02: en el tronco, de 2 a 4 balas lo dejan sin salud (con el azar del arma).
	var shooter := _unit("A-SOL-02")
	var counts := {}
	var out_of_range := 0
	for trial in 300:
		var left := 100.0
		var shots := 0
		while left > 0.0:
			var amount := shooter.fire_control.bullet_damage("body")
			out_of_range += 0 if amount >= 26.0 and amount <= 60.0 else 1
			left -= amount
			shots += 1
		counts[shots] = int(counts.get(shots, 0)) + 1
	check(out_of_range == 0 and counts.keys().min() == 2 and counts.keys().max() == 4 and counts.has(3),
		"DMG-02: con 100 de salud, de 2 a 4 balas en el tronco (de 300 tandas: %s; fuera de 26–60: %d)" % [counts, out_of_range])
	var torso := _unit("A-SOL-03")
	var falls := 0
	while torso.is_capable() and falls < 6:
		var hit := _lab.damage.new_event("test", torso.entity_id, torso.get_center(), "bullet", shooter.fire_control.bullet_damage("body"), _lab.clock.tick)
		_lab.damage.apply(hit)
		falls += 1
	check(torso.health.state == HealthComponent.State.DOWNED and falls >= 2 and falls <= 4,
		"DMG-02: en el pecho queda abatido tras %d balas" % falls)
	# DMG-03: una pierna: más lento, sin quedar fuera de combate aunque el daño sea grande.
	var leg := _unit("A-SOL-04")
	var leg_hit := _hit(leg, 100.0, "leg_right")
	check(leg.is_capable() and is_equal_approx(leg.health.current, HealthComponent.LIMB_MIN_HEALTH)
			and leg.health.open_leg_wound() == "leg_right" and is_equal_approx(leg.health.speed_factor(), HealthComponent.LEG_SPEED_FACTOR),
		"DMG-03: en la pierna derecha: sigue capaz (salud %.0f), más lento (×%.2f) («%s»)" % [leg.health.current, leg.health.speed_factor(), leg_hit.severity_reason])
	check(leg.health.bandage("leg_right") and leg.health.open_leg_wound().is_empty()
			and leg.health.speed_factor() > HealthComponent.LEG_SPEED_FACTOR and leg.health.speed_factor() < 1.0 and leg.health.needs_dressing(),
		"DMG-03: vendada, algo menos lento (×%.2f) y todavía para el médico" % leg.health.speed_factor())
	# DMG-04: un brazo: dispara peor y recarga más lento hasta que lo venden.
	var arm := _unit("A-SOL-05")
	var spread_before := arm.fire_control.spread_degrees()
	var reload_before := arm.weapon.reload_ticks()
	_hit(arm, 34.0, "arm_left")
	check(arm.is_capable() and is_equal_approx(arm.fire_control.spread_degrees(), spread_before * HealthComponent.ARM_SPREAD_FACTOR)
			and arm.weapon.reload_ticks() == roundi(reload_before * HealthComponent.ARM_RELOAD_FACTOR)
			and is_equal_approx(arm.health.speed_factor(), HealthComponent.WOUNDED_SPEED_FACTOR),
		"DMG-04: en el brazo: dispersión %.2f° → %.2f°, recarga %d → %d ticks, anda como herido" % [spread_before,
			arm.fire_control.spread_degrees(), reload_before, arm.weapon.reload_ticks()])
	# DMG-05: la zona sale del cuerpo lógico, según la postura.
	var standing := _unit("B-SOL-01")
	var facing := standing.get_facing()
	var right := facing.cross(Vector3.UP).normalized()
	var base := standing.global_position
	var zones := [
		FireControl.hit_zone_of(standing, base + Vector3.UP * 1.68),
		FireControl.hit_zone_of(standing, base + Vector3.UP * 1.2 - facing * 0.3),
		FireControl.hit_zone_of(standing, base + Vector3.UP * 1.2 + right * 0.3),
		FireControl.hit_zone_of(standing, base + Vector3.UP * 1.2 - right * 0.3),
		FireControl.hit_zone_of(standing, base + Vector3.UP * 0.4 + right * 0.1),
		FireControl.hit_zone_of(standing, base + Vector3.UP * 0.4 - right * 0.1),
	]
	check(zones == ["head", "body", "arm_right", "arm_left", "leg_right", "leg_left"],
		"DMG-05: de pie: cabeza, pecho, brazos y piernas según dónde pega (%s)" % [zones])
	# Con la dirección del tiro: de frente, a 0,3 m del eje sobre la silueta, el brazo; desde el
	# flanco, en la superficie lateral de la cápsula, la bala atraviesa el brazo hasta el pecho.
	var chest := base + Vector3.UP * 1.2
	var aimed := [
		FireControl.hit_zone_of(standing, chest + facing * 0.3 + right * 0.3, -facing),
		FireControl.hit_zone_of(standing, chest + facing * 0.3 + right * 0.05, -facing),
		FireControl.hit_zone_of(standing, chest + right * 0.3, -right),
		FireControl.hit_zone_of(standing, chest - right * 0.3 + facing * 0.1, right),
	]
	check(aimed == ["arm_right", "body", "body", "body"],
		"DMG-05: de frente, el brazo según la silueta; desde el flanco, al pecho (%s)" % [aimed])
	# El controlador de posturas lo volvía a poner de pie en cada paso.
	_lab.postures.enabled = false
	standing.posture.request(Posture.Stance.PRONE)
	for i in 8 * TICKS:
		if standing.posture.stance == Posture.Stance.PRONE and not standing.posture.is_transitioning():
			break
		await tree.physics_frame
	var center := standing.get_center()
	var prone := [
		FireControl.hit_zone_of(standing, center - facing * 0.3 + right * 0.1 + Vector3.DOWN * 0.2),
		FireControl.hit_zone_of(standing, center + facing * 0.2 + right * 0.3 + Vector3.DOWN * 0.2),
		FireControl.hit_zone_of(standing, center + facing * 0.05 + Vector3.DOWN * 0.2),
	]
	# Con la dirección: desde los pies, en el centro, tronco (antes la superficie trasera daba
	# siempre pierna); de frente a un lado, brazo; desde el flanco hacia la cabeza, tronco.
	prone.append(FireControl.hit_zone_of(standing, center - facing * 0.9 + Vector3.DOWN * 0.2, facing))
	prone.append(FireControl.hit_zone_of(standing, center + facing * 0.6 + right * 0.3 + Vector3.DOWN * 0.2, -facing))
	prone.append(FireControl.hit_zone_of(standing, center + facing * 0.2 + right * 0.3 + Vector3.DOWN * 0.2, -right))
	check(standing.posture.stance == Posture.Stance.PRONE and prone == ["leg_right", "arm_right", "body", "body", "arm_right", "body"],
		"DMG-05: tendido: hacia los pies, piernas; delante a un lado, brazos (%s; postura %s)" % [prone, standing.posture.stance])
	# DMG-06: los miembros no bajan del mínimo aunque se acumulen; el tronco sí lo abate.
	var many := _unit("B-SOL-02")
	for zone in ["leg_left", "arm_right", "leg_left", "arm_left", "leg_right"]:
		_hit(many, 60.0, zone)
	check(many.is_capable() and is_equal_approx(many.health.current, HealthComponent.LIMB_MIN_HEALTH) and many.health.wounds.size() == 4,
		"DMG-06: cinco balas en los miembros: sigue capaz con %.0f de salud y %d heridas" % [many.health.current, many.health.wounds.size()])
	# Con 1 de salud, 10 de daño (sin los 25 de más que lo dejarían crítico).
	_hit(many, 10.0, "body")
	check(many.health.state == HealthComponent.State.DOWNED, "DMG-06: después, un impacto en el tronco lo abate")


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _hit(unit: Soldier, amount: float, zone: String = "body", damage_type: String = "bullet") -> DamageEvent:
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), damage_type, amount, _lab.clock.tick)
	event.hit_zone = zone
	_lab.damage.apply(event)
	return event


# --- MED-01a, b y d: clasificación, evento repetido y herido -----------------------------------

func _check_classification() -> void:
	var light := _unit("A-SOL-01")
	var body := _unit("A-SOL-02")
	var head := _unit("A-SOL-03")
	var fatal := _unit("A-SOL-04")
	var event := _hit(light, 34.0)
	check(light.health.state == HealthComponent.State.WOUNDED_MOBILE and light.is_capable() and event.severity_reason == "cuerpo: herido",
		"MED-01a: leve → herido, puede actuar («%s»)" % event.severity_reason)
	event = _hit(body, 120.0)
	check(body.health.state == HealthComponent.State.DOWNED and not body.is_capable() and not body.is_dead(),
		"MED-01a: incapacitante en el cuerpo → abatido («%s»)" % event.severity_reason)
	check(body.health.bleed_deadline_tick == _lab.clock.tick + 30 * TICKS and not body.health.episode_id.is_empty(),
		"MED-01a: abatido con plazo de sangrado de 30 s y episodio %s" % body.health.episode_id)
	# JUG-053 (D237): la regla «cabeza → crítico» sigue para los perfiles sin `head_is_fatal`; se
	# mide con la metralla (mismo plazo de 20 s). La bala en la cabeza ahora mata (DMG-01).
	event = _hit(head, 100.0, "head", "fragment")
	check(head.health.state == HealthComponent.State.CRITICAL and head.health.critical_deadline_tick == head.health.critical_started_tick + CRITICAL_TICKS,
		"MED-01a: metralla en la cabeza → crítico, %d ticks («%s»)" % [CRITICAL_TICKS, event.severity_reason])
	event = _hit(fatal, 100.0, "body", "test_fatal")
	check(fatal.is_dead() and fatal.health.death_cause == "herida fatal",
		"MED-01a: perfil fatal → muerto («%s»)" % event.severity_reason)
	var overkill := _hit(_unit("B-SOL-01"), 130.0)
	check(_unit("B-SOL-01").health.state == HealthComponent.State.CRITICAL,
		"MED-01a: 30 de daño sobrante en el cuerpo → crítico («%s»)" % overkill.severity_reason)
	# MED-01b: el mismo evento otra vez.
	var health_before := light.health.current
	check(not _lab.damage.apply(event) and fatal.is_dead(), "MED-01b: un evento repetido se rechaza")
	var repeat := _lab.damage.new_event("test", light.entity_id, light.get_center(), "bullet", 10.0, _lab.clock.tick)
	_lab.damage.apply(repeat)
	_lab.damage.apply(repeat)
	check(is_equal_approx(light.health.current, health_before - 10.0), "MED-01b: aplicado dos veces, quita 10 una sola vez")
	# MED-01d: el herido sigue herido.
	check(light.health.state == HealthComponent.State.WOUNDED_MOBILE, "MED-01d: un herido que recibe otro impacto leve sigue herido")


# --- MED-01c: un daño nuevo empeora sin regalar tiempo -----------------------------------------

func _check_worsening() -> void:
	var body := _unit("A-SOL-02")
	var bleed := body.health.bleed_deadline_tick
	var episode := body.health.episode_id
	var event := _hit(body, 5.0)
	check(body.health.state == HealthComponent.State.CRITICAL and body.health.critical_deadline_tick <= bleed
			and body.health.episode_id == episode,
		"MED-01c: abatido + daño → crítico en el mismo episodio, sin pasar del plazo de sangrado («%s»)" % event.severity_reason)
	var head := _unit("A-SOL-03")
	# JUG-053 (D237): en el cuerpo (antes en la cabeza, que con la bala ahora es fatal).
	_hit(head, 50.0, "body")
	check(head.health.state == HealthComponent.State.CRITICAL, "MED-01c: crítico + daño no fatal → sigue crítico")
	_hit(head, 10.0, "body", "test_fatal")
	check(head.is_dead(), "MED-01c: crítico + daño fatal → muerto")


# --- MED-02a: el abatido muere justo al vencer el sangrado -------------------------------------

func _check_downed_deadline() -> void:
	var victim := _unit("B-SOL-02")
	_hit(victim, 100.0)
	var deadline := victim.health.bleed_deadline_tick
	var dead_tick := -1
	var causes: Array[String] = []
	victim.died.connect(func(_id: String, cause: String) -> void: causes.append(cause))
	while dead_tick < 0 and _lab.clock.tick < deadline + 10:
		var before := _lab.clock.tick
		await tree.physics_frame
		if victim.is_dead():
			dead_tick = _lab.clock.tick
			check(before < deadline, "MED-02a: en el tick %d todavía no había muerto" % before)
	check(dead_tick == deadline and causes == ["se desangró"],
		"MED-02a: muere en el tick del plazo (%d, plazo %d), «%s»" % [dead_tick, deadline, ", ".join(causes)])


# --- MED-02b y c: crítico sin ayuda, y reloj parado --------------------------------------------

func _check_critical_deadline_and_pause() -> void:
	var paused := _unit("B-SOL-03")
	# JUG-053 (D237): la bala en la cabeza mata; para dejarlo crítico, 30 de daño de más en el cuerpo
	# (`critical_overkill`, la otra regla del crítico). Lo que se mide después no cambia.
	_hit(paused, 130.0, "body")
	_lab.clock.process_mode = Node.PROCESS_MODE_DISABLED
	await _h.wait_physics(TICKS * 8)
	check(paused.health.state == HealthComponent.State.CRITICAL, "MED-02c: con el reloj parado 8 s, sigue crítico")
	_lab.clock.process_mode = Node.PROCESS_MODE_INHERIT
	var victim := _unit("B-SOL-01")
	_hit(victim, 130.0, "body")
	var started := victim.health.critical_started_tick
	var dead_tick := -1
	while dead_tick < 0 and _lab.clock.tick < started + CRITICAL_TICKS + 10:
		await tree.physics_frame
		if victim.is_dead():
			dead_tick = _lab.clock.tick
	check(dead_tick == started + CRITICAL_TICKS and victim.health.death_cause == "no fue reanimado",
		"MED-02b: el crítico muere a los %d ticks (%d) («%s»)" % [CRITICAL_TICKS, dead_tick - started, victim.health.death_cause])
	check(paused.is_dead(), "MED-02c: con el reloj en marcha, el plazo vence")


# --- MED-02d: fuera de combate -----------------------------------------------------------------

func _check_out_of_action() -> void:
	var victim := _unit("A-SOL-01")
	var ids: Array[String] = [victim.entity_id]
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(victim.global_position, NEAR_RADIUS, victim.global_position):
		if _lab.cover.is_available(candidate, victim.entity_id) and (post == null
				or candidate.position.distance_to(victim.global_position) < post.position.distance_to(victim.global_position)):
			post = candidate
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post.candidate_id))
	await _h.wait_physics(5)
	check(_lab.cover.held_by(victim.entity_id) != null and victim.locomotion.is_moving, "MED-02d: va a un puesto reservado")
	var enemy := _unit("B-SOL-01")
	enemy.memory.observe(victim.entity_id, victim.global_position, _lab.clock.tick)
	_hit(victim, 100.0)
	await _h.wait_physics(2)
	check(not victim.locomotion.is_moving and not victim.has_active_order() and _lab.cover.held_by(victim.entity_id) == null,
		"MED-02d: abatido, se para y suelta su puesto")
	var move := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, victim.global_position + Vector3(3, 0, 0)))
	check(move.reason_by_actor.get(victim.entity_id, "") == "unidad abatida", "MED-02d: rechaza órdenes («%s»)" % move.reason_by_actor.get(victim.entity_id, ""))
	var enemy_ids: Array[String] = [enemy.entity_id]
	var attack := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, enemy_ids, Vector3.ZERO, victim.entity_id, "B"))
	check(attack.accepted_actor_ids.is_empty(), "MED-02d: no se le puede atacar")
	var marker := victim.find_child("HealthMarker", true, false) as MeshInstance3D
	check(marker != null and marker.visible, "MED-02d: indicador visible bajo el abatido")
	check(Hud.describe(victim).contains("abatido (sangra"), "MED-02d: la ficha dice «%s»" % Hud.describe(victim))
	# Al verlo caer, el enemigo lo borra de su memoria (D042), como al muerto.
	await _h.wait_physics(PerceptionService.SCAN_INTERVAL_TICKS * 2)
	check(not enemy.memory.has(victim.entity_id) or not enemy.memory.get_record(victim.entity_id).is_visible,
		"MED-02d: el enemigo no lo trata como amenaza visible")


# --- MED-02e: el herido va más lento -----------------------------------------------------------

func _check_wounded_speed() -> void:
	var healthy := _unit("A-SOL-01")
	var wounded := _unit("A-SOL-02")
	_hit(wounded, 34.0)
	var ids: Array[String] = [healthy.entity_id, wounded.entity_id]
	for unit: Soldier in [healthy, wounded]:
		var unit_ids: Array[String] = [unit.entity_id]
		_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, unit_ids, unit.global_position + Vector3(0, 0, -15)))
	await _h.wait_physics(20)
	var start := [healthy.global_position, wounded.global_position]
	await _h.wait_physics(SPEED_FRAMES)
	var healthy_speed := GroundMath.flat_distance(healthy.global_position, start[0]) * TICKS / SPEED_FRAMES
	var wounded_speed := GroundMath.flat_distance(wounded.global_position, start[1]) * TICKS / SPEED_FRAMES
	check(absf(wounded_speed / healthy_speed - HealthComponent.WOUNDED_SPEED_FACTOR) < 0.05,
		"MED-02e: herido a %.2f m/s, sano a %.2f m/s (× %.2f)" % [wounded_speed, healthy_speed, wounded_speed / healthy_speed])
	check(ids.size() == 2 and Hud.describe(wounded).contains("herido"), "MED-02e: la ficha dice «herido»")

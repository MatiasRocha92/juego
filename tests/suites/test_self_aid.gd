extends TestSuite

## JUG-054 (D238): el herido en una pierna se venda solo (BND-01 a BND-07). JUG-056 (D240):
## tenderse girando de costado sin saltos, la venda en la mano y en la pierna (BND-08 a BND-10). Campo de pruebas sin
## fuego ni cobertura autónomos; las heridas se aplican a mano por DamageService.
## Regla del usuario: «Si lo estan suprimiendo y no esta a cubierto o tiene una orden de
## movimiento, espera; cuando esta tranquilo o a cubierto (en este caso no importa que este
## suprimido ya que esta a cubierto) se venda. Una orden del jugador lo interrumpe.»

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const NEAR_RADIUS: float = 30.0
## Tenderse, ponerse de costado (1,2 s) y vendarse (8 s) con margen.
const BANDAGE_TIMEOUT_TICKS: int = 16 * TICKS
const MOVE_TIMEOUT_TICKS: int = 15 * TICKS
## JUG-056: lo que más puede moverse la cadera o la cabeza del modelo de un cuadro al siguiente al
## tenderse y ponerse de costado (m; 0,08 a 60 cuadros/s son 4,8 m/s): más sería un salto. Lo más
## rápido medido es la cabeza bajando en el tramo de `prone_transition` (0,060); los saltos que
## encontró esta prueba eran de 0,31 y 0,45.
const MAX_STEP: float = 0.08

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	await _open()
	await _check_both_legs()
	await _h.close_lab()

	await _open()
	await _check_suppressed_in_open()
	await _h.close_lab()

	await _open()
	await _check_suppressed_in_cover()
	await _h.close_lab()

	await _open()
	await _check_move_order()
	await _h.close_lab()

	await _open()
	await _check_order_interrupts()
	await _h.close_lab()

	await _open()
	await _check_arm()
	await _h.close_lab()

	await _open()
	await _check_from_prone()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	# En el campo los azules ven a los rojos desde el principio y, al descubierto, con un enemigo a
	# la vista no se vendan (BND-07). Para medir lo demás, nadie ve a nadie: la vista, apagada, y
	# lo que vieron en los primeros barridos, olvidado. BND-07 escribe la memoria a mano.
	_lab.perception.process_mode = Node.PROCESS_MODE_DISABLED
	for unit in _lab.units:
		for record in unit.memory.records():
			unit.memory.forget(record.entity_id)
	await _h.wait_physics(10)


# --- BND-01: tranquilo, se venda; las dos piernas ------------------------------------------------

func _check_both_legs() -> void:
	var right := _unit("A-SOL-02")
	var left := _unit("A-SOL-03")
	_hit(right, "leg_right")
	_hit(left, "leg_left")
	var clips := {}
	var wrap_started := {}
	var wrap_ticks := {}
	var activity_ok := true
	# JUG-056: fases vistas en orden, clip de cada una, el punto del clip y la venda.
	var stages := {right.entity_id: [], left.entity_id: []}
	var stage_clips := {}
	var seek_error := 0.0
	var settle_ticks := {}
	var settle_started := {}
	var rings_grow := {right.entity_id: [], left.entity_id: []}
	var roll_seen := {}
	var from_prone := {}
	var last_bones := {}
	var worst_step := 0.0
	var worst_where := ""
	for frame in BANDAGE_TIMEOUT_TICKS:
		await tree.physics_frame
		for unit: Soldier in [right, left]:
			var id := unit.entity_id
			var stage := unit.bandage_stage
			# Desde el disparo (aún de pie) hasta empezada la venda.
			if (stage == Soldier.BandageStage.NONE and not wrap_started.has(id)) or stage == Soldier.BandageStage.DOWN \
					or stage == Soldier.BandageStage.SETTLE or (stage == Soldier.BandageStage.WRAP and unit.bandage_progress < 0.05):
				var bones := _model_points(unit)
				if last_bones.has(id):
					for i in bones.size():
						var step := bones[i].distance_to(last_bones[id][i])
						if step > worst_step:
							worst_where = "%s %s stage %d progress %.3f pose %.3f clip %s" % [id, ["Hips", "Head"][i], stage, unit.bandage_progress, unit.posture.pose_progress(), unit.visual().active_animation()]
						worst_step = maxf(worst_step, step)
				last_bones[id] = bones
			if stage != Soldier.BandageStage.NONE:
				from_prone[id] = unit.bandage_from_prone
				if (stages[id] as Array).is_empty() or (stages[id] as Array).back() != stage:
					(stages[id] as Array).append(stage)
				var shown := unit.visual().active_animation()
				if shown.contains("bandage"):
					stage_clips["%s:%d" % [id, stage]] = shown
				if stage == Soldier.BandageStage.SETTLE and not settle_started.has(id):
					settle_started[id] = _lab.clock.tick
				if stage == Soldier.BandageStage.WRAP and settle_started.has(id) and not settle_ticks.has(id):
					settle_ticks[id] = _lab.clock.tick - settle_started[id]
				if stage == Soldier.BandageStage.WRAP and shown.begins_with("prone_bandage"):
					var player := unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
					seek_error = maxf(seek_error, absf(player.current_animation_position - player.current_animation_length * unit.bandage_progress))
					var bandage := unit.visual().bandage_visual()
					var zone := unit.bandaging_zone
					if (rings_grow[id] as Array).is_empty() or (rings_grow[id] as Array).back() != bandage.rings_shown(zone):
						(rings_grow[id] as Array).append(bandage.rings_shown(zone))
					roll_seen[id] = roll_seen.get(id, false) or bandage.roll_visible()
			if _lab.self_aid.seconds_left(id) >= 0.0 and not wrap_started.has(id):
				wrap_started[id] = _lab.clock.tick
			if _lab.self_aid.is_bandaging(id):
				activity_ok = activity_ok and unit.care_activity == Soldier.CareActivity.BANDAGE and unit.is_tending()
				if unit.visual().active_animation().begins_with("prone_bandage"):
					clips[id] = unit.visual().active_animation()
			elif wrap_started.has(id) and not wrap_ticks.has(id):
				wrap_ticks[id] = _lab.clock.tick - wrap_started[id]
		if wrap_ticks.size() == 2:
			break
	check(clips.get(right.entity_id, "") == "prone_bandage_right" and clips.get(left.entity_id, "") == "prone_bandage_left",
		"BND-01: tranquilos, cada uno se venda su pierna, con su clip (%s)" % [clips])
	var expected := roundi(SelfAid.BANDAGE_SECONDS * TICKS)
	check(wrap_ticks.size() == 2 and absi(int(wrap_ticks.values().min()) - expected) <= 1 and absi(int(wrap_ticks.values().max()) - expected) <= 1,
		"BND-01: ya tendidos, la venda tarda %.0f s (%s ticks)" % [SelfAid.BANDAGE_SECONDS, wrap_ticks])
	check(activity_ok, "BND-01: mientras se venda, actividad BANDAGE y el cuerpo ocupado")
	var order := [Soldier.BandageStage.DOWN, Soldier.BandageStage.SETTLE, Soldier.BandageStage.WRAP]
	check(stages[right.entity_id] == order and stages[left.entity_id] == order and not from_prone.values().has(true),
		"BND-08: de pie: tenderse, ponerse de costado y la venda, en ese orden (%s)" % [stages])
	var expected_settle := roundi(SelfAid.SETTLE_SECONDS * TICKS)
	check(settle_ticks.size() == 2 and absi(int(settle_ticks.values().min()) - expected_settle) <= 1
			and absi(int(settle_ticks.values().max()) - expected_settle) <= 1,
		"BND-08: ponerse de costado tarda %.1f s (%s ticks)" % [SelfAid.SETTLE_SECONDS, settle_ticks])
	var down_ok := true
	for unit: Soldier in [right, left]:
		var side := "right" if unit == right else "left"
		for stage in [Soldier.BandageStage.DOWN, Soldier.BandageStage.SETTLE]:
			down_ok = down_ok and stage_clips.get("%s:%d" % [unit.entity_id, stage], "") == "stand_to_bandage_" + side
	check(down_ok, "BND-08: de pie, se tiende y se pone de costado con un solo clip, el de su pierna (%s)" % [stage_clips])
	check(worst_step < MAX_STEP, "BND-08: sin saltos: de un cuadro al siguiente, la cadera y la cabeza se mueven como mucho %.3f m (límite %.2f; %s)" % [worst_step, MAX_STEP, worst_where])
	check(seek_error < 0.05, "BND-08: el clip de la venda va al punto en que va el vendaje (error %.3f s)" % seek_error)
	var grows := true
	for id: String in rings_grow:
		var seen: Array = rings_grow[id]
		grows = grows and not seen.is_empty() and seen.front() == 0 and seen.back() == BandageVisual.TURNS
		for i in range(1, seen.size()):
			grows = grows and int(seen[i]) == int(seen[i - 1]) + 1
	check(grows and roll_seen.size() == 2 and not roll_seen.values().has(false),
		"BND-10: mientras se venda, el rollo en la mano y las vueltas de una en una (%s)" % [rings_grow])
	for unit: Soldier in [right, left]:
		var zone := "leg_right" if unit == right else "leg_left"
		check(unit.health.wounds.get(zone, -1) == HealthComponent.Wound.BANDAGED and unit.bandaging_zone.is_empty()
				and not unit.is_tending() and unit.care_activity == Soldier.CareActivity.NONE
				and is_equal_approx(unit.health.speed_factor(), HealthComponent.WOUNDED_SPEED_FACTOR) and unit.health.needs_dressing(),
			"BND-01: %s: la %s vendada; anda ×%.2f (antes ×%.2f) hasta el médico" % [unit.entity_id,
				HealthComponent.ZONE_TEXT[zone], unit.health.speed_factor(), HealthComponent.LEG_SPEED_FACTOR])
	check(_lab.self_aid.finished_count == 2 and _lab.self_aid.interrupted_count == 0,
		"BND-01: dos vendajes terminados, ninguno interrumpido")
	await _h.wait_physics(5)
	var on_leg := right.visual().bandage_visual().rings_shown("leg_right") == BandageVisual.TURNS \
		and not right.visual().bandage_visual().roll_visible() and right.visual().bandage_visual().rings_shown("leg_left") == 0
	right.health.heal_wounds()
	await _h.wait_physics(5)
	check(on_leg and right.visual().bandage_visual().rings_shown("leg_right") == 0,
		"BND-10: vendada, la venda queda en la pierna (sin rollo); al tratarlo un compañero, se quita")


# --- BND-02: suprimido y al descubierto, espera ---------------------------------------------------

func _check_suppressed_in_open() -> void:
	var unit := _unit("A-SOL-02")
	_hit(unit, "leg_right")
	_check_enemy_in_sight(unit, false)
	var started_while_suppressed := false
	for frame in 4 * TICKS:
		_lab.suppression.add_pressure(unit, 0.05)
		await tree.physics_frame
		started_while_suppressed = started_while_suppressed or _lab.self_aid.is_bandaging(unit.entity_id)
	check(unit.suppression.is_suppressed() and not started_while_suppressed and not _lab.cover.is_in_cover(unit)
			and _lab.self_aid.blocker(unit) == "suprimido y sin cobertura",
		"BND-02: suprimido y sin cobertura, espera 4 s («%s»)" % _lab.self_aid.blocker(unit))
	var calm_tick := -1
	var start_tick := -1
	for frame in 12 * TICKS:
		await tree.physics_frame
		if calm_tick < 0 and not unit.suppression.is_suppressed():
			calm_tick = _lab.clock.tick
		if _lab.self_aid.is_bandaging(unit.entity_id):
			start_tick = _lab.clock.tick
			break
	check(calm_tick >= 0 and start_tick >= calm_tick and start_tick - calm_tick <= roundi(SelfAid.RECHECK_SECONDS * TICKS) + 1,
		"BND-02: al dejar de estar suprimido, se venda (tranquilo en %d, empieza en %d)" % [calm_tick, start_tick])


# --- BND-07: al descubierto con un enemigo a la vista, espera; a cubierto no --------------------

## La memoria se escribe a mano (sin fuego autónomo nadie dispara) y se mira la regla al momento.
func _check_enemy_in_sight(unit: Soldier, in_cover: bool) -> void:
	var enemy := _unit("B-SOL-01")
	unit.memory.observe(enemy.entity_id, enemy.global_position, _lab.clock.tick)
	var reason := _lab.self_aid.blocker(unit)
	if in_cover:
		check(reason.is_empty(), "BND-07: a cubierto, aunque vea un enemigo, puede vendarse («%s»)" % reason)
	else:
		check(reason == "enemigos a la vista y sin cobertura",
			"BND-07: al descubierto y con un enemigo a la vista, espera («%s»)" % reason)
	unit.memory.forget(enemy.entity_id)


# --- BND-03: suprimido pero a cubierto, se venda -------------------------------------------------

func _check_suppressed_in_cover() -> void:
	var unit := _unit("A-SOL-02")
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(unit.global_position, NEAR_RADIUS, unit.global_position):
		if post == null or candidate.position.distance_to(unit.global_position) < post.position.distance_to(unit.global_position):
			post = candidate
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post.candidate_id))
	for frame in MOVE_TIMEOUT_TICKS:
		await tree.physics_frame
		if not unit.has_active_order() and _lab.cover.is_in_cover(unit):
			break
	# Primero suprimido, después herido: así la regla se mide con la supresión ya puesta.
	for frame in TICKS:
		_lab.suppression.add_pressure(unit, 0.05)
		await tree.physics_frame
		if unit.suppression.is_suppressed():
			break
	_hit(unit, "leg_left")
	_check_enemy_in_sight(unit, true)
	var started := false
	var suppressed_at_start := false
	for frame in 3 * TICKS:
		_lab.suppression.add_pressure(unit, 0.05)
		await tree.physics_frame
		if _lab.self_aid.is_bandaging(unit.entity_id) and not started:
			started = true
			suppressed_at_start = unit.suppression.is_suppressed()
	check(_lab.cover.is_in_cover(unit) and started and suppressed_at_start,
		"BND-03: a cubierto, aunque esté suprimido, se venda (a cubierto: %s, empezó: %s, suprimido: %s)" % [
			_lab.cover.is_in_cover(unit), started, suppressed_at_start])


# --- BND-04: con una orden de moverse, espera a llegar --------------------------------------------

func _check_move_order() -> void:
	var unit := _unit("A-SOL-02")
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, unit.global_position + Vector3(0, 0, 8)))
	await _h.wait_physics(10)
	_hit(unit, "leg_right")
	var started_moving := false
	var arrived_tick := -1
	var start_tick := -1
	for frame in MOVE_TIMEOUT_TICKS:
		await tree.physics_frame
		var busy := unit.locomotion.is_moving or unit.locomotion.is_braking()
		started_moving = started_moving or (busy and _lab.self_aid.is_bandaging(unit.entity_id))
		if arrived_tick < 0 and not busy:
			arrived_tick = _lab.clock.tick
		if _lab.self_aid.is_bandaging(unit.entity_id):
			start_tick = _lab.clock.tick
			break
	check(not started_moving and arrived_tick >= 0 and start_tick >= arrived_tick,
		"BND-04: con la orden de moverse no se venda; al llegar, sí (llegó en %d, empezó en %d)" % [arrived_tick, start_tick])


# --- BND-05: una orden del jugador lo interrumpe -------------------------------------------------

func _check_order_interrupts() -> void:
	var unit := _unit("A-SOL-02")
	_hit(unit, "leg_right")
	for frame in BANDAGE_TIMEOUT_TICKS:
		await tree.physics_frame
		if _lab.self_aid.seconds_left(unit.entity_id) >= 0.0:
			break
	await _h.wait_physics(2 * TICKS)
	var ids: Array[String] = [unit.entity_id]
	var stance := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, CommandInput.ISSUER_ID, unit.faction_id, ids)
	stance.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(stance)
	await _h.wait_physics(2)
	check(_lab.self_aid.is_bandaging(unit.entity_id), "BND-05: cambiar la postura de fuego no lo interrumpe")
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, unit.global_position + Vector3(4, 0, 0)))
	await _h.wait_physics(2)
	check(not _lab.self_aid.is_bandaging(unit.entity_id) and unit.health.open_leg_wound() == "leg_right"
			and unit.bandaging_zone.is_empty() and _lab.self_aid.interrupted_count == 1,
		"BND-05: una orden de moverse lo interrumpe y la herida sigue abierta")
	var moved := false
	var restarted := false
	for frame in MOVE_TIMEOUT_TICKS + BANDAGE_TIMEOUT_TICKS:
		await tree.physics_frame
		moved = moved or unit.locomotion.is_moving
		restarted = restarted or (moved and _lab.self_aid.is_bandaging(unit.entity_id))
		if restarted and not _lab.self_aid.is_bandaging(unit.entity_id):
			break
	check(moved and restarted and unit.health.wounds.get("leg_right", -1) == HealthComponent.Wound.BANDAGED,
		"BND-05: cumple la orden y al llegar vuelve a empezar hasta vendarse (se movió: %s, volvió: %s)" % [moved, restarted])


# --- BND-06: un brazo no se lo venda solo ---------------------------------------------------------

func _check_arm() -> void:
	var unit := _unit("A-SOL-02")
	_hit(unit, "arm_left")
	var started := false
	for frame in 4 * TICKS:
		await tree.physics_frame
		started = started or _lab.self_aid.is_bandaging(unit.entity_id)
	check(not started and unit.health.has_open_arm_wound() and _lab.self_aid.blocker(unit) == "sin herida abierta en una pierna",
		"BND-06: con un brazo herido no se venda solo (lo hará un compañero)")


# --- BND-09: ya tendido, se pone de costado desde el tendido -------------------------------------

func _check_from_prone() -> void:
	var unit := _unit("A-SOL-02")
	unit.posture.get_down()
	for frame in 4 * TICKS:
		await tree.physics_frame
		if unit.posture.is_prone() and not unit.posture.is_transitioning():
			break
	_hit(unit, "leg_left")
	var stages: Array = []
	var settle_clip := ""
	for frame in 4 * TICKS:
		await tree.physics_frame
		if unit.bandage_stage != Soldier.BandageStage.NONE and (stages.is_empty() or stages.back() != unit.bandage_stage):
			stages.append(unit.bandage_stage)
		if unit.bandage_stage == Soldier.BandageStage.SETTLE and unit.visual().active_animation().contains("bandage"):
			settle_clip = unit.visual().active_animation()
		if unit.bandage_stage == Soldier.BandageStage.WRAP:
			break
	check(unit.bandage_from_prone and stages.back() == Soldier.BandageStage.WRAP and settle_clip == "prone_to_bandage_left",
		"BND-09: ya tendido, se pone de costado desde el tendido («%s», fases %s)" % [settle_clip, stages])


## Cadera y cabeza del modelo, en el mundo (la presentación).
func _model_points(unit: Soldier) -> Array[Vector3]:
	var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var points: Array[Vector3] = []
	for bone_name in ["Hips", "Head"]:
		points.append(skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin)
	return points


func _hit(unit: Soldier, zone: String) -> void:
	var event := _lab.damage.new_event("test", unit.entity_id, unit.get_center(), "bullet", 34.0, _lab.clock.tick)
	event.hit_zone = zone
	_lab.damage.apply(event)


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier

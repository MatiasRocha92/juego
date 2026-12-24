extends TestSuite

## F6-6 (D278): retirada y rendición del quebrado. Laboratorio de cobertura sin IA autónoma de
## cobertura ni fuego; B-SOL-03, invulnerable y con alto el fuego, es el enemigo que A-SOL-01 ve.
## Se le quiebra la moral matando a sus tres compañeros a su lado.
## - SU-01: en campo abierto con paredes cerca, se retira corriendo a un sitio con poco peligro
##   conocido (< 0,5) y no se rinde.
## - SU-02: lejos de toda cobertura, solo y con el enemigo a 12 m, no hay adónde ir: se rinde (se
##   para y baja el arma).
## - SU-03: rendido, no acepta órdenes, el enemigo no puede atacarle y nadie le dispara por su cuenta.
## - SU-04: con una orden del jugador en curso, el quebrado la cumple (no se retira por su cuenta).

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const THREAT_ID: String = "B-SOL-03"
## Frente a las paredes del sur (z = -16), a la vista de B-SOL-03, que se pone al norte.
const NEAR_COVER: Vector3 = Vector3(0, 0, -6)
const NEAR_COVER_ENEMY: Vector3 = Vector3(0, 0, 14)
## Lejos de todo (las paredes, a más de 30 m).
const OPEN_FIELD: Vector3 = Vector3(-28, 0, 10)
const OPEN_FIELD_ENEMY: Vector3 = Vector3(-28, 0, 22)
const RETREAT_SECONDS: float = 15.0

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	var a := await _case(NEAR_COVER, NEAR_COVER_ENEMY, false)
	check(a["broken"] and a["retreats"] >= 1 and a["danger_after"] < 0.5 and not a["surrendered"],
		"SU-01: quebrado junto a cobertura se retira (%d) a peligro %.2f (antes %.2f) sin rendirse (%s)" % [a["retreats"], a["danger_after"],
			a["danger_before"], a["surrendered"]])
	var b := await _case(OPEN_FIELD, OPEN_FIELD_ENEMY, false)
	check(b["broken"] and b["surrendered"] and b["hold_fire"] and not b["moving"],
		"SU-02: quebrado en campo abierto con el enemigo a 12 m se rinde (%s), quieto (%s) y sin disparar (%s)" % [b["surrendered"],
			not b["moving"], b["hold_fire"]])
	check(b["order_rejected"] and b["attack_rejected"] and b["auto_targeted"] == 0,
		"SU-03: rendido, rechaza órdenes (%s), no se le puede atacar (%s) y nadie le ataca solo (%d)" % [b["order_rejected"],
			b["attack_rejected"], b["auto_targeted"]])
	var c := await _case(NEAR_COVER, NEAR_COVER_ENEMY, true)
	check(c["broken"] and c["retreats"] == 0 and not c["surrendered"],
		"SU-04: con orden del jugador no se retira por su cuenta (%d) ni se rinde (%s)" % [c["retreats"], c["surrendered"]])
	await _h.dispose()


func _case(spot: Vector3, enemy_spot: Vector3, player_order: bool) -> Dictionary:
	var lab := await _h.open()
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	var threat := lab.registry.get_entity(THREAT_ID) as Soldier
	for unit in lab.hostile_units:
		unit.health.invulnerable = true
		unit.fire_stance = Soldier.FireStance.HOLD_FIRE
		if unit != threat:
			unit.global_position = Vector3(30, 0, 50)
	threat.global_position = enemy_spot
	threat.face(spot - enemy_spot)
	var me := lab.player_units[0]
	me.global_position = spot
	me.face(enemy_spot - spot)
	me.fire_stance = Soldier.FireStance.HOLD_FIRE
	var victims: Array[Soldier] = [lab.player_units[1], lab.player_units[2], lab.player_units[3]]
	for victim in victims:
		victim.global_position = spot + Vector3(-1.5, 0, -1)
	await _h.wait_physics(60)
	if player_order:
		var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
			[me.entity_id] as Array[String], spot + Vector3(30, 0, 0))
		lab.dispatcher.submit(command)
	var space := me.get_world_3d().direct_space_state
	var danger_before := lab.threat_map.danger(me, me.global_position)
	var auto_targeted := {"count": 0}
	lab.dispatcher.command_resolved.connect(func(done: CommandResult) -> void:
		if done.kind == "ATTACK" and done.issuer_id == Command.AUTONOMOUS_ISSUER_ID and not done.accepted_actor_ids.is_empty() \
				and me.surrendered:
			auto_targeted["count"] += 1)
	for victim in victims:
		lab.damage.apply(lab.damage.new_event("test", victim.entity_id, victim.get_center(), "test_fatal", victim.health.max_health, lab.clock.tick))
		await _h.wait_physics(2)
	var broken := lab.morale.state_of(me) == MoraleService.State.BROKEN
	threat.fire_stance = Soldier.FireStance.FIRE_AT_WILL
	await _h.wait_physics(roundi(RETREAT_SECONDS * SimulationClock.TICKS_PER_SECOND))
	var result := {"broken": broken, "retreats": lab.break_response.retreat_count, "surrendered": me.surrendered,
		"danger_before": danger_before, "danger_after": lab.threat_map.danger_from(me.memory.strongest(ThreatMap.MAX_THREATS), space, me.global_position),
		"hold_fire": me.fire_stance == Soldier.FireStance.HOLD_FIRE, "moving": me.locomotion.is_moving,
		"auto_targeted": auto_targeted["count"], "order_rejected": false, "attack_rejected": false}
	if me.surrendered:
		var order := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
			[me.entity_id] as Array[String], spot + Vector3(5, 0, 0))
		result["order_rejected"] = lab.dispatcher.submit(order).accepted_actor_ids.is_empty()
		var attack := lab.dispatcher.create_command(Command.Kind.ATTACK, CommandInput.ISSUER_ID, LabCover.HOSTILE_FACTION_ID,
			[threat.entity_id] as Array[String], me.global_position, me.entity_id)
		result["attack_rejected"] = lab.dispatcher.submit(attack).accepted_actor_ids.is_empty()
	await _h.close_lab()
	return result

extends TestSuite

## ART-007 (D114): el rescatista se cuelga el fusil a la espalda antes de tratar (`sling`) y,
## al terminar, se lo descuelga (`sling` al revés) antes de poder moverse o disparar. El fusil
## recorre el camino sin saltos. Campo de pruebas sin fuego ni cobertura autónomos.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND

var _h: LabHarness
var _lab: Lab


func _init() -> void:
	# Miden la animación cuadro a cuadro (D194).
	full_rate_animation = true


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	await _check_sling_round_trip()
	await _h.close_lab()
	await _h.dispose()


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _check_sling_round_trip() -> void:
	var rescuer := _unit("A-SOL-01")
	var victim := _unit("A-SOL-02")
	rescuer.global_position = victim.global_position + Vector3(1.0, 0.0, 0.0)
	await _h.wait_physics(10)
	var event := _lab.damage.new_event("test", victim.entity_id, victim.get_center(), "bullet", 100.0, _lab.clock.tick)
	event.hit_zone = "body"
	_lab.damage.apply(event)
	var ids: Array[String] = [rescuer.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, ids, victim.global_position, victim.entity_id,
		rescuer.faction_id))
	check(result.accepted_actor_ids == ids, "SLG-01: TREAT aceptado (%s)" % [result.reason_by_actor])
	var visual := rescuer.visual()
	var player := visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var prop := visual.weapon_prop()
	var order: Array[String] = []
	var steps := RifleSteps.new()
	var slung_ticks := 0
	var shots: Array[int] = []
	rescuer.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots.append(_lab.clock.tick))
	var ready_start := -1
	var ready_end := -1
	var held_while_readying := true
	var backwards_while_readying := true
	for i in 16 * TICKS:
		await tree.physics_frame
		var current := String(player.current_animation)
		if order.is_empty() or order.back() != current:
			order.append(current)
		steps.add(rescuer, prop, "%s@%.2f %s %s" % [current, player.current_animation_position, WeaponProp.State.keys()[prop.state], rescuer.care_activity])
		if rescuer.weapon_slung:
			slung_ticks += 1
		if rescuer.is_readying_weapon():
			if ready_start < 0:
				ready_start = _lab.clock.tick
			ready_end = _lab.clock.tick
			held_while_readying = held_while_readying and rescuer.locomotion.held
			backwards_while_readying = backwards_while_readying and current == "sling" and player.get_playing_speed() < 0.0
		elif ready_start >= 0 and not visual.is_sling_shown():
			break
	var sling_at := order.find("sling")
	var treat_at := order.find("treat")
	check(sling_at >= 0 and treat_at > sling_at, "SLG-01: se cuelga el fusil (`sling`) antes de tratar %s" % [order])
	check(order.rfind("sling") > treat_at, "SLG-02: al terminar se lo descuelga %s" % [order])
	check(slung_ticks > 0 and not rescuer.weapon_slung, "SLG-02: lo llevó a la espalda %d ticks y ya no" % slung_ticks)
	var readying := ready_end - ready_start + 1
	var expected := roundi(Soldier.UNSLING_SECONDS * TICKS)
	check(ready_start >= 0 and absi(readying - expected) <= 2 and held_while_readying and backwards_while_readying,
		"SLG-02: lo descuelga en %d ticks (esperado %d), quieto (%s) y con `sling` al revés (%s)" % [readying, expected,
			held_while_readying, backwards_while_readying])
	check(prop.is_held() and not visual.is_sling_shown() and shots.is_empty(), "SLG-02: vuelve a tenerlo en las manos")
	check(steps.max_step < RifleSteps.JUMP_DISTANCE and steps.max_turn < RifleSteps.JUMP_DEGREES,
		"SLG-03: el fusil va y vuelve de la espalda sin saltos (máx. %.3f m y %.1f° por fotograma en %d; peor: %s)" % [
			steps.max_step, steps.max_turn, steps.frames, steps.worst])
	for jump in steps.jumps:
		print("  [SLG-03] %s" % jump)

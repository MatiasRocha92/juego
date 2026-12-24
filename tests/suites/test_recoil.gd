extends TestSuite

## JUG-018 (D193): retroceso y recuperación por arma. Laboratorio de posturas, campo abierto del
## este, con los servicios autónomos apagados:
## - RCL-01: de pie, fuego continuo a la cadencia del arma: crece hasta el tope;
## - RCL-02: al dejar de disparar vuelve a ×1 con el reloj de simulación;
## - RCL-03: agachado acumula menos y tendido casi nada;
## - RCL-04: en pausa no se recupera;
## - RCL-05: en un ataque real de cerca, la dispersión de FireControl lo incluye;
## - RCL-06: de lejos (32 m), fuego controlado: espera a que baje el retroceso.

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const START: Vector3 = Vector3(14, 0, -22)
const BURST: int = 30

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB)
	await _open()
	await _check_standing_and_recovery()
	await _check_postures()
	await _check_pause()
	await _h.close_lab()
	await _open()
	await _check_real_attack()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek,
			_lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)


func _soldier(offset: float) -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, START + Vector3(offset, 0, 0), Vector3.BACK)
	await _h.wait_physics(10)
	return unit


## Dispara `shots` veces a la cadencia del arma (sin balas: solo el gasto del disparo) y
## devuelve el retroceso tras cada uno.
func _burst(unit: Soldier, shots: int) -> Array[float]:
	var values: Array[float] = []
	for i in shots:
		unit.weapon.rounds_in_magazine = unit.weapon.definition.magazine_size
		unit.weapon.consume_shot()
		values.append(unit.weapon.recoil())
		await _h.wait_physics(unit.weapon.definition.shot_interval_ticks())
	return values


func _settle_posture(unit: Soldier, stance: Posture.Stance) -> void:
	unit.posture.request(stance)
	var frames := 0
	while (unit.posture.stance != stance or unit.posture.is_transitioning()) and frames < 300:
		await tree.physics_frame
		frames += 1


# --- RCL-01 y RCL-02 -----------------------------------------------------------------------------

func _check_standing_and_recovery() -> void:
	var unit := await _soldier(0.0)
	var definition := unit.weapon.definition
	check(unit.weapon.recoil() == 0.0 and unit.weapon.recoil_spread_factor() == 1.0, "RCL-01: sin disparar, sin retroceso")
	var values := await _burst(unit, BURST)
	var rising := true
	for i in range(1, values.size()):
		rising = rising and values[i] >= values[i - 1] - 0.001
	var first_at_max := values.find(definition.recoil_max)
	check(rising, "RCL-01: de pie crece disparo a disparo (%s)" % [values.slice(0, 8)])
	check(first_at_max >= 0 and first_at_max <= 9 and values[-1] == definition.recoil_max,
		"RCL-01: llega al tope ×%.1f en el disparo %d y se queda" % [1.0 + definition.recoil_max, first_at_max + 1])
	var frames := 0
	while unit.weapon.recoil() > 0.0 and frames < 200:
		await tree.physics_frame
		frames += 1
	check(frames <= 90 and unit.weapon.recoil_spread_factor() == 1.0,
		"RCL-02: sin disparar vuelve a ×1 en %.2f s (≤ 1,5)" % (frames / 60.0))


# --- RCL-03 --------------------------------------------------------------------------------------

func _check_postures() -> void:
	var standing := await _soldier(-3.0)
	var crouched := await _soldier(-6.0)
	var prone := await _soldier(-9.0)
	await _settle_posture(crouched, Posture.Stance.CROUCHED)
	await _settle_posture(prone, Posture.Stance.PRONE)
	var shots := 10
	var results: Array = []
	for unit: Soldier in [standing, crouched, prone]:
		var values := await _burst(unit, shots)
		results.append(values[-1])
	check(crouched.posture.stance == Posture.Stance.CROUCHED and prone.posture.stance == Posture.Stance.PRONE,
		"RCL-03: posturas tomadas")
	check(results[1] < results[0], "RCL-03: agachado acumula menos (%.2f) que de pie (%.2f) tras %d disparos" % [
		results[1], results[0], shots])
	check(1.0 + results[2] <= 1.15, "RCL-03: tendido no pasa de ×1,15 (×%.2f)" % (1.0 + results[2]))


# --- RCL-04 --------------------------------------------------------------------------------------

func _check_pause() -> void:
	var unit := await _soldier(3.0)
	await _burst(unit, 5)
	var held := unit.weapon.recoil()
	var at_tick := _lab.clock.tick
	tree.paused = true
	for frame in 60:
		await tree.process_frame
	check(_lab.clock.tick == at_tick and unit.weapon.recoil() == held and held > 0.0,
		"RCL-04: en pausa no se recupera (%.2f)" % held)
	tree.paused = false
	await _h.wait_physics(15)
	check(unit.weapon.recoil() < held, "RCL-04: al reanudar sigue recuperando")


# --- RCL-05 --------------------------------------------------------------------------------------

func _check_real_attack() -> void:
	# Cerca (15 m): a la cadencia del arma, el retroceso sube hasta casi el tope.
	var near := await _attack_from(15.0, "RCL-05")
	var unit: Soldier = near["unit"]
	var factor := unit.weapon.recoil_spread_factor()
	check(near["shots"] >= 10 and factor > 1.0 + unit.weapon.definition.recoil_max * 0.9,
		"RCL-05: a 15 m, tras %d disparos reales, retroceso ×%.2f" % [near["shots"], factor])
	check(is_equal_approx(unit.fire_control.spread_degrees(), near["base"] * factor),
		"RCL-05: la dispersión lo incluye (%.2f° → %.2f°)" % [near["base"], unit.fire_control.spread_degrees()])
	check(Hud.describe(unit).contains("retroceso"), "RCL-05: el HUD lo dice")
	unit.stop()
	# Lejos (40 m): fuego controlado, cada disparo sale con el retroceso bajo.
	var far := await _attack_from(32.0, "RCL-06")
	var limit := FireControl.CONTROLLED_FIRE_RECOIL
	check(far["shots"] >= 10 and far["worst"] <= limit + 0.001,
		"RCL-06: a 32 m ningún disparo sale con retroceso > %.2f (peor %.2f, %d disparos)" % [limit, far["worst"], far["shots"]])
	check(far["shots"] >= 10 and far["seconds"] > near["seconds"] * 1.1,
		"RCL-06: tira más despacio que de cerca (%.2f s frente a %.2f s para 10 disparos)" % [far["seconds"], near["seconds"]])
	(far["unit"] as Soldier).stop()


## Ataca a un rojo invulnerable a `distance` m hasta 10 disparos. Devuelve el soldado, la
## dispersión antes de empezar, los disparos, el tiempo desde el primero y el mayor retroceso
## con el que salió un disparo.
func _attack_from(distance: float, label: String) -> Dictionary:
	var lane := Vector3(-4.0 if label == "RCL-06" else 0.0, 0, 0)
	var enemy := _lab.spawn_soldier("B", START + lane + Vector3(0, 0, distance), Vector3.FORWARD)
	enemy.health.invulnerable = true
	var unit := await _soldier(lane.x)
	var base := unit.fire_control.spread_degrees()
	var shots: Array[int] = [0]
	var first_tick: Array[int] = [-1]
	var worst: Array[float] = [0.0]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		shots[0] += 1
		if first_tick[0] < 0:
			first_tick[0] = _lab.clock.tick
		# La señal sale ya gastado el disparo: lo que había antes es lo de ahora menos lo que
		# sumó (de pie y lejos del tope).
		worst[0] = maxf(worst[0], unit.weapon.recoil() - unit.weapon.definition.recoil_per_shot))
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, [unit.entity_id] as Array[String],
		enemy.global_position, enemy.entity_id))
	check(result.accepted_actor_ids == [unit.entity_id], "%s: orden de atacar aceptada (%s)" % [label, result.reason_by_actor])
	var frames := 0
	while shots[0] < 10 and frames < 60 * 15:
		await tree.physics_frame
		frames += 1
	return {"unit": unit, "base": base, "shots": shots[0], "worst": worst[0],
		"seconds": float(_lab.clock.tick - first_tick[0]) / SimulationClock.TICKS_PER_SECOND}

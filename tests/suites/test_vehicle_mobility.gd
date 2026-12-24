extends TestSuite

## JUG-253: el daño se nota al manejar y panel de daño. Motor dañado: mitad de potencia y falla a ratos al acelerar.
## Transmisión dañada: sin marcha alta, acelera y dobla peor. Ruedas rotas: tira hacia su lado y, con muchas, gasta la
## cinta. La IA sigue llegando con daño. El panel muestra piezas, movilidad y ocupantes. La puntería no cambia por daño
## de piezas (decisión del usuario).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const LOG_PATH: String = "res://logs/jug253/medidas_test_vehicle_mobility.txt"

var _log: PackedStringArray = []


func run() -> void:
	await _test_engine_sputter()
	await _test_transmission()
	await _test_wheel_pull()
	await _test_wheel_wear()
	await _test_broken_track()
	await _test_driver_with_damage()
	await _test_panel()
	await _test_aim_untouched()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs/jug253"))
	var file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_log) + "\n")


# --- Ayudas --------------------------------------------------------------------------------

func _open_lab(occupants: int = 0) -> VehicleLab:
	var lab: VehicleLab = (load(LAB_SCENE) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	lab.crew_size = occupants
	tree.root.add_child(lab)
	await _frames(2)
	return lab


func _close(node: Node) -> void:
	node.queue_free()
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func _note(text: String) -> void:
	_log.append(text)


## Deja la pieza `id` dañada (salud al 40 %) o destruida.
func _break(model: VehicleDamageModel, id: String, destroy: bool) -> void:
	var max_h := float(model.max_health[id])
	model._damage_component_raw(id, max_h * 10.0 if destroy else max_h * 0.6)


func _wheels(v: TrackedVehicle, track: int) -> Array[int]:
	var out: Array[int] = []
	for i in v.road_wheels.size():
		if v.road_track[i] == track:
			out.append(i)
	return out


## Mide un manejo de `frames` cuadros: velocidad a los 3 s, máxima, y giro.
func _drive(v: TrackedVehicle, throttle: float, steer: float, frames: int) -> Dictionary:
	var at3 := 0.0
	var top := 0.0
	var yaw0 := v.global_rotation.y
	var start := v.global_position
	var right0 := v.global_transform.basis.x.normalized()
	var max_yaw := 0.0
	v.set_drive(throttle, steer)
	for f in frames:
		await tree.physics_frame
		var speed := absf(v.forward_speed())
		top = maxf(top, speed)
		if f == 180:
			at3 = speed
		max_yaw = maxf(max_yaw, absf(v.yaw_rate()))
	v.set_drive(0.0, 0.0)
	var moved := v.global_position - start
	return {"at3": at3, "top": top, "yaw": max_yaw, "lateral": moved.dot(right0), "distance": Vector2(moved.x, moved.z).length(),
		"turned": rad_to_deg(wrapf(v.global_rotation.y - yaw0, -PI, PI))}


# --- Pruebas -------------------------------------------------------------------------------

func _test_engine_sputter() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	var model := v.damage_model
	await _frames(30)
	model.reseed(7)
	_break(model, "engine", false)
	check(model.part_state("engine") == VehicleDamageModel.PartState.DAMAGED, "motor dañado")
	# Quieto y sin acelerar: no falla.
	await _frames(600)
	check(model.sputter_count == 0, "sin acelerar no falla (%d fallas en 10 s)" % model.sputter_count)
	check(is_equal_approx(v.engine_factor, VehicleDamageModel.ENGINE_DAMAGED_POWER), "mitad de potencia (%.2f)" % v.engine_factor)
	# Acelerando falla y vuelve.
	var low := 1.0
	var low_frames := 0
	var recovered := false
	v.set_drive(0.7, 0.0)
	for f in 900:
		await tree.physics_frame
		if v.engine_factor <= VehicleDamageModel.SPUTTER_POWER + 0.001:
			low_frames += 1
		elif low_frames > 0 and is_equal_approx(v.engine_factor, VehicleDamageModel.ENGINE_DAMAGED_POWER):
			recovered = true
		low = minf(low, v.engine_factor)
	v.set_drive(0.0, 0.0)
	_note("motor dañado, 15 s acelerando: %d fallas, %.1f s fallando, potencia mínima %.2f" % [model.sputter_count, low_frames / 60.0, low])
	check(model.sputter_count >= 1 and model.sputter_count <= 4, "acelerando falla a ratos: %d veces en 15 s" % model.sputter_count)
	check(recovered, "después de fallar vuelve a la mitad de potencia")
	check(low_frames / 60.0 <= model.sputter_count * VehicleDamageModel.SPUTTER_LENGTH.y + 0.1,
		"cada falla es corta (%.1f s en total)" % (low_frames / 60.0))
	check(model.mobility_lines().size() > 0 and String(model.mobility_lines()[0][0]).begins_with("motor dañado"), "el panel lo dice")
	model.dev_restore()
	await _frames(2)
	check(v.engine_factor == 1.0 and model.sputter_count >= 1 and not model.engine_sputtering(), "arreglado: potencia entera")
	await _close(lab)


func _test_transmission() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	var model := v.damage_model
	await _frames(30)
	var healthy := await _drive(v, 1.0, 0.0, 300)
	await _frames(240)
	var healthy_pivot := await _drive(v, 0.0, 1.0, 120)
	await _frames(120)
	await _close(lab)
	lab = await _open_lab()
	v = lab.vehicle
	model = v.damage_model
	await _frames(30)
	_break(model, "transmission", false)
	var hurt := await _drive(v, 1.0, 0.0, 300)
	await _frames(240)
	var hurt_pivot := await _drive(v, 0.0, 1.0, 120)
	_note("transmisión sana: %.1f m/s a los 3 s, tope %.1f, giro en el lugar %.0f°/s · dañada: %.1f, %.1f, %.0f°/s" % [
		healthy["at3"], healthy["top"], rad_to_deg(healthy_pivot["yaw"]), hurt["at3"], hurt["top"], rad_to_deg(hurt_pivot["yaw"])])
	check(hurt["at3"] < healthy["at3"] * 0.8, "dañada acelera menos: %.1f contra %.1f m/s a los 3 s" % [hurt["at3"], healthy["at3"]])
	check(hurt["top"] <= v.definition.max_speed_mps(v.state.on_road) * VehicleDamageModel.TRANSMISSION_SPEED + 0.3,
		"sin marcha alta: tope %.1f m/s" % hurt["top"])
	check(hurt_pivot["yaw"] < healthy_pivot["yaw"] * 0.85 and hurt_pivot["yaw"] > healthy_pivot["yaw"] * 0.3, "dobla peor, pero dobla: %.0f contra %.0f °/s" % [rad_to_deg(hurt_pivot["yaw"]), rad_to_deg(healthy_pivot["yaw"])])
	check(is_equal_approx(v.steer_factor, VehicleDamageModel.TRANSMISSION_STEER) and is_equal_approx(v.accel_factor, VehicleDamageModel.TRANSMISSION_ACCEL),
		"factores en el vehículo")
	await _close(lab)


func _test_wheel_pull() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var healthy := await _drive(v, 0.8, 0.0, 420)
	await _close(lab)
	lab = await _open_lab()
	v = lab.vehicle
	var model := v.damage_model
	await _frames(30)
	var left := _wheels(v, 0)
	for i in left.slice(1, 3):
		model._damage_component_raw("wheel_%d" % i, 1.0e6)
	await _frames(2)
	check(model.broken_wheels(0) == 2 and v.track_drag[0] > 0.0 and v.track_drag[1] == 0.0, "dos ruedas izq. rotas: la oruga izq. roza")
	var hurt := await _drive(v, 0.8, 0.0, 420)
	_note("derecho 7 s: sano giró %.1f° (lateral %.2f m) · 2 ruedas izq. rotas giró %.1f° (lateral %.2f m)" % [
		healthy["turned"], healthy["lateral"], hurt["turned"], hurt["lateral"]])
	check(absf(healthy["turned"]) < 2.0, "sano va derecho (%.1f°)" % healthy["turned"])
	# Frente −Z: girar a la izquierda sube el ángulo Y; el corrimiento lateral va hacia −X del vehículo.
	check(hurt["turned"] > 3.0 and hurt["lateral"] < -0.3, "con ruedas rotas a la izq. tira hacia la izquierda (%.1f°, %.2f m)" % [hurt["turned"], hurt["lateral"]])
	check(String(model.mobility_lines()[0][0]).contains("tira hacia la izquierda"), "el panel lo dice (%s)" % model.mobility_lines()[0][0])
	await _close(lab)


func _test_wheel_wear() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	var model := v.damage_model
	await _frames(30)
	var left := _wheels(v, 0)
	for i in left.slice(0, 2):
		model._damage_component_raw("wheel_%d" % i, 1.0e6)
	var two := await _drive(v, 0.5, 0.0, 300)
	check(is_equal_approx(v.state.track_integrity[0], v.definition.track_integrity),
		"con dos ruedas rotas la cinta no se gasta (%.1f m andados)" % two["distance"])
	for i in left.slice(2, 4):
		model._damage_component_raw("wheel_%d" % i, 1.0e6)
	await _frames(60)
	var before := v.state.track_integrity[0]
	var four := await _drive(v, 0.5, 0.0, 300)
	var lost: float = before - v.state.track_integrity[0]
	var expected: float = VehicleDamageModel.WHEEL_WEAR_PER_M * 2.0 * float(four["distance"])
	_note("cuatro ruedas izq. rotas: %.1f m andados, cinta −%.1f (esperado ≈ %.1f)" % [four["distance"], lost, expected])
	check(lost > expected * 0.6 and lost < expected * 1.5, "con cuatro rotas se gasta al andar: −%.1f en %.1f m" % [lost, four["distance"]])
	var guard := 0
	v.set_drive(0.5, 0.0)
	while not v.is_track_broken(0) and guard < 3600:
		await tree.physics_frame
		guard += 1
	v.set_drive(0.0, 0.0)
	check(v.is_track_broken(0), "si sigue andando la oruga termina cortándose (%.1f s más)" % (guard / 60.0))
	await _close(lab)


func _test_driver_with_damage() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	var model := v.damage_model
	await _frames(30)
	_break(model, "transmission", false)
	var right := _wheels(v, 1)
	for i in right.slice(1, 3):
		model._damage_component_raw("wheel_%d" % i, 1.0e6)
	var start := v.global_position
	var goal := start + Vector3(25.0, 0.0, -30.0)
	lab.drivers[v].move_to(goal)
	var frames := 0
	var arrived := false
	while frames < 60 * 40:
		await tree.physics_frame
		frames += 1
		if Vector2(v.global_position.x - goal.x, v.global_position.z - goal.z).length() < 4.0 \
				and lab.drivers[v].status != VehicleDriver.Status.MOVING:
			arrived = true
			break
	var left := Vector2(v.global_position.x - goal.x, v.global_position.z - goal.z).length()
	_note("IA con transmisión dañada y 2 ruedas der. rotas: %s en %.1f s, quedó a %.1f m (estado %s)" % [
		"llegó" if arrived else "NO llegó", frames / 60.0, left, VehicleDriver.STATUS_NAMES[lab.drivers[v].status]])
	check(arrived, "la IA llega igual con transmisión dañada y dos ruedas rotas (%.1f s, a %.1f m)" % [frames / 60.0, left])
	await _close(lab)


func _test_panel() -> void:
	var lab := await _open_lab(3)
	var v := lab.vehicle
	var model := v.damage_model
	await _frames(30)
	lab.selected.clear()
	await _frames(3)
	check(not lab.damage_panel.visible, "sin selección el panel de daño no está")
	lab.selected.append(v)
	await _frames(3)
	check(lab.damage_panel.visible and lab.damage_panel.vehicle == v, "con el vehículo elegido aparece")
	check(lab.damage_panel.plain_text().contains("anda bien"), "sano: «anda bien»")
	_break(model, "engine", false)
	_break(model, "ammo_stowed", false)
	model._damage_component_raw("wheel_%d" % _wheels(v, 0)[2], 1.0e6)
	lab.damage_panel.refresh()
	var text := lab.damage_panel.plain_text()
	_note("panel con daño:\n" + text)
	check(text.contains("motor dañado") and text.contains("munición estibada dañado") and text.contains("tira hacia la izquierda"),
		"dice el motor, la munición y la rueda")
	check(text.contains("conductor: sano") and text.contains("artillero: sano"), "y los ocupantes")
	check(model.overall_text() == "DAÑADO", "estado general: %s" % model.overall_text())
	# El dibujo: al pasar por el motor dice cuál es.
	var sch := lab.damage_panel.schematic
	await _frames(2)
	check(sch.size.x > 50.0 and sch.size.y > 100.0, "el dibujo tiene lugar (%.0f × %.0f)" % [sch.size.x, sch.size.y])
	sch._fit()
	var engine_box: AABB
	for c in model.layout.components:
		if c.id == "engine":
			engine_box = c.box
	var tip := sch._get_tooltip(sch._to_screen(engine_box.get_center(), false))
	check(tip.begins_with("motor: dañado"), "al pasar el mouse por el motor: «%s»" % tip)
	# Reparar: el motivo queda en el panel.
	v.damage_track(1, 30.0, v.global_transform * Vector3(1.6, 0.4, 0.0))
	v.set_drive(1.0, 0.0)
	await _frames(40)
	lab.order_repair()
	v.set_drive(0.0, 0.0)
	lab.damage_panel.refresh()
	check(lab.damage_panel.plain_text().contains("Reparar: tiene que estar quieto"), "si no se puede reparar dice por qué")
	await _close(lab)


func _test_aim_untouched() -> void:
	var lab := await _open_lab(3)
	var v := lab.vehicle
	var model := v.damage_model
	await _frames(30)
	for id in ["engine", "transmission", "turret_ring", "ammo_ready"]:
		_break(model, id, false)
	await _frames(3)
	check(v.gun_spread_factor == 1.0, "con piezas dañadas el arma no dispersa más (%.2f): decisión del usuario" % v.gun_spread_factor)
	check(not v.gun_locked, "y sigue pudiendo disparar")
	await _close(lab)


## JUG-256: con una oruga cortada gira sobre su eje (sobre la cortada), no avanza y queda inclinado hacia ese lado.
func _test_broken_track() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(60)
	var roll0 := rad_to_deg(asin(clampf(v.global_transform.basis.x.normalized().y, -1.0, 1.0)))
	v.damage_track(0, 1.0e6, v.global_transform * Vector3(-1.6, 0.4, 0.0))
	await _frames(240)
	var roll := rad_to_deg(asin(clampf(v.global_transform.basis.x.normalized().y, -1.0, 1.0)))
	_note("oruga izq. cortada: inclinación %.1f° (sana %.1f°)" % [roll, roll0])
	check(roll - roll0 > 1.0 and roll - roll0 < 6.0, "queda un poco inclinado hacia el lado cortado (%.1f°)" % (roll - roll0))
	var forward := await _drive(v, 1.0, 0.0, 300)
	await _frames(120)
	var back := await _drive(v, -1.0, 0.0, 300)
	_note("cortada, 5 s adelante: giró %.0f°, el centro se movió %.1f m · 5 s atrás: giró %.0f°, %.1f m" % [
		forward["turned"], forward["distance"], back["turned"], back["distance"]])
	check(forward["turned"] > 30.0, "al acelerar gira sobre la oruga cortada (%.0f° en 5 s)" % forward["turned"])
	check(forward["distance"] < 3.2 and back["distance"] < 3.2,
		"no avanza: el centro se mueve %.1f y %.1f m (gira en el lugar)" % [forward["distance"], back["distance"]])
	check(back["turned"] < -30.0, "en reversa gira para el otro lado (%.0f°)" % back["turned"])
	lab.drivers[v].move_to(v.global_position + Vector3(0.0, 0.0, -30.0))
	await _frames(5)
	check(lab.drivers[v].status == VehicleDriver.Status.STUCK and lab.drivers[v].failure_reason.contains("oruga cortada"),
		"la IA no intenta ir: «%s»" % lab.drivers[v].failure_reason)
	check(String(v.damage_model.mobility_lines()[0][0]).contains("solo gira"), "el panel lo dice")
	await _close(lab)

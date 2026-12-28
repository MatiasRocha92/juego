extends TestSuite

## JUG-303: apoyos del comandante. Se marcan con F1–F5 y un clic; llegan después de su vuelo, repartidos en la zona;
## la espera corre en tiempo de simulación y es de cada bando; Esc cancela; el humo levanta la cortina atravesada al
## frente; los drones están apagados y lo dicen; el panel se pliega.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const TARGET: Vector3 = Vector3(10, 0, -10)

var _h: LabHarness
var _lab: MapLab


func run() -> void:
	HudSettings.persistent = false
	var map := MapData.create(128, "apoyos_prueba")
	map.add_spawn("A", Vector3(0, 0, 45), 0.0, 2)
	map.add_spawn("B", Vector3(-50, 0, -55), 180.0, 1)
	MapLab.pending_map = map
	_h = LabHarness.new(tree, PLAY_SCENE)
	_lab = await _h.open() as MapLab
	_lab.perception.set_physics_process(false)
	await _h.wait_physics(5)
	_check_panel()
	await _check_shells()
	await _check_smoke()
	await _h.close_lab()
	await _h.dispose()
	HudSettings.persistent = true


func _check_panel() -> void:
	var panel := _lab.bmis.commander
	var screen := Rect2(Vector2.ZERO, Vector2(LabHarness.VIEWPORT_SIZE))
	check(panel.cards.size() == 5 and panel.cards.values().all(func(c: SupportCard) -> bool: return screen.grow(1).encloses(c.get_global_rect()) and c.icon != null), "cinco tarjetas dentro de la pantalla")
	check(not panel.get_global_rect().intersects(_lab.bmis.matrix.get_global_rect()), "sin pisar la consola")
	check(panel.cards["recon_drone"].disabled and panel.cards["recon_drone"].tooltip_text.contains("todavía") and not panel.cards["artillery"].disabled, "los drones, apagados; la artillería, lista")
	panel.tab.pressed.emit()
	check(panel.cards.values().all(func(c: SupportCard) -> bool: return not c.visible) and panel.tab.visible, "la lengüeta lo pliega")
	panel.tab.pressed.emit()
	_h.key(KEY_F2)
	check(_lab.target_picker.request == null, "F2 todavía no arma nada")


func _check_shells() -> void:
	var calls := _lab.support_calls
	var mortars := SupportCallService.call_by_id("mortars")
	var artillery := SupportCallService.call_by_id("artillery")
	var landed: Array[Vector3] = []
	var ticks: Array[int] = []
	_lab.indirect_fire.impacted.connect(func(shell: IndirectFireService.Shell, _r: ExplosionService.ExplosionReport) -> void:
		landed.append(shell.target)
		ticks.append(_lab.clock.tick))
	_h.key(KEY_F4)
	check(_lab.target_picker.is_armed("support_mortars") and _lab.bmis.commander.cards["mortars"].armed, "F4 pide el blanco")
	_lab.tactical_camera.center_on(TARGET)
	await _h.wait_physics(5)
	var asked := _lab.clock.tick
	var marked: Array[Vector3] = []
	calls.requested.connect(func(_c: SupportCallDefinition, at: Vector3, _f: String) -> void: marked.append(at))
	_h.click(_h.screen_of(_lab.map.on_ground(TARGET)))
	await _h.wait_physics(3)
	check(marked.size() == 1 and GroundMath.flat_distance(marked[0], TARGET) < 1.0 and _lab.indirect_fire.pending_count() == mortars.rounds, "un clic los pide ahí (%d en vuelo)" % _lab.indirect_fire.pending_count())
	check(calls.seconds_left(mortars, "A") > 70.0 and calls.seconds_left(mortars, "B") <= 0.0 and calls.refusal(mortars, "A").contains("listo en"), "la espera es solo de ese bando")
	check(_lab.target_picker.request == null and _lab.selection.selected_ids().is_empty(), "el clic no llegó a la selección")
	await _h.wait_physics(roundi((mortars.explosive.flight_time_s + mortars.rounds * mortars.interval_s) * 60.0) + 10)
	check(landed.size() == mortars.rounds and landed.all(func(at: Vector3) -> bool: return GroundMath.flat_distance(at, TARGET) <= mortars.spread_m + 1.0), "caen los %d dentro de %.0f m" % [landed.size(), mortars.spread_m])
	check(not ticks.is_empty() and absi(ticks[0] - asked - roundi(mortars.explosive.flight_time_s * 60.0)) < 12, "tras su tiempo de vuelo")
	check(artillery.explosive_for("A").explosive_id != artillery.explosive_for("B").explosive_id, "cada bando con su calibre")
	calls.seconds_left(mortars, "A")
	var left := calls.seconds_left(mortars, "A")
	await _h.wait_physics(60)
	check(is_equal_approx(calls.seconds_left(mortars, "A"), left - 1.0) and calls.readiness(mortars, "A") < 1.0, "la espera baja con el reloj de simulación")


func _check_smoke() -> void:
	var smoke := SupportCallService.call_by_id("smoke_screen")
	var before := _lab.smoke.cloud_count
	check(_lab.support_calls.request(smoke, _lab.map.on_ground(Vector3(0, 0, 10)), "A", LabField.facing_of("A")).is_empty(), "la cortina se acepta")
	await _h.wait_physics(60)
	check(_lab.smoke.cloud_count == before, "tarda en llegar")
	await _h.wait_physics(roundi((smoke.delay_s + smoke.rounds * smoke.interval_s) * 60.0) + 200)
	check(_lab.smoke.cloud_count == before + smoke.rounds, "cinco nubes")
	check(_lab.smoke.blocks(Vector3(0, 1.5, 25), Vector3(0, 1.5, -5)) and _lab.smoke.blocks(Vector3(-12, 1.5, 25), Vector3(-12, 1.5, -5)), "tapa la vista a lo largo de la línea")
	check(not _lab.support_calls.request(smoke, Vector3.ZERO, "A", Vector3.FORWARD).is_empty(), "no se repite antes de tiempo")

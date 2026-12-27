extends TestSuite

## RTS-002 etapa 3: el HUD muestra el estado real de la selección y la vista de depuración
## dibuja lo que cada soldado ve y recuerda.

const LAB_COMBAT_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_combat.tscn")
const SCAN_WAIT: int = PerceptionService.SCAN_INTERVAL_TICKS * 2 + 2
## Algo más que el intervalo de refresco del HUD (0,2 s) en frames.
const HUD_WAIT: int = 16

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_COMBAT_SCENE)
	_lab = await _h.open()
	_h.overview_camera()
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	await _h.wait_physics(SCAN_WAIT)

	await _check_hud_and_lines_for_one()
	await _check_memory_display()
	await _check_attack_display()
	await _check_show_all_toggle()
	await _check_large_selection()
	await _h.dispose()


func _check_hud_and_lines_for_one() -> void:
	var view := _lab.sight_debug
	await _frames(2)
	check(view.line_count == 0, "sin selección no se dibuja ninguna línea (%d)" % view.line_count)
	_lab.selection.select_at(_h.screen_of(_unit("A-SOL-01").get_center()), false)
	await _frames(HUD_WAIT)
	var text := _hud_text()
	check(text.contains("A-SOL-01 · salud 100/100 · munición 30+∞ · quieto"),
		"el HUD muestra salud, munición y actividad del seleccionado")
	check(text.contains("ve: B-SOL-01, B-SOL-03"), "el HUD lista a quién ve")
	check(view.seen_lines == 2 and view.memory_lines == 0 and view.line_count == 4,
		"depuración: 2 líneas verdes a los visibles y 2 de campo de visión (%d verdes, %d naranjas, %d en total)" % [
			view.seen_lines, view.memory_lines, view.line_count])


func _check_memory_display() -> void:
	var observer := _unit("A-SOL-01")
	observer.face(Vector3.FORWARD)
	await _h.wait_physics(SCAN_WAIT)
	await _frames(HUD_WAIT)
	var view := _lab.sight_debug
	check(view.seen_lines == 0 and view.memory_lines == 2,
		"de espaldas: las líneas pasan a naranja, hacia la última posición vista (%d verdes, %d naranjas)" % [
			view.seen_lines, view.memory_lines])
	var text := _hud_text()
	check(text.contains("recuerda: B-SOL-01 ") and text.contains("B-SOL-03 ") and not text.contains("ve:"),
		"el HUD pasa los dos a «recuerda», con su confianza")
	observer.face(Vector3.BACK)
	await _h.wait_physics(SCAN_WAIT)


func _check_attack_display() -> void:
	var shooter := _unit("A-SOL-01")
	var target := _unit("B-SOL-01")
	target.health.max_health = 100000.0
	target.health.current = 100000.0
	# JUG-053 (D237): además de prueba (invulnerable): un tiro en la cabeza mata con cualquier salud.
	target.health.invulnerable = true
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ["A-SOL-01"] as Array[String],
		Vector3.ZERO, "B-SOL-01"))
	check(result.accepted_actor_ids == ["A-SOL-01"], "A-SOL-01 ataca a B-SOL-01")
	await _frames(HUD_WAIT)
	check(_hud_text().contains("atacando a B-SOL-01"), "el HUD muestra el objetivo del ataque")
	var frames := 0
	while not shooter.weapon.is_reloading() and frames < 60 * 10:
		await tree.physics_frame
		frames += 1
	await _frames(HUD_WAIT)
	var text := _hud_text()
	check(text.contains("munición 0+∞ · recargando"), "al vaciar el cargador el HUD muestra la recarga")
	_lab.dispatcher.submit(_h.command(Command.Kind.STOP, ["A-SOL-01"] as Array[String]))
	await _frames(HUD_WAIT)
	check(_hud_text().contains("munición 0+∞ · recargando"), "detener el ataque no interrumpe la recarga")
	await _h.wait_physics(shooter.weapon.definition.reload_ticks())
	await _frames(HUD_WAIT)
	check(_hud_text().contains("A-SOL-01 · salud 100/100 · munición 30+∞ · quieto"),
		"terminada la recarga: 30 en el cargador, reserva infinita (D106) y quieto")


func _check_show_all_toggle() -> void:
	var view := _lab.sight_debug
	_h.key(KEY_F10, true)
	await _frames(2)
	check(view.show_all and view.line_count >= 16, "Mayús + F10 dibuja las líneas de los 8 soldados (%d líneas)" % view.line_count)
	_h.key(KEY_F10, true)
	_lab.selection.clear_selection()
	await _frames(2)
	check(not view.show_all and view.line_count == 0, "Mayús + F10 otra vez y sin selección: nada dibujado")


func _check_large_selection() -> void:
	_lab.selection.select_in_rect(Rect2(Vector2.ZERO, Vector2(LabHarness.VIEWPORT_SIZE)), false)
	await _frames(HUD_WAIT)
	var text := _hud_text()
	check(_lab.selection.selected_ids().size() == 4 and text.contains("Seleccionados (4)"),
		"arrastrar sobre todo el mapa solo selecciona a los 4 propios")
	_lab.damage.apply(_lab.damage.new_event("B-SOL-01", "A-SOL-03", Vector3.ZERO, "bullet", 1000.0, _lab.clock.tick))
	await _frames(HUD_WAIT)
	check(not _hud_text().contains("A-SOL-03 ·") and _lab.selection.selected_ids().size() == 3,
		"un seleccionado abatido sale de la selección y del HUD")


func _unit(entity_id: String) -> Soldier:
	return _lab.registry.get_entity(entity_id) as Soldier


func _hud_text() -> String:
	return _lab.hud.info_label.text


func _frames(count: int) -> void:
	for i in count:
		await tree.process_frame

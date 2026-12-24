extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")

func run() -> void:
	var h := LabHarness.new(tree, LAB)
	var lab := await h.open()
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	var tools := lab.get_node("FieldToolsLayer/FieldTools") as FieldTools
	for faction: String in ["A", "B"]:
		h.key(KEY_6 if faction == "A" else KEY_7)
		check(tools.placing_invulnerable and tools.placing_faction == faction, "INV-01: tecla activa soldado de prueba " + faction)
		var point := Vector3(-14, 0, -8) if faction == "A" else Vector3(14, 0, -8)
		lab.tactical_camera.center_on(point)
		await tree.process_frame
		h.click(h.screen_of(point))
		await h.wait_physics(2)
		var unit := lab.units.back() as Soldier
		check(unit.faction_id == faction and unit.health.invulnerable, "INV-02: clic añade vida infinita del bando correcto")
		for damage_type: String in ["bullet", "blast", "test_fatal"]:
			var event := lab.damage.new_event("test", unit.entity_id, unit.get_center(), damage_type, 10000, lab.clock.tick)
			check(lab.damage.apply(event) and event.effective_amount == 0 and unit.health.current == unit.health.max_health
				and unit.health.state == HealthComponent.State.OPERATIONAL, "INV-03: impacto registrado sin herida: " + damage_type)
		check(Hud.describe(unit).contains("vida infinita"), "INV-04: HUD identifica modo de prueba")
		lab.suppression.add_pressure(unit, 0.8)
		check(unit.suppression.value >= 0.8 and unit.is_capable(), "INV-05: conserva supresión y capacidad")
		h.key(KEY_ESCAPE)
		check(not tools.is_placing() and not tools.placing_invulnerable, "INV-06: Esc cancela modo infinito")
	tools.toggle_placing("A", true)
	tools.toggle_placing("A")
	check(not tools.placing_invulnerable and tools.placing_faction == "A", "INV-07: modo normal sustituye al de prueba")
	tools.toggle_casualty(Lab.Casualty.DOWNED)
	check(not tools.placing_invulnerable, "INV-08: herramientas de heridos no heredan invulnerabilidad")
	var normal := lab.player_units[0] as Soldier
	var event := lab.damage.new_event("test", normal.entity_id, normal.get_center(), "bullet", 10, lab.clock.tick)
	lab.damage.apply(event)
	check(not normal.health.invulnerable and normal.health.current < normal.health.max_health, "INV-09: soldados normales siguen vulnerables")
	await h.close_lab()
	await h.dispose()

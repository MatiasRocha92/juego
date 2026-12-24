extends TestSuite

## D108: laboratorio de heridos. Las teclas 3, 4 y 5 y un clic colocan un abatido, un
## crítico o un herido leve del bando que manda el jugador; los compañeros acuden solos (RCP
## al crítico, tratamiento al abatido) y la presentación lo muestra. El tendido sobre la
## rampa se inclina con ella.

const LAB_MEDICAL_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Suelo libre junto a los seis azules (z = 4).
const NEAR_POINT: Vector3 = Vector3(0, 0, 1)
const SIDE_POINT: Vector3 = Vector3(-4, 0, 1)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_MEDICAL_SCENE)
	_lab = await _h.open()
	var tools := _lab.get_node("FieldToolsLayer/FieldTools") as FieldTools
	check(_lab.player_units.size() == 6 and _lab.hostile_units.is_empty() and tools != null,
		"LAB-MED-01: seis azules (un escuadrón, D121), ningún rojo y las herramientas")

	_h.key(KEY_4)
	check(tools.placing_casualty == Lab.Casualty.CRITICAL and tools.placing_faction.is_empty(), "LAB-MED-02: 4 coloca críticos")
	var critical := await _place(NEAR_POINT)
	check(critical != null and critical.faction_id == Lab.FACTION_ID and critical.health.state == HealthComponent.State.CRITICAL,
		"LAB-MED-02: un clic añade un azul crítico (%s)" % (critical.health.describe() if critical != null else "nadie"))
	if critical == null:
		await _h.close_lab()
		await _h.dispose()
		return
	var cpr_animation := [false]
	var rescued := await _until(func() -> bool:
		for unit in _lab.units:
			if unit.care_activity == Soldier.CareActivity.CPR and _animation_of(unit) == &"cpr":
				cpr_animation[0] = true
		return critical.health.state == HealthComponent.State.STABILIZED or critical.health.state == HealthComponent.State.WOUNDED_MOBILE \
			or critical.is_dead(), 15 * TICKS)
	check(rescued and not critical.is_dead() and cpr_animation[0],
		"LAB-MED-03: un compañero acude solo y le hace RCP con su animación («%s»)" % critical.health.describe())

	_h.key(KEY_3)
	var downed := await _place(SIDE_POINT)
	check(downed != null and downed.health.state == HealthComponent.State.DOWNED, "LAB-MED-04: 3 y un clic añaden un abatido")
	var treat_animation := [false]
	var got_up := await _until(func() -> bool:
		for unit in _lab.units:
			if unit.care_activity == Soldier.CareActivity.TREAT and _animation_of(unit) == &"treat":
				treat_animation[0] = true
		return downed.health.state == HealthComponent.State.WOUNDED_MOBILE, 25 * TICKS)
	check(got_up and treat_animation[0], "LAB-MED-04: lo tratan con su animación y se levanta («%s»)" % downed.health.describe())

	_h.key(KEY_5)
	var wounded := await _place(NEAR_POINT + Vector3(2, 0, 2))
	check(wounded != null and wounded.health.state == HealthComponent.State.WOUNDED_MOBILE and wounded.is_capable(),
		"LAB-MED-05: 5 y un clic añaden un herido leve, de pie")

	# JUG-054: 8 y 9 colocan un herido en la pierna, que se tiende y se venda solo con su clip.
	for pair in [[KEY_8, "leg_right", Vector3(4, 0, 1)], [KEY_9, "leg_left", Vector3(6, 0, 1)]]:
		_h.key(pair[0])
		var leg := await _place(pair[2])
		check(leg != null and leg.is_capable() and leg.health.open_leg_wound() == pair[1],
			"LAB-MED-09: %s y un clic añaden un herido en la %s" % [OS.get_keycode_string(pair[0]), pair[1]])
		var clip: StringName = SoldierVisual.BANDAGE_ANIMATIONS[pair[1]]
		var bandaging := leg != null and await _until(func() -> bool:
			return leg.care_activity == Soldier.CareActivity.BANDAGE and _animation_of(leg) == clip, 6 * TICKS)
		check(bandaging, "LAB-MED-09: se tiende y se venda solo con «%s»" % clip)

	_h.key(KEY_3)
	var on_ramp := await _place(LabMedical.RAMP_POINT)
	await _h.wait_physics(2 * TICKS)
	var visual := on_ramp.get_node("SoldierVisual") as SoldierVisual if on_ramp != null else null
	check(visual != null and absf(visual.tilt_degrees() - LabMedical.RAMP_DEGREES) < 3.0,
		"LAB-MED-06: el abatido en la rampa se inclina con ella (%.1f°, rampa %.0f°)" % [
			visual.tilt_degrees() if visual != null else -1.0, LabMedical.RAMP_DEGREES])
	var ring := on_ramp.find_child("HealthMarker", true, false) as MeshInstance3D if on_ramp != null else null
	check(ring != null and ring.visible and ring.mesh is TorusMesh
			and absf(rad_to_deg(ring.global_basis.y.normalized().angle_to(Vector3.UP)) - LabMedical.RAMP_DEGREES) < 3.0,
		"LAB-MED-08 (D109): indicador en anillo, inclinado con la rampa")
	_h.key(KEY_ESCAPE)
	check(not tools.is_placing(), "LAB-MED-07: Esc termina de colocar")
	await _h.close_lab()
	await _h.dispose()


## Clic en el suelo con la herramienta activa; devuelve el soldado añadido o null.
func _place(point: Vector3) -> Soldier:
	var before := _lab.units.size()
	_h.click(_h.screen_of(point))
	await _h.wait_physics(2)
	return _lab.units[_lab.units.size() - 1] if _lab.units.size() == before + 1 else null


func _animation_of(unit: Soldier) -> StringName:
	var player := unit.get_node("SoldierVisual").find_child("AnimationPlayer", true, false) as AnimationPlayer
	return player.assigned_animation if player != null else &""


func _until(condition: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()

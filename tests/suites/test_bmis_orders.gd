extends TestSuite

## JUG-301, JUG-302: la ficha de quién manda y las órdenes de infantería del HUD. El nombre es el del jefe del
## escuadrón y pasa al siguiente si cae; el vehículo se dibuja en alambre y el color sigue al daño; la marcha elegida
## queda puesta; la granada la lanza uno, con sus motivos; el apoyo suprime solo mientras otros avanzan; repliegue,
## cubrirse, curar y casas dan la orden que dicen.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")

var _h: LabHarness
var _lab: MapLab
var _hud: BmisHud
var _team: Array[Soldier] = []


func run() -> void:
	HudSettings.persistent = false
	var map := MapData.create(128, "ordenes_prueba")
	map.add_object("house", Vector3(-30, 0, 24), 0.0, {"seed": 7})
	map.add_spawn("A", Vector3(0, 0, 10), 0.0, 4)
	map.add_spawn("A", Vector3(18, 0, 14), 0.0, 3)
	map.add_spawn("B", Vector3(4, 0, -40), 180.0, 1)
	MapLab.pending_map = map
	_h = LabHarness.new(tree, PLAY_SCENE)
	_lab = await _h.open() as MapLab
	_lab.perception.set_physics_process(false)
	_hud = _lab.bmis
	_team = _lab.squads.members(_lab.squads.squad_of(_lab.player_units[0].entity_id))
	await _check_leader()
	await _check_wireframe()
	await _check_march()
	await _check_grenades()
	await _check_support()
	await _check_retreat_and_cover()
	await _check_building()
	await _check_heal()
	await _check_squads()
	await _h.close_lab()
	await _h.dispose()
	HudSettings.persistent = true


func _pick(units: Array[Soldier]) -> void:
	_lab.selection._apply(units, [] as Array[TrackedVehicle])


func _check_leader() -> void:
	_pick(_team)
	await _frames(2)
	var readout := _hud.unit_panel.readout
	var leader := _lab.squads.leader_of(_lab.squads.squad_of(_team[0].entity_id))
	check(readout.name_label == "JEFE DE ESCUADRÓN" and " ".join(readout.name_lines) == leader.identity.full_name(), "la ficha muestra al jefe (%s)" % " ".join(readout.name_lines))
	check(readout.rank == leader.identity.veterancy.rank() and readout.rank.title == "Soldado", "y su jerarquía")
	check(readout.members.all(func(m: Array) -> bool: return not str(m[0]).contains("SOL")), "los renglones llevan apellido (%s)" % readout.members[0][0])
	leader.identity.veterancy.set_rank(3)
	_hud.unit_panel.refresh()
	check(_hud.unit_panel.readout.rank == leader.identity.veterancy.rank(), "si sube, se ve")
	_lab.wound_soldier(leader, Lab.Casualty.DOWNED)
	await _frames(3)
	_hud.unit_panel.refresh()
	check(" ".join(_hud.unit_panel.readout.name_lines) != leader.identity.full_name(), "si el jefe cae, pasa al siguiente (%s)" % " ".join(_hud.unit_panel.readout.name_lines))


func _check_wireframe() -> void:
	var v := _lab.vehicle_force.vehicles[0]
	_lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])
	var drawing := _hud.unit_panel.wireframe
	for i in 240:
		await tree.process_frame
		if drawing.is_built():
			break
	var readout := _hud.unit_panel.readout
	check(drawing.is_built() and readout.name_lines[0] == v.definition.display_name and readout.rank != null, "vehículo: alambre armado, nombre y jerarquía (%s)" % readout.name_lines[0])
	var before := drawing.color_of("component", "engine")
	v.damage_model._damage_component_raw("engine", v.damage_model.max_health["engine"] * 0.7)
	var after := drawing.color_of("component", "engine")
	check(before.g > before.r and after.r > after.g, "el motor pasa de verde a rojo (%s → %s)" % [before, after])


func _check_march() -> void:
	_team = _team.filter(func(s: Soldier) -> bool: return s.is_capable())
	_pick(_team)
	var keys := _hud.matrix.keys
	keys["fast_march"].pressed.emit()
	check(_hud.matrix.page == BmisActionMatrix.MARCH and keys["march_run"].visible and not keys["grenades"].visible, "MARCHA abre su página")
	keys["march_run"].pressed.emit()
	check(keys["march_run"].lit and _lab.squads.squad_of(_team[0].entity_id).march == Squad.MARCH_RUN, "RÁPIDA queda puesta")
	keys["march_back"].pressed.emit()
	check(_hud.matrix.page == BmisActionMatrix.INFANTRY and keys["fast_march"].lit and keys["fast_march"].label.contains("RÁPIDA"), "y se ve en la tecla de afuera")
	_lab.command_input._issue_march(Vector3(6, 0, 20))
	await _wait(40)
	check(_team.all(func(s: Soldier) -> bool: return s.locomotion.is_sprinting() if s.locomotion.has_method("is_sprinting") else s.locomotion.is_moving), "un clic simple los manda corriendo")
	_lab.infantry_orders.set_march(Squad.MARCH_NORMAL)
	_h.key(KEY_SPACE)
	await _wait(60)


func _check_grenades() -> void:
	var orders := _lab.infantry_orders
	var center := _team[0].global_position
	var before := orders.carried(GrenadeOrders.FRAG)
	_hud.matrix.keys["grenades"].pressed.emit()
	check(_lab.target_picker.is_armed(GrenadeOrders.FRAG) and _hud.matrix.keys["grenades"].lit, "GRANADAS pide el lugar")
	_pick([_team[0]] as Array[Soldier])
	check(orders._throw_refusal(center + Vector3(0, 0, -60), GrenadeService.Kind.FRAG).contains("lejos")
		and orders._throw_refusal(center + Vector3(0, 0, 0.5), GrenadeService.Kind.FRAG).contains("cerca"), "ni a 60 m ni a los pies")
	_pick(_team)
	_hud.matrix.keys["grenades"].pressed.emit()
	_h.key(KEY_ESCAPE)
	check(_lab.target_picker.request == null and not _lab.selection.selected_ids().is_empty(), "Esc suelta la granada, no la selección")
	var landed: Array[Vector3] = []
	_lab.grenades.detonated.connect(func(_id: String, at: Vector3) -> void: landed.append(at))
	var target := _ground(center + Vector3(-4, 0, -22))
	var result := _lab.command_input.issue_throw(target, GrenadeOrders.FRAG)
	check(result.accepted_actor_ids.size() == 1 and _lab.grenade_orders.is_throwing(result.accepted_actor_ids[0]), "la lanza uno solo")
	await _wait(330)
	check(landed.size() == 1 and landed[0].distance_to(target) < 6.0 and orders.carried(GrenadeOrders.FRAG) == before - 1, "cae cerca de donde se pidió (%.1f m) y gasta una" % (landed[0].distance_to(target) if not landed.is_empty() else -1.0))
	check(_team.all(func(s: Soldier) -> bool: return not s.throw_hand.is_finite() and not _lab.grenade_orders.is_throwing(s.entity_id)), "recoge el brazo y la orden se cierra")
	var clouds := _lab.smoke.cloud_count
	_lab.command_input.issue_throw(target, GrenadeOrders.SMOKE)
	await _wait(240)
	check(_lab.smoke.cloud_count == clouds + 1, "la de humo hace su nube al caer")
	_lab.command_input.issue_throw(target, GrenadeOrders.FRAG)
	await _wait(3)
	_h.key(KEY_SPACE)
	await _wait(3)
	check(_team.all(func(s: Soldier) -> bool: return not _lab.grenade_orders.is_throwing(s.entity_id)), "otra orden la corta antes de soltarla")


func _check_support() -> void:
	var enemy := _lab.hostile_units[0]
	var others := _lab.player_units.filter(func(s: Soldier) -> bool: return not _team.has(s) and s.is_capable())
	for unit in _team:
		unit.memory.observe(enemy.entity_id, enemy.global_position, _lab.clock.tick)
	_pick(_team)
	_hud.matrix.keys["support"].pressed.emit()
	check(_hud.matrix.keys["support"].lit, "APOYO queda encendida")
	await _wait(90)
	check(_team.all(func(s: Soldier) -> bool: return not s.fire_control.is_suppressing), "con todos quietos no suprimen")
	_lab.command_input._issue_for(_h.ids_of(_typed(others)), Command.Kind.MOVE, Vector3(24, 0, -16))
	var fired := 0
	for i in 150:
		await tree.physics_frame
		fired = maxi(fired, _team.filter(func(s: Soldier) -> bool: return s.fire_control.is_suppressing).size())
	check(fired > 0, "cuando otros avanzan, suprimen (%d)" % fired)
	_h.key(KEY_SPACE)
	await _wait(5)
	check(not _lab.infantry_orders.is_supporting(), "otra orden termina el apoyo")


func _check_retreat_and_cover() -> void:
	var enemy := _lab.hostile_units[0]
	for unit in _team:
		unit.memory.observe(enemy.entity_id, enemy.global_position, _lab.clock.tick)
	var from := _team[0].global_position
	_hud.matrix.keys["retreat"].pressed.emit()
	await _wait(150)
	check(_team[0].global_position.distance_to(enemy.global_position) > from.distance_to(enemy.global_position) + 2.0, "REPLIEGUE los aleja del enemigo que recuerdan")
	_h.key(KEY_SPACE)
	await _wait(20)
	var history := _lab.dispatcher.history.size()
	_h.key(KEY_C)
	await _wait(2)
	check(_lab.dispatcher.history.size() > history and _lab.dispatcher.history.any(func(r: CommandResult) -> bool: return r.kind == "OCCUPY_COVER_LINE"), "C manda tomar cobertura donde están")


func _check_building() -> void:
	_hud.matrix.keys["cqb"].pressed.emit()
	_hud.matrix.keys["cqb_tactical"].pressed.emit()
	check(_lab.target_picker.is_armed("cqb_tactical") and _hud.matrix.keys["cqb_tactical"].lit, "ENTRADA TÁCTICA pide una casa")
	check(not str(_lab.target_picker.request.refusal.call({"position": Vector3(10, 0, 10), "normal": Vector3.UP})).is_empty(), "fuera de una casa, no")
	var house := _lab.selection.buildings[0]
	var inside := CommandInput.entry_target(house, house.global_position)
	var hit := {"position": inside, "normal": Vector3.UP}
	check(str(_lab.target_picker.request.refusal.call(hit)).is_empty(), "en la casa, sí")
	_lab.target_picker.request.action.call(hit, Vector2.ZERO)
	_lab.target_picker.cancel()
	await _wait(3)
	check(_team.any(func(s: Soldier) -> bool: return _lab.dispatcher.has_player_order(s.entity_id)), "y entran a despejarla")
	_hud.matrix.keys["cqb_support"].pressed.emit()
	check(_hud.matrix.keys["cqb_support"].label.contains("GRANADAS"), "el apoyo de la entrada pasa a granadas")
	_h.key(KEY_SPACE)
	await _wait(20)


func _check_heal() -> void:
	var others := _typed(_lab.player_units.filter(func(s: Soldier) -> bool: return not _team.has(s) and s.is_capable()))
	_pick(others)
	await _frames(12)
	check(_lab.infantry_orders.casualties().size() == 1 and _hud.matrix.keys["heal"].lit, "con un caído, CURAR se enciende")
	_hud.matrix.keys["heal"].pressed.emit()
	_hud.matrix.keys["heal_nearest"].pressed.emit()
	await _wait(3)
	check(others.any(func(s: Soldier) -> bool: return _lab.care.is_caring(s.entity_id)), "ATENDER manda a uno")
	_hud.matrix.keys["heal_auto"].pressed.emit()
	check(_lab.infantry_orders.rescue_policy() == Squad.RescuePolicy.MANUAL and _hud.matrix.keys["heal_auto"].label.contains("MANUAL"), "RESCATE pasa a manual")


func _check_squads() -> void:
	_pick(_typed(_lab.player_units.filter(func(s: Soldier) -> bool: return s.is_capable())))
	await _frames(12)
	_hud.matrix.show_page(BmisActionMatrix.SQUADS)
	var keys := _hud.matrix.keys
	check(keys["squads_bounds"].disabled, "sin avance táctico, los saltos no se eligen")
	keys["squads_advance"].pressed.emit()
	check(_lab.infantry_orders.is_tactical() and not keys["squads_bounds"].disabled, "AVANCE TÁCTICO lo prende")
	var before := _lab.squads.squads_of("A").size()
	keys["squads_merge"].pressed.emit()
	check(_lab.squads.squads_of("A").size() == before - 1 or not _lab.infantry_orders.merge_refusal().is_empty(), "UNIR junta los dos escuadrones (o dice por qué no: %s)" % _lab.infantry_orders.merge_refusal())


func _typed(from: Array) -> Array[Soldier]:
	var out: Array[Soldier] = []
	out.assign(from)
	return out


func _ground(point: Vector3) -> Vector3:
	return _lab.map.on_ground(point)


func _frames(count: int) -> void:
	for i in count:
		await tree.process_frame


func _wait(count: int) -> void:
	await _h.wait_physics(count)

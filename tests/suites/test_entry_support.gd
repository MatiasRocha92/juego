extends TestSuite

## JUG-061 (D245): en una entrada a una casa no entran todos: entran los que caben y el resto
## apoya desde fuera por las ventanas (EntrySupport), según el botón del escuadrón. En LabHouse
## (oeste sin ventanas, este con dos), entrada táctica hasta la habitación este.
## - ES-01: con cinco, entran cuatro y uno apoya (supresión, por defecto): dispara por una ventana
##   de la habitación este antes de que entre nadie en ella, no rodea la casa (siempre a ≤ 8 m de
##   una ventana desde que acaba la oeste, sin patear la puerta trasera) y al final está dentro.
## - ES-02: con seis y «Apoyo: granadas», uno del apoyo lanza una granada por la ventana; nadie
##   entra en la este hasta que explota y la explosión no hiere a ningún azul.
## - ES-03: con «Apoyo: humo», cae una nube en la habitación este: tapa la vista de fuera a dentro
##   por la ventana, pero dentro se ve a corta distancia.
## - ES-04: el botón del panel alterna supresión → granadas → humo → supresión.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
const SPAWNS: Array[Vector3] = [Vector3(-4, 0, -10), Vector3(-2, 0, -10.5), Vector3(0, 0, -10), Vector3(-1, 0, -11.5),
	Vector3(1, 0, -11), Vector3(-3, 0, -12)]
const CLEAR_SECONDS: float = 60.0
const NEAR_WINDOW: float = 8.0
const WINDOW_IDS: Array[String] = ["south_window", "east_window"]

var _h: LabHarness
var _lab: LabHouse


func run() -> void:
	await _check_suppress()
	await _check_frag()
	await _check_smoke()
	await _check_button()


func _open() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false


func _blues(count: int) -> Array[Soldier]:
	var units: Array[Soldier] = []
	for i in count:
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, SPAWNS[i], Vector3.BACK))
	for unit in _lab.player_units:
		if not units.has(unit):
			unit.global_position += Vector3(-15, 0, 0)
	await _h.wait_physics(10)
	for unit in units:
		unit.health.invulnerable = true
	return units


func _enter(units: Array[Soldier], support: String) -> void:
	# Los azules nuevos pueden caer en más de un escuadrón (se llenan de seis en seis): a todos.
	for unit in units:
		_lab.squads.set_entry_support(_lab.squads.squad_of(unit.entity_id).squad_id, support)
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(units), EAST_ROOM)
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_TACTICAL}
	_lab.dispatcher.submit(command)


func _busy(units: Array[Soldier]) -> bool:
	for unit in units:
		if _lab.dispatcher.has_player_order(unit.entity_id):
			return true
	return false


func _near_window(position: Vector3) -> bool:
	for window_id in WINDOW_IDS:
		if GroundMath.flat_distance(position, _lab.building.to_global(_lab.building.window(window_id).center)) <= NEAR_WINDOW:
			return true
	return false


func _check_suppress() -> void:
	await _open()
	var units := await _blues(5)
	var kicks: Array[String] = []
	_lab.door_breaching.door_breached.connect(func(_b: Building, portal_id: String, _k: String) -> void: kicks.append(portal_id))
	var cleared: Array[String] = []
	_lab.clearing.room_cleared.connect(func(_c: String, _b: Building, room_id: String) -> void: cleared.append(room_id))
	var counts := {"before_entry": 0}
	var east_entered := {"done": false}
	for unit in units:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
			if _lab.clearing.is_supporting(unit.entity_id) and not east_entered["done"]:
				counts["before_entry"] += 1)
	_enter(units, Squad.SUPPORT_SUPPRESS)
	await _h.wait_physics(2)
	var supporters: Array[Soldier] = []
	for unit in units:
		if _lab.clearing.is_supporting(unit.entity_id):
			supporters.append(unit)
	var wandering := 0
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		for unit in units:
			if not _lab.clearing.is_supporting(unit.entity_id) and _lab.building.room_at(unit.global_position) == "east":
				east_entered["done"] = true
		if cleared.has("west") and not cleared.has("east"):
			for unit in supporters:
				wandering += 0 if _near_window(unit.global_position) else 1
		if frame > 2 * TICKS and not _busy(units):
			break
	var inside := 0
	for unit in units:
		inside += 1 if _lab.building.room_at(unit.global_position) != Building.OUTSIDE else 0
	check(supporters.size() == 1 and counts["before_entry"] > 0 and wandering == 0 and not kicks.has("back")
			and cleared == (["west", "east"] as Array[String]) and inside == 5,
		"ES-01: con cinco, entran 4 y apoya %d; dispara %d veces antes de que entren en la este; %d cuadros lejos de las ventanas; patadas %s; despejadas %s; al final dentro %d de 5" % [
			supporters.size(), counts["before_entry"], wandering, kicks, cleared, inside])
	await _h.dispose()


func _check_frag() -> void:
	await _open()
	var units := await _blues(6)
	var thrown := {"by_support": false, "tick": -1, "blast_tick": -1}
	_lab.grenades.thrown.connect(func(_id: String, thrower_id: String, _t: Vector3) -> void:
		if _lab.clearing.is_supporting(thrower_id):
			thrown["by_support"] = true)
	_lab.grenades.detonated.connect(func(_id: String, _p: Vector3) -> void:
		if thrown["blast_tick"] < 0:
			thrown["blast_tick"] = _lab.clock.tick)
	var blue_hurt := {"count": 0}
	_lab.damage.damage_applied.connect(func(event: DamageEvent) -> void:
		if event.target_id.begins_with("A-") and event.damage_type != "bullet":
			blue_hurt["count"] += 1)
	var first_in := {"tick": -1}
	_enter(units, Squad.SUPPORT_FRAG)
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		for unit in units:
			if first_in["tick"] < 0 and not _lab.clearing.is_supporting(unit.entity_id) \
					and _lab.building.room_at(unit.global_position) == "east":
				first_in["tick"] = _lab.clock.tick
		if frame > 2 * TICKS and not _busy(units):
			break
	check(thrown["by_support"] and thrown["blast_tick"] >= 0 and first_in["tick"] > thrown["blast_tick"] and blue_hurt["count"] == 0,
		"ES-02: el apoyo lanza una granada por la ventana (%s); explota en el tick %d y el primero entra en la este en el %d; azules heridos por la explosión: %d" % [
			thrown["by_support"], thrown["blast_tick"], first_in["tick"], blue_hurt["count"]])
	await _h.dispose()


func _check_smoke() -> void:
	await _open()
	var units := await _blues(6)
	_enter(units, Squad.SUPPORT_SMOKE)
	var smoky_at := -1
	for frame in roundi(CLEAR_SECONDS * TICKS):
		await tree.physics_frame
		if smoky_at < 0 and _lab.smoke.is_smoky(EAST_ROOM + Vector3.UP * 1.2):
			smoky_at = frame
			break
	# Con la nube espesa: de fuera, por la ventana del sur, hasta el fondo de la habitación, no; dentro,
	# a 2 m, sí.
	var window := _lab.building.to_global(_lab.building.window("south_window").center) + Vector3.UP * 1.5
	var outside := window + Vector3(0, 0, -6)
	var deep := EAST_ROOM + Vector3(0.5, 1.5, 2.0)
	var near_a := EAST_ROOM + Vector3(-1.0, 1.5, 0.0)
	var near_b := EAST_ROOM + Vector3(1.0, 1.5, 0.0)
	await _h.wait_physics(roundi(SmokeService.GROW_SECONDS * TICKS))
	check(smoky_at >= 0 and _lab.grenades.smoke_thrown_count == 1 and _lab.smoke.blocks(outside, deep)
			and not _lab.smoke.blocks(near_a, near_b),
		"ES-03: humo en la habitación este (%d de humo); de fuera por la ventana no se ve dentro (%s); dentro, a 2 m, sí (%s)" % [
			_lab.grenades.smoke_thrown_count, _lab.smoke.blocks(outside, deep), not _lab.smoke.blocks(near_a, near_b)])
	await _h.dispose()


func _check_button() -> void:
	await _open()
	var squad := _lab.squads.squad_of(_lab.player_units[0].entity_id)
	var seen: Array[String] = [squad.entry_support]
	for i in 3:
		_lab.squad_panel.cycle_entry_support(squad.squad_id)
		seen.append(squad.entry_support)
	check(seen == ([Squad.SUPPORT_SUPPRESS, Squad.SUPPORT_FRAG, Squad.SUPPORT_SMOKE, Squad.SUPPORT_SUPPRESS] as Array[String]),
		"ES-04: el botón del apoyo alterna supresión → granadas → humo → supresión (%s)" % [seen])
	await _h.dispose()

class_name UnitReadout
extends RefCounted

## JUG-297: lo que el módulo central del HUD dice de los seleccionados, sacado del juego y sin dibujar nada:
## título, estado, integridad, munición, velocidad y renglones de detalle. Con vehículos, el primero; con
## soldados, el grupo.

const MAX_LINES: int = 40

var title: String = "SIN SELECCIÓN"
var status: String = ""
var status_color: Color = BmisTheme.AMBER
## 0–1; negativo: no hay nada que medir.
var integrity: float = -1.0
var ammo: PackedStringArray = PackedStringArray()
var speed: String = ""
## Renglones de detalle: [texto, color].
var lines: Array[Array] = []
## Solo lo que anda mal o está pasando (los renglones de `lines` que el jugador tiene que ver de un vistazo).
var alerts: Array[Array] = []
## Soldados elegidos: [nombre, salud 0–1, munición, qué hace, es el jefe, nombre completo e identificador].
var members: Array[Array] = []
## JUG-301: quién manda: el vehículo, o el jefe del escuadrón del primer elegido. `rank` null: sin datos.
var name_label: String = ""
var name_lines: PackedStringArray = PackedStringArray()
var rank: RankDefinition
var vehicle: TrackedVehicle = null


static func of(state: BmisState, cover: CoverService = null, squads: SquadRoster = null) -> UnitReadout:
	for v in state.vehicles:
		if is_instance_valid(v):
			return _of_vehicle(v, state.vehicles.size() + state.soldiers.size(), state.vehicle_force)
	var alive: Array[Soldier] = []
	for unit in state.soldiers:
		if is_instance_valid(unit):
			alive.append(unit)
	return _of_soldiers(alive, cover, squads) if not alive.is_empty() else UnitReadout.new()


static func _of_vehicle(v: TrackedVehicle, picked: int, force: VehicleForce) -> UnitReadout:
	var out := UnitReadout.new()
	out.vehicle = v
	out.title = "%s // %s%s" % [v.definition.display_name.to_upper(), v.entity_id, " +%d" % (picked - 1) if picked > 1 else ""]
	out.speed = "%.0f km/h" % absf(v.forward_speed() * 3.6)
	out.name_label = "VEHÍCULO"
	out.name_lines.append(v.definition.display_name)
	out.rank = v.veterancy.rank() if v.veterancy != null else null
	var gun := v.active_gun()
	if gun != null:
		out.ammo.append(gun.definition.display_name)
		if not gun.ammo_text().is_empty():
			out.ammo.append(gun.ammo_text())
	var missile_line := ""
	if v.missile_launcher != null:
		out.ammo.append("%s %d + %d" % [v.missile_launcher.definition.short_name, v.missile_launcher.ready_count(), v.missile_launcher.reserve])
		if v.missile_launcher.state != VehicleMissileLauncher.State.STOWED:
			missile_line = "%s: %s" % [v.missile_launcher.definition.short_name, v.missile_launcher.status_text()]
	if force != null and force.drivers.has(v):
		for line in force.activity_lines(v):
			out.lines.append([line, BmisTheme.AMBER])
	if not missile_line.is_empty():
		out.lines.append([missile_line, BmisTheme.AMBER])
	out.alerts.assign(out.lines)
	var model := v.damage_model
	if model == null:
		return out
	out.status = model.overall_text()
	out.status_color = BmisTheme.GREEN if out.status == "OPERATIVO" else (BmisTheme.YELLOW if out.status == "DAÑADO" else BmisTheme.RED)
	out.integrity = vehicle_integrity(model)
	for row: Array in VehicleDamagePanel.rows_of(v):
		if out.lines.size() < MAX_LINES:
			out.lines.append(row)
		if row[1] != DevTheme.TEXT_DIM and row[1] != VehicleDamageSchematic.OK_COLOR:
			out.alerts.append([String(row[0]).strip_edges(), row[1]])
	return out


## Integridad del vehículo: la media de sus piezas y de las dos orugas (o trenes de ruedas). Destruido: 0.
static func vehicle_integrity(model: VehicleDamageModel) -> float:
	if model.is_destroyed():
		return 0.0
	var total := 0.0
	var count := 0
	for component in model.layout.components:
		total += model.health_fraction(component.id)
		count += 1
	for track in 2:
		total += model.track_integrity_fraction(track)
		count += 1
	return total / maxi(count, 1)


## «Sargento Oleksandr Koval (Олександр Коваль) · A-SOL-4»: para la ayuda del ratón.
static func describe_soldier(unit: Soldier) -> String:
	if unit.identity == null:
		return unit.entity_id
	return "%s %s (%s) · %s" % [unit.identity.veterancy.rank().title, unit.identity.full_name(), unit.identity.native_name, unit.entity_id]


static func _of_soldiers(units: Array[Soldier], cover: CoverService, squads: SquadRoster) -> UnitReadout:
	var out := UnitReadout.new()
	var first := units[0]
	var squad := squads.squad_of(first.entity_id) if squads != null else null
	var same := squad != null
	var leader := squads.leader_of(squad) if squad != null else null
	# JUG-305: un soldado elegido solo muestra su nombre; un escuadrón, el de su líder.
	var named := first if units.size() == 1 or leader == null else leader
	out.name_label = "JEFE DE ESCUADRÓN" if named == leader else "SOLDADO"
	if named.identity != null:
		out.name_lines = PackedStringArray([named.identity.first_name, named.identity.last_name])
		out.rank = named.identity.veterancy.rank()
	else:
		out.name_lines.append(named.entity_id)
	var health := 0.0
	var rounds := 0
	var grenades := 0
	var smokes := 0
	var fastest := 0.0
	var holding := 0
	var under_fire := false
	for unit in units:
		same = same and squads.squad_of(unit.entity_id) == squad
		var fraction := clampf(unit.health.current / maxf(unit.health.max_health, 1.0), 0.0, 1.0)
		health += fraction
		rounds += unit.weapon.rounds_in_magazine
		grenades += unit.grenades
		smokes += unit.smoke_grenades
		fastest = maxf(fastest, GroundMath.flat(unit.velocity).length())
		holding += 1 if unit.fire_stance == Soldier.FireStance.HOLD_FIRE else 0
		under_fire = under_fire or unit.suppression.is_suppressed() or unit.fire_control.is_attacking or unit.fire_control.is_suppressing
		# JUG-305: con un escuadrón elegido el único nombre a la vista es el del líder; los demás van por número.
		var row := "Líder" if unit == leader else "Soldado %d" % (out.members.size() + 1)
		out.members.append([row, fraction, "%d" % unit.weapon.rounds_in_magazine,
			Hud.activity(unit, cover) if unit.is_capable() else unit.health.describe(), unit == leader, describe_soldier(unit) if unit == leader else row])
	var group := squad.display_name().to_upper() if same else ("INFANTERÍA" if units.size() > 1 else first.entity_id)
	out.title = "%s // %d SOLDADO%s" % [group, units.size(), "" if units.size() == 1 else "S"]
	out.integrity = health / units.size()
	out.ammo.append("%d en cargador" % rounds)
	out.ammo.append("%d gran. · %d humo" % [grenades, smokes])
	out.speed = "%.0f km/h" % (fastest * 3.6)
	if under_fire:
		out.status = "EN COMBATE"
		out.status_color = BmisTheme.RED
	elif holding == units.size():
		out.status = "ALTO EL FUEGO"
		out.status_color = BmisTheme.YELLOW
	else:
		out.status = "EN MARCHA" if fastest > 0.3 else "LISTO"
		out.status_color = BmisTheme.GREEN
	return out

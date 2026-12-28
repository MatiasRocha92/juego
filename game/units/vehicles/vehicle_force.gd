class_name VehicleForce
extends Node3D

## JUG-217: vehículos del juego principal (partida de un mapa del creador). Arma cada vehículo con su
## conductor (VehicleDriver, con la navegación de vehículos compartida) y su artillero (VehicleGunner),
## comparte proyectiles, vainas y daño por explosión, y recibe las órdenes de la selección del jugador
## (SelectionController / CommandInput): ir en formación, punto de paso, disparar a un punto, detener.
## No es IA: los vehículos solo hacen lo que se les ordena. Dibuja anillos y rutas de los seleccionados
## (VehicleOrderView); los botones y el estado los muestra el HUD BMIS (JUG-298).
## Quien cambia la geometría llama a `invalidate_area` (cráteres, casas, trincheras, objetos sueltos).
## JUG-225: B (CommandInput) o la tecla de la matriz bajan o suben la rampa trasera de los seleccionados.

signal message(text: String)

## Un clic a menos de esto (px) del vehículo en pantalla, o dentro de su silueta, lo señala.
const PICK_MIN_RADIUS_PX: float = 18.0

## JUG-301: de dónde sale la jerarquía de cada vehículo (null: sin jerarquías).
var identities: IdentityService
## JUG-266: deja las huellas de los vehículos (lo pone quien arma la partida; puede faltar).
var track_marker: VehicleTrackMarker
var vehicles: Array[TrackedVehicle] = []
var drivers: Dictionary[TrackedVehicle, VehicleDriver] = {}
var gunners: Dictionary[TrackedVehicle, VehicleGunner] = {}
## Bando de cada vehículo (TrackedVehicle no lo guarda).
var faction_by_vehicle: Dictionary[TrackedVehicle, String] = {}
var selected: Array[TrackedVehicle] = []
## Bando que manda el jugador: solo esos se pueden seleccionar.
var controlled_faction_id: String = "A"
var navigation := VehicleNavigation.new()
var view := VehicleOrderView.new()
var projectiles := VehicleProjectiles.new()
var cases := CaseEjector.new()
var blast_damage := VehicleBlastDamage.new()
## JUG-286: misiles en vuelo, y si el próximo clic derecho marca un blanco para el misil.
var missiles := MissileProjectiles.new()
## JUG-296: por qué se negó el último misil ("" si salió la orden).
var last_missile_refusal: String = ""
var missile_aiming: bool = false
## JUG-280: voltea y aplasta los árboles chicos (sin `breaker` no hace nada).
var tree_pusher := VehicleTreePusher.new()
var sound: SoundService
## JUG-216: humo de la escaramuza (vista) y su dibujo volumétrico; se pasan a cada vehículo nuevo.
var smoke: SmokeService
var smoke_volumes: SmokeVolumes
## JUG-226: lo sólido del mapa (chispas y restos de los daños chocan con él) y el dibujo de daños del mapa
## (VehicleDamageEffects de JUG-227, uno por mapa: lo crea esta fuerza en `setup`).
var solids: SolidField
var damage_effects: VehicleDamageEffects

var _height: Callable
var _cases_ready: bool = false
var _cases_by_weapon: Dictionary = {}
## JUG-258: la cobertura de la partida, para los que bajan.
var cover: CoverService
## JUG-298: atención a heridos y despachador (con los dos, los vehículos que lo admiten evacúan heridos) y los soldados
## de la partida (() -> Array[Soldier]).
var care: CasualtyCare
var dispatcher: CommandDispatcher
var soldiers: Callable


## `bounds`: rectángulo del mapa (x, z); `height`: (x, z) -> y del terreno sin edificios.
func setup(explosions: ExplosionService, bounds: Rect2, height: Callable, sound_service: SoundService = null) -> void:
	_height = height
	sound = sound_service
	navigation.setup(get_world_3d(), bounds, height)
	view.name = "OrderView"
	view.ground_height = height
	add_child(view)
	projectiles.name = "VehicleProjectiles"
	projectiles.explosions = explosions
	add_child(projectiles)
	projectiles.faction_of = func(id: String) -> String:
		for v in vehicles:
			if is_instance_valid(v) and v.entity_id == id:
				return faction_by_vehicle.get(v, "")
		return ""
	missiles.name = "Missiles"
	missiles.explosions = explosions
	if smoke_volumes != null and not smoke_volumes.volumes.is_empty():
		missiles.smoke_volumes = smoke_volumes
	add_child(missiles)
	cases.name = "Cases"
	add_child(cases)
	blast_damage.name = "VehicleBlastDamage"
	add_child(blast_damage)
	tree_pusher.name = "TreePusher"
	tree_pusher.vehicles = vehicles
	add_child(tree_pusher)
	if explosions != null:
		blast_damage.setup(explosions)
	damage_effects = VehicleDamageEffects.new()
	damage_effects.name = "VehicleDamageEffects"
	if smoke_volumes != null and not smoke_volumes.volumes.is_empty():
		damage_effects.smoke_volumes = smoke_volumes
	damage_effects.solids = solids
	add_child(damage_effects)
	blast_damage.set_effects(damage_effects)


## Agrega un vehículo de `definition` apoyado en `ground_point` mirando a `yaw` (rad).
func spawn(definition: VehicleDefinition, ground_point: Vector3, yaw: float, id: String, faction_id: String) -> TrackedVehicle:
	var v := TrackedVehicle.create(definition, id)
	v.name = id
	add_child(v)
	v.debris_parent = self
	v.place_on_ground(ground_point, yaw)
	blast_damage.register(v)
	if v.gun != null:
		v.gun.projectiles = projectiles
		v.gun.cases = _cases_for(definition.main_gun, v.rig.case_scene)
		v.gun.fired.connect(_on_fired.bind(v))
	for extra in v.extra_guns():
		extra.projectiles = projectiles
	if v.missile_launcher != null:
		v.missile_launcher.projectiles = missiles
		v.missile_launcher.registry = missiles.registry
		v.missile_launcher.faction_id = faction_id
		missiles.warm_up(v.missile_launcher.definition)
		v.missile_launcher.refused.connect(func(reason: String) -> void: message.emit("[VEH] %s, %s: %s" % [id, definition.missile.short_name, reason]))
		v.missile_launcher.impacted.connect(func(result: Dictionary) -> void:
			message.emit("[VEH] %s, %s: %s" % [id, definition.missile.short_name, result.get("outcome_name", "impacto")]))
	if smoke != null:
		v.set_smoke_services(smoke, smoke_volumes if smoke_volumes != null and not smoke_volumes.volumes.is_empty() else null)
	vehicles.append(v)
	if track_marker != null:
		track_marker.register(v)
	if sound != null:
		sound.register_vehicle(v)
	faction_by_vehicle[v] = faction_id
	if identities != null:
		v.veterancy = identities.vehicle_veterancy(faction_id)
	navigation.vehicles.append(v)
	# La navegación es de todos: cuenta con voltear un árbol solo si todos pueden.
	navigation.pushable = func(body: Node) -> bool: return tree_pusher.breaker != null and vehicles.all(func(each: TrackedVehicle) -> bool: return not is_instance_valid(each) or TreeBreaker.is_pushable(body, each.definition))
	var driver := VehicleDriver.attach(v, navigation)
	drivers[v] = driver
	driver.stuck.connect(func(_point: Vector3, reason: String) -> void: message.emit("[VEH] %s atascado: %s" % [id, reason]))
	gunners[v] = VehicleGunner.attach(v)
	if v.crew != null:
		v.crew.dismount_group.cover = cover
		if definition.medical_evacuation and care != null and dispatcher != null:
			var medevac := VehicleMedevac.new()
			medevac.name = "Medevac"
			v.crew.add_child(medevac)
			medevac.setup(v, faction_id, care, dispatcher, soldiers)
			medevac.message.connect(func(text: String) -> void: message.emit(text))
			v.crew.medevac = medevac
	return v


## Vainas de cada arma (cada calibre tiene su malla): la primera usa `cases`.
func _cases_for(weapon: VehicleWeaponDefinition, model_path: String) -> CaseEjector:
	if not _cases_by_weapon.has(weapon):
		var ejector := cases
		if _cases_ready:
			ejector = CaseEjector.new()
			ejector.name = "Cases_%s" % weapon.weapon_id
			add_child(ejector)
		ejector.setup(weapon, model_path)
		_cases_ready = true
		_cases_by_weapon[weapon] = ejector
	return _cases_by_weapon[weapon]


## JUG-291, JUG-292: pasa los de `list` a su siguiente arma o munición (explosiva, perforante, coaxial, lanzagranadas, en ronda).
func cycle_weapon(list: Array[TrackedVehicle]) -> void:
	for v in list:
		if is_instance_valid(v) and v.weapon_choices() > 1:
			gunners[v].cancel()
			v.cycle_weapon()


## JUG-291: qué puerta lateral usan: automático, izquierda, derecha, las dos (en ronda).
func cycle_doors(list: Array[TrackedVehicle]) -> void:
	var mode := -1
	for v in list:
		if not is_instance_valid(v) or not v.ramp is VehicleSideDoors:
			continue
		var doors := v.ramp as VehicleSideDoors
		if mode < 0:
			mode = (doors.door_mode + 1) % VehicleSideDoors.MODE_NAMES.size()
		doors.set_door_mode(mode)


## Los que el jugador puede seleccionar (los de su bando).
func selectable() -> Array[TrackedVehicle]:
	var list: Array[TrackedVehicle] = []
	for v in vehicles:
		if is_instance_valid(v) and faction_by_vehicle.get(v, "") == controlled_faction_id:
			list.append(v)
	return list


func set_selected(list: Array[TrackedVehicle]) -> void:
	selected.assign(list)
	missile_aiming = missile_aiming and not list.is_empty()


## Ir a `point` (con `queue`, como punto de paso); varios, en formación. Devuelve el lugar de cada uno.
func order_move(list: Array[TrackedVehicle], point: Vector3, queue: bool = false) -> PackedVector3Array:
	_stop_loading(list, "el vehículo se va")
	return VehicleFormation.order_move(list, drivers, point, queue, _height)


## Apuntar y disparar a `point` (un tiro o una ráfaga corta según la cadencia).
func order_fire(list: Array[TrackedVehicle], point: Vector3) -> bool:
	for v in list:
		gunners[v].fire_at(point)
	return not list.is_empty()


## JUG-286: M o el botón: levanta las cajas TOW y espera el clic derecho sobre el blanco; otra vez, cancela y las baja.
func toggle_missile_aim(list: Array[TrackedVehicle]) -> bool:
	var able := list.filter(func(v: TrackedVehicle) -> bool: return is_instance_valid(v) and v.missile_launcher != null)
	missile_aiming = not missile_aiming and not able.is_empty()
	for v: TrackedVehicle in able:
		if missile_aiming:
			drivers[v].stop()
			v.missile_launcher.raise()
		elif v.missile_launcher.missile == null:
			gunners[v].cancel()
			v.missile_launcher.stow()
	return missile_aiming


## JUG-286: un misil (uno por orden) contra el vehículo `target` o el punto: tira el primero de `list` que puede.
func order_missile(list: Array[TrackedVehicle], point: Vector3, target: TrackedVehicle = null) -> bool:
	missile_aiming = false
	last_missile_refusal = ""
	var reason := "ningún vehículo con misiles"
	var follower: TrackedVehicle = null
	for v in list:
		if not is_instance_valid(v) or v.missile_launcher == null:
			continue
		reason = v.missile_launcher.refusal_for(point, target)
		if reason.is_empty():
			drivers[v].stop()
			return gunners[v].fire_missile(point, target)
		if follower == null:
			follower = v
	# JUG-290: aunque no se pueda tirar ahora, la torreta queda siguiendo al vehículo marcado.
	if follower != null and target != null:
		gunners[follower].follow(target)
	last_missile_refusal = reason
	message.emit("[VEH] Misil: %s" % reason)
	return false


## JUG-299: el jugador toma la mira de `v`: deja de marcar el blanco del misil (la marcha ordenada sigue).
func take_over(v: TrackedVehicle) -> void:
	missile_aiming = false
	gunners[v].hand_over()


## JUG-299: el jugador toma la conducción de `v`: manda sobre lo que estuviera haciendo.
func on_wheel_taken(v: TrackedVehicle) -> void:
	_stop_loading([v] as Array[TrackedVehicle], "el jugador maneja el vehículo")


func order_stop(list: Array[TrackedVehicle]) -> void:
	for v in list:
		drivers[v].stop()
		gunners[v].cancel()


## JUG-216: salva de granadas de humo de los vehículos de `list`. Devuelve cuántos dispararon.
func order_smoke(list: Array[TrackedVehicle]) -> int:
	var fired := 0
	for v in list:
		if v.smoke_launcher != null and v.fire_smoke_grenades():
			fired += 1
	return fired


## JUG-216: prende el humo de motor si alguno de `list` lo tenía apagado; si no, lo apaga en todos.
## Devuelve el estado pedido.
func order_engine_smoke(list: Array[TrackedVehicle]) -> bool:
	var turn_on := false
	for v in list:
		if v.smoke_launcher != null and not v.smoke_launcher.engine_smoke_on:
			turn_on = true
	for v in list:
		if v.smoke_launcher != null:
			v.set_engine_smoke(turn_on)
	return turn_on


## JUG-225: baja la rampa trasera si alguno de `list` la tiene cerrada o subiendo; si no, la sube en todos.
## Devuelve true si ahora bajan.
func order_ramp(list: Array[TrackedVehicle]) -> bool:
	_stop_loading(list, "se pidió la rampa")
	var lower := false
	for v in list:
		if is_instance_valid(v) and v.ramp != null and (v.ramp.is_closed() or v.ramp.state == VehicleRamp.State.RAISING):
			lower = true
	for v in list:
		if is_instance_valid(v) and v.ramp != null:
			if lower:
				v.open_ramp()
			else:
				v.close_ramp()
	return lower


## JUG-226: evacuar los vehículos de `list` (los ocupantes capaces bajan por la rampa y las escotillas); si alguno
## ya evacúa, se cancela en todos. Devuelve true si empezó alguna evacuación.
func order_evacuate(list: Array[TrackedVehicle]) -> bool:
	var cancel := false
	for v in list:
		if is_instance_valid(v) and v.crew != null and v.crew.is_evacuating():
			cancel = true
	var started := false
	for v in list:
		if not is_instance_valid(v):
			continue
		if cancel:
			v.cancel_evacuation()
		elif v.evacuate():
			started = true
	return started


## JUG-258: con pasajeros adentro, bajan (abanico detrás de la rampa); si no, suben los que bajaron de cada vehículo.
## Devuelve cuántos bajan o suben.
func order_dismount(list: Array[TrackedVehicle]) -> int:
	_stop_loading(list, "se pidió bajar o subir gente")
	var inside := false
	for v in list:
		if is_instance_valid(v) and v.crew != null and passengers_inside(v) > 0:
			inside = true
	var total := 0
	for v in list:
		if is_instance_valid(v) and v.crew != null:
			total += v.crew.dismount() if inside else v.crew.embark()
	message.emit("[VEH] %s: %d" % ["desembarcan" if inside else "embarcan", total])
	return total


## JUG-258: `riders` suben a `v` (del mismo bando): caminan a la rampa y entran de a uno hasta llenar los asientos.
func order_embark(v: TrackedVehicle, riders: Array[Soldier]) -> int:
	if not is_instance_valid(v) or v.crew == null:
		return 0
	_stop_loading([v] as Array[TrackedVehicle], "suben otros")
	var own: Array[Soldier] = []
	for s in riders:
		if s != null and s.faction_id == faction_by_vehicle.get(v, ""):
			own.append(s)
	var n := v.crew.embark_soldiers(own)
	message.emit("[VEH] %d suben a %s%s" % [n, v.entity_id, "" if n == own.size() else " (no hay asiento para todos)"])
	return n


## JUG-298: evacuación médica de los vehículos de `list` que la admiten; si alguno ya está en eso, la corta en todos.
## Devuelve cuántos empezaron.
func order_medevac(list: Array[TrackedVehicle]) -> int:
	var able: Array[VehicleMedevac] = []
	for v in list:
		if is_instance_valid(v) and v.crew != null and v.crew.medevac != null:
			able.append(v.crew.medevac)
	if able.any(func(m: VehicleMedevac) -> bool: return m.is_active()):
		for medevac in able:
			medevac.cancel()
		return 0
	var started := 0
	for medevac in able:
		var reason := medevac.start()
		if reason.is_empty():
			started += 1
			if medevac.is_loading():
				drivers[medevac.vehicle].stop()
		else:
			message.emit("[MED] %s: %s" % [medevac.vehicle.entity_id, reason])
	return started


## Otra orden del jugador manda sobre la carga de heridos en curso (lo que ya está a bordo se sigue atendiendo cuando
## se vuelva a pedir).
func _stop_loading(list: Array[TrackedVehicle], reason: String) -> void:
	for v in list:
		if is_instance_valid(v) and v.crew != null and v.crew.medevac != null and v.crew.medevac.is_loading():
			v.crew.medevac.cancel(reason)


## JUG-258: los de afuera siguen al vehículo en dos filas cuando anda (o se quedan en sus puestos).
func toggle_escort(list: Array[TrackedVehicle]) -> bool:
	var on := true
	for v in list:
		if is_instance_valid(v) and v.crew != null:
			on = not v.crew.dismount_group.escort_enabled
			break
	for v in list:
		if is_instance_valid(v) and v.crew != null:
			v.crew.dismount_group.escort_enabled = on
	return on


func passengers_inside(v: TrackedVehicle) -> int:
	var n := 0
	for role: String in v.crew.occupants:
		if role.begins_with("passenger_") and v.crew.is_capable(role):
			n += 1
	return n


## JUG-253: reparar las orugas en el campo (quietos; lleva el tiempo de la ficha). Devuelve si alguno empezó; el
## motivo de los que no queda en su modelo de daño (`last_repair_failure`, lo muestra el panel de daño).
func order_repair(list: Array[TrackedVehicle]) -> bool:
	var started := false
	for v in list:
		if is_instance_valid(v) and v.damage_model != null and v.damage_model.start_track_repair().is_empty():
			started = true
	return started


## La geometría cambió en `area`: los vehículos vuelven a evaluar la zona y recalculan sus rutas.
func invalidate_area(area: AABB) -> void:
	navigation.invalidate_area(area)


## Vehículo de `candidates` bajo `screen_pos` (silueta proyectada del casco), o null.
static func pick(camera: Camera3D, candidates: Array[TrackedVehicle], screen_pos: Vector2) -> TrackedVehicle:
	var best: TrackedVehicle = null
	var best_distance := INF
	for v in candidates:
		if not is_instance_valid(v) or camera.is_position_behind(v.global_position):
			continue
		var center := v.global_position + v.global_transform.basis.y * 0.6
		var center_px := camera.unproject_position(center)
		var reach := 0.0
		var half_length := v.definition.hull_length * 0.5
		var half_width := v.definition.hull_width * 0.5
		for corner: Vector3 in [Vector3(half_width, 0.0, half_length), Vector3(-half_width, 0.0, half_length),
				Vector3(half_width, 0.0, -half_length), Vector3(-half_width, 0.0, -half_length)]:
			reach = maxf(reach, center_px.distance_to(camera.unproject_position(v.global_transform * corner)))
		var distance := screen_pos.distance_to(center_px)
		# El casco es más largo que ancho: se acepta hasta el 70 % del alcance de las esquinas.
		if distance <= maxf(reach * 0.7, PICK_MIN_RADIUS_PX) and distance < best_distance:
			best = v
			best_distance = distance
	return best


## Vehículos de `candidates` cuyo centro cae en `rect` (pantalla).
static func in_rect(camera: Camera3D, candidates: Array[TrackedVehicle], rect: Rect2) -> Array[TrackedVehicle]:
	var list: Array[TrackedVehicle] = []
	for v in candidates:
		if is_instance_valid(v) and not camera.is_position_behind(v.global_position) \
				and rect.has_point(camera.unproject_position(v.global_position)):
			list.append(v)
	return list


func _process(_delta: float) -> void:
	view.update_view(vehicles, selected, drivers)


## JUG-251: el sonido del disparo (y del motor, orugas, lanzahumos y daño) lo pone SoundService.register_vehicle.
func _on_fired(_muzzle: Transform3D, _direction: Vector3, _shooter: TrackedVehicle) -> void:
	pass


## JUG-297: lo que hace `v` ahora, en renglones (HUD BMIS): la marcha, la torreta y la rampa o las puertas.
func activity_lines(v: TrackedVehicle) -> PackedStringArray:
	var lines := PackedStringArray([status_text(v)])
	if gunners[v].status != VehicleGunner.Status.IDLE:
		lines.append("torreta: %s" % gunners[v].status_name())
	if v.ramp != null and not v.ramp.is_closed():
		lines.append("%s: %s" % ["puertas" if v.ramp is VehicleSideDoors else "rampa", v.ramp.state_name()])
	if v.crew != null and v.crew.medevac != null and v.crew.medevac.is_active():
		lines.append(v.crew.medevac.status_text())
	return lines


## Estado de la orden de `v` en pocas palabras (panel y pruebas).
func status_text(v: TrackedVehicle) -> String:
	var driver := drivers[v]
	if driver.status == VehicleDriver.Status.MOVING:
		if driver.is_planning():
			return "calculando ruta"
		if driver.recovering:
			return "trabado, reintenta"
		return "%s, faltan %.0f m" % ["cede el paso" if driver.yielding else "yendo", driver.remaining_distance()]
	if driver.status == VehicleDriver.Status.STUCK:
		return "atascado: %s" % driver.failure_reason
	return driver.status_name()

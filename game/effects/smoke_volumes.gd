class_name SmokeVolumes
extends Node3D

## JUG-123 (D317): reparte las explosiones entre volúmenes de fluido (SmokeFluid). Una explosión dentro de
## un volumen activo (lejos de su borde) suma su humo a ese; si no, toma uno libre o crea otro.
## JUG-127 (D321): antes había 3 y la cuarta explosión lejos borraba el humo de la más vieja. Ahora se
## crean hasta MAX_VOLUMES (unos 31 MB de GPU cada uno); con todos ocupados, la explosión se suma al
## volumen activo más cercano que la contenga, y solo si ninguno la contiene se recicla el que menos dura (JUG-326).
## Sin GPU no crea nada (`SmokeFluid.available()`).

const POOL: int = 5
const MAX_VOLUMES: int = 10
const EDGE_MARGIN_M: float = 8.0

var solids: SolidField
var volumes: Array[SmokeFluid] = []
## JUG-218: chispas naranjas en la boca de los botes de humo (solo con GPU).
var sparks: SmokeSparks
## JUG-136 (D330): color del polvo del suelo en un punto (Vector3 → Color; GroundDust.at con el mapa). Sin
## asignar: el color de siempre.
var ground_dust: Callable
## JUG-222: cuerpos que empujan el humo al moverse dentro de un volumen: soldados (del registro, si lo
## asigna el mapa) y vehículos (se anotan con `register_vehicle`). Solo se leen (presentación).
var registry: EntityRegistry
var vehicles: Array[TrackedVehicle] = []
## JUG-229: cuerpos de un solo cuadro (add_frame_body): [punta, punta, radio, velocidad].
var _frame_bodies: Array[Array] = []
## Empuje de cuerpos y onda del cañón encendidos (las herramientas lo apagan para comparar).
static var push_bodies: bool = true
## Ondas de boca vivas: [volumen, boca, dirección, edad].
var _blasts: Array[Array] = []
## Cuánto dura la onda de la boca (s).
const BLAST_SECONDS: float = 0.35
## JUG-224: humo de los gases de la boca al disparar (las herramientas lo apagan para comparar).
static var muzzle_smoke: bool = true
## JUG-224: más lejos de la cámara que esto (m), el humo de boca no abre un volumen nuevo (sí usa uno activo).
const MUZZLE_SMOKE_NEW_VOLUME_M: float = 140.0
var _muzzle_shots: int = 0
var _ground_ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.DOWN, 1)

## JUG-222: más lentos que esto (m/s) cuentan como quietos (pared con velocidad 0; JUG-223). Como mucho
## SmokeFluid.MAX_BODIES por volumen.
const BODY_MIN_SPEED: float = 0.3
## Vehículo (JUG-222/223): cápsula a lo largo del casco: medio largo del eje (m), radio y alto del eje (6,6 × 3,2
## × 3 m). JUG-224: el fluido ya usa `vehicle_capsules` (casco y torreta); quedan para tools/probe_smoke_mass.gd.
const VEHICLE_HALF_LENGTH_M: float = 1.7
const VEHICLE_RADIUS_M: float = 1.6
const VEHICLE_AXIS_HEIGHT_M: float = 1.4
## JUG-224: torreta en el fluido: radio y cuánto llega su eje adelante y atrás del aro (m).
const TURRET_RADIUS_M: float = 0.6
const TURRET_FRONT_M: float = 0.9
const TURRET_BACK_M: float = 0.6
## Soldado: cápsula de pie de 0,45 a 1,4 m de alto con 0,55 m de radio (1,1 m de ancho y 1,95 m de alto).
## Más ancha que el cuerpo (con brazos, equipo y fusil ~0,6 m) a propósito: detrás de un cuerpo que corre el
## aire se despega y la zona que arrastra es ~1,5–2 veces su ancho, y con la rejilla de 0,5 m hace falta
## que ocupe al menos dos celdas de ancho para que el aire lo rodee y quede estela.
const SOLDIER_LOW_M: float = 0.45
const SOLDIER_HIGH_M: float = 1.4
const SOLDIER_RADIUS_M: float = 0.55
## JUG-223: agachado, la cápsula llega hasta acá.
const SOLDIER_CROUCH_HIGH_M: float = 0.95


func setup(solid_field: SolidField) -> void:
	solids = solid_field
	if not SmokeFluid.available():
		return
	sparks = SmokeSparks.new()
	sparks.name = "SmokeSparks"
	add_child(sparks)
	for i in POOL:
		_new_volume()


## JUG-136 (D330): rejilla fina (0,375 m) o la de siempre (0,5 m). Borra el humo que haya y rehace los
## volúmenes con la rejilla nueva.
func set_fine_grid(on: bool) -> void:
	if on == SmokeFluid.fine_grid():
		return
	for v in volumes:
		v.queue_free()
	volumes.clear()
	SmokeFluid.use_fine_grid(on)
	if not SmokeFluid.available():
		return
	for i in POOL:
		_new_volume()


func _new_volume() -> SmokeFluid:
	var v := SmokeFluid.new()
	v.solids = solids
	add_child(v)
	volumes.append(v)
	return v


func add_blast(at: Vector3, charge_kg: float, jets: Array[Vector3], spread: float = 1.0,
		dust_color: Color = SmokeFluid.DEFAULT_DUST, extras: Dictionary = {}) -> void:
	var chosen := _volume_for(at)
	if chosen != null:
		chosen.add_blast(at, charge_kg, jets, spread, dust_color, extras)


## JUG-287: explosión de misil: fuego y humo oscuro (SmokeFluid.add_missile_blast).
func add_missile_blast(at: Vector3, charge_kg: float, incoming: Vector3, passes_through: bool) -> void:
	var chosen := _volume_for(at)
	if chosen != null:
		chosen.add_missile_blast(at, charge_kg, incoming, passes_through, dust_color_at(at))


## JUG-287: onda de polvo a ras del suelo en `ground`, de `from_m` a `radius_m`, con `amount` de polvo y `tall` de alto
## (1: los de la artillería).
func add_dust_wave(ground: Vector3, radius_m: float, amount: float, from_m: float, tall: float) -> void:
	var chosen := _volume_for(ground + Vector3.UP * 0.5)
	if chosen != null:
		chosen.add_shock_front(ground, radius_m, amount, dust_color_at(ground), from_m, tall)


## JUG-262: estallido en el aire en `at` sobre `ground` (SmokeFluid.add_airburst).
func add_airburst(at: Vector3, ground: Vector3, charge_kg: float, dust_color: Color, hits: PackedVector3Array,
		mushroom: float = 0.0) -> void:
	var chosen := _volume_for(ground)
	if chosen != null:
		chosen.add_airburst(at, ground, charge_kg, dust_color, hits, mushroom)


## JUG-136: color del polvo de tierra en `point` (el del suelo).
func dust_color_at(point: Vector3) -> Color:
	if ground_dust.is_valid():
		return ground_dust.call(point)
	return SmokeFluid.DEFAULT_DUST


## Polvo de lo que se rompe (StructureService.dust_sink): `cells` celdas de 0,25 m rotas.
func add_dust(at: Vector3, color: Color, cells: int) -> void:
	# El polvo es poco: vale cualquier volumen activo que lo contenga, aunque esté cerca del borde.
	var chosen := _volume_for(at, 1.0)
	if chosen != null:
		# JUG-136: la parte de polvo pesado, del color del material roto, aclarado (molido es más claro).
		chosen.add_dust(at, cells, Color(color.r, color.g, color.b).lerp(GroundDust.MASONRY, 0.5))


## JUG-132: bocanada de tierra donde cae un terrón (`size` m). Solo en un volumen activo que la contenga:
## no crea ni recicla volúmenes por un terrón.
func add_earth_puff(at: Vector3, size: float) -> void:
	for vol in volumes:
		if vol.active and vol.contains(at, 1.0):
			vol.add_earth_puff(at, size, dust_color_at(at))
			return


## JUG-138 (D332): granada de humo encendida en `at` (el suelo) durante `seconds`: el humo blanco sale
## del bote en el fluido (choca con paredes, llena habitaciones, sale por los huecos, lo lleva el viento).
## Es el dibujo de SmokeService (`visual_sink`); lo que tapa la vista lo sigue decidiendo SmokeService.
## JUG-218: un volumen nuevo para el bote se corre más viento abajo (la pluma mide ~40 m) y la boca del bote
## echa chispas (`sparks`).
func add_smoke_grenade(at: Vector3, seconds: float) -> void:
	var chosen := _volume_for(at, EDGE_MARGIN_M, SmokeFluid.PLUME_SHIFT)
	if chosen != null:
		var yaw := chosen.add_smoke_source(at, seconds)
		if sparks != null:
			sparks.add(at, yaw, seconds)


## JUG-216: granada de humo de un vehículo estallando en el aire en `at` (su carga cae en `ground` y sigue
## humeando `seconds`; `along`: dirección de la cortina). Va al volumen activo que la contenga (margen de
## 1 m): con `prepare_area` antes de la salva, toda la cortina cae en el mismo volumen.
## JUG-219: `ground_source` false (fósforo blanco): sin bote en el suelo; el humo de abajo lo echan los
## pedazos que caen (`add_burning_piece`).
func add_smoke_burst(at: Vector3, ground: Vector3, seconds: float, radius_m: float, along: Vector3 = Vector3.ZERO,
		ground_source: bool = true) -> void:
	var chosen := _volume_for(ground, 1.0)
	if chosen != null:
		chosen.add_smoke_burst(at, ground, seconds, radius_m, along, ground_source)


## JUG-219: foco de fósforo blanco ardiendo en el suelo en `at` durante `seconds`: humo blanco como el de un
## bote (la misma pluma pesada que lleva el viento), sin chispas naranjas. Va al volumen que lo contenga
## (la cortina ya preparó uno con `prepare_area`); si no hay, como una granada de mano.
func add_burning_piece(at: Vector3, seconds: float) -> void:
	for v in volumes:
		if v.active and v.contains(at, 1.0):
			v.add_smoke_source(at, seconds)
			v.phosphorus = true
			return
	var chosen := _volume_for(at, EDGE_MARGIN_M, SmokeFluid.PLUME_SHIFT)
	if chosen != null:
		chosen.add_smoke_source(at, seconds)
		chosen.phosphorus = true


## JUG-219: estela de un pedazo de fósforo que vuela por `at` a `velocity`: una bocanada blanca chica
## (JUG-220: 0,45 m, antes 0,7: estelas finas, no tubos de algodón). Solo
## en un volumen activo que lo contenga (fuera de él no se dibuja la estela).
func add_wp_trail(at: Vector3, velocity: Vector3, amount: float) -> void:
	for v in volumes:
		if v.active and v.contains(at, 0.5):
			v.add_white_puff(at, 0.45, amount, velocity * 0.25)
			return


## JUG-216: deja un volumen activo centrado en `center` (el centro de una cortina que está por formarse):
## sirve el activo que ya lo tenga cerca de su medio; si no, uno libre, uno nuevo o el más viejo, colocado
## de modo que su centro (que SmokeFluid.place corre a favor del viento) quede en `center`.
func prepare_area(center: Vector3) -> void:
	if volumes.is_empty():
		return
	var half := SmokeFluid.size_m().x * 0.5
	for v in volumes:
		if v.active and v.contains(center, half - 4.0):
			return
	var chosen: SmokeFluid = null
	for v in volumes:
		if not v.active:
			chosen = v
			break
	if chosen == null and volumes.size() < MAX_VOLUMES:
		chosen = _new_volume()
	if chosen == null:
		chosen = volumes[0]
		for v in volumes:
			if v.left() < chosen.left():
				chosen = v
		chosen.deactivate()
	var flat_wind := Vector3(SmokeFluid.DEFAULT_WIND.x, 0.0, SmokeFluid.DEFAULT_WIND.z)
	var shift := flat_wind.normalized() * SmokeFluid.size_m().x * 0.18 if flat_wind.length() > 0.01 else Vector3.ZERO
	chosen.place(center - shift)


## JUG-137: golpe de un pedazo de tierra que cae sin dibujarse (EjectaImpacts.impact_sink). Como las
## bocanadas: solo en un volumen activo que lo contenga.
func add_impact_dust(at: Vector3, size: float, velocity: Vector3) -> void:
	for vol in volumes:
		if vol.active and vol.contains(at, 1.0):
			vol.add_impact_dust(at, size, velocity, dust_color_at(at))
			return


## JUG-227: volumen para el humo de un fuego en `at` (VehicleDamageEffects): el activo que lo contenga; si no hay y
## `may_open`, uno libre, nuevo o el más viejo (como una explosión); si no, null.
func fire_volume(at: Vector3, may_open: bool) -> SmokeFluid:
	for v in volumes:
		if v.active and v.contains(at, EDGE_MARGIN_M * 0.5):
			return v
	return _volume_for(at) if may_open else null


func _volume_for(at: Vector3, margin: float = EDGE_MARGIN_M, shift: float = 0.18) -> SmokeFluid:
	if volumes.is_empty():
		return null
	var chosen: SmokeFluid = null
	for v in volumes:
		if v.active and v.contains(at, margin):
			chosen = v
			break
	if chosen == null:
		for v in volumes:
			if not v.active:
				chosen = v
				break
	if chosen == null and volumes.size() < MAX_VOLUMES:
		chosen = _new_volume()
	if chosen == null:
		# Todos ocupados: al más cercano que la contenga (aunque quede cerca de su borde).
		var best := INF
		for v in volumes:
			var d := (v.corner + v.size_m() * 0.5).distance_to(at)
			if v.contains(at, 0.0) and d < best:
				best = d
				chosen = v
	if chosen == null:
		chosen = volumes[0]
		for v in volumes:
			if v.left() < chosen.left():
				chosen = v
		chosen.deactivate()
	if not chosen.active:
		chosen.place(at, shift)
	return chosen


## JUG-229: cuerpo de un solo cuadro (cápsula de `from` a `to`, mundo, con `radius_m` y `velocity`): un pedazo
## grande que vuela de un vehículo que explotó (VehicleDamageEffects). En el próximo _process entra en el fluido
## como los vehículos y soldados (empuja y arrastra el humo con su estela) y se olvida; hay que volver a darlo
## cada cuadro. Como mucho SmokeFluid.MAX_BODIES por cuadro (los demás se ignoran).
func add_frame_body(from: Vector3, to: Vector3, radius_m: float, velocity: Vector3) -> void:
	if _frame_bodies.size() < SmokeFluid.MAX_BODIES:
		_frame_bodies.append([from, to, radius_m, velocity])


## Cuerpos de un cuadro pendientes (pruebas).
func frame_body_count() -> int:
	return _frame_bodies.size()


## JUG-222: el vehículo empuja el humo cuando anda dentro de un volumen (lo llama TrackedVehicle).
func register_vehicle(vehicle: TrackedVehicle) -> void:
	if not vehicles.has(vehicle):
		vehicles.append(vehicle)


## JUG-222: onda de la boca de un cañón (señal VehicleGun.fired): al volumen activo que la contenga; se
## repite BLAST_SECONDS apagándose (un solo cuadro lo borra la presión del fluido).
## JUG-224: además, con `muzzle_smoke`, el humo de los gases en cruz y hacia adelante y el polvo que levanta del
## suelo (SmokeFluid.add_muzzle_smoke). El humo sí abre o toma un volumen (como una explosión). Se llama en el
## paso de física (la señal sale de VehicleGun.physics_step): la consulta del suelo es segura ahí.
func add_muzzle_blast(muzzle: Transform3D, direction: Vector3) -> void:
	if muzzle_smoke and SmokeFluid.available():
		var fluid := _muzzle_volume(muzzle.origin)
		if fluid != null:
			var ground := muzzle_ground(muzzle.origin, direction)
			var color := dust_color_at(ground) if ground.is_finite() else SmokeFluid.DEFAULT_DUST
			_muzzle_shots += 1
			fluid.add_muzzle_smoke(muzzle.origin, direction, ground, color, hash(muzzle.origin) + _muzzle_shots)
	if not push_bodies:
		return
	for v in volumes:
		if v.active and v.contains(muzzle.origin, 0.5):
			_blasts.append([v, muzzle.origin, direction.normalized(), 0.0])
			return


## JUG-224: volumen para el humo de boca: el activo que la contenga; si no hay, uno nuevo solo si la boca está a
## menos de MUZZLE_SMOKE_NEW_VOLUME_M de la cámara (lejos, un volumen entero por el humo de un tiro no vale lo que
## cuesta: ~1,3 ms por cuadro con ventana; PLANIFICACION-NUEVA §9). Sin cámara, como cerca.
func _muzzle_volume(at: Vector3) -> SmokeFluid:
	for v in volumes:
		if v.active and v.contains(at, EDGE_MARGIN_M * 0.5):
			return v
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null and camera.global_position.distance_to(at) > MUZZLE_SMOKE_NEW_VOLUME_M:
		return null
	return _volume_for(at)


## JUG-224: punto del suelo (mundo, capa 1) debajo de la boca y un poco adelante del tiro, a menos de
## SmokeFluid.MUZZLE_DUST_HEIGHT_M + 1 m; INF si no hay (o fuera del árbol).
func muzzle_ground(at: Vector3, direction: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var flat := Vector3(direction.x, 0.0, direction.z)
	var start := at + (flat.normalized() * 1.5 if flat.length_squared() > 0.001 else Vector3.ZERO)
	_ground_ray.from = start
	_ground_ray.to = start + Vector3.DOWN * (SmokeFluid.MUZZLE_DUST_HEIGHT_M + 1.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_ray)
	return hit["position"] if not hit.is_empty() else Vector3.INF


## JUG-288 (D550): tope de pasos por cuadro entre todos los volúmenes (con cinco nubes coincidían hasta diez: un cuadro de
## 40 ms). JUG-326 (D640): el tope sigue al tiempo del cuadro (con 3 fijos, a 30 cuadros y diez nubes el humo iba a un tercio
## de su velocidad: la «cámara lenta») y van primero las que recién recibieron algo; el resto, por atraso.
const STEPS_PER_SECOND: float = 280.0
const MIN_FRAME_STEPS: int = 3
const MAX_FRAME_STEPS: int = 8
const FRESH_SECONDS: float = 2.0


static func frame_steps(delta: float) -> int:
	return clampi(ceili(delta * STEPS_PER_SECOND), MIN_FRAME_STEPS, MAX_FRAME_STEPS)


## JUG-328: muestras por píxel del humo y paso mínimo (m): una nube sola, todo el detalle; con CROWD o más (encimadas, la
## de adelante tapa a las otras), dos tercios. Cambia de a poco para que no se note.
const CROWD: int = 3
const ALONE_STEPS: float = 96.0
const CROWD_STEPS: float = 64.0
const ALONE_STEP_M: float = 0.18
const CROWD_STEP_M: float = 0.25
var crowding: float = 0.0
## Medidas: 0 deja siempre todo el detalle.
static var crowd_limit: float = 1.0


static func crowding_for(clouds: int) -> float:
	return clampf(float(clouds - 1) / float(CROWD - 1), 0.0, 1.0)


func _share_detail(delta: float) -> void:
	var clouds := 0
	for v in volumes:
		if v.active:
			clouds += 1
	crowding = move_toward(crowding, crowding_for(clouds) * crowd_limit, delta)
	for v in volumes:
		v.set_detail(roundi(lerpf(ALONE_STEPS, CROWD_STEPS, crowding)), lerpf(ALONE_STEP_M, CROWD_STEP_M, crowding))


func _share_steps(delta: float) -> void:
	var waiting: Array[SmokeFluid] = []
	for v in volumes:
		v.granted = 0
		if v.active and v.steps_due(delta) > 0:
			waiting.append(v)
	waiting.sort_custom(func(a: SmokeFluid, b: SmokeFluid) -> bool:
		var fresh_a := a.quiet < FRESH_SECONDS
		var fresh_b := b.quiet < FRESH_SECONDS
		return fresh_a if fresh_a != fresh_b else a.lag() > b.lag())
	var left := frame_steps(delta)
	for turn in SmokeFluid.MAX_STEPS_PER_FRAME:
		for v in waiting:
			if left > 0 and v.steps_due(delta) > v.granted:
				v.granted += 1
				left -= 1


func _process(delta: float) -> void:
	var frame_bodies := _frame_bodies
	_frame_bodies = []
	if volumes.is_empty():
		return
	_share_steps(delta)
	_share_detail(delta)
	# JUG-288: siempre queda uno libre hecho: crearlo (unos 31 MB de texturas) justo en la explosión sumaba 8 ms a su cuadro.
	if volumes.size() < MAX_VOLUMES and volumes.all(func(v: SmokeFluid) -> bool: return v.active):
		_new_volume()
	if not push_bodies:
		for v in volumes:
			v.clear_bodies()
		return
	var b := 0
	while b < _blasts.size():
		var blast: Array = _blasts[b]
		var fluid: SmokeFluid = blast[0]
		var age: float = blast[3]
		if age >= BLAST_SECONDS or not fluid.active:
			_blasts.remove_at(b)
			continue
		fluid.add_muzzle_blast(blast[1], blast[2], 1.0 - age / BLAST_SECONDS)
		blast[3] = age + delta
		b += 1
	for v in volumes:
		v.clear_bodies()
	var i := 0
	while i < vehicles.size():
		if not is_instance_valid(vehicles[i]):
			vehicles.remove_at(i)
			continue
		i += 1
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := camera.global_position if camera != null else Vector3.ZERO
	for v in volumes:
		if not v.active:
			continue
		# JUG-223: todos los cuerpos de adentro, quietos o no (quieto es una pared con velocidad 0: el humo lo
		# rodea y no queda adentro). Con más de MAX_BODIES, primero los que se mueven y después los más
		# cercanos a la cámara.
		var found: Array[Array] = []
		for vehicle in vehicles:
			if v.contains(vehicle.global_position, 0.0):
				for capsule in vehicle_capsules(vehicle):
					found.append(_body_entry(capsule[0], capsule[1], capsule[2], vehicle.linear_velocity, eye))
		if registry != null:
			for soldier in registry.soldiers():
				if not is_instance_valid(soldier) or not v.contains(soldier.global_position, 0.0):
					continue
				# Tirado o cuerpo a tierra queda más bajo que media celda: no hace falta (ver la tarjeta).
				if not soldier.health.is_capable() or soldier.posture.stance == Posture.Stance.PRONE:
					continue
				var feet := soldier.global_position
				var high := SOLDIER_CROUCH_HIGH_M if soldier.posture.stance == Posture.Stance.CROUCHED else SOLDIER_HIGH_M
				found.append(_body_entry(feet + Vector3.UP * SOLDIER_LOW_M, feet + Vector3.UP * high,
					SOLDIER_RADIUS_M, soldier.velocity, eye))
		for body: Array in frame_bodies:
			if v.contains((body[0] + body[1]) * 0.5, 0.0):
				found.append(_body_entry(body[0], body[1], body[2], body[3], eye))
		for entry in pick_bodies(found):
			var speed: Vector3 = entry[4]
			v.add_body(entry[1], entry[2], entry[3], speed if speed.length() >= BODY_MIN_SPEED else Vector3.ZERO)


## JUG-224: el vehículo en el fluido son tres cápsulas (mundo; [punta, punta, radio]): dos lado a lado a lo
## largo del casco, desde el despeje hasta la cubierta (el aro de la torreta), y una de la torreta que gira con
## ella. Antes era una sola cápsula redonda de 3,2 m de diámetro que subía hasta 3 m: envolvía la boca del cañón
## (a 2,3 m) y se comía el humo de los gases. Salen de la ficha y del rig (sirve para otros vehículos).
static func vehicle_capsules(vehicle: TrackedVehicle) -> Array[Array]:
	var definition := vehicle.definition
	var xf := vehicle.global_transform
	var bottom := definition.ground_clearance
	var top := maxf(vehicle.rig.turret_pivot.y, bottom + 0.6)
	var radius := maxf((top - bottom) * 0.5, definition.hull_width * 0.25)
	var axis_y := (bottom + top) * 0.5
	var half := maxf(definition.hull_length * 0.5 - radius, 0.1)
	var offset := maxf(definition.hull_width * 0.5 - radius, 0.0)
	var result: Array[Array] = []
	for s in [-1.0, 1.0]:
		result.append([xf * Vector3(s * offset, axis_y, -half), xf * Vector3(s * offset, axis_y, half), radius])
	var facing := Basis(Vector3.UP, vehicle.state.turret_yaw) * Vector3.FORWARD
	var ring := vehicle.rig.turret_pivot + Vector3.UP * TURRET_RADIUS_M
	result.append([xf * (ring + facing * TURRET_FRONT_M), xf * (ring - facing * TURRET_BACK_M), TURRET_RADIUS_M])
	return result


## JUG-223: como mucho SmokeFluid.MAX_BODIES, por orden (los que se mueven, después los cercanos a la cámara).
static func pick_bodies(found: Array[Array]) -> Array[Array]:
	if found.size() <= SmokeFluid.MAX_BODIES:
		return found
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return found.slice(0, SmokeFluid.MAX_BODIES)


## [orden, punta 1, punta 2, radio, velocidad]: los que se mueven primero, después por distancia a la cámara.
static func _body_entry(from: Vector3, to: Vector3, radius: float, velocity: Vector3, eye: Vector3) -> Array:
	var order := eye.distance_to((from + to) * 0.5) + (0.0 if velocity.length() >= BODY_MIN_SPEED else 1e6)
	return [order, from, to, radius, velocity]


func clear() -> void:
	for v in volumes:
		v.deactivate()
	if sparks != null:
		sparks.clear()


func active_count() -> int:
	var n := 0
	for v in volumes:
		if v.active:
			n += 1
	return n

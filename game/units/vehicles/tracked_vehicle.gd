class_name TrackedVehicle
extends RigidBody3D

## Vehículo con oruga (JUG-211, D449): cuerpo rígido de Jolt con suspensión independiente por rueda
## de rodaje (un barrido de esfera por rueda con resorte-amortiguador propio), tracción por oruga
## izquierda/derecha aplicada en los puntos de apoyo (gira por diferencia de orugas, también en el
## lugar), fricción lateral y freno; torreta de 360° y cañón con límites de elevación, ambos con
## velocidad limitada. La oruga sana se dibuja con TrackBelt; cortada, pasa a LooseTrack.
## La ficha (VehicleDefinition) es inmutable; el estado de este vehículo está en `state`.
## Comandos explícitos: set_drive, set_brake, set_brake_amount, set_on_road, aim_at, aim_angles,
## clear_aim, damage_track, repair_tracks. JUG-215: andando, el giro pide una velocidad de giro del
## casco (radio que crece con la velocidad, tope de aceleración lateral) y la potencia se comparte
## entre orugas con dirección regenerativa; parado gira en el lugar. VehicleDriver y VehicleGunner
## dan órdenes de más alto nivel (ir a un punto, disparar a un punto). La simulación avanza en `_physics_process` (60 Hz); el dibujo de
## ruedas y eslabones, en `_process`, con lo ya calculado.
## Nada está atado a un modelo: medidas de VehicleRig (rig.json, nodos nombrados o provisional).
## JUG-225: rampa trasera (VehicleRamp, si el rig la trae y el modelo tiene su nodo): open_ramp, close_ramp,
## toggle_ramp. Con la rampa sin cerrar el vehículo va al paso (`ramp_max_speed_kmh`) y pedir marcha o giro
## la sube sola. El interior (nodos del rig) se muestra solo con la rampa sin cerrar.
## JUG-226: daño por punto (VehicleDamageModel, si el rig trae `armor`), tripulación de soldados (VehicleCrew) y
## piezas externas que se rompen (VehiclePartVisuals). Los efectos del daño llegan por campos que escribe solo
## VehicleDamageModel: engine_factor, speed_factor, drive_locked, turret_speed_factor, turret_locked,
## gun_locked, gun_spread_factor, traction_factor; JUG-253: steer_factor, accel_factor, track_drag. Comandos nuevos: repair_track, evacuate, cancel_evacuation.

signal track_broken(track: int, point: Vector3)
signal track_damaged(track: int, amount: float, integrity: float)
signal tracks_repaired
## JUG-216: salió una salva de granadas de humo (`count` granadas).
signal smoke_fired(count: int)

## Capa del vehículo (8) y lo que choca: mundo (1), obstáculos (7) y otros vehículos.
const VEHICLE_LAYER: int = 1 << 7
const VEHICLE_MASK: int = 1 | (1 << 6) | (1 << 7)
## Lo que pisan las ruedas: mundo y obstáculos (no los eslabones sueltos ni otros vehículos).
const GROUND_MASK: int = 1 | (1 << 6)
## El barrido de cada rueda empieza esto por encima del tope de recorrido (para medir el tope).
const CAST_MARGIN: float = 0.15
## Fracción de la velocidad lateral (y longitudinal, al frenar) que se anula por paso.
const STICK_FACTOR: float = 0.5
## Velocidad pedida por debajo de la cual la oruga «agarra» (se queda quieta en pendiente), si el
## vehículo ya anda a menos de HOLD_ENGAGE_SPEED.
const HOLD_SPEED: float = 0.05
const HOLD_ENGAGE_SPEED: float = 0.4
## La velocidad pedida no se adelanta más que esto a la real (m/s).
const RAMP_LEAD: float = 2.0
## Velocidad con la que la oruga cortada deja de frenar del todo (suaviza la parada).
const ROLL_SMOOTH_SPEED: float = 0.3
## JUG-215: velocidad pedida (m/s) desde la que el giro es «en marcha» (lazo sobre la velocidad de giro
## real); por debajo se mezcla con el giro en el lugar (diferencia fija de orugas).
const MOVING_TURN_SPEED: float = 2.0
## Giro pedido por debajo del cual se va derecho (sin lazo de giro: el casco no se corrige solo).
const STEER_DEADZONE: float = 0.02
## Lazo de la velocidad de giro: ganancia proporcional (adimensional) e integral (1/s), y tope de la
## parte integral (rad/s). Compensa el patinaje de las orugas y la resistencia lateral al giro.
const YAW_GAIN: float = 4.0
const YAW_INTEGRAL_GAIN: float = 4.0
const YAW_INTEGRAL_LIMIT: float = 0.8
## Cuánto puede cambiar por segundo la diferencia de velocidad entre orugas (m/s²): la dirección
## hidrostática responde rápido aunque la velocidad de marcha tenga su rampa.
const STEER_RAMP_RATE: float = 6.0
## JUG-216: capa de la forma fina de la torreta (cuerpo cinemático aparte que sigue al casco y al giro):
## la tocan las vainas; los otros vehículos, los proyectiles y los rayos chocan con el cilindro inscrito
## que va en el casco (un cuerpo cinemático en la capa de vehículos empujaría a los demás sin límite).
const TURRET_LAYER: int = 1 << 9
const HULL_COLOR: Color = Color(0.36, 0.38, 0.27)
const WHEEL_COLOR: Color = Color(0.17, 0.17, 0.16)
const LINK_COLOR: Color = Color(0.24, 0.23, 0.22)
const LIMIT_COLOR: Color = Color(1.0, 0.85, 0.2)

@export var definition: VehicleDefinition
## JUG-216: con modelo, la colisión sigue sus mallas (VehicleHullShape). false: las cajas del rig de
## JUG-211 (solo para comparar en herramientas).
static var model_collision: bool = true
var entity_id: String = ""
## JUG-301: jerarquía ganada (VehicleForce la pone al aparecer); null en los laboratorios sin bandos.
var veterancy: Veterancy
var state := VehicleState.new()
var rig: VehicleRig
## Ruedas de rodaje (orden del rig) y su lado (0 izquierda, 1 derecha).
var road_wheels: Array[VehicleRig.WheelSpec] = []
var road_track: PackedInt32Array = PackedInt32Array()
var belts: Array[TrackBelt] = []
var loose_tracks: Array[LooseTrack] = [null, null]
## Dónde caen las orugas sueltas (null: el padre del vehículo).
var debris_parent: Node3D
## Medidas (µs): último paso de física del vehículo y última actualización del dibujo.
var last_physics_usec: int = 0
var last_visual_usec: int = 0
var show_limits: bool = false:
	set(value):
		show_limits = value
		if _limit_mesh != null:
			_limit_mesh.visible = value

var turret_node: Node3D
var gun_node: Node3D
## Arma principal (null si la ficha no tiene) y su fogonazo.
var gun: VehicleGun
var muzzle_effect: MuzzleEffect
## JUG-216: lanzagranadas de humo y humo de motor (null si la ficha no tiene).
var smoke_launcher: VehicleSmokeLauncher
## JUG-286: caja de misiles (null: no tiene).
var missile_launcher: VehicleMissileLauncher
## JUG-225: rampa trasera (null si el rig no la trae o el modelo no tiene su nodo).
var ramp: VehicleRamp
## JUG-291: rodaje de ruedas (null con orugas), cuánto baja cada rueda por el neumático roto (m; lo escribe el daño) y
## cuerpo cinemático con las ruedas (lo tocan las balas).
var wheeled_gear: WheeledGear
## JUG-293: neumáticos (los crea y los pasa VehicleDamageModel; null con orugas) y cómo se dibujan.
var tires: VehicleTires
var tire_visuals: TireVisuals
## JUG-294: ruedas dobladas o arrancadas por la explosión del vehículo (null: no explotó).
var wheel_wreck: VehicleWheelWreck
var wheel_body: AnimatableBody3D
## JUG-291: ametralladora coaxial (null: no tiene) y su fogonazo.
var coax: VehicleGun
var coax_effect: MuzzleEffect
## JUG-295: lanzagranadas automático de la torreta, con su propia elevación.
var grenades: VehicleGun
var grenades_effect: MuzzleEffect
var _grenade_node: Node3D
var _grenade_rest := Transform3D.IDENTITY
## JUG-226: daño por punto, tripulación y piezas externas (null si el rig no trae `armor`).
var damage_model: VehicleDamageModel
var crew: VehicleCrew
var part_visuals: VehiclePartVisuals
## JUG-226: efectos del daño (los escribe solo VehicleDamageModel). Potencia del motor (0–1), tope de velocidad
## por la transmisión (0–1), conductor ausente o vehículo inmovilizado, giro de torreta (0–1) y trabada, arma sin
## artillero, dispersión del arma (×) y tracción de cada oruga (ruedas rotas).
var engine_factor: float = 1.0
var speed_factor: float = 1.0
var drive_locked: bool = false
var turret_speed_factor: float = 1.0
var turret_locked: bool = false
var gun_locked: bool = false
var gun_spread_factor: float = 1.0
var traction_factor := PackedFloat32Array([1.0, 1.0])
## JUG-253: dirección (0–1; la transmisión HMPT del Bradley también dobla), aceleración (0–1) y roce extra de
## cada oruga (fracción del peso de ese lado: ruedas rotas, la cinta roza y tira hacia ese lado).
var steer_factor: float = 1.0
var accel_factor: float = 1.0
var track_drag := PackedFloat32Array([0.0, 0.0])
## JUG-257: tope de velocidad mientras lo escoltan a pie (lo escribe solo VehicleDismountGroup; INF sin escolta).
var escort_speed_limit: float = INF
var _ramp_node: Node3D
var _ramp_rest := Transform3D.IDENTITY
var _interior_node: Node3D
var _model: Node3D
var _barrel_node: Node3D
var _barrel_rest := Transform3D.IDENTITY
var link_mesh: Mesh
var _wheel_visuals: Array[Node3D] = []
var _wheel_rest: Array[Transform3D] = []
var _model_bound: bool = false
var _spin_sign: float = 1.0
var _turret_rest := Transform3D.IDENTITY
var _gun_rest := Transform3D.IDENTITY
var _limit_mesh: MeshInstance3D
## JUG-336: blindaje añadido (null: no lleva).
var armor_kit: VehicleArmorKit
## Colisionadores del tren de rodaje por lado (solo con la oruga suelta, para que la cinta se apoye).
var _gear_colliders: Array[Array] = [[], []]
## JUG-216: cuerpo cinemático con la forma de la torreta (null sin modelo). Cambiar una forma del cuerpo
## del vehículo rehace todo su compuesto en Jolt (6–10 ms con la torreta girando): por eso va aparte.
var turret_body: AnimatableBody3D
## Forma del casco sacada del modelo (null: cajas del rig).
var hull_shape: VehicleHullShape
var _query := PhysicsShapeQueryParameters3D.new()
var _wheel_shape := SphereShape3D.new()
var _road_centers_y := PackedFloat32Array()
## Rueda de rodaje del otro lado con la que la une la barra antibalanceo (−1: ninguna).
var _road_pair := PackedInt32Array()
## Rampa de velocidad pedida por oruga, su aceleración y la última fuerza (para la sacudida).
var _ramp_speed := PackedFloat32Array([0.0, 0.0])
var _ramp_accel := PackedFloat32Array([0.0, 0.0])
var _last_drive := PackedFloat32Array([0.0, 0.0])
## Parte integral del lazo de giro en marcha (rad/s) y distancia entre orugas (m).
var _yaw_integral: float = 0.0
var _track_gauge: float = 3.0
var _built: bool = false


## Vehículo listo para agregar al árbol.
static func create(vehicle_definition: VehicleDefinition, id: String = "") -> TrackedVehicle:
	var vehicle := TrackedVehicle.new()
	vehicle.definition = vehicle_definition
	vehicle.entity_id = id
	vehicle.build()
	return vehicle


func _ready() -> void:
	if not _built and definition != null:
		build()
	_place_turret_body(0.0)


## Arma cuerpo, colisiones, dibujo y orugas a partir de la ficha. Una sola vez.
func build() -> void:
	if _built:
		return
	_built = true
	name = definition.vehicle_id if name.is_empty() or name.begins_with("@") else name
	mass = definition.mass_kg
	collision_layer = VEHICLE_LAYER
	collision_mask = VEHICLE_MASK
	can_sleep = false
	# Sin el freno de aire genérico de Godot (0,1/s ≈ 31 kN a 10 m/s en 30 t): la resistencia ya está
	# en la rodadura y el tren de rodaje.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	var model := _load_model()
	rig = VehicleRig.build(definition, model)
	for warning in rig.warnings:
		push_warning("[%s] %s" % [definition.vehicle_id, warning])
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = rig.center_of_mass
	if definition.inertia != Vector3.ZERO:
		inertia = definition.inertia
	for wheel in rig.wheels:
		if wheel.kind == VehicleRig.Kind.ROAD:
			road_wheels.append(wheel)
			road_track.append(0 if wheel.side < 0 else 1)
	state.setup(definition, road_wheels.size(), rig.wheels.size())
	_pair_road_wheels()
	_track_gauge = maxf(0.5, rig.track_x(1) - rig.track_x(-1))
	_road_centers_y.resize(road_wheels.size())
	if rig.wheeled:
		wheeled_gear = WheeledGear.new(self)
	_wheel_shape.radius = rig.contact_radius
	_query.shape = _wheel_shape
	_query.collision_mask = GROUND_MASK
	link_mesh = _make_link_mesh()
	if model != null:
		_bind_model(model)
	# JUG-216: con el modelo, la colisión sigue sus mallas; sin él, las cajas del rig.
	_build_colliders(VehicleHullShape.for_model(definition, rig, model) if _model_bound and model_collision else null)
	if _model_bound:
		armor_kit = VehicleArmorKit.attach(definition.armor_kit_path, model, self)
	if not _model_bound:
		if model != null:
			model.queue_free()
		_build_provisional_visuals()
	_build_limit_mesh()
	_find_barrel()
	if definition.main_gun != null:
		gun = VehicleGun.new()
		gun.name = "MainGun"
		add_child(gun)
		gun.setup(definition.main_gun, self)
		muzzle_effect = MuzzleEffect.new()
		muzzle_effect.name = "MuzzleEffect"
		muzzle_effect.top_level = true
		add_child(muzzle_effect)
		muzzle_effect.effect_scale = definition.main_gun.flash_scale
		gun.fired.connect(muzzle_effect.play)
	if definition.coax_gun != null and rig.coax_muzzle.is_finite():
		coax = VehicleGun.new()
		coax.name = "CoaxGun"
		add_child(coax)
		coax.setup(definition.coax_gun, self, hash(entity_id) + 1)
		coax.muzzle_offset = rig.coax_muzzle
		coax_effect = MuzzleEffect.new()
		coax_effect.name = "CoaxEffect"
		coax_effect.top_level = true
		coax_effect.effect_scale = definition.coax_gun.flash_scale
		add_child(coax_effect)
		coax.fired.connect(coax_effect.play)
	if definition.grenade_launcher != null and rig.grenade_pivot.is_finite():
		grenades = VehicleGun.new()
		grenades.name = "GrenadeLauncher"
		add_child(grenades)
		grenades.setup(definition.grenade_launcher, self, hash(entity_id) + 2)
		grenades.mount_pivot = rig.grenade_pivot
		grenades.muzzle_offset = rig.grenade_muzzle
		grenades_effect = MuzzleEffect.new()
		grenades_effect.name = "GrenadesEffect"
		grenades_effect.top_level = true
		grenades_effect.effect_scale = definition.grenade_launcher.flash_scale
		add_child(grenades_effect)
		grenades.fired.connect(grenades_effect.play)
		_grenade_node = _model_node(_model, rig.grenade_node) if _model_bound else null
		if _grenade_node != null:
			_grenade_rest = _grenade_node.transform
	if definition.smoke_launcher != null:
		smoke_launcher = VehicleSmokeLauncher.new()
		smoke_launcher.name = "SmokeLauncher"
		add_child(smoke_launcher)
		smoke_launcher.setup(definition.smoke_launcher, self)
		smoke_launcher.salvo_fired.connect(func(count: int) -> void: smoke_fired.emit(count))
	if definition.missile != null and _model_bound and not rig.missile_launcher.is_empty():
		var launcher := VehicleMissileLauncher.new()
		launcher.name = "MissileLauncher"
		if launcher.setup(definition.missile, self, _model_node(model, String(rig.missile_launcher.get("node", ""))), rig.missile_launcher):
			missile_launcher = launcher
			add_child(launcher)
		else:
			launcher.free()
	_build_ramp()
	_build_damage()
	for track in 0 if rig.wheeled else 2:
		var belt := TrackBelt.new()
		belt.name = "Track%s" % ("Left" if track == 0 else "Right")
		var order := PackedInt32Array()
		for i in road_wheels.size():
			if road_track[i] == track:
				order.append(i)
		belt.setup(-1 if track == 0 else 1, rig, definition, link_mesh, order, definition.static_compression)
		add_child(belt)
		belts.append(belt)
	_update_visuals(0.0)


func _physics_process(delta: float) -> void:
	# Reloj detenido (Engine.time_scale = 0): nada que integrar (y sin dividir por cero).
	if delta <= 0.0:
		return
	var t0 := Time.get_ticks_usec()
	_step_turret(delta)
	_place_turret_body(delta)
	if gun != null:
		gun.physics_step(delta)
	if coax != null:
		coax.physics_step(delta)
	if grenades != null:
		grenades.physics_step(delta)
	if smoke_launcher != null:
		smoke_launcher.physics_step(delta)
	if missile_launcher != null:
		missile_launcher.physics_step(delta)
	if ramp != null:
		ramp.physics_step(delta)
	if crew != null:
		crew.physics_step(delta)
	if damage_model != null:
		damage_model.physics_step(delta)
	if wheel_wreck != null:
		wheel_wreck.step(delta)
	_step_running_gear(delta)
	last_physics_usec = Time.get_ticks_usec() - t0


func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_update_visuals(delta)
	if missile_launcher != null:
		missile_launcher.update_visual()
	last_visual_usec = Time.get_ticks_usec() - t0


# --- Comandos -------------------------------------------------------------------------------

## Acelerador y giro en −1…1 (giro + a la derecha: el casco gira en el sentido de las agujas del reloj
## visto desde arriba, también en reversa). Con acelerador 0 y giro, gira en el lugar; andando, el giro
## pide una fracción de la velocidad de giro máxima para la velocidad (JUG-215, `max_yaw_rate`).
func set_drive(throttle: float, steer: float) -> void:
	state.throttle = clampf(throttle, -1.0, 1.0)
	state.steer = clampf(steer, -1.0, 1.0)
	# JUG-225: no se anda con la rampa abajo: pedir marcha o giro la sube (y mientras, va al paso).
	if ramp != null and (absf(state.throttle) > 0.05 or absf(state.steer) > 0.05):
		ramp.close()


## JUG-225: baja la rampa trasera. false si no tiene o ya está abierta o bajando.
func open_ramp() -> bool:
	return ramp != null and ramp.open()


## JUG-225: sube la rampa trasera. false si no tiene o ya está cerrada o subiendo.
func close_ramp() -> bool:
	return ramp != null and ramp.close()


## JUG-225: baja la rampa si está cerrada o subiendo; si no, la sube (a mitad de camino invierte). Devuelve
## true si ahora baja (false también si no tiene rampa).
func toggle_ramp() -> bool:
	return ramp != null and ramp.toggle()


## Freno a fondo: la velocidad pedida baja a cero a `max_braking`.
func set_brake(on: bool) -> void:
	state.brake = on


## JUG-215: freno de servicio en 0…1 (lo usa el conductor): al bajar el acelerador la velocidad pedida
## baja a `max_braking × amount` (o a la de soltar el acelerador si es mayor), sin dejar de manejar.
func set_brake_amount(amount: float) -> void:
	state.brake_amount = clampf(amount, 0.0, 1.0)


func set_on_road(on: bool) -> void:
	state.on_road = on


## La torreta y el cañón van hacia `point` (mundo) dentro de sus límites y velocidades.
func aim_at(point: Vector3) -> void:
	state.has_aim = true
	state.aim_point = point
	_compute_aim_targets()


## Apunta por ángulos respecto del casco (grados): giro (+ a la izquierda) y elevación.
func aim_angles(yaw_degrees: float, pitch_degrees: float) -> void:
	state.has_aim = false
	state.turret_yaw_target = wrapf(deg_to_rad(yaw_degrees), -PI, PI)
	state.gun_pitch_target = clamp_pitch(deg_to_rad(pitch_degrees), state.turret_yaw_target)
	state.gun_pitch_wanted = state.gun_pitch_target


func clear_aim() -> void:
	state.has_aim = false
	state.turret_yaw_target = state.turret_yaw
	state.gun_pitch_target = state.gun_pitch
	state.gun_pitch_wanted = state.gun_pitch


## Daña la oruga `track` (0 izquierda, 1 derecha). Si llega a 0 se corta en el eslabón más cercano a
## `point` (mundo); `blast_origin` empuja los eslabones del corte. Devuelve true si la cortó ahora.
func damage_track(track: int, amount: float, point: Vector3, blast_origin: Vector3 = Vector3.INF) -> bool:
	if rig.wheeled or state.track_broken[track] or amount <= 0.0:
		return false
	state.track_integrity[track] = maxf(0.0, state.track_integrity[track] - amount)
	track_damaged.emit(track, amount, state.track_integrity[track])
	if state.track_integrity[track] > 0.0:
		return false
	_break_track(track, point, blast_origin)
	return true


## Deja las dos orugas sanas: integridad completa, tracción y cinta dibujada; borra las sueltas.
func repair_tracks() -> void:
	for track in 2:
		_restore_track(track)
	tracks_repaired.emit()


## JUG-226: deja sana la oruga `track` (lo llama la reparación en el campo de VehicleDamageModel al terminar).
func repair_track(track: int) -> void:
	_restore_track(track)
	tracks_repaired.emit()


func _restore_track(track: int) -> void:
	if rig.wheeled:
		return
	state.track_integrity[track] = definition.track_integrity
	state.track_broken[track] = false
	if loose_tracks[track] != null:
		loose_tracks[track].queue_free()
		loose_tracks[track] = null
	belts[track].visible = true
	_set_gear_colliders(track, false)


## JUG-294: el vehículo explotó en `local_center`: sus ruedas se arrancan, se doblan y revientan.
func wreck_wheels(local_center: Vector3, seed_value: int) -> void:
	if wheel_wreck == null and _model_bound:
		wheel_wreck = VehicleWheelWreck.new(self, local_center, seed_value)


func clear_wheel_wreck() -> void:
	if wheel_wreck != null:
		wheel_wreck.clear()
		wheel_wreck = null
		# Quedó apoyado en la panza: se vuelve a parar donde está.
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 3.0, global_position + Vector3.DOWN * 3.0, 1, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			place_on_ground(hit.position, global_rotation.y)


## JUG-226: los ocupantes capaces bajan (rampa y escotillas). false si no tiene tripulación o no hay a quién sacar.
func evacuate() -> bool:
	return crew != null and crew.evacuate(false)


func cancel_evacuation() -> bool:
	return crew != null and crew.cancel_evacuation()


## JUG-226: el vehículo dueño de un colisionador tocado por un rayo (el casco, la torreta o la rampa), o null.
static func of_collider(collider: Object) -> TrackedVehicle:
	if collider is TrackedVehicle:
		return collider
	if collider != null and collider.has_meta("vehicle"):
		return collider.get_meta("vehicle") as TrackedVehicle
	return null


## JUG-226: raíz del modelo (null con geometría provisional).
func model_root() -> Node3D:
	return _model


# --- Consultas ------------------------------------------------------------------------------

## Recorta una elevación (rad) a los límites de la ficha y, con la torreta girada `yaw` (rad), a la
## depresión que permite el casco (tabla del rig).
func clamp_pitch(pitch: float, yaw: float = NAN) -> float:
	var low := min_elevation_deg(state.turret_yaw if is_nan(yaw) else yaw)
	return clampf(pitch, deg_to_rad(low), deg_to_rad(definition.gun_max_elevation_deg))


## Elevación mínima (grados) con la torreta girada `yaw` (rad).
func min_elevation_deg(yaw: float) -> float:
	return rig.min_elevation_at(rad_to_deg(yaw), definition.gun_min_elevation_deg)


## Pone el vehículo con su tren de rodaje en reposo sobre `ground_point` (mundo), mirando a `yaw` (rad).
func place_on_ground(ground_point: Vector3, yaw: float = 0.0) -> void:
	global_transform = Transform3D(Basis(Vector3.UP, yaw), ground_point + Vector3.UP * rig.ground_offset)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_ramp_speed = PackedFloat32Array([0.0, 0.0])
	_last_drive = PackedFloat32Array([0.0, 0.0])
	_yaw_integral = 0.0
	if wheeled_gear != null:
		wheeled_gear.reset()
	_place_turret_body(0.0)
	if ramp != null:
		ramp.place_body(0.0)


## Cabeceo del casco (grados, + nariz arriba).
func pitch_degrees() -> float:
	return rad_to_deg(asin(clampf(-global_transform.basis.z.y, -1.0, 1.0)))


## Velocidad hacia adelante (m/s).
func forward_speed() -> float:
	return linear_velocity.dot(-global_transform.basis.z)


## Velocidad de giro del casco alrededor de su eje vertical (rad/s, + a la izquierda).
func yaw_rate() -> float:
	return angular_velocity.dot(global_transform.basis.y.normalized())


## Velocidad máxima que permite la ficha ahora (m/s): por ruta o campo, adelante o en reversa.
func top_speed(reverse: bool = false) -> float:
	var top := definition.max_speed_reverse_kmh / 3.6 if reverse else definition.max_speed_mps(state.on_road)
	# JUG-257: con el tope de la escolta (el mismo que aplica el paso de física): si no, el conductor pedía una
	# fracción del tope sin escolta y el vehículo iba a una fracción de 2,5 m/s (frenaba de a poco 35 m antes).
	if tires != null:
		top = minf(top, tires.speed_limit)
	return minf(minf(top, ramp_speed_limit()) * speed_factor, escort_speed_limit)


## JUG-225: tope de velocidad por la rampa (m/s): al paso si no está cerrada; INF si está cerrada o no tiene.
func ramp_speed_limit() -> float:
	return definition.ramp_max_speed_kmh / 3.6 if ramp != null and not ramp.is_closed() else INF


## Dónde quedará el casco al terminar este paso (su velocidad por `delta`); `delta` 0: donde está. Lo usan
## los cuerpos cinemáticos que lo siguen (torreta, rampa).
func predicted_transform(delta: float) -> Transform3D:
	var xf := global_transform
	if delta <= 0.0:
		return xf
	var spin := angular_velocity * delta
	var basis := xf.basis
	if spin.length_squared() > 1e-12:
		basis = Basis(spin.normalized(), spin.length()) * basis
	var com := xf * rig.center_of_mass
	var next_com := com + linear_velocity * delta
	return Transform3D(basis, next_com - basis * rig.center_of_mass)


## Fuerza de tracción que puede dar la oruga (0 si está cortada).
func track_traction(track: int) -> float:
	return 0.0 if state.track_broken[track] else absf(state.track_force[track])


func is_track_broken(track: int) -> bool:
	return state.track_broken[track]


## Centro de la rueda de rodaje `i` en el sistema del casco con su compresión actual.
func road_wheel_center(i: int) -> Vector3:
	return road_wheels[i].center + Vector3.UP * minf(state.wheel_compression[i], definition.suspension_travel)


## Transformación (mundo) del eslabón `i` de la oruga sana `track`.
func link_global_transform(track: int, i: int) -> Transform3D:
	return global_transform * belts[track].link_transform(i)


## Punta del caño (mundo), sin el retroceso.
func muzzle_position() -> Vector3:
	return active_gun().frame() * active_gun().muzzle_offset_or_barrel()


## Sistema del cañón (mundo) según el estado de la simulación (sin el retroceso): origen en el
## muñón, −Z a lo largo del caño. No depende del dibujo.
func gun_frame() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.UP, state.turret_yaw), rig.turret_pivot) \
		* Transform3D(Basis(Vector3.RIGHT, state.gun_pitch), rig.gun_pivot)


## JUG-291: arma que usa el artillero: la principal (null), la coaxial o el lanzagranadas (JUG-295).
var _chosen_gun: VehicleGun
var use_coax: bool:
	get:
		return coax != null and _chosen_gun == coax


func active_gun() -> VehicleGun:
	return _chosen_gun if _chosen_gun != null else gun


## Elige la coaxial o la principal (suelta el gatillo de la otra).
func select_coax(on: bool) -> void:
	select_gun(coax if on else null)


## JUG-295: elige un arma del vehículo (null: la principal).
func select_gun(chosen: VehicleGun) -> void:
	set_trigger(false)
	_chosen_gun = chosen


## JUG-295: las que no son la principal.
func extra_guns() -> Array[VehicleGun]:
	var list: Array[VehicleGun] = []
	for each: VehicleGun in [coax, grenades]:
		if each != null:
			list.append(each)
	return list


## JUG-292: armas y municiones entre las que elige el jugador: las del cañón, la coaxial y el lanzagranadas.
func weapon_choices() -> int:
	return (gun.feeds.size() if gun != null else 0) + extra_guns().size()


## Pasa a la siguiente (en ronda).
func cycle_weapon() -> void:
	if gun == null or weapon_choices() < 2:
		return
	var extra := extra_guns()
	var now := extra.find(_chosen_gun)
	var next := (gun.feeds.size() + now if now >= 0 else gun.feed) + 1
	next %= weapon_choices()
	select_gun(extra[next - gun.feeds.size()] if next >= gun.feeds.size() else null)
	if next < gun.feeds.size():
		gun.select_feed(next)


## Comandos del arma (si tiene): gatillo y cadencia.
func set_trigger(on: bool) -> void:
	if active_gun() != null:
		active_gun().set_trigger(on)


## JUG-216: salva de granadas de humo con los tubos cargados de `side` (0 ambos, −1 izquierda, +1 derecha):
## salen desde las bocas de los tubos (siguen la torreta) y estallan a ~30 m en abanico. false si no tiene
## lanzador o no hay tubos cargados de ese lado (recarga sola desde la reserva).
func fire_smoke_grenades(side: int = 0) -> bool:
	return smoke_launcher != null and smoke_launcher.fire(side)


## JUG-216: humo de motor (gasóleo al escape) mientras está prendido. false si no tiene o se agotó.
func set_engine_smoke(on: bool) -> bool:
	return smoke_launcher != null and smoke_launcher.set_engine_smoke(on)


## JUG-216: servicios de humo del mapa: SmokeService (lo que tapa la vista) y SmokeVolumes (el dibujo
## volumétrico; null sin GPU).
func set_smoke_services(smoke: SmokeService, volumes: SmokeVolumes = null) -> void:
	if smoke_launcher != null:
		smoke_launcher.smoke = smoke
		smoke_launcher.smoke_volumes = volumes
	# JUG-222: al andar dentro del humo lo aparta y lo arrastra (dibujo y un hueco breve en lo que tapa), y la
	# boca del cañón lo empuja al disparar.
	if smoke != null:
		smoke.register_vehicle(self)
	if volumes != null:
		volumes.register_vehicle(self)
		if gun != null and definition.main_gun.muzzle_smoke and not gun.fired.is_connected(volumes.add_muzzle_blast):
			gun.fired.connect(volumes.add_muzzle_blast)


# --- Simulación ----------------------------------------------------------------------------

func _step_turret(delta: float) -> void:
	if state.has_aim and definition.stabilized:
		_compute_aim_targets()
	# JUG-226: el aro trabado no gira; dañado o sin tripulación completa, más lento.
	var yaw_speed := 0.0 if turret_locked else deg_to_rad(definition.turret_yaw_speed_deg) * turret_speed_factor
	state.turret_yaw = VehicleState.step_wrapped(state.turret_yaw, state.turret_yaw_target, yaw_speed, delta)
	state.gun_pitch = VehicleState.step_linear(state.gun_pitch, clamp_pitch(state.gun_pitch_target),
		deg_to_rad(definition.gun_elevation_speed_deg), delta)
	# Al pasar sobre la parte de atrás del casco el caño sube lo necesario (no lo atraviesa).
	state.gun_pitch = maxf(state.gun_pitch, deg_to_rad(min_elevation_deg(state.turret_yaw)))


func _compute_aim_targets() -> void:
	var ring := global_transform * Transform3D(Basis.IDENTITY, rig.turret_pivot)
	var local := ring.affine_inverse() * state.aim_point
	if Vector2(local.x, local.z).length() < 0.05:
		return
	var yaw := atan2(-local.x, -local.z)
	var gun_frame := ring * Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * Transform3D(Basis.IDENTITY, rig.gun_pivot)
	var in_gun := gun_frame.affine_inverse() * state.aim_point
	state.turret_yaw_target = yaw
	state.gun_pitch_wanted = atan2(in_gun.y, -in_gun.z)
	state.gun_pitch_target = clamp_pitch(state.gun_pitch_wanted, yaw)


const STILL_SPEED: float = 0.02
const STILL_EVERY: int = 4
var _still_distance := PackedFloat32Array()
var _still_tick: int = 0
var _still_cast: float = 0.0


func _step_running_gear(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var xf := global_transform
	var up := xf.basis.y.normalized()
	var forward := -xf.basis.z.normalized()
	var right := xf.basis.x.normalized()
	var com := xf * rig.center_of_mass
	var lv := linear_velocity
	var av := angular_velocity
	var travel := definition.suspension_travel
	var cast_length := travel + CAST_MARGIN
	# JUG-293: con ruedas rotas el casco baja más.
	var worn_tires := tires != null and tires.any_damaged
	if worn_tires or wheel_wreck != null:
		# Apoyado en la panza, el suelo queda por encima del eje: el barrido tiene que empezar más arriba.
		cast_length += rig.contact_radius + 0.3
	var k := definition.spring_stiffness
	if _query.exclude.is_empty():
		var own: Array[RID] = [get_rid()]
		_query.exclude = own
	var count := road_wheels.size()
	var contact_points := PackedVector3Array()
	var loads := PackedFloat32Array()
	var compressions := PackedFloat32Array()
	var contacts: Array[bool] = []
	contact_points.resize(count)
	loads.resize(count)
	compressions.resize(count)
	contacts.resize(count)
	# 1) Dónde apoya cada rueda (barrido de esfera, con un segundo barrido corto para precisión).
	# JUG-328: quieto, cada rueda se vuelve a barrer uno de cada STILL_EVERY pasos (por si cambia el suelo). Con ruedas rotas
	# no: el casco se va acomodando y el barrido empieza más arriba (la distancia guardada no sirve).
	var still := not worn_tires and wheel_wreck == null and _still_cast == cast_length \
		and lv.length_squared() < STILL_SPEED * STILL_SPEED and av.length_squared() < STILL_SPEED * STILL_SPEED \
		and state.throttle == 0.0 and state.steer == 0.0 and _still_distance.size() == count
	_still_distance.resize(count)
	_still_cast = cast_length
	_still_tick += 1
	for i in count:
		var top := xf * (road_wheels[i].center + Vector3.UP * cast_length)
		var distance := _still_distance[i]
		if not still or (_still_tick + i) % STILL_EVERY == 0:
			distance = _sweep(space, top, up, cast_length)
			_still_distance[i] = distance
		# JUG-256: sin cinta la rueda apoya directo y se hunde: ese lado baja (queda inclinado).
		if state.track_broken[road_track[i]]:
			distance += rig.track_thickness + definition.broken_track_sink
		var contact := distance < cast_length
		compressions[i] = cast_length - distance if contact else 0.0
		contacts[i] = contact
		contact_points[i] = top - up * (distance + rig.contact_radius)
		if worn_tires and (contact or tires.is_damaged(i)):
			# JUG-293: neumático sin aire o roto: la rueda baja y ese rincón se inclina.
			compressions[i] = maxf(0.0, tires.compress(i, compressions[i], k, delta))
			contacts[i] = compressions[i] > 0.0
		if wheel_wreck != null:
			compressions[i] = maxf(0.0, wheel_wreck.compress(i, compressions[i]))
			contacts[i] = compressions[i] > 0.0
	# 2) Resorte, amortiguador y barra antibalanceo (une cada rueda con su par del otro lado).
	var side_load := PackedFloat32Array([0.0, 0.0])
	var total_load := 0.0
	for i in count:
		var compression := compressions[i]
		var previous: float = state.wheel_compression[i]
		var rate := (compression - previous) / delta if state.wheel_contact[i] and contacts[i] else 0.0
		var force := 0.0
		if contacts[i]:
			force = k * minf(compression, travel) + k * definition.bump_stop_factor * maxf(0.0, compression - travel)
			force += definition.spring_damping * rate
			var pair := _road_pair[i]
			if pair >= 0 and contacts[pair]:
				force += definition.anti_roll_stiffness * (minf(compression, travel) - minf(compressions[pair], travel))
			force = maxf(0.0, force)
		state.wheel_force[i] = force
		loads[i] = force
		if force > 0.0:
			apply_force(up * force, contact_points[i] - global_position)
			side_load[road_track[i]] += force
			total_load += force
	for i in count:
		state.wheel_compression[i] = compressions[i]
		state.wheel_contact[i] = contacts[i]
	state.wheel_ground = contact_points
	state.track_load = side_load
	if wheeled_gear != null:
		wheeled_gear.step(delta, contact_points, loads, total_load)
		return
	# 3) Tracción por oruga: velocidad pedida con rampa (aceleración y frenado reales), control con
	# anticipación, topes de adherencia y potencia, y sacudida limitada (la fuerza sube de a poco).
	var targets := _track_targets(delta)
	var side_mass := mass * 0.5
	var drive := PackedFloat32Array([0.0, 0.0])
	var side_speeds := PackedFloat32Array([0.0, 0.0])
	var jerk_step := definition.max_jerk * side_mass * delta
	# Fuerza que pide el control de cada oruga (tope de adherencia). `mode`: 0 cortada, 1 agarre de
	# detenido, 2 mandada por el motor o el freno.
	var mode := PackedInt32Array([0, 0])
	for track in 2:
		var offset := right * rig.track_x(-1 if track == 0 else 1)
		var side_speed := (lv + av.cross(xf.origin + offset - com)).dot(forward)
		side_speeds[track] = side_speed
		var grip_limit := definition.track_grip * side_load[track] * traction_factor[track]
		var force := 0.0
		if state.track_broken[track]:
			# JUG-256: ruedas sin cinta, clavadas: no traccionan y frenan casi como agarre (el vehículo gira sobre
			# ese lado en lugar de avanzar).
			var anchor := definition.broken_track_anchor * side_load[track]
			force = clampf(-side_speed * side_mass / delta * STICK_FACTOR, -anchor, anchor)
		else:
			var target: float = targets[track]
			if absf(target) < HOLD_SPEED and absf(side_speed) < HOLD_ENGAGE_SPEED:
				# Detenido: la oruga agarra (se queda quieto en pendiente).
				force = clampf(-side_speed * side_mass / delta * STICK_FACTOR, -grip_limit, grip_limit)
				mode[track] = 1
			else:
				force = clampf(side_mass * (_ramp_accel[track] + definition.track_speed_gain * (target - side_speed)),
					-grip_limit, grip_limit)
				mode[track] = 2
		drive[track] = force
	# Potencia (JUG-215): el motor alimenta las dos orugas juntas; la que frena (la interna en una curva)
	# devuelve parte de su potencia a la otra (dirección regenerativa). Derecho, cada oruga queda con la
	# mitad del motor, como antes. El freno no está limitado por el motor, solo por la adherencia.
	var demand := 0.0
	var regen := 0.0
	for track in 2:
		if mode[track] != 2:
			continue
		if drive[track] * side_speeds[track] < 0.0 and absf(side_speeds[track]) > 0.1:
			regen += absf(drive[track] * side_speeds[track])
		else:
			demand += absf(drive[track]) * maxf(absf(side_speeds[track]), 1.5)
	# Con una oruga cortada la otra sigue con su mitad del motor (como antes de JUG-215).
	var engine_share := 0.5 if state.track_broken[0] or state.track_broken[1] else 1.0
	var budget := definition.engine_power_kw * 1000.0 * engine_share * engine_factor + regen * definition.steer_regen_efficiency
	var power_scale := minf(1.0, budget / demand) if demand > 0.0 else 1.0
	for track in 2:
		var side_speed: float = side_speeds[track]
		var force: float = drive[track]
		if mode[track] == 2:
			if not (force * side_speed < 0.0 and absf(side_speed) > 0.1):
				force *= power_scale
			force -= signf(side_speed) * (definition.rolling_resistance + track_drag[track]) * side_load[track] \
				* minf(1.0, absf(side_speed) / ROLL_SMOOTH_SPEED)
			# La sacudida se limita al mandar el motor o el freno; el agarre de detenido es
			# rozamiento estático (sin límite: si no, la fuerza de frenado sigue empujando
			# después de parar y el casco se mece).
			force = clampf(force, _last_drive[track] - jerk_step, _last_drive[track] + jerk_step)
		state.track_speed[track] = 0.0 if state.track_broken[track] else side_speed
		_last_drive[track] = force
		drive[track] = force
		# La resistencia de las ruedas sin cinta no es tracción.
		state.track_force[track] = 0.0 if state.track_broken[track] else force
		state.track_phase[track] += state.track_speed[track] * delta
	# 4) Repartir por apoyo: tracción a lo largo y agarre lateral. La tracción entra al casco más
	# arriba del suelo (`anti_pitch`): la oruga y los brazos de la suspensión toman parte del momento.
	if total_load <= 0.0:
		return
	for i in count:
		if loads[i] <= 0.0:
			continue
		var track := road_track[i]
		var point := contact_points[i]
		var share := loads[i] / maxf(side_load[track], 1.0)
		var velocity := lv + av.cross(point - com)
		var lateral_speed := velocity.dot(right)
		var lateral_limit := definition.lateral_grip * loads[i]
		var lateral := clampf(-lateral_speed * mass * (loads[i] / total_load) / delta * STICK_FACTOR,
			-lateral_limit, lateral_limit)
		var lift := (com - point).dot(up)
		var drive_point := point + up * (lift * definition.anti_pitch)
		var roll_point := point + up * (lift * definition.anti_roll_lateral)
		apply_force(forward * drive[track] * share, drive_point - global_position)
		apply_force(right * lateral, roll_point - global_position)


## Distancia desde `top` hasta el suelo a lo largo de −`up` (barrido de la esfera de la rueda), o
## `length` si no toca. El barrido de Jolt da la fracción con unos 1/256 de precisión: un segundo
## barrido corto alrededor del contacto la afina (sin él el casco vibraba ~5 mm/s).
func _sweep(space: PhysicsDirectSpaceState3D, top: Vector3, up: Vector3, length: float) -> float:
	_query.transform = Transform3D(Basis.IDENTITY, top)
	_query.motion = -up * length
	var result := space.cast_motion(_query)
	var safe := result[0] if result.size() >= 2 else 1.0
	if safe >= 1.0:
		return length
	var coarse := safe * length
	if safe <= 0.0:
		return 0.0
	var step := length / 128.0
	var start := maxf(0.0, coarse - step)
	_query.transform = Transform3D(Basis.IDENTITY, top - up * start)
	_query.motion = -up * (step * 3.0)
	var fine := space.cast_motion(_query)
	if fine.size() < 2 or fine[0] >= 1.0:
		return coarse
	return start + fine[0] * step * 3.0


## Velocidad pedida a cada oruga (m/s), con rampa: sube a no más de `max_acceleration`, baja a no
## más de `max_braking` con el freno o `coast_deceleration` al soltar (o el freno de servicio). Guarda
## la aceleración de la rampa (anticipación del control).
## JUG-215: andando, la diferencia entre orugas sale de un lazo sobre la velocidad de giro real del casco
## (pedida: steer × `max_yaw_rate` de la velocidad), y la velocidad baja `turn_speed_loss` con el giro a
## fondo. Parado, el giro es en el lugar con `pivot_track_speed_kmh` (como antes). Se mezclan entre 0 y
## MOVING_TURN_SPEED de velocidad pedida.
func _track_targets(delta: float) -> PackedFloat32Array:
	var desired := PackedFloat32Array([0.0, 0.0])
	# JUG-226: sin conductor capaz (o inmovilizado) se detiene como con el freno.
	var braking := state.brake or drive_locked
	if not braking:
		var top := minf(minf(definition.max_speed_mps(state.on_road), ramp_speed_limit()) * speed_factor, escort_speed_limit)
		var reverse := minf(minf(definition.max_speed_reverse_kmh / 3.6, ramp_speed_limit()) * speed_factor, escort_speed_limit)
		# JUG-256: con una oruga cortada la sana solo hace girar el vehículo sobre la cortada, a paso de giro.
		if state.track_broken[0] or state.track_broken[1]:
			top = minf(top, definition.pivot_track_speed_kmh / 3.6)
			reverse = minf(reverse, definition.pivot_track_speed_kmh / 3.6)
		var base := state.throttle * (top if state.throttle >= 0.0 else reverse)
		var pivot_cap := definition.pivot_track_speed_kmh / 3.6 * steer_factor
		var turn := state.steer * pivot_cap
		var moving := clampf(absf(base) / MOVING_TURN_SPEED, 0.0, 1.0)
		if moving > 0.0 and absf(state.steer) > STEER_DEADZONE:
			base *= 1.0 - definition.turn_speed_loss * absf(state.steer) * moving
			var yaw_goal := -state.steer * definition.max_yaw_rate(forward_speed()) * steer_factor
			var yaw_error := yaw_goal - yaw_rate()
			var yaw_command := yaw_goal + YAW_GAIN * yaw_error + _yaw_integral
			var controlled := clampf(-yaw_command * _track_gauge * 0.5, -pivot_cap, pivot_cap)
			# Sin acumular mientras la diferencia de orugas está en su tope (evita el exceso al salir).
			if absf(controlled) < pivot_cap or signf(yaw_error) != signf(_yaw_integral):
				_yaw_integral = clampf(_yaw_integral + YAW_INTEGRAL_GAIN * yaw_error * delta * moving,
					-YAW_INTEGRAL_LIMIT, YAW_INTEGRAL_LIMIT)
			turn = lerpf(turn, controlled, moving)
		else:
			_yaw_integral = 0.0
		var low := -reverse - absf(turn)
		desired = PackedFloat32Array([clampf(base + turn, low, top), clampf(base - turn, low, top)])
	else:
		_yaw_integral = 0.0
	# Rampa en dos partes: la velocidad de marcha (media de las orugas) con las reglas de aceleración y
	# frenado, y la diferencia entre orugas (dirección) a STEER_RAMP_RATE.
	var current := (_ramp_speed[0] + _ramp_speed[1]) * 0.5
	var goal := (desired[0] + desired[1]) * 0.5
	var slowing := absf(goal) < absf(current) or signf(goal) != signf(current)
	var rate := definition.max_acceleration * accel_factor
	if slowing:
		if braking or absf(state.throttle) > 0.05 and signf(state.throttle) != signf(current):
			rate = definition.max_braking
		else:
			rate = maxf(definition.coast_deceleration, definition.max_braking * state.brake_amount)
	var common := move_toward(current, goal, rate * delta)
	var difference := move_toward((_ramp_speed[0] - _ramp_speed[1]) * 0.5, (desired[0] - desired[1]) * 0.5,
		STEER_RAMP_RATE * delta)
	for track in 2:
		var previous: float = _ramp_speed[track]
		var next := common + (difference if track == 0 else -difference)
		# Si el vehículo no puede seguir la rampa (cuesta, obstáculo), la rampa lo espera.
		if not state.track_broken[track]:
			next = clampf(next, state.track_speed[track] - RAMP_LEAD, state.track_speed[track] + RAMP_LEAD)
		_ramp_accel[track] = clampf((next - previous) / delta, -definition.max_braking, definition.max_acceleration * accel_factor)
		_ramp_speed[track] = next
	return _ramp_speed


func _break_track(track: int, point: Vector3, blast_origin: Vector3) -> void:
	state.track_broken[track] = true
	state.track_force[track] = 0.0
	var belt := belts[track]
	var cut := belt.nearest_link(global_transform.affine_inverse() * point)
	var transforms: Array[Transform3D] = []
	var velocities := PackedVector3Array()
	var com := global_transform * rig.center_of_mass
	for k in belt.link_count:
		var i := (cut + 1 + k) % belt.link_count
		var t := link_global_transform(track, i)
		transforms.append(t)
		velocities.append(linear_velocity + angular_velocity.cross(t.origin - com))
	belt.visible = false
	_set_gear_colliders(track, true)
	var loose := LooseTrack.new()
	loose.name = "%sLooseTrack%s" % [name, "Left" if track == 0 else "Right"]
	var parent := debris_parent if debris_parent != null else get_parent() as Node3D
	parent.add_child(loose)
	loose.carrier = self
	loose.build(transforms, velocities, Vector3(rig.track_width, rig.track_thickness, belt.pitch),
		definition.link_mass_kg, link_mesh, blast_origin)
	loose_tracks[track] = loose
	track_broken.emit(track, point)


# --- Construcción --------------------------------------------------------------------------

## Une cada rueda de rodaje con la del otro lado más cercana a lo largo (barra antibalanceo).
func _pair_road_wheels() -> void:
	_road_pair.resize(road_wheels.size())
	for i in road_wheels.size():
		var best := -1
		var best_distance := INF
		for j in road_wheels.size():
			if road_track[j] == road_track[i]:
				continue
			var d := absf(road_wheels[j].center.z - road_wheels[i].center.z)
			if d < best_distance:
				best_distance = d
				best = j
		_road_pair[i] = best


func _build_colliders(from_model: VehicleHullShape) -> void:
	hull_shape = from_model
	if from_model != null:
		for i in from_model.hull_pieces.size():
			var collider := CollisionShape3D.new()
			collider.name = "Hull%02d" % i
			collider.shape = from_model.hull_pieces[i]
			add_child(collider)
		if from_model.turret_core != null:
			var core := CollisionShape3D.new()
			core.name = "TurretCore"
			core.shape = from_model.turret_core
			core.position = rig.turret_pivot + from_model.turret_core_center
			add_child(core)
		if not from_model.turret_pieces.is_empty():
			turret_body = AnimatableBody3D.new()
			turret_body.name = "TurretBody"
			turret_body.top_level = true
			turret_body.sync_to_physics = false
			turret_body.collision_layer = TURRET_LAYER
			turret_body.collision_mask = 0
			turret_body.set_meta("vehicle", self)
			for i in from_model.turret_pieces.size():
				var collider := CollisionShape3D.new()
				collider.name = "Turret%02d" % i
				collider.shape = from_model.turret_pieces[i]
				turret_body.add_child(collider)
			add_child(turret_body)
			add_collision_exception_with(turret_body)
	else:
		for box in rig.hull_boxes:
			_add_box_collider(box.get_center(), box.size)
		var turret_box_center := rig.turret_pivot + Vector3(0.0, rig.turret_size.y * 0.5, 0.0)
		_add_box_collider(turret_box_center, rig.turret_size * Vector3(0.9, 1.0, 0.8))
	if rig.wheeled:
		_build_wheel_body()
		return
	# Tren de rodaje para la oruga suelta: ruedas en reposo un poco más chicas (no tocan el suelo).
	# Sin los rodillos de retorno: el tramo de arriba cae sobre las ruedas y de ahí al suelo.
	for wheel in rig.wheels:
		if wheel.kind == VehicleRig.Kind.RETURN:
			continue
		var track := 0 if wheel.side < 0 else 1
		var shape := CylinderShape3D.new()
		var center := wheel.center
		if wheel.kind == VehicleRig.Kind.ROAD:
			center.y += definition.static_compression
			shape.radius = wheel.radius * 0.8
		else:
			shape.radius = maxf(0.05, wheel.radius - 0.03)
		shape.height = rig.track_width * 0.8
		var collider := CollisionShape3D.new()
		collider.name = "Gear_%s" % wheel.node_name
		collider.shape = shape
		collider.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), center)
		collider.disabled = true
		add_child(collider)
		_gear_colliders[track].append(collider)


## JUG-291: las ruedas como cilindros en un cuerpo aparte: les pegan las balas y las esquirlas.
func _build_wheel_body() -> void:
	wheel_body = AnimatableBody3D.new()
	wheel_body.name = "WheelBody"
	wheel_body.top_level = true
	wheel_body.sync_to_physics = false
	wheel_body.collision_layer = TURRET_LAYER
	wheel_body.collision_mask = 0
	wheel_body.set_meta("vehicle", self)
	for wheel in road_wheels:
		var shape := CylinderShape3D.new()
		shape.radius = wheel.radius * 0.96
		shape.height = rig.tire_width
		var collider := CollisionShape3D.new()
		collider.name = wheel.node_name.get_file()
		collider.shape = shape
		collider.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), wheel.center + Vector3.UP * definition.static_compression)
		wheel_body.add_child(collider)
	add_child(wheel_body)
	add_collision_exception_with(wheel_body)


## JUG-293: las formas de las ruedas siguen lo que queda de cada una (goma aplastada, llanta sola, nada).
func _fit_wheel_body() -> void:
	for i in road_wheels.size():
		var collider := wheel_body.get_child(i) as CollisionShape3D
		var radius := tires.hit_radius(i) * 0.96
		collider.disabled = radius <= 0.0
		if radius > 0.0:
			(collider.shape as CylinderShape3D).radius = radius
			collider.position = road_wheel_center(i)


## JUG-216: la forma de la torreta va adonde quedará el casco al terminar este paso (su velocidad por
## `delta`) con el giro de la torreta: Jolt la lleva ahí moviéndola durante el paso (con velocidad: las
## vainas apoyadas viajan con ella). `delta` 0: la pone ahí de golpe.
func _place_turret_body(delta: float) -> void:
	if wheel_body != null and wheel_body.is_inside_tree():
		if tires != null and tires.any_damaged:
			_fit_wheel_body()
		_move_body(wheel_body, predicted_transform(delta))
	if turret_body == null or not turret_body.is_inside_tree():
		return
	_move_body(turret_body, predicted_transform(delta) * Transform3D(Basis(Vector3.UP, state.turret_yaw), rig.turret_pivot))


## JUG-330: solo si cambió de sitio (moverlo rehace su lugar en la física aunque quede donde estaba).
static func _move_body(body: Node3D, to: Transform3D) -> void:
	if not body.global_transform.is_equal_approx(to):
		body.global_transform = to


func _add_box_collider(center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center
	add_child(collider)


func _set_gear_colliders(track: int, enabled: bool) -> void:
	for collider: CollisionShape3D in _gear_colliders[track]:
		collider.disabled = not enabled


func _load_model() -> Node3D:
	if definition.model_path.is_empty() or not ResourceLoader.exists(definition.model_path):
		return null
	var scene := load(definition.model_path) as PackedScene
	return scene.instantiate() as Node3D if scene != null else null


## Usa los nodos nombrados del modelo (Turret, Gun y las ruedas) si están todos; si no, false.
func _bind_model(model: Node3D) -> void:
	model.name = "Model"
	if rig.model_faces_plus_z:
		model.rotation.y = PI
	var turret := _model_node(model, rig.turret_node)
	var gun := _model_node(model, rig.gun_node)
	if turret == null or gun == null:
		push_warning("[%s] el modelo no tiene Turret y Gun: se usa la geometría provisional" % definition.vehicle_id)
		return
	var visuals: Array[Node3D] = []
	for wheel in rig.wheels:
		var node := _model_node(model, wheel.node_name)
		if node == null:
			push_warning("[%s] el modelo no tiene %s: se usa la geometría provisional" % [definition.vehicle_id, wheel.node_name])
			return
		visuals.append(node)
	add_child(model)
	_model = model
	_model_bound = true
	_spin_sign = -1.0 if rig.model_faces_plus_z else 1.0
	turret_node = turret
	gun_node = gun
	_turret_rest = turret.transform
	_gun_rest = gun.transform
	_wheel_visuals = visuals
	for node in visuals:
		_wheel_rest.append(node.transform)


## Nodo del modelo por ruta (con o sin el nombre de la raíz delante) o, si no, por su nombre.
static func _model_node(model: Node3D, path: String) -> Node3D:
	if path.is_empty():
		return null
	var node := model.get_node_or_null(NodePath(path)) as Node3D
	var parts := path.split("/", false)
	if node == null and parts.size() > 1 and parts[0] == model.name:
		node = model.get_node_or_null(NodePath("/".join(parts.slice(1)))) as Node3D
	if node == null and parts.size() == 1 and model.name == parts[0]:
		node = model
	if node == null and not parts.is_empty():
		node = model.find_child(parts[parts.size() - 1], true, false) as Node3D
	return node


func _build_provisional_visuals() -> void:
	var hull_material := _material(HULL_COLOR)
	var wheel_material := _material(WHEEL_COLOR)
	var root := Node3D.new()
	root.name = "ProvisionalModel"
	add_child(root)
	for box in rig.hull_boxes:
		var hull := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = box.size
		mesh.material = hull_material
		hull.mesh = mesh
		hull.position = box.get_center()
		root.add_child(hull)
	turret_node = Node3D.new()
	turret_node.name = "Turret"
	turret_node.position = rig.turret_pivot
	root.add_child(turret_node)
	var turret_mesh := MeshInstance3D.new()
	var turret_box := BoxMesh.new()
	turret_box.size = rig.turret_size
	turret_box.material = hull_material
	turret_mesh.mesh = turret_box
	turret_mesh.position = Vector3(0.0, rig.turret_size.y * 0.5, 0.0)
	turret_node.add_child(turret_mesh)
	gun_node = Node3D.new()
	gun_node.name = "Gun"
	gun_node.position = rig.gun_pivot
	turret_node.add_child(gun_node)
	var mantlet := MeshInstance3D.new()
	var mantlet_box := BoxMesh.new()
	mantlet_box.size = Vector3(0.45, 0.35, 0.4)
	mantlet_box.material = hull_material
	mantlet.mesh = mantlet_box
	gun_node.add_child(mantlet)
	var barrel := MeshInstance3D.new()
	barrel.name = "Barrel"
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.06
	barrel_mesh.bottom_radius = 0.07
	barrel_mesh.height = rig.gun_length
	barrel_mesh.radial_segments = 10
	barrel_mesh.material = wheel_material
	barrel.mesh = barrel_mesh
	barrel.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -rig.gun_length * 0.5))
	gun_node.add_child(barrel)
	_turret_rest = turret_node.transform
	_gun_rest = gun_node.transform
	var hub_material := _material(Color(0.5, 0.5, 0.45))
	for wheel in rig.wheels:
		var holder := Node3D.new()
		holder.name = wheel.node_name
		holder.position = wheel.center
		root.add_child(holder)
		var width := rig.track_width * (0.32 if wheel.kind == VehicleRig.Kind.ROAD else 0.4)
		# Ruedas dobles (la guía de la cinta pasa por el medio).
		for offset: float in [-rig.track_width * 0.25, rig.track_width * 0.25]:
			var disc := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = wheel.radius
			cylinder.bottom_radius = wheel.radius
			cylinder.height = width
			cylinder.radial_segments = 16 if wheel.kind != VehicleRig.Kind.RETURN else 10
			cylinder.rings = 1
			cylinder.material = wheel_material
			disc.mesh = cylinder
			disc.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(offset, 0.0, 0.0))
			holder.add_child(disc)
		# Marca en el cubo para ver el giro.
		var hub := MeshInstance3D.new()
		var hub_box := BoxMesh.new()
		hub_box.size = Vector3(rig.track_width * 0.85, wheel.radius * 1.3, wheel.radius * 0.22)
		hub_box.material = hub_material
		hub.mesh = hub_box
		holder.add_child(hub)
		_wheel_visuals.append(holder)
		_wheel_rest.append(holder.transform)


## JUG-225: rampa trasera si el rig la trae y el modelo tiene su nodo (y el interior, si lo tiene).
func _build_ramp() -> void:
	if not rig.side_doors.is_empty() and _model_bound:
		var doors := VehicleSideDoors.new()
		doors.name = "SideDoors"
		_interior_node = _model_node(_model, rig.interior_node)
		ramp = doors
		add_child(doors)
		doors.setup(self)
		return
	if not rig.has_ramp or not _model_bound:
		return
	_ramp_node = _model_node(_model, rig.ramp_node)
	if _ramp_node == null:
		push_warning("[%s] el modelo no tiene %s: sin rampa" % [definition.vehicle_id, rig.ramp_node])
		return
	_ramp_rest = _ramp_node.transform
	_interior_node = _model_node(_model, rig.interior_node)
	ramp = VehicleRamp.new()
	ramp.name = "RearRamp"
	add_child(ramp)
	ramp.setup(self)


## JUG-226: daño por punto, tripulación y piezas que se rompen, si el rig trae el blindaje.
func _build_damage() -> void:
	var layout := VehicleDamageLayout.for_definition(definition, rig)
	if not layout.valid:
		return
	crew = VehicleCrew.new()
	crew.name = "Crew"
	add_child(crew)
	crew.setup(self, layout)
	damage_model = VehicleDamageModel.new()
	damage_model.name = "DamageModel"
	add_child(damage_model)
	damage_model.setup(self, layout)
	damage_model.crew = crew
	if tires != null and _model_bound:
		tire_visuals = TireVisuals.new(self)
	if _model_bound:
		part_visuals = VehiclePartVisuals.new()
		part_visuals.name = "PartVisuals"
		add_child(part_visuals)
		part_visuals.setup(self, layout)
		damage_model.parts_visual = part_visuals


## El caño que retrocede solo: el nodo del rig (GunBarrel) dentro del cañón, o el provisional.
func _find_barrel() -> void:
	if gun_node == null:
		return
	var path := rig.barrel_node if _model_bound else "Barrel"
	if path.is_empty():
		return
	_barrel_node = gun_node.find_child(path.get_file(), true, false) as Node3D
	if _barrel_node != null:
		_barrel_rest = _barrel_node.transform


func _build_limit_mesh() -> void:
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = LIMIT_COLOR
	material.no_depth_test = true
	var radius := rig.gun_length * 0.9
	var low := deg_to_rad(definition.gun_min_elevation_deg)
	var high := deg_to_rad(definition.gun_max_elevation_deg)
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	var steps := 24
	for i in steps:
		var a := lerpf(low, high, float(i) / steps)
		var b := lerpf(low, high, float(i + 1) / steps)
		mesh.surface_add_vertex(Vector3(0.0, sin(a), -cos(a)) * radius)
		mesh.surface_add_vertex(Vector3(0.0, sin(b), -cos(b)) * radius)
	for a: float in [low, high]:
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_add_vertex(Vector3(0.0, sin(a), -cos(a)) * radius * 1.1)
	mesh.surface_end()
	_limit_mesh = MeshInstance3D.new()
	_limit_mesh.name = "ElevationLimits"
	_limit_mesh.mesh = mesh
	_limit_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_limit_mesh.position = _gun_rest.origin
	_limit_mesh.visible = show_limits
	turret_node.add_child(_limit_mesh)


## Eslabón provisional: zapata con taco por fuera y guía por dentro (+Y hacia las ruedas).
func _make_link_mesh() -> Mesh:
	var external := rig.link_scene if not rig.link_scene.is_empty() else definition.link_model_path
	if not external.is_empty() and ResourceLoader.exists(external):
		var external_mesh := _load_link_mesh(external)
		if external_mesh != null:
			return external_mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pitch := rig.track_pitch
	var t := rig.track_thickness
	var plate := BoxMesh.new()
	plate.size = Vector3(rig.track_width, t * 0.6, pitch * 0.9)
	tool.append_from(plate, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, t * 0.1, 0.0)))
	var grouser := BoxMesh.new()
	grouser.size = Vector3(rig.track_width * 0.95, t * 0.4, pitch * 0.3)
	tool.append_from(grouser, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, -t * 0.35, 0.0)))
	var guide := BoxMesh.new()
	guide.size = Vector3(0.05, t * 1.2, pitch * 0.5)
	tool.append_from(guide, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, t * 0.8, 0.0)))
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.surface_set_material(0, _material(LINK_COLOR))
	return mesh


## Eslabón de un modelo: se centra a lo largo (el del artista tiene el pivote en el pasador
## delantero) y se deja la línea de pernos en Y = 0. Mesh horneada en el sistema del eslabón.
static func _load_link_mesh(path: String) -> Mesh:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate() as Node3D
	var result: Mesh = null
	if root != null:
		var found := root.find_children("*", "MeshInstance3D", true, false)
		if root is MeshInstance3D:
			found.insert(0, root)
		if not found.is_empty():
			var source := found[0] as MeshInstance3D
			var relative := VehicleRig._relative_transform(root, source) if source != root else Transform3D.IDENTITY
			var box := relative * source.mesh.get_aabb()
			var shift := Transform3D(Basis.IDENTITY, Vector3(-box.get_center().x, 0.0, -box.get_center().z)) * relative
			var mesh := ArrayMesh.new()
			for surface in source.mesh.get_surface_count():
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				tool.append_from(source.mesh, surface, shift)
				tool.commit(mesh)
				var material := source.get_active_material(surface)
				mesh.surface_set_material(surface, material)
			result = mesh
	if root != null:
		root.free()
	return result


## JUG-273: los nodos que se dibujan de las ruedas (giran).
## El interior (se muestra al abrir la rampa), o null.
func interior_node() -> Node3D:
	return _interior_node


func wheel_nodes() -> Array[Node3D]:
	return _wheel_visuals


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material


# --- Dibujo --------------------------------------------------------------------------------

func _update_visuals(delta: float) -> void:
	if turret_node == null:
		return
	turret_node.transform = _turret_rest * Transform3D(Basis(Vector3.UP, state.turret_yaw), Vector3.ZERO)
	var recoil := gun.recoil_offset() if gun != null else 0.0
	gun_node.transform = _gun_rest * Transform3D(Basis(Vector3.RIGHT, state.gun_pitch * _spin_sign), Vector3.ZERO)
	# Retroceso: solo el caño si está aparte (GunBarrel); si no, todo el cañón a lo largo de su eje.
	if _barrel_node != null:
		_barrel_node.transform = _barrel_rest * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, recoil * _spin_sign))
	elif recoil > 0.0:
		gun_node.transform = gun_node.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, recoil * _spin_sign))
	if _grenade_node != null:
		_grenade_node.transform = _grenade_rest * Transform3D(Basis(Vector3.RIGHT, grenades.mount_pitch), Vector3.ZERO)
	if ramp != null:
		_update_ramp()
	if _gear_is_still():
		return
	var travel := definition.suspension_travel
	for i in road_wheels.size():
		_road_centers_y[i] = road_wheels[i].center.y + minf(state.wheel_compression[i], travel)
	var road_index := 0
	for w in rig.wheels.size():
		var wheel := rig.wheels[w]
		var track := 0 if wheel.side < 0 else 1
		var speed: float = state.track_speed[track]
		var lift := 0.0
		if wheel.kind == VehicleRig.Kind.ROAD:
			lift = minf(state.wheel_compression[road_index], travel) - (definition.static_compression if _model_bound else 0.0)
			if wheel_wreck != null:
				lift += wheel_wreck.lift(road_index)
			if state.track_broken[track]:
				speed = forward_speed()
			road_index += 1
		elif state.track_broken[track]:
			speed = 0.0
		var rolling := tires.rolling_radius(w) if tires != null else wheel.radius
		state.wheel_spin[w] = wrapf(state.wheel_spin[w] - speed / rolling * delta, -PI, PI)
		var rest := _wheel_rest[w]
		_wheel_visuals[w].transform = Transform3D(rest.basis * Basis(Vector3.RIGHT, state.wheel_spin[w] * _spin_sign),
			rest.origin + Vector3.UP * lift)
		if wheeled_gear != null:
			_wheel_visuals[w].transform.basis = Basis(Vector3.UP, -wheeled_gear.wheel_angles[w]) * _wheel_visuals[w].transform.basis
		if wheel_wreck != null and wheel.kind == VehicleRig.Kind.ROAD:
			_wheel_visuals[w].transform.basis = wheel_wreck.tilt(road_index - 1) * _wheel_visuals[w].transform.basis
	if tire_visuals != null:
		tire_visuals.update()
	for track in belts.size():
		if not state.track_broken[track]:
			belts[track].update_links(_road_centers_y, state.track_phase[track])


## JUG-330: ruedas y orugas como la última vez que se dibujaron: quieto, sanas, la suspensión en el mismo lugar. Rehacer los
## eslabones de las dos orugas en cada cuadro era casi todo el costo de dibujar un vehículo parado.
const GEAR_STILL_M: float = 0.0005
var _gear_shown := PackedFloat32Array()


func _gear_is_still() -> bool:
	var plain := wheel_wreck == null and (tires == null or not tires.any_damaged) and not state.track_broken[0] and not state.track_broken[1]
	if not plain or absf(state.track_speed[0]) > 0.003 or absf(state.track_speed[1]) > 0.003:
		_gear_shown.clear()
		return false
	var now := PackedFloat32Array(state.wheel_compression)
	now.append(state.track_phase[0])
	now.append(state.track_phase[1])
	if wheeled_gear != null:
		now.append_array(PackedFloat32Array(wheeled_gear.wheel_angles))
	for belt in belts:
		now.append(1.0 if belt.visible else 0.0)
	var same := now.size() == _gear_shown.size()
	for i in now.size():
		if not same:
			break
		same = absf(now[i] - _gear_shown[i]) < GEAR_STILL_M
	if not same:
		_gear_shown = now
	return same


func _update_ramp() -> void:
	if _ramp_node == null:
		(ramp as VehicleSideDoors).update_visual()
	else:
		# El nodo de la rampa ya trae en reposo el ángulo de cerrada (rig): se le suma lo que bajó.
		_ramp_node.transform = _ramp_rest * Transform3D(Basis(Vector3.RIGHT, (ramp.angle - rig.ramp_closed_angle) * _spin_sign), Vector3.ZERO)
	if _interior_node != null:
		_interior_node.visible = not ramp.is_closed()

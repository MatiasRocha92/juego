class_name VehicleProjectiles
extends Node3D

## Proyectiles de las armas de vehículo en vuelo (JUG-214, D452). Cada paso de física el proyectil
## avanza con su velocidad y la gravedad y un rayo entre la posición vieja y la nueva busca lo que
## toca (mundo, obstáculos, vehículos, soldados). Al tocar, el explosivo del arma estalla por
## ExplosionService (la misma metralla, onda, daño a soldados y a orugas de siempre). Los trazadores
## se dibujan en un MultiMesh (una llamada de dibujo). Llamar en el hilo principal.
## JUG-224: el trazador nunca se dibuja detrás de la boca: crece desde la boca hasta TRACER_LENGTH (antes era
## una caja de 12 m centrada 6 m detrás del proyectil y en el primer cuadro asomaba por detrás del vehículo),
## y la cabeza se dibuja donde está el proyectil en el instante del cuadro (interpolación de la física). El
## impacto dibuja el destello y las chispas del 25 mm (ShellImpactEffect; solo presentación).
## JUG-226: tocan también la forma fina de la torreta y la rampa (capa 10). Si pegan en un vehículo con daño por
## punto, VehicleDamageModel lo resuelve en ese punto (rebote, marca o perforación) con la ficha de blindaje del
## arma (ArmorPenetration.for_weapon); el explosivo estalla salvo que haya rebotado. El tirador no se pega a sí
## mismo (su casco, torreta ni rampa).

signal impacted(point: Vector3, normal: Vector3, definition: VehicleWeaponDefinition)

## Lo que tocan los proyectiles: mundo (1), soldados (2), obstáculos (7) y vehículos (8).
const HIT_MASK: int = 1 | 2 | (1 << 6) | (1 << 7) | (1 << 9)
const MAX_ROUNDS: int = 256
## JUG-291: paredes finas que cruza una bala maciza y cuánto avanza al salir (m).
const MAX_WALLS: int = 2
const WALL_STEP: float = 0.35
const TRACER_LENGTH: float = 12.0
const TRACER_WIDTH: float = 0.12
const TRACER_COLOR: Color = Color(1.0, 0.45, 0.15)
## JUG-237: color del trazador por encima de 1 (HDR, ≈ 6 / 1,7 / 0,3 lineal): sin luces, el material sin sombreado
## no usa la emisión, y con el tonemap fílmico y el glow (content/environments/battlefield_day.tres) un trazador de
## 1,0 se veía apagado y sin halo. Solo brillo: mismo tono naranja-amarillo, más caliente en el centro.
const TRACER_HDR_COLOR: Color = Color(2.2, 1.25, 0.6)
const TRACER_MIN_MRAD: float = 2.0

var explosions: ExplosionService
## Impactos resueltos y proyectiles disparados (pruebas y medidas).
var impact_count: int = 0
var fired_count: int = 0
var last_impact_point: Vector3 = Vector3.INF
var last_physics_usec: int = 0
## JUG-226: resultado del último impacto en un vehículo (VehicleDamageModel).
var last_vehicle_result: Dictionary = {}

var _positions := PackedVector3Array()
var _velocities := PackedVector3Array()
var _ages := PackedFloat32Array()
var _definitions: Array[VehicleWeaponDefinition] = []
var _sources: PackedStringArray = []
var _excludes: Array[RID] = []
## JUG-224: boca de donde salió cada proyectil (el trazador no se dibuja detrás) y si ya se dibujó una vez.
var _origins := PackedVector3Array()
var _shown := PackedByteArray()
## JUG-291: servicios para la bala maciza (los toma de `explosions`) y bando de un tirador: (id) -> String.
var faction_of: Callable
var soldiers_hit: int = 0
var _tracer_on := PackedByteArray()
var _walls := PackedByteArray()
var _rng := RandomNumberGenerator.new()
## JUG-224: destello y chispas de los impactos (solo dibujo; se crea en _ready).
var impact_effect: ShellImpactEffect
var _ray := PhysicsRayQueryParameters3D.new()
var _tracers: MultiMeshInstance3D
var _buffer := PackedFloat32Array()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var mesh := BoxMesh.new()
	mesh.size = Vector3(TRACER_WIDTH, TRACER_WIDTH, TRACER_LENGTH)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = TRACER_HDR_COLOR
	material.emission_enabled = true
	material.emission = TRACER_COLOR
	material.emission_energy_multiplier = 4.0
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = MAX_ROUNDS
	mm.visible_instance_count = 0
	_tracers = MultiMeshInstance3D.new()
	_tracers.name = "Tracers"
	_tracers.multimesh = mm
	_tracers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tracers)
	_buffer.resize(MAX_ROUNDS * 12)
	_ray.collision_mask = HIT_MASK
	_ray.collide_with_areas = false
	impact_effect = ShellImpactEffect.new()
	impact_effect.name = "ImpactEffect"
	add_child(impact_effect)


## Dispara un proyectil de `definition` desde `origin` con velocidad `velocity` (mundo). `exclude`:
## el cuerpo del tirador (no se pega a sí mismo al salir).
func fire(definition: VehicleWeaponDefinition, origin: Vector3, velocity: Vector3, source_id: String, exclude: RID,
		tracer: bool = true) -> void:
	if _positions.size() >= MAX_ROUNDS:
		_remove(0)
	_positions.append(origin)
	_velocities.append(velocity)
	_ages.append(0.0)
	_definitions.append(definition)
	_sources.append(source_id)
	_excludes.append(exclude)
	_origins.append(origin)
	_shown.append(0)
	_tracer_on.append(1 if tracer else 0)
	_walls.append(0)
	fired_count += 1


func active_count() -> int:
	return _positions.size()


func _physics_process(delta: float) -> void:
	# Reloj detenido (Engine.time_scale = 0): nada que integrar (y sin dividir por cero).
	if delta <= 0.0:
		return
	var t0 := Time.get_ticks_usec()
	var space := get_world_3d().direct_space_state
	var gravity := Vector3.DOWN * float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var i := 0
	while i < _positions.size():
		var from := _positions[i]
		var velocity := _velocities[i] + gravity * delta
		var to := from + velocity * delta
		_ray.from = from
		_ray.to = to
		var own: Array[RID] = [_excludes[i]]
		_ray.exclude = own
		var hit := space.intersect_ray(_ray)
		# JUG-226: la torreta y la rampa del tirador (cuerpos aparte) no lo paran.
		var guard := 0
		while not hit.is_empty() and guard < 3 and _is_shooter(hit["collider"], _excludes[i]):
			own.append(hit["rid"])
			_ray.exclude = own
			hit = space.intersect_ray(_ray)
			guard += 1
		if not hit.is_empty():
			_impact(i, hit, velocity.normalized())
			# JUG-291: la bala maciza cruza paredes finas (como la del fusil) hasta MAX_WALLS.
			if _definitions[i].impact_explosive == null and _walls[i] < MAX_WALLS and LineOfFire.is_penetrable(hit["collider"]):
				_walls[i] += 1
				_positions[i] = (hit["position"] as Vector3) + velocity.normalized() * WALL_STEP
				i += 1
				continue
			_remove(i)
			continue
		_positions[i] = to
		_velocities[i] = velocity
		_ages[i] += delta
		if _ages[i] > _definitions[i].max_flight_seconds:
			_remove(i)
			continue
		i += 1
	last_physics_usec = Time.get_ticks_usec() - t0


func _process(_delta: float) -> void:
	var shown := 0
	var camera := get_viewport().get_camera_3d()
	# JUG-224: la física corre a su ritmo; el dibujo pone la cabeza donde está el proyectil en este instante.
	var ahead := Engine.get_physics_interpolation_fraction() / float(Engine.physics_ticks_per_second)
	for i in _positions.size():
		if _ages[i] > _definitions[i].tracer_seconds or _tracer_on[i] == 0:
			continue
		var span := tracer_span(_origins[i], _positions[i] + _velocities[i] * ahead, _velocities[i], _shown[i] == 0)
		var length: float = span[2]
		if length < 0.01:
			continue
		_shown[i] = 1
		var direction := _velocities[i].normalized()
		var up := Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
		var tail: Vector3 = span[0]
		var head: Vector3 = span[1]
		# Lejos, el trazador no baja de ~2 mrad de grosor aparente (el brillo se ve de lejos).
		var widen := 1.0
		if camera != null:
			widen = maxf(1.0, camera.global_position.distance_to(head) * TRACER_MIN_MRAD * 0.001 / TRACER_WIDTH)
		var x := up.cross(direction).normalized() * widen
		var y := direction.cross(x.normalized()) * widen
		# La caja mide TRACER_LENGTH a lo largo de z: se acorta al largo que toca, centrada entre cola y cabeza.
		var z := direction * (length / TRACER_LENGTH)
		var origin := (tail + head) * 0.5
		var b := shown * 12
		_buffer[b] = x.x
		_buffer[b + 1] = y.x
		_buffer[b + 2] = z.x
		_buffer[b + 3] = origin.x
		_buffer[b + 4] = x.y
		_buffer[b + 5] = y.y
		_buffer[b + 6] = z.y
		_buffer[b + 7] = origin.y
		_buffer[b + 8] = x.z
		_buffer[b + 9] = y.z
		_buffer[b + 10] = z.z
		_buffer[b + 11] = origin.z
		shown += 1
	_tracers.multimesh.buffer = _buffer
	_tracers.multimesh.visible_instance_count = shown


## JUG-224: tramo dibujado del trazador de un proyectil que salió de `muzzle` y tiene la cabeza en `head`,
## volando a `velocity`: [cola, cabeza, largo]. La cola queda TRACER_LENGTH detrás de la cabeza, pero nunca
## detrás de la boca (medido a lo largo del vuelo); en el primer cuadro que se dibuja (`first`) va de la boca a
## la cabeza aunque mida más (a 1100 m/s recorre ~18 m por cuadro: así el primer trazo sale de la boca).
static func tracer_span(muzzle: Vector3, head: Vector3, velocity: Vector3, first: bool) -> Array:
	var direction := velocity.normalized()
	var travelled := maxf((head - muzzle).dot(direction), 0.0)
	var length := travelled if first else minf(TRACER_LENGTH, travelled)
	return [head - direction * length, head, length]


func _impact(i: int, hit: Dictionary, direction: Vector3) -> void:
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	impact_count += 1
	last_impact_point = point
	var definition := _definitions[i]
	impacted.emit(point, normal, definition)
	# JUG-226: daño por punto al vehículo tocado.
	var target := TrackedVehicle.of_collider(hit["collider"])
	if target != null and target.damage_model != null:
		var profile := definition.armor_profile if definition.armor_profile != null else ArmorPenetration.for_weapon(definition.weapon_id)
		var result := target.damage_model.resolve_ray_hit(hit, direction, profile, point.distance_to(_origins[i]), _sources[i])
		last_vehicle_result = result
		if int(result.get("outcome", -1)) == VehicleDamageModel.Outcome.RICOCHET:
			return
	# JUG-231: si el blanco tiene modelo de daño, el impacto ya lo dibuja VehicleDamageEffects (bola y chispas por
	# tipo); dibujar también ShellImpactEffect daba dos bolas en el mismo punto.
	var drawn_by_vehicle := target != null and target.damage_model != null
	if impact_effect != null and definition.impact_explosive != null and not drawn_by_vehicle:
		if explosions != null and impact_effect.solids == null:
			impact_effect.solids = explosions.solids
		impact_effect.play(point, normal, direction, HeBurstFx.surface_of(hit["collider"], point, explosions),
			HeBurstFx.size_of(definition.impact_explosive))
	if definition.impact_explosive == null:
		_solid_impact(i, hit, direction, target != null)
	if explosions != null and definition.impact_explosive != null:
		# El origen de la explosión queda un poco afuera de la superficie tocada.
		# JUG-233: contra la chapa de un vehículo no se dibuja la explosión de suelo (tierra, polvo, humo).
		explosions.detonate(definition.impact_explosive, point + normal * 0.05 - Vector3.UP * ExplosionService.ORIGIN_LIFT, _sources[i],
			drawn_by_vehicle)


## JUG-291: bala maciza: hiere al soldado que toca, suprime a los que pasa cerca y levanta tierra o polvo donde pega.
func _solid_impact(i: int, hit: Dictionary, direction: Vector3, on_vehicle: bool) -> void:
	var definition := _definitions[i]
	var point: Vector3 = hit["position"]
	if explosions == null:
		return
	var suppression := explosions.suppression_service()
	if suppression != null:
		suppression.report_line(String(faction_of.call(_sources[i])) if faction_of.is_valid() else "", _origins[i], point)
	var victim := hit["collider"] as Soldier
	if victim != null:
		if victim.is_capable() and definition.person_damage > 0.0 and explosions.damage_service() != null:
			var service := explosions.damage_service()
			var zone := FireControl.hit_zone_of(victim, point, direction)
			var clock := explosions.simulation_clock()
			var event := service.new_event(_sources[i], victim.entity_id, point, "bullet",
				definition.person_damage * pow(FireControl.THROUGH_WALL_DAMAGE, _walls[i]), clock.tick if clock != null else 0)
			event.hit_zone = zone
			event.direction = direction
			if service.apply(event):
				soldiers_hit += 1
				var lost := LimbLoss.bullet_zone(definition.limb_loss_chance, zone, point.y - victim.global_position.y,
					victim.posture.is_prone(), _rng)
				if not lost.is_empty():
					victim.health.amputate(lost, point - direction * 0.5)
		return
	if on_vehicle or impact_effect == null:
		return
	if impact_effect.solids == null:
		impact_effect.solids = explosions.solids
	if explosions.on_open_ground(point):
		impact_effect.play_earth(point, explosions.smoke.dust_color_at(point) if explosions.smoke != null else SmokeFluid.DEFAULT_DUST)


static func _is_shooter(collider: Object, shooter: RID) -> bool:
	var v := TrackedVehicle.of_collider(collider)
	return v != null and v.get_rid() == shooter


func _remove(i: int) -> void:
	_positions.remove_at(i)
	_velocities.remove_at(i)
	_ages.remove_at(i)
	_definitions.remove_at(i)
	_sources.remove_at(i)
	_excludes.remove_at(i)
	_origins.remove_at(i)
	_shown.remove_at(i)
	_tracer_on.remove_at(i)
	_walls.remove_at(i)

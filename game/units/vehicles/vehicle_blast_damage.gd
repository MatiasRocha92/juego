class_name VehicleBlastDamage
extends Node

## Daño de la onda expansiva a las orugas (JUG-211, D449). Escucha `ExplosionService.exploded` (el
## mismo enganche que cráteres, trincheras y estructuras) y, para cada oruga sana, toma la distancia R
## al eslabón más cercano y la carga W (kg de TNT, `ExplosiveDefinition.charge_kg`): con la distancia
## escalada de Hopkinson–Cranz Z = R / W^(1/3), el daño va de `track_blast_damage` (Z ≤
## `track_full_damage_scaled`) a 0 (Z ≥ `track_no_damage_scaled`). Si el casco tapa la línea entre la
## explosión y ese eslabón, el daño se multiplica por `hull_shadow_factor`. Solo cambia estado
## (TrackedVehicle.damage_track); lo que se ve sale de ese estado. Llamar en el hilo principal.
## JUG-226: además, a los vehículos con daño por punto les pasa la explosión entera (VehicleDamageModel.
## apply_explosion: onda sobre piezas externas, perforación por contacto y esquirlas que pegan en su punto real),
## y les da los servicios de la batalla (explosiones, daño y reloj) para herir a los ocupantes.

## Resultado de la última explosión: [{"vehicle", "track", "distance", "scaled", "damage", "shadowed", "broke"}].
var last_hits: Array[Dictionary] = []
var vehicles: Array[TrackedVehicle] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _explosions: ExplosionService
## JUG-226: dibujo de daños del mapa (VehicleDamageEffects) que se pasa a cada vehículo registrado.
var effects: Node
## JUG-226: esquirlas que tocaron vehículos en la última explosión (pruebas). Con `spread`, sube mientras se resuelven.
var last_fragment_hits: int = 0
## JUG-318: las esquirlas sobre los vehículos se resuelven de a FRAGMENTS_PER_STEP por paso de física, en orden (la
## partida); apagado, todas en la misma llamada (las pruebas miran el daño enseguida; lo apaga run_tests).
static var spread: bool = true
const FRAGMENTS_PER_STEP: int = 2
## Con más que estas en espera (una andanada) van el doble por paso.
const FRAGMENTS_CROWDED: int = 60
## Rayos en espera: [VehicleDamageModel, origen, punto, explosivo, esquirlas que vale, quién disparó].
var _fragments: Array = []


func setup(explosions: ExplosionService) -> void:
	set_physics_process(false)
	_explosions = explosions
	if explosions != null:
		explosions.exploded.connect(_on_exploded)
	for vehicle in vehicles:
		_wire(vehicle)


func register(vehicle: TrackedVehicle) -> void:
	if vehicles.has(vehicle):
		return
	vehicles.append(vehicle)
	vehicle.tree_exiting.connect(func() -> void: vehicles.erase(vehicle))
	_wire(vehicle)


## JUG-226: servicios de la batalla para el daño por punto del vehículo.
func _wire(vehicle: TrackedVehicle) -> void:
	var model := vehicle.damage_model
	if model == null:
		return
	if _explosions != null:
		model.explosions = _explosions
		model.damage = _explosions.damage_service()
		model.clock = _explosions.simulation_clock()
	if effects != null:
		model.effects = effects
		# JUG-235: el dibujo se prepara para el vehículo (arma de a poco lo que necesita para pintar sobre su chapa).
		if effects.has_method("prepare_vehicle"):
			effects.prepare_vehicle(vehicle)


## JUG-226: pasa el dibujo de daños a todos los vehículos registrados (y a los que se registren).
func set_effects(node: Node) -> void:
	effects = node
	for vehicle in vehicles:
		_wire(vehicle)


func _physics_process(_delta: float) -> void:
	var count := FRAGMENTS_PER_STEP * (2 if _fragments.size() > FRAGMENTS_CROWDED else 1)
	while count > 0 and not _fragments.is_empty():
		if _resolve_next():
			count -= 1
	if _fragments.is_empty():
		set_physics_process(false)


## Resuelve la siguiente esquirla en espera. Devuelve si costó algo (el vehículo sigue ahí).
func _resolve_next() -> bool:
	var f: Array = _fragments.pop_front()
	if not is_instance_valid(f[0]):
		return false
	var model := f[0] as VehicleDamageModel
	if not is_instance_valid(model.vehicle) or not model.vehicle.is_inside_tree():
		return false
	if model.resolve_fragment(f[1], f[2], f[3], f[4], f[5]):
		last_fragment_hits += 1
	return true


## Resuelve ya todas las esquirlas en espera (guardar la partida, pruebas).
func finish_fragments() -> void:
	while not _fragments.is_empty():
		_resolve_next()


func pending_fragments() -> int:
	return _fragments.size()


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if report.definition == null:
		return
	apply_blast(report.origin, report.definition.charge_kg)
	apply_to_damage_models(report.origin, report.definition, report.source_id)


## JUG-226: la explosión a los vehículos con daño por punto. Devuelve cuántas esquirlas los tocaron.
func apply_to_damage_models(origin: Vector3, definition: ExplosiveDefinition, source_id: String = "") -> int:
	last_fragment_hits = 0
	for vehicle in vehicles:
		if is_instance_valid(vehicle) and vehicle.is_inside_tree() and vehicle.damage_model != null:
			last_fragment_hits += vehicle.damage_model.apply_explosion(origin, definition, source_id, _fragments if spread else null)
	if not _fragments.is_empty():
		set_physics_process(true)
	return last_fragment_hits


## Aplica una explosión de `charge_kg` kg de TNT en `origin` (mundo) a las orugas registradas.
func apply_blast(origin: Vector3, charge_kg: float) -> Array[Dictionary]:
	last_hits.clear()
	if charge_kg <= 0.0:
		return last_hits
	var cube_root := pow(charge_kg, 1.0 / 3.0)
	for vehicle in vehicles:
		if not is_instance_valid(vehicle) or not vehicle.is_inside_tree():
			continue
		# JUG-233: el invencible del laboratorio no pierde la oruga.
		if vehicle.damage_model != null and vehicle.damage_model.invulnerable:
			continue
		var data := vehicle.definition
		var reach := data.track_no_damage_scaled * cube_root
		# Descarte rápido por la caja del vehículo.
		if vehicle.global_position.distance_to(origin) > reach + data.hull_length:
			continue
		var local_origin := vehicle.global_transform.affine_inverse() * origin
		if vehicle.rig.wheeled:
			_blast_wheels(vehicle, origin, cube_root, charge_kg)
			continue
		for track in 2:
			if vehicle.is_track_broken(track):
				continue
			var belt := vehicle.belts[track]
			var nearest := belt.nearest_link(local_origin)
			var link_point := vehicle.global_transform * belt.link_positions[nearest]
			var distance := link_point.distance_to(origin)
			var scaled := distance / cube_root
			var damage := blast_damage(data, scaled)
			if damage <= 0.0:
				continue
			var shadowed := _hull_blocks(vehicle, origin, link_point)
			if shadowed:
				damage *= data.hull_shadow_factor
			var broke := vehicle.damage_track(track, damage, link_point, origin)
			last_hits.append({"vehicle": vehicle.entity_id, "track": track, "distance": distance, "scaled": scaled,
				"damage": damage, "shadowed": shadowed, "broke": broke})
	return last_hits


## JUG-291: la onda revienta los neumáticos cercanos (misma curva que la oruga).
func _blast_wheels(vehicle: TrackedVehicle, origin: Vector3, cube_root: float, charge_kg: float) -> void:
	if vehicle.damage_model == null:
		return
	for i in vehicle.road_wheels.size():
		var point := vehicle.global_transform * vehicle.road_wheel_center(i)
		var distance := maxf(0.0, point.distance_to(origin) - vehicle.road_wheels[i].radius)
		var damage := blast_damage(vehicle.definition, distance / cube_root)
		if damage <= 0.0:
			continue
		if _hull_blocks(vehicle, origin, point):
			damage *= vehicle.definition.hull_shadow_factor
		vehicle.damage_model.damage_wheel(i, damage, charge_kg, origin)
		last_hits.append({"vehicle": vehicle.entity_id, "wheel": i, "distance": distance, "damage": damage})


## Daño a la oruga para una distancia escalada `scaled` (m/kg^(1/3)).
static func blast_damage(data: VehicleDefinition, scaled: float) -> float:
	var span := data.track_no_damage_scaled - data.track_full_damage_scaled
	if span <= 0.0:
		return data.track_blast_damage if scaled <= data.track_full_damage_scaled else 0.0
	return data.track_blast_damage * clampf((data.track_no_damage_scaled - scaled) / span, 0.0, 1.0)


## El casco de `vehicle` está entre `origin` y `target` (a más de 30 cm del eslabón).
func _hull_blocks(vehicle: TrackedVehicle, origin: Vector3, target: Vector3) -> bool:
	_ray.from = origin
	_ray.to = target
	_ray.collision_mask = TrackedVehicle.VEHICLE_LAYER
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or hit["collider"] != vehicle:
		return false
	return (hit["position"] as Vector3).distance_to(target) > 0.3

class_name RocketProjectiles
extends Node3D

## JUG-230: cohetes de lanzador portátil en vuelo (RPG-7 con PG-7VL / PG-7V; ficha RocketDefinition). Cada paso de
## física (reloj de simulación: el delta del paso) el cohete:
## 1. alinea la nariz con el aire relativo (velocidad − viento) a `weathervane_rate` (aletas: efecto veleta);
## 2. suma gravedad, resistencia (drag_k × |v aire|², contra el aire relativo) y, si el sostenedor está encendido
##    (desde `ignition_distance_m` recorridos y durante `burn_seconds`), empuje A LO LARGO DE LA NARIZ: con viento
##    cruzado la nariz mira hacia el viento y el cohete se curva hacia él mientras empuja; apagado, el viento lo
##    arrastra un poco a favor;
## 3. un rayo entre la posición vieja y la nueva busca lo que toca (mundo, soldados, obstáculos, vehículos, torreta).
## Al tocar: la espoleta de nariz no inicia con impacto rasante (ArmorPenetration.fuze_fails; en un vehículo lo decide
## su VehicleDamageModel con la cara real de la chapa): el cohete patina y sigue (como mucho MAX_GRAZES veces). Si
## inicia: contra un vehículo con daño por punto, el chorro lo resuelve su modelo (resolve_ray_hit con la ficha HEAT);
## además la cabeza estalla por ExplosionService (onda y esquirlas a soldados, piezas externas; sin agujero por
## contacto: shaped_charge). A los `self_destruct_s` estalla en el aire.
## Contrachorro al disparar (`fire`): daño «blast» / derribo / aturdimiento a los soldados en el cono de atrás (con
## línea libre), y una pared a menos de `backblast_wall_m` detrás se lo devuelve al tirador.
## El dibujo (cuerpo, llama del motor) son pocos nodos por cohete (hay pocos a la vez); la lógica no depende de él.
## Llamar en el hilo principal.

signal launched(origin: Vector3, direction: Vector3, definition: RocketDefinition)
signal detonated(point: Vector3, result: Dictionary)
signal grazed(point: Vector3)

## Lo que tocan: mundo (1), soldados (2), obstáculos (7), vehículos (8) y torreta/rampa (10).
const HIT_MASK: int = 1 | 2 | (1 << 6) | (1 << 7) | (1 << 9)
## Lo que tapa el contrachorro (mundo y obstáculos).
const WALL_MASK: int = 1 | (1 << 6)
const MAX_ROCKETS: int = 32
const MAX_GRAZES: int = 2
## Lo que queda en el suelo un cohete que no detonó.
const DUD_SECONDS: float = 60.0
## Al patinar conserva esto de la velocidad a lo largo de la superficie y rebota esto de la normal.
const GRAZE_KEEP: float = 0.65
const GRAZE_BOUNCE: float = 0.15
const BODY_COLOR: Color = Color(0.32, 0.36, 0.22)
const FLAME_COLOR: Color = Color(1.0, 0.62, 0.22)


class Rocket:
	extends RefCounted
	var definition: RocketDefinition
	var position: Vector3 = Vector3.ZERO
	var velocity: Vector3 = Vector3.ZERO
	var heading: Vector3 = Vector3.FORWARD
	var age: float = 0.0
	var travelled: float = 0.0
	## Edad a la que encendió el sostenedor (−1: todavía no).
	var ignite_age: float = -1.0
	var origin: Vector3 = Vector3.ZERO
	var source_id: String = ""
	var exclude: RID = RID()
	var grazes: int = 0
	var node: Node3D
	var flame: Node3D

	func burning() -> bool:
		return ignite_age >= 0.0 and age - ignite_age < definition.burn_seconds


var explosions: ExplosionService
## Para el contrachorro (soldados registrados, daño y reloj).
var registry: EntityRegistry
var damage: DamageService
var clock: SimulationClock
## Viento base (m/s, mundo); con `wind_varies` gira y sopla como el del humo (SmokeWind, reloj de simulación).
var wind_base: Vector3 = Vector3.ZERO
var wind_varies: bool = true
## Medidas y resultados (pruebas y HUD).
var fired_count: int = 0
var detonation_count: int = 0
var graze_count: int = 0
var screen_count: int = 0
var self_destruct_count: int = 0
var last_result: Dictionary = {}
var last_backblast: Array[Dictionary] = []
var last_physics_usec: int = 0
var last_impact_usec: int = 0
var rockets: Array[Rocket] = []
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _body_mesh: Mesh
var _flame_mesh: Mesh


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_ray.collision_mask = HIT_MASK
	_ray.collide_with_areas = false
	_rng.seed = 230
	var body := CylinderMesh.new()
	body.top_radius = 0.035
	body.bottom_radius = 0.047
	body.height = 0.95
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = BODY_COLOR
	body.material = body_material
	_body_mesh = body
	var flame := SphereMesh.new()
	flame.radius = 0.14
	flame.height = 0.5
	var flame_material := StandardMaterial3D.new()
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_material.albedo_color = FLAME_COLOR
	flame_material.emission_enabled = true
	flame_material.emission = FLAME_COLOR
	flame_material.emission_energy_multiplier = 6.0
	flame.material = flame_material
	_flame_mesh = flame


func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


## Viento que sopla ahora (m/s, mundo).
func wind_now() -> Vector3:
	return SmokeWind.apply(wind_base, SmokeWind.now()) if wind_varies else wind_base


## Dispara un cohete de `definition` desde `origin` hacia `direction` (con la dispersión de la ficha). `exclude`: el
## cuerpo del tirador si es un vehículo. Aplica el contrachorro. Devuelve el cohete.
func fire(definition: RocketDefinition, origin: Vector3, direction: Vector3, source_id: String = "",
		exclude: RID = RID(), with_spread: bool = true) -> Rocket:
	if rockets.size() >= MAX_ROCKETS:
		_remove(0)
	var dir := direction.normalized()
	if with_spread:
		dir = LineOfFire.spread_direction(dir, definition.spread_deg, _rng)
	var r := Rocket.new()
	r.definition = definition
	r.position = origin
	r.origin = origin
	r.velocity = dir * definition.muzzle_velocity
	r.heading = dir
	r.source_id = source_id
	r.exclude = exclude
	if is_inside_tree():
		_make_visual(r)
		backblast(definition, origin, dir, source_id)
	rockets.append(r)
	fired_count += 1
	launched.emit(origin, dir, definition)
	return r


## Un paso de vuelo de `r` con viento `wind` (m/s) y gravedad `gravity` (m/s²), sin colisiones (lo usan el vuelo, la
## puntería y las pruebas).
static func advance(r: Rocket, wind: Vector3, gravity: float, delta: float) -> void:
	var d := r.definition
	var air := r.velocity - wind
	var speed := air.length()
	if speed > 1.0:
		r.heading = r.heading.slerp(air / speed, 1.0 - exp(-d.weathervane_rate * delta)).normalized()
	if r.ignite_age < 0.0 and r.travelled >= d.ignition_distance_m:
		r.ignite_age = r.age
	var accel := Vector3.DOWN * gravity - air * speed * d.drag_k
	if r.burning():
		accel += r.heading * d.thrust_accel
	r.velocity += accel * delta
	var step := r.velocity * delta
	r.position += step
	r.travelled += step.length()
	r.age += delta


## Dirección de tiro desde `origin` para pasar por `target` sin viento (alza del visor: compensa la caída). La da la
## simulación misma, con unas pocas iteraciones; no compensa el viento (eso lo corrige el tirador).
static func aim_direction(definition: RocketDefinition, origin: Vector3, target: Vector3, gravity: float = 9.8) -> Vector3:
	var to := target - origin
	var flat := Vector3(to.x, 0.0, to.z)
	var horizontal := flat.length()
	if horizontal < 1.0:
		return to.normalized()
	var flat_dir := flat / horizontal
	var pitch := atan2(to.y, horizontal)
	var dt := 1.0 / 60.0
	for iteration in 5:
		var r := Rocket.new()
		r.definition = definition
		var dir := (flat_dir * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		r.velocity = dir * definition.muzzle_velocity
		r.heading = dir
		var reached := false
		while r.age < definition.self_destruct_s:
			var before := r.position
			advance(r, Vector3.ZERO, gravity, dt)
			var along := Vector3(r.position.x, 0.0, r.position.z).dot(flat_dir)
			if along >= horizontal:
				var before_along := Vector3(before.x, 0.0, before.z).dot(flat_dir)
				var f := (horizontal - before_along) / maxf(along - before_along, 0.001)
				var height := lerpf(before.y, r.position.y, f)
				pitch += atan2(to.y - height, horizontal)
				reached = true
				break
		if not reached:
			break
	return (flat_dir * cos(pitch) + Vector3.UP * sin(pitch)).normalized()


func active_count() -> int:
	return rockets.size()


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or rockets.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var space := get_world_3d().direct_space_state
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var wind := wind_now()
	var i := 0
	while i < rockets.size():
		var r := rockets[i]
		var from := r.position
		advance(r, wind, gravity, delta)
		_ray.from = from
		_ray.to = r.position
		var own: Array[RID] = []
		if r.exclude.is_valid():
			own.append(r.exclude)
		_ray.exclude = own
		var hit := space.intersect_ray(_ray)
		# JUG-339: antes de la chapa puede haber una reja o una jaula.
		var screen := VehicleArmorKit.screen_hit(from, hit.get("position", r.position), r.definition.armor.caliber_mm * 0.0005, r.exclude) \
			if r.definition.armor != null else {}
		if not screen.is_empty():
			_hit_screen(r, screen, space)
			_remove(i)
			continue
		if not hit.is_empty():
			if _impact(r, hit):
				_remove(i)
				continue
		elif r.age >= r.definition.self_destruct_s:
			self_destruct_count += 1
			_detonate(r, r.position, Vector3.UP, {"outcome_name": "autodestrucción", "self_destruct": true})
			_remove(i)
			continue
		_update_visual(r)
		i += 1
	last_physics_usec = Time.get_ticks_usec() - t0


## Toca algo: patina (devuelve false y sigue) o detona (true).
func _impact(r: Rocket, hit: Dictionary) -> bool:
	var t0 := Time.get_ticks_usec()
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit.get("normal", -r.velocity.normalized())
	var direction := r.velocity.normalized()
	var profile := r.definition.armor
	var target := TrackedVehicle.of_collider(hit["collider"])
	var result: Dictionary = {}
	var fails := false
	if target != null and target.damage_model != null and profile != null:
		result = target.damage_model.resolve_ray_hit(hit, direction, profile, r.travelled, r.source_id)
		fails = bool(result.get("fuze_failed", false))
		point = result.get("point", point)
	elif hit["collider"] is Soldier:
		fails = false
	elif profile != null:
		var angle := rad_to_deg(acos(clampf(-direction.dot(normal), -1.0, 1.0)))
		fails = profile.fuze_fails(angle, _rng)
		result = {"angle_deg": angle}
	if fails and r.grazes < MAX_GRAZES:
		r.grazes += 1
		graze_count += 1
		var n := normal.normalized()
		var v := r.velocity
		var into := v.dot(n)
		r.velocity = (v - n * into) * GRAZE_KEEP + n * absf(into) * GRAZE_BOUNCE
		r.heading = r.velocity.normalized()
		r.position = point + n * 0.05
		result["outcome_name"] = "rasante: no detonó"
		last_result = result
		last_impact_usec = Time.get_ticks_usec() - t0
		grazed.emit(point)
		return false
	if fails:
		# Tercera vez rasante: queda sin detonar (fallado).
		result["outcome_name"] = "falló (sin detonar)"
		result["dud"] = true
		last_result = result
		last_impact_usec = Time.get_ticks_usec() - t0
		return true
	_detonate(r, point, normal, result)
	last_impact_usec = Time.get_ticks_usec() - t0
	return true


## Toca una reja o una jaula: la aplasta sin detonar, o detona ahí y el chorro sigue hasta la chapa.
func _hit_screen(r: Rocket, screen: Dictionary, space: PhysicsDirectSpaceState3D) -> void:
	var t0 := Time.get_ticks_usec()
	var direction := r.velocity.normalized()
	var point: Vector3 = screen["point"]
	var kit: VehicleArmorKit = screen["kit"]
	kit.punch(screen)
	screen_count += 1
	if VehicleArmorKit.screen_stops(screen, r.definition.armor, _rng):
		last_result = {"outcome_name": "la reja lo aplastó: no detonó", "screen": true, "dud": true, "detonation_point": point,
			"flight_s": r.age, "travelled_m": r.travelled}
		_drop_dud(r, point, direction)
		last_impact_usec = Time.get_ticks_usec() - t0
		return
	var result := VehicleArmorKit.jet(space, _ray, screen, direction, r.definition.armor, r.travelled, r.source_id)
	if result.is_empty():
		result["outcome_name"] = "detonó en la reja"
	result["screen"] = true
	_detonate(r, point, -direction, result)
	last_impact_usec = Time.get_ticks_usec() - t0


## El cohete aplastado rebota y cae al suelo.
func _drop_dud(r: Rocket, point: Vector3, direction: Vector3) -> void:
	var body := RigidBody3D.new()
	body.name = "RocketDud"
	body.collision_layer = 0
	body.collision_mask = VehiclePartVisuals.DEBRIS_MASK
	body.mass = 2.2
	var visual := MeshInstance3D.new()
	visual.mesh = _body_mesh
	visual.rotation.x = PI * 0.5
	body.add_child(visual)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.09, 0.09, 0.95)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	var at := point - direction * 0.45
	body.look_at_from_position(at, at + direction, Vector3.UP if absf(direction.y) < 0.95 else Vector3.RIGHT)
	body.linear_velocity = -direction * _rng.randf_range(1.5, 4.0) + Vector3(_rng.randf_range(-1.5, 1.5), 1.0, _rng.randf_range(-1.5, 1.5))
	body.angular_velocity = Vector3(_rng.randf_range(-7, 7), _rng.randf_range(-7, 7), _rng.randf_range(-7, 7))
	get_tree().create_timer(DUD_SECONDS, false, true).timeout.connect(body.queue_free)


func _detonate(r: Rocket, point: Vector3, normal: Vector3, result: Dictionary) -> void:
	detonation_count += 1
	result["detonated"] = true
	result["detonation_point"] = point
	result["flight_s"] = r.age
	result["travelled_m"] = r.travelled
	last_result = result
	if explosions != null and r.definition.warhead != null:
		explosions.detonate(r.definition.warhead, point + normal.normalized() * 0.1 - Vector3.UP * ExplosionService.ORIGIN_LIFT,
			r.source_id)
	detonated.emit(point, result)


## Contrachorro de un disparo desde `origin` hacia `direction`: soldados en el cono de atrás (con línea libre) y la
## pared detrás del tirador. Devuelve [{"id", "distance", "effect"}].
func backblast(definition: RocketDefinition, origin: Vector3, direction: Vector3, source_id: String = "") -> Array[Dictionary]:
	last_backblast.clear()
	if registry == null or not is_inside_tree():
		return last_backblast
	var space := get_world_3d().direct_space_state
	var back := -direction.normalized()
	var cos_half := cos(deg_to_rad(definition.backblast_half_angle_deg))
	var tick := clock.tick if clock != null else 0
	var wall := PhysicsRayQueryParameters3D.create(origin, origin + back * definition.backblast_wall_m, WALL_MASK)
	var reflected := not space.intersect_ray(wall).is_empty()
	for soldier in registry.soldiers():
		if not is_instance_valid(soldier) or soldier.is_dead() or soldier.collision_layer == 0:
			continue
		var chest := soldier.global_position + Vector3.UP * 0.9
		if soldier.entity_id == source_id:
			if reflected:
				_backblast_hit(soldier, definition.backblast_damage * 0.5, origin, back, tick, source_id, 0.0, "pared detrás")
			continue
		var rel := chest - origin
		var distance := rel.length()
		if distance > definition.backblast_range_m or distance < 0.01 or rel.dot(back) / distance < cos_half:
			continue
		var line := PhysicsRayQueryParameters3D.create(origin, chest, WALL_MASK)
		if not space.intersect_ray(line).is_empty():
			continue
		var effect := "aturdido"
		if distance < definition.backblast_lethal_m:
			_backblast_hit(soldier, definition.backblast_damage * (1.0 - distance / definition.backblast_lethal_m), origin,
				rel / distance, tick, source_id, distance, "herido")
			effect = "herido"
		if soldier.is_capable():
			if distance < definition.backblast_knockdown_m:
				soldier.knock_down(rel / distance * lerpf(1.2, 0.4, distance / definition.backblast_knockdown_m),
					lerpf(6.0, 3.0, distance / definition.backblast_knockdown_m), distance < definition.backblast_lethal_m)
				effect = "derribado" if effect == "aturdido" else effect
			else:
				soldier.stagger(lerpf(3.0, 1.0, distance / definition.backblast_range_m))
		last_backblast.append({"id": soldier.entity_id, "distance": distance, "effect": effect})
	return last_backblast


func _backblast_hit(soldier: Soldier, amount: float, origin: Vector3, direction: Vector3, tick: int, source_id: String,
		distance: float, effect: String) -> void:
	if damage == null or amount <= 0.0:
		return
	var event := damage.new_event(source_id, soldier.entity_id, origin, "blast", amount, tick)
	event.hit_zone = "body"
	event.direction = direction
	damage.apply(event)
	if effect == "pared detrás":
		last_backblast.append({"id": soldier.entity_id, "distance": distance, "effect": effect})


func _make_visual(r: Rocket) -> void:
	var node := Node3D.new()
	node.name = "Rocket"
	var body := MeshInstance3D.new()
	body.mesh = _body_mesh
	body.rotation.x = PI * 0.5
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(body)
	var flame := MeshInstance3D.new()
	flame.mesh = _flame_mesh
	flame.position = Vector3(0.0, 0.0, 0.6)
	flame.scale = Vector3(1.0, 1.0, 2.2)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.visible = false
	node.add_child(flame)
	add_child(node)
	r.node = node
	r.flame = flame
	_update_visual(r)


func _update_visual(r: Rocket) -> void:
	if r.node == null:
		return
	var up := Vector3.UP if absf(r.heading.y) < 0.99 else Vector3.RIGHT
	r.node.global_transform = Transform3D(Basis.looking_at(r.heading, up), r.position)
	r.flame.visible = r.burning()


func _remove(i: int) -> void:
	var r := rockets[i]
	if r.node != null and is_instance_valid(r.node):
		r.node.queue_free()
	rockets.remove_at(i)

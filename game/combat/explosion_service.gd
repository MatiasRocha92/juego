class_name ExplosionService
extends Node

## Explosiones de una batalla (RTS-025, D128). Una explosión es un hecho de simulación: lanza
## `fragment_count` rayos de metralla en direcciones repartidas por igual y, dentro del radio
## letal, la onda alcanza a quien tiene línea directa al pecho. Rayos y línea son los de las
## balas (LineOfFire): el primer cuerpo o pared que tocan los para, así que la cobertura, la
## trinchera y tumbarse protegen sin reglas aparte. No hay daño por área sin línea.
## Cada alcance es un DamageEvent que pasa por DamageService («fragment» o «blast»). También
## suprime a quien está cerca.
## JUG-066 (D250, M4-H): fuera del radio letal, la onda derriba (empuja, tira al suelo y aturde) o
## solo aturde según la distancia (`knockdown_radius`, `stagger_radius`); detrás de algo que tapa
## la línea al pecho la distancia cuenta COVERED_BLAST_FACTOR veces y tumbado el derribo llega a
## PRONE_KNOCKDOWN_FACTOR del radio. A quien alcanza la onda dentro del radio letal le puede
## arrancar el miembro más cercano (`HealthComponent.amputate`). Todo con la semilla de la batalla.
## Llamar desde el hilo principal (usa el espacio de física).

signal exploded(report: ExplosionReport)

## Altura del origen sobre el punto de impacto: lo que se levanta del suelo una granada.
const ORIGIN_LIFT: float = 0.15
## JUG-262: de la metralla que saldría hacia arriba en un estallido en el aire, la parte que sale hacia abajo (la vaina
## se abre sobre todo de costado y hacia adelante, y baja: casi todo pega en el suelo).
const AIRBURST_DOWN_SHARE: float = 0.8
## Detrás de algo que tapa la línea al pecho, la presión de supresión se reduce a esto.
const COVERED_PRESSURE_FACTOR: float = 0.5
## JUG-066: detrás de algo que tapa la línea al pecho, la onda llega como desde esto veces más lejos.
const COVERED_BLAST_FACTOR: float = 1.5
## JUG-066: tumbado, el derribo llega a esta parte de `knockdown_radius`.
const PRONE_KNOCKDOWN_FACTOR: float = 0.7
## JUG-066: dónde están los miembros respecto a los pies (m: de lado, altura), para elegir el más
## cercano a la explosión. Lógico, sin leer el modelo.
const LIMB_OFFSETS: Dictionary = {
	"left_leg": Vector2(-0.15, 0.35), "right_leg": Vector2(0.15, 0.35),
	"left_arm": Vector2(-0.3, 1.1), "right_arm": Vector2(0.3, 1.1),
}
## JUG-066: lo que se pierde de cada miembro: la parte pequeña (distal) y la grande.
const AMPUTATION_ZONES: Dictionary = {
	"left_leg": ["foot_left", "shin_left"], "right_leg": ["foot_right", "shin_right"],
	"left_arm": ["hand_left", "forearm_left"], "right_arm": ["hand_right", "forearm_right"],
}

## Resultado de una explosión. `fragment_hits`: entity_id → fragmentos que lo alcanzaron.
class ExplosionReport:
	extends RefCounted
	var explosion_id: String = ""
	var explosive_id: String = ""
	## JUG-105: el proyectil (cráter y demás datos del perfil).
	var definition: ExplosiveDefinition
	var source_id: String = ""
	var origin: Vector3 = Vector3.ZERO
	var tick: int = 0
	var fragment_hits: Dictionary = {}
	## entity_id → punto del impacto de cada fragmento (para la zona del cuerpo).
	var fragment_points: Dictionary = {}
	var blast_ids: Array[String] = []
	## entity_id → presión de supresión aplicada.
	var pressure_by_id: Dictionary = {}
	## JUG-066: entity_id → {"push": Vector3 (m), "seconds": float, "drops": bool} de los derribados.
	var knockdowns: Dictionary = {}
	## JUG-066: entity_id → segundos de aturdimiento de los que solo se tambalean.
	var staggers: Dictionary = {}
	## JUG-066: entity_id → zona arrancada (AMPUTATION_ZONES).
	var amputations: Dictionary = {}
	## JUG-068 (D252): entity_id → zonas del destrozo (LimbLoss.devastation_zones), varias a la vez.
	var devastations: Dictionary = {}
	## Eventos aplicados (vacío en `simulate`).
	var events: Array[DamageEvent] = []
	## JUG-262: reventó en el aire (espoleta de proximidad): `origin` está `airburst_height_m` sobre `ground_point`.
	var airburst: bool = false
	## JUG-287: velocidad (m/s) del misil que explotó y siguió de largo (contra un árbol); cero: nada sigue.
	var carry: Vector3 = Vector3.ZERO
	## Punto del suelo bajo la explosión (el que se pidió).
	var ground_point: Vector3 = Vector3.ZERO
	## JUG-262: dónde pegó en el suelo (o en lo que no es un soldado) la metralla de un estallido en el aire (marca y
	## polvo). Vacío si estalló en el suelo.
	var ground_hits := PackedVector3Array()

	func hits_on(entity_id: String) -> int:
		return fragment_hits.get(entity_id, 0)


var enabled: bool = true
## JUG-120: con qué chocan el polvo y la onda que se ven (null: se mueven libres).
var solids: SolidField
## JUG-121: el gas de las explosiones (hecho de simulación; null: sin gas).
var gas: GasService
## JUG-123: humo volumétrico (fluido en la GPU); null sin GPU.
var smoke: SmokeVolumes
## JUG-122: lo que tardó en crear el gas y el efecto de la última explosión (medidas).
var last_effect_usec: int = 0
## JUG-120: lo último que se dibujó (pruebas y capturas).
var last_effect: ExplosionEffect
## Explosiones resueltas (pruebas y medidas).
var explosion_count: int = 0
var _registry: EntityRegistry
var _damage: DamageService
var _suppression: SuppressionService
var _clock: SimulationClock
var _world: Node3D
var _effects_parent: Node3D
## JUG-239: tierra que salta en los impactos chicos en el suelo (se crea con el primero).
var shell_splash: ShellImpactEffect
var _rng := RandomNumberGenerator.new()
var _last_number: int = 0
var _soldiers: Array[Soldier] = []


## `world`: de dónde sale el espacio de física; `effects_parent`: dónde se dibuja (null: nada).
func setup(registry: EntityRegistry, damage: DamageService, suppression: SuppressionService,
		clock: SimulationClock, world: Node3D, effects_parent: Node3D = null) -> void:
	_registry = registry
	_damage = damage
	_suppression = suppression
	_clock = clock
	_world = world
	_effects_parent = effects_parent


## F8-3 (JUG-114): el servicio de daño y el reloj, para el daño del escombro que cae (StructureService).
func damage_service() -> DamageService:
	return _damage


func suppression_service() -> SuppressionService:
	return _suppression


func simulation_clock() -> SimulationClock:
	return _clock


func register(soldier: Soldier) -> void:
	_soldiers.append(soldier)
	soldier.tree_exiting.connect(func() -> void: _soldiers.erase(soldier))


## Siembra las direcciones de la metralla (Lab.reseed, D086).
func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


## Explota `definition` en `ground_point` (punto del suelo), causada por `source_id`
## ("" si no hay causante). Aplica daño y supresión. Devuelve el informe.
## JUG-233: `on_metal`: estalla contra la chapa de un vehículo (25 mm HEI): el daño es el mismo, pero no se dibuja
## la explosión de suelo (terrones, polvo y humo de tierra); lo que se ve lo dibuja VehicleDamageEffects.
## JUG-260: `incoming`: hacia dónde venía el proyectil (fuego indirecto); solo cambia el dibujo (la mariposa revienta a
## los costados de la trayectoria y la tierra sale algo más hacia adelante). Cero: sin dirección.
## Medidas (herramientas): µs de cada etapa de la última explosión.
var stage_usec: Dictionary[String, int] = {}


func detonate(definition: ExplosiveDefinition, ground_point: Vector3, source_id: String = "", on_metal: bool = false,
		incoming: Vector3 = Vector3.ZERO, passes_through: bool = false) -> ExplosionReport:
	var began := Time.get_ticks_usec()
	var report := _resolve(definition, ground_point, _rng)
	stage_usec["metralla"] = Time.get_ticks_usec() - began
	began = Time.get_ticks_usec()
	if passes_through:
		report.carry = incoming
	report.source_id = source_id
	if not enabled:
		return report
	_last_number += 1
	explosion_count += 1
	report.explosion_id = "EXP-%06d" % _last_number
	report.tick = _clock.tick
	# La onda primero: dentro del radio letal, la metralla ya no cambia nada.
	for entity_id in report.blast_ids:
		var victim := _registry.get_entity(entity_id) as Soldier
		_apply(report, victim, "blast", definition.blast_damage, victim.get_aim_point())
	stage_usec["  onda"] = Time.get_ticks_usec() - began
	var cut := Time.get_ticks_usec()
	for entity_id: String in report.fragment_hits:
		var victim := _registry.get_entity(entity_id) as Soldier
		for point: Vector3 in report.fragment_points[entity_id]:
			_apply(report, victim, "fragment", definition.fragment_damage, point)
	stage_usec["  esquirlas"] = Time.get_ticks_usec() - cut
	cut = Time.get_ticks_usec()
	for entity_id: String in report.amputations:
		var maimed := _registry.get_entity(entity_id) as Soldier
		if maimed != null:
			maimed.health.amputate(report.amputations[entity_id], report.origin)
	for entity_id: String in report.devastations:
		var torn := _registry.get_entity(entity_id) as Soldier
		if torn != null:
			for zone: String in report.devastations[entity_id]:
				torn.health.amputate(zone, report.origin)
	stage_usec["  miembros"] = Time.get_ticks_usec() - cut
	cut = Time.get_ticks_usec()
	for entity_id: String in report.knockdowns:
		var knocked := _registry.get_entity(entity_id) as Soldier
		if knocked != null and knocked.is_capable():
			var spec: Dictionary = report.knockdowns[entity_id]
			knocked.knock_down(spec["push"], spec["seconds"], spec["drops"])
	for entity_id: String in report.staggers:
		var shaken := _registry.get_entity(entity_id) as Soldier
		if shaken != null and shaken.is_capable():
			shaken.stagger(report.staggers[entity_id])
	stage_usec["  derribos"] = Time.get_ticks_usec() - cut
	if _suppression != null:
		for entity_id: String in report.pressure_by_id:
			var soldier := _registry.get_entity(entity_id) as Soldier
			if soldier != null and soldier.is_capable():
				_suppression.add_pressure(soldier, report.pressure_by_id[entity_id])
	var t0 := Time.get_ticks_usec()
	stage_usec["bajas"] = t0 - began
	if gas != null:
		gas.add_blast(report.origin, definition.charge_kg)
	if report.airburst:
		_airburst_effects(report, definition)
	elif _effects_parent != null and not on_metal and definition.shell_burst:
		_shell_splash(report.origin - Vector3.UP * ORIGIN_LIFT)
	elif _effects_parent != null and not on_metal:
		var mud := mud_amount(report.origin)
		last_effect = ExplosionEffect.spawn(_effects_parent, report.origin, definition, solids, hash(report.explosion_id), incoming, mud, passes_through)
		last_effect.clods.rest_sink = clod_rest
		if mud > 0.0 and mud_splats != null:
			_splash_mud(last_effect, report.origin)
		if smoke != null and definition.missile_blast:
			smoke.add_missile_blast(last_effect.start_point, last_effect.visual_kg, incoming, passes_through)
		elif smoke != null:
			smoke.add_blast(last_effect.start_point, last_effect.visual_kg, last_effect.jet_velocities,
				last_effect.spread, smoke.dust_color_at(report.origin), last_effect.style_extras())
		if smoke != null:
			if not last_effect.impacts.impact_sink.is_valid():
				last_effect.clods.impact_sink = smoke.add_earth_puff
				last_effect.impacts.impact_sink = smoke.add_impact_dust
	last_effect_usec = Time.get_ticks_usec() - t0
	stage_usec["dibujo"] = last_effect_usec
	began = Time.get_ticks_usec()
	exploded.emit(report)
	stage_usec["escuchan"] = Time.get_ticks_usec() - began
	return report


## JUG-239: lo que se ve de un proyectil chico que estalla en `point` fuera de un vehículo: si pegó en el suelo, tierra
## o nieve que salta y una nubecita de polvo del color del suelo; siempre, una bocanada gris oscura chica del
## explosivo que queda unos segundos. En una pared (nada sólido debajo) no salta tierra.
## JUG-246: onda de polvo de un impacto chico en el suelo: anillos (radio m, polvo) puestos todos de una vez.
## JUG-247: distancia (m) a la que on_open_ground mira si el suelo sigue alrededor.
const SHELL_GROUND_PROBE_M: float = 1.2
const SHELL_DUST_RINGS: Array[Vector2] = [Vector2(0.5, 1.6), Vector2(1.1, 1.2), Vector2(1.8, 0.8), Vector2(2.6, 0.45),
	Vector2(3.4, 0.2)]


## JUG-247: si `point` está sobre el terreno abierto (no una pared, un techo ni un objeto en alto): sólido justo debajo
## y bien abajo (bajo el terreno todo es sólido; bajo un techo o un objeto hay aire), y alrededor, a SHELL_GROUND_PROBE_M,
## el suelo sigue a la misma altura sin nada encima (en la base de una pared un lado queda dentro de la pared; en el
## borde de un objeto, el otro lado no tiene suelo). Sin campo de sólidos: sí. La onda de polvo y la tierra que salta
## solo salen en el terreno; el usuario: «se genera una onda de polvo en el aire donde no hay nada».
func on_open_ground(point: Vector3) -> bool:
	if solids == null:
		return true
	if not solids.is_solid(point + Vector3.DOWN * 0.4) or not solids.is_solid(point + Vector3.DOWN * 1.4):
		return false
	var good := 0
	var above := point + Vector3.UP * 0.3
	for k in 8:
		var dir := Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0))
		var q := point + dir * SHELL_GROUND_PROBE_M
		# Libre a la altura de la onda (sin paredes ni objetos en el camino) y con suelo debajo al final.
		if solids.clearance(above, dir, SHELL_GROUND_PROBE_M) >= SHELL_GROUND_PROBE_M - 0.01 \
				and solids.is_solid(q + Vector3.DOWN * 0.45):
			good += 1
	return good >= 6


## JUG-273: barro en el suelo de `point` (0 a 1): (punto) -> float. Vacío: nunca.
var ground_mud: Callable
## JUG-313: si el suelo de `point` es duro (asfalto, hormigón): (punto) -> bool. Vacío: nunca.
var ground_hard: Callable
## JUG-273: barro que queda pegado donde cae (puede faltar).
var mud_splats: MudSplats
## JUG-319: los terrones que caen dentro de una trinchera se quedan (func(punto, tamaño, color) -> bool).
var clod_rest: Callable
## Salpicaduras de un proyectil chico (25 mm) en el barro.
const SHELL_MUD_SPLATS: int = 5


func mud_amount(point: Vector3) -> float:
	var mud := clampf(float(ground_mud.call(point)), 0.0, 1.0) if ground_mud.is_valid() else 0.0
	return mud if mud >= ExplosionEffect.MUD_MIN else 0.0


func is_hard_ground(point: Vector3) -> bool:
	return ground_hard.is_valid() and bool(ground_hard.call(point))


## Lo que cae de una explosión en el barro salpica y se pega (los terrones quedan como pedazos) en vez de levantar polvo.
func _splash_mud(effect: ExplosionEffect, origin: Vector3) -> void:
	var color := mud_splats.color_at(origin)
	var splats := mud_splats
	effect.impacts.impact_sink = func(at: Vector3, size: float, velocity: Vector3) -> void:
		splats.land(at, velocity, size, color)
	effect.clods.mud_sink = func(at: Vector3, velocity: Vector3, size: float, _shade: Color) -> bool:
		return splats.land(at, velocity, size, color, true)


func _shell_splash(point: Vector3) -> void:
	if shell_splash == null:
		shell_splash = ShellImpactEffect.new()
		shell_splash.name = "ShellSplash"
		_effects_parent.add_child(shell_splash)
	shell_splash.solids = solids
	var on_ground := on_open_ground(point)
	var dust := smoke.dust_color_at(point) if smoke != null else SmokeFluid.DEFAULT_DUST
	if on_ground:
		shell_splash.play_earth(point, dust)
		if mud_splats != null and mud_amount(point) > 0.0:
			for k in SHELL_MUD_SPLATS:
				var out := Vector3.RIGHT.rotated(Vector3.UP, hash(point) + TAU * k / SHELL_MUD_SPLATS)
				mud_splats.land(point + out * (0.4 + 0.25 * (k % 3)), out * 2.0 + Vector3.DOWN * 3.0, 0.06, mud_splats.color_at(point))
	if smoke == null:
		return
	var fluid := smoke.fire_volume(point, true)
	if fluid == null:
		return
	# JUG-246: humo del explosivo más grande (gris oscuro que sube y queda unos segundos) y, en el suelo, la onda de polvo:
	# una mancha baja que aparece de golpe (más polvo cerca, más fino lejos, color del suelo); en una pared, polvo del
	# material y el humo.
	if on_ground:
		fluid.add_earth_puff(point, 0.35, dust)
		for k in SHELL_DUST_RINGS.size():
			var ring: Vector2 = SHELL_DUST_RINGS[k]
			fluid.add_shock_dust_ring(point, ring.x, ring.y, 1.5, dust, lerpf(1.0, 0.6, float(k) / (SHELL_DUST_RINGS.size() - 1)))
	else:
		fluid.add_impact_dust(point, 0.8, Vector3.UP * 1.0, dust.lerp(GroundDust.MASONRY, 0.6))
	# JUG-313 (dibujos/explosion-25mm-30mm-HE.png): humo bajo y chico, del polvo del lugar con algo de hollín, encendido por
	# dentro un instante; se abre en dos o tres lóbulos distintos en cada impacto.
	fluid.add_hot_smoke(point + Vector3.UP * 0.4, 0.9, 0.1, 0.55, 1.45, Vector3.UP * 1.2)
	var yaw := _look_rng.randf() * TAU
	for k in _look_rng.randi_range(2, 3):
		var out := Vector3.RIGHT.rotated(Vector3.UP, yaw + k * PI * _look_rng.randf_range(0.7, 1.1))
		fluid.add_hot_smoke(point + out * 0.6 + Vector3.UP * 0.35, _look_rng.randf_range(0.6, 0.85), 0.1, 0.4, 1.35,
			out * _look_rng.randf_range(2.0, 3.5) + Vector3.UP * _look_rng.randf_range(0.8, 2.0))


## Azar de los dibujos (no es el de la batalla).
var _look_rng := RandomNumberGenerator.new()


## JUG-262: lo que se ve de un estallido en el aire: destello, bola y esquirlas en alto (ExplosionEffect), la nube de
## humo negro en alto, polvo donde pegó la metralla y la onda que llega al suelo (SmokeFluid.add_airburst).
## AIRBURST_DUST_POINTS: como mucho, cuántos golpes de metralla levantan polvo (son cientos).
const AIRBURST_DUST_POINTS: int = 70
func _airburst_effects(report: ExplosionReport, definition: ExplosiveDefinition) -> void:
	if _effects_parent == null:
		return
	last_effect = ExplosionEffect.spawn_airburst(_effects_parent, report.origin, definition, solids, hash(report.explosion_id),
		report.ground_hits)
	if smoke == null:
		return
	var sample := PackedVector3Array()
	var stride := maxi(1, ceili(float(report.ground_hits.size()) / AIRBURST_DUST_POINTS))
	for i in range(0, report.ground_hits.size(), stride):
		sample.append(report.ground_hits[i])
	smoke.add_airburst(report.origin, report.ground_point, definition.visual_kg(), smoke.dust_color_at(report.ground_point),
		sample, definition.fire_mushroom)


## JUG-187: arma una vez, al cargar, lo que prepara el primer efecto de explosión (scripts, materiales, mallas;
## ~30 ms la primera vez) lejos de todo y sin lo sólido, y lo borra. No toca la batalla ni su semilla.
func warm_up_effects(definition: ExplosiveDefinition) -> void:
	if _effects_parent == null or definition == null:
		return
	var effect := ExplosionEffect.spawn(_effects_parent, Vector3(0.0, -1000.0, 0.0), definition, null, 1)
	effect.visible = false
	# JUG-288: queda guardado fuera de la escena: si se borra, sus materiales se llevan el sombreador y el primer uso lo
	# vuelve a compilar (8 ms).
	keep_warm(effect)


var _warm: Array[Node] = []


func keep_warm(node: Node) -> void:
	node.get_parent().remove_child(node)
	_warm.append(node)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for node in _warm:
			if is_instance_valid(node):
				node.free()


## Lo que haría la explosión, sin aplicar nada ni gastar la semilla de la batalla.
func simulate(definition: ExplosiveDefinition, ground_point: Vector3, rng: RandomNumberGenerator) -> ExplosionReport:
	return _resolve(definition, ground_point, rng)


## Todo soldado (parado, agachado o tirado) cabe en esta esfera alrededor de su centro.
const SOLDIER_BUBBLE_M: float = 2.2


func _resolve(definition: ExplosiveDefinition, ground_point: Vector3, rng: RandomNumberGenerator) -> ExplosionReport:
	var report := ExplosionReport.new()
	report.explosive_id = definition.explosive_id
	report.definition = definition
	report.origin = ground_point + Vector3.UP * ORIGIN_LIFT
	report.ground_point = ground_point
	# JUG-262: espoleta de proximidad: revienta en el aire y la metralla sale sobre todo hacia abajo.
	report.airburst = definition.is_airburst()
	if report.airburst:
		report.origin = ground_point + Vector3.UP * definition.airburst_height_m
	var space := _world.get_world_3d().direct_space_state
	var none: Array[RID] = []
	# JUG-288: una esquirla que no pasa cerca de ningún soldado vivo no le puede pegar a nadie: se sortea igual, sin
	# trazar su rayo (1800 rayos por proyectil de 155 mm). En el aire, todas: marcan el suelo.
	var targets := PackedVector3Array()
	for soldier in _soldiers:
		if not soldier.health.is_dead() and soldier.global_position.distance_to(report.origin) < definition.fragment_range + SOLDIER_BUBBLE_M:
			targets.append(soldier.global_position + Vector3.UP * 0.9 - report.origin)
	for i in definition.fragment_count:
		var dir := _random_direction(rng)
		if report.airburst and dir.y > 0.0 and rng.randf() < AIRBURST_DOWN_SHARE:
			dir.y = -dir.y
		if not report.airburst:
			var passes := false
			for target in targets:
				var along := maxf(target.dot(dir), 0.0)
				if target.distance_squared_to(dir * along) < SOLDIER_BUBBLE_M * SOLDIER_BUBBLE_M:
					passes = true
					break
			if not passes:
				continue
		var end := report.origin + dir * definition.fragment_range
		var hit := LineOfFire.cast(space, report.origin, end, none)
		var victim := hit.get("collider") as Soldier if not hit.is_empty() else null
		if report.airburst and not hit.is_empty() and victim == null:
			report.ground_hits.append(hit["position"])
		if victim == null or victim.health.is_dead():
			continue
		report.fragment_hits[victim.entity_id] = report.hits_on(victim.entity_id) + 1
		if not report.fragment_points.has(victim.entity_id):
			report.fragment_points[victim.entity_id] = [] as Array[Vector3]
		(report.fragment_points[victim.entity_id] as Array[Vector3]).append(hit["position"])
	for soldier in _soldiers:
		var entity_id := soldier.entity_id
		# JUG-258: adentro de un vehículo la onda la resuelve su modelo de daño (VehicleBlastDamage).
		if soldier.health.is_dead() or soldier.is_aboard():
			continue
		var chest := soldier.get_aim_point()
		var distance := chest.distance_to(report.origin)
		if distance > maxf(maxf(definition.lethal_radius, definition.suppression_radius), definition.stagger_radius):
			continue
		var line := LineOfFire.cast(space, report.origin, chest, none)
		var exposed: bool = line.is_empty() or line["collider"] == soldier
		if distance <= definition.lethal_radius and exposed:
			report.blast_ids.append(entity_id)
			if distance <= definition.devastation_radius:
				var zones := LimbLoss.devastation_zones(definition, soldier.global_position, soldier.get_facing(),
					report.origin, rng)
				if not zones.is_empty():
					report.devastations[entity_id] = zones
			else:
				var zone := amputation_for(definition, soldier, report.origin, distance, rng)
				if not zone.is_empty():
					report.amputations[entity_id] = zone
		elif soldier.is_capable():
			_resolve_shock(report, definition, soldier, distance * (1.0 if exposed else COVERED_BLAST_FACTOR), rng)
		if distance < definition.suppression_radius:
			var pressure := definition.suppression_pressure * (1.0 - distance / definition.suppression_radius)
			report.pressure_by_id[entity_id] = pressure * (1.0 if exposed else COVERED_PRESSURE_FACTOR)
	report.blast_ids.sort()
	return report


## JUG-066: derribo o aturdimiento de `soldier` a la distancia `blast_distance` de la onda (ya
## alargada si algo la tapa). El empuje, hacia fuera del origen, mayor cuanto más cerca.
func _resolve_shock(report: ExplosionReport, definition: ExplosiveDefinition, soldier: Soldier,
		blast_distance: float, rng: RandomNumberGenerator) -> void:
	var knockdown := definition.knockdown_radius
	if soldier.posture.is_prone():
		knockdown *= PRONE_KNOCKDOWN_FACTOR
	if blast_distance <= knockdown and knockdown > definition.lethal_radius:
		var near := clampf((blast_distance - definition.lethal_radius) / (knockdown - definition.lethal_radius), 0.0, 1.0)
		var away := GroundMath.flat(soldier.global_position - report.origin)
		away = away.normalized() if away.length() > 0.01 else -soldier.get_facing()
		report.knockdowns[soldier.entity_id] = {
			"push": away * lerpf(definition.push_near, definition.push_far, near),
			"seconds": lerpf(definition.knockdown_seconds.x, definition.knockdown_seconds.y, near),
			"drops": rng.randf() < definition.drop_weapon_chance,
		}
	elif blast_distance <= definition.stagger_radius:
		var inner := maxf(knockdown, definition.lethal_radius)
		if definition.stagger_radius <= inner:
			return
		var far := clampf((blast_distance - inner) / (definition.stagger_radius - inner), 0.0, 1.0)
		report.staggers[soldier.entity_id] = lerpf(definition.stagger_seconds.x, definition.stagger_seconds.y, far)


## JUG-066: la zona que la onda le arranca a `soldier` (a `distance` del origen), o "". El miembro,
## el más cercano al origen (LIMB_OFFSETS sobre su posición y orientación lógicas).
static func amputation_for(definition: ExplosiveDefinition, soldier: Soldier, origin: Vector3, distance: float,
		rng: RandomNumberGenerator) -> String:
	var limb := nearest_limb(soldier.global_position, soldier.get_facing(), origin)
	var part := amputation_part(definition, distance, rng)
	return "" if part < 0 else AMPUTATION_ZONES[limb][part]


## JUG-066: qué parte se pierde a `distance`: -1 nada, 0 la pequeña (pie, mano), 1 la grande
## (media pierna, antebrazo).
static func amputation_part(definition: ExplosiveDefinition, distance: float, rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	if distance <= definition.contact_radius:
		if roll >= definition.contact_amputation_chance:
			return -1
		return 1 if rng.randf() < definition.contact_major_share else 0
	if roll < definition.near_major_chance:
		return 1
	if roll < definition.near_major_chance + definition.near_distal_chance:
		return 0
	return -1


## JUG-066: el miembro (LIMB_OFFSETS) más cercano a `origin` de un soldado en `feet` mirando a `facing`.
static func nearest_limb(feet: Vector3, facing: Vector3, origin: Vector3) -> String:
	var right := GroundMath.flat(facing).normalized().cross(Vector3.UP)
	var best := ""
	var best_distance := INF
	for limb: String in LIMB_OFFSETS:
		var offset: Vector2 = LIMB_OFFSETS[limb]
		var point := feet + right * offset.x + Vector3.UP * offset.y
		var d := point.distance_squared_to(origin)
		if d < best_distance:
			best_distance = d
			best = limb
	return best


func _apply(report: ExplosionReport, victim: Soldier, damage_type: String, amount: float, point: Vector3) -> void:
	if victim == null or victim.health.is_dead():
		return
	var event := _damage.new_event(report.source_id, victim.entity_id, point, damage_type, amount, report.tick)
	# JUG-053: desde la explosión (zona sobre la silueta; la presentación empuja el cuerpo hacia
	# ahí si lo mata).
	event.direction = (point - report.origin).normalized()
	event.hit_zone = FireControl.hit_zone_of(victim, point, event.direction)
	if _damage.apply(event):
		report.events.append(event)


## Dirección uniforme sobre la esfera.
static func _random_direction(rng: RandomNumberGenerator) -> Vector3:
	var z := rng.randf_range(-1.0, 1.0)
	var angle := rng.randf() * TAU
	var radius := sqrt(1.0 - z * z)
	return Vector3(radius * cos(angle), z, radius * sin(angle))

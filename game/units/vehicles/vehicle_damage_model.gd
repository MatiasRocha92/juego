class_name VehicleDamageModel
extends Node

## JUG-226: daño por punto de un vehículo. Cada impacto se resuelve donde pegó, nunca con un daño predefinido:
## 1. Lo externo en ese punto: eslabón de oruga, rueda de rodaje o pieza (antena, faro, lanzahumos, placa).
## 2. El blindaje de ese punto (VehicleDamageLayout: región por caja y cara, capas de material) y el ángulo con la
##    normal real de la colisión: espesor efectivo = Σ(mm × eficacia del material) / cos θ.
## 3. Rebote según el ángulo y la munición (ArmorPenetration); si no rebota y la penetración no alcanza, queda la
##    marca. Si perfora, el núcleo sigue adentro por su línea (lo frenan las piezas que cruza) y arranca un cono de
##    esquirlas (≤ MAX_SPALL_RAYS rayos, cono de SPALL_HALF_ANGLE por el forro antiesquirlas). Los rayos internos
##    son analíticos contra volúmenes simples (cajas, el aro de la torreta y la cápsula de cada ocupante): sin
##    consultas a Jolt. Solo se daña lo que toca el núcleo o una esquirla.
## Explosiones (`apply_explosion`, desde VehicleBlastDamage): la onda rompe piezas externas por la distancia
## escalada de Hopkinson–Cranz, perfora la chapa más cercana si está casi en contacto y alcanza, y unas pocas
## esquirlas (≤ MAX_FRAGMENT_RAYS rayos de física) pegan en su punto real.
## Piezas internas: salud y estado (sano / dañado / destruido) con efectos en TrackedVehicle (potencia, velocidad,
## giro de torreta, arma, conductor). Incendio de combustible o motor (extintor automático de halón: 2 botellas en
## el compartimento, 1 en el motor), munición tocada → deflagración por las escotillas de la torreta → vehículo
## destruido (a veces estalla). Evacuación automática (VehicleCrew) con fuego o deflagración.
## Reparar: solo orugas en el campo (vehículo quieto, tiempo de la ficha) y el aro de la torreta en un taller
## (VehicleWorkshop). Lo que se ve lo hace VehicleDamageEffects (si existe: `effects`, por has_method) y
## VehiclePartVisuals; la lógica no depende del dibujo. Llamar en el hilo principal.
## JUG-230: atravesar. Si al núcleo (o al chorro) le sobra penetración después de cruzar lo de adentro, se calcula
## la chapa de la otra cara (VehicleDamageLayout.exit_region, con su ángulo y su espesor): si alcanza, sale por ahí
## (agujero de salida, `exit_spall` en el punto exterior de esa chapa; claves `exited`, `exit_point`, `exit_region`).
## Carga hueca (ArmorPenetration.Kind.HEAT, RPG): la espoleta de la nariz no inicia la carga con un impacto rasante
## (`fuze_fails`: el cohete patina, resultado RICOCHET con `fuze_failed`); si inicia, la penetración no depende de la
## distancia, el chorro sigue la línea del tiro adentro (cono de esquirlas estrecho, más incendiario, sobrepresión)
## y lo que se ve es `heat_jet(point, normal, dir, standoff_m)` (si VehicleDamageEffects no lo tiene, `penetration` y
## una `vehicle_explosion` chica). Herramientas DEV del laboratorio: `dev_start_fire`, `dev_ignite_ammo`,
## `dev_explode`.

signal hit_resolved(result: Dictionary)
signal component_changed(id: String, state: int)
signal part_broken(id: String)
signal fire_started(component: String)
signal fire_out(component: String)
signal cookoff_started
signal vehicle_destroyed(reason: String)
signal repair_finished(kind: String)

enum PartState { OK, DAMAGED, DESTROYED }
enum Outcome { RICOCHET, STOPPED, PENETRATED, EXTERNAL }
enum Mark { SCRATCH, HOLE, BURN }

const OUTCOME_TEXT: Dictionary = {Outcome.RICOCHET: "rebotó", Outcome.STOPPED: "no perforó",
	Outcome.PENETRATED: "perforó", Outcome.EXTERNAL: "pieza externa"}
const STATE_TEXT: Dictionary = {PartState.OK: "sano", PartState.DAMAGED: "dañado", PartState.DESTROYED: "destruido"}
const PART_TEXT: Dictionary = {"engine": "motor", "transmission": "transmisión", "fuel_lower": "tanque inferior",
	"fuel_upper": "tanque superior", "ammo_ready": "munición lista", "ammo_stowed": "munición estibada",
	"turret_ring": "aro de torreta"}
## Rayos de esquirlas por perforación (tope) y semiángulo del cono (grados; forro de kevlar del M2A2).
const MAX_SPALL_RAYS: int = 16
const SPALL_HALF_ANGLE: float = 25.0
const SPALL_LENGTH: float = 2.2
const CORE_LENGTH: float = 4.5
## JUG-230: sobrepresión de una carga hueca que perfora: alcanza a quien esté sentado a menos de esto (m) de la entrada.
const OVERPRESSURE_REACH: float = 1.6
## JUG-230: distancia del cono de la carga hueca a la chapa al iniciar (m): la nariz del PG-7 y, con chapas espaciadas
## o placa, la separación de las chapas (se informa a `heat_jet`).
const HEAT_STANDOFF_M: float = 0.12
const HEAT_SPACED_STANDOFF_M: float = 0.1
## Esquirlas de explosión simuladas contra un vehículo (rayos de física por explosión).
const MAX_FRAGMENT_RAYS: int = 8
## Capa de la torreta y del casco (lo que tocan los rayos de esquirlas de explosión).
const HIT_MASK: int = TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER
## Distancia (m) a un eslabón o rueda para contar el impacto ahí.
const LINK_REACH: float = 0.2
const WHEEL_REACH: float = 0.08
## Extintor automático: tarda esto en disparar y apaga con esta probabilidad (por botella).
const AFES_DELAY: float = 0.3
const AFES_SUCCESS: float = 0.75
## Fuego: crece por segundo; con más de FIRE_TO_AMMO_INTENSITY durante FIRE_TO_AMMO_SECONDS alcanza la munición.
const FIRE_GROWTH: float = 0.04
const FIRE_TO_AMMO_SECONDS: float = 40.0
const FIRE_TO_AMMO_INTENSITY: float = 0.6
## Un incendio que dura esto quema el vehículo (destruido).
const BURN_OUT_SECONDS: float = 150.0
## Quemaduras por segundo (× intensidad) a quien sigue adentro con fuego en el compartimento.
const BURN_DAMAGE: float = 6.0
## Deflagración: de la ignición a los chorros (s), duración de los chorros y daño a quien quedó adentro.
const COOKOFF_DELAY: float = 2.0
const COOKOFF_SECONDS: float = 25.0
const COOKOFF_LETHAL_DELAY: float = 1.0
const COOKOFF_DAMAGE: float = 400.0
## Probabilidad de que la munición explosiva estalle durante la deflagración y cuándo.
const COOKOFF_EXPLOSION_CHANCE: float = 0.35
const COOKOFF_EXPLOSION_DELAY: float = 6.0
## JUG-289 (D551): munición que mata de un tiro (ArmorPenetration.kill_*): del impacto a que estalla el vehículo, del impacto a
## los chorros y de los chorros a que estalla (s).
const KILL_EXPLODE_DELAY := Vector2(0.12, 0.35)
const KILL_COOKOFF_DELAY: float = 0.6
const KILL_COOKOFF_EXPLOSION := Vector2(2.5, 4.5)
## Ruedas rotas: cada una quita esta parte de la tracción de su oruga y suma esto al daño de los impactos en ella.
const WHEEL_TRACTION_LOSS: float = 0.12
const WHEEL_TRACK_DAMAGE_GAIN: float = 0.5
## JUG-293: chispas de la llanta: cada cuánto (s), desde qué velocidad (m/s) y en suelo menos blando que esto.
const SPARK_STEP: float = 0.05
const SPARK_SPEED: float = 1.5
const SPARK_SOFTNESS: float = 0.3
## Reparación de oruga: el vehículo tiene que estar más quieto que esto (m/s).
const STILL_SPEED: float = 0.3

## JUG-253: el daño se nota al manejar. Motor dañado: mitad de potencia y falla a ratos al acelerar (cada
## SPUTTER_EVERY s, SPUTTER_LENGTH s casi sin potencia). Transmisión dañada («pierde marchas»): sin la marcha alta,
## acelera y dobla peor (la HMPT del Bradley también hace la dirección). Ruedas rotas: cada una agrega roce a su
## oruga (tira hacia ese lado) y, pasadas WHEEL_WEAR_FREE, gasta la cinta por metro andado hasta cortarla. Oruga
## dañada sin cortar: agarra menos. La puntería no cambia por daño de piezas (decisión del usuario, D513).
const ENGINE_DAMAGED_POWER: float = 0.5
const SPUTTER_EVERY := Vector2(3.0, 7.0)
const SPUTTER_LENGTH := Vector2(0.6, 1.2)
const SPUTTER_POWER: float = 0.12
const SPUTTER_MIN_THROTTLE: float = 0.2
const TRANSMISSION_SPEED: float = 0.6
const TRANSMISSION_ACCEL: float = 0.6
const TRANSMISSION_STEER: float = 0.75
const WHEEL_DRAG: float = 0.035
const WHEEL_WEAR_FREE: int = 2
const WHEEL_WEAR_PER_M: float = 0.6
const TRACK_WORN_GRIP: float = 0.4
## Pasos lentos de fuego y reparación (s).
const SLOW_STEP: float = 0.25

var vehicle: TrackedVehicle
var layout: VehicleDamageLayout
var crew: VehicleCrew
var parts_visual: VehiclePartVisuals
## Dibujo de daños (VehicleDamageEffects de JUG-227, uno por mapa) o null.
var effects: Node
var damage: DamageService
var clock: SimulationClock
var explosions: ExplosionService
var workshops: Array[VehicleWorkshop] = []

## Salud por pieza: internas (id), externas (id) y ruedas ("wheel_<i>" por rueda de rodaje).
var health: Dictionary = {}
var max_health: Dictionary = {}
var state_by_id: Dictionary = {}
## Placas: 0 puesta, 1 agrietada, 2 caída.
var plate_state: Dictionary = {}
var destroyed: bool = false
var destroy_reason: String = ""
## Incendios: [{"component", "point" (local al vehículo), "intensity", "age", "compartment", "effect", "checked"}].
var fires: Array[Dictionary] = []
var afes_bottles: Dictionary = {"crew": 2, "engine": 1}
var cookoff: bool = false
var cookoff_left: float = -1.0
var cookoff_time: float = 0.0
var exploded: bool = false
## Cantidad de argumentos de los métodos de `effects` (para _fx_ammo) y de qué objeto son.
var _fx_arg_counts: Dictionary = {}
var _fx_arg_counts_of: int = 0
## JUG-235: dirección del tiro que se está resolviendo (sistema del vehículo; cero fuera de resolve_hit): las marcas
## la pasan a los efectos para ponerse sobre la chapa visible que cruza el tiro.
var _fx_shot_dir := Vector3.ZERO
var burnt: float = 0.0
## Reparación en curso: {"kind": "track"|"ring", "track", "left", "total"} o vacío.
var repair: Dictionary = {}
var last_result: Dictionary = {}
var last_repair_failure: String = ""
## Medidas: impactos resueltos, µs del último y suma.
var hit_count: int = 0
var last_usec: int = 0
var total_usec: int = 0
var _explosion_pending: float = -1.0
## JUG-289: la deflagración que viene termina en explosión a estos segundos (-1: la suerte de siempre).
var _sure_explosion: float = -1.0
var _lethal_pending: float = -1.0
var _slow_timer: float = 0.0
var _spark_timer: float = 0.0
## JUG-253: falla del motor: segundos que faltan de la falla actual (> 0 fallando) y hasta la próxima.
var sputter_left: float = 0.0
var _sputter_next: float = -1.0
var sputter_count: int = 0
var _burnt_shown: float = 0.0
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()
## JUG-233 (laboratorio): invencible. Cada impacto se resuelve igual (rebote, perforación, atravesar, el resultado y
## todo lo que se dibuja: marcas, chispas, destellos, salida), pero no se aplica ningún daño: ni a piezas, placas,
## ruedas ni oruga, ni a los tripulantes, y no hay fuego, deflagración, explosión ni destrucción. Solo pruebas.
var invulnerable: bool = false


func setup(owner_vehicle: TrackedVehicle, damage_layout: VehicleDamageLayout, rng_seed: int = 0) -> void:
	vehicle = owner_vehicle
	layout = damage_layout
	_rng.seed = rng_seed if rng_seed != 0 else hash("damage:%s" % owner_vehicle.entity_id)
	for c in layout.components:
		_set_health(c.id, c.health)
	for p in layout.external_parts:
		_set_health(p.id, p.health)
		if p.kind == "plate":
			plate_state[p.id] = 0
	for i in vehicle.road_wheels.size():
		_set_health("wheel_%d" % i, layout.road_wheel_health)
	if vehicle.rig.wheeled:
		# JUG-293: en un vehículo de ruedas manda VehicleTires; la salud de "wheel_<i>" es su reflejo (panel).
		vehicle.tires = VehicleTires.new(vehicle, layout.road_wheel_health)
		vehicle.tires.stage_changed.connect(_on_tire_stage)
	_ray.collision_mask = HIT_MASK
	_ray.hit_back_faces = false


func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


# --- Consultas -----------------------------------------------------------------------------

func part_state(id: String) -> int:
	return int(state_by_id.get(id, PartState.OK))


## JUG-291: nombre de la pieza `id` para mostrar (el del rig o el común).
func part_name(id: String) -> String:
	var c := layout.component(id)
	return c.label if c != null and not c.label.is_empty() else String(PART_TEXT.get(id, id.replace("_", " ")))


func is_destroyed() -> bool:
	return destroyed


func is_burning() -> bool:
	return not fires.is_empty()


func turret_jammed() -> bool:
	return part_state("turret_ring") == PartState.DESTROYED


## Ruedas de rodaje rotas del lado `track` (0 izquierda, 1 derecha).
func broken_wheels(track: int) -> int:
	if vehicle.tires != null:
		return vehicle.tires.count(track)
	var n := 0
	for i in vehicle.road_wheels.size():
		if vehicle.road_track[i] == track and part_state("wheel_%d" % i) == PartState.DESTROYED:
			n += 1
	return n


func is_repairing() -> bool:
	return not repair.is_empty()


## Renglón de estado (HUD del laboratorio): lo que no está sano.
func status_text() -> String:
	var parts := PackedStringArray()
	if destroyed:
		parts.append("DESTRUIDO (%s)" % destroy_reason)
	elif cookoff:
		parts.append("MUNICIÓN EN DEFLAGRACIÓN")
	for f in fires:
		parts.append("fuego en %s %.0f %%" % [part_name(f["component"]), float(f["intensity"]) * 100.0])
	for c in layout.components:
		var s := part_state(c.id)
		if s != PartState.OK:
			parts.append("%s %s" % [part_name(c.id), STATE_TEXT[s]])
	var broken := PackedStringArray()
	for p in layout.external_parts:
		if p.kind == "plate":
			if int(plate_state.get(p.id, 0)) > 0:
				broken.append("%s %s" % [p.id.trim_prefix("plate_").replace("_", " "), "agrietada" if int(plate_state[p.id]) == 1 else "caída"])
		elif part_state(p.id) == PartState.DESTROYED:
			broken.append(p.id.replace("_", " "))
	for track in 2:
		var n := broken_wheels(track)
		if vehicle.tires != null:
			var text := vehicle.tires.side_text(track)
			if not text.is_empty():
				broken.append("ruedas %s: %s" % ["izq." if track == 0 else "der.", text])
		elif n > 0:
			broken.append("%d rueda(s) %s rota(s)" % [n, "izq." if track == 0 else "der."])
	if not broken.is_empty():
		parts.append("rotas: " + ", ".join(broken))
	if not repair.is_empty():
		parts.append("reparando %s: faltan %.0f s" % [("ruedas" if vehicle.rig.wheeled else "oruga") if repair["kind"] == "track" else "aro de torreta", float(repair["left"])])
	return "sin daños" if parts.is_empty() else " · ".join(parts)


## JUG-253: cómo anda el vehículo por el daño (panel de daño): [[texto, gravedad 0 sano · 1 dañado · 2 no anda]].
func mobility_lines() -> Array:
	var out: Array = []
	var engine := part_state("engine")
	if engine == PartState.DESTROYED:
		out.append(["motor destruido: no anda", 2])
	elif engine == PartState.DAMAGED:
		out.append(["motor dañado: mitad de potencia y falla a ratos%s" % (" · ¡FALLANDO!" if engine_sputtering() else ""), 1])
	var transmission := part_state("transmission")
	if transmission == PartState.DESTROYED:
		out.append(["transmisión destruida: no anda", 2])
	elif transmission == PartState.DAMAGED:
		out.append(["transmisión dañada: sin marcha alta, acelera y dobla peor", 1])
	for track in 2:
		var side := "izq." if track == 0 else "der."
		if vehicle.rig.wheeled:
			# JUG-293: cada rueda como está.
			if vehicle.tires != null and not vehicle.tires.side_text(track).is_empty():
				var flat := broken_wheels(track)
				out.append(["ruedas %s: %s%s" % [side, vehicle.tires.side_text(track),
					"; tira hacia la %s" % ("izquierda" if track == 0 else "derecha") if flat > 0 else ""],
					2 if vehicle.tires.count(track, VehicleTires.Stage.LOST) >= 3 else 1])
			continue
		if vehicle.is_track_broken(track):
			out.append(["oruga %s cortada: solo gira sobre ella, no avanza" % side, 2])
			continue
		var bits := PackedStringArray()
		var broken := broken_wheels(track)
		if broken > 0:
			bits.append("%d rueda%s rota%s, tira hacia la %s" % [broken, "" if broken == 1 else "s", "" if broken == 1 else "s",
				"izquierda" if track == 0 else "derecha"])
			if broken > WHEEL_WEAR_FREE:
				bits.append("la cinta se gasta al andar")
		var integrity := track_integrity_fraction(track)
		if integrity < 0.999:
			bits.append("cinta al %.0f %%, agarra menos" % (integrity * 100.0))
		if not bits.is_empty():
			out.append(["oruga %s: %s" % [side, ", ".join(bits)], 1])
	if crew != null and crew.manned and not crew.is_capable("driver"):
		out.append(["sin conductor capaz: no anda", 2])
	return out


## JUG-253: palabra corta del estado general (panel): destruido, en llamas, inmovilizado, dañado u operativo.
func overall_text() -> String:
	if destroyed:
		return "DESTRUIDO"
	if cookoff:
		return "MUNICIÓN EN DEFLAGRACIÓN"
	if is_burning():
		return "EN LLAMAS"
	if vehicle.drive_locked and repair.is_empty() and not (crew != null and (crew.is_evacuating() or crew.is_transferring())):
		return "INMOVILIZADO"
	for line: Array in mobility_lines():
		if int(line[1]) > 0:
			return "DAÑADO"
	for c in layout.components:
		if part_state(c.id) != PartState.OK:
			return "DAÑADO"
	return "OPERATIVO"


## Fracción de salud de la pieza `id` (0–1).
func health_fraction(id: String) -> float:
	return clampf(float(health.get(id, 0.0)) / maxf(float(max_health.get(id, 1.0)), 0.001), 0.0, 1.0)


## ¿Arde la pieza `id`?
func burning_part(id: String) -> bool:
	for f in fires:
		if f["component"] == id:
			return true
	return false


# --- Impactos ------------------------------------------------------------------------------

## Resuelve un impacto de rayo de física (`hit` de intersect_ray) de una munición `profile` que viajaba en
## `direction` y recorrió `distance` m. Devuelve el resultado (también en `last_result` y la señal).
func resolve_ray_hit(hit: Dictionary, direction: Vector3, profile: ArmorPenetration, distance: float, source_id: String) -> Dictionary:
	var frame := VehicleDamageLayout.Frame.HULL
	var collider: Object = hit.get("collider")
	if collider != null and collider == vehicle.turret_body:
		frame = VehicleDamageLayout.Frame.TURRET
	elif collider == vehicle and hit.has("shape"):
		var owner_id := vehicle.shape_find_owner(int(hit["shape"]))
		var owner := vehicle.shape_owner_get_owner(owner_id) as Node
		if owner != null and owner.name == &"TurretCore":
			frame = VehicleDamageLayout.Frame.TURRET
	return resolve_hit(hit["position"], direction, hit.get("normal", -direction), profile, distance, source_id, frame)


## Resuelve un impacto en `point` (mundo) con dirección `direction`, normal de la superficie `normal` (mundo) y
## el sistema `frame` (casco o torreta) de la pieza tocada.
func resolve_hit(point: Vector3, direction: Vector3, normal: Vector3, profile: ArmorPenetration, distance: float,
		source_id: String, frame: int = VehicleDamageLayout.Frame.HULL) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var result := {"outcome": Outcome.STOPPED, "region": "", "angle_deg": 0.0, "effective_mm": 0.0, "penetration_mm": 0.0,
		"parts": PackedStringArray(), "crew": PackedStringArray(), "external": "", "frame": frame, "point": point,
		"ammo": profile.ammo_id if profile != null else "",
		# JUG-257: de dónde vino el tiro (los de afuera se cubren del otro lado del casco).
		"from": point - direction.normalized() * maxf(distance, 1.0)}
	if profile == null or not layout.valid:
		return result
	var xf := vehicle.global_transform
	var inv := xf.affine_inverse()
	var d := (inv.basis * direction).normalized()
	var n := (inv.basis * normal).normalized()
	if n.dot(d) > 0.0:
		n = -n
	var p := inv * point
	_fx_shot_dir = d
	# 1. Lo externo justo ahí.
	var external := _external_hit(p, d, profile, distance, frame)
	var heat := profile.kind == ArmorPenetration.Kind.HEAT
	if not external.is_empty():
		result["external"] = external
		# JUG-230: la carga hueca inicia en la pieza y el chorro sigue hasta el blindaje de atrás.
		if not heat:
			result["outcome"] = Outcome.EXTERNAL
			_fx_mark(p, n, profile.caliber_mm, Mark.SCRATCH, frame)
			return _finish_hit(result, t0)
	# 2. Blindaje del punto (en el sistema del modelo con la torreta a 0° si es la torreta).
	var pm := _to_model(p, frame)
	var nm := _dir_to_model(n, frame)
	var dm := _dir_to_model(d, frame)
	var region := layout.region_at(frame, pm, nm, dm)
	if region == null:
		return _finish_hit(result, t0)
	result["region"] = region.name
	# El ángulo contra la cara real de la chapa (la normal de la colisión sale escalonada por las celdas).
	nm = region.face.normalized()
	# Chispas y marcas sobre la chapa visible (la colisión puede estar hasta 0,7 m adentro).
	pm = VehicleDamageLayout.visible_point(region, pm, dm)
	p = _from_model(pm, frame)
	n = _dir_from_model(nm, frame)
	point = xf * p
	normal = xf.basis * n
	result["point"] = point
	var cos_theta := clampf(-dm.dot(nm), 0.0, 1.0)
	var angle := rad_to_deg(acos(cos_theta))
	result["angle_deg"] = angle
	var normal_mm := _region_mm(region, profile.kind)
	var effective := normal_mm / maxf(cos_theta, 0.1)
	result["effective_mm"] = effective
	# La placa del punto recibe el golpe (perfore o no).
	# JUG-339: el chorro que toca un ladrillo lo hace explotar (y la placa se salva).
	var brick: Array = vehicle.armor_kit.brick_hit(point, direction.normalized()) if heat and vehicle.armor_kit != null else []
	if brick.is_empty() and not region.plate.is_empty() and int(plate_state.get(region.plate, 0)) < 2:
		_damage_plate(region.plate, profile.external_damage, dm)
	# 3. Rebote (una munición que sobrepasa mucho la chapa rebota menos). Carga hueca: la espoleta no inicia si el
	# impacto es rasante (patina sin detonar).
	var ricochet := profile.ricochet_chance(angle)
	if profile.caliber_mm > 2.5 * normal_mm and not heat:
		ricochet *= 0.3
	if normal_mm <= 0.0:
		ricochet = 0.0
	if heat:
		result["fuze_failed"] = profile.fuze_fails(angle, _rng)
		ricochet = 1.0 if bool(result["fuze_failed"]) else 0.0
	if _rng.randf() < ricochet:
		result["outcome"] = Outcome.RICOCHET
		var out_dir := (d - 2.0 * d.dot(n) * n).normalized()
		_fx_mark(p, n, profile.caliber_mm, Mark.SCRATCH, frame)
		_fx_ammo("ricochet", [point, normal, direction, xf.basis * out_dir, profile.caliber_mm], profile.kind)
		result["out_direction"] = xf.basis * out_dir
		return _finish_hit(result, t0)
	var penetration := profile.penetration_at(distance) * _rng.randf_range(0.92, 1.08)
	if not brick.is_empty():
		result["brick"] = true
		penetration = maxf(0.0, penetration - VehicleArmorKit.ERA_MM * _rng.randf_range(0.9, 1.1) * (VehicleArmorKit.ERA_TANDEM if profile.tandem else 1.0))
		if not invulnerable:
			vehicle.armor_kit.detonate_brick(brick)
	result["penetration_mm"] = penetration
	if penetration < effective:
		result["outcome"] = Outcome.STOPPED
		var burn := profile.kind == ArmorPenetration.Kind.HEI or heat
		_fx_mark(p, n, profile.caliber_mm, Mark.BURN if burn else Mark.SCRATCH, frame)
		if heat:
			_fx_heat(point, normal, direction, p, region, profile)
		return _finish_hit(result, t0)
	# 4. Perforó: núcleo y esquirlas adentro.
	result["outcome"] = Outcome.PENETRATED
	_fx_mark(p, n, profile.caliber_mm, Mark.HOLE, frame)
	if heat:
		_fx_mark(p, n, profile.caliber_mm, Mark.BURN, frame)
		_fx_heat(point, normal, direction, p, region, profile)
	else:
		_fx_ammo("penetration", [point, normal, direction, profile.caliber_mm], profile.kind)
	_penetrate(p + d * 0.02, d, profile, clampf((penetration - effective) / maxf(penetration, 1.0), 0.0, 1.0),
		maxf(penetration - effective, 1.0), effective, source_id, result)
	_kill(profile, result)
	return _finish_hit(result, t0)


## JUG-289 (D551): perforó una munición que mata de un tiro: el vehículo estalla, o se le enciende la munición y estalla
## después. `result["kill"]`: "explosion", "cookoff" o nada.
func _kill(profile: ArmorPenetration, result: Dictionary) -> void:
	if invulnerable or exploded or profile.kill_explode_chance + profile.kill_cookoff_chance <= 0.0:
		return
	var roll := _rng.randf()
	if roll < profile.kill_explode_chance:
		result["kill"] = "explosion"
		cookoff_left = -1.0
		_explosion_pending = _rng.randf_range(KILL_EXPLODE_DELAY.x, KILL_EXPLODE_DELAY.y)
	elif roll < profile.kill_explode_chance + profile.kill_cookoff_chance:
		result["kill"] = "cookoff"
		var after := _rng.randf_range(KILL_COOKOFF_EXPLOSION.x, KILL_COOKOFF_EXPLOSION.y)
		if cookoff:
			_explosion_pending = after
			return
		_ignite_ammo("ammo_ready" if layout.component("ammo_ready") != null else "ammo_stowed")
		cookoff_left = KILL_COOKOFF_DELAY
		_sure_explosion = after


## Explosión de `definition` en `origin` (mundo) cerca de este vehículo: onda sobre piezas externas, perforación
## por contacto y esquirlas en su punto real. Devuelve cuántos rayos de esquirla tocaron el vehículo.
## JUG-318: con `later`, los rayos de esquirla no se resuelven aquí: se añaden a esa lista y VehicleBlastDamage los
## resuelve en los pasos siguientes (cada uno cuesta 0,6 ms; un 155 junto a tres vehículos, 20 ms).
func apply_explosion(origin: Vector3, definition: ExplosiveDefinition, source_id: String = "", later: Variant = null) -> int:
	if definition == null or not layout.valid or definition.charge_kg <= 0.0:
		return 0
	var center := vehicle.global_transform * Vector3(0.0, 1.2, 0.0)
	var distance := origin.distance_to(center)
	if distance > definition.fragment_range + vehicle.definition.hull_length:
		return 0
	var cube := pow(definition.charge_kg, 1.0 / 3.0)
	var inv := vehicle.global_transform.affine_inverse()
	if vehicle.armor_kit != null and not invulnerable:
		vehicle.armor_kit.apply_blast(origin, definition.charge_kg, definition.shaped_charge)
		# Un costado que se quedó sin ladrillos ya no tiene su protección de más.
		if vehicle.armor_kit.bricks_lost > 0:
			for part in layout.external_parts:
				if part.baked and int(plate_state.get(part.id, 0)) < 2 and vehicle.armor_kit.linked.has(part.id) \
						and vehicle.armor_kit.bricks_left(part.id) == 0:
					_damage_plate(part.id, INF, (inv.basis * (vehicle.global_transform * part.box.get_center() - origin)).normalized(), true)
	# Onda: piezas externas por distancia escalada.
	for part in layout.external_parts:
		if part_state(part.id) == PartState.DESTROYED or (part.kind == "plate" and int(plate_state.get(part.id, 0)) == 2):
			continue
		var at := vehicle.global_transform * _from_model(part.box.get_center(), part.frame)
		var scaled := at.distance_to(origin) / cube
		if scaled >= part.blast_break_scaled:
			continue
		# JUG-339: la onda de una carga hueca no saca de golpe todos los ladrillos de un costado.
		if part.baked and definition.shaped_charge and vehicle.armor_kit != null and vehicle.armor_kit.bricks_left(part.id) > 0:
			continue
		var amount := float(max_health.get(part.id, 10.0)) * (1.2 if scaled < part.blast_break_scaled * 0.6 else 0.6)
		if part.kind == "plate":
			_damage_plate(part.id, amount, (inv.basis * (at - origin)).normalized(),
				definition.charge_kg >= VehicleArmorKit.MIN_CHARGE_KG)
		else:
			_damage_external(part, amount, (at - origin).normalized() * 3.0)
	# Perforación por contacto: la chapa más cercana (rayo al centro).
	var space := vehicle.get_world_3d().direct_space_state
	_ray.from = origin
	_ray.to = center
	_ray.exclude = []
	var hit := space.intersect_ray(_ray)
	# JUG-230: la carga hueca (RPG) ya perforó con su chorro (resolve_hit): su onda no abre otro agujero.
	if not hit.is_empty() and TrackedVehicle.of_collider(hit["collider"]) == vehicle and not definition.shaped_charge:
		var contact: Vector3 = hit["position"]
		var scaled := origin.distance_to(contact) / cube
		var breach_mm := 25.0 * cube * maxf(0.0, 1.0 - scaled / 0.6)
		if breach_mm > 0.0:
			var p := inv * contact
			var n := (inv.basis * (hit["normal"] as Vector3)).normalized()
			var region := layout.region_at(VehicleDamageLayout.Frame.HULL, p, n, (inv.basis * (contact - origin)).normalized())
			if region != null and breach_mm > _region_mm(region, ArmorPenetration.Kind.HEI):
				var breach := ArmorPenetration.for_fragments(definition.charge_kg, 0.0, definition.fragment_range, definition.fragment_damage * 2.0)
				breach.spall_fragments = MAX_SPALL_RAYS
				breach.spall_damage = 30.0
				var result := {"outcome": Outcome.PENETRATED, "parts": PackedStringArray(), "crew": PackedStringArray()}
				_fx_mark(p, n, 60.0, Mark.HOLE, VehicleDamageLayout.Frame.HULL)
				_penetrate(p - n * 0.02, (inv.basis * (contact - origin)).normalized(), breach, 1.0, breach.penetration_near_mm,
					breach_mm, source_id, result)
	# Esquirlas: las que tocarían el vehículo (área vista desde la explosión), con ≤ MAX_FRAGMENT_RAYS rayos.
	var toward := (center - origin).normalized()
	var local_dir := (inv.basis * toward).abs()
	var area := 2.7 * vehicle.definition.hull_length * local_dir.x + 3.4 * vehicle.definition.hull_length * local_dir.y \
		+ 3.4 * 2.7 * local_dir.z
	var expected := float(definition.fragment_count) * area / (4.0 * PI * maxf(distance * distance, 1.0))
	var rays := mini(MAX_FRAGMENT_RAYS, ceili(expected))
	var touched := 0
	for i in rays:
		var aim := vehicle.global_transform * Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(0.4, 2.6),
			_rng.randf_range(-3.1, 3.1))
		# Cada rayo vale por varias esquirlas sobre las piezas externas.
		var share := maxf(1.0, expected / maxf(rays, 1))
		if later is Array:
			(later as Array).append([self, origin, aim, definition, share, source_id])
		elif resolve_fragment(origin, aim, definition, share, source_id):
			touched += 1
	return touched


## Un rayo de esquirla de la explosión en `origin` hacia `aim` (mundo). Devuelve si tocó este vehículo.
func resolve_fragment(origin: Vector3, aim: Vector3, definition: ExplosiveDefinition, share: float, source_id: String) -> bool:
	var dir := (aim - origin).normalized()
	_ray.from = origin
	_ray.to = origin + dir * definition.fragment_range
	_ray.exclude = []
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or TrackedVehicle.of_collider(hit["collider"]) != vehicle:
		return false
	var reach := origin.distance_to(hit["position"])
	var profile := ArmorPenetration.for_fragments(definition.charge_kg, reach, definition.fragment_range, definition.fragment_damage)
	profile.external_damage *= share
	resolve_ray_hit(hit, dir, profile, reach, source_id)
	return true


# --- Paso ----------------------------------------------------------------------------------

func physics_step(delta: float) -> void:
	_step_sputter(delta)
	_apply_vehicle_effects()
	_step_wheel_wear(delta)
	if vehicle.tires != null:
		_step_tires(delta)
	if cookoff_left > 0.0:
		cookoff_left -= delta
		if cookoff_left <= 0.0:
			_start_deflagration()
	if cookoff:
		cookoff_time += delta
		burnt = minf(1.0, burnt + delta * 0.02)
		if _lethal_pending > 0.0:
			_lethal_pending -= delta
			if _lethal_pending <= 0.0:
				_hurt_occupants(COOKOFF_DAMAGE, "blast", "")
	if _explosion_pending > 0.0:
		_explosion_pending -= delta
		if _explosion_pending <= 0.0:
			_cookoff_explosion()
	_slow_timer += delta
	if _slow_timer >= SLOW_STEP:
		var step := _slow_timer
		_slow_timer = 0.0
		_step_fires(step)
		_step_repair(step)
		# El oscurecido recorre las mallas del vehículo: solo cuando cambia de verdad.
		if absf(burnt - _burnt_shown) >= 0.02 or (burnt == 0.0 and _burnt_shown != 0.0):
			_burnt_shown = burnt
			_fx("set_burnt", [vehicle, burnt])


# --- Reparación ----------------------------------------------------------------------------

## Empieza a reparar en el campo la oruga más dañada (el vehículo quieto; cortada: `track_repair_seconds`;
## dañada: la parte que falta de `track_patch_seconds`). "" si empezó; si no, el motivo.
func start_track_repair() -> String:
	var reason := _repair_blocker()
	if reason.is_empty() and vehicle.rig.wheeled:
		var flat := vehicle.tires.damaged_count()
		if flat == 0:
			reason = "las ruedas están sanas"
		else:
			var seconds := vehicle.definition.track_patch_seconds * flat
			repair = {"kind": "track", "track": -1, "left": seconds, "total": seconds, "changed": 0}
	elif reason.is_empty():
		var worst := -1
		var worst_value := INF
		for track in 2:
			var value := 0.0 if vehicle.is_track_broken(track) else vehicle.state.track_integrity[track]
			if value < vehicle.definition.track_integrity and value < worst_value:
				worst_value = value
				worst = track
		if worst < 0:
			reason = "las orugas están sanas"
		else:
			var seconds := vehicle.definition.track_repair_seconds if vehicle.is_track_broken(worst) \
				else vehicle.definition.track_patch_seconds * (1.0 - worst_value / vehicle.definition.track_integrity)
			repair = {"kind": "track", "track": worst, "left": seconds, "total": seconds}
	last_repair_failure = reason
	return reason


## Empieza a reparar el aro de la torreta (solo dentro de un taller, quieto). "" si empezó; si no, el motivo.
func start_ring_repair() -> String:
	var reason := _repair_blocker()
	if reason.is_empty():
		if part_state("turret_ring") == PartState.OK:
			reason = "el aro de la torreta está sano"
		elif _workshop() == null:
			reason = "el aro de la torreta solo se repara en un taller"
		else:
			var seconds := vehicle.definition.ring_repair_seconds
			repair = {"kind": "ring", "track": -1, "left": seconds, "total": seconds}
	last_repair_failure = reason
	return reason


func cancel_repair(reason: String = "cancelada") -> void:
	if not repair.is_empty():
		repair = {}
		last_repair_failure = reason


## DEV (laboratorio): deja todo sano al instante (no es una acción de juego).
func dev_restore() -> void:
	for id: String in max_health:
		health[id] = max_health[id]
		state_by_id[id] = PartState.OK
	for id: String in plate_state:
		plate_state[id] = 0
	for f in fires:
		_fx("stop_fire", [int(f.get("effect", -1))])
	fires.clear()
	cookoff = false
	cookoff_left = -1.0
	_explosion_pending = -1.0
	_sure_explosion = -1.0
	_lethal_pending = -1.0
	destroyed = false
	destroy_reason = ""
	exploded = false
	cookoff_time = 0.0
	burnt = 0.0
	_burnt_shown = 0.0
	repair = {}
	vehicle.clear_wheel_wreck()
	if vehicle.tires != null:
		vehicle.tires.restore_all(true)
	afes_bottles = {"crew": 2, "engine": 1}
	sputter_left = 0.0
	_sputter_next = -1.0
	_fx("set_burnt", [vehicle, 0.0])
	# JUG-232: lo que dibujó la explosión (torreta que voló, casco ardiendo, cook-off que quedaba) vuelve a como estaba.
	_fx("clear_vehicle", [vehicle])
	if parts_visual != null:
		parts_visual.restore_all()
	if vehicle.smoke_launcher != null:
		vehicle.smoke_launcher.set_side_broken(-1, false)
		vehicle.smoke_launcher.set_side_broken(1, false)
	vehicle.repair_tracks()


## JUG-230 DEV (laboratorio): prende un incendio en `component` sin que el extintor automático lo apague (para ver
## el fuego, el humo y la evacuación). Devuelve si prendió.
func dev_start_fire(component: String = "fuel_upper") -> bool:
	var c := layout.component(component)
	if invulnerable or destroyed or c == null:
		return false
	_start_fire(component, "engine" if c.kind == "engine" else "crew")
	for f in fires:
		if f["component"] == component:
			f["skip_afes"] = true
	return true


## JUG-230 DEV: la munición lista se enciende (a los COOKOFF_DELAY s, deflagración por las escotillas).
func dev_ignite_ammo() -> bool:
	if invulnerable or cookoff or cookoff_left > 0.0:
		return false
	_ignite_ammo("ammo_ready" if layout.component("ammo_ready") != null else "ammo_stowed")
	return true


## JUG-230 DEV: el vehículo estalla ya (explosión catastrófica de la munición: destruido, ocupantes muertos).
func dev_explode() -> bool:
	if invulnerable or exploded:
		return false
	_destroy("explosión (DEV)")
	burnt = maxf(burnt, 0.6)
	_cookoff_explosion()
	return true


## JUG-291: daño por onda a la rueda de rodaje `i` (vehículos de ruedas) de una carga de `charge_kg` en `origin` (mundo).
func damage_wheel(i: int, amount: float, charge_kg: float = 1.0, origin: Vector3 = Vector3.INF) -> void:
	if invulnerable or vehicle.tires == null:
		return
	var center := vehicle.global_transform * vehicle.road_wheel_center(i)
	var away := (center - origin).normalized() if origin.is_finite() else Vector3.UP
	vehicle.tires.blast(i, amount, charge_kg, away)


## JUG-293: rueda nueva en el lugar de la `i`.
func change_wheel(i: int) -> void:
	vehicle.tires.restore(i)
	_sync_wheel(i)


func _on_tire_stage(i: int, stage: int, previous: int, _impulse: Vector3) -> void:
	_sync_wheel(i)
	if stage > previous and stage != VehicleTires.Stage.FLAT and vehicle.is_inside_tree():
		_fx("tire_burst", [vehicle.global_transform * vehicle.road_wheel_center(i), previous <= VehicleTires.Stage.FLAT])


## Refleja el neumático `i` en la salud de su pieza.
func _sync_wheel(i: int) -> void:
	var id := "wheel_%d" % i
	var tire := vehicle.tires.tires[i]
	var after := PartState.OK
	if tire.stage != VehicleTires.Stage.OK:
		after = PartState.DESTROYED
	elif vehicle.tires.is_damaged(i):
		after = PartState.DAMAGED
	health[id] = 0.0 if after == PartState.DESTROYED else float(max_health[id]) * tire.pressure
	if after != part_state(id):
		state_by_id[id] = after
		component_changed.emit(id, after)


# --- Internos: impactos --------------------------------------------------------------------

func _finish_hit(result: Dictionary, t0: int) -> Dictionary:
	_fx_shot_dir = Vector3.ZERO
	last_usec = Time.get_ticks_usec() - t0
	result["usec"] = last_usec
	result["outcome_name"] = OUTCOME_TEXT[result["outcome"]]
	if result.has("kill"):
		result["outcome_name"] += ": vehículo destruido" if result["kill"] == "explosion" else ": munición encendida"
	hit_count += 1
	total_usec += last_usec
	last_result = result
	hit_resolved.emit(result)
	return result


## Eslabón, rueda o pieza externa en `p` (sistema del vehículo). Devuelve el id dañado o "".
func _external_hit(p: Vector3, d: Vector3, profile: ArmorPenetration, distance: float, frame: int) -> String:
	if frame == VehicleDamageLayout.Frame.HULL:
		for track in vehicle.belts.size():
			if vehicle.is_track_broken(track):
				continue
			var belt := vehicle.belts[track]
			var nearest := belt.nearest_link(p)
			if belt.link_positions[nearest].distance_to(p) <= LINK_REACH + vehicle.rig.track_thickness:
				var amount := profile.track_damage * (1.0 + WHEEL_TRACK_DAMAGE_GAIN * broken_wheels(track))
				# Una munición que perforaría la zapata (unos 15 mm de acero) la daña mucho más.
				if profile.penetration_at(distance) > 15.0:
					amount *= 3.0
				if not invulnerable:
					vehicle.damage_track(track, amount, vehicle.global_transform * p)
				return "oruga_%s" % ("izq" if track == 0 else "der")
		for i in vehicle.road_wheels.size():
			var wheel := vehicle.road_wheels[i]
			var center := vehicle.road_wheel_center(i)
			var lateral := absf(p.x - center.x)
			if lateral < vehicle.rig.track_width * 0.5 + (0.04 if vehicle.rig.wheeled else 0.0) and Vector2(p.y - center.y, p.z - center.z).length() <= (vehicle.tires.hit_radius(i) if vehicle.tires != null else wheel.radius) + WHEEL_REACH:
				var id := "wheel_%d" % i
				if vehicle.tires != null:
					if vehicle.tires.stage(i) == VehicleTires.Stage.LOST:
						continue
					if not invulnerable:
						vehicle.tires.hit(i, Vector2(p.y - center.y, p.z - center.z).length(), profile.caliber_mm, profile.external_damage,
							vehicle.global_transform * p, vehicle.global_transform.basis * d)
						_sync_wheel(i)
					return id
				if part_state(id) != PartState.DESTROYED:
					_damage_component_raw(id, profile.external_damage)
					return id
	var pm := _to_model(p, frame)
	for part in layout.external_parts:
		if part.kind == "plate" or part.frame != frame or part_state(part.id) == PartState.DESTROYED:
			continue
		if part.box.grow(0.05).has_point(pm):
			_damage_external(part, profile.external_damage, vehicle.global_transform.basis * d * 2.0)
			return part.id
	return ""


func _region_mm(region: VehicleDamageLayout.ArmorRegion, kind: int) -> float:
	var total := 0.0
	# JUG-291: por la puerta abierta no hay chapa.
	if not region.door.is_empty() and vehicle.ramp is VehicleSideDoors \
			and (vehicle.ramp as VehicleSideDoors).is_side_open(-1 if region.door == "left" else 1):
		return 0.0
	for layer: Array in region.layers:
		total += float(layer[1]) * VehicleDamageLayout.material_efficiency(String(layer[0]), kind)
	if not region.plate.is_empty():
		var plate := layout.external_part(region.plate)
		var s := int(plate_state.get(region.plate, 0))
		if plate != null and s < 2:
			total += plate.armor_mm * VehicleDamageLayout.material_efficiency(plate.material, kind) * (1.0 if s == 0 else 0.5)
	return total


## Núcleo que sigue adentro desde `p` por `d` (sistema del vehículo) y cono de esquirlas. `residual_ratio`: parte de
## la penetración que sobró al perforar (0–1); `residual_mm`: lo que sobró en mm RHA (lo gastan las piezas que cruza
## y la chapa de salida). JUG-230: si llega a la otra cara con penetración suficiente, sale (agujero de salida).
func _penetrate(p: Vector3, d: Vector3, profile: ArmorPenetration, residual_ratio: float, residual_mm: float,
		effective_mm: float, source_id: String, result: Dictionary) -> void:
	var pm_hull := p
	var length := profile.core_length_m if profile.core_length_m > 0.0 else CORE_LENGTH
	var exit := layout.exit_region(p, d, _to_model(p, VehicleDamageLayout.Frame.TURRET),
		_dir_to_model(d, VehicleDamageLayout.Frame.TURRET), length)
	var reach := minf(length, float(exit["t"])) if not exit.is_empty() else length
	var incendiary := profile.incendiary_factor
	# Núcleo: cruza piezas hasta frenarse.
	var residual := maxf(residual_mm, 1.0)
	var core_scale := clampf(0.4 + residual_ratio, 0.4, 1.0)
	for entry: Array in _cast_internal(pm_hull, d, reach, true):
		if residual <= 0.0:
			break
		if entry[1] == "crew":
			_hurt_occupant(entry[2], profile.core_person_damage * core_scale, "bullet", entry[3], d, source_id, result)
			residual -= 5.0
		else:
			var c: VehicleDamageLayout.Component = entry[2]
			_damage_component(c, profile.core_damage * core_scale, true, result, incendiary)
			residual -= c.absorb_mm
	# JUG-230: sobrepresión de la carga hueca a quien esté sentado cerca de la entrada.
	if profile.overpressure_damage > 0.0 and crew != null:
		for role: String in crew.occupants.keys():
			var hip := crew.seat_hip(role)
			var closest := Geometry3D.get_closest_point_to_segment(pm_hull, hip, hip + Vector3.UP * layout.occupant_height)
			if closest.distance_to(pm_hull) <= OVERPRESSURE_REACH:
				_hurt_occupant(crew.occupant(role), profile.overpressure_damage, "blast", "body", d, source_id, result)
	# Esquirlas: más con más sobra y chapa más gruesa (arranca más material).
	var count := clampi(roundi(float(profile.spall_fragments) * clampf(0.35 + residual_ratio + effective_mm / 60.0, 0.3, 1.0)),
		1, MAX_SPALL_RAYS)
	var half_angle := profile.spall_half_angle_deg if profile.spall_half_angle_deg > 0.0 else SPALL_HALF_ANGLE
	for i in count:
		var dir := LineOfFire.spread_direction(d, half_angle, _rng)
		var hits := _cast_internal(pm_hull, dir, SPALL_LENGTH, false)
		if hits.is_empty():
			continue
		var first: Array = hits[0]
		if first[1] == "crew":
			_hurt_occupant(first[2], profile.spall_person_damage, "fragment", first[3], dir, source_id, result)
		else:
			_damage_component(first[2], profile.spall_damage, false, result, incendiary)
	result["residual_mm"] = maxf(residual, 0.0)
	result["exited"] = false
	if exit.is_empty() or residual <= 0.0:
		return
	_exit(p, d, exit, residual, profile, result)


## JUG-230: el núcleo (o el chorro) llega a la chapa de la otra cara (`exit` de VehicleDamageLayout.exit_region) con
## `residual` mm RHA: si alcanza para su espesor efectivo con ese ángulo, sale por el punto exterior de la chapa.
func _exit(p: Vector3, d: Vector3, exit: Dictionary, residual: float, profile: ArmorPenetration, result: Dictionary) -> void:
	var region: VehicleDamageLayout.ArmorRegion = exit["region"]
	var frame: int = exit["frame"]
	var dm := _dir_to_model(d, frame)
	var cos_theta := clampf(dm.dot(region.face.normalized()), 0.1, 1.0)
	var exit_mm := _region_mm(region, profile.kind) / cos_theta
	result["exit_region"] = region.name
	result["exit_mm"] = exit_mm
	if residual < exit_mm:
		return
	var q := p + d * float(exit["t"])
	var n_out := _dir_from_model(region.face.normalized(), frame)
	var xf := vehicle.global_transform
	result["exited"] = true
	result["exit_point"] = xf * q
	result["exit_direction"] = (xf.basis * d).normalized()
	if not region.plate.is_empty() and int(plate_state.get(region.plate, 0)) < 2:
		_damage_plate(region.plate, profile.external_damage, d)
	_fx_mark(q, n_out, profile.caliber_mm, Mark.HOLE, frame)
	if effects != null and is_instance_valid(effects) and effects.has_method("exit_spall"):
		_fx_ammo("exit_spall", [xf * q, xf.basis * d, profile.caliber_mm], profile.kind)
	else:
		# Sin el efecto propio: las chispas de una perforación, hacia afuera de la cara de salida.
		_fx_ammo("penetration", [xf * q, xf.basis * n_out, -(xf.basis * n_out), profile.caliber_mm], profile.kind)


## JUG-230: lo que se ve cuando inicia una carga hueca en `point` (mundo; `local` en el sistema del vehículo).
const BIG_HEAT_MM: float = 120.0
func _fx_heat(point: Vector3, normal: Vector3, direction: Vector3, local: Vector3, region: VehicleDamageLayout.ArmorRegion,
		profile: ArmorPenetration) -> void:
	var spaced := not region.plate.is_empty()
	for layer: Array in region.layers:
		if String(layer[0]) == "hhs_spaced":
			spaced = true
	var standoff := HEAT_STANDOFF_M + (HEAT_SPACED_STANDOFF_M if spaced else 0.0) + profile.standoff_m
	if effects != null and is_instance_valid(effects) and effects.has_method("heat_jet"):
		var args: Array = [point, normal, direction, standoff]
		if _fx_arg_count("heat_jet") > args.size():
			# JUG-287: un misil trae su propia bola de fuego (MissileBurst).
			args.append(profile.caliber_mm < BIG_HEAT_MM)
		_fx("heat_jet", args)
	else:
		_fx_ammo("penetration", [point, normal, direction, profile.caliber_mm], profile.kind)
		_fx("vehicle_explosion", [vehicle, local, 0.3])


## Lo que cruza un rayo interno de `o` por `d` (sistema del vehículo) hasta `length`: [[t, "part"|"crew", ref,
## zona]] ordenado por distancia. Con `all` false solo hace falta el primero (igual se ordena: son pocos).
func _cast_internal(o: Vector3, d: Vector3, length: float, all: bool) -> Array:
	var hits: Array = []
	var ot := _to_model(o, VehicleDamageLayout.Frame.TURRET)
	var dt := _dir_to_model(d, VehicleDamageLayout.Frame.TURRET)
	for c in layout.components:
		if part_state(c.id) == PartState.DESTROYED and c.kind != "ammo" and c.kind != "fuel":
			continue
		var oo := ot if c.frame == VehicleDamageLayout.Frame.TURRET else o
		var dd := dt if c.frame == VehicleDamageLayout.Frame.TURRET else d
		var t := _ring_entry(c, oo, dd, length) if c.shape == VehicleDamageLayout.Shape.RING else _box_entry(c.box, oo, dd, length)
		if t >= 0.0:
			hits.append([t, "part", c, ""])
	if crew != null:
		for role: String in crew.occupants:
			var s := crew.occupant(role)
			if s == null:
				continue
			var hip := crew.seat_hip(role)
			var top := hip + Vector3.UP * layout.occupant_height
			var closest := Geometry3D.get_closest_points_between_segments(o, o + d * length, hip, top)
			var gap := closest[0].distance_to(closest[1])
			if gap <= layout.occupant_radius:
				var t := o.distance_to(closest[0]) - sqrt(maxf(layout.occupant_radius * layout.occupant_radius - gap * gap, 0.0))
				hits.append([maxf(t, 0.0), "crew", s, _occupant_zone(role, closest[1].y - hip.y, closest[0] - closest[1])])
	hits.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	if not all and hits.size() > 1:
		hits.resize(1)
	return hits


func _occupant_zone(role: String, height: float, offset: Vector3) -> String:
	if height >= layout.occupant_head_from:
		return "head"
	var side := "left" if offset.x < 0.0 else "right"
	if height <= layout.occupant_legs_below:
		return "leg_" + side
	if Vector2(offset.x, offset.z).length() > layout.occupant_radius * 0.75 and role != "":
		return "arm_" + side
	return "body"


static func _box_entry(box: AABB, o: Vector3, d: Vector3, length: float) -> float:
	var t_min := 0.0
	var t_max := length
	for axis in 3:
		var start := o[axis]
		var dir := d[axis]
		var low := box.position[axis]
		var high := box.end[axis]
		if absf(dir) < 1e-6:
			if start < low or start > high:
				return -1.0
			continue
		var t1 := (low - start) / dir
		var t2 := (high - start) / dir
		if t1 > t2:
			var swap := t1
			t1 = t2
			t2 = swap
		t_min = maxf(t_min, t1)
		t_max = minf(t_max, t2)
		if t_min > t_max:
			return -1.0
	return t_min


static func _ring_entry(c: VehicleDamageLayout.Component, o: Vector3, d: Vector3, length: float) -> float:
	var low := c.center.y - c.height * 0.5
	var high := c.center.y + c.height * 0.5
	var t0 := 0.0
	var t1 := length
	if absf(d.y) < 1e-6:
		if o.y < low or o.y > high:
			return -1.0
	else:
		var a := (low - o.y) / d.y
		var b := (high - o.y) / d.y
		t0 = maxf(0.0, minf(a, b))
		t1 = minf(length, maxf(a, b))
		if t0 > t1:
			return -1.0
	for k in 6:
		var t := lerpf(t0, t1, float(k) / 5.0)
		var q := o + d * t
		var r := Vector2(q.x - c.center.x, q.z - c.center.z).length()
		if r >= c.inner_radius and r <= c.outer_radius:
			return t
	return -1.0


# --- Internos: piezas ----------------------------------------------------------------------

func _set_health(id: String, value: float) -> void:
	health[id] = value
	max_health[id] = value
	state_by_id[id] = PartState.OK


## Baja la salud de `id` y actualiza su estado. Devuelve el estado nuevo.
func _damage_component_raw(id: String, amount: float) -> int:
	if invulnerable or not health.has(id) or amount <= 0.0:
		return part_state(id)
	var before := part_state(id)
	health[id] = maxf(0.0, float(health[id]) - amount)
	var after := PartState.OK
	if float(health[id]) <= 0.0:
		after = PartState.DESTROYED
	elif float(health[id]) <= float(max_health[id]) * 0.5:
		after = PartState.DAMAGED
	state_by_id[id] = after
	if after != before:
		component_changed.emit(id, after)
	return after


func _damage_component(c: VehicleDamageLayout.Component, amount: float, core: bool, result: Dictionary,
		incendiary: float = 1.0) -> void:
	var before := part_state(c.id)
	var after := _damage_component_raw(c.id, amount)
	_note(result, "parts", c.id)
	match c.kind:
		"fuel":
			if _rng.randf() < c.fire_chance * (1.5 if core else 1.0) * incendiary:
				_start_fire(c.id, "crew")
		"engine":
			if _rng.randf() < c.fire_chance * incendiary or (after == PartState.DESTROYED and before != after and _rng.randf() < 0.4):
				_start_fire(c.id, "engine")
		"ammo":
			if _rng.randf() < c.ignite_chance * (1.0 if core else 0.6) * incendiary:
				_ignite_ammo(c.id)


func _damage_external(part: VehicleDamageLayout.ExternalPart, amount: float, push: Vector3) -> void:
	var before := part_state(part.id)
	var after := _damage_component_raw(part.id, amount)
	if after == PartState.DESTROYED and before != after:
		if parts_visual != null:
			parts_visual.break_part(part.id, false, push)
		if part.kind == "smoke_launcher" and vehicle.smoke_launcher != null:
			vehicle.smoke_launcher.set_side_broken(part.side, true)
		part_broken.emit(part.id)


## La placa recibe `amount`: a la mitad de su salud se agrieta (protege la mitad); a cero se cae.
## JUG-337: la que es parte del casco (`baked`) solo se cae con una explosión (`blast`): un proyectil la deja agrietada.
func _damage_plate(id: String, amount: float, push_dir: Vector3, blast: bool = false) -> void:
	if int(plate_state.get(id, 0)) >= 2:
		return
	if not blast and layout.external_part(id).baked:
		amount = minf(amount, float(health.get(id, 0.0)) - 1.0)
	var after := _damage_component_raw(id, amount)
	var stage := 2 if after == PartState.DESTROYED else (1 if after == PartState.DAMAGED else 0)
	if stage <= int(plate_state[id]):
		return
	plate_state[id] = stage
	if stage == 2:
		if parts_visual != null:
			parts_visual.break_part(id, true, vehicle.global_transform.basis * (push_dir.normalized() * 1.5 + Vector3.UP * 0.5))
		part_broken.emit(id)


func _hurt_occupant(soldier: Soldier, amount: float, damage_type: String, zone: String, d: Vector3, source_id: String,
		result: Dictionary) -> void:
	if invulnerable or damage == null or not is_instance_valid(soldier) or soldier.is_dead():
		return
	var event := damage.new_event(source_id, soldier.entity_id, soldier.global_position + Vector3.UP * 0.9, damage_type,
		amount, clock.tick if clock != null else 0)
	event.hit_zone = zone if not zone.is_empty() else "body"
	event.direction = vehicle.global_transform.basis * d
	if damage.apply(event):
		_note(result, "crew", soldier.entity_id)


## Anota `id` en la lista `key` del resultado (PackedStringArray se copia al leerla: hay que volver a guardarla).
static func _note(result: Dictionary, key: String, id: String) -> void:
	var list: PackedStringArray = result.get(key, PackedStringArray())
	if not list.has(id):
		list.append(id)
	result[key] = list


func _hurt_occupants(amount: float, damage_type: String, source_id: String) -> void:
	if crew == null:
		return
	var dummy := {"crew": PackedStringArray()}
	for role: String in crew.occupants.keys():
		_hurt_occupant(crew.occupant(role), amount, damage_type, "body", Vector3.UP, source_id, dummy)


# --- Internos: fuego, munición ------------------------------------------------------------

func _start_fire(component: String, compartment: String) -> void:
	if invulnerable:
		return
	for f in fires:
		if f["component"] == component:
			return
	var c := layout.component(component)
	var local := _from_model(c.middle(), c.frame) if c != null else Vector3(0.0, 1.0, 0.0)
	fires.append({"component": component, "point": local, "intensity": 0.25, "age": 0.0, "compartment": compartment,
		"effect": -1, "checked": false})
	fire_started.emit(component)


func _step_fires(step: float) -> void:
	var i := 0
	while i < fires.size():
		var f := fires[i]
		f["age"] = float(f["age"]) + step
		if not bool(f["checked"]) and float(f["age"]) >= AFES_DELAY:
			f["checked"] = true
			var bottles := 0 if bool(f.get("skip_afes", false)) else int(afes_bottles.get(f["compartment"], 0))
			if bottles > 0:
				afes_bottles[f["compartment"]] = bottles - 1
				if _rng.randf() < AFES_SUCCESS:
					fires.remove_at(i)
					fire_out.emit(f["component"])
					continue
			# Sobrevivió al extintor: se ve, y la tripulación sale.
			f["effect"] = _fx_int("start_fire", [vehicle, f["point"], float(f["intensity"])])
			if crew != null and crew.capable_count() > 0 and not crew.is_evacuating():
				crew.evacuate(true)
		if bool(f["checked"]):
			f["intensity"] = minf(1.0, float(f["intensity"]) + FIRE_GROWTH * step)
			_fx("set_fire_intensity", [int(f["effect"]), float(f["intensity"])])
			burnt = minf(1.0, burnt + 0.004 * float(f["intensity"]) * step)
			if f["compartment"] == "crew":
				_hurt_occupants(BURN_DAMAGE * float(f["intensity"]) * step, "burn", "")
				if float(f["age"]) >= FIRE_TO_AMMO_SECONDS and float(f["intensity"]) >= FIRE_TO_AMMO_INTENSITY:
					_ignite_ammo("ammo_stowed")
			elif float(f["age"]) >= FIRE_TO_AMMO_SECONDS:
				# El del motor pasa al compartimento por el tanque de al lado.
				_start_fire("fuel_upper", "crew")
			if float(f["age"]) >= BURN_OUT_SECONDS and not destroyed:
				_destroy("quemado")
		i += 1


func _ignite_ammo(component: String) -> void:
	if invulnerable or cookoff or cookoff_left > 0.0:
		return
	cookoff_left = COOKOFF_DELAY
	_start_fire(component, "ammo")
	if crew != null and crew.capable_count() > 0 and not crew.is_evacuating():
		crew.evacuate(true)


func _start_deflagration() -> void:
	if invulnerable:
		return
	cookoff = true
	cookoff_time = 0.0
	_destroy("deflagración de la munición")
	var vents: Array[Vector3] = []
	for hatch in layout.turret_hatches:
		vents.append(_from_model(hatch, VehicleDamageLayout.Frame.TURRET))
	_fx("ammo_cookoff", [vehicle, vents, COOKOFF_SECONDS])
	cookoff_started.emit()
	_lethal_pending = COOKOFF_LETHAL_DELAY
	var lucky := _rng.randf() < COOKOFF_EXPLOSION_CHANCE
	if _sure_explosion > 0.0:
		_explosion_pending = _sure_explosion
	elif lucky:
		_explosion_pending = COOKOFF_EXPLOSION_DELAY


func _cookoff_explosion() -> void:
	if invulnerable or exploded:
		return
	exploded = true
	_destroy("explosión de la munición")
	burnt = maxf(burnt, 0.6)
	var local := _from_model(layout.component("ammo_ready").middle() if layout.component("ammo_ready") != null else Vector3(0, 1.4, 0.5),
		VehicleDamageLayout.Frame.TURRET)
	var definition := vehicle.definition.cookoff_explosive
	_fx("vehicle_explosion", [vehicle, local, definition.charge_kg if definition != null else 2.0])
	_hurt_occupants(COOKOFF_DAMAGE, "blast", "")
	if explosions != null and definition != null:
		# JUG-234: el daño y la onda de ExplosionService se aplican igual, pero su explosión de suelo (bola chica, terrones
		# y polvo) no se dibuja si VehicleDamageEffects dibuja la del vehículo: antes se veían dos explosiones encimadas.
		var drawn := effects != null and is_instance_valid(effects) and effects.has_method("vehicle_explosion")
		explosions.detonate(definition, vehicle.global_transform * local, vehicle.entity_id, drawn)
	vehicle.wreck_wheels(local, _rng.randi())


func _destroy(reason: String) -> void:
	if invulnerable or destroyed:
		return
	destroyed = true
	destroy_reason = reason
	repair = {}
	vehicle.set_drive(0.0, 0.0)
	vehicle.set_trigger(false)
	_apply_vehicle_effects()
	vehicle_destroyed.emit(reason)


# --- Internos: efectos en el vehículo ------------------------------------------------------

## Los efectos de las piezas y de la tripulación en TrackedVehicle (único que los escribe).
func _apply_vehicle_effects() -> void:
	var engine := part_state("engine")
	var transmission := part_state("transmission")
	var power := ENGINE_DAMAGED_POWER if engine == PartState.DAMAGED else 1.0
	if sputter_left > 0.0:
		power = SPUTTER_POWER
	vehicle.engine_factor = 0.0 if engine == PartState.DESTROYED or destroyed else power
	var gearbox_hurt := transmission == PartState.DAMAGED
	vehicle.speed_factor = 0.0 if transmission == PartState.DESTROYED else (TRANSMISSION_SPEED if gearbox_hurt else 1.0)
	vehicle.accel_factor = TRANSMISSION_ACCEL if gearbox_hurt else 1.0
	vehicle.steer_factor = TRANSMISSION_STEER if gearbox_hurt else 1.0
	var manned := crew != null and crew.manned
	var driver_ok := not manned or crew.is_capable("driver")
	var evacuating := crew != null and crew.is_evacuating()
	vehicle.drive_locked = destroyed or not driver_ok or engine == PartState.DESTROYED \
		or transmission == PartState.DESTROYED or evacuating or (not repair.is_empty()) \
		or (crew != null and crew.is_transferring())
	var ring := part_state("turret_ring")
	vehicle.turret_locked = destroyed or ring == PartState.DESTROYED
	var turret := 0.5 if ring == PartState.DAMAGED else 1.0
	# JUG-257 (decisión del usuario): el artillero herido sigue disparando bien; el arma solo se calla si está muerto o
	# no hay nadie en el puesto. La puntería no cambia por heridas ni por daño de piezas (D513).
	var gunner_ok := true
	if manned:
		var gunner := crew.occupant("gunner")
		gunner_ok = gunner != null and not gunner.is_dead()
	vehicle.turret_speed_factor = turret
	vehicle.gun_spread_factor = 1.0
	vehicle.gun_locked = destroyed or not gunner_ok or evacuating
	for track in 2:
		var broken := broken_wheels(track)
		var worn := 1.0 - TRACK_WORN_GRIP * (1.0 - track_integrity_fraction(track))
		vehicle.traction_factor[track] = maxf(0.2, (1.0 - WHEEL_TRACTION_LOSS * broken) * worn)
		vehicle.track_drag[track] = WHEEL_DRAG * broken


## JUG-293: aire y desgaste de los neumáticos; las chispas de la llanta en lo duro.
func _step_tires(delta: float) -> void:
	var tires := vehicle.tires
	var travelled := vehicle.forward_speed() * delta
	if invulnerable:
		return
	tires.step(delta, travelled)
	if not tires.any_damaged:
		return
	_spark_timer += delta
	if _spark_timer < SPARK_STEP or vehicle.linear_velocity.length() < SPARK_SPEED:
		return
	_spark_timer = 0.0
	for i in tires.tires.size():
		var t := tires.tires[i]
		if t.stage == VehicleTires.Stage.RIM and vehicle.state.wheel_contact[i] and t.softness < SPARK_SOFTNESS:
			_fx("rim_sparks", [vehicle.state.wheel_ground[i], vehicle.linear_velocity])


## JUG-253: integridad de la oruga `track` (0–1; cortada 1, porque la cortada ya no agarra por otro lado).
func track_integrity_fraction(track: int) -> float:
	if vehicle.is_track_broken(track):
		return 1.0
	return clampf(vehicle.state.track_integrity[track] / maxf(vehicle.definition.track_integrity, 0.001), 0.0, 1.0)


func engine_sputtering() -> bool:
	return sputter_left > 0.0


## Falla del motor dañado: solo acelerando (con el motor parado o al ralentí no se nota).
func _step_sputter(delta: float) -> void:
	if part_state("engine") != PartState.DAMAGED or destroyed:
		sputter_left = 0.0
		_sputter_next = -1.0
		return
	if sputter_left > 0.0:
		sputter_left = maxf(0.0, sputter_left - delta)
		return
	if _sputter_next < 0.0:
		_sputter_next = _rng.randf_range(SPUTTER_EVERY.x, SPUTTER_EVERY.y)
	if absf(vehicle.state.throttle) < SPUTTER_MIN_THROTTLE or vehicle.drive_locked:
		return
	_sputter_next -= delta
	if _sputter_next > 0.0:
		return
	_sputter_next = -1.0
	sputter_left = _rng.randf_range(SPUTTER_LENGTH.x, SPUTTER_LENGTH.y)
	sputter_count += 1
	var exhaust := vehicle.global_transform * (vehicle.rig.exhaust_point if vehicle.rig.has_exhaust \
		else Vector3(0.5, vehicle.rig.turret_pivot.y, 2.5))
	_fx("engine_sputter", [exhaust, vehicle.global_transform.basis.z.normalized()])


## Ruedas rotas que gastan la cinta al andar (pasadas WHEEL_WEAR_FREE): se corta en la rueda rota más atrás.
func _step_wheel_wear(delta: float) -> void:
	if invulnerable or destroyed or vehicle.rig.wheeled:
		return
	var travelled := absf(vehicle.forward_speed()) * delta
	if travelled <= 0.0:
		return
	for track in 2:
		var extra := broken_wheels(track) - WHEEL_WEAR_FREE
		if extra <= 0 or vehicle.is_track_broken(track):
			continue
		var at := vehicle.global_position
		for i in vehicle.road_wheels.size():
			if vehicle.road_track[i] == track and part_state("wheel_%d" % i) == PartState.DESTROYED:
				at = vehicle.global_transform * vehicle.road_wheels[i].center
		vehicle.damage_track(track, WHEEL_WEAR_PER_M * extra * travelled, at)


func _repair_blocker() -> String:
	if destroyed:
		return "el vehículo está destruido"
	if not repair.is_empty():
		return "ya está reparando"
	if absf(vehicle.forward_speed()) > STILL_SPEED:
		return "tiene que estar quieto"
	if is_burning() or cookoff:
		return "está en llamas"
	if crew != null and crew.manned and crew.capable_count() == 0:
		return "no queda nadie capaz de reparar"
	return ""


func _workshop() -> VehicleWorkshop:
	for w in workshops:
		if is_instance_valid(w) and w.contains(vehicle.global_position):
			return w
	return null


func _step_repair(step: float) -> void:
	# El aro se empieza a reparar solo al quedar quieto dentro de un taller.
	if repair.is_empty() and part_state("turret_ring") != PartState.OK and not destroyed and _workshop() != null \
			and absf(vehicle.forward_speed()) <= STILL_SPEED:
		start_ring_repair()
	if repair.is_empty():
		return
	if absf(vehicle.forward_speed()) > STILL_SPEED + 0.2 or absf(vehicle.state.throttle) > 0.05 or absf(vehicle.state.steer) > 0.05:
		cancel_repair("se movió: reparación cortada")
		return
	if repair["kind"] == "ring" and _workshop() == null:
		cancel_repair("salió del taller: reparación cortada")
		return
	if is_burning() or destroyed:
		cancel_repair("fuego: reparación cortada")
		return
	repair["left"] = float(repair["left"]) - step
	if repair["kind"] == "track" and vehicle.tires != null:
		# JUG-293: de a una rueda, la peor primero; si se corta, las ya cambiadas quedan.
		var per := maxf(vehicle.definition.track_patch_seconds, 0.1)
		while int(repair["changed"]) < floori((float(repair["total"]) - float(repair["left"])) / per + 0.001) and vehicle.tires.worst() >= 0:
			repair["changed"] = int(repair["changed"]) + 1
			change_wheel(vehicle.tires.worst())
	if float(repair["left"]) > 0.0:
		return
	var kind: String = repair["kind"]
	if kind == "track" and vehicle.rig.wheeled:
		while vehicle.tires.worst() >= 0:
			change_wheel(vehicle.tires.worst())
	elif kind == "track":
		vehicle.repair_track(int(repair["track"]))
	else:
		health["turret_ring"] = max_health["turret_ring"]
		state_by_id["turret_ring"] = PartState.OK
		component_changed.emit("turret_ring", PartState.OK)
	repair = {}
	repair_finished.emit(kind)
	if kind == "track" and not vehicle.rig.wheeled:
		# La otra, si también está dañada.
		start_track_repair()
		if not last_repair_failure.is_empty():
			last_repair_failure = ""


# --- Internos: sistemas y efectos ----------------------------------------------------------

## Punto del vehículo → sistema del modelo (torreta a 0° si `frame` es TURRET).
func _to_model(p: Vector3, frame: int) -> Vector3:
	if frame != VehicleDamageLayout.Frame.TURRET:
		return p
	return layout.turret_pivot + Basis(Vector3.UP, -vehicle.state.turret_yaw) * (p - layout.turret_pivot)


func _dir_to_model(d: Vector3, frame: int) -> Vector3:
	return d if frame != VehicleDamageLayout.Frame.TURRET else Basis(Vector3.UP, -vehicle.state.turret_yaw) * d


func _dir_from_model(d: Vector3, frame: int) -> Vector3:
	return d if frame != VehicleDamageLayout.Frame.TURRET else Basis(Vector3.UP, vehicle.state.turret_yaw) * d


## Sistema del modelo → punto del vehículo con la torreta como está.
func _from_model(p: Vector3, frame: int) -> Vector3:
	if frame != VehicleDamageLayout.Frame.TURRET:
		return p
	return layout.turret_pivot + Basis(Vector3.UP, vehicle.state.turret_yaw) * (p - layout.turret_pivot)


## Marca en el punto (local al vehículo `p`, normal `n`). VehicleDamageEffects la cuelga de la torreta si cae
## en ella (gira con ella).
## JUG-235: si los efectos lo aceptan, también la dirección del tiro (sistema del vehículo).
func _fx_mark(p: Vector3, n: Vector3, caliber: float, kind: int, _frame: int) -> void:
	var args: Array = [vehicle, p, n, caliber, kind]
	if _fx_shot_dir != Vector3.ZERO and _fx_arg_count("add_mark") > args.size():
		args.append(_fx_shot_dir)
	_fx("add_mark", args)


## Cuántos argumentos acepta el método `method` de los efectos (0 si no hay efectos).
func _fx_arg_count(method: String) -> int:
	if effects == null or not is_instance_valid(effects):
		return 0
	if _fx_arg_counts_of != effects.get_instance_id():
		_fx_arg_counts_of = effects.get_instance_id()
		_fx_arg_counts.clear()
		for m in effects.get_method_list():
			_fx_arg_counts[m["name"]] = (m["args"] as Array).size()
	return int(_fx_arg_counts.get(method, 0))


func _fx(method: String, args: Array) -> void:
	if effects != null and is_instance_valid(effects) and effects.has_method(method):
		effects.callv(method, args)


## JUG-231/232: como _fx, pero agrega el tipo de munición (ArmorPenetration.Kind) como último argumento si el
## método de los efectos lo acepta (VehicleDamageEffects: `ammo_kind`); a efectos sin ese argumento se les llama igual
## que antes.
func _fx_ammo(method: String, args: Array, ammo_kind: int) -> void:
	if effects == null or not is_instance_valid(effects) or not effects.has_method(method):
		return
	if _fx_arg_counts_of != effects.get_instance_id():
		_fx_arg_counts_of = effects.get_instance_id()
		_fx_arg_counts.clear()
		for m in effects.get_method_list():
			_fx_arg_counts[m["name"]] = (m["args"] as Array).size()
	var call_args := args.duplicate()
	if int(_fx_arg_counts.get(method, 0)) > args.size():
		call_args.append(ammo_kind)
	effects.callv(method, call_args)


func _fx_int(method: String, args: Array) -> int:
	if effects != null and is_instance_valid(effects) and effects.has_method(method):
		var value: Variant = effects.callv(method, args)
		return int(value) if value is int else -1
	return -1

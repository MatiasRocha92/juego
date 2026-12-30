class_name ExplosionEffect
extends Node3D

## Lo que se ve de una explosión (RTS-025; JUG-120, D314). Solo presentación: el daño ya lo resolvió
## ExplosionService y el cráter físico lo pone CraterService (JUG-105).
## - Destello: una luz muy breve y un fogonazo blanco anaranjado (burst_flash.gdshader, JUG-313: el fuego es un flash;
##   una explosión en tierra casi no tiene bola de fuego: es tierra y polvo lanzados).
## - La onda expansiva dibujada (JUG-120) se quitó en JUG-124: costaba rendimiento.
## - Chorros de tierra: con GPU los hace el humo volumétrico (SmokeVolumes, `jet_velocities`); sin GPU,
##   lenguas de bocanadas con gravedad (JUG-122). Siempre: trocitos estirados por la velocidad
##   (EjectaStreaks) que chocan con el terreno y las casas.
## - Sacudida de la cámara cuando la onda llega a ella (a la velocidad del sonido), según la distancia.
## Con `solids` (SolidField) nada atraviesa el terreno ni las casas; sin él, se mueve libre.

const FLASH_SECONDS: float = 0.09
const FLASH_COLOR: Color = Color(1.0, 0.78, 0.45)
const DIRT_COLOR: Color = Color(0.22, 0.18, 0.14)
const DUST_COLOR: Color = Color(0.52, 0.47, 0.4)
const SOUND_SPEED: float = 343.0
## Sacudida de cámara por kg^(1/3) a 10 m; cae con la distancia.
const SHAKE_PER_ROOT_KG: float = 0.25
## JUG-313: 0,45 → 0,14 (lo que dura ahora el fuego).
const FIRE_LIGHT_SECONDS: float = 0.14
const FLASH_SHADER: Shader = preload("res://game/effects/burst_flash.gdshader")
## Fogonazo: ancho (m por kg^(1/3)), duración (s, más algo por tamaño) y alto respecto del ancho por forma (en el orden de
## Style).
const FLASH_M_PER_ROOT: float = 3.6
const FLASH_CORE_SECONDS: float = 0.1
const FLASH_TALL: PackedFloat32Array = [1.2, 0.85, 1.7, 1.1, 1.0, 1.1, 1.1, 1.5, 1.4, 0.8]
const FIRE_LIGHT_COLOR: Color = Color(1.0, 0.45, 0.12)
## Luces con sombra: solo desde estos kilos (visuales), y como mucho MAX_SHADOWED explosiones a la vez.
const SHADOW_MIN_KG: float = 0.3
const MAX_SHADOWED: int = 2
## JUG-328: cada luz con sombra vuelve a dibujar en seis direcciones lo que alcanza. Con árboles eran hasta 140 millones de
## triángulos por cuadro en una salva: de día (donde casi no se nota) no se los cuenta; de noche, solo en una explosión a la vez.
const NIGHT_EYE: float = 1.5
## JUG-137: impactos de tierra que cae: base y por kg^(1/3) (visuales).
const IMPACTS_BASE: float = 4.0
const IMPACTS_PER_ROOT: float = 30.0
## JUG-259 (video de artillería en cámara lenta, logs/jug259/referencia): las explosiones grandes (artillería, cohetes,
## mortero pesado) no son todas iguales. Cada una elige una forma con su semilla visual:
## - FAN: la de siempre, corona de chorros de tierra en abanico;
## - BUTTERFLY: el proyectil llega acostado y revienta hacia los costados: dos lóbulos de hollín negro con fuego
##   dentro a lo largo de un eje, una falda de polvo claro muy ancha y baja y la columna blanca fina en el medio;
## - COLUMN: entra empinado con espoleta de retardo: chorro vertical alto con fuego, columna blanca alta que termina
##   en una nube oscura arriba y base negra compacta;
## - SOOT: nube de hollín negro, más ancha que alta, que hierve y sube despacio (poca tierra);
## - EARTH: suelo blando, mucha tierra oscura: más chorros, más terrones y algo de hollín a los costados.
## JUG-282 (D544), cinco más:
## - CROWN: corona hueca de muchos chorros finos abiertos, con el medio casi vacío;
## - OBLIQUE: llega tendido y la tierra sale casi toda hacia adelante, con una nube de hollín que corre;
## - FIREBALL: bola de fuego grande que sube y se vuelve negra;
## - GEYSERS: dos o tres columnas de tierra de distinto alto, algo inclinadas;
## - STAR: revienta al tocar: puntas largas de tierra a ras del suelo y poca altura.
## Solo presentación: el daño, la metralla y el cráter no cambian.
enum Style { FAN, BUTTERFLY, COLUMN, SOOT, EARTH, CROWN, OBLIQUE, FIREBALL, GEYSERS, STAR }
const STYLE_NAMES: PackedStringArray = ["abanico", "mariposa", "columna", "hollín", "tierra", "corona", "oblicua", "bola de fuego", "géiseres", "estrella"]
## Desde estos kilos (visuales) se elige entre todas las formas; desde SMALL_STYLE_KG (mortero de 82), entre las que no son de
## proyectil grande (SMALL_STYLE_WEIGHTS) y sin columna blanca; las más chicas, siempre FAN.
const STYLE_MIN_KG: float = 2.0
const SMALL_STYLE_KG: float = 0.7
## Peso de cada forma (en el orden de Style).
const STYLE_WEIGHTS: PackedFloat32Array = [0.11, 0.17, 0.11, 0.08, 0.1, 0.11, 0.1, 0.08, 0.07, 0.07]
const SMALL_STYLE_WEIGHTS: PackedFloat32Array = [0.28, 0.12, 0.0, 0.1, 0.17, 0.14, 0.12, 0.0, 0.0, 0.07]
## Las últimas formas que salieron no se repiten (entre todas las explosiones que eligen).
const NO_REPEAT: int = 3
## Variación propia de cada explosión, dentro de su forma: kilos, ancho, cada chorro, hollín, fuego y tono del polvo.
const VARY_KG := Vector2(0.8, 1.25)
const VARY_SPREAD := Vector2(0.9, 1.15)
const VARY_JET := Vector2(0.75, 1.2)
const VARY_SOOT := Vector2(0.6, 1.4)
const VARY_FIRE := Vector2(0.7, 1.4)
const VARY_TONE := Vector2(0.82, 1.12)
## Probabilidad de la columna blanca central por forma (en el orden de Style) y su alto (m por kg^(1/3)).
const COLUMN_CHANCE: PackedFloat32Array = [0.35, 0.5, 1.0, 0.2, 0.3, 0.0, 0.2, 0.0, 0.0, 0.0]
## JUG-283: baja y ancha (con 4,2 era un caño recto muy alto).
const COLUMN_M_PER_ROOT: float = 2.4
## Un chorro más empinado que STEEP (coseno con la vertical) sale más lento: ninguno sube como un tubo.
const STEEP: float = 0.8
const STEEP_SLOW: float = 0.62
## Tope de lo que sube un chorro (m/s, por la raíz de la escala).
const MAX_CLIMB: float = 12.0
## Las herramientas y las pruebas fijan la forma (−1: al azar).
static var forced_style: int = -1
static var _recent: Array[int] = []

var flash: OmniLight3D
## JUG-132: luz naranja del fuego interior (dura lo que el fuego, FIRE_LIGHT_SECONDS).
var fire_light: OmniLight3D
## JUG-132: terrones y piedras grandes.
var clods: EjectaClods
## JUG-137 (D331): tierra que cae sin dibujarse: solo sus impactos (bocanadas de polvo).
var impacts: EjectaImpacts
var core: MeshInstance3D
## JUG-122: chorros de tierra (terrones con gravedad) y trocitos estirados.
var jets: DustPuffs
var streaks: EjectaStreaks
## JUG-123 (D317): con humo volumétrico (SmokeVolumes), los chorros y el polvo del anillo los hace el
## fluido: aquí no se dibujan bocanadas, solo los trocitos. `jet_velocities` dice al fluido hacia dónde.
## JUG-126: ancho del dibujo (ExplosiveDefinition.visual_spread).
var spread: float = 1.0
static var volumetric_smoke: bool = false
var jet_velocities: Array[Vector3] = []
var start_point: Vector3
## JUG-259: forma elegida, eje de los lóbulos (horizontal, unitario) y alto de la columna blanca (m; 0 sin columna).
var style: Style = Style.FAN
var axis: Vector3 = Vector3.RIGHT
var column_m: float = 0.0
## JUG-282: hacia dónde sale la oblicua (horizontal, unitario), kilos con que se dibuja esta explosión y su variación.
var forward: Vector3 = Vector3.FORWARD
var visual_kg: float = 0.0
var soot: float = 1.0
var fire: float = 1.0
var tone: float = 1.0
## JUG-315: ExplosiveDefinition.fire_mushroom, y dónde está la luz de su fuego (sube con él).
var mushroom: float = 0.0
var _fire_seconds: float = FIRE_LIGHT_SECONDS
var _fire_climb: float = 0.0
var _fire_from: float = 0.0
## JUG-317: lo que alumbra el humo (FireGlow): fuerza del destello y del fuego, media distancia (m por kg^(1/3)); y de noche el
## alcance de las luces crece con `DayCycle.eye` (parte): el círculo de luz se pierde en la oscuridad en vez de cortarse.
const GLOW_FLASH: float = 12.0
const GLOW_FIRE: float = 7.0
const GLOW_HALF_M: float = 2.2
static var night_reach: float = 0.7
var _root_kg: float = 1.0
## JUG-260: hacia dónde venía el proyectil (cero: sin dirección). La mariposa revienta a los costados de la trayectoria
## (la vaina se abre de lado) y la tierra sale algo más hacia adelante (FORWARD_BIAS).
var incoming: Vector3 = Vector3.ZERO
const FORWARD_BIAS: float = 0.18
## JUG-328: trocitos en el aire con los que una explosión nueva ya suelta solo SALVO_SHARE de los suyos.
const SALVO_BITS: float = 1600.0
const SALVO_SHARE: float = 0.3
## JUG-262: estallido en el aire (spawn_airburst) y dónde pegó la metralla en el suelo.
var airburst: bool = false
var ground_hits := PackedVector3Array()
const AXIS_JITTER_RAD: float = 0.35
## JUG-273 (D534): cuánto barro hay donde estalla (0 a 1): más pedazos y más grandes, gotas gruesas y oscuras; en vez de
## polvo, lo que cae salpica (MudSplats).
var mud: float = 0.0
const MUD_MIN: float = 0.2
## Color lineal del barro que vuela.
const MUD_COLOR := Color(0.05, 0.036, 0.024)
## JUG-287: explosión de misil (null: la de siempre) y cuánto sigue de largo.
var burst: MissileBurst
var carry: float = 0.0
var _age: float = 0.0
var _flash_energy: float = 0.0
var _fire_energy: float = 0.0
var _holds_shadow: bool = false
static var _shadowed_lights: int = 0


## `definition`: el proyectil (su carga da el tamaño). `rng_seed`: variación visual (no la de la batalla).
## JUG-260: `incoming`: hacia dónde venía el proyectil (cero: sin dirección).
static func spawn(parent: Node3D, origin: Vector3, definition: ExplosiveDefinition, solids: SolidField = null,
		rng_seed: int = 0, incoming: Vector3 = Vector3.ZERO, mud_amount: float = 0.0, passes_through: bool = false) -> ExplosionEffect:
	var effect := ExplosionEffect.new()
	effect.carry = MissileBurst.PASS_THROUGH if passes_through else MissileBurst.STOPPED
	effect.incoming = incoming
	effect.mud = mud_amount if mud_amount >= MUD_MIN else 0.0
	parent.add_child(effect)
	effect.global_position = origin
	effect._build(origin, definition, solids, rng_seed)
	return effect


## JUG-262: estallido en el aire en `origin` (espoleta de proximidad): destello y bola en alto, sin tierra lanzada;
## esquirlas al rojo que bajan hacia donde la metralla pegó en el suelo (`ground_hits`, las de la simulación).
static func spawn_airburst(parent: Node3D, origin: Vector3, definition: ExplosiveDefinition, solids: SolidField,
		rng_seed: int, ground_hits: PackedVector3Array) -> ExplosionEffect:
	var effect := ExplosionEffect.new()
	effect.airburst = true
	effect.ground_hits = ground_hits
	parent.add_child(effect)
	effect.global_position = origin
	effect._build(origin, definition, solids, rng_seed)
	return effect


func _build(origin: Vector3, definition: ExplosiveDefinition, solids: SolidField, rng_seed: int) -> void:
	var charge := maxf(definition.visual_kg(), 0.05)
	spread = maxf(definition.visual_spread, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed if rng_seed != 0 else hash(origin)
	if not airburst and charge >= SMALL_STYLE_KG:
		var own := RandomNumberGenerator.new()
		own.seed = rng.seed + 282
		charge *= own.randf_range(VARY_KG.x, VARY_KG.y)
		spread = maxf(spread * own.randf_range(VARY_SPREAD.x, VARY_SPREAD.y), 1.0)
		soot = own.randf_range(VARY_SOOT.x, VARY_SOOT.y)
		fire = own.randf_range(VARY_FIRE.x, VARY_FIRE.y)
		tone = own.randf_range(VARY_TONE.x, VARY_TONE.y)
	visual_kg = charge
	mushroom = definition.fire_mushroom
	var root := pow(charge, 1.0 / 3.0)
	# El origen, apenas sobre el suelo y fuera de lo sólido (si el cráter lo dejó dentro).
	var start := origin + Vector3.UP * 0.3
	if airburst:
		start = origin
	elif solids != null:
		for i in 8:
			if not solids.is_solid(start):
				break
			start += Vector3.UP * SolidField.CELL
	flash = OmniLight3D.new()
	flash.light_volumetric_fog_energy = LightShafts.fire_air()
	flash.light_color = FLASH_COLOR
	_root_kg = root
	var reach := 1.0 + night_reach * (DayCycle.eye - 1.0)
	flash.omni_range = (6.0 + 9.0 * root) * reach
	_flash_energy = 4.0 + 4.0 * root
	flash.light_energy = _flash_energy * DayCycle.eye
	# JUG-132 (D326): el destello y el fuego proyectan sombras de lo que está cerca (paredes, árboles,
	# soldados), desde un poco más arriba que el estallido para que las sombras caigan hacia fuera.
	# Solo las explosiones medianas y grandes, y pocas a la vez (cada luz con sombra es cara).
	var shadowed := charge >= SHADOW_MIN_KG and _shadowed_lights < MAX_SHADOWED
	flash.shadow_enabled = shadowed
	flash.shadow_caster_mask = shadow_casters()
	add_child(flash)
	flash.global_position = start + Vector3.UP * (0.8 + 0.4 * root)
	fire_light = OmniLight3D.new()
	fire_light.light_volumetric_fog_energy = LightShafts.fire_air()
	fire_light.light_color = FIRE_LIGHT_COLOR
	fire_light.omni_range = (5.0 + 6.0 * root) * reach
	_fire_energy = 2.0 + 2.5 * root
	fire_light.light_energy = _fire_energy * DayCycle.eye
	fire_light.shadow_enabled = shadowed
	fire_light.shadow_caster_mask = flash.shadow_caster_mask
	add_child(fire_light)
	fire_light.global_position = start + Vector3.UP * (1.0 + 0.6 * root)
	if mushroom > 0.0:
		_fire_seconds = SmokeFluid.MUSHROOM_SECONDS
		_fire_climb = 2.2 * root * mushroom
		_fire_from = fire_light.global_position.y
	if shadowed:
		_shadowed_lights += 1
		_holds_shadow = true
	core = _core_mesh(FLASH_M_PER_ROOT * root * sqrt(spread), FLASH_CORE_SECONDS + 0.015 * root, float(rng.seed % 1000) * 0.1)
	add_child(core)
	core.global_position = start + Vector3.UP * 0.75 * root
	jets = DustPuffs.new()
	jets.solids = solids
	jets.top_level = true
	jets.gravity = 7.5
	jets.drag = 0.45
	jets.lift = 0.0
	jets.core = 1.3
	add_child(jets)
	jets.global_transform = Transform3D.IDENTITY
	streaks = EjectaStreaks.new()
	streaks.solids = solids
	add_child(streaks)
	clods = EjectaClods.new()
	clods.solids = solids
	if mud > 0.0:
		clods.make_muddy()
		# Gotas de barro: afinadas, no tablitas.
		streaks.set_taper(0.8)
	add_child(clods)
	impacts = EjectaImpacts.new()
	impacts.solids = solids
	add_child(impacts)
	start_point = start
	if airburst:
		# La bola de un estallido en el aire es redonda y más grande que la de suelo (no la aplasta la tierra).
		_flash_material.set_shader_parameter("solo_look", FLASH_LOOK)
		spread = 1.4
		_spray_airburst(start, root, rng)
		_shake_camera(origin, root * 0.8)
		return
	if definition.missile_blast:
		burst = MissileBurst.new()
		_flash_material.set_shader_parameter("solo_look", Vector4(-1.1, FLASH_LOOK.y, FLASH_LOOK.z, FLASH_LOOK.w))
		burst.build(self, start, root, incoming, carry, rng)
		_shake_camera(origin, root)
		return
	_choose_style(definition.visual_kg(), root, rng)
	_flash_material.set_shader_parameter("solo_look", Vector4(-FLASH_TALL[style], FLASH_LOOK.y, FLASH_LOOK.z, FLASH_LOOK.w))
	_throw_dirt(start, root, rng)
	_shake_camera(origin, root)


## JUG-122: tierra lanzada como en las fotos de referencia. Unos chorros en abanico (3–5): cada uno es una
## fila de terrones en la misma dirección a velocidades distintas, así que se estira en una lengua oscura y
## luego cae. Más cientos de trocitos que salen rápido, estirados por la velocidad, que caen y se paran.
func _throw_dirt(start: Vector3, root: float, rng: RandomNumberGenerator) -> void:
	var scale := sqrt(root)
	# JUG-126: con `spread` > 1, más chorros y más abiertos, con la misma subida (no más altos).
	var lobes := rng.randi_range(3, 5) + roundi((spread - 1.0) * 3.0)
	var lobe_dirs: Array[Vector3] = []
	var jet_speed := 21.0
	match style:
		Style.BUTTERFLY:
			# Hacia los dos costados del eje, bajos (55–75° de la vertical).
			lobes = rng.randi_range(2, 3) * 2
			var axis_yaw := atan2(axis.z, axis.x)
			for k in lobes:
				var side := PI if k % 2 == 1 else 0.0
				var yaw := axis_yaw + side + rng.randf_range(-0.45, 0.45)
				var tilt := deg_to_rad(rng.randf_range(50.0, 72.0))
				lobe_dirs.append(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw)))
			jet_speed = 15.0
		Style.COLUMN:
			lobes = rng.randi_range(4, 5)
			for k in lobes:
				var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / lobes
				var tilt := deg_to_rad(rng.randf_range(12.0, 34.0))
				lobe_dirs.append(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw)))
			jet_speed = 24.0
		Style.SOOT:
			lobes = rng.randi_range(2, 3)
			for k in lobes:
				var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / lobes
				var tilt := deg_to_rad(rng.randf_range(20.0, 45.0))
				lobe_dirs.append(_widen(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))))
			jet_speed = 11.0
		Style.CROWN:
			lobes = rng.randi_range(8, 10)
			var open := rng.randf_range(30.0, 40.0)
			for k in lobes:
				lobe_dirs.append(_widen(_dir(TAU * (k + rng.randf_range(-0.25, 0.25)) / lobes, open + rng.randf_range(-4.0, 4.0))))
			jet_speed = 19.0
		Style.OBLIQUE:
			lobes = rng.randi_range(5, 6)
			var ahead_yaw := atan2(forward.z, forward.x)
			for k in lobes:
				# El último, corto y hacia atrás.
				var back := k == lobes - 1
				lobe_dirs.append(_dir(ahead_yaw + (PI if back else 0.0) + rng.randf_range(-0.55, 0.55), rng.randf_range(15.0, 30.0) if back else rng.randf_range(38.0, 66.0)) * (0.55 if back else 1.0))
			jet_speed = 22.0
		Style.FIREBALL:
			lobes = 3
			for k in lobes:
				lobe_dirs.append(_widen(_dir(TAU * (k + rng.randf_range(-0.3, 0.3)) / lobes, rng.randf_range(25.0, 50.0))))
			jet_speed = 12.0
		Style.GEYSERS:
			lobes = rng.randi_range(2, 3)
			for k in lobes:
				lobe_dirs.append(_dir(TAU * (k + rng.randf_range(-0.3, 0.3)) / lobes, rng.randf_range(16.0, 38.0)) * (1.0 if k == 0 else rng.randf_range(0.55, 0.85)))
			jet_speed = 21.0
		Style.STAR:
			lobes = rng.randi_range(7, 9)
			for k in lobes:
				lobe_dirs.append(_dir(TAU * (k + rng.randf_range(-0.3, 0.3)) / lobes, rng.randf_range(66.0, 78.0)))
			jet_speed = 17.0
		_:
			if style == Style.EARTH:
				lobes += 2
			for k in lobes:
				var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / lobes
				var tilt := deg_to_rad(rng.randf_range(16.0, 46.0))
				lobe_dirs.append(_widen(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))))
	var ahead := GroundMath.flat(incoming)
	if ahead.length_squared() > 0.0001:
		for k in lobe_dirs.size():
			lobe_dirs[k] = (lobe_dirs[k] + ahead.normalized() * FORWARD_BIAS * GroundMath.flat(lobe_dirs[k]).length()).normalized() * lobe_dirs[k].length()
	for dir0 in lobe_dirs:
		var slow := lerpf(1.0, STEEP_SLOW, smoothstep(STEEP, 1.0, dir0.normalized().y))
		var jet := dir0 * jet_speed * scale * slow * rng.randf_range(VARY_JET.x, VARY_JET.y)
		jet.y = minf(jet.y, MAX_CLIMB * scale)
		jet_velocities.append(jet)
	var per_lobe := 0 if volumetric_smoke else roundi(16.0 * root)
	for dir0 in lobe_dirs:
		for i in per_lobe:
			var f := float(i) / maxf(per_lobe - 1, 1)
			var dir := (dir0 + Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.08, 0.08))).normalized()
			# Los rápidos van en la punta del chorro; los lentos quedan en la base.
			var speed := lerpf(3.0, 21.0, pow(f, 0.8)) * scale * rng.randf_range(0.9, 1.1)
			var size := lerpf(1.1, 0.6, f) * root
			jets.add(start + dir * rng.randf_range(0.0, 0.5), dir * speed, rng.randf_range(2.2, 3.6) * scale,
				Vector2(size, size * 2.6), DIRT_COLOR.lerp(Color(0.12, 0.1, 0.08), rng.randf() * 0.6), 0.95, rng)
	# JUG-328: en una salva, cuantos más hay en el aire menos suelta la siguiente (entre tantos no se cuentan).
	var bits := mini(roundi(200.0 * root * clampf(1.0 - EjectaStreaks.all_live / SALVO_BITS, SALVO_SHARE, 1.0)), EjectaStreaks.MAX_STREAKS)
	for i in bits:
		var dir: Vector3
		if i % 2 == 0:
			dir = (lobe_dirs[i % lobes] + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.15, 0.15), rng.randf_range(-0.3, 0.3))).normalized()
		else:
			var yaw := rng.randf() * TAU
			var tilt := deg_to_rad(rng.randf_range(20.0, 80.0))
			dir = _widen(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw)))
		var speed := rng.randf_range(10.0, 34.0) * scale
		streaks.add(start + dir * 0.3, dir * speed, rng.randf_range(2.5, 4.0), rng.randf_range(0.04, 0.12) * scale,
			Color(0.1, 0.085, 0.07, 0.9).lerp(Color(0.25, 0.21, 0.17, 0.85), rng.randf() * 0.5).lerp(Color(MUD_COLOR, 1.0), mud))
	# JUG-129 (D323): esquirlas de la vaina al rojo. Más rápidas y finas que la tierra, en todas las
	# direcciones (algunas casi al ras); brillan unas décimas y se apagan en el aire.
	var sparks := mini(roundi(45.0 * root), EjectaStreaks.MAX_STREAKS - streaks.count())
	for i in sparks:
		var yaw := rng.randf() * TAU
		# Inclinación desde la vertical: de 25° a 88° (la vaina revienta sobre todo hacia los lados).
		var tilt := deg_to_rad(rng.randf_range(25.0, 88.0))
		var dir := _widen(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))).normalized()
		var speed := rng.randf_range(35.0, 70.0) * scale
		streaks.add(start + dir * 0.2 + Vector3.UP * 0.3, dir * speed, rng.randf_range(1.2, 2.0), rng.randf_range(0.02, 0.035) * scale,
			Color(0.12, 0.1, 0.08, 0.7), rng.randf_range(0.25, 0.6))
	# JUG-132: terrones y piedras grandes, lentos y en ángulo alto: caen uno o dos segundos después.
	var big := mini(roundi((3.0 + 6.0 * root) * (1.7 if style == Style.EARTH else 1.0) * (1.0 + 2.5 * mud)), EjectaClods.MAX_CLODS)
	for i in big:
		var yaw := rng.randf() * TAU
		var tilt := deg_to_rad(rng.randf_range(15.0, 50.0))
		var dir := _widen(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))).normalized()
		var size := rng.randf_range(0.12, 0.32) * scale
		if mud > 0.0:
			# Pedazos de barro: muchos chicos y unos pocos grandes, algunos más lejos.
			size = lerpf(0.07, 0.36, pow(rng.randf(), 2.2)) * scale
			dir *= rng.randf_range(0.6, 1.25)
		var shade := rng.randf_range(0.6, 1.0)
		clods.add(start + dir * 0.4 + Vector3.UP * 0.3, dir * rng.randf_range(9.0, 17.0) * scale, size,
			Color(0.24 * shade, 0.19 * shade, 0.14 * shade).lerp(MUD_COLOR * shade, mud), rng)
	# JUG-137: tierra que vuelve a caer alrededor, sin dibujarla: solo los golpes. La mitad sale con los
	# chorros (cae donde caen ellos) y la otra mitad hacia cualquier lado; los lentos caen cerca y antes.
	var falling := mini(roundi((IMPACTS_BASE + IMPACTS_PER_ROOT * root) * (1.5 if style == Style.EARTH else 1.0) * (1.0 + 0.6 * mud)), EjectaImpacts.MAX_IMPACTS)
	var ground_y := start.y - 0.3
	for i in falling:
		var dir: Vector3
		var speed: float
		if i % 2 == 0:
			dir = (lobe_dirs[i % lobes] + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.25, 0.25))).normalized()
			speed = rng.randf_range(4.0, 12.0) * scale
		else:
			var yaw := rng.randf() * TAU
			var tilt := deg_to_rad(rng.randf_range(15.0, 75.0))
			dir = _widen(Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))).normalized()
			speed = rng.randf_range(3.0, 10.0) * scale
		impacts.add(start + dir * 0.3, dir * speed, rng.randf_range(0.07, 0.24) * scale, ground_y)


## JUG-262: esquirlas de un estallido en el aire: al rojo, rápidas, hacia los puntos del suelo donde pegó la metralla
## de la simulación (una de cada pocas: son cientos) y unas cuantas hacia cualquier lado.
const AIRBURST_SPARKS_PER_ROOT: float = 110.0
func _spray_airburst(start: Vector3, root: float, rng: RandomNumberGenerator) -> void:
	var count := mini(roundi(AIRBURST_SPARKS_PER_ROOT * root), EjectaStreaks.MAX_STREAKS - streaks.count())
	for i in count:
		var dir: Vector3
		if not ground_hits.is_empty() and i % 4 != 3:
			var target := ground_hits[rng.randi() % ground_hits.size()]
			dir = (target - start).normalized()
		else:
			dir = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 0.4), rng.randf_range(-1.0, 1.0)).normalized()
		var speed := rng.randf_range(60.0, 120.0)
		streaks.add(start + dir * 0.3, dir * speed, rng.randf_range(0.8, 1.4), rng.randf_range(0.02, 0.04),
			Color(0.12, 0.1, 0.08, 0.7), rng.randf_range(0.3, 0.7))


## JUG-259: elige la forma (Style), el eje de los lóbulos y si lleva columna blanca, con la semilla visual.
func _choose_style(charge: float, root: float, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf() * TAU
	axis = Vector3(cos(yaw), 0.0, sin(yaw))
	var flight := GroundMath.flat(incoming)
	if flight.length_squared() > 0.0001:
		axis = flight.normalized().cross(Vector3.UP).normalized().rotated(Vector3.UP, rng.randf_range(-AXIS_JITTER_RAD, AXIS_JITTER_RAD))
	forward = flight.normalized() if flight.length_squared() > 0.0001 else axis.cross(Vector3.UP).normalized()
	if forced_style >= 0:
		style = forced_style as Style
	elif charge < SMALL_STYLE_KG:
		style = Style.FAN
	else:
		var weights := STYLE_WEIGHTS if charge >= STYLE_MIN_KG else SMALL_STYLE_WEIGHTS
		var total := 0.0
		for i in weights.size():
			total += 0.0 if _recent.has(i) else weights[i]
		var pick := rng.randf() * total
		style = Style.FAN
		for i in weights.size():
			if _recent.has(i) or weights[i] <= 0.0:
				continue
			style = i as Style
			pick -= weights[i]
			if pick <= 0.0:
				break
		_recent.append(style)
		if _recent.size() > NO_REPEAT:
			_recent.pop_front()
	column_m = 0.0
	if charge >= STYLE_MIN_KG and rng.randf() < COLUMN_CHANCE[style]:
		column_m = COLUMN_M_PER_ROOT * root * rng.randf_range(0.8, 1.2) * (1.35 if style == Style.COLUMN else 1.0)


## Lo que el fluido de humo necesita para dibujar la forma (SmokeVolumes.add_blast).
func style_extras() -> Dictionary:
	return {"style": style, "axis": axis, "column_m": column_m, "forward": forward, "soot": soot, "fire": fire, "tone": tone,
		"mushroom": mushroom}


func style_name() -> String:
	return STYLE_NAMES[style]


## Dirección unitaria a `yaw` rad y `tilt` grados de la vertical.
static func _dir(yaw: float, tilt: float) -> Vector3:
	var t := deg_to_rad(tilt)
	return Vector3(sin(t) * cos(yaw), cos(t), sin(t) * sin(yaw))


## JUG-126: abre una dirección de lanzamiento hacia los lados: la parte horizontal se multiplica por
## `spread` (la componente vertical queda igual), así que va más lejos sin subir más. Sin normalizar.
func _widen(dir: Vector3) -> Vector3:
	# Además se inclina un poco: los chorros casi verticales también se abren.
	var flat := Vector3(dir.x, 0.0, dir.z)
	if spread > 1.0 and flat.length_squared() > 0.0001:
		flat = flat.normalized() * (flat.length() + 0.25 * (spread - 1.0)) * spread
	return Vector3(flat.x, dir.y, flat.z)


## Alto respecto del ancho (negativo sobre el suelo), calidez, brillo y resplandor (burst_flash.gdshader).
const FLASH_LOOK := Vector4(1.0, 0.45, 1.0, 1.0)
var _flash_material: ShaderMaterial
var _core_seconds: float = 0.0


## `look_seed`: su variación; no sale del azar de la tierra lanzada, que cambiaría con él.
func _core_mesh(width: float, seconds: float, look_seed: float) -> MeshInstance3D:
	_core_seconds = seconds
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = FLASH_SHADER
	_flash_material.set_shader_parameter("solo", true)
	_flash_material.set_shader_parameter("solo_data", Vector4(0.0, absf(look_seed), width, seconds))
	_flash_material.set_shader_parameter("solo_look", FLASH_LOOK)
	var instance := MeshInstance3D.new()
	instance.mesh = quad
	instance.material_override = _flash_material
	# El sombreador lo agranda y lo gira hacia la cámara.
	instance.custom_aabb = AABB(Vector3.ONE * -width * 1.5, Vector3.ONE * width * 3.0)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.sorting_offset = HeBurstFx.SORT_AHEAD_M
	return instance


func _shake_camera(origin: Vector3, root: float) -> void:
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d() if viewport != null else null
	if camera == null:
		return
	var rig := camera.get_parent() as TacticalCamera
	if rig == null:
		return
	# La sacudida es de la onda en el suelo cerca de lo que se mira (el pivote), no en la cámara alta.
	var distance := maxf(rig.global_position.distance_to(origin), 1.0)
	var strength := SHAKE_PER_ROOT_KG * root * clampf(10.0 / distance, 0.0, 1.5)
	if strength < 0.02:
		return
	rig.add_shake(strength, distance / SOUND_SPEED)


func _process(delta: float) -> void:
	_age += delta
	if burst != null:
		burst.step(delta)
	var t := clampf(_age / FLASH_SECONDS, 0.0, 1.0)
	if flash != null:
		flash.light_energy = _flash_energy * DayCycle.eye * (1.0 - t) * (1.0 - t)
		flash.visible = t < 1.0
	if fire_light != null:
		var ft := clampf(_age / _fire_seconds, 0.0, 1.0)
		if _fire_climb > 0.0:
			fire_light.global_position.y = _fire_from + _fire_climb * ft
		# Titila un poco mientras se apaga.
		fire_light.light_energy = _fire_energy * DayCycle.eye * (1.0 - ft) * (0.8 + 0.2 * sin(_age * 70.0))
		fire_light.visible = ft < 1.0
		if ft >= 1.0:
			_release_shadow()
		_glow(t, ft)
	if core != null:
		core.visible = _age < _core_seconds
		_flash_material.set_shader_parameter("now", _age)
	if t >= 1.0 and _age >= _fire_seconds and jets.count() == 0 and streaks.count() == 0 \
			and clods.count() == 0 and impacts.count() == 0:
		queue_free()


## Capas que dan sombra con una luz nueva.
static func shadow_casters() -> int:
	return 0xFFFFFFFF if DayCycle.eye >= NIGHT_EYE and _shadowed_lights == 0 else 0xFFFFFFFF & ~TreeModels.LAYER


func _release_shadow() -> void:
	if _holds_shadow:
		_holds_shadow = false
		_shadowed_lights -= 1


func _exit_tree() -> void:
	_release_shadow()
	FireGlow.remove(get_instance_id())


func _glow(t: float, ft: float) -> void:
	if ft >= 1.0:
		FireGlow.remove(get_instance_id())
		return
	var half := GLOW_HALF_M * _root_kg
	var near := 6.0 * _root_kg + 5.0
	var burning := GLOW_FIRE * (1.0 - ft) * (0.85 + 0.15 * sin(_age * 47.0))
	var fires: Array = [[fire_light.global_position, near, burning, half]]
	if t < 1.0:
		fires.append([flash.global_position, near * 1.3, GLOW_FLASH * (1.0 - t) * (1.0 - t), half * 1.4])
	if _fire_climb > 0.0:
		# El hongo arde también más abajo, en el pie.
		fires.append([fire_light.global_position.lerp(start_point, 0.6), near, burning * 0.6, half * 0.8])
	FireGlow.put(get_instance_id(), fires)

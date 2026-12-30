class_name SmokeFluid
extends Node3D

## JUG-123 (D317): un volumen de humo y polvo simulado como fluido en una rejilla 3D en la GPU
## (smoke_fluid.glsl) y dibujado por rayos a través del volumen (smoke_volume.gdshader).
## - Rejilla de DIMS celdas de CELL_M m (48 × 28 × 48 m), con la esquina alineada a los trozos de
##   SolidField (4 m) para copiar lo sólido tal cual: paredes, suelo, tejados y escombro quieto.
## - Paso fijo de STEP_SECONDS con el tiempo del juego (la cámara lenta lo frena).
## - Sin GPU (modo sin ventana de las pruebas) no hace nada: `available()` es falso.
## Solo presentación por ahora; el paso 5 de D314 leerá la densidad para tapar la vista.

const COMPUTE: RDShaderFile = preload("res://game/effects/smoke_fluid.glsl")
const RENDER: Shader = preload("res://game/effects/smoke_volume.gdshader")
## Rejilla de siempre: 96×88×96 celdas de 0,5 m (48 × 44 × 48 m). JUG-243: 56 → 88 de alto (28 → 44 m): la columna de
## humo de la explosión y del incendio chocaba con el techo del volumen a ~24 m y se aplastaba.
const NORMAL_DIMS: Vector3i = Vector3i(96, 88, 96)
const NORMAL_CELL_M: float = 0.5
## JUG-136 (D330): rejilla fina, el mismo volumen en celdas de 0,375 m (128×72×128, 2,3 veces más
## celdas): más detalle en los chorros y los bordes; ~3 veces la simulación en GPU y ~95 MB por volumen.
## JUG-243: 72 → 116 de alto (27 → 43,5 m), como la de siempre.
const FINE_DIMS: Vector3i = Vector3i(128, 116, 128)
const FINE_CELL_M: float = 0.375
## Rejilla en uso. Solo cambia con SmokeVolumes.set_fine_grid (rehace los volúmenes).
static var DIMS: Vector3i = NORMAL_DIMS
static var CELL_M: float = NORMAL_CELL_M
const GROUP: int = 4
const STEP_SECONDS: float = 1.0 / 30.0
const MAX_STEPS_PER_FRAME: int = 2
## JUG-288 (D550): vueltas de presión (cada una, dos medias pasadas: rojo y negro) y cuánto se pasan de largo (SOR); la
## última, sin pasarse, para no dejar rayado.
static var pressure_sweeps: int = 6
static var pressure_relax: float = 1.6
## Debajo de la explosión que queda dentro del volumen (m).
const BELOW_M: float = 4.0

## Física del humo (ver smoke_fluid.glsl).
const BUOYANCY: float = 14.0
const SMOKE_WEIGHT: float = 0.03
const DUST_WEIGHT: float = 3.0
const WIND_DRAG: float = 0.12
## JUG-218: con botes de humo el aire del volumen sigue antes al viento que gira (1/s); con 0,12 el aire de
## adentro quedaba con el viento viejo y frenaba la pluma.
const PLUME_WIND_DRAG: float = 0.5
## JUG-218: y las ráfagas del aire libre son más flojas (parte de TURBULENCE): plenas, el aire de alrededor
## giraba en remolinos de varios m/s que paraban la pluma o la empujaban contra el viento; la curva de la
## pluma la da el viento que gira (SmokeWind).
const PLUME_TURBULENCE: float = 0.3
const VORTICITY: float = 2.2
const TURBULENCE: float = 0.9
const COOL_SECONDS: float = 1.8
const SMOKE_LIFE: float = 45.0
const DUST_FALL: float = 1.4
const DUST_LIFE: float = 14.0
## JUG-127 (D321): lo grueso que queda después de la explosión se diluye más deprisa; lo fino, igual que
## antes. Ritmo extra (1/s) donde la densidad pasa DENSE_FROM (pleno en DENSE_FULL), que entra entre
## DENSE_START y DENSE_RAMP segundos después de la última explosión (la explosión en sí no cambia).
const DENSE_RATE: float = 0.22
const DENSE_FROM: float = 0.15
const DENSE_FULL: float = 0.6
const DENSE_START: float = 2.5
const DENSE_RAMP: float = 6.0
## Vida del volumen sin explosiones nuevas (s): después se apaga y se puede volver a usar.
const LIFE_SECONDS: float = 60.0
## JUG-326 (D640): cada explosión alarga la nube según su carga: una de 25 mm no se ve desde los 15 s y la de 155 sí hasta
## los 40, y todas ocupaban su volumen un minuto. Los botes y los fuegos siguen con LIFE_SECONDS. Se desvanece al final.
const SMALL_LIFE_SECONDS: float = 20.0
const FADE_OUT_SECONDS: float = 5.0
## JUG-331: lo que queda de una explosión se va antes y más de a poco: 12 s la de 25 mm, 26 la de 155 mm (antes 20 y 60).
const BLAST_SMALL_LIFE_SECONDS: float = 12.0
const BLAST_LIFE_SECONDS: float = 26.0
const BLAST_FADE_SECONDS: float = 9.0
var _fade_out: float = FADE_OUT_SECONDS
## JUG-326: sin nada nuevo adentro (ni humo, ni fuego, ni cuerpos moviéndose) durante CALM_AFTER_SECONDS, la nube se calcula
## con pasos el doble de largos: va a la misma velocidad y cuesta la mitad.
const CALM_AFTER_SECONDS: float = 4.0
const CALM_STEP_SECONDS: float = 1.0 / 15.0
const CALM_BODY_SPEED: float = 0.3
## JUG-326: después de la última llama (calor por encima de 1) su resplandor se sigue calculando este tiempo.
const HEAT_SECONDS: float = 5.0

enum Mode { SOLID, INJECT, ADVECT_VEL, CURL, VORTICITY, DIVERGENCE, PRESSURE, PROJECT, ADVECT_SCA, CLEAR, LIGHT, INJECT_BATCH, BODY, BODY_PUSH }

var solids: SolidField
## JUG-139: viento de siempre (SmokeService lo usa para correr lo que tapa la vista).
## JUG-218: es el viento medio; SmokeWind lo gira y lo escala con el tiempo (el mismo para todos los
## volúmenes y para SmokeService). `vary_wind` false: fijo (medidas).
const DEFAULT_WIND: Vector3 = Vector3(0.9, 0.0, 0.35)
var wind: Vector3 = DEFAULT_WIND
var vary_wind: bool = true
## JUG-232: viento fijo de este volumen (m/s) en lugar del de SmokeWind (herramientas y capturas: 0 y 8 m/s). Solo
## dibujo: SmokeService no lo lee. Vector3.INF: sin fijar.
var wind_override: Vector3 = Vector3.INF
## Esquina mínima del volumen (mundo).
var corner: Vector3 = Vector3.ZERO
var active: bool = false
var age: float = 0.0
## JUG-326: cuándo se apaga (se compara con `age`), tiempo desde lo último que entró, si la mueven, calor que queda, duración
## del paso siguiente y cuánto se dibuja (baja a 0 al final).
var life: float = LIFE_SECONDS
var quiet: float = 0.0
var step_seconds: float = STEP_SECONDS
var _stirred: bool = false
var _heat_left: float = 0.0
var _fade: float = 1.0
## Medidas: pasos dados y cuánto tardó en la CPU armar lo sólido la última vez (µs).
var steps: int = 0
## Medidas (herramientas): marcas de tiempo de GPU alrededor de la simulación.
static var profile_gpu: bool = false
var solid_upload_usec: int = 0
var solid_upload_max_usec: int = 0

var _rd: RenderingDevice
var _shader: RID
var _pipeline: RID
var _uniform_set: RID
var _vel: Array[RID] = []
var _sca: Array[RID] = []
var _prs: Array[RID] = []
var _curl: RID
var _div: RID
var _solid: RID
var _light: RID
## JUG-128: inyecciones de un paso, en lote (MAX_INJECTS de INJECT_FLOATS números; JUG-136: el último
## vec4, el color del polvo).
var _inject_buffer: RID
const MAX_INJECTS: int = 2048
const INJECT_FLOATS: int = 16
## JUG-136 (D330): color del polvo de tierra si no se sabe el suelo (el de antes).
const DEFAULT_DUST := Color(0.34, 0.28, 0.2)
## JUG-136: color premultiplicado del polvo (rgb × polvo, a = polvo), ida y vuelta como los escalares.
var _tint: Array[RID] = []
var _tint_textures: Array[Texture3DRD] = []
## Color del polvo de las inyecciones que vienen.
var _dust_color: Color = DEFAULT_DUST
## JUG-138: parte blanca del humo claro de las inyecciones que vienen (granada de humo: 1).
var _white: float = 0.0
## JUG-138 (D332): botes de humo encendidos: x, y, z, segundos que quedan, edad, rumbo del chorro (rad).
var _sources: Array[PackedFloat32Array] = []
## Granada de humo: chorro blanco que sale del bote tirado en el suelo, fuerte al principio y después
## parejo; el rumbo se mueve un poco (el bote rueda y el chorro se tuerce). Apenas tibio: se arrastra por
## el suelo con el viento y sube despacio, como en la foto de referencia (dibujos/explosiones/granada-humo).
## JUG-218: «sale con fuerza» (dibujos/humo.png): el chorro sale rápido a ras del suelo, viento abajo, y en
## pocos metros lo frena el aire y lo toma el viento.
const SOURCE_SMOKE: float = 0.55
const SOURCE_GUSH_SECONDS: float = 2.5
const SOURCE_GUSH: float = 1.6
const SOURCE_SPEED: float = 1.8
const SOURCE_HEAT: float = 0.0
const SOURCE_RADIUS_M: float = 0.9
const SOURCE_WOBBLE: float = 0.06
## JUG-222: onda de la boca del cañón: radio (m), rapidez hacia afuera y del chorro hacia adelante (m/s).
const MUZZLE_RADIUS_M: float = 2.0
const MUZZLE_OUT_SPEED: float = 12.0
## JUG-224: 18 (antes 32): con el humo de los gases propios, a 32 m/s el chorro se lo llevaba a 15–20 m en medio
## segundo y lo deshacía (en las fotos queda delante, a 5–10 m).
const MUZZLE_JET_SPEED: float = 18.0
## Centros del chorro (m por delante de la boca).
const MUZZLE_JET_STEPS: Array[float] = [1.5, 3.5, 6.0, 9.0]
## JUG-224: humo de los gases de la boca (add_muzzle_smoke): cantidad por bocanada, temperatura (apenas tibio:
## flota), bocanadas del chorro de adelante (m desde la boca) y su rapidez de salida, rapidez de las ramas de la
## cruz, y polvo del suelo si la boca está a menos de MUZZLE_DUST_HEIGHT_M.
## JUG-245: 0,9 → 0,12 (el usuario: el disparo largaba demasiado humo; en el video es un velo fino). JUG-246: 0,06,
## más fino y más chico (bocanadas más angostas, chorro de 4,4 m). JUG-247: 0,13 (con 0,06 casi no se veía) y chorros a
## los costados por el freno de boca (MUZZLE_BRAKE_SMOKE).
const MUZZLE_SMOKE: float = 0.085
## JUG-247: humo que sale por las ventanas del freno de boca hacia los dos lados (en el plano horizontal del caño):
## cuánto (× MUZZLE_SMOKE), rapidez (m/s) y hasta dónde llega (m).
## JUG-248: más humo a los costados (1,3 → 2,4, hasta 2,9 m).
const MUZZLE_BRAKE_SMOKE: float = 2.0
const MUZZLE_BRAKE_SPEED: float = 10.0
const MUZZLE_BRAKE_REACH: Array[float] = [0.35, 0.8, 1.4, 2.1, 2.9]
const MUZZLE_SMOKE_HEAT: float = 0.0
const MUZZLE_SMOKE_JET: Array[float] = [0.3, 0.7, 1.2, 1.8, 2.5, 3.4, 4.4]
const MUZZLE_SMOKE_JET_SPEED: float = 10.0
const MUZZLE_SMOKE_CROSS_SPEED: float = 7.0
const MUZZLE_DUST_HEIGHT_M: float = 3.5
const MUZZLE_DUST: float = 1.5
## JUG-245: bocanadas de polvo de boca, ya repartidas (aparece de golpe).
const MUZZLE_DUST_PUFFS: int = 22
## JUG-248: calor del polvo de boca (sube despacio).
const MUZZLE_DUST_HEAT: float = 0.95
## JUG-249: polvo de la falda baja del primer instante (parte de MUZZLE_DUST).
const MUZZLE_DUST_SKIRT: float = 0.3
## JUG-249: el polvo que levantan las corrientes: de cuándo a cuándo (s después del disparo) y cuánto por segundo
## (parte del polvo de cada corriente).
const MUZZLE_DUST_LIFT_FROM: float = 0.35
const MUZZLE_DUST_LIFT_TO: float = 1.9
## JUG-248: corriente que sube después del disparo donde se levantó el polvo: velocidad (m/s; el polvo cae a
## DUST_FALL respecto del aire, así sube a ~0,4 m/s), cuánto dura (s), radio (m) y cuánto sube el punto por segundo.
const MUZZLE_DUST_LIFT_SPEED: float = 1.7
const MUZZLE_DUST_LIFT_SECONDS: float = 3.0
const MUZZLE_DUST_LIFT_RADIUS: float = 1.1
const MUZZLE_DUST_LIFT_RISE: float = 0.4
## Cuando se apaga el último bote, el humo blanco se aclara con este ritmo extra (1/s), que entra en
## WHITE_FADE_RAMP s: la nube se va en unos segundos (SmokeService: FADE_SECONDS) en vez de quedar como
## neblina por todo el volumen.
## JUG-218: más lento: la pluma que queda sigue viajando y se deshace por lo que recorrió (alcance), no toda
## a la vez (antes 0,45).
const WHITE_FADE_RATE: float = 0.06
const WHITE_FADE_RAMP: float = 3.0
## JUG-139 (D333): el viento lleva el humo blanco a esta parte de su velocidad (igual que WHITE_DRIFT
## en smoke_fluid.glsl). SmokeService mueve con ella lo que tapa la vista.
## JUG-218: 1,45 (~1,4 m/s a ras del suelo): la pluma llega a ~40 m mientras humea el bote, como en el dibujo.
## Supuesto de juego: el viento de las explosiones (DEFAULT_WIND) queda flojo para que su columna se vea. Un
## volumen con botes de humo (y hasta WHITE_WIND_HOLD s después del último) sopla entero a esa velocidad: si
## solo se empujaba lo blanco, el aire de alrededor lo frenaba y el humo se apilaba junto al bote.
const WHITE_DRIFT: float = 1.45
const WHITE_WIND_HOLD: float = 45.0
## JUG-140 (D334): hasta dónde llega el humo de granada desde el bote, y desde dónde se difumina (igual que
## WHITE_REACH_M / WHITE_REACH_FADE_M en smoke_fluid.glsl). JUG-218: 44 m, aclarándose por tramos desde 10 m
## (SmokeService.plume_density).
const WHITE_REACH_M: float = 44.0
const WHITE_REACH_FADE_M: float = 10.0
## JUG-218: marca de colocación para un bote (SmokeVolumes la pasa como `shift`; ver `place`) y metros del
## bote al borde de viento arriba.
const PLUME_SHIFT: float = 0.36
const PLUME_BACK_M: float = 7.0
## Botes de este volumen (celdas de la rejilla), para el alcance: van en los últimos REACH_SLOTS lugares
## del búfer de inyecciones; el simulador mide desde el más cercano. Como mucho REACH_SLOTS (los nuevos
## reemplazan a los más viejos).
const REACH_SLOTS: int = 8
var _reach := PackedFloat32Array()
## Cuántos botes lleva el búfer (lo usa _dispatch, en el hilo de dibujo).
var _reach_count_rt: int = 0
## JUG-222: cuerpos que se mueven dentro del volumen (obstáculos sólidos móviles), como mucho MAX_BODIES; van
## en los MAX_BODIES lugares de antes de los botes. Los pone SmokeVolumes en cada cuadro (`clear_bodies` y
## `add_body`); el hilo de dibujo recuerda cuántos había para borrar las marcas cuando se van.
const MAX_BODIES: int = 32
## JUG-223: apartar el humo de las celdas que ocupa un cuerpo en vez de borrarlo (apagarlo solo sirve para
## comparar en las herramientas).
static var push_smoke_aside: bool = true
var _bodies := PackedFloat32Array()
var _body_count_rt: int = 0
## Segundos desde que se apagó el último bote (INF: nunca hubo).
var _since_sources: float = INF
## JUG-220: el volumen tiene humo de fósforo blanco (más blanco, velo fibroso y transparente en el dibujo).
## Uno por volumen: lo pone el primer humo de fósforo y lo quita `place`.
var phosphorus: bool = false
## JUG-128 (D322): fuego dentro de la explosión, como en los dibujos de referencia
## (dibujos/explosiones/explosion-nueva*): el núcleo de la bola y el arranque de cada chorro brillan por
## dentro, envueltos por el polvo y el hollín, y se apagan en décimas de segundo (no derivan como el
## humo). Se guarda en el canal de temperatura por encima de 1 (1 + fuego); la parte de fuego se apaga
## con FIRE_SECONDS. false: la explosión de JUG-127 tal cual.
static var fire_enabled: bool = true
const FIRE_SECONDS: float = 0.35
## Cuánto tiempo (s) de su vuelo un chorro lleva fuego dentro. JUG-313 (el usuario: «el fuego de la artillería debe ser
## más rápido y corto, como un flash»): 0,42 → 0,07, también para los lóbulos de cada forma.
const FIRE_JET_SECONDS: float = 0.07
## JUG-313: el fuego de estas explosiones es más intenso y se apaga en BLAST_FIRE_FADE en vez de FIRE_SECONDS. Vale para
## todo el volumen durante BLAST_FIRE_HOLD (los fuegos de vehículos se vuelven a soltar en cada paso: apenas lo notan).
const BLAST_FIRE_FADE: float = 0.045
const BLAST_FIRE_HOLD: float = 0.4
const BLAST_FIRE_GAIN: float = 1.8
var _blast_fire: float = 0.0
var _blast_fade: float = BLAST_FIRE_FADE
## JUG-315 (D629; dibujos/explosiones/explosion-nueva0…4.jpg; el usuario: «el hongo de fuego mezclado con el humo negro»):
## tras el destello de la artillería y los morteros sube un hongo en llamas que el hollín se come a manchas, y queda la
## columna negra. Segundos que arde, y cuánto tarda en apagarse una celda. `fire_broken`: el volumen dibuja su fuego a
## manchas con hollín en el medio (0: parejo, como los misiles y los vehículos).
const MUSHROOM_SECONDS: float = 1.0
const MUSHROOM_FADE: float = 0.13
## Cuántas veces más tarda su hollín en aclararse a gris.
const MUSHROOM_BLACK: float = 3.0
## Tamaño del hongo según la forma de la explosión (en el orden de ExplosionEffect.Style).
const MUSHROOM_BY_STYLE: PackedFloat32Array = [1.0, 0.85, 1.1, 1.05, 0.85, 0.8, 0.9, 1.2, 0.85, 0.75]
var fire_broken: float = 0.0
var _light_texture: Texture3DRD
## Dirección hacia el sol y extinciones (las del dibujo) para precalcular la luz.
var _sun_dir := Vector3(0.3, 0.8, 0.5).normalized()
const SMOKE_EXTINCTION: float = 1.0
const SOOT_EXTINCTION: float = 1.8
const DUST_EXTINCTION: float = 2.2
var _chunk_buffer: RID
var _parity := Vector3i.ZERO
var _textures: Array[Texture3DRD] = []
var _mesh: MeshInstance3D
## JUG-131 (D325): caja que oscurece lo que hay debajo de la nube (smoke_shadow.gdshader), con degradé.
var _shadow_mesh: MeshInstance3D
var _shadow_material: ShaderMaterial
## false: sin sombra de la nube (medidas).
static var cloud_shadow: bool = true
const SHADOW_SHADER: Shader = preload("res://game/effects/smoke_shadow.gdshader")
var _material: ShaderMaterial
## Inyecciones del próximo paso, seguidas (INJECT_FLOATS números cada una; JUG-135: un solo arreglo).
var _pending := PackedFloat32Array()
## Terrones que sueltan polvo: x, y, z, vx, vy, vz, vida, edad (reloj del chorro), radio (m), edad real,
## color del polvo (r, g, b; JUG-136).
var _emitters: Array[PackedFloat32Array] = []
## JUG-248: corrientes que suben (polvo de boca): x, y del suelo, z, afuera x, afuera z, edad (s; negativa = espera);
## JUG-249: polvo que levanta, color r, g, b.
var _lifts: Array[PackedFloat32Array] = []
## JUG-262: frentes de polvo de la onda en curso (add_shock_front): x, y, z, edad, radio final, radio ya cubierto,
## color r g b, cantidad, radio inicial.
var _fronts: Array[PackedFloat32Array] = []
const EMITTER_GRAVITY: float = 9.8
const EMITTER_DUST: float = 2.6
## JUG-134: los chorros salen JET_WARP veces más rápido y en ~JET_WARP_SECONDS vuelven a su ritmo.
const JET_WARP: float = 3.5
const JET_WARP_SECONDS: float = 0.3
## JUG-137: polvo de los golpes de tierra que cae: por metro de pedazo, y algo más oscuro que el suelo
## (tierra removida, más húmeda).
const IMPACT_DUST_PER_M: float = 6.0
const IMPACT_SHADE: float = 0.4
## JUG-124: trozos de SolidField por copiar al búfer (índices locales), los más cercanos primero; se
## copian unos pocos por cuadro (CHUNK_BUDGET_USEC) en vez de todos de golpe (108 ms con el volumen grande).
var _chunk_queue: Array[Vector3i] = []
var _urgent_chunks: Array[Vector3i] = []
## JUG-178: los mismos trozos, para saber en O(1) si ya están (con Array.has, una zona grande costaba ms).
var _urgent_set: Dictionary = {}
var _buffer_clear_pending: bool = false
const CHUNK_BUDGET_USEC: int = 1800
const CHUNK_BYTES: int = SolidField.CHUNK * SolidField.CHUNK * SolidField.CHUNK
var _clear_pending: bool = false
## JUG-224: volumen recién colocado que todavía no dio su primer paso (no se dibuja).
var _reveal_pending: bool = false
## JUG-218: al vaciar, el aire empieza moviéndose con el viento (volumen para un bote de humo): con el aire
## quieto (lo de siempre, para las explosiones) la pluma tardaba ~15 s en arrancar y se apilaba junto al bote.
var _clear_with_wind: bool = false
var _accumulator: float = 0.0
## JUG-326: paso que está calculando la placa (hilo de dibujo).
var _step_rt: float = STEP_SECONDS
var _sim_time: float = 0.0
## JUG-261 (video de artillería): el hollín de las explosiones se aclara a humo gris en unos segundos (SOOT_GREY_SECONDS).
## El de los vehículos que se queman no (JUG-244, el usuario: «no cambies el humo negro de los vehículos»): el volumen
## que recibió humo de un vehículo (keep_soot_black) no aclara nada hasta SOOT_HOLD_SECONDS después del último.
const SOOT_GREY_SECONDS: float = 14.0
const SOOT_HOLD_SECONDS: float = SMOKE_LIFE * 1.3
var _vehicle_soot_at: float = -INF
## Las herramientas lo apagan para comparar.
static var soot_greying: bool = true
## Trozos de SolidField que cubren el volumen (JUG-136: redondeado hacia arriba, sirve con cualquier CELL_M).
var _chunk_counts := Vector3i((Vector3(DIMS) * CELL_M / SolidField.CHUNK_M - Vector3.ONE * 0.001).ceil())


static var _noise_texture: NoiseTexture3D


## JUG-125: ruido de valores 64³ que se repite, compartido por todos los volúmenes (se genera una vez,
## en hilos de Godot).
static func _shared_noise() -> NoiseTexture3D:
	if _noise_texture == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_VALUE
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.frequency = 1.0 / 8.0
		noise.seed = 1234
		_noise_texture = NoiseTexture3D.new()
		_noise_texture.width = 64
		_noise_texture.height = 64
		_noise_texture.depth = 64
		_noise_texture.seamless = true
		_noise_texture.noise = noise
	return _noise_texture


## JUG-227: el ruido 3D compartido (también lo usan las llamas y el quemado de VehicleDamageEffects).
static func shared_noise() -> NoiseTexture3D:
	return _shared_noise()


static var _warp_texture: ImageTexture3D


## JUG-326: tres ruidos como el compartido en un solo color (r, g, b): la deformación del humo lee una vez en vez de tres.
static func _shared_warp() -> ImageTexture3D:
	if _warp_texture != null:
		return _warp_texture
	const SIDE: int = 64
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_VALUE
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.frequency = 1.0 / 8.0
	noise.seed = 1234
	var slices: Array[PackedByteArray] = []
	for image in noise.get_seamless_image_3d(SIDE, SIDE, SIDE):
		slices.append(image.get_data())
	var packed: Array[Image] = []
	for z in SIDE:
		# Los otros dos, el mismo ruido corrido varias celdas del retículo.
		var a := slices[z]
		var b := slices[(z + 21) % SIDE]
		var d := slices[(z + 43) % SIDE]
		var rgb := PackedByteArray()
		rgb.resize(SIDE * SIDE * 3)
		for i in SIDE * SIDE:
			rgb[i * 3] = a[i]
			rgb[i * 3 + 1] = b[i]
			rgb[i * 3 + 2] = d[i]
		packed.append(Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGB8, rgb))
	_warp_texture = ImageTexture3D.new()
	_warp_texture.create(Image.FORMAT_RGB8, SIDE, SIDE, SIDE, false, packed)
	return _warp_texture


static func available() -> bool:
	return RenderingServer.get_rendering_device() != null


## JUG-136: elige la rejilla fina o la de siempre (solo sin volúmenes creados).
static func use_fine_grid(on: bool) -> void:
	DIMS = FINE_DIMS if on else NORMAL_DIMS
	CELL_M = FINE_CELL_M if on else NORMAL_CELL_M


static func fine_grid() -> bool:
	return DIMS == FINE_DIMS


static func size_m() -> Vector3:
	return Vector3(DIMS) * CELL_M


func _ready() -> void:
	top_level = true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	_create_resources()
	_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size_m()
	_mesh.mesh = box
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = RENDER
	_material.set_shader_parameter("volume_size", size_m())
	_material.set_shader_parameter("noise_tex", _shared_noise())
	_material.set_shader_parameter("warp_tex", _shared_warp())
	_material.set_shader_parameter("light", _light_texture)
	_mesh.material_override = _material
	_mesh.visible = false
	add_child(_mesh)
	_shadow_material = ShaderMaterial.new()
	_shadow_material.shader = SHADOW_SHADER
	_shadow_material.set_shader_parameter("volume_size", size_m())
	_shadow_material.set_shader_parameter("light", _light_texture)
	# Antes que el humo (los transparentes se dibujan por prioridad): oscurece el suelo, no la nube.
	_shadow_material.render_priority = -1
	_shadow_mesh = MeshInstance3D.new()
	var shadow_box := BoxMesh.new()
	# Más ancha que el volumen: con el sol bajo, la sombra cae fuera de la caja de la nube.
	shadow_box.size = size_m() + Vector3(size_m().y * 2.0, 0.0, size_m().y * 2.0)
	_shadow_mesh.mesh = shadow_box
	_shadow_mesh.material_override = _shadow_material
	_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_mesh.visible = false
	add_child(_shadow_mesh)
	if solids != null:
		solids.changed.connect(_on_solids_changed)


func _exit_tree() -> void:
	if _rd == null:
		return
	for t in _textures:
		t.texture_rd_rid = RID()
	for t in _tint_textures:
		t.texture_rd_rid = RID()
	if _light_texture != null:
		_light_texture.texture_rd_rid = RID()
	var rids: Array[RID] = [_uniform_set, _pipeline, _shader, _curl, _div, _solid, _light, _chunk_buffer, _inject_buffer]
	rids.append_array(_vel)
	rids.append_array(_sca)
	rids.append_array(_prs)
	rids.append_array(_tint)
	for rid in rids:
		if rid.is_valid():
			_rd.free_rid(rid)


## Pone el volumen alrededor de `center` (vacío) y lo activa. `shift`: parte del volumen que se corre
## viento abajo. JUG-218: con PLUME_SHIFT (un bote de humo en `center`), el bote queda a PLUME_BACK_M del
## borde de viento arriba en el eje del viento que más pesa y corrido en el otro en proporción: la pluma de
## ~40 m cabe aunque el viento gire ±25° (en una caja cuadrada, lo que más cabe es en diagonal).
func place(center: Vector3, shift: float = 0.18) -> void:
	var size := size_m()
	var chunk_m := SolidField.CHUNK_M
	# Corrido a favor del viento: la nube viaja hacia allá y tiene más sitio antes del borde.
	var flat_wind := Vector3(DEFAULT_WIND.x, 0.0, DEFAULT_WIND.z)
	if shift == PLUME_SHIFT and flat_wind.length() > 0.01:
		var lead := flat_wind / maxf(absf(flat_wind.x), absf(flat_wind.z))
		var local := size * 0.5 - (size * 0.5 - Vector3.ONE * PLUME_BACK_M) * lead
		corner = Vector3(roundf((center.x - local.x) / chunk_m) * chunk_m,
			floorf((center.y - BELOW_M) / chunk_m) * chunk_m,
			roundf((center.z - local.z) / chunk_m) * chunk_m)
	else:
		if flat_wind.length() > 0.01:
			center += flat_wind.normalized() * size.x * shift
		corner = Vector3(floorf((center.x - size.x * 0.5) / chunk_m) * chunk_m,
			floorf((center.y - BELOW_M) / chunk_m) * chunk_m,
			floorf((center.z - size.z * 0.5) / chunk_m) * chunk_m)
	global_transform = Transform3D(Basis.IDENTITY, corner + size * 0.5)
	# JUG-218: un volumen para un bote ya sopla como con botes (el aire empieza con ese viento).
	_since_sources = 0.0 if shift == PLUME_SHIFT else INF
	phosphorus = false
	fire_broken = 0.0
	_update_wind()
	active = true
	age = 0.0
	life = BLAST_SMALL_LIFE_SECONDS
	_fade_out = FADE_OUT_SECONDS
	quiet = 0.0
	step_seconds = STEP_SECONDS
	_accumulator = 0.0
	_heat_left = 0.0
	_fade = 1.0
	_pending.clear()
	_emitters.clear()
	_lifts.clear()
	_fronts.clear()
	_returns.clear()
	_sources.clear()
	_reach.clear()
	_vehicle_soot_at = -INF
	_clear_pending = true
	_clear_with_wind = shift == PLUME_SHIFT
	_buffer_clear_pending = true
	_queue_all_chunks(center)
	# JUG-224: se muestra recién con el primer paso (el que lo vacía y calcula la luz). Antes se veía en el acto
	# con la luz de antes (o sin calcular): un cuadro o dos con el suelo oscurecido en toda la caja del volumen
	# (sombra de transmitancia 0) o con el humo viejo de un volumen reciclado.
	_reveal_pending = true
	if _mesh != null:
		_mesh.visible = false
		_shadow_mesh.visible = false


## JUG-327: tiempo que lleva calculado (s); contra el real dice si el humo va en cámara lenta.
func simulated_seconds() -> float:
	return _sim_time


## JUG-326: segundos que le quedan.
func left() -> float:
	return life - age


## JUG-326: la nube vuelve a empezar y dura al menos `seconds` más.
func _renew(seconds: float, fade_out: float = FADE_OUT_SECONDS) -> void:
	if seconds > left():
		_fade_out = fade_out
	life = maxf(seconds, left())
	age = 0.0


## JUG-326: cuánto dura la nube de una carga (kg): 25 mm, 12 s; granada, 14; 82 mm, 18; 155 mm, 26.
static func life_for(charge_kg: float) -> float:
	var root := pow(maxf(charge_kg, 0.03), 1.0 / 3.0)
	return clampf(remap(root, 0.3, 1.9, BLAST_SMALL_LIFE_SECONDS, BLAST_LIFE_SECONDS), BLAST_SMALL_LIFE_SECONDS, BLAST_LIFE_SECONDS)


func deactivate() -> void:
	active = false
	_sources.clear()
	_reach.clear()
	if _mesh != null:
		_mesh.visible = false
		_shadow_mesh.visible = false


## JUG-140 (D334): el margen es solo a los lados (y arriba): abajo el volumen tiene BELOW_M, menos que el
## margen de SmokeVolumes, y con el margen también abajo ningún punto del suelo cabía en un volumen activo
## (cada granada o explosión cercana abría otro volumen).
func contains(point: Vector3, margin: float) -> bool:
	var size := size_m()
	var local := point - corner
	var below := minf(margin, BELOW_M * 0.5)
	return local.x >= margin and local.x <= size.x - margin and local.z >= margin and local.z <= size.z - margin 		and local.y >= below and local.y <= size.y - margin


## Explosión de `charge_kg` en `at`: bola de gas caliente que se abre, chorros de tierra en las
## direcciones dadas (velocidad en m/s) y polvo que levanta al ras del suelo.
## `spread` (JUG-126): más ancha que alta. Bocanadas extra de la bola alrededor y al ras, que salen hacia
## los lados, y un anillo de polvo más grande y rápido. La subida del centro no cambia.
## `dust_color` (JUG-136): color del polvo, el del suelo donde cae.
func add_blast(at: Vector3, charge_kg: float, jets: Array[Vector3], spread: float = 1.0,
		dust_color: Color = DEFAULT_DUST, extras: Dictionary = {}) -> void:
	# JUG-259: suelo blando removido (EARTH): toda la tierra más oscura.
	if int(extras.get("style", STYLE_FAN)) == STYLE_EARTH:
		dust_color = Color(dust_color.r * EARTH_SHADE, dust_color.g * EARTH_SHADE, dust_color.b * EARTH_SHADE)
	# JUG-282: tono, hollín y fuego propios de cada explosión.
	var tone: float = extras.get("tone", 1.0)
	var soot: float = extras.get("soot", 1.0)
	var fire: float = extras.get("fire", 1.0)
	dust_color = Color(dust_color.r * tone, dust_color.g * tone, dust_color.b * tone)
	_dust_color = dust_color
	var root := pow(maxf(charge_kg, 0.05), 1.0 / 3.0)
	_renew(life_for(charge_kg), BLAST_FADE_SECONDS)
	var radius := clampf(1.3 * root, 0.8, 3.5)
	# Explosión en tierra: más tierra que humo.
	_inject(at, radius, 0.8, 1.0, 22.0 * sqrt(root), 3.0, Vector3.ZERO, 2.2)
	if spread > 1.0:
		var side := roundi(4.0 + 4.0 * (spread - 1.0))
		for k in side:
			var yaw := TAU * (k + 0.5) / side + hash(at) % 7 * 0.1
			var out := Vector3(cos(yaw), 0.0, sin(yaw))
			_inject(at + out * radius * (0.8 + spread * 0.6) + Vector3.UP * 0.6, radius * 0.75, 0.6, 0.6, -1.0, 2.4,
				out * 14.0 * sqrt(root) * spread + Vector3.UP * 2.0, 1.4)
	# Núcleo de hollín más concentrado (gases de la carga, gris oscuro casi negro).
	_inject(at + Vector3.UP * 0.5, radius * 0.6, 0.0, 1.0, 8.0, 0.0, Vector3.ZERO, 2.5 * soot)
	if fire_enabled:
		# Fuego en el corazón de la bola (más chico que el polvo que lo envuelve).
		_blast_fire = BLAST_FIRE_HOLD
		_blast_fade = BLAST_FIRE_FADE
		_inject(at + Vector3.UP * 0.4, radius * 0.9 * sqrt(spread), 0.0, 1.0 + (2.0 * fire - 1.0) * BLAST_FIRE_GAIN, 22.0 * sqrt(root), 0.0, Vector3.ZERO, 0.4)
	# Chorros: terrones que vuelan (con gravedad, chocan con lo sólido) y van soltando polvo detrás. Una
	# mancha pequeña lanzada en la rejilla se diluye enseguida; una estela se ve como en las fotos.
	var jrng := RandomNumberGenerator.new()
	jrng.seed = hash(at) + 3
	for v in jets:
		var dir0 := v.normalized()
		for k in 5:
			var f := float(k) / 4.0
			# JUG-283: los empinados se abren más (si no, suben en fila y parecen un tubo).
			var open := lerpf(0.16, 0.34, smoothstep(0.75, 1.0, dir0.y))
			var dir := (dir0 + Vector3(jrng.randf_range(-open, open), jrng.randf_range(-0.08, 0.08), jrng.randf_range(-open, open))).normalized()
			var speed := v.length() * lerpf(0.3, 0.75, f) * jrng.randf_range(0.85, 1.15)
			_emitters.append(PackedFloat32Array([at.x, at.y, at.z, dir.x * speed, dir.y * speed, dir.z * speed,
				lerpf(0.8, 1.4, f), 0.0, lerpf(0.75, 0.5, f) * sqrt(root) * jrng.randf_range(0.8, 1.2), 0.0,
				dust_color.r, dust_color.g, dust_color.b, 0.0]))
	# Polvo al ras: un anillo irregular (con pocas manchas parejas se veía una flor).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	# JUG-262 (el usuario: «agranda el polvo que levanta la onda expansiva»): de mortero para arriba, el frente de polvo
	# corre a ras del suelo hasta SHOCK_FRONT_M_PER_ROOT × raíz cúbica de la carga.
	# JUG-263: y reemplaza la falda rápida (24–36 m/s) y el anillo: en un fluido incompresible un chorro rápido a ras del
	# suelo se enrolla hacia arriba y atrás (vuelve sobre la explosión) y levantaba el polvo; el frente avanza por dónde
	# se suelta el polvo, sin empujar el aire.
	if root >= SHOCK_FRONT_MIN_ROOT:
		add_shock_front(at, SHOCK_FRONT_M_PER_ROOT * root * sqrt(spread), 1.0, dust_color, radius * 0.8)
		add_return_flow(at, SHOCK_FRONT_M_PER_ROOT * root * sqrt(spread), root)
		if not extras.is_empty():
			_add_blast_style(at, root, radius, dust_color, extras)
		return
	_add_base_surge(at, root, radius, spread)
	var ring := roundi(16.0 * spread)
	for k in ring:
		var yaw := TAU * (k + rng.randf_range(-0.4, 0.4)) / ring
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		_inject(at + out * radius * rng.randf_range(0.9, 1.6) * spread + Vector3.UP * 0.3, 0.7 * sqrt(root) * sqrt(spread),
			0.2, 0.05, -1.0, rng.randf_range(0.8, 1.8), out * rng.randf_range(6.0, 12.0) * sqrt(root) * spread + Vector3.UP * 0.8)
	if not extras.is_empty():
		_add_blast_style(at, root, radius, dust_color, extras)


## JUG-287: explosión de misil: bola de fuego grande que se apaga en humo oscuro (hollín, casi sin tierra). Con
## `passes_through` (un árbol no lo frena) parte del fuego y del humo sigue de largo en la dirección del misil.
const MISSILE_SOOT: float = 3.2
func add_missile_blast(at: Vector3, charge_kg: float, incoming: Vector3, passes_through: bool, dust_color: Color) -> void:
	_renew(life_for(charge_kg), BLAST_FADE_SECONDS)
	_blast_fire = 0.0
	_dust_color = dust_color
	var root := pow(maxf(charge_kg, 0.05), 1.0 / 3.0)
	var r2 := sqrt(root)
	var radius := clampf(1.15 * root, 0.8, 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 287
	var ahead := incoming.normalized() if incoming.length_squared() > 0.01 else Vector3.UP
	_inject(at, radius, 0.05, 1.4, 20.0 * r2, 0.2, Vector3.ZERO, MISSILE_SOOT)
	if fire_enabled:
		_inject(at + Vector3.UP * 0.2, radius * 1.05, 0.0, 3.2, 14.0 * r2, 0.0, ahead * (5.0 if passes_through else 0.0), 0.3)
	# Bocanadas en llamas para todos lados, que dejan humo negro.
	for k in 7:
		var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / 7.0
		var v := (Vector3(cos(yaw), rng.randf_range(0.25, 1.1), sin(yaw))).normalized() * rng.randf_range(5.0, 10.0) * r2
		_add_plume(at, v, rng.randf_range(0.8, 1.3), radius * rng.randf_range(0.45, 0.65), dust_color,
			0.02, 0.03, 2.2, 2.8, 2.4, 0.6, 1.0, 1.6, 0.05)
	if passes_through:
		for k in 5:
			var v := (ahead * 2.6 + Vector3(rng.randfn(), rng.randfn() * 0.7 + 0.2, rng.randfn()) * 0.45).normalized() * rng.randf_range(16.0, 30.0) * r2
			_add_plume(at + ahead * 0.6, v, rng.randf_range(0.7, 1.2), radius * rng.randf_range(0.35, 0.55), dust_color,
				0.02, 0.03, 1.8, 2.4, 2.6, 0.5, 1.2, 2.2, 0.15)


## JUG-259 (video de artillería en cámara lenta): lo propio de cada forma de ExplosionEffect.Style.
## Lóbulos: terrones rápidos que van largando hollín negro (con fuego dentro las primeras décimas) y se frenan; el
## hollín queda y hierve. Columna: un chorro que sube derecho largando polvo claro (crema) y humo, con fuego al salir;
## en COLUMN termina en una nube oscura. Falda: la onda de polvo claro, ancha y baja (add_ground_shock).
const STYLE_FAN: int = 0
const STYLE_BUTTERFLY: int = 1
const STYLE_COLUMN: int = 2
const STYLE_SOOT: int = 3
const STYLE_EARTH: int = 4
## JUG-282.
const STYLE_CROWN: int = 5
const STYLE_OBLIQUE: int = 6
const STYLE_FIREBALL: int = 7
const STYLE_GEYSERS: int = 8
const STYLE_STAR: int = 9
## Color de la columna y de la falda clara (polvo fino y seco, casi blanco en el video).
const PALE_LIGHTEN: float = 0.12
const EARTH_SHADE: float = 0.5
func _add_blast_style(at: Vector3, root: float, radius: float, dust_color: Color, extras: Dictionary) -> void:
	var style: int = extras.get("style", STYLE_FAN)
	var axis: Vector3 = extras.get("axis", Vector3.RIGHT)
	var column_m: float = extras.get("column_m", 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 91
	var r2 := sqrt(root)
	var first := _emitters.size()
	# JUG-263 (el usuario: «el polvo es demasiado blanco, es polvo de tierra, tiene que ser marrón»): apenas más claro.
	var pale := dust_color.lightened(PALE_LIGHTEN)
	match style:
		STYLE_BUTTERFLY:
			# Dos lóbulos grandes (uno de cada lado del eje) y uno o dos más chicos abiertos.
			for side: float in [1.0, -1.0]:
				for k in rng.randi_range(2, 3):
					var off := rng.randf_range(-0.5, 0.5) if k > 0 else rng.randf_range(-0.15, 0.15)
					var flat: Vector3 = axis.rotated(Vector3.UP, off) * side
					var climb := rng.randf_range(0.25, 0.55)
					var v: Vector3 = (flat + Vector3.UP * climb).normalized() * rng.randf_range(8.0, 11.0) * r2 * (1.0 if k == 0 else 0.8)
					_add_plume(at + Vector3.UP * 0.5, v, rng.randf_range(0.8, 1.1), radius * (0.8 if k == 0 else 0.55), dust_color,
						0.1, 0.05, 3.2, 2.2, 1.0, 0.45, 1.2, 1.6)
		STYLE_COLUMN:
			# Base negra compacta.
			_inject(at + Vector3.UP * 0.6, radius * 0.8, 0.2, 1.0, 5.0, 0.4, Vector3.UP * 1.5, 3.0)
		STYLE_SOOT:
			# Nube de hollín que hierve: bocanadas lentas hacia arriba y los costados, muy negras.
			for k in 7:
				var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / 7.0
				var flat := Vector3(cos(yaw), 0.0, sin(yaw))
				var v := (flat + Vector3.UP * rng.randf_range(0.3, 0.7)).normalized() * rng.randf_range(5.0, 8.5) * r2
				_add_plume(at + Vector3.UP * 0.5, v, rng.randf_range(0.8, 1.2), radius * 0.7, dust_color,
					0.05, 0.15, 3.0, 2.0, 0.4, 0.4, 1.0, 1.4)
			_inject(at + Vector3.UP * 1.2, radius * 1.2, 0.3, 1.2, 4.0, 0.0, Vector3.UP * 2.0, 3.0)
		STYLE_EARTH:
			# Más tierra oscura y un poco de hollín a los costados.
			_dust_color = dust_color
			_inject(at + Vector3.UP * 0.8, radius * 1.2, 0.1, 0.4, 10.0 * r2, 3.0, Vector3.UP * 3.0, 0.8)
			for side: float in [1.0, -1.0]:
				var v: Vector3 = (axis * side + Vector3.UP * 0.6).normalized() * 9.0 * r2
				_add_plume(at + Vector3.UP * 0.4, v, 0.8, radius * 0.55, dust_color, 0.6, 0.05, 1.8, 1.2, 0.8, 0.35, 0.8, 1.2)
		STYLE_CROWN:
			# El medio se vacía: un golpe de aire hacia afuera y poco hollín abajo.
			_inject(at + Vector3.UP * 1.5, radius * 0.9, 0.0, 0.3, 26.0 * r2, 0.0, Vector3.ZERO, 0.0)
		STYLE_OBLIQUE:
			# Nube de hollín con fuego que corre hacia adelante y se frena.
			var ahead: Vector3 = extras.get("forward", Vector3.FORWARD)
			for k in 4:
				var flat := ahead.rotated(Vector3.UP, rng.randf_range(-0.4, 0.4))
				var v := (flat + Vector3.UP * rng.randf_range(0.3, 0.7)).normalized() * rng.randf_range(8.0, 13.0) * r2
				_add_plume(at + Vector3.UP * 0.5, v, rng.randf_range(0.8, 1.2), radius * rng.randf_range(0.55, 0.8), dust_color,
					0.3, 0.1, 2.6, 1.6, 1.0, 0.4, 1.1, 1.5)
		STYLE_FIREBALL:
			# Bocanadas en llamas que suben juntas y al apagarse dejan humo negro.
			for k in 6:
				var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / 6.0
				var v := (Vector3(cos(yaw), 0.0, sin(yaw)) * rng.randf_range(0.35, 1.0) + Vector3.UP).normalized() * rng.randf_range(5.0, 11.0) * r2
				_add_plume(at + Vector3.UP * 0.8, v, rng.randf_range(1.1, 1.5), radius * 0.7, dust_color,
					0.45, 0.05, 1.6, 2.4, 1.6, 0.55, 1.0, 1.5, 0.08)
		STYLE_GEYSERS:
			# Tierra oscura que sube en las mismas direcciones que los chorros altos.
			for k in 3:
				var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / 3.0
				var v := (Vector3(cos(yaw), 0.0, sin(yaw)) * rng.randf_range(0.3, 0.7) + Vector3.UP).normalized() * rng.randf_range(9.0, 15.0) * r2
				_add_plume(at + Vector3.UP * 0.5, v, rng.randf_range(0.9, 1.4), radius * 0.4, dust_color,
					0.9, 0.05, 0.8, 0.3, 0.8, 0.2, 0.9, 0.4, 0.6)
		STYLE_STAR:
			# Puntas bajas de tierra y hollín, y nada que suba.
			for k in 7:
				var yaw := TAU * (k + rng.randf_range(-0.35, 0.35)) / 7.0
				var v := Vector3(cos(yaw), rng.randf_range(0.12, 0.3), sin(yaw)).normalized() * rng.randf_range(9.0, 15.0) * r2
				_add_plume(at + Vector3.UP * 0.5, v, rng.randf_range(0.7, 1.0), radius * 0.4, dust_color,
					0.7, 0.05, 1.6, 0.8, 0.8, 0.25, 0.7, 1.3)
	if column_m > 0.5:
		_add_column(at, column_m, radius, root, pale, style == STYLE_COLUMN)
	# JUG-313: el fuego de los lóbulos, tan corto como el de los chorros.
	for i in range(first, _emitters.size()):
		var e := _emitters[i]
		e[18] = minf(e[18], FIRE_JET_SECONDS)
		_emitters[i] = e
	var mushroom: float = extras.get("mushroom", 0.0)
	if mushroom > 0.0:
		_add_fire_mushroom(at, root, radius, mushroom * MUSHROOM_BY_STYLE[style], dust_color, extras.get("fire", 1.0), extras.get("soot", 1.0))


## JUG-315: copa de bulbos en llamas que suben y se abren, tallo que los sigue y, al ras (`grounded`), dedos cortos de fuego
## hacia los costados. Todo larga hollín negro. `size`: 1, el de su carga.
func _add_fire_mushroom(at: Vector3, root: float, radius: float, size: float, color: Color, fire: float, soot: float,
		grounded: bool = true) -> void:
	if not fire_enabled:
		return
	fire_broken = 1.0
	_blast_fire = MUSHROOM_SECONDS + 0.4
	_blast_fade = MUSHROOM_FADE
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 315
	var push := sqrt(root) * sqrt(size)
	var wide := radius * size
	var turn := rng.randf() * TAU
	var climb := 1.0 if grounded else 0.45
	for k in 6:
		var yaw := turn + TAU * k / 5.0 + rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(yaw), 0.0, sin(yaw)) * (0.0 if k == 0 else 1.0)
		var up := (rng.randf_range(10.0, 12.0) if k == 0 else rng.randf_range(6.5, 10.0)) * climb
		_add_plume(at + Vector3.UP * 0.6 + out * wide * 0.3, (Vector3.UP * up + out * rng.randf_range(2.0, 4.2)) * push,
			MUSHROOM_SECONDS + rng.randf_range(0.7, 0.95), wide * (0.5 if k == 0 else rng.randf_range(0.34, 0.48)), color,
			0.0, 0.02, 1.7 * soot, 2.4 * soot, 1.7 * fire, MUSHROOM_SECONDS * rng.randf_range(0.65, 1.0), 0.7, 1.3, 0.02)
	if not grounded:
		return
	for k in 3:
		var lean := Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(2.5, 5.0), rng.randf_range(-0.8, 0.8))
		_add_plume(at + Vector3.UP * 0.4, lean * push, MUSHROOM_SECONDS + 0.8, wide * 0.34, color,
			0.05, 0.02, 1.8 * soot, 2.2 * soot, 1.5 * fire, MUSHROOM_SECONDS * rng.randf_range(0.4, 0.7), 0.4, 1.2, 0.05)
	for k in 9:
		var yaw := turn + TAU * (k + rng.randf_range(-0.35, 0.35)) / 9.0
		var way := Vector3(cos(yaw), rng.randf_range(0.12, 0.6), sin(yaw)).normalized()
		_add_plume(at + Vector3.UP * 0.3, way * rng.randf_range(8.0, 14.0) * push, rng.randf_range(0.9, 1.3), wide * rng.randf_range(0.16, 0.26), color,
			0.25, 0.02, 1.8 * soot, 0.8 * soot, 1.6 * fire, rng.randf_range(0.18, 0.4), 0.5, 1.7, 0.25)


## JUG-259: la columna fina que sube derecha del medio de la explosión (alto `height_m`).
func _add_column(at: Vector3, height_m: float, radius: float, root: float, pale: Color, dark_cap: bool) -> void:
	var g := EMITTER_GRAVITY * COLUMN_GRAVITY
	# Con el reloj acelerado al salir (JET_WARP) y el frenado del aire llega más o menos a esta altura.
	var speed := sqrt(2.0 * g * height_m) * 1.6
	var life := speed / g
	var width := clampf(0.22 * radius + 0.25, 0.4, 0.9)
	# JUG-283: varias bocanadas inclinadas cada una para su lado, a distinta altura y que se ensanchan; una sola recta era un tubo.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 283
	var turn := rng.randf() * TAU
	for k in COLUMN_PUFFS:
		var yaw := turn + TAU * k / COLUMN_PUFFS + rng.randf_range(-0.5, 0.5)
		var tilt := rng.randf_range(COLUMN_TILT.x, COLUMN_TILT.y)
		var dir := Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))
		var part := 1.0 if k == 0 else rng.randf_range(0.5, 0.85)
		_add_plume(at + Vector3.UP * 0.6 + Vector3(cos(yaw), 0.0, sin(yaw)) * radius * 0.25, dir * speed * part, life * part, width * rng.randf_range(0.8, 1.2), pale,
			0.6, 0.25, 0.0, 1.6 if dark_cap else 0.0, 0.7, COLUMN_FIRE_SECONDS, 0.8, 0.0, COLUMN_GRAVITY)


## Columna: gravedad (parte de la de los terrones; el gas caliente empuja) y segundos con fuego al salir.
const COLUMN_GRAVITY: float = 0.55
const COLUMN_FIRE_SECONDS: float = 0.18
## JUG-283: bocanadas de la columna e inclinación (rad) de cada una.
const COLUMN_PUFFS: int = 4
const COLUMN_TILT := Vector2(0.1, 0.38)


## JUG-259: terrón (chorro) que larga lo que se pide por cada paso: `dust` × EMITTER_DUST de polvo de `color`,
## `smoke` de humo, hollín de `soot_start` a `soot_end` según avanza, fuego los primeros `fire_s` segundos; el radio
## crece `grow` m por segundo; `gravity`: parte de EMITTER_GRAVITY. Los lóbulos se frenan más (`drag`, 1/s).
func _add_plume(at: Vector3, velocity: Vector3, life: float, radius_m: float, color: Color, dust: float, smoke: float,
		soot_start: float, soot_end: float, fire_mul: float, fire_s: float, grow: float, drag: float, gravity: float = 0.25) -> void:
	_emitters.append(PackedFloat32Array([at.x, at.y, at.z, velocity.x, velocity.y, velocity.z, life, 0.0, radius_m, 0.0,
		color.r, color.g, color.b, gravity, smoke, soot_start, soot_end, dust, fire_s, grow, drag, fire_mul, 0.0]))


## JUG-132: bocanada de tierra donde cae un terrón de `size` m: polvo que salta hacia fuera y arriba.
func add_earth_puff(at: Vector3, size: float, dust_color: Color = DEFAULT_DUST) -> void:
	var still := quiet
	_dust_color = dust_color
	var amount := clampf(size * 4.0, 0.5, 2.0)
	_inject(at + Vector3.UP * 0.2, clampf(size * 3.0, 0.5, 1.2), 0.1, 0.0, -1.0, amount, Vector3.UP * 2.5, 0.05)
	for k in 5:
		var yaw := TAU * k / 5.0 + size * 7.0
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		_inject(at + out * 0.4 + Vector3.UP * 0.15, 0.5, 0.05, 0.0, -1.0, amount * 0.6, out * 4.0 + Vector3.UP * 1.2)
	# JUG-326: un terrón que cae no despierta la nube.
	quiet = still


## JUG-137 (D331): golpe de un pedazo de tierra que cae (`size` m, llegando con `velocity`): solo tierra (sin
## humo claro, que se veía como algodón), chica y baja, salpicada hacia adelante; se asienta enseguida.
func add_impact_dust(at: Vector3, size: float, velocity: Vector3, dust_color: Color = DEFAULT_DUST) -> void:
	var still := quiet
	_dust_color = Color(dust_color.r * IMPACT_SHADE, dust_color.g * IMPACT_SHADE, dust_color.b * IMPACT_SHADE)
	var amount := clampf(size * IMPACT_DUST_PER_M, 0.6, 1.6)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var ahead := flat.normalized() if flat.length_squared() > 0.01 else Vector3.ZERO
	var side := ahead.cross(Vector3.UP)
	var kick := clampf(velocity.length() * 0.2, 1.5, 4.0)
	var radius := clampf(size * 3.0, 0.55, 0.9)
	# Un chorrito que sube y dos que salpican hacia adelante y a los lados (no una bola redonda).
	_inject(at + Vector3.UP * 0.25, radius, 0.0, 0.0, -1.0, amount, ahead * kick * 0.6 + Vector3.UP * kick)
	for s in [-1.0, 1.0]:
		var out: Vector3 = (ahead + side * s * 0.7).normalized() if ahead != Vector3.ZERO else side * s
		_inject(at + out * radius * 0.6 + Vector3.UP * 0.15, radius * 0.8, 0.0, 0.0, -1.0, amount * 0.6,
			out * kick * 1.4 + Vector3.UP * kick * 0.35)
	# JUG-326: un terrón que cae no despierta la nube.
	quiet = still


## JUG-138 (D332): bote de humo encendido en `at` (el suelo) durante `seconds`. JUG-218: devuelve el rumbo
## del chorro (rad, desde +x hacia +z), para las chispas de la boca.
func add_smoke_source(at: Vector3, seconds: float) -> float:
	_renew(LIFE_SECONDS)
	# JUG-140 (D334): el bote apunta viento abajo (±35°): con humo pesado el chorro arrastra la nube por el
	# suelo, y contra el viento llegaba al borde del volumen. Sin viento, cualquier rumbo.
	var jitter := float(hash(at) % 628) / 100.0
	var yaw := jitter
	if Vector2(wind.x, wind.z).length() > 0.05:
		yaw = atan2(wind.z, wind.x) + (jitter / TAU - 0.5) * 0.5
	_sources.append(PackedFloat32Array([at.x, at.y, at.z, seconds, 0.0, yaw]))
	var c := (at - corner) / CELL_M
	if _reach.size() >= REACH_SLOTS * 3:
		_reach = _reach.slice(3)
	_reach.append_array(PackedFloat32Array([c.x, c.y, c.z]))
	return yaw


## JUG-216: granada de humo de un vehículo que estalla en el aire en `at`: bocanada blanca que se abre
## de golpe y la carga que sigue humeando al caer: un bote en `ground` durante `seconds` (mantiene la
## cortina; mismo humo blanco que la granada de mano). `along` (horizontal, unitario): dirección de la
## cortina; los lóbulos salen sobre todo a lo largo de ella y se juntan con los de las granadas vecinas.
## JUG-219: `ground_source` false: sin el bote del suelo (fósforo blanco: el humo de abajo lo echan los
## pedazos que caen, con `add_smoke_source` por foco).
func add_smoke_burst(at: Vector3, ground: Vector3, seconds: float, radius_m: float, along: Vector3 = Vector3.ZERO,
		ground_source: bool = true) -> void:
	_renew(LIFE_SECONDS)
	if not ground_source:
		phosphorus = true
	_white = 1.0
	_dust_color = DEFAULT_DUST
	# JUG-220: con fósforo la bocanada es chica y fina (el humo lo hacen las estelas de los pedazos; con la
	# de siempre quedaba una bola de algodón por granada).
	var puff := 1.0 if ground_source else 0.35
	_inject(at, radius_m * (1.0 if ground_source else 0.6), 1.6 * puff, 0.0, 5.0, 0.0, Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	var side := along.normalized() if along.length_squared() > 0.01 else Vector3.ZERO
	for k in 8:
		var out: Vector3
		if side != Vector3.ZERO:
			# A lo largo de la cortina (dos de cada lado arriba y abajo), un poco hacia afuera y adentro.
			var s := 1.0 if k % 2 == 0 else -1.0
			out = (side * s + Vector3(0.0, rng.randf_range(-0.5, 0.35), 0.0) + side.cross(Vector3.UP) * rng.randf_range(-0.35, 0.35)).normalized()
		else:
			var yaw := TAU * (k + rng.randf_range(-0.3, 0.3)) / 8.0
			out = Vector3(cos(yaw), rng.randf_range(-0.6, 0.5), sin(yaw)).normalized()
		_inject(at + out * radius_m * rng.randf_range(0.7, 1.3), radius_m * rng.randf_range(0.55, 0.8) * (1.0 if ground_source else 0.6), puff, 0.0, 2.5, 0.0,
			out * rng.randf_range(4.0, 7.0))
	# Lo que cae de la carga deja humo hasta el suelo, también a los lados (con fósforo, las estelas de los
	# pedazos).
	var drop := at - ground
	for k in (3 if ground_source else 0):
		var f := (k + 1) / 4.0
		var offset := side * radius_m * (0.8 if k % 2 == 0 else -0.8) * f
		_inject(at - drop * f + offset, radius_m * lerpf(0.8, 1.1, f), 0.8, 0.0, 1.5, 0.0, Vector3.DOWN * 1.5 + offset)
	_white = 0.0
	if ground_source:
		add_smoke_source(ground, seconds)


## JUG-222: saca los cuerpos del cuadro anterior (SmokeVolumes los vuelve a poner en cada cuadro).
func clear_bodies() -> void:
	_bodies.clear()
	_stirred = false


## JUG-222: un cuerpo que se mueve (vehículo, soldado) es la cápsula de `from` a `to` con `radius_m` y lleva
## `velocity`. En el fluido es un obstáculo sólido que se mueve: el aire se aparta por delante, lo rodea y
## detrás deja estela con remolinos; adentro no hay humo (abre un túnel que se cierra detrás). Como mucho
## MAX_BODIES; false si no entra.
func add_body(from: Vector3, to: Vector3, radius_m: float, velocity: Vector3) -> bool:
	if _bodies.size() >= MAX_BODIES * INJECT_FLOATS:
		return false
	_stirred = _stirred or velocity.length_squared() > CALM_BODY_SPEED * CALM_BODY_SPEED
	var a := (from - corner) / CELL_M
	var b := (to - corner) / CELL_M
	_bodies.append_array(PackedFloat32Array([a.x, a.y, a.z, radius_m / CELL_M, b.x, b.y, b.z, 0.0,
		velocity.x, velocity.y, velocity.z, 0.0, 0.0, 0.0, 0.0, 0.0]))
	return true


## Cuerpos de este cuadro (pruebas).
func body_count() -> int:
	return _bodies.size() / INJECT_FLOATS


## JUG-222: onda de la boca de un cañón que dispara en `at` hacia `direction` (unitario), con `strength`
## 0–1 (SmokeVolumes la repite unos cuadros apagándose): aparta el humo de alrededor de la boca y lo
## empuja hacia adelante en un cono de unos 10 m. Sin humo propio.
func add_muzzle_blast(at: Vector3, direction: Vector3, strength: float = 1.0) -> void:
	var dir := direction.normalized()
	_inject(at, MUZZLE_RADIUS_M, 0.0, 0.0, MUZZLE_OUT_SPEED * strength, 0.0, Vector3.ZERO)
	for k in MUZZLE_JET_STEPS.size():
		var along: float = MUZZLE_JET_STEPS[k]
		_inject(at + dir * along, MUZZLE_RADIUS_M * (0.6 + along * 0.12), 0.0, 0.0, -1.0, 0.0,
			dir * MUZZLE_JET_SPEED * strength * (1.0 - along / 12.0))


## JUG-224: humo de los gases de la boca de un cañón que dispara en `at` hacia `direction` (unitario), como en
## dibujos/frames-disparo-bradley.png y disparo-bradley-humo.png: un chorro largo hacia adelante a lo largo del
## tiro (el más grande, ~7 m) y una cruz alrededor de la boca, perpendicular al caño (arriba y abajo vistas de
## costado, a los lados vistas desde arriba); la rama de abajo baja más (un hilo hacia el suelo). Gris claro,
## apenas tibio: después flota y lo lleva el viento. `ground` (INF: sin suelo cerca): punto del suelo debajo y
## un poco adelante de la boca; si está a menos de MUZZLE_DUST_HEIGHT_M, la onda levanta polvo de `dust_color`
## (bradley-firing-dust.jpg). `rng_seed`: variación de cada tiro.
func add_muzzle_smoke(at: Vector3, direction: Vector3, ground: Vector3 = Vector3.INF,
		dust_color: Color = DEFAULT_DUST, rng_seed: int = 0) -> void:
	_renew(SMALL_LIFE_SECONDS)
	var dir := direction.normalized()
	var up := Vector3.UP - dir * dir.dot(Vector3.UP)
	up = up.normalized() if up.length_squared() > 0.01 else dir.cross(Vector3.RIGHT).normalized()
	var side := dir.cross(up).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	_dust_color = DEFAULT_DUST
	# JUG-248: el humo del cañón se disipa rápido (más que el polvo): se marca como humo «blanco» de granada, cuyo velo
	# fino se deshace enseguida (WHITE_THIN_RATE en el sombreador); el color es casi el mismo gris.
	_white = 1.0
	# Chorro adelante: bocanadas cada vez más anchas y lentas a lo largo del tiro.
	for k in MUZZLE_SMOKE_JET.size():
		var along: float = MUZZLE_SMOKE_JET[k]
		var f := along / MUZZLE_SMOKE_JET[MUZZLE_SMOKE_JET.size() - 1]
		var wobble := (up * rng.randf_range(-0.15, 0.15) + side * rng.randf_range(-0.15, 0.15)) * along * 0.15
		_inject(at + dir * along + wobble, lerpf(0.32, 0.75, f), MUZZLE_SMOKE * lerpf(0.75, 0.4, f), MUZZLE_SMOKE_HEAT,
			-1.0, 0.0, dir * lerpf(MUZZLE_SMOKE_JET_SPEED, 2.0, f))
	# Cruz: cuatro ramas perpendiculares al caño (con algo de ida y vuelta a lo largo del caño, como el anillo de
	# gas que sale de la boca) y cuatro diagonales flojas. Las de arriba y abajo, más finas que el chorro.
	for k in 8:
		var angle := TAU * k / 8.0 + rng.randf_range(-0.12, 0.12)
		var out := (up * cos(angle) + side * sin(angle)).normalized()
		var main := k % 2 == 0
		var strength := 0.75 if main else 0.2
		# JUG-248: las ramas que van hacia el suelo, flojas (el humo no se mezcla con el polvo de la onda).
		if out.dot(Vector3.UP) < -0.3:
			strength *= 0.25
		var speed := MUZZLE_SMOKE_CROSS_SPEED * (1.0 if main else 0.6) * rng.randf_range(0.85, 1.15)
		var lean := rng.randf_range(-1.5, 2.0)
		_inject(at + dir * rng.randf_range(0.0, 0.4) + out * 0.4, 0.35, MUZZLE_SMOKE * strength, MUZZLE_SMOKE_HEAT, -1.0,
			0.0, out * speed + dir * lean)
		if main and out.dot(Vector3.UP) > -0.3:
			_inject(at + dir * rng.randf_range(0.1, 0.6) + out * 0.95, 0.35, MUZZLE_SMOKE * 0.25, MUZZLE_SMOKE_HEAT, -1.0,
				0.0, out * speed * 0.5 + dir * lean * 0.5)
	# JUG-247: freno de boca: los gases salen por sus ventanas a los dos lados (en el plano horizontal del caño), un poco
	# hacia atrás y abriéndose; chorros de bocanadas chicas que se ensanchan.
	var flat_side := Vector3(side.x, 0.0, side.z)
	flat_side = flat_side.normalized() if flat_side.length_squared() > 0.01 else side
	for s in [-1.0, 1.0]:
		for k in MUZZLE_BRAKE_REACH.size():
			var reach: float = MUZZLE_BRAKE_REACH[k]
			var f := float(k) / (MUZZLE_BRAKE_REACH.size() - 1)
			var out: Vector3 = flat_side * s
			_inject(at - dir * 0.05 * reach + out * reach + up * rng.randf_range(-0.05, 0.15), lerpf(0.3, 0.7, f),
				MUZZLE_SMOKE * MUZZLE_BRAKE_SMOKE * lerpf(1.0, 0.45, f), MUZZLE_SMOKE_HEAT, -1.0, 0.0,
				out * MUZZLE_BRAKE_SPEED * lerpf(1.0, 0.35, f) - dir * 0.8 + up * 0.4)
	# JUG-248: sin el hilo de humo que bajaba al suelo (se mezclaba con el polvo de la onda).
	_white = 0.0
	if not ground.is_finite():
		return
	var height := at.y - ground.y
	if height > MUZZLE_DUST_HEIGHT_M or height < -0.5:
		return
	# Polvo del suelo: la onda lo levanta debajo y delante de la boca (más cuanto más baja está). JUG-245: de golpe en
	# toda la mancha (video del Bradley: se forma tan rápido que no se ve el recorrido): bocanadas ya repartidas en un
	# abanico bajo y delante de la boca, casi sin empuje; solo polvo, sin humo gris.
	var strength_dust := clampf((MUZZLE_DUST_HEIGHT_M - height) / 2.0, 0.15, 1.0)
	_dust_color = dust_color
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.001 else Vector3.FORWARD
	var across := flat.cross(Vector3.UP)
	for k in MUZZLE_DUST_PUFFS:
		var f := rng.randf()
		var reach := lerpf(-1.0, 5.5, f)
		var width := lerpf(1.6, 3.4, clampf(reach / 5.5, 0.0, 1.0))
		var at_g := ground + flat * reach + across * rng.randf_range(-1.0, 1.0) * width
		var near := 1.0 - clampf(reach / 5.5, 0.0, 1.0) * 0.6
		# JUG-247: al ras del suelo (bocanadas bajas y chatas que corren hacia afuera, casi sin subir).
		var away := (at_g - ground)
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.01 else flat
		# JUG-248: más polvo (×2,5: que se note) que sube despacio. El polvo de la celda pegada al suelo se asienta en
		# 1,2 s y cae a DUST_FALL (1,4 m/s) respecto del aire: nace apenas arriba de esa celda (0,55–0,8 m) con aire que
		# sube un poco más rápido que lo que cae y algo de calor que lo sostiene (MUZZLE_DUST_HEAT).
		# JUG-249: en el disparo solo una falda baja y chata (corre afuera); el polvo de verdad lo levantan después las
		# corrientes (MUZZLE_DUST_LIFT_*): cuando el humo del cañón ya se fue, el polvo sube despacio y se desvanece.
		var amount := MUZZLE_DUST * near * maxf(strength_dust, 0.5)
		_inject(at_g + Vector3.UP * rng.randf_range(0.15, 0.3), rng.randf_range(0.5, 0.75), 0.0, 0.0, -1.0,
			amount * MUZZLE_DUST_SKIRT, away * rng.randf_range(1.5, 3.0) + Vector3.UP * rng.randf_range(0.0, 0.2))
		if k % 2 == 0:
			var born := at_g + away * rng.randf_range(0.3, 0.8)
			_lifts.append(PackedFloat32Array([born.x, ground.y, born.z, away.x, away.z, -rng.randf_range(0.0, 0.25),
				amount * 1.7, _dust_color.r, _dust_color.g, _dust_color.b]))
	_dust_color = DEFAULT_DUST


## JUG-219: bocanada blanca chica en `at` (estela de un pedazo de fósforo blanco que vuela).
func add_white_puff(at: Vector3, radius_m: float, amount: float, velocity: Vector3) -> void:
	_renew(LIFE_SECONDS)
	phosphorus = true
	_white = 1.0
	_dust_color = DEFAULT_DUST
	_inject(at, radius_m, amount, 0.0, -1.0, 0.0, velocity)
	_white = 0.0


## JUG-227: humo caliente de un fuego (vehículo incendiado, deflagración de munición, bola de fuego): `smoke`
## humo claro (gris), `soot` hollín (humo negro de gasoil y goma), `heat` temperatura (por encima de 1 = fuego que
## brilla y se apaga en FIRE_SECONDS; hasta 1, calor que lo hace subir), con velocidad `velocity` o, con
## `out_speed` > 0, hacia afuera desde el centro. No cambia el humo blanco ni el polvo.
func add_hot_smoke(at: Vector3, radius_m: float, smoke: float, soot: float, heat: float, velocity: Vector3,
		out_speed: float = -1.0) -> void:
	_renew(LIFE_SECONDS)
	_white = 0.0
	_dust_color = DEFAULT_DUST
	var hot := heat if fire_enabled else minf(heat, 1.0)
	_inject(at, radius_m, smoke, hot, out_speed, 0.0, velocity, soot)


func source_count() -> int:
	return _sources.size()


func _step_sources() -> void:
	var i := 0
	while i < _sources.size():
		var e := _sources[i]
		e[3] -= STEP_SECONDS
		e[4] += STEP_SECONDS
		if e[3] <= 0.0:
			_sources.remove_at(i)
			continue
		_since_sources = 0.0
		# Mientras sale humo el volumen no se aclara a la fuerza (el ritmo extra de lo grueso, D321).
		_renew(LIFE_SECONDS)
		var t := e[4]
		var gush := lerpf(SOURCE_GUSH, 1.0, smoothstep(0.0, SOURCE_GUSH_SECONDS, t))
		# Se apaga en los últimos dos segundos.
		var strength := gush * clampf(e[3] / 2.0, 0.0, 1.0)
		var yaw := e[5] + sin(t * 0.7 + e[5]) * SOURCE_WOBBLE + sin(t * 2.3) * SOURCE_WOBBLE * 0.4
		# JUG-220: más hacia arriba (0,35; antes 0,08): una columna que sale del bote y se dobla con el viento.
		var dir := Vector3(cos(yaw), 0.35, sin(yaw)).normalized()
		var at := Vector3(e[0], e[1] + 0.15, e[2])
		var speed := SOURCE_SPEED * gush
		_white = 1.0
		_dust_color = DEFAULT_DUST
		_inject(at, SOURCE_RADIUS_M, SOURCE_SMOKE * strength, SOURCE_HEAT, -1.0, 0.0, dir * speed)
		_inject(at + dir * 0.6, SOURCE_RADIUS_M * 1.3, SOURCE_SMOKE * 0.6 * strength, SOURCE_HEAT, -1.0, 0.0,
			dir * speed * 0.7)
		_white = 0.0
		_sources[i] = e
		i += 1


## JUG-132 (D326): la falda de polvo de la onda: en las primeras décimas, una capa fina de polvo sale
## disparada al ras del suelo mucho más rápido que el resto, y se frena enseguida.
func _add_base_surge(at: Vector3, root: float, radius: float, spread: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 21
	var n := roundi(28.0 * sqrt(spread))
	for k in n:
		var yaw := TAU * (k + rng.randf_range(-0.35, 0.35)) / n
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		_inject(at + out * radius * rng.randf_range(1.0, 1.4) + Vector3.UP * 0.25, 0.45 * sqrt(root), 0.25, 0.0, -1.0,
			rng.randf_range(0.6, 1.2), out * rng.randf_range(24.0, 36.0) * sqrt(root) * sqrt(spread) + Vector3.UP * 0.3, 0.0)


## JUG-232: la onda de choque de una explosión grande (vehículo) a ras del suelo en `at`: la falda de polvo rápida
## (la de add_blast) y un anillo más ancho de tierra (o nieve) que sale disparado a `speed` m/s y se frena, con
## `radius_m` de partida. Sin bola ni chorros (eso lo dibuja quien llama). `amount` escala lo que levanta.
## JUG-241 (video del usuario, 1:41 de https://www.youtube.com/watch?v=HFsAbkkAV-Q, cámara lenta): la onda levanta
## una lámina de polvo muy baja (30–60 cm) y clara que corre a ras del suelo casi al instante hasta 2–3 veces el ancho
## de la bola y solo en el borde se engrosa un poco (≤ 1 m). Antes (JUG-240) era una pared de rulos de 2–3 m: muy alta.
## Ahora: muchas bocanadas chicas y bajas, casi horizontales y rápidas (el frente), y una falda fina más lenta detrás.
## JUG-244: solo polvo, sin humo gris (el gris dura 45 s y el polvo 14: cuando el polvo se asentaba quedaba un velo
## gris claro alrededor del casco, «el humo claro que queda»). Lo mismo add_shock_dust_ring.
func add_ground_shock(at: Vector3, radius_m: float, speed: float, amount: float, dust_color: Color = DEFAULT_DUST) -> void:
	_dust_color = dust_color
	_renew(SMALL_LIFE_SECONDS)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 57
	var n := 64
	for k in n:
		var yaw := TAU * (k + rng.randf_range(-0.45, 0.45)) / n
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		# Frente: rasante, rápido; se frena y en el borde se engrosa apenas.
		_inject(at + out * radius_m * rng.randf_range(0.7, 1.0) + Vector3.UP * 0.2, rng.randf_range(0.4, 0.65),
			0.0, 0.0, -1.0, rng.randf_range(2.6, 3.6) * amount,
			out * speed * rng.randf_range(0.9, 1.3) + Vector3.UP * rng.randf_range(0.0, 0.35))
	var m := 36
	for k in m:
		var yaw := TAU * (k + rng.randf_range(-0.45, 0.45)) / m
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		# Falda fina detrás del frente.
		_inject(at + out * radius_m * rng.randf_range(0.5, 0.8) + Vector3.UP * 0.15, rng.randf_range(0.35, 0.55),
			0.0, 0.0, -1.0, rng.randf_range(1.6, 2.4) * amount,
			out * speed * rng.randf_range(0.45, 0.7) + Vector3.UP * rng.randf_range(0.0, 0.2))
	_dust_color = DEFAULT_DUST


## JUG-262: frente de polvo de la onda que corre a ras del suelo desde `from_m` hasta `radius_m`, frenándose: cada paso
## suelta anillos de polvo donde va el frente; cerca mucho polvo grueso, lejos poco y fino. `amount` escala el polvo.
## JUG-264 (el usuario): la onda real es tan rápida que no se la ve formarse: SHOCK_FRONT_SECONDS 0,6 → 0,12 (el
## polvo aparece casi de una vez y después se frena solo); el borde no es redondo (SHOCK_FRONT_WOBBLE: tres ondas con
## fase al azar por explosión); el polvo es alto hasta SHOCK_FRONT_TALL_M (5 m) y pasa a lámina baja hasta
## SHOCK_FRONT_LOW_M (7 m).
const SHOCK_FRONT_SECONDS: float = 0.12
const SHOCK_FRONT_TAU: float = 0.04
const SHOCK_FRONT_GAP_M: float = 0.7
const SHOCK_FRONT_M_PER_ROOT: float = 7.0
const SHOCK_FRONT_MIN_ROOT: float = 0.75
const SHOCK_FRONT_NEAR: float = 2.6
const SHOCK_FRONT_FAR: float = 0.3
const SHOCK_FRONT_TALL_M: float = 5.0
const SHOCK_FRONT_LOW_M: float = 7.0
const SHOCK_FRONT_TALL_SIZE: float = 2.3
const SHOCK_FRONT_LOW_SIZE: float = 0.75
## Cuánto se aparta el borde de un círculo (parte del radio) con las ondas de 1, 2 y 5 vueltas.
const SHOCK_FRONT_WOBBLE: Vector3 = Vector3(0.14, 0.1, 0.06)
func add_shock_front(at: Vector3, radius_m: float, amount: float, dust_color: Color = DEFAULT_DUST,
		from_m: float = 0.5, tall: float = 1.0) -> void:
	_renew(SMALL_LIFE_SECONDS)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 7
	_fronts.append(PackedFloat32Array([at.x, at.y, at.z, 0.0, radius_m, from_m, dust_color.r, dust_color.g, dust_color.b,
		amount, from_m, rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU, tall]))


## Radio relativo del borde del frente `f` hacia `yaw` (1 = el radio pedido).
static func front_shape(f: PackedFloat32Array, yaw: float) -> float:
	return 1.0 + SHOCK_FRONT_WOBBLE.x * sin(yaw + f[11]) + SHOCK_FRONT_WOBBLE.y * sin(2.0 * yaw + f[12]) \
		+ SHOCK_FRONT_WOBBLE.z * sin(5.0 * yaw + f[13])


func _step_fronts() -> void:
	var i := 0
	var norm := 1.0 - exp(-SHOCK_FRONT_SECONDS / SHOCK_FRONT_TAU)
	while i < _fronts.size():
		var f := _fronts[i]
		f[3] += STEP_SECONDS
		var grow := minf((1.0 - exp(-f[3] / SHOCK_FRONT_TAU)) / norm, 1.0)
		var from := f[10]
		var span := maxf(f[4] - from, 0.01)
		var r := from + span * grow
		var center := Vector3(f[0], f[1], f[2])
		_dust_color = Color(f[6], f[7], f[8])
		var steps := clampi(ceili((r - f[5]) / SHOCK_FRONT_GAP_M), 0, 24)
		for k in steps:
			var rk := lerpf(f[5], r, float(k + 1) / steps)
			var d := clampf((rk - from) / span, 0.0, 1.0)
			var amount := lerpf(SHOCK_FRONT_NEAR, SHOCK_FRONT_FAR, pow(d, 0.6)) * f[9]
			_front_ring(f, center, rk, amount)
		_dust_color = DEFAULT_DUST
		f[5] = r
		if f[3] >= SHOCK_FRONT_SECONDS:
			_fronts.remove_at(i)
			continue
		_fronts[i] = f
		i += 1


## Un anillo del frente `f` a `radius_m` (deformado por front_shape): bocanadas altas cerca, lámina baja lejos, con
## poco empuje hacia afuera (el frente avanza por dónde se suelta el polvo, no empujando el aire).
func _front_ring(f: PackedFloat32Array, center: Vector3, radius_m: float, amount: float) -> void:
	if _tools != null:
		quiet = 0.0
		step_seconds = STEP_SECONDS
		_pending.append_array(_tools.call(&"front_ring", f, (center - corner) / CELL_M, CELL_M, radius_m, amount, _dust_color, _white))
		return
	var count := clampi(roundi(TAU * radius_m / 0.6), 10, 140)
	var turn := randf() * TAU
	# JUG-328: lo mismo que `front_shape` e `_inject`, escrito de una vez (son miles de bocanadas por explosión).
	quiet = 0.0
	step_seconds = STEP_SECONDS
	var base := (center - corner) / CELL_M
	var data := PackedFloat32Array()
	data.resize(count * INJECT_FLOATS)
	var at := 0
	for k in count:
		var yaw := turn + TAU * (k + randf_range(-0.4, 0.4)) / count
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		var shape := 1.0 + SHOCK_FRONT_WOBBLE.x * sin(yaw + f[11]) + SHOCK_FRONT_WOBBLE.y * sin(2.0 * yaw + f[12]) \
			+ SHOCK_FRONT_WOBBLE.z * sin(5.0 * yaw + f[13])
		var rk := radius_m * shape * randf_range(0.96, 1.04)
		var size := lerpf(SHOCK_FRONT_TALL_SIZE, SHOCK_FRONT_LOW_SIZE, smoothstep(SHOCK_FRONT_TALL_M, SHOCK_FRONT_LOW_M, rk)) * f[14]
		var push := randf_range(1.0, 3.0)
		data[at] = base.x + out.x * rk / CELL_M
		data[at + 1] = base.y + randf_range(0.15, 0.3) * (0.6 + size) / CELL_M
		data[at + 2] = base.z + out.z * rk / CELL_M
		data[at + 3] = randf_range(0.45, 0.7) * size / CELL_M
		data[at + 6] = -1.0
		data[at + 7] = randf_range(0.7, 1.1) * amount
		data[at + 8] = out.x * push
		data[at + 9] = randf_range(0.0, 0.4) * size
		data[at + 10] = out.z * push
		data[at + 12] = _dust_color.r
		data[at + 13] = _dust_color.g
		data[at + 14] = _dust_color.b
		data[at + 15] = _white
		at += INJECT_FLOATS
	_pending.append_array(data)


## JUG-264: el aire que vuelve hacia la explosión (investigado: logs/jug264/investigacion.md). Dos cosas:
## 1. Fase negativa de la onda: detrás del frente la presión queda por debajo de la del aire y el viento se invierte
##    hacia el centro un momento, más débil que la onda (RETURN_NEG_*: un tirón a ras del suelo hacia adentro).
## 2. Vientos de retorno: el gas caliente de la explosión sube como un globo y deja un hueco abajo; el aire de
##    alrededor corre a ras del suelo hacia el centro y sube por el medio, llevando polvo y humo (el «tallo»).
##    Se fuerza la corriente que sube en el medio (RETURN_UP_*); el fluido incompresible arma solo la entrada de aire
##    a ras del suelo (lo que sube tiene que reponerse desde los costados), más un empuje suave hacia adentro.
## Entradas: x, y, z, edad, radio de la onda, raíz cúbica de la carga.
const RETURN_NEG_FROM: float = 0.15
const RETURN_NEG_TO: float = 0.8
const RETURN_NEG_SPEED: float = 2.6
const RETURN_UP_FROM: float = 0.4
const RETURN_UP_TO: float = 4.5
const RETURN_UP_SPEED: float = 5.0
const RETURN_IN_SPEED: float = 1.2
const RETURN_RING_GAP_M: float = 2.0
## Marca de un registro de anillos (ib.z; igual en smoke_fluid.glsl).
const INJECT_RINGS: float = -3.0
var _returns: Array[PackedFloat32Array] = []
func add_return_flow(at: Vector3, radius_m: float, root: float) -> void:
	_returns.append(PackedFloat32Array([at.x, at.y, at.z, 0.0, radius_m, root]))


func _step_returns() -> void:
	var i := 0
	while i < _returns.size():
		var e := _returns[i]
		e[3] += STEP_SECONDS
		var t := e[3]
		if t >= RETURN_UP_TO:
			_returns.remove_at(i)
			continue
		var center := Vector3(e[0], e[1], e[2])
		var r2 := sqrt(e[5])
		_renew(SMALL_LIFE_SECONDS)
		var inward := 0.0
		if t >= RETURN_NEG_FROM and t < RETURN_NEG_TO:
			inward += RETURN_NEG_SPEED * r2 * sin(PI * (t - RETURN_NEG_FROM) / (RETURN_NEG_TO - RETURN_NEG_FROM))
		var up := 0.0
		if t >= RETURN_UP_FROM:
			var u := (t - RETURN_UP_FROM) / (RETURN_UP_TO - RETURN_UP_FROM)
			up = RETURN_UP_SPEED * r2 * smoothstep(0.0, 0.12, u) * (1.0 - u) * (1.0 - u)
			inward += RETURN_IN_SPEED * r2 * (1.0 - u)
		if up > 0.05:
			var width := clampf(1.0 * r2, 0.8, 2.0)
			for h in [1.0, 2.5, 4.0, 5.5]:
				_inject(center + Vector3.UP * h, width, 0.0, 0.0, -1.0, 0.0, Vector3.UP * up)
		if inward > 0.05:
			# JUG-288: anillos de bocanadas de 0,7 m cada RETURN_RING_GAP_M, a 0,4 m del suelo, que empujan hacia adentro (más
			# fuerte cerca, se apaga hacia el borde de la onda). Va un solo registro y cada celda calcula la única que le toca
			# (no se superponen); antes iban unos 400 y cada celda los recorría todos.
			_inject(center + Vector3.UP * 0.4, e[4] + 0.7, 0.0, 0.0, INJECT_RINGS, 0.0, Vector3(inward, randf(), RETURN_RING_GAP_M))
		_returns[i] = e
		i += 1


## JUG-262: estallido en el aire en `at` (espoleta de proximidad) sobre el suelo `ground`: bola de fuego corta y nube
## de humo negro redonda en alto (se abre parejo, no la aplasta la tierra), polvo donde pegó la metralla (`hits`, de la
## simulación) y la onda que llega al suelo y corre (add_shock_front, más chica que la de un estallido en el suelo).
const AIRBURST_SHOCK_SHARE: float = 0.7
func add_airburst(at: Vector3, ground: Vector3, charge_kg: float, dust_color: Color, hits: PackedVector3Array,
		mushroom: float = 0.0) -> void:
	var root := pow(maxf(charge_kg, 0.05), 1.0 / 3.0)
	var r2 := sqrt(root)
	_renew(life_for(charge_kg), BLAST_FADE_SECONDS)
	var radius := clampf(1.5 * root, 0.9, 4.0)
	_dust_color = DEFAULT_DUST
	if fire_enabled:
		_blast_fire = BLAST_FIRE_HOLD
		_blast_fade = BLAST_FIRE_FADE
		_inject(at, radius * 0.8, 0.0, 1.0 + BLAST_FIRE_GAIN, 18.0 * r2, 0.0, Vector3.ZERO, 0.4)
	_inject(at, radius, 0.5, 1.0, 14.0 * r2, 0.0, Vector3.ZERO, 3.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at) + 33
	# Bocanadas alrededor: la nube sale redonda pero irregular.
	for k in 8:
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.7, 0.8), rng.randf_range(-1.0, 1.0)).normalized()
		_inject(at + dir * radius * 0.7, radius * rng.randf_range(0.5, 0.75), 0.3, 0.6, -1.0, 0.0,
			dir * rng.randf_range(6.0, 10.0) * r2, rng.randf_range(2.0, 3.0))
	if mushroom > 0.0:
		_add_fire_mushroom(at - Vector3.UP * 0.6, root, radius, mushroom, dust_color, 1.0, 1.2, false)
	# La metralla levanta polvo donde pega.
	for p in hits:
		_dust_color = dust_color
		_inject(p + Vector3.UP * 0.2, rng.randf_range(0.35, 0.6), 0.0, 0.0, -1.0, rng.randf_range(1.0, 1.8),
			Vector3.UP * rng.randf_range(1.5, 3.0) + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)))
	_dust_color = DEFAULT_DUST
	var height := maxf(at.y - ground.y, 0.0)
	add_shock_front(ground, SHOCK_FRONT_M_PER_ROOT * root * AIRBURST_SHOCK_SHARE, 0.6, dust_color, minf(height * 0.4, 3.0))


## JUG-241: un tramo del frente de polvo de la onda: un anillo de bocanadas bajas en el radio `radius_m` alrededor de
## `at`, con poco empuje hacia afuera (`out_speed`). Quien llama lo repite cada cuadro con el radio que crece: el frente
## se forma en una fracción de segundo sin que el fluido tenga que llevar el polvo a 45 m/s (se diluía). JUG-242: `size`
## escala el grosor y la altura de las bocanadas (cerca de la explosión más grueso, lejos más fino) y el polvo es del
## color del suelo, sin aclarar.
func add_shock_dust_ring(at: Vector3, radius_m: float, amount: float, out_speed: float,
		dust_color: Color = DEFAULT_DUST, size: float = 1.0) -> void:
	_dust_color = dust_color
	_renew(SMALL_LIFE_SECONDS)
	var count := clampi(roundi(TAU * radius_m / (0.5 * clampf(size, 0.6, 1.6))), 10, 110)
	var turn := randf() * TAU
	for k in count:
		var yaw := turn + TAU * (k + randf_range(-0.4, 0.4)) / count
		var out := Vector3(cos(yaw), 0.0, sin(yaw))
		_inject(at + out * radius_m * randf_range(0.96, 1.04) + Vector3.UP * randf_range(0.15, 0.3) * (0.6 + size),
			randf_range(0.45, 0.7) * size, 0.0, 0.0, -1.0, randf_range(0.7, 1.1) * amount,
			out * out_speed * randf_range(0.7, 1.2) + Vector3.UP * randf_range(0.0, 0.4) * size)
	_dust_color = DEFAULT_DUST


## Polvo de yeso, ladrillo o tejas que suelta lo que se rompe: claro (canal de humo), sin calor.
func add_dust(at: Vector3, cells: int, dust_color: Color = DEFAULT_DUST) -> void:
	_dust_color = dust_color
	life = maxf(life, age + 15.0)
	var amount := clampf(0.3 + cells * 0.01, 0.3, 1.5)
	_inject(at, clampf(0.6 + cells * 0.015, 0.6, 2.0), amount, 0.0, 1.5, amount * 0.25, Vector3.ZERO)


func _inject(at: Vector3, radius_m: float, smoke: float, heat: float, out_speed: float, dust: float, velocity: Vector3,
		soot: float = 0.0) -> void:
	quiet = 0.0
	step_seconds = STEP_SECONDS
	if heat > 1.0:
		_heat_left = HEAT_SECONDS
	var c := (at - corner) / CELL_M
	_pending.append_array(PackedFloat32Array([c.x, c.y, c.z, radius_m / CELL_M, smoke, heat, out_speed, dust,
		velocity.x, velocity.y, velocity.z, soot, _dust_color.r, _dust_color.g, _dust_color.b, _white]))


func _step_lifts() -> void:
	var i := 0
	while i < _lifts.size():
		var l := _lifts[i]
		l[5] += STEP_SECONDS
		if l[5] >= MUZZLE_DUST_LIFT_SECONDS:
			_lifts.remove_at(i)
			continue
		if l[5] < 0.0:
			_lifts[i] = l
			i += 1
			continue
		var fade := 1.0 - l[5] / MUZZLE_DUST_LIFT_SECONDS
		var out := Vector3(l[3], 0.0, l[4])
		var top := MUZZLE_DUST_LIFT_RISE * l[5]
		# La corriente: de la celda del suelo hacia arriba, cada vez más alta (sube despacio). Algo de calor (no es un
		# empuje puro: no deja remolinos de estela).
		var at := Vector3(l[0], l[1] + 0.6 + top * 0.5, l[2]) + out * 0.25 * l[5]
		_inject(at, MUZZLE_DUST_LIFT_RADIUS + top * 0.4, 0.0, 0.25 * fade, -1.0, 0.0,
			Vector3.UP * MUZZLE_DUST_LIFT_SPEED * lerpf(0.85, 1.0, fade) + out * 0.5 * fade)
		# JUG-249: el polvo se levanta del suelo de a poco (sube con la corriente); después ya no se agrega y se desvanece.
		if l[5] >= MUZZLE_DUST_LIFT_FROM and l[5] < MUZZLE_DUST_LIFT_TO:
			var ramp := sin(PI * (l[5] - MUZZLE_DUST_LIFT_FROM) / (MUZZLE_DUST_LIFT_TO - MUZZLE_DUST_LIFT_FROM))
			_dust_color = Color(l[7], l[8], l[9])
			_inject(Vector3(l[0], l[1] + 0.6, l[2]) + out * 0.25 * l[5], 0.8, 0.0, 0.0, -1.0,
				l[6] * ramp * STEP_SECONDS / (MUZZLE_DUST_LIFT_TO - MUZZLE_DUST_LIFT_FROM) * 1.6,
				Vector3.UP * MUZZLE_DUST_LIFT_SPEED + out * 0.6)
			_dust_color = DEFAULT_DUST
		_lifts[i] = l
		i += 1


## JUG-328: pasos que un chorro mira por adelantado de una vez. El último número de cada chorro son los pasos que le quedan
## sin nada por delante (o, en negativo, los que le quedan mirando de a uno porque hay algo cerca).
const LOOK_AHEAD: int = 4


## JUG-328: detalle con que se dibuja (SmokeVolumes lo reparte entre las nubes).
func set_detail(steps: int, step_m: float) -> void:
	if _material == null:
		return
	_material.set_shader_parameter("max_steps", steps)
	_material.set_shader_parameter("min_step", step_m)


## JUG-330: anillos y chorros en C++ (native/src/blast_tools.cpp); null: las cuentas de este guion.
var _tools: RefCounted = _make_tools()


static func _make_tools() -> RefCounted:
	var out := NativeCode.make(&"BlastTools")
	if out != null:
		out.call(&"seed", randi())
	return out


func _step_emitters() -> void:
	if _emitters.is_empty():
		return
	if _tools != null:
		_pending.append_array(_tools.call(&"emitters", _emitters, STEP_SECONDS, corner, CELL_M, fire_enabled, _white,
			solids != null and solids.is_ready(), NativeCode.space_of(solids), solids.collision_mask if solids != null else 0))
		quiet = 0.0
		step_seconds = STEP_SECONDS
		if _tools.call(&"was_hot"):
			_heat_left = HEAT_SECONDS
		return
	var i := 0
	while i < _emitters.size():
		var e := _emitters[i]
		# JUG-134 (D328): el chorro recorre el mismo camino, pero muy rápido al principio y cada vez más
		# lento (el aire frena la tierra): `warp` acelera su reloj al salir y vuelve a 1 enseguida.
		var warp := 1.0 + (JET_WARP - 1.0) * exp(-e[9] / JET_WARP_SECONDS)
		var dt := STEP_SECONDS * warp
		e[9] += STEP_SECONDS
		e[7] += dt
		if e[7] >= e[6]:
			_emitters.remove_at(i)
			continue
		var pos := Vector3(e[0], e[1], e[2])
		# JUG-259: los chorros con forma (_add_plume) traen gravedad, frenado y lo que largan.
		var plume := e.size() > 14
		var clear := e.size() - 1
		var vel := Vector3(e[3], e[4], e[5]) * exp(-(e[20] + 0.3 if plume else 0.3) * dt)
		vel.y -= EMITTER_GRAVITY * (e[13] if plume else 1.0) * dt
		var to := pos + vel * dt
		if e[clear] > 0.0:
			e[clear] -= 1.0
		elif solids != null:
			var free := false
			if e[clear] < 0.0:
				e[clear] += 1.0
			else:
				var ahead := dt * LOOK_AHEAD
				solids.fly(pos, vel * ahead + Vector3.DOWN * EMITTER_GRAVITY * 0.5 * ahead * ahead)
				free = solids.hit_normal == Vector3.ZERO
				e[clear] = LOOK_AHEAD - 1.0 if free else 1.0 - LOOK_AHEAD
			if not free:
				to = solids.fly(pos, vel * dt)
			if solids.hit_normal != Vector3.ZERO:
				vel = vel.bounce(solids.hit_normal) * 0.2
		var fade := 1.0 - e[7] / e[6]
		_dust_color = Color(e[10], e[11], e[12])
		# Con pasos largos se suelta polvo en varios puntos del tramo, para que la estela no quede cortada.
		var pieces := clampi(ceili(pos.distance_to(to) / maxf(e[8], 0.3)), 1, 4)
		if plume:
			var f := e[7] / e[6]
			var r := e[8] + e[19] * e[9]
			var soot := lerpf(e[15], e[16], f)
			for p in pieces:
				var at := pos.lerp(to, float(p + 1) / pieces)
				_inject(at, r, e[14] * fade, 0.0, -1.0, EMITTER_DUST * e[17] * fade, vel * 0.35, soot)
				if fire_enabled and e[9] < e[18]:
					_inject(at, maxf(r * 0.85, 0.5), 0.0, 1.0 + e[21] * (1.0 - e[9] / e[18]), -1.0, 0.0, vel * 0.35, 0.0)
			e[0] = to.x
			e[1] = to.y
			e[2] = to.z
			e[3] = vel.x
			e[4] = vel.y
			e[5] = vel.z
			_emitters[i] = e
			i += 1
			continue
		for p in pieces:
			var at := pos.lerp(to, float(p + 1) / pieces)
			# Polvo que arrastra el aire: sale con una parte de la velocidad del terrón.
			_inject(at, e[8], 0.15 * fade, 0.0, -1.0, EMITTER_DUST * fade, vel * 0.35, 0.12 * fade)
			# JUG-128: al principio del vuelo el chorro lleva gas en llamas por dentro (en tiempo real).
			if fire_enabled and e[9] < FIRE_JET_SECONDS:
				_inject(at, maxf(e[8] * 0.9, 0.6), 0.0, 1.0 + (1.0 - e[9] / FIRE_JET_SECONDS), -1.0, 0.0, vel * 0.35, 0.0)
		e[0] = to.x
		e[1] = to.y
		e[2] = to.z
		e[3] = vel.x
		e[4] = vel.y
		e[5] = vel.z
		_emitters[i] = e
		i += 1


func _on_solids_changed(box: AABB) -> void:
	if not active or not AABB(corner, size_m()).intersects(box):
		return
	var chunk_m := SolidField.CHUNK_M
	var low := Vector3i(((box.position - corner) / chunk_m - Vector3.ONE * 0.1).floor())
	var high := Vector3i(((box.end - corner) / chunk_m + Vector3.ONE * 0.1).floor())
	low = low.clamp(Vector3i.ZERO, _chunk_counts - Vector3i.ONE)
	high = high.clamp(Vector3i.ZERO, _chunk_counts - Vector3i.ONE)
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var c := Vector3i(x, y, z)
				if not _urgent_set.has(c):
					_urgent_set[c] = true
					_urgent_chunks.append(c)


## Todos los trozos del volumen, ordenados por distancia a `center` (la explosión).
func _queue_all_chunks(center: Vector3) -> void:
	_chunk_queue.clear()
	_urgent_chunks.clear()
	_urgent_set.clear()
	var local := (center - corner) / SolidField.CHUNK_M
	var keys := PackedInt64Array()
	for z in _chunk_counts.z:
		for y in _chunk_counts.y:
			for x in _chunk_counts.x:
				# Clave: distancia (lo que manda) y lugar; ordenar enteros cuesta diez veces menos que comparar con una función.
				var far := int((Vector3(x, y, z) + Vector3.ONE * 0.5).distance_squared_to(local) * 256.0)
				keys.append((far << 24) | (x << 16) | (y << 8) | z)
	keys.sort()
	keys.reverse()
	for key in keys:
		_chunk_queue.append(Vector3i((key >> 16) & 255, (key >> 8) & 255, key & 255))


static var _chunk_frame: int = -1
static var _chunk_spent: int = 0


## Trozos pendientes de copiar (sondas).
func chunks_pending() -> int:
	return _chunk_queue.size() + _urgent_chunks.size()


## Copia los trozos que quepan en el presupuesto de este cuadro: [índice, bytes] para el búfer.
func _take_chunks() -> Array:
	var t0 := Time.get_ticks_usec()
	var out: Array = []
	if solids == null:
		_chunk_queue.clear()
		_urgent_chunks.clear()
		_urgent_set.clear()
		return out
	var base := Vector3i((corner / SolidField.CHUNK_M).round())
	# JUG-288: el presupuesto es de todos los volúmenes juntos (cinco nubes gastaban cinco veces esto en un cuadro).
	if _chunk_frame != Engine.get_process_frames():
		_chunk_frame = Engine.get_process_frames()
		_chunk_spent = 0
	var left := int(CHUNK_BUDGET_USEC * SolidField.effort()) - _chunk_spent
	while Time.get_ticks_usec() - t0 < left:
		var c: Vector3i
		if not _urgent_chunks.is_empty():
			c = _urgent_chunks.pop_back()
			_urgent_set.erase(c)
		elif not _chunk_queue.is_empty():
			c = _chunk_queue.pop_back()  # la cola va de lejos a cerca: el último es el más cercano
		else:
			break
		var index := (c.z * _chunk_counts.y + c.y) * _chunk_counts.x + c.x
		# JUG-191: un trozo con una malla grande nueva (un tramo de camino rehecho) no la arma aquí (hasta 70 ms):
		# se prepara en otro hilo y el trozo se copia en un cuadro siguiente, igual.
		solids.thrift(true, false)
		var bytes := solids.chunk_bytes(base + c)
		if solids.thrift(false):
			_urgent_chunks.append(c)
			_urgent_set[c] = true
			break
		out.append([index, bytes])
	solid_upload_usec = Time.get_ticks_usec() - t0
	_chunk_spent += solid_upload_usec
	solid_upload_max_usec = maxi(solid_upload_max_usec, solid_upload_usec)
	return out


## Medidas (herramientas): tiempo total de CPU de todos los volúmenes en _process (µs).
static var total_process_usec: int = 0


func _process(delta: float) -> void:
	if _rd == null or not active:
		return
	var t0 := Time.get_ticks_usec()
	_process_volume(delta)
	total_process_usec += Time.get_ticks_usec() - t0


## JUG-288: pasos que puede dar en este cuadro (los reparte SmokeVolumes entre todos los volúmenes).
var granted: int = MAX_STEPS_PER_FRAME


## JUG-288: pasos que le tocarían en un cuadro de `delta` s, y tiempo que lleva atrasado.
func steps_due(delta: float) -> int:
	return int(minf(_accumulator + delta, step_seconds * MAX_STEPS_PER_FRAME) / step_seconds)


func lag() -> float:
	return _accumulator


## JUG-326: paso largo si nada entra ni se mueve adentro.
func _choose_step() -> void:
	step_seconds = CALM_STEP_SECONDS if quiet > CALM_AFTER_SECONDS and not _stirred else STEP_SECONDS


func _process_volume(delta: float) -> void:
	age += delta
	quiet += delta
	_heat_left -= delta
	_update_wind()
	if age > life:
		deactivate()
		return
	var step := step_seconds
	_accumulator = minf(_accumulator + delta, step * MAX_STEPS_PER_FRAME)
	var n := 0
	while _accumulator >= step and n < granted:
		_accumulator -= step
		n += 1
	for i in n:
		_step_emitters()
		_step_lifts()
		_step_fronts()
		_step_returns()
		_since_sources += step
		_step_sources()
	if n > 0:
		var uploads := _take_chunks()
		var injects := _pending.duplicate()
		_pending.clear()
		var clear := _clear_pending
		_clear_pending = false
		var clear_buffer := _buffer_clear_pending
		_buffer_clear_pending = false
		var dense := DENSE_RATE * smoothstep(DENSE_START, DENSE_RAMP, age)
		RenderingServer.call_on_render_thread(_simulate.bind(n, clear, clear_buffer, uploads, injects, dense,
			_reach.duplicate(), _bodies.duplicate(), FireGlow.reaching(AABB(corner, size_m())), step))
		steps += n
		if _reveal_pending and _mesh != null:
			_reveal_pending = false
			_mesh.visible = true
			_shadow_mesh.visible = cloud_shadow
	# Lo que entró en este paso ya lo dejó en el paso corto.
	_choose_step()
	# Si entra algo mientras se iba, vuelve enseguida (la explosión nueva no puede verse a medias).
	var shown := clampf(left() / _fade_out, 0.0, 1.0)
	_fade = move_toward(_fade, shown, delta * (10.0 if shown > _fade else 1.0))
	_material.set_shader_parameter("fade", _fade)
	_shadow_material.set_shader_parameter("fade", _fade)
	_material.set_shader_parameter("smoke", _textures[_parity.y])
	var flat_wind := Vector3(wind.x, 0.0, wind.z)
	if flat_wind.length() > 0.01:
		_material.set_shader_parameter("wind_dir", flat_wind.normalized())
	_material.set_shader_parameter("phosphorus", 1.0 if phosphorus else 0.0)
	_material.set_shader_parameter("fire_broken", fire_broken)
	# Mechones del fósforo: cuelgan de las estelas y el viento los inclina.
	_material.set_shader_parameter("fiber_dir", (flat_wind * 0.4 + Vector3.UP).normalized())
	_material.set_shader_parameter("tint", _tint_textures[_parity.y])
	var light := _find_sun()
	if light != null:
		_sun_dir = light.global_basis.z.normalized()
		_material.set_shader_parameter("sun_direction", _sun_dir)
		_shadow_material.set_shader_parameter("sun_direction", _sun_dir)
		_material.set_shader_parameter("sun_color", light.light_color * light.light_energy)


## JUG-218: el viento de este volumen: el medio girado por SmokeWind, más fuerte con botes de humo.
func _update_wind() -> void:
	if wind_override != Vector3.INF:
		wind = wind_override
		return
	var base := DEFAULT_WIND * (WHITE_DRIFT if _since_sources < WHITE_WIND_HOLD else 1.0)
	wind = SmokeWind.apply(base, SmokeWind.now()) if vary_wind else base


## Paridad después de los pasos: la avanza en la CPU igual que lo hará la GPU (para dibujar la última).
func _simulate(n: int, clear: bool, clear_buffer: bool, uploads: Array, injects: PackedFloat32Array, dense: float = 0.0,
		reach := PackedFloat32Array(), bodies := PackedFloat32Array(), fires := PackedFloat32Array(), step: float = STEP_SECONDS) -> void:
	_step_rt = step
	if clear_buffer:
		_rd.buffer_clear(_chunk_buffer, 0, _chunk_counts.x * _chunk_counts.y * _chunk_counts.z * CHUNK_BYTES)
	for u: Array in uploads:
		_rd.buffer_update(_chunk_buffer, int(u[0]) * CHUNK_BYTES, CHUNK_BYTES, u[1])
	var solid_dirty := clear_buffer or not uploads.is_empty()
	var inject_count := mini(injects.size() / INJECT_FLOATS, MAX_INJECTS - REACH_SLOTS - MAX_BODIES - FireGlow.MAX_FIRES)
	var body_first := MAX_INJECTS - REACH_SLOTS - MAX_BODIES
	var body_count := mini(bodies.size() / INJECT_FLOATS, MAX_BODIES)
	if body_count > 0:
		var raw_bodies := bodies.slice(0, body_count * INJECT_FLOATS).to_byte_array()
		_rd.buffer_update(_inject_buffer, body_first * INJECT_FLOATS * 4, raw_bodies.size(), raw_bodies)
	# JUG-317: los fuegos, antes de los cuerpos.
	var fire_first := body_first - FireGlow.MAX_FIRES
	@warning_ignore("integer_division")
	var fire_count := fires.size() / 6
	if fire_count > 0:
		var fire_slots := PackedFloat32Array()
		fire_slots.resize(fire_count * INJECT_FLOATS)
		for k in fire_count:
			for i in 3:
				fire_slots[k * INJECT_FLOATS + i] = (fires[k * 6 + i] - corner[i]) / CELL_M
			fire_slots[k * INJECT_FLOATS + 3] = fires[k * 6 + 3] / CELL_M
			fire_slots[k * INJECT_FLOATS + 4] = fires[k * 6 + 4]
			fire_slots[k * INJECT_FLOATS + 5] = fires[k * 6 + 5]
		var raw_fires := fire_slots.to_byte_array()
		_rd.buffer_update(_inject_buffer, fire_first * INJECT_FLOATS * 4, raw_fires.size(), raw_fires)
	# Con cuerpos, o si recién se fueron (para borrar sus marcas), una pasada de cuerpos por paso.
	var body_pass := body_count > 0 or _body_count_rt > 0 or solid_dirty
	_body_count_rt = body_count
	if inject_count > 0:
		var raw := injects.slice(0, inject_count * INJECT_FLOATS).to_byte_array()
		_rd.buffer_update(_inject_buffer, 0, raw.size(), raw)
	# JUG-140: botes, en el primer vec4 de cada uno de los últimos lugares.
	_reach_count_rt = reach.size() / 3
	if _reach_count_rt > 0:
		var slots := PackedFloat32Array()
		slots.resize(_reach_count_rt * INJECT_FLOATS)
		for k in _reach_count_rt:
			slots[k * INJECT_FLOATS] = reach[k * 3]
			slots[k * INJECT_FLOATS + 1] = reach[k * 3 + 1]
			slots[k * INJECT_FLOATS + 2] = reach[k * 3 + 2]
		var raw_slots := slots.to_byte_array()
		_rd.buffer_update(_inject_buffer, (MAX_INJECTS - REACH_SLOTS) * INJECT_FLOATS * 4, raw_slots.size(), raw_slots)
	if profile_gpu:
		_rd.capture_timestamp("smoke_sim_begin")
	var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipeline)
	_rd.compute_list_bind_uniform_set(cl, _uniform_set, 0)
	if clear:
		_dispatch(cl, Mode.CLEAR, Vector4(1.0 if _clear_with_wind else 0.0, 0.0, 0.0, 0.0))
		_parity = Vector3i.ZERO
	if solid_dirty:
		_dispatch(cl, Mode.SOLID)
	if inject_count > 0:
		_dispatch(cl, Mode.INJECT_BATCH, Vector4(0.0, inject_count, 0.0, 0.0))
	for i in n:
		_sim_time += step
		if body_pass:
			_dispatch(cl, Mode.BODY, Vector4(body_first, body_count, 0.0, 0.0))
			# JUG-223: el humo de las celdas que el cuerpo acaba de ocupar pasa a las libres de al lado.
			if push_smoke_aside:
				_dispatch(cl, Mode.BODY_PUSH)
		_dispatch(cl, Mode.ADVECT_VEL, Vector4(BUOYANCY, SMOKE_WEIGHT, DUST_WEIGHT, PLUME_WIND_DRAG if _since_sources < WHITE_WIND_HOLD else WIND_DRAG), Vector4(_sim_time, TURBULENCE * (PLUME_TURBULENCE if _since_sources < WHITE_WIND_HOLD else 1.0), 0, 0))
		_parity.x ^= 1
		_dispatch(cl, Mode.CURL)
		_dispatch(cl, Mode.VORTICITY, Vector4(VORTICITY, 0, 0, 0))
		_parity.x ^= 1
		_dispatch(cl, Mode.DIVERGENCE)
		_solve_pressure(cl)
		_dispatch(cl, Mode.PROJECT)
		_parity.x ^= 1
		_dispatch(cl, Mode.ADVECT_SCA, Vector4(COOL_SECONDS, SMOKE_LIFE, DUST_FALL, DUST_LIFE),
			Vector4(dense, DENSE_FROM, DENSE_FULL, _blast_fade if _blast_fire > 0.0 else FIRE_SECONDS))
		_blast_fire -= step
		_parity.y ^= 1
	# La luz, una vez por tanda de pasos (sobre el humo ya movido).
	_dispatch(cl, Mode.LIGHT, Vector4(_sun_dir.x, _sun_dir.y, _sun_dir.z, fire_first),
		Vector4(SMOKE_EXTINCTION, SOOT_EXTINCTION, DUST_EXTINCTION, fire_count))
	_rd.compute_list_end()
	if profile_gpu:
		_rd.capture_timestamp("smoke_sim_end")


## JUG-261: este volumen lleva humo de un vehículo que se quema: su hollín no se aclara.
func keep_soot_black() -> void:
	_vehicle_soot_at = _sim_time


## JUG-261: ritmo (1/s) al que el hollín pasa a humo gris en este volumen (0 si tiene humo de vehículo).
func soot_grey_rate() -> float:
	if not soot_greying or _sim_time - _vehicle_soot_at < SOOT_HOLD_SECONDS:
		return 0.0
	return 1.0 / (SOOT_GREY_SECONDS * (MUSHROOM_BLACK if fire_broken > 0.0 else 1.0))


## JUG-288: presión en el lugar (siempre en _prs[0]), media rejilla por pasada.
func _solve_pressure(cl: int) -> void:
	var bytes := _params(Mode.PRESSURE, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
	for j in pressure_sweeps:
		bytes.encode_float(36, 1.0 if j == pressure_sweeps - 1 else pressure_relax)
		for color in 2:
			bytes.encode_float(32, color)
			_rd.compute_list_set_push_constant(cl, bytes, bytes.size())
			_rd.compute_list_dispatch(cl, DIMS.x / GROUP / 2, DIMS.y / GROUP, DIMS.z / GROUP)
			_rd.compute_list_add_barrier(cl)


func _dispatch(cl: int, mode: int, a := Vector4.ZERO, b := Vector4.ZERO, c := Vector4.ZERO) -> void:
	if mode != Mode.INJECT:
		var white_fade := 0.0 if _since_sources == INF else WHITE_FADE_RATE * smoothstep(0.0, WHITE_FADE_RAMP, _since_sources)
		c = Vector4(wind.x, wind.y, wind.z, white_fade)
	var bytes := _params(mode, a, b, c)
	_rd.compute_list_set_push_constant(cl, bytes, bytes.size())
	_rd.compute_list_dispatch(cl, DIMS.x / GROUP, DIMS.y / GROUP, DIMS.z / GROUP)
	_rd.compute_list_add_barrier(cl)


func _params(mode: int, a: Vector4, b: Vector4, c: Vector4) -> PackedByteArray:
	# JUG-328: de una vez (se arma unas 25 veces por paso y por nube; número por número era la mitad de lo que costaba).
	var bytes := PackedInt32Array([DIMS.x, DIMS.y, DIMS.z, mode, _parity.x, _parity.y, _parity.z, _chunk_counts.x]).to_byte_array()
	bytes.append_array(PackedFloat32Array([a.x, a.y, a.z, a.w, b.x, b.y, b.z, b.w, c.x, c.y, c.z, c.w,
		_step_rt, CELL_M, float(_chunk_counts.y), float(_chunk_counts.z),
		soot_grey_rate(), 1.0 if _heat_left > 0.0 else 0.0, 0.0, float(_reach_count_rt)]).to_byte_array())
	return bytes


func _create_resources() -> void:
	_shader = _rd.shader_create_from_spirv(COMPUTE.get_spirv())
	_pipeline = _rd.compute_pipeline_create(_shader)
	for i in 2:
		_vel.append(_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT))
		_sca.append(_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT))
		_prs.append(_texture(RenderingDevice.DATA_FORMAT_R32_SFLOAT))
		_tint.append(_texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT))
	_curl = _texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	_div = _texture(RenderingDevice.DATA_FORMAT_R32_SFLOAT)
	_solid = _texture(RenderingDevice.DATA_FORMAT_R32_SFLOAT)
	_light = _texture(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
	var inject_zeros := PackedByteArray()
	inject_zeros.resize(MAX_INJECTS * INJECT_FLOATS * 4)
	_inject_buffer = _rd.storage_buffer_create(inject_zeros.size(), inject_zeros)
	var chunk_bytes := _chunk_counts.x * _chunk_counts.y * _chunk_counts.z * SolidField.CHUNK * SolidField.CHUNK * SolidField.CHUNK
	var zeros := PackedByteArray()
	zeros.resize(chunk_bytes)
	_chunk_buffer = _rd.storage_buffer_create(chunk_bytes, zeros)
	var images: Array[RID] = [_vel[0], _vel[1], _sca[0], _sca[1], _prs[0], _prs[1], _curl, _div, _solid]
	var uniforms: Array[RDUniform] = []
	for i in images.size():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		u.binding = i
		u.add_id(images[i])
		uniforms.append(u)
	var ub := RDUniform.new()
	ub.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	ub.binding = 9
	ub.add_id(_chunk_buffer)
	uniforms.append(ub)
	var ul := RDUniform.new()
	ul.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	ul.binding = 10
	ul.add_id(_light)
	uniforms.append(ul)
	_light_texture = Texture3DRD.new()
	_light_texture.texture_rd_rid = _light
	var ui := RDUniform.new()
	ui.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	ui.binding = 11
	ui.add_id(_inject_buffer)
	uniforms.append(ui)
	for i in 2:
		var ut := RDUniform.new()
		ut.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		ut.binding = 12 + i
		ut.add_id(_tint[i])
		uniforms.append(ut)
	_uniform_set = _rd.uniform_set_create(uniforms, _shader, 0)
	for i in 2:
		var t := Texture3DRD.new()
		t.texture_rd_rid = _sca[i]
		_textures.append(t)
		var tt := Texture3DRD.new()
		tt.texture_rd_rid = _tint[i]
		_tint_textures.append(tt)


func _texture(format: int) -> RID:
	var f := RDTextureFormat.new()
	f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	f.format = format
	f.width = DIMS.x
	f.height = DIMS.y
	f.depth = DIMS.z
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	var rid := _rd.texture_create(f, RDTextureView.new())
	_rd.texture_clear(rid, Color(0, 0, 0, 0), 0, 1, 0, 1)
	return rid


## Humo, temperatura y polvo de toda la rejilla (pruebas y herramientas; detiene la GPU hasta leer).
## Celda (x, y, z) en el índice ((z * DIMS.y) + y) * DIMS.x + x, 4 medios flotantes por celda.
func read_scalars() -> PackedByteArray:
	if _rd == null:
		return PackedByteArray()
	return _rd.texture_get_data(_sca[_parity.y], 0)


## JUG-218: velocidad de toda la rejilla (herramientas): 4 medios flotantes por celda (m/s), mismo orden.
func read_velocity() -> PackedByteArray:
	if _rd == null:
		return PackedByteArray()
	return _rd.texture_get_data(_vel[_parity.x], 0)


## Celdas sólidas del fluido (pruebas): 1 flotante por celda, mismo orden.
func read_solid() -> PackedByteArray:
	if _rd == null:
		return PackedByteArray()
	return _rd.texture_get_data(_solid, 0)


func cell_center(cell: Vector3i) -> Vector3:
	return corner + (Vector3(cell) + Vector3.ONE * 0.5) * CELL_M


## JUG-328: el mismo para todas las nubes: buscarlo recorre la escena entera (hasta 6 ms por nube nueva, justo en la explosión).
static var _sun: DirectionalLight3D


func _find_sun() -> DirectionalLight3D:
	if is_instance_valid(_sun) and _sun.is_inside_tree():
		return _sun
	var found := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
	_sun = found[0] as DirectionalLight3D if not found.is_empty() else null
	return _sun

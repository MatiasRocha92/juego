class_name VehicleDamageEffects
extends Node3D

## JUG-227: lo que se ve del daño de un vehículo blindado. Solo presentación: la simulación del daño (JUG-226) llama
## a esta API y no lee nada de acá; ExplosionService sigue poniendo la física y el daño de las explosiones.
## Un nodo por mapa. Todo lo que dibuja va en pocos nodos fijos (sin nodos por chispa ni por impacto):
## - chispas y restos encendidos: dos EjectaStreaks (la GPU calcula el vuelo);
## - destellos: un MultiMesh con impact_flash.gdshader (como ShellImpactEffect);
## - llamas, chorros de la deflagración y bolas de fuego: un MultiMesh de cajas dibujadas por rayos
##   (vehicle_flame.gdshader: campo de llama de ruido 3D que sube; no son carteles);
## - humo negro y fuego dentro del humo: en el fluido de SmokeVolumes (SmokeFluid.add_hot_smoke: hollín con calor,
##   lo sube el calor y lo lleva el viento);
## - luces: MAX_FLASH_LIGHTS breves para impactos y MAX_FIRE_LIGHTS que parpadean, repartidas cada cuadro entre los
##   fuegos más fuertes y cercanos a la cámara;
## - marcas: Decals hijos del vehículo (o de su torreta, si el punto cae en ella), con tope por vehículo y en total;
## - casco quemado: material_overlay compartido con la cantidad por instancia (no toca el material atlas).
## Los puntos `local_*` son locales al nodo raíz del vehículo; fuegos y chorros lo siguen si se mueve.
##
## Investigación (docs/tareas/JUG-227.md): rebotes de 12,7/25 mm en ángulo rasante = abanico de chispas
## amarillo blancas a ras de la placa hacia la salida y el trazador que sigue desviado; incendio = humo gris al
## principio, después llamas naranjas y humo negro espeso de gasoil y goma que crece; deflagración de munición =
## chorros verticales de varios metros por las escotillas, intermitentes, con chispas, proyectiles que saltan y
## mucho humo negro; explosión catastrófica = bola de fuego naranja con hollín negro y restos encendidos; casco
## quemado = negro de hollín, acero oxidado marrón rojizo y ceniza gris.
##
## JUG-229 (docs/tareas/JUG-229.md; dibujos/impactos-en-blindado.png): que el daño se vea desde la cámara de RTS.
## - Marcas legibles: el agujero es del tamaño del calibre (algo más) pero con aureola de quemado, labio de metal
##   brillante y pintura saltada de varias veces el calibre (12,7 → mancha de ~14 cm, 25 → ~28 cm con estrella);
##   rayones más largos y anchos; se ven hasta MARK_FADE_M.
## - Chisperío de metal contra metal (_shower, un EjectaStreaks más con ancho mínimo en píxeles): decenas de
##   chispas con 12,7 y cientos con 25 mm, algunas a decenas de metros; abanico rasante en el rebote.
## - Destello tipo flash de foto (1–3 cuadros): velo de pantalla completa del color de la explosión con halo
##   grande alrededor del impacto (photo_flash.gdshader) y una luz fuerte y breve que aclara el entorno.
## - Impacto que no perfora ni rebota: la simulación solo pide la marca; si en el mismo cuadro no llega ricochet,
##   penetration ni impact para ese punto, se dibuja el impacto (chispas y destello) solo (`auto_impacts`).
## - Perforación: humo que sale del agujero unos segundos (sigue al vehículo); exit_spall para la salida.
## - heat_jet: impacto de un cohete de carga hueca (RPG): fogonazo enorme, bola de fuego chica, salpicadura de
##   metal fundido y humo negro gris.
## - Explosión del vehículo: hongo en el fluido (bola caliente que sube, tallo y sombrero que se enrolla) y
##   pedazos que vuelan (simulación balística propia con rebote contra el suelo, un MultiMesh, con tope y
##   reciclado); algunos arden con llama y estela de humo, y los grandes empujan y arrastran el humo como cuerpos
##   del fluido (SmokeVolumes.add_frame_body).

const FLASH_SHADER: Shader = preload("res://game/effects/impact_flash.gdshader")
const FLAME_SHADER: Shader = preload("res://game/effects/vehicle_flame.gdshader")
const BURNT_SHADER: Shader = preload("res://game/effects/vehicle_burnt.gdshader")
const PHOTO_FLASH_SHADER: Shader = preload("res://game/effects/photo_flash.gdshader")

## Topes de dibujo.
const MAX_FLASHES: int = 12
const MAX_FLAMES: int = 96
const MAX_FLASH_LIGHTS: int = 2
const MAX_FIRE_LIGHTS: int = 4
const MAX_FIRES: int = 12
const MAX_MARKS_PER_VEHICLE: int = 32
const MAX_MARKS: int = 160
## Adelanto de orden de dibujo (m): chispas, destellos y llamas encima del humo del fluido.
const SORT_AHEAD_M: float = 60.0

## Rebote (por calibre de referencia 12,7 mm; el de 25 mm escala con el calibre).
const RICOCHET_SPARKS: int = 26
const RICOCHET_FLASH_M: float = 0.3
const RICOCHET_FLASH_SECONDS: float = 0.05
const SPARK_COLOR: Color = Color(1.0, 0.78, 0.4, 1.0)
const TRACER_COLOR: Color = Color(1.0, 0.35, 0.15, 1.0)
## Perforación.
const PENETRATION_SPARKS: int = 40
const PENETRATION_FLASH_M: float = 0.7
const PENETRATION_FLASH_SECONDS: float = 0.07
const FLASH_LIGHT_SECONDS: float = 0.08
const FLASH_LIGHT_ENERGY: float = 5.0

## Incendio: crece de humo gris a llamas plenas y humo negro (s), y se apaga en FIRE_FADE_SECONDS tras stop_fire.
const FIRE_FLAME_START_SECONDS: float = 1.0
const FIRE_GROW_SECONDS: float = 16.0
## JUG-244: 7 → 4 s (el humo claro del principio duraba demasiado).
const FIRE_BLACK_SECONDS: float = 4.0
const FIRE_FADE_SECONDS: float = 2.5
## JUG-236: el fuego sale solo por aberturas reales (el usuario: «que solo salga por las escotillas de la torreta y por
## donde está el motor»; antes cinco cajas de 2–2,6 × 5,5 m por fuego, sobre chapa sin abertura: telones). Aberturas:
## escotillas del jefe y del artillero (el aro si la torreta voló o saltó), rejilla del motor (`rig.exhaust`) y la
## puerta de atrás si la rampa está abierta (con poco). Ancho de cada una (m), cuánto arde la de atrás, alto de la
## llama (m) de intensidad 0 a 1,5, aire (m/s) que la dobla del todo, y lo que se dobla siempre (aire que sube y entra
## por el costado).
enum Opening { COMMANDER, GUNNER, ENGINE, REAR }
const OPENING_HATCH_M: float = 0.7
const OPENING_RING_M: float = 1.2
const OPENING_ENGINE_M: float = 1.0
const OPENING_REAR_M: float = 0.6
const OPENING_REAR_LEVEL: float = 0.5
const FIRE_FLAME_MIN_H_M: float = 1.0
const FIRE_FLAME_MAX_H_M: float = 3.0
const FIRE_BEND_AIR_M_S: float = 9.0
const FIRE_BEND_MAX: float = 0.85
const FIRE_BEND_NATURAL: float = 0.15
## JUG-236: inclinación de la columna de humo sin viento (grados, al azar estable por vehículo).
const FIRE_DRIFT_DEG: Vector2 = Vector2(5.0, 12.0)
## JUG-229: 16 → 10 (el usuario: «una columna enorme», reducirla un poco); las llamas no cambian.
## JUG-234: 10 → 4 (el usuario: «el humo negro del incendio es demasiado»; ahora sube en columna, ver _fire_chimney).
const FIRE_SMOKE_RATE: float = 4.0
const FIRE_LIGHT_ENERGY: float = 4.0
## JUG-234: brasas por segundo de un fuego a pleno.
const FIRE_EMBERS_PER_S: float = 20.0
const FIRE_LIGHT_COLOR: Color = Color(1.0, 0.5, 0.18)
## Más lejos de la cámara que esto (m), un fuego no abre un volumen de humo nuevo (usa uno activo).
const FIRE_NEW_VOLUME_M: float = 320.0

## Deflagración de munición: chorro (ancho y alto de la caja, m), chispas por segundo por escotilla, y cada
## cuánto revienta un proyectil (s).
const COOKOFF_JET_WIDTH_M: float = 2.2
## JUG-238: 7,5 → 5 (acompaña a los sopletes del anillo; el soplete alto único era casi todo lo que se veía).
const COOKOFF_JET_HEIGHT_M: float = 5.0
const COOKOFF_SPARKS_PER_S: float = 110.0
const COOKOFF_POP_MIN_S: float = 0.25
const COOKOFF_POP_MAX_S: float = 0.9
const COOKOFF_SMOKE_RATE: float = 40.0
const COOKOFF_LIGHT_ENERGY: float = 9.0
## JUG-238: el usuario: «cuando deflagra la munición tienen que salir chispas y pequeños sopletes alrededor del anillo
## de la torreta». Sopletes cortos de llama intensa (largo y vida al azar, m y s) que salen por la junta entre la
## torreta y el casco (o del borde del agujero si la torreta voló) en distintas direcciones: unos cuantos por segundo
## y de a ratos un estallido de varios juntos (cartuchos que revientan), cada uno con su abanico de chispas y a veces
## una trazadora. Como mucho COOKOFF_TORCH_SLOTS a la vez.
const COOKOFF_TORCH_SLOTS: int = 12
const COOKOFF_TORCH_PER_S: float = 14.0
const COOKOFF_TORCH_BURSTS_PER_S: float = 0.8
const COOKOFF_TORCH_BURST: Vector2i = Vector2i(6, 10)
const COOKOFF_TORCH_LEN_M: Vector2 = Vector2(0.4, 1.3)
const COOKOFF_TORCH_LIFE_S: Vector2 = Vector2(0.15, 0.6)
const COOKOFF_TORCH_SPARKS: int = 22
const COOKOFF_TORCH_TRACER_CHANCE: float = 0.18

## Explosión de vehículo: radio de la bola por kg^(1/3) y topes (m), duración base (s), chispas y restos.
const BLAST_RADIUS_PER_ROOT_M: float = 2.1
const BLAST_RADIUS_MIN_M: float = 2.5
const BLAST_RADIUS_MAX_M: float = 9.0
const BLAST_SECONDS: float = 1.7
## JUG-243: 160 → 420 chispas y 28 → 80 brasas (en las fotos de referencia el aire se llena de puntos brillantes).
const BLAST_SPARKS: int = 420
const BLAST_DEBRIS: int = 80
## JUG-243: pedazos encendidos que salen volando y humean (glóbulos con estela gruesa de hollín): cantidad, rapidez (m/s),
## segundos ardiendo y grosor (m).
const BLAST_FIREBRANDS: int = 70
const FIREBRAND_SPEED_M_S: Vector2 = Vector2(12.0, 38.0)
const FIREBRAND_BURN_S: Vector2 = Vector2(2.2, 5.5)
const FIREBRAND_WIDTH_M: Vector2 = Vector2(0.16, 0.32)
const FIREBRAND_TRAIL_SCALE: float = 3.4
## JUG-243: pedacitos oscuros (metal, goma, tierra) que salen disparados lejos (puntos negros de las fotos).
const BLAST_DARK_BITS: int = 140
const BLAST_LIGHT_ENERGY: float = 28.0

## Marcas: brillo del agujero recién hecho (s) y distancia a la que se desvanecen las chicas (m).
const HOLE_GLOW_SECONDS: float = 4.0
## JUG-229: 70 → 130 m (la cámara de RTS mira de 20 a 60 m y más; ahora las marcas se ven a esa distancia).
const MARK_FADE_M: float = 130.0
## Caja de las marcas: hondo hacia adentro y alcance hacia afuera de la superficie (m). El punto del impacto sale de la
## colisión, que en el Bradley queda hasta ~0,7 m adentro de lo que se ve (los faldones y el blindaje del costado no
## están en la colisión): la caja llega hasta afuera y pinta la primera chapa que se ve.
const MARK_DEPTH_M: float = 0.12
const MARK_REACH_OUT_M: float = 0.8
## JUG-235: con la marca sobre la chapa visible (VehicleVisibleSurface) la caja es fina: media altura (m) a cada lado
## de la chapa (no pinta en el aire ni en piezas de al lado); la quemadura, hasta MARK_SCORCH_HALF_MAX_M.
const MARK_SURFACE_HALF_M: float = 0.07
const MARK_SCORCH_HALF_MAX_M: float = 0.2
## JUG-235: tramo (m) en que se busca la chapa visible sobre la normal: hacia afuera y hacia adentro del punto.
const SURFACE_SNAP_OUT_M: float = 0.9
const SURFACE_SNAP_IN_M: float = 0.9
## JUG-235: con el tiro: cuánto antes (m) del punto de la simulación se busca la chapa visible y cuánto después (la
## colisión tiene huecos: hay tiros que la tocan ~2 m adentro de la chapa que se ve).
const SHOT_BACK_M: float = 3.0
const SHOT_AHEAD_M: float = 1.2
## JUG-235: hasta dónde (m, sobre la normal) una chapa visible delante tapa el punto elegido.
const SURFACE_COVER_M: float = 0.6
## JUG-235: tiempo por cuadro (µs) para armar las rejillas de la chapa visible de los vehículos nuevos.
const SURFACE_WARM_BUDGET_USEC: int = 2500
const SCORCH_FADE_M: float = 220.0

## JUG-229: tamaño de las marcas (m). Agujero: lado del decal por mm de calibre (el hueco ocupa ~9 % del lado:
## 12,7 → 2 cm, 25 → 4 cm; el anillo de pintura saltada y metal pelado claro ~50 %: 11 y 22 cm; la aureola de hollín
## con estrella ~85 %: 19 y 38 cm). Desde la cámara de RTS el costado se ve escorzado y en sombra: lo que se lee es lo
## claro. Rayón: largo y ancho por mm.
const HOLE_DECAL_PER_MM: float = 0.018
const SCRATCH_LENGTH_BASE_M: float = 0.3
const SCRATCH_LENGTH_PER_MM: float = 0.02
const SCRATCH_WIDTH_PER_MM: float = 0.0075

## JUG-229: chisperío de metal contra metal: chispas de un impacto de 12,7 y de 25 mm (por calibre se interpola;
## el rebote lleva SHOWER_RICOCHET de eso y la salida SHOWER_EXIT). Presupuesto: ráfaga de 200/min de 25 mm =
## 3,3 impactos/s × ~220 chispas × ~0,5 s ≈ 370 vivas (EjectaStreaks.MAX_STREAKS = 600).
const SHOWER_SPARKS_SMALL: int = 40
const SHOWER_SPARKS_LARGE: int = 220
const SHOWER_RICOCHET: float = 0.5
const SHOWER_EXIT: float = 0.45
const SHOWER_DRAG: float = 1.3
const SHOWER_MIN_PIXELS: float = 1.6
const SHOWER_COLOR: Color = Color(1.0, 0.9, 0.62, 1.0)

## JUG-229: destello tipo flash de foto: fuerza por impacto (12,7 / 25 mm; se interpola), radio del halo (m), luz
## (energía y alcance por unidad de fuerza) y cuántos cuadros dura (pleno, mitad, cuarto).
const PHOTO_SMALL: float = 0.35
const PHOTO_LARGE: float = 1.2
const PHOTO_HEAT: float = 3.2
const PHOTO_BLAST: float = 4.0
const PHOTO_RADIUS_M: float = 5.0
const PHOTO_LIGHT_ENERGY: float = 14.0
const PHOTO_LIGHT_RANGE_M: float = 16.0
const PHOTO_FRAMES: int = 3
## Un destello lejano pesa menos para quedarse con el velo (fuerza / (1 + distancia / esto)).
const PHOTO_FALLOFF_M: float = 45.0
const PHOTO_COLOR: Color = Color(1.0, 0.6, 0.24)

## JUG-229: humo que sale del agujero de una perforación (s) y tope de agujeros que humean a la vez.
const VENT_SECONDS: float = 4.0
const MAX_VENTS: int = 12
## Más lejos de la cámara que esto (m), una perforación no abre un volumen de humo (usa uno activo).
const VENT_NEW_VOLUME_M: float = 140.0
## Impactos sin rebote ni perforación: se dibujan solos si la marca es de un calibre hasta esto (mm).
const AUTO_IMPACT_MAX_MM: float = 40.0
## Distancia (m) para emparejar una marca con el ricochet/penetration/impact que la sigue.
const CLAIM_M: float = 0.6

## JUG-229: hongo de la explosión: alto al que sube el sombrero (m: base + por kg^(1/3)), cuánto tarda (s, constante
## de la subida) y cuánto dura el humo que lo forma (s).
const MUSHROOM_HEIGHT_BASE_M: float = 6.0
const MUSHROOM_HEIGHT_PER_ROOT_M: float = 3.0
const MUSHROOM_RISE_SECONDS: float = 0.9
## JUG-244: 3,6 → 5,5 s: más humo negro después de la bola.
const MUSHROOM_SECONDS: float = 5.5

## JUG-229: pedazos que vuelan (restos). Tope total (se recicla el más viejo), cuántos por explosión, segundos que
## quedan en el suelo antes de hundirse, lado mínimo de un pedazo «grande» (m; esos son cuerpos en el fluido),
## y rebote/rozamiento contra el suelo.
## JUG-232: 16 → 24 y 12 → 14 (más pedazos y con forma: chapas, ruedas, tramos de oruga).
const MAX_DEBRIS: int = 24
const BLAST_PIECES: int = 14
const DEBRIS_REST_SECONDS: float = 45.0
const DEBRIS_SINK_SECONDS: float = 2.0
const DEBRIS_BIG_M: float = 0.85
const DEBRIS_BOUNCE: float = 0.3
const DEBRIS_FRICTION: float = 0.55
const DEBRIS_GROUND_MASK: int = 1
const DEBRIS_BURN_MIN_S: float = 5.0
const DEBRIS_BURN_MAX_S: float = 14.0

## JUG-232 (docs/tareas/JUG-232.md; dibujos/impactos-en-blindado.PNG, cuadros 3 y 4): explosión catastrófica por
## fases, copiada de explosiones reales de IFV y tanques (cook-off de la munición): (0) destello; (1) bola de fuego que
## en ~0,2 s llega a 2–3 veces el largo del vehículo, núcleo amarillo blanco y bolsas naranjas, que al enfriarse se
## envuelve en hollín negro; (2) onda de choque: anillo que desvía la luz, velo breve de condensación y anillo de
## polvo que corre por el suelo; (3) la torreta vuela o salta y cae torcida (VehicleWreckFx) y salen pedazos con forma
## (chapas, ruedas de rodaje, tramos de oruga); (4) chorros de fuego por el aro, las escotillas y la puerta de atrás;
## (5) cook-off de lo que queda: estallidos chicos con trazadoras en cualquier dirección durante segundos; (6) humo gris
## blanco de la pólvora al principio y negro de gasoil y goma después; (7) el casco sigue ardiendo fuerte mucho rato.
## Bola de fuego: diámetro D = 5,8·M^(1/3) m (correlación de bolas de fuego de combustible; Lihou 1982, modelos BLEVE)
## con M = la carga más FIREBALL_FUEL_KG (pólvora de la munición y gasoil que arden de golpe), entre los topes; dura
## ~2 s (t ≈ 0,45·M^(1/3)); FIREBALL_LOBES bolsas alrededor de la central (forma irregular, no una esfera).
const SHOCK_SHADER: Shader = preload("res://game/effects/explosion_shock.gdshader")
const FIREBALL_D_PER_ROOT_M: float = 5.8
const FIREBALL_FUEL_KG: float = 30.0
const FIREBALL_D_MIN_M: float = 9.0
const FIREBALL_D_MAX_M: float = 22.0
const FIREBALL_GROW_PER_S: float = 10.0
const FIREBALL_SECONDS: float = 2.1
const FIREBALL_LOBES: int = 6
## JUG-238: bola de fuego con datos de una simulación real (VDB «Ground Explosion» de EmberGen, JangaFX, CC0; ver
## assets/vfx/explosions/ground_explosion_origen.cfg y tools/vdb/): textura 3D con 32 cuadros de 64³ (uno de cada 3 de
## la simulación, a 30 por segundo: 3,1 s), dibujada por rayos en una caja (vehicle_explosion_vdb.gdshader). La caja se
## escala para que el ancho de la bola en su punto más grande (VDB_FIRE_SPAN del lado de la caja) sea el diámetro de
## siempre; giro al azar. Desde VDB_FADE_FROM de su vida se funde y sigue el humo del fluido. Como mucho VDB_SLOTS a la
## vez (las demás, la bola de siempre). Sin el archivo, la bola de siempre.
## JUG-240: 112³ comprimida (BC5); la de 64³ queda de respaldo si falta.
const VDB_EXPLOSION_PATH: String = "res://assets/vfx/explosions/ground_explosion_112.res"
const VDB_EXPLOSION_FALLBACK: String = "res://assets/vfx/explosions/ground_explosion_64.res"
## JUG-242: más simulaciones (CC0 de JangaFX), elegidas al azar: «Gasoline Explosion» (bola de nafta que sube más, en
## hongo). Cada una con su escala de llamas (sus datos vienen con otra escala) y su altura de base.
const VDB_EXTRA_PATHS: PackedStringArray = ["res://assets/vfx/explosions/gasoline_explosion_96.res"]
const VDB_EXTRA_FLAME_SCALE: PackedFloat32Array = [2.6]
const VDB_EXPLOSION_SHADER: Shader = preload("res://game/effects/vehicle_explosion_vdb.gdshader")
const VDB_FPS: float = 30.0
const VDB_FRAME_STEP: float = 3.0
## Un poco más rápida que la simulación (el hollín aparece antes, como en el video de referencia).
const VDB_SPEED: float = 1.15
## 0,62 → 0,48: más grande (al lado del video de referencia se veía chica). JUG-240: es la de la caja de 256 vóxeles; la
## textura trae la suya en el meta «fire_span» (caja de 224: 0,55).
const VDB_FIRE_SPAN: float = 0.48
const VDB_FADE_FROM: float = 0.72
const VDB_SLOTS: int = 2
## Cuánto sube la bola por el calor en su vida (m).
const FIREBALL_RISE_M: float = 6.0
## Luz de la explosión: energía, alcance (m: aclara el suelo y lo que hay alrededor decenas de metros) y duración (s).
const EXPLOSION_LIGHT_ENERGY: float = 14.0
const EXPLOSION_LIGHT_RANGE_M: float = 50.0
const EXPLOSION_LIGHT_SECONDS: float = 2.6
const EXPLOSION_LIGHT_COLOR: Color = Color(1.0, 0.6, 0.28)
## Onda de choque: velocidad (m/s; algo más que el sonido cerca de la carga), cuánto se ve (s) y rapidez del polvo
## que levanta del suelo (m/s).
const SHOCK_SPEED_M_S: float = 400.0
const SHOCK_SECONDS: float = 0.1
## JUG-241: 30 → 45 (en el video, en tiempo real, la lámina de polvo se forma casi al instante).
const SHOCK_DUST_SPEED_M_S: float = 45.0
## JUG-241: frente de polvo de la onda (video del usuario, 1:41 de HFsAbkkAV-Q): lámina baja que corre desde
## DUST_RING_FROM hasta DUST_RING_TO radios de la bola en DUST_RING_SECONDS, frenándose (constante DUST_RING_TAU s),
## más fina lejos y apenas más gruesa al final.
## JUG-242: no es un anillo: cerca de la explosión levanta mucho polvo grueso y lejos poco y fino (DUST_RING_AMOUNT_*).
const DUST_RING_FROM: float = 0.35
const DUST_RING_TO: float = 2.2
const DUST_RING_SECONDS: float = 0.45
const DUST_RING_TAU: float = 0.12
const DUST_RING_AMOUNT_NEAR: float = 3.0
const DUST_RING_AMOUNT_FAR: float = 0.25
## Separación máxima entre anillos soltados en un mismo cuadro (m): sin huecos aunque el frente salte rápido.
const DUST_RING_GAP_M: float = 0.7
## Torreta: probabilidad de que vuele (si no, salta y cae torcida). El Bradley lleva poca munición en la torreta y no
## tiene cargador automático: casi siempre arde entero con la torreta en su lugar o corrida; que vuele es raro.
const TURRET_TOSS_CHANCE: float = 0.35
## Casco ardiendo después: intensidad, cuánto arde fuerte (s) y a cuánto baja después (en un minuto).
## JUG-234: columna de humo del incendio (ver _fire_chimney): alturas de los tramos sobre la llama (m), rapidez de
## subida (m/s), radio (m), calor (0–1, sin llama), cuánto la corre el viento (0–1) y vaivén (m).
const FIRE_CHIMNEY_STEPS_M: Array[float] = [3.0, 7.0, 11.0, 15.0]
const FIRE_CHIMNEY_RISE_M_S: float = 5.5
const FIRE_CHIMNEY_RADIUS_M: float = 1.4
const FIRE_CHIMNEY_HEAT: float = 0.9
const FIRE_CHIMNEY_WIND: float = 0.8
const FIRE_CHIMNEY_WOBBLE_M: float = 1.2
## JUG-234: segundos antes de que el hongo empiece a echar humo (lo que dura la bola de fuego a pleno).
const MUSHROOM_DELAY_SECONDS: float = 0.9
const WRECK_FIRE_INTENSITY: float = 1.5
const WRECK_FIRE_FULL_SECONDS: float = 90.0
const WRECK_FIRE_LOW: float = 0.7
## Cook-off de lo que queda: segundos, y cada cuánto revienta algo al principio y al final (s).
const AFTERMATH_SECONDS: float = 12.0
const AFTERMATH_POP_FAST_S: float = 0.06
const AFTERMATH_POP_SLOW_S: float = 0.6
## Formas de los pedazos.
## JUG-293: hasta qué distancia de la cámara se dibujan las chispas de una llanta (m).
const RIM_SPARKS_REACH_M: float = 120.0
enum DebrisShape { PLATE, WHEEL, TRACK }

enum MarkKind { SCRATCH, HOLE, SCORCH }

## Las herramientas lo apagan para comparar.
static var enabled: bool = true

var smoke_volumes: SmokeVolumes
## Con lo sólido (SolidField) chispas y restos chocan con el suelo y las casas.
var solids: SolidField:
	set(value):
		solids = value
		if _sparks != null:
			_sparks.solids = value
			_embers.solids = value
			# JUG-229: el chisperío (cientos por impacto) no mira lo sólido: mirar choques de cada chispa costaba ~1,5 ms
			# de CPU por cuadro en una ráfaga; las que caen se pierden bajo el suelo (viven ≤ 1,15 s).

## JUG-229: un impacto que solo pidió la marca (no rebotó ni perforó) se dibuja solo. Las herramientas lo apagan.
var auto_impacts: bool = true

## Pruebas y medidas.
var ricochets: int = 0
var penetrations: int = 0
var impacts: int = 0
var exits: int = 0
var heat_jets: int = 0


class Fire:
	var id: int
	var vehicle: Node3D
	var local: Vector3
	var intensity: float
	var age: float = 0.0
	var stopping: bool = false
	var fade: float = 1.0
	var phase: float
	## Donde se dibujó en el último cuadro (mundo).
	var last_at: Vector3
	## JUG-236: abertura por donde sale (Opening; -2: sin elegir todavía; -1: ninguna, sale de `local`), ancho propio
	## (m; 0: el de la abertura) y llama de este cuadro.
	var opening: int = -2
	var width: float = 0.0
	var level: float = 0.0


class Cookoff:
	var vehicle: Node3D
	var vents: PackedVector3Array
	var seconds: float
	var age: float = 0.0
	var next_pop: float = 0.0
	var phase: float
	var surge := PackedFloat32Array()
	## JUG-232: cook-off de lo que queda tras la explosión (estallidos en todas direcciones; los chorros arrancan
	## plenos y se achican), dirección de cada chorro (local; cero = hacia arriba con el viento) y ancho relativo.
	var wild: bool = false
	var dirs := PackedVector3Array()
	var widths := PackedFloat32Array()
	## JUG-238: sopletes del anillo: ángulo alrededor de la torreta, edad, vida, largo y cuánto sube (x, y, z, w de
	## cada Vector4 y el quinto en `torch_up`); vida 0: apagado.
	var torches: Array[Vector4] = []
	var torch_up := PackedFloat32Array()
	var torch_acc: float = 0.0


class Blast:
	var center: Vector3
	var radius: float
	var life: float
	var age: float = 0.0
	var phase: float
	## JUG-229: alto del hongo (m; 0: bola chica que casi no sube, la del cohete).
	var rise: float = 0.0
	## JUG-232: bolsas de la bola de fuego grande (dirección xyz y tamaño w relativo al radio); vacía: bola simple.
	var lobes: Array[Vector4] = []
	## JUG-238: caja de la simulación VDB que la dibuja (-1: la bola de siempre).
	var vdb: int = -1
	## JUG-242: variante de simulación (índice en _vdb_mats).
	var vdb_variant: int = 0


## JUG-229: el hongo que forma el humo de la explosión.
class Mushroom:
	var center: Vector3
	var radius: float
	var height: float
	var age: float = 0.0


## JUG-229: humo que sale de un agujero (sigue al vehículo si hay; si no, punto fijo del mundo).
class Vent:
	var vehicle: Node3D
	var local: Vector3
	var normal: Vector3
	var age: float = 0.0
	var amount: float


## JUG-229: un pedazo que vuela (estado en mundo).
class Piece:
	var position: Vector3
	var velocity: Vector3
	var basis: Basis
	var spin: Vector3
	var size: Vector3
	var burn: float
	var age: float = 0.0
	var resting: bool = false
	var rest_age: float = 0.0
	var phase: float
	## JUG-232: forma (DebrisShape) y color (pintura quemada, aluminio pelado, goma, acero de la oruga).
	var shape: int = 0
	var color: Color = Color(0.2, 0.2, 0.19)


var _sparks: EjectaStreaks
var _embers: EjectaStreaks
var _shower: EjectaStreaks
var _photo: MeshInstance3D
var _photo_material: ShaderMaterial
var _photo_strength: float = 0.0
var _photo_frame: int = PHOTO_FRAMES
var _photo_pos: Vector3
var _photo_radius: float = PHOTO_RADIUS_M
## Fuerza máxima que tuvo el destello en el último cuadro dibujado (pruebas).
var photo_last: float = 0.0
## Marcas de este cuadro que esperan su ricochet/penetration/impact: [mundo, normal mundo, calibre, tipo, vehículo,
## punto local, normal local, punto que pidió la simulación (mundo)]. JUG-235: los tres primeros puntos y normales
## son los de la chapa visible.
var _pending: Array[Array] = []
## JUG-235: marcas y efectos sobre la chapa que se ve (no sobre la colisión). Apagado: como antes (pruebas, capturas).
var snap_to_visible: bool = true
## Marcas puestas sobre la chapa visible, sin chapa visible cerca (no se dibujan) y cuánto se movió el punto (m; las
## últimas 256) (pruebas y medida).
var marks_on_surface: int = 0
var marks_off_surface: int = 0
var mark_snap_offsets := PackedFloat32Array()
## Última búsqueda de chapa visible (vehículo, punto, normal, tiro, cuadro) y su resultado.
var _surface_key: Array = []
var _surface_last: Dictionary = {}
## Dónde salieron los ricochet/penetration/impact/heat_jet/exit_spall (mundo), en orden, si `impact_log_on`:
## punto y normal (la salida: su dirección) (pruebas y medida).
var impact_log_on: bool = false
var impact_log := PackedVector3Array()
var _vents: Array[Vent] = []
var _mushrooms: Array[Mushroom] = []
var _pieces: Array[Piece] = []
var _debris: MultiMeshInstance3D
var _debris_ray := PhysicsRayQueryParameters3D.new()
## Cuerpos de restos dados al fluido en el último cuadro (pruebas).
var debris_bodies_last: int = 0
var _flashes: MultiMeshInstance3D
var _flash_material: ShaderMaterial
var _next_flash: int = 0
var _last_flash_at: float = -INF
var _flames: MultiMeshInstance3D
## JUG-238: bola de fuego con datos de simulación (ver VDB_*). `use_vdb_explosion` lo apagan las herramientas para comparar.
var use_vdb_explosion: bool = true
var _vdb_texture: Texture3D
var _vdb_frames: int = 32
var _vdb_span: float = VDB_FIRE_SPAN
var _vdb_material: ShaderMaterial
## JUG-242: variantes cargadas (la 0 es la de siempre): material, cuadros y fracción del lado que ocupa la bola.
var _vdb_mats: Array[ShaderMaterial] = []
var _vdb_frame_counts: PackedInt32Array = []
var _vdb_spans: PackedFloat32Array = []
## JUG-242: variante de la próxima explosión (-1 al azar; capturas y pruebas).
var vdb_variant_next: int = -1
## Variante de la última explosión de simulación (pruebas).
var vdb_variant_last: int = -1
var _vdb_sun: DirectionalLight3D
var _vdb_boxes: Array[MeshInstance3D] = []
var _flame_material: ShaderMaterial
var _flame_count: int = 0
var _flash_lights: Array[OmniLight3D] = []
var _flash_light_age := PackedFloat32Array()
var _next_flash_light: int = 0
var _fire_lights: Array[OmniLight3D] = []
var _fires: Array[Fire] = []
var _next_fire_id: int = 1
var _cookoffs: Array[Cookoff] = []
var _blasts: Array[Blast] = []
var _marks: Dictionary = {}
var _mark_order: Array[Decal] = []
var _glowing: Array[Decal] = []
var _burnt_material: ShaderMaterial
## JUG-273: el vehículo lleva barro en la misma capa (lo pone VehicleMud).
const MUD_META: StringName = &"jug273_mud"
var _now: float = 0.0
var _rng := RandomNumberGenerator.new()
## Pedidos de luz de este cuadro: [posición, energía, prioridad].
var _light_requests: Array[Array] = []
## JUG-232: pedazos con forma (ruedas y tramos de oruga; las chapas van en _debris), onda de choque, luz de la
## explosión, torretas que vuelan y cascos que siguen ardiendo.
var _debris_wheels: MultiMeshInstance3D
var _debris_tracks: MultiMeshInstance3D
var _shock: MeshInstance3D
var _shock_material: ShaderMaterial
var _shock_age: float = INF
## JUG-241: frente de polvo de la onda en curso (ver DUST_RING_*).
var _dust_ring_age: float = INF
var _dust_ring_center: Vector3
var _dust_ring_radius: float = 0.0
var _dust_ring_last_r: float = 0.0
var _dust_ring_color: Color = SmokeFluid.DEFAULT_DUST
var _shock_center: Vector3
var _boom_light: OmniLight3D
var _boom_age: float = INF
var _boom_at: Vector3
var _wreck := VehicleWreckFx.new()
## [{vehicle, fires: Array[int], age}].
var _wrecks: Array[Dictionary] = []
## JUG-232: la torreta de la próxima explosión: -1 al azar (TURRET_TOSS_CHANCE), 0 salta, 1 vuela (herramientas).
var turret_toss_next: int = -1
## JUG-232: viento fijo para las llamas (herramientas; Vector3.INF: el de SmokeWind).
var wind_override: Vector3 = Vector3.INF
## JUG-238: sopletes del anillo dibujados en el último cuadro (pruebas).
var cookoff_torches_last: int = 0
## JUG-236: ancho y alto (m) de la llama de incendio más grande del último cuadro (pruebas).
var fire_flame_max_last: Vector2 = Vector2.ZERO
## JUG-232 (pruebas): diámetro de la última bola de fuego (m) y qué hizo la torreta (-1 nada, 0 saltó, 1 voló).
var fireball_diameter_last: float = 0.0
var turret_tossed_last: int = -1

static var _mark_textures: Array[Texture2D] = []


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.seed = 20261209
	_sparks = _make_streaks("ImpactSparks", 1.6, 0.012)
	_sparks.set_heat_colors(Color(1.0, 0.95, 0.75), Color(1.0, 0.62, 0.2), Color(0.9, 0.28, 0.05))
	_embers = _make_streaks("FireSparks", 0.9, 0.02)
	_embers.set_heat_colors(Color(1.0, 0.85, 0.5), Color(1.0, 0.48, 0.1), Color(0.75, 0.16, 0.02))
	_embers.set_min_pixels(1.2)
	_shower = _make_streaks("MetalSparks", SHOWER_DRAG, 0.011)
	_shower.set_heat_colors(Color(1.0, 0.86, 0.52), Color(1.0, 0.62, 0.22), Color(0.95, 0.32, 0.05))
	_shower.set_min_pixels(SHOWER_MIN_PIXELS)
	_shower.solids = null
	_sparks.set_min_pixels(1.2)
	_make_photo_flash()
	_make_debris()
	_make_explosion_extras()
	# Destellos.
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = FLASH_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _flash_material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_FLASHES
	mm.visible_instance_count = 0
	_flashes = MultiMeshInstance3D.new()
	_flashes.name = "Flashes"
	_flashes.multimesh = mm
	_flashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flashes.visible = false
	_flashes.sorting_offset = SORT_AHEAD_M
	add_child(_flashes)
	# Llamas.
	_flame_material = ShaderMaterial.new()
	_flame_material.shader = FLAME_SHADER
	_flame_material.set_shader_parameter("noise_tex", flame_noise())
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = _flame_material
	var fm := MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.use_custom_data = true
	fm.mesh = box
	fm.instance_count = MAX_FLAMES
	fm.visible_instance_count = 0
	_flames = MultiMeshInstance3D.new()
	_flames.name = "Flames"
	_flames.multimesh = fm
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flames.visible = false
	_flames.sorting_offset = SORT_AHEAD_M
	add_child(_flames)
	for i in MAX_FLASH_LIGHTS:
		_flash_lights.append(_make_light("FlashLight%d" % i, IMPACT_LIGHT_COLOR, 7.0))
		_flash_light_age.append(INF)
	for i in MAX_FIRE_LIGHTS:
		_fire_lights.append(_make_light("FireLight%d" % i, FIRE_LIGHT_COLOR, 16.0))
	_burnt_material = ShaderMaterial.new()
	_burnt_material.shader = BURNT_SHADER
	_burnt_material.set_shader_parameter("noise_tex", SmokeFluid.shared_noise())
	_make_vdb_boxes()


## JUG-238: las cajas de la bola de fuego con datos de simulación (una material y una malla compartidas; cuadro, fundido
## y semilla por instancia). Sin el archivo de la simulación no hay cajas (queda la bola de siempre).
func _make_vdb_boxes() -> void:
	var path := VDB_EXPLOSION_PATH if ResourceLoader.exists(VDB_EXPLOSION_PATH) else VDB_EXPLOSION_FALLBACK
	if not ResourceLoader.exists(path):
		return
	_vdb_texture = load(path) as Texture3D
	if _vdb_texture == null:
		return
	_vdb_frames = int(_vdb_texture.get_meta("frames", 32))
	_vdb_span = float(_vdb_texture.get_meta("fire_span", VDB_FIRE_SPAN))
	_vdb_material = _vdb_variant_material(_vdb_texture, 1.0)
	var material := _vdb_material
	_vdb_mats.append(material)
	_vdb_frame_counts.append(_vdb_frames)
	_vdb_spans.append(_vdb_span)
	for k in VDB_EXTRA_PATHS.size():
		if not ResourceLoader.exists(VDB_EXTRA_PATHS[k]):
			continue
		var extra := load(VDB_EXTRA_PATHS[k]) as Texture3D
		if extra == null:
			continue
		_vdb_mats.append(_vdb_variant_material(extra, VDB_EXTRA_FLAME_SCALE[k]))
		_vdb_frame_counts.append(int(extra.get_meta("frames", 32)))
		_vdb_spans.append(float(extra.get_meta("fire_span", VDB_FIRE_SPAN)))
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material
	for k in VDB_SLOTS:
		var node := MeshInstance3D.new()
		node.name = "VdbExplosion%d" % k
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		node.sorting_offset = SORT_AHEAD_M
		add_child(node)
		_vdb_boxes.append(node)


## JUG-240: el sol de la escena ilumina el humo de la bola (dirección y color, como el humo del fluido).
func _vdb_light_from_sun() -> void:
	if not is_instance_valid(_vdb_sun):
		var found := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
		_vdb_sun = found[0] as DirectionalLight3D if not found.is_empty() else null
		if _vdb_sun == null:
			return
	var c := _vdb_sun.light_color * minf(_vdb_sun.light_energy, 2.0)
	for material in _vdb_mats:
		material.set_shader_parameter("sun_direction", _vdb_sun.global_basis.z.normalized())
		material.set_shader_parameter("sun_color", Vector3(c.r, c.g, c.b))


## JUG-243: pedazos encendidos de la explosión: salen en todas direcciones (más hacia arriba y afuera), arden unos
## segundos, dejan una estela de humo gris oscuro y caen; en el suelo siguen ardiendo un rato (como los glóbulos).
func _blast_firebrands(center: Vector3, ground_y: float) -> void:
	var fx := _impact_nodes()
	for k in BLAST_FIREBRANDS:
		var d := (_random_unit() * 0.9 + Vector3.UP * 0.75).normalized()
		var f := _rng.randf()
		fx.glob(center + d * 0.6, d * lerpf(FIREBRAND_SPEED_M_S.x, FIREBRAND_SPEED_M_S.y, f * f),
			_rng.randf_range(FIREBRAND_BURN_S.x, FIREBRAND_BURN_S.y),
			_rng.randf_range(FIREBRAND_WIDTH_M.x, FIREBRAND_WIDTH_M.y), ground_y,
			FIREBRAND_TRAIL_SCALE if k % 3 != 2 else 1.6)
	for k in BLAST_DARK_BITS:
		var d := (_random_unit() + Vector3.UP * 0.6).normalized()
		var f := _rng.randf()
		fx.coarse.add(center + d * 0.8, d * lerpf(14.0, 50.0, f), _rng.randf_range(1.2, 3.0),
			_rng.randf_range(0.03, 0.07), IMPACT_FRAG_COLOR, 0.0, ground_y)


## JUG-242: material de una variante de simulación (textura, cuadros, capas y escala de llamas).
func _vdb_variant_material(texture: Texture3D, flame_scale: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = VDB_EXPLOSION_SHADER
	material.set_shader_parameter("vdb_tex", texture)
	material.set_shader_parameter("noise_tex", flame_noise())
	material.set_shader_parameter("frames", float(int(texture.get_meta("frames", 32))))
	material.set_shader_parameter("layers", float(texture.get_meta("frame_layers", 64)))
	material.set_shader_parameter("flame_scale", flame_scale)
	return material


## JUG-241: avanza el frente de polvo de la onda: cada cuadro suelta un anillo de polvo bajo donde va el frente.
func _step_dust_ring(delta: float) -> void:
	if _dust_ring_age >= DUST_RING_SECONDS:
		return
	_dust_ring_age += delta
	var grow := (1.0 - exp(-_dust_ring_age / DUST_RING_TAU)) / (1.0 - exp(-DUST_RING_SECONDS / DUST_RING_TAU))
	var r := _dust_ring_radius * lerpf(DUST_RING_FROM, DUST_RING_TO, grow)
	var fluid := _fluid_at(_dust_ring_center, false)
	if fluid == null:
		return
	# Rapidez del frente ahora (m/s): el empuje que le queda al polvo.
	var speed := _dust_ring_radius * (DUST_RING_TO - DUST_RING_FROM) * exp(-_dust_ring_age / DUST_RING_TAU) \
		/ (DUST_RING_TAU * (1.0 - exp(-DUST_RING_SECONDS / DUST_RING_TAU)))
	# Anillos desde donde quedó el frente el cuadro anterior hasta donde está ahora (sin huecos): cada uno con el polvo
	# y el grosor de su distancia (mucho y grueso cerca de la explosión, poco y fino lejos).
	var from := _dust_ring_last_r
	var steps := clampi(ceili((r - from) / DUST_RING_GAP_M), 1, 6)
	for k in steps:
		var rk := lerpf(from, r, float(k + 1) / steps)
		var d := clampf((rk / _dust_ring_radius - DUST_RING_FROM) / (DUST_RING_TO - DUST_RING_FROM), 0.0, 1.0)
		var amount := lerpf(DUST_RING_AMOUNT_NEAR, DUST_RING_AMOUNT_FAR, pow(d, 0.6)) / float(steps) * minf(float(steps), 2.0)
		var size := lerpf(1.5, 0.55, d)
		fluid.add_shock_dust_ring(_dust_ring_center, rk, amount, minf(speed * 0.2, 6.0), _dust_ring_color, size)
	_dust_ring_last_r = r


## JUG-238: caja de simulación libre (-1 si no hay o están todas en uso).
func _free_vdb_slot() -> int:
	for k in _vdb_boxes.size():
		var used := false
		for b in _blasts:
			used = used or b.vdb == k
		if not used:
			return k
	return -1


## JUG-238: bolas de fuego de simulación a la vista (pruebas).
func vdb_blast_count() -> int:
	var n := 0
	for b in _blasts:
		if b.vdb >= 0:
			n += 1
	return n


## JUG-238: dibuja la bola de fuego de simulación: caja con la base en el suelo, cuadro según la edad, fundido al final;
## la luz de la explosión, y el humo del fluido que sigue (entra al final, arriba, donde quedó el humo de la simulación).
func _draw_vdb_blast(b: Blast, t: float, delta: float) -> void:
	var node := _vdb_boxes[b.vdb]
	var variant := clampi(b.vdb_variant, 0, _vdb_mats.size() - 1)
	var frames := _vdb_frame_counts[variant]
	var size := b.radius * 2.0 / _vdb_spans[variant]
	node.material_override = _vdb_mats[variant]
	_vdb_light_from_sun()
	node.global_transform = Transform3D(Basis(Vector3.UP, b.phase).scaled(Vector3.ONE * size),
		b.center + Vector3.UP * (size * 0.5 - 0.3))
	node.visible = true
	# El principio un poco más rápido (crece de golpe), después al paso de la simulación.
	node.set_instance_shader_parameter("frame_pos", minf(pow(t, 0.85) * float(frames - 1), float(frames - 1) - 0.001))
	node.set_instance_shader_parameter("fade", 1.0 - smoothstep(VDB_FADE_FROM, 1.0, t))
	node.set_instance_shader_parameter("seed", fmod(b.phase, 8.0))
	_light_requests.append([b.center + Vector3.UP * size * 0.2, BLAST_LIGHT_ENERGY * (1.0 - t) * (1.0 - t), 3.0])
	var fluid := _fluid_at(b.center, true)
	if fluid != null and t > 0.4:
		var top := b.center + Vector3.UP * size * lerpf(0.3, 0.5, t)
		# Hollín negro (la columna negra de las fotos), casi nada de gris. JUG-244: más (4 → 7) y hasta el final de la bola.
		fluid.add_hot_smoke(top, b.radius * 0.6, 0.15 * delta, 7.0 * delta, 1.0, Vector3.UP * 4.0)


## JUG-234: ruido 3D de las llamas: de gradiente (Perlin), no de valor como el del humo (SmokeFluid.shared_noise),
## cuyas celdas con interpolación lineal se veían como manchas cuadradas («fuego de juego viejo»). Uno solo para todos.
static var _flame_noise_texture: NoiseTexture3D


static func flame_noise() -> NoiseTexture3D:
	if _flame_noise_texture == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_PERLIN
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.frequency = 1.0 / 8.0
		noise.seed = 4321
		_flame_noise_texture = NoiseTexture3D.new()
		_flame_noise_texture.width = 64
		_flame_noise_texture.height = 64
		_flame_noise_texture.depth = 64
		_flame_noise_texture.seamless = true
		_flame_noise_texture.normalize = true
		_flame_noise_texture.noise = noise
	return _flame_noise_texture


func _make_streaks(node_name: String, drag_per_s: float, exposure: float) -> EjectaStreaks:
	var streaks := EjectaStreaks.new()
	streaks.name = node_name
	streaks.solids = solids
	streaks.set_drag(drag_per_s)
	streaks.set_exposure(exposure)
	streaks.sorting_offset = SORT_AHEAD_M
	add_child(streaks)
	return streaks


## JUG-229: el destello tipo flash de foto: un cuadrado que cubre la pantalla (solo visible 1–3 cuadros).
func _make_photo_flash() -> void:
	_photo_material = ShaderMaterial.new()
	_photo_material.shader = PHOTO_FLASH_SHADER
	_photo_material.set_shader_parameter("flash_color", Vector3(PHOTO_COLOR.r, PHOTO_COLOR.g, PHOTO_COLOR.b))
	# Encima de todo lo transparente (humo del fluido, llamas, chispas).
	_photo_material.render_priority = 120
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _photo_material
	_photo = MeshInstance3D.new()
	_photo.name = "PhotoFlash"
	_photo.mesh = quad
	_photo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cubre la pantalla esté donde esté la cámara: que no lo recorte la caja.
	_photo.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	_photo.visible = false
	add_child(_photo)


## JUG-229: los pedazos: cajas escaladas en un MultiMesh (chapas, ruedas, tapas), metal quemado, con sombra.
func _make_debris() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 1.0, 1.0)
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	material.metallic = 0.35
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = material
	_debris = _make_debris_layer("Debris", box)
	# JUG-232: ruedas de rodaje (cilindro de 1 m de diámetro y 1 m de alto, escalado) y tramos de oruga (eslabones).
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.5
	wheel.bottom_radius = 0.5
	wheel.height = 1.0
	wheel.radial_segments = 14
	wheel.rings = 1
	wheel.material = material
	_debris_wheels = _make_debris_layer("DebrisWheels", wheel)
	_debris_tracks = _make_debris_layer("DebrisTracks", _track_mesh(material))
	_debris_ray.collision_mask = DEBRIS_GROUND_MASK


func _make_light(node_name: String, color: Color, light_range: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.light_color = color
	light.omni_range = light_range
	light.shadow_enabled = false
	light.visible = false
	add_child(light)
	return light


# --- Impactos -------------------------------------------------------------------------------
# JUG-231 (docs/tareas/JUG-231.md; dibujos/impactos-en-blindado.PNG): impactos con más realismo y distintos por
# munición. Lo dibuja ArmorImpactFx (bolas de destello con forma y color, chispas finas y gruesas que caen en arcos y
# rebotan en el suelo); acá se decide cuánto y hacia dónde:
# - 12,7 (API): chispa chica naranja blanca (la mezcla incendiaria de la nariz), decenas de chispas, polvillo;
# - 25/30 mm perforante (APDS, AP): chispazo blanco azulado chico y corto, chorro de cientos de chispas en el cono
#   del rebote o de la salida, casi sin fuego, una nube de polvo de metal leve;
# - 25 mm HEI: bola naranja con lóbulos, chispas incendiarias que caen, esquirlas oscuras y bocanada gris clara;
# - rebote: abanico rasante hacia la salida y el trazador que sigue volando con su color;
# - RPG (heat_jet): bola grande, metal fundido, chispas y humo negro gris.
# Sin el tipo (`ammo_kind` -1), se deduce: quemadura (marca 2) de ≥ 20 mm = HEI; < 10 mm bala común; < 20 mm API;
# si no, perforante.

enum ImpactStyle { BALL, API, KINETIC, HEI, HEAT }

## Rayo al suelo de cada impacto (para que las chispas reboten): alcance (m) y capa.
const IMPACT_FLOOR_REACH_M: float = 25.0
const IMPACT_FLOOR_MASK: int = 1
## JUG-239: dorado (las chispas reales se ven como polvo de oro, no blancas).
const IMPACT_SPARK_COLOR: Color = Color(1.0, 0.76, 0.36, 1.0)
const IMPACT_EMBER_COLOR: Color = Color(1.0, 0.62, 0.25, 1.0)
const IMPACT_FRAG_COLOR: Color = Color(0.16, 0.13, 0.11, 0.9)
## Trazador que sigue después del rebote: rojo anaranjado (M791/M792 y API-T), sin enfriarse.
const IMPACT_TRACER_COLOR: Color = Color(1.0, 0.42, 0.18, 1.0)
## Parte de los tiros que llevan trazador (cinta 4:1 del 12,7; el 25 mm es todo -T).
const IMPACT_TRACER_SMALL: float = 0.25
## Colores del flash de foto: perforante y explosivo/incendiario (naranja). JUG-239: el perforante también amarillo
## pálido (con el tonemap fílmico y el glow el blanco frío se veía blanco puro; en el video todos tiñen de amarillo) y
## el núcleo del flash amarillo (IMPACT_PHOTO_CORE_COLOR), no blanco.
const IMPACT_PHOTO_COLD: Color = Color(1.0, 0.84, 0.58)
const IMPACT_PHOTO_CORE: float = 0.35
const IMPACT_PHOTO_CORE_COLOR: Color = Color(1.0, 0.76, 0.36)
## Núcleo del flash de foto de siempre (blanco cálido; explosiones).
const PHOTO_CORE_WHITE: Color = Color(1.0, 0.93, 0.78)
## JUG-239: color de la luz breve de los impactos (tiñe de naranja el suelo y la chapa alrededor, como en el video).
const IMPACT_LIGHT_COLOR: Color = Color(1.0, 0.62, 0.28)
## Desfase de salida de las chispas finas (s): unas salen antes que otras dentro del primer cuadro.
const IMPACT_SPARK_STAGGER_S: float = 0.014


## Cuánto y cómo dibujar un impacto de un estilo y calibre.
class ImpactLook:
	## Bola de destello: diámetro (m), duración (s), calor (0 perforante, 1 explosivo).
	var ball_m: float = 0.3
	var ball_s: float = 0.04
	var warmth: float = 0.5
	## Chispas finas, gruesas (incendiarias, metal) y esquirlas oscuras; rapidez típica de las finas (m/s).
	var fine: int = 0
	var coarse: int = 0
	var frags: int = 0
	var speed: float = 30.0
	## Luz breve (energía) y flash de foto (fuerza).
	var light: float = 0.0
	var photo: float = 0.0
	## Bocanada en el fluido: radio (m; 0 sin), humo claro, hollín; puede abrir un volumen.
	var puff_m: float = 0.0
	var puff_smoke: float = 0.0
	var puff_soot: float = 0.0
	var puff_opens: bool = false
	## JUG-233: glóbulos de metal fundido o carga incendiaria (como fósforo blanco) y lenguas de fuego de la bola.
	var globs: int = 0
	var tongues: int = 0


var _impact_fx: ArmorImpactFx
var _impact_ray := PhysicsRayQueryParameters3D.new()
## Último estilo dibujado (pruebas).
var impact_style_last: int = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_READY:
		_impact_nodes()


## El nodo de dibujo de los impactos (se crea una vez).
func _impact_nodes() -> ArmorImpactFx:
	if _impact_fx == null:
		_impact_fx = ArmorImpactFx.new()
		_impact_fx.trail_sink = _glob_trail
		add_child(_impact_fx)
	return _impact_fx


## Dibujo de los impactos (pruebas y herramientas).
func impact_fx() -> ArmorImpactFx:
	return _impact_nodes()


## Estilo de un impacto de `caliber_mm` con munición `ammo_kind` (ArmorPenetration.Kind; -1 sin saber) y la marca
## que pidió la simulación en ese punto (`mark`: la de _claim, puede estar vacía).
static func impact_style(caliber_mm: float, ammo_kind: int, mark_kind: int = -1) -> int:
	match ammo_kind:
		ArmorPenetration.Kind.BALL, ArmorPenetration.Kind.FRAGMENT:
			return ImpactStyle.BALL
		ArmorPenetration.Kind.AP:
			return ImpactStyle.API if caliber_mm < 20.0 else ImpactStyle.KINETIC
		ArmorPenetration.Kind.APDS:
			return ImpactStyle.KINETIC
		ArmorPenetration.Kind.HEI:
			return ImpactStyle.HEI
		ArmorPenetration.Kind.HEAT:
			return ImpactStyle.HEAT
	if mark_kind == MarkKind.SCORCH and caliber_mm >= 20.0:
		return ImpactStyle.HEI
	if caliber_mm < 10.0:
		return ImpactStyle.BALL
	if caliber_mm < 20.0:
		return ImpactStyle.API
	return ImpactStyle.KINETIC


static func impact_look(style: int, caliber_mm: float) -> ImpactLook:
	var look := ImpactLook.new()
	var s := maxf(caliber_mm, 5.0) / 25.0
	match style:
		ImpactStyle.BALL:
			look.ball_m = 0.22
			look.ball_s = 0.03
			look.warmth = 0.55
			look.fine = 12
			look.speed = 22.0
			look.photo = photo_strength(caliber_mm) * 0.5
		ImpactStyle.API:
			# Mezcla incendiaria de la nariz: chispa naranja blanca chica que marca el impacto.
			look.ball_m = 1.0 * sqrt(caliber_mm / 12.7)
			look.ball_s = 0.06
			look.warmth = 0.8
			look.fine = 80
			look.coarse = 7
			look.speed = 30.0
			look.light = 3.5
			look.photo = photo_strength(caliber_mm)
			look.puff_m = 0.25
			look.puff_smoke = 0.06
			look.puff_soot = 0.0
			look.globs = 2
		ImpactStyle.KINETIC:
			# Perforante: chispazo blanco azulado chico y corto; muchas chispas rápidas; casi sin fuego.
			# JUG-240: 0,85 → 1,3 m (al lado del video se perdía).
			look.ball_m = 1.3 * sqrt(s)
			look.ball_s = 0.06
			look.warmth = 0.3
			# JUG-239: las mismas chispas que antes (más costaban más de 1,5 ms por impacto en la CPU).
			look.fine = mini(roundi(190.0 * s), 260)
			look.coarse = roundi(10.0 * s)
			look.speed = 34.0
			look.light = 6.0
			look.photo = photo_strength(caliber_mm) * 0.8
			look.puff_m = 0.4
			look.puff_smoke = 0.22
			look.puff_soot = 0.01
			look.puff_opens = true
		ImpactStyle.HEI:
			# Explosivo incendiario: bola naranja con lóbulos, pedacitos incendiarios, esquirlas y bocanada gris clara.
			# JUG-233: contra metal casi no hay humo (ni tierra ni polvo): algo de humo claro del explosivo, chico y breve;
			# más fuego (bola naranja con lenguas, más duradera), más chispas y glóbulos fundidos.
			# JUG-239 (video real, logs/jug237/referencia_video): destello más corto (1–3 cuadros de video y una cola),
			# muchas más chispas finas doradas (polvo de oro), menos pedacitos gruesos, y una bocanada gris oscura chica
			# que queda unos segundos (no humo claro).
			# JUG-240 (de nuevo con el video, vista de dron): la bola es de 3–5 m (medio BMP), alumbra la nieve varios
			# metros, las chispas cubren un área del tamaño del vehículo, quedan pedacitos ardiendo y el humo oscuro se
			# junta en una estela: bola 2,2 → 3,6 m, más luz, chispas más rápidas y gruesas, más pedacitos y más hollín.
			look.ball_m = 3.6 * sqrt(s)
			look.ball_s = 0.18
			look.warmth = 1.0
			look.fine = 260
			look.coarse = 55
			look.frags = 18
			look.speed = 40.0
			look.light = 32.0
			look.photo = photo_strength(caliber_mm) * 1.6
			look.puff_m = 0.95
			look.puff_smoke = 0.06
			look.puff_soot = 2.2
			# Cerca de la cámara abre un volumen: las estelas de los glóbulos se dibujan en él.
			look.puff_opens = true
			look.globs = 12
			look.tongues = 3
		_:
			look.ball_m = 3.8
			look.ball_s = 0.11
			look.warmth = 1.0
			look.fine = 170
			look.frags = 20
			look.speed = 38.0
			look.photo = PHOTO_HEAT
	return look


## Rebote de un proyectil de `caliber_mm` en `point` (normal `normal`), que llegó por `in_dir` y sale por
## `out_dir`. JUG-231: chispazo chico en el contacto (blanco azulado el perforante, naranja blanco el 12,7), abanico
## rasante de chispas finas hacia la salida (pegado a la placa, se abre y cae), unas pocas que salpican hacia afuera,
## pedacitos gruesos, el trazador que sigue volando con su color y un poco de polvo de metal.
func ricochet(point: Vector3, normal: Vector3, in_dir: Vector3, out_dir: Vector3, caliber_mm: float,
		ammo_kind: int = -1) -> void:
	if not enabled or not is_inside_tree():
		return
	var mark := _claim(point)
	if not mark.is_empty():
		point = mark[0]
		normal = mark[1]
	ricochets += 1
	if impact_log_on:
		impact_log.append_array(PackedVector3Array([point, normal]))
	var n := _unit(normal, Vector3.UP)
	var out := _unit(out_dir, in_dir.bounce(n) if in_dir.length_squared() > 0.0001 else n)
	var style := impact_style(caliber_mm, ammo_kind, int(mark[3]) if not mark.is_empty() else -1)
	impact_style_last = style
	var look := impact_look(style, caliber_mm)
	var fx := _impact_nodes()
	var floor_y := _impact_floor(point)
	fx.fireball(point + n * 0.05 + out * look.ball_m * 0.15, look.ball_m * 0.8, look.ball_s * 0.8, minf(look.warmth, 0.5),
		1.0, _rng.randf_range(0.0, 100.0))
	_photo_flash(point + n * 0.2, look.photo * 0.6, 1.0, _impact_photo_color(look), IMPACT_PHOTO_CORE, false, IMPACT_PHOTO_CORE_COLOR)
	_impact_light(point + n * 0.5, look.light * 0.7)
	_impact_sparks(point + n * 0.03, n, out, 0.32, 0.85, roundi(look.fine * 0.85), look.speed * 1.3, floor_y)
	_impact_sparks(point + n * 0.03, n, n, 0.9, 0.0, roundi(look.fine * 0.15), look.speed * 0.6, floor_y)
	_impact_embers(point + n * 0.04, n, (out + n * 0.4).normalized(), 0.6, roundi(look.coarse * 0.6), 9.0, floor_y)
	# El proyectil desviado con su trazador: sigue volando (frena el aire), con su color, y se pierde.
	var tracer := caliber_mm >= 20.0 or _rng.randf() < IMPACT_TRACER_SMALL
	if tracer:
		var size := clampf(caliber_mm / 12.7, 0.6, 3.0)
		var tracer_dir := (out + n * _rng.randf_range(0.0, 0.25) + _random_unit() * 0.08).normalized()
		_sparks.add(point + n * 0.05, tracer_dir * _rng.randf_range(160.0, 260.0), _rng.randf_range(0.45, 0.8),
			0.04 * sqrt(size), IMPACT_TRACER_COLOR, 0.0)
	_impact_puff(point, n, look, 0.4)


## Perforación de un proyectil de `caliber_mm` en `point` (normal `normal`, dirección `dir`). JUG-231: chispazo de
## la entrada según la munición, salpicadura de chispas de la cara de entrada (entre la normal y el reflejo del
## tiro) que caen, polvo de metal; sigue el humo que sale del agujero VENT_SECONDS (sigue al vehículo de la marca).
func penetration(point: Vector3, normal: Vector3, dir: Vector3, caliber_mm: float, ammo_kind: int = -1) -> void:
	if not enabled or not is_inside_tree():
		return
	var mark := _claim(point)
	if not mark.is_empty():
		point = mark[0]
		normal = mark[1]
	penetrations += 1
	if impact_log_on:
		impact_log.append_array(PackedVector3Array([point, normal]))
	var d := _unit(dir, Vector3.FORWARD)
	var n := _unit(normal, -d)
	var size := clampf(caliber_mm / 12.7, 0.6, 3.0)
	var style := impact_style(caliber_mm, ammo_kind, int(mark[3]) if not mark.is_empty() else -1)
	impact_style_last = style
	var look := impact_look(style, caliber_mm)
	var fx := _impact_nodes()
	var floor_y := _impact_floor(point)
	if style == ImpactStyle.HEI:
		_hei_burst(point, n, d, look, floor_y)
	else:
		fx.fireball(point + n * 0.08, look.ball_m, look.ball_s, look.warmth, 1.1, _rng.randf_range(0.0, 100.0))
		_photo_flash(point + n * 0.3, look.photo, 1.0, _impact_photo_color(look), IMPACT_PHOTO_CORE, false, IMPACT_PHOTO_CORE_COLOR)
		_impact_light(point + n * 0.6, look.light)
		var axis := (n * 0.6 + d.bounce(n) * 0.4).normalized()
		_impact_sparks(point + n * 0.03, n, axis, 0.75, 0.0, roundi(look.fine * 0.75), look.speed, floor_y)
		_impact_embers(point + n * 0.04, n, n, 0.8, look.coarse, 8.0, floor_y)
		_impact_puff(point, n, look, 0.7)
	# Un autocañón (≥ 20 mm) cerca de la cámara puede abrir un volumen de humo (su explosión o su boca ya suelen abrir
	# uno); el 12,7 usa uno activo: un volumen entero por el humo de un agujero chico no vale lo que cuesta (~1,5 ms).
	var fluid := _fluid_at(point, caliber_mm >= 20.0 and _near_camera(point, VENT_NEW_VOLUME_M))
	if fluid != null:
		# JUG-240: más oscuro (hollín de la pintura y la carga; en el video el humo de los agujeros es gris oscuro).
		fluid.add_hot_smoke(point + n * 0.35, 0.5 + 0.1 * size, 0.18, 0.9 * size, 0.7, n * 2.5)
	_add_vent(mark, point, n, 0.6 + 0.4 * size)


## JUG-229: impacto que no perfora ni rebota (el proyectil se rompe o se aplasta contra la chapa, o la carga del 25 mm
## revienta afuera). Lo dibuja solo si la simulación pidió solo la marca (`auto_impacts`). JUG-231: según la
## munición: HEI = bola naranja, pedacitos incendiarios, esquirlas y bocanada gris; perforante = chispazo blanco y
## chorro de chispas en el cono del reflejo; 12,7 = chispa chica y polvillo.
func impact(point: Vector3, normal: Vector3, dir: Vector3, caliber_mm: float, ammo_kind: int = -1) -> void:
	if not enabled or not is_inside_tree():
		return
	var mark := _claim(point)
	if not mark.is_empty():
		point = mark[0]
		normal = mark[1]
	impacts += 1
	if impact_log_on:
		impact_log.append_array(PackedVector3Array([point, normal]))
	var d := _unit(dir, Vector3.FORWARD)
	var n := _unit(normal, -d)
	var style := impact_style(caliber_mm, ammo_kind, int(mark[3]) if not mark.is_empty() else -1)
	impact_style_last = style
	var look := impact_look(style, caliber_mm)
	var floor_y := _impact_floor(point)
	if style == ImpactStyle.HEI:
		_hei_burst(point, n, d, look, floor_y)
		return
	var fx := _impact_nodes()
	fx.fireball(point + n * 0.08, look.ball_m, look.ball_s, look.warmth, 1.0, _rng.randf_range(0.0, 100.0))
	_photo_flash(point + n * 0.3, look.photo, 1.0, _impact_photo_color(look), IMPACT_PHOTO_CORE, false, IMPACT_PHOTO_CORE_COLOR)
	_impact_light(point + n * 0.6, look.light)
	# El proyectil se rompe contra la chapa: las chispas salen en un cono ancho entre la normal y el reflejo.
	var axis := (n * 0.45 + d.bounce(n) * 0.55).normalized()
	_impact_sparks(point + n * 0.03, n, axis, 0.8, 0.0, look.fine, look.speed, floor_y)
	_impact_embers(point + n * 0.04, n, n, 0.85, look.coarse, 8.0, floor_y)
	_impact_puff(point, n, look, 1.0)


## JUG-229: salida de un proyectil que atravesó el vehículo, en `point` (mundo) yendo hacia `dir`. JUG-231: chorro
## de chispas finas en un cono estrecho hacia adelante (la chapa se abre hacia afuera), esquirlas al rojo más lentas
## que caen, chispazo chico y una bocanada. No marca (la marca la pide la simulación con add_mark).
func exit_spall(point: Vector3, dir: Vector3, caliber_mm: float, ammo_kind: int = -1) -> void:
	if not enabled or not is_inside_tree():
		return
	# JUG-235: sobre la chapa visible de la salida (la marca de la salida llega justo antes).
	var mark := _claim(point)
	if not mark.is_empty():
		point = mark[0]
	exits += 1
	if impact_log_on:
		impact_log.append_array(PackedVector3Array([point, dir]))
	var d := _unit(dir, Vector3.FORWARD)
	var size := clampf(caliber_mm / 12.7, 0.6, 3.0)
	var look := impact_look(impact_style(caliber_mm, ammo_kind), caliber_mm)
	var fx := _impact_nodes()
	var floor_y := _impact_floor(point)
	fx.fireball(point + d * 0.1, look.ball_m * 0.8, 0.04, 0.35, 0.9, _rng.randf_range(0.0, 100.0))
	_photo_flash(point + d * 0.3, photo_strength(caliber_mm) * 0.5, 1.0, PHOTO_COLOR, IMPACT_PHOTO_CORE, false, IMPACT_PHOTO_CORE_COLOR)
	_impact_sparks(point + d * 0.05, d, d, 0.42, 0.0, maxi(roundi(look.fine * 0.8), 60), look.speed * 1.4, floor_y)
	# Esquirlas grandes de la chapa, al rojo, más lentas.
	_impact_embers(point + d * 0.05, d, d, 0.5, roundi(6 * size), 18.0, floor_y)
	var fluid := _fluid_at(point, false)
	if fluid != null:
		fluid.add_hot_smoke(point + d * 0.4, 0.45, 0.4, 0.2 * size, 0.6, d * 4.0)


## JUG-229: impacto de un cohete de carga hueca (RPG-7, HEAT) en `point` (mundo, normal `normal`) que viene hacia
## `dir`; `standoff_m`: distancia a la chapa a la que revienta (0 contra la chapa; ~0,3–0,5 m con jaula). Fogonazo
## enorme de la carga, bola de fuego chica (no un hongo), el chorro que entra (trazos rapidísimos hacia `dir`),
## salpicadura de metal fundido hacia afuera (gotas naranja blancas que caen) y humo negro gris. La perforación y la
## marca las resuelve la simulación (penetration/exit_spall/add_mark). JUG-231: el fogonazo es una bola con forma
## (no el destello con rayos), las chispas caen y rebotan en el suelo, y sale un chorro corto de chispas por el
## agujero hacia adentro.
## JUG-293: chispas de una llanta que raspa el suelo duro en `ground` con el vehículo a `velocity`.
func rim_sparks(ground: Vector3, velocity: Vector3) -> void:
	var speed := velocity.length()
	if speed < 0.5 or not _near_camera(ground, RIM_SPARKS_REACH_M):
		return
	var fx := _impact_nodes()
	var back := -velocity / speed
	for k in clampi(roundi(speed), 2, 8):
		var d := (back * 0.6 + _random_unit() * 0.45 + Vector3.UP * 0.35).normalized()
		var life := _rng.randf_range(0.15, 0.5)
		fx.fine.add(ground + Vector3.UP * 0.03, velocity * 0.4 + d * _rng.randf_range(2.0, 5.0 + speed), life, _rng.randf_range(0.006, 0.013),
			IMPACT_SPARK_COLOR, life * 0.9, ground.y)


## JUG-293: una goma revienta en `at`: soplido corto de polvo y goma (el aire a presión). `with_air`: tenía aire o goma entera.
func tire_burst(at: Vector3, with_air: bool) -> void:
	var fluid := _fluid_at(at, _near_camera(at, VENT_NEW_VOLUME_M))
	if fluid == null:
		return
	fluid.add_hot_smoke(at, 0.55, 0.3 if with_air else 0.12, 0.05, 0.1, Vector3.UP * 0.6, 3.5 if with_air else 1.0)


## JUG-253: el motor dañado falla (tose): bocanada de humo oscuro por el escape `exhaust` (mundo), hacia arriba y
## atrás. Solo en un volumen de humo ya abierto cerca de la cámara (no vale abrir uno por esto).
func engine_sputter(exhaust: Vector3, back: Vector3) -> void:
	var fluid := _fluid_at(exhaust, _near_camera(exhaust, VENT_NEW_VOLUME_M))
	if fluid == null:
		return
	fluid.add_hot_smoke(exhaust + Vector3.UP * 0.2, 0.35, 0.12, 0.5, 0.6, Vector3.UP * 2.2 + back * 1.2)


func heat_jet(point: Vector3, normal: Vector3, dir: Vector3, standoff_m: float, with_ball: bool = true) -> void:
	if not enabled or not is_inside_tree():
		return
	var mark := _claim(point)
	if not mark.is_empty():
		point = mark[0]
		normal = mark[1]
	heat_jets += 1
	if impact_log_on:
		impact_log.append_array(PackedVector3Array([point, normal]))
	impact_style_last = ImpactStyle.HEAT
	var d := _unit(dir, Vector3.FORWARD)
	var n := _unit(normal, -d)
	var at := point - d * maxf(standoff_m, 0.0) + n * 0.1
	var look := impact_look(ImpactStyle.HEAT, 93.0)
	var fx := _impact_nodes()
	var floor_y := _impact_floor(point)
	fx.fireball(at, look.ball_m, look.ball_s, 1.0, 1.5, _rng.randf_range(0.0, 100.0))
	fx.fireball(at + n * 0.5, look.ball_m * 0.65, look.ball_s * 2.2, 0.95, 0.8, _rng.randf_range(0.0, 100.0), 0.03)
	_photo_flash(at + n * 0.3, PHOTO_HEAT, 2.0)
	_flash_light(at + n * 0.8, PHOTO_LIGHT_ENERGY * PHOTO_HEAT, PHOTO_LIGHT_RANGE_M * 1.8)
	# Bola de fuego chica de la carga (~1,3 m), casi sin subir.
	var b := Blast.new()
	b.center = at + n * 0.3
	b.radius = 1.3
	b.life = 0.55
	b.phase = _rng.randf_range(0.0, 50.0)
	if with_ball:
		_blasts.append(b)
	# El chorro: trazos rapidísimos hacia adentro (se ven un cuadro entrando por la chapa). Sin choques (_shower): a
	# 400–900 m/s el barrido cruzaba muchos trozos de lo sólido.
	for k in 10:
		var s := (d + _random_unit() * 0.04).normalized()
		_shower.add(at, s * _rng.randf_range(400.0, 900.0), 0.03, 0.06, Color(1.0, 0.95, 0.85, 1.0), 0.03)
	# Chorro corto de chispas que entra por el agujero (el metal de la chapa que arrastra el chorro).
	_impact_sparks(point, -d, d, 0.12, 0.0, 30, 60.0, -INF)
	# Salpicadura de metal fundido: gotas gruesas, al rojo blanco, hacia afuera de la chapa y que caen.
	for k in 80:
		var s := (n * 0.8 - d * 0.3 + _random_unit() * 0.75).normalized()
		if s.dot(n) < 0.1:
			s = (s + n * 0.4).normalized()
		var f := _rng.randf()
		var life := _rng.randf_range(0.6, 1.6)
		_embers.add(at, s * lerpf(4.0, 26.0, f * f), life, _rng.randf_range(0.035, 0.07), Color(1.0, 0.7, 0.3, 1.0), life)
	_impact_sparks(at, n, n, 1.0, 0.0, look.fine, look.speed, floor_y)
	_impact_frags(at, n, n, 0.9, look.frags, floor_y)
	var fluid := _fluid_at(at, true)
	if fluid != null:
		# Negro gris: mucho hollín (la carga y la pintura que arde) y algo de humo claro.
		fluid.add_hot_smoke(at + n * 0.7, 1.1, 0.5, 2.6, 1.7, n * 3.0 + Vector3.UP * 1.5)
		for k in 5:
			var out := (n * 0.6 + _random_unit()).normalized()
			fluid.add_hot_smoke(at + n * 0.5 + out * 0.8, 0.7, 0.3, 1.0, 1.2, out * 5.0)


## JUG-231: estallido de un HEI de 25 mm contra la chapa (los dibujos/impactos-en-blindado.PNG, cuadros 1–3 en chico):
## bola naranja con lóbulos y una segunda que sube un poco, chispas finas en media esfera, pedacitos incendiarios que
## caen en arcos y rebotan, esquirlas oscuras rápidas y una bocanada gris clara que queda flotando (la lleva el viento).
func _hei_burst(point: Vector3, n: Vector3, d: Vector3, look: ImpactLook, floor_y: float) -> void:
	var fx := _impact_nodes()
	var at := point + n * 0.12
	fx.fireball(at, look.ball_m, look.ball_s, 1.0, 1.1, _rng.randf_range(0.0, 100.0))
	fx.fireball(at + n * look.ball_m * 0.25 + Vector3.UP * 0.2, look.ball_m * 0.8, look.ball_s * 1.8, 0.9, 0.6,
		_rng.randf_range(0.0, 100.0), 0.03)
	_photo_flash(at + n * 0.3, look.photo, 1.0, PHOTO_COLOR, IMPACT_PHOTO_CORE, false, IMPACT_PHOTO_CORE_COLOR)
	_impact_light(at + n * 0.6, look.light)
	var axis := (n * 0.8 + d.bounce(n) * 0.2).normalized()
	_impact_sparks(at, n, axis, 1.0, 0.0, look.fine, look.speed, floor_y)
	# Pedacitos de la carga incendiaria: más lentos, gruesos y duraderos, suben un poco y caen.
	_impact_embers(at, n, (n + Vector3.UP * 0.3).normalized(), 0.95, look.coarse, 18.0, floor_y, 1.6)
	_impact_frags(at, n, axis, 0.8, look.frags, floor_y)
	# JUG-240: nube de chispas doradas gruesas (las finas de 1–2 px se pierden de lejos; en el video la lluvia de
	# puntos dorados cubre un área del tamaño del vehículo y se sigue viendo medio segundo).
	_impact_gold(at, n, axis, roundi(look.fine * 0.8), look.speed * 0.55, floor_y)
	_impact_tongues(at, n, look)
	_impact_globs(point, n, look.globs, floor_y)
	_impact_puff(point, n, look, 1.0)


## JUG-233: lenguas de fuego de la bola del HEI: bolas más chicas que salen hacia afuera de la chapa en distintas
## direcciones, un poco después y duran algo más (la bola no es redonda: tiene brazos).
func _impact_tongues(at: Vector3, n: Vector3, look: ImpactLook) -> void:
	var fx := _impact_nodes()
	for k in look.tongues:
		var out := (n * 0.7 + _random_unit()).normalized()
		if out.dot(n) < 0.1:
			out = (out + n * 0.6).normalized()
		var reach := look.ball_m * _rng.randf_range(0.18, 0.32)
		fx.fireball(at + out * reach, look.ball_m * _rng.randf_range(0.5, 0.7), look.ball_s * _rng.randf_range(1.1, 1.6),
			1.0, 0.9, _rng.randf_range(0.0, 100.0), _rng.randf_range(0.01, 0.05))


## JUG-233: glóbulos de metal fundido y de carga incendiaria (como pedazos de fósforo blanco): la mayoría salen en
## arcos con estelita de humo claro y caen (en el suelo arden un poco más); un par queda pegado a la chapa ardiendo.
func _impact_globs(point: Vector3, n: Vector3, count: int, floor_y: float) -> void:
	if count <= 0:
		return
	var fx := _impact_nodes()
	var stuck := mini(2, count / 4)
	for k in stuck:
		var side := _random_unit()
		side = (side - n * side.dot(n)).normalized()
		fx.fireball(point + n * 0.04 + side * _rng.randf_range(0.05, 0.35), _rng.randf_range(0.12, 0.2),
			_rng.randf_range(2.0, 4.0), 1.0, 0.6, _rng.randf_range(0.0, 100.0))
	for k in count - stuck:
		var d := (n * 0.9 + Vector3.UP * 0.35 + _random_unit() * 0.8).normalized()
		if d.dot(n) < 0.1:
			d = (d + n * 0.5).normalized()
		fx.glob(point + n * 0.05, d * _rng.randf_range(5.0, 15.0), _rng.randf_range(1.4, 3.2),
			_rng.randf_range(0.03, 0.05), floor_y)


## JUG-233: estelita de humo claro fino de un glóbulo que vuela (solo en un volumen activo).
## JUG-243: `scale` > 1 (pedazos encendidos de la explosión): estela más gruesa, gris oscura con hollín.
func _glob_trail(at: Vector3, velocity: Vector3, scale: float = 1.0) -> void:
	var fluid := _fluid_at(at, false)
	if fluid != null:
		# JUG-244: la de los pedazos de la explosión casi toda hollín (era gris: rayas claras que quedaban flotando).
		if scale <= 1.0:
			fluid.add_hot_smoke(at, 0.16, 0.12, 0.0, 0.2, velocity * 0.15)
		else:
			fluid.add_hot_smoke(at, 0.16 * scale, 0.02 * scale, 0.32 * scale, 0.2, velocity * 0.15)


## Chispas finas: `count` en un cono alrededor de `axis` (apertura `spread`: 0 recto, ~1 media esfera) sin entrar en
## la chapa (normal `n`); `flat` (0–1) las aplasta contra la chapa (rebote rasante). Rapidez repartida log-normal
## alrededor de `speed` (la mayoría lentas, unas pocas muy rápidas), vidas cortas y muy distintas.
func _impact_sparks(at: Vector3, n: Vector3, axis: Vector3, spread: float, flat: float, count: int, speed: float,
		floor_y: float) -> void:
	var fx := _impact_nodes()
	for k in count:
		var d := (axis + _random_unit() * spread).normalized()
		var into := d.dot(n)
		if into < 0.03:
			d = (d + n * (0.03 - into) * 1.3).normalized()
		elif flat > 0.0:
			d = (d - n * into * flat).normalized()
		var v := clampf(speed * exp(_rng.randfn(0.0, 0.7)), 3.0, speed * 4.5)
		var f := _rng.randf()
		# JUG-239: las lentas quedan más (polvo de oro que flota un instante y cae).
		var life := lerpf(0.12, 0.85, f * f) + 0.15 * minf(v / (speed * 3.0), 1.0)
		# Salen de toda la mancha del impacto y en instantes un poco distintos (no todas del mismo punto: estrella).
		var from := at + _random_unit() * 0.05 + d * v * _rng.randf() * IMPACT_SPARK_STAGGER_S
		# JUG-239: el desfase no la deja nacer bajo el suelo (con 300+ chispas rápidas pasaba: caía sin rebotar).
		if from.y < floor_y + 0.02:
			from = at
		fx.fine.add(from, d * v, life, _rng.randf_range(0.006, 0.016), IMPACT_SPARK_COLOR, life * 0.95, floor_y)


## Chispas gruesas (pedacitos incendiarios, metal al rojo): `count` en un cono, rapidez hasta `speed`, vida larga;
## `heat_scale` alarga el brillo.
func _impact_embers(at: Vector3, n: Vector3, axis: Vector3, spread: float, count: int, speed: float, floor_y: float,
		heat_scale: float = 1.0) -> void:
	var fx := _impact_nodes()
	for k in count:
		var d := (axis + _random_unit() * spread).normalized()
		if d.dot(n) < 0.05:
			d = (d + n * 0.4).normalized()
		# JUG-240: algunos quedan ardiendo en el suelo un buen rato (en el video siguen brillando alrededor).
		var life := _rng.randf_range(0.5, 1.3) * heat_scale * (2.5 if _rng.randf() < 0.25 else 1.0)
		fx.coarse.add(at, d * speed * _rng.randf_range(0.3, 1.0), life, _rng.randf_range(0.018, 0.034),
			IMPACT_EMBER_COLOR, life * 0.9, floor_y)


## JUG-240: chispas doradas gruesas y visibles de lejos: `count` en media esfera alrededor de `axis`, rapidez
## repartida (muchas lentas que forman la nube y unas rápidas que se alejan), vida de 0,3 a 1,1 s.
func _impact_gold(at: Vector3, n: Vector3, axis: Vector3, count: int, speed: float, floor_y: float) -> void:
	var fx := _impact_nodes()
	for k in count:
		var d := (axis + _random_unit() * 1.1).normalized()
		if d.dot(n) < 0.05:
			d = (d + n * 0.5).normalized()
		var f := _rng.randf()
		var life := _rng.randf_range(0.35, 1.3)
		fx.coarse.add(at + _random_unit() * 0.15, d * speed * lerpf(0.2, 1.7, f * f), life,
			_rng.randf_range(0.016, 0.03), IMPACT_SPARK_COLOR, life, floor_y)


## Esquirlas oscuras rápidas (cuerpo del proyectil explosivo): trazos grises que salen y caen.
func _impact_frags(at: Vector3, n: Vector3, axis: Vector3, spread: float, count: int, floor_y: float) -> void:
	var fx := _impact_nodes()
	for k in count:
		var d := (axis + _random_unit() * spread).normalized()
		if d.dot(n) < 0.05:
			d = (d + n * 0.4).normalized()
		fx.coarse.add(at, d * _rng.randf_range(35.0, 80.0), _rng.randf_range(0.2, 0.45), _rng.randf_range(0.012, 0.02),
			IMPACT_FRAG_COLOR, 0.0, floor_y)


## Bocanada de humo o polvo del impacto en el fluido (`scale` de la del estilo): sale de la chapa, sube apenas y la
## lleva el viento. El 12,7 solo usa un volumen activo.
func _impact_puff(point: Vector3, n: Vector3, look: ImpactLook, scale: float) -> void:
	if look.puff_m <= 0.0 or scale <= 0.0:
		return
	var fluid := _fluid_at(point, look.puff_opens and _near_camera(point, VENT_NEW_VOLUME_M))
	if fluid == null:
		return
	var r := look.puff_m * sqrt(scale)
	fluid.add_hot_smoke(point + n * r * 0.7, r, look.puff_smoke * scale, look.puff_soot * scale, 0.45,
		n * 2.2 + Vector3.UP * 0.5)
	if look.puff_m >= 0.8:
		# El HEI: lóbulos que salen hacia los costados (no una bola redonda).
		for k in 3:
			var out := (n * 0.5 + _random_unit()).normalized()
			fluid.add_hot_smoke(point + n * 0.4 + out * r * 0.6, r * 0.6, look.puff_smoke * 0.4 * scale,
				look.puff_soot * 0.5 * scale, 0.35, out * 3.0)


## Luz breve del impacto (una de las MAX_FLASH_LIGHTS): no le quita la luz a algo más fuerte que siga encendido.
func _impact_light(at: Vector3, energy: float) -> void:
	if energy <= 0.0:
		return
	var i := _next_flash_light
	if _flash_light_age[i] < FLASH_LIGHT_SECONDS and float(_flash_lights[i].get_meta("energy", 0.0)) > energy * 2.0:
		return
	_flash_light(at, energy, 4.0 + sqrt(energy) * 1.6)


## Altura del suelo bajo `point` (un rayo; -INF si no hay): las chispas rebotan ahí en vez de atravesarlo.
func _impact_floor(point: Vector3) -> float:
	if not is_inside_tree():
		return -INF
	_impact_ray.from = point + Vector3.UP * 0.05
	_impact_ray.to = point + Vector3.DOWN * IMPACT_FLOOR_REACH_M
	_impact_ray.collision_mask = IMPACT_FLOOR_MASK
	var hit := get_world_3d().direct_space_state.intersect_ray(_impact_ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


func _impact_photo_color(look: ImpactLook) -> Color:
	return IMPACT_PHOTO_COLD.lerp(PHOTO_COLOR, look.warmth)


## JUG-229: chispas del metal contra metal de un impacto de `caliber_mm` (las de _metal_shower; pruebas y capturas).
static func shower_count(caliber_mm: float) -> int:
	if caliber_mm <= 12.7:
		return maxi(roundi(SHOWER_SPARKS_SMALL * caliber_mm / 12.7), 8)
	var t := (caliber_mm - 12.7) / (25.0 - 12.7)
	return mini(roundi(lerpf(SHOWER_SPARKS_SMALL, SHOWER_SPARKS_LARGE, t)), roundi(SHOWER_SPARKS_LARGE * 1.25))


## JUG-229: fuerza del destello tipo flash de foto de un impacto de `caliber_mm`.
static func photo_strength(caliber_mm: float) -> float:
	if caliber_mm <= 12.7:
		return PHOTO_SMALL * clampf(caliber_mm / 12.7, 0.4, 1.0)
	return minf(lerpf(PHOTO_SMALL, PHOTO_LARGE, (caliber_mm - 12.7) / (25.0 - 12.7)), PHOTO_LARGE * 1.5)


## JUG-229: `count` chispas en semiesfera desde la superficie (normal `n`), muchas casi rasantes y unas pocas muy
## rápidas que llegan a decenas de metros (como dibujos/impactos-en-blindado.png arriba a la derecha).
func _metal_shower(point: Vector3, n: Vector3, count: int) -> void:
	for k in count:
		var d := (n * 0.45 + _random_unit()).normalized()
		if d.dot(n) < -0.05:
			d = (d - n * (d.dot(n) * 1.6)).normalized()
		_shower_spark(point + n * 0.04, d, 1.0)


## Una chispa del chisperío: rapidez muy repartida (la mayoría 10–30 m/s, unas pocas 60–95), vida 0,15–1,15 s (las
## rápidas viven más: llegan lejos).
func _shower_spark(at: Vector3, dir: Vector3, speed_scale: float) -> void:
	var f := _rng.randf()
	var speed := lerpf(8.0, 95.0, f * f * f) * speed_scale
	var life := _rng.randf_range(0.15, 0.55) + 0.6 * f
	_shower.add(at, dir * speed, life, _rng.randf_range(0.012, 0.028), SHOWER_COLOR, life * 0.8)


## JUG-229: destello tipo flash de foto en `at` con `strength` (radio del halo × `radius_scale`): dura PHOTO_FRAMES
## cuadros (pleno, mitad, cuarto) y aclara el entorno con una luz breve. Si hay uno vivo, queda el que más pesa
## (fuerza por cercanía a la cámara).
## JUG-231: `color` del velo y del halo y `core_gain` (brillo del núcleo blanco; los impactos de bala lo bajan porque
## la forma la da la bola de destello).
## JUG-239: `core_color` color del núcleo (los impactos lo piden amarillo; el blanco cálido de siempre si no).
func _photo_flash(at: Vector3, strength: float, radius_scale: float = 1.0, color: Color = PHOTO_COLOR,
		core_gain: float = 1.6, with_light: bool = true, core_color: Color = PHOTO_CORE_WHITE) -> void:
	if strength <= 0.0:
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := camera.global_position if camera != null else at
	var weight := strength / (1.0 + eye.distance_to(at) / PHOTO_FALLOFF_M)
	var current := 0.0
	if _photo_frame < PHOTO_FRAMES:
		current = _photo_strength * pow(0.5, _photo_frame) / (1.0 + eye.distance_to(_photo_pos) / PHOTO_FALLOFF_M)
	if weight >= current:
		_photo_strength = strength
		_photo_pos = at
		_photo_radius = PHOTO_RADIUS_M * sqrt(strength) * radius_scale
		_photo_frame = 0
		_photo_color = color
		_photo_core = core_gain
		_photo_core_color = core_color
	if with_light and strength >= PHOTO_LARGE * 0.5:
		_flash_light(at, PHOTO_LIGHT_ENERGY * strength, PHOTO_LIGHT_RANGE_M * sqrt(strength))


func _step_photo_flash() -> void:
	if _photo_frame >= PHOTO_FRAMES:
		_photo.visible = false
		photo_last = 0.0
		return
	var s := _photo_strength * pow(0.5, _photo_frame)
	photo_last = s
	# Velo más tenue para los chicos y lejanos (el halo los marca igual).
	_photo_material.set_shader_parameter("strength", s)
	_photo_material.set_shader_parameter("flash_pos", _photo_pos)
	_photo_material.set_shader_parameter("radius_m", _photo_radius)
	_photo_material.set_shader_parameter("flash_color", Vector3(_photo_color.r, _photo_color.g, _photo_color.b))
	_photo_material.set_shader_parameter("core_gain", _photo_core)
	_photo_material.set_shader_parameter("core_color", Vector3(_photo_core_color.r, _photo_core_color.g, _photo_core_color.b))
	_photo.visible = true
	_photo_frame += 1


var _photo_color: Color = PHOTO_COLOR
var _photo_core: float = 1.6
var _photo_core_color: Color = PHOTO_CORE_WHITE


## Fuerza del destello tipo flash de foto en este cuadro (0 apagado; pruebas).
func photo_flash_strength() -> float:
	return photo_last


## JUG-229: la marca de este cuadro que espera en `point` (y la saca: ya no se dibuja sola), o [] si no hay.
func _claim(point: Vector3) -> Array:
	var best: Array = []
	var best_d := CLAIM_M * CLAIM_M
	var best_i := -1
	for i in _pending.size():
		var d := (_pending[i][7] as Vector3).distance_squared_to(point)
		if d <= best_d:
			best_d = d
			best_i = i
	if best_i >= 0:
		best = _pending[best_i]
		_pending.remove_at(best_i)
	return best


## JUG-235: la chapa visible de `vehicle` cerca de `point` (mundo) sobre la normal `normal`: {"position", "normal",
## "turret"} o vacío (sin chapa en el tramo, sin mallas o `snap_to_visible` apagado).
## Con `dir` (el tiro, mundo): entrada (la normal mira contra el tiro): el primer cruce del tiro con lo visible desde
## SHOT_BACK_M antes del punto hasta SHOT_AHEAD_M después; salida: el último, del otro lado.
func _visible_surface(vehicle: Node3D, point: Vector3, normal: Vector3, dir: Vector3 = Vector3.ZERO) -> Dictionary:
	if not snap_to_visible:
		return {}
	var surface := VehicleVisibleSurface.of(vehicle)
	if surface == null or not surface.has_meshes():
		return {}
	# Dos marcas en el mismo punto del mismo tiro (la carga hueca: quemadura y agujero): la misma chapa.
	var key := [vehicle.get_instance_id(), point, normal, dir, Engine.get_process_frames()]
	if key == _surface_key:
		return _surface_last.duplicate()
	var found: Dictionary = {}
	if dir == Vector3.ZERO:
		found = surface.snap(point, -normal, SURFACE_SNAP_OUT_M, SURFACE_SNAP_IN_M)
	elif normal.dot(dir) <= 0.0:
		var hits := surface.crossings(point - dir * SHOT_BACK_M, point + dir * SHOT_AHEAD_M)
		found = hits[0] if not hits.is_empty() else {}
	else:
		var out := surface.crossings(point - dir * SHOT_AHEAD_M, point + dir * SHOT_BACK_M)
		if not out.is_empty():
			found = out[out.size() - 1]
			found["normal"] = -(found["normal"] as Vector3)
	_surface_key = key
	_surface_last = _outermost(surface, found)
	return _surface_last.duplicate()


## JUG-235: si delante de `found` (sobre su normal, a menos de SURFACE_COVER_M) hay más chapa visible, `found` está
## tapado (una capa de adentro, detrás del faldón; p. ej. las esquirlas del HEI que el modelo resuelve ya adentro):
## pasa a la chapa más de afuera de esa línea, que es la que se ve.
func _outermost(surface: VehicleVisibleSurface, found: Dictionary) -> Dictionary:
	if found.is_empty():
		return found
	var p: Vector3 = found["position"]
	var n: Vector3 = found["normal"]
	var cover := surface.crossings(p + n * 0.02, p + n * SURFACE_COVER_M)
	if cover.is_empty():
		return found
	var outer: Dictionary = cover[cover.size() - 1]
	# Las normales de los cruces miran hacia el comienzo del tramo (adentro): hacia afuera, al revés.
	outer["normal"] = -(outer["normal"] as Vector3)
	return outer


## JUG-235: prepara `vehicle` (VehicleBlastDamage lo llama al registrarlo): sus rejillas de chapa visible se arman de a
## poco en _process (SURFACE_WARM_BUDGET_USEC por cuadro), no en su primer impacto.
func prepare_vehicle(vehicle: Node3D) -> void:
	if not snap_to_visible:
		return
	var surface := VehicleVisibleSurface.of(vehicle)
	if surface != null:
		surface.queue_warm()
	# JUG-288: las texturas de las marcas se pintan ahora, no en el primer impacto (50 ms).
	_mark_textures_get()


func _has_visible_surface(vehicle: Node3D) -> bool:
	if not snap_to_visible:
		return false
	var surface := VehicleVisibleSurface.of(vehicle)
	return surface != null and surface.has_meshes()


## Las marcas que nadie reclamó en el cuadro: impactos que no rebotaron ni perforaron.
func _flush_pending() -> void:
	if _pending.is_empty():
		return
	var list := _pending
	_pending = []
	if not auto_impacts:
		return
	for e in list:
		var kind: int = e[3]
		if kind == MarkKind.HOLE or float(e[2]) > AUTO_IMPACT_MAX_MM:
			continue
		var n: Vector3 = e[1]
		# JUG-231: la quemadura de un autocañón es un HEI que reventó afuera.
		var hei := kind == MarkKind.SCORCH and float(e[2]) >= 20.0
		impact(e[0], n, -n, e[2], ArmorPenetration.Kind.HEI if hei else -1)


func _add_vent(mark: Array, point: Vector3, n: Vector3, amount: float) -> void:
	var vent := Vent.new()
	vent.amount = amount
	var vehicle: Node3D = mark[4] if not mark.is_empty() else null
	if vehicle != null and is_instance_valid(vehicle):
		vent.vehicle = vehicle
		vent.local = mark[5]
		vent.normal = mark[6]
	else:
		vent.local = point
		vent.normal = n
	if _vents.size() >= MAX_VENTS:
		_vents.pop_front()
	_vents.append(vent)


## Agujeros que humean ahora (pruebas).
func vent_count() -> int:
	return _vents.size()


## Humo gris claro que sale del agujero y se apaga en VENT_SECONDS (en un volumen activo, sin abrir uno).
func _step_vents(delta: float) -> void:
	var i := 0
	while i < _vents.size():
		var vent := _vents[i]
		vent.age += delta
		var follows := vent.vehicle != null
		if vent.age >= VENT_SECONDS or (follows and not is_instance_valid(vent.vehicle)):
			_vents.remove_at(i)
			continue
		var at := vent.local
		var n := vent.normal
		if follows:
			at = vent.vehicle.global_transform * vent.local
			n = (vent.vehicle.global_transform.basis * vent.normal).normalized()
		var fluid := _fluid_at(at, false)
		if fluid != null:
			var t := vent.age / VENT_SECONDS
			var amount := 12.0 * delta * vent.amount * (1.0 - t) * (1.0 - t)
			fluid.add_hot_smoke(at + n * 0.35, 0.45, amount * 0.6, amount * 0.45, 0.85, n * 1.5 + Vector3.UP * 1.0)
		i += 1


func _near_camera(at: Vector3, limit_m: float) -> bool:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera == null or camera.global_position.distance_to(at) <= limit_m


# --- Marcas ---------------------------------------------------------------------------------

## Marca de un impacto en el vehículo: `kind` 0 rayón brillante de metal, 1 agujero del tamaño del calibre con
## borde, 2 quemadura negra de explosión. Sigue al vehículo (y a la torreta si el punto cae en ella). Como mucho
## MAX_MARKS_PER_VEHICLE por vehículo y MAX_MARKS en total (se reciclan las más viejas).
## JUG-229: marcas legibles desde la cámara de RTS (aureola de varias veces el calibre). Además queda esperando en
## el cuadro: si no llega ricochet/penetration/impact en ese punto, se dibuja el impacto solo (`auto_impacts`).
## JUG-235: `local_dir` (sistema del vehículo; opcional): hacia dónde iba el tiro.
func add_mark(vehicle: Node3D, local_point: Vector3, local_normal: Vector3, caliber_mm: float, kind: int,
		local_dir: Vector3 = Vector3.ZERO) -> void:
	if vehicle == null or not is_instance_valid(vehicle) or not vehicle.is_inside_tree():
		return
	var xf := vehicle.global_transform
	var asked := xf * local_point
	var world_normal := (xf.basis * _unit(local_normal, Vector3.UP)).normalized()
	# JUG-235: la marca (y el efecto que la reclame) va sobre la chapa que se ve, no sobre la colisión: donde el tiro
	# cruza la malla visible (o, sin tiro, el punto de la malla más cercano sobre la normal), con la normal de ese
	# triángulo. Sin chapa visible cerca no hay marca (quedaría en el aire); el efecto sale igual en el punto pedido.
	var world_dir := (xf.basis * local_dir).normalized() if local_dir.length_squared() > 1e-6 else Vector3.ZERO
	var surface := _visible_surface(vehicle, asked, world_normal, world_dir)
	var on_surface := not surface.is_empty()
	if on_surface:
		world_normal = surface["normal"]
		local_point = xf.affine_inverse() * (surface["position"] as Vector3)
		local_normal = (xf.basis.inverse() * world_normal).normalized()
		marks_on_surface += 1
		mark_snap_offsets.append(asked.distance_to(surface["position"] as Vector3))
		if mark_snap_offsets.size() > 256:
			mark_snap_offsets.remove_at(0)
	_pending.append([xf * local_point, world_normal, caliber_mm, clampi(kind, 0, 2), vehicle,
		local_point, _unit(local_normal, Vector3.UP), asked])
	if not on_surface and _has_visible_surface(vehicle):
		marks_off_surface += 1
		return
	var key := vehicle.get_instance_id()
	var list: Array = _marks.get(key, [])
	list = list.filter(func(d: Variant) -> bool: return is_instance_valid(d))
	var decal: Decal
	if list.size() >= MAX_MARKS_PER_VEHICLE:
		decal = list.pop_front()
		_mark_order.erase(decal)
		_glowing.erase(decal)
	else:
		decal = Decal.new()
		decal.name = "DamageMark"
	var textures := _mark_textures_get()
	var cal := maxf(caliber_mm, 5.0)
	var kind_i := clampi(kind, 0, 2)
	var size := Vector3.ONE
	match kind_i:
		MarkKind.SCRATCH:
			var length := SCRATCH_LENGTH_BASE_M + cal * SCRATCH_LENGTH_PER_MM
			size = Vector3(cal * SCRATCH_WIDTH_PER_MM, MARK_DEPTH_M + MARK_REACH_OUT_M, length)
			decal.texture_albedo = textures[0]
			decal.texture_orm = textures[1]
			decal.texture_emission = null
		MarkKind.HOLE:
			var d := clampf(cal * HOLE_DECAL_PER_MM, 0.12, 1.4)
			size = Vector3(d, MARK_DEPTH_M + MARK_REACH_OUT_M, d)
			decal.texture_albedo = textures[2]
			decal.texture_orm = textures[3]
			decal.texture_emission = textures[4]
		_:
			var d := clampf(0.5 + cal * 0.012, 0.6, 3.0)
			size = Vector3(d, maxf(d * 0.35, MARK_DEPTH_M + MARK_REACH_OUT_M), d)
			decal.texture_albedo = textures[5]
			decal.texture_orm = null
			decal.texture_emission = null
	if on_surface:
		size.y = 2.0 * (clampf(size.x * 0.1, MARK_SURFACE_HALF_M, MARK_SCORCH_HALF_MAX_M) if kind_i == MarkKind.SCORCH
			else MARK_SURFACE_HALF_M)
	decal.size = size
	decal.albedo_mix = 1.0
	decal.normal_fade = 0.15
	# Sin desvanecer por lo hondo en las chicas (el punto de la colisión puede quedar lejos del medio de la caja y la
	# marca salía casi transparente); la quemadura, apenas.
	decal.upper_fade = 0.15 if kind_i == MarkKind.SCORCH else 0.0
	decal.lower_fade = 0.15 if kind_i == MarkKind.SCORCH else 0.0
	decal.emission_energy = 3.0 if kind_i == MarkKind.HOLE else 0.0
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = SCORCH_FADE_M if kind_i == MarkKind.SCORCH else MARK_FADE_M
	decal.distance_fade_length = 25.0
	decal.set_meta("kind", kind_i)
	decal.set_meta("caliber", cal)
	decal.set_meta("born", _now)
	# JUG-235: de la torreta solo si la chapa tocada es de la torreta (antes, todo lo que caía en la caja de la torreta
	# y el cañón, también el techo del casco de al lado: al girar la torreta, la marca quedaba en el aire).
	var turret_node: Node3D = vehicle.get("turret_node") as Node3D if "turret_node" in vehicle else null
	var parent := (turret_node if bool(surface["turret"]) and turret_node != null else vehicle) if on_surface \
		else _mark_parent(vehicle, local_point)
	if decal.get_parent() != parent:
		if decal.get_parent() != null:
			decal.get_parent().remove_child(decal)
		parent.add_child(decal)
	var n := _unit(local_normal, Vector3.UP)
	var yaw := _rng.randf_range(0.0, TAU)
	var tangent := n.cross(Vector3.FORWARD if absf(n.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	tangent = tangent.rotated(n, yaw)
	var frame := Basis(tangent, n, tangent.cross(n).normalized()).orthonormalized()
	var lift := (size.y * 0.5 - MARK_DEPTH_M) if kind_i != MarkKind.SCORCH or size.y <= MARK_DEPTH_M + MARK_REACH_OUT_M + 0.001 else 0.0
	if on_surface:
		lift = 0.0
	decal.global_transform = vehicle.global_transform * Transform3D(frame, local_point + n * lift)
	decal.set_meta("vehicle", key)
	list.append(decal)
	_marks[key] = list
	_mark_order.append(decal)
	if kind_i == MarkKind.HOLE:
		_glowing.append(decal)
	while _mark_order.size() > MAX_MARKS:
		var oldest: Decal = _mark_order.pop_front()
		_glowing.erase(oldest)
		if is_instance_valid(oldest):
			var owner_key: int = oldest.get_meta("vehicle", 0)
			if _marks.has(owner_key):
				(_marks[owner_key] as Array).erase(oldest)
			oldest.queue_free()


## JUG-233: borra todas las marcas de `vehicle` (reparar de laboratorio; el Bradley invencible las acumula).
func clear_marks(vehicle: Node3D) -> void:
	if vehicle == null:
		return
	var key := vehicle.get_instance_id()
	for d: Variant in _marks.get(key, []):
		if is_instance_valid(d):
			_mark_order.erase(d)
			_glowing.erase(d)
			(d as Node).queue_free()
	_marks.erase(key)
	var i := 0
	while i < _pending.size():
		if _pending[i][4] == vehicle:
			_pending.remove_at(i)
			continue
		i += 1


## Marcas vivas de un vehículo (pruebas).
func mark_count(vehicle: Node3D) -> int:
	if vehicle == null or not is_instance_valid(vehicle):
		return 0
	var list: Array = _marks.get(vehicle.get_instance_id(), [])
	return list.filter(func(d: Variant) -> bool: return is_instance_valid(d) and not (d as Node).is_queued_for_deletion()).size()


## La torreta (si el punto local cae dentro de sus mallas) o el vehículo.
func _mark_parent(vehicle: Node3D, local_point: Vector3) -> Node3D:
	var turret: Node3D = vehicle.get("turret_node") as Node3D if "turret_node" in vehicle else null
	if turret == null or not is_instance_valid(turret):
		return vehicle
	var in_turret := turret.global_transform.affine_inverse() * (vehicle.global_transform * local_point)
	var box := AABB()
	var first := true
	for node in turret.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var rel := turret.global_transform.affine_inverse() * mesh.global_transform
		var b := rel * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if not first and box.grow(0.05).has_point(in_turret):
		return turret
	return vehicle


# --- Incendio -------------------------------------------------------------------------------

## Incendio que sale de `local_point` con `intensity` (0–1,5): primero humo gris; en unos segundos llamas
## turbulentas que crecen hasta FIRE_GROW_SECONDS, con humo negro espeso que sube y lleva el viento, y una luz que
## parpadea. Devuelve el id (para set_fire_intensity y stop_fire).
func start_fire(vehicle: Node3D, local_point: Vector3, intensity: float) -> int:
	if _fires.size() >= MAX_FIRES:
		_fires.pop_front()
	var fire := Fire.new()
	fire.id = _next_fire_id
	_next_fire_id += 1
	fire.vehicle = vehicle
	fire.local = local_point
	fire.intensity = clampf(intensity, 0.0, 1.5)
	fire.phase = _rng.randf_range(0.0, 50.0)
	_fires.append(fire)
	return fire.id


func set_fire_intensity(id: int, intensity: float) -> void:
	var fire := _fire(id)
	if fire != null:
		fire.intensity = clampf(intensity, 0.0, 1.5)


## Apaga el fuego: las llamas se achican en FIRE_FADE_SECONDS; el humo que ya salió sigue su camino.
func stop_fire(id: int) -> void:
	var fire := _fire(id)
	if fire != null:
		fire.stopping = true


## Fuegos vivos (pruebas).
func fire_count() -> int:
	return _fires.size()


## Donde se dibujó el fuego en el último cuadro (mundo; pruebas).
func fire_position(id: int) -> Vector3:
	var fire := _fire(id)
	return fire.last_at if fire != null else Vector3.INF


func is_fire_active(id: int) -> bool:
	return _fire(id) != null


func _fire(id: int) -> Fire:
	for f in _fires:
		if f.id == id:
			return f
	return null


## Cuánta llama tiene el fuego ahora (0–1,5): crece con la edad y se apaga al pararlo.
static func fire_level(intensity: float, age: float, fade: float) -> float:
	var start := smoothstep(FIRE_FLAME_START_SECONDS, FIRE_FLAME_START_SECONDS + 2.5, age)
	var grow := lerpf(0.35, 1.0, smoothstep(FIRE_FLAME_START_SECONDS + 2.0, FIRE_GROW_SECONDS, age))
	return intensity * start * grow * fade


# --- Deflagración de munición ---------------------------------------------------------------

## Deflagración de la munición durante `seconds`: un chorro vertical de fuego tipo soplete por cada escotilla
## (`vents_local`), que late, con rugido visual (chispas a montones), proyectiles que revientan y saltan
## encendidos, y mucho humo negro.
func ammo_cookoff(vehicle: Node3D, vents_local: Array[Vector3], seconds: float) -> void:
	if vehicle == null or vents_local.is_empty() or seconds <= 0.0:
		return
	var c := Cookoff.new()
	c.vehicle = vehicle
	c.vents = PackedVector3Array(vents_local)
	c.seconds = seconds
	c.phase = _rng.randf_range(0.0, 50.0)
	c.next_pop = _rng.randf_range(0.1, 0.4)
	c.surge.resize(vents_local.size())
	_cookoffs.append(c)


## Deflagraciones vivas (pruebas).
func cookoff_count() -> int:
	return _cookoffs.size()


# --- Explosión del vehículo -----------------------------------------------------------------

## Dibujo de un vehículo que explota en `local_point` con `charge_kg`: bola de fuego naranja que se abre y se
## vuelve hollín negro, chispas, restos encendidos que vuelan y una columna de humo negro. La física y el daño los
## pone ExplosionService. JUG-229: destello tipo flash de foto fuerte, hongo de hollín en el fluido (la bola sube,
## deja el tallo y el sombrero se enrolla) y BLAST_PIECES pedazos que vuelan (debris).
## JUG-232: por fases como las reales (ver el bloque de constantes JUG-232): bola de fuego de 2–3 veces el vehículo
## (D = 5,8·M^(1/3)) en bolsas, luz grande, onda de choque con anillo de polvo, torreta que vuela o salta
## (turret_toss_next), pedazos con forma, chorros y cook-off de lo que queda, nube gris y negra irregular, y el casco
## sigue ardiendo (clear_vehicle lo deshace). El tamaño ya no sale solo de `charge_kg` (la del daño es chica: 2 kg).
func vehicle_explosion(vehicle: Node3D, local_point: Vector3, charge_kg: float) -> void:
	if not enabled or vehicle == null or not is_inside_tree():
		return
	var root := pow(maxf(charge_kg, 0.1), 1.0 / 3.0)
	var center := vehicle.global_transform * local_point
	var ground := _ground_below(center, vehicle.global_position.y)
	var b := Blast.new()
	b.center = Vector3(center.x, ground, center.z)
	var diameter := FIREBALL_D_PER_ROOT_M * pow(maxf(charge_kg, 0.0) + FIREBALL_FUEL_KG, 1.0 / 3.0)
	b.radius = 0.5 * clampf(diameter, FIREBALL_D_MIN_M, FIREBALL_D_MAX_M)
	b.life = FIREBALL_SECONDS
	b.phase = _rng.randf_range(0.0, 50.0)
	b.rise = FIREBALL_RISE_M
	for k in FIREBALL_LOBES:
		var yaw := TAU * (k + _rng.randf_range(-0.3, 0.3)) / FIREBALL_LOBES
		var d := Vector3(cos(yaw), _rng.randf_range(-0.2, 0.9), sin(yaw)).normalized()
		b.lobes.append(Vector4(d.x, d.y, d.z, _rng.randf_range(0.42, 0.66)))
	b.vdb = _free_vdb_slot() if use_vdb_explosion else -1
	if b.vdb >= 0:
		b.vdb_variant = vdb_variant_next if vdb_variant_next >= 0 else _rng.randi_range(0, _vdb_mats.size() - 1)
		b.vdb_variant = clampi(b.vdb_variant, 0, _vdb_mats.size() - 1)
		vdb_variant_next = -1
		vdb_variant_last = b.vdb_variant
		b.life = float(_vdb_frame_counts[b.vdb_variant] - 1) * VDB_FRAME_STEP / VDB_FPS / VDB_SPEED
	_blasts.append(b)
	fireball_diameter_last = b.radius * 2.0
	# (0) Destello: velo de pantalla, destello del punto y la luz grande que aclara el suelo alrededor.
	_flash(center, b.radius * 1.4, 0.1)
	_photo_flash(center + Vector3.UP * 2.0, PHOTO_BLAST * 1.5, 3.0)
	_boom_at = center + Vector3.UP * 3.0
	_boom_age = 0.0
	_boom_light.global_position = _boom_at
	_boom_light.visible = true
	# (2) Onda de choque.
	_shock_center = b.center + Vector3.UP * 0.5
	_shock_age = 0.0
	# Chispas y metal (como JUG-229), más los pedazos con forma.
	for k in BLAST_SPARKS:
		var d := (_random_unit() + Vector3.UP * 0.5).normalized()
		var f := _rng.randf()
		var speed := lerpf(12.0, 60.0, f * f)
		var life := _rng.randf_range(0.4, 1.4)
		_embers.add(center + d * 0.3, d * speed, life, _rng.randf_range(0.03, 0.06), SPARK_COLOR, life)
	for k in BLAST_DEBRIS:
		var d := (_random_unit() * 0.8 + Vector3.UP * 0.9).normalized()
		var life := _rng.randf_range(2.5, 5.0)
		_embers.add(center + d * 0.5, d * _rng.randf_range(8.0, 28.0), life, _rng.randf_range(0.08, 0.16),
			Color(1.0, 0.5, 0.15, 1.0), life)
	_metal_shower(center, Vector3.UP, 180)
	_blast_firebrands(center, ground)
	debris(vehicle, local_point, BLAST_PIECES, 13.0 * sqrt(maxf(root, 1.2) / 2.3) * 1.3, 0.45)
	# (6) La nube: el hongo irregular de humo gris de pólvora y polvo con hollín (se forma en el fluido).
	var m := Mushroom.new()
	m.center = b.center
	m.radius = b.radius * 0.6
	m.height = MUSHROOM_HEIGHT_BASE_M + MUSHROOM_HEIGHT_PER_ROOT_M * maxf(root, 1.5)
	_mushrooms.append(m)
	var fluid := _fluid_at(center, true)
	if fluid != null:
		# Gris blanco de la pólvora y hollín que salen con la bola, y el anillo de polvo de la onda por el suelo.
		# JUG-234: el soplo del primer instante, chico (era 5 de humo gris con fuego: tapaba la bola de fuego).
		# JUG-244: más hollín que gris (0,6/0,4 → 0,2/0,8).
		fluid.add_hot_smoke(center + Vector3.UP, b.radius * 0.35, 0.2, 0.8, 1.0, Vector3.ZERO, 12.0)
		_dust_ring_color = smoke_volumes.dust_color_at(b.center) if smoke_volumes != null else SmokeFluid.DEFAULT_DUST
		fluid.add_ground_shock(b.center, b.radius * 0.5, SHOCK_DUST_SPEED_M_S * 0.4, 0.6, _dust_ring_color)
		_dust_ring_age = 0.0
		_dust_ring_center = b.center
		_dust_ring_radius = b.radius
		_dust_ring_last_r = b.radius * DUST_RING_FROM * 0.5
	# (3) La torreta vuela o salta.
	var toss := turret_toss_next if turret_toss_next >= 0 else (1 if _rng.randf() < TURRET_TOSS_CHANCE else 0)
	turret_toss_next = -1
	var flight := _wreck.launch(vehicle, toss == 1, _rng, _burnt_material)
	turret_tossed_last = toss if flight != null else -1
	# (4, 5) Chorros por el aro o las escotillas y la puerta de atrás, con el cook-off de lo que queda; (7) el casco
	# queda ardiendo fuerte.
	_start_aftermath(vehicle, local_point, flight)
	_start_wreck_fires(vehicle)


## JUG-229: `count` pedazos que salen volando de `vehicle` desde `local_point` con rapidez típica `speed_m_s`; una
## parte (`burning_fraction`) arde con llama y estela de humo. Un cuarto son chapas grandes (tapas, faldones; ≥
## DEBRIS_BIG_M: cuerpos del fluido mientras se mueven) y el resto pedazos chicos. Balística propia con rebote contra
## el suelo (rayo a la capa DEBRIS_GROUND_MASK); en el suelo quedan DEBRIS_REST_SECONDS y se hunden. Como mucho
## MAX_DEBRIS (se recicla el más viejo). Devuelve cuántos salieron. JUG-232: con 8 o más, dos ruedas de rodaje y dos
## tramos de oruga; chapas de pintura quemada o aluminio pelado (no cubitos negros).
func debris(vehicle: Node3D, local_point: Vector3, count: int, speed_m_s: float, burning_fraction: float) -> int:
	if not enabled or vehicle == null or not is_instance_valid(vehicle) or not is_inside_tree():
		return 0
	var center := vehicle.global_transform * local_point
	var big_count := ceili(count / 4.0)
	# JUG-232: con 8 pedazos o más, dos son ruedas de rodaje y dos, tramos de oruga.
	# JUG-294: un vehículo de ruedas no tiene orugas, y sus ruedas salen de verdad (VehicleWheelWreck).
	var tracked := vehicle as TrackedVehicle
	var shaped := 2 if count >= 8 and (tracked == null or tracked.rig == null or not tracked.rig.wheeled) else 0
	var made := 0
	for k in mini(count, MAX_DEBRIS):
		var piece := Piece.new()
		var big := k < big_count
		var shade := _rng.randf_range(0.8, 1.2)
		if not big and k < big_count + shaped:
			piece.shape = DebrisShape.WHEEL
			var d := _rng.randf_range(0.55, 0.68)
			piece.size = Vector3(d, 0.2, d)
			piece.color = Color(0.06, 0.06, 0.06) * shade
		elif not big and k < big_count + shaped * 2:
			piece.shape = DebrisShape.TRACK
			piece.size = Vector3(_rng.randf_range(1.2, 2.6), 0.07, 0.53)
			piece.color = Color(0.13, 0.11, 0.09) * shade
		elif big:
			# Faldones largos y tapas de escotilla o de la puerta.
			if _rng.randf() < 0.5:
				piece.size = Vector3(_rng.randf_range(1.6, 2.4), _rng.randf_range(0.03, 0.06), _rng.randf_range(0.55, 0.8))
			else:
				piece.size = Vector3(_rng.randf_range(0.7, 1.0), _rng.randf_range(0.05, 0.1), _rng.randf_range(0.7, 1.0))
			piece.color = Color(0.2, 0.21, 0.19) * shade
		else:
			var a := _rng.randf_range(0.18, 0.5)
			piece.size = Vector3(a, a * _rng.randf_range(0.2, 0.8), a * _rng.randf_range(0.5, 1.2))
			# Pintura quemada o aluminio pelado (el casco del Bradley es de aluminio).
			piece.color = Color(0.42, 0.42, 0.4) * shade if _rng.randf() < 0.3 else Color(0.17, 0.17, 0.16) * shade
		var heavy := big or piece.shape != DebrisShape.PLATE
		var d := (_random_unit() * 0.75 + Vector3.UP * (1.1 if heavy else 0.8)).normalized()
		var speed := speed_m_s * _rng.randf_range(0.55, 1.0) * (0.8 if heavy else 1.5)
		piece.position = center + d * 0.6
		piece.velocity = d * speed
		piece.basis = Basis(_random_unit(), _rng.randf_range(0.0, TAU))
		piece.spin = _random_unit() * _rng.randf_range(3.0, 14.0) / (1.6 if heavy else 1.0)
		piece.burn = _rng.randf_range(DEBRIS_BURN_MIN_S, DEBRIS_BURN_MAX_S) if _rng.randf() < burning_fraction else 0.0
		piece.phase = _rng.randf_range(0.0, 50.0)
		if _pieces.size() >= MAX_DEBRIS:
			_pieces.pop_front()
		_pieces.append(piece)
		made += 1
	return made


## Pedazos vivos (pruebas).
func debris_count() -> int:
	return _pieces.size()


## Pedazos que arden ahora (pruebas).
func burning_debris_count() -> int:
	var n := 0
	for p in _pieces:
		if p.burn > 0.0:
			n += 1
	return n


## Hongos que se están formando (pruebas).
func mushroom_count() -> int:
	return _mushrooms.size()


## Explosiones de vehículo vivas (pruebas).
func blast_count() -> int:
	return _blasts.size()


# --- Casco quemado --------------------------------------------------------------------------

## Oscurece y quema el vehículo (0–1) con una capa encima de sus mallas (material_overlay compartido, cantidad por
## instancia): no toca su material ni el de otros vehículos. 0 quita la capa.
func set_burnt(vehicle: Node3D, amount: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	var a := clampf(amount, 0.0, 1.0)
	vehicle.set_meta("jug227_burnt", a)
	for node in vehicle.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		# JUG-250: solo las mallas del vehículo, no sus efectos (las chispas de la boca guardan tiempos y velocidades en
		# la transformación de cada trazo: con la capa encima se dibujaban como una franja negra enorme por el mapa).
		if not _burns(g, vehicle):
			continue
		if a <= 0.0:
			if g.material_overlay == _burnt_material:
				g.set_instance_shader_parameter("burnt", 0.0)
				# JUG-273: con barro encima la capa sigue (la comparten).
				if not vehicle.has_meta(MUD_META):
					g.material_overlay = null
			continue
		if g.material_overlay != null and g.material_overlay != _burnt_material:
			continue
		g.material_overlay = _burnt_material
		g.set_instance_shader_parameter("burnt", a)


## JUG-250: `g` es parte del vehículo que se quema (malla o eslabones/vainas), no un efecto: ni trazos (EjectaStreaks),
## ni nada de un efecto (MuzzleEffect: fogonazo y chispas), ni lo que se dibuja aparte del vehículo (top_level).
static func _burns(g: GeometryInstance3D, vehicle: Node3D) -> bool:
	if g is EjectaStreaks or g.top_level:
		return false
	if not (g is MeshInstance3D or g is MultiMeshInstance3D):
		return false
	var n: Node = g.get_parent()
	while n != null and n != vehicle:
		if n is MuzzleEffect or (n is Node3D and (n as Node3D).top_level):
			return false
		n = n.get_parent()
	return true


## JUG-273: lo mismo, para el barro (VehicleMud).
static func is_body_part(g: GeometryInstance3D, vehicle: Node3D) -> bool:
	return _burns(g, vehicle)


func burnt_amount(vehicle: Node3D) -> float:
	return float(vehicle.get_meta("jug227_burnt", 0.0)) if vehicle != null and is_instance_valid(vehicle) else 0.0


## La capa compartida de quemado (pruebas).
func burnt_material() -> ShaderMaterial:
	return _burnt_material


# --- Cada cuadro ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	_now += delta
	VehicleVisibleSurface.warm_step(SURFACE_WARM_BUDGET_USEC)
	_flush_pending()
	_step_photo_flash()
	_flash_material.set_shader_parameter("now", _now)
	if _flashes.visible and _now - _last_flash_at > 0.15:
		_flashes.visible = false
		_flashes.multimesh.visible_instance_count = 0
		_next_flash = 0
	_step_flash_lights(delta)
	_light_requests.clear()
	_flame_count = 0
	fire_flame_max_last = Vector2.ZERO
	cookoff_torches_last = 0
	var box := AABB()
	var wind := wind_override if wind_override != Vector3.INF else SmokeWind.apply(SmokeFluid.DEFAULT_WIND, SmokeWind.now())
	var lean := Vector3(wind.x, 0.0, wind.z) * 0.1
	box = _step_fires(delta, lean, box)
	box = _step_cookoffs(delta, lean, box)
	box = _step_blasts(delta, box)
	box = _step_debris_draw(delta, box)
	_step_mushrooms(delta)
	_step_explosion_extras(delta)
	_step_vents(delta)
	var fm := _flames.multimesh
	fm.visible_instance_count = _flame_count
	_flames.visible = _flame_count > 0
	if _flame_count > 0:
		fm.custom_aabb = box.grow(1.0)
	_assign_fire_lights()
	_step_glow()



func _step_fires(delta: float, lean: Vector3, box: AABB) -> AABB:
	# JUG-236: primero la edad y la llama de cada fuego; después se dibuja una sola vez cada abertura (la de más llama:
	# el motor y el tanque de al lado salen por la misma rejilla).
	var i := 0
	while i < _fires.size():
		var fire := _fires[i]
		if fire.vehicle == null or not is_instance_valid(fire.vehicle):
			_fires.remove_at(i)
			continue
		fire.age += delta
		if fire.stopping:
			fire.fade -= delta / FIRE_FADE_SECONDS
			if fire.fade <= 0.0:
				_fires.remove_at(i)
				continue
		fire.level = fire_level(fire.intensity, fire.age, fire.fade)
		i += 1
	var best: Dictionary = {}
	var openings: Array[Vector4] = []
	for fire in _fires:
		var o := _fire_opening(fire)
		openings.append(o)
		if fire.opening >= 0:
			var key := _opening_key(fire, o)
			var other: Fire = best.get(key)
			if other == null or fire.level > other.level:
				best[key] = fire
	for k in _fires.size():
		var fire := _fires[k]
		var o := openings[k]
		var at := fire.vehicle.global_transform * Vector3(o.x, o.y, o.z)
		fire.last_at = at
		if fire.opening >= 0 and best.get(_opening_key(fire, o)) != fire:
			continue
		var level := fire.level * (OPENING_REAR_LEVEL if fire.opening == Opening.REAR else 1.0)
		var heat := clampf(level / 1.5, 0.0, 1.0)
		var h := lerpf(FIRE_FLAME_MIN_H_M, FIRE_FLAME_MAX_H_M, heat)
		var w := o.w * lerpf(0.8, 1.15, heat)
		# El aire que la dobla: viento menos la marcha del vehículo, y siempre algo (el aire entra por un costado).
		var air := _fire_air(fire.vehicle, lean)
		var flat := Vector3(air.x, 0.0, air.z)
		var dir := flat.normalized() if flat.length() > 0.3 else _drift_dir(fire.vehicle)
		var bend := minf(FIRE_BEND_NATURAL + flat.length() / FIRE_BEND_AIR_M_S, FIRE_BEND_MAX)
		if level > 0.02:
			box = _add_fire_flame(at, dir, w, h, bend, level, fire.phase, box)
			# Dos lenguas chicas que lamen el borde de la abertura (a los costados, de través al aire).
			var across := dir.cross(Vector3.UP).normalized()
			box = _add_fire_flame(at + across * o.w * 0.33, dir, w * 0.45, h * 0.45, minf(bend * 1.3, FIRE_BEND_MAX), level * 0.95,
				fire.phase + 7.0, box)
			box = _add_fire_flame(at - across * o.w * 0.3, dir, w * 0.4, h * 0.38, minf(bend * 1.3, FIRE_BEND_MAX), level * 0.95,
				fire.phase + 13.0, box)
			var flicker := 0.7 + 0.3 * sin(_now * 17.0 + fire.phase) * sin(_now * 6.3 + fire.phase * 2.0)
			_light_requests.append([at + Vector3.UP * h * 0.4, FIRE_LIGHT_ENERGY * level * flicker, level])
			# Brasas que salen de la abertura y suben con el aire caliente; el aire las lleva.
			var embers := delta * FIRE_EMBERS_PER_S * level * clampf(o.w, 0.5, 1.2)
			while embers > 0.0:
				if _rng.randf() < embers:
					var d := (Vector3.UP + _random_unit() * 0.35 + dir * bend * 0.8).normalized()
					var life := _rng.randf_range(0.8, 2.6)
					_embers.add(at + Vector3.UP * h * _rng.randf_range(0.1, 0.6) + _random_unit() * o.w * 0.3,
						d * _rng.randf_range(2.5, 8.0), life, _rng.randf_range(0.015, 0.03), SPARK_COLOR, life)
				embers -= 1.0
		_fire_smoke(fire, at, level, h, o.w, dir * bend, delta)
	return box


## JUG-236: clave de una abertura de un vehículo (por su lugar: con la torreta afuera las dos escotillas son el aro).
static func _opening_key(fire: Fire, o: Vector4) -> String:
	return "%d:%d:%d:%d" % [fire.vehicle.get_instance_id(), roundi(o.x * 4.0), roundi(o.y * 4.0), roundi(o.z * 4.0)]


## JUG-236: abertura del fuego (local del vehículo xyz, ancho w): la elegida, o la más cercana al punto del fuego la
## primera vez (y otra vez si la elegida dejó de estar, p. ej. la rampa se cerró). Sin aberturas (no es un vehículo
## con rig, o la torreta caída) sale de `local` con su ancho propio.
func _fire_opening(fire: Fire) -> Vector4:
	if fire.opening >= 0:
		var o := _opening(fire.vehicle, fire.opening)
		if o.w > 0.0:
			return o
	if fire.opening != -1:
		var best := -1
		var best_d := INF
		for k in [Opening.COMMANDER, Opening.GUNNER, Opening.ENGINE, Opening.REAR]:
			var o := _opening(fire.vehicle, k)
			if o.w <= 0.0:
				continue
			var d := fire.local.distance_squared_to(Vector3(o.x, o.y, o.z))
			if d < best_d:
				best_d = d
				best = k
		fire.opening = best
		if best >= 0:
			return _opening(fire.vehicle, best)
	var w := fire.width if fire.width > 0.0 else OPENING_ENGINE_M
	return Vector4(fire.local.x, fire.local.y, fire.local.z, w)


## JUG-236: abertura `kind` (Opening) de `vehicle` en su sistema local (xyz) con su ancho (w, m); w = 0 si no la tiene
## (no es un TrackedVehicle con rig, la rampa está cerrada). Las escotillas giran con la torreta; si la torreta voló o
## saltó, las dos son el aro abierto.
func _opening(vehicle: Node3D, kind: int) -> Vector4:
	var tracked := vehicle as TrackedVehicle
	if tracked == null or tracked.rig == null or tracked.definition == null:
		return Vector4.ZERO
	var pivot := tracked.rig.turret_pivot
	var p := Vector3.ZERO
	var w := 0.0
	match kind:
		Opening.COMMANDER, Opening.GUNNER:
			if _wreck.flight_of(vehicle) != null:
				p = pivot + Vector3.UP * 0.1
				w = OPENING_RING_M
			else:
				var layout := tracked.damage_model.layout if tracked.damage_model != null else null
				var hatch: Vector3
				if layout != null and layout.turret_hatches.size() > kind:
					hatch = layout.turret_hatches[kind]
				else:
					var size := tracked.definition.turret_size
					hatch = pivot + Vector3((0.25 if kind == Opening.COMMANDER else -0.25) * size.x, size.y + 0.05, size.z * 0.1)
				p = pivot + Basis(Vector3.UP, tracked.state.turret_yaw) * (hatch - pivot)
				w = OPENING_HATCH_M
		Opening.ENGINE:
			if tracked.rig.has_exhaust:
				p = tracked.rig.exhaust_point
				w = OPENING_ENGINE_M
		Opening.REAR:
			if tracked.ramp != null and not tracked.ramp.is_closed():
				p = Vector3(0.0, pivot.y * 0.75, tracked.definition.hull_length * 0.5)
				w = OPENING_REAR_M
				# JUG-291: puertas laterales: el fuego sale por la primera abierta.
				if tracked.ramp is VehicleSideDoors:
					for door in tracked.rig.side_doors:
						if (tracked.ramp as VehicleSideDoors).is_side_open(door.side):
							p = Vector3(door.sill.x, pivot.y * 0.75, door.sill.z)
							break
	return Vector4(p.x, p.y, p.z, w)


## JUG-236: aire que pasa por la abertura (m/s): el viento menos la marcha del vehículo (si es un cuerpo rígido).
func _fire_air(vehicle: Node3D, lean: Vector3) -> Vector3:
	var air := lean * 10.0
	var body := vehicle as RigidBody3D
	if body != null:
		air -= body.linear_velocity
	return air


## JUG-236: hacia dónde se inclina la columna (y la llama) sin viento: estable por vehículo (de su nombre); con viento
## ambiente, a favor del viento.
func _drift_dir(vehicle: Node3D) -> Vector3:
	var wind := wind_override if wind_override != Vector3.INF else SmokeWind.apply(SmokeFluid.DEFAULT_WIND, SmokeWind.now())
	var flat := Vector3(wind.x, 0.0, wind.z)
	if flat.length() > 0.3:
		return flat.normalized()
	var yaw := TAU * _vehicle_seed(vehicle)
	return Vector3(cos(yaw), 0.0, sin(yaw))


## Número estable 0–1 por vehículo (de su nombre).
static func _vehicle_seed(vehicle: Node3D) -> float:
	return float(absi(hash(String(vehicle.name))) % 10007) / 10007.0


## JUG-236: llama de incendio de ancho `w` y alto `h` con la base en `base`, doblada `bend` (0–1) hacia `dir`
## (horizontal): la caja se alarga hacia `dir` y el sombreador corre el eje de la llama con la altura (curva, no una
## caja inclinada).
func _add_fire_flame(base: Vector3, dir: Vector3, w: float, h: float, bend: float, intensity: float, phase: float,
		box: AABB) -> AABB:
	var x := dir
	var z := x.cross(Vector3.UP).normalized()
	var center := base + x * (bend * w * 0.5) + Vector3.UP * (h * 0.5 - 0.12)
	var xf := Transform3D(Basis(x * w * (1.0 + bend), Vector3.UP * h, z * w), center)
	fire_flame_max_last = Vector2(maxf(fire_flame_max_last.x, w), maxf(fire_flame_max_last.y, h))
	return _add_flame_xf(xf, 0, intensity, phase, bend, box)


## Humo del fuego en el fluido: al principio gris (lo que arde antes de prender del todo), después negro de hollín;
## el fuego del fluido brilla donde están las llamas (resplandor dentro del humo). JUG-236: sale de la misma abertura
## (ancho `width`) por la punta de la llama `h`, corrida con ella (`bend`: dirección por cuánto se dobla).
func _fire_smoke(fire: Fire, at: Vector3, level: float, h: float, width: float, bend: Vector3, delta: float) -> void:
	var fluid := _fluid_at(at, true)
	if fluid == null:
		return
	# Al principio gris oscuro (aceite, pintura y goma que empiezan a arder), después negro de hollín.
	# JUG-244: empieza más oscuro (0,4 → 0,92): el gris del principio quedaba como una columna clara bajo el humo negro.
	var black := lerpf(0.92, 1.0, smoothstep(1.0, FIRE_BLACK_SECONDS, fire.age))
	var amount := FIRE_SMOKE_RATE * delta * maxf(fire.intensity, 0.1) * lerpf(0.5, 1.0, minf(level, 1.0)) * maxf(fire.fade, 0.3)
	var top := at + Vector3.UP * h * 0.85 + bend * h * 0.6
	fluid.add_hot_smoke(top, 0.45 + 0.4 * width, amount * (1.0 - black) * 0.8, amount * black, 1.0, Vector3.UP * 5.0 + bend * 3.0)
	if level > 0.05:
		_fire_chimney(fluid, fire, top, level)
		# Un poco de fuego dentro del humo, en la mitad de la llama: ilumina de naranja el humo de alrededor. JUG-236: poco
		# (1,3 → 1,08): la chimenea lo sube rápido y con más se veía una columna naranja de 8 m sobre la llama.
		fluid.add_hot_smoke(at + Vector3.UP * h * 0.45 + bend * h * 0.2, 0.3 + 0.25 * width, 0.0, amount * 0.2,
			1.0 + 0.08 * minf(level, 1.0), Vector3.UP * 3.0)


## JUG-234: columna del incendio. El humo del fluido se enfría en COOL_SECONDS (1,8 s) y sin más se quedaba a pocos
## metros, desparramado sobre el casco; en un incendio real el aire caliente sube en columna decenas de metros (el
## penacho arrastra aire y sigue caliente). Se imita con calor sin humo y un empuje hacia arriba en tramos sobre la
## llama (FIRE_CHIMNEY_STEPS_M), corridos a favor del viento según la altura (la columna se inclina) y con un vaivén
## lento distinto en cada tramo (ondula, no sube recta). El humo lo pone `_fire_smoke`; esto solo lo levanta.
## JUG-236: además se inclina FIRE_DRIFT_DEG aunque no haya viento (hacia _drift_dir, estable por vehículo), el vaivén
## suma una ondulación más rápida y chica, y la fase es la del vehículo (las columnas de sus aberturas se juntan).
func _fire_chimney(fluid: SmokeFluid, fire: Fire, top: Vector3, level: float) -> void:
	var wind := wind_override if wind_override != Vector3.INF else SmokeWind.apply(SmokeFluid.DEFAULT_WIND, SmokeWind.now())
	var flat := Vector3(wind.x, 0.0, wind.z)
	var strength := clampf(level, 0.2, 1.0) * maxf(fire.fade, 0.0)
	if strength <= 0.01:
		return
	var seed := _vehicle_seed(fire.vehicle)
	var slope := tan(deg_to_rad(lerpf(FIRE_DRIFT_DEG.x, FIRE_DRIFT_DEG.y, fmod(seed * 7.31, 1.0))))
	var lean := _drift_dir(fire.vehicle) * slope
	var phase := seed * 50.0
	for k in FIRE_CHIMNEY_STEPS_M.size():
		var rise: float = FIRE_CHIMNEY_STEPS_M[k]
		# Lo que sube a FIRE_CHIMNEY_RISE_M_S tarda rise / v en llegar: en ese tiempo el viento lo corrió.
		var drift := flat * (rise / FIRE_CHIMNEY_RISE_M_S) * FIRE_CHIMNEY_WIND + lean * rise
		var wobble := Vector3(sin(_now * 0.37 + phase + k * 1.9), 0.0, cos(_now * 0.29 + phase * 1.3 + k * 2.7)) \
			* FIRE_CHIMNEY_WOBBLE_M * (0.4 + 0.25 * k) \
			+ Vector3(sin(_now * 1.1 + phase * 0.7 + k * 2.3), 0.0, cos(_now * 0.9 + phase + k * 1.1)) * 0.45
		var at := top + Vector3.UP * rise + drift + wobble
		var push := Vector3.UP * FIRE_CHIMNEY_RISE_M_S * strength + flat * FIRE_CHIMNEY_WIND \
			+ lean * FIRE_CHIMNEY_RISE_M_S * strength + wobble * 0.5
		fluid.add_hot_smoke(at, FIRE_CHIMNEY_RADIUS_M * (1.0 + 0.3 * k), 0.0, 0.0, FIRE_CHIMNEY_HEAT * strength, push)


func _step_cookoffs(delta: float, lean: Vector3, box: AABB) -> AABB:
	var i := 0
	while i < _cookoffs.size():
		var c := _cookoffs[i]
		c.age += delta
		if c.age >= c.seconds or c.vehicle == null or not is_instance_valid(c.vehicle):
			_cookoffs.remove_at(i)
			continue
		# Arranca de golpe y se apaga en el último segundo, a borbotones. JUG-232: tras la explosión arranca pleno y se
		# va achicando (queda el incendio).
		var envelope := smoothstep(0.0, 0.25, c.age) * clampf((c.seconds - c.age) / 1.0, 0.0, 1.0)
		if c.wild:
			envelope = clampf((c.seconds - c.age) / (c.seconds * 0.75), 0.0, 1.0)
		var xf := c.vehicle.global_transform
		var center := Vector3.ZERO
		for v in c.vents.size():
			var at := xf * c.vents[v]
			center += at
			# Latido: ruido lento + oleadas de golpe que bajan solas.
			if _rng.randf() < delta * 1.6:
				c.surge[v] = 1.0
			c.surge[v] = maxf(c.surge[v] - delta * 1.8, 0.0)
			var pulse := 0.45 + 0.2 * sin(_now * 9.0 + c.phase + v * 2.1) * sin(_now * 3.7 + v) + 0.4 * c.surge[v]
			pulse = clampf(pulse * envelope, 0.0, 1.0)
			var vent_lean := lean * 0.6
			var up := Vector3.UP
			if v < c.dirs.size() and c.dirs[v] != Vector3.ZERO:
				vent_lean = xf.basis * c.dirs[v]
				up = (Vector3.UP + vent_lean).normalized()
			var size := c.widths[v] if v < c.widths.size() else 1.0
			var jet_h := COOKOFF_JET_HEIGHT_M * sqrt(size)
			box = _add_flame(at + up * (jet_h * 0.5 - 0.15), COOKOFF_JET_WIDTH_M * size, jet_h,
				1, 1.25 * envelope, c.phase + v * 5.0, pulse, vent_lean, box, true)
			# Chispas a montones hacia arriba.
			var sparks := int(COOKOFF_SPARKS_PER_S * delta * envelope * (0.5 if c.wild else 1.0) + _rng.randf())
			for k in sparks:
				var d := (up + _random_unit() * 0.35).normalized()
				var life := _rng.randf_range(0.4, 1.1)
				_embers.add(at + up * 0.3, d * _rng.randf_range(12.0, 34.0), life, _rng.randf_range(0.025, 0.045),
					SPARK_COLOR, life)
			var fluid := _fluid_at(at, true)
			if fluid != null:
				var height := jet_h * pulse
				var amount := COOKOFF_SMOKE_RATE * delta * envelope
				fluid.add_hot_smoke(at + up * height * 0.9, 1.0, 0.0, amount, 1.0, up * 9.0)
				fluid.add_hot_smoke(at + up * height * 0.55, 0.8, 0.0, amount * 0.2, 1.0 + 0.9 * pulse, up * 12.0)
		center /= float(c.vents.size())
		box = _step_ring_torches(c, delta, envelope, xf, box)
		var flicker := 0.6 + 0.4 * sin(_now * 23.0 + c.phase) * sin(_now * 7.1)
		_light_requests.append([center + Vector3.UP * 2.5, COOKOFF_LIGHT_ENERGY * envelope * flicker, 2.0])
		# Un proyectil que revienta: destello y pedazos encendidos que saltan.
		c.next_pop -= delta
		if c.wild and c.next_pop <= 0.0 and envelope > 0.05:
			c.next_pop = lerpf(AFTERMATH_POP_FAST_S, AFTERMATH_POP_SLOW_S, c.age / c.seconds) * _rng.randf_range(0.5, 1.5)
			_aftermath_pop(c, xf)
		elif not c.wild and c.next_pop <= 0.0 and envelope > 0.2:
			c.next_pop = _rng.randf_range(COOKOFF_POP_MIN_S, COOKOFF_POP_MAX_S)
			var vent := xf * c.vents[_rng.randi_range(0, c.vents.size() - 1)]
			_flash(vent + Vector3.UP * 0.6, 2.4, 0.08)
			for k in 9:
				var d := (Vector3.UP * 0.8 + _random_unit()).normalized()
				var life := _rng.randf_range(1.2, 2.6)
				_embers.add(vent + Vector3.UP * 0.4, d * _rng.randf_range(14.0, 40.0), life, _rng.randf_range(0.05, 0.09),
					TRACER_COLOR, life)
		i += 1
	return box


## JUG-238: sopletes chicos alrededor del anillo de la torreta durante la deflagración: prende unos cuantos por
## segundo y a veces un estallido de varios, los dibuja (chorro corto, tipo 1, hacia afuera y algo arriba, que crece y
## se apaga en su vida) y les da chispas. Solo con un TrackedVehicle con rig (sin él no se sabe dónde está el anillo).
func _step_ring_torches(c: Cookoff, delta: float, envelope: float, xf: Transform3D, box: AABB) -> AABB:
	var tracked := c.vehicle as TrackedVehicle
	if tracked == null or tracked.rig == null or tracked.definition == null:
		return box
	if c.torches.is_empty():
		c.torches.resize(COOKOFF_TORCH_SLOTS)
		c.torches.fill(Vector4.ZERO)
		c.torch_up.resize(COOKOFF_TORCH_SLOTS)
	# Cuántos prenden este cuadro: un ritmo parejo más estallidos de varios juntos.
	c.torch_acc += delta * COOKOFF_TORCH_PER_S * envelope
	var want := int(c.torch_acc)
	c.torch_acc -= float(want)
	if envelope > 0.1 and _rng.randf() < delta * COOKOFF_TORCH_BURSTS_PER_S:
		want += _rng.randi_range(COOKOFF_TORCH_BURST.x, COOKOFF_TORCH_BURST.y)
		_flash(xf * (tracked.rig.turret_pivot + Vector3.UP * 0.3), 1.6, 0.06)
	for k in COOKOFF_TORCH_SLOTS:
		var t := c.torches[k]
		if t.z <= 0.0 and want > 0:
			want -= 1
			t = Vector4(_rng.randf_range(0.0, TAU), 0.0, _rng.randf_range(COOKOFF_TORCH_LIFE_S.x, COOKOFF_TORCH_LIFE_S.y),
				_rng.randf_range(COOKOFF_TORCH_LEN_M.x, COOKOFF_TORCH_LEN_M.y))
			c.torch_up[k] = _rng.randf_range(0.05, 0.7)
			var spawn := _torch_frame(tracked, t.x, c.torch_up[k])
			_torch_sparks(xf * spawn.origin, (xf.basis * spawn.basis.y).normalized(), t.w)
		elif t.z > 0.0:
			t.y += delta
			if t.y >= t.z:
				t = Vector4.ZERO
		c.torches[k] = t
		if t.z <= 0.0:
			continue
		var frame := _torch_frame(tracked, t.x, c.torch_up[k])
		var at := xf * frame.origin
		var dir := (xf.basis * frame.basis.y).normalized()
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		var front := side.cross(dir).normalized()
		# Crece de golpe y se apaga: alto visible (tipo 1, INSTANCE_CUSTOM.w) en la vida del soplete.
		var life01 := t.y / t.z
		var shown := clampf(sqrt(sin(PI * clampf(life01 * 1.3, 0.0, 1.0))), 0.15, 1.0)
		var w := t.w * 0.6
		var jet := Transform3D(Basis(side * w, dir * t.w, front * w), at + dir * (t.w * 0.5 - 0.05))
		box = _add_flame_xf(jet, 1, 0.9, c.phase + k * 3.7, shown, box)
		cookoff_torches_last += 1
		# Chispas mientras dura (además del abanico del principio).
		if _rng.randf() < delta * 40.0:
			var life := _rng.randf_range(0.2, 0.6)
			_embers.add(at + dir * t.w * 0.6, (dir + _random_unit() * 0.4).normalized() * _rng.randf_range(6.0, 18.0), life,
				_rng.randf_range(0.02, 0.035), SPARK_COLOR, life)
	return box


## JUG-238: lugar (origin) y dirección (basis.y) de un soplete del anillo, en el sistema local del vehículo: por la
## junta entre la torreta y el casco (elipse del tamaño de la torreta, gira con ella) hacia afuera y `up` hacia arriba;
## si la torreta voló o saltó, por el borde del agujero del aro, más hacia arriba.
func _torch_frame(tracked: TrackedVehicle, angle: float, up: float) -> Transform3D:
	var pivot := tracked.rig.turret_pivot
	var radial := Vector3(cos(angle), 0.0, sin(angle))
	var p: Vector3
	var d: Vector3
	# JUG-242: solo si la torreta voló salen del borde del agujero; si saltó y quedó torcida sobre el aro, por fuera de
	# su planta (a 0,8 m del eje quedaban dentro de la torreta caída y no se veían).
	var flight = _wreck.flight_of(tracked)
	if flight != null and flight.tossed:
		p = pivot + radial * 0.8 + Vector3.UP * 0.05
		d = (radial * 0.6 + Vector3.UP * (0.6 + up)).normalized()
	else:
		var half := _turret_footprint(tracked)
		var yaw := Basis(Vector3.UP, tracked.state.turret_yaw)
		p = pivot + yaw * Vector3(radial.x * half.x, 0.07, radial.z * half.y)
		d = (yaw * radial + Vector3.UP * up).normalized()
	return Transform3D(Basis(Vector3.ZERO, d, Vector3.ZERO), p)


## JUG-238: medio ancho y medio largo (m) de la planta de la torreta, de sus mallas sin el cañón (x: lo más ancho;
## z: lo que sale hacia atrás, que no tiene cañón), para que los sopletes salgan por fuera de la torreta (dentro de su
## malla no se verían: el rayo de la llama corta en lo ya dibujado). Se calcula una vez por vehículo (meta).
func _turret_footprint(tracked: TrackedVehicle) -> Vector2:
	if tracked.has_meta("jug238_turret_half"):
		return tracked.get_meta("jug238_turret_half")
	var size := tracked.definition.turret_size
	var half := Vector2(size.x * 0.5, size.z * 0.42)
	var turret := tracked.turret_node
	if turret != null and is_instance_valid(turret):
		var to_local := turret.global_transform.affine_inverse()
		var box := AABB()
		var any := false
		for node in turret.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			var b := (to_local * mi.global_transform) * mi.get_aabb()
			box = b if not any else box.merge(b)
			any = true
		if any:
			half = Vector2(maxf(absf(box.position.x), absf(box.end.x)), maxf(box.end.z, size.z * 0.5)) * 0.92
	tracked.set_meta("jug238_turret_half", half)
	return half


## JUG-238: abanico de chispas de un soplete que prende (más cuanto más largo) y a veces una trazadora.
func _torch_sparks(at: Vector3, dir: Vector3, length: float) -> void:
	var n := int(COOKOFF_TORCH_SPARKS * (0.5 + length))
	for k in n:
		var d := (dir + _random_unit() * 0.55 + Vector3.UP * 0.2).normalized()
		var life := _rng.randf_range(0.2, 0.8)
		_embers.add(at, d * _rng.randf_range(6.0, 24.0), life, _rng.randf_range(0.02, 0.04), SPARK_COLOR, life)
	if _rng.randf() < COOKOFF_TORCH_TRACER_CHANCE:
		var d := (dir + Vector3.UP * _rng.randf_range(0.2, 1.0) + _random_unit() * 0.3).normalized()
		var life := _rng.randf_range(1.0, 2.2)
		_sparks.add(at, d * _rng.randf_range(30.0, 55.0), life, _rng.randf_range(0.05, 0.08), TRACER_COLOR, life)


func _step_blasts(delta: float, box: AABB) -> AABB:
	var i := 0
	while i < _blasts.size():
		var b := _blasts[i]
		b.age += delta
		var t := b.age / b.life
		if t >= 1.0:
			if b.vdb >= 0:
				_vdb_boxes[b.vdb].visible = false
			_blasts.remove_at(i)
			continue
		if b.vdb >= 0:
			_draw_vdb_blast(b, t, delta)
			i += 1
			continue
		if not b.lobes.is_empty():
			box = _draw_fireball(b, t, delta, box)
			i += 1
			continue
		var r := b.radius * (1.0 - exp(-b.age * 7.0)) * (1.0 + 0.25 * t)
		# JUG-229: la bola sube con el sombrero del hongo (la del cohete casi no sube).
		var lift := b.age * 2.5 if b.rise <= 0.0 else b.rise * 0.75 * (1.0 - exp(-b.age / MUSHROOM_RISE_SECONDS))
		var center := b.center + Vector3.UP * (r * 0.35 + lift)
		var intensity := 1.4 * (1.0 - smoothstep(0.55, 1.0, t))
		var xf := Transform3D(Basis.IDENTITY.scaled(Vector3(2.0 * r, 2.2 * r, 2.0 * r)), center)
		box = _add_flame_xf(xf, 2, intensity, b.phase, t, box)
		_light_requests.append([center, BLAST_LIGHT_ENERGY * (1.0 - t) * (1.0 - t), 3.0])
		var fluid := _fluid_at(b.center, true)
		if fluid != null and t < 0.75 and b.rise <= 0.0 and b.radius > 2.0:
			# La bola sube y deja hollín detrás (el tallo del hongo) y fuego dentro.
			fluid.add_hot_smoke(center + Vector3.UP * r * 0.4, r * 0.5, 0.0, 6.0 * delta, 2.0 - t, Vector3.UP * 6.0)
		i += 1
	return box


## JUG-229: el hongo en el fluido. El sombrero sube hasta `height` (subida que se frena) inyectando hollín caliente
## (lo sube el calor) y un anillo en su borde que sale hacia afuera y abajo (el humo se enrolla: sombrero); debajo,
## el tallo (hollín más fino que sube desde el suelo). El calor (fuego que brilla) se apaga en el primer segundo.
func _step_mushrooms(delta: float) -> void:
	var i := 0
	while i < _mushrooms.size():
		var m := _mushrooms[i]
		m.age += delta
		if m.age >= MUSHROOM_SECONDS:
			_mushrooms.remove_at(i)
			continue
		var fluid := _fluid_at(m.center, false)
		# JUG-234: el humo del hongo entra recién cuando la bola de fuego se apaga (MUSHROOM_DELAY_SECONDS): antes entraba
		# desde el primer cuadro con fuego dentro y, delante de la bola, la teñía de caqui (gris) o marrón (hollín).
		if fluid != null and m.age >= MUSHROOM_DELAY_SECONDS:
			var k := exp(-m.age / MUSHROOM_RISE_SECONDS)
			var h := m.height * (1.0 - k)
			var rise_speed := m.height * k / MUSHROOM_RISE_SECONDS
			var fade := 1.0 - smoothstep(MUSHROOM_SECONDS * 0.5, MUSHROOM_SECONDS, m.age)
			var heat := lerpf(1.0, 0.9, smoothstep(0.0, 2.0, m.age))
			var cap := m.center + Vector3.UP * (h + m.radius * 0.3)
			var cap_r := m.radius * lerpf(0.5, 0.85, minf(m.age / 1.5, 1.0))
			# JUG-232: nube irregular, no un hongo parejo: bocanadas al azar dentro del sombrero, unas grises claras
			# (pólvora y polvo) y otras de hollín negro; el borde se enrolla en pocos lugares al azar.
			for j in 3:
				var off := _random_unit() * cap_r * 0.7
				off.y *= 0.5
				var grey := _rng.randf()
				# JUG-241: más hollín (video de la explosión en cámara lenta: nube gris oscura casi negra, no gris clara).
				# JUG-244: casi todo hollín (el gris claro que quedaba se veía blanco al sol).
				fluid.add_hot_smoke(cap + off, cap_r * _rng.randf_range(0.35, 0.6), (0.06 + 0.22 * grey) * delta * fade,
					(1.3 + 1.7 * (1.0 - grey)) * delta * fade, heat,
					Vector3.UP * rise_speed * _rng.randf_range(0.6, 1.1) + _unit(off, Vector3.UP) * 1.5)
			for j in 2:
				var yaw := _rng.randf_range(0.0, TAU)
				var out := Vector3(cos(yaw), 0.0, sin(yaw))
				fluid.add_hot_smoke(cap + out * cap_r * 1.05, cap_r * 0.4, 0.1 * delta * fade, 1.3 * delta * fade,
					minf(heat, 1.0), out * 3.5 + Vector3.UP * (rise_speed * 0.4 - 2.0))
			# Tallo (más gris: polvo y pólvora que sube detrás de la bola).
			if h > m.radius:
				for j in 3:
					var f := (j + 0.5) / 3.0
					var at := m.center + Vector3.UP * (0.6 + (h - cap_r) * f) + _random_unit() * m.radius * 0.15
					fluid.add_hot_smoke(at, m.radius * 0.28, 0.1 * delta * fade, 1.0 * delta * fade, 1.0,
						Vector3.UP * (2.0 + rise_speed * 0.6))
		i += 1


## JUG-229: vuelo de los pedazos (paso de física: el rayo al suelo es seguro aquí). Gravedad, giro, rebote contra el
## suelo con rozamiento; quietos un rato, se hunden y se van.
func _physics_process(delta: float) -> void:
	if not _wreck.flights.is_empty():
		_step_turret_flights(delta)
	if _pieces.is_empty():
		return
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var i := 0
	while i < _pieces.size():
		var p := _pieces[i]
		p.age += delta
		if p.burn > 0.0:
			p.burn = maxf(p.burn - delta, 0.0)
		if p.resting:
			p.rest_age += delta
			if p.rest_age >= DEBRIS_REST_SECONDS + DEBRIS_SINK_SECONDS:
				_pieces.remove_at(i)
				continue
			if p.rest_age > DEBRIS_REST_SECONDS:
				p.position += Vector3.DOWN * delta * maxf(p.size.y, 0.2) / DEBRIS_SINK_SECONDS * 1.5
			i += 1
			continue
		p.velocity += Vector3.DOWN * 9.8 * delta
		p.velocity *= 1.0 - 0.04 * delta
		var next := p.position + p.velocity * delta
		var half := maxf(p.size.y, minf(p.size.x, p.size.z) * 0.3) * 0.5
		if space != null:
			_debris_ray.from = p.position
			_debris_ray.to = next + Vector3.DOWN * half
			var hit := space.intersect_ray(_debris_ray)
			if not hit.is_empty():
				var n: Vector3 = hit["normal"]
				next = (hit["position"] as Vector3) + n * half
				var vn := n * p.velocity.dot(n)
				var vt := p.velocity - vn
				p.velocity = vt * DEBRIS_FRICTION - vn * DEBRIS_BOUNCE
				p.spin *= 0.5
				if p.velocity.length() < 1.6:
					p.resting = true
					p.velocity = Vector3.ZERO
					# Se apoya plano sobre el suelo (eje corto según la normal), con su giro alrededor de ella.
					var side := n.cross(p.basis.x).normalized() if absf(n.dot(p.basis.x)) < 0.95 else n.cross(Vector3.FORWARD).normalized()
					p.basis = Basis(side.cross(n).normalized(), n, side).orthonormalized()
		p.position = next
		if not p.resting and p.spin.length_squared() > 0.0001:
			p.basis = Basis(p.spin.normalized(), p.spin.length() * delta) * p.basis
			p.basis = p.basis.orthonormalized()
		i += 1


## JUG-229: dibujo de los pedazos (MultiMesh), llama de los que arden (caja de llama chica, brasas y estela de humo
## en el fluido) y los grandes que se mueven como cuerpos en el fluido (SmokeVolumes.add_frame_body).
func _step_debris_draw(delta: float, box: AABB) -> AABB:
	debris_bodies_last = 0
	var layers: Array[MultiMeshInstance3D] = [_debris, _debris_wheels, _debris_tracks]
	var counts: Array[int] = [0, 0, 0]
	for p in _pieces:
		counts[p.shape] += 1
	for s in layers.size():
		layers[s].multimesh.visible_instance_count = counts[s]
		layers[s].visible = counts[s] > 0
		counts[s] = 0
	if _pieces.is_empty():
		return box
	var bounds := AABB(_pieces[0].position, Vector3.ZERO)
	for k in _pieces.size():
		var p := _pieces[k]
		var mm := layers[p.shape].multimesh
		mm.set_instance_transform(counts[p.shape], Transform3D(p.basis.scaled_local(p.size), p.position))
		mm.set_instance_color(counts[p.shape], p.color)
		counts[p.shape] += 1
		bounds = bounds.expand(p.position)
		var moving := not p.resting and p.velocity.length() > SmokeVolumes.BODY_MIN_SPEED
		if p.burn > 0.0:
			var level := clampf(p.burn / 3.0, 0.0, 1.0) * (0.75 + 0.25 * sin(_now * 13.0 + p.phase))
			var w := clampf(maxf(p.size.x, p.size.z), 0.4, 1.2)
			var trail := Vector3.ZERO if not moving else -p.velocity.normalized() * minf(p.velocity.length() * 0.04, 0.5)
			box = _add_flame(p.position + Vector3.DOWN * 0.15, w, w * 1.8, 0, level, p.phase, 0.0, trail, box)
			if _rng.randf() < delta * 6.0:
				var life := _rng.randf_range(0.5, 1.2)
				_embers.add(p.position, p.velocity * 0.3 + (Vector3.UP + _random_unit() * 0.4) * 3.0, life, 0.025,
					SPARK_COLOR, life)
			var fluid := _fluid_at(p.position, false)
			if fluid != null:
				var amount := 2.2 * delta * level
				# JUG-244: menos gris (0,3 → 0,08).
				fluid.add_hot_smoke(p.position + Vector3.UP * 0.4, 0.4, amount * 0.08, amount, 1.0 + 0.4 * level,
					p.velocity * 0.25 + Vector3.UP * 1.5)
		var longest := maxf(p.size.x, p.size.z)
		if moving and longest >= DEBRIS_BIG_M and smoke_volumes != null:
			# Cápsula a lo largo del lado largo de la chapa; radio de media celda como mínimo.
			var axis := (p.basis.x if p.size.x >= p.size.z else p.basis.z).normalized() * (longest * 0.5)
			var radius := maxf(minf(p.size.x, p.size.z) * 0.5, 0.35)
			smoke_volumes.add_frame_body(p.position - axis, p.position + axis, radius, p.velocity)
			debris_bodies_last += 1
	for layer in layers:
		layer.multimesh.custom_aabb = bounds.grow(3.0)
	return box


## Llama de ancho `w` y alto `h` (m) con la base en `base` (o el centro, con `centered`), inclinada con el viento.
func _add_flame(base: Vector3, w: float, h: float, kind: int, intensity: float, phase: float, extra: float, lean: Vector3,
		box: AABB, centered: bool = false) -> AABB:
	var up := (Vector3.UP + lean).normalized()
	var x := up.cross(Vector3.FORWARD).normalized()
	var z := x.cross(up).normalized()
	var center := base if centered else base + up * (h * 0.5 - 0.25)
	var xf := Transform3D(Basis(x * w, up * h, z * w), center)
	return _add_flame_xf(xf, kind, intensity, phase, extra, box)


func _add_flame_xf(xf: Transform3D, kind: int, intensity: float, phase: float, extra: float, box: AABB) -> AABB:
	if _flame_count >= MAX_FLAMES:
		return box
	var fm := _flames.multimesh
	fm.set_instance_transform(_flame_count, xf)
	fm.set_instance_custom_data(_flame_count, Color(float(kind), intensity, phase, extra))
	var b := xf * AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
	box = b if _flame_count == 0 else box.merge(b)
	_flame_count += 1
	return box


## Llamas dibujadas este cuadro (pruebas).
func flame_count() -> int:
	return _flame_count


func _flash(at: Vector3, size: float, seconds: float) -> void:
	var slot := _next_flash
	_next_flash = (_next_flash + 1) % MAX_FLASHES
	var mm := _flashes.multimesh
	mm.visible_instance_count = maxi(mm.visible_instance_count, slot + 1)
	mm.set_instance_transform(slot, Transform3D(Basis.IDENTITY, at))
	mm.set_instance_custom_data(slot, Color(_now, _rng.randf_range(0.0, 100.0), size * _rng.randf_range(0.85, 1.15), seconds))
	var grown := AABB(at - Vector3.ONE * size, Vector3.ONE * size * 2.0)
	mm.custom_aabb = grown if not _flashes.visible else mm.custom_aabb.merge(grown)
	_last_flash_at = _now
	_flashes.visible = true


func _flash_light(at: Vector3, energy: float, light_range: float = 7.0) -> void:
	var light := _flash_lights[_next_flash_light]
	light.omni_range = light_range
	_flash_light_age[_next_flash_light] = 0.0
	_next_flash_light = (_next_flash_light + 1) % MAX_FLASH_LIGHTS
	light.global_position = at
	light.light_energy = energy
	light.set_meta("energy", energy)
	light.visible = true


func _step_flash_lights(delta: float) -> void:
	for i in _flash_lights.size():
		if _flash_light_age[i] == INF:
			continue
		_flash_light_age[i] += delta
		var t := _flash_light_age[i] / FLASH_LIGHT_SECONDS
		if t >= 1.0:
			_flash_light_age[i] = INF
			_flash_lights[i].visible = false
		else:
			_flash_lights[i].light_energy = float(_flash_lights[i].get_meta("energy", FLASH_LIGHT_ENERGY)) * (1.0 - t) * (1.0 - t)


## Reparte las MAX_FIRE_LIGHTS luces entre los pedidos más fuertes (por cercanía a la cámara).
func _assign_fire_lights() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := camera.global_position if camera != null else Vector3.ZERO
	if _light_requests.size() > MAX_FIRE_LIGHTS:
		_light_requests.sort_custom(func(a: Array, b: Array) -> bool:
			return float(a[1]) / maxf(eye.distance_squared_to(a[0]), 25.0) > float(b[1]) / maxf(eye.distance_squared_to(b[0]), 25.0))
	for i in _fire_lights.size():
		var light := _fire_lights[i]
		if i < _light_requests.size() and float(_light_requests[i][1]) > 0.01:
			light.global_position = _light_requests[i][0]
			light.light_energy = float(_light_requests[i][1])
			light.visible = true
		else:
			light.visible = false


## Luces encendidas ahora (pruebas).
func lights_on() -> int:
	var n := 0
	for light in _flash_lights + _fire_lights:
		if light.visible:
			n += 1
	return n


## El agujero recién hecho brilla al rojo y se enfría en HOLE_GLOW_SECONDS.
func _step_glow() -> void:
	var i := 0
	while i < _glowing.size():
		var d := _glowing[i]
		if not is_instance_valid(d):
			_glowing.remove_at(i)
			continue
		var t := (_now - float(d.get_meta("born", _now))) / HOLE_GLOW_SECONDS
		if t >= 1.0:
			d.emission_energy = 0.0
			_glowing.remove_at(i)
			continue
		d.emission_energy = 3.0 * (1.0 - t) * (1.0 - t)
		i += 1


func _fluid_at(at: Vector3, may_open: bool) -> SmokeFluid:
	if smoke_volumes == null or not SmokeFluid.available():
		return null
	var open := may_open
	if open:
		var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
		if camera != null and camera.global_position.distance_to(at) > FIRE_NEW_VOLUME_M:
			open = false
	var fluid := smoke_volumes.fire_volume(at, open)
	# JUG-261: el humo negro de los vehículos no se aclara (el de las explosiones sí).
	if fluid != null:
		fluid.keep_soot_black()
	return fluid


func _random_unit() -> Vector3:
	var z := _rng.randf_range(-1.0, 1.0)
	var a := _rng.randf_range(0.0, TAU)
	var s := sqrt(1.0 - z * z)
	return Vector3(s * cos(a), s * sin(a), z)


static func _unit(v: Vector3, fallback: Vector3) -> Vector3:
	return v.normalized() if v.length_squared() > 0.000001 else fallback


# --- JUG-232: explosión catastrófica ---------------------------------------------------------

func _make_debris_layer(node_name: String, mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = MAX_DEBRIS
	mm.visible_instance_count = 0
	var layer := MultiMeshInstance3D.new()
	layer.name = node_name
	layer.multimesh = mm
	layer.visible = false
	add_child(layer)
	return layer


## Tramo de oruga: 11 eslabones (cajitas) a lo largo de x en 1 × 1 × 1 m, con su diente al medio; se escala al largo,
## grosor y ancho del tramo.
static func _track_mesh(material: Material) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var link := BoxMesh.new()
	link.size = Vector3(0.07, 1.0, 1.0)
	var tooth := BoxMesh.new()
	tooth.size = Vector3(0.05, 1.4, 0.16)
	var n := 11
	for k in n:
		var x := -0.5 + (k + 0.5) / n
		tool.append_from(link, 0, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)))
		tool.append_from(tooth, 0, Transform3D(Basis.IDENTITY, Vector3(x, 0.5, 0.0)))
	var mesh := tool.commit()
	mesh.surface_set_material(0, material)
	return mesh


## Onda de choque (esfera con explosion_shock.gdshader) y la luz grande de la explosión.
func _make_explosion_extras() -> void:
	_shock_material = ShaderMaterial.new()
	_shock_material.shader = SHOCK_SHADER
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	sphere.material = _shock_material
	_shock = MeshInstance3D.new()
	_shock.name = "ShockWave"
	_shock.mesh = sphere
	_shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock.visible = false
	add_child(_shock)
	_boom_light = _make_light("ExplosionLight", EXPLOSION_LIGHT_COLOR, EXPLOSION_LIGHT_RANGE_M)


## (1) La bola de fuego grande: una bola central y FIREBALL_LOBES bolsas que crecen casi a la vez (cada una un poco
## después), suben por el calor, se enfrían de afuera hacia adentro y se envuelven en hollín; el fluido recibe fuego y
## humo en esas bolsas (sigue la forma y la deja como nube).
func _draw_fireball(b: Blast, t: float, delta: float, box: AABB) -> AABB:
	var grow := 1.0 - exp(-b.age * FIREBALL_GROW_PER_S)
	var lift := b.rise * (1.0 - exp(-b.age / 1.2))
	var r := b.radius * 0.7 * grow * (1.0 + 0.15 * t)
	var main := b.center + Vector3.UP * (b.radius * 0.5 * grow + lift)
	var intensity := 1.5 * (1.0 - smoothstep(0.55, 1.0, t))
	box = _add_flame_xf(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.2 * r), main), 2, intensity, b.phase, t, box)
	var fluid := _fluid_at(b.center, true)
	for k in b.lobes.size():
		var l := b.lobes[k]
		var dir := Vector3(l.x, l.y, l.z)
		var g := 1.0 - exp(-maxf(b.age - 0.025 * k, 0.0) * FIREBALL_GROW_PER_S)
		var rk := b.radius * l.w * g * (1.0 + 0.2 * t)
		var at := main + dir * b.radius * 0.62 * g + Vector3.UP * lift * 0.3 * maxf(dir.y, 0.0)
		box = _add_flame_xf(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.2 * rk), at), 2, intensity * 0.95,
			b.phase + 3.7 * (k + 1), minf(t * (1.05 + 0.04 * k), 1.0), box)
		# Dos bolsas por cuadro al fluido (se turnan): fuego que brilla y, al enfriarse, hollín.
		# JUG-234: el humo del fluido entra recién cuando la bola se apaga (t 0,35–0,75) y adentro: antes entraba desde
		# el principio, envolvía la bola y la teñía (gris encima del naranja: caqui; hollín con fuego: marrón).
		if fluid != null and t > 0.35 and t < 0.75 and (k + Engine.get_process_frames()) % 3 == 0:
			fluid.add_hot_smoke(at, rk * 0.5, 1.5 * delta, (1.0 + 1.5 * smoothstep(0.35, 0.6, t)) * delta, 1.0,
				Vector3.UP * 3.0 + dir * 2.0 * (1.0 - t))
	if fluid != null and t > 0.35 and t < 0.75:
		# JUG-234: menos humo gris (6 → 1,5) y más hollín: más fuego que humo, como en las fotos.
		fluid.add_hot_smoke(main, r * 0.5, 1.5 * delta, (1.0 + 1.5 * smoothstep(0.35, 0.6, t)) * delta, 1.0,
			Vector3.UP * 4.0)
	return box


## Onda de choque, luz de la explosión, torretas en vuelo (estela) y cascos ardiendo.
func _step_explosion_extras(delta: float) -> void:
	_step_dust_ring(delta)
	if _shock_age < SHOCK_SECONDS:
		_shock_age += delta
		var t := _shock_age / SHOCK_SECONDS
		_shock.visible = t < 1.0
		if _shock.visible:
			var r := maxf(SHOCK_SPEED_M_S * _shock_age, 2.0)
			_shock.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r), _shock_center)
			_shock_material.set_shader_parameter("strength", 1.0 - t)
			_shock_material.set_shader_parameter("condensation", 1.0 - smoothstep(0.0, 0.5, t))
	elif _shock.visible:
		_shock.visible = false
	if _boom_age < EXPLOSION_LIGHT_SECONDS:
		_boom_age += delta
		var t := _boom_age / EXPLOSION_LIGHT_SECONDS
		if t >= 1.0:
			_boom_light.visible = false
		else:
			var flash := 2.5 * (1.0 - smoothstep(0.0, 0.15, _boom_age))
			var flicker := 0.85 + 0.15 * sin(_now * 31.0) * sin(_now * 11.0)
			_boom_light.light_energy = EXPLOSION_LIGHT_ENERGY * ((1.0 - t) * (1.0 - t) * flicker + flash)
			_boom_light.global_position = _boom_at + Vector3.UP * FIREBALL_RISE_M * 0.6 * t
	for f in _wreck.flights:
		if f.resting or not f.tossed or f.copy == null or not is_instance_valid(f.copy):
			continue
		# La torreta en el aire deja una estela de humo negro con algo de fuego y brasas.
		var at := f.copy.global_transform * f.box.get_center()
		var fluid := _fluid_at(at, false)
		if fluid != null:
			fluid.add_hot_smoke(at, 0.8, 0.5 * delta, 6.0 * delta, 1.5, Vector3.UP * 1.0)
		if _rng.randf() < delta * 30.0:
			var life := _rng.randf_range(0.4, 1.0)
			_embers.add(at, _random_unit() * 4.0, life, 0.04, SPARK_COLOR, life)
	var i := 0
	while i < _wrecks.size():
		var w := _wrecks[i]
		var v: Node3D = w["vehicle"]
		if v == null or not is_instance_valid(v):
			for id: int in w["fires"]:
				stop_fire(id)
			_wrecks.remove_at(i)
			continue
		var age := float(w["age"]) + delta
		w["age"] = age
		if age > WRECK_FIRE_FULL_SECONDS:
			var level := lerpf(WRECK_FIRE_INTENSITY, WRECK_FIRE_LOW, smoothstep(WRECK_FIRE_FULL_SECONDS, WRECK_FIRE_FULL_SECONDS + 60.0, age))
			for id: int in w["fires"]:
				set_fire_intensity(id, level)
		i += 1


## Paso de física de las torretas en vuelo: al tocar el suelo, polvo y brasas; quieta la que voló, se prende.
func _step_turret_flights(delta: float) -> void:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	for f in _wreck.step(delta, space, _rng):
		var at := f.copy.global_transform * f.box.get_center()
		if smoke_volumes != null:
			smoke_volumes.add_earth_puff(at + Vector3.DOWN * 0.3, 1.6 if f.tossed else 0.7)
		for k in (24 if f.tossed else 8):
			var life := _rng.randf_range(0.4, 1.2)
			_embers.add(at, (_random_unit() + Vector3.UP).normalized() * _rng.randf_range(3.0, 9.0), life, 0.035,
				SPARK_COLOR, life)
	for f in _wreck.flights:
		if f.resting and f.tossed and f.fire_id < 0 and is_instance_valid(f.copy):
			# JUG-234: 0,8 → 0,5 (una torreta caída arde con lo que tiene adentro: una llama de 4 m la tapaba entera).
			# JUG-236: chica (0,4) y por una abertura: la escotilla o el aro, lo que haya quedado más arriba.
			var opening := _turret_wreck_opening(f)
			f.fire_id = start_fire(f.copy, Vector3(opening.x, opening.y, opening.z), 0.4)
			var fire := _fire(f.fire_id)
			if fire != null:
				fire.age = FIRE_GROW_SECONDS * 0.5
				fire.opening = -1
				fire.width = opening.w


## JUG-236: abertura de la torreta caída (local de su copia, que es el del nodo de la torreta con el origen en el aro;
## ancho en w): la que quedó más arriba entre las escotillas y el aro (si cayó dada vuelta).
func _turret_wreck_opening(f: VehicleWreckFx.Flight) -> Vector4:
	var candidates: Array[Vector4] = [Vector4(0.0, 0.05, 0.0, OPENING_RING_M * 0.8)]
	var tracked := f.vehicle as TrackedVehicle
	var layout := tracked.damage_model.layout if tracked != null and tracked.damage_model != null else null
	if layout != null:
		for hatch in layout.turret_hatches:
			var p := hatch - layout.turret_pivot
			candidates.append(Vector4(p.x, p.y, p.z, OPENING_HATCH_M))
	var xf := f.copy.global_transform
	var best := candidates[0]
	var best_y := -INF
	for c in candidates:
		var y := (xf * Vector3(c.x, c.y, c.z)).y
		if y > best_y:
			best_y = y
			best = c
	return best


## (4, 5) Chorros y cook-off de lo que queda: por el aro abierto (si la torreta voló) o por las dos escotillas de la
## torreta, y hacia atrás por la puerta de la rampa; estallidos de munición en todas direcciones durante
## AFTERMATH_SECONDS.
func _start_aftermath(vehicle: Node3D, local_point: Vector3, flight: VehicleWreckFx.Flight) -> void:
	var c := Cookoff.new()
	c.vehicle = vehicle
	c.wild = true
	c.seconds = AFTERMATH_SECONDS
	c.phase = _rng.randf_range(0.0, 50.0)
	c.next_pop = 0.15
	var tracked := vehicle as TrackedVehicle
	if tracked != null and tracked.rig != null and tracked.definition != null:
		var pivot := tracked.rig.turret_pivot
		var size := tracked.definition.turret_size
		var yaw := Basis(Vector3.UP, tracked.state.turret_yaw)
		if flight != null and flight.tossed:
			c.vents.append(pivot + Vector3.UP * 0.1)
			c.dirs.append(Vector3.ZERO)
			c.widths.append(1.6)
		else:
			for s in [-1.0, 1.0]:
				c.vents.append(pivot + yaw * Vector3(s * size.x * 0.25, size.y + 0.05, size.z * 0.1))
				c.dirs.append(Vector3.ZERO)
				c.widths.append(0.9)
		c.vents.append(Vector3(0.0, pivot.y * 0.65, tracked.definition.hull_length * 0.5 - 0.1))
		c.dirs.append(Vector3(0.0, 0.0, 0.8))
		c.widths.append(0.75)
	else:
		c.vents.append(local_point)
		c.dirs.append(Vector3.ZERO)
		c.widths.append(1.0)
	c.surge.resize(c.vents.size())
	_cookoffs.append(c)


## Un estallido de la munición que queda: destello chico, trazadoras y pedazos encendidos en cualquier dirección (algo
## hacia arriba); a veces uno grande con bocanada gris blanca de pólvora.
func _aftermath_pop(c: Cookoff, xf: Transform3D) -> void:
	var vent := xf * c.vents[_rng.randi_range(0, c.vents.size() - 1)]
	var at := vent + _random_unit() * 0.6 + Vector3.UP * 0.4
	var big := _rng.randf() < 0.18
	_flash(at, 3.5 if big else _rng.randf_range(1.0, 2.2), 0.07)
	var n := 22 if big else _rng.randi_range(3, 8)
	for k in n:
		var d := (_random_unit() + Vector3.UP * 0.35).normalized()
		var life := _rng.randf_range(0.6, 2.0)
		var tracer := k % 3 == 0
		var speed := _rng.randf_range(18.0, 55.0) if tracer else _rng.randf_range(6.0, 20.0)
		_embers.add(at, d * speed, life, _rng.randf_range(0.04, 0.08), TRACER_COLOR if tracer else SPARK_COLOR, life)
	if big:
		_light_requests.append([at, COOKOFF_LIGHT_ENERGY * 1.5, 2.5])
		var fluid := _fluid_at(at, false)
		if fluid != null:
			# JUG-244: más hollín que gris (1,2/0,3 → 0,3/1,0).
			fluid.add_hot_smoke(at, 0.9, 0.3, 1.0, 1.6, Vector3.UP * 3.0, 6.0)


## (7) El casco queda ardiendo fuerte (ya crecido): en el compartimiento de la torreta, el motor (adelante a la
## derecha) y atrás; arde WRECK_FIRE_FULL_SECONDS y después baja a WRECK_FIRE_LOW. Uno por vehículo.
func _start_wreck_fires(vehicle: Node3D) -> void:
	for w in _wrecks:
		if w["vehicle"] == vehicle:
			return
	# JUG-236: solo por las aberturas (escotillas o el aro si la torreta voló o saltó, la rejilla del motor y la puerta
	# de atrás si está abierta); antes tres fuegos sobre la cubierta, de chapa sin abertura.
	var points: Array[Vector3] = []
	var kinds: Array[int] = []
	for kind in [Opening.COMMANDER, Opening.GUNNER, Opening.ENGINE, Opening.REAR]:
		var o := _opening(vehicle, kind)
		var p := Vector3(o.x, o.y, o.z)
		if o.w > 0.0 and not points.has(p):
			points.append(p)
			kinds.append(kind)
	if points.is_empty():
		points.append(Vector3(0.0, 1.5, 0.0))
		kinds.append(-1)
	var ids: Array[int] = []
	for k in points.size():
		var id := start_fire(vehicle, points[k], WRECK_FIRE_INTENSITY * (0.75 if kinds[k] == Opening.ENGINE else 1.0))
		var fire := _fire(id)
		if fire != null:
			fire.age = FIRE_GROW_SECONDS * 0.7
			fire.opening = kinds[k]
		ids.append(id)
	_wrecks.append({"vehicle": vehicle, "fires": ids, "age": 0.0})


## JUG-232: deja `vehicle` como antes de explotar en lo que dibuja esto (reparar de laboratorio): vuelve la torreta,
## se apagan los fuegos del casco y el cook-off de lo que quedaba. VehicleDamageModel.dev_restore lo llama.
func clear_vehicle(vehicle: Node3D) -> void:
	for id in _wreck.clear(vehicle):
		stop_fire(id)
	var i := 0
	while i < _wrecks.size():
		if _wrecks[i]["vehicle"] == vehicle:
			for id: int in _wrecks[i]["fires"]:
				stop_fire(id)
			_wrecks.remove_at(i)
			continue
		i += 1
	i = 0
	while i < _cookoffs.size():
		if _cookoffs[i].vehicle == vehicle:
			_cookoffs.remove_at(i)
			continue
		i += 1


## Torretas en vuelo o caídas (pruebas).
func turret_flight(vehicle: Node3D) -> VehicleWreckFx.Flight:
	return _wreck.flight_of(vehicle)


## Cascos ardiendo tras una explosión (pruebas).
func wreck_count() -> int:
	return _wrecks.size()


## Onda de choque a la vista (pruebas).
func shock_visible() -> bool:
	return _shock.visible


## Luz de la explosión encendida (pruebas).
func explosion_light_on() -> bool:
	return _boom_light.visible


## Altura del suelo bajo `at` (capa DEBRIS_GROUND_MASK); si no hay o no se puede mirar, `fallback`.
func _ground_below(at: Vector3, fallback: float) -> float:
	if not is_inside_tree():
		return fallback
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 6.0, DEBRIS_GROUND_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return (hit["position"] as Vector3).y if not hit.is_empty() else fallback


# --- Texturas de las marcas (se hacen una vez) ----------------------------------------------

## [rayón albedo, rayón ORM, agujero albedo, agujero ORM, agujero brillo, quemadura albedo].
static func _mark_textures_get() -> Array[Texture2D]:
	if not _mark_textures.is_empty():
		return _mark_textures
	var noise := FastNoiseLite.new()
	noise.seed = 227
	noise.frequency = 0.05
	noise.fractal_octaves = 3
	# Rayón (JUG-229: más ancho y con halo): surco brillante de metal pelado a lo largo (z del decal = v), borde de
	# pintura levantada y un halo de chamuscado oscuro alrededor que lo hace legible de lejos.
	var sw := 32
	var sh := 128
	var scratch := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	var scratch_orm := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
	for y in sh:
		var v := float(y) / (sh - 1)
		# Entra fino, se ensancha y termina de golpe donde se fue el proyectil.
		var taper := smoothstep(0.0, 0.3, v) * (1.0 - smoothstep(0.9, 1.0, v))
		for x in sw:
			var u := (float(x) / (sw - 1)) * 2.0 - 1.0
			var wob := noise.get_noise_2d(7.0, y * 0.9) * 0.12
			var r := absf(u + wob) / maxf(taper, 0.05)
			var groove := 1.0 - smoothstep(0.18, 0.3, r)
			var rim := (1.0 - smoothstep(0.3, 0.45, r)) * (1.0 - groove)
			var halo := (1.0 - smoothstep(0.45, 1.0, r + noise.get_noise_2d(x * 3.0, y * 0.8) * 0.2)) * (1.0 - groove) * (1.0 - rim)
			var shine := 0.92 + 0.08 * noise.get_noise_2d(x * 2.0, y * 0.5)
			var col := Color(0.03, 0.028, 0.025).lerp(Color(0.06, 0.05, 0.045), halo)
			col = col.lerp(Color(shine, shine * 0.97, shine * 0.92), groove)
			var alpha := groove + rim * 0.95 + halo * 0.6
			scratch.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(alpha, 0.0, 1.0) * minf(taper * 3.0, 1.0)))
			# Poco metálico: con metálico 1 reflejaba el entorno (oscuro) y el surco salía marrón oscuro.
			scratch_orm.set_pixel(x, y, Color(1.0, lerpf(0.85, 0.4, groove), groove * 0.3, 1.0))
	# Agujero (JUG-229): hueco negro chico (radio 0,055 del lado del decal: 12,7 → 2 cm, 25 → 3,9 cm), labio de metal
	# arrancado brillante, anillo de pintura saltada (chapa clara a manchas) y aureola de hollín con estrella de
	# quemado hasta ~0,45: de lejos se lee la mancha oscura con el punto claro alrededor del hueco.
	var hs := 128
	var hole := Image.create(hs, hs, false, Image.FORMAT_RGBA8)
	var hole_orm := Image.create(hs, hs, false, Image.FORMAT_RGBA8)
	var hole_glow := Image.create(hs, hs, false, Image.FORMAT_RGBA8)
	for y in hs:
		for x in hs:
			var p := Vector2(float(x) / (hs - 1), float(y) / (hs - 1)) - Vector2(0.5, 0.5)
			var ang := atan2(p.y, p.x)
			var jag := noise.get_noise_2d(x * 1.6, y * 1.6) * 0.012
			var r := p.length() + jag
			var core := 1.0 - smoothstep(0.042, 0.05, r)
			# JUG-239 (foto real de agujeros de 25 mm): el labio se abre en pétalos desparejos de chapa arrancada y la
			# pintura saltada tiene borde mordido (no un anillo redondo).
			var petals := pow(absf(sin(ang * 3.0 + noise.get_noise_2d(x * 0.2 + 11.0, y * 0.2) * 3.0)), 4.0) * 0.035
			var lip := (1.0 - smoothstep(0.052, 0.08 + petals, r)) * (1.0 - core)
			var bite := pow(absf(sin(ang * 6.0 + noise.get_noise_2d(x * 0.35 + 70.0, y * 0.35) * 5.0)), 2.0) * 0.07
			var chip_edge := 0.22 + bite + noise.get_noise_2d(x * 0.9 + 40.0, y * 0.9) * 0.1
			var chip := (1.0 - smoothstep(chip_edge - 0.02, chip_edge, r)) * (1.0 - core) * (1.0 - lip)
			# Estrella de quemado: rayos irregulares de hollín que salen del agujero.
			var rays := pow(absf(sin(ang * 5.0 + noise.get_noise_2d(x * 0.25, y * 0.25) * 4.0)), 3.0) * 0.14
			var soot_edge := 0.33 + rays + noise.get_noise_2d(x * 0.7 + 90.0, y * 0.7) * 0.05
			var soot := (1.0 - smoothstep(soot_edge - 0.1, soot_edge, r)) * (1.0 - core) * (1.0 - lip) * (1.0 - chip)
			var col := Color(0.0, 0.0, 0.0)
			col = col.lerp(Color(0.035, 0.03, 0.026), soot)
			col = col.lerp(Color(0.68, 0.66, 0.62), chip)
			col = col.lerp(Color(0.9, 0.88, 0.84), lip)
			hole.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(core + lip + chip * 0.95 + soot * 0.85, 0.0, 1.0)))
			hole_orm.set_pixel(x, y, Color(1.0, lerpf(0.95, 0.4, maxf(lip, chip * 0.6)), maxf(lip, chip) * 0.3, 1.0))
			var glow := clampf(lip + (1.0 - smoothstep(0.06, 0.13, r)) * (1.0 - core) * 0.6, 0.0, 1.0)
			hole_glow.set_pixel(x, y, Color(glow, 0.3 * glow, 0.04 * glow, 1.0))
	# Quemadura: mancha negra de hollín irregular, más densa al centro, con rayos de la onda y pintura chamuscada
	# marrón en el borde.
	var bs := 128
	var scorch := Image.create(bs, bs, false, Image.FORMAT_RGBA8)
	for y in bs:
		for x in bs:
			var p := Vector2(float(x) / (bs - 1), float(y) / (bs - 1)) - Vector2(0.5, 0.5)
			var ang := atan2(p.y, p.x)
			var n := noise.get_noise_2d(x * 0.7, y * 0.7)
			var rays := pow(absf(sin(ang * 7.0 + noise.get_noise_2d(x * 0.3, y * 0.3) * 3.0)), 6.0) * 0.18
			var r := p.length() * 2.0 + n * 0.3 - rays
			var a := 1.0 - smoothstep(0.4, 1.0, r)
			var shade := lerpf(0.015, 0.09, smoothstep(0.2, 0.95, r))
			var col := Color(shade, shade * 0.9, shade * 0.8).lerp(Color(0.16, 0.1, 0.06), smoothstep(0.65, 0.95, r) * 0.6)
			col = col * (1.0 + noise.get_noise_2d(x * 3.0, y * 3.0) * 0.25)
			# JUG-229: picaduras claras de la metralla (metal pelado) salpicadas en la mancha: de lejos la quemadura de
			# un 25 mm HEI se lee como mancha negra con puntitos claros, no solo como sombra.
			var pit := smoothstep(0.62, 0.72, noise.get_noise_2d(x * 4.1 + 300.0, y * 4.1)) * (1.0 - smoothstep(0.35, 0.8, r))
			col = col.lerp(Color(0.62, 0.6, 0.56), pit)
			scorch.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(a * 1.15, 0.0, 0.97)))
	for img in [scratch, scratch_orm, hole, hole_orm, hole_glow, scorch]:
		(img as Image).generate_mipmaps()
		_mark_textures.append(ImageTexture.create_from_image(img))
	return _mark_textures

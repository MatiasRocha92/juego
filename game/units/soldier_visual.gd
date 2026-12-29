class_name SoldierVisual
extends Node3D

## Presentación únicamente. Soldier, Locomotion, Posture y FireControl conservan
## la autoridad de movimiento, postura física y disparos. Las animaciones van en el lugar.
## Caído y vivo (D104), el cuerpo cae (`down`), queda tendido boca arriba (`lying`, o
## `dragged` si lo arrastran, o `call_help` mientras pide ayuda, D110) sujeto al nodo del
## soldado, y al tratarlo se levanta
## (`get_up`). Mientras tanto, la cadera del modelo se mantiene sobre el nodo (D107). El
## rescatista agarra, arrastra, hace RCP o trata según `Soldier.care_activity`, que solo
## escribe CasualtyCare.
## JUG-048 (D232, pedido del usuario): caído (abatido, crítico o muerto ya tendido), el cuerpo es
## un ragdoll todo el tiempo (SoldierRagdoll): cae con física desde la pose que tenía y se apoya
## en el terreno, sin pose tendida fija. Un resorte suave lleva la cadera hacia el nodo (a más de
## HIPS_TETHER); arrastrado, el pecho cuelga de las manos del que arrastra y el resto se arrastra
## por el suelo. Al levantarse, el ragdoll se funde con `get_up` y se quita. La seña de «ayuda»
## mueve el brazo derecho sin cuerpo físico. Sin ragdoll (el rig no lo permite), lo de antes.
## El fusil es un objeto propio (WeaponProp, D111): sigue al hueso `Weapon` mientras lo
## sostiene, cae con física al caer el soldado, va colgado en la espalda de quien lo
## arrastra y, tras levantarse, el soldado lo recoge (`pickup`).
## ART-011: quieto y recargando, reproduce la recarga de su postura al ritmo de la de
## WeaponComponent; el cargador del fusil sigue al hueso `Magazine`.

const RED_SCENE: PackedScene = preload("res://assets/characters/soldier_red.glb")
const BLUE_SCENE: PackedScene = preload("res://assets/characters/soldier_blue.glb")
const RED_RIFLE_SCENE: PackedScene = preload("res://assets/characters/rifle_red.glb")
const BLUE_RIFLE_SCENE: PackedScene = preload("res://assets/characters/rifle_blue.glb")
## JUG-228: variantes del cuerpo por bando (mismo esqueleto, huesos y animaciones que el soldado;
## solo cambia la malla). `crew`: la tripulación de un vehículo (conductor, tirador, jefe).
const BODY_VARIANT_DEFAULT: StringName = &""
const BODY_VARIANT_CREW: StringName = &"crew"
const BODY_VARIANT_SCENES: Dictionary = {
	&"crew": {"A": "res://assets/characters/crew_blue.glb"},
}
## Clips preparados inmutables por modelo; estado de reproducción y huesos por instancia.
static var _animation_libraries: Dictionary = {}
static var _animation_cache_connected: bool = false
## D194: un soldado que en pantalla mide menos de ANIMATION_LOD_PIXELS de alto se anima en uno de
## cada dos cuadros (alternando entre soldados). Solo presentación (§9): la simulación no lee la
## pose. Apagado, todos a cada cuadro (pruebas que miden la animación cuadro a cuadro).
static var animation_lod_enabled: bool = true
const ANIMATION_LOD_PIXELS: float = 60.0
## JUG-022: los pies al suelo real (FootPlant) solo si en pantalla mide al menos esto de alto:
## más pequeño, unos centímetros de pie hundido no llegan a dos píxeles (§9, solo presentación).
const FOOT_PLANT_PIXELS: float = 60.0
const LARGE_CHECK_FRAMES: int = 8
## JUG-023: la línea de mira sobre el ánima de cada fusil (m; tools/imported_weapon.py).
const SIGHT_HEIGHTS: Dictionary = {"A": 0.065, "B": 0.055}
## Clip con el que se calibra el ojo sobre la mira (AimPose).
const AIM_CALIBRATION_ANIMATION: StringName = &"aim"
## Alto que se toma para medir el soldado en pantalla.
const SCREEN_BODY_HEIGHT: float = 1.8
## JUG-019: fuera de la vista de la cámara se anima en uno de cada OFFSCREEN_ANIMATION_FRAMES
## cuadros (con el tiempo acumulado). Cuenta como dentro si una esfera de OFFSCREEN_MARGIN m
## alrededor del centro del cuerpo toca la vista: el cuerpo tendido o arrastrado y su sombra
## (sol a 55°: ≈ 1,3 m para 1,8 m de alto) quedan dentro. Al entrar en la vista se pone al día
## en ese mismo cuadro.
const OFFSCREEN_ANIMATION_FRAMES: int = 4
const OFFSCREEN_MARGIN: float = 4.0
## Planos de la vista del cuadro en curso, compartidos por todos los soldados.
static var _view_planes: Array[Plane] = []
static var _view_planes_frame: int = -1
static var _view_planes_camera: int = 0
const LOOP_ANIMATIONS: Array[StringName] = [&"idle", &"walk", &"run", &"aim", &"crouch_idle", &"crouch_aim",
	&"walk_back", &"wounded_walk", &"lying", &"dragged", &"drag", &"cpr", &"treat", &"call_help",
	&"idle_empty", &"walk_empty", &"kneel_slung", &"idle_slung", &"walk_slung", &"walk_aim", &"prone_idle", &"prone_aim",
	&"turn_step_empty", &"idle_high", &"crouch_idle_high", &"walk_high", &"lean_right_aim", &"lean_left_aim",
	&"crouch_lean_right_aim", &"crouch_lean_left_aim", &"walk_low",
	&"idle_compressed", &"crouch_idle_compressed", &"walk_compressed", &"sprint", &"trot_aim",
	&"walk_aim_left", &"walk_aim_right", &"walk_aim_back"]
## D118: velocidad del suelo bajo el pie apoyado de cada ciclo de pasos a velocidad 1 (m/s;
## `tools/measure_strides.py`). Se reproducen a la velocidad real del soldado dividida por
## esto, así el pie apoyado no patina. D207: los ciclos de captura de movimiento, medidos en el
## talón y la punta de la suela (`--soles --contact 0.005`; media de los dos bandos,
## logs/jug026/strides_*.log); `walk_raise_*` son el comienzo del ciclo de `walk`. `run`, en la
## partida (`tools/probe_slip.gd`): en Blender solo hay unos pocos cuadros de apoyo; a 3,5 y a
## 6 m/s el pie apoyado retrocedía el 4,8 % de la marcha con 4,175. D208: `sprint` tiene las
## piernas y la cadera de `run` (la misma captura y el mismo largo).
const STRIDE_SPEEDS: Dictionary = {
	&"walk": 2.567, &"walk_aim": 2.064, &"walk_empty": 1.875, &"walk_slung": 2.567,
	&"wounded_walk": 2.639, &"run": 4.380, &"walk_back": 1.005, &"drag": 1.020,
	&"walk_raise_low": 2.567, &"walk_raise_high": 2.567, &"walk_high": 2.567, &"walk_low": 1.596,
	&"walk_compressed": 1.622, &"sprint": 4.380, &"trot_aim": 4.380,
	&"walk_aim_left": 2.064, &"walk_aim_right": 2.064, &"walk_aim_back": 1.726,
}
## JUG-021: ciclos de pasos en los que StrideTwist gira las piernas hacia la marcha.
const TWISTED_STRIDES: Array[StringName] = [&"walk", &"walk_aim", &"walk_empty", &"walk_slung", &"wounded_walk",
	&"run", &"walk_back", &"walk_raise_low", &"walk_raise_high", &"walk_high", &"walk_low", &"walk_compressed", &"sprint",
	&"trot_aim", &"walk_aim_left", &"walk_aim_right", &"walk_aim_back"]
## JUG-031 (F2-3): hacia dónde da los pasos cada ciclo respecto a donde mira el cuerpo (rad,
## positivo a la izquierda); los que no están, hacia delante.
const STEP_ANGLES: Dictionary = {&"walk_back": PI, &"walk_aim_back": PI,
	&"walk_aim_left": PI / 2.0, &"walk_aim_right": -PI / 2.0}
## D170: el paso con el arma baja al arrancar y frenar un trote o un esprint.
const WALK_LOW_ANIMATION: StringName = &"walk_low"
## D170: esprintando, `run` solo desde esta velocidad real (m/s) y hasta bajar de
## RUN_CLIP_EXIT_SPEED; por debajo, `walk_low` (a doble velocidad cubre hasta 2,8 m/s).
const RUN_CLIP_SPEED: float = 2.8
const RUN_CLIP_EXIT_SPEED: float = 2.4
## D208: esprintando, el fusil en una mano junto a la cadera y boca abajo; al trote (`run`), en
## low ready al hombro derecho (D211); ScanTwist lo barre (D131).
const SPRINT_ANIMATION: StringName = &"sprint"
## JUG-030 (D211): trote apuntando (Gait.TACTICAL), con las piernas del trote.
const TROT_AIM_ANIMATION: StringName = &"trot_aim"
## Trotando apuntando (TACTICAL_SPEED, 2,5 m/s), `trot_aim` desde esta velocidad medida y hasta
## bajar de TROT_AIM_EXIT_SPEED; por debajo, `walk_aim`.
const TROT_AIM_CLIP_SPEED: float = 2.0
const TROT_AIM_EXIT_SPEED: float = 1.7
const RUN_CLIPS: Array[StringName] = [&"run", SPRINT_ANIMATION, TROT_AIM_ANIMATION]
## JUG-035 (F2-6): la frenada (captura CMU 143_02, «Run to Stop»; tools/retarget_mocap.py
## `cmu_stop`), con el torso del trote en guardia baja o del trote apuntando.
const BRAKE_ANIMATIONS: Dictionary = {false: &"brake", true: &"brake_aim"}
## Velocidad de la captura (m/s) en 11 puntos del clip, del principio (0) al final (1); se enseña
## el punto en que la captura iba a la velocidad que lleva el soldado, así el pie apoyado no
## patina (logs/jug034/analyze_143_02.log, de 0,55 a 1,05 s cada 0,05 s).
const BRAKE_SPEEDS: Array[float] = [4.08, 3.44, 3.24, 2.82, 1.99, 1.40, 1.08, 0.80, 0.55, 0.35, 0.16]
## Con un clip de carrera, frenar más que esto (m/s², la aceleración medida de BodyLean) pasa a
## la frenada; volver a acelerar más que BRAKE_CLIP_REACCEL la deja.
const BRAKE_CLIP_DECEL: float = 4.0
const BRAKE_CLIP_REACCEL: float = 2.0
const BRAKE_BLEND_SECONDS: float = 0.12
## Tope de esa escala (más deprisa ya no hay ciclo). Sin mínimo: casi parado, el paso se
## queda a medias en vez de patinar.
const MAX_STRIDE_SCALE: float = 2.0
## Suavizado de la velocidad medida en cada paso físico (1/s): quita el temblor de la
## evitación sin retrasar el arranque.
const SPEED_SMOOTHING: float = 30.0
## D118: girando o colocándose junto al fusil, pasos cortos en el sitio.
const TURN_STEP_EMPTY_ANIMATION: StringName = &"turn_step_empty"
## D119: guardia del fusil quieto (de pie, de rodillas o tendido): baja al descubierto, alta
## a cubierto (en su puesto o asomándose; tendido no hay guardia alta), o al hombro
## (FireControl.is_shouldered). Las `*_raise*` lo llevan de la guardia al hombro; al revés,
## lo bajan. Índice de postura: 0 de pie, 1 de rodillas, 2 tendido.
enum Carry { LOW, HIGH, AIM, COMPRESSED }
const IDLE_ANIMATIONS: Dictionary = {
	Carry.LOW: [&"idle", &"crouch_idle", &"prone_idle"], Carry.HIGH: [&"idle_high", &"crouch_idle_high", &"prone_idle"],
	Carry.AIM: [&"aim", &"crouch_aim", &"prone_aim"],
	Carry.COMPRESSED: [&"idle_compressed", &"crouch_idle_compressed", &"prone_idle_compressed"],
}
const RAISE_ANIMATIONS: Dictionary = {
	Carry.LOW: [&"raise_low", &"crouch_raise_low", &"prone_raise"],
	Carry.HIGH: [&"raise_high", &"crouch_raise_high", &"prone_raise"],
	Carry.COMPRESSED: [&"raise_compressed", &"crouch_raise_compressed", &"prone_raise_compressed"],
}
const RAISE_CLIPS: Array[StringName] = [&"raise_low", &"crouch_raise_low", &"prone_raise", &"raise_high", &"crouch_raise_high", &"raise_compressed", &"crouch_raise_compressed", &"prone_raise_compressed"]
const COMPRESSED_RAISE_CLIPS: Array[StringName] = [&"raise_compressed", &"crouch_raise_compressed", &"prone_raise_compressed"]
## D119: echar a andar al paso desde la guardia: las piernas ya caminan (los cuadros 1–10 de
## `walk`) mientras sube el fusil; después sigue `walk` desde ese cuadro.
const WALK_RAISE_ANIMATIONS: Dictionary = {Carry.LOW: &"walk_raise_low", Carry.HIGH: &"walk_raise_high"}
const WALK_RAISE_CLIPS: Array[StringName] = [&"walk_raise_low", &"walk_raise_high"]
const WALK_RAISE_END_SECONDS: float = 9.0 / 24.0
## Agacharse o levantarse con el fusil al hombro.
const CROUCH_AIM_TRANSITION: StringName = &"crouch_transition_aim"
## Entre guardia baja y alta, y de quieto a caminar con el fusil al hombro: mezcla así de larga.
const CARRY_BLEND_SECONDS: float = FireControl.RAISE_SECONDS
const DOWN_ANIMATION: StringName = &"down"
const LYING_ANIMATION: StringName = &"lying"
## JUG-066: el ragdoll del derribo: velocidad de la cadera (m/s, base y por metro de empuje), hacia
## arriba, y del pecho (lo tumba de espaldas a la explosión).
## JUG-067: más flojo que en JUG-066 (1,5 + 2,5 por metro): el cuerpo queda cerca de donde lo
## deja el empuje lógico.
const KNOCKDOWN_SPEED_BASE: float = 0.8
const KNOCKDOWN_SPEED_PER_METER: float = 1.2
const KNOCKDOWN_UP_SPEED: float = 0.6
const KNOCKDOWN_CHEST_SPEED: float = 2.5
## JUG-067 (D251): el fusil sale con el cuerpo, hacia el empuje (m/s: base y por metro de empuje)
## y hacia arriba: cae junto al cuerpo tendido, no a sus pies.
const KNOCKDOWN_DROP_SPEED: Vector2 = Vector2(0.4, 0.5)
const KNOCKDOWN_DROP_SPEED_PER_METER: float = 1.4
## JUG-067: reincorporarse cuerpo a tierra tras el derribo. Boca arriba se da la vuelta
## (`knock_roll`); boca abajo se acomoda en la pose tendida. El ragdoll cede en estos segundos.
const KNOCK_ROLL_ANIMATION: StringName = &"knock_roll"
const PRONE_EMPTY_ANIMATION: StringName = &"prone_empty"
const PRONE_PICKUP_ANIMATION: StringName = &"prone_pickup"
const KNOCK_ROLL_FADE_SECONDS: float = 0.25
const KNOCK_SETTLE_FADE_SECONDS: float = 0.8
## JUG-067: en las poses tendidas la cadera va esto por delante del nodo (m, PRONE_HIPS_Y de
## tools/retarget_mocap.py) y el pecho, girado esto hacia la derecha del frente (PRONE_BODY_YAW).
const KNOCK_PRONE_HIPS_AHEAD: float = 0.074
const KNOCK_PRONE_SPINE_YAW: float = 20.0
## JUG-067: `prone_pickup`: la mano toma el fusil en el cuadro 12,6 (a 24 por segundo; la primera
## clave en 1/24 s) y lo trae en esto.
const PRONE_PICKUP_GRAB_SECONDS: float = 12.6 / 24.0
const PRONE_PICKUP_LIFT_SECONDS: float = 0.3
## Tomado con la izquierda (estaba a ese lado), lo lleva a las manos en esto (s).
const PRONE_PICKUP_LIFT_LEFT_SECONDS: float = 0.55
## JUG-067: en `prone_pickup` la mano del lado del fusil va (IK) a donde está, como mucho a esto del
## hombro (m); al tomarlo, vuelve a la animación en PRONE_PICKUP_RETURN_SECONDS.
const PRONE_PICKUP_ARM_REACH: float = 0.62
const PRONE_PICKUP_RETURN_SECONDS: float = 0.35
## Polo del codo: hacia afuera y arriba del hombro (m).
const PRONE_PICKUP_ELBOW_OUT: float = 0.3
const PRONE_PICKUP_ELBOW_UP: float = 0.25
## Cadenas de la mano que va al fusil: derecha (empuñadura) e izquierda (guardamanos).
const PICKUP_ARMS: Array[Array] = [["ArmUpper.R", "ArmLower.R", "Hand.R"], ["ArmUpper.L", "ArmLower.L", "Hand.L"]]
## JUG-066: aturdido de pie, el cuerpo se balancea (grados y vueltas por segundo).
const STAGGER_SWAY_DEGREES: float = 6.0
const STAGGER_SWAY_HZ: float = 0.7
const DRAGGED_ANIMATION: StringName = &"dragged"
## JUG-054 (D238), JUG-056 (D240): vendarse la pierna izquierda o la derecha (tools/
## retarget_mocap.py). Todas van al punto en que va el vendaje (`Soldier.bandage_stage` y
## `bandage_progress`, de SelfAid), sin reproducirse solas:
## - `prone_bandage_*`: la venda entera (SelfAid.BANDAGE_SECONDS), vuelta a vuelta;
## - `prone_to_bandage_*`: ya tendido, de costado con la rodilla arriba (SelfAid.SETTLE_SECONDS);
## - `stand_to_bandage_*`: de pie o agachado, tenderse (las claves de `prone_transition`, hasta
##   DOWN_SHARE, al punto de la postura) girando de costado, y después como la anterior.
const BANDAGE_ANIMATIONS: Dictionary = {"leg_left": &"prone_bandage_left", "leg_right": &"prone_bandage_right"}
const BANDAGE_SETTLE_ANIMATIONS: Dictionary = {"leg_left": &"prone_to_bandage_left", "leg_right": &"prone_to_bandage_right"}
const BANDAGE_DOWN_ANIMATIONS: Dictionary = {"leg_left": &"stand_to_bandage_left", "leg_right": &"stand_to_bandage_right"}
## Parte de `stand_to_bandage_*` que es `prone_transition` (28 de sus 56 intervalos de clave).
const BANDAGE_DOWN_SHARE: float = 28.0 / 56.0
## Sin fundido, como las transiciones de postura: el reloj del clip lo pone `seek` y un fundido no
## avanzaba (se quedaba de pie todo el tenderse y caía de golpe al ponerse de costado, BND-08). Cada
## clip empieza donde acaba el anterior (de pie, `prone_idle` o el final de `*_to_bandage_*`).
const BANDAGE_BLEND_SECONDS: float = 0.0
## Tendido y pidiendo ayuda (D110), mientras `Soldier.help_gesture`, que solo escribe HelpCalls.
const CALL_HELP_ANIMATION: StringName = &"call_help"
const GET_UP_ANIMATION: StringName = &"get_up"
## Tras levantarse va hasta el fusil y lo recoge (D111, D112). El fusil sigue quieto en el
## suelo hasta que la mano llega (cuadro 12 de `pickup`); desde ahí va con la mano y, al
## levantarlo (hasta el cuadro 25, D114), pasa de cómo estaba en el suelo a cómo se empuña;
## arrodillado se lo lleva al hombro y después se levanta (cuadro 46).
const PICKUP_ANIMATION: StringName = &"pickup"
const PICKUP_GRAB_SECONDS: float = 11.0 / 24.0
const PICKUP_LIFT_SECONDS: float = 13.0 / 24.0
## Sin fusil en las manos: de pie y caminando hasta él (D112).
const IDLE_EMPTY_ANIMATION: StringName = &"idle_empty"
const WALK_EMPTY_ANIMATION: StringName = &"walk_empty"
## Fusil a la espalda (D114): `sling` lo lleva de las manos a la espalda; al revés, de vuelta.
## Con él a la espalda y sin atender a nadie (entre fases de la atención): arrodillado,
## quieto o andando.
const SLING_ANIMATION: StringName = &"sling"
const UNSLING_ACTIVE: String = "unsling"
const KNEEL_SLUNG_ANIMATION: StringName = &"kneel_slung"
const IDLE_SLUNG_ANIMATION: StringName = &"idle_slung"
const WALK_SLUNG_ANIMATION: StringName = &"walk_slung"
## Tendido (D117): tenderse y levantarse (la misma animación, adelante o al revés; en el
## cuadro 9 está de rodillas), quieto, apuntando y disparando.
const PRONE_TRANSITION_ANIMATION: StringName = &"prone_transition"
## JUG-029 (D210): lanzarse corriendo; dura Posture.DIVE_SECONDS.
const PRONE_DIVE_ANIMATION: StringName = &"prone_dive"
## JUG-065 (D249): saltar un obstáculo bajo; dura Locomotion.VAULT_SECONDS y va al ritmo del salto.
## Está hecho para un obstáculo de VAULT_CLIP_HEIGHT: la diferencia con el real sube o baja el
## modelo mientras va por encima (VAULT_RISE … VAULT_FALL), con los dos pies en el aire.
const VAULT_ANIMATION: StringName = &"vault"
const VAULT_BLEND_SECONDS: float = 0.12
const VAULT_FIRST_KEY: float = 1.0 / 24.0
const VAULT_CLIP_HEIGHT: float = 0.9
const VAULT_RISE: Vector2 = Vector2(0.2, 0.34)
const VAULT_FALL: Vector2 = Vector2(0.62, 0.76)
const PRONE_DOWN_ACTIVE: String = "prone_down"
const PRONE_UP_ACTIVE: String = "prone_up"
const PRONE_KNEEL_SECONDS: float = 8.0 / 24.0
const PRONE_IDLE_ANIMATION: StringName = &"prone_idle"
const PRONE_AIM_ANIMATION: StringName = &"prone_aim"
const PRONE_FIRE_ANIMATION: StringName = &"prone_fire"
## Disparando en marcha (D116): camina despacio con el fusil al hombro.
const WALK_AIM_ANIMATION: StringName = &"walk_aim"
## JUG-031 (F2-3): disparando en marcha con el blanco fuera de la marcha, paso lateral o hacia
## atrás encarado. Se elige por el ángulo de la marcha medida respecto al cuerpo: hasta
## AIM_SIDE_DEGREES delante (`walk_aim`), hasta AIM_BACK_DEGREES de lado, más atrás hacia atrás;
## AIM_SECTOR_HYSTERESIS de margen para no saltar entre dos. StrideTwist gira las piernas el resto.
const WALK_AIM_SIDE_ANIMATIONS: Dictionary = {1: &"walk_aim_left", -1: &"walk_aim_right"}
const WALK_AIM_BACK_ANIMATION: StringName = &"walk_aim_back"
const AIM_SIDE_DEGREES: float = 50.0
const AIM_BACK_DEGREES: float = 130.0
const AIM_SECTOR_HYSTERESIS: float = 10.0
## Por debajo de esta velocidad medida (m/s) se queda el clip que lleva (StrideTwist.MIN_SPEED).
const AIM_SECTOR_MIN_SPEED: float = 0.3
## D132: caminando con un compañero delante, guardia alta (cañón arriba).
const WALK_HIGH_ANIMATION: StringName = &"walk_high"
## D139: el toque en el hombro de la fila (de pie y de rodillas).
const TAP_ANIMATIONS: Dictionary = {false: &"tap_shoulder", true: &"crouch_tap_shoulder"}
## D134: asomarse inclinado por un canto (Lean). De pie o, con `crouch_` delante, de rodillas:
## en el canto el fusil va en guardia alta con el cañón arriba; `swap_left` lo pasa al lado
## izquierdo (al revés, de vuelta), `lean_<lado>` inclina y lo lleva al hombro (al revés,
## endereza y lo sube), `lean_<lado>_aim` apunta inclinado y `lean_<lado>_fire` dispara.
const LEAN_CROUCH_PREFIX: String = "crouch_"
const WEAPON_BONE: StringName = &"Weapon"
## ART-011: el hueso del cargador (hijo de `Weapon`) y la recarga por postura (0 de pie,
## 1 de rodillas, 2 tendido). Al caminar sigue el paso (sin capas por partes del cuerpo).
const MAGAZINE_BONE: StringName = &"Magazine"
const RELOAD_ANIMATIONS: Array[StringName] = [&"reload", &"crouch_reload", &"prone_reload"]
## JUG-032: fundido de la capa de torso al empezar y acabar una recarga andando, y cuánto puede
## separarse el clip de la recarga de WeaponComponent antes de llevarlo a su punto (s).
const RELOAD_LAYER_FADE_SECONDS: float = 0.15
const RELOAD_LAYER_SLACK_SECONDS: float = 0.1
const CHEST_BONE: StringName = &"Chest"
## El fusil del herido que se arrastra va paralelo al propio, por fuera en la espalda (m).
const CARRY_BACK_OFFSET: float = 0.08
## Al terminar el arrastre, el fusil queda a este lado del herido (m).
const SET_DOWN_SIDE: float = 0.6
## Lo que hace el rescatista en una atención (D107) → animación.
const CARE_ANIMATIONS: Dictionary = {
	Soldier.CareActivity.GRIP: &"grip",
	Soldier.CareActivity.DRAG: &"drag",
	Soldier.CareActivity.CPR: &"cpr",
	Soldier.CareActivity.TREAT: &"treat",
}
const HIPS_BONE: StringName = &"Hips"
## Segundos para que la variación de la pose tendida entre o salga del todo.
const VARIATION_FADE_SECONDS: float = 0.3
## JUG-048 (D232): ragdoll del caído. Impulso al desplomarse (por kg, m/s, hacia delante y abajo),
## distancia de la cadera al nodo a partir de la que tira de ella (m) y su resorte (1/s², 1/s);
## el resorte del pecho hacia las manos del que arrastra, y lo que tarda en fundirse a `get_up` (s).
const COLLAPSE_FORWARD_SPEED: float = 0.6
const COLLAPSE_DOWN_SPEED: float = 0.4
## JUG-049 (D233): al desplomarse, el tronco cae: velocidad que se da al pecho (m/s), hacia
## `Soldier.lying_head` (JUG-052: la elige la lógica, delante, atrás o un costado según el soldado).
const COLLAPSE_CHEST_SPEED: float = 1.6
## JUG-053 (D237): muerto por un impacto, el golpe (N·s) en el cuerpo físico donde pegó y el
## impulso a la cadera hacia donde iba la bala (en lugar de caer hacia delante).
const HIT_DEATH_IMPULSE: float = 18.0
const HIT_DEATH_BODY_IMPULSE: float = 6.0
## JUG-049: inconsciente nadie se queda sentado: si el pecho sigue a más de esto sobre el suelo
## (m) y casi quieto (m/s), se le vuelve a dar la velocidad de caída hacia el mismo lado.
const SITTING_CHEST_HEIGHT: float = 0.55
## Ni de rodillas: con la cadera a más de esto (m) también se le vuelve a dar (de rodillas el pecho
## queda a 0,54 m, bajo SITTING_CHEST_HEIGHT; tendido, la cadera a 0,13–0,33 m).
const KNEELING_HIPS_HEIGHT: float = 0.45
const SITTING_SPEED: float = 0.3
const HIPS_TETHER: float = 0.15
const HIPS_STIFFNESS: float = 40.0
const HIPS_DAMPING: float = 10.0
const DRAG_STIFFNESS: float = 120.0
const DRAG_DAMPING: float = 22.0
## JUG-052 (D236): arrastrado por las piernas, se tira de las pantorrillas: su centro va esto por
## detrás de las manos (m) y a cada lado (m, la izquierda del herido a la derecha del rescatista).
const LEGS_DRAG_BONES: Array[String] = ["LegLower.L", "LegLower.R"]
const LEGS_DRAG_SHIN_BACK: float = 0.2
const LEGS_DRAG_SIDE: float = 0.1
const LEGS_DRAG_SHIN_SHARE: float = 0.1
## JUG-051: m/s de más con que el agarre del arrastre alcanza las manos del que arrastra.
const DRAG_CATCH_UP_SPEED: float = 0.6
const RAGDOLL_FADE_SECONDS: float = 0.5
## JUG-050 (D234): para la RCP, el rescatista acomoda al tendido boca arriba sobre el nodo (la
## pose tendida). JUG-051 (D235): lo hace él, con el cuerpo físico: lo da vuelta (ROLL) y lo
## endereza tirando de él hacia su sitio (ALIGN); al final, el ragdoll cede a la pose tendida en
## SETTLE_SECONDS, o en ARRANGE_SECONDS si no quedó bien en el tiempo que tenía.
const ARRANGE_SECONDS: float = 0.8
const SETTLE_SECONDS: float = 0.4
## JUG-051: el giro en bloque, hacia el rescatista: el tronco gira sobre su eje largo a esta
## velocidad (rad/s, más despacio al final) hasta que el frente del pecho apunta arriba al menos
## ROLL_DONE_DOT (coseno), como mucho ROLL_SECONDS.
const ROLL_SPEED: float = 2.4
## Por debajo de este ángulo hasta boca arriba (rad) frena; dándolo vuelta, no por debajo de esta
## fracción de ROLL_SPEED.
const ROLL_SLOW_ANGLE: float = 0.8
const ROLL_MIN_SHARE: float = 0.4
const ROLL_DONE_DOT: float = 0.85
## JUG-079: ya dado vuelta, sigue contando como boca arriba hasta aquí (margen tras enderezarlo).
const ROLL_KEEP_DOT: float = 0.7
## Pasado de costado (el frente del pecho hacia arriba al menos esto), las manos lo acompañan por
## arriba hasta dejarlo boca arriba.
const ROLL_LOWER_DOT: float = 0.1
## Del todo boca abajo: el frente del pecho hacia arriba menos que esto (coseno).
const ROLL_FLAT_DOT: float = -0.95
## Dándolo vuelta, la cadera y el pecho se mueven libres hasta esto de su sitio (m): para girar
## sobre el hombro tiene que desplazarse algo.
const ROLL_SLACK: float = 0.15
## Desde del todo boca abajo tarda en arrancar (~0,5 s) y de costado el peso lo frena: con 2,5 s
## se quedaba en 0,63 y lo terminaba la pose (JUG-079, ART6-03).
const ROLL_SECONDS: float = 3.5
## Cuánto de la velocidad de giro se impone en cada paso físico (el resto, la física).
const ROLL_GRIP: float = 0.35
## Par extra (N·m) que suma, en el sentido del giro, mientras va a menos de la mitad de la
## velocidad: crece ROLL_ASSIST_GROWTH por segundo hasta ROLL_ASSIST_MAX. Del todo boca abajo,
## levantarlo sobre el hombro cuesta (el peso lo devuelve) y sin esto se agotaba ROLL_SECONDS.
const ROLL_ASSIST_GROWTH: float = 150.0
const ROLL_ASSIST_MAX: float = 250.0
## Inercia del tronco sobre su eje por kg (m², con los miembros que arrastra) y brazo del par (m).
const ROLL_INERTIA: float = 0.12
const ROLL_LEVER: float = 0.1
const ROLL_BONES: Array[String] = ["Hips", "Spine", "Chest"]
## Enderezarlo: la cadera hacia el nodo y el pecho hacia el frente del soldado (resorte), girando
## el cuerpo alrededor de la cadera hacia un punto como mucho ALIGN_LEAD (rad) por delante, en
## ALIGN_SECONDS como mucho.
const ALIGN_SECONDS: float = 1.5
const ALIGN_LEAD: float = 0.6
const ALIGN_STIFFNESS: float = 120.0
const ALIGN_DAMPING: float = 22.0
## Dónde agarra el rescatista al darlo vuelta: el hombro y la cadera del lado que sube, a esta
## distancia del centro del pecho y de la cadera (m); enderezándolo, sobre el pecho y la cadera.
const GRIP_SHOULDER_SIDE: float = 0.17
const GRIP_HIP_SIDE: float = 0.13
const GRIP_ABOVE: float = 0.1
## Boca arriba: el frente del pecho apunta hacia arriba al menos esto (coseno).
const SUPINE_MIN_DOT: float = 0.7
## Bien acomodado: la cadera a menos de esto del nodo (m) y el cuerpo alineado con el frente
## del soldado (coseno).
const ARRANGED_HIPS_GAP: float = 0.3
const ARRANGED_AXIS_DOT: float = 0.85
## JUG-050: dónde se comprime (mitad inferior del esternón): entre el pecho y el cuello, a esta
## fracción, y sobre la superficie (la mitad del grosor del pecho del ragdoll, m).
const STERNUM_ALONG: float = 0.35
const CHEST_SURFACE: float = 0.12
## Las muñecas, sobre la superficie del pecho (el talón de la mano apoyado, m).
const WRISTS_ABOVE_CHEST: float = 0.04
## Segundos para que los brazos lleguen al pecho por IK (o lo suelten).
const CPR_REACH_SECONDS: float = 0.2
## El codo apunta hacia afuera (a su lado) y algo atrás: el polo del IK, a estas distancias (m).
const ELBOW_POLE_SIDE: float = 0.4
const ELBOW_POLE_BACK: float = 0.2
const CPR_ARMS: Array[Array] = [["ArmUpper.L", "ArmLower.L", "Hand.L"], ["ArmUpper.R", "ArmLower.R", "Hand.R"]]
## JUG-062: el brazo que lanza por el canto (el izquierdo: el fusil sigue en la derecha) y lo que
## baja el codo (m, polo del IK).
const THROW_ARM: Array[Array] = [["ArmUpper.L", "ArmLower.L", "Hand.L"]]
const THROW_ELBOW_DROP: float = 0.4
## Con la cadera levantada (CprLean), los tobillos vuelven a donde los pone la animación y las
## rodillas apuntan hacia delante, a esta distancia (m, polo del IK).
const CPR_LEGS: Array[Array] = [["LegUpper.L", "LegLower.L", "Foot.L"], ["LegUpper.R", "LegLower.R", "Foot.R"]]
const KNEE_POLE_FORWARD: float = 0.5
## En la RCP, el modelo se adelanta esto hacia el herido (m): el sitio lógico (a CPR_HAND_REACH
## del pecho, para no chocar con él) deja las rodillas a casi medio metro del pecho; así quedan
## pegadas al costado del cuerpo, como se enseña.
const CPR_FORWARD_SHIFT: float = 0.2
## Y se corre a lo largo del herido hasta tener el centro de los hombros frente al esternón (el
## sitio lógico se alinea con `CasualtyCare.chest_point`, más abajo), como mucho esto (m).
const CPR_MAX_SIDE_SHIFT: float = 0.25
## JUG-051: m/s con que las manos van a un agarre nuevo (más que la compresión, unos 0,25 m/s).
const HAND_MOVE_SPEED: float = 1.5
## JUG-051: m/s con que el modelo se adelanta o vuelve entre el acomodo y las compresiones.
const CPR_SHIFT_SPEED: float = 0.5
## Al herido en la RCP, las manos en el suelo a esta distancia al lado de la cadera y a esta
## altura (m, la muñeca).
const RESTING_HAND_SIDE: float = 0.3
const RESTING_HAND_HEIGHT: float = 0.06
## Inclinación del tendido al suelo (D108): rayo hacia abajo desde esta altura, contra el
## mundo, y cuánto tarda en seguir a la normal (s). Más de MAX_TILT_DEGREES no se inclina.
const GROUND_PROBE_HEIGHT: float = 1.0
const GROUND_PROBE_DEPTH: float = 2.0
const WORLD_LAYER_MASK: int = 1
const TILT_SECONDS: float = 0.25
const MAX_TILT_DEGREES: float = 40.0
## JUG-029 (D210): tendido a propósito, el suelo se mide en cuatro puntos alrededor del nodo
## (delante/detrás a lo largo del cuerpo, y a los lados) y el cuerpo toma el plano que forman.
const PRONE_PROBE_LENGTH: float = 0.7
const PRONE_PROBE_WIDTH: float = 0.3

var _soldier: Soldier
var _player: AnimationPlayer
## D194: tiempo sin aplicar al reproductor y en qué cuadros le toca (0 o 1).
var _animation_delta: float = 0.0
var _animation_phase: int = 0
## JUG-019: en qué cuadro de cada OFFSCREEN_ANIMATION_FRAMES le toca fuera de la vista (sus dos
## bits bajos; el bajo es `_animation_phase`) y si en el último cuadro estaba fuera.
var _offscreen_phase: int = 0
var _was_offscreen: bool = false
var _active: String = ""
var _reversing_crouch: bool = false
var _skeleton: Skeleton3D
var _ragdoll: SoldierRagdoll
## JUG-048: dónde estaban las manos del que arrastra en el paso anterior (para su velocidad).
var _last_drag_target: Vector3 = Vector3.INF
## JUG-049: hacia dónde cayó el tronco (velocidad del pecho al desplomarse).
var _topple: Vector3 = Vector3.ZERO
## JUG-066: tiempo que lleva tambaleándose (para el balanceo).
var _stagger_time: float = 0.0
## JUG-050: lo que baja la influencia del ragdoll por segundo mientras se le acomoda para la RCP
## (0: no se le acomoda) y si quedó en la pose tendida por la RCP (sin ragdoll).
var _arrange_rate: float = 0.0
var _cpr_posed: bool = false
## JUG-051: en qué paso del acomodo está (lo hace el rescatista con el cuerpo físico), desde
## cuándo (s), hacia dónde está el rescatista (en el plano) y qué lado del cuerpo (±X del modelo)
## sube al darlo vuelta.
enum Arrange { NONE, ROLL, ALIGN, SETTLE }
var _arrange: Arrange = Arrange.NONE
var _arrange_time: float = 0.0
## JUG-079: en este acomodo ya se dio vuelta al cuerpo (ROLL).
var _rolled: bool = false
var _arrange_toward: Vector3 = Vector3.ZERO
var _arrange_side: float = 1.0
## JUG-051: el sentido del giro en bloque (±1 sobre el eje de la cadera al pecho), fijo desde que
## empieza: cambiar de criterio a medio giro lo hacía volver atrás.
var _roll_sign: float = 1.0
## JUG-051: el par extra del giro trabado (N·m, ROLL_ASSIST_GROWTH).
var _roll_assist: float = 0.0
## JUG-050: los brazos del que reanima llegan al esternón del herido (IK sobre la animación `cpr`):
## el modificador, los objetivos y polos de cada mano y el centro de las manos en el primer
## cuadro de `cpr`, respecto al modelo (que en la RCP se adelanta).
var _cpr_lean: CprLean
var _cpr_ik: TwoBoneIK3D
var _cpr_targets: Array[Node3D] = []
var _cpr_poles: Array[Node3D] = []
var _cpr_hands_local: Vector3 = Vector3.INF
## Lo que el modelo se corre a lo largo del herido (m, hacia la derecha del rescatista).
var _cpr_side_shift: float = 0.0
var _cpr_forward: float = 0.0
var _cpr_shifted: bool = false
## JUG-062 (D246): el brazo izquierdo que asoma por el canto al lanzar una granada (IK hacia
## `Soldier.throw_hand`); el último punto, para recogerlo después.
var _throw_ik: TwoBoneIK3D
var _throw_targets: Array[Node3D] = []
var _throw_poles: Array[Node3D] = []
var _throw_goal: Vector3 = Vector3.INF
## JUG-067: la mano derecha que va al fusil tumbado (IK) y dónde lo toma la mano, en el fusil.
## Una IK por brazo (índices de PICKUP_ARMS); la que va ahora (-1: ninguna).
var _pickup_iks: Array[TwoBoneIK3D] = []
var _pickup_targets: Array[Node3D] = []
var _pickup_poles: Array[Node3D] = []
var _pickup_side: int = -1
## Medido con el fusil en la mano y quieto (en guardia): dónde están las manos respecto al montaje
## del fusil (sus coordenadas son las del fusil), por índice de PICKUP_ARMS.
var _pickup_grips: Array[Vector3] = []
## JUG-050: el herido en la RCP, con los brazos a lo largo del cuerpo (IK).
var _resting_arms: TwoBoneIK3D
var _resting_targets: Array[Node3D] = []
var _resting_poles: Array[Node3D] = []
## JUG-020 (F2-1): torso de otro clip sobre las piernas del reproductor; apagada por defecto.
var _upper_layer: UpperBodyLayer
var _bandage: BandageVisual
## JUG-066: miembros arrancados que se ven (se crea con la primera amputación).
var _amputation: AmputationVisual
## JUG-070: cara y tronco abiertos (se crea al primer destrozo).
var _devastation: DevastationVisual
## JUG-068 (D252): sangre, quemaduras, charcos y salpicaduras.
var _wounds: WoundVisual
## JUG-032 (F2-4): este cuadro recarga andando (la capa de torso lleva `reload`).
var _moving_reload: bool = false
## Lo que queda (s) del último fundido entre clips; mientras, `FootPlant.sole_guard`.
var _sole_blend: float = 0.0
var _stride_twist: StrideTwist
var _body_lean: BodyLean
## JUG-022 (F2-5): pies al suelo real en rampas y desniveles.
var _foot_plant: FootPlant
## JUG-023: al apuntar, la cabeza erguida sobre la mira (el fusil sube a la cara).
var _aim_pose: AimPose
## Alto en pantalla medido por `_shown_large` (px) y en qué cuadro.
var _large_height: float = INF
var _large_checked_frame: int = -1
## Si el clip activo lleva el fusil a la cara (calculado al cambiar de clip).
var _aim_clip: bool = false
var _aim_clip_for: String = "-"
var _model: Node3D
var _model_path: String = ""
var _body_variant: StringName = BODY_VARIANT_DEFAULT
## JUG-065: el clip del salto está puesto (para soltarlo al caer) y la caída que espera a que
## termine el salto (abatido o muerto a mitad).
var _vault_shown: bool = false
var _after_vault: Callable = Callable()
var _tilt: Node3D
## Normal del suelo bajo el soldado, medida en el paso físico mientras está tendido (D108).
var _ground_normal: Vector3 = Vector3.UP
var _variation: LyingPoseVariation
var _hips_bone: int = -1
## Tendido (vivo, o muerto ya caído) o levantándose.
var _lying: bool = false
var _getting_up: bool = false
## JUG-067: reincorporándose cuerpo a tierra tras un derribo (con `_getting_up`) y lo que tarda el
## ragdoll en ceder.
var _knock_rising: bool = false
var _knock_fade_seconds: float = KNOCK_SETTLE_FADE_SECONDS
## Murió ya tendido: la pose se congela.
var _dead: bool = false
## Recogiendo el fusil tras levantarse.
var _picking_up: bool = false
## El fusil se ve a la espalda (terminó `sling` y aún no empezó a descolgarlo).
var _shown_slung: bool = false
var _prop: WeaponProp
## Donde va el fusil en la mano: hijo de un BoneAttachment3D del hueso `Weapon`.
var _weapon_mount: Node3D
var _magazine_bone: int = -1
var _magazine_pose: Transform3D = Transform3D.IDENTITY
var _magazine_mount: Transform3D = Transform3D.IDENTITY
var _magazine_revision: int = -1
var _chest_bone: int = -1
## Dónde está el fusil al empezar `pickup` (en el suelo, junto al pie derecho), respecto al
## nodo del soldado: con eso se sabe dónde pararse para recoger el fusil real (D112).
var _pickup_rifle_local: Transform3D = Transform3D.IDENTITY
## Solo la guardia mostrada por los clips; no autoriza fuego ni posee tiempos de preparación.
var _carry: Carry = Carry.LOW
## Velocidad horizontal medida del nodo (D118).
var _measured_speed: float = 0.0
## JUG-021: la misma velocidad como vector horizontal (para girar las piernas hacia la marcha).
var _measured_velocity: Vector3 = Vector3.ZERO
var _last_position: Vector3 = Vector3.INF


func setup(soldier: Soldier) -> bool:
	_soldier = soldier
	var scene := BLUE_SCENE if soldier.faction_id == "A" else RED_SCENE
	var model := scene.instantiate() as Node3D
	_model = model
	_model_path = scene.resource_path
	# D108: el cuerpo tendido se inclina con el suelo; el giro va en un nodo intermedio para no
	# tocar el giro ni el espejo del modelo.
	_tilt = Node3D.new()
	_tilt.name = "GroundTilt"
	add_child(_tilt)
	_tilt.add_child(model)
	# El frente exportado por Blender queda en +Z; Soldier apunta hacia -Z.
	# Corregir solo la presentación mantiene intacta la orientación del combate.
	model.rotation.y = PI
	_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if _player == null or _skeleton == null:
		model.queue_free()
		return false
	# glTF llega con LOOP_NONE aunque los ciclos cierren en la misma pose.
	# Copia preparada por modelo, compartida sin modificar el recurso glTF original.
	var imported_library := _player.get_animation_library("")
	if imported_library == null:
		model.queue_free()
		return false
	var local_library := _prepared_animation_library(scene, imported_library)
	_player.remove_animation_library("")
	_player.add_animation_library("", local_library)
	# D194: las piezas del cuerpo, en una sola malla con piel (solo presentación).
	SkinnedMeshMerger.merge(_skeleton, scene.resource_path)
	BodyMeshData.prepare(_skeleton, scene.resource_path)
	# JUG-068: el cuerpo, en su capa de dibujo: las manchas del cuerpo solo pintan cuerpos y las del
	# suelo, solo el escenario.
	for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = WoundVisual.BODY_RENDER_LAYER
	_hips_bone = _skeleton.find_bone(HIPS_BONE)
	_variation = LyingPoseVariation.new()
	_variation.name = "LyingPoseVariation"
	_skeleton.add_child(_variation)
	_variation.configure(_skeleton, soldier.entity_id)
	_variation.influence = 0.0
	_variation.active = false
	_chest_bone = _skeleton.find_bone(CHEST_BONE)
	# D131: la barrida al avanzar gira el torso; el fusil va en el pecho y la sigue.
	var twist := ScanTwist.new()
	twist.name = "ScanTwist"
	_skeleton.add_child(twist)
	twist.configure(_skeleton, soldier.scan)
	_stride_twist = StrideTwist.new()
	_stride_twist.name = "StrideTwist"
	_skeleton.add_child(_stride_twist)
	_stride_twist.configure(_skeleton, self)
	_stride_twist.active = false
	# JUG-034: la inclinación con la aceleración, después del giro de piernas y antes de los pies
	# y del apuntado.
	_body_lean = BodyLean.new()
	_body_lean.name = "BodyLean"
	_skeleton.add_child(_body_lean)
	_body_lean.configure(_skeleton, self)
	_body_lean.active = false
	_foot_plant = FootPlant.new()
	_foot_plant.name = "FootPlant"
	_skeleton.add_child(_foot_plant)
	_foot_plant.configure(_skeleton, self, soldier.get_rid(), soldier.entity_id.hash() & 7, soldier.faction_id)
	_foot_plant.active = false
	_aim_pose = AimPose.new()
	_aim_pose.name = "AimPose"
	_skeleton.add_child(_aim_pose)
	_aim_pose.active = false
	_setup_cpr_reach()
	_setup_weapon(RED_RIFLE_SCENE if soldier.faction_id == "B" else BLUE_RIFLE_SCENE)
	if _prop != null and _player.has_animation(AIM_CALIBRATION_ANIMATION):
		# El ojo se calibra en la pose de apuntar: ahí los clips lo dejan sobre la mira.
		_player.play(AIM_CALIBRATION_ANIMATION, 0.0)
		_player.seek(0.0, true)
		_aim_pose.configure(_skeleton, _weapon_mount.transform, _prop.muzzle_local, SIGHT_HEIGHTS.get(soldier.faction_id, 0.06))
	soldier.shot_fired.connect(_on_shot_fired)
	# JUG-066 (D250): el miembro arrancado (muñón, trozo y ragdoll sin ese cuerpo).
	soldier.health.amputated.connect(_on_amputated)
	_wounds = WoundVisual.new()
	_wounds.name = "Wounds"
	add_child(_wounds)
	_wounds.configure(_skeleton, soldier, self)
	soldier.health.hit_taken.connect(_wounds.on_hit)
	# D194: el reproductor avanza en `_process` (y no siempre en cada cuadro).
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_upper_layer = UpperBodyLayer.new()
	_upper_layer.configure(_player, _skeleton)
	# JUG-056: la venda que se ve (rollo, tira y vueltas).
	_bandage = BandageVisual.new()
	_skeleton.add_child(_bandage)
	_bandage.configure(_skeleton, soldier, scene.resource_path)
	_animation_phase = soldier.entity_id.hash() & 1
	_offscreen_phase = soldier.entity_id.hash() & 3
	_play("idle", 0.0)
	return true


func _prepared_animation_library(scene: PackedScene, imported: AnimationLibrary) -> AnimationLibrary:
	if not _animation_cache_connected:
		get_tree().root.tree_exiting.connect(_clear_animation_libraries, CONNECT_ONE_SHOT)
		_animation_cache_connected = true
	var reference: WeakRef = _animation_libraries.get(scene.resource_path)
	if reference != null:
		var cached := reference.get_ref() as AnimationLibrary
		if cached != null:
			return cached
	var library := imported.duplicate(true) as AnimationLibrary
	for animation_name in LOOP_ANIMATIONS:
		if library.has_animation(animation_name):
			var animation := library.get_animation(animation_name)
			animation.loop_mode = Animation.LOOP_LINEAR
			_start_at_first_key(animation)
	for animation_name: StringName in WALK_RAISE_CLIPS:
		if library.has_animation(animation_name):
			_start_at_first_key(library.get_animation(animation_name))
	# La biblioteca vive en sus reproductores, no queda retenida por este índice.
	_animation_libraries[scene.resource_path] = weakref(library)
	return library


static func _clear_animation_libraries() -> void:
	_animation_libraries.clear()
	_animation_cache_connected = false


## D118: el glTF pone el cuadro 1 de Blender en 1/24 s y la animación empieza en 0, con la
## primera pose quieta ese rato. En un ciclo eso repite la pose (la última clave es igual a
## la primera): un tirón por vuelta y pasos un 6 % más lentos que la zancada medida. El
## ciclo empieza en su primera clave.
static func _start_at_first_key(animation: Animation) -> void:
	var first := INF
	for track in animation.get_track_count():
		if animation.track_get_key_count(track) > 0:
			first = minf(first, animation.track_get_key_time(track, 0))
	if not is_finite(first) or first <= 0.0:
		return
	for track in animation.get_track_count():
		for key in animation.track_get_key_count(track):
			animation.track_set_key_time(track, key, animation.track_get_key_time(track, key) - first)
	animation.length -= first


## El fusil en la mano: el montaje deshace la pose de reposo del hueso, así el fusil (con
## su centro en el origen del cuerpo) queda donde lo pone la animación.
func _setup_weapon(rifle_scene: PackedScene) -> void:
	var bone := _skeleton.find_bone(WEAPON_BONE)
	if bone < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "WeaponAttachment"
	attachment.bone_name = WEAPON_BONE
	_skeleton.add_child(attachment)
	_prop = WeaponProp.new()
	_prop.setup(rifle_scene)
	_weapon_mount = Node3D.new()
	_weapon_mount.name = "WeaponMount"
	_weapon_mount.transform = _skeleton.get_bone_global_rest(bone).affine_inverse() \
		* Transform3D(Basis.IDENTITY, _prop.rest_center)
	attachment.add_child(_weapon_mount)
	_magazine_bone = _skeleton.find_bone(MAGAZINE_BONE)
	add_child(_prop)
	_prop.hold(_weapon_mount)
	# El primer cuadro de `pickup`, medido una vez en el propio esqueleto.
	_player.play(PICKUP_ANIMATION, 0.0)
	_player.seek(0.0, true)
	var rifle_in_skeleton := _skeleton.get_bone_global_pose(bone) * _weapon_mount.transform
	_pickup_rifle_local = _soldier.global_transform.affine_inverse() * _skeleton.global_transform * rifle_in_skeleton


func _process(delta: float) -> void:
	if _soldier == null or _player == null:
		return
	_choose_animation(delta)
	_update_stagger_sway(delta)
	if _wounds != null and not _soldier.is_capable():
		_wounds.update(delta)
	_update_reload_layer()
	if _bandage != null:
		_bandage.refresh()
	if not (_lying or _getting_up) and (_prone_weight() > 0.0 or _tilt.basis != Basis.IDENTITY):
		_follow_ground(delta)
	_stride_twist.follow(delta)
	if _active != _aim_clip_for:
		_aim_clip_for = _active
		_aim_clip = _aims_at_face(_active)
		_foot_plant.sole_guard = _foot_plant.sinks(_active) or _sole_blend > 0.0
	if _sole_blend > 0.0:
		_sole_blend -= delta
		if _sole_blend <= 0.0:
			_foot_plant.sole_guard = _foot_plant.sinks(_active)
	# JUG-022: en llano (lo habitual) no hay nada que seguir; así no se llama por cada soldado.
	var vaulting := _soldier.locomotion.is_vaulting()
	if _foot_plant.active or _foot_plant.uneven or _foot_plant.sole_guard:
		_foot_plant.follow(not (_lying or _getting_up or _dead or _was_offscreen or vaulting) and _shown_large(FOOT_PLANT_PIXELS))
	# JUG-032: recargando andando, la cabeza no va a la culata (las manos están en el cargador).
	var aim_face := _aim_clip and not _moving_reload
	# JUG-034: de pie y dando pasos; apuntando, sin girar el pecho ni el fusil.
	_body_lean.follow(_is_stepping() and _soldier.posture.stance == Posture.Stance.STANDING
		and not (_lying or _getting_up or _dead or _was_offscreen or vaulting) and _shown_large(FOOT_PLANT_PIXELS), aim_face, delta)
	if aim_face or _aim_pose.active:
		_aim_pose.max_inward = AimPose.PRONE_MAX_INWARD if _soldier.posture.is_prone() else AimPose.MAX_INWARD
		_aim_pose.follow(aim_face and not (_dead or _was_offscreen) and _shown_large(FOOT_PLANT_PIXELS), delta)
	_animation_delta += delta
	if _animation_due():
		# JUG-019: la velocidad del reproductor solo cuenta al avanzar; calcularla en los cuadros
		# en que no avanza no cambiaba nada (se sobrescribía antes de usarla).
		_apply_stride_scale()
		_advance_animation()
	_update_magazine()
	_update_cpr_reach(delta)
	_update_throw_arm(delta)
	_update_pickup_arm(delta)


## Avanza el reproductor el tiempo acumulado y, encima, la capa de torso (JUG-020).
func _advance_animation() -> void:
	_player.advance(_animation_delta)
	if _upper_layer != null:
		_upper_layer.apply(_animation_delta)
	_animation_delta = 0.0


## JUG-020 (F2-1): capa de torso (pruebas y, desde F2-3, la conducta).
func upper_layer() -> UpperBodyLayer:
	return _upper_layer



## D194: a cada cuadro si se ve grande o si toca su turno; si no, acumula para el siguiente.
## JUG-019: fuera de la vista, uno de cada OFFSCREEN_ANIMATION_FRAMES; al volver, enseguida.
func _animation_due() -> bool:
	if not animation_lod_enabled:
		return true
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var frame := Engine.get_process_frames()
	if not is_in_view(camera):
		_was_offscreen = true
		return (frame + _offscreen_phase) % OFFSCREEN_ANIMATION_FRAMES == 0
	if _was_offscreen:
		_was_offscreen = false
		return true
	return (frame + _animation_phase) % 2 == 0 or screen_height(camera) >= ANIMATION_LOD_PIXELS


## Mide en pantalla al menos `pixels` de alto (sin LOD de animación, siempre).
## JUG-023: se mide uno de cada LARGE_CHECK_FRAMES cuadros (alternando entre soldados): medirlo
## en cada cuadro para todos los que apuntan costaba ≈ 0,2 ms.
func _shown_large(pixels: float) -> bool:
	if not animation_lod_enabled:
		return true
	var frame := Engine.get_process_frames()
	if _large_checked_frame < 0 or (frame + _offscreen_phase) % LARGE_CHECK_FRAMES == 0:
		_large_checked_frame = frame
		var camera := get_viewport().get_camera_3d()
		_large_height = INF if camera == null else screen_height(camera)
	return _large_height >= pixels


## JUG-019: la esfera de OFFSCREEN_MARGIN m alrededor del centro del cuerpo toca la vista de
## `camera` (sus planos se calculan una vez por cuadro para todos los soldados).
func is_in_view(camera: Camera3D) -> bool:
	var frame := Engine.get_process_frames()
	var camera_id := camera.get_instance_id()
	if frame != _view_planes_frame or camera_id != _view_planes_camera:
		_view_planes = camera.get_frustum()
		_view_planes_frame = frame
		_view_planes_camera = camera_id
	var center := global_position + Vector3.UP * (SCREEN_BODY_HEIGHT * 0.5)
	for plane in _view_planes:
		# Las normales de `get_frustum` apuntan hacia fuera de la vista.
		if plane.distance_to(center) > OFFSCREEN_MARGIN:
			return false
	return true


## Alto aproximado del soldado en pantalla, en píxeles, visto desde `camera`.
func screen_height(camera: Camera3D) -> float:
	var viewport_height := float(get_viewport().get_visible_rect().size.y)
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return viewport_height * SCREEN_BODY_HEIGHT / maxf(camera.size, 0.01)
	var distance := maxf(camera.global_position.distance_to(global_position), 0.01)
	return viewport_height * SCREEN_BODY_HEIGHT / (2.0 * distance * tan(deg_to_rad(camera.fov) * 0.5))


## ART-011: en la mano, el cargador se mueve como su hueso respecto al del fusil.
func _update_magazine() -> void:
	if _prop == null or _magazine_bone < 0 or not _prop.is_held():
		return
	var pose := _skeleton.get_bone_pose(_magazine_bone)
	var mount := _weapon_mount.transform
	# Comparación exacta: no ocultar desplazamientos pequeños ni resets al soltar el arma.
	if pose == _magazine_pose and mount == _magazine_mount and _magazine_revision == _prop.magazine_revision:
		return
	var moved := pose * _skeleton.get_bone_rest(_magazine_bone).affine_inverse()
	_prop.set_magazine_offset(mount.affine_inverse() * moved * mount)
	_magazine_pose = pose
	_magazine_mount = mount
	_magazine_revision = _prop.magazine_revision


## D118: velocidad horizontal real del nodo (también la de `move_and_slide` de la
## recuperación o la del arrastre), en cada paso físico (entre dos cuadros de pantalla puede
## no haber ninguno) y algo suavizada.
func _measure_speed(delta: float) -> void:
	var position := _soldier.global_position
	if _last_position.is_finite() and delta > 0.0:
		var velocity := GroundMath.flat(position - _last_position) / delta
		var follow := 1.0 - exp(-SPEED_SMOOTHING * delta)
		_measured_speed = lerpf(_measured_speed, velocity.length(), follow)
		_measured_velocity = _measured_velocity.lerp(velocity, follow)
	_last_position = position


## D118: los ciclos de pasos van a la velocidad real (el pie apoyado no patina); el resto, a 1.
func _apply_stride_scale() -> void:
	var stride: float = STRIDE_SPEEDS.get(StringName(_active), 0.0)
	_player.speed_scale = clampf(_measured_speed / stride, 0.0, MAX_STRIDE_SCALE) if stride > 0.0 else 1.0
	# JUG-035: la frenada avanza en tiempo real (también la mezcla desde la carrera) y
	# `_play_brake` la adelanta al punto de la velocidad medida.
	if _is_braking_clip():
		_player.speed_scale = 1.0
	# ART-011: la recarga dura lo que la de WeaponComponent.
	if StringName(_active) in RELOAD_ANIMATIONS and _player.current_animation == _active:
		_player.speed_scale = _player.current_animation_length / _soldier.weapon.reload_seconds()
	# D177: el coste de encarar no se estira con la zancada al reducir el paso.
	# Se conserva el clip completo provisional; separar piernas/torso corresponde a F2.
	if _active in WALK_RAISE_CLIPS and _player.current_animation == _active:
		_player.speed_scale = _player.current_animation_length / WeaponComponent.CARRY_SECONDS
	if _active in COMPRESSED_RAISE_CLIPS and _player.current_animation == _active:
		_player.speed_scale = _player.current_animation_length / WeaponComponent.CARRY_SECONDS
	if _soldier.posture.is_transitioning():
		_player.speed_scale = 0.0 # pose gobernada por el reloj, también al invertir/pausar


func measured_speed() -> float:
	return _measured_speed


## JUG-021: velocidad horizontal medida (suavizada como `measured_speed`).
func measured_velocity() -> Vector3:
	return _measured_velocity


## JUG-021: hacia dónde mira el cuerpo lógico (horizontal).
func body_facing() -> Vector3:
	return _soldier.get_facing() if _soldier != null else Vector3.FORWARD


## JUG-021: se ve un ciclo de pasos cuyas piernas pueden girarse hacia la marcha (no el
## arrastre: las manos van al herido).
func is_stepping_clip() -> bool:
	return StringName(_active) in TWISTED_STRIDES and _player != null and _player.current_animation == _active


## JUG-031: hacia dónde da los pasos el clip que se ve, respecto al cuerpo (rad, positivo a la
## izquierda; STEP_ANGLES).
func step_angle() -> float:
	return STEP_ANGLES.get(StringName(_active), 0.0)


## JUG-031 (F2-3): el paso encarado según hacia dónde va respecto a donde mira el cuerpo.
func _walk_aim_clip() -> StringName:
	var current := StringName(_active)
	if _measured_speed < AIM_SECTOR_MIN_SPEED:
		return current if current == WALK_AIM_ANIMATION or current == WALK_AIM_BACK_ANIMATION \
			or current in WALK_AIM_SIDE_ANIMATIONS.values() else WALK_AIM_ANIMATION
	var angle := rad_to_deg(body_facing().signed_angle_to(_measured_velocity, Vector3.UP))
	var off := absf(angle)
	# El sector del clip actual se agranda AIM_SECTOR_HYSTERESIS por cada lado.
	var side_from := AIM_SIDE_DEGREES + (AIM_SECTOR_HYSTERESIS if current == WALK_AIM_ANIMATION else 0.0) 		- (AIM_SECTOR_HYSTERESIS if current in WALK_AIM_SIDE_ANIMATIONS.values() else 0.0)
	var back_from := AIM_BACK_DEGREES + (AIM_SECTOR_HYSTERESIS if current in WALK_AIM_SIDE_ANIMATIONS.values() else 0.0) 		- (AIM_SECTOR_HYSTERESIS if current == WALK_AIM_BACK_ANIMATION else 0.0)
	if off < side_from:
		return WALK_AIM_ANIMATION
	if off < back_from:
		return WALK_AIM_SIDE_ANIMATIONS[1 if angle > 0.0 else -1]
	return WALK_AIM_BACK_ANIMATION


## JUG-021 (F2-3): giro de piernas hacia la marcha (`StrideTwist`).
func stride_twist() -> StrideTwist:
	return _stride_twist


## JUG-034 (F2-6): inclinación con la aceleración (`BodyLean`).
func body_lean() -> BodyLean:
	return _body_lean


func foot_plant() -> FootPlant:
	return _foot_plant


func aim_pose() -> AimPose:
	return _aim_pose


## JUG-023: clips que llevan (o pueden llevar) la mejilla a la culata. AimPose solo actúa si el
## ojo queda junto a la línea de mira, así que en las subidas entra a medida que llega.
static func _aims_at_face(animation_name: String) -> bool:
	return animation_name == "walk" or animation_name.contains("aim") or animation_name.contains("fire") \
		or animation_name.contains("raise")


func _choose_animation(delta: float) -> void:
	_moving_reload = false
	# JUG-065: el salto manda sobre todo lo demás, también si cae herido a mitad (cae después).
	if _soldier.locomotion.is_vaulting():
		_update_vault()
		return
	if _vault_shown:
		_end_vault()
		if _lying or _dead:
			return
	if _lying or _getting_up:
		_update_lying(delta)
		return
	if not _soldier.is_capable():
		return
	# JUG-067: tumbado tras un derribo, sin fusil o recogiéndolo.
	if _update_knock_ground():
		return
	# Recogiendo el fusil, colgándolo o atendiendo, al terminar queda en guardia baja.
	if _update_recovery():
		_carry = Carry.LOW
		return
	if _update_sling():
		_carry = Carry.LOW
		return
	var care: Soldier.CareActivity = _soldier.care_activity
	# JUG-054/056: vendándose una pierna: tenderse girando de costado, la rodilla arriba y la venda.
	if care == Soldier.CareActivity.BANDAGE and _update_bandage():
		_carry = Carry.LOW
		return
	if CARE_ANIMATIONS.has(care):
		_carry = Carry.LOW
		# JUG-050: mientras acomoda al herido para la RCP, trabaja con las manos sobre el cuerpo.
		# JUG-051: también antes de empezar a acomodarlo (el herido espera a `treat`).
		var victim := _care_victim_visual() if care == Soldier.CareActivity.CPR else null
		_play(&"treat" if victim != null and victim.needs_arranging() else CARE_ANIMATIONS[care], 0.15)
		return
	if _shown_slung:
		_carry = Carry.LOW
		if _soldier.posture.is_crouched() or _soldier.posture.is_transitioning():
			_play(KNEEL_SLUNG_ANIMATION, 0.2)
		else:
			_play(WALK_SLUNG_ANIMATION if _is_stepping() else IDLE_SLUNG_ANIMATION, 0.2)
		return
	# Recoger el arma tiene prioridad sobre gestos, asomo y clips de disparo previos.
	# Las transiciones de postura mantienen sus apoyos; no cambian su estado físico.
	if _weapon_carry_target() == Carry.COMPRESSED and not _soldier.posture.is_transitioning() and not _soldier.lean.is_active():
		if _soldier.posture.is_prone():
			_update_carry(2, delta)
		elif _soldier.posture.is_crouched():
			_update_carry(1, delta)
		elif _is_stepping():
			_update_moving()
		else:
			_update_carry(0, delta)
		return
	if _active == "fire" or _active == "crouch_fire" or _active == PRONE_FIRE_ANIMATION:
		if _player.is_playing():
			return
	if _soldier.lean.is_active():
		_update_lean()
		return
	if _soldier.is_tapping() and not _soldier.posture.is_transitioning() and not _soldier.posture.is_prone():
		_carry = Carry.HIGH
		_play(TAP_ANIMATIONS[_soldier.posture.is_crouched()], 0.15)
		return
	var posture := _soldier.posture
	if posture.is_ground_transition():
		_update_prone_transition(posture)
		return
	if posture.is_transitioning():
		_update_crouch_transition(posture)
		return
	if posture.is_prone():
		_update_carry(2, delta)
	elif posture.is_crouched():
		_update_carry(1, delta)
	elif _is_stepping():
		_update_moving()
	elif _is_braking_clip() and _keeps_braking_clip():
		# JUG-035: ya parado, los pies terminan la frenada de la captura antes del reposo.
		_play_brake()
	else:
		_update_carry(0, delta)


## JUG-065 (D249): el clip `vault` en el punto del salto y el modelo a la altura del obstáculo.
func _update_vault() -> void:
	var locomotion := _soldier.locomotion
	if not _vault_shown:
		_vault_shown = true
		_player.play(VAULT_ANIMATION, VAULT_BLEND_SECONDS)
		_active = VAULT_ANIMATION
	var progress := locomotion.vault_progress()
	# En el GLB la primera clave (cuadro 1 de Blender) está en 1/24 s y la última en 20/24 s.
	_player.seek(VAULT_FIRST_KEY + Locomotion.VAULT_SECONDS * progress, true)
	var over := smoothstep(VAULT_RISE.x, VAULT_RISE.y, progress) * (1.0 - smoothstep(VAULT_FALL.x, VAULT_FALL.y, progress))
	_model.position.y = (locomotion.vault_height() - VAULT_CLIP_HEIGHT) * over
	_carry = Carry.LOW


func _end_vault() -> void:
	_vault_shown = false
	_model.position.y = 0.0
	if _after_vault.is_valid():
		var fall := _after_vault
		_after_vault = Callable()
		fall.call()


## Duración de un clip del modelo (pruebas), o -1 si no lo tiene.
func clip_length(clip: StringName) -> float:
	return _player.get_animation(clip).length if _player != null and _player.has_animation(clip) else -1.0


## Saltando (pruebas): el clip del salto está puesto.
func is_vault_shown() -> bool:
	return _vault_shown


## Da pasos: en marcha (D142: esperando su turno para salir no camina en el sitio) o frenando
## sin orden (D171).
func _is_stepping() -> bool:
	var locomotion := _soldier.locomotion
	return locomotion.is_moving and not locomotion.wait_turn or locomotion.is_braking()


## En marcha. D177: RUN de traslado bajo, TACTICAL/fuego encarado. El hold explícito en RUN
## sube con `walk_raise_*` y después sigue `walk`; el arma decide tiempo/preparación.
func _update_moving() -> void:
	if _weapon_carry_target() == Carry.COMPRESSED:
		_carry = Carry.COMPRESSED
		_play("walk_compressed", CARRY_BLEND_SECONDS)
		return
	var walk_raising := _active in WALK_RAISE_CLIPS
	# D133: si echa a correr (doble clic tras un clic), la carrera corta la subida del fusil.
	if walk_raising and _player.is_playing() and _player.current_animation == _active \
			and not _soldier.locomotion.is_sprinting() and not _soldier.locomotion.is_braking() \
			and _soldier.locomotion.gait == Locomotion.Gait.RUN and _soldier.fire_control.is_raising():
		return
	if _soldier.weapon.is_reloading():
		# JUG-032 (F2-4): recarga andando: las piernas, el paso encarado que toca; el torso, `reload`
		# en la capa de torso (`_update_reload_layer`). Termina con el fusil al hombro.
		_carry = Carry.AIM
		_moving_reload = true
		_play(_walk_aim_clip() if _soldier.fire_control.is_firing_on_move() else WALK_AIM_ANIMATION, 0.25)
	elif _soldier.fire_control.is_firing_on_move():
		_carry = Carry.AIM
		_play(_walk_aim_clip(), 0.25)
	elif _keeps_braking_clip():
		_play_brake()
	elif _soldier.locomotion.is_braking():
		# El tramo rápido conserva la carrera; no intentar cubrir 6 m/s con pasos de 1,4.
		var aiming := _soldier.fire_control.is_busy() or _active == TROT_AIM_ANIMATION or _active == WALK_AIM_ANIMATION
		var running := _measured_speed >= (RUN_CLIP_EXIT_SPEED if _is_running_clip() else RUN_CLIP_SPEED)
		_carry = Carry.AIM if aiming else Carry.LOW
		# Frenando sigue la carrera que llevaba (esprint, trote o trote apuntando).
		var run_clip := String(_active) if _active in [SPRINT_ANIMATION, TROT_AIM_ANIMATION] else "run"
		_play(run_clip if running else (WALK_AIM_ANIMATION if aiming else WALK_LOW_ANIMATION), 0.2)
	elif _soldier.locomotion.face_backward:
		_play("walk_back")
		_carry = Carry.LOW
	elif _soldier.health.state == HealthComponent.State.WOUNDED_MOBILE:
		_play("wounded_walk")
		_carry = Carry.LOW
	elif _soldier.locomotion.is_sprinting():
		# D170: arrancando o frenando, paso con el arma baja; no una carrera a cámara lenta.
		var running := _measured_speed >= (RUN_CLIP_EXIT_SPEED if _is_running_clip() else RUN_CLIP_SPEED)
		_play(SPRINT_ANIMATION if running else WALK_LOW_ANIMATION, 0.2)
		_carry = Carry.LOW
	elif _soldier.locomotion.gait == Locomotion.Gait.TACTICAL:
		# JUG-030 (D211): trote apuntando en busca de objetivos; con un compañero delante la mirada
		# (y el fusil) lo rodea por su costado libre. Arrancando o llegando, el paso encarado.
		_carry = Carry.AIM
		var running := _measured_speed >= (TROT_AIM_EXIT_SPEED if _active == TROT_AIM_ANIMATION else TROT_AIM_CLIP_SPEED)
		_play(TROT_AIM_ANIMATION if running else WALK_AIM_ANIMATION, 0.25)
	elif _weapon_carry_target() == Carry.LOW:
		# D177: traslado normal con el fusil bajo; clip según velocidad física, como sprint.
		var running := _measured_speed >= (RUN_CLIP_EXIT_SPEED if _is_running_clip() else RUN_CLIP_SPEED)
		_play("run" if running else WALK_LOW_ANIMATION, 0.2)
		_carry = Carry.LOW
	elif _carry != Carry.AIM and not _carry_is_aim_animation(_active):
		_play(WALK_RAISE_ANIMATIONS[Carry.HIGH if _carry == Carry.HIGH else Carry.LOW], 0.15)
		_carry = Carry.AIM
	elif walk_raising:
		_active = "walk"
		_player.play("walk", 0.0)
		_player.seek(WALK_RAISE_END_SECONDS, true)
	else:
		_carry = Carry.AIM
		_play("walk", 0.1)


## Va con un clip de carrera (`run` o `sprint`): para dejarlo tiene que bajar de
## RUN_CLIP_EXIT_SPEED.
func _is_running_clip() -> bool:
	return StringName(_active) in RUN_CLIPS


## JUG-035: se ve (o se sigue viendo) la frenada: con un clip de carrera frena más de
## BRAKE_CLIP_DECEL; ya frenando, hasta el final del clip salvo que vuelva a acelerar.
func _keeps_braking_clip() -> bool:
	if _soldier.locomotion.face_backward or _soldier.health.state == HealthComponent.State.WOUNDED_MOBILE:
		return false
	var decel := -_body_lean.acceleration().dot(body_facing())
	if not _is_braking_clip():
		return _is_running_clip() and decel >= BRAKE_CLIP_DECEL and _measured_speed > BRAKE_SPEEDS[BRAKE_SPEEDS.size() - 1]
	return decel > -BRAKE_CLIP_REACCEL and _player.current_animation_position < _player.current_animation_length - 0.001


func _is_braking_clip() -> bool:
	return StringName(_active) in BRAKE_ANIMATIONS.values()


## JUG-035: la frenada, con el torso del trote que llevaba (apuntando o en guardia baja), al punto
## de la captura que va a la velocidad medida; nunca hacia atrás, y avanza también sola
## (`_apply_stride_scale`): parado, termina en tiempo real.
func _play_brake() -> void:
	var aiming := _soldier.fire_control.is_busy() or _active == TROT_AIM_ANIMATION or _active == BRAKE_ANIMATIONS[true] \
			or _carry == Carry.AIM
	var clip: StringName = BRAKE_ANIMATIONS[aiming]
	if _active != clip:
		# Al subir el fusil a media frenada (orden de atacar), sigue desde el mismo punto.
		var at := _player.current_animation_position if _is_braking_clip() and _player.current_animation == _active else 0.0
		_play(clip, BRAKE_BLEND_SECONDS)
		if at > 0.0 and _player.current_animation == clip:
			_player.seek(at, true)
	_carry = Carry.AIM if aiming else Carry.LOW
	if _player.current_animation != _active:
		return
	var target := _player.current_animation_length * brake_fraction(_measured_speed)
	if target > _player.current_animation_position:
		_player.seek(target, true)


## JUG-035: punto de la frenada (0 al principio, 1 al final) en que la captura iba a `speed` m/s.
static func brake_fraction(speed: float) -> float:
	var last := BRAKE_SPEEDS.size() - 1
	if speed >= BRAKE_SPEEDS[0]:
		return 0.0
	for i in last:
		if speed >= BRAKE_SPEEDS[i + 1]:
			return (i + (BRAKE_SPEEDS[i] - speed) / (BRAKE_SPEEDS[i] - BRAKE_SPEEDS[i + 1])) / last
	return 1.0


## D134: inclinado por un canto, la animación de la fase de Lean, al punto en que va la fase
## (si se vuelve a mitad de inclinarse, endereza desde donde iba).
func _update_lean() -> void:
	var lean := _soldier.lean
	var prefix := LEAN_CROUCH_PREFIX if lean.stance == Posture.Stance.CROUCHED else ""
	var side_name := "right" if lean.side > 0 else "left"
	# En el canto, el fusil en guardia alta; inclinándose o inclinado, al hombro.
	_carry = Carry.AIM if lean.phase == Lean.Phase.LEAN_OUT or lean.phase == Lean.Phase.LEANED else Carry.HIGH
	# JUG-039: solo la cabeza, la inclinación a medias (`depth`) y el fusil en guardia alta.
	if lean.is_head_only():
		_carry = Carry.HIGH
		_play_head_lean(lean, prefix + "lean_" + side_name)
		return
	match lean.phase:
		Lean.Phase.SWAP_OUT:
			_play_lean_phase("swap_out", prefix + "swap_left", true)
		Lean.Phase.LEAN_OUT:
			_play_lean_phase("lean_out", prefix + "lean_" + side_name, true)
		Lean.Phase.LEANED:
			if _active.ends_with("_fire") and _player.is_playing():
				return
			_play(prefix + "lean_%s_aim" % side_name, 0.1)
		Lean.Phase.LEAN_IN:
			_play_lean_phase("lean_in", prefix + "lean_" + side_name, false)
		Lean.Phase.SWAP_BACK:
			_play_lean_phase("swap_back", prefix + "swap_left", false)


## JUG-039: el clip de inclinarse, quieto en la fracción que lleva inclinada (`Lean.amount`).
func _play_head_lean(lean: Lean, animation_name: String) -> void:
	var active := "head:%s" % animation_name
	if _active != active:
		_active = active
		_player.play(animation_name, 0.1)
	_player.seek(_player.get_animation(animation_name).length * lean.amount(), true)


func _play_lean_phase(key: String, animation_name: String, forward: bool) -> void:
	var active := "%s:%s" % [key, animation_name]
	if _active == active:
		return
	_active = active
	var length := _player.get_animation(animation_name).length
	var done := _soldier.lean.phase_progress()
	if forward:
		_player.play(animation_name, 0.1)
		_player.seek(length * done, true)
	else:
		_player.play_backwards(animation_name, 0.1)
		_player.seek(length * (1.0 - done), true)


## JUG-056: la venda que se ve (pruebas).
func bandage_visual() -> BandageVisual:
	return _bandage


## Animación que se ve (pruebas).
func active_animation() -> String:
	return _active


## D119: animaciones con el fusil ya al hombro (desde ellas, caminar no tiene que subirlo).
static func _carry_is_aim_animation(animation_name: String) -> bool:
	return animation_name in ["aim", "crouch_aim", "fire", "crouch_fire", "walk", "walk_aim", "walk_aim_left",
		"walk_aim_right", "walk_aim_back", "raise_low", "raise_high",
		"crouch_raise_low", "crouch_raise_high", CROUCH_AIM_TRANSITION]


## D119: una de las animaciones de subir el fusil quieto (o, al revés, de bajarlo).
static func _is_raise_animation(animation_name: String) -> bool:
	return StringName(animation_name) in RAISE_CLIPS


## JUG-056 (D240): el clip del vendaje propio en el punto en que va (ver BANDAGE_ANIMATIONS).
## False si no toca (p. ej., DOWN sin la postura yendo al suelo): sigue lo de siempre.
func _update_bandage() -> bool:
	var zone := _soldier.bandaging_zone
	var clip: StringName = &""
	var at := 0.0
	match _soldier.bandage_stage:
		Soldier.BandageStage.DOWN:
			var posture := _soldier.posture
			if _soldier.bandage_from_prone:
				# Ya tendido: el tick antes de SETTLE, el principio de `prone_to_bandage`.
				clip = BANDAGE_SETTLE_ANIMATIONS.get(zone, &"")
			elif posture.is_prone() and not posture.is_transitioning():
				# Ya en el suelo y SelfAid aún no pasó a SETTLE (un tick): donde acaba el tenderse;
				# con el tendido de siempre, ese tick saltaba (BND-08).
				clip = BANDAGE_DOWN_ANIMATIONS.get(zone, &"")
				at = BANDAGE_DOWN_SHARE
			elif posture.is_transitioning() and posture.target_stance == Posture.Stance.PRONE and not posture.is_diving():
				clip = BANDAGE_DOWN_ANIMATIONS.get(zone, &"")
				at = BANDAGE_DOWN_SHARE * posture.pose_progress()
			else:
				return false
		Soldier.BandageStage.SETTLE:
			if _soldier.bandage_from_prone:
				clip = BANDAGE_SETTLE_ANIMATIONS.get(zone, &"")
				at = _soldier.bandage_progress
			else:
				clip = BANDAGE_DOWN_ANIMATIONS.get(zone, &"")
				at = BANDAGE_DOWN_SHARE + (1.0 - BANDAGE_DOWN_SHARE) * _soldier.bandage_progress
		Soldier.BandageStage.WRAP:
			clip = BANDAGE_ANIMATIONS.get(zone, &"")
			at = _soldier.bandage_progress
		_:
			return false
	if not _player.has_animation(clip):
		return false
	if _player.current_animation != clip:
		_player.play(clip, BANDAGE_BLEND_SECONDS)
	_active = String(clip)
	_player.seek(_player.get_animation(clip).length * clampf(at, 0.0, 1.0), true)
	return true


## Agacharse o levantarse: si ya se ve el fusil al hombro, va apuntando; si no, en guardia
## baja, y al terminar lo sube si toca (FireControl espera a que termine para subirlo).
func _update_crouch_transition(posture: Posture) -> void:
	_update_support_transition(posture)


func _update_support_transition(posture: Posture) -> void:
	var clip := posture.transition_clip()
	if _player.current_animation != clip:
		_player.play(clip, 0.0)
	_active = PRONE_DOWN_ACTIVE if posture.is_ground_transition() and posture.is_lowering_support() else \
		PRONE_UP_ACTIVE if posture.is_ground_transition() else String(clip)
	_reversing_crouch = not posture.is_lowering_support()
	_player.seek(_player.get_animation(clip).length * posture.pose_progress(), true)
	_carry = Carry.COMPRESSED if String(clip).ends_with("compressed") else \
		Carry.AIM if clip == CROUCH_AIM_TRANSITION else Carry.LOW


## D119: quieto de pie (`side` 0), de rodillas (1) o tendido (2), con la guardia que toca.
## Al cambiar al hombro, sube el fusil (`*_raise*`); al dejarlo, la misma animación al revés
## lo baja; si cambia a mitad, vuelve desde donde va. Entre guardia baja y alta, una mezcla.
func _update_carry(side: int, _delta: float) -> void:
	if _soldier.weapon.is_reloading() and _weapon_carry_target() != Carry.COMPRESSED:
		_play_reload(side)
		return
	var wanted := _weapon_carry_target()
	var raising := _is_raise_animation(_active)
	if raising and _player.is_playing() and _player.current_animation == _active:
		var lowering_to: Carry = _carry
		if (wanted == Carry.AIM) == (lowering_to == Carry.AIM):
			return
	if wanted == Carry.AIM and _carry != Carry.AIM:
		var from := _carry if RAISE_ANIMATIONS.has(_carry) else Carry.LOW
		_raise(RAISE_ANIMATIONS[from][side], true)
		_carry = Carry.AIM
		return
	if wanted != Carry.AIM and _carry == Carry.AIM:
		_raise(RAISE_ANIMATIONS[wanted][side], false)
		_carry = wanted
		return
	if raising and _player.is_playing():
		return
	_play(IDLE_ANIMATIONS[wanted][side], CARRY_BLEND_SECONDS if wanted != _carry else 0.2)
	_carry = wanted


func _weapon_carry_target() -> Carry:
	match _soldier.weapon.carry_target():
		WeaponComponent.Carry.AIM:
			return Carry.AIM
		WeaponComponent.Carry.HIGH:
			return Carry.HIGH
		WeaponComponent.Carry.COMPRESSED:
			return Carry.COMPRESSED
	return Carry.LOW


## JUG-032 (F2-4): recargando andando, `reload` en la capa de torso al punto en que va la recarga
## de WeaponComponent y a su ritmo; si no, la capa se apaga (fundiendo).
func _update_reload_layer() -> void:
	if _upper_layer == null:
		return
	if not _moving_reload:
		if _upper_layer.is_shown() and _upper_layer.upper_clip() == RELOAD_ANIMATIONS[0]:
			_upper_layer.hide_upper(RELOAD_LAYER_FADE_SECONDS)
		return
	var length := _player.get_animation(RELOAD_ANIMATIONS[0]).length
	var time := length * _soldier.weapon.reload_progress()
	_upper_layer.show_upper(RELOAD_ANIMATIONS[0], time, RELOAD_LAYER_FADE_SECONDS,
		length / _soldier.weapon.reload_seconds())
	# El reloj de la simulación manda (una recarga interrumpida empieza de nuevo).
	if absf(_upper_layer.upper_time() - time) > RELOAD_LAYER_SLACK_SECONDS:
		_upper_layer.seek_upper(time)


## ART-011: la recarga de la postura `side`, desde el punto en que va la de WeaponComponent
## (si empezó caminando, no la repite desde el principio). Termina con el fusil al hombro.
func _play_reload(side: int) -> void:
	var animation_name := RELOAD_ANIMATIONS[side]
	if _active == animation_name:
		return
	_active = animation_name
	_carry = Carry.AIM
	_player.play(animation_name, 0.15)
	_player.seek(_player.current_animation_length * _soldier.weapon.reload_progress(), true)


## Sube (`up`) o baja el fusil con `animation_name`; si ya va esa misma, sigue desde donde va.
func _raise(animation_name: String, up: bool) -> void:
	var same := _active == animation_name and _player.current_animation == animation_name and _player.is_playing()
	_active = animation_name
	if up:
		_player.play(animation_name, -1.0 if same else 0.1)
	else:
		_player.play_backwards(animation_name, -1.0 if same else 0.1)


## Guardia del fusil quieto que se ve (D119; pruebas).
func carry() -> Carry:
	return _carry


func _on_shot_fired(_from: Vector3, _to: Vector3) -> void:
	if _player == null or not _soldier.is_capable() or CARE_ANIMATIONS.has(_soldier.care_activity) or _shown_slung:
		return
	# En marcha (D116) o frenando (D171) sigue caminando con el arma al hombro: `fire` pararía
	# las piernas.
	if _soldier.locomotion.is_moving or _soldier.locomotion.is_braking():
		return
	_active = ""
	if _soldier.lean.is_active():
		var prefix := LEAN_CROUCH_PREFIX if _soldier.lean.stance == Posture.Stance.CROUCHED else ""
		_play(prefix + "lean_%s_fire" % ("right" if _soldier.lean.side > 0 else "left"), 0.0)
		return
	if _soldier.posture.is_prone():
		_play(PRONE_FIRE_ANIMATION, 0.0)
		return
	_play("crouch_fire" if _soldier.posture.is_crouched() else "fire", 0.0)


## D117: tenderse (`prone_transition` adelante; desde agachado empieza en la rodilla) o
## levantarse del suelo (la misma al revés, hasta de pie; si se queda agachado, la rodilla
## llega por el camino y después entra `crouch_idle`).
func _update_prone_transition(posture: Posture) -> void:
	if not posture.is_diving():
		_update_support_transition(posture)
		return
	# JUG-029: corriendo, `prone_dive`, al ritmo del reloj (como las demás transiciones; sin
	# fundido: con el reproductor a velocidad 0 no avanzaría). Empieza en la pose de `sprint`.
	if _player.current_animation != PRONE_DIVE_ANIMATION:
		_player.play(PRONE_DIVE_ANIMATION, 0.0)
	_active = PRONE_DOWN_ACTIVE
	_player.seek(_player.current_animation_length * posture.dive_progress(), true)
	# D119: la transición acaba (en el suelo o de pie) con el fusil en guardia baja.
	_carry = Carry.LOW


## Cae y queda tendido, vivo (abatido o crítico): la caída y después el cuerpo tendido.
func play_down() -> void:
	if _player == null or _lying:
		return
	# JUG-065: a mitad de un salto, cae al terminarlo (el cuerpo sigue hasta el otro lado).
	if _soldier.locomotion.is_vaulting():
		_after_vault = play_down
		return
	_lying = true
	_getting_up = false
	_picking_up = false
	_shown_slung = false
	_drop_weapon(_soldier.get_facing() * 0.6 + Vector3.UP * 0.4)
	_model.scale.x = 1.0
	# JUG-048: se desploma con física desde la pose que tiene; debajo, `lying` para lo que no
	# tiene cuerpo físico (cuello, manos y pies).
	var facing := _soldier.get_facing()
	var topple := _soldier.lying_head * COLLAPSE_CHEST_SPEED
	_topple = topple
	if _start_ragdoll(facing * COLLAPSE_FORWARD_SPEED + Vector3.DOWN * COLLAPSE_DOWN_SPEED, topple):
		_active = ""
		_play(LYING_ANIMATION, 0.3)
		return
	_active = DOWN_ANIMATION
	_player.play(DOWN_ANIMATION, 0.12)


## JUG-066 (D250): la onda lo tira: cae con física hacia `push` (el empuje lógico, m) desde la pose
## que tiene, suelta el fusil si `drops_weapon` y queda tendido hasta que Soldier lo levanta
## (`play_get_up`). A mitad de un salto, Soldier solo lo aturde (no llega aquí).
func play_knockdown(push: Vector3, drops_weapon: bool) -> void:
	if _player == null or _lying or _dead:
		return
	_lying = true
	_getting_up = false
	_picking_up = false
	_shown_slung = false
	var away := GroundMath.flat(push)
	var direction := away.normalized() if away.length() > 0.01 else -_soldier.get_facing()
	_knock_rising = false
	if drops_weapon:
		var drop_speed := KNOCKDOWN_DROP_SPEED.x + away.length() * KNOCKDOWN_DROP_SPEED_PER_METER
		_drop_weapon(direction * drop_speed + Vector3.UP * KNOCKDOWN_DROP_SPEED.y)
	_model.scale.x = 1.0
	var speed := KNOCKDOWN_SPEED_BASE + away.length() * KNOCKDOWN_SPEED_PER_METER
	# El pecho sale antes que la cadera: cae de espaldas a la explosión.
	_topple = direction * KNOCKDOWN_CHEST_SPEED
	if _start_ragdoll(direction * speed + Vector3.UP * KNOCKDOWN_UP_SPEED, _topple):
		_active = ""
		_play(LYING_ANIMATION, 0.3)
		return
	_active = DOWN_ANIMATION
	_player.play(DOWN_ANIMATION, 0.12)


## JUG-067 (D251): dónde quedó el cuerpo derribado, para que Soldier se ponga ahí antes de
## reincorporarse: `position` (el nodo, con la cadera de la pose tendida sobre la del ragdoll),
## `facing` (hacia la cabeza; boca abajo, deshecho el giro del pecho de la pose tendida) y
## `face_up`. {} sin ragdoll.
func knockdown_rest() -> Dictionary:
	var body := ragdoll()
	if body == null or body.hips == null or body.chest == null:
		return {}
	var hips := (body.hips.global_transform * body.hips.body_offset.affine_inverse()).origin
	var chest := (body.chest.global_transform * body.chest.body_offset.affine_inverse()).origin
	var spine := GroundMath.flat(chest - hips)
	spine = spine.normalized() if spine.length() > 0.05 else _soldier.get_facing()
	var face_up := _ragdoll_front(body.chest).dot(Vector3.UP) > 0.0
	var facing := spine if face_up else spine.rotated(Vector3.UP, deg_to_rad(KNOCK_PRONE_SPINE_YAW))
	var position := Vector3(hips.x, _soldier.global_position.y, hips.z) - facing * KNOCK_PRONE_HIPS_AHEAD
	return {"position": position, "facing": facing, "face_up": face_up}


## JUG-067: se reincorpora cuerpo a tierra desde el ragdoll (Soldier ya lo puso en `knockdown_rest`):
## boca arriba se da la vuelta (`knock_roll`, que empieza tendido boca arriba con la cadera donde la
## tiene la pose tendida); boca abajo, la pose tendida (sin fusil, o con él si no lo soltó) entra
## mientras el ragdoll cede.
func play_knock_rise(face_up: bool) -> void:
	if _player == null or not _lying or _dead:
		return
	_lying = false
	_getting_up = true
	_knock_rising = true
	_model.position = Vector3.ZERO
	_variation.influence = 0.0
	_variation.active = false
	var armed := _prop != null and not _prop.is_loose()
	var clip: StringName = KNOCK_ROLL_ANIMATION if face_up else (PRONE_IDLE_ANIMATION if armed else PRONE_EMPTY_ANIMATION)
	_knock_fade_seconds = KNOCK_ROLL_FADE_SECONDS if face_up else KNOCK_SETTLE_FADE_SECONDS
	_active = clip
	_player.play(clip, 0.0)
	_player.seek(0.0, true)
	if _ragdoll == null:
		_knock_rising = face_up


## JUG-067: recoge el fusil tumbado (`prone_pickup`); la mano lo toma donde está (D112).
func play_prone_pickup() -> void:
	if _player == null or _dead:
		return
	_active = PRONE_PICKUP_ANIMATION
	_player.play(PRONE_PICKUP_ANIMATION, 0.15)


## JUG-067: tumbado tras el derribo: sin fusil, la pose sin él; recogiéndolo, `prone_pickup` y la
## mano lo toma en PRONE_PICKUP_GRAB_SECONDS. True mientras esto decide la animación.
func _update_knock_ground() -> bool:
	if _prop == null:
		return false
	if _soldier.concussion.phase == Concussion.Phase.PICKUP:
		if _active != PRONE_PICKUP_ANIMATION:
			play_prone_pickup()
		if _prop.is_loose() and _player.current_animation == PRONE_PICKUP_ANIMATION \
				and _player.current_animation_position >= PRONE_PICKUP_GRAB_SECONDS:
			_prop.grab(_weapon_mount, PRONE_PICKUP_LIFT_LEFT_SECONDS if _pickup_side == 1 else PRONE_PICKUP_LIFT_SECONDS, false)
		_carry = Carry.LOW
		return true
	if not _prop.is_loose():
		if _active == PRONE_PICKUP_ANIMATION and _player.is_playing():
			_carry = Carry.LOW
			return true
		return false
	if not _soldier.concussion.holds():
		# Recogiéndolo tumbado, ya puede disparar y la mano no llegó a tomarlo (presentación
		# atrasada): lo toma ahora. Fuera del derribo (herido que va a por él, D112), nada.
		if _active == PRONE_PICKUP_ANIMATION or _active == PRONE_EMPTY_ANIMATION:
			_prop.grab(_weapon_mount, PRONE_PICKUP_LIFT_SECONDS, false)
		return false
	if _soldier.posture.is_prone() and not _soldier.posture.is_transitioning():
		_play(PRONE_EMPTY_ANIMATION, 0.25)
		_carry = Carry.LOW
		return true
	return false


## JUG-066: aturdido de pie, el cuerpo entero se balancea de lado sobre los pies; al pasar, vuelve
## derecho poco a poco. Solo presentación.
func _update_stagger_sway(delta: float) -> void:
	var staggering := _soldier.concussion.is_staggering() and not (_lying or _getting_up or _dead) \
		and not _soldier.locomotion.is_vaulting() and not _soldier.posture.is_prone()
	if not staggering and _model.rotation.z == 0.0:
		_stagger_time = 0.0
		return
	var target := 0.0
	if staggering:
		_stagger_time += delta
		var fade := minf(_stagger_time / 0.4, 1.0)
		target = deg_to_rad(STAGGER_SWAY_DEGREES) * fade * sin(_stagger_time * TAU * STAGGER_SWAY_HZ)
	_model.rotation.z = move_toward(_model.rotation.z, target, delta * 0.6)


## JUG-048: empieza el ragdoll desde la pose actual con la velocidad `velocity` (m/s, todo el
## cuerpo). False si el rig no lo permite.
func _start_ragdoll(velocity: Vector3, chest_velocity: Vector3 = Vector3.ZERO) -> bool:
	if _ragdoll != null:
		_ragdoll.stop()
	_foot_plant.follow(false)
	_aim_pose.follow(false, 1.0)
	if _player != null and _animation_delta > 0.0:
		_advance_animation()
	if _upper_layer != null:
		_upper_layer.hide_upper(0.0)
		_upper_layer.apply(0.0)
	_variation.influence = 0.0
	_variation.active = false
	_tilt.basis = Basis.IDENTITY
	_arrange = Arrange.NONE
	_ragdoll = SoldierRagdoll.new()
	# JUG-066: sin los cuerpos de los miembros arrancados.
	if _amputation != null:
		_ragdoll.remove_bodies(_amputation.ragdoll_bones())
	# El impulso, a la cadera: el resto la sigue por las articulaciones.
	var chest_mass := 0.0
	for spec in SoldierRagdoll.BODIES:
		chest_mass = spec["mass"] if spec["bone"] == "Chest" else chest_mass
	if _ragdoll.start(_skeleton, velocity * float(SoldierRagdoll.BODIES[0]["mass"]), chest_velocity * chest_mass):
		_last_drag_target = Vector3.INF
		_keep_amputation_last()
		return true
	_ragdoll.stop()
	_ragdoll = null
	return false


## JUG-228: la variante del cuerpo que se ve (BODY_VARIANT_DEFAULT o BODY_VARIANT_CREW).
func body_variant() -> StringName:
	return _body_variant


## JUG-228: cambia la malla del cuerpo por la de `variant` para el bando del soldado, sobre el mismo
## esqueleto (mismos huesos, animaciones, fusil y efectos). Solo presentación. Devuelve false (y no
## cambia nada) si el bando no tiene esa variante, si ya la tiene o si el cuerpo ya está mutilado.
func set_body_variant(variant: StringName) -> bool:
	if _skeleton == null or _soldier == null or variant == _body_variant:
		return false
	if _amputation != null or _devastation != null:
		return false
	var path := _model_path
	if variant != BODY_VARIANT_DEFAULT:
		var by_faction: Dictionary = BODY_VARIANT_SCENES.get(variant, {})
		path = by_faction.get(_soldier.faction_id, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return false
	var scene := load(path) as PackedScene
	var source := scene.instantiate() as Node3D if scene != null else null
	var source_skeleton := source.find_child("Skeleton3D", true, false) as Skeleton3D if source != null else null
	if source_skeleton == null or source_skeleton.get_bone_count() != _skeleton.get_bone_count():
		if source != null:
			source.free()
		return false
	if variant == BODY_VARIANT_DEFAULT:
		SkinnedMeshMerger.merge(source_skeleton, path)
	var parts: Array[MeshInstance3D] = []
	for child in source_skeleton.get_children():
		var part := child as MeshInstance3D
		if part != null and part.skin != null:
			parts.append(part)
	if parts.is_empty():
		source.free()
		return false
	for child in _skeleton.get_children():
		var old := child as MeshInstance3D
		if old != null and old.skin != null:
			_skeleton.remove_child(old)
			old.queue_free()
	for part in parts:
		source_skeleton.remove_child(part)
		part.owner = null
		_skeleton.add_child(part)
		_skeleton.move_child(part, 0)
		part.skeleton = part.get_path_to(_skeleton)
		part.layers = WoundVisual.BODY_RENDER_LAYER
	source.free()
	BodyMeshData.prepare(_skeleton, path)
	_body_variant = variant
	if _bandage != null:
		_bandage.configure(_skeleton, _soldier, path)
	return true


## JUG-066 (D250): le arrancaron `zone` por una explosión en `origin`.
func _on_amputated(zone: String, origin: Vector3) -> void:
	# JUG-068: sin contenido gráfico no se ve (la simulación lo guarda igual).
	if _skeleton == null or not GoreSettings.is_enabled():
		return
	if _wounds != null:
		_wounds.on_amputated(zone, origin)
	if zone == LimbLoss.FACE or zone == LimbLoss.TORSO:
		if _devastation == null:
			_devastation = DevastationVisual.new()
			_devastation.name = "Devastation"
			_devastation.configure(_skeleton, _soldier.entity_id.hash())
			add_child(_devastation)
		_devastation.carve(zone, origin)
		return
	if not AmputationVisual.ZONES.has(zone):
		return
	if _amputation == null:
		_amputation = AmputationVisual.new()
		_amputation.name = "Amputation"
		_amputation.configure(_skeleton)
		_skeleton.add_child(_amputation)
	_amputation.amputate(zone, origin, _soldier.get_parent())
	_keep_amputation_last()
	if _ragdoll != null:
		_ragdoll.remove_bodies(_amputation.ragdoll_bones())


## JUG-066: el encogido del miembro va después de todo (también del ragdoll).
func _keep_amputation_last() -> void:
	if _amputation != null and _amputation.get_parent() == _skeleton:
		_skeleton.move_child(_amputation, -1)


## JUG-068: las heridas que se ven (pruebas).
func wounds() -> WoundVisual:
	return _wounds


## JUG-070: cara y tronco abiertos (null si no hay destrozo).
func devastation() -> DevastationVisual:
	return _devastation


## JUG-066: los miembros arrancados que se ven (pruebas), o null.
func amputation() -> AmputationVisual:
	return _amputation


## JUG-048: el ragdoll del caído está activo (pruebas).
func ragdoll() -> SoldierRagdoll:
	return _ragdoll if _ragdoll != null and _ragdoll.is_running() else null


## Se levanta: se incorpora, apoya una rodilla y se pone de pie; al acabar, vuelven las
## animaciones normales.
func play_get_up() -> void:
	if _player == null or not _lying:
		return
	_lying = false
	_getting_up = true
	_active = GET_UP_ANIMATION
	_player.play(GET_UP_ANIMATION, 0.2)


func is_lying() -> bool:
	return _lying


## JUG-298: subido tendido a un vehículo: sin ragdoll (quedaría donde cayó) y con su fusil en el montaje.
func settle_aboard() -> void:
	if _ragdoll != null:
		_ragdoll.stop()
		_ragdoll = null
	_cpr_posed = false
	_arrange_rate = 0.0
	_arrange = Arrange.NONE
	if _prop != null and _weapon_mount != null and not _prop.is_held():
		_prop.hold(_weapon_mount)


## Pecho del cuerpo tal como se ve (entre el pecho y el cuello), para la cinta del arrastre.
## JUG-048: con ragdoll, el pecho físico (la pose del esqueleto leída fuera de su actualización
## es la de la animación, sin el ragdoll).
func handle_point() -> Vector3:
	var body := ragdoll()
	if body != null and _soldier.dragged_by_legs:
		# JUG-052: por las piernas, entre los dos pies.
		var feet := _ragdoll_bodies(["Foot.L", "Foot.R"])
		if feet.size() == 2:
			return feet[0].global_position.lerp(feet[1].global_position, 0.5)
	if body != null and body.chest != null:
		return body.chest.global_position
	var chest := _skeleton.find_bone("Chest") if _skeleton != null else -1
	var neck := _skeleton.find_bone("Neck") if _skeleton != null else -1
	if chest < 0 or neck < 0:
		return Vector3.INF
	var a := _skeleton.global_transform * _skeleton.get_bone_global_pose(chest).origin
	var b := _skeleton.global_transform * _skeleton.get_bone_global_pose(neck).origin
	return a.lerp(b, 0.5)


## Cadera del modelo tal como se ve (pruebas: el cuerpo tendido sigue a su nodo).
func hips_point() -> Vector3:
	var body := ragdoll()
	if body != null and body.hips != null:
		return body.hips.global_position
	return _animation_hips_point()


## Cadera de la pose animada (leída fuera de la actualización del esqueleto, sin el ragdoll).
func _animation_hips_point() -> Vector3:
	if _skeleton == null or _hips_bone < 0:
		return Vector3.INF
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_hips_bone).origin


## Tendido o levantándose: elige la animación, mantiene la cadera sobre el nodo y hace
## entrar o salir la variación de la pose. Al terminar de levantarse, devuelve el control
## a las animaciones normales.
func _update_lying(delta: float) -> void:
	var falling := _active == DOWN_ANIMATION and _player.is_playing()
	if _lying and not _dead and not falling:
		var dragged := _soldier.care_activity == Soldier.CareActivity.DRAGGED
		if dragged:
			_play(DRAGGED_ANIMATION, 0.3)
		else:
			# JUG-050: en la RCP, tendido sin la seña (el brazo no se cruza con los del rescatista).
			var gesture := _soldier.help_gesture and not _soldier.health.is_cpr_active()
			_play(CALL_HELP_ANIMATION if gesture else LYING_ANIMATION, 0.3)
	_update_carried_weapon()
	_update_cpr_pose()
	_update_resting_arms(delta)
	if _ragdoll != null and not (_dead and not _lying):
		_update_ragdoll(delta)
		# El nodo inclinado con el suelo (lleva el anillo de salud); el ragdoll no lo nota. Recién
		# quitado (al levantarse o acomodado para la RCP), sigue como sin él. Mientras se le
		# acomoda, la pose tendida entra debajo con la cadera sobre el nodo.
		if _ragdoll != null and _arrange_rate <= 0.0:
			_follow_ground(delta)
			return
	# JUG-050: en la RCP, sin variación: los brazos a los costados, fuera de los del rescatista.
	var target := 1.0 if _lying and not falling and not (_cpr_posed or _arrange_rate > 0.0) else 0.0
	_variation.influence = move_toward(_variation.influence, target, delta / VARIATION_FADE_SECONDS)
	_variation.active = _variation.influence > 0.0
	_follow_ground(delta)
	if _knock_rising:
		# JUG-067: el nodo ya está donde quedó el cuerpo; la pose tendida es la del clip. Termina al
		# acabar la vuelta o, boca abajo, cuando el ragdoll ya cedió.
		if _active != KNOCK_ROLL_ANIMATION or not _player.is_playing():
			_knock_rising = false
			_getting_up = false
			_model.position = Vector3.ZERO
			_model.scale.x = 1.0
		return
	_center_hips()
	if _getting_up and not _player.is_playing():
		_getting_up = false
		_active = ""
		_model.position = Vector3.ZERO
		_model.scale.x = 1.0
		_tilt.basis = Basis.IDENTITY
		_variation.influence = 0.0
		_variation.active = false


## JUG-048: tendido con ragdoll. La seña de ayuda libera el brazo; al levantarse, el ragdoll
## cede a `get_up` en RAGDOLL_FADE_SECONDS y se quita.
func _update_ragdoll(delta: float) -> void:
	var gesture := _lying and not _dead and _soldier.help_gesture \
		and _soldier.care_activity != Soldier.CareActivity.DRAGGED and not _soldier.health.is_cpr_active()
	if gesture != _ragdoll.has_help_arm_free():
		_ragdoll.free_help_arm(gesture)
	var rate := 1.0 / RAGDOLL_FADE_SECONDS if _getting_up else _arrange_rate
	if _knock_rising:
		rate = 1.0 / _knock_fade_seconds
	if rate <= 0.0:
		return
	_ragdoll.set_influence(_ragdoll.get_influence() - delta * rate)
	if _ragdoll.get_influence() <= 0.0:
		_ragdoll.stop()
		_ragdoll = null
		_cpr_posed = _arrange_rate > 0.0 and _lying
		_arrange_rate = 0.0
		_arrange = Arrange.NONE


## JUG-050 (D234): la RCP se hace sobre el pecho de un cuerpo boca arriba. Al empezar, si el
## tendido tiene ragdoll, el rescatista lo acomoda; al terminar (estabilizado, crítico o muerto),
## el cuerpo vuelve a quedar suelto desde la pose tendida.
## JUG-051 (D235): el acomodo lo hace el rescatista con el cuerpo físico (`_arrange_ragdoll`): si
## no está boca arriba, lo da vuelta hacia sí; después lo endereza; y solo al final la pose
## tendida entra, corta. Si la RCP se corta antes, el cuerpo queda como esté.
func _update_cpr_pose() -> void:
	var cpr := _lying and not _dead and _soldier.health.is_cpr_active()
	if cpr and _ragdoll != null and _arrange == Arrange.NONE and not _getting_up and _rescuer_ready():
		_start_arranging()
	elif not cpr and _arrange in [Arrange.ROLL, Arrange.ALIGN]:
		_arrange = Arrange.NONE
	elif not cpr and _cpr_posed:
		_cpr_posed = false
		if _lying and _ragdoll == null:
			_start_ragdoll(Vector3.ZERO)


## JUG-050: el ragdoll está boca arriba, con la cadera cerca del nodo y alineado con el frente.
func _is_arranged() -> bool:
	var chest := _ragdoll.chest
	var hips := _ragdoll.hips
	if chest == null or hips == null:
		return false
	# El frente del modelo es +Z (en la base del hueso, deshecho el giro del cuerpo físico).
	return _ragdoll_front(chest).dot(Vector3.UP) >= SUPINE_MIN_DOT and _is_lined_up()


## JUG-051: empieza el acomodo: dónde está el rescatista; si el cuerpo no está en su sitio, lo
## endereza primero (ALIGN) y, si no está boca arriba, después lo da vuelta (ROLL).
func _start_arranging() -> void:
	_arrange_time = 0.0
	_rolled = false
	if _ragdoll.has_help_arm_free():
		_ragdoll.free_help_arm(false)
	var rescuer := _cpr_rescuer()
	var toward := GroundMath.flat(rescuer.global_position - global_position) if rescuer != null else Vector3.ZERO
	_arrange_toward = toward.normalized() if toward.length() > 0.05 else _soldier.get_facing().cross(Vector3.UP).normalized()
	if not _is_lined_up():
		_arrange = Arrange.ALIGN
	elif not _is_supine():
		_start_roll()
	else:
		_finish_arranging()


## JUG-051: el giro en bloque: qué lado del cuerpo (±X del modelo) sube, el que agarra el
## rescatista.
func _start_roll() -> void:
	_arrange = Arrange.ROLL
	_rolled = true
	_arrange_time = 0.0
	_roll_assist = 0.0
	# Por el camino corto hasta boca arriba; del todo boca abajo (no hay uno claro), dándole
	# primero la espalda al rescatista. Con el corto, un cuerpo algo ladeado no gira primero hacia
	# abajo.
	var front := _ragdoll_front(_ragdoll.chest)
	var spine := _spine_axis()
	var shortest := front.cross(Vector3.UP)
	if front.dot(Vector3.UP) > ROLL_FLAT_DOT:
		_roll_sign = 1.0 if shortest.dot(spine) >= 0.0 else -1.0
	else:
		_roll_sign = 1.0 if spine.cross(front).dot(-_arrange_toward) >= 0.0 else -1.0
	var rising := _roll_axis().cross(_ragdoll_side(_ragdoll.chest))
	_arrange_side = 1.0 if rising.dot(Vector3.UP) + rising.dot(_arrange_toward) * 0.5 >= 0.0 else -1.0


## JUG-051: el paso físico del acomodo, como lo haría el rescatista con un cuerpo fuera de su
## sitio: ALIGN, lo endereza tirando de él (la cadera hacia el nodo y el pecho hacia el frente del
## soldado), así queda tendido delante de él; ROLL, lo da vuelta en bloque hacia él (boca abajo,
## primero queda de costado dándole la espalda y después boca arriba) con la cadera en su sitio;
## los miembros lo siguen por las articulaciones. SETTLE: la pose tendida entra mientras el giro
## lo sostiene boca arriba.
func _arrange_ragdoll(delta: float) -> void:
	_arrange_time += delta
	var chest := _ragdoll.chest
	var hips := _ragdoll.hips
	if chest == null or hips == null:
		_finish_arranging()
		return
	var hips_goal := Vector3(global_position.x, hips.global_position.y, global_position.z)
	var front := _ragdoll_front(chest)
	# Gira el tronco hacia boca arriba, más despacio al acercarse; ya boca arriba (enderezándolo
	# después del giro, o con la pose entrando), lo sostiene: sin esto, el impulso del giro lo
	# volvía a dejar boca abajo.
	var remaining := acos(clampf(front.dot(Vector3.UP), -1.0, 1.0))
	if _arrange == Arrange.ROLL:
		var wanted := ROLL_SPEED * clampf(remaining / ROLL_SLOW_ANGLE, ROLL_MIN_SHARE, 1.0)
		# Trabado (de costado, levantándolo sobre el hombro, el peso lo devuelve), hace cada vez más
		# fuerza; subir la parte proporcional lo hacía oscilar.
		if chest.angular_velocity.dot(_roll_axis()) < wanted * 0.5:
			_roll_assist = minf(_roll_assist + ROLL_ASSIST_GROWTH * delta, ROLL_ASSIST_MAX)
		_spin_trunk(_roll_axis() * wanted, _roll_assist * delta)
	elif front.dot(Vector3.UP) > 0.0:
		_spin_trunk(_roll_axis() * ROLL_SPEED * clampf(remaining / ROLL_SLOW_ANGLE, 0.0, 1.0))
	if _arrange == Arrange.ALIGN:
		if _is_lined_up() or _arrange_time >= ALIGN_SECONDS:
			# Ya dado vuelta, enderezarlo lo ladea un poco (0,85 → 0,82): sin margen volvía a girarlo
			# y el agarre de las manos saltaba (JUG-079, ART6-03).
			if _is_supine() or (_rolled and front.dot(Vector3.UP) >= ROLL_KEEP_DOT):
				_finish_arranging()
			else:
				_start_roll()
			return
		_swing_lined_up(hips_goal, delta)
		return
	# Gira sobre sí mismo, con la cadera y el pecho cerca de su sitio: sin esto, rodaba hasta las
	# rodillas del rescatista y quedaba debajo de él.
	_hold_lined_up(hips_goal, delta, ROLL_SLACK)
	if _arrange == Arrange.ROLL and (front.dot(Vector3.UP) >= ROLL_DONE_DOT or _arrange_time >= ROLL_SECONDS):
		# Si al girar se corrió de su sitio, lo vuelve a enderezar (ya boca arriba).
		if _is_lined_up() or not _is_supine():
			_finish_arranging()
		else:
			_arrange = Arrange.ALIGN
			_arrange_time = 0.0


## JUG-051: tira de la cadera hacia `hips_goal` y del pecho hacia el frente del soldado, en el
## plano, solo lo que se alejan más de `slack` (m). Los dos tiran de todo el cuerpo (`pull`):
## cada uno, la mitad.
func _hold_lined_up(hips_goal: Vector3, delta: float, slack: float) -> void:
	var chest := _ragdoll.chest
	var hips := _ragdoll.hips
	var length := GroundMath.flat_distance(chest.global_position, hips.global_position)
	var chest_goal := hips_goal + _soldier.get_facing() * length
	for pair in [[hips, hips_goal], [chest, chest_goal]]:
		var body: PhysicalBone3D = pair[0]
		var offset := GroundMath.flat(pair[1] - body.global_position)
		if offset.length() <= slack:
			continue
		var goal := body.global_position + offset - offset.normalized() * slack
		_ragdoll.pull(body, goal, Vector3(0, body.linear_velocity.y, 0), ALIGN_STIFFNESS * 0.5, ALIGN_DAMPING * 0.5, delta)


## JUG-051: enderezándolo: la cadera hacia `hips_goal` y el pecho gira alrededor de ella hacia el
## frente del soldado, tirando de él hacia un punto ALIGN_LEAD por delante (tirar del pecho en
## línea recta no daba la vuelta a un cuerpo con la cabeza al revés), por el lado contrario al
## rescatista si hay que darle media vuelta.
func _swing_lined_up(hips_goal: Vector3, delta: float) -> void:
	var chest := _ragdoll.chest
	var hips := _ragdoll.hips
	var axis := _spine_axis()
	var wanted := _soldier.get_facing()
	var angle := axis.signed_angle_to(wanted, Vector3.UP)
	if absf(angle) > deg_to_rad(150.0) and axis.rotated(Vector3.UP, angle * 0.5).dot(_arrange_toward) > 0.0:
		angle -= signf(angle) * TAU
	var turned := axis.rotated(Vector3.UP, clampf(angle, -ALIGN_LEAD, ALIGN_LEAD))
	var length := GroundMath.flat_distance(chest.global_position, hips.global_position)
	var chest_goal := Vector3(hips.global_position.x, chest.global_position.y, hips.global_position.z) + turned * length
	_ragdoll.pull(hips, hips_goal, Vector3(0, hips.linear_velocity.y, 0), ALIGN_STIFFNESS * 0.5, ALIGN_DAMPING * 0.5, delta)
	_ragdoll.pull(chest, chest_goal, Vector3(0, chest.linear_velocity.y, 0), ALIGN_STIFFNESS * 0.5, ALIGN_DAMPING * 0.5, delta)


## JUG-051: el eje largo del cuerpo físico (de la cadera al pecho), en el plano.
func _spine_axis() -> Vector3:
	return GroundMath.flat(_ragdoll.chest.global_position - _ragdoll.hips.global_position).normalized()


## JUG-051: boca arriba (el frente del pecho hacia arriba, ROLL_DONE_DOT).
func _is_supine() -> bool:
	return _ragdoll.chest != null and _ragdoll_front(_ragdoll.chest).dot(Vector3.UP) >= ROLL_DONE_DOT


## JUG-051: en su sitio: la cadera cerca del nodo y el cuerpo a lo largo del frente del soldado.
func _is_lined_up() -> bool:
	var chest := _ragdoll.chest
	var hips := _ragdoll.hips
	if chest == null or hips == null:
		return false
	var axis := GroundMath.flat(chest.global_position - hips.global_position).normalized()
	return GroundMath.flat_distance(hips.global_position, global_position) <= ARRANGED_HIPS_GAP \
		and axis.dot(_soldier.get_facing()) >= ARRANGED_AXIS_DOT


## JUG-051: lleva el giro del tronco hacia `spin` (rad/s) con un par de impulsos opuestos en
## cada cuerpo (escribir `angular_velocity` no movía el cuerpo): el giro que falta, por la inercia
## aproximada del tronco con los miembros que arrastra.
func _spin_trunk(spin: Vector3, assist: float = 0.0) -> void:
	var bodies := _ragdoll_bodies(ROLL_BONES)
	for body in bodies:
		var turn := (spin - body.angular_velocity) * ROLL_GRIP * body.mass * ROLL_INERTIA
		if assist > 0.0 and spin.length() > 0.0:
			turn += spin.normalized() * assist / bodies.size()
		if turn.length() < 0.0001:
			continue
		var lever := turn.cross(Vector3.UP if absf(turn.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
		var push := turn.cross(lever) / (2.0 * ROLL_LEVER)
		body.apply_impulse(push, lever * ROLL_LEVER)
		body.apply_impulse(-push, -lever * ROLL_LEVER)


## JUG-051: acomodado (o sin más tiempo): la pose tendida entra, corta si quedó bien.
func _finish_arranging() -> void:
	_arrange = Arrange.SETTLE
	_arrange_rate = 1.0 / (SETTLE_SECONDS if _is_arranged() else ARRANGE_SECONDS)


## JUG-051: el eje del giro en bloque: lleva el frente del pecho hacia arriba por el camino corto;
## boca abajo (sin camino corto claro), dándole primero la espalda al rescatista.
func _roll_axis() -> Vector3:
	# Dándolo vuelta, sobre el eje largo del cuerpo en el sentido elegido al empezar (el eje desde
	# la dirección al rescatista lo hacía volcar de punta y no giraba).
	if _arrange == Arrange.ROLL:
		return _spine_axis() * _roll_sign
	# Ya boca arriba, lo sostiene por el camino corto.
	var front := _ragdoll_front(_ragdoll.chest)
	var axis := front.cross(Vector3.UP)
	return axis.normalized() if axis.length() > 0.01 else Vector3.ZERO


## JUG-051: el frente (+Z del modelo) y el costado (+X) de un cuerpo físico, en el mundo.
func _ragdoll_front(body: PhysicalBone3D) -> Vector3:
	return (body.global_basis * (body.body_offset.basis.inverse() * Vector3.BACK)).normalized()


func _ragdoll_side(body: PhysicalBone3D) -> Vector3:
	return (body.global_basis * (body.body_offset.basis.inverse() * Vector3.RIGHT)).normalized()


func _ragdoll_bodies(bones: Array[String]) -> Array[PhysicalBone3D]:
	var found: Array[PhysicalBone3D] = []
	for child in _ragdoll.simulator.get_children():
		var body := child as PhysicalBone3D
		if body != null and String(body.bone_name) in bones:
			found.append(body)
	return found


## JUG-051: el compañero que le hace la RCP, o null.
func _cpr_rescuer() -> Soldier:
	if _soldier.get_parent() == null:
		return null
	for node in _soldier.get_parent().get_children():
		var other := node as Soldier
		if other != null and other != _soldier and other.care_victim_id == _soldier.entity_id \
				and other.care_activity == Soldier.CareActivity.CPR:
			return other
	return null


## JUG-050: el tendido está siendo acomodado para la RCP (el rescatista lo mueve con las manos).
func is_arranging() -> bool:
	return _ragdoll != null and _arrange != Arrange.NONE


## JUG-051: hay que acomodarlo antes de las compresiones (tiene ragdoll o se le está acomodando).
func needs_arranging() -> bool:
	return is_arranging() or (_ragdoll != null and _lying and not _dead)


## JUG-051: el rescatista ya está de rodillas con las manos libres (con `treat`; colgándose el
## fusil, todavía no): el acomodo empieza entonces.
func _rescuer_ready() -> bool:
	var rescuer := _cpr_rescuer()
	return rescuer != null and rescuer.visual() != null \
		and rescuer.visual().active_animation() == CARE_ANIMATIONS[Soldier.CareActivity.TREAT]


## JUG-051: en qué paso del acomodo está ("" sin acomodo; pruebas y capturas).
func arrange_step() -> String:
	return "" if not is_arranging() else String(Arrange.keys()[_arrange]).to_lower()


## JUG-051: dónde van las manos del rescatista que lo acomoda: [izquierda, derecha]. Dándolo
## vuelta, el hombro y la cadera del lado que sube; después, sobre el pecho y la cadera. La mano
## del lado de la cabeza (según `rescuer_right`, la derecha del rescatista), al hombro. Vacío sin
## acomodo.
func arrange_grips(rescuer_right: Vector3) -> Array[Vector3]:
	if not is_arranging() or _ragdoll.chest == null or _ragdoll.hips == null:
		return []
	var chest := _ragdoll.chest
	var hips := _ragdoll.hips
	var shoulder: Vector3
	var hip: Vector3
	# Dándolo vuelta, del lado que sube; ya pasado de costado, lo acompaña hasta el suelo por arriba.
	if _arrange == Arrange.ROLL and _ragdoll_front(chest).dot(Vector3.UP) < ROLL_LOWER_DOT:
		shoulder = chest.global_position + _ragdoll_side(chest) * _arrange_side * GRIP_SHOULDER_SIDE
		hip = hips.global_position + _ragdoll_side(hips) * _arrange_side * GRIP_HIP_SIDE
	else:
		shoulder = chest.global_position + _ragdoll_front(chest) * GRIP_ABOVE
		hip = hips.global_position + _ragdoll_front(hips) * GRIP_ABOVE
	if (chest.global_position - hips.global_position).dot(rescuer_right) > 0.0:
		return [hip, shoulder]
	return [shoulder, hip]


## JUG-050: dónde van las manos en la RCP: la mitad inferior del esternón, sobre la superficie del
## pecho, en la pose tendida (sin ragdoll; con él, su pecho físico). INF sin modelo.
func cpr_point() -> Vector3:
	var body := ragdoll()
	if body != null and body.chest != null:
		var chest_body := body.chest
		var up := chest_body.global_basis * (chest_body.body_offset.basis.inverse() * Vector3.BACK)
		return chest_body.global_position + up.normalized() * CHEST_SURFACE
	var chest := _skeleton.find_bone(CHEST_BONE) if _skeleton != null else -1
	var neck := _skeleton.find_bone("Neck") if _skeleton != null else -1
	if chest < 0 or neck < 0:
		return Vector3.INF
	var pose := _skeleton.get_bone_global_pose(chest)
	var a := _skeleton.global_transform * pose.origin
	var b := _skeleton.global_transform * _skeleton.get_bone_global_pose(neck).origin
	# El frente del modelo es +Z en reposo: girado como el hueso del pecho.
	var front := _skeleton.global_basis * (pose.basis * _skeleton.get_bone_global_rest(chest).basis.inverse() * Vector3.BACK)
	return a.lerp(b, STERNUM_ALONG) + front.normalized() * CHEST_SURFACE


## JUG-050: IK de brazos y piernas, después de los demás modificadores; apagado salvo en la RCP.
func _setup_cpr_reach() -> void:
	var chains: Array[Array] = CPR_ARMS + CPR_LEGS
	for chain in chains:
		for bone in chain:
			if _skeleton.find_bone(bone) < 0:
				return
	if not _player.has_animation(CARE_ANIMATIONS[Soldier.CareActivity.CPR]):
		return
	# Los modificadores se crean la primera vez que hacen falta (apagados también cuestan).
	_player.play(CARE_ANIMATIONS[Soldier.CareActivity.CPR], 0.0)
	_player.seek(0.0, true)
	_cpr_hands_local = _model.global_transform.affine_inverse() * _hands_midpoint()


## JUG-050: el que reanima, la primera vez que hace `cpr`: inclinación y IK de brazos y piernas.
func _create_cpr_reach() -> void:
	_cpr_lean = CprLean.new()
	_cpr_lean.name = "CprLean"
	_add_modifier(_cpr_lean)
	_cpr_lean.configure(_skeleton)
	_cpr_lean.influence = 0.0
	_cpr_lean.active = false
	var chains: Array[Array] = CPR_ARMS + CPR_LEGS
	_cpr_ik = _add_two_bone_ik("CprReach", chains, _cpr_targets, _cpr_poles)


## JUG-050: un modificador más del esqueleto, antes del ragdoll si lo hay (el ragdoll manda).
func _add_modifier(modifier: SkeletonModifier3D) -> void:
	_skeleton.add_child(modifier)
	for child in _skeleton.get_children():
		if child is PhysicalBoneSimulator3D:
			_skeleton.move_child(modifier, child.get_index())
			return


## JUG-062 (D246): el brazo izquierdo sale hacia `Soldier.throw_hand` en CornerThrow.REACH_SECONDS
## y vuelve en RETURN_SECONDS; el resto del cuerpo sigue su animación (detrás de la pared).
func _update_throw_arm(delta: float) -> void:
	var goal := _soldier.throw_hand
	if _throw_ik == null:
		if not goal.is_finite() or _lying or _dead:
			return
		_throw_ik = _add_two_bone_ik("ThrowReach", THROW_ARM, _throw_targets, _throw_poles)
	var seconds := CornerThrow.REACH_SECONDS if goal.is_finite() else CornerThrow.RETURN_SECONDS
	_throw_ik.influence = move_toward(_throw_ik.influence, 1.0 if goal.is_finite() and not (_lying or _dead) else 0.0,
		delta / seconds)
	_throw_ik.active = _throw_ik.influence > 0.0
	if not _throw_ik.active:
		return
	if goal.is_finite():
		_throw_goal = goal
	_throw_targets[0].global_position = _throw_goal
	var shoulder := _bone_world(THROW_ARM[0][0])
	_throw_poles[0].global_position = (shoulder + _throw_goal) * 0.5 + Vector3.DOWN * THROW_ELBOW_DROP


## JUG-067: recogiendo el fusil tumbado, la mano del lado donde está (la derecha a la empuñadura,
## la izquierda al guardamanos) va a él, lo más cerca que llegue, hasta tomarlo; después vuelve a
## la animación con él. Solo presentación (D112).
func _update_pickup_arm(delta: float) -> void:
	var reaching := _active == PRONE_PICKUP_ANIMATION and _player.current_animation == PRONE_PICKUP_ANIMATION \
		and _prop != null and not (_lying or _dead)
	if _pickup_grips.is_empty() and _prop != null and _prop.is_held() and not (_lying or _getting_up or _dead) \
			and _active in IDLE_ANIMATIONS[Carry.LOW]:
		var mount := _weapon_mount.global_transform.orthonormalized().affine_inverse()
		for chain in PICKUP_ARMS:
			_pickup_grips.append(mount * _bone_world(chain[2]))
	if _pickup_iks.is_empty():
		if not reaching or _pickup_grips.is_empty():
			return
		for i in PICKUP_ARMS.size():
			var chains: Array[Array] = [PICKUP_ARMS[i]]
			_pickup_iks.append(_add_two_bone_ik("PickupReach%d" % i, chains, _pickup_targets, _pickup_poles))
	if reaching and _prop.is_loose() and _pickup_side < 0:
		# El lado: el del fusil respecto al cuerpo.
		var side := (_prop.global_position - _soldier.global_position).dot(_soldier.global_basis.x)
		_pickup_side = 0 if side >= 0.0 else 1
	if not reaching:
		_pickup_side = -1
	var any := false
	for i in _pickup_iks.size():
		var ik := _pickup_iks[i]
		if i == _pickup_side and reaching and _prop.is_loose():
			ik.influence = smoothstep(0.0, 1.0, clampf(_player.current_animation_position / PRONE_PICKUP_GRAB_SECONDS, 0.0, 1.0))
		else:
			ik.influence = move_toward(ik.influence, 0.0, delta / PRONE_PICKUP_RETURN_SECONDS)
		ik.active = ik.influence > 0.0
		any = any or ik.active
		if ik.active and _prop.is_loose():
			var shoulder := _bone_world(PICKUP_ARMS[i][0])
			var grip := _prop.global_transform.orthonormalized() * _pickup_grips[i]
			var target := shoulder + (grip - shoulder).limit_length(PRONE_PICKUP_ARM_REACH)
			_pickup_targets[i].global_position = target
			var outward := GroundMath.flat(target - _soldier.global_position)
			outward = outward.normalized() if outward.length() > 0.01 else _soldier.global_basis.x
			_pickup_poles[i].global_position = (shoulder + target) * 0.5 + outward * PRONE_PICKUP_ELBOW_OUT \
				+ Vector3.UP * PRONE_PICKUP_ELBOW_UP
	if not any and not reaching:
		_pickup_side = -1


## JUG-067: la mano que va al fusil tumbado (pruebas): la mayor influencia de las dos, 0 si ninguna.
func pickup_arm_influence() -> float:
	var most := 0.0
	for ik in _pickup_iks:
		if ik.active:
			most = maxf(most, ik.influence)
	return most


## JUG-062: el brazo del lanzamiento por el canto (pruebas): su influencia, 0 si no hay.
func throw_arm_influence() -> float:
	return _throw_ik.influence if _throw_ik != null and _throw_ik.active else 0.0


## JUG-050: un TwoBoneIK3D apagado, con un objetivo y un polo (Node3D sueltos) por cadena.
func _add_two_bone_ik(ik_name: String, chains: Array[Array], targets: Array[Node3D], poles: Array[Node3D]) -> TwoBoneIK3D:
	var ik := TwoBoneIK3D.new()
	ik.name = ik_name
	_add_modifier(ik)
	ik.set_setting_count(chains.size())
	for i in chains.size():
		var target := Node3D.new()
		target.name = "%sTarget%d" % [ik_name, i]
		target.top_level = true
		add_child(target)
		var pole := Node3D.new()
		pole.name = "%sPole%d" % [ik_name, i]
		pole.top_level = true
		add_child(pole)
		targets.append(target)
		poles.append(pole)
		ik.set_root_bone_name(i, chains[i][0])
		ik.set_middle_bone_name(i, chains[i][1])
		ik.set_end_bone_name(i, chains[i][2])
		ik.set_target_node(i, ik.get_path_to(target))
		ik.set_pole_node(i, ik.get_path_to(pole))
	ik.influence = 0.0
	ik.active = false
	return ik


## JUG-050: tendido para la RCP (acomodándolo o ya acomodado), las manos en el suelo junto a la
## cadera y los codos hacia afuera: la pose tendida las lleva levantadas sobre el pecho.
func _update_resting_arms(delta: float) -> void:
	if not _cpr_hands_local.is_finite():
		return
	var resting := _lying and (_cpr_posed or _arrange_rate > 0.0)
	if _resting_arms == null:
		if not resting:
			return
		_resting_arms = _add_two_bone_ik("CprRestingArms", CPR_ARMS, _resting_targets, _resting_poles)
	_resting_arms.influence = move_toward(_resting_arms.influence, 1.0 if resting else 0.0, delta / VARIATION_FADE_SECONDS)
	_resting_arms.active = _resting_arms.influence > 0.0
	if not _resting_arms.active:
		return
	var hips := _animation_hips_point()
	var up := _tilt.global_basis.y.normalized()
	var shoulders := (_bone_world(CPR_ARMS[0][0]) + _bone_world(CPR_ARMS[1][0])) * 0.5
	for i in CPR_ARMS.size():
		var shoulder := _bone_world(CPR_ARMS[i][0])
		var side := (shoulder - shoulders - up * (shoulder - shoulders).dot(up)).normalized()
		var target := global_position + GroundMath.flat(hips - global_position) + side * RESTING_HAND_SIDE \
			+ up * RESTING_HAND_HEIGHT
		_resting_targets[i].global_position = target
		_resting_poles[i].global_position = shoulder.lerp(target, 0.5) + side * ELBOW_POLE_SIDE


## JUG-050: con `cpr` y el herido ya acomodado, levanta la cadera sobre las rodillas, se inclina
## con los hombros sobre su esternón (CprLean) y las manos van a él: cada muñeca se mueve lo que separa el centro de las manos del
## primer cuadro de ese punto, así la compresión de la animación sigue; los codos, hacia afuera.
func _update_cpr_reach(delta: float) -> void:
	if not _cpr_hands_local.is_finite():
		return
	var cpr_clip := _active == CARE_ANIMATIONS[Soldier.CareActivity.CPR]
	var caring := _soldier.care_activity == Soldier.CareActivity.CPR and not (_lying or _dead) \
		and (cpr_clip or _active == CARE_ANIMATIONS[Soldier.CareActivity.TREAT])
	if _cpr_ik == null and not caring:
		return
	var victim := _care_victim_visual() if caring else null
	# JUG-051 (D235): mientras lo acomoda, las manos van a donde lo agarra (hombro y cadera).
	var facing := _soldier.get_facing()
	var right := facing.cross(Vector3.UP).normalized()
	var grips: Array[Vector3] = []
	if victim != null:
		grips = victim.arrange_grips(right)
	if _cpr_ik == null:
		if grips.is_empty() and not cpr_clip:
			return
		_create_cpr_reach()
	var goal := Vector3.INF
	if not grips.is_empty():
		goal = (grips[0] + grips[1]) * 0.5
	elif victim != null and cpr_clip and not victim.needs_arranging():
		goal = victim.cpr_point()
	var was_reaching := _cpr_ik.active
	_cpr_ik.influence = move_toward(_cpr_ik.influence, 1.0 if goal.is_finite() else 0.0, delta / CPR_REACH_SECONDS)
	_cpr_ik.active = _cpr_ik.influence > 0.0
	_cpr_lean.influence = _cpr_ik.influence
	_cpr_lean.active = _cpr_ik.active
	if goal.is_finite():
		_cpr_side_shift = clampf((goal - global_position).dot(right), -CPR_MAX_SIDE_SHIFT, CPR_MAX_SIDE_SHIFT)
	# JUG-051: acomodándolo, sin adelantarse (el herido rueda hacia él); entra y sale despacio.
	_cpr_forward = move_toward(_cpr_forward, 0.0 if not grips.is_empty() else CPR_FORWARD_SHIFT, CPR_SHIFT_SPEED * delta)
	# Solo mientras dura (y una vez al terminar, para devolverlo al nodo); tendido, el modelo lo
	# mueve `_center_hips`.
	if _cpr_ik.active and not (_lying or _getting_up):
		_model.position = _tilt.global_basis.inverse() * (facing * _cpr_forward + right * _cpr_side_shift) * _cpr_ik.influence
		_cpr_shifted = true
	elif _cpr_shifted:
		_cpr_shifted = false
		if not (_lying or _getting_up):
			_model.position = Vector3.ZERO
	if not _cpr_ik.active or not goal.is_finite():
		return
	var wrists := goal + Vector3.UP * WRISTS_ABOVE_CHEST
	var hand_targets: Array[Vector3] = []
	for grip in grips:
		hand_targets.append(grip + Vector3.UP * WRISTS_ABOVE_CHEST)
	_cpr_lean.aim_over(wrists, facing, CprLean.RISE if grips.is_empty() else 0.0, hand_targets)
	var offset := wrists - _model.global_transform * _cpr_hands_local
	var shoulders := (_bone_world(CPR_ARMS[0][0]) + _bone_world(CPR_ARMS[1][0])) * 0.5
	for i in CPR_ARMS.size():
		var shoulder := _bone_world(CPR_ARMS[i][0])
		var target: Vector3 = grips[i] + Vector3.UP * WRISTS_ABOVE_CHEST if not grips.is_empty() \
			else _bone_world(CPR_ARMS[i][2]) + offset
		# JUG-051: cuando cambia dónde agarra (al empezar a darlo vuelta, al pasar de costado, al
		# pasar a las compresiones), la mano va hasta allí; antes saltaba de golpe hasta 0,2 m.
		if was_reaching:
			target = _cpr_targets[i].global_position.move_toward(target, HAND_MOVE_SPEED * delta)
		_cpr_targets[i].global_position = target
		var side := GroundMath.flat(shoulder - shoulders).normalized()
		_cpr_poles[i].global_position = shoulder.lerp(target, 0.5) + side * ELBOW_POLE_SIDE - facing * ELBOW_POLE_BACK
	for i in CPR_LEGS.size():
		var leg := CPR_ARMS.size() + i
		_cpr_targets[leg].global_position = _bone_world(CPR_LEGS[i][2])
		_cpr_poles[leg].global_position = _bone_world(CPR_LEGS[i][1]) + facing * KNEE_POLE_FORWARD


## Un hueso en el mundo, en la pose animada (sin los modificadores).
func _bone_world(bone: String) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


## Un hueso en el mundo (pruebas; JUG-065: lo que pasa por encima de un obstáculo).
func bone_world(bone: String) -> Vector3:
	return _bone_world(bone)


func _hands_midpoint() -> Vector3:
	return (_bone_world("Hand.L") + _bone_world("Hand.R")) * 0.5


## JUG-050: el IK de los brazos de la RCP (pruebas).
func cpr_reach() -> TwoBoneIK3D:
	return _cpr_ik


## JUG-050: la inclinación sobre el herido en la RCP (pruebas).
func cpr_lean() -> CprLean:
	return _cpr_lean


## Presentación del herido que atiende este soldado, o null.
func _care_victim_visual() -> SoldierVisual:
	if _soldier.care_victim_id.is_empty() or _soldier.get_parent() == null:
		return null
	for node in _soldier.get_parent().get_children():
		var other := node as Soldier
		if other != null and other != _soldier and other.entity_id == _soldier.care_victim_id:
			return other.visual()
	return null


## De pie tras el tratamiento y sin el fusil en la mano (D112), según `Soldier.recovery`:
## espera con las manos vacías, camina hasta el fusil y lo recoge. La mano toma el fusil
## donde está; hasta entonces no se mueve. True mientras esto decide la animación.
func _update_recovery() -> bool:
	var phase := _soldier.recovery.phase
	if phase == SoldierRecovery.Phase.PICKING_UP and not _picking_up and _prop != null and _prop.is_loose():
		_picking_up = true
		_play(PICKUP_ANIMATION, 0.15)
	if _picking_up:
		if _prop != null and _prop.is_loose() and _player.current_animation_position >= PICKUP_GRAB_SECONDS:
			_prop.grab(_weapon_mount, PICKUP_LIFT_SECONDS)
		if _player.is_playing() and _player.current_animation == PICKUP_ANIMATION:
			return true
		_picking_up = false
		_active = ""
		if _prop != null and _prop.is_loose():
			_prop.grab(_weapon_mount, 0.2)
		return false
	match phase:
		SoldierRecovery.Phase.GETTING_UP:
			_play(IDLE_EMPTY_ANIMATION, 0.2)
			return true
		SoldierRecovery.Phase.FETCHING:
			# D118: girando o colocándose, pasos en el sitio; caminando, pasos de verdad.
			_play(TURN_STEP_EMPTY_ANIMATION if _soldier.recovery.stepping else WALK_EMPTY_ANIMATION, 0.2)
			return true
	return false


func is_picking_up() -> bool:
	return _picking_up


## D114: se cuelga el fusil a la espalda en cuanto Soldier lo lleva ahí (antes de las
## animaciones de atención, que lo tienen a la espalda) y se lo descuelga, con la misma
## animación al revés, cuando deja de llevarlo. True mientras una de las dos se ve.
func _update_sling() -> bool:
	# CasualtyCare escribe la actividad después de que Soldier la lea: con ella ya basta.
	var slung := _soldier.weapon_slung or Soldier.SLUNG_ACTIVITIES.has(_soldier.care_activity)
	if slung and not _shown_slung:
		if _active != SLING_ANIMATION:
			_play(SLING_ANIMATION, 0.15)
		if _player.is_playing() and _player.current_animation == SLING_ANIMATION:
			return true
		_shown_slung = true
		_active = ""
		return false
	# A medio colgarlo, la misma animación vuelve atrás desde donde va.
	if not slung and (_shown_slung or _active == SLING_ANIMATION):
		_shown_slung = true
		if _active != UNSLING_ACTIVE:
			_active = UNSLING_ACTIVE
			_player.play_backwards(SLING_ANIMATION, 0.2)
		if _player.is_playing() and _player.current_animation == SLING_ANIMATION:
			return true
		_shown_slung = false
		_active = ""
	return false


## El fusil se ve a la espalda (D114).
func is_sling_shown() -> bool:
	return _shown_slung


## Dónde debe pararse el soldado, y hacia dónde mirar, para que su mano llegue al fusil tal
## como quedó en el suelo (D112): `{position, yaw}`, o vacío si no está suelto en el suelo.
func pickup_stance() -> Dictionary:
	if _prop == null or not _prop.is_loose():
		return {}
	var on_ground := _flat(_prop.global_transform)
	var stance := on_ground * _flat(_pickup_rifle_local).affine_inverse()
	return {"position": stance.origin, "yaw": stance.basis.get_euler().y}


## Giro horizontal (hacia donde apunta el cañón) y posición en el plano del suelo.
static func _flat(transform: Transform3D) -> Transform3D:
	var barrel := GroundMath.flat(transform.basis.z)
	var yaw := atan2(barrel.x, barrel.z) if barrel.length() > 0.01 else 0.0
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(transform.origin.x, 0.0, transform.origin.z))


## Boca del fusil si lo tiene en la mano; si no, INF.
func muzzle_point() -> Vector3:
	return _prop.muzzle_point() if _prop != null and _prop.is_held() else Vector3.INF


func weapon_prop() -> WeaponProp:
	return _prop


## Suelta el fusil con física; un poco de giro según su ID para que no caigan todos igual.
func _drop_weapon(linear: Vector3) -> void:
	if _prop == null or _prop.is_loose():
		return
	# JUG-019: el fusil sale de la pose al día aunque tocara esperar turno (SoldierRecovery lee
	# dónde cae, D112).
	if _player != null and _animation_delta > 0.0:
		_advance_animation()
	var spin := float(_soldier.entity_id.hash() % 7 - 3)
	_prop.drop(linear, _soldier.global_basis.z * spin + Vector3.UP * 0.5 * spin)


## Al agarrarlo o arrastrarlo, el rescatista lleva el fusil del herido. Sin nadie que lo
## agarre o arrastre, el fusil queda en el suelo a su lado.
func _update_carried_weapon() -> void:
	if _prop == null:
		return
	var carrier := _carrier_visual()
	if carrier != null:
		if not _prop.is_carried():
			_prop.carry(carrier.carry_transform)
	elif _prop.is_carried():
		_prop.set_down(global_position + _soldier.global_basis.x * SET_DOWN_SIDE, _soldier.get_facing())


## Presentación del compañero que agarra o arrastra a este soldado, o null.
func _carrier_visual() -> SoldierVisual:
	if _dead or not _lying or _soldier.get_parent() == null:
		return null
	for node in _soldier.get_parent().get_children():
		var other := node as Soldier
		if other == null or other == _soldier or other.care_victim_id != _soldier.entity_id:
			continue
		# D114: el fusil del herido va a su espalda cuando ya tiene el propio colgado.
		if (other.care_activity == Soldier.CareActivity.GRIP or other.care_activity == Soldier.CareActivity.DRAG) \
				and other.visual() != null and other.visual().is_sling_shown():
			return other.visual()
	return null


## Para quien arrastra: el fusil del herido, paralelo al suyo y por fuera en la espalda.
func carry_transform() -> Transform3D:
	if _weapon_mount == null or _chest_bone < 0:
		return global_transform
	var own := _weapon_mount.global_transform.orthonormalized()
	var chest := (_skeleton.global_transform * _skeleton.get_bone_global_pose(_chest_bone)).basis.orthonormalized()
	# El frente del modelo es +Z: la espalda, -Z.
	own.origin += chest * Vector3.FORWARD * CARRY_BACK_OFFSET
	return own


## Mide la velocidad del nodo (D118) y, tendido, la normal del suelo bajo él; las consultas
## al espacio físico, en el paso físico.
func _physics_process(delta: float) -> void:
	if _soldier == null:
		return
	_measure_speed(delta)
	_body_lean.measure(_measured_velocity, delta)
	if not (_lying or _getting_up):
		if not _was_offscreen and _ragdoll == null:
			_foot_plant.sense()
		if _soldier.is_capable() and _prone_weight() > 0.0:
			_ground_normal = _clamped_normal(_prone_ground_normal())
		return
	if _ragdoll != null and _lying and not _dead and _ragdoll.is_running():
		if _arrange != Arrange.NONE:
			_arrange_ragdoll(delta)
		else:
			_hold_ragdoll(delta)
	var hit := _ground_hit(global_position)
	_ground_normal = _clamped_normal(hit["normal"] if not hit.is_empty() else Vector3.UP)


## JUG-048: arrastrado, el pecho hacia las manos del que arrastra; si no, la cadera hacia el nodo
## (solo en el plano y a más de HIPS_TETHER): la posición lógica es la del nodo.
func _hold_ragdoll(delta: float) -> void:
	var dragger := _dragger()
	if dragger != null:
		var target := dragger.visual().hands_point() if dragger.visual() != null else Vector3.INF
		if not target.is_finite():
			target = global_position + GroundMath.flat(dragger.global_position - global_position).normalized() \
				* DragRelation.HANDLE_OFFSET + Vector3.UP * DragRelation.HANDLE_HEIGHT
		# JUG-051: la velocidad, la del nodo del que arrastra: sus manos, con el LOD de animación
		# (D194), avanzan un cuadro sí y otro no, y derivarlas daba tirones a 30 por segundo.
		var velocity := dragger.visual().measured_velocity() if dragger.visual() != null else Vector3.ZERO
		# El agarre se acerca a las manos a DRAG_CATCH_UP_SPEED más que el que arrastra: al
		# empezar, el pecho salía disparado hacia ellas (hasta 4,4 m/s).
		var from := _last_drag_target if _last_drag_target.is_finite() else _drag_held_point()
		target = from.move_toward(target, (velocity.length() + DRAG_CATCH_UP_SPEED) * delta)
		_last_drag_target = target
		if not _soldier.dragged_by_legs:
			_ragdoll.pull(_ragdoll.chest, target, velocity, DRAG_STIFFNESS, DRAG_DAMPING, delta)
			return
		# JUG-052: por las piernas. El peso lo lleva la cadera, LEGS_HANDLE_OFFSET por detrás de las
		# manos, y cada pantorrilla va hacia su mano (los tobillos en las manos) con LEGS_DRAG_SHIN_SHARE
		# del tirón: con todo el tirón, la pantorrilla (4,5 kg) se pasaba en cada paso y los pies
		# vibraban a 4 m/s.
		var back := GroundMath.flat(_ragdoll.hips.global_position - target).normalized()
		var side := back.cross(Vector3.UP)
		var hips_target := Vector3(target.x, _ragdoll.hips.global_position.y, target.z) + back * DragRelation.LEGS_HANDLE_OFFSET
		_ragdoll.pull(_ragdoll.hips, hips_target, velocity, DRAG_STIFFNESS, DRAG_DAMPING, delta)
		var shins := _ragdoll_bodies(LEGS_DRAG_BONES)
		for i in shins.size():
			var shin_target := target + back * LEGS_DRAG_SHIN_BACK + side * LEGS_DRAG_SIDE * (1.0 if i == 0 else -1.0)
			_ragdoll.pull(shins[i], shin_target, velocity, DRAG_STIFFNESS * LEGS_DRAG_SHIN_SHARE,
				DRAG_DAMPING * LEGS_DRAG_SHIN_SHARE, delta)
		return
	_last_drag_target = Vector3.INF
	var chest := _ragdoll.chest
	if chest != null and _topple != Vector3.ZERO and chest.linear_velocity.length() < SITTING_SPEED \
			and (chest.global_position.y - global_position.y > SITTING_CHEST_HEIGHT
				or _ragdoll.hips.global_position.y - global_position.y > KNEELING_HIPS_HEIGHT):
		chest.apply_central_impulse(_topple * chest.mass)
	var hips := _ragdoll.hips
	var offset := GroundMath.flat(global_position - hips.global_position)
	if offset.length() <= HIPS_TETHER:
		return
	var target := hips.global_position + offset - offset.normalized() * HIPS_TETHER
	_ragdoll.pull(hips, target, Vector3(0, hips.linear_velocity.y, 0), HIPS_STIFFNESS, HIPS_DAMPING, delta)


## JUG-052: de dónde lo agarran al empezar el arrastre: el pecho, o por las piernas los tobillos
## (el agarre parte de ahí hacia las manos; desde el pecho, las piernas salían disparadas).
func _drag_held_point() -> Vector3:
	if _soldier.dragged_by_legs:
		var shins := _ragdoll_bodies(LEGS_DRAG_BONES)
		if shins.size() == 2:
			var middle := shins[0].global_position.lerp(shins[1].global_position, 0.5)
			return middle - GroundMath.flat(_ragdoll.hips.global_position - middle).normalized() * LEGS_DRAG_SHIN_BACK
	return _ragdoll.chest.global_position


## JUG-048: el compañero que arrastra a este soldado, o null.
func _dragger() -> Soldier:
	if _soldier.care_activity != Soldier.CareActivity.DRAGGED or _soldier.get_parent() == null:
		return null
	for node in _soldier.get_parent().get_children():
		var other := node as Soldier
		if other != null and other != _soldier and other.care_victim_id == _soldier.entity_id \
				and other.care_activity == Soldier.CareActivity.DRAG:
			return other
	return null


## JUG-048: entre las dos manos, tal como se ven (donde agarra al que arrastra); INF sin modelo.
func hands_point() -> Vector3:
	if _skeleton == null:
		return Vector3.INF
	var left := _skeleton.find_bone("Hand.L")
	var right := _skeleton.find_bone("Hand.R")
	if left < 0 or right < 0:
		return Vector3.INF
	var a := _skeleton.global_transform * _skeleton.get_bone_global_pose(left).origin
	var b := _skeleton.global_transform * _skeleton.get_bone_global_pose(right).origin
	return a.lerp(b, 0.5)


func _clamped_normal(normal: Vector3) -> Vector3:
	return normal if normal.angle_to(Vector3.UP) <= deg_to_rad(MAX_TILT_DEGREES) else Vector3.UP


func _ground_hit(at: Vector3) -> Dictionary:
	var from := at + Vector3.UP * GROUND_PROBE_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (GROUND_PROBE_HEIGHT + GROUND_PROBE_DEPTH),
		WORLD_LAYER_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query)


## JUG-029: el plano del suelo bajo el cuerpo tendido (cuatro sondas); con alguna sin suelo, la
## normal del punto central.
func _prone_ground_normal() -> Vector3:
	var forward := _soldier.get_facing()
	var side := forward.cross(Vector3.UP).normalized()
	var points: Array[Vector3] = []
	for offset: Vector3 in [forward * PRONE_PROBE_LENGTH, -forward * PRONE_PROBE_LENGTH,
			side * PRONE_PROBE_WIDTH, -side * PRONE_PROBE_WIDTH]:
		var hit := _ground_hit(global_position + offset)
		if hit.is_empty():
			var center := _ground_hit(global_position)
			return center["normal"] if not center.is_empty() else Vector3.UP
		points.append(hit["position"])
	var normal := (points[0] - points[1]).cross(points[2] - points[3]).normalized()
	return -normal if normal.y < 0.0 else normal


## JUG-029: cuánto sigue al suelo el cuerpo tendido a propósito: 1 tendido; en la transición,
## de la rodilla al suelo; al lanzarse, con la caída.
func _prone_weight() -> float:
	if _soldier == null or not _soldier.is_capable():
		return 0.0
	var posture := _soldier.posture
	if posture.is_diving():
		return posture.dive_progress()
	if posture.is_ground_transition():
		var knee := posture.knee_progress()
		return clampf((posture.pose_progress() - knee) / maxf(1.0 - knee, 0.01), 0.0, 1.0)
	return 1.0 if posture.is_prone() else 0.0


## Inclina el cuerpo tendido hacia la normal del suelo; al levantarse vuelve a la vertical.
func _follow_ground(delta: float) -> void:
	var target := _ground_normal if _lying else Vector3.UP
	if not (_lying or _getting_up):
		target = Vector3.UP.slerp(_ground_normal, _prone_weight())
	var up := _tilt.basis.y.slerp(target, clampf(delta / TILT_SECONDS, 0.0, 1.0)).normalized()
	# De vuelta a la vertical, se suelta del todo (y deja de seguirse cada cuadro).
	_tilt.basis = Basis.IDENTITY if target == Vector3.UP and up.angle_to(Vector3.UP) < 0.002 \
		else Basis(Quaternion(Vector3.UP, up))


## Inclinación actual del cuerpo respecto a la vertical (grados; pruebas).
## Nodo que se inclina con el suelo bajo el tendido (D108); sin espejar ni desplazar.
func ground_node() -> Node3D:
	return _tilt


func tilt_degrees() -> float:
	return rad_to_deg(_tilt.basis.y.angle_to(Vector3.UP)) if _tilt != null else 0.0


func model_node() -> Node3D:
	return _model


## Desplaza el modelo en horizontal para que su cadera quede sobre el nodo del soldado.
func _center_hips() -> void:
	# JUG-050: la cadera de la animación (mientras el ragdoll cede, la física es otra).
	var hips := _animation_hips_point()
	if not hips.is_finite():
		return
	var offset := global_position - hips
	offset.y = 0.0
	_model.global_position += offset


## Muerte: si ya estaba tendido, se queda así (JUG-048: con su ragdoll); si no (muerte
## directa), ragdoll.
## JUG-053 (D237): con el impacto que lo mató (`event`, con su dirección), el cuerpo cae hacia
## donde iba la bala y recibe el golpe donde pegó (HIT_DEATH_*); sin él, cae hacia delante.
func play_death(event: DamageEvent = null) -> void:
	if not _lying and _soldier != null and _soldier.locomotion.is_vaulting():
		_after_vault = play_death.bind(event)
		return
	if _lying:
		# Si aún cae, la caída termina en la pose tendida y ahí se queda.
		_dead = true
		if _player != null and _active != DOWN_ANIMATION:
			_player.pause()
		return
	set_process(false)
	_foot_plant.follow(false)
	_aim_pose.follow(false, 1.0)
	if _player != null:
		# JUG-019: el ragdoll y el fusil salen de la pose al día aunque tocara esperar turno.
		if _animation_delta > 0.0:
			_advance_animation()
		_player.stop(false)
		if _upper_layer != null:
			_upper_layer.hide_upper(0.0)
			_upper_layer.apply(0.0)
	_drop_weapon(_soldier.get_facing() * 2.0 + Vector3.UP * 1.0 + _soldier.velocity)
	if _ragdoll != null:
		_ragdoll.stop()
	_ragdoll = SoldierRagdoll.new()
	var side := -1.0 if _soldier.entity_id.hash() % 2 == 0 else 1.0
	var impulse := _soldier.get_facing() * 13.0 + _soldier.global_basis.x * side * 4.0
	var hit := event != null and event.direction != Vector3.ZERO
	if hit:
		impulse = GroundMath.flat(event.direction).normalized() * HIT_DEATH_BODY_IMPULSE
	impulse += Vector3.UP * 1.8 + _soldier.velocity * 1.2
	if not _ragdoll.start(_skeleton, impulse):
		# Si el rig importado no permite simular, conservar una caída visible.
		_active = DOWN_ANIMATION
		_player.play(DOWN_ANIMATION, 0.12)
		return
	if hit:
		_ragdoll.push_at(event.impact_position, event.direction.normalized() * HIT_DEATH_IMPULSE)


func _play(animation_name: String, blend: float = 0.10) -> void:
	if _active == animation_name:
		return
	_active = animation_name
	# D207: al fundir dos ciclos de captura (la cadera de cada uno a su altura) la suela se mete
	# hasta 1,5 cm: FootPlant la sube mientras dura el fundido.
	_sole_blend = blend
	# La velocidad de los ciclos de pasos la pone `_apply_stride_scale` (D118).
	_player.play(animation_name, blend)

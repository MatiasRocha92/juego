class_name ScanSweep
extends Node

## Hacia dónde lleva la mirada y el fusil quien camina con una orden de moverse.
## - Barrida (D131): de un lado a otro de su marcha, con una pausa en cada extremo,
##   vigilando los flancos.
## - Disciplina de cañón (D132): con un compañero a menos de MUZZLE_CLEAR_DISTANCE por
##   delante, lleva el fusil en guardia alta (`masked`; la presentación pasa a `walk_high`) y
##   la mirada no entra en el cono que ocupa ese compañero: barre por su costado libre, nunca
##   hacia su espalda. D134: también quieto (de pie o de rodillas, sin disparar ni asomarse
##   por un canto): guardia alta (`idle_high`) y la mirada por el costado libre. Al disparar
##   manda FireControl, que no tira con un compañero cerca de la línea.
## `yaw` es el desvío de la mirada respecto al cuerpo: la percepción mira por ahí
## (Soldier.get_look_direction) y la presentación gira el torso lo mismo (ScanTwist). No
## concede conocimiento: solo cambia hacia dónde mira, dentro del mismo campo de visión.
## Corriendo no barre (D133: va en guardia baja, mirando adonde va). Tampoco al apuntar o
## disparar en marcha, de espaldas, con el fusil colgado, en espera, quieto, en un paso
## corto (asomarse) ni fuera de combate. Solo lo escribe este nodo.
## Sectores (D137): en una marcha en grupo, MarchDiscipline le asigna un sector (`set_sector`):
## los de delante barren poco a los lados del frente y los de los costados barren su costado.
## Sin sector, barre ±AMPLITUDE alrededor del frente. D140: si el sector no pasa por el
## compañero de delante, no hay guardia alta: apunta a su sector.

## Desvío máximo a cada lado sin sector (radianes, unos 29°; D137: antes 50°).
const AMPLITUDE: float = 0.5
## Segundos de una ida y vuelta completa.
const PERIOD_SECONDS: float = 4.0
## Más de 1: la onda se recorta y se queda un rato en cada extremo.
const DWELL: float = 1.5
## Giro máximo de la mirada (rad/s): al empezar y al acabar no da un salto.
const TURN_RATE: float = 1.8
## Con menos ruta pendiente que esto no barre: los pasos cortos (asomarse, ajustarse en el
## puesto) se dan mirando al frente, y los últimos metros de una marcha, mirando adonde llega.
const MIN_PATH_LEFT: float = 3.0
## D132: un compañero más cerca que esto y a menos de MUZZLE_ARC del frente del cuerpo está
## «delante».
const MUZZLE_CLEAR_DISTANCE: float = 4.0
const MUZZLE_ARC: float = 1.05
## Histéresis: el que ya tapaba sigue tapando hasta salir esto más allá (m y rad), así la
## guardia no parpadea en el borde.
const RELEASE_DISTANCE: float = 0.5
const RELEASE_ARC: float = 0.15
## Medio ancho del cuerpo del compañero y margen a cada lado de él (rad) que la mirada no pisa.
const BODY_HALF_WIDTH: float = 0.35
const MUZZLE_MARGIN: float = 0.15
## Cada cuántos pasos físicos se busca a quien va delante.
const MASK_CHECK_FRAMES: int = 6
const UNITS_LAYER: int = 2
## Un sector caduca si no se renueva en esto (ticks de simulación): quien lo asigna dejó de
## hacerlo (la marcha en grupo terminó).
const SECTOR_TTL_TICKS: int = 45

## Desvío actual de la mirada respecto al frente del cuerpo (radianes; positivo, a la
## izquierda).
var yaw: float = 0.0
## D132: hay un compañero delante a menos de MUZZLE_CLEAR_DISTANCE (guardia alta).
var masked: bool = false
## D140: hay un compañero delante pero apunta a su flanco (sector de marcha) sin guardia alta.
var flank_clear: bool = false
## El compañero que tapa, el ángulo hacia él respecto al frente del cuerpo, el medio cono que
## no se pisa y el lado por el que se le rodea (+1 izquierda, -1 derecha).
var mask_ally: Soldier
var _mask_bearing: float = 0.0
var _mask_half: float = 0.0
var _mask_side: float = 1.0
var _frames_to_check: int = 0
## NAN hasta la primera barrida: el ID del soldado puede llegar después de `setup`.
var _phase: float = NAN
var _soldier: Soldier
## D137: centro del sector (desvío respecto al frente; positivo, a la izquierda), medio ancho
## de la barrida y tick hasta el que vale. Lo escribe MarchDiscipline con `set_sector`.
var sector_center: float = 0.0
var sector_half: float = AMPLITUDE
var _sector_until_tick: int = -1
var _clock: SimulationClock
## Parámetros por instancia; se consulta el mundo de nuevo en cada búsqueda.
var _ally_query: PhysicsShapeQueryParameters3D


func setup(soldier: Soldier, clock: SimulationClock = null) -> void:
	_soldier = soldier
	_clock = clock


## D137: barre `half` a cada lado de `center` (desvío respecto al frente) durante
## SECTOR_TTL_TICKS; renovarlo lo mantiene.
func set_sector(center: float, half: float) -> void:
	sector_center = center
	sector_half = half
	_sector_until_tick = (_clock.tick if _clock != null else 0) + SECTOR_TTL_TICKS


func has_sector() -> bool:
	return _clock != null and _clock.tick <= _sector_until_tick


func is_sweeping() -> bool:
	return _soldier != null and _walking_ready() and not _soldier.locomotion.is_sprinting() \
		and _soldier.locomotion.remaining_path_length() >= MIN_PATH_LEFT


## Camina con el fusil en las manos, sin apuntar a nadie: puede barrer y cuidar el cañón.
func _walking_ready() -> bool:
	var locomotion := _soldier.locomotion
	return _soldier.is_capable() and locomotion.is_moving and not locomotion.is_holding() and not locomotion.face_backward \
		and not locomotion.heading.is_finite() and not _soldier.fire_control.is_busy() and not _soldier.weapon_slung \
		and not _soldier.is_tending() and not _soldier.is_recovering() and not _soldier.is_readying_weapon()


func _physics_process(delta: float) -> void:
	if _soldier == null:
		return
	# JUG-019: `_walking_ready()` una vez por paso; este nodo no escribe nada de lo que lee.
	var walking := _walking_ready()
	_update_mask(walking)
	var wanted := 0.0
	# Lo mismo que `is_sweeping()`, con `walking` ya calculado.
	if walking and not _soldier.locomotion.is_sprinting() \
		and _soldier.locomotion.remaining_path_length() >= MIN_PATH_LEFT:
		if is_nan(_phase):
			# Cada soldado empieza la onda en otro punto: un escuadrón no barre al unísono.
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(_soldier.entity_id)
			_phase = rng.randf() * TAU
		_phase = fmod(_phase + delta * TAU / PERIOD_SECONDS, TAU)
		var wave := clampf(sin(_phase) * DWELL, -1.0, 1.0)
		wanted = sector_center + wave * sector_half if has_sector() else wave * AMPLITUDE
	if masked or flank_clear:
		# Por el costado libre del que va delante: la barrida sigue de ese lado y se queda en el
		# borde de su cono cuando iría hacia él.
		var edge := _mask_bearing + _mask_side * _mask_half
		wanted = maxf(wanted, edge) if _mask_side > 0.0 else minf(wanted, edge)
	yaw = move_toward(yaw, wanted, TURN_RATE * delta)


## D132: busca al compañero más cercano por delante (cada MASK_CHECK_FRAMES; entre medias
## solo se recalcula el ángulo hacia el mismo).
func _update_mask(walking: bool) -> void:
	flank_clear = false
	if not _may_mask(walking):
		masked = false
		mask_ally = null
		return
	_frames_to_check -= 1
	if _frames_to_check <= 0:
		_frames_to_check = MASK_CHECK_FRAMES
		var previous := mask_ally
		mask_ally = _ally_ahead()
		if mask_ally == null and previous != null and _is_ahead(previous, true):
			mask_ally = previous
		if mask_ally != null and mask_ally != previous:
			# Se le rodea por el lado contrario a donde queda respecto al frente; justo delante,
			# por el lado al que ya apuntaba.
			var bearing := _bearing_to(mask_ally)
			_mask_side = -signf(bearing) if absf(bearing) > MUZZLE_MARGIN else (signf(yaw) if yaw != 0.0 else 1.0)
	elif mask_ally != null and not _is_ahead(mask_ally, true):
		mask_ally = null
	masked = mask_ally != null
	if masked:
		_mask_bearing = _bearing_to(mask_ally)
		var distance := maxf(GroundMath.flat_distance(mask_ally.global_position, _soldier.global_position), BODY_HALF_WIDTH)
		_mask_half = atan2(BODY_HALF_WIDTH, distance) + MUZZLE_MARGIN
		# D140: con el flanco de su columna como sector, el cañón apunta a ese flanco sin guardia
		# alta: la barrida no entra en el cono del de delante (se queda en su borde, del lado del
		# flanco).
		flank_clear = has_sector() and not is_zero_approx(sector_center) and walking
		if flank_clear:
			masked = false
			_mask_side = signf(sector_center)


## D132: caminando al paso con el fusil en las manos; D134: o quieto con él, sin disparar.
func _may_mask(walking: bool) -> bool:
	if walking:
		return not _soldier.locomotion.is_sprinting()
	return _standing_ready()


func _standing_ready() -> bool:
	var fire := _soldier.fire_control
	return _soldier.is_capable() and not _soldier.locomotion.is_moving and not fire.is_busy() \
		and not fire.is_firing_on_move() and not _soldier.weapon_slung and not _soldier.is_tending() \
		and not _soldier.is_recovering() and not _soldier.is_readying_weapon() and not _soldier.posture.is_prone() \
		and not _soldier.lean.is_active() and not _soldier.is_tapping()


func _ally_ahead() -> Soldier:
	if _ally_query == null:
		var shape := SphereShape3D.new()
		shape.radius = MUZZLE_CLEAR_DISTANCE + RELEASE_DISTANCE
		_ally_query = PhysicsShapeQueryParameters3D.new()
		_ally_query.shape = shape
		_ally_query.collision_mask = UNITS_LAYER
		_ally_query.exclude = [_soldier.get_rid()]
	_ally_query.transform = Transform3D(Basis.IDENTITY, _soldier.global_position)
	var best: Soldier = null
	var best_distance := INF
	for hit in _soldier.get_world_3d().direct_space_state.intersect_shape(_ally_query, 16):
		var other := hit["collider"] as Soldier
		if other == null or other.faction_id != _soldier.faction_id or not _is_ahead(other):
			continue
		var distance := GroundMath.flat_distance(other.global_position, _soldier.global_position)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best


## `keeping`: con la histéresis del que ya tapaba.
func _is_ahead(other: Soldier, keeping: bool = false) -> bool:
	var distance := MUZZLE_CLEAR_DISTANCE + (RELEASE_DISTANCE if keeping else 0.0)
	var arc := MUZZLE_ARC + (RELEASE_ARC if keeping else 0.0)
	return is_instance_valid(other) and other.is_inside_tree() \
		and GroundMath.flat_distance(other.global_position, _soldier.global_position) < distance \
		and absf(_bearing_to(other)) < arc


## Ángulo hacia `other` desde el frente del cuerpo (positivo, a la izquierda).
func _bearing_to(other: Soldier) -> float:
	var offset := GroundMath.flat(other.global_position - _soldier.global_position)
	return _soldier.get_facing().signed_angle_to(offset, Vector3.UP) if offset.length() > 0.01 else 0.0

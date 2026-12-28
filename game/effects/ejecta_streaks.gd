class_name EjectaStreaks
extends MultiMeshInstance3D

## JUG-122 (D314): trocitos de tierra y piedra que lanza una explosión (solo presentación). Vuelo
## balístico con gravedad y algo de frenado; chocan con el terreno y las casas (SolidField): rebotan poco
## y se paran. Se dibujan estirados según su velocidad (streak.gdshader) y se apagan al pararse.
##
## JUG-135 (D329): la posición la calcula la GPU con la fórmula exacta del vuelo (gravedad y frenado), a
## partir del punto, la velocidad y el instante de salida de cada trocito. La CPU solo mira los choques:
## cada trocito barre por adelantado el tramo de los próximos CHECK_FRAMES cuadros; si va a chocar, se
## anota el instante y el punto (la GPU lo deja ahí) y, al llegar ese instante, se rebota o se para (nuevo
## punto de salida). Cada trocito tiene una cita en la agenda para el cuadro en que hay que volver a
## mirarlo; así no se recorre ni se sube cada trocito en cada cuadro (era lo más caro en CPU).
##
## JUG-231: suelo barato sin lo sólido: `add(..., floor_y)` da la altura del suelo bajo el punto de salida (un rayo
## por impacto, lo pone quien llama). Sin `solids`, el trocito que baja de esa altura rebota en un plano horizontal
## (pierde casi todo lo normal y la mitad de lo tangente) y, lento, queda quieto; así las chispas no atraviesan el
## suelo. Con `solids` se usa lo sólido como siempre (el plano no se mira).

const SHADER: Shader = preload("res://game/effects/streak.gdshader")
## JUG-247: 600 → 1200 (más chispas en los impactos HE: ráfaga de 200/min ≈ 3,3 impactos/s × 260 × ~0,6 s ≈ 520 vivas).
const MAX_STREAKS: int = 1200
const GRAVITY: float = 9.8
const DRAG: float = 0.25
const FAST_MOVE: float = 0.5
## Cuadros que cubre cada barrido por adelantado.
const CHECK_FRAMES: int = 4
## Cuadros que cubre un tramo en el aire (sin nada sólido cerca).
const AIR_FRAMES: int = 16
## JUG-187: largo máximo (m) de un tramo en el aire.
const AIR_MAX_M: float = 8.0
## JUG-231: rebote contra el plano del suelo: lo que queda de la velocidad normal y de la tangente.
const FLOOR_BOUNCE: float = 0.28
const FLOOR_SLIDE: float = 0.5
const HOT_COLOR := Color(1.0, 0.66, 0.3)
const WARM_COLOR := Color(1.0, 0.36, 0.06)
const COOL_COLOR := Color(0.35, 0.04, 0.01)
const NO_HIT: float = -1.0

var solids: SolidField
## JUG-224: frenado del aire (1/s) de estos trocitos; las chispas del 25 mm frenan más (set_drag).
var drag: float = DRAG
## Reloj propio (s, sigue a Engine.time_scale; la GPU usa el mismo).
var _now: float = 0.0
var _material: ShaderMaterial
## Tramo actual del vuelo: punto y velocidad en el instante _base.
var _p0 := PackedVector3Array()
var _v0 := PackedVector3Array()
var _base := PackedFloat32Array()
var _spawn := PackedFloat32Array()
var _life := PackedFloat32Array()
var _width := PackedFloat32Array()
var _color := PackedColorArray()
var _resting := PackedByteArray()
## JUG-129 (D323): segundos que brilla al rojo (0: trocito de tierra).
var _heat := PackedFloat32Array()
## JUG-231: altura del suelo (plano) de cada trocito; -INF sin suelo.
var _floor := PackedFloat32Array()
## Hasta qué instante está comprobado el vuelo sin choques.
var _checked := PackedFloat32Array()
## Choque anotado por adelantado (NO_HIT: ninguno): instante, punto y velocidad tras el rebote.
var _hit_time := PackedFloat32Array()
var _hit_point := PackedVector3Array()
var _hit_velocity := PackedVector3Array()
var _added: int = 0
## JUG-135: agenda: cuadro → huecos que hay que mirar en ese cuadro (cada trocito vivo tiene exactamente
## una cita: la próxima comprobación, su choque anotado o su fin). Los huecos no se mueven (los muertos se
## reutilizan), así la agenda no se desordena.
var _agenda: Dictionary = {}
var _frame: int = 0
var _alive := PackedByteArray()
var _free_slots := PackedInt32Array()
var _live: int = 0


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("drag", DRAG)
	_material.set_shader_parameter("gravity", GRAVITY)
	_material.set_shader_parameter("hot_color", HOT_COLOR)
	_material.set_shader_parameter("warm_color", WARM_COLOR)
	_material.set_shader_parameter("cool_color", COOL_COLOR)
	quad.material = _material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_STREAKS
	mm.visible_instance_count = 0
	multimesh = mm


## `floor_y` (JUG-231): altura del suelo bajo `at` (-INF: sin suelo; solo vale sin `solids`).
func add(at: Vector3, velocity: Vector3, life: float, width: float, color: Color, heat: float = 0.0,
		floor_y: float = -INF) -> void:
	if _live >= MAX_STREAKS:
		return
	if at.y < floor_y:
		floor_y = -INF
	# La GPU los mueve: la caja de recorte tiene que cubrir todo el vuelo posible.
	var reach := AABB(at - Vector3(90.0, 30.0, 90.0), Vector3(180.0, 120.0, 180.0))
	multimesh.custom_aabb = reach if _added == 0 else multimesh.custom_aabb.merge(reach)
	var i: int
	if _free_slots.is_empty():
		i = _p0.size()
		_p0.append(at)
		_v0.append(velocity)
		_base.append(_now)
		_spawn.append(_now)
		_life.append(life)
		_width.append(width)
		_color.append(color)
		_resting.append(0)
		_heat.append(heat)
		_floor.append(floor_y)
		_checked.append(_now)
		_hit_time.append(NO_HIT)
		_hit_point.append(at)
		_hit_velocity.append(Vector3.ZERO)
		_alive.append(1)
		multimesh.visible_instance_count = _p0.size()
	else:
		i = _free_slots[_free_slots.size() - 1]
		_free_slots.resize(_free_slots.size() - 1)
		_p0[i] = at
		_v0[i] = velocity
		_base[i] = _now
		_spawn[i] = _now
		_life[i] = life
		_width[i] = width
		_color[i] = color
		_resting[i] = 0
		_heat[i] = heat
		_floor[i] = floor_y
		_checked[i] = _now
		_hit_time[i] = NO_HIT
		_hit_point[i] = at
		_hit_velocity[i] = Vector3.ZERO
		_alive[i] = 1
	_added += 1
	_live += 1
	_upload(i)
	# Se comprueba en el próximo paso.
	_schedule(i, 1)


func count() -> int:
	return _live


## Posiciones de ahora (las mismas que dibuja la GPU). Para pruebas y herramientas.
func positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in _p0.size():
		if _alive[i] == 1:
			out.append(_position_at(i, _now))
	return out


func resting_count() -> int:
	var n := 0
	for i in _p0.size():
		if _alive[i] == 1:
			n += _resting[i]
	return n


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	step(delta)


## Medidas (herramientas): tiempo total de CPU de todos los trocitos (µs).
static var total_usec: int = 0
## Medidas: visitas, barridos largos y su tiempo (µs), subidas a la GPU.
static var visits: int = 0
static var sweeps: int = 0
static var sweep_usec: int = 0
static var uploads: int = 0
## Medidas: visitas aplazadas un cuadro por el presupuesto de lo sólido (JUG-187).
static var deferred: int = 0
## Medidas: lo más que se dibujó un trocito más allá de lo comprobado (s) (JUG-288).
static var worst_late: float = 0.0
## JUG-191: último cuadro en que una consulta se quedó sin su trozo por el presupuesto.
var _starved_frame: int = -1


func step(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_step(delta)
	total_usec += Time.get_ticks_usec() - t0


func _step(delta: float) -> void:
	_now += delta
	_frame += 1
	_material.set_shader_parameter("now", _now)
	if not _agenda.has(_frame):
		return
	var due: PackedInt32Array = _agenda[_frame]
	_agenda.erase(_frame)
	var step_delta := maxf(delta, 0.0001)
	# JUG-288 (D550): entre todos los trocitos de la escena no se gastan más de FRAME_WORK por cuadro; los que no entran van
	# primeros en el siguiente. Su barrido arranca donde quedó comprobado, así que el choque es el mismo.
	var now_frame := Engine.get_process_frames()
	if _work_frame != now_frame or _stepped_at == now_frame:
		_work_frame = now_frame
		_work = 0
	_stepped_at = now_frame
	# Cada grupo tiene su parte asegurada (si no, el primero se gastaba todo y los demás atravesaban el suelo esperando).
	# Sin lo sólido no hay barridos: es barato y no se aplaza nunca.
	var own := 0
	for k in due.size():
		# Sin presupuesto de lo sólido (`_starved_frame`) nadie más avanza en este cuadro: esperan sin perder el turno.
		if solids != null and (_starved_frame == _frame or (_work >= FRAME_WORK * SolidField.effort() and own >= OWN_WORK * SolidField.effort())):
			var late := due.slice(k)
			late.append_array(_agenda.get(_frame + 1, PackedInt32Array()))
			_agenda[_frame + 1] = late
			deferred += late.size()
			break
		var before := sweeps
		if _alive[due[k]] == 1 and _hit_time[due[k]] == NO_HIT and _resting[due[k]] == 0:
			worst_late = maxf(worst_late, _now - step_delta - _checked[due[k]])
		_visit(due[k], step_delta)
		if solids != null:
			var spent := 1 + (sweeps - before) * SWEEP_WORK
			own += spent
			_work += spent
			if _starved_frame == _frame:
				# El que se quedó sin su trozo va primero en el próximo cuadro (lo deja `_visit` agendado al final).
				var next: PackedInt32Array = _agenda[_frame + 1]
				next.remove_at(next.size() - 1)
				next.insert(0, due[k])
				_agenda[_frame + 1] = next


## Unos 3 ms: una visita vale 1 y un barrido largo, SWEEP_WORK.
const FRAME_WORK: int = 450
const SWEEP_WORK: int = 4
const OWN_WORK: int = 150
static var _work_frame: int = -1
static var _work: int = 0
## Cuadro en que dio su último paso (las pruebas dan muchos seguidos en el mismo cuadro).
var _stepped_at: int = -1


func _visit(i: int, delta: float) -> void:
	visits += 1
	var death := _spawn[i] + _life[i]
	if _now >= death:
		_alive[i] = 0
		_free_slots.append(i)
		_live -= 1
		return
	if _resting[i] == 1:
		_schedule(i, _frames_until(death, delta, true))
		return
	if _hit_time[i] != NO_HIT:
		if _now < _hit_time[i]:
			_schedule(i, _frames_until(_hit_time[i], delta, true))
			return
		# Llegó al choque anotado: rebota desde ahí, o se para.
		var t_hit := _hit_time[i]
		var v := _hit_velocity[i]
		_p0[i] = _hit_point[i]
		_base[i] = t_hit
		_checked[i] = t_hit
		_hit_time[i] = NO_HIT
		if v.length() < 2.0:
			_resting[i] = 1
			_v0[i] = Vector3.ZERO
			_upload(i)
			_schedule(i, _frames_until(death, delta, true))
			return
		_v0[i] = v
		_upload(i)
	# Lo que se dibuje en el cuadro que viene tiene que estar comprobado.
	if _checked[i] >= _now + delta:
		_schedule(i, _frames_until(_checked[i], delta, false))
		return
	# Barre por adelantado el tramo de los próximos cuadros (el primero, escalonado para que no coincidan
	# todos los trocitos de una explosión en el mismo cuadro).
	# JUG-191: si en este cuadro ya faltó un trozo por el presupuesto, los demás esperan sin probar (probar y
	# descartar, cuadro tras cuadro, costaba más que lo que ahorraba).
	if _starved_frame == _frame:
		deferred += 1
		_schedule(i, 1)
		return
	var frames := CHECK_FRAMES if _checked[i] > _spawn[i] else 1 + (i % CHECK_FRAMES)
	var start := maxf(_now, _checked[i])
	var a := _position_at(i, _checked[i])
	# En el aire (todo el tramo largo en trozos sin nada sólido) se acepta sin barrer y se vuelve a mirar
	# mucho después.
	if solids != null and frames == CHECK_FRAMES:
		var far := minf(start + delta * AIR_FRAMES, death)
		var c := _position_at(i, far)
		# JUG-187: con cuadros lentos el tramo crecía tanto que su caja tocaba miles de trozos de lo sólido, y
		# armarlos hacía el cuadro siguiente más lento todavía. Se acorta el tramo (a la mitad, las veces que
		# haga falta) hasta AIR_MAX_M: lo que se acepta sigue estando comprobado vacío.
		var air_frames := AIR_FRAMES
		while air_frames > CHECK_FRAMES and a.distance_squared_to(c) > AIR_MAX_M * AIR_MAX_M:
			air_frames /= 2
			far = minf(start + delta * air_frames, death)
			c = _position_at(i, far)
		# JUG-187/191: pasado el presupuesto de lo sólido del cuadro, una consulta que necesitaría armar un trozo
		# nuevo no vale (`thrift`): se espera al cuadro siguiente sin cambiar nada (el tramo sigue empezando en lo
		# ya comprobado: lo sólido que se mira es el mismo).
		solids.thrift(true)
		var empty := air_frames > CHECK_FRAMES and solids.region_is_empty(AABB(a, Vector3.ZERO).expand(c))
		if solids.thrift(false):
			deferred += 1
			_starved_frame = _frame
			_schedule(i, 1)
			return
		if empty:
			_checked[i] = far
			_schedule(i, _frames_until(far, delta, far >= death))
			return
	var until := start + delta * frames
	var b := _position_at(i, until)
	var move := b - a
	# JUG-231: plano del suelo (sin lo sólido).
	if solids == null and b.y < _floor[i] and a.y >= _floor[i]:
		var t_hit := _floor_time(i, _checked[i], until)
		var v := _velocity_at(i, t_hit)
		_hit_time[i] = t_hit
		_hit_point[i] = Vector3(_position_at(i, t_hit).x, _floor[i] + 0.01, _position_at(i, t_hit).z)
		_hit_velocity[i] = Vector3(v.x * FLOOR_SLIDE, absf(v.y) * FLOOR_BOUNCE, v.z * FLOOR_SLIDE)
		_checked[i] = t_hit
		_upload(i)
		_schedule(i, _frames_until(minf(t_hit, death), delta, true))
		return
	if solids != null:
		solids.thrift(true)
		var swept := false
		var hit := b
		var normal := Vector3.ZERO
		if move.length_squared() > FAST_MOVE * FAST_MOVE or solids.is_solid(b):
			var ts := Time.get_ticks_usec()
			hit = solids.sweep(a, move)
			sweep_usec += Time.get_ticks_usec() - ts
			sweeps += 1
			normal = solids.hit_normal
			swept = true
		if solids.thrift(false):
			deferred += 1
			_starved_frame = _frame
			_schedule(i, 1)
			return
		if swept and normal != Vector3.ZERO:
			var frac := clampf(a.distance_to(hit) / maxf(move.length(), 0.0001), 0.0, 1.0)
			var t_hit := lerpf(_checked[i], until, frac)
			_hit_time[i] = t_hit
			_hit_point[i] = hit
			# Rebota poco y pierde casi todo al tocar.
			_hit_velocity[i] = _velocity_at(i, t_hit).bounce(normal) * 0.25
			_checked[i] = t_hit
			_upload(i)
			_schedule(i, _frames_until(minf(t_hit, death), delta, true))
			return
	_checked[i] = until
	_schedule(i, _frames_until(minf(until, death), delta, until > death))


## JUG-231: instante (entre `t0`, arriba del suelo, y `t1`, abajo) en que el trocito `i` baja del plano del suelo.
func _floor_time(i: int, t0: float, t1: float) -> float:
	var lo := t0
	var hi := t1
	for k in 8:
		var mid := (lo + hi) * 0.5
		if _position_at(i, mid).y < _floor[i]:
			hi = mid
		else:
			lo = mid
	return lo


## Cuadros hasta `t`: al llegar (`reach`, para choques y fin) o el último cuadro todavía cubierto.
func _frames_until(t: float, delta: float, reach: bool) -> int:
	var frames := (t - _now) / delta
	return maxi(1, ceili(frames) if reach else floori(frames))


func _schedule(i: int, frames: int) -> void:
	var key := _frame + frames
	var list: PackedInt32Array = _agenda.get(key, PackedInt32Array())
	list.append(i)
	_agenda[key] = list


func _position_at(i: int, t: float) -> Vector3:
	if _resting[i] == 1:
		return _p0[i]
	if _hit_time[i] != NO_HIT and t >= _hit_time[i]:
		return _hit_point[i]
	var dt := maxf(t - _base[i], 0.0)
	var g := Vector3(0.0, -GRAVITY / drag, 0.0)
	return _p0[i] + g * dt + (_v0[i] - g) * (1.0 - exp(-drag * dt)) / drag


func _velocity_at(i: int, t: float) -> Vector3:
	var g := Vector3(0.0, -GRAVITY / drag, 0.0)
	return g + (_v0[i] - g) * exp(-drag * maxf(t - _base[i], 0.0))


## JUG-224: cambia el frenado (1/s) de todos los trocitos de esta instancia (también en la GPU). Llamar antes
## del primer `add`.
func set_drag(value: float) -> void:
	drag = maxf(value, 0.01)
	_material.set_shader_parameter("drag", drag)


## JUG-224: cambia los colores del brillo al rojo (chispas: más blancas y amarillas que la tierra).
func set_heat_colors(hot: Color, warm: Color, cool: Color) -> void:
	_material.set_shader_parameter("hot_color", hot)
	_material.set_shader_parameter("warm_color", warm)
	_material.set_shader_parameter("cool_color", cool)


## JUG-224: segundos de «exposición» del trazo (largo = velocidad × esto).
## JUG-229: ancho mínimo de los trazos en píxeles (0: sin mínimo; streak.gdshader).
func set_min_pixels(pixels: float) -> void:
	_material.set_shader_parameter("min_pixels", pixels)


## JUG-243: cuánto se aviva el color al rojo vivo (streak.gdshader heat_gain; 2,5 por defecto).
func set_heat_gain(gain: float) -> void:
	_material.set_shader_parameter("heat_gain", gain)


## JUG-240: cuánto brillo conserva el trazo ensanchado al mínimo de píxeles (0–1; ver streak.gdshader far_keep).
func set_far_keep(keep: float) -> void:
	_material.set_shader_parameter("far_keep", clampf(keep, 0.0, 1.0))


func set_exposure(seconds: float) -> void:
	_material.set_shader_parameter("exposure", seconds)


## JUG-231: trazos de chispa: la cola se afina hacia atrás (`taper` 0–1: 0 sin afinar, como siempre) y no pasa del
## punto de salida del tramo (sin rayas que cruzan el centro del impacto como una estrella).
func set_taper(amount: float) -> void:
	_material.set_shader_parameter("taper", clampf(amount, 0.0, 1.0))


## Sube los datos de un trocito: origen = punto de salida; base: (salida, vida, calor),
## (instante del tramo, parado, instante del choque), (punto del choque); custom: velocidad y grosor.
func _upload(i: int) -> void:
	uploads += 1
	var basis := Basis(Vector3(_spawn[i], _life[i], _heat[i]),
		Vector3(_base[i], float(_resting[i]), _hit_time[i]), _hit_point[i])
	multimesh.set_instance_transform(i, Transform3D(basis, _p0[i]))
	multimesh.set_instance_color(i, _color[i])
	var v := _v0[i]
	multimesh.set_instance_custom_data(i, Color(v.x, v.y, v.z, _width[i]))

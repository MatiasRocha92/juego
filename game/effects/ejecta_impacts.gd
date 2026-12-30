class_name EjectaImpacts
extends Node

## JUG-137 (D331): impactos de tierra que cae después de la explosión (solo presentación). Los pedazos no
## se dibujan: solo se calcula dónde y cuándo caen, y ahí levantan polvo del color del suelo (`impact_sink`,
## SmokeVolumes.add_impact_dust). Vuelo sin frenado. Para no barrer todo en el cuadro
## de la explosión, cada pedazo se mira recién cuando, bajando, pasa CHECK_HEIGHT_M sobre el suelo: se
## barre la cuerda desde ahí hasta un poco por debajo del suelo plano (así cuentan techos, paredes y
## desniveles) y se anota el instante del golpe.

const GRAVITY: float = 9.8
## Altura sobre el suelo de la explosión desde la que se busca el golpe.
const CHECK_HEIGHT_M: float = 7.0
## La cuerda sigue este tiempo después de cruzar el suelo plano (terreno más bajo, cráteres).
const OVERSHOOT_SECONDS: float = 0.4
const MAX_IMPACTS: int = 160
const NOT_AIMED: float = -1.0

var solids: SolidField
## JUG-330: el mismo cálculo en C++ (native/src/debris_sims.cpp); null: el de este guion.
var _sim: RefCounted = NativeCode.make(&"ImpactSim")
## Polvo al caer: (punto, tamaño en m, velocidad al llegar). Vacío: los impactos se calculan pero no se ven.
var impact_sink: Callable
## Medidas (pruebas): golpes y bocanadas soltadas.
var landed: int = 0
var _age: float = 0.0
var _p0 := PackedVector3Array()
var _v0 := PackedVector3Array()
var _size := PackedFloat32Array()
var _spawn := PackedFloat32Array()
## Instante en que se mira (al pasar CHECK_HEIGHT_M bajando) y en que cruza el suelo plano.
var _check := PackedFloat32Array()
var _land := PackedFloat32Array()
## Golpe anotado (NOT_AIMED: todavía sin mirar) y su punto.
var _hit := PackedFloat32Array()
var _hit_point := PackedVector3Array()


## Pedazo que sale de `at` con `velocity`, de `size` m; `ground_y`: altura del suelo donde explotó.
func add(at: Vector3, velocity: Vector3, size: float, ground_y: float) -> void:
	if count() >= MAX_IMPACTS:
		return
	if _sim != null:
		_sim.call(&"add", at, velocity, size, ground_y)
		return
	var vy := velocity.y
	var drop := at.y - ground_y
	var land := (vy + sqrt(maxf(vy * vy + 2.0 * GRAVITY * drop, 0.0))) / GRAVITY
	# Bajando, cuándo pasa CHECK_HEIGHT_M sobre el suelo; si no sube tanto, desde lo más alto.
	var disc := vy * vy + 2.0 * GRAVITY * (drop - CHECK_HEIGHT_M)
	var check := (vy + sqrt(disc)) / GRAVITY if disc >= 0.0 else maxf(vy / GRAVITY, 0.0)
	_p0.append(at)
	_v0.append(velocity)
	_size.append(size)
	_spawn.append(_age)
	_check.append(_age + clampf(check, 0.0, land))
	_land.append(_age + land)
	_hit.append(NOT_AIMED)
	_hit_point.append(at)


func count() -> int:
	if _sim != null:
		return _sim.call(&"count")
	return _p0.size()


func _process(delta: float) -> void:
	_age += delta
	if _sim != null:
		_sim.call(&"step", delta, solids != null, NativeCode.space_of(solids), solids.collision_mask if solids != null else 0, impact_sink)
		landed = _sim.call(&"get_landed")
		return
	var i := 0
	while i < _p0.size():
		if _hit[i] == NOT_AIMED:
			if _age >= _check[i]:
				_aim(i)
			i += 1
			continue
		if _age >= _hit[i]:
			if _size[i] > 0.0:
				landed += 1
				if impact_sink.is_valid():
					impact_sink.call(_hit_point[i], _size[i], velocity_at(i, _hit[i]))
			_remove(i)
			continue
		i += 1


## Barre la cuerda desde ahora hasta pasado el suelo plano y anota el golpe (sin golpe, se descarta).
func _aim(i: int) -> void:
	var t_from := _check[i]
	var t_to := _land[i] + OVERSHOOT_SECONDS
	var a := position_at(i, t_from)
	var b := position_at(i, t_to)
	if solids == null:
		_hit[i] = _land[i]
		_hit_point[i] = position_at(i, _land[i])
		return
	var hit := solids.fly(a, b - a)
	if solids.hit_normal == Vector3.ZERO:
		# Cayó fuera de lo sólido (borde del mapa): se quita sin bocanada.
		_hit[i] = _age
		_size[i] = 0.0
		return
	var frac := clampf(a.distance_to(hit) / maxf(a.distance_to(b), 0.001), 0.0, 1.0)
	_hit[i] = maxf(lerpf(t_from, t_to, frac), _age)
	_hit_point[i] = hit


func position_at(i: int, t: float) -> Vector3:
	var dt := t - _spawn[i]
	return _p0[i] + _v0[i] * dt + Vector3.DOWN * (0.5 * GRAVITY * dt * dt)


func velocity_at(i: int, t: float) -> Vector3:
	return _v0[i] + Vector3.DOWN * (GRAVITY * (t - _spawn[i]))


func _remove(i: int) -> void:
	var last := _p0.size() - 1
	_p0[i] = _p0[last]
	_v0[i] = _v0[last]
	_size[i] = _size[last]
	_spawn[i] = _spawn[last]
	_check[i] = _check[last]
	_land[i] = _land[last]
	_hit[i] = _hit[last]
	_hit_point[i] = _hit_point[last]
	_p0.resize(last)
	_v0.resize(last)
	_size.resize(last)
	_spawn.resize(last)
	_check.resize(last)
	_land.resize(last)
	_hit.resize(last)
	_hit_point.resize(last)

class_name RifleSteps
extends RefCounted

## D114: cuánto se mueve el fusil de un fotograma al siguiente respecto al soldado que lo
## lleva. Un salto (el fusil que «se teletransporta» al hombro) da un paso grande.
## Solo compara fotogramas en que el nodo del soldado no se movió ni giró: el fusil
## (`top_level`) sigue a su montaje un fotograma después que el nodo, y con el soldado en
## marcha la medida daría saltos que en pantalla no hay. Hacen falta dos fotogramas quietos
## seguidos: el que sigue a un giro aún arrastra el retraso.

const STILL_DISTANCE: float = 0.005
const STILL_DEGREES: float = 0.5
const JUMP_DISTANCE: float = 0.06
const JUMP_DEGREES: float = 10.0

var frames: int = 0
var max_step: float = 0.0
var max_turn: float = 0.0
## Dónde se dio el paso más grande (lo que pasa `label` en ese fotograma).
var worst: String = ""
## Fotogramas con un paso de más de JUMP_DISTANCE o JUMP_DEGREES (para el registro). Un
## movimiento rápido de las manos llega a unos 3,5 m/s (0,06 m por fotograma a 60); los
## saltos que se veían eran de 0,2 a 1 m y de 30 a 136°.
var jumps: Array[String] = []
var _previous: Transform3D
var _previous_soldier: Transform3D
var _has_previous: bool = false
var _previous_still: bool = false


func add(soldier: Soldier, prop: WeaponProp, label: String = "") -> void:
	var local := soldier.global_transform.affine_inverse() * prop.global_transform
	var body := soldier.global_transform
	var still_now := _has_previous and body.origin.distance_to(_previous_soldier.origin) < STILL_DISTANCE \
		and rad_to_deg(body.basis.get_rotation_quaternion().angle_to(_previous_soldier.basis.get_rotation_quaternion())) < STILL_DEGREES
	var still := still_now and _previous_still
	_previous_still = still_now
	if still:
		var step := local.origin.distance_to(_previous.origin)
		var turn := rad_to_deg(_previous.basis.get_rotation_quaternion().angle_to(local.basis.get_rotation_quaternion()))
		if step > max_step:
			worst = "%s (%.3f m)" % [label, step]
		if step > JUMP_DISTANCE or turn > JUMP_DEGREES:
			jumps.append("%s: %.3f m, %.1f°" % [label, step, turn])
		max_step = maxf(max_step, step)
		max_turn = maxf(max_turn, turn)
		frames += 1
	_previous = local
	_previous_soldier = body
	_has_previous = true

class_name VehicleSideDoors
extends VehicleRamp

## JUG-291 (D554): puertas laterales de un vehículo (BTR-82A): una por costado, de dos hojas. Cumple la interfaz de
## VehicleRamp (`vehicle.ramp`): quien abre, cierra o espera no distingue. Cada puerta tiene su recorrido (0 cerrada …
## 1 abierta); primero abre la hoja de arriba (hacia adelante, tapa a quien baja) y después cae la de abajo, que queda
## de escalón. Qué puertas abre lo decide el modo: automático (las dos; bajo fuego, solo las que no dan al enemigo) o
## la que elija el jugador. `exit_frames` da por dónde se sale: origen al pie de la puerta y +Z hacia afuera.
## Abierta, su chapa no protege (VehicleDamageModel).
## JUG-295: sirve también para dos puertas traseras (BMP-2M): `out` del rig dice hacia dónde da cada una.

enum DoorMode { AUTO, LEFT, RIGHT, BOTH }

const MODE_NAMES: PackedStringArray = ["automático", "izquierda", "derecha", "las dos"]
const STATE_WORDS: PackedStringArray = ["cerradas", "abriendo", "abiertas", "cerrando"]
## Bajo fuego no se usa una puerta que mire al enemigo más que esto (coseno).
const THREAT_FACING: float = 0.25

var door_mode: int = DoorMode.AUTO
## Por puerta (orden del rig): recorrido y si está pedida abierta.
var amounts := PackedFloat32Array()
var wanted: Array[bool] = []
var _nodes: Array[Array] = []
var _rests: Array[Array] = []


func setup(owner_vehicle: TrackedVehicle) -> void:
	vehicle = owner_vehicle
	definition = owner_vehicle.definition
	rig = owner_vehicle.rig
	for door in rig.side_doors:
		amounts.append(0.0)
		wanted.append(false)
		var nodes: Array = []
		var rests: Array = []
		for leaf in door.leaves:
			var node := TrackedVehicle._model_node(owner_vehicle.model_root(), leaf.node_name)
			nodes.append(node)
			rests.append(node.transform if node != null else Transform3D.IDENTITY)
		_nodes.append(nodes)
		_rests.append(rests)


## El jugador elige por qué puerta (DoorMode). Con las puertas abiertas cambia enseguida.
func set_door_mode(mode: int) -> void:
	door_mode = clampi(mode, 0, MODE_NAMES.size() - 1)
	if state == State.OPEN or state == State.LOWERING:
		_choose()
		_set_state(State.LOWERING)


func mode_name() -> String:
	return MODE_NAMES[door_mode]


func open() -> bool:
	if state == State.OPEN or state == State.LOWERING:
		return false
	_choose()
	return super.open()


func close() -> bool:
	if state == State.CLOSED or state == State.RAISING:
		return false
	wanted.fill(false)
	return super.close()


func state_name() -> String:
	var word := STATE_WORDS[state]
	if state == State.CLOSED or state == State.RAISING or wanted.count(true) != 1:
		return word
	return "%s (%s)" % [word, "izquierda" if rig.side_doors[wanted.find(true)].side < 0 else "derecha"]


## Recorrido de la puerta pedida que va más atrasada (0–1).
func progress() -> float:
	var least := INF
	for i in amounts.size():
		if wanted[i]:
			least = minf(least, amounts[i])
	return least if least != INF else (0.0 if amounts.is_empty() else amounts[0])


## La puerta del costado `side` (−1 izquierda, +1 derecha) no está cerrada.
func is_side_open(side: int) -> bool:
	for i in amounts.size():
		if rig.side_doors[i].side == side and amounts[i] > 0.3:
			return true
	return false


## JUG-295: las puertas dan a los costados (false: a la parte de atrás, como una rampa).
func are_lateral() -> bool:
	return absf(rig.side_doors[0].out.x) > 0.5


## Salidas en uso (sistema del vehículo): las puertas pedidas; cerradas, las que se abrirían ahora.
func exit_frames() -> Array[Transform3D]:
	var use := wanted if wanted.has(true) else _pick()
	var list: Array[Transform3D] = []
	for i in rig.side_doors.size():
		if use[i]:
			list.append(frame_of(rig.side_doors[i]))
	return list


static func frame_of(door: VehicleRig.SideDoor) -> Transform3D:
	var out := door.out
	return Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), door.exit_point)


func physics_step(delta: float) -> void:
	if freeze or delta <= 0.0 or not is_moving():
		return
	var done := true
	for i in amounts.size():
		var seconds := definition.ramp_lower_seconds if wanted[i] else definition.ramp_raise_seconds
		var goal := 1.0 if wanted[i] else 0.0
		amounts[i] = move_toward(amounts[i], goal, delta / maxf(seconds, 0.05))
		done = done and amounts[i] == goal
	if done:
		_set_state(State.OPEN if wanted.has(true) else State.CLOSED)


func place_body(_delta: float) -> void:
	pass


## Gira las hojas (lo llama TrackedVehicle al dibujar).
func update_visual() -> void:
	for i in _nodes.size():
		for k in _nodes[i].size():
			var node: Node3D = _nodes[i][k]
			if node == null:
				continue
			var leaf := rig.side_doors[i].leaves[k]
			var t := smoothstep(0.0, 1.0, clampf((amounts[i] - leaf.start) / maxf(leaf.end - leaf.start, 0.01), 0.0, 1.0))
			node.transform = (_rests[i][k] as Transform3D) * Transform3D(Basis(leaf.axis, leaf.open_angle * t), Vector3.ZERO)


func _choose() -> void:
	wanted = _pick()


func _pick() -> Array[bool]:
	var use: Array[bool] = []
	var threat := Vector3.ZERO
	var group := vehicle.crew.dismount_group if vehicle.crew != null else null
	if door_mode == DoorMode.AUTO and group != null and group.under_fire():
		threat = GroundMath.flat(vehicle.global_transform.basis.inverse() * (group.threat_point - vehicle.global_position)).normalized()
	for door in rig.side_doors:
		match door_mode:
			DoorMode.LEFT:
				use.append(door.side < 0)
			DoorMode.RIGHT:
				use.append(door.side > 0)
			DoorMode.BOTH:
				use.append(true)
			_:
				use.append(threat.dot(door.out) <= THREAT_FACING)
	if not use.has(true):
		use.fill(true)
	return use

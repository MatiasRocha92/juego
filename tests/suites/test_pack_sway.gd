extends TestSuite

## JUG-344: la mochila es un objeto suelto (PackSway). Esqueleto mínimo: pecho, pack y pack_low.
## - PS-01: quieto y derecho no se mueve.
## - PS-02: al rebotar como corriendo se despega y vuelve; nunca pasa de los topes ni entra en la espalda.
## - PS-03: al frenar de golpe sigue moviéndose un rato y después se queda quieta.
## - PS-04: a 30 y a 120 cuadros por segundo hace casi lo mismo.
## - PS-05: un teletransporte no da latigazo.
## - PS-06: acostado boca abajo cede hacia la cabeza y se apoya en la espalda.

const SWAY: GDScript = preload("res://game/units/pack_sway.gd")

var _skeleton: Skeleton3D
var _sway: SkeletonModifier3D
var _out: float
var _in: float
var _up: float


func run() -> void:
	await _make()
	_play(func(_t: float) -> Transform3D: return Transform3D.IDENTITY, 1.0, 60)
	check(_worst() < 0.0005, "PS-01 quieta con el soldado quieto (%.5f m)" % _worst())

	await _make()
	_play(_run_path, 3.0, 60)
	check(_up > 0.008 and _out > 0.012, "PS-02 corriendo rebota (%.3f m) y se despega (%.3f m)" % [_up, _out])
	check(_up <= 0.0501 and _out <= 0.0851 and _in <= 0.0041, "PS-02 dentro de los topes (adentro %.4f m)" % _in)

	_play(func(_t: float) -> Transform3D: return _run_path(3.0), 0.15, 60)
	var after_stop: float = _worst()
	_play(func(_t: float) -> Transform3D: return _run_path(3.0), 2.5, 60)
	check(after_stop > 0.004 and _worst() < 0.001, "PS-03 al frenar sigue (%.4f m) y se asienta (%.5f m)" % [after_stop, _worst()])

	var peaks: Array[float] = []
	for fps: int in [30, 120]:
		await _make()
		_play(_run_path, 3.0, fps)
		peaks.append(_up)
	check(absf(peaks[0] - peaks[1]) < 0.012, "PS-04 igual a 30 y 120 cuadros (%.3f / %.3f m)" % [peaks[0], peaks[1]])

	await _make()
	_play(func(_t: float) -> Transform3D: return Transform3D.IDENTITY, 0.2, 60)
	_play(func(_t: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(40, 0, 9)), 0.2, 60)
	check(_worst() < 0.0005, "PS-05 sin latigazo al teletransportar")

	await _make()
	_play(func(_t: float) -> Transform3D: return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 3.0, 60)
	var now: PackedVector3Array = _sway.offsets()
	check(now[0].y > 0.005 and now[1].z > -0.001, "PS-06 boca abajo corre hacia la cabeza (%.3f m) y apoya" % now[0].y)
	_skeleton.free()


func _run_path(t: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.12 * sin(TAU * 1.4 * t)), Vector3(0.0, 0.035 * sin(TAU * 2.8 * t), 5.0 * t))


func _make() -> void:
	if is_instance_valid(_skeleton):
		_skeleton.free()
	_skeleton = Skeleton3D.new()
	for bone: Array in [["chest", Vector3(0, 1.30, 0), -1], ["pack", Vector3(0, 0.14, -0.19), 0], ["pack_low", Vector3(0, -0.17, 0), 1]]:
		var id: int = _skeleton.add_bone(bone[0])
		_skeleton.set_bone_parent(id, bone[2])
		_skeleton.set_bone_rest(id, Transform3D(Basis.IDENTITY, bone[1]))
		_skeleton.reset_bone_pose(id)
	_sway = SWAY.new()
	_skeleton.add_child(_sway)
	tree.root.add_child(_skeleton)
	await tree.process_frame                        # Godot le asigna el esqueleto un cuadro después
	await tree.process_frame
	_sway.active = false                            # desde acá la prueba lleva el tiempo
	_sway.reset()


func _play(path: Callable, seconds: float, fps: int) -> void:
	_out = 0.0
	_in = 0.0
	_up = 0.0
	for i: int in int(seconds * fps):
		_skeleton.global_transform = path.call(float(i + 1) / fps)
		_sway._process_modification_with_delta(1.0 / fps)
		var now: PackedVector3Array = _sway.offsets()
		_up = maxf(_up, absf(now[0].y))
		_out = maxf(_out, -now[1].z)
		_in = maxf(_in, maxf(now[0].z, now[1].z))


func _worst() -> float:
	var now: PackedVector3Array = _sway.offsets()
	return maxf(now[0].length(), now[1].length())

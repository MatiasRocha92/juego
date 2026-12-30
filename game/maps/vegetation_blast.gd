class_name VegetationBlast
extends Node

## JUG-276 (D538): la onda expansiva en la vegetación. Con cada explosión:
## - los árboles y el pasto se doblan al llegar la onda, vuelven y se quedan temblando (vegetation_wind.gdshaderinc);
## - los árboles cercanos sueltan hojas (LeafFall) y su copa queda más rala para siempre (`leaf_loss`), más cuanto más
##   cerca. Los que voltea la onda los sigue volteando FieldProps.
## - JUG-281 (D543): cuánto le hace a un árbol depende de la carga (`tree_power`). Una granada tumba el pasto, sacude las hojas
##   que tiene cerca y arranca algunas, pero no dobla el árbol; un 155 sí.
## Solo dibujo: no cambia cobertura ni vista.

const GROUP: StringName = &"vegetation_trees"
const LOSS: StringName = &"leaf_loss"
const MAX_BLASTS: int = 6
const LIFE_SECONDS: float = 5.0
## Alcance del empujón pleno: metros por raíz cúbica de los kg de explosivo.
const REACH_PER_KG: float = 6.5
const MIN_KG: float = 0.05
## Carga (kg) hasta la que un árbol entero no se mueve, y desde la que se dobla del todo.
const TREE_KG_NONE: float = 0.3
const TREE_KG_FULL: float = 5.0
## Con una carga chica: parte de las hojas que arranca y del alcance y la fuerza con que las sacude (1 con una grande).
const SMALL_LEAVES: float = 0.08
## Alcance (parte del de una grande) en que una carga chica arranca hojas, y de cuántos lugares de la copa sale el más cercano a ella.
const SMALL_STRIP: float = 0.8
const SMALL_PICKS: int = 5
const SMALL_REACH: float = 0.4
const SMALL_SHAKE: float = 0.55
## Hasta cuántos alcances pierde hojas un árbol, y cuántas suelta el que está al lado.
const LEAF_REACH: float = 2.4
const SHAKE_REACH: float = 1.6
const LEAVES_NEAR: int = 1100
const LEAVES_PER_BLAST: int = 3200
## Hojas que se arman por cuadro (sin esto, un 155 entre árboles daba un tirón).
const LEAVES_PER_FRAME: int = 160
const LOSS_NEAR: float = 0.75
const LOSS_MAX: float = 0.9

var leaves: LeafFall
## Materiales que reciben la onda: func() -> Array[ShaderMaterial].
var materials: Callable = Callable()
## Hojas por soltar en los próximos cuadros: [árbol, origen, alcance, cuántas, lugares entre los que elige].
var _jobs: Array = []
## [Vector4(x, z, edad, alcance)]
var blasts: Array[Vector4] = []
## La de cada una en los árboles: [Vector4(alto del centro, cuánto dobla el árbol, alcance en las hojas, fuerza)]
var tree_blasts: Array[Vector4] = []
var _rng := RandomNumberGenerator.new()


func setup(explosions: ExplosionService) -> void:
	explosions.exploded.connect(_on_exploded)


func _process(delta: float) -> void:
	_drop_pending(int(LEAVES_PER_FRAME * SolidField.effort() * SolidField.effort()))
	if blasts.is_empty():
		return
	for i in range(blasts.size() - 1, -1, -1):
		blasts[i].z += delta
		if blasts[i].z > LIFE_SECONDS:
			blasts.remove_at(i)
			tree_blasts.remove_at(i)
	_send()


func _exit_tree() -> void:
	# Los materiales de los árboles los comparten todas las escenas.
	blasts.clear()
	tree_blasts.clear()
	_send()


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if report.definition != null and report.definition.charge_kg >= MIN_KG:
		add_blast(report.origin, report.definition.charge_kg)


## Alcance (m) del empujón pleno de una carga.
static func reach_of(kg: float) -> float:
	return REACH_PER_KG * pow(kg, 1.0 / 3.0)


## Cuánto puede con un árbol entero (0–1), según la carga.
static func tree_power(kg: float) -> float:
	return smoothstep(log(TREE_KG_NONE), log(TREE_KG_FULL), log(kg))


func add_blast(origin: Vector3, kg: float) -> void:
	var reach := reach_of(kg)
	if blasts.size() >= MAX_BLASTS:
		blasts.pop_front()
		tree_blasts.pop_front()
	blasts.append(Vector4(origin.x, origin.z, 0.0, reach))
	var power := tree_power(kg)
	var near_reach := lerpf(SMALL_REACH, 1.0, power)
	tree_blasts.append(Vector4(origin.y, power, reach * SHAKE_REACH * near_reach, lerpf(SMALL_SHAKE, 1.0, power)))
	_send()
	var near: Array = []
	for node in get_tree().get_nodes_in_group(GROUP):
		var tree := node as MeshInstance3D
		var crown := tree.global_transform * Vector3(0.0, float(tree.mesh.get_meta("height")) * 0.6, 0.0)
		var side := float(tree.mesh.get_meta("crown_radius")) * tree.global_basis.get_scale().x
		var gap := maxf(crown.distance_to(origin) - side, 0.0)
		var closeness := 1.0 - gap / (reach * LEAF_REACH * lerpf(SMALL_STRIP, 1.0, power))
		if closeness > 0.0:
			near.append([closeness, tree, origin])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	# JUG-328: en una salva las hojas se reparten (entre el humo de varias no se distinguen y cada una cuesta).
	@warning_ignore("integer_division")
	var budget := LEAVES_PER_BLAST / blasts.size()
	for entry: Array in near:
		budget = _strip(entry[1], entry[2], entry[0], reach, budget, lerpf(SMALL_LEAVES, 1.0, power))


## Arranca hojas de un árbol (`share`: parte de las que arrancaría una carga grande); devuelve cuántas quedan para los demás.
func _strip(tree: MeshInstance3D, origin: Vector3, closeness: float, reach: float, budget: int, share: float) -> int:
	var before := loss_of(tree)
	var after := minf(before + LOSS_NEAR * closeness * closeness * share, maxf(LOSS_MAX, before))
	set_loss(tree, after)
	if leaves == null:
		return budget
	# Un árbol ya pelado suelta menos.
	var count := mini(roundi(LEAVES_NEAR * share * pow(closeness, 1.5) * (1.0 - before) * TreeBreaker.leaves_left(tree)), budget)
	if count > 0:
		_jobs.append([tree, origin, reach, count, roundi(lerpf(1.0, SMALL_PICKS, 1.0 - share))])
	return budget - count


func pending() -> int:
	return _jobs.reduce(func(total: int, job: Array) -> int: return total + int(job[3]), 0)


func _drop_pending(most: int) -> void:
	while most > 0 and not _jobs.is_empty():
		var job: Array = _jobs[0]
		var count := mini(job[3], most)
		if is_instance_valid(job[0]) and (job[0] as Node).is_inside_tree():
			_drop(job[0], job[1], job[2], count, job[4])
		most -= count
		job[3] -= count
		if job[3] <= 0:
			_jobs.pop_front()


func _drop(tree: MeshInstance3D, origin: Vector3, reach: float, count: int, picks: int) -> void:
	var mesh := tree.mesh
	var height := float(mesh.get_meta("height"))
	var low := float(mesh.get_meta("crown_low"))
	var radius := float(mesh.get_meta("crown_radius"))
	var look: Array = tree.get_meta(&"litter", [0, Color(0.2, 0.3, 0.1)])
	if leaves.drop_crown(tree.global_transform, origin, reach, count, picks, Vector3(low, height, radius), look[0], look[1]):
		return
	for i in count:
		var from := Vector3.INF
		for pick in picks:
			var angle := _rng.randf() * TAU
			var up := _rng.randf()
			var wide := radius * sqrt(_rng.randf()) * sin(PI * clampf(up * 0.8 + 0.12, 0.0, 1.0))
			var spot := tree.global_transform * Vector3(cos(angle) * wide, lerpf(low, height, up), sin(angle) * wide)
			if pick == 0 or spot.distance_squared_to(origin) < from.distance_squared_to(origin):
				from = spot
		var away := from - origin
		var far := maxf(away.length(), 1.0)
		var push := minf(1.0, pow(reach / far, 1.5))
		var speed := away / far * push * _rng.randf_range(5.0, 20.0) + Vector3(_rng.randfn(0.0, 0.9), _rng.randfn(0.4, 0.8), _rng.randfn(0.0, 0.9))
		# La mayoría sale con la onda; el resto se desprende después.
		var delay := far / 340.0 + (0.0 if _rng.randf() < 0.65 else _rng.randf_range(0.1, 3.5))
		var color: Color = look[1]
		if _rng.randf() < 0.2:
			color = color.lerp(Color(0.42, 0.33, 0.12), _rng.randf_range(0.3, 0.9))
		leaves.drop(from, speed, delay, _rng.randf_range(0.1, 0.22), look[0], color, _rng.randf())


static func loss_of(tree: MeshInstance3D) -> float:
	return float(tree.get_meta(LOSS, 0.0))


static func set_loss(tree: MeshInstance3D, value: float) -> void:
	tree.set_meta(LOSS, value)
	tree.set_instance_shader_parameter(LOSS, value)


## Para «Guardar el campo»: id del árbol -> hojas perdidas (0–1).
func capture() -> Dictionary:
	var saved := {}
	for node in get_tree().get_nodes_in_group(GROUP):
		var tree := node as MeshInstance3D
		if loss_of(tree) > 0.0:
			saved[str(tree.get_meta(&"item_id", ""))] = snappedf(loss_of(tree), 0.01)
	return saved


func restore(saved: Dictionary) -> void:
	for node in get_tree().get_nodes_in_group(GROUP):
		var tree := node as MeshInstance3D
		set_loss(tree, float(saved.get(str(tree.get_meta(&"item_id", "")), 0.0)))


func _send() -> void:
	if not materials.is_valid():
		return
	var data := PackedVector4Array(blasts)
	data.resize(MAX_BLASTS)
	var tree_data := PackedVector4Array(tree_blasts)
	tree_data.resize(MAX_BLASTS)
	for material: ShaderMaterial in materials.call():
		material.set_shader_parameter("blast_count", blasts.size())
		material.set_shader_parameter("blasts", data)
		material.set_shader_parameter("blast_trees", tree_data)

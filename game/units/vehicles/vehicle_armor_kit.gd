class_name VehicleArmorKit
extends RefCounted

## JUG-336 (D650): blindaje añadido de un vehículo (ladrillos reactivos, rejas, escudos), en una escena aparte del modelo:
## `VehicleDefinition.armor_kit_path`. Cada nodo de primer nivel lleva el nombre del nodo del vehículo del que cuelga su
## contenido («Hull», «Turret»…), con las piezas en el sistema del modelo y la torreta a 0°. No cambia la colisión (se arma
## con el modelo solo). Como cuelga del casco y de la torreta, se embarra, se quema y vuela con ellos.
##
## JUG-337 (D651): se rompe por piezas y solo con explosiones (`apply_blast`), nunca con proyectiles. La segunda UV de la
## malla trae el número de cada pieza suelta (x = (n + 0,5) / PIECE_SCALE; 0 = fija). En una malla maciza la pieza es un
## ladrillo: se suelta entero y cae. En una calada (OPEN_PREFIX: rejas, varillas) es un tramo de barra: cerca de la
## explosión se corta y sale volando; alrededor, la barra se dobla hacia adentro y queda doblada. Una malla con el nombre de
## una placa del rig («plate_left_mid») pierde los ladrillos que le queden cuando esa placa se cae.
##
## JUG-339 (D653): protege.
## - Rejas y jaulas: un cohete o misil en vuelo las toca (`screen_hit`, barra por barra; una reja con un hueco ya no para
##   nada). O lo aplastan sin que detone (`screen_stops`), o detona ahí y el chorro cruza el aire hasta la chapa perdiendo
##   penetración (`jet`). Cada panel (y de la segunda UV) acumula daño y se desprende entero.
## - Ladrillos: el chorro de una carga hueca que toca uno lo hace explotar (`brick_hit`, `detonate_brick`) y le quita
##   ERA_MM; una carga en tándem casi no lo nota. Las balas y los cañones no los encienden.
## - Las explosiones dejan hollín en lo que queda alrededor (color por vértice).

## Las piezas caladas (rejas, varillas) empiezan así: ni chispas ni marcas las buscan (VehicleVisibleSurface).
const OPEN_PREFIX: String = "Open"
const GROUP: StringName = &"armor_kit"
const PIECE_SCALE: float = 2048.0
## Menos carga que esto (kg) no suelta nada: los proyectiles HE de 25 y 30 mm (0,03–0,05 kg) y las granadas de 30 y 40 mm.
const MIN_CHARGE_KG: float = 0.15
## Hasta dónde suelta ladrillos una explosión: BRICK_REACH_M · kg^BRICK_POWER (0,5 kg: 0,43 m, dos o tres; 2,2 kg: 1 m;
## 10,8 kg: 2,4 m).
const BRICK_REACH_M: float = 0.64
const BRICK_POWER: float = 0.56
## Distancias escaladas (m / kg^⅓) a las que se corta una barra y a las que se dobla.
const CUT_SCALED: float = 0.40
const BEND_SCALED: float = 1.5
## Cuánto se dobla una barra pegada a la explosión (m) y el tope acumulado (no entra en el casco).
const BEND_M: float = 0.34
const BEND_MAX_M: float = 0.38
## Cuerpos sueltos por explosión: los demás ladrillos caen juntos en uno de ellos.
const MAX_BODIES: int = 8
const BRICK_MASS_KG: float = 18.0
## La onda de una carga hueca chica apenas suelta lo que toca: su energía va en el chorro.
const SHAPED_REACH: float = 0.3
## Explotan (no solo se sueltan) los ladrillos que quedan dentro de esta parte del alcance; como mucho, estos a la vez.
const BRICK_BURST_SHARE: float = 0.4
const MAX_BURSTS: int = 5
## Medio ancho del cohete: también toca el ladrillo de al lado de una rendija.
const BRICK_TOUCH_M: float = 0.045
## Penetración (mm RHA) que gasta un ladrillo contra un chorro, y la parte que queda contra una carga en tándem.
const ERA_MM: float = 530.0
const ERA_TANDEM: float = 0.1
## Probabilidad de que las barras aplasten el cohete sin que detone: rejas, mallas de alambre y misiles pesados.
const SLAT_STOP: float = 0.55
const NET_STOP: float = 0.35
const HEAVY_STOP: float = 0.08
const HEAVY_MM: float = 120.0
## El chorro que nace en la reja: penetración según los metros de aire hasta la chapa, y hasta dónde llega.
const JET_NEAR: float = 1.15
const JET_LOSS_PER_M: float = 0.4
const JET_MIN: float = 0.3
const JET_REACH_M: float = 4.5
## Hollín: radio (m / kg^⅓) y lo que queda del color en el centro.
const SOOT_SCALED: float = 1.15
const SOOT_BRICK_M: float = 0.85
const SOOT_DARK: float = 0.07
const PANEL_SCALE: float = 64.0
## Daño a un panel por explosión (1: se desprende) y la parte de barras perdidas que también lo suelta.
const PANEL_SCALED: float = 1.3
const PANEL_STRESS: float = 1.2
const PANEL_PUNCH: float = 0.35
const PANEL_GONE: float = 0.4
## Un panel suelto cae al costado del vehículo, no a través de él (m/s).
const PANEL_SIDE_SPEED: float = 3.6
const CAGE: String = "OpenCage"
## El cohete aplastado corta y dobla como una explosión de este kg^⅓.
const PUNCH_CUBE: float = 0.3


## Una malla del blindaje, separada en piezas. Los datos de lectura se comparten entre vehículos iguales.
class Piece:
	extends RefCounted
	var instance: MeshInstance3D
	var open: bool = false
	var shared: Dictionary = {}
	## Piezas que ya no están (número → true) y vértices de este vehículo (vacío: los de fábrica).
	var gone: Dictionary = {}
	var vertices := PackedVector3Array()
	## Explosiones por calcular en otro hilo ([origen local, kg^⅓, origen en el mundo, es golpe]) y la tarea en curso (−1: ninguna).
	var queue: Array[Array] = []
	## Hollín por vértice (vacío: limpio), daño por panel, paneles caídos y malla por rehacer.
	var colors := PackedColorArray()
	var stress: Dictionary = {}
	var gone_panels: Dictionary = {}
	var dirty: bool = false
	var task: int = -1

static var _shared: Dictionary = {}
## Los blindajes con partes caladas que hay en el mapa (los de vehículos que ya no están se quitan solos).
static var _live: Array[VehicleArmorKit] = []

var vehicle: TrackedVehicle
var pieces: Array[MeshInstance3D] = []
## Malla por nombre.
var linked: Dictionary = {}
var _parts: Array[Piece] = []
## Cuántas piezas volaron y cuántas barras se cortaron (pruebas).
var bricks_lost: int = 0
var bars_cut: int = 0
var bricks_burst: int = 0
var panels_lost: int = 0


## Cuelga el blindaje de `path` en `model` (recién armado, torreta a 0°); null si no hay.
static func attach(path: String, model: Node3D, owner_vehicle: TrackedVehicle) -> VehicleArmorKit:
	if path.is_empty() or model == null:
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("no se pudo abrir el blindaje %s" % path)
		return null
	var kit := VehicleArmorKit.new()
	kit.vehicle = owner_vehicle
	var source := scene.instantiate() as Node3D
	for group in source.get_children():
		var target := TrackedVehicle._model_node(model, String(group.name))
		if target == null:
			push_warning("%s: el vehículo no tiene «%s»" % [path, group.name])
			continue
		var to_target := VehicleRig._relative_transform(model, target).affine_inverse()
		for node in group.get_children():
			var instance := node as MeshInstance3D
			if instance == null:
				continue
			var at := to_target * instance.transform
			group.remove_child(instance)
			instance.owner = null
			instance.add_to_group(GROUP)
			target.add_child(instance)
			instance.transform = at
			kit.pieces.append(instance)
			kit.linked[String(instance.name)] = instance
			var part := Piece.new()
			part.instance = instance
			part.open = String(instance.name).begins_with(OPEN_PREFIX)
			part.shared = _split(instance.mesh)
			kit._parts.append(part)
	source.free()
	_live.append(kit)
	return kit


## Separa una malla en sus piezas (una vez por recurso): triángulos, centro y cara de cada una.
static func _split(mesh: Mesh) -> Dictionary:
	var key := mesh.get_instance_id()
	if _shared.has(key):
		return _shared[key]
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tags: Variant = arrays[Mesh.ARRAY_TEX_UV2]
	var lists: Dictionary = {}
	var panels: Dictionary = {}
	if tags != null:
		for t in indices.size() / 3:
			var tag := (tags as PackedVector2Array)[indices[t * 3]]
			var id := floori(tag.x * PIECE_SCALE)
			# glTF guarda la y al revés que Blender.
			var panel := floori((1.0 - tag.y) * PANEL_SCALE)
			if panel > 0:
				if not panels.has(panel):
					panels[panel] = {"triangles": [], "ids": {}, "box": AABB(vertices[indices[t * 3]], Vector3.ZERO)}
				var info: Dictionary = panels[panel]
				(info["triangles"] as Array).append(t)
				if id > 0:
					info["ids"][id] = true
				for k in 3:
					info["box"] = (info["box"] as AABB).expand(vertices[indices[t * 3 + k]])
			if id > 0:
				if not lists.has(id):
					lists[id] = []
				(lists[id] as Array).append(t)
	var found: Dictionary = {}
	for id: int in lists:
		var triangles := PackedInt32Array(lists[id] as Array)
		var box := AABB(vertices[indices[triangles[0] * 3]], Vector3.ZERO)
		for t in triangles:
			for k in 3:
				box = box.expand(vertices[indices[t * 3 + k]])
		# La cara de un ladrillo: la dirección de su mayor superficie, del lado de afuera (la base, pegada al casco, es
		# igual de grande y mira hacia adentro).
		var face := Vector3.ZERO
		var best := 0.0
		for t in triangles:
			var a := vertices[indices[t * 3]]
			var area := (vertices[indices[t * 3 + 1]] - a).cross(vertices[indices[t * 3 + 2]] - a).length()
			var n := normals[indices[t * 3]]
			if area > best:
				best = area
				face = n if n.dot(box.get_center()) >= 0.0 else -n
		found[id] = {"triangles": triangles, "center": box.get_center(), "box": box, "face": face}
	# El hollín va en el color de cada vértice.
	var material := mesh.surface_get_material(0)
	if material is BaseMaterial3D:
		material = material.duplicate() as Material
		(material as BaseMaterial3D).vertex_color_use_as_albedo = true
		# Desde el principio: que el primer golpe no estrene material (tirón).
		mesh.surface_set_material(0, material)
	var data := {"mesh": mesh, "arrays": arrays, "pieces": found, "panels": panels, "material": material}
	_shared[key] = data
	return data


## Explosión de `charge_kg` en `origin` (mundo): suelta los ladrillos que tiene cerca y dobla o corta las rejas.
## Devuelve cuántos ladrillos se fueron. Las rejas (miles de vértices) se calculan en otro hilo y cambian un par de cuadros
## después; `flush` las espera.
func apply_blast(origin: Vector3, charge_kg: float, shaped: bool = false) -> int:
	if charge_kg < MIN_CHARGE_KG:
		return 0
	var cube := pow(charge_kg, 1.0 / 3.0)
	var falling: Array[Array] = []
	var bursts: Array[Array] = []
	var lost := 0
	for part in _parts:
		if not is_instance_valid(part.instance) or not part.instance.is_inside_tree():
			continue
		var local := part.instance.global_transform.affine_inverse() * origin
		var brick_reach := BRICK_REACH_M * pow(charge_kg, BRICK_POWER) * (SHAPED_REACH if shaped else 1.0)
		var reach := cube * BEND_SCALED if part.open else maxf(brick_reach, cube * SOOT_SCALED)
		if not part.instance.get_aabb().grow(reach).has_point(local):
			continue
		if part.open:
			part.queue.append([local, cube, origin, false])
			_next_open(part)
			continue
		var out: Array[int] = []
		var all: Dictionary = part.shared["pieces"]
		for id: int in all:
			if part.gone.has(id):
				continue
			var info: Dictionary = all[id]
			var box: AABB = info["box"]
			# Desde el punto más cercano del ladrillo: el que toca la explosión se va aunque su centro quede lejos.
			var gap := (local.clamp(box.position, box.end) - local).length()
			var center: Vector3 = info["center"]
			var near := minf(gap + 0.12, local.distance_to(center))
			if near >= brick_reach:
				continue
			# Una explosión del otro lado del vehículo no lo alcanza.
			if (local - center).dot(info["face"]) < -0.25:
				continue
			out.append(id)
			if near < brick_reach * BRICK_BURST_SHARE and bursts.size() < MAX_BURSTS:
				bursts.append([part, id])
			else:
				falling.append([part, id])
		for id in out:
			part.gone[id] = true
		lost += out.size()
		bricks_lost += out.size()
		_soot(part, local, cube * SOOT_SCALED)
		_dirty(part)
	for k in bursts.size():
		_burst(bursts[k][0], bursts[k][1], 0.03 * k)
	_throw(falling, origin, cube)
	return lost


## Espera a que las rejas terminen de doblarse (pruebas y guardado).
func flush() -> void:
	for part in _parts:
		if part.dirty:
			_rebuild(part)
		while part.task >= 0:
			_finish_open(part)


func _next_open(part: Piece) -> void:
	if part.task >= 0 or part.queue.is_empty():
		return
	var job: Array = part.queue.pop_front()
	part.task = WorkerThreadPool.add_task(_work_open.bind(part, job), false, "rejas dobladas")
	part.set_meta(&"job", job)


## En otro hilo: qué tramos se cortan, cómo queda doblada la malla y sus arreglos. Solo toca datos de `part`, que nadie más
## usa hasta que termina.
func _work_open(part: Piece, job: Array) -> void:
	var local: Vector3 = job[0]
	var cube: float = job[1]
	var out: Array[int] = []
	var all: Dictionary = part.shared["pieces"]
	for id: int in all:
		if not part.gone.has(id) and local.distance_to(all[id]["center"]) < cube * CUT_SCALED:
			out.append(id)
	var punch: bool = job[3]
	_bend(part, local, cube)
	if not punch:
		_soot(part, local, cube * SOOT_SCALED)
	for id in out:
		part.gone[id] = true
	var fallen: Array[Array] = []
	for panel in _loose_panels(part, local, cube, punch):
		fallen.append([panel, _panel_arrays(part, panel)])
		part.gone_panels[panel] = true
		for id: int in part.shared["panels"][panel]["ids"]:
			part.gone[id] = true
	job.append(out)
	job.append(_arrays_now(part))
	job.append(fallen)
	_finish_open.call_deferred(part)


## De vuelta en el hilo principal: cambia la malla y suelta los tramos cortados.
func _finish_open(part: Piece) -> void:
	if part.task < 0 or not part.has_meta(&"job"):
		return
	WorkerThreadPool.wait_for_task_completion(part.task)
	part.task = -1
	var job: Array = part.get_meta(&"job")
	part.remove_meta(&"job")
	if not is_instance_valid(part.instance):
		part.queue.clear()
		return
	_put_mesh(part, job[5])
	var falling: Array[Array] = []
	for id: int in job[4]:
		falling.append([part, id])
	bars_cut += falling.size()
	_throw(falling, job[2], job[1])
	for entry: Array in job[6]:
		panels_lost += 1
		_drop_panel(part, entry[0], entry[1], job[2], job[1])
	_next_open(part)


## En otro hilo: suma el daño a cada panel y devuelve los que se sueltan. De una jaula, si se va el techo o dos paños, se va
## todo lo que cuelga.
static func _loose_panels(part: Piece, local: Vector3, cube: float, punch: bool) -> Array[int]:
	var out: Array[int] = []
	var panels: Dictionary = part.shared["panels"]
	for panel: int in panels:
		if part.gone_panels.has(panel):
			continue
		var info: Dictionary = panels[panel]
		var box: AABB = info["box"]
		var gap := (local.clamp(box.position, box.end) - local).length()
		var add := (PANEL_PUNCH if gap < 0.15 else 0.0) if punch else maxf(0.0, 1.0 - gap / (cube * PANEL_SCALED)) * cube * PANEL_STRESS
		if add <= 0.0:
			continue
		part.stress[panel] = float(part.stress.get(panel, 0.0)) + add
		var missing := 0
		for id: int in info["ids"]:
			missing += 1 if part.gone.has(id) else 0
		if float(part.stress[panel]) >= 1.0 or missing > (info["ids"] as Dictionary).size() * PANEL_GONE:
			out.append(panel)
	if String(part.instance.name) == CAGE and not out.is_empty() and (out.has(1) or out.size() + part.gone_panels.size() >= 2):
		for panel: int in panels:
			if not part.gone_panels.has(panel) and not out.has(panel):
				out.append(panel)
	return out


## Los arreglos de un panel suelto: comparte los vértices, con los triángulos que le quedan.
static func _panel_arrays(part: Piece, panel: int) -> Array:
	var arrays := _arrays_now(part)
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for t: int in part.shared["panels"][panel]["triangles"]:
		if all[t * 3] != all[t * 3 + 1]:
			kept.append(all[t * 3])
			kept.append(all[t * 3 + 1])
			kept.append(all[t * 3 + 2])
	arrays[Mesh.ARRAY_INDEX] = kept
	return arrays


func _drop_panel(part: Piece, panel: int, arrays: Array, origin: Vector3, cube: float) -> void:
	var parent := _debris_parent()
	if parent == null or (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var box: AABB = part.shared["panels"][panel]["box"]
	var body := _loose_body(part, mesh, box, 45.0, 1.1, origin, cube, parent)
	var inv := vehicle.global_transform.affine_inverse()
	var at := inv * body.global_position
	var side := signf(at.x) if absf(at.x) > 0.6 else -signf((inv * origin).x - at.x)
	var out := Vector3(side if side != 0.0 else 1.0, 0.0, 0.0)
	if absf(at.x) < 0.6 and at.z > 2.2:
		out = Vector3.BACK
	body.linear_velocity = vehicle.linear_velocity + vehicle.global_transform.basis * out * PANEL_SIDE_SPEED * randf_range(0.9, 1.3) + Vector3.UP * randf_range(1.0, 2.2)


## Tizna los vértices de `part` alrededor de `local` (en el sistema de la malla), a manchas.
static func _soot(part: Piece, local: Vector3, radius: float) -> void:
	var rest: PackedVector3Array = part.shared["arrays"][Mesh.ARRAY_VERTEX]
	if part.colors.is_empty():
		part.colors.resize(rest.size())
		part.colors.fill(Color.WHITE)
	for i in rest.size():
		var d := rest[i].distance_to(local)
		if d >= radius:
			continue
		var blot := 1.0 + 0.22 * sin(rest[i].x * 23.0 + rest[i].y * 31.0) + 0.18 * sin(rest[i].z * 19.0 - rest[i].y * 13.0)
		var s := smoothstep(1.0, 0.25, d / radius / blot)
		var c := part.colors[i] * lerpf(1.0, SOOT_DARK, s)
		part.colors[i] = Color(maxf(c.r, 0.03), maxf(c.g, 0.03), maxf(c.b, 0.03))


## La malla se rehace una vez al final del cuadro, aunque le peguen varias cosas.
func _dirty(part: Piece) -> void:
	if not part.dirty:
		part.dirty = true
		_rebuild_later.call_deferred(part)


func _rebuild_later(part: Piece) -> void:
	if part.dirty and is_instance_valid(part.instance):
		_rebuild(part)


## Lo primero calado (reja, jaula) que toca algo de `half_width` m de radio que va de `from` a `to` (mundo). `skip`: el
## vehículo que disparó. {"kit", "part", "point"} o vacío.
static func screen_hit(from: Vector3, to: Vector3, half_width: float, skip: RID = RID()) -> Dictionary:
	var best: Dictionary = {}
	var nearest := INF
	var i := 0
	while i < _live.size():
		var kit := _live[i]
		if not is_instance_valid(kit.vehicle):
			_live.remove_at(i)
			continue
		i += 1
		if not kit.vehicle.is_inside_tree() or kit.vehicle.get_rid() == skip:
			continue
		var reach := kit.vehicle.definition.hull_length + 2.0
		if Geometry3D.get_closest_point_to_segment(kit.vehicle.global_position, from, to).distance_squared_to(kit.vehicle.global_position) > reach * reach:
			continue
		for part in kit._parts:
			if not part.open or not is_instance_valid(part.instance) or not part.instance.is_visible_in_tree():
				continue
			var xf := part.instance.global_transform
			var inv := xf.affine_inverse()
			var a := inv * from
			var b := inv * to
			if not part.instance.get_aabb().grow(half_width).intersects_segment(a, b):
				continue
			var all: Dictionary = part.shared["pieces"]
			for id: int in all:
				if part.gone.has(id):
					continue
				var at: Variant = (all[id]["box"] as AABB).grow(half_width).intersects_segment(a, b)
				if at == null:
					continue
				var d := a.distance_to(at)
				if d < nearest:
					nearest = d
					best = {"kit": kit, "part": part, "point": xf * (at as Vector3)}
	return best


## Si las barras de `screen` aplastan el proyectil antes de que forme el chorro.
static func screen_stops(screen: Dictionary, profile: ArmorPenetration, rng: RandomNumberGenerator) -> bool:
	if profile == null or profile.kind != ArmorPenetration.Kind.HEAT:
		return false
	var chance := HEAVY_STOP if profile.caliber_mm >= HEAVY_MM \
		else (NET_STOP if String((screen["part"] as Piece).instance.name) == CAGE else SLAT_STOP)
	return rng.randf() < chance


## El cohete aplastado (o que detona) rompe las barras que toca.
func punch(screen: Dictionary) -> void:
	if vehicle.damage_model != null and vehicle.damage_model.invulnerable:
		return
	var part: Piece = screen["part"]
	part.queue.append([part.instance.global_transform.affine_inverse() * (screen["point"] as Vector3), PUNCH_CUBE, screen["point"], true])
	_next_open(part)


## Detonó en la reja: el chorro sigue hacia `direction` y pega en lo que haya detrás. Devuelve el resultado del modelo de
## daño (vacío: no tocó un vehículo).
static func jet(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D, screen: Dictionary, direction: Vector3,
		profile: ArmorPenetration, travelled: float, source_id: String) -> Dictionary:
	var from: Vector3 = screen["point"]
	ray.from = from
	ray.to = from + direction * JET_REACH_M
	var hit := space.intersect_ray(ray)
	var target := TrackedVehicle.of_collider(hit["collider"]) if not hit.is_empty() else null
	if target == null or target.damage_model == null:
		return {}
	var gap := from.distance_to(hit["position"])
	var weaker := profile.duplicate() as ArmorPenetration
	weaker.penetration_near_mm *= clampf(JET_NEAR - JET_LOSS_PER_M * gap, JET_MIN, 1.0)
	weaker.penetration_far_mm = weaker.penetration_near_mm
	# Ya detonó: no puede patinar.
	weaker.ricochet_start_deg = 90.0
	weaker.ricochet_full_deg = 91.0
	weaker.standoff_m = gap
	return target.damage_model.resolve_ray_hit(hit, direction, weaker, travelled, source_id)


## El ladrillo que cruza un chorro que viene por `direction` y toca la chapa en `point` (mundo): [malla, número] o vacío.
func brick_hit(point: Vector3, direction: Vector3) -> Array:
	var best: Array = []
	var nearest := INF
	for part in _parts:
		if part.open or not is_instance_valid(part.instance) or not part.instance.is_inside_tree():
			continue
		var inv := part.instance.global_transform.affine_inverse()
		var a := inv * (point - direction * 0.9)
		var b := inv * (point + direction * 0.2)
		if not part.instance.get_aabb().grow(BRICK_TOUCH_M).intersects_segment(a, b):
			continue
		var all: Dictionary = part.shared["pieces"]
		for id: int in all:
			if part.gone.has(id):
				continue
			var at: Variant = (all[id]["box"] as AABB).grow(BRICK_TOUCH_M).intersects_segment(a, b)
			if at != null and a.distance_to(at) < nearest:
				nearest = a.distance_to(at)
				best = [part, id]
	return best


## El ladrillo `brick` explota: desaparece y tizna a los de alrededor.
func detonate_brick(brick: Array) -> void:
	var part: Piece = brick[0]
	part.gone[brick[1]] = true
	bricks_lost += 1
	_burst(part, brick[1], 0.0)


## Fogonazo de un ladrillo y hollín alrededor (en todas las mallas macizas que alcance).
func _burst(part: Piece, id: int, delay: float) -> void:
	bricks_burst += 1
	var info: Dictionary = part.shared["pieces"][id]
	var xf := part.instance.global_transform
	var at := xf * (info["center"] as Vector3)
	for other in _parts:
		if not is_instance_valid(other.instance) or not other.instance.is_inside_tree() or other.open:
			continue
		var local := other.instance.global_transform.affine_inverse() * at
		if other.instance.get_aabb().grow(SOOT_BRICK_M).has_point(local):
			_soot(other, local, SOOT_BRICK_M)
			_dirty(other)
	var effects: Object = vehicle.damage_model.effects if vehicle.damage_model != null else null
	if effects == null or not is_instance_valid(effects) or not effects.has_method("era_burst"):
		return
	var show: Callable = effects.era_burst.bind(at, (xf.basis * (info["face"] as Vector3)).normalized())
	if delay <= 0.0:
		show.call()
	else:
		vehicle.get_tree().create_timer(delay, false, true).timeout.connect(show)


## Se cayó la placa `part_id`: caen los ladrillos que le quedaban (el casco queda como estaba).
func drop_all(part_id: String, push: Vector3) -> void:
	for part in _parts:
		if part.open or String(part.instance.name) != part_id:
			continue
		var falling: Array[Array] = []
		for id: int in part.shared["pieces"]:
			if not part.gone.has(id):
				part.gone[id] = true
				falling.append([part, id])
		if falling.is_empty():
			continue
		bricks_lost += falling.size()
		_dirty(part)
		_throw(falling, part.instance.global_transform * part.instance.get_aabb().get_center() - push.normalized() * 1.5, 0.6)


## ¿Le queda algún ladrillo a la malla `piece_name`?
func bricks_left(piece_name: String) -> int:
	for part in _parts:
		if String(part.instance.name) == piece_name:
			return (part.shared["pieces"] as Dictionary).size() - part.gone.size()
	return 0


## Todo como de fábrica (reparación de laboratorio).
func restore() -> void:
	for part in _parts:
		part.queue.clear()
	flush()
	for part in _parts:
		part.gone.clear()
		part.vertices = PackedVector3Array()
		part.colors = PackedColorArray()
		part.stress.clear()
		part.gone_panels.clear()
		part.instance.mesh = part.shared["mesh"]
	bricks_lost = 0
	bars_cut = 0
	bricks_burst = 0
	panels_lost = 0


## Dobla las barras hacia el lado contrario de la explosión, con caída suave; cada barra cede distinto.
static func _bend(part: Piece, local: Vector3, cube: float) -> void:
	var rest: PackedVector3Array = part.shared["arrays"][Mesh.ARRAY_VERTEX]
	if part.vertices.is_empty():
		part.vertices = rest.duplicate()
	var radius := BEND_SCALED * cube
	for i in part.vertices.size():
		var v := part.vertices[i]
		var away := v - local
		var d := away.length()
		if d >= radius:
			continue
		var f := 1.0 - d / radius
		# La fila de la barra (su alto) le cambia la fuerza: quedan onduladas y desparejas, no un hueco liso.
		var row := roundf(rest[i].y / 0.075)
		var uneven := 0.7 + 0.3 * sin(row * 2.4 + 1.3) + 0.18 * sin((rest[i].x + rest[i].z) * 9.0 + row * 1.7)
		var push := away / maxf(d, 0.05)
		push.y = push.y * 0.6 - 0.15
		var shift := v + push * BEND_M * minf(cube, 1.6) * f * f * uneven - rest[i]
		part.vertices[i] = rest[i] + shift.limit_length(BEND_MAX_M)


func _rebuild(part: Piece) -> void:
	part.dirty = false
	_put_mesh(part, _arrays_now(part))


## Los arreglos de la malla de este vehículo: sin las piezas que se fueron y con los vértices doblados.
static func _arrays_now(part: Piece) -> Array:
	var arrays: Array = (part.shared["arrays"] as Array).duplicate()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX].duplicate()
	for id: int in part.gone:
		for t: int in part.shared["pieces"][id]["triangles"]:
			indices[t * 3 + 1] = indices[t * 3]
			indices[t * 3 + 2] = indices[t * 3]
	for panel: int in part.gone_panels:
		for t: int in part.shared["panels"][panel]["triangles"]:
			indices[t * 3 + 1] = indices[t * 3]
			indices[t * 3 + 2] = indices[t * 3]
	arrays[Mesh.ARRAY_INDEX] = indices
	if not part.vertices.is_empty():
		arrays[Mesh.ARRAY_VERTEX] = part.vertices
	if not part.colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = part.colors
	return arrays


func _put_mesh(part: Piece, arrays: Array) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, part.shared["material"])
	part.instance.mesh = mesh
	if not part.open:
		VehicleVisibleSurface.add_mesh(mesh, [arrays])


## Los cuerpos que salen volando: `falling` es [[malla, número], …].
func _throw(falling: Array[Array], origin: Vector3, cube: float) -> void:
	var parent := _debris_parent()
	if falling.is_empty() or parent == null:
		return
	var count := mini(falling.size(), MAX_BODIES)
	for k in count:
		var group: Array[Array] = []
		if (falling[0][0] as Piece).open or falling.size() <= MAX_BODIES:
			# Tramos seguidos de la misma barra salen juntos.
			group = falling.slice(k * falling.size() / count, (k + 1) * falling.size() / count)
		else:
			group = [falling[k * falling.size() / count]]
		_body(group, origin, cube, parent)


func _debris_parent() -> Node3D:
	if vehicle == null or not vehicle.is_inside_tree():
		return null
	return vehicle.debris_parent if vehicle.debris_parent != null else vehicle.get_parent() as Node3D


func _body(group: Array[Array], origin: Vector3, cube: float, parent: Node3D) -> void:
	var part: Piece = group[0][0]
	var arrays: Array = part.shared["arrays"]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if part.vertices.is_empty() else part.vertices
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first: Vector3 = part.shared["pieces"][group[0][1]]["center"]
	var box := AABB()
	var any := false
	for entry in group:
		if entry[0] != part:
			continue
		var info: Dictionary = part.shared["pieces"][entry[1]]
		if (info["center"] as Vector3).distance_to(first) > 0.6:
			continue
		for t: int in info["triangles"]:
			for k in 3:
				var i := indices[t * 3 + k]
				tool.set_normal(normals[i])
				tool.set_uv(uvs[i])
				tool.set_color(part.colors[i] if not part.colors.is_empty() else Color.WHITE)
				if tangents.size() >= i * 4 + 4:
					tool.set_tangent(Plane(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2], tangents[i * 4 + 3]))
				tool.add_vertex(vertices[i])
				box = box.expand(vertices[i]) if any else AABB(vertices[i], Vector3.ZERO)
				any = true
	if not any:
		return
	_loose_body(part, tool.commit(), box, 2.0 if part.open else BRICK_MASS_KG, 3.0 if part.open else 1.6, origin, cube, parent)


## Un cuerpo suelto con `mesh` (en el sistema de la malla de `part`, ocupa `box`) que sale despedido.
func _loose_body(part: Piece, mesh: Mesh, box: AABB, mass: float, push: float, origin: Vector3, cube: float, parent: Node3D) -> RigidBody3D:
	var center := box.get_center()
	var body := RigidBody3D.new()
	body.name = "%sFallenArmor" % vehicle.name
	body.collision_layer = VehiclePartVisuals.DEBRIS_LAYER
	body.collision_mask = VehiclePartVisuals.DEBRIS_MASK
	body.mass = mass
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = part.shared["material"]
	visual.position = -center
	body.add_child(visual)
	var shape := BoxShape3D.new()
	# Un panel es fino y ancho: con más grosor no se cuela por el suelo.
	shape.size = box.size.max(Vector3.ONE * (0.04 if mass < 40.0 else 0.14))
	body.continuous_cd = mass >= 40.0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	var xf := part.instance.global_transform
	body.global_transform = Transform3D(xf.basis, xf * center)
	# Sale despedido hacia afuera del vehículo (rebota en el casco), con algo de suerte.
	var out := (body.global_position - vehicle.global_transform * Vector3(0.0, 1.3, 0.0)).normalized()
	var away := (body.global_position - origin).normalized()
	var speed := push * clampf(cube, 0.5, 2.2)
	body.linear_velocity = vehicle.linear_velocity + (out + away * 0.35 + Vector3.UP * 0.7) * speed * randf_range(0.7, 1.3)
	var spin := 6.0 if mass < 40.0 else 1.6
	body.angular_velocity = Vector3(randf_range(-spin, spin), randf_range(-spin, spin), randf_range(-spin, spin))
	if vehicle.part_visuals != null:
		vehicle.part_visuals.fallen_bodies.append(body)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = VehiclePartVisuals.FALLEN_SLEEP_SECONDS
	timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.autostart = true
	timer.timeout.connect(body.set.bind(&"freeze", true))
	body.add_child(timer)
	return body

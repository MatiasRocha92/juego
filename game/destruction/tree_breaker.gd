class_name TreeBreaker
extends Node

## JUG-277 (D539): quiebra los árboles por su esqueleto (TreeSkeleton). La onda de una explosión parte cada rama y cada tramo
## del tronco según lo gruesos que sean y lo cerca que estén: de lejos caen ramas chicas, más cerca las grandes, y al lado se
## parte el tronco y queda el tocón. Lo que cuelga del quiebre se va con él.
## - Lo que cae es un cuerpo físico de StructureService (los mismos límites, aplasta soldados, al quedar quieto es escombro que
##   tapa el paso, cubre y se guarda con el campo). Se dibuja con la misma malla del árbol, con los demás huesos ocultos.
## - JUG-278 (D540): nada queda en el aire. Lo que no se puede soltar por los límites no se parte (sigue unido a su rama), y un
##   árbol sin suelo debajo (cráter, trinchera) baja con él o cae entero.
## Escribe: `hidden_bones` de cada árbol y el alto de su forma de colisión. Hilo principal.

## Cayó algo grande en `point` (hojas y polvo al dar contra el suelo).
signal landed(point: Vector3, size: float)
## Se quebró algo: lo más grueso de este quiebre, su radio (m) y si es tronco.
signal cracked(point: Vector3, radius: float, trunk: bool)
## Un vehículo pasó por encima de un árbol caído.
signal crushed(point: Vector3)
## Un árbol entero cayó por quedarse sin suelo: `body` está por borrarse (`box`: donde estaba su tronco).
signal uprooted(body: StaticBody3D, box: AABB)

## Radio de madera (m) que parte 1 kg de explosivo a distancia escalada BREAK_Z (m/kg^(1/3)); crece al acercarse.
const BREAK_RADIUS: float = 0.021
const BREAK_Z: float = 6.5
const BREAK_POWER: float = 1.3
## JUG-281: una carga chica (hasta SMALL_KG: granadas, minas) solo parte ramitas; desde BIG_KG vale la cuenta entera.
const SMALL_KG: float = 0.2
const BIG_KG: float = 0.6
const SMALL_BREAK: float = 0.3
## No se parte más de esto por árbol ni por explosión (lo más grueso primero).
const MAX_CUTS: int = 9
const MAX_PIECES: int = 34
const MAX_TRUNK_CUTS: int = 2
const MAX_BOXES: int = 7
## Cuerpos en movimiento que las ramas dejan libres para troncos y edificios.
const DEBRIS_RESERVE: int = 20
## Suelo perdido bajo el árbol (m): hasta SINK_MIN no se nota (raíces enterradas); desde UPROOT cae entero.
const SINK_MIN: float = 0.12
const UPROOT: float = 0.8
## JUG-279: a esta distancia (m) de una pieza que cae, los árboles enteros tienen su tronco verdadero para chocar.
const SOLID_REACH: float = 18.0
const SOLID_RADIUS: float = 0.05
## JUG-280: alto al que queda aplastado lo que pisa un blindado (parte del que tenía) y cuánto tarda (s).
const FLAT: float = 0.2
const FLAT_SECONDS: float = 0.45
const FLAT_META: StringName = &"tree_flat"
## Volteado por un blindado: el giro (rad/s) sale de la velocidad del casco a esta altura (m).
const PUSH_HEIGHT: float = 1.4
const SOLID: StringName = &"TrunkSolid"
const WOOD_DENSITY: float = 750.0
const LEAF_MASS: float = 0.012
## Más fina que esto (m de radio), la rama caída no estorba el paso.
const BLOCK_RADIUS: float = 0.07
const LEAVES_ON_LANDING: int = 260
const CHIP_COLOR: Color = Color(0.55, 0.4, 0.24)

var service: StructureService
var leaves: LeafFall
var broken_trunks: int = 0
var broken_branches: int = 0
var _rng := RandomNumberGenerator.new()
## Pedazos que todavía puede soltar la explosión que se está resolviendo (la lleva FieldProps).
var pieces_left: int = MAX_PIECES
## True mientras FieldProps reparte una explosión; si no, el límite vuelve a empezar en cada paso.
var shared: bool = false
var _frame: int = -1
## JUG-330: la revisión rama por rama en C++; null: la de este guion.
var _tools: RefCounted = NativeCode.make(&"BlastTools")
## Troncos en el aire: [cuerpo, velocidad anterior].
var _falling: Array = []
## Zonas donde cambió el suelo, por revisar: [caja, pasos que faltan] (después de que la onda quiebre y el terreno se rehaga).
var _ground_boxes: Array = []


func setup(structure_service: StructureService, leaf_fall: LeafFall) -> void:
	service = structure_service
	leaves = leaf_fall
	_rng.seed = 277
	if _tools != null:
		_tools.call(&"seed", 277)


static func tree_of(body: Node) -> MeshInstance3D:
	var tree := body.get_node_or_null("Tree") as MeshInstance3D
	return tree if tree != null and tree.has_meta(TreeModels.MODEL_META) else null


## Parte de las hojas (0–1) que le queda por las ramas que perdió.
static func leaves_left(tree: MeshInstance3D) -> float:
	var mask := TreeModels.hidden(tree)
	if mask == Vector4i.ZERO:
		return 1.0
	var bones := TreeSkeleton.of(tree.mesh)
	var all := 0
	var left := 0
	for bone in bones.size():
		all += bones.leaves[bone]
		left += 0 if TreeSkeleton.is_hidden(mask, bone) else bones.leaves[bone]
	return float(left) / maxi(all, 1)


## Radio (m) de la madera que parte una carga a `distance` m.
static func breaking_radius(charge_kg: float, distance: float) -> float:
	var root := pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	return BREAK_RADIUS * lerpf(SMALL_BREAK, 1.0, smoothstep(SMALL_KG, BIG_KG, charge_kg)) * root * pow(BREAK_Z / maxf(distance / root, 0.5), BREAK_POWER)


## JUG-328: hasta qué distancia (m) una carga puede quebrar, con la mejor suerte, un tronco de THIN_TRUNK m de radio.
const THIN_TRUNK: float = 0.04
static func trunk_reach(charge_kg: float) -> float:
	var root := pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	return BREAK_Z * root * pow(breaking_radius(charge_kg, BREAK_Z * root) * 1.35 / THIN_TRUNK, 1.0 / BREAK_POWER)


## JUG-287: velocidad (m/s) del misil que atraviesa los árboles en la explosión que se está resolviendo (la pone FieldProps).
var carry: Vector3 = Vector3.ZERO
const CARRY_SHARE: float = 0.05
const CARRY_MASS: float = 25.0


## Explosión en `point` cerca del árbol `body`. Devuelve true si se partió el tronco.
func blast(body: StaticBody3D, point: Vector3, charge_kg: float) -> bool:
	var tree := tree_of(body)
	if tree == null or service == null:
		return false
	if not shared and _frame != Engine.get_physics_frames():
		_frame = Engine.get_physics_frames()
		pieces_left = MAX_PIECES
	var bones := TreeSkeleton.of(tree.mesh)
	var mask := TreeModels.hidden(tree)
	var scale := tree.global_basis.get_scale().x
	var local := tree.global_transform.affine_inverse() * point
	var found: Array = []
	# JUG-328: `breaking_radius` con lo que no cambia ya calculado (una salva revisa unas 80.000 ramas), y de cada rama se
	# descarta primero, sin raíces ni azar, la que está más lejos de lo que puede quebrar la carga.
	var from := bones.from
	var to := bones.to
	var radius := bones.radius
	var whole := mask == Vector4i.ZERO
	var root := pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	var power := breaking_radius(charge_kg, BREAK_Z * root)
	var reach := BREAK_Z * root / scale
	if _tools != null:
		found = Array(_tools.call(&"broken_bones", from, to, radius, mask, local, power, reach, 0.5 * root / scale, scale, BREAK_POWER) as PackedInt32Array)
		return not found.is_empty() and _break_found(body, bones, found, point, charge_kg)
	var thinnest := INF
	for bone in range(1, bones.size()):
		thinnest = minf(thinnest, radius[bone])
	# Más lejos que esto no se quiebra ni la más fina con la mejor suerte.
	var most := reach * pow(power * 1.35 / maxf(thinnest * scale, 0.0001), 1.0 / BREAK_POWER)
	var most_squared := most * most
	# El hueso 0 es el tocón: no se parte.
	for bone in range(1, bones.size()):
		if not whole and TreeSkeleton.is_hidden(mask, bone):
			continue
		var squared := Geometry3D.get_closest_point_to_segment(local, from[bone], to[bone]).distance_squared_to(local)
		if squared > most_squared:
			continue
		var strength := power * pow(reach / maxf(sqrt(squared), 0.5 * root / scale), BREAK_POWER)
		if radius[bone] * scale < strength * _rng.randf_range(0.65, 1.35):
			found.append(bone)
	return not found.is_empty() and _break_found(body, bones, found, point, charge_kg)


## De los huesos `found` que quebró la explosión, corta los que más importan.
func _break_found(body: StaticBody3D, bones: TreeSkeleton, found: Array, point: Vector3, charge_kg: float) -> bool:
	found.sort_custom(func(a: int, b: int) -> bool: return bones.radius[a] > bones.radius[b])
	var cuts := PackedInt32Array()
	var trunks := 0
	# Del tronco, el quiebre más bajo y a lo sumo otro.
	var trunk_bones := found.filter(func(b: int) -> bool: return bones.is_trunk(b))
	trunk_bones.sort()
	for bone: int in trunk_bones:
		if trunks == 0 or (trunks < MAX_TRUNK_CUTS and _rng.randf() < 0.3):
			cuts.append(bone)
			trunks += 1
	for bone: int in found:
		if cuts.size() >= MAX_CUTS:
			break
		if not bones.is_trunk(bone) and _rng.randf() < 0.8:
			cuts.append(bone)
	return cut(body, cuts, point, charge_kg)


## JUG-332: de lo que cae por una explosión, las ramas más finas que esta parte de lo que la carga quiebra ahí se deshacen, con
## todo lo que llevan: no caen. El tronco nunca.
const PULVERIZE: float = 0.6
var destroyed_bones: int = 0


## Lo que queda de `group` tras deshacer lo que alcanzó la explosión. Vacío: no queda nada.
func _survivors(tree: MeshInstance3D, bones: TreeSkeleton, group: PackedInt32Array, point: Vector3, charge_kg: float) -> PackedInt32Array:
	var local := tree.global_transform.affine_inverse() * point
	var scale := tree.global_basis.get_scale().x
	var gone := {}
	var left := PackedInt32Array()
	# Cada hueso viene después de su madre.
	for bone in group:
		if not bones.is_trunk(bone) and (gone.has(bones.parent[bone]) or bones.radius[bone] * scale < PULVERIZE * breaking_radius(charge_kg,
				Geometry3D.get_closest_point_to_segment(local, bones.from[bone], bones.to[bone]).distance_to(local) * scale)):
			gone[bone] = true
		else:
			left.append(bone)
	destroyed_bones += gone.size()
	return left


## Parte el árbol en los huesos `cuts` (primero los que más importan). Devuelve true si cayó el tronco.
func cut(body: StaticBody3D, cuts: PackedInt32Array, point: Vector3, charge_kg: float) -> bool:
	var tree := tree_of(body)
	var bones := TreeSkeleton.of(tree.mesh)
	var mask := TreeModels.hidden(tree)
	# Lo que no entra en los límites no se parte: sigue unido a su rama y, si ella cae, cae con ella.
	var room := StructureService.MAX_ACTIVE_DEBRIS - service.active_debris()
	var allowed := PackedInt32Array()
	for bone in cuts:
		var trunk := bones.is_trunk(bone)
		if room <= (0 if trunk else DEBRIS_RESERVE) or (pieces_left <= 0 and not trunk) or TreeSkeleton.is_hidden(mask, bone):
			continue
		allowed.append(bone)
		room -= 1
		pieces_left -= 1
	if allowed.is_empty():
		return false
	var owner := bones.owners(allowed)
	var groups := {}
	for bone in bones.size():
		if owner[bone] >= 0 and not TreeSkeleton.is_hidden(mask, bone):
			if not groups.has(owner[bone]):
				groups[owner[bone]] = PackedInt32Array()
			groups[owner[bone]].append(bone)
	_build_solids(body.global_position)
	var fell := false
	var gone := PackedInt32Array()
	var thickest := -1
	for start: int in groups:
		var group: PackedInt32Array = groups[start]
		var left := _survivors(tree, bones, group, point, charge_kg) if charge_kg > 0.0 else group
		if not left.is_empty():
			_drop(tree, start, left, point, charge_kg)
		gone.append_array(group)
		if thickest < 0 or (bones.is_trunk(start) and not bones.is_trunk(thickest)) or (bones.is_trunk(start) == bones.is_trunk(thickest) and bones.radius[start] > bones.radius[thickest]):
			thickest = start
		_chips(tree.global_transform * bones.from[start], bones.radius[start] * tree.global_basis.get_scale().x)
		if bones.is_trunk(start):
			fell = true
			broken_trunks += 1
		else:
			broken_branches += 1
	TreeModels.set_hidden(tree, TreeSkeleton.merge(mask, TreeSkeleton.mask_of(gone)))
	cracked.emit(tree.global_transform * bones.from[thickest], bones.radius[thickest] * tree.global_basis.get_scale().x, fell)
	if fell:
		_shorten(body, tree)
	return fell


## Avisa que cambió el suelo en `box`: en unos pasos se revisa qué quedó sin apoyo (árboles y escombros).
func ground_changed(box: AABB) -> void:
	_ground_boxes.append([box, 3])


## Cambió el suelo en `box` (cráter, trinchera): los árboles de ahí bajan con él o, si perdieron mucho, caen enteros.
## `quiet`: al cargar un campo (solo bajan).
func check_ground(box: AABB, quiet: bool = false) -> void:
	for node in get_tree().get_nodes_in_group(VegetationBlast.GROUP):
		var tree := node as MeshInstance3D
		var body := tree.get_parent() as StaticBody3D
		if body == null:
			continue
		var at := body.global_position
		if at.x < box.position.x or at.x > box.end.x or at.z < box.position.z or at.z > box.end.z:
			continue
		var lost: float = at.y - service.fragments.ground_height.call(at)
		if lost < SINK_MIN:
			continue
		if lost < UPROOT or quiet or service.active_debris() >= StructureService.MAX_ACTIVE_DEBRIS:
			body.global_position.y -= lost
			service.disturb(_trunk_box(body))
		else:
			_uproot(body, tree)


## Un árbol que perdió más hojas que esto (0–1) cayó por una explosión, no por una excavación: cae pelado.
const BLASTED_LOSS: float = 0.3
func _uproot(body: StaticBody3D, tree: MeshInstance3D) -> void:
	# Se inclina hacia donde el suelo está más bajo.
	var at := body.global_position
	var low := Vector3.ZERO
	var lowest := INF
	for i in 8:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
		var ground: float = service.fragments.ground_height.call(at + way * 1.5)
		if ground < lowest:
			lowest = ground
			low = way
	var blasted := VegetationBlast.loss_of(tree) > BLASTED_LOSS
	var piece := _pull_out(body, tree, at - low * 4.0)
	if blasted:
		for child in piece.get_children():
			if child is MeshInstance3D:
				TreeModels.strip(child as MeshInstance3D)


## Suelta el árbol entero (lo que le quede), con las raíces, y quita su cuerpo.
func _pull_out(body: StaticBody3D, tree: MeshInstance3D, from: Vector3) -> RigidBody3D:
	var bones := TreeSkeleton.of(tree.mesh)
	var left := PackedInt32Array()
	for bone in bones.size():
		if not TreeSkeleton.is_hidden(TreeModels.hidden(tree), bone):
			left.append(bone)
	var box := _trunk_box(body)
	_build_solids(body.global_position)
	var piece := _drop(tree, 0, left, from, 0.0)
	cracked.emit(body.global_position + Vector3.UP * 0.4, bones.radius[0] * tree.global_basis.get_scale().x, true)
	broken_trunks += 1
	uprooted.emit(body, box)
	body.get_parent().remove_child(body)
	body.queue_free()
	service.disturb(box)
	service.navigation_dirty.emit()
	return piece


## JUG-280: si `definition` puede voltear o aplastar `body` (árbol en pie, tocón o pedazo caído): blindado, y el árbol chico.
## Cuenta el árbol entero del que salió: un pedazo de árbol grande no se aplasta.
static func is_pushable(body: Node, definition: VehicleDefinition) -> bool:
	if definition == null or definition.push_tree_radius <= 0.0:
		return false
	for child in body.get_children():
		if child is MeshInstance3D and child.has_meta(TreeModels.MODEL_META):
			var tree := child as MeshInstance3D
			var model: Array = tree.get_meta(TreeModels.MODEL_META)
			var scale := tree.global_basis.get_scale() if tree.is_inside_tree() else tree.scale
			if body is StaticBody3D and tree.name == "Tree":
				return TreeSkeleton.of(tree.mesh).radius[0] * scale.x <= definition.push_tree_radius \
					and TreeModels.height_of(model[0], model[1]) * scale.y <= definition.push_tree_height
			# Lo caído puede estar aplastado: vale el ancho.
			var wide := maxf(scale.x, maxf(scale.y, scale.z))
			return TreeSkeleton.of(tree.mesh).radius[0] * wide <= definition.push_tree_radius \
				and TreeModels.height_of(model[0], model[1]) * wide <= definition.push_tree_height
	return false


## Un blindado que va a `velocity` (m/s, en el punto de contacto) voltea el árbol `body` hacia adelante, con raíces. No estorba
## después: soldados y vehículos le pasan por encima. Devuelve el peso (kg), o 0 si no hay lugar para otro cuerpo.
func push_over(body: StaticBody3D, velocity: Vector3) -> float:
	var tree := tree_of(body)
	if tree == null or service.active_debris() >= StructureService.MAX_ACTIVE_DEBRIS:
		return 0.0
	var way := Vector3(velocity.x, 0.0, velocity.z)
	var speed := way.length()
	way = way / speed if speed > 0.01 else Vector3.FORWARD
	var foot := body.global_position
	var piece := _pull_out(body, tree, foot - way * 4.0)
	piece.set_meta(&"rubble_small", true)
	var spin := clampf(speed / PUSH_HEIGHT, 0.7, 3.2)
	piece.angular_velocity = Vector3.UP.cross(way) * spin
	piece.linear_velocity = piece.angular_velocity.cross(piece.transform.origin - foot)
	piece.angular_damp = 0.3
	broken_trunks += 1
	return piece.mass


## Un blindado pasa por encima de `body` (árbol caído, moviéndose o ya quieto): queda aplastado contra el suelo y deja de tapar
## el paso. false si ya lo estaba o si todavía está cayendo.
func crush(body: PhysicsBody3D) -> bool:
	if body.has_meta(FLAT_META) or StructureService._is_upright(body):
		return false
	var branch: MeshInstance3D = null
	for child in body.get_children():
		if child.has_meta(TreeModels.MODEL_META):
			branch = child
	if branch == null:
		return false
	body.set_meta(FLAT_META, true)
	var ground: float = service.fragments.ground_height.call(body.global_position)
	var press := Transform3D(Basis.from_scale(Vector3(1.0, FLAT, 1.0)), Vector3(0.0, ground * (1.0 - FLAT), 0.0))
	var to_body := body.global_transform.affine_inverse()
	var start := branch.transform
	var target := to_body * press * branch.global_transform
	for child in body.get_children():
		if child is CollisionShape3D:
			# Las cajas bajan (sin deformarse: Jolt no admite cajas torcidas).
			var shape := child as CollisionShape3D
			var at := shape.global_position
			shape.global_position = Vector3(at.x, ground + (at.y - ground) * FLAT, at.z)
	var tween := branch.create_tween()
	tween.tween_method(func(t: float) -> void:
		branch.transform = Transform3D(Basis(start.basis.x.lerp(target.basis.x, t), start.basis.y.lerp(target.basis.y, t), start.basis.z.lerp(target.basis.z, t)),
			start.origin.lerp(target.origin, t)), 0.0, 1.0, FLAT_SECONDS)
	if body is StaticBody3D:
		service.make_passable(body as StaticBody3D)
	_shed(branch, LEAVES_ON_LANDING / 2)
	crushed.emit(body.global_position)
	return true


static func _trunk_box(body: StaticBody3D) -> AABB:
	var shape := body.get_node_or_null("Shape") as CollisionShape3D
	if shape == null:
		return AABB(body.global_position, Vector3.ONE)
	var size := (shape.shape as BoxShape3D).size
	return shape.global_transform * AABB(-size * 0.5, size)


## La colisión del tronco baja hasta el quiebre.
func _shorten(body: StaticBody3D, tree: MeshInstance3D) -> void:
	var shape := body.get_node_or_null("Shape") as CollisionShape3D
	if shape == null:
		return
	var bones := TreeSkeleton.of(tree.mesh)
	var top := 0.0
	for bone in bones.size():
		if bones.is_trunk(bone) and not TreeSkeleton.is_hidden(TreeModels.hidden(tree), bone):
			top = maxf(top, (tree.transform * bones.to[bone]).y)
	var box := (shape.shape as BoxShape3D).duplicate() as BoxShape3D
	# De aquí en más el tocón es lo que se ve: las piezas chocan con él (ver StructureService.STANDING_TREE).
	body.remove_meta(StructureService.STANDING_TREE)
	var solid := body.get_node_or_null(NodePath(SOLID))
	if solid != null:
		body.remove_child(solid)
		solid.queue_free()
	service.disturb(_trunk_box(body))
	if top < box.size.y:
		box.size.y = maxf(top, 0.2)
		shape.shape = box
		shape.position.y = box.size.y * 0.5


## El tronco verdadero (una caja por tramo, con su curva) de los árboles enteros cerca de `point`. Se arma la primera vez que
## algo cae cerca y queda con el árbol. Solo lo chocan las piezas de árbol: balas, vista, paso y cobertura siguen con «Shape».
func _build_solids(point: Vector3) -> void:
	for node in get_tree().get_nodes_in_group(VegetationBlast.GROUP):
		var tree := node as MeshInstance3D
		var body := tree.get_parent() as StaticBody3D
		if body == null or not body.has_meta(StructureService.STANDING_TREE) or body.global_position.distance_squared_to(point) > SOLID_REACH * SOLID_REACH \
				or body.has_node(NodePath(SOLID)):
			continue
		var bones := TreeSkeleton.of(tree.mesh)
		var solid := StaticBody3D.new()
		solid.name = SOLID
		solid.collision_layer = StructureService.TREE_TRUNK_LAYER
		solid.collision_mask = 0
		var scale := tree.scale.x
		for bone in bones.size():
			if not bones.is_trunk(bone) or bones.radius[bone] * scale < SOLID_RADIUS:
				continue
			var a := tree.transform * bones.from[bone]
			var b := tree.transform * bones.to[bone]
			var wide := (bones.radius[bone] + bones.tip_radius[bone]) * scale * 0.9
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(wide, a.distance_to(b), wide)
			shape.shape = box
			var up := (b - a).normalized()
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD).normalized()
			shape.transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)
			solid.add_child(shape)
		body.add_child(solid)


## Suelta como cuerpo físico los huesos `group`, que cuelgan de `start`.
func _drop(tree: MeshInstance3D, start: int, group: PackedInt32Array, point: Vector3, charge_kg: float) -> RigidBody3D:
	var bones := TreeSkeleton.of(tree.mesh)
	var trunk := bones.is_trunk(start)
	var xf := tree.global_transform
	var scale := xf.basis.get_scale().x
	# Centro de masa y peso.
	var center := Vector3.ZERO
	var mass := 0.0
	for bone in group:
		var part := bones.volume(bone) * pow(scale, 3.0) * WOOD_DENSITY + bones.leaves[bone] * LEAF_MASS
		center += (xf * ((bones.from[bone] + bones.to[bone]) * 0.5)) * part
		mass += part
	center /= maxf(mass, 0.001)
	var body := RigidBody3D.new()
	body.name = "TreePiece"
	body.collision_layer = StructureService.DEBRIS_LAYER
	body.collision_mask = StructureService.WORLD_LAYER | StructureService.SMALL_RUBBLE_LAYER | StructureService.TREE_TRUNK_LAYER
	body.mass = clampf(mass, 2.0, StructureService.MAX_BODY_MASS)
	# Las hojas frenan la caída y el giro.
	body.linear_damp = 0.12
	body.angular_damp = 0.9
	var place := Transform3D(xf.basis.orthonormalized(), center)
	var branch := TreeModels.piece(tree, group)
	branch.transform = place.affine_inverse() * xf
	body.add_child(branch)
	# Una caja por cada uno de los huesos más grandes.
	var big: Array = Array(group)
	big.sort_custom(func(a: int, b: int) -> bool: return bones.volume(a) > bones.volume(b))
	for bone: int in big.slice(0, MAX_BOXES):
		var a := branch.transform * bones.from[bone]
		var b := branch.transform * bones.to[bone]
		var along := b - a
		var long := along.length()
		if long < 0.05:
			continue
		# El primero no llega al quiebre: si no, nacería metido en el tocón.
		var gap := 0.12 if bone == start else 0.0
		if bone == start and not trunk:
			# Una rama nace en el eje de su madre: la caja empieza afuera de la madera.
			gap = minf(bones.radius[bones.parent[start]] * scale * 1.1 + 0.05, long * 0.7)
		var wide := clampf((bones.radius[bone] + bones.tip_radius[bone]) * scale * 0.95, 0.05, 1.2)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(wide, maxf(long - gap, 0.05), wide)
		shape.shape = box
		var up := along / long
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD).normalized()
		shape.transform = Transform3D(Basis(side, up, side.cross(up)), a + up * (gap + box.size.y * 0.5))
		body.add_child(shape)
	if bones.radius[start] * scale < BLOCK_RADIUS:
		body.set_meta(&"rubble_small", true)
	var away := center - point
	var far := maxf(away.length(), 0.6)
	var flat := Vector3(away.x, 0.0, away.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
	var push := pow(maxf(charge_kg, 0.0), 1.0 / 3.0) / far * 9.0
	# Las livianas salen volando; el tronco apenas se corre y se vuelca hacia afuera.
	var speed := clampf(push * clampf(0.05 / maxf(bones.radius[start] * scale, 0.01), 0.15, 1.6), 0.4, 11.0)
	body.linear_velocity = (flat + Vector3.UP * (0.12 if trunk else 0.4)).normalized() * speed
	# JUG-287: el misil que atraviesa el árbol arrastra lo que rompe (más, lo liviano).
	if carry != Vector3.ZERO:
		body.linear_velocity += carry * CARRY_SHARE * clampf(CARRY_MASS / body.mass, 0.12, 1.0) * _rng.randf_range(0.6, 1.2)
		if trunk:
			flat = GroundMath.flat(carry).normalized()
	body.angular_velocity = Vector3.UP.cross(flat) * _rng.randf_range(0.45, 0.8) if trunk \
		else Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * minf(speed * 0.4, 2.5)
	service.add_body(body, place, Color(0.3, 0.24, 0.17))
	var heavy := trunk or bones.radius[start] * scale > 0.06
	if heavy:
		_falling.append([body, 0.0])
	# El cuerpo entra a la escena cuando le toca el turno: recién ahí empieza.
	if charge_kg > 0.0:
		# JUG-332: la explosión se lleva las hojas de lo que arranca.
		TreeModels.strip(branch)
	branch.ready.connect(undress.bind(branch, UNDRESS_LATEST if heavy else 0.0), CONNECT_ONE_SHOT)
	return body


## JUG-331: lo caído pierde las hojas en UNDRESS_SECONDS y queda en tronco y ramas: lo liviano, desde que se quiebra; lo
## pesado, al dar contra el suelo (o a los UNDRESS_LATEST s, si se posó sin golpe).
const UNDRESS_SECONDS: float = 1.2
const UNDRESS_LATEST: float = 4.0
const UNDRESS_META: StringName = &"tree_undress"
func undress(branch: MeshInstance3D, wait: float) -> void:
	if TreeModels.is_stripped(branch) or not branch.is_inside_tree():
		return
	var before: Variant = branch.get_meta(UNDRESS_META) if branch.has_meta(UNDRESS_META) else null
	if before is Tween and (before as Tween).is_valid():
		(before as Tween).kill()
	var tween := branch.create_tween()
	branch.set_meta(UNDRESS_META, tween)
	if wait > 0.0:
		tween.tween_interval(wait)
	tween.tween_method(func(value: float) -> void: VegetationBlast.set_loss(branch, value), VegetationBlast.loss_of(branch), 1.0, UNDRESS_SECONDS)
	tween.tween_callback(TreeModels.strip.bind(branch))


## Astillas que saltan del quiebre.
func _chips(point: Vector3, radius: float) -> void:
	if leaves == null:
		return
	for i in clampi(roundi(radius * 160.0), 4, 40):
		var way := Vector3(_rng.randfn(), _rng.randf_range(0.0, 1.6), _rng.randfn()).normalized()
		leaves.drop(point + way * radius, way * _rng.randf_range(3.0, 12.0), 0.0, _rng.randf_range(0.1, 0.14 + radius), 2, CHIP_COLOR, _rng.randf())


func _physics_process(_delta: float) -> void:
	for i in range(_ground_boxes.size() - 1, -1, -1):
		_ground_boxes[i][1] -= 1
		if _ground_boxes[i][1] <= 0:
			var box: AABB = _ground_boxes[i][0]
			_ground_boxes.remove_at(i)
			service.disturb(box)
			check_ground(box)
	for i in range(_falling.size() - 1, -1, -1):
		var body: Variant = _falling[i][0]
		if not is_instance_valid(body) or not (body as Node).is_inside_tree():
			if not is_instance_valid(body):
				_falling.remove_at(i)
			continue
		var rigid := body as RigidBody3D
		var speed := rigid.linear_velocity.length()
		# Frenó de golpe: tocó el suelo.
		if float(_falling[i][1]) - speed > 1.2:
			_land(rigid)
			_falling.remove_at(i)
		elif speed < 0.05 and float(_falling[i][1]) > 0.0:
			_falling.remove_at(i)
		else:
			_falling[i][1] = speed


func _land(body: RigidBody3D) -> void:
	var branch: MeshInstance3D = null
	for child in body.get_children():
		if child is MeshInstance3D:
			branch = child
	if branch == null:
		return
	landed.emit(body.global_position, body.mass)
	_shed(branch, int(LEAVES_ON_LANDING * SolidField.effort() * SolidField.effort()))
	undress(branch, 0.0)


## Hojas que suelta `branch` de un golpe.
func _shed(branch: MeshInstance3D, most: int) -> void:
	var bones := TreeSkeleton.of(branch.mesh)
	var mask := TreeModels.hidden(branch)
	var shown := PackedInt32Array()
	for bone in bones.size():
		if not TreeSkeleton.is_hidden(mask, bone) and bones.leaves[bone] > 0:
			shown.append(bone)
	if leaves == null or shown.is_empty() or TreeModels.is_stripped(branch):
		return
	var look: Array = branch.get_meta(&"litter")
	for i in mini(most, shown.size() * 12):
		var bone := shown[_rng.randi() % shown.size()]
		var from := branch.global_transform * bones.from[bone].lerp(bones.to[bone], _rng.randf())
		var way := Vector3(_rng.randfn(), _rng.randf_range(0.2, 1.4), _rng.randfn())
		leaves.drop(from + way * 0.3, way * 2.2, _rng.randf() * 0.25, _rng.randf_range(0.1, 0.2), look[0], look[1], _rng.randf())


## Para «Guardar el campo»: id del árbol -> {"gone": huesos que ya no tiene, "variant"}. Lo caído al suelo lo guarda
## StructureService.
func capture() -> Dictionary:
	var saved := {}
	for node in get_tree().get_nodes_in_group(VegetationBlast.GROUP):
		var tree := node as MeshInstance3D
		var mask := TreeModels.hidden(tree)
		if mask != Vector4i.ZERO:
			saved[str(tree.get_meta(&"item_id", ""))] = {"gone": [mask.x, mask.y, mask.z, mask.w], "variant": tree.get_meta(TreeModels.MODEL_META)[1]}
	return saved


func restore(saved: Dictionary) -> void:
	for node in get_tree().get_nodes_in_group(VegetationBlast.GROUP):
		var tree := node as MeshInstance3D
		var entry: Variant = saved.get(str(tree.get_meta(&"item_id", "")))
		# Si el mapa cambió de modelos, los huesos ya no son los mismos: el árbol queda entero.
		if not entry is Dictionary or int(entry["variant"]) != int(tree.get_meta(TreeModels.MODEL_META)[1]):
			continue
		var m: Array = entry["gone"]
		var mask := Vector4i(int(m[0]), int(m[1]), int(m[2]), int(m[3]))
		# Campos de JUG-277: podían tener ramas sin su madre.
		var bones := TreeSkeleton.of(tree.mesh)
		var orphans := PackedInt32Array()
		var trunk_cut := false
		for bone in range(1, bones.size()):
			if TreeSkeleton.is_hidden(mask, bone) or TreeSkeleton.is_hidden(mask, bones.parent[bone]) or orphans.has(bones.parent[bone]):
				orphans.append(bone)
				trunk_cut = trunk_cut or bones.is_trunk(bone)
		TreeModels.set_hidden(tree, TreeSkeleton.merge(mask, TreeSkeleton.mask_of(orphans)))
		if trunk_cut and tree.get_parent() is StaticBody3D:
			_shorten(tree.get_parent(), tree)

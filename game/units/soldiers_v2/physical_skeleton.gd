class_name PhysicalSkeleton
extends RefCounted
## Esqueleto físico del soldado nuevo (JUG-351): cuerpos, masas y articulaciones de un `PhysicalBoneSimulator3D`.
## Lo usan `SoldierPhysics` al caer un soldado y `tools/setup_physical_skeleton.gd` en el editor. Solo arma: no decide cuándo se cae.
##
## Medidas en el modelo en reposo (metros, frente +Z). Cada cuerpo va de su hueso a `to`, o `length` metros por su eje.
## Articulación con el cuerpo anterior: `flex` = cuánto se dobla hacia `toward` [mín, máx]; `side` = de costado; `twist` = sobre sí mismo (grados).
## Masas pedidas por el usuario: pelvis 22, torso 26 (repartido en dos), cabeza 5, muslo 8, canilla 4 (con el pie), brazo 2,5, antebrazo 1,5. Total 85 kg.
const BODIES: Array[Dictionary] = [
	{"bone": "pelvis", "box": Vector3(0.32, 0.20, 0.23), "center": Vector3(0.0, 0.03, 0.0), "mass": 22.0},
	{"bone": "spine_01", "box": Vector3(0.30, 0.18, 0.24), "center": Vector3(0.0, 0.10, 0.0), "mass": 10.0, "toward": Vector3.BACK, "flex": Vector2(-12, 25), "side": 14.0, "twist": 14.0},
	{"bone": "chest", "box": Vector3(0.34, 0.24, 0.27), "center": Vector3(0.0, 0.08, 0.0), "mass": 16.0, "toward": Vector3.BACK, "flex": Vector2(-13, 22), "side": 12.0, "twist": 16.0},
	{"bone": "head", "radius": 0.125, "center": Vector3(0.0, 0.10, 0.02), "mass": 5.0, "toward": Vector3.BACK, "flex": Vector2(-35, 35), "side": 28.0, "twist": 35.0},
	{"bone": "thigh_L", "to": "shin_L", "radius": 0.082, "mass": 8.0, "toward": Vector3.BACK, "flex": Vector2(-20, 110), "side": 32.0, "twist": 28.0},
	{"bone": "shin_L", "to": "foot_L", "radius": 0.060, "mass": 3.0, "toward": Vector3.FORWARD, "flex": Vector2(0, 135), "side": 3.0, "twist": 6.0, "hinge": true},
	{"bone": "foot_L", "length": 0.23, "box": Vector3(0.095, 0.27, 0.085), "mass": 1.0, "toward": Vector3.UP, "flex": Vector2(-35, 22), "side": 12.0, "twist": 12.0},
	{"bone": "thigh_R", "to": "shin_R", "radius": 0.082, "mass": 8.0, "toward": Vector3.BACK, "flex": Vector2(-20, 110), "side": 32.0, "twist": 28.0},
	{"bone": "shin_R", "to": "foot_R", "radius": 0.060, "mass": 3.0, "toward": Vector3.FORWARD, "flex": Vector2(0, 135), "side": 3.0, "twist": 6.0, "hinge": true},
	{"bone": "foot_R", "length": 0.23, "box": Vector3(0.095, 0.27, 0.085), "mass": 1.0, "toward": Vector3.UP, "flex": Vector2(-35, 22), "side": 12.0, "twist": 12.0},
	{"bone": "upperarm_L", "to": "forearm_L", "radius": 0.055, "mass": 2.5, "toward": Vector3.BACK, "flex": Vector2(-85, 105), "side": 80.0, "twist": 85.0},
	{"bone": "forearm_L", "to": "hand_L", "extend": 0.13, "radius": 0.045, "mass": 1.5, "toward": Vector3.BACK, "flex": Vector2(0, 135), "side": 4.0, "twist": 30.0, "hinge": true},
	{"bone": "upperarm_R", "to": "forearm_R", "radius": 0.055, "mass": 2.5, "toward": Vector3.BACK, "flex": Vector2(-85, 105), "side": 80.0, "twist": 85.0},
	{"bone": "forearm_R", "to": "hand_R", "extend": 0.13, "radius": 0.045, "mass": 1.5, "toward": Vector3.BACK, "flex": Vector2(0, 135), "side": 4.0, "twist": 30.0, "hinge": true},
]
## Nombres de otros esqueletos que se aceptan, por si un modelo no usa los nuestros.
const ALIASES: Dictionary = {
	"pelvis": ["Hips", "mixamorig:Hips", "hips"], "spine_01": ["Spine", "mixamorig:Spine", "spine"], "chest": ["Chest", "spine_03", "mixamorig:Spine2", "UpperChest"],
	"head": ["Head", "mixamorig:Head"], "upperarm": ["UpperArm", "mixamorig:%sArm", "upper_arm"], "forearm": ["LowerArm", "mixamorig:%sForeArm", "lowerarm"],
	"hand": ["Hand", "mixamorig:%sHand"], "thigh": ["UpperLeg", "mixamorig:%sUpLeg"], "shin": ["LowerLeg", "calf", "mixamorig:%sLeg"], "foot": ["Foot", "mixamorig:%sFoot"],
}
## Capa propia: los miembros chocan entre sí y con el mundo; ni las balas, ni la vista, ni la navegación los notan.
const LAYER: int = 1 << 2
const WORLD: int = (1 << 0) | (1 << 6)
const LINEAR_DAMP: float = 0.25
const ANGULAR_DAMP: float = 0.6
## Codo y rodilla ceden unos grados en un golpe fuerte: el tope se adelanta para que nunca se vean doblados al revés.
const HINGE_MARGIN: float = 12.0
## Vecinos que se rozan en poses normales: si chocan, el cuerpo tiembla en el piso y no se asienta.
const NO_COLLIDE: Array = [["head", "chest"], ["head", "spine_01"], ["upperarm_L", "chest"], ["upperarm_R", "chest"], ["thigh_L", "thigh_R"], ["thigh_L", "spine_01"], ["thigh_R", "spine_01"], ["pelvis", "chest"]]
## Resistencia a girar (kg·m²) de los miembros livianos; las reales son entre 0,01 y 0,1.
const INERTIA: Dictionary = {"thigh": 0.35, "shin": 0.30, "foot": 0.10, "upperarm": 0.12, "forearm": 0.10, "head": 0.10}
const PACK_BOX: Vector3 = Vector3(0.30, 0.40, 0.17)
const PACK_CENTER: Vector3 = Vector3(0.0, 1.27, -0.265)


static func find(skeleton: Skeleton3D, bone: String) -> int:
	var id := skeleton.find_bone(bone)
	if id >= 0:
		return id
	var side := bone.right(2) if bone.ends_with("_L") or bone.ends_with("_R") else ""
	var full: String = {"_L": "Left", "_R": "Right", "": ""}[side]
	for alias: String in ALIASES.get(bone.trim_suffix(side), []):
		for name: String in [alias % full if alias.contains("%s") else alias + side, full + alias, alias + side.replace("_", ".")]:
			id = skeleton.find_bone(name)
			if id >= 0:
				return id
	return -1


static func total_mass() -> float:
	var total := 0.0
	for spec: Dictionary in BODIES:
		total += float(spec["mass"])
	return total


## Crea (o vuelve a crear) el simulador, detenido. `with_pack`: el bulto de la mochila apoya en el piso.
static func build(skeleton: Skeleton3D, with_pack: bool = false) -> PhysicalBoneSimulator3D:
	var old := skeleton.get_node_or_null("PhysicalBoneSimulator3D")
	if old != null:
		skeleton.remove_child(old)
		old.free()
	var simulator := PhysicalBoneSimulator3D.new()
	simulator.name = "PhysicalBoneSimulator3D"
	simulator.active = false
	skeleton.add_child(simulator)
	for spec: Dictionary in BODIES:
		var id := find(skeleton, spec["bone"])
		if id >= 0:
			_add_body(skeleton, simulator, spec, id, with_pack and spec["bone"] == "chest")
	for body: PhysicalBone3D in simulator.get_children():
		_add_joint(skeleton, body)
	for pair: Array in NO_COLLIDE:
		var a := simulator.get_node_or_null("Physical_" + String(pair[0])) as PhysicalBone3D
		var b := simulator.get_node_or_null("Physical_" + String(pair[1])) as PhysicalBone3D
		if a != null and b != null:
			a.add_collision_exception_with(b)
	return simulator


static func _add_body(skeleton: Skeleton3D, simulator: PhysicalBoneSimulator3D, spec: Dictionary, id: int, with_pack: bool) -> void:
	var rest := skeleton.get_bone_global_rest(id)
	var body := PhysicalBone3D.new()
	body.name = "Physical_%s" % spec["bone"]
	body.set_meta(&"spec", spec)
	body.bone_name = skeleton.get_bone_name(id)
	body.mass = spec["mass"]
	body.friction = 0.9
	body.bounce = 0.0
	body.linear_damp = LINEAR_DAMP
	body.angular_damp = ANGULAR_DAMP
	body.collision_layer = LAYER
	body.collision_mask = WORLD | LAYER
	var collider := CollisionShape3D.new()
	var center: Vector3 = spec.get("center", Vector3.ZERO)
	var turn := Basis.IDENTITY
	if spec.has("to") or spec.has("length"):                                     # miembro: a lo largo del hueso
		var end := skeleton.get_bone_global_rest(find(skeleton, spec["to"])).origin if spec.has("to") else rest * Vector3(0.0, spec["length"], 0.0)
		var line := rest.affine_inverse() * end
		var length: float = line.length() + float(spec.get("extend", 0.0))
		center = line.normalized() * length * 0.5
		turn = Basis(Quaternion(Vector3.UP, line.normalized()))
		if not spec.has("box"):
			var capsule := CapsuleShape3D.new()
			capsule.radius = spec["radius"]
			capsule.height = maxf(length, capsule.radius * 2.0 + 0.01)
			collider.shape = capsule
	elif not spec.has("box"):
		var ball := SphereShape3D.new()
		ball.radius = spec["radius"]
		collider.shape = ball
	if spec.has("box"):
		var box := BoxShape3D.new()
		box.size = spec["box"]
		collider.shape = box
	body.body_offset = Transform3D(turn, center)
	body.add_child(collider)
	if with_pack:
		var pack := CollisionShape3D.new()
		pack.name = "Pack"
		var bulk := BoxShape3D.new()
		bulk.size = PACK_BOX
		pack.shape = bulk
		pack.transform = (rest * body.body_offset).affine_inverse() * Transform3D(Basis.IDENTITY, PACK_CENTER)
		body.add_child(pack)
	simulator.add_child(body)


## Articulación de seis ejes. Marco en el hueso: X es el eje en que se dobla, Y va a lo largo del miembro, Z abre de costado.
## Godot la arma con los cuerpos donde están, así que primero se ponen en reposo: los ángulos cuentan desde ahí.
static func _add_joint(skeleton: Skeleton3D, body: PhysicalBone3D) -> void:
	var spec: Dictionary = body.get_meta(&"spec")
	body.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
	var rest := skeleton.get_bone_global_rest(body.get_bone_id())
	body.global_transform = skeleton.global_transform * rest * body.body_offset
	if not spec.has("flex"):
		return
	var along := (rest * body.body_offset).basis.y.normalized()
	var toward: Vector3 = spec["toward"]
	var flex: Vector2 = spec["flex"]
	if spec.get("hinge", false):                                                 # codo y rodilla: cero grados es el miembro estirado
		var above := skeleton.get_bone_global_rest(skeleton.get_bone_parent(body.get_bone_id())).origin
		var upper := (rest.origin - above).normalized()
		var bent := rad_to_deg(upper.signed_angle_to(along, upper.cross(toward).normalized()))
		var above_body := simulator_body(body, skeleton.get_bone_parent(body.get_bone_id()))
		body.set_meta(&"above", above_body)
		body.set_meta(&"axis", (skeleton.get_bone_global_rest(above_body.get_bone_id()) * above_body.body_offset).basis.inverse() * upper.cross(toward).normalized())
		flex = Vector2(HINGE_MARGIN, flex.y) - Vector2(bent, bent)
	var x := toward.cross(along).normalized()
	var frame := Transform3D(Basis(x, along, x.cross(along)).orthonormalized(), rest.origin)
	body.joint_offset = (rest * body.body_offset).affine_inverse() * frame
	body.global_transform = skeleton.global_transform * rest * body.body_offset
	body.joint_type = PhysicalBone3D.JOINT_TYPE_6DOF
	_limit(body, "x", flex.x, flex.y)
	_limit(body, "y", -float(spec["twist"]), spec["twist"])
	_limit(body, "z", -float(spec["side"]), spec["side"])


## Con la simulación en marcha: más resistencia a girar para los miembros livianos. Sin esto, una canilla de 3 kg con el torso encima
## se dobla al revés, porque el motor no alcanza a sostener la articulación. No cambia ningún peso.
static func steady_limbs(simulator: PhysicalBoneSimulator3D) -> void:
	for body: PhysicalBone3D in simulator.get_children():
		var inertia: float = INERTIA.get(String(body.name).trim_prefix("Physical_").get_slice("_", 0), 0.0)
		if inertia > 0.0:
			PhysicsServer3D.body_set_param(body.get_rid(), PhysicsServer3D.BODY_PARAM_INERTIA, Vector3.ONE * inertia)


static func simulator_body(body: PhysicalBone3D, bone: int) -> PhysicalBone3D:
	for other: PhysicalBone3D in body.get_parent().get_children():
		if other.get_bone_id() == bone:
			return other
	return null


## Doblez de un codo o una rodilla hacia su lado natural (grados): negativo es al revés.
static func hinge_bend(body: PhysicalBone3D) -> float:
	var above: PhysicalBone3D = body.get_meta(&"above")
	return rad_to_deg(above.global_basis.y.signed_angle_to(body.global_basis.y, above.global_basis * (body.get_meta(&"axis") as Vector3)))


## En un golpe fuerte la articulación sola cede: si pasa del tope, frena el giro y lo devuelve.
static func hold_hinge(body: PhysicalBone3D) -> void:
	var bend := hinge_bend(body)
	if bend >= HINGE_MARGIN or bend < -90.0:
		return
	var above: PhysicalBone3D = body.get_meta(&"above")
	var axis := above.global_basis * (body.get_meta(&"axis") as Vector3)
	var wanted := deg_to_rad(HINGE_MARGIN - bend) * 12.0
	var turning := (body.angular_velocity - above.angular_velocity).dot(axis)
	if turning < wanted:
		body.angular_velocity += axis * (wanted - turning)


static func _limit(body: PhysicalBone3D, axis: String, low: float, high: float) -> void:
	body.set("joint_constraints/%s/angular_limit_enabled" % axis, true)
	body.set("joint_constraints/%s/angular_limit_lower" % axis, low)
	body.set("joint_constraints/%s/angular_limit_upper" % axis, high)

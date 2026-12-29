class_name WoundVisual
extends Node3D

## JUG-068 (D252, fase 5 de JUG-066): las heridas que se ven. Solo presentación: lee los impactos
## (`HealthComponent.hit_taken`) y lo arrancado (`amputated`) vía SoldierVisual y no escribe nada
## de la simulación. Con el contenido gráfico apagado (GoreSettings) no muestra nada nuevo.
## - En el cuerpo: manchas de sangre (bala, metralla) o quemadura (onda) como Decal colgado del
##   hueso más cercano al impacto. Solo pintan los cuerpos (BODY_RENDER_LAYER: SoldierVisual pone
##   ahí las mallas del soldado) y no las caras que miran hacia otro lado (`normal_fade`).
##   Como mucho MAX_BODY_DECALS por soldado (se quitan las más viejas).
## - Destrozo («face», «torso»): manchas grandes de carne y quemado en la cabeza o el tronco.
## - Muñón: mancha en el corte y un chorro de gotas.
## - Al impacto, gotas de sangre (CPUParticles3D de una vez, en el mundo) y una salpicadura en el
##   suelo detrás, si el suelo está cerca.
## - Tendido sin poder valerse y sin estabilizar: un charco bajo la cadera que crece. Si lo
##   arrastran lejos, empieza otro (queda el rastro).
## Las manchas del suelo solo pintan el escenario (capa 1) y son, entre todos, MAX_GROUND_DECALS.

const BODY_RENDER_LAYER: int = 1 << 10
const WORLD_RENDER_LAYER: int = 1
const WORLD_COLLISION_MASK: int = 1
const MAX_BODY_DECALS: int = 16
const MAX_GROUND_DECALS: int = 64
const BLOOD_COLOR: Color = Color(0.55, 0.02, 0.02)
const DRIED_COLOR: Color = Color(0.5, 0.02, 0.02)
const BURN_COLOR: Color = Color(0.06, 0.045, 0.035)
const FLESH_COLOR: Color = Color(0.6, 0.06, 0.05)
## Tamaño de la mancha en el cuerpo (m) y profundidad de la proyección.
const HIT_SIZE: Vector2 = Vector2(0.13, 0.2)
## El impacto se mide en la cápsula, por fuera de la ropa: la caja entra hasta el otro lado del
## miembro y `normal_fade` deja fuera las caras de atrás.
const BODY_DEPTH: float = 0.6
const STUMP_SIZE: float = 0.2
const BURN_SIZE: float = 0.32
const DEVASTATION_SIZE: float = 0.42
## Salpicadura en el suelo: hasta esta distancia detrás del impacto y de este tamaño (m).
const SPATTER_REACH: float = 0.7
const SPATTER_SIZE: Vector2 = Vector2(0.25, 0.5)
const GROUND_DEPTH: float = 0.6
## Charco: de POOL_START a POOL_MAX (más POOL_PER_LOSS por cada parte arrancada) en POOL_SECONDS.
const POOL_START: float = 0.25
const POOL_MAX: float = 1.4
const POOL_PER_LOSS: float = 0.25
const POOL_SECONDS: float = 25.0
## Arrastrado más de esto desde el charco, empieza otro.
const POOL_TRAIL_STEP: float = 0.7
## Gotas al impacto.
const DROPS: int = 18
const DROP_SECONDS: float = 0.7
const DROP_SPEED: Vector2 = Vector2(1.5, 3.5)
const DROP_RADIUS: float = 0.012
## Huesos a los que se cuelgan las manchas.
const BONES: Array[String] = ["Head", "Neck", "Chest", "Spine", "Hips", "ArmUpper.L", "ArmLower.L", "Hand.L",
	"ArmUpper.R", "ArmLower.R", "Hand.R", "LegUpper.L", "LegLower.L", "Foot.L", "LegUpper.R", "LegLower.R", "Foot.R"]

static var _textures: Array[Texture2D] = []
static var _pool_texture: Texture2D
static var _drop_mesh: SphereMesh
static var _ground_decals: Array = []

var _skeleton: Skeleton3D
var _soldier: Soldier
var _visual: SoldierVisual
var _attachments: Dictionary = {}
var _body_decals: Array[Decal] = []
var _pool: Decal
var _pool_age: float = 0.0
var _rng := RandomNumberGenerator.new()


func configure(skeleton: Skeleton3D, soldier: Soldier, visual: SoldierVisual) -> void:
	_skeleton = skeleton
	_soldier = soldier
	_visual = visual
	_rng.seed = soldier.entity_id.hash()


## Manchas en el cuerpo (pruebas).
func body_decals() -> Array[Decal]:
	return _body_decals


func pool() -> Decal:
	return _pool if is_instance_valid(_pool) else null


## Un impacto (lo llama SoldierVisual desde `HealthComponent.hit_taken`).
func on_hit(event: DamageEvent) -> void:
	if not GoreSettings.is_enabled() or _skeleton == null:
		return
	var direction := event.direction if not event.direction.is_zero_approx() else Vector3.DOWN
	if event.damage_type == "blast":
		var chest := _bone_point("Chest")
		_body_decal("Chest", chest, direction, BURN_SIZE, BURN_COLOR)
		_body_decal("Head", _bone_point("Head"), direction, BURN_SIZE * 0.6, BURN_COLOR)
		return
	var point := event.impact_position
	var size := _rng.randf_range(HIT_SIZE.x, HIT_SIZE.y)
	_body_decal(_nearest_bone(point), point + direction * 0.1, direction, size, BLOOD_COLOR)
	_drops(point, direction)
	_ground_spatter(point, direction)


## Le arrancaron o destrozaron `zone` (desde `origin`).
func on_amputated(zone: String, origin: Vector3) -> void:
	if not GoreSettings.is_enabled() or _skeleton == null:
		return
	# Cara y tronco: por delante (la proyección entra por el frente del cuerpo) y por el lado de la
	# explosión.
	if zone == LimbLoss.FACE:
		var head := _bone_point("Head")
		var front := _front("Head")
		_body_decal("Head", head, -front, DEVASTATION_SIZE * 0.6, FLESH_COLOR, 0.1)
		_body_decal("Head", head, -(front + _toward(origin, head)).normalized(), DEVASTATION_SIZE * 0.5, BURN_COLOR, 0.1)
		_drops(head, front)
		return
	if zone == LimbLoss.TORSO:
		for bone: String in ["Chest", "Spine"]:
			var at := _bone_point(bone)
			var front := _front(bone)
			_body_decal(bone, at, -front, DEVASTATION_SIZE, FLESH_COLOR, 0.1)
			_body_decal(bone, at, -_toward(origin, at), DEVASTATION_SIZE * 0.8, BURN_COLOR, 0.1)
			_drops(at, front)
		return
	if not AmputationVisual.ZONES.has(zone):
		return
	var bone_name: String = AmputationVisual.ZONES[zone]["bone"]
	var bone := _skeleton.find_bone(bone_name)
	var parent := _skeleton.get_bone_parent(bone) if bone >= 0 else -1
	if parent < 0:
		return
	var cut := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone).origin
	var along := (cut - _skeleton.global_transform * _skeleton.get_bone_global_pose(parent).origin).normalized()
	_body_decal(_skeleton.get_bone_name(parent), cut, -along, STUMP_SIZE, BLOOD_COLOR)
	_drops(cut, along)
	_ground_spatter(cut, (cut - origin).normalized())


## Cada cuadro (SoldierVisual): el charco del que yace sin poder valerse.
func update(delta: float) -> void:
	if _soldier == null or _soldier.is_capable() or not _visual.is_lying():
		return
	if not GoreSettings.is_enabled() or _soldier.health.state == HealthComponent.State.STABILIZED:
		return
	var hips := _visual.hips_point()
	if _pool == null or not is_instance_valid(_pool) \
			or GroundMath.flat(_pool.global_position - hips).length() > POOL_TRAIL_STEP:
		var ground := _ground_below(hips)
		if not ground.is_finite():
			return
		_pool = _ground_decal(ground, POOL_START, DRIED_COLOR)
		_pool.texture_albedo = _pool_tex()
		_pool_age = 0.0
	_pool_age += delta
	var largest := POOL_MAX + POOL_PER_LOSS * _soldier.health.amputations.size()
	var size := lerpf(POOL_START, largest, clampf(_pool_age / POOL_SECONDS, 0.0, 1.0))
	_pool.size = Vector3(size, GROUND_DEPTH, size)


func _body_decal(bone_name: String, at: Vector3, direction: Vector3, size: float, color: Color,
		normal_fade: float = 0.3) -> void:
	var holder := _attachment(bone_name)
	if holder == null:
		return
	var decal := Decal.new()
	decal.texture_albedo = _texture(_rng.randi())
	decal.modulate = color
	decal.size = Vector3(size, BODY_DEPTH, size)
	decal.cull_mask = BODY_RENDER_LAYER
	decal.normal_fade = normal_fade
	decal.upper_fade = 0.05
	decal.lower_fade = 0.05
	holder.add_child(decal)
	# La proyección va por -Y local: hacia donde iba lo que impactó.
	var up := -direction.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, up, side.cross(up)).rotated(up, _rng.randf() * TAU)
	decal.global_transform = Transform3D(basis, at)
	_body_decals.append(decal)
	while _body_decals.size() > MAX_BODY_DECALS:
		var old: Decal = _body_decals.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func _attachment(bone_name: String) -> BoneAttachment3D:
	if _attachments.has(bone_name):
		return _attachments[bone_name]
	var bone := _skeleton.find_bone(bone_name)
	if bone < 0:
		return null
	var holder := BoneAttachment3D.new()
	holder.name = "Wound_%s" % bone_name
	_skeleton.add_child(holder)
	holder.bone_idx = bone
	_attachments[bone_name] = holder
	return holder


## Hacia dónde mira el frente del cuerpo en ese hueso (como el esternón de la RCP).
func _front(bone_name: String) -> Vector3:
	var bone := _skeleton.find_bone(bone_name)
	if bone < 0:
		return _soldier.get_facing()
	var pose := _skeleton.get_bone_global_pose(bone)
	var front := _skeleton.global_basis * (pose.basis * _skeleton.get_bone_global_rest(bone).basis.inverse() * Vector3.BACK)
	return front.normalized()


## De `origin` hacia `at` (unitario; hacia abajo si coinciden).
static func _toward(origin: Vector3, at: Vector3) -> Vector3:
	return (at - origin).normalized() if at.distance_to(origin) > 0.05 else Vector3.DOWN


func _bone_point(bone_name: String) -> Vector3:
	var bone := _skeleton.find_bone(bone_name)
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(bone).origin if bone >= 0 else _soldier.get_center()


## El hueso (BONES) cuyo tramo pasa más cerca de `point`.
func _nearest_bone(point: Vector3) -> String:
	var best := "Chest"
	var best_distance := INF
	for bone_name in BONES:
		var bone := _skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var a := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone).origin
		var b := a
		var children := _skeleton.get_bone_children(bone)
		if not children.is_empty():
			b = _skeleton.global_transform * _skeleton.get_bone_global_pose(children[0]).origin
		var d := Geometry3D.get_closest_point_to_segment(point, a, b).distance_squared_to(point)
		if d < best_distance:
			best_distance = d
			best = bone_name
	return best


func _drops(at: Vector3, direction: Vector3) -> void:
	var world := _soldier.get_parent()
	if world == null or not world.is_inside_tree():
		return
	var drops := CPUParticles3D.new()
	drops.name = "BloodDrops"
	drops.one_shot = true
	drops.amount = DROPS
	drops.lifetime = DROP_SECONDS
	drops.explosiveness = 0.95
	drops.direction = direction if not direction.is_zero_approx() else Vector3.UP
	drops.spread = 30.0
	drops.initial_velocity_min = DROP_SPEED.x
	drops.initial_velocity_max = DROP_SPEED.y
	drops.gravity = Vector3(0, -9.8, 0)
	drops.mesh = _drop()
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(drops)
	drops.global_position = at
	drops.emitting = true
	drops.get_tree().create_timer(DROP_SECONDS + 0.5).timeout.connect(drops.queue_free)


func _ground_spatter(at: Vector3, direction: Vector3) -> void:
	var flat := GroundMath.flat(direction)
	var spot := at + (flat.normalized() if flat.length() > 0.01 else Vector3.ZERO) * _rng.randf_range(0.2, SPATTER_REACH)
	var ground := _ground_below(spot)
	if ground.is_finite() and at.y - ground.y < 1.8:
		_ground_decal(ground, _rng.randf_range(SPATTER_SIZE.x, SPATTER_SIZE.y), BLOOD_COLOR)


## Suelo (escenario) bajo `point`, o INF.
func _ground_below(point: Vector3) -> Vector3:
	if not is_inside_tree():
		return Vector3.INF
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.3, point + Vector3.DOWN * 3.0, WORLD_COLLISION_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF


func _ground_decal(at: Vector3, size: float, color: Color) -> Decal:
	var decal := Decal.new()
	decal.name = "GroundBlood"
	decal.texture_albedo = _texture(_rng.randi())
	decal.modulate = color
	decal.size = Vector3(size, GROUND_DEPTH, size)
	decal.cull_mask = WORLD_RENDER_LAYER
	decal.normal_fade = 0.3
	_soldier.get_parent().add_child(decal)
	decal.global_transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), at)
	var alive: Array = []
	for old: Variant in _ground_decals:
		if is_instance_valid(old):
			alive.append(old)
	alive.append(decal)
	while alive.size() > MAX_GROUND_DECALS:
		(alive.pop_front() as Node).queue_free()
	_ground_decals = alive
	return decal


static func _drop() -> SphereMesh:
	if _drop_mesh == null:
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = DROP_RADIUS
		_drop_mesh.height = DROP_RADIUS * 2.0
		_drop_mesh.radial_segments = 6
		_drop_mesh.rings = 3
		var material := StandardMaterial3D.new()
		material.albedo_color = BLOOD_COLOR
		material.roughness = 0.3
		_drop_mesh.material = material
	return _drop_mesh


## JUG-187: arma al cargar las manchas, el charco y la gota (las mismas, con sus semillas fijas): la primera herida
## las pintaba píxel a píxel en medio del cuadro (~50 ms).
static func warm_up() -> void:
	if not GoreSettings.is_enabled():
		return
	_texture(0)
	_pool_tex()
	_drop()
	DevastationVisual.warm_up()
	AmputationVisual.warm_up()


## Una de tres manchas (blanco con transparencia: el color lo pone `modulate`), hechas una vez.
static func _texture(pick: int) -> Texture2D:
	if _textures.is_empty():
		for variant in 3:
			_textures.append(_make_splat(variant))
	return _textures[absi(pick) % _textures.size()]


## El charco: una mancha grande y maciza con bordes irregulares (el centro queda bajo el cuerpo).
static func _pool_tex() -> Texture2D:
	if _pool_texture == null:
		_pool_texture = _make_splat(7, 0.36)
	return _pool_texture


static func _make_splat(variant: int, core: float = 0.3) -> ImageTexture:
	const SIZE := 128
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (variant + 1)
	var noise := FastNoiseLite.new()
	noise.seed = variant * 31 + 5
	noise.frequency = 0.06
	var blobs: Array[Vector3] = [Vector3(0.5, 0.5, core)]
	for i in 7:
		var angle := rng.randf() * TAU
		var reach := rng.randf_range(0.18, 0.4)
		blobs.append(Vector3(0.5 + cos(angle) * reach, 0.5 + sin(angle) * reach, rng.randf_range(0.02, 0.07)))
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var u := (x + 0.5) / SIZE
			var v := (y + 0.5) / SIZE
			var cover := 0.0
			for blob in blobs:
				var d := Vector2(u - blob.x, v - blob.y).length() / blob.z
				cover = maxf(cover, 1.0 - d)
			cover += noise.get_noise_2d(x, y) * 0.35
			var alpha := clampf(cover * 3.0, 0.0, 1.0)
			# El borde, algo más oscuro y espeso; el centro, más claro.
			var shade := 0.85 + 0.15 * clampf(1.0 - cover, 0.0, 1.0)
			image.set_pixel(x, y, Color(shade, shade, shade, alpha))
	return ImageTexture.create_from_image(image)

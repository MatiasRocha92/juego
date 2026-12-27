class_name MissileDebris
extends Node3D

## JUG-287: lo que queda del misil al explotar: cola en llamas, pedazos del cuerpo, alas y aletas. Siguen la inercia del
## vuelo: contra algo que no los para (un árbol) pasan de largo; contra una chapa o el suelo, casi todo rebota y se
## desparrama. Los dos más grandes dejan humo oscuro con fuego. Solo dibujo: no hieren.

const PIECES: int = 11
const BURNING: int = 3
const LIFE: float = 24.0
const FADE: float = 2.0
const SMOKE_SECONDS: float = 1.6
## Con qué chocan: terreno, casas y vehículos. No con el árbol que atraviesan.
const MASK: int = 1 | (1 << 7) | (1 << 9)
const BURNT := Color(0.06, 0.055, 0.05)

var bodies: Array[RigidBody3D] = []
var _trails: Array[GPUParticles3D] = []
var _age: float = 0.0


## `velocity`: la del misil (m/s). `through`: lo que tocó no lo frena. `normal`: hacia afuera de lo que tocó.
static func spawn(parent: Node3D, model_path: String, at: Vector3, velocity: Vector3, normal: Vector3, through: bool, rng_seed: int) -> MissileDebris:
	var debris := MissileDebris.new()
	parent.add_child(debris)
	debris.top_level = true
	debris.global_transform = Transform3D.IDENTITY
	debris._build(model_path, at, velocity, normal, through, rng_seed)
	return debris


func _build(model_path: String, at: Vector3, velocity: Vector3, normal: Vector3, through: bool, rng_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var blades: Array[Mesh] = []
	var model := (load(model_path) as PackedScene).instantiate()
	for part_name: String in ["Wing_1", "Fin_1"]:
		blades.append((model.find_child(part_name, true, false) as MeshInstance3D).mesh)
	model.free()
	var burnt := StandardMaterial3D.new()
	burnt.albedo_color = BURNT
	burnt.roughness = 0.85
	burnt.metallic = 0.3
	var ahead := velocity.normalized()
	for i in PIECES:
		var body := RigidBody3D.new()
		body.collision_layer = 0
		body.collision_mask = MASK
		body.continuous_cd = true
		body.mass = 1.0
		body.linear_damp = 0.25
		body.angular_damp = 0.8
		var visual := MeshInstance3D.new()
		var box := BoxShape3D.new()
		if i == 0:
			# La cola: el tubo de atrás, entero.
			var tail := CylinderMesh.new()
			tail.top_radius = 0.076
			tail.bottom_radius = 0.07
			tail.height = 0.34
			tail.radial_segments = 14
			visual.mesh = tail
			box.size = Vector3(0.15, 0.34, 0.15)
		elif i < 7:
			visual.mesh = blades[i % 2]
			box.size = Vector3(0.05, 0.08, 0.14)
		else:
			# Chapas retorcidas del cuerpo.
			var plate := CylinderMesh.new()
			plate.top_radius = rng.randf_range(0.05, 0.08)
			plate.bottom_radius = rng.randf_range(0.02, 0.05)
			plate.height = rng.randf_range(0.1, 0.24)
			plate.radial_segments = 5
			plate.rings = 1
			visual.mesh = plate
			visual.scale = Vector3(1.0, 1.0, 0.35)
			box.size = Vector3(0.12, plate.height, 0.06)
		visual.material_override = burnt
		body.add_child(visual)
		var shape := CollisionShape3D.new()
		shape.shape = box
		body.add_child(shape)
		add_child(body)
		var scatter := Vector3(rng.randfn(), rng.randfn() * 0.7 + 0.35, rng.randfn())
		var speed := velocity.length()
		if through:
			# Atraviesa: conserva parte de la velocidad y se abre en un cono.
			body.global_position = at + ahead * 0.9
			body.linear_velocity = ahead * speed * rng.randf_range(0.1, 0.27) + scatter * 4.0
		else:
			# Chapa o suelo: rebota hacia afuera y resbala hacia adelante.
			body.global_position = at + normal * 0.5 + Vector3.UP * 0.1
			body.linear_velocity = ahead.slide(normal) * rng.randf_range(3.0, 12.0) + normal * rng.randf_range(2.0, 9.0) + scatter * 4.5
		body.angular_velocity = Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 12.0
		bodies.append(body)
		if i == 0 or i > PIECES - BURNING:
			var trail := _trail()
			body.add_child(trail)
			_trails.append(trail)


func _physics_process(delta: float) -> void:
	_age += delta
	for trail in _trails:
		trail.emitting = _age < SMOKE_SECONDS
	if _age > LIFE - FADE:
		for body in bodies:
			(body.get_child(0) as Node3D).position.y -= delta * 0.12
	if _age >= LIFE:
		queue_free()


## Estela: empieza en llama y termina en humo oscuro.
func _trail() -> GPUParticles3D:
	var trail := GPUParticles3D.new()
	trail.amount = 170
	trail.lifetime = 1.1
	trail.local_coords = false
	trail.fract_delta = true
	trail.visibility_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120))
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	# Repartida en el tramo de un cuadro (si no, a esta rapidez salen puntitos sueltos).
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.55
	process.gravity = Vector3(0.0, 0.9, 0.0)
	process.initial_velocity_min = 0.1
	process.initial_velocity_max = 0.6
	process.spread = 180.0
	process.angle_max = 360.0
	process.scale_min = 0.7
	process.scale_max = 1.3
	var grow := Curve.new()
	grow.max_value = 1.0
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(1.0, 1.0))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.08, 0.2, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.75, 0.3, 0.9), Color(1.0, 0.4, 0.08, 0.8), Color(0.12, 0.09, 0.08, 0.5), Color(0.09, 0.085, 0.08, 0.3), Color(0.12, 0.115, 0.11, 0.0)])
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	trail.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.75, 0.75)
	quad.material = MissileVisual.soft_material()
	trail.draw_pass_1 = quad
	return trail

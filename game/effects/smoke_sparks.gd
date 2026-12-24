class_name SmokeSparks
extends Node3D

## JUG-218: chispas naranjas en la boca de los botes de humo encendidos (dibujos/humo-de-frente.jpg): trazos
## chicos y brillantes que salen con el chorro, caen y se apagan en medio segundo. Solo presentación (no es
## humo: el humo es el fluido volumétrico). Hasta MAX_EMITTERS botes a la vez; el más viejo se reutiliza.

const MAX_EMITTERS: int = 8
const SPARK_COLOR := Color(1.0, 0.58, 0.18)

var _emitters: Array[GPUParticles3D] = []
var _left := PackedFloat32Array()
var _mesh: QuadMesh
var _particles: ParticleProcessMaterial


func _ready() -> void:
	_mesh = QuadMesh.new()
	_mesh.size = Vector2(0.025, 0.13)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.6, 1.0, 0.5)
	_mesh.material = material
	_particles = ParticleProcessMaterial.new()
	_particles.direction = Vector3(1.0, 0.35, 0.0)
	_particles.spread = 40.0
	_particles.initial_velocity_min = 1.2
	_particles.initial_velocity_max = 4.0
	_particles.gravity = Vector3(0.0, -9.8, 0.0)
	_particles.damping_min = 0.5
	_particles.damping_max = 1.5
	_particles.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_particles.emission_sphere_radius = 0.06
	_particles.particle_flag_align_y = true
	_particles.scale_min = 0.6
	_particles.scale_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	ramp.set_color(1, Color(SPARK_COLOR, 0.0))
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	_particles.color_ramp = ramp_texture


## Un bote en `at` (el suelo) con el chorro hacia `yaw` (rad, desde +x hacia +z) durante `seconds`.
func add(at: Vector3, yaw: float, seconds: float) -> void:
	var index := -1
	for i in _emitters.size():
		if _left[i] <= 0.0:
			index = i
			break
	if index < 0 and _emitters.size() < MAX_EMITTERS:
		index = _emitters.size()
		_emitters.append(_new_emitter())
		_left.append(0.0)
	if index < 0:
		index = 0
		for i in _left.size():
			if _left[i] < _left[index]:
				index = i
	var emitter := _emitters[index]
	# El eje x local va hacia el chorro (rumbo `yaw` desde +x hacia +z).
	emitter.global_transform = Transform3D(Basis(Vector3.UP, -yaw), at + Vector3.UP * 0.12)
	emitter.restart()
	emitter.emitting = true
	_left[index] = seconds


func clear() -> void:
	for i in _emitters.size():
		_emitters[i].emitting = false
		_left[i] = 0.0


## Botes que echan chispas ahora (pruebas).
func active_count() -> int:
	var n := 0
	for value in _left:
		if value > 0.0:
			n += 1
	return n


func _process(delta: float) -> void:
	for i in _emitters.size():
		if _left[i] <= 0.0:
			continue
		_left[i] -= delta
		if _left[i] <= 0.0:
			_emitters[i].emitting = false


func _new_emitter() -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.top_level = true
	emitter.amount = 60
	emitter.lifetime = 0.5
	emitter.randomness = 0.5
	emitter.process_material = _particles
	emitter.draw_pass_1 = _mesh
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 3, 6))
	emitter.emitting = false
	add_child(emitter)
	return emitter

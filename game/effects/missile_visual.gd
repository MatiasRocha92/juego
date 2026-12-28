class_name MissileVisual
extends Node3D

## JUG-286: dibujo de un misil TOW en vuelo: modelo con alas y aletas que se abren al salir, sonda que se estira, dos
## llamas laterales, baliza roja, velo de humo del motor y los dos cables finos que quedan tendidos y se desvanecen.
## Solo dibujo.

const FLASH: Shader = preload("res://game/effects/muzzle_flash.gdshader")
const WIRE: Shader = preload("res://game/effects/missile_wire.gdshader")
const FOLD_SECONDS: float = 0.12
const PROBE_TRAVEL: float = 0.37
const PUFFS: int = 13
const FLAME_LENGTH: float = 1.9
const WIRE_STEP_M: float = 3.0
const WIRE_POINTS_MAX: int = 420
## Los cables quedan esto (s) después del impacto y se apagan en los últimos segundos.
const WIRE_LINGER: float = 14.0
const FALL_SPEED: float = 1.6

var _definition: MissileDefinition
var _body := Node3D.new()
var _blades: Array[Node3D] = []
var _blade_rest: Array[Transform3D] = []
var _probe: Node3D
var _probe_rest: Vector3
var _flames: Array[MeshInstance3D] = []
var _light := OmniLight3D.new()
var _beacon: MeshInstance3D
var _wire := MeshInstance3D.new()
var _wire_mesh := ArrayMesh.new()
var _wire_material := ShaderMaterial.new()
var _haze: GPUParticles3D
var _points: PackedVector3Array = []
var _floors: PackedFloat32Array = []
var _start: Transform3D
var _done_for: float = -1.0
var _rng := RandomNumberGenerator.new()


func setup(definition: MissileDefinition, muzzle: Transform3D) -> void:
	_definition = definition
	_start = muzzle
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_child(_body)
	_rng.seed = hash(muzzle.origin)
	var model := (load(definition.model_path) as PackedScene).instantiate() as Node3D
	_body.add_child(model)
	for kind: String in ["Wing_", "Fin_"]:
		for k in 4:
			var blade := model.find_child("%s%d" % [kind, k + 1], true, false) as Node3D
			# JUG-295: no todos tienen cuatro de cada una.
			if blade != null:
				_blades.append(blade)
				_blade_rest.append(blade.transform)
	_probe = model.find_child("Probe", true, false) as Node3D
	if _probe != null:
		_probe_rest = _probe.position
	var quad := QuadMesh.new()
	for side: float in [-1.0, 1.0]:
		for k in PUFFS:
			var f := float(k) / (PUFFS - 1)
			var flame := _sprite(quad, "puff")
			# Salen de las toberas hacia atrás y afuera, un poco caídas.
			flame.position = Vector3(side * 0.08, -0.01, 0.22) + Vector3(side * 0.56, -0.08, 0.82).normalized() * (0.08 + FLAME_LENGTH * f)
			flame.set_meta("size", lerpf(0.26, 0.55, sin(f * PI * 0.85)))
			_flames.append(flame)
	_beacon = _sprite(quad, "radial")
	_beacon.position = Vector3(0.028, 0.03, 0.62)
	_beacon.scale = Vector3.ONE * 0.16
	_beacon.visible = definition.trails_wire
	_wire.visible = definition.trails_wire
	for each: Array in [["hot_color", Vector3(1.0, 0.55, 0.4)], ["mid_color", Vector3(1.0, 0.16, 0.08)], ["tip_color", Vector3(0.8, 0.05, 0.03)], ["intensity", 1.6], ["rays", 0]]:
		(_beacon.material_override as ShaderMaterial).set_shader_parameter(each[0], each[1])
	_light.light_color = Color(1.0, 0.82, 0.55)
	_light.omni_range = 14.0
	_light.light_energy = 5.0 * DayCycle.eye
	_light.position = Vector3(0.0, 0.0, 0.7)
	_light.visible = false
	_body.add_child(_light)
	_haze = _make_haze()
	_body.add_child(_haze)
	_wire.mesh = _wire_mesh
	_wire_material.shader = WIRE
	_wire.material_override = _wire_material
	_wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wire)
	_add_point(muzzle.origin)
	follow(muzzle.origin, -muzzle.basis.z, 0.0)


func follow(at: Vector3, direction: Vector3, age: float) -> void:
	var up := Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	_body.global_transform = Transform3D(Basis.looking_at(direction, up).rotated(direction.normalized(), sin(age * 1.9) * 0.12), at)
	set_open(clampf((age - 0.02) / FOLD_SECONDS, 0.0, 1.0))
	var burning := age >= _definition.motor_on_s and age < _definition.motor_off_s
	_light.visible = burning
	_haze.emitting = burning
	for flame in _flames:
		flame.visible = burning
		if burning:
			flame.scale = Vector3.ONE * float(flame.get_meta("size")) * _rng.randf_range(0.85, 1.2)
			var material := flame.material_override as ShaderMaterial
			material.set_shader_parameter("seed", _rng.randf_range(0.0, 100.0))
			material.set_shader_parameter("intensity", 0.8)
	if _definition.trails_wire and _points[_points.size() - 1].distance_to(at) > WIRE_STEP_M and _points.size() < WIRE_POINTS_MAX:
		_add_point(at)


## 0 alas, aletas y sonda guardadas; 1 abiertas.
func set_open(t: float) -> void:
	for k in _blades.size():
		# Las alas se abren hacia adelante y las aletas hacia atrás: duermen dobladas al revés, casi al ras.
		var fold := deg_to_rad(86.0) * (1.0 - t) * (-1.0 if k < 4 else 1.0)
		_blades[k].transform = _blade_rest[k] * Transform3D(Basis(Vector3.RIGHT, fold), Vector3.ZERO)
	if _probe != null:
		_probe.position = _probe_rest + Vector3(0.0, 0.0, PROBE_TRAVEL * (1.0 - t))


func finish(at: Vector3) -> void:
	_add_point(at)
	_body.visible = false
	_haze.emitting = false
	_done_for = 0.0


func _process(delta: float) -> void:
	# JUG-295: sin cables solo queda esperar a que se deshaga el humo.
	if not _definition.trails_wire:
		if _done_for >= 0.0:
			_done_for += delta
			if _done_for >= _haze.lifetime:
				queue_free()
		return
	# Los cables caen despacio hasta el suelo.
	for i in _points.size():
		_points[i].y = maxf(_points[i].y - FALL_SPEED * delta * minf(float(i) * 0.5, 1.0), _floors[i])
	if _done_for >= 0.0:
		_done_for += delta
		_wire_material.set_shader_parameter("fade", smoothstep(WIRE_LINGER, WIRE_LINGER * 0.6, _done_for))
		if _done_for >= WIRE_LINGER:
			queue_free()
			return
	_draw_wire()


func _add_point(at: Vector3) -> void:
	_points.append(at)
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, at + Vector3.DOWN * 60.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray) if Engine.is_in_physics_frame() else {}
	_floors.append(float((hit["position"] as Vector3).y) + 0.03 if not hit.is_empty() else at.y - 2.5)


## Dos cintas finas (el sombreador las abre hacia la cámara, nunca menos de un pixel); cerca del lanzador salen ruladas.
func _draw_wire() -> void:
	var line := _points.duplicate()
	if _done_for < 0.0:
		line.append(_body.global_transform * Vector3(0.0, 0.0, 0.58))
	_wire_mesh.clear_surfaces()
	var n := line.size()
	if n < 2:
		return
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for w in 2:
		var base := vertices.size()
		var sideways := _start.basis.x * (0.05 if w == 0 else -0.05)
		for i in n:
			var tangent := (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized()
			var curl := 0.22 * exp(-float(i) * 0.12) * minf(float(i), 1.0)
			var at := line[i] + sideways * (1.0 + minf(i, 8) * 0.5) + Vector3(sin(i * 2.3 + w * 2.0), sin(i * 3.1 + w), 0.0) * curl
			for s: float in [-1.0, 1.0]:
				vertices.append(at)
				normals.append(tangent)
				uvs.append(Vector2(s, line[0].distance_to(line[i])))
			if i > 0:
				var q := base + i * 2
				indices.append_array(PackedInt32Array([q - 2, q - 1, q, q, q - 1, q + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_wire_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _sprite(quad: QuadMesh, mode: String) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = FLASH
	material.set_shader_parameter(mode, true)
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 2.0
	_body.add_child(node)
	return node


## Velo gris fino que deja el motor.
func _make_haze() -> GPUParticles3D:
	var haze := GPUParticles3D.new()
	haze.amount = 90
	haze.lifetime = 1.8
	haze.local_coords = false
	haze.emitting = false
	haze.fract_delta = true
	haze.visibility_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 200, 800))
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.5
	process.gravity = Vector3(0.0, 0.25, 0.0)
	process.initial_velocity_min = 0.3
	process.initial_velocity_max = 1.2
	process.spread = 180.0
	process.angle_max = 360.0
	process.scale_min = 0.8
	process.scale_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.0))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.8, 0.79, 0.76, 0.0), Color(0.78, 0.77, 0.74, 0.16), Color(0.75, 0.74, 0.72, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	haze.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	quad.material = soft_material()
	haze.draw_pass_1 = quad
	return haze


## Material de bocanada suave que mira a la cámara (también MissileDebris).
static func soft_material() -> StandardMaterial3D:
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var disc := Gradient.new()
	disc.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	disc.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	soft.gradient = disc
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = soft
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.proximity_fade_enabled = true
	return material

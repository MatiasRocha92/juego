class_name MissileBurst
extends RefCounted

## JUG-287: lo que ExplosionEffect dibuja cuando explota un misil (ExplosiveDefinition.missile_blast) en vez de la tierra de
## la artillería: varias bolas de fuego, muchas chispas al rojo y poca tierra. Todo se inclina hacia donde venía el misil.
## El humo y el polvo son del fluido (SmokeFluid.add_missile_blast) y los pedazos, de MissileDebris.

const FIREBALL: Shader = preload("res://game/effects/impact_fireball.gdshader")
const SPARKS_PER_ROOT: float = 260.0
const FORWARD_SPARKS: float = 0.45
const BALLS: int = 9
## Cuánto sigue la inercia: contra algo que no lo frena (árbol) y contra algo duro.
const PASS_THROUGH: float = 1.0
const STOPPED: float = 0.25

var _material: ShaderMaterial
var _age: float = 0.0


## `carry` 0–1: cuánto del fuego y las chispas sigue de largo en `incoming`.
func build(effect: ExplosionEffect, start: Vector3, root: float, incoming: Vector3, carry: float, rng: RandomNumberGenerator) -> void:
	var ahead := incoming.normalized() if incoming.length_squared() > 0.01 else Vector3.UP
	_material = ShaderMaterial.new()
	_material.shader = FIREBALL
	var quad := QuadMesh.new()
	quad.material = _material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = BALLS
	var balls := MultiMeshInstance3D.new()
	balls.name = "Fireballs"
	balls.multimesh = mm
	balls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.add_child(balls)
	balls.top_level = true
	balls.global_transform = Transform3D.IDENTITY
	for i in BALLS:
		var f := float(i) / (BALLS - 1)
		var out := Vector3(rng.randfn(), rng.randfn() * 0.6 + 0.4, rng.randfn()) * 0.42 * root
		var at := start + (Vector3.ZERO if i == 0 else out + ahead * carry * f * 3.4 * root)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		mm.set_instance_color(i, Color(1.0, 1.15 if i == 0 else rng.randf_range(0.6, 0.95), 0.0))
		mm.set_instance_custom_data(i, Color(0.045 * f, rng.randf() * 40.0, (2.9 if i == 0 else rng.randf_range(1.2, 2.2)) * root, rng.randf_range(0.28, 0.5)))
	mm.custom_aabb = AABB(start - Vector3.ONE * 14.0, Vector3.ONE * 28.0)
	var sparks := mini(roundi(SPARKS_PER_ROOT * root), EjectaStreaks.MAX_STREAKS - 120)
	for i in sparks:
		var any := Vector3(rng.randfn(), rng.randfn() + 0.25, rng.randfn()).normalized()
		var follows := rng.randf() < FORWARD_SPARKS
		var dir := (ahead * lerpf(0.4, 2.4, carry) + any).normalized() if follows else any
		var speed := rng.randf_range(14.0, 62.0) * (1.0 + 0.5 * carry if follows else 1.0)
		effect.streaks.add(start + dir * 0.25, dir * speed, rng.randf_range(0.7, 2.2), rng.randf_range(0.02, 0.05),
			Color(0.1, 0.08, 0.07, 0.6), rng.randf_range(0.4, 1.5))
	# Algo de tierra y terrones, solo si explotó cerca del suelo.
	for i in roundi(10.0 * root):
		var dir := ExplosionEffect._dir(rng.randf() * TAU, rng.randf_range(20.0, 70.0))
		effect.clods.add(start + dir * 0.3, (dir + ahead * 0.4 * carry) * rng.randf_range(5.0, 12.0), rng.randf_range(0.05, 0.14),
			Color(0.17, 0.14, 0.11), rng)


func step(delta: float) -> void:
	_age += delta
	_material.set_shader_parameter("now", _age)

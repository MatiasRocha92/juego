class_name TracerEffect
extends MeshInstance3D

## Trazo visual de un disparo. Solo presentación: el impacto ya lo resolvió el raycast.

## Grosor y duración pensados para la cámara táctica: con 0,04 m el trazo medía < 1 px.
const LIFETIME: float = 0.12
const WIDTH: float = 0.1
const COLOR: Color = Color(1.0, 0.85, 0.4)
const FLASH_RADIUS: float = 0.09
const FLASH_LIFETIME: float = 0.06
const FLASH_COLOR: Color = Color(1.0, 0.95, 0.6)


static func spawn(parent: Node3D, from: Vector3, to: Vector3) -> TracerEffect:
	var length := from.distance_to(to)
	if length < 0.01:
		return null
	var box := BoxMesh.new()
	box.size = Vector3(WIDTH, WIDTH, length)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = COLOR

	var tracer := TracerEffect.new()
	tracer.mesh = box
	tracer.material_override = material
	parent.add_child(tracer)
	var up := Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT
	tracer.look_at_from_position((from + to) * 0.5, to, up)

	var tween := tracer.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, LIFETIME)
	tween.tween_callback(tracer.queue_free)
	_spawn_flash(parent, from)
	return tracer


## Fogonazo en la boca del arma (D112): una esfera brillante que se apaga en FLASH_LIFETIME.
static func _spawn_flash(parent: Node3D, at: Vector3) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = FLASH_RADIUS
	sphere.height = FLASH_RADIUS * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = FLASH_COLOR
	var flash := MeshInstance3D.new()
	flash.name = "MuzzleFlash"
	flash.mesh = sphere
	flash.material_override = material
	parent.add_child(flash)
	flash.global_position = at
	var tween := flash.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, FLASH_LIFETIME)
	tween.tween_callback(flash.queue_free)

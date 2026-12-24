class_name OrderMarker
extends MeshInstance3D

## Marca temporal en el suelo: verde en cada destino aceptado y roja, más grande, donde se
## hizo clic si alguna unidad rechazó la orden. Se desvanece sola.

const LIFETIME: float = 1.2
const ACCEPTED_COLOR: Color = Color(0.35, 1.0, 0.45)
const REJECTED_COLOR: Color = Color(1.0, 0.25, 0.2)
const REJECTED_SCALE: float = 1.8


static func spawn(parent: Node3D, at: Vector3, accepted: bool) -> OrderMarker:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.35
	torus.outer_radius = 0.5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = ACCEPTED_COLOR if accepted else REJECTED_COLOR

	var marker := OrderMarker.new()
	marker.mesh = torus
	marker.material_override = material
	parent.add_child(marker)
	marker.global_position = at + Vector3.UP * 0.05
	if not accepted:
		marker.scale = Vector3.ONE * REJECTED_SCALE

	var tween := marker.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, LIFETIME)
	tween.tween_callback(marker.queue_free)
	return marker

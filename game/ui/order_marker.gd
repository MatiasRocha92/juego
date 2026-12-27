class_name OrderMarker
extends MeshInstance3D

## Marca temporal en el suelo: verde en cada destino aceptado y roja, más grande, donde se
## hizo clic si alguna unidad rechazó la orden. Se desvanece sola.

const LIFETIME: float = 1.2
const ACCEPTED_COLOR: Color = Color(0.35, 1.0, 0.45)
const REJECTED_COLOR: Color = Color(1.0, 0.25, 0.2)
const REJECTED_SCALE: float = 1.8
const NOTE_LIFETIME: float = 3.0


## JUG-296: con `note`, el motivo del rechazo escrito sobre la marca (NOTE_LIFETIME s).
static func spawn(parent: Node3D, at: Vector3, accepted: bool, note: String = "") -> OrderMarker:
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
	if not note.is_empty():
		var label := Label3D.new()
		label.name = "OrderNote"
		label.text = note
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0012
		label.font_size = 30
		label.outline_size = 10
		label.modulate = REJECTED_COLOR.lightened(0.45)
		label.render_priority = 5
		parent.add_child(label)
		label.global_position = at + Vector3.UP * 2.2
		var fade := label.create_tween()
		fade.tween_interval(NOTE_LIFETIME)
		fade.tween_callback(label.queue_free)

	var tween := marker.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, LIFETIME)
	tween.tween_callback(marker.queue_free)
	return marker

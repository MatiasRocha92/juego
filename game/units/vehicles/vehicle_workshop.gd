class_name VehicleWorkshop
extends Node3D

## JUG-226: taller de campaña (zona rectangular en el suelo). Solo ahí se repara el aro de la torreta: el vehículo
## tiene que entrar y quedarse quieto el tiempo de la ficha (VehicleDefinition.ring_repair_seconds); lo maneja
## VehicleDamageModel. El dibujo es un recuadro en el suelo (geometría provisional).

const COLOR: Color = Color(0.95, 0.75, 0.2)

## Medio tamaño de la zona (x, z) en el sistema del taller.
@export var half_extent: Vector2 = Vector2(6.0, 7.0)
@export var display_name: String = "Taller"


## El punto `world` está dentro de la zona (en planta).
func contains(world: Vector3) -> bool:
	var local := global_transform.affine_inverse() * world
	return absf(local.x) <= half_extent.x and absf(local.z) <= half_extent.y


func _ready() -> void:
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = COLOR
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	var corners := [Vector3(-half_extent.x, 0.05, -half_extent.y), Vector3(half_extent.x, 0.05, -half_extent.y),
		Vector3(half_extent.x, 0.05, half_extent.y), Vector3(-half_extent.x, 0.05, half_extent.y)]
	for i in 4:
		mesh.surface_add_vertex(corners[i])
		mesh.surface_add_vertex(corners[(i + 1) % 4])
		# Rayas en diagonal para que se lea como zona.
		mesh.surface_add_vertex(corners[i] * Vector3(0.5, 1.0, 0.5))
		mesh.surface_add_vertex(corners[(i + 1) % 4] * Vector3(0.5, 1.0, 0.5))
	mesh.surface_end()
	var outline := MeshInstance3D.new()
	outline.name = "Outline"
	outline.mesh = mesh
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outline)
	var label := Label3D.new()
	label.name = "Label"
	label.text = display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 2.5, -half_extent.y)
	label.font_size = 64
	label.modulate = COLOR
	add_child(label)

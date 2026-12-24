class_name SoundListenerState
extends RefCounted

## Dónde escucha el jugador (D409): el punto del suelo en el centro de la pantalla (el pivote de
## TacticalCamera), el alto de la cámara y su giro. SoundService lo copia de la cámara una vez por
## cuadro, sin escribirla.

var ground_point: Vector3 = Vector3.ZERO
## Alto de la cámara sobre el pivote (m): `sin(inclinación) × distancia`.
var camera_height: float = 0.0
## Giro horizontal de la cámara (radianes, `rotation.y` del pivote).
var yaw: float = 0.0


func copy_from_camera(camera: TacticalCamera) -> void:
	ground_point = camera.global_position
	camera_height = sin(deg_to_rad(camera.pitch_degrees())) * camera.distance
	yaw = camera.global_rotation.y


func set_point(point: Vector3, height: float = 0.0, new_yaw: float = 0.0) -> void:
	ground_point = point
	camera_height = height
	yaw = new_yaw

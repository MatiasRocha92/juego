class_name DriverFeed
extends SubViewportContainer

## JUG-299: señal POV del monitor chico: la cámara del conductor del vehículo elegido, en una segunda cámara de baja
## resolución que se dibuja pocas veces por segundo (cada dibujo recorre el mapa otra vez).

const FEED_SIZE: Vector2i = Vector2i(388, 292)
const FRAMES_BETWEEN: int = 6

var vehicle: TrackedVehicle
var camera := Camera3D.new()
var _view := SubViewport.new()
var _hidden: Array[GeometryInstance3D] = []


func _init() -> void:
	name = "DriverFeed"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = false
	visible = false
	_view.size = FEED_SIZE
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.positional_shadow_atlas_size = 0
	add_child(_view)
	camera.fov = GunnerState.DRIVER_FOV
	camera.cull_mask = 0xFFFFF & ~GunnerView.OWN_LAYER
	camera.far = 600.0
	_view.add_child(camera)


## Muestra lo que ve el conductor de `v` (null: apaga la señal).
func show_vehicle(v: TrackedVehicle) -> void:
	if v == vehicle:
		return
	vehicle = v
	visible = v != null
	if v != null:
		_draw_now()
	else:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Ajusta la imagen a `rect`.
func place(rect: Rect2) -> void:
	position = rect.position
	size = Vector2(FEED_SIZE)
	scale = rect.size / Vector2(FEED_SIZE)


func _process(_delta: float) -> void:
	if vehicle == null or not is_visible_in_tree() or Engine.get_process_frames() % FRAMES_BETWEEN != 0:
		return
	if not is_instance_valid(vehicle):
		show_vehicle(null)
		return
	_draw_now()


func _draw_now() -> void:
	camera.global_transform = GunnerView.driver_frame(vehicle, vehicle.global_transform)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE

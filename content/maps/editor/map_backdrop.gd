class_name MapBackdrop
extends Node3D

## JUG-185: imagen de fondo para calcar en el creador de mapas (un plano, una foto aérea o un mapa
## escaneado). Se proyecta sobre el terreno con un Decal, con transparencia, y se mueve, gira y escala;
## la escala se calibra con dos puntos y los metros reales entre ellos.
## - Los datos (centro, giro, tamaño, transparencia, visible y nombre de archivo) van en
##   `MapData.backdrop`; este nodo solo los dibuja y guarda la imagen.
## - La imagen se copia junto al mapa (MAPS_DIR/<id_del_mapa>.calco.<ext>) al guardar: el mapa no
##   depende de dónde estaba la foto en el disco y se puede llevar con su imagen. Si falta, el mapa
##   abre igual, sin imagen y con un aviso (los datos se conservan para volver a cargarla).
## - Solo existe en la escena del creador: la partida y las pruebas de juego no la conocen.

const FILE_SUFFIX: String = ".calco."
const EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]
## Archivos más grandes no se cargan (una foto de 64 MB ya es mucho para calcar).
const MAX_FILE_BYTES: int = 64 * 1024 * 1024
## Lado mayor de la textura que se dibuja (la imagen guardada queda entera).
const DISPLAY_MAX_PX: int = 4096
## Alto de la caja del Decal: proyecta sobre todo el relieve posible del mapa.
const PROJECTION_HEIGHT: float = 2000.0
## No pinta las paredes (solo lo que mira hacia arriba).
const NORMAL_FADE: float = 0.5
const DEFAULT_OPACITY: float = 0.6
const MARKER_COLOR: Color = Color(1.0, 0.35, 0.85)
## Capa de dibujo que recibe la imagen: solo los trozos del terreno del creador (MapTerrain.chunk_layers);
## ni casas, ni objetos, ni caminos, ni pasto.
const RECEIVER_LAYER: int = 1 << 18

var map: MapData
## Bytes del archivo de imagen tal cual (para copiarlo al guardar) y su extensión.
var image_bytes := PackedByteArray()
var image_ext: String = ""
## Tamaño en píxeles de la imagen original.
var image_size := Vector2i.ZERO
## Calibrar: puntos marcados en el mapa (INF: falta).
var calibrate_a := Vector3.INF
var calibrate_b := Vector3.INF

var _decal: Decal
var _texture: ImageTexture
## Archivo (de MapData.backdrop.file) al que corresponde la imagen en memoria.
var _image_file: String = ""
## Nombre del archivo que eligió el usuario (para mostrarlo).
var _source_name: String = ""
var _markers: MeshInstance3D
var _marker_mesh: ImmediateMesh
## Medio lado de las cruces de calibrar (m); el editor lo agranda al alejar la cámara.
var _marker_size: float = 1.5


func _ready() -> void:
	_decal = Decal.new()
	_decal.name = "Decal"
	_decal.normal_fade = NORMAL_FADE
	_decal.upper_fade = 0.0
	_decal.lower_fade = 0.0
	_decal.cull_mask = RECEIVER_LAYER
	_decal.visible = false
	add_child(_decal)
	_marker_mesh = ImmediateMesh.new()
	_markers = MeshInstance3D.new()
	_markers.name = "CalibrationMarkers"
	_markers.mesh = _marker_mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	material.albedo_color = MARKER_COLOR
	_markers.material_override = material
	_markers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_markers)


static func path_for(map_id: String, ext: String) -> String:
	return MapData.MAPS_DIR.path_join(map_id + FILE_SUFFIX + ext)


func has_image() -> bool:
	return _texture != null and not map.backdrop.is_empty() and str(map.backdrop.get("file", "")) == _image_file


## Al abrir un mapa: carga su imagen si la tiene. Devuelve un aviso (vacío: todo bien).
func open(data: MapData) -> String:
	map = data
	clear_calibration()
	_texture = null
	_image_file = ""
	image_bytes = PackedByteArray()
	image_ext = ""
	image_size = Vector2i.ZERO
	var warning := ""
	if not map.backdrop.is_empty():
		var file := str(map.backdrop.get("file", ""))
		var path := MapData.MAPS_DIR.path_join(file)
		if file.is_empty() or not FileAccess.file_exists(path):
			warning = "No se encontró la imagen de fondo «%s»: el mapa se abrió sin ella (cargala de nuevo en la página Calco)." % file
		else:
			var error := _read(path)
			if not error.is_empty():
				warning = "La imagen de fondo «%s» no se pudo leer (%s): el mapa se abrió sin ella." % [file, error]
			else:
				_image_file = file
	refresh()
	return warning


## Lee una imagen del disco (PNG, JPG o WEBP). Devuelve el problema (vacío: se cargó). No toca el mapa.
func read_file(path: String) -> String:
	return _read(path)


func _read(path: String) -> String:
	var ext := path.get_extension().to_lower()
	if not EXTENSIONS.has(ext):
		return "solo PNG, JPG o WEBP"
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return "no se pudo abrir el archivo (%s)" % error_string(FileAccess.get_open_error())
	if bytes.size() > MAX_FILE_BYTES:
		return "pesa %d MB; el máximo es %d MB" % [bytes.size() / 1048576, MAX_FILE_BYTES / 1048576]
	# La cabecera dice qué es de verdad (un archivo renombrado no llega al decodificador de Godot).
	var kind := _kind_of(bytes)
	if kind.is_empty():
		return "el archivo no es una imagen PNG, JPG o WEBP válida"
	var image := Image.new()
	var error := OK
	match kind:
		"png":
			error = image.load_png_from_buffer(bytes)
		"webp":
			error = image.load_webp_from_buffer(bytes)
		_:
			error = image.load_jpg_from_buffer(bytes)
	if error != OK or image.is_empty():
		return "el archivo no es una imagen válida"
	ext = kind
	image_size = image.get_size()
	var longest := maxi(image_size.x, image_size.y)
	if longest > DISPLAY_MAX_PX:
		var factor := float(DISPLAY_MAX_PX) / longest
		image.resize(maxi(int(image_size.x * factor), 1), maxi(int(image_size.y * factor), 1), Image.INTERPOLATE_LANCZOS)
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	_texture = ImageTexture.create_from_image(image)
	image_bytes = bytes
	image_ext = "jpg" if ext == "jpeg" else ext
	_source_name = path.get_file()
	return ""


## Tipo de imagen según los primeros bytes ("png", "jpg", "webp" o vacío).
static func _kind_of(bytes: PackedByteArray) -> String:
	if bytes.size() >= 8 and bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47:
		return "png"
	if bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8 and bytes[2] == 0xFF:
		return "jpg"
	if bytes.size() >= 12 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		return "webp"
	return ""


## Datos nuevos de la imagen recién leída: centrada en el mapa y del ancho del mapa (su lado mayor).
func fitted_settings(keep: Dictionary = {}) -> Dictionary:
	var side := float(map.size_m)
	var aspect := float(image_size.y) / maxf(image_size.x, 1.0)
	var width := side if aspect <= 1.0 else side / aspect
	return MapData.normalize_backdrop({"file": map.map_id + FILE_SUFFIX + image_ext, "source": _source_name, "x": 0.0, "z": 0.0, "yaw": 0.0,
		"width": width, "height": width * aspect, "opacity": float(keep.get("opacity", DEFAULT_OPACITY)), "visible": true})


## La imagen leída pasa a ser la del mapa con `settings` (fitted_settings).
func adopt(settings: Dictionary) -> void:
	_image_file = str(settings.get("file", ""))


## Al guardar el mapa con el id `map_id`: escribe la imagen junto al mapa (y cambia su nombre si el mapa
## cambió de nombre). Sin imagen, borra la que hubiera quedado de antes con ese id.
func write_for(map_id: String) -> Error:
	if map.backdrop.is_empty() or image_bytes.is_empty() or str(map.backdrop.get("file", "")) != _image_file:
		if map.backdrop.is_empty():
			for ext in ["png", "jpg", "webp"]:
				if FileAccess.file_exists(path_for(map_id, ext)):
					DirAccess.remove_absolute(path_for(map_id, ext))
		return OK
	var file_name := map_id + FILE_SUFFIX + image_ext
	var path := MapData.MAPS_DIR.path_join(file_name)
	DirAccess.make_dir_recursive_absolute(MapData.MAPS_DIR)
	if not FileAccess.file_exists(path) or FileAccess.get_file_as_bytes(path) != image_bytes:
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out == null:
			return FileAccess.get_open_error()
		out.store_buffer(image_bytes)
		out.close()
	map.backdrop["file"] = file_name
	_image_file = file_name
	return OK


## Dibuja la imagen con los datos de MapData.backdrop.
func refresh() -> void:
	if _decal == null:
		return
	var settings := map.backdrop if map != null else {}
	var shown := has_image() and bool(settings.get("visible", true))
	_decal.visible = shown
	if not shown:
		return
	_decal.texture_albedo = _texture
	_decal.size = Vector3(float(settings["width"]), PROJECTION_HEIGHT, float(settings["height"]))
	_decal.position = Vector3(float(settings["x"]), 0.0, float(settings["z"]))
	_decal.rotation = Vector3(0.0, deg_to_rad(-float(settings["yaw"])), 0.0)
	_decal.modulate = Color(1, 1, 1, float(settings["opacity"]))
	_decal.albedo_mix = 1.0


func is_drawn() -> bool:
	return _decal != null and _decal.visible and _decal.texture_albedo != null


func decal() -> Decal:
	return _decal


## Punto del mapa (x, z) a coordenadas de la imagen (0–1, desde su esquina de arriba a la izquierda).
func uv_at(point: Vector3) -> Vector2:
	var settings := map.backdrop
	var local := Vector2(point.x - float(settings["x"]), point.z - float(settings["z"])).rotated(deg_to_rad(-float(settings["yaw"])))
	return Vector2(local.x / float(settings["width"]) + 0.5, local.y / float(settings["height"]) + 0.5)


# --- Calibrar la escala --------------------------------------------------------------------------------

func clear_calibration() -> void:
	calibrate_a = Vector3.INF
	calibrate_b = Vector3.INF
	_draw_markers()


## Marca el próximo punto (el primero, el segundo o vuelve a empezar). Devuelve cuántos hay.
func mark(point: Vector3) -> int:
	if not calibrate_a.is_finite() or calibrate_b.is_finite():
		calibrate_a = point
		calibrate_b = Vector3.INF
	else:
		calibrate_b = point
	_draw_markers()
	return 2 if calibrate_b.is_finite() else 1


## Distancia en el mapa (horizontal) entre los dos puntos marcados (0: faltan).
func marked_distance() -> float:
	if not calibrate_a.is_finite() or not calibrate_b.is_finite():
		return 0.0
	return Vector2(calibrate_a.x - calibrate_b.x, calibrate_a.z - calibrate_b.z).length()


## Datos con la escala corregida: lo que hay entre los dos puntos pasa a medir `meters`. El primer punto
## queda quieto (la imagen crece o se achica alrededor de él). Vacío si no se puede.
func calibrated_settings(meters: float) -> Dictionary:
	var measured := marked_distance()
	if measured < 0.01 or meters <= 0.0 or map.backdrop.is_empty():
		return {}
	var factor := meters / measured
	var settings := map.backdrop.duplicate()
	settings["width"] = float(settings["width"]) * factor
	settings["height"] = float(settings["height"]) * factor
	settings["x"] = calibrate_a.x + (float(settings["x"]) - calibrate_a.x) * factor
	settings["z"] = calibrate_a.z + (float(settings["z"]) - calibrate_a.z) * factor
	return MapData.normalize_backdrop(settings)


func set_marker_size(size: float) -> void:
	if absf(size - _marker_size) > _marker_size * 0.1:
		_marker_size = size
		_draw_markers()


func _draw_markers() -> void:
	if _marker_mesh == null:
		return
	_marker_mesh.clear_surfaces()
	var points: Array[Vector3] = []
	for point in [calibrate_a, calibrate_b]:
		if point.is_finite():
			points.append(point)
	if points.is_empty():
		return
	_marker_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for point in points:
		# Una cruz y un poste en cada punto.
		for offset: Vector3 in [Vector3(_marker_size, 0, 0), Vector3(0, 0, _marker_size)]:
			_marker_mesh.surface_add_vertex(point - offset + Vector3.UP * 0.2)
			_marker_mesh.surface_add_vertex(point + offset + Vector3.UP * 0.2)
		_marker_mesh.surface_add_vertex(point)
		_marker_mesh.surface_add_vertex(point + Vector3.UP * _marker_size * 4.0)
	if points.size() == 2:
		_marker_mesh.surface_add_vertex(points[0] + Vector3.UP * 0.3)
		_marker_mesh.surface_add_vertex(points[1] + Vector3.UP * 0.3)
	_marker_mesh.surface_end()

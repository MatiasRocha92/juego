class_name LightShafts
extends Node

## JUG-335 (D649): luz volumétrica. Una bruma baja y fina recibe las luces de la escena con sus sombras: rayos de sol y de luna
## entre los árboles y por las ventanas, y el aire encendido alrededor de explosiones, disparos y fuegos.
## Usa la niebla volumétrica de Godot (Forward+), una caja que sigue a la cámara. La cantidad de bruma sale de la hora (DayCycle).
## Solo dibujo: no cambia lo que ven los soldados. Se apaga en el menú de Esc (HudSettings.light_shafts).

const SHADER: Shader = preload("res://game/world/light_shafts.gdshader")
## Por hora: [hora, bruma por metro a ras del suelo, bancos (0–1), alto de la capa (m), parte de la luz del sol o la luna en el aire].
const KEYS: Array[Array] = [
	[0.0, 0.007, 0.35, 16.0, 6.0],
	[4.5, 0.009, 0.5, 13.0, 5.0],
	[6.2, 0.010, 0.5, 14.0, 5.5],
	[8.5, 0.006, 0.35, 17.0, 5.0],
	[11.4, 0.0035, 0.2, 20.0, 3.0],
	[16.5, 0.0045, 0.2, 20.0, 3.5],
	[19.2, 0.008, 0.3, 17.0, 5.5],
	[20.8, 0.008, 0.35, 16.0, 5.0],
	[24.0, 0.007, 0.35, 16.0, 6.0],
]
## Hacia dónde va la luz: positivo, se ve más mirando hacia el sol.
const ANISOTROPY: float = 0.45
## Rejilla de la niebla (ancho y alto, fondo).
const GRID: Vector2i = Vector2i(128, 96)
## Desde arriba la mirada atraviesa mucha más bruma y taparía el mapa: con la cámara a HIGH.y metros queda HIGH_SHARE.
const HIGH := Vector2(6.0, 40.0)
const HIGH_SHARE: float = 0.18
## Cuánto encienden el aire el fuego, las explosiones y los disparos (la bruma es fina).
const FIRE_AIR: float = 1.4
## Polvo en el aire de las casas: el rayo de una ventana mide pocos metros y con la bruma de afuera no se vería.
const ROOM_DENSITY: float = 0.055
const WIND := Vector3(0.9, 0.0, 0.35)
const BOX_HEIGHT: float = 70.0

static var _noise: NoiseTexture3D
static var _share: float = 1.0

var day: DayCycle
## (Vector3) -> float: altura del terreno bajo un punto. Vacío: 0.
var ground_under: Callable
var _ground: float = 0.0
var _volume := FogVolume.new()
var _material := ShaderMaterial.new()
var _rooms: Array[FogVolume] = []
var _room_material := ShaderMaterial.new()
var _time: float = 0.0
var _density: float = 0.0
var _placed: bool = false


## Lo pone en la escena que maneja `cycle`. null si no hay ciclo.
static func attach(parent: Node, cycle: DayCycle, ground: Callable = Callable()) -> LightShafts:
	if cycle == null:
		return null
	var shafts := LightShafts.new()
	shafts.name = "LightShafts"
	shafts.day = cycle
	shafts.ground_under = ground
	parent.add_child(shafts)
	return shafts


func _ready() -> void:
	if _noise == null:
		_noise = NoiseTexture3D.new()
		_noise.width = 64
		_noise.height = 64
		_noise.depth = 64
		_noise.seamless = true
		var noise := FastNoiseLite.new()
		noise.seed = 335
		noise.frequency = 0.05
		noise.fractal_octaves = 3
		_noise.noise = noise
	_material.shader = SHADER
	_room_material.shader = SHADER
	_room_material.set_shader_parameter(&"indoor", 1.0)
	_material.set_shader_parameter(&"noise_tex", _noise)
	_volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	_volume.material = _material
	add_child(_volume)
	var air := day.environment
	air.volumetric_fog_density = 0.0
	air.volumetric_fog_albedo = Color.WHITE
	air.volumetric_fog_anisotropy = ANISOTROPY
	air.volumetric_fog_ambient_inject = 0.0
	air.volumetric_fog_gi_inject = 0.0
	air.volumetric_fog_sky_affect = 0.4
	air.volumetric_fog_detail_spread = 1.6
	RenderingServer.environment_set_volumetric_fog_volume_size(GRID.x, GRID.y)
	day.changed.connect(_apply)
	HudSettings.shared().changed.connect(_apply)
	_apply()


## Aire con polvo dentro de `box`, en el marco `frame` (el interior de una casa).
func add_room(frame: Transform3D, box: AABB) -> void:
	var room := FogVolume.new()
	room.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	room.size = box.size
	room.material = _room_material
	room.visible = HudSettings.shared().light_shafts
	add_child(room)
	room.global_transform = frame * Transform3D(Basis.IDENTITY, box.get_center())
	_rooms.append(room)


## Una por casa, del tamaño de sus paredes.
func add_houses(structures: Array[DestructibleStructure]) -> void:
	for structure in structures:
		if structure.building == null or structure.graph == null:
			continue
		var box := AABB()
		for i in structure.graph.element_count():
			if structure.graph.kinds[i] == StructureGraph.Kind.WALL:
				var part := structure.graph.world_box(i)
				box = part if box.size == Vector3.ZERO else box.merge(part)
		if box.has_volume():
			add_room(structure.global_transform, box)


static func at_hour(hour: float) -> Array:
	for i in range(1, KEYS.size()):
		if hour <= float(KEYS[i][0]):
			var t := clampf(inverse_lerp(float(KEYS[i - 1][0]), float(KEYS[i][0]), hour), 0.0, 1.0)
			var out := []
			for k in range(1, 5):
				out.append(lerpf(KEYS[i - 1][k], KEYS[i][k], t))
			return out
	return KEYS[-1].slice(1)


func _apply() -> void:
	var on := HudSettings.shared().light_shafts
	day.environment.volumetric_fog_enabled = on
	_volume.visible = on
	for room in _rooms:
		room.visible = on
	set_process(on)
	if not on:
		return
	var air := at_hour(day.hour)
	_density = air[0]
	_material.set_shader_parameter(&"patchy", air[1])
	_material.set_shader_parameter(&"height", air[2])
	day.sun.light_volumetric_fog_energy = air[3]


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_time += delta
	_material.set_shader_parameter(&"drift", WIND * -_time)
	var at := camera.global_position
	if ground_under.is_valid():
		# De a poco: una loma bajo la cámara no hace saltar la capa.
		_ground = lerpf(float(ground_under.call(at)), _ground, exp(-delta * 0.8)) if _placed else float(ground_under.call(at))
		_placed = true
	_material.set_shader_parameter(&"ground", _ground)
	_share = share_for(at.y - _ground)
	_material.set_shader_parameter(&"density", _density * _share)
	_room_material.set_shader_parameter(&"density", ROOM_DENSITY * _share)
	var reach := reach_for(at.y - _ground)
	day.environment.volumetric_fog_length = reach
	_volume.size = Vector3(reach * 2.2, BOX_HEIGHT, reach * 2.2)
	_volume.global_position = Vector3(at.x, _ground + BOX_HEIGHT * 0.5 - 12.0, at.z)


## `light_volumetric_fog_energy` de una luz de fuego nueva: más con la cámara alta, porque hay menos bruma que encender.
static func fire_air() -> float:
	return FIRE_AIR / sqrt(_share)


static func share_for(height: float) -> float:
	return lerpf(1.0, HIGH_SHARE, smoothstep(HIGH.x, HIGH.y, height))


## Hasta dónde se calcula la luz en el aire: más lejos cuanto más alta la cámara.
static func reach_for(height: float) -> float:
	return clampf(90.0 + maxf(height, 0.0) * 1.4, 90.0, 340.0)

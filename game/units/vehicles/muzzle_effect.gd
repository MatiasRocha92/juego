class_name MuzzleEffect
extends Node3D

## Fogonazo en la boca del arma de un vehículo (JUG-214; JUG-224). Solo dibujo: lo dispara la señal
## `VehicleGun.fired`. Un nodo por arma, reutilizado en cada disparo (sin crear nodos por tiro).
## JUG-224 (dibujos/frames-disparo-bradley.png): primero el fuego y enseguida el humo. El fogonazo dura dos
## cuadros (FLASH_SECONDS): un núcleo blanco que mira a la cámara, un cono de llama hacia adelante y cuatro
## lóbulos en cruz alrededor de la boca (arriba, abajo y a los lados; vistos desde atrás también forman la
## cruz), con una luz breve. Cada tiro cambia un poco el largo, el giro y el ruido de la llama. El humo de los
## gases ya no son esferas: lo hace el fluido volumétrico (SmokeVolumes.add_muzzle_blast → add_muzzle_smoke).

const FLASH_SECONDS: float = 0.03
const FLASH_COLOR: Color = Color(1.0, 0.75, 0.4)
const SHADER: Shader = preload("res://game/effects/muzzle_flash.gdshader")
## Medidas de la llama (m): cono de adelante (largo, ancho en la boca), lóbulos de la cruz (largo, ancho) y
## lado del núcleo.
## JUG-246: más fuego («le falta el fuego al disparo»): núcleo blanco más chico (0,75 → 0,5: tapaba la llama naranja).
## JUG-247: «no sale fuego del cañón como un disparo real»: el fuego son bocanadas con ruido (FIRE_PUFFS: la bola de
## fuego de la boca, adelante, y los chorros del freno de boca a los dos costados); el cono y la cruz planos quedan
## finos y cortos, solo como el chorro rápido del centro.
const CONE_LENGTH: float = 1.3
const CONE_WIDTH: float = 0.32
const LOBE_LENGTH: float = 0.4
const LOBE_WIDTH: float = 0.2
## JUG-247: bocanadas de fuego: posición en el espacio de la boca (−Z adelante, X a los costados en horizontal) y tamaño
## (m). Cada tiro las corre, agranda y gira un poco al azar.
const FIRE_PUFFS: Array[Vector4] = [
	Vector4(0.0, 0.0, -0.3, 0.75), Vector4(0.0, 0.02, -0.75, 0.62), Vector4(0.0, 0.0, -1.15, 0.42),
	Vector4(0.32, 0.0, -0.05, 0.5), Vector4(0.68, 0.03, 0.0, 0.42), Vector4(1.0, 0.06, 0.04, 0.3),
	Vector4(-0.32, 0.0, -0.05, 0.5), Vector4(-0.68, 0.03, 0.0, 0.42), Vector4(-1.0, 0.06, 0.04, 0.3),
	Vector4(0.0, 0.22, -0.1, 0.3), Vector4(0.0, -0.2, -0.1, 0.28)]
const CORE_SIZE: float = 0.5
## JUG-245: destellos procedurales: cada tiro cambia el largo de cada lóbulo de la cruz y del cono (COLOR.r de la
## malla = número de rama; el sombreador sortea su largo con la semilla), y el núcleo tiene rayos de estrella en
## ángulos al azar. Además, chispitas de pólvora encendida que salen hacia adelante (MUZZLE_SPARKS, sin nodos por
## chispa: un EjectaStreaks por arma).
const MUZZLE_SPARKS: Vector2i = Vector2i(8, 18)
const SPARK_SPEED_M_S: Vector2 = Vector2(25.0, 70.0)
const SPARK_LIFE_S: Vector2 = Vector2(0.06, 0.22)
const SPARK_COLOR: Color = Color(1.0, 0.82, 0.45)
## Las herramientas lo apagan para comparar (sin fogonazo nuevo).
static var enabled: bool = true

## Disparos dibujados (pruebas).
var played: int = 0
var _flash_left: float = 0.0
var _age: float = 0.0
var _flame: MeshInstance3D
var _core: MeshInstance3D
var _flame_material: ShaderMaterial
var _core_material: ShaderMaterial
var _light: OmniLight3D
var _rng := RandomNumberGenerator.new()
var _length_scale: float = 1.0
var _sparks: EjectaStreaks
var _puffs: Array[MeshInstance3D] = []
var _puff_materials: Array[ShaderMaterial] = []
var _puff_base: Array[Vector4] = []


## JUG-291: tamaño del fogonazo (1: cañón de 25 mm; ametralladoras, menos).
var effect_scale: float = 1.0


func _ready() -> void:
	_rng.seed = hash(get_path())
	_flame_material = ShaderMaterial.new()
	_flame_material.shader = SHADER
	_flame = MeshInstance3D.new()
	_flame.name = "Flame"
	_flame.mesh = _flame_mesh()
	_flame.material_override = _flame_material
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.visible = false
	add_child(_flame)
	_core_material = ShaderMaterial.new()
	_core_material.shader = SHADER
	_core_material.set_shader_parameter("radial", true)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_core = MeshInstance3D.new()
	_core.name = "Core"
	_core.mesh = quad
	_core.material_override = _core_material
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.extra_cull_margin = 2.0
	_core.visible = false
	add_child(_core)
	for k in FIRE_PUFFS.size():
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("puff", true)
		var puff := MeshInstance3D.new()
		puff.name = "Fire%d" % k
		puff.mesh = quad
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.extra_cull_margin = 2.0
		puff.visible = false
		add_child(puff)
		_puffs.append(puff)
		_puff_materials.append(mat)
		_puff_base.append(FIRE_PUFFS[k])
	_sparks = EjectaStreaks.new()
	_sparks.name = "Sparks"
	_sparks.solids = null
	_sparks.set_drag(3.0)
	_sparks.set_exposure(0.012)
	_sparks.set_min_pixels(1.6)
	_sparks.set_taper(0.4)
	add_child(_sparks)
	_light = OmniLight3D.new()
	_light.light_volumetric_fog_energy = LightShafts.fire_air()
	_light.light_color = FLASH_COLOR
	_light.light_energy = 4.0 * DayCycle.eye
	_light.omni_range = 6.0
	_light.position = Vector3(0.0, 0.0, -0.4)
	_light.visible = false
	add_child(_light)


## Fogonazo en `muzzle` (mundo) hacia `direction`.
func play(muzzle: Transform3D, direction: Vector3) -> void:
	if not enabled:
		return
	played += 1
	var dir := direction.normalized()
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(dir, up).scaled(Vector3.ONE * effect_scale), muzzle.origin)
	# Cada tiro distinto: la cruz gira un poco, la llama cambia de largo y de ruido.
	_length_scale = _rng.randf_range(0.8, 1.2)
	_flame.rotation = Vector3(0.0, 0.0, _rng.randf_range(-0.3, 0.3))
	_flame_material.set_shader_parameter("seed", _rng.randf_range(0.0, 100.0))
	_core_material.set_shader_parameter("seed", _rng.randf_range(0.0, 100.0))
	_core_material.set_shader_parameter("rays", _rng.randi_range(3, 6))
	# JUG-247: cada bocanada de fuego corrida, de otro tamaño y otro ruido en cada tiro; los chorros de los costados, a
	# veces más largos de un lado.
	var side_gain := [_rng.randf_range(0.7, 1.25), _rng.randf_range(0.7, 1.25)]
	for k in _puffs.size():
		var b: Vector4 = FIRE_PUFFS[k]
		var gain := 1.0
		if absf(b.x) > 0.1:
			gain = side_gain[0] if b.x > 0.0 else side_gain[1]
		var jitter := Vector3(_rng.randf_range(-0.06, 0.06), _rng.randf_range(-0.06, 0.06), _rng.randf_range(-0.08, 0.08))
		_puff_base[k] = Vector4(b.x * gain + jitter.x, b.y + jitter.y, b.z * _length_scale + jitter.z,
			b.w * _rng.randf_range(0.8, 1.2) * sqrt(gain))
		_puff_materials[k].set_shader_parameter("seed", _rng.randf_range(0.0, 100.0))
		_puffs[k].visible = true
	var n := _rng.randi_range(MUZZLE_SPARKS.x, MUZZLE_SPARKS.y)
	for k in n:
		var spread := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * 0.22
		var life := _rng.randf_range(SPARK_LIFE_S.x, SPARK_LIFE_S.y)
		_sparks.add(muzzle.origin + dir * 0.2, (dir + spread).normalized() * _rng.randf_range(SPARK_SPEED_M_S.x, SPARK_SPEED_M_S.y),
			life, _rng.randf_range(0.012, 0.025), SPARK_COLOR, life)
	_age = 0.0
	_flash_left = FLASH_SECONDS
	_apply(0.0)
	_flame.visible = true
	_core.visible = true
	_light.visible = true


## Chispitas de pólvora vivas (pruebas).
func spark_count() -> int:
	return _sparks.count() if _sparks != null else 0


## Fogonazo visible ahora (pruebas).
func is_flashing() -> bool:
	return _flash_left > 0.0


func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	_age += delta
	if _flash_left <= 0.0:
		_flame.visible = false
		_core.visible = false
		_light.visible = false
		for puff in _puffs:
			puff.visible = false
		return
	_apply(_age / FLASH_SECONDS)


## `t` 0–1: el primer cuadro, entero; el segundo, más grande y más débil (los gases se abren y se enfrían).
func _apply(t: float) -> void:
	var grow := lerpf(1.0, 1.35, t)
	_flame.scale = Vector3(grow, grow, _length_scale * grow)
	_flame_material.set_shader_parameter("intensity", lerpf(1.0, 0.45, t))
	_core.scale = Vector3.ONE * CORE_SIZE * lerpf(1.0, 1.25, t)
	_core_material.set_shader_parameter("intensity", lerpf(1.0, 0.4, t))
	_light.light_energy = lerpf(4.0, 1.5, t) * DayCycle.eye
	# JUG-247: las bocanadas se abren y se enfrían (más grandes, más débiles) en el segundo cuadro.
	for k in _puffs.size():
		var b := _puff_base[k]
		var spread := lerpf(1.0, 1.3, t)
		_puffs[k].position = Vector3(b.x * spread, b.y * spread, b.z * spread)
		_puffs[k].scale = Vector3.ONE * b.w * lerpf(1.0, 1.4, t)
		_puff_materials[k].set_shader_parameter("intensity", lerpf(1.0, 0.5, t))


## Cono de adelante (dos planos cruzados a lo largo de −Z) y cuatro lóbulos en cruz: cada lóbulo es un plano
## que contiene el caño (se ve de costado o desde arriba) y otro perpendicular al caño (se ve desde atrás).
func _flame_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var forward := Vector3(0.0, 0.0, -1.0)
	st.set_color(Color(0.0, 0.0, 0.0))
	_quad(st, Vector3(0.0, 0.0, -0.02), forward, Vector3.RIGHT, CONE_LENGTH, CONE_WIDTH)
	st.set_color(Color(0.1, 0.0, 0.0))
	_quad(st, Vector3(0.0, 0.0, -0.02), forward, Vector3.UP, CONE_LENGTH, CONE_WIDTH)
	for k in 4:
		var out := Vector3(cos(TAU * k / 4.0), sin(TAU * k / 4.0), 0.0)
		var base := Vector3(0.0, 0.0, -0.08) + out * 0.03
		# Un poco hacia adelante, como sale el gas de un freno de boca.
		var lobe := (out + forward * 0.35).normalized()
		# JUG-245: número de rama en COLOR.r (el sombreador sortea su largo en cada tiro).
		st.set_color(Color(0.2 + 0.1 * k, 0.0, 0.0))
		_quad(st, base, lobe, forward, LOBE_LENGTH, LOBE_WIDTH)
		_quad(st, base, lobe, out.cross(forward), LOBE_LENGTH, LOBE_WIDTH)
	return st.commit()


## Plano de `length` × `width` que sale de `base` hacia `along`, abierto a lo ancho en `across`. UV.y 0 en la base.
func _quad(st: SurfaceTool, base: Vector3, along: Vector3, across: Vector3, length: float, width: float) -> void:
	var half := across.normalized() * width * 0.5
	var tip := along.normalized() * length
	var corners := [base - half, base + half, base + half + tip, base - half + tip]
	var uvs := [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
	for index in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[index])
		st.add_vertex(corners[index])

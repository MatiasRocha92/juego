class_name ArmorImpactFx
extends Node3D

## JUG-231: dibujo de los impactos de bala y de proyectil contra blindaje (solo presentación; lo usa
## VehicleDamageEffects, que decide qué y cuánto según el tipo de munición). Pocos nodos fijos, nada por chispa:
## - bolas de destello (impact_fireball.gdshader): un MultiMesh de cuadrados que miran a la cámara, con forma
##   lobulada, núcleo blanco y borde que se enfría; blanco azulado en perforantes, naranja en explosivos;
## - chispas finas (`fine`): muchas, cortas y delgadas, rápidas y muy frenadas por el aire (se abren en un cono y
##   caen en arcos en una fracción de segundo), se enfrían de blanco a amarillo, naranja y rojo;
## - chispas gruesas (`coarse`): pocas, lentas, de vida larga (pedacitos incendiarios, metal fundido, esquirlas de
##   la chapa), caen en parábolas visibles, rebotan y quedan un momento en el suelo al rojo.
## - glóbulos (`globs`, JUG-233): metal fundido y carga incendiaria del HEI, como pedazos de fósforo blanco: brasas
##   gruesas muy brillantes (blanco amarillo) que salen en arcos, sueltan una estelita de humo claro fino en el fluido
##   (`trail_sink`) y caen; en el suelo siguen ardiendo un par de segundos y se apagan. Los que quedan pegados a la
##   chapa son bolas chicas de vida larga (`fireball`).
## Las chispas no chocan con lo sólido (sería caro con cientos por impacto): rebotan en el plano del suelo que les
## pasa quien llama (un rayo por impacto; EjectaStreaks.add(..., floor_y)).

const FIREBALL_SHADER: Shader = preload("res://game/effects/impact_fireball.gdshader")
const MAX_BALLS: int = 64
## Frenado del aire (1/s) y «exposición» del trazo (s) de cada familia de chispas.
const FINE_DRAG: float = 4.2
## JUG-239: trazos más cortos (puntitos, no rayas blancas largas).
const FINE_EXPOSURE: float = 0.003
const COARSE_DRAG: float = 0.9
const COARSE_EXPOSURE: float = 0.009
## JUG-233: glóbulos: frenado, exposición, tope de los que sueltan estela y cada cuánto (s).
const GLOB_DRAG: float = 0.6
const GLOB_EXPOSURE: float = 0.016
## JUG-243: 32 → 96 (los pedazos encendidos de la explosión también humean).
const MAX_GLOB_TRAILS: int = 96
const GLOB_TRAIL_SECONDS: float = 0.05
## Adelanto de orden de dibujo sobre lo transparente (como VehicleDamageEffects).
const SORT_AHEAD_M: float = 60.0

var fine: EjectaStreaks
var coarse: EjectaStreaks
var globs: EjectaStreaks
## JUG-243: pedazos encendidos de la explosión (naranja intenso, gruesos, se ven de lejos).
var brands: EjectaStreaks
## JUG-233: dónde va la estela de humo de cada glóbulo: (punto, velocidad) -> nada. Sin ella, no hay estela.
var trail_sink: Callable
## Glóbulos que sueltan estela: punto y velocidad de salida, instante, suelo y hasta cuándo humean.
var _trail_p0 := PackedVector3Array()
var _trail_v0 := PackedVector3Array()
var _trail_t0 := PackedFloat32Array()
var _trail_floor := PackedFloat32Array()
var _trail_end := PackedFloat32Array()
## JUG-243: tamaño de la estela de cada uno (1 los glóbulos del impacto; más grande y con hollín los de la explosión).
var _trail_scale := PackedFloat32Array()
var _trail_timer: float = 0.0
## Bolas encendidas en total (pruebas).
var balls_played: int = 0
var _balls: MultiMeshInstance3D
var _ball_material: ShaderMaterial
var _next_ball: int = 0
var _last_ball_end: float = -INF
var _now: float = 0.0


func _init() -> void:
	name = "ArmorImpactFx"
	top_level = true
	# JUG-240: mínimo 1 → 1,8 píxeles: de lejos (dron, RTS) las chispas finas desaparecían; en el video se ven como
	# una nube de puntos dorados.
	fine = _make_streaks("FineSparks", FINE_DRAG, FINE_EXPOSURE, 1.8, 0.85)
	# JUG-239: dorado al salir (antes casi blanco; el brillo del trazo lo multiplica, así que el color base es naranja
	# saturado para que en pantalla quede dorado): en el video real las chispas son polvo de oro.
	fine.set_heat_colors(Color(1.0, 0.7, 0.26), Color(1.0, 0.5, 0.1), Color(0.85, 0.2, 0.03))
	coarse = _make_streaks("CoarseSparks", COARSE_DRAG, COARSE_EXPOSURE, 2.2, 0.7)
	coarse.set_heat_colors(Color(1.0, 0.9, 0.62), Color(1.0, 0.5, 0.12), Color(0.6, 0.1, 0.02))
	# JUG-240: de lejos las chispas conservan el brillo (en el video la cámara las satura y se ven como polvo de oro).
	fine.set_far_keep(0.7)
	coarse.set_far_keep(0.85)
	globs = _make_streaks("MoltenGlobs", GLOB_DRAG, GLOB_EXPOSURE, 2.0, 0.6)
	globs.set_heat_colors(Color(1.0, 0.97, 0.8), Color(1.0, 0.7, 0.25), Color(0.85, 0.28, 0.04))
	brands = _make_streaks("Firebrands", GLOB_DRAG, GLOB_EXPOSURE * 3.0, 3.0, 0.25)
	brands.set_heat_colors(Color(1.0, 0.5, 0.12), Color(1.0, 0.3, 0.04), Color(0.6, 0.1, 0.02))
	brands.set_heat_gain(0.9)
	brands.set_far_keep(0.9)
	_ball_material = ShaderMaterial.new()
	_ball_material.shader = FIREBALL_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _ball_material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_BALLS
	mm.visible_instance_count = 0
	_balls = MultiMeshInstance3D.new()
	_balls.name = "ImpactBalls"
	_balls.multimesh = mm
	_balls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_balls.visible = false
	_balls.sorting_offset = SORT_AHEAD_M
	add_child(_balls)


func _make_streaks(node_name: String, drag_per_s: float, exposure: float, min_pixels: float, taper: float) -> EjectaStreaks:
	var streaks := EjectaStreaks.new()
	streaks.name = node_name
	streaks.solids = null
	streaks.set_drag(drag_per_s)
	streaks.set_exposure(exposure)
	streaks.set_min_pixels(min_pixels)
	streaks.set_taper(taper)
	streaks.sorting_offset = SORT_AHEAD_M
	add_child(streaks)
	return streaks


## Bola de destello en `at`: `diameter_m` al abrirse del todo, dura `seconds`; `warmth` 0 perforante (blanco
## azulado) a 1 explosivo (naranja); `gain` brillo; `delay` segundos antes de encenderse (segunda bola).
func fireball(at: Vector3, diameter_m: float, seconds: float, warmth: float, gain: float = 1.0, seed: float = 0.0,
		delay: float = 0.0) -> void:
	balls_played += 1
	var slot := _next_ball
	_next_ball = (_next_ball + 1) % MAX_BALLS
	var mm := _balls.multimesh
	mm.visible_instance_count = maxi(mm.visible_instance_count, slot + 1)
	mm.set_instance_transform(slot, Transform3D(Basis.IDENTITY, at))
	mm.set_instance_color(slot, Color(clampf(warmth, 0.0, 1.0), gain, 0.0, 1.0))
	mm.set_instance_custom_data(slot, Color(_now + delay, seed, diameter_m, seconds))
	var grown := AABB(at - Vector3.ONE * (diameter_m + 1.0), Vector3.ONE * (diameter_m + 1.0) * 2.0)
	mm.custom_aabb = grown if not _balls.visible else mm.custom_aabb.merge(grown)
	_last_ball_end = maxf(_last_ball_end, _now + delay + seconds)
	_balls.visible = true


## JUG-233: un glóbulo de metal fundido o carga incendiaria en `at` con `velocity`: arde `burn_s` segundos (en el aire
## y, si cae, en el suelo `floor_y`), del grosor `width` (m); suelta estela de humo mientras vuela.
## JUG-243: `trail_scale` agranda la estela (y le pone hollín: pedazos encendidos de la explosión).
func glob(at: Vector3, velocity: Vector3, burn_s: float, width: float, floor_y: float, trail_scale: float = 1.0) -> void:
	if trail_scale > 1.0:
		brands.add(at, velocity, burn_s, width, Color(1.0, 0.5, 0.15, 1.0), burn_s * 0.85, floor_y)
	else:
		globs.add(at, velocity, burn_s, width, Color(1.0, 0.85, 0.5, 1.0), burn_s, floor_y)
	if not trail_sink.is_valid():
		return
	if _trail_p0.size() >= MAX_GLOB_TRAILS:
		_trail_p0.remove_at(0)
		_trail_v0.remove_at(0)
		_trail_t0.remove_at(0)
		_trail_floor.remove_at(0)
		_trail_end.remove_at(0)
		_trail_scale.remove_at(0)
	_trail_scale.append(trail_scale)
	_trail_p0.append(at)
	_trail_v0.append(velocity)
	_trail_t0.append(_now)
	_trail_floor.append(floor_y)
	_trail_end.append(_now + minf(burn_s, 1.6 * maxf(trail_scale, 1.0)))


## Glóbulos que sueltan estela ahora (pruebas).
func trail_count() -> int:
	return _trail_p0.size()


## Bolas que se ven ahora (pruebas).
func balls_visible() -> bool:
	return _balls.visible


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	_now += delta
	_ball_material.set_shader_parameter("now", _now)
	if _balls.visible and _now > _last_ball_end + 0.02:
		_balls.visible = false
		_balls.multimesh.visible_instance_count = 0
		_next_ball = 0
	_step_trails(delta)


## Estelas de los glóbulos: cada GLOB_TRAIL_SECONDS, una bocanada chica donde va cada uno (la misma fórmula del vuelo
## que la GPU: gravedad y frenado); deja de humear al tocar el suelo o al pasar su tiempo.
func _step_trails(delta: float) -> void:
	if _trail_p0.is_empty():
		return
	_trail_timer += delta
	if _trail_timer < GLOB_TRAIL_SECONDS:
		return
	_trail_timer = 0.0
	var g := Vector3(0.0, -EjectaStreaks.GRAVITY / GLOB_DRAG, 0.0)
	var i := 0
	while i < _trail_p0.size():
		var dt := _now - _trail_t0[i]
		var e := exp(-GLOB_DRAG * dt)
		var p := _trail_p0[i] + g * dt + (_trail_v0[i] - g) * (1.0 - e) / GLOB_DRAG
		if _now >= _trail_end[i] or p.y <= _trail_floor[i] + 0.05:
			_trail_p0.remove_at(i)
			_trail_v0.remove_at(i)
			_trail_t0.remove_at(i)
			_trail_floor.remove_at(i)
			_trail_end.remove_at(i)
			_trail_scale.remove_at(i)
			continue
		trail_sink.call(p, g + (_trail_v0[i] - g) * e, _trail_scale[i])
		i += 1

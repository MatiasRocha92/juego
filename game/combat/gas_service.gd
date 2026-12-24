class_name GasService
extends Node

## JUG-121 (D314, paso 3): humo y polvo como un gas de partículas, con física propia. Es un hecho de
## simulación (reloj de la batalla, semilla propia, mismo resultado en cada máquina): la presentación
## (GasView) solo lo dibuja, y el paso 5 hará que tape la vista con lo mismo que se ve.
##
## Cada partícula es un trozo de gas de unos SPACING m. Física, cada STEP_TICKS ticks:
## - Presión entre vecinas por relajación de densidad doble (Clavet, Beaudoin y Poulin, «Particle-based
##   Viscoelastic Fluid Simulation», 2005): donde hay más gas que la densidad de reposo, las partículas se
##   empujan hasta separarse. Solo empuja (un gas no se junta): llena la habitación y sale por los huecos.
## - Empuje inicial hacia fuera (la explosión), frenado del aire hacia el viento, flotación mientras está
##   caliente (se enfría con COOL_SECONDS) y un poco de caída del polvo pesado.
## - Choca con lo sólido (SolidField.sweep): no atraviesa el terreno, las paredes ni los techos.
## - Se diluye: `amount` baja con la edad y se borra al acabar su vida.
## Sin SolidField (pruebas puras) se mueve libre. Llamar desde el hilo principal.

const STEP_TICKS: int = 4
## Radio de influencia entre partículas (m) y separación de reposo aproximada.
const RADIUS: float = 1.6
const SPACING: float = 1.2
## Densidad de reposo (núcleo (1 - r/RADIUS)²): con 0,25 el gas quiere unos 1,4 m entre partículas.
const REST_DENSITY: float = 0.25
const STIFFNESS: float = 30.0
const NEAR_STIFFNESS: float = 30.0
## Frenado del aire (1/s) hacia el viento.
const DRAG: float = 1.6
## Flotación del gas caliente (m/s² con calor 1) y enfriamiento.
const BUOYANCY: float = 2.2
const COOL_SECONDS: float = 2.5
## Turbulencia: desplazamiento al azar por paso (m). Sin ella, el gas aplastado contra un techo queda en
## una capa plana en la que la presión solo empuja de lado y nunca baja hasta el dintel.
const TURBULENCE: float = 0.06
## El polvo pesado cae con esto (m/s²) cuando se enfría.
const DUST_FALL: float = 0.35
const MAX_PARTICLES: int = 2000
## Empuje máximo entre dos partículas en un paso (m): el gas recién nacido no sale disparado.
const MAX_SHIFT: float = 0.3
## Radio (m por kg^(1/3)) de la semiesfera en la que nace el gas (la nube de los primeros instantes).
const START_RADIUS_PER_ROOT_KG: float = 1.6
## Partículas por kg^(1/3) de carga.
const PARTICLES_PER_ROOT_KG: float = 75.0
const DUST_COLOR: Color = Color(0.42, 0.37, 0.3)
const SMOKE_COLOR: Color = Color(0.3, 0.29, 0.28)

## Viento (m/s), igual en todo el mapa.
var wind: Vector3 = Vector3(0.9, 0.0, 0.35)
var solids: SolidField
var steps: int = 0
var step_usec: int = 0
var last_step_usec: int = 0
var _clock: SimulationClock
var _ticks: int = 0
var _rng := RandomNumberGenerator.new()
var _next_id: int = 1
## Datos por partícula (alineados por índice; al borrar se cambia con la última).
var ids := PackedInt32Array()
var positions := PackedVector3Array()
## Posiciones del paso anterior (para dibujar entre pasos).
var previous := PackedVector3Array()
var velocities := PackedVector3Array()
var heat := PackedFloat32Array()
var amounts := PackedFloat32Array()
var ages := PackedFloat32Array()
var lives := PackedFloat32Array()
var colors := PackedColorArray()


func setup(clock: SimulationClock, solid_field: SolidField = null, rng_seed: int = 0) -> void:
	_clock = clock
	solids = solid_field
	_rng.seed = rng_seed


func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed


func count() -> int:
	return positions.size()


## Gas de una explosión de `charge_kg` kg con origen en `origin` (justo sobre el suelo).
func add_blast(origin: Vector3, charge_kg: float) -> void:
	var root := pow(maxf(charge_kg, 0.01), 1.0 / 3.0)
	var n := clampi(roundi(PARTICLES_PER_ROOT_KG * root), 8, 300)
	var start := origin
	if solids != null:
		for i in 8:
			if not solids.is_solid(start):
				break
			start += Vector3.UP * SolidField.CELL
	var start_radius := START_RADIUS_PER_ROOT_KG * root
	for i in n:
		# Hacia fuera, más hacia arriba que hacia abajo (el suelo refleja); repartido en una semiesfera y
		# más rápido cuanto más lejos del centro (se abre como la nube de una explosión).
		var dir := _random_direction()
		dir.y = absf(dir.y) * 0.8 + 0.1
		dir = dir.normalized()
		var reach := start_radius * pow(_rng.randf(), 1.0 / 3.0)
		var at := start
		if solids != null:
			at = solids.sweep(start, dir * reach)
		else:
			at = start + dir * reach
		var speed := _rng.randf_range(3.0, 6.0) * sqrt(root) * (0.4 + reach / start_radius)
		var life := _rng.randf_range(12.0, 22.0) * clampf(root, 0.6, 1.3)
		var dust := _rng.randf() < 0.7
		var color := DUST_COLOR if dust else SMOKE_COLOR
		_add(at, dir * speed, 1.0, life, color.lerp(Color(0.55, 0.5, 0.43), _rng.randf() * 0.3))


## Quita todo el gas (laboratorio y capturas).
func clear() -> void:
	for array_name in ["ids", "positions", "previous", "velocities", "heat", "amounts", "ages", "lives", "colors"]:
		var array: Variant = get(array_name)
		array.clear()
		set(array_name, array)


func _add(at: Vector3, velocity: Vector3, hot: float, life: float, color: Color) -> void:
	if positions.size() >= MAX_PARTICLES:
		return
	ids.append(_next_id)
	_next_id += 1
	positions.append(at)
	previous.append(at)
	velocities.append(velocity)
	heat.append(hot)
	amounts.append(1.0)
	ages.append(0.0)
	lives.append(life)
	colors.append(color)


func _physics_process(_delta: float) -> void:
	if _clock == null or positions.is_empty():
		return
	_ticks += 1
	if _ticks % STEP_TICKS != 0:
		return
	step(STEP_TICKS / float(SimulationClock.TICKS_PER_SECOND))


## Fracción del paso actual ya transcurrida (para dibujar entre `previous` y `positions`).
func step_fraction() -> float:
	return clampf(float(_ticks % STEP_TICKS) / STEP_TICKS + Engine.get_physics_interpolation_fraction() / STEP_TICKS, 0.0, 1.0)


func step(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	steps += 1
	var n := positions.size()
	previous = positions.duplicate()
	var drag_keep := exp(-DRAG * dt)
	var cool_keep := exp(-dt / COOL_SECONDS)
	# 1. Fuerzas y avance con choque.
	for i in n:
		var v := velocities[i]
		v = wind + (v - wind) * drag_keep
		v.y += (BUOYANCY * heat[i] - DUST_FALL * (1.0 - heat[i])) * dt
		heat[i] *= cool_keep
		var jitter := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * TURBULENCE
		positions[i] = _move(_unbury(positions[i]), v * dt + jitter)
		if solids != null and solids.hit_normal != Vector3.ZERO:
			v -= solids.hit_normal * minf(v.dot(solids.hit_normal), 0.0)
		velocities[i] = v
	# 2. Presión: relajación de densidad doble con una rejilla de RADIUS.
	_relax(dt)
	# 3. Velocidad de lo que de verdad se movió; edad y dilución.
	var k := 0
	while k < positions.size():
		positions[k] = _unbury(positions[k])
		velocities[k] = (positions[k] - previous[k]) / dt
		ages[k] += dt
		var t := ages[k] / lives[k]
		amounts[k] = clampf(1.0 - t, 0.0, 1.0)
		# Atrapada dentro de un escombro grueso: el gas se queda ahí (deja de existir).
		if t >= 1.0 or (solids != null and solids.is_solid(positions[k])):
			_remove(k)
			continue
		k += 1
	last_step_usec = Time.get_ticks_usec() - t0
	step_usec += last_step_usec


## Si lo sólido cambió encima de la partícula (escombro que cayó, pared rehecha), la saca al hueco libre
## más cercano (hasta 2 m, primero hacia arriba). Si no hay, queda atrapada (el paso la quita).
const _OUT: Array[Vector3] = [Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK, Vector3.DOWN]


func _unbury(p: Vector3) -> Vector3:
	if solids == null or not solids.is_solid(p):
		return p
	for distance in [0.25, 0.5, 0.75, 1.0, 1.5, 2.0]:
		for direction in _OUT:
			var candidate: Vector3 = p + direction * distance
			if not solids.is_solid(candidate):
				return candidate
	return p


func _move(from: Vector3, delta: Vector3) -> Vector3:
	if solids == null:
		return from + delta
	return solids.sweep(from, delta)


func _relax(dt: float) -> void:
	var n := positions.size()
	var grid := {}
	var keys := PackedInt64Array()
	keys.resize(n)
	for i in n:
		var key := _key(positions[i])
		keys[i] = key
		# Arrays normales: un PackedInt32Array dentro de un diccionario se copia al añadirle algo.
		if grid.has(key):
			(grid[key] as Array).append(i)
		else:
			grid[key] = [i]
	var dt2 := dt * dt
	var inv_radius := 1.0 / RADIUS
	for i in n:
		var p := positions[i]
		var cell := _cell(p)
		# Vecinas y densidades.
		var neighbors := PackedInt32Array()
		var qs := PackedFloat32Array()
		var density := 0.0
		var near := 0.0
		for dz in range(-1, 2):
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var key := _pack(cell.x + dx, cell.y + dy, cell.z + dz)
					if not grid.has(key):
						continue
					for j: int in grid[key]:
						if j == i:
							continue
						var d := positions[j].distance_to(p)
						if d >= RADIUS:
							continue
						var q := 1.0 - d * inv_radius
						density += q * q
						near += q * q * q
						neighbors.append(j)
						qs.append(q)
		if neighbors.is_empty():
			continue
		var pressure := maxf(STIFFNESS * (density - REST_DENSITY), 0.0)
		var near_pressure := NEAR_STIFFNESS * near
		var self_shift := Vector3.ZERO
		for k in neighbors.size():
			var j := neighbors[k]
			var q := qs[k]
			var away := positions[j] - p
			var length := away.length()
			away = away / length if length > 0.0001 else _random_direction()
			var shift := away * minf(dt2 * (pressure * q + near_pressure * q * q) * 0.5, MAX_SHIFT)
			positions[j] = _move(positions[j], shift)
			self_shift -= shift
		positions[i] = _move(p, self_shift)


func _remove(i: int) -> void:
	var last := positions.size() - 1
	ids[i] = ids[last]
	ids.resize(last)
	positions[i] = positions[last]
	positions.resize(last)
	previous[i] = previous[last]
	previous.resize(last)
	velocities[i] = velocities[last]
	velocities.resize(last)
	heat[i] = heat[last]
	heat.resize(last)
	amounts[i] = amounts[last]
	amounts.resize(last)
	ages[i] = ages[last]
	ages.resize(last)
	lives[i] = lives[last]
	lives.resize(last)
	colors[i] = colors[last]
	colors.resize(last)


static func _cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / RADIUS), floori(p.y / RADIUS), floori(p.z / RADIUS))


static func _pack(x: int, y: int, z: int) -> int:
	return ((x + 1048576) << 42) | ((y + 1048576) << 21) | (z + 1048576)


static func _key(p: Vector3) -> int:
	var c := _cell(p)
	return _pack(c.x, c.y, c.z)


func _random_direction() -> Vector3:
	var z := _rng.randf_range(-1.0, 1.0)
	var angle := _rng.randf() * TAU
	var r := sqrt(1.0 - z * z)
	return Vector3(r * cos(angle), z, r * sin(angle))

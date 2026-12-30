class_name RubblePile
extends Node3D

## JUG-333 (D647): montículo de escombro de una planta de un edificio (la del suelo cubre también la franja de afuera). Es algo que se
## agrega sobre el piso, no cambia el terreno. Una rejilla de alturas en el marco del edificio: lo que se vierte se derrama hasta su
## pendiente natural y las paredes en pie lo frenan; por eso queda alto contra la pared y bajo lejos de ella. Si la pared cae, se
## achata; si el piso se rompe, lo que tenía encima cae a la planta de abajo (`spilled`).
## El derrame y la malla se calculan en otro hilo. El sombreador hace crecer el montículo desde la forma anterior.
## Lo más alto de SOLID_HEIGHT lleva cajas de colisión (tapa balas, da cobertura y corta el paso); lo bajo se atraviesa.

## Volumen (m³) que quedó sin piso en `point` (mundo).
signal spilled(point: Vector3, volume: float)

const STEP: float = 0.25
const CELL_AREA: float = STEP * STEP
## Franja alrededor del edificio (m).
const APRON: float = 4.0
## Desnivel máximo entre celdas vecinas (unos 35°).
const REPOSE: float = 0.7 * STEP
const PASSES: int = 260
## Delante de una puerta o de una brecha la pila no pasa de esta altura, para que se pueda entrar.
const DOOR_HEIGHT: float = 0.22
const DOOR_DEPTH: float = 0.9
const MAX_HEIGHT: float = 1.5
## JUG-334: en el cráter del piso, como mucho esto: se tiene que ver la tierra.
const PIT_HEIGHT: float = 0.05
## JUG-334: desnivel entre el piso de la casa y el de afuera desde el que el montículo se levanta para pasar por encima, y lo que
## queda por arriba del borde.
const LEDGE: float = 0.1
const LEDGE_COVER: float = 0.12
## Espera desde que cae algo hasta calcular (lo que tarda en llegar al piso), y lo que tarda en crecer.
const GATHER_SECONDS: float = 0.35
const GROW_SECONDS: float = 1.1
const RAYS_PER_STEP: int = 160
const SOLID_HEIGHT: float = 0.45
const SOLID_STEP: int = 2
const MAX_SOLIDS: int = 24
## Cada cuánto se vuelve a probar una caja que no entró porque había alguien.
const RETRY_SECONDS: float = 0.5
## Cascotes de verdad encima (solo dibujo), por celda, y como mucho.
const PIECES_PER_CELL: float = 0.6
const MAX_PIECES: int = 700
const DENSITY: float = 700.0
const UNKNOWN: float = -1000.0
const VOID: float = -2000.0
const SHADER: Shader = preload("res://game/destruction/rubble_pile.gdshader")

static var _material: ShaderMaterial

var service: StructureService
var structure: DestructibleStructure
## Altura (marco del edificio) del piso de esta planta y número de planta.
var level_y: float = 0.0
var level: int = 0
var origin := Vector2.ZERO
var nx: int = 0
var nz: int = 0
## Altura del escombro en cada celda y la del piso debajo (UNKNOWN: sin mirar; VOID: no hay piso).
var heights := PackedFloat32Array()
var floors := PackedFloat32Array()
## De qué está hecho: por clase (DebrisLook.Kind), [volumen, color].
var mix: Dictionary[int, Array] = {}
var volume_in: float = 0.0
var solids: Array[StaticBody3D] = []

var _poured: Dictionary[int, float] = {}
var _wait: float = 0.0
var _dirty: bool = false
var _solid_dirty: bool = false
## Cajas [centro, tamaño] que esperan a que se vaya quien está ahí.
var _held: Array[Array] = []
var _retry: float = 0.0
var _rays: PackedInt32Array = PackedInt32Array()
var _region := Rect2i()
## Lo que ya tiene escombro.
var _filled := Rect2i()
var _task: int = -1
var _job: Dictionary = {}
var _mesh := MeshInstance3D.new()
var _pieces := MultiMeshInstance3D.new()
var _piece_buffer := PackedFloat32Array()
var _piece_from := PackedFloat32Array()
var _piece_to := PackedFloat32Array()
var _shown := PackedFloat32Array()
## Lo que se dibuja: `heights` más el relleno de los escalones.
var _drawn := PackedFloat32Array()
var _grow: float = 1.0
var _loads: Dictionary = {}
var _query := PhysicsRayQueryParameters3D.new()


func setup(owner: StructureService, target: DestructibleStructure, floor_level: int) -> void:
	service = owner
	structure = target
	level = floor_level
	level_y = floor_level * HouseGenerator.FLOOR_HEIGHT
	name = "RubblePile%d" % level
	var box := owner._bounds(target).grow(APRON if level == 0 else 0.0)
	origin = Vector2(box.position.x, box.position.z)
	nx = ceili(box.size.x / STEP)
	nz = ceili(box.size.z / STEP)
	heights.resize(nx * nz)
	_shown.resize(nx * nz)
	_drawn.resize(nx * nz)
	floors.resize(nx * nz)
	floors.fill(UNKNOWN)
	_mesh.name = "Mesh"
	_mesh.layers |= CraterService.SCORCH_LAYER
	_mesh.material_override = material()
	add_child(_mesh)
	_pieces.name = "Pieces"
	add_child(_pieces)


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


## Un triángulo sin tamaño con el material: al cargar el mapa se compila el sombreador (en la primera explosión daba un tirón).
static func warm_up(parent: Node3D) -> void:
	var node := MeshInstance3D.new()
	node.name = "RubblePileWarmUp"
	node.material_override = material()
	var custom := PackedFloat32Array()
	custom.resize(12)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.custom_aabb = AABB(Vector3.ZERO, Vector3.ONE * 0.1)
	node.mesh = mesh
	parent.add_child(node)


## Celda de `at` (marco del edificio); -1 fuera de la rejilla.
func cell_at(at: Vector3) -> int:
	var x := floori((at.x - origin.x) / STEP)
	var z := floori((at.z - origin.y) / STEP)
	return z * nx + x if x >= 1 and z >= 1 and x < nx - 1 and z < nz - 1 else -1


func center_of(cell: int) -> Vector2:
	return origin + Vector2(cell % nx + 0.5, cell / nx + 0.5) * STEP


func volume() -> float:
	var sum := 0.0
	for h in heights:
		sum += h
	return sum * CELL_AREA


func is_idle() -> bool:
	return _poured.is_empty() and not _dirty and _task < 0 and _rays.is_empty() and _grow >= 1.0


## Vierte `amount` m³ de `what` en `at` (marco del edificio). Devuelve si cayó dentro de la rejilla.
func pour(at: Vector3, amount: float, what: DebrisLook) -> bool:
	var cell := cell_at(at)
	if cell < 0:
		return false
	if _poured.is_empty() and not _dirty:
		_wait = GATHER_SECONDS
	_poured[cell] = _poured.get(cell, 0.0) + amount
	volume_in += amount
	if what != null:
		_blend(what.kind, amount, what.core)
	return true


func _blend(kind: int, amount: float, color: Color) -> void:
	if not mix.has(kind):
		mix[kind] = [0.0, color]
	var entry: Array = mix[kind]
	entry[0] = float(entry[0]) + amount
	entry[1] = (entry[1] as Color).lerp(color, amount / maxf(entry[0], 0.0001))


## [clase, parte de cada una, color], de la que más hay a la que menos.
func _recipe() -> Array:
	var out: Array = []
	var total := 0.0
	for kind: int in mix:
		total += float(mix[kind][0])
	for kind: int in mix:
		out.append([kind, float(mix[kind][0]) / maxf(total, 0.0001), mix[kind][1]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


## Algo cambió dentro de `box` (marco del edificio): paredes, piso o suelo. Lo que hay ahí se vuelve a acomodar.
func disturb(box: AABB) -> void:
	if volume_in <= 0.0:
		return
	var from := Vector2i(floori((box.position.x - origin.x) / STEP), floori((box.position.z - origin.y) / STEP)).maxi(0)
	var to := Vector2i(ceili((box.end.x - origin.x) / STEP), ceili((box.end.z - origin.y) / STEP)).min(Vector2i(nx, nz))
	for z in range(from.y, to.y):
		for x in range(from.x, to.x):
			floors[z * nx + x] = UNKNOWN
	if not _dirty and _poured.is_empty():
		_wait = GATHER_SECONDS
	_dirty = true


func step(delta: float) -> void:
	if _grow < 1.0:
		_grow = minf(_grow + delta / GROW_SECONDS, 1.0)
		_show_growth()
		_solid_dirty = true
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_apply()
		return
	if not _rays.is_empty():
		_probe_floor()
		if _rays.is_empty():
			_launch()
		return
	if _dirty or not _poured.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_begin()
	elif _solid_dirty and _grow >= 1.0 and service.is_settled():
		_solid_dirty = false
		_rebuild_solids()
	elif not _held.is_empty() and not _solid_dirty:
		_retry -= delta
		if _retry <= 0.0:
			_place_held()


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## La zona que puede cambiar y las celdas cuyo piso hay que mirar.
func _begin() -> void:
	var low := Vector2i(nx, nz)
	var high := Vector2i(-1, -1)
	var reach := 0.0
	for cell: int in _poured:
		var at := Vector2i(cell % nx, cell / nx)
		low = low.min(at)
		high = high.max(at)
		reach += _poured[cell]
	if _filled.has_area():
		low = low.min(_filled.position)
		high = high.max(_filled.end - Vector2i.ONE)
	if high.x < 0:
		_dirty = false
		return
	# Un cono de ese volumen, con holgura.
	var spread := ceili(clampf(pow(reach * 2.0, 1.0 / 3.0) * 1.6, 1.0, 4.0) / STEP)
	low = (low - Vector2i.ONE * spread).maxi(1)
	high = (high + Vector2i.ONE * spread).min(Vector2i(nx - 2, nz - 2))
	_region = Rect2i(low, high - low + Vector2i.ONE)
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			if floors[z * nx + x] == UNKNOWN:
				_rays.append(z * nx + x)
	if _rays.is_empty():
		_launch()


## El piso bajo cada celda: el de la planta o, en la de abajo, también el terreno. Los muebles y escombros no cuentan.
func _probe_floor() -> void:
	var space := structure.get_world_3d().direct_space_state
	var frame := structure.global_transform
	_query.collision_mask = StructureService.WORLD_LAYER
	var highest := level_y + (0.35 if level == 0 else 0.15)
	var lowest := level_y - (2.5 if level == 0 else 0.35)
	var ignored: Array[RID] = []
	for body in solids:
		if is_instance_valid(body):
			ignored.append(body.get_rid())
	for n in mini(RAYS_PER_STEP, _rays.size()):
		var cell := _rays[_rays.size() - 1]
		_rays.resize(_rays.size() - 1)
		var at := center_of(cell)
		_query.from = frame * Vector3(at.x, highest + 0.02, at.y)
		_query.to = frame * Vector3(at.x, lowest, at.y)
		_query.exclude = ignored
		var found := VOID
		for attempt in 4:
			var hit := space.intersect_ray(_query)
			if hit.is_empty():
				break
			if not service.is_loose(hit["collider"]) and (hit["normal"] as Vector3).y > 0.6:
				found = (frame.affine_inverse() * (hit["position"] as Vector3)).y
				break
			_query.exclude = _query.exclude + [hit["rid"]]
		floors[cell] = found


func _launch() -> void:
	var doors: Array[Rect2] = []
	if structure.building != null and is_instance_valid(structure.building):
		for id in structure.building.portal_ids():
			var portal := structure.building.portal(id)
			if portal.kind == Building.PortalKind.STAIRS or absf(portal.center.y - level_y) > 1.6:
				continue
			var side := Vector3(absf(portal.normal.z), 0.0, absf(portal.normal.x)) * (portal.width * 0.5 + 0.1)
			var depth := portal.normal.abs() * DOOR_DEPTH
			var half := Vector2(side.x + depth.x, side.z + depth.z)
			doors.append(Rect2(Vector2(portal.center.x, portal.center.z) - half, half * 2.0))
	var pits := PackedInt32Array()
	var ground := service.floor_of(structure)
	if level == 0 and ground != null and not ground.craters.is_empty():
		for z in range(_region.position.y, _region.end.y):
			for x in range(_region.position.x, _region.end.x):
				var at := center_of(z * nx + x)
				if ground.is_open(Vector3(at.x, 0.0, at.y)):
					pits.append(z * nx + x)
	var graph := structure.graph
	_job = {"pits": pits, "nx": nx, "nz": nz, "origin": origin, "region": _region, "level_y": level_y, "heights": heights, "floors": floors, "shown": _shown_now(),
		"poured": _poured, "doors": doors, "graph": graph, "alive": graph.alive.duplicate(), "cells": graph.cells.duplicate(),
		"slabs": level > 0, "recipe": _recipe()}
	_poured = {}
	_dirty = false
	_wait = GATHER_SECONDS
	_task = WorkerThreadPool.add_task(_solve.bind(_job), false, "Montículo de escombro")


## Superficie que se ve ahora mismo (a mitad de crecer): altura del escombro por celda.
func _shown_now() -> PackedFloat32Array:
	if _grow >= 1.0:
		return _drawn
	var out := _shown.duplicate()
	var t := _eased()
	for cell in out.size():
		if out[cell] > 0.0 or _drawn[cell] > 0.0:
			out[cell] = lerpf(out[cell], _drawn[cell], t)
	return out


func _eased() -> float:
	return smoothstep(0.0, 1.0, _grow)


# --- En otro hilo ----------------------------------------------------------------------------

static func _solve(job: Dictionary) -> void:
	var nx: int = job["nx"]
	var region: Rect2i = job["region"]
	var floors: PackedFloat32Array = job["floors"]
	var h: PackedFloat32Array = (job["heights"] as PackedFloat32Array).duplicate()
	var poured: Dictionary[int, float] = job["poured"]
	var lost: Dictionary[int, float] = {}
	for cell: int in poured:
		h[cell] += poured[cell] / CELL_AREA
	var bars := _barriers(job)
	var caps := PackedFloat32Array()
	caps.resize(h.size())
	caps.fill(MAX_HEIGHT)
	var origin: Vector2 = job["origin"]
	for door: Rect2 in job["doors"]:
		for z in range(maxi(floori((door.position.y - origin.y) / STEP), 0), mini(ceili((door.end.y - origin.y) / STEP), job["nz"])):
			for x in range(maxi(floori((door.position.x - origin.x) / STEP), 0), mini(ceili((door.end.x - origin.x) / STEP), nx)):
				caps[z * nx + x] = DOOR_HEIGHT
	for cell: int in job["pits"]:
		# Lo que caería en el cráter salió despedido.
		h[cell] = minf(h[cell], PIT_HEIGHT * 0.5)
		caps[cell] = PIT_HEIGHT
	_flow(h, floors, bars, caps, nx, region, lost)
	job["heights"] = h
	var low := Vector2i(nx, job["nz"])
	var high := Vector2i(-1, -1)
	for z in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if h[z * nx + x] > 0.0:
				low = low.min(Vector2i(x, z))
				high = high.max(Vector2i(x, z))
	job["filled"] = Rect2i(low, high - low + Vector2i.ONE) if high.x >= 0 else Rect2i()
	job["lost"] = lost
	job["barriers"] = bars
	var drawn := _over_ledges(job, h, bars)
	job["drawn"] = drawn
	_build_mesh(job, drawn, bars)
	_scatter(job, drawn)
	if job["slabs"]:
		_weigh(job, h)


## Paredes en pie de la planta: hasta qué altura tapan el paso entre cada celda y la siguiente en x y en z, y dónde está cada cara.
static func _barriers(job: Dictionary) -> Dictionary:
	var graph: StructureGraph = job["graph"]
	var alive: PackedByteArray = job["alive"]
	var cells: PackedByteArray = job["cells"]
	var nx: int = job["nx"]
	var nz: int = job["nz"]
	var origin: Vector2 = job["origin"]
	var level_y: float = job["level_y"]
	var tops: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	var near: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	var far: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for axis in 2:
		tops[axis].resize(nx * nz)
		tops[axis].fill(-INF)
		near[axis].resize(nx * nz)
		near[axis].fill(INF)
		far[axis].resize(nx * nz)
		far[axis].fill(-INF)
	for i in graph.element_count():
		if alive[i] == 0 or graph.kinds[i] == StructureGraph.Kind.SLAB or graph.kinds[i] == StructureGraph.Kind.ROOF:
			continue
		var whole := graph.world_box(i)
		if whole.position.y > level_y + MAX_HEIGHT or whole.end.y < level_y + 0.05:
			continue
		var start := graph.cell_start[i]
		for c in graph.cell_count(i):
			if cells[start + c] == 0:
				continue
			var box := graph.frames[i] * graph.cell_box(i, c)
			if box.end.y < level_y + 0.05 or box.position.y > level_y + MAX_HEIGHT + 0.5:
				continue
			# Lo que está más alto solo cuenta si sigue a lo de abajo (sobre un hueco no hay pared).
			var above := box.position.y > level_y + 0.9
			var low := Vector2(box.position.x, box.position.z) - origin
			var high := Vector2(box.end.x, box.end.z) - origin
			for axis in 2:
				var other := 1 - axis
				var limit := nx if axis == 0 else nz
				var limit_other := nz if axis == 0 else nx
				# El tramo entre los centros de k y k + 1 cruza la caja.
				for k in range(maxi(ceili(low[axis] / STEP - 1.5), 0), mini(floori(high[axis] / STEP - 0.5), limit - 2) + 1):
					for m in range(maxi(ceili(low[other] / STEP - 0.5 - 0.001), 0), mini(floori(high[other] / STEP - 0.5 + 0.001), limit_other - 1) + 1):
						var cell := m * nx + k if axis == 0 else k * nx + m
						if above and tops[axis][cell] < box.position.y - 0.05:
							continue
						tops[axis][cell] = maxf(tops[axis][cell], box.end.y)
						near[axis][cell] = minf(near[axis][cell], low[axis])
						far[axis][cell] = maxf(far[axis][cell], high[axis])
	return {"tops": tops, "near": near, "far": far}


static func _flow(h: PackedFloat32Array, floors: PackedFloat32Array, bars: Dictionary, caps: PackedFloat32Array, nx: int, region: Rect2i,
		lost: Dictionary[int, float]) -> void:
	var tops_x: PackedFloat32Array = bars["tops"][0]
	var tops_z: PackedFloat32Array = bars["tops"][1]
	var last := region.end - Vector2i.ONE
	var work := PackedInt32Array()
	var queued := PackedByteArray()
	queued.resize(h.size())
	for z in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			if h[z * nx + x] > 0.0:
				work.append(z * nx + x)
	for turn in PASSES:
		if work.is_empty():
			break
		var next := PackedInt32Array()
		for cell in work:
			queued[cell] = 0
		for cell in work:
			var own := h[cell]
			if own <= 0.0:
				continue
			if floors[cell] == VOID:
				lost[cell] = lost.get(cell, 0.0) + own * CELL_AREA
				h[cell] = 0.0
				continue
			var x := cell % nx
			var z := cell / nx
			var ground := floors[cell]
			var moved := false
			# Alterna el orden para que no se incline hacia un lado.
			for k in 4:
				var way := (k + turn + cell) & 3
				var to: int
				var top: float
				match way:
					0:
						if x >= last.x:
							continue
						to = cell + 1
						top = tops_x[cell]
					1:
						if x <= region.position.x:
							continue
						to = cell - 1
						top = tops_x[to]
					2:
						if z >= last.y:
							continue
						to = cell + nx
						top = tops_z[cell]
					_:
						if z <= region.position.y:
							continue
						to = cell - nx
						top = tops_z[to]
				var surface := ground + h[cell]
				# Una columna recién vertida no salta la pared.
				if minf(surface, ground + MAX_HEIGHT) <= top or floors[to] == UNKNOWN:
					continue
				var amount := 0.0
				if floors[to] == VOID:
					amount = h[cell] * 0.5
				else:
					var over := h[cell] - caps[cell]
					var room := caps[to] - h[to]
					var gap := surface - maxf(floors[to] + h[to], top)
					if over > 0.01 and gap > -0.4 and h[to] < h[cell]:
						amount = minf(over, h[cell] - h[to]) * 0.4
						if caps[to] < caps[cell]:
							amount = minf(amount, room)
					elif gap > REPOSE:
						amount = minf(minf((gap - REPOSE) * 0.45, h[cell]), room)
				if amount < 0.002:
					continue
				h[cell] -= amount
				h[to] += amount
				moved = true
				if queued[to] == 0:
					queued[to] = 1
					next.append(to)
			if moved:
				for near: int in [cell, cell + 1, cell - 1, cell + nx, cell - nx]:
					if h[near] > 0.0 and queued[near] == 0:
						queued[near] = 1
						next.append(near)
		work = next


## JUG-334: donde el montículo sale de la casa, el borde del piso (el cimiento) lo atravesaba. Las celdas de afuera se levantan hasta
## taparlo y bajan desde ahí con su pendiente. Solo dibujo.
static func _over_ledges(job: Dictionary, h: PackedFloat32Array, bars: Dictionary) -> PackedFloat32Array:
	var out := h.duplicate()
	var nx: int = job["nx"]
	var region: Rect2i = job["region"]
	var floors: PackedFloat32Array = job["floors"]
	var tops: Array[PackedFloat32Array] = bars["tops"]
	var pits := {}
	for cell: int in job["pits"]:
		pits[cell] = true
	var work := PackedInt32Array()
	for z in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var cell := z * nx + x
			if h[cell] < 0.04 or floors[cell] <= UNKNOWN or pits.has(cell):
				continue
			for way in 4:
				var to: int = [cell + 1, cell - 1, cell + nx, cell - nx][way]
				if floors[to] <= UNKNOWN or pits.has(to) or floors[cell] - floors[to] < LEDGE:
					continue
				if tops[way >> 1][cell if way & 1 == 0 else to] > floors[cell] + h[cell]:
					continue
				out[cell] = maxf(out[cell], LEDGE_COVER)
				var lifted := floors[cell] + out[cell] - floors[to]
				if lifted > out[to]:
					out[to] = lifted
					work.append(to)
	while not work.is_empty():
		var next := PackedInt32Array()
		for cell in work:
			var x := cell % nx
			var z := cell / nx
			if x <= region.position.x or z <= region.position.y or x >= region.end.x - 1 or z >= region.end.y - 1:
				continue
			for way in 4:
				var to: int = [cell + 1, cell - 1, cell + nx, cell - nx][way]
				if floors[to] <= UNKNOWN or pits.has(to) or floors[to] > floors[cell] + LEDGE:
					continue
				if tops[way >> 1][cell if way & 1 == 0 else to] > floors[cell]:
					continue
				var lifted := floors[cell] + out[cell] - REPOSE - floors[to]
				if lifted > out[to] + 0.01:
					out[to] = lifted
					next.append(to)
		work = next
	return out


## Un escalón que el montículo no pasa por encima: ahí la malla se corta como contra una pared.
static func _is_step(a: float, thick_a: float, b: float, thick_b: float) -> bool:
	return absf(a - b) > LEDGE and (a + thick_a < b if a < b else b + thick_b < a)


## Malla: un cuadro por celda, con sus cuatro esquinas a la altura media de las celdas que las comparten sin pared de por medio. La que
## toca una pared llega hasta su cara. CUSTOM0: altura anterior, espesor y al azar.
static func _build_mesh(job: Dictionary, h: PackedFloat32Array, bars: Dictionary) -> void:
	var nx: int = job["nx"]
	var region: Rect2i = job["region"]
	var floors: PackedFloat32Array = job["floors"]
	var shown: PackedFloat32Array = job["shown"]
	var origin: Vector2 = job["origin"]
	var tops: Array[PackedFloat32Array] = bars["tops"]
	var near: Array[PackedFloat32Array] = bars["near"]
	var far: Array[PackedFloat32Array] = bars["far"]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var custom := PackedFloat32Array()
	var indices := PackedInt32Array()
	for z in range(maxi(region.position.y, 1), region.end.y):
		for x in range(maxi(region.position.x, 1), region.end.x):
			var cell := z * nx + x
			if floors[cell] <= UNKNOWN:
				continue
			var any := h[cell] + shown[cell]
			if any <= 0.0:
				for other: int in [cell - 1, cell + 1, cell - nx, cell + nx, cell - nx - 1, cell - nx + 1, cell + nx - 1, cell + nx + 1]:
					any += h[other] + shown[other]
				if any <= 0.0:
					continue
			var ground := floors[cell]
			var surface := ground + maxf(h[cell], shown[cell])
			var cut := [false, false, false, false]
			# Pared en cada lado (−x, +x, −z, +z) y dónde está su cara.
			var shut := [tops[0][cell - 1] > surface, tops[0][cell] > surface, tops[1][cell - nx] > surface, tops[1][cell] > surface]
			# JUG-334: contra el borde del piso la malla se mete un poco, para que no quede luz.
			var ends := [0.0, 0.0, 0.0, 0.0]
			for side in 4:
				var to: int = [cell - 1, cell + 1, cell - nx, cell + nx][side]
				if not shut[side] and floors[to] > UNKNOWN and _is_step(ground, maxf(h[cell], shown[cell]), floors[to], maxf(h[to], shown[to])):
					ends[side] = STEP * 0.5 if ground < floors[to] else 0.0
					cut[side] = true
			if shut[0] and shut[1] and shut[2] and shut[3]:
				continue
			var edge_x := [x * STEP - ends[0], (x + 1) * STEP + ends[1]]
			var edge_z := [z * STEP - ends[2], (z + 1) * STEP + ends[3]]
			if shut[0]:
				edge_x[0] = clampf(far[0][cell - 1] - 0.03, (x - 0.5) * STEP, (x + 0.5) * STEP)
			if shut[1]:
				edge_x[1] = clampf(near[0][cell] + 0.03, (x + 0.5) * STEP, (x + 1.5) * STEP)
			if shut[2]:
				edge_z[0] = clampf(far[1][cell - nx] - 0.03, (z - 0.5) * STEP, (z + 0.5) * STEP)
			if shut[3]:
				edge_z[1] = clampf(near[1][cell] + 0.03, (z + 0.5) * STEP, (z + 1.5) * STEP)
			for side in 4:
				shut[side] = shut[side] or cut[side]
			var base := vertices.size()
			var thickest := 0.0
			for corner in 4:
				var sx := corner & 1
				var sz := corner >> 1
				var side_x := cell + (1 if sx == 1 else -1)
				var side_z := cell + (nx if sz == 1 else -nx)
				var across := side_z + (1 if sx == 1 else -1)
				var a := cell if shut[sx] or floors[side_x] <= UNKNOWN else side_x
				var b := cell if shut[2 + sz] or floors[side_z] <= UNKNOWN else side_z
				var c := across
				if a == cell or b == cell or floors[across] <= UNKNOWN:
					c = a if b == cell else b
				var mine := h[cell]
				var thick := (mine + h[a] + h[b] + h[c]) * 0.25
				var before := (shown[cell] + shown[a] + shown[b] + shown[c]) * 0.25
				var under := (ground + floors[a] + floors[b] + floors[c]) * 0.25
				var noise := _hash(int(edge_x[sx] * 8.0 + origin.x * 8.0) * 73 + int(edge_z[sz] * 8.0) * 919)
				thick *= 0.88 + 0.24 * noise
				before *= 0.88 + 0.24 * noise
				thickest = maxf(thickest, maxf(thick, before))
				vertices.append(Vector3(origin.x + edge_x[sx], under + thick - 0.015, origin.y + edge_z[sz]))
				var slope_x := (h[a] + h[c] - mine - h[b]) * 0.5 / STEP * (1.0 if sx == 1 else -1.0)
				var slope_z := (h[b] + h[c] - mine - h[a]) * 0.5 / STEP * (1.0 if sz == 1 else -1.0)
				normals.append(Vector3(-slope_x, 1.0, -slope_z).normalized())
				custom.append_array([under + before - 0.015, before, thick, noise])
			if thickest < 0.004:
				vertices.resize(base)
				normals.resize(base)
				custom.resize(base * 4)
				continue
			indices.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])
	job["vertices"] = vertices
	job["normals"] = normals
	job["custom"] = custom
	job["indices"] = indices


static func _hash(value: int) -> float:
	var k := (value ^ 61) ^ (value >> 16 & 0xffff)
	k = (k * 9) & 0x7fffffff
	k ^= k >> 4
	k = (k * 0x27d4eb2d) & 0x7fffffff
	k ^= k >> 15
	return float(k & 0xffff) / 65535.0


## Cascotes de verdad encima. Cada celda da siempre los mismos: al crecer el montículo suben con él.
static func _scatter(job: Dictionary, h: PackedFloat32Array) -> void:
	var recipe: Array = job["recipe"]
	if recipe.is_empty():
		job["pieces"] = []
		return
	var looks: Array[DebrisLook] = []
	for entry: Array in recipe:
		looks.append(DebrisLook.new(entry[0], entry[2], entry[2]))
	var nx: int = job["nx"]
	var region: Rect2i = job["region"]
	var floors: PackedFloat32Array = job["floors"]
	var shown: PackedFloat32Array = job["shown"]
	var origin: Vector2 = job["origin"]
	var rng := RandomNumberGenerator.new()
	var buffer := PackedFloat32Array()
	var from := PackedFloat32Array()
	var to := PackedFloat32Array()
	for z in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var cell := z * nx + x
			if h[cell] < 0.05 or floors[cell] <= UNKNOWN:
				continue
			rng.seed = cell * 7919 + 17
			for n in 2:
				if rng.randf() > PIECES_PER_CELL or to.size() >= MAX_PIECES:
					continue
				var size := rng.randf_range(0.09, 0.24)
				var pick := rng.randf()
				var look := looks[0]
				for k in recipe.size():
					pick -= float(recipe[k][1])
					if pick <= 0.0:
						look = looks[k]
						break
				var piece := look.piece_with(rng, size)
				var turn := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.7, 0.7)) * Basis(Vector3.BACK, rng.randf_range(-0.5, 0.5))
				var at := origin + Vector2(x + rng.randf_range(0.15, 0.85), z + rng.randf_range(0.15, 0.85)) * STEP
				var base := buffer.size()
				buffer.resize(base + DebrisLook.STRIDE)
				DebrisLook.write_transform(buffer, base, turn * Basis.from_scale(piece), Vector3(at.x, 0.0, at.y))
				look.write(buffer, base + 12, false, rng.randf() * 0.18)
				buffer[base + 15] = rng.randf()
				from.append(floors[cell] + shown[cell] - (0.12 if shown[cell] < 0.05 else 0.0))
				to.append(floors[cell] + h[cell] + 0.01)
	job["pieces"] = [buffer, from, to]


## Kilos sobre cada losa de la planta.
static func _weigh(job: Dictionary, h: PackedFloat32Array) -> void:
	var graph: StructureGraph = job["graph"]
	var alive: PackedByteArray = job["alive"]
	var nx: int = job["nx"]
	var nz: int = job["nz"]
	var origin: Vector2 = job["origin"]
	var level_y: float = job["level_y"]
	var loads := {}
	for i in graph.element_count():
		if alive[i] == 0 or graph.kinds[i] != StructureGraph.Kind.SLAB:
			continue
		var box := graph.world_box(i)
		if absf(box.end.y - level_y) > 0.2:
			continue
		var sum := 0.0
		for z in range(maxi(roundi((box.position.z - origin.y) / STEP), 0), mini(roundi((box.end.z - origin.y) / STEP), nz)):
			for x in range(maxi(roundi((box.position.x - origin.x) / STEP), 0), mini(roundi((box.end.x - origin.x) / STEP), nx)):
				sum += h[z * nx + x]
		if sum > 0.0:
			loads[i] = sum * CELL_AREA * DENSITY
	job["loads"] = loads


# --- De vuelta en el hilo principal ----------------------------------------------------------

func _apply() -> void:
	var job := _job
	_job = {}
	_shown = job["shown"]
	heights = job["heights"]
	_drawn = job["drawn"]
	_filled = job["filled"]
	_grow = 0.0
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = job["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = job["normals"]
	arrays[Mesh.ARRAY_CUSTOM0] = job["custom"]
	arrays[Mesh.ARRAY_INDEX] = job["indices"]
	if (job["indices"] as PackedInt32Array).is_empty():
		_mesh.mesh = null
	else:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.custom_aabb = mesh.get_aabb().grow(0.4)
		_mesh.mesh = mesh
	var recipe: Array = job["recipe"]
	if not recipe.is_empty():
		_mesh.set_instance_shader_parameter(&"tint", recipe[0][2])
		_mesh.set_instance_shader_parameter(&"piece_kind", float(recipe[0][0]))
		_mesh.set_instance_shader_parameter(&"tint_b", recipe[1][2] if recipe.size() > 1 else recipe[0][2])
		_mesh.set_instance_shader_parameter(&"share_b", float(recipe[1][1]) if recipe.size() > 1 else 0.0)
	var pieces: Array = job["pieces"]
	if pieces.is_empty() or (pieces[1] as PackedFloat32Array).is_empty():
		_pieces.multimesh = null
	else:
		_piece_buffer = pieces[0]
		_piece_from = pieces[1]
		_piece_to = pieces[2]
		if _pieces.multimesh == null or _pieces.multimesh.instance_count != _piece_to.size():
			_pieces.multimesh = DebrisLook.multimesh(false, _piece_to.size())
	_show_growth()
	_solid_dirty = true
	if job.has("loads"):
		_carry(job["loads"])
	var frame := structure.global_transform
	for cell: int in job["lost"]:
		var at := center_of(cell)
		spilled.emit(frame * Vector3(at.x, level_y - 0.3, at.y), job["lost"][cell])


func _show_growth() -> void:
	var t := _eased()
	_mesh.set_instance_shader_parameter(&"grow", t)
	if _pieces.multimesh == null:
		return
	for k in _piece_to.size():
		_piece_buffer[k * DebrisLook.STRIDE + 7] = lerpf(_piece_from[k], _piece_to[k], t)
	_pieces.multimesh.buffer = _piece_buffer


## El peso del escombro carga las losas; si no aguantan, caen.
func _carry(loads: Dictionary) -> void:
	var graph := structure.graph
	var heavier := false
	for i: int in _loads:
		if not loads.has(i):
			graph.add_load(i, -float(_loads[i]))
	for i: int in loads:
		var change := float(loads[i]) - float(_loads.get(i, 0.0))
		graph.add_load(i, change)
		heavier = heavier or change > DebrisPhysics.MIN_LOAD
	_loads = loads
	if heavier:
		service.mark_dirty(structure)


## Cajas donde el montículo es alto. Donde hay un soldado o algo suelto no se pone (se vuelve a probar después).
func _rebuild_solids() -> void:
	for body in solids:
		if is_instance_valid(body):
			service.disturb(body.get_meta(&"rubble_aabb"))
			body.get_parent().remove_child(body)
			body.queue_free()
	var had := not solids.is_empty()
	solids.clear()
	_held.clear()
	var wide := nx / SOLID_STEP
	var used := {}
	var space := structure.get_world_3d().direct_space_state
	for bz in nz / SOLID_STEP:
		var bx := 0
		while bx < wide and solids.size() < MAX_SOLIDS:
			var tall := _block(bx, bz)
			if tall.x < SOLID_HEIGHT or used.has(bz * wide + bx):
				bx += 1
				continue
			var end_x := bx
			var low := tall.x
			var ground := tall.y
			while end_x + 1 < wide and not used.has(bz * wide + end_x + 1):
				var next := _block(end_x + 1, bz)
				if next.x < SOLID_HEIGHT or absf(next.x - tall.x) > 0.25 or absf(next.y - ground) > 0.15:
					break
				end_x += 1
				low = minf(low, next.x)
			var end_z := bz
			while end_z + 1 < nz / SOLID_STEP:
				var fits := true
				for k in range(bx, end_x + 1):
					var next := _block(k, end_z + 1)
					if next.x < SOLID_HEIGHT or absf(next.x - tall.x) > 0.25 or absf(next.y - ground) > 0.15 or used.has((end_z + 1) * wide + k):
						fits = false
						break
				if not fits:
					break
				end_z += 1
			for k in range(bz, end_z + 1):
				for m in range(bx, end_x + 1):
					used[k * wide + m] = true
			var side := SOLID_STEP * STEP
			var size := Vector3((end_x - bx + 1) * side, low * 0.9, (end_z - bz + 1) * side)
			var center := Vector3(origin.x + bx * side + size.x * 0.5, ground + size.y * 0.5, origin.y + bz * side + size.z * 0.5)
			_add_solid(space, center, size)
			bx = end_x + 1
	if service.cover != null and had:
		service.cover.prune_dead()
	if had or not solids.is_empty():
		service.navigation_dirty.emit()


func _place_held() -> void:
	var waiting := _held
	_held = []
	var before := solids.size()
	for entry in waiting:
		_add_solid(structure.get_world_3d().direct_space_state, entry[0], entry[1])
	if solids.size() > before:
		service.navigation_dirty.emit()


## Altura media y piso del bloque de SOLID_STEP × SOLID_STEP celdas.
func _block(bx: int, bz: int) -> Vector2:
	var sum := 0.0
	var ground := 0.0
	for z in SOLID_STEP:
		for x in SOLID_STEP:
			var cell := (bz * SOLID_STEP + z) * nx + bx * SOLID_STEP + x
			if heights[cell] <= 0.0:
				return Vector2.ZERO
			sum += heights[cell]
			ground += floors[cell]
	return Vector2(sum, ground) / (SOLID_STEP * SOLID_STEP)


func _add_solid(space: PhysicsDirectSpaceState3D, center: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var place := structure.global_transform * Transform3D(Basis.IDENTITY, center)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = place
	query.collision_mask = StructureService.SOLDIER_LAYER | StructureService.VEHICLE_LAYER
	if not space.intersect_shape(query, 1).is_empty():
		_held.append([center, size])
		_retry = RETRY_SECONDS
		return
	var body := StaticBody3D.new()
	body.name = "PileSolid"
	body.collision_layer = StructureService.WORLD_LAYER
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	service.debris_root.add_child(body)
	body.global_transform = place
	var bounds := place * AABB(-size * 0.5, size)
	body.set_meta(&"rubble_aabb", bounds)
	service._add_rubble_cover(body, bounds)
	solids.append(body)


# --- Guardado --------------------------------------------------------------------------------

func capture() -> Dictionary:
	var pairs := PackedFloat32Array()
	for cell in heights.size():
		var h: float = heights[cell] + _poured.get(cell, 0.0) / CELL_AREA
		if h > 0.005:
			pairs.append_array([cell, h])
	if pairs.is_empty():
		return {}
	var made: Array = []
	for kind: int in mix:
		made.append([kind, mix[kind][0], (mix[kind][1] as Color).to_html(false)])
	return {"level": level, "grid": [nx, nz], "mix": made, "cells": MapData.encode_bytes(pairs.to_byte_array())}


## Repone lo guardado: se vierte en su celda y se vuelve a acomodar.
func restore(data: Dictionary) -> void:
	var grid: Array = data.get("grid", [])
	if grid.size() != 2 or int(grid[0]) != nx or int(grid[1]) != nz:
		return
	var made: Variant = data.get("mix")
	for entry: Variant in made if made is Array else []:
		if entry is Array and (entry as Array).size() >= 3 and DebrisLook.Kind.values().has(int(entry[0])):
			_blend(int(entry[0]), maxf(float(entry[1]), 0.001), Color.from_string(str(entry[2]), Color(0.5, 0.46, 0.42)))
	var bytes := Marshalls.base64_to_raw(str(data.get("cells", "")))
	if bytes.size() % 8 != 0:
		return
	var pairs := bytes.to_float32_array()
	for k in pairs.size() / 2:
		var cell := int(pairs[k * 2])
		if cell < 0 or cell >= heights.size() or not is_finite(pairs[k * 2 + 1]):
			continue
		var at := center_of(cell)
		pour(Vector3(at.x, level_y, at.y), clampf(pairs[k * 2 + 1], 0.0, MAX_HEIGHT) * CELL_AREA, null)

class_name VehicleHullShape
extends RefCounted

## JUG-216: colisión del casco y de la torreta que sigue la forma del modelo (no una caja recta que
## sobra en el glacis inclinado y deja las vainas flotando). Se mide la superficie de arriba de las
## mallas en una rejilla de CELL_M (la altura máxima de los triángulos en cada esquina) y cada celda
## pasa a un prisma convexo: sus cuatro esquinas de arriba y el fondo de su franja. Las celdas vecinas
## que caen en un mismo plano (techo, glacis) se juntan en una sola pieza (Jolt no acepta formas
## cóncavas en un cuerpo dinámico, y menos piezas cuestan menos).
## - Casco: todas las mallas del modelo menos la torreta y las ruedas, en tres franjas a lo ancho:
##   la del medio llega hasta el fondo del casco; las de los lados, solo hasta encima de las cintas
##   (VehicleRig.track_free_top_y: la oruga suelta no puede nacer adentro del casco).
## - Torreta: sus mallas menos el cañón (que se eleva), respecto del aro, con la torreta a 0°; el
##   vehículo gira sus piezas con la torreta.
## - JUG-225: sin la rampa ni el interior (nodos del rig): la rampa tiene su propio cuerpo. Si el rig trae la
##   caja libre del compartimento de tropas, las celdas cuyo centro cae en ella no van macizas: quedan una losa
##   de piso (hasta el piso de adentro) y otra de techo (desde el techo de adentro).
## Genérico: sale de las mallas de cualquier modelo con nodos de torreta y ruedas (rig.json). Se arma
## una vez por modelo y se comparte (las formas son recursos inmutables).

## Lado de la celda (m) y cuánto puede apartarse del plano una esquina para juntar celdas (m).
const CELL_M: float = 0.2
const FLAT_TOLERANCE: float = 0.02
## Media celda de una celda con escalón que sube más que esto de una esquina a otra: queda plana abajo (m).
const STEP_M: float = 0.03
## Prismas más bajos que esto no se arman (m).
const MIN_THICKNESS: float = 0.04
## Una esquina más alta que todas sus vecinas por más que esto es una antena o un mástil: se baja.
const SPIKE_M: float = 0.3

static var _cache: Dictionary = {}

## Piezas del casco (sistema del vehículo) y de la torreta (respecto del aro, torreta a 0°).
var hull_pieces: Array[ConvexPolygonShape3D] = []
var turret_pieces: Array[ConvexPolygonShape3D] = []
## Triángulos medidos (sistema del vehículo / del aro), para pruebas y para medir la superficie.
var hull_faces := PackedVector3Array()
var turret_faces := PackedVector3Array()
## Cilindro inscrito de la torreta (respecto del aro): está adentro de ella con cualquier giro. Va en el
## cuerpo del vehículo (no hay que moverlo al girar la torreta) para los choques con otros vehículos, los
## proyectiles y los rayos que buscan vehículos. null si la torreta es demasiado chica.
var turret_core: CylinderShape3D
var turret_core_center: Vector3 = Vector3.ZERO


## Forma del modelo `model` (ya instanciado, sin agregar al árbol) del vehículo; null si el modelo no
## trae mallas. Se guarda por modelo y rig.
static func for_model(definition: VehicleDefinition, rig: VehicleRig, model: Node3D) -> VehicleHullShape:
	var key := "%s|%s" % [definition.model_path, definition.rig_path]
	if _cache.has(key):
		return _cache[key]
	var shape := VehicleHullShape.new()
	if not shape._build(rig, model):
		shape = null
	_cache[key] = shape
	return shape


func _build(rig: VehicleRig, model: Node3D) -> bool:
	var to_vehicle := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) if rig.model_faces_plus_z else Transform3D.IDENTITY
	var turret := TrackedVehicle._model_node(model, rig.turret_node)
	var gun := TrackedVehicle._model_node(model, rig.gun_node)
	var hull_skip: Array[Node] = []
	if turret != null:
		hull_skip.append(turret)
	for wheel in rig.wheels:
		var node := TrackedVehicle._model_node(model, wheel.node_name)
		if node != null:
			hull_skip.append(node)
	for path: String in [rig.ramp_node if rig.has_ramp else "", rig.interior_node]:
		var extra := TrackedVehicle._model_node(model, path)
		if extra != null:
			hull_skip.append(extra)
	for door in rig.side_doors:
		for leaf in door.leaves:
			var extra := TrackedVehicle._model_node(model, leaf.node_name)
			if extra != null:
				hull_skip.append(extra)
	hull_faces = _faces(model, model, hull_skip, to_vehicle)
	if hull_faces.is_empty():
		return false
	var inner := rig.track_free_inner_x()
	var track_top := rig.track_free_top_y()
	var bounds := _bounds(hull_faces)
	var floor_y := bounds.position.y
	var half := maxf(absf(bounds.position.x), absf(bounds.end.x))
	var strips: Array[Vector3] = []
	# JUG-291: con ruedas no hay cinta que dejar libre: la panza de los costados sale de la malla (guardabarros).
	if not rig.wheeled and inner > 0.1 and inner < half - 0.05:
		strips = [Vector3(-half, -inner, track_top), Vector3(-inner, inner, floor_y), Vector3(inner, half, track_top)]
	else:
		strips = [Vector3(-half, half, floor_y)]
	hull_pieces = _pieces(hull_faces, strips, bounds.position.z, bounds.end.z, true, rig.compartment_free_box, 0)
	if rig.compartment_free_box.size.x > 0.0:
		for mode: int in [1, 2]:
			hull_pieces.append_array(_pieces(hull_faces, strips, bounds.position.z, bounds.end.z, true, rig.compartment_free_box, mode))
	if turret != null:
		var ring := Transform3D(Basis.IDENTITY, -rig.turret_pivot) * to_vehicle
		var turret_skip: Array[Node] = []
		if gun != null:
			turret_skip.append(gun)
		turret_faces = _faces(model, turret, turret_skip, ring)
		if not turret_faces.is_empty():
			var tb := _bounds(turret_faces)
			turret_pieces = _pieces(turret_faces, [Vector3(tb.position.x, tb.end.x, 0.0)], tb.position.z, tb.end.z)
			_fit_turret_core(tb)
	return not hull_pieces.is_empty()


## Cilindro sobre el eje del aro, adentro de la torreta con cualquier giro: alto hasta el 75 % de la altura
## media del techo y de radio la distancia al primer punto de la rejilla más bajo que eso.
func _fit_turret_core(bounds: AABB) -> void:
	var nx := maxi(2, ceili(bounds.size.x / CELL_M) + 1)
	var nz := maxi(2, ceili(bounds.size.z / CELL_M) + 1)
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	for i in nx:
		xs.append(lerpf(bounds.position.x, bounds.end.x, float(i) / (nx - 1)))
	for j in nz:
		zs.append(lerpf(bounds.position.z, bounds.end.z, float(j) / (nz - 1)))
	var heights := _heights(turret_faces, xs, zs)
	_remove_spikes(heights, nx, nz)
	var roof := PackedFloat32Array()
	for h in heights:
		if h > 0.05:
			roof.append(h)
	if roof.is_empty():
		return
	roof.sort()
	var top := roof[roof.size() / 2] * 0.75
	var radius := minf(minf(-bounds.position.x, bounds.end.x), minf(-bounds.position.z, bounds.end.z))
	for i in nx:
		for j in nz:
			if heights[i * nz + j] < top:
				radius = minf(radius, Vector2(xs[i], zs[j]).length() - CELL_M)
	if radius < 0.3 or top < 0.2:
		return
	turret_core = CylinderShape3D.new()
	turret_core.radius = radius
	turret_core.height = top
	turret_core_center = Vector3(0.0, top * 0.5, 0.0)


## Triángulos (en `to_space`) de las mallas debajo de `start`, sin las que cuelgan de `skip`.
static func _faces(model: Node3D, start: Node3D, skip: Array[Node], to_space: Transform3D) -> PackedVector3Array:
	var result := PackedVector3Array()
	var found := start.find_children("*", "MeshInstance3D", true, false)
	if start is MeshInstance3D:
		found.insert(0, start)
	for node in found:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null or _under(mesh_instance, skip, model):
			continue
		var xf := to_space * (VehicleRig._relative_transform(model, mesh_instance) if mesh_instance != model else Transform3D.IDENTITY)
		for p in mesh_instance.mesh.get_faces():
			result.append(xf * p)
	return result


static func _under(node: Node, skip: Array[Node], model: Node) -> bool:
	var current := node
	while current != null and current != model:
		if skip.has(current):
			return true
		current = current.get_parent()
	return false


static func _bounds(faces: PackedVector3Array) -> AABB:
	var box := AABB(faces[0], Vector3.ZERO)
	for p in faces:
		box = box.expand(p)
	return box


## Prismas de `faces` en franjas a lo ancho (x0, x1, fondo) entre z0 y z1, macizos desde el fondo de la
## franja hasta la superficie de arriba del modelo; con `under` (el casco, que es una malla cerrada), desde
## la superficie de abajo (el frente inclinado bajo la nariz no ara el suelo). La torreta va maciza: su malla
## no tiene panza y una pieza hueca dejaría pasar una vaina al girar. Se mide a media celda: una
## celda con sus 9 muestras en el plano de sus esquinas es lisa (techo, glacis, panza, frente inclinado de
## abajo) y sus prismas siguen ese plano; si no (escalón, borde, luz, escotilla, gancho), cada media celda
## queda plana en su muestra más baja arriba y en la más alta abajo: nunca sobra por fuera de lo que se ve
## (a lo sumo se hunde un poco en un detalle). Una media celda con alguna esquina sin triángulos (borde del
## casco) no se arma.
## JUG-225: `hole` (sistema del vehículo; tamaño cero: ninguno) y `mode`: 0 todo menos las medias celdas cuyo
## centro cae en el hueco; 1 solo esas, hasta el piso del hueco; 2 solo esas, desde su techo.
static func _pieces(faces: PackedVector3Array, strips: Array[Vector3], z0: float, z1: float, under: bool = false,
		hole: AABB = AABB(), mode: int = 0) -> Array[ConvexPolygonShape3D]:
	var result: Array[ConvexPolygonShape3D] = []
	var nz := maxi(1, ceili((z1 - z0) / CELL_M))
	var zs := PackedFloat32Array()
	for j in nz * 2 + 1:
		zs.append(lerpf(z0, z1, float(j) / (nz * 2)))
	for strip in strips:
		var nx := maxi(1, ceili((strip.y - strip.x) / CELL_M))
		var xs := PackedFloat32Array()
		for i in nx * 2 + 1:
			xs.append(lerpf(strip.x, strip.y, float(i) / (nx * 2)))
		var fz := zs.size()
		var tops := _heights(faces, xs, zs)
		_remove_spikes(tops, xs.size(), fz)
		# La superficie de abajo: la más baja de los triángulos (los ganchos sueltos también se recortan).
		var lows := _heights(faces, xs, zs, true)
		if not under:
			lows.fill(INF)
		for k in lows.size():
			lows[k] = -lows[k]
		_remove_spikes(lows, xs.size(), fz)
		for k in lows.size():
			lows[k] = -lows[k]
		var bottom := strip.z
		# Por media celda, 8 alturas: arriba y abajo en sus esquinas 00, 10, 01, 11; NAN: sin prisma.
		var mx := nx * 2
		var mz := nz * 2
		var corners := PackedFloat32Array()
		corners.resize(mx * mz * 8)
		corners.fill(NAN)
		for i in nx:
			for j in nz:
				var top_samples := PackedFloat32Array()
				var low_samples := PackedFloat32Array()
				for di in 3:
					for dj in 3:
						var k := (i * 2 + di) * fz + j * 2 + dj
						top_samples.append(tops[k])
						low_samples.append(maxf(lows[k], bottom) if lows[k] != INF else bottom)
				var top_smooth := _smooth(top_samples)
				var low_smooth := _smooth(low_samples)
				for si in 2:
					for sj in 2:
						var ids := [si * 3 + sj, (si + 1) * 3 + sj, si * 3 + sj + 1, (si + 1) * 3 + sj + 1]
						var top := PackedFloat32Array()
						var low := PackedFloat32Array()
						for id: int in ids:
							top.append(top_samples[id])
							low.append(low_samples[id])
						var top_min := minf(minf(top[0], top[1]), minf(top[2], top[3]))
						if top_min == -INF:
							continue
						var top_max := maxf(maxf(top[0], top[1]), maxf(top[2], top[3]))
						if not top_smooth and top_max - top_min > STEP_M:
							top = PackedFloat32Array([top_min, top_min, top_min, top_min])
						var low_min := minf(minf(low[0], low[1]), minf(low[2], low[3]))
						var low_max := maxf(maxf(low[0], low[1]), maxf(low[2], low[3]))
						if not low_smooth and low_max - low_min > STEP_M:
							low = PackedFloat32Array([low_max, low_max, low_max, low_max])
						if hole.size.x > 0.0:
							var cx := (xs[i * 2 + si] + xs[i * 2 + si + 1]) * 0.5
							var cz := (zs[j * 2 + sj] + zs[j * 2 + sj + 1]) * 0.5
							var inside := cx > hole.position.x and cx < hole.end.x and cz > hole.position.z and cz < hole.end.z
							if inside != (mode != 0):
								continue
							for c in 4:
								if mode == 1:
									top[c] = minf(top[c], hole.position.y)
								elif mode == 2:
									low[c] = maxf(low[c], hole.end.y)
						var k := ((i * 2 + si) * mz + j * 2 + sj) * 8
						var thick := false
						for c in 4:
							var t := maxf(top[c], bottom)
							var b := minf(low[c], t - MIN_THICKNESS)
							thick = thick or t - bottom >= MIN_THICKNESS
							corners[k + c] = t
							corners[k + 4 + c] = maxf(b, bottom - MIN_THICKNESS)
						if not thick:
							for c in 8:
								corners[k + c] = NAN
		# Juntar medias celdas (voraz en 2D): desde la primera libre, se estira a lo largo (z) mientras todo
		# siga en un plano (arriba y abajo) y después a lo ancho (x).
		var used: Array[bool] = []
		used.resize(mx * mz)
		for i in mx:
			for j in mz:
				if used[i * mz + j] or is_nan(corners[(i * mz + j) * 8]):
					continue
				var j_end := j + 1
				while j_end < mz and not used[i * mz + j_end] and _flat(corners, mz, i, j, i + 1, j_end + 1):
					j_end += 1
				var i_end := i + 1
				while i_end < mx and _flat(corners, mz, i, j, i_end + 1, j_end, used):
					i_end += 1
				for ii in range(i, i_end):
					for jj in range(j, j_end):
						used[ii * mz + jj] = true
				var top := _rect_corners(corners, mz, i, j, i_end, j_end, 0)
				var low := _rect_corners(corners, mz, i, j, i_end, j_end, 4)
				var points := PackedVector3Array()
				var ends: Array[Vector2i] = [Vector2i(i, j), Vector2i(i_end, j), Vector2i(i, j_end), Vector2i(i_end, j_end)]
				for c in 4:
					var x := xs[ends[c].x]
					var z := zs[ends[c].y]
					points.append(Vector3(x, top[c], z))
					points.append(Vector3(x, low[c], z))
				var shape := ConvexPolygonShape3D.new()
				shape.points = points
				result.append(shape)
	return result


## Las 9 muestras (3 × 3) de una celda caen en el plano de sus cuatro esquinas (ninguna falta).
static func _smooth(samples: PackedFloat32Array) -> bool:
	for h in samples:
		if h == -INF or h == INF:
			return false
	if absf(samples[0] + samples[8] - samples[6] - samples[2]) > FLAT_TOLERANCE:
		return false
	for di in 3:
		for dj in 3:
			var plane := lerpf(lerpf(samples[0], samples[6], di * 0.5), lerpf(samples[2], samples[8], di * 0.5), dj * 0.5)
			if absf(samples[di * 3 + dj] - plane) > FLAT_TOLERANCE:
				return false
	return true


## Alturas de las cuatro puntas (00, 10, 01, 11) del rectángulo de medias celdas [i0, i1) × [j0, j1): las
## de arriba (`offset` 0) o las de abajo (4).
static func _rect_corners(corners: PackedFloat32Array, nz: int, i0: int, j0: int, i1: int, j1: int, offset: int) -> PackedFloat32Array:
	return PackedFloat32Array([corners[(i0 * nz + j0) * 8 + offset], corners[((i1 - 1) * nz + j0) * 8 + offset + 1],
		corners[(i0 * nz + j1 - 1) * 8 + offset + 2], corners[((i1 - 1) * nz + j1 - 1) * 8 + offset + 3]])


## Todas las medias celdas de [i0, i1) × [j0, j1) tienen prisma, no están usadas y sus esquinas (arriba y
## abajo) caen en el plano de las cuatro puntas del rectángulo (dentro de FLAT_TOLERANCE).
static func _flat(corners: PackedFloat32Array, nz: int, i0: int, j0: int, i1: int, j1: int, used: Array[bool] = []) -> bool:
	for i in range(i0, i1):
		for j in range(j0, j1):
			if is_nan(corners[(i * nz + j) * 8]) or (not used.is_empty() and used[i * nz + j]):
				return false
	var w := float(i1 - i0)
	var d := float(j1 - j0)
	for offset: int in [0, 4]:
		var quad := _rect_corners(corners, nz, i0, j0, i1, j1, offset)
		if absf(quad[0] + quad[3] - quad[1] - quad[2]) > FLAT_TOLERANCE:
			return false
		for i in range(i0, i1):
			for j in range(j0, j1):
				var k := (i * nz + j) * 8 + offset
				for c in 4:
					var u := (i - i0 + (c & 1)) / w
					var v := (j - j0 + (c >> 1)) / d
					var plane := lerpf(lerpf(quad[0], quad[1], u), lerpf(quad[2], quad[3], u), v)
					if absf(corners[k + c] - plane) > FLAT_TOLERANCE:
						return false
	return true


## Altura máxima de los triángulos sobre cada esquina (−INF si no hay ninguno); con `lowest`, la mínima
## (INF si no hay). Las esquinas del borde se miden un milímetro hacia adentro (las caras verticales del
## borde no las tapan siempre).
static func _heights(faces: PackedVector3Array, xs: PackedFloat32Array, zs: PackedFloat32Array, lowest: bool = false) -> PackedFloat32Array:
	var nx := xs.size()
	var nz := zs.size()
	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	heights.fill(INF if lowest else -INF)
	var x0 := xs[0]
	var z0 := zs[0]
	var dx := (xs[nx - 1] - x0) / maxf(nx - 1, 1)
	var dz := (zs[nz - 1] - z0) / maxf(nz - 1, 1)
	var inset := 0.001
	for t in range(0, faces.size(), 3):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		var den := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(den) < 1e-10:
			continue
		var i0 := maxi(0, ceili((minf(a.x, minf(b.x, c.x)) - inset - x0) / dx))
		var i1 := mini(nx - 1, floori((maxf(a.x, maxf(b.x, c.x)) + inset - x0) / dx))
		var j0 := maxi(0, ceili((minf(a.z, minf(b.z, c.z)) - inset - z0) / dz))
		var j1 := mini(nz - 1, floori((maxf(a.z, maxf(b.z, c.z)) + inset - z0) / dz))
		for i in range(i0, i1 + 1):
			var x := clampf(xs[i], x0 + inset, xs[nx - 1] - inset)
			for j in range(j0, j1 + 1):
				var z := clampf(zs[j], z0 + inset, zs[nz - 1] - inset)
				var w1 := ((b.z - c.z) * (x - c.x) + (c.x - b.x) * (z - c.z)) / den
				var w2 := ((c.z - a.z) * (x - c.x) + (a.x - c.x) * (z - c.z)) / den
				var w3 := 1.0 - w1 - w2
				if w1 < -1e-5 or w2 < -1e-5 or w3 < -1e-5:
					continue
				var y := w1 * a.y + w2 * b.y + w3 * c.y
				var k := i * nz + j
				if (y < heights[k]) if lowest else (y > heights[k]):
					heights[k] = y
	return heights


## Baja las esquinas que sobresalen solas (antenas, mástiles finos) a la más alta de sus vecinas.
static func _remove_spikes(heights: PackedFloat32Array, nx: int, nz: int) -> void:
	var source := heights.duplicate()
	for i in nx:
		for j in nz:
			var h := source[i * nz + j]
			if h == -INF:
				continue
			var neighbor := -INF
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var ni := i + d.x
				var nj := j + d.y
				if ni >= 0 and ni < nx and nj >= 0 and nj < nz:
					neighbor = maxf(neighbor, source[ni * nz + nj])
			if neighbor > -INF and h > neighbor + SPIKE_M:
				heights[i * nz + j] = neighbor

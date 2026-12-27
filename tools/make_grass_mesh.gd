extends SceneTree

## JUG-285 (D547): malla de una mata de pasto con briznas de verdad (sin foto): assets/vegetation/game/grass_blades.res.
##   Godot --headless --path . --script res://tools/make_grass_mesh.gd
## Cada vértice lleva la línea media de su brizna; el ancho lo abre grass.gdshader mirando a la cámara:
## - VERTEX línea media; NORMAL dirección de la brizna ahí; UV = (lado × ancho relativo, orden 0–1); UV2 = pie (x, z).
## - CUSTOM0 = (azar, clase: 0 hoja / 1 seca / 2 espiga, giro / TAU, medio ancho / WIDTH_MAX); COLOR.a = alto relativo.
## El orden dice qué briznas se dibujan de lejos: están repartidas parejo, así que con las primeras alcanza para cubrir.

const OUT: String = "res://assets/vegetation/game/grass_blades.res"
const BLADES: int = 56
const RADIUS: float = 0.62
const WIDTH_MAX: float = 0.02
const ROWS: int = 4


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 285
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var roots := PackedVector2Array()
	var custom := PackedFloat32Array()
	var full := PackedInt32Array()
	var half := PackedInt32Array()
	var few := PackedInt32Array()
	for i in BLADES:
		var rank := (i + 0.5) / BLADES
		# Espiral de girasol en orden mezclado (salto áureo): cualquier comienzo de la lista queda repartido.
		var slot := fposmod(i * 0.754877666 + 0.13, 1.0)
		var around := fposmod(i * 0.569840291 + 0.4, 1.0) * TAU
		var root := Vector2(cos(around), sin(around)) * RADIUS * sqrt(slot) + Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03))
		var kind := 0
		if i % 14 == 5:
			kind = 2
		elif i % 7 == 3:
			kind = 1
		var tall := rng.randf_range(0.2, 0.42) if kind != 2 else rng.randf_range(0.48, 0.66)
		var bend := tall * (rng.randf_range(0.25, 0.85) if kind != 2 else rng.randf_range(0.08, 0.25))
		var yaw := rng.randf() * TAU
		var way := Vector3(cos(yaw), 0.0, sin(yaw))
		var width := rng.randf_range(0.0045, 0.0085) if kind != 2 else 0.004
		var chance := rng.randf()
		var first := verts.size()
		for row in ROWS:
			var h := float(row) / (ROWS - 1)
			var spine := Vector3(root.x, 0.0, root.y) + way * bend * h * h + Vector3.UP * tall * (h - 0.22 * bend / tall * h * h)
			var along := (way * 2.0 * bend * h + Vector3.UP * tall * (1.0 - 0.44 * bend / tall * h)).normalized()
			var taper: float = [0.75, 1.0, 0.72, 0.0][row] if kind != 2 else [0.45, 0.35, 1.5, 0.0][row]
			for side: float in ([-1.0, 1.0] if row < ROWS - 1 else [0.0]):
				verts.append(spine)
				normals.append(along)
				colors.append(Color(1, 1, 1, h))
				uvs.append(Vector2(side * taper, rank))
				roots.append(root)
				custom.append_array(PackedFloat32Array([chance, kind / 2.0, yaw / TAU, width / WIDTH_MAX]))
		var tip := first + 6
		for row in 2:
			var a := first + row * 2
			full.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
		full.append_array(PackedInt32Array([first + 4, first + 5, tip]))
		if rank < 0.52:
			half.append_array(PackedInt32Array([first, first + 1, first + 4, first + 1, first + 5, first + 4, first + 4, first + 5, tip]))
		if rank < 0.27:
			few.append_array(PackedInt32Array([first + 2, first + 3, tip]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = roots
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = full
	var mesh := ArrayMesh.new()
	# Niveles: error (m) a partir del cual Godot pasa al siguiente (a 1080p, ~29 m y ~62 m). grass.gdshader ya escondió para
	# entonces las briznas que faltan.
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {0.028: half, 0.06: few},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.custom_aabb = AABB(Vector3(-1.1, -0.1, -1.1), Vector3(2.2, 1.0, 2.2))
	print("[PASTO] ", error_string(ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)), " vértices ", verts.size(),
		" triángulos ", full.size() / 3, " / ", half.size() / 3, " / ", few.size() / 3)
	quit()

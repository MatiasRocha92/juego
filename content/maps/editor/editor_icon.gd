class_name EditorIcon
extends Control

## JUG-150 (D344): íconos del creador de mapas dibujados con líneas (la fuente por defecto no tiene
## símbolos). `kind`: select, terrain, brush, eraser, building, objects, roads, zones, tests, eye,
## eye_off, lock, unlock, folder, layer, grass, flag, road_small, box_small, history, diamond, up, down, trash, bucket, ruler; map, speaker, flask (menú del modo DEV, JUG-181); wave (editor de audio, JUG-204).

var kind: String = ""
var color: Color = EditorTheme.TEXT:
	set(value):
		color = value
		queue_redraw()


static func make(icon_kind: String, size: float = 20.0) -> EditorIcon:
	var icon := EditorIcon.new()
	icon.kind = icon_kind
	icon.custom_minimum_size = Vector2(size, size)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _draw() -> void:
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	var w := maxf(1.5, s / 13.0)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"select":
			_poly([p.call(0.3, 0.15), p.call(0.3, 0.8), p.call(0.45, 0.65), p.call(0.58, 0.9), p.call(0.66, 0.86), p.call(0.53, 0.61), p.call(0.72, 0.6), p.call(0.3, 0.15)], w)
		"terrain":
			_poly([p.call(0.1, 0.8), p.call(0.4, 0.3), p.call(0.55, 0.52), p.call(0.68, 0.38), p.call(0.92, 0.8), p.call(0.1, 0.8)], w)
		"brush":
			_poly([p.call(0.2, 0.85), p.call(0.25, 0.65), p.call(0.7, 0.2), p.call(0.85, 0.35), p.call(0.4, 0.8), p.call(0.2, 0.85)], w)
			draw_line(p.call(0.62, 0.28), p.call(0.77, 0.43), color, w)
		"eraser":
			_poly([p.call(0.15, 0.62), p.call(0.5, 0.25), p.call(0.85, 0.55), p.call(0.55, 0.85), p.call(0.35, 0.85), p.call(0.15, 0.62)], w)
			draw_line(p.call(0.32, 0.45), p.call(0.66, 0.74), color, w)
			draw_line(p.call(0.35, 0.85), p.call(0.88, 0.85), color, w)
		"building":
			_poly([p.call(0.15, 0.5), p.call(0.5, 0.18), p.call(0.85, 0.5)], w)
			_poly([p.call(0.25, 0.42), p.call(0.25, 0.85), p.call(0.75, 0.85), p.call(0.75, 0.42)], w)
			_poly([p.call(0.43, 0.85), p.call(0.43, 0.62), p.call(0.57, 0.62), p.call(0.57, 0.85)], w)
		"objects", "box_small":
			_poly([p.call(0.5, 0.12), p.call(0.85, 0.3), p.call(0.85, 0.7), p.call(0.5, 0.88), p.call(0.15, 0.7), p.call(0.15, 0.3), p.call(0.5, 0.12)], w)
			_poly([p.call(0.15, 0.3), p.call(0.5, 0.48), p.call(0.85, 0.3)], w)
			draw_line(p.call(0.5, 0.48), p.call(0.5, 0.88), color, w)
		"roads", "road_small":
			var pts: Array[Vector2] = []
			for i in 13:
				var t := i / 12.0
				pts.append(p.call(0.25 + 0.5 * t + sin(t * TAU) * 0.12, 0.88 - 0.76 * t))
			draw_polyline(PackedVector2Array(pts), color, w, true)
		"zones", "flag":
			draw_arc(p.call(0.5, 0.5), s * 0.34, 0.0, TAU, 32, color, w, true)
			draw_line(p.call(0.5, 0.33), p.call(0.5, 0.67), color, w)
			draw_line(p.call(0.33, 0.5), p.call(0.67, 0.5), color, w)
		"tests":
			_poly([p.call(0.3, 0.18), p.call(0.82, 0.5), p.call(0.3, 0.82), p.call(0.3, 0.18)], w)
		"eye", "eye_off":
			var top: Array[Vector2] = []
			var bottom: Array[Vector2] = []
			for i in 13:
				var t := i / 12.0
				top.append(p.call(0.12 + 0.76 * t, 0.5 - sin(t * PI) * 0.24))
				bottom.append(p.call(0.12 + 0.76 * t, 0.5 + sin(t * PI) * 0.24))
			draw_polyline(PackedVector2Array(top), color, w, true)
			draw_polyline(PackedVector2Array(bottom), color, w, true)
			draw_circle(p.call(0.5, 0.5), s * 0.09, color)
			if kind == "eye_off":
				draw_line(p.call(0.15, 0.85), p.call(0.85, 0.15), color, w)
		"lock", "unlock":
			_poly([p.call(0.25, 0.48), p.call(0.75, 0.48), p.call(0.75, 0.86), p.call(0.25, 0.86), p.call(0.25, 0.48)], w)
			var right := 0.66
			var arc_center: Vector2 = p.call(0.5, 0.36)
			if kind == "lock":
				draw_arc(arc_center, s * 0.16, PI, TAU, 12, color, w, true)
				draw_line(p.call(0.34, 0.36), p.call(0.34, 0.48), color, w)
				draw_line(p.call(right, 0.36), p.call(right, 0.48), color, w)
			else:
				draw_arc(arc_center + Vector2(-s * 0.16, -s * 0.04), s * 0.16, PI, TAU, 12, color, w, true)
				draw_line(p.call(0.18, 0.32), p.call(0.18, 0.4), color, w)
		"folder":
			_poly([p.call(0.12, 0.3), p.call(0.4, 0.3), p.call(0.48, 0.38), p.call(0.88, 0.38), p.call(0.88, 0.78), p.call(0.12, 0.78), p.call(0.12, 0.3)], w)
		"layer":
			_poly([p.call(0.5, 0.25), p.call(0.88, 0.45), p.call(0.5, 0.65), p.call(0.12, 0.45), p.call(0.5, 0.25)], w)
			_poly([p.call(0.12, 0.6), p.call(0.5, 0.8), p.call(0.88, 0.6)], w)
		"grass":
			draw_line(p.call(0.5, 0.85), p.call(0.5, 0.2), color, w)
			draw_line(p.call(0.5, 0.85), p.call(0.25, 0.35), color, w)
			draw_line(p.call(0.5, 0.85), p.call(0.75, 0.35), color, w)
		"diamond":
			draw_colored_polygon(PackedVector2Array([p.call(0.5, 0.08), p.call(0.92, 0.5), p.call(0.5, 0.92), p.call(0.08, 0.5)]), color)
		"up", "down":
			var tip := 0.25 if kind == "up" else 0.75
			var base := 0.6 if kind == "up" else 0.4
			_poly([p.call(0.25, base), p.call(0.5, tip), p.call(0.75, base)], w)
			draw_line(p.call(0.5, tip), p.call(0.5, 1.0 - tip + (0.1 if kind == "up" else -0.1)), color, w)
		"trash":
			draw_line(p.call(0.2, 0.28), p.call(0.8, 0.28), color, w)
			_poly([p.call(0.3, 0.28), p.call(0.35, 0.85), p.call(0.65, 0.85), p.call(0.7, 0.28)], w)
			_poly([p.call(0.4, 0.28), p.call(0.42, 0.16), p.call(0.58, 0.16), p.call(0.6, 0.28)], w)
		"ruler":
			_poly([p.call(0.12, 0.62), p.call(0.62, 0.12), p.call(0.88, 0.38), p.call(0.38, 0.88), p.call(0.12, 0.62)], w)
			for k in 4:
				var t := 0.22 + k * 0.13
				var tick := 0.12 if k % 2 == 0 else 0.07
				draw_line(p.call(t + 0.02, 0.72 - t), p.call(t + 0.02 + tick, 0.72 - t + tick), color, w * 0.8)
		"bucket":
			_poly([p.call(0.2, 0.35), p.call(0.3, 0.85), p.call(0.7, 0.85), p.call(0.8, 0.35), p.call(0.2, 0.35)], w)
			draw_arc(p.call(0.5, 0.35), s * 0.3, PI, TAU, 12, color, w, true)
			draw_circle(p.call(0.86, 0.62), s * 0.07, color)
		"history":
			draw_arc(p.call(0.5, 0.5), s * 0.34, -PI * 0.9, PI * 1.2, 24, color, w, true)
			draw_line(p.call(0.5, 0.3), p.call(0.5, 0.5), color, w)
			draw_line(p.call(0.5, 0.5), p.call(0.65, 0.6), color, w)
		# JUG-181: menú del modo DEV.
		"map":
			_poly([p.call(0.1, 0.25), p.call(0.37, 0.15), p.call(0.63, 0.25), p.call(0.9, 0.15), p.call(0.9, 0.75),
				p.call(0.63, 0.85), p.call(0.37, 0.75), p.call(0.1, 0.85), p.call(0.1, 0.25)], w)
			draw_line(p.call(0.37, 0.15), p.call(0.37, 0.75), color, w)
			draw_line(p.call(0.63, 0.25), p.call(0.63, 0.85), color, w)
		"speaker":
			_poly([p.call(0.12, 0.38), p.call(0.3, 0.38), p.call(0.52, 0.18), p.call(0.52, 0.82), p.call(0.3, 0.62),
				p.call(0.12, 0.62), p.call(0.12, 0.38)], w)
			draw_arc(p.call(0.52, 0.5), s * 0.17, -PI * 0.3, PI * 0.3, 10, color, w, true)
			draw_arc(p.call(0.52, 0.5), s * 0.32, -PI * 0.3, PI * 0.3, 14, color, w, true)
		# JUG-204: editor de audio del laboratorio de sonido (forma de onda).
		"wave":
			var heights := [0.12, 0.28, 0.18, 0.36, 0.22, 0.1, 0.3, 0.16]
			for k in heights.size():
				var x := 0.14 + k * 0.103
				draw_line(p.call(x, 0.5 - heights[k]), p.call(x, 0.5 + heights[k]), color, w)
		"flask":
			_poly([p.call(0.4, 0.12), p.call(0.4, 0.4), p.call(0.15, 0.85), p.call(0.85, 0.85), p.call(0.6, 0.4),
				p.call(0.6, 0.12)], w)
			draw_line(p.call(0.33, 0.12), p.call(0.67, 0.12), color, w)
			draw_line(p.call(0.27, 0.64), p.call(0.73, 0.64), color, w)


func _poly(points: Array, width: float) -> void:
	var packed := PackedVector2Array()
	for point: Vector2 in points:
		packed.append(point)
	draw_polyline(packed, color, width, true)

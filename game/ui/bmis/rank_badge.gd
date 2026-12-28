class_name RankBadge
extends RefCounted

## JUG-301 (D584): distintivo de una jerarquía, dibujado con líneas: barras la tropa, galones los sargentos, estrellas
## los oficiales y estrellas grandes los generales. Es un signo del juego, el mismo para los dos bandos.


static func draw(canvas: CanvasItem, rect: Rect2, rank: RankDefinition, color: Color) -> void:
	canvas.draw_rect(rect, Color(color, 0.10), true)
	canvas.draw_rect(rect, Color(color, 0.55), false, 1.0)
	var line := maxf(1.5, rect.size.y * 0.075)
	var inner := rect.grow(-rect.size.y * 0.16)
	if rank.base_bar:
		canvas.draw_line(Vector2(inner.position.x, inner.end.y), inner.end, color, line)
		inner.size.y -= line * 2.0
	var count := rank.count
	if count <= 0:
		return
	match rank.mark:
		RankDefinition.Mark.BARS, RankDefinition.Mark.CHEVRONS:
			var pitch := minf(line * 2.1, inner.size.y / maxf(count, 1))
			var rise := inner.size.x * 0.22 if rank.mark == RankDefinition.Mark.CHEVRONS else 0.0
			var top := inner.get_center().y - (pitch * (count - 1) + rise) * 0.5
			for i in count:
				var y := top + pitch * i
				var middle := Vector2(inner.get_center().x, y)
				canvas.draw_polyline(PackedVector2Array([Vector2(inner.position.x, y + rise), middle, Vector2(inner.end.x, y + rise)]), color, line, true)
		_:
			var big := rank.mark == RankDefinition.Mark.BIG_STARS
			var pitch := inner.size.x / count
			var radius := minf(pitch * 0.5, inner.size.y * (0.42 if big else 0.28))
			for i in count:
				_star(canvas, Vector2(inner.position.x + pitch * (i + 0.5), inner.get_center().y), radius, color)


static func _star(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		points.append(center + Vector2.UP.rotated(TAU * i / 10.0) * (radius if i % 2 == 0 else radius * 0.42))
	canvas.draw_colored_polygon(points, color)

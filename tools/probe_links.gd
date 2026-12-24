extends SceneTree

## JUG-113: cuántas uniones del grafo de una casa no tienen celdas de contacto en un lado, por tipo de
## pieza (sin celdas, una unión ancla todo y nada se quiebra por ella).
## Uso: Godot --headless --path . --script res://tools/probe_links.gd -- [semilla] [plantas]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var graph := StructureBuilder.from_layout(MapObjectBuilder.house_layout(int(args[0]) if args.size() > 0 else 4, "ua",
		int(args[1]) if args.size() > 1 else 2, ""))
	var empty: Dictionary = {}
	var total: Dictionary = {}
	for link in graph.link_count():
		for side in 2:
			var i := graph.link_a[link] if side == 0 else graph.link_b[link]
			var o := graph.other(link, i)
			var list: PackedInt32Array = graph.link_cells_a[link] if side == 0 else graph.link_cells_b[link]
			var key := "%s->%s eje %d" % [StructureGraph.Kind.keys()[graph.kinds[i]], StructureGraph.Kind.keys()[graph.kinds[o]], graph.link_axis[link]]
			total[key] = int(total.get(key, 0)) + 1
			if list.is_empty():
				empty[key] = int(empty.get(key, 0)) + 1
	for key in total:
		print("[LINKS] %s: %d de %d sin celdas" % [key, int(empty.get(key, 0)), total[key]])
	quit()

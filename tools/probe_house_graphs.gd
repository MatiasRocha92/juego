extends SceneTree

## JUG-108: ¿se sostienen intactos los grafos de las casas del juego? Recorre semillas, plantas y estados
## de las casas ucranianas y cuenta lo que cae sin ninguna explosión.
## Uso: Godot --headless --path . --script res://tools/probe_house_graphs.gd


func _initialize() -> void:
	var unstable := 0
	var worst := 0
	for damage in ["", "damaged"]:
		for floors in [1, 2]:
			for house_seed in 40:
				var layout := MapObjectBuilder.house_layout(house_seed, "ua", floors, damage)
				var graph := StructureBuilder.from_layout(layout)
				var fallen := 0
				var broken := 0
				for pass_index in 30:
					var result := graph.step()
					fallen += (result["fallen"] as PackedInt32Array).size()
					broken += (result["broken"] as PackedInt32Array).size()
					if (result["fallen"] as PackedInt32Array).is_empty() and (result["broken"] as PackedInt32Array).is_empty():
						break
				worst = maxi(worst, graph.element_count())
				if fallen > 0 or broken > 0:
					unstable += 1
					var names: Array[String] = []
					for i in graph.element_count():
						if graph.alive[i] == 0 and names.size() < 6:
							names.append(graph.names[i])
					print("[HOUSE] %s/%d plantas/semilla %d: caen %d, enlaces rotos %d de %d piezas %s" % [damage, floors, house_seed,
						fallen, broken, graph.element_count(), names])
	print("[HOUSE] inestables %d de 240; hasta %d piezas" % [unstable, worst])
	quit()

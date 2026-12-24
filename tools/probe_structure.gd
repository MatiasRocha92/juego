extends SceneTree

## F8-1: sonda del grafo estructural (sin dibujo). Para cada semilla: elementos, enlaces, coste de
## una pasada, si la casa intacta se sostiene y qué cae al quitar paredes de la planta baja.
## Uso: Godot --headless --path . --script res://tools/probe_structure.gd -- [semillas...]

func _initialize() -> void:
	var seeds: Array[int] = []
	for arg in OS.get_cmdline_user_args():
		seeds.append(int(arg))
	if seeds.is_empty():
		seeds.assign(range(1, 21))
	for house_seed in seeds:
		var layout := HouseGenerator.generate(house_seed)
		var graph := StructureBuilder.from_layout(layout)
		var t0 := Time.get_ticks_usec()
		var rest := graph.step()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var worst := 0.0
		for link in graph.link_count():
			if graph.link_capacity[link] > 0.0:
				worst = maxf(worst, graph.link_load[link] / graph.link_capacity[link])
		var line := "[PROBE] semilla %d: %d plantas, %d elementos, %d enlaces, pasada %.2f ms, en reposo rotos %d caídos %d, peor carga %.2f" % [
			house_seed, layout.floors, graph.element_count(), graph.link_count(), ms, rest["broken"].size(), rest["fallen"].size(), worst]
		# Quitar toda la planta baja de la fachada sur (paños, dinteles y antepechos de L0S).
		var removed := 0
		for i in graph.element_count():
			if graph.names[i].begins_with("L0S"):
				graph.remove(i)
				removed += 1
		var fallen := 0
		var passes := 0
		for k in 60:
			var result := graph.step()
			passes += 1
			fallen += result["fallen"].size()
			if result["broken"].is_empty() and result["fallen"].is_empty():
				break
		print(line + "; sin la fachada sur de la planta baja (%d piezas): caen %d en %d pasadas" % [removed, fallen, passes])
	quit()

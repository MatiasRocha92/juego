class_name KeyHelp
extends RefCounted

## JUG-297: las teclas del juego por tema, para el menú de Esc. Si cambia una tecla, se cambia acá.
## F1–F5 son del panel de comandante; las de prueba van desde F6.

const SECTIONS: Array[Array] = [
	["Selección", [
		["Clic / arrastrar", "Elegir soldados o vehículos"],
		["Doble clic", "El escuadrón entero"],
		["Mayús + clic", "Añadir o quitar"],
		["Esc", "Soltar la selección; sin nada elegido, este menú"],
	]],
	["Cámara", [
		["W A S D", "Mover"],
		["Q / E", "Girar"],
		["Rueda", "Acercar y alejar"],
		["Rueda apretada", "Arrastrar a los lados gira la vista; arriba y abajo la inclina. Dos toques: vista normal"],
		["Clic en el mapa", "Llevar la cámara ahí"],
		["R", "Ocultar o mostrar los tejados (mapas del creador)"],
	]],
	["Soldados", [
		["Clic derecho", "Mover; sobre un enemigo, atacar; sobre un caído, atenderlo; sobre un vehículo propio, subir"],
		["Doble clic derecho", "Ir corriendo"],
		["Mayús + clic der.", "Trotar apuntando"],
		["Ctrl + clic der.", "Tomar posiciones en la cobertura más cercana"],
		["Ctrl + Mayús + clic der.", "Paso sigiloso"],
		["Alt + clic der.", "Fuego de supresión"],
		["Clic en una casa", "Entrar, entrada táctica, agresiva o defenderla"],
		["Espacio", "Detener"],
		["H", "Alto el fuego / fuego a discreción"],
		["Z", "Cuerpo a tierra (corriendo, se lanza)"],
		["G / Mayús + G", "Granada de mano / de humo; después, clic en el lugar"],
		["C", "Cubrirse donde están"],
		["F", "Apoyo: cubrir con fuego a los que avanzan"],
		["B", "Repliegue: correr a un sitio seguro"],
		["X", "Atender al herido más urgente"],
		["T / Supr", "Trazar una trinchera; sobre una hecha, reforzarla o ponerle un refugio / borrar"],
	]],
	["Vehículos", [
		["Clic derecho", "Mover (con Mayús, punto de paso)"],
		["Alt + clic der.", "Disparar ahí"],
		["M", "Misil; después, clic derecho sobre el blanco"],
		["G", "Granadas de humo"],
		["Mayús + G", "Humo de motor"],
		["V", "Vista del artillero del vehículo elegido"],
		["B", "Rampa o puertas"],
		["U", "Desembarcar o embarcar"],
		["X", "Evacuación médica: juntar a los heridos cercanos y atenderlos a bordo (Bradley)"],
		["P", "Abandonar el vehículo"],
		["Espacio", "Detener"],
	]],
	["Comandante", [
		["F1", "Artillería; después, clic en el blanco (Esc cancela)"],
		["F4", "Morteros"],
		["F5", "Cortina de humo"],
		["F2 / F3", "Drones: todavía no están"],
	]],
	["Vista del artillero", [
		["Ratón", "Mover la mira (la torreta la sigue a su velocidad)"],
		["Clic", "Disparar; con el misil, marcar y tirar (otra vez, mientras apunta: cancelar)"],
		["W A S D", "Adelante, girar a la izquierda, frenar o retroceder, girar a la derecha"],
		["Rueda / Z", "Aumento"],
		["1 … 6", "Elegir el arma o la munición"],
		["R / G", "Cadencia / granadas de humo"],
		["N / F", "Cámara de día, térmica o nocturna / lo caliente en blanco o en negro"],
		["M / C", "Mapa / cámara del conductor"],
		["Clic derecho", "Soltar el cursor para tocar las teclas del monitor"],
		["V / Esc", "Volver al mapa de la batalla"],
	]],
	["Pruebas", [
		["Izquierda del 1", "Ventana de rendimiento (también en el creador y los laboratorios)"],
		["F6", "Explosión en el cursor"],
		["F7 / Mayús + F7", "Mortero o artillería en el cursor / cuál"],
		["O", "Hora del día: abrir o cerrar el panel"],
		[", / .", "Mantener: atrasar o adelantar la hora (con Mayús, más despacio)"],
		["F8", "Contenido gráfico sí o no"],
		["F9", "Gran calibre a los elegidos"],
		["F10", "Por qué deciden los elegidos"],
		["F11", "Dónde les pueden ver"],
		["F12", "Volver al creador de mapas"],
		["Mayús + F10", "Líneas de visión de todos"],
		["Mayús + F11", "Coberturas"],
		["Mayús + F12", "Reiniciar"],
		["1 … 0, Tab", "Añadir soldados y heridos de prueba, cambiar de bando"],
		["U / J / K", "Cámara lenta (sin vehículo elegido) / humo fino / daño de las piezas"],
	]],
]


static func plain_text() -> String:
	var lines := PackedStringArray()
	for section in SECTIONS:
		lines.append("— %s —" % section[0])
		for row: Array in section[1]:
			lines.append("%s: %s" % [row[0], row[1]])
	return "\n".join(lines)

## Avance vigente — montículos de escombro (JUG-333), D647, 29/12/2026

Hito y tarjeta activos: destrucción y rendimiento; [JUG-333](tareas/JUG-333.md), falta que el usuario la apruebe.
Última entrega comprobada: lo roto de una casa deja la mitad de los trozos sueltos y un montículo alto contra la pared.
Versión / renderer / backend: Godot 4.7.2, Forward+, Jolt.
Implementado y validado: forma, puertas, pisos altos, guardado, colisión; 10 % peor del derrumbe, de 54–55 a 58–61 FPS.
Implementado sin validar: batalla grande; vehículo contra un montículo.
Pruebas ejecutadas y resultado: rubble_piles (RP-1 a RP-7), structures, debris_look, debris_physics, building, building_entry, house_models, house_generator, house_defense, procedural_clearing, clearing, two_storey, cellar_*, craters, tree_craters, vegetation, vehicle_trees, trench_shelters, explosions, smooth_blasts, blast_effects, he_burst, native_code, map_editor, sound, obstacles, wounds y boot, sin fallos. Suite completa no corrida.
Evidencia: `logs/jug333/` (`casa.gd`, `foto.gd`, `con9`, `con10`, `fin1`, `sin*.log`).
Limitaciones conocidas: solo casas sin bodega; la ganancia de FPS es chica.
Decisiones nuevas: D647.
Próximo incremento concreto: humo a menor resolución, si el usuario lo aprueba.
Punto de reanudación y archivos relevantes: `game/destruction/rubble_pile.gd`, `rubble_piles.gd`, `rubble_pile.gdshader`.

## Avance histórico — la explosión deshace ramas y hojas (JUG-332), D646, 29/12/2026

Hito y tarjeta activos: rendimiento y explosiones; [JUG-332](tareas/JUG-332.md), falta que el usuario la apruebe.
Última entrega comprobada: lo arrancado cae sin hojas y las ramas finas cercanas se deshacen; el tronco queda.
Versión / renderer / backend: Godot 4.7.2, Forward+, Jolt.
Pruebas ejecutadas y resultado: las de la tarjeta, sin fallos. Suite completa no corrida.
Evidencia: `logs/jug328/f332_*.log`, `tronco.jpg`.
Limitaciones conocidas: no baja el pico de la explosión.
Decisiones nuevas: D646.
Próximo incremento concreto: humo a menor resolución, si el usuario lo aprueba.
Punto de reanudación y archivos relevantes: `tree_breaker.gd` (`_survivors`, `PULVERIZE`).

## Avance histórico — humo residual corto y árboles caídos sin hojas (JUG-331), D645, 29/12/2026

Hito y tarjeta activos: rendimiento; [JUG-331](tareas/JUG-331.md), falta que el usuario la apruebe.
Última entrega comprobada: unos 27 s después de una salva, la placa baja de 15 a 5,2 ms por cuadro.
Versión / renderer / backend: Godot 4.7.2, Forward+, Jolt.
Implementado y validado: humo de explosión de 12 a 26 s; lo caído de un árbol, solo madera; hojas del suelo, 12 s; sin palos rectos en el árbol ancho quebrado.
Implementado sin validar: que al usuario le guste la duración del humo y de las hojas.
Pruebas ejecutadas y resultado: las de la tarjeta, sin fallos. Suite completa no corrida.
Evidencia: `logs/jug328/{bosque3,nuevo2}.log`, `tronco.jpg`.
Limitaciones conocidas: el pico de la explosión no cambia.
Decisiones nuevas: D645.
Próximo incremento concreto: humo a menor resolución, si el usuario lo aprueba.
Punto de reanudación y archivos relevantes: `smoke_fluid.gd`, `tree_breaker.gd`, `tree_models.gd`, `leaf_fall.gd`.

## Avance histórico — más partes en C++ y FPS sin tope (JUG-330), D644, 29/12/2026

Hito y tarjeta activos: rendimiento; [JUG-330](tareas/JUG-330.md), falta que el usuario la apruebe.
Última entrega comprobada: salva de 10 de 152 mm: media de 36 a 51–52 FPS, 10 % peor de 15 a 26–28, peor cuadro de 96 a 56–62 ms.
Versión / renderer / backend: Godot 4.7.2, Forward+, Jolt.
Escena principal y comando: la de siempre; compilar el C++ con `bash tools/dev/build_native.sh`.
Implementado y validado: ocho grupos de cálculos en C++ con respaldo en guion; cráter y lectura de navegación repartidos; vehículo quieto barato; sin sincronización vertical.
Implementado sin validar: exportar; batalla grande.
Pruebas ejecutadas y resultado: las de la tarjeta, sin fallos salvo la vaina (inestable por orden, de antes). Suite completa no corrida.
Evidencia: `logs/jug328/` (`g1_guion`, `g4_*`, `g5_*`, `fin`, `hoja_cpp.jpg`, `hoja_guion.jpg`).
Limitaciones conocidas: la placa ocupa 13 ms del cuadro durante la salva; `detonate` sigue siendo el pico.
Decisiones nuevas: D644.
Próximo incremento concreto: el que elija el usuario (placa, batalla en mapas grandes, o seguir con las salvas).
Punto de reanudación y archivos relevantes: `native/src/`, `game/native/native_code.gd`, `tests/suites/test_native_code.gd`.

## Avance histórico — trocitos en C++, prueba (JUG-329), D643, 29/12/2026

```text
Hito y tarjeta activos: rendimiento, JUG-329 (el usuario aprobó probar una pieza en C++).
Última entrega comprobada: los trocitos de las explosiones cuestan 234 ms con el guion y 50 en C++ en la misma salva.
Versión / renderer / backend: Godot 4.7.2, Forward+, Vulkan, RTX 3070 Ti; godot-cpp 10.0.1, GCC 16.2.
Escena principal y comando: content/maps/play/map_play.tscn; compilar con bash tools/dev/build_native.sh.
Implementado y validado: StreakSim, mismo resultado que el guion; sin la biblioteca el juego sigue con el guion.
Implementado sin validar: exportar el juego con la biblioteca.
Pruebas ejecutadas y resultado: smooth_blasts (SB-05 nueva), blast_effects con y sin la biblioteca, vehicle_effects, he_burst, vehicle_damage, explosions, boot, lab_movement; sin fallos. No se corrió la suite completa.
Evidencia (comando, escena, versión, semilla/configuración y log): logs/jug328/parity.gd, nat_guion.log, nat_cpp.log.
Limitaciones conocidas: los FPS de la salva casi no cambian con una sola pieza; solo Windows de 64 bits.
Decisiones nuevas: D643.
Próximo incremento concreto: si el usuario lo aprueba, pasar a C++ hojas, tierra, astillas y árboles.
Punto de reanudación y archivos relevantes: docs/tareas/JUG-329.md, native/, game/native/.
```

# Avances anteriores

Archivo de `docs/ESTADO.md`, sin cambios en el texto. Consultar con Grep por tarjeta (JUG-…) o decisión (D…); no hace falta leerlo entero.

## Avance histórico — rejas del BMP-2M y jaulas antidrones (JUG-338), D652, 30/12/2026

- **Hito y tarjeta activos:** modelos de vehículos; [JUG-338](../tareas/JUG-338.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** BMP-2M con rejas en costados y puertas; BMP-2M y Bradley con jaula antidrones en la torreta.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** laboratorio de vehículos; `Godot --path . --script res://logs/jug338/ver.gd -- <carpeta> bmp_2m`.
- **Implementado y validado:** piezas comunes en `tools/armor_kit_parts.py`; jaulas que giran con la torreta y se rompen con explosiones.
- **Pruebas ejecutadas y resultado:** 15 suites sin fallos (detalle en la tarjeta). Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug338/`.
- **Limitaciones conocidas:** solo se ven, no frenan cohetes ni drones.
- **Decisiones nuevas:** D652.
- **Próximo incremento concreto:** ofrecido, que ladrillos, rejas y jaulas protejan de verdad.
- **Punto de reanudación y archivos relevantes:** `tools/build_bmp2m_armor_kit.py`, `tools/build_bradley_armor_kit.py`, `game/units/vehicles/vehicle_armor_kit.gd`.

## Avance histórico — daño realista y textura del Bradley (JUG-337), D651, 30/12/2026

- **Hito y tarjeta activos:** modelos de vehículos; [JUG-337](../tareas/JUG-337.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** el casco ya no se rasga; agujeros del tamaño del proyectil; ladrillos y rejas que solo ceden con explosiones; textura nueva.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** laboratorio de vehículos; `Godot --path . --script res://logs/jug337/ver.gd -- <carpeta>`.
- **Implementado y validado:** placas `baked`, `VehicleArmorKit.apply_blast`, marcas por calibre, atlas horneado.
- **Pruebas ejecutadas y resultado:** 16 suites de vehículos, efectos y arranque sin fallos (lista en la tarjeta). Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug337/`; 0,08 ms de placa con ocho Bradley.
- **Limitaciones conocidas:** no hay proyectiles de tanque todavía; el BMP-2M sigue perdiendo sus faldones como antes.
- **Decisiones nuevas:** D651.
- **Próximo incremento concreto:** lo que elija el usuario; ofrecido, que ladrillos y rejas protejan de verdad.
- **Punto de reanudación y archivos relevantes:** `game/units/vehicles/vehicle_armor_kit.gd`, `game/effects/vehicle_damage_effects.gd`, `tools/texture_bradley.py`.

## Avance histórico — blindaje BUSK y rejas del Bradley (JUG-336), D650, 30/12/2026

- **Hito y tarjeta activos:** modelos de vehículos; [JUG-336](../tareas/JUG-336.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** el Bradley lleva 95 ladrillos reactivos, las piezas del BUSK y rejas traseras.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** laboratorio de vehículos; `Godot --path . --script res://logs/jug336/ver.gd -- <carpeta> [roto]`.
- **Implementado y validado:** `VehicleArmorKit`, caída de los ladrillos con su placa, efectos sobre los ladrillos.
- **Pruebas ejecutadas y resultado:** sin fallos con el código final: vehicle_damage, vehicles, vehicle_effects, vehicle_explosion, vehicle_tow, vehicle_bmp, vehicle_btr, vehicle_hull_smoke, vehicle_wheel_wreck, smooth_blasts, boot. Antes del último ajuste: vehicle_dismount, vehicle_medevac, vehicle_mobility, vehicle_trees, gunner_view. Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug336/`; 0,04 ms de placa con ocho Bradley.
- **Limitaciones conocidas:** solo se ve, no protege más; la rampa va sin reja.
- **Decisiones nuevas:** D650.
- **Próximo incremento concreto:** que el blindaje proteja de verdad, si el usuario lo quiere.
- **Punto de reanudación y archivos relevantes:** `game/units/vehicles/vehicle_armor_kit.gd`, `tools/build_bradley_armor_kit.py`.

## Avance histórico — luz volumétrica (JUG-335), D649, 30/12/2026

- **Hito y tarjeta activos:** luces; [JUG-335](../tareas/JUG-335.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** rayos de sol y luna entre árboles y por las ventanas; el fuego enciende el aire.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt.
- **Escena principal y comando:** cualquier mapa; `Godot --path . --script res://logs/jug335/luz.gd -- <carpeta> <mapa> <ver|medir|fuego>`.
- **Implementado y validado:** `LightShafts`, opción del menú, humo sin bruma delante.
- **Pruebas ejecutadas y resultado:** sin fallos: day_cycle, bmis_hud, gunner_view, boot, explosions, blast_effects, he_burst, smooth_blasts, vehicle_explosion, rubble_piles, structures. Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug335/`; de 0,25 a 0,6 ms de placa por cuadro a 1920×1080.
- **Limitaciones conocidas:** velado a contraluz al atardecer desde arriba; sin faros ni linternas; no está en el creador; sin medir en batalla grande.
- **Decisiones nuevas:** D649.
- **Próximo incremento concreto:** faros de vehículos y linternas, si el usuario los quiere.
- **Punto de reanudación y archivos relevantes:** `game/world/light_shafts.gd`, `light_shafts.gdshader`, `game/effects/smoke_haze.gdshaderinc`.

## Avance histórico — escalón del montículo y piso que se rompe (JUG-334), D648, 30/12/2026

- **Hito y tarjeta activos:** destrucción de casas; [JUG-334](../tareas/JUG-334.md).
- **Última entrega comprobada:** el montículo que sale de la casa tapa el borde del piso; un impacto directo abre un cráter de tierra en el piso de la planta baja, y rompe el borde de cemento donde no hay pared.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt.
- **Escena principal y comando:** mapa `laboratorio_destruccion`; `Godot --path . --script res://logs/jug334/piso.gd`.
- **Implementado y validado:** `HouseFloor`, `RubblePile._over_ledges`, guardado y navegación del cráter.
- **Pruebas ejecutadas y resultado:** sin fallos: rubble_piles (24), structures, craters, building_entry, map_editor, debris_look, house_models, building, two_storey, trench_shelters, explosions, smooth_blasts, native_code, cellar_damage. Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug334/`; derrumbe de 5 casas: media 102 FPS, 10 % peor 53, igual que antes; abrir el piso, 3,3 ms por paso como mucho.
- **Limitaciones conocidas:** un proyectil que pega en el techo no llega al piso. Sin probar: batalla con soldados cruzando el cráter, vehículos.
- **Decisiones nuevas:** D648.
- **Próximo incremento concreto:** el que elija el usuario (`CONTINUAR.md`).
- **Punto de reanudación y archivos relevantes:** `game/destruction/house_floor.gd`, `rubble_pile.gd`, `structure_service.gd`.

## Avance histórico — montículos de escombro (JUG-333), D647, 29/12/2026

Hito y tarjeta activos: destrucción y rendimiento; [JUG-333](../tareas/JUG-333.md), falta que el usuario la apruebe.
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

Hito y tarjeta activos: rendimiento y explosiones; [JUG-332](../tareas/JUG-332.md), falta que el usuario la apruebe.
Última entrega comprobada: lo arrancado cae sin hojas y las ramas finas cercanas se deshacen; el tronco queda.
Versión / renderer / backend: Godot 4.7.2, Forward+, Jolt.
Pruebas ejecutadas y resultado: las de la tarjeta, sin fallos. Suite completa no corrida.
Evidencia: `logs/jug328/f332_*.log`, `tronco.jpg`.
Limitaciones conocidas: no baja el pico de la explosión.
Decisiones nuevas: D646.
Próximo incremento concreto: humo a menor resolución, si el usuario lo aprueba.
Punto de reanudación y archivos relevantes: `tree_breaker.gd` (`_survivors`, `PULVERIZE`).

## Avance histórico — humo residual corto y árboles caídos sin hojas (JUG-331), D645, 29/12/2026

Hito y tarjeta activos: rendimiento; [JUG-331](../tareas/JUG-331.md), falta que el usuario la apruebe.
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

Hito y tarjeta activos: rendimiento; [JUG-330](../tareas/JUG-330.md), falta que el usuario la apruebe.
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

## Avance histórico — más cuadros con muchas explosiones (JUG-328), D642, 29/12/2026

```text
Hito y tarjeta activos: rendimiento, JUG-328 (pedido del usuario: 10 FPS con 10 explosiones).
Última entrega comprobada: 10 disparos de 152 mm en 2 s: el 10 % peor pasa de 7 a 21 FPS y la media de 16 a 45 (la media favorecida por una ventana más larga).
Versión / renderer / backend: Godot 4.7.2, Forward+, Vulkan, RTX 3070 Ti.
Escena principal y comando: content/maps/play/map_play.tscn, mapa «arboles».
Implementado y validado: choques por rayo, sombras de fogonazos, casas y trincheras por partes, efectos según la carga, humo con menos muestras si hay 3 nubes o más, tope de 5 pasos por cuadro.
Implementado sin validar: falta que el usuario lo pruebe en su partida; salvas de más de 10 disparos no se midieron con la versión final.
Pruebas ejecutadas y resultado: explosiones, humo, cráteres, estructuras, trincheras, refugios, bodegas, árboles, vehículos, HUD, creador, caminos y laboratorios; sin fallos al cierre. No se corrió la suite completa.
Evidencia (comando, escena, versión, semilla/configuración y log): bash logs/jug328/m.sh <nombre> tiros=10 dur=2 cola=5 (salva.gd, semilla fija); d1.log (antes) y finalb.log (ahora); cmp/todo.png.
Limitaciones conocidas: durante la salva baja a unos 16–25 FPS; punteado fino en el fuego de cerca, anterior a esta tarjeta.
Decisiones nuevas: D642.
Próximo incremento concreto: abaratar la detonación y la navegación, o la batalla en mapas grandes, según diga el usuario.
Punto de reanudación y archivos relevantes: docs/tareas/JUG-328.md, logs/jug328/.
```

## Avance histórico — ventana de rendimiento (JUG-327), D641, 29/12/2026

```text
Hito y tarjeta activos: rendimiento, JUG-327 (pedido del usuario).
Última entrega comprobada: ventana con cuadros por segundo, gráfico, quién frena, tiempos por parte, velocidad de la batalla y del humo, y cantidades de la escena.
Versión / renderer / backend: Godot 4.7.2, Forward+, Vulkan, RTX 3070 Ti.
Escena principal y comando: cualquiera; tecla a la izquierda del 1 o menú de Esc, Interfaz.
Implementado y validado: abrir, cerrar, achicar, arrastrar, recordar el lugar; partida y creador revisados en capturas.
Implementado sin validar: falta que el usuario la use y la apruebe; la tecla física en su teclado.
Pruebas ejecutadas y resultado: bmis_hud 90, lab_movement 48, blast_effects 36, gunner_view + day_cycle 153, map_editor 59, boot, lab_orders y sound_lab; sin fallos. No se corrió la suite completa.
Evidencia (comando, escena, versión, semilla/configuración y log): logs/jug327/ (ver.gd, partida.png, explosiones.png, compacta.png, creador.png).
Limitaciones conocidas: «Dibujar» no cuenta las imágenes chicas del artillero (conductor y mapa).
Decisiones nuevas: D641.
Próximo incremento concreto: batalla en mapas grandes, si el usuario lo aprueba.
Punto de reanudación y archivos relevantes: game/ui/perf/.
```

## Avance histórico — humo de las explosiones sin cámara lenta (JUG-326), D640, 29/12/2026

```text
Hito y tarjeta activos: rendimiento, JUG-326 (pedido del usuario: «seguí con el humo»).
Última entrega comprobada: tras 33 explosiones seguidas el humo va a 0,97 de su velocidad (antes 0,36).
Versión / renderer / backend: Godot 4.7.2, Forward+, Vulkan, RTX 3070 Ti.
Escena principal y comando: content/maps/play/map_play.tscn; laboratorio de explosiones.
Implementado y validado: cálculo y dibujo del humo más baratos, tope de pasos por tiempo, primero las nubes nuevas, paso largo en las quietas, vida según la carga con desvanecido.
Implementado sin validar: falta que el usuario lo vea en movimiento y lo apruebe.
Pruebas ejecutadas y resultado: blast_effects 36, vehicle_hull_smoke 55, vehicle_effects + vehicle_explosion 71, day_cycle + explosions 50, vehicles 233, craters + tree_craters 19, cellar_damage + ground_marks 22; sin fallos. No se corrió la suite completa.
Evidencia (comando, escena, versión, semilla/configuración y log): logs/jug326/ (exp3.log, c3.log, h.log, fotos/); la base, logs/jug325/explosiones.log.
Limitaciones conocidas: con humo tapando toda la pantalla el dibujo sigue costando unos 9 ms. Las nubes, al ir a su velocidad, se disipan antes que cuando iban frenadas.
Decisiones nuevas: D640.
Próximo incremento concreto: batalla en mapas grandes, si el usuario lo aprueba.
Punto de reanudación y archivos relevantes: docs/tareas/JUG-326.md; game/effects/smoke_volumes.gd, smoke_fluid.gd, smoke_fluid.glsl, smoke_volume.gdshader.
```

## Avance histórico — caminos fluidos en mapas grandes y cráteres sin tirón (JUG-325), D639, 29/12/2026

```text
Hito y tarjeta activos: rendimiento, JUG-325 (pedido del usuario tras la investigación de tres agentes, logs/perf_29dic/).
Última entrega comprobada: suites de caminos, cráteres, creador, obra de tierra, trincheras, explosiones, vegetación, HUD y cámara.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador, mapa de 1024 m, herramienta Caminos. tools/bench_editor_roads.gd -- 1024 [carpeta].
Implementado y validado: vista previa y arrastre de caminos en otro hilo; obra de tierra por casillas; rayo del ratón recortado; pasto alto de los cráteres en otro hilo.
Implementado sin validar: aprobación del usuario; el pasto viejo que queda unas décimas sobre un cráter no se miró en capturas.
Pruebas ejecutadas y resultado: ver la tarjeta; sin fallos. No se corrió la suite completa.
Evidencia: logs/jug325/. Trazar en 1024 m: de 67-89 a 3-4 ms por cuadro; terminar, de 2281 a 806 ms. Explosiones en «arboles»: peor cuadro por tanda de 237-309 a 54-91 ms.
Limitaciones conocidas: terminar, soltar o cambiar el ancho de un camino de 1,3 km todavía frena 0,7-0,8 s. El humo sigue en cámara lenta con diez nubes (falta decidir). Las trincheras del creador se trazan como antes.
Decisiones nuevas: D639.
Próximo incremento concreto: humo más liviano y repartido, y los arreglos baratos de batalla (turnos, puertas, rótulo), si el usuario los aprueba.
Punto de reanudación y archivos relevantes: game/maps/latest_job.gd, road_network.gd, earthwork.gd, map_terrain.gd, map_grass.gd, content/maps/editor/map_editor.gd.
```

## Avance histórico — mirar como una persona y alejar más (JUG-324), D638, 29/12/2026

```text
Hito y tarjeta activos: cámara, JUG-324 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: 9 suites de cámara, HUD, artillero, vehículos, creador, escuadrones, sonido, apoyos y dibujo de soldados.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: una partida; rueda apretada hacia arriba, y rueda para alejar. tools/capture_camera_tilt.gd -- <carpeta>.
Implementado y validado: vista horizontal a 1,70 m del suelo, hasta 15° hacia arriba; alejamiento hasta 250 m con sombras.
Implementado sin validar: el puntero escondido con un ratón real (JUG-323); la vista la aprobó el usuario.
Pruebas ejecutadas y resultado: lab_movement, bmis_hud, gunner_view, vehicles, map_editor, squads, sound, support_calls y merged_body, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug324/. Placa: 4,1 ms normal, 5,7 horizontal de cerca, 2,3 a 250 m.
Limitaciones conocidas: alrededor del mapa se ve un fondo marrón; la cámara no esquiva casas ni árboles; sin medir en mapas grandes.
Decisiones nuevas: D638.
Próximo incremento concreto: campo y horizonte alrededor del mapa, si el usuario lo quiere; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/ui/tactical_camera.gd, game/ui/minimap.gd, game/ui/selection_controller.gd.
```

## Avance histórico — mover la vista con la rueda apretada (JUG-323), D637, 29/12/2026

```text
Hito y tarjeta activos: cámara, JUG-323 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: 7 suites de cámara, HUD, artillero, vehículos, creador, escuadrones y sonido.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: una partida; rueda apretada y arrastrar. tools/capture_camera_tilt.gd -- <carpeta>.
Implementado y validado: giro e inclinación de 22° a 88°, vista normal con dos toques, cámara siempre sobre el terreno.
Implementado sin validar: el puntero escondido con un ratón real; aprobación del usuario.
Pruebas ejecutadas y resultado: lab_movement, bmis_hud, gunner_view, vehicles, map_editor, squads y sound, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug323/. Mirar de frente cuesta entre 1 y 2 ms más por cuadro.
Limitaciones conocidas: más allá del borde del mapa se ve un fondo marrón; la cámara no esquiva casas ni árboles; sin medir en mapas grandes.
Decisiones nuevas: D637.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/ui/tactical_camera.gd.
```

## Avance histórico — HUD que tapa menos (JUG-322), D636, 29/12/2026

```text
Hito y tarjeta activos: HUD, JUG-322 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: 9 suites del HUD, órdenes, artillero, cámara y escuadrones.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: una partida; Esc → Interfaz → «Tamaño del HUD». tools/capture_bmis_hud.gd -- <carpeta> [prefijo] [0–100].
Implementado y validado: sin franja de metal; estado de la unidad y matriz solo con algo elegido; tamaño del 75 al 100 % con una barra de 0 a 100.
Implementado sin validar: nada; el usuario la aprobó.
Pruebas ejecutadas y resultado: bmis_hud, bmis_orders, support_calls, gunner_view, vehicle_medevac, squads, lab_movement, day_cycle y entry_support, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug322/ (capturas a 0, 40 y 100).
Limitaciones conocidas: la vista del artillero no cambia de tamaño; el panel de pruebas tampoco.
Decisiones nuevas: D636.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/ui/bmis/bmis_hud.gd, hud_settings.gd, game_menu.gd.
```

## Avance histórico — refugio precario y tierra de las trincheras (JUG-321), D635, 28/12/2026

```text
Hito y tarjeta activos: trincheras, JUG-321 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: 15 suites de trincheras, refugios, terreno, caminos, creador, bodegas, entrada a edificios y HUD.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: una partida, T sobre una trinchera hecha. tools/capture_shelters.gd -- <carpeta> todo precario y tools/bench_trenches.gd -- refugios precario.
Implementado y validado: refugio precario para 4, casi a ras del suelo; misma tierra en los dos tipos de trinchera, transición difusa y despareja, montones oscuros.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: trench_shelters, trench_styles, trenches, trench_digging, earthworks, roads, craters, mud, map_editor, bmis_hud, cellar_pit, gather, cellar_damage, cellar_entrance y building_entry, sin fallos al final (en el camino salieron tres errores viejos, la cortina, los soldados enterrados y los que no llegaban a entrar, ya corregidos: ver la tarjeta). Suite nueva: `shelter_entry`. No se corrió la suite completa.
Evidencia: logs/jug319/j321d/ y logs/jug320/p4/. Cuesta lo mismo que el otro refugio (placa 3,03 ms de lejos y 3,69 de cerca).
Limitaciones conocidas: los soldados no se refugian solos; sin troneras.
Decisiones nuevas: D635.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/world/shelter_kind.gd, trench_dugout.gd, trench_shelter.gd, game/maps/trench_shape.gd (_sunk), trench_earth.gdshader.
```

## Avance histórico — refugios y refuerzo de trincheras (JUG-320), D634, 28/12/2026

```text
Hito y tarjeta activos: trincheras, JUG-320 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: 30 suites de trincheras, terreno, creador, órdenes, despeje, percepción, bodegas y vehículos, y la nueva trench_shelters.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: una partida, T sobre una trinchera hecha. tools/capture_shelters.gd y tools/bench_trenches.gd -- refugios.
Implementado y validado: refuerzo con tablas y troncos; refugio para 6 con cortina de tela con física, daño, derrumbe, reparación y guardado; creador.
Implementado sin validar: nada; el usuario aprobó el aspecto.
Pruebas ejecutadas y resultado: las de arriba, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug320/. Con 330 m reforzados y 10 refugios la placa pasa de 2,67 a 3,13 ms de lejos y no cambia de cerca.
Limitaciones conocidas: los soldados no se refugian solos; sin troneras; hacen falta 3,5 m rectos.
Decisiones nuevas: D634.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/maps/trench_shelters.gd, trench_revetment.gd, game/world/trench_shelter.gd, shelter_curtain.gd, game/ai/trench_digging.gd.
```

## Avance histórico — trincheras realistas y sin tirones (JUG-319), D633, 28/12/2026

```text
Hito y tarjeta activos: trincheras, JUG-319 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: 36 suites de trincheras, terreno, explosiones, coberturas, vehículos, bodegas y creador, y la nueva trench_styles.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: una partida, T para trazar y Tab para cambiar de tipo. tools/bench_trenches.gd [-- sin] y tools/capture_trench_styles.gd.
Implementado y validado: dos tipos de trinchera, terrones y soldados que caen adentro; peor cuadro con bombas de 129–160 a 15–34 ms.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: las de arriba, sin fallos (dos se repitieron solas, ver la tarjeta). No se corrió la suite completa.
Evidencia: logs/jug319/ (medir/ y v9/).
Limitaciones conocidas: 1,2 m de hondo; sin modelo de excavadora; terrones solo visuales.
Decisiones nuevas: D633.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/maps/trench_service.gd, trench_chunk.gd, trench_style.gd, trench_litter.gd, nav_tiles.gd.
```

## Avance histórico — explosiones sin tirones (JUG-318), D632, 28/12/2026

```text
Hito y tarjeta activos: pulido de explosiones, JUG-318 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: 50 suites de explosiones, heridas, coberturas, caminos, vehículos, estructuras e IA, y la nueva smooth_blasts.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier mapa, F7 y F1. tools/bench_hitches.gd -- salva [reparto|nodos|rescate], casa, pueblo, bodega o tow.
Implementado y validado: salva de 8 disparos de 155 sin cuadros de más de 60 ms (antes, 633); rescate de 300 a 8 ms.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: las de arriba, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug318/ (medidas y capturas).
Limitaciones conocidas: quedan cuadros de 25 a 60 ms en una salva larga.
Decisiones nuevas: D632.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/units/body_mesh_data.gd, game/ai/cover_footing.gd, break_response.gd, road_network.gd, vehicle_blast_damage.gd, vehicle_visible_surface.gd.
```

## Avance histórico — luz de las explosiones de noche (JUG-317), D631, 28/12/2026

```text
Hito y tarjeta activos: pulido de explosiones, JUG-317 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: suites day_cycle, gunner_view, blast_effects, explosions, craters, vehicle_effects, he_burst, vehicle_explosion, vehicles y vehicle_tow.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier mapa, O → «Noche», F7 y F1. tools/capture_day_cycle.gd -- <carpeta> luz|blanco <hora> <forma>, o costo.
Implementado y validado: humo alumbrado por el fuego en naranja y rojo, nunca blanco; luz que de noche llega más lejos y sin borde; halo sin disco.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: las de arriba (579 comprobaciones), sin fallos. No se corrió la suite completa.
Evidencia: logs/jug317/. Costo con 4 disparos de 155 a 1080p: la placa pasa de unos 5,0 a 5,2 ms; los tirones, iguales con y sin la luz nueva (4 pares con el orden alternado).
Limitaciones conocidas: los HE de 25 y 30 mm y los vehículos que se queman no alumbran el humo de esta forma; detonate() sigue dando tirones con varios 155.
Decisiones nuevas: D631.
Próximo incremento concreto: correcciones del usuario; repartir el costo de detonate() si lo aprueba; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/effects/fire_glow.gd, smoke_fluid.glsl (MODE_LIGHT), smoke_volume.gdshader (ember_*), game/combat/explosion_effect.gd (_glow, night_reach).
```

---

Los avances anteriores (JUG-316 y más viejos) están en [historial/ESTADO.md](historial/ESTADO.md). Buscar ahí con Grep por tarjeta o decisión; no leerlo entero.

## Avance histórico — la hora del día (JUG-316), D630, 28/12/2026

```text
Hito y tarjeta activos: pulido de explosiones, JUG-316 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: suites day_cycle (32), gunner_view, bmis_hud, vehicle_effects, he_burst, vehicle_explosion, blast_effects, explosions, craters, boot, lab_movement y vehicles.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier mapa o el laboratorio de vehículos; O, o mantener «,» y «.». tools/capture_day_cycle.gd -- <carpeta> horas|bajo|art|humo|mira|panel|medida.
Implementado y validado: hora de 0 a 24 con sol, luna, estrellas, humo y cámaras del artillero que la siguen; panel, teclas y velocidad del tiempo.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: las de arriba, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug316/. Costo a 1080p: 4,2 ms por cuadro con la hora quieta y 4,5 moviéndola; peor cuadro, 11,3 ms.
Limitaciones conocidas: los soldados ven igual de noche; el mapa no guarda su hora; el creador y el laboratorio de sonido siguen de día.
Decisiones nuevas: D630.
Próximo incremento concreto: luz y reflejo de las explosiones de noche (lista en docs/tareas/JUG-316.md).
Punto de reanudación y archivos relevantes: game/world/day_cycle.gd (KEYS, eye, level), game/ui/day_panel.gd, game/combat/explosion_effect.gd (flash, fire_light), smoke_volume.gdshader (day_ambient).
```

## Avance histórico — hongo de fuego y nocturna que se cierra (JUG-315), D629, 28/12/2026

```text
Hito y tarjeta activos: pulido de explosiones y de la vista del artillero, JUG-315 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: suites vehicle_effects, he_burst, vehicle_hull_smoke, explosions, craters, vehicle_explosion, vehicle_tow, indirect_fire, gunner_view, blast_effects y vehicles.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones; un vehículo, V y N hasta NOCHE. tools/capture_explosion_styles.gd y tools/capture_night_vision.gd.
Implementado y validado: hongo de fuego con humo negro, destello nocturno que oscurece alrededor, fósforo blanco brillante en la nocturna.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: las de arriba. No se corrió la suite completa.
Evidencia: logs/jug315/.
Limitaciones conocidas: una salva de 155 cerca de soldados y vehículos da cuadros de 50 a 110 ms, con o sin hongo (detonate(): 20 a 65 ms; reparto en docs/tareas/JUG-315.md).
Decisiones nuevas: D629.
Próximo incremento concreto: correcciones del usuario; repartir el costo de detonate() si lo aprueba; después, el bloque de paneles de 5 pisos, por fuera.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd (_add_fire_mushroom), smoke_volume.gdshader (fire_broken), game/ui/gunner/night_vision.gd.
```

## Avance histórico — cámara nocturna del artillero (JUG-314), D628, 28/12/2026

```text
Hito y tarjeta activos: pulido de la vista del artillero, JUG-314 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: suites gunner_view, he_burst, vehicle_effects, vehicle_explosion, bmis_hud, explosions, craters, vehicle_tow y vehicles.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: un vehículo, V y N hasta NOCHE. tools/capture_night_vision.gd -- <carpeta> he|titila|chapa|art|rafaga|fuego|estalla|propio|medida.
Implementado y validado: escena oscura con lo que arde brillante, encandilamiento, reflejo, ganancia, chispas que titilan con disco, halo de los fuegos.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-314.md. No se corrió la suite completa.
Evidencia: logs/jug314/.
Limitaciones conocidas: en una ráfaga de 600 por minuto a 4x el brillo tapa el blanco; el fósforo blanco no recibe el aumento de brillo.
Decisiones nuevas: D628.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/ui/gunner/night_vision.gd, gunner_screen.gdshader (mode 2), game/effects/he_sparks.gdshader y streak.gdshader (night_spark, twinkle).
```

## Avance histórico — artillería como flash y chispas de los HE (JUG-313), D627, 28/12/2026

```text
Hito y tarjeta activos: pulido de explosiones, JUG-313 (pedido del usuario; en paralelo sigue la mejora de edificios, doc 26).
Última entrega comprobada: suite he_burst y suites de vehículos, explosiones, artillería, cráteres y destrucción.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: campo de pruebas de explosiones o laboratorio de vehículos. tools/capture_he_burst.gd -- <carpeta> sitios|formas|rafaga; tools/capture_explosion_styles.gd -- <carpeta> s=0,7,3.
Implementado y validado: fogonazo corto de artillería; estallido HE de 25 y 30 mm con 420 chispas y forma según la superficie; reconocimiento de superficie con tiros reales.
Implementado sin validar: aprobación del usuario; aspecto en mortero, granada, estallido en el aire y madera (sin captura propia).
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-313.md. No se corrió la suite completa.
Evidencia: logs/jug313/.
Limitaciones conocidas: el sonido de bala en una casa todavía intacta puede salir como tierra (ImpactSurface); no se tocó.
Decisiones nuevas: D627.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/effects/he_burst_fx.gd (LOOKS), he_sparks.gdshader, burst_flash.gdshader, game/combat/explosion_effect.gd (FLASH_*), game/effects/smoke_fluid.gd (FIRE_JET_SECONDS, BLAST_FIRE_*).
```

## Avance histórico — escombros con peso y apoyo (JUG-312), D626, 28/12/2026

```text
Hito y tarjeta activos: mejora de los edificios (doc 26), JUG-312.
Última entrega comprobada: suites de destrucción, bodegas, edificios, despeje, escaleras, defensa, creador, vehículos y vegetación.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: mapa con casas y «Bodega (pogreb)», artillería (F1). tools/capture_cellar_damage.gd -- <carpeta> <semilla> pozo; tools/capture_house_damage.gd -- <carpeta> <semilla> <plantas>; tools/measure_floating.gd -- <cellar|house> <semilla>.
Implementado y validado: tierra de los costados que sigue al cráter, escalera hueca por debajo, equilibrio y quiebre de escombros, peso sobre pisos, cabios que se vuelcan, choque real con vehículos.
Implementado sin validar: aprobación del usuario; soldados con la losa de la escalera cortada.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-312.md. No se corrió la suite completa.
Evidencia: logs/jug312/.
Limitaciones conocidas: las pilas grandes tardan unos segundos en quedar quietas.
Decisiones nuevas: D626.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/destruction/debris_physics.gd, support_check.gd (_tip_rafters), cellar_stair.gd, structure_service.gd (_update_debris, _check_rubble_support), game/world/cellar_earth.gd (_build_sides).
```

## Avance histórico — casas sin pedazos en el aire y escalera de la bodega (JUG-311), D625, 27/12/2026

```text
Hito y tarjeta activos: mejora de los edificios (doc 26), JUG-311.
Última entrega comprobada: suites de destrucción, bodegas, edificios, despeje, escaleras, defensa y creador.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: mapa con casas y «Bodega (pogreb)», artillería (F1). tools/capture_house_damage.gd -- <carpeta> <semilla> <plantas>; tools/capture_cellar_damage.gd -- <carpeta> <semilla> escalera; tools/measure_floating.gd -- <cellar|house> <semilla>.
Implementado y validado: apoyo celda a celda en casas y galpones (en otro hilo), marcos y puertas que caen, escalera de la bodega por peldaños, guardado de la escalera.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-311.md. No se corrió la suite completa.
Evidencia: logs/jug311/.
Limitaciones conocidas: puertas recostadas en vigas caídas; escombros grandes que tapan parte del pozo.
Decisiones nuevas: D625.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/destruction/support_check.gd, cellar_stair.gd, structure_service.gd (_step_support, _check_last_rubble), house_props.gd.
```

## Avance histórico — nada flota en las bodegas rotas (JUG-310), D624, 27/12/2026

```text
Hito y tarjeta activos: mejora de los edificios (doc 26), JUG-310.
Última entrega comprobada: test_cellar_floating (nueva), test_cellar_damage, test_cellar_entrance y suites de destrucción, terreno, edificios y escaleras.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: mapa con «Bodega (pogreb)» y artillería (F1). tools/measure_floating.gd -- <cellar|house> <semilla> [detalle]; tools/capture_cellar_damage.gd -- <carpeta> <semilla> dentro.
Implementado y validado: cascotes que bajan por la escalera, apoyo celda a celda, tierra que cae con el techo, cascotes ocultos con las plantas de arriba.
Implementado sin validar: aprobación del usuario; tirones con la placa libre.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-310.md. No se corrió la suite completa.
Evidencia: logs/jug310/antes/, logs/jug310/despues/, logs/jug310/cap/.
Limitaciones conocidas: la escalera no se rompe; en las casas quedan algunos pedazos de cielorraso y vigas sin apoyo.
Decisiones nuevas: D624.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/destruction/structure_graph.gd (_support_reach), cellar_vault.gd, fragment_field.gd, structure_service.gd (set_cutaways), game/world/cellar_earth.gd, tests/float_probe.gd.
```

## Avance histórico — bodegas jugables y destructibles (JUG-309), D623, 27/12/2026

```text
Hito y tarjeta activos: mejora de los edificios (doc 26), JUG-309.
Última entrega comprobada: test_cellar_damage (nueva), test_cellar_entrance y suites de destrucción, edificios, despeje, escaleras y creador.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: mapa con «Bodega (pogreb)» y artillería (F1). tools/capture_cellar_damage.gd -- <carpeta> <semilla> [entrada]; tools/bench_hitches.gd -- bodega.
Implementado y validado: orden de entrar desde afuera, entrada destructible, cráter de una hondura, techo de 8 impactos, derrumbe con pozo transitable, paredes de la bóveda, guardado.
Implementado sin validar: aprobación del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-309.md. No se corrió la suite completa.
Evidencia: logs/jug309/cap/, logs/jug309/bench_bodega.txt.
Limitaciones conocidas: la escalera de la bodega no se rompe; la bodega derrumbada deja de ser un edificio.
Decisiones nuevas: D623.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/world/cellar_earth.gd, game/destruction/cellar_vault.gd, cellar_structure.gd, structure_service.gd, game/maps/crater_service.gd, game/world/building.gd (order_point).
```

## Avance histórico — entradas de las bodegas (JUG-308), D622, 27/12/2026

```text
Hito y tarjeta activos: mejora de los edificios (doc 26), JUG-308.
Última entrega comprobada: test_cellar_entrance (nueva) y suites de edificios, despeje, escaleras y creador.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador, objeto «Bodega (pogreb)». tools/capture_cellars.gd -- <carpeta> <semillas>; tools/capture_cellar_editor.gd -- <carpeta>.
Implementado y validado: dos tipos de entrada, montículo con el suelo del mapa, ladera, paso de los soldados hasta la bóveda.
Implementado sin validar: aprobación del aspecto por el usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-308.md. No se corrió la suite completa.
Evidencia: logs/jug308/antes-y-despues.png, logs/jug308/final/, logs/jug308/creador3/.
Limitaciones conocidas: la bodega no se rompe con explosiones; los mapas guardados conservan la altura vieja en laderas.
Decisiones nuevas: D622.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/world/cellar_spec.gd, cellar_entrance.gd, cellar_generator.gd, game/maps/terrain_skin.gd, map_object_builder.gd, game/ai/room_clearing.gd (_standable).
```

## Avance histórico — cascotes del tamaño y el color de la pared (JUG-307), D621, 27/12/2026

```text
Hito y tarjeta activos: mejora de los edificios (doc 26), JUG-307, tras las casas rurales (JUG-306).
Última entrega comprobada: test_debris_look y suites de destrucción, edificios, trincheras y creador.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier mapa con casas y artillería (F1). tools/capture_house_rubble.gd -- <carpeta>.
Implementado y validado: ladrillos, tablas, adobe y pedazos de tejado según la pared; trozos grandes con hiladas; guardado con el mapa.
Implementado sin validar: aprobación del aspecto por el usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-307.md. No se corrió la suite completa.
Evidencia: logs/jug307/antes-y-despues.png, logs/jug307/p3/.
Limitaciones conocidas: el borde del agujero en la pared sigue en escalones de 25 cm; vallas y cajones no cambian.
Decisiones nuevas: D621.
Próximo incremento concreto: correcciones del usuario; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/destruction/debris_look.gd, debris.gdshader, fragment_field.gd, rubble_field.gd, structure_service.gd.
```

## Avance histórico — casas rurales con texturas y carpintería modelada (JUG-306), D618–D620, 27/12/2026

```text
Hito y tarjeta activos: mejora de los edificios (doc 26), primer paso: casas rurales, JUG-306.
Última entrega comprobada: test_house_models (15) y suites de edificios.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier mapa con casas, o el creador. tools/capture_house_models.gd -- <carpeta> [vista …].
Implementado y validado: diez superficies propias, veinte piezas modeladas, tejados con vuelo; se ocultan por planta y caen al romperse la casa.
Implementado sin validar: aprobación del aspecto por el usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-306.md. No se corrió la suite completa.
Evidencia: logs/jug306/final/ (después), logs/jug306/antes/ (antes), logs/jug306/pueblo/, logs/jug306/draw/ (medidas).
Limitaciones conocidas: unos 10 cuadros lentos más al bombardear casas; cuadro suelto de 417 ms en guiones de física, 1 de 13 corridas, sin causa conocida (ya visto en JUG-304).
Decisiones nuevas: D618–D620.
Próximo incremento concreto: correcciones del usuario sobre las casas; después, el bloque de paneles de 5 pisos y 2 secciones, por fuera.
Punto de reanudación y archivos relevantes: game/world/house_surfaces.gd, house_surface.gdshader, house_kit.gd, house_trims.gd, tools/build_house_kit.py, tools/build_house_surfaces.py.
```

## Avance histórico — edificios de Europa del Este: investigación y plan, D617, 27/12/2026

```text
Hito y tarjeta activos: mejora de los edificios. Investigación y plan en docs/26-edificios-de-europa-del-este.md.
Última entrega comprobada: solo documentos; sin cambios en el juego.
Implementado y validado: nada de esta etapa.
Pruebas ejecutadas y resultado: ninguna prueba del juego. Se dibujaron en Blender los 13 ejemplos del usuario.
Evidencia: logs/jug306/antes/ (cuatro capturas de las casas de hoy).
Limitaciones conocidas: siete de los ejemplos no traen licencia; faltan planos con medidas de escaleras y de las series de 9 pisos.
Decisiones nuevas: D617.
Próximo incremento concreto: respuestas del usuario a las cuatro preguntas del doc 26. No integrar los ejemplos ni empezar el modelado antes.
Punto de reanudación y archivos relevantes: docs/26-edificios-de-europa-del-este.md, docs/19-casas-y-pueblos-ucranianos.md, game/world/house_builder.gd, tools/build_house_surfaces.py (texturas propias, borrador sin probar ni aprobar).
```

## Avance histórico — artillería sobre casas sin tirones, nombres únicos e investigación de XCOM (JUG-304, JUG-305), D594–D596, 27/12/2026

```text
Hito y tarjeta activos: rendimiento de la destrucción (JUG-304) y nombres (JUG-305). Plan del sistema de rangos (doc 24; investigación en 22 y 23) y del mapa de Ucrania con misiones (doc 25), sin implementar.
Última entrega comprobada: test_structures (24), test_identity, test_bmis_hud y regresiones.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: jugar cualquier mapa con casas. tools/bench_hitches.gd -- casa | pueblo.
Implementado y validado: rotura de casas repartida en pasos, efectos con presupuesto, nombres sin repetir, ficha con solo el nombre del líder.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-304.md y JUG-305.md. No se corrió la suite completa.
Evidencia: logs/jug304/.
Limitaciones conocidas: quedan cuadros de 25 a 40 ms con impactos directos; un cuadro suelto de 378 ms sin causa conocida, visto una vez.
Decisiones nuevas: D594–D616.
Próximo incremento concreto: pedir al usuario la aprobación de los planes, ya sin preguntas abiertas: docs/24-rangos-veterania-y-fuerzas-especiales.md (versión 4) y docs/25-mapa-de-ucrania-y-misiones.md (versión 3). No implementar hasta que lo apruebe; el primer paso sería dibujar Ucrania (necesita permiso para descargar datos).
Punto de reanudación y archivos relevantes: game/destruction/structure_service.gd, destructible_structure.gd, game/world/solid_field.gd (effort), game/units/identity/, docs/22-investigacion-xcom.md, docs/23-investigacion-mods-y-otros-juegos.md, docs/24-rangos-veterania-y-fuerzas-especiales.md, docs/25-mapa-de-ucrania-y-misiones.md.
```

## Avance histórico — HUD completo: unidad en alambre, órdenes de infantería y comandante (JUG-301 a 303), D584–D593, 27/12/2026

```text
Hito y tarjeta activos: HUD nuevo, etapas 3, 4 y 5 (doc 21), JUG-301, JUG-302 y JUG-303.
Última entrega comprobada: test_identity (16), test_bmis_orders (37), test_support_calls (19), test_bmis_hud (64) y regresiones.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: jugar cualquier mapa. tools/capture_unit_panel.gd y tools/capture_hud_orders.gd -- <carpeta> [prefijo].
Implementado y validado: vehículo en alambre por daño, nombre y jerarquía, doce teclas de infantería con sus páginas, artillería, morteros y cortina de humo.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-303.md. No se corrió la suite completa.
Evidencia: logs/jug301/ (capturas).
Limitaciones conocidas: jerarquía fija hasta el sistema de veteranía; drones sin hacer; el laboratorio de vehículos conserva su HUD.
Decisiones nuevas: D584–D593.
Próximo incremento concreto: correcciones del usuario; después, llevar el HUD al laboratorio de vehículos y seguir con los vehículos rojos.
Punto de reanudación y archivos relevantes: game/ui/bmis/, game/ui/target_picker.gd, game/ui/infantry_orders.gd, game/combat/support_call_service.gd, game/units/identity/.
```

## Avance histórico — municiones del Bradley e imagen de la mira (JUG-300), D581–D583, 27/12/2026

```text
Hito y tarjeta activos: HUD nuevo, etapa 2 (correcciones del usuario), JUG-300.
Última entrega comprobada: test_gunner_view, test_bmis_hud y regresiones de vehículos y sonido.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: jugar cualquier mapa, elegir el Bradley y apretar V. tools/capture_gunner_view.gd -- <carpeta> <prefijo>.
Implementado y validado: HE, AP, SABOT y COAX; fallas de imagen al tirar, vibración, inercia al girar, térmica con más contraste.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-300.md. No se corrió la suite completa.
Evidencia: logs/jug300/ (capturas y medida.txt).
Limitaciones conocidas: la munición no se repone; cambiarla es inmediato.
Decisiones nuevas: D581–D583.
Próximo incremento concreto: etapa 3, estado de la unidad con el modelo en alambre coloreado por daño.
Punto de reanudación y archivos relevantes: game/ui/gunner/sight_effects.gd, game/ui/gunner/gunner_screen.gdshader, content/definitions/vehicles/m242_25mm*.tres.
```

## Avance histórico — vista del artillero (JUG-299), D579–D580, 27/12/2026

```text
Hito y tarjeta activos: HUD nuevo, etapa 2 (pedido del usuario, doc 21), JUG-299.
Última entrega comprobada: test_gunner_view (69), test_bmis_hud (63) y regresiones de vehículos, escuadras y laboratorio.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: jugar cualquier mapa, elegir un vehículo y apretar V. tools/capture_gunner_view.gd -- <carpeta> <prefijo>.
Implementado y validado: monitor a pantalla completa, térmica, noche y día, manejo, puntería, armas, cámara del conductor.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-299.md. vehicle_damage falla a veces en su medida de tiempo (2 de 4). No se corrió la suite completa.
Evidencia: logs/jug299/ (capturas y medida.txt).
Limitaciones conocidas: sin drones; Bradley sin perforante ni coaxial; el laboratorio de vehículos conserva su HUD.
Decisiones nuevas: D579–D580.
Próximo incremento concreto: etapa 3, estado de la unidad con el modelo en alambre coloreado por daño.
Punto de reanudación y archivos relevantes: game/ui/gunner/, game/units/vehicles/vehicle_manual_control.gd.
```

## Avance histórico — órdenes del vehículo en la matriz y evacuación médica (JUG-298), D576–D578, 27/12/2026

```text
Hito y tarjeta activos: HUD nuevo (pedido del usuario, doc 21), JUG-298.
Última entrega comprobada: test_vehicle_medevac (30), test_bmis_hud (63) y regresiones de vehículos, heridos, escuadras y laboratorio.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: jugar cualquier mapa y elegir el Bradley. tools/capture_bmis_hud.gd -- <carpeta>.
Implementado y validado: página de vehículos en la matriz, iconos en color, evacuación médica del Bradley (X).
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-298.md. No se corrió la suite completa.
Evidencia: logs/jug298/ (capturas y registros).
Limitaciones conocidas: sin hospital ni reposición del botiquín del vehículo; el laboratorio de vehículos conserva su HUD.
Decisiones nuevas: D576–D578.
Próximo incremento concreto: etapa 2, vista del artillero (V hoy es humo de motor: moverla).
Punto de reanudación y archivos relevantes: game/ui/bmis/vehicle_actions.gd, game/units/vehicles/vehicle_medevac.gd, game/ai/casualty_care.gd.
```

## Avance histórico — HUD BMIS, etapa 1 (JUG-297), D571–D575, 27/12/2026

```text
Hito y tarjeta activos: HUD nuevo y modo artillero (pedido del usuario, doc 21), JUG-297.
Última entrega comprobada: test_bmis_hud (47 comprobaciones) y regresiones de laboratorio, escuadras, terreno, casas, vehículos y creador.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: jugar cualquier mapa. tools/capture_bmis_hud.gd -- <carpeta>.
Implementado y validado: consola con monitor (mapa), estado de la unidad y matriz; barra de arriba; menú de Esc; letra cambiable; panel PRUEBAS.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-297.md, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug297/ (capturas, t_*.txt, medida.txt).
Limitaciones conocidas: 9 de 12 teclas de la matriz apagadas hasta la etapa 4; ARTILLERO, DRONE, POV, MODO y FILTRO apagadas; el laboratorio de vehículos conserva su HUD.
Decisiones nuevas: D571–D575.
Próximo incremento concreto: etapa 2, vista del artillero (V hoy es humo de motor: moverla).
Punto de reanudación y archivos relevantes: docs/21-hud-bmis.md, game/ui/bmis/, content/maps/play/map_lab.gd.
```

## Avance histórico — BMP-2M del bando rojo (JUG-295 y 296), D564–D570, 27/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-295.
Última entrega comprobada: test_vehicle_bmp (71 comprobaciones) y regresiones de vehículos, sonido, arranque, creador y escuadras.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (panel I, «+ BMP-2M») o un mapa con salida del Bando B. tools/capture_bmp2m.gd -- <carpeta> [--missile|--wreck].
Implementado y validado: oruga, torreta, 2A42 con dos municiones y cadencias, PKT, lanzagranadas en parábola, Kornet, dos puertas traseras con siete infantes, blindaje y faldones.
Implementado sin validar: prueba a mano del usuario; sonidos provisionales.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-295.md, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug295/t_*.txt, logs/jug295/capturas/.
Limitaciones conocidas: los vehículos enemigos no pelean solos; varios valores sin fuente firme.
Decisiones nuevas: D564–D570.
Próximo incremento concreto: siguiente vehículo rojo (T-72B3) o IA de vehículos.
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_gun.gd, vehicle_side_doors.gd, vehicle_missile_launcher.gd, tools/make_bmp2m_rig.py.
```

## Avance histórico — ruedas rotas al explotar el vehículo (JUG-294), D563, 27/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-294.
Última entrega comprobada: test_vehicle_wheel_wreck (42 comprobaciones) y regresiones de vehículos, daño, efectos, sonido y arranque.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos, panel I, «Explotar vehículo». tools/capture_wheel_wreck.gd -- <carpeta> btr|bradley.
Implementado y validado: ruedas arrancadas, partidas, dobladas y reventadas en BTR-82A y Bradley; la torreta baja con el casco.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-294.md. No se corrió la suite completa.
Evidencia: logs/jug294/*.log, logs/jug294/capturas/.
Limitaciones conocidas: las piezas sueltas no hieren ni frenan; un vehículo quemado sin explosión conserva sus ruedas.
Decisiones nuevas: D563.
Próximo incremento concreto: siguiente vehículo rojo (BMP-2 o BMP-1AM).
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_wheel_wreck.gd, tire_meshes.gd, tire_debris.gd.
```

## Avance histórico — vainas y neumáticos del BTR (JUG-293), D561–D562, 27/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-293.
Última entrega comprobada: test_vehicle_tires (53 comprobaciones), test_vehicle_btr (77) y regresiones de vehículos, sonido, arranque y terreno.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos, panel I, fila «Ruedas» (Pinchar, Desinflar, Reventar, Sin goma, Arrancar). tools/capture_btr_tires.gd -- <carpeta>.
Implementado y validado: vainas lejos; neumáticos por etapas con su física, dibujo, piezas sueltas, panel y cambio de a una.
Implementado sin validar: prueba a mano del usuario; sonidos provisionales.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-293.md. No se corrió la suite completa.
Evidencia: logs/jug293/*.log, logs/jug293/capturas/.
Limitaciones conocidas: valores de juego no medidos; las piezas sueltas no frenan vehículos ni dan cobertura.
Decisiones nuevas: D561–D562.
Próximo incremento concreto: siguiente vehículo rojo (BMP-2 o BMP-1AM).
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_tires.gd, tire_visuals.gd, tire_meshes.gd, tire_debris.gd.
```

## Avance histórico — BTR-82A con modelo vendible (JUG-292), D558–D560, 27/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-292.
Última entrega comprobada: test_vehicle_btr (77 comprobaciones) y regresiones de vehículos, sonido, arranque y terreno.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (panel I, «Nuevo BTR-82A») o un mapa con salida del Bando B. tools/capture_btr82a.gd y tools/capture_btr82a_game.gd -- <carpeta>.
Implementado y validado: modelo CC BY 4.0, puertas recortadas, cañón de 30 mm con explosiva y perforante, coaxial, y todo lo de JUG-291.
Implementado sin validar: prueba a mano del usuario; sonidos provisionales.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-292.md, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug292/*.log, logs/jug292/capturas/, logs/jug292/partida/.
Limitaciones conocidas: no flota; el BTR enemigo no actúa solo; el modelo trae «Z» pintadas (decidir antes de vender); btr-82.glb (CC BY-NC) no debe ir en la versión que se venda.
Decisiones nuevas: D558–D560.
Próximo incremento concreto: siguiente vehículo rojo (BMP-2 o BMP-1AM).
Punto de reanudación y archivos relevantes: tools/prepare_btr82a.py, tools/make_btr82a_rig.py, content/definitions/vehicles/btr_82a.tres, game/units/vehicles/vehicle_gun.gd.
```

## Avance histórico — BTR-82 del bando rojo (JUG-291), D553–D557, 26/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-291.
Última entrega comprobada: test_vehicle_btr (72 comprobaciones) y regresiones de vehículos, sonido, arranque y supresión.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (BTR a la izquierda del Bradley; panel I, «Nuevo BTR-82») o un mapa con salida del Bando B. tools/capture_btr82.gd y tools/capture_btr82_game.gd -- <carpeta>.
Implementado y validado: ruedas, dirección, conductor con maniobra, torreta, KPVT con cintas, PKT coaxial, puertas laterales, blindaje, neumáticos y huellas.
Implementado sin validar: prueba a mano del usuario; sonido de neumáticos (es provisional).
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-291.md. No se corrió la suite completa.
Evidencia: logs/jug291/capturas/, logs/jug291/medidas_test_vehicle_btr.txt.
Limitaciones conocidas: no flota; el BTR enemigo no actúa solo (no hay IA de vehículos); el modelo es CC BY-NC (sin venta).
Decisiones nuevas: D553–D557.
Próximo incremento concreto: siguiente vehículo rojo (BMP-2 o BMP-1AM).
Punto de reanudación y archivos relevantes: game/units/vehicles/wheeled_gear.gd, vehicle_side_doors.gd, vehicle_driver.gd, content/definitions/vehicles/btr_82.tres.
```

## Avance histórico — la torreta sigue al blanco del TOW (JUG-290), D552, 26/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-290.
Última entrega comprobada: test_vehicle_tow (TW-08) y suites de vehículos, daño y arranque.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tecla M y clic derecho sobre un vehículo, en la partida o el laboratorio.
Implementado y validado: seguimiento quieto y en marcha; el tiro espera si lo tapan o si el propio vehículo se mueve.
Implementado sin validar: prueba a mano del usuario; sin capturas.
Pruebas ejecutadas y resultado: logs/jug290/*.log. La medida de tiempo de vehicle_damage falla solo con otras pruebas en paralelo; sola pasa.
Evidencia: logs/jug290/vehicle_tow.log.
Limitaciones conocidas: una orden, un misil; solo sigue vehículos.
Decisiones nuevas: D552.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_missile_launcher.gd, vehicle_gunner.gd.
```

## Avance histórico — un TOW destruye el vehículo (JUG-289), D551, 26/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-289.
Última entrega comprobada: test_vehicle_tow (TW-07) y suites de daño, efectos, explosión y sonido de vehículos.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tecla M en la partida o el laboratorio. tools/capture_tow.gd -- <carpeta absoluta> final.
Implementado y validado: 75 % estalla enseguida; 25 % munición encendida y explosión 2,5 a 4,5 s después.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug289/*.log, sin fallos. No se corrió la suite completa.
Evidencia: logs/jug289/explota.png, municion.png.
Limitaciones conocidas: un roce rasante en el techo (3 %) no destruye.
Decisiones nuevas: D551.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_damage_model.gd (_kill), armor_penetration.gd.
```

## Avance histórico — sin tirones con el TOW y la artillería (JUG-288), D550, 26/12/2026

```text
Hito y tarjeta activos: rendimiento (pedido del usuario), JUG-288.
Última entrega comprobada: medidas antes/ahora y suites afectadas.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tools/bench_hitches.gd -- bosque|tow [nodos|detalle|fluido].
Implementado y validado: bombardeo entre árboles, peor cuadro 106,6 -> 33,7 ms; TOW 176,4 -> 30,4 ms; ninguno de más de 50 ms.
Implementado sin validar: prueba a mano del usuario; otras computadoras.
Pruebas ejecutadas y resultado: logs/jug288/*.log, sin fallos. No se corrió la suite completa.
Evidencia: docs/tareas/JUG-288.md, logs/jug288/comparacion_antes_ahora.png.
Limitaciones conocidas: quedan cuadros de ~30 ms en el momento de un impacto.
Decisiones nuevas: D550.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd, smoke_volumes.gd, ejecta_streaks.gd, game/destruction/field_props.gd, game/maps/crater_service.gd.
```

## Avance histórico — explosión propia del misil TOW (JUG-287), D549, 26/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-287.
Última entrega comprobada: test_vehicle_tow (TW-06) y suites de explosiones, árboles, daño y efectos de vehículos.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tecla M en la partida o el laboratorio. tools/capture_tow.gd -- <carpeta absoluta> [arbol].
Implementado y validado: fuego, chispas, humo oscuro, onda de polvo, inercia contra árboles, cable fino y gris a los 20 m.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug287/t_*.txt. No se corrió la suite completa.
Evidencia: logs/jug287/impacto.jpg, arbol.jpg.
Limitaciones conocidas: el cuadro del impacto contra un blindado tarda ~110 ms la primera vez y ~37 ms después.
Decisiones nuevas: D549.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/combat/missile_burst.gd, game/effects/missile_debris.gd, game/combat/missile_projectiles.gd.
```

## Avance histórico — misil TOW del Bradley (JUG-286), D548, 26/12/2026

```text
Hito y tarjeta activos: vehículos (pedido del usuario), JUG-286.
Última entrega comprobada: test_vehicle_tow y suites de vehículos, daño, movilidad, sonido y arranque.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: partida o laboratorio de vehículos, tecla M. tools/capture_tow.gd -- <carpeta absoluta>.
Implementado y validado: caja que se levanta, tiro, vuelo animado, daño, rebufo, recarga, botón y tecla, sonido conectado.
Implementado sin validar: prueba a mano del usuario; el sonido no se escuchó; tiros de más de 145 m.
Pruebas ejecutadas y resultado: logs/jug286/t_*.txt. No se corrió la suite completa.
Evidencia: logs/jug286/tow.jpg.
Limitaciones conocidas: ver docs/tareas/JUG-286.md.
Decisiones nuevas: D548.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_missile_launcher.gd, game/combat/missile_projectiles.gd, game/effects/missile_visual.gd.
```

## Avance histórico — pasto de briznas 3D y césped corto (JUG-285), D547, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-285.
Última entrega comprobada: test_vegetation (VG-02, VG-13) y suites de editor, trincheras, cráteres, huellas, barro, caminos.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tools/capture_grass.gd -- <carpeta absoluta> [casos].
Implementado y validado: briznas de geometría con niveles de detalle; césped corto en suelos de pasto; mismo tono en el suelo.
Implementado sin validar: prueba a mano del usuario; mapas de 1024 m.
Pruebas ejecutadas y resultado: logs/jug285/t_*.txt.
Evidencia: logs/jug285/.
Limitaciones conocidas: 2,5 a 4,5 ms de placa a 1080p; el césped corto termina a 75 m (después, solo el tono del suelo).
Decisiones nuevas: D547.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/maps/map_grass.gd, grass.gdshader, grass_tone.gdshaderinc, tools/make_grass_mesh.gd.
```

## Avance histórico — las hojas caen dentro de las trincheras (JUG-284), D546, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-284.
Última entrega comprobada: test_tree_craters (TC-04) y suites de trincheras, vegetación, cráteres, barro y blindados con árboles.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tools/capture_trench_leaves.gd -- <carpeta absoluta>.
Implementado y validado: hojas en el fondo y el borde de las trincheras; vuelven a caer si se cava o se abre un cráter debajo.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug284/t_*.txt.
Evidencia: logs/jug284/hojas.jpg.
Limitaciones conocidas: las hojas no se apoyan en techos ni objetos.
Decisiones nuevas: D546.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/effects/leaf_fall.gd, game/maps/trench_service.gd (exact_height).
```

## Avance histórico — más variantes de explosión (JUG-282 y 283), D544–D545, 26/12/2026

```text
Hito y tarjeta activos: explosiones (pedido del usuario), JUG-282.
Última entrega comprobada: test_blast_effects y suites de explosiones, cráteres, estructuras, caminos, vehículos y sonido.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones. tools/capture_explosion_styles.gd -- <carpeta absoluta> w=<id> libre=5 corto.
Implementado y validado: diez formas sin repetir, variación por explosión, 120 como el 152 de antes, 152 más grande.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug282/t_*.txt.
Evidencia: logs/jug282/nuevas.jpg, todo.jpg, tam.jpg.
Limitaciones conocidas: el 152 se ve más grande que el 155; las explosiones en el aire no tienen variantes de forma.
Decisiones nuevas: D544, D545 (sin «tubos» de humo rectos; logs/jug283).
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/combat/explosion_effect.gd, game/effects/smoke_fluid.gd (_add_blast_style).
```

## Avance histórico — la granada no mueve los árboles (JUG-281), D543, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-281.
Última entrega comprobada: test_vegetation (VG-12) y suites de árboles, explosiones y mapa.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tools/capture_grenade_tree.gd -- <carpeta absoluta> [155].
Implementado y validado: efecto de la onda en árboles según la carga.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug281/t_*.txt.
Evidencia: logs/jug281/m67.jpg, 155.jpg.
Limitaciones conocidas: las de JUG-280.
Decisiones nuevas: D543.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/maps/vegetation_blast.gd, vegetation_wind.gdshaderinc, game/destruction/tree_breaker.gd.
```

## Avance histórico — sonido de quiebre y blindados que voltean árboles chicos (JUG-280), D542, 26/12/2026

```text
Hito y tarjeta activos: vegetación y vehículos (pedido del usuario), JUG-280.
Última entrega comprobada: test_vehicle_trees (TP-01 a TP-06, partida real) y suites de vehículos, árboles, estructuras y sonido.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador de mapas, Probar. tools/capture_vehicle_trees.gd -- <carpeta absoluta>.
Implementado y validado: volteo, aplastado, rutas por árboles chicos, grandes que frenan, guardado, sonidos en el laboratorio.
Implementado sin validar: cómo suenan (revisados por espectro, no de oído); prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug280/fin_*.txt. test_vehicle_damage falló solo en su medida de tiempo corriendo junto a otras cuatro; sola pasa las 123 (fin_damage_sola.txt).
Evidencia: logs/jug280/all.jpg.
Limitaciones conocidas: navegación única para todos los vehículos; las balas no quiebran árboles; tirón de ~180 ms en el estallido de un 155.
Decisiones nuevas: D542.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_tree_pusher.gd, vehicle_navigation.gd, tree_breaker.gd, game/sound/tree_sounds.gd.
```

## Avance histórico — troncos que chocan entre sí y cráteres reales al pie (JUG-279), D541, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-279.
Última entrega comprobada: test_vegetation (VG-01 a VG-11), test_tree_craters (TC-01 a TC-03, partida real) y suites de barro, mapa, estructuras, trincheras, marcas, cráteres, movimiento de tierra, caminos, explosiones y sonido (1149 comprobaciones).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador de mapas. Medidor: tools/check_tree_support.gd -- <semilla>.
Implementado y validado: lo que cae choca con los troncos vecinos y no queda enganchado; cráteres al pie de árboles, con guardado y reapertura.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug279/t_a..t_d.log, sin fallos.
Evidencia: logs/jug279/final/onda.jpg.
Limitaciones conocidas: las de JUG-277 (solo quiebran las explosiones, sin sonido de quiebre, tirón de ~180 ms en el estallido).
Decisiones nuevas: D541.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/destruction/tree_breaker.gd, structure_service.gd, field_props.gd (forget).
```

## Avance histórico — nada queda flotando en los árboles quebrados (JUG-278), D540, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-278.
Última entrega comprobada: test_vegetation (VG-01 a VG-10), terreno, mapa, estructuras, trincheras, caminos y explosiones (330 comprobaciones).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador de mapas. Medidor: tools/check_tree_support.gd -- <semilla>.
Implementado y validado: sin ramas huérfanas ni colgando, lo caído no se apoya en cajas invisibles, árboles y escombros sobre cráteres bajan o caen.
Implementado sin validar: prueba a mano del usuario; el aviso del cráter en map_lab no tiene prueba automática propia.
Pruebas ejecutadas y resultado: logs/jug278/t_*.log, sin fallos.
Evidencia: logs/jug278/final/q.jpg, logs/jug278/v1/onda.jpg.
Limitaciones conocidas: una rama o tronco que cae atraviesa los troncos enteros vecinos; las de JUG-277.
Decisiones nuevas: D540.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: game/destruction/tree_breaker.gd, structure_service.gd (STANDING_TREE).
```

## Avance histórico — árboles procedurales con esqueleto que se quiebran (JUG-277), D539, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-277.
Última entrega comprobada: test_vegetation (VG-01 a VG-09) y suites de mapa, terreno, estructuras, trincheras, caminos y explosiones (327 comprobaciones).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti. Generador: Blender 5.2 (Python).
Escena principal y comando: creador de mapas, Objetos. tools/capture_vegetation.gd -- <carpeta> [modelos] [quiebre] [onda] [medir].
Implementado y validado: 24 árboles distintos en 5 clases, troncos nuevos, verdes por árbol, quiebre de ramas y troncos con física, tocón, guardado.
Implementado sin validar: prueba a mano del usuario; soldados aplastados por un tronco (usa el camino de los escombros, sin prueba propia).
Pruebas ejecutadas y resultado: logs/jug277/t_*.log, sin fallos.
Evidencia: logs/jug277/final/modelos.jpg, quiebre.jpg, all.jpg, onda.jpg; costo en la tarjeta.
Limitaciones conocidas: solo quiebran las explosiones (no vehículos que empujan ni balas); sin sonido de quiebre; las copas no frenan balas.
Decisiones nuevas: D539.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: tools/tree_grow.py, game/maps/tree_skeleton.gd, tree_models.gd, game/destruction/tree_breaker.gd.
```

## Avance histórico — árboles y pasto realistas que reaccionan a la onda (JUG-276), D538, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-276. Con esto queda hecho el punto 8 del terreno con memoria.
Última entrega comprobada: test_vegetation (VG-01 a VG-05) y suites de mapa, terreno, estructuras, trincheras, caminos y explosiones.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti. Horneado: Blender 5.2.
Escena principal y comando: creador de mapas, Objetos. tools/capture_vegetation.gd -- <carpeta> [onda] [medir].
Implementado y validado: ramitas reales en su lugar, césped nuevo, ráfagas de viento, onda en copas/ramas/pasto, hojas que caen, copas que quedan ralas (se guarda).
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug276/t_*.log.
Evidencia: logs/jug276/final/all.jpg y onda.jpg; costo en la tarjeta.
Limitaciones conocidas: sin arbustos (no hay modelos); la copa no frena balas ni oculta; las hojas del suelo duran dos minutos.
Decisiones nuevas: D538.
Próximo incremento concreto: creador de mapas C-13 (cultivos con surcos).
Punto de reanudación y archivos relevantes: tools/vegetation_bake.py, game/maps/vegetation_wind.gdshaderinc, vegetation_blast.gd, game/effects/leaf_fall.gd.
```

## Avance histórico — árboles y pasto con modelos reales (JUG-275), D537, 26/12/2026

```text
Hito y tarjeta activos: vegetación (pedido del usuario), JUG-275. Del terreno con memoria queda el punto 8.
Última entrega comprobada: test_vegetation y suites de mapa, estructuras, trincheras, caminos y explosiones (301 comprobaciones).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti. Horneado: Blender 5.2.2.
Escena principal y comando: creador de mapas, Objetos. tools/capture_vegetation.gd -- <carpeta> [medir].
Implementado y validado: cinco árboles, pasto nuevo (también en los caminos), viento, tres niveles de detalle.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug275/t_*.log, sin fallos.
Evidencia: logs/jug275/final/all.jpg; costo en la tarjeta.
Limitaciones conocidas: sin arbustos (no hay modelos); de muy cerca se notan las tarjetas; la copa no frena balas ni oculta.
Decisiones nuevas: D537.
Próximo incremento concreto: punto 8, vegetación que reacciona a la onda (JUG-276).
Punto de reanudación y archivos relevantes: tools/vegetation_bake.py, tools/build_vegetation.gd, game/maps/tree_models.gd.
```

## Avance histórico — barro mojado y sin patrón (JUG-274), D535, 26/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-274 = corrección del usuario sobre JUG-273 (queda el punto 8).
Última entrega comprobada: test_mud y suites de terreno, vehículos, trincheras y explosiones (770 comprobaciones).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7), barro en (-30, 4). tools/capture_mud.gd -- <carpeta> [vehiculo] [explosion].
Implementado y validado: barro del vehículo sin repetición; suelo, huellas, manchas y pedazos mojados.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: logs/jug274/t_*.log.
Evidencia: logs/jug274/final/v.jpg, v2.jpg, c.jpg.
Limitaciones conocidas: el barro del suelo está siempre mojado (no hay clima); solo dibujo.
Decisiones nuevas: D535.
Próximo incremento concreto: punto 8, pasto y arbustos que reaccionan a la onda (JUG-275).
Punto de reanudación y archivos relevantes: game/effects/vehicle_burnt.gdshader, game/maps/terrain_layers.gdshader (apply_wet), game/effects/mud_splat.gdshader.
```

## Avance histórico — barro: vehículo sucio, charcos y salpicaduras (JUG-273), D534, 25/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-273 = pedido del usuario sobre el barro (queda el punto 8).
Última entrega comprobada: test_mud (MU-01 a MU-04) y suites de terreno, vehículos, trincheras y explosiones.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7), barro en (-30, 4). tools/capture_mud.gd -- <carpeta> [vehiculo] [explosion].
Implementado y validado: barro en el vehículo, charcos en cráteres hondos, pedazos y manchas; charcos y manchas se guardan con el campo.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-273.md.
Evidencia: logs/jug273/t_*.log, final/v.jpg, e.jpg, c.jpg.
Limitaciones conocidas: solo dibujo; el barro del vehículo no se guarda; los soldados no se ensucian.
Decisiones nuevas: D534.
Próximo incremento concreto: punto 8, pasto y arbustos que reaccionan a la onda (JUG-274).
Punto de reanudación y archivos relevantes: game/units/vehicles/vehicle_mud.gd, game/maps/crater_puddles.gd, game/effects/mud_splats.gd, game/effects/vehicle_burnt.gdshader.
```

## Avance histórico — orugas en el barro con relieve (JUG-272), D533, 25/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-272 = ampliación de los puntos 1 y 5 (queda el 8).
Última entrega comprobada: ground_marks (GM-01 a GM-08) y suites de terreno, vehículos, trincheras y explosiones.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7), barro en (-30, 4). tools/capture_tracks.gd -- <carpeta> <etiqueta> barro [parado] [perf].
Implementado y validado: surco hondo con tacos y tierra levantada a los costados en barro, arado y tierra; se guarda con el campo.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-272.md.
Evidencia: logs/jug272/t_*.log, final/hoja.jpg, v2/hoja.jpg, v2_p.log.
Limitaciones conocidas: el borde levantado es solo dibujo; el barro no frena ni salpica.
Decisiones nuevas: D533.
Próximo incremento concreto: punto 8, pasto y arbustos que reaccionan a la onda (JUG-273).
Punto de reanudación y archivos relevantes: game/maps/rut_patches.gd, game/maps/terrain_layers.gdshader (track_height), game/units/vehicles/vehicle_track_marker.gd.
```

## Avance histórico — pisadas en barro (JUG-271), D531, 24/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-271 = punto 4 de 8 (queda el 8).
Última entrega comprobada: ground_marks 12/12; suites relacionadas (terreno, vehículos, trincheras, explosiones, marcha) 949 comprobaciones; la única falla fue la medida de tiempo del RPG con tres procesos a la vez, repetida sola (ver logs/jug271/t_rpg.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7), barro en (-30, 4). tools/capture_footprints.gd -- <carpeta> <etiqueta>.
Implementado y validado: pisadas de bota en barro, arado y tierra, guardadas con el campo; las borran orugas, cráteres y trincheras.
Implementado sin validar: prueba a mano del usuario; costo en la placa sin medir.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-271.md.
Evidencia: logs/jug271/t_*.log, cap/hoja.jpg.
Limitaciones conocidas: el tendido no deja marca; la IA no sigue rastros; a la sombra el borde se aclara igual.
Decisiones nuevas: D531 y D532 (repositorio en GitHub y limpieza de la carpeta).
Próximo incremento concreto: punto 8, pasto y arbustos que reaccionan a la onda (JUG-272).
Punto de reanudación y archivos relevantes: game/maps/footprints.gd, game/maps/footprint.gdshader, game/maps/map_grass.gd, game/maps/grass.gdshader.
```

## Avance histórico — senderos por uso (JUG-270), D530, 17/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-270 = punto 3 de 8 (hechos 7, 1, 2, 5, 6 y 3).
Última entrega comprobada: ground_marks 9/9; ground_marks, map_editor, craters, explosions, blast_effects, roads, trench*, vehicles 421/421.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7). tools/capture_tracks.gd -- <carpeta> <etiqueta> sendero.
Implementado y validado: los pasos de los soldados gastan el pasto y dejan senderos de tierra pelada que quedan y se guardan.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-270.md.
Evidencia: logs/jug270/t_marks.log, t_amplias.log, cap/hoja.jpg.
Limitaciones conocidas: el sendero no cambia rutas ni velocidad; sin pisadas sueltas.
Decisiones nuevas: D530.
Próximo incremento concreto: punto 4, pisadas en barro (JUG-271); después el 8.
Punto de reanudación y archivos relevantes: game/maps/ground_marks.gd (wear), game/maps/grass_trample.gd, game/units/foot_plant.gd.
```

## Avance histórico — bordes que se desmoronan (JUG-269), D529, 17/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-269 = punto 6 de 8 (hechos 7, 1, 2, 5 y 6).
Última entrega comprobada: ground_marks 8/8; ground_marks, map_editor, craters, explosions, blast_effects, roads, trench*, vehicles 420/420.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7). tools/capture_tracks.gd -- <carpeta> <etiqueta> trinchera reposo; tools/measure_slump.gd.
Implementado y validado: ángulo de reposo de 37° al hacer cráteres (conserva tierra); los vehículos derrumban bordes de trinchera.
Implementado sin validar: prueba a mano del usuario; la foto de los cráteres encimados quedó tapada por el humo.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-269.md.
Evidencia: logs/jug269/t_marks.log, t_amplias.log, medir.log, medir_sin.log, cap/hoja.jpg.
Limitaciones conocidas: desmoronado inmediato; los soldados no derrumban bordes; +10 ms por cráter grande.
Decisiones nuevas: D529.
Próximo incremento concreto: punto 3, senderos por uso (JUG-270).
Punto de reanudación y archivos relevantes: game/maps/terrain_slump.gd, game/maps/trench_service.gd (crumble_edge), game/maps/grass_trample.gd, game/maps/ground_marks.gd.
```

## Avance histórico — surcos de las orugas (JUG-268), D528, 17/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-268 = punto 5 de 8 (hechos 7, 1, 2 y 5).
Última entrega comprobada: ground_marks 6/6; ground_marks, map_editor, craters, explosions, blast_effects, roads, trench*, vehicles 418/418.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7). Capturas: tools/capture_tracks.gd -- <carpeta> [etiqueta] [barro].
Implementado y validado: las orugas hunden alturas y colisión del suelo blando según el suelo, con compactación; se guarda con el campo.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-268.md.
Evidencia: logs/jug268/hoja.jpg, cap_v3.log, cap_barro.log, t_marks.log, t_amplias.log.
Limitaciones conocidas: canaleta de 1 m de rejilla; el pasto no se rehace con el surco; el barro no frena.
Decisiones nuevas: D528.
Próximo incremento concreto: punto 6, bordes que se desmoronan (JUG-269).
Punto de reanudación y archivos relevantes: game/maps/terrain_ruts.gd, game/units/vehicles/vehicle_track_marker.gd, game/maps/crater_service.gd, game/maps/terrain_crater.gd.
```

## Avance histórico — pasto pisado (JUG-267), D527, 17/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-267 = punto 2 de 8 (hechos 7, 1 y 2).
Última entrega comprobada: ground_marks 4/4; ground_marks, map_editor, craters, explosions, blast_effects, roads, trench*, vehicles 416/416.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7). Capturas: tools/capture_tracks.gd -- <carpeta> [etiqueta].
Implementado y validado: pasto aplastado por orugas y explosiones (queda y se guarda), doblado por soldados (se levanta en 4 s).
Implementado sin validar: prueba a mano del usuario; que el pasto se levante no tiene prueba automática.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-267.md.
Evidencia: logs/jug267/v1/hoja.jpg, perf.log, t_amplias.log.
Limitaciones conocidas: el pasto no da ocultación; 48 puntos de pasto doblado como máximo.
Decisiones nuevas: D527.
Próximo incremento concreto: punto 5, surcos físicos (JUG-268).
Punto de reanudación y archivos relevantes: game/maps/ground_marks.gd, game/maps/grass_trample.gd, game/maps/grass.gdshader.
```

## Avance histórico — huellas de orugas, memoria del suelo (JUG-266), D526, 17/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-266 = punto 1 de 8 (hechos 7 y 1).
Última entrega comprobada: ground_marks 2/2; vehicle*, map_editor, craters, roads, trench* 680/681 (la falla, intermitente y ajena: vaina sobre la torreta; sola pasa).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7) con el Bradley. Capturas: tools/capture_tracks.gd -- <carpeta> [etiqueta].
Implementado y validado: GroundMarks (máscara por cuadros, guardada con el campo), huellas de las orugas con tacos y tierra removida, según lo blando del suelo.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-266.md.
Evidencia: logs/jug266/v5/hoja.jpg, v6/cmp.jpg, t_marks.log, t_amplias.log.
Limitaciones conocidas: el pasto alto tapa la huella hasta el punto 2; sin vehículos con ruedas; las huellas no se borran.
Decisiones nuevas: D526.
Próximo incremento concreto: punto 2, pasto pisado (JUG-267).
Punto de reanudación y archivos relevantes: game/maps/ground_marks.gd, game/units/vehicles/vehicle_track_marker.gd, game/maps/terrain_layers.gdshader (apply_marks), game/maps/grass.gdshader.
```

## Avance histórico — microrrelieve del suelo blando (JUG-265), D525, 17/12/2026

```text
Hito y tarjeta activos: terreno con memoria y menos rígido (antes del creador C-13), JUG-265 = punto 7 de 8.
Última entrega comprobada: map_editor, craters, roads, trenches, blast_effects, explosions 182/183 + craters 9/9 tras corregir la prueba (logs/jug265/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7). Capturas y costo: tools/capture_ground.gd -- <carpeta> [etiqueta] [perf].
Implementado y validado: terrones, grumos, grano y ondulación dibujados en pasto, barro, tierra, arado y grava; asfalto, hormigón, adoquines y paredes lisos.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-265.md.
Evidencia: logs/jug265/cmp_antes_despues.jpg, cmp_barro_tierra.jpg, perf5.log.
Limitaciones conocidas: solo dibujo (de perfil el suelo sigue recto); los caminos trazados no cambian.
Decisiones nuevas: D525.
Próximo incremento concreto: punto 1, huellas de orugas y ruedas (JUG-266).
Punto de reanudación y archivos relevantes: game/maps/terrain_layers.gdshader (apply_relief), game/maps/map_terrain.gd (RELIEF_BY_CATEGORY), tools/generate_relief.gd.
```

## Avance histórico — onda de polvo instantánea e irregular y aire que vuelve (JUG-264), D524, 17/12/2026

```text
Hito y tarjeta activos: efectos / explosiones, JUG-264. Pendiente después: JUG-254 reparación con soldados (vehículos).
Última entrega comprobada: blast_effects 27/27; explosiones, cráteres, fuego indirecto, gas, vehículos, humo, granadas (logs/jug264/t_blast.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7). Medición: tools/probe_blast_dust.gd.
Implementado y validado: frente en 0,12 s con borde irregular, alto hasta 5 m y bajo desde 7 m; tirón hacia adentro y corriente que sube en el medio.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-264.md.
Evidencia: logs/jug264/probe.log, logs/jug264/normal/hoja_mariposa.jpg, logs/jug264/investigacion.md.
Limitaciones conocidas: sin aire que vuelve en las explosiones en el aire; tiempos del retorno fijos.
Decisiones nuevas: D524.
Próximo incremento concreto: lo que diga el usuario al verlo; si no, JUG-254.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd (_step_fronts, _front_ring, add_return_flow).
```

## Avance histórico — polvo marrón, onda baja que no vuelve hacia adentro, humo mate (JUG-263), D523, 17/12/2026

```text
Hito y tarjeta activos: efectos / explosiones, JUG-263. Pendiente después: JUG-254 reparación con soldados (vehículos).
Última entrega comprobada: explosiones, cráteres, blast_effects, fuego indirecto, gas, vehículos, humo, granadas 403/403.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (F7). Medición: tools/probe_blast_dust.gd [s=<forma>].
Implementado y validado: posado del polvo 4 s, onda de polvo solo con frente y baja más allá de 5 m, color sRGB→lineal, humo mate.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-263.md.
Evidencia: logs/jug263/probe_antes.log, probe_despues.log, cmp_normal.jpg, cmp_near.jpg.
Limitaciones conocidas: el posado más lento vale para todo el polvo; el humo gris claro conserva su color.
Decisiones nuevas: D523.
Próximo incremento concreto: lo que diga el usuario al verlo; si no, JUG-254.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd (add_blast, _step_fronts), game/effects/smoke_fluid.glsl (DUST_SETTLE_SECONDS), game/effects/smoke_volume.gdshader.
```

## Avance histórico — explosiones en el aire y onda de polvo más grande (JUG-262), D522, 17/12/2026

```text
Hito y tarjeta activos: efectos / explosiones, JUG-262. Pendiente después: JUG-254 reparación con soldados (vehículos).
Última entrega comprobada: explosiones, cráteres, blast_effects, indirect_fire, gas, explosión de vehículo 74/74; 16 suites amplias 1258/1258.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones, F7 (Mayús+F7 elige 155 o 120 en el aire). Capturas: tools/capture_incoming.gd -- <carpeta> air.
Implementado y validado: espoleta de proximidad (155 a 7 m, 120 a 4 m), daño desde arriba, sin cráter, marca de picaduras y pasto rasgado; frente de polvo de la onda.
Implementado sin validar: prueba a mano del usuario; sonido propio del estallido en el aire.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-262.md.
Evidencia: logs/jug262/aire/hoja.jpg, logs/jug262/cmp_onda.jpg.
Limitaciones conocidas: metralla sin cono según la llegada; sin sonido propio; la marca no hace cráteres chicos.
Decisiones nuevas: D522.
Próximo incremento concreto: lo que diga el usuario al verlo; si no, JUG-254.
Punto de reanudación y archivos relevantes: game/combat/explosion_service.gd (_resolve, _airburst_effects), game/effects/smoke_fluid.gd (add_airburst, add_shock_front), game/maps/crater_service.gd (airburst_mark).
```

## Avance histórico — el hollín de las explosiones se aclara a gris (JUG-261), D521, 17/12/2026

```text
Hito y tarjeta activos: efectos / explosiones, JUG-261. Pendiente después: JUG-254 reparación con soldados (vehículos).
Última entrega comprobada: blast_effects, indirect_fire, explosiones, cráteres, gas, vehículos (explosión, efectos, humo del casco), humo, vehículos 401/401.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones; tools/capture_explosion_styles.gd -- <carpeta> s=1 late [nogrey].
Implementado y validado: hollín de explosión que se aclara; el de vehículos que se queman queda negro.
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-261.md.
Evidencia: logs/jug261/cmp_hollin.jpg, logs/jug261/t_blast.log.
Limitaciones conocidas: una explosión en el mismo volumen que un vehículo en llamas no aclara; tramado en el borde de la columna clara; sin estallido en el aire.
Decisiones nuevas: D521.
Próximo incremento concreto: lo que diga el usuario al verlo; si no, JUG-254.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd (soot_grey_rate), game/effects/smoke_fluid.glsl (SOOT_TO_SMOKE), game/effects/vehicle_damage_effects.gd (_fluid_at).
```

## Avance histórico — humo y polvo con más calidad, explosión orientada y proyectil que llega (JUG-260), D520, 17/12/2026

```text
Hito y tarjeta activos: efectos / explosiones, JUG-260. Pendiente después: JUG-254 reparación con soldados (vehículos).
Última entrega comprobada: blast_effects, indirect_fire, explosiones, cráteres, gas, explosión de vehículo 71/71; 14 suites amplias con laboratorio 968/968.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones. Capturas: tools/capture_explosion_styles.gd -- <carpeta> [s=<0..4>] [near]; tools/capture_incoming.gd -- <carpeta> [s=<forma>]. Costo: tools/profile_smoke.gd.
Implementado y validado: rulos en el polvo y hollín de las explosiones, fase de la luz, pasos cortos en lo denso; eje de la mariposa por la trayectoria; proyectil visible al llegar.
Implementado sin validar: prueba a mano del usuario; costo en placas más débiles.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-260.md.
Evidencia: logs/jug260/v6/cmp_mariposa.jpg, logs/jug260/llegada/hoja.jpg, perf_viejo.log, perf_nuevo.log.
Limitaciones conocidas: +2,2 ms de cerca con humo en toda la pantalla; el hollín no se aclara antes (decisión del usuario, choca con JUG-244); sin estallido en el aire.
Decisiones nuevas: D520.
Próximo incremento concreto: lo que diga el usuario al verlo; si no, JUG-254.
Punto de reanudación y archivos relevantes: game/effects/smoke_volume.gdshader (blast_*), game/effects/incoming_shell_view.gd, game/combat/explosion_effect.gd.
```

## Avance histórico — explosiones de artillería con varias formas (JUG-259), D519, 17/12/2026

```text
Hito y tarjeta activos: efectos / explosiones, JUG-259. Pendiente después: JUG-254 reparación con soldados (vehículos).
Última entrega comprobada: test_blast_effects 22/22; explosiones, cráteres, gas, explosión de vehículo y humo 58/58.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de explosiones (partida del mapa de explosiones). Capturas: Godot --resolution 1280x720 --fixed-fps 60 --path . --script res://tools/capture_explosion_styles.gd -- logs/jug259/final [s=<0..4>].
Implementado y validado: cinco formas de explosión grande (abanico, mariposa, columna, hollín, tierra) y columna blanca central, elegidas con la semilla visual.
Implementado sin validar: prueba a mano del usuario; costo en GPU con muchas explosiones seguidas (los chorros nuevos son 3–8 más por explosión).
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-259.md.
Evidencia: logs/jug259/antes/hoja_low.jpg, logs/jug259/final/hoja_*.jpg, comparacion.jpg, referencia_notas.md.
Limitaciones conocidas: eje de la mariposa al azar; sin estallido en el aire; el hollín tarda en aclararse.
Decisiones nuevas: D519.
Próximo incremento concreto: lo que diga el usuario tras verlas; si no, JUG-254.
Punto de reanudación y archivos relevantes: game/combat/explosion_effect.gd, game/effects/smoke_fluid.gd (_add_blast_style), tools/capture_explosion_styles.gd.
```

## Avance histórico — infantería que sube y baja del Bradley en la partida (JUG-258), D518, 16/12/2026

```text
Hito y tarjeta activos: vehículos / daño y tripulación. Hechas JUG-253, 256, 257 y 258. Siguiente: JUG-254 reparación con soldados; luego daño de otras armas y tripulantes.
Última entrega comprobada: test_vehicle_dismount 57/57; vehículos y servicios tocados 882 + repetidas (médicas 108/108, editor 58/58, suites de la partida 124/124), ver docs/tareas/JUG-258.md.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: partida de un mapa: elegir soldados y clic derecho sobre el Bradley (suben); seleccionar el Bradley y U (bajan / suben). Laboratorio de vehículos: U, H, P como en JUG-257. Capturas: tools/capture_skirmish_dismount.gd -- logs/jug258.
Implementado y validado: tripulación adentro en la partida; servicios que ignoran a los de adentro; subir con clic derecho; bajar con U; la IA no manda a los recién bajados; cubierta bajo fuego con CoverService; orden del jugador que los saca del grupo.
Implementado sin validar: prueba a mano del usuario; partidas largas con combate real alrededor del vehículo.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-258.md.
Evidencia: logs/jug258/partida_abanico.png, partida_cubierta.png; logs/jug257/medidas_test_vehicle_dismount.txt.
Limitaciones conocidas: aparecen y desaparecen al pie de la rampa y sin gestos (excluidos); la IA enemiga no usa vehículos; la escuadra de la tripulación aparece en el panel de escuadrones.
Decisiones nuevas: D518.
Próximo incremento concreto: JUG-254 reparación con soldados (bajan con VehicleDismountGroup, van a la oruga y reparan con tiempo).
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/units/vehicles/vehicle_dismount_group.gd, vehicle_crew.gd, vehicle_force.gd; content/maps/play/map_lab.gd (_man_vehicle); tests/suites/test_vehicle_dismount.gd.
```

## Avance histórico — subir y bajar del Bradley, escolta en dos filas, artillero herido (JUG-257), D516, 16/12/2026

```text
Hito y tarjeta activos: vehículos / daño y tripulación. Hechas JUG-253, JUG-256 y JUG-257. Siguiente: JUG-254 reparación con soldados; luego daño de otras armas y tripulantes.
Última entrega comprobada: test_vehicle_dismount 45/45; todas las de vehículos 556/556 (logs/jug257/t_dismount.log); todas las de vehículos: ver logs/jug257/t_vehicles.log y docs/tareas/JUG-257.md.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: F5 → laboratorio de vehículos; elegir el Bradley; U desembarcar/embarcar, H escoltar, P evacuar. Capturas: tools/capture_dismount.gd -- logs/jug257.
Implementado y validado: desembarco en abanico en el orden del dibujo del usuario, vigilancia con naturalidad, escolta detrás en dos filas, pasillo trasero libre al retroceder, cono del cañón, embarco en orden inverso, evacuación lejos, artillero herido que dispara igual.
Implementado sin validar: prueba a mano del usuario; en la escaramuza (VehicleForce) no hay botones de desembarcar todavía (solo el laboratorio).
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-257.md.
Evidencia: logs/jug257/{bajando,abanico,abanico_bajo,escolta,escolta_parado,subiendo}.png; logs/jug257/medidas_test_vehicle_dismount.txt.
Limitaciones conocidas: aparecen y desaparecen al pie de la rampa y sin gestos (excluidos por el usuario); en la escaramuza nadie va adentro del Bradley (subir escuadras ahí es tarjeta aparte: los servicios del soldado tienen que saber que está adentro); la cubierta bajo fuego es el casco (el laboratorio no tiene servicio de cobertura). Arreglado el 16/12 (D517): navmesh de soldados en el laboratorio, conducta bajo fuego, onda de la boca en 3D, costo medido (90 µs/paso con 8 afuera), pruebas de tiempo escaladas por la carga de la máquina.
Decisiones nuevas: D516, D517.
Próximo incremento concreto: JUG-254 reparación con soldados (se bajan con este mismo grupo, van a la oruga y reparan con tiempo).
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/units/vehicles/vehicle_dismount_group.gd, vehicle_crew.gd (dismount, embark, _step_dismount); tests/suites/test_vehicle_dismount.gd.
```

## Avance histórico — el daño se nota al manejar y panel de daño (JUG-253), D513–D514, 15/12/2026

```text
Hito y tarjeta activos: vehículos / daño. Hecha JUG-253 (1 de 5 del plan aprobado el 15/12: movilidad y panel; siguen reparación con soldados, daño de otras armas y tripulantes).
Última entrega comprobada: test_vehicle_mobility 32/32 (en logs/jug253/t_vehicles.log, con los valores finales); todas las de vehículos 505/506 y la que faltaba (panel de selección chico) corregida: test_vehicles 230/230 (logs/jug253/t_vehicles_only.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: F5 → laboratorio de vehículos; elegir el Bradley y dañarlo (panel «Pruebas de impacto», I). Capturas: tools/capture_damage_panel.gd -- logs/jug253 1920 (y 1366 con --resolution 1366x768).
Implementado y validado: motor dañado con fallas cortas (humo oscuro y sonido); transmisión dañada sin marcha alta, acelera ×0,6 y dobla ×0,75; ruedas rotas que tiran hacia su lado y, pasadas dos, gastan la cinta hasta cortarla; oruga gastada agarra menos; la IA llega igual; panel de daño (dibujo desde arriba desde el rig.json, movilidad, piezas, ocupantes, motivo de reparar) en el laboratorio y en VehicleForce; puntería sin cambios por daño de piezas.
Implementado sin validar: prueba a mano del usuario; el panel en la escaramuza (VehicleForce) solo compilado y probado por el laboratorio.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-253.md.
Evidencia: logs/jug253/panel_{sano,danado,cortada}_{1920,1366}.png; logs/jug253/medidas_test_vehicle_mobility.txt.
Limitaciones conocidas: giro en el lugar con transmisión dañada queda en ~8 °/s contra 22 (la potencia limita más que el factor); el artillero herido sigue dispersando más (JUG-226, no es daño de piezas: consultar al usuario); la bocanada del motor solo se dibuja cerca de la cámara.
Decisiones nuevas: D513, D514; JUG-256 (16/12, pedido del usuario): con una oruga cortada gira sobre su eje, no avanza y queda inclinado ~2,5°, la IA abandona la orden (D515).
Próximo incremento concreto: JUG-254 reparación con soldados (se bajan, van a la oruga, reparan con tiempo y animación).
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/units/vehicles/vehicle_damage_model.gd (_step_sputter, _step_wheel_wear, mobility_lines), tracked_vehicle.gd (steer_factor, accel_factor, track_drag); game/ui/vehicle_damage_panel.gd, vehicle_damage_schematic.gd; tests/suites/test_vehicle_mobility.gd.
```

## Avance histórico — laboratorio de sonido más fácil y «Borrar» con «Deshacer» (JUG-252), propuestas D510–D512, 12/12/2026

```text
Hito y tarjeta activos: sonido dentro del hito de vehículos. Hecha JUG-252 (disenador-ux-ui). Siguiente: prueba a mano del usuario; luego daño en los vehículos y tripulantes.
Última entrega comprobada: test_sound_ui 103/103 (logs/jug252/t_ui4.log); todas las de sonido 812/812 (logs/jug252/t_sound_full2.log); vehículos 475/475 (logs/jug252/t_vehicles.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: F5 → laboratorio de sonido (Probar, Ajustar, Biblioteca, Analizar, Papelera, Revisar); capturas tools/capture_sound_ui.gd -- logs/jug252 1920x1080 (y 1366x768).
Implementado y validado: Probar agrupado por dueño con buscador, «Solo los que faltan», estado por fila, «Crear su sonido…» y bucle de motor/orugas con marcha; Revisar con «Falta sonido» clicable; Analizar en tres pasos con zoom, bordes que se arrastran y varios trozos; ficha nueva desde el diálogo de destino; «Borrar» en Ajustar, Biblioteca, Analizar y Probar («Quitar su sonido») con «Deshacer» en un aviso y Ctrl+Z.
Implementado sin validar: prueba a mano del usuario (ratón real, teclado español, sonido del bucle).
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-252.md.
Evidencia: logs/jug252/*_1920.png y *_1366.png (probar, probar_buscar, probar_crear, probar_quitar, revisar, analizar_vacio, analizar, analizar_borrar, destino_nueva, ajustar_borrar, biblioteca_borrar).
Limitaciones conocidas: «Quitar su sonido» de a uno; el aviso deshace solo borrados; un borrado no se deshace si después se cambió otra cosa en la misma ficha (queda en la Papelera); nombres largos cortados con «…» en la lista de Probar.
Decisiones nuevas: propuestas D510, D511, D512 (ID a confirmar por el agente principal).
Próximo incremento concreto: prueba del usuario; daño en los vehículos.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/ui/sound_lab/ (sound_lab_hud.gd, sound_entry_groups.gd, sound_analyze_page.gd, sound_analyze_lane.gd, sound_undo_toast.gd, sound_destination_dialog.gd, sound_library_page.gd, sound_tune_page.gd, sound_lab_tuning.gd); game/sound/sound_library_writer.gd (remove_definition), sound_service.gd (load_library); tests/suites/test_sound_ui.gd.
```

## Avance histórico — sonidos que se descubren solos y analizador de grabaciones (JUG-251), D507–D509, 11/12/2026

```text
Hito y tarjeta activos: sonido (S-7 primer paso) dentro del hito de vehículos. Hecha JUG-251 (ingeniero-audio). Siguiente: mejorar la interfaz del laboratorio de sonido (disenador-ux-ui, ver docs/tareas/JUG-251.md); luego daño en los vehículos y tripulantes.
Última entrega comprobada: suites de sonido 709/709 (logs/jug251/t_sound_todas.log); sound_sources 78/78 (logs/jug251/t_src4.log); suites de vehículos 475/475 (logs/jug251/t_vehicles.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: F5 → laboratorio de sonido (páginas Probar, Revisar y Analizar); tools/validate_sound.gd; tools/probe_sound_analyzer.gd [-- archivo]; capturas tools/capture_sound_sources.gd.
Implementado y validado: registro genérico de fuentes leído de content/definitions (38 fuentes en 43 archivos), source_ids en las fichas, «falta sonido» en laboratorio y validador (D507); el Bradley suena (M242 con ficha propia o la de 30 mm, motor y orugas en bucle, lanzahumos, oruga cortada, deflagración, impactos en blindaje) y el RPG-7 al salir (D508); página Analizar con clasificación por reglas + vecinos más cercanos que aprende de las correcciones (D509).
Implementado sin validar: escucha del usuario (sonidos provisionales del motor, orugas, humo y deflagración); el analizador con grabaciones reales.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-251.md.
Evidencia: logs/jug251/ (analizar_1920.png, fuentes_probar_1920.png, fuentes_revisar_1920.png, validate_sound.log, probe_analizador.log).
Limitaciones conocidas: los bucles del motor y las orugas no tienen demora, lejanía sintetizada ni paredes; el analizador no reconoce armas ni distancias y junta disparos encimados; interfaz mínima. Vaina inestable según el orden de suites.
Decisiones nuevas: D507, D508, D509.
Próximo incremento concreto: interfaz del laboratorio de sonido (disenador-ux-ui); grabaciones reales para el Bradley.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/sound/sound_source_registry.gd, vehicle_sounds.gd, sound_recording_analyzer.gd, sound_segment_classifier.gd; game/ui/sound_lab/sound_analyze_page.gd.
```

## Avance histórico — franja negra al explotar corregida (JUG-250), D506, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-250 (bug). Siguiente: daño en los vehículos; después, tripulantes.
Última entrega comprobada: suites de vehículos y efectos 407/407 (logs/jug250/t_suites.log); vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos; captura tools/capture_explosion_jug232.gd buscar.
Implementado y validado: la capa de quemado ya no tapa el fogonazo ni sus chispas (D506).
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-250.md.
Evidencia: logs/jug250/antes_con_franja.jpg, despues_sin_franja.jpg.
Limitaciones conocidas: vaina inestable según el orden de suites; borde recto de la sombra del humo en la caja de 136 m (se ve con humo muy espeso); logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D506.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/vehicle_damage_effects.gd (set_burnt, _burns).
```

## Avance histórico — disparo: el humo se va y después el polvo se levanta y se desvanece (JUG-249), D505, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-249. Siguiente: daño en los vehículos; después, tripulantes.
Última entrega comprobada: suites de vehículos y efectos 405/406 (solo la vaina, inestable; sola pasa) en logs/jug249/; vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos; capturas tools/capture_bradley_shot.gd (costado hasta 5 s).
Implementado y validado: humo del cañón 0–2 s; polvo que se levanta de 0,35 a 3 s y se desvanece hacia 5 s (D505).
Implementado sin validar: prueba a mano del usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-249.md.
Evidencia: logs/jug249/secuencia_humo_polvo.jpg.
Limitaciones conocidas: vaina inestable según el orden de suites; logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D505.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/smoke_fluid.gd (add_muzzle_smoke, _step_lifts).
```

## Avance histórico — polvo de la onda del disparo que sube despacio, humo del cañón a los costados que se va rápido, humo negro del HE (JUG-248), D504, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-248. Siguiente: daño en los vehículos; después, tripulantes.
Última entrega comprobada: vehicles 229/229, vehicle_hull_smoke (vaina pasa sola), conjunto 403/405 antes de ajustar la prueba de la cruz (logs/jug248/); vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos; capturas tools/capture_bradley_shot.gd.
Implementado y validado: polvo de boca que se nota, dura y sube despacio (corrientes _lifts); humo del cañón que se disipa rápido, más a los costados y sin bajar al polvo; humo negro en el impacto HE (D504).
Implementado sin validar: prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver docs/tareas/JUG-248.md. Ráfaga 3,1 ms por cuadro.
Evidencia: logs/jug248/disparo_polvo_impacto.jpg, logs/jug248/capturas/.
Limitaciones conocidas: vaina inestable según el orden de suites; logs/jug238/vdb/ (~4 GB, preguntar).
Decisiones nuevas: D504.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/smoke_fluid.gd (add_muzzle_smoke, _step_lifts), game/combat/explosion_service.gd (_shell_splash).
```

## Avance histórico — fogonazo de fuego con freno de boca, humo y polvo de boca, impacto HE con chispas y onda solo en terreno (JUG-247), D503, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-247. Siguiente: daño en los vehículos (pedido antes); después, tripulantes.
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 405/405 (logs/jug247/t_suites.log); vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (disparo con el M242); capturas tools/capture_bradley_shot.gd.
Implementado y validado:
- fogonazo de bocanadas de fuego procedural con chorros del freno de boca (D503);
- humo de boca visible, con chorros a los costados; polvo de boca al ras (D503);
- impacto HE: 260 chispas; onda de polvo y tierra solo en terreno abierto (D503).
Implementado sin validar:
- impacto en una pared real (regla probada con pared, caja y piso en la prueba);
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver arriba. Ráfaga: 3,0 ms por cuadro, 575 chispas vivas.
Evidencia: docs/tareas/JUG-247.md; logs/jug247/*.jpg, logs/jug247/capturas/.
Limitaciones conocidas:
- prueba de la vaina inestable según el orden de suites (falló una vez en este ciclo; sola y en la corrida final pasa);
- datos descomprimidos de simulación (~3,3 GB) y el .rar de 752 MB en logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D503.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/units/vehicles/muzzle_effect.gd, game/effects/muzzle_flash.gdshader, smoke_fluid.gd (add_muzzle_smoke), game/combat/explosion_service.gd (on_open_ground, _shell_splash), shell_impact_effect.gd.
```

## Avance histórico — humo de boca fino, fuego en el fogonazo, impacto HE con humo y onda de polvo (JUG-246), D502, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-246. Siguiente: daño en los vehículos (pedido antes); después, tripulantes.
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 404/404 (logs/jug246/t_suites.log); vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (disparo con el M242); capturas tools/capture_bradley_shot.gd (impacto, costado, cerca, rafaga).
Implementado y validado:
- humo de boca más fino y chico (D502);
- fogonazo con lengua de fuego naranja visible (D502);
- impacto HE en el suelo con humo oscuro y onda de polvo de golpe (D502).
Implementado sin validar:
- impacto HE en paredes (polvo del material + humo): sin captura ni prueba;
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver arriba.
Evidencia: docs/tareas/JUG-246.md; logs/jug246/*.jpg, logs/jug246/capturas/.
Limitaciones conocidas:
- datos descomprimidos de simulación (~3,3 GB) y el .rar de 752 MB en logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D502.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/combat/explosion_service.gd (_shell_splash), game/units/vehicles/muzzle_effect.gd, game/effects/muzzle_flash.gdshader, smoke_fluid.gd (add_muzzle_smoke).
```

## Avance histórico — explosión con humo negro; disparo del Bradley con poco humo, destellos y polvo de golpe (JUG-245), D501, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-245. Siguiente: daño en los vehículos (pedido antes); después, tripulantes.
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 404/404 (logs/jug245/t_suites.log); vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (disparo con el M242; I → Explotar); capturas tools/capture_bradley_shot.gd y capture_explosion_jug232.gd.
Implementado y validado:
- humo de la bola de fuego negro desde el principio (D501);
- disparo: humo de boca ×0,13, destellos procedurales (ramas de largo al azar, rayos de estrella, chispitas), polvo de boca repartido de una vez (D501).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver arriba. Ráfaga: cuadro medio 3,0 ms, GPU 2,0 ms.
Evidencia: docs/tareas/JUG-245.md; logs/jug245/*.jpg; logs/jug245/ref/ (cuadros del video de referencia).
Limitaciones conocidas:
- polvo de boca invisible en los dos primeros cuadros; ráfaga larga junta velo claro;
- datos descomprimidos de simulación (~3,3 GB) y el .rar de 752 MB en logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D501.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/units/vehicles/muzzle_effect.gd, game/effects/muzzle_flash.gdshader, smoke_fluid.gd (add_muzzle_smoke), vehicle_explosion_vdb.gdshader.
```

## Avance histórico — humo negro sin velo claro, bola de fuego con más calidad (JUG-244), D500, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-244. Siguiente pedido por el usuario: daño en los vehículos; después, tripulantes.
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 402/402 (logs/jug244/t_suites.log); vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» → Explotar; capturas tools/capture_explosion_jug232.gd (sim0/sim1, fino).
Implementado y validado:
- el velo claro era humo gris del polvo de la onda (dura 45 s; el polvo 14): ahora solo polvo; estelas, pedazos, munición y fuego del casco casi sin gris (D500);
- más humo negro: hongo 5,5 s casi todo hollín, más hollín de la bola, hollín más oscuro al sol (D500);
- bola de fuego: 168 pasos, más opaca, más brillante, núcleo amarillo blanco (D500).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver arriba. Costo: GPU 4,2–4,8 ms durante la bola, pico 12,3 ms, sostenido 6,0 ms.
Evidencia: docs/tareas/JUG-244.md; logs/jug244/resumen.jpg, bola_antes_despues.jpg, diagnostico_canales.jpg; logs/jug244/anim/*.mp4.
Limitaciones conocidas:
- prueba de la vaina inestable según el orden de suites (test_vehicle_hull_smoke.gd:180; esta vez pasó);
- datos descomprimidos de simulación (~3,3 GB) y el .rar de 752 MB en logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D500.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/vehicle_damage_effects.gd, smoke_fluid.gd, smoke_volume.gdshader, vehicle_explosion_vdb.gdshader.
```

## Avance histórico — techo del humo a 44 m, pedazos encendidos que vuelan humeando (JUG-243), D499, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-243. Siguiente pedido por el usuario: daño en los vehículos; después, tripulantes.
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 399/400 (logs/jug243/t_suites.log; la falla de la vaina pasa sola 2 de 2, depende del orden); vehicle_damage 123/123.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» → Explotar; capturas tools/capture_explosion_jug232.gd.
Implementado y validado:
- volumen de humo de 44 m de alto (antes 28) (D499);
- explosión con 70 pedazos encendidos que vuelan dejando humo, 420 chispas, 80 brasas y 140 pedacitos oscuros (D499).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver arriba. Costo: GPU 3,4–4,5 ms durante la bola, pico 10,8 ms, sostenido 5,1 ms.
Evidencia: docs/tareas/JUG-243.md; logs/jug243/resumen.jpg, pedazos_de_cerca.jpg; logs/jug243/anim/*.mp4.
Limitaciones conocidas:
- prueba de la vaina inestable según el orden de suites (test_vehicle_hull_smoke.gd:180);
- datos descomprimidos de simulación (~3,3 GB) y el .rar de 752 MB en logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D499.
Próximo incremento concreto: daño en los vehículos; luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/vehicle_damage_effects.gd (_blast_firebrands), armor_impact_fx.gd (brands), smoke_fluid.gd (DIMS).
```

## Avance histórico — polvo de la onda lleno, segunda simulación y sopletes con torreta caída (JUG-242), D498, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-242. Siguiente pedido por el usuario: «luego vemos el daño en los vehículos»; después, tripulantes.
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 400/400 (logs/jug242/t_suites.log); vehicle_damage 123/123 (logs/jug242/t_vehicle_damage.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» → Explotar; capturas tools/capture_explosion_jug232.gd (todo, anim, medida; sim0/sim1, vuela/salta).
Implementado y validado:
- polvo de la onda como mancha llena: mucho y grueso cerca, poco y fino lejos, color del suelo (D498);
- dos simulaciones CC0 de JangaFX al azar: Ground Explosion 112³ y Gasoline Explosion 96³ (D498);
- sopletes de la deflagración con la torreta volada (borde del agujero) y caída sobre el aro (por fuera), con prueba (D498).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo con la de nafta: GPU 3,3 ms durante la bola, pico 9,0 ms, sostenido 4,2 ms.
Evidencia: docs/tareas/JUG-242.md; logs/jug242/resumen.jpg, v1.jpg; logs/jug242/anim/{explosion_sim0,explosion_sim1,explosion_sim0_lenta_x4}.mp4.
Limitaciones conocidas:
- sin nieve (polvo del color del suelo); la de nafta con menos detalle (96³);
- datos descomprimidos de simulación (~3,3 GB) y el .rar de 752 MB en logs/jug238/vdb/ (preguntar).
Decisiones nuevas: D498.
Próximo incremento concreto: daño en los vehículos (lo que pida el usuario); luego tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/vehicle_damage_effects.gd (_step_dust_ring, variantes VDB, _torch_frame), smoke_fluid.gd (add_shock_dust_ring), assets/vfx/explosions/.
```

## Avance histórico — polvo de la onda bajo y rápido, explosión y humo más oscuros (JUG-241), D497, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-241. Pendiente anotado por el usuario: «luego seguimos con los tripulantes».
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 398/398 (logs/jug241/t_suites.log); vehicle_damage no se volvió a correr (JUG-240: 121/123, 2 de tiempo).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» → Explotar; capturas tools/capture_explosion_jug232.gd (todo, anim, medida).
Implementado y validado:
- frente de polvo de la onda: lámina baja que se forma en 0,45 s de 0,7 a 2,2 radios de la bola (anillos por cuadro, SmokeFluid.add_shock_dust_ring), sin rulos altos (D497);
- bola de simulación con más hollín y fuego por bolsones; nube posterior gris oscura casi negra (D497).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: GPU 3,0–4,3 ms durante la bola, pico 9,0 ms, sostenido 4,2 ms.
Evidencia: docs/tareas/JUG-241.md; logs/jug241/hoja.jpg (referencia), logs/jug241/antes_despues.jpg, logs/jug241/anim/{explosion,explosion_camara_lenta_x4}.mp4.
Limitaciones conocidas:
- polvo del color del suelo; una sola simulación; datos descomprimidos de simulación (~3,3 GB) en logs/jug238/vdb/ (preguntar);
- tripulantes pendientes.
Decisiones nuevas: D497.
Próximo incremento concreto: lo que diga el usuario al ver los videos; si no, tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/vehicle_damage_effects.gd (_step_dust_ring, _step_mushrooms), smoke_fluid.gd (add_shock_dust_ring, add_ground_shock), vehicle_explosion_vdb.gdshader.
```

## Avance histórico — explosión de más calidad, polvo de la onda e impactos más grandes (JUG-240), D496, 11/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hecha JUG-240 (pedido del 11/12 tras ver JUG-238/239). Pendiente anotado por el usuario: «luego seguimos con los tripulantes».
Última entrega comprobada: vehicle_explosion, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, lab_field, vehicles 398/398 (logs/jug240/t_suites2.log); vehicle_damage 121/123: fallan 2 comprobaciones de tiempo (costo APDS 1,8–1,9 ms, tope 1,5; modelo del RPG 5,1–5,8 ms, tope 5, código no tocado) (logs/jug240/t_vehicle_damage.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» (Invencible, Explotar, ráfagas con tecla 6); capturas tools/capture_explosion_jug232.gd (cerca, todo, anim, medida) y tools/capture_vehicle_damage_fx.gd rafaga; volumen: tools/vdb/vdb_to_raw.py (Python de Blender, bloque 2) y tools/vdb/raw_to_texture3d.gd (con ventana, BC5).
Implementado y validado:
- bola de simulación de 112³ por cuadro en caja ajustada, BC5 (assets/vfx/explosions/ground_explosion_112.res, 5,4 MB; la de 64³ queda de respaldo); sombra propia del humo hacia el sol, luz del cielo, saltos en el vacío, sin rayas de muestreo; más hollín (D496);
- polvo de la onda expansiva: pared de polvo claro en dos anillos desde el borde de la bola (SmokeFluid.add_ground_shock) (D496);
- impactos 25 mm HEI: bola 3,6 m con púas, luz 32, flash ×1,6, 260 chispas finas + ~210 doradas gruesas que conservan el brillo de lejos (streak far_keep), 55 pedacitos (¼ arden más en el suelo), bocanada de hollín 0,95 m, humo de agujeros más oscuro; perforante 1,3 m y API 1,0 m (D496).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo de la explosión: GPU 3–5 ms mientras dura (JUG-238 ~6), pico 8,7 ms (antes 18–23), sostenido 4,2 ms (logs/jug240/medida/medida.log).
Evidencia: docs/tareas/JUG-240.md; logs/jug240/comparacion/{explosion_antes_despues,impactos_dron,impactos_cerca}.jpg; logs/jug240/anim/{explosion,rafaga_25mm_cerca,rafaga_25mm_dron}.mp4.
Limitaciones conocidas:
- una sola simulación; humo de impacto gris medio, no negro; sin nieve (polvo color del suelo);
- 2 comprobaciones de tiempo de vehicle_damage por encima del tope (repetir con la máquina tranquila);
- datos descomprimidos de las simulaciones (~3,3 GB) siguen en logs/jug238/vdb/ (el usuario decide);
- tripulantes pendientes.
Decisiones nuevas: D496.
Próximo incremento concreto: lo que diga el usuario al ver las capturas; si no, tripulantes.
Punto de reanudación y archivos relevantes: docs/REANUDAR.md; game/effects/vehicle_explosion_vdb.gdshader, vehicle_damage_effects.gd (impact_look HEI, _impact_gold, _draw_vdb_blast), armor_impact_fx.gd, impact_fireball.gdshader, streak.gdshader, smoke_fluid.gd (add_ground_shock).
```

## Avance histórico — explosión con simulación real CC0 y sopletes en la deflagración (JUG-238); impactos ajustados con video real (JUG-239), D494–D495, 10/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos. Hechas JUG-238 y JUG-239 (pasos 2–3 del plan de efectos). Pendiente anotado por el usuario: «luego seguimos con los tripulantes».
Última entrega comprobada: verificadas aparte: vehicle_explosion, vehicle_effects, vehicle_damage, vehicles, vehicle_hull_smoke, blast_effects, explosions, wounds, lab_field, lab_combat, boot 631/631 (logs/jug239/verif_main.log); agentes: JUG-238 294 con 1 fallo de tiempo ajeno bajo carga (vehicle_damage sola 123/123), JUG-239 vehicle_effects 46/46, vehicle_damage 123/123, vehicles 227/227, lab_field 32/32, blast_effects 16/16.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» (Invencible, armas 4–9 y 0, Explotar, Detonar munición); capturas tools/capture_explosion_jug232.gd (modos deflagracion, anim; opción procedural), tools/capture_vehicle_damage_fx.gd (modo rafaga); regenerar el volumen: tools/vdb/vdb_to_raw.py (Python de Blender 5.2) y tools/vdb/raw_to_texture3d.gd (con ventana).
Implementado y validado:
- bola de fuego de la explosión del vehículo con la simulación «Ground Explosion» de JangaFX (CC0): 32 cuadros de 64³ (densidad y llama) en Texture3D RG8 de 16,8 MB (assets/vfx/explosions/ground_explosion_64.res, origen y licencia al lado), dibujada con rayos en una caja, 2,7 s, giro y ruido al azar, máximo 2 a la vez; si no hay cupo o archivo, la bola procedural (use_vdb_explosion) (D494);
- deflagración de munición: sopletes de 0,4–1,3 m alrededor de toda la junta torreta-casco (o del borde del agujero), ~14/s con estallidos de 6–10, chispas y trazadoras; chorro de escotillas 7,5 → 5 m (D494);
- impactos con video real: destello amarillo con borde naranja (nunca blanco con el glow), 0,14 s; luz naranja; 340 chispas doradas finas en HEI (80 en 12,7); bocanada gris oscura chica; marcas con pétalos de chapa y pintura mordida; el 25 mm que pega en el suelo hace saltar tierra, nubecita y destello en vez de la explosión de suelo de granada (ExplosionService.SHELL_SPLASH_MAX_KG = 0,05 kg visuales; daño igual) (D495).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario; sopletes con la torreta volada sin captura ni prueba.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: bola de simulación ~5,6 ms GPU mientras dura (procedural 2,5–5), pico 18–23 ms; ráfaga 25 mm 3,48 ms/cuadro (antes 2,93, medición ruidosa); impacto 25 HEI 2,16 ms; peor impacto en prueba 4,9 ms (tope 5).
Evidencia: docs/tareas/JUG-238.md, JUG-239.md; logs/jug238/comparacion/explosion_ref_antes_despues.jpg, logs/jug238/anim/{explosion,deflagracion}.{mp4,gif}; logs/jug239/comparacion/referencia_vs_juego.jpg, logs/jug239/anim/rafaga_25mm_bradley.mp4.
Limitaciones conocidas:
- siempre la misma simulación (solo giro, tamaño y ruido); menos casquete negro que el video; humo posterior gris oscuro, no negro;
- de lejos (dron/RTS) el destello y las chispas de los impactos son mucho más chicos que en el video (allí la cámara sobreexpone);
- costo de impacto al límite de la prueba (5 ms) con otra carga; zip original de 661 MB en logs/jug238/vdb/ (no es parte del juego);
- tripulantes pendientes.
Decisiones nuevas: D494–D495.
Próximo incremento concreto: lo que diga el usuario tras ver las animaciones; luego tripulantes.
Punto de reanudación y archivos relevantes: game/effects/{vehicle_damage_effects.gd,vehicle_explosion_vdb.gdshader,vehicle_flame.gdshader,impact_fireball.gdshader,armor_impact_fx.gd,shell_impact_effect.gd}; game/combat/explosion_service.gd; assets/vfx/explosions/; tools/vdb/; content/maps/labs/lab_vehicle.gd.
```

## Avance histórico — impactos sobre la chapa visible (JUG-235), fuego por las aberturas (JUG-236) y luz de cine en el laboratorio de vehículos (JUG-237), D491–D493, 10/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), efectos y presentación. Hechas JUG-235, JUG-236 y JUG-237. Pendiente anotado por el usuario: «luego seguimos con los tripulantes». Plan acordado para efectos: 1) luz y cámara (hecho), 2) comparar con videos reales, 3) explosión grande con datos reales (VDB de Blender como volumen 3D), 4) juzgar en movimiento.
Última entrega comprobada: verificadas aparte: vehicle_explosion, vehicle_effects, vehicle_damage, vehicles, vehicle_hull_smoke, blast_effects, explosions, wounds, lab_field, lab_combat, boot 627/627 (logs/jug237/verif_main.log); agentes: JUG-235 vehicle_effects 44/44 x2 y 423 con 2 fallos ajenos (carga/edición paralela), JUG-236 503/504 bajo carga (tiempos), JUG-237 227/227 test_vehicles.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» (Invencible, armas 4–9 y 0, Explotar); herramientas tools/probe_vehicle_surface.gd, tools/capture_vehicle_damage_fx.gd (modo superficie), tools/capture_explosion_jug232.gd (modo incendio), tools/capture_lighting_jug237.gd.
Implementado y validado:
- efectos y marcas de impacto sobre la superficie visible (VehicleVisibleSurface: cruce con triángulos de las mallas dibujadas por rejilla 0,25 m, sin física, armada de a poco); decals finos ±7 cm, cuelgan de la torreta solo si la chapa es de la torreta; marcas a >3 cm de la malla 279/283 → 0/283; entradas tapadas 14 → 1 de 98 (D491);
- fuego del vehículo solo en aberturas reales (escotillas o aro, rejilla del motor, puerta trasera si la rampa está abierta), llama del tamaño de la abertura (≤1,4 × 3 m), una por abertura, doblada por el aire; columna de humo desde las aberturas inclinada 5–12° sin viento; casco quemado más oscuro; 27 → 11 llamas sostenidas (D492);
- entorno compartido content/environments/battlefield_day.tres (fílmico blanco 6 exposición 1,4, glow aditivo desde 1,3, SSAO, niebla 0,001 con perspectiva aérea, cielo y sol ajustados), solo en el laboratorio de vehículos; suelo con 4 suelos procedurales, borde dibujado a ±1000 m y cortinas de árboles provisionales sin colisión; trazador del M242 en HDR (D493).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario; trazador del M242 en mapas con el entorno viejo (puede verse más blanco).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: ajuste a superficie +0,16–0,4 ms por impacto; fuego sostenido 3,61 ms/cuadro; entorno nuevo +0,8 ms GPU a 1600×900 (glow 0,20, SSAO 0,28, suelo 0,21, borde 0,06).
Evidencia: docs/tareas/JUG-235.md, JUG-236.md, JUG-237.md; logs/jug235/comparar/, logs/jug236/{antes,despues}/, logs/jug237/comparacion/; referencias del video del usuario en logs/jug237/referencia_video/ (ORIGEN.txt).
Limitaciones conocidas:
- la bola de fuego de la explosión sigue siendo amarilla casi pareja y con forma de bollo: depende del dibujo del efecto (pasos 2–3), no de la luz;
- la colisión no tiene las orugas visibles; esquirlas internas del HEI se muestran en la chapa exterior; sin marca donde no hay chapa visible a <3 m;
- chorro de deflagración de munición 15–25 s por el aro sigue alto; llamas de muy cerca siguen siendo marcha de rayos;
- TracerEffect del tirador de prueba en 1,0 (apagado con el tonemap nuevo); entorno nuevo aún no aplicado a los mapas;
- tripulantes pendientes.
Decisiones nuevas: D491–D493.
Próximo incremento concreto: lo que diga el usuario tras ver la comparación; propuesta: paso 2–3 (comparar con el video cuadro a cuadro y probar una explosión VDB de Blender convertida a volumen 3D); luego tripulantes.
Punto de reanudación y archivos relevantes: game/effects/{vehicle_visible_surface.gd,vehicle_damage_effects.gd,vehicle_flame.gdshader,vehicle_burnt.gdshader}; content/environments/battlefield_day.tres; content/maps/labs/lab_vehicle.{tscn,gd}; game/units/vehicles/{vehicle_damage_model,vehicle_blast_damage,vehicle_projectiles}.gd.
```

## Avance histórico — Bradley invencible y HEI contra metal con fuego y glóbulos fundidos (JUG-233); fuego nuevo, columna de humo, torreta apoyada y una sola explosión (JUG-234), D489–D490, 10/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), daño y efectos. Hechas JUG-233 y JUG-234. Pendiente anotado por el usuario: «luego seguimos con los tripulantes».
Última entrega comprobada: verificadas aparte: vehicle_explosion, vehicle_effects, vehicle_damage, vehicles, vehicle_hull_smoke, blast_effects, explosions, wounds, lab_field, lab_combat, boot 615/615 (logs/jug234/verif_main.log), incluye mi cambio en vehicle_projectiles.gd (on_metal en el M242); agentes 414/414 (logs/jug233/tests_final.log) y 503/504 (logs/jug234/t_suites2.log, el fallo era la prueba de invencible a medio editar; pasa en la corrida final).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» → botón «Invencible: sí/no» (fila DEV), armas 4–9 y 0, clic sobre el Bradley; botón Explotar; capturas tools/capture_vehicle_damage_fx.gd y tools/capture_explosion_jug232.gd (modos cerca, rts34, rts60, lejos, fuego).
Implementado y validado:
- VehicleDamageModel.invulnerable: calcula y dibuja todo (marcas, chispas, perforación, salida) sin aplicar daño, fuego, cook-off, explosión ni oruga cortada (también la onda en vehicle_blast_damage); el panel informa lo que habría pasado; «Reparar todo» borra marcas (clear_marks) (D489);
- ExplosionService.detonate(..., on_metal) conserva daño y omite ExplosionEffect y smoke.add_blast; lo usan el HEI del panel, el M242 contra vehículos y la explosión del vehículo (una sola explosión dibujada) (D489, D490);
- HEI contra metal: bola naranja saturada 2,4·√(cal/25) m 0,2 s con 4 lenguas, 220 chispas finas, 40 gruesas, 12 glóbulos fundidos (2 en 12,7 API) en arco con estelita, algunos pegados ardiendo 2–4 s; bocanada gris 1,4 → 0,3 (D489);
- llamas con ruido Perlin 3D propio de 4 octavas y deformación, lenguas que se deshacen, gradiente de temperatura y tope suave; 5 llamas por fuego y 20 brasas/s (D490);
- humo del incendio 10 → 4/s por fuego y columna sostenida por inyecciones de solo calor a 3/7/11/15 m que siguen el viento con ondulación (D490);
- bola de explosión naranja-amarilla con bolsones de hollín (fuego o hollín, sin mezcla), hollín y hongo después de 0,9 s (D490);
- torreta: sube 2–4 m y cae a 3–5 m del casco, apoyada por sus vértices alineados con el suelo (nunca flota), también en ladera de 12° (D490);
- primera explosión sin el tirón de ~495 ms (era la compilación del ExplosionEffect viejo).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: HEI 1,42 ms por llamada; ráfaga 25 mm 2,93 ms/cuadro; dev_explode 53 ms; pico 1.ª explosión 8,6–9,1 ms; sostenido ardiendo 3,65 ms/cuadro (antes 4,55).
Evidencia: docs/tareas/JUG-233.md, JUG-234.md; logs/jug233/{antes,despues}/, logs/jug234/{antes,despues}/.
Limitaciones conocidas:
- la columna de humo no pasa del techo del volumen de fluido (~24 m) y arriba se diluye;
- llamas con marcha de 26 pasos: algo de grano muy de cerca; casco quemado se ve gris claro bajo la luz del fuego;
- estelas de glóbulos solo si hay volumen de humo activo; chispas solo chocan con el plano del suelo;
- colisión de la torreta sigue en el casco; tripulantes pendientes.
Decisiones nuevas: D489–D490.
Próximo incremento concreto: lo que pida el usuario tras probar; luego tripulantes.
Punto de reanudación y archivos relevantes: game/effects/{vehicle_damage_effects.gd,armor_impact_fx.gd,impact_fireball.gdshader,vehicle_flame.gdshader,vehicle_wreck_fx.gd}; game/combat/explosion_service.gd; game/units/vehicles/{vehicle_damage_model,vehicle_blast_damage,vehicle_projectiles}.gd; content/maps/labs/lab_vehicle.gd; tests/suites/{test_vehicle_effects,test_vehicle_explosion}.gd.
```

## Avance histórico — impactos por tipo de munición (JUG-231) y explosión del Bradley por fases con torreta que vuela (JUG-232), D484–D488, 10/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), daño y efectos. Hechas JUG-231 y JUG-232. Pendiente anotado por el usuario: «luego seguimos con los tripulantes».
Última entrega comprobada: verificadas aparte con la caché de clases limpia: vehicle_explosion, vehicle_effects, vehicle_damage, vehicles, vehicle_hull_smoke, blast_effects, explosions, wounds, lab_field, lab_combat, boot 608/608 (logs/jug232/verif_main.log); agentes 393/393 (logs/jug231/tests_suites_1.log) y 443/443 (logs/jug232/t_suites.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)» (armas 4–9 y 0, clic sobre el Bradley; botón Explotar); capturas: tools/capture_vehicle_damage_fx.gd (modos tipos, costo, medida) y tools/capture_explosion_jug232.gd.
Implementado y validado:
- impactos por tipo (ArmorImpactFx): 12,7 API chispa naranja ~50 chispas y polvillo; 25 HEI bola con forma ~2 m, 140 chispas finas, 32 incendiarias, 14 esquirlas y bocanada gris en el fluido; APDS/30 mm chispazo frío y 190–230 chispas en cono, chorro por la salida; rebote rasante con trazador que sigue; RPG bola grande y chorro hacia adentro; chispas finas y gruesas que se enfrían blanco→rojo, caen en arco y rebotan en el plano del suelo (un rayo por impacto); vehicle_damage_model pasa profile.kind (D484);
- M242 contra un vehículo con modelo de daño ya no dibuja ShellImpactEffect encima (una sola bola);
- explosión del vehículo: bola de fuego de 9–22 m (Lihou, +30 kg combustible/munición), onda de choque refractiva y anillo de polvo, luz de 50 m, chorros por aro/escotillas/puerta, 12 s de cook-off con trazadoras, hongo irregular, 14 restos con forma (ruedas, oruga, faldones, tapas) (D485);
- torreta: vuela el 35 % (sube ~10 m girando, cae a 8–15 m y arde), si no queda torcida sobre el aro; solo dibujo (D486);
- casco destruido arde fuerte 90 s y luego bajo hasta reparar; dev_restore limpia todo (D487).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: impacto 0,4–1,9 ms por llamada; ráfaga 25 mm 2,87 ms/cuadro (antes 3,5); 2.ª explosión pico 7,5 ms (antes 21,4); casco ardiendo sostenido 4,55 ms/cuadro (antes 3,75). Primera explosión sigue con pico ~495 ms por compilación de pipelines (ya existía).
Evidencia: docs/tareas/JUG-231.md, JUG-232.md; logs/jug231/{antes,despues}/, logs/jug232/{antes,despues}/.
Limitaciones conocidas:
- chispas solo chocan con el plano del suelo (no con el casco ni casas); bola del impacto es un cuadrado con ruido; humo de HEI seguidos forma bruma; luces breves de color fijo;
- colisión de la torreta queda en el casco aunque el dibujo vuele; la copia pierde las marcas; sin viento el humo se acumula en el techo del fluido (bruma a 8–15 s a 34 m); la bola de explosión de cerca se ve muy blanca al inicio; ExplosionService dibuja además su explosión de 2 kg; torreta que vuela en Bradley no documentada (35 % elegido);
- pico de ~495 ms en la primera explosión de la sesión (compilación de shaders);
- tripulantes pendientes.
Decisiones nuevas: D484–D488.
Próximo incremento concreto: lo que pida el usuario tras probar; luego tripulantes.
Punto de reanudación y archivos relevantes: game/effects/{vehicle_damage_effects.gd,armor_impact_fx.gd,impact_fireball.gdshader,vehicle_wreck_fx.gd,explosion_shock.gdshader,vehicle_flame.gdshader,smoke_fluid.gd,ejecta_streaks.gd,streak.gdshader,photo_flash.gdshader,shell_impact_effect.gd}; game/units/vehicles/{vehicle_damage_model,vehicle_projectiles}.gd; tests/suites/{test_vehicle_effects,test_vehicle_explosion}.gd.
```

## Avance histórico — impactos visibles con destello y chisperío, hongo y restos (JUG-229); atravesar, panel de pruebas de impacto y RPG-7 (JUG-230), D479–D483, 10/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), daño. Hechas JUG-229 y JUG-230. Pendiente anotado por el usuario: «luego seguimos con los tripulantes».
Última entrega comprobada: verificadas aparte: vehicles, vehicle_damage, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, wounds, lab_field, lab_combat, lab_orders, boot 632/632 (logs/jug230/verif_main.log), después de poner presupuesto a SolidField en lab_vehicle.gd; agentes 99/99 (logs/jug229/pruebas.log) y 492/492 (logs/jug230/tests_suites_final.log); capturas logs/jug229/despues/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos → «Pruebas de impacto (I)»: armas 4–9 y 0 (fusil, 12,7, 25 HEI-T, 25 APDS-T, 30 mm, RPG-7 PG-7VL, PG-7V), clic izquierdo sobre el vehículo dispara ahí (mantener = ráfaga), tirador a 50/100/150/200 m o desde la cámara, viento 0/4/8 m/s, ver de cerca, fuego, munición, explotar, reparar todo (DEV), nuevo Bradley; tools/capture_vehicle_damage_fx.gd.
Implementado y validado:
- marcas legibles desde RTS: agujero con anillo de pintura saltada y aureola de hollín (lado 0,018 m por mm), rayones de 0,55–0,8 m, quemadura con picaduras; se ven hasta 130 m; impacto detenido se dibuja solo (auto_impacts) (D479);
- destello tipo flash de foto de 3 cuadros a pantalla completa con luz breve; chisperío de 40 (12,7) a 220 (25 mm) chispas sin choques; humo del agujero 4 s; HEAT con fogonazo, chorro, metal fundido y humo; humo del incendio 16 → 10 por segundo (D479);
- explosión de vehículo con hongo en el fluido (sombrero ~13 m con 12 kg) y hasta 16 pedazos balísticos propios, 40 % encendidos; las chapas grandes empujan el humo como cuerpos de un cuadro del fluido (D480);
- atravesar: con penetración sobrante se calcula la chapa de salida (segundo agujero, exit_spall, daño en la placa de salida) (D481);
- RPG-7 (PG-7VL 500 mm, PG-7V 260 mm): 115 m/s, motor a ~11 m hasta ~295 m/s, gravedad y resistencia, se curva hacia el viento cruzado, autodestrucción 4,5 s, espoleta falla rasante (60–70° probable, >70° siempre), chorro HEAT por la línea del tiro con cono estrecho, más fuego, sobrepresión y salida; cabeza estalla por ExplosionService; contrachorro hiere hasta 6 m, derriba 12 m, aturde 30 m en cono de 70° y vuelve con pared a <2 m (D482);
- panel de pruebas de impacto en el laboratorio de vehículos; Ctrl/Alt + clic derecho apunta a otros vehículos; presupuesto de SolidField en lab_vehicle (sin pico de 500 ms) (D483).
Implementado sin validar:
- prueba a mano del usuario con el panel; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: ráfaga 12,7 1,58 ms/cuadro; ráfaga 25 mm 3,5 ms/cuadro (1,5 ms del volumen de humo); explosión con hongo 3,9 ms; RPG impacto completo 9–12 ms (evento raro), vuelo 30–50 µs por paso.
Evidencia: docs/tareas/JUG-229.md, JUG-230.md; logs/jug229/, logs/jug230/.
Limitaciones conocidas:
- un agujero de 12,7 a 50 m mide 3–4 px; las chispas atraviesan el suelo; humo del agujero de 12,7 solo si ya hay volumen; pedazos solo chocan con capa 1 y no hacen daño;
- sin IA de soldado con RPG (siguiente paso), sin placas BRAT, cohete sin estela de humo, contrachorro sin polvo; salida solo por una chapa y sus esquirlas no hieren afuera;
- ángulo de falla de espoleta y eficacias contra HEAT estimados;
- tripulantes pendientes (manos propias, verse sentados, variante roja).
Decisiones nuevas: D479–D483.
Próximo incremento concreto: lo que pida el usuario tras probar; luego tripulantes.
Punto de reanudación y archivos relevantes: game/effects/{vehicle_damage_effects.gd,photo_flash.gdshader,streak.gdshader,ejecta_streaks.gd,smoke_volumes.gd}; game/combat/{rocket_definition,rocket_projectiles,explosive_definition}.gd; game/units/vehicles/{vehicle_damage_model,vehicle_damage_layout,armor_penetration}.gd; content/definitions/{vehicles/armor/ammo_pg7*.tres,weapons/explosive_pg7*.tres,weapons/rocket_pg7*.tres}; content/maps/labs/lab_vehicle.gd; tests/suites/{test_vehicle_damage,test_vehicle_effects}.gd; tools/capture_vehicle_damage_fx.gd.
```

## Avance histórico — reparaciones en segundos (D476) y tripulante azul con cintas amarillas y ropa verde (JUG-228), D476–D478, 10/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), tripulación. Hecha JUG-228; ajuste de tiempos de reparación.
Última entrega comprobada: verificadas aparte: vehicles, vehicle_damage, vehicle_effects, merged_body, shared_animation_library, wounds, lab_field, boot 430/430 (logs/jug228/verif_main.log); agente 371/371 (logs/jug228/tests.log), import sin errores; capturas logs/jug228/captures/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (P evacuar: conductor, artillero y jefe bajan con el uniforme de tripulante); modelo: blender --background --python tools/prepare_crew_blue.py; capturas: tools/capture_crew_blue.gd.
Implementado y validado:
- tiempos de reparación: los minutos reales pasan a segundos de juego: oruga cortada 25 s, dañada hasta 10 s, aro de torreta en taller 30 s (D476);
- crew_blue.glb desde «SE Gunner Late» (KojfDiscord, CC-BY-4.0): pesado al esqueleto InfantryRig del soldado azul (mismas animaciones), 11 598 triángulos, 1 atlas; overol verde militar, cintas amarillas en ambos brazos y muslo izquierdo (pintadas en la textura); origen en assets/characters/crew_blue_origen.cfg (D477);
- SoldierVisual.set_body_variant(BODY_VARIANT_CREW) cambia las mallas en tiempo de juego; VehicleCrew.mount lo aplica a conductor, artillero y jefe del bando azul; pasajeros siguen con el soldado azul (D478).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-228.md; logs/jug228/.
Limitaciones conocidas:
- las manos del tripulante son las del soldado azul (licencia sin aclarar, D146/D148): solo prototipo local;
- hombros algo cuadrados al apuntar; restos chicos de amarillo en piezas de la manga; sin variante roja; sentados no se ven; sin prueba automática del cambio de uniforme.
Decisiones nuevas: D476–D478.
Próximo incremento concreto: lo que pida el usuario tras probar.
Punto de reanudación y archivos relevantes: tools/prepare_crew_blue.py; assets/characters/{crew_blue.glb,crew_blue_origen.cfg,README.md}; game/units/soldier_visual.gd; game/units/vehicles/{vehicle_crew,vehicle_definition}.gd; content/definitions/vehicles/bradley_m3a3.tres.
```

## Avance histórico — daño por punto del Bradley (blindaje por ángulo, esquirlas, piezas, tripulación, evacuación, reparación) (JUG-226) y efectos de daño de vehículos (chispas, marcas, fuego con humo negro, deflagración, explosión, quemado) (JUG-227), D470–D475, 09/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), daño. Hechas JUG-226 y JUG-227.
Última entrega comprobada: verificadas aparte: vehicles, vehicle_damage, vehicle_effects, vehicle_hull_smoke, blast_effects, explosions, wounds, lab_field, lab_orders, lab_combat, lab_suppression, wall_fire, cover_front, sim_equivalence, integrated_gameplay, boot 707/707 (logs/jug226/verif_main.log); agentes 463/463 (logs/jug226/tests3.log) y 88/88 (logs/jug227/pruebas.log); capturas de efectos en logs/jug227/despues/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (tirador de prueba: 4 fusil, 5 12,7, 6 25 HEI-T, 7 25 APDS-T, 8 30 mm; Z o Alt+clic dispara; X explosión; P evacuar; R reparar oruga; Mayús+R sano al instante solo DEV; taller = recuadro amarillo); juego principal: P evacuar; tools/capture_vehicle_damage_fx.gd.
Implementado y validado:
- cada impacto se resuelve en su punto: pieza externa (eslabón, rueda, antena, faro, lanzahumos, placa) y luego blindaje de la región por ángulo (t/cos θ, rebote por ángulo y calibre); si perfora, núcleo + cono de esquirlas de 25° (≤16 rayos analíticos contra volúmenes simples) que dañan solo lo que tocan (D470);
- piezas internas ubicadas como en el Bradley real: motor, transmisión, tanques, munición lista y estibada, aro de torreta, conductor, artillero, comandante y 8 pasajeros (soldados reales sentados, heridas por DamageService/HealthComponent); efectos en TrackedVehicle (potencia, velocidad, torreta trabada, sin artillero no dispara, conductor fuera → se detiene hasta cambio de puesto 8 s) (D471);
- fuego: extintor de halón de 3 botellas; si sobrevive crece y alcanza la munición a 40 s; munición tocada → fuego y a ~2 s deflagración por las escotillas, vehículo destruido, 35 % estalla (D472);
- balas de los soldados ahora pegan en vehículos (LineOfFire.SHOT_MASK incluye capas 8 y 10) (D470);
- evacuación con P o botón (rampa para pasajeros, escotillas para tripulantes; cancelable; automática con fuego o deflagración); reparación solo de orugas en el campo (cortada 1500 s, dañada hasta 600 s, quieto) y aro de torreta en taller (1800 s); Mayús+R solo DEV (D473);
- efectos (solo dibujo, VehicleDamageEffects, un nodo por mapa): rebotes y perforaciones con chispas, marcas Decal (rayón, agujero, quemadura; tope 32 por vehículo, 160 total), fuego con llamas por rayos en ruido 3D y humo negro en el fluido (add_hot_smoke), deflagración tipo soplete por escotillas, explosión de vehículo con bola de fuego y hollín, casco quemado por material_overlay; topes de luces 4 + 2 (D474, D475).
Implementado sin validar:
- prueba a mano con teclado y ratón (las teclas se probaron llamando a las funciones); la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: fusil 76 µs, 12,7 191 µs, APDS ~1 ms, peor 2,6–3 ms por impacto con 11 ocupantes; modelo 34 µs por cuadro; dos vehículos ardiendo +2,3 ms GPU (1,6 ms es el volumen de humo); cook-off +2,3 ms.
Evidencia: docs/tareas/JUG-226.md, JUG-227.md; logs/jug226/, logs/jug227/.
Limitaciones conocidas:
- tiempos de reparación reales (25–30 min) a confirmar por el usuario; probabilidades de fuego, extintor y deflagración estimadas;
- geometría de daño aproximada (cajas y regiones medidas a mano; la chapa es el plano exterior de la región);
- soldados sentados no se ven; cambio de puesto sin animación; ruedas rotas no se ven rotas; vehículo destruido no se repara ni remolca;
- agujeros de calibre real casi invisibles a distancia de RTS; bola de fuego muy blanca unas décimas; restos encendidos sin estela; llamas siempre encima del humo; sin sonido;
- rayo de prueba vertical de 1500 m no tocaba nada en Jolt (se usa 500 m), sin investigar;
- modelo de tripulante en modelos_3d/soldados/ucraniano sin usar: licencia dudosa (parece extraído de War Thunder), figura fija sin esqueleto;
- rig.json se modificó sin copia previa (solo claves nuevas); vainas de vehicle_hull_smoke fallan a veces según el orden de suites.
Decisiones nuevas: D470–D475.
Próximo incremento concreto: lo que pida el usuario tras probar (modelo de tripulante, tiempos de reparación).
Punto de reanudación y archivos relevantes: game/units/vehicles/{armor_penetration,vehicle_damage_layout,vehicle_damage_model,vehicle_crew,vehicle_part_visuals,vehicle_workshop,tracked_vehicle,vehicle_blast_damage,vehicle_projectiles,vehicle_force}.gd; content/definitions/vehicles/armor/*.tres; game/combat/{fire_control,line_of_fire}.gd; game/effects/{vehicle_damage_effects.gd,vehicle_flame.gdshader,vehicle_burnt.gdshader,smoke_fluid.gd,smoke_volumes.gd}; assets/vehicles/blue/bradley_m3a3/rig.json; content/maps/labs/lab_vehicle.gd; tests/suites/{test_vehicle_damage,test_vehicle_effects}.gd.
```

## Avance histórico — rampa trasera del Bradley que baja hasta el suelo con un botón e interior con 8 asientos (JUG-225), D467–D469, 08/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley). Hecha JUG-225.
Última entrega comprobada: verificadas aparte: vehicles, vehicle_hull_smoke, blast_effects, explosions, lab_field, lab_orders, boot 416/416 (logs/jug225/verif_main.log); agente 352 con 1 fallo dependiente del orden (vaina sobre la torreta girada, −3,7 cm; la suite sola 55/55 dos veces), import sin errores (logs/jug225/import7.log); capturas logs/jug225/antes/ y logs/jug225/despues/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos (tecla B o botón «Bajar/Subir rampa (B)»); juego principal (B con el Bradley seleccionado); modelo: blender --background --python tools/build_bradley_ramp_interior.py; capturas: tools/capture_bradley_ramp.gd.
Implementado y validado:
- modelo: rampa como nodo Hull/Ramp con pivote en la bisagra (enderezada 1,01°), forro interior con puerta de personal dibujada; hueco en la chapa trasera con marco; compartimento Hull/Interior + InteriorCeiling (940 triángulos), verde espuma de mar, 8 asientos, latas y estantes; respaldo en backup_jug225_2026-12-08/; origen.cfg actualizado (D467);
- VehicleRamp: cerrada/bajando/abierta/subiendo, open/close/toggle (a mitad invierte), baja 6 s y sube 8 s (estimados), se detiene al tocar el suelo con rayos (llano 111°, escalón de 30 cm 97,3°), cuerpo de colisión aparte (capa 10) que sigue el ángulo, caja RampClosed tapa el hueco cerrada; el interior se oculta con la rampa cerrada (D467);
- con la rampa abajo no se anda: pedir marcha o giro la sube sola y hasta cerrar va a 5 km/h (D468);
- tecla B (R ya está usada) en laboratorio y juego principal, botón y renglón en el panel; passenger_capacity 8, 8 asientos y exit_point en rig.json; los soldados todavía no suben (D469).
Implementado sin validar:
- prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-225.md; logs/jug225/.
Limitaciones conocidas:
- soldados no suben ni bajan (tarea aparte); sin sonido de rampa; la puerta de personal no se abre;
- tiempos de rampa estimados (sin cifra publicada); caja de rampa rígida (en escalón apoya solo en el borde);
- asientos y latas casi negros; jambas en celdas libres de colisión; quedan PNG del atlas viejo en la carpeta del asset;
- falla intermitente de la vaina sobre la torreta girada cuando corre detrás de otras suites (ya visto en JUG-216).
Decisiones nuevas: D467–D469.
Próximo incremento concreto: lo que pida el usuario (probable: soldados que suben y bajan por la rampa).
Punto de reanudación y archivos relevantes: tools/build_bradley_ramp_interior.py; assets/vehicles/blue/bradley_m3a3/{bradley_m3a3.glb,rig.json,origen.cfg}; game/units/vehicles/{vehicle_ramp,tracked_vehicle,vehicle_rig,vehicle_hull_shape,vehicle_definition,vehicle_force}.gd; content/definitions/vehicles/bradley_m3a3.tres; game/ui/command_input.gd; content/maps/labs/lab_vehicle.gd; tests/suites/test_vehicles.gd; tools/capture_bradley_ramp.gd.
```

## Avance histórico — disparo realista del M242: trazador desde la boca, fogonazo en cruz, humo de gases en el fluido, polvo e impacto HEI-T con chispas (JUG-224), D462–D466, 08/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley), disparo del M242. Hecha JUG-224.
Última entrega comprobada: verificadas aparte: vehicles, vehicle_hull_smoke, blast_effects, explosions, entry_support, wounds, lab_field, lab_perception, boot 371/371 (logs/jug224/verif_main.log); agente 253/253 (logs/jug224/pruebas.log); capturas antes/después en logs/jug224/antes/ y logs/jug224/despues/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de vehículos; tools/capture_bradley_shot.gd -- <carpeta> [medida] [sin|sin_humo|sin_impacto] con --resolution 1600x900 --fixed-fps 60.
Implementado y validado:
- trazador que crece desde la boca (hasta 12 m) y nunca se dibuja detrás; cabeza interpolada; boca a <5 cm de la punta del tubo visible (D462);
- fogonazo de 2 cuadros (núcleo, cono de ~1,15 m, cuatro lóbulos en cruz, luz); humo de gases en el fluido: chorro adelante 0,4–7,2 m, cruz alrededor de la boca, hilo que baja; polvo del suelo si la boca está a <3,5 m; se acumula en ráfaga; a >140 m de la cámara no abre volumen nuevo (D463);
- vehículo en el fluido como 3 cápsulas (dos de casco, una de torreta que gira); onda de boca 32 → 18 m/s (D464);
- impacto 25 mm HEI-T: destello de ~3,4 m con 18 rayos 70 ms y luz, 120 chispas que rebotan y se enfrían, dibujadas encima del humo, sin nodos por chispa (D465);
- un volumen de fluido recién colocado no se dibuja hasta su primer paso (antes oscurecía el suelo 1–2 cuadros) (D466).
Implementado sin validar:
- mirada y prueba a mano del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo con ráfaga de 200/min: cuadro 4,05 → 6,5–6,8 ms (humo de boca +2,0 ms por un segundo volumen; destello y chispas +0,4–0,6 ms).
Evidencia: docs/tareas/JUG-224.md; logs/jug224/.
Limitaciones conocidas:
- costo de ráfaga algo por encima de lo previsto (+2,5–2,8 ms), casi todo por el segundo volumen;
- rejilla de 0,5 m: la cruz se ve de costado; desde atrás parece más nube; el chorro de los primeros cuadros tiene puntas algo romas;
- sin GPU no hay humo de boca; las chispas se ven a través de humo espeso; el humo de la explosión de impacto sigue siendo el de ExplosionService (tono durazno);
- composición incendiaria del M792 no publicada (destello estimado); sin impacto M791;
- tools/probe_smoke_mass.gd mide la cápsula vieja.
Decisiones nuevas: D462–D466.
Próximo incremento concreto: lo que pida el usuario tras probar.
Punto de reanudación y archivos relevantes: game/units/vehicles/{vehicle_projectiles,muzzle_effect}.gd; game/effects/{shell_impact_effect.gd,impact_flash.gdshader,muzzle_flash.gdshader,smoke_fluid.gd,smoke_volumes.gd,ejecta_streaks.gd}; content/maps/labs/lab_vehicle.gd; tests/suites/{test_vehicles,test_vehicle_hull_smoke}.gd; tools/capture_bradley_shot.gd.
```

## Avance histórico — cuerpos en el humo: apartan el humo sin borrarlo, quietos también son obstáculo, huecos llevados por el viento (JUG-223), D461, 07/12/2026

```text
Hito y tarjeta activos: humo (granadas y contramedidas de vehículos). Hecha JUG-223.
Última entrega comprobada: verificadas aparte: blast_effects, entry_support, vehicle_hull_smoke, wounds, vehicles, explosions, lab_field, lab_perception, boot 356/356 (logs/jug218/verif_223.log); agente 252/252 + 59/59 (logs/jug218/pruebas_jug223*.log); pares de capturas logs/jug218/l_par_apartar/, l_par_parado/; masa leída de GPU logs/jug218/masa_m_*.log.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tools/probe_smoke_mass.gd -- <carpeta> [quieto] [sin|sin_apartar]; tools/capture_smoke_wake.gd (modo parado, opción sin_apartar); tools/profile_smoke_bodies.gd [-- quietos].
Implementado y validado:
- el humo de las celdas que ocupa un cuerpo se reparte entre las celdas libres de alrededor (pasada MODE_BODY_PUSH, sin pasar de la densidad que había), el cuerpo refleja la difusión como el suelo; Bradley dando ~3 vueltas 60 s en la pluma: masa total dentro de +2 % / −3 % de la corrida sin vehículo (D461);
- vehículos y soldados en pie o agachados son obstáculo también quietos (velocidad 0); hasta 32 por volumen, primero los que se mueven y luego los más cercanos a la cámara; dentro de un Bradley parado queda 0 humo (D461);
- los huecos de SmokeService viajan con el viento como las nubes (D461).
Implementado sin validar:
- mirada del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: +0,1–0,15 ms de GPU por paso con un cuerpo en el volumen; 32 cuerpos 2,0–2,1 ms por paso.
Evidencia: docs/tareas/JUG-223.md; logs/jug218/.
Limitaciones conocidas:
- un cuerpo que aparece de golpe dentro del humo pierde el humo de su interior (~1 % de la pluma);
- la medida de masa es global con 1–2 % de ruido entre corridas.
Decisiones nuevas: D461.
Próximo incremento concreto: lo que pida el usuario tras mirar.
Punto de reanudación y archivos relevantes: game/effects/{smoke_fluid.glsl,smoke_fluid.gd,smoke_volumes.gd}; game/combat/smoke_service.gd; tests/suites/test_vehicle_hull_smoke.gd; tools/{probe_smoke_mass,capture_smoke_wake,profile_smoke_bodies}.gd.
```

## Avance histórico — fósforo blanco que arde menos (JUG-221); humo que se aparta, rodea y se arrastra detrás de vehículos y soldados, y onda de boca del cañón (JUG-222), D459–D460, 07/12/2026

```text
Hito y tarjeta activos: humo (granadas y contramedidas de vehículos). Hechas JUG-221 y JUG-222.
Última entrega comprobada: verificadas aparte: blast_effects, entry_support, vehicle_hull_smoke, wounds, vehicles, lab_field, lab_perception, explosions, boot 354/354 (logs/jug218/verif_222b.log); agente 243/243 + 66/66 (logs/jug218/pruebas_jug222b*.log); pares de capturas sin/con empuje en logs/jug218/k_par/; fósforo después en logs/jug218/j221_wp/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tools/capture_smoke_wake.gd -- <carpeta> <pluma|fosforo|canon|soldado> [sin]; tools/side_by_side.gd; tools/profile_smoke_bodies.gd.
Implementado y validado:
- fósforo: cada pedazo arde 6–18 s (antes 30–80), nube del aire 15 s; la cortina tapa a 3 y ~12 s y deja de tapar a ~35 s (antes ~96 s); estimación de diseño, sin dato publicado por fragmento (D459);
- cuerpos que se mueven a más de 0,3 m/s dentro de un volumen son obstáculos sólidos móviles en el fluido (cápsulas con su velocidad como pared móvil, hasta 32 por volumen; vehículo 6,6 × 3,2 × 3 m, soldado 1,1 m de ancho de 0,45 a 1,4 m): el humo espeso se aparta, rodea el cuerpo, adentro no hay humo y al salir queda una estela con remolinos 2,5 s que se cierra en 2–4 s; costo dentro del ruido con 32 cuerpos (D460);
- onda de boca del cañón: empuje radial y chorro hacia adelante ~10 m durante 0,35 s (D460);
- SmokeService: un vehículo a más de 2 m/s en humo espeso deja huecos de 2,5 m que duran 3 s (como mucho la mitad del espesor de una línea de vista); los soldados no (D460).
Implementado sin validar:
- mirada del usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-221.md, JUG-222.md; logs/jug218/.
Limitaciones conocidas:
- la estela del soldado es chica (visible desde atrás a ~12 m); en la cortina de fósforo el túnel se ve desde atrás, poco de costado o desde arriba, y tarda más de 3 s en cerrarse;
- el humo dentro del cuerpo se borra (un vehículo que da vueltas mucho dentro de una nube la adelgaza); un cuerpo quieto no aparta el humo;
- los fusiles no empujan el humo; los huecos de SmokeService son esferas que no siguen al viento.
Decisiones nuevas: D459, D460.
Próximo incremento concreto: lo que pida el usuario tras mirar.
Punto de reanudación y archivos relevantes: game/effects/{smoke_fluid.glsl,smoke_fluid.gd,smoke_volumes.gd}; game/combat/smoke_service.gd; game/units/vehicles/tracked_vehicle.gd (set_smoke_services); content/definitions/vehicles/m257_smoke_m76.tres; content/maps/labs/lab.gd; tests/suites/test_vehicle_hull_smoke.gd.
```

## Avance histórico — humo de granada y de fósforo blanco sin aspecto de algodón ni almohada (JUG-220), D458, 07/12/2026

```text
Hito y tarjeta activos: humo (granadas y contramedidas de vehículos). Hecha JUG-220.
Última entrega comprobada: verificadas aparte: blast_effects, entry_support, vehicle_hull_smoke, wounds, vehicles 237/237 (logs/jug218/verif_220.log); agente 75/75 (logs/jug218/pruebas_jug220.log); capturas logs/jug218/j220final/, j220final_s2/, j220_wp_final/ (antes: it16s1/, it17/, wp_final/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: tools/capture_smoke_plume.gd, tools/capture_wp_smoke.gd, tools/profile_smoke.gd -- grenade.
Implementado y validado:
- humo blanco espeso dibujado con rulos de ruido turbulento de 4 tamaños que recortan la densidad (sin esferas de coliflor), borde angosto e irregular, luz propia por rulo; extinción 1,6, billow_body 1,2 (D458);
- cerca del bote (se apaga de 6 a 15 m): vorticidad 1,4, remolinos de 2–3 m, la columna puede subir hasta 3,5 m, chorro más vertical; la cola no cambia y lo que tapa la vista es idéntico (D458);
- fósforo blanco: más blanco y transparente, mechones fibrosos que cuelgan de las estelas, bocanada del estallido más chica, estelas brillantes curvas de 0,3 s por pedazo y fogonazo de 0,3 s por estallido; a los 3–10 s velo blanco deshilachado (D458).
Implementado sin validar:
- mirada del usuario (en especial la cola de la granada: el fluido tiene algo más de humo aunque se ve igual de costado); la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo GPU con 3 granadas: cerca 2,44 → 3,35 ms, 25 m 2,11 → 2,56 ms, 60 m 1,10 → 1,24 ms; fósforo medio 4,4 ms, peor 6,8 ms.
Evidencia: docs/tareas/JUG-220.md; logs/jug218/.
Limitaciones conocidas:
- de cerca la granada todavía se ve algo lisa y corrida en mechones; a ~45 m de costado hay rayado fibroso a lo largo del flujo;
- explosiones y granada siguen usando ramas distintas del dibujo;
- con el cielo gris del laboratorio el fósforo se ve algo gris abajo; el fósforo no hace daño.
Decisiones nuevas: D458.
Próximo incremento concreto: lo que pida el usuario tras mirar el humo.
Punto de reanudación y archivos relevantes: game/effects/{smoke_volume.gdshader,smoke_fluid.glsl,smoke_fluid.gd,smoke_volumes.gd,white_phosphorus_visual.gd}; game/units/vehicles/vehicle_smoke_launcher.gd.
```

## Avance histórico — pluma de humo realista de la granada de mano con viento que gira (JUG-218); fósforo blanco en la pantalla del Bradley (JUG-219), D456–D457, 07/12/2026

```text
Hito y tarjeta activos: humo (granadas y contramedidas de vehículos). Hechas JUG-218 y JUG-219.
Última entrega comprobada: verificadas aparte: blast_effects, entry_support, vehicle_hull_smoke, wounds, vehicles, boot, lab_orders 325/325 (logs/jug218/verif_main.log); import sin errores (logs/jug218/import_verif.log); agente: 75/75 (logs/jug218/pruebas_final.log); capturas en logs/jug218/{antes,it16s1,it16s2,it17,wp_final,wp_it3}/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: capturas: Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_smoke_plume.gd y res://tools/capture_wp_smoke.gd; laboratorio de vehículos (G).
Implementado y validado:
- SmokeWind: viento del humo que gira despacio (±18° en 70 s, ±7° en 19 s, ráfagas ±18 %), función pura del reloj de simulación y una semilla, compartida por la vista (SmokeService) y el dibujo (SmokeFluid) (D456);
- granada de mano: chorro fuerte, pluma pesada y baja (2,8 m junto al bote, 7–9 m en la cola) en cuña, ~40 m por tramos (12,9 / 28,8 / 32,7 / 39,7 m a 5 / 15 / 30 / 60 s), cola que se curva con el viento, gris beige con sombra propia, chispas en la boca; dura 60 s; SmokeService la modela con tramos que viajan con el viento (tapa a 5, 15 y 25 m, no a 35 ni 45 m) (D456);
- Bradley: granadas de fósforo blanco; 10 pedazos encendidos por granada (80) que caen en arco con estela de humo, arden 30–80 s en el suelo con llama y luz (hasta 12 luces), focos a menos de 5 m juntos, cada foco con la pluma pesada y su nube de SmokeService; corta la vista a los 3 y 30 s; a los 96 s se apagó todo (D457).
Implementado sin validar:
- mirada del usuario sobre el aspecto; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Umbrales cambiados: densidad final del tramo 30–40 m 0,08 → 0,05 y solape 1 → 0,5 m; «baja junto al bote» mide a 4,5 m.
Evidencia: docs/tareas/JUG-218.md, JUG-219.md; logs/jug218/.
Limitaciones conocidas:
- los pedazos de fósforo en el aire se ven como trazos chicos, menos brillantes que en la foto del usuario; el humo de fósforo sale gris (comparte el color cálido de la granada);
- de muy cerca (2–3 m) el humo se ve liso (rejilla de 0,5 m); con el viento muy girado parte de la pluma sale del volumen de 48 m;
- la bocanada en el aire y el humo de motor son cajas que el viento corre enteras;
- el fósforo no hace daño; la percepción no separa visible de infrarrojo; en el atardecer el cielo no se oscurece.
Decisiones nuevas: D456, D457.
Próximo incremento concreto: lo que pida el usuario tras mirar el humo.
Punto de reanudación y archivos relevantes: game/combat/{smoke_wind,smoke_service}.gd; game/effects/{smoke_fluid.gd,smoke_fluid.glsl,smoke_volume.gdshader,smoke_volumes.gd,smoke_sparks.gd,white_phosphorus_visual.gd}; game/units/vehicles/{vehicle_smoke_launcher,vehicle_smoke_launcher_definition}.gd; content/definitions/vehicles/m257_smoke_m76.tres; tests/suites/{test_blast_effects,test_vehicle_hull_smoke}.gd; tools/{capture_smoke_plume,probe_smoke_plume,capture_wp_smoke}.gd.
```

## Avance histórico — colisión del casco desde el modelo, vainas que caen, pantalla de humo y menos deriva (JUG-216); rutas que esquivan, formación, HUD compacto y Bradley en el juego principal (JUG-217), D454–D455, 07/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley). Hechas JUG-216 y JUG-217.
Última entrega comprobada: verificadas aparte, después de cablear G/V: vehicles, vehicle_hull_smoke, lab_orders, gather, squads, boot, blast_effects, entry_support 350/350 (logs/jug216/verif_main.log); import sin errores (logs/jug216/import_final.log); capturas del humo con el laboratorio ya cableado en logs/jug216/capturas_final/; agentes: 215/215 (logs/jug216/suites_final.log), vehicles 163/163 (logs/jug217/suite_vehicles_5.log), lab_orders+gather+squads 84/84 (logs/jug217/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: Menú DEV → Laboratorios → Vehículos; juego principal: partida de un mapa del creador (Bradley A-VEH-1 detrás del primer punto azul).
Implementado y validado:
- colisión de arriba del casco y de la torreta sacada de las mallas (prismas convexos en rejilla de 0,2 m, nunca sobran por encima de lo visible; error mediano 12,3 → 0,5–0,8 cm); torreta en cuerpo cinemático aparte (capa 10); las vainas del glacis resbalan al suelo (40/40) y las de arriba viajan con el casco o la torreta (D454);
- pantalla de humo: 2 lanzadores M257, salva de 8 granadas M76 en abanico de 90° frente a la torreta, estallan a ~31 m y 4,5 m de alto, cortina de ~44 m que se espesa en 3 s y dura 45 s, tapa la vista (SmokeService) y se dibuja volumétrica (SmokeFluid); 8 + 8 de reserva, recarga 45 s; humo de motor con tope de 15 min; teclas G y V en el laboratorio y en el juego principal (D454);
- giro: 0,35 g y 24 °/s; deriva a 35 km/h 5,9° → 4,4°, radio 19,4 m (D454);
- navegación de vehículos en rejilla de 1 m con margen de 2,8 m, invalidada por cráteres, casas, trincheras y objetos; reintento (retrocede 4 m, bloquea la zona 60 s, recalcula) antes del atasco; pista de obstáculos en el laboratorio (D455);
- formación de llegada: 2 en línea a 20 m, 3 o más en cuña; ceden el paso a menos de 10 m (D455);
- HUD compacto con ayuda plegable (F1 o «?») y panel chico de selección (D455);
- juego principal: Bradley azul seleccionable con los gestos de los soldados (rectángulo mixto, clic der. ir, Mayús punto de paso, Alt+clic der. o clic sobre enemigo disparar, Espacio detener, G humo, V humo de motor) (D455).
Implementado sin validar:
- uso real con mouse y teclado; G/V del juego principal (VehicleForce.order_smoke/order_engine_smoke) no tienen prueba automática; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-216.md, JUG-217.md; logs/jug216/, logs/jug217/.
Limitaciones conocidas:
- la percepción no separa visible de térmico: el humo tapa toda la vista; sin sonido del lanzagranadas;
- la punta de la cortina puede abrir un hueco en el dibujo a los 10 s (la vista simulada no);
- estela de humo de motor tenue; proyectiles y selección ven un cilindro en la torreta, no su forma fina;
- la navegación no planea alrededor de otros vehículos (ceden el paso y recalculan); un solo margen para todos los vehículos; cada plan 30–60 ms, uno por paso de física;
- la formación es solo de llegada; sin IA de vehículos, sin soldados que monten, sin vehículos rojos.
Decisiones nuevas: D454, D455.
Próximo incremento concreto: lo que pida el usuario tras probar.
Punto de reanudación y archivos relevantes: game/units/vehicles/{tracked_vehicle,vehicle_hull_shape,vehicle_smoke_launcher,vehicle_smoke_launcher_definition,vehicle_driver,vehicle_navigation,vehicle_formation,vehicle_order_view,vehicle_force}.gd; content/definitions/vehicles/m257_smoke_m76.tres; content/maps/labs/lab_vehicle.gd; content/maps/play/map_lab.gd; game/ui/{selection_controller,command_input}.gd; tests/suites/{test_vehicles,test_vehicle_hull_smoke}.gd; tools/{capture_vehicle_hull,capture_vehicle_smoke,capture_vehicle_drive}.gd.
```

## Avance histórico — Bradley con controles de RTS, giro en marcha, conductor y artillero automáticos (JUG-215), D453, 07/12/2026

```text
Hito y tarjeta activos: vehículos (Bradley). Hecha JUG-215.
Última entrega comprobada: verificadas aparte: vehicles + boot 178/178 (logs/jug215/verif_main.log); agente: vehicles 132/132 (logs/jug215/suite_vehicles_final.log), import sin errores, laboratorio abierto 5 s sin errores; capturas en logs/jug215/capturas/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: Menú DEV → Laboratorios → Vehículos; medir giro: Godot --headless --fixed-fps 60 --path . --script res://tools/measure_vehicle_turn.gd.
Implementado y validado:
- giro en marcha: el giro pide velocidad de giro del casco (mín. de 30 °/s y 0,4 g / v) con lazo PI; parado gira en el lugar; pierde 15 % de velocidad con giro a fondo; potencia compartida con recuperación 85 % (HMPT-500); rampa de dirección aparte (6 m/s²). A 35 km/h: radio 16,4 m sin bajar de 26 km/h (antes 180 m) (D453);
- VehicleDriver: ir, puntos de paso en cola, detener; persecución pura, baja en curvas y esquinas, frena suave al llegar, gira en el lugar solo casi detenido, reversa a ≤25 m y >120°, atasco con señal a los 4 s (D453);
- VehicleGunner: disparar a un punto (1 tiro o ráfaga de 3), vuelve la torreta al frente a los 2 s (D453);
- laboratorio RTS: TacticalCamera (WASD/flechas, Q/E, rueda, clic central girar), clic izq. seleccionar con anillo y rectángulo, clic der. ir, Mayús+clic der. punto de paso con ruta, Espacio detener, Alt/Ctrl+clic der. disparar; C libre/siguiendo/artillero; sin manejo directo (D453).
Implementado sin validar:
- uso real con mouse y teclado por el usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-215.md; logs/jug215/ (medida_giro_antes/despues.log, medidas_test_vehicles.txt, capturas/).
Limitaciones conocidas:
- sin búsqueda de caminos: línea recta entre puntos; contra un obstáculo avisa atasco;
- en curva el casco deriva 3–6° (bajar max_lateral_accel_g a 0,35 si se ve raro);
- el HUD del laboratorio es grande; varios vehículos van en fila sin formación;
- los controles de vehículos no están en el juego principal (SelectionController y CommandInput solo conocen soldados).
Decisiones nuevas: D453.
Próximo incremento concreto: lo que pida el usuario tras probar (propuestas: rutas que esquivan obstáculos, vehículos en el juego principal, fogonazo y humo, siguiente vehículo azul).
Punto de reanudación y archivos relevantes: game/units/vehicles/{tracked_vehicle,vehicle_driver,vehicle_gunner,vehicle_definition,vehicle_state}.gd; content/maps/labs/lab_vehicle.gd; tests/suites/test_vehicles.gd; tools/{measure_vehicle_turn,capture_vehicle_drive}.gd.
```

## Avance histórico — Bradley M3A3: modelo (JUG-210), laboratorio de vehículos con suspensión y orugas que se cortan (JUG-211), menos balanceo, M242 con retroceso y vainas (JUG-214); sonido aparte (JUG-212, JUG-213), D448–D452, 07/12/2026

```text
Hito y tarjeta activos: vehículos, empezando por el bando azul (Bradley low poly). Hechos JUG-210, JUG-211, JUG-214; sonido JUG-212 y JUG-213.
Última entrega comprobada: verificadas aparte: boot, indirect_fire, map_editor, sound (sound, lab, tune, editor, variants, dsp), vehicles 805/805 (logs/jug210-214/verif_main.log); agentes: test_vehicles 91/91, test_boot 47/47 (logs/jug214/), sound+dsp+boot 210/210 (logs/jug212/), sound_editor 245/245 y sound_tune 116/116 (logs/jug213/). El artista corrió la suite completa con otros agentes editando: 38 fallos ajenos a sus modelos (soldados, destrucción, vehículos a medio hacer; logs/jug210/tests_full.log); falta que el usuario la corra.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú DEV → Laboratorios → «Vehículos» (content/maps/labs/lab_vehicle.tscn).
Implementado y validado:
- modelo assets/vehicles/blue/bradley_m3a3/ (escala real, nodos Hull/Turret/Gun/GunBarrel/ruedas, 25 llamadas de dibujo, eslabón, vaina 25 mm, rig.json, origen.cfg CC-BY-4.0 SIpriv; original intacto) (D448);
- TrackedVehicle: RigidBody3D de Jolt de 30 t, suspensión independiente por rueda, tracción por oruga, torreta 360° y cañón −20/+65 con depresión por giro de la tabla del rig, cinta de 85 eslabones en MultiMesh, rotura por distancia escalada: eslabones rígidos con bisagras que caen y se asientan, sin tracción de ese lado, reparar (D449);
- menos balanceo (cabeceo 1,70° al frenar desde 42 km/h, 0,39° al arrancar), M242 tiro a tiro/100/200 por minuto, retroceso del caño 2,5 cm con impulso real 267 N·s, trazadores y HEI con ExplosionService, vainas que salen arriba a la izquierda del mantelete, rebotan y quedan (tope 300) (D452);
- sonido: color por tirador en caché, robo con fundido de 40 ms, fundidos con pausa (D450); laboratorio: revisión guardada, pestañas en Ajustar, historial de lotes, duración, versiones de fichas en la Papelera, reemplazar varios (D451).
Implementado sin validar:
- manejo, disparo y sonido a mano por el usuario; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Costo: 1 vehículo 0,13 ms de física y 0,28 ms de tren de rodaje por cuadro; 4 vehículos 0,45/1,09 ms; ráfaga a 200/min 0,067 ms de proyectiles y vainas.
Evidencia: docs/tareas/JUG-210.md … JUG-214.md; logs/jug210/ … logs/jug214/, logs/jug210-214/.
Limitaciones conocidas:
- fogonazo (disco plano con luz fuerte), humo de bocanadas y trazador fino: provisionales;
- sin munición finita, APDS, penetración ni daño al casco; sin IA de conducción, navegación ni cobertura de vehículos;
- eslabones cortados que quedan sobre las ruedas viajan con el vehículo; faldones tapan casi toda la cinta;
- cubos de suspensión fijos al casco; eslabón sin diente guía;
- capas físicas 8 (vehículos) y 9 (eslabones y vainas) sin nombre en project.godot.
Decisiones nuevas: D448, D449, D450, D451, D452.
Próximo incremento concreto: lo que pida el usuario tras manejarlo (ideas: fogonazo y humo volumétrico, daño al casco, resto de vehículos azules).
Punto de reanudación y archivos relevantes: game/units/vehicles/*; content/definitions/vehicles/*; content/maps/labs/lab_vehicle.*; assets/vehicles/blue/bradley_m3a3/*; tools/{prepare_bradley_m3a3.py,capture_bradley_m3a3.gd,capture_vehicles.gd,capture_vehicle_gun.gd}; tests/suites/test_vehicles.gd.
```

## Avance histórico — herramientas de revisión del laboratorio (JUG-207), ecualizador/estirar/tono/espectro/calidad (JUG-208), firma por tirador, ráfagas y andanada completa (JUG-209), D445–D447, 03/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos JUG-207, JUG-208 y JUG-209: no quedan ideas propuestas pendientes.
Última entrega comprobada: verificadas aparte: boot, indirect_fire, map_editor, sound, sound_lab, sound_tune, sound_editor, sound_variants, sound_dsp 669/669 (logs/jug207-209/verif_main.log); agentes: sound_editor 209/209, sound_tune 116/116 (logs/jug207/), dsp+variants+boot 122/122 (logs/jug208/), sound+lab+boot+indirect_fire 212/212 (logs/jug209/); capturas 1920 en logs/jug207/capturas/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de sonido (menú DEV) → Biblioteca, Editor, Ajustar; escuchar: Godot --path . --script res://tools/listen_sound_bursts.gd (unos 75 s).
Implementado y validado:
- Biblioteca: columnas Volumen (frente a la mediana de la capa) y Revisión, filtros saturados/avisos/favoritos, estrella y nota (_versiones/notas.json), selección múltiple y «Aplicar a los elegidos» (igualar, bordes, fundido, mono, ecualizar) con un Deshacer por ficha, versiones anteriores por archivo (D445);
- Editor: «Escuchar antes» en cada efecto, ecualizador, velocidad sin cambiar el tono, tono sin cambiar el largo, vista Espectro, avisos de calidad con salto al punto, volumen comparado con «Igualar al resto de la capa» (D445);
- SoundDsp (equalize, time_stretch WSOLA con golpes intactos, pitch_shift con antialias), SoundSpectrum (FFT propia, bins logarítmicos), SoundQuality (10 avisos) (D446);
- firma por tirador (shooter_signature: ±0,5 st, ±1 dB, grupo preferido de grabaciones, por hash del entity_id), ráfagas que apagan la cola y el eco del disparo anterior del mismo tirador en 45 ms al llegar el siguiente, robo de colas en VoicePool: la andanada del Grad suena 12/12; perillas en Ajustar (D447).
Implementado sin validar:
- escucha del usuario (firma, ráfagas, andanada, estirar y tono en disparos reales); uso con mouse y teclado; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Medición probe_sound_load parte H: 0,10 ms por cuadro promedio con la andanada; C y G dieron por encima del presupuesto con la máquina cargada por los agentes: repetir con la máquina libre.
Evidencia: docs/tareas/JUG-207.md, JUG-208.md, JUG-209.md; logs/jug207/, logs/jug208/, logs/jug209/, logs/jug207-209/.
Limitaciones conocidas:
- la firma no cambia el color (sin filtro por voz); con 1 o 2 grabaciones solo cambian tono y volumen;
- el robo de colas usa el fundido de Godot de unos 10 ms: escuchar si corta en explosiones largas;
- estirar mucho una cola puede sonar a coro; tono +12 y espectros grandes cuestan 0,4–0,6 s por segundo de sonido (en otro hilo);
- lo revisado en la Biblioteca se recuerda solo con el laboratorio abierto; «Deshacer lo último» cubre un lote;
- en las fichas del usuario: shot_03 satura en 13 lugares y shot_04 está 18 dB más bajo que el resto; tres colas cortan de golpe.
Decisiones nuevas: D445, D446, D447.
Próximo incremento concreto: lo que pida el usuario tras escuchar.
Punto de reanudación y archivos relevantes: game/ui/sound_lab/{sound_library_page,sound_editor_page,sound_eq_panel,sound_tempo_panel,sound_review_panel,sound_file_panel,sound_batch_dialog,sound_dsp_bridge,sound_file_analysis}.gd; game/sound/{sound_dsp,sound_spectrum,sound_quality,voice_pool,sound_variant_picker,sound_service,shot_sounds,sound_library_writer}.gd; tests/suites/{test_sound_editor,test_sound_tune,test_sound_dsp,test_sound}.gd; tools/{listen_sound_bursts,probe_sound_load}.gd.
```

## Avance histórico — Biblioteca, «Guardar en…», arrastrar, A/B y Papelera (JUG-205); variantes automáticas y «Probar en el juego» (JUG-206), D443–D444, 02/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos JUG-205 y JUG-206. Sigue lo que pida el usuario tras probar.
Última entrega comprobada: verificadas aparte: boot, map_editor, sound, sound_lab, sound_tune, sound_editor, sound_variants 531/531 (logs/jug205-206/verif_main.log); agentes: sound_editor 143/143 (logs/jug205/suite_editor_3.log), boot+sound+lab+variants 226/226 (logs/jug206/); capturas 1920 en logs/jug205/capturas/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de sonido (menú DEV) → páginas Biblioteca, Editor y Papelera.
Implementado y validado:
- Biblioteca: árbol ficha → capa → archivo con buscador, filtros, oír al pasar el mouse (0,3 s) y doble clic para abrir en el Editor (D443);
- «Guardar en…»: cualquier ficha y capa, variante nueva o reemplazo (el viejo a _quitados/), origen heredado, un Deshacer; arrastrar archivos desde Windows (Window.files_dropped) con el mismo diálogo; A/B con la tecla O; Papelera con «Devolver a su capa» (D443);
- «Crear variantes»: SoundVariantMaker saca 2–10 versiones (tono ±1,5 st, filtros, golpe, cola) al mismo volumen y sin saturar, en otro hilo (D444);
- «Probar en el juego»: el sonido editado suena sin guardar a 25–800 m en campo abierto, adentro de la casa o detrás de casas, por SoundService con la opción listener_point (D444).
Implementado sin validar:
- uso real con mouse, teclado, auriculares y arrastre desde el explorador; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». test_sound_tune: la espera pasó a contar segundos del reloj de sonido en lugar de cuadros (fallaba con cuadros más rápidos).
Evidencia: docs/tareas/JUG-205.md, docs/tareas/JUG-206.md; logs/jug205/, logs/jug206/, logs/jug205-206/.
Limitaciones conocidas:
- reemplazar es de a un archivo; la Biblioteca muestra tamaño, no duración; la Papelera no muestra versiones viejas de fichas;
- el tono de las variantes cambia también el largo; el limitador puede ablandar el golpe de las más brillantes;
- «Probar en el juego» con un archivo suelto usa la ficha del último disparo; adentro y detrás de casas usan la casa del laboratorio;
- avisos de recursos sin liberar al cerrar las pruebas (iguales que en JUG-204).
Decisiones nuevas: D443, D444.
Próximo incremento concreto: lo que pida el usuario (propuestas: firma por soldado, ráfagas que cortan la cola, tope de voces del Grad, ideas 3–5, 7–9, 11, 13–15 de la lista de JUG-205).
Punto de reanudación y archivos relevantes: game/ui/sound_lab/{sound_library_page,sound_trash_page,sound_destination_dialog,sound_editor_page,sound_editor_session,sound_lab_hud,sound_lab_controller}.gd; game/sound/{sound_variant_maker,sound_library_writer,sound_service}.gd; tests/suites/{test_sound_editor,test_sound_variants,test_sound_lab,test_sound_tune}.gd.
```

## Avance histórico — editor de audio en el laboratorio de sonido (JUG-204), D442, 02/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hecho JUG-204. Propuesto y sin confirmar: firma de sonido por soldado y ráfagas que cortan la cola anterior.
Última entrega comprobada: verificadas aparte: sound (sound, sound_lab, sound_tune, sound_editor) 333/333, boot 45/45, map_editor 58/58 (logs/jug204/verif_main_*.log); agente: sound_editor 91/91, boot+sonido 377/377; capturas 1920 y 2560 en logs/jug204/capturas/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de sonido (menú DEV) → página Editor, o Ajustar → «Editar en el editor de audio…».
Implementado y validado:
- editor de audio: forma de onda por canal, zoom, selección, reproducir selección/bucle, cortar/copiar/pegar/borrar, deshacer 40 pasos, recortar a la selección, efectos (ganancia, normalizar, fundidos, silenciar, al revés, quitar silencio, mono, insertar silencio, velocidad), aviso de saturación; «Cortar ráfaga en disparos» con marcas editables que guarda cada trozo como variante; Guardar (anterior a _quitados/), Guardar como variante, Exportar WAV 16/24/32f; archivos largos en otro hilo (D442).
Implementado sin validar:
- que el usuario lo use a mano con mouse, teclado y auriculares; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-204.md; logs/jug204/.
Limitaciones conocidas:
- velocidad cambia también el tono; no exporta Ogg/MP3 (Godot no trae codificador);
- mover o borrar marcas no se deshace con Ctrl+Z; los efectos no tienen vista previa;
- aviso «3 resources still in use at exit» al cerrar las pruebas, sin investigar.
Decisiones nuevas: D442.
Próximo incremento concreto: lo que pida el usuario (propuestas: firma por soldado, ráfagas; tope de voces del Grad).
Punto de reanudación y archivos relevantes: game/sound/{sound_clip,sound_hit_detector,sound_peaks,sound_wav_tools,sound_library_writer}.gd; game/ui/sound_lab/{sound_editor_session,sound_editor_page,sound_wave_view,sound_editor_player,sound_lab_hud,sound_tune_page,sound_lab_tuning}.gd; tests/suites/test_sound_editor.gd; tools/capture_sound_lab.gd.
```

## Avance histórico — cola grabada seca, lejana con alcance propio e impacto apagable en el laboratorio (JUG-203), D441, 02/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hecho JUG-203. Sigue lo que pida el usuario tras escuchar.
Última entrega comprobada: verificadas aparte: sound (con sound_lab y sound_tune) 243/243, boot 45/45, indirect_fire 7/7, footsteps 8/8 (logs/jug203/verif_main_*.log); agente: lab_movement 34/34; capturas logs/jug203/capturas/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de sonido (menú DEV) → «Fusil de asalto · grabación».
Implementado y validado:
- la cola grabada (tail/) suena seca como capa propia desde el instante del disparo, con su distancia y oclusión, perilla «Cola: volumen»; el eco del juego («Eco») va aparte (D441);
- la grabación lejana (far/) suena: la ficha se oye hasta max(Alcance, far_range_m = 2000 m); disparos lejanos sueltos hasta 6 por segundo por voces normales, el resto al tiroteo de fondo; perillas «Lejana: desde / hasta / alcance» (D441);
- casilla «Impacto de la bala» en Probar (solo laboratorio); el panel dice qué capas sonaron y por qué faltó cada una.
Implementado sin validar:
- que el usuario lo escuche (balance cola/disparo, caída −3 dB por duplicar distancia, 6 sueltos por segundo); la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Medición: C 0,262 ms y G 0,285 ms por cuadro (logs/jug203/probe_load_2.log); la herramienta terminó con código 1 por partes D1/D2 (0,052–0,057 ms contra meta 0,05) con la máquina más lenta: repetir con la máquina descansada.
Evidencia: docs/tareas/JUG-203.md; logs/jug203/.
Limitaciones conocidas:
- el tiroteo de fondo sigue con su rumor genérico, sin las lejanas de las fichas; el cupo de sueltos es uno para todo el mapa;
- la cola grabada usa una voz de la categoría eco (8 a la vez);
- en la ficha del usuario far_01.ogg está en _quitados/far: hay que volver a agregarlo.
Decisiones nuevas: D441.
Próximo incremento concreto: lo que pida el usuario.
Punto de reanudación y archivos relevantes: game/sound/{sound_service,shot_sounds,sound_event_definition,sound_propagation,sound_cue_report}.gd; game/ui/sound_lab/*; tests/suites/{test_sound,test_sound_tune}.gd; tools/probe_sound_load.gd.
```

## Avance histórico — perilla «Eco» para quitar el eco de cada sonido (JUG-202), D440, 02/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hecho JUG-202 sobre lo de JUG-200/201. Sigue lo que pida el usuario tras escuchar.
Última entrega comprobada: sound 223/223 (SND-73 nueva), sound_tune 95/95, sound_lab 39/39 (logs/jug202/verif_*.log); captura logs/jug202/capturas/sonido_ajustar_1920.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de sonido (menú DEV) → Ajustar → perilla «Eco».
Implementado y validado:
- eco del entorno por ficha (`echo_amount`, 0 = sin eco); sin la capa «Cola» no hay eco (D440).
Implementado sin validar:
- que el usuario lo escuche; la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-202.md; logs/jug202/.
Limitaciones conocidas:
- la perilla es por ficha: un sonido de prueba necesita «Crear ficha» primero;
- siguen las de JUG-200/201 (tope de voces de la andanada del Grad por decidir).
Decisiones nuevas: D440.
Próximo incremento concreto: lo que pida el usuario.
Punto de reanudación y archivos relevantes: game/sound/{sound_event_definition,sound_service}.gd; game/ui/sound_lab/{sound_lab_tuning,sound_tune_page}.gd; tests/suites/test_sound.gd.
```

## Avance histórico — sonido que dobla esquinas y variación de volumen (JUG-200 S-4c); laboratorio con Ogg/MP3, andanada y versiones (JUG-201), D438–D439, 02/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos S-1a a S-1e, S-2, S-3, S-4, S-4b, S-4c y laboratorio editable (JUG-199, JUG-201). Sigue lo que pida el usuario tras escuchar.
Última entrega comprobada: verificadas aparte tras las dos tareas: sound 222/222, footsteps 8/8, sound_lab 39/39, sound_tune 95/95, boot 45/45, structures 24/24, lab_movement 34/34, indirect_fire 7/7 (logs/jug201/verif_*.log); agentes: logs/jug200/test_related.log (329 OK), logs/jug201/suites_boot_sound.log (266 OK); capturas logs/jug201/capturas/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de sonido (menú DEV); escuchar: Godot --path . --script res://tools/listen_sound_indoor.gd (unos 110 s, partes 10–12 nuevas).
Implementado y validado:
- el sonido rodea las casas por sus esquinas y la calle cuando cuesta menos que atravesarlas: claro con menos agudos, algo más de eco de calle y la demora de los metros de más; 0,013 ms por cuadro (D438);
- variación de volumen por ficha (`volume_variation_db`, por defecto 0) con el azar del sonido (D438);
- laboratorio: convertir Ogg/MP3 a WAV para ajustarlos (AudioStreamPlayback.mix_audio), perilla Variación de volumen, andanada completa del Grad con línea de tiempo agrupada, últimas 10 versiones de cada ficha con fecha, deshacer de archivos que sobrevive a cerrar; SoundLibrary ignora carpetas que empiezan con «_» (D439).
Implementado sin validar:
- que el usuario lo escuche (valores del rodeo puestos de oído);
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-200.md, docs/tareas/JUG-201.md; logs/jug200/, logs/jug201/.
Limitaciones conocidas:
- rodeos en planta de 1 o 2 dobleces, esquinas de hasta 4 casas; sin rebotes en fachadas; casas en L como rectángulo;
- la casa sola del laboratorio ahora se oye rodeada (claro con menos agudos), no apagada;
- con la andanada del Grad no suenan los 12 a la vez (topes de voces: 7 explosiones y 8 disparos lejanos de 12); decidir si se sube el tope;
- el WAV convertido sale a la frecuencia de mezcla del motor.
Decisiones nuevas: D438, D439.
Próximo incremento concreto: lo que pida el usuario tras escuchar.
Punto de reanudación y archivos relevantes: game/sound/{sound_occlusion,sound_service,sound_event_definition,sound_variant_picker,sound_library,sound_library_writer,sound_wav_tools}.gd; game/ui/sound_lab/*; tests/suites/{test_sound,test_sound_tune}.gd; tests/fixtures/sound/; tools/{listen_sound_indoor,probe_sound_load,capture_sound_lab}.gd.
```

## Avance histórico — casas en el medio (JUG-198 S-4b) y laboratorio de sonido con artillería, perillas y grabaciones (JUG-199), D436–D437, 01/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos S-1a a S-1e, S-2, S-3, S-4, S-4b y edición en el laboratorio (JUG-199). Sigue lo que pida el usuario tras escuchar.
Última entrega comprobada: verificadas aparte tras las dos tareas (con --import): sound 187/187, footsteps 8/8, sound_lab 39/39, sound_tune 68/68, boot 45/45, structures 24/24 (logs/jug199/verif_*.log); agentes: logs/jug198/test_related.log (293 OK), logs/jug199/suites_boot_sound.log (231 OK); capturas logs/jug199/capturas/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: laboratorio de sonido (menú DEV): páginas Probar, Ajustar y Revisar; escuchar casas: Godot --path . --script res://tools/listen_sound_indoor.gd (unos 80 s).
Implementado y validado:
- casas en el medio: fuente adentro o afuera, paredes de otras casas en la línea hasta el oído (regla D269, tope 3, nunca más allá del 80 % del alcance), cuentan entero hasta 100 m y nada a 300 m, la cámara alta pasa por encima de los techos; 0,039 ms por cuadro (D436);
- laboratorio: artillería con disparo lejano, silbido, explosión y escombros (vuelo real, «sin esperar» 4 s o al instante, cuenta regresiva); página Ajustar con perillas en vivo, Guardar ficha (.bak), Deshacer cambios, Volver a como estaba; Reemplazar/Agregar/Quitar grabaciones por capa con origen.cfg, nada se borra (_quitados/); ajustes de WAV (recortar silencio, bordes, igualar volumen, fundido, mono); Revisar revalida (D437).
Implementado sin validar:
- que el usuario lo escuche y lo use con sus grabaciones;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-198.md, docs/tareas/JUG-199.md; logs/jug198/, logs/jug199/.
Limitaciones conocidas:
- el sonido no dobla esquinas ni se encauza por las calles; un techo cruzado cuenta como pared;
- Ogg y MP3 solo se reemplazan o quitan, no se ajustan; no hay variación de volumen por disparo;
- en el laboratorio el Grad dispara un solo cohete; el .bak guarda una sola versión; el deshacer de archivos dura la sesión;
- S-4 + S-4b juntos: 0,070 ms por cuadro en el caso típico.
Decisiones nuevas: D436, D437.
Próximo incremento concreto: lo que pida el usuario tras escuchar.
Punto de reanudación y archivos relevantes: game/sound/{sound_occlusion,sound_service,sound_library_writer,sound_wav_tools}.gd; game/world/wall_count.gd; game/ui/sound_lab/{sound_lab_controller,sound_lab_tuning,sound_tune_page,sound_lab_hud}.gd; tests/suites/{test_sound,test_sound_lab,test_sound_tune}.gd; tools/{listen_sound_indoor,probe_sound_load,capture_sound_lab}.gd.
```

## Avance histórico — sonido dentro de edificios (JUG-197 S-4) y artillería más rápida (D434), D434–D435, 01/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos S-1a a S-1e, S-2, S-3 y S-4. Sigue lo que pida el usuario tras escuchar (perillas «Guardar ficha» del laboratorio, que el laboratorio haga sonar el disparo lejano y el silbido de S-3, u otro hito).
Última entrega comprobada: verificadas aparte: indirect_fire 7/7, sound 103/103 tras D434 (logs/jug197/verif_*.log); sound 112/112, footsteps 8/8, sound_lab 39/39, structures 24/24 tras S-4 (logs/jug197/verif2_*.log); agente: boot, lab_movement, footsteps, structures, sound, sound_lab 219 OK (logs/jug197/test_related.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: escuchar: Godot --path . --script res://tools/listen_sound_indoor.gd (unos 45 s); laboratorio de sonido (menú DEV), clic dentro de la casa; artillería: F7 en un laboratorio.
Implementado y validado:
- artillería más rápida: mortero 82 mm 6 s, 120 mm 8 s, artillería 10 s, Grad 12 s; piezas a 0,8–2,5 km para que el disparo lejano se oiga antes; el proyectil no se dibuja (D434);
- sonido dentro de edificios: apagado (agudos a 800 Hz, −6 dB por pared, regla de paredes de D269 compartida con la IA en WallCount), aberturas cercanas (puerta abierta o rota, ventana, hueco, brecha) lo aclaran, caché de 0,25 s; 0,045 ms por cuadro con el 30 % de 300 disparos/s desde casas (D435).
Implementado sin validar:
- que el usuario lo escuche;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-197.md, docs/tareas/JUG-195.md (cambio D434); logs/jug197/.
Limitaciones conocidas:
- solo se tapan fuentes dentro de un edificio; una casa entre un disparo de afuera y la cámara no apaga el sonido;
- no hay vidrios: una ventana siempre es un hueco;
- la casa del laboratorio de sonido da como mucho 1 pared;
- con mucho tiroteo cercano el sonido entero pasa de 0,3 ms por cuadro aun sin S-4 (0,315 ms).
Decisiones nuevas: D434, D435.
Próximo incremento concreto: lo que pida el usuario tras escuchar.
Punto de reanudación y archivos relevantes: game/world/wall_count.gd; game/sound/{sound_occlusion,sound_test_house,sound_service}.gd; game/ai/hearing_service.gd; tests/suites/{test_sound,test_footsteps,test_sound_lab}.gd; tools/{listen_sound_indoor,probe_sound_load}.gd.
```

## Avance histórico — fuego indirecto con tiempo de vuelo (JUG-195 S-3) y laboratorio de sonido (JUG-196 S-1e), D432–D433, 01/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos S-1a a S-1e, S-2 y S-3. Sigue lo que pida el usuario tras probar (S-4 sonido dentro de edificios, o las perillas «Guardar ficha» del laboratorio).
Última entrega comprobada: verificadas aparte: indirect_fire 7/7, sound 103/103, wounds 11/11, lab_movement 34/34, explosions 8/8, craters 8/8 (logs/jug195/verif_*.log), sound_lab 38/38, boot 45/45 (logs/jug196/verif_*.log); agentes: logs/jug195/test_related.log (181 OK), logs/jug196/suites_boot_sound_lab.log (147 OK); capturas logs/jug196/capturas/ y logs/jug196/menu/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: Godot --path . → «Laboratorio de sonido» en el menú DEV; artillería: F7 en un laboratorio (Mayús+F7 cambia proyectil, Grad incluido); escuchar: res://tools/listen_sound_shells.gd.
Implementado y validado:
- fuego indirecto con tiempo de vuelo en la simulación (IndirectFireService, reloj de simulación, determinista, cancelable, `instant` para pruebas): mortero 82 mm 14 s, 120 mm 18 s, artillería 24 s, Grad 25 s con 12 cohetes; sonido del disparo lejano en todo el mapa, silbido o soplido cerca que termina con la explosión, escombros (D432);
- laboratorio de sonido del modo DEV: elegir explosión, arma o ficha; ubicar la fuente con un mapa de escucha, deslizador o clic; entorno; disparo, ráfaga y tiroteo; demora, banda, eco y por qué no sonó cada capa; silencio; página Revisar con el validador (D433).
Implementado sin validar:
- que el usuario lo escuche y lo use;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-195.md, docs/tareas/JUG-196.md; logs/jug195/, logs/jug196/.
Limitaciones conocidas:
- el mortero y la artillería del laboratorio tardan 14–25 s en caer (cambio aceptado, D416); la IA todavía no pide fuego;
- no hay proyectil visible ni aviso mientras vuela; los soldados no reaccionan al silbido;
- el laboratorio de sonido hace sonar la explosión, pero todavía no el disparo lejano ni el silbido de S-3;
- faltan perillas con «Guardar ficha» y herramientas de archivos en el laboratorio; sin sonido dentro de edificios (S-4).
Decisiones nuevas: D432, D433.
Próximo incremento concreto: lo que pida el usuario tras probar.
Punto de reanudación y archivos relevantes: game/combat/indirect_fire_service.gd; game/sound/shell_sounds.gd; content/maps/labs/{lab.gd,lab_sound.*}; game/ui/sound_lab/*; tests/suites/{test_indirect_fire,test_sound_lab,test_sound}.gd; tools/{listen_sound_shells,capture_sound_lab}.gd.
```

## Avance histórico — sonido: lejanía y eco, fichas y disparos (JUG-192 S-1c, JUG-193 S-1d, JUG-194 S-2, D430–D431), 01/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos S-1a, S-1b, S-1c, S-1d y S-2 (agente ingeniero-audio). Sigue S-1e (laboratorio de sonido) o S-3 (disparo lejano, silbido y tiempo de vuelo de la artillería), según lo que pida el usuario.
Última entrega comprobada: sound 61/61, lab_movement 34/34, boot 45/45 (verificadas aparte, logs/jug194/verif_*.log); el agente: boot, sim_equivalence, explosions y sound, 123 comprobaciones OK (logs/jug194/test_related.log); S-1c y S-1d en logs/jug192/ y logs/jug193/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: escuchar los disparos: Godot --path . --script res://tools/listen_sound_shots.gd (unos 70 s guiados); en el juego, cualquier laboratorio con soldados que disparan. Validar grabaciones: res://tools/validate_sound.gd.
Implementado y validado:
- lejanía: 5 bandas de distancia con corte de agudos y compresor, eco del 10 % de cerca al 80 % a 600 m, eco según el lugar del disparo (campo, pueblo, bosque), zoom que aleja el sonido sin cambiar la demora (D430);
- fichas y carpetas: grabaciones en assets/sound/ con main/tail/far/mech, origen.cfg obligatorio, validador; suenan sin importar en el editor (D430);
- disparos: estampido, mecánica de cerca, crack de la bala que pasa (llega antes que el estampido), impacto por material (cuerpo, ladrillo, tierra, metadato sound_material) y tiroteo de fondo en 8 direcciones para lo lejano; 300 disparos/s cuestan 0,25–0,28 ms por cuadro; la simulación no cambia (SND-06b/c) (D431).
Implementado sin validar:
- que el usuario lo escuche (sonidos de prueba generados por código, no realistas);
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-192.md, JUG-193.md, JUG-194.md; logs/jug192/, logs/jug193/, logs/jug194/.
Limitaciones conocidas:
- sin paredes todavía: un disparo dentro de una casa suena igual que afuera;
- el tiroteo de fondo usa el mismo sonido para todas las armas;
- dentro de un edificio todo suena a ladrillo;
- la velocidad de la bala del crack sale de la ficha (900 m/s), no del arma.
Decisiones nuevas: D430, D431.
Próximo incremento concreto: lo que pida el usuario tras escuchar (S-1e laboratorio de sonido o S-3 artillería con tiempo de vuelo).
Punto de reanudación y archivos relevantes: game/sound/{shot_sounds,background_firefight,impact_surface,sound_service,sound_mixer,sound_mix_settings}.gd; assets/sound/LEEME.md; content/maps/labs/lab.gd; tests/suites/test_sound.gd; tools/{listen_sound_shots,validate_sound,probe_sound_load}.gd.
```

## Avance histórico — explosiones sobre caminos (JUG-191) y sonido S-1b (JUG-190), D428–D429, 01/12/2026

```text
Hito y tarjeta activos: rendimiento (prioridad del usuario) y sistema de sonido. Hechos JUG-191 (explosiones sobre caminos) y JUG-190 (S-1b, voces y mezcla). En curso con el agente ingeniero-audio: S-1c (JUG-192), S-1d (JUG-193) y S-2 armas (JUG-194).
Última entrega comprobada: JUG-191: roads 21/21 (RD-21), blast_effects 13/13 (BE-10), map_editor, craters, explosions, boot, earthworks, lab_movement (logs/jug191/); JUG-190: sound 37/37 (verificada aparte, logs/jug190/verif_sound.log), sound+boot+explosions 88 (logs/jug190/test_related.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt (max_bodies 32768); RTX 3070 Ti.
Escena principal y comando: medir caminos: Godot --resolution 1600x900 --path . --script res://tools/profile_play_perf.gd -- --scenario road --size 256 [--attribute]; escuchar: Godot --path . --script res://tools/listen_sound_mix.gd.
Implementado y validado:
- explosión sobre un camino: detonate de 140–330 a 12–40 ms; peor cuadro de 219–361 a 28–59 ms (trazado guardado, tramo roto en otro hilo aplicado a los 6 cuadros de física, uniones y trozos de asfalto solo cerca, SolidField con celdas guardadas y mallas grandes en otro hilo, efectos que esperan un cuadro con thrift) (D428);
- sonido S-1b: tope de 40 voces por categoría y ficha con robo por puntaje, lo fuerte tapa a lo lejano (35 dB), variantes sin repetir, enfriamiento, compresor y limitador, cámara lenta grave con opción de silencio; el usuario lo escuchó: «se escucha bien» (D429).
Implementado sin validar:
- que el usuario juegue con explosiones sobre caminos;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-191.md, docs/tareas/JUG-190.md; logs/jug191/*, logs/jug190/*.
Limitaciones conocidas:
- durante 0,1 s tras la explosión la carpeta del camino se ve y se pisa entera sobre el cráter;
- uniones de un cruce roto (~20 ms) y EjectaClods con malla nueva (7–12 ms) en el hilo principal;
- sonido: 0,33–0,35 ms por cuadro con 300 sonidos/s (meta 0,3).
Decisiones nuevas: D428, D429.
Próximo incremento concreto: S-1c, S-1d y S-2 (agente ingeniero-audio).
Punto de reanudación y archivos relevantes: game/maps/{road_network,road_builder}.gd; game/world/solid_field.gd; game/effects/{ejecta_streaks,ejecta_impacts,smoke_fluid}.gd; game/sound/*; tests/suites/{test_roads,test_blast_effects,test_sound}.gd; tools/{profile_play_perf,listen_sound_mix,probe_sound_steal}.gd.
```

## Avance histórico — rendimiento de la partida y dibujo de casas (JUG-187, JUG-189, D424–D427), 01/12/2026

```text
Hito y tarjeta activos: rendimiento del juego (prioridad del usuario). Hechos JUG-186, JUG-188 (creador), JUG-187 en tres partes (partida) y JUG-189 (dibujo de casas y objetos). Después: sonido S-1b.
Última entrega comprobada: verificación conjunta tras los dos agentes: blast_effects 12/12, structures 24/24 (dos corridas), map_editor 58/58, earthworks 18/18, boot 45/45, trenches 17/17 (logs/jug189/verif/); JUG-187: 13 suites, 212 comprobaciones OK (logs/jug187/tests3_suites.log); JUG-189: boot, lab_movement, explosions, building, house_generator, house_defense, map_editor, structures (logs/jug189/suite_*.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt (max_bodies 32768); RTX 3070 Ti.
Escena principal y comando: medir partida: Godot --resolution 1600x900 --path . --script res://tools/profile_play_perf.gd -- --scenario blast|combat|objects [--size N] [--house] [--signals]; casas: res://tools/measure_house_draw.gd -- --mode editor|play --houses 20|100 --props 300.
Implementado y validado:
- salva de 6 obuses: peor cuadro de 358 a 91–103 ms; peor disparo suelto de 114 a 42 ms; herir a un soldado ya no cuesta 50 ms (manchas preparadas al cargar); cráter junto a trincheras de 20 a 7 ms (D424–D426);
- casas y objetos: cajas y materiales compartidos, sustituto lejano por casa (HLOD a 50 m) y minimapa en una malla: creador con 100 casas y mapa entero de 28 a 266 cuadros/s; partida con 100 casas de 7,0 a 2,3 ms por cuadro; de cerca se ve igual (capturas comparadas) (D427);
- tope de cuerpos de Jolt subido a 32768.
Implementado sin validar:
- que el usuario lo juegue;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Nuevas: BE-07, BE-08, BE-09, ST-24.
Evidencia: docs/tareas/JUG-187.md, docs/tareas/JUG-189.md; logs/jug187/*, logs/jug189/*.
Limitaciones conocidas:
- la salva de 6 obuses sigue con cuadros de ~100 ms (suma de trocitos, terrones, humo y detonate);
- primer cuadro tras mover la cámara a una zona nueva: 50–90 ms (dibujo, no simulación);
- rehacer el sustituto de una casa cuesta 2–4 ms (10–40 ms con un material nuevo);
- ST-20 (pedazos de valla) falló una vez en corridas del agente por depender del tiempo real; en la verificación pasó dos veces;
- la navegación de mapas de 256 m o menos sigue horneando de una pieza tras un cráter.
Decisiones nuevas: D424–D427.
Próximo incremento concreto: lo que el usuario note al jugar; si no hay nada, sonido S-1b.
Punto de reanudación y archivos relevantes: game/world/{solid_field,shared_meshes,house_far_proxy}.gd; game/effects/ejecta_*.gd; game/units/wound_visual.gd; game/maps/{map_terrain,trench_service}.gd; game/ui/minimap.gd; tools/{profile_play_perf,measure_house_draw}.gd.
```

## Avance histórico — rendimiento del creador: editar sin rehacer todo (JUG-186, JUG-188, D422–D423), 01/12/2026

```text
Hito y tarjeta activos: rendimiento del juego (prioridad del usuario; el sonido S-1b queda para después). Hechos JUG-186 y JUG-188 (creador). En curso JUG-187 (partida, agente ingeniero-rendimiento-simulacion).
Última entrega comprobada: JUG-186: map_editor 58/58 (ME-56), boot, roads, earthworks, structures, lab_movement (logs/jug186/); JUG-188: earthworks 18/18 (EW-05), map_editor 58/58, trenches 17/17, roads 20/20, boot 45/45, structures 23/23, lab_movement 34/34, craters 8/8 (logs/jug188/suite_*.log); mediciones logs/jug186/{before,after}.log y logs/jug188/{before,after6,no_trenches}.log.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: Creador de mapas con muchos objetos, caminos y trincheras: colocar, mover, borrar, deshacer. Medir: Godot --resolution 1600x900 --path . --script res://tools/measure_editor_edits.gd -- 0,100,500,1000 y res://tools/probe_editor_trench_place.gd.
Implementado y validado:
- cada edición del creador construye solo lo que cambió (firma por objeto, altas y bajas directas, reasentado solo en la zona de terreno tocada, caminos solo si cambiaron): colocar un árbol con 1000 objetos pasó de 1,3 s a 1 ms (D422);
- las trincheras del creador no se rearman al colocar un objeto lejos; uno encima rearma solo la que corta, en otro hilo; esquivar obstáculos usa una cuadrícula: colocar un objeto con 7 trincheras largas pasó de unos 25 s congelado a 28–95 ms de peor cuadro (D423).
Implementado sin validar:
- que el usuario lo pruebe;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-186.md, docs/tareas/JUG-188.md.
Limitaciones conocidas:
- vista del mapa entero con muchas casas: 11–14 cuadros/s (unas 250 llamadas de dibujo por casa); queda para un agente de gráficos (sustituto lejano por casa);
- cortar una trinchera con un objeto cuesta hasta ~100 ms;
- historial de grupo, borrador, dispersión y capas guarda dos fotos de todos los objetos por paso (~10 ms);
- «Probar mapa» con 1000 objetos puede llegar al tope de cuerpos de Jolt (lo mira JUG-187).
Decisiones nuevas: D422, D423.
Próximo incremento concreto: cerrar JUG-187 (partida) y después el dibujado de casas lejanas.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd; game/maps/{road_network,trench_obstacles,trench_shape,map_edit_history}.gd; tests/suites/{test_map_editor,test_earthworks}.gd; tools/{measure_editor_edits,probe_editor_trench_place}.gd.
```

## Avance histórico — zoom lejano e imagen de fondo para calcar en el creador (JUG-185, D421), 01/12/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20), S-0 y S-1a hechos, sigue S-1b. En medio, a pedido del usuario: zoom lejano y calco en el creador (JUG-185).
Última entrega comprobada: map_editor 57/57 (ME-53, ME-54, ME-55), boot 45/45, roads 20/20, lab_movement 34/34 (logs/jug185/suite_*.log); y, por el cambio de cámara y terreno, trenches 17/17, craters 8/8, structures 23/23, sound 22/22, lab_observability 16/16 (logs/jug185/check_*.log); mediciones logs/jug185/overview_1024*.log; capturas logs/jug185/*.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: Godot --path . → Creador de mapas → «Ver todo el mapa» (tecla Inicio) y página «Calco» → «Cargar imagen…».
Implementado y validado:
- «Ver todo el mapa» (Inicio) encuadra el mapa entero casi desde arriba en la zona libre de paneles y vuelve a la vista anterior; la rueda llega hasta ahí (pasos del 25 % pasados los 75 m); plano lejano, cercano y sombras según la distancia; la partida no cambia (D421);
- página Calco: imagen PNG/JPG/WEBP proyectada solo sobre el terreno, con transparencia, mostrar u ocultar, mover, girar, ancho y «Ajustar al mapa»; calibrar la escala con dos puntos y los metros reales; con deshacer; se guarda como copia junto al mapa (campo opcional backdrop, formato versión 2); sin el archivo, el mapa abre con aviso; nunca aparece en la partida (D421).
Implementado sin validar:
- el diálogo de archivos de Windows dentro del juego (sin ventana no se puede probar);
- que el usuario lo use a mano;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-185.md; logs/jug185/*.
Limitaciones conocidas:
- con el mapa de 1024 m entero a la vista: 262 cuadros/s con 16 objetos, pero 58 con 656 (cada objeto se dibuja entero; harían falta versiones simplificadas para la vista lejana);
- la imagen se reduce a 4096 px de lado (0,25 m por píxel en 1024 m), con tope de 64 MB por archivo, y recibe la luz del sol;
- cambiar una imagen por otra y deshacer devuelve la posición pero no la imagen anterior;
- sin minimapa;
- colocar cientos de objetos por script sin dejar pasar cuadros agota los identificadores de Godot (con el mouse no pasa), fallo previo encontrado.
Decisiones nuevas: D421.
Próximo incremento concreto: S-1b, voces y prioridades del sonido.
Punto de reanudación y archivos relevantes: content/maps/editor/{map_backdrop,map_editor,map_editor_hud}.gd; game/ui/tactical_camera.gd; game/maps/{map_data,map_edit_history,map_terrain}.gd; tests/suites/test_map_editor.gd; tools/measure_overview.gd.
```

## Avance histórico — interfaz con más espacio y mapas de 512 y 1024 m (JUG-183, JUG-184, D419–D420), 30/11/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20), S-0 y S-1a hechos, sigue S-1b. En medio, a pedido del usuario: interfaz con más espacio (JUG-183) y mapas más grandes (JUG-184).
Última entrega comprobada: con los dos cambios juntos: map_editor 54/54, boot 45/45, lab_observability 16/16, roads 20/20, sound 22/22, craters 8/8 (logs/jug184/combined_*.log); JUG-183: boot, map_editor, lab_observability, roads, merged_body, lab_movement (182 PASS, logs/jug183/tests.log), capturas logs/jug183/escala/; JUG-184: map_editor 54/54 (ME-51, ME-52), boot, roads, earthworks, trenches, craters, structures, lab_movement (logs/jug184/suite_*.log), mediciones tools/measure_map_sizes.gd, capturas logs/jug184/*.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: Godot --path . → Creador de mapas → Escenario: tamaño 512 o 1024 m → Probar mapa.
Implementado y validado:
- escala de la interfaz que crece más despacio que la pantalla (×1,2 a 1080p, ×1,37 a 1440p) con el autoload UiScaler; creador con panel derecho de 340 px, catálogo según la altura y casillas largas de Caminos en renglones (D419);
- mapas de 512 y 1024 m: navegación por teselas de 64 m en hilos (primero cerca de las apariciones, el resto en segundo plano; cráteres, casas y trincheras solo rehornean sus teselas), colisión del terreno por teselas, pincel de suelo local, terreno y pasto en hilos; en 512 m «Probar mapa» antes cerraba Godot (D420).
Implementado sin validar:
- que el usuario lo pruebe a mano (escala, mapa grande jugado);
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-183.md, docs/tareas/JUG-184.md; logs/jug183/*, logs/jug184/*.
Limitaciones conocidas:
- 2048 m no se habilita (rehornear el resto tarda 4,5 min, 1,7 GB en el creador, archivo de 53 MB);
- en mapas de 1024 m, el resto de la navegación tarda unos 55 s en segundo plano; mientras tanto, una orden a una zona sin hornear llega solo hasta el borde;
- rutas de más de unos 300 m en campo abierto se cortan (límite de búsqueda de Godot, ya pasaba);
- 256 m y menos siguen horneando de una vez (7,5 s al abrir, 7,4 s por cráter);
- el creador no tiene minimapa para saltar (cruzar 1 km con WASD lleva unos 20 s);
- SoldierVisual.screen_height mide en el área lógica (900 a 1080p).
Decisiones nuevas: D419, D420.
Próximo incremento concreto: S-1b, voces y prioridades del sonido.
Punto de reanudación y archivos relevantes: game/ui/ui_scale.gd; content/maps/editor/map_editor_hud.gd; game/maps/{nav_tiles,map_terrain,map_grass,map_data}.gd; content/maps/play/map_lab.gd; content/maps/editor/map_editor.gd; game/ui/tactical_camera.gd; tools/{measure_map_sizes,probe_nav_chunks,capture_ui_scale}.gd.
```

## Avance histórico — modo DEV y núcleo del sonido (JUG-181 S-0, JUG-182 S-1a, D407–D418), 30/11/2026

```text
Hito y tarjeta activos: sistema de sonido (doc 20). Hechos S-0 (menú del modo DEV, JUG-181) y S-1a (núcleo del sonido, JUG-182); sigue S-1b (voces y prioridades). La vegetación y los campos (C-13, C-14) quedan para después.
Última entrega comprobada: S-0: suites boot 45/45, map_editor 52/52, lab_observability 16/16 (logs/jug181/suite_*.log); S-1a: suites sound 22/22, explosions, blast_effects, boot, craters (67, 0 fallos) y, tras el cambio en lab.gd, lab_movement 34/34, structures 23/23, trenches 17/17, sound 22/22 (logs/jug182/); capturas logs/jug181/ (menú, escala, creador antes y después); experimento y carga logs/jug182/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: Godot --path . (menú del modo DEV). Sonido: abrir «Laboratorios (desarrollo)» › Campo de batalla de prueba, F7 lejos del centro de la pantalla (Mayús+F7 cambia el proyectil), F6 granada.
Implementado y validado:
- menú del modo DEV con tema compartido DevTheme: Creador de mapas, Laboratorio de sonido deshabilitado («Próximamente») y laboratorios en una solapa que empieza cerrada; escalado canvas_items/expand con base 1152×648; lista de teclas del HUD plegada (F1) (D415, D417);
- núcleo del sonido: demora según la distancia en el suelo al centro de la pantalla (343 m/s), volumen por distancia, cola y 40 voces, buses por código con limitador, sonidos de prueba generados; todas las explosiones suenan; el sonido no toca la simulación (D407, D409, D418);
- costo con 300 sonidos por segundo: 0,255 ms por cuadro de promedio, 0,407 ms en el peor 1 %.
Implementado sin validar:
- que el usuario lo escuche (demora, lados al girar, granada más baja que la artillería) y que pruebe a mano el menú y el escalado;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-181.md, docs/tareas/JUG-182.md; logs/jug181/*, logs/jug182/*.
Limitaciones conocidas:
- con el escalado, a 1080p la interfaz se ve 1,67 veces más grande (2,2 a 1440p) y el creador queda más apretado; se puede subir la base a 1280×720 si molesta;
- sonidos de prueba no realistas;
- todavía no hay corte de agudos, eco, prioridades, variantes ni fichas en carpetas (S-1b a S-1d);
- sin una Camera3D en el viewport, Godot no reproduce audio 3D (en el juego siempre está la cámara táctica).
Decisiones nuevas: D407–D418.
Próximo incremento concreto: S-1b, voces y prioridades (robo de voces, variantes, cámara lenta grave con opción de silencio, mezcla).
Punto de reanudación y archivos relevantes: game/sound/*.gd; content/maps/labs/lab.gd; game/boot/boot.{gd,tscn}; game/ui/theme/dev_theme.gd; content/maps/editor/editor_theme.gd; game/ui/hud.gd; project.godot [display]; tests/suites/{test_sound,test_boot}.gd; tools/{probe_sound_core,probe_sound_load,capture_dev_menu,capture_ui_scale}.gd.
```

## Avance histórico — los cascotes chicos caen dentro de la trinchera (JUG-180, D406), 30/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-12 y los pedidos sobre trincheras JUG-176 a JUG-180; sigue C-13, campos de cultivo con surcos.
Última entrega comprobada: suites trenches 17/17 (con TR-15), earthworks 17/17, gas 5/5, boot 12/12, map_editor 52/52, roads 20/20, craters 8/8, trench_digging 10/10, blast_effects 9/9, explosions 8/8, structures 23/23, vault 9/9, lab_movement 34/34, obstacles 12/12 (logs/jug179/suite180_*.log); TR-15 falla sin el arreglo (logs/jug179/suite_trenches_sin_arreglo_180.log); prueba de escombros logs/jug179/frag_{old,new}.log (cascotes chicos flotando 40 → 0).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → casa con una trinchera al lado → Probar → F7 sobre la casa. Prueba: Godot --headless --path . --script res://tools/probe_rubble_trench.gd [-- --old-ground] [--beside-only].
Implementado y validado:
- el suelo de respaldo de los cascotes chicos y del apoyo de los escombros cuenta el fondo de las trincheras (TrenchService.surface_height/ground_height) (D406);
- al cambiar la geometría de una trinchera, lo posado encima vuelve a caer (disturb y wake_in) (D406).
Implementado sin validar:
- que el usuario lo vea jugando; un campo guardado con cascotes ya flotando debería corregirse al cargar (la trinchera emite su cambio al armarse), pero no se probó;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-180.md; logs/jug179/*.
Limitaciones conocidas: las de JUG-179.
Decisiones nuevas: D406.
Próximo incremento concreto: C-13, campos de cultivo con surcos.
Punto de reanudación y archivos relevantes: game/maps/trench_service.gd (surface_height, ground_height); content/maps/play/map_lab.gd; game/destruction/{fragment_field,structure_service}.gd; tests/suites/test_trenches.gd (TR-15); tools/probe_rubble_trench.gd.
```

## Avance histórico — trincheras fuera de casas, caminos, árboles y muros; barro solo en el fondo; tierra removida (JUG-179, D403–D405), 30/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-12 y los pedidos sobre trincheras JUG-176 a JUG-179; sigue C-13, campos de cultivo con surcos.
Última entrega comprobada: suites trenches 16/16 (con TR-13 y TR-14), earthworks 17/17, gas 5/5, boot 12/12, map_editor 52/52, roads 20/20, craters 8/8, trench_digging 10/10, blast_effects 9/9, explosions 8/8, structures 23/23, vault 9/9, lab_movement 34/34, obstacles 12/12 (logs/jug179/suite_*.log); escombros logs/jug179/rubble_{before,after,beside}.log; capturas logs/jug179/obstacles_*.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Caminos › Trinchera a través de una casa, un camino, un árbol o un muro → Probar; F7 sobre la casa y sobre la trinchera. Prueba de escombros: Godot --headless --path . --script res://tools/probe_rubble_trench.gd [-- --beside-only]. Capturas: Godot --resolution 1600x900 --path . --script res://tools/capture_trench_obstacles.gd -- <carpeta>.
Implementado y validado:
- una trinchera no pasa bajo casas, cobertizos, bodegas, caminos, árboles, muros, tapiales, sacos altos, vallas ni portones: en el creador y en la partida esas tiras no se cavan; el trazado con T no deja cruzarlos (D403);
- los escombros de una casa derribada ya no flotan sobre la trinchera (17 → 0 en la prueba): flotaban apoyados en los cimientos de la casa, que quedaban sobre el hueco;
- el barro oscuro y los charcos, solo en el fondo plano; paredes secas (D404);
- lo que una explosión levanta en el fondo toma la tierra removida del cráter (misma textura y escala), sin barro ni charcos (D404, D405).
Implementado sin validar:
- que el usuario lo vea jugando;
- la suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-179.md; logs/jug179/*.
Limitaciones conocidas:
- una trinchera trazada en el creador a través de un obstáculo queda en dos tramos con la punta recta (pared de tierra, sin rampa) a cada lado; el creador lo muestra igual, pero no avisa con un mensaje;
- el grano de la tierra removida en la trinchera usa otro ruido que el del terreno: de muy cerca el borde con el cráter se nota algo;
- objetos colocados después en la partida (no hay) no cortarían una trinchera ya cavada.
Decisiones nuevas: D403, D404, D405.
Próximo incremento concreto: C-13, campos de cultivo con surcos.
Punto de reanudación y archivos relevantes: game/maps/{trench_obstacles,trench_shape,trench_service,road_network}.gd; game/ui/trench_planner.gd; content/maps/play/map_lab.gd; game/maps/trench_earth.gdshader; tests/suites/test_trenches.gd (TR-13, TR-14); tools/{probe_rubble_trench,capture_trench_obstacles}.gd.
```

## Avance histórico — sin techo invisible sobre las trincheras y limitaciones de JUG-177 resueltas (JUG-178, D398–D402), 30/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-12 y los pedidos sobre trincheras JUG-176, JUG-177 y JUG-178; sigue C-13, campos de cultivo con surcos.
Última entrega comprobada: suites trenches 13/13 (con TR-12), earthworks 17/17, gas 5/5, boot 12/12, map_editor 52/52, roads 20/20, craters 8/8, trench_digging 10/10, blast_effects 9/9, explosions 8/8, structures 23/23, vault 9/9, lab_movement 34/34, obstacles 12/12 (logs/jug178/suite_*.log); TR-12 falla sin el arreglo (logs/jug178/suite_trenches_sin_arreglo.log); prueba de techo logs/jug178/roof_{before,after}.log; perfil logs/jug178/profile_final.log; capturas logs/jug178/earthworks_*.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Caminos › Trinchera → Probar; F7 sobre las trincheras y sobre casas cercanas. Prueba de techo: Godot --headless --path . --script res://tools/probe_trench_roof.gd -- --bombs 24 [--detail] [--rebuild-all].
Implementado y validado:
- tiras derrumbadas sin hueco: nada tapa el hueco, así que los cascotes entran (D398);
- finish_jobs ya no deja superficies sin aplicar (D398);
- hasta 64 recortes por trozo de terreno: el terreno no se dibuja encima en las uniones (D399);
- recortes del terreno incrementales y parches más rápidos; invalidación de SolidField y del humo más rápida (D400);
- puntas irregulares con esquinas redondeadas y sin dientes (D401);
- normales suaves, charcos de borde orgánico, barro mate y perilla de agua TrenchService.set_water (D402).
Implementado sin validar:
- cascotes reales de una casa cayendo en la trinchera (se probó la colisión con rayos, no con escombros);
- que el usuario lo vea jugando.
- La suite completa la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-178.md; logs/jug178/*.
Limitaciones conocidas:
- al cargar un mapa con muchas trincheras, los recortes del terreno cuestan hasta unos 46 ms en un cuadro (unos 2 ms por recorte, en GDScript);
- set_water no lo mueve nadie (el juego no tiene lluvia);
- desde muy cerca queda algún pliegue en la esquina de una T (lo deja el solapamiento de 0,15 m entre mallas; sin él se abren grietas);
- en el parapeto se nota el borde recto del recorte del terreno (otro color de tierra).
Decisiones nuevas: D398, D399, D400, D401, D402.
Próximo incremento concreto: C-13, campos de cultivo con surcos.
Punto de reanudación y archivos relevantes: game/maps/{trench_shape,trench_service,map_terrain}.gd; game/maps/{trench_earth,terrain_layers}.gdshader; game/world/solid_field.gd; game/effects/smoke_fluid.gd; tests/suites/test_trenches.gd; tools/probe_trench_roof.gd.
```

## Avance histórico — trincheras más reales (barro con charcos, paredes y uniones a pala) y bombas sin trabas (JUG-177, D392–D397), 30/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-12, JUG-176 y JUG-177 (pedidos sobre trincheras); sigue C-13 campos de cultivo con surcos.
Última entrega comprobada: suites earthworks 17/17, trenches 12/12, boot 12/12, map_editor 52/52, roads 20/20, craters 8/8, trench_digging 10/10, blast_effects 9/9, explosions 8/8, structures 23/23, vault 9/9, lab_movement 34/34, obstacles 12/12 (logs/jug177/suite_*.log); capturas logs/jug177/earthworks_{editor,editor_close,play,mg,zigzag,cross,tee,end,inside}.png; perfil logs/jug177/profile_{before,final}.log.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Caminos › Trinchera → Probar; F7 (mortero/artillería en el cursor) sobre una trinchera. Perfil: Godot --resolution 1280x720 --path . --script res://tools/profile_trench_blast.gd. Capturas: Godot --resolution 1600x900 --path . --script res://tools/capture_earthworks.gd -- <carpeta>.
Implementado y validado:
- fondo con el «Barro» procedural del juego y charcos de agua turbia (D396);
- paredes con borde y pie que entran y salen, panza variable y tierra caída al pie, con columnas que siguen la pared (sin dientes) (D394);
- uniones T y cruces con esquinas curvas y desparejas, filas finas en puntas y uniones (sin astillas) (D395);
- recorte del terreno con margen (CUT_MARGIN 0,55 m);
- tras una bomba sobre una trinchera: peor cuadro 20–39 ms (antes 92–279 ms), media 16–17 ms; la bomba lejana de control da 19–29 ms (D392, D393);
- EW-04 y TR-02/TR-09 siguen sin agujeros en lo recortado.
Implementado sin validar: que el usuario lo vea jugando; las capturas son de la vista de partida y del creador, sin luz de noche ni lluvia. Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». TR-10 cambia: comprueba las texturas del shader nuevo (tierra y barro).
Evidencia: docs/tareas/JUG-177.md; logs/jug177/suite_*.log; logs/jug177/profile_*.log; logs/jug177/earthworks_*.png.
Limitaciones conocidas:
- las manchas mojadas de la textura de barro brillan algo en la sombra;
- alguna laja fina queda en el borde de una esquina de unión vista muy de cerca;
- el servicio de trincheras todavía gasta hasta unos 14 ms en el cuadro en que aplica una superficie rehecha (colisión y nodos);
- las puntas siguen siendo rectas (pared del final);
- sin agua que suba con la lluvia (el charco es fijo).
Decisiones nuevas: D392, D393, D394, D395, D396, D397.
Próximo incremento concreto: C-13 — campos de cultivo con surcos (girasol, trigo, rastrojo, tierra arada).
Punto de reanudación y archivos relevantes: game/maps/{trench_shape,trench_service,road_network}.gd; game/maps/trench_earth.gdshader; game/world/solid_field.gd; content/maps/play/map_lab.gd; tests/suites/test_trenches.gd; tools/{profile_trench_blast,capture_earthworks}.gd.
```

## Avance histórico — trincheras cavadas a pala: curvas, uniones, imperfecciones y limitaciones de C-12 arregladas (JUG-176, D387–D391), 30/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-12 y JUG-176 (arreglos de C-12); sigue C-13 campos de cultivo con surcos.
Última entrega comprobada: earthworks 17, boot 12, map_editor 52, roads 20, craters 8, trenches 12, trench_digging 10, blast_effects 9, explosions 8, structures 23, vault 9, lab_movement 34, obstacles 12 (234 comprobaciones, 0 fallos, sin errores de script, tras D391); capturas logs/jug176/earthworks_{editor,editor_close,play,mg,zigzag,cross,tee,inside}.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Caminos › Tipo «Trinchera» (ahora con «Ancho del fondo» y «Hondura»); el hueco ya se ve en el creador → Probar. Suite: Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite earthworks (y trenches). Capturas: Godot --resolution 1600x900 --path . --script res://tools/capture_earthworks.gd -- <carpeta>.
Implementado y validado: superficie de trinchera continua (TrenchShape, D387): curvas sin dientes, codos, T y cruces en una sola superficie sin solapes ni agujeros (EW-04 y TR-02/TR-09 sin puntos sin fondo); aspecto de obra a pala (D388): borde irregular, paredes con bultos, terrones, parapeto de tierra removida desparejo con tope, colores manchados; ancho y hondura por trinchera, se guardan (D389); el creador muestra el hueco real y recorta el terreno (D390); se sale trepando por los lados y de los pozos, que ya no tienen rampa (D391); en la partida la superficie se arma en otro hilo y se rehacen solo las trincheras cercanas a la que cambió.
Implementado sin validar: que el usuario lo vea jugando (también JUG-136 a JUG-175); el tirón al cavar con el armado en otro hilo solo se midió fuera de la partida (trinchera de 20 m: 61–70 ms de armado, ya fuera del cuadro principal). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». EW-04 nueva en tests/suites/test_earthworks.gd (angosta y poco honda, sin agujeros en lo recortado, parapeto desparejo con tope, el soldado sale trepando).
Evidencia: docs/tareas/JUG-176.md; logs/jug176/suite_*.log; logs/jug176/earthworks_*.png; logs/jug176/capture.log.
Limitaciones conocidas: la punta de una trinchera termina en una cara casi vertical del parapeto (se ve recta de lejos); las uniones entre tramos de distinto ancho u hondura no se encadenan (quedan como T o cruce); el armado en otro hilo deja ver la forma anterior uno o dos cuadros; trepar cuesta 2 s y no se anima aparte (usa el perfil de salto de obstáculo con subida contra la pared); sin refugios ni nidos con techo.
Decisiones nuevas: D387, D388, D389, D390, D391.
Próximo incremento concreto: C-13 — campos de cultivo con surcos (girasol, trigo, rastrojo, tierra arada).
Punto de reanudación y archivos relevantes: game/maps/{trench_shape,trench_service,trench,trench_band,map_data,road_network,map_object_builder}.gd; game/world/vault_link.gd; game/units/locomotion.gd; game/ai/trench_digging.gd; content/maps/editor/{map_editor,map_editor_hud}.gd; content/maps/play/map_lab.gd; tests/suites/test_earthworks.gd; tests/run_tests.gd; tools/capture_earthworks.gd.
```

## Avance histórico — C-12 trincheras en el creador (con la herramienta de caminos), pozos de tirador y posiciones preparadas (JUG-175, D383–D386), 30/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-12; sigue C-13 campos de cultivo con surcos.
Última entrega comprobada: earthworks 12, boot 12, map_editor 52, roads 20, craters 8, trenches 12, trench_digging 10, blast_effects 9, explosions 8, structures 23, vault 9, lab_movement 34, obstacles 12 (231 comprobaciones, 0 fallos, tras D386); import sin errores de script; capturas logs/jug175/earthworks_{editor,play,mg,zigzag}.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Caminos › Tipo «Trinchera» (se traza por puntos como un camino); Objetos › catálogo (pozos, parapetos de sacos y posiciones preparadas con un clic) → Probar. Suite: Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite earthworks. Capturas: Godot --resolution 1600x900 --path . --script res://tools/capture_earthworks.gd -- <carpeta>.
Implementado y validado: trincheras trazadas con la herramienta de caminos (curva, nodos, pegado solo entre trincheras, sin uniones de asfalto) y pozos del creador, cavados al empezar la partida siguiendo la curva; las que se tocan por la punta forman una sola trinchera, las T y los cruces se abren; pozos con la punta del frente recta; el soldado baja al pozo y camina por el fondo; desde el pozo ve y tira por encima del parapeto de sacos y agachado queda tapado; las posiciones se ponen y se deshacen de una vez; el parapeto bajo se pasa por encima o se rodea; el campo guardado conserva las trincheras del autor.
Implementado sin validar: que el usuario lo vea jugando (también JUG-136 a JUG-174). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Suite nueva tests/suites/test_earthworks.gd (EW-01 a EW-03).
Evidencia: docs/tareas/JUG-175.md; logs/jug175/suite_*.log; logs/jug175/earthworks_*.png.
Limitaciones conocidas: en el creador la trinchera es una banda (el hueco se ve al probar); los pozos se salen por una rampa; un parapeto dañado pierde su caja de paso; dos posiciones fijas (las plantillas propias sirven para otras); la trinchera tiene ancho fijo; sin refugios ni nidos con techo.
Decisiones nuevas: D383, D384, D385, D386.
Próximo incremento concreto: C-13 — campos de cultivo con surcos (girasol, trigo, rastrojo, tierra arada).
Punto de reanudación y archivos relevantes: game/maps/{trench,trench_service,trench_band,map_data,road_network,road_joins,map_object_catalog,map_object_builder}.gd; game/destruction/{prop_structures,field_props}.gd; content/maps/editor/{map_editor,map_editor_hud}.gd; content/maps/play/map_lab.gd; tests/suites/test_earthworks.gd; tools/capture_earthworks.gd.
```

## Avance histórico — C-11 obstáculos: alambrada, dientes de dragón, erizos y campos minados marcados (JUG-174, D380–D382), 29/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-11; sigue C-12 trincheras en el creador, pozos de tirador, posiciones preparadas.
Última entrega comprobada: boot 12, map_editor 52, roads 20, craters 8, trenches 12, blast_effects 9, explosions 8, structures 23, vault 9, lab_movement 34, obstacles 12 = 199/0 (logs/jug174/suite_*.log); import sin errores de script; capturas logs/jug174/obstacles.png y minefield.png.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Objetos › catálogo (alambradas, diente de dragón, erizo checo, campos minados) o «Valla en línea» con una alambrada → Probar. Suite: Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite obstacles.
Implementado y validado: alambrada que no para balas ni vista y se cruza despacio (6 s concertina, 4 s postes) o se rodea si rodear sale poco más largo; mortero la corta. Diente de dragón con grafo y cobertura; erizo que corta el paso y sale despedido. Campo minado marcado: la IA lo rodea, una orden autónoma no entra, una orden del jugador sí; la mina estalla al pisarla y hiere; el mortero destruye minas; «Guardar el campo» guarda las minas.
Implementado sin validar: que el usuario lo vea jugando (también JUG-136 a JUG-173). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Suite nueva tests/suites/test_obstacles.gd (OB-01 a OB-04).
Evidencia: docs/tareas/JUG-174.md; logs/jug174/suite_*.log; logs/jug174/{obstacles,minefield}.png.
Limitaciones conocidas: la alambrada cortada desaparece entera (sin restos); el cruce se ve como andar despacio (sin animación propia); las minas no se pueden quitar a mano ni marcar sin carteles; la región del campo no sigue los cráteres de dentro; quien arrastra a un herido no entra al campo; los vehículos (más adelante) no usan los erizos ni los dientes.
Decisiones nuevas: D380, D381, D382.
Próximo incremento concreto: C-12 — trincheras en el creador, pozos de tirador y posiciones preparadas (resto de WB-6).
Punto de reanudación y archivos relevantes: game/combat/minefield_service.gd; game/maps/{map_object_catalog,map_object_builder}.gd; game/world/{vault_volume,vault_link}.gd; game/units/locomotion.gd; game/core/{command_dispatcher,formation_planner}.gd; game/destruction/{field_props,prop_structures}.gd; content/maps/{labs/lab,play/map_lab}.gd; tests/suites/test_obstacles.gd.
```

## Avance histórico — limitaciones de JUG-168 a JUG-172 arregladas y tejados ocultos a elección (JUG-173, D370–D379), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-10; pedidos aparte JUG-167 a JUG-173; sigue C-11 obstáculos.
Última entrega comprobada: boot 12, map_editor 52, roads 20, craters 8, trenches 12, blast_effects 9, explosions 8, structures 23 = 144/0 (logs/jug173/suite_*.log; structures corrida a mano); import sin errores de script; capturas logs/jug173/.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Edificios › Casa (Tipo: «En L con terraza»; dos plantas + «Cuadrada») o Parcela (J) → Probar; en la partida, R o el botón «Tejados» oculta/muestra; lista «Variante» en la selección de muros/sacos/cajas. Capturas: Godot --resolution 1600x900 --path . --script res://tools/capture_objects.gd -- <dir> <nombre> house:301:l_shape house:301:two_square shed:2 low_wall:0:2 …
Implementado y validado: tejados ON/OFF del jugador (D370); granadas dañan objetos con grafo, no casas (D371); variante en el creador (D372); parcela rehecha al cambiar la casa (D373); cobertizo a una agua (D374); semilla por id en mapas viejos (D375); dibujo de superficie en piezas enteras y rotas (D376); «Guardar el campo» guarda los objetos sueltos rotos (D377); casa en L con terraza y cuadrada de dos plantas (D378); paja dibujada y komora en la jata (D379).
Implementado sin validar: que el usuario lo vea jugando (también JUG-136 a JUG-172). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ST-20, ST-22, ST-23, ME-14 ampliadas; ME-50 nueva; sonda de 40 semillas por tipo sin inválidas.
Evidencia: docs/tareas/JUG-173.md; logs/jug173/{houses,houses_back,sheds,props}.png; logs/jug173/suite_*.log.
Limitaciones conocidas: granadas no rompen casas; terraza sin baranda ni techo; el ala de la L es a dos aguas aunque el cuerpo sea a cuatro; pedazos de valla sin escombro ni daño; dibujos sin relieve.
Decisiones nuevas: D370–D379.
Próximo incremento concreto: C-11 — obstáculos: alambrada, dientes de dragón, campos minados marcados.
Punto de reanudación y archivos relevantes: content/maps/play/map_lab.gd; content/maps/editor/{map_editor,map_editor_hud}.gd; game/destruction/{surface_patterns,field_props,structure_service,destructible_structure,structure_builder}.gd; game/world/{ukrainian_house_generator,house_generator,house_builder,outbuilding_generator}.gd; tests/suites/{test_structures,test_map_editor}.gd.
```

## Avance histórico — pedazos de vallas, bodega chica, edificios del patio, modelos con variantes y tipos de casa (JUG-168 a JUG-172, D365–D369), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-10; pedidos aparte JUG-167 a JUG-172; sigue C-11 obstáculos. Árboles con modelo: más adelante (lo pidió el usuario).
Última entrega comprobada: boot 12, map_editor 51, roads 20, craters 8, trenches 12, blast_effects 9, explosions 8, structures 23 = 143/0 (logs/jug172/suite_*.log); import sin errores de script; capturas en la partida (logs/jug168 a logs/jug172).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Edificios › Casa («Tipo (una planta)») o Parcela (J) → Probar; F7 mortero/artillería. Capturas: Godot --resolution 1600x900 --path . --script res://tools/capture_objects.gd -- <carpeta> <nombre> id[:semilla[:variante|tipo]] ... [--spacing=m] [--mortar|--blast].
Implementado y validado: vallas y hojas de portón se hacen hasta 90 pedazos que se paran y desaparecen en ~6,5 s (JUG-168); entrada de bodega chica, caseta de 1,7 m que cubre solo la parte baja de la escalera (JUG-169); cocina de verano y cobertizo como edificios con variantes que se rompen como las casas (JUG-170); muros bajos, muros de hormigón, bloques, vallas de ladrillo y sacos con 3 variantes que se rompen como las casas, y cajas y pozos con 3 variantes que se hacen pedazos (JUG-171); jata, casa cuadrada y casa con veranda al frente, elegibles en el creador o por semilla (JUG-172).
Implementado sin validar: que el usuario lo vea jugando (también JUG-136 a JUG-167). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ST-20 adaptada (caja y pozo en lugar de cobertizo y muro), ST-22 y ST-23 nuevas; ME-24 cubre la bodega nueva.
Evidencia: docs/tareas/JUG-168.md a JUG-172.md; capturas logs/jug168/field_splinters.png, logs/jug169/cellar_*.png, logs/jug170/outbuildings*.png, logs/jug171/{props,walls,small}*.png, logs/jug172/{types,houses}*.png.
Limitaciones conocidas: pedazos sin escombro ni daño; piezas rotas lisas (sin juntas, listones ni ataduras); granadas no rompen objetos de grafo; variante de objetos sin control en el creador (params.variant o el id); casas viejas sin «type» siguen iguales; sin plantas en L ni tipos nuevos de dos plantas; cambiar el tipo no reacomoda la parcela; «Guardar el campo» no guarda daño de objetos.
Decisiones nuevas: D365, D366, D367, D368, D369.
Próximo incremento concreto: C-11 — obstáculos: alambrada, dientes de dragón, campos minados marcados. Luego, cuando el usuario lo pida, árboles con modelo y destrucción.
Punto de reanudación y archivos relevantes: game/effects/splinter_field.gd; game/destruction/{field_props,prop_structures,destructible_structure,structure_service,structure_builder}.gd; game/world/{cellar_generator,outbuilding_generator,ukrainian_house_generator,house_builder,house_generator}.gd; game/maps/{map_object_builder,map_object_catalog}.gd; content/maps/editor/map_editor(.gd,_hud.gd); content/maps/play/map_lab.gd; tests/suites/test_structures.gd (ST-20 a ST-23); tools/capture_objects.gd.
```

## Avance histórico — vallas, portones y adornos destructibles con física (JUG-167, D364), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-10; JUG-167 (pedido aparte): objetos sueltos destructibles; sigue C-11 obstáculos.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions,structures 134/0, solo las fugas del motor al salir (logs/jug167/tests.log); import sin errores de script; captura en la partida (logs/jug167/capture.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → Parcela (J) → Probar; F7 (mortero/artillería en el cursor) o «Disparo de prueba». Captura: Godot --resolution 1600x900 --path . --script res://tools/capture_field_props.gd -- logs/jug167.
Implementado y validado: en la partida, vallas, hojas de portón, anexos, pozos, cajas, sacos, muros y árboles reaccionan a las explosiones (también granadas) por distancia escalada y material: se rompen en trozos con física, o salen despedidos enteros (tramo de valla como panel, hoja arrancada, árbol tumbado); se asientan en escombro; navegación y geometría sólida al día; el portón roto deja de abrirse.
Implementado sin validar: que el usuario lo vea jugando (también JUG-136 a JUG-166). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ST-20 nueva.
Evidencia: docs/tareas/JUG-167.md; capturas en logs/jug167/ (field_before.png, field_blasts.png, field_after_small.png, field_after.png, field_after_side.png).
Limitaciones conocidas: solo explosiones (las balas y los vehículos no rompen vallas); todo o nada (sin agujero en la valla ni hoja colgando); «Guardar el campo» no guarda los objetos rotos; árbol tumbado sin ramas. Siguen las de JUG-165/166 (calle arrastrada recta, escalón del aplanado en pendiente, cobertura de 8 direcciones) y JUG-163.
Decisiones nuevas: D364.
Próximo incremento concreto: C-11 — obstáculos: alambrada, dientes de dragón, campos minados marcados (cada uno suelto, para ponerlo en cualquier parte).
Punto de reanudación y archivos relevantes: game/destruction/field_props.gd (nuevo), structure_service.gd (shatter con max_pieces); game/world/gate_leaf.gd (break_off); content/maps/play/map_lab.gd (field_props); tests/suites/test_structures.gd (ST-20); tools/capture_field_props.gd.
```

## Avance histórico — parcela completa (JUG-165, D362) y mapa de cobertura (JUG-166, C-10, D363), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-10; la parcela con sus limitaciones arregladas (JUG-165) y la cobertura (JUG-166); sigue C-11 obstáculos.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 114/0 sin errores del motor (logs/jug166/tests.log); import sin errores de script; recorrido a 1440×900 bien (logs/jug165/check_1440x900.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Edificios › Parcela (J) y Análisis › Cobertura (Y); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug165.
Implementado y validado: parcela con patio y huerta pintados, frutales, patio aplanado, respeto de lo que ya hay (quita árboles y cajas, deja hueco ante muros y caminos, no pisa apariciones), portón abierto/cerrado/sin (cerrado se abre al llegar alguien en la partida, fuera de la navegación), calle con casas (arrastrar o clic en un camino; vallas compartidas; camino de tierra opcional), todo en un deshacer; mapa de cobertura en 4 colores con postura, alcance, leyenda y lectura bajo el puntero.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-164); soldados reales cruzando un portón cerrado en una partida. Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-47 ampliada; ME-48 y ME-49 nuevas.
Evidencia: docs/tareas/JUG-165.md y JUG-166.md; capturas logs/jug165/1440x900_plot.png, 1440x900_street.png, logs/jug166/1440x900_cover.png.
Limitaciones conocidas: portón no se vuelve a cerrar ni se rompe; calle arrastrada solo recta (curva: clic en un camino); aplanado con mucha pendiente deja un escalón de 1 m; cobertura con 8 direcciones y 4 m, sin fuego desde arriba ni pasto. De JUG-163: explosión sobre puente hace cráter abajo; la cámara no baja a ver pilas; colisión vieja unos cuadros durante RePág.
Decisiones nuevas: D362, D363.
Próximo incremento concreto: C-11 — obstáculos: alambrada, dientes de dragón, campos minados marcados (cada uno suelto, para ponerlo en cualquier parte).
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (secciones «Parcela» y «Mapa de cobertura»), map_editor_hud.gd (_build_plot_section, _build_cover_section), map_cover_map.gd; game/world/gate_leaf.gd; game/maps/map_object_builder.gd (_build_gate), map_object_catalog.gd, map_data.gd (restore_sections), map_edit_history.gd; tests/suites/test_map_editor.gd (ME-47..49); tools/check_editor_hud.gd.
```

## Avance histórico — parcela, terreno con casa (JUG-164, C-9, D361), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-9 (C-9: parcela, JUG-164); sigue C-10 mapa de cobertura.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 112/0 sin errores del motor (logs/jug164/tests.log); import sin errores de script; recorrido a 1440×900 bien (logs/jug164/check_1440x900.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Edificios › Parcela (J); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug164.
Implementado y validado: herramienta Parcela: un clic pone valla con portón abierto, casa con la fachada a la calle a la distancia pedida y anexos alineados (cocina de verano, bodega, cobertizo, pozo); ancho, fondo, retiro, tipo de valla, portón, espejar y anexos; giro con R; vista previa; un deshacer «Parcela»; aviso de lo que no entra.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-163). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-47 nueva.
Evidencia: docs/tareas/JUG-164.md; capturas logs/jug164/1440x900_plot_preview.png y 1440x900_plot.png.
Limitaciones conocidas: no pinta el suelo de patio ni huerta; la valla no se corta donde choca con lo que ya había; calle con casas (opcional) no hecha; hojas del portón quietas; en ladera el patio no se aplana. De JUG-163: explosión sobre puente hace cráter abajo; la cámara no baja a ver pilas; colisión vieja unos cuadros durante RePág.
Decisiones nuevas: D361.
Próximo incremento concreto: C-10 — mapa de cobertura (doc 18).
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (sección «Parcela»), map_editor_hud.gd (_build_plot_section); game/maps/map_object_catalog.gd (gate_leaf_*), map_edit_history.gd (record_objects con nombre); tests/suites/test_map_editor.gd (ME-47); tools/check_editor_hud.gd.
```

## Avance histórico — caminos: puentes, cruces en X, retoques y rapidez (JUG-163, D360), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-8, los caminos con terraplén (JUG-162) y el arreglo de sus limitaciones (JUG-163); sigue C-9 terreno con casa (rectángulo con valla, casa, portón y anexos alineados).
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 111/0 sin errores del motor (logs/jug163/tests.log); import sin errores de script; recorrido a 1440×900 bien (logs/jug163/check_1440x900.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Caminos (C) › Terraplén › Puente; Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug163.
Implementado y validado: retoques del pincel y sellos sobre una obra que se conservan; puentes (sin tierra, tablero recto, losa, barandas, pilas, colisión, no cortan al de abajo); cruces en X con esquinas redondeadas y a nivel en terraplén; banquina en codos y arcos; RePág ~2,5 veces más rápido (1024 m: ~60 ms); aviso al pegar sobre otra obra.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-162). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». RD-15, RD-16, RD-17 y ME-46 nuevas.
Evidencia: docs/tareas/JUG-163.md; capturas logs/jug163/bridge.png, bridge_side.png, cross.png, elbow.png; tiempos logs/jug163_look1024.log.
Limitaciones conocidas: las casas no siguen al terraplén (fuera del pedido); explosión sobre un puente hace cráter en el terreno de abajo; la cámara del creador no baja a ver las pilas; colisión vieja unos cuadros durante RePág.
Decisiones nuevas: D360.
Próximo incremento concreto: C-9 — terreno con casa: rectángulo con valla, casa, portón y anexos alineados (doc 18, condición del usuario: calle con casas opcional).
Punto de reanudación y archivos relevantes: game/maps/earthwork.gd, road_builder.gd (puentes), road_joins.gd, road_network.gd, map_terrain.gd, map_data.gd, map_edit_history.gd; content/maps/editor/map_editor.gd, map_editor_hud.gd; tests/suites/test_roads.gd (RD-15..17), test_map_editor.gd (ME-46).
```

## Avance histórico — caminos: elegir, terraplén, nodos y uniones (JUG-162, D359), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347). Hechas C-1 a C-8 (JUG-152 a 161) y el pedido de caminos (JUG-162); sigue C-9 terreno con casa.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 107/0 sin errores del motor (logs/jug162/tests.log); import sin errores de script; recorrido a 1440×900 con clics: camino a +2,5 m con vista previa, nodo subido con RePág, T con parche, probar y vuelta bien (logs/jug162/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Caminos (C) o Seleccionar + clic en un camino; Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug162.
Implementado y validado: elegir caminos y nodos; arrastrar, agregar y quitar nodos; terraplén y desmonte por nodo (RePág/AvPág, panel), talud, corona, cunetas; obra rehecha desde el terreno original (mover/borrar devuelve; deshacer exacto, también borrador y capas); vista previa; nodos que se pegan; uniones en T redondeadas y punta con punta; la punta toma la rasante del otro.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-161). Suite completa: la corre el usuario. Rapidez en mapas de 1024 m.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». RD-13, RD-14 y ME-45 nuevas.
Evidencia: docs/tareas/JUG-162.md; capturas logs/jug162/1440x900_road_preview.png, 1440x900_road_joins.png, look_tee.png, look_elbow.png.
Limitaciones conocidas: el pincel de terreno sobre una obra se pierde al rehacerla; la obra mueve el terreno bajo casas cercanas; cruces en X sin esquinas redondeadas; sin puentes; codo sin banquina alrededor.
Decisiones nuevas: D359.
Próximo incremento concreto: C-9 — terreno con casa (rectángulo con valla, casa, portón y anexos alineados).
Punto de reanudación y archivos relevantes: game/maps/earthwork.gd, road_joins.gd, road_network.gd («Uniones»), map_data.gd (Road, earth_base), map_edit_history.gd; content/maps/editor/map_editor.gd (sección «Terraplenes, nodos y uniones»), map_editor_hud.gd (_build_road_section); tests/suites/test_roads.gd (RD-13, RD-14), test_map_editor.gd (ME-45); tools/check_editor_hud.gd.
```

## Avance histórico — sellos de relieve (JUG-161, C-8, D358), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 a C-8 (JUG-152 a 161); sigue C-9 terreno con casa.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 104/0 sin errores del motor (logs/jug161/tests.log); import sin errores de script; recorrido a 1440×900 con meseta y terraplén puesto con el ratón, probar sin problemas y vuelta bien (logs/jug161/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Terreno › Sello (H); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug161.
Implementado y validado: cinco formas de sello con ancho, largo, alto, talud y giro; vista previa del contorno; se suman al terreno con un deshacer; objetos y apariciones siguen; capa bloqueada; rejilla.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-160). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-44 nueva.
Evidencia: docs/tareas/JUG-161.md; capturas logs/jug161/1440x900_stamp_preview.png y _stamp.png.
Limitaciones conocidas: relieve de 2–3 m poco visible desde arriba con suelo texturizado (vista de relieve sugerida para C-10); el sello no queda editable; no toca caminos.
Decisiones nuevas: D358.
Próximo incremento concreto: C-9 — terreno con casa: al poner una casa, aplanar el terreno bajo ella (con talud alrededor) en vez de dejarla flotando o enterrada, como opción.
Punto de reanudación y archivos relevantes: game/maps/terrain_stamp.gd, content/maps/editor/map_editor.gd (sección «Sellos de relieve»), map_editor_hud.gd (_build_stamp_section), tests/suites/test_map_editor.gd (ME-44), tools/check_editor_hud.gd.
```

## Avance histórico — rendimiento y reglas guardadas (JUG-159, D356) y línea de visión (JUG-160, C-7, D357), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 a C-7 (JUG-152 a 160); sigue C-8 sellos de relieve.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 103/0 sin errores del motor (logs/jug160/tests.log); import sin errores de script; recorrido a 1440×900 con recoloreo exacto, visión con el ratón (52 %, 91 ms), probar sin problemas y vuelta bien (logs/jug159/, logs/jug160/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Pincel › Auto (U); Análisis › Visión (O); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug160.
Implementado y validado: pintado automático en hilos sobre copia (1024 m: aplicar 1,0 s / 0,65 s, deshacer 0,06 s), recoloreo solo de colores, reglas guardadas con el mapa (campo auto_rules) y «Sin guardar» al cambiarlas; línea de visión con la regla del juego, posturas, alcance, altura extra, recálculo al cambiar el mapa.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-158). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-42 y ME-43 nuevas.
Evidencia: docs/tareas/JUG-159.md y JUG-160.md; capturas logs/jug159/1440x900_auto_paint.png, logs/jug160/1440x900_viewshed.png.
Limitaciones conocidas: ~1 s la primera vez en 1024 m; regla de agua con C-18; la visión se para sobre el terreno (ventanas con altura extra) y no muestra el campo de 140°.
Decisiones nuevas: D356, D357.
Próximo incremento concreto: C-8 — sellos de relieve: loma, hondonada, terraplén, zanja ancha… colocados como un objeto con tamaño, giro y altura, un deshacer cada uno.
Punto de reanudación y archivos relevantes: content/maps/editor/auto_paint_job.gd, map_viewshed.gd, map_editor.gd (secciones «Pintado automático» y entrada «Visión»), game/maps/map_terrain.gd (refresh_ground), game/maps/map_data.gd (auto_rules), tests/suites/test_map_editor.gd (ME-42, ME-43), tools/check_editor_hud.gd.
```

## Avance histórico — limitaciones del pintado automático y borrar pasto (JUG-158, D355), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 a C-6 (JUG-152 a 158); sigue C-7 línea de visión.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 101/0 sin errores del motor (logs/jug158/tests.log); import sin errores de script; recorrido a 1440×900 con borde irregular y regla de pasto agregada, probar sin problemas y vuelta bien (logs/jug158/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Pincel › Auto (U); Borrador › Borrar cosas (filtro Pasto alto); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug158.
Implementado y validado: reglas libres (hasta 8, subir/bajar/sacar), cerca/lejos de caminos, borde irregular, pasto alto por regla con deshacer, historial solo de lo cambiado (1024 m: 2,8 s), borrador de cosas que saca pasto alto.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-157). Suite completa: la corre el usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-41 nueva.
Evidencia: docs/tareas/JUG-158.md; capturas logs/jug158/1440x900_auto_paint.png y _auto_rules.png.
Limitaciones conocidas: regla de agua con C-18; aplicar en 1024 m congela ~3 s; reglas no se guardan con el mapa.
Decisiones nuevas: D355.
Próximo incremento concreto: C-7 — línea de visión: desde un punto (con altura de ojos parado/agachado/acostado), qué se ve alrededor, teniendo en cuenta terreno, casas y objetos.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (sección «Pintado automático», erase_items_at), game/maps/map_edit_history.gd (note_ground), map_editor_hud.gd (rebuild_auto_rules), tests/suites/test_map_editor.gd (ME-41), tools/check_editor_hud.gd.
```

## Avance histórico — pintado automático del suelo (JUG-157, C-6, D354), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 a C-6 (JUG-152 a 157); sigue C-7 línea de visión.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 100/0 sin errores del motor (logs/jug157/tests.log); import sin errores de script; recorrido a 1440×900 con loma, pozo y pintado automático, probar sin problemas y vuelta bien (logs/jug157/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Pincel › Auto (U); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug157.
Implementado y validado: tres reglas por pendiente/altura con suavidad, aplicar a todo el mapa o con pincel, un deshacer cada vez; corrección pintando encima con marca de pintado a mano guardada y con deshacer; «No tocar lo pintado a mano»; aviso si no entran texturas; capa bloqueada.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-156).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-40 nueva.
Evidencia: docs/tareas/JUG-157.md; captura logs/jug157/1440x900_auto_paint.png.
Limitaciones conocidas: tres reglas fijas; sin reglas por agua/caminos ni ruido; aplicar en mapas de 1024 m puede tardar; pasto alto no automático; suite completa no corrida.
Decisiones nuevas: D354.
Próximo incremento concreto: C-7 — línea de visión: desde un punto (con altura de ojos parado/agachado/acostado), qué se ve alrededor, teniendo en cuenta terreno, casas y objetos.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (sección «Pintado automático»), game/maps/map_data.gd (ground_manual), game/maps/map_edit_history.gd (manual_before/after), map_editor_hud.gd (_build_auto_paint), tests/suites/test_map_editor.gd (ME-40), tools/check_editor_hud.gd.
```

## Avance histórico — pincel de dispersión (JUG-156, C-5, D353), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 a C-5 (JUG-152 a 156); sigue C-6 pintado automático.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 99/0 sin errores del motor (logs/jug156/tests.log); import sin errores de script; recorrido a 1440×900 con dispersión arrastrando, probar sin problemas y vuelta bien (logs/jug156/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Objetos › Dispersar (K); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug156.
Implementado y validado: pincel de dispersión con varios objetos, densidad, separación, tamaño y giro al azar, sin pisar objetos/caminos/apariciones, Mayús saca, un deshacer por trazo, capa bloqueada; params.scale escala huella, malla, colisión y cobertura.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-155).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-39 nueva (y comprobado que falla sin la regla de apariciones).
Evidencia: docs/tareas/JUG-156.md; capturas logs/jug156/1440x900_scatter.png y _scatter_drag.png.
Limitaciones conocidas: sin arbustos ni escombros todavía (C-14, C-19); separación aproximada; sin campo de tamaño para objetos ya puestos; suite completa no corrida.
Decisiones nuevas: D353.
Próximo incremento concreto: C-6 — pintado automático del suelo por pendiente o altura, corregible pintando encima.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (sección «Pincel de dispersión»), game/maps/map_object_builder.gd (object_scale/sized_definition), map_editor_hud.gd (sección Dispersar), tests/suites/test_map_editor.gd (ME-39), tools/check_editor_hud.gd (_hover, _drag).
```

## Avance histórico — ejes propios, lugares ocupados y plantillas (JUG-155, C-4, D351, D352), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 a C-4 (JUG-152 a 155); sigue C-5 pincel de dispersión.
Última entrega comprobada: boot,map_editor,roads,craters,trenches 83/0 sin errores del motor (logs/jug155/tests.log); import sin errores de script; recorrido a 1440×900 con plantilla, vista previa y rejilla girada, vuelta de probar bien (logs/jug155/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Seleccionar › «Guardar como plantilla…»; Objetos › Plantillas (T); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug155.
Implementado y validado: ejes del elegido para rejilla/alinear/repartir; rejilla con profundidad; repetir salteando lugares ocupados; plantillas guardadas en user:// con lista, vista previa, giro, rejilla, renombrar y borrar.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-154).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-38 nueva.
Evidencia: docs/tareas/JUG-155.md; captura logs/jug155/1440x900_template_ghost.png.
Limitaciones conocidas: plantillas solo con objetos, casas y vallas; la vista previa no avisa si pisa algo; sin plantillas de fábrica; las de JUG-151 a 153 siguen; suite completa no corrida.
Decisiones nuevas: D351, D352.
Próximo incremento concreto: C-5 — pincel de dispersión: elegir varios objetos del catálogo (y luego arbustos/escombros), densidad, radio, giro y tamaño al azar, separación mínima (con footprints_overlap), borrar con Mayús, un deshacer por trazo.
Punto de reanudación y archivos relevantes: game/maps/map_templates.gd, content/maps/editor/map_editor.gd (secciones «Ejes propios…» y «Plantillas propias»), map_editor_hud.gd (refresh_templates, fila Ejes), tests/suites/test_map_editor.gd (ME-38), tools/check_editor_hud.gd.
```

## Avance histórico — repetir, alinear y rejilla del creador (JUG-154, C-3, D350), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 regla, C-2 selección múltiple y C-3 repetir/alinear/rejilla (JUG-152 a 154); sigue C-4 plantillas propias.
Última entrega comprobada: boot,map_editor,roads,craters,trenches 82/0 sin errores del motor (logs/jug154/tests.log); import sin errores de script; recorrido a 1440×900 con fila de casas repetida y rejilla dibujada, vuelta de probar bien (logs/jug154/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Seleccionar (9), tecla G; Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug154.
Implementado y validado: rejilla al colocar, arrastrar, pegar y vallas, dibujada alrededor del ratón; repetir en rejilla (giro, casas variadas, tope); alinear X/Z, repartir, igualar giro; un deshacer por operación.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-153).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-37 nueva.
Evidencia: docs/tareas/JUG-154.md; captura logs/jug154/1440x900_repeat_grid.png.
Limitaciones conocidas: rejilla y alinear en ejes del mapa (no siguen el giro); rejilla dibujada sin profundidad; repetir no evita encimarse; las de JUG-151 a 153 siguen; suite completa no corrida.
Decisiones nuevas: D350.
Próximo incremento concreto: C-4 — plantillas propias: guardar la selección (objetos con su capa relativa) como plantilla con nombre en user://, lista en la página Objetos, poner una plantilla con vista previa, giro y rejilla, un deshacer; borrar y renombrar plantillas.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (sección «Repetir, alinear y rejilla», copy_selection/paste_selection como base de plantillas), map_editor_hud.gd (_build_selection_section), tests/suites/test_map_editor.gd (ME-37), tools/check_editor_hud.gd.
```

## Avance histórico — selección múltiple del creador (JUG-153, C-2, D349), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347, orden C-1…C-19 en el doc 18). Hechas C-1 regla (JUG-152) y C-2 selección múltiple (JUG-153); sigue C-3 repetir en fila o rejilla, alinear y ajustar a la rejilla.
Última entrega comprobada: boot,map_editor,roads,craters,trenches 81/0 sin errores del motor (logs/jug153/tests.log); import sin errores de script; recorrido a 1440×900 con caja arrastrada por eventos de ratón (3 de 3) y vuelta de probar bien (logs/jug153/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → Seleccionar (9); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug153.
Implementado y validado: caja de selección, Mayús/Ctrl+clic, Ctrl+A, Esc; mover arrastrando, girar alrededor del centro, borrar y pasar de capa en grupo con un deshacer cada uno; copiar/pegar/duplicar (Ctrl+C/V/D) con IDs nuevos, también entre mapas; anillos por elegido; inspector de grupo.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-152).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-36 nueva.
Evidencia: docs/tareas/JUG-153.md; capturas logs/jug153/1440x900_select_box.png y 1440x900_group.png.
Limitaciones conocidas: sin flechas ni anillo para mover y girar el grupo; la caja dibujada puede pasar sobre la barra de estado; apariciones y caminos fuera de la selección múltiple; las de JUG-151/152 siguen; suite completa no corrida.
Decisiones nuevas: D349.
Próximo incremento concreto: C-3 — repetir la selección en fila o rejilla (cantidad y separación), alinear y distribuir, y ajustar a la rejilla al colocar y mover.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (sección «Selección múltiple», _select_press, _end_box, setter de selected_id), map_editor_hud.gd (_build_selection_section, show_select_box), tests/suites/test_map_editor.gd (ME-36), tools/check_editor_hud.gd (_drag).
```

## Avance histórico — regla del creador (JUG-152, C-1, D348), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, herramientas de autor C (D347: 19 herramientas, de fácil a difícil, orden C-1…C-19 en el doc 18). C-1 regla hecha (JUG-152); sigue C-2 selección múltiple con caja.
Última entrega comprobada: boot,map_editor,roads 62/0 sin errores del motor (logs/jug152/tests.log); import sin errores de script; recorrido a 1440×900 con captura de la regla (logs/jug152/).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas → «Análisis» (o tecla M); Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug152.
Implementado y validado: regla con puntos sobre el terreno, tramo provisorio al ratón, carteles por tramo y total, panel con largo en planta y sobre el terreno, desnivel, sube/baja, pendiente más fuerte y tramos; Retroceso, Enter, doble clic, clic derecho y Esc; no toca el mapa ni el historial.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-151).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-35 nueva.
Evidencia: docs/tareas/JUG-152.md.
Limitaciones conocidas: la regla mide sobre el terreno (no alturas de techos) y no arrastra puntos; las de JUG-151 siguen; suite completa no corrida.
Decisiones nuevas: D347 (lista y orden de C), D348.
Próximo incremento concreto: C-2 — selección múltiple con caja (arrastrar en Seleccionar, Mayús/Ctrl para sumar y quitar), mover, girar, borrar, copiar y pegar el grupo con un solo deshacer.
Punto de reanudación y archivos relevantes: content/maps/editor/map_ruler.gd, map_editor.gd (MEASURE, _measure_input), map_editor_hud.gd (página analysis), editor_icon.gd, tests/suites/test_map_editor.gd (ME-35), tools/check_editor_hud.gd; selección actual en map_editor.gd (selected_id, _begin_drag, gizmo).
```

## Avance histórico — capas guardadas, borrador y cubo del creador (JUG-151, D345, D346), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, JUG-151 (limitaciones de JUG-150 + A capas guardadas + B borrador y cubo). Siguen C (herramientas de autor: a charlar con el usuario) y D (sonido, zonas, pruebas). WB-6: faltan las trincheras en el creador.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 94/0 sin errores del motor (logs/jug151/tests.log); import sin errores de script (logs/jug151/import.log); recorrido a 1440×900 y 1280×720 bien, con partida real y vuelta (historial 9 → 9 pasos) (logs/jug151/check_*.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas; Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug151.
Implementado y validado: formato de mapa v2 con capas y grupos (layers, layer_id; v1 migra a las capas por defecto); panel Capas: crear, renombrar, grupos anidados, mover a grupo, subir/bajar, aislar, mostrar todo, copiar/pegar con IDs nuevos (también entre mapas), borrar (con todo o pasando a su capa), destino de lo nuevo con «Automático», «Capa» en el objeto elegido; ocultar/bloquear heredados y guardados; historial que sobrevive a probar; Tab con orden fijo; «Borrar cosas» (X) con filtros y corte de caminos, «Borrar suelo» (N), «Cubo» (F) de suelo o pasto, contiguo/todo el mapa/rectángulo con tolerancia.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-150).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». ME-32 ampliada (Tab, historial al probar); ME-33 (capas) y ME-34 (borrador y cubo) nuevas.
Evidencia: docs/tareas/JUG-151.md; capturas logs/jug151/*_layers_bucket.png y demás.
Limitaciones conocidas: el borrador de caminos solo borra puntos de control; el cubo deja borde de 1 m y no tiene vista previa del contiguo; una capa oculta conserva sus colisiones en el editor; capas sin arrastrar con el ratón; suite completa no corrida.
Decisiones nuevas: D345, D346.
Próximo incremento concreto: charlar con el usuario las herramientas de C y elegir el primer incremento; D después.
Punto de reanudación y archivos relevantes: game/maps/map_data.gd (Layer, capas), game/maps/map_edit_history.gd (snapshot, adopt), content/maps/editor/map_editor.gd (capas, borrador, cubo), map_editor_hud.gd (árbol de capas, Cubo, Tab), editor_icon.gd, tests/suites/test_map_editor.gd (ME-32..34), tools/check_editor_hud.gd.
```

## Avance histórico — HUD nuevo del creador de mapas (JUG-150, D344), 27/11/2026

```text
Hito y tarjeta activos: creador de mapas, HUD nuevo (JUG-150, primer incremento: paridad, capas por tipo e historial). Siguen A (capas guardadas en el formato), B (borrador y cubo), C (herramientas de autor), D (sonido, zonas, pruebas). WB-6: faltan las trincheras en el creador.
Última entrega comprobada: boot,map_editor,roads,craters,trenches,blast_effects,explosions 92/0 sin errores del motor (logs/jug150/tests.log); recorrido de aceptación a 1440×900 y 1280×720 bien (logs/jug150/check_*.log); capturas logs/jug150/*.png. Suite completa no corrida desde JUG-136.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → Creador de mapas; Godot --resolution 1440x900 --path . --script res://tools/check_editor_hud.gd -- logs/jug150 [--old <mapa>].
Implementado y validado: barra superior con menú Escenario (nuevo, cargar, validar, borrar campo con confirmación, salir), «Guardado/Sin guardar», páginas de herramientas, inspector contextual (casa, edificio elegido con aplanar y asentar separados, caminos con botones de trazado), Capas por tipo con ojo y candado (grupos heredan), Historial con salto, barra de estado; atajos iguales; escribir en un campo no dispara atajos ni mueve la cámara; paneles sin robar el ratón fuera; volver de probar recupera la sesión.
Implementado sin validar: que el usuario lo vea con mouse y teclado reales (también JUG-136 a JUG-149).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-150.md (incluye la tabla de inventario función → lugar → atajo → verificación).
Limitaciones conocidas: capas no guardadas, historial al probar y Tab: resueltas en JUG-151; sin sonido ni zonas (D).
Decisiones nuevas: D344.
Próximo incremento concreto: A — capas guardadas en el formato del mapa (layers y layer_id, migración de mapas viejos), crear/renombrar/agrupar/reordenar/copiar/pegar.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor_hud.gd, editor_theme.gd, editor_icon.gd, map_editor.gd (capas de edición, sesión), game/maps/map_edit_history.gd (entries), tests/suites/test_map_editor.gd (ME-32), tools/check_editor_hud.gd.
```

## Avance histórico — banquina de tierra con pasto 3D, piedras y cunetas (JUG-149, D343), 27/11/2026

```text
Hito y tarjeta activos: WB-6 caminos (JUG-145 a 149 hechas); falta de WB-6 las trincheras puestas en el creador. WB-7/8 después.
Última entrega comprobada: roads,map_editor,craters,trenches,blast_effects,explosions 80/0 sin errores del motor (logs/jug149/tests.log). Tiempos logs/jug149/profile.log; capturas logs/jug149/final. Suite completa no corrida desde JUG-136.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → «C · Camino» (banquina de tierra; casillas «Aplanar el terreno debajo» y «Cunetas a los costados»); tools/capture_roads.gd, tools/capture_road_editor.gd, tools/profile_roads.gd.
Implementado y validado: banquina de tierra con relieve, pasto 3D y piedras sueltas (también en caminos de tierra); cunetas al aplanar con deshacer; pasto y piedras diferidos al rehacer; height_at más rápido; camino de 508 m al soltar 95 ms.
Implementado sin validar: que el usuario lo vea (también JUG-136 a JUG-148).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-149.md.
Limitaciones conocidas: vista previa sin banquina y nombres de texturas descargadas (el usuario los deja así); pasto de banquina no se quema; piedras sin colisión; cuneta suave por la rejilla de 1 m.
Decisiones nuevas: D343.
Próximo incremento concreto: según el usuario: trincheras en el creador (resto de WB-6) o suite completa.
Punto de reanudación y archivos relevantes: game/maps/road_builder.gd (_shoulder, _scatter), game/maps/road_network.gd (_add_scatter, cola), game/maps/map_data.gd (height_at), content/maps/editor/map_editor.gd (flatten_under, road_ditch), tests/suites/test_roads.gd.
```

## Avance histórico — bordes irregulares, banquina y texturas de los caminos (JUG-148, D342), 27/11/2026

```text
Hito y tarjeta activos: WB-6 caminos (JUG-145 a 148 hechas); falta de WB-6 las trincheras puestas en el creador. WB-7/8 después.
Última entrega comprobada: roads,map_editor,craters,trenches,blast_effects,explosions 78/0 sin errores del motor (logs/jug148/tests.log). Tiempos logs/jug148/profile.log; capturas logs/jug148/v3. Suite completa no corrida desde JUG-136.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → «C · Camino»: «Superficie del camino», «Banquina a cada lado (m)», «Textura de la banquina»; el camino elegido (puntos grandes) se cambia con esos controles; Esc lo suelta. tools/capture_roads.gd.
Implementado y validado: borde del asfalto irregular; banquina de ripio y pasto deshilachada; textura de superficie y de banquina por camino (descargadas incluidas), guardadas con el mapa; camino elegido con deshacer (deslizador en un paso).
Implementado sin validar: que el usuario lo vea (también JUG-136 a JUG-147).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-148.md.
Limitaciones conocidas: banquina sin relieve ni pasto 3D; tierra sin banquina; vista previa al trazar sin banquina; texturas descargadas con nombre de carpeta; armado de un camino de 508 m 112 ms.
Decisiones nuevas: D342.
Próximo incremento concreto: según el usuario: trincheras en el creador (resto de WB-6) o suite completa.
Punto de reanudación y archivos relevantes: game/maps/road_builder.gd (_layout, _shoulder), game/maps/road_network.gd (materiales), game/maps/road.gdshader, game/maps/map_data.gd (Road), content/maps/editor/map_editor.gd (choose_road, _change_chosen_road), game/maps/map_edit_history.gd, tests/suites/test_roads.gd.
```

## Avance histórico — limitaciones de los caminos resueltas (JUG-147, D341), 27/11/2026

```text
Hito y tarjeta activos: WB-6 caminos (JUG-145, 146 y 147 hechas); falta de WB-6 las trincheras puestas en el creador. WB-7/8 después.
Última entrega comprobada: roads 11/0 (logs/jug147/tests_roads.log); con map_editor, craters, trenches, blast_effects y explosions 76 comprobaciones, 75 bien y RD-07 mal porque la prueba no conocía la franja del borde; corregida, roads 11/0. Tiempos logs/jug147/profile.log; capturas logs/jug147/v1 y v2. Suite completa no corrida desde JUG-136.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador → «C · Camino» (casilla «Aplanar el terreno debajo»); probar → F7 artillería o granada sobre el asfalto; tools/capture_roads.gd, tools/capture_road_editor.gd, tools/profile_roads.gd.
Implementado y validado: cruces con prioridad y línea cortada; aplanado con deshacer; curvas cerradas sin pliegues; granada sobre el asfalto sin cráter (marca); trozos con colisión; tramos de 24 m con 32 impactos y reconstrucción parcial; arrastre con malla liviana y eventos del ratón (RD-10); arreglo: Ctrl+clic ahora se deshace.
Implementado sin validar: que el usuario lo vea (también JUG-136 a JUG-146).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-147.md.
Limitaciones conocidas: horquillas muy cerradas en punta del lado de adentro; cruces sin chaflanes; el aplanado no se deshace al mover el camino (Ctrl+Z sí) y no acomoda objetos; cráter en camino de 500 m ≈ 76 ms.
Decisiones nuevas: D341.
Próximo incremento concreto: según el usuario: trincheras en el creador (resto de WB-6) o suite completa.
Punto de reanudación y archivos relevantes: game/maps/road_builder.gd, game/maps/road_network.gd, game/maps/road.gdshader, game/maps/crater_service.gd (blocks_crater), content/maps/editor/map_editor.gd (flatten_under, _road_input), game/maps/map_edit_history.gd, content/maps/play/map_lab.gd, tests/suites/test_roads.gd.
```

## Avance histórico — caminos con herramienta de línea y asfalto que se rompe (JUG-145/146, D339/D340), 27/11/2026

```text
Hito y tarjeta activos: WB-6 caminos (JUG-145 y JUG-146 hechas); falta de WB-6 las trincheras puestas en el creador. WB-7/8 después.
Última entrega comprobada: roads 6/0 (logs/jug145/tests_roads.log); map_editor, craters, trenches, blast_effects y explosions 66/0 (logs/jug145/tests_related.log); capturas logs/jug145/v3 y v4. Suite completa no corrida desde JUG-136.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador de mapas → «C · Camino» (clic, clic derecho para terminar; arrastrar puntos; Ctrl+clic agrega curva) → probar → F7 artillería sobre el asfalto; tools/capture_roads.gd -- <carpeta>; tools/capture_road_editor.gd -- <carpeta>.
Implementado y validado: caminos de asfalto (carpeta elevada 8 cm con bisel y colisión) y de tierra (huellas que siguen la curva); curvas a medida; deshacer; la carpeta se parte con los cráteres (hueco, corte con carpeta y ripio, placas, grietas, hollín, trozos) y el cráter conserva su tierra; daño guardado con el campo.
Implementado sin validar: que el usuario lo vea (también JUG-136 a JUG-144); arrastre de puntos con el ratón real (las pruebas llaman a las funciones).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-145.md, docs/tareas/JUG-146.md.
Limitaciones conocidas: sin empalmes en cruces ni aplanado del terreno; curvas muy cerradas se pliegan; explosiones sin cráter no dañan el asfalto; trozos solo dibujo.
Decisiones nuevas: D339, D340.
Próximo incremento concreto: según el usuario: trincheras puestas en el creador (resto de WB-6), empalmes de cruces, o suite completa.
Punto de reanudación y archivos relevantes: game/maps/road_path.gd, game/maps/road_builder.gd, game/maps/road_network.gd, game/maps/road.gdshader, game/maps/map_data.gd (Road), content/maps/editor/map_editor.gd (Caminos), game/maps/map_edit_history.gd (record_road), content/maps/play/map_lab.gd (roads), tests/suites/test_roads.gd.
```

## Avance histórico — suelos procedurales y suelo más barato (JUG-144, D338), 27/11/2026

```text
Hito y tarjeta activos: abaratar el suelo antes de WB-6 (pedido del usuario). JUG-144 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: map_editor, craters y trenches 51/0 (logs/jug144/tests.log); blast_effects y explosions 16/0 (logs/jug144/tests_blast.log); medidas y capturas en logs/jug144. Suite completa no corrida desde JUG-136.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: creador de mapas → «P · Pintar suelo» → suelos «(procedural)»; tools/profile_ground.gd -- [plain|downloaded|procedural|layers=a,b,c,d] <carpeta>; tools/generate_ground.gd (después reimportar).
Implementado y validado: 10 suelos procedurales sin patrón visible, apenas pixelados de cerca; shader con dos suelos por punto; vista RTS 3,20 → 0,50 ms de GPU; descargadas con mipmaps (0,48 ms); giro por capa guardado.
Implementado sin validar: el panel del creador con el deslizador de giro (no visto a ojo); que el usuario vea JUG-136 a JUG-144.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-144.md.
Limitaciones conocidas: el giro no entra en deshacer; el camino de tierra no tiene huellas de rueda (irán con WB-6); el tercer suelo de una esquina no se dibuja; las descargadas sin compresión de video.
Decisiones nuevas: D338.
Próximo incremento concreto: según el usuario. Plan: suite completa y WB-6 (caminos y trincheras en el creador).
Punto de reanudación y archivos relevantes: game/maps/procedural_ground.gd, tools/generate_ground.gd, game/maps/terrain_layers.gdshader (ground_layer, read_layer, variación grande), game/maps/texture_library.gd, game/maps/map_terrain.gd (_update_material), game/maps/map_data.gd (ground_angles), content/maps/editor/map_editor.gd (set_ground_angle), tools/profile_ground.gd, tests/suites/test_map_editor.gd (ME-31).
```

## Avance histórico — límite de profundidad de los cráteres que no se corre al guardar (JUG-143, D337), 26/11/2026

```text
Hito y tarjeta activos: F8 cráteres terminados (JUG-142 y JUG-143). WB-6/7/8 en pausa: lo siguiente según el usuario.
Última entrega comprobada: craters 8/0 (logs/jug143/craters.log). Suite completa no corrida desde JUG-136.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: mapa del creador → probar → disparar mortero/artillería en el mismo punto → «Guardar el campo» → volver a probar y seguir disparando: el fondo no pasa de 2,5 m.
Implementado y validado: el límite se mide desde el suelo de antes de cualquier cráter (CraterService.ground_heights); CR-07 con tres guardados.
Implementado sin validar: el ciclo guardar/volver a probar a mano en el juego; que el usuario vea JUG-136 a JUG-143.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-143.md.
Limitaciones conocidas: un mapa guardado con el pozo hondo antes del arreglo conserva el hoyo hasta «Borrar el campo».
Decisiones nuevas: D337.
Próximo incremento concreto: según el usuario. Plan: WB-6 (caminos y trincheras en el creador), luego WB-7 (mapas grandes) y WB-8 (addons).
Punto de reanudación y archivos relevantes: game/maps/crater_service.gd (ground_heights, undone_heights, make_crater, undo_terrain), tests/suites/test_craters.gd (CR-07).
```

## Avance histórico — cráteres con barro más grande y relieve irregular (JUG-142, D336), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314); F8 cráteres. JUG-142 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: craters 7/0 (logs/jug142/craters.log); craters, explosions y blast_effects 21/0 (logs/jug142/tests.log); capturas logs/jug142/v3. Suite completa no corrida.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier campo → disparo de prueba de mortero o artillería; o tools/capture_craters.gd -- <carpeta>.
Implementado y validado: barro del cráter repetido cada 6 m con segunda escala; cráteres de contorno, labio y fondo irregulares, iguales para el mismo impacto; navegación dentro del cráter sigue bien.
Implementado sin validar: que el usuario lo vea (también JUG-136 a JUG-141).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-142.md.
Limitaciones conocidas: en cráteres chicos la irregularidad casi no se nota (rejilla de 1 m); la mancha de tierra sigue casi redonda.
Decisiones nuevas: D336.
Próximo incremento concreto: según el usuario.
Punto de reanudación y archivos relevantes: game/maps/terrain_crater.gd (shape_for, profile_at, IRREGULAR_RADIUS, RIM_*, INNER_LUMPS), game/maps/map_terrain.gd (CRATER_SOIL_TILE_M), game/maps/terrain_layers.gdshader (muv2), tools/capture_craters.gd, tests/suites/test_craters.gd (CR-06).
```

## Avance histórico — final del humo de granada como el de las explosiones (JUG-141, D335), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-141 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: entry_support, blast_effects, explosions y gas 24/0 (logs/jug141/related.log); capturas logs/jug141/v7; profile_smoke grenade (logs/jug141/profile.log). Suite completa no corrida.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier campo → «Disparo de prueba: Granada de humo» y clic; o tools/capture_smoke_grenade.gd.
Implementado y validado: núcleo de coliflor que va viento abajo en una dirección; bordes y final deshilachados como el humo de las explosiones, sin algodones, con más movimiento.
Implementado sin validar: que el usuario lo vea (también JUG-136, JUG-137, JUG-139 y JUG-140).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-141.md.
Limitaciones conocidas: desde arriba la coliflor se nota poco; la caja que tapa la vista no lee la densidad del fluido.
Decisiones nuevas: D335.
Próximo incremento concreto: según el usuario.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.glsl (white_here, tail, WHITE_STEER, WHITE_TAIL_GUST, WHITE_THIN_RATE), game/effects/smoke_volume.gdshader (billow, billow_from/full), game/effects/smoke_fluid.gd (SOURCE_WOBBLE, abanico). Después de editar un .glsl hay que reimportar.
```

## Avance histórico — humo de granada bajo, de 20 m, y rendimiento (JUG-140, D334), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-140 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: entry_support, blast_effects, explosions y gas 24/0 (logs/jug140/related.log); capturas logs/jug140/v6; profile_smoke grenade (profile4.log) y three. Suite completa no corrida.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier campo → «Disparo de prueba: Granada de humo» y clic; o tools/capture_smoke_grenade.gd.
Implementado y validado: humo de granada en capa baja que se arrastra viento abajo hasta 20 m y se difumina desde 15 m; lo que tapa la vista igual (difuminado: media densidad); varias granadas o explosiones cercanas comparten volumen (tres granadas: de 158 a 329 fps de cerca).
Implementado sin validar: que el usuario lo vea (también JUG-136, JUG-137 y JUG-139); dos explosiones juntas en un mismo volumen, a ojo.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-140.md.
Limitaciones conocidas: desde arriba la capa se ve plana; la caja que tapa la vista no lee la densidad del fluido.
Decisiones nuevas: D334.
Próximo incremento concreto: según el usuario.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.glsl (WHITE_*), game/effects/smoke_fluid.gd (contains, _reach, REACH_SLOTS, add_smoke_source), game/combat/smoke_service.gd (REACH_*, _stretch, blocks), tests/suites/test_blast_effects.gd (SG-03). Después de editar un .glsl hay que reimportar.
```

## Avance histórico — humo de granada denso, de coliflor, que tapa la vista (JUG-139, D333), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-139 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: entry_support, blast_effects, explosions y gas 23/0 (logs/jug139/related.log); wounds 11/0 (logs/jug139/wounds2.log; WD-06 falló una vez, intermitente, sin relación); capturas logs/jug139/v9 y explosion; profile_smoke grenade y three. Suite completa no corrida.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: cualquier campo → «Disparo de prueba: Granada de humo» y clic; o tools/capture_smoke_grenade.gd.
Implementado y validado: humo de granada compacto de bultos redondos con sombra; el viento lo corre despacio y sin serpentear; misma física (paredes, habitaciones, puertas); lo que tapa la vista afuera mide 6 × 3,5 × 6 m y se estira viento abajo; opción de disparo de prueba.
Implementado sin validar: que el usuario lo vea (también JUG-136 y JUG-137).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-139.md.
Limitaciones conocidas: la caja que tapa la vista no lee la densidad del fluido; de cerca los bultos «nadan» un poco cuando la nube se corre.
Decisiones nuevas: D333.
Próximo incremento concreto: según el usuario.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.glsl (WHITE_*), game/effects/smoke_volume.gdshader (billows, billow_*), game/effects/smoke_fluid.gd (SOURCE_*, DEFAULT_WIND, WHITE_DRIFT), game/combat/smoke_service.gd (drift, _stretch), game/ui/field_tools.gd (TEST_FIRE_SMOKE), content/maps/labs/lab.gd (test_smoke), tools/profile_smoke.gd (grenade). Ojo: después de editar un .glsl hay que reimportar (--import).
```

## Avance histórico — granada de humo con el humo volumétrico (JUG-138, D332), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-138 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: entry_support, blast_effects, explosions y gas 21/0 (logs/jug138/related.log); SG-01 nueva (logs/jug138/be.log); capturas logs/jug138/v3 (campo y casa) y explosion_road; profile_smoke three (logs/jug138/profile2.log). Suite completa no corrida.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)» o cualquier campo: un soldado con granada de humo (o tools/capture_smoke_grenade.gd).
Implementado y validado: el bote de la granada de humo echa humo blanco en el fluido (choca, llena habitaciones, sale por puertas y ventanas, lo lleva el viento) durante 30 s y se aclara al apagarse; sin GPU, la caja de antes. Lo que tapa la vista no cambia.
Implementado sin validar: que el usuario lo vea (también JUG-136 y JUG-137).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-138.md.
Limitaciones conocidas: la parte que el viento estira no tapa la vista y la caja no sigue al viento; bordes más suaves que en la foto; no medí aparte la pantalla llena de humo de granada.
Decisiones nuevas: D332.
Próximo incremento concreto: según el usuario; posible: que lo que tapa la vista siga a la nube visible (caja con viento o densidad del fluido, paso 5 de D314).
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd (add_smoke_source, SOURCE_*, WHITE_FADE_*), game/effects/smoke_fluid.glsl (tint.a, c.w), game/effects/smoke_volume.gdshader (white_smoke_albedo), game/effects/smoke_volumes.gd, game/combat/smoke_service.gd (visual_sink), content/maps/labs/lab.gd, tools/capture_smoke_grenade.gd.
```

## Avance histórico — impactos de la tierra que cae (JUG-137, D331), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-137 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: blast_effects, explosions y gas 17/0 (logs/jug137/related.log; BE-06 nueva); capturas logs/jug137/grass5 y road5; profile_smoke three. Suite completa no corrida (a pedido del usuario).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7; mirar los 3 s después de la explosión (U: cámara lenta).
Implementado y validado: tierra que vuelve a caer sin dibujarse (EjectaImpacts): ~70 golpes de un 155 mm a 5–30 m durante ~3 s, cada uno con un poco de polvo del color del suelo, salpicado hacia adelante.
Implementado sin validar: que el usuario lo vea (también JUG-136).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-137.md.
Limitaciones conocidas: sin frenado ni rebote; atraviesan lo que haya antes de los 7 m de bajada (solo dibujo); fuera del volumen de humo el golpe no se ve.
Decisiones nuevas: D331.
Próximo incremento concreto: según el usuario.
Punto de reanudación y archivos relevantes: game/effects/ejecta_impacts.gd, game/combat/explosion_effect.gd (impacts, IMPACTS_*), game/effects/smoke_fluid.gd (add_impact_dust, IMPACT_*), game/effects/smoke_volumes.gd.
```

## Avance histórico — polvo del color del suelo y rejilla fina opcional (JUG-136, D330), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-136 hecha. JUG-134 y JUG-135 aprobadas por el usuario en el juego. WB-6/7/8 en pausa.
Última entrega comprobada: blast_effects, explosions y gas 16/0 (logs/jug136/related.log); suite completa 2152 comprobaciones con 2 fallos (blast_effects no cargó porque se estaba editando para JUG-137 durante la corrida; aparte pasó 6/0, logs/jug136/full_tests.log); capturas logs/jug136 (pasto, asfalto, barro, casa, rejilla fina); profile_smoke three / fine / ground.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 en el pasto, la franja de asfalto (sur), el barro (oeste) o dentro de la casa; J alterna la rejilla fina; U cámara lenta.
Implementado y validado: el polvo de cada explosión toma el color del suelo (textura `tint` que viaja con el polvo; GroundDust por capas de suelo; revoque dentro de casas); bocanadas de terrones del color de donde pegan; rejilla fina de 0,375 m como opción (J). El laboratorio de explosiones tiene suelos pintados.
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-136.md.
Limitaciones conocidas: color por categoría de textura (no por la imagen); algo alto que no sea casa daría polvo de revoque; la rejilla fina cuesta ~3 veces la simulación (de 292 a 145 fps a 25 m) y ~95 MB por volumen; el suelo con 4 texturas cuesta ~1,9 ms de GPU (hallazgo, no de esta tarjeta).
Decisiones nuevas: D330.
Próximo incremento concreto: según el usuario: abaratar el shader del suelo con texturas (1,9 ms de GPU), o volver a F8 / WB-6/7/8.
Punto de reanudación y archivos relevantes: game/effects/ground_dust.gd, game/effects/smoke_fluid.gd (tint, use_fine_grid), game/effects/smoke_fluid.glsl (tint, SOLID), game/effects/smoke_volume.gdshader (tint), game/effects/smoke_volumes.gd, content/maps/play/map_lab.gd (_paint_explosion_lab_ground, J).
```

## Avance histórico — rendimiento de las explosiones: trocitos en GPU (JUG-135, D329), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-135 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: blast_effects 5/0; suite completa 2155/0 (logs/jug135/full_tests.log); capturas logs/jug135/v1; profile_smoke three wait 0.05.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 o «Disparo de prueba».
Implementado y validado: trocitos movidos por la GPU con choques comprobados por adelantado (agenda por cuadro); barrido de SolidField más barato; cola de inyecciones del humo en un solo arreglo. Tres 155 mm, primer segundo, cámara cerca: de 76 a 138–147 fps.
Implementado sin validar: nada (el usuario lo aprobó en el juego el 26/11).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-135.md.
Limitaciones conocidas: un trocito puede atravesar algo que cambie en su tramo ya comprobado (solo dibujo).
Decisiones nuevas: D329.
Próximo incremento concreto: según el usuario; lo que queda de CPU es la física y el resto del humo (~1,7 ms al principio).
Punto de reanudación y archivos relevantes: game/effects/ejecta_streaks.gd, game/effects/streak.gdshader, game/world/solid_field.gd (region_is_empty, sweep), game/effects/smoke_fluid.gd (_pending).
```

## Avance histórico — explosiones que se forman más rápido; experimental eliminado (JUG-134, D328), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-134 hecha. WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, lab_orders, boot, craters 70/0 (logs/jug134/related_tests.log); capturas logs/jug134/v1; profile_smoke a 0,2 s.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 o «Disparo de prueba».
Implementado y validado: se quitó el «152 mm experimental» y la tierra que cae; los chorros de todas las explosiones salen ~3,5 veces más rápido y se frenan (misma forma final). La neblina barata de JUG-133 sigue.
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: suite completa 2155/0 (logs/jug134/full_tests.log), más lo de «Última entrega comprobada».
Evidencia: docs/tareas/JUG-134.md.
Limitaciones conocidas: no se capturó cada calibre por separado.
Decisiones nuevas: D328.
Próximo incremento concreto: según lo que diga el usuario al verlo.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd (_step_emitters, JET_WARP, JET_WARP_SECONDS).
```

## Avance histórico — 152 mm experimental con tierra que cae, y neblina barata (JUG-133, D327), 26/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-133 hecha. Las mejoras nuevas se prueban en «152 mm experimental». WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, lab_orders, boot, craters 70/0 (logs/jug133/related_tests.log); capturas logs/jug133; profile_smoke a 15 y 30 s.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; «Disparo de prueba: 152 mm experimental» o F7 con Mayús+F7.
Implementado y validado: copia del 152 mm con tierra fina que cae en cortinas; la neblina que queda se dibuja barata y se disipa antes (GPU de 6–7 ms a 2–3,6 ms).
Implementado sin validar: que el usuario lo vea en movimiento.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Suite completa no corrida desde JUG-125.
Evidencia: docs/tareas/JUG-133.md.
Limitaciones conocidas: la caída se nota poco en capturas fijas.
Decisiones nuevas: D327.
Próximo incremento concreto: que el usuario vea el 152 experimental y siga ajustándolo.
Punto de reanudación y archivos relevantes: content/definitions/weapons/explosive_artillery_152_exp.tres; game/effects/smoke_fluid.gd (_add_falling_earth, _step_sift, SIFT_*); smoke_fluid.glsl (NO_PUSH, HAZE_RATE); smoke_volume.gdshader (haze_below).
```

## Avance histórico — destello con sombras, falda de polvo y terrones grandes (JUG-132, D326), 24/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-132 hecha (2, 4 y 6 de la lista de realismo). WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, blast_shock, gas, structures, lab_orders, boot, craters 107/0 (logs/jug132/related_tests.log); capturas logs/jug132/v1; profile_smoke.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7.
Implementado y validado: destello y luz del fuego con sombras (≥ 0,3 kg, máx. 3 a la vez); falda de polvo rápida al ras; terrones grandes que giran, levantan polvo al caer y se hunden.
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Suite completa no corrida desde JUG-125.
Evidencia: docs/tareas/JUG-132.md.
Limitaciones conocidas: primer cuarto de segundo de tres 155 mm de cerca ~81 fps; terrones sin choque con soldados.
Decisiones nuevas: D326.
Próximo incremento concreto: que el usuario lo vea; luego polvo del color del suelo, rejilla fina en el primer segundo, distorsión por calor; sonido aparte.
Punto de reanudación y archivos relevantes: game/effects/ejecta_clods.gd, game/combat/explosion_effect.gd (fire_light, clods), game/effects/smoke_fluid.gd (_add_base_surge, add_earth_puff), smoke_volumes.gd, explosion_service.gd.
```

## Avance histórico — sombra de la nube con degradé (JUG-131, D325), 24/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-131 hecha (sombra pedida el 24/11). WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, lab_orders, boot 65/0 (logs/jug131/related_tests.log); capturas logs/jug131 (shadow_only2, v2); profile_smoke.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7.
Implementado y validado: la luz del sol atraviesa toda la columna de humo (el humo da sombra al humo); la sombra en el suelo tiene degradé según cuánta luz pasa; el polvo fino no da sombra. Más barato que los planos.
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Suite completa no corrida desde JUG-125.
Evidencia: docs/tareas/JUG-131.md.
Limitaciones conocidas: la sombra de un volumen no recae sobre otro volumen.
Decisiones nuevas: D325.
Próximo incremento concreto: que el usuario lo vea; luego destello con sombras, falda de polvo rápida y terrones grandes.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.glsl (MODE_LIGHT), smoke_shadow.gdshader, smoke_fluid.gd (_shadow_mesh).
```

## Avance histórico — sombra de la nube uniforme (JUG-130, D324), 24/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-130 hecha (corrige la sombra de JUG-129). WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, lab_orders, boot 65/0 (logs/jug130/related_tests.log); capturas logs/jug130/v1.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7.
Implementado y validado: sombra del humo entera y uniforme (alpha scissor), solo del humo espeso (extinción > 0,9/m); el polvo que queda no da sombra (desde ~8 s en un 155 mm).
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Suite completa no corrida desde JUG-125.
Evidencia: docs/tareas/JUG-130.md.
Limitaciones conocidas: la sombra no tiene grados intermedios.
Decisiones nuevas: D324.
Próximo incremento concreto: que el usuario lo vea; luego destello con sombras, falda de polvo rápida y terrones grandes.
Punto de reanudación y archivos relevantes: game/effects/smoke_shadow.gdshader (min_extinction).
```

## Avance histórico — sombra de la nube, esquirlas al rojo y tierra lanzada (JUG-129, D323), 24/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-129 hecha (mejoras 1, 3 y 5 de la lista de realismo). WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, blast_shock, gas, structures, lab_orders, boot, craters, trenches, trench_digging 127/0 (logs/jug129/related_tests.log); capturas logs/jug129/v5; medidas con profile_smoke.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7.
Implementado y validado: sombra del humo sobre el mundo (6 planos que solo dan sombra); esquirlas incandescentes que se enfrían; rayos de tierra alrededor del cráter que tapan el pasto.
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada». Suite completa no corrida desde JUG-125.
Evidencia: docs/tareas/JUG-129.md.
Limitaciones conocidas: sombra ~2 ms de GPU de cerca con tres nubes; rayos sin relación con los chorros.
Decisiones nuevas: D323.
Próximo incremento concreto: que el usuario lo vea; luego 2 (destello con sombras), 4 (falda de polvo rápida) y 6 (terrones grandes) de la lista.
Punto de reanudación y archivos relevantes: game/effects/smoke_shadow.gdshader, smoke_fluid.gd (SHADOW_SLABS, cloud_shadow), ejecta_streaks.gd (heat), game/combat/explosion_effect.gd (esquirlas), game/maps/crater_service.gd (EJECTA_REACH, _bury_grass).
```

## Avance histórico — fuego dentro de la explosión (JUG-128, D322), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-128 hecha (pedido del 23/11, con los dibujos explosion-nueva*). WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, blast_shock, gas, structures, lab_orders, boot 102/0 (logs/jug128/related_tests.log); capturas logs/jug128/a155_v6.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7.
Implementado y validado: fuego en el corazón de la bola y el arranque de los chorros, envuelto por el polvo, que lo tiñe de naranja; se apaga en décimas de segundo. Primer intento (lenguas sueltas) rechazado y quitado. Inyecciones en una sola pasada.
Implementado sin validar: que el usuario lo vea; rendimiento del intento vigente.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-128.md.
Limitaciones conocidas: el fuego de las puntas de los chorros es más fino que la rejilla.
Decisiones nuevas: D322.
Próximo incremento concreto: que el usuario lo vea (si no gusta: SmokeFluid.fire_enabled = false); luego paso 5 (vista) y granadas de humo.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.gd (fire_enabled, FIRE_*, INJECT_BATCH), smoke_fluid.glsl (MODE_INJECT_BATCH, fuego en ADVECT_SCA, resplandor en LIGHT), smoke_volume.gdshader (fuego y resplandor).
```

## Avance histórico — granadas, 82 mm, humo que no se borra y humo grueso (JUG-127, D321), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-127 hecha (pedido del 23/11). WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, blast_shock, gas, structures, lab_orders, boot 102/0 (logs/jug127/related_tests.log); profile_smoke -- six: 6 volúmenes, 6 con humo; capturas logs/jug127.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; «Disparo de prueba» o Mayús+F7.
Implementado y validado: granadas un 15 % más chicas y 82 mm un 25 % más grande (solo dibujo); hasta 10 volúmenes de humo (ya no se borra el de la cuarta explosión); lo grueso del humo que queda se diluye más rápido y lo fino sigue igual.
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-127.md.
Limitaciones conocidas: ~31 MB de GPU por volumen; crear un volumen nuevo puede dar un tirón corto.
Decisiones nuevas: D321.
Próximo incremento concreto: que el usuario lo vea; luego paso 5 (vista) y granadas de humo.
Punto de reanudación y archivos relevantes: game/effects/smoke_volumes.gd (MAX_VOLUMES), smoke_fluid.gd (DENSE_*), smoke_fluid.glsl (ADVECT_SCA), content/definitions/weapons/*.tres (visual_charge_kg).
```

## Avance histórico — tamaño de las explosiones (JUG-126, D320), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-126 hecha (pedido del 23/11). WB-6/7/8 en pausa.
Última entrega comprobada: suites blast_effects, explosions, blast_shock, gas, structures, lab_orders, boot 102/0 (logs/jug126/related_tests.log); suite completa 2155/0 antes de este cambio (logs/jug125/full_tests.log); capturas logs/jug126.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; RTX 3070 Ti.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; «Disparo de prueba» o Mayús+F7 para elegir 120/152/155.
Implementado y validado: el 120 se dibuja como el 152 anterior; el 152 más ancho y voluminoso sin subir más; daño y cráteres sin cambios.
Implementado sin validar: que el usuario lo vea.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-126.md, logs/jug126/.
Limitaciones conocidas: el 152 ancho llena más la caja de humo de 48 m.
Decisiones nuevas: D320.
Próximo incremento concreto: que el usuario lo vea; luego paso 5 (vista) y granadas de humo.
Punto de reanudación y archivos relevantes: game/combat/explosive_definition.gd (visual_*), explosion_effect.gd (_widen, spread), game/effects/smoke_fluid.gd (add_blast spread), content/definitions/weapons/explosive_mortar_120.tres y explosive_artillery_152.tres.
```

## Avance histórico — rendimiento del humo (JUG-125, D319), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-125 hecha (pedido del 23/11: «los fps bajan muchisimo con el humo»). WB-6/7/8 en pausa.
Última entrega comprobada: suite completa sin ventana 2155 comprobaciones, 0 fallos (logs/jug125/full_tests.log); medidas con tools/profile_smoke.gd y capturas logs/jug125/cap1.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; cálculo en GPU con RenderingDevice (probado en RTX 3070 Ti).
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 en el cursor (155 mm).
Implementado y validado:
  - Causa principal: GasService seguía simulando en la CPU sin dibujarse (3–10 ms por paso con 3 explosiones). Ya no recibe explosiones cuando hay humo volumétrico.
  - Dibujo por rayos: salto del aire vacío, paso largo en humo fino, ruido en NoiseTexture3D, sombra y luz del cielo precalculadas por la simulación (modo LIGHT), sin inversa por píxel.
  - Tres 155 mm con la cámara dentro del humo: de 11,5 ms (87 fps) a 6,5 ms (153 fps) por cuadro; vista RTS de 2,8 a 2,3 ms.
  - Aspecto igual en las capturas comparadas con JUG-124.
Implementado sin validar: que el usuario lo vea en juego normal; placas de video modestas.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: docs/tareas/JUG-125.md (tablas de antes y después), tools/profile_smoke.gd, logs/jug125/.
Limitaciones conocidas: el primer segundo de una explosión los trocitos cuestan 2–4 ms de CPU (armar el dibujo); extinciones repetidas en SmokeFluid y el shader; el paso 5 no puede apoyarse en GasService sin volver a pagarlo.
Decisiones nuevas: D319.
Próximo incremento concreto: que el usuario lo pruebe; luego paso 5 (lo que tapa la vista) y granadas de humo.
Punto de reanudación y archivos relevantes: game/effects/smoke_volume.gdshader, smoke_fluid.glsl (MODE_LIGHT, binding 10), smoke_fluid.gd (_light, _shared_noise, profile_gpu); content/maps/labs/lab.gd (explosions.gas = null); game/effects/ejecta_streaks.gd; tools/profile_smoke.gd.
```

## Avance histórico — humo que queda sin pared invisible, hollín y tierra, sin onda dibujada (JUG-124, D318), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-124 hecha (pedido del 23/11 tras ver JUG-123). WB-6/7/8 en pausa.
Última entrega comprobada: suite completa sin ventana 2155 comprobaciones, 0 fallos (logs/jug124/full_tests.log; una menos que antes: se quitó BE-02 de la onda); tras repartir el copiado de lo sólido, blast_effects + explosions + structures + lab_orders + boot 84/0 (logs/jug124/related_tests.log); sondas con ventana: 0,00 de humo en celdas sólidas, copiado de lo sólido como mucho 3,8 ms por cuadro.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; cálculo en GPU con RenderingDevice (probado en RTX 3070 Ti).
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 en el cursor (155 mm); U: cámara lenta.
Implementado y validado:
  - Volumen de 48×28×48 m corrido a favor del viento; el humo se diluye y se desvanece junto a los lados y el techo (sin corte).
  - El humo dura 20–30 s y deriva con el viento y una turbulencia suave; ya no se pierde contra el suelo.
  - Hollín gris oscuro, humo claro, polvo de tierra seca o húmeda y calor.
  - Onda expansiva dibujada (BlastWave) borrada; quedan destello, trocitos y sacudida.
  - Lo sólido se copia al volumen por partes (los trozos cercanos primero, 2,5 ms de presupuesto por cuadro; al romperse algo, solo esos trozos).
Implementado sin validar: verlo en la máquina del usuario en juego normal; varias explosiones a la vez; placas de video modestas.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: tools/probe_smoke_budget.gd, tools/probe_smoke_fluid.gd, logs/jug124/cap5 (final, hasta 20 s); docs/tareas/JUG-124.md.
Limitaciones conocidas: la masa de humo no se conserva exacta (crece algo entre 3 y 10 s); caja fija (la nube que viaja más de ~25 m se desvanece en el borde); GPU media ~3,3 ms con humo frente a 0,8–1,8 sin humo, peor cuadro 15–20 ms al crear el volumen; aún no tapa la vista.
Decisiones nuevas: D318.
Próximo incremento concreto: que el usuario lo vea; luego paso 5 (lo que tapa la vista) y granadas de humo con el mismo fluido.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.glsl (hollín, borde, turbulencia, sca_near), smoke_fluid.gd (DIMS, place, cola de trozos), smoke_volume.gdshader (albedos, borde); game/combat/explosion_effect.gd (sin onda); tests/suites/test_blast_effects.gd; tools/probe_smoke_budget.gd.
```

## Avance histórico — humo y polvo volumétricos: fluido 3D en la GPU (JUG-123, D317), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-123 hecha (rehace el aspecto del paso 4 tras el rechazo del usuario: «algodones png que rotan»). WB-6/7/8 en pausa.
Última entrega comprobada: suite completa sin ventana 2156 comprobaciones, 0 fallos (logs/jug123/full_tests.log); tras el último cambio (polvo de la destrucción al fluido), blast_effects + blast_shock + gas + explosions + lab_orders + boot + structures 103/0 (logs/jug123/related_tests.log); sonda con ventana: 0,00 de humo en celdas sólidas.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt; cálculo en GPU con RenderingDevice (probado en RTX 3070 Ti).
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 en el cursor (155 mm); U: cámara lenta.
Implementado y validado:
  - SmokeFluid: humo, calor, polvo y velocidad en una rejilla 3D de 64×48×64 celdas de 0,5 m en la GPU (advección, flotación, vorticidad, presión con lo sólido de SolidField).
  - Dibujo por rayos con sombra propia, luz del cielo, fuego donde está caliente y bordes deshilachados con ruido.
  - Chorros de tierra como estelas de polvo de terrones con gravedad; polvo al ras que rueda; polvo de lo que se rompe (F8) dentro del fluido.
  - Nada atraviesa paredes, suelo ni tejados (sonda); con la casa cerrada solo se ve por la puerta.
Implementado sin validar: verlo en la máquina del usuario en juego normal; varias explosiones a la vez; cámara dentro de la nube; placas de video modestas.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: tools/probe_smoke_fluid.gd (y «-- closed»), logs/jug123/cap5 (final), logs/jug123/closed_roof.png; docs/tareas/JUG-123.md.
Limitaciones conocidas: volumen de 32×24×32 m (la columna alta se corta arriba); GPU ~+2–3 ms por cuadro con un 155 mm en pantalla, peor cuadro 17 ms al crear el volumen; sin GPU (pruebas) queda el dibujo de JUG-122; aún no tapa la vista y el fluido no es determinista entre máquinas.
Decisiones nuevas: D317.
Próximo incremento concreto: que el usuario lo vea; luego paso 5 (lo que tapa la vista: leer el fluido de vuelta o mantener GasService como autoridad) y granadas de humo con el mismo fluido.
Punto de reanudación y archivos relevantes: game/effects/smoke_fluid.glsl, smoke_fluid.gd, smoke_volumes.gd, smoke_volume.gdshader; game/combat/explosion_effect.gd (volumetric_smoke, jet_velocities), explosion_service.gd (smoke); game/destruction/structure_service.gd (dust_sink); content/maps/labs/lab.gd y play/map_lab.gd; game/world/solid_field.gd (chunk_bytes, changed).
```

## Avance histórico — aspecto de la tierra lanzada y del humo (JUG-122, D316), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-122 hecha (paso 4 de 6). WB-6/7/8 en pausa.
Última entrega comprobada: blast_effects + gas + explosions + craters + lab_orders sin fallos (logs/jug120/jug122.log, jug122_be.log); suite completa 2156 comprobaciones, 0 fallos (logs/jug120/full_tests_122.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 en el cursor (155 mm); U: cámara lenta.
Implementado y validado:
  - Chorros de tierra oscura en abanico (3–5 lenguas de terrones con gravedad) y trocitos estirados por la velocidad que chocan y se paran (BE-05).
  - Humo iluminado como esferas (lado del sol claro, sombra abajo); gas joven más oscuro; bocanadas de borde redondo.
  - Ningún cartel de humo o polvo asoma por detrás de una pared o tejado (sitio libre medido en el plano de la cámara).
  - SolidField sin reconstrucción periódica; MapLab invalida solo la zona de la casa o trinchera que cambió (D316).
Implementado sin validar: verlo en la máquina del usuario; muchas explosiones a la vez.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: logs/jug120/cap6 (campo), logs/jug120/cap7 (casa); docs/tareas/JUG-122.md.
Limitaciones conocidas: carteles planos (se nota de cerca a ras de suelo); sin sombra del humo en el suelo; peor cuadro al detonar 60–95 ms (metralla y cráter, paso 6); aún no tapa la vista (paso 5).
Decisiones nuevas: D316.
Próximo incremento concreto: paso 5 — el gas reemplaza las cajas de SmokeService para la vista (lo que se ve es lo que tapa), también las granadas de humo.
Punto de reanudación y archivos relevantes: game/combat/explosion_effect.gd (_throw_dirt), game/effects/ejecta_streaks.gd, streak.gdshader, smoke_puff.gdshader, dust_puffs.gd, gas_view.gd, game/world/solid_field.gd (plane_clearance), content/maps/play/map_lab.gd (invalidaciones), tests/suites/test_blast_effects.gd (BE-05).
```

## Avance histórico — gas de las explosiones con presión que sale por los huecos (JUG-121, D315), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-121 hecha (paso 3 de 6). WB-6/7/8 en pausa.
Última entrega comprobada: suite completa 2155 comprobaciones, 2 fallos (test_lab_orders contaba el dibujo del gas como marca de orden; logs/jug120/full_tests_121.log); GasView sacado de Markers, lab_orders + gas + boot 58/58 (logs/jug120/orders_gas.log); gas + blast_effects + explosions + craters 21/21 (logs/jug120/gas_final.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 en el cursor (155 mm); U: cámara lenta. Explotar dentro de la casa para ver salir el gas por los huecos.
Implementado y validado:
  - GasService: presión entre partículas, flotación, viento, turbulencia y choque con SolidField; misma semilla, mismo gas (GS-03).
  - En una habitación cerrada con puerta: la llena y sale solo por la puerta, 0 por paredes/techo/suelo (GS-01).
  - En la casa del laboratorio: sale por puertas, ventanas y lo roto; nada queda dentro de lo sólido dos pasos seguidos (GS-04).
  - Campo abierto: se abre, sube y lo lleva el viento (GS-02). GasView lo dibuja.
Implementado sin validar: verlo en la máquina del usuario; muchas explosiones a la vez.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: logs/jug120/gas_final.log, logs/jug120/cap3, logs/jug120/cap4; docs/tareas/JUG-121.md.
Limitaciones conocidas: ~10 ms por paso con un 155 mm (paso 6); parece neblina pareja (paso 4); viento fijo; aún no tapa la vista (paso 5).
Decisiones nuevas: D315.
Próximo incremento concreto: JUG-122 — aspecto: tierra lanzada en chorros oscuros y trocitos estirados con trayectoria, y humo que se lea denso (bocanadas con volumen y sombra propia).
Punto de reanudación y archivos relevantes: game/combat/gas_service.gd, game/effects/gas_view.gd, game/combat/explosion_service.gd (gas), content/maps/labs/lab.gd (gas, gas_view), tests/suites/test_gas.gd, tools/capture_explosion.gd.
```

## Avance histórico — laboratorio de explosiones y onda expansiva que no atraviesa nada (JUG-120, D314), 23/11/2026

```text
Hito y tarjeta activos: explosiones, humo y polvo con física (D314). JUG-120 hecha (pasos 1–2 de 6). WB-6/7/8 en pausa.
Última entrega comprobada: suite completa 2151 comprobaciones, 1 fallo (la lista de botones del menú en test_boot, que no tenía el nuevo; logs/jug120/full_tests.log); corregida la prueba, boot + blast_effects 16/16 (logs/jug120/boot_blast.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de explosiones (JUG-120)»; F7 en el cursor (155 mm; Mayús+F7 cambia); U: cámara lenta.
Implementado y validado:
  - SolidField: lo sólido en celdas de 0,25 m leído de la física; barrido sin atravesar (BE-01).
  - Onda expansiva que refracta, rebota y sale solo por la puerta de una habitación cerrada (BE-02).
  - Polvo que choca con paredes y suelo (BE-03); destello, anillo de polvo, sacudida de cámara y limpieza (BE-04).
  - Capturas en campo abierto y dentro de la casa: el polvo sale por la puerta y el techo roto (logs/jug120/cap1).
Implementado sin validar: verlo en la máquina del usuario; muchas explosiones a la vez.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: logs/jug120/*; docs/tareas/JUG-120.md.
Limitaciones conocidas: la tierra lanzada parece algodón claro (paso 4); sin presión entre bocanadas (paso 3); tirón de ~34 ms al estallar; la onda no deforma el humo; el humo que tapa la vista sigue siendo el de cajas (paso 5).
Decisiones nuevas: D314.
Próximo incremento concreto: JUG-121 — simulación del gas por partículas con presión, flotación y viento, chocando con SolidField; una explosión dentro de la casa llena la habitación y sale por los huecos.
Punto de reanudación y archivos relevantes: game/world/solid_field.gd, game/effects/blast_wave.gd, game/effects/dust_puffs.gd, game/effects/*.gdshader, game/combat/explosion_effect.gd, content/maps/play/map_lab.gd (explosion_lab_map, U), tests/suites/test_blast_effects.gd, tools/capture_explosion.gd.
```

## Avance histórico — un soldado cava las trincheras rápido y los demás montan guardia; las bombas las borran (JUG-119, D311–D313), 22/11/2026

```text
Hito y tarjeta activos: trincheras (doc 12). JUG-119 hecha (soldados que cavan, borrado por bombas). Lo siguiente del plan: WB-6 (caminos y trincheras puestas en el editor).
Última entrega comprobada: suite completa 2147 comprobaciones, 0 fallos tras arrancar antes a cavar (logs/jug119/full_tests.log); trenches + trench_digging + craters 25/25 (logs/jug119/trenches_final.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de cráteres» (o «Probar» un mapa del creador); seleccionar soldados, T y trazar: la cava uno (3–5 s) y los demás montan guardia; T sobre una sin terminar con soldados seleccionados: la siguen; Supr: cancelar la obra / borrar; Mayús+F7: 155 mm.
Implementado y validado:
  - Trinchera planeada como banda sin colisión ni protección (DG-02).
  - La cava un solo soldado en 3–5 s según el largo, por etapas de 0,3 m; baja con el suelo; los demás reciben orden de tomar posiciones en la cobertura (DG-01, DG-03, DG-08; D313).
  - Deja la obra con una orden del jugador o suprimido; lo cavado se queda y otro la sigue (DG-04); una orden autónoma solo pausa (DG-07).
  - Supr cancela (lo cavado se queda) y otro Supr borra (DG-05).
  - Guardar y cargar conserva el trabajo a medias, el desgaste y lo desaparecido (DG-01b).
  - Tras varias bombas las tiras desaparecen y queda tierra removida; la trinchera (y lo planeado) se quita al final (DG-06; capturas logs/jug119/dig_obliterated.png).
Implementado sin validar: jugarlo en la máquina del usuario; una obra larga con muchos soldados en combate real.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: logs/jug119/*; docs/tareas/JUG-119.md.
Limitaciones conocidas: sin animación de cavar (se agacha); tras otra orden del jugador la obra no se reanuda sola (T otra vez); en campo abierto los guardias solo se agrupan y no entran solos en la trinchera terminada; aviso del motor de aristas del navmesh apagado (D312); muesca en V del parapeto en los codos; el arrastre entre dos no cabe en la trinchera.
Decisiones nuevas: D311, D312, D313.
Próximo incremento concreto: WB-6 — caminos en el creador de mapas y trincheras puestas en el editor (WB-5 sigue dudoso: preguntar).
Punto de reanudación y archivos relevantes: game/maps/trench.gd, game/maps/trench_service.gd, game/ai/trench_digging.gd, game/units/soldier.gd (ground_changed), content/maps/play/map_lab.gd, tests/suites/test_trench_digging.gd, tools/capture_digging.gd, project.godot.
```

## Avance histórico — limitaciones de las trincheras y barro en cráteres y trincheras (JUG-118, D310), 22/11/2026

```text
Hito y tarjeta activos: trincheras (doc 12). JUG-118 hecha (limitaciones de JUG-117 y textura de barro); JUG-119 (los soldados cavan) es la siguiente.
Última entrega comprobada: suite completa 2138 comprobaciones, 0 fallos (logs/jug118/full_tests.log); trenches + craters 17/17 (logs/jug118/trenches.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de cráteres» (o «Probar» un mapa del creador); T traza, Supr borra la trinchera bajo el cursor; F7 / Mayús+F7 (155 mm); F4 coberturas.
Implementado y validado:
  - Barro brown_mud (primera textura de la categoría «mud») en trincheras y en la tierra removida de los cráteres (TR-10; capturas logs/jug118/*.png).
  - Trinchera de 1,2 m con talud y parapeto de 0,2 m que baja al ceder la pared; sin pasto encima (TR-04, TR-05, TR-07).
  - Coberturas de la IA en el fondo, de las que se dispara por encima (TR-08).
  - Cruces abiertos; Supr borra y la otra recupera su pared (TR-09).
  - Guardar y volver a probar el mapa conserva la trinchera; «Borrar el campo» la quita también de la partida (TR-11).
  - Guardar el campo sin cascotes o sin cráteres ya no da errores del motor (MapData.encode_bytes).
  - La vista de coberturas empieza apagada en las partidas de mapas del creador.
Implementado sin validar: verlo y jugarlo en la máquina del usuario; que la IA elija la trinchera en combate real (TR-08 comprueba que se ofrecen sitios, no un combate).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada».
Evidencia: logs/jug118/*; docs/tareas/JUG-118.md.
Limitaciones conocidas: los soldados no cavan aún (JUG-119); muesca en V del parapeto en la esquina de dentro de los codos; cada geometría rehecha cambia las coberturas (quien la tenía busca otra); el arrastre entre dos no cabe en la trinchera.
Decisiones nuevas: D310.
Próximo incremento concreto: JUG-119 — orden de cavar: los soldados asignados cavan las tiras con el tiempo, con reservas liberables; pausa/cancelación conservan el hueco.
Punto de reanudación y archivos relevantes: game/maps/trench.gd, game/maps/trench_service.gd, game/maps/map_terrain.gd (set_grass_clear, _apply_soil), game/maps/terrain_layers.gdshader, content/maps/play/map_lab.gd, tests/suites/test_trenches.gd, tools/capture_trench.gd.
```

## Avance histórico — trincheras trazadas por el jugador (JUG-117, D309), 19/11/2026

```text
Hito y tarjeta activos: trincheras (doc 12). JUG-117 hecha (trazado, geometría, terreno, derrumbes, 155 mm); JUG-118 (los soldados cavan) es la siguiente.
Última entrega comprobada: suite completa 2133 comprobaciones, 0 fallos (logs/jug117/full_tests.log); trenches 7/7 (logs/jug117/trenches.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de cráteres» (o «Probar» un mapa del creador); T traza una trinchera; F7 / Mayús+F7 (155 mm).
Implementado y validado:
  - Trazado por puntos con longitud por tramo y total; no cruza casas ni sale del mapa (TR-06).
  - Trinchera de 1,5 m de hondo que sigue el terreno, con rampas; el fondo cubre todo lo recortado (TR-01, TR-02).
  - Un soldado entra por la rampa y queda en el fondo; desde fuera queda tapado (TR-03, TR-04).
  - Explosiones echan tierra contra las paredes; con 155 mm a 2 m ceden (1,17 m y 0,70 m de tierra) (TR-05).
  - Se guarda con el campo del mapa.
  - Soldier._fall: sigue mirando el suelo mientras anda (antes podía quedar flotando tras un escalón).
Implementado sin validar: verlo y usarlo en la máquina del usuario; guardar y volver a cargar una trinchera desde el editor (to_dict/from_dict probado en TR-01, la carga en la partida no).
Pruebas ejecutadas y resultado: ver «Última entrega comprobada»; capturas tools/capture_trench.gd → logs/jug117/trench_*.png.
Evidencia: logs/jug117/*; docs/tareas/JUG-117.md.
Limitaciones conocidas: se cava al instante (los soldados cavan en JUG-118); CoverService no ofrece la trinchera como cobertura; sin parapeto ni montón de tierra; paredes verticales provisionales; no se borra una trinchera desde el juego; trincheras que se cruzan no unen su contorno.
Decisiones nuevas: D309.
Próximo incremento concreto: JUG-118 — orden de cavar: los soldados asignados cavan las tiras con el tiempo, con reserva liberable, pausa/cancelación que conserva el hueco; después la trinchera como cobertura para la IA.
Punto de reanudación y archivos relevantes: game/maps/trench.gd, game/maps/trench_service.gd, game/ui/trench_planner.gd, content/maps/play/map_lab.gd (_on_trench_planned), game/units/soldier.gd (_fall), tests/suites/test_trenches.gd, tools/capture_trench.gd.
```

## Avance histórico — soldados que se apartan de lo que cae y F8-4: brechas como portales, coberturas y rutas (JUG-115/116, D307/D308), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-115 (apartarse de lo que cae) y JUG-116 (F8-4) hechas.
Última entrega comprobada: suite completa 2127 comprobaciones, 0 fallos (logs/jug116/full_tests2.log). Una corrida anterior, con la prueba de estrés en marcha a la vez, falló ST-19 (logs/jug116/full_tests.log); se alargó su recorrido.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de destrucción (F8-1)»; F7 con soldados junto a la casa.
Implementado y validado:
  - Los soldados sin orden del jugador se apartan corriendo de lo que se derrumba 0,4 s después (ST-15).
  - Un hueco de pared por el que cabe una persona es un portal del edificio, también al cargar un campo guardado (ST-16, ST-17).
  - Las paredes rotas y el escombro grande dan cobertura; la de lo que desaparece se quita (ST-17, ST-18).
  - Quien anda rodea lo que cae en su camino al rehacerse la navegación (ST-19).
Implementado sin validar: verlo en la máquina del usuario.
Pruebas ejecutadas y resultado: ver «Última entrega comprobada»; tools/stress_destruction.gd 2 % de cuadros de más de 33 ms, peor 74 ms.
Evidencia: logs/jug116/*; docs/tareas/JUG-115.md, JUG-116.md.
Limitaciones conocidas: sin navmesh por tesela (se rehornea la región entera: 1 a 4 s); quien llega a lo que cayó antes de que se rehaga la navegación acaba «bloqueado»; agujeros en forjados no son portales; no se aparta de una pared a punto de caer.
Decisiones nuevas: D307, D308.
Próximo incremento concreto: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar); pendiente posible de F8: navmesh por teselas.
Punto de reanudación y archivos relevantes: game/ai/debris_evasion.gd, game/destruction/breach_finder.gd, game/destruction/structure_service.gd, game/ai/cover_service.gd, game/ai/cover_volume.gd, tests/suites/test_structures.gd (ST-15…19).
```

## Avance histórico — escombro que hiere, cascote pegado a la pared y quiebre irregular (JUG-114, D306, F8-3), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-114 hecha (el usuario pidió corregir las limitaciones de JUG-113); F8-3 (escombro que hiere) hecho.
Última entrega comprobada: suite completa 2122 comprobaciones, 0 fallos (logs/jug114/full_tests.log); structures 15/15 tras el último ajuste (logs/jug114/structures.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de destrucción (F8-1)»; F7 con soldados junto a la casa.
Implementado y validado:
  - El escombro que cae hiere por su masa y su velocidad, una vez por cuerpo y soldado, por DamageService («crush»; ST-14).
  - Los cascotes ya no se quedan pegados a la cara de una pared al agotar los rebotes: resbalan hasta posarse (tools/probe_floating.gd, semillas 7 y 21: nada en el aire).
  - El trozo de techo que se quiebra tiene borde irregular y mellado (ST-13).
Implementado sin validar: el aspecto y el equilibrio del daño en la máquina del usuario.
Pruebas ejecutadas y resultado: suite completa 2122/0; structures 15/15; tools/stress_destruction.gd 3 % de cuadros de más de 33 ms, peor 93 ms.
Evidencia: logs/jug113/probe_floating3_*.log, logs/jug113/stress.log, logs/jug114/*; docs/tareas/JUG-114.md.
Limitaciones conocidas: la IA no esquiva lo que cae; brechas sin portal y coberturas sin rehacer (F8-4).
Decisiones nuevas: D306.
Próximo incremento concreto: F8-4 (coberturas y brechas como portales).
Punto de reanudación y archivos relevantes: game/destruction/structure_service.gd (_check_crush), game/destruction/fragment_field.gd, game/destruction/structure_graph.gd (_tear), content/definitions/combat/severity_crush.tres, tests/suites/test_structures.gd (ST-14).
```

## Avance histórico — paredes colgadas del techo y techos con pared que flotaban (JUG-113, D305, F8-2), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-113 hecha (arreglo pedido por el usuario el 19/11).
Última entrega comprobada: suite completa 2121 comprobaciones, 0 fallos (logs/jug113/full_tests.log); structures 14/14.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de destrucción (F8-1)»; F7 contra la planta baja.
Implementado y validado: una pared sin nada debajo ya no cuelga del techo ni de las paredes de al lado; si cuelga con demasiado peso de un techo o forjado, se quiebra un trozo de él y cae con ella (ST-13; tools/probe_hanging.gd: de 3 y 6 paredes colgadas a 0 con las semillas 7, 21 y 33).
Implementado sin validar: el aspecto en la máquina del usuario.
Pruebas ejecutadas y resultado: suite completa 2121/0; tools/probe_house_graphs.gd 240 casas, 0 inestables; tools/probe_floating.gd 25 disparos: 1 cascote en el aire a 4,5 m (igual que antes).
Evidencia: logs/jug113/*; docs/tareas/JUG-113.md.
Limitaciones conocidas: el trozo de techo quebrado es un rectángulo alrededor del contacto; lo que cae no hiere (F8-3); brechas sin portal (F8-4).
Decisiones nuevas: D305.
Próximo incremento concreto: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
Punto de reanudación y archivos relevantes: game/destruction/structure_graph.gd (capacity, step, _tear), game/destruction/destructible_structure.gd (step), tests/suites/test_structures.gd (ST-13), tools/probe_hanging.gd.
```

## Avance histórico — gravedad en paredes, techos y ventanas; sin ruinas; campo guardado en el mapa (JUG-111, JUG-112, D301–D304), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-111 y JUG-112 hechas (pedido del usuario del 19/11).
Última entrega comprobada: structures 13/13 (logs/jug111/structures3.log); map_editor con ME-30 (logs/jug112/map_editor.log); suite completa 2114 pasan y 6 fallan (logs/jug111/full_tests2.log), con el navmesh fino en todos los laboratorios; tras limitarlo a MapLab con 0,5 se repitieron las suites que fallaban y las de MapLab: give_way 6/0, split_clearing 7/0, stairs_clearing 4/0, building_entry 16/0, craters 6/0, structures 13/0, map_editor 32/0 (logs/jug111/final*.log, logs/jug112/map_editor_final.log). La suite completa no se volvió a pasar entera con la versión final.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: creador de mapas → «▶ Probar el mapa» → romper con F7/F6 → «Guardar el campo en el mapa». También «Laboratorio de destrucción (F8-1)».
Implementado y validado:
  - Sin casas en ruinas en el creador (D301); los mapas viejos con «ruined» cargan la casa dañada.
  - Trozos de pared y techo sin unión ni suelo caen enteros con su aspecto; uniones sin celdas de contacto se rompen (D302, ST-11).
  - Marcos, vidrios y molduras de ventana caen juntos con física al irse su pared (ST-12).
  - Campo guardado en el mapa: casas rotas, muebles y puertas que faltan, escombros, cascotes, cráteres, manchas y marcas; «Borrar el campo» (D303, ME-30).
  - El soldado entra por la brecha de una casa dañada (D304: navmesh más pegado al suelo en MapLab; ME-26, antes se quedaba quieto).
Implementado sin validar: el aspecto y la jugabilidad en la máquina del usuario.
Pruebas ejecutadas y resultado: ver «Última entrega»; tools/probe_house_graphs.gd (240 casas, 0 inestables); tools/probe_floating.gd 25 disparos (1 cascote en el aire a 4,5 m).
Evidencia: logs/jug111/*, logs/jug112/*; docs/tareas/JUG-111.md, docs/tareas/JUG-112.md.
Limitaciones conocidas: el editor no muestra las casas rotas ni los escombros guardados (solo los cráteres); muebles, puertas y marcos caídos vuelven como cajas de su color; escombro que no hiere (F8-3); brechas sin portal y coberturas sin rehacer (F8-4).
Decisiones nuevas: D301, D302, D303, D304.
Próximo incremento concreto: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales); luego WB-6/7/8.
Punto de reanudación y archivos relevantes: game/destruction/structure_graph.gd, destructible_structure.gd, structure_service.gd, house_props.gd, fragment_field.gd; game/maps/map_data.gd, crater_service.gd; content/maps/play/map_lab.gd; content/maps/editor/map_editor.gd; content/maps/labs/lab.gd (detalle del navmesh).
```

## Avance histórico — escombros que flotaban (JUG-110, D300, F8-2), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-110 hecha (arreglo pedido por el usuario el 19/11).
Última entrega comprobada: structures 11/11 (logs/jug110/structures.log); suite completa 2117 comprobaciones, 0 fallos (logs/jug110/full_tests.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de destrucción (F8-1)»; F7 / Mayús+F7.
Implementado y validado: ningún escombro ni cascote queda en el aire (tools/probe_floating.gd con semillas 7 y 21, 25 disparos); el escombro sin apoyo vuelve a caer.
Implementado sin validar: el aspecto en la máquina del usuario.
Pruebas ejecutadas y resultado: ST-01…10: 11/11; suite completa 2117/0; estrés: 18 cuadros de más de 33 ms con 5 proyectiles por segundo (antes 16).
Evidencia: logs/jug110/probe*.log, logs/jug110/stress.log; docs/tareas/JUG-110.md.
Limitaciones conocidas: escombro que no hiere (F8-3); brechas sin portal y coberturas sin rehacer (F8-4).
Decisiones nuevas: D300.
Próximo incremento concreto: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
Punto de reanudación y archivos relevantes: game/destruction/structure_service.gd, game/destruction/rubble_field.gd, tests/suites/test_structures.gd, tools/probe_floating.gd.
```

## Avance histórico — tejado inclinado que se rompe en su sitio, muebles/puertas que caen y rendimiento (JUG-109, D299, F8-2), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-109 hecha (pedido del usuario del 19/11).
Última entrega comprobada: structures 10/10 (logs/jug109/structures.log); suite completa 2116 comprobaciones, 0 fallos (logs/jug109/full_tests.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de destrucción (F8-1)»; detrás, tres casas comunes del juego. F7 / Mayús+F7 / F6.
Implementado y validado:
  - Tejado de dos y cuatro aguas en el grafo: paneles girados recortados al faldón, cabios y cumbrera de madera, hastiales, techo y chimenea; se rompe en su sitio, sin cambiar a losas planas.
  - Muebles, escaleras, escalones, barandillas y puertas se rompen, salen despedidos o caen sin apoyo; la puerta arrancada deja el portal roto.
  - Rendimiento: con 5 proyectiles por segundo, 16 cuadros de más de 33 ms (antes 54); despertar una casa, de 48 ms a 0,8 ms en registrar; unas 1200 llamadas de dibujo menos con escombro.
Implementado sin validar: el aspecto y los FPS en la máquina del usuario (capturas en logs/jug109/captures).
Pruebas ejecutadas y resultado: ST-01…09: 10/10; suite completa 2116 comprobaciones, 0 fallos (logs/jug109/full_tests.log).
Evidencia: tools/stress_destruction.gd (logs/jug109/stress*.log), tools/capture_house_destruction.gd, tools/probe_house_graphs.gd; docs/tareas/JUG-109.md.
Limitaciones conocidas:
  - Escombro, muebles y escaleras que caen no hieren (F8-3).
  - Los agujeros de pared no son portales y las coberturas no se rehacen (F8-4).
  - Primer impacto de la partida unos 50 ms.
  - Ya había, y no es de la destrucción: un cuadro de unos 48 ms cada pocos segundos.
Decisiones nuevas: D299.
Próximo incremento concreto: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
Punto de reanudación y archivos relevantes: game/destruction/*.gd (house_props.gd y rubble_field.gd nuevos), game/world/building.gd, content/maps/play/map_lab.gd, tests/suites/test_structures.gd.
```

## Avance histórico — casas comunes destructibles y cascotes que chocan (JUG-108, D298, F8-2), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-108 hecha (pedido del usuario del 19/11).
Última entrega comprobada: structures 9/9 dos veces (logs/jug108/t2_*.log); suite completa 2115 comprobaciones, 0 fallos (logs/jug108/full.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú → «Laboratorio de destrucción (F8-1)»: delante, las casas del grafo provisional; detrás, tres casas comunes del juego. F7 / Mayús+F7 / F6. Cualquier mapa en la partida: sus casas se rompen.
Implementado y validado:
  - Los cascotes se posan en tejados, losas y escombros, rebotan en paredes y soldados, y vuelven a caer si se quita lo que los sostiene.
  - Las casas comunes se rompen: piezas dormidas que despiertan al tocarlas, con el material de la casa; el techo se quita al tocarlo; los adornos de lo roto se ocultan.
Implementado sin validar: el aspecto en juego (falta que lo pruebe el usuario; capturas en logs/jug108/captures).
Pruebas ejecutadas y resultado: ST-01…08: 9/9.
Evidencia: tools/capture_house_destruction.gd, tools/probe_house_graphs.gd; docs/tareas/JUG-108.md.
Limitaciones conocidas:
  - El techo inclinado tocado queda plano.
  - Muebles y escaleras no caen.
  - Coberturas viejas y brechas sin portal (F8-4).
  - Escombro sin daño (F8-3).
Decisiones nuevas: D298.
Próximo incremento concreto: tejado inclinado por paños en el grafo; después F8-3 (escombro que hiere) y F8-4 (coberturas y brechas).
Punto de reanudación y archivos relevantes: game/destruction/*.gd, game/world/building.gd, content/maps/play/map_lab.gd, tests/suites/test_structures.gd.
```

## Avance histórico — daño fino, fragmentos y granadas (JUG-107, D297, F8-2), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-107 hecha (pedido del usuario del 19/11).
Última entrega comprobada: structures, craters y boot 22/22 (logs/f8_1/t2.log); suite completa 2112 comprobaciones, 0 fallos (logs/f8_1/full2.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú de arranque → «Laboratorio de destrucción (F8-1)»; F7 (Mayús+F7 cambia de proyectil) o F6 (granada) sobre una casa; K: cargas.
Implementado y validado:
  - Las granadas no rompen edificios: dejan una marca de hollín en paredes y suelos de casas y un hoyo muy leve (0,05 m) en el terreno.
  - Daño por celdas de 25 cm: agujeros del tamaño del proyectil, daño acumulado; la sección reduce la masa y la capacidad.
  - Fragmentos que suben y caen más lejos cuanto más de lleno pega la explosión (hasta unos 35 m con artillería); trozos medianos con física; polvo.
Implementado sin validar: el aspecto (falta que lo pruebe el usuario; capturas en logs/f8_1/captures).
Pruebas ejecutadas y resultado: ST-01…05, CR-01…05 y boot: 22/22.
Evidencia: tools/capture_destruction.gd; docs/tareas/JUG-107.md.
Limitaciones conocidas:
  - Los fragmentos no chocan con paredes ni soldados.
  - El humo grande de la explosión tapa la vista de cerca.
  - Geometría provisional (cajas): la casa real del juego no se rompe todavía.
Decisiones nuevas: D297.
Próximo incremento concreto: la casa real (HouseBuilder) rota con el grafo y las celdas; después F8-3 (escombro que hiere) y F8-4 (coberturas y brechas).
Punto de reanudación y archivos relevantes: game/destruction/*.gd, game/maps/crater_service.gd, tests/suites/test_structures.gd.
```

## Avance histórico — casas destructibles, F8-1 (JUG-106, D296), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-106 hecha en laboratorio; JUG-105 (cráteres) con el arreglo de las manchas.
Última entrega comprobada: structures y boot 16/16 (logs/f8_1/t1.log); suite completa 2111 comprobaciones, 0 fallos (logs/f8_1/full.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú de arranque → «Laboratorio de destrucción (F8-1)»; F7 (Mayús+F7 cambia de proyectil) o F6 sobre una casa; K: vista de cargas.
Implementado y validado:
  - Grafo estructural de cualquier casa generada (paños, dinteles, antepechos, losas, tejado) con materiales como definiciones.
  - Solucionador de cargas: las casas intactas se sostienen (30/30); quitar un paño no tira nada; quitar toda la planta baja tira todo.
  - Daño por distancia escalada con carga en kg de TNT; daño acumulado.
  - Derrumbe en cadena; piezas que caen como cuerpos rígidos Jolt; escombro estático que entra en la navegación.
  - JUG-105: las manchas de los cráteres se pintan en una máscara del suelo y se funden (CR-05).
Implementado sin validar: el aspecto y la sensación del derrumbe (falta que lo pruebe el usuario; capturas en logs/f8_1/captures).
Pruebas ejecutadas y resultado: test_structures 4/4 y boot (16/16); craters, map_editor y boot 47/47 tras las manchas; suite completa con todo: 2111/0 (logs/f8_1/full.log).
Evidencia: tools/probe_structure.gd (sonda de 20–60 casas), tools/capture_destruction.gd; docs/tareas/JUG-106.md.
Limitaciones conocidas:
  - Geometría provisional (cajas, tejado plano): la casa real del juego no se rompe todavía.
  - Agujeros del tamaño de un paño (1,6 m).
  - Los escombros no hieren.
  - Sin coberturas ni portales nuevos.
  - Pico de unos 58 ms al crear más de 100 cuerpos de golpe.
Decisiones nuevas: D296.
Próximo incremento concreto: la casa real (HouseBuilder) rota por el grafo; después F8-2 (celdas), F8-3 (escombro que hiere) y F8-4 (coberturas y brechas).
Punto de reanudación y archivos relevantes: game/destruction/*.gd, content/definitions/structure/*.tres, content/maps/play/map_lab.gd, tests/suites/test_structures.gd.
```

## Avance histórico — cráteres físicos de las explosiones (JUG-105, D295, F8-7), 19/11/2026

```text
Hito y tarjeta activos: F8 (destrucción, doc 17). JUG-105 hecha (pedido del usuario del 19/11).
Última entrega comprobada: test_craters 5/5 (logs/jug105/t1.log); suite completa 2106 comprobaciones, 0 fallos (logs/jug105/full.log), antes del botón del menú; tras el botón, boot y craters 16/16 (logs/jug105/t2.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: menú de arranque → «Laboratorio de cráteres (F8)» (o creador de mapas → «Probar»); F6 (granada) o F7 (mortero/artillería; Mayús+F7 cambia) en el cursor. Los laboratorios antiguos no cavan (sin terreno de alturas).
Implementado y validado:
  - Las explosiones en el suelo dejan un cráter físico según el proyectil: alturas, colisión, malla, pasto quemado y mancha.
  - Varios impactos en el mismo sitio, como mucho 2,5 m de hoyo; la misma explosión no cava dos veces.
  - No cava en casas ni en alto.
  - La navegación se vuelve a hornear en un hilo.
  - Un soldado baja al fondo sin flotar (CR-01…04).
  - Al volver al editor, el mapa queda como antes.
Implementado sin validar: el aspecto, que falta que lo apruebe el usuario (capturas logs/jug105/captures).
Pruebas ejecutadas y resultado: test_craters 5/5; suite completa 2106/0.
Evidencia: tools/capture_craters.gd; docs/tareas/JUG-105.md.
Limitaciones conocidas:
  - Rejilla de 1 m (los cráteres de granada son mínimos).
  - Sin coberturas nuevas en el borde (sí para las balas, por la colisión).
  - El horneado de navegación tarda unos 0,65 s por mapa de 128 m (en un hilo).
  - Líneas blancas sobre las casas en la partida, que ya existían; sin investigar.
  - Las manchas ya no son Decals: se pintan en una máscara de todo el mapa que lee el shader del suelo, y las vecinas se funden (arreglo del encimado al mover la cámara; CR-05). Tras el cambio, craters, map_editor y boot pasan 47/47 (logs/jug105/t3.log).
Decisiones nuevas: D295.
Próximo incremento concreto: F8-1, laboratorio de una casa con grafo estructural y cargas (doc 17 §3.1).
Punto de reanudación y archivos relevantes: game/maps/terrain_crater.gd, game/maps/crater_service.gd, content/maps/play/map_lab.gd, tests/suites/test_craters.gd.
```

## Avance histórico — se puede probar el mapa tras cavar junto a una casa (JUG-104, D294), 19/11/2026

```text
Hito y tarjeta activos: fase WB (doc 18). JUG-104 hecha (fallo encontrado por el usuario el 19/11).
Última entrega comprobada: test_map_editor 31/31 (logs/jug104/map_editor.log); suite completa 2102 comprobaciones, 0 fallos (logs/jug104/full.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)»; cavar junto a una casa y pulsar «Probar».
Implementado y validado:
  - El desnivel junto a una casa ya no impide «Probar»: pasa a MapEditor.warnings() (ME-29).
  - Con el mapa «nuevo» del usuario y un hoyo junto a OBJ-1, «Probar» abre la partida (tools/probe_play_map.gd nuevo pit).
Implementado sin validar: el clic real en «Probar» con el ratón (la herramienta llama a la misma función play()).
Pruebas ejecutadas y resultado: map_editor 31/31; suite completa 2102/0.
Evidencia: tools/probe_play_map.gd (con y sin ventana); docs/tareas/JUG-104.md.
Limitaciones conocidas:
  - El aviso sale solo en la consola; falta mostrarlo en el editor (validadores con avisos de WB-5).
  - Las limitaciones de JUG-102 siguen.
Decisiones nuevas: D294.
Próximo incremento concreto: que el usuario confirme los arreglos y revise el aspecto y los ejes de JUG-102; después, WB-5.
Punto de reanudación y archivos relevantes: content/maps/editor/map_editor.gd (validate, warnings, play), tools/probe_play_map.gd.
```

## Avance histórico — el editor ya no se congela al pintar el terreno junto a casas (JUG-103, D293), 19/11/2026

```text
Hito y tarjeta activos: fase WB (doc 18). JUG-103 hecha (fallo encontrado por el usuario el 19/11).
Última entrega comprobada: test_map_editor 30/30 (logs/jug103/map_editor.log); suite completa 2101 comprobaciones, 0 fallos (logs/jug103/full.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)»; subir o bajar el terreno junto a una casa.
Implementado y validado:
  - La colisión recortada se rehace solo cerca de lo pintado.
  - El pincel se aplica una vez por fotograma.
  - Con 8 casas en 256 m, cada paso del pincel pasa de 250 ms a 27 ms y un trazo de 46 s a 0,9 s (ME-28).
Implementado sin validar: el arreglo con el ratón en la ventana (la prueba llama a las mismas funciones del pincel).
Pruebas ejecutadas y resultado: map_editor 30/30; suite completa 2101/0.
Evidencia: tools/probe_terrain_paint.gd -- 256 8 (antes y después, en docs/tareas/JUG-103.md).
Limitaciones conocidas: al soltar el ratón se rehacen los objetos (unos 110 ms con 16 casas). Las de JUG-102 siguen.
Decisiones nuevas: D293.
Próximo incremento concreto: que el usuario confirme el arreglo y revise lo pendiente de JUG-102 (aspecto y ejes); después, WB-5.
Punto de reanudación y archivos relevantes: game/maps/map_terrain.gd, content/maps/editor/map_editor.gd, tests/suites/test_map_editor.gd (ME-28).
```

## Avance histórico — casa independiente del terreno con ejes, bodega enterrada, dañadas con marcas de batalla y ruinas mejores (JUG-102, D291–D292), 18/11/2026

```text
Hito y tarjeta activos: fase WB (doc 18). JUG-102 hecha (pedido del usuario del 18/11).
Última entrega comprobada: test_map_editor 29/29 (logs/jug102/map_editor.log); suite completa 2100 comprobaciones, 0 fallos (logs/jug102/full.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)». Elegir una casa o bodega con «9 · Seleccionar»: flecha verde = altura, anillo = giro; campos «Altura», «Giro» y «Asentar en el terreno». «Estado» en la sección «Casa».
Implementado y validado:
  - Casas y bodegas guardan su altura (MapObject.y). Subir o bajar el terreno no las mueve.
  - El terreno se recorta dentro de su planta (dibujo, colisión y pasto). Un montículo contra la pared se pisa y dentro sigue el suelo de la casa (ME-27, ME-27b).
  - Ejes de altura y giro, con deshacer y guardado (ME-27).
  - Escalones según la caída del terreno.
  - Bodega enterrada: bóveda unos 2,9 m bajo tierra y caseta con escalera; un soldado baja a la bóveda (ME-24).
  - Dañada: tejado con agujeros reales, impactos en las paredes, vidrios rotos o ventanas vacías, puertas caídas; brecha solo a veces (ME-25).
  - Ruina: paredes desmoronadas en escalones con remate de ladrillo, vigas, chapas, ceniza, cascotes, ladrillos sueltos y chimenea en pie (ME-25). Se sigue entrando por las brechas (ME-26).
Implementado sin validar:
  - Arrastrar los ejes con el ratón en la ventana: las pruebas usan las mismas funciones y los cálculos de rayo.
  - El aspecto, que falta que lo apruebe el usuario.
Pruebas ejecutadas y resultado: map_editor 29/29; suite completa 2100/0.
Cambios en las pruebas:
  - ME-15: el terreno sin capas usa ahora el shader.
  - ME-24: bodega enterrada.
  - ME-25: en la dañada, la brecha pasa a ser opcional y se exigen impactos y agujeros en el tejado.
  - ME-27 y ME-27b, nuevas.
  Detalle en docs/tareas/JUG-102.md.
Evidencia: logs/jug102/captures/village_*.png (tools/capture_village.gd, semilla 1).
Limitaciones conocidas:
  - Los agujeros del tejado son solo de dibujo (la colisión del tejado sigue entera).
  - Los vidrios no frenan nada.
  - Las vigas y los ladrillos sueltos no tienen colisión.
  - Los impactos son rectangulares.
  - Geometría provisional.
Decisiones nuevas: D291, D292.
Próximo incremento concreto: que el usuario revise el aspecto y los ejes; después, WB-5 (zonas y objetivos).
Punto de reanudación y archivos relevantes:
  - game/maps/map_terrain.gd, terrain_layers.gdshader, map_object_builder.gd, map_data.gd;
  - content/maps/editor/map_editor.gd;
  - game/world/cellar_generator.gd, house_damage.gd, house_dressing.gd, house_builder.gd.
```

## Avance histórico — valla en línea, casas de dos plantas, bodega con interior y casas dañadas o en ruinas (JUG-101, D290), 18/11/2026

```text
Hito y tarjeta activos: fase WB (doc 18). JUG-101 hecha (pedido del usuario del 18/11).
Última entrega comprobada: test_map_editor 26/26 (logs/jug101/me4.log). Suite completa: logs/jug101/full.log: 2098 comprobaciones, 0 fallos.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)». Usar «L · Valla en línea»; en la sección «Casa», «Plantas» y «Estado»; «Bodega (pogreb)» en la paleta.
Implementado y validado:
  - Valla en línea: arrastrar pone tramos seguidos y girados, con vista previa. Esc cancela. Un deshacer quita la línea entera.
  - Casas «ua» de dos plantas: escalera en el recibidor, dormitorios y baño arriba. 30 semillas dan casas válidas; un soldado sube al dormitorio más lejano.
  - Bodega de montículo con interior (estantes, barriles). La IA entra despejándola; el montículo para los tiros.
  - Estados «dañada» y «en ruinas» por semilla, en casas «ua» de una y dos plantas y en las de laboratorio:
    · brechas por las que se entra, ventanas rotas y hollín;
    · las ruinas, sin tejado, con paredes rotas y escombro.
    Un soldado entra por una brecha de la calle.
  - Escalinatas con pendiente por tres lados: antes, el soldado que llegaba de lado se atascaba en el costado de 0,4 m.
Implementado sin validar:
  - El aspecto, que falta que lo vea el usuario.
  - El arrastre de la valla con el ratón en la ventana: las pruebas llaman a la misma función.
Pruebas ejecutadas y resultado: ME-01…26 26/26 (logs/jug101/me4.log); suite completa 2098/0 (logs/jug101/full.log). Los avisos de objetos sin liberar al salir ya salían antes (logs/jug100/full1.log).
Evidencia: logs/jug101/captures/village_*.png (tools/capture_village.gd, semilla 1).
Limitaciones conocidas:
  - La bodega está sobre el terreno, con montículo; la subterránea irá con las trincheras (doc 12). La bóveda mide 2,4 m, más que las reales, por la IA.
  - El daño es el estado de antes de la batalla. No es destrucción en partida (F8).
  - La de dos plantas en ruinas conserva el forjado.
  - Geometría provisional.
Decisiones nuevas: D290.
Próximo incremento concreto: que el usuario revise el aspecto. Después, WB-5 (zonas y objetivos) o una herramienta de parcela.
Punto de reanudación y archivos relevantes:
  - game/world/ukrainian_house_generator.gd, house_damage.gd, cellar_generator.gd, house_builder.gd;
  - game/maps/map_object_builder.gd, map_edit_history.gd;
  - content/maps/editor/map_editor.gd;
  - tools/capture_village.gd;
  - tests/suites/test_map_editor.gd;
  - docs/19 §4, docs/tareas/JUG-101.md.
```

## Avance histórico — casas rurales ucranianas, objetos de pueblo y puertas de las casas del mapa (JUG-099/100, D288/D289), 18/11/2026

```text
Hito y tarjeta activos: fase WB (doc 18). JUG-099 (fallo de puertas) y JUG-100 (estilo ucraniano, doc 19) hechas.
Última entrega comprobada: test_map_editor 22/22 (logs/jug100/me2.log). Suite completa: logs/jug100/full1.log: 2093 comprobaciones, 0 fallos.
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)» → «Casa (por semilla)», sección «Casa» → «Estilo»; objetos de pueblo en la paleta.
Implementado y validado:
  - Las puertas cerradas de las casas del mapa se tumban de una patada al cruzarlas; el despeje al entrar y el humo funcionan en ellas (antes, MapLab no tenía DoorBreaching ni RoomClearing).
  - Casas rurales ucranianas por semilla (doc 19): una planta, veranda acristalada, zócalo con escalones, techo de cuatro o dos aguas con chimenea, cocina con estufa, sala y dormitorios en hilera, despensa, puerta trasera, molduras, contraventanas y seis paletas por región.
  - Un soldado sube los escalones y llega a la habitación más lejana; 40 semillas dan casas válidas.
  - Objetos de pueblo: vallas de tablas, de chapa y de ladrillo, cobertizo, cocina de verano, pozo y bodega.
Implementado sin validar: el aspecto final, que falta que vea y apruebe el usuario. Las pruebas no juzgan si «parece ucraniana»; para eso hay capturas.
Pruebas ejecutadas y resultado:
  - ME-01…21: 22/22 (logs/jug100/me2.log).
  - ME-19 falla sin el arreglo de puertas y pasa con él.
  - Suite completa: logs/jug100/full1.log, 2093 comprobaciones, 0 fallos (las casas de laboratorio siguen igual).
Evidencia: logs/jug100/captures/houses_street.png, houses_close.png, houses_back.png y houses_plan.png (tools/capture_houses.gd, semillas 1–5).
Limitaciones conocidas:
  - Geometría provisional y colores lisos (las texturas descargadas se pueden poner por pared).
  - Las vallas se ponen tramo a tramo.
  - Bodegas sin interior.
  - Sin casas de dos plantas modernas.
  - Puertas de 1,2 m y paredes de 0,25 m por la navegación y la cobertura.
  - Los mapas con casas guardados antes cambian a la casa ucraniana; «Laboratorio (antigua)» vuelve a la de antes.
Decisiones nuevas: D288, D289.
Próximo incremento concreto: que el usuario revise el aspecto. Después, WB-5 (zonas y objetivos), o una herramienta de valla en línea y parcela si la pide.
Punto de reanudación y archivos relevantes: game/world/ukrainian_house_generator.gd, house_generator.gd (campos de estilo), house_builder.gd; game/maps/map_object_builder.gd, map_object_catalog.gd; content/maps/play/map_lab.gd; content/maps/editor/map_editor.gd; tools/capture_houses.gd; tests/suites/test_map_editor.gd; docs/19-casas-y-pueblos-ucranianos.md; docs/tareas/JUG-099.md y JUG-100.md.
```

## Avance histórico — creador de mapas WB-3 (casas con texturas) y WB-4 (pintura de suelo y pasto alto) (JUG-096…098, D285–D287), 18/11/2026

```text
Hito y tarjeta activos: fase WB (doc 18). WB-3 = JUG-096 hecha; WB-4 = JUG-097 (suelo) y JUG-098 (pasto alto) hechas.
Última entrega comprobada: test_map_editor 19/19 (logs/jug094/me16.log). Suite completa: ver «Pruebas ejecutadas».
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)» → «Casa (generada)» en la paleta y la sección «Casa», «0 · Pintar pared», «P · Pintar suelo», «V · Pasto alto» y «B · Quitar pasto».
Implementado y validado:
  - Casas del generador por semilla como objeto del mapa:
    · textura de todas las paredes, de una pared (clic con «0 · Pintar pared») y de los suelos;
    · aviso de desnivel y «Aplanar bajo la casa»;
    · en la partida es un Building completo, con cobertura, entrada por orden y techo que se quita.
  - TextureLibrary: encuentra las texturas descargadas (8 en wall, grass, dirt, mud, asphalt) con color, normal y rugosidad.
  - Pintura de suelo con hasta 4 texturas, borde suave, deshacer/rehacer, guardado. La partida dibuja lo mismo.
  - Pasto alto pintado y borrado con el pincel (MultiMesh por trozo, viento, hasta 140 m de la cámara); sigue al terreno; la partida dibuja las mismas matas.
  - La espera del navmesh de la partida de mapas acepta la aparición a 1,5 m del navmesh (navigation_probe_tolerance): con relieve trabajado, la sonda quedaba a 0,3 m y la carga esperaba 5 s y daba error.
  - La partida navega con radio 0,4 m y celdas de 0,1 m (antes, con 0,25 m, las puertas de las casas quedaban cerradas).
Implementado sin validar: el uso con el ratón en la ventana (clic en una pared, arrastrar los pinceles de suelo y pasto). Las pruebas llaman a las mismas funciones.
Pruebas ejecutadas y resultado:
  - ME-01…18 19/19 (logs/jug094/me16.log).
  - Suite completa previa (full3.log): 2071 comprobaciones bien y 2 fallos, todos por la suite del editor, que se cargó a medio editar el pasto mientras corría (no es un fallo del juego).
  - Suites de casas tras extraer HouseBuilder: 87/87 (logs/jug094/proc_refactor.log).
  - Suite completa definitiva: logs/jug094/full4.log: 2090 comprobaciones, 0 fallos.
Evidencia: logs/jug094/captures/editor.png, play.png y play_house.png (tools/capture_map_editor.gd); partida de 128 m lista en ≈ 0,9 s y de 256 m en ≈ 3,8 s, con celdas de 0,1 m.
Limitaciones conocidas:
  - El suelo se mezcla por vértice (cada 1 m): un camino de menos de 2 m sale borroso.
  - 4 texturas de suelo por mapa.
  - Las casas son las del generador. Todavía no hay kit de paredes, huecos y forjados ni modelo destructible (doc 17 §6).
  - Las texturas EXR hay que convertirlas (tools/convert_exr_textures.py) o descargarlas en PNG.
  - El pasto es solo visual (no oculta) y hecho por código; los árboles no se dispersan con pincel. Ambos esperan modelos en assets/vegetation.
Decisiones nuevas: D285, D286, D287.
Próximo incremento concreto: WB-5, zonas y objetivos; mando enemigo asignado a un edificio (F6-8); validadores con avisos.
Punto de reanudación y archivos relevantes: game/maps/{texture_library,map_object_builder,map_data,map_terrain,map_grass,terrain_brush,map_edit_history}.gd, terrain_layers.gdshader, grass.gdshader; game/world/house_builder.gd; content/maps/editor/map_editor.gd; content/maps/play/map_lab.gd y map_play.tscn; tests/suites/test_map_editor.gd; docs/tareas/JUG-096.md, JUG-097.md y JUG-098.md.
```

## Avance histórico — creador de mapas WB-2: objetos (JUG-095, D284) y carpetas para texturas y vegetación, 18/11/2026

```text
Hito y tarjeta activos: fase WB (doc 18), WB-2 = JUG-095 hecha.
Última entrega comprobada: WB-2. test_map_editor 10/10. Suite completa: 2081/2081 (logs/jug094/full2.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)» → herramientas 8 (Colocar objeto) y 9 (Seleccionar).
Implementado y validado:
  - Catálogo de objetos provisionales: sacos (3 y 1,5 m), muro bajo, muro alto, bloque, caja, árbol.
  - Colocar con vista previa y giro (R), seleccionar, mover arrastrando, girar, borrar (Supr). Todo con deshacer y rehacer.
  - Asiento en el terreno: la base va a la esquina más baja; se reasientan al pintar.
  - En la partida: cobertura en sus caras, saltos sobre los sacos, y la navegación los rodea.
  - Validador: soldado dentro de un objeto, objeto fuera del mapa, definición desconocida.
  - Carpetas para recursos descargados, cada una con un LEEME.md (formato, mapas de textura, licencia):
    assets/terrain/{grass,dry_grass,dirt,mud,ploughed_field,asphalt,gravel}
    assets/vegetation/{trees,bushes,grass_blades,rocks}
Implementado sin validar: el uso con el ratón en la ventana (arrastrar, R, Supr). Las pruebas llaman a las mismas funciones.
Pruebas ejecutadas y resultado: ME-01…09 10/10 (logs/jug094/me3.log). Suite completa: 2081/2081 (logs/jug094/full2.log).
Evidencia: logs/jug094/captures/editor.png y play.png (tools/capture_map_editor.gd); partida lista en ≈ 0,4–1,0 s con 128 m.
Limitaciones conocidas:
  - Geometría provisional (cajas). Los árboles no dan sitios de cobertura (el tronco es más estrecho que una cara útil) ni ocultan con la copa.
  - Un muro alto en una cuesta fuerte queda muy enterrado del lado alto.
  - Sin casas (WB-3), pintura ni vegetación real (WB-4).
Decisiones nuevas: D284.
Próximo incremento concreto: WB-3, casas: primero las del generador por semilla como herramienta; después el modelo de datos del edificio destructible (doc 17 §6).
Punto de reanudación y archivos relevantes: game/maps/map_object_catalog.gd, map_object_builder.gd, map_data.gd, map_edit_history.gd; content/maps/editor/map_editor.gd; content/maps/play/map_lab.gd; tests/suites/test_map_editor.gd; docs/tareas/JUG-095.md.
```

## Avance histórico — creador de mapas WB-1: terreno, apariciones y «Probar» (JUG-094, D283), 18/11/2026

```text
Hito y tarjeta activos: fase WB (creador de mapas, doc 18), WB-1 = JUG-094.
Última entrega comprobada: WB-1. Suite propia 6/6. Suite completa: 2076/2077; el único fallo era la prueba del menú de arranque, que comprueba la lista exacta de botones y no incluía el nuevo. Se añadió y boot + map_editor dan 17/17 (logs/jug094/full1.log, boot_me.log).
Versión / renderer / backend: Godot 4.7.2-stable, Forward+, Jolt.
Escena principal y comando: arranque → «Creador de mapas (WB-1)». También content/maps/editor/map_editor.tscn.
Implementado y validado:
  - Datos del mapa: MapData, JSON versionado (schema_version 1) en user://maps/<id>.map.json.
    Alturas cada 1 m en base64, apariciones con ID persistente.
  - Pinceles Subir / Bajar / Alisar / Aplanar con radio y fuerza (TerrainBrush).
  - Deshacer y rehacer por trazo y por aparición (MapEditHistory).
  - Terreno MapTerrain: HeightMapShape3D en la capa del mundo y malla por trozos de 32 m. Solo se rehacen los trozos tocados.
    La colisión coincide con MapData.height_at (0,000 m en 48 puntos).
  - La navegación se hornea sobre el HeightMapShape3D: un soldado sube por orden a una colina de 5 m.
  - Partida en el mapa (MapLab, extiende LabField): escuadrones en sus apariciones, sobre el terreno, y toda la IA.
    «◀ Editor» o F12 vuelve al editor con el mismo mapa.
  - Validador antes de probar: al menos una aparición, dentro del mapa y sin cuesta empinada.
Implementado sin validar: la interacción con el ratón en la ventana (pintar arrastrando, clics, atajos 1–7 y Ctrl+Z/Y). Las pruebas llaman a las mismas funciones; falta probarlo a mano.
Pruebas ejecutadas y resultado: test_map_editor ME-01…05: 6/6 (logs/jug094/me2.log). Suite completa: 2076/2077; el único fallo era la prueba del menú de arranque, que comprueba la lista exacta de botones y no incluía el nuevo. Se añadió y boot + map_editor dan 17/17 (logs/jug094/full1.log, boot_me.log).
Evidencia: capturas logs/jug094/captures/editor.png y play.png (tools/capture_map_editor.gd).
  La partida tarda en abrirse ≈ 1,0 s con un mapa de 128 m y ≈ 3,8 s con uno de 256 m (horneado incluido).
Limitaciones conocidas:
  - Sin objetos, casas, pintura de suelos ni vegetación: llegan en WB-2…WB-4.
  - Tamaño máximo práctico 256 m: el horneado crece con el área (WB-7, por teselas).
  - Partes de la IA suponen un suelo a la altura 0 (amenazas probables); en relieve fuerte pueden fallar.
  - La partida usa las herramientas del campo de pruebas («+ Azul», etc.).
Decisiones nuevas: D283.
Próximo incremento concreto: WB-2, paleta de objetos (sacos, muros, vallas, cajas, árboles provisionales): colocar, mover, girar y borrar, ajustados al terreno, con cobertura y salto.
Punto de reanudación y archivos relevantes: game/maps/*, content/maps/editor/*, content/maps/play/*, tests/suites/test_map_editor.gd, docs/18-creador-de-mapas.md, docs/tareas/JUG-094.md.
```

## Avance histórico — defensa de la casa más segura: ventanas primero, sin embudo fatal (JUG-093, D281), 18/11/2026

- **Hito y tarjeta activos:** F6, ajuste pedido por el usuario tras probarla: JUG-093. Sin verificar por el usuario: JUG-059 a JUG-093.
- **Última entrega comprobada:**
  - Los defensores cubren sobre todo desde ventanas a la calle.
  - Las puertas a la calle se cubren desde la ventana más cercana del mismo lado, vigilando la llegada.
  - Nadie se pone en el embudo fatal de una puerta a la calle.
  - Quien sabe de un enemigo en una entrada que no cubre mira 30 s a la puerta interior por la que llegaría.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** «Casa generada (JUG-074)» → G (4 rojos defienden) o M (mando rojo) → 1 (azules) y atacar. Capturas: `Godot --resolution 1280x720 --path . --script res://tools/capture_defense.gd -- <carpeta>`.
- **Implementado y validado:** HD-01…06 en 5 casas generadas. En las 5, los 4 defensores vigilan hacia fuera y ninguno está en el embudo.
- **Implementado sin validar:** la prueba del usuario en partida.
- **Pruebas ejecutadas y resultado:**
  - `logs/jug093/hd5.log`: 44/44.
  - **Suite completa (`logs/jug093/full1.log`): 2072 comprobaciones, 0 fallos.**
- **Cambios en pruebas:**
  - HD-05 acepta `approach:` como puerta vigilada.
  - HD-06, nueva.
  - HD-03 acepta una ráfaga a través de la pared como reacción del defensor. Motivo en JUG-093: en la semilla 2026, los azules entraron por la otra puerta de la habitación del defensor.
- **Evidencia:** `logs/jug093/` (`hd1…5.log`, `full1.log`, `captures/`).
- **Limitaciones conocidas:**
  - Con dos puertas interiores, el defensor de ventana solo vigila la del camino hacia el enemigo conocido.
  - No se retira al fondo de la habitación para que se le vea menos desde fuera.
- **Decisiones nuevas:** D281.
- **Próximo incremento concreto:** prueba del usuario de la defensa y de F6.
- **Punto de reanudación y archivos relevantes:** `game/ai/defense_planner.gd` (`overwatch_room`), `game/ai/squad_controller.gd` (`_defensible`, `_approach_threats`), `game/ai/autonomous_cover.gd` (`_defend_look`, `_entry_room_near`), `tests/suites/test_house_defense.gd`.

## Avance histórico — F6 completa: flanqueo, reacción, moral, retirada/rendición y mando enemigo (JUG-088…092, D275–D280), 18/11/2026

- **Hito y tarjeta activos:** F6. Implementadas F6-1…F6-8 (JUG-084…092). Sin verificar por el usuario: JUG-059 a JUG-092.
- **Última entrega comprobada:**
  - **JUG-088 (D275, F6-3):** `FlankRouter` compara la ruta directa con ocho desvíos y paga 3 × lo expuesto según `ThreatMap`. Se usa con el paso sigiloso y con `Command.FLANK_PARAMETER`.
  - **JUG-089 (D276, F6-4):** tiempo de reacción: 0,7 s sorprendido, 0,25 s alerta, más con supresión y miedo. El primer disparo sorprendido va con prisa (más disperso). Perderlo de vista menos de 5 s no reinicia la reacción.
  - **JUG-090 (D277, F6-5):** moral por soldado:
    - bajas cercanas, supresión (la mitad a cubierto) y aislamiento ante un enemigo (sin bajar de 0,45);
    - la calma la recupera;
    - estados firme / afectado / quebrado; el miedo afecta a la reacción y la puntería.
  - **JUG-091 (D278, F6-6):** el quebrado sin orden del jugador se retira corriendo a lo más seguro que conoce. Si no tiene adónde, con un enemigo a ≤ 20 m y sin compañeros a ≤ 15 m, se rinde. Los rendidos no reciben órdenes ni se les dispara.
  - **JUG-092 (D279, F6-8, M4-F):** `EnemyCommander` defiende cualquier `Building` con defensores y reserva. Solo sabe lo que sus soldados ven u oyen, con 2 s de retraso de radio. Cada 2 s decide por utilidad entre mantener, reforzar, contraatacar flanqueando o retirarse.
  - **D280:** destino ocupado en `Locomotion`; moral apagada en tres laboratorios antiguos.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:**
  - «Casa generada (JUG-074)» → tecla M: mando rojo, 4 dentro y 2 de reserva detrás → tecla 1 (azules) y atacar.
  - Seleccionar un soldado: el HUD muestra moral y «RENDIDO»; F10, decisiones; F11, mapa de amenaza.
  - Pruebas: `Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd [-- --suite a,b]`.
- **Implementado y validado:** FL-01..04, RT-01..04, MO-01..04, SU-01..04, MC-01..05 y la suite completa.
- **Implementado sin validar:** la prueba del usuario en partida (sensación del tiempo de reacción, ritmo de la moral, decisiones del mando).
- **Pruebas ejecutadas y resultado:**
  - `logs/jug088/full2.log`, primera suite completa con F6-4…F6-8: 14 fallos. Asomos que nunca disparaban (reacción reiniciada al agacharse) y moral demasiado brusca, más pruebas que miraban un instante.
  - `logs/jug088/full3.log`: 1 fallo (VT-06).
  - `logs/jug088/full4.log`: 9 fallos por la primera versión del destino ocupado.
  - **`logs/jug088/full5.log`, final: 2067 comprobaciones, 0 fallos.**
- **Cambios en pruebas (explicados en JUG-089, JUG-090 y D280):**
  - `test_lab_cover`, `test_lab_suppression` y `test_contact_search` apagan la moral: miden otra conducta bajo fuego extremo.
  - `test_morale` apaga la retirada.
  - MO-04 ahora exige un enemigo conocido y el suelo de 0,45.
  - M3-44 mira una observación entera y acepta que ya estuviera observando.
  - VT-06 pide «al otro lado del muro» en vez de z ≥ 1, y dice dónde acaba cada uno.
- **Evidencia:** `logs/jug088/` (`iso*.log`, `vt*.log`, `full2…5.log`).
- **Limitaciones conocidas:**
  - El mando enemigo solo defiende un edificio, y cada acción (reforzar o contraatacar) se hace una vez.
  - La rendición no tiene captura ni prisioneros.
  - La moral no tiene liderazgo (oficiales).
  - El flanqueo solo prueba desvíos laterales simples.
  - F6-7 ya estaba hecha (JUG-077/078).
- **Decisiones nuevas:** D275–D280.
- **Próximo incremento concreto:** prueba del usuario de F6 y elegir el siguiente hito según PLANIFICACIÓN.
- **Punto de reanudación y archivos relevantes:** `game/ai/flank_router.gd`, `reaction_time.gd`, `autonomous_fire.gd`, `morale_service.gd`, `break_response.gd`, `enemy_commander.gd`; `game/units/locomotion.gd` (`_destination_taken`); `content/maps/labs/lab_procedural.gd` (`start_red_command`, tecla M).

## Avance histórico — ceder el paso, asaltos más fluidos, F6-1 y F6-2 (JUG-084…087, D271–D274), 18/11/2026

- **Hito y tarjeta activos:** F6. Implementadas: JUG-084 a JUG-087. Siguiente: F6-3, rutas de flanqueo. Sin verificar por el usuario: JUG-059 a JUG-087.
- **Última entrega comprobada:**
  - **JUG-084 (D271):** el soldado sin orden deja pasar al que tiene una. Si no cabe a un lado, retrocede hasta salir de su línea. Después vuelve a su sitio, guardando su puesto (`Soldier.giving_way`). Quien vuelve no obliga a nadie a apartarse. Esto cierra la limitación de la escalera de la casa 7.
  - **JUG-085 (D272):** en la agresiva, granada y ráfaga de reconocimiento solo con sospecha (amenaza recordada en la habitación); por la escalera, siempre. Ha pasado de 11,3 a 7,3 s por habitación.
  - **JUG-086 (D273, F6-1):** `UtilityDecision`: cada decisión de cobertura guarda opciones, términos, la elegida, el margen y el motivo. F10 la dibuja y el HUD la muestra.
  - **JUG-087 (D274, F6-2):** `ThreatMap`: peligro por punto según la memoria de cada soldado, con caché. F11 lo dibuja.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** laboratorio de cobertura u otro → seleccionar un soldado → F10 (por qué decide) y F11 (dónde le pueden ver). Asaltos: «Casa generada (JUG-074)» → menú de la casa «agresiva». Pruebas: `Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd [-- --suite a,b]`. Medida de despejes: `--script res://tools/measure_clearing.gd`. Capturas: `--script res://tools/capture_decisions.gd -- <carpeta>`.
- **Implementado y validado:**
  - GW-01..05 (`test_give_way`);
  - AF-01..03 (`test_aggressive_frag`);
  - UD-01..03 (`test_utility_decision`);
  - TM-01..04 (`test_threat_map`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa intermedia (`logs/jug085/full1.log`):** 2039 comprobaciones, 5 fallos:
    - SC-01/ST-01: ping-pong al ceder el paso;
    - BE-04: esperaba una granada en cada habitación.

    Los dos quedaron corregidos.
  - **Suite completa final (`logs/jug086/full1.log`):** 2046 comprobaciones, **0 fallos**.
- **Cambios en pruebas:**
  - **CT-01/02, SF-03 y BE-04:** ahora los azules oyen ruido en las habitaciones. Medían la técnica de la granada y daban por hecho que la agresiva la lanzaba siempre; la técnica medida no cambia.
  - **Medición en GW:** «llegó» significa ahora «en la habitación del destino y fuera de la escalera».
- **Evidencia:**
  - `logs/jug084/`, `logs/jug085/` (`measure0.log` y `measure2.log`, `af2.log`, `ct4.log`, `sc2.log`);
  - `logs/jug086/` (`ud2.log`, `tm1.log`, `full1.log`, `captures/`).
- **Limitaciones conocidas:**
  - Solo la decisión de cobertura usa `UtilityDecision`.
  - `ThreatMap` mide a la altura del pecho de alguien de pie, y su rejilla F11 se dibuja a la altura del soldado.
  - La sospecha de la agresiva solo usa la memoria; no deduce por puertas cerradas.
  - Siguen las de JUG-083: el ragdoll depende del orden de las suites, y el oído y las paredes tienen límites.
- **Decisiones nuevas:** D271, D272, D273, D274.
- **Próximo incremento concreto:** F6-3, rutas de flanqueo que pagan por cruzar zonas batidas según `ThreatMap` (plan en REANUDAR).
- **Punto de reanudación y archivos relevantes:**
  - código: `game/ai/give_way_service.gd`, `game/ai/room_clearing.gd` (`suspects_room`), `game/ai/utility/utility_decision.gd`, `game/ai/autonomous_cover.gd` (`_record`), `game/ai/threat_map.gd`, `game/ui/decision_debug_view.gd`, `game/ui/threat_map_view.gd`, `game/core/command_dispatcher.gd` (`_apply_move`).

## Avance histórico — arreglos, asalto a la escalera, repliegue, oído realista y disparo a través de tabiques (JUG-079…083, D266–D270), 18/11/2026

- **Hito y tarjeta activos:** F6-7, JUG-079 a JUG-083 implementadas. Sin verificar por el usuario: JUG-059 a JUG-083.
- **Última entrega comprobada:**
  - **JUG-079 (D266):** pendientes menores del despeje: el lanzador ya no se bloquea con su propia granada, y se cambia de lanzador si hace falta.
  - **JUG-080 (D267):** la entrada agresiva lanza granada escaleras arriba. Si les disparan subiendo, vuelven al pie y reintentan (con granada o subiendo de dos en dos). El fuego amigo se comprueba hasta donde llega la bala.
  - **JUG-081 (D268):** los defensores se repliegan a otra habitación o planta cuando cae un compañero de su habitación, o cuando ven dentro más enemigos que compañeros.
  - **JUG-082 (D269):** se oyen los pasos según la velocidad. El paso sigiloso, nuevo (Ctrl + Mayús + clic derecho), no se oye. Paredes y suelos atenúan. Las zonas oídas llevan error y altura, nunca la posición real ni la identidad. Quien recibe fuego sin ver a nadie se gira hacia donde oyó los disparos.
  - **JUG-083 (D270):** un soldado quieto que oye a alguien tras un tabique de una casa generada tira una ráfaga corta a través de la pared, a la zona oída (con su error), con el 60% del daño. Nunca a través de fachadas ni al descubierto.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** arranque → «Casa generada (JUG-074)» → G (rojos defienden) → tecla 1 (azules) → menú de la casa «Entrada táctica» o «agresiva». Paso sigiloso: seleccionar y Ctrl + Mayús + clic derecho. Pruebas: `Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd [-- --suite a,b,…]`; desde JUG-083 se pueden pasar varias suites separadas por comas.
- **Implementado y validado (pruebas sueltas):**
  - SA-01..03 (`test_stairs_assault`);
  - DR-01..03 (`test_defender_retreat`);
  - FS-01..06 (`test_footsteps`, `logs/jug082/footsteps.3.log`);
  - FR-01/02 (`test_fire_reaction`, `logs/jug082/fire_reaction.1.log`);
  - WF-01..04 (`test_wall_fire`, `logs/jug083/wf2.log`).
- **Arreglos de escalera (JUG-083, validados en la suite completa final):**
    - `RoomClearing.off_stairs_spot`: a media escalera, compara con el suelo del extremo más cercano. Antes, un soldado cubriendo en la mitad de arriba del tramo no encontraba salida y tapaba el paso.
    - `Locomotion.give_way`: dos que andan y se bloquean de frente ceden por ID; si no hay hueco a los lados, el que cede retrocede.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa con JUG-081 (`logs/jug081/full1.log`):** 2019 comprobaciones, 1 fallo: PRC-02, semilla 7.
  - **Suite completa con JUG-082 (`logs/jug082/full1.log`):** 2027 comprobaciones, 2 fallos: PRC-02 semilla 7, y ART6-03, la física del ragdoll según el orden (sola pasa, `cpr1.log`).
  - **Suite completa con JUG-083 (`logs/jug083/full1.log`):** 2031 comprobaciones, 2 fallos: PRC-02 y SA-02, los dos en la semilla 7, agresiva, por soldados parados en la escalera.
  - **Grupo de suites de escaleras y despeje** (`stairs_clearing, procedural_clearing, house_defense, stairs_assault, split_clearing, two_storey`):
    - `stairs_suites1.log`, con el arreglo de `off_stairs_spot`: PRC-02 falla por un bloqueo mutuo al pie de la escalera;
    - `stairs_suites2.log`, con la cesión entre dos que andan: solo SA-02;
    - `stairs_suites3.log`, con la retirada: igual;
    - `dbg2.log`, mismo código con un registro temporal: 56/56. El atasco no es determinista.
  - **Suite completa final (`logs/jug083/full2.log`), sin el registro temporal:** 2031 comprobaciones, **0 fallos**.
- **Cambios en pruebas:**
  - Nuevas: `test_footsteps.gd`, `test_fire_reaction.gd` y `test_wall_fire.gd`. En `test_wall_fire.gd`, WF-03 solo cuenta una casa si los pasos se oyeron; si no, «no dispara» no prueba nada.
  - `run_tests.gd` acepta varias suites separadas por comas, para reproducir fallos que dependen del orden.
- **Evidencia:** `logs/jug079/`, `logs/jug081/`, `logs/jug082/`, `logs/jug083/`.
- **Limitaciones conocidas:**
  - **Escalera de la casa 7 (entrada agresiva):** el atasco no es determinista. Con los arreglos, la suite completa final no falló, pero no se pudo comprobar que no vuelva. Queda un caso posible: dos soldados ya sin orden, parados en la escalera, no pueden cederle el paso a un tercero (no hay hueco a los lados y solo los que andan retroceden).
  - **ART6-03, ART2-04 y DMG-01:** la física del ragdoll varía según el orden de las suites.
  - **Oído:** las superficies no cambian el ruido; no suenan puertas, recargas ni voces; el paso sigiloso no tiene animación propia.
  - **Paredes:** solo los tabiques de las casas generadas se atraviesan. No hay material, grosor ni agujeros visibles.
- **Decisiones nuevas:** D266, D267, D268, D269, D270.
- **Próximo incremento concreto:** lo que pida el usuario tras probar. Candidato: que un soldado parado sin orden en una escalera deje paso, para cerrar el caso anterior.
- **Punto de reanudación y archivos relevantes:**
  - código: `game/units/locomotion.gd` (`give_way`, `_back_off_point`), `game/ai/room_clearing.gd` (`off_stairs_spot`, `_stairs_floor_y`, `_step_hold`), `game/ai/hearing_service.gd`, `game/ai/fire_reaction.gd`, `game/ai/blind_fire.gd`, `game/ai/defender_retreat.gd`, `game/combat/fire_control.gd`;
  - pruebas: `tests/suites/test_stairs_assault.gd`, `test_procedural_clearing.gd`.

## Avance histórico — asegurar la casa solos tras entrar (JUG-078, D265), 17/11/2026

- **Hito y tarjeta activos:** F6-7 (segundo incremento), JUG-078 implementada. Sin verificar por el usuario: JUG-059 a JUG-078.
- **Última entrega comprobada:**
  - Tras «Entrada táctica» o «agresiva» del menú de la casa, cuando está despejada entera, se reparten solos para defenderla; ya no se quedan agrupados en la habitación de destino. «Defender la casa» sigue en el menú para probarlo sin despejar.
  - Vigilan solo lo que importa: las puertas a la calle, las ventanas a la calle (agrupadas por fachada) y la escalera solo si nadie defiende la planta de abajo. Nunca una puerta interior. Se colocan algo apartados de las puertas a la calle (3 m; 1,5 m si no hay otro sitio desde donde verla).
  - Defensor: apunta siempre, dispara aunque vaya a su puesto, no se asoma por una puerta y no se cambia de sitio con el enemigo a la vista. Vuelve al puesto mirando a su entrada; si el enemigo ya está dentro, mira a la puerta por la que llegaría.
  - Escaleras: nadie se queda parado en lo alto ni en su salida. Quien se queda cubriendo o defendiendo tampoco al pie.
  - Granadas: margen de 0,9 m sobre dónde puede rodar; el que la lanza no se queda al descubierto volviendo a cubierto.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** arranque → «Casa generada (JUG-074)» → tecla 1 dos veces (cuatro azules) → clic en la casa → «Entrada táctica» o «agresiva»: despejan y luego la defienden. «Defender la casa» en el mismo menú (G: rojos que la defienden). Medida de escaleras: `Godot --headless --fixed-fps 60 --path . --script res://tools/measure_stairs.gd [-- semillas] [n=6]`.
- **Implementado y validado:** HD-01..05, PRC-01/02, SC-01..06, ST-01..03, BE-01..08 y `test_clearing`: 93/93 en `logs/jug078/u_*.log`. Escaleras: 0,0 s de atasco con 4 soldados y 0,9 s con 6, en 5 casas (`stairs_final4.log`, `stairs_final6.log`; antes, 5,0 s en la semilla 7).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa final (`logs/jug078/full3.log`):** 2013 comprobaciones, 0 fallos.
  - **Suite completa anterior (`full2.log`):** 2 fallos en PRC-02. En la semilla 7, el lanzador recibía esquirlas: la nueva espera por la mecha lo paraba al descubierto mientras volvía a cubierto (arreglado y comprobado en `prc7e.log`). En la semilla 2026, 35 s de atasco; no se repitió en las pasadas siguientes.
  - **Combate largo de 10 min, semilla 20261020 (`soak1.log`):** OK, 0 errores del motor, 0 huérfanos.
- **Cambios en pruebas:**
  - PRC-01/02, SC-01, ST-01, ST-02 y BE-03 ya no esperan a todos agrupados en el destino. Ahora esperan como mucho 40 s a que todos estén quietos en su puesto de defensa dentro de la casa (`LabHarness.wait_defending`), porque la orden final del menú es ahora defenderla.
  - HD-05 es nueva: ninguna puerta interior vigilada; la escalera, solo sin defensores abajo; con defensores suficientes, todas las puertas a la calle y alguna ventana.
  - En PRC y HD hay más detalle impreso cuando alguien es alcanzado.
- **Evidencia:** `logs/jug078/` (`u_*.log`, `full2.log`, `full3.log`, `soak1.log`, `stairs_final4.log`, `stairs_final6.log`, `prc7d.log`, `prc7e.log`).
- **Limitaciones conocidas:**
  - Los vigías de ventana siguen haciendo sus asomos periódicos (D242). Con 6 soldados casi nunca están todos quietos a la vez.
  - Con más defensores que vigías, los que sobran van a las habitaciones con más valor; no hay reserva móvil.
  - PRC-02 (agresiva) sigue cerca de su límite de atasco en algunas pasadas (12–15 s, máx. 18; en la casa de 3 plantas llegó a 35 s una vez, en `full2.log`, antes del arreglo del lanzador).
  - Sigue fuera: repliegue entre habitaciones, disparo a través de paredes, asalto a una escalera defendida.
- **Decisiones nuevas:** D265.
- **Próximo incremento concreto:** lo que pida el usuario tras probar; candidatos: repliegue entre habitaciones o asalto a una escalera defendida.
- **Punto de reanudación y archivos relevantes:** `game/ai/defense_planner.gd`, `game/ai/squad_controller.gd`, `game/ai/room_clearing.gd`, `game/ai/autonomous_cover.gd`, `game/ai/autonomous_fire.gd`, `game/ai/peek_controller.gd`, `tests/suites/test_house_defense.gd`, `tests/support/lab_harness.gd`, `tools/measure_stairs.gd`.

## Avance histórico — defensores en las casas: «Defender la casa» (JUG-077, D264), 14/11/2026

- **Hito y tarjeta activos:** F6-7 (primer incremento), JUG-077 implementada. Sin verificar por el usuario: JUG-059 a JUG-077.
- **Última entrega comprobada:** enemigos que defienden una casa generada, y el despeje probado contra alguien que dispara.
  - Orden «Defender la casa» en el menú del edificio (cualquier bando): se reparten por las habitaciones según la forma de cada casa (las interiores y la cabecera de la escalera primero, como mucho dos por habitación), cada uno en el mejor sitio de su habitación para cubrir una entrada, nunca en la escalera ni en el umbral.
  - El defensor mira a su entrada aunque oiga a alguien detrás de una pared, no sale a buscarlo, lleva el fusil al hombro si sabe de enemigos, vuelve a su puesto si se aparta para dejar pasar y reintenta si se atasca en la escalera.
  - Para todos: un asomo ya no cruza una puerta a otra habitación; no se dispara si un compañero queda dentro del cono de la dispersión (fuego amigo en la escalera).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** arranque → «Casa generada (JUG-074)» → G (dos rojos defienden; otra G, dos más) → tecla 1 dos veces (cuatro azules) → menú de la casa «Entrada táctica» o «agresiva». También: seleccionar soldados → menú de la casa «Defender la casa». Capturas: `--resolution 1280x720 --path . --script res://tools/capture_defense.gd -- <carpeta>`.
- **Implementado y validado:** HD-01..04 (`test_house_defense`, 15/15 en `logs/jug077/hd9.log`), SEQ-03 con la referencia al día; captura revisada (`logs/jug077/cap/def_42_p0.png`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug077/full2.log`, tras los arreglos de `FireControl`):** 2008 comprobaciones, 1 fallo: PRC-02, semilla 7, agresiva. Una esquirla de la granada de un equipo, que rodó, alcanzó a uno de otro equipo que esperaba en el pasillo. Sola pasó (`prc2.log`, 8/8). Arreglo: la comprobación de «otro equipo al alcance» mira también dónde queda la granada tras rodar, como la del propio equipo (D263). Después de eso, las cuatro suites de despeje dan 38/38 (`cqb1.log`, sin impactos en azules) y la de defensa 15/15 (`hd10.log`). No se pudo reproducir el fallo a voluntad: el arreglo cubre la causa más probable.
  - **Primera suite completa (`full1.log`):** 2008 comprobaciones, 3 fallos: SEQ-03 (la copia de referencia de la prueba no tenía el cono de D264; puesta al día, 0 diferencias en `sim_equivalence.log` y en `full2.log`), DMG-01 (pasa sola, `health_states.log`; física según el orden) y ART2-04 (abierto desde JUG-072). En `full2.log` pasaron los tres, y también ART6-03.
  - **Combate largo de 10 min, semilla 20261020:** `soak1.log` dio un error del motor (caja de tamaño negativo con mucha dispersión) y `soak2.log` un disparo marcado como tapado por el escenario. Los dos están arreglados (D264); `soak3.log`: OK, 0 errores, 0 huérfanos.
- **Cambios en pruebas:** BE-01 espera ahora «Defender la casa» en el menú; SEQ-03, la referencia con los cambios de `FireControl` (cono y `line_blocker`); HD-02 se precisó (ninguno sale de su habitación y, medido cuando no está asomado, sigue a menos de 0,5 m de su puesto); en HD-03/04 los dos azules del laboratorio se apartan mientras los rojos toman sus puestos.
- **Evidencia:** `logs/jug077/` (`hd9.log`, `hd10.log`, `full1.log`, `full2.log`, `prc2.log`, `cqb1.log`, `sim_equivalence.log`, `health_states.log`, `soak1.log`…`soak3.log`, `cap/`).
- **Limitaciones conocidas:**
  - Los defensores no se repliegan ni disparan a través de paredes (otras tarjetas de F6-7); no hay mando enemigo que decida defender (M4-F).
  - Una escalera con defensor arriba es casi infranqueable para la agresiva: en la semilla 23 los defensores abaten a los cuatro azules (HD-04 solo mide). Falta que el asalto use granada o apoyo en la escalera.
  - Los defensores siguen haciendo los asomos de vigilancia por su hueco (D242); se separan del puesto mientras dura el asomo.
  - DMG-01, ART6-03 y ART2-04: física del ragdoll según el orden de las suites (en `full2.log` pasaron los tres).
  - PRC-02 falló una vez en la suite completa y no se reprodujo; el arreglo de las granadas entre equipos cubre la causa más probable.
- **Decisiones nuevas:** D264.
- **Próximo incremento concreto:** repliegue entre habitaciones y disparo por paredes al oír, o el asalto a una escalera defendida; lo que pida el usuario tras probar.
- **Punto de reanudación y archivos relevantes:** `game/ai/defense_planner.gd`, `game/ai/squad_controller.gd`, `game/ai/autonomous_cover.gd`, `game/ai/contact_search.gd`, `game/ai/peek_controller.gd`, `game/combat/fire_control.gd`, `game/core/command_dispatcher.gd`, `content/maps/labs/lab_procedural.gd`, `tests/suites/test_house_defense.gd`, `docs/tareas/JUG-077.md`.

## Avance histórico — casas generadas y conducta entre plantas en cualquier edificio (JUG-074, D261–D263), 14/11/2026

- **Hito y tarjeta activos:** F4, JUG-074 implementada (cierra F4-4). Sin verificar por el usuario: JUG-059 a JUG-076.
- **Última entrega comprobada:** casas generadas por semilla (1 a 3 plantas, pasillo, habitaciones, puertas, ventanas, escalera, muebles y giro distintos) y la IA de interiores funcionando en todas.
  - Una sola «Entrada táctica» o «agresiva» despeja todas las habitaciones de todas las plantas; las que solo tienen puerta a la calle, al final y por fuera.
  - Entre plantas: desde una ventana de arriba se ve la calle; el forjado tapa; por el hueco de la escalera se ve. Las amenazas probables de las ventanas, en el suelo de la calle; el rellano vigila su escalera. Arriba o abajo ya no cuenta como «cerca» (D261).
  - Granadas: no se sueltan con nadie del equipo ni de otro equipo al alcance, ni con alguien que vaya a cruzarlo; quien iba a cruzarlo se para hasta que explota (D263).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** arranque → «Casa generada (JUG-074)». N: otra casa; F5: la misma. Tecla 1 dos veces (cuatro azules) → menú de la casa «Entrada táctica» o «agresiva». Capturas: `--resolution 1280x720 --path . --script res://tools/capture_procedural.gd -- <carpeta>`.
- **Implementado y validado:** HG-01..04, PRC-01/02, FP-01..05, SC-01..06, ST-01..03, TS-01..07; capturas revisadas (`logs/jug074/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug074/full4.log`, tras el último arreglo):** 1994 comprobaciones, 1 fallo: ART6-03 de `test_cpr` (el tendido boca abajo: −0,42; tiene que bajar de −0,5). Suelta pasa 75/75 (`logs/jug074/cpr1.log`). Es la física del ragdoll sensible al orden, igual que en JUG-075.
    - Sin fallos: `test_house_generator`, `test_procedural_clearing`, `test_floor_perception`, `test_clearing`, `test_split_clearing`, `test_stairs_clearing`, `test_two_storey`, `test_boot`.
    - ART2-04 de `test_drag` (abierto desde JUG-072) pasó en la completa (0,37 m); suelta falla (0,56 m, `logs/jug074/drag1.log`): física del ragdoll, sin relación con esta tarjeta.
  - **Las cuatro suites de despeje juntas (`logs/jug074/cqb6.log`):** 38/38. **`test_procedural_clearing` sola (`logs/jug074/prc2.log`):** 8/8 (antes del último arreglo, `prc1.log`, la semilla 7 agresiva pasó por 0,3 s el límite de atasco: clavado en el pie de la escalera).
  - Ningún impacto de granada en azules en la suite completa (SC-06: 0; PRC-02: 0).
  - **Combate largo de 10 min, semilla 20261020 (`logs/jug074/soak3.log`, tras el último arreglo; también `soak2.log`):** OK, 0 errores del motor, 0 huérfanos.
- **Evidencia:** `logs/jug074/` (`full4.log`, `full3.log`, `cqb6.log`, `prc2.log`, `soak3.log`, `hg4.log`, `fp4.log`, capturas en `cap/`).
- **Limitaciones conocidas:**
  - Los límites de tiempo y de atasco de PRC se midieron en casas generadas (14 s y 1,5 s por habitación); la agresiva tarda bastante más que la táctica (esperas a cubierto y a la mecha).
  - FP comprueba líneas de vista, no el campo de visión (depende de hacia dónde barre la mirada).
  - Solo casas: no hay naves, bloques de pisos ni tejados transitables.
  - Medido sin enemigos dentro.
  - La agresiva en la casa fija tarda ahora 98–127 s según la pasada (máx. 140): las esperas a que nadie quede al alcance la alargan.
  - ART6-03 (orden de las pruebas) y ART2-04 suelta siguen abiertos.
- **Decisiones nuevas:** D261 (distancias con la altura), D262 (casas generadas e IA de interiores genérica), D263 (granadas sin alcanzar a compañeros, arrastrarse para levantarse, reenvío al entrar, ruta ceñida al estar clavado).
- **Próximo incremento concreto:** lo que pida el usuario tras probar; candidatos: fuego desde ventanas de arriba con enemigos en la calle, otros tipos de edificio.
- **Punto de reanudación y archivos relevantes:** `game/world/house_generator.gd`, `content/maps/labs/lab_procedural.gd`, `game/ai/room_clearing.gd`, `game/ai/squad_controller.gd`, `game/units/posture.gd`, `game/units/locomotion.gd`, `game/units/soldier.gd`, `tests/suites/test_house_generator.gd`, `tests/suites/test_procedural_clearing.gd`, `tests/suites/test_floor_perception.gd`, `docs/tareas/JUG-074.md`.

## Avance histórico — botones para ver la planta baja o la alta (JUG-076, D260), 13/11/2026

- **Hito y tarjeta activos:** F4, JUG-076 implementada. Sigue JUG-074 (vista, fuego y contactos entre plantas). Sin verificar por el usuario: JUG-059 a JUG-076.
- **Última entrega comprobada:** en la casa de dos plantas, panel «Ver planta» (Auto / Planta baja / Planta alta) junto a la ayuda; con una planta elegida se quita el techo aunque no haya nadie dentro.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** arranque → «Casa de dos plantas (F4-4)» → botones «Ver planta». Capturas: `--resolution 1280x720 --path . --script res://tools/capture_two_storey.gd -- <carpeta>`.
- **Implementado y validado:** TS-07; capturas revisadas (`logs/jug076/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:** `test_two_storey` 18/18, `test_stairs_clearing` 4/4, `test_split_clearing` 7/7, `test_boot` 12/12 (`logs/jug076/`). Suite completa no repetida (cambio de interfaz de un solo laboratorio; repetidas todas las suites que lo abren). La última completa es la de JUG-075.
- **Evidencia:** `logs/jug076/`.
- **Limitaciones conocidas:** solo en este laboratorio (es el único edificio con dos plantas); posición fija a la derecha de la ayuda.
- **Decisiones nuevas:** D260.
- **Próximo incremento concreto:** JUG-074, o lo que pida el usuario.
- **Punto de reanudación y archivos relevantes:** `game/ui/floor_view_panel.gd`, `content/maps/labs/lab_two_storey.gd`, `tests/suites/test_two_storey.gd`, `docs/tareas/JUG-076.md`.

## Avance histórico — despeje de toda la casa por la escalera (JUG-075, D259), 13/11/2026

- **Hito y tarjeta activos:** F4, JUG-075 implementada. Sigue JUG-074 (vista, fuego y contactos entre plantas). Sin verificar por el usuario: JUG-059 a JUG-075.
- **Última entrega comprobada:** una sola «Entrada táctica» despeja las dos plantas.
  - La planta en la que están primero; a la escalera van todos juntos y arriba (o abajo) se vuelven a repartir.
  - Caminos dentro: esperan cerca de la puerta, se agrupan sin cruzarse, el que tapa el paso se arrima.
  - Agresiva: ninguna granada alcanza a otro equipo (comprobado también justo antes de soltarla).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** arranque → «Casa de dos plantas (F4-4)» → tecla 1 dos veces (cuatro azules) → menú de la casa «Entrada táctica».
- **Implementado y validado:** ST-01…03, SC-01…06, TS-01…06.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug075/jug075_tests.log`):** 1957 comprobaciones, 1 fallo: ART6-03 de `test_cpr` (el tendido boca abajo: −0,42; tiene que bajar de −0,5). Suelta pasa 75/75 (−0,50, justo en el límite; `logs/jug075/test_cpr.log`). Es la física del ragdoll sensible al orden (como ART2-04 en JUG-072/073, que esta vez pasó); sin relación con el despeje.
  - **Despeje:** `test_split_clearing` 7/7, `test_stairs_clearing` 4/4, `test_two_storey` 14/14; el resto de suites de despeje, dentro de la suite completa.
  - **Combate largo de 10 min, semilla 20261020 (`logs/jug075/soak.log`):** OK, 0 errores, 0 huérfanos.
- **Evidencia:** `logs/jug075/` (copias de los archivos antes del cambio en `logs/jug075/*.bak`).
- **Limitaciones conocidas:** ver `docs/tareas/JUG-075.md`:
  - en el pasillo de 0,57 m junto a la escalera nadie puede adelantar a un compañero parado; al agruparse al final alguno puede quedar a un par de metros de su hueco;
  - con tres, cerca del límite de tiempo;
  - medido sin enemigos dentro.
- **Decisiones nuevas:** D259.
- **Próximo incremento concreto:** JUG-074, o lo que el usuario pida tras probar el CQB.
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd`, `game/ai/entry_support.gd`, `game/ai/gather_planner.gd`, `game/core/route_shaper.gd`, `game/core/command_dispatcher.gd`, `game/units/locomotion.gd`, `tests/suites/test_stairs_clearing.gd`, `docs/tareas/JUG-075.md`.

## Avance histórico — CQB por equipos y puestos al momento (JUG-073, D258), 13/11/2026

- **Hito y tarjeta activos:** F4, JUG-073 implementada. Siguen JUG-074 (vista, fuego y contactos entre plantas) y JUG-075 (despeje por la escalera). Sin verificar por el usuario: JUG-059 a JUG-073.
- **Última entrega comprobada:** al despejar una casa, ya dentro se reparten en equipos de dos, cada uno a una habitación.
  - Cada fila de dentro se decide al llegar a la puerta, cada uno en su lado del marco.
  - En la casa de dos plantas, la planta baja con cuatro: de 74,7 s a 23,9 s.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** arranque → «Casa de dos plantas (F4-4)» → tecla 1 dos veces (cuatro azules) → menú de la casa «Entrada táctica».
- **Implementado y validado:** SC-01 a SC-06 (`logs/jug073/jug073_t7.log`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug073/tests.log`):** 1954 comprobaciones, 2 fallos.
    - ART2-04 de `test_drag`: el de JUG-072, sin relación con este cambio.
    - SF-01 de `test_stack_flank`: exigía a todos en la fila también dentro. Adaptado a D258 (dentro, solo los que entran) y repetido: 4/4 (`logs/jug073/stack_flank.log`).
  - **Despeje:** `test_clearing` 22/22, `test_building_entry` 16/16, `test_entry_support` 5/5, `test_two_storey` 14/14.
  - **Combate largo de 10 min, semilla 20261020 (`logs/jug073/soak.log`):** OK, 0 errores, 0 huérfanos.
- **Evidencia:** `logs/jug073/` (medición de antes en `jug073_baseline.log`).
- **Limitaciones conocidas:**
  - un equipo que cubre no se une a otro;
  - con tres no se reparten;
  - el apoyo exterior va con el primer equipo;
  - medido sin enemigos dentro.
- **Decisiones nuevas:** D258.
- **Próximo incremento concreto:** JUG-074, o lo que el usuario pida tras probar el CQB.
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd`, `game/ai/entry_support.gd`, `game/world/building.gd` (`closed_door_on`), `tests/suites/test_split_clearing.gd`, `docs/tareas/JUG-073.md`.

## Avance histórico — casa de dos plantas con escalera (JUG-072, F4-4, D257), 13/11/2026

- **Hito y tarjeta activos:** F4 (F4-4), JUG-072 implementada. Siguen JUG-073 y JUG-074. Sin verificar por el usuario: JUG-059 a JUG-072.
- **Última entrega comprobada:** laboratorio «Casa de dos plantas (F4-4)».
  - Cinco habitaciones abajo y cuatro arriba, con escalera.
  - Los soldados suben y bajan, y se agrupan en una habitación de arriba.
  - La vista muestra la planta en la que están; Re Pág / Av Pág / Fin.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de dos plantas (F4-4)». Capturas: `--resolution 1280x720 --path . --script res://tools/capture_two_storey.gd -- <carpeta>`.
- **Implementado y validado:** TS-01 a TS-06 (14/14). Capturas revisadas en `logs/jug072/cap`.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug072/tests2.log`):** 1948 comprobaciones, 1 fallo: ART2-04 de `test_drag` (ver abajo). TS-01…06 y M3-42 pasan.
  - **Primera pasada (`logs/jug072/tests.log`):** M3-42 fallaba porque la caída nueva movía una milésima a quien ya estaba en el suelo. Corregido.
  - **ART2-04 de `test_drag`:** la cadera del tendido se separa 0,55–0,61 m de su nodo; el límite es 0,5.
    - Falla también corriendo la suite sola.
    - No se va desactivando por separado la caída, `reach_distance` ni la condición del arrodillado.
    - Es la física sensible al orden ya vista en JUG-055 (el ragdoll en el momento de la RCP). En JUG-071 pasaba.
    - Queda abierto, sin tocar la prueba.
  - **Combate largo de 10 min, semilla 20261020:** `logs/jug072/soak.log` y, después del último arreglo, `logs/jug072/soak2.log`. Los dos OK: 0 errores, 0 huérfanos, 0 violaciones.
  - **BOOT:** espera el botón nuevo.
- **Evidencia:** `logs/jug072/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-072.md`:
  - la escalera es una rampa;
  - la IA todavía no razona entre plantas;
  - el despeje se para en la escalera.
- **Decisiones nuevas:** D257.
- **Próximo incremento concreto:** JUG-073: vista, fuego y contactos entre plantas, y tomar posiciones arriba.
- **Punto de reanudación y archivos relevantes:** `game/world/building.gd`, `content/maps/labs/lab_two_storey.gd`, `game/core/ground_math.gd`, `game/units/soldier.gd` (`_fall`), `tests/suites/test_two_storey.gd`.

## Avance histórico — arreglos pendientes: ST-01, FP-10 y el abatido de rodillas (JUG-071, D256), 13/11/2026

- **Hito y tarjeta activos:** M4-H dentro de F4. JUG-071 implementada. Sin verificar por el usuario: JUG-059 a JUG-071.
- **Última entrega comprobada:** la batería completa pasa entera por primera vez desde JUG-026.
  - Al bajar de un bordillo el pie de atrás ya no se hunde en él.
  - El abatido ya no se queda de rodillas.
  - ST-01 mide en la suela.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`.
- **Implementado y validado:**
  - ST-01: 0,22 m/s con giro, 0,87 sin;
  - FP-10: 0,000 m en 3 cruces (antes 0,025 m);
  - `test_soldier_visual` sola: 85/85 (antes fallaban ART2-04, ART4-02 y VIS-03);
  - `test_foot_plant` sola: 16/16.
- **Implementado sin validar:** la prueba del usuario. Sin capturas nuevas: los cambios se miden en las pruebas.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/point4/tests.log`):** 1935 comprobaciones, 0 fallos.
  - **Combate largo de 10 min (`logs/point4/soak.log`, semilla 20261020):** OK, 0 errores, 0 huérfanos.
  - Pruebas cambiadas: ST-01 (suela en vez de tobillo) y FP-10 (tres sincronías). Motivo en la tarjeta.
- **Evidencia:** `logs/point4/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-071.md`.
- **Decisiones nuevas:** D256.
- **Próximo incremento concreto:** F4-4, más habitaciones y segundo piso (orden del usuario).
- **Punto de reanudación y archivos relevantes:** `game/units/foot_plant.gd` (`sense`), `game/units/soldier_visual.gd` (`KNEELING_HIPS_HEIGHT`), `tests/suites/test_stride_twist.gd`, `tests/suites/test_foot_plant.gd`.

## Avance histórico — cara y tronco destrozados con la malla abierta (JUG-070, D255), 13/11/2026

- **Hito y tarjeta activos:** M4-H dentro de F4. JUG-070 implementada sin verificar por el usuario (también JUG-059 a JUG-069). D254: los calibres pesados serán de vehículos (más adelante).
- **Última entrega comprobada:** el mortero o la artillería que destroza la cara o el tronco ahora abre la malla. Hay un agujero de borde roto en la cara (a veces media cara) o en el pecho/vientre, con carne hundida y costillas o dientes dentro. Azul y rojo.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → campo de pruebas → «Disparo de prueba: artillería 152 mm» (o F7) cerca de un soldado. Capturas: `--resolution 960x720 --path . --script res://tools/capture_wounds.gd -- <carpeta> open [red]`.
- **Implementado y validado:** WD-10, en azul y rojo:
  - copia propia con menos triángulos y la compartida intacta;
  - agujeros por delante y dos cavidades;
  - malla rehecha en otro cuadro.
  WD 10 de 10. Capturas revisadas en `logs/jug070/cap` (azul) y `logs/jug070/red`.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug070/tests.log`):** 1934 aprobadas, 1 fallo: ST-01 (ya conocido).
  - **Combate largo de 10 min (`logs/jug070/soak.log`, semilla 20261020):** OK, 0 errores, 0 huérfanos.
  - Medidor no repetido: sin destrozos no cambia nada por cuadro.
- **Evidencia:** `logs/jug070/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-070.md`:
  - el casco no sale volando;
  - el borde muestra el revés de la ropa;
  - coste por soldado: 8–12 ms al destrozar y 11–13 ms en el cuadro siguiente.
- **Decisiones nuevas:** D254, D255.
- **Próximo incremento concreto:** arreglos pendientes (ST-01, FP-10, `soldier_visual` sola), luego F4-4 (orden del usuario).
- **Punto de reanudación y archivos relevantes:** `game/units/devastation_visual.gd`, `game/units/soldier_visual.gd` (`_on_amputated`), `tests/suites/test_wounds.gd` (WD-10), `tools/capture_wounds.gd`.

## Avance histórico — disparo de prueba con el ratón en el laboratorio (JUG-069, D253), 13/11/2026

- **Hito y tarjeta activos:** M4-H dentro de F4. JUG-069 implementada sin verificar por el usuario (también JUG-059 a JUG-068).
- **Última entrega comprobada:** en el campo de pruebas (y el laboratorio médico), el selector «Disparo de prueba» de la barra de herramientas elige fusil, 12,7 mm, 30 mm, granada del bando, mortero de 82 o 120 mm o artillería de 152 mm. Cada clic izquierdo dispara una bala (con trazadora) al soldado bajo el cursor, también al tendido, o hace estallar el proyectil en el suelo. Clic derecho o Esc termina.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → campo de pruebas → selector arriba a la derecha.
- **Implementado y validado:** WD-09 (bala de 12,7 mm por clic al que está bajo el cursor; al muerto tendido le arranca el muslo alcanzado; granada del bando y artillería elegibles). WD 9 de 9. Captura revisada: selector, trazadora y registro.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug069/tests.log`):** 1933 aprobadas, 1 fallo: ST-01 (ya conocido).
  - Combate largo y medidor no repetidos: el cambio sólo toca el laboratorio y la ayuda.
- **Evidencia:** `logs/jug069/tests.log`.
- **Limitaciones conocidas:** sólo en el campo de pruebas y el laboratorio médico (F7/F9 siguen en todos). La bala viene de 20 m detrás del punto en la dirección de la cámara. Al cuerpo tendido, la parte arrancada sale del hueso alcanzado.
- **Decisiones nuevas:** D253.
- **Próximo incremento concreto:** el de JUG-068 (armas pesadas para unidades reales, F4-4, retopología de cara/tronco).
- **Punto de reanudación y archivos relevantes:** `content/maps/labs/lab.gd` (`test_fire`, `apply_test_bullet`), `game/ui/field_tools.gd`, `tests/suites/test_wounds.gd`.

## Avance histórico — gran calibre, destrozo por artillería y heridas visibles (JUG-068, D252), 13/11/2026

- **Hito y tarjeta activos:** M4-H dentro de F4. JUG-068 (fases 4 a 6 de JUG-066) implementada sin verificar por el usuario (también JUG-059 a JUG-067).
- **Última entrega comprobada:**
  - Granadas: azul M67, rojo RGD-5 (corrección del usuario).
  - Gran calibre: la bala de 12,7 mm arranca el miembro alcanzado el 25 % y la de 30 mm el 50 %. En la pierna, pie, media pierna o desde el muslo según la altura.
  - Mortero (82 y 120 mm) y artillería (152 mm): cerca, varios miembros a la vez (también desde el muslo o el hombro), cara y tronco destrozados.
  - Sangre en el cuerpo en cada impacto, quemadura de la onda, gotas, salpicadura y charco en el suelo, muñón ensangrentado.
  - Se puede apagar (F8).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`, cualquier laboratorio:
  - F6: granada del bando;
  - F7: proyectil (Mayús+F7 cambia entre 82 mm, 120 mm y 152 mm);
  - F8: contenido gráfico;
  - F9: ametralladora de 12,7 mm, cañón de 30 mm o fusil para los seleccionados.
  - Capturas: `--resolution 960x720 --path . --script res://tools/capture_wounds.gd -- <carpeta> [hits|pool|artillery|devastation|mg]`.
- **Implementado y validado:** WD-01 a WD-08 (`tests/suites/test_wounds.gd`, 8 de 8) y BS 14 de 14. Capturas revisadas en `logs/jug068/cap`.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug068/tests.log`):** 1931 aprobadas, 2 fallos: ST-01 y FP-10 (ya conocidos).
  - **Combate largo de 10 min (`logs/jug068/soak.log`, semilla 20261020):** OK, 0 errores, 0 huérfanos.
  - **Medidor de 100 soldados (semilla 20261026):** 19,21, 21,02 y 19,76 ms con heridas (`bench.log`, `bench2.log`, `bench3.log`); 19,75 ms con el contenido gráfico apagado (`bench_off.log`). Las heridas no cuestan nada medible. Respecto de JUG-067 (18,30) hay variación del equipo en esta sesión.
  - **Pruebas cambiadas:** BS-01 (granadas cambiadas de bando). Suite nueva `test_wounds.gd`.
- **Evidencia:** `logs/jug068/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-068.md`:
  - cara y tronco destrozados son manchas (la malla no se abre) y el casco no sale volando;
  - ninguna unidad lleva todavía armas pesadas ni morteros;
  - el de vida infinita queda de pie sin piernas.
- **Decisiones nuevas:** D252.
- **Próximo incremento concreto:** dar armas pesadas o apoyo de mortero/artillería a unidades reales, o F4-4 (más habitaciones y segunda planta). Abrir la malla del torso y la cara necesita retopología (artista técnico 3D).
- **Punto de reanudación y archivos relevantes:**
  - `game/combat/limb_loss.gd`, `game/combat/explosion_service.gd`, `game/combat/fire_control.gd` (`fire_shot`);
  - `game/units/wound_visual.gd`, `game/units/gore_settings.gd`, `game/units/amputation_visual.gd` (`ZONES`), `game/units/soldier_visual.gd` (`_on_amputated`, capas);
  - `content/maps/labs/lab.gd` (F7–F9), `content/definitions/weapons/`.

## Avance histórico — caída por explosión realista: cuerpo a tierra y fusil tumbado (JUG-067, D251), 13/11/2026

- **Hito y tarjeta activos:** M4-H dentro de F4. JUG-067 implementada sin verificar por el usuario (también JUG-059 a JUG-066).
- **Última entrega comprobada:**
  - El derribado cae con ragdoll y queda quieto 2 s desde la onda (la caída y 1 s conmocionado).
  - Después se reincorpora cuerpo a tierra donde quedó el cuerpo, sin deslizarse: boca arriba se da la vuelta (`knock_roll`); boca abajo se acomoda (`prone_empty`).
  - Se queda tumbado: sólo se levanta con una orden de moverse, con la transición normal.
  - El fusil siempre cae a su lado. Lo recoge tumbado si no está suprimido, o primero si le ordenan moverse. La mano del lado del fusil va a él y lo trae de plano, sin que vuele por el aire.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`, cualquier laboratorio, F6 bajo el cursor a 3–6 m de un soldado. Capturas: `--resolution 960x720 --path . --script res://tools/capture_knockdown.gd -- <carpeta> [back|front] [top]`.
- **Implementado y validado:** BS-01 a BS-14 (`tests/suites/test_blast_shock.gd`, 14 de 14). Capturas revisadas de lado y desde arriba (`logs/jug067/cap`, `logs/jug067/top`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug067/tests2.log`):** 1924 aprobadas, 1 fallo: ST-01 (ya fallaba). La primera pasada (`tests.log`) sacó un fallo real en ART4-08: el herido que va a por el fusil de pie lo tomaba a 3 m. Corregido.
  - **Combate largo de 10 min (`logs/jug067/soak.log`, semilla 20261020):** OK, 0 errores, 0 huérfanos.
  - **Medidor de 100 soldados (`logs/jug067/bench.log`, semilla 20261026):** mediana 18,30 ms (JUG-066: 18,20).
  - **Pruebas cambiadas:** BS-07 reescrita (ya no se levanta solo). BS-12, BS-13 y BS-14 nuevas. Detalle en la tarjeta.
  - **Suite `soldier_visual` corrida sola:** ART2-04, ART4-02 y VIS-03 fallan (el ragdoll del herido queda de rodillas, cadera a 0,56 m). En la batería completa pasan (0,13 m). Causa no encontrada.
- **Evidencia:** `logs/jug067/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-067.md`:
  - el cañón puede rozar el hombro izquierdo al traer el fusil desde ese lado;
  - la vuelta es siempre sobre el costado izquierdo;
  - el plazo en el suelo es fijo.
- **Decisiones nuevas:** D251.
- **Próximo incremento concreto:** JUG-066 fase 4 (sangre y heridas visibles) o F4-4 (más habitaciones y segunda planta).
- **Punto de reanudación y archivos relevantes:**
  - `game/units/concussion.gd`;
  - `game/units/soldier.gd` (`knock_down`, `_knock_to_prone`), `game/units/posture.gd` (`knocked_prone`);
  - `game/units/soldier_visual.gd` (`knockdown_rest`, `play_knock_rise`, `_update_knock_ground`, `_update_pickup_arm`), `game/units/weapon_prop.gd` (`grab`, `_grab_blend`);
  - `tools/retarget_mocap.py` (`prone_empty`, `knock_roll`, `prone_pickup`).

## Avance histórico — derribo, aturdimiento y amputación por granadas (JUG-066, D250), 13/11/2026

- **Hito y tarjeta activos:** M4-H dentro de F4. JUG-066 (fases 1 a 3) implementada sin verificar por el usuario; también falta su prueba de JUG-059 a JUG-065.
- **Última entrega comprobada:**
  - Azul con RGD-5 y rojo con M67: matan a ≤3 m y la metralla hiere hasta 10 m.
  - De 3 a 6 m la onda derriba: empuja de 0,5 a 1 m sin atravesar paredes, cae (ragdoll), suelta el fusil el 70 %, se levanta, lo recoge y queda aturdido 4–8 s (apunta peor, anda a la mitad y se balancea). De 6 a 10 m sólo aturde. Detrás de algo o tumbado, menos.
  - Dentro de 3 m puede perder pie, media pierna, mano o antebrazo (el miembro más cercano): el trozo desaparece del cuerpo, queda un muñón y el trozo sale volando con física (`logs/jug066/cap`).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorios con entrada agresiva (granadas del azul) o F6 (la granada del bando controlado bajo el cursor; el registro dice derribados, aturdidos y amputaciones). Capturas: `--resolution 960x720 --path . --script res://tools/capture_amputation.gd -- <carpeta> [zona]`.
- **Implementado y validado:** BS-01 a BS-11 (`tests/suites/test_blast_shock.gd`, 12 de 12); capturas revisadas de media pierna, pie, mano y antebrazo.
- **Implementado sin validar:** la prueba del usuario; que «M60» y el segundo «azul» signifiquen M67 y rojo.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug066_suite3.log`):** 1922 comprobaciones, 2 fallos: ST-01 (fallaba antes) y FP-10 (intermitente, ya conocido). La pasada anterior (`jug066_suite2.log`) sacó un error real en `AmputationVisual` (lista de trozos con trozos ya liberados), corregido; las suites afectadas pasan juntas (`jug066_test_b.log`).
  - **Combate largo de 10 min (`logs/jug066_soak.log`, semilla 20261020):** OK, 0 errores, 0 huérfanos (ese escenario no usa granadas).
  - **Medidor de 100 soldados (`logs/jug066_bench.log`, semilla 20261026):** mediana 18,20 ms (JUG-065: 17,57 y 18,35).
  - **Pruebas cambiadas:** ninguna existente; suite nueva.
- **Evidencia:** `logs/jug066*`, `logs/jug066/cap`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-066.md`: sin sangre ni manchas, tapa de muñón simple, sin animación propia de derribo, el de vida infinita anda sin el miembro, sin amplificación en interiores.
- **Decisiones nuevas:** D250.
- **Próximo incremento concreto:** JUG-066 fase 4 (sangre y heridas visibles) o F4-4 (más habitaciones y segunda planta).
- **Punto de reanudación y archivos relevantes:**
  - `game/units/concussion.gd`, `game/units/amputation_visual.gd`;
  - `game/combat/explosion_service.gd` (`_resolve_shock`, `amputation_for`), `game/combat/health_component.gd` (`amputate`), `game/combat/grenade_service.gd` (`definitions`);
  - `game/units/soldier.gd` (`knock_down`), `game/units/soldier_visual.gd` (`play_knockdown`, `_on_amputated`), `game/units/soldier_ragdoll.gd` (`remove_bodies`).

## Avance histórico — saltar obstáculos bajos (JUG-065, D249), 13/11/2026

- **Hito y tarjeta activos:** F4. JUG-065 implementada sin verificar por el usuario; también falta su prueba de JUG-059 a JUG-064.
- **Última entrega comprobada:**
  - Los soldados saltan sacos terreros, muros bajos, troncos y vallas (de 0,4 a 1,2 m de alto y hasta 1 m de fondo), como en el boceto: la mano izquierda apoyada arriba, la cadera rozando y las piernas encogidas de lado.
  - Saltan sólo cuando ahorran camino. Las paredes altas y los bloques gruesos los rodean.
  - El salto siempre termina: sin disparar ni asomarse; si los abaten a mitad, caen del otro lado.
  - Animación pulida según las fotos del usuario: piernas juntas y estiradas al costado sobre el borde, torso erguido, cabeza al frente (`logs/jug065/cap2`).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Saltar obstáculos (JUG-065)».
  - Para probarlo: seleccionar soldados y hacer clic al otro lado de un obstáculo.
  - También se salta en el campo y en el laboratorio de posturas.
- **Implementado y validado:** VT-01 a VT-08 (`tests/suites/test_vault.gd`, 9 de 9); capturas revisadas (`logs/jug065/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug065/suite.log`; tras pulir la animación, `suite2.log`):** 1911 comprobaciones, 1 fallo: ST-01, que ya fallaba.
  - **Combate largo tras pulir la animación (`soak2.log`):** OK, 0 errores, 0 huérfanos.
  - **Pruebas cambiadas:** `test_boot` (botón nuevo), el combate largo (el abatido que termina el salto) y el mensaje de CP-03. Detalle en la tarjeta.
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 38 saltos, 0 errores, 0 huérfanos.
  - **Medidor de 100 soldados (`bench.log`, `bench2.log`, semilla 20261026):** 17,57 y 18,35 ms (JUG-064: 16,39). El coste por componente es igual; la diferencia no está explicada.
- **Evidencia:** `logs/jug065/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-065.md`.
  - No se salta por ventanas.
  - Los enlaces no se quitan si se destruye el obstáculo.
  - Clip único para todas las alturas.
  - Los planificadores miden rutas sin saltar.
- **Decisiones nuevas:** D249.
- **Próximo incremento concreto:** F4-4: más habitaciones y segunda planta con escaleras.
  - Anotada por el usuario, sin fecha: JUG-066, desmembramiento y derribo por explosiones.
- **Punto de reanudación y archivos relevantes:**
  - `game/world/vault_volume.gd`, `game/world/vault_link.gd`;
  - `game/units/locomotion.gd` (`_set_agent_target`, `_try_vault`, `_step_vault`), `game/units/soldier_visual.gd` (`_update_vault`);
  - `tools/retarget_mocap.py` (`vault_clip`), `tests/suites/test_vault.gd`.

## Avance histórico — suprimir por la ventana asomándose por el canto (JUG-064, D248), 13/11/2026

- **Hito y tarjeta activos:** F4. JUG-064 implementada sin verificar; también falta la prueba del usuario de JUG-059 a JUG-063.
- **Última entrega comprobada:**
  - Con «Apoyo: supresión», el apoyo ya no se planta delante de la ventana: cada uno se pega a la pared junto al canto de su lado.
  - Se inclinan hacia la ventana (solo asoman cabeza, hombro y fusil) y suprimen en diagonal el fondo de la habitación.
  - Al recargar se enderezan tras la pared. Al entrar el equipo dejan de disparar y se quedan donde están.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de la casa.
  - Para probarlo: seis azules con «Apoyo: supresión» (dos apoyan) y clic en la casa → «Entrada táctica».
  - Capturas: `tools/capture_window_suppress.gd -- <carpeta>`.
- **Implementado y validado:** WS-01 y WS-02 (`tests/suites/test_window_suppress.gd`, 3 de 3); capturas revisadas (`logs/jug064/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug064/suite.log`):** 1903 comprobaciones, 2 fallos, los dos de antes (ST-01; FP-10, intermitente). No se cambió ninguna prueba existente.
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos.
  - **Medidor de 100 soldados (`bench.log`, semilla 20261026):** mediana de 16,39 ms (JUG-063: 16,28).
- **Evidencia:** `logs/jug064/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-064.md`.
  - Se asoman siempre de pie y sin ráfagas cortas.
  - El apoyo no suprime por puertas.
- **Decisiones nuevas:** D248.
- **Próximo incremento concreto:** F4-4: más habitaciones y segunda planta con escaleras.
- **Punto de reanudación y archivos relevantes:** `game/ai/entry_support.gd` (`_tick_peek`, `peek_spot`, `peek_aim`), `tests/suites/test_window_suppress.gd`.

## Avance histórico — hacia dónde miran en una entrada y quien no cabe en la fila (JUG-063, D247), 13/11/2026

- **Hito y tarjeta activos:** F4. JUG-063 implementada sin verificar; también falta la prueba del usuario de JUG-059 a JUG-062.
- **Última entrega comprobada:**
  - Quietos junto a una pared, ya no la miran: la fila mira a la puerta, el apoyo a su ventana y el que va a lanzar, al marco.
  - Con la granada dentro nadie se da la vuelta: siguen mirando a la puerta, con el fusil abajo, y la explosión no alcanza a nadie.
  - Si el del apoyo ocupa un sitio de la fila, la fila acaba ahí y quien no cabe se pone a un costado, apartado de la pared y fuera del embudo del hueco, apuntando a la puerta. Ya no da vueltas.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de la casa.
  - Para probarlo: seis azules, «Apoyo: granadas» y clic en la casa → «Entrada táctica»; o cuatro con «Entrada agresiva».
  - Sonda: `tools/probe_stack_flank.gd`. Capturas: `tools/capture_stack_flank.gd -- <carpeta> [tactical|aggressive]`.
- **Implementado y validado:** SF-01 a SF-03 (`tests/suites/test_stack_flank.gd`, 4 de 4); capturas revisadas (`logs/jug063/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug063/suite.log`):** 1901 comprobaciones, 2 fallos, los dos de antes (ST-01; FP-10, intermitente). No se cambió ninguna prueba existente.
  - **La prueba nueva distingue:** con la conducta vieja repuesta un momento, SF-02 y SF-03 fallan (`logs/jug063_sf_old.log`).
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos.
  - **Medidor de 100 soldados (`bench.log`, semilla 20261026):** mediana de 16,28 ms (JUG-062: 16,26).
- **Evidencia:** `logs/jug063/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-063.md`.
  - El sitio del costado sale de reglas fijas, sin evaluar su cobertura.
  - Con la granada dentro, el fusil tarda un momento en bajar.
- **Decisiones nuevas:** D247.
- **Próximo incremento concreto:** F4-4: más habitaciones y segunda planta con escaleras.
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd` (`_begin_stack`, `_flank_spots`, `_assign_stack`, `_step_grenade`), `game/ai/entry_support.gd` (`_face_window`), `tests/suites/test_stack_flank.gd`.

## Avance histórico — lanzar granadas por el canto, sin asomarse (JUG-062, D246), 13/11/2026

- **Hito y tarjeta activos:** F4. JUG-062 implementada sin verificar; también falta la prueba del usuario de JUG-059, JUG-060 y JUG-061.
- **Última entrega comprobada:**
  - Quien lanza una granada (entrada agresiva por una puerta o apoyo por una ventana) espera pegado a la pared junto al marco, no delante del hueco.
  - Saca solo el brazo izquierdo por el canto: 0,25 s, la suelta y lo recoge en 0,25 s.
  - La mano va más baja si está agachado; en una ventana, siempre por encima del alféizar.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de la casa.
  - Para probarlo: clic en la casa → «Entrada agresiva»; o cinco o seis azules con «Apoyo: granadas» y «Entrada táctica».
  - Capturas: `tools/capture_corner_throw.gd -- <carpeta> [door|window]`.
- **Implementado y validado:** CT-01 a CT-03 (`tests/suites/test_corner_throw.gd`, 4 de 4); capturas revisadas (`logs/jug062/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug062/suite.log`):** 1898 comprobaciones, 2 fallos, los dos de antes (ST-01; FP-10, intermitente). No se cambió ninguna prueba existente.
  - **Tras el último arreglo** (recoger el brazo si cae a media acción), se repitieron `test_corner_throw` 4/4, `test_entry_support` 5/5, `test_building` 38/38 y `test_clearing` 22/22 (`logs/jug062/re_*.log`).
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos.
  - **Medidor de 100 soldados (`bench.log`, semilla 20261026):** mediana de 16,26 ms (JUG-061: 14,92; JUG-059: 16,12). El medidor no entra en casas: es variación de la máquina.
- **Evidencia:** `logs/jug062/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-062.md`.
  - La mano del modelo se queda unos 20 cm antes del canto; la granada sale del canto.
  - El navmesh no deja pegarse del todo a la pared: desde la diagonal opuesta se ve el borde del hombro.
  - La IA no se agacha para lanzar.
- **Decisiones nuevas:** D246.
- **Próximo incremento concreto:** F4-4: más habitaciones y segunda planta con escaleras.
- **Punto de reanudación y archivos relevantes:** `game/ai/corner_throw.gd`, `game/ai/room_clearing.gd` (`GrenadeStage.REACH`), `game/ai/entry_support.gd` (`Stage.REACH`), `game/units/soldier_visual.gd` (`_update_throw_arm`), `tests/suites/test_corner_throw.gd`.

## Avance histórico — equipo de entrada y apoyo exterior (JUG-061, D245), 13/11/2026

- **Hito y tarjeta activos:** F4. JUG-061 implementada sin verificar; también falta la prueba del usuario de JUG-059 y JUG-060.
- **Última entrega comprobada:**
  - En una entrada a una casa entran los que caben (de 2 a 4, según la habitación más grande) y el resto apoya desde fuera.
  - El apoyo va a la ventana de la habitación que se va a despejar y, según el botón «Apoyo» del escuadrón, dispara por ella, lanza una granada o lanza humo antes de que entren.
  - Sin granadas de esa clase, supresión.
  - Al acabar la casa, el apoyo entra con los demás.
  - El humo llena la habitación y tapa la vista a más de 3 m.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de la casa.
  - Para probarlo: cinco o seis azules, elegir «Apoyo» en el panel del escuadrón y clic en la casa → «Entrada táctica» (o agresiva).
  - Sonda: `tools/probe_entry_split.gd -- <n> [tactical|aggressive] [frag|smoke|suppress] [red|redv]`. Capturas: `tools/capture_entry_support.gd -- <carpeta> [modo]`.
- **Implementado y validado:** ES-01 a ES-04 (`tests/suites/test_entry_support.gd`, 5 de 5); capturas revisadas (`logs/jug061/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug061/suite.log`):** 1895 comprobaciones, 2 fallos, los dos de antes (ST-01; FP-10, intermitente). No se cambió ninguna prueba existente.
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos.
  - **Medidor de 100 soldados (`bench.log`, semilla 20261026):** mediana de 14,92 ms.
- **Evidencia:** `logs/jug061/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-061.md`.
  - El apoyo solo actúa por ventanas.
  - El enemigo no reacciona a la granada.
  - El humo es una caja provisional.
  - No hay animación de lanzar.
- **Decisiones nuevas:** D245.
- **Próximo incremento concreto:** F4-4: más habitaciones y segunda planta con escaleras.
- **Punto de reanudación y archivos relevantes:** `game/ai/entry_support.gd`, `game/ai/room_clearing.gd` (`supporters`), `game/combat/smoke_service.gd`, `game/ui/squad_panel.gd`, `tests/suites/test_entry_support.gd`.

## Avance histórico — tomar posiciones en una habitación sin puestos fijos (JUG-060, D244), 13/11/2026

- **Hito y tarjeta activos:** F4. JUG-060 implementada sin verificar: falta la prueba del usuario. Sustituye los puestos fijos de JUG-039 y JUG-059.
- **Última entrega comprobada:**
  - Ctrl + clic derecho dentro de una habitación ya no reparte puestos fijos: vale cualquier cobertura de la habitación (marcos, alféizares, muebles, esquinas).
  - La IA elige según las amenazas que recuerda el escuadrón o, sin ellas, según por dónde llegaría el enemigo (fuera de cada abertura al exterior).
  - Reparte la vigilancia: no se van todos a la misma ventana. No quedan dos encima uno de otro.
  - Después, la cobertura autónoma decide dentro de la misma habitación: no sale por la puerta.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de la casa.
  - Para probarlo: azules dentro de la habitación este (tecla 1 y clic), seleccionarlos y Ctrl + clic derecho dentro; un rojo fuera (2), al sur o al este, y repetir para ver que cambian de sitio.
  - Sonda: `tools/probe_room_defense.gd -- <n> [none|south|east|north]`. Capturas: `tools/capture_windows.gd -- <carpeta>`.
- **Implementado y validado:** RD-01 a RD-03 (`tests/suites/test_room_defense.gd`, 5 de 5); capturas revisadas (`logs/jug060/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suites de la casa:** pasan. Se quitaron WIN-03 y WIN-05 a WIN-07 (pedían puestos concretos; lo que medían está en RD) y OP-04 pide ahora que el tercero tenga sitio. Explicado en la tarjeta y en el código.
  - **Suite completa (`logs/jug060/suite.log`):** 1891 comprobaciones, 1 fallo: ST-01, de antes.
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos.
  - **Medidor de 100 soldados (`bench.log`, semilla 20261026):** mediana de 13,53 ms (JUG-059: 16,12).
- **Evidencia:** `logs/jug060/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-060.md`.
  - En RD-03 se asomaron inclinados solo de rodillas.
  - La cobertura autónoma no reparte sectores cuando aparece el enemigo.
  - Las puertas interiores y las cerradas no se vigilan.
  - En habitaciones grandes habrá que limitar el coste.
- **Decisiones nuevas:** D244.
- **Próximo incremento concreto:** F4-4: más habitaciones y segunda planta con escaleras.
- **Punto de reanudación y archivos relevantes:** `game/ai/squad_controller.gd` (`plan_room`, `RoomScoring`), `game/ai/cover_evaluator.gd` (`places`), `game/ai/autonomous_cover.gd` (`_room_of`), `tests/suites/test_room_defense.gd`.

## Avance histórico — ventanas para disparar y cobertura interior (JUG-059, D243, F4-3), 12/11/2026

- **Hito y tarjeta activos:** F4. JUG-059 implementada sin verificar: falta la prueba del usuario. El usuario dio por hechas las pruebas de JUG-044 a JUG-058 (12/11/2026); si quiere cambiar algo, lo dirá.
- **Última entrega comprobada:**
  - La habitación este de la casa tiene dos ventanas, al sur y al este. El alféizar llega a 0,9 m.
  - Por las ventanas se ve y se dispara en los dos sentidos, pero no se pasa.
  - **Tres puestos por ventana**, con Ctrl + clic derecho:
    - uno a cada lado del marco, como en una puerta: se asoma inclinado de rodillas o de pie y dispara inclinado (corrección del usuario a la primera versión);
    - otro detrás del alféizar.
  - Dentro hay una mesa (cobertura baja) y un armario (alta).
  - Las ventanas cuentan para los turnos (D242) y para no verse al agruparse dentro.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de la casa.
  - Para probarlo: añadir de dos a cinco azules dentro de la habitación este (tecla 1 y clic), seleccionarlos y hacer Ctrl + clic derecho dentro de ella. Después, un rojo fuera (2).
  - Capturas: `tools/capture_windows.gd -- <carpeta>`.
  - Sonda: `tools/probe_window_jambs.gd -- <n>`.
- **Implementado y validado:** WIN-01 a WIN-07 (`tests/suites/test_windows.gd`, 8 de 8); capturas revisadas (`logs/jug059/cap2`, también `ventanas_jamba.png`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suites de la casa:** pasan.
    - La mesa probó tres sitios hasta pasar BE-04 y WIN-05; ver la tarjeta.
    - Se cambiaron GRN-01 (la granada se lanzaba donde ahora está la ventana) y WIN-03 (con las jambas, el reparto elige entre tres puestos por ventana). Explicado en la tarjeta y en el código.
  - **Suite completa (`logs/jug059/suite2.log`):** 1891 comprobaciones, 2 fallos, los dos de antes:
    - ST-01;
    - FP-10, que es intermitente.
  - **Combate largo de 10 min (`soak2.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos.
  - **Medidor de 100 soldados (`bench2.log`, semilla 20261026):** mediana de 16,12 ms (JUG-058: 16,50).
- **Evidencia:** `logs/jug059/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-059.md`.
  - El puesto de una jamba de ventana puede verse un poco en oblicuo desde fuera.
  - En la esquina sureste solo cabe una de las dos jambas que se juntan.
  - El puesto del alféizar queda pegado a él.
  - El despeje no tiene en cuenta las ventanas.
  - Saltar una ventana es F3-5.
- **Decisiones nuevas:** D243.
- **Próximo incremento concreto:** F4-4: más habitaciones y segunda planta con escaleras. Antes, si el usuario quiere, la animación propia de la curación del brazo.
- **Punto de reanudación y archivos relevantes:** `game/world/building.gd` (`add_window`, `WindowHole`), `content/maps/labs/lab_house.gd` (`_wall_with_holes`), `game/ai/squad_controller.gd` (`_add_jamb_post`, `_window_post`), `tests/suites/test_windows.gd`.

## Avance histórico — turnos por abertura y vigilancia continua (JUG-058, D242, P-5), 06/11/2026

- **Hito y tarjeta activos:** F4. JUG-058 implementada sin verificar: falta la prueba del usuario. JUG-044 a JUG-057 siguen sin su prueba.
- **Última entrega comprobada:**
  - En los puestos de los dos lados de una puerta o ventana, se asoma uno solo a la vez por ella, haya o no supresión.
  - El hueco no queda más de 6 s sin nadie asomado: a los 3 s sin ojos se asoma uno, aunque no le toque por su ciclo.
  - Nadie cruza al otro lado del hueco, tampoco bajo fuego.
  - En el campo no cambia nada: los turnos siguen solo con supresión (D095).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de la casa → entrar con dos, y Ctrl + clic derecho dentro de la habitación oeste.
  - Sonda: `tools/probe_opening_watch.gd`.
- **Implementado y validado:** OT-01 a OT-03 (`tests/suites/test_opening_turns.gd`, 6 de 6). Con la regla de turnos quitada a mano, OT-02 y OT-03 fallan (164 y 113 cuadros con los dos asomados), así que la prueba detecta el fallo.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug058/suite.log`):** 1884 comprobaciones, 1 fallo: ST-01, que ya fallaba antes. `test_openings` (OP-00 a OP-04) pasa.
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos.
  - **Medidor de 100 soldados (`bench.log`, semilla 20261026):** mediana de 16,50 ms (JUG-055: 16,37). PeekController cuesta 0,03 ms por paso.
- **Evidencia:** `logs/jug058/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-058.md`. La más importante: suprimido y solo en el hueco, el enfriamiento de 3 a 6 s entre asomos puede dejar el hueco más de 6 s sin ojos.
- **Decisiones nuevas:** D242.
- **Próximo incremento concreto:** F4-3 (ventanas). Después, la animación propia de la curación del brazo (pedida para más adelante).
- **Punto de reanudación y archivos relevantes:** `game/ai/peek_controller.gd` (`opening_of`, `watch_due`, `_opening_taken`), `game/ai/posture_controller.gd` (`_decide`), `tests/suites/test_opening_turns.gd`.

## Avance histórico — un compañero cura al herido en pie: el brazo y la pierna vendada (JUG-055, D239), 06/11/2026

- **Hito y tarjeta activos:** F4. JUG-055 implementada sin verificar: falta la prueba del usuario. JUG-044 a JUG-057 siguen sin su prueba.
- **Última entrega comprobada:**
  - El herido en pie con un brazo sin vendar, o con la pierna ya vendada por él mismo, lo cura un compañero (`BuddyAid`). Puede ir solo (el libre más cercano, primero de su escuadrón, con la regla de cobertura o calma del vendaje propio) o por orden del jugador (clic derecho sobre el herido).
  - Se arrodilla a su lado y en 6 s le deja las heridas curadas: el brazo deja de penalizar y la pierna deja de frenar. Si solo eran heridas de los miembros, vuelve a operativo.
  - La venda aparece en el antebrazo vuelta a vuelta y queda.
  - Laboratorio: «+ Brazo (0)».
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de heridos → 0 y clic en el suelo (va solo un compañero), o seleccionar a otro y clic derecho sobre el herido.
  - Capturas: `tools/capture_buddy_aid.gd -- <carpeta>`.
- **Implementado y validado:** BUD-01 a BUD-11 (`tests/suites/test_buddy_aid.gd`, 25 de 25); capturas revisadas (`logs/jug055/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Primera suite completa (`logs/jug055/suite.log`):** 1879 comprobaciones, 4 fallos:
    - M3-39 «un clic sobre el muro alto…»: el botón nuevo ensanchaba el panel de herramientas. Lo moví a la segunda fila y la prueba no se tocó; `test_lab_field` pasa 32 de 32.
    - BUD-11: la prueba se había añadido mientras corría la suite, con el código anterior. Sola pasa.
    - ST-01 y FP-10, que ya fallaban antes.
  - **Suite completa final (`logs/jug055/suite2.log`):** 1879 comprobaciones, 2 fallos:
    - ST-01, que ya fallaba antes;
    - DMG-01, el ragdoll hacia donde iba la bala: 0,20 m y la prueba pide más de 0,20. Sola, `test_health_states` pasa 2 de 2 (0,22 m) y en las suites anteriores también daba 0,22. Queda como intermitente al límite y no se cambió la prueba.
    - FP-10 pasó esta vez.
  - **Combate largo de 10 min (`soak.log`, semilla 20261020):** OK, 0 errores y 0 huérfanos. 6 curaciones empezadas y 6 interrumpidas: 4 por órdenes aleatorias de la prueba y 2 porque el herido quedó expuesto con enemigos a la vista.
  - **Medidor de 100 soldados (`bench.log`, semilla 20261026):** mediana de 16,37 ms (JUG-056: 13,63; JUG-054: 16,33). Lo atribuyo a la variación de la máquina, sin confirmarlo.
- **Evidencia:** `logs/jug055/`.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-055.md`.
  - **Animación provisional:** quien cura usa el clip `treat`, con las manos bajas; el herido solo se agacha y sigue con el fusil en las manos.
  - La manga tapa parte de la venda del antebrazo con el codo doblado.
  - No sube la salud ni gasta botiquín.
- **Decisiones nuevas:** D239.
- **Próximo incremento concreto:** animación propia de la curación del brazo, si el usuario la quiere. Después, P-5 y F4-3.
- **Punto de reanudación y archivos relevantes:** `game/ai/buddy_aid.gd`, `game/combat/health_component.gd` (`needs_aid`, `dress_wounds`), `game/units/bandage_visual.gd` (`LIMBS`), `game/core/command_dispatcher.gd` (`_apply_buddy_aid`), `tests/suites/test_buddy_aid.gd`.

## Avance histórico — vendaje propio: rodilla algo más baja y mirada en la rodilla (JUG-057, D241), 06/11/2026

- **Hito y tarjeta activos:** F4. JUG-057 implementada sin verificar: falta la prueba del usuario. Sigue JUG-055 (D239). JUG-044 a JUG-056 siguen sin su prueba.
- **Última entrega comprobada:** mientras se venda, la rodilla herida baja un poco (sube 20°, antes 30°) y la cara mira la rodilla en vez de hacia donde apuntaba. Al tenderse y ponerse de costado, la cabeza gira poco a poco.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt; Blender 5.2.2 (clips).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de heridos → 8 o 9 y clic en el suelo.
- **Implementado y validado:**
  - clips rehechos en azul y rojo; la mirada se aparta 2,7° (azul) y 5,2° (rojo) de la rodilla;
  - capturas revisadas (`logs/jug057/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **`test_self_aid`:** 25 de 25.
  - **`test_lab_medical`:** 15 de 15.
  - **Suite completa (`logs/jug057/suite.log`):** 1855 comprobaciones, 2 fallos, los mismos que antes (ST-01 y FP-10, del deslizamiento de los pies). ART2-04 pasó.
  - **Modelos:** `check_character_exports.py assets/characters/backup_jug057_2026-11-06 --replaced` con los seis clips del vendaje: las mallas y los otros 81 clips quedan idénticos.
- **Evidencia:** `logs/jug056/apply057.log`, `logs/jug056/preview057.log` y `logs/jug057/`. Respaldo de los modelos en `assets/characters/backup_jug057_2026-11-06/`.
- **Limitaciones conocidas:** las de JUG-056. Además, la cabeza mira un punto fijo: no sigue a las manos durante la venda.
  - Mejoró el alcance de las manos: les falta como mucho 3,4 cm en el azul (antes 3,6) y 4,1 cm en el rojo (antes 7,5).
- **Decisiones nuevas:** D241.
- **Próximo incremento concreto:** JUG-055.
- **Punto de reanudación y archivos relevantes:** `tools/retarget_mocap.py` (`_look_at_knee`, `BANDAGE_KNEE_UP`) y `docs/tareas/JUG-057.md`.

## Avance histórico — vendaje propio pulido: de costado, brazos que vendan, venda visible y tenderse sin saltos (JUG-056, D240), 06/11/2026

- **Hito y tarjeta activos:** F4. JUG-056 implementada sin verificar: falta la prueba del usuario. Sigue JUG-055 (D239: un compañero venda el brazo y termina la pierna). JUG-044 a JUG-054 siguen sin su prueba.
- **Última entrega comprobada:**
  - **Pose:** de costado y un poco hacia la espalda (105°), la rodilla herida arriba junto al pecho; el fusil, junto a la cabeza.
  - **Brazos:** la venda dura 8 s, con 6 vueltas reales alrededor de la pantorrilla (una mano por arriba, la otra por debajo, la libre sujeta) y un remate.
  - **Venda visible:** el rollo en la mano, la tira y las vueltas de una en una. Al terminar queda en la pierna (también de pie) hasta que lo traten.
  - **Sin saltos:** de pie, se arrodilla, apoya la mano y, llegando al suelo, gira de costado (`stand_to_bandage_*`); ya tendido, `prone_to_bandage_*`. Fase lógica nueva «ponerse de costado» (1,2 s).
  - **Herramientas:** los botones de pierna pasan a llamarse «+ Pierna D» (8) y «+ Pierna I» (9) y van en la fila de los heridos. La fila aparte alargaba el panel hasta donde RUN-01 hace clic: con ella, RUN-01 y RUN-02 fallaban.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt; Blender 5.2.2 (clips).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de heridos → 8 o 9 y clic en el suelo.
  - Capturas: `tools/capture_self_bandage.gd -- <carpeta>`.
  - Vista previa de los clips: `blender --background --factory-startup --python tools/retarget_mocap.py -- --preview-bandage`.
- **Implementado y validado:** BND-08 a BND-10 nuevas (25 de 25 en `test_self_aid`); capturas revisadas de azul y rojo, de pie y tendido (`logs/jug056/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - **Suite completa (`logs/jug056/suite2.log`):** 1855 comprobaciones, 2 fallos, ST-01 y FP-10, que ya fallaban antes. ART2-04 pasó esta vez.
    - La primera pasada (`suite.log`) tuvo además RUN-01 y RUN-02. La causa era el panel más alto: confirmado con el punto del clic (y = 160) contra el panel (hasta y = 169). Se corrigió el panel; la prueba no se tocó.
  - **Combate largo de 10 min (`soak.log`):** OK; 0 errores y 0 huérfanos. 16 vendajes empezados, 1 terminado y 15 interrumpidos (órdenes aleatorias o abatidos).
  - **Medidor de 100 soldados (`bench.log`):** mediana de 13,63 ms (JUG-054: 16,33 ms; variación de la máquina, no una mejora).
  - **Modelos:** `check_character_exports.py … --replaced prone_bandage_right,prone_bandage_left` (`check_exports.log`): mallas y los otros 81 clips idénticos; 4 clips añadidos.
- **Evidencia:** `logs/jug056/`; respaldo de modelos en `assets/characters/backup_jug056_2026-11-06/`; semillas: combate largo 20261020 y medidor 20261026.
- **Limitaciones conocidas:** ver `docs/tareas/JUG-056.md`:
  - la venda son anillos ajustados, no una espiral de tela;
  - en el rojo, la venda se parece a sus cintas blancas de bando;
  - a las manos les faltan hasta 3,6 cm (azul) o 7,5 cm (rojo) para llegar a su punto, y los dedos no se cierran;
  - al terminar no hay animación de recoger el fusil.
- **Decisiones nuevas:** D240 (D239 sigue reservada para JUG-055).
- **Próximo incremento concreto:** JUG-055.
- **Punto de reanudación y archivos relevantes:** `tools/retarget_mocap.py` (sección JUG-054/056), `game/units/bandage_visual.gd`, `game/units/soldier_visual.gd` (`_update_bandage`), `game/ai/self_aid.gd`, `tests/suites/test_self_aid.gd`.

## Avance histórico — el herido en una pierna se venda solo (JUG-054, D238), 06/11/2026

- **Hito y tarjeta activos:** F4. JUG-054 implementada sin verificar: falta la prueba del usuario. Sigue JUG-055 (D239: un compañero venda el brazo y termina la pierna). JUG-044 a JUG-053 siguen sin su prueba.
- **Última entrega comprobada:**
  - Con una pierna herida, el soldado se tiende, rueda de costado sobre la pierna sana, sube la rodilla herida y se pasa la venda alrededor de la pantorrilla. Funciona con las dos piernas (clips `prone_bandage_right` y su espejo `prone_bandage_left`).
  - Ya tendido, la venda tarda 8 s. Después anda algo lento (paso de herido) hasta el médico.
  - Cuándo: espera si se mueve o cumple una orden del jugador. A cubierto se venda aunque esté suprimido o vea enemigos. Al descubierto, solo sin supresión y sin enemigos a la vista.
  - Una orden del jugador lo interrumpe; cambiar la postura de fuego no. Un brazo herido no se lo venda solo.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt; Blender 5.2.2 (clips).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`
  - Un soldado tiene que recibir un tiro en la pierna; el HUD dice «vendándose la pierna …».
  - Captura: `tools/capture_self_bandage.gd -- <carpeta>`.
  - Vista previa de los clips: `blender --background --factory-startup --python tools/retarget_mocap.py -- --preview-bandage`.
- **Implementado y validado:** BND-01 a BND-07 nuevas y aprobadas; capturas revisadas (`logs/jug054/cap`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - Suite completa con la versión final (`logs/jug054/suite2.log` y `suite3.log`): 1840 correctas y 3 fallos.
    - ST-01 y FP-10: anteriores.
    - ART2-04 (`test_drag`): la cadera de A-SOL-02 queda a 0,55 m de su nodo (límite 0,5) en DRG-02. Es el momento en que está estabilizado, recién soltado tras el arrastre y antes del tratamiento.
      - Aparece en la suite completa desde JUG-053: 3 de 4 pasadas, siempre 0,55.
      - Con la suite `drag` sola, nunca: 3 pasadas con 0,32 m.
      - En ese caso no hay heridas en los miembros ni vendaje propio. No se encontró la causa y la prueba no se tocó.
  - Combate largo de 10 min:
    - `soak.log`: falló. Quien caía vendándose conservaba un tick el vendaje en curso (invariante «abatido con una orden en curso»). Corregido.
    - `soak2.log`: OK, pero 18 de 36 vendajes acababan con el soldado abatido: dejaban de disparar en pleno tiroteo al descubierto. Por eso «tranquilo» pasó a ser sin supresión y sin enemigos a la vista.
    - `soak3.log`: OK; 0 violaciones, 0 errores y 0 huérfanos. Vendajes: 15 empezados, 1 terminado, 9 interrumpidos por las órdenes aleatorias del combate largo (cuentan como del jugador) y 4 abatidos.
  - Medidor de 100 soldados (`logs/jug054/bench.log`): mediana de 16,33 ms (JUG-053: 16,37 ms).
  - Modelos: `check_character_exports.py` dice que los 81 clips anteriores, las mallas y los fusiles quedan idénticos; `foot_soles.json` sin cambios.
- **Evidencia:** `logs/jug054/`; respaldo de modelos en `assets/characters/backup_jug054_2026-11-06/`; semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - No se ve la venda, solo las manos.
  - Si lo interrumpen, pierde lo avanzado.
  - Al acabar, el fusil vuelve a las manos con el fundido, sin animación de recogerlo.
  - La IA no busca cobertura para vendarse.
  - ART2-04 abierto (arriba).
- **Decisiones nuevas:** D238.
- **Próximo incremento concreto:** JUG-055: un compañero venda el brazo y trata la pierna vendada.
- **Punto de reanudación y archivos relevantes:** `game/ai/self_aid.gd`, `game/units/soldier.gd`, `game/units/soldier_visual.gd`, `tools/retarget_mocap.py` (`prone_bandage`), `tests/suites/test_self_aid.gd` y `docs/tareas/JUG-054.md`.

## Avance histórico — daño por zonas: cabeza, tronco, brazos y piernas (JUG-053, D237), 06/11/2026

- **Hito y tarjeta activos:** F4. JUG-053 implementada sin verificar: falta la prueba del usuario. Siguen JUG-054 (vendaje propio de la pierna, D238) y JUG-055 (un compañero venda, D239). JUG-044 a JUG-052 siguen sin su prueba.
- **Última entrega comprobada:**
  - Una bala en la cabeza mata en el acto; el ragdoll recibe el golpe donde pegó y cae hacia donde iba la bala.
  - En el tronco, de 26 a 60 por bala: de 2 a 4 balas para abatir.
  - Pierna: no lo abate (la salud no baja de 1); anda a la mitad hasta vendarse y después algo lento hasta el médico.
  - Brazo: no lo abate; dispersión ×2 y recarga ×1,5 hasta que lo venden.
  - La zona sale del cuerpo lógico y de la dirección del tiro: desde el flanco la bala atraviesa el brazo hasta el pecho, así que ningún ángulo da siempre un miembro.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (cualquier combate; el registro dice la zona: «cabeza: herida fatal», «pierna derecha: …»).
- **Implementado y validado:** DMG-01 a DMG-06 nuevas y aprobadas.
- **Implementado sin validar:** la prueba del usuario. Las heridas en los miembros todavía no se ven (llegan con JUG-054).
- **Pruebas ejecutadas y resultado:**
  - Suite completa (`logs/jug053/suite3.log`): 1820 correctas y 7 fallos:
    - 4 de dos pruebas que el daño nuevo rompía y que después arreglé: el blanco del HUD de la recarga y B-SOL-02 en el combate autónomo. Repetidas por separado (`lab_observability` 16 y `lab_perception` 28): sin fallos.
    - ART6-03: quedó justo en el límite (105 de 117 cuadros, pide el 90 %). Repetida dos veces la suite `cpr`: 75 sin fallos (99 de 107).
    - ST-01 y FP-10: anteriores.
  - La suite completa no se volvió a pasar después de esos dos arreglos.
  - Suites repetidas tras los cambios de la regla de zonas: `health_states` 39, `clearing` 22, `explosions` 8, `lab_combat` 56, `cover_front` 34, `prone` 79, `lab_posture` 58, `drag` 91: sin fallos.
  - Soak field de 10 min (`logs/jug053/soak.log`): OK; 18 rondas, 159 bajas, 6 RCP, 8 tratamientos, 2 arrastres, 263 DIVE, 0 violaciones, 0 errores y 0 huérfanos.
  - Medidor de 100 soldados (`logs/jug053/bench.log`): mediana de 16,37 ms (JUG-052: 17,16 ms).
- **Evidencia:** `logs/jug053/`; semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - La zona usa alturas y distancias fijas del cuerpo lógico, no los huesos.
  - Nadie venda todavía; solo el tratamiento del médico cura las heridas de los miembros.
  - Con muchas heridas en los miembros queda con 1 de salud: cualquier bala en el tronco lo abate.
- **Decisiones nuevas:** D237.
- **Próximo incremento concreto:** JUG-054: el herido en la pierna se tiende de costado y se venda solo (las dos piernas).
- **Punto de reanudación y archivos relevantes:** `game/combat/health_component.gd`, `game/combat/fire_control.gd`, `game/combat/weapon_component.gd`, `game/units/soldier_visual.gd`, `game/units/soldier_ragdoll.gd`, `tests/suites/test_health_states.gd` y `docs/tareas/JUG-053.md`.

## Avance histórico — arrastre por el chaleco o por las piernas (JUG-052, D236), 06/11/2026

- **Hito y tarjeta activos:** F4. JUG-052 implementada sin verificar: falta la prueba del usuario. JUG-044 a JUG-051 siguen sin su prueba.
- **Última entrega comprobada:**
  - Al caer, la lógica guarda hacia dónde queda la cabeza (`Soldier.lying_head`). El cuerpo físico cae hacia ahí: 31° de mediana y 53° como mucho.
  - El rescatista elige el agarre según hacia dónde sale la ruta:
    - hacia la cabeza o de costado, **por el chaleco**;
    - hacia los pies, **por las piernas**: agarra los tobillos y lo arrastra con los pies por delante, a 1,4 m.
  - Ya no tira del chaleco hacia donde están las piernas, que doblaba el cuerpo por encima de ellas.
  - El registro y la ficha dicen el agarre.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`
  - En combate o en el laboratorio de heridos: un abatido con una cobertura hacia sus pies se arrastra por las piernas.
  - Sondas: `tools/probe_drag_motion.gd -- head <grados> [shots <carpeta>]` y `tools/probe_lying_head.gd`.
- **Implementado y validado:** DRG-08 nueva y aprobada (falla con el agarre siempre por el chaleco); capturas revisadas.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - Suite completa (`logs/jug052/suite2.log`): 1813 correctas y 2 fallos, los dos anteriores: ST-01 y FP-10 (que falla a veces).
  - Suites `drag` (91) y `cpr` (75): sin fallos.
  - Soak field de 10 min:
    - La primera pasada (`logs/jug052/soak.log`) falló en 2 rondas: un herido arrastrado por las piernas quedó un tick a 1,78 m del rescatista, antes del primer paso del arrastre. Se corrigió dando ese paso en el mismo tick.
    - Repetido (`logs/jug052/soak2.log`): OK, con 16 arrastres (6 por las piernas), 16 RCP, 299 DIVE, 0 violaciones, 0 errores y 0 huérfanos.
  - Medidor de 100 soldados (`logs/jug052/bench.log`): mediana de 17,16 ms (JUG-051: 16,64 ms). Es el margen habitual entre mediciones; se midió antes del último ajuste, que solo da un paso más al agarrar.
- **Evidencia:** `logs/jug052/` (logs y capturas `legs/` y `vest/`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - Elige el agarre al agarrar, con el primer metro de la ruta: no cambia a mitad del arrastre.
  - `lying_head` es la caída prevista; el cuerpo puede quedar unos 50° desviado.
  - La misma animación `drag` en los dos agarres: por las piernas, las piernas van algo levantadas.
- **Decisiones nuevas:** D236.
- **Próximo incremento concreto:** P-5 y después F4-3 (ventanas); el tratamiento sobre el cuerpo real, si el usuario lo quiere.
- **Punto de reanudación y archivos relevantes:** `game/ai/drag_relation.gd`, `game/ai/casualty_care.gd`, `game/units/soldier.gd`, `game/units/soldier_visual.gd`, `tests/suites/test_drag.gd` y `docs/tareas/JUG-052.md`.

## Avance histórico — el rescatista acomoda al herido y arrastre sin tirones (JUG-051, D235), 05/11/2026

- **Hito y tarjeta activos:** F4. JUG-051 implementada sin verificar: falta la prueba del usuario. JUG-044 a JUG-050 siguen sin su prueba.
- **Última entrega comprobada:**
  - **Acomodo físico:** el cuerpo ya no se acomoda solo.
    - Con el rescatista de rodillas y las manos libres (`treat`), lo endereza tirando de la cadera y del pecho.
    - Si no está boca arriba, lo da vuelta en bloque con fuerzas sobre el tronco. Boca abajo, primero queda de costado y después boca arriba; si se traba, hace más fuerza.
    - Solo al final entra la pose tendida, en 0,4 s.
    - Las manos del rescatista van por IK al hombro y a la cadera que agarra, y se mueven sin saltar cuando cambia el agarre.
  - **Arrastre:** el herido avanza parejo, sin quedar quieto y saltar 5 cm. El cuerpo sigue la velocidad del que arrastra, no la de sus manos (que con el LOD de animación avanzan un cuadro sí y otro no), y ya no sale disparado al empezar.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`
  - RCP: laboratorio de heridos, + Crítico (4) junto a los azules.
  - Arrastre: un abatido en combate o en el laboratorio de heridos.
  - Sondas: `tools/probe_cpr_roll.gd [-- supine] [idle N] [fall N] [debug] [shots <carpeta>]` y `tools/probe_drag_motion.gd`.
- **Implementado y validado:** ART6-03, DRG-07 y ART2-08 nuevas y aprobadas (fallan con el código anterior); ART6-02 aprobada con espera de 6 s; capturas revisadas.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - Suite completa (`logs/jug051/suite2.log`): 1800 correctas y 2 fallos, los dos anteriores: ST-01 y FP-10 (que falla a veces).
    - En la primera pasada (`logs/jug051/suite.log`), ART6-03 falló: con el cuerpo del todo boca abajo, el giro se trababa de costado hasta agotar los 2,5 s.
    - Se reprodujo con la sonda (4 de 6 caídas) y se corrigió con un par extra creciente mientras el giro va lento. Ahora las 6 caídas quedan boca arriba en 1,3–2 s.
  - Suite `cpr`: sin fallos, tres pasadas.
  - Soak field de 10 min (`logs/jug051/soak.log`): OK, con 12 RCP, 15 arrastres, 294 DIVE, 0 errores y 0 huérfanos. Se corrió antes del par extra del giro, que solo cambia la presentación.
  - Medidor de 100 soldados (`logs/jug051/bench.log`): mediana de 16,64 ms (JUG-050: 16,7–17,2 ms). También se corrió antes del par extra del giro.
- **Evidencia:** `logs/jug051/` (logs, capturas `roll*` y `supine`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - No hay animación propia de dar vuelta un cuerpo: es física más IK sobre `treat`.
  - El acomodo usa unos 3 s (hasta 5,5 s) de los 8 s de la RCP, así que se ven menos compresiones.
  - El fusil colgado a la espalda se ve alto desde cámaras bajas.
  - Durante la RCP, el modelo del rescatista queda algo fuera de su nodo.
  - El arreglo del rastro cambia la posición lógica del arrastrado: misma distancia, pero pareja.
- **Decisiones nuevas:** D235.
- **Próximo incremento concreto:** P-5 y después F4-3 (ventanas); el tratamiento sobre el cuerpo real, si el usuario lo quiere.
- **Punto de reanudación y archivos relevantes:** `game/units/soldier_visual.gd`, `game/units/cpr_lean.gd`, `game/ai/drag_relation.gd`, `tests/suites/test_cpr.gd`, `tests/suites/test_drag.gd` y `docs/tareas/JUG-051.md`.

## Avance histórico — RCP sobre el cuerpo real (JUG-050, D234), 05/11/2026

- **Hito y tarjeta activos:** F4. JUG-050 implementada sin verificar: falta la prueba del usuario. JUG-044 a JUG-049 siguen sin su prueba.
- **Última entrega comprobada:**
  - **Acomodo:** al empezar la RCP, el herido pasa del ragdoll a la pose tendida boca arriba, con la cadera sobre su nodo. Tarda 1,5 s si quedó mal (boca abajo, de costado, lejos o girado) y 0,4 s si no. Mientras, el rescatista trabaja sobre el cuerpo (`treat`).
  - **Herido durante la RCP:** sin la seña de ayuda, sin variación de la pose y con los brazos a lo largo del cuerpo (IK). Al terminar, vuelve el ragdoll.
  - **Rescatista:** de rodillas pegado al costado (el modelo se adelanta 0,2 m y se corre hasta quedar frente al esternón), inclinado desde la cadera con los hombros sobre el pecho. Cada mano va por IK a la mitad inferior del esternón, con la compresión de la animación.
  - Solo presentación: la lógica de la RCP (sitio y 8 s) no cambia.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`
  - En el laboratorio de heridos: + Crítico (4) junto a los azules.
  - Capturas: `tools/capture_medical.gd` (ahora con tomas del acomodo, de cerca y bajas).
- **Implementado y validado:** ART6-02 endurecida y aprobada; capturas revisadas.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - ART6-02 (`logs/jug050/test_cpr.log`), 9 controles OK:
    - se acomoda y queda boca arriba (0,98);
    - las manos del herido, a 0,06 m del suelo;
    - cada mano del rescatista, a 0,02 m del esternón en planta y de 0,01 a 0,06 m sobre el pecho;
    - al terminar, vuelve el ragdoll.
  - Suites `test_cpr`, `test_soldier_visual`, `test_ragdoll`, `test_drag`, `test_lab_medical`, `test_help_calls` y `test_treatment`: sin fallos.
  - Suite completa (`logs/jug050/suite.log`): 1792 correctas y 2 fallos, los dos anteriores: ST-01 y FP-10 (que falla a veces).
    - ART6-02 ya no falla.
    - VIS-03 falló en una pasada intermedia: el modelo se movía en cada cuadro aunque no hubiera RCP. Se corrigió y pasa.
  - Soak field de 10 min (`logs/jug050/soak.log`): OK, con 12 RCP, 291 DIVE, 0 errores y 0 huérfanos.
  - Medidor de 100 soldados (`logs/jug050/bench.log`): 17,20 y 16,72 ms; sin el IK de la RCP, 16,85 ms en la misma sesión.
    - La RCP no se nota.
    - La máquina daba más que con JUG-049 (15,6 ms) también sin ella.
- **Evidencia:** `logs/jug050/` (`med/` y logs); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - El acomodo es un fundido de la pose, sin una animación de dar vuelta el cuerpo.
  - El rescatista queda bastante encorvado (unos 44° desde la cadera): los brazos del modelo son cortos para un pecho a 0,39 m.
  - Durante la RCP, el modelo del rescatista queda hasta unos 0,3 m fuera de su nodo.
  - El tratamiento (`treat`) sigue sobre el ragdoll.
- **Decisiones nuevas:** D234.
- **Próximo incremento concreto:** P-5 y después F4-3 (ventanas); el tratamiento sobre el cuerpo real, si el usuario lo quiere.
- **Punto de reanudación y archivos relevantes:** `game/units/soldier_visual.gd`, `game/units/cpr_lean.gd`, `tests/suites/test_cpr.gd`, `tools/capture_medical.gd` y `docs/tareas/JUG-050.md`.

## Avance histórico — ragdoll con peso y giros reales (JUG-049, D233), 05/11/2026

- **Hito y tarjeta activos:** F4. JUG-049 implementada sin verificar: falta la prueba del usuario. JUG-044 a JUG-048 siguen sin su prueba.
- **Última entrega comprobada:**
  - **Cuerpos alineados:** los cuerpos del ragdoll salen de los huesos. Antes, la izquierda y la derecha estaban cambiadas y las articulaciones cruzaban los miembros por el tronco: era la causa del «bollito».
  - **Giros reales:** articulaciones de seis ejes con límites del cuerpo humano, medidos desde la pose de reposo. Rodillas y codos solo se doblan hacia su lado.
  - **Peso y choques:** 83 kg repartidos, miembros amortiguados y choques entre ellos.
  - **Desplome:** el tronco cae hacia delante, atrás o un costado; nadie queda sentado.
  - Vale para abatidos, críticos y muertos.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`
  - En el laboratorio de heridos (+ Abatido 3, + Crítico 4) o en combate.
  - Capturas: `tools/capture_medical.gd` y `tools/capture_drag.gd`.
- **Implementado y validado:** RAG-01 a RAG-03 (nueva `tests/suites/test_ragdoll.gd`); ART2-04 ajustada en dos suites; capturas revisadas.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - Suite completa (`logs/jug049/suite.log`): 1787 correctas y 3 fallos, todos anteriores.
    - ART6-02: mejora de 0,86 a 0,55 m, pero sigue fallando.
    - ST-01.
    - FP-10, que falla a veces.
  - Soak field de 10 min (`logs/jug049/soak.log`): OK, con 291 DIVE, 0 errores y 0 huérfanos.
  - Medidor de 100 soldados (`logs/jug049/bench.log`): 15,55 / 15,70 / 15,62 ms de mediana, y 16,13 ms en una cuarta medición. Con JUG-048 daba 14,5 ms.
    - En el medidor mueren 8, así que hay ragdolls. Parte de la subida puede ser el ragdoll (dos pies más y choques entre miembros); no está aislado del ruido de la máquina.
- **Evidencia:** `logs/jug049/` (`med/`, `drag/` y logs); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - En el primer cuarto de segundo, un miembro que ya pasa su límite en la pose de partida vuelve de golpe.
  - La rodilla se pasa hasta unos 12° de recta, porque los límites de Jolt son algo blandos.
  - La RCP y el tratamiento siguen pensados para un cuerpo boca arriba en el nodo (ART6-02).
- **Decisiones nuevas:** D233.
- **Próximo incremento concreto:** ajustar la RCP y el tratamiento al cuerpo del ragdoll (ART6-02), si el usuario lo quiere; después P-5 y F4-3 (ventanas).
- **Punto de reanudación y archivos relevantes:** `game/units/soldier_ragdoll.gd`, `game/units/soldier_visual.gd`, `tests/suites/test_ragdoll.gd` y `docs/tareas/JUG-049.md`.

## Avance histórico — cobertura lejana ante la granada y ragdoll del caído (JUG-047 y JUG-048, D231 y D232), 05/11/2026

- **Hito y tarjeta activos:** F4. JUG-047 y JUG-048 implementadas sin verificar: falta la prueba del usuario. JUG-044 a JUG-046 siguen sin su prueba.
- **Última entrega comprobada:**
  - **JUG-047 (D231):** si en la pared de la entrada no queda un sitio que lo tape de la granada, el soldado va a la cobertura más cercana de cualquier objeto.
    - A 15 m como mucho en línea recta y 20 m por el camino, de su lado del marco.
    - Quien lanza espera a que lleguen (hasta 12 s).
  - **JUG-048 (D232):** abatido, crítico o muerto ya tendido, el cuerpo es un ragdoll todo el tiempo.
    - Se desploma con física y se apoya en el terreno.
    - Arrastrado, cuelga del pecho de las manos del rescatista.
    - La seña de ayuda mueve el brazo derecho.
    - Al levantarse se funde con `get_up`.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`
  - Granada: «Casa de una planta (F4)» y la entrada agresiva.
  - Ragdoll: el laboratorio de heridos (+ Abatido 3, + Crítico 4).
  - Capturas: `tools/capture_medical.gd` y `tools/capture_drag.gd`.
- **Implementado y validado:** BE-09; VIS-01, VIS-03 y ART2-04 cambiadas y OK; LAB-MED-06/08 OK.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - Suite completa (`logs/jug048/suite.log`): 1784 correctas y 3 fallos.
    - Ya fallaban antes: ST-01 y FP-10 (este falla a veces).
    - ART6-02 (manos de la RCP sobre el pecho) también fallaba, pero empeora: de 0,18 a 0,86 m en planta, porque el cuerpo ya no queda boca arriba sobre el nodo.
    - ART2-04 (`test_drag`), que fallaba, pasa con los nuevos límites del ragdoll.
  - Soak field de 10 min (`logs/jug048/soak.log`): OK, con 291 DIVE, 0 errores y 0 huérfanos.
  - Medidor de 100 soldados (`logs/jug048/bench.log`): 14,49 / 14,57 / 14,44 ms de mediana. El campo del medidor no tiene caídos ni casas, así que es ruido de la máquina.
  - Capturas revisadas en `logs/jug048/med/` y `logs/jug048/drag/`.
- **Evidencia:** `logs/jug048/`; semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - La RCP y el tratamiento siguen pensados para un cuerpo boca arriba en el nodo; con el ragdoll las manos pueden no caer sobre el pecho (ART6-02).
  - Levantarse desde boca abajo pasa por una pose intermedia rara (0,5 s).
  - El brazo de la seña no choca.
  - Las rodillas y los codos son conos, no bisagras.
  - La cobertura lejana elige la más cercana en línea recta, sin mirar lo expuesto del camino.
- **Decisiones nuevas:** D231 y D232.
- **Próximo incremento concreto:** ajustar la RCP y el tratamiento al cuerpo del ragdoll (ART6-02), si el usuario lo quiere; después P-5 (turnos y vigilancia continua, sin cruzar el hueco bajo fuego) y F4-3 (ventanas).
- **Punto de reanudación y archivos relevantes:** `game/units/soldier_ragdoll.gd`, `game/units/soldier_visual.gd`, `game/ai/room_clearing.gd`, `docs/tareas/JUG-047.md` y `docs/tareas/JUG-048.md`.

## Avance histórico — cruzar solo con puerta, granada siempre y postura variada (JUG-045 y JUG-046, D229 y D230), 30/10/2026

- **Hito y tarjeta activos:** F4. JUG-045 y JUG-046 implementadas sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - **JUG-045 (D229):**
    - Uno al otro lado del marco solo si una puerta cerrada tapa el hueco. Con el hueco abierto, todos en la fila del lado con más pared.
    - La entrada agresiva siempre tira granada. Quien quedaría a la vista de la explosión se va al sitio tapado más cercano de su lado, y quien la lanza espera a que todos estén a cubierto.
    - Cualquier objeto cuenta como pared.
  - **JUG-046 (D230, P-4):**
    - Tras una cobertura alta, cada uno elige de rodillas o de pie, con variedad entre vecinos. Vuelve a elegir cada 25–50 s.
    - Se asoma en la postura elegida. De rodillas, la cabeza asoma del canto lo mismo que de pie (`Lean.head_depth`).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de una planta (F4)».
  - Para JUG-045: seleccionar a los azules, clic izquierdo en la casa y elegir la entrada agresiva en el menú.
  - Para JUG-046: mandarlos a los puestos de los huecos y mirar las posturas. Captura: `tools/capture_stances.gd -- <carpeta existente> [n]`.
- **Implementado y validado:** CQB-08, BE-04, BE-08 y OP-02 (cambiada); M3-48 vuelve a pasar sin cambiar la prueba.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - JUG-045: suite completa (`logs/jug045/suite.log`) con 1783 correctas y los 4 fallos anteriores; soak OK; medidor 17,21 / 16,92 / 17,43 ms. Diagnóstico agresivo con las semillas 11, 33 y 44: dos granadas y ningún azul alcanzado.
  - JUG-046: `test_lab_posture` y `test_openings` sin fallos.
  - JUG-046: suite completa (`logs/jug046/suite.log`) con 1783 correctas y 4 fallos, todos anteriores (ART6-02, ART2-04, ST-01 y FP-10).
  - JUG-046: soak field de 10 min (`logs/jug046/soak.log`) OK: 291 DIVE, 0 errores, 0 huérfanos.
  - JUG-046: medidor de 100 soldados con 15,33 / 15,05 / 15,10 ms de mediana (`logs/jug046/bench.log`). Es más bajo que antes por la carga de la máquina, no por el cambio.
- **Evidencia:** `logs/jug045/` y `logs/jug046/` (con `posturas/`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - Los sitios para cubrirse de la granada son solo los de la pared de entrada.
  - La postura variada solo se aplica tras coberturas altas; al agruparse dentro de una casa siguen de pie.
  - Mover sin despejar no cambia, por indicación del usuario.
- **Decisiones nuevas:** D229 y D230.
- **Próximo incremento concreto:** P-5 (turnos y vigilancia continua en puertas y huecos, sin cruzar el hueco bajo fuego); después F4-3 (ventanas).
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd`, `game/ai/posture_controller.gd`, `game/ai/peek_controller.gd`, `game/units/lean.gd`, `docs/tareas/JUG-045.md`, `docs/tareas/JUG-046.md` y `docs/16-cqb-interiores.md`.

## Avance histórico — fila en la mejor pared y entrada cruzada (P-7, JUG-044, D228), 30/10/2026

- **Hito y tarjeta activos:** F4. JUG-044 implementada sin verificar: falta la prueba del usuario. El usuario aceptó JUG-043 («falta pulir pero eso lo vamos a hacer despues»).
- **Última entrega comprobada:**
  - **Lado de la fila:** el del marco con más sitio pegado a la pared, según cuántos son. Nunca pasada la esquina si cabe del otro lado.
  - **Entrada cruzada:** uno espera al otro lado del marco, si cabe, y entran cruzados.
  - **Sitios de la fila:** llegada exacta, y el primero a 0,6 m del hueco.
  - **Entrada agresiva:** la explosión tiene que quedar tapada para toda la fila. Si el centro no es seguro, la granada va a una esquina de la pared de entrada. Con la granada dentro, los de la fila se cubren (fusil abajo, de espaldas al hueco).
  - **Correcciones del usuario a P-4 y P-5:** registradas en doc 16 (pose variada elegida por la IA; no cruzar el hueco bajo fuego).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de una planta (F4)». Seleccionar a los azules y hacer clic izquierdo en la casa.
  - Diagnóstico: `tools/diagnose_clearing.gd -- <carpeta existente> [tactica|agresiva|clic] [n]`, con `DIAG_SEED=<n>` opcional.
- **Implementado y validado:** CQB-08, BE-04 (0 impactos) y BE-07 ajustada. Agresiva con las semillas 11, 33, 44 y 55: dos granadas y ningún azul alcanzado.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - `test_clearing` (22 OK), `test_building_entry` (14), `test_building` (36), `test_openings` (10), `test_gather` (7), `test_squads` (36) y `test_boot` (12): sin fallos.
  - Suite completa (`logs/jug044/suite.log`): 1782 correctas y 4 fallos, todos anteriores: ART6-02, ART2-04, ST-01 y FP-10 (este falla a veces).
  - Soak field de 10 min (`logs/jug044/soak.log`): OK (292 DIVE, 0 errores, 0 huérfanos).
  - Medidor de 100 soldados (`logs/jug044/bench{1,2,3}.log`): 17,69 / 17,62 / 16,99 ms de mediana (JUG-043: 17,19 / 17,19 / 16,98). El campo del medidor no tiene casas, así que la diferencia es ruido de la máquina.
  - Diagnósticos con cuatro: táctica 21,2 s, clic 10,7 s, agresiva 31,3 s; agresiva con dos, 27,9 s. Sin bloqueos.
- **Evidencia:** `logs/jug044/` (`*.log`, y `p7_*` y `agresiva_s*` con `diag.txt` y capturas); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - mover sin despejar no cambia (por indicación del usuario);
  - el que va al otro lado del marco pasa por delante del hueco;
  - el rayo de pared cuenta cualquier geometría del mundo.
- **Decisiones nuevas:** D228.
- **Próximo incremento concreto:** P-4 (postura variada elegida por la IA en puertas y huecos); después P-5 (turnos y vigilancia continua, sin cambio de canto) y F4-3 (ventanas).
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd`, `tests/suites/test_clearing.gd`, `tests/suites/test_building_entry.gd`, `docs/tareas/JUG-044.md` y `docs/16-cqb-interiores.md`.

## Avance histórico — entrada más inteligente (JUG-043, D227), 30/10/2026

- **Hito y tarjeta activos:** F4. JUG-043 implementada sin verificar: falta la prueba del usuario (también de JUG-038…042).
- **Última entrega comprobada:**
  - **Bloqueo arreglado (afecta a todos los soldados):** la evitación RVO seguía dando a un soldado quieto una velocidad de esquive que su cuerpo no seguía. Quien venía hacia él se frenaba del todo: 3 s «movimiento bloqueado» en la puerta interior. Ahora, quieto o retenido, su velocidad de evitación es cero (`Locomotion._rest_avoidance`).
  - **En la fila:** miran a la puerta (no a la pared). Con tres o más, el último vigila atrás. Igual mientras esperan la granada.
  - **Entrada en flujo:** el siguiente sale cuando el anterior se alejó 1 m de su sitio.
  - **Dentro:** apuntan a su punto mientras andan. Al terminar, uno cubre cada otra abertura de la habitación. En el destino miran a la abertura más cercana.
  - **Tiempos con cuatro:** táctica de 24,5 a 20,0 s (la oeste, de 12,3 a 10,0 s); clic derecho dentro, de 13,2 a 10,9 s; agresiva, de 31,3 a 30,6 s.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de una planta (F4)». Seleccionar a los azules y hacer clic izquierdo en la casa.
  - Diagnóstico: `tools/diagnose_clearing.gd -- <carpeta existente> [tactica|agresiva|clic] [n]`.
- **Implementado y validado:** BE-06 y BE-07. Capturas revisadas en `logs/jug043/agresiva_b/`.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - BE-06 sin el arreglo de la evitación falla (`logs/jug043/test_building_entry_sin_arreglo.log`: A-SOL-03 bloqueado, 22,2 s); con él pasa (20,1 s).
  - `test_building_entry` (14 OK), `test_clearing` (18), `test_building` (36), `test_openings` (10), `test_gather` (7), `test_squads` (36) y `test_boot` (12): sin fallos.
  - Suite completa (`logs/jug043/suite.log`, antes de añadir BE-06 y BE-07): 1776 correctas y 4 fallos, todos anteriores: ART6-02, ART2-04, ST-01 y FP-10 (este falla a veces).
  - Soak field de 10 min (`logs/jug043/soak.log`): OK (274 DIVE, 0 errores, 0 huérfanos).
  - Medidor de 100 soldados (`logs/jug043/bench{1,2,3}.log`): 17,19 / 17,19 / 16,98 ms de mediana (antes 17,31 / 17,21 / 17,15).
- **Evidencia:** `logs/jug043/` (`*.log`, y `tactica_b`, `clic_b`, `agresiva_b`, `tactica2_b` con `diag.txt` y capturas); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - el paso lo limita el fusil al hombro;
  - con cuatro, la fila se completa y entran enseguida, así que la guardia de atrás solo se ve si esperan;
  - quien cubre una abertura solo mira hacia ella (no se asoma ni toma la jamba);
  - siguen las de JUG-042: nadie reacciona a granadas, el techo tapa la explosión y el clic izquierdo en una casa no deselecciona.
- **Decisiones nuevas:** D227.
- **Próximo incremento concreto:** prueba del usuario; después «lo que falta»: P-4, P-5, P-7 fuera del despeje y F4-3.
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd`, `game/units/locomotion.gd` (`_rest_avoidance`), `tests/suites/test_building_entry.gd`, `tools/diagnose_clearing.gd` y `docs/tareas/JUG-043.md`.

## Avance histórico — fila encadenada, menú de la casa y entrada agresiva (JUG-041 y JUG-042, D225 y D226), 30/10/2026

- **Hito y tarjeta activos:** F4. JUG-041 y JUG-042 implementadas sin verificar: falta la prueba del usuario (también de JUG-038…040).
- **Última entrega comprobada:**
  - **Fila encadenada:** el sitio junto al marco es del más cercano; los demás esperan apartados y se ponen detrás del último que llegó. Sitios a 0,9 m: a 0,75 m no cabía nadie entre dos (evitación de 0,8 m).
  - **Clic izquierdo en una casa con soldados seleccionados:** menú en el puntero con «Entrar», «Entrada táctica» y «Entrada agresiva (granadas)».
    - Las dos últimas despejan toda la casa.
    - La agresiva:
      - tumba la puerta si está cerrada y lanza una granada en cada habitación (solo con vuelo limpio y sin alcanzar a los propios);
      - quien la lanza vuelve tras la pared;
      - entran al explotar, uno cada 0,5 s, con ráfagas cortas a las esquinas.
  - **Granadas de mano reales** (`GrenadeService`): vuelo con gravedad y rebotes, no atraviesan paredes, explotan a los 3,5 s. Cada soldado lleva 2.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de una planta (F4)».
  - Seleccionar a los azules y hacer clic izquierdo en la casa.
  - Capturas: `tools/capture_clearing.gd -- <carpeta existente> [agresiva]`.
- **Implementado y validado:** CQB-01…07, BE-01…05 y GRN-01. Capturas revisadas en `logs/jug041/casa/`: menú, fila, granada en el aire y explosión.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - CQB-07 reprodujo el atasco antes de corregir («en línea»: 10 s agotados) y pasa después.
  - `logs/jug041/test_building_entry.log` (12 OK) y `test_clearing.log` (18 OK).
  - `test_building`, `test_openings`, `test_gather`, `test_squads` y `test_boot`: OK.
  - Suite completa sola (`logs/jug041/suite.log`): 1777 correctas y 3 fallos, todos anteriores (ART6-02, ART2-04 y ST-01; FP-10 pasó esta vez).
  - Soak field de 10 min (`logs/jug041/soak.log`): OK (251 DIVE, 0 errores, 0 huérfanos).
  - Medidor de 100 soldados (`logs/jug041/bench{1,2,3}.log`): 17,31 / 17,21 / 17,15 ms de mediana (JUG-040: 17,04 / 17,39 / 17,45).
- **Evidencia:** `logs/jug041/` (`*.log` y `casa/*.png`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - nadie reacciona a una granada (M4-I), no hay animación de lanzar y el rojo no las usa;
  - el techo tapa la explosión hasta que entra un azul;
  - la entrada agresiva es más rápida en ritmo, no en paso (el fusil al hombro limita la velocidad);
  - el clic izquierdo en una casa ya no deselecciona.
  - Siguen pendientes P-4 (rodilla en puertas), P-5 (turnos por abertura) y F4-3 (ventanas).
- **Decisiones nuevas:** D225 y D226.
- **Próximo incremento concreto:** prueba del usuario; después «lo que falta»: P-4, P-5, P-7 fuera del despeje, y F4-3.
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd`, `game/combat/grenade_service.gd`, `game/ui/building_menu.gd`, `game/ui/selection_controller.gd`, `tests/suites/test_building_entry.gd`, `docs/tareas/JUG-041.md` y `JUG-042.md`.

## Avance histórico — entrar despejando (JUG-040, D224), 29/10/2026

- **Hito y tarjeta activos:** F4. JUG-040 implementada sin verificar: falta la prueba del usuario. JUG-038 y JUG-039, igual.
- **Última entrega comprobada:**
  - **Orden de mover (clic derecho) o de tomar posiciones (Ctrl + clic derecho) dentro de una casa, desde fuera:**
    - se ponen en fila junto a la entrada, por fuera y fuera del eje del hueco, apuntando;
    - entran de a uno con el fusil arriba hacia sus puntos (esquinas opuestas y cerca de la entrada) y barren su sector;
    - al despejar lo dicen en el registro y siguen con la orden (agruparse o tomar los puestos de las aberturas);
    - con varias habitaciones en la ruta, una tras otra; con un enemigo dentro, no se despeja hasta abatirlo; una baja en la entrada para el despeje.
  - **Sin despejar:** corriendo (doble clic derecho), con el botón «Despejar: no» del escuadrón o en órdenes automáticas.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de una planta (F4)». Seleccionar a los azules y hacer clic derecho en el suelo de la habitación oeste. Capturas: `tools/capture_clearing.gd -- <carpeta existente>`.
- **Implementado y validado:** CQB-01…06 (14 comprobaciones). Capturas revisadas en `logs/jug040/casa/` (fila, entrada, barrido, final).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - `logs/jug040/clearing.log`: 14 OK. `test_building` (23), `test_gather` (7), `test_openings` (10) y `test_squads` (36): OK. Las tres primeras desactivan el despeje porque prueban otra mecánica.
  - Suite completa sola (`logs/jug040/suite.log`): 1761 correctas y 4 fallos, todos anteriores (ART6-02, ART2-04, ST-01 y FP-10).
  - Soak field de 10 min (`logs/jug040/soak.log`): OK (274 DIVE, 0 errores, 0 huérfanos, 0 violaciones).
  - Medidor de 100 soldados (`logs/jug040/bench{1,2,3}.log`): 17,04 / 17,39 / 17,45 ms de mediana (JUG-039: 16,80 / 16,93 / 17,03). Unos 0,4 ms más, aunque en ese mapa no hay casas ni órdenes del jugador que despejen: queda por ver si es ruido entre pasadas.
- **Evidencia:** `logs/jug040/` (`*.log` y `casa/*.png`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:** sin «cortar la tarta» ni rodilla en las puertas (P-4), turnos por abertura (P-5) ni fila pegada para la patada (P-7), pospuestos por el usuario; no bajan el arma tras despejar; la memoria de habitación despejada dura 60 s y no se invalida al ver un enemigo; solo probado en la casa del laboratorio; sin ventanas (F4-3).
- **Decisiones nuevas:** D224.
- **Próximo incremento concreto:** prueba del usuario; después mejorar la entrada (P-4, P-5, P-7) y F4-3 (ventanas).
- **Punto de reanudación y archivos relevantes:** `game/ai/room_clearing.gd`, `game/core/command_dispatcher.gd`, `tests/suites/test_clearing.gd`, `docs/tareas/JUG-040.md`.

## Avance histórico — agruparse y tomar posiciones en las aberturas (JUG-038 y JUG-039, D221 y D222), 29/10/2026

- **Hito y tarjeta activos:** F4. JUG-038 y JUG-039 implementadas sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - **Clic derecho junto a una cobertura o dentro de una casa:** se agrupan a cubierto sin tomar puestos; dentro, fuera de la vista de los huecos (D221).
  - **Ctrl + clic derecho en una habitación:**
    - un puesto junto a cada jamba de cada abertura exterior, dentro, de pie y mirando hacia fuera;
    - los puestos no se ven desde fuera, ni de frente ni en oblicuo hasta 40°;
    - quien sobra se agrupa dentro;
    - la vista previa muestra esos mismos puestos.
  - **Desde el puesto se asoman cada tanto:**
    - una vuelta de asomos de solo la cabeza (sin disparar) y otra de asomos completos (dispara);
    - si la cabeza ve a alguien, sigue el asomo completo;
    - nunca se quedan en el hueco.
  - **Asesoría de CQB** (operador táctico e ingeniero de rendimiento): `docs/16-cqb-interiores.md`.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de una planta (F4)».
  - Meter a los dos azules, seleccionarlos y hacer Ctrl + clic derecho en el suelo de la habitación oeste.
  - Capturas: `tools/capture_house.gd -- <carpeta existente>`.
- **Implementado y validado:** GA-01…04, CF-08 y OP-00…04. Capturas revisadas en `logs/jug039/casa/`: asomo de cabeza y asomo completo junto a las jambas.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - `logs/jug039/test_openings.log`: 10 comprobaciones OK.
  - `logs/jug039/test_gather.log`, `test_cover_front.log`, `test_lean.log`, `test_lab_posture.log` y `test_cover.log`: OK.
  - Suite completa sola (`logs/jug039/suite.log`): 1748 correctas y 4 fallos, todos anteriores (ART6-02, ART2-04, ST-01 y FP-10, que ya variaba entre pasadas).
    - Antes, M3-48 y LN-04 fallaron por el asomo de cabeza y se corrigieron; LN-04 admite ahora dos inclinaciones.
  - Soak field de 10 min (`logs/jug039/soak.log`): OK (249 DIVE, 0 errores, 0 huérfanos).
  - Medidor de 100 soldados (`logs/jug039/bench_{1,2,3}.log`): 16,80 / 16,93 / 17,03 ms de mediana (JUG-037: 16,88 / 16,74).
- **Evidencia:** `logs/jug039/` (`*.log` y `casa/*.png`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - sin ventanas (F4-3);
  - en una habitación pequeña con una entrada ancha, quien sobra no tiene sitio oculto (queda al fondo, a la vista desde un punto de fuera);
  - sin caché de la exposición: rayos en cada clic y en la vista previa;
  - el abanico no detecta puntos de vista que caen dentro de otra geometría;
  - el asomo de cabeza usa el clip de inclinación a medias;
  - `casa_puestos.png` salió con la cámara aún moviéndose;
  - las de JUG-037.
- **Decisiones nuevas:** D221 y D222.
- **Próximo incremento concreto:** que el usuario pruebe la casa. Decidir las propuestas P-1…P-10 de `docs/16-cqb-interiores.md`. Después, F4-3 (ventanas).
- **Punto de reanudación y archivos relevantes:**
  - tarjetas: `docs/tareas/JUG-038.md` y `JUG-039.md`;
  - código: `game/ai/gather_planner.gd`, `game/ai/squad_controller.gd` (`plan_openings`), `game/ai/peek_controller.gd`, `game/units/lean.gd` y `game/core/command_dispatcher.gd` (`cover_line_plan`, `gather_spots`);
  - pruebas: `tests/suites/test_openings.gd`.

## Avance histórico — puertas que se tumban de una patada (JUG-037, D220), 29/10/2026

- **Hito y tarjeta activos:** F4. JUG-037 (F4-2) implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - en la casa del laboratorio, la entrada delantera es un hueco y la puerta interior y la trasera están cerradas;
  - quien cruza una puerta cerrada se para, la tumba de una patada en 0,8 s (se oye a 40 m) y sigue, y los compañeros esperan detrás;
  - cerrada, la puerta para el paso, las balas y la vista.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Casa de una planta (F4)»; mandar a los azules a la habitación del fondo y después al norte de la casa.
  - Capturas: `tools/capture_house.gd -- <carpeta existente>`.
- **Implementado y validado:** BLD-01…08 (`tests/suites/test_building.gd`) y capturas revisadas (`logs/jug037/casa/`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores; `logs/jug037/building.log`: BLD-01…08 OK;
  - suite completa sola `logs/jug037/suite.log`: 1733 correctas y 4 fallos, todos anteriores (ART6-02, ART2-04, ST-01, y FP-10, que ya variaba entre pasadas);
  - soak field de 10 min `logs/jug037/soak.log`: OK (302 DIVE, 0 errores, 0 huérfanos);
  - medidor de 100 soldados: 16,88 / 16,74 ms de mediana (`logs/jug037/bench_{1,2}.log`; JUG-036: 16,70 / 16,72).
- **Evidencia:** `logs/jug037/` (`import.log`, `building.log`, `capture.log`, `casa/*.png`, `suite.log`, `soak.log`, `bench_*.log`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - sin clip de patada (se para 0,8 s);
  - llega a la puerta y se clava;
  - la cobertura trata todas las paredes igual y se arrodilla detrás de cualquiera, también dentro de la casa;
  - las de JUG-036.
- **Decisiones nuevas:** D220.
- **Próximo incremento concreto:** revisar la cobertura dentro de las casas, como pidió el usuario (29/10/2026): que no tome todas las paredes como cobertura ni se arrodille siempre detrás de ellas. Después, F4-3 (ventanas).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-037.md`, `game/world/door_breaching.gd`, `game/world/building.gd`, `content/maps/labs/lab_house.gd` y `tests/suites/test_building.gd`.

## Avance histórico — casa de una planta (JUG-036, D219), 29/10/2026

- **Hito y tarjeta activos:** F4 (D168, D192). JUG-036 (F4-1) implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - laboratorio «Casa de una planta (F4)»: casa de dos habitaciones con puertas delantera, interior y trasera, y grafo de habitaciones y portales (`Building`);
  - los soldados entran y salen por las puertas, y el registro dice en qué habitación está cada uno;
  - el techo se oculta, solo en pantalla, con un soldado tuyo dentro.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → botón «Casa de una planta (F4)».
  - Capturas: `tools/capture_house.gd -- <carpeta existente>`.
- **Implemented y validado:** BLD-01…05 (`tests/suites/test_building.gd`) y capturas revisadas (`logs/jug036/casa/`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores; `logs/jug036/building.log`: BLD-01…05 OK;
  - suite completa sola `logs/jug036/suite.log`: 1725 correctas y 4 fallos. Tres son anteriores (ART6-02, ART2-04, ST-01). El nuevo era la prueba del menú de arranque, que espera la lista exacta de botones: se añadió el de la casa (después del del fusil) y `test_boot` pasa sola (`logs/jug036/boot.log`). No se repitió la suite completa tras ese cambio;
  - soak field de 10 min `logs/jug036/soak.log`: OK (301 DIVE, 0 errores, 0 huérfanos);
  - medidor de 100 soldados: 16,70 / 16,72 ms de mediana (`logs/jug036/bench_{1,2}.log`; JUG-035: 17,05 / 17,11). No cambia: la casa es otro laboratorio.
- **Evidencia:** `logs/jug036/` (`import.log`, `building.log`, `capture.log`, `casa/*.png`, `suite.log`, `soak.log`, `bench_*.log`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - puertas sin hoja (F4-2), sin ventanas (F4-3) ni segunda planta (F4-4);
  - un herido no se arrastra por una puerta (navmesh de pareja de 0,75 m);
  - la casa solo está en su laboratorio;
  - las de JUG-035 y JUG-033.
- **Decisiones nuevas:** D219.
- **Próximo incremento concreto:** F4-2, puertas con hoja: abrir, patear y cerrada (cambian `Building.set_portal_passable`, la colisión y la navegación; la patada se oye).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-036.md`, `game/world/building.gd`, `content/maps/labs/lab_house.gd`, `tests/suites/test_building.gd` y `tools/capture_house.gd`.

## Avance histórico — clip de frenada (JUG-035, D218), 29/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-035 (F2-6) implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:** al frenar desde la carrera o el trote, las piernas hacen la frenada de la captura CMU 143_02 (rodillas dobladas, pies juntos) y terminan ya parado; apuntando, con el fusil al hombro (`brake_aim`). Sigue la inclinación de D217.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (acercar la cámara, mandar trotar o trotar apuntando con Mayús y dejar que llegue).
  - Capturas: `tools/capture_body_lean.gd -- <carpeta existente> [A|B] [sin] [esprint|tactico]`.
- **Implementado y validado:** BL-05…07 y capturas revisadas (`logs/jug035/lean/`).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores; `logs/jug035/body_lean.log`: BL-01…07 OK;
  - primera suite completa `logs/jug035/suite.log`: 1708 correctas y 7 fallos. Eran nuevos STOP-01, STOP-07 y RUN-02, porque esperaban `walk_low`, `walk_aim` y esprint donde ahora va la frenada. En STOP-07 había un fallo real: atacando en marcha, la frenada salía en guardia baja. Se corrigió (`fire_control.is_busy()` ⇒ `brake_aim`, siguiendo desde el mismo punto) y las tres pruebas aceptan también la frenada. Repetidas solas: OK;
  - suite completa sola tras el arreglo `logs/jug035/suite_2.log`: 1712 correctas y 3 fallos, todos anteriores (ART6-02, ART2-04, ST-01). SLG-02 y FP-10 pasaron esta vez: ya variaban entre pasadas;
  - soak field de 10 min `logs/jug035/soak.log`: OK (302 DIVE, 0 errores, 0 huérfanos);
  - medidor de 100 soldados: 17,05 / 17,11 ms de mediana (`logs/jug035/bench_{1,2}.log`; JUG-034: 17,06 / 16,87).
- **Evidencia:** `logs/jug035/` (`apply_*.log`, `clearance.log`, `import.log`, `soles.log`, `body_lean.log`, `capture_*.log`, `suite.log`, `soak.log`, `bench_*.log`, `lean/*.png`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - la frenada entra a unos 2,6 m/s: los primeros pasos de la frenada siguen siendo la carrera;
  - un solo clip para trote y esprint;
  - derribo, saltar muros y patada a puerta esperan a que exista su estado;
  - las de JUG-033 y JUG-032.
- **Decisiones nuevas:** D218.
- **Próximo incremento concreto:** F4 (casa estática), si el usuario lo confirma; después F5 (CQB básico).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-035.md`, `game/units/soldier_visual.gd` (`_play_brake`, `brake_fraction`), `tools/retarget_mocap.py` (`cmu_stop`) y `tests/suites/test_body_lean.gd`.

## Avance histórico — inclinación con la aceleración (JUG-034, D217), 29/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-034 (F2-6) implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - el cuerpo se echa hacia delante al arrancar, hacia atrás al frenar y hacia dentro al torcer, según la aceleración real de la inercia (`BodyLean`): 1,2° por m/s², hasta 12° de frente y 8° de lado;
  - apuntando, solo la columna: el pecho y el fusil siguen firmes.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt (evitación en un hilo, D216).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (acercar la cámara a un soldado y mandarlo trotar, esprintar con doble clic, torcer y parar).
  - Capturas: `tools/capture_body_lean.gd -- <carpeta existente> [A|B] [sin] [esprint]`.
- **Implementado y validado:**
  - BL-01…04 (`tests/suites/test_body_lean.gd`): delante 9,3°, atrás -8,8° frenando, de lado 7,2° siempre hacia donde acelera, parado a cero e inactivo, y apuntando el pecho a 0,07° del de sin inclinación;
  - capturas revisadas: `logs/jug034/lean/`.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores;
  - suite completa sola `logs/jug034/suite.log`: 1704 correctas y 5 fallos, todos anteriores (ART6-02, ART2-04, SLG-02, ST-01, FP-10);
  - soak field de 10 min `logs/jug034/soak.log`: OK (263 DIVE, 0 errores, 0 huérfanos);
  - medidor de 100 soldados: 17,06 / 16,87 ms de mediana (`logs/jug034/bench_{1,2}.log`; JUG-033: 16,72 / 17,02).
- **Evidencia:** `logs/jug034/` (`import.log`, `body_lean.log`, `suite.log`, `soak.log`, `bench_*.log`, `lean/*.png`); semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - la frenada es inclinación, no un clip: los pies no se clavan. Un clip necesitaría una captura nueva (descargarla requiere permiso);
  - derribo, saltar muros y patada a puerta esperan a que exista su estado (§4.4, F4, F5);
  - las de JUG-033 (otra fuente de variación entre pasadas) y JUG-032.
- **Decisiones nuevas:** D217.
- **Próximo incremento concreto:** F2 queda hecha salvo lo que espera estado. Siguiente fase del plan: F4 (casa estática), después F5 (CQB básico).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-034.md`, `game/units/body_lean.gd`, `game/units/soldier_visual.gd` (`_body_lean`), `tests/suites/test_body_lean.gd` y `tools/capture_body_lean.gd`.

## Avance histórico — rodeos y simulación repetible (JUG-033, D215, D216), 29/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-033 implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - el rodeo de un compañero quieto (D130) solo se hace con uno que tapa el paso: delante y en la línea de marcha;
  - el rodeo va por el costado más corto que no le vuelve a pasar pegado (D215);
  - la evitación de los agentes va en un hilo: la suite da lo mismo pasada tras pasada (D216).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt. `project.godot`: `navigation/avoidance/thread_model/avoidance_use_multiple_threads=false`.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (campo: mandar a la escuadra a ocupar una línea junto a una pared ya ocupada, o avanzar por saltos hasta los sacos del norte).
- **Implementado y validado:**
  - TRF-01…05, AF-01…03 (AF-03 nueva: no rodea al que tiene al lado; sí al que tiene delante) y REC-01…04;
  - la causa de TRF-01, en `logs/jug033/probe*.log`;
  - con la evitación en un hilo, tres pasadas de la sonda idénticas.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa dos veces seguidas, sola (`logs/jug033/suite_3.log`, `suite_4.log`): 1697 correctas y 5 fallos en las dos, todos anteriores (ART6-02, ART2-04, SLG-02, ST-01, FP-10). Los mismos aciertos y fallos, prueba a prueba;
  - pasadas intermedias que destaparon fallos y se corrigieron: `suite.log` (AF-01) y `suite_1.log`/`suite_2.log` (REC-03/04);
  - soak field de 10 min `logs/jug033/soak2.log`: OK (263 DIVE, 0 errores, 0 huérfanos);
  - medidor de 100 soldados: 16,72 / 17,02 ms de mediana (`logs/jug033/bench_{1,2}.log`; JUG-032: 16,91 / 16,87).
- **Evidencia:** `logs/jug033/` (`probe*.log`, `af_probe*.log`, `bench_single_*`, `bench_multi_*`, `suite_*.log`, `soak*.log`), `logs/jug032/trf01_sondeo.txt`; semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - la simulación aún no es repetible del todo: entre pasadas cambian algunos números (fragmentos de EX-05, cuadros de STRAFE, la medida de FP-10), aunque ningún resultado. Queda otra fuente sin buscar (física o fragmentos);
  - si el destino está a menos de 0,75 m del compañero quieto, el rodeo admite pasarle a esa distancia;
  - las de JUG-032 (torso de `reload` que se mece, sin recarga táctica) y JUG-031.
- **Decisiones nuevas:** D215 y D216.
- **Próximo incremento concreto:** F2-6 (clips tácticos); después F4 (casa estática) y F5 (CQB básico).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-033.md`, `game/units/locomotion.gd` (`_try_detour`, `_detour_cost`, `_stationary_unit_near`), `project.godot` y `tests/suites/test_advance_flow.gd` (AF-03).

## Avance histórico — recargar andando (JUG-032, D214), 29/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-032 (F2-4) implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - un soldado que trota (o trota apuntando) y vacía el cargador recarga sin pararse: baja al paso (1,6 m/s) los 2,5 s de la recarga y luego vuelve a su marcha;
  - se ven las piernas andando (`walk_aim`, o el lateral o hacia atrás si dispara en marcha) y el torso con `reload` en la capa de torso, al punto de la recarga de la simulación; la cabeza no va a la culata;
  - esprintando no recarga: espera a aflojar.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (campo: mandar un azul trotando, mejor trotando apuntando con Mayús + clic, hacia los rojos; al vaciar el cargador disparando en marcha recarga sin pararse).
  - Capturas: `tools/capture_reload_walk.gd -- <carpeta existente> [A|B]`.
- **Implementado y validado:**
  - RLW-01…04 (`tests/suites/test_reload_walking.gd`), al trote y al trote apuntando: 2,50 s a 1,60 m/s, capa en 134/134 y 135/135 cuadros, cargador apartado 0,25 y 0,22 m, AimPose de 1,00 (control) a 0,00; esprintando espera y recarga al llegar;
  - capturas revisadas: `logs/jug032/reload/` (azul y rojo, de lado y de frente).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa sola `logs/jug032/suite.log`: 1692 correctas y 8 fallos: los 5 anteriores (ART6-02, ART2-04, SLG-02, ST-01, FP-10) y 3 de TRF-01 (choques en la línea del muro oeste, A-SOL-06 bloqueado, 5 de 6 en su puesto);
  - TRF-01 sondeado (`logs/jug032/trf01_sondeo.txt`): falla también con todo JUG-032 apagado (52 pares), y cambia entre pasadas iguales (7–9): no lo causa esta tarjeta. Pasaba en `logs/jug031/suite2.log`; queda abierto;
  - soak field de 10 min `logs/jug032/soak.log`: OK (297 DIVE, 0 errores, 0 huérfanos);
  - medidor de 100 soldados: 16,91 / 16,87 ms de mediana (`logs/jug032/bench_{1,2}.log`; JUG-031: 16,63 / 16,78).
- **Evidencia:** `logs/jug032/suite.log`, `soak.log`, `bench_*.log`, `trf01_sondeo.txt`, `reload/*.png`; semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - el torso de `reload` se mece algo con la cadera del paso;
  - no hay recarga táctica (con munición restante);
  - TRF-01 falla ahora siempre, con o sin JUG-032 (causa sin encontrar);
  - las de JUG-031 siguen (azul con 8 vértices parecidos, `lean_*_aim` y tendidos sin el arreglo del hombro, tenderse cuesta arriba).
- **Decisiones nuevas:** D214.
- **Próximo incremento concreto:** buscar la causa de TRF-01; después F2-6 (clips tácticos) y F4 (casa estática).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-032.md`, `game/combat/weapon_component.gd` (`movement_speed_limit`, `_try_start_reload`), `game/units/soldier_visual.gd` (`_update_reload_layer`, `_moving_reload`), `game/units/upper_body_layer.gd` (`seek_upper`), `tests/suites/test_reload_walking.gd` y `tests/suites/test_traffic.gd`.

## Avance histórico — desplazarse apuntando (JUG-031, D213) y espalda del rojo (JUG-030, D212), 29/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-031 (F2-3 completo) implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - espalda del rojo sin pico: 8 vértices de la chaqueta iban al 100 % a la cadera (D212, `tools/fix_stray_weights.py`);
  - trote apuntando (Mayús + clic) con un enemigo de lado o detrás: el soldado lo encara y anda de lado (`walk_aim_left` y `walk_aim_right`, 1,3 m/s) o hacia atrás (`walk_aim_back`, 1,0 m/s) disparando; de frente, 1,6 m/s;
  - al trote normal (clic), como antes: arco de ±70° (D116).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (laboratorio de posturas o campo: seleccionar un azul y Mayús + clic derecho por delante de un rojo, de lado o alejándose).
  - Capturas: `tools/capture_strafe.gd -- <carpeta existente> [lado|atras] [A|B]`.
- **Implementado y validado:**
  - la prueba de aceptación del plan (STRAFE-01): 5 m de lado con el cañón a ≤ 2,8° del blanco, clip lateral en todos los cuadros y sin giro de cadera; hacia atrás (STRAFE-02), 2,9°;
  - capturas revisadas: `logs/jug031/strafe/` (azul y rojo) y `logs/jug030/trot9` (espalda del rojo).
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores;
  - suite completa `logs/jug031/suite2.log`: 1674 correctas y 5 fallos, todos anteriores (ART6-02, ART2-04, SLG-02, ST-01 y FP-10);
  - en `logs/jug031/suite.log`, con el soak corriendo a la vez, también falló TRF-01 (choques en la línea del muro oeste). Solo y en la suite sin carga pasa: es intermitente bajo carga;
  - soak field de 10 min `logs/jug031/soak.log`: OK (317 DIVE, 0 errores, 0 huérfanos, 0 violaciones);
  - medidor de 100 soldados: 16,63 / 16,78 ms de mediana (`logs/jug031/bench_{1,2}.log`; JUG-030: 17,17 / 17,18).
- **Evidencia:** `logs/jug030/stray_weights.log`, `clearance39.log`, `import39.log`, `soles39.log`, `logs/jug031/apply_{blue,red}.log`, `suite.log`, `suite2.log`, `soak.log`, `bench_*.log`, `strafe/*.png`; semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - el paso lateral y hacia atrás solo aparecen trotando apuntando y disparando en marcha; agachado no hay;
  - TRF-01 intermitente con el equipo cargado;
  - el azul tiene 8 vértices parecidos junto a la cadera, sin fallo visible (no tocados);
  - `lean_*_aim` y los clips tendidos sin el arreglo del hombro;
  - tenderse cuesta arriba en 12° sigue abierto (JUG-029).
- **Decisiones nuevas:** D212 y D213.
- **Próximo incremento concreto:** F2-4, recargar andando (la capa de torso de D201 sobre las piernas de la marcha). Después, F2-6 (clips tácticos) y F4 (casa).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-031.md`, `game/combat/fire_control.gd` (`move_fire_pace`), `game/units/soldier_visual.gd` (`_walk_aim_clip`, `STEP_ANGLES`), `game/units/stride_twist.gd`, `tools/retarget_mocap.py` (`REBASE`), `tools/fix_stray_weights.py` y `tests/suites/test_aimed_strafe.gd`.

## Avance histórico — trote al hombro, trote apuntando, sin andar y fusil al hombro al apuntar (JUG-030, D211), 29/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-030 implementada sin verificar: falta la prueba del usuario.
- **Última entrega comprobada:**
  - clic derecho: trote a 3,5 m/s en low ready, culata en el hombro derecho y boca abajo (los dos bandos);
  - Mayús + clic derecho (o Mayús + doble clic): trote apuntando a 2,5 m/s con `trot_aim`, torso girado 18° y culata en el hombro;
  - doble clic: esprintar, sin cambios;
  - detrás de un compañero, en marcha: ni frena ni guardia alta; un grupo que sale amontonado afloja solo los primeros 4 s (opción C);
  - todas las animaciones de apuntar (de pie, andando, agachado, disparando y subiendo el arma) con la culata en el hombro derecho (`Shoulder`, `SHOULDER_POCKET`), y la cabeza baja a la culata (`AimPose`) en vez de traer el fusil al pecho.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (cualquier laboratorio; seleccionar y clic derecho, con o sin Mayús).
  - Aplicar clips: `sh logs/jug026/reapply.sh`, después `tools/export_rifle_clearance.py`, `--import` y `measure_clip_soles.gd --write`.
  - Capturas: `tools/capture_trot.gd -- <carpeta> [A|B]` (la carpeta debe existir) y `tools/capture_aim_head.gd -- <carpeta> --tag X`.
- **Implementado y validado:**
  - capturas revisadas: `logs/jug030/trot8` (trote y trote apuntando, los dos bandos) y `logs/jug030/aim/head_alto_*.png`;
  - ojo sobre la línea de mira: 0,009 m (azul) y 0,000 m (rojo);
  - fusil apuntando de pie: borde superior a 1,56 m (azul) y 1,72 m (rojo), despeja la pared de 1,3 m.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores (`logs/jug030/import38.log`);
  - suite completa `logs/jug030/suite6.log`: 1658 correctas y 5 fallos, todos anteriores (ART6-02, ART2-04, SLG-02, ST-01 y FP-10);
  - soak field de 10 min `logs/jug030/soak5.log`: OK (295 DIVE, 0 errores, 0 huérfanos, 0 violaciones);
  - medidor de 100 soldados: 17,17 / 17,18 ms de mediana (`logs/jug030/bench4_{1,2}.log`; antes del arreglo del hombro 17,17 / 17,12; JUG-029 16,35–16,94).
  - Un primer intento con la culata a la altura de la articulación bajó el fusil 13 cm y rompió 10 pruebas de tiro sobre pared (`suite4.log`); se corrigió subiendo el bolsillo 10 cm. WS-14 se reescribió para medir el clip muestreado (ver JUG-030).
- **Evidencia:** `logs/jug026/apply28_{blue,red}.log`, `logs/jug030/clearance38.log`, `import38.log`, `soles38.log`, `suite6.log`, `soak5.log`, `bench4_*.log`, `trot8/*.png`, `aim/head_alto_*.png`; semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - el rojo, trotando apuntando, muestra un pliegue del modelo en la espalda del hombro izquierdo;
  - no se tocaron `lean_*_aim` ni los clips tendidos;
  - `rifle_envelopes.json` (JUG-014) no se regenera con los clips; solo lo usan pruebas;
  - `aim_carry_speed` 2,5 cambia D177;
  - tenderse cuesta arriba en 12° sigue abierto (JUG-029).
- **Decisiones nuevas:** D211.
- **Próximo incremento concreto:** lo que pida el usuario tras probar; si no, F2-3 completo (moverse apuntando en 8 direcciones, «prueba del paso lateral apuntando»).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-030.md`, `tools/retarget_mocap.py` (`RifleHold`, `Shoulder`, `BUTT_AT_SHOULDER`, `SHOULDER_POCKET`), `game/units/aim_pose.gd`, `game/units/locomotion.gd`, `game/ai/march_discipline.gd` y `game/units/soldier_visual.gd`.

## Avance histórico — al suelo: lanzarse, tumbarse, levantarse y tendido según el terreno (JUG-029, D210), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-029 implementada; falta la prueba del usuario.
- **Última entrega comprobada:**
  - Z corriendo: se lanza en plancha (`prone_dive`);
  - Z andando: frena y se tiende (rodilla, mano en el suelo, tendido), sin que el nodo se mueva;
  - Z quieto: se tiende;
  - levantarse: lo mismo al revés, sin el salto de 23 cm al final;
  - tendido de través o cuesta abajo, el cuerpo sigue el suelo.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (cualquier laboratorio; seleccionar y pulsar Z).
  - Aplicar clips: `sh logs/jug026/reapply.sh`, después `tools/export_rifle_clearance.py`, `--import` y `measure_clip_soles.gd --write`.
  - Capturas: `tools/capture_prone_transitions.gd -- <carpeta> [A|B]`.
- **Implementado y validado:**
  - la cadera nunca sube al bajar (los dos clips, los dos bandos);
  - siempre hay un apoyo en el suelo al tumbarse;
  - inclinación de 12,0° en la rampa de 12° (FP-11);
  - capturas revisadas en los dos bandos.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores;
  - `test_dive`: 37 de 37;
  - suite completa `logs/jug029/suite29.log`: 1664 comprobaciones y 5 fallos, todos de antes: ART6-02, ART2-04, SLG-02, ST-01 y FP-10;
  - soak field de 10 min `logs/jug029/soak29.log`: OK (271 DIVE, 0 errores, 0 huérfanos, 0 violaciones);
  - medidor de 100 soldados: 16,94 / 16,50 / 16,35 ms (JUG-028: 16,59–16,68).
- **Evidencia:**
  - `logs/jug026/apply28_{blue,red}.log`, `clearance29.log`, `import29.log` y `soles29.log`;
  - `logs/jug029/capture.log`, `logs/jug029/cap/*.png`, `suite29.log`, `soak29.log` y `bench29_*.log`;
  - semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - cuesta arriba en 12° no se tiende: las cajas del fusil de la simulación son verticales (pendiente de decisión);
  - la rodilla de `crouch_transition` queda 15 cm sobre el suelo;
  - mano izquierda a 45 mm del guardamanos al final de `prone_dive` (azul);
  - levantarse a media caída cambia de clip sin fundido.
- **Decisiones nuevas:** D210.
- **Próximo incremento concreto:** el encargo diferido del usuario:
  - trote con el fusil al hombro derecho (el azul lo lleva al pecho);
  - sin frenar ni high ready al cruzarse con aliados;
  - solo dos marchas: trote en low ready, y trote apuntando (algo más lento).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-029.md`, `tools/retarget_mocap.py`, `game/units/posture.gd` y `game/units/soldier_visual.gd`.

## Avance histórico — brazos sin torcer, cuerpo a tierra rehecho y rodilla alta (JUG-028, D209), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-028 implementada, con verificación parcial: el usuario confirmó el cuerpo a tierra. Sigue JUG-029 (D210, en curso).
- **Última entrega comprobada:**
  - brazos de pie sin la muñeca retorcida;
  - tendido boca abajo en el suelo, en ángulo con la línea de tiro, la culata en el hombro derecho y las manos en sus agarres;
  - recarga tendida fuera del cuerpo;
  - de rodillas, la cadera a su altura de antes de D207.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (cualquier laboratorio).
  - Aplicar: `sh logs/jug026/reapply.sh`, después `tools/export_rifle_clearance.py`, `--import` y `measure_clip_soles.gd --write`.
  - Capturas: `tools/capture_prone_combat.gd -- <carpeta>` y `tools/capture_mocap.gd`.
- **Implementado y validado:**
  - mano–agarre 0 mm tendido (≤ 23 mm en la recarga azul; ≤ 4 mm en la familia comprimida);
  - fusil ≥ 0,09 m sobre el suelo;
  - capturas en el juego revisadas en los dos bandos.
- **Implementado sin validar:** la prueba del usuario de los brazos de pie.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores;
  - suite completa `logs/jug026/suite28.log`: 1658 comprobaciones y 5 fallos, todos de antes: ART6-02, ART2-04, SLG-02, ST-01 y FP-10. Ahora pasan OPT-02 y AF-01;
  - soak field de 10 min `logs/jug026/soak28.log`: OK (292 DIVE, 0 errores, 0 huérfanos, 0 violaciones);
  - medidor de 100 soldados: 16,59 / 16,63 / 16,68 ms (JUG-027: 16,18–16,46).
- **Evidencia:**
  - `logs/jug026/apply28_{blue,red}.log`, `restore28_*.log`, `clearance28.log`, `soles28.log`, `suite28.log` y `soak28.log`;
  - semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - ojo tendido de la simulación a 0,5 m; la cabeza dibujada queda más baja;
  - cuerpo tendido girado 20° respecto a la cápsula;
  - ST-01 y FP-10 siguen abiertas.
- **Decisiones nuevas:** D209.
- **Próximo incremento concreto:** JUG-029 (`docs/tareas/JUG-029.md`): tendido adaptado al terreno, tirarse corriendo, tumbarse andando y levantarse sin levitar. Después, el encargo diferido del usuario: trote con el fusil al hombro derecho, sin high ready ante aliados, y solo dos marchas (trote low ready y trote apuntando).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-028.md`, `docs/tareas/JUG-029.md`, `tools/retarget_mocap.py` y `game/units/soldier_visual.gd`.

## Avance histórico — fusil en las manos, trote apuntando, esprint y cuerpo a tierra (JUG-027, D208), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-027 implementada, con verificación parcial. Falta la prueba del usuario.
- **Última entrega comprobada:**
  - quieto, andando con el arma baja y apuntando, las dos manos van en el fusil;
  - al trote, el fusil va al hombro y lo barre ScanTwist;
  - esprintando (clip nuevo `sprint`), lo lleva en la mano derecha, boca abajo, y se balancea;
  - cuerpo a tierra, piernas abiertas: la izquierda estirada y la derecha recogida, apoyadas en el suelo.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (cualquier laboratorio).
  - Aplicar: `blender ... --python tools/retarget_mocap.py -- --restore <clips de APPLY y PRONE_CLIPS>` y después `-- --apply`.
  - Capturas: `tools/capture_mocap.gd -- <carpeta> <clip viejo> <clip nuevo> juego_azul|juego_rojo`. El fusil va en `Weapon`; vistas `lado`, `tres_cuartos`, `derecha` y `arriba`.
- **Implementado y validado:**
  - el agarre: la muñeca queda a 0 mm en `idle`, `aim` y `run`, a ≤ 0,6 mm en `walk_low` y a ≤ 14 mm en `sprint`;
  - piernas del tendido sin hundirse: lo más bajo queda a 0,018–0,044 m del suelo;
  - capturas revisadas en `logs/jug026/capture27/`.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores;
  - suite completa `logs/jug026/tests27.log`: 1658 comprobaciones y 8 fallos:
    - ahora pasan ART4-01 y ART6-01;
    - siguen ART6-02, ART2-04, OPT-02, SLG-02, ST-01 y FP-10, como en JUG-026;
    - AF-01 es intermitente: la suite `advance_flow` sola pasa 3 de 3;
  - soak field de 10 min `logs/jug026/soak_bench27.log`: OK (279 DIVE, 0 errores, 0 huérfanos, 0 violaciones);
  - medidor de 100 soldados: 16,46 / 16,22 / 16,18 ms.
- **Evidencia:**
  - `logs/jug026/apply27_{blue,red}.log`, `restore27_*.log`, `soles27.log`, `tests27.log`, `soak_bench27.log` y `capture27/`;
  - semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - el torso del tendido flota de antes (0,06–0,34 m);
  - al trote, `_carry` sigue en LOW;
  - la muñeca del esprint va algo doblada;
  - ST-01 y FP-10 siguen abiertas.
- **Decisiones nuevas:** D208.
- **Próximo incremento concreto:** la prueba del usuario; luego el torso del tendido apoyado en el suelo, ST-01 y FP-10.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-027.md`, `tools/retarget_mocap.py`, `game/units/soldier_visual.gd`.

## Avance histórico — andar, correr, agacharse y apuntar con captura de movimiento (JUG-026, D207), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-026 implementada, con verificación parcial: quedan fallos aceptados y regresiones medidas. Falta la prueba del usuario.
- **Última entrega comprobada:** los dos bandos andan, corren, están de pie, apuntan y se arrodillan con captura de movimiento real (Kevin Iglesias y CMU). Son 32 clips por bando; la simulación no cambia.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` (cualquier laboratorio).
  - Aplicar las capturas: `blender --background --factory-startup --python-exit-code 1 --python tools/retarget_mocap.py -- --apply`, o `--restore a,b`.
  - Comparar antes y ahora: `--resolution 1280x720 --script res://tools/capture_mocap.gd -- <carpeta> <clip> <clip> juego_azul|juego_rojo`.
  - Deslizamiento en la partida: `--headless --fixed-fps 60 --script res://tools/probe_slip.gd -- <m/s>`.
- **Implementado y validado:**
  - los clips nuevos, revisados en capturas: `logs/jug026/capture/`;
  - suela a ±4 mm en los ciclos y poses nuevos;
  - zancadas iguales en los dos bandos;
  - en la partida, el pie apoyado patina entre 0,11 y 0,19 m/s, sin sesgo;
  - REV-03 pasa (la familia comprimida conserva sus piernas);
  - FP-08: 3 mm.
- **Implementado sin validar:** la prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores;
  - suite completa `logs/jug026/tests.log`: 1657 comprobaciones y 8 fallos:
    - los de siempre: ART6-02 y ART2-04;
    - aceptados por el usuario: ART4-01 y ART6-01 (manos fuera del fusil);
    - regresiones: ST-01 (0,40 m/s frente a 0,23) y FP-10 (3,5 cm al bajar corriendo de un bordillo);
    - SLG-02: al límite de un paso;
    - OPT-02: prueba frágil;
  - soak field de 10 min `logs/jug026/soak.log`: OK (307 DIVE, 0 errores, 0 huérfanos);
  - medidor de 100 soldados: 16,34 / 16,47 / 16,57 ms (dentro del ruido).
- **Evidencia:** `logs/jug026/`:
  - `apply_*.json`, `strides_*.log`, `tests.log`, `soak.log`, `benchmark.log` y `capture/`;
  - semillas: soak 20261020 y medidor 20261026.
- **Limitaciones conocidas:**
  - **el fusil:** manos fuera de él en `walk_low`, `run`, `idle` y `aim`;
  - **la carrera es un trote:** a 6 m/s el ciclo va a 1,37×;
  - **clips sin captura:** asomos, tendido, heridos y la familia comprimida conservan sus piernas de antes;
  - **ST-01 y FP-10:** ver arriba;
  - **la física del fusil** se midió con los clips de antes;
  - **el pipeline:** rehacerlo desde `build_soldiers.py` deshace estos clips.
- **Decisiones nuevas:** D207.
- **Próximo incremento concreto:**
  - la prueba del usuario;
  - el agarre del fusil, a mano (usuario);
  - luego ST-01 y FP-10.
- **Punto de reanudación y archivos relevantes:**
  - `tools/retarget_mocap.py`, `tools/capture_mocap.gd`, `tools/probe_slip.gd`, `tools/measure_strides.py`, `tools/measure_clip_soles.gd`;
  - `game/units/soldier_visual.gd` (`STRIDE_SPEEDS`, `_sole_blend`), `content/definitions/characters/foot_soles.json`;
  - `assets/characters/backup_jug026_2026-10-28/`;
  - `docs/tareas/JUG-026.md`, `docs/CREDITOS.md`.

## Avance histórico — suelas, bordillos y ojo sobre la mira (JUG-025, D206); animaciones realistas en evaluación (JUG-026), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-025 verificada (falta la prueba del usuario). JUG-026 pendiente: el usuario tiene que elegir y descargar un paquete de captura de movimiento.
- **Última entrega comprobada:**
  - la suela ya no se mete en el suelo: en llano (los clips la hundían hasta 10 cm), en la rampa y al cruzar un bordillo de 4 cm;
  - al apuntar, el ojo queda sobre la mira (a 2–3 mm).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`.
  - Capturas: `--resolution 1280x720 --script res://tools/capture_soles.gd -- <carpeta> [--off]`.
  - Datos de las suelas: `--headless --script res://tools/measure_clip_soles.gd -- --write` (volver a ejecutarlo si cambian los clips).
- **Implementado y validado:**
  - `test_foot_plant` 12/0: FP-08/09/10 a 0,000 m (sin FootPlant: 0,106 / 0,122 / 0,105 m). La mutación sin el rayo de delante falla en FP-10. FP-02 mejora de 0,012 a 0,003 m;
  - `test_aim_pose` 12/0: el ojo, a 0,003 / 0,002 m de la mira;
  - capturas `logs/jug025/capture/` revisadas;
  - coste: 16,29 / 17,06 / 17,22 ms frente a 16,58 / 16,93 / 16,93 ms sin FootPlant (dentro del ruido).
- **Implementado sin validar:** prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - importación sin errores;
  - suite completa `logs/jug025/tests.log`: 1657 comprobaciones; solo fallan ART6-02 y ART2-04 (los de siempre);
  - soak field 10 min `logs/jug025/soak.log`: OK (296 DIVE, 0 errores, 0 huérfanos).
- **Limitaciones conocidas:**
  - sin rayos laterales;
  - escalones de más de ≈ 5 cm no se suben (cápsula);
  - un pie que flota no se baja;
  - la licencia de cualquier paquete de animaciones está por confirmar (JUG-026).
- **Decisiones nuevas:** D206 (revoca los aplazamientos 3 y 4 de D205).
- **Próximo incremento concreto:** JUG-026. Con el paquete elegido, prueba de retarget aislada (`BoneMap` + `SkeletonProfileHumanoid`) en una escena de laboratorio. Antes, decidir dónde va el fusil (en la mano o en el hueso `Weapon`).
- **Punto de reanudación y archivos relevantes:** `game/units/foot_plant.gd`, `game/units/aim_pose.gd`, `content/definitions/characters/foot_soles.json`, `tools/measure_clip_soles.gd`, `tests/suites/test_foot_plant.gd`, `docs/tareas/JUG-025.md`, `docs/tareas/JUG-026.md`.

## Avance histórico — rodilla, cabeza al apuntar y limitaciones (JUG-023/024, D204/D205), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-023 (rodilla y cabeza sobre la mira, D204) y JUG-024 (postura en pendiente y limitaciones, D205), verificadas; falta la prueba del usuario.
- **Última entrega comprobada:**
  - en la rampa, la rodilla se dobla solo hacia delante;
  - al apuntar, la cabeza queda erguida sobre la mira y el fusil sube al ojo, con las manos en él;
  - en la rampa un soldado puede agacharse y tumbarse (antes quedaba de pie: «sin espacio para el cuerpo al cambiar apoyo»).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`. Laboratorio de heridos (rampa al este) para la rodilla y la postura; cualquier tiroteo para la cabeza.
  - Capturas: `--resolution 1280x720 --script res://tools/capture_aim_head.gd -- <carpeta> [--off] [--stance crouched|prone]` y `res://tools/capture_kneel.gd -- <carpeta> [--off]`.
  - Suelas: `--headless --script res://tools/measure_clip_soles.gd -- azul|rojo`.
- **Implementado y validado:**
  - `test_foot_plant` 9/0: FP-06, 0 veces hacia atrás; FP-07, agachado y tendido en la rampa (la mutación sin el arreglo falla);
  - `test_aim_pose` 12/0: cara 55,7°/44,3° → 19,0°/19,1° bajo el cañón; ojo a ≈ 4 cm de la mira; manos 0,000 m; cañón igual;
  - suites de postura y de tendido sin fallos;
  - capturas `logs/jug023/capture/` y `logs/jug024/capture/` revisadas;
  - coste de AimPose dentro del ruido (24 apuntando: 3,25/3,38 frente a 3,34/3,13 ms; 100 soldados: 16,76/16,02/16,03 frente a 16,75/16,18/16,57 ms).
- **Implementado sin validar:** prueba del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa `logs/jug024/tests.log`: 1654 comprobaciones, 4 fallos. ART6-02 y ART2-04 son los de siempre. AF-01 es el intermitente de D200: su suite sola pasó 3 de 3 veces;
  - soak field 10 min `logs/jug024/soak.log`: OK (286 DIVE, 15 RCP, 0 violaciones, 0 errores, 0 huérfanos).
- **Limitaciones conocidas:**
  - los clips hunden la suela en llano (run 2,4 cm, pasos ≈ 1,5 cm, grip 5 cm, pickup 9 cm): medido y aplazado al pipeline de clips;
  - escalones y bordillos no se detectan (no existen aún en ningún mapa);
  - la cabeza baja viene de `calibrate_cheek`: AimPose lo corrige en presentación; el arreglo de fondo, al rehacer los clips;
  - el ojo queda a ≈ 4 cm de la mira, no encima.
- **Decisiones nuevas:** D204, D205.
- **Próximo incremento concreto:** IK de la mano de apoyo sobre el guardamanos (D149), luego el resto de F2-2.
- **Punto de reanudación y archivos relevantes:** `game/units/aim_pose.gd`, `game/units/foot_plant.gd`, `game/units/posture.gd`, `game/units/soldier_visual.gd`, `tests/suites/test_aim_pose.gd`, `tests/suites/test_foot_plant.gd`, `docs/tareas/JUG-023.md`, `docs/tareas/JUG-024.md`.

## Avance histórico — F2-5, pies al suelo real (JUG-022, D203), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-022 (pies al suelo real, D203) verificada; JUG-021 verificada; JUG-020 hecha, sin uso todavía.
- **Última entrega comprobada:** en la rampa, cada pie se apoya en el suelo real (`FootPlant`): rodilla doblada, cadera baja lo justo y suela inclinada con el suelo. En llano no se activa.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; verlo en el laboratorio de heridos (rampa al este). Capturas: `--resolution 1280x720 --script res://tools/capture_foot_plant.gd -- <carpeta> [--off]`. Coste en la rampa: `--headless --fixed-fps 60 --script res://tools/measure_foot_plant_cost.gd -- [--off]`.
- **Implementado y validado:**
  - `test_foot_plant` 5/0. Quieto de través, el error del pie pasa de 2,3 cm a 0. Subiendo, el apoyo queda a 1,2 cm del de llano (sin la IK, 5,4 cm).
  - Capturas `logs/jug022/capture/` revisadas.
  - Llano, 100 soldados (`ab2_*`): 16,93 / 16,23 / 16,69 ms con la IK frente a 17,27 / 16,33 / 16,80 ms sin ella (ruido).
  - Rampa, 30 soldados activos (`ramp_cost.log`): ≈ +0,6 ms quietos y +0,65–1,0 ms andando.
- **Implementado sin validar:** prueba del usuario en la rampa.
- **Pruebas ejecutadas y resultado:** suite `logs/jug022/suite.log` 1639 comprobaciones, solo fallan ART6-02 y ART2-04 (los de siempre); soak field 10 min `soak.log` OK (300 DIVE, 12 RCP, 0 violaciones, 0 errores, 0 huérfanos); importación sin errores.
- **Limitaciones conocidas:**
  - suelo bajo cada pie como plano, con un rayo cada 2 pasos: en cantos y escalones hay retraso;
  - rodillas y manos de las poses de rodillas no se apoyan;
  - no corrige los defectos de los clips en llano;
  - activo cuesta ≈ 20–30 µs por soldado (solo si mide ≥ 60 px en pantalla).
- **Decisiones nuevas:** D203.
- **Próximo incremento concreto:** IK de la mano de apoyo sobre el guardamanos (D149), luego F2-2 (apuntado procedural).
- **Punto de reanudación y archivos relevantes:** `game/units/foot_plant.gd`, `game/units/soldier_visual.gd`, `tests/suites/test_foot_plant.gd`, `docs/tareas/JUG-022.md`.

## Avance histórico — F2-3, piernas hacia la marcha (JUG-021, D202), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-020 (capa de torso, D201) hecha y sin uso todavía; JUG-021 (piernas hacia la marcha, D202) implementada y probada.
- **Última entrega comprobada:** disparando en marcha, la cadera y las piernas se giran hacia donde camina y el torso sigue al blanco (`StrideTwist`): el pie apoyado pasa de patinar 0,89 a 0,19 m/s y el fusil apunta igual.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; capturas `--resolution 1280x720 --script res://tools/capture_stride_twist.gd -- <carpeta> [--off]`.
- **Implementado y validado:** `test_stride_twist` 6/0; capturas `logs/jug021/capture/` revisadas; coste ≈ +0,14 ms con 100 soldados (`logs/jug021/hab3_*`).
- **Implementado sin validar:** prueba del usuario (verlo de cerca disparando en marcha).
- **Pruebas ejecutadas y resultado:** suite `logs/jug021/suite.log` 1635 comprobaciones, solo fallan ART6-02 y ART2-04 (los de siempre); soak field 10 min `soak.log` OK (301 DIVE, 0 errores, 0 huérfanos).
- **Limitaciones conocidas:** sin paso lateral puro ni hacia atrás apuntando (la simulación no lo usa hasta F5); girado más de 45° la cintura gira mucho; ráfagas de decisiones al empezar el combate (D200).
- **Decisiones nuevas:** D202.
- **Próximo incremento concreto:** F2-2 (apuntado procedural de columna y cabeza hacia el punto de mira, `LookAtModifier3D`/`AimModifier3D`) o F2-4 (recargar andando con la capa de torso).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-021.md`, `game/units/stride_twist.gd`, `tests/suites/test_stride_twist.gd`.

## Avance histórico — picos corregidos (D200) y F2-1 en curso (JUG-020, D201), 28/10/2026

- **Hito y tarjeta activos:** F2 (D192). JUG-020 (F2-1, capa de torso) en curso: implementada y probada; falta usarla en la conducta (F2-3).
- **Última entrega comprobada:** picos de JUG-019 corregidos (D200): eco del registro en su hilo (`LogEcho`), `SquadPanel` sin rehacer renglones al morir alguien, medidor que cuenta todos los servicios (`--spikes`, `--freeze-animation` arreglado). Con dibujado, mediana 16,03 ms (antes 16,45); pasos de 30 ms o más 21–30 → 4–5 de 1800. Capa de torso `UpperBodyLayer` conectada a `SoldierVisual`, apagada por defecto (D201).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`.
- **Implementado y validado:** D200 (suite `logs/jug019/fix/suite.log` 1616 con los 2 de siempre + AF-01 intermitente; soak OK); UBL-01…03 en azul y rojo (`test_upper_body_layer`); coste con la capa apagada nulo (`logs/jug020/render_*`), encendida en los 100 ≈ +0,85 ms (`render_layer_*`).
- **Implementado sin validar:** prueba del usuario de JUG-019 (fluidez, minimapa, aspecto).
- **Pruebas ejecutadas y resultado:** con la capa conectada, suite `logs/jug020/suite.log` 1630 comprobaciones: fallan ART6-02 y ART2-04 (los de siempre, pasan a F2-5) y AF-01 (falló igual en las dos suites de hoy y en `logs/jug019/suite_final.log`, antes de estos cambios; aislada pasa 2/2, `af_1/2.log`: intermitente que depende del orden, posiblemente la evitación asíncrona, ver «repetibilidad»); soak field 10 min `soak.log` OK (286 DIVE, 0 errores, 0 huérfanos).
- **Limitaciones conocidas:** ráfagas de decisiones de cobertura y búsqueda de contacto al empezar el combate (15–40 ms en 4–5 pasos); p95 con dibujado ≈ 20,5 ms; la capa de torso aún no se usa.
- **Decisiones nuevas:** D200, D201.
- **Próximo incremento concreto:** F2-3 en JUG-020 o tarjeta siguiente: andar de lado y hacia atrás apuntando (piernas del paso, torso `aim` con la capa), con la prueba del paso lateral de 5 m de §4.3.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-020.md`, `game/units/upper_body_layer.gd`, `game/units/soldier_visual.gd` (`_advance_animation`), `tests/suites/test_upper_body_layer.gd`.

## Avance histórico — JUG-019 verificada (D199), 28/10/2026

- **Hito y tarjeta activos:** JUG-019 verificada. Siguiente según D192: F2.
- **Última entrega comprobada:** 100 soldados con dibujado a mediana 16,45 ms por paso (objetivo ≤ 16,7). Último paso: minimapa por capas y MultiMesh, animación a 15 Hz fuera de la vista, CoverDebugView más barato (D199).
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`.
- **Implementado y validado:** suite 1611/2 de siempre; soak field 10 min OK.
- **Implementado sin validar:** prueba del usuario (fluidez, minimapa, cámara, aspecto de soldados y fusiles).
- **Pruebas ejecutadas y resultado:** `logs/jug019/accept_render_1..5.log`, `suite_accept.log`, `soak_accept.log`.
- **Limitaciones conocidas:** margen corto; picos p95 ≈ 22 ms.
- **Decisiones nuevas:** D199.
- **Próximo incremento concreto:** prueba del usuario; luego F2.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-019.md`.

## Avance histórico — agentes de rendimiento y fusiles (D197, D198), 28/10/2026

- **Hito y tarjeta activos:** JUG-019, abierta.
- **Última entrega comprobada:** simulación optimizada sin cambiar decisiones (D197, `test_sim_equivalence`) y fusiles con un material (D198, geometría idéntica). Hechos por agentes (`.claude/agents/`) y verificados por el agente principal.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`.
- **Implementado y validado:** suite 1607 comprobaciones, 2 fallos de siempre (`logs/jug019/suite_joint.log`); soak field 10 min OK (`soak_joint.log`).
- **Implementado sin validar:** prueba del usuario.
- **Pruebas ejecutadas y resultado:** con dibujado 19,11 / 19,15 / 19,70 ms (mediana 19,15; antes 20,72); sin ventana 14,62 / 14,46 / 14,47 (`joint_*.log`).
- **Limitaciones conocidas:** faltan ≈ 2,5 ms para 60 cuadros/s con dibujado.
- **Decisiones nuevas:** D197, D198.
- **Próximo incremento concreto:** agente de gráficos (sombras, LOD, coste con ventana).
- **Punto de reanudación y archivos relevantes:** `docs/REANUDAR.md`, `docs/tareas/JUG-019.md`.

## Avance histórico — cuerpos optimizados en Blender (D196), 28/10/2026

- **Hito y tarjeta activos:** JUG-019, abierta.
- **Última entrega comprobada:** soldados con un solo material (atlas de 2048) y ≈ 10 % menos triángulos, sin defectos visibles en las capturas comparadas. Originales respaldados en `assets/characters/backup_original_2026-10-28/`.
- **Versión / renderer / backend:** Godot 4.7.2 / Forward+ / Jolt; Blender 5.2.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`. Regenerar: `blender --background --factory-startup --python-exit-code 1 --python tools/optimize_soldier_meshes.py` y dos importaciones de Godot.
- **Implementado y validado:** atlas y reducción protegida; capturas `logs/jug019/capture/atlas`, `v_free70`, `poses_new`.
- **Implementado sin validar:** prueba del usuario.
- **Pruebas ejecutadas y resultado:** suite 1596/2 de siempre; soak field 10 min OK; con dibujado mediana 20,72 ms (antes 24,7).
- **Limitaciones conocidas:** faltan ≈ 4 ms para 60 cuadros/s con dibujado; sin ventana la simulación sola ronda 16,6 ms.
- **Decisiones nuevas:** D196. Agentes especialistas definidos en `.claude/agents/` (pedido del usuario).
- **Próximo incremento concreto:** atlas de los fusiles (sin cambiar geometría); percepción y FireControl.
- **Punto de reanudación y archivos relevantes:** `tools/optimize_soldier_meshes.py`, `docs/tareas/JUG-019.md`, `assets/characters/README.md`.

## Avance histórico — cámara en perspectiva (D195) dentro de JUG-019, 28/10/2026

- **Hito y tarjeta activos:** JUG-019 (D192), abierta.
- **Última entrega comprobada:** cámara táctica con perspectiva estilo RTS de escuadras, a pedido del usuario: rueda de 12 a 75 m (por defecto 34 m; un soldado mide ≈ 60 px a 1600×900), al acercar se inclina de 60° a 42°. WASD, Q/E y el minimapa funcionan igual.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`. Capturas: `--resolution 1600x900 --path . --script res://tools/capture_camera.gd -- <carpeta>`.
- **Implementado y validado:** CAM-01/02 (`test_lab_movement`); pruebas de órdenes, selección y asomo usan `LabHarness.overview_camera()` (la vista de conjunto anterior); revisión de las capturas `logs/jug019/capture/camera_*.png`.
- **Implementado sin validar:** prueba del usuario de la cámara nueva (distancias e inclinación son una primera elección).
- **Pruebas ejecutadas y resultado:** suite 1596 comprobaciones, 2 fallos de siempre (`suite_cam_2.log`); soak field 10 min OK, 0 errores, 0 huérfanos (`soak_cam.log`). Rendimiento con dibujado: 24,7 ms a 34 m y 24,5 a 75 m: la cámara no cambia el coste. Diagnóstico `--one-surface`: 20,6 ms.
- **Limitaciones conocidas:** sigue sin llegarse a 60 cuadros/s con dibujado. Herramientas de captura antiguas siguen en ortográfica (`use_orthographic`).
- **Decisiones nuevas:** D195.
- **Próximo incremento concreto:** atlas de texturas por modelo (una superficie por soldado, ≈ −4 ms medido).
- **Punto de reanudación y archivos relevantes:** `game/ui/tactical_camera.gd`, `docs/tareas/JUG-019.md`, `tools/benchmark_units.gd` (`--camera-distance`, `--one-surface`).

## Avance histórico — JUG-019 rendimiento con dibujado (dos pasos), 28/10/2026

- **Hito y tarjeta activos:** JUG-019 (D192), abierta. Dos pasos verificados (D194).
- **Última entrega comprobada:** (1) las piezas del cuerpo de cada modelo se unen en una sola malla compartida (`SkinnedMeshMerger`); (2) los soldados que miden menos de 60 px en pantalla se animan a 30 Hz, en cuadros alternos. Solo presentación; el aspecto no cambia (17 píxeles de 921 600).
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt. Medición con ventana 1600×900, RTX 3070 Ti, `--disable-vsync --fixed-fps 60`.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`. Medidor: `--disable-vsync --fixed-fps 60 --resolution 1600x900 --path . --script res://tools/benchmark_units.gd -- --units 100 --seconds 30 --seed 20261026` (sin `--headless` para medir el dibujado).
- **Implementado y validado:** PERF-01…05; `test_merged_body` 17/0.
- **Implementado sin validar:** prueba del usuario (que se vea igual y más fluido con 100 soldados).
- **Pruebas ejecutadas y resultado:** suite completa 1592 comprobaciones, 2 fallos de siempre (ART6-02, ART2-04; `logs/jug019/suite_final_3.log`). Una corrida anterior dio además AF-01 (intermitente; aislada 3/3). Soak field 10 min OK. Con dibujado: mediana 28,18 → **24,81 ms** por paso. Sin ventana: 18,46 → **16,58 ms**.
- **Evidencia:** `logs/jug019/` (`ab_*`, `lod_clean_*`, `headless_*`, `suite_final*`, `soak_field_final.log`, `merged_body_3.log`, `capture/`).
- **Limitaciones conocidas:** con dibujado todavía no se llega a 60 cuadros/s (faltan ≈ 8 ms). Las suites que miden animación cuadro a cuadro declaran `full_rate_animation`. Al salir, la suite a veces imprime avisos de objetos sin liberar (ya pasaba en JUG-004).
- **Decisiones nuevas:** D194.
- **Próximo incremento concreto:** JUG-019 paso 3: menos consultas físicas en percepción y FireControl sin cambiar la frecuencia de decisión; luego atlas de texturas.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-019.md` («Lo que queda»), `game/units/skinned_mesh_merger.gd`, `game/units/soldier_visual.gd`, `tools/benchmark_units.gd`.

## Avance histórico — revisión del trabajo de GPT y JUG-018 retroceso, 28/10/2026

- **Hito y tarjeta activos:** F1 cerrada con JUG-018 (D192). Siguiente: JUG-019, rendimiento medido también con dibujado.
- **Revisión de JUG-005…017 (hechas por otro agente):** suite repetida por Claude, 1560/2 como decía. Rendimiento medido por Claude: 18,34 y 18,23 ms/paso (100 soldados), por encima de 16,67. Reordenación aprobada por el usuario (D192): cerrar F1, rendimiento con dibujado, F2 y luego casa y CQB. Prueba del usuario: «anda bien».
- **Última entrega comprobada:** retroceso (D193). El fuego sostenido de pie se abre hasta ×1,6; agachado y tendido casi no acumula; se recupera en menos de 1 s. Atacando a más de 25 m el soldado espera a que baje el retroceso (fuego controlado). El HUD dice «retroceso ×N».
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; todo headless.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`, campo principal. Prueba: `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_recoil`.
- **Implementado y validado:** RCL-01…06 (17/0); M2-3 ajustada a fuego controlado.
- **Implementado sin validar:** prueba del usuario del retroceso.
- **Pruebas ejecutadas y resultado:** suite 1576 comprobaciones, 2 fallos de siempre (ART6-02, ART2-04); soak field 10 min OK (6920 disparos, 173 bajas, 0 violaciones/errores/huérfanos); 100 soldados 18,68 / 18,21 / 18,46 ms/paso (sin cambio apreciable).
- **Evidencia:** `logs/review_gpt/`, `logs/jug018/`.
- **Limitaciones conocidas:** sin patada visual del arma (F2-2); rendimiento sigue por encima de 16,67 ms/paso y sin medir con dibujado; los dos defectos visuales pasan a F2.
- **Decisiones nuevas:** D192 (reordenación), D193 (retroceso y fuego controlado).
- **Próximo incremento concreto:** JUG-019: medir con dibujado y atacar lo que más pesa (física de soldados ~5,8 ms/paso, SoldierVisual ~4 ms/cuadro, percepción ~2,6 ms/paso).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-018.md`; WeaponDefinition, WeaponComponent, FireControl, HUD; `tests/suites/test_recoil.gd`.

## Avance histórico — JUG-017, 28/10/2026

- **Hito y tarjeta activos:** JUG-017 verificada funcionalmente; presupuesto de rendimiento pendiente. F1/F1-4 abiertos.
- **Última entrega comprobada:** menor trabajo de creación de consultas físicas en fuego, vigilancia de compañeros y espacio personal del campo integrado. Mismas reglas y activos.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ configurado / Jolt. Esta validación y mediciones son headless.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`, primer botón campo integrado. 6/7 soldados de prueba. Regresión: `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_query_reuse`.
- **Implementado y validado:** reutilización por instancia de parámetros/formas en FireControl, ScanSweep y Locomotion; cada llamada consulta mundo actual. Dimensiones exactas, frecuencia, filtros y límites conservados. QR 13/0 comprueba tamaño/giro/posición, aislamiento entre observadores, velocidad/delta y retirada de compañero.
- **Implementado sin validar:** presupuesto 18,1 ms no alcanzado; no 60 FPS gráficos comprobados ni revisión visual nueva (sin cambios de presentación).
- **Pruebas ejecutadas y resultado:** integral 1560 comprobaciones/2 fallos visuales anteriores ART6-02 RCP y ART2-04 cadera. Sin errores/avisos durante suites; mismas fugas al cierre 13 DummyMesh/39 CanvasItem/390 ObjectDB/19 recursos. Import/smoke pasan. Resistencia field 10 min: 5937 disparos, 158 bajas, 442 órdenes aleatorias, 17 RCP, 34 tratamientos, 282 DIVE; cero errores/huérfanos/violaciones.
- **Evidencia (comando, escena, versión, semilla/configuración y log):** logs/jug017/LEEME.md, before_1/2/3 y after_1/2/3 aislados, profiles diagnósticos, query_final, suite, soak, import, smoke y manifiestos. Benchmark 100 soldados/100 volúmenes, 30 s, semilla 20261026; soak semilla 20261020.
- **Limitaciones conocidas:** medianas antes 20,11 ms (20,10/20,11/20,42), después 19,59 (19,59/20,37/19,59); reducción observada 0,52 ms, muestras solapadas y desenlaces variables, no atribución causal exacta. Quedan 1,49 ms sobre 18,1. Referencia histórica JUG-016 19,17 pertenece a otra sesión. Límites de apoyo/DIVE/preflight estático de JUG-016 y defectos visuales anteriores siguen abiertos.
- **Decisiones nuevas:** D191 reutilizar objetos de consulta por componente, sin cache de resultados ni formas mutables compartidas.
- **Próximo incremento concreto:** afinar perfil interno de percepción y preparación de arma para seguir recuperando margen; después apoyos/cadera normales como mejora visible. RCP independiente.
- **Punto de reanudación y archivos relevantes:** docs/tareas/JUG-017.md; tools/profile_unit_components.gd; FireControl, ScanSweep, Locomotion; test_query_reuse. Sin commits. No repetir pruebas sin nuevo cambio o motivo.

## Avance histórico — JUG-016, 27/10/2026

- **Hito y tarjeta activos:** JUG-016 verificada funcionalmente con límites visuales y rendimiento pendientes. F1/F1-4 abiertos; deuda de rendimiento.
- **Última entrega comprobada:** pose y encare recogidos tendidos por bando, transiciones recogidas, preflight corporal/fusil y progreso autoritativo en campo integrado. Sin otro laboratorio público.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Jolt / Forward+ Vulkan RTX 3070 Ti; Blender 5.2.2 LTS d13f752e3b9c.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; primer botón campo integrado. 6/7 pruebas inmortales; doble clic correr, Z al alcanzar velocidad para tenderse. Pruebas: `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_prone`; capturas con tools/capture_prone_clearance.gd.
- **Implementado y validado:** objetivos tendido/apoyo/visuales/tendido previo 79/0; PostureInterrupt 24/0, Lean 54/0, integrada 30/0, DIVE 35/0. Rechazo por techo/cuerpo/recorrido, sin deslizarse; recuperación de la misma marcha al despejar o BLOCKED a los 3 s simulados; pausa y muerte. Ataque en curso tampoco conserva encare falso desde transición recogida. Cuatro clips nuevos por modelo, 73 acciones; 69 previas/curvas exactas, rig/mallas/weights y fusiles independientes preservados. Godot confirma contención entre claves y ciclos, peor muñeca ≈7 mm azul/3 mm rojo, dentro de 3 cm (objetivo ideal 2 mm no alcanzado en todos).
- **Implementado sin validar:** No hay aceptación total de F1/F1-4 ni de sus límites visuales/rendimiento. No 60 FPS gráficos ni presupuesto 18,1 alcanzados. Preflight solo sobre mundo estático existente; no solver corporal articulado ni validación de terreno cambiado después de aceptar.
- **Pruebas ejecutadas y resultado:** Integral final congelada: 1548 comprobaciones / 2 fallos anteriores (ART6-02 RCP, ART2-04 cadera). Sin errores/avisos durante suites; cierre conserva 13 DummyMesh / 39 CanvasItem / 390 ObjectDB / 19 recursos previos. Resistencia field 10 min / semilla 20261020: 6599 disparos, 166 bajas, 482 órdenes aleatorias, 20 asomos, 11 RCP, 34 tratamientos y 285 DIVE, cero errores/huérfanos/violaciones. Import, smoke y once capturas revisadas: salida 0 y stderr vacío. Runtime/activos iguales al manifiesto de esa ejecución. Ver logs/jug016/LEEME.md. Nuevos clips recogidos estabilizan apoyo de malla a 2 mm en muestras Blender; encare devuelve al cuerpo aimed anterior. Exportación de fases corregida incluyendo frame 0: 28 perfiles/420 muestras por modelo; rodilla en subintervalo real, sin levantarse de más antes de agacharse.
- **Evidencia (comando, escena, versión, semilla/configuración y log):** logs/jug016, source_manifest.json, preservation.json, métricas Blender, import_close/smoke_close/suite_close/soak_close/capture_close, tres benchmark_final y once PNG. Respaldo anterior excluido de importación. No confundir diagnósticos fallidos con aceptación.
- **Limitaciones conocidas:** 100 efectivos / 100 volúmenes activos, 30 s / semilla 20261026, tres ejecuciones aisladas 19,75 / 18,87 / 19,17 ms; mediana 19,17, +1,07 sobre referencia acumulada 18,1. Sin dibujado ni atribución causal; rendimiento pendiente. Clips normales anteriores mantienen defectos de apoyo/cadera y RCP; no se reescribieron 69 clips. DIVE conserva lanzamiento/clip/movimiento anterior. Sin gateo ni recarga por capas; cápsula no es cuerpo articulado.
- **Decisiones nuevas:** D188 cuatro clips y preservación; D189 preflight, espera y timeout; D190 correspondencia frame cero/tiempo y progreso de apoyo.
- **Próximo incremento concreto:** reducir coste con 100 volúmenes activos mediante perfil aislado y después corregir apoyos/cadera de poses normales con datos compartidos; RCP sigue como defecto visual independiente. No abrir otro laboratorio público ni cerrar F1-4 por esta tarjeta.
- **Punto de reanudación y archivos relevantes:** docs/tareas/JUG-016.md; tools/build_prone_compressed.py, export_rifle_clearance.py; Posture, WeaponComponent, RifleEnvelope, SoldierVisual; test_prone_clearance/test_prone_compact_visual y capture_prone_clearance. Pipeline actualizado en assets/characters/README.md; sin commits.

## Avance histórico — JUG-015, 27/10/2026

- **Hito y tarjeta activos:** JUG-015 verificada funcionalmente; presupuesto de rendimiento pendiente. F1/F1-4 completos siguen abiertos.
- **Última entrega comprobada:** campo principal integrado con espacio real del fusil, cobertura/asomo/recarga/posturas y todas las IA activas; cuatro mapas públicos crean soldados con las mismas reglas de arma. Ensayos aislados declaran ayudas y el médico sus 99 cargas.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ Vulkan RTX 3070 Ti / Jolt. Fuentes Blender 5.2.2 LTS d13f752e3b9c, sin cambios de assets en este incremento.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; menú → **Jugar campo principal integrado** (`content/maps/labs/lab_field.tscn`). 1/2 soldados normales, 6/7 pruebas inmortales, Tab bando. Clic derecho junto a pared: cubrirse; doble clic: correr; Mayús + doble clic: andar táctico.
- **Implementado y validado:** seis piezas medidas por perfil, encare/asomo por fases, recarga con espera/retorno/giro y reinicio al cambiar apoyo. Consulta contra mundo sin huesos ni adelanto de balas. Apartamiento de superficies 0,8 m por contacto real del cargador; último tramo de puntos de paso con colisión/espacio personal y margen numérico 1 mm. INT 30/0; asomo 54/0; posturas 58/0; arma 69/0. Regresiones de cobertura 34/0, avance 29/0, tráfico 19/0, inercia 11/0 y movimiento 30/0. Nueve capturas revisadas; menú legible. Seis archivos GLB/Blender idénticos a JUG-014 por SHA256.
- **Implementado sin validar:** presupuesto 18,1 ms no alcanzado; no 60 FPS gráficos comprobados. Recogida tendida y capas de recarga en marcha siguen pendientes, no forman parte de lo entregado.
- **Pruebas ejecutadas y resultado:** import/smoke sin errores, resistencia final field 10 min simulados / semilla 20261020: 6737 disparos, 187 bajas, 465 órdenes aleatorias, 16 asomos, 17 RCP, 41 tratamientos y 285 DIVE; 0 errores, huérfanos y violaciones. Integral congelada: 1486 comprobaciones / 3 fallos (ART6-02, ART2-04 anteriores y SIG-03c sin coincidencia de solicitudes). Se corrigió solo la preparación de SIG-03c: suite específica final 22/0, sin modificar runtime después de integral/resistencia. Sin repetir integral tras ese ajuste de fixture. Avisos de cierre anteriores: 13 DummyMesh / 39 CanvasItem / 390 ObjectDB / 19 recursos; sin errores durante suites. Resultados completos en logs/jug015/LEEME.md.
- **Evidencia (comando, escena, versión, semilla/configuración y log):** `logs/jug015/LEEME.md`, suite_close, soak_close, import_close, smoke_close, capture_close y nueve PNG; manifiestos de fuentes/validación y asset_preservation.json. Respaldo anterior y diagnósticos excluidos de importación.
- **Limitaciones conocidas:** 100 efectivos / 100 volúmenes, 30 s / semilla 20261026, tres ejecuciones aisladas: 17,99 / 18,26 / 18,38 ms; mediana 18,26, supera referencia acumulada 18,1 por 0,16 ms. Sin dibujado, sin atribución causal de ganancia. ART6-02 manos de RCP altas y ART2-04 cadera tendida desplazada permanecen anteriores. Sin solver rígido del arma, contacto contra compañeros, adaptación a techo ni nueva pose comprimida tendida.
- **Decisiones nuevas:** D184 reglas comunes/piezas/fases; D185 recarga y escritores; D186 apartamiento de cobertura; D187 cierre de puntos de paso y margen numérico.
- **Próximo incremento concreto:** resolver pose recogida tendida y coherencia física/visual de transiciones suelo/rodilla/de pie en campo integrado. Antes de exigir 100 efectivos a 60 Hz, abordar deuda de coste con perfil aislado; no inventar más laboratorios como sustituto de integrar.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-015.md`, RifleEnvelope/WeaponComponent/FireControl/PeekController/PostureController/Locomotion, `tools/export_rifle_clearance.py`, rifle_clearance.json, test_integrated_gameplay y capture_integrated_gameplay. Pipeline en assets/characters/README.md. Sin commits.

## Avance histórico — JUG-014, 27/10/2026

- **Hito y tarjeta activos:** JUG-014 verificada en laboratorio: los tres puntos pedidos (calibración, pose recogida propia y movimiento por obstáculos). F1/F1-4 completos siguen abiertos.
- **Última entrega comprobada:** envolventes de los fusiles reales azul/rojo y recorrido de encare; cinco clips nuevos por modelo, manos coherentes de pie/andando/de rodillas; puerta de 1 m, aproximación y giro junto al muro sin penetración visible en la matriz, vuelta al encare de 25 ticks e inercia conservada. Solo se activa en laboratorio de espacio del cañón.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ RTX 3070 Ti / Jolt; fuentes Blender 5.2.2 LTS d13f752e3b9c.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; menú → laboratorio de espacio del cañón (`content/maps/labs/lab_weapon_space.tscn`). Azul/rojo normales 1/2, vida infinita 6/7. Pruebas: `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_weapon_clearance_motion`; también `test_weapon_space` y `test_rifle_envelope_visual`.
- **Implementado y validado:** 67 comprobaciones específicas (WS 16/0, WCM 20/0, REV 31/0). Diez tiempos por clip en Godot, incluidos tiempos entre claves; peor separación de muñeca ≈1,9 mm. Seis ciclos cerrados con diferencia de matrices 0; marcha azul 1,622/rojo 1,620 m/s. 64 acciones previas por modelo, mallas y bind pose preservados con error 0; GLB de fusiles idénticos byte a byte. Navegación local 0,35 m/0,05 m hace transitable la puerta sin cambiar cuerpo ni hueco. Import/smoke y ocho capturas revisadas, salidas 0/stderr vacío.
- **Implementado sin validar:** extensión a otros mapas, combinación completa con asomo/recarga/transiciones de cuerpo y recogida específica tendida pendientes. No hay solver rígido de arma, contacto contra compañeros ni adaptación de pose a techos bajos. 60 FPS gráficos y 100 consultas activas no comprobados.
- **Pruebas ejecutadas y resultado:** suite inicial 1455/3: dos fallos visuales anteriores y TRF-04 atasco 1,2 s; tráfico aislado 19/0, repetición integral 1455/2 con atasco 0,1 s. Ambas sin errores/avisos durante suites; avisos de cierre previos conservados. Resistencia weapon_space: 10 min/112 DIVE/1157 disparos, cero errores/huérfanos/violaciones. 100 efectivos normales, 30 s/semilla 20261026, ejecución aislada: 17,04 ms/paso, bajo 18,1 acumulados; una muestra, comparación histórica no causal y sin dibujado. Medición anterior superpuesta descartada.
- **Evidencia (comando, escena, versión, semilla/configuración y log):** `logs/jug014/LEEME.md`, JSON Blender por bando, `preservation.json`, `loops.json`, logs de suite/import/smoke/resistencia/benchmark y ocho PNG en `capture/`. Manifiesto de fuentes y validación en la misma carpeta; respaldo anterior excluido de importación.
- **Limitaciones conocidas:** ART6-02 manos de RCP altas y ART2-04 cadera tendida desplazada siguen anteriores y abiertos; TRF-04 intermitente observado en la primera integral, sin reproducir aislado ni en repetición. No se relajaron criterios ni se tocó el sistema de tráfico. Cajas conservadoras para este laboratorio plano, no colisión rígida general del fusil.
- **Decisiones nuevas:** D182 (volumen medido/pose propia, sustituye parte provisional de D181) y D183 (navegación local del paso estrecho).
- **Próximo incremento concreto:** integrar recogida con asomo, recarga y transiciones de postura en este laboratorio; definir recogida tendida y obstáculos altos/bajos antes de habilitarla en mapas generales.
- **Punto de reanudación y archivos relevantes:** tarjeta `docs/tareas/JUG-014.md`, `tools/build_compressed_pose.py`, `game/combat/rifle_envelope.gd`, JSON de envolventes, WeaponComponent/SoldierVisual, escena y matrices de prueba. Pipeline de regeneración en `assets/characters/README.md`. No se crearon commits.

## Avance histórico — JUG-012 y JUG-013, 27/10/2026

- **Hito y tarjeta activos:** JUG-012 verificada (vida infinita de prueba) y JUG-013 verificada como primer laboratorio de cañón/recogida. F1/F1-4 abiertos.
- **Última entrega comprobada:** herramientas Prueba azul/rojo 6/7 con vida infinita por instancia y HUD; conserva IA, supresión, impactos y munición. Nuevo laboratorio de espacio del cañón desde menú; esfera barrida contra mundo solicita COMPRESSED, limita marcha y bloquea disparo incluso directo. Retorno paga encare; histéresis y solapamiento inicial comprobados. Solo el nuevo mapa lo activa.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ RTX 3070 Ti / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; menú → laboratorio de espacio del cañón; pruebas con `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_invulnerable_tools` o `test_weapon_space`.
- **Implementado y validado:** matriz INV 20/0 y WS ampliada 16/0; clics reales de ambos botones y Esc correctos; import/smoke/capturas salida 0/stderr vacío. Revisadas herramientas y recogida/bloqueado frente a libre/encarado. Nuevo laboratorio final 10 min/112 DIVE y 1231 disparos con invariantes añadidos, cero errores/huérfanos/violaciones; campo existente 10 min/316 DIVE, también cero. Fuga de escena heredada corregida usando escena independiente, target WS stderr vacío.
- **Implementado sin validar:** pose comprimida definitiva/IK, calibración con cada modelo y activación general pendientes; 60 FPS con gráficos no comprobados.
- **Pruebas ejecutadas y resultado:** suite final 1403/2 defectos visuales anteriores, sin errores/avisos durante suites; avisos previos al cerrar. Inicial 1403/3 incluía test_boot obsoleto, actualizado y revalidado 12/0. Resistencia seleccionada: weapon_space final 10 min/112 DIVE/1231 disparos más field 10 min/316 DIVE/7589 disparos, cero errores/huérfanos/violaciones: 20 min/428 DIVE. Tres benchmarks de 100 efectivos normales: 17,03/16,76/16,93 ms/paso, mediana 16,93, dentro de 18,1; no mide 100 volúmenes activos ni dibujado. Tres salidas 0/stderr vacío. Comparación histórica +7,08 % frente a 15,81, sin atribución causal.
- **Evidencia:** `logs/jug012/test`, `logs/jug013/test_final`, `test_scene_fixed`, `capture_final`, `capture/blocked,clear,tools.png`, `suite_final`, `soak_weapon_space_final`, `soak_field`, `bench_*`, `source_manifest.json` (12 fuentes comprobadas sin cambios).
- **Limitaciones conocidas:** pose alta provisional para COMPRESSED, no animación comprimida final/IK; volumen solo mundo capa 1, no compañeros ni solver rígido del fusil; alcance corto 0,18 m es diagnóstico. Mecánica opt-in. RCP/cadera y avisos de cierre previos; 60 FPS con gráficos pendientes.
- **Decisiones nuevas:** D180 (herramientas de vida infinita), D181 (volumen del arma opt-in). Salud sigue HealthComponent; disponibilidad/guardia WeaponComponent; locomoción conserva inercia. No se adelanta origen de disparos ni hay conocimiento global nuevo.
- **Próximo incremento concreto:** calibrar volumen con fusil/pose reales y crear representación comprimida con manos/arma coherentes antes de activación general. No repetir aceptaciones previas salvo nuevo cambio.
- **Punto de reanudación y archivos relevantes:** HealthComponent, Lab, FieldTools/HUD; WeaponDefinition/WeaponComponent, FireControl/SoldierVisual; lab_weapon_space.gd/tscn y Boot; nuevas suites INV/WS, CombatSoak y herramienta capture_weapon_space. Sin commits.

## Avance histórico — JUG-011 retoma de presentación, 27/10/2026

- **Hito y tarjeta activos:** JUG-011 verificada; OPT-03 alcanzado y validación final completada sin regresiones nuevas. F1/F1-4 abiertos.
- **Última entrega comprobada:** CoverDebugView copia valores visuales cada cuadro y solo reconstruye ImmediateMesh si cambian; conserva colores/reservas válidos por reloj/revisión, rutas/selección y geometría mutable. Mejoras anteriores de clips/cargador intactas; cuatro scripts de juego en total, sin cambios tácticos ni menor frecuencia.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ RTX 3070 Ti / Jolt.
- **Escena principal y comando:** juego `./Godot_v4.7.2-stable_win64.exe --path .`; regresión `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_cover_debug_cache`.
- **Implementado y validado:** regresión 18/0; suite final 1369/2 anteriores (sin errores/avisos durante suites; avisos previos al cerrar); import/smoke y dos capturas salida 0, stderr vacío. Cinco pares gráficos antes/después idénticos por SHA256 (libre, reservado, cambiado, oculto, restaurado). Perfil vista 1,29→0,88 ms/cuadro, 35 reenvíos/600 cuadros sin reducir consultas. Field 10 min/303 DIVE, cero errores/huérfanos/violaciones, salida 0 y stderr vacío. Bibliotecas anteriores 100/6400 clips→2/128 y ~72 MiB menos en perfil.
- **Implementado sin validar:** aceptación subjetiva de balance/animaciones y 60 FPS con gráficos pendientes.
- **Pruebas ejecutadas y resultado:** A/B completo JUG-011 (control original JUG-010), 100 efectivos/30 s/semilla 20261026: B 17,21/16,63/17,15, O 15,54/16,18/15,81. Medianas 17,15→15,81: mejora 1,34 ms (7,81 %), OPT-03 pasa umbrales originales, margen 1,79 hasta 17,6 y 2,29 hasta 18,1. Seis salidas 0/stderr vacío; 89–94 vivos al terminar. No atribuir toda ganancia a la vista ni a diferencias históricas.
- **Evidencia:** `logs/jug011/presentation/LEEME.md`, `ab_*`, `cache_expiry`, `profile_final`, `capture_hashes.json`, `capture_before/after`. Control de A/B `perf_ab/baseline`, candidato `perf_views/optimized`; `perf_views/baseline` solo control gráfico con vista original. Manifiestos incluyen vista; no importar snapshots.
- **Limitaciones conocidas:** dos defectos visuales previos (ART6-02 manos RCP, ART2-04 cadera tendida), avisos al cierre de suite y 60 FPS con gráficos pendientes. Sin LOD, desactivación de vistas ni frecuencia menor para aprobar medición.
- **Decisiones nuevas:** D179; vista cachea solo resultado visual, CoverService conserva autoridad sin señales nuevas.
- **Próximo incremento concreto:** laboratorio de guardia recogida/espacio real del cañón; leer planificación y contratos de arma antes de definir la siguiente tarjeta. No repetir optimización ya aceptada.
- **Punto de reanudación y archivos relevantes:** CoverDebugView, `test_cover_debug_cache.gd`, `profile_presentation.gd`, `capture_cover_cache.gd`, manifiestos de `prepare_soldier_benchmark.ps1`; originales/prototipo descartado en `logs/jug011/presentation/`.

Los apartados siguientes conservan el historial.

## Avance histórico — JUG-010 velocidad por guardia, 26/10/2026

- **Hito y tarjeta activos:** F1-4c, JUG-010 verificada. F1/F1-4 siguen abiertos.
- **Última entrega comprobada:** LOW/SLUNG permiten hasta 6 m/s, HIGH/AIM 1,6; transiciones conservan menor tope. RUN de traslado baja el arma, TACTICAL encara. Locomotion aplica mínimo con otros límites, sin recortar inercia. Preparación exige velocidad compatible antes de disparar.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ (captura RTX 3070 Ti) / Jolt. Sin assets ni dependencias nuevas; Unreal pausado.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; prueba `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_carry_pace`.
- **Implementado y validado:** matriz 19/0; RUN 3,5 → encare 1,6, transición de bajada antes de sprint 6, pausa, catch_up, STOP, máscara real ante compañero y disparos solo tras frenar/encarar. Captura renderizada revisada.
- **Implementado sin validar:** aceptación subjetiva de balance/animación; objetivo global de 60 FPS con gráficos.
- **Pruebas ejecutadas y resultado:** baseline 3/2, regresión 3/0, matriz CP 19/0 (incluye reserva frente a ocupación y arma colgada); marcha/subida 32/0 y fuego en marcha 19/0 tras sincronizar clip/plazos; estabilidad 16/0. Cobertura frontal 34/0, avance/disciplina 29/0 y guardia 20/0 tras corregir reserva remota. Suite final 1341/2 previos; import/smoke/captura salida 0, stderr vacío. Cuatro soaks --dives: 40 min, 943 DIVE y cero errores/huérfanos/violaciones. 100 efectivos sin dibujado: 18,42 / 17,66 / 18,01 ms/paso, mediana 18,01 (+1,75 % frente a 17,70 anterior y +1,91 ms acumulados): dentro de topes por mediana, margen 0,09 ms hasta 18,1. Comparación histórica, sin atribuir coste aislado.
- **Evidencia:** `logs/jug010/`, `capture/carry_pace.png`, tarjeta `docs/tareas/JUG-010.md`. Captura/benchmark semilla 20261026; soaks 20261020.
- **Limitaciones conocidas:** clip completo de subida temporizado; apoyo de pies durante ese breve recorrido provisional hasta capas F2 (ciclos estables sí siguen velocidad). Sin recogida/mandos/fatiga/giro/retroceso nuevos. Dos defectos visuales y avisos al cerrar suite previos siguen abiertos; 60 FPS con gráficos no validados.
- **Decisiones nuevas:** D177, actualiza el RUN al hombro conservado por D175: nueva orden de traslado libera retención, pero paga bajada. Precisión sigue D176.
- **Próximo incremento concreto:** optimización acotada de coste por soldado con 100 efectivos para recuperar margen (solo 0,09 ms hasta tope acumulado). Después laboratorio de guardia recogida y espacio del cañón. La base de balanceo de F1-5 está en JUG-009; no duplicar.
- **Punto de reanudación y archivos relevantes:** WeaponDefinition/WeaponComponent, Locomotion/Soldier/SoldierVisual; `tests/suites/test_carry_pace.gd`, `test_gait_and_raise.gd`, `test_moving_fire.gd`; `tools/capture_carry_pace.gd`.

Los apartados siguientes son históricos.

## Avance histórico — JUG-009 balanceo y asentamiento, 26/10/2026

- **Hito y tarjeta activos:** F1-4b, JUG-009 verificada (incremento de balanceo/asentamiento). F1 y F1-4 completos siguen abiertos.
- **Última entrega comprobada:** velocidad horizontal real determina balanceo, con memoria al detenerse; ya no depende de asignar fuego en marcha. Parámetros por WeaponDefinition, estado por WeaponComponent, FireControl combina factores. HUD «asentando puntería».
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ / Jolt. Godot y Blender, sin trabajo en Unreal ni nuevos assets/dependencias.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; prueba `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_weapon_stability`.
- **Implementado y validado:** matriz específica 16/0: táctico < WALK < RUN, residual tras STOP, pausa, STOP repetido, recuperación sin Visual, supresión y postura, ausencia de doble factor fijo.
- **Implementado sin validar:** aceptación subjetiva del balance; objetivo global de 60 FPS con gráficos.
- **Pruebas ejecutadas y resultado:** baseline 4/2 (defecto reproducido); regresión inicial 4/0; matriz 16/0; suite 1323/2 previos (ART6-02, ART2-04). Import/smoke 120 cuadros/captura salida 0, stderr vacío; captura revisada. Cuatro resistencias con --dives: 40 min y 1010 DIVE, cero errores/huérfanos/violaciones. 100 efectivos, 30 s sin dibujado: 17,70 / 17,71 / 17,51 ms/paso, mediana 17,70 (+8,79 % frente a 16,27 anterior y +1,60 ms sobre 16,1 acumulados): dentro de presupuestos. Comparación histórica, distinta evolución de combate, sin atribuir coste aislado.
- **Evidencia:** `logs/jug009/`, tarjeta `docs/tareas/JUG-009.md`; pruebas/captura en laboratorio, semilla 20261026; resistencias semilla 20261020.
- **Limitaciones conocidas:** sin oscilación procedural visual ni fatiga/giro/retroceso. Valores de juego: referencia 1,6 m/s, ganancia 1,5 y memoria decreciente a 3,2 m/s por segundo; desde velocidad mayor tarda más. Guardia recogida, nuevos mandos/límites de marcha y calibración de transiciones siguen pendientes. Dos defectos visuales y avisos de recursos previos siguen abiertos.
- **Decisiones nuevas:** D176, balanceo físico y asentamiento por reloj.
- **Próximo incremento concreto:** completar límites de movimiento por guardia antes de abordar recogida con espacio físico real; conservar el coste de preparar y asentarse.
- **Punto de reanudación y archivos relevantes:** `WeaponDefinition`, `WeaponComponent`, `FireControl`, HUD, `tests/suites/test_weapon_stability.gd`, `test_dive.gd`, `tools/capture_weapon_stability.gd`, `logs/jug009/`.

Los apartados siguientes conservan el historial.

## Avance histórico — JUG-008 guardia del arma, 26/10/2026

- **Hito y tarjeta activos:** F1-4a, JUG-008 verificada. F1-4 completo sigue abierto.
- **Última entrega comprobada:** WeaponComponent posee LOW/HIGH/AIM, estado estable/destino, transición y retención al hombro. SLUNG/UNAVAILABLE reflejan estados existentes de Soldier. FireControl delega y exige encare real antes de disparar; Visual solo presenta. WALK baja ya no concede encare gratuito (primer disparo 9 → 25 ticks).
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ (captura RTX 3070 Ti) / Jolt. Sin regenerar Blender ni usar Unreal.
- **Escena principal y comando:** juego `./Godot_v4.7.2-stable_win64.exe --path .`; captura `--fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_weapon_ready.gd -- logs/jug008/capture`.
- **Implementado y validado:** guardia baja/alta/encarada, coste 25 ticks, pausa, hold repetido sin reinicio, preparación sin procesar Visual, estados de sling/empuñar/incapacidad, sprint sin retención gratis, nuevo encare después de transición al suelo. HUD informa guardia/preparación; Lab inyecta cobertura en arma. Revisada captura baja/alta → encare.
- **Implementado sin validar:** aceptación subjetiva del usuario; objetivo global de 60 FPS con gráficos. Guardia recogida, controles y calibración/velocidad/precisión por guardia siguen pendientes (F1-4b/c).
- **Pruebas ejecutadas y resultado:** regresión baseline 3/2 (defecto reproducido); nueva suite **20/0**; suite completa **1308/2 previos** (ART6-02 y ART2-04). Import/smoke 120 cuadros/captura salen 0, stderr vacío. Regresiones aisladas previas: guardia 32/0, asomo 54/0, gait 60/0, dive 35/0, retorno 24/0. Combat/field/cover/bounds 10 min cada uno con --dives pasan: 1025 DIVE, sin violaciones/errores/huérfanos. Rendimiento con 100 efectivos: 16,07 / 16,27 / 16,49 ms/paso; mediana 16,27, dentro del presupuesto (+0,17 ms sobre base acumulada 16,1; tope 18,1). Sin dibujado; la diferencia histórica no demuestra optimización aislada.
- **Evidencia:** `logs/jug008/LEEME.md`, `baseline`, `ready_final`, `suite_final`, `test_*`, `import/smoke/capture`, `capture/ready.png`, stderr respectivos; soaks semilla 20261020, benchmark/captura 20261026.
- **Limitaciones conocidas:** tiempos conservados 10/24 s, retención 1 s; sin límite/precisión nuevos por guardia ni estado recogido ficticio. RUN conserva el trote al hombro. Soldier sigue poseyendo sling/ubicación física/recuperación, arma solo los refleja. Clips de transición completos, sin capas F2; avisos de recursos al cerrar y dos defectos visuales previos continúan.
- **Decisiones nuevas:** D175, autoridad del arma y guardia coherente con WALK/sprint/postura.
- **Próximo incremento concreto:** F1-4b, calibrar transiciones y límites por guardia con efecto medible, y evaluar recogida con cañón/espacio real en laboratorio antes de añadir el estado.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-008.md`, `game/combat/weapon_component.gd`, `fire_control.gd`, `game/units/soldier.gd`, `soldier_visual.gd`, `content/maps/labs/lab.gd`, `game/ui/hud.gd`, `tests/suites/test_weapon_ready.gd`, `tools/capture_weapon_ready.gd`.

Los apartados siguientes conservan el historial; el eje del arma ya tiene su primer incremento, todavía no F1-4 completo.

## Avance histórico — JUG-007 lanzamiento al suelo, 26/10/2026

- **Hito y tarjeta activos:** F1-3b, JUG-007 verificada. F1-3 cubierto por JUG-006/007; JUG-005 verificada. F1 completo sigue abierto.
- **Última entrega comprobada:** Z emite DIVE para cada seleccionado elegible (velocidad real ≥2,4 m/s, de pie y disponible). Frena con inercia y colisiones, alcanza PRONE en 0,6 s, no dispara durante descenso y recupera progresivamente la dispersión adicional (×2 a ×1 en 1 s). HUD/ayuda actualizados.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ (captura RTX 3070 Ti) / Jolt; Blender sin regeneración.
- **Escena principal y comando:** juego `./Godot_v4.7.2-stable_win64.exe --path .`, campo; captura `--fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_dive.gd -- logs/jug007/capture`.
- **Implementado y validado:** 36 ticks al suelo desde correr/esprintar; desplazamiento 0,58/1,75 m, pared y compañero, pausa, repetición, MOVE con retorno normal proporcional al clip, STOP sin reinicio, caída y entrada real Z por viewport. Postura/asomo autónomos no lo levantan solos; otra acción de movimiento/postura libera el compromiso. Recuperación usa reloj de simulación y FireControl lee el factor real.
- **Implementado sin validar:** aceptación subjetiva del usuario y ajuste de balance. Clip reutilizado, sin balística vertical/ragdoll ni elección autónoma de DIVE en producto.
- **Pruebas ejecutadas y resultado:** test_dive **35/0**; suite **1289/2 previos** (ART6-02 manos RCP, ART2-04 cadera tendida). Importación, smoke 120 cuadros y captura salen 0. Cuatro resistencias con DIVE de diez minutos cada una: 170/351/278/229 aceptados (combat/field/cover/bounds), 1028 total, cero violaciones/errores/huérfanos. Rendimiento, 100 efectivos, tres corridas: 16,99 / 17,21 / 18,09 ms/paso; mediana **17,21**, +4,05 % frente a JUG-006 y +1,11 ms frente a base acumulada 16,1: dentro de límites. Sin dibujado; objetivo global de 60 FPS con gráficos aún pendiente.
- **Evidencia:** `logs/jug007/LEEME.md`, `dive_initial.log`, `suite_final.log`, `import/smoke/capture.log`, `capture/dive.png`, stderr respectivos; soaks `--dives` semilla 20261020 y benchmark semilla 20261026.
- **Limitaciones conocidas:** cápsula/alturas conservadoras de pie hasta completar descenso; clip provisional acelerado, no animación final de F2. Z exige carrera, no es selector de postura quieto. Persisten avisos de recursos al cerrar suite y los dos fallos visuales anteriores. Asignación autónoma de otra acción de movimiento/rescate puede salir de la postura según sus contratos.
- **Decisiones nuevas:** D174 (DIVE, tiempos, estabilidad, cancelación y tecla).
- **Próximo incremento concreto:** F1-4, eje del arma, inspeccionando Carry visual y tiempos de FireControl para no duplicar autoridades.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-007.md`; Command/Dispatcher/Input; `game/units/posture.gd`, `soldier.gd`, `soldier_visual.gd`; controladores de postura/asomo/cobertura; `tests/suites/test_dive.gd`; `tests/support/combat_soak.gd`; `tools/capture_dive.gd`.

Los apartados siguientes son históricos; el lanzamiento de F1-3b ya está verificado con la evidencia indicada arriba.

## Avance histórico — JUG-006 retorno de postura, 26/10/2026

- **Hito y tarjeta activos:** F1-3a, JUG-006 verificada. JUG-005 cerrada/verificada por JUG-005-PERF (D172). F1 y F1-3 completos siguen abiertos.
- **Última entrega comprobada:** interrumpir bajada a rodilla/suelo no permite arrancar gratis: se deshace el tiempo ya invertido, desde la pose animada alcanzada. MOVE repetido conserva plazo; no se dispara ni camina hasta incorporarse.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ (captura RTX 3070 Ti) / Jolt; assets existentes de Blender sin regenerar.
- **Escena principal y comando:** juego `./Godot_v4.7.2-stable_win64.exe --path .`; captura reproducible `--fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_posture_interrupt.gd -- logs/jug006/capture`.
- **Implementado y validado:** retorno de las seis combinaciones de postura; MOVE a media transición de rodilla/suelo espera ≈0,2/0,6 s sin desplazamiento; clip invierte desde posición actual, pausa y caída, bloqueo de disparo y reanudación. Revisión de `capture/interrupt.png` y log de tiempos. Medidor ahora crea exactamente 100 y 13 cuando se piden; argumentos inválidos devuelven 2.
- **Implementado sin validar:** aceptación del usuario de la sensación de incorporación. Dive desde carrera y penalización posterior de apuntado todavía no implementados (F1-3b).
- **Pruebas ejecutadas y resultado:** suite **1249 comprobaciones / 2 fallos previos** (ART6-02, ART2-04); después se amplió la matriz específica a **24/0**, incluyendo seis retornos y esprint (`matrix_sprint.log`). Regresiones aisladas: postura 58/0, tendido 18/0, frenada 33/0. Importación y smoke 120 cuadros: salida 0. Cuatro soaks de diez minutos: OK, cero violaciones/errores/huérfanos. Tres mediciones con 100 efectivos: 16,83 / 16,54 / 16,26 ms/paso, mediana **16,54** (sin dibujado, dentro del presupuesto por tarjeta y +0,44 ms sobre 16,1 acumulados). Primer baseline de la regresión nueva: 12/8 (fallo reproducido).
- **Evidencia:** `logs/jug006/{baseline,interrupt_typed,matrix,test_lab_posture,test_prone,test_stop,suite_final,import,smoke,capture}.log`, stderr correspondientes; `capture/interrupt.png`. Soaks semilla 20261020, benchmark 20261026.
- **Rendimiento de JUG-005 cerrado:** tres parejas secuenciales con 100 efectivos, `logs/jug005/ab_*`: frenada mediana 17,41 ms vs parada inmediata 17,55 ms; sin aumento significativo. +9,70 % frente a 15,87 históricos de JUG-004 y +1,31 ms sobre base acumulada 16,1: dentro de límites. El objetivo final de 60 FPS con gráficos sigue pendiente según JUG-002.
- **Limitaciones conocidas:** cápsulas/alturas cambian al completar postura como antes; sin interpolación de hitboxes ni nuevos clips/mandos. Avisos de recursos/RID/ObjectDB al cierre de suite siguen abiertos. Atasco TRF-04 intermitente de la primera sesión no se atribuye a una causa confirmada; no se relajó tolerancia.
- **Decisiones nuevas:** D172 (medición exacta y A/B), D173 (coste de retorno).
- **Próximo incremento concreto:** F1-3b, tirarse al suelo desde carrera y recuperar puntería, con tarjeta propia y laboratorio de colisiones.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-006.md`, `docs/tareas/JUG-005-PERF.md`, `game/units/posture.gd`, `soldier_visual.gd`, `tests/suites/test_posture_interrupt.gd`, `tools/capture_posture_interrupt.gd`, `tools/benchmark_units.gd`.

Los apartados siguientes conservan el historial. La aceptación de rendimiento pendiente de JUG-005 quedó resuelta por D172.

## Avance histórico — JUG-005 frenada residual, 26/10/2026

- **Hito y tarjeta activos:** F1 (D168), JUG-005 (F1-1b), implementada sin verificar por completo: funcionalidad y resistencia comprobadas; presupuesto de rendimiento pendiente. F1 no está terminado.
- **Última entrega comprobada:** STOP cancela inmediatamente y frena con inercia; ATTACK/SUPPRESS esperan al final de la frenada antes de girar/disparar. Animación sigue velocidad real. WALK/TACTICAL no se convierten en esprint al alcanzar al grupo. HUD y ayuda reflejan modos y frenada.
- **Versión / renderer / backend:** Godot 4.7.2.stable.official.ed1daf0bf / Forward+ (captura, RTX 3070 Ti) / Jolt. Sin regenerar assets de Blender.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .`; laboratorio `content/maps/labs/lab_field.tscn`. Captura: `--fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_stopping.gd -- logs/jug005/capture`.
- **Implementado y validado:** frenada de 0,58 m a 3,5 m/s y 1,75 m a 6 m/s; desaceleración libre 10 m/s²; pared, compañero, pausa, nueva marcha, caída, postura/asomo, ataque, supresión y cancelación desde callback. Sectores conservados en marcha lenta. Revisada tira visual de frenadas.
- **Implementado sin validar:** aceptación del usuario de sensación y aspecto; no hay clips específicos de frenada. Rendimiento no aceptado: mediana de tres corridas 17,46 ms/paso frente a 15,87 ms anteriores (+10,02 %), por encima de 16,67 ms/paso. Son mediciones históricas, no una comparación A/B aislada; no atribuir toda la diferencia a esta tarjeta.
- **Pruebas ejecutadas y resultado:** `test_stop` 33/0; órdenes 43/0; suite final **1232 comprobaciones / 2 fallos previos** (ART6-02 manos de RCP, ART2-04 cadera tendida). Importación y smoke de 120 cuadros pasan con salida 0 (`import_clean`, `smoke_clean`). Cinco corridas aisladas válidas de tráfico pasan 19/0 cada una. Cuatro soaks de diez minutos simulados (combat, field, cover, bounds) pasan: cero violaciones, errores del motor y huérfanos. Benchmark `--units 100` (98 unidades efectivamente creadas, igual que la base): 18,11 / 17,27 / 17,46 ms/paso; tres salidas 0 y stderr vacío, pero el límite de rendimiento no pasa.
- **Evidencia:** `logs/jug005/LEEME.md`, comandos/configuraciones allí; `suite_final.log`, `resume_stop_b.log`, `orders_final.log`, `traffic_{1..4}.log`, `traffic_clean.log`, `capture/stopping.png` y `capture.log`. Semilla de soaks 20261020; benchmark 20261026.
- **Limitaciones conocidas:** `held`, caída, rescate y salida de avance conservan parada inmediata; colisiones/espacio personal pueden frenar más fuerte. Sin cambios de fatiga, ruido, precisión ni capas direccionales. Primera suite observó atasco TRF-04 de 1,6 s, no reproducido en cinco corridas ni suite final; queda registrado como intermitente. Persisten avisos de recursos/RID/ObjectDB al cerrar la suite, después del resumen. Una repetición inválida importó copias de respaldo: se excluyeron con `.gdignore`, se reimportó y se repitió correctamente.
- **Decisiones nuevas:** D171; corrección de marcha grupal de D170 y ayuda en pantalla.
- **Próximo incremento concreto:** cerrar rendimiento con comparación A/B aislada y carga efectiva de 100 unidades (el medidor actual crea 98); aceptación de marcha/frenada por el usuario. Después, F1-3 (coste de cambios de postura) en tarjeta propia, contrastando primero los tiempos ya implementados.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-005.md`, `docs/REANUDAR.md`, `game/units/locomotion.gd`, `soldier.gd`, `soldier_visual.gd`, `game/combat/fire_control.gd`, controladores de postura/asomo/cobertura, `game/ai/march_discipline.gd`, `tests/suites/test_stop.gd`.

Los encabezados siguientes son históricos; en particular, STOP ya no para en seco con inercia encendida.

## Avance histórico — JUG-004 modos de marcha, 26/10/2026

- **Hito y tarjeta activos:** F1 (D168). JUG-004 (F1-2, modos de marcha) verificada; JUG-003 (inercia) verificada antes.
- **Última entrega comprobada:**
  - cuatro modos (D170): andar 1,4 m/s con el arma baja (clip nuevo `walk_low`), andar táctico 1,2 m/s encarado (`walk_aim`), correr 3,5 m/s (como siempre) y esprintar 6 m/s;
  - Mayús + clic derecho = andar; Mayús + doble clic derecho = andar táctico;
  - la carrera solo se ve a velocidad de esprint real: al arrancar y al frenar, pasos de andar.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2.
- **Escena principal y comando:**
  - juego: `./Godot_v4.7.2-stable_win64.exe --path .` (seleccionar, Mayús + clic derecho);
  - capturas: `Godot --path . --resolution 1280x720 --script res://tools/capture_gaits.gd -- <carpeta>`.
- **Implementado y validado:** GAIT-01…05, RUN-02 ajustada a D170, soldados regenerados (64 acciones).
- **Implementado sin validar:** prueba del usuario de los modos (control y aspecto).
- **Pruebas ejecutadas y resultado:**
  - suite **1189 comprobaciones, 2 fallos** (los de la base); tras corregir el bucle de `walk_low` (fallo hallado por el usuario: andaba sin mover las piernas), **1193/2** (`suite_fix.log`);
  - 4 soaks de 10 min OK;
  - 100 soldados: mediana 15,87 ms/paso (sin aumento).
- **Evidencia:** `logs/jug004/` (`build.log`, `strides.log`, `suite_final.log`, `soak_*.log`, `bench/`, `capture/gaits.png`).
- **Limitaciones conocidas:**
  - aceleración y giro iguales en todos los modos;
  - la IA no elige el modo;
  - precisión y ruido no dependen del modo;
  - `stop`/espera paran en seco (F1-1b);
  - las regresiones de presentación de ART-012 siguen abiertas.
- **Decisiones nuevas:** D170.
- **Próximo incremento concreto:** prueba del usuario de los modos; luego F1-1b (parada con inercia) o F1-3 (coste de postura).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-004.md`; `game/units/locomotion.gd`, `game/units/soldier_visual.gd`, `game/ui/command_input.gd`, `tools/build_soldiers.py`.

## Avance histórico — JUG-003 inercia verificada, 26/10/2026

- **Hito y tarjeta activos:** F1 (D168). JUG-003 (F1-1, inercia) verificada. Siguiente: F1-2 (recomendada) o F1-1b.
- **Última entrega comprobada:** inercia del cuerpo **encendida por defecto** (D169): arranca, frena a tiempo y gira con límite; espacio personal de 0,75 m entre soldados; último tramo directo a los puestos exactos. Arreglo en `FireControl`: gira hacia el blanco antes de comprobar la línea (inclinado, el giro movía la boca tras la esquina).
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** laboratorios de siempre; revisión de la inercia: `Godot --path . --resolution 1280x720 --script res://tools/capture_inertia.gd -- <carpeta> [--no-inertia]`.
- **Implementado y validado:** inercia (INR-01…07), tráfico con inercia 10/10 corridas limpias, arreglo de `FireControl` con regresión en LN-01.
- **Implementado sin validar:** nada de esta tarjeta.
- **Pruebas ejecutadas y resultado:** importación 0 errores; suite por defecto **1170 comprobaciones, 2 fallos** (los de la base: ART6-02, ART2-04); con `--no-inertia` también 1170/2; 4 soaks de 10 min OK (0 violaciones, 0 errores, 0 huérfanos); barrido `field` 4 semillas × 2 modos OK; rendimiento 100 soldados sin ventana: mediana 15,92 → 16,43 ms/paso (+3,2 %, tope 10 %).
- **Evidencia:** `logs/jug003/` (`suite_default.log`, `soak_default_*.log`, `soak_sweep/`, `traffic_d/`, `bench/`, `capture/`).
- **Limitaciones conocidas:** la carrera se elige por la orden y no por la velocidad real (a cámara lenta al frenar desde un esprint; F1-2/F2); `stop`/espera paran en seco (F1-1b); relevo en el asomo más lento; «asomado sin reserva» visto una vez sin inercia y no reproducido; las dos regresiones de presentación de ART-012 siguen abiertas.
- **Decisiones nuevas:** ninguna; D169 actualizada (espacio personal, tramo directo, encendida por defecto).
- **Próximo incremento concreto:** F1-2, modos de andar con la animación elegida por la velocidad real.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-003.md`; `game/units/locomotion.gd`, `game/combat/fire_control.gd`, `tools/capture_inertia.gd`.

## Avance histórico — planificación nueva aprobada, 26/10/2026

- **Hito y tarjeta activos:** F1-1, JUG-003 (inercia) en curso. F0 cerrada (JUG-001 y JUG-002 verificadas).
- **JUG-003:** inercia implementada en `Locomotion` y probada aislada (`test_inertia` 11/0), **apagada por defecto** (`Locomotion.inertia_enabled`). Encendida, la suite da 16 fallos: 14 nuevos, en tráfico, cobertura, asomo y tiempos de RCP; diagnóstico en la tarjeta. Apagada, la suite completa da 1169 comprobaciones y 3 fallos: las 2 de la base y TRF-01, intermitente (2–3 contactos en 1 de 3 corridas; sin prueba de que ya fallara antes). Soaks de 10 min con la inercia apagada (`logs/jug003/jug003_soak_*.log`): 4 OK, 0 violaciones.
- **Última entrega comprobada:** base vigente y rendimiento base; plan corregido tras revisión crítica (§10 del plan).
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Pruebas ejecutadas y resultado:** importación 0 errores; suite **1159 comprobaciones, 2 fallos** (ART6-02 manos de RCP, ART2-04 cadera al terminar de caer: presentación, regresiones de ART-012 con causa anotada en JUG-001; umbrales sin cambiar); soaks 10 min combat/field/cover/bounds OK, 0 violaciones, 0 errores, 0 huérfanos.
- **Rendimiento (JUG-002, `tools/benchmark_units.gd`, headless):** 30 soldados 5,5 ms/paso; 98: 16,1; 198: 32,7 (presupuesto 16,67). Crece casi lineal; World (soldados) y percepción son lo mayor; ~30 % es motor sin repartir.
- **Evidencia:** `logs/f0/` (import, suite, soaks, bench).
- **Limitaciones conocidas:** las dos regresiones de presentación de ART-012 siguen abiertas; medición sin dibujado.
- **Decisiones nuevas:** D164–D168, aprobadas por el usuario: jugabilidad antes que gráficos, seguir en Godot, destrucción por vóxeles pospuesta a F8, estado del arma + capas + CQB básico/avanzado, y orden F0–F8.
- **Pausado:** laboratorio Unreal (UEA-003/004 sin terminar) y pulido gráfico de ART-012.
- **Actualizados:** docs 01, 04, 06 y 13 apuntan a las decisiones nuevas. Código cambiado en JUG-002 (herramienta de medición) y JUG-003 (inercia, apagada por defecto).
- **Próximo incremento concreto:** JUG-003, adaptar los dependientes con la inercia encendida en sus pruebas, empezando por `TrafficCoordinator` (TRF-01/04/05); lista en «Pendientes» de la tarjeta.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/JUG-001.md`, `JUG-002.md`, `JUG-003.md`; `game/units/locomotion.gd`.

## Avance histórico — primera caminata armada, 25/10/2026

- **Hito y tarjeta activos:** UEA-004 en curso sobre base UEA-003; primer contacto dinámico caminando.
- **Última entrega comprobada:** ambos soldados caminan con AK-74/AK-24 unidos a Spine2. Postura previa trasladada con el torso y resuelta por Control Rig en cada fotograma; clips guardados y escena reproducida.
- **Versión / renderer / backend:** Unreal 5.8.4, RigVM en commandlet NullRHI para hornear; editor/PIE para revisar.
- **Escena principal y comando:** /Game/AnimationLab/Maps/ArmedWalkChestLocalPreview -> Simular. No usar ArmedWalkPreview, que conserva la versión rechazada. Editor quedó simulando la escena corregida.
- **Implementado y validado:** dos clips Walk_Rifle_ChestLocal_Red/Blue (124 fotogramas cada uno), únicamente pistas de brazos/manos modificadas. Arma posee contactos relativos a torso; IK mueve brazos. Actor de fusil unido al hueso Spine2 con escala relativa 0,01 para compensar raíz 100. Sin ciclo mano-arma.
- **Implementado sin validar:** IK procedural durante ejecución, transición armado/desarmado, sprint con arma al costado, apuntado, recarga, física y contacto de superficies completo. Esta entrega hornea resultados de IK; NO es todavía el sistema procedural de ejecución solicitado.
- **Pruebas ejecutadas y resultado:** build_armed_walk.py PASS y validate_armed_walk.py PASS (61 poses comprimidas por cuerpo). Error de muñeca máximo 0,00277 cm; locomoción raw idéntica; desviación comprimida máxima 0,367 cm dentro de tolerancia 0,5 cm. Ningún error de escala ósea >0,02. Revisadas front_fixed.png y close_fixed.png en dos tiempos de PIE.
- **Evidencia:** Evidence/ArmedWalk/{build.json,build.log,validation.json,validation.log,preview_build.log,front_fixed.png,close_fixed.png}. front.png y BeforeParentFix corresponden al fallo descartado.
- **Limitaciones conocidas:** sujeción gruesa legible a distancia RTS; no certifica ausencia de penetración ni presión/contacto de cada dedo. No retocar dedo por dedo. Captura cercana muestra que aún hay que revisar orientación/apoyo de la mano de soporte del azul. Fusil sin colisión/física en esta prueba. Trayectoria original reinicia al repetir el ciclo. Clips/mapa originales rechazados quedan preservados, no conectarlos.
- **Decisiones nuevas:** D163, validar primero contacto relativo al torso en clips horneados antes de implementar la capa procedural de ejecución. Corregida actualización jerárquica: importar pose con propagación y reponer controles FK locales cada frame; sin ello los dedos conservaban transformaciones globales y deformaban la malla.
- **Próximo incremento concreto:** comprobar orientación gruesa de mano de soporte azul y trasladar el esquema torso -> arma -> objetivos IK a una capa de ejecución común; después añadir correr con arma lateral. No declarar terminado UEA-003/004.
- **Punto de reanudación y archivos relevantes:** tools/build_armed_walk.py, validate_armed_walk.py, create_armed_walk_preview.py; Evidence/Weapons/posture.json; CR_SoldierRed/Blue originales intactos. No regenerar assets mientras el editor los tenga cargados: Windows devuelve Error 32. El editor oculto PID 30052 no tiene MainWindowHandle y CloseMainWindow devolvió false; no se forzó cierre. No Trello ni commits.
## Avance histórico — alineación y raíz del retarget, 25/10/2026

- **Hito y tarjeta activos:** UEA-003 en curso; base Walk/Run compartida, previa al arma.
- **Última entrega comprobada:** regenerados cuatro clips con pose alineada; capturas PIE desde atrás/lateral y frente muestran brazos acompañando locomoción y sin el equipo suspendido sobre el rojo.
- **Versión / renderer / backend:** Unreal 5.8.4; commandlet NullRHI para regresión, editor gráfico para PIE.
- **Escena principal y comando:** abrir /Game/AnimationLab/Maps/LocomotionPreview y Simular. El editor quedó en Simular; detener antes de editar.
- **Implementado y validado:** generador elimina operaciones anteriores antes de añadir cinco operaciones únicas (había 17 en rojo y 13 en azul); raíz fuente root, destino SoldierRig y pelvis Hips explícitos, altura raíz al suelo. Pose destino reiniciada y autoalineada por cadenas. Se conserva adaptación de unidades D161.
- **Implementado sin validar:** contacto de pies en todo el ciclo, arranque/frenada/giro, arma, manos sobre fusil, animación de equipo vinculada al torso en todas las poses, rendimiento RTS.
- **Pruebas ejecutadas y resultado:** generación completada sin excepción Python. validate_locomotion_units.py pasa cuatro casos: 244 poses/976 longitudes, cinco operaciones únicas por cuerpo y altura absoluta de raíz <0,01 cm. PIE reiniciado dos veces y capturas revisadas.
- **Evidencia:** Evidence/Locomotion/unit_validation.json, retarget.json, preview_aligned.png y preview_aligned_front.png. preview_playing.png pertenece a la versión anterior con equipo elevado y brazos abiertos.
- **Limitaciones conocidas:** clips relajados, sin arma; trayectoria del clip se reinicia al repetir, no hay navegación ni Motion Matching conectado. Alineación visual revisada en capturas, sin aceptación de todo el ciclo o deslizamiento medido. Parte del corredor azul sale del encuadre en captura frontal.
- **Decisiones nuevas:** D162, generación determinista de pila de operaciones y raíces explícitas para evitar acumulación y elevación de equipo. Eliminar/recrear operaciones se limita a retargeters generados, no a rigs de usuario.
- **Próximo incremento concreto:** vincular AK-74/AK-24 a cuerpo y superponer postura armada sobre base de locomoción, con contactos compartidos y perfiles de arma; revisar primero caminar y luego correr con arma a un costado. Mantener UEA-003 abierta para apoyos/transiciones.
- **Punto de reanudación y archivos relevantes:** tools/build_soldier_locomotion_retarget.py, validate_locomotion_units.py; LocomotionPreview; LS_WeaponPostureLab conserva postura y controles anteriores como referencia de contactos. No Trello ni commits.
## Avance histórico — escala corregida y reproducción comprobada, 25/10/2026

- **Hito y tarjeta activos:** UEA-003 en curso, locomoción compartida en laboratorio.
- **Última entrega comprobada:** cuatro clips Walk/Run corregidos para ambos cuerpos; mapa LocomotionPreview creado y ejecutado en Simular.
- **Versión / renderer / backend:** Unreal 5.8.4; validación NullRHI y revisión gráfica del editor. Sin cambio del juego Godot.
- **Escena principal y comando:** abrir /Game/AnimationLab/Maps/LocomotionPreview y Simular. Cuatro actores Red_Walk, Red_Run, Blue_Walk, Blue_Run; reproducción con trayectoria original en bucle, no controlador de navegación.
- **Implementado y validado:** restauración de escala de raíz del FBX y conversión inversa de traslación local de pelvis en clips generados. 244 poses y 976 comparaciones de longitud de segmentos, error máximo 0,0000181 cm. Desactivados bForceRootLock/bEnableRootMotion heredados; el bloqueo RefPose hundía la reproducción. PIE muestra piernas completas y desplazamiento de los cuatro soldados.
- **Implementado sin validar:** calidad artística completa, contactos de pies, dirección respecto al gameplay, continuidad del bucle, brazos y equipo accesorio; no hay armas dinámicas ni física nueva.
- **Pruebas ejecutadas y resultado:** diagnose_locomotion.py confirma raíz de referencia 100 frente a 1 en retarget. validate_locomotion_units.py pasa cuatro casos (61 poses cada uno). StartPIE y capturas MCP ejecutadas. Guardado de cuatro clips confirmado true.
- **Evidencia:** Evidence/Locomotion/{diagnosis.json,unit_validation.json,retarget.json,preview_playing.png}; preview.png y preview_root_unlocked.png son capturas previas a reiniciar reproducción y muestran el fallo anterior. BeforeScaleFix conserva copia de recursos anteriores.
- **Limitaciones conocidas:** en captura final hay accesorios separados del cuerpo y brazos abiertos, especialmente rojo. La preservación de longitud NO valida skinning de accesorios ni pose de brazos. La trayectoria se reinicia al repetir el clip. No declarar locomoción profesional terminada.
- **Decisiones nuevas:** D161, adaptar unidades en los clips generados sin modificar esqueleto compartido, modelos, rig ni posturas previas. El generador regenera desde fuente antes de convertir; la conversión aislada no debe aplicarse dos veces.
- **Próximo incremento concreto:** alinear pose de referencia fuente/destino y revisar huesos no mapeados del equipo; comparar frontal/lateral. Después conectar arma y apoyo de manos, y medir apoyos.
- **Punto de reanudación y archivos relevantes:** tools/{build_soldier_locomotion_retarget,diagnose_locomotion,validate_locomotion_units,create_locomotion_preview}.py. Editor quedó en Simular en LocomotionPreview. Detener PIE antes de editar. El script de creación rechaza sobrescribir mapa existente. No Trello ni commits.
## Avance histórico — retarget de locomoción, 24/10/2026

- **Hito y tarjeta activos:** UEA-003 en curso; primer incremento caminar/correr común autorizado.
- **Última entrega comprobada:** Game Animation Sample descargado; dos clips y dependencias migrados. Cuatro AnimSequence generadas y evaluadas, todavía NO aceptadas por proporciones.
- **Versión / renderer / backend:** Unreal 5.8.4, editor commandlet; Motion Warping y Physics Control habilitados. No se ejecutó física nueva ni Motion Matching.
- **Escena principal y comando:** AnimationLab.uproject; UnrealEditor-Cmd -ExecutePythonScript=tools/build_soldier_locomotion_retarget.py -unattended -nop4 -nosplash -log (usar rutas absolutas).
- **Implementado y validado:** carga de assets, 21 cadenas por cuerpo, operaciones por defecto de retarget, generación de cuatro clips y evaluación en cuatro tiempos. Caminar 4,1 s; correr 2,9 s. Reejecución reutiliza rigs, no los elimina.
- **Implementado sin validar:** aceptación visual y transferencia anatómica. Las posiciones evaluadas muestran pies a menos de pocos centímetros de Hips: resultado sospechoso de escala/traslación, NO locomoción utilizable aún.
- **Pruebas ejecutadas y resultado:** generación y muestreo completados sin excepción Python; inspección numérica RECHAZA aceptación de proporciones. No se realizó revisión gráfica de estos clips. Advertencia de API batch obsoleta, todavía soportada.
- **Evidencia:** unreal/AnimationLab/Evidence/Locomotion/retarget.json y retarget_build.log. Cuatro recursos en Content/AnimationLab/Locomotion/{Red,Blue}.
- **Limitaciones conocidas:** clips relajados sin agarre de armas, sin arranques/frenadas/giro, sin IK de suelo ni ragdoll nuevo. No conectar todavía al laboratorio armado. La salida 0 del proceso no certifica calidad.
- **Decisiones nuevas:** D160, muestra oficial como base de prueba; implementación permanece aislada de Godot.
- **Próximo incremento concreto:** comparar transformaciones locales/escalas y pose de referencia entre fuente, destino y clips; resolver pies colapsados antes de visualizar e integrar armas.
- **Punto de reanudación y archivos relevantes:** tools/build_soldier_locomotion_retarget.py; IK_SoldierRed/Blue y RTG_UEFN_to_SoldierRed/Blue. Preservar HandContactStable, CR_Soldier y LS_WeaponPostureLab. No Trello.
## Investigación histórica — sistema de animación armada, 24/10/2026

- **Hito y tarjeta activos:** investigación transversal para UEA-003 a UEA-007; no comenzó una nueva implementación.
- **Última entrega comprobada:** `docs/15-investigacion-animacion-armada-unreal.md` define arquitectura híbrida, posturas, recarga con propiedad explícita de objetos, ragdoll y orden de incrementos.
- **Versión / renderer / backend:** Unreal 5.8.4. Verificado localmente: Control Rig, IK Rig, Full Body IK, Pose Search y Animation Warping ya habilitados; Motion Warping y Physics Control instalados pero aún no habilitados.
- **Implementado y validado:** investigación contrastada con documentación oficial de Epic 5.8, muestras oficiales/Fab y MCRP 8-10B.2. Physics Control figura estable en la instalación; Motion Warping beta y Full Body IK experimental.
- **Implementado sin validar:** ninguna postura, locomoción, recarga o física nueva en esta investigación. No se descargaron paquetes, no se compraron assets y no se modificó Trello.
- **Decisiones nuevas:** D159, usar base mocap/Motion Matching con capas de rifle, Aim Offset, IK/FBIK y física dirigida. Procedural adapta una actuación humana; no reemplaza la locomoción humana con física.
- **Próximo incremento concreto:** esperar el cambio de modelo indicado por el usuario. Después descargar Game Animation Sample como proyecto separado y ejecutar una prueba vertical de caminar/correr retargeteada para ambos cuerpos antes de habilitar o comprar otros paquetes.
- **Punto de reanudación y archivos relevantes:** `docs/15-investigacion-animacion-armada-unreal.md`, UEA-003 a UEA-007, `unreal/AnimationLab/AnimationLab.uproject`. Avisar antes de implementar para que el usuario elija Astra o Sol 6.1.

## Entrega histórica — fusiles reales y postura RTS, 24/10/2026

- **Hito y tarjeta activos:** UEA-004 en curso por prioridad explícita del usuario; se pospone el refinamiento individual de dedos de UEA-002.
- **Última entrega comprobada:** AK-74 del rojo y AK-24 del azul exportados desde modelos_3d/armas e importados con materiales. LS_WeaponPostureLab aplica 136 claves constantes: postura armada de pie, cuatro objetivos IK y cierre simple reutilizado por cuerpo.
- **Versión / renderer / backend:** Unreal 5.8.4, renderer del editor; VM con NullRHI. Godot y Chaos sin cambios.
- **Escena principal y comando:** abrir unreal/AnimationLab/AnimationLab.uproject, mapa AnimationLab, Simular. WeaponPosturePreview reproduce LS_WeaponPostureLab. ArmRigPreview anterior conserva su secuencia pero tiene autoplay desactivado.
- **Implementado y validado:** fusiles de 92/80 cm y eje +Y verificados en bounds importados; cuatro muñecas alcanzan objetivos con error <0,00001 cm en VM, sin estirar huesos. Postura específica por alcance, yaw -25 rojo/-50 azul. Revisión gráfica cercana de cada cuerpo y distante RTS realizada; rojo usa foregrip, azul sostiene guardamanos por debajo.
- **Implementado sin validar:** contactos durante locomoción, apuntado, recarga y física. No hay comprobación automática de colisiones entre superficies; el agarre conserva irregularidades de dedos a corta distancia y no se declara aceptación artística completa de UEA-004.
- **Pruebas ejecutadas y resultado:** exportación Blender salida 0; importación nativa de ambos FBX; prepare_weapon_posture.py commandlet salida 0 y WEAPON_POSTURE PASS para cuatro muñecas; simulación y capturas revisadas. Recursos y materiales guardados, archivos en disco comprobados.
- **Evidencia:** unreal/AnimationLab/weapon_export.log, weapon_posture.log, SourceAssets/Weapons/manifest.json, Evidence/Weapons/{posture,sequence_created,red_keys,blue_keys,actors,saved}.json, standing.png, view_0.png, blue_close.png, view_2.png. view_1.png tiene recorte cercano de cámara y NO representa ausencia del arma: usar blue_close.png.
- **Limitaciones conocidas:** fusiles son actores estáticos colocados en coordenadas de mundo, no siguen aún un socket animado. El intento de parent en add_to_scene_from_asset no produjo el desplazamiento esperado; se corrigió con transformación mundial completa. set_actor_transform reinició rotación al omitirla: siempre proporcionar location/rotation/scale. El pose solver es común y las medidas son perfiles, pero la reproducción actual es una postura constante.
- **Decisiones nuevas:** D158, priorizar silueta RTS con armas reales; no dedicar más trabajo a cada dedo.
- **Próximo incremento concreto:** arma vinculada al movimiento del cuerpo y transición reposo/desplazamiento, preservando estos dos contactos. No presentar la postura estática como locomoción profesional terminada.
- **Punto de reanudación y archivos relevantes:** tools/export_unreal_weapons.py; Scripts/prepare_weapon_posture.py genera Evidence/Weapons/posture.json; Scripts/apply_weapon_posture.py recibe BODY, PROFILE y BINDING. Bindings explícitos en sequence_created.json; nunca inferir bando por el orden de get_bindings. No Trello.
## Entrega histórica — orientación y agarre calibrado, 24/10/2026

- **Hito y tarjeta activos:** UEA-002 en curso; orientación de muñeca y transferencia de agarre verificadas. Aceptación artística completa pendiente.
- **Última entrega comprobada:** LS_ArmRigLab utiliza la pose de dedos/pulgar del estudio HandContactStable, evaluada a 1,25 s, en los controles FK existentes. Muñecas orientadas con palma hacia el centro y metacarpos hacia delante (+Y). Ocho claves de muñeca y 300 de dedos actualizadas; posiciones de objetivos de brazo conservadas.
- **Versión / renderer / backend:** Unreal 5.8.4, editor / NullRHI para VM, Chaos sin cambios; Godot intacto.
- **Escena principal y comando:** AnimationLab.uproject / AnimationLab / Simular. Bucle ~4 s, inicio 0 y velocidad 1 guardados. Se deja la simulación activa tras entrega (preview_running.json).
- **Implementado y validado:** cuatro manos reproducen las rotaciones locales del clip calibrado con error <0,00001 grados, traducciones locales conservadas, alineación de palma/dirección >0,999 medida sobre la muñeca ejecutada por VM, 20 repeticiones sin deriva. Revisión visual de ambos cuerpos: descartada orientación hacia abajo por flexión excesiva de muñeca; versión final hacia delante.
- **Implementado sin validar:** contacto con arma real, colisiones dedos/arma, límites de muñeca y reparto de pronación por antebrazo, pose abierta normalizada, locomoción/física. El azul aún tiene una silueta de agarre irregular; no declarar calidad artística final.
- **Pruebas ejecutadas y resultado:** calibrate_native_grip.py en UnrealEditor-Cmd -run=pythonscript -unattended -nullrhi -nosound, salida 0, cuatro casos PASS; py_compile de los dos scripts nuevos. Las 64 pruebas anteriores se conservan, no se repitieron en esta iteración porque no se alteraron los grafos.
- **Evidencia:** native_grip_validation.log; Evidence/Hands/GripNative/{targets,validation,keys,wrist_keys_final,final_save}.json; forward_grip_0.png (rojo), forward_grip_1.png (azul). grip_0/1.png son la orientación vertical descartada. Capturas temporales a inicio 1 s/velocidad 0,001, restaurado 0/1.
- **Decisiones nuevas:** D157, reutilizar rotaciones de agarre calibrado por cuerpo; orientación por marco común de palma. No reexportar modelos ni reemplazar rigs probados.
- **Próximo incremento concreto:** probar contacto contra una empuñadura visible y corregir oposición/contorno del azul y orientación de muñeca con referencia al objeto. Antes de avanzar a locomoción, completar referencia común y aceptación de UEA-002.
- **Punto de reanudación y archivos relevantes:** Scripts/calibrate_native_grip.py genera perfiles; key_native_grip.py recibe BODY, TARGETS y ARM_KEYS del reporte Evidence/Hands/Native/sequence_refresh.json. TARGETS proviene de GripNative/targets.json. key_finger_preview.py es la demostración genérica anterior y sobrescribe esta calibración: no usar para la entrega actual. Respaldo de secuencia en GripNative/LS_ArmRigLab_before.uasset. No modificar Trello.

## Entrega histórica — dedos nativos, 24/10/2026 (posterior al seguimiento de hombros)

- **Hito y tarjeta activos:** UEA-002 en curso. Control FK de dedos implementado y verificado; aceptación artística completa pendiente.
- **Última entrega comprobada:** 30 controles de articulaciones por modelo (60 total), después de IK de brazos. Mismo generador para cuatro manos. LS_ArmRigLab incorpora 300 claves de flexión/reposo, ciclo ~4 s.
- **Versión / renderer / backend:** Unreal 5.8.4; renderer del editor y NullRHI para VM; Chaos sin cambios. RTS Godot sin cambios.
- **Escena principal y comando:** AnimationLab.uproject / mapa AnimationLab / Simular. ArmRigPreview reproduce a velocidad 1 desde 0. Se dejará la simulación activa tras guardar; ver preview_running.json.
- **Implementado y validado:** controles relativos al padre real de cada articulación, escritura proximal a distal, dedos acompañan muñeca. Veinte casos de aislamiento/reversibilidad, 20 repeticiones sin deriva; ningún otro hueso desplazado. Regresiones de brazos 24/24 y padres móviles 20/20, commandlets salida 0. Capturas cercanas de flexión y reposo revisadas.
- **Implementado sin validar:** límites articulares automáticos, controles agregados abrir/cerrar, oposición artística del pulgar, orientación de muñeca y contacto con arma, locomoción, física/reacción a balas. Pose de referencia del azul ya curvada; esta prueba es flexión relativa, no un puño anatómico terminado.
- **Pruebas ejecutadas y resultado / evidencia:** Scripts/validate_finger_controls.py por UnrealEditor-Cmd -run=pythonscript -unattended -nullrhi -nosound; finger_validation.log y Evidence/Hands/Native/{finger_validation,finger_demo_targets}.json. Tests de brazos repetidos: arm_rig_validation.log y arm_parent_validation.log. Evidencia visual flex_final_0/1.png y relaxed_0/1.png, keys_final.json, final_save.json. Capturas usaron inicio temporal 1/2 s y velocidad 0,001; restaurado 0/1.
- **Limitaciones conocidas:** referencia corporal común y torso móvil gráfico siguen pendientes; controles FK transformables aún permiten posiciones fuera de límites. No confundir claves de la demostración con contactos procedurales de arma. Se detuvo PIE para guardar; cambios de secuencia durante PIE no se aceptaron como guardados y se repitieron con PIE=false.
- **Decisiones nuevas:** D156, FK de dedos dentro del rig común; ejes medidos de cadenas reales y pose inicial por cuerpo.
- **Próximo incremento concreto:** calibrar muñeca y oposición del pulgar, crear poses comunes de mano abierta/agarre compatibles con ambos cuerpos antes del contacto de arma. Conservar brazos probados.
- **Punto de reanudación y archivos relevantes:** add_finger_controls.py (inyectar BODY/HAND, Left antes de Right), validate_finger_controls.py (exporta objetivos de demostración), key_finger_preview.py (BODY/TARGETS); controles finger_l/r_<dedo>_1..3. build_arm_rigs.py rechaza borrar una capa de dedos existente; upgrade_arm_parent_motion.py admite esta capa. Respaldo Evidence/Hands/Native/pre_fingers. No modificar Trello.

## Entrega histórica — 24/10/2026 (sustituye el estado de brazos del 23/10)

- **Hito y tarjeta activos:** UEA-002 en curso. Seguimiento de clavículas verificado numéricamente; revisión visual con torso móvil pendiente.
- **Última entrega comprobada:** CR_SoldierRed/Blue proyectan Arm/ForeArm de referencia desde Shoulder inicial a Shoulder actual. Generador común de 17 nodos, sin estiramiento ni realimentación de resultados IK.
- **Versión / renderer / backend:** Unreal 5.8.4 / editor y NullRHI para pruebas VM / Chaos. Godot sin cambios.
- **Escena principal y comando:** AnimationLab.uproject, mapa AnimationLab; Simular reproduce LS_ArmRigLab con torso estático. Regresión: UnrealEditor-Cmd -run=pythonscript -script=Scripts/validate_arm_parent_motion.py -unattended -nullrhi -nosound.
- **Implementado y validado:** 20 casos nuevos (traslación/rotación de pecho/clavícula, 20 solves repetidos y 40 cuadros consecutivos por brazo), más 24 casos anteriores. Cero fallos, ambos commandlets salida 0. Anclaje/objetivo <0,001 cm en casos nuevos. Revisión gráfica de la pose de brazos anterior en simulación.
- **Implementado sin validar:** combinación con clips de locomoción, conservación FK de brazos entrantes, controles nativos de dedos, contactos con armas, colisión/física y calidad artística final. Es IK completo con referencia relativa al hombro; no una mezcla FK/IK.
- **Pruebas ejecutadas y resultado:** regresión previa 12/12 falló por anclaje antiguo (11–15 cm); final 20/20 y suite anterior 24/24 pasan. PIE arrancado/detenido; autoplay restaurado a inicio 0/velocidad 1.
- **Evidencia:** Evidence/Arms/{parent_motion_baseline,parent_motion_validation,rig_validation}.json, parent_motion_smoke.png; arm_parent_validation.log, arm_rig_validation.log, arm_parent_final_save.json. Captura con inicio temporal 1,5 s/velocidad 0,001, sin torso móvil. Respaldo en Evidence/Arms/pre_parent_motion.
- **Limitaciones conocidas:** save_assets([]) devolvió true pese a errores de guardado; se guardaron rutas explícitas, comprobó cambio de archivos y validaron desde procesos nuevos. La consulta restringida ocultó Unreal; no fue un crash. Instancia duplicada del diagnóstico cerrada mediante CloseMainWindow.
- **Decisiones nuevas:** D155, referencia de brazo relativa a clavícula entrante; proporciones originales y ausencia de feedback.
- **Próximo incremento concreto:** controles nativos de dedos y revisión gráfica con torso móvil; luego locomoción/contactos según tarjetas UEA.
- **Punto de reanudación y archivos relevantes:** Scripts/build_arm_rigs.py, upgrade_arm_parent_motion.py y validate_arm_parent_motion.py; docs/tareas/UEA-002.md. Editor disponible, PIE detenido. No modificar Trello.

# Estado del proyecto

Actualizado: 2026-10-23

## Prioridad actual — laboratorio Unreal de animación (23/10/2026)

- **Hito y tarjeta activos:** UEA-002 en curso. Subincremento de Control Rig de brazos verificado con torso estático; la migración del RTS sigue sin decidirse.
- **Última entrega comprobada:** CR_SoldierRed/Blue, cuatro objetivos de muñeca y cuatro polos de codo en total; mismo generador de 17 nodos por perfil. LS_ArmRigLab se reproduce automáticamente al Simular, con evaluación de rigs en ejecución.
- **Versión / renderer / backend:** Unreal 5.8.4 / renderer del editor / Chaos; validador RigVM con NullRHI. Blender 5.2.2 LTS conservado para fuentes/pruebas de manos. RTS Godot 4.7.2 / Forward+ / Jolt intacto.
- **Escena principal y comando:** unreal/AnimationLab/AnimationLab.uproject, mapa /Game/AnimationLab/Maps/AnimationLab; pulsar Simular. ArmRigPreview reproduce LS_ArmRigLab en bucle de ~4 s. Secuencia editable en /Game/AnimationLab/Sequences.
- **Implementado y validado:** solvers de brazo con longitudes originales por cuerpo, stretch=false, orientación de reposo conservada, muñeca/polo independientes y dedos que acompañan a Hand. Veinticuatro casos de ejecución VM, diez repeticiones por caso, sin deriva; torso/piernas e índice local conservados. Mallas HandContactStable siguen activas. Pruebas anteriores de 20 dedos y 4 cilindros conservadas.
- **Implementado sin validar:** capa sobre torso/hombros animados, controles nativos de dedos, referencia común completa, contactos con armas, colisiones del cuerpo, límites articulares físicos y calidad artística final. No hay locomoción, recarga ni reacción a balas nuevas. No se ha creado IK Rig de retargeting.
- **Pruebas ejecutadas y resultado:** build_arm_rigs.py por MCP: dos grafos iguales de 17 nodos, compilados y guardados. validate_arm_rigs.py por UnrealEditor-Cmd: salida 0 y PASS, 24 casos (reposo, delante, centro, polo, giro de muñeca, inalcanzable). Error interior <0,001 mm, variación relativa de longitud <=2,97e-8, giro de muñeca <0,028 grados, cambio de polo desplaza codo >=20,17 cm. Secuencia con dos pistas de rig; revisión gráfica y simulación ejecutadas. Captura intermedia a velocidad temporal 0,01; entrega restaurada a velocidad 1/posición 0. Simulación detenida y guardado confirmado.
- **Evidencia (comando, escena, versión, semilla/configuración y log):** UnrealEditor-Cmd.exe AnimationLab.uproject -run=pythonscript -script=Scripts/validate_arm_rigs.py -unattended -nullrhi -nosound; arm_rig_validation.log, Evidence/Arms/rig_validation.json. arm_rig_build.json, arm_sequence_build.json, arm_autoplay_setup.json, arm_smoke_running.json, arm_final_save.json; imágenes Evidence/Arms, especialmente simulation_midpose.png. Sin semilla; objetivos proporcionales a la longitud del brazo; tolerancias en UEA-002.
- **Limitaciones conocidas:** los getters de segmentos usan referencia inicial; torso estático en esta prueba. Adaptar entrada animada antes de locomoción para no desacoplar brazos del cuerpo. Azul conserva alcance menor (~39 cm frente a ~57 cm rojo), sin alargar huesos. Capturas del visor pueden mostrar el cuadro anterior si se toman antes de actualizar la malla; se revisó ejecución real en simulación. Sin prueba de rendimiento; editor en segundo plano limitó ticks. Aviso PlayerStart del mapa y diagnósticos opcionales de plugins no equivalen a errores del rig.
- **Decisiones nuevas:** D154, un generador de rig con perfiles; secuencia de prueba en vivo. DefaultGame.ini añade regla GameFeatureData sin escaneo, necesaria para una dependencia de toolsets ya instalada; corrige arranque del commandlet.
- **Próximo incremento concreto:** convertir el solver en capa sobre la pose de entrada de torso/hombros, evitando realimentación del resultado anterior; completar controles nativos de dedos y referencia común. Después conectar contactos/locomoción conforme a las tarjetas UEA.
- **Punto de reanudación y archivos relevantes:** docs/tareas/UEA-002.md; unreal/AnimationLab/Scripts/{bootstrap_arm_rigs,build_arm_rigs,validate_arm_rigs,create_arm_sequence}.py; recursos /Game/AnimationLab/Rigs/CR_SoldierRed y CR_SoldierBlue; LS_ArmRigLab. Editor abierto, simulación detenida.

**Continuidad de Godot:** ART-012 quedó implementada sin verificar al cambiar de prioridad. Última suite durante esa iteración: 1159 comprobaciones, 2 fallos (contacto de RCP ART6-02 y centrado de cadera ART2-04). Hubo una regeneración posterior sin repetición completa. No confundir los resultados antiguos de ART-011 con la aceptación de esos assets finales.

**Organización:** modificar Trello únicamente cuando el usuario lo pida expresamente, según su instrucción más reciente. No existe sincronización automática.

## Actualización de arte — ART-001 (2026-10-21)

**Revisión de animación y ragdoll:** los seis ciclos de reposo, marcha, carrera y apuntado ya se repiten (la importación GLB los dejaba en `LOOP_NONE`). La carrera y marcha tienen más fases y oscilación desfasada de cuerpo/arma. Al morir, `SoldierRagdoll` crea once huesos físicos con articulaciones y los deja caer por gravedad en Godot; la animación `death` es respaldo. `test_soldier_visual.gd` comprueba los bucles, frente, evento de daño, simulación y descenso de la cadera. Suite final 518/518, sin errores del motor. Capturas cercanas en `assets/characters/source/`: `godot_blue_run_0.png`…`_5.png`, `godot_blue_fall.png`, `godot_blue_death.png`, `run_contact_sheet.png`. La naturalidad de los ciclos aún requiere valoración humana en movimiento. Decisión D098.

**Corrección posterior a la revisión del usuario:** los dos modelos se orientan ahora hacia el frente lógico de `Soldier`. La carrera tiene apoyos alternos, rebote, inclinación lateral y oscilación del arma sobre un hueso propio; se reproduce a una velocidad acorde con los 6 m/s del sprint. Al morir se reproduce una acción de pérdida de equilibrio, rodillas y caída en vez del giro instantáneo. Cada GLB importa diez animaciones. Capturas nuevas revisadas: `assets/characters/source/godot_blue_run.png` y `godot_blue_death.png` (`tools/capture_character_motion.gd`); inspector de importación y suite repetidos: 506 comprobaciones, 0 fallos, sin avisos del motor. Decisión D097. Continúa pendiente la comprobación manual del usuario en una partida completa.

- **Hito y tarjeta activos:** M3 continúa según RTS-007; [ART-001](../tareas/ART-001.md) es un incremento transversal de presentación, verificado automáticamente y mediante capturas. Sigue pendiente la revisión jugable del usuario.
- **Última entrega comprobada:** dos soldados originales, azul y rojo, con camuflajes diferenciados, cintas de color en brazo y casco, armas de silueta M4/AK moderna, esqueleto y diez acciones. Se muestran en los soldados existentes mediante `SoldierVisual`; la lógica de movimiento, postura, salud y fuego conserva sus autoridades.
- **Versión / renderer / backend:** Blender 5.2.2 LTS para fuentes y exportación GLB; Godot 4.7.2-stable / Forward+ / Jolt para importación y juego.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .` y abrir el campo de pruebas o el laboratorio de posturas.
- **Implementado y validado:** archivos `.blend` y `.glb` de ambos bandos, diez animaciones importadas por personaje, selección de presentación según facción, vinculación de animación a postura, desplazamiento y disparo, caída visual al morir. Capturas de Blender y Godot revisadas.
- **Implementado sin validar:** prueba manual de jugabilidad de ART-001 por el usuario; continúa pendiente el resto de pruebas manuales ya registrado abajo.
- **Pruebas ejecutadas y resultado:** importación de Godot con salida 0 y sin ERROR/WARNING; inspector de ambos GLB: un esqueleto y diez animaciones cada uno; suite: 506 comprobaciones, 0 fallos y ningún error/aviso de motor; capturas de los laboratorios con salida 0.
- **Evidencia:** `character_import.log`, `character_inspect.log`, `character_tests.log`, `character_closeup.log`; `assets/characters/source/{preview_red,preview_blue,godot_blue_standing,godot_blue_crouched}.png`. Comandos y alcance en ART-001. Capturas hechas en Godot 4.7.2 sobre `lab_posture`.
- **Limitaciones conocidas:** primera pasada artística de estilo simplificado. Las animaciones son en el lugar; no contienen locomoción por raíz. No se han creado explosiones ni efectos de terreno en ART-001.
- **Decisiones nuevas:** D096; procedencia y regeneración en `assets/characters/README.md`.
- **Próximo incremento concreto:** revisión jugable de escala, lectura de facción y animaciones en el campo de pruebas; ajustar los modelos con las observaciones del usuario. Efectos de combate/terreno, si se priorizan, deben tener una tarjeta propia.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/ART-001.md`, `tools/build_soldiers.py`, `tools/render_soldier_preview.py`, `tools/inspect_character_import.gd`, `tools/capture_character_preview.gd`, `game/units/soldier_visual.gd`, `game/units/soldier.gd`, `assets/characters/`.

## Fusiles por bando, agarre y recarga — ART-011, 2026-10-23

- **Hito y tarjeta activos:** transversal de presentación, [ART-011](../tareas/ART-011.md) (D148), verificada por pruebas automáticas, hojas de poses y capturas de Godot.
  - Falta la prueba del usuario PM-ART-11 (y PM-ART-10, PM-RTS-32…38).
- **Última entrega comprobada:**
  - sin brazaletes de color;
  - rojo con AK-74 y azul con AK-24 importados, como objeto aparte con física;
  - culata en el hueco del hombro de cada cuerpo y mira a la altura del ojo;
  - manos que siguen el fusil;
  - recarga de AK de pie, de rodillas y tendido, con el cargador al chaleco y de vuelta.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS.
- **Escena principal y comando:**
  - juego: `./Godot_v4.7.2-stable_win64.exe --path .` (laboratorio de posturas o campo de pruebas);
  - regenerar: `blender.exe --background --factory-startup --disable-autoexec --python tools/build_soldiers.py`;
  - capturas: `Godot --path . --resolution 1152x648 --script res://tools/capture_reload.gd -- <carpeta>`.
- **Implementado y validado:**
  - `tools/imported_weapon.py` (nuevo) y `tools/build_soldiers.py`: `POCKET_SHIFT`, `calibrate_cheek`, `place_magazine`, `LEFT_REACH`, manos horneadas, `reload*`;
  - `WeaponProp.set_magazine_offset`, `SoldierVisual` (recarga y cargador) y `WeaponComponent.reload_progress()`;
  - `tests/run_tests.gd -- --suite <texto>` corre solo esas suites;
  - `render_pose_sheet.py ... view=right` (vista de lado).
- **Corrección del agarre (D149), tras la revisión del usuario:**
  - la mano izquierda va adelante: en el rojo, en la empuñadura vertical del riel; en el azul, a la mitad del guardamanos;
  - postura perfilada (`!blade`) y brazos del Azov alargados ×1,35;
  - `Lean.OFFSETS` medidos de nuevo.
- **Implementado sin validar:** prueba del usuario PM-ART-11 (con el agarre nuevo).
- **Pruebas ejecutadas y resultado:**
  - suite completa tras D149: 1153/0, sin errores del motor (`art011_tests.log`). Antes de medir de nuevo `Lean.OFFSETS` falló LN-01: la boca visible quedaba a 0,40 m y la simulada a 0,28;
  - antes, sin D149, también 1153/0, tras ajustar ART4-09 (el AK-24 es más corto);
  - pruebas de 10 minutos (por defecto, `cover`, `bounds`, `field`), repetidas tras D149: 0 violaciones, 0 errores, salida 0 (`art011_soak_*.log`);
  - muñeca izquierda hasta su agarre: 0–1 cm de pie y de rodillas, 2–4 cm tendido.
- **Evidencia:**
  - `art011_build.log`;
  - hojas `assets/characters/source/art011_{red,blue}_{holds,reload}.png`;
  - capturas `art011_godot_red_reload_30.png` y `art011_godot_blue_reload_70.png`.
- **Limitaciones conocidas:**
  - recargar caminando o asomado sigue mostrando la marcha o el asomo;
  - el azul baja mucho la cabeza (30°) y abre algo los dedos de la mano izquierda (su rig de origen es defectuoso);
  - no se midieron de nuevo las zancadas ni `Lean.OFFSETS` tras subir el hueco del hombro; la suite (LN-01/02) pasa;
  - armas sin licencia: solo prototipo local.
- **Decisiones nuevas:** D148 y D149.
- **Próximo incremento concreto:** prueba del usuario PM-ART-11; si se quiere recargar caminando, capas de animación (brazos sobre piernas).
- **Punto de reanudación y archivos relevantes:** `tools/imported_weapon.py`, `tools/build_soldiers.py`, `game/units/weapon_prop.gd`, `game/units/soldier_visual.gd`, `tests/suites/test_reload_visual.gd`, `tools/capture_reload.gd`.

## Soldados nuevos: VDV (rojo) y Azov (azul) — ART-010, 2026-10-23

- **Hito y tarjeta activos:** transversal de presentación, [ART-010](../tareas/ART-010.md) (D146, D147), verificada por pruebas automáticas y hojas de poses.
  - Falta la prueba del usuario PM-ART-10, además de las pendientes PM-RTS-32…38.
  - Después, animaciones de Mixamo (cuando el usuario las descargue) o M4-H (RTS-026).
- **Última entrega comprobada:**
  - rojo con el modelo VDV y azul con el Azov, con el esqueleto, las 60 acciones, los fusiles y la lógica de siempre;
  - tamaño por la articulación de la cadera (0,95 m): rojo 1,91 m, azul 1,81 m (antes 1,89);
  - unos 12 000 triángulos por soldado (el Azov tenía 155 000) y texturas de 1024 px;
  - brazaletes del color del bando en los dos brazos (quitados después en ART-011).
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS.
- **Escena principal y comando:**
  - juego: `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`;
  - regenerar: `blender.exe --background --factory-startup --python tools/build_soldiers.py` (con `-- --procedural`, los soldados anteriores).
- **Implementado y validado:**
  - `tools/imported_soldier.py` (nuevo) y `tools/build_soldiers.py` (esqueleto en las articulaciones del modelo, `CHAIN_FIX`, fusil aparte con `lift`);
  - `call_help` incorporado sobre el codo;
  - `Lean.OFFSETS` medidos de nuevo;
  - `render_pose_sheet.py` con texturas y `scale=`; `measure_lean.py -- red`.
- **Implementado sin validar:** prueba del usuario PM-ART-10 (aspecto en juego, deformación de los brazos del azul).
- **Pruebas ejecutadas y resultado:**
  - suite completa: 1143/0, sin errores del motor (`art010_tests.log`);
  - pruebas de 10 minutos (por defecto, `cover`, `bounds` y `field`): 0 violaciones, salida 0 (`art010_soak_*.log`);
  - zancadas (`measure_strides.py`): iguales a `STRIDE_SPEEDS` (diferencia ≤ 0,2 %).
- **Evidencia:**
  - hojas de poses `assets/characters/source/art010_red.png` y `art010_blue.png`;
  - capturas en Godot (`capture_character_preview.gd`, `capture_combat.gd`), revisadas a ojo;
  - registro de construcción `art010_build.log`.
- **Diagnóstico y correcciones durante la verificación:**
  - GR-01: el pie apoyado patinaba (2,55 m/s) porque la pierna de Mixamo no cuelga recta en reposo. Lo corrige `CHAIN_FIX` (0,05 m/s);
  - la cabeza del VDV apuntaba al suelo (`HeadTop_End` en el origen); medía mal el asomo;
  - texturas del Azov con otros nombres (`TEXTURE_ALIASES`); los mapas de normales solo se emparejan entre sí;
  - D147: ART4-01, ART4-02 y LN-01 ajustadas a las proporciones reales. `HAND_HEIGHT` sigue en 1,1 m: bajarlo rompía HELP-04.
- **Limitaciones conocidas:**
  - **licencias sin aclarar**: los modelos no traen licencia y el Azov parece tener piezas de Call of Duty. Solo para el prototipo local;
  - el rig del Azov tiene el brazo corto (14 cm) y la manga pesada al hombro: no alcanza tanto (la muñeca del gesto de ayuda llega a 0,83 m);
  - al asomarse se ve algo más de pecho que antes;
  - las cajas del ragdoll (`soldier_ragdoll.gd`) siguen con las alturas del cuerpo anterior;
  - GLB de 11–12 MB.
- **Decisiones nuevas:** D146 (modelos importados), D147 (ajustes por proporciones reales).
- **Próximo incremento concreto:** prueba del usuario; luego, retarget de animaciones de Mixamo (FBX «Without Skin»).
- **Punto de reanudación y archivos relevantes:** `tools/imported_soldier.py`, `tools/build_soldiers.py`, `assets/characters/README.md`, `docs/tareas/ART-010.md`, `game/units/lean.gd`.

## Turnos de salida: sin choques al entrar y salir de cobertura — RTS-038 (M4-N), 2026-10-23

- **Hito y tarjeta activos:** M4. [RTS-038](../tareas/RTS-038.md) (D142–D145), verificada por pruebas automáticas.
  - Faltan las pruebas del usuario: PM-RTS-38, 37, 36, 35, 34, 33 y 32.
  - Después, M4-H (RTS-026).
- **Última entrega comprobada:**
  - los que reciben a la vez una orden de moverse comparan sus rutas y salen por turnos: primero quien estorba al otro o pasa por su destino, y en un cruce quien llega antes;
  - al salir de cobertura se ponen de acuerdo (0,6 s quietos, sin caminar en el sitio) y salen de uno en uno cada 0,35 s;
  - los huecos de delante de una marcha son para los que tienen menos ruta, y la salida a lo largo de una fila se aleja de los que siguen sentados;
  - en la fila de la pared, el segundo de un binomio ya no empuja contra un compañero que está en medio;
  - la forma de las rutas sale del despachador a `RouteShaper` (refactor sin cambio de comportamiento).
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`. Probar en el campo de pruebas.
- **Implementado y validado:** TRF-01…TRF-05 (`tests/suites/test_traffic.gd`, nueva, 18/0); regresión completa y pruebas de 10 minutos.
- **Implementado sin validar:** pruebas del usuario (sobre todo si la pausa y el escalonado se ven bien).
- **Pruebas ejecutadas y resultado:**
  - suite completa: 1143/0, sin errores del motor;
  - pruebas de 10 minutos (por defecto, `field`, `cover` y `bounds`): OK, con 0 errores del motor, 0 huérfanos y 0 violaciones.
  - Antes, con una versión intermedia, `cover` dio 1 violación («disparo de A-SOL-04 a B-SOL-03 tapado por el escenario»). No se repitió en 11 ejecuciones más (5 sin cambios y 6 con diagnóstico) ni en la final. Causa sin identificar: ver limitaciones.
- **Evidencia:**
  - registros `rts038_tests.log` y `rts038_soaks.log` (headless, `--fixed-fps 60`, semilla por defecto del laboratorio);
  - sonda de tráfico en el campo, 6 soldados. Contactos (pares-cuadro a < 0,75 m, con uno en marcha) antes → después:

    | Caso | Antes | Después |
    |---|---|---|
    | Entrar a una línea | 34 | 0 |
    | Desde la pared con MOVE | 7 | 0 |
    | Avance desde la pared | 0 | 0 |
    | Avance desde el campo | 139 | 0 |
    | De pared a pared | 61 | 0 |
    | Entrar corriendo | 0 | 0 |

  - sin atascos de 0,5 s o más salvo uno en pared a pared (antes, 1–3 por caso);
  - duración: igual o hasta 2 s más por la pausa y el escalonado; desde la pared con MOVE, 0,7 s menos.
- **Diagnóstico:**
  - cada uno elegía su ruta solo y todos salían en el mismo cuadro, por el sitio o el destino de otro;
  - en una fila todos están a la misma distancia en línea recta y el reparto de huecos salía al azar;
  - la salida a lo largo de la fila rozaba al compañero sentado;
  - el segundo del binomio se pegaba a un sitio ocupado;
  - en `CommandDispatcher` se mezclaba la validación de órdenes con la geometría de las rutas.
- **Correcciones durante la verificación:**
  - MD-01 y FORM-02: quien camina detrás esperaba a que el de delante pasara su destino aunque iba a llegar después igual. Se bajó `ARRIVE_MARGIN` a 2 m y, a un hueco de la marcha, la espera es solo la justa (`to_cover` distingue los puestos de cobertura);
  - TRF-04 mide empujones a < 0,7 m: dos puestos vecinos de una pared están a 0,8 m.
- **Limitaciones conocidas:**
  - solo se coordina cuándo sale cada uno, no la marcha entera; dos que se cruzan sin haberlo previsto se esquivan como antes;
  - quien ya iba en marcha no espera;
  - la pausa de acuerdo también se da en cada salto del avance táctico;
  - una violación de disparo tapado por el escenario apareció 1 vez en 13 ejecuciones de `cover` (con una versión intermedia del código). No se reprodujo y no consta antes; queda en observación.
- **Decisiones nuevas:**
  - D142: turnos de salida (TrafficCoordinator);
  - D143: RouteShaper (refactor);
  - D144: el segundo de la fila no se pega a un sitio ocupado;
  - D145: orden de la columna por la ruta y salida que no roza.
- **Próximo incremento concreto:** pruebas del usuario; después, M4-H (RTS-026).
- **Punto de reanudación y archivos relevantes:**
  - turnos: `game/ai/traffic_coordinator.gd`;
  - rutas: `game/core/route_shaper.gd`, `game/core/command_dispatcher.gd`, `game/units/locomotion.gd`;
  - fila: `game/ai/bounding_advance.gd`;
  - pruebas: `tests/suites/test_traffic.gd`.

## Doble columna y salida en fila de la pared — RTS-037 (M4-N), 2026-10-23

- **Hito y tarjeta activos:** M4. [RTS-037](../tareas/RTS-037.md) (D140 y D141), verificada por pruebas automáticas.
  - Faltan las pruebas del usuario: PM-RTS-37, 36, 35, 34, 33 y 32.
  - Después, M4-H (RTS-026).
- **Última entrega comprobada:**
  - la marcha de grupo va en doble columna (4 m de lado, 4 m de intervalo); se abren al salir, los de detrás aflojan para abrir el intervalo y las columnas se apartan si se juntan;
  - los primeros de cada columna barren el frente y los demás el flanco de su columna, sin guardia alta por llevar a alguien delante;
  - en un avance táctico con todo el escuadrón en fila en una pared, salen uno tras otro desde el borde: binomios de la fila, subida al borde, toque de hombro y salida.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`. Probar en el campo de pruebas.
- **Implementado y validado:** SEC-01 (reescrita), SEC-02, FORM-01, FORM-02, REG-01, STK-01, STK-02 y STK-03; CF-11 ajustada; regresión completa y pruebas de 10 minutos.
- **Implementado sin validar:** pruebas del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 1125/0, sin errores del motor (`test_march_stack` 30/0, `test_cover_front` 33/0);
  - pruebas de 10 minutos (por defecto, `field`, `cover` y `bounds`): OK, con 0 errores del motor, 0 huérfanos y 0 violaciones.
- **Evidencia:**
  - registros `rts037_tests.log` y `rts037_soaks.log` (headless, `--fixed-fps 60`, semilla por defecto del laboratorio);
  - sondas en el campo de pruebas: salida de la pared con 6 en fila; marcha de 6 amontonados.
- **Diagnóstico:**
  - destinos en rejilla de 2 m y marcha en línea recta: iban juntos;
  - la guardia alta por llevar a alguien delante tapaba el sector del flanco;
  - la fila de D139 solo se formaba dentro de un binomio, y en el juego real casi nunca estaban contiguos en la pared.
- **Correcciones durante la verificación:**
  - CF-11 (llegan 4 de 6): las filas de detrás de la doble columna quedaban a más de 6 m del destino. El tramo directo cuenta ahora la distancia a su hueco, y la prueba suma la profundidad de la formación;
  - el punto de la columna podía quedar al otro lado de una pared: solo se usa si se llega casi en línea recta;
  - en los últimos 6 m cada uno va derecho a su hueco.
- **Limitaciones conocidas:**
  - junto a obstáculos las rutas del navmesh coinciden y las columnas se acercan;
  - la salida en fila de toda la pared solo se da si el escuadrón ya está entero a cubierto en la misma cara; tras un reagrupamiento sigue la fila por binomio (D139);
  - un miembro sin puesto en su salto sale después, sin toque;
  - con menos de 4 no hay toque;
  - el grupo también llega en doble columna.
- **Decisiones nuevas:**
  - D140: doble columna, intervalo, flancos;
  - D141: salida en fila de toda la pared.
- **Próximo incremento concreto:** pruebas del usuario; después, M4-H (RTS-026).
- **Punto de reanudación y archivos relevantes:**
  - marcha: `game/core/formation_planner.gd`, `game/core/command_dispatcher.gd`, `game/units/locomotion.gd`, `game/ai/march_discipline.gd`, `game/units/scan_sweep.gd`;
  - avance: `game/ai/bounding_advance.gd`;
  - pruebas: `tests/suites/test_march_stack.gd`.

## Marcha por sectores, rescate a cubierto y toque de hombro — RTS-036 (M4-N), 2026-10-23

- **Hito y tarjeta activos:** M4. [RTS-036](../tareas/RTS-036.md) (D137, D138 y D139), verificada por pruebas automáticas.
  - Faltan las pruebas del usuario: PM-RTS-36, 35, 34, 33 y 32.
  - Después, M4-H (RTS-026).
- **Última entrega comprobada:**
  - la barrida libre va ±29° (antes ±50°);
  - al caminar en grupo con la misma orden, los de delante barren el frente (±11°) y los de los costados su lado (de 17° a 57°); en fila, el primero cubre el frente y los demás se alternan;
  - quien se queda más de 5 m atrás corre hasta alcanzar al grupo;
  - el abatido se atiende en el sitio solo si ya está bien cubierto; si no, lo arrastran a una cobertura que lo cubra (sin enemigos conocidos, se supone uno a 30 m delante de cada cobertura);
  - en el avance por saltos, los que están juntos tras la misma cara forman fila: el de detrás toca el hombro del de delante con la mano izquierda y salen en orden desde el borde.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt. Los GLB se generan con Blender 5.2.2 LTS (60 acciones).
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`. Probar en el campo de pruebas.
- **Implementado y validado:** SEC-01, SEC-02, REG-01, STK-01, STK-02 y RSC-01; MED-08 reescrita; regresión completa y pruebas de 10 minutos; capturas del toque.
- **Implementado sin validar:** pruebas del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 1115/0, sin errores del motor (`test_march_stack` 20/0, `test_bounding_pairs` 15/0 tras corregir su registro de saltos);
  - pruebas de 10 minutos por defecto, `field`, `cover` y `bounds`: OK, 0 errores del motor, 0 huérfanos y 0 violaciones (`field`: 65 saltos y 4 arrastres; `bounds`: 61 saltos);
  - Blender: 60 acciones; la mano llega a `Touch.L` en los cuadros 7 y 10.
- **Evidencia:**
  - registros: `rts036_tests.log` y `rts036_soaks.log` (headless, `--fixed-fps 60`, semilla por defecto del laboratorio);
  - capturas: `assets/characters/source/d139_*.png` (`tools/capture_tap.gd`);
  - sonda en Blender: la mano llega a `Touch.L` en los cuadros 7 y 10, de pie y de rodillas.
- **Correcciones durante la verificación:**
  - las pruebas de tratamiento esperaban un tiempo fijo y ahora el rescatador arrastra primero: esperan a que empiece a tratar (`_until_treating`) y la víctima se pone junto a un puesto de cobertura;
  - RP-01 espera ahora hasta 30 s;
  - BB-01 numeraba los saltos con `bound_count + 1` y en fila juntaba dos saltos en un registro: ahora un salto nuevo empieza con otro binomio o con alguien que ya salió (la lógica del avance era correcta);
  - el punto de descanso del arrastre quedaba a más de 1,2 m del puesto, así que se volvía a arrastrar: `AT_COVER_DISTANCE` pasa a 1,8 m.
- **Limitaciones conocidas:**
  - con TOO_SLOW o sin cobertura a 50 m se atiende en el sitio (doc 09);
  - la fila solo se forma dentro de un elemento de saltos (escuadrones de 4 o más) y tras la misma cara;
  - distancia del toque fija (0,8 m), con el fusil en una mano durante el toque;
  - los sectores solo se aplican caminando (los saltos van corriendo);
  - no se tocaron las limitaciones visuales de RTS-035 (el usuario traerá modelos nuevos).
- **Decisiones nuevas:**
  - D137: sectores en marcha y reagrupamiento;
  - D138: rescate siempre a cubierto;
  - D139: fila y toque de hombro.
- **Próximo incremento concreto:** pruebas del usuario; después, M4-H (RTS-026).
- **Punto de reanudación y archivos relevantes:**
  - lógica: `game/ai/march_discipline.gd`, `game/units/scan_sweep.gd`, `game/units/locomotion.gd`, `game/ai/rescue_planner.gd`, `game/ai/casualty_care.gd`, `game/ai/bounding_advance.gd`;
  - presentación y animación: `game/units/soldier.gd`, `game/units/soldier_visual.gd`, `tools/build_soldiers.py`;
  - pruebas: `tests/suites/test_march_stack.gd`.

## Asomarse inclinado por el canto — RTS-035 (M4-N), 2026-10-23

- **Hito y tarjeta activos:** M4. [RTS-035](../tareas/RTS-035.md) (D134, D135, D136), verificada por pruebas automáticas; faltan las pruebas del usuario (PM-RTS-35, PM-RTS-34, PM-RTS-33 y PM-RTS-32). Después, M4-H (RTS-026).
- **Última entrega comprobada:**
  - el asomo va al canto (pies detrás del extremo), sube el cañón casi vertical, gira hacia la amenaza y se inclina: asoman cabeza, hombro y fusil;
  - por la izquierda, antes pasa el fusil al hombro izquierdo (animación completa de cambio de manos) y al volver lo devuelve;
  - suprimido, lo mismo de rodillas; apunta y dispara inclinado de pie y de rodillas;
  - física: ojos, cabeza, pecho, cadera y boca desplazados lo medido en el modelo (percepción, línea de tiro, disparo e impactos); cápsula de piernas estrecha y cápsula del tronco inclinada; sin sitio para el tronco no se inclina; dispersión × 1,15;
  - disciplina de cañón también quieto, y no dispara con un compañero a menos de 0,15 m de la línea;
  - el doble clic corre al pulsar el segundo clic, por la misma ruta.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS para los GLB (58 acciones).
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, laboratorio de posturas o campo de pruebas (azul tras una pared alta junto a un extremo, rojo delante).
- **Implementado y validado:** LN-01 a LN-04, MD-03, MD-04, RUN-03; regresión completa y pruebas de 10 minutos; capturas.
- **Implementado sin validar:** pruebas del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 1094/0, sin errores del motor (`test_lean` 52/0);
  - pruebas de 10 minutos por defecto, `field`, `cover` y `bounds`: OK, 0 errores del motor y 0 huérfanos;
  - `measure_lean.py`: ojos 0,27/0,29 m de pie y 0,24/0,26 de rodillas.
- **Evidencia:** `rts035_tests.log`, `rts035_soaks.log` (headless, `--fixed-fps 60`, semilla por defecto del laboratorio). Capturas `assets/characters/source/d134_*.png` (`tools/capture_lean.gd`).
- **Correcciones durante la verificación:**
  - la marcha al canto paraba 8 cm antes y los ojos no pasaban el canto (M3-48): se pide un poco más allá (`ARRIVE_OVERSHOOT`);
  - M3-5 apaga también la búsqueda de contacto (D099), que ahora caía dentro de la prueba;
  - al enderezarse con una orden de moverse daba un cuadro de marcha de rodillas (prueba larga `cover`): Soldier pide levantarse antes (regresión en LN-02).
- **Limitaciones conocidas:**
  - durante la transición los puntos se desplazan en línea recta entre derecho e inclinado (la animación no es lineal: unos centímetros de diferencia a mitad);
  - manos por IK sobre el fusil, sin dedos;
  - el giro del torso al barrer sigue siendo el modificador `ScanTwist`, sin animación propia;
  - la pierna delantera puede asomar un poco en el canto;
  - la guardia alta normal (40°) aún puede meter la punta del cañón en una pared alta a 0,6 m (en el canto no: 70°);
  - el primer clic del doble clic sigue empezando a caminar durante el tiempo del doble clic;
  - no hay alternativa de salir del todo a asomarse: con punto de asomo, siempre inclinado; los puntos de asomo fijos del laboratorio de cobertura no se cambiaron.
- **Decisiones nuevas:** D134 (asomo inclinado), D135 (disciplina de cañón quieto y al disparar) y D136 (doble clic al pulsar; misma marcha a otro paso).
- **Próximo incremento concreto:** pruebas del usuario; después M4-H (RTS-026).
- **Punto de reanudación y archivos relevantes:** `game/units/lean.gd`, `game/ai/peek_controller.gd`, `game/units/soldier.gd`, `game/units/soldier_visual.gd`, `game/combat/fire_control.gd`, `game/units/scan_sweep.gd`, `tools/build_soldiers.py`, `tools/measure_lean.py`, `tests/suites/test_lean.gd`.

## Sin apuntarse por la espalda y correr con doble clic — RTS-034 (M4-N), 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-034](../tareas/RTS-034.md) (D132, D133), verificada; faltan las pruebas del usuario (PM-RTS-34, PM-RTS-33 y PM-RTS-32). Después, M4-H (RTS-026).
- **Última entrega comprobada:**
  - quien camina con un compañero a menos de 4 m delante va en guardia alta y mira por su costado libre, nunca a su espalda;
  - doble clic derecho en el suelo: la selección corre (o ocupa corriendo la cobertura junto al clic);
  - carrera nueva en guardia baja, con tronco, hombros, brazos, fusil y cabeza en movimiento, sin barrer.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS para los GLB.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas; escuadrón azul en avance directo, clic derecho a lo largo de su línea (en fila) y doble clic derecho para correr.
- **Implementado y validado:** MD-01, MD-02, RUN-01 y RUN-02; zancadas medidas; regresión completa y pruebas de 10 minutos; capturas.
- **Implementado sin validar:** pruebas del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 1038/0, sin errores del motor;
  - pruebas de 10 minutos por defecto, `field`, `cover` y `bounds`: OK, 0 errores del motor y 0 huérfanos;
  - `measure_strides.py`: `run` 6,091 m/s, `walk_high` 3,550 m/s.
- **Evidencia:** `rts034_tests.log`, `rts034_soaks.log` (headless, `--fixed-fps 60`, semilla por defecto del laboratorio). Capturas `assets/characters/source/d132_*.png` y `d133_*.png` (`tools/capture_run.gd`, `tools/capture_muzzle.gd`).
- **Limitaciones conocidas:**
  - la disciplina de cañón es solo al caminar;
  - el doble clic da antes, durante unas décimas, la orden del primer clic al paso.
- **Decisiones nuevas:** D132 (disciplina de cañón) y D133 (correr con doble clic y carrera en guardia baja; corriendo ya no barre, cambia D131).
- **Próximo incremento concreto:** pruebas del usuario; después M4-H (RTS-026).
- **Punto de reanudación y archivos relevantes:** `game/units/scan_sweep.gd`, `game/units/soldier_visual.gd`, `game/ui/command_input.gd`, `game/core/command_dispatcher.gd`, `tools/build_soldiers.py`, `tests/suites/test_advance_flow.gd`.

## Avanzar sin trabarse y barriendo con el arma — RTS-033 (M4-N), 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-033](../tareas/RTS-033.md) (D130, D131), verificada; falta la prueba del usuario (PM-RTS-33, y la PM-RTS-32 que sigue pendiente). Después, M4-H (RTS-026).
- **Última entrega comprobada:**
  - En los avances por binomios nadie se traba con un compañero:
    - quien deja un puesto en una pared sale primero hacia atrás;
    - los de una pareja no se cruzan los puestos;
    - quien llega junto a un compañero sentado da la llegada por buena;
    - quien tiene a un compañero quieto tapándole el paso lo rodea por el lado libre.
  - Al avanzar (directo o táctico), cada soldado barre con el fusil y la mirada a los dos lados de su marcha: ±50° caminando y ±25° corriendo, cada uno a su ritmo. La percepción usa esa mirada.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas; escuadrón azul, avance táctico o directo, clic derecho lejos; F3 muestra los conos de visión.
- **Implementado y validado:** AF-01, AF-02 y SW-01 a SW-04; regresión completa y pruebas de 10 minutos; capturas.
- **Implementado sin validar:** prueba del usuario (PM-RTS-33).
- **Pruebas ejecutadas y resultado:**
  - suite completa: 1031/0, sin errores del motor;
  - `test_advance_flow` 22/22 y `test_suppression_levels` 20/20;
  - pruebas de 10 minutos por defecto, `field`, `cover` y `bounds`: OK, 0 errores del motor y 0 huérfanos;
  - diagnóstico de atascos (6 azules en el campo, 4 destinos, sucesivos y alternos, 4 repeticiones): 0 BLOCKED en 32 avances (antes, 1–2 por avance en sucesivos).
- **Evidencia:** `rts033_tests.log`, `rts033_soaks.log` (headless, `--fixed-fps 60`, semilla por defecto del laboratorio). Capturas `assets/characters/source/d131_sweep_1.png` y `d131_sweep_3.png` (`tools/capture_sweep.gd`, ventana 1152×648).
- **Limitaciones conocidas:**
  - la barrida no se reparte por sectores entre los soldados (T11, con formaciones);
  - el rodeo solo esquiva a soldados quietos;
  - la barrida es un giro de columna y pecho sobre la animación de caminar o correr, sin animación propia.
- **Decisiones nuevas:** D130 (salida por detrás, puestos sin cruzar, llegada asentada y rodeo) y D131 (barrida con el arma). Se descartó alejar los puestos de las esquinas: quitaba sitios y con el rodeo no hace falta.
- **Próximo incremento concreto:** pruebas del usuario PM-RTS-32 y PM-RTS-33; después M4-H (RTS-026).
- **Punto de reanudación y archivos relevantes:** `game/units/locomotion.gd`, `game/units/scan_sweep.gd`, `game/units/scan_twist.gd`, `game/core/command_dispatcher.gd` (`_departure_for`), `game/ai/squad_controller.gd` (`_uncross`), `tests/suites/test_advance_flow.gd`, `tools/capture_sweep.gd`.

## Saltos por binomios — RTS-032 (M4-N), 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-032](../tareas/RTS-032.md) (M4-N, D129, [14](../14-tacticas-de-infanteria.md)), verificada; falta la prueba del usuario (PM-RTS-32). Después, M4-H (RTS-026).
- **Última entrega comprobada:** el avance táctico se mueve por binomios.
  - Con 4 soldados o más, el escuadrón se parte en parejas de vecinos; salta una pareja y cubren las demás.
  - Saltos sucesivos (por defecto: la vanguardia siempre delante) o alternos (la más retrasada adelanta), con el botón «Saltos» del panel.
  - El binomio del líder no abre el avance, y nadie sale si ninguno de los que cubren está quieto y sin suprimir.
  - Apoyo mutuo: cada sitio queda a ≤ 30 m de alguien que cubre.
  - La pareja busca sitios juntos, prefiere estar a 10 m de las otras y evita cruzar por delante de quien cubre.
  - La ficha dice «· binomio N».
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas; en el panel, «Avance: táctico» y «Saltos: sucesivos / alternos»; clic derecho lejos.
- **Implementado y validado:** BB-01 a BB-09, regresión de los avances (M3-29 a M3-31, CF-01 a CF-14) y captura.
- **Implementado sin validar:** prueba del usuario (PM-RTS-32).
- **Pruebas ejecutadas y resultado:**
  - suite completa 1009/0;
  - pruebas de 10 minutos por defecto, `cover` y `bounds`: OK;
  - `field`: 1 fallo en 5 ejecuciones (violación del rescate, ver limitaciones); las otras 4, OK.
- **Evidencia:**
  - `rts032_tests.log` y `rts032_soaks.log`;
  - `assets/characters/source/d129_pairs_{moving,done}.png` (`tools/capture_pairs.gd`);
  - cifras en RTS-032.
- **Limitaciones conocidas:**
  - Violación intermitente del rescate en una prueba de 10 minutos de `field`: «B-SOL-05 en tratamiento con B-SOL-02 abatido o lejos», ronda 22, 59 muestras. La prueba no es determinista y no se reprodujo en 4 repeticiones. Queda un diagnóstico `[DIAG]` en `tests/support/combat_soak.gd`. Es de `CasualtyCare` / `HealthComponent`, no del avance, pero no está demostrado que sea anterior a este cambio.
  - La separación de 10 m y no cruzar por delante de quien cubre son preferencias, no reglas estrictas.
  - El médico aún no es un papel (M4-M).
- **Decisiones nuevas:** D129 (con los saltos sucesivos por defecto).
- **Próximo incremento concreto:** M4-H (RTS-026): derribo, conmoción, ragdoll que se desploma, soltar y recoger el arma.
- **Punto de reanudación y archivos relevantes:**
  - `docs/tareas/RTS-032.md`;
  - `game/ai/bounding_advance.gd` y `game/ai/squad_controller.gd`;
  - `tests/suites/test_bounding_pairs.gd`;
  - `tests/support/combat_soak.gd` (`[DIAG]`).

## Tácticas de infantería de referencia — D129, 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-032](../tareas/RTS-032.md) (M4-N, saltos por binomios), lista; va antes de M4-H.
- **Última entrega comprobada:** solo documentación.
  - [14](../14-tacticas-de-infanteria.md) resume las tácticas del «Manual Táctico Básico de Infantería» (Compañía Eagle, 2014), leído completo desde Chrome. Incluye la tabla T1–T19 de lo que hacemos hoy y su tarjeta.
  - Roadmap con M4-N y AGENTS con la referencia al doc 14.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt (sin cambios de código).
- **Escena principal y comando:** sin cambios respecto a RTS-025.
- **Implementado y validado:** nada nuevo en código.
- **Implementado sin validar:** —
- **Pruebas ejecutadas y resultado:** ninguna (solo documentos).
- **Evidencia:** el texto del manual se leyó en la pestaña de Studocu; no se guardó copia en el repositorio.
- **Limitaciones conocidas:** las figuras de posturas y saltos (41–58) son imágenes sin texto; no se usaron.
- **Decisiones nuevas:** D129.
- **Próximo incremento concreto:** RTS-032: binomios en `BoundingAdvance`, saltos alternos o sucesivos, apoyo mutuo, líder protegido, separación de 10 m y paso por detrás de quien cubre.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/RTS-032.md`, `game/ai/bounding_advance.gd`, `game/ai/squad_controller.gd`, `tests/suites/test_cover_front.gd`.

## Explosión con metralla y onda — RTS-025 (M4-G), 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-025](../tareas/RTS-025.md) (M4-G), primera tarjeta de D128: el usuario adopta todas las mecánicas de Defilade salvo la nieve y la bomba nuclear ([13](../13-mecanicas-de-referencia-defilade.md)). Verificada; falta la prueba del usuario (PM-RTS-25).
- **Última entrega comprobada:**
  - `ExplosionService`: la metralla son 400 rayos con la misma física que las balas, así que la pared tapa y tumbarse protege.
  - La onda mata dentro de 2 m si hay línea al pecho.
  - El daño pasa por DamageService («fragment» y «blast») y la explosión suprime a quien está cerca.
  - F6 en el laboratorio hace explotar una granada de prueba en el cursor.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas, F6 con el cursor sobre el suelo.
- **Implementado y validado:** EX-01 a EX-07 y captura con F6 real.
- **Implementado sin validar:** prueba del usuario (PM-RTS-25).
- **Pruebas ejecutadas y resultado:** suite completa 994/0; pruebas de 10 minutos por defecto, field, cover y bounds OK (0 errores, 0 huérfanos).
- **Evidencia:**
  - `rts025_tests.log` y `rts025_soaks.log`;
  - `assets/characters/source/d128_explosion_{flash,after}.png`;
  - tabla de probabilidades en RTS-025.
- **Limitaciones conocidas:**
  - No derriba ni conmociona (M4-H).
  - Nadie lanza granadas (M4-I).
  - Efecto provisional, sin sonido ni cráter (M5-T).
- **Decisiones nuevas:** D128 (mecánicas de Defilade; muerte definitiva; multijugador después de M10).
- **Próximo incremento concreto:** M4-H (RTS-026): la onda derriba sin lanzar lejos, conmoción como eje propio (tambaleo, peor puntería, soltar y recoger el arma), ragdoll que se desploma.
- **Punto de reanudación y archivos relevantes:**
  - `docs/13-mecanicas-de-referencia-defilade.md`;
  - `game/combat/explosion_service.gd`;
  - `game/units/soldier_ragdoll.gd` (para M4-H);
  - `tests/suites/test_explosions.gd`.

## El avance táctico se ejecuta siempre y es prudente — RTS-024, 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-024](../tareas/RTS-024.md) (D127), pedida por el usuario: «el avance táctico no se ejecuta, siempre es directo». Verificada con pruebas automáticas y pruebas de 10 minutos; falta la prueba con ratón real (PM-RTS-24). Siguiente: M4-F.
- **Última entrega comprobada:**
  - Causa del fallo: junto a una cobertura (casi todo el campo) el clic ocupaba la cobertura antes de mirar el modo. Ahora, en táctico, el clic siempre avanza por saltos; el último salto va al lado de la cobertura donde se hizo clic.
  - No saltan si alguno de los que saldrían está suprimido o tras una baja (8 s); mientras, el otro elemento suprime.
  - En la reacción, quien ya está a cubierto del enemigo se queda y dispara; los demás buscan hasta 3 coberturas, y si no hay ninguna se tienden. La reacción también se mira al dar la orden.
  - El reagrupamiento puede usar varias coberturas, nunca más de 3 m hacia atrás, y la vista previa lo muestra igual.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas, botón «Avance: táctico».
- **Implementado y validado:** todo lo anterior (CF-02, CF-03, CF-06, CF-12, CF-13, CF-14).
- **Implementado sin validar:** prueba manual con ratón real (PM-RTS-24); no se rehízo la captura de la vista previa.
- **Pruebas ejecutadas y resultado:** suite completa 987/0; `test_cover_front` 4 corridas seguidas sin fallos; pruebas de 10 minutos por defecto, field, cover y bounds OK (0 errores, 0 huérfanos).
- **Evidencia:** `rts024_tests.log`, `rts024_soaks.log`; medición de bajas (8 semillas × 45 s) en RTS-024 y D127.
- **Limitaciones conocidas:**
  - La vista previa no sabe del enemigo ya conocido.
  - Tras una pared alta, agachados, a veces no tienen línea para suprimir.
  - Bajo fuego continuo el avance espera indefinidamente (el jugador puede dar otra orden).
- **Decisiones nuevas:** D127; después, D128 (mecánicas de Defilade, doc 13).
- **Próximo incremento concreto:** prueba del usuario (PM-RTS-24). Por D128, M4 sigue con M4-G (RTS-025, explosión con onda y metralla) a M4-M y cierra con M4-F; ver [13](../13-mecanicas-de-referencia-defilade.md).
- **Punto de reanudación y archivos relevantes:** `game/ai/bounding_advance.gd`, `game/ai/squad_controller.gd`, `game/ai/posture_controller.gd`, `game/ui/command_input.gd`, `game/ui/cover_preview.gd`, `tests/suites/test_cover_front.gd`.

## Avance directo o táctico, lado de cobertura a elección y reacción al enemigo — RTS-023, 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-023](../tareas/RTS-023.md) (D126), pedida por el usuario. Verificada con pruebas automáticas, pruebas de 10 minutos y captura; falta la prueba con ratón real (PM-RTS-23). Siguiente: M4-F.
- **Última entrega comprobada:**
  - Botón «Avance: directo / táctico» por escuadrón (por defecto directo). En táctico, el clic derecho en el suelo avanza por saltos; se quita Ctrl + Alt.
  - El jugador elige el lado de la cobertura con el clic, también el que da al enemigo.
  - En el avance táctico, con el enemigo de un lado del que no se cubren, todos se ponen a cubierto de él y siguen avanzando con ese frente.
  - Sin más coberturas y sin enemigo conocido, el último tramo va directo; con enemigo conocido se quedan a cubierto.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas.
- **Implementado y validado:**
  - `Squad.tactical_advance`, `SquadPanel.toggle_advance`, `CommandInput._issue_move` y `CoverPreview.mode_for` con el modo táctico.
  - `SquadController.plan_react` y `threat_front`.
  - `BoundingAdvance`: fases REACT y DIRECT.
- **Implementado sin validar:** prueba con ratón real del usuario (PM-RTS-23).
- **Pruebas ejecutadas y resultado:**
  - Suite completa: 980/0.
  - `test_cover_front`: 26/0 (CF-10 reacción: 6 de 6 a cubierto del flanco; CF-11 tramo directo: llegan 6 de 6).
  - `test_lab_bounds`: 36/0.
  - Pruebas de 10 minutos por defecto, field, cover y bounds: OK, 0 errores, 0 huérfanos.
  - `test_lab_orders` falló una vez en «cruce de pared» (intermitente ya conocido, no relacionado); sola pasó 3/3.
- **Evidencia:** `assets/characters/source/d126_tactical_preview.png` (`tools/capture_cover_preview.gd`).
- **Limitaciones conocidas:**
  - En el campo casi no hay coberturas que tapen del oeste o del este: ante un flanco así solo se cubren los que caben.
  - El reagrupamiento inicial puede repartir al escuadrón entre varias coberturas.
  - La reacción corre sin fuego de cobertura.
- **Decisiones nuevas:** D126.
- **Próximo incremento concreto:** prueba del usuario (PM-RTS-22 y 23); luego M4-F (mando enemigo).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/RTS-023.md`, `game/ai/bounding_advance.gd`, `game/ai/squad_controller.gd`, `game/ui/command_input.gd`, `game/ui/squad_panel.gd`, `tests/suites/test_cover_front.gd`.

## Cobertura continua: cubrirse en cualquier tramo — RTS-022, 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-022](../tareas/RTS-022.md) (D125), pedida por el usuario tras RTS-021. Verificada con pruebas automáticas, pruebas de 10 minutos y capturas; falta la prueba con ratón real (PM-RTS-22). Siguiente: M4-F.
- **Última entrega comprobada:** las paredes, cajas y sacos ya no tienen puestos fijos. Los sitios se generan al momento en cualquier tramo de la cara, cada 0,8 m desde donde apunta el jugador o donde está el soldado. Un sitio reservado ocupa lo que un cuerpo (0,75 m). La línea de un escuadrón se agrupa en torno al clic. Los asomos de paredes altas llegan a 2 m de su extremo.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas.
- **Implementado y validado:** `CoverVolume.faces`, `CoverService.candidates_near`/`blocking_holder`/`held_spots`/`is_near_surface`/`surfaces`, y la caducidad de los sitios no reservados. Consumidores: `SquadController` (línea agrupada junto al clic, bloqueo por cuerpo), `AutonomousCover`, `ContactSearch`, `CasualtyCare` y `CoverDebugView` (F4 dibuja las caras).
- **Implementado sin validar:** prueba con ratón real del usuario (PM-RTS-22).
- **Pruebas ejecutadas y resultado:**
  - Suite completa: 976/0.
  - `test_lab_field` (M3-36 y M3-37 rehechas): 31/0.
  - `test_cover_front` con CF-09: 22/0.
  - Llegadas con `probe_rows.gd` (cuatro órdenes de línea en el campo): 20/20 en dos corridas y 19/20 en otra (el campo sortea semilla).
  - Pruebas de 10 minutos por defecto, bounds, field y cover: OK, 0 errores del motor, 0 huérfanos.
  - El campo solo tarda 138 s de tiempo real por 10 min simulados (antes 115 s).
- **Evidencia:** `tools/capture_cover_preview.gd` → `assets/characters/source/d125_wall_west.png` y `d125_wall_east.png` (el cursor en cada extremo de la misma pared; los círculos lo siguen).
- **Limitaciones conocidas:**
  - Los IDs `CV-NN` de los sitios generados ya no son estables entre partidas.
  - La caché de altura de cobertura de `PostureController` guarda una entrada por sitio y no se purga.
  - El campo es ≈ 20 % más lento en las pruebas de 10 minutos.
  - Siguen las limitaciones de RTS-021.
- **Decisiones nuevas:** D125.
- **Próximo incremento concreto:** prueba del usuario (PM-RTS-20, 21 y 22); luego M4-F (mando enemigo: defensa, reserva y contraataque por escuadrones).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/RTS-022.md`, `game/ai/cover_service.gd`, `game/ai/cover_volume.gd`, `game/ai/squad_controller.gd`, `tests/suites/test_lab_field.gd`, `tests/suites/test_cover_front.gd`.

## Reagrupar antes del avance, cubrirse con un clic derecho y balística — RTS-021, 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-021](../tareas/RTS-021.md) (D124), correcciones pedidas por el usuario tras probar RTS-020. Verificada con pruebas automáticas, cuatro pruebas de 10 minutos y capturas; falta la prueba con ratón real (PM-RTS-21). Siguiente: M4-F.
- **Última entrega comprobada:** el avance por saltos desde campo abierto empieza con todos corriendo a la primera cobertura del frente; con selección, el cursor junto a una cobertura muestra los puestos sin teclas y el clic derecho los ocupa; la balística detrás de paredes se midió y es correcta.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas.
- **Implementado y validado:** `SquadController.plan_rally`/`is_near_cover`, fase RALLY de `BoundingAdvance`, clic derecho junto a cobertura en `CommandInput`, `CoverPreview` sin teclas.
- **Implementado sin validar:** prueba con ratón real del usuario (PM-RTS-21).
- **Pruebas ejecutadas y resultado:** `test_cover_front.gd` 21/0 (tres corridas); suite completa 971/0 (la corrida anterior tuvo 1 fallo intermitente en `test_lab_orders`, «junto a la caja», no relacionado: sola pasó 3/3); pruebas de 10 minutos por defecto, bounds, field y cover OK, 0 errores del motor, 0 huérfanos. Balística (400 disparos a 30 m, dispersión real): pared de 1,3 m agachado 0–1 impactos a 0,2/1,2/2,5 m; sacos de 1,0 m tendido 0, agachado ≈ 8 % (cabeza). Segunda fila de puestos medida y descartada (17–18/20 llegan, contra 20/20 con una fila).
- **Evidencia:** `tools/capture_cover_preview.gd`: `assets/characters/source/d124_hover_preview.png`, `d124_rally_preview.png`.
- **Limitaciones conocidas:** agachado tras cobertura baja asoma la cabeza (la IA no se tiende por eso); el reagrupamiento corre sin fuego de cobertura; la vista previa también sale con el cursor sobre un enemigo o herido junto a una cobertura.
- **Decisiones nuevas:** D124.
- **Próximo incremento concreto:** prueba del usuario (PM-RTS-18, 20 y 21); luego M4-F.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/RTS-021.md`, `game/ai/bounding_advance.gd`, `game/ai/squad_controller.gd`, `game/ui/command_input.gd`, `game/ui/cover_preview.gd`, `tests/suites/test_cover_front.gd`.

## Cubrirse del frente, vista previa de puestos y orden de rescate — RTS-020, 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-020](../tareas/RTS-020.md) (D123), correcciones pedidas por el usuario tras probar RTS-018. Verificada con pruebas automáticas, tres pruebas de 10 minutos y capturas; falta la prueba con ratón real (PM-RTS-20). Siguiente: M4-F.
- **Última entrega comprobada:**
  - el avance por saltos (Ctrl + Alt + clic derecho) solo ocupa puestos con la cobertura entre el soldado y el destino (frente fijado al dar la orden);
  - la línea de cobertura (Ctrl + clic derecho) se pone de cara a las amenazas conocidas o, sin ellas, a la marcha; si no caben, usa la cobertura siguiente en vez de la cara expuesta;
  - manteniendo Ctrl (o Ctrl + Alt) con selección, círculos verdes en los puestos que ocuparían, sin hacer clic (rojo si no hay);
  - la orden de RCP o tratamiento del jugador manda al que llega antes de los seleccionados, con marca verde; el clic sobre el caído vale en todo el cuerpo con zoom y también sobre un estabilizado.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .`, campo de pruebas.
- **Implementado y validado:** `SquadController.faces_front`/`line_front`/`plan_bound(..., front)`, `BoundingAdvance.front_of`/`plan_first_bound`, `CoverPreview`, `_apply_aid` por menor ETA, elección del caído en `CommandInput`.
- **Implementado sin validar:** prueba con ratón y teclado reales del usuario (PM-RTS-20).
- **Pruebas ejecutadas y resultado:** `test_cover_front.gd` 13/0; suite completa 963 comprobaciones, 0 fallos; pruebas de 10 minutos `bounds`, `field` y `cover`: OK, 0 errores del motor, 0 huérfanos. Diagnóstico del rescate manual con clics reales (`Input`/`push_input`): la política funcionaba; el fallo visible era la orden del jugador (ver tarjeta).
- **Evidencia:** `tools/capture_cover_preview.gd` (campo de pruebas, semilla por defecto, 1152 × 648): `assets/characters/source/d123_cover_preview_line.png` (Ctrl: 3 detrás de los sacos y 3 en la cobertura siguiente, del lado opuesto a los rojos) y `d123_cover_preview_bounds.png` (Ctrl + Alt: primer salto).
- **Limitaciones conocidas:** con Ctrl, si no hay puestos de cara al frente para todos, los que sobran se quedan (rechazados con motivo); el frente del avance no cambia si aparece un enemigo por un flanco; la vista previa se recalcula como mucho cada 0,15 s.
- **Decisiones nuevas:** D123.
- **Próximo incremento concreto:** prueba del usuario (PM-RTS-18 y PM-RTS-20); luego M4-F (mando enemigo: defensa, reserva, contraataque con escuadrones).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/RTS-020.md`, `game/ai/squad_controller.gd`, `game/ai/bounding_advance.gd`, `game/ui/cover_preview.gd`, `game/core/command_dispatcher.gd`, `game/ui/command_input.gd`, `tests/suites/test_cover_front.gd`.

## Escuadrones de 6, rescate prudente o manual y minimapa — RTS-018 y RTS-019, 2026-10-22

- **Hito y tarjeta activos:** M4. [RTS-018](../tareas/RTS-018.md) (D121) y [RTS-019](../tareas/RTS-019.md) (D122), verificadas con pruebas automáticas, cuatro pruebas de 10 minutos y capturas. Falta que el usuario las pruebe con ratón real (PM-RTS-18). Siguiente: M4-F.
- **Última entrega comprobada:**
  - los soldados aparecen en escuadrones de 6 (campo de pruebas 6 contra 6; laboratorio de heridos, 6 azules); los añadidos entran en el primer escuadrón con sitio o abren otro;
  - doble clic en un soldado selecciona su escuadrón; un clic, solo a ese soldado;
  - panel de escuadrones abajo al centro: nombre, capaces/miembros, heridos, botón «Rescate: automático / manual» y «Unir a…» (capaces juntos ≤ 6);
  - rescate prudente por defecto: solo su escuadrón (otro, si en el suyo no queda nadie capaz), no suprimidos, y con el herido a la vista de una amenaza conocida solo si alguien puede cubrirlo con fuego; manual: nadie va solo, aviso en el registro;
  - minimapa abajo a la derecha: coberturas, azules, heridos en naranja latiendo, enemigos solo vistos o recordados, recuadro de la cámara; clic o arrastre centra la cámara.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → campo de pruebas o laboratorio de heridos.
- **Implementado y validado:** `Squad`, `SquadRoster`, `SquadPanel`, `Minimap`; política en `CasualtyCare`; `SelectionController.select_squad(_at)`; `TacticalCamera.center_on`; `Lab.squads/squad_panel/minimap/map_rect`; 6 por bando en `LabField` y `LabMedical`.
- **Implementado sin validar:** prueba con ratón real del usuario.
- **Pruebas ejecutadas y resultado:**
  - `test_squads.gd` (SQ-01 a SQ-05, RP-01 a RP-04, SP-01, MM-01 a MM-04): 32/0;
  - suite completa: **950 comprobaciones, 0 fallos**. Ajustadas: CPR-01 (busca la última orden CPR: ahora hay fuego de cobertura después), CPR-03 (los dos azules nuevos también con órdenes), RES-02 (política IMMEDIATE, la conducta de D102), LAB-MED-01 y HELP-03 (6 azules), M3-39 de `test_lab_field` (centra la cámara antes de hacer clic: el panel y el minimapa se quedan los clics de abajo de la pantalla);
  - pruebas de 10 minutos (por defecto, `field` 6 contra 6, `cover`, `bounds`): las cuatro OK, 0 errores del motor, 0 huérfanos.
- **Evidencia:** `tools/capture_squads.gd`; `assets/characters/source/d121_squads_start.png` (escuadrón seleccionado, panel y minimapa) y `d122_minimap_casualty.png` (escuadrón en manual, herido en naranja, cámara centrada desde el minimapa).
- **Limitaciones conocidas:**
  - «expuesto» solo mira si una amenaza conocida ve al herido, no la ruta del rescatista;
  - en combate intenso, en prudente puede no ir nadie (el jugador decide); los críticos tienen 20 s;
  - no hay teclas para escuadrones (1–5 son de las herramientas) ni órdenes desde el minimapa;
  - el texto de ayuda del HUD es largo y ocupa la izquierda; sin tocar en esta tarjeta.
- **Decisiones nuevas:** D121, D122 (doc 09 actualizado: política de rescate por escuadrón).
- **Próximo incremento concreto:** M4-F (mando enemigo: defensa, reserva y contraataque), repartiendo escuadrones.
- **Punto de reanudación y archivos relevantes:** `docs/tareas/RTS-018.md`, `docs/tareas/RTS-019.md`, `game/ai/squad.gd`, `game/ai/squad_roster.gd`, `game/ai/casualty_care.gd`, `game/ui/squad_panel.gd`, `game/ui/minimap.gd`, `game/ui/selection_controller.gd`, `content/maps/labs/lab.gd`, `tests/suites/test_squads.gd`, `tools/capture_squads.gd`.

## Pasos sin patinar, guardia alta a cubierto y subida del fusil — ART-009, 2026-10-22

- **Hito y tarjeta activos:** M4 (transversal). [ART-009](../tareas/ART-009.md) (D118, D119, D120), implementada con pruebas automáticas y capturas; las seis limitaciones están corregidas (D120). Falta que el usuario la mire (PM-ART-04).
- **Última entrega comprobada:**
  - los ciclos de pasos (caminar, correr, disparar caminando, herido, de espaldas, arrastrando, sin fusil, con el fusil a la espalda) se generan con el pie apoyado fijo en el suelo y se reproducen a la velocidad real del soldado: el pie apoyado pasa de patinar ~2,6 m/s a 0,06 m/s caminando y 0,2 m/s corriendo;
  - caminar al paso es un trote corto con el fusil al hombro y la cabeza baja («limpiando apuntando»);
  - quien va por su fusil tras ser tratado gira dando pasos en el sitio (180°/s como mucho), camina cuando ya mira hacia él y se coloca con pasos cortos;
  - en su puesto de cobertura, guardia alta de pie y de rodillas; al descubierto, guardia baja;
  - al asomarse o empezar a disparar, sube el fusil con recorrido (lo empuja, culata al hombro, cabeza a la mira) en 10/24 s y no dispara antes; lo mantiene 1 s y lo baja con el mismo recorrido al revés.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de posturas (guardia alta y subida tras las paredes; pasos), laboratorio de heridos (ir por el fusil).
- **Implementado y validado:** `gait()`/`leg_ik()` y las acciones nuevas en `tools/build_soldiers.py`; `tools/measure_strides.py`; `SoldierVisual` (`STRIDE_SPEEDS`, escala por velocidad medida, `_start_at_first_key`, guardia `Carry`, subidas y bajadas); `FireControl` (`is_shouldered`, `is_raising`, `hold_aim`, `RAISE_SECONDS`, `LOWER_DELAY_SECONDS`); `PeekController` mantiene el fusil al hombro asomado; `SoldierRecovery` (`stepping`, giro limitado, pasos cortos); `Lab` pasa `cover` a la presentación.
- **Implementado sin validar:** revisión del usuario.
- **Pruebas ejecutadas y resultado:**
  - Blender: `measure_strides.py` → walk 3,552, walk_aim 1,620, walk_empty 1,212, walk_slung 3,552, wounded_walk 2,640, run 6,094, walk_back −1,005, drag −1,020 m/s; deslizamiento ≤ 0,001 m por cuadro;
  - `test_gait_and_raise.gd` (GR-01, GR-01b, GR-02, GR-03, GR-04): 23/0;
  - suite completa: 909 comprobaciones, 0 fallos (última ejecución). Ajustadas por D119: ventanas de test_lab_suppression y test_lab_fire_support (+ RAISE_SECONDS), test_lab_field M3-38 observa 45 s (antes 30: con la subida, en 30 s no llegaban dos a la misma cara), y la comprobación de zonas de `combat_soak.gd` solo mira zonas recién escritas (un enemigo puede pasar después por el punto de una zona: así falló una vez sin incumplir la regla);
  - pruebas de 10 minutos con el código final (por defecto, `field`, `cover`, `bounds`): las cuatro OK, 0 violaciones, 0 errores del motor, 0 huérfanos.
- **Evidencia:** `tools/capture_raise.gd`; `assets/characters/source/d119_high_ready_raise_godot.png` (Godot: guardia alta de pie y de rodillas, subida de rodillas, trote al hombro), `d119_raise_blender.png` y `d118_gaits_blender.png` (Blender).
- **Limitaciones corregidas (D120, mismo día):**
  - agarre del fusil: el giro está limitado a 200 °/s (`WeaponProp.MAX_GRAB_DEGREES_PER_SECOND`), así que ya no hay salto de 12,9° si cayó del otro lado (GR-05);
  - agachado o tendido con orden de moverse: se levanta en el sitio y luego anda (`Posture`; `Soldier.move_to` retiene la marcha en el mismo tick) (GR-06, M3-43);
  - tendido sube con `prone_raise` (GR-08);
  - de quieto a caminar, `walk_raise_low`/`walk_raise_high` con la subida simulada (GR-07);
  - sin mínimo de escala de zancada, con la velocidad medida en el paso de física;
  - caderas que giran en los ciclos, compensadas por el tronco.
  - Pruebas: `measure_strides.py` igual que antes y walk_raise_low/high 3,550 m/s (≤ 1 mm de deslizamiento y deriva); `test_gait_and_raise.gd` 31/0; suite completa **918/0**; cuatro pruebas de 10 minutos (por defecto, `field`, `cover`, `bounds`) OK con 0 errores del motor y 0 huérfanos.
  - Oráculos ajustados: «se mueve agachado» en `combat_soak.gd` y RES-05 excluye la marcha retenida mientras se levanta, y M3-43 comprueba que se pone de pie en el sitio en vez de al instante.
  - Evidencia: `assets/characters/source/d120_limits_blender.png` (Blender: prone_raise, walk_raise, pelvis).
- **Limitaciones conocidas:**
  - no hay captura en Godot de `walk_raise` ni de `prone_raise`, solo la de Blender y las pruebas automáticas;
  - moverse desde agachado tarda 0,4 s más, y disparar en marcha desde quieto, 10/24 s más (es intencional).
- **Decisiones nuevas:** D118, D119, D120.
- **Próximo incremento concreto:** revisión del usuario (PM-ART-04, punto 6 incluido). En el plan: M4-F (mando enemigo: defensa, reserva y contraataque) para cerrar M4; luego M5 (casa y destrucción) con M5-T (terreno).
- **Punto de reanudación y archivos relevantes:** `docs/tareas/ART-009.md`, `tools/build_soldiers.py`, `tools/measure_strides.py`, `tools/capture_raise.gd`, `game/units/soldier_visual.gd`, `game/units/weapon_prop.gd`, `game/units/posture.gd`, `game/units/soldier.gd`, `game/units/soldier_recovery.gd`, `game/combat/fire_control.gd`, `game/ai/peek_controller.gd`, `tests/suites/test_gait_and_raise.gd`.

## RCP más larga, fusil antes del arrastre, ayuda visible, posiciones de tiro y fuego en marcha — ART-008 y RTS-017, 2026-10-22

- **Hito y tarjeta activos:** M4 (transversal). [ART-008](../tareas/ART-008.md) (D115, D117) y [RTS-017](../tareas/RTS-017.md) (D116), implementadas con pruebas automáticas y capturas. Falta que el usuario las mire (PM-ART-02 puntos 3, 11 y 22; PM-ART-03).
- **Última entrega comprobada:**
  - RCP de 8 s (antes 3);
  - antes de arrastrar, el rescatista se cuelga el fusil (1 s) y agarra el chaleco (0,7 s); recién entonces tira;
  - el abatido pide ayuda al acabar de caer, gesto de 3 s cada 1–2,5 s, con «¡AYUDA!» encima;
  - de pie apunta con los pies escalonados y las rodillas flexionadas; postura nueva tendido (se tiende por la rodilla en 1,2 s, apunta y dispara; para moverse se levanta primero);
  - al descubierto: disparando sin presión, de rodillas; disparando suprimido o inmovilizado, tendido; más bajo, más preciso (dispersión 1 / 0,85 / 0,7);
  - fuego en marcha: quien avanza con orden de moverse y ve un enemigo delante camina a 1,6 m/s disparándole con el fusil al hombro; sin blanco vuelve a trotar;
  - arreglo: un ataque ordenado a un soldado agachado tras algo que de pie no tapa ya no se rechaza: se levanta y dispara.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → laboratorio de posturas o campo de pruebas (posiciones y fuego en marcha); laboratorio de heridos (RCP, arrastre, ayuda).
- **Implementado y validado:** `HealthComponent.CPR_SECONDS` 8; `CasualtyCare.grip_seconds()`; `HelpCalls` con tiempos nuevos y `HelpCallView`; `Posture.Stance.PRONE` y transiciones; `PostureController._decide_in_open()`; `MovingFire`; `FireControl` fuego en marcha, dispersión por postura, zona de cabeza por postura y `line_clear_from()`; `Locomotion.pace_limit`/`heading`; animaciones `walk_aim`, `prone_*`, `aim`/`fire` de combate y `grip` desde el fusil colgado.
- **Implementado sin validar:** revisión del usuario.
- **Pruebas ejecutadas y resultado:** suite completa 883 comprobaciones, 0 fallos (nuevas: `test_moving_fire.gd` MF-01 a MF-03, `test_prone.gd` PR-01 a PR-05; actualizadas test_cpr, test_drag DRG-01, test_help_calls, test_sling, test_lab_perception (A-SOL-04 puede disparar caminando), test_lab_combat (posturas apagadas: mide cadencia) y test_lab_bounds); pruebas de 10 minutos (por defecto, `field`, `cover`, `bounds`): las cuatro OK, 0 violaciones, 0 errores del motor, 0 huérfanos, con fuego en marcha registrado en tres de ellas.
- **Evidencia:** `tools/capture_positions.gd`; `assets/characters/source/d116_d117_positions_sheet.png` (de pie, de rodillas, tendido y cuatro fotogramas caminando y disparando, en Godot), `d116_d117_stance_blender.png`, `d117_prone_blender.png` (Blender) y `d115_help_label.png` (rótulo de ayuda).
- **Limitaciones conocidas:**
  - los artículos de tirotactico.net son de pago: solo se usó la parte abierta (postura de combate de pie); de rodillas y tendido siguen la técnica general de tiro con fusil;
  - tendido, la colisión sigue siendo una cápsula vertical de 0,7 m en la cadera: la cabeza y las piernas que se ven no reciben balas ni chocan;
  - al descubierto la postura solo la elige la IA (PostureController); el jugador no tiene aún una orden para tenderse;
  - en el fuego en marcha las piernas de `walk_aim` no se ajustan a la dirección: si el blanco está a 60–70° de la marcha, parece que camina de lado;
  - los saltos del avance por saltos (esprintando) no disparan en marcha, a propósito: los cubren los compañeros quietos.
- **Decisiones nuevas:** D115, D116, D117.
- **Próximo incremento concreto:** lo que el usuario pida tras revisar; candidatos: orden del jugador para tenderse o arrodillarse, colisión del tendido acorde con el cuerpo.
- **Punto de reanudación y archivos relevantes:** `tools/build_soldiers.py`, `game/units/posture.gd`, `game/ai/posture_controller.gd`, `game/ai/moving_fire.gd`, `game/combat/fire_control.gd`, `game/units/locomotion.gd`, `game/units/soldier_visual.gd`, `game/ai/help_calls.gd`, `game/ui/help_call_view.gd`, `game/ai/casualty_care.gd`, `tests/suites/test_moving_fire.gd`, `tests/suites/test_prone.gd`, `tools/capture_positions.gd`.

## Fusil a la espalda y de vuelta; recorrido al hombro al recogerlo — ART-007, 2026-10-22

- **Hito y tarjeta activos:** M4 (transversal de arte). [ART-007](../tareas/ART-007.md), verificada con pruebas automáticas, cuatro pruebas de 10 minutos y capturas. Falta que el usuario la mire (PM-ART-02, puntos 14, 20 y 21).
- **Última entrega comprobada:**
  - el rescatista se cuelga el fusil a la espalda (lo pasa por el hombro derecho) al empezar a atender y lo descuelga por el mismo camino al terminar, sin andar ni disparar mientras tanto;
  - el tratado levanta su fusil del suelo, lo lleva al pecho y al hombro arrodillado y después se levanta.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir laboratorio de heridos (animaciones)»; añadir un abatido (3) y tratarlo con clic derecho.
- **Implementado y validado:** `Soldier.weapon_slung`, `is_readying_weapon()`; FireControl no dispara con él a la espalda; `SoldierVisual._update_sling()` y animaciones `sling`, `kneel_slung`, `idle_slung`, `walk_slung`; `pickup` de 46 cuadros; colgado en espejo (`SLUNG_BUTT`).
- **Implementado sin validar:** revisión del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 843 comprobaciones, 0 fallos (`test_sling.gd` nueva: SLG-01 a SLG-03; SLG-03 también en `test_soldier_visual`);
  - pruebas de 10 minutos (por defecto, `field`, `cover`, `bounds`): las cuatro OK, 0 errores del motor y 0 huérfanos;
  - paso máximo del fusil: 0,056 m y 8,1° por fotograma al colgarlo, 0,036 m y 5,9° al recogerlo.
- **Evidencia:** `tools/capture_sling.gd`; `assets/characters/source/d114_sling_sheet.png` (colgar, tratar, descolgar), `d114_pickup_sheet.png` (recoger) y `d114_sling_blender.png`.
- **Limitaciones conocidas:**
  - mientras se cuelga el fusil (1 s), la atención ya corre; si el rescatista arrastra, empieza a moverse antes de que el fusil llegue a la espalda (corregido en D115 para el arrastre);
  - tratando inclinado, el fusil cruzado a la espalda sobresale bastante hacia un lado;
  - el fusil del herido aún se desliza 0,4 s a la espalda del rescatista (el usuario lo da por bueno);
  - las mezclas de animación con el hueso `Weapon` girado cerca de 180° saltan en Godot: una pose nueva del fusil a la espalda debe quedar por debajo de 180° por el camino que se usa.
- **Decisiones nuevas:** D114.
- **Próximo incremento concreto:** M4-F o lo que el usuario pida tras revisar las animaciones.
- **Punto de reanudación y archivos relevantes:** `tools/build_soldiers.py`, `game/units/soldier.gd`, `game/units/soldier_visual.gd`, `game/units/soldier_recovery.gd`, `game/combat/fire_control.gd`, `tests/suites/test_sling.gd`, `tests/support/rifle_steps.gd`, `tools/capture_sling.gd`.

## Soldado diestro y RCP sobre el pecho — ART-006, 2026-10-22

- **Hito y tarjeta activos:** M4 (transversal de arte). [ART-006](../tareas/ART-006.md), verificada con pruebas automáticas, cuatro pruebas de 10 minutos y capturas. Falta que el usuario la mire (PM-ART-02, puntos 18 y 19).
- **Última entrega comprobada:**
  - el soldado es diestro: fusil en el hombro derecho, mano derecha en la empuñadura (antes salía zurdo por el eje X de Blender);
  - quien hace la RCP se arrodilla a un lado del pecho del tendido, de cara a él, y comprime con las manos sobre el pecho.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir laboratorio de heridos (animaciones)»; añadir un crítico (4) y ordenar la RCP con clic derecho sobre él.
- **Implementado y validado:** reflejo de lo escrito en `tools/build_soldiers.py` (`to_blender`, `mirrored_angles`); huesos IK `Reach.L/R` y `!keep_in_place` para la RCP; `CasualtyCare.cpr_spot()`, `chest_point()`, `cpr_spot_seconds()`; al empezar la RCP mira al pecho.
- **Implementado sin validar:** revisión del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 832 comprobaciones, 0 fallos (ART6-01 y ART6-02 nuevas);
  - pruebas de 10 minutos (por defecto, `field`, `cover`, `bounds`): las cuatro OK, 0 violaciones, 0 errores del motor y 0 huérfanos;
  - ART6-02: manos a 0,03 m del pecho en planta, de 0,21 a 0,26 m por encima de su hueso; rescatista a 0,42 m al lado del pecho;
  - Blender: manos ≤ 1 cm de su agarre al apuntar; culata entre −0,3 y +0,7 cm de la correa del hombro.
- **Evidencia:** `tools/capture_cpr.gd` (ahora de cerca) y `tools/capture_rifle.gd`; capturas `assets/characters/source/d113_cpr_chest.png`, `d113_rifle_right_shoulder.png` y `d113_rifle_shot.png`.
- **Limitaciones conocidas:**
  - el pecho se calcula con el nodo y el frente lógicos del herido; si la malla tendida se desvía de ellos (variación de pose), las manos pueden quedar unos centímetros fuera;
  - el herido tendido apoya la espalda en la mochila, así que su pecho está a unos 0,66 m y los brazos del rescatista van algo doblados;
  - la RCP empieza unas décimas más tarde (el último tramo hasta el pecho); el plazo lo tiene en cuenta (0,4 s);
  - siguen las de ART-005 (deslizamiento de 0,4 s del fusil del herido a la espalda del rescatista).
- **Decisiones nuevas:** D113.
- **Próximo incremento concreto:** que el rescatista recoja el fusil del herido con una animación propia; luego M4-F.
- **Punto de reanudación y archivos relevantes:** `tools/build_soldiers.py`, `game/ai/casualty_care.gd`, `tests/suites/test_cpr.gd`, `tests/suites/test_soldier_visual.gd`, `tools/capture_cpr.gd`.

## Ir a por el fusil, disparo desde la boca y culata en el hombro — ART-005, 2026-10-22

- **Hito y tarjeta activos:** M4 (transversal de arte). [ART-005](../tareas/ART-005.md), verificada con pruebas automáticas, cuatro pruebas de 10 minutos y capturas. Falta que el usuario la mire con ratón real (PM-ART-02, puntos 14 y 17).
- **Última entrega comprobada:**
  - el tratado camina con las manos vacías hasta su fusil, se arrodilla y lo toma donde está; el fusil no se mueve antes;
  - la trazadora y el fogonazo salen de la boca del fusil;
  - la culata apoya contra el hombro sin hundirse, y en el retroceso el torso acompaña al fusil.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir laboratorio de heridos (animaciones)»; para ver disparos, añadir un rojo (2).
- **Implementado y validado:** `SoldierRecovery`; `SoldierVisual.pickup_stance()` y `muzzle_point()`; `WeaponProp.grab()` y `muzzle_point()`; fogonazo en `TracerEffect`; `Lab._on_shot_fired`; acciones `walk_empty` e `idle_empty`; `SHOULDER_POCKET` y retroceso nuevos.
- **Implementado sin validar:** revisión del usuario con ratón real.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 826 comprobaciones, 0 fallos (ART4-08, ART4-09, REC-01 nuevos o rehechos);
  - pruebas de 10 minutos (por defecto, `field`, `cover`, `bounds`): las cuatro OK, 0 errores del motor y 0 huérfanos;
  - en la prueba, el fusil se movió 0,000 m antes del agarre; al agarrar, la diferencia fue de 0,11 m (en la captura, 0,05 m);
  - Blender: entre la culata y la correa del hombro, +0,5 cm al apuntar, −0,4 cm al disparar y +0,7 / −0,2 cm agachado; manos a ≤ 1 cm de su agarre.
- **Evidencia:** `tools/capture_rifle.gd` (`rifle_fetch`, `rifle_grab`, `rifle_pickup`, `rifle_shot`); capturas `assets/characters/source/d112_*.png`, con `d112_aim_side_blender.png` de Blender (apuntar, disparar, agachado).
- **Limitaciones conocidas:**
  - al pasar el fusil del herido a la espalda del rescatista, el fusil todavía se desliza 0,4 s; falta una animación del rescatista recogiéndolo;
  - la línea de tiro de la simulación sigue saliendo del cuerpo; solo la trazadora sale del fusil;
  - si el fusil queda apoyado en el cargador en lugar de de lado, la mano llega con hasta unos 11 cm de diferencia, que se corrige al levantarlo.
- **Decisiones nuevas:** D112.
- **Próximo incremento concreto:** que el rescatista recoja el fusil del herido con una animación propia, en lugar del deslizamiento; luego M4-F.
- **Punto de reanudación y archivos relevantes:** `game/units/soldier_recovery.gd`, `game/units/soldier_visual.gd`, `game/units/weapon_prop.gd`, `game/combat/tracer_effect.gd`, `content/maps/labs/lab.gd`, `tools/build_soldiers.py`, `tools/capture_rifle.gd`.

## Fusil como objeto propio, tendido, puntería y carrera — ART-004, 2026-10-21

- **Hito y tarjeta activos:** M4 (transversal de arte). [ART-004](../tareas/ART-004.md), verificada con pruebas automáticas, cuatro pruebas de 10 minutos y capturas. Falta que el usuario la mire con ratón real (PM-ART-02, puntos 12–16).
- **Última entrega comprobada:**
  - el soldado tratado vuelve a poder seleccionarse (clic y rectángulo);
  - el tendido apoya la espalda y la cadera en el suelo (antes se sostenía en las manos y flotaba);
  - el fusil es un objeto aparte: en la mano sigue al hueso `Weapon`; al caer, se suelta y cae con física; al arrastrar, va en la espalda del rescatista y después queda junto al herido; tratado, el soldado se levanta y lo recoge (≈ 2,9 s, sin avanzar ni disparar mientras tanto);
  - apuntar con la culata en el hombro y la mira a la altura del ojo; «listo bajo» parado y andando; cruzado delante del pecho corriendo.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 LTS para los modelos (`tools/build_soldiers.py`).
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir laboratorio de heridos (animaciones)», teclas 3/4 y clic; para el arrastre, añadir un rojo (2) lejos.
- **Implementado y validado:** `SelectionController.deselect_unit`; `WeaponProp`; integración en `SoldierVisual`; `Soldier.recovery_end_tick`, `is_recovering()`, `Locomotion.held`, `FireControl` sin disparo en recuperación; `rifle_{red,blue}.glb`; acción `pickup`; poses nuevas.
- **Implementado sin validar:** revisión del usuario con ratón real.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 822 comprobaciones, 0 fallos (incluye SEL-01, ART4-01 a ART4-05 y REC-01);
  - pruebas de 10 minutos (por defecto, `field`, `cover`, `bounds`): las cuatro OK, 0 errores del motor y 0 huérfanos;
  - Blender (`measure.py` de la sesión): en todas las acciones con fusil, cada mano a 0,000 m de su agarre; apuntando, culata a 0,06 m del punto del hombro y mira a 1 cm de la altura del ojo; tendido, cadera 0,07 m, espalda 0,01–0,03 m, cabeza 0,23 m;
  - Godot: articulación de la cadera tendida a 0,22 m; fusil caído en reposo a 0,16 m (en el laboratorio de posturas) y 0,05 m (captura).
- **Evidencia:** `tools/capture_rifle.gd` y `tools/capture_drag.gd`; capturas `assets/characters/source/d111_{aim,low_ready,run,dropped,pickup,drag_carry,drag_set_down}.png` (las dos del arrastre son anteriores al último ajuste del cuello). Inspector `tools/inspect_character_import.gd`: 21 acciones, `pickup` 1,25 s, `get_up` 1,667 s.
- **Limitaciones conocidas:** tendido, la cabeza queda a 0,23 m porque la mochila levanta los hombros. El fusil es solo presentación (no tapa vistas, balas ni rutas). Si rebota lejos, al recogerlo igualmente se desliza a la mano en 0,4 s. La recuperación tiene duración fija y no depende de dónde quedó el fusil.
- **Decisiones nuevas:** D111.
- **Próximo incremento concreto:** M4-F (mando enemigo: defensa, reserva y contraataque), o más animación (asomos, pies en pendiente) si el usuario lo prioriza.
- **Punto de reanudación y archivos relevantes:** `game/units/weapon_prop.gd`, `game/units/soldier_visual.gd`, `game/units/soldier.gd`, `game/units/locomotion.gd`, `game/combat/fire_control.gd`, `game/ui/selection_controller.gd`, `tools/build_soldiers.py`, `tests/suites/test_soldier_visual.gd`, `tests/suites/test_drag.gd`.

## Gesto de ayuda del abatido — RTS-016 (M4-E), 2026-10-21

- **Hito y tarjeta activos:** M4. [RTS-016](../tareas/RTS-016.md), verificada (pruebas automáticas, cuatro pruebas de 10 minutos y capturas). Falta que el usuario la mire con ratón real (PM-ART-02, punto 11).
- **Última entrega comprobada:**
  - el abatido consciente agita el brazo pidiendo ayuda cada 3–6 s; no lo hace inconsciente, arrastrado ni en tratamiento (SIG-04);
  - cada llamada avisa a quien la oye (≤ 20 m) o ve la mano (≤ 60 m);
  - arreglo: una orden que reemplaza un arrastre ya no pierde el puesto de destino.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt; Blender 5.2.2 para la animación `call_help`.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir laboratorio de heridos (animaciones)», tecla 3 y clic.
- **Implementado y validado:** `HelpCalls`, `Soldier.help_gesture`, `CasualtyCare.on_help_called`, animación `call_help`, ficha «pide ayuda», DRG-06.
- **Implementado sin validar:** revisión visual del usuario.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 809 comprobaciones, 0 fallos;
  - pruebas de 10 minutos (las cuatro): OK;
  - `test_help_calls`: 22/22.
- **Evidencia:** `assets/characters/source/d110_call_help.png`, `art004_call_help.png`; detalle en RTS-016.
- **Limitaciones conocidas:** el brazo se ve en escorzo desde la cámara cenital; el aviso tras una pared tarda 1,5–2,5 s.
- **Decisiones nuevas:** D110.
- **Próximo incremento concreto:** M4-F (mando enemigo: defensa, reserva y contraataque), o más animación (pies en pendiente, asomos) si el usuario lo prioriza.
- **Punto de reanudación y archivos relevantes:** `game/ai/help_calls.gd`, `game/ai/casualty_care.gd`, `game/units/soldier_visual.gd`, `tools/build_soldiers.py` (`call_help`), `tests/suites/test_help_calls.gd`.

## Rescate siempre a cubierto, crítico de 20 s e indicador en anillo — RTS-015, 2026-10-21

- **Hito y tarjeta activos:** M4. [RTS-015](../tareas/RTS-015.md), verificada con pruebas automáticas, cuatro pruebas de 10 minutos y capturas. Siguiente: M4-E (RTS-016, gesto de ayuda).
- **Última entrega comprobada:**
  - un herido al descubierto se arrastra siempre a una cobertura alcanzable a tiempo (se quitó la regla EXPOSED de D104);
  - el crítico tiene 20 s para la RCP;
  - el indicador es un anillo (solo el contorno) que se inclina con el suelo.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir laboratorio de heridos (animaciones)».
- **Implementado y validado:** `RescuePlanner` sin EXPOSED; `critical_window_seconds` = 20 s; perfil de pruebas `test_short_critical` (5 s) para `test_cpr`; anillo `TorusMesh` bajo `SoldierVisual.ground_node()`.
- **Implementado sin validar:** que el usuario lo mire con ratón real (PM-ART-02, encabezado y punto 10).
- **Pruebas ejecutadas y resultado:**
  - suite completa: 782 comprobaciones, 0 fallos;
  - pruebas de 10 minutos (por defecto, `field`, `cover`, `bounds`): las cuatro OK, con 0 violaciones, 0 errores del motor y 0 huérfanos. En `field` hubo 16 arrastres y 13 RCP;
  - captura del laboratorio de heridos.
- **Evidencia:** `assets/characters/source/d109_ring_cpr.png` y `d109_ring_ramp.png` (rampa a 12,0°). Comandos en RTS-015.
- **Limitaciones conocidas:**
  - un rescate puede cruzar terreno vigilado: se elige la ruta menos vista, pero ya no se renuncia al arrastre;
  - las fugas al salir (12 RID, 143 ObjectDB) son las de antes de ART-002.
- **Decisiones nuevas:** D109.
- **Próximo incremento concreto:** M4-E — gesto de ayuda del abatido consciente y señal que oyen o ven los compañeros (SIG-04).
- **Punto de reanudación y archivos relevantes:** `game/ai/rescue_planner.gd`, `game/units/soldier.gd` (`_show_marker`), `content/definitions/combat/severity_*.tres`, `tests/suites/test_{drag,treatment,cpr,health_states,lab_medical}.gd`.

## Arreglos de animación y laboratorio de heridos — ART-003, 2026-10-21

- **Hito y tarjeta activos:** M4 (transversal de arte). [ART-003](../tareas/ART-003.md), verificada con pruebas automáticas, pruebas de 10 minutos y capturas. Falta PM-ART-02 con ratón real.
- **Última entrega comprobada:**
  - manos en el fusil (cinemática inversa horneada en Blender);
  - animación propia de caminar de espaldas;
  - el tendido se inclina con el suelo;
  - laboratorio de heridos en el menú de arranque, con botones +Abatido (3), +Crítico (4) y +Herido (5); los compañeros acuden solos.
- **Versión / renderer / backend:** Blender 5.2.2 LTS; Godot 4.7.2-stable, Forward+, Jolt.
- **Escena principal y comando:** `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir laboratorio de heridos (animaciones)» (`content/maps/labs/lab_medical.tscn`).
- **Implementado y validado:** `Lab.Casualty`, `Lab.wound_soldier`, `FieldTools` con heridos, `LabMedical` (99 cargas de botiquín por soldado), `SoldierVisual` con `GroundTilt` y `walk_back`, generador de Blender con `bake_grips`.
- **Implementado sin validar:** prueba manual PM-ART-02.
- **Pruebas ejecutadas y resultado:**
  - suite completa: 781 comprobaciones, 0 fallos (incluye `test_lab_medical`, 9 de 9);
  - pruebas de 10 minutos en los cuatro laboratorios: 0 violaciones, 0 errores, 0 huérfanos.
- **Evidencia:** `tools/capture_medical.gd`, capturas revisadas; `assets/characters/source/art002_poses.png`.
- **Limitaciones conocidas:**
  - de pie, los pies no se adaptan a pendientes (los mapas son llanos);
  - el disco de estado no se inclina;
  - el crítico se debe colocar cerca: 5 s para la RCP.
- **Decisiones nuevas:** D108.
- **Próximo incremento concreto:** ajustes con lo que observe el usuario en el laboratorio de heridos; después, seguir con M4.
- **Punto de reanudación y archivos relevantes:** `content/maps/labs/lab_medical.gd`, `game/ui/field_tools.gd`, `content/maps/labs/lab.gd` (`wound_soldier`), `game/units/soldier_visual.gd`, `tools/build_soldiers.py`, `tests/suites/test_lab_medical.gd`.

## Animaciones de bajas y rescate — ART-002, 2026-10-21

- **Hito y tarjeta activos:** M4 (transversal de arte). [ART-002](../tareas/ART-002.md), verificada con pruebas automáticas, pruebas de 10 minutos y capturas. Falta la prueba manual PM-ART-02 del usuario.
- **Última entrega comprobada:**
  - esqueleto de 21 huesos (pecho, cuello, clavículas, manos y pies) y 18 animaciones por bando, hechas en Blender;
  - el caído cae boca arriba, respira, es arrastrado con los brazos sueltos y se levanta en tres fases;
  - el rescatista agarra, arrastra agachado, hace RCP de rodillas y trata con una rodilla en tierra, con el fusil a la espalda;
  - el herido cojea; agachado = rodilla en tierra.
- **Versión / renderer / backend:** Blender 5.2.2 LTS; Godot 4.7.2-stable, Forward+, Jolt.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .` → campo de pruebas. Regenerar los modelos: `blender --background --factory-startup --python tools/build_soldiers.py`, después importar en Godot.
- **Implementado y validado:** `Soldier.care_activity` (lo escribe solo `CasualtyCare`); `SoldierVisual` elige la animación según ese estado y mantiene la cadera del tendido sobre su nodo; `LyingPoseVariation` (SkeletonModifier3D); el ragdoll usa los huesos nuevos.
- **Implementado sin validar:** valoración visual del usuario en partida (PM-ART-02).
- **Pruebas ejecutadas y resultado:**
  - suite completa: 770 comprobaciones, 0 fallos;
  - pruebas de 10 minutos en campo, cobertura, saltos y combate: 0 violaciones, 0 errores, 0 huérfanos;
  - importación e inspección de los dos GLB: 21 huesos y 18 animaciones;
  - 51 poses por bando apoyadas en el suelo sin hundirse más de 2 cm.
- **Evidencia:** `assets/characters/source/art002_poses.png`; capturas de `tools/capture_drag.gd` y `tools/capture_cpr.gd` (1152 × 648), semilla 20261020.
- **Limitaciones conocidas:**
  - sin cinemática inversa: en pendientes, los pies y el cuerpo tendido no se adaptan al terreno;
  - las manos no están unidas al arma;
  - caminar de espaldas es `walk` al revés.
- **Decisiones nuevas:** D107.
- **Próximo incremento concreto:** ajustar las animaciones con las observaciones del usuario en partida; después, seguir con M4.
- **Punto de reanudación y archivos relevantes:** `tools/build_soldiers.py`, `tools/render_pose_sheet.py`, `game/units/soldier_visual.gd`, `game/units/lying_pose_variation.gd`, `game/units/soldier_ragdoll.gd`, `game/ai/casualty_care.gd` (`_refresh_care_activity`), `tests/suites/test_soldier_visual.gd`, `tests/suites/test_drag.gd`.

## Munición infinita — D106, 2026-10-21

- **Cambio, decidido por el usuario:** reserva infinita; las recargas siguen (cargador de 30, 2,5 s). HUD «munición 30+∞».
- **Pruebas:** suite 746/0; pruebas de 10 minutos en campo, cobertura, saltos y combate sin violaciones ni errores.
- **Limitación de RTS-014 que se resuelve:** ya no hay tablas por falta de munición.
- **Siguiente paso:** mejores animaciones (hecho en ART-002).

## Panel visible, retoques del rescate y limitaciones — RTS-014, 2026-10-21

- **Hito y tarjeta activos:** M4. [RTS-014](../tareas/RTS-014.md). Verificada con pruebas automáticas, sondas con ventana y capturas; falta PM-M4-04 (y las anteriores) con ratón real.
- **Última entrega comprobada:**
  - **Panel:** el de «+ Azul / + Rojo / Mandas» se ve arriba a la derecha con cualquier tamaño de ventana.
  - **Arrastre:** la cinta se ve sobre los cuerpos, con ruta y destino marcados en el suelo.
  - **Pose:** la tendida varía por soldado.
  - **Tratamiento:** el rescatista se arrodilla en el lado protegido del herido.
  - **Sin botiquín:** el estabilizado expuesto se pone a cubierto y pide evacuación.
  - **Fuego de cobertura:** limitado a 12 s y solo con ≥ 45 balas.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt, 60 Hz.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir campo de pruebas (M3)».
- **Implementado y validado:**
  - `FieldTools` (anclaje);
  - `DragView` (cinta, `remaining_route`, trazos y aro);
  - `SoldierVisual` (espejo y variación);
  - `CasualtyCare` (`treat_spot`, `shelter_blocker`, `_finish_shelter`, munición y tope de la cobertura);
  - contador de las pruebas de 10 minutos.
- **Implementado sin validar:** PM-M4-04 con ratón real.
- **Pruebas ejecutadas y resultado:**
  - suite: 746 comprobaciones, 0 fallos;
  - pruebas de 10 minutos en los cuatro laboratorios: 0 violaciones, 0 errores, 0 huérfanos;
  - medidas de 24 semillas y sonda del campo (en la tarjeta);
  - posición del panel medida en tres tamaños de ventana;
  - capturas revisadas.
- **Evidencia:** comandos de RTS-012 y RTS-013; `tools/capture_field.gd` y `tools/capture_drag.gd` con `--resolution 1152x648`. Resumen y tablas en RTS-014.
- **Limitaciones conocidas:**
  - **Rescatistas perdidos:** casi todos son del bando que pierde la pelea (0 de 24 atenciones en el que gana). Esperar a que la amenaza se calle se probó y se descartó.
  - **Munición:** no hay reabastecimiento ni se recoge munición de los caídos. Un soldado levantado sin balas puede dejar una pelea en tablas (1 de 24 en la sonda, 180 s).
  - **Evacuación:** la real es de M7–M8; el estabilizado sin botiquín queda a cubierto pidiéndola.
  - **Pose tendida:** sin animaciones nuevas.
- **Decisiones nuevas:** D105.
- **Próximo incremento concreto:**
  - prueba manual PM-M4-04;
  - después, M4-E (gesto de ayuda y señales del herido, SIG-04), o munición (recoger la de los caídos o reabastecer), si el usuario lo prioriza.
- **Punto de reanudación y archivos relevantes:**
  - `game/ui/{field_tools,drag_view}.gd`;
  - `game/units/soldier_visual.gd`, `game/ai/casualty_care.gd`;
  - `tests/suites/{test_drag,test_soldier_visual}.gd`, `tests/support/combat_soak.gd`.

## El tratado se levanta, arrastre visible y cobertura — RTS-013, 2026-10-21

- **Hito y tarjeta activos:** M4. [RTS-013](../tareas/RTS-013.md) revisa M4-D a petición del usuario. Verificada con pruebas automáticas, sondas con ventana y capturas; faltan PM-M4-03 y PM-M4-04 con ratón real.
- **Última entrega comprobada:**
  - **Arrastre visible:** el cuerpo tendido del herido se desliza con él durante el arrastre (antes el ragdoll se quedaba donde cayó). El rescatista camina de espaldas, y una cinta naranja une ambos.
  - **El tratado se levanta:** con 30 de salud; vuelve a moverse (más lento) y a combatir. Tras la RCP, si hay botiquín, se trata a continuación. Un estabilizado en el suelo puede tratarlo después otro compañero.
  - **Cobertura:** un compañero libre suprime la amenaza conocida mientras dura el rescate.
  - **Exposición:** solo se arrastra si la ruta expone menos que tratar en el sitio.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt, 60 Hz.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir campo de pruebas (M3)». Laboratorio de rescate con carril de arrastre: `tests/fixtures/labs/lab_casualty.tscn`.
- **Implementado y validado:**
  - `HealthComponent` (`RECOVERED_HEALTH`, tratamiento del estabilizado);
  - `Soldier._get_up` y `got_up`;
  - `SoldierVisual` (`play_down`, `play_get_up`, paso al revés, `handle_point`);
  - cinta de `DragView`;
  - `CasualtyCare` (RCP → tratamiento, fuego de cobertura);
  - `RescuePlanner` (regla de exposición);
  - `CommandDispatcher.order_id`;
  - carril de `LabCasualty`;
  - invariantes de las pruebas de 10 minutos.
- **Implementado sin validar:** PM-M4-03 y PM-M4-04 con ratón real.
- **Pruebas ejecutadas y resultado:**
  - suite: 733 comprobaciones, 0 fallos;
  - pruebas de 10 minutos en campo, cobertura, saltos y combate: 0 violaciones, 0 errores, 0 huérfanos;
  - medidas de 24 semillas y sonda del campo (en la tarjeta);
  - sonda con ventana: cadera visible a 0,01 m del herido arrastrado;
  - capturas `drag_active`, `drag_released`, `drag_getting_up` y `drag_recovered` revisadas.
- **Evidencia:** los comandos de RTS-012, más `tools/capture_drag.gd -- <carpeta>` (con ventana). Semilla 20261020 y 24 semillas en las medidas. Resumen y tablas en RTS-013.
- **Limitaciones conocidas:**
  - **Rescatistas:** caen menos arrastrando (5 de 7 → 3 de 12 en la sonda del campo), pero los rescates perdidos en total bajan poco (30 → 27).
  - **Presentación:** la pose tendida es siempre la misma. La cinta apenas asoma con la cámara cenital cuando el rescatista está sobre la cabeza del herido.
  - **Evacuación:** el estabilizado sin botiquín sigue en el suelo, sin evacuar.
  - **Escenarios:** sigue siendo solo suelo, sin escaleras ni escombros.
- **Decisiones nuevas:** D104 (anotada en doc 09 como desviación pedida por el usuario).
- **Próximo incremento concreto:** prueba manual PM-M4-03/04 del usuario. Después, M4-E (gesto de ayuda y señales del herido, SIG-04).
- **Punto de reanudación y archivos relevantes:**
  - `game/combat/health_component.gd`;
  - `game/units/{soldier,soldier_visual}.gd`;
  - `game/ai/{casualty_care,rescue_planner}.gd`;
  - `game/core/command_dispatcher.gd`, `game/ui/drag_view.gd`;
  - `tests/fixtures/labs/lab_casualty.gd`;
  - `tests/suites/{test_drag,test_treatment,test_cpr,test_soldier_visual}.gd`, `tests/support/combat_soak.gd`;
  - `tools/capture_drag.gd`.

## Arrastre — RTS-012 (M4-D), 2026-10-21

- **Hito y tarjeta activos:** M4 — Rescate y autonomía enemiga. Tarjeta [RTS-012](../tareas/RTS-012.md) (M4-D): agarre por el chaleco, arrastre físico y liberación segura (MED-10, MED-11). Implementada y verificada con pruebas automáticas, pruebas de 10 minutos, medidas y capturas; falta PM-M4-04 a mano.
- **Última entrega comprobada:**
  - Si el herido está al descubierto y hay una cobertura útil, el rescatista va a 1 m de él (hacia la cobertura) y lo agarra 0,5 s.
  - Lo arrastra caminando de espaldas a 1 m/s por un navmesh de pareja (huecos de más de 1,5 m) y lo suelta tras la cobertura.
  - Lo trata allí.
  - Entre coberturas, prefiere la ruta menos vista por el enemigo conocido.
  - Si algo lo interrumpe, los dos quedan en una posición válida.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt, 60 Hz.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir campo de pruebas (M3)». Laboratorio de rescate de las pruebas: `tests/fixtures/labs/lab_casualty.tscn`.
- **Implementado y validado:**
  - `DragRelation`, `DragView`, `LabCasualty`;
  - navmesh de pareja en `Lab`;
  - `RescuePlanner` con ruta de pareja, punto de reposo y exposición;
  - fases de agarre y arrastre en `CasualtyCare`;
  - `Locomotion.face_backward`;
  - invariantes de arrastre en las pruebas de 10 minutos.
  
  Corregida una carrera previa del horneado al reabrir un laboratorio.
- **Implementado sin validar:** PM-M4-04 (y las pruebas manuales anteriores) con ratón real.
- **Pruebas ejecutadas y resultado:**
  - Suite: 708 comprobaciones, 0 fallos y sin errores del motor (`test_drag`: 38).
  - Pruebas de 10 minutos en campo, cobertura, saltos y combate: 0 violaciones, 0 errores y 0 huérfanos (la de campo, repetida tras corregir el invariante; ver RTS-012).
  - Medidas de 24 semillas en la tarjeta.
  - Capturas `drag_active.png` y `drag_released.png` revisadas.
- **Evidencia:**
  - **Comandos:**
    - `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd`;
    - `tests/soak_combat.gd -- --minutes 10 [--lab field|cover|bounds]`;
    - `tools/measure_{cover_exchange,bounds,fire_support}.gd`;
    - `tools/capture_drag.gd -- <carpeta>`;
    - las sondas de duelos y de campo.
  - **Semilla:** 20261020, y 24 semillas en las medidas.
  - Resumen en RTS-012.
- **Limitaciones conocidas:**
  - Arrastrar a 1 m/s cuesta rescatistas: en la sonda del campo, 5 de 7 caen arrastrando (los otros 2 heridos se estabilizan). Las peleas 3 contra 3 con cobertura vuelven a durar 21–22 s (14 en RTS-011).
  - Solo suelo: sin escaleras ni escombros.
  - El estabilizado no se evacúa.
  - El brazo blanco provisional apenas se ve con la cámara cenital.
  - El herido queda 1 m detrás del rescatista; la protección se mide ahí.
  - El navmesh de pareja no se rehornea (aún no hay destrucción).
- **Decisiones nuevas:** D103.
- **Próximo incremento concreto:** M4-E según el roadmap (gesto de ayuda y señales del herido, SIG-04), o la prueba manual PM-M4-04 si el usuario quiere revisar el arrastre antes.
- **Punto de reanudación y archivos relevantes:**
  - `game/ai/{drag_relation,casualty_care,rescue_planner}.gd`;
  - `game/units/locomotion.gd`, `game/ui/drag_view.gd`;
  - `content/maps/labs/lab.gd`;
  - `tests/fixtures/labs/lab_casualty.{gd,tscn}`;
  - `tests/suites/test_drag.gd`, `tests/support/combat_soak.gd`, `tools/capture_drag.gd`.

## Rescate — RTS-011 (M4-C), 2026-10-21

- **Hito y tarjeta activos:** M4 — Rescate y autonomía enemiga. Tarjeta [RTS-011](../tareas/RTS-011.md) (M4-C): tratamiento del abatido, botiquín, reserva única y cobertura a 50 m, más la corrección pedida por el usuario («la IA no hace RCP… descarta a los heridos y sigue camino»). Implementada y verificada con pruebas automáticas, pruebas de 10 minutos y medidas; falta PM-M4-03 a mano.
- **Última entrega comprobada:**
  - Los compañeros que saben de un caído cerca dejan de avanzar hacia el contacto y van a atenderlo:
    - RCP al crítico;
    - tratamiento de 4 s al abatido, con una carga de botiquín.
  - Lo dejan estabilizado.
  - El registro dice qué cobertura a ≤ 50 m convendría, o por qué se trata en el sitio.
- **Versión / renderer / backend:** Godot 4.7.2-stable / Forward+ / Jolt, 60 Hz.
- **Escena principal y comando:** `game/boot/boot.tscn`; `./Godot_v4.7.2-stable_win64.exe --path .` → «Abrir campo de pruebas (M3)».
- **Implementado y validado:**
  - `MedicalSupplies`, `RescuePlanner` y la fase de tratamiento de `HealthComponent`.
  - Orden `TREAT` y `CasualtyCare` con las dos acciones.
  - Respuesta propia revisada: aviso, el suprimido sí va, urgencia y límite de rescatistas.
  - Retención en `ContactSearch`.
  - `Posture.stand_for_move` (corrige un tick «moviéndose agachado» hallado en la verificación).
- **Implementado sin validar:** PM-M4-03 (y las pruebas manuales anteriores) con ratón real.
- **Pruebas ejecutadas y resultado:**
  - Suite: 670 comprobaciones, 0 fallos y sin errores del motor (`test_treatment`: 47).
  - Pruebas de 10 minutos en campo, cobertura, saltos y combate: 0 violaciones, 0 errores y 0 huérfanos.
  - Medidas de 24 semillas en la tarjeta.
- **Evidencia:**
  - **Comandos:**
    - `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd`;
    - `tests/soak_combat.gd -- --minutes 10 [--lab field|cover|bounds]`;
    - `tools/measure_{cover_exchange,bounds,fire_support}.gd` y las sondas de duelos y de campo.
  - **Semilla:** 20261020, y 24 semillas en las medidas.
  - Logs en consola, resumidos en RTS-011.
- **Limitaciones conocidas:**
  - Se trata en el sitio, sin arrastre (M4-D) ni riesgo de ruta. En la sonda del campo, 29 de 61 atenciones acaban con el rescatista abatido, y las peleas con cobertura duran menos (3 contra 3 con supresión: de 25,4 a 14,0 s).
  - Una carga de botiquín por soldado, sin reabastecer. El estabilizado se queda donde está.
- **Decisiones nuevas:** D102 (revisa la respuesta propia de D101).
- **Próximo incremento concreto:** M4-D, agarre, arrastre físico a la cobertura que ya elige `RescuePlanner` y liberación segura (MED-10, MED-11). Valorar exigir una ruta menos expuesta para el rescatista.
- **Punto de reanudación y archivos relevantes:**
  - `game/ai/{casualty_care,rescue_planner,contact_search}.gd`;
  - `game/combat/{health_component,medical_supplies}.gd`;
  - `game/units/{soldier,posture}.gd`;
  - `game/core/{command,command_dispatcher}.gd`;
  - `game/ui/{command_input,hud}.gd`;
  - `tests/suites/test_treatment.gd`, `tests/support/combat_soak.gd`.

- **Hito:** M4 — Rescate y autonomía enemiga, tarjeta M4-C (RTS-011). M3 terminado: RTS-003 a RTS-008 implementadas; SIG-04 se valida con M4-E
- **Tarjeta activa:** [RTS-011](../tareas/RTS-011.md) (M4-C: tratamiento, botiquín, reserva única y cobertura a 50 m): implementada y verificada con pruebas automáticas, pruebas de 10 minutos y medidas; falta PM-M4-03 a mano. Anteriores: [RTS-010](../tareas/RTS-010.md) (M4-B: RCP; revisada por D102; falta PM-M4-02), [RTS-009](../tareas/RTS-009.md) (M4-A: estados de salud; falta PM-M4-01), [RTS-008](../tareas/RTS-008.md) (avance cauteloso; revisada durante RTS-009; falta PM-M3-09), [RTS-007](../tareas/RTS-007.md) (oído, señales y supresión moderada y extrema; falta PM-M3-08), [RTS-006](../tareas/RTS-006.md) (posturas, D092 incluido; falta PM-M3-07), [RTS-005](../tareas/RTS-005.md) (cobertura en toda la superficie y campo de pruebas), [RTS-004](../tareas/RTS-004.md), [RTS-003](../tareas/RTS-003.md), [RTS-002](../tareas/RTS-002.md) y [RTS-001](../tareas/RTS-001.md), implementadas, con sus pruebas manuales pendientes.
- **Estado de la tarjeta:** RTS-005 implementada y verificada con pruebas automáticas, prueba de 10 minutos y capturas; falta PM-M3-06 (a mano). D073, D078 y D079 los aceptó el usuario.
  - RTS-003, RTS-004 y RTS-005 pasan las pruebas automáticas, las pruebas de 10 minutos y la revisión de capturas.
  - Faltan PM-M3-06 a PM-M3-09 y PM-M4-01 a PM-M4-03 (a mano). Las demás pruebas manuales quedaron fuera del menú (D090).
- **Última revisión comprobada:** sin commits todavía (repositorio Git inicializado, todo sin versionar).
- **Motor / renderer / backend:** Godot 4.7.2-stable (official, ed1daf0bf) / Forward+ sobre Vulkan 1.4.351 / Jolt Physics, 60 Hz.
- **Escena principal y comando:** `game/boot/boot.tscn`, con `./Godot_v4.7.2-stable_win64.exe --path .` (el ejecutable está en la raíz, no en PATH). Pulsar «Abrir campo de pruebas (M3)» o «Abrir laboratorio de posturas (M3)»: el menú solo tiene esos dos (D090). Los laboratorios anteriores están en `tests/fixtures/labs/` y solo los usan las pruebas, las medidas y las capturas.

## Implementado y verificado

- **M0:** configuración fijada, escena de arranque con datos del entorno y baseline, runner con código de salida, log de errores a archivo.
- **M1 (RTS-001):** laboratorio de movimiento, cámara, selección, órdenes MOVE/STOP validadas, formación, `Locomotion` como único escritor del movimiento. Detalle en la tarjeta.
- **M2 (RTS-002):** arma hitscan con cadencia, cargador y recarga en ticks; `DamageEvent` sin doble aplicación; `HealthComponent` como única autoridad de salud; muerte; orden ATACAR; percepción a 5 Hz con memoria de amenazas; fuego a discreción; HUD y líneas de visión; prueba de 10 minutos. Detalle en la tarjeta.
- **M3, etapa 1 (cobertura de autor y reservas):**
  - Laboratorio de cobertura y puestos de autor con reservas únicas.
  - Protección direccional medida con rayos desde lo que cada soldado recuerda.
  - Búsqueda autónoma con histéresis y ancla, vigilancia y tiro a la cabeza.
  - Detalle en la tarjeta (D048–D055).
- **M3, etapa 2 (supresión, asomo y alto el fuego):**
  - **Supresión (D056):** los disparos enemigos que pasan a menos de 2 m suben la supresión del soldado; sin presión decae.
    - Dos niveles con histéresis: suprimido e inmovilizado.
    - Suprimido: dispara con más dispersión (hasta × 3) y tiende a cubrirse.
    - Inmovilizado: sigue disparando (D057), pero no se asoma ni deja un puesto que lo protege.
    - Es un eje propio: no cambia la salud ni la orden.
  - **Mantener el intercambio (D058):** quien ya dispara al descubierto sin supresión no corre a cubrirse; con supresión, sí.
  - **Asomo (D059):** tras la pared alta y el pilar, el soldado sale a un punto de asomo, dispara hasta 3 s y vuelve, sin perder la reserva.
  - **Alto el fuego (D060):** orden `SET_FIRE_STANCE` y tecla H.
  - **Correcciones:** barridos escalonados desde el inicio (D062) y TAKE_COVER con llegada precisa (D061).
- **Cobertura para el Bando B (rojo), a petición del usuario (D063, D064):**
  - Segunda línea de coberturas (la de A girada 180°, CV-11 a CV-20). Al empezar, el laboratorio manda a cada rojo a un puesto de pared baja; al llegar sigue con la misma IA que A.
  - `AutonomousCover.disabled_factions` apaga la IA de un bando (las pruebas de las etapas 1 y 2 la apagan para B, que allí es un blanco colocado).
  - El avance de B va en `Lab._start_battle()`, antes de `ready_for_commands` (corrige una carrera con las pruebas).
- **Igualar los bandos, a petición del usuario (D065, D066):**
  - **Fase de barrido sorteada (D065):** cada soldado empieza a barrer en un tick al azar y cada intervalo varía ±2 ticks. Antes la fase dependía del orden de registro y A decidía siempre antes: invertir ese orden pasaba el 3 contra 3 de 12–0 a 3–9.
  - **Ruta recalculada y bloqueo por avance real (D066):** un soldado empujado fuera de su ruta por la evitación (por ejemplo, tras la pared alta) recalcula desde 1 m, en lugar de 5 m. El bloqueo se mide por lo que se acorta la ruta pendiente, no por el desplazamiento. Antes, en la mitad de las ejecuciones uno quedaba yendo y viniendo contra la pared sin llegar ni bloquearse.
  - En igualdad de condiciones (3 contra 3, mismo terreno) el resultado ya está equilibrado (tabla en «Hallazgos»).
- **M3, etapa 3 (escuadrón: ocupar una línea de cobertura):**
  - **Orden `OCCUPY_COVER_LINE` (D067):** con varios soldados seleccionados, Ctrl + clic derecho en el suelo junto a una línea de coberturas. Cada uno recibe un puesto distinto a ≤ 12 m del punto, reservado antes de salir, y va con llegada precisa. Marcas verdes en los puestos asignados; el registro muestra la orden y su final.
  - **Reparto (`SquadController`):** puntúa cada par soldado-puesto con la misma evaluación de cobertura y la memoria de ese soldado, y asigna el mejor par global, uno a uno. Los puestos ya asignados cuentan como ocupados: cruzar por el de un compañero suma congestión.
  - **Rechazos:** «no queda puesto libre en esa línea» para los que no caben y «no hay coberturas cerca de ese punto» lejos de cualquier cobertura. Un rechazado no se mueve. Quien ya tiene un puesto de esa línea no lo pierde por repetir la orden (D068).
  - **Un segundo escuadrón** solo toma puestos libres: no quita reservas ni cambia destinos del primero.
  - **Después:** el puesto pasa a ser el ancla de cada soldado y vuelve a decidir solo (vigilar, asomarse, cambiar si lo flanquean). Un STOP a uno solo le afecta a él.
  - **Mejora (D069):** quien llega a un puesto sin conocer amenazas mira por encima de la cobertura. Antes miraba a lo largo de la pared, hacia donde caminaba, y no veía llegar al enemigo.
- **RTS-004, etapa 1 (fuego de supresión):**
  - **Orden `SUPPRESS` (D070):** con soldados seleccionados, Alt + clic derecho en el suelo (o sobre un enemigo). Disparan ráfagas hacia ese punto durante 8 s, con la cadencia, dispersión y munición normales, y la orden termina sola («terminaron», D071). La ficha dice «suprimiendo zona (N s)».
  - Solo se acepta si la línea llega a la zona: una pared baja delante del enemigo cuenta, una pared lejos de la zona no («sin línea de tiro hacia la zona»). También rechaza zonas fuera de alcance y sin munición.
  - Un aliado en la línea hace esperar sin dispararle. STOP u otra orden la cortan. Se cumple con alto el fuego, y la IA de cobertura no la interrumpe.
  - Las balas suprimen por proximidad como cualquier otra: dos soldados suprimiendo inmovilizan a un rojo tras su pared baja aunque nadie lo vea.
- **RTS-004, etapa 2 (avance por saltos):**
  - **El inmovilizado a cubierto baja la cabeza (D073):** en su puesto reservado e inmovilizado, no dispara por su cuenta y deja su propio ataque; un ataque ordenado lo cumple. Al descubierto sigue disparando (D057). Es la opción recomendada en la entrega anterior; el usuario pidió continuar sin elegir.
  - **Orden `ADVANCE_BY_BOUNDS` (D074):** con dos o más soldados seleccionados, Ctrl + Alt + clic derecho en el destino. El escuadrón se parte en dos elementos por su lado. Salta uno a la siguiente fila de coberturas (5–20 m, con el reparto de RTS-003) mientras el otro espera a cubierto, y cambian; cerca del destino, la última fila es la línea del destino. Antes de cada salto, el que cubre suprime lo que recuerda y el otro sale 1,5 s después.
  - **Pasos con emisor `squad` (D075):** no llenan el registro, la IA de cobertura no toca a los miembros, y una orden del jugador a uno lo saca del avance (los demás siguen). Si un elemento cae entero, el otro sigue solo.
  - **Laboratorio de avance por saltos:** filas de paredes bajas escalonadas cada 14 m entre los dos bandos; botón propio en el arranque. La ficha dice «avance por saltos (salto N): salta / cubre».
- **RTS-004, etapa 3 (medida y ajuste):**
  - **Saltos corriendo (D077, pedido por el usuario):** quien salta va a 6 m/s (las demás órdenes, a 3,5 m/s). La ficha dice «corriendo hacia la cobertura CV-NN».
  - **Blanco en movimiento (D078):** al atacar, la dispersión crece con la velocidad del blanco: × 2 si corre, × 1,58 si va al paso.
  - **Supresión al borde de la cobertura (D079):** la supresión de zona apunta a la altura de la cabeza, no a la del pecho.
  - **Medida (24 semillas):** hacia la fila 3, con los rojos disparando, avanzar todos al paso cuesta a A sus 4 soldados sin abatir a ninguno de B. A saltos corriendo pierde 2,00 y abate a 1,71 de B; llegan 0,63 de media. Tabla en RTS-004.
- **RTS-005 (cobertura en toda la superficie y campo de pruebas), pedida por el usuario:**
  - **Cobertura de superficie (D080, D082):** paredes y cajas con `CoverVolume` ofrecen un puesto por metro en todas sus caras (asomo en los extremos de las altas). La IA de cobertura compara como mucho dos puestos por superficie, así elige entre coberturas distintas, y varios soldados comparten una pared sin amontonarse.
  - **Orden de línea junto a la pared pedida (D084)** y **aproximación por detrás del puesto (D085):** los que van al fondo de la pared ya no se atascan con los sentados.
  - **Campo de pruebas:** 80 × 120 m, simétrico, con paredes bajas (1,0 m), de media altura (1,3 m) y altas (2,5 m), largas y cortas, cajas, sacos terreros, pilares, una esquina en L y un bloque.
    - Botones «+ Azul (1)» y «+ Rojo (2)»: añaden soldados con un clic en el suelo, sin reiniciar (rechaza dentro de una pared).
    - «Mandas: … (Tab)»: pasa a mandar al otro bando (D083).
  - **Semilla de batalla (D086):** la dispersión dependía solo del ID y los mismos soldados tenían siempre la misma suerte. En el campo, simétrico, A ganaba 21 de 24 combates. Con la semilla de batalla: 12–11. El campo sortea una en cada apertura (sale en el registro); las pruebas fijan la de siempre.
  - Los laboratorios anteriores siguen con sus puntos de autor (D081).
- **RTS-006, etapas 1 y 2 (posturas), recomendación aceptada por el usuario:**
  - **Eje de postura (D087):** de pie o agachado, con 0,4 s para cambiar. Agachado, los ojos, el pecho, la cabeza, la boca del arma y la cápsula que reciben las balas bajan de verdad: tras una pared de 1,3 m queda tapado del todo; tras una de 1,0 m dispara con solo la cabeza fuera. Al moverse, de pie al instante; no dispara mientras cambia.
  - **Postura autónoma (D088, D089):**
    - En su puesto, el soldado se agacha.
    - Tras una pared media se incorpora a observar 2 s cada 3–6 s, y si ve a alguien le dispara de pie.
    - Tras una baja dispara agachado.
    - Inmovilizado, queda agachado.
    - Con fuego ordenado, toma la postura más baja con línea.
    - La ficha dice «agachado», «incorporándose» u «observando».
  - **Laboratorio de posturas**, con botón en el arranque y las herramientas del campo.
  - **Primera medida (24 semillas):**
    - Los saltos corriendo llegan 2,58 de 4 (antes 1,00), con 1,42 bajas de A (2,25).
    - El cruce con apoyo cae en 1 de 24 (4).
    - El duelo 3 contra 3 con supresión se alarga al doble y 5 de 24 no terminan: es lo que ajusta la etapa 3.
- **RTS-006, etapa 3 (medida y ajuste, D091):**
  - **Ritmo de alerta:** quien recuerda a un enemigo se incorpora a observar cada 1–2 s, no cada 3–6 s.
  - **Asomo de observación:** tras una pared alta, aunque no recuerde a nadie, sale por un lado de la pared a mirar, alternando lados (`PeekController.try_observe`), nunca con una orden del jugador ni en un avance por saltos.
  - El laboratorio de posturas tiene una pared alta (2,5 m) en el centro.
  - **Medida (24 semillas):**
    - Duelo 3 contra 3 con supresión: 13–10, 1 sin vencedor (antes 5), 26,9 s (antes 41,0).
    - Sin supresión: 12–12–0.
    - Saltos sin cambios: llegan 2,54 de 4.
    - A cambio, el cruce con apoyo cae en 7 de 24 (1 antes del ajuste; 4 antes de RTS-006).
  - **Diagnóstico del campo (D092):** dos de los combates sin vencedor eran un soldado tras una pared baja con otra más alta delante, que agachado no veía a nadie y nunca se incorporaba. Ahora, sin nadie a la vista, observa como tras una pared media. Los demás combates sin vencedor terminan con dos supervivientes a 61 m, fuera del alcance de vista.
- **RTS-007 (oído, señales y supresión moderada y extrema; doc 09, SIG-01 a SIG-03):**
  - **Oído (D093):**
    - Quien no ve al tirador oye sus disparos hasta 150 m y anota una «zona oída» aproximada: dirección ±15°, distancia ±30 %, sin entidad y nunca exacta.
    - Se cubre de ella y mira hacia ella, pero no le dispara.
    - Una zona se refresca en vez de duplicarse y desaparece al ver al enemigo.
    - F3: línea violeta.
  - **Señal visual (D094):**
    - Condiciones: el soldado está suprimido, en su puesto y viendo a un enemigo.
    - Levanta el brazo hacia él 1,5 s (brazo amarillo provisional), como mucho cada 5 s.
    - Reciben una «zona señalada» los compañeros a ≤ 30 m que lo miran y sin pared en medio. F3: línea celeste.
    - El registro dice quién recibe y por qué no reciben los demás («de espaldas», «tapado», «fuera de alcance»).
  - **Supresión moderada y extrema (D095):**
    - Suprimido: asomos de 1,5 s, con esperas sorteadas de 3–6 s y por turnos con los compañeros a < 10 m.
    - Inmovilizado: ni se asoma ni observa, pero puede señalar.
    - `CoverService.remove` quita un puesto; el asomo hacia él se cancela.
    - Corrige el ritmo de alerta de D091 bajo supresión, que aplazaba la observación sin fin.
  - **Medida (24 semillas):**
    - Duelos y saltos como antes de RTS-007: 3 contra 3 con supresión 10–13–1, 25,9 s; saltos corriendo, llegan 2,88 de 4.
    - Con turnos también sin supresión, los duelos duraban 6 s más: por eso solo hay turnos bajo supresión.
- **RTS-008 (avance cauteloso hacia el último contacto, D099):**
  - La memoria guarda el último contacto (visto, oído o señalado) durante 90 s.
  - Condiciones: el soldado no tiene órdenes y lleva 8 s sin ver a nadie, sin estar suprimido y sin disparar.
  - Va de cobertura en cobertura hacia el contacto, al paso, con 4 s de pausa en cada puesto. Cada puesto lo acerca al menos 4 m y protege de ese lado; sin puesto, da un paso corto al descubierto.
  - Al ver a alguien o quedar suprimido, se detiene y decide la IA de cobertura. A 10 m del contacto, lo da por revisado.
  - La ficha dice «avanzando con cautela».
  - **Medida (24 semillas):** en el campo terminan los 24 combates (antes 21). Duelos, saltos y apoyo, sin cambios.
- **RTS-009 (M4-A: estados de salud, D100):**
  - Un impacto con salud restante deja herido (velocidad × 0,75).
  - Sin salud: abatido (sangra 30 s), crítico (cabeza o mucho daño; 5 s) o muerto, este solo con un perfil de daño explícitamente fatal. Al vencer el plazo, muere.
  - El daño nuevo nunca mejora ni da tiempo. Los plazos usan el reloj de simulación.
  - Abatido o crítico: fuera de combate, sin colisión, con disco naranja o rojo; el registro dice el motivo y la ficha, el tiempo que queda.
  - `Soldier.is_alive()` pasa a `is_capable()`; `went_down` es «fuera de combate» y `died`, la muerte real.
  - Revisión de D099: el avance cauteloso cuenta solo a quien se puede disparar, y un paso a un puesto no se corta al ver a alguien.
  - **Medida (24 semillas):** el campo termina los 24 combates. Duelos y apoyo sin cambios. Los saltos corriendo llegan 2,17 de 4 (2,96), solo por la penalización del herido (sin ella, 2,88).
- **RTS-010 (M4-B: RCP, D101):**
  - Un compañero capaz que ve caer a un crítico (≤ 6 m, o ≤ 60 m con línea de vista), sin orden del jugador ni supresión, corre a reanimarlo si llega antes del límite; el jugador también puede mandarlo (orden CPR, clic derecho sobre el cuerpo).
  - La RCP empieza estrictamente antes del límite de 5 s, dura 3 s aunque acabe después y deja al herido estabilizado (fuera de combate, sin plazo, disco verde). Un intento por episodio.
  - Interrumpida (STOP, otra orden o rescatista abatido): muere en el límite original o, si ya pasó, en el acto. Daño fatal la cancela; no fatal, no.
  - `CasualtyCare` reserva la víctima, resuelve inicio y final después de los soldados en cada tick y cierra la orden; mientras atiende, la IA no interrumpe al rescatista.
  - **Medida (24 semillas):** duelos y 3 contra 3 dentro de la variación; los saltos corriendo llegan 2,50 de 4 (2,17). En el campo terminan 23 de 24: en uno, los dos últimos se quedan sin munición (no hay reabastecimiento).
- **RTS-011 (M4-C: tratamiento y rescate, D102):**
  - Al abatido se le trata 4 s con una carga de botiquín (la del rescatista o la del herido) y queda estabilizado; cancelar no cura ni gasta. Una sola reserva y un solo consumo por víctima.
  - `RescuePlanner` elige la cobertura a ≤ 50 m que taparía al herido, o dice por qué se trata en el sitio; el arrastre llega en M4-D.
  - Respuesta propia revisada a petición del usuario: sabe de la caída quien la ve, la oye (≤ 20 m) o está a 6 m; va también el suprimido; primero el más urgente; sin cadenas de rescatistas. Quien sabe de un caído no avanza hacia el contacto.
  - **Medida (24 semillas):** el campo termina los 24 combates (15,9 s). Las peleas con cobertura se acortan porque el rescatista trata al descubierto (tabla en RTS-011).

## Implementado pendiente de verificar

- Uso con ratón y teclado reales: PM-M3-06 a PM-M3-09 y PM-M4-01 a PM-M4-03 (las anteriores ya no se pueden hacer desde el menú, D090). Las pruebas inyectan eventos por el viewport y las capturas se hicieron con ventana real (las de RTS-003 etapa 3 y RTS-004, con el Ctrl, Alt o Ctrl + Alt + clic derecho inyectado), pero ninguna persona lo ha jugado todavía.

## Evidencia reciente

| Tarjeta/caso | Comando o pasos | Esperado | Observado | Evidencia |
|---|---|---|---|---|
| Suite tras RTS-011 | `run_tests.gd` | Código 0 | 670 comprobaciones, 0 fallos, sin errores ni avisos del motor (incluye `test_treatment`, 47) | consola, 2026-10-21 |
| M4-01 tras RTS-011, 10 minutos | `soak_combat.gd -- --minutes 10` en los cuatro laboratorios | Sin errores ni violaciones | 0 violaciones (con las invariantes de tratamiento y botiquín), 0 errores y 0 huérfanos; 42, 31, 26 y 69 tratamientos y 9, 3, 4 y 8 RCP (campo, cobertura, saltos, combate) | consola, 2026-10-21 |
| M4-02 tras RTS-011 | Medidas y sondas, 24 semillas | Explicar cambios | Tabla en RTS-011 | consola, 2026-10-21 |
| Suite tras RTS-010 | `run_tests.gd` | Código 0 | 623 comprobaciones, 0 fallos, sin errores ni avisos del motor (incluye `test_cpr`, 59) | consola, 2026-10-21 |
| M4-01 tras RTS-010, 10 minutos | `soak_combat.gd -- --minutes 10` en los cuatro laboratorios | Sin errores ni violaciones | 0 violaciones (con las invariantes de RCP), 0 errores y 0 huérfanos; 7, 5, 2 y 7 RCP, 3, 2, 1 y 2 estabilizados (campo, cobertura, saltos, combate) | consola, 2026-10-21 |
| M4-02 tras RTS-010 | Medidas y sondas, 24 semillas | Explicar cambios | Tabla en RTS-010 | consola, 2026-10-21 |
| Visual RTS-010 | `tools/capture_cpr.gd -- <carpeta>` | Rescatista junto al cuerpo; disco verde | Confirmado en `cpr_active.png` y `cpr_stabilized.png` | capturas del 2026-10-21 (no versionadas) |
| Suite tras RTS-009 | `run_tests.gd` | Código 0 | 564 comprobaciones, 0 fallos, sin errores ni avisos del motor (incluye `test_health_states`, 26, y `test_contact_search`, 20) | consola, 2026-10-21 |
| M4-01, 10 minutos | `soak_combat.gd -- --minutes 10` en los cuatro laboratorios | Sin errores ni violaciones | 0 violaciones (con las invariantes de salud), 0 errores y 0 huérfanos | consola, 2026-10-21 |
| M4-02 | Medidas y sondas, 24 semillas | Explicar cambios | Tabla en RTS-009 | consola, 2026-10-21 |
| Visual RTS-009 | `tools/capture_health.gd -- <carpeta>` | Discos naranja y rojo | Confirmado en `health_states.png` | captura del 2026-10-21 (no versionada) |
| Suite tras RTS-008 | `run_tests.gd` | Código 0 | 536 comprobaciones, 0 fallos, sin errores ni avisos del motor (incluye `test_contact_search`, 18) | consola, 2026-10-21 |
| ADV-02, 10 minutos | `soak_combat.gd -- --minutes 10` en los cuatro laboratorios | Sin errores ni violaciones | 0 violaciones, 0 errores y 0 huérfanos; 3, 10, 12 y 36 pasos de avance (campo, cobertura, saltos, combate) | consola, 2026-10-21 |
| ADV-03 | Medidas y sondas, 24 semillas | Campo con menos combates sin vencedor; lo demás igual | Tabla en RTS-008 | consola, 2026-10-21 |
| Suite tras RTS-007 | `run_tests.gd` | Código 0 | 506 comprobaciones, 0 fallos, sin errores ni avisos del motor (incluye `test_hearing` 15, `test_signals` 22, `test_suppression_levels` 20 y M3-49b, M3-50) | consola, 2026-10-21 |
| M3-51, 10 minutos | `soak_combat.gd -- --minutes 10` en los cuatro laboratorios (semilla 20261020) | Sin errores ni violaciones | Campo: 32 rondas, 2460 zonas oídas, 73 señales. Cobertura: 21 rondas, 32 señales. Saltos: 21 rondas, 24 señales. Combate: 17 rondas. 0 violaciones y 0 errores en los cuatro | consola, 2026-10-21 |
| Medidas RTS-007 | `measure_cover_exchange`, `measure_bounds`, `measure_fire_support` (`-- --runs 24`), sondas de duelo y del campo | Sin empeorar | Tabla en RTS-007 | consola, 2026-10-21 |
| Visual RTS-007 | `tools/capture_signals.gd -- <carpeta>` | Brazo y línea celeste | Confirmado en `signals_gesture.png` | captura del 2026-10-21 (no versionada) |
| Suite tras RTS-006 etapa 2 | `run_tests.gd` | Código 0 | 434 comprobaciones, 0 fallos (1 ejecución completa; cada suite también por separado) | consola, 2026-10-20 |
| RTS-006: M3-42 a M3-45 | `test_lab_posture` (42 comprobaciones) | Ver RTS-006 | Pasan las 42 | consola, 2026-10-20 |
| Suite tras RTS-006 etapa 3 | `run_tests.gd` | Código 0 | 442 comprobaciones, 0 fallos (incluye M3-48 y M3-49) | consola, 2026-10-20 |
| M3-46 tras la etapa 3 | `soak_combat.gd -- --minutes 10` en los cuatro laboratorios (semilla 20261020) | Sin errores ni violaciones | 0 violaciones, 0 errores y 0 huérfanos en los cuatro (la primera pasada del campo encontró un asomo de observación en un avance por saltos; corregido) | consola, 2026-10-20 |
| M3-47 | `measure_cover_exchange`, `measure_bounds`, `measure_fire_support` (`-- --runs 24`), sondas de duelo y del campo | Antes y después | Tabla en RTS-006 | consola, 2026-10-20 |
| Visual RTS-006 etapa 3 | `tools/capture_posture.gd -- <carpeta>` | Pared alta visible con puestos | Confirmado en `posture_crouched.png` | captura del 2026-10-20 (no versionada) |
| M3-46 posturas, 10 minutos | `soak_combat.gd -- --minutes 10` en los cuatro laboratorios, con la postura autónoma | Sin errores ni violaciones | 0 violaciones, 0 errores y 0 huérfanos en los cuatro; detalle en RTS-006 | consola, 2026-10-20 |
| Visual RTS-006 | `tools/capture_posture.gd -- <carpeta>` | Cápsulas bajas; el rojo pierde de vista al de la pared media | Confirmado en 2 capturas | capturas del 2026-10-20 (no versionadas) |
| Suite completa | `Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd` | Código 0, sin errores del motor | 392 comprobaciones, 0 fallos en 3 ejecuciones seguidas (tras RTS-005 y D086) | consola, 2026-10-20 |
| RTS-005: M3-36 a M3-39 | `test_lab_field` (27 comprobaciones) | Ver RTS-005 | Pasan las 27; detalle en la tarjeta | consola, 2026-10-20 |
| M3-41 campo, 10 minutos | `soak_combat.gd -- --minutes 10 --lab field` (semilla 20261020) | Sin errores ni violaciones | 30 rondas, 6215 disparos, 158 bajas, 412 órdenes (54 de línea, 80 de avance), 29 soldados añadidos; A 10, B 19, sin vencedor 1; 0 violaciones, 0 errores, 0 huérfanos; 74,7 s reales | consola, 2026-10-20 |
| 10 minutos tras D086 | Ídem con `--lab cover`, `--lab bounds` y sin laboratorio | Sin errores ni violaciones | Cobertura: 14 rondas, A 10 / B 3. Saltos: 24 rondas, A 18 / B 5. Combate: 15 rondas, A 6 / B 7 (antes A 12 / B 1). 0 violaciones y 0 errores en los tres | consola, 2026-10-20 |
| Medidas tras D086 | `measure_cover_exchange`, `measure_bounds` y `measure_fire_support`, `-- --runs 24` | Confirmar D073 y D077–D079 sin el sesgo | Tabla en «Hallazgos» | consola, 2026-10-20 |
| Visual RTS-005 | `tools/capture_field.gd -- <carpeta>` | Puestos por metro, pared compartida, añadidos | 4 capturas revisadas: cruces en todas las caras, varios en una pared, los añadidos van a los extremos del muro alto, vista entera | capturas del 2026-10-20 (no versionadas) |
| M3-33 saltos frente a todos a la vez | `tools/measure_bounds.gd -- --runs 24` | Saltos corriendo con menos bajas de A | Bajas de A: todos al paso 4,00, saltos al paso 3,25, saltos corriendo 2,00. Bajas de B: 0,00, 0,75 y 1,71. Tabla en RTS-004 | consola, 2026-10-20 |
| M3-35 duelo y apoyo tras D078 y D079 | `measure_cover_exchange.gd` y `measure_fire_support.gd`, `-- --runs 24` | Sin desequilibrio en 3 contra 3 con supresión | 3 contra 3: 12–12 con supresión y 15–9 sin ella. M3-26 con apoyo: el corredor cae en 3 de 24 (antes 17). Tabla en «Hallazgos» | consola, 2026-10-20 |
| 10 minutos tras la etapa 3 | `soak_combat.gd -- --minutes 10` con `--lab bounds`, `--lab cover` y sin laboratorio (semilla 20261020) | Sin errores ni violaciones | Saltos: 19 rondas, 3481 disparos, 63 avances, 80 saltos. Cobertura: 21 rondas, 47 supresiones. Combate: 15 rondas. 0 violaciones y 0 errores en los tres | consola, 2026-10-20 |
| Visual RTS-004 etapa 3 | `tools/capture_bounds.gd -- <carpeta>` | Ficha «corriendo» | «corriendo hacia la cobertura CV-09»; al final, dos azules en la fila 3 | 2 capturas revisadas el 2026-10-20 (no versionadas) |
| M3-28 a M3-31 avance por saltos | `test_lab_bounds` | Ver RTS-004 | Pasan los 34; detalle en la tarjeta | consola, 2026-10-20 |
| M3-32 resistencia con avances | `soak_combat.gd -- --minutes 10 --lab bounds` (semilla 20261020) | Sin errores ni violaciones | 24 rondas, 3167 disparos, 94 bajas, 409 órdenes (70 avances con 158 soldados y 92 saltos, 60 de línea, 42 de supresión); A 16, B 7, sin vencedor 1; 0 violaciones, 0 errores, 0 huérfanos; 20,4 s reales | consola, 2026-10-20 |
| M3-27 tras la etapa 2 | `soak_combat.gd -- --minutes 10 --lab cover` | Sin violaciones | 27 rondas, 2333 disparos, 109 bajas, 436 órdenes (89 de línea, 44 de supresión); A 18, B 8, sin vencedor 1; 0 violaciones; 18,7 s reales | consola, 2026-10-20 |
| M2-8 tras la etapa 2 | `soak_combat.gd -- --minutes 10` | Sin violaciones | 17 rondas, 555 disparos, 94 bajas; A 13, B 1, sin vencedor 3; 0 violaciones; 22,6 s reales | consola, 2026-10-20 |
| M3-28 duelo con D073 | `tools/measure_cover_exchange.gd -- --runs 24` | Sin desequilibrio | 3 contra 3: 11–13 sin supresión y 11–13 con ella (antes de D073: 12–12 y 11–13). Tabla en «Hallazgos» | consola, 2026-10-20 |
| M3-26 con D073 | `tools/measure_fire_support.gd -- --runs 24` | Registrar | Con apoyo, el corredor cae en 17 de 24 (antes 23) y recorre 17,5 m (antes 10,1 m); B dispara 24,5 veces (antes 37) | consola, 2026-10-20 |
| Visual RTS-004 etapa 2 | `Godot --path . --script res://tools/capture_bounds.gd -- <carpeta>` | Saltos alternos y fichas | `bounds_moving.png`: fichas «avance por saltos (salto 3): salta», marcas de los puestos de la fila 2. `bounds_done.png`: los cuatro azules abatidos (dos en la fila 1, dos entre la 1 y la 2) y «terminado: 4 abatidas» | 2 capturas revisadas el 2026-10-20 (no versionadas) |
| M3-23 a M3-25 supresión | `test_lab_fire_support` | Ver RTS-004 | Pasan los 21; detalle en la tarjeta | consola, 2026-10-20 |
| M3-26 apoyo a un corredor | `tools/measure_fire_support.gd -- --runs 24` | Registrar | Con apoyo, B acierta el 8 % de sus disparos (47 % sin apoyo) y el corredor recorre 10,1 m (1,3 m), pero cae en 23 de 24 (24 de 24). Tabla en RTS-004 | consola, 2026-10-20 |
| M3-27 resistencia con supresión | `soak_combat.gd -- --minutes 10 --lab cover` (semilla 20261020) | Sin errores ni violaciones | 29 rondas, 2469 disparos, 104 bajas, 437 órdenes (83 de línea con 194 puestos, 47 de supresión con 624 disparos), 72 asomos; A 19, B 9, sin vencedor 1; 0 violaciones, 0 errores, 0 huérfanos; 16,3 s reales | consola, 2026-10-20 |
| M2-8 tras la etapa 1 | `soak_combat.gd -- --minutes 10` | Sin violaciones | 17 rondas, 557 disparos, 94 bajas; A 13, B 1, sin vencedor 3; 0 violaciones; 10,0 s reales | consola, 2026-10-20 |
| Visual RTS-004 etapa 1 | `Godot --path . --script res://tools/capture_fire_support.gd -- <carpeta>` | Trazadoras a la zona y ficha | `suppress_firing.png`: trazadoras hacia la pared de B-SOL-01, «suprimiendo zona (6 s)», supresión de B-SOL-01 1,00 | 1 captura revisada el 2026-10-20 (no versionada) |
| M3-18 ocupar línea | `test_lab_squad` | Puestos distintos, reservados antes de salir; llegan | Los 4 aceptan; CV-06, CV-09, CV-10 y CV-05, iguales al plan calculado justo antes; los 4 a cubierto sin bloqueos; el registro muestra «4 aceptada(s)» y «terminado: 4 llegaron». Una ruta del reparto pasa por el puesto de otro | consola |
| M3-19 rechazos | `test_lab_squad` | Rechazo con motivo, sin moverse | Con 3 puestos, A-SOL-04 rechazado («no queda puesto libre en esa línea»), también al repetir la orden; lejos de coberturas, los 4 rechazados; el rechazado no se mueve y los demás conservan puesto y camino | consola |
| M3-20 dos escuadrones | `test_lab_squad` | El segundo solo toma puestos libres | El primero conserva reservas y destinos; los 4 llegan a 4 puestos distintos | consola |
| M3-21 después de la orden | `test_lab_squad` | Ancla en el puesto; decide solo; STOP individual | Ancla = puesto. Ninguna orden autónoma en ruta. Los que ven a B deciden alrededor de su puesto. El detenido se para y suelta su puesto; los otros 3 llegan | consola |
| M3-22 resistencia con órdenes de línea (antes de RTS-004) | `soak_combat.gd -- --minutes 10 --lab cover` (semilla 20261020) | Sin errores ni violaciones | 29 rondas, 2256 disparos, 107 bajas, 395 órdenes aleatorias (80 de línea, 180 puestos asignados), 63 asomos, 49 inmovilizaciones; A 18, B 10, sin vencedor 1; 0 violaciones, 0 errores, 0 huérfanos; 16,8 s reales | consola, 2026-10-20 |
| M2-8 tras RTS-003 | `soak_combat.gd -- --minutes 10` | Sin violaciones | 17 rondas, 555 disparos, 94 bajas, 439 órdenes; A 13, B 1, sin vencedor 3; 0 violaciones, 0 errores, 0 huérfanos; 10,4 s reales | consola, 2026-10-20 |
| M3-16 / M3-17 | `test_lab_cover_both` | Cada bando en su línea; duelo | Los 7 a cubierto, cada uno en su línea; en el duelo, los 3 de B se cubren solos (CV-13, CV-19, CV-20), los dos bandos se asoman, disparan y se suprimen | consola |
| Regresión D066 | Script de depuración: 30 aperturas del laboratorio con la semilla por defecto | Nadie atascado tras la pared alta | 0 de 30 (antes de D066, alrededor de la mitad) | consola, 2026-10-20 (script no versionado) |
| M3-14 intercambio | `tools/measure_cover_exchange.gd -- --runs 24` | Registrar | Tabla en «Hallazgos» | consola, 2026-10-20 |
| Visual etapa 3 | `Godot --path . --script res://tools/capture_squad.gd -- <carpeta>` (la carpeta debe existir) | Marcas en los puestos; los 4 a cubierto | `squad_ordered.png`: marcas verdes en los puestos y fichas «hacia la cobertura CV-NN». `squad_arrived.png`: los 4 «a cubierto en CV-NN»; los de la pared baja ven a B | 2 capturas revisadas el 2026-10-20 (no versionadas) |
| Visual M3 | `tools/capture_cover.gd -- <carpeta>` | Asomo, supresión y las dos líneas | Revisadas tras D063 | 6 capturas (no versionadas) |

Las filas de evidencia de M1, M2 y las etapas 1 y 2 de M3 están en sus tarjetas.

## Hallazgos de esta etapa

**Ventaja fija del Bando A (D086).** La dispersión de cada soldado se sembraba solo con su ID: A-SOL-01…04 tenían siempre los mismos primeros disparos. Sortear el escalonado (D065) no lo cambiaba. En el campo, simétrico: A 21 / B 3 (primer impacto 17–7). Con la semilla de batalla: 12–11 y uno sin vencedor (primer impacto 14–10).

**Medidas repetidas con la semilla de batalla** (24 semillas; entre paréntesis, las de la etapa 3 de RTS-004):

| Medida | Resultado |
|---|---|
| Duelo 3 contra 3, sin supresión / con supresión | 11–13 (15–9) / 10–14 (12–12) |
| «Solo A» a cubierto, sin / con supresión | 16–8 (17–7) / 10–14 (10–13) |
| Saltos hacia la fila 3: todos al paso / saltos al paso / saltos corriendo | Bajas de A 4,00 / 3,79 / 2,25 (4,00 / 3,25 / 2,00); bajas de B 0,00 / 0,38 / 1,58 (0,00 / 0,75 / 1,71); llegan 0 / 0,21 / 1,00 (0 / — / 0,63) |
| Cruce de 40 m con apoyo (M3-26) | El corredor cae en 4 de 24 (3) y recorre 35,8 m |

Las conclusiones de D073 y D077–D079 se mantienen. El 15–9 sin supresión que se vigilaba era sesgo de semilla: queda 11–13.

**Duelo tras D078 y D079 (etapa 3 de RTS-004)**, mismas condiciones y 24 semillas:

| Supresión | Cobertura | A gana | B gana | Bajas A | Bajas B |
|---|---|---|---|---|---|
| no | ninguno | 21 | 3 | 1,00 | 2,71 |
| no | solo A | 17 | 7 | 1,88 | 2,25 |
| no | ambos | 22 | 2 | 0,79 | 2,83 |
| no | ambos 3c3 | 15 | 9 | 1,58 | 2,29 |
| sí | ninguno | 24 | 0 | 0,21 | 3,00 |
| sí | solo A | 10 | 13 | 2,67 | 1,33 |
| sí | ambos | 24 | 0 | 0,38 | 3,00 |
| sí | ambos 3c3 | 12 | 12 | 1,67 | 1,88 |

- **Correr a cubrirse ya compensa:** «solo A» pasa de 6–18 a 17–7 sin supresión, porque a quien corre se le acierta menos (D078).
- **El 3 contra 3 con supresión sigue igualado (12–12).** Sin supresión queda 15–9 (antes 11–13), que puede ser ruido de 24 semillas o el efecto de D078 sobre B mientras corre a su línea.
- **Avance por saltos:** lo que más mata ahora es estar quieto tras una pared baja, a 48 m, con la cabeza al aire. Las posturas quedan fuera de RTS-004.

**Anteriores (etapa 2 de RTS-004)**:

**M3-14 y M3-17, con D073 (etapa 2 de RTS-004):** B empieza al descubierto a 40 m, en la posición simétrica de A, y los dos bandos disparan desde el primer barrido. 24 semillas por fila. «Ambos 3c3» quita a A-SOL-04 antes de empezar: es la única fila en igualdad de condiciones. Entre paréntesis, la misma medida justo antes de D073.

| Supresión | Cobertura | A gana | B gana | Bajas medias de A | Bajas medias de B | Duración media | Asomos |
|---|---|---|---|---|---|---|---|
| no | ninguno | 21/24 | 3 | 1,00 | 2,71 | 1,5 s | 0 |
| no | solo A | 6/24 | 18 | 3,42 | 0,92 | 4,0 s | 19 |
| no | ambos | 21/24 (21) | 3 | 1,21 | 2,79 | 10,4 s | 111 |
| no | ambos 3c3 | 11/24 (12) | 13 | 2,00 | 2,13 | 14,3 s | 136 |
| sí | ninguno | 24/24 | 0 | 0,21 | 3,00 | 2,0 s | 0 |
| sí | solo A | 5/24 | 19 | 3,50 | 0,67 | 6,6 s | 35 |
| sí | ambos | 23/24 (23) | 1 | 0,63 | 2,88 | 11,7 s | 142 |
| sí | ambos 3c3 | 11/24 (11) | 13 | 1,79 | 1,71 | 16,3 s | 188 |

- **Sesgo corregido:** a 3 contra 3 queda 11–13 y 12–12 (antes 10–2 y 9–3). Las filas de 4 contra 3 siguen favoreciendo a A por número, como se espera.
- **Cubrirse en solitario sigue perdiendo** en este cara a cara a 40 m («solo A»): quien corre o se asoma deja de disparar y recibe fuego. Hace falta fuego y movimiento coordinado (unos cubren mientras otros se mueven), que queda como siguiente táctica de escuadrón.
- **Reparto de la línea (incertidumbre de la etapa 3):** a lo largo de una pared, cruzar por detrás del puesto de un compañero a veces es inevitable. Con la congestión de los ya asignados, en M3-18 solo una ruta de cuatro pasa por un puesto ajeno, y nadie se bloquea. En la prueba de 10 minutos, 80 órdenes de línea no dejaron dobles reservas ni reservas de abatidos.
- **Inmovilizar y dejar de disparar fue una espiral.** El primer bando en suprimir ganaba siempre, por eso D057.
- **Supresión de apoyo (M3-26):** funciona (B acierta 6 veces menos), pero no basta para cruzar 40 m al descubierto delante de tres tiradores a 29 m. Con D073 (el inmovilizado a cubierto deja de disparar por su cuenta) el corredor cae en 17 de 24 en vez de 23 y llega casi el doble de lejos, sin desequilibrar el duelo 3 contra 3. Por eso los saltos son cortos, de cobertura a cobertura (D074).
- **La supresión mata tras una pared baja:** sin posturas, la cabeza (1,7 m) asoma sobre la pared (1,3 m) y parte del cono la alcanza. En `test_lab_bounds`, con los rojos en alto el fuego, el elemento que cubre abatió a los tres rojos durante el avance.
- **Avance por saltos con los rojos disparando, antes de la etapa 3:** los cuatro azules caían antes de la fila 3 en todos los modos. La etapa 3 lo midió y lo corrigió con D077 a D079.
- **Tiempo real de las pruebas de 10 minutos:** 10–17 s, muy por debajo del tiempo simulado.

## Hardware de referencia

CPU AMD Ryzen 5 5500 (12 hilos) · GPU NVIDIA GeForce RTX 3070 Ti · Windows 11 Pro (Godot informa `Windows 10.0.26200`) · RAM sin registrar.

## Contratos y decisiones que afectan la tarea

D004, D024–D102. Contratos reales en [CONTRATOS](../CONTRATOS.md).

## Limitaciones conocidas

- **Escuadrón:**
  - El reparto usa lo que cada soldado recuerda al dar la orden. Si nadie conoce aún al enemigo, solo cuenta la ruta: en M3-18 dos soldados acaban tras la pared alta. Desde ahí no ven a nadie y, como cada uno solo usa su propia memoria, no deciden ni se asoman mientras el enemigo no entre en su campo de visión.
  - El avance por saltos solo lo ordena el jugador: ningún escuadrón lo decide por su cuenta. Siempre dos elementos, partidos por su lado; sin objeto de escuadrón persistente.
  - El elemento que cubre elige qué suprimir solo al empezar cada salto; si durante el salto aparece una amenaza nueva, no cambia de zona (sí puede dispararle el fuego a discreción si está libre).
  - Sin contacto previo, el primer salto no tiene supresión (solo se suprime lo recordado).
  - Solo corren los saltos: sin fatiga, y la orden de mover va siempre al paso (D077). El laboratorio de saltos está pensado para avanzar hacia el norte; con destinos laterales los saltos pueden ir a puestos que no protegen de nada.
  - Sin indicador previo de qué puestos se van a ocupar (solo las marcas tras la orden).
- **Cobertura:**
  - Posturas: solo de pie y agachado; ni tumbarse ni moverse agachado. Con el ritmo de alerta (D091), el fuego de apoyo protege algo menos que antes de RTS-006 (el corredor cae en 7 de 24 contra 4). En el campo, con el avance cauteloso (D099), terminan los 24 combates de la sonda; antes quedaban 3 con dos supervivientes a 61 m.
  - Cobertura de superficie solo con cajas rotadas en Y. Los laboratorios anteriores siguen con puntos de autor (D081).
  - Sin amenazas recordadas, nada impide elegir el lado de una pared que da al enemigo.
  - En el campo hay pocos asomos (7 en 10 minutos): solo tres muros altos por lado.
  - Tras un flanqueo, si no hay puesto mejor a ≤ 12 m del ancla, el soldado se queda en uno que protege poco.
  - Los abatidos que no se vieron caer siguen contando como amenaza hasta olvidarse (10 s).
- **Rescate (RTS-011):** se trata en el sitio, sin arrastre (M4-D) ni evaluación del riesgo de la ruta: el rescatista cae a menudo y las peleas con cobertura se acortan. Una carga de botiquín por soldado, sin reabastecer ni médico. El estabilizado se queda donde está.
- **Supresión:** el fuego de supresión lo ordena el jugador, o el elemento que cubre en un avance por saltos. Un inmovilizado al descubierto sigue disparando igual de seguido (D057); a cubierto, deja de disparar por su cuenta (D073).
- **Oído y señales (RTS-007):**
  - El oído no tiene en cuenta paredes ni terreno.
  - La señal solo avisa de un enemigo: no hay petición de ayuda, retirada ni radio (resto del doc 09).
  - El gesto es un brazo provisional, sin animación.
  - Las coberturas no se destruyen todavía (M5): `CoverService.remove` solo lo usan las pruebas.
  - En la medida final, el 3 contra 3 quedó 9–14 y 10–13. Entra en la variación de 24 semillas vista antes (entre 10–14 y 13–10); se vigila.
- **Interfaz:**
  - El jugador no puede ordenar TAKE_COVER a un puesto concreto desde la interfaz (el dispatcher sí lo acepta); la orden de línea con un solo soldado hace algo parecido.
  - Con 4 fichas, el panel del HUD tapa el borde izquierdo de la arena.
- **Laboratorio:**
  - B no dispara mientras va a su línea por orden del laboratorio.
  - El flujo normal es 4 contra 3 a propósito; solo «ambos 3c3» compara en igualdad.
  - En los laboratorios anteriores los rojos no se pueden seleccionar; en el campo de pruebas, sí (Tab).
- **Heredadas:** fuego al enemigo visible más cercano; sin zonas de impacto ni penetración; unidades quietas que no se apartan; formación voraz; sin pausa táctica ni build exportada; la física no es del todo determinista entre ejecuciones.

## Decisiones nuevas

D065–D086 en [DECISIONES](../DECISIONES.md) (D066 sustituye a D031; D073 revisa D057 para quien está a cubierto; D079 cambia la altura de la supresión de la etapa 1 de RTS-004). D073, D078 y D079 los aceptó el usuario el 2026-10-20. D080–D086 (RTS-005) están propuestas. D087–D089, D091 y D092 (RTS-006) y D093–D095 (RTS-007) están propuestas. D099 (RTS-008, revisada en RTS-009), D100 (RTS-009), D101 (RTS-010), D102 (RTS-011), D103 (RTS-012), D104 (RTS-013) y D105 (RTS-014) también (D096–D098 son de ART-001).

## Próximo incremento

- RTS-012 (M4-D) terminada salvo PM-M4-04. Siguiente según el roadmap: M4-E.
- Pendiente del usuario: PM-M3-06 a PM-M3-09 y PM-M4-01 a PM-M4-04.

## Reanudación

Último punto funcional: suite verde (708/708), las cuatro pruebas de 10 minutos OK y las medidas de RTS-012 hechas. RTS-005 a RTS-012 terminadas (falta su prueba manual). Archivos de RTS-012: `game/ai/{drag_relation,casualty_care,rescue_planner}.gd`, `game/units/locomotion.gd`, `game/ui/drag_view.gd`, `content/maps/labs/lab.gd`, `tests/fixtures/labs/lab_casualty.{gd,tscn}`, `tests/suites/test_drag.gd`, `tests/support/combat_soak.gd`, `tools/capture_drag.gd`. Archivos de RTS-011: `game/ai/{casualty_care,rescue_planner,contact_search}.gd`, `game/combat/{health_component,medical_supplies}.gd`, `game/units/{soldier,posture}.gd`, `game/core/{command,command_dispatcher}.gd`, `game/ui/{command_input,hud}.gd`, `content/maps/labs/lab.gd`, `tests/suites/test_treatment.gd`, `tests/support/combat_soak.gd`. Archivos de RTS-010: `game/ai/casualty_care.gd`, `game/combat/health_component.gd`, `game/core/{command,command_dispatcher,order_outcome}.gd`, `game/units/soldier.gd`, `game/ai/posture_controller.gd`, `game/ui/{command_input,hud}.gd`, `content/maps/labs/lab.gd`, `tests/suites/test_cpr.gd`, `tests/support/combat_soak.gd`, `tools/capture_cpr.gd`. Archivos de RTS-009: `game/combat/{health_component,severity_profile,damage_event,fire_control}.gd`, `content/definitions/combat/`, `game/units/soldier.gd`, `content/maps/labs/lab.gd`, `game/ui/hud.gd`, `tests/suites/test_health_states.gd`, `tools/capture_health.gd`. Archivos de RTS-008: `game/ai/contact_search.gd`, `game/ai/threat_memory.gd` (último contacto), `game/ai/autonomous_cover.gd` (`set_anchor`), `game/ui/hud.gd`, `content/maps/labs/lab.gd`, `tests/suites/test_contact_search.gd`, `tests/support/combat_soak.gd`. Archivos de RTS-007: `game/ai/{hearing_service,signal_service,tactical_signal,threat_memory,threat_record,peek_controller,cover_service,posture_controller}.gd`, `game/ui/{gesture_view,hud,sight_debug_view}.gd`, `content/maps/labs/lab.gd`, `tests/suites/{test_hearing,test_signals,test_suppression_levels}.gd`, `tools/capture_signals.gd`. Las sondas de diagnóstico (`probe_duel.gd`, `probe_bias.gd`, `probe_support.gd`) solo están en el directorio temporal de la sesión, no en el proyecto. Archivos de RTS-006: `game/units/posture.gd`, `game/ai/posture_controller.gd`, `game/combat/fire_control.gd` (`line_clear_at`), `content/maps/labs/lab_posture.{gd,tscn}`, `tests/suites/test_lab_posture.gd`, `tools/capture_posture.gd`.

Archivos clave de RTS-005: `game/ai/cover_volume.gd`, `content/maps/labs/lab_field.{gd,tscn}`, `game/ui/field_tools.gd`, `tests/suites/test_lab_field.gd`, `tools/capture_field.gd`. Para RTS-006: `game/units/soldier.{gd,tscn}`, `game/combat/fire_control.gd`, `game/ai/cover_evaluator.gd`.

Archivos clave:
- `game/ai/bounding_advance.gd` (avance por saltos) y `game/ai/squad_controller.gd` (`plan_bound`)
- `game/combat/fire_control.gd` (atacar y suprimir)
- `game/ai/{cover_line_plan,autonomous_cover,autonomous_fire,cover_evaluator,cover_service,suppression_service,threat_memory,perception_service,peek_controller}.gd`
- `game/units/{soldier,locomotion}.gd`
- `game/core/{command,command_dispatcher,order_outcome}.gd`
- `game/ui/{hud,command_input}.gd`, `game/boot/boot.{gd,tscn}`
- `content/maps/labs/{lab.gd,lab_cover.gd,lab_cover.tscn,lab_bounds.gd,lab_bounds.tscn}` (los `.tscn` de los otros laboratorios también tienen `SquadController` y `BoundingAdvance`)
- `tests/suites/{test_lab_bounds,test_lab_fire_support,test_lab_squad,test_lab_cover,test_lab_cover_both,test_lab_suppression}.gd`
- `tests/support/combat_soak.gd`, `tests/soak_combat.gd`
- `tools/{measure_bounds,capture_bounds,measure_fire_support,capture_fire_support,measure_cover_exchange,capture_cover,capture_squad}.gd`



















## Avance vigente — refugio precario y tierra de las trincheras (JUG-321), D635, 28/12/2026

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

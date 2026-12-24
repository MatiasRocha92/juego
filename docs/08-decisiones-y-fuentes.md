# 08 — Decisiones, supuestos y fuentes

Consultado el 19 de octubre de 2026. Este plan es una propuesta de ingeniería. No es una descripción del código interno de los juegos de referencia ni un rendimiento garantizado del motor.

## Registro inicial

| ID | Decisión | Estado y motivo |
|---|---|---|
| D001 | Godot | Elegido expresamente por el usuario |
| D002 | GDScript tipado | Propuesto: iteración inicial y recursos/escenas legibles por agentes |
| D003 | 3D con cámara táctica ortográfica | Propuesto: interiores, altura, cargas y protección física |
| D004 | Godot 4.7.2 como candidato | Descarga oficial consultada; fijar versión real comprobada en M0 |
| D005 | IA híbrida por reglas/utilidad/estados | Propuesto: autonomía depurable sin IA generativa en runtime |
| D006 | Destrucción modular | Propuesto: cambios tácticos verificables con coste acotado |
| D007 | Transporte anclado durante vuelo | Propuesto: conservar carga física visible evitando navegación sobre vehículo móvil |
| D008 | Campaña abstracta por regiones | Pospuesta por D018; conservar solo como diseño futuro, sin hito activo |
| D009 | Single-player primero | Propuesto: validar simulación antes de asumir coste de red |
| D010 | Escala validada incrementalmente | Propuesto: medir 16/32/64/128 unidades antes de prometer ejércitos mayores |
| D011 | Abatimiento por daño, petición de ayuda y arrastre posterior | Requisito del usuario; especificación en 09 |
| D012 | Ventana crítica de 5 s y cobertura hasta 50 m | Requisito del usuario; límites exactos en 09 |
| D013 | Iniciar RCP antes de 5 s; estabilizar antes de arrastrar al crítico | Interpretación propuesta para resolver conflicto entre plazo y traslado |
| D014 | Salud, acción y condición táctica independientes | Propuesto: permitir herida, supresión y rescate simultáneos sin estados contradictorios |
| D015 | Señalar amenazas y asomarse bajo supresión | Requisito del usuario; propuesta de canales, cadencias y límites en 09 |
| D016 | Tarjetas pequeñas, contratos, evidencia y contexto durable | Metodología propuesta, detallada en 10; plantillas incluidas |
| D017 | Tratamiento estabiliza; intentos, tiempos adicionales y consumibles configurables | Propuesta de balance, no requisito confirmado ni descripción médica |
| D018 | Un mapa grande de escaramuza; campaña pospuesta | Decisión del usuario; reemplaza mini campaña como objetivo inicial |
| D019 | Inspiración en el escenario de la guerra de Ucrania | Decisión del usuario; mapa original, facciones y fidelidad histórica aún abiertas |
| D020 | Meta de 2.048 × 2.048 m mediante recortes crecientes | Propuesta de ingeniería y diseño; tamaño final sujeto a pruebas |
| D021 | Huellas en pasto/barro, cráteres y derrumbes de trincheras | Requisitos del usuario; especificación en 12 |
| D022 | Trincheras de autoría y excavadas por soldados en partida | Ambas opciones confirmadas expresamente por el usuario |
| D023 | Máscaras de huellas, terreno por teselas y trincheras modulares | Propuesta técnica pendiente de laboratorio; no capacidad ya implementada |

Los requisitos de D011, D012 y D015 proceden de la conversación del usuario del 19 de octubre de 2026. Las reglas nuevas son diseño propio de gameplay; no se atribuyen a Defilade ni a Ebbtide. Humo, evacuación y heridas persistentes siguen como propuestas priorizadas en 09.

Cambiar una decisión requiere registrar problema, alternativa elegida, consecuencias y módulos afectados. No es una prohibición de evolucionar el diseño.

## Fuentes técnicas primarias

- [S1 — Descarga oficial de Godot para Windows](https://godotengine.org/download/windows/). La consulta mostró Godot 4.7.2. La instalación real y sus capacidades todavía no fueron comprobadas en este workspace.
- [S2 — Uso de navigation meshes](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationmeshes.html). Separación de navegación/colisión, geometría de horneado y actualización por regiones.
- [S3 — NavigationObstacles](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationobstacles.html). Distinguir influencia en horneado de influencia en evitación.
- [S4 — NavigationServer](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationservers.html). Sincronización de cambios de navegación.
- [S5 — Thread-safe APIs](https://github.com/godotengine/godot-docs/blob/master/tutorials/performance/thread_safe_apis.rst). Restricciones del árbol de escenas y concurrencia. Este enlace sigue `master`; contrastarlo con la documentación de la versión fijada antes de usar una API concreta.
- [S6 — Línea de comandos](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html). Importación, ejecución sin ventana y automatización del proyecto.
- [S7 — Rendimiento de navegación](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_optimizing_performance.html). Consultar al perfilar rutas y agentes.
- [S8 — Decals](https://docs.godotengine.org/en/stable/tutorials/3d/using_decals.html). Consultado para marcas visuales y compatibilidad de renderer; no añade geometría física.
- [S9 — HeightMapShape3D](https://docs.godotengine.org/en/stable/classes/class_heightmapshape3d.html). Consultado para colisión por alturas, huecos y límites geométricos. Verificar versión/backend real antes de adoptar la implementación.

Las URLs `stable` cambian con nuevas versiones. En M0 registrar la versión de documentación utilizada y reemplazar enlaces por equivalentes versionados cuando estén disponibles. Comprobar métodos y firmas contra el binario real.

## Referencias de producto

- [Defilade en Steam](https://store.steampowered.com/app/5246700/Defilade/): autonomía de soldados, bases y sistemas anunciados.
- [Presentación de Defilade](https://www.youtube.com/watch?v=utx3ikZpeR0).
- [Mapa de operaciones de Ebbtide](https://www.youtube.com/watch?v=GraMqIgP5iU).
- [Diario de Ebbtide: transportes y apoyo naval](https://gall.dcinside.com/mgallery/board/view?id=game_dev&no=230234).

No se depende de confirmar el motor de Defilade para este proyecto. Godot se usa por elección del usuario. No se afirma que Ebbtide ya tenga un mapa mundial funcional: lo verificado en la investigación previa fue su mapa de operaciones de Los Ángeles.

## Entorno comprobado en esta preparación

El workspace contiene carpetas `work/` y `outputs/`. No se encontró un comando Godot en PATH mediante la consulta realizada; eso no demuestra que el motor no esté instalado en otro lugar. No se creó un proyecto ejecutable, no se instalaron herramientas y no se ejecutaron escenas ni benchmarks. La validación de este paquete comprueba documentos y enlaces internos, no funcionalidad del juego.

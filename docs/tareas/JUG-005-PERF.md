# JUG-005-PERF — Cerrar la medición de frenada

Estado: verificada (26/10/2026).
Hito: F1-1b, aceptación pendiente de JUG-005.
Dependencias: JUG-002 y JUG-005 implementadas.
Requisito: presupuesto por tarjeta de JUG-002, metodología §10 y continuación autorizada por el usuario.

## Resultado y contexto

El medidor crea exactamente la carga pedida o falla explícitamente. Tres parejas de mediciones alternadas comparan el código vigente con un control de parada inmediata, mismo entorno y semilla, sin sustituir archivos del proyecto activo. Los 15,87 ms históricos y los 17,46 posteriores no constituyen una comparación aislada.

## Alcance y contratos

Solo preparación y diagnóstico del benchmark. Lab sigue validando navegación al crear unidades. El medidor busca puestos adicionales de la misma rejilla si alguno falla, con límite de intentos; registra pedidos, creados y rechazos. No modifica salud ni lógica del juego. Copias de medición bajo logs, excluidas de la importación con `.gdignore`; recursos pesados compartidos en lectura, código independiente. El control sustituye únicamente la frenada solicitada por parada inmediata; no se presenta como una reconstrucción exacta de JUG-004, que no está disponible en Git.

## Incertidumbre y aceptación

- PERF-01: carga 100 produce exactamente 100 unidades antes de calentar; mismo número por bando. Cargas inválidas o incompletas devuelven error, no un informe aparentemente válido.
- PERF-02: tres parejas A/B con `--units 100 --seconds 30 --seed 20261026`, procesos secuenciales. Variación relativa de medianas ≤10 %, incremento ≤2 ms sobre base contemporánea; informar también el presupuesto histórico acumulado de F1–F3 (+2 ms sobre 16,1).
- PERF-03: comprobar errores de motor, importación/arranque tras preparar snapshots y preservar el código activo.

No añadir optimizaciones ni relajar umbrales sin causa medida. El objetivo final de 60 FPS con gráficos sigue siendo una optimización futura, según JUG-002; no es un requisito nuevo para cerrar F1-1b.

## Evidencia

Godot 4.7.2, headless, Jolt, paso fijo 60; comando y semilla de PERF-02. Preparación reproducible con `tools/prepare_stop_benchmark.ps1`; snapshots en `logs/jug005/perf_ab_runtime`, manifiestos SHA256 y control con una sola sustitución: `_finish(outcome, brake)` por `_finish(outcome, false)`. No importar los snapshots, los recursos/cache de importación son junctions; sus scripts sí son copias independientes.

| Pareja | Parada inmediata ms/paso | Frenada ms/paso |
|---|---:|---:|
| 1 (inmediata primero) | 17,73 | 16,57 |
| 2 (frenada primero) | 17,10 | 17,55 |
| 3 (inmediata primero) | 17,55 | 17,41 |
| Mediana de corridas | 17,55 | 17,41 |

Seis salidas 0 y stderr vacío; todas crearon exactamente 100 unidades (dos puestos rechazados y sustituidos). Variación de medianas −0,8 %, sin evidencia de regresión por frenada; la variación entre corridas impide afirmar una mejora. Coste acumulado respecto a 16,1 históricos: +1,31 ms, dentro de +2 ms, aun con dos unidades efectivas adicionales. El control no reproduce exactamente JUG-004. Los 16,67 ms impresos por la herramienta son un objetivo general pendiente, no el criterio por tarjeta de JUG-002.

Los controles de argumentos inválidos y la importación/arranque se registran en `logs/jug005/perf_*.log`. El intento `perf_ab` quedó incompleto por permisos para junctions; no se usa como evidencia A/B. El activo no fue sustituido durante las mediciones.

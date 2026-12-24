# 07 — Calidad, pruebas y rendimiento

## Qué significa terminado

Un sistema está terminado para un hito si satisface sus criterios de aceptación, se puede observar en una escena reproducible, contempla cancelación/fallo, no introduce errores de ejecución y tiene su estado documentado. Compilar o mostrar un video por sí solo no valida el comportamiento.

Aplicar el ciclo y formato de evidencia de [10](10-metodologia-de-trabajo.md). Una prueba sin ejecutar permanece pendiente. El laboratorio, configuración y resultado observado deben quedar registrados en la tarjeta.

## Estrategia de pruebas

Pruebas puras: puntuación de cobertura, capacidad/masa, reservas, transferencias de inventario, transición de estado válida y aplicación única de resultados.

Integración: combate y oclusión, navegación tras destrucción, arrastre, carga/descarga, construcción y guardado/carga. Cada escenario define semilla, condiciones, comandos, timeout y resultado lógico esperado. Usar tolerancias espaciales/temporales; no comparar transformaciones de física exactamente entre plataformas.

Visual/manual: cámara y selección, legibilidad, puertas/rampas, asomo, paso de vehículo, techos y feedback de fallo. El agente debe indicar qué escenas realmente abrió y qué partes solo revisó por código.

Ejemplos de comandos previstos, sujetos al ejecutable verificado en M0:

```text
godot --version
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/run_tests.gd
godot --path . res://tests/fixtures/labs/lab_movement.tscn
```

El runner debe existir, emitir resultados y devolver código no cero ante fallo. Estos comandos son instrucciones futuras: no se han ejecutado sobre un juego en este paquete. Headless no sustituye una prueba gráfica [S6].

## Matriz de regresión esencial

| Caso | Invariante |
|---|---|
| Orden repetida de embarque | Una entidad, una reserva y una ubicación |
| Cancelar durante rampa | Entidad recuperable y capacidad liberada |
| Muerte de constructor | Trabajo pausado/reasignable, inventario consistente |
| Destrucción de pared reservada | Reserva inválida y nueva decisión |
| Salida de transporte bloqueada | Ocupante sigue dentro, sin spawn dentro de collider |
| Guardado con personal y vehículo cargados | IDs, manifiestos y existencias conservados |
| Reconstrucción de navmesh atrasada | No sobrescribe una revisión más reciente |
| Resultado de campaña repetido | Delta aplicado exactamente una vez |
| Pausa táctica | Cooldowns, sangrado y reservas usan el mismo reloj detenido |
| Reinicio de batalla | Sin referencias a entidades de la batalla anterior |

La matriz especializada MED-01 a MED-15 y SIG-01 a SIG-04 está en [09 — Heridas, rescate y señales](09-heridas-rescate-y-senales.md). Es la fuente de verdad de esos casos; no duplicarla con resultados divergentes. M4 valida lógica y pausa, M5 destrucción real durante rescate y M8 restauración completa.

Añadir SK-01–03 y MAP-01–06 de [11](11-escaramuza-y-mapa-grande.md), TER-01–10 y DIG-01–05 de [12](12-terreno-huellas-crateres-y-trincheras.md). Son criterios futuros, no pruebas ejecutadas. Los casos de resultado de campaña quedan archivados hasta activar ese alcance; validar ahora puntuación/refuerzos y reinicio limpio de escaramuza.

Para ventanas de RCP probar ticks inmediatamente anterior, exacto y posterior al límite. Para cobertura probar 49,9 / 50 / 50,1 m y un candidato cercano inaccesible. Probar simultaneidad de reclamaciones, consumo único, daño y finalización en el mismo tick. Para arrastre observar ambas colisiones y el punto de agarre, además del resultado lógico.

## Presupuesto de rendimiento

Objetivo inicial propuesto: 60 FPS a 1080p, sin garantía antes de elegir máquina y medir. Referencia: documentar CPU, GPU, RAM, versión, renderer, build y resolución. Medir una build exportada además del editor. En M0 registrar baseline vacío; en cada hito conservar un escenario comparable.

Distribución inicial orientativa del frame de CPU: IA 3 ms, navegación 2 ms, física/combate 3 ms y resto con margen. Estos valores no son requisitos probados ni describen las capacidades de Godot. Medir CPU y GPU por separado; promedio de FPS no revela picos.

Escenarios de escala: 16, 32, 64 y 128 soldados, luego incrementar según resultados. Registrar tiempo de frame p50/p95/p99, ticks de IA, consultas físicas, rutas por segundo, trabajos de navegación, cuerpos activos y memoria durante cinco minutos. Para destrucción medir latencia de actualización y peor frame del evento, no solo combate estable.

Variar superficie separadamente: recortes de 256/512/1.024/2.048 m. Medir memoria de máscaras y deltas de terreno, colas de modificación, navegación entre sectores, carga y guardados con muchas huellas, cráteres y excavaciones. Completar pruebas de partida de duración representativa además del perfil corto. Una escena vacía no demuestra rendimiento de mapa grande jugable.

Controles de coste:

- Consultas de vecinos mediante índice espacial.
- Percepción y utilidad escalonadas; rutas recalculadas por necesidad.
- Colisiones simples; restos visuales separados de obstáculos tácticos.
- Cupo de efectos y restos físicos, con devolución limpia de objetos reutilizados.
- Menor frecuencia de decisiones en unidades lejanas, conservando información relevante.
- Cachés de cobertura con revisión e invalidación explícita.

No reemplazar IA individual por flow fields solo por asociación con hordas. Para escuadrones pequeños con interiores y alturas, evaluar primero navegación y coordinación existentes. Flow fields puede estudiarse para movimientos masivos en espacios adecuados.

## Instrumentación necesaria

Overlay con entidad/escuadrón seleccionado, orden, estado, amenaza, confianza, cobertura y score, reserva, ruta, revisión de sector, salud, supresión, munición, ubicación lógica y manifiesto. Mostrar contador de unidades atascadas y longitud de colas. Exportar perfil de escenario a JSON para comparar entregas.

Para rescate: episodio, consciencia, plazos de sangrado/RCP, fase e intento consumido, ID de rescatista, reserva, candidatos dentro del radio, descartes con motivo, ETA y controlador que mueve la víctima. Para señales: sector comunicado, confianza, origen y receptores válidos. Desactivar overlays/logs detallados al medir costes representativos y registrar esa configuración.

## Riesgos y respuesta

| Riesgo | Señal temprana | Acción |
|---|---|---|
| IA parece viva pero no resuelve órdenes | Loops, tiempos muertos y cambios continuos | Debug de decisiones, timeouts e histéresis |
| Destrucción rompe rutas | Agentes contra paredes o brechas ignoradas | Revisiones, sectores y pruebas de transición |
| Embarque consume semanas | Carreras por slots y geometría móvil | Rampa local preparada y un solo transporte inicial |
| Mundo demasiado grande | Carga lenta y coste sin batallas | Operaciones separadas y campaña abstracta |
| IA genera código incoherente | Sistemas duplicados y escenas que solo abren en un equipo | Contratos, entregas pequeñas y comandos reproducibles |
| Rendimiento insuficiente | p95 aumenta por raycasts o agentes | Perfilar sistema culpable antes de cambiar lenguaje/motor |

## Arte y reproducibilidad

Registrar autor, URL, licencia, versión y modificaciones de cada asset. Los modelos deben incluir colisiones simples, escala, accesos y slots necesarios. Conservar generadores y seeds de assets procedurales. La IA no debe descargar paquetes ejecutables desconocidos ni incorporar dependencias por conveniencia sin documentar su función.

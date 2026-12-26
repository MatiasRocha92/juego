# 06 — Roadmap con puertas de aceptación

No se asignan fechas antes de medir velocidad de trabajo y disponibilidad. Cada hito puede requerir varias sesiones de IA. Una sesión debe abordar una tarea concreta y dejar el proyecto ejecutable. Las dependencias siguientes son de aceptación: se permiten experimentos aislados antes, pero no declarar integrada una función sin sus prerrequisitos.

Aplicar [10 — Metodología](10-metodologia-de-trabajo.md). Cada tarjeta usa criterios observables y evidencia; completar documentación no aprueba un hito de software.

Alcance v0.3: una escaramuza en un mapa grande inspirado en Ucrania. [11](11-escaramuza-y-mapa-grande.md) sustituye la mini campaña. [12](12-terreno-huellas-crateres-y-trincheras.md) añade terreno persistente y trincheras dañables. Los laboratorios siguen siendo necesarios antes de ampliar el mapa.

## M0 — Entorno reproducible

Dependencia: ninguna.

- Verificar el ejecutable de Godot; usar 4.7.2 como candidato y registrar versión real, renderer, backend físico y comandos.
- Crear proyecto, Git, estructura mínima, escena de arranque, registro de errores y runner de pruebas pequeño sin dependencias externas.
- Crear `docs/ESTADO.md`, `docs/DECISIONES.md` y `docs/PRUEBAS-MANUALES.md`.
- Abrir tarjeta RTS-001 con la plantilla; registrar contratos reales y punto de reanudación cuando exista contenido útil.
- Documentar instalación faltante si no existe motor; no presentar código sin ejecutar como validado.

Aceptación: importar proyecto, abrir escena y ejecutar smoke test con salida correcta. Guardar evidencia de versión y resultados.

## M1 — Mando y movimiento RTS

Dependencia: M0.

Una arena de 64 × 64 m, ocho cápsulas aliadas, obstáculos y cámara. Selección individual/múltiple, movimiento contextual, detener, formación simple, feedback de orden inválida y navegación básica. IDs y comandos desde este hito; evitar construir servicios todavía vacíos para todos los sistemas futuros.

Aceptación: ocho unidades rodean un obstáculo, conservan IDs y selección, llegan sin superponerse permanentemente. Una orden inalcanzable falla de forma visible. Reiniciar escena no deja servicios/entidades duplicados.

## M2 — Combate verificable

Dependencia: M1.

Dos bandos, arma hitscan, munición, recarga, salud, muerte, percepción limitada y memoria inicial. HUD de estado y líneas de visión en debug.

Aceptación: pared bloquea disparos; cadencia y cargadores son coherentes; no se apunta a posición oculta actual; daño no se aplica dos veces; diez minutos de combate sin errores de ejecución.

## M3 — IA de cobertura y escuadrón

Dependencia: M2.

Primero candidatos de autor, después generador de módulos compatibles. Reservas, asomo, supresión, histéresis y asignación de posiciones del escuadrón. Escena comparable con y sin cobertura.

M3 avanzado: señales visuales de dirección con receptores válidos, turnos de asomo y diferencia entre supresión moderada/extrema. Aplicar SIG-01 a SIG-04 de [09](09-heridas-rescate-y-senales.md); SIG-04 termina de validarse con M4.

Aceptación: pruebas de reserva, flanqueo, memoria y estabilidad del documento 03. Un cambio de posición del enemigo altera la elección de cobertura por razones visibles. No basta una animación convincente.

## Orden vigente (D168)

Desde el 26/10/2026 el trabajo sigue las fases F0–F8 de [PLANIFICACION-NUEVA](../PLANIFICACION-NUEVA.md):

1. F0: medición de rendimiento.
2. F1: inercia y manejo del arma.
3. F2: animación en capas.
4. F3: física del cuerpo (M4-H, M4-K).
5. F4: casa estática.
6. F5: CQB básico y granada (M4-I).
7. F6: IA de utilidad y mando (M4-F).
8. F7: CQB de fuerzas especiales.
9. F8: destrucción volumétrica.

M4-J, M4-L y M4-M se intercalan. Los hitos de abajo siguen siendo las puertas de aceptación; M5 se parte en casa estática (F4) y destrucción (F8).

## M4 — Rescate y autonomía enemiga

Dependencia: M3.

Implementar [09 — Heridas, rescate y señales](09-heridas-rescate-y-senales.md) por tarjetas secuenciales. No entregar todo M4 en una sola modificación.

| Tarjeta | Entrega | Dependencia y aceptación |
|---|---|---|
| M4-A | Salud separada de acciones; clasificación de daño y sangrado | M2–M3; MED-01, transición terminal y reloj de pausa |
| M4-B | RCP, ventana de inicio de 5 s y cancelación | M4-A; MED-02 a MED-05 |
| M4-C | Reserva de víctima/ayudante, búsqueda de cobertura hasta 50 m y tratamiento | M4-B; MED-06 a MED-09, MED-13 a MED-15 |
| M4-D | Agarre posterior, arrastre físico y liberación segura | M4-C; MED-10; destrucción simulada del candidato para MED-11 |
| M4-E | Gestos de ayuda, apoyo del compañero, HUD y laboratorio combinado | M4-D; SIG-04 y variantes de posición/amenaza |
| M4-F | Mando enemigo: defensa, reserva y contraataque | M4-E; información limitada y recursos válidos |
| M4-G | Explosión con onda y metralla (D128, [13](13-mecanicas-de-referencia-defilade.md)) | M4-A; los fragmentos usan la línea de tiro; cobertura y trinchera tapan |
| M4-H | Derribo, conmoción, ragdoll que se desploma, soltar y recoger el arma | M4-G; la conmoción es un eje propio; el cuerpo físico no da movimiento |
| M4-I | Granada de mano: lanzar, esquivar, devolver | M4-G, M4-H |
| M4-J | Herido: torniquete propio, cojera, arrastrarse a cubierto, más débil tras cada caída, médicos más rápidos, fuego de cobertura al rescatar | M4-C a M4-E; actualiza 09 |
| M4-K | Saltar muros bajos y ventanas | M3; invalida rutas si cambia la geometría |
| M4-L | Cuerpo a cuerpo a corta distancia | M2 |
| M4-M | Nombre, rango y papel de cada soldado; avisos de baja y ascensos | M4-A |
| M4-N | Saltos por binomios: parejas que no se separan, saltos alternos o sucesivos, apoyo mutuo, líder protegido, 10 m entre parejas (D129, [14](14-tacticas-de-infanteria.md)) | RTS-004, D123–D127 |

Orden de ejecución (D128, D129): M4-G, después M4-N (tácticas del doc 14), después M4-H a M4-M, todo antes de M4-F, que se hace la última para que el mando enemigo use granadas, obstáculos y rendición. M4-F incluye la rendición.

La dependencia de M4-C respecto de M4-B evita integrar rescate sin prioridad crítica definida. Durante el desarrollo pueden probarse piezas aisladas.

Aceptación de M4: una víctima tiene como máximo un rescatista principal; rescates imposibles fallan sin atasco; no hay curación por animación ni información enemiga omnisciente. MED-11 se repite con destrucción real en M5. MED-12 exige pausa en M4 y guardado/carga completo en M8. No marcar esos subcasos diferidos como aprobados en M4.

## M5 — Casa jugable y destrucción

Dependencia: M3; M4 debe aprobarse antes de la integración final.

Casa de dos habitaciones, techo ocultable, puertas/ventanas, módulos rompibles, invalidación de cobertura y actualización local de navegación. Agregar blindado cinemático y pared frágil para la prueba de impacto.

Aceptación: entrar por puerta y salir por brecha; pared intacta protege y destruida no; ocupantes siguen visibles/seleccionables cuando corresponde; vehículo grande rechaza pasos estrechos; no queda ruta aceptada contra una revisión inválida.

Repetir MED-11 con una pared destruida realmente durante el arrastre/tratamiento. Validar que la pareja no atraviesa puertas demasiado estrechas.

D166: la destrucción de M5 es volumétrica por vóxeles (estructuras), con integridad por conectividad, y se hace en F8. La casa, las puertas y las ventanas se adelantan a F4 sin destrucción.

Ampliación D128: destrucción de tejados, paredes y árboles, y reparación ([13](13-mecanicas-de-referencia-defilade.md)).

Extensión obligatoria M5-T: T1 huellas de ruedas/orugas, T2 cráter físico local, T3 superposición y límites de teselas, T4 trinchera modular con derrumbes parciales. Implementar por tarjetas según 12. TER-01/02/04–08 validan lógica y geometría en laboratorio; TER-03/09 se completan con guardado en M8 y TER-10 con escala. No declarar M5 completo sin esas piezas de terreno, aunque la casa ya funcione.

## M6 — Transporte terrestre y helicóptero

Dependencias: M1, M5 para integración con mapa destructible.

Tareas en orden:

1. Personal embarca/desembarca en transporte terrestre inmóvil.
2. Helicóptero vacío completa vuelo y aterrizaje.
3. Personal viaja con IDs/inventarios conservados.
4. Vehículo ligero entra por rampa, queda anclado y sale.
5. Personal y vehículo viajan juntos en configuración compatible.
6. Cancelación, salida bloqueada, pérdida del transporte y guardado.

M6-D (D128): drones FPV kamikaze. Se oyen, los soldados intentan derribarlos o apartarse, y la red de camuflaje frena el impacto. Tanques que rompen muros, con rebote en el blindaje y oruga rota que inmoviliza.

Aceptación: ciclo completo observable y manifiesto consistente. Diez ciclos consecutivos no duplican entidades, reservas ni masa. Este hito merece un laboratorio propio antes de incorporarlo a la misión.

## M7 — Bases y suministros

Dependencias: M2 y M5; M6 para la operación combinada.

FOB construible, recursos reservados, constructor, depósito y camión. Transferencias explícitas, reabastecimiento y captura.

M7-T obligatorio: previsualización por tramos, excavación por soldados, estados parciales, pausa/cancelación y daño durante obra según 12. Validar DIG-01 a DIG-04; completar restauración de DIG-05 en M8. Depende de M5-T4 y del sistema básico de construcción.

Ampliación D128:
- Defensas: red de camuflaje (oculta y protege de drones), alambre de espino que frena, erizos antitanque, minas, nido de ametralladora usable desde la trinchera, muro de hormigón y torre de vigilancia.
- FOB que sube el límite de unidades, con carretera de suministro propia; una emboscada que la corta deja sin suministro a las FOB de detrás; perder la última FOB acaba la partida.
- Tienda médica que recupera heridos, nunca muertos.

Aceptación: sin suministros no hay construcción; cancelación sigue política de devolución; camión destruido no entrega; una FOB bloqueada informa el problema; inventario total se conserva salvo consumos/pérdidas registrados.

## M8 — Escaramuza integrada

Dependencias: M4, M5, M6, M7.

Recorte aproximado de 256 × 256 m del único mapa de producto. Fuerza inicial acotada del README. Integrar primero fuerzas fijas, luego tres objetivos, puntuación y refuerzos limitados según 11. Victoria/retirada, guardado/carga y una sesión completa. Selección, cámara, órdenes y HUD deben ser comprensibles sin debug. Integrar huellas, cráteres y trinchera dañable de 12.

Aceptación: completar la misión desde despliegue a resultado y restaurar un guardado intermedio con la misma situación lógica. Probar una segunda aproximación táctica; registrar atascos y coste de cada sistema. Cerrar presupuesto de rendimiento en máquina documentada.

Completar MED-12 con guardado durante RCP y arrastre; comprobar plazos, intentos, material y vínculos. La evacuación a tienda médica/helicóptero es una tarjeta adicional propuesta para M7–M8, con espacio de carga y política de transferencia definidos antes de implementarla.

M8-S (D128, después de M8): modo supervivencia, defender un pueblo contra oleadas, con pantalla de despliegue. M8 añade además apoyo aéreo, recoger armas de otros caídos y prisioneros que dan información.

## Clima (D536) — pendiente, sin fecha

Pedido del usuario (26/12/2026): agregar clima más adelante. Hasta entonces el barro queda siempre mojado (D535).

Ya preparado en el código: `wet_amount` del suelo (0 seco, 1 mojado), secado del barro en vehículos (`VehicleMud`), `TrenchService.set_water` y charcos de cráter (`CraterPuddles`).

Propuesta de contenido, a confirmar con el usuario al empezar: lluvia que moja el suelo, llena charcos y trincheras y lava los vehículos; sol y viento que secan; efecto sobre visión, sonido y tracción. Sin nieve (D128).

## M9 — Ampliación del mismo mapa

Dependencia: M8.

Ampliar por recortes de 512, 1.024 y 2.048 m, sujeto a medición. Incorporar minimapa, niebla de guerra coherente, rutas entre sectores y distribución de objetivos. Conservar los sistemas activos fuera de cámara. Empezar con terreno y geometría simples residentes; justificar streaming por perfiles antes de introducirlo.

Aceptación: SK-01–03 y MAP-01–05 de 11, continuidad de daño/RCP fuera de cámara, huellas y deformación conservadas al recorrer/guardar/cargar el mapa. Medir superficie y población por separado. No aceptar 2 km de terreno vacío como escaramuza terminada. El tamaño definitivo se revisa según resultados; campaña y regiones no son parte de este hito.

## M10 — Escala y contenido

Dependencias: M9 y perfiles medidos.

Aumentar a escenarios de 32, 64 y 128 soldados totales; añadir más edificios, transporte y fuerzas enemigas. Son escalones de evaluación, no metas garantizadas. Optimizar índices, cachés, frecuencia de IA y render antes de reescribir módulos completos. Considerar una extensión nativa solo para un cuello de botella demostrado.

Después de M10 (D128): multijugador, hito propio. Hasta entonces, la simulación se mantiene determinista: reloj de simulación, órdenes explícitas, IDs persistentes.

Validar MAP-06 y TER-10 con fuerzas repartidas y concentradas. Pulir el mismo mapa, comportamiento enemigo, lectura de huellas/daño y rendimiento de partidas completas. La campaña queda en backlog sin hito activo. La persistencia de heridas entre partidas es una idea futura, no dependencia de esta versión.

## Primera tarjeta de trabajo

ID: `RTS-001`. Alcance: M0 y primer incremento de M1. Entrega: proyecto Godot abrible, cámara, arena, ocho unidades seleccionables y orden de movimiento con navegación. Excluye combate, helicóptero, campaña y arte final.

Registrar: archivos modificados, escena a ejecutar, instrucciones, pruebas ejecutadas, limitaciones y siguiente tarjeta. Si M0 no puede ejecutarse por entorno, dejar ese impedimento explícito y no marcarlo aprobado.

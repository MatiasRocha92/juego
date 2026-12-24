# Plan de construcción — RTS táctico en Godot

Versión del plan: 0.3 · 19 de octubre de 2026.

Estado: propuesta técnica lista para revisión e implementación incremental. No hay un juego implementado ni benchmarks ejecutados en este paquete.

## Qué queremos construir

Un RTS de guerra moderna con un único mapa grande en modo escaramuza, inspirado en el escenario de la guerra de Ucrania. Infantería autónoma, rescate, vehículos, transporte aéreo, edificios accesibles y destruibles, bases y abastecimiento físico forman el núcleo. La campaña mundial y la narrativa de una guerra mundial quedan pospuestas.

Godot, la escaramuza en un mapa grande y la inspiración en Ucrania son decisiones del usuario, junto con las conductas identificadas como requisitos en 09. Dimensiones, reglas de victoria y detalles restantes se presentan como propuestas revisables. Las referencias a Defilade y Ebbtide describen sensaciones buscadas; este diseño no presupone conocer sus algoritmos internos ni reproduce sus assets.

## Lectura recomendada

1. [Visión y alcance](docs/01-vision-y-alcance.md): qué incluye cada versión.
2. [Arquitectura](docs/02-arquitectura.md): módulos, datos, comandos y persistencia.
3. [IA táctica](docs/03-ia-tactica.md): percepción, coberturas, escuadrones y mando enemigo.
4. [Mapas, interiores y destrucción](docs/04-mapas-y-destruccion.md).
5. [Transportes, bases y campaña](docs/05-transporte-logistica-campana.md).
6. [Entregas y tareas](docs/06-roadmap.md): orden, dependencias y pruebas de aceptación.
7. [Calidad y rendimiento](docs/07-calidad-y-rendimiento.md).
8. [Instrucciones para el agente](AGENTS.template.md) y [primer encargo](INICIO-AGENTE.md).
9. [Decisiones y fuentes](docs/08-decisiones-y-fuentes.md).
10. [Heridas, rescate y señales](docs/09-heridas-rescate-y-senales.md): estados, RCP, radio de 50 m, arrastre y pruebas de límites.
11. [Metodología de trabajo](docs/10-metodologia-de-trabajo.md): contexto, tarjetas, contratos, evidencia y continuidad entre sesiones.
12. [Plantilla de estado](ESTADO.template.md) y [plantilla de tarea](TAREA.template.md).
13. [Escaramuza y mapa grande](docs/11-escaramuza-y-mapa-grande.md): alcance vigente, terreno, objetivos, sectores y pruebas.
14. [Huellas, cráteres y trincheras](docs/12-terreno-huellas-crateres-y-trincheras.md): terreno persistente, derrumbes y consecuencias tácticas.

## Cómo usarlo con una IA de programación

Crear un repositorio nuevo para el juego. Copiar los documentos numerados a `docs/`, copiar `AGENTS.template.md` a `AGENTS.md` en la raíz de ese repositorio y entregar `INICIO-AGENTE.md` como primer mensaje. No copiar el template encima de instrucciones existentes sin integrarlas.

Usar `ESTADO.template.md` como base de `docs/ESTADO.md` y `TAREA.template.md` para la tarjeta activa en `docs/tareas/`. La metodología del documento 10 explica qué leer para cada módulo y cómo dejar evidencia y contexto durable. Las plantillas no son informes de implementación.

El primer encargo construye únicamente M0 y M1. Cada entrega debe dejar una escena ejecutable, instrucciones de prueba y un estado actualizado. No pedir «implementá todo este documento» en una sola ejecución.

El código se crea en el repositorio del juego; este paquete contiene su especificación. No instalar motores, comprar assets ni publicar servicios como consecuencia implícita de leerlo.

## Decisiones de partida

| Área | Propuesta |
|---|---|
| Plataforma inicial | Windows, teclado y mouse, un jugador |
| Motor y lenguaje | Godot 4 estable, GDScript tipado |
| Versión candidata | 4.7.2 según la descarga oficial consultada; verificar binario y fijar versión exacta en M0 |
| Mundo | 3D real, cámara táctica ortográfica con rotación y zoom |
| Arte inicial | Primitivas y materiales simples; assets originales o con licencia registrada después |
| Simulación | Física a 60 Hz; decisiones de IA escalonadas a menor frecuencia |
| Mapa de producto | Uno; meta propuesta de 2.048 × 2.048 m, aproximadamente 4,2 km² |
| Recorte de integración | 256 × 256 m del mismo mapa, ampliado por etapas |
| Primera fuerza completa | 2 escuadrones aliados de 4 soldados, 8 enemigos, 1 blindado, 1 vehículo ligero y 1 helicóptero |
| Modo inicial | Escaramuza contra IA; control de objetivos como regla propuesta |
| Campaña | Pospuesta, fuera de los hitos de la primera versión |
| Multijugador | Fuera del primer prototipo; su incorporación exige una fase específica |

Las cantidades son presupuestos de diseño, no límites del motor ni rendimiento demostrado. La escala aumenta después de medir.

## Qué debería permitir la primera operación completa

Desplegar una fuerza, reconocer un pueblo, desembarcar tropas y un vehículo ligero, establecer una FOB, mantener suministros, rescatar heridos, usar una casa como posición, abrir una brecha con un blindado y disputar objetivos hasta resolver la escaramuza. Bajas, munición, destrucción, puntuación y carga de transportes se guardan y restauran dentro de la misma partida.

La visión mundial se conserva como posibilidad futura. No construir selección de regiones, campaña ni roster persistente entre partidas durante los hitos actuales. El documento 11 manda sobre cualquier referencia histórica al alcance anterior.

## Cambios de la versión 0.3

Un mapa de escaramuza sustituye a la mini campaña como entrega de producto. Se propone un entorno original inspirado en Ucrania y crecimiento del mismo mapa por recortes hasta unos 2 × 2 km. M9 pasa a expansión del mapa; M10 a escala y pulido. El guardado de partida sigue siendo obligatorio. Las dimensiones y rendimiento todavía no se comprobaron en un proyecto ejecutable.

Se incorporan marcas persistentes de ruedas/orugas sobre pasto y barro, cráteres con geometría y colisión, y trincheras con derrumbes parciales. El documento 12 divide su implementación y especifica su relación con rescate, cobertura y navegación. El usuario confirmó ambas formas de crear trincheras: prepararlas en el mapa y excavarlas con soldados durante la partida.

## Cambios de la versión 0.2

Se especifican abatimiento por gravedad, petición de ayuda, RCP con ventana de inicio de cinco segundos, rescate a cobertura dentro de 50 m, arrastre por el chaleco, señales de amenaza y asomos bajo supresión. Se separan salud, acciones y presentación; se incorporan pruebas de carreras, interrupciones y guardado. M4 se divide en entregas comprobables. La metodología y las plantillas permiten que otro agente retome el proyecto sin depender del historial del chat.

Los cinco segundos y 50 m son requisitos del usuario. La prioridad de RCP in situ, los tiempos adicionales y las políticas de interrupción son interpretaciones propuestas y están identificadas en el documento 09. No se ejecutaron pruebas de juego al actualizar esta documentación.

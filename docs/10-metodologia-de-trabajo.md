# 10 — Método de trabajo para agentes de programación

## Objetivo y vocabulario

Este método gobierna cómo construir el juego por incrementos verificables. Distinguir siempre agente de programación (quien modifica el proyecto) de IA de soldados (sistema del juego).

Contexto suficiente significa: objetivo vigente, reglas autorizadas, contratos existentes, siguiente tarea pequeña y evidencia del estado real. No cargar todos los documentos en cada tarea ni implementar toda la visión de una vez.

## Autoridad y mapa de contexto

Orden: instrucciones vigentes del usuario y entorno → instrucciones aplicables del repositorio → requisitos confirmados del diseño → decisiones aceptadas → propuestas de implementación. El código muestra lo que existe; no redefine silenciosamente un requisito.

| Tarea | Lectura específica mínima, además de AGENTS y ESTADO |
|---|---|
| Mando, entidades, persistencia | 02, tarjeta activa, contratos reales |
| Percepción/cobertura/supresión | 03, secciones de señales de 09, 07 |
| Heridas/RCP/arrastre | 09 completo, 02, 03, pruebas MED existentes |
| Mundo/destrucción | 04, contratos de navegación/cobertura, MED-11 |
| Mapa grande y escaramuza | 11, 04, 07; campaña pospuesta |
| Huellas/cráteres/trincheras/excavación | 12, 04, 05, contratos de daño y MED-11 |
| Transportes/logística | 05, invariantes de 02, salud/persistencia de 09 |
| Campaña | 01, 05, formato de resultados y guardados |
| Cualquier hito | 06 y criterios pertinentes de 07 |

Documento 09 manda sobre detalles médicos y señales. 03 manda sobre percepción y cobertura general. 02 manda sobre identidad, comandos y ubicación. Si existe una contradicción de producto no resuelta, registrarla y pedir solo la decisión necesaria; avanzar en trabajo independiente. Las decisiones rutinarias reversibles se resuelven y documentan.

Documento 11 manda sobre el alcance vigente de escaramuza frente a referencias anteriores de campaña. Documento 12 manda sobre terreno, persistencia de marcas y trincheras. Leer solo los módulos necesarios para la tarjeta; no crear infraestructura futura por encontrar su diseño archivado.

## Ciclo obligatorio por tarjeta

1. **Inspeccionar.** Leer estado, tarjeta y archivos relevantes; comprobar cambios locales, versión real y último resultado de pruebas. No asumir continuidad de memoria entre sesiones.
2. **Definir.** Anotar resultado observable, dependencias, archivos previstos, contratos tocados, límites y criterios de aceptación. Identificar qué es requisito y qué es supuesto.
3. **Probar la incertidumbre principal.** Si la tarjeta depende de una capacidad no comprobada del motor, crear el experimento mínimo en un laboratorio. Registrar resultado antes de construir el sistema encima.
4. **Implementar un recorrido completo.** Orden/evento → validación → estado → acción física → feedback → cancelación. Mantener el proyecto abrible.
5. **Verificar.** Ejecutar pruebas relevantes, importar/arrancar y observar cambios visibles. Para reglas temporales y transacciones añadir regresiones con límites y fallos. No escribir tests que solo repitan la implementación.
6. **Revisar el diff.** Buscar cambios ajenos, API inventada, rutas rotas, recursos compartidos mutados, lógica duplicada y supuestos no declarados.
7. **Entregar continuidad.** Actualizar estado y tarjeta con evidencia, limitaciones y siguiente paso exacto. Una tarea bloqueada conserva trabajo útil y no se declara terminada.

No usar cantidad de scripts, capturas bonitas ni ausencia de errores de sintaxis como medida de funcionalidad.

## Tamaño de tarea y estados

Una tarjeta debe probar una conducta concreta. Dividir si mezcla sistemas independientes o necesita varios criterios que no pueden verificarse juntos. M4 se divide en clasificación de daño, plazos de RCP, asignación de rescate, arrastre, presentación e integración.

Estados: pendiente → lista → en curso → implementada sin verificar → verificada; bloqueada conserva explicación y punto de reanudación. “Lista” exige dependencias disponibles; “verificada” exige evidencia de todos los criterios, no solo intención.

Puede adelantarse un experimento aislado, pero no marcar integrado un sistema con prerrequisitos pendientes. No comenzar otra ampliación para evitar corregir un fallo de aceptación.

## Contratos antes de acoplamientos

Antes de conectar dos módulos escribir dueño del estado, entradas, salidas, unidades, reloj, fallos y responsabilidad de cancelación. En cada módulo una sola autoridad aplica su cambio.

Ejemplo: HealthComponent decide Stabilized; RescueCoordinator asigna asistencia; ActionController mueve y progresa; animación muestra manos/compresiones; HUD muestra tiempo. Ninguno cura por su cuenta.

Registrar cambios de contrato en DECISIONES y adaptar consumidores y guardados afectados. No mantener dos implementaciones paralelas “por si acaso”. Añadir migración de schema o rechazo explícito de versión incompatible cuando cambie persistencia.

## Evidencia y depuración

Cada evidencia incluye tarjeta, revisión del código si existe, versión del motor, escena/comando, configuración/semilla, expectativa, resultado observado y ruta de logs/capturas. Nunca fabricar resultados ni capturas.

Para bugs: pasos mínimos → resultado esperado/real → causa comprobada → corrección → prueba de regresión. Si hay varias hipótesis, hacer una medición que las distinga antes de reescribir.

Logs de decisiones deben decir por qué se eligió y descartó una acción, con IDs y tick. Limitar volumen; activar categorías por módulo. Un overlay debe permitir observar el caso sin leer cientos de líneas.

Una ejecución headless valida lógica/importación cuando corresponda; no demuestra que se vea el agarre del chaleco o que el asomo sea legible. Si falta acceso gráfico, dejar esa aceptación pendiente.

## Contexto durable

En el repositorio del juego mantener:

- docs/ESTADO.md: resumen breve de verdad actual, hito, tarjeta, evidencia y próximo paso.
- docs/DECISIONES.md: decisiones con ID, fecha, estado (propuesta/aceptada/sustituida), motivo e impacto.
- docs/tareas/: una tarjeta por unidad de trabajo, con historial mínimo.
- docs/PRUEBAS-MANUALES.md: escenas, pasos y resultados observables.
- docs/CONTRATOS.md: índice de contratos reales y su código; no duplicar todo el código.
- docs/REANUDAR.md: cuando haya trabajo a medias, punto exacto, fallo actual y siguiente comprobación.

Crear estos archivos cuando exista información útil, sin inventar módulos implementados. Usar las plantillas incluidas; adaptar nombres si el repositorio ya usa una convención.

Al reanudar, inspeccionar el código y contrastar ESTADO. Documentación obsoleta se corrige con evidencia. Conservar limitaciones hasta demostrar su resolución.

## Gestión de alcance y autonomía

Resolver detalles reversibles dentro de la tarjeta sin pedir aprobación a cada paso. Preguntar cuando falte una preferencia que cambie comportamiento central o una acción requiera autorización no concedida. La autorización previa del usuario sigue vigente.

No ampliar el hito por una idea atractiva: registrarla con dependencia y valor. No prometer plazos ni rendimiento sin medición. No instalar un framework para evitar comprender una regla pequeña.

No borrar cambios ajenos, reemplazar el proyecto ni modificar activos compartidos sin revisar su uso. Si una edición del usuario entra en conflicto con la tarjeta, preservar su trabajo y resolver el conflicto explícitamente. Los cambios externos/publicación respetan autorización del usuario.

## Puerta de salida de una entrega

- Resultado solicitado observable y criterios comprobados.
- Fallos/cancelaciones relevantes manejados; reservas y relaciones se liberan.
- Pruebas ejecutadas y pendientes diferenciadas.
- Sin errores nuevos de ejecución conocidos en el recorrido probado.
- Estado, decisiones y tarjeta concuerdan con el código.
- Instrucciones de prueba reproducibles y siguiente incremento concreto.

Una sesión puede terminar con trabajo incompleto si hay un impedimento real. El agente debe explicar qué quedó hecho y cómo continuar; nunca convertir falta de herramienta o tiempo en una aprobación ficticia.


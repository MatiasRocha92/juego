# Instrucciones del repositorio del juego

Este archivo es un template para copiar como `AGENTS.md` en la raíz del futuro repositorio Godot. No describe un proyecto ya implementado.

## Producto

RTS 3D de guerra moderna: una escaramuza en un mapa grande inspirado en Ucrania, autonomía táctica, cobertura, interiores, destrucción, transporte de personal/vehículos, construcción y logística. Incluye huellas, cráteres y trincheras excavables/dañables. Godot es decisión del usuario. Leer `docs/01-vision-y-alcance.md`, `docs/02-arquitectura.md` y el documento del módulo. Campaña y mapa mundial quedan pospuestos, sin hito activo.

Seguir `docs/10-metodologia-de-trabajo.md` para selección de contexto, tarjetas, evidencia y continuidad. `docs/09-heridas-rescate-y-senales.md` es la especificación autoritativa del subsistema de bajas y señales. No confundir al agente de programación con la IA de soldados.

## Antes de editar

1. Leer `docs/CONTINUAR.md`, el bloque vigente de `docs/ESTADO.md` y la tarjeta activa. `docs/DECISIONES.md`, `docs/CONTRATOS.md` y `docs/historial/` son de consulta: buscar con Grep el ID, módulo o clase que haga falta, sin leerlos enteros. Las decisiones viejas (D004, D024–D599) están en `docs/historial/DECISIONES.md` y siguen vigentes.
2. Inspeccionar archivos existentes, versión real del motor y cambios del usuario.
3. Determinar el hito autorizado y siguiente incremento a partir del encargo y estado vigente; no pedir confirmación si la autorización ya existe.
4. Mantener el alcance de la tarjeta. Si falta una definición rutinaria, elegir una opción coherente, documentarla y continuar.

No recrear ni sobrescribir un proyecto existente por asumir que el plan es un proyecto vacío. Si falta un archivo de estado, crearlo describiendo lo comprobado.

## Reglas técnicas

- GDScript tipado, composición y scripts con una responsabilidad clara.
- Nombres de código en inglés; documentación para el usuario en español.
- Definiciones compartidas inmutables; estado por instancia.
- IDs persistentes, comandos explícitos y una ubicación lógica por entidad.
- No inventar APIs: verificar documentación correspondiente a la versión fijada.
- No introducir plugins, extensiones nativas o frameworks sin una necesidad concreta documentada.
- No modificar escenas, UI o recursos compartidos desde threads de trabajo. Usar snapshots y aplicar resultados de forma controlada.
- Evitación, física y pathfinding no son equivalentes. Toda geometría táctica modificada debe invalidar cobertura y navegación correspondientes.
- Acciones con cancelación, timeout y fallo recuperable; reservas siempre liberables.
- Mantener lógica de daño/inventario separada de animación y efectos.
- Salud, acción, supresión y ubicación son ejes distintos. HealthComponent es la única autoridad de salud. No crear una máquina única que impida combinarlos.
- Usar el reloj de simulación para sangrado, RCP y reservas. Ventana de inicio de RCP: 20 s (D109; el doc 09 decía cinco segundos); búsqueda de cobertura para rescate: 50 m. Aplicar límites, prioridades y excepciones del documento 09.
- Animaciones de brazo, arrastre y asomo expresan estado real; nunca conceden conocimiento global, curación ni movimiento a través de colisiones.
- No simular un planeta completo ni implementar multiplayer durante los primeros hitos.
- El alcance vigente de escaramuza está en 11; terreno y trincheras en 12; mecánicas tomadas de Defilade y su hito en 13 (D128). Tácticas de infantería de referencia para el movimiento del escuadrón en 14 (D129). Estilo de casas y pueblos ucranianos en 19 (D288). No implementar los contratos futuros de campaña como dependencias actuales. No pausar combate/salud por alejar la cámara.
- Las marcas visuales no reemplazan cráteres físicos. Terreno, colisión, cobertura y rutas deben compartir revisiones; la excavación cancelada conserva el hueco ya creado.

## Forma de trabajar

Construir incrementos verticales pequeños y ejecutables. Crear primero escena de laboratorio cuando el comportamiento sea complejo. No añadir carpetas y clases vacías para aparentar avance. No sustituir una función solicitada por una animación sin estado real.

Cada tarjeta define resultado observable, dependencias, contratos, incertidumbre principal y criterios de éxito/fallo antes de editar. Usar `TAREA.template.md` del paquete como base si no existe una convención del repositorio. Estados: pendiente, lista, en curso, implementada sin verificar, verificada o bloqueada. Las propuestas no se convierten automáticamente en requisitos.

Antes de conectar módulos identificar quién escribe cada estado y quién cancela/libera recursos. Después de implementar revisar el diff y ejecutar los casos pertinentes. Si falta una herramienta, conservar evidencia de lo preparado y marcar la validación pendiente.

Ante un bug, reproducir en la escena mínima, corregir causa y añadir una regresión útil cuando corresponda. No hacer refactors generales por estilo ni reescribir módulos que ya pasaron aceptación sin motivo.

Usar geometría provisional hasta aprobar gameplay. Conservar licencias y origen de assets. No publicar, comprar ni instalar dependencias ajenas al entorno necesario sin autorización correspondiente.

Mantener cortos los documentos vivos: `docs/ESTADO.md` conserva los cinco avances más nuevos y `docs/REANUDAR.md` el bloque vigente; al agregar uno, pasar el más viejo sin cambios al principio de `docs/historial/`, debajo del encabezado (los enlaces relativos llevan `../`). No borrar historia. Al cerrar una conversación, reescribir `docs/CONTINUAR.md`.

Al retomar una sesión, contrastar ESTADO con código y cambios del usuario. Registrar decisiones nuevas con ID, motivo e impacto. Mantener `docs/CONTRATOS.md` como índice del código real y `docs/REANUDAR.md` cuando quede trabajo a medias. No duplicar especificaciones ni ocultar contradicciones. Resolver decisiones rutinarias reversibles y continuar dentro del alcance autorizado.

## Validación y entrega

Ejecutar import/smoke test, pruebas relevantes y revisión gráfica cuando haya cambios visibles. Si el ejecutable o una capacidad no está disponible, indicar exactamente qué no se pudo verificar; no marcar pruebas no ejecutadas como aprobadas.

Actualizar `docs/ESTADO.md` con:

```text
Hito y tarjeta activos:
Última entrega comprobada:
Versión / renderer / backend:
Escena principal y comando:
Implementado y validado:
Implementado sin validar:
Pruebas ejecutadas y resultado:
Evidencia (comando, escena, versión, semilla/configuración y log):
Limitaciones conocidas:
Decisiones nuevas:
Próximo incremento concreto:
Punto de reanudación y archivos relevantes:
```

Respuesta final: qué funciona, cómo probarlo, pruebas realmente ejecutadas y limitaciones relevantes. No declarar terminado un hito solo porque se agotó una sesión. No crear commits ni acciones externas que contradigan las instrucciones del usuario o del repositorio.

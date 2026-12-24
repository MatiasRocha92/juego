# Primer mensaje para la IA que implementará el juego

Vamos a construir el RTS descrito en esta carpeta. El motor elegido es Godot. Tu tarea actual es iniciar M0 y entregar el primer incremento de M1; no implementar todos los sistemas del plan.

Contexto vigente v0.3: un único mapa grande de escaramuza inspirado en Ucrania, con huellas persistentes, cráteres y trincheras que pueden excavarse y dañarse. Campaña mundial pospuesta. Leé el resumen de 11 y 12 para preservar esa dirección; el primer incremento sigue siendo la arena de 64 m con mando/movimiento, sin adelantar terreno deformable ni excavación.

Antes de comenzar, inspeccioná el repositorio y sus instrucciones. Leé `AGENTS.md`, `docs/01-vision-y-alcance.md`, `docs/02-arquitectura.md`, `docs/06-roadmap.md` y `docs/07-calidad-y-rendimiento.md`. Si estos documentos todavía están en el paquete de planificación, copiá los numerados a `docs/` y el template de instrucciones a la raíz del repositorio nuevo. Conservá cualquier archivo preexistente del usuario.

Leé también `docs/10-metodologia-de-trabajo.md`. Creá la tarjeta `RTS-001` usando `TAREA.template.md` y `docs/ESTADO.md` a partir de `ESTADO.template.md` si aún no existen. Registrá criterios antes de editar y evidencia al terminar. El documento 09 contiene requisitos de heridas/rescate para M4; no los implementes en este primer encargo. No necesitás leer cada detalle de sistemas futuros para completar M0–M1.

## Entrega solicitada

Un proyecto Godot abrible y ejecutable con:

- Versión exacta de motor, renderer y backend físico registrados.
- Escena de arranque y arena 3D de aproximadamente 64 × 64 metros.
- Cámara ortográfica táctica con desplazamiento, zoom y rotación.
- Ocho soldados provisionales con IDs estables durante la sesión.
- Selección individual y por arrastre; Shift para selección aditiva.
- Orden de movimiento con botón derecho, navegación alrededor de un obstáculo y destinos de formación simples.
- Orden detener y feedback de destino inalcanzable.
- Registro mínimo de comandos aceptados/rechazados.
- Smoke test ejecutable y guía manual para probar esta escena.

No agregues combate, helicópteros, construcción, campaña ni assets finales en esta entrega. No hace falta implementar persistencia completa todavía; sí conservar los contratos de identidad y comando para poder añadirla después.

## Criterios de aceptación

Seleccionar ocho unidades y enviarlas al otro lado de una pared con paso lateral. Llegan sin atravesarla ni permanecer superpuestas. Una orden imposible se rechaza o falla con explicación; detener cancela movimiento de manera consistente. Reiniciar la escena no duplica servicios ni unidades.

Usá Godot 4.7.2 como candidato inicial solo si el binario está disponible y corresponde a una release estable comprobable. Si hay otra versión estable instalada, documentá la diferencia y evaluá compatibilidad antes de fijarla. No uses documentación `latest` como si describiera necesariamente la versión instalada.

Si no hay motor disponible, informá el requisito preciso de instalación y dejá cualquier trabajo preparado claramente separado de lo que realmente pudiste ejecutar. No ocultes esa limitación con un smoke test que siempre devuelve éxito.

Al terminar, actualizá `docs/ESTADO.md`, indicá escena/comando de arranque, pruebas ejecutadas, limitaciones y siguiente tarjeta. Las decisiones de implementación que no cambien el alcance podés resolverlas y documentarlas sin interrumpir el trabajo.

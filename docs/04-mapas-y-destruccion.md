# 04 — Mapas, navegación, interiores y destrucción

## Representación del mundo

3D real con metros como unidad de diseño. Primer mapa plano con pendientes suaves. La cámara puede ser ortográfica, pero su proyección no sustituye volumen, altura ni colisiones. Separar terreno, geometría táctica y detalle cosmético.

Mapas de prueba diseñados a mano antes de generación procedural. El mapa integrado tendrá zonas: aterrizaje, depósito/FOB, acceso abierto, pueblo con calles y objetivo. Cada zona tiene propósito verificable, no solo decoración.

El producto inicial tiene un único mapa grande inspirado en Ucrania. El pueblo de 256 m es un recorte de integración de ese mapa. Dimensiones propuestas, composición, crecimiento, minimapa y criterios de escala están en [11](11-escaramuza-y-mapa-grande.md). Las escenas de laboratorio siguen siendo herramientas de desarrollo.

`MapDefinition`: ID, escena, límites, semilla, zonas de aparición, objetivos, zonas de aterrizaje y versión. El estado de operación guarda cambios sobre esa definición, no una copia de todos los nodos.

## Navegación terrestre

Usar NavigationRegion3D y NavigationAgent3D como base inicial [S2]. Perfiles separados para infantería y vehículos; una ruta para una cápsula humana no demuestra que quepa un blindado. El vehículo necesita comprobar barrido y giro durante el seguimiento.

Separar ruta global, evitación local y movimiento físico. En Godot los obstáculos de evitación no equivalen a actualizar automáticamente la ruta de navegación [S3]. Una pared que cambia requiere una actualización explícita de navegación, además de cambiar su colisión.

Para la operación completa, dividir navegación en sectores con bordes compatibles. Agrupar cambios de geometría, reconstruir los sectores afectados y mantener su revisión. No hacer un rebake global por fragmento. El tamaño inicial de sectores, aproximadamente 32–64 m, se elige mediante el laboratorio y no constituye un valor definitivo.

Esos 32–64 m describen una hipótesis para zonas de actualización táctica; no imponer esa cuadrícula a todo el terreno de 2 km. Los sectores de autoría propuestos en 11 son de 256 m y pueden contener varias regiones de navegación. Medir coste y conectividad antes de fijar la partición. Cámara, render y simulación tienen responsabilidades distintas: no pausar tropas o salud por quedar fuera de pantalla.

El coordinador limita trabajos pendientes y descarta resultados obsoletos. Hasta confirmar una revisión nueva, una zona sucia se trata con restricciones temporales conservadoras y comprobaciones de paso. Esperar la sincronización del NavigationServer antes de considerar una ruta recién modificada [S4].

El parseo de geometría de escena y el horneado no son la misma operación. Preparar geometría simplificada/caché para evitar recorrer toda la escena al actualizar sectores. Godot documenta horneado asíncrono y límites de captura del árbol de escena [S2].

## Edificios accesibles

Primera casa: una planta, dos habitaciones, puertas, ventanas, posiciones de tiro y un techo ocultable. Estructura de datos:

```text
BuildingInstance
  building_id, definition_id, revision
  modules[]: floor / wall / opening / roof
  rooms[]: bounds, portals[], tactical_slots[]
  damage_state_by_module
```

Cada puerta o brecha es un portal con ancho, altura y estado. El grafo de habitaciones permite razonar sobre ocupación y acceso; navmesh y colisiones resuelven el desplazamiento concreto. Un portal no autoriza un trayecto que físicamente esté bloqueado.

Ocultar techo/pared frontal solo afecta renderizado. Mantener colisión, raycasts y visibilidad lógica. En M5 seleccionar un ocupante interior debe permitir ver su habitación sin revelar enemigos no detectados.

Segunda planta, escaleras, balcones y caída de forjados son ampliaciones posteriores. Requieren navegación vertical y reglas explícitas para ocupantes afectados.

## Destrucción modular

Para huellas, cráteres físicos y trincheras dañables aplicar [12](12-terreno-huellas-crateres-y-trincheras.md). El terreno modifica alturas y los módulos de trinchera controlan sus propios volúmenes; una mancha de explosión no satisface el requisito de cráter físico. Compartir revisiones, invalidación de coberturas y persistencia con edificios.

**D166 (26/10/2026):** la destrucción de estructuras pasa a ser volumétrica por vóxeles con integridad por conectividad ([PLANIFICACION-NUEVA](../PLANIFICACION-NUEVA.md) §5), en la fase F8. El párrafo siguiente describe el plan anterior y queda sustituido; la transacción de destrucción se mantiene.

Primera versión (sustituida por D166): módulos con estados intacto, dañado y destruido. La destrucción cambia malla/collider y activa una brecha preparada. No fracturar una malla compleja en tiempo real para resolver una pared sencilla.

Un tanque rompe módulos declarados frágiles si satisface umbral de impacto y velocidad; no cualquier edificio por tocarlo. Su motor valida recorrido y resistencia restante. Explosiones y proyectiles envían daño mediante el mismo DamageService.

Transacción de destrucción:

1. Resolver daño y decidir cambio de módulo una sola vez.
2. Incrementar revisión del edificio y actualizar colisión.
3. Invalidar reservas/candidatos de cobertura afectados.
4. Marcar sectores y portales para actualizar navegación.
5. Reevaluar rutas/acciones en la zona afectada.
6. Crear restos y efectos con presupuestos definidos.
7. Registrar delta persistente.

Los restos cosméticos tienen vida limitada y colisión opcional. Los restos tácticos son pocos, estables y persistentes; pueden generar nuevos candidatos de cobertura. No permitir que cientos de trozos móviles bloqueen rutas para siempre.

## Construcción en terreno

La previsualización valida pendiente, huella, colisiones, acceso del constructor y acceso logístico. No permitir bloquear la única salida de una base ni encerrar una unidad sin regla prevista. Al finalizar, el edificio publica colisión, portales, navegación y puntos de interacción como una actualización coordinada.

Para cambiar un edificio ocupado, definir política explícita: reubicar a un punto seguro validado, evacuar o aplicar consecuencias del colapso. No desaparecer ocupantes silenciosamente.

## Datos de autoría y validadores

Cada edificio y transporte tiene escena de inspección. Un validador revisa IDs únicos, portales conectados, slots alcanzables, colisiones, referencias faltantes y coste de recursos. El mapa debe detectar objetivos inaccesibles y zonas de aterrizaje inválidas antes de jugar.

## Pruebas críticas

Soldado entra por puerta, dispara por ventana, es flanqueado, sale por brecha nueva y conserva una ruta válida después de guardar/cargar. Un vehículo grande rechaza un portal pequeño. Veinte destrucciones cercanas se agrupan y terminan con navegación coherente, sin aceptar resultados viejos sobre geometría nueva.

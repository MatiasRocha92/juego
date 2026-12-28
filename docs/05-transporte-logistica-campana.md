# 05 — Transportes, logística, bases y campaña

Alcance vigente v0.3: los transportes, bases y suministros se implementan en una escaramuza. La sección de campaña al final es diseño futuro archivado, no trabajo de los hitos actuales. Ver [11](11-escaramuza-y-mapa-grande.md).

## Movimiento de vehículos

Vehículo terrestre inicial con controlador cinemático: velocidad limitada, aceleración, frenado y giro. No depender de un modelo de suspensión detallado para validar RTS. Rutas amplias y barridos físicos para evitar atravesar casas. Daño inicial de casco, movilidad y arma; más subsistemas después.

Helicóptero con vuelo controlado por estados: estacionado → preparación → despegue → tránsito → aproximación → aterrizaje → carga/descarga. El primer modelo es cinemático, no un simulador aerodinámico. Comprueba altura, obstáculos y zona reservada; no usa la malla terrestre como ruta aérea.

El tránsito aéreo inicial usa corredor y puntos a altura segura con barridos. Un bloqueo obliga a detener/replanificar, no a atravesar geometría. Concurrencia de varios helicópteros se incorpora cuando uno completa el ciclo.

## Modelo de carga

Un TransportDefinition especifica masa máxima, volumen útil, dimensiones de abertura, slots de pasajeros, zonas de carga, tiempo de operación y categorías admitidas. Medir esos valores a partir del vehículo ficticio diseñado; no usar capacidades reales sin investigar.

Verificar masa disponible, huella, altura, acceso y configuración de asientos. Peso y número de plazas no garantizan que un vehículo entre. La primera bodega tendrá un slot para vehículo ligero y un banco independiente para cuatro soldados; las reglas físicas deben admitir esa combinación.

`CargoManifest` pertenece al transporte y es la fuente de verdad de sus ocupantes. Reservar plaza reduce capacidad libre aunque el pasajero todavía no haya llegado. Las reservas expiran o se liberan por fallo/cancelación.

## Embarque de personal

Validar orden → reservar slot → caminar al acceso → alinear → animar entrada → transferir ubicación al contenedor → desactivar locomoción y colisión terrestre propias → asociar representación al asiento. Si algo falla antes de transferir, liberar reserva y conservar la unidad en el mundo.

Durante vuelo los ocupantes se representan mediante transformaciones locales del transporte. No mantener agentes terrestres navegando sobre una navmesh móvil. Conservar identidad, salud e inventario. No crear actores decorativos que luego sustituyan a los soldados reales.

## Cargar un vehículo dentro del helicóptero

Helicóptero aterrizado, inmóvil, rampa abierta y zona segura. Reservar bodega, despejar el acceso, alinear el vehículo y recorrer una trayectoria local preparada por la rampa con comprobaciones de volumen. Una vez dentro, anclarlo a `CargoAnchor` y suspender su motor independiente.

Este primer recorrido permite ver el vehículo entrando físicamente, sin exigir navegación libre dentro de una aeronave en movimiento. Las tropas pueden ocupar sus asientos separados al mismo tiempo; la carga se coordina para que nadie cruce por debajo de un vehículo que avanza.

Orden de despegue con carga en curso: esperar o cancelar mediante política visible. No cerrar la rampa sobre una unidad. Destruir el transporte aplica una política de supervivencia configurable; no eliminar manifiesto antes de resolver sus ocupantes.

## Desembarque

Reservar terreno de salida alcanzable. Abrir rampa/puerta, restaurar actores y motores cuando sus puntos de salida sean seguros. Si la salida está bloqueada, permanecer embarcado y avisar. Una orden repetida no duplica ni descarga dos veces una entidad.

Guardar/cargar debe conservar manifiestos, asientos, munición y entidades anidadas. Prohibir ciclos de contenedores. En la primera versión solo se permite soldado en vehículo ligero y vehículo ligero en helicóptero si la lógica y el layout lo admiten; implementar el caso anidado después de que las cargas simples pasen sus pruebas.

## Bases y construcción

FOB, depósito, punto de reparación y tienda médica se añaden como definiciones. Primer edificio: FOB. Sus puntos de interacción incluyen entrada del constructor, suministro y aproximación de camión.

Estados: planeado → material reservado → en construcción → operativo → dañado/destruido. Reservar recursos al aceptar el trabajo y consumirlos según una regla única. Cancelar devuelve solo la fracción prevista, sin crear suministros. Constructor muerto o camino bloqueado pausa el trabajo y permite reasignarlo.

## Logística física

Primer recurso: suministros; munición de armas se contabiliza aparte y se repone mediante una conversión explícita. Agregar combustible cuando las rutas básicas sean estables.

Depósito → cargar camión → mover → descargar FOB → distribuir a unidades en punto/radio permitido. No transferir inventario automáticamente a través de todo el mapa. Una carga no puede pertenecer simultáneamente al depósito, camión y FOB.

Cada transferencia tiene ID, cantidad solicitada, cantidad efectiva y resultado. Destruir el camión transforma o pierde su carga según reglas; no entrega material por un temporizador que siga activo.

La construcción de rutas automáticas será posterior. El prototipo usa waypoints y rutas de carretera diseñadas, con reintento limitado y estado de bloqueo. Capturar una FOB cambia propiedad y acceso a su inventario sin duplicarlo.

## Campaña y mapa mundial — diseño futuro, pospuesto

> 27/12/2026 (D604): el usuario decidió tener un mapa de Ucrania para elegir misiones. Se está planeando en el [documento 25](25-mapa-de-ucrania-y-misiones.md); todavía sin construir. El mapa mundial sigue pospuesto.

Representar campaña como grafo de regiones, no como una única escena 3D gigantesca. Puede mostrarse sobre un mapa estilizado 2D con países y fronteras ficticias. La misma estructura admite más adelante un globo 3D sin cambiar las reglas.

`RegionState`: ID, propietario, vecinos, infraestructura, guarnición abstracta, suministros, operaciones disponibles y progreso. `CampaignRoster` conserva soldados y vehículos por ID. Las regiones fuera de la batalla usan reglas discretas; no ejecutan cada bala.

Primera campaña por turnos operacionales: elegir operación → reservar fuerza → jugar batalla → aplicar resultado una sola vez → avanzar turno → resolver refuerzos y logística abstracta. Evita decisiones ambiguas de tiempo mientras una batalla está pausada.

La batalla recibe un `OperationSnapshot` inmutable y devuelve `OperationResult`. Resolver quién vuelve al roster, quién quedó herido, qué carga regresó y qué territorio cambió. Cerrar o cargar una partida no debe aplicar el resultado dos veces.

Revisitar una operación utiliza su semilla y deltas persistentes de edificios/objetivos. Antes de simular ciudades persistentes completas, validar un edificio destruido y un depósito capturado entre dos visitas.

## Criterio del sistema completo

Un helicóptero lleva cuatro soldados y un vehículo ligero, aterriza, descarga; el vehículo escolta un camión; el camión abastece una FOB construida por las tropas; la escaramuza conserva entidades y existencias al guardar/cargar y calcula su resultado una vez. Probar salida bloqueada, cancelación, transporte destruido y restauración. No implementar roster entre partidas ni mapa de campaña para satisfacer este criterio.

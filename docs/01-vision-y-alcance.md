# 01 — Visión, reglas y alcance

## Identidad

El jugador dirige una fuerza en una escaramuza de guerra moderna contra enemigos humanos, en un mapa original inspirado en el escenario de la guerra de Ucrania. Para prototipo se usan Bando A y Bando B; facciones, nombres y fidelidad histórica quedan por definir. La narrativa previa de guerra mundial se conserva como posibilidad futura. Ver [11 — Alcance vigente](11-escaramuza-y-mapa-grande.md).

Pilares:

- Las órdenes del jugador expresan intención táctica; el soldado resuelve su postura y posición concreta.
- La infantería, los blindados y la aviación se necesitan mutuamente.
- Personal, vehículos y suministros existen como entidades y cargas rastreables.
- La geometría determina paso, visibilidad y protección.
- Una partida conserva bajas, destrucción y suministros al guardar y cargar; la siguiente escaramuza empieza con su configuración inicial.

## Ciclo del jugador

Configurar escaramuza → seleccionar fuerza → desplegar → establecer apoyo → reconocer → maniobrar, abastecer y rescatar → disputar objetivos → resolver victoria/derrota → mostrar resultado de partida.

La escaramuza completa apunta inicialmente a 20–40 minutos, sujeto a medir traslados y ritmo; los laboratorios pueden ser más breves. La propuesta de victoria es acumular puntos por controlar objetivos, con disputa, empate y agotamiento de refuerzos definidos en 11. Perder una FOB no causa automáticamente derrota.

## Capas del producto

### Laboratorios técnicos

Escenas pequeñas para verificar movimiento, cobertura, destrucción y embarque por separado. Son herramientas del desarrollo, no niveles finales.

### Operación integrada

Un pueblo construido a mano con 3–5 edificios; uno tendrá interior completo de una planta. Una FOB, un depósito, una zona de aterrizaje y un objetivo enemigo. Dos bandos comparten capacidades de combate y límites de información.

### Escaramuza en el mapa completo

Ampliar el mismo recorte de integración hasta la meta propuesta de 2.048 × 2.048 m. Conectar pueblo, campos, instalaciones agrícolas, área industrial, bases y objetivos mediante rutas transitables. Validar rendimiento y ritmo en cada ampliación. Un único mapa de producto; los laboratorios no son mapas adicionales a terminar.

### Visión ampliada

Campaña regional y mapa mundial quedan fuera de la primera versión. Su eventual incorporación exige una decisión posterior del usuario; no es el siguiente paso automático. Evacuación médica y otros sistemas propuestos conservan sus prioridades específicas.

## Dentro de la operación inicial

Selección individual y múltiple; órdenes de movimiento, ataque, mantener, ocupar edificio, embarcar y desembarcar; pausa táctica local; cobertura y supresión con señales y asomos; heridas por gravedad, petición de ayuda, rescate y RCP de gameplay; daño de vehículos; transporte combinado de personal/carga; construcción y reabastecimiento; guardado/carga; depuración visual.

El rescate busca cobertura viable dentro de 50 m y arrastra al herido por la manija posterior del chaleco. Los críticos tienen cinco segundos para iniciar una RCP válida; se atienden antes de intentar trasladarlos. Las reglas y excepciones por peligro, acceso o sangrado se especifican en [09 — Heridas, rescate y señales](09-heridas-rescate-y-senales.md).

El terreno conserva huellas de ruedas/orugas en pasto/barro, cráteres físicos y trincheras dañadas por derrumbes. Las trincheras se colocan en el editor o se excavan por soldados durante la escaramuza. Persistir cambios al guardar/cargar esa partida. Ver [12](12-terreno-huellas-crateres-y-trincheras.md).

## Pospuesto con intención

Campaña, mapa mundial, multijugador, ciudad procedural, planeta continuo, navegación a pie por cabinas durante el vuelo, fractura arbitraria de cualquier malla (las estructuras se destruyen por vóxeles, D166), simulación estructural completa (solo conectividad, D166), economía civil, diplomacia y combate naval completo. No son requisitos de la primera escaramuza. El multijugador queda como hito posterior a M10 (D128). Mecánicas tomadas de Defilade: [13](13-mecanicas-de-referencia-defilade.md).

## Controles propuestos

Click selecciona; arrastre selecciona grupo; Shift agrega; botón derecho orden contextual con vista previa; teclas configurables para pausa, ataque-mover y detener. Confirmar construcción mediante una previsualización válida. Una orden peligrosa debe mostrar por qué puede fallar; nunca aparentar que fue aceptada si se rechazó.

## Identidad visual

3D estilizado legible desde altura táctica. Primeros assets en gris. Techos y paredes que ocultan tropas pueden desvanecerse visualmente sin desactivar colisiones ni protección. Selección y siluetas deben permitir distinguir aliados, enemigos detectados y heridos. El pixelado será una opción estética posterior: no condiciona simulación ni tamaño de unidad.

## Decisiones de producto aún abiertas

Nombre, ambientación detallada, grado de realismo, hardware objetivo, importancia de civiles, tamaño final de ejércitos, precio y plataformas adicionales. Ninguna impide construir M0–M1. Las decisiones sobre hardware deben cerrarse antes de aceptar el presupuesto de rendimiento de la operación integrada.

# 11 — Primera versión: escaramuza en un mapa grande

Estado: especificación v0.3, sin implementación. Un mapa de escaramuza e inspiración en la guerra de Ucrania son decisiones del usuario. Dimensiones, composición, duración y reglas de victoria siguientes son propuestas de diseño. Este documento sustituye la mini campaña como objetivo de la primera versión.

## Escenario y límites de la referencia

Mapa original inspirado en un entorno rural ucraniano: campos, franjas arboladas, caminos rurales, un pueblo, instalaciones agrícolas, una pequeña zona industrial y posiciones defensivas preparadas. Es una composición de juego; no reconstruye una localidad, batalla ni línea de frente actual. La selección es una dirección artística propuesta, no una investigación histórica.

La guerra mundial queda como posibilidad narrativa futura. Para esta versión, el contexto es una escaramuza de guerra moderna inspirada en Ucrania. Facciones, nombres, insignias y fecha concreta quedan por definir; usar Bando A y Bando B en prototipo. No inventar una representación histórica aprobada ni descargar cartografía militar actual como consecuencia de esta especificación.

Helicópteros, vehículos internos, rescate, bases y destrucción siguen en el diseño. Su uso responde a las reglas de juego previstas; la inspiración no obliga a simular exhaustivamente doctrina, armas o acontecimientos reales. Drones, artillería, defensas aéreas y guerra electrónica requieren propuestas separadas; no se agregan automáticamente al alcance.

## Dimensión y composición propuestas

Objetivo de autoría: 2.048 × 2.048 m, aproximadamente 4,2 km² de superficie jugable. Es una meta sujeta a pruebas, no una capacidad demostrada ni tamaño solicitado expresamente. Conservar 1 unidad = 1 m y medir tiempos reales de traslado para ajustar ritmo y velocidades.

Un único mapa final puede desarrollarse por recortes de 256, 512 y 1.024 m antes de habilitar sus 2.048 m. Los laboratorios de 64 m permanecen como herramientas de desarrollo. No cuentan como mapas adicionales de producto.

| Zona | Función de juego | Contenido inicial |
|---|---|---|
| Dos áreas de despliegue | Preparar fuerzas y recibir refuerzos | Accesos terrestres y una zona de aterrizaje por bando |
| Pueblo central | Combate con interiores y rescate | 3–5 edificios en el recorte inicial; ampliar con módulos probados |
| Campos y franjas arboladas | Traslado, observación y cambios de cobertura | Terreno simple, vegetación con colisión/visibilidad declaradas |
| Instalaciones agrícolas | Objetivo lateral y abastecimiento | Patio, depósito y accesos para vehículos |
| Pequeña zona industrial | Segundo objetivo lateral y destrucción | Naves modulares, muros y espacio de maniobra |
| Posiciones defensivas | Demostrar cobertura, excavación y daños | Parapetos y trincheras modulares dañables según 12 |
| Red de caminos | Conectar objetivos, bases y suministros | Ruta principal y alternativas verificadas por tipo de unidad |

No llenar 4 km² de edificios únicos. Concentrar detalle jugable en zonas relevantes y conectar esas zonas con terreno económico de renderizar. La distribución debe ofrecer alternativas a pie y en vehículo; evitar que un único paso bloquee toda la partida. Un río y puentes destruibles quedan fuera hasta tener reglas de cruce y rutas alternativas comprobadas.

## Modo de escaramuza

Inicio: elegir bando, dificultad/perfil de IA, límite de unidades y condición de victoria; cargar mapa y fuerzas iniciales. La primera UI solo expone opciones que existan realmente. Propuesta: una partida de 20–40 minutos a ajustar después de medir traslados y ritmo; no usar esa duración como promesa.

Primer modo: control de tres objetivos. Cada objetivo acumula captura con unidades operativas cercanas y presencia enemiga lo disputa. Heridos incapacitados no capturan. Vehículos vacíos tampoco. Usar radio, tiempo y ritmo de puntuación configurables. Controlar objetivos produce puntos por tick de simulación; gana quien alcanza el umbral. Empate simultáneo produce empate explícito. Retirada voluntaria produce derrota del bando que se retira.

Perder todas las unidades operativas solo causa derrota si tampoco queda capacidad válida de desplegar refuerzos. Una base perdida no resuelve la partida por sí sola. Crear un validador de fin de partida y probar que heridos, transportes y reservas no generan victorias falsas ni partidas eternas.

Refuerzos: reserva limitada por partida, coste registrado y entradas físicas autorizadas. Solicitar → reservar coste y slot → aparecer en entrada segura → completar transacción. Acceso bloqueado deja la solicitud pendiente con timeout; cancelar libera reservas sin duplicar recursos. No crear unidades en cualquier parte del terreno. Implementar después del ciclo básico; un laboratorio con fuerzas fijas puede validar combate antes.

El mando enemigo asigna fuerzas entre objetivos, defensa y reserva con información percibida y reglas equivalentes. Puede conocer la ubicación pública de objetivos, pero no la posición oculta de unidades enemigas. La dificultad inicial cambia parámetros documentados, no activa visión global encubierta.

## Un mapa continuo, sectores de trabajo

Mantener una sola sesión de batalla. Organizar autoría en sectores con IDs y límites estables. Propuesta inicial: cuadrícula de 256 m, 8 × 8 sectores para el mapa completo. Este tamaño no es el tamaño obligatorio de regiones de navegación; medir y subdividir solo donde haga falta.

Primer ensayo: terreno simplificado y geometría táctica residentes, límites de mapa, cámara y rutas de extremo a extremo. Añadir detalle progresivamente. Introducir carga/descarga de recursos solo si las mediciones demuestran necesidad. Dividir escenas ayuda a editar; no demuestra que exista streaming correcto.

Renderizar menos detalle a distancia no autoriza a apagar combate, proyectiles, salud, RCP ni suministros fuera de cámara. La cámara no determina qué entidades existen. Mantener simulación autoritativa de las unidades activas y geometría necesaria para sus interacciones. Reducir frecuencia de deliberación solo donde la regla lo permita; plazos médicos y daño conservan su reloj.

Si se introduce streaming: cargar vecinos y geometría de destino antes de autorizar desplazamientos; mantener entidades/sectores con combate, rescate, carga o construcción activos; impedir descargar colisiones usadas por proyectiles o unidades; guardar deltas por ID. Una cámara que salta al otro extremo no altera el resultado del combate. Registrar latencia y memoria de carga, además de FPS.

## Navegación, información y guardado

Usar navegación por perfiles y revisiones del documento 04. Comprobar cruces entre sectores, obstáculos grandes y rutas de larga distancia. No crear una región de navegación por cada fragmento ni asumir que miles de regiones serán baratas. Evaluar un grafo de conexiones de sectores solo cuando el perfil de rutas justifique una jerarquía adicional.

Incorporar minimapa que muestre aliados, objetivos públicos, terreno según diseño y enemigos detectados o recordados con indicación de antigüedad. El minimapa nunca consulta enemigos ocultos para mostrarlos. Niebla de guerra y HUD consumen el mismo conocimiento que la IA. Mapa grande no significa unidades visibles globalmente.

SkirmishSessionState guarda map_id/map_version, parámetros, tick, puntos, propietarios/progreso de objetivos, fuerzas y reservas, solicitudes de refuerzo, inventarios, entidades, episodios médicos y deltas del mundo. Guardar/cargar reanuda la misma partida. Una partida nueva reinicia bajas y destrucción conforme a MapDefinition; no crea persistencia entre regiones.

## Puertas de aceptación

| ID | Comprobación | Criterio |
|---|---|---|
| SK-01 | Lanzar y reiniciar partida | Una sesión y ninguna entidad/reserva heredada |
| SK-02 | Capturar, disputar y alcanzar puntuación final | Reglas y desempate coherentes; incapacitados no capturan |
| SK-03 | Refuerzo repetido, cancelado y acceso bloqueado | Una unidad/consumo por solicitud; sin aparición dentro de obstáculos |
| MAP-01 | Recorrer entre extremos y sectores | Rutas válidas según tamaño de unidad; feedback ante imposibilidad |
| MAP-02 | Alejar cámara durante combate y RCP | Misma continuidad lógica, sin congelar plazos ni daño |
| MAP-03 | Minimap con enemigo oculto, visto y perdido | Respeta conocimiento y antigüedad |
| MAP-04 | Guardar/cargar con objetivos, refuerzos y heridos | Conserva estado e IDs; no duplica resultados |
| MAP-05 | Ampliar 256 → 512 → 1.024 → 2.048 m | Registrar coste de terreno/carga/rutas y tiempo de traslado en cada escalón |
| MAP-06 | Aumentar 16 → 32 → 64 → 128 soldados | Medir separadamente población y superficie, sin prometer el último escalón |

Cada escalón debe registrar hardware, build, resolución, p95/p99 de frame, memoria y tiempos de carga/ruta. No cambiar superficie, población y densidad de decoración simultáneamente al investigar un problema. Si 2.048 m no supera las pruebas, registrar el cuello de botella y mantener la última escala comprobada; no declarar terminada la meta mediante un mapa vacío.

## Orden de construcción

M0–M7: conservar laboratorios y sistemas previstos. M8: escaramuza integrada en recorte de 256 m, primero fuerzas fijas, luego objetivos y refuerzos. M9: extender el mismo mapa, minimapa y pruebas entre sectores. M10: pulir contenido, rendimiento y autonomía del enemigo. Campaña regional, roster persistente y mapa mundial quedan en un backlog separado y no son dependencias de aceptación.

Ampliación confirmada: [12](12-terreno-huellas-crateres-y-trincheras.md) incorpora huellas persistentes, cráteres y trincheras dañables en M5-T, además de excavación durante la partida en M7-T. Incluir deformación y obra parcial en guardados y mediciones de escala; no limitar el benchmark a terreno intacto.

# 12 — Terreno persistente: huellas, cráteres y trincheras

Requisitos del usuario: ruedas y orugas dejan marcas en pasto/barro; los impactos dejan cráteres; las trincheras sufren daños y pequeños derrumbes por explosiones. Incluye trincheras colocadas al diseñar el mapa y excavadas por soldados durante la partida, confirmado por el usuario. Estado: cráter físico en el terreno de los mapas implementado (JUG-105, D295; TER-04/05/06 parciales: una sola tesela, sin guardado). Huellas, trincheras y excavación siguen sin implementar. La persistencia significa durante la escaramuza y al guardar/cargar; una partida nueva reinicia el terreno.

## Tres sistemas conectados

| Sistema | Presentación | Efecto físico inicial |
|---|---|---|
| Huellas | Suelo marcado, barro removido y pasto aplastado | Sin modificación de colisión por cada pasada |
| Cráter | Depresión, borde, suelo expuesto y vegetación retirada | Altura, colisión, transitabilidad y cobertura actualizadas |
| Trinchera dañada | Talud roto y tierra acumulada en el interior | Sección estrechada/bloqueada y pérdida/cambio de cobertura |

Surcos profundos con atascos de vehículos son una ampliación propuesta. Las marcas visuales pedidas se implementan primero. Polvo/humo pueden usar efectos artísticos externos, pero el estado del suelo y sus consecuencias pertenecen a Godot.

## Huellas de ruedas y orugas

Cada vehículo expone puntos de contacto izquierdo/derecho o por rueda. Muestrear según distancia recorrida y cambio de orientación, no crear una marca cada frame. Consultar superficie y contacto real: no marcar en vuelo, ni dibujar una línea entre puntos separados por teletransporte. Mantener continuidad en curvas, reversa y giro sobre el lugar usando el desplazamiento de cada banda.

SurfaceDefinition contiene tipo de suelo, intensidad de marca, textura/patrón, humedad visual y respuesta de vegetación. En pasto, la máscara reduce altura e inclina la vegetación; en barro, modifica color, rugosidad y normal aparente. No confundir normales visuales con un surco físico.

Laboratorio: sellos/decal limitados para validar dibujo y orientación. Versión del mapa grande: acumular trazos en máscaras por tesela y conservar detalle reciente con cupo; fusionar marcas antiguas en esas máscaras antes de liberar sus objetos. No borrar silenciosamente todo el rastro al alcanzar un máximo de nodos. Persistir la máscara/snapshot y trazos posteriores necesarios para restaurarla; no mantener una lista ilimitada de cada huella.

Las máscaras son dispersas: asignarlas a teselas modificadas, con resolución y memoria medidas. Ejemplo orientativo: una textura RGBA8 de 1.024² ocupa 4 MiB de píxeles sin mipmaps, compresión ni copias; no asignar varias a cada sector del mapa sin calcular el coste total. Una tesela de marcas no tiene que coincidir con un sector de autoría de 256 m.

Las marcas no revelan automáticamente vehículos ocultos. Su dibujo respeta niebla de guerra/visibilidad del terreno. Rastrear huellas como conducta de IA sería otro sistema y requiere reglas de percepción propias.

## Cráteres físicos por zonas

Elegir en un experimento de M5 un terreno editable por teselas: alturas base y deltas de deformación, material de superficie y máscaras de vegetación. Mantener malla visible y colisión derivadas de los mismos datos. Evitar una sola malla/collider para los 4 km².

Cada impacto que afecte terreno genera TerrainImpact con ID, tick, posición, perfil y semilla. El perfil define radio/profundidad de gameplay y material admitido; no todas las explosiones excavan igual ni la profundidad es una copia del daño a soldados. Roca, hormigón, terreno blando y módulos de trinchera tienen respuestas distintas. La primera versión no implementa simulación de fluidos ni mecánica de suelos.

Aplicar una función de depresión y borde al área afectada, con profundidad máxima configurada y bordes suaves. Resolver superposición con orden estable y clamp, sin excavar infinitamente por repetición del evento. Las muestras compartidas entre teselas tienen un dueño canónico para evitar grietas. Un cráter que cruce un límite actualiza ambos lados de la misma revisión.

La geometría debe tener resolución suficiente para el cráter mínimo; reducir radio por debajo del tamaño de celda no crea mágicamente un agujero válido. Comparar radio, pendiente y distancia de cámara en el laboratorio. Deformar un shader sin cambiar colisión no satisface la aceptación de cráteres físicos.

Algunos cráteres pueden proteger según dirección y profundidad; otros dificultan paso. Generar candidatos de cobertura solo donde la geometría soporte a una unidad y comprobar línea de fuego. Los vehículos validan pendiente, volumen y giro. No conceder protección universal por estar dentro de un círculo.

## Trincheras y derrumbes

Primera entrega M5-T4: módulos editables de trinchera, con interior real bajo el nivel del suelo, acceso, taludes, puntos de tiro y límites de paso. Preparar variantes intacta, dañada y parcialmente colapsada. M7-T incorpora excavación durante la partida usando esos mismos módulos y estados. Ambas opciones son requisitos; coste y tiempo son parámetros de diseño pendientes de ajustar.

Una malla de trinchera superpuesta sobre un terreno sólido no sirve: preparar un hueco/recorte compatible en representación visual y collider, y colocar fondo/taludes del módulo como geometría autoritativa. El propietario de cada zona es TERRAIN o TRENCH_MODULE; un impacto en la trinchera actualiza su módulo y solo deforma suelo exterior donde corresponda. No aplicar dos deformaciones contradictorias al mismo volumen.

Los daños se calculan por segmento, distancia y exposición según perfiles. Un impacto cercano deteriora el borde si supera el umbral; uno dentro puede activar acumulación de tierra, reducir anchura y destruir un slot de cobertura. Un segmento deteriorado puede ceder con nuevos impactos. No derrumbar toda la red por un único módulo dañado salvo configuración explícita del escenario.

La tierra que bloquea usa pocas formas de colisión estables. Partículas y pequeños terrones tienen un presupuesto visual y no son la autoridad de paso. Recalcular accesos y huecos disponibles para soldados y para el arrastre de dos cuerpos. Si una salida queda cerrada, replanificar; una unidad aislada avisa y queda en estado recuperable. Despejar escombros requiere una tarea posterior explícita, no una desaparición automática del obstáculo.

Ocupantes afectados: resolver daño una vez, cancelar acciones incompatibles y buscar una posición válida próxima dentro del área de efecto mediante desplazamiento acotado. Si no existe, aplicar estado de atrapado/incapacitado según perfil y mostrarlo; no teletransportar fuera de la trinchera ni enterrarlo visualmente manteniéndolo disparando. La primera aceptación puede limitar derrumbes a variantes que conservan espacio corporal, antes de añadir atrapamiento y desescombro completos.

### Tipos y cosas que caen (D633, JUG-319)

Hay dos tipos: a mano (quiebres tal como se trazan, montículo desparejo) y con excavadora (curvas redondas, borde liso, la mitad del tiempo). Cada trinchera se arma por trozos y un impacto rehace solo los que toca. Los terrones sueltos caen al fondo y se quedan; son visuales y no deciden el paso.

### Refuerzo y refugios (D634, JUG-320)

Una tira cavada (0,6 m o más) se refuerza con tablas, puntales y un tronco de remate: cada pared aguanta por separado y, mientras aguanta, deja pasar muy poca tierra. Una explosión fuerte la rompe y hay que repararla. El refugio es un hueco techado que sale de la pared, para 6 soldados, con resistencia propia; al hundirse queda como un pozo abierto a la trinchera.

Hay dos tipos (D635, JUG-321): el de rollizos y uno precario, para 4, casi a ras del suelo, más rápido y mucho más débil. Las dos clases de trinchera muestran la misma tierra: oscura arriba y arcilla abajo, con un paso desparejo entre las dos.

## Excavación durante la partida

El jugador previsualiza una línea por tramos y asigna soldados capaces de excavar. La primera versión usa segmentos de longitud/ancho definidos y conectores compatibles, no dibujo libre de cualquier curva. Validar suelo excavable, pendiente, huella, acceso del trabajador, conexión entre tramos y distancia de construcciones. Un espacio ocupado por tanque, edificio, base o módulo incompatible rechaza la colocación; no cavar debajo de ellos silenciosamente.

ConstructionJob reserva tramo y puestos de trabajo. Propuesta inicial: un trabajador por tramo, varios tramos pueden avanzar en paralelo si cada uno tiene su reserva. Exigir herramienta según UnitDefinition; el tiempo de trabajo es configurable. Excavar consume trabajo; revestimientos/refuerzos con materiales quedan como ampliación. No confundir el requisito de excavar con implementar toda una economía de ingeniería.

Estados de trabajo: Planned → Excavating → Usable → Completed; Paused/Cancelled/Failed conservan geometría ya aplicada. Progreso de obra y daño son ejes separados: un segmento a medio excavar también puede recibir una explosión. Al cruzar umbrales de avance, aplicar una variante de profundidad mediante la transacción de modificación; evitar reconstruir collider cada frame.

Cada umbral crea una modificación real, visible y persistente. La previsualización no protege ni cambia colisiones. La excavación parcial ofrece solo la protección que su geometría permite. Usable exige acceso/salida y volumen corporal válidos. Revalidar ocupantes y rutas antes de cada cambio; el operario trabaja desde un punto seguro compatible con la etapa siguiente.

Si el trabajador muere, se mueve o queda suprimido, pausar y liberar su asignación; otro puede continuar desde el progreso registrado. Cancelar conserva el hoyo existente y libera reservas no consumidas. No rellenar automáticamente ni devolver tiempo trabajado. La geometría parcial sigue dentro del sistema de daño.

Una explosión puede dañar/bloquear un tramo durante excavación. Una finalización calculada sobre una revisión vieja se rechaza: no restaura el talud ni elimina escombros ignorando el impacto. Reanudar exige revalidar el proyecto y, si hay bloqueo, dejarlo pendiente con motivo. Desescombro/reparación quedan para una tarea posterior; no fingir que continuar excavando cura todo daño.

Las trincheras son geometría utilizable por ambos bandos si llegan físicamente. La propiedad de la orden de construcción no crea protección exclusiva. Guardar progreso, reservas, trabajador, etapa de excavación y daño por separado. Incorporar excavación al mando enemigo después de que la orden del jugador y las cancelaciones funcionen.

## Transacción de modificación del mundo

1. DamageService resuelve la explosión y su oclusión con la geometría previa al impacto; no deja que la brecha recién abierta aplique daño retroactivamente a través de la pared.
2. WorldDamageCoordinator deduplica evento y determina dueños del terreno/módulos afectados.
3. Calcular deltas en datos; preparar malla, collider y revisión nueva. Agrupar impactos cuando convenga sin duplicar daño.
4. Aplicar cambios de geometría de forma coordinada en contexto permitido; conservar versión anterior hasta tener reemplazo válido. Los efectos cosméticos pueden comenzar antes, pero no aparentar un agujero transitable mientras queda collider sólido.
5. Invalidar cobertura, rutas, reservas y zonas de aterrizaje/construcción afectadas. Marcar navegación sucia y bloquear movimientos inseguros hasta sincronizar la revisión.
6. Resolver soporte físico de unidades/carga y revalidar rescates. Solicitar nueva ruta o informar bloqueo.
7. Persistir delta/revisión y emitir efectos; descartar cualquier trabajo atrasado que intente sobrescribir una revisión nueva.

No hornear toda la navegación por cada impacto. La cola tiene presupuesto, prioridad para zonas activas y política visible de saturación. No perder modificaciones físicas para conservar FPS sin registrarlo como fallo.

## Guardado y contratos

TerrainTileState: tile_id, schema_version, revision, base_asset_version, height_delta, material_masks, vegetation_mask.
TrackTileState: tile_id, revision, baked_mask_ref, pending_strokes, checksum.
TrenchSegmentState: entity_id, definition_id, damage_stage, rubble_variant, revision, access_state.
TrenchBuildState: job_id, segment_id, excavation_stage, work_progress, worker_id?, reservations, expected_revision, status.
WorldMutation: event_id, affected_ids, input_revisions, output_revision, status.

Guardar un snapshot coherente con archivos de máscaras/deltas y checksums. Referencias a archivos deben acompañarse de sus datos en el guardado; no depender de texturas que solo existen en GPU. Restaurar datos → geometría/colisión → navegación → relaciones/acciones, con simulación detenida. Las marcas pueden reconstruirse gradualmente al mostrar el sector; colisión y reglas físicas deben estar listas antes de reanudar interacción allí.

## Laboratorio y aceptación

Lab_terrain_damage contiene pasto, barro, dos teselas contiguas, vehículo de ruedas, tanque y un tramo de trinchera con soldado/rescatista. Incorporar daño de prueba sin necesitar un sistema completo de artillería.

| ID | Caso | Resultado exigido |
|---|---|---|
| TER-01 | Ruedas/orugas avanzan, giran, retroceden y pierden contacto | Marcas coherentes solo en contacto; sin trazos imposibles |
| TER-02 | Cruce pasto/barro y límite de tesela | Respuesta apropiada y continuidad del rastro |
| TER-03 | Acumular muchas marcas; alejar/volver cámara; guardar/cargar | Rastro agregado persiste sin crecimiento ilimitado de objetos |
| TER-04 | Cráter en suelo y sobre límite de teselas | Malla/collider coherentes; sin grietas ni suelo invisible |
| TER-05 | Impactos repetidos, superpuestos y evento duplicado | Profundidad acotada y aplicación única |
| TER-06 | Soldado y vehículo cruzan cráter | Pendiente y tamaño determinan paso; no caminan en el aire |
| TER-07 | Impacto dentro/cerca de trinchera | Daño localizado, talud cambiado y paso/cobertura actualizados |
| TER-08 | Derrumbe durante arrastre o RCP | Libera/invalida reservas y sigue plazos originales; no duplica daño |
| TER-09 | Trabajo atrasado, pausa y carga de guardado | Revisión correcta y estado idéntico tras restaurar |
| TER-10 | Serie de explosiones y muchas huellas en mapa grande | Registrar peor frame, cola, memoria y tiempos de reconstrucción |
| DIG-01 | Colocar tramo válido / suelo o espacio inválido | Previsualización coherente; inválido no modifica el mundo |
| DIG-02 | Excavar, detener y reasignar trabajador | Progreso y hueco parcial conservados; un dueño por puesto |
| DIG-03 | Cancelar o morir durante excavación | Sin relleno automático, trabajador fantasma ni devolución duplicada |
| DIG-04 | Explosión en el mismo tick que finaliza una etapa | Revalidar revisión; la obra no borra el daño |
| DIG-05 | Conectar tramos y guardar/cargar trabajo parcial | Accesos, colisión, daño y progreso restaurados |

M5-T1: huellas. M5-T2: cráter físico en una tesela. M5-T3: límites de teselas y superposición. M5-T4: trinchera modular dañable y rescate. M7-T: excavación por soldados. M8: persistencia completa. M9–M10: escala y optimización. Estos trabajos amplían el alcance técnico; requieren medición antes de estimar esfuerzo.

## Fuentes técnicas y alcance de la verificación

Godot documenta decals en Forward+ y Mobile; aportan textura y respuesta de material, sin añadir geometría. Sirven para la prueba inicial de marcas, no para excavar un cráter. [Documentación oficial de decals](https://docs.godotengine.org/en/stable/tutorials/3d/using_decals.html).

HeightMapShape3D representa colisión de terreno mediante alturas y permite huecos; una sola altura por posición no representa voladizos ni cuevas. Los módulos con geometría propia son una alternativa para esos detalles. Verificar soporte y escalas con el backend/version fijados antes de adoptar esta implementación. [Documentación oficial de HeightMapShape3D](https://docs.godotengine.org/en/stable/classes/class_heightmapshape3d.html).

Las máscaras, teselas, transacciones y políticas descritas son diseño propuesto del proyecto, no sistemas completos incluidos por Godot. No se ha ejecutado el laboratorio ni validado rendimiento.

# 09 — Heridas, rescate y comunicación bajo fuego

Estado: especificación de gameplay; no implementada. Autoridad para salud, rescate y señales cuando otros documentos resuman estos sistemas. Las reglas son abstracciones de juego, incluida la acción llamada RCP; no pretenden representar procedimientos ni resultados médicos reales.

Excepción explícita de laboratorio (D180, JUG-012): el usuario puede crear soldados de prueba con vida infinita de ambos bandos. HealthComponent omite pérdida de salud y cambios de estado por daño para esas instancias sanas; los impactos se registran con daño efectivo cero. Supresión, IA y acciones siguen activas. No modifica los perfiles ni concede inmortalidad al médico o soldados normales de una partida; tampoco cura ni revive unidades existentes. Ver `docs/tareas/JUG-012.md` y contratos reales.

## Requisitos y decisiones de interpretación

Requisitos del usuario: quedar abatido según daño; pedir ayuda con los brazos; recibir tratamiento en el lugar o rescate mediante arrastre desde la manija posterior del chaleco; buscar cobertura hasta 50 m; estado crítico reanimable durante cinco segundos (D109: el usuario lo amplió a 20 s); señalar la dirección del atacante desde cobertura bajo supresión y realizar asomos breves.

Decisiones propuestas para implementarlos sin ambigüedad:

- Cinco segundos es el plazo para INICIAR una RCP válida en contacto físico, no para completar la animación ni para emitir una orden a distancia.
- La búsqueda de cobertura usa un radio horizontal de 50 m inclusivo desde la víctima al tomar la decisión. La ruta, el desnivel, el espacio para dos cuerpos y la protección se validan aparte.
- El crítico recibe RCP inmediata en el lugar. Tras estabilizarlo se decide el arrastre. Arrastrarlo primero consumiría casi siempre la ventana.
- Una cobertura inaccesible o situada en un recorrido inaceptablemente peligroso no cuenta como opción utilizable. Se intenta tratar en el lugar si es viable; si tampoco lo es, el rescate queda pendiente con motivo visible.
- Pedir ayuda con el brazo exige consciencia. Un crítico inconsciente se identifica mediante postura e indicador; no gesticula.
- El tratamiento de campo estabiliza. No devuelve automáticamente a un abatido a combatir con toda la salud.
  - *Nota D104 (2026-10-21, a petición del usuario):* el abatido o estabilizado tratado con botiquín se levanta como herido (WOUNDED_MOBILE, 30 de 100, más lento). No recupera toda la salud. El reanimado con RCP sin botiquín sigue estabilizado en el suelo. Ver [DECISIONES](DECISIONES.md).

Estas interpretaciones se registran como propuestas, diferenciadas de los requisitos. Cambiarlas exige actualizar esta especificación y sus pruebas.

## Tres ejes independientes de estado

| Eje | Ejemplos | Dueño |
|---|---|---|
| Salud | Operational, WoundedMobile, Downed, Critical, Stabilized, Dead | HealthComponent |
| Acción | Moving, TakingCover, Peeking, ApproachingCasualty, Dragging, Treating, PerformingCPR | ActionController |
| Condición táctica | Supresión, amenaza recordada, cobertura, reserva | Perception / táctica |

La animación deriva de los tres ejes. Dead es terminal. Downed, Critical y Stabilized no pueden caminar, disparar ni construir. WoundedMobile conserva movilidad limitada. La supresión sigue existiendo mientras alguien está herido, pero no habilita acciones incompatibles.

## Daño y transición de salud

DamageResolver calcula una vez el daño efectivo con perfil de arma, zona de impacto, protección y exposición a la explosión. HealthComponent es la única autoridad que cambia salud. La selección de gravedad usa perfiles y umbrales configurables; mostrar el cálculo en debug. No tirar una moneda cada frame.

| Resultado del daño | Estado | Comportamiento |
|---|---|---|
| Leve o moderado | WoundedMobile | Se mueve con penalización y solicita asistencia |
| Incapacitante recuperable | Downed | Inmóvil, consciente si el perfil lo permite, sangrado con plazo configurable |
| Crítico reanimable | Critical | Inconsciente; ventana inicial de 20 s (D109; antes 5 s) |
| Fatal por perfil de daño | Dead | Sin rescate ni reanimación |
| Tratamiento exitoso de Downed o Critical | Stabilized | No sangra; espera evacuación, sigue vulnerable a daño nuevo |

Un impacto en cabeza o explosión cercana puede entrar en Critical según daño efectivo; no todos esos eventos producen idéntico resultado. La propuesta inicial admite muerte directa solo por un perfil explícitamente fatal. Registrar por qué un caso fue fatal y otro reanimable. La clasificación de zonas y severidad es de gameplay.

Para el laboratorio: sangrado Downed de 30 s, tratamiento de 4 s, RCP de 3 s (D115: 8 s, para que se aprecie) y un intento de RCP por episodio. Son valores de ajuste propuestos; 50 m y la ventana del crítico (5 s, ampliada a 20 s por D109) son valores solicitados por el usuario. D109: con amenazas conocidas, un herido al descubierto se arrastra siempre a una cobertura alcanzable a tiempo. Nuevos daños pueden empeorar el estado y nunca reinician gratuitamente un plazo. No recuperar salud por iniciar o cancelar una acción.

Agotar el plazo Downed sin terminar tratamiento produce Dead; no regala una nueva ventana crítica. El tratamiento común debe completarse estrictamente antes del vencimiento. Un daño posterior nunca mejora el estado actual: un impacto leve no convierte un Critical en WoundedMobile. Un perfil fatal durante RCP produce Dead y cancela la acción; otros daños aplican la política configurada de interrupción sin reiniciar el episodio.

## Contrato temporal de RCP

Al entrar en Critical guardar critical_started_tick y critical_deadline_tick. A 60 ticks/s la ventana equivale a 300 ticks. El reloj es el de simulación: pausa detiene los plazos y velocidad de juego los afecta por igual. No usar tiempo de pared ni depender de la frecuencia reducida de decisiones de IA.

Inicio válido: víctima Critical, tick actual estrictamente menor que el límite, reserva exclusiva obtenida, rescatista consciente y capaz, contacto físico alcanzable, espacio de interacción y equipo requerido por el perfil. La propuesta de RCP no consume botiquín; el tratamiento común sí consume una carga. Son reglas de balance.

Iniciar correctamente cambia la fase del episodio a CPRActive y fija un final de acción. El límite original se conserva; el plazo activo de la acción permite terminar después del quinto segundo. RCP completada produce Stabilized. Si no comenzó antes del límite, el estado pasa a Dead. Llegar exactamente al límite es tarde.

Una interrupción antes del límite original consume el intento y deja al crítico esperando su muerte al vencer ese límite. Después del límite produce muerte inmediata. No hay reinicio ni cadena de cancelaciones para mantenerlo vivo. Un segundo episodio solo nace de daño nuevo sobre alguien que ya había sido estabilizado; cada episodio tiene ID distinto.

Orden de resolución por tick: daños pendientes ordenados de forma estable → incapacidad y vencimientos → validación de inicios/cancelaciones → progreso y finalización de acciones → eventos de presentación. Una muerte o incapacidad del rescatista en el mismo tick invalida su tratamiento. Esto ordena reglas; no promete determinismo de toda la física.

La IA recibe el evento de abatimiento de inmediato cuando lo percibe o recibe una comunicación válida. Evalúa si puede llegar dentro del plazo; no reserva una víctima crítica desde una distancia absurda bloqueando a un compañero cercano. Si nadie llega, mostrar el motivo. El HUD usa el mismo plazo autoritativo.

## Tratamiento y petición de ayuda

Downed consciente eleva un brazo o hace un movimiento corto, con variación de intervalo y prioridad baja en animación. Se inhibe durante arrastre, tratamiento o pérdida de consciencia. Su petición genera un estímulo local o comunicación válida, no conocimiento instantáneo para toda la facción. No necesita esperar el final del gesto para que lo perciban.

Treating exige proximidad, reserva, consumible disponible y postura válida. Reservar el consumible al comenzar; consumirlo al completar con un ID de transacción. Cancelar libera la reserva sin curar. Recursos infinitos, duplicados o cambios de estado por un evento de animación están prohibidos.

Un soldado ordinario puede asistir; el médico tiene parámetros mejores y mayor capacidad de consumibles, sin condiciones de inmortalidad. Si falta botiquín, la IA solicita abastecimiento o evacuación y lo explica.

## Selección de rescatista y destino

RescueCoordinator coordina trabajos por escuadrón y coopera con otros escuadrones cercanos. No otorga a sus soldados percepción global. Deduplicar avisos de la misma víctima por casualty_id + episode_id.

1. Detectar/recibir aviso y clasificar urgencia con información disponible.
2. Evaluar candidatos capaces: distancia por ruta, ETA, exposición conocida, suministros, orden actual y otro trabajo asignado.
3. Reservar víctima y rol del rescatista de manera atómica; máximo un asistente principal. Asignar apoyo a otro soldado si hay disponibilidad.
4. Para Critical: acercarse e intentar RCP en el lugar si el plazo lo permite.
5. Para Downed: si la víctima ya está protegida, tratar allí. Si está descubierta, consultar candidatos dentro de 50 m.
6. Filtrar cobertura por amenaza conocida, suelo/planta correcta, espacio de tratamiento, accesibilidad para la pareja y vigencia geométrica. Elegir según protección, coste del arrastre y exposición de la ruta; no simplemente la más cercana.
7. Si existe una opción viable y el tiempo estimado de arrastre más tratamiento cabe antes del sangrado con margen, arrastrar y tratar. Si el plazo no alcanza, tratar primero en el lugar y después evacuar.
8. Si no existe opción viable dentro del radio, tratar en el lugar cuando sea ejecutable. No ampliar el radio silenciosamente.
9. Ante fuego o bloqueo que haga inviable la acción, buscar apoyo o dejar pendiente con reintento espaciado y causa visible. Nunca acercar infinitos rescatistas en cadena.

Riesgo se calcula con amenazas conocidas, supresión, trayectos observados y peligros locales; nunca leyendo enemigos ocultos. Una orden explícita puede aceptar mayor riesgo, pero no elimina restricciones de geometría, capacidad o tiempo.

La primera implementación usa el mismo escuadrón. La reasignación entre escuadrones entra tras validar reservas y prioridad. Usar desempate estable por ID e histéresis para impedir que dos rescatistas intercambien tareas continuamente.

**Política de rescate por escuadrón (D121).** El jugador elige en el panel de cada escuadrón si la respuesta propia es **automática (prudente)** o **manual**. Prudente: van compañeros del mismo escuadrón (si en él no queda nadie capaz, coopera otro escuadrón que no esté en manual), no suprimidos, y si una amenaza conocida por el candidato ve al herido, solo si otro compañero puede cubrirlo con fuego; si no, queda pendiente con la causa visible (punto 9). Manual: no hay respuesta propia; se avisa una vez por episodio y el minimapa marca al herido en naranja (D122). La orden del jugador no depende de la política. La política «inmediata» (cualquiera del bando, también suprimido: D102) queda solo para pruebas de la mecánica.

## Arrastre desde el chaleco

El modelo expone un punto de interacción DragHandle en la espalda. El rescatista se aproxima por una posición compatible, orienta al herido con un movimiento controlado, toma la manija y retrocede arrastrándolo. Las manos se alinean visualmente con ese punto; primero animaciones simples, después ajuste de pose si hace falta.

DraggingConstraint es una relación temporal entre IDs, no un contenedor. La víctima sigue en WORLD y conserva ID, salud y posición real. Solo el controlador de arrastre escribe su movimiento mientras la relación esté activa; desactivar su locomoción propia.

Usar movimiento cinemático con barridos para ambos cuerpos y volumen conservador de pareja. No confiar en que una ruta válida para un soldado quepa con la víctima. En la primera versión solo suelo y puertas suficientemente anchas; escaleras, trepar y paso por escombros altos se rechazan con motivo.

El agarre no teletransporta al herido ni permite atravesar una pared. Interrumpir por bloqueo, muerte/incapacidad del ayudante, pérdida del asa o nueva orden deja ambos cuerpos en la última posición válida. Deshabilitar solo la colisión mutua necesaria; conservar colisión con mundo y restaurar máscaras al soltar.

Sin ragdoll como autoridad de movimiento en M4. Una animación provisional debe demostrar el traslado físico y el agarre posterior, aunque no tenga calidad final. No aceptar una víctima que solo desaparece y reaparece en cobertura.

*Nota D104:* el caído vivo usa la pose tendida de la animación de caída, sujeta a su nodo. El ragdoll queda solo para la muerte directa, porque simula en el mundo y no sigue al arrastrado.

## Supresión, señales y asomos

Un soldado bajo supresión y en cobertura puede comunicar un sector enemigo conocido. Diferenciar gesto de señalar enemigo, gesto de pedir ayuda y señal de avanzar.

TacticalSignal contiene emisor, tipo, posición/sector estimado, precisión, confianza, observed_tick, caducidad y source_observation_id. Señalar un disparo solo oído indica una dirección aproximada; nunca identifica automáticamente un enemigo oculto.

El gesto transmite información solo a compañeros capaces de verlo por distancia/orientación/oclusión. Comunicación por radio, cuando exista, será otro canal con sus propias reglas. Evitar tormentas de mensajes: deduplicar observaciones y aplicar cooldown. Mostrar receptor, canal y motivo de rechazo en debug.

El gesto usa una pose compatible con cobertura y no fuerza a levantar el cuerpo para completar una animación. En la primera versión emitir una vez al entrar en la acción; no depender de un callback de animación para crear inteligencia.

El asomo es una secuencia: validar slot y volumen corporal → reservar → orientar → asomar → ráfaga breve si hay blanco válido → volver. Cancelar si pierde cobertura, se incapacita o aparece peligro urgente. No disparar desde detrás de una pared usando un origen de bala adelantado artificialmente.

Propuesta de balance: supresión moderada admite asomos breves con intervalos variables; supresión extrema prioriza permanecer protegido. Evitar que todos asomen sincronizados: el escuadrón reserva turnos de apoyo. Variación usa generador con semilla para reproducir decisiones del laboratorio. No prometer una cadencia rígida bajo cualquier peligro.

## Datos, eventos y persistencia

Extender DamageEvent con tick, hit_zone, severity_profile_id y effective_amount. Conservar amount original cuando haga falta auditar protección. Todos son contratos del proyecto, no APIs de Godot.

HealthState: state, conscious, episode_id, bleed_deadline_tick?, critical_started_tick?, critical_deadline_tick?, cpr_phase, cpr_attempt_used, cpr_action_end_tick?, treatment_progress.
RescueJob: job_id, episode_id, casualty_id, rescuer_id?, support_ids[], phase, destination_id?, geometry_revision?, claim_expiry_tick, failure_reason.
DragRelation: rescuer_id, casualty_id, grip_anchor_id, last_valid_transforms.
Eventos: CasualtyDetected, HealthStateChanged, RescueClaimed, RescuePhaseChanged, TacticalSignalEmitted, RescueFailed.

Guardar fase, plazos, intento consumido, progreso, reservas de material y relación entre IDs al final del tick. Al cargar, mantener la simulación pausada hasta reconstruir dependencias; revalidar interacción/ruta sin regalar tiempo. Si no puede restaurarse una RCP, aplicar la política de interrupción. No guardar solo un nombre de animación.

## Escenas y casos de aceptación

Lab_casualty: suelo plano, coberturas configurables, emisor de daño controlado, relojes visibles, dos escuadrones y registro exportable. Lab_suppression_signals: pared, esquinas, amenaza visible/oculta y observadores con/sin visión del gesto.

| ID | Escenario | Resultado exigido |
|---|---|---|
| MED-01 | Daño leve, incapacitante, crítico y fatal | Cuatro resultados configurados; daño duplicado no reaplica |
| MED-02 | Critical sin asistencia | Muere al tick límite; no antes |
| MED-03 | Inicio RCP a tick límite − 1 / exacto / + 1 | Solo el primero es válido |
| MED-04 | RCP empieza válida y acaba después del límite | Se estabiliza exactamente una vez |
| MED-05 | Cancelación o rescatista abatido durante RCP | Sigue política de intento/plazo; no resurrección ni extensión |
| MED-06 | Cobertura a 49,9 / 50 / 50,1 m | Las dos primeras candidatas entran; tercera queda fuera |
| MED-07 | Pared cercana inaccesible o en otra planta | Se descarta; motivo visible |
| MED-08 | Sin cobertura / víctima ya protegida | Trata en el lugar si es viable |
| MED-09 | Dos ayudantes reclaman a la vez | Una sola reserva y un solo consumo |
| MED-10 | Puerta estrecha, bloqueo o muerte durante arrastre | Se detiene sin atraviesos, duplicación ni locomoción doble |
| MED-11 | Cobertura destruida durante rescate | Invalida destino y reevalúa con plazos originales |
| MED-12 | Pausar / guardar y cargar durante RCP o arrastre | Conserva IDs, tiempos, intento y transacciones |
| MED-13 | Arrastre agotaría sangrado | Prioriza tratamiento in situ o explica imposibilidad |
| MED-14 | Falta botiquín; cancelar y repetir tratamiento | No cura gratis ni duplica consumibles |
| MED-15 | Vence sangrado mientras termina tratamiento; nuevo daño durante RCP | Vencimiento/daño se resuelve primero; nunca mejora gravedad por recibir otro impacto |
| SIG-01 | Atacante solo oído | Comunica sector incierto, nunca posición oculta exacta |
| SIG-02 | Compañero ve gesto / está tras pared | Solo observador válido recibe comunicación visual |
| SIG-03 | Supresión moderada/extrema; pared destruida al asomar | Respeta política; cancela asomo inválido |
| SIG-04 | Herido inconsciente o arrastrado | No reproduce gesto de ayuda incompatible |

Estas pruebas se ejecutarán al implementar el módulo; escribirlas aquí no las convierte en aprobadas.

## Ideas adicionales con prioridad

| Propuesta | Valor | Momento |
|---|---|---|
| Compañero cubre al rescatista | Hace visible la cooperación; usa roles y fuego existentes | M4 básico, sin munición infinita |
| Humo para rescate | Permite proteger un traslado expuesto | Después de M4; volumen lógico afecta visión de ambos bandos |
| Evacuar a tienda médica y luego helicóptero | Conecta bajas, base y transporte; evita curación total instantánea | Integración M7–M8 |
| Heridas persistentes y descanso en campaña | Da valor a recuperar veteranos | Futuro pospuesto; M9 actual amplía el mapa de escaramuza |
| Relevo cuando el ayudante queda incapacitado | Rescate creíble sin duplicar reservas | Tras M4 básico |
| Ceder una esquina y turnarse para cubrir | Evita congestión y hace legible el escuadrón | M3 avanzado |

Son propuestas, no requisitos añadidos automáticamente a la primera entrega. Humo no bloquea balas por defecto; máscara visual y oclusión lógica deben concordar. No tratar al médico como invisible a la IA enemiga.

## Evacuación en vehículo (D577, D578, JUG-298)

El jugador la pide con el botón del vehículo que la admite (hoy, el Bradley). Junta a los heridos propios a menos de 40 m del pie de la rampa. El crítico recibe antes la RCP; el abatido y el estabilizado van arrastrados, con los mismos plazos de este documento; al que no llegaría vivo se lo trata en el lugar. A bordo sigue corriendo el sangrado y atiende una persona de a un herido. No crea curación nueva: usa las mismas acciones, con el botiquín del vehículo.

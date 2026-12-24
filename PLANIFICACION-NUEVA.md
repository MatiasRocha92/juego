# Planificación nueva — jugabilidad y física antes que gráficos

Fecha: 26/10/2026. Estado: **aprobada por el usuario el 26/10/2026** con dos cambios:

- la destrucción va después de la IA, las animaciones y la jugabilidad;
- el CQB tiene dos niveles: uno básico para la tropa común y otro avanzado para fuerzas especiales.

Decisiones registradas: D164–D168 en `docs/DECISIONES.md`.

Revisado el mismo día tras una revisión crítica (§10). Cambios:

- la base de pruebas actual no está aprobada;
- las fases se parten en tarjetas pequeñas;
- la casa empieza con una planta;
- la tropa común es competente;
- la aceptación del CQB es por métricas;
- la destrucción queda como hipótesis de laboratorio;
- se corrigen dos afirmaciones técnicas.

Encargo del usuario:

- centrarse en mecánicas y jugabilidad, con gráficos «suficientes»;
- acciones y física lo bastante reales para atrapar;
- destrucción al estilo Teardown;
- una IA inteligente;
- soldados con inercia y buena física;
- posturas tácticas de tiro, marcha, apuntado, despeje y carrera, al estilo Door Kickers 2 y Ready or Not.

---

## 1. Qué tenemos hoy (comprobado en el repositorio)

### 1.1 Juego en Godot 4.7.2, motor de física Jolt (`project.godot`)

Hay unas 14 700 líneas de GDScript.

**La base de pruebas actual no está aprobada.** ART-011 cerró con 1153/0 y soaks limpios. Después, ART-012 cambió los assets y quedó implementada sin verificar:

- la última suite de esa iteración dio 1159 comprobaciones y 2 fallos: contacto de RCP ART6-02 y centrado de cadera ART2-04;
- hubo una regeneración posterior sin repetir la suite completa.

F0 establece la base vigente.

| Área | Qué existe | Dónde |
|---|---|---|
| Simulación | Reloj a 60 ticks/s, IDs, comandos explícitos, semilla determinista | `game/core` |
| Movimiento | `Locomotion` es el único escritor del movimiento. Navmesh, evitación, desbloqueo, rodeos, carriles (D140), coordinador de tráfico (D142). Hay dos velocidades fijas: 3,5 m/s andando y 6 m/s corriendo | `game/units/locomotion.gd`, `game/ai/traffic_coordinator.gd` |
| Posturas | De pie, rodilla y tendido; asomo y lean; barrido de arma al avanzar (D131) | `posture.gd`, `lean.gd`, `scan_sweep.gd`, `peek_controller.gd` |
| Disparo | `WeaponComponent` con cargador y recarga real, y `FireControl`, que gestiona: <ul><li>tiempo de encare (~0,42 s);</li><li>dispersión por supresión, movimiento y blanco móvil;</li><li>fuego andando dentro de un arco de 70°;</li><li>comprobación de línea y de compañeros.</li></ul> | `game/combat` |
| Daño | `DamageService` y `HealthComponent` como autoridad única. Heridas, sangrado, RCP, arrastre, tratamiento y llamadas de ayuda (doc 09) | `game/combat`, `game/ai/casualty_care.gd` |
| Explosiones | Onda y metralla con línea de tiro (M4-G) | `explosion_service.gd` |
| Percepción | Visión, oído, memoria de amenazas, señales entre soldados. No hay conocimiento global | `perception_service.gd`, `hearing_service.gd`, `threat_memory.gd`, `signal_service.gd` |
| Cobertura | `CoverService` con volúmenes, puntuación, reservas e histéresis | `cover_*.gd` |
| Escuadrón | Saltos por binomios del doc 14 (RTS-032), disciplina de marcha, búsqueda de contacto, fuego y cobertura autónomos desactivables | `bounding_advance.gd`, `squad_controller.gd`, `autonomous_*.gd` |
| Presentación | `SoldierVisual` con animaciones horneadas en Blender (`tools/build_soldiers.py`), un solo `AnimationPlayer` sin capas, fusil como RigidBody, ragdoll solo al morir, recarga animada | `soldier_visual.gd`, `soldier_ragdoll.gd`, `weapon_prop.gd` |
| Laboratorios | `lab_field`, `lab_medical`, `lab_posture` | `content/maps/labs` |

### 1.2 Laboratorio de animación en Unreal 5.8.4

Está en `unreal/AnimationLab` (tarjetas UEA-001…008, doc 15, decisiones D150–D163). Ya tiene caminar y correr retargeteados y una primera caminata armada horneada. UEA-002, UEA-003 y UEA-004 quedaron **pausadas** sin terminar (D165). D151 dejaba sin decidir la migración; D165 la resolvió: el juego sigue en Godot.

### 1.3 Lo que no existe todavía

- Edificios e interiores: no hay casas, puertas ni habitaciones jugables. Es M5.
- Destrucción de ningún tipo, ni modular ni volumétrica.
- Terreno deformable, cráteres y trincheras: planificado en el doc 12, sin implementar.
- Inercia del soldado: el código no tiene aceleración, frenada, giro limitado ni coste por cambiar de dirección.
- Manejo del arma: no hay balanceo, retroceso por disparo con recuperación ni diferencia entre cadera y encarado. El movimiento penaliza la puntería con un factor, no según la velocidad real.
- Capas de animación: piernas y torso no van por separado. Por eso no se puede caminar de lado o hacia atrás apuntando a un sitio.
- Reacciones físicas al impacto y derribo (M4-H), saltar obstáculos (M4-K), granadas (M4-I), cuerpo a cuerpo (M4-L).
- Mando enemigo (M4-F).
- Penetración de balas a través de materiales.
- Fatiga y peso.

---

## 2. El cambio de prioridad y lo que implica

**Regla nueva propuesta: «silueta legible».** El gráfico vale si, desde la cámara RTS y de cerca:

- se lee la postura (de pie, rodilla, tendido, asomado);
- se ve el estado del arma (bajada, preparada, encarada, recargando);
- se ve la dirección del cañón y de la mirada;
- se ve el estado físico (herido, cojeando, derribado, arrastrado).

Dedos, texturas, sombreado fino y retoques de pose que no cambian esa lectura quedan **congelados**.

Lo que se congela:

- **Pulido gráfico de ART-012 y del agarre fino.** El agarre actual (D149) basta para una lectura de silueta.
- **El laboratorio de Unreal.** Ver §3.

Lo que pasa al primer plano:

1. sensación del soldado (inercia, manejo del arma, posturas tácticas);
2. combate en interiores (CQB);
3. IA;
4. después, la destrucción del entorno (D166).

---

## 3. Godot o Unreal (decidido: Godot, D165)

La migración a Unreal se estaba evaluando **por la animación**. Con la prioridad nueva, esa ventaja pesa menos. **Decisión (D165): quedarse en Godot y pausar el laboratorio de Unreal**, conservando el doc 15 como referencia de técnicas. La tabla recoge los motivos.

| Criterio | Godot (actual) | Unreal 5.8 |
|---|---|---|
| Lo ya hecho | Toda la IA, la simulación, el daño, la cobertura y la suite de pruebas | Solo clips de laboratorio; habría que reescribir unas 14 700 líneas en C++ o Blueprints |
| Destrucción tipo Teardown | Sistema propio de vóxeles (§5) sobre Jolt | Chaos rompe mallas **prefracturadas**, que no es lo que hace Teardown. Para vóxeles también habría que hacer un sistema propio |
| Animación | Peor de serie, pero suficiente con capas, IK y modificadores procedurales (§4.3) | Mejor (Motion Matching, Control Rig), pero eso es justo lo que pasa a segundo plano |
| Cientos de soldados en RTS | Hay que medir; GDScript puede quedarse corto en IA masiva, y hay salida a C# o GDExtension en módulos calientes | Sin medir. No se da por demostrada una ventaja general de rendimiento: la medición del doc 15, paso 7, no se hizo |
| Iteración | Rápida y ligera | Lenta y pesada (editor, builds, hornear clips) |

**Uso opcional de Unreal como herramienta de creación:** hornear explosiones y humo de Niagara a secuencias de texturas (flipbooks, con Niagara Baker) para reproducirlas en Godot. Eso exige preparar su reproducción y materiales en Godot; Niagara no corre dentro del juego. El daño de la explosión y el volumen de humo que tapa la visión se siguen calculando en Godot, con independencia del efecto visual.

Riesgo de quedarse en Godot: el rendimiento con muchos soldados y mucha destrucción. Mitigación:

- presupuestos y medición en cada fase (§7, F0). Medido en JUG-002: 100 soldados van a 16,1 ms/paso sin dibujado y a 25,6 ms con dibujado (≈ 39 cuadros/s). El presupuesto total (100 soldados a 60 cuadros/s con dibujado antes de M8), el tope por tarjeta y el acumulado, y la tarjeta de optimización obligatoria antes de F5 están en `docs/tareas/JUG-002.md`;
- si un módulo concreto no da la talla (mallado de vóxeles, percepción), pasarlo a C# o a GDExtension con una necesidad documentada, como pide AGENTS.

---

## 4. Soldados: física, inercia y posturas tácticas

Referencias: Door Kickers 2 y Ready or Not. Se toman las ideas de juego, no assets.

### 4.1 Inercia y cuerpo (modificar `locomotion.gd`)

Hoy la velocidad salta de 0 a 3,5 o 6 m/s en un tick. Propuesta: un **modelo cinemático con estado** dentro de `Locomotion`, que sigue siendo el único escritor del movimiento.

- **Aceleración y frenada por modo**, aproximadas y a calibrar en el laboratorio:

  | Modo | Velocidad | Aceleración | Frenada |
  |---|---|---|---|
  | Andar | 1,4 m/s | 4 m/s² | 6 m/s² |
  | Andar táctico | 1,0–1,4 m/s | — | — |
  | Correr | 3,5 m/s | — | — |
  | Esprintar | 6 m/s | 3 m/s² | 5 m/s² |

  Hoy toda marcha va a 3,5 m/s, que es más un trote que un paso: andar y andar táctico serían modos nuevos, más lentos.

  La frenada se planifica para llegar exacto a la cobertura (`PRECISE_ARRIVE_DISTANCE`).
- **Giro limitado.** Hay una velocidad angular máxima del cuerpo distinta por modo (el esprint gira poco). Un giro brusco obliga a frenar; un cambio de 180° esprintando cuesta tiempo real.
- **Cambios de postura con coste.** De pie a rodilla, a tendido y vuelta: cada cambio tiene una duración, durante la cual no se dispara ni se esprinta. Tirarse al suelo corriendo es más rápido que acostarse con calma, pero deja peor apuntado.
- **Peso y fatiga.** La carga (arma, munición, herido arrastrado) baja velocidad y aceleración. La fatiga sube al esprintar y baja al descansar, y empeora el balanceo y la recuperación del retroceso (táctica T19 del doc 14).
- **Choques.** Hoy los soldados se empujan por evitación. Hay que añadir contacto físico ligero con la capa de Jolt: no atravesar, empujar poco y frenar al chocar. La posición lógica sigue siendo la de `Locomotion`.
- **Pruebas.** Medir:
  - distancia de frenada;
  - tiempo de 0 a esprint;
  - giro máximo por segundo;
  - que la llegada a cobertura sigue siendo exacta;
  - que los soaks siguen sin bloqueos.

### 4.2 Manejo del arma (modificar `fire_control.gd` y `weapon_component.gd`)

- **Estados del arma**, con un eje propio, separado de postura y acción:
  - **Colgada / patrulla.** Sin apuntar; carrera rápida.
  - **Bajada (low ready).** Cañón a unos 45° hacia el suelo, visión libre; se encara en ~0,3 s. Es el estado para mover en grupo sin barrer a los compañeros.
  - **Alta (high ready).** Cañón arriba; para escaleras y para pasar entre compañeros.
  - **Recogida (compressed).** Arma pegada al pecho para pasillos y puertas estrechas. El cañón no asoma por la esquina antes que el soldado.
  - **Encarada.** Apuntando por el visor. Lenta para moverse.

  Cada estado tiene tiempo de transición, velocidad máxima de movimiento y precisión. Avance JUG-008–010: guardia, disponibilidad, topes físicos, dispersión y asentamiento. JUG-013/014 demuestran COMPRESSED, clips propios y volumen medido. JUG-015 lleva la regla al campo principal y los demás escenarios de Lab, con piezas/fases medidas, asomo y recarga que espera/busca orientación libre sin conceder munición. Los ensayos declaran sus ayudas; el campo principal mantiene todas las IA juntas. JUG-016 añade recogida tendida y dos recorridos de apoyo recogidos por bando, preflight de cuerpo/fusil, timeout de incorporación y fases sincronizadas con el reloj. Quedan recarga por capas en marcha, refinamiento de cuerpos/clips normales anteriores y resto del apartado; F1-4 completo sigue abierto. Coste de 100 efectivos activos se registra por separado, sin declarar alcanzados 60 FPS gráficos. Ver ESTADO y tarjetas.
- **Balanceo (sway)** proporcional a la velocidad real, la fatiga, la supresión y la postura (tendido es más estable). Sustituye a los factores fijos (`WALK_FIRE_SPREAD_FACTOR`).
- **Retroceso por disparo** con recuperación en el tiempo. Las ráfagas largas se abren; el tiro a tiro es preciso. Hay perfiles por arma (AK-74 y AK-24).
- **Tiempo de asentarse:** tras parar o girar, la precisión tarda en volver.
- **Recarga táctica y de emergencia** (táctica T17): cambiar con munición restante conserva el cargador a medias. La recarga en movimiento necesita capas de animación (§4.3).
- **Cambio a arma secundaria** cuando el cargador se vacía a corta distancia. Es una propuesta: pide pistola y su animación.

### 4.3 Capas de animación (modificar `soldier_visual.gd`)

Lo que piden Door Kickers 2 y Ready or Not, caminar en una dirección mirando y apuntando a otra, necesita **piernas y torso separados**. Se añade un `AnimationTree` que controla mezclas y transiciones. El `AnimationTree` trabaja junto con el `AnimationPlayer`, que sigue guardando los clips; no se elimina:

- **Capa inferior (piernas).** Locomoción en 8 direcciones con espacio de mezcla por velocidad y dirección relativa al torso: avanzar, retroceder, desplazarse de lado, girar en el sitio. La cadencia del paso sale de la velocidad real, que ya se empareja hoy.
- **Capa superior (torso y brazos).** El estado del arma (§4.2) y las acciones: recargar, lanzar, hacer señas, tratar. Se mezcla con filtro de huesos desde la columna hacia arriba.
- **Apuntado procedural.** La rotación de la columna y la cabeza hacia el punto de mira (aim offset) se aplica por código sobre el esqueleto, para que el cañón pase de verdad por la línea de tiro de `FireControl`.
- **IK de manos** sobre los contactos del arma (ya horneados, D149) y **IK de pies** al terreno y a las escaleras.

  Antes de escribir código hay que verificar en la documentación de Godot 4.7 qué modificadores de esqueleto ofrece la versión fijada (`SkeletonModifier3D` y sus IK, `LookAtModifier3D`). No hay que suponer APIs.
- **Inclinación procedural** del cuerpo en las aceleraciones y en las curvas. Sale gratis del modelo del §4.1 y da sensación de masa.
- **Clips nuevos**, horneados con la misma herramienta de Blender. Cuentan solo los que cambian la silueta:
  - andar táctico (rodillas flexionadas, pasos cortos, arma estable);
  - andar de lado y hacia atrás encarado;
  - correr con el arma bajada;
  - esprint con el arma cruzada;
  - frenada;
  - derribo y levantarse;
  - saltar un muro bajo;
  - patada a puerta.
- **Prueba de aceptación:** un soldado se desplaza de lado 5 m manteniendo el cañón sobre un blanco fijo, con un error de puntería medido menor que un umbral, mientras las piernas reproducen el paso lateral.

### 4.4 Reacciones físicas (M4-H, ya en roadmap; se adelanta)

- **Impacto.** Sacudida parcial con huesos físicos mezclados sobre la animación (`PhysicalBoneSimulator3D` con influencia parcial; verificar API). Si el impacto es fuerte, trastabilla.
- **Derribo por onda o golpe.** Ragdoll completo, se levanta tambaleándose y puede soltar el arma (doc 13, mecánicas 2 y 3).
- **Regla de AGENTS que se mantiene:** el cuerpo físico nunca mueve la posición lógica a través de geometría. Tras el ragdoll, `Locomotion` recoloca al soldado en un punto válido del navmesh.

---

## 5. Destrucción al estilo Teardown

**Aprobada en su diseño, pero pospuesta (D166).** Se implementa después de dejar bien la IA, las animaciones del soldado y la jugabilidad: fase F8 del §7. Hasta entonces, la casa de F4 es estática. Su grafo de habitaciones y puertas debe poder recalcularse, para que la destrucción lo invalide después sin rehacerlo.

### 5.1 Qué hace Teardown y qué tomamos

Teardown representa el mundo con vóxeles de unos 10 cm. Cualquier impacto quita vóxeles. Las piezas que quedan sin apoyo se separan y caen como cuerpos rígidos. Los materiales tienen resistencia distinta: madera, ladrillo, hormigón, metal, vidrio.

Para un RTS con un mapa grande no se puede vóxelizar el mundo entero. Propuesta:

- **Solo lo construido es volumétrico:** edificios, muros, búnkeres, vallas, coches.
- El terreno sigue siendo un heightmap deformable (doc 12: cráteres y trincheras).
- La vegetación usa estados (intacta, rota, quemada).

### 5.2 Diseño propuesto (`DestructionService` y `VoxelStructure`, nombres provisionales)

**Todo este apartado es una hipótesis que el laboratorio debe confirmar o descartar antes de fijarse como solución.**

- **Rejilla por estructura**, por ejemplo de 20–25 cm, más gruesa que Teardown para caber en el presupuesto de un RTS. Cada vóxel guarda su material.

  Límite conocido: una rejilla así no representa agujeros menores que su celda (un balazo). Habría que resolverlo con daño acumulado por vóxel, marcas o una rejilla más fina en paredes delgadas. El laboratorio compara opciones.
- La estructura se parte en **trozos (chunks)** de 16×16×16 vóxeles. Cada trozo tiene:
  - su malla con caras fusionadas (greedy meshing);
  - su colisión simplificada (cajas fusionadas o malla cóncava estática).
- **El daño** usa el mismo `DamageService` que balas y explosiones. Cada perfil arranca una forma con un radio y una fuerza; el material resiste:
  - una bala de fusil hace un agujero pequeño en madera o placa y nada en hormigón;
  - una explosión abre una brecha;
  - un tanque atraviesa los módulos frágiles.
- **Integridad estructural.** Tras cada cambio se hace un relleno por conectividad desde los anclajes (vóxeles apoyados en el suelo). Las islas sin apoyo se convierten en `RigidBody3D` de escombro con Jolt.

  La conectividad solo dice qué está unido, no cuánto peso soporta: una losa entera colgando de un vóxel seguiría en pie. El laboratorio decide si basta con conectividad más una regla simple (por ejemplo, un límite de vóxeles colgados por apoyo) o hace falta algo de carga.
- **Escombros con presupuesto.** Al quedarse quietos (unos 2 s), los trozos grandes se vuelven estáticos: son **escombro táctico**, cobertura nueva y obstáculo de navegación. Los pequeños se desvanecen. Así se cumple el doc 04: no cientos de trozos móviles para siempre.
- **La transacción del doc 04 se mantiene:**
  1. daño;
  2. revisión de la estructura;
  3. invalidar cobertura y reservas;
  4. rehacer el navmesh de esa tesela;
  5. reevaluar rutas;
  6. escombros;
  7. delta persistente.

  El mallado y el rebake del navmesh corren en hilos de trabajo sobre una **instantánea** y se aplican en el hilo principal, como pide AGENTS.
- **Penetración de balas.** No sale sola de tener materiales. Necesita su propio modelo:
  - espesor atravesado por material;
  - pérdida de energía y desvío;
  - umbral por calibre;
  - integración con `LineOfFire` y `DamageService`.

  Puede hacerse antes que la destrucción, con paredes de material declarado (disparar a través de una pared fina, Ready or Not). Se decide en su tarjeta.
- **Fuego.** Queda como propuesta posterior, porque complica el presupuesto.

### 5.3 Contradicciones con documentos vigentes

Hay que resolverlas al aprobar:

- El **doc 01** pospone la «fractura arbitraria de cualquier malla» y la «simulación estructural completa».
- El **doc 04** fija la destrucción modular con estados intacto, dañado y destruido.

Propuesta: la destrucción volumétrica **sustituye** a la modular para estructuras. La simulación estructural queda en «conectividad», no en cálculo de cargas. Al aprobarse (D166) se actualizan los docs 01 y 04.

### 5.4 Riesgo principal y cómo medirlo

El riesgo principal es el rendimiento: mallado, colisión y navmesh tras muchas explosiones.

Laboratorio con una casa de dos plantas, unos 200 000 vóxeles. Hay que medir:

- milisegundos por remallado de un trozo;
- tiempo de rebake del navmesh por tesela;
- fotogramas con 20 explosiones seguidas (la prueba de las 20 destrucciones del doc 04).

Si GDScript no da la talla, el mallado es el candidato a pasar a C# o a GDExtension.

---

## 6. IA más inteligente

### 6.1 Lo que se conserva

Se conserva la arquitectura actual:

- servicios con una responsabilidad;
- reservas;
- arbitraje del doc 03 (incapacidad → peligro → orden forzada → táctica);
- percepción sin conocimiento global.

Funciona y tiene pruebas. No se reescribe.

### 6.2 Lo que se añade

- **Decisión individual por utilidad.** Hoy cada comportamiento autónomo decide por su cuenta (fuego, cobertura, asomo, rescate) con reglas fijas. Propuesta: una capa común que puntúa las acciones posibles, por ejemplo:
  - disparar, suprimir o cambiar de cobertura;
  - recargar ahora o esperar;
  - lanzar granada;
  - flanquear;
  - retirarse;
  - ayudar a un herido.

  Las consideraciones son explícitas: amenaza, munición, supresión, distancia, órdenes y moral. Debe haber depuración visible: por qué eligió eso. Así la conducta prudente sigue siendo desactivable por escuadrón (memoria de control del jugador).
- **Mapas de influencia.** Mapa de amenaza (desde dónde me pueden ver o disparar, según lo *conocido*) y mapa de visibilidad. Rutas de flanqueo que pagan por cruzar zonas batidas. Hoy la ruta es la más corta del navmesh.
- **Reacción humana, no robótica.** Tiempo de reacción al ver un enemigo (con sorpresa y supresión), errores de primer disparo y miedo. Hace la IA creíble y deja jugar al jugador.
- **Moral y rendición** (doc 13, mecánica 11). Las bajas cercanas, la supresión sostenida y el aislamiento bajan la moral, que lleva a retirada o rendición.
- **Mando enemigo (M4-F).** Defender, observar presión, asignar reserva, contraatacar y retirarse (doc 03 §6), con su propia fotografía de inteligencia.
- **IA de interiores (CQB).** Ver §6.3.

### 6.3 Combate en interiores al estilo Door Kickers 2 y Ready or Not

Depende de una casa jugable con habitaciones, puertas y escaleras (F4). La destrucción no hace falta.

**Dos niveles (D167):**

- **Tropa común: CQB básico (F5).**
  - Abre o patea la puerta.
  - Lanza granada de fragmentación antes de entrar si tiene y lo permite la orden.
  - Entra por binomios: cada uno hacia una esquina opuesta, sin quedarse en el umbral.
  - Mira los sectores de la habitación y avanza a la siguiente.
  - Cumple las órdenes con competencia. Frente a las fuerzas especiales se diferencia en tres cosas: dispone de menos técnicas, se coordina peor (menos sincronía en la entrada) y reacciona algo más lento. No se equivoca a propósito.
  - No usa formación de cuatro en la puerta, ni aturdidoras, ni planes con códigos.
- **Fuerzas especiales: CQB avanzado (F7).** Todo lo que sigue en esta sección:
  - formación de cuatro en la puerta;
  - entradas en cruz o en gancho;
  - cortar la tarta;
  - aturdidoras y brechas;
  - entrada dinámica o lenta;
  - códigos de espera.

  Destacan por preparación, coordinación y ejecución: reparto de sectores, entrada sincronizada y transiciones de arma más rápidas. Las restricciones físicas son las mismas: misma inercia, mismas colisiones, mismo cuerpo.

La diferencia se expresa como **datos de doctrina del escuadrón**: un recurso inmutable con las tácticas permitidas y los tiempos y precisiones. No son dos sistemas. Un escuadrón común no puede pedir una entrada en cruz; la orden se rechaza y explica la causa, como en el doc 03.

Detalle del nivel avanzado:

- **Grafo del edificio.** Habitaciones, puertas (abierta, cerrada, cerrada con llave, rota), ventanas y escaleras. Cada habitación tiene **esquinas de dominio** y **sectores de tiro**. Se puede generar en parte a partir de los vóxeles y validar con el validador del doc 04.
- **Acciones de puerta.**
  - Las acciones del jugador: abrir, abrir y mirar con espejo o desde el umbral, patear, brecha con escopeta o carga, y granada aturdidora o de fragmentación antes de entrar.
  - El enemigo oye la patada (`HearingService`).
- **Formación en la puerta (stack).** Puestos junto al marco, orden de entrada y quién cubre la retaguardia y la escalera.
- **Entradas.**
  - Por la esquina o por el centro (corner-fed / center-fed).
  - En cruz o en gancho (criss-cross / button hook).
  - Cada entrante toma su esquina de dominio y su sector; no se queda en el umbral («embudo fatal»).
  - Entrada **dinámica** (rápida, tras aturdidora) o **lenta**.
- **Cortar la tarta (slicing the pie).** El soldado gira alrededor del marco o de la esquina descubriendo el ángulo poco a poco, con el arma recogida o encarada. `PeekController` ya hace el asomo; aquí se convierte en un barrido progresivo con puntos de control.
- **Despejado.** «Habitación limpia» solo cuando todos los sectores se han visto (registro de lo visto, no del registro global). Luego, mantener y avanzar a la siguiente.
- **Plan del jugador estilo Door Kickers 2.**
  - Rutas dibujadas con acciones encadenadas (ir, mirar, abrir, lanzar, entrar).
  - **Códigos de espera** («a mi señal A/B/C»).
  - Encaja con los comandos explícitos que ya tenemos.
  - El doc 03 lo advierte: no llamar «limpieza» a mandar cuatro agentes al mismo punto.
- **Defensores enemigos.** Eligen puestos que cubren puertas, emboscan desde el fondo, se repliegan de habitación en habitación y disparan a través de paredes finas cuando oyen (§5.2).

---

## 7. Orden de trabajo propuesto

Cada fase sigue el doc 10: tarjeta con resultado observable, laboratorio primero, pruebas y evidencia.

Las fases son agrupaciones. **Se trabaja por tarjetas pequeñas**, cada una con una sola conducta observable y su prueba. La lista inicial de tarjetas va debajo; las de fases lejanas se detallan al llegar.

| Fase | Tarjetas (una conducta observable cada una) | Dependencias | Criterio de éxito de la fase |
|---|---|---|---|
| **F0 — Base vigente y medida** (hecha: JUG-001, JUG-002) | <ul><li>**F0-1:** suite completa y soaks actuales. Clasificar cada fallo como funcional (se corrige) o pulido congelado de ART-012 (se documenta y se excluye de forma explícita).</li><li>**F0-2:** medir ms por sistema con 30, 100 y 200 soldados.</li></ul> | — | Base con fallos clasificados; tabla de ms por sistema |
| **F1 — Sensación del soldado** | <ul><li>**F1-1:** aceleración, frenada y giro limitado con peso corporal. Medir antes y después; las llegadas a cobertura y el movimiento de grupo siguen funcionando.</li><li>**F1-2:** modos andar, andar táctico, correr y esprintar.</li><li>**F1-3:** coste de los cambios de postura.</li><li>**F1-4:** eje de estado del arma (bajada, alta, recogida, encarada).</li><li>**F1-5:** balanceo por velocidad real.</li><li>**F1-6:** retroceso y recuperación por arma.</li><li>**F1-7:** fatiga y carga.</li></ul> | F0 | Cada tarjeta, con su prueba; soaks sin regresión |
| **F2 — Capas de animación** | <ul><li>**F2-1:** `AnimationTree` piernas/torso sin cambiar la conducta.</li><li>**F2-2:** apuntado procedural.</li><li>**F2-3:** desplazarse apuntando (8 direcciones).</li><li>**F2-4:** recargar andando.</li><li>**F2-5:** IK de pies.</li><li>**F2-6:** clips tácticos (§4.3).</li></ul> | F1-1, F1-4 | Prueba del paso lateral apuntando |
| **F3 — Física del cuerpo** | <ul><li>**F3-1:** sacudida por impacto.</li><li>**F3-2:** derribo y levantarse (M4-H).</li><li>**F3-3:** soltar y recoger el arma.</li><li>**F3-4:** saltar un muro bajo (M4-K).</li><li>**F3-5:** saltar una ventana.</li></ul> | F2-1 | Pruebas del doc 13 para M4-H y M4-K |
| **F4 — Casa estática** | <ul><li>**F4-1:** casa de **una planta y dos habitaciones**, con grafo de habitaciones y puertas.</li><li>**F4-2:** puertas: abrir, patear, cerrada.</li><li>**F4-3:** ventanas para disparar; cobertura interior.</li><li>**F4-4:** ampliar después a más habitaciones y a una segunda planta con escaleras (navegación vertical, visibilidad y contactos entre plantas).</li></ul> | F1-1 | Entrar por puerta, disparar por ventana, ser flanqueado y salir por otra puerta |
| **F5 — CQB básico (tropa común)** | <ul><li>**F5-1:** doctrina como recurso de datos.</li><li>**F5-2:** entrar por binomio a esquinas opuestas.</li><li>**F5-3:** vigilar sectores y dar la habitación por limpia.</li><li>**F5-4:** encadenar habitaciones.</li><li>**F5-5:** granada de mano (M4-I) y lanzarla antes de entrar.</li></ul> | F2, F4 | Métricas CQB (abajo) dentro de umbral en varios escenarios, más un caso de fallo |
| **F6 — IA y mando** | <ul><li>**F6-1:** capa de utilidad con depuración visible, empezando por una sola decisión (cambiar de cobertura).</li><li>**F6-2:** mapa de amenaza conocido.</li><li>**F6-3:** rutas de flanqueo.</li><li>**F6-4:** tiempo de reacción humano.</li><li>**F6-5:** moral.</li><li>**F6-6:** retirada y rendición.</li><li>**F6-7:** defensores de interiores.</li><li>**F6-8:** mando enemigo M4-F, también partido en tarjetas.</li></ul> | F1, F4, F5 | Enemigo que flanquea, se repliega y se rinde sin conocimiento global |
| **F7 — CQB avanzado (fuerzas especiales)** | <ul><li>**F7-1:** formación de cuatro en la puerta.</li><li>**F7-2:** entradas en cruz y en gancho.</li><li>**F7-3:** cortar la tarta.</li><li>**F7-4:** aturdidora.</li><li>**F7-5:** brecha.</li><li>**F7-6:** plan con códigos de espera.</li></ul> | F5, F6 | Métricas CQB mejores que las de la tropa común en varios escenarios |
| **F8 — Destrucción** | <ul><li>**F8-1:** laboratorio de hipótesis (resolución, agujeros pequeños, apoyo, coste).</li><li>Después, tarjetas según lo que el laboratorio decida (§5).</li></ul> | F7 | Prueba de las 20 destrucciones del doc 04; salir por una brecha nueva; ms dentro del presupuesto |
| **WB — Creador de mapas (D282, pedido 18/11/2026)** | <ul><li>Editor al estilo del WorldBuilder de Company of Heroes y del editor de Call to Arms, en intención y no en software: terreno, pintura de suelos, vegetación, edificios, objetivos y zonas, y probar la partida desde el editor.</li><li>Debe servir a los jugadores y a los addons (juego modeable).</li><li>Va **después** de la investigación de destrucción (doc 17), con el modelo de datos del edificio destructible fijado antes que su herramienta de edificios.</li><li>Incrementos WB-1…WB-8 en el doc 18. WB-1 (JUG-094, D283) hecha: terreno, apariciones, guardar, cargar y «Probar». WB-2 (objetos), WB-3 (casas con texturas) y WB-4 (suelo y pasto alto) hechas (D284–D287).</li></ul> | F6; doc 17 | Crear un mapa, guardarlo, cargarlo y jugar en él una partida con IA |
| **Resto de M4** | M4-J (autotorniquete, cojera), M4-L (cuerpo a cuerpo), M4-M (nombres y rangos) | Se intercalan donde encajen | Según el doc 13 |

**Métricas de aceptación del CQB.** Ni el tiempo ni las bajas en una sola semilla demuestran por sí solos un comportamiento mejor. Se mide, en varios escenarios (distribución de habitaciones, defensores, puerta abierta o cerrada) y varias semillas:

- sectores que nadie vigiló, y durante cuánto tiempo;
- tiempo detenido en el umbral y bloqueos en puertas;
- exposición a ángulos no despejados;
- interferencia entre compañeros: cruzar la línea de tiro, chocar, esperar a otro;
- cumplimiento del plan: orden de entrada, puestos tomados, códigos respetados.

Notas:

- Este orden **sustituye** al de cierre de M4 del doc 13 (D168).
- El mando enemigo (F6) sigue yendo después de la granada (F5), como quería ese orden. Usa la rendición que se implementa en la misma fase.

---

## 8. Decisiones aprobadas (26/10/2026)

1. **D164 — Prioridad.** Jugabilidad y física antes que gráficos. Rige la regla de «silueta legible» (§2).
2. **D165 — Motor.** El juego sigue en Godot. El laboratorio de Unreal queda pausado como referencia (§3).
3. **D166 — Destrucción.** Volumétrica por vóxeles solo para estructuras, con integridad por conectividad. Sustituye a la destrucción modular de los docs 01 y 04. Se implementa en F8, después de IA, animación y jugabilidad (§5).
4. **D167 — Soldado y CQB.** Eje propio de estado del arma y animación en capas piernas/torso (§4). El CQB tiene un nivel básico para la tropa común y uno avanzado para fuerzas especiales, por datos de doctrina (§6.3).
5. **D168 — Orden de fases.** Las fases F0–F8 del §7 sustituyen el orden de cierre de M4 del doc 13.
6. **D192 — Reordenación del 28/10/2026.** F1 se cierra con F1-6 (retroceso) y lo ya hecho (JUG-003…017). F1-7 (fatiga y carga) pasa a después de F5. Los defectos de apoyos, cadera y manos de RCP se resuelven en F2 (capas e IK de pies), no rehaciendo clips. Antes de F2, una tarjeta de rendimiento medida también con dibujado. Después, F2 y en seguida F4/F5 (casa y CQB básico).

## 9. Qué no cambia

- `HealthComponent` es la única autoridad de salud.
- Salud, acción, supresión, ubicación y (nuevo) estado del arma son ejes separados.
- Reloj de simulación y lógica reproducible por semilla. No se da por demostrado el determinismo de la física de Jolt: si alguna prueba depende de él, se mide primero.
- Sin conocimiento global.
- La cámara no pausa ni simplifica el combate. Lo que se simplifica lejos de la cámara es solo la presentación: animación y escombros cosméticos. Nunca la simulación.
- Sin multijugador ni planeta completo en estos hitos.
- Sin plugins sin necesidad documentada.

## 10. Revisión crítica del 26/10/2026

Correcciones incorporadas arriba:

1. **La base no estaba aprobada.** ART-012 dejó 2 fallos y una regeneración sin repetir la suite. Lo resuelve F0-1.
2. **Fases demasiado grandes.** Ahora hay tarjetas con una conducta observable cada una (§7).
3. **Casa.** Empieza con una planta y dos habitaciones; la segunda planta y las escaleras vienen después (F4-4).
4. **Tropa común competente.** No es torpe a propósito; menos técnicas, peor coordinación y reacción algo más lenta. Las fuerzas especiales comparten las restricciones físicas.
5. **Aceptación del CQB** por métricas en varios escenarios, no por tiempo y bajas en una semilla.
6. **Destrucción como hipótesis:**
   - resolución y agujeros pequeños;
   - penetración como modelo propio;
   - la conectividad no mide peso.
7. **Afirmaciones técnicas corregidas:**
   - el `AnimationTree` trabaja con el `AnimationPlayer`, no lo sustituye;
   - no se dan por demostrados el determinismo físico ni una ventaja general de rendimiento de Unreal.
8. **Unreal** puede usarse opcionalmente para hornear efectos de Niagara a flipbooks; la simulación de daño y humo sigue en Godot (§3).


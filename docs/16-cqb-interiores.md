# 16 — CQB e interiores: asesoría y plan

Fecha: 29/10/2026.

Origen: el usuario pidió investigar las tácticas de CQB en internet y crear un agente asesor con perfil de operador veterano (`.claude/agents/operador-tactico.md`). Ese agente guía las tácticas; con los demás agentes se decide qué conviene poner en el juego sin romper la jugabilidad.

Consultados:
- **Operador táctico:** doctrina publicada;
- **Ingeniero de rendimiento:** coste de cada propuesta.

Las propuestas no son requisitos hasta que el usuario las apruebe (AGENTS.md).

## Fuentes leídas por el operador

- FM 3-06.11 *Combined Arms Operations in Urban Terrain* (2002):
  - [capítulo 3](https://www.theblackvault.com/documents/fm/fm30611/ch3.pdf) (§3-3, 3-4, 3-12e, 3-21, 3-23, 3-25, 3-28, 3-29);
  - [capítulo 5](https://www.theblackvault.com/documents/fm/fm30611/ch5.pdf) (defensa).
- Battle Drill «Enter Building/Clear Room» de FM 3-21.8 (2007): [PDF](https://boisestate.edu/sps-militaryscience/wp-content/uploads/sites/123/2014/04/building-clearroom.pdf).
- Instructores del LASD (policía), cortar la tarta frente a «button hook»: [Police1](https://www.police1.com/swat/slicing-the-pie-vs-button-hook-for-room-entry). Es criterio profesional, no manual.
- Localizados pero no leídos:
  - ATTP 3-06.11 (2011);
  - MCWP 3-35.3 (USMC);
  - ATP 3-21.8 (2024).

  Sus reglas se dan por iguales a las de los manuales anteriores según fuentes secundarias, sin comprobarlo.

## Ya en el juego (JUG-036 a JUG-039)

- **Asomo:**
  - por el canto, con un cuerpo físico que solo recibe balas en lo que asoma;
  - asomo de solo la cabeza, que mira y no dispara;
  - primero los ojos, luego el arma: si la cabeza ve a alguien, sigue el asomo completo por el mismo canto.
- **Agruparse dentro:** fuera de la vista de los huecos, a ≥ 1,6 m de los marcos (D221).
- **Puestos de abertura (D222):**
  - junto a cada jamba;
  - ocultos desde fuera de frente y en oblicuo hasta 40°;
  - nadie se queda en el hueco.
- **Puertas:** cerradas, se tumban de una patada que se oye a 40 m (D220). Es una diferencia consciente con la doctrina, que la tiene como último recurso, y la decidió el usuario.
- **Control:** las órdenes del jugador cortan el asomo.

## Decidido por el usuario

- «no importa que el hombro cuando se asoma, se asoma rapido, observa y se vuelve a esconder». Que el hombro se vea durante el asomo es aceptable; lo que se exige oculto es el puesto de espera.
- Asomos (D223): «sin enemigos conocidos que asomen la cabeza nada mas, cuando exista una amenaza que asomen un poco de costado inclinandose».
- P-4, P-5 y P-7 quedan para después de mejorar la entrada a los edificios: «primero hagamos que despejen correctamente, no hace falta que sean como operaciones especiales pero que ingresen apuntando y despejando».
- Correcciones del usuario a las propuestas (30/10/2026):
  - **P-4:** «de rodillas o parado es indistinto, deja que la IA eliga cuando hacerlo, para que cada uno haga una pose distinta». No es una regla fija: cada uno elige su postura, con variedad.
  - **P-5:** sin el cambio de canto: «no es recomendable que si le disparan a alguien que esta cubierto detras de la puerta se cruce por la puerta hacia el otro lado… pueden abatirlo». Quedan los turnos y la vigilancia continua.
  - **P-7:** la mejor pared según cuántos son y uno al otro lado para la entrada cruzada (D228, JUG-044). Mover sin despejar se queda como está.

## Propuestas pendientes de aprobación

| ID | Propuesta (operador) | Prioridad | Coste (ingeniero, estimado) | Nota |
|---|---|---|---|---|
| P-1 | Sin amenaza conocida, solo asomos de cabeza; el completo, solo con amenaza o tras ver a alguien | Imprescindible para el operador | Ninguno | **Aprobada y hecha (D223)** |
| P-2 | Nadie más de 0,5 s a menos de 0,6 m de un portal abierto, salvo cruzándolo, pateando o asomándose. Métrica de soak | Imprescindible | < 0,1 ms por paso, solo en el soak | Medir contra el segmento del marco y descontar a quien lo cruza andando |
| P-3 | Caché de la exposición por habitación y revisión | Imprescindible cuando haya muchas casas | Quita los rayos de la vista previa | Antes, una revisión global de la geometría del mundo; invalidación perezosa; prueba en sombra |
| P-4 | De rodillas en los puestos y asomos de puerta | Conveniente | Ninguno | **Hecha según el usuario (D230, JUG-046):** cada uno elige de rodillas o de pie, con variedad |
| P-5 | Turnos por abertura: uno asomado a la vez, vigilancia continua (≤ 6 s sin ojos) y cambio de canto tras dos asomos con fuego recibido | Conveniente | µs por llamada | **Hecha según el usuario (D242, JUG-058):** uno a la vez por hueco y como mucho 6 s sin ojos; sin cambio de canto |
| P-6 | Quien sobra cubre desde el fondo, de rodillas, la puerta interior y la entrada | Conveniente | Por clic | En la casa del laboratorio ya queda al fondo (OP-04), sin postura ni sector |
| P-7 | Al esperar una patada, la fila pegada a la pared, fuera del eje de la puerta | Conveniente | Por puerta | **Hecha según el usuario (D228, D229):** la mejor pared según cuántos son, y uno al otro lado solo con puerta cerrada; sin cambios fuera del despeje |
| P-8 | Cruzar por delante de un hueco al trote si hay amenaza conocida | Conveniente | Por ruta | |
| P-9 | Entrar en una habitación en binomio: esquinas opuestas, siguiendo la pared, ≥ 1 m del marco; «limpia» tras mirar cada sector 0,5 s; de 2 a 4 s en total | F5 (CQB básico, D168) | Puntos precalculados por habitación y portal | Versión básica implementada (D224, JUG-040): fila junto a la entrada, entrada de a uno apuntando, puntos de dominio y barrido; sin pasos de «cortar la tarta» |
| P-10 | Cortar la tarta en pasos; pasillos e intersecciones en T (uno bajo y otro alto); escaleras de arriba abajo; ventanas de rodillas y de 1 a 1,5 m dentro; troneras y «mouseholes» | Adorno o fases F4-3, F4-4, F7 y F8 | | |

## Avisos del ingeniero de rendimiento

- La vista previa recalcula cada 0,15–0,6 s con el cursor dentro de una casa. Cada plan de agruparse lanza cientos de rayos: unos 1,5–3,5 ms con un portal abierto (estimado, sin medir).
  - El medidor headless no lo recoge porque no tiene cámara.
  - Si da tirones, ese es el primer sitio, con P-3.
- Los rayos tácticos usan la capa 1 (mundo); los soldados están en la 2. Si algo móvil pasa a la capa 1, cualquier caché quedaría mal sin avisar.
- Un punto de vista que cae dentro de otra geometría cuenta como que ve (los rayos que empiezan dentro de un cuerpo lo ignoran).

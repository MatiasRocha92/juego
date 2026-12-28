# 22 — Los soldados de XCOM: investigación completa y propuesta de rangos

Pedido del usuario (27/12/2026): reunir toda la información sobre el sistema de soldados de XCOM (miedo, resistencia, psiquis, rangos…) para pensar el nuestro, donde soldados y escuadrones suben de rango y pueden convertirse en fuerzas especiales. **Es solo lectura: nada de esto está implementado.** La propuesta para nuestro juego está en la [parte 6](#6-propuesta-para-nuestro-juego), y las decisiones que te tocan, en la [parte 7](#7-lo-que-tienes-que-decidir).

**Continúa en el [documento 23](23-investigacion-mods-y-otros-juegos.md):** los mejores mods de XCOM 2, otros juegos de guerra y los cambios que eso sugiere para esta propuesta.

**Cómo leer los datos.** Casi todo sale de wikis y análisis de la comunidad, porque los desarrolladores no publican un manual con los números. Cuando algo es de un foro, no se confirmó o dos fuentes se contradicen, lo dice al lado. Las fuentes están en la [parte 8](#8-fuentes) y lo que no se pudo encontrar, en la [parte 9](#9-lo-que-no-se-encontró).

## Resumen en una página

Hay tres juegos con tres ideas distintas:

| | X-COM (1994) | XCOM: Enemy Unknown / Enemy Within (2012–13) | XCOM 2 / War of the Chosen (2016–17) |
|---|---|---|---|
| Cómo mejora | Mejora lo que usa: tirar da puntería, reaccionar da reflejos | Experiencia que sube de rango; cada rango da a elegir una habilidad | Bajas que suben de rango; habilidades y puntos para comprar más |
| Miedo | Moral de 0 a 100 que baja con las muertes y sube con las victorias | Prueba de voluntad ante cada susto | Voluntad que se gasta en la misión y tarda días en volver |
| Cansancio | Energía que se gasta al caminar | No hay | Fatiga entre misiones: listo, cansado, afectado |
| Marcas que quedan | Ninguna en la mente | Voluntad perdida para siempre si casi muere | Fobias y manías que se curan |
| Mando | El oficial vivo de más rango sostiene la moral; su muerte la hunde | Un líder presta su voluntad a los de al lado | Vínculo entre dos soldados |
| Élite | Pocos coroneles y un comandante, por cupo | Clases, medallas, soldados modificados | Héroes de facción y soldados muy especializados |

Las cinco ideas que mejor le quedan a nuestro juego:

1. **Se mejora lo que se hace** (1994): quien suprime mejora suprimiendo, quien rescata mejora rescatando.
2. **La muerte del jefe pesa más, y un buen jefe protege la moral** (1994 y el mod Long War).
3. **El desgaste mental es otra barra, separada de la salud** (XCOM 2).
4. **Las experiencias duras dejan una marca concreta que se puede curar** (XCOM 2).
5. **Lo que hacen juntos une al grupo** (los vínculos de XCOM 2 y los oficiales de Long War).

---

## 1. X-COM: UFO Defense (1994)

### 1.1 Atributos

| Atributo | Al empezar | Tope | Para qué sirve |
|---|---|---|---|
| Unidades de tiempo | 50–60 | 80 | Todo lo que hace en un turno cuesta tiempo |
| Energía (resistencia) | 40–70 | 100 | Caminar la gasta; se recupera cada turno |
| Salud | 25–40 | 60 | |
| Fuerza | 20–40 | 70 | Peso que carga y distancia al lanzar |
| Reflejos | 30–60 | 100 | Disparar durante el turno enemigo |
| Puntería | 40–70 | 120 | |
| Lanzamiento | 50–80 | 120 | |
| Valentía | 10–60, de 10 en 10 | 100 | Cuánto le afecta el miedo |
| Fuerza psíquica | 0–100 | no cambia nunca | Resistir y atacar con la mente; está oculta hasta pasar un mes en el laboratorio |
| Habilidad psíquica | 0; 16–24 tras un mes de laboratorio | 100 | |

### 1.2 Resistencia (stamina)

- Caminar gasta tiempo y, además, energía: la mitad del tiempo que cuesta el paso, redondeada hacia abajo.
- Cada turno recupera un tercio de su tiempo **inicial**: con 50 recupera 16; con 60, 20. Como no mejora con la experiencia, un veterano rápido se cansa antes: tiene más tiempo, pero la misma recuperación.
- Los estimulantes del botiquín devuelven energía. Las heridas graves en el torso la bajan.
- **Peso.** Si carga más que su fuerza, pierde tiempo: fuerza ÷ peso × tiempo. Con 50 de tiempo, fuerza 20 y 80 de peso le quedan 12.

Lo que cuesta cada cosa: girar 45° 1, arrodillarse 4, levantarse 8, recargar 15, botiquín 10, caminar de 4 a 18 por casilla (la mitad más en diagonal). En porcentaje del tiempo máximo: disparar de 18 a 80 % según arma y modo, lanzar 25 %, armar una granada 50 %.

### 1.3 Moral y miedo

Empieza cada misión en 100 y va de 0 a 100.

**Qué la baja**

| Suceso | Cuánto |
|---|---|
| Muere un compañero | (110 − valentía) ÷ 5: con valentía 10 pierde 20; con 50, 12; con 100, 2 |
| El muerto era oficial | lo anterior × 1,2 sargento, × 1,3 capitán, × 1,5 coronel, × 1,75 comandante |
| Lo hieren | (110 − valentía) × salud perdida ÷ 100 |
| Mata a un compañero | 20 más para quien disparó |
| Ataque psíquico de pánico | 110 − valentía |
| Control mental | queda en 0 |

**Qué la sube:** cada enemigo muerto da +10 a todo el escuadrón y +20 a quien lo mató. El calmante devuelve lo que perdió por la herida.

**El oficial.** El de más rango que siga vivo reduce las pérdidas de todos y aumenta las subidas: 10 % sargento, 15 % capitán, 25 % coronel, 50 % comandante. La pérdida se divide por 1 más ese porcentaje.

**Pánico.** Por debajo de 50, en cada turno puede entrar en pánico con probabilidad 100 − 2 × moral: con 40, 20 %; con 25, 50 %; con 0, siempre. Un tercio de las veces cada cosa:

- **se congela** y puede soltar el arma;
- **huye** y puede soltar el arma;
- **enloquece** y dispara a cualquier lado, también a los suyos.

Después recupera 15 de moral y pierde ese turno.

**La valentía crece con el miedo aguantado.** Cada turno con la moral bajo 50 sin caer en pánico da un punto; cada punto da cerca de un 9 % de subir la valentía en 10 al terminar. Con 11, seguro. Es una de las mejores ideas del juego: se vuelve valiente quien pasó miedo y no se quebró.

### 1.4 Experiencia: mejora lo que usa

| Acción | Mejora |
|---|---|
| Acertar a un enemigo | Puntería |
| Disparo de reacción, acierte o no | Reflejos |
| Lanzar | Lanzamiento |
| Usar el amplificador psíquico (éxito vale 3; fallo, 1) | Habilidad psíquica |

Al terminar la misión, según cuántas veces lo hizo: 1–2 veces, de 0 a 1 punto; 3–5, de 1 a 3; 6–10, de 1 a 4; 11 o más, de 2 a 6. Con una sola de esas acciones mejoran también tiempo, salud, fuerza y energía: de 0 a 2 puntos, más un décimo de lo que le falta para el tope. **Los novatos mejoran rápido y los veteranos despacio.**

### 1.5 Rangos

| Rango | Cuántos puede haber |
|---|---|
| Recluta | todos al llegar |
| Soldado de escuadra | cualquiera que haya combatido |
| Sargento | 1 cada 5 soldados |
| Capitán | 1 cada 11 |
| Coronel | 1 cada 23 |
| Comandante | 1, con al menos 30 soldados |

Cuando se abre un cupo asciende el de más puntaje. Suma sus atributos con distinto peso (puntería × 6; reflejos y valentía × 4; tiempo × 3; salud y energía × 2), 10 por misión y 10 por baja. El rango no da poderes: solo pesa en la moral, para bien si vive y para mal si muere.

### 1.6 Heridas, desmayo y recuperación

- **Heridas graves:** cada impacto puede dejar de 1 a 3. Cada una quita 1 de salud por turno hasta curarla. En la cabeza o el brazo, −10 % de puntería cada una; en la pierna, −10 % de tiempo; en el torso, menos energía. El botiquín cura una por uso y devuelve 3 de salud.
- **Salud y puntería:** la puntería se multiplica por 0,75 + 0,25 × salud restante. *(Otra página de la misma wiki da un castigo mucho mayor.)*
- **Aturdimiento:** cuando iguala a la salud, se desmaya. Baja 1 por turno. El humo aturde de 1 a 3 por turno.
- **Hospital:** entre la mitad y una vez y media la salud perdida, en días. Perder 20 son de 10 a 30 días. Cada herida grave curada en el campo ahorra unos 3 días.

### 1.7 Disparo y reacción

- Puntería: atributo × precisión del arma. De rodillas × 1,15; arma larga con una mano × 0,8.
- Reacción: reflejos × (tiempo que le queda ÷ tiempo máximo). Actúa el que tiene el número más alto. **Quien se guardó tiempo reacciona mejor; quien gastó todo corriendo, no reacciona.**

### 1.8 Psiquis

- Ataque: fuerza × habilidad ÷ 50, menos la distancia ÷ 2, más un azar de 0 a 55.
- Defensa: fuerza + habilidad ÷ 5, más 30 contra el control mental o 10 contra el pánico.
- Por debajo de unos 60 de fuerza psíquica, el soldado es un peligro para los suyos: los jugadores lo dejan en la base.
- El laboratorio sube la habilidad cada mes: 16–24 al empezar, 5–12 hasta 50, 1–3 después.

---

## 2. XCOM: Enemy Unknown (2012) y Enemy Within (2013)

### 2.1 Atributos

| Atributo | Recluta | Nota |
|---|---|---|
| Salud | 6 / 5 / 4 / 3 | según dificultad: fácil, normal, clásico, imposible |
| Puntería | 65 | |
| Voluntad | 40 | resistir pánico y ataques psíquicos |
| Defensa | 0 | |
| Movilidad | 12, unas 7 casillas | |
| Vista | 27 | |

Con la opción «no todos son iguales», cada recluta nace distinto: voluntad de 25 a 59, puntería de 55 a 80, movimiento de 11 a 14. **No hay energía ni cansancio.**

### 2.2 Rangos y experiencia

| Rango | Experiencia (Enemy Unknown) | (Enemy Within) |
|---|---|---|
| Recluta | 0 | 0 |
| Soldado de escuadra | 90 | 90 |
| Cabo | 300 | 480 |
| Sargento | 510 | 700 |
| Teniente | 745 | 925 |
| Capitán | 1100 | 1380 |
| Mayor | 1560 | 1840 |
| Coronel | 2150 | 2550 |

| Acción | Experiencia (EU / EW) |
|---|---|
| Matar a un enemigo | 30 / 60 (más si es un enemigo grande y el soldado es sargento o menos) |
| Terminar una misión | 60 / 90 |
| Misión de historia | 120 / 180 |
| Misión sin muertos | 20 |
| Resistir un ataque psíquico | 10 |
| Ataque mental logrado | 20 |
| Pánico psíquico o inspiración logrados | 30 |

> En las tres últimas filas la fuente escribe 102, 202 y 302, y también «30/601». El último dígito parece ser el número de una nota al pie pegado, así que aquí va corregido por deducción.

### 2.3 Clases

Al primer ascenso el juego le asigna una clase, y en casi todos los rangos siguientes el jugador elige entre dos habilidades. Lo que gana de recluta a coronel:

| Clase | Salud | Puntería | Voluntad | Papel |
|---|---|---|---|---|
| Asalto | +4 | +24 | +14 | Entrar y pelear de cerca |
| Pesado | +4 | +10 | +14 | Cohetes y ametralladora |
| Francotirador | +3 | +40 | +14 | Lejos; no puede moverse y tirar |
| Apoyo | +4 | +25 | +14 | Humo, curar, cubrir |
| Soldado mecanizado (EW) | +4 | +10 | +14 | Armadura grande; no usa cobertura |

A la voluntad se le suma un azar de 0 a 4 por ascenso, o de 2 a 10 con la mejora «Voluntad de hierro».

**Habilidades por rango.** *Esta lista es de memoria: las páginas que la traían no dejaron leerse. Sirve de referencia, no como dato comprobado.*

| Rango | Asalto | Pesado | Francotirador | Apoyo |
|---|---|---|---|---|
| Soldado de escuadra | Correr y disparar | Lanzar cohete | Tiro a la cabeza | Granada de humo |
| Cabo | Más defensa o más crítico por enemigo a la vista | Disparar sin terminar el turno, o marcar al blanco | Tirar tras moverse, o tirar a lo que ven otros | Moverse más, o cubrir contra ataques |
| Sargento | Esquivar el primer disparo de reacción, o tiro gratis de cerca | Cohete que debilita, o supresión | Mejor pistola, o ventaja en altura | Más botiquines, o más humo |
| Teniente | Hacer salir de la cobertura, o disparo doble | Más daño a máquinas, o segundo disparo de reacción | Inutilizar un arma, o sensor lejano | Revivir, o supresión |
| Capitán | Disparo automático a quien se acerca, o más daño crítico | Más granadas, o explosiones más anchas | Rematar heridos, o reacción sin castigo | Humo más denso, o humo que da voluntad |
| Mayor | Más salud | Menos daño en cobertura | Media cobertura vale como completa | Un objeto más de cada uno |
| Coronel | Resistir críticos, o más daño al correr y disparar | Un cohete más, o más daño al suprimir | Tiro gratis a los descubiertos, o disparo doble | Curar más, o doble vigilancia |

### 2.4 Miedo

**Cuándo se prueba:** cuando él **o un compañero a la vista** recibe un golpe crítico, pierde más de la mitad de la salud o es flanqueado; cuando ve morir a uno de los suyos; cuando un enemigo intimida; y ante un ataque psíquico. *(Fuente: jugadores en un foro.)*

**De qué depende:** de lo que lo asustó y de su voluntad. La fórmula exacta no apareció.

**Qué hace en pánico:** se esconde, corre, o dispara sin control, a veces a los suyos. **Es contagioso:** ver a un compañero en pánico asusta. Los robots son inmunes.

**Cicatriz:** quien cae en estado crítico y sobrevive pierde voluntad para siempre. Está confirmado; la cantidad, no.

**Cómo se combate:**

| Ayuda | Efecto |
|---|---|
| Estimulantes de combate | +40 voluntad contra el pánico, mitad de daño, +3 movimiento |
| Humo con drogas de combate | +20 voluntad |
| Inspiración psíquica | quita el pánico a 3 casillas y da +30 voluntad |
| Líder que da el ejemplo | los que están a unas 7 casillas usan la voluntad del líder si es mayor |
| Medalla del Defensor | nunca entra en pánico por la muerte de otros |

### 2.5 Medallas (Enemy Within)

| Medalla | Cuántas | Qué da |
|---|---|---|
| Combate urbano | 5 | +5 defensa a cubierto, o +5 puntería contra quien está bien cubierto |
| Defensor | 3 | No entra en pánico por las bajas de otros, o cura 2 más |
| Cruz de servicio internacional | 2 | +2 voluntad por nacionalidad distinta en el grupo, o +2 puntería por continente |
| Honor del Consejo | 2 | +1 puntería y voluntad por misión sin muertos (hasta +10), o +10 puntería y crítico si está solo |
| Estrella de Terra | 1 | +5 voluntad y defensa a todo el grupo, o 25 % más de experiencia a los de menor rango |

Cada una tiene dos versiones y el jugador elige.

### 2.6 Escuela de oficiales

| Mejora | Rango que pide | Efecto |
|---|---|---|
| Escuadrón de 5 y de 6 | sargento, capitán | más soldados por misión |
| Trabajo sucio | sargento | +25 % de experiencia por bajas |
| Recuperación rápida | teniente | sanan en la mitad de tiempo |
| Dar el ejemplo | teniente | el líder presta su voluntad |
| Voluntad de hierro | mayor (sargento en EW) | +2 a +6 de voluntad por ascenso |
| Novato preparado | mayor | los nuevos llegan con un rango |
| No te mueras ahora | coronel | más probable quedar crítico que morir |

**Tener un veterano desbloquea cosas para todos.** Perderlo duele el doble.

### 2.7 Psiquis

- Prueba en el laboratorio: 10 días, tres a la vez. La probabilidad de tener el don es la voluntad ÷ 4: con 80, 20 %. Los de menor rango tienen una ayuda que baja con cada psíquico que ya haya. Si fallan cinco, el sexto sale seguro.
- Ascienden usando sus poderes, con 50 y 120 de experiencia.
- Poderes: golpe mental (−25 puntería y voluntad, 5 de daño), pánico, inspiración, campo que da +40 defensa, control mental de 3 o 5 turnos (las fuentes difieren).
- Acierto: 50 + tu voluntad − la suya; el control mental, 20 en lugar de 50.

### 2.8 Pánico de los países

Es otro sistema: cada país tiene de 1 a 5. Sube si ignoras ataques y baja si ayudas. Con 5 a fin de mes puede abandonarte, y con ocho países perdidos se termina la partida.

---

## 3. XCOM 2 (2016) y War of the Chosen (2017)

### 3.1 Rangos: por bajas

| Rango | Novato | Veterano | Comandante | Leyenda |
|---|---|---|---|---|
| Soldado de escuadra | 1 | 1 | 1 | 1 |
| Cabo | 5 | 6 | 6 | 8 |
| Sargento | 12 | 12 | 12 | 18 |
| Teniente | 24 | 24 | 24 | 40 |
| Capitán | 38 | 38 | 42 | 70 |
| Mayor | 57 | 57 | 60 | 110 |
| Coronel | 81 | 81 | 85 | 175 |

*Conteos aproximados de una wiki; las bajas asistidas no están incluidas.*

### 3.2 Atributos por rango

Puntería, publicada por un jugador a partir de los archivos del juego (2016):

| Rango | Especialista | Granadero | Explorador | Tirador | Psíquico |
|---|---|---|---|---|---|
| Recluta | 65 | 65 | 65 | 65 | 65 |
| Soldado de escuadra | 68 | 67 | 68 | 75 | 67 |
| Cabo | 71 | 69 | 71 | 79 | 69 |
| Sargento | 74 | 71 | 74 | 82 | 71 |
| Teniente | 76 | 72 | 76 | 85 | 72 |
| Capitán | 78 | 73 | 78 | 87 | 73 |
| Mayor | 79 | 74 | 79 | 89 | 74 |
| Coronel | 80 | 75 | 80 | 91 | 75 |

Salud: de 4 a 10 (8 en el tirador y el psíquico). Voluntad: empieza en 40 y gana de 4 a 12 por rango, hasta 100. Movilidad: 12 siempre.

**Fíjate en la forma de la curva:** la mayor parte de la mejora llega en los primeros rangos. Un coronel no es cinco veces mejor que un recluta: apunta 15 puntos más, aguanta el doble y sabe hacer más cosas.

### 3.3 Voluntad y cansancio (War of the Chosen)

Aquí la voluntad es una **reserva que se gasta**. El nivel al terminar la misión decide cómo queda:

| Estado | Voluntad que le queda | Descanso | Qué pasa |
|---|---|---|---|
| Listo | más de 2/3 | 0–16 días | normal |
| Cansado | de 1/3 a 2/3 | 8–12 días | puede salir, pero puede entrar en pánico y volver con una fobia |
| Afectado | menos de 1/3 | 14–20 días | no sale; suele quedar con una marca |

*Los umbrales y los días vienen de un foro. Quien los publicó cree que «0–16» es en realidad «0–6».*

**Qué la gasta** *(según la wiki de la comunidad)*: ver un enemigo (50 % de las veces, como mucho un tercio del total por misión), ver morir o caer a un compañero (siempre), ver morir a un civil (hasta un cuarto), ser herido, ver a otro en pánico o capturado. Cuánto descuenta cada cosa no aparece publicado.

En el juego base, sin la expansión, solo quien volvía **gravemente herido** quedaba afectado: voluntad en 0 hasta terminar una misión sin heridas. Al lograrlo ganaba voluntad para siempre.

### 3.4 Pánico

En la expansión nadie entra en pánico porque sí. Hace falta una causa: **una habilidad enemiga, el cansancio o una fobia.** Hay cuatro formas:

| Forma | Qué hace |
|---|---|
| Pánico | acción al azar; dispara con −35 de puntería |
| Furia | tres acciones de ataque con −45 de puntería |
| Quebrado | huye y se esconde |
| Obsesión | ataca solo al tipo de enemigo que teme |

Primero se sortea si puede haber pánico y después se prueba la voluntad, así que siempre puede resistir. El juego avisa las dos cosas en pantalla.

### 3.5 Marcas mentales

Se ganan con heridas graves (cerca del 60 % de la salud), al salir cansado o tras una mala experiencia. **Como mucho dos por soldado,** y una por misión si estaba sano. Por grupo, entre 3 y 10 por misión según la dificultad.

| Marca | Efecto |
|---|---|
| Miedo a un tipo de enemigo | pierde voluntad al verlo y puede entrar en pánico (15 %, 75 % o 100 % según cuál) |
| Miedo a los Elegidos | 100 % de prueba cuando aparecen |
| Precavido | 20 % de esconderse tras moverse |
| Recarga compulsiva | 35 % de recargar tras moverse |
| Demasiado agresivo | 65 % de disparar cuando le ordenan vigilar |
| Miedo a fallar | pierde voluntad al fallar; 25 % de pánico |
| Miedo al fuego, al veneno, a las explosiones, a lo psíquico | pánico cuando le pasa o lo ve |
| Miedo al pánico | se contagia siempre |
| Miedo a ser descubierto | 50 % al perder el sigilo |

**Se curan** con terapia en la enfermería o terminando misiones sin heridas: 50 % en la tercera, 75 % en la cuarta, segura en la quinta. *(El autor no sabe si tienen que ser seguidas.)* Algunas de esta lista quizá no funcionen en el juego terminado.

### 3.6 Vínculos entre soldados

Cada pareja tiene una compatibilidad oculta que solo cambia la velocidad. Se unen por salir juntos; cada soldado puede tener un solo compañero.

| Nivel | Cómo se llega | Qué da |
|---|---|---|
| 1 | misiones juntos | uno le regala una acción al otro, una vez por misión |
| 2 | 3 días de entrenamiento | +10 de puntería contra lo que ataca el otro (+10 más si están pegados); al ponerse al lado le quita el pánico y el control mental; las operaciones secretas duran un día menos |
| 3 | 6 días de entrenamiento | regalar la acción dos veces; un disparo a la vez, uno gratis |

Juntos pierden menos voluntad: 25, 33 y 50 % menos. **Si uno muere, el otro entra en furia.** Después puede formar otro vínculo.

### 3.7 Puntos de habilidad e inteligencia de combate

Además de la habilidad de cada rango, se compran otras con puntos. Cada soldado nace con una inteligencia de combate que decide cuántos recibe al ascender:

| Nivel | Puntos por ascenso | Probabilidad |
|---|---|---|
| Normal | 3 | 50 % |
| Sobre la media | 4 | 25 % |
| Dotado | 5 | 15 % |
| Genio | 7 | 9,5 % |
| Superdotado | 10 | 0,5 % |

También se ganan al **matar flanqueando, desde el sigilo, desde altura** o entre dos vinculados. Es decir, el juego premia pelear bien y no solo pelear.

### 3.8 Clases y habilidades

Una de las dos en cada rango:

| Rango | Explorador | Especialista | Granadero | Tirador |
|---|---|---|---|---|
| Inicio | Espada | Dron que da defensa | Lanzagranadas | Tira a lo que ven otros |
| Cabo | Sigue oculto si descubren al grupo · +2 daño con espada | Curar a distancia · descarga | Menos daño por explosión · romper blindaje | Vigilar de lejos · devolver el tiro |
| Sargento | +25 puntería y crítico desde el sigilo · no activa vigilancia | Quitar pánico y aturdimiento · hackear | Destruir cobertura · **supresión** (−50 puntería) | Tiro difícil con más daño · pistola gratis |
| Teniente | Esconderse una vez · correr y disparar | Más botiquines · escaneo | Más granadas · **marcar** (+15 a todos) | Matar desde altura no termina el turno · pistola rápida |
| Capitán | Moverse tras matar · golpe a quien se acerca | Vigilar también ataques · proteger y vigilar | Granadas más grandes · disparo en cadena | Zona de muerte · un tiro a cada uno |
| Mayor | Esconderse gratis · el próximo ataque falla | Vigilar si solo se movió · 50 % de repetir | Lanzar y seguir · tiro seguro | +10 quieto · +20 tras cubrirse |
| Coronel | Dos tiros · golpes en cadena | Curar a todos · descarga en área | Ráfaga en cono · +3 de daño a ese blanco | Recuperar acciones al matar · tres tiros de pistola |

**Psíquico:** se entrena en su laboratorio, elige entre tres poderes cada vez y no depende de bajas. Quema mental, congelar, enloquecer, dar una acción a un aliado, robar vida, escudo, inmunidad mental, sobrevivir a un golpe mortal, hacer estallar granadas enemigas, dominar a un enemigo y dos ataques en área.

### 3.9 Los héroes: las «fuerzas especiales» de XCOM 2

Es lo más parecido a lo que pides. No son soldados con mejores números: **juegan distinto**.

| Clase | Idea | Lo más propio |
|---|---|---|
| Segador | Reconocimiento y sabotaje | Sigilo especial: solo lo ven de cerca; +50 % de movimiento; disparar puede no delatarlo; cargas que detona a distancia |
| Guerrillero | Asalto muy móvil | Dispara y sigue moviéndose; gancho para subir; interrumpe al enemigo en su turno |
| Templario | Cuerpo a cuerpo | Junta energía al matar y la gasta en poderes |

Traen más puntos de habilidad que los demás y son pocos.

### 3.10 Escuela de tácticas

Entrena reclutas en una clase, agranda el escuadrón (de 4 a 5, y a 6 con un capitán) y vende mejoras para todos: +25 % de experiencia por bajas, más movimiento al empezar ocultos, un bono al grupo cuando cae uno (**venganza**), más probable desangrarse que morir, y una mejora por clase.

---

## 4. Long War: los mods donde el escuadrón y su jefe importan

Los mods más famosos de XCOM y XCOM 2. Son la mejor referencia para rangos de **escuadrón**.

### 4.1 Oficiales (Long War, sobre Enemy Within)

Hay **dos escalas separadas**: la de soldado (qué sabe hacer) y la de oficial (cómo manda). Para ser oficial hace falta un mínimo de la primera.

| Oficial | Rango de soldado que pide | Elige una (vale para todo el grupo) |
|---|---|---|
| Teniente | Cabo | +1 voluntad por nacionalidad · un día menos de fatiga |
| Capitán | Sargento | +5 defensa a cubierto · los cercanos reciben menos daño en cobertura |
| Mayor | Sargento técnico | +25 % de experiencia a los de menor rango · +25 % por bajas a todos |
| Coronel | Sargento de artillería | más puntería · +5 voluntad y defensa |
| Comandante de campo | Sargento mayor | +1 puntería y voluntad por misión sin muertos (hasta +8) · los tiros ignoran algo de blindaje |

- Pide 5 misiones entre ascensos. **Los cupos son limitados:** 10 tenientes, 7 capitanes, 5 mayores, 3 coroneles y 1 comandante en todo el ejército.
- Todos prestan su voluntad a 8 casillas y pueden **dar su acción a otro**.
- Solo cuentan para el grupo las habilidades del oficial de **más rango** presente.
- Los oficiales tardan más en descansar.

### 4.2 Oficiales (Long War 2)

- **Radio de mando:** un círculo alrededor del jefe que crece con su rango. Fuera de él sus órdenes no ayudan.
- Habilidades: todos se mueven más; concentrar el fuego en un blanco (+5 de puntería por cada ataque); cubrirse de explosiones; más crítico; retrasar refuerzos; +10 % en fuego de reacción; +5 de cobertura.
- **El grupo que siempre sale con el mismo jefe mejora:** por cada misión juntos, +1 de voluntad (hasta 40), +0,5 de esquiva (hasta 10) y mejor infiltración. Es la cohesión de escuadrón hecha número.
- **Bautismo de fuego:** con cierto jefe, los novatos ascienden al terminar una misión con éxito.

### 4.3 Fatiga (Long War)

Toda misión cansa: de 3 a 5 días de descanso, y 12 horas más por cada rango de oficial. Un cansado puede salir, pero vuelve con una lesión. Un herido puede tardar hasta 55 días. El efecto buscado: **obliga a tener varios escuadrones** en lugar de uno invencible. A muchos jugadores les gusta y a otros les pesa.

---

## 5. Qué funciona y qué no

*Opinión propia a partir de lo anterior.*

**Funciona**

- Que cada soldado tenga nombre e historia. Perder a uno con seis batallas duele aunque los números digan poco.
- Que subir de rango dé **algo nuevo para hacer**, no solo porcentajes.
- Que el miedo tenga una causa visible y un aviso.
- Que el jefe importe vivo y muerto.

**No funciona, o no nos sirve**

- **El soldado en pánico que dispara a los suyos** es lo que más enoja a los jugadores. Parece injusto.
- **La bola de nieve:** los buenos se vuelven mejores y los nuevos no sirven. Por eso las curvas se aplanan al final.
- **Contar solo bajas:** el médico y el que suprime quedan atrás. Hay que premiar también rescatar, suprimir y cumplir la orden.
- Todo lo medido en turnos o acciones: nuestro juego es en tiempo real y hay que pasarlo a segundos.
- Los poderes psíquicos no pegan con una guerra moderna. Su lugar lo ocupa la **voluntad**.

---

## 6. Propuesta para nuestro juego

> Primera versión. El plan vigente, con lo que ya decidió el usuario, está en el [documento 24](24-rangos-veterania-y-fuerzas-especiales.md).

### 6.1 Qué ya tenemos

| XCOM | Nuestro juego hoy |
|---|---|
| Moral y pánico | Moral de cada soldado: baja con bajas cercanas, supresión y aislamiento; al quebrarse, se retira o se rinde. **No dispara a los suyos** |
| Supresión | Hecha |
| Heridas, desangrado, rescate | Hecho, y con más detalle que en XCOM |
| Rangos y nombres | Los nombres y las escalas reales de Ucrania (22) y Rusia (20) están puestos, pero hoy no cambian nada |
| Resistencia | **Falta** |
| Experiencia y veteranía | **Falta** |
| Jefe que influye | **Falta:** su muerte pesa igual que la de cualquiera |
| Cohesión del escuadrón | **Falta** |
| Fuerzas especiales | **Falta** |

### 6.2 Tres medidas por soldado

1. **Experiencia.** Sube y no baja. Decide la veteranía.
2. **Temple** (la voluntad de XCOM). Cuánto le cuesta quebrarse. Crece como la valentía de 1994: aguantando fuego sin quebrarse.
3. **Aguante** (la energía). Se gasta corriendo, cargando a un herido o cavando, y vuelve al parar. Cansado corre menos y apunta peor un momento. Es un estado de la batalla, no una nota del soldado.

### 6.3 Con qué se gana experiencia

| Acción | Puntos, para empezar a probar |
|---|---|
| Cada minuto en combate (con enemigos cerca o bajo fuego) | 2 |
| Baja enemiga | 10 |
| Ayudar en una baja (herir o suprimir a quien cae) | 5 |
| Suprimir mientras otros avanzan | 3 cada 10 s |
| Rescatar o salvar a un herido | 15 |
| Despejar una habitación o un edificio | 5 / 10 |
| Destruir un vehículo | 30 repartidos entre los que participaron |
| Aguantar bajo fuego sin quebrarse | 3 cada 30 s |

El tiempo da poco, para que esconderse no sirva de entrenamiento. **Las acciones de equipo valen tanto como las bajas.**

### 6.4 Veteranía y jerarquía: dos escalas

Sugiero separarlas, como hace Long War:

- **Veteranía** (cómo pelea): Recluta → Fogueado → Veterano → Experto → Élite. Son 5 pasos y es lo que cambia el combate.
- **Jerarquía** (quién manda): los rangos reales que ya están. Se gana con veteranía y mandando. Cambia el mando, no la puntería.

Con una escala sola de 22 rangos cada ascenso se notaría muy poco. Además, no habría forma de tener un sargento joven y un soldado raso muy veterano, que existen de verdad.

| Veteranía | Puntos | Qué mejora |
|---|---|---|
| Recluta | 0 | lo de hoy, algo más lento para reaccionar |
| Fogueado | 60 | reacciona antes; le pesa menos la supresión |
| Veterano | 180 | mejor control de la ráfaga, más temple |
| Experto | 400 | elige una especialidad |
| Élite | 800 | puede aspirar a fuerzas especiales |

Los porcentajes tienen que ser chicos: entre recluta y élite, alrededor de un 25 % en puntería y reacción. Una bala mata igual a los dos.

### 6.5 El jefe

- Su muerte baja la moral más que la de otro, según su jerarquía.
- Mientras vive, quienes están cerca (unos 15 m) pierden menos moral.
- Si cae, el siguiente toma el mando tras unos segundos de desconcierto.

### 6.6 El escuadrón

El escuadrón tiene su propia barra, la **cohesión**: sube con el tiempo que pelean juntos y con las órdenes cumplidas; baja con las bajas y cuando entra gente nueva. Con cohesión alta se cubren mejor, se rehacen antes y entran a los edificios más coordinados.

Niveles del escuadrón: **Nuevo → Operativo → Curtido → Veterano → Fuerzas especiales.** Depende de la veteranía media y de la cohesión, así que perder a dos veteranos lo hace bajar.

### 6.7 Fuerzas especiales

**Qué hace falta** (las dos cosas que pediste):

1. Tiempo de batalla del escuadrón: 30 minutos de combate juntos, por ejemplo.
2. Al menos 4 miembros vivos de nivel Experto o superior, incluido el jefe.

Cuando se cumple, la ficha del escuadrón avisa y **tú decides** si lo conviertes y en qué. Como los héroes de XCOM 2, no son mejores números: hacen cosas que los demás no pueden.

| Tipo | Qué hace distinto |
|---|---|
| Asalto (combate en edificios) | Entrada sincronizada por dos lados, cargas en paredes, aturdidoras; el nivel avanzado de despeje que dejamos fuera a propósito |
| Reconocimiento | Marcha sigilosa casi invisible, marca blancos para la artillería, ve más lejos |
| Sabotaje | Minas y cargas a distancia contra vehículos |

**El precio:** menos soldados por escuadrón, un límite de uno o dos a la vez y nada de reposición rápida. Si no, todos los escuadrones terminarían siéndolo.

### 6.8 El desgaste mental, con cuidado

Una sola marca por soldado, visible y con causa clara, por ejemplo «le teme a los blindados: se cubre antes al ver uno». Que cambie su conducta un poco y **nunca le quite el control al jugador**. Tiene sentido solo si los soldados pasan de una batalla a otra.

### 6.9 Orden sugerido

1. Experiencia y veteranía de cada soldado, con sus mejoras chicas y su insignia en la ficha.
2. Jefe y cohesión del escuadrón.
3. Aguante.
4. Conversión a fuerzas especiales, empezando por la de asalto.
5. Guardar los soldados entre batallas y, con eso, el desgaste mental.

---

## 7. Lo que tienes que decidir

1. **¿Los soldados pasan de una batalla a la siguiente?** Es la decisión que más cambia todo. Hoy cada partida es una escaramuza suelta y la campaña está pospuesta. Recomiendo empezar con la veteranía **dentro de la batalla** y dejar listo el guardado para después. Los números de 6.3 y 6.4 están pensados así.
2. **¿Dos escalas o una?** Recomiendo dos: veteranía para pelear, jerarquía para mandar.
3. **¿La conversión la eliges tú o es automática?** Recomiendo que la elijas tú.
4. **¿Agregamos aguante?** Recomiendo que sí, pero suave, para que no moleste al mover tropas por un mapa grande.
5. **¿Puede un soldado en pánico disparar a los suyos?** Recomiendo que no.
6. **¿Qué tipo de fuerzas especiales va primero?** Recomiendo asalto, porque el despeje de edificios ya existe.
7. **¿El enemigo también gana veteranía?** Recomiendo que sí, con las mismas reglas.

---

## 8. Fuentes

**X-COM (1994), wiki UFOpaedia:** [atributos](https://www.ufopaedia.org/index.php/Stats), [moral](https://www.ufopaedia.org/index.php/Morale), [valentía](https://www.ufopaedia.org/index.php/Bravery), [energía](https://www.ufopaedia.org/index.php/Energy), [unidades de tiempo](https://www.ufopaedia.org/index.php/Time_Units), [experiencia](https://www.ufopaedia.org/index.php/Experience), [entrenamiento](https://www.ufopaedia.org/index.php/Experience_Training), [rangos](https://www.ufopaedia.org/index.php/Rank), [heridas graves](https://www.ufopaedia.org/index.php/Fatal_Wounds), [recuperación](https://www.ufopaedia.org/index.php/Recovery_time), [reflejos](https://www.ufopaedia.org/index.php/Reactions), [fuego de reacción](https://www.ufopaedia.org/index.php/Reaction_Fire), [puntería](https://www.ufopaedia.org/index.php/Firing_Accuracy), [fuerza](https://www.ufopaedia.org/index.php/Strength), [salud](https://www.ufopaedia.org/index.php/Health), [aturdimiento](https://www.ufopaedia.org/index.php/Stun), [desmayo](https://www.ufopaedia.org/index.php/Unconscious), [psiónica](https://www.ufopaedia.org/index.php/Psionics), [fuerza psíquica](https://www.ufopaedia.org/index.php/Psionic_Strength), [habilidad psíquica](https://www.ufopaedia.org/index.php/Psionic_Skill).

**Enemy Unknown y Enemy Within, UFOpaedia:** [atributos](https://www.ufopaedia.org/index.php/Stats_(EU2012)), [soldados](https://www.ufopaedia.org/index.php/Soldiers_(EU2012)), [habilidades](https://www.ufopaedia.org/index.php/Abilities_(EU2012)), [medallas](https://www.ufopaedia.org/index.php/Medals_(EU2012)), [escuela de oficiales](https://www.ufopaedia.org/index.php/Officer_Training_School_(EU2012)), [pánico de los países](https://www.ufopaedia.org/index.php/Panic_(EU2012)), [laboratorio psíquico](https://www.ufopaedia.org/index.php/Psi_Lab_(EU2012)), [psíquicos](https://www.ufopaedia.org/index.php/Psionic_(EU2012)). Foro: [reglas del pánico](https://steamcommunity.com/app/200510/discussions/0/405692224235693721/).

**XCOM 2 y War of the Chosen:** análisis de Vigaroe sobre [pánico y fobias](https://vigaroeentertainment.blogspot.com/2020/05/xcom-2-analysis-war-of-chosens-panic.html) y sobre [vínculos](https://vigaroeentertainment.blogspot.com/2020/04/xcom-2-analysis-soldier-bonds.html); Gamepressure: [novedades](https://www.gamepressure.com/xcom2/general-information-and-new-features/z5a103), [relaciones](https://www.gamepressure.com/xcom2/soldier-relations/z9a107), [escuela de tácticas](https://www.gamepressure.com/xcom2/guerilla-tactics-school/z3853c), [puntos de habilidad](https://www.gamepressure.com/xcom2/general-information-about-ability-points/z6a140), [inteligencia de combate](https://www.gamepressure.com/xcom2/whats-combat-intelligence/z2a188), [explorador](https://www.gamepressure.com/xcom2/ranger/zb8496), [especialista](https://www.gamepressure.com/xcom2/specialist/zc8497), [granadero](https://www.gamepressure.com/xcom2/grenadier/zd8498), [tirador](https://www.gamepressure.com/xcom2/sharpshooter/ze8499), [psíquico](https://www.gamepressure.com/xcom2/psi-operative/z6849a), [segador](https://www.gamepressure.com/xcom2/reaper/z2a179), [guerrillero](https://www.gamepressure.com/xcom2/skirmisher/zaa17a), [templario](https://www.gamepressure.com/xcom2/templar/zba17b); [rangos por bajas](https://xcom2.wiki.fextralife.com/Soldier) (Fextralife); foros de Steam: [cansancio](https://steamcommunity.com/app/268500/discussions/0/1474221865192094656) y [atributos por rango](https://steamcommunity.com/app/268500/discussions/0/412448792371585611/). De [esta página de la wiki de Fandom](https://xcom.fandom.com/wiki/Tired_or_shaken_(War_of_the_Chosen)) solo se vio el resumen del buscador, porque no deja leerse automáticamente.

**Long War:** [oficiales](https://www.ufopaedia.org/index.php/Officers_(Long_War)), [escuela de oficiales](https://www.ufopaedia.org/index.php/Officer_Training_School_(Long_War)), [soldados y fatiga](https://www.ufopaedia.org/index.php/Soldiers_(Long_War)), [oficiales de Long War 2](https://www.ufopaedia.org/index.php/Officers_(LW2)).

## 9. Lo que no se encontró

- La fórmula exacta del pánico en Enemy Unknown y en War of the Chosen.
- Cuánta voluntad se pierde para siempre al quedar en estado crítico (2012).
- Cuánta voluntad descuenta cada suceso en War of the Chosen.
- Los días de hospital de Enemy Unknown y de XCOM 2.
- Una fuente legible para las habilidades por clase de Enemy Unknown: la tabla de 2.3 es de memoria.
- Los detalles de los soldados modificados genéticamente y mecanizados de Enemy Within.
- XCOM: Chimera Squad (2020) no se investigó.

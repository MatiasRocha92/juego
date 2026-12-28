# 23 — XCOM 2, sus mejores mods y otros juegos de guerra con soldados que cambian

Pedido del usuario (27/12/2026): investigar más XCOM 2 y sus mejores mods, y otros juegos de guerra que usen el mismo mecanismo para sus soldados (rangos, miedo, cansancio, mente). **Es solo lectura: nada de esto está implementado.**

Es la continuación del [documento 22](22-investigacion-xcom.md), que explica los tres XCOM por dentro y tiene la primera propuesta. Aquí está lo nuevo, y en la [parte 6](#6-qué-cambia-en-nuestra-propuesta), lo que yo cambiaría de esa propuesta.

**Cómo leer los datos.** Casi todo viene de wikis, guías y manuales.

- Sin marca: leí la página.
- **(b)**: solo vi el resumen del buscador; tómalo como pista, no como dato firme.
- *Opinión*: es mía.

## Resumen en una página

**Las cuatro formas en que estos juegos tratan a un soldado:**

| Forma | Juegos | Idea |
|---|---|---|
| Persona con historia | XCOM 2, Jagged Alliance 3, Battle Brothers, Phoenix Point | Pocos soldados, muchos datos de cada uno, la muerte es para siempre |
| Mente que se gasta | Darkest Dungeon, Ready or Not, Xenonauts 2 | El estrés se acumula entre misiones y obliga a rotar gente |
| Escuadra con insignias | Company of Heroes, Steel Division, Wargame, Total War, Regiments | La escuadra entera sube 3 o 4 niveles, con mejoras cortas y claras |
| Conducta bajo fuego | Combat Mission, Close Combat | El miedo y el cansancio cambian lo que el soldado **hace**, no solo sus números |

Nuestro juego está entre la tercera y la cuarta, con un toque de la primera: los soldados ya tienen nombre, heridas y rango.

**Los siete hallazgos que más nos sirven:**

1. **Convertir una escuadra veterana en fuerzas especiales ya existe:** lo hace *Afghanistan '11* (b). La única manera de tener fuerzas especiales afganas es subir una infantería que ya llegó al máximo.
2. **La élite se paga con menos hombres** (*Wargame*, *Defilade*). Es el freno más simple contra los ejércitos llenos de élite.
3. **Un buen jefe vale «un nivel más de veteranía» para quienes tiene cerca** (*Steel Division 2*, *Combat Mission*). Una sola regla, fácil de entender y de ver.
4. **Pelear siempre con el mismo jefe une al grupo**, con un tope (*Long War of the Chosen*).
5. **Quien se quebró una vez queda sacudido el resto de la batalla** (*Combat Mission*). Da una marca mental sin necesidad de campaña.
6. **El primer nivel da algo nuevo para hacer; los siguientes, números** (*Company of Heroes 2*).
7. **Los reemplazos diluyen la experiencia** (*Total War*). Reponer gente cuesta algo y salvar al veterano importa.

---

## 1. XCOM 2: lo que faltaba contar

El documento 22 ya explica rangos, voluntad, pánico, marcas mentales, vínculos y héroes. Lo que se entiende mejor al ver sus mods:

- La voluntad de la expansión War of the Chosen **obliga a tener dos o tres equipos**. Ese es el verdadero objetivo del cansancio; el miedo es la consecuencia de no respetarlo.
- El pánico al azar es de lo que más molesta. *Long War of the Chosen* sacó casi todos los pánicos aleatorios y dejó solo los de quien ya venía muy gastado.
- Las clases fijas hacen que dos soldados del mismo tipo se parezcan. *RPG Overhaul* y *Long War of the Chosen* buscan que cada uno sea distinto.

---

## 2. Los mejores mods de XCOM 2 para los soldados

*La selección y el orden son opinión mía, por lo que aportan a este tema. No encontré cifras fiables de popularidad.*

| Mod | Qué cambia en los soldados | Para quién |
|---|---|---|
| **Long War of the Chosen** | Todo: 8 clases, 8 rangos, oficiales, cansancio, heridas, sangrado | Quien quiera ver el sistema más completo |
| **RPG Overhaul** | Quita las clases: cada soldado se arma a medida | Quien quiera soldados únicos |
| **Covert Infiltration** | Más operaciones a la vez, así que hace falta más gente | Quien quiera manejar un cuartel lleno |
| **Mods de rasgos** | Más manías, miedos y también virtudes | Dar personalidad sin cambiar el resto |
| **Soldier Development** (b) | Se mejora lo que se practica, con riesgo real | La idea del X-COM de 1994 en el juego nuevo |
| **Augmentations** | Una herida grave deja una secuela que se resuelve con una prótesis | Heridas que importan |

Los tres primeros son revisiones enteras del juego: se elige una, no se juntan sin mirar antes la compatibilidad.

### 2.1 Long War of the Chosen

Une Long War 2 con la expansión. Es el sistema de soldados más completo que encontré.

**Un soldado nace distinto de otro.** Los atributos iniciales salen al azar dentro de un rango, pero la suma total es la misma para todos: quien apunta muy bien tiene algo peor.

| Atributo | Mínimo | Medio | Máximo |
|---|---|---|---|
| Salud | 3 | 4 | 7 |
| Puntería | 55 | 65 | 75 |
| Movilidad | 13 | 15 | 18 |
| Voluntad | 15 | 30 | 45 |
| Esquiva | −10 | 5 | 20 |

**Experiencia acumulada para cada rango** (dificultad media-alta, «Commander»):

| Rango | Experiencia | Rango | Experiencia |
|---|---|---|---|
| Soldado de escuadra | 3 | Sargento segundo | 105 |
| Cabo segundo | 14 | Sargento técnico | 158 |
| Cabo | 34 | Sargento de artillería | 224 |
| Sargento | 64 | Sargento mayor | 304 |

Reglas alrededor:

- **Como mucho un ascenso por misión.** Nadie salta de novato a sargento por una buena noche.
- La experiencia de la misión se **reparte entre los que fueron**; ir pocos enseña más.
- El sargento mayor **cede un tercio** de su experiencia al resto: el veterano entrena a los nuevos.
- Una baja normal vale 1; las unidades muy grandes, 2 o 3; los enemigos débiles en masa, 0,25.

**Puntos de habilidad.** Aparte de lo que da el rango, cada ascenso trae entre 4 y 8 puntos según la inteligencia de combate del soldado. Las habilidades generales cuestan de 10 a 35.

**Qué mejora hasta el máximo rango.** Muy poco en números: entre 2 y 4 de salud, entre 13 y 28 de puntería y entre 6 y 18 de voluntad en toda la carrera. **Casi todo lo que gana un veterano son cosas nuevas que sabe hacer.**

**Cansancio.**

| Regla | Valor |
|---|---|
| En misión | pierde 1 de voluntad cada 3 turnos; cada 2 si salió cansado |
| Matar a un civil | −2 |
| Queda cansado | al bajar a unos dos tercios de su voluntad; 7 a 12 días |
| Queda afectado | salió cansado y terminó con un tercio o menos; 20 a 24 días |
| Recupera | solo si está libre; en operaciones no descansa |

Ya no se pierde voluntad por ver enemigos ni por recibir daño: **cansa el tiempo en misión.** Es más predecible que el juego original.

**Vínculos.** Suben por salir juntos y tienen tres niveles; los dos últimos piden además entrenamiento. Dan acciones compartidas, más puntería contra el mismo blanco y calmar al otro al ponerse al lado. Evacuar a un compañero que se desangra los une más. Si uno muere, el otro puede perder el control.

**Heridas y sangrado.** Los días de hospital salen del porcentaje de vida perdida: de 1 a 6 días por un rasguño a más de un mes por algo grave. Quien cae puede morir o desangrarse según cuánto se pasó el daño: 90 % de quedar desangrándose si fue justo y 0 % si se pasó por cinco. Hay **4 turnos** para estabilizarlo.

**Oficiales.** Cualquier clase puede serlo desde cabo segundo, con 4 a 12 días de curso por nivel. Manda uno solo por misión: el de más rango.

| Oficial | Lo que aporta |
|---|---|
| Todos | Dar un turno extra a otro (1 a 4 veces según el rango) y mejorar al grupo que siempre sale con él |
| Alférez | Todos se mueven más · concentrar el fuego |
| Teniente | Cubrirse de explosiones · más crítico |
| Capitán | **Bautismo de fuego:** los que están por debajo de sargento ascienden tras una misión exitosa · demorar refuerzos |
| Mayor | Los que tiene cerca se acercan a su puntería y su voluntad (la mitad de la diferencia) |
| Teniente coronel | +10 % en fuego de reacción · +5 en cobertura |
| Coronel | Evacuación dos turnos antes · mejor infiltración |
| Comandante de campo | +1 de daño a todos · +30 % de lo recogido |

El grupo que sale siempre con el mismo oficial gana por cada misión **+1 de voluntad (hasta 40)** y **+0,5 de esquiva (hasta 10)**.

**Escuela de tácticas.** Son mejoras para **todos**, y cada una pide que haya un soldado de cierto rango: venganza cuando cae uno, el doble de experiencia por bajas (cabo segundo), más movimiento mientras no los vieron (cabo), más probable desangrarse que morir (sargento técnico). *Opinión: es una buena manera de que tener un veterano le sirva a todo el ejército.*

**Veteranos en la retaguardia.** Un soldado puede quedarse como enlace de una región. Cuanto más rango tiene, más gente se suma. Los civiles armados también mejoran: a los 21 días, un nivel; a los 42, otro.

### 2.2 RPG Overhaul

- No hay clases: **14 especializaciones y 98 habilidades** para combinar.
- Cada habilidad cuesta según lo fuerte que sea y desde qué rango se puede tomar (b).
- Separa los **puntos de habilidad** (qué sabe hacer) de los **puntos de atributo** (qué tan bueno es) (b).
- Cada soldado tiene un talento natural, de «mortal» a «divino», que le da más o menos puntos en cada ascenso (b).

**Lo que enseña:** separar «qué sabe hacer» de «qué tan bueno es» funciona. **El riesgo:** en un juego en tiempo real con decenas de soldados, 98 habilidades serían imposibles de manejar.

### 2.3 Covert Infiltration

- Empiezas con **16 soldados** y las misiones llevan de 4 a 6: hay varios equipos fuera a la vez.
- Nadie recupera voluntad mientras está en una operación, y puede volver cansado.
- Los que tienen un vínculo tardan un poco menos.
- Más gente y equipo pesado hacen más lenta la operación.

### 2.4 Mods de rasgos

- **Unique Traits** (b): 47 rasgos nuevos.
- **More Traits** (b): recupera miedos que el juego dejó afuera y agrega rasgos **positivos**.
- **Starting Traits** (b): algunos soldados ya llegan con una manía o una virtud.

**Lo que enseña:** el juego original casi solo marca para mal. Estos mods agregan que la experiencia también deje algo bueno.

### 2.5 Mejorar lo que se practica

- **Soldier Development** (b): cada atributo pide una acción con riesgo. Para mejorar la movilidad hay que correr a la vista del enemigo; un tiro difícil enseña más que uno fácil.
- **Soldier Conditioning** (b): entrenamiento en el cuartel, una sola vez por soldado.

**Lo que enseña:** «mejora lo que usa» necesita que la acción sea peligrosa. Si no, el jugador entrena dando vueltas en una esquina.

### 2.6 Interfaz

**Robojumper's Squad Select** muestra vida, voluntad y habilidades al armar el grupo y cambia una escuadra entera en dos clics. Long War of the Chosen lo trae incluido. Un sistema con muchos datos necesita una pantalla que los resuma.

---

## 3. Juegos en tiempo real: los más parecidos al nuestro

### 3.1 Company of Heroes

**Cada bando gana experiencia de otra manera** (b): en el primero, los estadounidenses la ganan con sus propias bajas, una unidad alemana la reparte con las de al lado y los británicos se la pasan a sus oficiales, que a su vez mejoran a los demás.

**Company of Heroes 2**, tres niveles por escuadra:

| Escuadra | Nivel 1 | Nivel 2 | Nivel 3 |
|---|---|---|---|
| Reclutas soviéticos | 8 % menos impactos recibidos · construyen 35 % más rápido | +40 % precisión | disparan 20 % más seguido · 29 % menos impactos recibidos |
| Granaderos alemanes | **botiquín de campaña** | +40 % precisión | disparan 20 % más seguido · 20 % menos daño |
| Tropas de asalto | **se curan solas fuera del combate** | +40 % precisión | 29 % menos impactos recibidos · 25 % más seguido |
| Ingenieros | — | +20 % precisión · **reparan 62 % más rápido** | 23 % menos impactos recibidos |

El nivel 1 suele dar algo nuevo; los otros, números. Y **cada escuadra mejora en lo suyo**: el ingeniero repara mejor.

**Company of Heroes 3:** a veces el nivel deja **elegir** la habilidad (b). También se gana experiencia por capturar puntos (b).

### 3.2 Steel Division 2, Wargame y Regiments

**Steel Division 2.** Cuatro niveles que se eligen **antes** de la batalla y no cambian durante ella.

- Un **líder** da +1 nivel a las unidades que tiene cerca; además su moral cae a la mitad de velocidad y no se rinden tan fácil.
- Un **comandante** no pelea, da +2 niveles y lo transmite por radio a los líderes.
- **Los dos no se suman.**

**Wargame: AirLand Battle.** Los números más claros que encontré:

| Nivel | Precisión | | Estado de ánimo | Efecto |
|---|---|---|---|---|
| Novato | igual | | Tranquilo | ninguno |
| Entrenado | +10 % | | Preocupado | recarga 33 % más lenta |
| Curtido | +26 % | | Sacudido | recarga al doble de tiempo, 36 % menos precisión |
| Veterano | +36 % | | En pánico | recarga cuatro veces más lenta, 50 % menos precisión |
| Élite | +60 % | | | |

- **Más experiencia, menos soldados disponibles.** Se elige: muchos novatos o pocos expertos.
- Las fuerzas especiales tiran el doble de rápido que la infantería común.

**Regiments.** La experiencia por eliminar enemigos mejora la cadencia, la precisión, el aguante a la supresión y **lo bien que se atrincheran**. En sus operaciones de varias misiones se conserva (b); si la unidad muere, se pierde. Por eso conviene retirarla a tiempo.

### 3.3 Call to Arms: Gates of Hell

*Datos de jugadores en un foro.* Tres niveles, cortos: el primero sube la resistencia física de 125 a 144; el segundo, una estrella de manejo del arma; el tercero, cerca de 10 % de vida. Se siente sobre todo en el modo **Conquista**, donde las unidades pasan a la batalla siguiente; en una partida suelta casi no da tiempo. Donde más se nota es en las **tripulaciones** de tanques y cañones.

### 3.4 Terminator: Dark Fate – Defiance

Ejército que continúa entre misiones. **La veteranía es de la escuadra**: las bajas sueltas se reponen, pero de una reserva de gente limitada. Si muere la escuadra entera, su experiencia se pierde para siempre.

### 3.5 Afghanistan '11 — tu idea, ya hecha

*Todo (b).* Es de turnos y trata sobre la guerra de Afganistán. La infantería gana experiencia peleando. Cuando una unidad del ejército afgano llega al máximo, **se la puede convertir en fuerzas especiales**, y es la única forma de tenerlas.

Al convertirse **deja de ser buena en el choque directo** y pasa a ver más lejos, tirar con francotiradores y pedir ataques aéreos. No es «la misma, pero mejor»: es otra unidad, con otro trabajo.

### 3.6 Defilade — nuestra referencia

- Las **fuerzas especiales** son 5 hombres (la escuadra común, 9): jefe, ametrallador, tirador, lanzacohetes y operador de dron. Llegan en paracaídas y **ya con el rango máximo**.
- El ejército tiene una moral de 100 que baja mientras el enemigo controla más pueblos. Al agotarse, la línea se rompe y se termina.
- Cada escuadra también puede romperse por su cuenta.

Lo nuestro iría más lejos: allí las fuerzas especiales **se piden**, aquí **se ganan**.

### 3.7 Total War

- Nueve niveles en tres tramos: bronce, plata y oro.
- La experiencia sube el ánimo, el ataque y la defensa, pero **no el daño ni la armadura**, que dependen del equipo.
- Los reemplazos y las fusiones **bajan la experiencia media**.
- Correr cansa y se recupera quieto. Cuando el ánimo llega a cero, la unidad huye.

### 3.8 El problema de fondo, según un análisis del género

Wayward Strategy comparó la veteranía en juegos de estrategia:

- **A favor:** da identidad a cada escuadra y premia conservarla.
- **En contra:** quien gana se vuelve más fuerte y gana más (**bola de nieve**). Con muchas unidades es peor.
- Los íconos llenan la pantalla y a menudo el jugador **no sabe qué ganó**.

---

## 4. Juegos donde el miedo cambia la conducta

### 4.1 Combat Mission

El simulador de infantería más serio de la lista. Leí el **manual de *Barbarossa to Berlin* (2003)**; los juegos nuevos de la serie agregaron cosas que están al final.

**Ocho estados de ánimo, y cada uno es una conducta:**

| Estado | Qué hace |
|---|---|
| Bien | nada fuera de lo común |
| Alerta | notó el peligro |
| Cauto | se cubre si le tiran, tarda más en obedecer, puede cambiar el camino |
| Sacudido | busca cobertura; desobedece si cree que lo matan |
| Clavado | no se mueve ni levanta la cabeza |
| En pánico | el jugador pierde el control; huye |
| Quebrado | huye más lejos y tarda mucho más en volver |
| En desbandada | se va lo más lejos que puede |

- **Marca de «nervioso»:** quien se quebró queda marcado con una luz roja. Aunque se recupere, vuelve a entrar en pánico antes **durante el resto de la batalla**; conviene darle tareas tranquilas. A una tripulación que pierde su vehículo le pasa siempre.
- Caer depende de cuatro cosas: fuego y bajas, **si tiene un jefe cerca**, experiencia y ánimo general del ejército.
- **Fanáticos:** algunas unidades nunca se quiebran, y el jugador no sabe cuáles son.

**Seis niveles de experiencia:** conscripto, verde, regular, veterano, muy veterano y élite. La experiencia mejora el ánimo, la puntería, la velocidad para obedecer y **cansarse menos**.

**No se sube de nivel en una batalla.** El manual lo justifica así: hacen falta mucho más que unas horas de combate para ser veterano. Cada unidad llega con su nivel puesto.

**El jefe** tiene un radio y cuatro cualidades, de 0 a +2: mando (alcance), combate (puntería), ánimo y sigilo. **Cada punto equivale a un nivel más de experiencia** para quien está bajo su mando. Si muere el jefe del pelotón, sus escuadras quedan sin mando salvo que un superior esté cerca, y tardan más en obedecer.

**Cansancio en cinco pasos:** descansado → listo → cansándose → cansado → exhausto.

- Cansado o exhausto **no puede correr ni asaltar**, y tira peor.
- Los cansados también entran en pánico antes.
- De listo a descansado, menos de un minuto quieto. Exhausto, 10 minutos o más.
- El barro y el peso cansan más.
- Aparte, cada unidad tiene un estado físico: en forma, debilitada o fuera de forma. Un veterano con demasiado tiempo en el frente puede estar agotado.

**En los juegos nuevos de la serie** (b): cada soldado tiene sus propios valores dentro de la escuadra, la **motivación** (cuánto quiere pelear) está separada de la experiencia, y las bajas dejan un estrés que dura más que la supresión.

### 4.2 Close Combat (1996)

El primero en tiempo real que trató a cada soldado como una mente. Sigue seis cualidades: físico, mental, liderazgo, moral, experiencia y puntería. Y cuatro estados **separados**: salud, supresión, moral y emoción.

| Emoción | Qué hace |
|---|---|
| Fuera de sí | ataca sin cuidarse |
| Fanático | se arriesga por ser héroe |
| Heroico | pelea con decisión |
| Estable | normal |
| En pánico | alguien tiene que reanimarlo |
| En desbandada | abandona el campo |

Lo raro y lo bueno: **el estrés también puede dar valor.** Cansancio en tres pasos: descansado, sin aliento (vuelve rápido) y fatigado.

### 4.3 Classified: France '44

Comandos en la Segunda Guerra. Cada unidad tiene barra de vida **y** barra de moral a la vista. **Casi cualquier disparo gasta moral aunque falle** (b), y por el costado más. El que llega a cero queda quebrado y pierde turnos: el momento para flanquearlo. La moral del grupo sube conversando en el campamento (b).

### 4.4 Burden of Command

*Casi todo (b).* Pone al jugador en el lugar de un capitán estadounidense. La supresión es miedo. Los oficiales tienen **confianza** y la tropa, **lealtad**. Un jefe que se acerca levanta el ánimo, y **reanimar** quita la supresión, pero lo expone. A menudo hay que elegir entre cumplir la misión y cuidar a la gente.

---

## 5. Juegos donde la mente se gasta entre misiones

### 5.1 Ready or Not

Policía táctica moderna, muy cercana a nuestro despeje de edificios.

- Estado mental en cuatro pasos: contento, ansioso, estresado y en crisis. Peor estado, peor rendimiento.
- Ansioso: basta con dejarlo descansar una misión. Estresado: **terapia**, hasta tres misiones afuera. En crisis va solo a terapia, y si no mejora **renuncia**.
- Muerte definitiva, que además golpea el ánimo del resto (b).
- Tras **2 misiones** se destapa el rasgo de cada agente, que **vale para toda la escuadra**:

| Rasgo | Una vez | Repetido hasta 4 |
|---|---|---|
| Veterano: precisión y reacción | +15 % | +40 % |
| Nutricionista: salud | +25 % | +35 % |
| Menos estrés para todos | −20 % | −50 % |
| Negociador: que se rindan al primer grito | +25 % | +60 % |
| Paramédico: evita una muerte (50 %) | 1 agente | 4 agentes |

**Repetir el mismo rinde cada vez menos:** así conviene mezclar gente distinta sin prohibir nada.

### 5.2 Darkest Dungeon

El que mejor mostró el estrés. Barra de 0 a 200.

- **Al llegar a 100 se decide quién es:** 75 % sale una aflicción (egoísta, paranoico…) y contagia estrés a todos; **25 % sale una virtud**, que lo vuelve mejor y anima al grupo.
- **A 200, ataque al corazón.**
- Se descansa entre misiones, y mientras tanto no está disponible.

La lección: el quiebre puede salir **para bien**, y esos momentos son los que el jugador cuenta después.

### 5.3 Battle Brothers

- Cinco estados: confiado, firme, vacilante, quebrándose y huyendo. Cada susto es una prueba de valentía que baja un escalón; cada triunfo puede subirlo.
- Los compañeros al lado ayudan (+3 de valentía cada uno) y los enemigos al lado asustan (−3).
- Subir de nivel cuesta cada vez más: 200 puntos el segundo nivel, 2.000 el quinto y 15.000 el undécimo.
- Heridas permanentes y rasgos que ya trae cada persona según su oficio anterior (b).

### 5.4 Jagged Alliance 3

- La moral de cada mercenario le da más o menos acciones por turno.
- **Se llevan bien o mal entre ellos:** compartir escuadra con quien detestan les baja la moral.
- Cuatro niveles de energía, y descansar es una tarea que ocupa tiempo (b).

### 5.5 Phoenix Point

- Los puntos de voluntad se gastan **para usar habilidades** y también cuando muere un compañero. Sin voluntad, pánico. Es una reserva con dos usos: quien la gasta toda para lucirse queda sin defensa contra el miedo.
- Cansancio de 40 puntos: baja 2 por turno, hasta 10 por misión.

### 5.6 Otros, más breves

- **Xenonauts 2** (b): el estrés se acumula tras cada misión y la valentía del **jefe** suma o resta a la de todos. Las medallas mejoran a quien las gana.
- **Door Kickers** (b): cada agente sube por su cuenta, y **la suma de todos sube el nivel de la escuadra**, que da puntos para un árbol de entrenamiento común. En el segundo (página leída) los *Rangers* llegan a 30 puntos, que no alcanzan para todo, y dentro de la campaña lo elegido no se cambia.
- **Valkyria Chronicles** (b): cada soldado tiene compañeros que le caen bien y rinde mejor a su lado.

---

## 6. Qué cambia en nuestra propuesta

> El plan vigente está en el [documento 24](24-rangos-veterania-y-fuerzas-especiales.md). El usuario ya decidió que convertirse en fuerzas especiales **no quita hombres**: son un grupo de al menos 3 escuadras que se relevan.

*Opinión propia, sobre la [parte 6 del documento 22](22-investigacion-xcom.md#6-propuesta-para-nuestro-juego).*

### 6.1 Lo que se confirma

- **Dos escalas separadas**, veteranía y jerarquía: Long War of the Chosen lo hace así y funciona.
- **Pocos niveles.** Los juegos en tiempo real usan 3 o 4. Nuestros 5 son el máximo razonable.
- **Mejoras cortas en números, largas en cosas nuevas.**
- **Nada de dispararle a los suyos.** Hasta el mod más duro quitó casi todos los pánicos al azar.

### 6.2 Lo que cambiaría

| Antes (doc 22) | Ahora sugiero | De dónde sale |
|---|---|---|
| El jefe protege la moral a 15 m | Además **suma un nivel de veteranía** a quienes tiene a la vista y cerca. Dos jefes no se suman | Steel Division 2, Combat Mission |
| La cohesión sube peleando juntos | Sube **peleando con el mismo jefe**, con un tope. Si cambia el jefe, baja un poco | Long War of the Chosen |
| Fogueado mejora la reacción | Fogueado también **da algo nuevo** propio de su puesto (médico, ametrallador, zapador…) | Company of Heroes 2 |
| Marca mental solo si hay campaña | Marca de **«nervioso»** dentro de la batalla: quien se quebró cae antes la próxima vez | Combat Mission |
| Cansado corre menos | **Tres pasos:** fresco, agitado y cansado. El cansado no corre y tira peor; el barro y cargar a un herido cansan más; el veterano se cansa menos | Combat Mission, Close Combat |
| Fuerzas especiales, con cupo de una o dos | Además **menos hombres** (5) y **peores en el choque abierto**: ganan sorpresa, visión y herramientas | Afghanistan '11, Wargame, Defilade |
| No se hablaba de reemplazos | Un recluta que entra **baja el nivel de la escuadra**; si muere entera, se pierde todo | Total War, Terminator |
| El quiebre siempre es malo | Una vez cada tanto, el soldado de mucho temple **se crece** en lugar de quebrarse y calma a los de al lado | Darkest Dungeon, Close Combat |

### 6.3 Cómo se vería convertir una escuadra en fuerzas especiales

1. La ficha muestra una barra: «Fuerzas especiales: 22 de 30 min · 3 de 4 expertos».
2. Al completarla aparece el botón. Eliges el tipo: asalto, reconocimiento o sabotaje.
3. La escuadra vuelve a la retaguardia un rato a reequiparse. **No es instantáneo ni en pleno combate.**
4. Quedan los 5 mejores; el resto forma la base de otra escuadra y **enseña a los nuevos**. Así no se pierde a nadie y el ejército gana algo.
5. Vuelve con insignia, equipo y órdenes que las demás no tienen.

### 6.4 Lo que no tomaría

- **Días de hospital y terapia:** no tienen sentido en una sola batalla. Quedan para la campaña.
- **Árboles grandes de habilidades:** en tiempo real no hay tiempo de leerlos.
- **Perder el control a cada rato.** Quieres mandar soldado por soldado; el estado de ánimo debe avisar antes y quitar el control solo al final, como ya hace nuestra moral.
- **Mejoras grandes de puntería.** El +60 % de *Wargame* haría inútil al recluta.

---

## 7. Dos preguntas nuevas

> Contestadas por el usuario el 27/12/2026: ver el [documento 24](24-rangos-veterania-y-fuerzas-especiales.md), partes 2 y 9.

Se suman a las siete del [documento 22](22-investigacion-xcom.md#7-lo-que-tienes-que-decidir), que siguen abiertas.

8. **¿Con qué veteranía llegan las escuadras?** *Combat Mission* sostiene que nadie se vuelve veterano en una tarde, y *Gates of Hell* muestra que en una partida suelta casi no se llega a subir. Recomiendo una mezcla: que puedas elegir escuadras novatas (completas) o veteranas (con menos hombres), y que en la batalla suban uno o dos niveles. Así llegar a fuerzas especiales es posible sin convertir a un recluta en élite en media hora.
9. **¿La conversión quita hombres a la escuadra?** Recomiendo que sí, con los demás pasando a otra escuadra.

**Si quieres empezar sin decidir todo:** el primer paso sirve sea cual sea la respuesta. Es la veteranía de cada soldado, con mejoras chicas y su insignia en la ficha, más el jefe que suma un nivel a los suyos.

---

## 8. Fuentes

**XCOM 2 y sus mods.** UFOpaedia, Long War of the Chosen: [mecánicas](https://www.ufopaedia.org/Mechanics_(LWOTC)), [soldados](https://www.ufopaedia.org/Soldier_Overview_(LWOTC)), [oficiales](https://www.ufopaedia.org/index.php/Officers_(LWOTC)), [escuela de tácticas](https://www.ufopaedia.org/Guerrilla_Tactics_School_(LWOTC)), [refugios](https://www.ufopaedia.org/index.php/Haven_Management_(LWOTC)), [infiltración](https://www.ufopaedia.org/Infiltration_(LWOTC)). [Código de Long War of the Chosen](https://github.com/long-war-2/lwotc). [Wiki de Covert Infiltration](https://github.com/WOTCStrategyOverhaul/CovertInfiltration/wiki) (avisa que puede estar desactualizada). [Lista de mods de TheGamer](https://www.thegamer.com/xcom-2-war-chosen-best-mods/) (2021). Solo resumen: [RPG Overhaul](https://steamcommunity.com/sharedfiles/filedetails/?id=1280477867) y [su versión para la expansión](https://steamcommunity.com/sharedfiles/filedetails?id=1647151850), [Unique Traits](https://steamcommunity.com/workshop/filedetails/?id=3823755168), [More Traits](https://steamcommunity.com/sharedfiles/filedetails/?id=1391397185), [colección con Starting Traits](https://steamcommunity.com/workshop/filedetails/?id=1122839748), [Soldier Development](https://steamcommunity.com/sharedfiles/filedetails/comments/1337050242), [Soldier Conditioning](https://steamcommunity.com/sharedfiles/filedetails/comments/2387058090).

**Tiempo real.** [Veteranía en los juegos de estrategia](https://waywardstrategy.com/2020/11/05/killing-for-that-promotion-veterancy-systems-in-rts/) (Wayward Strategy), [guía de veteranía de Company of Heroes 2](https://www.coh2.org/guides/29892/the-company-of-heroes-2-veterancy-guide), [Steel Division 2](https://www.gamepressure.com/steel-division-2/experience-leaders-and-commanders/zbc6a1), [Wargame](https://www.gamepressure.com/wargameairland/experience-and-morale/z5583e), [Regiments](https://www.gamepressure.com/regiments/unit-statistics/z91031d), [Gates of Hell, foro](https://steamcommunity.com/app/400750/discussions/0/2981907749278967859), [Terminator](https://www6.slitherine.com/news/terminator-dark-fate-defiance-spotlight-1-strategic-gameplay), Defilade: [escuadras](https://defilade.pro/guides/squads) y [moral](https://allthings.how/defilade-frontlines-morale/), Total War: [ánimo y cansancio](https://www.gamepressure.com/total-war-warhammer-2/leadership-and-exhaustion/zba33d) y [experiencia](https://www.gamepressure.com/total-war-warhammer-2/replenishment-and-experience-of-units/z0a339). Solo resumen: [Afghanistan '11](https://tvtropes.org/pmwiki/pmwiki.php/VideoGame/Afghanistan11), [Company of Heroes 3, guía](https://www.pcinvasion.com/?p=353582) y [cambios](https://steamcommunity.com/sharedfiles/filedetails/changelog/2994952108), [Regiments, operaciones](https://naguide.com/?p=42304).

**Miedo y conducta.** [Manual de Combat Mission: Barbarossa to Berlin](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/3843560/manuals/7436ac4733c5aaf22be862782209bfb6ba1567ff/CM2_Manual.PDF), Close Combat: [cansancio](https://www.manualsdir.com/manuals/124140/microsoft-close-combat.html?page=4), [cualidades](https://www.manualsdir.com/manuals/124140/microsoft-close-combat.html?page=21) y [estados](https://manualsdump.com/en/manuals/microsoft-close_combat/284130/27), [Classified: France '44](https://www.pcgamer.com/games/strategy/classified-france-44-review) (leída en parte) y [su editor](https://www.team17.com/games/classified-france-44/), [Burden of Command](https://turnbasedlovers.com/overview/burden-of-command-pc-turn-based-game). Solo resumen: [Combat Mission moderno](https://www.thefewgoodmen.com/thefgmforum/goto/post?id=239477), [Burden of Command en Steam](https://store.steampowered.com/app/887490/Burden_of_Command/).

**Mente entre misiones.** Ready or Not: [rasgos](https://gamesfuze.com/guides/ready-or-not-officer-traits-guide/) y [modo comandante](https://itemlevel.net/ready-or-not-commander-mode-guide-in-1-0-roster-therapy-traits/); Darkest Dungeon: [estrés](https://www.gamepressure.com/darkestdungeon/stress/za759e) y [virtudes](https://darkestdungeon.wiki.gg/wiki/Virtue); Battle Brothers: [moral](https://battlebrothersgame.com/?p=883), [atributos](https://www.magicgameworld.com/?p=3693) y [ventajas](https://gamerofpassion.com/battle-brothers-perk-guide/) (leída en parte); [Jagged Alliance 3](https://commonsensegamer.com/jagged-alliance-3-morale-guide/); Phoenix Point: [guía](https://forums.snapshotgames.com/t/a-comprehensive-guide-for-playing-phoenix-point-or-an-attempt-at-one/10188/2) y [atributos](https://phoenixpoint.wiki.fextralife.com/Stats); [Door Kickers 2](https://doorkickers.net/door-kickers-2/doctrine/). Solo resumen: [Xenonauts 2](https://hoodedhorse.com/wiki/Xenonauts_2/Soldiers), [Door Kickers](https://doorkickers.fandom.com/wiki/Category:Doctrines), [Valkyria Chronicles 4](https://twinfinite.net/guides/valkyria-chronicles-4-tips-tricks-for-beginners/), [energía en Jagged Alliance 3](https://rpgcodex.net/article.php?id=12213).

## 9. Lo que no se encontró o quedó dudoso

- **Las páginas de los mods en Steam no se dejaron leer** (Steam limitó las consultas). De RPG Overhaul y de los mods de rasgos solo hay resúmenes, y no pude comprobar cuántos los usan ni si siguen al día.
- No encontré cuánta experiencia pide *Afghanistan '11* ni qué cuesta la conversión.
- *Combat Mission* moderno: sus foros rechazan la lectura automática. Los datos completos son del juego de 2003.
- *Company of Heroes 3*: no encontré si curar o reparar da experiencia.
- *Phoenix Point*: dos fuentes no coinciden en cuántas acciones pierde el cansado.
- *Broken Arrow* y *Syrian Warfare*: nada concreto sobre experiencia o moral. Del segundo, solo que las unidades pasan de una misión a otra (b).
- No investigué *XCOM: Chimera Squad*, *Men of War II*, *WARNO* ni *Graviteam Tactics*.

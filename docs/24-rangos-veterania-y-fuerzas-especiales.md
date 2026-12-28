# 24 — Plan de rangos, veteranía y fuerzas especiales

**Estado: en planificación, versión 4 (27/12/2026). Nada de esto está implementado.** Es el plan que se va puliendo con el usuario. Las investigaciones están en los documentos [22](22-investigacion-xcom.md) y [23](23-investigacion-mods-y-otros-juegos.md); **donde no coincidan con este, manda este.** Dónde se pelea y cómo se eligen las misiones está en el [documento 25](25-mapa-de-ucrania-y-misiones.md).

- ✅ **Decidido** por el usuario.
- 🔸 **Propuesto** por mí: queda así si no dices lo contrario.
- Tus respuestas están resumidas en la [parte 13](#13-lo-que-ya-contestaste).

Los números son puntos de partida para probar, no valores finales. **Todo se cuenta en partidas, no en minutos.** ✅

---

## 1. La idea en una página

1. **Cada partida es una batalla.** ✅ Entre una y otra estás en el **cuartel**, con tus escuadras.
2. Cada escuadra nueva trae **un sargento y cinco soldados**. ✅
3. Pelear los hace mejores y les abre ascensos. **Lo que ganan lo conservan** de una batalla a otra. ✅
4. **El que muere, muere para siempre.** ✅
5. Las escuadras se desgastan. Después de cada batalla **tú cambias cuáles van y cuáles descansan**. ✅
6. Si te va mal en plena batalla, puedes pedir **refuerzos** o **extracción**. ✅
7. La escuadra que cumple los requisitos **funda las fuerzas especiales**, y otras se suman hasta ser al menos 3. ✅

El ciclo:

```text
CUARTEL ──► misión en el mapa ─► elegir escuadras ──► BATALLA ──► resultado
   ▲                                                              │
   └── curar, descansar, reponer, ascender, relevar  ◄────────────┘
```

---

## 2. Las escuadras

### 2.1 Cómo llegan ✅

| Puesto | Cantidad | Jerarquía (ambos bandos) | Veteranía inicial 🔸 |
|---|---|---|---|
| Líder | 1 | Sargento | Fogueado |
| Tropa | 5 | Soldado (en Rusia, soldado raso) | Novato |

### 2.2 Cuántas tienes 🔸

- Empiezas con **5 escuadras comunes** (30 hombres) y puedes llegar a **8**.
- A cada batalla van **2 a 4**, según la misión. Las demás descansan.
- **Los reemplazos son gratis, pero novatos.** Lo que se pierde al morir alguien es su experiencia, no la posibilidad de seguir jugando.

### 2.3 Escuadras veteranas de apoyo ✅

En algunas misiones, el ejército te **presta** una escuadra veterana solo por esa batalla. 🔸 La misión dice cuántas hay (de 0 a 2) y cuáles. Se eligen al preparar la batalla.

---

## 3. Dos escalas: cómo pelea y quién manda 🔸

- **Veteranía:** cómo pelea. Cinco niveles.
- **Jerarquía:** quién manda. Los rangos reales que ya están en el juego.

### 3.1 Los cinco niveles

| Nivel | Puntos | Mejora en números | Lo nuevo que sabe hacer |
|---|---|---|---|
| **Novato** | 0 | exactamente como hoy | — |
| **Fogueado** | 90 | muy chica | **Sangre fría:** con supresión leve sigue cumpliendo la orden |
| **Veterano** | 300 | chica | **Calmar:** ayuda a rehacerse al compañero asustado que tiene al lado |
| **Experto** | 650 | media | **Especialidad:** eliges una |
| **Élite** | 1400 | media | **Instructor:** los novatos de su escuadra aprenden 25 % más rápido |

**El novato es el soldado de hoy.** Nadie empeora: el sistema solo suma.

### 3.2 Cuánto mejora

| | Fogueado | Veterano | Experto | Élite |
|---|---|---|---|---|
| Tarda menos en reaccionar | 5 % | 12 % | 20 % | 25 % |
| Dispersa menos | 4 % | 10 % | 16 % | 20 % |
| Le afecta menos la supresión | 8 % | 16 % | 24 % | 30 % |
| Pierde menos moral por cada susto | 10 % | 20 % | 28 % | 35 % |
| Recarga más rápido | — | 5 % | 10 % | 15 % |
| Se desgasta menos por batalla ✅ | 10 % | 20 % | 33 % | 43 % |

**La vida no cambia nunca.** Una bala mata igual a un novato y a un élite.

**Cómo sabremos si está bien:** en un duelo parejo, un élite debe ganarle a un novato unas 65 de cada 100 veces. Si gana 90, los novatos dejarían de servir y hay que bajar los números.

### 3.3 Cuatro capacidades por soldado

Además del nivel, cada uno tiene **cuatro capacidades** ✅. Dos veteranos pueden ser distintos: uno tira mejor, otro entra mejor a las casas.

| Capacidad | Qué mejora 🔸 |
|---|---|
| **Puntería** | dispersa menos y corrige antes entre disparos |
| **CQB** | entra, gira y reacciona más rápido dentro de edificios |
| **Inteligencia bajo ataque** | se da cuenta antes de dónde viene el fuego y llega antes a una buena cobertura |
| **Aguante** | le afecta menos la supresión y pierde menos moral |

Cómo suben 🔸:

- Cada una tiene **marcas, de 0 a 5**. Cada marca mejora un 2 %, sumado a lo del nivel.
- **Al subir de nivel**, gana una marca en lo que más hizo en batalla.
- **Con un instructor**, gana marcas mientras descansa (parte 8.5).
- **El nivel pone el tope:** 1 marca por capacidad el Novato, 2 el Fogueado, 3 el Veterano, 4 el Experto y 5 el Élite. Nadie se vuelve un as sin pelear.

Un élite con todo al máximo debería ganarle a un novato unas **70** de cada 100 veces. Si pasa de ahí, cada marca vale menos.

### 3.4 Especialidades del Experto

Una por soldado y sin repetir en la escuadra.

| Especialidad | Qué hace mejor | Hoy |
|---|---|---|
| Médico | Trata heridos el doble de rápido | se puede hacer ya |
| Zapador | Brechas, minas y trincheras más rápido | se puede hacer ya |
| Granadero | Lanza más lejos y más preciso | se puede hacer ya |
| Apoyo | Su fuego suprime más y por más tiempo | se puede hacer ya; mejor con ametralladora propia |
| Tirador | Más alcance y precisión quieto | **necesita un arma nueva** |
| Operador de dron | Reconocimiento | **necesita los drones** |

La eliges tú, en el cuartel. El juego sugiere una según lo que ese soldado más hizo.

---

## 4. Con qué se gana experiencia 🔸

Se suma durante la batalla y **los ascensos se dan al terminar**, en el cuartel. Como mucho un nivel por batalla.

| Acción | Puntos |
|---|---|
| Entrar en combate en esa batalla | 30, una vez |
| Baja enemiga | 10 |
| Ayudar en una baja (herir o suprimir a quien cae) | 5 |
| Suprimir para que otros avancen | 3 por vez |
| Aguantar un ataque sin quebrarse | 3 por vez |
| Rescatar o salvar a un herido | 15 |
| Despejar una habitación / un edificio | 5 / 10 |
| Destruir un vehículo | 30, repartidos |
| Ganar la batalla | 20 a cada uno |

**Reglas:** la supresión cuenta solo si había un enemigo de verdad; los rendidos no dan puntos; cada fuente tiene un máximo por batalla; **3 de cada 10 puntos van a toda la escuadra**, así el médico y el que cubre también suben.

### Cuántas batallas lleva

| Tipo de soldado | Puntos por batalla | Fogueado | Veterano | Experto | Élite |
|---|---|---|---|---|---|
| Peleó poco | 75 | 2 | 4 | 9 | 19 |
| **Normal** | **136** | **1** | **3** | **5** | **11** |
| Destacado | 236 | 1 | 2 | 3 | 6 |

---

## 5. Jerarquía: quién manda 🔸

Se asciende con **veteranía + un puesto libre**. Una escuadra no puede tener seis sargentos.

| Puesto | Cuántos | Pide | Azul (Ucrania) | Rojo (Rusia) |
|---|---|---|---|---|
| Tropa | los demás | — | Soldado | Soldado raso |
| Tropa con experiencia | sin límite | Fogueado | Soldado superior | Cabo |
| Segundo al mando | 1 por escuadra | Veterano | Sargento menor | Sargento menor |
| **Líder de escuadra** | 1 por escuadra | — | **Sargento** | **Sargento** |
| Líder con experiencia | el mismo | Experto | Sargento superior | Sargento superior |
| Jefe de las fuerzas especiales | 1 | Experto, con 3 escuadras en el grupo | Teniente | Teniente |

### El líder

- **Vale un nivel más de veteranía** para los que tiene a la vista y a menos de 15 m. Dos líderes no se suman, y a él no lo mejora.
- Su muerte baja la moral de los suyos el doble que la de otro.
- **Si cae, manda el segundo**; si no hay, el más veterano. Durante unos segundos la escuadra queda sin el apoyo del líder, pero **sigue obedeciéndote**.
- En el cuartel decides quién queda de líder.

### La escuadra

- **Nivel:** el promedio de sus miembros. **Nueva → Operativa → Curtida → Veterana → Fuerzas especiales.** Un novato que entra lo baja.
- **Cohesión:** sube en cada batalla con el mismo líder; baja con cada muerto y cada nuevo. Alta: se cubren mejor, se rehacen antes y entran más coordinados a los edificios.

---

## 6. Durante la batalla: aliento y moral 🔸

| | Qué es | Se gasta | Vuelve |
|---|---|---|---|
| **Aliento** | El cansancio del momento | corriendo, cavando, arrastrando a un herido; más en barro | quieto, en segundos |
| **Moral** | El miedo (**ya existe**) | bajas cerca, supresión, quedar solo | con calma y compañeros |

El aliento es suave: sirve para que no crucen el mapa a la carrera, no para frenarte.

**Nervioso:** quien se quebró queda nervioso. La próxima vez se quiebra antes. Se cura en el cuartel.

**Crecerse:** rara vez, un Experto o Élite que estaba por quebrarse hace lo contrario: recupera la moral y calma a los de al lado. Como mucho una vez por batalla.

### El desgaste no cambia en plena batalla

Una escuadra pelea toda la partida con el estado que tenía **al empezar**. Lo que se desgastó se suma al final. Así nunca se te cae una escuadra a mitad de un asalto, que es lo que mataría la jugabilidad.

---

## 7. Refuerzos y extracción ✅

Para cuando estás perdiendo mucha gente. Los dos se piden desde el panel del comandante.

### 7.1 Refuerzos

- Son **escuadras comunes** ✅, a pie o como **infantería mecanizada**: una escuadra dentro de un Bradley (o de un BTR o un BMP, en el bando rojo).
- La mecanizada entra por un camino, baja donde marcas y **el vehículo se queda a pelear**. 🔸
- Salen de **tus propias escuadras del cuartel**, las que habías dejado descansando ✅: salvarte hoy cuesta descanso mañana. Si no te queda ninguna, el ejército te presta una de novatos.
- Siempre hay **un pedido**. Se habilita **otro si perdiste un tercio de tu gente**. 🔸
- Tardan en llegar, con cuenta atrás a la vista, y entran por el borde del mapa. Los pueden emboscar.

En los botones se llamará **REFUERZOS**, porque APOYO ya es la orden de cubrir con fuego.

### 7.2 Extracción

1. La pides y **marcas el punto** en el mapa. ✅ El juego avisa si un vehículo no puede llegar.
2. Un compañero marca el lugar con humo y llega el transporte. 🔸
3. Suben los que lleguen: los sanos caminando y **los heridos arrastrados**, como ya hace la evacuación médica.
4. El vehículo se va por el borde del mapa. Lo que subió, **se salvó**.

**Puedes sacar a una sola escuadra y seguir peleando con las demás**, o retirarte del todo.

| Qué pasa | Resultado 🔸 |
|---|---|
| Destruyen el transporte | Se pierde lo que llevaba. El segundo pedido tarda más |
| Hay enemigos en el punto | El vehículo espera cerca hasta que lo despejes o elijas otro |
| Sacas a todos | **Retirada:** no ganas la misión, pero tu gente vuelve |
| Pierdes con gente en el mapa | Los que caminan se dispersan y vuelven más desgastados; **los caídos quedan prisioneros** |

**Los prisioneros** no están muertos: puede aparecer una misión especial para rescatarlos. Es un trabajo ideal para las fuerzas especiales.

*Opinión: la extracción es lo que le da peso a la muerte definitiva. Tres hombres con cinco batallas encima valen más que un objetivo.*

---

## 8. El cuartel, entre batallas

### 8.1 Qué haces ahí

- Ves cómo quedó cada soldado y das los ascensos.
- **Cambias las escuadras a mano** ✅: cuáles van y cuáles descansan.
- Repones bajas con novatos o pasas gente de una escuadra a otra.
- Eliges especialidades y, cuando se puede, conviertes a fuerzas especiales.

### 8.2 Puntos de recuperación

Las escuadras que se quedan **ganan puntos de regeneración, curación y descanso**. ✅ Cómo funcionaría 🔸:

| | Puntos por batalla |
|---|---|
| La que **descansó** | 6 |
| La que **peleó** | 1 |
| Todas, si ganaste | +1 |

Se reparten entre tres cosas:

| | Cada punto |
|---|---|
| **Descanso** | quita 10 de desgaste a toda la escuadra |
| **Curación** | cura a un herido leve; un herido grave necesita 3 |
| **Regeneración** | le quita lo nervioso a un soldado, o sube 10 la cohesión |

El juego los reparte solo, con lo más urgente primero, y **tú puedes cambiarlo**.

**Heridos** 🔸: el leve puede ir a la batalla, pero rinde menos. El grave no va hasta curarse. Quien perdió un brazo o una pierna **no vuelve al frente**: queda como instructor (parte 8.5).

### 8.3 Desgaste ✅

Va de 0 a 100. Baja poco a poco peleando seguido y se arregla descansando.

| Estado | Desgaste | Efecto en la batalla 🔸 |
|---|---|---|
| Fresco | menos de 40 | ninguno |
| Gastado | 40 a 74 | pierde moral algo más rápido, recupera más lento el aliento |
| Agotado | 75 o más | además reacciona más lento y se quiebra antes |

**Mejora con la experiencia, y en las fuerzas especiales es mucho menor.** ✅ Si una escuadra peleara todas las batallas sin descansar nunca:

| Nivel | Desgaste por batalla | Llega gastada a la… | Llega agotada a la… |
|---|---|---|---|
| Novato | 30 | 3.ª batalla | 5.ª |
| Fogueado | 27 | 4.ª | 6.ª |
| Veterano | 24 | 4.ª | 7.ª |
| Experto | 20 | 5.ª | 9.ª |
| Élite | 17 | 7.ª | no llega |
| **Fuerzas especiales** | **14** | **no llega** | **no llega** |
| Fuerzas especiales en misión especial | 21 | 5.ª | 8.ª |

**Con descansar una de cada tres batallas, incluso los novatos se mantienen bien.** El desgaste obliga a rotar de vez en cuando, no castiga.

### 8.4 El cuartel mejora con el tiempo ✅

Empieza sencillo. Con cada victoria puedes mejorar una cosa 🔸:

| Mejora | Qué da |
|---|---|
| Enfermería | +2 puntos que solo sirven para curación |
| Barracas | +2 puntos que solo sirven para descanso |
| Campo de entrenamiento | los novatos llegan con 30 puntos de experiencia |
| Más lugar | una escuadra más, hasta 8 |

### 8.5 Los instructores ✅

El que perdió un brazo o una pierna se queda en el cuartel y **enseña a una escuadra que descansa**. ✅ Sube su veteranía y sus capacidades: puntería, CQB, inteligencia bajo ataque y aguante. ✅

Cómo funcionaría 🔸:

1. Le asignas una escuadra que descansa y **eliges qué enseña**: una de las cuatro capacidades.
2. Al terminar la batalla, cada alumno gana **una marca** en esa capacidad y algo de experiencia:

| Nivel del instructor | Experiencia por alumno | Enseña hasta |
|---|---|---|
| Novato o Fogueado | 15 | 2 marcas |
| Veterano | 25 | 3 marcas |
| Experto | 35 | 4 marcas |
| Élite | 45 | 5 marcas |

- Una batalla normal da unos 136 puntos: **pelear sigue enseñando mucho más**.
- **Nadie aprende más de lo que él sabe**, ni pasa el tope de su propio nivel.
- Una escuadra tiene un solo instructor a la vez. Con varios, entrenas varias escuadras.
- Entrenar no quita descanso: se recuperan igual.

Así, descansar deja de ser tiempo perdido y rescatar a un herido grave **siempre** sirve de algo. Sus alumnos lo llevan en la ficha: «formado por el sargento Koval».

### 8.6 Si pierdes ✅

- **La historia sigue con lo que te quedó.** No se repite la batalla.
- Si no queda nadie, **el ejército manda otra compañía, que empieza de cero**: nunca estuvo en combate.
- 🔸 Lo que ya pasó en el mapa no se borra. La compañía nueva hereda el frente como quedó, el cuartel y los instructores.

**La muerte tiene que pesar: esa es la dificultad del juego.** ✅

| Dificultad 🔸 | Qué cambia |
|---|---|
| **Novato** ✅ | Puedes reiniciar una batalla |
| **Normal** | No se reinicia. El juego guarda solo y lo que pasó, pasó |

Nadie recibe más vida ni mejor puntería por la dificultad: solo cambia si puedes volver atrás.

---

## 9. Las fuerzas especiales

### 9.1 La primera escuadra funda el grupo ✅

| Requisito | Cuánto |
|---|---|
| Batallas de la escuadra | 5 ✅ |
| Veteranía de sus miembros 🔸 | al menos 4 de los 6 son Expertos, incluido el líder |
| Cohesión 🔸 | alta |

- Se convierte en el cuartel, cuando tú lo decides. 🔸
- **No se pierde ningún hombre.** ✅ Los que todavía no son Expertos entran como aspirantes.

### 9.2 Las demás se suman ✅

**Cada escuadra que se suma recibe como líder a un hombre de la primera**, porque ya tiene experiencia en las fuerzas especiales. ✅

**Las dos escuadras se intercambian un hombre, un líder por un Experto, así ninguna queda incompleta.** ✅ Paso a paso:

1. Eliges quién sale de la escuadra fundadora. No puede ser su líder.
2. Asciende a **sargento superior** y pasa a mandar la escuadra nueva.
3. **A cambio**, un Experto de la escuadra nueva pasa a la fundadora. Las dos siguen con 6.
4. El sargento que la mandaba queda como **segundo**.

Como ya traen un líder con experiencia, a las que se suman se les pide un poco menos: **4 batallas y 3 Expertos**. 🔸

```text
        Escuadra 1 (fundadora)
          │              │
     líder para     líder para
          ▼              ▼
     Escuadra 2     Escuadra 3
```

Todas las fuerzas especiales descienden de la primera. Su ficha lo muestra: «formada por el sargento Koval, de la escuadra 1».

### 9.3 El grupo

| Escuadras | Estado 🔸 |
|---|---|
| 1 o 2 | **En formación:** hacen misiones especiales de uno o dos equipos |
| **3** ✅ | **Operativo:** hacen cualquier misión especial. El líder más veterano asciende a teniente |
| 4 | Reforzado: el máximo |

Un solo grupo por ejército. **Una escuadra especial no se completa con novatos:** hay que pasarle un Experto o esperar.

### 9.4 El relevo: a mano, después de la partida ✅

En el cuartel eliges qué equipos van y cuáles descansan. Aguantan mucho más que las comunes, pero **las misiones especiales desgastan una vez y media más** 🔸, y sus heridos también necesitan curarse. Por eso hacen falta tres.

### 9.5 Uno, dos o tres equipos según la misión ✅

| Equipos | Ejemplos 🔸 | Lo que arriesgas |
|---|---|---|
| **1** | Reconocer una posición, marcar blancos para la artillería | poco; los otros dos descansan |
| **2** | Rescatar prisioneros, volar un depósito | queda uno fresco |
| **3** | Tomar un puesto de mando fortificado | **nadie descansa**: a la siguiente llegan más gastados |

En una misión común también puedes llevar equipos especiales, junto a las escuadras comunes.

### 9.6 Base común y equipo distinto ✅

**Lo que saben todas** 🔸:

- **Entrada sincronizada:** por dos lados a la vez, a tu señal.
- **Despeje avanzado:** el nivel de combate en interiores que dejamos fuera a propósito para la tropa común.
- **Marcha sigilosa** más rápida y más difícil de detectar.
- **Fuego coordinado:** esperan, eliges blancos y tiran todos juntos.

**Lo propio de cada equipo** 🔸:

| Equipo | Lo propio |
|---|---|
| **Asalto** | Cargas en paredes, granadas aturdidoras, entrada desde el techo |
| **Reconocimiento** | Ve más lejos, marca blancos para la artillería sin exponerse |
| **Sabotaje** | Minas y cargas a distancia contra vehículos y puentes |

**Para que no sean invencibles:** mueren de un tiro como cualquiera, reponer a uno cuesta un Experto y hay un solo grupo.

---

## 10. El enemigo ✅

- **Depende de la misión** ✅: soldados comunes, experimentados, veteranos o fuerzas de operaciones especiales. No sube porque tú subas.
- Usa los mismos niveles y las mismas mejoras. 🔸
- La ficha de la misión avisa lo que se sabe: «se sospechan fuerzas especiales». 🔸
- También puede retirarse. 🔸 Ves su nivel solo cuando lo tienes identificado.

## 11. Vehículos 🔸

Más adelante, con las mismas reglas: la tripulación gana veteranía y la conserva; el vehículo destruido se repone y la tripulación muerta no. Mejora la recarga, la reparación y lo que tarda en ver al enemigo. El daño del vehículo **sigue sin empeorar el cañón ni la mira**, como ya decidiste.

---

## 12. Cómo se vería

**Cuartel**

```text
CUARTEL · batalla 7                                  mejora disponible: 1
──────────────────────────────────────────────────────────────────────────
[VA]        1  FUERZAS ESPECIALES · Asalto    desgaste ██░░░░░░░░  6/6 sanos
[DESCANSA]  2  FUERZAS ESPECIALES · Recon.    desgaste █████░░░░░  5/6 · 1 grave
[VA]        3  CURTIDA                        desgaste ███░░░░░░░  6/6 sanos
[DESCANSA]  4  OPERATIVA                      desgaste ███████░░░  4/6 · 2 leves
[VA]        5  NUEVA                          desgaste ░░░░░░░░░░  6/6 sanos
──────────────────────────────────────────────────────────────────────────
Escuadra 4 · 7 puntos:   descanso 5 · curación 2 · regeneración 0   [cambiar]
```

**Resultado de la batalla**

```text
VICTORIA                                2 muertos · 3 heridos · 1 ascenso
▲ Dmytro Bondar          Veterano → EXPERTO        elegir especialidad
✝ Oleh Kravets           4 batallas · 5 bajas · 2 rescates
★ Escuadra 3             ya puede fundar las fuerzas especiales
```

**Ficha de un soldado**

```text
Sargento Andriy Koval                 EXPERTO  ██░░░░░░░░ 780/1400
Médico · 6 batallas · 6 bajas · 3 rescates · nervioso
```

---

## 13. Lo que ya contestaste

| Pregunta | Tu respuesta ✅ | Dónde está |
|---|---|---|
| ¿Cuántas batallas hasta las primeras fuerzas especiales? | 5 | [parte 9.1](#91-la-primera-escuadra-funda-el-grupo-) |
| ¿Cómo se elige la partida? | En el mapa de Ucrania: eliges la compañía y ves las misiones de su batallón | [documento 25](25-mapa-de-ucrania-y-misiones.md) |
| ¿De dónde salen los refuerzos? | De tus escuadras que descansan; si no quedan, una prestada de novatos | parte 7.1 |
| ¿El intercambio al sumar una escuadra especial? | Un líder por un Experto: ninguna queda incompleta | parte 9.2 |
| ¿Y el que perdió un brazo o una pierna? | Queda como instructor: enseña a la escuadra que descansa | partes 3.3 y 8.5 |
| ¿Y si pierdes? | La historia sigue con lo que quedó | parte 8.6 |

No queda nada abierto, ni aquí ni en el [documento 25](25-mapa-de-ucrania-y-misiones.md#10-lo-que-ya-contestaste).

---

## 14. Orden para construirlo, cuando lo apruebes

| Paso | Qué se hace | Cómo lo compruebas |
|---|---|---|
| 1 | Sargento y soldados al llegar; el mando pasa al segundo | Cae el sargento y la ficha muestra quién quedó a cargo |
| 2 | Experiencia, cinco niveles y pantalla de resultado | Tras un combate, los que pelearon subieron |
| 3 | Mejoras de cada nivel y efecto del líder | 100 duelos: el élite gana unos 65 |
| 4 | **Partida completa:** objetivo, victoria (limpiar y tomar el lugar clave ✅), derrota y final | Se puede ganar y perder |
| 5 | **Cuartel** y guardado de las escuadras | Un soldado vuelve en la batalla siguiente con su historia |
| 6 | Desgaste, heridos, puntos de recuperación y relevo | Una escuadra agotada descansa y vuelve fresca |
| 7 | Extracción y refuerzos mecanizados | Sacas a una escuadra y aparece a salvo en el cuartel |
| 8 | Especialidades, aliento, nervioso, cohesión | El médico trata el doble de rápido |
| 9 | Fuerzas especiales: fundar, sumar, líder heredado | La segunda escuadra queda al mando de un hombre de la primera |
| 10 | Órdenes especiales y misiones de 1, 2 y 3 equipos | Entran por dos lados a la vez |
| 11 | Las cuatro capacidades, instructores, dificultad, mejoras del cuartel, enemigo y tripulaciones | |
| 12 | El [mapa de Ucrania](25-mapa-de-ucrania-y-misiones.md#11-orden-para-construirlo-cuando-lo-apruebes) | El dibujo del país se puede hacer antes; lo demás, después del paso 5 |

**Lo más grande es el paso 4.** Hoy el juego tiene combate, pero todavía no una partida con objetivo, victoria y final. Sin eso no hay «después de la batalla».

## 15. Notas técnicas

- `Veterancy.set_rank` ya existe, reservado para este sistema. Hoy nadie lo llama.
- Un solo servicio escribe la experiencia; la moral la sigue escribiendo únicamente `MoraleService` y la pertenencia, `SquadRoster`. El grupo de fuerzas especiales **contiene** escuadras y no cambia el tamaño de 6.
- `SquadRoster.leader_of` hoy devuelve al primero que está en condiciones. Tiene que elegir por jerarquía y veteranía.
- Los puntos de aparición de los mapas traen 4 soldados de fábrica, no 6. En una batalla del cuartel, las escuadras salen del cuartel y el mapa solo dice dónde.
- El cuartel es el `CampaignRoster` del documento 05: la batalla recibe una copia fija y devuelve un resultado que se aplica **una sola vez**, aunque se cierre el juego en el medio. El mapa del país y los sectores van en el [documento 25](25-mapa-de-ucrania-y-misiones.md). No existe todavía ningún guardado de partida.
- Transporte: Bradley lleva 8 pasajeros; BTR-82A y BMP-2M, 7. Una escuadra de 6 entra completa.
- Extracción: reutiliza la carga de heridos de `VehicleMedevac`. Cada fase con plazo y cancelación; al fallar, libera asientos y órdenes.
- Panel del comandante: hoy F1 artillería, F2 y F3 drones (sin hacer), F4 morteros, F5 humo. Refuerzos y extracción van como tarjetas del mismo panel; faltan sus teclas, porque desde F6 son las de prueba.
- Despeje avanzado: por datos de doctrina (D167), sin duplicar sistemas.
- Niveles, puntos, mejoras, requisitos, equipos y misiones van en fichas de datos, para poder ajustarlos y para los mods.
- Con el sistema apagado, la simulación tiene que dar los mismos resultados que hoy.

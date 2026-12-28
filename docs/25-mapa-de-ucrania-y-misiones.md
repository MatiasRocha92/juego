# 25 — El mapa de Ucrania: frente, inteligencia y misiones

**Estado: en planificación, versión 3 (27/12/2026). Nada de esto está implementado.** Va junto al [documento 24](24-rangos-veterania-y-fuerzas-especiales.md): aquel explica qué pasa con tu gente; este, dónde pelea y por qué.

- ✅ **Decidido** por el usuario.
- 🔸 **Propuesto** por mí: queda así si no dices lo contrario.
- No quedan preguntas abiertas. Tus respuestas están resumidas en la [parte 10](#10-lo-que-ya-contestaste).

---

## 1. La idea en una página

1. Entre batallas ves **Ucrania desde arriba, como un mapa táctico**. ✅
2. Muestra el avance de las fuerzas rusas y lo que se sabe de ellas: bases provisorias, antiaéreos, tanques, rutas de abastecimiento. ✅
3. **Mucho no se sabe**, y se descubre peleando. ✅
4. Eliges una **compañía**, ves dónde está desplegada y qué misiones tiene su **batallón**. ✅
5. Cada batalla cambia el mapa, y **el mapa cambia la batalla siguiente**: si destruiste el depósito, el enemigo llega con menos munición. ✅
6. Lo que haces en un punto **también ayuda en otros**: cortar una ruta debilita todo lo que se abastecía por ella. ✅
7. Los pueblos **conservan los daños** de tus batallas y las **compañías vecinas pelean solas**. ✅

```text
MAPA ──► compañía ──► misiones del batallón ──► preparar ──► BATALLA
  ▲                                                             │
  └── se mueve el frente · se descubre algo · el enemigo responde ◄┘
```

---

## 2. Cómo se hacen esos mapas en la realidad

### 2.1 Quién los hace

| Mapa | Quién | Qué muestra |
|---|---|---|
| **DeepStateMap** | equipo ucraniano | territorio, zona gris, unidades rusas, cuarteles, aeródromos, direcciones de ataque |
| **ISW** | instituto de Estados Unidos | hasta dónde estima que llegó Rusia, zonas de infiltración, informe diario |
| **UA Control Map** (Project Owl) | grupo de voluntarios | control y unidades de los dos bandos, con historial por día desde diciembre de 2022 |
| **Liveuamap** | empresa | sucesos sobre el mapa, cada uno con su fuente |
| **VIINA** | Universidad de Georgetown | quién controla cada localidad, por día, combinando otros mapas y noticias |

### 2.2 Cómo trabajan

1. Reúnen fotos y videos publicados por los dos bandos, imágenes de satélite y partes oficiales.
2. **Ubican cada video**: comparan casas, caminos y árboles con el satélite, y las sombras para saber la hora.
3. Usan satélites que detectan calor (NASA FIRMS) para ver incendios y ataques.
4. Contrastan varias fuentes antes de mover la línea.
5. **A veces publican tarde a propósito**, para no delatar a las tropas ucranianas.

### 2.3 Lo que nos sirve para el juego

- **La línea no es una línea.** Entre los dos hay una zona gris. DeepState pasó en 2026 a usar el gris para «zonas donde los rusos se infiltraron», e ISW también las marca aparte.
- **Dos grados de certeza.** UA Control Map separa «**presencia**» (dicen que hay tropas; un área grande) de «**posición**» (hay pruebas; un punto). Es la mecánica de inteligencia que necesitamos, ya inventada.
- **El mapa puede estar equivocado.** ISW no borra un avance hasta tener pruebas de que ya no están, así que muestra rusos donde quizá no quedan.
- **Las posiciones ucranianas no aparecen.** En Ucrania, difundirlas es delito.
- **Nadie coincide.** Ver los números de abajo.

---

## 3. Cómo avanza el frente en la realidad

*Datos de diciembre de 2026. Los conteos usan métodos distintos.*

| | |
|---|---|
| Largo del frente | unos 1.200 km |
| Bajo control ruso | unos 117.100 km², el 19,4 % de Ucrania con Crimea (DeepState, según Sounding Maps) |
| Avance neto en 2024 y 2025 (ISW) | 3.602 y 4.866 km² |
| Avance neto en 2026, hasta el 10 de diciembre (ISW) | **83 km²** |
| El mismo año, con datos de DeepState | unos 910 km², al 16 de diciembre |
| Lo que afirma Rusia para 2026 | 8.100 km², que los demás conteos no confirman |

En 2026 el frente casi se frenó y Ucrania recuperó terreno, sobre todo en el sur.

**Cómo se pelea hoy, y qué haríamos con eso**

| En la realidad | En el juego 🔸 |
|---|---|
| Los drones hacen de los primeros kilómetros una zona donde moverse es peligroso | Cruzar la zona gris tiene riesgo; llegar de a pocos es más seguro que con vehículos |
| Rusia bombardea, y mientras los defensores se cubren, grupos muy chicos se cuelan | El enemigo puede **aparecer detrás de tu línea**: misiones de limpieza y de defensa |
| Los avances se miden en pueblos y arboledas | Una batalla ganada mueve **un sector**, no un frente entero |
| Los depósitos y cuarteles se alejaron del frente por los ataques de largo alcance | Los blancos valiosos están lejos y piden fuerzas especiales |
| Se usan señuelos y redes sobre los caminos | Muy pocas veces, un dato de inteligencia es **falso** |
| El ejército ucraniano pasó a organizarse en cuerpos, que reúnen brigadas | Tu cadena de mando: compañía → batallón → brigada |

---

## 4. Un frente real al empezar, y después tu historia ✅

La campaña arranca con **el frente de fines de 2026** y desde ahí la historia es la tuya. No se conecta a los mapas reales en vivo, por esto:

| Motivo | |
|---|---|
| Tu avance desaparecería | Si el mapa copia la realidad, da igual que ganes: mañana se corrige solo |
| Permisos | DeepState deja usar su contenido visual citándolo, también para vender, pero **no copiar su mapa tal cual**, y para usar sus datos en un producto comercial hay que pedir permiso. Las condiciones de ISW no las pude leer |
| Que dure | El juego tiene que funcionar sin internet y dentro de diez años |
| Es una guerra en curso | Hay personas reales en esas posiciones |

**Qué es real y qué es inventado:**

- **Real:** todo el dibujo del país (fronteras, relieve, ríos, ciudades, caminos) y el frente de esa fecha, dibujado por nosotros. ✅
- **Inventado** 🔸: los antiaéreos, tanques, depósitos y bases enemigas cambian en cada campaña, siguiendo reglas creíbles: qué va cerca y qué va lejos del frente. No copian lugares reales, y así cada campaña es distinta.
- **Inventadas, con organización real** ✅: las unidades. Por ejemplo, «2.º batallón, 201.ª brigada mecanizada» (antes de usar un número hay que comprobar que no exista).
- Sin personas reales ni crímenes de guerra como jugada. 🔸
- **Se juega solo con Ucrania** por ahora. ✅

Otros juegos sobre esta guerra tuvieron pedidos de prohibición y bloqueos en Steam. Eran juegos rusos acusados de propaganda, un caso distinto, pero muestra que hay que tratar el tema con respeto.

### De dónde saldría el dibujo del mapa

| Qué | Fuente | ¿Se puede vender? |
|---|---|---|
| Fronteras, ríos, ciudades, caminos principales | Natural Earth | Sí, dominio público, sin obligación de citar |
| Relieve | SRTM (NASA) | Sí, dominio público según USGS. **No** usar la versión de CGIAR, que prohíbe vender |
| Relieve, otra opción | Copernicus DEM | Permite distribuir y modificar gratis, con un aviso obligatorio |
| Bosques, campos y pueblos | ESA WorldCover | Sí, citándolo (CC BY 4.0) |
| Pueblos y caminos chicos | OpenStreetMap | Sí, citándolo; si se modifican los datos y se reparten, hay que compartirlos igual |
| Símbolos militares | `milsymbol` | Sí (licencia MIT), con el estándar de la OTAN |
| Línea del frente de una fecha | Dibujo propio, citando la referencia; o VIINA, o permiso de DeepState | A confirmar antes de usarlo |

Descargar cualquiera de estos necesita tu permiso cuando llegue el momento.

---

## 5. Cómo se vería el mapa

### Qué se dibuja y qué se juega ✅

- **Se dibuja Ucrania entera**, con todo lo real. Es lo primero que se hace.
- **Se juega en dos zonas: el este de Járkiv y el norte de Donetsk**, unas **20 batallas en cada una**.
- **Cada zona tiene su propio mapa jugable.** Nunca aparecen juntas en el mismo; solo las ves juntas en el mapa del país.
- El resto del frente se ve y se mueve solo, despacio, pero todavía no se puede elegir. 🔸

### Las dos zonas

En la realidad **están pegadas**: la región de Járkiv termina donde empieza el norte de la de Donetsk, y el río Oskil baja desde Járkiv hasta juntarse con el Siverski Donets, cerca del límite entre las dos.

| | Este de Járkiv | Norte de Donetsk |
|---|---|---|
| Lugares reales | Kúpiansk, Borova, Izium | Limán, Sloviansk, Kramatorsk |
| Terreno | el río Oskil parte la zona en dos; campos con arboledas y pueblos chicos | pinares en suelo de arena, un río con la orilla sur más empinada, ciudades industriales |
| Lo importante | los cruces del río y el nudo de trenes de Kúpiansk | la cadena de ciudades y las alturas |
| A fines de 2026 | Kúpiansk en disputa | Limán y Sloviansk en manos ucranianas, con ataques casi todos los días cerca |
| Orden 🔸 | **primera:** más abierta y fácil de leer | **segunda:** más dura, con más ciudad |

**Cómo se conectan sin compartir mapa** 🔸: algunas rutas enemigas pasan de una zona a la otra. Las que cortes en Járkiv hacen que Donetsk **empiece más débil**. Al pasar de zona llevas tu compañía, tu cuartel y tus instructores.

### Tres acercamientos 🔸

| Nivel | Qué ves | Qué haces |
|---|---|---|
| **País** | Ucrania entera, el frente completo, las flechas de avance y el parte del día | Elegir la compañía |
| **Sector** | El frente de tu brigada: pueblos, arboledas, caminos | Ver inteligencia, abastecimiento y vecinos |
| **Batallón** | Los pocos kilómetros de tu zona | **Elegir la misión** |

### Colores y capas 🔸

- Fondo oscuro con relieve, del mismo estilo que el HUD nuevo.
- **Azul** propio, **rojo** enemigo, **rayado gris** en disputa. Lo ganado o perdido en la última batalla se resalta.
- Capas que se prenden y se apagan: frente, inteligencia, antiaéreos, abastecimiento, terreno, historia.

### Cómo se vería la pantalla

```text
SECTOR LYMAN · batalla 7                        [frente][intel][abastec.][historia]
┌──────────────────────────────────────────────────┬───────────────────────────────┐
│  ~~~río~~~      ░░░░░   ▓▓▓▓▓▓▓▓▓▓▓              │ 1.ª COMPAÑÍA · 2.º batallón   │
│   ● Zarichne    ░ ? ░   ▓  ◆ depósito (visto     │ 6 escuadras · 2 cansadas      │
│        ▣ tú     ░░░░░   ▓     hace 2 batallas)   │                               │
│   ═══ruta═══════░░░░░═══▓═══════════════════     │ MISIONES                      │
│        ● Torske ░ ◇ ░   ▓     ◆ tanques (área)   │ ▸ Asaltar la arboleda   ●●○   │
│                 ░░░░░   ▓  ?                     │ ▸ Rescatar prisioneros  ●●●   │
│                                                  │ ▸ Defender Torske       ●●○   │
└──────────────────────────────────────────────────┴───────────────────────────────┘
  ░ zona gris   ▓ enemigo   ◆ localizado   ◇ sospecha   ? sin información
```

*Los nombres son solo de ejemplo.*

---

## 6. La inteligencia: lo que se sabe y lo que no ✅

### Cuatro grados 🔸

| Grado | Qué ves | Cómo se llega |
|---|---|---|
| **Nada** | un signo de pregunta, o ni eso | — |
| **Sospecha** | un área grande: «actividad de blindados» | un rumor, una intercepción de radio, un compañero que oyó motores |
| **Localizado** | qué es y dónde, más o menos | reconocimiento, un prisionero, haber peleado cerca |
| **Confirmado** | el punto exacto y cuántos son | un equipo de Reconocimiento, un dron, verlo en batalla |

- **Envejece.** ✅ Lo que se mueve (tanques, artillería) baja un grado cada dos batallas 🔸. Lo fijo, como un depósito, dura más.
- **Muy pocas veces es un señuelo** de la inteligencia enemiga. ✅ Como mucho 1 de cada 20 sospechas, y nunca algo que tú confirmaste. 🔸 Al descubrirlo, el juego te lo dice: así no parece un error.
- **Nunca ves lo que nadie vio.** El juego no te muestra nada que tu ejército no sepa.

### De dónde sale

| Fuente | Cómo |
|---|---|
| Cada batalla | lo que tus soldados vieron en el borde del mapa pasa al mapa grande |
| Prisioneros enemigos | la rendición ya existe: cada rendido puede contar algo |
| Fuerzas especiales de Reconocimiento | misión propia, de un solo equipo |
| Documentos y radios | en puestos de mando tomados |
| Compañías vecinas | comparten lo suyo |

---

## 7. Lo que tiene el enemigo, y qué cambia si lo golpeas ✅

**Esta es la parte que une el mapa con la batalla.** Cada cosa del mapa tiene una consecuencia que se siente peleando. Los efectos de la tabla son propuestos. 🔸

| En el mapa | Si sigue ahí | Si lo destruyes |
|---|---|---|
| **Artillería** | te bombardea durante las batallas de la zona | menos bombardeos |
| **Antiaéreos** | no puedes usar drones ni apoyo aéreo ahí | se habilitan |
| **Tanques y blindados** | llegan como refuerzo enemigo | llegan menos, o ninguno |
| **Depósito** | el enemigo tiene munición de sobra | menos granadas, cohetes y artillería |
| **Ruta de abastecimiento** | repone sus bajas entre batallas | repone menos; llegan gastados |
| **Puesto de mando** | reacciona rápido y pide refuerzos | tarda más en reaccionar |
| **Base provisoria** | de ahí salen sus ataques | se atrasa su próximo ataque |
| **Prisioneros** | tus hombres siguen presos | vuelven a tu cuartel |

**Lo que no destruyes, crece:** si dejas pasar varias batallas, refuerza y fortifica. 🔸

### Un golpe aquí se siente allí ✅

Cada posición enemiga recibe tropas y recursos **por una ruta que viene de algún lado**. Si la cortas, se debilita todo lo que está más adelante, aunque quede lejos de donde peleaste.

```text
depósito ══► cruce ══╦══► pueblo A   ◄─ lo quieres atacar
              ✂      ╚══► colina B   ◄─ la ataca una compañía vecina
   cortas el cruce: A y B dejan de recibir
```

Cómo se nota 🔸:

| Batallas con la ruta cortada | En las posiciones que dependían de ella |
|---|---|
| 1 | no reponen bajas |
| 2 | menos cohetes, granadas y artillería |
| 3 o más | sin refuerzos, y con la moral más baja |

- El enemigo **busca otro camino** si lo hay, y **repara** el corte en 2 o 3 batallas. Hay una ventana para aprovecharlo.
- En el mapa ves la cadena completa solo si la descubriste. Antes de aceptar un sabotaje, la ficha dice a qué posiciones afecta, según lo que se sabe.

**Tú también tienes rutas.** Si te cortan la del batallón, las escuadras que descansan reciben menos puntos y los refuerzos tardan más.

---

## 8. Las misiones

### 8.1 Cómo se eligen ✅

1. Eliges la compañía y ves dónde está.
2. Aparecen **2 o 3 misiones** de su batallón. 🔸
3. Cada una muestra qué se sabe, qué se gana y qué pasa si no vas.
4. Eliges escuadras y peleas.

**Las que no eliges no desaparecen gratis** 🔸: la ficha avisa. Por ejemplo: «si no defiendes Torske, probablemente se pierda».

```text
RESCATAR PRISIONEROS                                    dificultad ●●●
Fuerzas especiales: 2 equipos      hasta 1 escuadra de apoyo
Se sabe:      edificio confirmado · guardia: una escuadra (sospecha)
No se sabe:   si hay blindados cerca
Ganas:        3 hombres de vuelta (Koval, Bondar, Moroz)
Si no vas:    los trasladan dentro de 2 batallas
```

### 8.2 Tipos de misión 🔸

| Misión | Quién va | Qué mueve en el mapa |
|---|---|---|
| **Asalto** a una posición o un pueblo | comunes | avanza el frente un sector |
| **Defensa** | comunes | evita perderlo |
| **Limpieza** de infiltrados en la zona gris | comunes | la vuelve propia |
| **Emboscada** a un convoy | comunes o especiales | corta una ruta |
| **Reconocimiento** | 1 equipo especial | descubre y confirma |
| **Sabotaje** de un depósito, un puente, un antiaéreo | 2 equipos | quita ese elemento |
| **Rescate** de prisioneros | 2 equipos | vuelve tu gente |
| **Golpe** a un puesto de mando fortificado | 3 equipos, con comunes de apoyo | abre un avance grande |
| **Evacuar civiles** de un pueblo | comunes | el batallón te adelanta un refuerzo |
| **Romper un cerco** a una compañía vecina | comunes | salva a un aliado que después ayuda |

**Se encadenan.** ✅ Un golpe grande es casi imposible a ciegas. Primero reconoces, después quitas el antiaéreo y recién entonces atacas. Tú decides cuánto prepararte.

### 8.3 El enemigo ✅

**Quién te espera depende de la misión:** soldados comunes, experimentados, veteranos o fuerzas de operaciones especiales. No sube de nivel porque tú subas.

**Después de cada batalla, también juega.** Mueve sus fuerzas con las mismas reglas: refuerza donde perdió, presiona donde te ve débil, se infiltra, repara. Lo ves como un parte breve: «se perdió contacto con los blindados al este de Torske».

### 8.4 Los 8 campos de batalla ✅

Empezamos con **8**, para la primera zona. Con 20 batallas vuelves a cada uno dos o tres veces, por misiones distintas y cada vez más dañado.

El terreno se parece al real, pero **el lugar y su nombre son inventados**. 🔸

| Campo 🔸 | Qué lo hace distinto | Misiones que le van |
|---|---|---|
| 1. **Arboledas entre campos** | trincheras, poco lugar donde cubrirse | asalto, limpieza |
| 2. **Pueblo chico** | casas bajas, patios, huertas | asalto, defensa, evacuar civiles |
| 3. **Cruce de río** | un puente y dos orillas a distinta altura | defensa, sabotaje |
| 4. **Pinar** | se ve poco, se pelea cerca | reconocimiento, limpieza |
| 5. **Estación de tren** | vías, vagones, depósitos | emboscada, sabotaje |
| 6. **Fábrica** | naves grandes, varios pisos | golpe, rescate |
| 7. **Granja y silos** | punto alto que domina los campos | asalto, reconocimiento |
| 8. **Barrio de edificios** | combate casa por casa y en altura | golpe, asalto, rescate |

- **Se hacen de a poco:** primero 1, 2 y 3, que usan lo que ya existe. Con esos tres se prueba todo el sistema. 🔸
- Cambian la hora, los puntos de entrada, el enemigo y los daños que quedaron. 🔸
- La segunda zona tendrá los suyos, más adelante.

### 8.5 Cómo se gana ✅

**Limpiando al enemigo y tomando los lugares clave.** Las dos cosas.

| | Se gana cuando 🔸 | Se pierde cuando 🔸 |
|---|---|---|
| **Una batalla de asalto** | tomaste el objetivo y no queda enemigo peleando | te quedas sin gente o te retiras |
| **Una zona** | tienes todos los lugares clave y no queda ninguna posición enemiga en ella | el enemigo toma tu puesto de mando; la historia sigue más atrás |

- **Limpio** quiere decir muerto, herido, rendido o retirado. Cuando quedan pocos y rodeados, se rinden o huyen, y los últimos se marcan en el mapa: **no tendrás que buscar a un soldado escondido durante diez minutos**.
- Las misiones que no son de asalto se ganan por su objetivo: un sabotaje termina con la carga puesta y tu equipo afuera.
- Las 20 batallas son la duración normal, no un límite. Quien juega muy bien termina antes.
- La zona de Járkiv tendría 3 lugares clave: el nudo de trenes, el cruce del río y la ciudad.

### 8.6 Los pueblos conservan los daños ✅

Si vuelves a un lugar donde ya peleaste, está como lo dejaste.

| Queda 🔸 | No queda 🔸 |
|---|---|
| Casas rotas y quemadas, agujeros en paredes | Humo y fuego |
| Cráteres y trincheras | Casquillos y escombros chicos |
| Árboles caídos y vehículos destruidos | Las huellas viejas |

- Entre batallas, quien ocupa el lugar puede **cavar y poner sacos de arena**. Las casas no se reconstruyen.
- Destruir un pueblo entero para tomarlo tiene su precio: después tienes que defenderlo sin casas.

### 8.7 Las compañías vecinas pelean solas ✅

- **Avanzan, aguantan, piden ayuda o caen** según sus fuerzas, su abastecimiento y a quién tienen enfrente. 🔸
- No las mandas, pero **lo que tú haces las ayuda**: si les sacas la artillería de encima, avanzan. 🔸
- Sus pedidos de ayuda aparecen como misiones. Si las salvas, pueden prestarte una escuadra veterana. 🔸
- Si cae una, tu flanco queda abierto.
- Sus batallas no se ven: llegan como parte. Se calculan con pocas cuentas, sin cargar un mapa.

---

## 9. Ideas que quedan guardadas

*Las que no comentaste. No se hacen salvo que las pidas.*

1. **Un enemigo con nombre.** Una unidad rusa que te enfrenta varias veces y aprende.
2. **Bolsas y cercos.** Avanzar demasiado por un solo lado deja tu ruta en peligro.
3. **La confianza del batallón.** Cumplir y traer viva a tu gente te da mejor apoyo.
4. **El diario de guerra.** Reproducir el mapa desde la primera batalla.
5. **Lugares con historia.** La colina donde cayó tu sargento lleva su nombre.
6. **Muro de caídos**, con batallas y lugar.
7. **El parte de radio.** Un informe corto de tu superior antes de elegir.
8. **Señuelos propios** del equipo de Sabotaje.
9. **Campañas por fecha:** febrero de 2022, la contraofensiva de Járkiv.
10. **Campañas de la comunidad**, con mapas hechos en el creador.

---

## 10. Lo que ya contestaste

| Pregunta | Tu respuesta ✅ | Dónde está |
|---|---|---|
| ¿Frente real y después historia propia? | Sí, desde fines de 2026 | parte 4 |
| ¿Unidades reales? | Inventadas, con organización real | parte 4 |
| ¿Qué se dibuja y qué se juega? | Toda Ucrania; se juega en Járkiv y Donetsk | parte 5 |
| ¿Son una zona o dos? | Dos zonas pegadas, según el mapa real, cada una en su propio mapa jugable | parte 5 |
| ¿Cuánto dura? | 20 batallas por zona | parte 8.5 |
| ¿Cuántos campos de batalla? | Empezamos con 8 | parte 8.4 |
| ¿Cómo se gana? | Limpiando al enemigo y tomando los lugares clave | parte 8.5 |
| ¿Con quién se juega? | Solo con Ucrania por ahora | parte 4 |

---

## 11. Orden para construirlo, cuando lo apruebes

Desde el paso 2 depende del [plan de rangos](24-rangos-veterania-y-fuerzas-especiales.md#14-orden-para-construirlo-cuando-lo-apruebes): primero tienen que existir la **partida completa** y el **cuartel**.

| Paso | Qué se hace | Cómo lo compruebas |
|---|---|---|
| 1 | **Dibujo de Ucrania entera**: relieve, ríos, ciudades, caminos, frente y tres acercamientos | Se ve el país y se entra a la zona |
| 2 | Zona jugable con sectores y los campos 1, 2 y 3; elegir misión y volver con el resultado | Ganas y el sector cambia de color |
| 3 | Inteligencia: cuatro grados, envejecimiento, qué aporta cada batalla | Un prisionero descubre algo |
| 4 | Elementos enemigos y su efecto en la batalla | Sin artillería enemiga, no te bombardean |
| 5 | Rutas y cadena de abastecimiento; el turno del enemigo | Cortas un cruce y otra posición queda sin refuerzos |
| 6 | Pueblos que conservan los daños | Vuelves y la casa sigue rota |
| 7 | Compañías vecinas | Una pide ayuda; si no vas, cae |
| 8 | Misiones de fuerzas especiales y los campos 4 a 8 | |
| 9 | Segunda zona: norte de Donetsk | Empieza más débil si cortaste rutas en Járkiv |

**El paso 1 no necesita la partida completa ni el cuartel:** se puede hacer cuando quieras. Los demás sí.

## 12. Notas técnicas

- El mapa es un **grafo de sectores**, no una escena 3D gigante, como ya preveía el documento 05. Cada sector guarda dueño, vecinos, presión, rutas, elementos enemigos y mapa de batalla.
- La verdad y lo que sabe el jugador son **dos registros separados**. La pantalla lee solo el segundo.
- La batalla recibe una copia fija del estado y devuelve un resultado que se aplica una sola vez.
- Los elementos enemigos se colocan con una semilla y reglas de distancia: la misma semilla repite la campaña.
- Mapas de batalla: salen del creador, con etiquetas (pueblo, arboleda, pinar, industrial) para que la misión elija uno que encaje. **Hacen falta varios**, y hoy es lo que más trabajo daría.
- Daños conservados: por campo de batalla se guardan las celdas rotas de cada edificio, la altura del terreno cambiada, los árboles caídos y los restos de vehículos, en una copia aparte del mapa original. Se aplican **al cargar**, no durante la partida, para que no haya tirones. El guardado todavía no existe; antes hay que medir cuánto ocupa y cuánto tarda.
- Abastecimiento: se busca si queda camino desde el depósito a cada posición. Son pocas decenas de sectores, así que no pesa.
- Las compañías vecinas y el enemigo usan las mismas reglas de resultado, con la semilla de la campaña.
- Sectores, misiones, elementos y fechas van en fichas de datos, para los mods.
- `AGENTS.md` y el documento 05 todavía dicen que la campaña está pospuesta. El 05 ya tiene un aviso; hay que actualizarlos cuando se apruebe construir esto.
- Antes de usar cualquier dato geográfico: revisar su licencia en la fuente y anotarlo en `CREDITOS.md`.

---

## 13. Fuentes

**Cómo se hacen los mapas:** [licencia de DeepStateMap](https://deepstatemap.live/license-en.html), [explicación de Online.ua](https://www.online.ua/en/interactive-map-of-the-war-in-ukraine-879033/), [guía de Argos Atlas](https://argosatlas.com/en/blog/deepstatemap-english/) (de un producto que compite con DeepState), [UA Control Map por día](https://github.com/NormanSisk/ukraine-front-data) y [su leyenda](https://www.google.com/maps/d/viewer?mid=180u1IkUjtjpdJWnIC0AxTKSiqK4G6Pez), [VIINA](https://github.com/zhukovyuri/VIINA), [Liveuamap en GPS World](https://www.gpsworld.com/mapping-marvel-ukraine-war-moment-by-moment/) (2022), [método de ISW](https://www.criticalthreats.org/analysis/russian-offensive-campaign-assessment-may-2-2026) (solo resumen), [guía de fuentes abiertas](https://ukraine-war-analytics.com/osint/open-source-intelligence-ukraine-war-guide.html) (solo resumen), [penas por difundir posiciones](https://sed-rada.gov.ua/en/node/1897) (solo resumen).

**El frente:** [Sounding Maps](https://soundingmaps.com/russia-ukraine-territory-map/), [Project Leaflet](https://www.projectleaflet.com/post/ukraine-front-line-december-2026-mid-month-update-8-100-claimed-and-83-counted), [Euromaidan Press](https://euromaidanpress.com/2026/08/27/new-way-of-war/), [Wikipedia: muro de drones](https://en.wikipedia.org/wiki/Drone_wall). Solo resumen: [abastecimiento, Kyiv Post](https://kyivpost.com/post/77846), [CEPA](https://cepa.org/article/russias-land-bridge-becomes-a-highway-to-hell/), [reforma de cuerpos](https://jamestown.org/ukraines-military-transitioning-to-corps-based-command-structure).

**Datos para dibujar:** [Natural Earth](https://www.naturalearthdata.com/about/terms-of-use/), [SRTM](https://data.usgs.gov/datacatalog/data/USGS:EROS5e83a3ee1af480c5) y [la versión de CGIAR](https://bigdata.cgiar.org/srtm-90m-digital-elevation-database/) (solo resumen), [Copernicus DEM](https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf), [ESA WorldCover](https://esa-worldcover.org/en/data-access), [OpenStreetMap](https://osmfoundation.org/wiki/Licence_and_Legal_FAQ), [milsymbol](https://classic.yarnpkg.com/en/package/milsymbol) (solo resumen).

**Otros juegos:** [Steel Division 2, campaña](https://www.gamepressure.com/steel-division-2/game-modes/z7c69e) y [vista previa](https://www.pcgamer.com/steel-division-2-shows-off-its-11-dynamic-campaign): lo que haces en el mapa aparece en la batalla y las pérdidas son definitivas. [Manual de Unity of Command II](https://cdn.steamstatic.com/steam/apps/809230/manuals/Manual_-_Unity_of_Command_II_-_Revision_8.pdf): los prisioneros y el reconocimiento revelan marcas dentro de la niebla. [Long War 2](https://www.pcgamer.com/the-long-war-2-mod-is-a-must-play-reinvention-of-xcom-2) (solo resumen): se manejan varias misiones a la vez. Polémicas: [Squad 22: ZOV](https://www.pcgamer.com/games/strategy/a-game-claiming-the-backing-of-russias-military-just-popped-up-on-steam-i-understand-ukrainian-players-dont-like-us) y [el juego sobre Hostómel](https://www.pravda.com.ua/eng/news/2026/03/13/8025364) (solo resumen).

**Las dos zonas** (solo resumen): [Kúpiansk](https://en.wikipedia.org/wiki/Kupiansk), [río Oskil](https://en.wikipedia.org/wiki/Oskil), [región de Donetsk](https://en.wikipedia.org/wiki/Donetsk_Oblast), [las orillas del Donets](https://kyivindependent.com/national/ukrainian-forces-hold-off-russians-in-donetsk-oblast/), [control al 27/12/2026](https://intelmapper.com/ukraine-front-line-map/) y [combates del día](https://en.lb.ua/news/2026/12/27/56406_general_staff_154_clashes_front.html). El control es de una sola fuente y hay que volver a comprobarlo al dibujar el frente.

**No se pudo leer:** las condiciones de uso y los informes completos de ISW (rechazan la lectura automática), y cuántos hombres tiene exactamente cada compañía mecanizada. No es asesoría legal: antes de vender, conviene que alguien revise las licencias.

# 26 — Casas y edificios de Europa del Este (investigación y plan)

Pedido del usuario (27/12/2026): «vamos a mejorar por mucho los edificios», con modelos 3D. Dejó ejemplos en `Desktop/casas-edificios` para entender el estilo: «los vamos a integrar luego». Este documento explica qué muestran, cataloga los tipos de casas y edificios y propone un orden de trabajo. **No hay nada implementado.** Completa el doc 19, que ya cubre la casa rural ucraniana.

## 1. Qué muestran los ejemplos

Se abrieron y dibujaron los 13 modelos distintos (`soviet-house-2 (1)` es una copia exacta de `soviet-house-2`).

| Ejemplo | Qué es | Triángulos | Licencia |
|---|---|---|---|
| `soviet_panel_apartment_block` | Bloque de paneles de 5 pisos y 2 portales, muy gastado | 83 428 (con el suelo) | CC BY 4.0, Blenderust |
| `soviet-house` | Bloque de paneles amarillo de 5 pisos, tejado de pizarra ondulada, balcones cerrados | 466 | [CC BY, Okopchi](https://sketchfab.com/3d-models/none-d258e48dee8d4f2daccb2b58d502a917) |
| `soviet-house-2` | Bloque de paneles crema de 5 pisos, 2 portales, ventanas altas en la escalera | 240 | [CC BY, Okopchi](https://sketchfab.com/3d-models/none-882c27bd2029493b966fafaad5652daa) |
| `building-soviet-post-soviet` | Bloque de ladrillo con balcones y tejado a cuatro aguas | 1 312 | [CC BY, SeffUwU](https://sketchfab.com/3d-models/none-73344cf4255644bb90d939ef7f62021f); varias fotos parecen de un banco de texturas |
| `derelict-building` | Edificio viejo de 2 pisos, revoque caído y cornisa | 16 563 | [CC BY, CN Entertainment](https://sketchfab.com/3d-models/none-d8c2ce370c4d43c5956a716b48c0fbab); usa una foto de Textures.com |
| `house_low-poly_v1.02` | Torre de ladrillo oscuro, de unos 10 pisos | 5 801 | CC BY 4.0, Dimon Wolf |
| `european_house_1` | Casa gris, zócalo de piedra, tejas rojas | 1 011 | CC BY 4.0, Satik64 |
| `european-house-2` | Casa larga crema con franjas grises, zócalo de ladrillo, tejas | 1 653 | [CC BY, Satik64](https://sketchfab.com/3d-models/none-c44f6b63ce494780856947d6c337aa0d) |
| `european-house-3` | Casa rosa, zócalo oscuro, tejas negras, entrada hundida | 1 706 | [CC BY, Satik64](https://sketchfab.com/3d-models/none-ebdc29841f4d4b1fbc3d63c841a0a48a) |
| `old_brick_utility_building` | Caseta de ladrillo blanco, chapa ondulada, moho en la base | 639 | CC BY 4.0, navago |
| `soviet_bus_stop_2` y `_3` | Paradas de hormigón; la 3 con mosaico | 89 y 302 | CC BY 4.0, Beograd Studio |
| Poste eléctrico de hormigón | Poste rural | 3 404 | [CC BY, Kuutti Siitonen](https://sketchfab.com/3d-models/none-f8b3249e56484746b193389914df9331) |

**La dirección que se entiende:**

- **Edificios reconocibles.** Se sabe qué son de un vistazo: bloque de paneles, bloque de ladrillo, casa de campo, caseta.
- **Superficies con vida.** Juntas entre paneles, azulejo descolorido, óxido, chorreras bajo las ventanas, moho en la base. Hoy nuestras paredes son de un color liso.
- **Relieve de verdad.** Ventanas hundidas, alféizares, canalones, chimeneas, antenas, aleros, portales con techito.
- **Cada vecino, distinto.** Unos balcones abiertos y otros cerrados con vidrio y chapa de colores, cortinas diferentes, trastos.

El bloque de paneles gastado es el mejor ejemplo. Lo tomo como objetivo de calidad.

**Lo que no se puede usar tal cual:**

- **Son cáscaras.** No tienen habitaciones, y las puertas y ventanas no se abren ni dejan disparar. En casi todos están pintadas en la foto.
- **No se rompen.** Nuestra destrucción necesita paredes por piezas.
- **Escalas distintas.** Varios miden 2 o 3 metros de alto y habría que agrandarlos.
- **Licencias.** Todos son CC BY: se pueden vender nombrando al autor. Los siete que no la traían en el archivo se encontraron en Sketchfab por título y número de triángulos (en `european-house-3` hay dos de diferencia). Con `building-soviet-post-soviet` y `derelict-building` queda una duda: sus fotos parecen de un banco de texturas con reglas propias, así que conviene usarlos solo como referencia.

## 2. Los tipos de vivienda

La altura del techo es la real. En el juego se mantiene un alto de **3,0 m por piso**, el que usan hoy escaleras, coberturas e IA.

| Tipo | Años | Pisos | Techo | Cómo se reconoce |
|---|---|---|---|---|
| **Casa rural** (doc 19) | todos | 1–2 | — | Zócalo, veranda, tejado de pizarra ondulada, valla |
| **Stalinka baja** | 1940–50 | 2–3 | 3–4 m | Bloques de escoria con revoque amarillo u ocre, tejado inclinado, cornisa, a veces balcón o frontón |
| **Stalinka alta** | 1930–55 | 4 o más | 3–4 m | Columnas, molduras, portal grande; en avenidas |
| **Jrushchovka de paneles** (1-464) | 1958–70 | 5 (a veces 3–4) | 2,5 m | Cuadrícula de paneles con juntas, techo plano, balcones desde el 2.º piso, sin ascensor |
| **Jrushchovka de ladrillo** (1-447) | 1958–70 | 4–5 | baja | Ladrillo rojo o blanco, tejado inclinado, balcones chicos |
| **Brezhnevka** | 1965–90 | 9 (hasta 17) | 2,7 m | Paneles o ladrillo blanco, techo plano con caseta del ascensor, logias, bajante de basura |

### Medidas útiles

**Jrushchovka de paneles (1-464):**

- cuatro viviendas por rellano; cuatro secciones lo más común, cada una con su escalera;
- paneles de 2,6 y 3,2 m de ancho: es el ritmo de la fachada y de las habitaciones;
- unos 11,3 a 11,5 m de fondo, con un muro a lo largo por el medio;
- viviendas de 1 a 3 habitaciones, de 28 a 62 m², con cocinas de 5 a 6 m²;
- rellanos muy chicos;
- muros exteriores de 21 a 35 cm; interiores de 12 cm.

El ejemplo del usuario encaja con eso: el edificio mide 27 × 10 × 17 m, así que cada una de sus dos secciones ocupa unos 13,6 m.

**Jrushchovka de ladrillo (1-447):** muros exteriores de 51 cm o más. Resiste mejor que la de paneles.

**Brezhnevka de 9 pisos:** no encontré planos de las series usadas en Járkiv o Donetsk. Como guía, dos proyectos de estudiantes de una sección de 36 viviendas (4 por piso) dan unos 12 a 13 m de fondo; uno de ellos mide 22,5 × 12,9 m con 2,8 m por piso.

**Stalinka baja:** la serie 1-228 tiene casas de 2 pisos y 8 o 12 viviendas, con muros de bloque de escoria de unos 40 cm. También hay una de 3 pisos con tienda abajo.

### Lo que rodea a los bloques

*Conocimiento general; no lo comprobé con fuentes.* Patio con juegos de hierro, bancos junto al portal, hileras de garajes, caseta eléctrica de ladrillo, contenedores, tubos de calefacción por encima del suelo, kioscos, árboles altos y caminos de losas.

## 3. Los demás edificios

Salen de los ocho campos de batalla del doc 25. Las medidas marcadas con * son propuestas para el juego, sin fuente.

| Edificio | Medidas | Pisos | Para qué batalla |
|---|---|---|---|
| Escuela de pueblo | 40 × 14 m* | 2 | pueblo, barrio |
| Casa de cultura | hasta 44 × 28 m (un proyecto de 200 asientos) | 1–2 | pueblo |
| Tienda, consejo del pueblo, puesto médico | 12 × 9 m* | 1 | pueblo |
| Establo de granja colectiva | 21 m de ancho; largo de 60 a 80 m* | 1 | granja |
| Silos y elevador de grano | silos de 6 a 10 m de diámetro* | torre | granja |
| Torre de agua de metal | 15 a 27 m de alto | — | granja, pueblo |
| Nave de fábrica con oficinas | 24 × 60 m* | 1, oficinas de 2–3 | fábrica |
| Sala de calderas con chimenea | 15 × 12 m* | 1 | fábrica, barrio |
| Estación de tren | 30 × 12 m* | 1–2 | estación |
| Garajes en hilera | 3,5 × 6 m cada uno* | 1 | barrio |
| Caseta eléctrica | 6 × 5 m* | 1 | todas |
| Parada de colectivo | 5 a 7 m de largo (los ejemplos) | — | caminos |

## 4. Cómo se ven con la guerra

- En Kúpiansk, una autoridad regional contó 262 edificios de viviendas altos: 244 dañados y 18 destruidos. **Lo normal es el edificio dañado, no la ruina.**
- En Toretsk se peleó por los bloques: se despejaban los pasillos y después se subía a los pisos altos.

De ahí salen las señales por hacer: vidrios rotos y ventanas tapadas con madera o plástico, balcones colgando, hollín sobre las ventanas, paneles agujereados y secciones caídas.

## 5. Regla de interiores (decisión del usuario, D617)

- **Hasta 3 pisos:** interior completo.
- **Más de 3 pisos:** se modelan **todas las escaleras** y solo **3 pisos repartidos** por el edificio, que son los jugables.

### Propuesta para aplicarla

**Qué pisos:** planta baja, uno del medio y el último.

| Edificio | Pisos jugables |
|---|---|
| 5 pisos | 1.º, 3.º y 5.º |
| 9 pisos | 1.º, 5.º y 9.º |
| 4 pisos | 1.º, 2.º y 4.º |

- La planta baja, porque por ahí se entra y se defiende la calle.
- El último, para observadores y tiradores.
- El del medio, para que la escalera se pelee por tramos.

Quien haga el mapa podrá elegir otros tres.

**Los pisos cerrados:**

- El rellano existe y se puede pisar, cubrirse y pelear en él.
- Sus puertas son de chapa o están tapiadas, y se ven distintas de las que se abren.
- Las ventanas tienen cortinas, vidrio oscuro o tablas. Nadie dispara desde ahí.
- Por dentro hay losas y muros vacíos, para que un agujero de artillería muestre un interior oscuro y no la nada.
- La orden de despejar no los cuenta: la IA despeja la escalera y los tres pisos.

**Cómo encaja con lo que ya existe:**

| Sistema | Situación |
|---|---|
| Habitaciones, puertas y escaleras | Los datos ya van por piso. Falta admitir pisos sin habitaciones |
| Ver por pisos | Funciona sin un tope fijo en el código; falta probarlo con 5 y 9 |
| IA de despeje | Genérica, pero probada solo hasta 3 pisos y casas chicas |
| Derrumbe | Hay que lograr que caiga **una sección**, no todo el bloque |
| Dibujo a lo lejos | Une las piezas de una casa a más de 50 m; hace falta también para bloques |

## 6. Cómo hacerlos

Propongo **un juego de piezas**, no un modelo cerrado por edificio. Los bloques reales se armaban igual: con paneles repetidos.

- **Piezas en Blender:** panel liso, con ventana, con ventana y balcón, panel de escalera, esquina, zócalo, portal con techito, balcón abierto y cerrado, borde de techo, chimenea, canalón, antena.
- **Un generador** las coloca según datos: pisos, secciones, colores, desgaste y pisos jugables. Con las mismas piezas salen muchos edificios distintos, y otros podrán agregar los suyos.
- **Cada panel es una pieza real:** se agujerea, cae y arrastra su ventana y su balcón.
- **Los ejemplos sirven de tres formas:**
  - como modelo de estilo, todos;
  - para copiar piezas (balcones, antenas, techitos), nombrando al autor;
  - directo al mapa, los que no necesitan interior: paradas y poste.

**El riesgo principal es el rendimiento.** Un bloque de 2 secciones con 3 pisos jugables suma 24 viviendas, cerca de 90 habitaciones contando cocinas y baños. Una casa rural tiene menos de diez. Hay que medirlo con el primer bloque, antes de hacer el resto.

## 7. Orden (respuestas del usuario, 27/12/2026)

1. **Casas rurales** (D618): paredes con textura, tejado con relieve, ventanas con marco, molduras, canalones. Hecho el exterior en JUG-306.
2. **Bloque de paneles de 5 pisos y 2 secciones, por fuera**, comparado con el ejemplo.
3. **Ese bloque por dentro:** escaleras, tres pisos, despeje, vista por pisos, derrumbe por sección y medición.
4. **Bloque de ladrillo y stalinka de 2 pisos.**
5. **Torre de 9 pisos.**
6. **Entorno del barrio:** garajes, caseta, juegos, paradas, postes.
7. **Pueblo, granja, fábrica y estación.**

Cada paso termina con capturas para que el usuario lo apruebe.

## 8. Decisiones tomadas

- Se empieza por las casas, no por el bloque (D618).
- Los tres pisos jugables son la planta baja, uno del medio y el último (D619).
- Se juegan en todas las secciones si son dos; en los bloques más largos, en dos si el rendimiento no alcanza (D619).

## 9. Fuentes y límites

Leídas:

- [Serie 1-464, Wikipedia en ruso](https://ru.wikipedia.org/wiki/1-464) (con avisos de falta de fuentes) y [T—J sobre la 1-464](https://t-j.ru/1-464-plan/)
- [T—J sobre la 1-447](https://t-j.ru/1-447-plan/) y [tipos de vivienda masiva, Strelka KB](https://masshousing.strelka-kb.com/en-US/find-house)
- [Stalinka, jrushchovka y brezhnevka, Gateway to Russia](https://gw2ru.com/history/2970-stalinka-khrushchyovka-brezhnevka)
- [Khrushchevka](https://en.wikipedia.org/wiki/Khrushchevka) (en parte), [Brezhnevka](https://en.wikipedia.org/wiki/Brezhnevka) y [Брежневка](https://ru.wikipedia.org/wiki/%D0%91%D1%80%D0%B5%D0%B6%D0%BD%D0%B5%D0%B2%D0%BA%D0%B0)
- [Serie 1-228](https://su-maloetazhki.livejournal.com/88257.html), [serie 1-201](https://su-maloetazhki.livejournal.com/87983.html) y [su historia](https://shiva16.livejournal.com/61245.html)

Vistas solo en el resumen del buscador:

- [reformas de la 1-464](https://pereplanirovki.by/tipovye-serii-zhilyh-domov/seriya-1-464/) y [ficha de la 1-464](https://prawdom.ru/k_seria.php?d=progjekt_docs%2Fs1-464.php&s=1&r=99050) (fondo del edificio)
- [historia de las jrushchovkas, news.ru](https://news.ru/family/nauka/kak-stroili-hrushevki-v-sssr-istoriya-tehnologii-i-planirovki) (muros de ladrillo)
- [sección de 9 pisos, 36 viviendas](https://alldrawings.ru/spisok-kategorij/item/blok-sektsiya-9-ti-etazhnaya-36-kvartirnaya-ryadovaya) y [catálogo de proyectos](https://chertezhi.ru/modules/files/viewcat.php?cid=66&min=410&orderby=dateD&show=10)
- [casa de cultura de 200 asientos](https://vmasshtabe.ru/stroitelstvo/proekty-domov/zdaniya-socialno-bytovogo-naznacheniya/dom-kultury-na-200-mest.html) y [torres de agua](https://www.hng-ua.com/en/water-towers-of-rozhnovsky-system/)
- [Kúpiansk, Gwara Media](https://gwaramedia.com/en/100-of-residential-high-rise-buildings-are-destroyed-or-damaged-in-kupiansk-kharkiv-oblast/) y [Toretsk, Euromaidan Press](https://euromaidanpress.com/2024/10/12/frontline-report-toretsk-becomes-kill-zone-as-ukraine-launches-counterattacks-in-high-rises/)

**Lo que no se encontró:** planos con medidas de las escaleras, series de 9 pisos propias de Járkiv y Donetsk, medidas de escuelas, tiendas, estaciones y garajes, ni cómo resuelven otros juegos los edificios altos con interior parcial. Esos puntos se deciden por jugabilidad y se corrigen con fotos.

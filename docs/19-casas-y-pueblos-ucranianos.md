# 19 — Casas rurales y pueblos ucranianos (investigación y reglas del generador)

Pedido del usuario (18/11/2026): cambiar el estilo de las casas por el de las casas rurales ucranianas y el de sus pueblos, después de investigarlo bien. Este documento resume lo encontrado y fija las reglas que sigue `UkrainianHouseGenerator` (JUG-100, D288).

Los edificios soviéticos y el plan para mejorar todos los modelos están en el doc 26.

## 1. Qué se investigó

### La casa tradicional (jata)

- **Planta.** Rectángulo alargado de una planta. Las proporciones que dan las fuentes:
  - ancho/largo de 1:1,25 a 1:2,25;
  - de 1:1,5 a 1:2 en la casa de tres partes de fines del siglo XIX.

  La casa típica tiene tres partes:
  - el zaguán (*siny*);
  - la sala con la estufa (*khata*);
  - la despensa (*komora*) o una sala de recibir (*svitlytsia*).

  La estufa queda junto a la entrada. La mesa va en la esquina opuesta, con los iconos (*pokuttia*).
- **Paredes.** Varían por región:
  - madera en el bosque (Polesia, Chernígov);
  - barro y paja o entramado con barro (*mazanka*) en la estepa y la estepa boscosa;
  - encalado blanco en casi todas partes.

  En 1924, en la RSS de Ucrania, el 50 % de las casas era de madera, el 33 % de barro y el resto de piedra o ladrillo. El ladrillo se extiende desde fines del siglo XIX.
- **Tejado.** El más común es el de cuatro aguas sobre cabios; también hay de dos aguas. Era de paja, junco o tejuela. En el siglo XX pasó a **chapa de acero o pizarra ondulada de fibrocemento (shyfer)**, y en el oeste a teja.
- **Ventanas.** Habitualmente:
  - dos a cuatro al patio o la calle;
  - una o dos en el hastial;
  - una pequeña sobre la estufa.

  Llevan molduras (*lyshtvy*) y, en las casas más acomodadas, contraventanas.
- **Alrededor.** Las rodea un poyo o zócalo de barro (*pryzba*). En la estepa y en Poltava hay porches.

### La casa de pueblo de hoy (soviética y posterior)

- **Origen.** Desde los años treinta, con la colectivización, se construye una casa rectangular con:
  - recibidor;
  - despensa;
  - cocina;
  - una sala grande partida por la estufa en dormitorio y estar.

  Después de la guerra se hicieron cientos de miles de proyectos tipo. En Demydiv, por ejemplo, 900 casas de entramado revestidas de ladrillo.
- **Proyectos tipo de una planta.** Unos 50–68 m² con dos habitaciones: sala de 17–22 m², dormitorio de unos 13 m², cocina de unos 8–10 m², recibidor y **veranda de unos 10–11 m²**. Se entra desde la calle por la veranda o un cortavientos, con una segunda puerta al patio. Las habitaciones suelen pasarse unas a otras.
- **La veranda acristalada** es característica de muchas casas de pueblo. Las modernas tienen tejado casi plano.
- **Colores y materiales por región** (proyecto RE:Ukraine Villages):
  - **Járkiv:** ladrillo rojo con ladrillos blancos de adorno y motivos geométricos (rombos); verdes y azules.
  - **Sumy:** ladrillo rojo y madera pintada en azul, verde o guinda.
  - **Chernígov:** madera en un 80 %, pintada en guinda, verde, amarillo o naranja, con talla.
  - **Mykoláiv y Jersón:** enlucido azul o gris con blanco, columnas y esquinas molduradas.
  - **Zaporiyia:** ladrillo sin pintar con adornos en cornisas, esquinas y ventanas; si se pinta, azules, turquesas y blanco.
  - **Donbás:** casas de ladrillo blanco (silicocalcáreo), más sobrias.

### El pueblo y la parcela

- **Parcela y anexos.**
  - Patio vallado: tablas (*parkan*), zarzo (*tyn*) en la llanura o seto en la estepa.
  - Hoy son comunes también la chapa ondulada y los muros de ladrillo.
  - En el patio: cobertizo (*sarai*), cocina de verano, bodega (*pogreb*), pozo de cigüeñal (*zhuravel*), pocilga, gallinero y huerta detrás.
  - Parcelas de menos de 0,5 ha; una huerta típica de 600 m².
- **Disposición.** En Cherkasy la casa está separada de los anexos. En Polesia, Volinia y los Cárpatos el patio es cerrado.
- **Distancias** (normas prácticas): anexos a 1 m del lindero y a 3 m de la casa; pozo a 5–7 m de la letrina.
- **En la guerra actual.** Los partes del frente describen pueblos tomados casa por casa. Las bodegas sirven de refugio contra la artillería y se despejan con granadas. Hay que revisar cada edificio. Las casas acaban como montones de ladrillo y madera.

## 2. Reglas del generador (D288)

| Rasgo | Regla en `UkrainianHouseGenerator` / `HouseBuilder` | Por qué |
|---|---|---|
| Plantas | Una | Casa rural típica; el desván no es jugable |
| Planta | Cuerpo de 8–12 m × 5,5–7 m (largo/fondo de 1,3 a 2) más veranda de 2,6–3,2 m en un extremo | Proporciones de la jata y de los proyectos tipo |
| Entrada | Por la veranda (fachada o hastial); escalones (ganok) ante cada puerta a la calle | Proyectos tipo y zócalo |
| Zócalo | El suelo, de 0,35 a 0,6 m sobre lo más alto del terreno | *Pryzba* y cimiento de ladrillo |
| Habitaciones | 2 o 3 crujías: cocina (a veces con baño), sala y dormitorios, que se pasan unas a otras; despensa tras la veranda a veces | Proyectos tipo soviéticos |
| Puerta trasera | A veces, de la cocina (o la veranda) al patio | Segunda salida al patio de los proyectos tipo |
| Ventanas | 2–4 a la calle, 0–1 atrás por habitación, 1 en el hastial; veranda acristalada | Descripciones de la jata y la veranda |
| Molduras y contraventanas | Molduras en todas las de fachada; contraventanas en el 40 % de las casas | *Lyshtvy* y contraventanas |
| Tejado | Cuatro aguas (70 %) o dos aguas, 24–34°, alero de 0,5 m; la veranda con una agua casi plana; chimenea sobre la cocina | Tejado más común y veranda moderna |
| Cubierta | Pizarra ondulada gris (la más común) o chapa verde, roja o azul | Siglo XX |
| Colores | Seis paletas: encalada con azul, enlucida azul, enlucida amarilla, ladrillo rojo, ladrillo silicocalcáreo, madera pintada | RE:Ukraine Villages por región |
| Paredes que se atraviesan | La veranda (madera y cristal) y los tabiques. La fachada, el muro entre veranda y casa y la despensa son de obra | Materiales reales |
| Estufa (pich) | Un bloque de mampostería en una esquina de la cocina, cobertura dentro | Elemento central de la casa |

**Compromisos de jugabilidad (no son reales):**

- **Puertas de 1,2 m.** Las reales miden 0,8–0,9 m. Con el radio de navegación de 0,4 m, una puerta de 0,9 m queda cerrada para la IA.
- **Paredes de 0,25 m.** Las de ladrillo real tienen 0,38–0,51 m. Se mantiene el grosor que ya usan las coberturas y las ventanas.
- **Ventanas sin cristal.** Huecos por los que se ve y se dispara.

## 3. El pueblo en el creador de mapas

**Objetos de pueblo nuevos** (geometría provisional, catálogo):

- **Vallas de tablas** (natural o pintada) **y de chapa:** se atraviesan a tiros y tapan la vista, pero no son cobertura.
- **Valla de ladrillo:** es cobertura.
- **Cobertizo, cocina de verano y pozo:** son cobertura.
- **Bodega (pogreb, льох):** edificio con interior (JUG-101, ver §4).
- **Vallas en línea:** con «L · Valla en línea» se arrastra el trazado y se ponen los tramos seguidos.

**Cómo se monta una calle:**

- casas en hilera a lo largo de la calle, con la fachada (y sus ventanas) hacia ella, a unos 5–8 m detrás de la valla;
- parcelas de 20–30 m de ancho;
- anexos y huerta detrás.

## 4. Dos plantas, bodegas y ruinas (JUG-101, D290; JUG-102, D291–D292)

**Casa de dos plantas.** Es la casa de ladrillo de los años 70–90 y las nuevas de las afueras: cuerpo principal más alto, con la misma veranda de una planta delante.

- Planta baja: recibidor con la escalera junto a la pared trasera, cocina con baño, y sala con dormitorio.
- Arriba: rellano y dos o tres dormitorios con baño, con ventanas a todas las fachadas.
- Techo de cuatro o dos aguas sobre la planta alta.

**Bodega enterrada (pogreb, льох; JUG-102, D291).** El sótano típico del campo ucraniano: una bóveda encalada bajo tierra a la que se baja por una escalera. En la guerra hace de refugio para civiles y soldados.

- Dentro: estantes a un lado y barriles al fondo.
- Entrada (JUG-308, D622), de dos tipos: un cuello angosto con el techo que baja hacia atrás hasta el suelo, o un frente con hombros que sostiene un montículo largo. Remate de losa, frontón, arco o recto; puerta de tablas y caño de ventilación.
- Bóveda de unos 2,9 m bajo el terreno, con un montículo de tierra y pasto encima.
- En una ladera, la puerta queda a ras del suelo de delante.
- El juego la trata como una casa de dos plantas: la IA baja, la despeja y la ocupa. Se entra con clic derecho en la puerta, el techo de la entrada o el montículo.
- Destrucción (JUG-309, D623): la entrada y las paredes se rompen. La tierra de encima se marca con un solo cráter. El techo aguanta 8 impactos directos de 152 mm y después cae; queda un pozo por el que se baja y se sube.
- Apoyo (JUG-310, D624): lo que se queda sin nada debajo cae, y los cascotes bajan por la escalera.
- Casas y escalera (JUG-311, D625): el apoyo vale también para las casas; la escalera de la bodega se rompe por peldaños y queda la rampa de tierra.
- Peso y apoyo (JUG-312, D626): los escombros caen, se vuelcan o se quiebran según su apoyo; un cabio sin cumbrera cae; la escalera de la bodega es una losa hueca por debajo, sin rampa de tierra.

**Casa y terreno (D291).** La casa no sigue al terreno. Se puede apoyar tierra contra una pared o cavar al lado sin que la casa suba ni se hunda. Los escalones de la puerta salvan lo que baje el terreno delante.

**Casas dañadas y en ruinas (D292).** Representan los combates y bombardeos de antes de la batalla. Se elige en «Estado».

- **Dañada (marcas de batalla, no una ruina):**
  - conserva el tejado, con 1 a 3 agujeros de verdad (cabios rotos y tejas caídas dentro);
  - 2 a 5 impactos en las paredes, con el revoque saltado; se ve y se dispara por ellos;
  - a veces una brecha por la que se entra;
  - casi todas las ventanas sin vidrio o sin marco;
  - puertas arrancadas, algunas tiradas en el suelo;
  - algo de hollín y pocos escombros.
- **En ruinas:**
  - sin tejado; la chimenea sigue en pie;
  - paredes desmoronadas en escalones, más enteras en las esquinas, con el ladrillo a la vista;
  - varias brechas, también por dentro;
  - vigas quemadas, chapas caídas y ceniza;
  - montones de cascotes y ladrillos sueltos;
  - la mitad de los muebles fuera.
- Las brechas a ras de suelo son entradas reales: la IA puede entrar por ellas.
- Es un estado fijo. La destrucción durante la partida es F8 (doc 17).

**Pendiente:**

- una herramienta de «parcela» (valla, casa y anexos de una vez);
- adornos de ladrillo (rombos, esquinas);
- la destrucción en partida (doc 17).

## 5. Aspecto (JUG-306, D620)

Paredes, tejados y carpintería tienen texturas y piezas propias desde el 27/12/2026. Las medidas y las plantas de las secciones 2 y 4 no cambian. Detalle en `docs/tareas/JUG-306.md`; el plan de los demás edificios está en el doc 26.

## Fuentes

- [Ukrainian khata — Wikipedia](https://en.wikipedia.org/wiki/Ukrainian_khata)
- [Folk architecture — Encyclopedia of Ukraine](https://www.encyclopediaofukraine.com/display.asp?linkpath=pages\F\O\Folkarchitecture.htm)
- [Хата (житло) — ВУЕ](https://vue.gov.ua/%D0%A5%D0%B0%D1%82%D0%B0_(%D0%B6%D0%B8%D1%82%D0%BB%D0%BE)) y [Українська хата — Вікіпедія](https://uk.wikipedia.org/wiki/%D0%A3%D0%BA%D1%80%D0%B0%D1%97%D0%BD%D1%81%D1%8C%D0%BA%D0%B0_%D1%85%D0%B0%D1%82%D0%B0)
- [RE:Ukraine Villages Regions — balbek bureau](https://www.balbek.com/reukraine-villages-regions-en) y [RE:Ukraine Villages](https://www.balbek.com/reukraine-villages-en)
- [Проекты сельских жилых домов — справочник «Сельский дом»](https://vodalos.ru/spravochniki-stroitelya/selyskii-dom/razdel-1/p4-3)
- [Архитектура советского села 1955–1970](https://ussr.totalarch.com/general_history_architecture/1955_1970/village)
- [Ukrainian Farm Buildings — Manitoba (estudio histórico)](https://www.gov.mb.ca/chc/hrb/internal_reports/pdfs/ukrainian_buildings_intro.pdf)
- [Госпбудівлі: сарай, літня кухня — норми](https://stroitel.kh.ua/normy/dilianka/hospbudivli)
- [Household plot — Wikipedia](https://en.wikipedia.org/wiki/Household_plot)
- [Frontline report: Rodynske, cellars — Euromaidan Press](https://euromaidanpress.com/2025/08/14/ukrainian-marines-rodynske-pokrovsk-encirclement/)
- [Liut Brigade, liberation of a village — Militarnyi](https://militarnyi.com/en/news/soldiers-of-the-liut-brigade-show-the-liberation-of-the-village-from-the-enemy/)

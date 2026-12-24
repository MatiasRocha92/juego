# 18 — Creador de mapas (fase WB, D282)

Pedido del usuario (18/11/2026): un creador de mapas como el WorldBuilder de Company of Heroes o el editor de Call to Arms. No el mismo software: lo que esos editores permiten lograr. Con él creará mapas y probará la IA en «una partida un poco más realista». El juego es modeable: los mapas y addons de los jugadores tienen que durar (memoria «juego modeable»).

## Principios

- **Dentro del juego.** El editor es una escena del juego exportado (botón «Creador de mapas» del arranque), porque los jugadores no tienen el editor de Godot.
- **Datos, no nodos.** Un mapa es un archivo versionado (`schema_version`) con:
  - terreno: alturas y, más adelante, máscaras;
  - instancias de definiciones, con un ID persistente cada una;
  - zonas y apariciones.

  Al jugar, el mapa se construye desde esos datos. Nunca se guarda una copia de la escena.
- **Probar desde el editor.** Un botón guarda y abre la partida en ese mapa, con toda la IA. Al salir se vuelve al editor con el mismo mapa.
- **Todo se puede deshacer.** Cada trazo de pincel o colocación es una operación del historial.
- **Conducta genérica.** La IA no depende del mapa. Los edificios del mapa usan el mismo `Building` que los laboratorios.
- **Validar antes de jugar** (doc 04): IDs únicos, apariciones dentro del mapa y sobre suelo transitable, edificios con portales conectados.

## Formato (versión 2; la 1 se sigue leyendo)

Archivo JSON en `user://maps/<id>.map.json`:

```text
schema_version: 2 (JUG-151, D345; los de la versión 1 cargan con las capas por defecto)
map_id, display_name
size_m: lado del mapa en metros (cuadrado, centrado en el origen)
cell_m: 1.0 (separación de las alturas)
heights: base64 de PackedFloat32Array, (size+1)² valores, fila a fila (z) y dentro, x
spawns: [{spawn_id, faction_id, x, z, yaw_degrees, count, layer_id}]
objects: [{object_id, definition_id, x, z, yaw_degrees, y?, params, layer_id}] (WB-2; la altura sale del terreno, salvo `y` en casas y bodegas: altura fija de su base, D291; ajustable con la flecha verde y el giro con el anillo magenta)
  params de una casa (WB-3): {seed, style ("ua" por defecto, o "lab"; D288), floors (1–2, solo «ua»), damage ("", "damaged" o "ruined"), wall_texture, wall_textures {"L0S": id…}, floor_texture} (floors y damage: D290)
  params de una bodega (definition_id "cellar", D290): {seed}
ground_layers: [id de TextureLibrary] (WB-4, opcional, hasta 4)
ground_weights: base64, 4 bytes por vértice que suman 255 (WB-4)
grass_density: base64, 1 byte por vértice (WB-4, opcional)
roads: [{road_id, kind, width, points, surface, shoulder, shoulder_texture, layer_id}] (WB-6)
layers: [{layer_id, name, kind ("group", "terrain", "ground", "grass" o "items"), parent_id, hidden, locked, default_for}] (D345)
  En orden. Grupos con `parent_id` vacío o de otro grupo. Una capa de cada tipo de campo. Una capa
  de cosas por defecto para cada tipo (roads, buildings, objects, spawns): las cosas con `layer_id`
  vacío (o desconocido) van ahí. Ocultar y bloquear son del creador: la partida no mira las capas.
backdrop (JUG-185, opcional; sin cambiar la versión): {file, source, x, z, yaw, width, height, opacity, visible}
  Imagen de fondo para calcar. `file`: copia de la imagen junto al mapa (`user://maps/<id>.calco.<png|jpg|webp>`);
  `source`: nombre de la imagen original; centro, giro (°, como las agujas del reloj) y lado en metros. Solo
  la usa el creador; si falta el archivo, el mapa abre sin imagen y con aviso.
```

## Incrementos

| Tarjeta | Resultado observable |
|---|---|
| **WB-1 (JUG-094)** hecha | Editor con terreno (subir, bajar, alisar, aplanar), apariciones de cada bando, deshacer/rehacer, guardar/cargar y «Probar»: partida con IA en ese terreno |
| **WB-2 (JUG-095)** hecha | Paleta de objetos: sacos, muros bajos y altos, vallas, cajas, árboles provisionales. Seleccionar, mover, girar, borrar, con ajuste al terreno |
| **WB-3 (JUG-096)** hecha la primera parte | Edificios. Primero las casas del generador por semilla, como herramienta; después, con `ingeniero-destruccion`, el **modelo de datos del edificio destructible** (doc 17 §6) y un kit de paredes, huecos y forjados |
| **JUG-101** hecha (D290) | Herramienta «L · Valla en línea» (arrastrar; un solo deshacer); casas de dos plantas; bodega con interior; casas dañadas o en ruinas |
| **WB-4 (JUG-097, JUG-098)** hecha: suelo y pasto alto (provisional); árboles dispersos cuando haya modelos | Pintura de suelos (pasto, tierra, barro, asfalto) y vegetación dispersa (pasto y árboles con MultiMesh) |
| **JUG-150** hecha (D344) | HUD nuevo (maqueta `dibujos/maqueta-panel`): barra superior, páginas de herramientas, Capas por tipo de contenido (ver, bloquear), inspector, Historial y barra de estado. Siguen: A capas guardadas en el formato, B borrador y cubo, C herramientas de autor, D sonido, zonas y pruebas |
| **JUG-151** hecha (D345, D346) | Capas guardadas en el formato (versión 2): crear, renombrar, agrupar, ordenar, aislar, copiar y pegar (IDs nuevos, también entre mapas), borrar, pasar un objeto a otra capa. Borrador de cosas, borrar suelo y cubo (suelo o pasto; contiguo, todo el mapa o rectángulo) |
| WB-5 | Zonas y objetivos; mando enemigo asignado a un edificio (F6-8); validadores con avisos |
| WB-6 | Caminos y carreteras; trincheras colocadas (doc 12) |
| WB-7 | Mapas grandes (hasta 2 km) por sectores: mallado, colisión y navegación por teselas |
| WB-8 | Addons: carpeta de mapas y definiciones del usuario; política para mods con código (riesgo de seguridad, a decidir con el usuario) |

## Plantillas (JUG-155, D352)

Archivo JSON en `user://map_templates/<template_id>.template.json` (versión 1): `schema_version`, `template_id`, `name`, `objects: [{definition_id, dx, dz, yaw_degrees, y_offset?, params}]`. No lleva capas ni IDs, y los mapas no guardan referencias a plantillas.

## Reglas del pintado automático en el mapa (JUG-159, D356)

Campo opcional `auto_rules` del archivo del mapa (sin cambiar la versión): lista de hasta 8 reglas `{enabled, texture, mode (0 pendiente mayor, 1 pendiente menor, 2 altura mayor, 3 altura menor, 4 cerca de un camino, 5 lejos de los caminos), value, blend, rough, grass (−1 no toca)}`. Sin el campo, las de fábrica. También `ground_manual` (base64, un byte por vértice pintado a mano, D354).

## Herramientas de autor (punto C, D347)

Aprobadas por el usuario el 27/11/2026. Se hacen de a una, de la más fácil a la más difícil. El número entre paréntesis es el de la lista que se le propuso al usuario.

| Orden | Herramienta | Condiciones del usuario | Estado |
| --- | --- | --- | --- |
| C-1 | Regla: medir distancias en metros (17) | — | hecha (JUG-152, D348): página «Análisis», tecla M |
| C-2 | Selección múltiple con caja: mover, girar, copiar y pegar juntos (14) | — | hecha (JUG-153, D349): caja, Mayús/Ctrl+clic, Ctrl+A/C/V/D, mover, girar, borrar y pasar de capa en grupo |
| C-3 | Repetir en fila o en rejilla, alinear, ajustar a la rejilla (16) | — | hecha (JUG-154, D350; ejes del elegido y saltear ocupados en JUG-155, D351): rejilla G (0,5–8 m), repetir con giro y casas variadas, alinear, repartir, igualar giro |
| C-4 | Plantillas propias: guardar una selección y reutilizarla en cualquier mapa (15) | — | hecha (JUG-155, D352): «Guardar como plantilla…», Objetos › Plantillas, herramienta T con vista previa |
| C-5 | Pincel de dispersión: objetos, arbustos o escombros al azar, variando giro y tamaño (5) | — | hecha (JUG-156, D353): Objetos › Dispersar (K), varios objetos, densidad, separación, tamaño (`params.scale`) y giro; Mayús saca; arbustos y escombros llegan con C-14 y C-19 |
| C-6 | Pintado automático por pendiente o altura: barro en laderas, pasto en lo plano, tierra cerca del agua (8) | Siempre se puede corregir pintando encima | hecha (JUG-157, D354; reglas libres, caminos, borde irregular y pasto alto en JUG-158, D355; en hilos y reglas guardadas con el mapa en JUG-159, D356; agua con C-18): Pincel › Auto (U), 3 reglas por pendiente/altura, «Aplicar a todo el mapa» y pincel; se corrige pintando encima y «No tocar lo pintado a mano» (marca `ground_manual`) |
| C-7 | Línea de visión desde un punto (18) | — | hecha (JUG-160, D357): Análisis › Visión (O); verde visto, rojo tapado, misma regla que la vista del juego; postura del que mira y del buscado, alcance 10–400 m, altura extra; se recalcula al cambiar el mapa |
| C-8 | Sellos de relieve: colina, barranco, terraplén, dique (7) | — | hecha (JUG-161, D358): Terreno › Sello (H): loma, hondonada, meseta, terraplén, zanja ancha; ancho, largo, alto, talud, giro R; vista previa del contorno; se suma al terreno, un deshacer |
| C-8b | Caminos: elegir, terraplén con nodos y uniones (pedido del 27/11, antes de C-9) | — | hecha (JUG-162, D359): «Seleccionar» elige caminos; nodos con arrastre, RePág/AvPág y Supr; terraplén/desmonte con altura, talud, corona y cunetas y vista previa; uniones en T redondeadas y punta con punta; `Earthwork` sirve para las vías |
| C-8c | Caminos: arreglo de limitaciones (retoques sobre la obra, puentes, cruces en X redondeados, banquina del codo, rapidez, aviso al pegar) | — | hecha (JUG-163, D360) |
| C-9 | Terreno con casa: rectángulo con valla, casa, portón y anexos alineados (2) | — | hecha (JUG-164, D361; JUG-165, D362): «Parcela» (J) con patio, huerta, frutales, aplanado, portón que se abre y calle con casas; en la partida vallas, portones y adornos se rompen o salen despedidos con física (JUG-167, D364) |
| C-10 | Mapa de cobertura: protección y campo abierto en colores (19) | — | hecha (JUG-166, D363): «Cobertura» (Y) en Análisis |
| C-11 | Obstáculos: alambrada, dientes de dragón, campos minados marcados (12) | Cada uno existe suelto, para ponerlo en cualquier parte | hecha (JUG-174, D380–D382): alambrada de concertina y de postes (se cruza despacio o se rodea; también en «Valla en línea»), diente de dragón, erizo checo, campos minados marcados de tres tamaños (la IA los rodea; entra solo si el jugador lo manda) |
| C-12 | Trincheras en el creador, pozos de tirador, posiciones preparadas (11) | — | hecha (JUG-175, D383–D386): trinchera trazada con la herramienta Caminos, tipo «Trinchera» (curva, nodos, pegado; las que se tocan se unen, T y cruces abiertos), pozos de 1 y 2 soldados, parapeto de sacos bajo, posiciones de tirador y de ametralladora; en la partida, ya cavadas Arreglada en JUG-176 (D387–D391): superficie continua en curvas, T y cruces; aspecto de obra a pala; ancho del fondo y hondura por trinchera; hueco visible en el creador; se sale trepando; pozos sin rampa. Más real en JUG-177 (D392–D397): barro con charcos en el fondo, paredes y uniones curvas a pala, y bombas sobre trincheras sin trabas. JUG-178 (D398–D402): sin techo invisible (tiras derrumbadas sin hueco, hasta 64 recortes por trozo), recortes incrementales y puntas a pala. JUG-179 (D403–D405): no pasan bajo casas, caminos, árboles, muros ni vallas; barro solo en el fondo; fondo levantado como tierra removida. JUG-180 (D406): los cascotes chicos caen al fondo. |
| C-13 | Campos de cultivo con surcos: girasol, trigo, rastrojo, tierra arada (4) | — | pendiente |
| C-14 | Líneas de árboles entre campos (3) | Gruesas, con matorrales y arbustos (los arbustos se suman más adelante) | pendiente |
| C-15 | Calle con casas: los costados se llenan de terrenos con casa, cobertizo, valla y huerta (1) | Opción para ir más rápido, no por defecto | pendiente |
| C-16 | Vía de tren; postes con cables (9) | El terraplén es opcional. Los postes con cables son una herramienta aparte: el usuario elige dónde, o de dónde hasta dónde, van | pendiente |
| C-17 | Puentes y alcantarillas donde un camino cruza agua (10) | Cada pieza existe también suelta | pendiente |
| C-18 | Arroyo o río: cauce, agua y orillas (6) | Nivel del agua modificable; si queda más bajo que el cauce, quedan barro y charcos | pendiente |
| C-19 | Zona ya dañada: cráteres y casas rotas desde el inicio (13) | Distintos tipos de daño elegibles en el creador | pendiente |

Pedidos aparte, junto a la parcela (27/11/2026): pedazos de vallas y portones que duran poco (JUG-168, D365); entrada de bodega chica (JUG-169, D366); cocina de verano y cobertizo como edificios con variantes (JUG-170, D367); modelos con variantes y destrucción como las casas para muros, vallas de ladrillo, bloques, sacos, cajas y pozos (JUG-171, D368); tres tipos de casa nuevos con desplegable «Tipo» (JUG-172, D369). Los árboles quedan para más adelante.

Arreglos de JUG-173 (27/11/2026, D370–D379): tejados ocultos solo si el jugador lo elige (R o botón «Tejados» en la partida); lista «Variante» para los objetos con modelo; cambiar la casa de una parcela rehace la parcela; tipos de casa nuevos «En L con terraza» y cuadrada de dos plantas (Plantas 2 + Tipo «Cuadrada»); cobertizo a una agua; dibujo de superficie en muros, sacos y paja; granadas dañan muros y sacos (no casas); «Guardar el campo» guarda los objetos sueltos rotos.

Después de C viene D: sonido, zonas y pruebas.

## Riesgos conocidos

- Parte de la IA da por hecho un suelo a la altura 0 (amenazas probables a y = 0, por ejemplo). En terreno con relieve habrá que medir la altura del suelo en esos puntos. Se corrige cuando una prueba lo muestre, tarjeta por tarjeta.
- El horneado de navegación de un mapa grande con celdas de 0,1 m es lento. WB-1 mide su coste; WB-7 lo resuelve por teselas.

## Mapas grandes (JUG-184, D420)

El creador ofrece 64, 128, 256, 512 y 1024 m. En los de más de 256 m la navegación se hornea por teselas de 64 m. 2048 m queda pendiente: pasto por cercanía, archivo comprimido y navegación lejana más gruesa.

## Vista de todo el mapa e imagen de fondo (JUG-185)

- **Ver todo el mapa** (botón arriba o tecla Inicio): la cámara sube hasta ver el mapa entero desde arriba, con el norte arriba, en la zona que no tapan los paneles. Otra vez: vuelve a donde estaba. La rueda del mouse llega hasta esa misma altura; lejos, cada paso aleja un 25 % (cerca, un 15 % como siempre). Desde lejos no hay sombras ni pasto alto (no se verían y costarían).
- **Calco** (página de la barra izquierda): «Cargar imagen…» abre el diálogo de archivos de Windows (PNG, JPG o WEBP). La imagen se pone sobre todo el mapa, proyectada solo sobre el terreno; se arrastra con el mouse, se gira, se cambia el ancho, la transparencia y se oculta. **Calibrar la escala**: «Marcar dos puntos», clic en dos lugares de distancia conocida, escribir los metros reales y «Aplicar escala». Mover, girar, escalar, calibrar, poner y quitar se deshacen. Nunca aparece en la partida.

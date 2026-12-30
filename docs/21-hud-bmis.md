# 21. HUD BMIS y modo artillero

Pedido del usuario del 27/12/2026. Referencias en `HUD-nuevo/` (PDF y cinco imágenes). Reemplaza el HUD anterior de la partida.

## Decisiones del usuario

- F1–F5 son del panel de comandante. Las teclas de prueba empiezan en F6.
- Esc abre un menú con las teclas y las ayudas que antes estaban en pantalla.
- E sigue girando la cámara. La vista del artillero se abre con el botón ARTILLERO del monitor o con V.
- Sin combustible.
- APOYO: el escuadrón cubre con fuego a los que avanzan.
- Textos del monitor en cirílico para vehículos rojos (БТ, ОФ, ПКТ) y en inglés para azules (AP, HE, COAX).
- Letra JetBrains Mono, que se tiene que poder cambiar.

## Etapas

| Etapa | Contenido | Estado |
|---|---|---|
| 1 | Consola de abajo, barra de arriba, monitor con mapa, menú de Esc | Hecha (JUG-297), falta la prueba del usuario |
| 2 | Vista del artillero con cámara térmica; manejar, apuntar, elegir arma y disparar | Hecha (JUG-299), falta la prueba del usuario |
| 3 | Estado de la unidad: modelo en alambre coloreado por daño, nombre y jerarquía (sin retrato, pedido del usuario) | Hecha (JUG-301), falta la prueba del usuario |
| 4 | Matriz de 12 acciones con submenús; lo que hoy está en paneles sueltos | Hecha (JUG-298 vehículos, JUG-302 infantería), falta la prueba del usuario |
| 5 | Panel de comandante F1–F5 con esperas | Hecha (JUG-303), falta la prueba del usuario; F2 y F3 esperan a los drones |

Los drones no existen en el juego: DRONE y sus botones quedan apagados hasta que tengan su propia tarea.

### Etapa 2: qué se acordó

- Se mueve la cámara principal, no se dibuja la escena dos veces. El minimonitor es una segunda cámara chica y de pocos cuadros.
- W adelante, A izquierda, S freno y reversa, D derecha. El ratón mueve la torreta a su velocidad real y el clic izquierdo dispara.
- Los ocho botones de arriba del monitor eligen arma. ZOOM 1x/4x/8x/12x; MODO día, térmica y noche; FILTRO blanco o negro caliente.
- Sin conductor vivo no se maneja; sin artillero no se dispara. La batalla sigue corriendo.
- V abre la vista; el humo de motor es Mayús + G.

## Reglas de armado

- El estado (`BmisState`) no sabe de colores ni de tamaños; el aspecto (`BmisTheme`) no guarda estado.
- Las medidas están en píxeles de la imagen de referencia (2688 × 1512) y se multiplican por `unit`.
- Solo los módulos tienen aspecto de metal, sin franja que los una (JUG-322). El resto de la pantalla queda para el campo.
- El estado de la unidad y la matriz se ven solo con algo elegido. El tamaño lo elige el jugador: `unit` ya lo incluye.
- Una tecla sin función se ve apagada y lo explica al pasar el ratón. No se finge que anda.

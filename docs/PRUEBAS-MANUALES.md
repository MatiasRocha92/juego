# Pruebas manuales

Los comandos se ejecutan desde la raíz del proyecto. `Godot` = `./Godot_v4.7.2-stable_win64.exe`.

**Vigentes:** PM-M3-06 (campo de pruebas), PM-M3-07 (posturas), PM-M3-08 (oído y señales), PM-M3-09 (avance cauteloso), PM-M4-01 (heridos y abatidos), PM-M4-02 (RCP), PM-M4-03 (tratamiento y rescate), PM-M4-04 (arrastre), PM-ART-02 (animaciones de bajas y rescate) y PM-ART-03 (posiciones de tiro y fuego en marcha). Desde D090 el menú de arranque abre esos dos laboratorios y, desde D108, también el de heridos. Los laboratorios de las pruebas PM-M1-01 a PM-M3-05 (movimiento, combate, cobertura y avance por saltos) quedan en `tests/fixtures/labs/` como escenarios de las pruebas automáticas, que cubren lo que comprobaban. Esas pruebas manuales se conservan como referencia; ya no se pueden hacer desde el menú.

## Blindaje del Bradley (JUG-336)

1. Laboratorio de vehículos: gira alrededor del Bradley y mira los ladrillos, el escudo del comandante y las rejas de atrás.
2. Gira la torreta y baja la rampa (B): nada se atraviesa.
3. Tira al costado con 25 o 30 mm: quedan agujeros chicos y no cae ningún ladrillo.
4. Tira un RPG y un TOW: agujero grande y caen los ladrillos cercanos; el casco no se rasga.
5. Mortero o artillería cerca de la parte de atrás: las rejas se doblan y se cortan.

## Rejas y jaulas antidrones (JUG-338)

1. Laboratorio de vehículos: agrega un BMP-2M («+ BMP-2M») y míralo de todos lados.
2. Abre sus puertas: cada reja se abre con la suya. Gira la torreta y sube el cañón: no toca la jaula.
3. Tira mortero cerca del BMP y del Bradley: las barras se doblan y se cortan.

## Blindaje que protege (JUG-339)

1. Laboratorio de vehículos: tira un RPG al costado del Bradley. Un ladrillo explota, el cohete no perfora y los vecinos quedan negros. Otro tiro en el mismo hueco perfora.
2. Tira RPG al costado del BMP-2M: unos rebotan sin detonar y caen; otros detonan en la reja.
3. Mortero de 120 sobre la torreta: la jaula se arranca y cae al costado.

## Luz volumétrica (JUG-335)

1. En un mapa con árboles, O y «Atardecer»: baja la cámara y mira hacia el sol; se ven rayos entre los troncos.
2. De noche, una explosión (F7): el aire de alrededor se enciende y el fuego conserva su forma.
3. Esc, Vistas, «Luz volumétrica»: se apaga y se prende.

## Piso de la casa que se rompe (JUG-334)

1. Rompe una fachada con artillería y mira de costado: el montículo tapa el borde del piso y baja parejo hacia afuera.
2. Sigue tirando en el mismo lugar, ya sin techo: en el piso queda un cráter con tierra, tablas partidas y pocos cascotes.
3. En la casa en L, tira sobre la terraza y también al pasto pegado a ella: el borde de cemento se parte.
4. Manda soldados a cruzarlo. Guarda el mapa y vuelve a abrirlo: el cráter sigue.

## JUG-333 — Montículos de escombro (29/12/2026)

En «laboratorio_destruccion», F7 (152 mm) contra la fachada de una casa:

1. Queda una pila alta contra la pared y baja lejos de ella, adentro y afuera, del material de la casa.
2. Otra explosión en el mismo sitio la hace crecer; si la pared cae, la pila se achata.
3. En una casa de dos plantas, al romper el piso lo de arriba cae abajo.
4. Los soldados entran por la puerta y la brecha, y se cubren detrás de lo alto.

## JUG-332 — Ramas deshechas (29/12/2026)

1. En «arboles», tira una de 152 mm al pie de un árbol: quedan el tronco, pocas ramas peladas y astillas.
2. Voltea un árbol chico con el Bradley: cae con hojas y las pierde al golpear el suelo.

## JUG-331 — Humo, árboles caídos y hojas (29/12/2026)

1. En «arboles», tira unas 10 de 152 mm: el humo se aclara solo y al medio minuto el terreno queda limpio.
2. Los árboles caídos quedan en tronco y ramas, sin palos rectos; las hojas del suelo se van a los 12 s.
3. Una granada de humo dura lo mismo que antes.

## JUG-330 — FPS libres y explosiones (29/12/2026)

1. Abre la ventana de rendimiento (tecla a la izquierda del 1): los FPS pasan de 60 y no figura un tope.
2. En un mapa con árboles y casas, tira unas 10 de artillería seguidas: no debe trabarse, y hojas, tierra, terrones, humo y cráteres se ven como antes.
3. Mueve un Bradley y páralo: las orugas giran al andar y quedan quietas al parar.

## JUG-328 — Muchas explosiones (29/12/2026)

1. Abre la ventana de rendimiento, elige F7 y 152 mm y tira 10 seguidos en «arboles». Mira el número más bajo y cuánto tarda en volver.
2. Que los pedazos de tierra, astillas y trocitos no atraviesen paredes ni el suelo.
3. De noche, una explosión junto a árboles: sigue proyectando sus sombras.
4. Una sola explosión se ve igual que antes.

## Ventana de rendimiento (JUG-327, 29/12/2026)

1. Tecla a la izquierda del 1: aparece arriba a la derecha. Otra vez: se va. Igual en el creador, los laboratorios y el menú principal.
2. Arrastrarla, achicarla con «–» y cerrar el juego: al volver está igual y en el mismo lugar.
3. Tirar explosiones: el gráfico marca los tirones y la frase dice si frena la placa o el procesador.
4. Escribir el nombre de un mapa en el creador con esa tecla: no abre nada.

## Humo de las explosiones (JUG-326, 29/12/2026)

1. Tirar unas 20 o 30 explosiones seguidas de distinto tipo en lugares separados. El humo nuevo debe abrirse a la misma velocidad que en la primera.
2. Dejar de tirar y mirar las nubes 30 s: se mueven parejas, sin saltos, y las chicas se desvanecen antes que las de 155 mm.
3. Tirar una explosión sobre una nube que ya se está yendo: la nueva se ve entera desde el principio.
4. Granada de humo, fósforo, vehículo que se quema y explosión de noche: el aspecto de siempre.

## Caminos en mapas grandes y cráteres (JUG-325, 29/12/2026)

1. Creador, mapa nuevo de 1024 m, Caminos: trazar uno largo moviendo el ratón. Debe ir fluido; la franja amarilla puede ir apenas detrás.
2. Terminarlo, arrastrar un nodo y soltar: queda como siempre (el terraplén, las uniones con otros caminos). Al terminar o soltar hay una pausa corta.
3. Deshacer y rehacer: vuelve exacto.
4. Partida en un mapa con pasto pintado, artillería (F7) varias veces: sin el tirón de cada cráter; el pasto desaparece del cráter unas décimas después.

## Mirar como una persona y alejar más (JUG-324, 29/12/2026)

1. Rueda apretada y arrastrar hacia arriba hasta el tope: se ve el campo a la altura de los ojos, con cielo.
2. Así, elige soldados con un recuadro y mándalos con clic derecho: responden solo los que se ven.
3. Aleja con la rueda hasta el tope: entra un mapa mediano entero y las casas tienen sombra.

## Rueda apretada (JUG-323, 29/12/2026)

1. En un mapa, aprieta la rueda y arrastra: gira a los lados y se inclina arriba y abajo. Al soltar, el puntero vuelve a su lugar.
2. Acerca y aleja: la inclinación se mantiene. Dos toques a la rueda: vista normal.
3. Baja la vista del todo al lado de una loma y muévete con WASD: la cámara nunca queda bajo tierra.
4. Con la rueda apretada, Esc o Alt + Tab: el puntero vuelve a verse.

## HUD que tapa menos (JUG-322, 29/12/2026)

1. En un mapa, sin nada elegido: solo el monitor abajo y el botón «ESCUADRONES» en la esquina.
2. Elige un escuadrón y un vehículo: suben los dos paneles. Haz clic en el campo entre ellos: suelta la selección y bajan.
3. «ESCUADRONES» sin nada elegido: abre su página; < BACK la esconde.
4. Esc → Interfaz: mueve «Tamaño del HUD» de 100 a 0 y mira si todo se lee. Cierra el juego y vuelve: se conserva.

## Refugio precario y tierra de las trincheras (JUG-321, 28/12/2026)

1. T sobre una trinchera hecha: «Poner un refugio precario (hasta 4 soldados)». Asoma apenas del suelo.
2. Con más de 4 soldados, clic derecho sobre la loma: entran 4 y bajan por la tierra frente a la puerta.
3. F7 con mortero de 82 mm encima: aguanta dos. Con 155 mm se hunde.
4. Traza una trinchera a mano y otra con excavadora (Tab): la misma tierra, sin raya entre la oscura y la clara, y montones oscuros.
5. En el creador, en Objetos: «Refugio precario».
6. Supr sobre un refugio con soldados adentro: quedan de pie sobre el terreno.

## Refugios y refuerzo de trincheras (JUG-320, 28/12/2026)

1. Elige soldados y pulsa T sobre una trinchera hecha: «Reforzar con tablas y troncos». Uno la refuerza y los demás se cubren.
2. T otra vez, «Poner un refugio»: muévelo por la trinchera (verde, se puede; rojo dice por qué no) y haz clic.
3. Con más de 6 soldados, clic derecho sobre la loma: entran 6 y el resto se queda en la trinchera. R quita los techos para verlos.
4. F7 a unos 15 m: la cortina se levanta y vuelve. Muy cerca, se arranca.
5. F7 con mortero sobre la loma: queda un hoyo y aguanta. Con 155 mm se hunde y queda el pozo con los troncos rotos.
6. T sobre un refugio dañado: «Reparar el refugio». Supr lo quita.
7. En el creador: trinchera «Reforzada» y, en Objetos, «Refugio de trinchera»: se pega sola a la trinchera.

## Trincheras a mano y con excavadora (JUG-319, 28/12/2026)

1. En una partida, elige soldados y T: traza una trinchera. Al trazar otra, pulsa Tab: pasa a excavadora, con curvas redondas.
2. La de excavadora se termina en la mitad del tiempo y avanza de una punta a la otra.
3. F7 y F1 sobre el borde: el borde se desmorona y los terrones quedan en el fondo, sin tirones.
4. Una explosión junto a un soldado parado en el borde: si lo derriba hacia el hueco, cae adentro.
5. En el creador, Caminos, Trinchera: «Cómo está cavada» cambia el tipo de la trinchera elegida.

## Artillería sobre casas y nombres (JUG-304 y 305, 27/12/2026)

1. En un mapa con casas, F1 y clic sobre una: tiene que caer sin que el juego se trabe.
2. Elige un escuadrón: el único nombre es el del líder; la lista dice «Líder», «Soldado 2»…
3. Elige un soldado solo: sale su nombre. Nadie lo repite.

## HUD: unidad, infantería y comandante (JUG-301 a 303, 27/12/2026)

1. Elige un escuadrón: arriba a la derecha de la ficha salen distintivo, jerarquía y nombre del jefe (solo el suyo, JUG-305).
2. Elige el Bradley: se ve en alambre. Pégale con las teclas de prueba y mira cómo cambian de color las piezas.
3. MARCHA, SIGILO y clic en el campo: van en sigilo y la tecla lo sigue diciendo.
4. G y clic a menos de 30 m: uno solo lanza. Lejos, el círculo se pone rojo y dice por qué. Esc cancela.
5. Pon un escuadrón en APOYO (F) mirando al enemigo y haz avanzar a otro: suprime solo mientras el otro se mueve.
6. Bajo fuego, B: salen todos corriendo hacia atrás.
7. F1, F4 y F5, y clic: artillería, morteros y humo. Pausa el juego: la barra de espera se detiene.

## Municiones e imagen de la mira (JUG-300, 27/12/2026)

1. Elige el Bradley, V. Teclas 1 a 5: HE, AP, SABOT, COAX y TOW. Cada una descuenta lo suyo.
2. Tira con HE: destello, negro, vuelta gris. Mantén apretado: entre tiro y tiro se ve el blanco. Con COAX no se mueve nada.
3. Mueve el ratón de golpe a un lado y frena: el monitor se corre y se balancea; las líneas se ondulan.
4. Esc no: MENU, Interfaz, apaga «Destellos y fallas de imagen en la mira al disparar» y tira otra vez: solo vibra.
5. Afuera de la mira, la tecla ARMA de la matriz pasa por las municiones.

## Vista del artillero (JUG-299, 27/12/2026)

1. Juega un mapa, elige el Bradley y aprieta ARTILLERO en el monitor (o V).
2. Mueve el ratón: la torreta gira a su velocidad. Clic izquierdo dispara; la rueda cambia el aumento.
3. W, A, S y D manejan. Una marcha ya ordenada sigue hasta que tocas una.
4. Clic derecho suelta el cursor para apretar las teclas del monitor: HE, TOW, MODO, FILTRO, POV, MAPA.
5. V, Esc o RETORNO vuelven a la batalla. El vehículo sigue elegido.
6. Repite con un vehículo rojo: los rótulos van en cirílico.
7. Mayús + G prende y apaga el humo de motor.

## Órdenes del vehículo y evacuación médica (JUG-298, 27/12/2026)

1. Juega un mapa y elige el Bradley. Los botones de la derecha tienen que ser los del vehículo, sin nada suelto arriba.
2. Prueba RAMPA, MISIL, GRANADAS DE HUMO y HUMO DE MOTOR. Pasa el ratón por una apagada: dice por qué.
3. Abre PRUEBAS y pon un par de abatidos (3) cerca del Bradley, con soldados a pie.
4. Elige el Bradley y aprieta EVACUACIÓN MÉDICA (X). Los arrastran, los suben y la rampa se cierra.
5. Llévalo a otro lado y aprieta DESEMBARCAR (U). Los heridos bajan caminando y con su fusil.
6. Repite y aprieta X a mitad de camino: sueltan la camilla y el vehículo queda libre.

## HUD nuevo, etapa 1 (JUG-297, 27/12/2026)

Teclas cambiadas en la partida; las secciones de abajo usan las viejas: F3 es Mayús + F10, F4 es Mayús + F11, F5 es Mayús + F12 y la ayuda F1 está en Esc.

1. Abrir un mapa y jugar. Abajo se ve la consola; el centro de la vista queda por encima.
2. Clic en un soldado: el módulo del medio lista su escuadrón. NO DISPARAR se enciende y H la cambia igual.
3. Clic en el Bradley: dibujo de daño, averías, munición y velocidad. Sus botones aparecen sobre la consola.
4. En el monitor: ZOOM, clic en el mapa para llevar la cámara, RETORNO.
5. Esc suelta lo elegido; Esc otra vez abre el menú en pausa. Probar Teclas, Ayudas e Interfaz (tipo de letra).
6. PRUEBAS, arriba a la derecha, muestra los botones de laboratorio.

## PM-F8-01 — Cráteres de las explosiones (JUG-105)

1. En el menú de arranque, «Laboratorio de cráteres (F8)».
2. Con el cursor sobre el pasto, F7: un mortero de 82 mm. Mayús+F7 cambia a 120 mm y a artillería de 152 mm; F6, una granada.
3. Debe quedar un hoyo con borde de tierra, tierra removida, anillo quemado y el pasto quitado. La granada deja un hoyo muy pequeño.
4. Varios impactos en el mismo sitio agrandan el hoyo, como mucho unos 2,5 m. En el suelo de una casa o en una pared no cava.
5. Ordenar a un soldado que vaya al centro de un cráter: baja y queda en el fondo, sin flotar.

## PM-F8-02 — Casas destructibles (JUG-106)

1. En el menú de arranque, «Laboratorio de destrucción (F8-1)».
2. Con el cursor sobre la planta baja de una casa, F7 (Mayús+F7 elige mortero de 82 o 120 mm o artillería de 152 mm). Un mortero de 82 mm rompe un paño; la casa sigue en pie.
3. Varios disparos de artillería a lo largo de la planta baja: lo de encima se cae en cadena dentro del hueco; el resto de la casa queda en pie.
4. Los trozos caen, se amontonan y en un par de segundos quedan quietos como escombro (se puede caminar alrededor; tapan balas).
5. K: colores de carga. Verde holgado, rojo al límite; al quitar apoyos se ve cómo pasa la carga a lo que queda.

## PM-F8-03 — Granadas, daño fino y fragmentos (JUG-107)

1. En el «Laboratorio de destrucción (F8-1)», F6 (granada) junto a una pared: ninguna pieza se rompe; queda hollín en la pared y una mancha y un hoyo muy leve en el suelo.
2. F7 con mortero de 82 mm cerca de una pared: el primero puede no abrir nada; el segundo en el mismo sitio abre un agujero pequeño con bordes escalonados.
3. Artillería (Mayús+F7) de lleno contra la fachada: agujero grande, cascotes que suben varios metros y caen lejos (hasta unos 30 m), trozos medianos con física y polvo del color de la pared.
4. Los cascotes quedan en el suelo alrededor de la casa.

## PM-F8-04 — Cascotes que chocan y casas comunes que se rompen (JUG-108)

1. En el «Laboratorio de destrucción (F8-1)», artillería (Mayús+F7, F7) contra una casa del grafo con los soldados cerca: los cascotes quedan sobre el tejado, las losas y los escombros, y los que caen sobre un soldado resbalan al suelo.
2. Detrás están las tres casas comunes del juego. Granada junto a una: solo hollín.
3. Mortero de 82 mm dos veces contra una pared: agujero con el color de la pared; las molduras de esa ventana desaparecen si les toca.
4. Artillería contra la planta baja de la de dos plantas: brecha y derrumbe parcial; lo de arriba cae si se queda sin apoyo.
5. Artillería contra el tejado: ver PM-F8-05 (JUG-109).
6. Con un soldado dentro (se ocultan techo y plantas), los trozos nuevos se ocultan igual que la casa.

## PM-F8-05 — Tejado inclinado que se rompe, muebles y puertas que caen, FPS (JUG-109)

1. En el «Laboratorio de destrucción (F8-1)», artillería (Mayús+F7, F7) contra el tejado verde de la casa de una planta: el tejado sigue inclinado, con un agujero de bordes recortados por donde se ven los cabios y la cumbrera de madera. Lo que queda sin apoyo cae girado y con el color de la teja.
2. Mortero de 82 mm dentro de la casa de dos plantas, junto a un mueble: el mueble se rompe en trozos o sale despedido. Los de arriba caen si se rompe el forjado de debajo.
3. Mortero junto a una puerta de entrada: la hoja sale despedida o se astilla y el hueco queda abierto (los soldados pasan).
4. Artillería contra la escalera o los escalones de entrada: se rompen.
5. FPS: diez o más disparos seguidos (F7 repetido) contra las tres casas. Debe bajar algo en los impactos, pero no quedarse por debajo de 30 ni cerrarse. Si se cierra, guardar el log de Godot.

## PM-F8-06 — Nada queda flotando (JUG-110)

1. En el «Laboratorio de destrucción (F8-1)», varios disparos de artillería (F7) contra la misma casa hasta que caiga el tejado o un forjado.
2. Esperar a que todo se asiente y girar la cámara alrededor: ningún escombro ni cascote debe quedar en el aire. Lo que estaba sobre el tejado o el forjado cae con él o justo después.
3. Mortero junto a un mueble con cascotes encima: los cascotes caen al salir el mueble.

## PM-F8-07 — Trozos de pared y marcos de ventana que caen (JUG-111)

1. En el «Laboratorio de destrucción (F8-1)», mortero de 82 mm (Mayús+F7 hasta mortero, F7) varias veces junto a una ventana de una casa común.
2. Cuando se va la pared alrededor de la ventana, el marco, el vidrio y las molduras caen juntos al suelo. No deben quedar en el aire.
3. Artillería en la base de una pared hasta cortarla: el trozo de arriba que ya no toca nada cae entero, con su aspecto (no queda flotando como si la pared siguiera entera).

## PM-F8-08 — Guardar el campo en el mapa (JUG-112)

1. En el creador de mapas, poner dos casas y «▶ Probar el mapa».
2. Romperlas con F7 (artillería, mortero) y hacer algún cráter en el suelo. Esperar a que todo se asiente.
3. Pulsar «Guardar el campo en el mapa»: arriba aparece «Campo guardado: N casas dañadas, M escombros, K cráteres».
4. «◀ Editor»: el mensaje del editor dice que hay campo guardado; los cráteres se ven en el terreno.
5. «▶ Probar el mapa» otra vez: las casas tienen los mismos agujeros y piezas caídas, los escombros y cascotes están en su sitio, faltan los muebles y puertas que se fueron.
6. «Borrar el campo guardado» en el editor (o «Borrar el campo» en la prueba): las casas vuelven enteras y el suelo sin cráteres.

## PM-F8-09 — Pared colgada del techo (JUG-113)

1. En el «Laboratorio de destrucción (F8-1)», artillería (F7) varias veces contra la planta baja de una casa de dos plantas, hasta abrir un hueco grande.
2. La pared de arriba que se queda sin nada debajo no queda colgando del techo ni de las paredes de al lado: cae, y con ella se quiebra el trozo de techo o forjado de encima.
3. Girar la cámara: no deben quedar trozos de techo con pared en el aire.

## PM-F8-10 — El escombro hiere (JUG-114)

1. En el «Laboratorio de destrucción (F8-1)», mandar a dos soldados junto a la fachada de una casa de dos plantas.
2. Artillería (F7) contra la planta alta, encima de ellos: los que reciben trozos grandes quedan heridos, abatidos o muertos (en el registro sale el daño «crush»); los cascotes pequeños no hacen nada.
3. Un soldado lejos no recibe daño del escombro.

## PM-F8-11 — Apartarse de lo que cae y brechas (JUG-115/116)

1. En el «Laboratorio de destrucción (F8-1)», dejar soldados quietos (sin orden en curso) junto a la fachada de una casa del juego.
2. Artillería (F7) contra la pared de encima: el primer trozo puede darles; enseguida salen corriendo hacia fuera («[ESCOMBRO] … se aparta de lo que cae»).
3. Romper la pared de la planta baja hasta abrir un hueco hasta el suelo: sale «[EDIF] brecha transitable … portal BREACH-n». Mandar a un soldado dentro por el hueco: entra por él.
4. Mandar al escuadrón a cubrirse junto a un escombro grande caído: lo usan como cobertura.

## PM-F8-12 — Trincheras (JUG-117)

1. En el creador de mapas, «Probar» un mapa (o el «Laboratorio de cráteres»). Pulsar T.
2. Clic izquierdo en varios puntos: se ve la banda amarilla y «Tramo X m · total Y m». Llevar el ratón sobre una casa: la banda se pone roja y el clic no fija el punto. Clic derecho para acabar: aparece la trinchera cavada (en esta versión, al instante), siguiendo la loma si la hay.
3. Mandar un soldado al fondo: entra por la rampa de una punta y queda con los pies en el fondo.
4. F7 con el mortero cerca: cae algo de tierra contra las paredes. Mayús+F7 hasta «155 mm» y F7 a 2 m de la trinchera: la pared de ese lado cede mucho (el fondo sube pegado a ella), la otra algo menos.
5. «Guardar el campo en el mapa», volver al editor y probar otra vez: la trinchera y la tierra caída siguen ahí.

## PM-F8-13 — Trincheras con parapeto, coberturas, cruces y barro (JUG-118)

1. En una partida de un mapa del creador (o el «Laboratorio de cráteres»), T y trazar una trinchera con un codo. Se ve la textura de barro en el fondo, los taludes y el parapeto a los lados; el pasto no crece sobre el parapeto.
2. Mandar un soldado al fondo: de pie asoma la cabeza por encima del parapeto. Con F4 se ven los sitios de cobertura en el fondo.
3. Trazar otra trinchera que cruce la primera: en el cruce no quedan paredes en medio; por el fondo se pasa de una a otra.
4. Cursor sobre la segunda y Supr: desaparece, el terreno queda entero y la primera recupera su pared.
5. F7 con el 155 mm (Mayús+F7) a 2 m: la pared de ese lado cede y su parapeto baja. El cráter muestra la textura de barro, con el anillo quemado ennegrecido.
6. «Guardar el campo en el mapa», volver al editor y probar otra vez: la trinchera sigue con su tierra caída. «Borrar el campo»: desaparece también de la partida.

## PM-F8-14 — Soldados que cavan y trincheras borradas por las bombas (JUG-119)

1. En el «Laboratorio de cráteres» (o «Probar» un mapa del creador), seleccionar el escuadrón, pulsar T y trazar una trinchera de unos 10 m con un codo. Aparece la banda amarilla; el soldado más cercano va a ella, se agacha y la zanja entera baja por etapas en unos 3–4 s («terminada» en el registro). Los demás toman posiciones en la cobertura cercana (en campo abierto se agrupan).
2. Trazar otra sin nadie seleccionado: queda solo la banda. Seleccionar dos soldados, cursor encima y T: la cavan.
3. A media obra, mandar al que cava a otro sitio: deja de cavar (registro) y lo cavado se queda; seleccionar otro y T sobre la trinchera: la termina.
4. Cursor sobre una trinchera a medio cavar y Supr: la obra se cancela, lo planeado desaparece y lo cavado se queda. Otra vez Supr: se borra.
5. Mayús+F7 (155 mm) varias veces a los lados de una trinchera terminada: tras unas cuantas bombas los trozos castigados desaparecen y queda tierra removida; al final sale «desaparece entre los cráteres».
6. «Guardar el campo» a media obra, volver al editor y probar: lo cavado a medias sigue (con T se continúa).

## Pruebas automáticas (referencia)


JUG-016: en el mismo campo integrado, 6/7 permite observar sin perder al soldado. Seleccionar, ordenar carrera con doble clic y pulsar Z cuando ya lleva velocidad permite observar el tendido al descubierto. Los casos precisos de recogida junto a pared se preparan a 0,8 m en la prueba automatizada y sus capturas: deben mostrar prone_idle_compressed y no disparar a través del sólido. DIVE conserva su recorrido anterior y no recibe el nuevo preflight completo de cambio de apoyo. Cambiar a un frente libre obliga a pagar encare; los cambios de apoyo de la IA eligen recorrido recogido cuando el normal no cabe. No se añadió gateo.

Los casos de techo bajo usan fixtures de prueba, no un techo público nuevo: `--headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_prone_clearance`. Cubren ambos bandos, incorporación rechazada sin deslizarse, recuperación al quitar techo, BLOCKED a los 3 s, pausa/muerte y nuevo encare con ataque activo. Capturas reproducibles con tools/capture_prone_clearance.gd. Los clips normales anteriores aún tienen defectos visuales de apoyo; no se declaran corregidos por pasar la restricción física.
JUG-015: entrar por **Jugar campo principal integrado**, primer botón. Combate, cobertura, asomo, elección de postura, rescate y espacio del fusil están activos juntos; soldados normales conservan vida normal, 6/7 crean los de prueba. Cubrirse tras pared media, apuntar de pie por encima, agacharse y asomarse por un canto: el volumen sigue la postura/asomo reales y bloquea solo cuando ocupa el sólido. Los puestos comunes dejan 0,8 m al arma. Al vaciarse, vuelve del asomo; si falta espacio para recargar, busca orientación libre con giro gradual. No recibe balas antes de terminar la recarga. Cambiar postura durante ella obliga a recuperar apoyo y reiniciar, y caer cancela la espera. El HUD distingue recargando de esperando espacio/apoyo.

Los otros botones son **ensayos**, con las mismas reglas de arma: posturas cambia el escenario; médico declara sus 99 cargas; fusil declara su IA aislada e iniciales inmortales. Sus ayudas son excepciones de prueba visibles, no otra implementación de combate. Regresión `--suite test_integrated_gameplay`, además de Lean/Posture/Reload y resistencia `--lab field --dives`. En el ensayo del fusil las líneas muestran piezas reales, no solo una caja agregada.

JUG-012: botones **Prueba azul (6)** y **Prueba rojo (7)**, luego clic izquierdo en terreno transitable. Clic derecho, Esc o repetir botón termina. Al seleccionar, HUD dice **PRUEBA: vida infinita**. Recibe presión/supresión y conserva IA/munición/recarga, pero no pierde salud ni cae por impactos. 1/2 y herramientas de heridos mantienen salud normal.

JUG-013/014, incorporado por JUG-015: **Ensayo aislado del fusil**, dos iniciales inmortales, puerta de 1 m y pasillo; rojos/cian son piezas requeridas obstruidas/libres, amarillo recogido. Probar azul/rojo, acercarse y girar junto al muro, volver y cruzar puerta: paga 25 ticks de encare y conserva inercia. La navegación local 0,35/0,05 permite ese paso estrecho; los otros mapas conservan su resolución, con la misma cápsula física. Regresiones WS/WCM/REV e invulnerables. La regla ahora también está activa en el campo y demás escenarios; sigue pendiente un clip recogido tendido propio.

JUG-011: en el laboratorio de posturas, ordenar caminar/apuntar/recargar a varios soldados del mismo bando en momentos distintos. Cada uno debe conservar su fase y acción propias. Revisar cargador durante recarga, caída del fusil y recogida posterior. Regresiones automatizadas: `--suite test_shared_animation_library` y `--suite test_magazine_cache`. Capturas reproducibles: `Godot --fixed-fps 60 --path . --resolution 1152x648 --script res://tools/capture_reload.gd -- logs/jug011/capture` (crear carpeta antes). Rendimiento y limitaciones en `logs/jug011/LEEME.md`; las mediciones sin dibujado no validan 60 FPS gráficos.

JUG-011/D179: en campo de pruebas, F4 oculta/muestra líneas de cobertura; al seleccionar un soldado reservado, la línea amarilla debe seguirlo y desaparecer al deseleccionarlo o perder la reserva. Regresión `--suite test_cover_debug_cache` cubre también geometría mutable, eliminación de puestos, caducidad por reloj y servicio vacío. Captura comparativa `tools/capture_cover_cache.gd`, evidencia `logs/jug011/presentation/LEEME.md`.

```text
Godot --headless --path . --editor --import --quit
Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd
Godot --path . --script res://tools/capture_lab.gd -- <carpeta_para_capturas>
Godot --path . --script res://tools/capture_combat.gd -- <carpeta_para_capturas>
Godot --path . --script res://tools/capture_cover.gd -- <carpeta_para_capturas>
Godot --path . --script res://tools/capture_squad.gd -- <carpeta_para_capturas>
Godot --path . --script res://tools/capture_fire_support.gd -- <carpeta_para_capturas>
Godot --path . --script res://tools/capture_bounds.gd -- <carpeta_para_capturas>
Godot --path . --script res://tools/capture_cpr.gd -- <carpeta_para_capturas>
Godot --path . --fixed-fps 60 --resolution 1152x648 --script res://tools/capture_positions.gd -- <carpeta_para_capturas>
Godot --headless --fixed-fps 60 --path . --script res://tests/soak_combat.gd -- --minutes 10 [--seed N] [--lab cover]
```

Esperado: última línea `RESULTADO: OK` y código de salida 0. El runner ya falla si el motor registra cualquier error o aviso. Sin `--fixed-fps` también pasa, pero tarda alrededor de dos minutos. La prueba de resistencia de 10 minutos tarda unos 10 s con `--fixed-fps` y 10 minutos sin él.

Al lanzar capturas con ventana, no tocar la ventana: la entrada real del ratón y el teclado cambia la escena.

## PM-M0-01 — Escena de arranque

1. Abrir el proyecto en el editor (`Godot --path . --editor`) o ejecutarlo con `Godot --path .`.
2. Se ve una pantalla gris oscura con el texto «Juego RTS — arranque (M0)» y los datos del entorno.

Esperado: aparecen el motor 4.7.2-stable, forward_plus, vulkan, Jolt Physics, 60 Hz y la GPU real. No hay errores en la consola.

Último resultado: 2026-10-20, ejecución con ventana. Datos correctos; GPU NVIDIA GeForce RTX 3070 Ti.

## PM-M0-02 — Baseline vacío

`Godot --path . -- --baseline`

Esperado: la ventana abre y se cierra sola tras unos 660 frames, imprimiendo una línea `[BOOT] Baseline {...}` con p50/p95/p99.

Último resultado: 2026-10-20 — p50 0,342 ms · p95 0,616 ms · p99 1,389 ms (1152 × 648, sin vsync).

## PM-M1-01 — Laboratorio: cámara y selección

Abrir: `Godot --path . res://tests/fixtures/labs/lab_movement.tscn`, o ejecutar el proyecto y pulsar «Abrir laboratorio de movimiento (M1)».

1. Se ve una arena verde de 64 m entera, una pared gris horizontal con un hueco a la derecha, dos cajas, un corral cerrado y ocho cápsulas azules arriba. El panel de ayuda y registro está a la izquierda, fuera de la arena.
2. WASD desplaza la vista y no deja salir el centro de la arena. Q/E rotan y, tras rotar, W sigue moviendo «hacia arriba de la pantalla». La rueda acerca y aleja con límites.
3. Clic sobre una cápsula: queda con anillo amarillo y su ID en el HUD.
4. Shift+clic sobre otra: se añade. Shift+clic de nuevo: se quita.
5. Arrastrar un rectángulo sobre una fila: se dibuja un rectángulo amarillo y se seleccionan solo esas cuatro.
6. Clic en terreno vacío: deselecciona. Esc: deselecciona.
7. Con zoom máximo y mínimo, el clic sigue acertando en el cuerpo de la cápsula.
8. F5 reinicia el laboratorio: siguen siendo ocho soldados, de `A-SOL-01` a `A-SOL-08`.

Esperado: todo lo anterior, sin errores en la consola.

Último resultado: pendiente de prueba con ratón real. Las capturas automáticas (`tools/capture_lab.gd`) confirman los puntos 1, 5 y el anillo del punto 3.

## PM-M1-02 — Laboratorio: órdenes

Mismo laboratorio.

1. Seleccionar los 8 y hacer clic derecho al otro lado de la pared (abajo en pantalla). Aparecen 8 marcas verdes que se desvanecen y el registro dice `MOVE: 8 aceptada(s)`.
2. Los soldados rodean la pared por el hueco de la derecha, sin atravesarla ni la caja, y forman junto al destino sin quedar superpuestos. Al terminar, el registro dice `MOVE terminado: 8 llegaron`.
3. Clic derecho dentro del corral: marca roja y `no hay ruta hasta el destino`. Nadie se mueve.
4. Clic derecho sobre la pared o una caja: marca roja y rechazo con motivo. Nadie se mueve.
5. Ordenar un movimiento largo y pulsar Espacio a mitad: todos se paran en el acto y el registro dice `8 canceladas`.
6. Dar una orden nueva mientras se mueven: cambian de destino sin pararse y el registro dice `reemplazadas por otra orden`.
7. Clic derecho sin nada seleccionado: marca roja y `sin unidades seleccionadas`.
8. Variantes: mandar 1, 3 y 4 unidades a puntos distintos (esquinas, junto a una caja). Todas llegan.
9. F5 en pleno movimiento: el laboratorio vuelve al inicio con 8 soldados quietos.

Esperado: todo lo anterior sin errores en la consola. Si alguien se queda atascado debe aparecer `movimiento bloqueado` en el registro; anotar dónde y con qué orden.

Último resultado: pendiente de prueba con ratón real. Las capturas `ordered.png`, `crossing.png`, `arrived.png` y `rejected.png` confirman los puntos 1, 2 y 3.

## PM-M2-01 — Laboratorio de combate: atacar

Abrir: `Godot --path . res://tests/fixtures/labs/lab_combat.tscn`, o ejecutar el proyecto y pulsar «Abrir laboratorio de combate (M2)».

1. Se ven 4 cápsulas azules (Bando A) arriba, 4 rojas (Bando B) abajo, una pared gris en el centro y una caja a la izquierda. Desde la etapa 2 los dos bandos se disparan solos en cuanto se ven: para repetir los pasos siguientes con calma, pulsa F5 y da la orden enseguida, o ataca con los que sobrevivan.
2. Seleccionar la azul de delante (A-SOL-01) y hacer clic derecho sobre la roja de la izquierda (B-SOL-01). Salen trazos amarillos hacia ella. A los pocos disparos queda gris y tumbada, y el registro dice `B-SOL-01 abatido por A-SOL-01` y `ATTACK terminado: 1 abatieron al objetivo`.
3. Clic derecho sobre la roja de detrás de la pared (B-SOL-02): marca roja y `sin línea de tiro`. No sale ningún disparo.
4. Seleccionar la azul de la esquina (A-SOL-04) y clic derecho sobre la roja de la esquina opuesta (B-SOL-04): `objetivo fuera de alcance`.
5. Ordenar un ataque y pulsar Espacio a mitad: deja de disparar en el acto y el registro dice `1 canceladas`.
6. Ordenar un ataque y, antes de que muera el objetivo, hacer clic derecho en el suelo: el soldado deja de disparar y se mueve (`reemplazadas por otra orden`).
7. Seleccionar las tres azules de delante y atacar a la misma roja. Si una de ellas tiene a otra azul delante, se rechaza con `otra unidad en la línea de tiro`.
8. El cuerpo abatido no se puede seleccionar ni atacar, y no tapa disparos a lo que haya detrás.
9. F5 en pleno combate: el laboratorio vuelve al inicio con los 8 vivos.

Esperado: todo lo anterior sin errores en la consola.

Último resultado: pendiente de prueba con ratón real. Las capturas de `tools/capture_combat.gd` confirman los puntos 1, 2 y 3.

## PM-M2-02 — Laboratorio de combate: percepción y fuego a discreción

Mismo laboratorio, sin tocar nada al abrirlo.

1. En el primer segundo los dos bandos abren fuego solos. Los trazos amarillos solo unen a soldados que se ven: nunca cruzan la pared. Algunas balas fallan y pueden dar a quien esté detrás del objetivo, aliado o enemigo.
2. En pocos segundos cae la mayoría de los expuestos y el fuego cesa. Quedan vivos los que no ven a ningún enemigo vivo: B-SOL-02, tras la pared, no recibe ni un tiro.
3. El visor oscuro de cada cápsula marca adónde mira. Los que disparan se giran hacia su objetivo; los que andan, hacia donde van.
4. Mover a un azul superviviente para que se asome por un extremo de la pared: al ver a un rojo dispara solo en cuanto llega. Mientras anda no se para a disparar.
5. El registro no se llena con órdenes automáticas; solo aparecen las bajas (`[DMG] … abatido por …`) y las órdenes del jugador.
6. F5 repite el combate. Sin tocar nada, el resultado inicial suele ser el mismo (dispersión con semilla fija, D040).

Esperado: todo lo anterior sin errores en la consola.

Último resultado: pendiente de prueba con ratón real. Las capturas `combat_firing.png` y `combat_aftermath.png` de `tools/capture_combat.gd` confirman los puntos 1 y 2.

## PM-M2-03 — Laboratorio de combate: HUD y líneas de visión

Mismo laboratorio. Pulsar F5 y seleccionar enseguida, antes de que empiece el tiroteo.

1. Clic sobre la azul de delante (A-SOL-01). El panel muestra `A-SOL-01 · salud 100/100 · munición 30+90 · quieto` y `ve: B-SOL-01, B-SOL-03`. Desde ella salen dos líneas grises (bordes del campo de visión) y una verde hacia cada roja que ve.
2. Cuando empieza el fuego, la ficha cambia a `atacando a …` y la munición baja. Si recibe impactos, baja la salud.
3. Tras el combate, quien perdió de vista a un enemigo muestra `recuerda: B-SOL-0X NN %` y una línea naranja con una cruz en la última posición donde lo vio. Se desvanece y desaparece a los 10 s.
4. F3: se ven las líneas de todos los soldados vivos, también las de los rojos. F3 otra vez: solo las de la selección.
5. Seleccionar las cuatro azules: el panel muestra las fichas. Si alguna cae, desaparece de la selección y del panel.

Esperado: la ficha y las líneas cambian al mismo ritmo que lo que pasa en la arena, sin errores en la consola. Anotar si el panel tapa demasiado la arena con varias fichas.

Último resultado: pendiente de prueba con ratón real. Las capturas `combat_selected.png`, `combat_debug_all.png` y `combat_aftermath.png` confirman los puntos 1, 3 y 4.

## PM-M3-01 — Laboratorio de cobertura

Abrir: `Godot --path . res://tests/fixtures/labs/lab_cover.tscn`, o ejecutar el proyecto y pulsar «Abrir laboratorio de cobertura (M3)».

1. Se ven 4 cápsulas azules al descubierto y, detrás de ellas, una línea con dos paredes bajas, una alta en el centro y un pilar a la derecha. Al otro lado de la arena hay una línea igual para los rojos, girada (pilar a la izquierda). Los 3 rojos aparecen lejos, detrás de su línea, y van a ocupar puestos de sus paredes bajas.
2. En cuanto ven a los rojos, los azules corren cada uno a un puesto distinto detrás de las paredes. Ninguno comparte puesto ni se queda en medio.
3. Seleccionar un azul: la ficha dice «a cubierto en CV-NN» y una línea `cobertura: CV-NN total = prot … · tiro … · ruta … · exp … · cong …`. Los valores tienen sentido: tras una pared baja, protección 0,67 y tiro 1,00; tras la alta o el pilar, protección 1,00 y «tiro 0.50 asomado» (desde la etapa 2, D059).
4. F4: cruces en el suelo en cada puesto con una flecha hacia lo que cubren; blancas las libres, azules o rojas las reservadas. Con un soldado seleccionado, una línea amarilla lo une a su puesto. F4 otra vez las oculta.
5. Con el tiroteo quieto, durante 20 s nadie cambia de puesto.
6. Ancla: mandar a un azul (clic derecho) a un punto a más de 12 m de cualquier puesto. Al llegar se queda allí aunque vea rojos: solo busca puestos a 12 m de su último destino. Mandarlo junto a la línea de paredes: al llegar vuelve a ponerse a cubierto. (El flanqueo de los rojos no se puede provocar con el ratón; lo cubren la prueba automática M3-4 y `cover_flanked.png`.)
7. F5 y, enseguida, F6 antes de que aparezcan los rojos: el registro dice «IA de cobertura desactivada», los azules se quedan al descubierto y caen antes. F5 reinicia con la IA encendida otra vez.
8. Dar una orden de mover a un azul que va hacia un puesto: deja de ir al puesto y obedece; con F4 se ve que su cruz vuelve a blanco.

Esperado: todo lo anterior sin errores en la consola. Anotar si algún azul se queda atascado contra una pared o si dos se estorban al entrar en puestos contiguos.

Último resultado: pendiente de prueba con ratón real. Las capturas `cover_start.png`, `cover_settled.png`, `cover_flanked.png` y `cover_firing.png` de `tools/capture_cover.gd` confirman los puntos 1, 2, 3 y 4, y el flanqueo con un rojo movido por script.

## PM-M3-02 — Supresión, asomo y alto el fuego

Mismo laboratorio de cobertura.

1. Esperar a que empiece el tiroteo y seleccionar al azul de la pared alta (CV-09 o CV-10). Sale por el extremo de la pared, dispara y vuelve detrás. La ficha alterna entre «saliendo a asomarse», «asomado (CV-NN)» y «volviendo», y la cruz de su puesto (F4) sigue reservada mientras tanto.
2. Seleccionar a un azul que reciba fuego. La línea de estado muestra «supresión NN % (suprimido)» o «(inmovilizado)». La salud no baja por la supresión, solo por impactos. Cuando el fuego cesa, la supresión baja hasta desaparecer.
3. Mientras está inmovilizado no se asoma y, si estaba asomado, vuelve a su puesto. Sigue disparando, con menos puntería (D057).
4. Seleccionar a todos los azules y pulsar H. La ficha dice «alto el fuego» y dejan de disparar y de asomarse. Clic derecho sobre un rojo: el seleccionado dispara igualmente. H otra vez: «fuego a discreción», y vuelven a disparar solos.
5. Con un azul asomándose, darle una orden de mover: deja el asomo y obedece.

Esperado: todo lo anterior sin errores en la consola. Anotar si la supresión se siente demasiado fuerte o débil, y si el asomo es demasiado largo o frecuente.

6. Cobertura de los rojos (D063): con F3 y F4, los rojos quedan en cruces de su línea, que se vuelven rojas al reservarse; ninguno usa un puesto azul. Cuando un rojo está en la pared alta o el pilar se asoma igual que los azules, y la supresión también les afecta. Los rojos no se pueden seleccionar, así que esto se observa en la arena.

Medida de M3-14 (no es manual): `Godot --headless --fixed-fps 60 --path . --script res://tools/measure_cover_exchange.gd -- --runs 24`.

Último resultado: pendiente de prueba con ratón real. Las capturas `cover_peek.png` («asomado (CV-09)» mientras dispara) y `cover_suppressed.png` («supresión 100 % (inmovilizado)» y atacando) confirman los puntos 1 a 3. La suite automática cubre los puntos 4 y 5.

## PM-M3-03 — Escuadrón: ocupar la línea de cobertura

Laboratorio de cobertura, con F4 (coberturas) encendido.

1. Nada más empezar, seleccionar a los 4 azules y hacer Ctrl + clic derecho en el suelo junto a la pared baja oeste (la de la izquierda en la línea azul). Aparecen marcas verdes en 4 puestos distintos, las cruces se vuelven azules en el acto y el registro dice «OCCUPY_COVER_LINE: 4 aceptada(s)». Cada ficha dice «hacia la cobertura CV-NN», con un CV distinto.
2. Los 4 llegan sin quedarse atascados. El registro dice «terminado: 4 llegaron» y las fichas, «a cubierto en CV-NN». Los de la pared baja miran hacia el norte y ven llegar a los rojos.
3. Repetir con Ctrl + clic derecho en el suelo a unos 6 m a la izquierda del extremo oeste de esa pared, donde solo quedan cerca sus 3 puestos. Uno se rechaza con «no queda puesto libre en esa línea» y no se mueve.
4. Ctrl + clic derecho en mitad de la arena, lejos de las paredes: todos se rechazan con «no hay coberturas cerca de ese punto» y nadie se mueve ni pierde su puesto.
5. Seleccionar a 2 azules y mandarlos a la línea; después, a los otros 2 a la misma línea. Los segundos solo ocupan puestos libres; los primeros no cambian de destino.
6. Con la línea ocupada, dejar que empiece el tiroteo: cada uno sigue por su cuenta (vigila, se asoma o cambia de puesto si lo flanquean). Seleccionar a uno solo durante el camino y pulsar Espacio: solo se para él.

Esperado: todo lo anterior sin errores en la consola. Anotar si el reparto parece razonable (quién va a cada puesto) y si alguno cruza por delante de otro de forma llamativa. Nota: si nadie ha visto aún a los rojos, el reparto solo tiene en cuenta el camino y puede dejar a dos tras la pared alta, desde donde no ven a nadie.

Último resultado: pendiente de prueba con ratón real. Las capturas de `tools/capture_squad.gd` (con un Ctrl + clic derecho inyectado) confirman los puntos 1 y 2. La suite automática (`test_lab_squad`) cubre los puntos 3 a 6.

## PM-M3-04 — Fuego de supresión

Laboratorio de cobertura. Esperar a que los rojos lleguen a sus paredes bajas del norte.

1. Seleccionar a dos azules y hacer Alt + clic derecho sobre un rojo (o en el suelo justo detrás de su pared). Disparan ráfagas hacia ese punto (trazadoras amarillas que mueren en la pared o la rebasan), las fichas dicen «suprimiendo zona (N s)» y el registro, «SUPPRESS: 2 aceptada(s)».
2. A los 8 s dejan de disparar solos y el registro dice «terminado: 2 terminaron».
3. Alt + clic derecho muy al fondo (más de 60 m) o detrás de la pared alta del norte, lejos de ella: se rechaza con «zona fuera de alcance» o «sin línea de tiro hacia la zona» y nadie dispara.
4. Durante la supresión, pulsar Espacio o dar un clic derecho de mover: dejan de disparar y obedecen.
5. Con H (alto el fuego) activado, la orden de supresión se cumple igualmente.
6. Con F3 y un rojo suprimido a la vista, ver que su supresión sube aunque no se le vea el cuerpo (no se puede seleccionar a los rojos; se nota en que dispara con más dispersión).

Esperado: todo lo anterior sin errores en la consola. Anotar si 8 s es una buena duración por defecto y si Alt + clic derecho resulta cómodo.

Último resultado: pendiente de prueba con ratón real. La captura de `tools/capture_fire_support.gd` (con un Alt + clic derecho inyectado) confirma el punto 1. La suite automática (`test_lab_fire_support`) cubre los puntos 2 a 5.

## PM-M3-05 — Avance por saltos

Desde el arranque, botón «Abrir laboratorio de avance por saltos (M3)». Los cuatro azules aparecen a cubierto en la salida (al fondo de la pantalla); los rojos van a su línea, cerca de la cámara.

Los rojos disparan desde su línea (no se les puede poner en alto el fuego desde la interfaz): con ellos disparando, es normal que caigan azules por el camino.

1. Seleccionar a los cuatro azules y hacer Ctrl + Alt + clic derecho en el suelo justo delante de la tercera fila de paredes (la más cercana a los rojos). Aparece una marca verde en el punto y el registro dice «ADVANCE_BY_BOUNDS: 4 aceptada(s)».
2. Sale primero la pareja de la izquierda del avance (la de la derecha de la pantalla) hacia la primera fila; la otra pareja espera a cubierto. Las fichas dicen «avance por saltos (salto N): salta» o «cubre». Quien salta va corriendo (claramente más deprisa que con una orden de mover) y su ficha dice «corriendo hacia la cobertura CV-NN».
3. Cuando la primera pareja llega, sale la otra hacia la misma fila. Así fila a fila. Nunca corren las dos parejas a la vez.
4. En cuanto los azules han visto a los rojos, la pareja que cubre dispara ráfagas hacia donde los recuerda (trazadoras) un momento antes de que salga la otra.
5. Reiniciar (F5), repetir la orden y, durante el avance, pulsar Espacio con un solo azul seleccionado: ese se para y sale del avance; los otros siguen.
6. Ctrl + Alt + clic derecho con un solo azul seleccionado: se rechaza («el avance por saltos necesita al menos dos soldados»).

Esperado: todo lo anterior sin errores en la consola. Anotar si el orden de los saltos se entiende al verlo, si 1,5 s de supresión antes de salir parece suficiente y cuántos azules llegan con los rojos disparando.

Último resultado: pendiente de prueba con ratón real. La captura de `tools/capture_bounds.gd` (con el Ctrl + Alt + clic derecho inyectado y los rojos disparando) confirma los puntos 1 y 2. Antes de la etapa 3 los cuatro azules caían antes de la fila 3. Tras D077 a D079, en la captura dos azules llegan a la fila 3 y uno salta con la ficha «corriendo hacia la cobertura CV-09». La media con varias semillas está en RTS-004 (M3-33). La suite automática (`test_lab_bounds`) cubre los puntos 2 a 6 con los rojos en alto el fuego.

## PM-M3-06 — Campo de pruebas: cobertura en toda la pared y añadir soldados

Desde el arranque, botón «Jugar campo principal integrado». Cuatro azules y cuatro rojos aparecen enfrentados a 38 m; cada bando tiene su línea de paredes detrás y coberturas variadas por delante (cajas, sacos terreros, pilares, una esquina en L, un bloque y paredes sueltas en tierra de nadie). El registro muestra la semilla de la batalla: cada apertura (y F5) es un combate distinto.

1. F4: las cruces blancas recorren todas las caras de paredes y cajas, una por metro; las paredes altas solo tienen asomo en los extremos. Ninguna cruz dentro de una pared.
2. Dejar que peleen: cada soldado va a un sitio distinto, también varios en la misma pared, sin amontonarse en un punto.
3. Seleccionar a los azules y hacer Ctrl + clic derecho justo detrás de una pared larga: se reparten a lo largo de esa pared, separados, y llegan sin atascarse con los ya sentados.
4. Los botones están arriba a la derecha, también con la ventana sin maximizar (D105). Pulsar «+ Azul (1)» y hacer clic en el suelo dos o tres veces: aparece un azul en cada clic, que ve, dispara y se cubre. Clic derecho o Esc para terminar. Lo mismo con «+ Rojo (2)».
5. Con un bando colocando, hacer clic dentro de una pared: el registro dice «No se puede añadir un soldado ahí: el punto no es transitable» y no aparece nadie.
6. Pulsar «Mandas: azul (Tab)» (o Tab): ahora se seleccionan y se mandan los rojos (mover, línea, supresión, avance); los azules ya no se pueden seleccionar.
7. Abrir el campo varias veces: a veces gana un bando y a veces el otro.

Esperado: todo lo anterior sin errores en la consola. Anotar si la separación de 1 m entre puestos parece natural, si se eligen bien los lados de las paredes y si los botones resultan cómodos.

Último resultado: pendiente de prueba con ratón real. Las capturas de `tools/capture_field.gd` (con la herramienta llamada directamente) confirman los puntos 1, 2, 4 y 6. La suite automática (`test_lab_field`) cubre los puntos 1 a 6 con teclas y clics inyectados. El punto 7 lo midió una sonda de 24 combates (RTS-005, D086).

## PM-M3-07 — Posturas: agacharse tras la cobertura

Desde el arranque, botón «Ensayo de posturas y coberturas». Dos azules, uno detrás de una pared de media altura (1,3 m, gris clara) y otro detrás de una baja (1,0 m, marrón); en el centro, libre, una pared alta (2,5 m, gris oscura); y un rojo al descubierto a 30 m.

1. Seleccionar al azul de la pared baja (a la derecha de la pantalla al empezar): se cubre, se agacha (la cápsula baja) y dispara agachado, con solo la cabeza por encima de la pared. La ficha dice «agachado».
2. Con «+ Rojo (2)», añadir otro rojo frente a la pared de media altura, a unos 30 m. El azul de esa pared está agachado y no lo ve. Cada pocos segundos se incorpora («incorporándose», luego «observando»): si ve al rojo, le dispara de pie y al acabar vuelve a agacharse.
3. Con F3 encendido, ver que, mientras el azul de la pared media está agachado, el rojo no tiene línea verde hacia él (solo naranja, recordado).
4. Darle una orden de mover a un azul agachado: se pone de pie al instante y camina; al llegar a una cobertura vuelve a decidir.
5. Pulsar Tab, seleccionar a un rojo y ordenarle fuego de supresión (Alt + clic derecho) sobre la pared media: el azul inmovilizado queda agachado y no se incorpora mientras dura.
6. Llevar a un azul tras la pared alta (orden de cubrirse sobre ella): agachado no ve nada, y cada pocos segundos sale por un lado de la pared a mirar («saliendo a asomarse», «asomado»), mirando hacia el rojo; si lo ve le dispara y vuelve a su puesto. Las veces siguientes sale por el otro lado.
7. En el campo de pruebas, ver un combate entero: los soldados se agachan tras las paredes y se incorporan a disparar; el combate termina.

Esperado: todo lo anterior sin errores en la consola. Anotar si los tiempos (0,4 s para cambiar de postura, observar 2 s cada 3–6 s, o cada 1–2 s si recuerda a un enemigo) parecen naturales.

Último resultado: pendiente de prueba con ratón real. La suite automática (`test_lab_posture`) cubre los puntos 1 a 6 con órdenes y posturas pedidas por código; la captura de `tools/capture_posture.gd`, el punto 3.

## PM-M3-08 — Oído, señales y supresión moderada

Desde el arranque, botón «Ensayo de posturas y coberturas». F3 encendido para ver las líneas de memoria.

1. Llevar a un azul tras la pared alta del centro (orden de cubrirse sobre ella). Pulsar Tab, seleccionar al rojo y ordenarle fuego de supresión (Alt + clic derecho) hacia el otro azul. El azul de la pared alta no ve al rojo, pero en su ficha aparece «zona oída» y, con F3, una línea violeta hacia una cruz cerca del rojo, nunca justo encima. No le dispara.
2. Mientras sigue la supresión, el azul de la pared baja (suprimido y viendo al rojo) levanta un brazo amarillo hacia él durante 1,5 s; su ficha dice «señalando» y el registro muestra «[SIG] … señala enemigo: …» con quién recibe y por qué no reciben los demás («de espaldas», «tapado», «fuera de alcance»). Quien recibe tiene una línea celeste hacia una «zona señalada».
3. Con supresión sostenida sobre el azul de la pared alta (suprimido sin inmovilizar), se asoma menos y durante menos tiempo: asomos de 1,5 s como mucho y esperas distintas de 3 a 6 s. Inmovilizado (más supresión), ni se asoma ni se incorpora; sí puede señalar.
4. Con dos azules tras la pared alta, nunca se asoman los dos a la vez.

Esperado: todo lo anterior sin errores en la consola. Anotar si el brazo se entiende y si las zonas oídas parecen razonables (ni demasiado precisas ni demasiado lejanas).

Último resultado: pendiente de prueba con ratón real. `test_hearing`, `test_signals` y `test_suppression_levels` cubren los puntos 1 a 4 por código; `tools/capture_signals.gd`, el punto 2.

## PM-M3-09 — Avance cauteloso hacia el último contacto

Desde el arranque, botón «Jugar campo principal integrado».

1. Dejar que el combate siga solo, sin órdenes. Cuando queden pocos y nadie dispare, seleccionar a un superviviente: unos 8 s después de dejar de ver al enemigo, la ficha dice «avanzando con cautela» y va al paso de cobertura en cobertura hacia donde lo vio por última vez, con pausas de unos 4 s.
2. Al ver al enemigo, deja de avanzar y pelea. El combate termina.
3. Darle una orden de mover mientras avanza: obedece la orden. Al terminarla, si sigue sin ver a nadie, vuelve a avanzar.

Esperado: todo lo anterior sin errores en la consola. Anotar si el avance parece prudente (ni demasiado pronto ni demasiado lento).

Último resultado: pendiente de prueba con ratón real. `test_contact_search` cubre los puntos 1 a 3 por código.

## PM-M4-01 — Heridos, abatidos y críticos

Desde el arranque, botón «Jugar campo principal integrado». Dejar que el combate siga solo.

1. Seleccionar a un soldado que haya recibido un impacto: la ficha dice «herido» y, al moverlo, va más despacio.
2. Cuando alguien cae, el registro dice «[DMG] X abatido por Y (cuerpo: abatido, sangra 30 s)» o «(cabeza: crítico, 5 s)». Bajo el cuerpo aparece un disco naranja (abatido) o rojo (crítico), y nadie le sigue disparando.
3. A los 30 s (abatido) o 5 s (crítico), el registro dice «[DMG] X muere: se desangró» o «no fue reanimado», y el disco desaparece.
4. Un soldado abatido no se puede seleccionar ni recibe órdenes.

Esperado: todo lo anterior sin errores en la consola. Anotar si los discos se distinguen bien de lejos y si la caída se entiende.

Último resultado: pendiente de prueba con ratón real. `test_health_states` cubre los puntos 1 a 4 por código; `tools/capture_health.gd`, el punto 2.

## PM-M4-02 — RCP a un compañero crítico

Desde el arranque, botón «Jugar campo principal integrado».

1. **Respuesta propia.** Dejar que el combate siga solo hasta que un azul quede crítico (disco rojo). Si un compañero lo ve y está cerca, corre hacia él sin que nadie se lo mande. El registro dice «[MED] X empieza RCP a Y (quedan N s del plazo)». Al seleccionarlo, su ficha dice «corriendo a reanimar a Y» y después «haciendo RCP a Y (N s)».
2. A los 3 s: «[MED] Y estabilizado por X» y el disco pasa a verde. El estabilizado no vuelve a pelear ni muere por plazo.
3. **Orden del jugador.** Con otro crítico, seleccionar a un compañero cercano y hacer clic derecho sobre el cuerpo del crítico. Debe salir «[CMD] … CPR: 1 aceptada(s)» y el soldado corre hacia él.
4. Repetir con un soldado a más de 30 m: la orden se rechaza («no llega a tiempo…»).
5. **Interrupción.** Mientras uno hace RCP, pulsar Espacio con él seleccionado. Antes de los 5 s, el crítico sigue con el disco rojo hasta su plazo y muere («no fue reanimado»). Después de los 5 s, muere en el acto («RCP interrumpida»). Un segundo clic derecho sobre él se rechaza («ya se intentó la RCP en este episodio»).
6. Si nadie puede llegar, el registro lo dice una vez: «[MED] por ahora nadie puede ir a reanimar a Y (…)»; se sigue buscando mientras le quede tiempo.

Esperado: todo lo anterior sin errores en la consola. Anotar si se entiende quién está haciendo RCP a quién y si el clic sobre el cuerpo es cómodo.

Último resultado: pendiente de prueba con ratón real. `test_cpr` cubre los puntos 1 a 6 por código, el clic derecho incluido; `tools/capture_cpr.gd`, los puntos 1 y 2.

## PM-M4-03 — Tratamiento del abatido y respuesta al caído

Desde el arranque, botón «Jugar campo principal integrado».

1. **No lo abandonan.** Dejar que el combate siga solo. Cuando caiga un azul (disco naranja: abatido; rojo: crítico), sus compañeros cercanos dejan de avanzar hacia el enemigo. Uno corre hacia el caído aunque esté bajo fuego (solo no va si está inmovilizado).
2. **Tratamiento.** Con un abatido, el registro dice «[MED] X empieza a tratar a Y (sangra N s, botiquín de Z); destino: …». El destino es «en el sitio: motivo» o la cobertura a la que lo va a arrastrar (PM-M4-04). La ficha del rescatista dice «corriendo a atender a Y» y después «tratando a Y (N s)». La del herido dice «abatido, en tratamiento (…)».
3. A los 4 s (D104): «[MED] Y tratado por X: se levanta herido (botiquín de …)». El herido se levanta (la caída al revés), el disco desaparece y vuelve a moverse y combatir con 30 de salud, más despacio. Tras una RCP con botiquín disponible, el mismo rescatista sigue con el tratamiento («estabilizado por X (RCP); sigue con el tratamiento»). Sin botiquín, el reanimado queda en el suelo con disco verde hasta que otro compañero con botiquín lo trate.
4. **Orden del jugador.** Con otro abatido, seleccionar a un compañero y hacer clic derecho sobre el cuerpo: «[CMD] … TREAT: 1 aceptada(s)». Si el caído está crítico, la orden es RCP.
5. **Botiquín.** Un soldado que ya gastó su carga solo puede tratar a quien lleve la suya. Si ninguno de los dos tiene, la orden se rechaza («sin botiquín (ni él ni el herido)»).
6. **Interrupción.** Pulsar Espacio con el rescatista seleccionado mientras trata: el herido sigue abatido y sangrando y la carga no se gasta. Se puede volver a ordenar.
7. Si caen dos rescatistas sobre el mismo herido, el registro dice «[MED] se abandona el rescate de Y: 2 rescatistas abatidos».

Esperado: todo lo anterior sin errores en la consola. Anotar si se entiende quién atiende a quién y si los soldados se quedan junto al caído de forma razonable o pierden demasiada presión de fuego.

Último resultado: pendiente de prueba con ratón real. `test_treatment` cubre los puntos 1 a 7 por código, salvo el clic derecho (lo cubre `test_cpr` para la RCP, con el mismo código).

## PM-M4-04 — Arrastre desde el chaleco

Desde el arranque, botón «Jugar campo principal integrado».

1. **Agarre.** Cuando un azul caiga al descubierto con un enemigo conocido y una cobertura cerca, el rescatista no corre al cuerpo: va a un punto a 1 m del herido en dirección a la cobertura. La ficha dice «agarrando a Y por el chaleco» durante medio segundo, y aparece una cinta naranja de las manos del rescatista al pecho del herido, visible por encima de los cuerpos. En el suelo, trazos naranjas marcan la ruta que queda y un aro dónde quedará el herido (D105). Si la ruta está más a la vista que tratarlo allí, no lo arrastra: «destino: en el sitio: arrastrarlo lo expone más (N s a la vista) que tratarlo aquí (N s)» (D104). Registro: «[MED] X agarra a Y por el chaleco: a CV-n, N m (≈ N s)».
2. **Arrastre.** El rescatista camina de espaldas, despacio (1 m/s), y el cuerpo tendido del herido se desliza tras él a 1 m, con la cabeza hacia él (ya no se queda atrás donde cayó). Nunca atraviesa paredes ni muretes, y no pasa por huecos estrechos (la pareja necesita más de 1,5 m). La ficha dice «arrastrando a Y a CV-n (N m)».
3. **Suelta.** Junto a la cobertura: «[MED] X suelta a Y (en el destino; protegido N %)», la cinta y la ruta desaparecen y empieza el tratamiento allí. Al terminar, el herido se levanta (D104).
4. **Interrupción.** Con el rescatista arrastrando y seleccionado, pulsar Espacio: lo suelta donde está, el herido sigue abatido con el mismo plazo, y el rescatista deja de ir de espaldas.
5. Si abaten al rescatista mientras arrastra, el herido queda donde estaba («suelta a Y (rescatista abatido)»).
6. **Cobertura (D104).** Al empezar un rescate con un enemigo conocido, un compañero libre que también lo conozca y le vea la zona dispara supresión hacia ella mientras dura el rescate: «[MED] Z cubre a X: suprime la zona de su amenaza (N s)». Al acabar el rescate deja de disparar y vuelve a su IA.
7. **Lado protegido (D105).** Para tratar, el rescatista se arrodilla en el lado del herido que menos ve el enemigo conocido (por ejemplo, detrás del murete).
8. **Sin botiquín (D105).** Un reanimado sin botiquín que queda a la vista: un compañero lo arrastra a cubierto («[MED] X deja a Y a cubierto …; sin botiquín: Y pide evacuación»). Sigue en el suelo con el disco verde.
9. **Variedad (D105).** Los caídos no quedan todos en la misma postura: la mitad cae hacia el otro lado.

Esperado: sin errores. Anotar si el arrastre y el levantamiento se entienden, si la cinta y la ruta se distinguen, y si siguen cayendo demasiados rescatistas.

Último resultado: pendiente de prueba con ratón real. `test_drag` cubre los puntos 1 a 8 por código en el laboratorio de rescate (`tests/fixtures/labs/lab_casualty.tscn`), con las órdenes dadas por la prueba; `test_soldier_visual`, el 9.

## PM-ART-02 — Animaciones de bajas y rescate

Desde el arranque, botón «Ensayo médico (99 cargas de botiquín)» (D108): cuatro azules sin enemigos y la cámara cerca. Panel de arriba a la derecha: «+ Abatido (3)», «+ Crítico (4)» o «+ Herido (5)» y clic izquierdo en el suelo, cerca de los azules. El crítico (anillo rojo) necesita RCP antes de 20 s (D109). Para ver el arrastre a cubierto, añade un rojo (2) lejos: con un enemigo a la vista, el rescatista arrastra siempre al herido a cubierto (D109), nunca lo trata al descubierto.

1. **Caída.** Un soldado abatido se tambalea, se le doblan las rodillas, gira y queda boca arriba, con la cabeza hacia donde miraba. Respira despacio. La mitad cae espejada y con los brazos y las piernas algo distintos.
2. **Agarre y arrastre.** El rescatista se agacha y agarra el chaleco con las dos manos, con el fusil colgado a la espalda. Después camina de espaldas, agachado, tirando del herido. El herido va boca arriba, con la cabeza hacia el rescatista y la cabeza balanceándose.
3. **RCP.** El rescatista se pone de rodillas junto al crítico, con los brazos rectos, y hace compresiones rápidas durante 8 s (D115; antes 3).
4. **Tratamiento.** El rescatista, con una rodilla en tierra y el fusil a la espalda, trabaja con las manos sobre el herido.
5. **Levantarse.** El tratado se incorpora, queda sentado, gira apoyando una rodilla y se pone de pie. No salta ni se desliza.
6. **Herido que camina.** El tratado cojea de la pierna derecha mientras se mueve.
7. **Agacharse.** Agachado, el soldado apoya la rodilla derecha en el suelo.
8. **Manos (D108).** De pie, andando, corriendo y agachado, las dos manos sujetan el fusil.
9. **Rampa (D108).** Un abatido colocado en la rampa del este queda inclinado como ella, no flotando ni metido en la rampa.
10. **Indicador (D109).** Bajo cada abatido, crítico o estabilizado se ve solo el contorno de un círculo (naranja, rojo o verde), no un disco relleno. En la rampa, el anillo se inclina con ella.
11. **Pedir ayuda (D110, D115).** Un abatido con nadie atendiéndolo, al acabar de caer, levanta el brazo izquierdo y lo agita 3 s, con «¡AYUDA!» en amarillo sobre él; repite cada 1–2,5 s, y dos abatidos no lo hacen a la vez. Su ficha dice «pide ayuda» mientras tanto. Un crítico no lo hace, ni un herido al que arrastran o tratan. Para verlo sin que acudan enseguida, colócalo tras la pared, lejos de los azules: el registro dice «A-SOL-n pide ayuda: lo oyen …» y entonces uno va.
12. **Fusil que cae (D111).** Al caer abatido, el fusil se suelta de las manos y cae al suelo por su cuenta: rebota un poco y queda tumbado junto al cuerpo, no clavado de punta ni flotando. El cuerpo tendido apoya la espalda, la cadera y las manos en el suelo; la cabeza descansa a la altura de la mochila.
13. **Fusil en el arrastre (D111).** Al agarrar al herido, su fusil pasa a la espalda del rescatista, junto al suyo. Al soltarlo, el fusil queda en el suelo al lado del herido.
14. **Recoger el fusil (D111, D112, D114).** El tratado se levanta con las manos vacías y camina hasta su fusil, que sigue donde cayó; se pone a su lado, se arrodilla, lo toma con la mano, se lo lleva al hombro y se incorpora con él. El fusil no se mueve solo hacia la mano. Si le das una orden de moverse en ese momento, la cumple al terminar, no antes.
15. **Volver a seleccionarlo (D111).** El tratado, ya de pie, se selecciona con clic y con rectángulo. Abatido, no.
16. **Llevar el arma (D111).** Quieto o andando, culata en el hombro y cañón hacia abajo. Apuntando, culata en el hombro, mejilla en la culata y la mira a la altura del ojo; al disparar, el retroceso empuja contra el hombro. Corriendo, el fusil va cruzado delante del pecho, cañón abajo y a la izquierda, con las dos manos.
17. **Disparo desde el fusil (D112).** Al disparar, la trazadora y un fogonazo breve salen de la boca del fusil, no de la cara. La culata apoya en el hombro y, con cada disparo, el torso se mece hacia atrás junto con el fusil.
18. **Diestro (D113).** Apuntando, disparando, quieto o andando, la culata va en el hombro derecho y la mano derecha en la empuñadura; la izquierda sujeta el guardamanos.
19. **RCP sobre el pecho (D113).** Con un crítico (4) y la orden de RCP, quien reanima se arrodilla a un lado del pecho (no junto a la cadera ni a los pies), de cara a él, y comprime con las dos manos sobre el pecho. Si llega desde los pies, rodea hasta el costado antes de empezar.
20. **Fusil a la espalda (D114).** Al llegar a un abatido para tratarlo o arrastrarlo, el rescatista se arrodilla, sube el fusil por delante, lo pasa por el hombro derecho y lo deja cruzado a la espalda; no salta de golpe. Al terminar lo descuelga por el mismo camino y solo entonces puede andar o disparar.
21. **Recoger hasta el hombro (D114).** El tratado, al recoger su fusil, lo levanta, lo lleva al pecho y al hombro sin dejar de estar arrodillado, y después se pone de pie con él ya en su sitio.
22. **Fusil a la espalda antes de arrastrar (D115).** Con un rojo lejos (el rescatista arrastra), al llegar al punto de agarre se arrodilla y se cuelga el fusil; solo después agarra el chaleco y empieza a tirar. No echa a andar con el fusil a medio colgar.

Esperado: sin errores; ningún cuerpo atraviesa el suelo de forma visible en terreno llano. Anotar las animaciones que se ven raras o poco claras desde la cámara de juego.

Último resultado: pendiente de prueba con ratón real. `test_soldier_visual` y `test_drag` comprueban por código que cada estado reproduce su animación y que la cadera del tendido queda sobre su nodo. Capturas con ventana revisadas (ART-002). Puntos 12–16 (ART-004): por código SEL-01, ART4-01 a ART4-05 y REC-01; capturas `assets/characters/source/d111_*.png` revisadas. Pendiente de prueba con ratón real.

## PM-ART-03 — Posiciones de tiro y fuego en marcha

Desde el arranque, el laboratorio de posturas o el campo de pruebas (D116, D117).

1. **De pie (D117).** Apuntando o disparando de pie, el pie izquierdo va adelantado y el derecho medio paso atrás, con las rodillas algo flexionadas y el cuerpo un poco hacia delante.
2. **De rodillas al descubierto (D117).** Un soldado fuera de cualquier cobertura que dispara sin que le disparen cerca se pone de rodillas para tirar.
3. **Tendido (D117).** Si a ese soldado le disparan cerca (suprimido), se tiende: pasa por la rodilla, apoya las manos y queda boca abajo, con el pecho levantado sobre los codos y el fusil al hombro; sigue disparando tendido. Inmovilizado sin disparar, también se tiende. La ficha dice «tendiéndose» y «tendido».
4. **Levantarse para moverse (D117).** Ordena moverse a un soldado tendido: primero se levanta (algo más de 1 s, sin deslizarse) y después camina.
5. **Orden de atacar agachado (D117).** Ordena atacar a un soldado agachado tras la pared de 1,3 m: se levanta y dispara, no se rechaza la orden.
6. **Fuego en marcha (D116).** Con un rojo a la vista por delante, ordena moverse a un azul hacia él: el azul baja el paso, se gira hacia el rojo y le dispara caminando con el fusil al hombro, sin pararse; el registro dice «[FUEGO] A-SOL-n dispara en marcha a B-SOL-n». Cuando el rojo cae o se oculta, deja de disparar y vuelve a trotar hasta el destino.
7. **Sin fuego en marcha (D116).** Con alto el fuego, con el enemigo detrás o al costado, o en los saltos de un avance por saltos (corriendo), no dispara mientras se mueve.

Esperado: sin errores; el tendido no se hunde en el suelo ni flota; el fusil no salta al tenderse ni al levantarse.

## PM-ART-04 — Pasos sin patinar, guardia alta y subida del fusil

Desde el arranque, el laboratorio de posturas, el campo de pruebas o el laboratorio de heridos (D118, D119).

1. **Pasos (D118).** Acerca la cámara a un soldado que camina, corre, dispara caminando, cojea herido o arrastra a un compañero: el pie que pisa queda quieto en el suelo mientras el cuerpo pasa por encima; no se ve patinar.
2. **Caminar apuntando (D118, actualizado D177).** En andar táctico (Mayús + doble clic derecho) o fuego en marcha lleva el fusil al hombro y la cabeza baja sobre la culata. El traslado normal y WALK llevan guardia baja; el encare limita a 1,6 m/s como máximo.
3. **Ir por el fusil (D118).** En el laboratorio de heridos, trata a un abatido: al levantarse gira dando pasitos en el sitio (no de golpe), camina hacia su fusil cuando ya lo mira y se coloca con pasos cortos antes de recogerlo.
4. **Guardia alta (D119).** Manda a un soldado a una cobertura: quieto allí, de pie o de rodillas, tiene la culata baja en el pecho y el cañón hacia arriba. Al descubierto, quieto, el cañón apunta al suelo delante (guardia baja).
5. **Subir el fusil (D119).** Cuando el de la cobertura se asoma o empieza a disparar, se ve el recorrido: empuja el fusil, se lo lleva al hombro y baja la cabeza a la mira; el primer disparo sale cuando ya lo tiene al hombro. Al dejar de disparar lo mantiene un segundo y lo baja con el mismo recorrido.
6. **Limitaciones corregidas (D120, actualizado D177).** Un soldado agachado al que mandas moverse se pone de pie en el sitio (0,4 s) y luego anda, sin deslizarse; tendido, sube el fusil con su recorrido; si se solicita encare en traslado, sube el fusil mientras reduce el paso. Las caderas giran un poco al andar; al recoger su fusil caído del otro lado, la mano lo gira sin saltos. El clip completo de subida sigue provisional: piernas/torso separados corresponden a F2.

Esperado: sin errores; las manos no se separan del fusil en las subidas; los pies no atraviesan el suelo.

## PM-RTS-18 — Escuadrones, rescate prudente o manual y minimapa

Desde el arranque, el campo de pruebas (6 contra 6) o el laboratorio de heridos (6 azules) (D121, D122).

1. **Escuadrones.** Abajo al centro está el panel «Escuadrones» con «Escuadrón 1 · 6/6». Doble clic en un azul selecciona a los 6 (el HUD dice «Escuadrón 1»); un clic en uno solo lo selecciona a él y clic derecho lo mueve solo a él. Clic en el nombre del panel también selecciona el escuadrón.
2. **Nuevos escuadrones.** Con «+ Azul (1)» añade 7 azules: aparecen «Escuadrón 2 · 6/6» y «Escuadrón 3 · 1/1».
3. **Unir.** «Unir a…» del Escuadrón 3 → Escuadrón 1: sin bajas se rechaza con el motivo en el registro; tras alguna baja en el 1, se une y el 3 desaparece del panel.
4. **Rescate prudente (por defecto).** En combate, cuando cae un azul, no va un compañero suprimido; si el herido está a la vista del enemigo, solo va si otro puede cubrirlo con fuego. Si nadie puede, el registro dice por qué («suprimido», «expuesto sin fuego de cobertura»).
5. **Rescate manual.** Pulsa «Rescate: automático» para pasarlo a «Rescate: manual». Con «+ Abatido (3)» o en combate, cuando cae uno nadie va solo; el registro dice «rescate manual: espera tu orden». Selecciona a un compañero y clic derecho sobre el caído: va a tratarlo.
6. **Minimapa.** Abajo a la derecha: coberturas, azules, el recuadro de la cámara, y el herido como punto naranja que late. Los enemigos solo salen cuando alguno de los tuyos los ve (rojo) o recuerda (círculo tenue). Clic en el punto naranja: la cámara se centra en él; mantener y arrastrar la mueve.

Esperado: sin errores; el clic en el panel o el minimapa no cambia la selección ni da órdenes en el mundo.

## PM-RTS-20 — Cubrirse del frente, vista previa con Ctrl y orden de rescate

Campo de pruebas, escuadrón azul seleccionado con doble clic (D123).

1. **Vista previa (línea).** Mantén Ctrl y pasa el cursor por las coberturas: aparecen círculos verdes donde se pondría cada soldado, sin hacer clic. Con rojos a la vista, los círculos quedan del lado de la cobertura que da la espalda a los rojos. Si no hay puestos, un círculo rojo bajo el cursor. Suelta Ctrl: desaparecen. Ctrl + clic derecho: van a esos círculos.
2. **Vista previa (avance).** Mantén Ctrl + Alt y apunta hacia el lado rojo: los círculos son el primer salto.
3. **Avance escalonado.** Ctrl + Alt + clic derecho hacia el norte de tierra de nadie: en cada salto los que saltan se ponen detrás de coberturas con la cobertura entre ellos y el destino, nunca del lado que mira al destino.
4. **Rescate manual.** Con «Rescate: manual» y el escuadrón entero seleccionado, clic derecho sobre el caído (también sobre la cabeza o los pies, con zoom): va el más cercano que pueda, la marca es verde y el registro dice «va A-SOL-0X» para los demás. También con un estabilizado.

Esperado: sin errores; la vista previa no mueve a nadie.

## PM-RTS-21 — Reagrupar antes del avance y cubrirse con un clic derecho

Campo de pruebas, escuadrón azul seleccionado con doble clic (D124).

1. **Vista previa sin teclas.** Sin pulsar nada, pasa el cursor junto a una cobertura: aparecen los círculos verdes de dónde se pondría cada uno (del lado protegido de los rojos). Lejos de las coberturas no aparece nada.
2. **Cubrirse.** Clic derecho junto a esa cobertura: van a esos círculos. Clic derecho en campo abierto: se mueven en formación, como antes.
3. **Avance desde campo abierto.** Con el escuadrón al descubierto, Ctrl + Alt + clic derecho hacia los rojos: primero corren todos juntos a la cobertura más cercana que los cubre hacia allí (la ficha dice «corre a la primera cobertura»), y desde ella empiezan los saltos. Con Ctrl + Alt, antes del clic, los círculos muestran ese primer paso.
4. **Agachados detrás de una pared media**, aunque no estén pegados, no reciben impactos; detrás de sacos bajos, agachados asoman la cabeza.

Esperado: sin errores.

## PM-RTS-22 — Cobertura continua: cubrirse en cualquier tramo

Campo de pruebas, escuadrón azul seleccionado con doble clic (D125).

1. **Donde apuntas.** Pasa el cursor despacio a lo largo de una pared larga (la de 10 m del este): los círculos verdes se desplazan con el cursor y se agrupan alrededor de él, en vez de saltar entre puestos fijos.
2. **Cubrirse.** Clic derecho en un extremo de la pared y después en el otro: el escuadrón se agrupa cada vez cerca del clic, a unos 0,8 m uno de otro.
3. **Sin amontonarse.** Manda a dos escuadrones al mismo tramo: ninguno se pone encima de otro (como mínimo 0,75 m entre dos soldados cubiertos).
4. **F4.** Muestra cada cara de cobertura como una línea y los sitios que se están usando como cruces.

Esperado: sin errores; los soldados llegan a sus sitios (no se quedan bloqueados detrás de un compañero).

## PM-RTS-23 — Avance directo o táctico, lado de cobertura a elección y reacción al enemigo

Campo de pruebas, escuadrón azul seleccionado con doble clic (D126).

1. **Directo.** Con el botón del panel en «Avance: directo», clic derecho en campo abierto: van en formación al punto, como siempre.
2. **Táctico.** Pulsa el botón: pasa a «Avance: táctico». Al pasar el cursor por campo abierto, los círculos verdes muestran el primer paso. Clic derecho hacia los rojos: corren a la primera cobertura y avanzan por saltos (la ficha dice «salta» / «cubre»). Si no quedan coberturas y no conocen al enemigo, el último tramo va directo al punto.
3. **El jugador elige el lado.** Clic derecho junto a una pared, del lado que da a los rojos: se ponen de ese lado, aunque queden expuestos. Del otro lado, del otro.
4. **Reacción.** En táctico, avanza en paralelo a los rojos (por ejemplo, de oeste a este por tu lado). Cuando los oigan o los vean de flanco, todos corren a cubrirse de ese lado (la ficha dice «se pone a cubierto del enemigo») y siguen avanzando con coberturas que los tapan de él. Si no hay ninguna, se quedan a cubierto en vez de exponerse.

Esperado: sin errores; Ctrl + Alt + clic derecho ya no hace nada especial.

## PM-RTS-24 — El avance táctico se ejecuta y es prudente

Campo de pruebas, escuadrón azul seleccionado con doble clic y botón en «Avance: táctico» (D127). Sustituye el paso 3 de PM-RTS-23 en modo táctico: allí, el clic junto a una pared avanza por saltos.

1. **Junto a una cobertura.** Clic derecho junto a una pared hacia los rojos. Avanzan por saltos (la ficha dice «salta» / «cubre»), no corren directos. El último salto los deja en el lado de la pared donde hiciste clic.
2. **En directo.** Cambia el botón a «Avance: directo» y repite: corren directos a la pared, como antes.
3. **Bajo fuego.** En táctico, con los rojos disparando: cuando están suprimidos o acaba de caer uno, la ficha dice «a cubierto, esperan a que amaine el fuego para saltar» y los que cubren siguen disparando. Cuando amaina, siguen saltando.
4. **Enemigo de flanco.** Avanza en paralelo a los rojos. Los que ya están a cubierto de ellos se quedan disparando; los demás corren a cubrirse. Quien no encuentra dónde, se tiende.
5. **Vista previa.** Con el cursor en el suelo, los círculos verdes muestran el primer paso, para los 6, aunque no quepan en una misma cobertura.

Esperado: sin errores; comparando con «directo», menos bajas propias, aunque el avance tarda más.

## PM-RTS-25 — Explosión con metralla y onda

Campo de pruebas (RTS-025, D128).

1. **Al descubierto.** Pon el cursor a 3–4 m de un grupo de soldados y pulsa F6. Hay un destello y humo. Los cercanos suelen quedar heridos o abatidos; el registro dice quién recibió metralla («×N fragmentos») y quién la onda.
2. **Distancia.** Repite a 10–12 m: casi nunca hiere a nadie, pero se suprimen (la ficha dice «suprimido»).
3. **Tras una pared.** Pon a un soldado agachado pegado a una pared media y pulsa F6 al otro lado: no le pasa nada.
4. **Muy cerca.** F6 a 1 m de un soldado: muere por la onda.
5. **Rescate.** Los heridos por la explosión se atienden como los de bala (RCP, tratamiento, arrastre).

Esperado: sin errores. El suelo no queda marcado; el cráter llega con M5-T.

## PM-RTS-32 — Saltos por binomios

Campo de pruebas (RTS-032, D129). Selecciona el escuadrón azul de 6 y pon «Avance: táctico».

1. **Parejas.** Clic derecho lejos, hacia el norte. Tras correr a la primera cobertura, salen de dos en dos: la ficha dice «salta · binomio N» o «cubre». Los dos de una pareja acaban juntos.
2. **El líder.** La primera pareja que sale no es la del líder (el primer soldado del escuadrón).
3. **Sucesivos.** Con «Saltos: sucesivos», la pareja que salió primero siempre va delante; las demás suben hasta ella sin pasarla.
4. **Alternos.** Pulsa «Saltos: alternos» y repite: la pareja más retrasada salta por delante de las otras.
5. **Sin cobertura no se sale.** Con un enemigo disparando a los que cubren, la pareja que toca espera («esperan a que amaine el fuego»).
6. **Por detrás.** Fíjate en que quien salta no pase entre un compañero que cubre y el enemigo.

Esperado: sin errores; el avance llega o se queda a cubierto como antes.

## PM-RTS-33 — Avanzar sin trabarse y barriendo con el arma

Campo de pruebas (RTS-033, D130, D131). Selecciona el escuadrón azul de 6.

1. **Sin atascos.** Pon «Avance: táctico» y da clic derecho lejos, hacia el norte, primero con «Saltos: sucesivos» y luego con «alternos». Nadie se queda empujando contra un compañero: quien deja un puesto en una pared sale hacia atrás y rodea al de al lado.
2. **Barrida al caminar.** Pon «Avance: directo» y da clic derecho lejos. Cada soldado lleva el fusil de un lado a otro de su marcha, cada uno a su ritmo; en los últimos metros mira al frente.
3. **Lo que ve.** Pulsa F3: el cono de visión de cada uno barre con el fusil.
4. **Corriendo.** En el avance táctico, los que saltan barren menos (unos 25° a cada lado).
5. **Al asomarse o disparar.** Con un enemigo a la vista, quien dispara caminando o se asoma mira al enemigo, sin barrer.

Esperado: sin errores; nadie «bloqueado» en el registro durante los avances.

## PM-RTS-34 — Sin apuntarse por la espalda y correr con doble clic

Campo de pruebas (RTS-034, D132, D133). Selecciona el escuadrón azul de 6 con «Avance: directo».

1. **Guardia alta detrás de un compañero.** Haz que caminen en fila: clic derecho lejos, a lo largo de la línea que forman. Quien lleva a un compañero a menos de 4 m delante sube el cañón (guardia alta) y mira por el costado del de delante, nunca a su espalda. Con F3, su cono de visión no pasa por el compañero.
2. **De vuelta al hombro.** Cuando nadie va delante, baja el fusil al hombro y vuelve a barrer.
3. **Correr.** Doble clic derecho en el suelo: el escuadrón corre (más rápido), con el fusil bajo, el cuerpo inclinado y los hombros, brazos, fusil y cabeza moviéndose con la carrera, sin barrer a los lados.
4. **Junto a una cobertura.** Doble clic derecho junto a una cobertura: la ocupan corriendo.
5. **Escuadrón táctico.** Con «Avance: táctico», un clic derecho avanza por saltos; el doble clic los hace correr directos.

Esperado: sin errores; la carrera no se ve deslizar los pies.

## PM-RTS-35 — Asomarse inclinado por el canto

Laboratorio de posturas o campo de pruebas (RTS-035, D134, D135, D136). Pon un azul tras una pared alta, cerca de un extremo, con un rojo delante a 30 m.

1. **Al canto.** El azul va unos pasos hasta quedar detrás del extremo de la pared, con los pies tapados. Sube el cañón casi vertical (no se mete en la pared) y gira hacia el rojo.
2. **Inclinación a la derecha.** Si el canto le queda a la derecha, se inclina hacia él: asoman la cabeza, el hombro y el fusil. Apunta y dispara inclinado. Las piernas y casi todo el tronco siguen detrás de la pared.
3. **A la izquierda, cambio de hombro.** Si el canto le queda a la izquierda, primero pasa el fusil al hombro izquierdo: lo sube al centro del pecho, cambia las manos y lo lleva al lado izquierdo. Después se inclina a la izquierda y dispara así. Al volver, endereza y lo devuelve al hombro derecho.
4. **De rodillas.** Con el azul suprimido (dispara el rojo cerca), se asoma de rodillas, con la misma inclinación y el mismo cambio de hombro, y dispara de rodillas.
5. **Orden en mitad del asomo.** Dale una orden de moverse mientras está inclinado: primero endereza y después anda; nunca camina inclinado.
6. **Disciplina de cañón quieto.** Para dos soldados en fila, uno a 2 m delante del otro: el de atrás sube el cañón a la guardia alta y mira por el costado; no dispara si el compañero está en su línea de tiro.
7. **Doble clic.** Haz doble clic derecho en el suelo: empieza a correr en cuanto pulsas el segundo clic, sin esperar a soltar.

Esperado: sin errores. Ni el cañón ni el cuerpo atraviesan la pared, las manos siguen el fusil al cambiar de hombro y la inclinación no deja ver a través de la pared.

## PM-RTS-36 — Marcha por sectores, rescate a cubierto y toque de hombro

Campo de pruebas (RTS-036, D137, D138, D139).

1. **Barrida más corta.** Manda caminar a un soldado solo: el arma barre poco a cada lado del frente (unos 30°), no medio costado como antes.
2. **Sectores en marcha.** Selecciona un escuadrón y mándalo caminar (clic derecho simple) a un punto lejano.
   - Los de delante apuntan casi recto al frente.
   - Los del lado izquierdo barren hacia la izquierda y los del derecho hacia la derecha, sin abrirse demasiado.
   - Si van en fila, el primero mira al frente y los de atrás se alternan a un lado y al otro.
3. **Reagruparse.** Separa a uno del escuadrón unos 10 m hacia atrás y vuelve a mandar caminar a todos: el rezagado corre hasta alcanzarlos y después vuelve al paso.
4. **Rescate siempre a cubierto.** Pon un abatido azul en campo abierto, lejos de las paredes, con y sin rojos a la vista.
   - El compañero lo arrastra detrás de una cobertura y lo atiende allí. No lo atiende al descubierto.
   - Si cae justo detrás de una pared que lo tapa, lo atiende en el sitio.
5. **Toque de hombro.** Pon dos o más soldados de un escuadrón de cuatro pegados tras la misma cara de una pared y ordena un avance por saltos más allá del extremo de la pared.
   - El de detrás se pega al de delante y le toca el hombro con la mano izquierda (la derecha sigue en el fusil).
   - Sale primero el que está en el borde por donde pasan; el siguiente toca al que le queda delante y sale cuando el primero se ha alejado unos pasos, y así.
   - Prueba también de rodillas (suprimidos): el toque es de rodillas.

Esperado: sin errores. Nadie se queda tocando un hombro al cancelar el avance, el arrastre no atraviesa paredes y la marcha no se desordena al reagruparse.

## PM-RTS-37 — Doble columna y salida en fila de la pared

Campo de pruebas (RTS-037, D140, D141).

1. **Doble columna.** Selecciona un escuadrón amontonado y mándalo caminar (clic derecho simple, avance directo) a un punto a más de 20 m.
   - Al salir se abren en dos columnas separadas unos 4 m, con unos 4 m entre uno y el de delante.
   - Los de detrás aflojan el paso hasta abrir la distancia.
   - Al llegar quedan en dos columnas.
2. **Sectores.** Durante la marcha:
   - los dos primeros apuntan casi recto al frente;
   - los demás observan y barren el flanco de su columna (los de la izquierda a la izquierda y los de la derecha a la derecha). D177: en traslado llevan arma baja; en paso táctico/fuego, encarada. No pasan a guardia alta solo por llevar a alguien fuera de su sector.
3. **Obstáculos.** Al pasar junto a un obstáculo las columnas pueden acercarse; después vuelven a separarse.
4. **Salida en fila de la pared.** Pon el escuadrón en avance táctico y llévalo a una pared hasta que quede en fila detrás de ella. Después ordena avanzar a un punto más allá de la pared.
   - Los dos del borde por el que salen se preparan: el de detrás toca el hombro del primero con la mano izquierda y el primero sale; después sale el segundo.
   - Para el siguiente binomio, el primero sube al borde, el de detrás se pega y le toca el hombro, y salen igual.
   - Salen por el mismo borde mientras quedan compañeros en la pared (salvo que por ese lado no haya puestos para todos).

Esperado: sin errores, nadie va pegado a otro en campo abierto y la salida de la pared es ordenada, uno tras otro desde el mismo borde.

## PM-RTS-38 — Turnos de salida: sin choques al entrar y salir de cobertura

Campo de pruebas (RTS-038, D142–D145).

1. **Salir de una pared.** Pon el escuadrón a cubierto en fila detrás de una pared y ordénale moverse (clic derecho) a otro sitio.
   - Durante algo más de medio segundo nadie sale: se levantan y se quedan quietos, sin caminar en el sitio.
   - Después salen de uno en uno, con unos tres pasos de diferencia; primero los que tienen el camino libre, y nadie pasa por encima de otro.
2. **De una pared a otra.** Con el escuadrón en una pared, ordena ocupar la línea de otra pared cercana (la orden de ocupar línea).
   - Salen ordenados como en el paso 1.
   - Al llegar nadie se queda empujando contra otro: si el destino de uno está en el camino de otro, el primero espera a que el otro pase.
3. **Entrar a una línea.** Con el escuadrón al descubierto, ordena ocupar la línea de una pared.
   - Sin pausa de acuerdo (no salen de cobertura), pero si uno tendría que pasar por el sitio de otro, sale después.
   - No se chocan al llegar a la pared.
4. **Avance táctico desde el campo.** Ordena un avance táctico lejano con el escuadrón al descubierto.
   - Corren a la primera cobertura y, en cada salto, salen en orden.
   - Si un binomio no puede formar fila porque un compañero está en medio, el segundo sale después desde su puesto, sin empujar.
5. **Bajo fuego.** Cuando un soldado se tira a cubierto por su cuenta (orden autónoma), no espera turno.

Esperado: sin errores, nadie empuja ni tiembla contra un compañero («autitos chocadores») y la salida de cobertura se ve pausada y ordenada. Si la pausa o el escalonado parecen demasiado largos o cortos, avisar (valores de partida: 0,6 s y 0,35 s).

## PM-ART-10 — Soldados nuevos: VDV (rojo) y Azov (azul)

Campo de pruebas y laboratorio de posturas (ART-010, D146, D147).

1. **Tamaño.** Pon soldados de los dos bandos junto a una pared y a los sacos. Tienen la misma altura que antes: no son gigantes ni enanos frente a la cobertura y entre ellos.
2. **Aspecto.** Acerca la cámara. El rojo lleva uniforme ruso y cintas blancas; el azul, uniforme ucraniano (sin brazaletes de color desde ART-011). Sin piezas transparentes, estiradas ni sueltas, y sin texturas rosas o grises lisas.
3. **Manos en el fusil.** De pie apuntando, en guardia baja, caminando, de rodillas y tendido, las dos manos están sobre el fusil.
4. **Movimiento.** Al caminar y al correr, los pies no patinan sobre el suelo.
5. **Bajas y rescate.** Deja caer a uno (abatido): se tumba sobre la espalda y, al pedir ayuda, se incorpora sobre el codo y levanta el brazo. Haz que otro lo arrastre, le haga RCP y lo trate. Fíjate en que el fusil cuelga de la espalda sin atravesarla.
6. **Asomarse.** En un canto, de pie y de rodillas, por los dos lados: la cabeza y el fusil salen por el canto.

Esperado: sin errores y los dos bandos fáciles de distinguir desde la cámara de juego. Avisar si algo se ve deformado (sobre todo los brazos del azul, cuyo esqueleto de origen es defectuoso).

## PM-ART-11 — Fusiles de cada bando, agarre y recarga

Laboratorio de posturas y campo de pruebas (ART-011, D148).

1. **Fusiles.** Acerca la cámara. El rojo lleva el AK-74 negro con guardamanos de rieles; el azul, el AK-24 color arena con cargador de plástico. Ninguno lleva brazaletes de color.
2. **Agarre.** De pie apuntando, en guardia baja, en guardia alta, caminando, de rodillas y tendido:
   - la mano derecha rodea la empuñadura;
   - la izquierda va adelante: en el rojo rodea la empuñadura vertical del riel y en el azul va hacia el frente del guardamanos (D149). Se mantiene así aunque el fusil apunte arriba o abajo;
   - el torso va algo perfilado, con el hombro izquierdo adelante;
   - los codos van abajo;
   - al apuntar, la culata está en el hombro y la cabeza baja sobre la culata, con el ojo a la altura de la mira.
3. **Recarga.** Haz disparar a un soldado quieto hasta vaciar el cargador (de pie, de rodillas y tendido). En unos 2,5 s:
   - baja e inclina el fusil;
   - la mano izquierda saca el cargador, lo lleva al chaleco y vuelve con «otro»;
   - lo engancha delante, lo traba hacia atrás y vuelve a disparar.
4. **Física.** Deja caer a un soldado (también a mitad de una recarga): el fusil cae con física y con el cargador puesto.

Esperado: sin errores. Avisar si alguna mano atraviesa el fusil, si los dedos se ven raros (sobre todo los del azul, cuyo rig es defectuoso) o si la recarga parece demasiado rápida o lenta.
## JUG-007 — Lanzarse al suelo (26/10/2026)

1. Abrir el campo, seleccionar un soldado y dar doble clic derecho a un destino despejado a más de 10 m.
2. Ya corriendo, pulsar **Z**. El registro muestra DIVE aceptado y el HUD «tirándose al suelo». Conserva un breve desplazamiento y queda tendido en unos 0,6 s.
3. Dar ataque durante el descenso: espera a terminar antes de disparar. Durante un segundo la ficha muestra «recuperando puntería»; la dispersión adicional vuelve progresivamente a la normal.
4. Repetir Z estando quieto o andando: rechazo con motivo, sin cancelar la marcha existente. Z es la acción de lanzarse desde carrera, no un selector general de postura.
5. Repetir cerca de pared/compañero: no los atraviesa. Ordenar MOVE durante el descenso: primero se incorpora desde la pose alcanzada. Espacio no reinicia el descenso ni deja al cuerpo suspendido; nueva marcha libera el compromiso de permanecer tendido.

Evidencia del agente: regresión por viewport (tecla Z real para Godot), física de laboratorio y captura de ambos modelos `logs/jug007/capture/dive.png`. No equivale a aceptación del usuario de la sensación. Clip existente acelerado; no hay salto balístico vertical ni ragdoll en esta acción.

---

## JUG-008 — Guardia y encare reales (26/10/2026)

1. En el campo, seleccionar un soldado; H evita que el fuego autónomo prepare el arma por su cuenta. El ataque explícito sigue permitido.
2. Mayús + clic derecho a un destino despejado: anda con «arma baja» en la ficha.
3. Clic derecho sobre un enemigo con línea/alcance: aparece «encarando arma», y el primer disparo espera unos 0,42 s. Repetir el ataque mientras sube no reinicia ni elimina ese coste.
4. En cobertura, sin disparar, se ve y registra guardia alta. Al apuntar pasa por la transición y queda encarada. Al esprintar deja de conservar encare de la acción anterior.
5. Durante atención/recuperación, colgada/no disponible siguen el estado real del soldado. Tenderse no conserva encare gratuito: después del cambio debe preparar de nuevo el arma.

Verificada por regresión y captura de baja/alta → encarada (`logs/jug008/capture/ready.png`); sensación/balance del usuario pendientes. No hay todavía selector manual ni guardia recogida para pasillos.

## JUG-009 — Balanceo y asentamiento (26/10/2026)

1. En el campo, seleccionar un soldado, H para evitar iniciativa de fuego. Ordenar WALK (Mayús + clic derecho), andar táctico (Mayús + doble clic derecho) o carrera normal por un lugar libre.
2. Ordenar STOP con el control habitual. En la ficha aparece brevemente «asentando puntería» cuando el cuerpo ya se detuvo. Desde carrera dura más que desde andar; repetir STOP no lo borra. Pausar congela el coste.
3. Atacar un enemigo visible después de correr: conserva el coste de preparar el arma y puede disparar con balanceo residual; esperar quieto mejora precisión. Tenderse y supresión siguen aplicando sus propios factores.

Los conos medidos se registran en la prueba `test_weapon_stability`: andar táctico < WALK < RUN, aun sin blanco asignado. No se añadieron oscilaciones visuales del cañón: la dispersión de las balas es la mecánica real; animación procedural, fatiga y retroceso quedan para incrementos siguientes.

## JUG-010 — Marcha limitada por guardia (26/10/2026)

1. Seleccionar soldado, H para evitar encare por fuego autónomo. Clic derecho a terreno libre: traslado RUN con arma baja y 3,5 m/s. WALK (Mayús + clic) sigue a 1,4 m/s; TACTICAL (Mayús + doble clic) encara y va a 1,2 m/s, salvo disciplina ante compañeros.
2. Con fuego a discreción y enemigo visible delante, dar traslado: prepara el arma y reduce a un máximo de 1,6 m/s antes de disparar. Conserva el destino. Al dejar de disparar, paga retención de un segundo y bajada antes de acelerar al trote.
3. Desde encare, doble clic derecho a destino despejado: cambia a «arma baja» durante unos 0,42 s sin acelerar todavía por encima del tope previo. Después acelera con inercia hasta esprintar. Pausa congela transición y movimiento.
4. En traslado, al encontrarse con un compañero próximo delante, guardia alta limita a 1,6 m/s. Cuando el compañero despeja, baja y recupera el paso sin tener que dar otra orden. Colisión y espacio personal siguen prevaleciendo.

Captura reproducible `logs/jug010/capture/carry_pace.png`: encarar desde 3,5 m/s y esprintar desde encare. Etiquetas son datos de simulación. Sin nuevos clips, mandos de guardia ni posición recogida; el pulido de apoyo de pies durante subida del arma queda para F2.

## JUG-306 — Casas rurales nuevas (27/12/2026)

1. Abrir el creador, poner varias casas de cada tipo y cambiar la semilla: cambian paredes, tejado, ventanas y molduras.
2. Bajar de planta en una de dos pisos: se ocultan sus ventanas, el tejado y los canalones.
3. Probar el mapa y tirar artillería (F1) a una casa: las molduras y los canalones caen con la pared que los sostiene.

## JUG-308 — Entradas de las bodegas (27/12/2026)

1. En el creador, poner varias «Bodega (pogreb)» y cambiar la semilla: salen cuellos angostos y frentes con montículo, con distintos materiales.
2. Ponerlas en una ladera con distintos giros: la puerta queda a ras del suelo.
3. Probar el mapa y mandar un soldado adentro: abre la puerta, baja y despeja. Mandar otro arriba del montículo: sube.

## JUG-309 — Bodegas jugables y destructibles (27/12/2026)

1. Con un escuadrón elegido, clic derecho en la puerta, el techo de la entrada o el montículo: bajan y despejan. Con Ctrl + clic derecho en el montículo, se quedan arriba.
2. Tirar artillería (F1) a la entrada: se rompen paredes, techo y puerta.
3. Tirar varias veces al montículo: queda un cráter que no se hace más hondo. Al octavo impacto directo de 152 mm cae el techo.
4. Mandar soldados al pozo: bajan y suben por la rampa del fondo.
5. Volver a tirar dentro del pozo: se rompen las paredes y se ve la tierra de atrás.

## JUG-315 — Hongo de fuego, destello nocturno y fósforo (28/12/2026)

1. Pide artillería y morteros de día: destello, hongo de fuego que el humo negro se va comiendo y columna negra.
2. Lo mismo desde un vehículo con V y N hasta NOCHE: bola blanca, el resto de la pantalla casi negro, y se recupera en unos segundos.
3. En NOCHE, tira las granadas de humo del Bradley: los pedazos de fósforo brillan y titilan, y la cortina se ilumina desde abajo.
4. De día, el fósforo se ve como siempre.

## JUG-314 — Cámara nocturna del artillero (28/12/2026)

1. Elige un vehículo, entra con V y pulsa N hasta NOCHE: la imagen es verde oscura y se distinguen casas, vehículos y soldados.
2. Tira HE al suelo y a un vehículo: fogonazo blanco que encandila, reflejo debajo y chispas con disco que titilan.
3. Pide artillería delante: la imagen se vela, después queda más oscura y se recupera en unos segundos.
4. Mira un vehículo ardiendo: llama blanca con un halo que tiembla.
5. Pulsa N para pasar a día y a térmica, y sal con V: el mapa se ve como siempre.

## JUG-313 — Artillería como flash y chispas de los HE (28/12/2026)

1. Pide artillería (F1) sobre campo abierto: tiene que verse un fogonazo blanco muy corto y después solo tierra y humo.
2. Con un Bradley (munición HEI), un BTR o un BMP, tira al pasto, a un camino de hormigón, al barro, a una pared y a otro vehículo. Cada impacto suelta chispas blancas, con otra forma según el lugar.
3. Tira una ráfaga al mismo punto: dos impactos seguidos no tienen la misma forma y la cantidad de chispas se mantiene.
4. Mira la ráfaga desde la vista del artillero (V) y desde arriba: no debe haber tirones.

## JUG-312 — Escombros con peso y apoyo (28/12/2026)

1. Pon una «Bodega (pogreb)» y derrúmbala con artillería de 152 mm (F1). Sigue tirando alrededor del pozo: los escombros del borde caen adentro, sin quedar en fila en el aire.
2. Antes de derrumbarla, rompe la entrada y mira la escalera desde adentro: por debajo está hueca y ahí también caen cascotes.
3. Tira varias veces sobre el tejado de una casa: los cabios que pierden la cumbrera caen y el faldón se hunde.
4. Tira cerca de escombros ya posados: se levantan y los más cercanos se parten.
5. Deja un vehículo pegado a la casa mientras se derrumba: los escombros no lo vuelcan.

## JUG-311 — Casas sin pedazos en el aire y escalera de la bodega (27/12/2026)

1. Tira artillería (F1) sobre una casa, varias veces. Cuando se asienta, no debe quedar ningún trozo de viga, techo, marco ni puerta en el aire.
2. Haz un agujero en una pared baja: la pared de encima se sostiene si el agujero es angosto.
3. Tira dos o tres veces sobre la entrada de una bodega y otra más dentro del hueco: los peldaños y el pasamanos se rompen y queda tierra debajo.
4. Manda un soldado abajo: tiene que poder bajar por la parte rota, si no la tapan los escombros.

## JUG-310 — Nada flota en las bodegas rotas (27/12/2026)

1. Tirar artillería (F1) a la entrada de una bodega: los cascotes bajan por el hueco y quedan en los peldaños.
2. Mandar un soldado abajo para ver la bóveda: no se ven cascotes en el aire sobre la escalera.
3. Tirar al montículo hasta que caiga el techo: la pared del cuello de ese lado cae al pozo y no queda tierra ni losa en el aire.
4. Tirar al pozo: los cascotes que estaban sobre las losas vuelven a caer.

## JUG-316 — La hora del día (28/12/2026)

1. En un mapa, aprieta O. Mueve la barra y prueba los botones: cambian el sol, las sombras, el cielo y el reloj de arriba.
2. Cierra el panel y mantén «.» o «,»; con Mayús va más despacio. Repite en pausa y desde la mira del artillero (V).
3. Botón «Noche»: se distinguen soldados, casas y caminos; las marcas de selección no encandilan. Prueba «Luz de la luna» en cero.
4. De noche, F7 y F1: la explosión alumbra el suelo. Mira también la cámara de día, la térmica y la nocturna (N).
5. «El tiempo pasa»: 10 minutos por segundo. El sol recorre el cielo sin tirones ni saltos de sombra.
6. Mayús + F12: la hora elegida se conserva.
7. Laboratorio de vehículos: lo mismo; el suelo no tiene manchas negras a ninguna hora.

## JUG-317 — Luz de las explosiones de noche (28/12/2026)

1. En un mapa, O → «Noche». Aprieta F7 y F1 y tira cerca de una casa y de un vehículo: los dos se ponen naranjas y no se ve el borde del círculo de luz en el pasto.
2. Mira el humo pegado al fuego: naranja, después rojo oscuro, después negro. En ningún momento blanco.
3. Tira una granada de humo y un 155 al lado: el humo blanco se pone rojizo, no blanco.
4. Repite al atardecer y de día: de día la explosión se ve casi como antes.
5. Con la cámara nocturna del artillero (V y N), el destello encandila como antes.

## JUG-318 — Explosiones sin tirones (28/12/2026)

1. En un mapa, F7 y F1: tira 6 a 8 disparos de 155 seguidos sobre un grupo de soldados. La imagen no se congela, tampoco con el primero.
2. Repite al lado de un Bradley y de un camino de asfalto: las chapas y el asfalto se rompen como antes.
3. Mira a los heridos: los compañeros los arrastran a cubierto igual que antes. Los que huyen eligen lugares razonables.
4. Tras los cráteres, manda soldados a cubrirse cerca: los puestos caen en suelo donde se puede estar.

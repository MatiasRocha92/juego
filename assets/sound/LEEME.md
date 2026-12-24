# Sonidos del juego

Esta carpeta guarda las grabaciones y sus fichas. Mientras no haya grabaciones, el juego usa sonidos
de prueba generados por código (ruido y golpes): sirven para probar las reglas, no el realismo.

## Agregar un sonido (sin tocar código)

Ejemplo: la granada RGD-5.

1. **Crear la carpeta** `assets/sound/explosions/rgd5/` y dentro la subcarpeta `main/`.
2. **Copiar las grabaciones** en `main/`: varias versiones del mismo sonido (`boom_01.wav`,
   `boom_02.wav`, …). El juego elige una distinta cada vez y nunca repite la misma dos veces seguidas.
   - Opcional: `tail/` (cola grabada: la reverberación) y `far/` (la misma explosión grabada de lejos).
     Ver «Cola grabada y grabación lejana» más abajo.
   - Armas: la principal se llama `shot/`, y además puede haber `mech/` (cerrojo, solo se oye muy cerca).
   - Explosiones (S-3): `debris/` (tierra y escombros que caen); y en morteros, artillería y cohetes,
     `whistle/` (silbido de llegada) y `launch/` (el disparo de la pieza, que se oye de lejos).
3. **Crear la ficha:** en el editor de Godot, clic derecho en la carpeta → Nuevo → Recurso →
   `SoundEventDefinition`, guardarla como `rgd5.tres` en esa carpeta. En el inspector:
   - `Event Id`: `rgd5`; `Display Name`: «Granada RGD-5»; `Category`: Explosions.
   - `Explosive Ids`: agregar `rgd5` (qué explosión del juego usa este sonido).
   - Lo demás tiene valores razonables: volumen, alcance, tono al azar, prioridad.
   También se puede duplicar la ficha de otro sonido y cambiarle esos datos.
4. **Anotar el origen** en `origen.cfg`, dentro de la misma carpeta (un archivo de texto):

   ```ini
   [*]
   origen = "Recorte de video de combate, sin autor identificable"
   licencia = "desconocido"

   [main/boom_02.wav]
   origen = "Grabación propia, 2026-12"
   licencia = "propia"
   ```

   `[*]` vale para todos los archivos de la carpeta, salvo los que tienen sección propia.
   «desconocido» se permite, pero esos archivos hay que reemplazarlos antes de publicar el juego.
5. **Revisar con el validador:**
   `Godot_v4.7.2-stable_win64.exe --headless --path . --script res://tools/validate_sound.gd`.
   Avisa si falta algo y prepara el texto para los créditos.

Las grabaciones recién copiadas suenan aunque el editor no esté abierto. Antes de exportar el juego hay
que abrir el editor una vez, para que Godot las importe (el validador lo recuerda).

**Formato recomendado:** mono, 48000 Hz. WAV para sonidos cortos (menos de 5 s); Ogg Vorbis para los
largos o en bucle. Volumen parecido entre las versiones del mismo sonido.

**Qué nombres usar en las listas de la ficha (JUG-251):** ya no hay que buscarlos. El juego descubre solo
todos sus sonidos leyendo `content/definitions/` (armas, explosivos, vehículos con su motor, orugas, oruga
cortada y deflagración, lanzahumos, cohetes, munición contra blindaje). La lista completa, con la **clave** de
cada uno y cuáles todavía no tienen grabación («Falta sonido»), está en el laboratorio (página **Revisar**) y en
el validador. Ejemplos de claves:
- `explosive:rgd5`, `explosive:hei_25mm` (impacto HE del cañón del Bradley), `explosive:vehicle_cookoff`;
- `weapon:rifle_provisional`, `weapon:m242_25mm` (cañón del Bradley);
- `vehicle:bradley_m3a3:engine` (motor), `vehicle:bradley_m3a3:tracks` (orugas),
  `vehicle:bradley_m3a3:track_break`, `vehicle:bradley_m3a3:cookoff`;
- `smoke_launcher:m257_wp`, `rocket:rpg7_pg7v`, `armor_hit:25_apds_m791`, `material:metal`.

En la ficha, la clave va en **`Source Ids`**. Las listas viejas siguen valiendo: `Explosive Ids` (`rgd5`),
`Weapon Ids` (`m242_25mm`) y `Material Ids` (`dirt`, `brick`, `concrete`, `metal`, `wood`, `body`) son lo
mismo que `explosive:rgd5`, `weapon:m242_25mm` y `material:dirt`. Lo más fácil sigue siendo el laboratorio:
elegís el sonido en «Probar» y «Ajustar» → «Crear ficha…» pone la clave sola.

**Un vehículo, arma o explosivo nuevo** (también de un addon) aparece solo en el laboratorio y en el validador
apenas su `.tres` está en `content/definitions/` (cualquier subcarpeta): no hay que tocar código. Mientras no
tenga grabación suena con un sonido provisional generado por código. El motor y las orugas suenan en bucle:
conviene una grabación que empalme bien consigo misma (el juego la repite y le cambia el tono con la marcha).

## Analizar una grabación larga (JUG-251)

Página **Analizar** del laboratorio: abrís un video de combate o un wartape entero (WAV, Ogg o MP3) y el
analizador lo corta en trozos y propone qué es cada uno:

- **disparo cercano**: golpe seco, con muchos agudos y subida rapidísima;
- **cola/eco**: lo que sigue sonando después de un golpe, sin golpe propio, y que se va apagando;
- **disparo lejano**: golpe opaco (pocos agudos), con subida más suave; a veces llega después de un crack;
- **otro/ruido/voz**: lo demás (voces, motores, viento, música).

Cómo se usa: Abrir grabación… → Analizar → elegís un trozo (en la franja de colores o en la lista) →
Espacio para oírlo → si está mal, teclas 1 a 4 para corregirlo (Intro confirma la propuesta) → «Guardar los
trozos de <clase> en una ficha…» o «crear la ficha de <sonido del juego>». Los trozos se guardan en mono, con
fundidos cortos y origen «desconocido» (se puede cambiar en el diálogo).

**Qué hace de verdad:** mide energía, agudos, graves, subida y bajada del sonido, y la relación con el golpe
anterior, y aplica reglas; además **aprende** de cada corrección (guarda el ejemplo en
`assets/sound/_analizador/ejemplos.json`) y la próxima vez propone mirando los ejemplos más parecidos (vecinos
más cercanos). Con pocos ejemplos mandan las reglas; con muchos, lo aprendido. «Olvidar lo aprendido» lo borra.
**Límites:** no reconoce el arma ni la distancia exacta; disparos encimados cuentan como uno; con mucho ruido,
música o audio muy comprimido se equivoca más. Es una ayuda para cortar rápido: siempre conviene escuchar.

## Disparos (S-2)

Cada disparo de un soldado se arma con varias capas, cada una llega a su hora (el sonido viaja a
343 m/s):

| Capa | Cuándo suena | Carpeta / ficha |
| --- | --- | --- |
| Estampido del arma | siempre que esté en alcance | `shot/` de la ficha del arma (`Weapon Ids`) |
| Mecánica (cerrojo) | solo a menos de `Mech Range M` (30 m) | `mech/` de la misma ficha |
| Crack (latigazo de la bala) | si la bala es supersónica y pasa a menos de 25 m del punto de escucha; llega **antes** que el estampido | ficha aparte; su `Event Id` se pone en `Crack Event Id` de la ficha del arma |
| Impacto | donde paró la bala, según el material | una ficha por material (`Material Ids`) |
| Cola grabada | siempre que suene el estampido; empieza junto con él | `tail/` |
| Eco del lugar | el juego lo arma solo (campo, pueblo, bosque); perilla «Eco» | — |
| Lejana | desde «Lejana: desde» (300 m) | `far/` |

Los disparos que se oyen a más de 300 m (se cambia en `mix_settings.tres`, «Tiroteo de fondo») no
suenan sueltos: forman un **tiroteo de fondo**, un rumor continuo por cada una de 8 direcciones que
sube con la cantidad de disparos. Así un combate grande no llena las voces ni gasta procesador.
Excepción (JUG-203): si la ficha del arma tiene grabación lejana (`far/`), los disparos lejanos suenan
sueltos con esa grabación mientras sean pocos (hasta 6 por segundo en todo el mapa); los que sobran
van al tiroteo de fondo.

## Cola grabada y grabación lejana (JUG-203)

**Cola grabada (`tail/`)** — cómo grabarla o recortarla:
- El archivo **empieza en el mismo instante que el disparo** y trae solo la reverberación (el eco del
  lugar donde se grabó), sin el golpe. Es como la graban los bancos de sonidos de armas: se exporta la
  misma toma que el disparo, desde el mismo cero, con el golpe quitado o atenuado.
- Si tu cola empieza cuando termina el disparo, dejale al principio el silencio que corresponda
  (lo que dura el disparo): el juego la arranca junto con el disparo, sin moverla.
- Suena **tal cual**, sin pasar por el eco del juego, con el mismo filtro de distancia y de paredes que
  el disparo. De lejos baja más despacio que el disparo (la reverberación llena el lugar).
- Perilla **«Cola: volumen»** en el laboratorio (`Tail Volume Db` en la ficha): 0 dB = tal como está
  grabada respecto del disparo.
- El **eco del lugar** que arma el juego es otra cosa y se suma aparte: perilla **«Eco»**. Si tu cola
  ya trae el eco que querés, poné «Eco» en «sin eco» y se oye solo tu cola.

**Grabación lejana (`far/`)** — la misma arma o explosión grabada desde lejos:
- Empieza a mezclarse en **«Lejana: desde»** (300 m) y suena sola desde **«Lejana: hasta»** (600 m)
  (`Far Blend M` en la ficha).
- Pasado el **«Alcance»** de la de cerca suena solo la lejana, aunque todavía no se llegue a «hasta».
- Se oye hasta **«Lejana: alcance»** (2000 m; `Far Range M`).
- A través de paredes o rodeando casas suena la de cerca, filtrada (la lejana no).

**Material de los impactos:** un soldado suena a `body`; algo dentro de un edificio, a `brick`; el
terreno, a `dirt`. Para que un objeto suene distinto (una chapa, un vehículo, una cerca de madera) se
le agrega en el inspector el metadato `sound_material` con el nombre del material (por ejemplo
`metal`). Mientras no haya fichas con grabaciones suenan los sonidos de prueba.

**Para escuchar:** `Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_shots.gd`
(unos 70 s, con auriculares; la consola dice qué suena en cada momento).

## La mezcla: `mix_settings.tres`

Es la ficha de la mezcla. Se abre con doble clic en el editor de Godot y se cambia en el inspector.
Lo más útil:

- **Slow Motion Audio** (cámara lenta):
  - `Follow` (seguir, por defecto): el sonido del mundo se vuelve grave y lento, como la imagen.
  - `Mute` (silenciar): el sonido del mundo baja a silencio y vuelve al terminar la cámara lenta.
    La interfaz sigue sonando.
- **Max Voices**: cuántos sonidos pueden sonar a la vez (40). Si se llena, los más importantes y
  cercanos le quitan el lugar a los menos importantes y lejanos.
- **Voces por categoría**: el máximo a la vez de armas, explosiones, impactos, voces de soldados,
  ambiente, interfaz y colas de eco.
- **Lejanía**:
  - `Zoom Factor`: cuánto más lejos suena todo al alejar la cámara (0 = nada).
  - `Band Edges M` y `Band Cutoff Hz`: distancias de las 5 bandas y cuántos agudos se cortan en cada
    una (el aire se come los agudos).
  - `Near Tail Share` y `Far Tail Share`: cuánto eco hay de cerca (10 %) y de lejos (80 %).
  - `Echo Volume Db`: sube o baja todo el eco.
- **Edificios**:
  - `Muffled Cutoff Hz`: lo que suena dentro de un edificio y se oye a través de las paredes pierde los
    agudos por encima de esta frecuencia (800 Hz). Más bajo = más apagado.
- **Avanzado** (normalmente no se toca):
  - `Hdr Window Db`: un sonido que llega más de 35 dB por debajo del más fuerte reciente no se
    reproduce, porque no se oiría. Así una explosión cercana tapa un momento los disparos lejanos.
  - `Limiter Ceiling Db`: techo del volumen final (−1 dB). Nada lo pasa, así no se satura.
  - Compresores: juntan la mezcla y bajan el combate cuando hablan los soldados.

## Sonidos dentro de edificios (S-4)

No hay que hacer nada: cualquier sonido de armas, explosiones o impactos que pase dentro de un
edificio del mapa se transforma solo.

- **Puertas cerradas y paredes enteras:** suena apagado (sin agudos) y más bajo. Cada pared entre el
  sonido y el punto de escucha cuenta como el doble de distancia (como mucho 3), la misma regla que usa
  el oído de los soldados.
- **Puerta abierta o tumbada, ventana o pared rota** cerca del sonido y con camino libre hasta el punto
  de escucha: el sonido sale por ahí, casi claro (un poco menos de agudos que al aire libre).
- Con la cámara centrada sobre la misma casa se oye claro (se mira adentro).
- **Casas en el medio (S-4b):** un disparo en la calle detrás de una o varias casas también suena
  apagado y más bajo: cada pared que cruza la línea hasta el punto de escucha cuenta como el doble de
  distancia. Como mucho 3 paredes en total (unos −18 dB): el sonido nunca desaparece por las casas.
  De lejos cuentan menos (nada desde 300 m) y con la cámara alta la línea pasa por encima de los techos
  de las casas cercanas. Detrás de otras casas se sigue oyendo el eco de la calle.
- **El sonido dobla las esquinas (S-4c):** si el sonido puede rodear esas casas por la calle (por sus
  esquinas), y eso le cuesta menos que atravesarlas, llega por la calle: **claro, pero con menos agudos**,
  un poco más bajo, con algo más de eco de calle y apenas más tarde (el camino es más largo). Una casa
  sola casi siempre se rodea; una calle cerrada o una fila muy larga, no: entonces suena a través de las
  paredes (apagado).
- **Variación de volumen:** la perilla `Volume Variation Db` de la ficha (± dB) hace que cada disparo
  suene un poco más fuerte o más suave. Por defecto 0 (siempre igual); 1 a 2 dB ya se nota.

**Para escuchar:** `Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_indoor.gd`
(unos 110 s: el mismo disparo afuera, adentro con la puerta cerrada, con la puerta abierta, con la pared
rota y con una ventana; después una granada afuera y adentro; un disparo en la calle detrás de
1 casa, de 3 casas, y la misma casa vista desde arriba; al final un disparo a la vuelta de la esquina,
una calle entre casas abierta y cerrada, y la variación de volumen). En el laboratorio de sonido: clic dentro
de la casa para poner la fuente ahí; el panel «Lo que se oyó» dice cuántas paredes hay y por dónde sale.

## Mortero, artillería y Grad (S-3)

Desde S-3 el mortero, la artillería y el Grad **tardan en llegar**, como en la realidad: en el laboratorio
(F7 o el disparo de prueba) la explosión ocurre unos segundos después del clic. El tiempo de vuelo
es de 6 s para el mortero de 82 mm y de 12 s para el Grad (D434). Por orden de llegada:

| Capa | Cuándo suena | Carpeta |
| --- | --- | --- |
| Disparo lejano de la pieza | siempre: se oye en todo el mapa, lejano y grave (la pieza está a 1,8–6 km) | `launch/` |
| Silbido (el Grad, un soplido) | solo si cae a menos de `Whistle Range M` (300 m); termina justo cuando llega la explosión | `whistle/` |
| Explosión y eco | como siempre | `main/`, `tail/`, `far/` |
| Tierra y escombros | un cuarto de segundo después del golpe, a menos de `Debris Range M` (250 m); también en granadas y minas | `debris/` |

Todo va en la misma ficha de la explosión (por ejemplo `assets/sound/explosions/mortar_82/` con
`main/`, `launch/`, `whistle/` y `debris/`). Las capas sin grabaciones usan los sonidos de prueba.

**Para escuchar:** `Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_shells.gd`
(unos 2 minutos; la consola dice qué suena y cuándo).

## Lo más fácil: desde el laboratorio de sonido (JUG-199)

F5 → «Abrir el laboratorio de sonido». Elegir el sonido en la página **Probar** y abrir la página **Ajustar**:

- **Crear ficha con una grabación…**: se elige un archivo WAV, Ogg o MP3 de la computadora. El laboratorio
  lo copia a la carpeta correcta (`explosions/<id>/main/main_01.wav`, en armas `shot/`), crea la ficha `.tres`
  y pregunta de dónde sale (fuente, autor, licencia) para anotarlo en `origen.cfg`. Suena al instante.
- **Perillas**: volumen, variación de volumen (± dB al azar en cada disparo), alcance, variación de tono,
  prioridad, enfriamiento y las de cada capa (escombros, silbido, disparo lejano, mecánica). Se oyen al
  volver a disparar. **Guardar ficha** escribe el `.tres` y antes guarda la versión anterior en
  `_versiones/<id>_<fecha>.tres` (JUG-201: quedan las últimas 10; las más viejas pasan a
  `_quitados/_versiones/`). **Deshacer cambios** vuelve a lo guardado; **Versiones guardadas** muestra cada
  una con su fecha y qué cambia, y **Volver a esta** la recupera (antes guarda la de ahora).
- **Grabaciones**: en cada capa, cada archivo tiene **Oír**, **Reemplazar…**, **Ajustar** (recortar silencio,
  suavizar bordes, igualar volumen, fundido de salida, pasar a mono) y **Quitar**; además **Agregar
  variante…**. Un Ogg o un MP3 muestra **Convertir a WAV para poder ajustar**: hace una copia WAV que suena
  igual y la usa en su lugar. Nada se borra: lo que se quita o se cambia se mueve a la carpeta `_quitados/`
  de la ficha (Godot no la importa). **Deshacer: …** devuelve el último cambio, también los de antes de
  cerrar el laboratorio (el registro está en `_versiones/deshacer_archivos.json`).
- Las carpetas que empiezan con `_` (`_quitados/`, `_versiones/`) son respaldos: el juego no las lee.
- JUG-203: en **Probar**, con un arma elegida, la casilla **«Impacto de la bala»** apaga el golpe de la bala
  en el suelo para oír solo el arma (solo en el laboratorio: en la partida siempre suena). «Lo que se oyó»
  dice qué capas sonaron (principal, cola grabada, eco, lejana, mecánica) y por qué faltó cada una.
- La página **Revisar** se pone al día sola.

## Editor de audio (JUG-204)

Página **Editor** del laboratorio (o **Ajustar** → «Editar en el editor de audio…» en cualquier grabación):

- **Elegir un tramo:** arrastrar sobre la onda. Clic pone el cursor; la rueda acerca o aleja; Mayús+rueda desplaza.
- **Atajos como en Audacity:**
  - Espacio: oír o parar. Mayús+Espacio: oír en bucle.
  - Ctrl+X, Ctrl+C, Ctrl+V: cortar, copiar, pegar. Supr: borrar.
  - Ctrl+Z, Ctrl+Y: deshacer, rehacer.
  - Ctrl+A: elegir todo. Ctrl+T: recortar a la selección.
  - Inicio, Fin: ir al principio o al final.
  - Ctrl+1, Ctrl+3: acercar, alejar. Ctrl+F: ver todo. Ctrl+E: ver la selección.
  - Ctrl+B: agregar una marca. Ctrl+S: guardar.
- **Efectos** (sobre la selección o todo): ganancia, normalizar, fundidos, silenciar, al revés, quitar silencio de los
  bordes, pasar a mono, insertar silencio y velocidad. Si algo satura, el chip del pico se pone rojo.
- **Cortar ráfaga en disparos:** para una grabación con varios disparos seguidos.
  1. «Buscar disparos» marca cada golpe.
  2. Revisá las marcas: arrastrar mueve, clic derecho borra, doble clic agrega.
  3. Oí cada trozo en la lista.
  4. «Guardar N trozos como variantes…» los guarda como versiones distintas de la capa elegida (principal, cola, lejana…).
     Cada uno lleva un fundido corto al final y el mismo origen que el archivo. Así cada disparo suena distinto.
- **Guardar:** la versión editada reemplaza al archivo de la ficha; el anterior queda en `_quitados/`.
- **Guardar como variante nueva…:** un archivo nuevo en una capa.
- **Exportar…:** WAV de 16, 24 o 32 bits en cualquier carpeta. Si ya existe, el viejo queda como «(respaldo …)».
- Ogg y MP3 se abren, pero no se pueden crear: Godot no trae cómo hacerlo.

Mortero, artillería y Grad en **Probar** → «Cómo llega»: con el disparo de la pieza y el vuelo real
(6 a 12 s), sin esperar (vuelo de 4 s, la pieza más cerca: el orden de llegada no cambia) o solo la
explosión. «Lo que se oyó» muestra la cuenta regresiva y cada capa en la línea de tiempo. El Grad dispara
la andanada completa (12 cohetes, uno cada 0,5 s, repartidos en 60 m; se puede apagar para oír uno solo) y
la línea de tiempo junta cada capa en una marca («explosión ×12»).

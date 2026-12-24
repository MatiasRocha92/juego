# 20 — Sistema de sonido y modo DEV

Estado: especificación acordada con el usuario el 30/11/2026 (D407–D414); implementada de S-1 a S-4c y el primer paso de S-7 (ver `docs/CONTRATOS.md`). JUG-251 (D507–D509): fuentes que se descubren solas y analizador de grabaciones.

Agentes: `ingeniero-audio` (sistema y laboratorio de sonido) y `disenador-ux-ui` (interfaces del modo DEV).

## 1. Objetivo

Sonidos realistas pregrabados que el sistema coloca en el mundo y transforma según:
- la distancia;
- si la fuente está dentro de un edificio;
- el entorno.

Tiene que ser serio y profesional, pero fácil de usar para alguien sin experiencia: agregar un sonido no exige tocar código.

## 2. Principios

1. **El sonido viaja (eje central, D407).**
   - Cada sonido llega con la demora de su distancia **en el suelo** hasta el punto de escucha: 343 m/s.
   - La altura de la cámara no suma demora.
   - El crack de una bala supersónica llega antes que el estampido del arma.
2. **Capas (D408).** Cada evento es una receta de capas, y cada capa tiene su regla de cuándo suena.
3. **Presentación pura.** El audio escucha eventos del juego y nunca cambia la simulación (ni IA, ni daño).
   - El oído de los soldados (D093, D269) sigue aparte.
   - Las reglas de paredes y distancia deben coincidir con las del oído de los soldados.
4. **Fácil de usar.**
   - Carpetas con nombres claros.
   - Fichas con pocos controles y valores por defecto razonables.
   - Laboratorio para escuchar y ajustar.
   - Validador que avisa.

## 3. Punto de escucha (D409)

- Se escucha desde el **punto del suelo en el centro de la pantalla**.
- **El zoom cambia cómo suena, no la demora.**
  - Con zoom cercano, lo de ese punto suena cerca: con agudos, golpe y detalle.
  - Al alejar el zoom, todo suena más lejano: menos agudos, más cola. Es la misma lejanía sintetizada (§5), con una distancia «de tono» que suma la altura de la cámara.
- **El crack de la bala** suena cuando la bala pasa cerca de ese punto del suelo, más fuerte cuanto más cerca esté el zoom.
- **Solo se escucha desde afuera de los edificios (D410).** No hay reverberación de habitación para el oyente.

## 4. Recetas

| Evento | Capas, en orden de llegada |
|---|---|
| Disparo de infantería | mecánica del arma (solo muy cerca) · crack (si la bala pasa cerca del punto de escucha) · estampido · impacto según material (tierra, ladrillo, hormigón, metal, madera, cuerpo) · cola o eco |
| Obús, mortero, cohete (Grad) | disparo lejano (se oye en todo el mapa: ayuda al jugador, D411) · silbido al caer (cerca del impacto) · explosión · tierra y escombros cayendo · eco que rueda |
| Granada | explosión · escombros · eco |
| Más adelante | voces de soldados (órdenes del líder, gritos, quejas de dolor, aviso de granada, alertas), escombros que caen, puertas abiertas de golpe, ambiente, *wartapes* de combate lejano, vehículos (motor quieto, avanzando, retrocediendo, y sus disparos) |

## 5. Lejanía sintetizada (D412)

Con una sola grabación de cerca, el sistema arma la versión lejana combinando:
- **Corte de agudos** progresivo con la distancia (el aire se come los agudos).
- **Ataque suavizado:** pierde el chasquido inicial.
- **Más cola que sonido directo:** de lejos se oye sobre todo el eco.
- **Eco según el entorno:** campo abierto, pueblo o bosque.

Si la ficha tiene una grabación real de media o larga distancia, se mezcla o reemplaza a la sintetizada en su tramo.

## 6. Edificios

Una fuente dentro de un edificio, oída desde afuera:
- suena apagada y grave;
- suena más clara si hay puertas o ventanas abiertas, o paredes rotas, cerca de la fuente.

Otras casas entre la fuente (adentro o en la calle) y el punto de escucha también la apagan (JUG-198, pedido del usuario): cada pared cruzada cuenta como el doble de distancia, con tope; de lejos y vista desde arriba (por encima de los techos) cuentan menos. El sonido del jugador nunca desaparece solo por las casas.

El sonido dobla las esquinas (JUG-200, S-4c): si puede rodear las casas que tapan por sus esquinas (por la calle) y eso cuesta menos que atravesarlas, llega por el rodeo: claro, con menos agudos, algo más de eco de calle y la demora del camino más largo.

## 7. Que no se sature

- Límite de sonidos simultáneos por categoría y en total.
- Prioridad por categoría, distancia e importancia; lo menos importante se corta primero.
- Disparos lejanos agrupados en un «tiroteo de fondo» en vez de cientos de sonidos sueltos.
- Variantes al azar con leve cambio de tono; enfriamiento para no repetir la misma grabación.
- Mezcla por buses: armas, explosiones, impactos, voces, ambiente, interfaz.
  - Compresión y limitador al final: impacta sin saturar.
  - Las voces del líder no las tapa un tiroteo (se prepara desde S-1 aunque las voces lleguen después).

## 8. Archivos y fichas

- **Carpetas.**
  - Por ejemplo: `assets/sound/weapons/ak74/` con `shot/`, `mech/`, `tail/`, y las opcionales `far/`.
  - Cada carpeta tiene variantes: varios archivos, el sistema elige uno.
- **Ficha por evento:** un recurso con pocos controles.
  - Volumen.
  - Hasta dónde se oye.
  - Capas activas.
  - Tono al azar.
  - Variación de volumen al azar (por defecto 0, JUG-200).
  - Prioridad.
  - Todo lo demás, por defecto.
- **Formato:**
  - mono, 48 kHz;
  - WAV para cortos, Ogg Vorbis para largos o en bucle.
- **Origen (D413).**
  - Cada archivo lleva origen y licencia.
  - «Desconocido» se permite (grabaciones recortadas de videos sin autor).
  - El validador los lista: antes de publicar el juego hay que reemplazarlos, por riesgo legal.
  - Se anotan en `docs/CREDITOS.md`.

## 8b. Fuentes que se descubren solas (JUG-251, D507)

- Cada cosa del juego que suena es una **fuente** con una clave: `explosive:<id>`, `weapon:<id>`,
  `vehicle:<id>:<parte>` (motor, orugas, oruga cortada, deflagración), `smoke_launcher:<id>`, `rocket:<id>`,
  `armor_hit:<munición>`, `material:<material>`.
- `SoundSourceRegistry` las arma leyendo `content/definitions/` (y las carpetas de addons en `extra_roots`); nadie
  escribe listas. Una clase nueva puede declarar sus fuentes con `func sound_sources() -> Array`.
- Una ficha se une a una fuente con `source_ids` (o con las listas viejas `explosive_ids`, `weapon_ids`,
  `material_ids`).
- Sin grabación, la fuente suena con un **provisional** generado por código y aparece como «Falta sonido» en el
  laboratorio (Probar y Revisar) y en `tools/validate_sound.gd`.
- Vehículos (primer paso de S-7, D508): disparo del arma (su ficha o la de `sound_weapon`), motor y orugas en
  bucle según la marcha (los 4 más cercanos), lanzahumos, oruga cortada, deflagración e impactos en el blindaje;
  salida del RPG-7. El bucle todavía no pasa por la demora, la lejanía sintetizada ni las paredes.

## 8c. Analizador de grabaciones enteras (JUG-251, D509)

- Página **Analizar** del laboratorio: corta una grabación larga y propone «disparo cercano», «cola/eco»,
  «disparo lejano» u «otro/ruido/voz» con su confianza; el usuario corrige y guarda los trozos en una ficha.
- Rasgos medidos (ventanas de 5 ms): ataque, subida sobre lo anterior, proporción de agudos y de graves, bajada en
  dB/s y su regularidad, largo, nivel sobre el ruido, pausa con el trozo anterior, golpe propio, golpe previo más
  agudo. Golpes con `SoundHitDetector`.
- Reglas calibradas + vecinos más cercanos sobre los ejemplos corregidos por el usuario
  (`assets/sound/_analizador/ejemplos.json`). Sin modelos externos.
- Límites: no reconoce armas ni distancias; disparos encimados cuentan como uno; ruido, música y compresión fuerte
  lo confunden. Es una ayuda, no un juez.

## 8d. Laboratorio fácil de usar y «Borrar» (JUG-252)

- **Probar**: buscador (Ctrl+F, sin tildes), «Solo los que faltan», lista agrupada por dueño y plegable (un vehículo
  con todas sus partes, el RPG-7, Armas, Explosivos, Impactos…), estado por fila (con sonido / provisional / falta /
  de prueba) y «Crear su sonido…» con las dos maneras (archivo o recortando en Analizar). Motor y orugas: deslizador
  de marcha y «Oír en bucle» (juntos o solos), con el mismo volumen y tono que en el juego (`VehicleSounds`).
- **Revisar**: «Falta sonido» abierta y agrupada; cada nombre lleva a crearlo.
- **Analizar**: tres pasos con ayuda; franja con zoom, desplazamiento, onda, cursor y bordes que se arrastran; varios
  trozos a la vez (Mayús/Ctrl) para corregir, confirmar, guardar o borrar.
- **Diálogo de destino**: guardar en una ficha que existe o crear la ficha del sonido que falta ahí mismo.
- **Borrar**: en Ajustar (cada archivo), Biblioteca (los elegidos, Supr), Analizar (trozos, Supr) y Probar
  («Quitar su sonido», Supr), en un paso y sin preguntar. Nada se destruye: va a la Papelera (`_quitados/`) y un aviso
  abajo trae «Deshacer» (Ctrl+Z también). La única grabación principal de una ficha no se borra. Quitar el sonido de
  una fuente cuya ficha comparten otras solo la desune; si la ficha es solo suya, la ficha y sus grabaciones van a la
  Papelera y la fuente vuelve a «falta».

## 9. Laboratorio de sonido

- Se abre desde el modo DEV (§10).
- Una escena de prueba con terreno, una casa y fuentes que se colocan con el mouse.
- La cámara se mueve y hace zoom como en la partida.
- Botones para disparar cada evento: una vez, en ráfaga o un tiroteo.
- Perillas en vivo sobre la ficha, guardables.
- Indicadores:
  - distancia;
  - demora;
  - capas que sonaron;
  - voces activas.
- Herramientas simples para archivos recortados de videos:
  - recortar silencio al principio y al final;
  - suavizar bordes (sin «clic»);
  - igualar volumen;
  - pasar a mono.
- Validador: capas faltantes, formato inconveniente, origen desconocido.

## 10. Modo DEV (D414)

- El arranque actual pasa a ser el **modo DEV**: un menú principal con **Creador de mapas** y **Laboratorio de sonido**.
- Los laboratorios viejos salen del menú.
  - Sus escenas se conservan: las pruebas automáticas las usan, y la partida de los mapas se apoya en el laboratorio de campo.
- El menú principal y el laboratorio de sonido se rediseñan con el estilo del creador de mapas (D344), con un tema compartido.

## 11. Orden de trabajo

Tarjetas: S-0 en `docs/tareas/JUG-181.md` (incluye el diseño de la interfaz del laboratorio); S-1 en `docs/tareas/JUG-182.md` (sub-incrementos S-1a a S-1e y esbozo de S-2 a S-4).

| Paso | Contenido | Agente |
|---|---|---|
| S-0 | Menú del modo DEV con el estilo del creador, laboratorios fuera del menú | disenador-ux-ui |
| S-1 | Base: demora por distancia, punto de escucha y zoom, lejanía sintetizada, eco exterior, buses, voces y prioridades, fichas y carpetas, laboratorio de sonido con validador | ingeniero-audio (+ disenador-ux-ui para la interfaz del laboratorio) |
| S-2 | Armas de infantería: estampido, mecánica, crack e impactos por material | ingeniero-audio |
| S-3 | Explosiones: disparo lejano, silbido, explosión, escombros, eco | ingeniero-audio |
| S-4 | Fuentes dentro de edificios (apagado, aberturas, paredes rotas) | ingeniero-audio |
| S-5 | Ambiente y *wartapes* | ingeniero-audio |
| S-6 | Voces de soldados, escombros y puertas | ingeniero-audio |
| S-7 | Vehículos (primer paso hecho en JUG-251: disparo, motor, orugas, lanzahumos, daño) | ingeniero-audio |

Mientras no haya grabaciones del usuario, los pasos se prueban con sonidos de prueba generados por código (tonos y ruido): sirven para verificar demora, filtros y prioridades, no para juzgar el realismo.

## Reanudación vigente — edificios, 27/12/2026

- Hecha JUG-316 (D630): hora del día (O, «,» y «.»). Sigue la luz y el reflejo de las explosiones de noche: lo que falta está en docs/tareas/JUG-316.md.
- Hecha JUG-315 (D629): hongo de fuego de la artillería, nocturna que se cierra con el destello y fósforo brillante. Falta que el usuario la apruebe. Queda aparte: los tirones de detonate() (20 a 65 ms por disparo de 155).
- Hecha JUG-314 (D628): cámara nocturna del artillero. Falta que el usuario la apruebe.
- Hecha JUG-313 (D627): artillería como flash y chispas de los HE de 25 y 30 mm. Falta que el usuario la apruebe.
- Hecha JUG-312 (D626): escombros con peso y apoyo, sin cajas invisibles en la bodega. Falta que el usuario la apruebe.
- Hecha JUG-311 (D625): casas sin pedazos en el aire y escalera de la bodega que se rompe. Falta que el usuario la apruebe.
- Hecha JUG-310 (D624): nada flota en las bodegas rotas. Falta que el usuario la apruebe.
- Hecha JUG-309 (D623): bodegas jugables y destructibles. Falta que el usuario la apruebe.
- Hecha JUG-308 (D622): entradas de las bodegas. Aspecto aprobado.
- Hecha JUG-307 (D621): cascotes del tamaño y el color de la pared. Falta que el usuario la apruebe.
- Hecha JUG-306 (D618–D620): casas rurales con texturas y carpintería propias. Falta que el usuario apruebe el aspecto. Sigue el bloque de paneles de 5 pisos, por fuera (doc 26, sección 7).
- JUG-301 a 316 y los docs 22 a 26, sin commit: preguntar.
- Los ejemplos del usuario son CC BY (doc 26); no integrarlos hasta que lo diga.
- Pendiente aparte: el cuadro suelto de unos 400 ms en los guiones de un paso de física (JUG-304 y JUG-306).

## Reanudación anterior — humo de explosiones con más calidad, 17/12/2026

- Hecha JUG-260 (D520): rulos en el polvo y el hollín, explosión orientada por la trayectoria, proyectil que se ve llegar.
- Hecha JUG-261 (D521): el hollín de las explosiones se aclara; el de los vehículos no (pedido del usuario).
- Hecha JUG-262 (D522): explosiones en el aire (sin cráter, marca de metralla) y onda de polvo más grande.
- Hecha JUG-263 (D523): polvo marrón, onda baja, humo mate.
- Hecha JUG-264 (D524): onda instantánea e irregular (alta hasta 5–7 m) y aire que vuelve hacia la explosión.
- Hecha JUG-265 (D525): microrrelieve de los suelos blandos (punto 7 del terreno con memoria). Sigue el punto 1: huellas de orugas y ruedas del Bradley (máscara que dura y se guarda); después 2 pasto pisado, 5 surcos, 6 bordes, 3 senderos, 4 pisadas, 8 pasto que reacciona.
- Hecha JUG-266 (D526): huellas de orugas en GroundMarks (máscara por cuadros, se guarda). Sigue el punto 2: pasto pisado (grass.gdshader lee el canal B de GroundMarks; soldados que lo doblan y se recupera; la onda lo aplasta).
- Hecha JUG-267 (D527): pasto pisado (orugas y explosiones lo aplastan; los soldados lo doblan y se levanta). Sigue el punto 5: surcos físicos (las orugas hunden el suelo blando: alturas, colisión y rutas con revisión compartida).
- Hecha JUG-268 (D528): surcos físicos de las orugas. Sigue el punto 6: bordes de cráteres y trincheras que se desmoronan (ángulo de reposo).
- Hecha JUG-269 (D529): ángulo de reposo en cráteres y bordes de trinchera que ceden bajo las orugas. Siguen el punto 3 (senderos por uso: el paso repetido de soldados gasta el pasto en GroundMarks), 4 (pisadas en barro) y 8 (pasto y arbustos que reaccionan a la onda).
- Hecha JUG-270 (D530): senderos por uso. Quedan el punto 4 (pisadas en barro: la máscara de 8 px/m no alcanza para una bota; pensar marcas propias) y el 8 (pasto y arbustos que reaccionan a la onda).
- Hecha JUG-271 (D531): pisadas de bota en el barro. Queda el punto 8 (pasto y arbustos que reaccionan a la onda); después, creador de mapas C-13.
- Hecha JUG-272 (D533): orugas en el barro con relieve y tierra corrida. Sigue el punto 8 (ahora JUG-273).
- Hecha JUG-273 (D534): vehículo embarrado, charcos en cráteres del barro y explosiones que salpican. El punto 8 (pasto y arbustos ante la onda) pasa a JUG-274.
- Hecha JUG-274 (D535): barro del vehículo sin patrón y barro mojado en suelo, huellas y manchas. El punto 8 pasa a JUG-275.
- Hecha JUG-275 (D537): árboles y pasto de Poly Haven. El punto 8 (pasto, arbustos y ahora copas ante la onda) pasa a JUG-276. Sin usar: ramas secas (assets/vegetation/objetos-vegetacion); faltan modelos de arbustos.
- Hecha JUG-276 (D538): vegetación realista que reacciona a la onda (cierra el punto 8). Sigue el creador C-13. Sin commits desde b014321: preguntar antes de subir, y si los originales de Poly Haven (~460 MB) van a GitHub.
- Hecha JUG-294 (D563): ruedas que se doblan, se parten y revientan al explotar el vehículo.
- Hechas JUG-304 y 305 (D594–D596): casas que se rompen en pasos y nombres únicos. JUG-301 a 305 sin commit: preguntar. Sigue el plan de rangos (doc 24): se pule con el usuario, sin implementar; versión 4 con todo contestado. Mapa de Ucrania y misiones en el doc 25, versión 3 (D603–D616), también contestado: falta que el usuario apruebe empezar. Primer paso: dibujar Ucrania, con permiso para descargar los datos.
- Hechas JUG-301, 302 y 303 (D584–D593): etapas 3, 4 y 5 del HUD. JUG-301 a 303 sin commit: preguntar. Sigue la prueba del usuario; después, el HUD en el laboratorio de vehículos y los vehículos rojos.
- Hecha JUG-300 (D581–D583): municiones del Bradley, imagen de la mira al tirar y al girar. Sigue la etapa 3 del HUD. 
- Hecha JUG-299 (D579–D580): vista del artillero (V). Sigue la etapa 3 del HUD, estado de la unidad con el modelo en alambre. 
- Hecha JUG-298 (D576–D578): órdenes del vehículo en la matriz, iconos en color y evacuación médica del Bradley (X). JUG-280 a 298 subidas a GitHub (4b1945e).
- Hecha JUG-297 (D571–D575): HUD BMIS etapa 1 (doc 21). Sigue la etapa 2, vista del artillero. JUG-280 a 297 sin commit: preguntar. Después del HUD, vehículos rojos o IA de vehículos.
- Hecha JUG-295 (D564–D570): BMP-2M, con la corrección de tamaño y Kornet (JUG-296). JUG-280 a 296 sin commit: preguntar. Sigue otro vehículo rojo (T-72B3) o la IA de vehículos.
- Hecha JUG-293 (D561–D562): vainas del BTR lejos y neumáticos por etapas. JUG-280 a 293 sin commit: preguntar. Sigue BMP-2.
- Hecha JUG-292 (D558–D560): BTR-82A con modelo vendible y cañón de 30 mm; reemplaza el modelo de JUG-291. JUG-280 a 292 sin commit: preguntar. Siguen BMP-2, BMP-1AM, T-72B3, Grad, dron FPV; después C-13.
- Hecha JUG-291 (D553–D557): BTR-82 del bando rojo. JUG-280 a 291 sin commit: preguntar. Siguen los otros vehículos rojos (BMP-2, BMP-1AM, T-72B3, Grad, dron FPV); después C-13.
- Hecha JUG-290 (D552): la torreta sigue al blanco del TOW. JUG-280 a 290 sin commit: preguntar. Sigue C-13.
- Hecha JUG-289 (D551): un TOW destruye el vehículo. JUG-280 a 289 sin commit: preguntar. Sigue C-13.
- Hecha JUG-288 (D550): sin tirones con el TOW ni la artillería entre árboles. JUG-280 a 288 sin commit: preguntar. Sigue C-13.
- Hecha JUG-287 (D549): explosión propia del misil, onda de polvo, inercia contra árboles, cable gris. JUG-280 a 287 sin commit: preguntar.
- Hecha JUG-286 (D548): misil TOW del Bradley (versión de juego, tecla M). JUG-280 a 286 sin commit: preguntar.
- Hecha JUG-285 (D547): pasto de briznas 3D y césped corto.
- Hecha JUG-284 (D546): hojas dentro de las trincheras.
- Hecha JUG-282 (D544): diez formas de explosión sin repetir; JUG-283 (D545): sin tubos de humo rectos. JUG-280 a 285 sin commit: preguntar.
- Hecha JUG-281 (D543): la onda en los árboles depende de la carga. JUG-280 y 281 sin commit: preguntar.
- Hecha JUG-280 (D542): sonido provisorio de árboles (el usuario pondrá su grabación) y blindados que voltean árboles chicos. Sigue C-13.
- Hecha JUG-279 (D541): troncos que chocan entre sí; cráteres al pie probados en la partida.
- Hecha JUG-278 (D540): nada flota en los árboles quebrados.
- Hecha JUG-277 (D539): árboles procedurales que se quiebran. Ideas sin pedir: vehículos que voltean árboles, sonido de madera, abedul y arbustos (faltan modelos). Sigue C-13.
- Pendiente de vehículos: JUG-254 reparación con soldados, otras armas, tripulantes. Sin commits.

## Reanudación histórica — explosiones con varias formas, 17/12/2026

- Hecha JUG-259 (D519): cinco formas de explosión grande según el video de artillería en cámara lenta. Esperar lo que diga el usuario al verlas.
- Pendiente de vehículos: JUG-254 reparación con soldados, otras armas, tripulantes. Sin commits.

## Reanudación histórica — infantería en el Bradley de la partida, 16/12/2026

- Hechas: JUG-257 con sus límites arreglados (D517) y JUG-258 (tripulación y pasajeros en la partida, cubierta bajo fuego; D518).
- Siguiente: JUG-254 reparación con soldados, después daño de otras armas y tripulantes. Sin commits.

## Reanudación histórica — subir y bajar del Bradley, 16/12/2026

- Hechas: JUG-256 (oruga cortada: gira, no avanza, inclinado) y JUG-257 (desembarco en abanico, escolta en dos filas, embarco, evacuación lejos; artillero herido dispara igual). D515, D516.
- Siguiente: JUG-254 reparación con soldados (usar VehicleDismountGroup), después daño de otras armas y tripulantes. Sin commits.

## Reanudación histórica — daño al manejar y panel de daño, 15/12/2026

- Hecha: JUG-253 (D513–D514). Plan aprobado por el usuario el 15/12: 1) daño al manejar y 2) panel (hechas), 3) reparación con soldados que se bajan (JUG-254), 4) daño de otras armas: artillería, minas, granadas en el techo, RPG por abajo (JUG-255), 5) tripulantes. Excluido: cañón y mira dañados que apunten peor.
- Siguiente: JUG-254. Pendiente consultar si el artillero herido debe seguir dispersando más (viene de JUG-226). Sin commits.

## Reanudación histórica — laboratorio de sonido más fácil y «Borrar» con «Deshacer», 12/12/2026

- Hecha: JUG-252 (disenador-ux-ui): Probar agrupado con buscador y «Crear su sonido…», Revisar clicable, Analizar con
  tres pasos, zoom, bordes y varios trozos, ficha nueva desde el diálogo, bucle de motor/orugas con marcha, «Borrar» en
  todas las páginas con «Deshacer» (aviso o Ctrl+Z). Decisiones propuestas D510–D512 (el ID lo confirma el agente
  principal).
- Siguiente: prueba a mano del usuario del laboratorio; después daño en los vehículos y tripulantes. Sin commits.
- Capturas: `tools/capture_sound_ui.gd -- logs/jug252 1920x1080` (y 1366x768). Biblioteca temporal en user://.

## Reanudación histórica — sonidos que se descubren solos y analizador de grabaciones, 11/12/2026

- Hecha: JUG-251 (registro genérico de fuentes, sonido del Bradley y del RPG-7, página Analizar con aprendizaje).
- Siguiente: interfaz del laboratorio de sonido con disenador-ux-ui (lista en docs/tareas/JUG-251.md, «Para el diseñador de UI»); después daño en los vehículos y tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.
- Si se agrega una clase nueva de definición que suene: describirla en SoundSourceRegistry.describe o darle `sound_sources()`.

## Reanudación histórica — franja negra al explotar corregida, 11/12/2026

- Hecha: JUG-250 (la capa de quemado tapaba las chispas del fogonazo y las dibujaba como franja).
- Siguiente: daño en los vehículos; después tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — disparo: humo primero, polvo después, 11/12/2026

- Hecha: JUG-249 (el humo se va en 1–2 s; el polvo se levanta de 0,35 a 3 s y se desvanece hacia 5 s).
- Siguiente: daño en los vehículos; después tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — polvo de boca que sube despacio, humo del cañón que se va rápido, HE negro, 11/12/2026

- Hecha: JUG-248 (fogonazo de JUG-247 aprobado por el usuario).
- Siguiente: daño en los vehículos; después tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — fogonazo con freno de boca, impacto HE con onda solo en terreno, 11/12/2026

- Hecha: JUG-247 (fuego procedural con chorros del freno de boca; humo de boca visible a los costados; polvo al ras; 260 chispas en el impacto HE; onda de polvo solo en terreno abierto).
- Siguiente: daño en los vehículos; esperar qué pide el usuario. Después: tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — humo de boca fino, fuego del fogonazo e impacto HE, 11/12/2026

- Hecha: JUG-246 (humo de boca más fino y chico; lengua de fuego; impacto HE con humo y onda de polvo; pared sin verificar).
- Siguiente: daño en los vehículos; esperar qué pide el usuario. Después: tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — disparo del Bradley y humo negro de la explosión, 11/12/2026

- Hecha: JUG-245 (humo de la bola negro; disparo con poco humo, destellos procedurales, chispitas y polvo de golpe).
- Siguiente: daño en los vehículos; esperar qué pide el usuario. Después: tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — humo negro sin velo claro y bola con más calidad, 11/12/2026

- Hecha: JUG-244 (el velo claro era gris del polvo de la onda; más hollín y hongo más largo; bola más opaca, brillante y con menos grano).
- Siguiente según el usuario: daño en los vehículos; esperar qué pide. Después: tripulantes. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — techo del humo y pedazos encendidos, 11/12/2026

- Hecha: JUG-243 (humo hasta 44 m; pedazos encendidos naranjas con estela de humo; más chispas, brasas y pedacitos oscuros).
- Siguiente según el usuario: daño en los vehículos; esperar qué pide. Después: tripulantes. Prueba de la vaina inestable por orden de suites. Preguntar por logs/jug238/vdb/. Sin commits.

## Reanudación histórica — polvo lleno, segunda simulación y sopletes con torreta caída, 11/12/2026

- Hecha: JUG-242 (polvo de la onda más denso cerca y fino lejos, color del suelo; Gasoline Explosion como segunda simulación al azar; sopletes por fuera de la torreta caída, con prueba).
- Siguiente según el usuario: «luego vemos el daño en los vehículos»; esperar qué pide. Después: tripulantes. Preguntar por los ~3,3 GB y el .rar de logs/jug238/vdb/. Sin commits.

## Reanudación histórica — polvo de la onda bajo y rápido, explosión y humo más oscuros, 11/12/2026

- Hecha: JUG-241 (lámina de polvo baja que se forma en 0,45 s según el video HFsAbkkAV-Q 1:41; más hollín en la bola y en la nube).
- Pendiente del usuario: mirar logs/jug241/anim/ y probar; preguntar por los ~3,3 GB de logs/jug238/vdb/; repetir vehicle_damage. Después: tripulantes. Sin commits.

## Reanudación histórica — explosión de más calidad, polvo de la onda e impactos más grandes, 11/12/2026

- Hecha: JUG-240 (bola de simulación 112³ BC5 con sombra al sol; pared de polvo de la onda; impactos HEI de 3,6 m con púas, nube de chispas doradas visible de lejos, más hollín). Borrado el zip de 661 MB.
- Pendiente del usuario: mirar logs/jug240/comparacion/ y logs/jug240/anim/ y probar. Preguntar si se borran los datos descomprimidos de logs/jug238/vdb/ (~3,3 GB; sirven para regenerar). Repetir vehicle_damage con la máquina tranquila (2 fallos de tiempo). Después: tripulantes. Sin commits.

## Reanudación histórica — explosión con simulación real y impactos según video, 10/12/2026

- Hechas: JUG-238 (bola de fuego con VDB CC0 de JangaFX como volumen 3D; sopletes y chispas alrededor del anillo de la torreta en la deflagración) y JUG-239 (impactos ajustados cuadro a cuadro con el video del usuario; 25 mm en el suelo sin explosión de granada).
- Pendiente del usuario: mirar logs/jug238/anim/ y logs/jug239/anim/ y probar. Ideas: más simulaciones distintas, más casquete negro, impactos más visibles de lejos. Después: tripulantes. El zip de 661 MB en logs/jug238/vdb/ se puede borrar si el usuario quiere (preguntar). La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — impactos sobre la chapa visible, fuego por aberturas y luz de cine, 10/12/2026

- Hechas: JUG-235 (efectos y marcas sobre la malla visible), JUG-236 (fuego solo en escotillas/aro/motor/puerta, columna inclinada, casco quemado oscuro) y JUG-237 (entorno battlefield_day.tres con glow, tonemap fílmico, SSAO, suelo y árboles en el laboratorio de vehículos).
- Plan del usuario para efectos («ya no sé qué hacer»): 1) luz y cámara — hecho; 2) comparar con su video https://www.youtube.com/watch?v=Xe75QpyxZVg (cuadros en logs/jug237/referencia_video/); 3) explosión con datos reales (VDB de Blender o biblioteca libre como volumen 3D, revisar licencia); 4) mostrar en movimiento (animaciones). Esperar su opinión de la comparación. Luego tripulantes. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — Bradley invencible, HEI con fuego, fuego nuevo y una sola explosión, 10/12/2026

- Hechas: JUG-233 (botón «Invencible» en el panel I; HEI contra metal con fuego, chispas y glóbulos fundidos, sin explosión de suelo) y JUG-234 (llamas nuevas, columna de humo con menos humo, bola naranja con hollín, torreta a 3–5 m apoyada en el suelo, sin la explosión vieja doble).
- Pendiente del usuario: probar. Después: tripulantes. Ideas: volumen de fluido más alto para columnas de más de 24 m, material quemado más oscuro, colisión de la torreta caída. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — impactos por tipo y explosión realista del Bradley, 10/12/2026

- Hechas: JUG-231 (impactos por tipo de munición: bola con forma, chispas finas y gruesas que caen y rebotan, bocanada de humo, trazador que sigue) y JUG-232 (explosión por fases: bola de 9–22 m, onda y polvo, torreta que vuela 35 %, chorros, cook-off, restos con forma, casco ardiendo).
- Pendiente del usuario: probar con el panel (I). Después: tripulantes (manos propias, hombros, verse sentados/escotillas, variante roja). Ideas: chispas que choquen con el casco, bola de explosión menos blanca al inicio, quitar la explosión de 2 kg de ExplosionService encima, colisión de la torreta caída. Copia backup_jug231_2026-12-10/ lleva .gdignore (D488). La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — impactos visibles, RPG-7 y panel de pruebas, 10/12/2026

- Hechas: JUG-229 (marcas legibles, destello, chisperío, hongo y restos, menos humo de fuego) y JUG-230 (atravesar, panel de pruebas de impacto, RPG-7 con contrachorro).
- Pendiente del usuario: probar con el panel (I). Después: tripulantes («luego seguimos con los tripulantes»: manos propias, hombros, verse sentados/escotillas, variante roja). Posibles: IA de soldado con RPG, placas BRAT. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — tripulante azul y reparaciones en segundos, 10/12/2026

- Hechas: tiempos de reparación en segundos (D476) y JUG-228 (tripulante con cintas amarillas y ropa verde, mismas animaciones).
- Pendiente del usuario: probar. La suite completa la corre el usuario. Sin commits.
- Pendiente anotado por el usuario (10/12): «luego seguimos con los tripulantes» (después de impactos visibles y RPG, JUG-229/230). Retomar: manos propias del tripulante (licencia D146/D148), hombros, verse sentados/en escotillas, variante roja.

## Reanudación histórica — daño del Bradley y efectos de daño, 09/12/2026

- Hechas: JUG-226 (daño por punto, piezas, tripulación, evacuación P, reparación de orugas y aro en taller) y JUG-227 (chispas, marcas, fuego con humo negro, deflagración, explosión, quemado).
- Pendiente del usuario: probar; decidir modelo de tripulante (el de modelos_3d/soldados/ucraniano tiene licencia dudosa) y confirmar tiempos de reparación reales. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — rampa trasera e interior del Bradley, 08/12/2026

- Hecha: JUG-225 (rampa que baja hasta el suelo con B o botón, interior con 8 asientos).
- Pendiente del usuario: probar. Siguiente probable: soldados que suben y bajan (asientos y exit_point ya en rig.json). La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — disparo realista del M242, 08/12/2026

- Hecha: JUG-224 (trazador desde la boca, fogonazo en cruz, humo de gases y polvo en el fluido, impacto HEI-T con destello y chispas).
- Pendiente del usuario: probar. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — detalles del humo y los cuerpos resueltos, 07/12/2026

- Hecha: JUG-223 (apartar sin borrar, quietos como obstáculo, huecos con el viento).
- Pendiente del usuario: mirar. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — fósforo más corto y humo que reacciona a cuerpos y al cañón, 07/12/2026

- Hechas: JUG-221 (fósforo 6–18 s por pedazo) y JUG-222 (obstáculos sólidos móviles en el fluido, estela, onda de boca, huecos en SmokeService).
- Pendiente del usuario: mirar. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — humo sin algodón ni almohada, 07/12/2026

- Hecha: JUG-220 (rulos de ruido turbulento, remolinos cerca del bote, fósforo blanco fibroso y más brillante).
- Pendiente del usuario: mirar granada y salva del Bradley. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — humo realista y fósforo blanco, 07/12/2026

- Hechas: JUG-218 (pluma de la granada según dibujos/humo.png, viento que gira) y JUG-219 (fósforo blanco del Bradley).
- Pendiente del usuario: mirar el humo de la granada y la salva del Bradley. Posible mejora: pedazos de fósforo más brillantes, humo de fósforo más blanco. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — limitaciones del Bradley resueltas, vainas y pantalla de humo, 07/12/2026

- Hechas: JUG-216 (colisión desde el modelo, vainas, humo M257/M76 y de motor, menos deriva) y JUG-217 (rutas que esquivan, formación, HUD compacto, Bradley en el juego principal). Teclas G/V cableadas en laboratorio y juego principal.
- Pendiente del usuario: probar el laboratorio y la partida. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — Bradley con controles de RTS y giro en marcha, 07/12/2026

- Hecha: JUG-215 (giro en marcha, VehicleDriver, VehicleGunner, laboratorio RTS).
- Pendiente del usuario: probar el laboratorio de vehículos. La suite completa la corre el usuario. Sin commits.
- Propuesto, sin confirmar: rutas que esquivan obstáculos, vehículos en el juego principal.

## Reanudación histórica — Bradley en el laboratorio de vehículos, 07/12/2026

- Hechos: JUG-210 (modelo), JUG-211 (suspensión, orugas que se cortan), JUG-214 (menos balanceo, M242, retroceso, vainas); sonido JUG-212 y JUG-213.
- Pendiente del usuario: manejar y disparar en el laboratorio de vehículos; correr la suite completa (el artista vio 38 fallos ajenos con otros agentes editando).
- Siguiente: lo que pida el usuario; luego los demás vehículos azules y después los rojos. Sin commits.

## Reanudación histórica — todas las ideas del laboratorio y las tres propuestas de sonido hechas, 03/12/2026

- Hechos: JUG-207 (revisión y edición en Biblioteca y Editor), JUG-208 (ecualizador, estirar, tono, espectro, calidad) y JUG-209 (firma por tirador, ráfagas, andanada 12/12).
- Pendiente de decidir: nada propuesto. Repetir probe_sound_load con la máquina libre.
- Pendiente del usuario: escuchar listen_sound_bursts.gd y probar las herramientas nuevas. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — Biblioteca, Papelera, variantes y probar en el juego hechos, 02/12/2026

- Hechos: JUG-205 (Biblioteca, «Guardar en…», arrastrar, A/B, Papelera) y JUG-206 (variantes automáticas, «Probar en el juego»).
- Propuesto al usuario, sin confirmar: firma por soldado, ráfagas que cortan la cola, tope de voces del Grad, resto de ideas de la lista.
- Pendiente del usuario: probar las páginas nuevas. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — editor de audio hecho, 02/12/2026

- Hecho: JUG-204 (editor de audio con «Cortar ráfaga en disparos»).
- Propuesto al usuario, sin confirmar: firma de sonido por soldado y ráfagas que cortan la cola anterior; tope de voces del Grad.
- Pendiente del usuario: probar el editor y cortar una ráfaga en variantes. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — cola grabada y lejana del usuario suenan, 02/12/2026

- Hecho: JUG-203 (cola grabada seca, lejana con alcance propio, impacto apagable en el laboratorio).
- Pendiente de decidir: tope de voces de la andanada del Grad; repetir probe_sound_load con la máquina descansada.
- Pendiente del usuario: volver a agregar far_01.ogg y escuchar cola y lejana. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — perilla «Eco» hecha, 02/12/2026

- Hecho: JUG-202 (el eco de cada sonido se puede quitar o ajustar).
- Pendiente de decidir: tope de voces para la andanada del Grad.
- Pendiente del usuario: probar la perilla Eco y las demos. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — esquinas, variación de volumen y laboratorio completo hechos, 02/12/2026

- Hechos: S-4c (JUG-200) y laboratorio con Ogg/MP3, andanada del Grad y versiones (JUG-201).
- Siguiente: lo que pida el usuario. Pendiente de decidir: tope de voces para la andanada del Grad.
- Pendiente del usuario: escuchar listen_sound_indoor.gd (partes 10–12) y probar el laboratorio. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — casas en el medio y laboratorio editable hechos, 01/12/2026

- Hechos: S-4b casas en el medio (JUG-198) y laboratorio con artillería, perillas, Guardar ficha y reemplazo de grabaciones (JUG-199).
- Siguiente: lo que pida el usuario. Ideas: sonido que dobla esquinas, variación de volumen por disparo, andanada completa del Grad en el laboratorio.
- Pendiente del usuario: escuchar listen_sound_indoor.gd y usar la página Ajustar con sus grabaciones. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — sonido hasta S-4 hecho, artillería más rápida, 01/12/2026

- Hechos: D434 (artillería 6–12 s) y S-4 sonido dentro de edificios (JUG-197).
- Siguiente: lo que pida el usuario. Opciones: perillas «Guardar ficha» y herramientas de archivos en el laboratorio; que el laboratorio haga sonar el disparo lejano y el silbido de S-3; paredes de otras casas entre la fuente y la cámara.
- Pendiente del usuario: escuchar tools/listen_sound_indoor.gd y probar F7. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — sonido hasta S-3 y laboratorio de sonido hechos, 01/12/2026

- Hechos: S-3 fuego indirecto con tiempo de vuelo (JUG-195) y S-1e laboratorio de sonido (JUG-196).
- Siguiente: lo que pida el usuario. Opciones: S-4 (sonido dentro de edificios), perillas «Guardar ficha» y herramientas de archivos en el laboratorio, que el laboratorio haga sonar el disparo lejano y el silbido de S-3.
- Pendiente del usuario: probar el laboratorio de sonido y la artillería con F7. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — sonido hasta S-2 (disparos) hecho, 01/12/2026

- Hechos: S-1c lejanía y eco (JUG-192), S-1d fichas y validador (JUG-193), S-2 disparos (JUG-194).
- Siguiente: según lo que diga el usuario al escuchar: S-1e (laboratorio de sonido en el modo DEV) o S-3 (disparo lejano, silbido, tiempo de vuelo de la artillería). Plan en docs/tareas/JUG-182.md.
- Pendiente del usuario: escuchar tools/listen_sound_shots.gd y un combate en el laboratorio; conseguir grabaciones reales. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — caminos sin tirón y sonido S-1b hechos; sigue el sonido, 01/12/2026

- Hechos: JUG-191 (explosiones sobre caminos) y JUG-190 (sonido S-1b, el usuario lo escuchó bien).
- En curso: S-1c (JUG-192), S-1d (JUG-193) y S-2 armas (JUG-194) con el agente ingeniero-audio; plan en docs/tareas/JUG-182.md.
- Pendiente del usuario: jugar con explosiones sobre caminos. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — rendimiento: creador, partida y dibujo de casas hechos, 01/12/2026

- Hechos: JUG-186 y JUG-188 (creador), JUG-187 en tres partes (partida: explosiones, heridas, cráteres) y JUG-189 (casas y objetos baratos de dibujar).
- Quedan medidos sin arreglar: salva de 6 obuses (~100 ms), primer cuadro tras mover la cámara, navegación de mapas de 256 m tras un cráter.
- Siguiente: lo que el usuario note al jugar; si no, sonido S-1b.
- Pendiente del usuario: probar el creador y la partida. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — rendimiento (prioridad del usuario), 01/12/2026

- Hechos: JUG-186 (el creador edita sin rehacer todos los objetos) y JUG-188 (las trincheras del creador no se rearman al colocar objetos).
- En curso: JUG-187, rendimiento de la partida (bombas en trincheras, combate, mapas con muchos objetos), con el agente ingeniero-rendimiento-simulacion.
- Después: dibujado de casas lejanas (sustituto por casa, agente desarrollador-graficos-godot); luego el sonido S-1b.
- Pendiente del usuario: probar el creador con muchos objetos y trincheras. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — sonido S-0 y S-1a hechos; creador con mapas de 1024 m, zoom lejano y calco, 01/12/2026

- JUG-185 (D421): «Ver todo el mapa» y página Calco (imagen de fondo para calcar mapas reales).
- Siguiente: S-1b del sonido (voces y prioridades); plan en docs/tareas/JUG-182.md.
- Posibles mejoras (no pedidas): versiones simplificadas de los objetos para la vista lejana; minimapa; 2048 m; arreglar el agotamiento de identificadores al colocar muchos objetos por script.
- Pendiente del usuario: escuchar S-1a; probar la escala, un mapa grande y el calco con una imagen real. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — sistema de sonido S-0 y S-1a hechos; interfaz con más espacio y mapas de 1024 m, 30/11/2026

- JUG-183 (D419): escala de interfaz suave (UiScaler). JUG-184 (D420): mapas de 512 y 1024 m con navegación por teselas.
- Siguiente: S-1b del sonido (voces y prioridades); plan en docs/tareas/JUG-182.md.
- Posibles mejoras (no pedidas): minimapa en el creador; 2048 m (pasto por cercanía, archivo comprimido, navegación lejana gruesa); teselas también en 256 m; rutas largas.
- Pendiente del usuario: escuchar S-1a; probar la escala y un mapa grande. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — sistema de sonido (doc 20): S-0 y S-1a hechos, 30/11/2026

- S-0 (JUG-181): menú del modo DEV con tema compartido; laboratorios en una solapa plegada.
- S-1a (JUG-182): núcleo del sonido (demora por distancia en el suelo, voces, buses), con sonidos de prueba.
- Siguiente: S-1b (voces y prioridades), después S-1c (lejanía y eco), S-1d (fichas, carpetas y validador) y S-1e (laboratorio de sonido con la interfaz de JUG-181). Plan completo en docs/tareas/JUG-182.md.
- Agentes: ingeniero-audio (sistema) y disenador-ux-ui (interfaces), por pedido del usuario.
- Pendiente del usuario: escuchar S-1a, probar el menú y el escalado, y conseguir sus grabaciones.
- C-13 y C-14 (campos y vegetación) quedan para después. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-12 hechas; trincheras JUG-176 a JUG-180, 30/11/2026

- JUG-180 (D406): los cascotes chicos (FragmentField) caen al fondo de la trinchera; antes se posaban a la altura del terreno. Ver docs/tareas/JUG-180.md.
- JUG-179 (D403–D405): trincheras fuera de casas, caminos, árboles y muros; barro solo en el fondo; tierra removida.
- Siguiente: C-13, campos de cultivo con surcos.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-180. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-12 hechas; trincheras JUG-176 a JUG-179, 30/11/2026

- JUG-179 (D403–D405): trincheras fuera de casas, caminos, árboles y muros (los escombros ya no flotan); barro solo en el fondo; el fondo levantado por una explosión es tierra removida. Ver docs/tareas/JUG-179.md.
- Siguiente: C-13, campos de cultivo con surcos.
- Posibles mejoras (no pedidas): aviso en el creador cuando una trinchera cruza un obstáculo; rampa en las puntas que deja el corte.
- Herramientas: tools/probe_rubble_trench.gd, tools/capture_trench_obstacles.gd, tools/probe_trench_roof.gd, tools/profile_trench_blast.gd.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-179. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-12 hechas; trincheras JUG-176 a JUG-178, 30/11/2026

- JUG-178 (D398–D402): sin techo invisible, y resueltas las limitaciones de JUG-177. Ver docs/tareas/JUG-178.md.
- Siguiente: C-13, campos de cultivo con surcos.
- Posibles mejoras (no pedidas):
  - bajar el costo de los recortes al cargar (otro hilo, o menos recortes uniendo tiras);
  - lluvia que mueva TrenchService.set_water.
- Herramientas: tools/probe_trench_roof.gd y tools/profile_trench_blast.gd.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-178. La suite completa la corre el usuario. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-12 hechas; trincheras JUG-176 y JUG-177, 30/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-12. Pedidos sobre trincheras:
  - JUG-176 (D387–D391): a pala, con curvas y uniones continuas;
  - JUG-177 (D392–D397): barro con charcos, paredes y uniones curvas, bombas sin trabas.
- Siguiente: C-13, campos de cultivo con surcos: girasol, trigo, rastrojo, tierra arada.
- Posibles mejoras de trincheras (no pedidas): puntas irregulares, agua que sube con la lluvia, bajar los 14 ms de aplicar la superficie (colisión en otro hilo), refugios cubiertos.
- Herramienta de medición: tools/profile_trench_blast.gd.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-177; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-12 hechas y C-12 arreglada (JUG-176), 30/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-12; JUG-176 (D387–D391) arregló las limitaciones de C-12 a pedido del usuario: curvas y uniones continuas, trincheras cavadas a pala, ancho y hondura, hueco visible en el creador, salir trepando y pozos sin rampa.
- Siguiente: C-13, campos de cultivo con surcos: girasol, trigo, rastrojo, tierra arada.
- Posibles mejoras de trincheras (no pedidas): puntas menos rectas, refugios cubiertos, animación propia de trepar, más posiciones.
- Árboles con modelo: el usuario los dejó para después.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-176; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-12 hechas, 30/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-12 (C-12: JUG-175, D383–D386; la trinchera se traza con la herramienta de caminos).
- Siguiente: C-13, campos de cultivo con surcos: girasol, trigo, rastrojo, tierra arada.
- Posibles mejoras de C-12 (no pedidas): ver el hueco de la trinchera en el creador, salir del pozo trepando, refugios cubiertos, más posiciones.
- Árboles con modelo: el usuario los dejó para después.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-175; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-11 hechas, 29/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-11 (C-11: JUG-174, D380–D382).
- Siguiente: C-12, trincheras en el creador, pozos de tirador y posiciones preparadas (resto de WB-6). Las trincheras de la partida ya existen (TrenchService).
- Posibles mejoras de C-11 (no pedidas): restos de alambrada cortada, animación de cruce, minas sin marcar o quitadas por zapadores.
- Árboles con modelo: el usuario los dejó para después.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-174; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-10 hechas; pedidos aparte JUG-167 a JUG-173, 27/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-10. JUG-173 arregló las limitaciones de JUG-168 a JUG-172 y dejó los tejados ocultos a elección del jugador (R, D370).
- Siguiente: C-11 obstáculos (alambrada, dientes de dragón, campos minados marcados). Un obstáculo de mampostería u hormigón puede ir con `PropStructures` + `SurfacePatterns`.
- Árboles con modelo y destrucción: el usuario los dejó para después.
- Posibles mejoras (no pedidas): baranda o techo en la terraza de la casa en L; granadas en casas con un `blast_z` propio.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-173; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-10 hechas; pedidos aparte JUG-167 a JUG-172, 27/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-10. Pedidos aparte hechos: objetos sueltos destructibles (D364), pedazos de vallas (D365), bodega chica (D366), cocina de verano y cobertizo (D367), modelos con variantes de muros, vallas de ladrillo, bloques, sacos, cajas y pozos (D368), tipos de casa nuevos (D369).
- Siguiente: C-11 obstáculos (alambrada, dientes de dragón, campos minados marcados). Un obstáculo de mampostería u hormigón puede ir con `PropStructures` (grafo dormido en su cuerpo); uno liviano, con una regla `splinter` de FieldProps.
- Árboles con modelo y destrucción: el usuario los dejó para después.
- Posibles mejoras (no pedidas): control de variante en el creador; tejado a una agua del cobertizo; plantas en L; tipos de casa de dos plantas.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-172; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-10 hechas; objetos sueltos destructibles (JUG-167), 27/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-10 (D348–D363). Pedido aparte hecho: vallas, portones y adornos destructibles con física (D364, `game/destruction/field_props.gd`).
- Siguiente: C-11 obstáculos (alambrada, dientes de dragón, campos minados marcados; cada uno suelto). Los obstáculos nuevos deberían registrarse en `FieldProps.kind_of` (regla por material).
- Posibles mejoras de JUG-167 (no pedidas): romper vallas con balas o con vehículos, agujeros parciales, guardar los objetos rotos con el campo.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-167; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-10 hechas (parcela completa JUG-165, cobertura JUG-166), 27/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-10 (D348–D363), con caminos (D359, D360), parcela (D361, D362) y cobertura (D363).
- Siguiente: C-11 obstáculos (alambrada, dientes de dragón, campos minados marcados; cada uno suelto). Con C-18 (río): regla «cerca del agua» del pintado automático. Que las casas sigan al terraplén: fuera por pedido del usuario.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-166 (en especial un portón cerrado cruzado por soldados en una partida); la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-9 hechas (C-9: parcela, JUG-164), 27/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-9 (D348–D361), con caminos (D359, D360) y parcela (D361).
- Siguiente: C-10 mapa de cobertura. Opcionales de C-9 no hechos: calle con casas, pintado de patio y huerta. Con C-18 (río): regla «cerca del agua» del pintado automático. Que las casas sigan al terraplén: fuera por pedido del usuario.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-164; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — herramientas de autor C (D347), C-1 a C-8 hechas y caminos (JUG-162, JUG-163), 27/11/2026

- Plan: las 19 herramientas aprobadas (doc 18; condiciones en D347). Hechas C-1 a C-8 (D348–D358). Caminos: terraplén, nodos y uniones (D359) y el arreglo de sus limitaciones: puentes, cruces en X, retoques sobre la obra, banquina del codo, rapidez (D360).
- Siguiente: C-9 terreno con casa (rectángulo con valla, casa, portón y anexos alineados; calle con casas opcional); luego C-10 mapa de cobertura. Con C-18 (río): regla «cerca del agua» del pintado automático. Las casas que sigan al terraplén: fuera por pedido del usuario.
- Pendiente aparte: que el usuario vea JUG-136 a JUG-163; la suite completa la corre el usuario; D después de C. Sin commits.

## Reanudación histórica — capas guardadas, borrador y cubo (JUG-151, D345, D346), 27/11/2026

- Hecho y verificado: limitaciones de JUG-150 (historial al probar, Tab), A (capas en el formato v2) y B (borrador de cosas, borrar suelo, cubo). 94/0 en las suites relacionadas; recorrido y capturas en logs/jug151.
- Pendiente: conversar con el usuario las herramientas de C (ideas propuestas en la respuesta del 27/11) y elegir incremento; D (sonido, zonas, pruebas) después; que el usuario vea JUG-136 a JUG-151; suite completa no corrida desde JUG-136; trincheras en el creador (WB-6). Sin commits.
- Archivos: ver ESTADO («Punto de reanudación»). Copias previas al cambio en el scratchpad de la sesión (no durables).

## Reanudación histórica — HUD nuevo del creador de mapas (JUG-150, D344), 27/11/2026

- Hecho: HUD con barra superior, páginas de herramientas, Capas por tipo (ver/bloquear), inspector, Historial y barra de estado; ME-32; recorrido y capturas a 1440×900 y 1280×720; suites relacionadas 92/0.
- Pendiente: incrementos A (capas guardadas en el formato), B (borrador y cubo), C, D (sonido, zonas, pruebas); que el usuario vea JUG-136 a JUG-150; suite completa no corrida desde JUG-136; trincheras en el creador (WB-6). Sin commits.

## Reanudación histórica — banquina de tierra con pasto 3D, piedras y cunetas (JUG-149, D343), 27/11/2026

- Hecho: banquina de tierra con relieve, pasto 3D y piedras; cunetas; banquina en la tierra; armado más rápido (height_at en línea, pasto diferido); test_roads 15/0 (con las suites relacionadas 80/0).
- Pendiente: que el usuario vea JUG-136 a JUG-149; suite completa no corrida desde JUG-136; resto de WB-6 (trincheras en el creador). Sin commits.

## Reanudación histórica — bordes, banquina y texturas de los caminos (JUG-148, D342), 27/11/2026

- Hecho: borde irregular, banquina, texturas por camino, camino elegido con deshacer; test_roads 13/0 (con las suites relacionadas 78/0).
- Pendiente: que el usuario vea JUG-136 a JUG-148; suite completa no corrida desde JUG-136; resto de WB-6 (trincheras en el creador). Sin commits.

## Reanudación histórica — limitaciones de los caminos resueltas (JUG-147, D341), 27/11/2026

- Hecho: cruces, línea cortada, aplanado, curvas sin pliegues, granadas, trozos con colisión, tramos y reconstrucción parcial, arrastre liviano; test_roads RD-01…10 (11/0).
- Pendiente: que el usuario vea JUG-136 a JUG-147; suite completa no corrida desde JUG-136; resto de WB-6 (trincheras en el creador). Sin commits.

## Reanudación histórica — caminos y asfalto que se rompe (JUG-145/146, D339/D340), 27/11/2026

- Hecho: herramienta «Camino» con curvas a medida; asfalto elevado con bisel y colisión; tierra con huellas; rotura de la carpeta con los cráteres; test_roads (RD-01…05).
- Pendiente: que el usuario vea JUG-136 a JUG-146; suite completa no corrida desde JUG-136; resto de WB-6 (trincheras en el creador). Vegetación: el usuario va a bajar árboles a assets/vegetation. Sin commits.

## Reanudación histórica — suelos procedurales y suelo más barato (JUG-144, D338), 27/11/2026

- Hecho: 10 suelos procedurales, shader más barato (vista RTS 3,20 → 0,50 ms), mipmaps en las descargadas, giro por capa, ME-31.
- Pendiente: que el usuario vea JUG-136 a JUG-144; suite completa no corrida desde JUG-136; WB-6 en el plan. Vegetación: el usuario va a bajar árboles de Megascans/Poly Haven a assets/vegetation. Sin commits.

## Reanudación histórica — límite de profundidad de los cráteres (JUG-143, D337), 26/11/2026

- Hecho: el límite de 2,5 m se mide desde el suelo original aunque se guarde el campo; CR-07. Cráteres terminados.
- Pendiente: que el usuario vea JUG-136 a JUG-143; suite completa no corrida desde JUG-136; elegir lo siguiente (WB-6 en el plan). Sin commits.

## Reanudación histórica — cráteres con barro más grande y relieve irregular (JUG-142, D336), 26/11/2026

- Hecho: barro cada 6 m con segunda escala; cráter irregular (contorno, labio, bultos) por semilla del punto; CR-06; capture_craters sin humo.
- Pendiente: que el usuario vea JUG-136 a JUG-142; suite completa no corrida desde JUG-136. Sin commits.

## Reanudación histórica — final del humo de granada como el de las explosiones (JUG-141, D335), 26/11/2026

- Hecho: núcleo con coliflor en una dirección, final deshilachado al estilo de las explosiones, sin algodones.
- Pendiente: que el usuario vea JUG-136 a JUG-141; suite completa no corrida desde JUG-136. Sin commits.

## Reanudación histórica — humo de granada bajo, de 20 m, y rendimiento (JUG-140, D334), 26/11/2026

- Hecho: humo pesado en capa baja, alcance de 20 m con difuminado desde 15 m (simulación y caja que tapa la vista), bote viento abajo, `contains` arreglado (un volumen por zona); SG-03.
- Pendiente: que el usuario vea JUG-136 a JUG-140; suite completa no corrida desde JUG-136. Sin commits.

## Reanudación histórica — humo de granada denso y de coliflor (JUG-139, D333), 26/11/2026

- Hecho: humo blanco denso (poco viento, sin ráfagas, sin peso, lo fino se deshace), bultos de coliflor en el dibujo, caja que tapa la vista estirada con el viento, «Granada de humo» en el disparo de prueba; SG-02 y WD-09.
- Pendiente: que el usuario vea JUG-136 a JUG-139; suite completa no corrida desde JUG-136. Sin commits.
- Después de editar `smoke_fluid.glsl`, reimportar (`--import`); si no, se sigue usando el compilado viejo.

## Reanudación histórica — granada de humo volumétrica (JUG-138, D332), 26/11/2026

- Hecho: bote de humo blanco en el fluido (`add_smoke_source`), `SmokeService.visual_sink`, `tint.a` = parte blanca; SG-01; herramienta de capturas.
- Pendiente: que el usuario vea JUG-136, JUG-137 y JUG-138; suite completa no corrida desde JUG-136. Sin commits.

## Reanudación histórica — impactos de la tierra que cae (JUG-137, D331), 26/11/2026

- Hecho: EjectaImpacts (pedazos invisibles, solo golpes con polvo del color del suelo); BE-06.
- Pendiente: que el usuario vea JUG-136 y JUG-137; suite completa no corrida tras JUG-137 (a pedido). Sin commits.

## Reanudación histórica — polvo del color del suelo y rejilla fina (JUG-136, D330), 26/11/2026

- Hecho: textura `tint` del color del polvo; GroundDust; rejilla fina opcional (J); suelos pintados en el laboratorio de explosiones.
- Pendiente: que el usuario lo vea y decida si quiere la rejilla fina por defecto. Sin commits.

## Reanudación histórica — trocitos en GPU (JUG-135, D329), 26/11/2026

- Hecho: EjectaStreaks movidos por la GPU, agenda de choques; SolidField.region_is_empty; cola de inyecciones en un arreglo.
- Aprobado por el usuario en el juego (26/11). Sin commits.

## Reanudación histórica — explosiones más rápidas (JUG-134, D328), 26/11/2026

- Hecho: eliminado el 152 experimental; chorros con reloj acelerado al salir (`JET_WARP`).
- Suite completa 2155/0 (logs/jug134/full_tests.log). Pendiente: que el usuario lo vea. Sin commits.

## Reanudación histórica — 152 mm experimental y neblina barata (JUG-133, D327), 26/11/2026

- Hecho: `explosive_artillery_152_exp.tres` con tierra fina que cae (`visual_falling_earth`); neblina barata.
- Pendiente: que el usuario vea el experimental; seguir ajustando sobre él (no tocar las aprobadas); correr la suite completa. Sin commits.

## Reanudación histórica — destello con sombras, falda y terrones (JUG-132, D326), 24/11/2026

- Hecho: 2, 4 y 6 de la lista de realismo.
- Pendiente: que el usuario lo vea; 7 (polvo del color del suelo), 8 (rejilla fina), 9 (distorsión por calor), 10 (sonido, decisión aparte); correr la suite completa. Sin commits.

## Reanudación histórica — sombra de la nube con degradé (JUG-131, D325), 24/11/2026

- Hecho: luz de toda la columna; sombra en el suelo por multiplicación con degradé (`shadow_from` 0,45, `shadow_full` 0,08, `max_darkness` 0,62).
- Pendiente: que el usuario lo vea; destello con sombras, falda de polvo rápida, terrones grandes; correr la suite completa. Sin commits.

## Reanudación histórica — sombra de la nube uniforme (JUG-130, D324), 24/11/2026

- Hecho: sombra sin puntitos y sin sombra del polvo que queda (`min_extinction` 0,9).
- Pendiente: que el usuario lo vea; destello con sombras, falda de polvo rápida, terrones grandes; correr la suite completa. Sin commits.

## Reanudación histórica — sombra de la nube, esquirlas y tierra lanzada (JUG-129, D323), 24/11/2026

- Hecho: mejoras 1, 3 y 5 de la lista de realismo.
- Pendiente: que el usuario lo vea; siguientes de la lista: 2 (destello con sombras), 4 (falda de polvo rápida), 6 (terrones grandes), luego 7–10. Paso 5 (vista) y granadas de humo. Correr la suite completa. Sin commits.

## Reanudación histórica — fuego dentro de la explosión (JUG-128, D322), 23/11/2026

- Hecho: fuego interior (temperatura > 1), resplandor en el polvo, inyección en lote. Primer intento con lenguas sueltas rechazado y quitado.
- Pendiente: que el usuario lo vea; si no gusta, `SmokeFluid.fire_enabled = false`. Medir rendimiento. Paso 5 (vista); granadas de humo; impactos de bala. Sin commits.

## Reanudación histórica — granadas, 82 mm y humo (JUG-127, D321), 23/11/2026

- Hecho: tamaños de granadas y 82 mm, hasta 10 volúmenes de humo, lo grueso se diluye antes.
- Pendiente: que el usuario lo vea; paso 5 (vista); granadas de humo; impactos de bala. WB-6/7/8 en pausa. Sin commits.

## Reanudación histórica — tamaño de las explosiones (JUG-126, D320), 23/11/2026

- Hecho: tamaño visual separado del daño (`visual_charge_kg`, `visual_spread`); 120 como el 152 anterior, 152 más ancho.
- Pendiente: que el usuario lo vea; paso 5 (vista); granadas de humo; impactos de bala. WB-6/7/8 en pausa. Sin commits.

## Reanudación histórica — rendimiento del humo (JUG-125, D319), 23/11/2026

- Hecho: medido y arreglado. El gas viejo en la CPU ya no corre con humo volumétrico; el dibujo por rayos es más barato con el mismo aspecto.
- Pendiente: que el usuario lo pruebe; paso 5 (vista; no apoyarse en GasService); granadas de humo; impactos de bala. Si hace falta más rendimiento: humo a media resolución.
- Medir con `tools/profile_smoke.gd -- three wait 5` (con ventana).
- Si se retoca el .glsl: reimportar. WB-6/7/8 en pausa. Sin commits.

## Reanudación histórica — humo que queda, hollín y tierra, sin onda (JUG-124, D318), 23/11/2026

- Hecho: volumen más grande corrido al viento con borde suave, humo que dura y deriva, hollín y tierra variada, onda dibujada borrada, copiado de lo sólido repartido.
- Pendiente: que el usuario lo vea; paso 5 (vista); granadas de humo; paso 6 (varias explosiones, GPU modestas, conservar masa); impactos de bala.
- Si se retoca el .glsl: reimportar (`--headless --path . --import`).
- WB-6/7/8 en pausa. Sin commits.

## Reanudación histórica — humo volumétrico en la GPU (JUG-123, D317), 23/11/2026

- Hecho: el humo y el polvo de las explosiones son un fluido 3D en la GPU dibujado por rayos (reemplaza las bocanadas planas que el usuario rechazó). Trocitos estirados conservados.
- Pendiente: que el usuario lo vea; paso 5 (vista); granadas de humo; paso 6 (varias explosiones, cámara dentro, GPU modestas); impactos de bala.
- Si se retoca el .glsl: reimportar (`--headless --path . --import`), si no Godot usa el compilado viejo.
- WB-6/7/8 en pausa. Sin commits.

## Reanudación histórica — aspecto de la tierra y del humo (JUG-122, D316), 23/11/2026

- Hecho: pasos 1–4 de D314. Chorros de tierra, trocitos estirados, humo iluminado, carteles que no asoman tras paredes.
- Siguiente: paso 5 (el gas reemplaza las cajas de SmokeService para la vista; granadas de humo), paso 6 (medir y repartir el coste). Después, impactos de bala.
- WB-6/7/8 en pausa (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — gas de las explosiones (JUG-121, D315), 23/11/2026

- Hecho: pasos 1–3 de D314. GasService (presión, flotación, viento, choques) y GasView.
- Siguiente: JUG-122 (aspecto de la tierra y del humo), sustituir las cajas de SmokeService por el gas (paso 5), medir y repartir el coste (paso 6).
- WB-6/7/8 en pausa (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — explosiones con física (JUG-120, D314), 23/11/2026

- Hecho: pasos 1–2 de D314. SolidField, BlastWave, DustPuffs, ExplosionEffect nuevo, sacudida de cámara, «Laboratorio de explosiones» (U: cámara lenta).
- Siguiente: JUG-121 (gas por partículas con presión: llenar la habitación y salir por los huecos), JUG-122 (tierra lanzada y humo dibujado), sustituir SmokeService, medir.
- WB-6/7/8 en pausa (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — soldados que cavan y trincheras borradas por bombas (JUG-119, D311, D312), 22/11/2026

- Hecho: TrenchDigging (D313: cava uno solo en 3–5 s, los demás de guardia en la cobertura), etapas de 0,3 m, banda planeada, Supr cancela/borra, desgaste y desaparición de tiras con cráter de tierra removida, guardar/cargar.
- Suite completa: 2147/0 (logs/jug119/full_tests.log).
- Siguiente: WB-6 (caminos; trincheras puestas en el editor). Después WB-7, WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — limitaciones de las trincheras y barro (JUG-118, D310), 22/11/2026

- Hecho: talud, parapeto, coberturas, cruces, Supr para borrar, guardar/cargar probado, barro en trincheras y cráteres.
- Suite completa: 2138/0 (logs/jug118/full_tests.log).
- Siguiente: JUG-119, los soldados cavan (sustituye `dig_all` de `MapLab._on_trench_planned`). Después WB-6/7/8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — trincheras (JUG-117, D309), 19/11/2026

- Hecho: Trench (datos), TrenchService (geometría, recorte, derrumbe), TrenchPlanner (T: trazar), proyectil de 155 mm, Soldier._fall mientras anda.
- Suite completa: 2133/0 (logs/jug117/full_tests.log).
- Siguiente: JUG-118, los soldados cavan (sustituye `dig_all` de `MapLab._on_trench_planned` por una orden de cavar con reservas por tira). Luego la trinchera como cobertura en CoverService. Después WB-6/7/8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — apartarse de lo que cae y F8-4 (JUG-115/116, D307/D308), 19/11/2026

- Hecho: DebrisEvasion (JUG-115); brechas como portales, coberturas de paredes rotas y escombro, rutas (JUG-116).
- Suite completa: 2127/0 (logs/jug116/full_tests2.log).
- Siguiente: WB-6, WB-7, WB-8 (WB-5 dudoso: preguntar). Posible: navmesh por teselas; ver casas rotas guardadas en el editor.
- Sin commits.

## Reanudación histórica — escombro que hiere y limitaciones de JUG-113 (JUG-114, D306), 19/11/2026

- Hecho: F8-3 (escombro que hiere), cascote que resbala por las paredes, quiebre irregular del techo (`docs/tareas/JUG-114.md`).
- Siguiente: F8-4 (coberturas y brechas como portales).
- Pendiente posible: ver las casas rotas y los escombros guardados también en el editor; que la IA esquive lo que cae.
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — paredes colgadas y techo que se quiebra (JUG-113, D305), 19/11/2026

- Hecho: uniones según su dirección, paredes sin apoyo que no cuelgan de lado, techo que se quiebra con lo que cuelga (`docs/tareas/JUG-113.md`).
- Siguiente: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
- Pendiente posible: ver las casas rotas y los escombros guardados también en el editor.
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — gravedad en piezas y adornos, sin ruinas, campo guardado (JUG-111/112, D301–D304), 19/11/2026

- Hecho: trozos sueltos y marcos de ventana caen; ruinas fuera del editor; «Guardar el campo en el mapa» (`docs/tareas/JUG-111.md`, `docs/tareas/JUG-112.md`).
- Siguiente: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
- Pendiente posible: ver las casas rotas y los escombros guardados también en el editor.
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — escombros que flotaban (JUG-110, D300), 19/11/2026

- Hecho: nada se queda en el aire; revisión de apoyo tras cada desaparición (`docs/tareas/JUG-110.md`).
- Siguiente: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — tejado inclinado, muebles/puertas que caen y rendimiento (JUG-109, D299), 19/11/2026

- Hecho: tejado inclinado por paneles, cabios y cumbrera en el grafo; HouseProps (muebles, escaleras, escalones, barandillas y puertas); rendimiento (RubbleField, capas 16 y 32, límites, horneado espaciado, Building sin recorrido cuadrático). Detalle en `docs/tareas/JUG-109.md`.
- Siguiente: F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — casas comunes destructibles (JUG-108, D298), 19/11/2026

- Hecho: cascotes que chocan; casas del mapa destructibles con piezas dormidas (`docs/tareas/JUG-108.md`).
- Siguiente: tejado inclinado por paños; luego F8-3 (escombro que hiere) y F8-4 (coberturas y brechas como portales).
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — daño fino y fragmentos (JUG-107, D297), 19/11/2026

- Hecho: granadas sin daño a edificios (marca y hoyo leve), daño por celdas, fragmentos, trozos y polvo (`docs/tareas/JUG-107.md`).
- Siguiente: que la casa real (HouseBuilder) se rompa con el grafo y las celdas; luego F8-3 y F8-4.
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — casas destructibles, F8-1 (JUG-106, D296), 19/11/2026

- Hecho: laboratorio de destrucción con grafo estructural, cargas y escombros (`docs/tareas/JUG-106.md`); cráteres con manchas fundidas (JUG-105).
- Siguiente: que la casa real (HouseBuilder) se rompa con el grafo (sus paredes, forjados y tejado como piezas), y luego F8-2 (daño por celdas), F8-3 (escombro que hiere, polvo) y F8-4 (coberturas, brechas como portales).
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — cráteres físicos de las explosiones (JUG-105, D295), 19/11/2026

- Hecho: cráteres en el terreno de los mapas (ver `docs/tareas/JUG-105.md`).
- Siguiente: F8-1, laboratorio de una casa con grafo estructural y cargas (doc 17 §3.1 y §5).
- Después de F8: WB-6, WB-7 y WB-8 (WB-5 dudoso: preguntar).
- Sin commits.

## Reanudación histórica — se puede probar el mapa tras cavar junto a una casa (JUG-104, D294), 19/11/2026

- Hecho: el desnivel junto a una casa ya no impide «Probar» (ver `docs/tareas/JUG-104.md`); antes, JUG-103 (congelamiento al pintar).
- Falta de JUG-102: que el usuario apruebe el aspecto y pruebe los ejes con el ratón. Después, WB-5.
- Sin commits.

## Reanudación histórica — arreglo del congelamiento al pintar junto a casas (JUG-103, D293), 19/11/2026

- Hecho: el editor ya no se congela al subir o bajar el terreno junto a una casa (ver `docs/tareas/JUG-103.md`).
- Falta de JUG-102: que el usuario apruebe el aspecto y pruebe los ejes con el ratón. Después, WB-5.
- Sin commits.

## Reanudación histórica — terreno independiente, ejes, bodega enterrada, dañadas y ruinas (JUG-102, D291–D292), 18/11/2026

- Hecho: lo pedido el 18/11 (ver ESTADO, doc 19 §4 y `docs/tareas/JUG-102.md`).
- Falta: que el usuario apruebe el aspecto (capturas en `logs/jug102/captures`) y pruebe los ejes con el ratón.
- Siguiente: WB-5 (zonas y objetivos), o lo que pida tras revisar.
- Sin commits.

## Reanudación histórica — valla en línea, dos plantas, bodega y ruinas (JUG-101, D290), 18/11/2026

- Hecho: lo pedido el 18/11 (ver ESTADO, doc 19 §4 y `docs/tareas/JUG-101.md`).
- Falta: que el usuario apruebe el aspecto (capturas en `logs/jug101/captures`).
- Siguiente: WB-5 (zonas y objetivos), o una herramienta de parcela si la pide.
- Depurar la partida del editor: `ME_DEBUG=1` en el entorno imprime los avisos de la partida en ME-21/23/24/26.
- Sin commits.

## Reanudación histórica — casas ucranianas y puertas del mapa (JUG-099/100, D288/D289), 18/11/2026

- Hecho: arreglo de las puertas en la partida de mapas, casas rurales ucranianas y objetos de pueblo (ver ESTADO y doc 19).
- Falta: que el usuario apruebe el aspecto (capturas en `logs/jug100/captures`).
- Siguiente: WB-5 (zonas y objetivos), o lo que pida tras ver las casas.
- Sin commits.

## Reanudación histórica — WB-3 y WB-4 hechas (JUG-096…098, D285–D287), 18/11/2026

- Hecho: casas con texturas de pared y suelo, pintura de suelo y pasto alto (ver ESTADO).
- Siguiente: WB-5 (zonas y objetivos).
- Cuando el usuario baje modelos a `assets/vegetation`: cambiar las matas de `MapGrass` por ellos y dispersar árboles con pincel. Revisar antes su `ORIGEN.txt`.
- Sin commits.

## Reanudación histórica — WB-2 hecha (JUG-095, D284), 18/11/2026

- Hecho: objetos en el creador de mapas (ver ESTADO); carpetas `assets/terrain` y `assets/vegetation`, listas para que el usuario descargue texturas y modelos.
- Siguiente: WB-3, casas. Consultar a `ingeniero-destruccion` sobre el modelo de datos del edificio destructible antes de fijar el formato.
- WB-4 usará lo que el usuario haya bajado a esas carpetas. Revisar `ORIGEN.txt` y las licencias antes de usar cada recurso.

## Reanudación histórica — WB-1 hecha (JUG-094, D283), 18/11/2026

- Hecho: creador de mapas con terreno, apariciones, deshacer/rehacer, guardar/cargar y «Probar» (ver ESTADO).
- Siguiente: WB-2, paleta de objetos. Usar `ingeniero-herramientas-mapas` para el editor y `disenador-mapas-tacticos` para mapas de prueba de la IA.
- Agentes nuevos (`ingeniero-destruccion`, `ingeniero-herramientas-mapas`, `disenador-mapas-tacticos`, `ingeniero-pruebas`): creados en `.claude/agents/`. Se pueden invocar desde la próxima sesión.

## Reanudación histórica — investigación de destrucción hecha (doc 17); siguiente, organizar agentes y creador de mapas (D282), 18/11/2026

- **Pedido del usuario (18/11):**
  1. organizarse: qué agentes faltan y qué deben saber;
  2. investigar si se puede hacer destrucción como Defilade o más realista, con casas, mapa y vegetación que siente la onda;
  3. **después**, el creador de mapas estilo WorldBuilder de CoH o Call to Arms (D282).
- **Hecho:**
  - investigación en `docs/17-destruccion-realista-investigacion.md`;
  - propuesta de agentes en la respuesta al usuario, pendiente de su visto bueno para crearlos en `.claude/agents/`.
- **Siguiente:**
  - crear los agentes que apruebe;
  - diseñar el creador de mapas (fase WB), fijando antes el modelo de datos del edificio destructible.
- Sin commits.

## Reanudación histórica — JUG-093 hecha (D281), 18/11/2026

- Defensa de la casa más segura: ventanas primero, sin embudo fatal.
- Suite completa: `logs/jug093/full1.log`, 2072 comprobaciones, 0 fallos.
- Nada a medias. Falta la prueba del usuario. Sin commits.

## Reanudación histórica — F6 completa (JUG-084…092, D271–D280), 18/11/2026

- Hecho todo el pedido del usuario: ceder el paso, asaltos más fluidos y F6-1…F6-8.
- Suite completa final: `logs/jug088/full5.log`, 2067 comprobaciones, 0 fallos.
- No queda trabajo a medias ni interruptores de depuración (`DEBUG-F6` eliminados).
- Falta la prueba del usuario de JUG-059…092; después, elegir el siguiente hito.
- Sin commits.

## Reanudación histórica — JUG-084…087 hechas (D271–D274); F6-3 sin empezar, 18/11/2026

- Hechas:
  - **JUG-084:** ceder el paso, con la regla nueva: quien vuelve tras apartarse no hace apartarse a otro.
  - **JUG-085:** la agresiva lanza granada solo si sospecha.
  - **JUG-086 (F6-1):** UtilityDecision y vista F10.
  - **JUG-087 (F6-2):** ThreatMap y vista F11.
- Suite completa anterior (`logs/jug085/full1.log`): 5 fallos, ya corregidos por separado:
  - SC-01/ST-01: el ping-pong al ceder el paso; `logs/jug085/sc2.log` da 26/26;
  - BE-04: ahora con ruido en las dos habitaciones; `logs/jug086/tm1.log` da 20/20.
- Suite completa final (`logs/jug086/full1.log`): 2046 comprobaciones, 0 fallos. ESTADO, al día.
- Siguiente, **F6-3 (rutas de flanqueo)**, idea:
  - `FlankRouter`: ruta directa más desvíos por puntos laterales (±0,3 y ±0,6 de la distancia, en el punto medio).
  - Coste = longitud + 3 × longitud expuesta, con el peligro de `ThreatMap` muestreado cada 2 m. Desvío máximo: 2,2 veces la ruta directa.
  - Se aplica a la marcha sigilosa (Ctrl+Mayús) y a un `FLANK_PARAMETER`, metiendo los puntos con un `Locomotion.add_waypoints` nuevo después de `depart`, en `CommandDispatcher._apply_move`.
  - Prueba: en `lab_cover`, poner una amenaza en la memoria tapada por TallWall; falta leer las posiciones de las paredes en `tests/fixtures/labs/lab_cover.tscn`.
- Después: F6-4, F6-5, F6-6 y F6-8.

## Reanudación histórica — JUG-079 a JUG-083 hechas (D266–D270); suite completa sin fallos, 18/11/2026

- **Pedido del usuario (18/11):** pendientes menores, asalto a la escalera, repliegue de defensores, oído realista y disparo a través de paredes finas al oír. Todo implementado, con sus pruebas propias pasando (tarjetas JUG-079…083).
- **Suite completa final (`logs/jug083/full2.log`):** 2031 comprobaciones, 0 fallos.
- **Abierto:** el atasco de la escalera de la casa 7 (agresiva) no es determinista. Se arreglaron `off_stairs_spot` y la cesión de paso entre dos que andan. Queda posible que dos soldados sin orden, parados en la escalera, no dejen pasar a un tercero. El grupo de suites que lo reproducía: `-- --suite stairs_clearing,procedural_clearing,house_defense,stairs_assault,split_clearing,two_storey`.
- **Falta:** la prueba del usuario de JUG-059 a JUG-083.
- Sin commits.

## Reanudación histórica — JUG-079 y JUG-080 hechas (D266, D267), 18/11/2026

- **Pedido del usuario (18/11):** arreglar los pendientes menores y luego, en orden: asalto a la escalera, repliegue de los defensores y disparo a través de paredes finas al oír. Antes de esto último, un oído realista: que no sea un wallhack ni un aimbot, y que no se oiga a quien camina despacio.
- **Hecho:**
  - JUG-079 (D266): pendientes menores; suite completa con 0 fallos (`docs/tareas/JUG-079.md`).
  - JUG-080 (D267): granada por la escalera en la agresiva y reacción a una escalera defendida; SA-01…03 (`docs/tareas/JUG-080.md`).
- **Siguiente:**
  - JUG-081: repliegue de los defensores entre habitaciones y plantas.
  - JUG-082: oído realista:
    - pasos según la velocidad (despacio, nada) y las superficies;
    - las paredes y los suelos atenúan;
    - zonas con altura;
    - girarse hacia los disparos recibidos (la primera versión, FireReaction, se retiró sin verificar);
    - que la cobertura del rescate tenga en cuenta tiradores de arriba.
  - JUG-083: disparo a través de paredes finas al oír (sobre las zonas de JUG-082, nunca sobre la posición real).
- **Falta:** la prueba del usuario de JUG-059 a JUG-080.
- Sin commits.

## Reanudación histórica — JUG-078 hecha (D265), 17/11/2026

- **Hecho:** tras la entrada del menú de la casa la defienden solos. Vigilan las puertas a la calle, las ventanas y la escalera solo si nadie defiende abajo; nunca puertas interiores. Escaleras libres y granadas más seguras (`docs/tareas/JUG-078.md`).
- **Siguiente (F6-7):** lo que diga el usuario tras probar; candidatos: repliegue entre habitaciones, asalto a una escalera defendida, disparo a través de paredes.
- **Abierto (de antes):** física del ragdoll según el orden de las suites (ART2-04, ART6-03, DMG-01).
- **Falta:** la prueba del usuario de JUG-059 a JUG-078.
- Sin commits.

## Reanudación histórica — JUG-077 hecha (D264), 14/11/2026

- **Hecho:** «Defender la casa» (F6-7, primer incremento): defensores repartidos por las habitaciones de cualquier casa, cada uno vigilando una entrada; los azules despejan contra ellos (`docs/tareas/JUG-077.md`). Arranque → «Casa generada (JUG-074)»; G: dos rojos más defienden la casa.
- **Siguiente (F6-7):** repliegue de habitación en habitación y disparo a través de paredes finas al oír; que los azules no suban una escalera dominada sin granada o apoyo (en la semilla 23, agresiva, los defensores de la cabecera de la escalera abaten a los cuatro).
- **Abierto (de antes):** ART2-04 de `test_drag` (desde JUG-072) y fallos de física del ragdoll que dependen del orden de las suites (ART6-03, y en esta pasada DMG-01, que pasa sola).
- **Falta:** la prueba del usuario de JUG-059 a JUG-077.
- Sin commits.

## Reanudación histórica — JUG-074 hecha (D261, D262, D263), 14/11/2026

- **Hecho:** casas generadas por semilla (1 a 3 plantas) y la IA de interiores probada en ellas (`docs/tareas/JUG-074.md`). Arranque → «Casa generada (JUG-074)»; N otra casa, F5 la misma.
- **Siguiente:** lo que diga el usuario tras probar; candidatos: fuego desde ventanas de arriba con enemigos reales en la calle, edificios que no sean casas (naves, bloques).
- **Abierto (de antes):** ART2-04 de `test_drag` (cadera del herido 0,55 m, límite 0,5; desde JUG-072) y ART6-03 de `test_cpr` (depende del orden): física del ragdoll.
- **Falta:** la prueba del usuario de JUG-059 a JUG-076 y JUG-074.
- Sin commits.

## Reanudación histórica — JUG-076 hecha (D260), 13/11/2026

- **Hecho:** botones para ver la planta baja o la alta (`docs/tareas/JUG-076.md`).
- **Siguiente:** JUG-074 (entre plantas), o lo que diga el usuario tras probar.
- **Falta:** la prueba del usuario de JUG-059 a JUG-076.
- Sin commits.

## Reanudación histórica — JUG-075 hecha (D259), 13/11/2026

- **Hecho:** despeje de toda la casa por la escalera y caminos dentro (`docs/tareas/JUG-075.md`).
- **Siguiente:** JUG-074 (entre plantas), o lo que diga el usuario tras probar.
- **Falta:** la prueba del usuario de JUG-059 a JUG-075.
- Sin commits.

## Reanudación histórica — JUG-073 hecha (D258), 13/11/2026

- **Hecho:** CQB por equipos y con puestos al momento (`docs/tareas/JUG-073.md`).
- **Siguiente:** JUG-074 (entre plantas) y JUG-075 (despeje por la escalera), o lo que diga el usuario tras probar.
- **Falta:** la prueba del usuario de JUG-059 a JUG-073.
- Sin commits.

## Reanudación histórica — JUG-072 hecha (D257), 13/11/2026

- **Hecho:** casa de dos plantas con escalera (`docs/tareas/JUG-072.md`).
- **Siguiente:** JUG-073 (vista, fuego y contactos entre plantas; posiciones arriba), luego JUG-074 (despeje por la escalera).
- **Falta:** la prueba del usuario de JUG-059 a JUG-072.
- Sin commits.

## Reanudación histórica — JUG-071 hecha (D256), 13/11/2026

- **Hecho:** arreglos del punto 4 (`docs/tareas/JUG-071.md`). Suite completa 1935/0.
- **Siguiente (orden del usuario):** F4-4 (más habitaciones y segundo piso).
- **Falta:** la prueba del usuario de JUG-059 a JUG-071.
- Sin commits.

## Reanudación histórica — JUG-070 hecha (D255), 13/11/2026

- **Hecho:** cara y tronco abiertos (`docs/tareas/JUG-070.md`). D254: 12,7 y 30 mm sólo para vehículos (Bradley, BTR, BMP, M113, Humvee, GAZ Tigr), más adelante.
- **Siguiente (orden del usuario):** arreglos (ST-01, FP-10, `soldier_visual` sola) → F4-4.
- **Falta:** la prueba del usuario de JUG-059 a JUG-070.
- Sin commits.

## Reanudación histórica — JUG-069 hecha (D253), 13/11/2026

- **Hecho:** disparo de prueba con el ratón en el laboratorio (`docs/tareas/JUG-069.md`).
- **Siguiente posible y abierto:** como en JUG-068 (abajo).
- **Falta:** la prueba del usuario de JUG-059 a JUG-069.
- Sin commits.

## Reanudación histórica — JUG-068 hecha (D252), 13/11/2026

- **Hecho:** azul M67 y rojo RGD-5. Gran calibre que arranca miembros, destrozo de mortero y artillería (varios miembros, muslo, brazo entero, cara, tronco), sangre y heridas visibles con opción para apagarlas (`docs/tareas/JUG-068.md`).
- **Siguiente posible:**
  - unidades con ametralladora pesada o apoyo de mortero/artillería;
  - abrir la malla de cara y tronco (retopología);
  - F4-4.
- **Abierto:**
  - ST-01 falla desde antes; FP-10 es intermitente.
  - La suite `soldier_visual` sola falla ART2-04/ART4-02/VIS-03.
  - El medidor varía entre 19 y 21 ms en esta sesión.
- **Falta:** la prueba del usuario de JUG-059 a JUG-068.
- Sin commits.

## Reanudación histórica — JUG-067 hecha (D251), 13/11/2026

- **Hecho:** el derribado queda 2 s en el suelo y se pone cuerpo a tierra donde cayó (con vuelta si quedó boca arriba). Recoge el fusil tumbado sin supresión y sólo se levanta con una orden de moverse (`docs/tareas/JUG-067.md`).
- **Siguiente posible:** JUG-066 fase 4 (sangre, heridas en la ropa), fases 5–6 (calibres grandes, artillería), o F4-4.
- **Por confirmar con el usuario:** que el rojo use la M67 («M60» en su mensaje).
- **Abierto:**
  - ST-01 falla desde antes; FP-10 es intermitente.
  - La suite `soldier_visual` sola falla ART2-04/ART4-02/VIS-03 (ragdoll de rodillas); en la batería completa pasa.
- **Falta:** la prueba del usuario de JUG-059 a JUG-067.
- Sin commits.

## Reanudación histórica — JUG-066 fases 1 a 3 hechas (D250), 13/11/2026

- **Hecho:** granada por bando (RGD-5 azul, M67 rojo), derribo con fusil soltado y recogido, aturdimiento, y amputación con muñón y trozo con física (`docs/tareas/JUG-066.md`).
- **Siguiente posible:** JUG-066 fase 4 (sangre, heridas en la ropa), fases 5–6 (calibres grandes, artillería), o F4-4.
- **Por confirmar con el usuario:** que el rojo use la M67 («M60» en su mensaje).
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente.
- **Falta:** la prueba del usuario de JUG-059 a JUG-066.
- Sin commits.

## Reanudación histórica — JUG-065 hecha (D249), 13/11/2026

- **Hecho:** los soldados saltan obstáculos bajos con un clip nuevo `vault` (`docs/tareas/JUG-065.md`). La animación se pulió según las fotos: piernas al costado, torso erguido y cabeza al frente.
- **Siguiente posible:** F4-4 (más habitaciones y segunda planta), saltar por ventanas, o quitar los enlaces cuando se destruye un obstáculo.
- **Anotado por el usuario, sin fecha:** desmembramiento y derribo por explosiones (`docs/tareas/JUG-066.md`).
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente. Falta explicar la subida del medidor (de 16,4 a 17,6–18,4 ms, con el mismo coste por componente).
- **Falta:** la prueba del usuario de JUG-059 a JUG-065.
- Sin commits.

## Reanudación histórica — JUG-064 hecha (D248), 13/11/2026

- **Hecho:** el apoyo suprime por la ventana desde la pared, asomándose por el canto, uno a cada lado (`docs/tareas/JUG-064.md`).
- **Siguiente posible:** F4-4 (más habitaciones y segunda planta con escaleras), asomos a ráfagas o de rodillas, o una animación propia de lanzar.
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente.
- **Falta:** la prueba del usuario de JUG-059 a JUG-064.
- Sin commits.

## Reanudación histórica — JUG-063 hecha (D247), 13/11/2026

- **Hecho:** en una entrada ya no miran a la pared ni se dan la vuelta con la granada dentro; quien no cabe en la fila va a un costado apuntando a la puerta (`docs/tareas/JUG-063.md`).
- **Siguiente posible:** F4-4 (más habitaciones y segunda planta con escaleras), una animación propia de lanzar o la de curar el brazo.
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente.
- **Falta:** la prueba del usuario de JUG-059 a JUG-063.
- Sin commits.

## Reanudación histórica — JUG-062 hecha (D246), 13/11/2026

- **Hecho:** las granadas se lanzan por el canto de puertas y ventanas: pegado a la pared, solo el brazo, 0,5 s (`docs/tareas/JUG-062.md`).
- **Siguiente posible:** F4-4 (más habitaciones y segunda planta con escaleras), una animación propia de lanzar (inclinar el tronco hacia el marco) o la de curar el brazo.
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente.
- **Falta:** la prueba del usuario de JUG-059 a JUG-062.
- Sin commits.

## Reanudación histórica — JUG-061 hecha (D245), 13/11/2026

- **Hecho:** equipo de entrada y apoyo exterior (supresión, granadas o humo por las ventanas), con su botón en el panel del escuadrón (`docs/tareas/JUG-061.md`).
- **Siguiente posible:** F4-4 (más habitaciones y segunda planta con escaleras), o la animación propia de la curación del brazo.
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente.
- **Falta:** la prueba del usuario de JUG-059, JUG-060 y JUG-061.
- Sin commits.

## Reanudación histórica — JUG-060 hecha (D244), 13/11/2026

- **Hecho:** tomar posiciones en una habitación sin puestos fijos; la IA elige entre toda la cobertura según las amenazas (`docs/tareas/JUG-060.md`).
- **Siguiente posible:** F4-4 (más habitaciones y segunda planta con escaleras), o la animación propia de la curación del brazo.
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente.
- **Falta:** la prueba del usuario de JUG-059 y JUG-060.
- Sin commits.

## Reanudación histórica — JUG-059 hecha (D243, F4-3), 12/11/2026

- **Hecho:** ventanas para disparar (no se pasa), con puestos a los costados (asomo inclinado, de rodillas o de pie) y detrás del alféizar; una mesa y un armario en la habitación este de la casa (`docs/tareas/JUG-059.md`).
- **Siguiente posible:** F4-4 (más habitaciones y segunda planta con escaleras), o la animación propia de la curación del brazo.
- **Abierto:** ST-01 falla desde antes; FP-10 es intermitente.
- **Falta:** la prueba del usuario de JUG-059. Las de JUG-044 a JUG-058 las dio por hechas.
- Sin commits.

## Reanudación histórica — JUG-058 hecha (D242, P-5), 06/11/2026

- **Hecho:** turnos por abertura. Se asoma uno a la vez por hueco y como mucho pasan 6 s sin ojos; sin cambio de canto (`docs/tareas/JUG-058.md`).
- **Siguiente posible:** F4-3 (ventanas). La animación propia de la curación del brazo queda para más adelante, según el usuario.
- **Abierto:**
  - ST-01 falla desde antes.
  - DMG-01, FP-10 y ART2-04 fueron intermitentes en suites anteriores; en esta pasaron.
- **Falta:** la prueba del usuario de JUG-044 a JUG-058.
- Sin commits.

## Reanudación histórica — JUG-055 hecha (D239), 06/11/2026

- **Hecho:** un compañero cura al herido en pie: el brazo sin vendar y la pierna ya vendada. Puede ir solo o por orden del jugador, en 6 s, y la venda del antebrazo se ve (`docs/tareas/JUG-055.md`).
- **Siguiente posible:** una animación propia para la curación del brazo (hoy quien cura usa `treat` y el herido, `crouch_idle`). Si no, P-5 y F4-3.
- **Abierto:**
  - DMG-01 quedó justo en el umbral (0,20 m) en la última suite completa; sola pasa.
  - ART2-04 sigue intermitente desde JUG-053.
  - ST-01 y FP-10 fallan desde antes.
- **Falta:** la prueba del usuario de JUG-044 a JUG-057.
- Sin commits.

## Reanudación histórica — JUG-057 hecha (D241); sigue JUG-055, 06/11/2026

- **Hecho:** mientras se venda, la rodilla queda algo más baja y la cabeza mira la rodilla herida (`docs/tareas/JUG-057.md`). Solo cambian el generador de los clips y los seis clips del vendaje.
- **Siguiente:** JUG-055 (D239); lo pendiente de ella está en la sección histórica de abajo.
- **Falta:** la prueba del usuario de JUG-044 a JUG-057.

## Reanudación histórica — JUG-056 hecha (D240); sigue JUG-055, 06/11/2026

- **Hecho:** el vendaje propio pulido (`docs/tareas/JUG-056.md`):
  - de costado con la rodilla arriba;
  - 6 vueltas reales de las manos;
  - la venda visible mientras venda y después;
  - tenderse desde de pie o desde el tendido sin saltos.
- **Siguiente, JUG-055 (D239):** el brazo herido lo venda un compañero, y la pierna vendada la termina de tratar.
  - Hoy solo `complete_treatment` del médico cura las heridas (`heal_wounds`), y la orden TREAT solo vale para caídos.
  - `BandageVisual` ya quita la venda al curar. Para el brazo habría que añadir sus vueltas (hueso ArmLower).
- **Abierto:** ART2-04 falló en 3 de 4 suites completas desde JUG-053; en la última pasó. Ver ESTADO.
- **Falta:** la prueba del usuario de JUG-044 a JUG-056.
- **Después:** P-5 y F4-3.
- Sin commits.

## Reanudación histórica — JUG-053 y JUG-054 hechas (D237, D238); sigue JUG-055, 06/11/2026

- **Hecho:**
  - daño por zonas (`docs/tareas/JUG-053.md`);
  - el herido en una pierna se venda solo, de costado, con las dos piernas (`docs/tareas/JUG-054.md`).
- **Siguiente, JUG-055 (D239):** el brazo herido lo venda un compañero, y la pierna vendada la termina de tratar.
  - Hoy solo `complete_treatment` del médico cura las heridas (`heal_wounds`), y la orden TREAT solo vale para caídos.
  - Hay que permitir tratar a un herido capaz (orden y decisión autónoma) con una animación para el brazo.
- **Abierto:** ART2-04 falla en la suite completa (0,55 m en DRG-02) y no con la suite `drag` sola; ver ESTADO.
- **Falta:** la prueba del usuario de JUG-044 a JUG-054.
- **Después:** P-5 y F4-3.
- Sin commits.

## Reanudación histórica — JUG-052 hecha (D236), 06/11/2026

- **Hecho:** el rescatista arrastra por el chaleco o por las piernas según hacia dónde tiene la cabeza el herido y hacia dónde hay que ir. Detalle en `docs/tareas/JUG-052.md`.
- **Falta:** la prueba del usuario de JUG-044 a JUG-052.
- **Pendiente posible:** el tratamiento sobre el cuerpo real.
- **Siguiente:** P-5 y después F4-3.
- Sin commits.

## Reanudación histórica — JUG-051 hecha (D235), 05/11/2026

- **Hecho:** el rescatista endereza y da vuelta al herido con el cuerpo físico antes de la RCP, y el arrastre va parejo, sin tirones. Detalle en `docs/tareas/JUG-051.md`.
- **Falta:** la prueba del usuario de JUG-044 a JUG-051.
- **Pendiente posible:** el tratamiento sobre el cuerpo real.
- **Siguiente:** P-5 y después F4-3.
- Sin commits.

## Reanudación histórica — JUG-050 hecha (D234), 05/11/2026

- **Hecho:** RCP sobre el cuerpo real: el herido se acomoda boca arriba y el rescatista, de rodillas pegado al cuerpo e inclinado, apoya cada mano en el esternón. Detalle en `docs/tareas/JUG-050.md`.
- **Falta:** la prueba del usuario de JUG-044 a JUG-050.
- **Pendiente posible:** el tratamiento sobre el cuerpo real.
- **Siguiente:** P-5 y después F4-3.
- Sin commits.

## Reanudación histórica — JUG-049 hecha (D233), 05/11/2026

- **Hecho:** ragdoll con cuerpos alineados a los huesos, articulaciones con límites humanos, peso y choques entre miembros. Detalle en `docs/tareas/JUG-049.md`.
- **Falta:** la prueba del usuario de JUG-044 a JUG-049.
- **Pendiente posible:** la RCP y el tratamiento sobre el cuerpo del ragdoll (ART6-02).
- **Siguiente:** P-5 y después F4-3.
- Sin commits.

## Reanudación histórica — JUG-047 y JUG-048 hechas (D231, D232), 05/11/2026

- **Hecho:** la cobertura lejana ante la granada y el ragdoll del caído (en el sitio y arrastrado). Detalle en `docs/tareas/JUG-047.md` y `docs/tareas/JUG-048.md`.
- **Falta:** la prueba del usuario de JUG-044 a JUG-048.
- **Pendiente posible:** la RCP y el tratamiento sobre el cuerpo del ragdoll (ART6-02).
- **Siguiente:** P-5 y después F4-3 (ventanas).
- Sin commits.

## Reanudación histórica — JUG-045 y JUG-046 hechas (D229, D230), 30/10/2026

- **Hecho:**
  - JUG-045: cruzar solo con puerta cerrada y granada siempre en la agresiva, con la fila a cubierto.
  - JUG-046: P-4, postura variada tras cobertura alta.
  - Detalle en `docs/tareas/JUG-045.md` y `docs/tareas/JUG-046.md`.
- **Falta:** la prueba del usuario de JUG-044, JUG-045 y JUG-046.
- **Siguiente:** P-5 según el usuario (turnos y vigilancia continua, sin cruzar el hueco bajo fuego); después F4-3 (ventanas).
- Sin commits.

## Reanudación histórica — JUG-044 hecha (P-7, D228), 30/10/2026

- **Hecho:** fila en la mejor pared con entrada cruzada, y granada segura para toda la fila. Detalle en `docs/tareas/JUG-044.md`.
- **Falta:** la prueba del usuario (JUG-044). El pulido de JUG-038…043 queda para más adelante, por indicación del usuario.
- **Siguiente:** P-4 según el usuario: la IA elige de rodillas o de pie, cada uno distinto. Después P-5 sin cambio de canto (doc 16) y F4-3 (ventanas).
- Sin commits.

## Reanudación histórica — JUG-043 hecha (D227), 30/10/2026

- **Hecho:** entrada más inteligente (encarado en la fila y al terminar, entrada en flujo, apuntar mientras entran) y el arreglo de la evitación con soldados quietos. Detalle en `docs/tareas/JUG-043.md`.
- **Falta:** la prueba del usuario (JUG-038…043).
- **Siguiente (pedido por el usuario, «luego vamos con lo que falta»):** P-4, P-5 y P-7 de `docs/16-cqb-interiores.md`; después F4-3 (ventanas).
- **Abierto:** lo de JUG-042 (reacción a granadas, bajar el arma tras despejar, memoria de habitación al ver un enemigo, techo al despejar, clip de patada).
- Sin commits.

## Reanudación histórica — JUG-041 y JUG-042 hechas (D225, D226), 30/10/2026

- **Hecho:** fila encadenada para entrar; menú de la casa (clic izquierdo): entrar, entrada táctica y agresiva con granadas; granadas de mano (`GrenadeService`). Detalle en `docs/tareas/JUG-041.md` y `JUG-042.md`.
- **Falta:** la prueba del usuario (JUG-038…042).
- **Siguiente (pedido por el usuario, «luego vamos con lo que falta»):** P-4, P-5 y P-7 de `docs/16-cqb-interiores.md`; después F4-3 (ventanas).
- **Abierto:** reacción a granadas (M4-I); bajar el arma tras despejar; invalidar la memoria de habitación despejada al ver un enemigo; ocultar el techo mientras se despeja; caché de la exposición; clip de patada; variación entre pasadas (JUG-033).
- Sin commits.

## Reanudación histórica — JUG-040 hecha (D224), 29/10/2026

- **Hecho:** entrar despejando las habitaciones (`RoomClearing`): fila junto a la entrada, entrada de a uno apuntando, puntos de dominio, barrido y aviso de habitación despejada; botón «Despejar: sí/no». Detalle en `docs/tareas/JUG-040.md`.
- **Falta:** la prueba del usuario (también de JUG-038 y JUG-039).
- **Siguiente (pedido por el usuario):** mejorar la entrada a las instalaciones con P-4, P-5 y P-7 de `docs/16-cqb-interiores.md`; después F4-3 (ventanas).
- **Abierto:** bajar el arma tras despejar; invalidar la memoria de habitación despejada al ver un enemigo; caché de la exposición; clip de patada; arrastrar heridos por puertas; variación entre pasadas (JUG-033).
- Sin commits.

## Reanudación histórica — JUG-038 y JUG-039 hechas (D221, D222), 29/10/2026

- **Hecho:**
  - agruparse sin tomar posiciones (clic derecho);
  - tomar posiciones en las aberturas de una casa (Ctrl + clic derecho), con los puestos ocultos y asomos de cabeza y completos;
  - agente asesor `.claude/agents/operador-tactico.md` y asesoría de CQB en `docs/16-cqb-interiores.md`.
  - Detalle en `docs/tareas/JUG-038.md` y `JUG-039.md`.
- **Falta:** la prueba del usuario y su decisión sobre las propuestas P-1…P-10.
- **Siguiente:** F4-3 (ventanas), salvo que el usuario priorice alguna propuesta.
- **Abierto:** caché de la exposición (pide una revisión global de la geometría); clip de patada; arrastrar heridos por puertas; otra fuente de variación entre pasadas (JUG-033).
- Sin commits.

## Reanudación histórica — JUG-037 hecha (D220), 29/10/2026

- **Hecho:** F4-2, puertas cerradas que se tumban de una patada (`DoorBreaching`). Detalle en `docs/tareas/JUG-037.md`.
- **Falta:** la prueba del usuario.
- **Siguiente (pedido por el usuario):** revisar el sistema de coberturas para que funcione bien dentro de las casas: hoy toma todas las paredes como cobertura y se arrodilla siempre detrás. Después, F4-3 (ventanas).
- **Abierto:** clip de patada (captura nueva, con permiso); arrastrar heridos por puertas; otra fuente de variación entre pasadas (JUG-033).
- Sin commits.

## Reanudación histórica — JUG-036 hecha (D219), 29/10/2026

- **Hecho:** F4-1, casa de una planta y dos habitaciones con su grafo (`Building`) en el laboratorio `LabHouse`. Detalle en `docs/tareas/JUG-036.md`.
- **Falta:** la prueba del usuario.
- **Siguiente:** F4-2 (puertas con hoja: abrir, patear, cerrada), después F4-3 (ventanas y cobertura interior).
- **Abierto:** arrastrar heridos por puertas (navmesh de pareja); otra fuente de variación entre pasadas (JUG-033).
- Sin commits.

## Reanudación histórica — JUG-035 hecha (D218), 29/10/2026

- **Hecho:** clip de frenada con la captura CMU 143_02 (`brake`, `brake_aim`). Detalle en `docs/tareas/JUG-035.md`.
- **Falta:** la prueba del usuario.
- **Abierto:**
  - otra fuente de variación entre pasadas (JUG-033);
  - tenderse cuesta arriba en pendiente (JUG-029).
- **Siguiente en el plan:** F4 (casa estática), pendiente de que el usuario lo confirme; después F5.
- Sin commits.

## Reanudación histórica — JUG-034 hecha (D217), 29/10/2026

- **Hecho:** F2-6, inclinación con la aceleración: hacia delante al arrancar, hacia atrás al frenar y hacia dentro al torcer (`BodyLean`, D217). Los demás clips del §4.3 ya estaban o esperan estado. Detalle en `docs/tareas/JUG-034.md`.
- **Falta:** la prueba del usuario.
- **Abierto:**
  - clip de frenada con los pies clavados (pide una captura nueva, con permiso);
  - otra fuente de variación entre pasadas (JUG-033);
  - tenderse cuesta arriba en pendiente (JUG-029).
- **Siguiente en el plan:** F4 (casa estática), después F5 (CQB básico).
- Sin commits.

## Reanudación histórica — JUG-033 hecha (D215, D216), 29/10/2026

- **Hecho:** TRF-01 arreglado. Rodeo solo de quien tapa el paso, por el costado más corto que no le vuelve a pasar pegado (D215); evitación en un hilo para que la simulación se repita (D216). Detalle en `docs/tareas/JUG-033.md`.
- **Falta:** la prueba del usuario.
- **Abierto:** otra fuente de variación entre pasadas (números de EX-05, STRAFE y FP-10, sin cambiar resultados); tenderse cuesta arriba en pendiente (JUG-029).
- **Siguiente en el plan (F2):** F2-6 (clips tácticos); después F4 (casa estática) y F5 (CQB básico).
- **Para comprobar si algo se repite:** pasar la suite dos veces y comparar `grep -oE "  (PASS|FAIL): [A-Z0-9-]+"` de los dos registros.
- Sin commits.

## Reanudación histórica — JUG-032 hecha (D214), 29/10/2026

- **Hecho:** F2-4, recargar andando: al paso, con la recarga en la capa de torso sobre las piernas de la marcha; esprintando espera (D214). Detalle en `docs/tareas/JUG-032.md`.
- **Falta:** la prueba del usuario.
- **Abierto:** TRF-01 falla en cada pasada (no es JUG-032: ver `logs/jug032/trf01_sondeo.txt`); tenderse cuesta arriba en pendiente (JUG-029).
- **Siguiente en el plan (F2):** F2-6 (clips tácticos); después F4 (casa estática) y F5 (CQB básico).
- Sin commits.

## Reanudación histórica — JUG-031 hecha (D212, D213), 29/10/2026

- **Hecho:** espalda del rojo (pesos sueltos, D212) y F2-3 completo: paso lateral y hacia atrás disparando en el trote apuntando (D213). Detalle en `docs/tareas/JUG-031.md`.
- **Falta:** la prueba del usuario.
- **Siguiente en el plan (F2):** F2-4 (recargar andando), F2-6 (clips tácticos); después F4 (casa estática) y F5 (CQB básico).
- **Abierto:** tenderse cuesta arriba en pendiente (JUG-029); TRF-01 intermitente bajo carga.
- **Para volver a aplicar los clips:** `sh logs/jug026/reapply.sh` → `retarget_mocap.py --apply --clips walk_aim_left,walk_aim_right,walk_aim_back` → `export_rifle_clearance.py` → `--import` → `measure_clip_soles.gd --write`. Si se rehacen las fuentes desde cero, volver a pasar `tools/fix_stray_weights.py`.
- Sin commits.

## Reanudación histórica — JUG-030 hecha (D211), 29/10/2026

- **Hecho:** trote en low ready al hombro derecho, trote apuntando (2,5 m/s), sin andar, sin frenar ni guardia alta detrás de un compañero (salvo los primeros 4 s de una salida amontonada, opción C) y fusil al hombro en todas las animaciones de apuntar. Detalle en `docs/tareas/JUG-030.md`.
- **Falta:** la prueba del usuario.
- **Abierto:** tenderse cuesta arriba en pendiente (JUG-029); pliegue del rojo trotando apuntando.
- **Siguiente en el plan (F2):** F2-3 completo (moverse apuntando en 8 direcciones), F2-4 (recargar andando) y F2-6 (clips tácticos); después F4 (casa estática) y F5 (CQB básico).
- **Para volver a aplicar los clips:** `sh logs/jug026/reapply.sh` → `export_rifle_clearance.py` → `--import` → `measure_clip_soles.gd --write`.
- Sin commits.

## Reanudación histórica — JUG-029 hecha (D210), 28/10/2026

- **Hecho:** «al suelo» (Z) corriendo, andando y quieto; `prone_dive` nuevo; `prone_transition` rehecho; sin salto al final; tendido según el terreno. Detalle en `docs/tareas/JUG-029.md`.
- **Falta:** la prueba del usuario.
- **Siguiente, pedido por el usuario:**
  - trote con el fusil al hombro derecho (el azul lo lleva al pecho), en low ready;
  - quitar el frenar y el high ready al cruzarse con aliados;
  - quitar los modos de caminar y dejar dos: trote en low ready, y trote apuntando en busca de objetivos (algo más lento).
- **Abierto:** tenderse cuesta arriba en pendiente (cajas del fusil verticales en la simulación).
- **Para volver a aplicar los clips:** `sh logs/jug026/reapply.sh` → `export_rifle_clearance.py` → `--import` → `measure_clip_soles.gd --write`.
- Sin commits.

## Reanudación histórica — JUG-028 hecha; JUG-029 en curso (D209, D210), 28/10/2026

- **Hecho (JUG-028):**
  - brazos sin torcer;
  - tendido rehecho: los 9 clips `prone_*`;
  - rodilla alta;
  - datos de espacio del fusil regenerados.
  - Detalle en `docs/tareas/JUG-028.md`.
- **En curso (JUG-029):**
  - `tools/retarget_mocap.py` ya tiene `ground_transition` (rehace `prone_transition`) y `prone_dive` (clip nuevo), sin aplicar todavía;
  - falta: aplicarlo; SoldierVisual (clip `prone_dive` e inclinación del tendido táctico con varias sondas); Posture (tenderse pendiente mientras frena); la orden DIVE como «al suelo»; las pruebas DIVE-02 con el contrato nuevo; y capturas con `tools/capture_prone_transitions.gd`.
- **Para volver a aplicar:** `sh logs/jug026/reapply.sh` → `export_rifle_clearance.py` → `--import` → `measure_clip_soles.gd --write`.
- **Pendiente pedido por el usuario para después:** trote al hombro derecho; sin high ready ni frenar al cruzar aliados; quitar los modos de caminar y dejar trote low ready y trote apuntando (algo más lento).
- Sin commits.

## Reanudación histórica — JUG-027: fusil en las manos, esprint y tendido (D208), 28/10/2026

- **Hecho:**
  - manos en el fusil por IK (`idle`, `walk_low`, `aim` y `run`);
  - trote con el fusil al hombro;
  - `sprint` nuevo, con el fusil en una mano y boca abajo;
  - piernas abiertas en los 9 clips `prone_*`.
  - Detalle en `docs/tareas/JUG-027.md`.
- **Para volver a aplicar:** primero `--restore` de todos los clips de `APPLY` (sin `sprint`) y `PRONE_CLIPS`; luego `--apply`, `--import` y `measure_clip_soles.gd --write`.
- **Fallos abiertos:**
  - ST-01, FP-10, SLG-02 y OPT-02, como en JUG-026;
  - AF-01, intermitente;
  - ART2-04 y ART6-02: el torso del tendido flota.
- **Siguiente:** la prueba del usuario.
- Sin commits.

## Reanudación histórica — JUG-026: captura de movimiento en los clips (D207), 28/10/2026

- **Hecho:** 32 clips por bando con captura de movimiento (Kevin Iglesias y CMU), con `tools/retarget_mocap.py --apply`.
  - Originales en `assets/characters/backup_jug026_2026-10-28/`. Para comparar en Godot, `assets/characters/lab/soldier_<lado>_old.glb`.
  - Detalle en `docs/tareas/JUG-026.md`.
- **Fallos abiertos:**
  - ART4-01 y ART6-01: manos fuera del fusil; el usuario lo corregirá a mano;
  - ST-01: disparando en marcha en diagonal, el pie patina 0,40 m/s, antes 0,23;
  - FP-10: bajar corriendo de un bordillo, 3,5 cm;
  - SLG-02: al límite de un paso;
  - OPT-02: prueba frágil.
- **Siguiente:**
  - la prueba del usuario;
  - el agarre del fusil (a mano, por el usuario);
  - luego ST-01 y FP-10.
- **Si se rehace el pipeline desde `build_soldiers.py`,** volver a pasar, por orden:
  1. `retarget_mocap.py --apply`;
  2. `measure_strides.py --soles --contact 0.005`, con `probe_slip.gd` para `run`;
  3. `measure_clip_soles.gd --write`.
- Sin commits.

## Reanudación histórica — JUG-025 hecha, JUG-026 en evaluación, 28/10/2026

- Hecho (D206): suelas sobre el suelo (datos en `foot_soles.json`), bordillos (rayos bajo talón y punta y delante en marcha) y ojo sobre la mira (`MAX_INWARD` 0,15).
- JUG-026 (animaciones realistas): candidatos y plan en `docs/tareas/JUG-026.md`. La recomendación es el paquete gratuito de Kevin Iglesias, si su licencia lo permite; Rokoko para comparar. Espera a que el usuario descargue un paquete. No descargar ni registrarse en su nombre.
- Sin commits.

## Reanudación histórica — correcciones de F2 (JUG-023/024), 28/10/2026

- Hecho, a pedido del usuario: la rodilla se dobla solo hacia delante (FootPlant); la cabeza queda erguida sobre la mira al apuntar (`AimPose`, D204); en la rampa se puede agachar y tumbar (`Posture._body_has_room`, D205).
- Medido y aplazado (D205): las suelas que hunden los clips en llano (pipeline de clips) y los escalones (cuando haya edificios o escaleras).
- Siguiente: IK de la mano de apoyo sobre el guardamanos (D149), luego el resto de F2-2 (apuntado procedural). Falta la prueba del usuario en la rampa y apuntando.
- Sin commits.

## Reanudación histórica — F2-5 (JUG-022), 28/10/2026

- Hecho el primer paso de F2-5: pies al suelo real (`FootPlant`, D203). Orden recomendado y aceptado por el usuario: IK de pies, luego mano izquierda en el guardamanos y apuntado procedural (F2-2).
- Siguiente: IK de la mano de apoyo sobre el agarre horneado (`Grip.*`, D149), después F2-2. Opcional: escalones y cantos (rayos por pie más frecuentes) cuando llegue el terreno del doc 12.
- Sin commits.

## Reanudación histórica — F2-3 (JUG-021), 28/10/2026

- Hechos F2-1 (capa de torso, D201) y el primer paso de F2-3 (piernas hacia la marcha, D202).
- Siguiente: F2-4 (recargar andando, primer uso de la capa) o F2-2 (apuntado procedural). Medir el coste en GDScript por soldado y cuadro: ya pesa (JUG-021).
- Sin commits.

## Reanudación histórica — F2-1 (JUG-020), 28/10/2026

- Picos de JUG-019 corregidos (D200). Capa de torso hecha y conectada, apagada (D201).
- Siguiente: F2-3, usar la capa para andar de lado/atrás apuntando; medir el coste solo en quien la encienda. Después F2-2 (apuntado procedural, `LookAtModifier3D`/`AimModifier3D` verificados en 4.7.2) y F2-5 (IK de pies, `TwoBoneIK3D`).
- Sin commits.

## Reanudación histórica — JUG-019 verificada, 28/10/2026

- Objetivo de rendimiento cumplido (mediana 16,45 ms con dibujado). Pendiente la prueba del usuario. Después: F2 (D192).
- Sin commits.

## Reanudación histórica — JUG-019 tras agentes (D197, D198), 28/10/2026

- Aceptados y verificados por el agente principal: simulación optimizada (D197) y fusiles con atlas (D198). Medición conjunta: con dibujado 19,11 / 19,15 / 19,70 ms (mediana 19,15); sin ventana 14,62 / 14,46 / 14,47. Suite 1607/2 de siempre; soak OK.
- Falta ≈ 2,5 ms para 60 cuadros/s con dibujado. Siguiente: agente `desarrollador-graficos-godot` (sombras, LOD de la malla unida, coste con ventana) y la caché del espacio del fusil (necesita decisión).
- Sin commits.

## Reanudación histórica — JUG-019 tras D196, 28/10/2026

- Cuerpos con atlas y reducción protegida verificados: 20,72 ms con dibujado.
- En curso con agentes (pedido del usuario): rendimiento de la simulación (percepción, FireControl, ScanSweep) y atlas de los fusiles. Revisar sus informes antes de aceptar; la medición final la hace el agente principal sin otros procesos de Godot.
- Sin commits.

## Reanudación histórica — JUG-019 tras la cámara en perspectiva, 28/10/2026

- D195: cámara en perspectiva hecha. No mejora el rendimiento; lo caro con dibujado son las 10–15 superficies de cada cuerpo (`--one-surface` 20,6 ms frente a 24,7).
- Siguiente: atlas de texturas por modelo (azul: 15 materiales de solo color; rojo: 10 con normales y ORM). Después, percepción y FireControl.
- Sin commits.

## Reanudación histórica — JUG-019 (pasos 1 y 2)

- Pasos 1 y 2 verificados (D194): unión de mallas del cuerpo y animación a 30 Hz de los soldados pequeños en pantalla. Con dibujado, 24,81 ms; sin ventana, 16,58 ms.
- Siguiente: paso 3, percepción y FireControl (≈ 2,5 y ≈ 2,8 ms): repartir o compartir consultas físicas sin bajar la frecuencia de decisión de cada soldado. Medir antes y después con el medidor, sin ventana y con ventana, 3 corridas cada uno, sin otros procesos de Godot en paralelo.
- Después: atlas de texturas en Blender. Al cerrar JUG-019 se pasa a F2 (D192).
- Sin commits.

## Reanudación histórica — JUG-018, 28/10/2026

- Revisión del trabajo de JUG-005…017 hecha; plan reordenado (D192): F1 cerrada con JUG-018, F1-7 (fatiga) después de F5, defectos de apoyos/cadera/RCP a F2.
- JUG-018 verificada: retroceso y fuego controlado (D193). Ver la tarjeta para valores y evidencia.
- Siguiente: JUG-019, tarjeta de rendimiento con medición también con dibujado (nunca medido desde JUG-002: 25,6 ms con 100 soldados). Mayores consumos según el benchmark: World 5,8 ms/paso, PerceptionService 2,6, SoldierVisual ~4 ms/cuadro. No recortar mecánicas ni bajar frecuencias de simulación para cumplir.
- Sin commits.

## Reanudación histórica — JUG-017, 28/10/2026

- Tarjeta verificada funcionalmente; deuda de rendimiento abierta. Se confirmó continuidad JUG-016 antes de editar. Solo tres scripts de runtime cambiaron: FireControl, ScanSweep y Locomotion. D191 reutiliza parámetros/formas por instancia, sin cachear resultados, reducir frecuencia ni redondear dimensiones. Activos, postura y arma medida intactos.
- `tools/profile_unit_components.gd` desglosa tipos con marcas (totales agregados de todas las unidades). Añade sobrecoste, no comparar su total con benchmark normal ni sumar tramos anidados. Perfil posterior: FireControl 2,83 ms físicos, ScanSweep 1,18, Locomotion 0,55; percepción 2,88 y vista SoldierVisual 4,03 de cuadro todavía relevantes.
- Benchmark aislado 100/100 volúmenes, 30 s/semilla 20261026: antes 20,10/20,11/20,42; después 19,59/20,37/19,59. Mediana 20,11 → 19,59, reducción observada 0,52 ms con solapamiento y variación de desenlaces. Faltan 1,49 ms para 18,1. No confundir con referencia histórica 19,17 de otra sesión ni afirmar FPS gráficos.
- Aceptación: `test_query_reuse` 13/0; integral 1560/2 fallos anteriores RCP/cadera, sin errores/avisos durante suites. Mismas fugas de cierre 13 DummyMesh/39 CanvasItem/390 ObjectDB/19 recursos. Import y smoke pasan. Soak field 10 min, 5937 disparos, 282 DIVE, cero violaciones/errores/huérfanos. Evidencia/comandos en logs/jug017/LEEME.md y manifiestos.
- Fixture QR detiene callbacks, no PROCESS_MODE_DISABLED de soldados porque retira sus colisiones. Diagnóstico fallido conservado en query_tests; query_final corregido. Sin cambios de runtime tras benchmarks. Sin cambios visibles ni nueva revisión gráfica.
- Siguiente incremento concreto: perfilar dentro de percepción y preparación del arma antes de optimizar más; los apoyos/cadera normales siguen como siguiente mejora visible. F1/F1-4 abiertos; no añadir laboratorio público ni recortar mecánicas para cumplir tiempos. No repetir aceptación sin cambio o motivo nuevo. Sin commits.

## Reanudación histórica — JUG-016, 27/10/2026

- Pose recogida tendida y encare propios, dos transiciones recogidas por bando: 73 acciones/modelo. 69 curvas anteriores/rig/mallas/weights y fusiles independientes exactos. No volver al builder original solo: pipeline completo incluye build_prone_compressed.py antes de export_rifle_clearance.py.
- Posture preflight de la cápsula corporal y todas las fases del arma, alternativa recogida o rechazo con causa. Marcha retenida sin deslizarse, reintento y timeout 3 s simulados/BLOCKED; despejar antes recupera misma orden, después permite nueva orden. Pausa congela, muerte cancela. Salud no se pausa por rechazo; recarga legítima del apoyo actual puede continuar si cabe.
- Pose física/visual comparten fase por reloj. Godot conserva frame 0, por eso fases exportadas ahora 0..N; 28 perfiles/420 muestras por bando. Rodilla normal 9/29 y recogida 33/113; inversión conserva progreso. No sustituir por reproducción libre del clip ni usar matriz visual como autoridad. Transición recogida limpia encare aun con ataque activo y paga 25 ticks después.
- Objetivos previos al último sesgo de índice: test_prone 79/0, postura 24/0, asomo 54/0, integrada 30/0, DIVE 35/0. Cierre final congelado 1548/2 anteriores (RCP/cadera), cero errores/avisos durante suites y mismas fugas de cierre previas. Field 10 min / 6599 disparos / 285 DIVE: cero errores/huérfanos/violaciones. Import/smoke/once capturas revisadas pasan. Fuentes/activos sin cambios frente a manifiesto; leer logs/jug016/LEEME.md antes de continuar. No repetir validación sin nuevos cambios o razones.
- Apoyos nuevos recogidos estabilizados a 2 mm Blender; muñeca Godot peor ≈7 mm/3 mm, cumple 3 cm pero no ideal 2 mm en todos. Clips normales anteriores y cuerpo aimed siguen con defectos visuales, RCP/cadera abiertos. Preflight estático/cápsula no equivale a solver articulado. DIVE mantiene recorrido anterior.
- 100/100 volúmenes, tres mediciones aisladas 19,75 / 18,87 / 19,17 ms; mediana 19,17 supera 18,1 por 1,07. Rendimiento pendiente, sin afirmación de 60 FPS gráficos. Siguiente trabajo propuesto: perfil aislado de coste antes de agregar más IA, luego apoyos/cadera normales con su propio alcance.
- Evidencia/backups/manifiestos/métricas y once capturas en logs/jug016, tarjeta JUG-016 y D188–D190. No commits ni instalaciones.

## Reanudación histórica — JUG-015, 27/10/2026

- Campo principal integrado desde el primer botón. Lab habilita espacio de arma para todas las apariciones normales/de prueba y cuatro mapas públicos. Ensayo aislado mantiene ayudas explícitas; médico 99 cargas; campo con todas las IA. D184 sustituye el antiguo opt-in, no revertir leyendo la sección histórica.
- RifleEnvelope prepara seis piezas/perfil (21 perfiles, 151 muestras por modelo), prefiltro convexo conservador; muestras de encare/asomo/hombro por fases. Recarga por recorrido completo. Cache de resultado solo mismo frame/pose/perfil/extra. No mutar recursos compartidos ni leer huesos para física.
- WeaponComponent posee petición/plazo/commit de recarga; Lean retorna, FireControl gira gradualmente quieto según geometría local. Cambiar apoyo u obstruir interrumpe y paga todo el tiempo nuevo; muerte cancela. Postura autónoma respeta recarga activa. D185.
- CoverVolume ofrece puestos a 0,8 m; antes el cargador azul penetraba 1,5 cm al apuntar diagonal sobre pared baja. No desactivar consultas ni volver a 0,6 como arreglo de animación. D186.
- RVO se trababa a 0,65 m de un punto de rodeo: Locomotion termina su último tramo directamente, conservando inercia, cuerpo y espacio personal. Margen numérico 1 mm evita redondear por dentro de 0,75 m. Tráfico/avance originales pasan sin relajar criterios. D187.
- INT 30/0, arma 69/0, asomo 54/0, posturas 58/0; diez minutos de field final con 6737 disparos/285 DIVE, cero errores/huérfanos/violaciones. Integral congelada 1486/3: dos visuales previos y SIG-03c sin competir por turno. Preparación de este último corregida para solicitudes simultáneas reales: específica final 22/0. Runtime sin cambios tras integral/resistencia; no se repitió integral después del único ajuste de fixture. Consultar logs/jug015/LEEME.md. Dos fallos visuales previos continúan; no declarar suite enteramente verde.
- Coste final 100/100 volúmenes, tres muestras aisladas 17,99 / 18,26 / 18,38 ms, mediana 18,26: supera 18,1 por 0,16 ms. No elegir la mejor muestra ni afirmar 60 FPS gráficos. F1/F1-4 abiertos.
- Próximo incremento propuesto: recogida tendida y apoyos/transiciones en el mismo campo, con datos exportados después de Blender; presupuesto de rendimiento sigue como deuda explícita. Pipeline: build_soldiers.py → build_compressed_pose.py → export_rifle_clearance.py → import Godot; este incremento no modificó los seis assets anteriores.
- Evidencia/diff/diagnósticos/manifiestos en logs/jug015; nueve capturas revisadas. No commits. Estado completo en ESTADO.md y contratos D184–D187.

## Reanudación histórica — JUG-014, 27/10/2026

- Pedido de realizar los tres puntos completado y verificado en el laboratorio: calibración de ambos fusiles, clips recogidos Blender con manos horneadas y movimiento real por puerta/muro/giro/inercia. F1/F1-4 siguen abiertos; no activar globalmente por asumir que la tarjeta termina el hito.
- Cinco clips por bando; encare con 37 muestras reproducidas en 25 ticks. RifleEnvelope lee cajas exportadas en coordenadas Soldier, incluyendo recorrido de encare, sin leer huesos para física. WeaponComponent anticipa recorrido frontal durante recogida, mantiene histéresis y bloqueo de FireControl. Volumen físico solo mundo capa 1, opt-in existente.
- Lab conserva radio/celda 0,50/0,25 por defecto. Solo nueva escena usa 0,35/0,05, a juego con la cápsula real; puerta mantiene 1 m. Al hornear se ajusta celda del mapa compartido, restaurada por el siguiente laboratorio. No cambiar evitación/colisiones/navegación de mapas generales sin nueva tarjeta.
- WS 16/0, WCM final 20/0, REV 31/0; manos Godot peor ≈1,9 mm, seis ciclos cierran exactamente. Verificación independiente de exportaciones: 64 clips anteriores por modelo, mallas y bind pose sin diferencias; fusiles GLB idénticos. Fuentes y respaldos en logs/jug014, .gdignore.
- Suite inicial 1455/3 incluía atasco TRF-04 1,2 s; tráfico aislado 19/0 y repetición integral 1455/2 anteriores con TRF-04 0,1 s. Conservar incidencia intermitente, no declarar arreglado tráfico ni suite totalmente verde. Se mantienen ART6-02 y ART2-04 previos y avisos de cierre. Resistencia nueva 10 min/112 DIVE/1157 disparos sin errores/huérfanos/violaciones; no repetir sin nuevos cambios. Import/smoke/capturas pasan; ocho imágenes revisadas, estados reales de guardia/encare.
- 100 normales/30 s/semilla 20261026: medición aislada 17,04 ms/paso, bajo 18,1. Una ejecución, sin dibujado ni 100 consultas de volumen. Primer benchmark quedó superpuesto con una prueba y se descartó; no usarlo para aceptación ni promediarlo.
- Pipeline: después de regenerar con build_soldiers.py, ejecutar build_compressed_pose.py e importar Godot. No rehacer todo para un cambio de pose rutinario: el segundo script conserva los clips previos. Datos, procedencia y límites en assets/characters/README.md y logs/jug014/LEEME.md. D182/D183 y contratos actualizados.
- Próximo incremento: integración de recogida con asomo/recarga y transiciones de postura, más pose recogida tendida/obstáculos bajos-altos. Sigue solo en laboratorio. Revisar código/ESTADO/cambios del usuario antes de editar; no crear commits.

## Reanudación histórica — JUG-012/JUG-013, 27/10/2026

- Pedido doble del usuario: crear soldados de vida infinita para ambos bandos y luego continuar laboratorio de cañón/recogida. JUG-012 verificada; JUG-013 verificada como primer laboratorio opt-in. No repetir validación aceptada sin nuevo cambio.
- JUG-012: Prueba azul (6)/Prueba rojo (7), clic en suelo, cancela igual que normales; HealthComponent.invulnerable por instancia, false por defecto. HUD identifica vida infinita; impactos efectivos 0, supresión/IA/recarga/collisions intactos. Matriz 20/0.
- JUG-013: menú nuevo laboratorio independiente, dos unidades iniciales de prueba. Consulta esfera barrida contra mundo capa 1, inicio solapado separado; COMPRESSED con transición/velocidad y salida con histéresis. FireControl impide llamada directa sin munición/RNG/evento y sin adelantar origen. Visual HIGH provisional; diagnóstico de alcance. Desactivado fuera del laboratorio. Matriz ampliada 16/0, import/smoke y capturas pasan.
- Escena heredada con script reemplazado dejó 54 objetos al cierre; se cambió a escena independiente basada en nodos del laboratorio, sin tocar escena de posturas. Target WS final sin stderr; logs fallidos iniciales conservados como diagnóstico.
- Primer suite 1403/3: ART6-02 y ART2-04 anteriores, más test_boot que esperaba tres botones. Expectativa actualizada a cuarto laboratorio. Suite final 1403/2 anteriores, ningún error/aviso durante suites; avisos previos de cierre. Nueva resistencia final con invariantes de invulnerabilidad/encare: 10 min/112 DIVE/1231 disparos, cero errores/huérfanos/violaciones. Mediana 100 efectivos ordinarios 16,93 (17,03/16,76/16,93), dentro de 18,1; volumen desactivado en ese benchmark, sin gráficos. No repetir field ya pasado salvo nuevo cambio funcional: 10 min/316 DIVE, cero errores/huérfanos/violaciones. Weapon_space inicial 10 min/103 DIVE y 1507 disparos también pasó, pero se conserva aparte del final con invariantes nuevos.
- Logs `logs/jug012/` y `logs/jug013/`, manifiesto fuente, tarjetas JUG-012/013 y D180/181. Capturas finales revisadas (cámara/leyenda ajustadas para ver al soldado detrás del muro).
- Próximo: clip/pose comprimida real con manos/arma coherentes y calibración de volumen antes de habilitarlo en todos los mapas. F1/F1-4 y 60 FPS gráficos siguen abiertos. No crear commits.

## Reanudación histórica — JUG-011 retoma, 27/10/2026

- JUG-011 verificada; OPT-03 pasa: A/B completo contra JUG-010, B 17,21/16,63/17,15 y O 15,54/16,18/15,81; medianas 17,15→15,81, mejora 1,34 ms (7,81 %), sin relajar objetivo 17,6. No repetir benchmarks salvo cambio/fallo nuevo.
- Nueva optimización solo CoverDebugView: snapshot copiado exacto cada cuadro de filas, candidatos/colores y rutas. Conserva ImmediateMesh si el resultado es idéntico. Sigue leyendo caducidad/revisión y selección/movimiento; sin depender de señales ni cachear decisiones de CoverService. D179 y tarjeta `docs/tareas/JUG-011.md`.
- Perfil identificó vista 1,29 de 1,58 ms de Presentation; final vista 0,88, Presentation 1,12 y 35 envíos/600 cuadros. Buffer completo de vértices descartado por coste; evidencia `logs/jug011/presentation/LEEME.md`. Tres optimizaciones previas de clips/cargador/límite conservadas.
- Regresión ampliada 18/0, import/smoke pasan. Diez capturas, cinco pares exactamente iguales por SHA256; revisión gráfica de reservado/cambiado/oculto correcta. Suite final 1369/2 anteriores, sin regresiones nuevas ni errores/avisos durante suites; avisos de cierre previos conservados. Field final pasa: 10 min simulados, 303 DIVE, cero errores/huérfanos/violaciones, salida 0/stderr vacío. Cuatro scripts de juego activos coinciden con candidato medido por SHA256; diff revisado.
- Snapshots: `perf_ab/baseline` control original del A/B, `perf_views/optimized` candidato; `perf_views/baseline` control solo gráfico con vista original. Scripts separados, manifiestos SHA256 incluyen CoverDebugView, assets/imported enlazados y `.gdignore`; no importar snapshots. Código activo de juego debe coincidir con candidato medido.
- Siguiente, sin repetir pruebas ya aceptadas: laboratorio de guardia recogida y espacio real del cañón. F1/F1-4 abiertos; Unreal pausado. Defectos previos de RCP/cadera, avisos al cerrar suite y 60 FPS gráficos pendientes. No crear commits.

Los apartados siguientes conservan el historial.

## Reanudación histórica — JUG-010, 26/10/2026

- F1-4c verificado. D177 y `docs/tareas/JUG-010.md`. LOW/SLUNG 6 m/s, HIGH/AIM 1,6 por definición; transición conserva mínimo; Locomotion único escritor de velocidad, desacelera con inercia. is_aim_ready exige velocidad ≤ AIM +0,05.
- RUN de traslado baja y libera retención previa; TACTICAL apunta salvo máscara. hold explícito en RUN sigue preparando, ahora limita paso. Fuego en marcha conserva destino; perder blanco paga retención y bajada antes de acelerar. Sprint/catch_up no saltan bajada. Visual usa run/walk_low según velocidad; subida temporizada, sin capas F2.
- Integración detectó HIGH por reserva remota (CF-12): corregido a CoverService.is_in_cover, muestreo 15 ticks. MD-01 ahora líder WALK para conservar proximidad a HIGH, sin relajar guardia/mirada. Logs `initial_*` son previos y field inicial interrumpido: no cuentan como aceptación.
- Verificado: matriz ampliada `pace_final.log` **19/0**, cobertura frontal 34/0, avance/disciplina 29/0, arma 20/0, marcha/subida 32/0, fuego en marcha 19/0. Captura Forward+ revisada `logs/jug010/capture/carry_pace.png`. Apoyo de pies durante subida provisional hasta F2; ciclos estables sí escalan a velocidad real.
- Final: suite **1341/2 previos**, import/smoke/captura salida 0; cuatro soaks --dives **40 min y 943 DIVE**, cero errores/huérfanos/violaciones. Benchmark 100 efectivos: 18,42 / 17,66 / 18,01 ms/paso, mediana **18,01** (+1,75 % frente a 17,70, +1,91 sobre 16,1), dentro de topes JUG-002 por mediana. Logs finales sin prefijo `initial_` en `logs/jug010/LEEME.md`. Persisten avisos previos al cerrar suite.
- Archivos: WeaponDefinition/WeaponComponent, Locomotion/Soldier/SoldierVisual, comentarios FireControl; tests carry_pace, gait_and_raise, moving_fire y advance_flow; capture_carry_pace. Copias iniciales de cinco scripts en `logs/jug010/before/` excluidas por `.gdignore`.
- Siguiente: **optimización acotada para recuperar margen** antes de recogida/cañón (solo 0,09 ms hasta 18,1 acumulados). Inspeccionar coste por soldado y consulta de guardia; medir antes/después, preservar conducta y comprobar presupuesto con tres corridas de 100 efectivos. Luego laboratorio de recogida con espacio físico real, antes de nuevas animaciones/interiores. F1-4 y F1 abiertos; Unreal pausado; retroceso/fatiga/giro y objetivo 60 FPS con gráficos pendientes. La base de F1-5 por velocidad ya está en JUG-009: no duplicar. Dos defectos visuales y avisos al cerrar suite permanecen.

Los apartados siguientes conservan el historial.

## Reanudación histórica — JUG-009, 26/10/2026

- F1-4b, incremento de balanceo/asentamiento verificado. `WeaponDefinition` aporta parámetros inmutables; `WeaponComponent` conserva velocidad equivalente por instancia y reloj; `FireControl` combina con otros factores y elimina penalización fija por fuego en marcha. D176 y `docs/tareas/JUG-009.md`.
- La referencia 1,6 m/s conserva ×2,5; memoria baja 3,2 m/s por segundo. Al detenerse no restaura precisión de inmediato; STOP repetido no borra, pausa congela. HUD informa «asentando puntería» cuando quieto. Sin animación nueva de cañón.
- Verificado: matriz 16/0; suite 1323/2 previos (ART6-02, ART2-04); import/smoke/captura salida 0. Captura renderizada revisada `logs/jug009/capture/stability.png`: RUN tarda más que WALK. Avisos de recursos al cerrar suite siguen abiertos.
- Resistencia completa: cuatro laboratorios con --dives, 40 min y 1010 DIVE, cero errores/huérfanos/violaciones. Rendimiento sin dibujado de 100 efectivos: 17,70 / 17,71 / 17,51 ms/paso, mediana 17,70 (+8,79 % frente a 16,27 y +1,60 ms sobre 16,1): dentro de topes JUG-002. No mide 60 FPS con gráficos ni aísla coste directo; resultados en `logs/jug009/LEEME.md`.
- Archivos: `game/combat/weapon_definition.gd`, `weapon_component.gd`, `fire_control.gd`, `game/ui/hud.gd`, `tests/suites/test_weapon_stability.gd`, aserción de composición `test_dive.gd`, `tools/capture_weapon_stability.gd`. Copias previas en `logs/jug009/before/` excluidas con `.gdignore`.
- Siguiente: límites de movimiento por guardia, con laboratorio antes de añadir recogida/cañón en espacios estrechos. F1-4 y F1 siguen abiertos; Unreal pausado. Fatiga, balanceo por giro y retroceso siguen pendientes.

Los apartados siguientes conservan el historial.

## Reanudación histórica — JUG-008 verificada, 26/10/2026

- F1-4a: WeaponComponent posee guardia LOW/HIGH/AIM, destino, preparación y retención. Refleja SLUNG/UNAVAILABLE existentes de Soldier. FireControl solicita/consulta, Visual presenta; HUD muestra el estado real. D175 y `docs/tareas/JUG-008.md`.
- WALK ya no concede encare gratis: al atacar desde arma baja hay que preparar 25 ticks (≈0,42 s). Sprint baja sin retención gratuita; cambiar al suelo exige encarar otra vez. RUN conserva el trote al hombro. Sin cambios de precisión, velocidad, salud o inventario.
- Validación: matriz 20/0; suite 1308/2 previos (ART6-02, ART2-04); import/smoke/captura pasan. Cuatro resistencias con `--dives`: 40 min, 1025 DIVE, cero errores/huérfanos/violaciones. Mediana 16,27 ms/paso con 100 efectivos sin dibujado, dentro de presupuestos. Avisos de recursos al cerrar suite y 60 FPS con gráficos siguen pendientes.
- Evidencia y reproducción: `logs/jug008/LEEME.md`; captura revisada `logs/jug008/capture/ready.png`; prueba `Godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite test_weapon_ready`. Prueba manual en `docs/PRUEBAS-MANUALES.md`.
- Siguiente incremento: **F1-4b**, calibrar transiciones y límites por guardia con efecto medible. Evaluar recogida con cañón/espacio real en laboratorio antes de añadir estado y clip. Leer PLANIFICACION-NUEVA §4.2, WeaponComponent/FireControl y contratos; no duplicar autoridad ni atribuir preparación al clip. F1-4 completo y F1 siguen abiertos; Unreal pausado.
- Archivos principales: `game/combat/weapon_component.gd`, `fire_control.gd`, `game/units/soldier.gd`, `soldier_visual.gd`, `content/maps/labs/lab.gd`, `game/ui/hud.gd`, `tests/suites/test_weapon_ready.gd`, `tools/capture_weapon_ready.gd`.

Los apartados siguientes conservan el historial; el primer incremento del eje de arma ya está verificado.

## Reanudación histórica — JUG-007 verificada, 26/10/2026

- F1-3 queda cubierto por JUG-006 (retorno con coste) y JUG-007 (lanzarse desde carrera con inestabilidad). F1 completo sigue abierto; Unreal pausado.
- Control nuevo: seleccionar, doble clic derecho a destino despejado, **Z cuando ya corre**. Requiere velocidad real ≥2,4 m/s y cuerpo disponible. Descenso en 0,6 s, velocidad/colisión de Locomotion; recuperación de dispersión relativa al valor tendido ×2 a ×1 en 1 s. HUD distingue descenso y recuperación. Z quieto/andando se rechaza sin interrumpir la orden.
- MOVE revierte desde la pose alcanzada antes de salir; STOP no suspende cuerpo ni reinicia descenso; incapacidad limpia acción/recuperación. Compromiso de quedar tendido bloquea postura/asomo autónomos, pero otra acción de movimiento/postura/rescate puede liberarlo. La IA del producto no decide lanzarse todavía.
- Evidencia: test_dive 35/0, suite 1289/2 previos, cuatro soaks con --dives (40 min, 1028 acciones) OK. 100 efectivos: mediana 17,21 ms/paso sin dibujado, dentro de presupuestos. Import/smoke/captura pasan; ver `docs/tareas/JUG-007.md` y `logs/jug007/LEEME.md`.
- Captura reproducible: `Godot --fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_dive.gd -- logs/jug007/capture`; revisada para azul y rojo.
- Siguiente incremento: **F1-4, eje del arma**. Inspeccionar Carry de SoldierVisual, is_shouldered/tiempos de FireControl y WeaponComponent antes de crear tarjeta. No duplicar estado ni mover salud/daño a animación.
- Limitaciones: clip provisional acelerado, cápsula conservadora hasta finalizar, sin salto balístico/ragdoll; dos defectos de pulido y avisos de recursos al cerrar suite siguen abiertos. No retomar pulido fino de manos ni Unreal.

Los apartados siguientes son históricos; F1-3b ya se implementó y verificó.

## Reanudación histórica — Godot, JUG-006 verificada (26/10/2026)

- JUG-005 cerrada por D172: corregida la carga de benchmark (100 efectivos), A/B secuencial 17,41 ms con frenada vs 17,55 inmediata, dentro de límites. No importar `logs/jug005/perf_ab_runtime`: contiene junctions de recursos y copias de código solo para runtime.
- JUG-006/F1-3a verificada: MOVE/esprint a mitad de bajada no cancela gratis. Se incorpora desde la pose alcanzada antes de avanzar/disparar, consume el tiempo ya invertido y no reinicia con MOVE repetido. Posture conserva autoridad y Visual invierte desde el cuadro actual.
- Matriz específica 24/0; suite completa 1249/2 previos; cuatro soaks 10 min OK; mediana 16,54 ms/paso con 100 efectivos. Import/smoke/captura pasan. Ver `docs/tareas/JUG-006.md` y `logs/jug006/LEEME.md` para comandos y límites.
- Visual reproducible: `Godot --fixed-fps 60 --path . --resolution 1280x720 --script res://tools/capture_posture_interrupt.gd -- logs/jug006/capture`; imagen `capture/interrupt.png`.
- Siguiente incremento: F1-3b, tirarse al suelo desde carrera y recuperación de puntería, con tarjeta propia. No hay todavía mando de dive ni movimiento agachado. F1-3 y F1 siguen abiertos.
- Persisten dos fallos de pulido (RCP/cadera) y avisos de recursos al cerrar suite. Unreal sigue pausado (D165); no retomar dedos/pulido gráfico.

Los apartados siguientes son históricos; las dudas de rendimiento de JUG-005 ya quedaron resueltas.

## Reanudación histórica — Godot, JUG-005 (26/10/2026)

Unreal sigue pausado (D165). Continuación de la implementación parcial de Claude: STOP/ATTACK/SUPPRESS con frenada residual y animación por velocidad. Código y regresiones terminados; cuatro soaks pasan. Rendimiento pendiente: 17,46 ms/paso frente a 15,87 históricos (+10,02 %); no dar por aceptado STOP-09. Consultar ESTADO y JUG-005.

- Controles: clic derecho para correr, doble clic para esprintar, Mayús + clic para andar, Mayús + doble clic para andar táctico, Espacio para frenar.
- Probar STOP en campo abierto; atacar un blanco lateral durante la marcha; repetir con dos soldados en marcha táctica. El HUD distingue frenando y andando.
- Suite final: 1232 comprobaciones, dos fallos de presentación ya registrados (ART6-02 y ART2-04). Primera corrida mostró además TRF-04 con atasco de 1,6 s; no reapareció en cinco corridas aisladas válidas ni en la suite final. No bajar su umbral.
- Logs y capturas: `logs/jug005/`. La carpeta `resume_baseline` contiene fuentes previas y `.gdignore`; no quitarlo ni importar esas copias.
- Primero: comparar rendimiento A/B en condiciones aisladas y corregir la preparación del medidor (pide 100 pero crea 98). Siguiente incremento funcional propuesto: F1-3, coste de cambios de postura, con tarjeta propia tras contrastar Posture y sus tiempos actuales. F1 completo no está terminado. Esperas `held`, rescate y salida de avance siguen con parada inmediata.
- No retomar el pulido de Unreal ni de dedos; mantener prioridad de jugabilidad. Pendiente aceptación del usuario de la sensación de marcha/frenada.

El material siguiente conserva el historial del laboratorio Unreal, no el trabajo activo.

## Avance histórico — primera caminata armada, 25/10/2026

- **Hito y tarjeta activos:** UEA-004 en curso sobre base UEA-003; primer contacto dinámico caminando.
- **Última entrega comprobada:** ambos soldados caminan con AK-74/AK-24 unidos a Spine2. Postura previa trasladada con el torso y resuelta por Control Rig en cada fotograma; clips guardados y escena reproducida.
- **Versión / renderer / backend:** Unreal 5.8.4, RigVM en commandlet NullRHI para hornear; editor/PIE para revisar.
- **Escena principal y comando:** /Game/AnimationLab/Maps/ArmedWalkChestLocalPreview -> Simular. No usar ArmedWalkPreview, que conserva la versión rechazada. Editor quedó simulando la escena corregida.
- **Implementado y validado:** dos clips Walk_Rifle_ChestLocal_Red/Blue (124 fotogramas cada uno), únicamente pistas de brazos/manos modificadas. Arma posee contactos relativos a torso; IK mueve brazos. Actor de fusil unido al hueso Spine2 con escala relativa 0,01 para compensar raíz 100. Sin ciclo mano-arma.
- **Implementado sin validar:** IK procedural durante ejecución, transición armado/desarmado, sprint con arma al costado, apuntado, recarga, física y contacto de superficies completo. Esta entrega hornea resultados de IK; NO es todavía el sistema procedural de ejecución solicitado.
- **Pruebas ejecutadas y resultado:** build_armed_walk.py PASS y validate_armed_walk.py PASS (61 poses comprimidas por cuerpo). Error de muñeca máximo 0,00277 cm; locomoción raw idéntica; desviación comprimida máxima 0,367 cm dentro de tolerancia 0,5 cm. Ningún error de escala ósea >0,02. Revisadas front_fixed.png y close_fixed.png en dos tiempos de PIE.
- **Evidencia:** Evidence/ArmedWalk/{build.json,build.log,validation.json,validation.log,preview_build.log,front_fixed.png,close_fixed.png}. front.png y BeforeParentFix corresponden al fallo descartado.
- **Limitaciones conocidas:** sujeción gruesa legible a distancia RTS; no certifica ausencia de penetración ni presión/contacto de cada dedo. No retocar dedo por dedo. Captura cercana muestra que aún hay que revisar orientación/apoyo de la mano de soporte del azul. Fusil sin colisión/física en esta prueba. Trayectoria original reinicia al repetir el ciclo. Clips/mapa originales rechazados quedan preservados, no conectarlos.
- **Decisiones nuevas:** D163, validar primero contacto relativo al torso en clips horneados antes de implementar la capa procedural de ejecución. Corregida actualización jerárquica: importar pose con propagación y reponer controles FK locales cada frame; sin ello los dedos conservaban transformaciones globales y deformaban la malla.
- **Próximo incremento concreto:** comprobar orientación gruesa de mano de soporte azul y trasladar el esquema torso -> arma -> objetivos IK a una capa de ejecución común; después añadir correr con arma lateral. No declarar terminado UEA-003/004.
- **Punto de reanudación y archivos relevantes:** tools/build_armed_walk.py, validate_armed_walk.py, create_armed_walk_preview.py; Evidence/Weapons/posture.json; CR_SoldierRed/Blue originales intactos. No regenerar assets mientras el editor los tenga cargados: Windows devuelve Error 32. El editor oculto PID 30052 no tiene MainWindowHandle y CloseMainWindow devolvió false; no se forzó cierre. No Trello ni commits.
## Avance histórico — alineación y raíz del retarget, 25/10/2026

- **Hito y tarjeta activos:** UEA-003 en curso; base Walk/Run compartida, previa al arma.
- **Última entrega comprobada:** regenerados cuatro clips con pose alineada; capturas PIE desde atrás/lateral y frente muestran brazos acompañando locomoción y sin el equipo suspendido sobre el rojo.
- **Versión / renderer / backend:** Unreal 5.8.4; commandlet NullRHI para regresión, editor gráfico para PIE.
- **Escena principal y comando:** abrir /Game/AnimationLab/Maps/LocomotionPreview y Simular. El editor quedó en Simular; detener antes de editar.
- **Implementado y validado:** generador elimina operaciones anteriores antes de añadir cinco operaciones únicas (había 17 en rojo y 13 en azul); raíz fuente root, destino SoldierRig y pelvis Hips explícitos, altura raíz al suelo. Pose destino reiniciada y autoalineada por cadenas. Se conserva adaptación de unidades D161.
- **Implementado sin validar:** contacto de pies en todo el ciclo, arranque/frenada/giro, arma, manos sobre fusil, animación de equipo vinculada al torso en todas las poses, rendimiento RTS.
- **Pruebas ejecutadas y resultado:** generación completada sin excepción Python. validate_locomotion_units.py pasa cuatro casos: 244 poses/976 longitudes, cinco operaciones únicas por cuerpo y altura absoluta de raíz <0,01 cm. PIE reiniciado dos veces y capturas revisadas.
- **Evidencia:** Evidence/Locomotion/unit_validation.json, retarget.json, preview_aligned.png y preview_aligned_front.png. preview_playing.png pertenece a la versión anterior con equipo elevado y brazos abiertos.
- **Limitaciones conocidas:** clips relajados, sin arma; trayectoria del clip se reinicia al repetir, no hay navegación ni Motion Matching conectado. Alineación visual revisada en capturas, sin aceptación de todo el ciclo o deslizamiento medido. Parte del corredor azul sale del encuadre en captura frontal.
- **Decisiones nuevas:** D162, generación determinista de pila de operaciones y raíces explícitas para evitar acumulación y elevación de equipo. Eliminar/recrear operaciones se limita a retargeters generados, no a rigs de usuario.
- **Próximo incremento concreto:** vincular AK-74/AK-24 a cuerpo y superponer postura armada sobre base de locomoción, con contactos compartidos y perfiles de arma; revisar primero caminar y luego correr con arma a un costado. Mantener UEA-003 abierta para apoyos/transiciones.
- **Punto de reanudación y archivos relevantes:** tools/build_soldier_locomotion_retarget.py, validate_locomotion_units.py; LocomotionPreview; LS_WeaponPostureLab conserva postura y controles anteriores como referencia de contactos. No Trello ni commits.
## Avance histórico — escala corregida y reproducción comprobada, 25/10/2026

- **Hito y tarjeta activos:** UEA-003 en curso, locomoción compartida en laboratorio.
- **Última entrega comprobada:** cuatro clips Walk/Run corregidos para ambos cuerpos; mapa LocomotionPreview creado y ejecutado en Simular.
- **Versión / renderer / backend:** Unreal 5.8.4; validación NullRHI y revisión gráfica del editor. Sin cambio del juego Godot.
- **Escena principal y comando:** abrir /Game/AnimationLab/Maps/LocomotionPreview y Simular. Cuatro actores Red_Walk, Red_Run, Blue_Walk, Blue_Run; reproducción con trayectoria original en bucle, no controlador de navegación.
- **Implementado y validado:** restauración de escala de raíz del FBX y conversión inversa de traslación local de pelvis en clips generados. 244 poses y 976 comparaciones de longitud de segmentos, error máximo 0,0000181 cm. Desactivados bForceRootLock/bEnableRootMotion heredados; el bloqueo RefPose hundía la reproducción. PIE muestra piernas completas y desplazamiento de los cuatro soldados.
- **Implementado sin validar:** calidad artística completa, contactos de pies, dirección respecto al gameplay, continuidad del bucle, brazos y equipo accesorio; no hay armas dinámicas ni física nueva.
- **Pruebas ejecutadas y resultado:** diagnose_locomotion.py confirma raíz de referencia 100 frente a 1 en retarget. validate_locomotion_units.py pasa cuatro casos (61 poses cada uno). StartPIE y capturas MCP ejecutadas. Guardado de cuatro clips confirmado true.
- **Evidencia:** Evidence/Locomotion/{diagnosis.json,unit_validation.json,retarget.json,preview_playing.png}; preview.png y preview_root_unlocked.png son capturas previas a reiniciar reproducción y muestran el fallo anterior. BeforeScaleFix conserva copia de recursos anteriores.
- **Limitaciones conocidas:** en captura final hay accesorios separados del cuerpo y brazos abiertos, especialmente rojo. La preservación de longitud NO valida skinning de accesorios ni pose de brazos. La trayectoria se reinicia al repetir el clip. No declarar locomoción profesional terminada.
- **Decisiones nuevas:** D161, adaptar unidades en los clips generados sin modificar esqueleto compartido, modelos, rig ni posturas previas. El generador regenera desde fuente antes de convertir; la conversión aislada no debe aplicarse dos veces.
- **Próximo incremento concreto:** alinear pose de referencia fuente/destino y revisar huesos no mapeados del equipo; comparar frontal/lateral. Después conectar arma y apoyo de manos, y medir apoyos.
- **Punto de reanudación y archivos relevantes:** tools/{build_soldier_locomotion_retarget,diagnose_locomotion,validate_locomotion_units,create_locomotion_preview}.py. Editor quedó en Simular en LocomotionPreview. Detener PIE antes de editar. El script de creación rechaza sobrescribir mapa existente. No Trello ni commits.
## Avance histórico — retarget de locomoción, 24/10/2026

- **Hito y tarjeta activos:** UEA-003 en curso; primer incremento caminar/correr común autorizado.
- **Última entrega comprobada:** Game Animation Sample descargado; dos clips y dependencias migrados. Cuatro AnimSequence generadas y evaluadas, todavía NO aceptadas por proporciones.
- **Versión / renderer / backend:** Unreal 5.8.4, editor commandlet; Motion Warping y Physics Control habilitados. No se ejecutó física nueva ni Motion Matching.
- **Escena principal y comando:** AnimationLab.uproject; UnrealEditor-Cmd -ExecutePythonScript=tools/build_soldier_locomotion_retarget.py -unattended -nop4 -nosplash -log (usar rutas absolutas).
- **Implementado y validado:** carga de assets, 21 cadenas por cuerpo, operaciones por defecto de retarget, generación de cuatro clips y evaluación en cuatro tiempos. Caminar 4,1 s; correr 2,9 s. Reejecución reutiliza rigs, no los elimina.
- **Implementado sin validar:** aceptación visual y transferencia anatómica. Las posiciones evaluadas muestran pies a menos de pocos centímetros de Hips: resultado sospechoso de escala/traslación, NO locomoción utilizable aún.
- **Pruebas ejecutadas y resultado:** generación y muestreo completados sin excepción Python; inspección numérica RECHAZA aceptación de proporciones. No se realizó revisión gráfica de estos clips. Advertencia de API batch obsoleta, todavía soportada.
- **Evidencia:** unreal/AnimationLab/Evidence/Locomotion/retarget.json y retarget_build.log. Cuatro recursos en Content/AnimationLab/Locomotion/{Red,Blue}.
- **Limitaciones conocidas:** clips relajados sin agarre de armas, sin arranques/frenadas/giro, sin IK de suelo ni ragdoll nuevo. No conectar todavía al laboratorio armado. La salida 0 del proceso no certifica calidad.
- **Decisiones nuevas:** D160, muestra oficial como base de prueba; implementación permanece aislada de Godot.
- **Próximo incremento concreto:** comparar transformaciones locales/escalas y pose de referencia entre fuente, destino y clips; resolver pies colapsados antes de visualizar e integrar armas.
- **Punto de reanudación y archivos relevantes:** tools/build_soldier_locomotion_retarget.py; IK_SoldierRed/Blue y RTG_UEFN_to_SoldierRed/Blue. Preservar HandContactStable, CR_Soldier y LS_WeaponPostureLab. No Trello.
## Entrega histórica — fusiles reales y postura RTS, 24/10/2026

- **Hito y tarjeta activos:** UEA-004 en curso por prioridad explícita del usuario; se pospone el refinamiento individual de dedos de UEA-002.
- **Última entrega comprobada:** AK-74 del rojo y AK-24 del azul exportados desde modelos_3d/armas e importados con materiales. LS_WeaponPostureLab aplica 136 claves constantes: postura armada de pie, cuatro objetivos IK y cierre simple reutilizado por cuerpo.
- **Versión / renderer / backend:** Unreal 5.8.4, renderer del editor; VM con NullRHI. Godot y Chaos sin cambios.
- **Escena principal y comando:** abrir unreal/AnimationLab/AnimationLab.uproject, mapa AnimationLab, Simular. WeaponPosturePreview reproduce LS_WeaponPostureLab. ArmRigPreview anterior conserva su secuencia pero tiene autoplay desactivado.
- **Implementado y validado:** fusiles de 92/80 cm y eje +Y verificados en bounds importados; cuatro muñecas alcanzan objetivos con error <0,00001 cm en VM, sin estirar huesos. Postura específica por alcance, yaw -25 rojo/-50 azul. Revisión gráfica cercana de cada cuerpo y distante RTS realizada; rojo usa foregrip, azul sostiene guardamanos por debajo.
- **Implementado sin validar:** contactos durante locomoción, apuntado, recarga y física. No hay comprobación automática de colisiones entre superficies; el agarre conserva irregularidades de dedos a corta distancia y no se declara aceptación artística completa de UEA-004.
- **Pruebas ejecutadas y resultado:** exportación Blender salida 0; importación nativa de ambos FBX; prepare_weapon_posture.py commandlet salida 0 y WEAPON_POSTURE PASS para cuatro muñecas; simulación y capturas revisadas. Recursos y materiales guardados, archivos en disco comprobados.
- **Evidencia:** unreal/AnimationLab/weapon_export.log, weapon_posture.log, SourceAssets/Weapons/manifest.json, Evidence/Weapons/{posture,sequence_created,red_keys,blue_keys,actors,saved}.json, standing.png, view_0.png, blue_close.png, view_2.png. view_1.png tiene recorte cercano de cámara y NO representa ausencia del arma: usar blue_close.png.
- **Limitaciones conocidas:** fusiles son actores estáticos colocados en coordenadas de mundo, no siguen aún un socket animado. El intento de parent en add_to_scene_from_asset no produjo el desplazamiento esperado; se corrigió con transformación mundial completa. set_actor_transform reinició rotación al omitirla: siempre proporcionar location/rotation/scale. El pose solver es común y las medidas son perfiles, pero la reproducción actual es una postura constante.
- **Decisiones nuevas:** D158, priorizar silueta RTS con armas reales; no dedicar más trabajo a cada dedo.
- **Próximo incremento concreto:** arma vinculada al movimiento del cuerpo y transición reposo/desplazamiento, preservando estos dos contactos. No presentar la postura estática como locomoción profesional terminada.
- **Punto de reanudación y archivos relevantes:** tools/export_unreal_weapons.py; Scripts/prepare_weapon_posture.py genera Evidence/Weapons/posture.json; Scripts/apply_weapon_posture.py recibe BODY, PROFILE y BINDING. Bindings explícitos en sequence_created.json; nunca inferir bando por el orden de get_bindings. No Trello.
## Entrega histórica — orientación y agarre calibrado, 24/10/2026

- **Hito y tarjeta activos:** UEA-002 en curso; orientación de muñeca y transferencia de agarre verificadas. Aceptación artística completa pendiente.
- **Última entrega comprobada:** LS_ArmRigLab utiliza la pose de dedos/pulgar del estudio HandContactStable, evaluada a 1,25 s, en los controles FK existentes. Muñecas orientadas con palma hacia el centro y metacarpos hacia delante (+Y). Ocho claves de muñeca y 300 de dedos actualizadas; posiciones de objetivos de brazo conservadas.
- **Versión / renderer / backend:** Unreal 5.8.4, editor / NullRHI para VM, Chaos sin cambios; Godot intacto.
- **Escena principal y comando:** AnimationLab.uproject / AnimationLab / Simular. Bucle ~4 s, inicio 0 y velocidad 1 guardados. Se deja la simulación activa tras entrega (preview_running.json).
- **Implementado y validado:** cuatro manos reproducen las rotaciones locales del clip calibrado con error <0,00001 grados, traducciones locales conservadas, alineación de palma/dirección >0,999 medida sobre la muñeca ejecutada por VM, 20 repeticiones sin deriva. Revisión visual de ambos cuerpos: descartada orientación hacia abajo por flexión excesiva de muñeca; versión final hacia delante.
- **Implementado sin validar:** contacto con arma real, colisiones dedos/arma, límites de muñeca y reparto de pronación por antebrazo, pose abierta normalizada, locomoción/física. El azul aún tiene una silueta de agarre irregular; no declarar calidad artística final.
- **Pruebas ejecutadas y resultado:** calibrate_native_grip.py en UnrealEditor-Cmd -run=pythonscript -unattended -nullrhi -nosound, salida 0, cuatro casos PASS; py_compile de los dos scripts nuevos. Las 64 pruebas anteriores se conservan, no se repitieron en esta iteración porque no se alteraron los grafos.
- **Evidencia:** native_grip_validation.log; Evidence/Hands/GripNative/{targets,validation,keys,wrist_keys_final,final_save}.json; forward_grip_0.png (rojo), forward_grip_1.png (azul). grip_0/1.png son la orientación vertical descartada. Capturas temporales a inicio 1 s/velocidad 0,001, restaurado 0/1.
- **Decisiones nuevas:** D157, reutilizar rotaciones de agarre calibrado por cuerpo; orientación por marco común de palma. No reexportar modelos ni reemplazar rigs probados.
- **Próximo incremento concreto:** probar contacto contra una empuñadura visible y corregir oposición/contorno del azul y orientación de muñeca con referencia al objeto. Antes de avanzar a locomoción, completar referencia común y aceptación de UEA-002.
- **Punto de reanudación y archivos relevantes:** Scripts/calibrate_native_grip.py genera perfiles; key_native_grip.py recibe BODY, TARGETS y ARM_KEYS del reporte Evidence/Hands/Native/sequence_refresh.json. TARGETS proviene de GripNative/targets.json. key_finger_preview.py es la demostración genérica anterior y sobrescribe esta calibración: no usar para la entrega actual. Respaldo de secuencia en GripNative/LS_ArmRigLab_before.uasset. No modificar Trello.

## Entrega histórica — dedos nativos, 24/10/2026 (posterior al seguimiento de hombros)

- **Hito y tarjeta activos:** UEA-002 en curso. Control FK de dedos implementado y verificado; aceptación artística completa pendiente.
- **Última entrega comprobada:** 30 controles de articulaciones por modelo (60 total), después de IK de brazos. Mismo generador para cuatro manos. LS_ArmRigLab incorpora 300 claves de flexión/reposo, ciclo ~4 s.
- **Versión / renderer / backend:** Unreal 5.8.4; renderer del editor y NullRHI para VM; Chaos sin cambios. RTS Godot sin cambios.
- **Escena principal y comando:** AnimationLab.uproject / mapa AnimationLab / Simular. ArmRigPreview reproduce a velocidad 1 desde 0. Se dejará la simulación activa tras guardar; ver preview_running.json.
- **Implementado y validado:** controles relativos al padre real de cada articulación, escritura proximal a distal, dedos acompañan muñeca. Veinte casos de aislamiento/reversibilidad, 20 repeticiones sin deriva; ningún otro hueso desplazado. Regresiones de brazos 24/24 y padres móviles 20/20, commandlets salida 0. Capturas cercanas de flexión y reposo revisadas.
- **Implementado sin validar:** límites articulares automáticos, controles agregados abrir/cerrar, oposición artística del pulgar, orientación de muñeca y contacto con arma, locomoción, física/reacción a balas. Pose de referencia del azul ya curvada; esta prueba es flexión relativa, no un puño anatómico terminado.
- **Pruebas ejecutadas y resultado / evidencia:** Scripts/validate_finger_controls.py por UnrealEditor-Cmd -run=pythonscript -unattended -nullrhi -nosound; finger_validation.log y Evidence/Hands/Native/{finger_validation,finger_demo_targets}.json. Tests de brazos repetidos: arm_rig_validation.log y arm_parent_validation.log. Evidencia visual flex_final_0/1.png y relaxed_0/1.png, keys_final.json, final_save.json. Capturas usaron inicio temporal 1/2 s y velocidad 0,001; restaurado 0/1.
- **Limitaciones conocidas:** referencia corporal común y torso móvil gráfico siguen pendientes; controles FK transformables aún permiten posiciones fuera de límites. No confundir claves de la demostración con contactos procedurales de arma. Se detuvo PIE para guardar; cambios de secuencia durante PIE no se aceptaron como guardados y se repitieron con PIE=false.
- **Decisiones nuevas:** D156, FK de dedos dentro del rig común; ejes medidos de cadenas reales y pose inicial por cuerpo.
- **Próximo incremento concreto:** calibrar muñeca y oposición del pulgar, crear poses comunes de mano abierta/agarre compatibles con ambos cuerpos antes del contacto de arma. Conservar brazos probados.
- **Punto de reanudación y archivos relevantes:** add_finger_controls.py (inyectar BODY/HAND, Left antes de Right), validate_finger_controls.py (exporta objetivos de demostración), key_finger_preview.py (BODY/TARGETS); controles finger_l/r_<dedo>_1..3. build_arm_rigs.py rechaza borrar una capa de dedos existente; upgrade_arm_parent_motion.py admite esta capa. Respaldo Evidence/Hands/Native/pre_fingers. No modificar Trello.

## Entrega histórica — 24/10/2026 (sustituye el estado de brazos del 23/10)

- **Hito y tarjeta activos:** UEA-002 en curso. Seguimiento de clavículas verificado numéricamente; revisión visual con torso móvil pendiente.
- **Última entrega comprobada:** CR_SoldierRed/Blue proyectan Arm/ForeArm de referencia desde Shoulder inicial a Shoulder actual. Generador común de 17 nodos, sin estiramiento ni realimentación de resultados IK.
- **Versión / renderer / backend:** Unreal 5.8.4 / editor y NullRHI para pruebas VM / Chaos. Godot sin cambios.
- **Escena principal y comando:** AnimationLab.uproject, mapa AnimationLab; Simular reproduce LS_ArmRigLab con torso estático. Regresión: UnrealEditor-Cmd -run=pythonscript -script=Scripts/validate_arm_parent_motion.py -unattended -nullrhi -nosound.
- **Implementado y validado:** 20 casos nuevos (traslación/rotación de pecho/clavícula, 20 solves repetidos y 40 cuadros consecutivos por brazo), más 24 casos anteriores. Cero fallos, ambos commandlets salida 0. Anclaje/objetivo <0,001 cm en casos nuevos. Revisión gráfica de la pose de brazos anterior en simulación.
- **Implementado sin validar:** combinación con clips de locomoción, conservación FK de brazos entrantes, controles nativos de dedos, contactos con armas, colisión/física y calidad artística final. Es IK completo con referencia relativa al hombro; no una mezcla FK/IK.
- **Pruebas ejecutadas y resultado:** regresión previa 12/12 falló por anclaje antiguo (11–15 cm); final 20/20 y suite anterior 24/24 pasan. PIE arrancado/detenido; autoplay restaurado a inicio 0/velocidad 1.
- **Evidencia:** Evidence/Arms/{parent_motion_baseline,parent_motion_validation,rig_validation}.json, parent_motion_smoke.png; arm_parent_validation.log, arm_rig_validation.log, arm_parent_final_save.json. Captura con inicio temporal 1,5 s/velocidad 0,001, sin torso móvil. Respaldo en Evidence/Arms/pre_parent_motion.
- **Limitaciones conocidas:** save_assets([]) devolvió true pese a errores de guardado; se guardaron rutas explícitas, comprobó cambio de archivos y validaron desde procesos nuevos. La consulta restringida ocultó Unreal; no fue un crash. Instancia duplicada del diagnóstico cerrada mediante CloseMainWindow.
- **Decisiones nuevas:** D155, referencia de brazo relativa a clavícula entrante; proporciones originales y ausencia de feedback.
- **Próximo incremento concreto:** controles nativos de dedos y revisión gráfica con torso móvil; luego locomoción/contactos según tarjetas UEA.
- **Punto de reanudación y archivos relevantes:** Scripts/build_arm_rigs.py, upgrade_arm_parent_motion.py y validate_arm_parent_motion.py; docs/tareas/UEA-002.md. Editor disponible, PIE detenido. No modificar Trello.

# Punto de reanudación — 23/10/2026

## Prioridad actual autorizada

UEA-002 sigue en curso; laboratorio separado Unreal 5.8.4. El subincremento de brazos ya está verificado: CR_SoldierRed/Blue, una misma construcción de 17 nodos con medidas por cuerpo, hand_ik_l/r y elbow_pole_l/r. Solver sin estiramiento; orientación de reposo y escala de importación preservadas. El RTS Godot no se migró.

**Para verlo:** abrir AnimationLab.uproject y Simular. ArmRigPreview (LevelSequenceActor_0) reproduce /Game/AnimationLab/Sequences/LS_ArmRigLab, dos pistas de Control Rig, ciclo ~4 s / 30 fps. No es un clip horneado. Map guardado a velocidad 1/posición 0/bucle infinito; editor abierto y simulación detenida. HandContactStable sigue siendo la malla de cada actor; se conservan clips anteriores de manos.

**Verificado:** 24 casos RigVM reales y diez repeticiones por caso: reposo, delante, centro, cambio de polo, giro de muñeca y fuera de alcance. Sin deriva, valores finitos, longitudes y torso/piernas conservados, dedo índice mantiene transform local. Error de objetivo interior <0,001 mm; variación relativa longitud <=2,97e-8; muñeca <0,028 grados. Headless commandlet salida 0. Capturas de Sequencer y simulación revisadas. Las pruebas de dedos/cilindros anteriores se conservan, sin reejecutar porque no se modificaron fuentes de manos.

**Siguiente paso concreto:** convertir la lectura de referencia inicial de Arm/ForeArm en una capa sobre la pose animada de entrada (seguir torso/hombro sin realimentar los resultados del cuadro anterior); añadir controles nativos de dedos y completar referencia común antes de locomoción/contactos reales. Actualmente se valida torso estático: no declarar producción o UEA-002 completa. IK Rig de retargeting aún no creado. Azul tiene alcance original ~39 cm; rojo ~57 cm. No alargar brazos para igualarlos.

**Herramientas/evidencia:** Scripts/bootstrap_arm_rigs.py solo crea los recursos una vez; build_arm_rigs.py reconstruye exclusivamente esos grafos, mediante ProgrammaticToolset. create_arm_sequence.py regenera exclusivamente bindings de LS_ArmRigLab y verifica exactamente dos rigs; nunca asignar facción por el orden de get_bindings. validate_arm_rigs.py corre en UnrealEditor-Cmd con -run=pythonscript, -nullrhi y log arm_rig_validation.log. Evidence/Arms/rig_validation.json, simulation_midpose.png, arm_rig_build.json, arm_sequence_build.json, arm_autoplay_setup.json, arm_final_save.json. La captura intermedia se hizo con posición 1,5/velocidad 0,01 temporal y luego se restauró la configuración normal.

**Compatibilidad 5.8:** obtener evento vía get_supported_events (Forwards Solve); RigElementKey usa argumentos nombrados type/name. DefaultGame.ini registra GameFeatureData sin escaneo para GameFeatures, dependencia de los toolsets; corrige error de inicio del commandlet. Lecturas internas del reproductor no expuestas por ObjectTools fueron rechazadas y no se cuentan como evidencia. No cambiar otros subsistemas por esos límites del API.

## Trabajo anterior pendiente

ART-012 de Godot quedó implementada sin verificar al cambiar de prioridad. Última suite durante la iteración: 1159 comprobaciones, 2 fallos (ART6-02/RCP y ART2-04/cadera). Hubo cambios posteriores de pose y no existe repetición completa sobre la última regeneración. No usar ese log como aprobación de los assets actuales. Ver tarjeta ART-012 y `art012_*.log`. Conservar los cambios y revisar esos fallos al retomarla.

## Organización

Las ocho etapas UEA están definidas en `docs/tareas`. A partir de la instrucción más reciente, modificar Trello solo cuando el usuario lo pida expresamente. Las tarjetas se habían cargado antes de esa instrucción; no hay sincronización automática.

## Punto de reanudación — investigación de animación armada, 24/10/2026

La investigación está terminada y no autoriza aún implementación. Leer `docs/15-investigacion-animacion-armada-unreal.md`. El usuario pidió ser avisado antes de comenzar para cambiar a Astra o Sol 6.1. Primer paso posterior: descargar Game Animation Sample en un proyecto separado, probar locomoción retargeteada en rojo/azul y documentar licencia, compatibilidad y coste. No habilitar plugins, comprar assets ni tocar Trello antes de esa continuación.



















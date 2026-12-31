# Continuar en una conversación nueva (30/12/2026)

Resumen corto para arrancar sin releer todo. Se reescribe al cerrar cada conversación; no se acumula.

**Qué leer:** este archivo, `AGENTS.md` y `docs/REANUDAR.md`. De `docs/ESTADO.md`, el primer bloque. DECISIONES (desde D600), CONTRATOS y `docs/historial/` (avances viejos y decisiones D004, D024–D599, que siguen vigentes) son de consulta: buscar con Grep, nunca leerlos enteros.

## Dónde estamos

- Última tarjeta hecha: **JUG-351 (D658)**, física de los soldados nuevos en el laboratorio: impactos, caídas, explosiones, levantarse. Falta que el usuario la apruebe. Sin subir. Sigue: usarlos en la partida, con su aprobación.
- JUG-350 (D657), el antitanque lleva fusil y lanzacohetes y cambia entre los dos. Falta que el usuario la apruebe. Sin subir.
- JUG-349 (D656), animaciones sin saltos, las que faltaban y levantarse desde cualquier caída. Falta que el usuario la apruebe. Sin subir.
- JUG-348 (D655), soldados nuevos exportados a Godot, con laboratorio propio; todavía no pelean. Falta que el usuario la apruebe. Sin subir (pesan unos 650 MB). JUG-340 a 347 subidas (a7ca9b3). El repositorio es público: `soldier_anims.blend` y `anims/` (Mixamo) no se suben.
- JUG-339 (D653), rejas, jaulas y ladrillos protegen, se desprenden o explotan, y dejan hollín. Falta que el usuario la apruebe. Subida (a7ca9b3). Libres: JUG-352 y D659.
- JUG-338 (D652), rejas del BMP-2M y jaulas antidrones en el BMP-2M y el Bradley (solo se ven). Falta que el usuario la apruebe. Subida (b765109).
- JUG-337 (D651), daño realista (sin rasgado, agujeros por calibre, ladrillos y rejas que ceden solo con explosiones) y textura del Bradley. Falta que el usuario la apruebe. Subida (b765109).
- JUG-336 (D650), blindaje BUSK y rejas en el Bradley (solo se ve). Falta que el usuario la apruebe. Subida (b765109). Ofrecido: que proteja de verdad.
- JUG-335 (D649), luz volumétrica: aprobada. Subida (b765109). Ofrecido: faros y linternas.
- JUG-334 (D648), el montículo tapa el borde del piso y el piso de la casa se rompe con un impacto directo. Falta que el usuario la apruebe. Subida (b765109).
- JUG-333 (D647), montículos de escombro contra las paredes y la mitad de los trozos sueltos: aprobada.
- JUG-332 (D646), la explosión deshace ramas y se lleva las hojas de lo que arranca. Falta que el usuario la apruebe.
- JUG-331 (D645), humo residual corto, árboles caídos sin hojas y hojas que se van (placa de 15 a 5 ms tras la salva). Falta que el usuario la apruebe. Ofrecido: humo a menor resolución y pedazos de árbol dibujados juntos.
- JUG-330 (D644), más partes en C++ y FPS sin tope (salva: media 36 a 51 FPS, 10 % peor 15 a 27). Falta que el usuario la apruebe.
- JUG-329 (D643), prueba en C++ con los trocitos: aprobada para seguir.
- JUG-328 (D642), más cuadros con muchas explosiones (10 % peor de 7 a 21 FPS). Falta que el usuario la apruebe.
- JUG-327 (D641), ventana de rendimiento en vivo. Falta que el usuario la apruebe.
- JUG-326 (D640), humo de las explosiones sin cámara lenta. Falta que el usuario la apruebe.
- JUG-325 (D639), caminos fluidos en mapas grandes y cráteres sin tirón. Falta que el usuario la apruebe.
- Investigación de rendimiento de tres agentes: `logs/perf_29dic/{dibujado,explosiones,simulacion}/INFORME.md`.
- JUG-324 (D638), vista horizontal y alejamiento hasta 250 m: aprobada.
- JUG-323 (D637), mover la vista con la rueda apretada: hecha.
- JUG-322 (D636), HUD que tapa menos: aprobada. JUG-322 a JUG-333 se subieron a GitHub el 29/12/2026 (e8db1dd).
- Antes: JUG-321 (D635), refugio precario y color de las trincheras; falta que el usuario la apruebe.
- JUG-317 a JUG-321, los agentes de auditoría y la reorganización de documentos se subieron a GitHub el 29/12/2026 (ver `git log -1`).
- La suite completa la corre el usuario; no se corrió después de JUG-321.

## Qué sigue

0. **Pedido vigente (30/12/2026): rehacer los soldados de cero** (D654, `docs/tareas/JUG-340.md`), sin reutilizar nada de los viejos y sin banderas. Manda `nuevos-soldados/code.txt` (ya se puede leer). Fases 1 y 2 hechas y rehechas con más realismo (`docs/tareas/JUG-342.md` y `JUG-343.md`: 28 caras por semilla, tela simulada, 73 clips; sin límite de triángulos por pedido del usuario); caras aprobadas. Mochilas con física y Fase 3 (nueve armas) hechas en `docs/tareas/JUG-344.md`; agarre con dedos y 22 clips de RPG y Carl Gustaf en `JUG-345.md`; recargas de las nueve armas con piezas que se mueven en `JUG-346.md` (los lanzacohetes nunca se lanzan cuerpo a tierra); cobertura a los dos lados, cuerpo a tierra y granadas en `JUG-347.md`; Fase 4 hecha en `JUG-348.md`; sigue la Parte B (físicas) y conectarlos a la partida, cuando confirme. No subir `soldier_gear.blend` (supera 100 MB). Investigación: `docs/28-soldados-equipo-y-fisicas.md`. Dejar `nuevos-soldados/` y `animaciones/` fuera de los commits.
1. Rendimiento, por decidir con el usuario: lo que tarda la placa (9,5 ms sin explosiones, 13 en la salva), seguir con las salvas (`detonate`, hasta 21 ms) o batalla en mapas grandes: turnos de paso (`traffic_coordinator.gd`, 13,8 s de congelamiento), puertas (`door_breaching.gd`), rótulo de piezas (`map_lab.gd`), punto navegable más cercano (`locomotion.gd`); árboles rotos y pasto lejano.
2. Bloque de paneles de 5 pisos y 2 secciones, primero por fuera (doc 26, sección 7). Después: bloque de ladrillo, 9 pisos, entorno, pueblo, granja, fábrica y estación.
3. Ofrecido, sin respuesta: que los soldados se refugien solos ante la artillería (con interruptor por escuadrón); auditoría de licencias; modelo de excavadora.
4. Pendiente de antes: planes de los docs 24 y 25 por aprobar; HUD en el laboratorio de vehículos; otros vehículos rojos; IA de vehículos; creador C-13 a C-19, WB-7 y WB-8 (WB-5, preguntar); JUG-254; drones F2 y F3; que el mapa guarde su hora; sombra lejana cortada al atardecer.
5. Límites conocidos: unos 85 ms al poner 10 refugios de golpe y unos 55 ms con la primera bomba sobre una trinchera.

## Reglas del usuario que siguen vigentes

- Responder siempre en español. Mostrar o revisar capturas antes de decir que algo se ve bien.
- Al terminar cada punto, preguntar antes de hacer commit y subir. Título «Matias - fecha y hora - qué se modificó».
- Fuera de los commits: `git add -A -- . ':!assets/sonidos para modificar' ':!assets/vegetation/trees' ':!assets/vegetation/grass_blades' ':!assets/vegetation/objetos-vegetacion' ':!assets/vehicles/red/bmp2' ':!.vscode' ':!dibujos/trincheras-a-mano.png*' ':!dibujos/trincheras-maquina-excavadora.jpg*'`
- No borrar `logs/jug238/vdb/` ni preguntar por eso. No cerrar un Godot que no haya abierto el asistente: es la partida del usuario.
- No cambiar el humo negro de los vehículos. El humo iluminado desde dentro nunca se ve blanco. Humo volumétrico, nunca carteles. Sin tirones.
- El daño del vehículo no empeora su cañón ni su mira. Calibres pesados solo en vehículos. Sin nieve ni clima. Las huellas están perfectas. Asfalto y hormigón, rígidos y lisos.
- El jugador microgestiona: la autonomía arriesgada es prudente y se puede apagar por escuadrón.
- Edificios e interiores: conducta genérica y procedural; todo modeable. Más de 3 pisos: solo la escalera y 3 pisos repartidos son jugables.
- No integrar los modelos de `Desktop\casas-edificios` hasta que lo diga. Todo recurso debe poder venderse (D558). Sin la Cruz Roja protegida.
- No lanzar agentes ni instalar dependencias sin que lo pida.
- Descartado: agujeros de techo que dejan pasar balas, vidrio que las frena, escombro caminable, impactos irregulares.

## Teclas ocupadas

F1–F5 comandante; pruebas desde F6 (F7 artillería); Esc menú; la de la izquierda del 1, ventana de rendimiento; E gira la cámara; V artillero; N visión; O hora, «,» y «.»; T trinchera (sobre una hecha, su menú; Tab cambia mano o excavadora; Supr borra); R techos; U cámara lenta o bajar; J humo; K estrés; G, C, F, X, B, H, Z, M, P, espacio: órdenes.

## Herramientas (Git Bash, desde la raíz)

- Pruebas: `bash tools/dev/run_suites.sh <nombre> <suite1,suite2>`; el registro queda en `logs/jug311/tests/`. Se pueden correr varias a la vez; las mediciones de rendimiento, de a una.
- Compilar el C++ (`native/`), con el juego cerrado: `bash tools/dev/build_native.sh`; herramientas en `~/herramientas-cpp`.
- Importar tras crear archivos: `./Godot_v4.7.2-stable_win64.exe --headless --path . --import`
- Capturas: `bash tools/dev/capture_shelters.sh <versión> [solo|todo|interfaz] [precario]` y `bash tools/dev/capture_trenches.sh <versión> [solo]`; quedan en `logs/jug320/` y `logs/jug319/`.
- Editar conservando los saltos de línea: `tools/dev/edit_helper.py` (`rd`, `wr`, `ed`).
- Al cerrar Godot, los avisos de RID sin liberar y «OpArrayLength is not supported yet» son normales.

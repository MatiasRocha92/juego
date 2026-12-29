# Continuar en una conversación nueva (29/12/2026)

Resumen corto para arrancar sin releer todo. Se reescribe al cerrar cada conversación; no se acumula.

**Qué leer:** este archivo, `AGENTS.md` y `docs/REANUDAR.md`. De `docs/ESTADO.md`, el primer bloque. DECISIONES (desde D600), CONTRATOS y `docs/historial/` (avances viejos y decisiones D004, D024–D599, que siguen vigentes) son de consulta: buscar con Grep, nunca leerlos enteros.

## Dónde estamos

- Última tarjeta hecha: **JUG-321 (D635)**, refugio precario y color de las trincheras. Falta que el usuario la apruebe. Libres: JUG-322 y D636.
- JUG-317 a JUG-321, los agentes de auditoría y la reorganización de documentos se subieron a GitHub el 29/12/2026 (ver `git log -1`).
- La suite completa la corre el usuario; no se corrió después de JUG-321.

## Qué sigue

1. Bloque de paneles de 5 pisos y 2 secciones, primero por fuera (doc 26, sección 7). Después: bloque de ladrillo, 9 pisos, entorno, pueblo, granja, fábrica y estación.
2. Ofrecido, sin respuesta: que los soldados se refugien solos ante la artillería (con interruptor por escuadrón); auditoría de licencias; modelo de excavadora.
3. Pendiente de antes: planes de los docs 24 y 25 por aprobar; HUD en el laboratorio de vehículos; otros vehículos rojos; IA de vehículos; creador C-13 a C-19, WB-7 y WB-8 (WB-5, preguntar); JUG-254; drones F2 y F3; que el mapa guarde su hora; sombra lejana cortada al atardecer.
4. Límites conocidos: unos 85 ms al poner 10 refugios de golpe y unos 55 ms con la primera bomba sobre una trinchera.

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

F1–F5 comandante; pruebas desde F6 (F7 artillería); Esc menú; E gira la cámara; V artillero; N visión; O hora, «,» y «.»; T trinchera (sobre una hecha, su menú; Tab cambia mano o excavadora; Supr borra); R techos; U cámara lenta o bajar; J humo; K estrés; G, C, F, X, B, H, Z, M, P, espacio: órdenes.

## Herramientas (Git Bash, desde la raíz)

- Pruebas: `bash tools/dev/run_suites.sh <nombre> <suite1,suite2>`; el registro queda en `logs/jug311/tests/`. Se pueden correr varias a la vez; las mediciones de rendimiento, de a una.
- Importar tras crear archivos: `./Godot_v4.7.2-stable_win64.exe --headless --path . --import`
- Capturas: `bash tools/dev/capture_shelters.sh <versión> [solo|todo|interfaz] [precario]` y `bash tools/dev/capture_trenches.sh <versión> [solo]`; quedan en `logs/jug320/` y `logs/jug319/`.
- Editar conservando los saltos de línea: `tools/dev/edit_helper.py` (`rd`, `wr`, `ed`).
- Al cerrar Godot, los avisos de RID sin liberar y «OpArrayLength is not supported yet» son normales.

# Investigación — animación armada procedural en Unreal 5.8

Fecha: 24/10/2026. Alcance: investigación y diseño; no habilita plugins, descarga contenido ni modifica los soldados.

## Conclusión

La base adecuada es híbrida: clips de captura de movimiento para locomoción y acciones con peso corporal; Motion Matching para seleccionar poses; capas aditivas para arma y puntería; IK/FBIK para contactos y adaptación al entorno; física solo para reacciones, transición a ragdoll y objetos sueltos. «Procedural» significa adaptar una base humana al objetivo y al entorno, no sintetizar desde cero toda la actuación.

No conviene comprar un paquete todavía. Primero se debe descargar y evaluar Game Animation Sample, que es gratuito, oficial, extensible y contiene más de 500 animaciones compatibles con el maniquí UE5 mediante retargeting. Animation Starter Pack sirve para prototipar puntería, pero es contenido legado y no debe fijar la calidad final. MetaHuman Sample y Content Examples sirven como referencia del ragdoll dirigible y Physical Animation; no como personajes del juego.

## Plugins y funciones

Ya habilitados en AnimationLab: Control Rig, IK Rig, Full Body IK, Pose Search y Animation Warping.

Para el siguiente laboratorio habrá que habilitar:

- Motion Warping: ajuste de root motion contra objetivos; está instalado en UE 5.8 y marcado beta. Útil para transiciones discretas, no para mantener las manos sobre el fusil cada cuadro.
- Physics Control: drives físicos por resorte/amortiguación, modificadores de cuerpos y perfiles. Está instalado en UE 5.8 y no figura beta/experimental. Es el candidato principal para reacción parcial y ragdoll dirigible.

Full Body IK sigue marcado experimental en la instalación. Debe probarse con límites, ángulos preferidos, estiramiento desactivado y presupuesto medido antes de depender de él para muchas unidades.

No se encontró una necesidad técnica actual para un plugin comercial. Comprar uno ahora introduciría otro esqueleto, convenciones de arma y lógica de gameplay antes de comprobar el retargeting de los dos cuerpos existentes.

## Biblioteca de posturas

Los nombres `low ready` y `high ready` varían entre escuelas. El juego debe definirlos por geometría observable y no por la etiqueta:

| Estado | Silueta y contactos | Capa procedural |
|---|---|---|
| Low ready | culata asentada, cañón bajo, ojos por encima del arma, codos relajados | objetivo del arma bajo; mirada y torso conservan dirección de amenaza |
| High ready | arma recogida, boca elevada y culata cerca del hombro; transición corta al encare | perfil separado con límites para no atravesar casco/cara |
| Apuntado | culata en hombro, mejilla consistente, mano de apoyo bajo guardamanos/foregrip | Aim Offset de pitch; giro grande con pies/cuerpo, no solo columna |
| Agachado | descenso por cadera y rodillas, columna estable, centro de masa sobre base | FBIK de pelvis/pies; el arma conserva contactos propios |
| Inclinación | pelvis permanece detrás de cobertura y tórax se inclina/rota lo necesario | objetivo de torso con límites; nunca concede visión o tiro a través de colisión |
| Cambio de hombro | arma cruza delante del pecho y los roles de las manos cambian explícitamente | transición con dos juegos de contactos; no espejo instantáneo |
| Carrera | fusil recogido al costado, zancada y contrarrotación legibles, frenado con peso | locomoción mocap/motion matching más inercia limitada del arma |

La doctrina de referencia ayuda con apoyo, equilibrio, hombro, mejilla y guardamanos. Para un RTS la aceptación se juzga primero desde distancia de juego y luego de cerca para descartar cruces grandes.

## Arquitectura recomendada

1. Locomoción completa: Motion Matching y Choosers separados por `standing/crouched`, velocidad y estado del arma. Usar Sync Markers para contactos de pies y Animation Warping para corregir zancada/orientación.
2. Capa superior: Linked Anim Layer de rifle con `low_ready`, `high_ready`, `aim`, `reload` y `sprint_carry`. Así ambos bandos comparten lógica y solo cambian perfiles de cuerpo/arma.
3. Puntería: Aim Offset aditivo en Mesh Space. Limitar yaw durante marcha/carrera y trasladar giros grandes a pelvis/pies.
4. Contactos finales: arma como autoridad geométrica; mano dominante al grip y mano de apoyo al foregrip/guardamanos. IK corrige sobre el clip, sin estirar huesos.
5. Postura: FBIK para pelvis, pies, tórax y manos con límites. Agacharse, inclinarse y cobertura deben partir de clips plausibles; el solver corrige centímetros, no inventa toda la pose.
6. Acciones: montajes con ventanas y Notifies. Los eventos visuales no cambian por sí solos munición, salud ni movimiento lógico.

## Recarga con objetos reales

La recarga debe ser una acción con fases recuperables:

`arma -> mano extrae -> cargador usado al rig o suelo -> mano toma cargador nuevo del rig -> cargador al brocal -> arma`

Cada cargador visible tiene un único dueño espacial en cada fase: socket del arma, socket de mano, socket del rig o cuerpo físico en el mundo. Los Notifies marcan ventanas de transferencia, mientras inventario/munición siguen siendo la autoridad. Interrumpir por muerte o cancelación libera reservas y deja el objeto donde corresponda, sin duplicarlo. Los perfiles AK-74/AK-24 aportan brocal, eje de inserción y posiciones del rig.

## Reacción a impactos, muerte y arma suelta

- Crear un Physics Asset por cuerpo, ajustado a la geometría actual; no reutilizar las cajas de la antigua mochila.
- Al impacto no fatal, aplicar reacción localizada con Physical Animation/Physics Control, con impulso limitado y retorno amortiguado. La bala no debe lanzar el cuerpo como una explosión.
- Al morir, transferir velocidades lineales y angulares de la pose animada, reducir los drives por una curva corta y terminar en simulación completa. Usar perfiles de restricciones para cuello, hombros, cadera, rodillas y tobillos.
- Probar suelo, pared, pendiente, escalón y acumulación de cuerpos. Validar penetración, articulaciones, energía, reposo y estabilidad repetida.
- Al soltar el fusil, desacoplarlo del socket, heredar la velocidad de la mano/arma, activar colisión y rigid body. Una correa futura sería una restricción física opcional, no un simple parent.
- Salud decide la muerte; física solo presenta el resultado. Abatido vivo, herido arrastrable y muerto siguen siendo estados distintos.

## Descargas y lecturas evaluadas

Prioridad 1, gratuita y oficial:

- Game Animation Sample: más de 500 animaciones, locomoción Motion Matching, Choosers, Orientation Warping, Aim Offset sencillo y retargeting. Descargar como proyecto separado y migrar solo después de una prueba de licencia/compatibilidad.
- Animation Starter Pack: 62 animaciones y poses de rifle/aim para prototipo. UE-only y de calidad antigua.
- MetaHuman Sample UE5: dos niveles de ragdoll dirigible con componentes y Blueprints comentados. Es una referencia pesada; comprobar disponibilidad/compatibilidad antes de descargar para UE 5.8.
- Content Examples, mapa PhysicalAnimation: referencia mínima para mezcla animación-física.

Candidatos comerciales, solo para comparar cobertura y precio antes de cualquier compra:

- Rifle Animset Pro: más de 120 animaciones mocap con rifle, caminar/correr/agachado/tendido/impactos.
- Tactical FPS Animation Pack — Assault Rifle: más de 100 animaciones, recargas y acciones FP/TP; el propio listado aclara que la locomoción TP no viene incluida.

No se recomienda basar el sistema en el M4A1 gratuito encontrado: trae un arma distinta y lógica de shooter; puede servir como comparación, pero no resuelve la transversalidad AK-74/AK-24 ni la locomoción RTS.

## Orden de implementación propuesto

1. Descargar Game Animation Sample en proyecto aparte y probar una caminata/carrera retargeteada en ambos cuerpos.
2. Crear la capa común del rifle y una matriz estática `low ready -> aim -> high ready`, conservando contactos actuales.
3. Añadir agachado, Aim Offset, inclinación y cambio de hombro.
4. Integrar carrera con fusil al costado y sus transiciones.
5. Implementar recarga con cargadores físicos y transferencias explícitas.
6. Calibrar Physics Assets, impactos parciales, muerte y caída física del arma.
7. Medir 2/10/30 soldados desde cámara RTS antes de decidir migración del juego.

Cada paso debe producir un laboratorio observable para rojo y azul, comparación cercana/RTS, mediciones y una condición de fallo. No se debe mezclar la implementación de todas estas áreas en una sola iteración.

## Fuentes

- Epic, Game Animation Sample: https://dev.epicgames.com/documentation/unreal-engine/game-animation-sample-project-in-unreal-engine
- Epic, Motion Matching: https://dev.epicgames.com/documentation/unreal-engine/motion-matching-in-unreal-engine
- Epic, Linked Anim Layers: https://dev.epicgames.com/documentation/unreal-engine/animation-blueprint-linking-in-unreal-engine
- Epic, Aim Offset: https://dev.epicgames.com/documentation/unreal-engine/aim-offset-in-unreal-engine
- Epic, Full Body IK: https://dev.epicgames.com/documentation/unreal-engine/control-rig-full-body-ik-in-unreal-engine
- Epic, Motion Warping: https://dev.epicgames.com/documentation/unreal-engine/motion-warping-in-unreal-engine
- Epic, Physics-Based Animation: https://dev.epicgames.com/documentation/unreal-engine/physics-driven-animation-in-unreal-engine
- Epic, Physics Asset Editor: https://dev.epicgames.com/documentation/unreal-engine/physics-asset-editor-interface-in-unreal-engine
- Epic, Skeletal Mesh Sockets: https://dev.epicgames.com/documentation/unreal-engine/skeletal-mesh-sockets-in-unreal-engine
- Epic, Animation Notifies: https://dev.epicgames.com/documentation/unreal-engine/animation-notifies-in-unreal-engine
- USMC, MCRP 8-10B.2 Rifle Marksmanship: https://www.marines.mil/News/Publications/MCPEL/Electronic-Library-Display/Article/1114495/mcrp-8-10b2/
- Fab, Game Animation Sample: https://www.fab.com/listings/880e319a-a59e-4ed2-b268-b32dac7fa016
- Fab, Animation Starter Pack: https://www.fab.com/listings/98ff449d-79db-4f54-9303-75486c4fb9d9

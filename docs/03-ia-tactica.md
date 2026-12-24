# 03 — IA táctica: construcción gradual

## Qué vamos a implementar

IA convencional de juego, sin consultas a un modelo de lenguaje durante cada combate. Propuesta híbrida: máquina de estados para acciones físicas, puntuación de utilidad para elegir acciones y reglas tácticas para escuadrones. Es una decisión propia; no una afirmación sobre el código de Defilade.

La IA debe ser observable: seleccionar un soldado mostrará orden, estado, objetivo, amenaza percibida, memoria, supresión, cobertura elegida y motivo de decisión.

## 1. Percepción y memoria

Consultar candidatos cercanos mediante índice espacial. Después comprobar distancia, orientación, obstáculos y puntos visibles con un presupuesto limitado de raycasts. El primer laboratorio puede usar grupos de nodos por su pequeña escala; reemplazar el barrido global antes de aumentar población.

Separar visión, sonido y comunicaciones. Ver a un enemigo produce posición y tiempo de última observación; oír un disparo produce una zona aproximada; recibir un aviso comparte información con retraso configurable. No usar la posición real de un enemigo oculto para apuntar.

`ThreatMemory`: entidad conocida opcional, última posición, origen de información, timestamp y confianza. La confianza decae y expira. El equipo comparte observaciones mediante canales válidos y reglas simétricas; el gesto visual exige un observador capaz de verlo, según 09. No usar un tablero global para saltarse esa restricción.

Frecuencias iniciales propuestas: percepción de 4 a 8 Hz según alerta; evaluación individual de 2 a 5 Hz; coordinación de escuadrón de 1 a 2 Hz; mando de operación de 0,5 a 1 Hz. Escalonar ejecuciones para no concentrarlas en el mismo frame. Un evento urgente puede activar reevaluación presupuestada; no un bucle ilimitado.

## 2. Cobertura

### Etapa A: posiciones de autor

Definir candidatos en paredes, esquinas y ventanas de los laboratorios. Deben pasar las mismas consultas físicas y de alcance que los candidatos automáticos. Esto permite probar el combate sin depender del generador geométrico.

### Etapa B: generación automática para módulos compatibles

Cada pared/prop táctico expone volumen simplificado y bordes de cobertura. Muestrear puntos con separación configurable, proyectar al suelo navegable y comprobar espacio corporal, bloqueo en posturas y posiciones de asomo. No intentar inferir desde el primer día cobertura válida de cualquier asset arbitrario.

Implementación vigente (D125, cobertura continua): no hay puestos fijos por cara. Los puntos se muestrean al consultar, desde el punto de la cara más cercano a quien pregunta (el clic del jugador o el soldado), y un punto reservado ocupa el espacio de un cuerpo (0,75 m) en lugar de un número de puesto.

### Etapa C: adaptación dinámica

Registrar candidatos al colocar construcciones o estabilizar restos. Invalidar candidatos al romperse su módulo propietario. Más adelante un extractor de geometría podrá ampliar los objetos compatibles, usando los mismos contratos.

Una cobertura es direccional respecto de una amenaza. Comprobar pecho/cabeza y extremos de asomo mediante raycasts contra colisiones físicas. Bloquear visión y bloquear balas serán propiedades distintas. En M3 el vidrio y las paredes serán opacos y no penetrables, salvo que su definición diga explícitamente otra cosa.

### Puntuación propuesta

```text
score = protección + oportunidad_de_tiro + apoyo_de_escuadrón
      - coste_de_ruta - exposición_del_recorrido - congestión
      - conflicto_con_orden - riesgo_de_explosivo
```

Normalizar términos, usar pesos de configuración y mostrar contribuciones en debug. El coste de ruta importa más que la distancia recta. Aplicar histéresis: cambiar solo ante una mejora suficiente, cobertura inválida o emergencia. Añadir duración mínima de acción para evitar que el soldado cambie de idea cada frame.

Reservas con propietario, caducidad y revisión del candidato. Liberar al morir, embarcar, abandonar acción o destruirse el objeto. Si dos soldados quieren un hueco, uno reserva y el otro busca alternativa.

## 3. Acciones del soldado

Acciones iniciales: `Idle`, `Moving`, `TakingCover`, `Aiming`, `Firing`, `Reloading`. Después: `Peeking`, `Signaling`, `ApproachingCasualty`, `Dragging`, `Treating`, `PerformingCPR`, `Boarding`, `Disembarking`, `Building`, `Resupplying`, `Retreating`. Salud, supresión y ubicación embarcada son estados independientes que restringen acciones; no se mezclan en una única máquina excluyente. Ver [09](09-heridas-rescate-y-senales.md).

Cada acción tiene precondiciones, inicio, actualización, éxito, fallo, timeout y cancelación. Un controlador de locomoción es el único que escribe el movimiento. Animación acompaña el estado; no decide si un impacto acertó.

Arbitraje: incapacidad/muerte → peligro inmediato → orden forzada vigente → táctica normal. Una orden forzada puede aceptar exposición, pero no vuelve válida una puerta estrecha para un tanque ni permite caminar en el aire. Las órdenes rechazadas explican su causa.

## 4. Fuego y supresión

Primer disparo funcional: hitscan con raycast, cadencia, dispersión, cargador, reserva y recarga. La bala de daño usa la misma oclusión que el terreno. Tracer visual no causa un segundo impacto.

Medir proximidad de una trayectoria al soldado para acumular supresión aunque no reciba daño. Usar un volumen de amenaza y consultas de vecinos para limitar coste. La supresión decae, modifica disposición a asomarse y precisión, y requiere umbrales separados de entrada/salida. No equivale a restar vida.

Explosiones: consulta radial, distancia y oclusión simplificada para daño; impulso visual limitado. Documentar que la primera versión no simula onda expansiva compleja.

En cobertura, supresión moderada permite señales de dirección y asomos breves coordinados; supresión extrema prioriza protegerse. Las señales comparten la información realmente percibida con observadores válidos. No crean conocimiento global ni posiciones exactas a partir de sonidos. Los estados, canales, cancelación y pruebas SIG se especifican en [09](09-heridas-rescate-y-senales.md).

## 5. Coordinación de escuadrón

`SquadController` recibe objetivo, postura de agresividad y restricciones. Distribuye slots, evita que todos elijan la misma esquina, designa cobertura y asigna roles temporales de avance/apoyo. Los soldados siguen evaluando amenazas inmediatas.

Primera táctica: ocupar una línea de cobertura. Segunda: un elemento cubre y el otro avanza. Tercera: ocupar habitaciones mediante grafo de puertas y posiciones. No llamar «limpieza de edificio completa» a enviar cuatro agentes al mismo punto interior.

Reglas de rescate: reservar víctima y rescatista, comprobar ruta de acceso y salida, asignar apoyo, interrumpir si el riesgo supera el umbral. La víctima conserva su ID y ubicación física mientras es arrastrada; al cargarla se transfiere al manifiesto. Fallar una animación no cura ni duplica a la víctima.

Aplicar la política detallada de [09](09-heridas-rescate-y-senales.md): RCP inmediata para críticos dentro de la ventana, tratamiento en cobertura existente, arrastre por manija posterior a cobertura viable dentro de 50 m, o tratamiento in situ si no hay destino. El plazo de sangrado y riesgo pueden exigir tratar primero. Reservar apoyo sin enviar todo el escuadrón a rescatar simultáneamente.

## 6. Mando enemigo

Defender objetivo → observar presión → asignar reserva → contraatacar oportunidad conocida → retirarse si pierde capacidad. Usar el mismo sistema de comandos y recursos que el jugador.

Mantener una fotografía de inteligencia propia. Los suministros o FOB ocultos no se convierten en objetivos por consultar el registro global. La primera versión tendrá roles y zonas diseñados; planificación estratégica más abierta vendrá después de probar estas reglas.

## Pruebas de aceptación

- Un soldado no daña a otro a través de pared intacta; romperla cambia el resultado.
- Flanquear reduce la protección del punto sin necesidad de una bonificación abstracta universal.
- Dos soldados no ocupan la misma reserva; muerte y cancelación liberan el recurso.
- La IA no alterna indefinidamente entre dos coberturas similares.
- Un enemigo que pierde visión usa memoria antigua y no sigue la posición oculta actual.
- Una granada o cobertura destruida puede interrumpir una acción; recargar y rescatar respetan cancelación.
- Quedarse sin munición produce un estado explicado y una opción de reabastecimiento.
- El mismo escenario con un segundo escuadrón no rompe decisiones del primero.

Los comportamientos tienen que funcionar también fuera de una secuencia preparada para un video. Cada demo incluirá al menos una variante de posición/orden y un caso de fallo.

# 13 — Mecánicas adoptadas de Defilade

Decisión D128 (2026-10-22). El usuario toma Defilade (RTS isométrico de guerra moderna, en desarrollo) como referencia de mecánicas: «menos la nieve y la bomba nuclear, quiero todo». Este documento es el índice de esas mecánicas y de dónde encaja cada una en el roadmap (06). No sustituye las especificaciones de cada módulo: cuando una mecánica toca un documento existente, ese documento manda y se actualiza en la tarjeta correspondiente.

Fuentes revisadas: vídeo «Defilade Demo | 200K Wishlists | Loads of New Updates!» (canal Defilade-RTS, 9:15, revisado fotograma a fotograma el 2026-10-22), página de Steam (app 5246700) y el anuncio en Shazoo (2026-09-23). Solo se toman ideas de juego; ningún asset, código ni texto.

## Excluido

- Nieve y clima invernal: el mapa sigue siendo el de 11.
- Bomba nuclear táctica.
- Revivir muertos en la tienda médica: Dead sigue siendo terminal (doc 09). La tienda médica recupera heridos.
- Multijugador: hito propio después de M10 (doc 01 lo dejaba fuera). Mientras, se mantiene la simulación determinista: reloj de simulación, órdenes explícitas, IDs persistentes.

## Mecánicas y hito

| # | Mecánica | Visto en | Nosotros hoy | Hito / tarjeta |
|---|---|---|---|---|
| 1 | Explosión con onda y metralla: los fragmentos tienen probabilidad de alcanzar; la cobertura y la trinchera protegen; mata o hiere | vídeo 2:14, 4:42 | No existe | M4-G (RTS-025) |
| 2 | Onda que derriba sin lanzar lejos; conmoción: se levantan tambaleándose, apuntan peor; pueden soltar el arma y recogerla | vídeo 2:20–2:36 | No existe | M4-H (RTS-026) |
| 3 | Ragdoll realista: se desploman, no salen despedidos; caída al ser derribado y levantarse | vídeo 3:40, 4:08–4:37 | Ragdoll solo al morir (ART-001) | M4-H (RTS-026) |
| 4 | Granada de mano: lanzar, tirarse al suelo o huir, devolverla a veces | vídeo 2:56; Steam | No existe | M4-I (RTS-027) |
| 5 | Herido: se pone su propio torniquete; cojea; se arrastra a cubierto si puede | vídeo 2:42, 3:24; Steam | Tratamiento por otro, arrastre por otro | M4-J (RTS-028), cambia doc 09 |
| 6 | Cada vez que cae queda más débil | Steam | No existe | M4-J (RTS-028) |
| 7 | Saltar muros bajos y ventanas, deslizarse a cubierto | Steam | No existe | M4-K (RTS-029) |
| 8 | Fuego de cobertura de los compañeros mientras arrastran al herido | Steam | Avance: sí (D127); rescate: sin comprobar | M4-J (RTS-028) |
| 9 | Recoger el arma propia o la de un caído | vídeo 2:28; Shazoo | No existe | M4-H (la propia), M8 (la de otro) |
| 10 | Cuerpo a cuerpo a corta distancia | Steam | No existe | M4-L (RTS-030) |
| 11 | Rendición; prisioneros que dan información del enemigo | vídeo 2:07; Shazoo | No existe | M4-F (mando enemigo) y M8 |
| 12 | Asomarse por la esquina de un muro alto | Steam | Sí (PeekController) | — |
| 13 | Compartir posiciones enemigas | Shazoo | Sí (señales, D093–D094) | — |
| 14 | Soldados con nombre, rango y papel; aviso de baja («KIA») y ascensos | vídeo (HUD) | IDs técnicos | M4-M (RTS-031) |
| 15 | Médicos que tratan el doble de rápido | Steam | Todos iguales | M4-J (RTS-028) |
| 16 | Destrucción total: tejados, paredes, árboles quemados; reparar | vídeo 4:12–4:55; Steam | No existe | M5 |
| 17 | Cráteres persistentes | vídeo | Planificado (12) | M5-T |
| 18 | Trincheras cavadas por soldados y dibujadas a mano; búnkeres en la trinchera | vídeo 1:12, 5:59–6:30 | Planificado (12) | M5-T, M7-T |
| 19 | Tanques que rompen muros; rebote en el blindaje; oruga rota inmoviliza | Steam | Planificado (blindado en M5) | M5 (blindado), M6 |
| 20 | Drones FPV kamikaze: se oyen, los derriban o se apartan; la red de camuflaje frena el impacto | vídeo 1:20–1:40; Steam | No existe | M6-D (nuevo) |
| 21 | Red de camuflaje: oculta y protege de drones | vídeo 7:03 | No existe | M7 |
| 22 | Alambre de espino que frena, erizos antitanque, minas, nido de ametralladora usable desde la trinchera, muro de hormigón, torre de vigilancia | vídeo 6:03–7:50; Steam | No existe | M7 |
| 23 | Construcción a mano por soldados; FOB que sube el límite de unidades; carretera de suministro propia; una emboscada que la corta deja sin suministro a las FOB de detrás; perder la última FOB acaba la partida | Steam | Planificado (M7) | M7 |
| 24 | Tienda médica: recupera heridos tras un tiempo | Steam | Propuesta en M8 (06) | M7–M8 |
| 25 | Apoyo aéreo (botón «Air strike») | vídeo (HUD) | No existe | M8 |
| 26 | Modo supervivencia: defender un pueblo contra oleadas, con pantalla de despliegue | vídeo 5:37 | No existe | M8-S (nuevo, después de M8) |
| 27 | Niebla de guerra visible en pantalla | vídeo 5:40–7:50 | Conocimiento por soldado sin representar | M9 (ya previsto) |
| 28 | Sonido: armas grabadas, chasquido supersónico | vídeo 1:00 | Sin sonido | AUD-001 (transversal, cuando se priorice) |
| 29 | Animaciones nuevas: recarga, cojera, torniquete | vídeo 3:28 | 10 acciones (ART-001) | ART por tarjeta, junto a cada mecánica |
| 30 | Multijugador | Steam | — | Después de M10 |

## Orden para cerrar M4

**Sustituido por D168 (26/10/2026):** ver las fases de [PLANIFICACION-NUEVA](../PLANIFICACION-NUEVA.md) §7. Se conserva la idea de que el mando enemigo vaya después de la granada. Orden anterior:

M4-G → M4-H → M4-I → M4-J → M4-K → M4-L → M4-M → M4-F. El mando enemigo va al final para que use granadas, obstáculos y rendición. Cada tarjeta empieza en una escena de laboratorio y sigue las reglas de AGENTS:

- La salud solo la cambia HealthComponent.
- La conmoción es un eje propio.
- El cuerpo físico nunca atraviesa geometría ni da movimiento imposible.

## Reglas que se fijan ya

- **Explosión.** Es un hecho de simulación con origen, tick, fuente y perfil (radio letal, radio de heridas, número de fragmentos, fuerza de onda). Los fragmentos se resuelven con la misma línea de tiro que las balas, así que la cobertura y la trinchera tapan. Cada fragmento que alcanza es un DamageEvent: no hay daño por área sin línea.
- **Onda.** Derriba y conmociona según la distancia y si hay algo en medio. Desplaza poco, menos de un metro, con choque contra el escenario. La posición lógica la sigue escribiendo Locomotion.
- **Ragdoll.** Es presentación. Durante un derribo, el cuerpo lógico sigue en su sitio y el visual vuelve a él al levantarse.
- **Cráteres.** Una marca visual no sustituye al cráter físico (AGENTS). Hasta M5-T, la explosión no deja marca en el suelo.

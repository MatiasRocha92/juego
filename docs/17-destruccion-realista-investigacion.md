# 17 — Destrucción realista: investigación y propuesta (18/11/2026)

Pedido del usuario (18/11/2026): «investigues y reúnas información y me digas si podemos realizar físicas de destrucción como el juego Defilade, quizás mucho mejor, más realistas. Que se destruyan las casas, que se destruya el mapa, que los árboles y los pastos sientan las ondas expansivas de las explosiones y se muevan oscilándose en consecuencia, que las casas se rompan de forma realista por sobre todas las cosas».

Es una **investigación con propuesta**, no una decisión de implementación. Completa el §5 de PLANIFICACION-NUEVA y D166 sin sustituirlos. Lo que aquí se llama hipótesis se confirma en el laboratorio F8-1.

## 1. Respuesta corta

**Sí, se puede, y más realista que Defilade**, con una condición: no todo el mapa con la misma fidelidad.

- **Las casas** se rompen de verdad. Un grafo estructural con cargas decide qué se cae: si se vuelan las paredes de abajo, el piso de arriba se viene abajo. Daño local por celdas abre agujeros y brechas donde pega el disparo o la carga.
- **El terreno** se deforma por alturas (doc 12: cráteres y trincheras).
- **Árboles y pasto** reaccionan a la onda expansiva en la GPU: se doblan hacia fuera y oscilan amortiguándose. Cuesta casi nada aunque haya millones de briznas.
- **Lo pequeño** (polvo, fragmentos, astillas) son partículas y escombros con presupuesto. El escombro grande queda quieto como cobertura y obstáculo real.

Lo que **no** es razonable en un RTS de mapa grande: un mundo entero de vóxeles finos como Teardown, con su motor de render propio por trazado de rayos.

## 2. Qué hacen los juegos de referencia

| Juego | Técnica | Lo bueno | El límite |
|---|---|---|---|
| **Defilade** | No hay información técnica pública. En su vídeo y en Steam se ve destrucción de tejados y paredes, árboles quemados y reparación (doc 13, mecánica 16) | Destrucción total jugable en RTS | Por lo visto, estados de daño predefinidos |
| **Company of Heroes 3** | Estados de daño graduales según dónde y cuánto se golpea. Capas de material; los trozos sueltos son objetos físicos; el escombro persiste como cobertura y puede matar al caer | Muy legible para un RTS | Hecho a mano por modelo; colapso guionizado |
| **Red Faction: Guerrilla** (GeoMod 2.0) | Mallas prefracturadas unidas por un modelo de esfuerzos propio por edificio; Havok para colisiones | Derrumbes que dependen de los apoyos: el mismo edificio no cae igual dos veces | Ajuste manual por edificio. Al principio los edificios se caían solos porque las columnas no aguantaban |
| **X-Morph: Defense** | Trozos uniformes de 5 m unidos por «esqueleto físico»: la tracción excesiva desprende y la compresión excesiva destruye. Cimientos indestructibles por diseño | 60 fps en consola con ciudades enteras | Cortar a mano fue muy laborioso; los autores piden automatizarlo |
| **Teardown** | Todo vóxeles; render por trazado de rayos, sin triángulos. Multijugador por comandos deterministas | Agujeros de cualquier forma | **No modela estabilidad estructural**: un edificio puede quedar colgado de un vóxel. Su sistema de integridad aún era un prototipo |
| **The Finals** | Destrucción física en servidor, en dos capas: integridad estructural y escombro. En 2025, los derrumbes dañan otros edificios | Edificios enteros que caen por su peso | Motor de Unreal muy adaptado y servidores dedicados |
| **Battlefield 6** | Destrucción «sistémica pero controlada». Ruinas y escombros persisten y cambian coberturas y rutas; efectos y sonido según el material de cada pieza | Equilibrio entre espectáculo y juego | Herramientas internas enormes |
| **Unreal Chaos** | Geometría prefracturada; grafo de conexiones con tensión; rotura cuando el impulso supera el umbral; umbral por material y conectividad | Generalista | Romper lo prefracturado no es lo que hace Teardown (§5 de PLANIFICACION) |
| **NVIDIA Blast** | Grafo de apoyo con enlaces, islas sin apoyo y **solucionador de esfuerzos** (compresión, tracción y cizalla, en MPa) | Es justo lo que falta en Teardown | Biblioteca C++: tomamos la idea, no el código |

**Conclusión:**
- Para que una casa **se rompa de forma realista**, lo importante no es la resolución de los agujeros sino el **camino de cargas**: qué sostiene a qué. Teardown no lo tiene; Red Faction, X-Morph, Chaos y Blast sí.
- Para que se pueda **agujerear en cualquier sitio** hace falta daño local volumétrico (vóxeles o celdas).
- Las dos cosas se combinan.

## 3. Propuesta: destrucción en tres capas

Todo usa el mismo `DamageService` que balas y explosiones, y la **transacción del doc 04**: daño → revisión → coberturas → navegación → rutas → escombro → delta persistente.

### 3.1 Capa estructural (lo que hace que la casa «se caiga bien»)

- **Grafo estructural:** cada casa es un grafo de **elementos** (paños de pared, columnas, vigas, forjados, tejado, escalera) unidos por **enlaces**. Cada elemento tiene:
  - masa;
  - material: ladrillo, bloque, hormigón armado, madera, vidrio, chapa;
  - cada enlace, su capacidad a compresión, tracción y cizalla.
- **Solucionador de cargas** simplificado, al estilo del de Blast:
  - el peso baja hasta los cimientos por los enlaces;
  - si un enlace supera su capacidad, se rompe;
  - se repite hasta que todo queda estable o se rompe en cadena, con un límite de iteraciones por tick.
- **Islas sin apoyo:** las islas sin camino hasta el suelo caen (§3.3).
- **Así sale lo realista:**
  - Volar las paredes de la planta baja hace que el forjado de arriba ceda.
  - Un muro perforado aguanta hasta que pierde demasiada sección.
  - Un tejado de madera se hunde antes que un muro de hormigón.
  - La casa no queda colgada de un vóxel, como en Teardown.
- **Genérico para el modding:** los elementos salen de los datos del edificio (paredes, forjados, huecos), no de una casa concreta. El creador de mapas tendrá que construir casas así (§6).

### 3.2 Capa de daño local (agujeros y brechas)

- Cada paño de pared o forjado tiene una **rejilla de celdas** (punto de partida: 20–25 cm, D166):
  - la bala de fusil quita poco o nada según el material;
  - la explosión arranca un volumen;
  - la carga de brecha abre un hueco del tamaño de una persona.
- Lo menor que una celda (un balazo en hormigón) es **daño acumulado** más una marca visual. Al pasar el umbral, la celda cae.
- La **sección que queda** en cada paño reduce la capacidad de sus enlaces: así el daño local alimenta la capa estructural.
- **Mallado:** cara fusionada por trozo (greedy meshing) y colisión simplificada. Se hace en un hilo de trabajo sobre una instantánea y se aplica en el hilo principal (AGENTS).
- Un agujero por el que cabe una persona es un **portal nuevo** del grafo de habitaciones: la IA lo usa para entrar y salir (prueba crítica del doc 04).

### 3.3 Capa de escombros

- **Trozos grandes:** cuerpos rígidos con Jolt, que en Godot 4.7 es el motor de física por defecto. Al quedarse quietos (unos 2 s) pasan a **escombro estático**: cobertura nueva y obstáculo de navegación.
- **Trozos pequeños:** partículas en GPU y polvo, que desaparecen.
- **Presupuesto fijo:** máximo de cuerpos activos; los más viejos o lejanos se congelan antes.
- El escombro que cae **hace daño** a quien está debajo, como en CoH3, BF6 y The Finals, por el mismo `DamageService`.

### 3.4 Onda expansiva física

- Hoy la explosión tiene radio letal, heridas y fragmentos (doc 13). Para estructuras y vegetación conviene la **distancia escalada** de Hopkinson–Cranz: Z = R / W^(1/3), con R en m y W en kg de TNT equivalente.
- La sobrepresión baja con Z según tablas conocidas (Kingery–Bulmash). Con ese valor se decide qué se rompe:
  - vidrio a poca sobrepresión;
  - tabique de madera con más;
  - muro de ladrillo con mucha más.

  Las cifras exactas son hipótesis de laboratorio.
- **Las paredes hacen sombra a la onda:** quien está detrás de un muro recibe menos. Se calcula con la misma línea de tiro que la metralla.

### 3.5 Vegetación que siente la onda

- **Pasto (MultiMesh, millones de briznas):**
  - el sombreador de vértices lee las últimas N explosiones (posición, momento, fuerza) desde unos pocos parámetros globales de sombreador o una textura pequeña;
  - cada brizna se dobla hacia fuera cuando le llega el anillo de la onda (a la velocidad del sonido aproximada) y luego oscila amortiguándose (A·e^(−t/τ)·sin(ωt));
  - la base no se mueve: el desplazamiento crece con la altura;
  - no toca la CPU por brizna.
- **Árboles:**
  - el mismo efecto con un muelle más lento por tronco, más el viento;
  - si la sobrepresión supera un umbral, cambian de estado: ramas arrancadas → partido → caído (cuerpo rígido y luego tronco estático, que da cobertura y bloquea) → quemado.
  - La vegetación quemada o arrancada en el cráter usa la máscara del doc 12.
- Es la parte **más barata y vistosa**. Podría adelantarse sin esperar al resto, aunque no cambia la jugabilidad (D164).

### 3.6 Terreno

- Heightmap deformable del doc 12: cráteres, trincheras y huellas. Comparte revisiones con colisión, cobertura y rutas.
- Sin vóxeles en el terreno (D166).

## 4. Riesgos y cómo medirlos

| Riesgo | Medida en el laboratorio F8-1 |
|---|---|
| Coste del solucionador de cargas | ms por iteración con una casa de dos plantas (unos 300–800 elementos) y con 10 casas a la vez |
| Coste del mallado | ms por trozo remallado; trozos por tick con 20 explosiones (la prueba de las 20 del doc 04) |
| Navegación | ms por rebake de tesela; rutas coherentes tras el derrumbe |
| Física | cuerpos activos frente a fps; congelado del escombro |
| GDScript lento | el solucionador y el mallado son candidatos a C# o GDExtension (C++), con la necesidad documentada (D165 y AGENTS) |
| Hilo de física aparte en Jolt | la documentación de 4.7 lo marca como experimental: no se usa sin medir |
| Persistencia | delta por estructura (celdas quitadas, enlaces rotos), no la malla |

## 5. Orden propuesto dentro de F8

D295 (19/11/2026): se empezó por F8-7 (cráteres, JUG-105). D296: F8-1 hecho en laboratorio (JUG-106: grafo, cargas, escombros Jolt; geometría provisional). Siguiente: juntar el grafo con la casa real y F8-2.

1. **F8-1, laboratorio:** una casa con grafo estructural y cargas, sin agujeros finos. Medir derrumbes creíbles y su coste.
2. **F8-2:** daño local por celdas en paños, alimentando la sección de los enlaces.
3. **F8-3:** escombros con presupuesto; escombro táctico como cobertura y obstáculo; daño al caer.
4. **F8-4:** transacción completa: coberturas, portales nuevos (brechas), navmesh por tesela y rutas.
5. **F8-5:** onda expansiva física (distancia escalada, sombra de los muros).
6. **F8-6:** vegetación que oscila con la onda y cambia de estado.
7. **F8-7:** cráteres del doc 12.

## 6. Relación con el creador de mapas

El usuario quiere un creador de mapas al estilo del WorldBuilder de Company of Heroes y del editor de Call to Arms, en su intención, no en su software (D282). Lo hacemos **después** de esta investigación.

La destrucción condiciona cómo se describen los edificios en el editor: elementos estructurales, materiales y huecos. Conviene fijar ese **modelo de datos del edificio destructible** antes de hacer la herramienta de edificios del editor, aunque la simulación de destrucción llegue después.

## Fuentes

- [Steam: Defilade](https://store.steampowered.com/app/5246700), [GG.deals: Defilade](https://gg.deals/game/defilade/)
- [Game Developer: ciudades destructibles a 60 fps (X-Morph: Defense)](https://gamedeveloper.com/design/creating-fully-destructible-cities-while-maintaining-60fps)
- [80.lv: el desarrollador de Teardown explica su tecnología de vóxeles](https://80.lv/articles/teardown-developer-breaks-down-multiplayer-and-voxel-destruction-tech), [80.lv: prototipo de integridad estructural en Teardown](https://80.lv/articles/this-real-time-voxel-building-demolition-is-so-satisfying/), [PC Gamer: análisis de Teardown](https://pcgamer.com/teardown-review)
- [Red Faction Wiki: Geo-Mod 2.0](https://www.redfactionwiki.com/wiki/GeoMod_2.0)
- [PC Gamer: la destrucción de CoH3](https://pcgamer.com/company-of-heroes-3-makes-destruction-an-art-form), [DSOGaming: el sistema de destrucción de CoH3](https://www.dsogaming.com/videotrailer-news/pre-alpha-gameplay-video-shows-off-company-of-heroes-3s-destruction-system)
- [GDC Vault: destrucción en The Finals](https://gdcvault.com/play/1034307/css/home.css), [80.lv: nueva destrucción de The Finals](https://80.lv/articles/the-finals-new-destruction-system-brings-realism-and-simply-epic-vibes), [KitGuru: actualización de destrucción de The Finals](https://kitguru.net/gaming/joao-silva/embark-studios-reveals-major-destruction-system-update-for-the-finals)
- [EA: cómo redefinió la destrucción Battlefield 6](https://www.ea.com/ea-play/news/how-battlefield-6-redefined-destruction)
- [Unreal: visión general de la destrucción (Chaos)](https://dev.epicgames.com/documentation/en-us/unreal-engine/destruction-overview), [Unreal: campos de Chaos](https://dev.epicgames.com/documentation/en-us/unreal-engine/chaos-fields-user-guide-in-unreal-engine)
- [NVIDIA Blast: solucionador de esfuerzos](https://nvidia-omniverse.github.io/PhysX/blast/docs/api/extensions/ext_stress.html), [Omniverse: Blast](https://docs.omniverse.nvidia.com/extensions/latest/ext_blast.html)
- [Godot 4.7: usar Jolt Physics](https://docs.godotengine.org/en/4.7/tutorials/physics/using_jolt_physics.html), [GameFromScratch: Jolt nativo en Godot 4.4](https://gamefromscratch.com/godot-4-4-gets-native-jolt-physics-support/)
- [Voxel Tools para Godot (Zylann)](https://github.com/Zylann/godot_voxel): módulo C++ que exige recompilar el motor; se descarta como dependencia (AGENTS: sin módulos nativos sin necesidad documentada)
- Vegetación: [ModDB: sistema de vegetación de The Riftbreaker](https://www.moddb.com/features/vegetation-system-in-the-riftbreaker), [Game Developer: vegetación que reacciona al entorno](https://www.gamedeveloper.com/design/creating-a-vegetation-system-that-reacts-to-the-environment-2), [GPU Gems 3, cap. 16](https://developer.nvidia.com/gpugems/GPUGems3/gpugems3_ch16.html), [CRYENGINE: flexión de detalle](https://www.cryengine.com/docs/static/engines/cryengine-5/categories/23756816/pages/24285893)
- Onda expansiva: escalado de Hopkinson–Cranz y curvas de Kingery–Bulmash (UFC 3-340-02, referencia estándar de efectos de explosiones; los valores concretos se toman en la tarjeta de F8-5)

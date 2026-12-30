## Avance vigente — el blindaje añadido protege (JUG-339), D653, 30/12/2026

- **Hito y tarjeta activos:** vehículos; [JUG-339](tareas/JUG-339.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** rejas y jaulas frenan cohetes, se rompen y se desprenden; los ladrillos explotan y dejan hollín.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt.
- **Escena principal y comando:** laboratorio de vehículos; `Godot --path . --script res://logs/jug339/uno.gd -- <carpeta> bradley_m3a3`.
- **Implementado y validado:** `screen_hit`, `jet`, `brick_hit`, paneles y hollín en `VehicleArmorKit`.
- **Pruebas ejecutadas y resultado:** 17 suites sin fallos (detalle en la tarjeta). Suite completa no corrida.
- **Evidencia:** capturas y medidas en `logs/jug339/`.
- **Limitaciones conocidas:** sin drones; el mortero no detona en la jaula; el ladrillo no hiere a la infantería.
- **Decisiones nuevas:** D653.
- **Próximo incremento concreto:** el que pida el usuario.
- **Punto de reanudación y archivos relevantes:** `game/units/vehicles/vehicle_armor_kit.gd`, `game/combat/{rocket,missile}_projectiles.gd`.

## Avance histórico — rejas del BMP-2M y jaulas antidrones (JUG-338), D652, 30/12/2026

- **Hito y tarjeta activos:** modelos de vehículos; [JUG-338](tareas/JUG-338.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** BMP-2M con rejas en costados y puertas; BMP-2M y Bradley con jaula antidrones en la torreta.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** laboratorio de vehículos; `Godot --path . --script res://logs/jug338/ver.gd -- <carpeta> bmp_2m`.
- **Implementado y validado:** piezas comunes en `tools/armor_kit_parts.py`; jaulas que giran con la torreta y se rompen con explosiones.
- **Pruebas ejecutadas y resultado:** 15 suites sin fallos (detalle en la tarjeta). Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug338/`.
- **Limitaciones conocidas:** solo se ven, no frenan cohetes ni drones.
- **Decisiones nuevas:** D652.
- **Próximo incremento concreto:** ofrecido, que ladrillos, rejas y jaulas protejan de verdad.
- **Punto de reanudación y archivos relevantes:** `tools/build_bmp2m_armor_kit.py`, `tools/build_bradley_armor_kit.py`, `game/units/vehicles/vehicle_armor_kit.gd`.

## Avance histórico — daño realista y textura del Bradley (JUG-337), D651, 30/12/2026

- **Hito y tarjeta activos:** modelos de vehículos; [JUG-337](tareas/JUG-337.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** el casco ya no se rasga; agujeros del tamaño del proyectil; ladrillos y rejas que solo ceden con explosiones; textura nueva.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** laboratorio de vehículos; `Godot --path . --script res://logs/jug337/ver.gd -- <carpeta>`.
- **Implementado y validado:** placas `baked`, `VehicleArmorKit.apply_blast`, marcas por calibre, atlas horneado.
- **Pruebas ejecutadas y resultado:** 16 suites de vehículos, efectos y arranque sin fallos (lista en la tarjeta). Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug337/`; 0,08 ms de placa con ocho Bradley.
- **Limitaciones conocidas:** no hay proyectiles de tanque todavía; el BMP-2M sigue perdiendo sus faldones como antes.
- **Decisiones nuevas:** D651.
- **Próximo incremento concreto:** lo que elija el usuario; ofrecido, que ladrillos y rejas protejan de verdad.
- **Punto de reanudación y archivos relevantes:** `game/units/vehicles/vehicle_armor_kit.gd`, `game/effects/vehicle_damage_effects.gd`, `tools/texture_bradley.py`.

## Avance histórico — blindaje BUSK y rejas del Bradley (JUG-336), D650, 30/12/2026

- **Hito y tarjeta activos:** modelos de vehículos; [JUG-336](tareas/JUG-336.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** el Bradley lleva 95 ladrillos reactivos, las piezas del BUSK y rejas traseras.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** laboratorio de vehículos; `Godot --path . --script res://logs/jug336/ver.gd -- <carpeta> [roto]`.
- **Implementado y validado:** `VehicleArmorKit`, caída de los ladrillos con su placa, efectos sobre los ladrillos.
- **Pruebas ejecutadas y resultado:** sin fallos con el código final: vehicle_damage, vehicles, vehicle_effects, vehicle_explosion, vehicle_tow, vehicle_bmp, vehicle_btr, vehicle_hull_smoke, vehicle_wheel_wreck, smooth_blasts, boot. Antes del último ajuste: vehicle_dismount, vehicle_medevac, vehicle_mobility, vehicle_trees, gunner_view. Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug336/`; 0,04 ms de placa con ocho Bradley.
- **Limitaciones conocidas:** solo se ve, no protege más; la rampa va sin reja.
- **Decisiones nuevas:** D650.
- **Próximo incremento concreto:** que el blindaje proteja de verdad, si el usuario lo quiere.
- **Punto de reanudación y archivos relevantes:** `game/units/vehicles/vehicle_armor_kit.gd`, `tools/build_bradley_armor_kit.py`.

## Avance histórico — luz volumétrica (JUG-335), D649, 30/12/2026

- **Hito y tarjeta activos:** luces; [JUG-335](tareas/JUG-335.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** rayos de sol y luna entre árboles y por las ventanas; el fuego enciende el aire.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt.
- **Escena principal y comando:** cualquier mapa; `Godot --path . --script res://logs/jug335/luz.gd -- <carpeta> <mapa> <ver|medir|fuego>`.
- **Implementado y validado:** `LightShafts`, opción del menú, humo sin bruma delante.
- **Pruebas ejecutadas y resultado:** sin fallos: day_cycle, bmis_hud, gunner_view, boot, explosions, blast_effects, he_burst, smooth_blasts, vehicle_explosion, rubble_piles, structures. Suite completa no corrida.
- **Evidencia:** capturas en `logs/jug335/`; de 0,25 a 0,6 ms de placa por cuadro a 1920×1080.
- **Limitaciones conocidas:** velado a contraluz al atardecer desde arriba; sin faros ni linternas; no está en el creador; sin medir en batalla grande.
- **Decisiones nuevas:** D649.
- **Próximo incremento concreto:** faros de vehículos y linternas, si el usuario los quiere.
- **Punto de reanudación y archivos relevantes:** `game/world/light_shafts.gd`, `light_shafts.gdshader`, `game/effects/smoke_haze.gdshaderinc`.

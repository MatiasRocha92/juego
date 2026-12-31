## Avance vigente — física de los soldados nuevos (JUG-351), D658, 30/12/2026

- **Hito y tarjeta activos:** soldados de cero; [JUG-351](tareas/JUG-351.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** impactos, caídas con peso, explosiones y levantarse desde donde quedó el cuerpo.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt.
- **Escena principal y comando:** `content/maps/labs/lab_soldiers.tscn`, botones «Físicas» y clic sobre un soldado.
- **Implementado y validado:** `SoldierPhysics`, `PhysicalSkeleton`.
- **Implementado sin validar:** `tools/setup_physical_skeleton.gd` carga en el editor, pero no se ejecutó sobre una escena abierta.
- **Pruebas ejecutadas y resultado:** `test_soldier_physics` (varias semillas), `test_soldiers_v2`, `test_boot`, `test_pack_sway`, `test_ragdoll`, sin fallos. Suite completa no corrida.
- **Evidencia:** `logs/jug350/p*.png`.
- **Limitaciones conocidas:** la partida sigue con los soldados viejos; ver la tarjeta.
- **Decisiones nuevas:** D658.
- **Próximo incremento concreto:** usar los soldados nuevos en la partida, cuando el usuario confirme.
- **Punto de reanudación y archivos relevantes:** `scripts/soldier_physics.gd`, `game/units/soldiers_v2/`.

## Avance histórico — antitanque con fusil y lanzacohetes (JUG-350), D657, 30/12/2026

- **Hito y tarjeta activos:** soldados de cero; [JUG-350](tareas/JUG-350.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** los cuatro antitanques cambian entre su fusil y el lanzacohetes; el que no usan cuelga en la espalda.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** `content/maps/labs/lab_soldiers.tscn`, botón «Antitanque: cambiar de arma».
- **Implementado y validado:** `SoldierV2.switch_weapon`, `sling_slots.py`, clips `stow` y `draw`.
- **Pruebas ejecutadas y resultado:** 3 suites, 75 comprobaciones sin fallos. Suite completa no corrida.
- **Evidencia:** `logs/jug350/`.
- **Limitaciones conocidas:** sin correa visible; no pelean todavía.
- **Decisiones nuevas:** D657.
- **Próximo incremento concreto:** Parte B (físicas), cuando el usuario confirme.
- **Punto de reanudación y archivos relevantes:** `game/units/soldiers_v2/`, `tools/soldiers/`.

## Avance histórico — animaciones corregidas y completas (JUG-349), D656, 30/12/2026

- **Hito y tarjeta activos:** soldados de cero; [JUG-349](tareas/JUG-349.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** brazos sin saltos en 791 clips, ocho clips nuevos, recargas capturadas y levantarse desde cualquier caída.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** `content/maps/labs/lab_soldiers.tscn`.
- **Implementado y validado:** `hold.calm`, `SoldierV2.get_up`, `PoseBridge`, laboratorio con todos los clips.
- **Pruebas ejecutadas y resultado:** 3 suites, 71 comprobaciones sin fallos. Suite completa no corrida.
- **Evidencia:** `logs/jug349/`.
- **Limitaciones conocidas:** no pelean todavía; sin muñeco de trapo.
- **Decisiones nuevas:** D656.
- **Próximo incremento concreto:** Parte B (físicas), cuando el usuario confirme.
- **Punto de reanudación y archivos relevantes:** `tools/soldiers/{hold,05_*,06_*,04_export_anims}.py`, `game/units/soldiers_v2/`.

## Avance histórico — soldados nuevos en Godot (JUG-348), D655, 30/12/2026

- **Hito y tarjeta activos:** soldados de cero; [JUG-348](tareas/JUG-348.md), falta que el usuario la apruebe.
- **Última entrega comprobada:** 16 soldados, 28 caras, nueve armas y 715 animaciones exportados y visibles en su laboratorio.
- **Versión / renderer / backend:** Godot 4.7.2, Forward+, Jolt; Blender 5.2.
- **Escena principal y comando:** `content/maps/labs/lab_soldiers.tscn`; `Godot --path . --script res://tools/capture_soldiers_v2.gd -- <carpeta> [bench]`.
- **Implementado y validado:** `SoldierV2`, `SoldierCatalog`, niveles de detalle, cintas, eventos y mochila con física.
- **Pruebas ejecutadas y resultado:** 3 suites, 63 comprobaciones sin fallos. Suite completa no corrida.
- **Evidencia:** `logs/jug348/cap/`.
- **Limitaciones conocidas:** no pelean todavía; sin muñeco de trapo; no medidos en batalla.
- **Decisiones nuevas:** D655.
- **Próximo incremento concreto:** Parte B (físicas) y conectarlos a la partida, cuando el usuario confirme.
- **Punto de reanudación y archivos relevantes:** `game/units/soldiers_v2/`, `tools/soldiers/04_*`.

## Avance histórico — el blindaje añadido protege (JUG-339), D653, 30/12/2026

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


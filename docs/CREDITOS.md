# Créditos

- Vegetación (`assets/vegetation`): Poly Haven, CC0: tree_small_02, jacaranda_tree (ya sin usar), pine_sapling_medium, grass_medium_01, grass_medium_02, dry_branches_medium_01.

## Captura de movimiento (D207, JUG-026)

Los clips de andar, correr, reposo, apuntar y arrodillarse de los soldados se hicieron a partir de estas capturas (originales y licencias en `modelos_3d/animaciones/<fuente>/LICENCIA.md`):

- **CMU Graphics Lab Motion Capture Database** (toma 23_03: piernas al arrodillarse). La base de datos exige la cita:
  > The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
- **Kevin Iglesias, *Human Soldier Animations FREE*** (andar, correr, reposo militar y apuntar con fusil de asalto). Licencia estándar de la Asset Store: uso comercial sin regalías, sin revender los archivos. No pide atribución; se cita igualmente.

Ninguna de las dos permite repartir las capturas sueltas, ni siquiera convertidas: solo van horneadas en los modelos del juego.

## Modelos de soldados y fusiles

Licencia dudosa: solo prototipo local, no distribuir (D146/D148). Ver `assets/characters/README.md`.

## Casas (JUG-306)

Texturas y piezas propias: `tools/build_house_surfaces.py` y `tools/build_house_kit.py`. No usan los modelos de ejemplo.

## Vehículos

- **BTR-82A** (JUG-292): «russian btr» de mamont nikita (https://sketchfab.com/3d-models/russian-btr-e1d23aec3127469084e8f8b7ead252b4), CC BY 4.0, modificado para el juego. Detalle en `assets/vehicles/red/btr_82a/origen.cfg`.
- **BMP-2M** (JUG-295): «BMP-2M Berezhok – Russian Army (WARNO mod)» de rran81 (https://sketchfab.com/3d-models/bmp-2m-berezhok-russian-army-warno-mod-4063cb240b7c498bae35f3d5fcc2bb47), licencia Sketchfab Standard, modificado para el juego. El usuario confirma que la malla es del autor. Detalle en `assets/vehicles/red/bmp_2m/origen.cfg`.
- **Misil Kornet** (JUG-295): propio, `tools/build_kornet_missile.py`.
- **M3A3 Bradley**: detalle en `assets/vehicles/blue/bradley_m3a3/origen.cfg` (CC BY 4.0).

## HUD

- **JetBrains Mono** 2.304 (`assets/fonts/jetbrains_mono`): The JetBrains Mono Project Authors, licencia SIL OFL 1.1 (`OFL.txt` incluido). Se puede vender dentro del juego.
- **Imágenes de la consola** (`assets/ui/bmis`): recortadas con `tools/cut_bmis_hud.py` y `tools/cut_bmis_icons.py` (los iconos, de `MAS-ICONOS.jpeg`; nueve armados o dibujados en su estilo) y `tools/cut_gunner_frame.py` (marco de la vista del artillero) de las láminas que entregó el usuario en `HUD-nuevo/`. Origen: todas hechas por el usuario con ayuda de una IA generadora de imágenes (confirmado por él el 27/12/2026). Falta anotar qué herramienta usó, para revisar que sus condiciones permitan el uso comercial.

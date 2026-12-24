# Origen y licencia — CMU Graphics Lab Motion Capture Database

Descargado el 28/10/2026 de http://mocap.cs.cmu.edu (archivos por toma: `subjects/<n>/<n>.asf` y `<n>_<toma>.amc`), con permiso del usuario (JUG-026).

Texto de la página principal (copia en `info_inicio.html`):

> This data is free for use in research projects.
> You may include this data in commercially-sold products, but you may not resell this data directly, even in converted form.

La base de datos pide además citar la fuente: «The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.»

Consecuencias para el proyecto:
- se puede usar dentro del juego (clips horneados en los GLB);
- no se pueden repartir estas tomas, ni convertidas a BVH/FBX sueltas;
- hay que citar la fuente en los créditos.

| Archivo | Toma |
|---|---|
| `35.asf`, `35_01–03.amc` | Actor 35: andar (recto) |
| `35_17–19.amc` | Actor 35: correr / trotar |
| `136.asf`, `136_09–10.amc` | Actor 136: andar agachado |
| `139.asf`, `139_29/31/32.amc` | Actor 139: sigilo («Sneaking») |
| `23.asf`, `23_03.amc` | Actor 23 (B): se arrodilla y consuela a A — para la rodilla en tierra |
| `143.asf`, `143_02.amc` | Actor 143: «Run to Stop», correr y pararse (de unos 5 m/s a 0 en 0,6 s) — para la frenada (JUG-035). Descargado el 29/10/2026 con permiso del usuario |

Formato: ASF (esqueleto, unidades 0,45 × pulgadas = `length 0.45`) y AMC (ángulos por cuadro a 120 Hz).

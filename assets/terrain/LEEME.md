# Texturas de suelo (pintura del terreno, WB-4)

Cada carpeta es un tipo de suelo que se podrá pintar en el creador de mapas:

| Carpeta | Suelo | Qué buscar en Poly Haven / ambientCG |
|---|---|---|
| `grass` | pasto verde | grass, meadow, forest ground |
| `dry_grass` | pasto seco / estepa | dry grass, dry ground |
| `dirt` | tierra | dirt, soil, ground |
| `mud` | barro | mud, muddy ground |
| `ploughed_field` | campo arado | plowed field, farmland, soil rows |
| `asphalt` | asfalto | asphalt, road |
| `gravel` | grava / caminos de tierra | gravel, rocky trail |

## Formato

- **Una textura por carpeta.** Si bajas varias, crea subcarpetas (por ejemplo `grass/meadow_01/`).
- **Resolución 2K** (2048 px). La 1K también sirve; 4K u 8K no hace falta y ocupa mucho.
- **PNG o JPG.** Si el sitio ofrece EXR, elige PNG o JPG. Godot no lee las EXR con compresión DWAA (las de Poly Haven); si ya bajaste EXR, conviértelas con Blender: `tools/convert_exr_textures.py` (instrucciones dentro del script).
- **Mapas que hacen falta** (descomprime el zip aquí sin cambiar los nombres):
  - color: `*_diff_*`, `*_Color*` o `*_albedo*`. **Obligatorio.**
  - normal **en formato OpenGL (GL)**: `*_nor_gl_*` o `*_NormalGL*`. No uses el «DX» (DirectX): Godot usa el de OpenGL.
  - rugosidad: `*_rough_*` o `*_Roughness*`.
  - oclusión ambiental: `*_ao_*` o `*_AmbientOcclusion*` (opcional).
  - Si Poly Haven ofrece `*_arm_*` (AO + rugosidad + metal juntos), también sirve.
  - No hacen falta: displacement/height, metalness, opacity, archivos `.blend`, `.mtlx` ni `.usdc`.

## Licencia y origen (obligatorio)

En cada carpeta deja un `ORIGEN.txt` con tres líneas: sitio, enlace y licencia. Por ejemplo:

```
Sitio: Poly Haven
Enlace: https://polyhaven.com/a/<nombre>
Licencia: CC0
```

Usa solo CC0 (Poly Haven, ambientCG) o licencias que permitan uso comercial y que anotes aquí.

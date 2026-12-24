# WB-4 (D285): convierte a PNG las texturas EXR descargadas (Poly Haven las comprime con DWAA,
# que el importador de Godot 4.7 no lee: «Unknown compression type»).
# Uso (Blender 5.2 en segundo plano):
#   blender --background --factory-startup --python tools/convert_exr_textures.py -- <carpeta> [<carpeta> ...]
# Para cada *.exr crea al lado un *.png de 16 bits sin cambiar de espacio de color (los mapas de
# normal y rugosidad son datos, no color) y un *.exr.import con importer="skip" para que Godot no
# intente importar el EXR. No borra ni modifica el EXR original.
import os
import sys

import bpy

SKIP_IMPORT = '[remap]\n\nimporter="skip"\n'


def convert(path: str) -> None:
    target = path[:-4] + ".png"
    image = bpy.data.images.load(path)
    image.colorspace_settings.name = "Non-Color"
    # La carga es perezosa: leer un píxel trae el búfer antes de cambiar la ruta.
    _ = image.pixels[0]
    # Image.save guarda el búfer tal cual (sin transformación de vista): los datos no cambian.
    image.filepath_raw = target
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    with open(path + ".import", "w", encoding="utf-8") as handle:
        handle.write(SKIP_IMPORT)
    print("[EXR] %s -> %s" % (path, target))


def main() -> None:
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for folder in args:
        for root, _dirs, files in os.walk(folder):
            for name in files:
                if name.lower().endswith(".exr"):
                    convert(os.path.join(root, name))


main()

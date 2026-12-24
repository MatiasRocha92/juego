"""Render a contact sheet of key poses for visual review (ART-002).

blender --background --factory-startup --python tools/render_pose_sheet.py -- SIDE OUT.png action:frame ...
Each cell shows one pose from a raised three-quarter camera over a 1 m grid; the order
of the cells is the order of the arguments (left to right, top to bottom).
An argument `scale=M` before the cells frames M metres instead of 3.4 (closer views);
`view=right` looks from the soldier's right side, level (ART-011: the cheek weld).
Image textures are shown (the imported bodies of ART-010 carry their colours in them).
"""

import bpy
import sys
import math
import numpy as np
from pathlib import Path
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
side = args[0]
out = Path(args[1]).resolve()
cells = [a for a in args[2:] if not a.startswith(("scale=", "view="))]
view = next((a[5:] for a in args[2:] if a.startswith("view=")), "three_quarter")
frame_size = float(next((a[6:] for a in args[2:] if a.startswith("scale=")), 3.4))
CELL = 360
COLS = 4
root = Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(root / "assets" / "characters" / "source" / f"soldier_{side}.blend"))
rig = bpy.data.objects["InfantryRig"]
# Workbench shows a material's image texture even when it is only its normal map: those
# images are left out, and the material shows its base colour, as glTF does.
for material in bpy.data.materials:
    if not material.node_tree:
        continue
    bsdf = next((n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf is None or bsdf.inputs["Base Color"].is_linked:
        continue
    material.diffuse_color = bsdf.inputs["Base Color"].default_value
    for node in [n for n in material.node_tree.nodes if n.type == "TEX_IMAGE"]:
        material.node_tree.nodes.remove(node)
rig.animation_data_create()
for track in rig.animation_data.nla_tracks:
    track.mute = True


def point(ob, target):
    ob.rotation_euler = (Vector(target) - ob.location).to_track_quat("-Z", "Y").to_euler()


look_height = 0.6 + (3.4 - frame_size) * 0.3
# The soldier faces -Y; his right is -X.
bpy.ops.object.camera_add(location=(-4.0, -0.4, look_height) if view == "right" else (3.2, -3.6, 2.6))
camera = bpy.context.object
# Closer views look at the upper body.
point(camera, (0, -0.4, look_height))
camera.data.type = "ORTHO"
camera.data.ortho_scale = frame_size
scene = bpy.context.scene
scene.camera = camera
bpy.ops.mesh.primitive_grid_add(x_subdivisions=6, y_subdivisions=6, size=5, location=(0, 0, 0))
grid = bpy.context.object
grid.display_type = "WIRE"
bpy.ops.mesh.primitive_plane_add(size=5, location=(0, 0, -0.002))
floor_mat = bpy.data.materials.new("Preview ground")
floor_mat.diffuse_color = (.30, .33, .27, 1)
bpy.context.object.data.materials.append(floor_mat)
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "TEXTURE"
scene.display.shading.show_shadows = True
scene.display.shading.show_cavity = True
scene.render.resolution_x = CELL
scene.render.resolution_y = CELL
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"

rows = math.ceil(len(cells) / COLS)
sheet = np.zeros((rows * CELL, COLS * CELL, 4), dtype=np.float32)
tmp = out.with_suffix(".cell.png")
for index, cell in enumerate(cells):
    action_name, frame = cell.split(":")
    rig.animation_data.action = bpy.data.actions[action_name]
    if hasattr(rig.animation_data, "action_slot") and rig.animation_data.action_suitable_slots:
        rig.animation_data.action_slot = rig.animation_data.action_suitable_slots[0]
    scene.frame_set(int(frame))
    scene.render.filepath = str(tmp)
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(str(tmp))
    pixels = np.empty(CELL * CELL * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    row, col = divmod(index, COLS)
    # Blender images start at the bottom row; the sheet is filled top-down.
    y0 = (rows - 1 - row) * CELL
    sheet[y0:y0 + CELL, col * CELL:(col + 1) * CELL] = pixels.reshape(CELL, CELL, 4)
    print(f"CELL {index}: {cell}")
result = bpy.data.images.new("sheet", width=COLS * CELL, height=rows * CELL)
result.pixels.foreach_set(sheet.ravel())
result.filepath_raw = str(out)
result.file_format = "PNG"
result.save()
tmp.unlink(missing_ok=True)
print(f"RENDERED {out}")

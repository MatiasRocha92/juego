"""Render the current Blender soldier from a tactical camera for visual review."""

import bpy
import sys
from pathlib import Path
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
side = args[0]
out = Path(args[1]).resolve()
action_name = args[2] if len(args) > 2 else ""
action_frame = int(args[3]) if len(args) > 3 else 1
root = Path(__file__).resolve().parents[1]
bpy.ops.wm.open_mainfile(filepath=str(root / "assets" / "characters" / "source" / f"soldier_{side}.blend"))

rig = bpy.data.objects["InfantryRig"]
if rig.animation_data:
    rig.animation_data.action = None
for bone in rig.pose.bones:
    bone.rotation_mode = "QUATERNION"
    bone.rotation_quaternion = (1,0,0,0)
if action_name:
    rig.animation_data.action = bpy.data.actions[action_name]
    bpy.context.scene.frame_set(action_frame)

def point(ob, target):
    ob.rotation_euler = (Vector(target)-ob.location).to_track_quat("-Z","Y").to_euler()

bpy.ops.object.camera_add(location=(2.5,-4.2,3.2))
camera = bpy.context.object
point(camera,(0,0,1.0))
camera.data.type = "ORTHO"
camera.data.ortho_scale = 2.8
bpy.context.scene.camera = camera

for location, power, size in [((0,-3,4),280,4),((-3,1,3),160,3)]:
    bpy.ops.object.light_add(type="AREA", location=location)
    light = bpy.context.object
    light.data.energy = power
    light.data.shape = "DISK"
    light.data.size = size
    point(light,(0,0,1.0))

bpy.ops.mesh.primitive_plane_add(size=4, location=(0,0,-.005))
plane = bpy.context.object
plane.name = "Preview floor"
mat = bpy.data.materials.new("Preview ground")
mat.diffuse_color = (.18,.21,.16,1)
plane.data.materials.append(mat)

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 900
scene.render.resolution_y = 900
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = str(out)
scene.world.color = (.17,.17,.17)
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "Medium High Contrast"
bpy.ops.render.render(write_still=True)
print(f"RENDERED {out}")
